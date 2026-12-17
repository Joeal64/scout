// Write-only daily totals. Never persist request metadata or arbitrary input.
const website = new Set(["home","setup","updates","help","privacy","permissions","graduate-jobs-ireland","download","features","faq"])
const app = /^(mac|windows)-(first_scan|scan_day|first_save)$/
export async function onRequest({request,env}) {
 const reply=status=>new Response(null,{status,headers:{"Cache-Control":"no-store"}})
 if(request.method!=="POST")return reply(405)
 if(request.body && request.headers.get("content-length")!=="0")return reply(400)
 const url=new URL(request.url),event=request.headers.get("X-Scout-Event")||""
 if(url.search || (!website.has(event)&&!app.test(event)))return reply(400)
 const origin=request.headers.get("origin")
 if((origin&&origin!==url.origin)||(website.has(event)&&origin!==url.origin))return reply(403)
 if(request.headers.get("dnt")==="1"||request.headers.get("sec-gpc")==="1")return reply(204)
 // Preview deployments and automated checks never contribute to production totals.
 if(url.hostname!=="usescout.pages.dev")return reply(204)
 try{
 await env.USAGE.prepare("INSERT INTO totals(event) VALUES (?) ON CONFLICT(day,event) DO UPDATE SET hits=hits+1").bind(event).run()
 return reply(204)
 }catch{return reply(503)}
}
