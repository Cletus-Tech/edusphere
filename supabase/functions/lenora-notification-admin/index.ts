import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") {
    return Response.json({ error: "Method not allowed" }, { status: 405, headers: corsHeaders });
  }

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    const authorization = req.headers.get("Authorization");
    if (!url || !serviceKey || !anonKey || !authorization) {
      return Response.json({ error: "Server configuration or authentication is missing" }, { status: 401, headers: corsHeaders });
    }

    const userClient = createClient(url, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser();
    if (authError || !authData.user) {
      return Response.json({ error: "A valid signed-in admin session is required" }, { status: 401, headers: corsHeaders });
    }

    const admin = createClient(url, serviceKey);
    const { data: profile, error: profileError } = await admin
      .from("profiles")
      .select("role, roles, is_suspended")
      .eq("id", authData.user.id)
      .maybeSingle();
    if (profileError) throw profileError;

    const roles = Array.isArray(profile?.roles) ? profile.roles : [profile?.role];
    const isAdmin = roles.some((role: string | null) =>
      ["super_admin", "moderator", "admin", "institution_admin"].includes(String(role))
    );
    if (!profile || profile.is_suspended === true || !isAdmin) {
      return Response.json({ error: "You do not have permission to send platform notifications" }, { status: 403, headers: corsHeaders });
    }

    const input = await req.json();
    const title = String(input.title ?? "").trim();
    const body = String(input.body ?? "").trim();
    const category = String(input.category ?? "announcement");
    const priority = String(input.priority ?? "normal");
    const href = String(input.href ?? "/notifications");

    if (!title || title.length > 180 || body.length > 2000) {
      return Response.json({ error: "Enter a title (1–180 characters) and a message (up to 2,000 characters)" }, { status: 400, headers: corsHeaders });
    }
    if (!href.startsWith("/") || href.startsWith("//")) {
      return Response.json({ error: "Notification links must be internal Lenora routes" }, { status: 400, headers: corsHeaders });
    }
    if (!["general", "announcement", "course", "learning", "admission", "exam", "community", "security", "system"].includes(category)) {
      return Response.json({ error: "Invalid notification category" }, { status: 400, headers: corsHeaders });
    }
    if (!["low", "normal", "high", "urgent"].includes(priority)) {
      return Response.json({ error: "Invalid notification priority" }, { status: 400, headers: corsHeaders });
    }
    if (input.broadcast !== true) {
      return Response.json({ error: "Choose the all-active-users audience to send this announcement" }, { status: 400, headers: corsHeaders });
    }

    const { data: users, error: usersError } = await admin
      .from("profiles")
      .select("id")
      .eq("is_suspended", false)
      .limit(10000);
    if (usersError) throw usersError;
    if (!users?.length) return Response.json({ created: 0 }, { headers: corsHeaders });

    let created = 0;
    for (let offset = 0; offset < users.length; offset += 250) {
      const batch = users.slice(offset, offset + 250).map((user: { id: string }) => ({
        user_id: user.id,
        actor_id: authData.user.id,
        type: category,
        category,
        title,
        body,
        href,
        priority,
      }));
      const { error: insertError } = await admin.from("lenora_notifications").insert(batch);
      if (insertError) throw insertError;
      created += batch.length;
    }

    return Response.json({ created, audience: "active_users" }, { headers: corsHeaders });
  } catch (error) {
    console.error("Lenora notification admin error", error);
    return Response.json(
      { error: error instanceof Error ? error.message : "Could not send notification" },
      { status: 500, headers: corsHeaders },
    );
  }
});
