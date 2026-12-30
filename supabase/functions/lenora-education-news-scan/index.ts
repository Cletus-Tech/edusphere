import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const keywords = /admission|admissions|screening|post.?utme|utme|jamb|waec|neco|nabteb|matriculation|academic calendar|resumption|registration|application|scholarship|student loan|nelfund|nysc|exam|result|deadline|cut.?off|course registration|convocation|tuition|school fees|portal/i;
const blockedDefault = /subscribe to newsletter|download our app|advertise with us|buy now|shop now|cookie policy|privacy policy/i;

function clean(value: string): string {
  return value.replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;|&#160;/gi, " ")
    .replace(/&amp;/gi, "&").replace(/&quot;/gi, '"')
    .replace(/&#39;|&apos;/gi, "'").replace(/&lt;/gi, "<")
    .replace(/&gt;/gi, ">").replace(/&#\d+;/g, " ")
    .replace(/\s+/g, " ").trim();
}
function safeUrl(raw: string, base: URL): URL | null {
  try {
    const u = new URL(raw, base);
    if (!["https:", "http:"].includes(u.protocol) || u.username || u.password) return null;
    if (u.hostname === "localhost" || u.hostname.endsWith(".local") ||
      /^\d{1,3}(\.\d{1,3}){3}$/.test(u.hostname) ||
      u.hostname === "[::1]" || u.hostname.endsWith(".internal")) return null;
    return u;
  } catch { return null; }
}
function categoryType(text: string, category: string): string {
  const t = text.toLowerCase();
  if (/scholarship|bursary|student loan|nelfund/.test(t)) return "scholarship";
  if (/deadline|closing date|application closes|registration closes/.test(t)) return "deadline";
  if (/jamb|utme|waec|neco|nabteb|exam|result|timetable/.test(t) || category === "exam_board") return "exam_update";
  if (/admission|screening|post.?utme/.test(t) || category === "admission") return "admission";
  if (category === "institution") return "institution_news";
  return "general";
}
function slugFor(url: string): string {
  let hash = 2166136261;
  for (let i = 0; i < url.length; i++) hash = Math.imul(hash ^ url.charCodeAt(i), 16777619);
  return "auto-" + (hash >>> 0).toString(16);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return Response.json({ error: "Method not allowed" }, { status: 405, headers: cors });
  try {
    const url = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    const authorization = req.headers.get("Authorization");
    if (!url || !serviceKey || !anonKey || !authorization) {
      return Response.json({ error: "Missing server configuration or signed-in session" }, { status: 401, headers: cors });
    }
    const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authorization } }, auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await userClient.auth.getUser();
    if (authError || !auth.user) return Response.json({ error: "Sign in as an administrator first" }, { status: 401, headers: cors });
    const admin = createClient(url, serviceKey);
    const { data: profile, error: profileError } = await admin.from("profiles").select("role, roles, is_suspended").eq("id", auth.user.id).maybeSingle();
    if (profileError) throw profileError;
    const roles = Array.isArray(profile?.roles) ? profile.roles : [profile?.role];
    if (!profile || profile.is_suspended === true || !roles.some((r: string) => ["super_admin", "admin", "moderator", "institution_admin"].includes(String(r)))) {
      return Response.json({ error: "Administrator permission required" }, { status: 403, headers: cors });
    }

    const { data: sources, error: sourceError } = await admin.from("lenora_education_sources")
      .select("id, source_name, source_url, source_category, source_type, audience, institution_id, allowed_topics, blocked_terms")
      .eq("enabled", true).limit(100);
    if (sourceError) throw sourceError;

    let checked = 0, found = 0, added = 0, duplicates = 0, failed = 0;
    const details: Array<Record<string, unknown>> = [];
    for (const source of sources ?? []) {
      const base = safeUrl(String(source.source_url ?? ""), new URL("https://example.org"));
      if (!base || base.hostname.includes("whatsapp.com")) {
        failed++; details.push({ source: source.source_name, status: "skipped", reason: "Unsupported or unsafe source URL" }); continue;
      }
      checked++;
      try {
        const controller = new AbortController();
        const timer = setTimeout(() => controller.abort(), 12000);
        let response: Response;
        try {
          response = await fetch(base.toString(), {
            signal: controller.signal, redirect: "manual",
            headers: { "User-Agent": "LenoraEducationNewsBot/1.0 (+https://cletus-tech.github.io/edusphere/)", "Accept": "text/html,application/rss+xml,application/atom+xml;q=0.9,*/*;q=0.5" },
          });
        } finally { clearTimeout(timer); }
        if (response.status >= 300 && response.status < 400) {
          const location = response.headers.get("location");
          const redirected = location ? safeUrl(location, base) : null;
          if (!redirected || redirected.hostname !== base.hostname) throw new Error("Cross-domain redirect blocked");
          response = await fetch(redirected.toString(), { headers: { "User-Agent": "LenoraEducationNewsBot/1.0", "Accept": "text/html,application/rss+xml,application/atom+xml" }, signal: AbortSignal.timeout(12000) });
        }
        if (!response.ok) throw new Error("Website returned HTTP " + response.status);
        const contentType = response.headers.get("content-type") ?? "";
        const html = (await response.text()).slice(0, 1_500_000);
        const candidates: Array<{title:string; link:string; excerpt:string}> = [];
        if (/xml|rss|atom/i.test(contentType) || /<rss|<feed|<channel/i.test(html.slice(0, 3000))) {
          const blocks = html.match(/<(item|entry)\b[\s\S]*?<\/(item|entry)>/gi) ?? [];
          for (const block of blocks.slice(0, 60)) {
            const title = clean(block.match(/<title[^>]*>([\s\S]*?)<\/title>/i)?.[1] ?? "");
            const linkTag = block.match(/<link[^>]*>([\s\S]*?)<\/link>/i)?.[1] ?? "";
            const href = block.match(/<link[^>]+href=["']([^"']+)/i)?.[1] ?? "";
            const link = safeUrl(href || clean(linkTag), base);
            const excerpt = clean(block.match(/<(description|summary|content:encoded)[^>]*>([\s\S]*?)<\/(description|summary|content:encoded)>/i)?.[2] ?? "");
            if (title && link && keywords.test(title + " " + excerpt)) candidates.push({ title, link: link.toString(), excerpt });
          }
        } else {
          const anchors = html.match(/<a\b[^>]*href=["'][^"']+["'][^>]*>[\s\S]*?<\/a>/gi) ?? [];
          for (const anchor of anchors.slice(0, 700)) {
            const href = anchor.match(/href=["']([^"']+)["']/i)?.[1] ?? "";
            const title = clean(anchor);
            const link = safeUrl(href, base);
            if (!link || link.hostname !== base.hostname || !title || title.length < 12 || title.length > 180 || !keywords.test(title) || blockedDefault.test(title)) continue;
            candidates.push({ title, link: link.toString(), excerpt: title });
          }
        }
        const unique = new Map<string, {title:string;link:string;excerpt:string}>();
        for (const item of candidates) unique.set(item.link.split("#")[0], item);
        const batch = [...unique.values()].slice(0, 30);
        found += batch.length;
        let sourceAdded = 0, sourceDuplicates = 0;
        for (const item of batch) {
          const blocked = Array.isArray(source.blocked_terms) && source.blocked_terms.some((term: string) => (item.title + " " + item.excerpt).toLowerCase().includes(String(term).toLowerCase()));
          if (blocked) continue;
          const title = item.title.trim().slice(0, 180);
          const summary = (item.excerpt || title).slice(0, 500);
          if (title.length < 5 || summary.trim().length < 10) continue;
          const audience = ["pre_university", "prevarsity"].includes(String(source.audience)) ? "prevarsity" : (["tertiary", "all"].includes(String(source.audience)) ? String(source.audience) : "all");
          const row = {
            title, slug: slugFor(item.link), summary, body: summary,
            news_type: categoryType(title + " " + summary, String(source.source_category ?? "")),
            audience, institution_id: source.institution_id ?? null,
            source_name: source.source_name, source_url: item.link,
            verification_status: "pending", editorial_status: "pending_review",
            editorial_summary: "Automatically collected; administrator verification required.",
            source_excerpt: summary, source_published_at: null,
            published: false, created_by: auth.user.id, updated_by: auth.user.id,
          };
          const { data: inserted, error: insertError } = await admin.from("academic_news").upsert(row, { onConflict: "slug", ignoreDuplicates: true }).select("id");
          if (insertError) throw insertError;
          if (inserted?.length) { sourceAdded++; added++; } else { sourceDuplicates++; duplicates++; }
        }
        await admin.from("lenora_education_sources").update({
          last_checked_at: new Date().toISOString(), last_run_at: new Date().toISOString(),
          last_status: "success", last_error: null, last_items_found: batch.length,
          last_items_added: sourceAdded, updated_at: new Date().toISOString(),
        }).eq("id", source.id);
        details.push({ source: source.source_name, status: "success", found: batch.length, added: sourceAdded, duplicates: sourceDuplicates });
      } catch (error) {
        failed++;
        const message = error instanceof Error ? error.message : "Source scan failed";
        await admin.from("lenora_education_sources").update({
          last_checked_at: new Date().toISOString(), last_run_at: new Date().toISOString(),
          last_status: "error", last_error: message.slice(0, 500), last_items_found: 0,
          last_items_added: 0, updated_at: new Date().toISOString(),
        }).eq("id", source.id);
        details.push({ source: source.source_name, status: "error", reason: message });
      }
    }
    return Response.json({ checked, found, added, duplicates, failed, details }, { headers: cors });
  } catch (error) {
    console.error("Education news scan failed", error);
    return Response.json({ error: error instanceof Error ? error.message : "Could not scan sources" }, { status: 500, headers: cors });
  }
});