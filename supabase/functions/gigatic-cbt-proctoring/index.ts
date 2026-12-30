import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { AccessToken, RoomServiceClient, TrackSource } from "npm:livekit-server-sdk@2.19.2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: cors });

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (request.method !== "POST") return json({ error: "Method not allowed." }, 405);

  try {
    const authorization = request.headers.get("Authorization") ?? "";
    if (!authorization.startsWith("Bearer ")) return json({ error: "Sign in is required." }, 401);
    const accessToken = authorization.slice("Bearer ".length).trim();
    if (!accessToken) return json({ error: "Sign in is required." }, 401);
    const url = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !anonKey || !serviceKey) return json({ error: "Proctoring backend is not configured." }, 503);

    const userClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(accessToken);
    if (authError || !authData.user) return json({ error: "Your sign-in session is invalid." }, 401);
    const userId = authData.user.id;
    const adminClient = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const body = await request.json();
    const action = String(body.action ?? "");
    const sessionId = String(body.session_id ?? "");
    if (!/^[0-9a-f-]{36}$/i.test(sessionId)) return json({ error: "Invalid exam session." }, 400);

    const { data: sessionRow, error: sessionError } = await adminClient
      .from("lenora_documents")
      .select("document_id, owner_id, data")
      .eq("collection_name", "exam_sessions")
      .eq("document_id", sessionId)
      .maybeSingle();
    if (sessionError || !sessionRow) return json({ error: "Exam session not found." }, 404);

    const session = sessionRow.data as Record<string, unknown>;
    const isCandidate = sessionRow.owner_id === userId && session.userId === userId;
    const { data: profile } = await adminClient.from("profiles").select("role, roles").eq("id", userId).maybeSingle();
    const profileRoles = new Set([
      profile?.role ?? "",
      ...(Array.isArray(profile?.roles) ? profile.roles : []),
    ]);
    const isAdmin = ["super_admin", "admin", "moderator", "institution_admin"]
      .some((role) => profileRoles.has(role));
    if (!isCandidate && !isAdmin) return json({ error: "You are not authorised to access this exam session." }, 403);

    if (action === "report_face_absence") {
      if (!isCandidate) return json({ error: "Only the candidate can report this camera event." }, 403);

      // Idempotency: if the server closed the exam but the response was lost,
      // a retry returns the original incident instead of trapping the candidate
      // behind a 409 or creating duplicate alerts.
      const { data: existingIncident, error: existingIncidentError } = await adminClient
        .from("lenora_cbt_malpractice_incidents")
        .select("id, status")
        .eq("session_id", sessionId)
        .eq("candidate_id", userId)
        .eq("event_type", "face_missing")
        .order("detected_at", { ascending: false })
        .limit(1)
        .maybeSingle();
      if (existingIncidentError) {
        console.error("Could not check for an existing malpractice incident", existingIncidentError);
        return json({ error: "Could not verify the existing incident. Please retry." }, 500);
      }
      if (existingIncident) {
        if (session.status === "inProgress") {
          const retryNow = new Date().toISOString();
          const retrySession = {
            ...session,
            status: "submitted",
            malpracticeFlagged: true,
            proctoringStatus: "face_missing",
            malpracticeIncidentId: existingIncident.id,
            lastSavedAt: retryNow,
          };
          const { error: retryCloseError } = await adminClient.from("lenora_documents")
            .update({ data: retrySession, updated_at: retryNow })
            .eq("collection_name", "exam_sessions")
            .eq("document_id", sessionId)
            .eq("owner_id", userId);
          if (retryCloseError) {
            console.error("Could not complete the retry exam closure", retryCloseError);
            return json({ error: "The incident exists, but the exam could not be closed. Please retry." }, 500);
          }
        }
        return json({
          incident_id: existingIncident.id,
          status: "submitted",
          classification: "suspected_malpractice",
          duplicate: true,
        });
      }

      if (session.status !== "inProgress") return json({ error: "This exam session is no longer active." }, 409);

      const { data: settings } = await adminClient.from("lenora_app_settings").select("value").eq("key", "cbt").maybeSingle();
      if (settings?.value?.gigaticCbtEnabled !== true) return json({ error: "Gigatic CBT is disabled." }, 403);

      const evidence = body.evidence && typeof body.evidence === "object" ? body.evidence : {};
      const now = new Date().toISOString();
      const { data: incident, error: incidentError } = await adminClient
        .from("lenora_cbt_malpractice_incidents")
        .insert({
          session_id: sessionId,
          exam_id: String(session.examId ?? ""),
          candidate_id: userId,
          event_type: "face_missing",
          severity: "critical",
          details: { ...evidence, source: "candidate_device_face_detector", classification: "suspected_malpractice" },
          detected_at: now,
        })
        .select("id")
        .single();
      if (incidentError) {
        console.error("Could not save malpractice incident", incidentError);
        return json({ error: "Could not securely record the incident. The exam was not closed." }, 500);
      }

      const updatedSession = {
        ...session,
        status: "submitted",
        malpracticeFlagged: true,
        proctoringStatus: "face_missing",
        malpracticeIncidentId: incident.id,
        lastSavedAt: now,
      };
      const { error: updateError } = await adminClient.from("lenora_documents")
        .update({ data: updatedSession, updated_at: now })
        .eq("collection_name", "exam_sessions")
        .eq("document_id", sessionId)
        .eq("owner_id", userId);
      if (updateError) {
        await adminClient.from("lenora_cbt_malpractice_incidents").delete().eq("id", incident.id);
        console.error("Could not close flagged exam session", updateError);
        return json({ error: "The incident could not be completed. Please contact an administrator." }, 500);
      }

      // Send a durable in-app alert and FCM push to active Lenora admins.
      // Push delivery is best-effort; a delivery outage must not undo a
      // securely recorded malpractice incident or reopen the exam.
      try {
        const { data: adminProfiles, error: adminProfilesError } = await adminClient
          .from("profiles")
          .select("id, role, roles")
          .eq("is_suspended", false);
        if (adminProfilesError) throw adminProfilesError;
        const recipients = (adminProfiles ?? []).filter((adminProfile: {
          id: string; role?: string | null; roles?: string[] | null;
        }) => {
          const roleSet = new Set([
            adminProfile.role ?? "",
            ...(Array.isArray(adminProfile.roles) ? adminProfile.roles : []),
          ]);
          return ["admin", "super_admin", "moderator", "institution_admin"]
            .some((role) => roleSet.has(role));
        });
        if (recipients.length) {
          const notifications = recipients.map((recipient: { id: string }) => ({
            user_id: recipient.id,
            actor_id: userId,
            type: "security",
            category: "security",
            priority: "urgent",
            title: "Gigatic CBT malpractice alert",
            body: "A candidate's face left the camera view during a supervised exam. The exam has been closed and requires administrator review.",
            href: "/admin/cbt/malpractice",
            metadata: {
              incident_id: incident.id,
              session_id: sessionId,
              candidate_id: userId,
              event_type: "face_missing",
            },
            dedupe_key: `gigatic-face-missing:${incident.id}:${recipient.id}`,
          }));
          const { error: notificationError } = await adminClient
            .from("lenora_notifications")
            .insert(notifications);
          if (notificationError) throw notificationError;
        }
      } catch (notificationError) {
        console.error("Malpractice incident saved, but admin push alert could not be queued", notificationError);
      }

      return json({ incident_id: incident.id, status: "submitted", classification: "suspected_malpractice" });
    }

    if (action === "submit_explanation") {
      if (!isCandidate) return json({ error: "Only the candidate can submit this explanation." }, 403);
      const incidentId = String(body.incident_id ?? "");
      const explanation = String(body.explanation ?? "").trim();
      if (!/^[0-9a-f-]{36}$/i.test(incidentId) || explanation.length < 10 || explanation.length > 3000) {
        return json({ error: "Please provide an explanation between 10 and 3000 characters." }, 400);
      }
      const { data: incident, error } = await adminClient.from("lenora_cbt_malpractice_incidents")
        .select("id, candidate_id, status").eq("id", incidentId).maybeSingle();
      if (error || !incident || incident.candidate_id !== userId) {
        return json({ error: "This incident form is unavailable." }, 404);
      }
      if (incident.status !== "pending_review") {
        return json({ error: "This incident has already been reviewed and can no longer be edited." }, 409);
      }
      const { data: updatedIncident, error: updateError } = await adminClient.from("lenora_cbt_malpractice_incidents")
        .update({ candidate_explanation: explanation })
        .eq("id", incidentId)
        .eq("candidate_id", userId)
        .eq("status", "pending_review")
        .select("id")
        .maybeSingle();
      if (updateError) return json({ error: "Your explanation could not be saved." }, 500);
      if (!updatedIncident) {
        return json({ error: "This incident has already been reviewed and can no longer be edited." }, 409);
      }
      return json({ status: "received" });
    }

    if (action === "admin_review") {
      if (!isAdmin) return json({ error: "Administrator access is required." }, 403);
      const incidentId = String(body.incident_id ?? "");
      const nextStatus = String(body.status ?? "");
      const adminNotes = String(body.admin_notes ?? "").trim();
      if (!/^[0-9a-f-]{36}$/i.test(incidentId) || !["under_review", "cleared", "confirmed"].includes(nextStatus)) {
        return json({ error: "Invalid incident review update." }, 400);
      }
      const { data: incident, error: incidentReadError } = await adminClient
        .from("lenora_cbt_malpractice_incidents")
        .select("id, session_id")
        .eq("id", incidentId)
        .maybeSingle();
      if (incidentReadError || !incident) return json({ error: "Incident not found." }, 404);
      const { error: reviewError } = await adminClient
        .from("lenora_cbt_malpractice_incidents")
        .update({
          status: nextStatus,
          reviewed_at: new Date().toISOString(),
          reviewed_by: userId,
          admin_notes: adminNotes || null,
        })
        .eq("id", incidentId);
      if (reviewError) return json({ error: "Could not save the administrator review." }, 500);
      return json({ status: nextStatus });
    }

    if (action === "issue_livekit_token") {
      const roomName = `lenora_cbt_${sessionId}`;
      const { data: settings } = await adminClient.from("lenora_app_settings").select("value").eq("key", "cbt").maybeSingle();
      if (settings?.value?.gigaticCbtEnabled !== true) return json({ error: "Gigatic CBT is disabled." }, 403);
      if (session.status !== "inProgress") return json({ error: "This exam session is not active." }, 409);
      const livekitUrl = Deno.env.get("LIVEKIT_URL")?.trim().replace(/^https:/i, "wss:").replace(/^http:/i, "ws:").replace(/\/+$/, "");
      const apiKey = Deno.env.get("LIVEKIT_API_KEY");
      const apiSecret = Deno.env.get("LIVEKIT_API_SECRET");
      if (!livekitUrl || !apiKey || !apiSecret) return json({ error: "Live camera service is not configured." }, 503);
      const livekitHost = livekitUrl.replace(/^wss:/i, "https:").replace(/^ws:/i, "http:");
      if (!/^wss?:\/\//i.test(livekitUrl)) return json({ error: "Live camera service URL is invalid." }, 503);
      if (isAdmin) {
        const { data: roomAccess } = await adminClient.from("lenora_documents")
          .select("document_id").eq("collection_name", "exam_sessions").eq("document_id", sessionId).maybeSingle();
        if (!roomAccess) return json({ error: "This camera session is unavailable." }, 404);
      } else if (!isCandidate) {
        return json({ error: "You cannot join this camera room." }, 403);
      }

      try {
        await new RoomServiceClient(livekitHost, apiKey, apiSecret).listRooms([roomName]);
      } catch (error) {
        console.error("LiveKit credential check failed", error);
        return json({ error: "Live camera service rejected its credentials." }, 503);
      }
      const token = new AccessToken(apiKey, apiSecret, {
        identity: userId,
        name: isAdmin ? "Lenora authorised administrator" : "Lenora exam candidate",
        ttl: "4h",
      });
      token.addGrant({
        roomJoin: true,
        room: roomName,
        canPublish: isCandidate,
        canSubscribe: isAdmin,
        canPublishData: false,
        ...(isCandidate ? { canPublishSources: [TrackSource.CAMERA] } : {}),
      });
      return json({ url: livekitUrl, token: await token.toJwt(), room_name: roomName, role: isAdmin ? "admin" : "candidate" });
    }

    return json({ error: "Unknown proctoring action." }, 400);
  } catch (error) {
    console.error("Gigatic CBT proctoring request failed", error);
    return json({ error: "Could not complete the proctoring request." }, 500);
  }
});
