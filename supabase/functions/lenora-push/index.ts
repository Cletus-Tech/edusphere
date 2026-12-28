import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "https://esm.sh/jose@5";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-push-webhook-secret",
};

async function getGoogleAccessToken(serviceAccount: Record<string, string>): Promise<string> {
  const key = await importPKCS8(serviceAccount.private_key, "RS256");
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({ scope: "https://www.googleapis.com/auth/firebase.messaging" })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(serviceAccount.client_email)
    .setSubject(serviceAccount.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  const result = await response.json();
  if (!response.ok) throw new Error(result.error_description || result.error || "Google OAuth failed");
  return result.access_token as string;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405, headers: corsHeaders });
  try {
    const url = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !serviceRoleKey) throw new Error("Supabase server configuration is missing");
    const supabase = createClient(url, serviceRoleKey);
    const { data: expectedSecret, error: secretError } = await supabase.rpc("cv_get_push_webhook_secret");
    if (secretError || !expectedSecret) throw new Error("Push webhook authentication is not configured");
    const suppliedSecret = req.headers.get("x-push-webhook-secret");
    if (!suppliedSecret || suppliedSecret !== expectedSecret) {
      return Response.json({ error: "Unauthorized" }, { status: 401, headers: corsHeaders });
    }
    const payload = await req.json();
    if (payload?.schema !== "public" || payload?.table !== "lenora_notifications" || payload?.type !== "INSERT") {
      return Response.json({ ignored: true }, { headers: corsHeaders });
    }
    const notification = payload.record;
    if (!notification?.user_id || !notification?.title) {
      return Response.json({ ignored: true, reason: "Missing recipient or title" }, { headers: corsHeaders });
    }
    const { data: profile, error: profileError } = await supabase
      .from("profiles").select("notification_settings").eq("id", notification.user_id).maybeSingle();
    if (profileError) throw profileError;
    const preferences = profile?.notification_settings ?? {};
    if (preferences.push !== true) {
      return Response.json({ sent: 0, reason: "Recipient has not opted in to push notifications" }, { headers: corsHeaders });
    }
    const { data: devices, error: deviceError } = await supabase
      .from("lenora_device_tokens").select("id, token").eq("user_id", notification.user_id);
    if (deviceError) throw deviceError;
    if (!devices?.length) return Response.json({ sent: 0, reason: "No registered devices" }, { headers: corsHeaders });
    const serviceAccountRaw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
    if (!serviceAccountRaw) throw new Error("FIREBASE_SERVICE_ACCOUNT secret is missing");
    const serviceAccount = JSON.parse(serviceAccountRaw);
    const accessToken = await getGoogleAccessToken(serviceAccount);
    const results = await Promise.all(devices.map(async (device: { id: string; token: string }) => {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
        {
          method: "POST",
          headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
          body: JSON.stringify({
            message: {
              token: device.token,
              notification: { title: notification.title, body: notification.body ?? "" },
              data: {
                notification_id: String(notification.id ?? ""),
                href: String(notification.href ?? "/notifications"),
                type: String(notification.type ?? "system"),
                category: String(notification.category ?? "general"),
                priority: String(notification.priority ?? "normal"),
              },
              android: {
                priority: notification.priority === "urgent" ? "high" : "normal",
                notification: { sound: "default" },
              },
            },
          }),
        },
      );
      const result = await response.json();
      if (!response.ok && result?.error?.details?.some(
        (detail: Record<string, unknown>) => detail.errorCode === "UNREGISTERED"
      )) {
        await supabase.from("lenora_device_tokens").delete().eq("id", device.id);
      }
      return { ok: response.ok, status: response.status };
    }));
    const sent = results.filter((result) => result.ok).length;
    return Response.json({ sent, failed: results.length - sent, targets: devices.length }, { headers: corsHeaders });
  } catch (error) {
    console.error("Lenora push delivery failed", error);
    return Response.json({ error: error instanceof Error ? error.message : "Unknown push delivery error" }, { status: 500, headers: corsHeaders });
  }
});
