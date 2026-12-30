import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const db=createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,{auth:{persistSession:false,autoRefreshToken:false}});

const KEYWORDS=/\b(admission|post[- ]?utme|screening|direct entry|utme|jamb|waec|wassce|neco|ssce|nabteb|ijmb|jupeb|examination|exam timetable|registration|result|scholarship|academic calendar|resumption|matriculation|application form|school fees|cut[- ]?off mark|mock exam|nelfund|student loan|upkeep|disbursement|nans|student union|nysc|mobilization|call[- ]?up|corps members?|siwes|asuu|bursary|allowance|university|universities|varsity|varsities|polytechnic|polytechnics|college of education|nuc|tetfund|lecturer|professor|convocation|campus|faculty|department|tuition|research grant|academic policy)\b/i;
const DATE_HINT=/\b(date|deadline|schedule|timetable|registration|commence|commences|begins|starts|ends|extended|extension|released|result released|admission list|application|screening|cut[- ]?off|payment|disbursement|upkeep|loan|allowance|mobilization|call[- ]?up|orientation|camp|strike|press release|announcement|update|nysc|corps members?)\b/i;
function decode(s:string){return s.replace(/&nbsp;/gi," ").replace(/&amp;/gi,"&").replace(/&quot;/gi,'"').replace(/&#39;|&apos;/gi,"'").replace(/&lt;/gi,"<").replace(/&gt;/gi,">").replace(/&#(\d+);/g,(_,n)=>String.fromCharCode(Number(n))).replace(/&#x([0-9a-f]+);/gi,(_,n)=>String.fromCharCode(parseInt(n,16)));}
function clean(s:string){return decode(s.replace(/<script[\s\S]*?<\/script>/gi," ").replace(/<style[\s\S]*?<\/style>/gi," ").replace(/<[^>]+>/g," ")).replace(/\s+/g," ").trim();}
function articleText(html:string):string{
 const stripped=html.replace(/<script[\s\S]*?<\/script>/gi," ").replace(/<style[\s\S]*?<\/style>/gi," ").replace(/<(nav|header|footer|aside|form|noscript)\b[\s\S]*?<\/\1>/gi," ");
 const blocks=[...stripped.matchAll(/<(article|main)\b[^>]*>([\s\S]*?)<\/\1>/gi)].map(m=>clean(m[2])).filter(t=>t.length>250);
 return (blocks.sort((x,y)=>y.length-x.length)[0]||clean(stripped)).slice(0,50000);
}
function canonical(raw:string,base:string,host:string):string|null{try{const u=new URL(raw,base);const sameHost=u.hostname===host||u.hostname.endsWith("."+host);const officialNyscSocial=host==="nysc.gov.ng"&&["facebook.com","www.facebook.com","web.facebook.com"].includes(u.hostname)&&u.pathname.startsWith("/officialnysc/posts/");if(u.protocol!=="https:"||(!sameHost&&!officialNyscSocial))return null;u.hash="";for(const k of ["utm_source","utm_medium","utm_campaign","fbclid"])u.searchParams.delete(k);return u.toString();}catch{return null;}}
function extractImage(html:string,base:string):string|null{
 const raw=html.match(/<meta[^>]+(?:property|name)=["'](?:og:image|twitter:image)["'][^>]+content=["']([^"']+)["']/i)?.[1]
  ?? html.match(/<meta[^>]+content=["']([^"']+)["'][^>]+(?:property|name)=["'](?:og:image|twitter:image)["']/i)?.[1];
 if(!raw)return null;
 try{const u=new URL(decode(raw),base);if(u.protocol!=="https:"||u.username||u.password)return null;return u.toString().slice(0,2000);}catch{return null;}
}
function candidates(content:string,base:string,host:string,source:any){
 const out:{title:string,url:string,summary:string}[]=[];
 const add=(title:string,rawUrl:string,summary:string,contextText:string)=>{title=title.trim().replace(/\s+/g," ");if((source.blocked_terms??[]).some((term:string)=>term&&((title+" "+contextText).toLowerCase().includes(term.toLowerCase())))||/\b(testimonial|success stor(y|ies)|impact stor(y|ies))\b/i.test(title)||/^(nysc )?(orientation camp address|registration support|support lines|guidelines for mobilization|registration of cybercafes|mission( & vision)?|directorate headquarters|service year|information on nysc certificate)/i.test(title))return;if(title.length<12||title.length>180||!KEYWORDS.test(title)||!DATE_HINT.test(title+" "+contextText))return;const years=[...contextText.matchAll(/\b(20\d{2})\b/g)].map(x=>Number(x[1]));if(years.length&&Math.max(...years)<new Date().getFullYear())return;const url=canonical(rawUrl,base,host);if(!url||out.some(x=>x.url===url))return;let s=summary.trim();if(s.length<10)s=title+". Open the original official announcement for details.";out.push({title,url,summary:s.slice(0,500)});};
 for(const a of content.match(/<a\b[^>]*>[\s\S]*?<\/a>/gi)??[]){const href=a.match(/\bhref\s*=\s*["']([^"']+)["']/i)?.[1];if(!href)continue;const at=content.indexOf(a);const left=content.slice(Math.max(0,at-1800),at);const headings=[...left.matchAll(/<h[1-6]\b[^>]*>([\s\S]*?)<\/h[1-6]>/gi)];const anchorTitle=clean(a.replace(/<a\b[^>]*>/i,"").replace(/<\/a>/i,""));const headingTitle=headings.length?clean(headings[headings.length-1][1]):"";const slugTitle=decode(new URL(href,base).pathname.split("/").filter(Boolean).pop()||"").replace(/[-_]+/g," ").split(" ").map((word:string)=>word.length>2?word[0].toUpperCase()+word.slice(1):word).join(" ");const title=KEYWORDS.test(anchorTitle)&&anchorTitle.length>20?anchorTitle:(host==="nanshq.org"?slugTitle:headingTitle);const ends=[content.indexOf("</article>",at),content.indexOf("</li>",at)].filter(n=>n>at&&n-at<2500);const end=ends.length?Math.min(...ends):Math.min(content.length,at+a.length+900);const context=content.slice(at,end);add(title,href,clean(context),clean(context));}
 for(const m of content.matchAll(/\[([^\]]{12,180})\]\((https?:\/\/[^)\s]+)\)/g)){const at=m.index??0;const excerpt=content.slice(Math.max(0,at-500),Math.min(content.length,at+1000));add(m[1],m[2],excerpt.replace(/[#>*_]/g," "),excerpt);}
 // Some official portals publish the important date as a heading with a generic download button.
 // Capture those headings too, using a stable content fingerprint to avoid repeat posts.
 for(const h of content.matchAll(/<h[1-6]\b[^>]*>([\s\S]*?)<\/h[1-6]>/gi)){
  const title=clean(h[1]);if(title.length<12||title.length>180||!KEYWORDS.test(title)||!DATE_HINT.test(title))continue;
  const at=h.index??0;const excerpt=content.slice(at,Math.min(content.length,at+2600));const text=clean(excerpt);
  const slug=title.toLowerCase().replace(/[^a-z0-9]+/g,"-").replace(/^-|-$/g,"");const links=[...excerpt.matchAll(/<a\b[^>]*href\s*=\s*["']([^"']+)["']/gi)].map(x=>x[1]);let link=links.find(candidate=>{const normalized=candidate.toLowerCase().replace(/[^a-z0-9]+/g,"-");const tokens=slug.split("-").filter(t=>t.length>3);return tokens.filter(t=>normalized.includes(t)).length>=Math.min(3,tokens.length);});
  if(!link)continue;
  add(title,link,text,text);
 }
 return out.slice(0,25);
}
function category(t:string){if(/scholarship|bursary|grant/i.test(t))return"scholarship";if(/deadline|extended|extension|closes|closing date/i.test(t))return"deadline";if(/admission|post[- ]?utme|screening|cut[- ]?off|direct entry/i.test(t))return"admission";if(/jamb|utme|waec|wassce|neco|nabteb|ijmb|jupeb|exam|timetable|result/i.test(t))return"exam_update";return"general";}
function audienceFor(source:any,item:any):string{
 const title=(item.title+" "+item.summary).toLowerCase();
 if(source.institution_id)return "all";
 if(source.audience==="pre_university")return "prevarsity";
 if(source.audience==="tertiary")return "tertiary";
 const pre=/\b(jamb|utme|direct entry|waec|wassce|neco|ssce|nabteb|ijmb|jupeb|post[- ]?utme|post utme|admission screening|cut[- ]?off mark|o.?level|jamb registration|cbt examination|exam registration|school certificate)\b/i.test(title);
 const tertiary=/\b(nelfund|student loan|student upkeep|nans|nysc|siwes|asuu|university|universities|varsity|varsities|polytechnic|polytechnics|college of education|nuc|tetfund|undergraduate|campus|semester|matriculation|convocation|academic staff|lecturer|professor|student union|bursary|tertiary institution|higher institution|research grant|academic calendar|industrial training)\b/i.test(title);
 if(pre&&tertiary)return "all";
 if(pre)return "prevarsity";
 if(tertiary)return "tertiary";
 return "all";
}
Deno.serve(async req=>{
 if(req.method!=="POST")return new Response("Method not allowed",{status:405});
 const {data:expectedSecret,error:secretError}=await db.rpc("lenora_get_education_monitor_secret");
 if(secretError||!expectedSecret)return Response.json({error:"Education monitor authentication is not configured"},{status:500});
 const monitorSecret=req.headers.get("x-lenora-monitor-secret");
 if(monitorSecret!==expectedSecret){
  const authorization=req.headers.get("Authorization");
  const anonKey=Deno.env.get("SUPABASE_ANON_KEY")??Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if(!authorization||!anonKey)return Response.json({error:"Unauthorized"},{status:401});
  const userClient=createClient(Deno.env.get("SUPABASE_URL")!,anonKey,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
  const {data:authData,error:authError}=await userClient.auth.getUser();
  if(authError||!authData.user)return Response.json({error:"A valid signed-in admin session is required"},{status:401});
  const {data:profile,error:profileError}=await db.from("profiles").select("role,roles,is_suspended").eq("id",authData.user.id).maybeSingle();
  if(profileError)throw profileError;
  const roles=Array.isArray(profile?.roles)?profile.roles:[profile?.role];
  if(!profile||profile.is_suspended===true||!roles.some((role:string)=>["super_admin","admin","moderator","institution_admin"].includes(String(role))))return Response.json({error:"Administrator permission required"},{status:403});
 }
 const started=new Date().toISOString();
 let requestedDomains:string[]=[];
 try{const payload=await req.json();if(Array.isArray(payload?.source_domains))requestedDomains=payload.source_domains.filter((x:any)=>typeof x==="string").slice(0,10);}catch{}
 let sourceQuery=db.from("lenora_education_sources").select("*").eq("enabled",true).limit(30);
 if(requestedDomains.length)sourceQuery=sourceQuery.in("source_domain",requestedDomains);
 const {data:sources,error}=await sourceQuery;
 if(error)return Response.json({error:error.message},{status:500});
 const report=[];
 for(const source of sources??[]){
  const last=source.last_checked_at?new Date(source.last_checked_at).getTime():0;
  if(Date.now()-last<source.check_interval_minutes*60000)continue;
  let found=0,added=0,status="success",err:string|null=null;
  try{
   const target=new URL(source.source_url);
   const controller=new AbortController();const timer=setTimeout(()=>controller.abort(),15000);
   const response=await fetch(source.source_url,{signal:controller.signal,headers:{"User-Agent":"Mozilla/5.0 (compatible; LenoraEducationMonitor/1.0)","Accept":"text/html,application/xhtml+xml"},redirect:"follow"});
   clearTimeout(timer);
   let content="";
   if(response.ok){
    const final=new URL(response.url);
    if(final.protocol!=="https:"||(final.hostname!==source.source_domain&&!final.hostname.endsWith("."+source.source_domain)))throw new Error("Redirected outside registered source domain");
    content=await response.text();
   }else if([403,429,530].includes(response.status)){
    // Treat access denials and rate limits as hard blocks. Never use a proxy
    // or reader service to get around a university/publisher access restriction.
    throw new Error("Access blocked by source (HTTP "+response.status+"); configure another public channel.");
   }else if([502,503,504].includes(response.status)){
    const proxyUrl="https://r.jina.ai/http://"+target.host+target.pathname+target.search;
    const proxy=await fetch(proxyUrl,{headers:{"User-Agent":"LenoraEducationMonitor/1.0","Accept":"text/plain"},signal:AbortSignal.timeout(20000)});
    if(!proxy.ok)throw new Error("Origin HTTP "+response.status+"; public text-reader fallback HTTP "+proxy.status);
    content=await proxy.text();
   }else throw new Error("HTTP "+response.status);
   content=content.slice(0,1_500_000);
   const items=candidates(content,source.source_url,source.source_domain,source);found=items.length;
   for(const item of items){
    const {data:existing}=await db.from("academic_news").select("id,body").eq("source_url",item.url).maybeSingle();
    const audience=audienceFor(source,item);
    const type=category(item.title);
    let imageUrl:string|null=null;
    try{
     const articleResponse=await fetch(item.url,{headers:{"User-Agent":"Mozilla/5.0 (compatible; LenoraEducationMonitor/1.0)","Accept":"text/html,application/xhtml+xml"},signal:AbortSignal.timeout(12000),redirect:"follow"});
     if(articleResponse.ok){
      const articleFinal=new URL(articleResponse.url);
      if(articleFinal.protocol==="https:"&&(articleFinal.hostname===source.source_domain||articleFinal.hostname.endsWith("."+source.source_domain))){
       const articleHtml=(await articleResponse.text()).slice(0,1500000);
       imageUrl=extractImage(articleHtml,item.url);
      }
     }
    }catch(articleError){console.warn("Article image metadata fallback",item.url,String(articleError));}
    // Store only a short source excerpt. Full publisher articles are not copied into Lenora.
    const sourceExcerpt=(item.summary||item.title).replace(/\\s+/g," ").slice(0,500);
    if(existing){
     if(imageUrl){
      const {error:updateError}=await db.from("academic_news").update({image_url:imageUrl}).eq("id",existing.id).is("image_url",null);
      if(!updateError)added++;
     }
     continue;
    }
    const {error:insertError}=await db.from("academic_news").upsert({
     title:item.title.slice(0,180),summary:sourceExcerpt,body:"",source_excerpt:sourceExcerpt,
     image_url:imageUrl,news_type:type,audience,source_name:source.source_name,source_url:item.url,
     institution_id:source.institution_id??null,tags:[source.source_category,type,"automatically-collected"],
     verification_status:"pending",editorial_status:"pending_review",published:false,
     published_at:new Date().toISOString()
    },{onConflict:"source_url",ignoreDuplicates:true});
    if(!insertError)added++;else console.error("Insert failed",item.url,insertError.message);
   }
  }catch(e){err=e instanceof Error?e.message:String(e);status=/Access blocked by source|HTTP 403|HTTP 429|HTTP 530/i.test(err)?"blocked":"error";}
  const completedAt=new Date().toISOString();
  await db.from("lenora_education_sources").update({last_checked_at:completedAt,last_run_at:completedAt,last_items_found:found,last_items_added:added,last_status:status,last_error:err,updated_at:completedAt}).eq("id",source.id);
  // Promote a fallback to reachable only after this registered URL has been
  // fetched successfully by the collector; configuration alone is not proof.
  await db.from("lenora_university_source_coverage").update({
   fallback_status:status==="success"?"available":"partial",
   last_verified_at:completedAt,
   updated_at:completedAt
  }).contains("fallback_urls",[source.source_url]);
  await db.from("lenora_education_monitor_runs").insert({source_id:source.id,source_name:source.source_name,source_url:source.source_url,status,items_found:found,items_added:added,error_message:err,started_at:started,completed_at:new Date().toISOString()});
  report.push({source:source.source_name,status,found,added,error:err});
 }
 return Response.json({ok:true,mode:"rule-based-no-AI",checkedAt:new Date().toISOString(),sourcesProcessed:report.length,report});
});
