import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: cors });
const hash = async (value: string) => {
  const bytes = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(bytes), b => b.toString(16).padStart(2, "0")).join("");
};
const randomToken = (length = 32) => {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  return Array.from(bytes, b => b.toString(16).padStart(2, "0")).join("");
};

Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY")!;
    const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    if (!url || !anon || !service) return json({ error: "Recovery service is not configured." }, 500);
    const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
    const body = await req.json();
    const action = String(body.action ?? "");

    // Public request: never reveal whether an email belongs to an account.
    if (action === "request") {
      const email = String(body.email ?? "").trim().toLowerCase();
      if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json({ error: "Enter a valid registered email." }, 400);
      const { data: users } = await admin.auth.admin.listUsers({ page: 1, perPage: 1000 });
      const account = users.users.find(u => (u.email ?? "").toLowerCase() === email);
      if (!account) return json({ ok: true, message: "If the account exists, a recovery request has been recorded." });
      const { data: profile } = await admin.from("profiles").select("full_name,role").eq("id", account.id).maybeSingle();
      if (!profile || ["admin","super_admin"].includes(profile.role ?? "")) {
        return json({ ok: true, message: "If the account exists, a recovery request has been recorded." });
      }
      const recent = await admin.from("password_recovery_requests").select("id")
        .eq("user_id", account.id).gte("created_at", new Date(Date.now() - 30 * 60_000).toISOString())
        .not("status", "in", '("completed","rejected","expired")');
      if ((recent.data?.length ?? 0) >= 3) return json({ error: "Too many requests. Please wait before trying again." }, 429);
      const requestSecret = randomToken(24);
      const { data: row, error } = await admin.from("password_recovery_requests").insert({
        user_id: account.id, email, display_name: profile.full_name ?? "",
        request_secret_hash: await hash(requestSecret),
        student_message: String(body.message ?? "").slice(0, 1000),
      }).select("id").single();
      if (error) throw error;
      return json({ ok: true, request_id: row.id, request_code: requestSecret,
        message: "Your request has been sent to the Lenora administrator. Keep your recovery code safe to check its progress." });
    }

    // Every other action requires a valid signed-in user.
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) return json({ error: "Sign in or provide your recovery code." }, 401);
    const caller = createClient(url, anon, { global: { headers: { Authorization: authHeader } },
      auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await caller.auth.getUser();
    const signedUser = authError ? null : authData.user;

    if (action === "status") {
      const id = String(body.request_id ?? ""), secret = String(body.request_code ?? "");
      const { data: row } = await admin.from("password_recovery_requests").select("id,status,admin_message,verification_questions,updated_at")
        .eq("id", id).eq("request_secret_hash", await hash(secret)).maybeSingle();
      if (!row) return json({ error: "Recovery request not found." }, 404);
      return json({ ok: true, status: row.status, admin_message: row.admin_message,
        verification_questions: row.verification_questions, updated_at: row.updated_at });
    }

    if (action === "submit_info") {
      const id = String(body.request_id ?? ""), secret = String(body.request_code ?? "");
      const { data: row } = await admin.from("password_recovery_requests").select("id,status")
        .eq("id", id).eq("request_secret_hash", await hash(secret)).maybeSingle();
      if (!row || row.status !== "needs_info") return json({ error: "This request is not waiting for more information." }, 400);
      const { error } = await admin.from("password_recovery_requests").update({
        verification_response: String(body.response ?? "").slice(0, 3000),
        status: "pending", updated_at: new Date().toISOString(),
      }).eq("id", id);
      if (error) throw error;
      return json({ ok: true, message: "Your information has been submitted for review." });
    }

    if (action === "set_password") {
      const id = String(body.request_id ?? ""), secret = String(body.request_code ?? "");
      const password = String(body.password ?? "");
      if (password.length < 8) return json({ error: "Use at least 8 characters for your new password." }, 400);
      const { data: row } = await admin.from("password_recovery_requests").select("id,user_id,status,recovery_token_hash,recovery_expires_at")
        .eq("id", id).eq("request_secret_hash", await hash(secret)).maybeSingle();
      if (!row || row.status !== "approved" || !row.recovery_token_hash ||
        new Date(row.recovery_expires_at).getTime() < Date.now()) return json({ error: "Approval is invalid or has expired." }, 403);
      const suppliedToken = String(body.recovery_token ?? "");
      if (await hash(suppliedToken) !== row.recovery_token_hash) return json({ error: "Recovery authorization is invalid." }, 403);
      const { error: updateError } = await admin.auth.admin.updateUserById(row.user_id, { password });
      if (updateError) return json({ error: updateError.message }, 400);
      await admin.from("password_recovery_requests").update({
        status: "completed", recovery_token_hash: null, request_secret_hash: await hash(randomToken()),
        updated_at: new Date().toISOString(),
      }).eq("id", id);
      return json({ ok: true, message: "Your password has been changed. You can now sign in." });
    }

    if (!signedUser) return json({ error: "Your admin session is invalid. Sign in again." }, 401);
    const { data: callerProfile } = await admin.from("profiles").select("role").eq("id", signedUser.id).maybeSingle();
    if (!["admin","super_admin"].includes(callerProfile?.role ?? "")) return json({ error: "Administrator access required." }, 403);

    if (action === "admin_list") {
      const { data, error } = await admin.from("password_recovery_requests")
        .select("id,email,display_name,status,student_message,verification_response,created_at,verification_questions")
        .in("status", ["pending","needs_info"]).order("created_at", { ascending: true }).limit(100);
      if (error) throw error;
      return json({ ok: true, requests: data ?? [] });
    }
    if (action === "review") {
      const id = String(body.request_id ?? ""), decision = String(body.decision ?? "");
      if (!["approve","request_info","reject"].includes(decision)) return json({ error: "Invalid review action." }, 400);
      const { data: target } = await admin.from("password_recovery_requests").select("id,status").eq("id", id).maybeSingle();
      if (!target || !["pending","needs_info"].includes(target.status)) return json({ error: "Request is no longer awaiting review." }, 409);
      const patch: Record<string, unknown> = { updated_at: new Date().toISOString(), reviewed_by: signedUser.id, reviewed_at: new Date().toISOString() };
      if (decision === "approve") {
        const token = randomToken(32);
        patch.status = "approved"; patch.recovery_token_hash = await hash(token);
        patch.recovery_expires_at = new Date(Date.now() + 30 * 60_000).toISOString();
        const { error } = await admin.from("password_recovery_requests").update(patch).eq("id", id);
        if (error) throw error;
        return json({ ok: true, recovery_token: token, message: "Approved. The student can now create a new password for 30 minutes." });
      }
      patch.status = decision === "request_info" ? "needs_info" : "rejected";
      patch.admin_message = String(body.message ?? "").slice(0, 1000);
      patch.verification_questions = decision === "request_info" ? String(body.questions ?? "").slice(0, 2000) : null;
      const { error } = await admin.from("password_recovery_requests").update(patch).eq("id", id);
      if (error) throw error;
      return json({ ok: true });
    }
    return json({ error: "Unknown action." }, 400);
  } catch (error) {
    console.error("password recovery:", error);
    return json({ error: "The recovery request could not be processed. Please try again." }, 500);
  }
});
