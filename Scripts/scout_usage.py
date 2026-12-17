"""Private local report. Requires the site owner's authenticated Wrangler session."""
import datetime as dt
import json
from pathlib import Path
import subprocess
import webbrowser
import sys
import re
import os

root=Path(__file__).resolve().parents[1]
os.chdir(root)
def load(*args):
    return json.loads(subprocess.check_output(args, timeout=60, text=True))
sql="SELECT day,event,hits FROM totals WHERE day>=date('now','-89 days') ORDER BY day DESC"
data=load("npx","--yes","wrangler","d1","execute","scout-usage","--remote","--command",sql,"--json")[0]["results"]
counts={}
for row in data:
    if re.fullmatch('[a-z_-]+',row['event']) and re.fullmatch(r'\d{4}-\d\d-\d\d',row['day']):
        counts.setdefault(row['day'],{})[row['event']]=int(row['hits'])
artifacts={}
try:
    releases=load("gh","api","repos/Joeal64/scout/releases?per_page=20")
    for release in releases:
        if release['draft'] or release['prerelease']:continue
        assets={a['name']:a['download_count'] for a in release['assets'] if re.fullmatch(r'Scout-[\w.-]+\.(?:zip|dmg|exe)',a['name'])}
        if assets:
            artifacts.update(assets)
            break
except (OSError,ValueError,subprocess.SubprocessError):
    print("Release counts unavailable.")
now=dt.datetime.now(dt.timezone.utc)
page="""<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline';style-src 'unsafe-inline'">
<title>Scout · Owner dashboard</title>
<style>
*{box-sizing:border-box}body{margin:40px auto;padding:0 24px;max-width:1060px;background:#f7f7f4;color:#17221e;font:15px/1.5 system-ui}h1{font-size:36px;margin:12px 0 0;letter-spacing:-1.3px}h2{font-size:19px;margin:0 0 10px}p,small{color:#56665f}select{float:right;padding:8px;background:white;border-radius:8px}article{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:18px}section{border:1px solid #e3e5e0;border-radius:14px;padding:20px;background:white;margin:16px 0}strong{font-size:30px;display:block}.row{display:flex;justify-content:space-between;padding:8px 0;border-top:1px solid #eee;gap:12px;overflow-wrap:anywhere}#chart{display:flex;height:120px;gap:3px;align-items:end}#chart div{background:#167957;flex:1;min-height:1px;border-radius:3px 3px 0 0}#chart div:hover{background:#102e24}header{font-weight:600;color:#167957}footer{margin-bottom:18px}
</style>
<header>SCOUT &nbsp; / &nbsp; PRIVATE REPORT</header>
<select id="range"><option value="1">Today</option><option value="7">7 days</option><option selected value="30">30 days</option><option value="90">90 days</option></select>
<h1>Website &amp; adoption</h1>
<p>Updated STAMP UTC. Open Scout Usage.command for fresh totals.</p>
<article id="headline"></article>
<section><h2>Page loads by day</h2><div id="chart"></div><small id="dates"></small></section>
<article><section><h2>Website activity</h2><div id="web"></div></section><section><h2>Opt-in app usage</h2><div id="app"></div><p>Scan days count one per participating installation per active day. First events start when sharing is enabled.</p></section></article>
<section><h2>Latest public release · GitHub downloads</h2><div id="files"></div><p>Lifetime downloads for these files, including repeated downloads and updates. Separate from site clicks.</p></section>
<footer>These are event totals. No visitor IDs, unique user counts or individual journeys. Bots or blocked scripts can affect counts. Days before activation have no data.</footer>
<script>
const totals=COUNTS,assets=FILES,now=TIME
const el=id=>document.getElementById(id)
const pages={home:'Home',setup:'Install guide',help:'Help',updates:'Updates',privacy:'Privacy',permissions:'Permissions','graduate-jobs-ireland':'Graduate jobs guide'}
const sum=a=>a.reduce((x,y)=>x+y,0)
const row=(text,n)=>'<div class="row">'+text+'<b>'+n+'</b></div>'
el('files').innerHTML=Object.entries(assets).map(([k,v])=>row(k,v)).join('')||'Unavailable'
function render(){
const days=Array.from({length:+el('range').value},(_,i)=>new Date(now-86400000*i).toISOString().slice(0,10)).reverse()
const n=k=>sum(days.map(d=>totals[d]?.[k]||0))
const hits=days.map(d=>sum(Object.keys(pages).map(k=>totals[d]?.[k]||0)))
el('headline').innerHTML=[['Page loads',sum(hits)],['Download clicks',n('download')],['First scans',n('mac-first_scan')+n('windows-first_scan')]].map(([k,v])=>'<section>'+k+'<strong>'+v+'</strong></section>').join('')
el('chart').innerHTML=hits.map((v,i)=>'<div title="'+days[i]+' · '+v+'" style="height:'+100*v/Math.max(1,...hits)+'%"></div>').join('')
el('dates').textContent=days[0]+' — '+days.at(-1)+' UTC'
el('web').innerHTML=Object.entries({...pages,features:'Features clicks',faq:'FAQ clicks',download:'Download clicks'}).map(([k,v])=>row(v,n(k))).join('')
el('app').innerHTML=['mac','windows'].map(p=>Object.entries({first_scan:'First scan',scan_day:'Scan days',first_save:'First tracked role'}).map(([k,v])=>row((p==='mac'?'Mac':'Windows')+' · '+v,n(p+'-'+k))).join('')).join('')
}
el('range').onchange=render;render()
</script>"""
file=root/'build'/'Scout usage.html'
file.parent.mkdir(exist_ok=True)
file.write_text(page.replace('STAMP',now.strftime('%Y-%m-%d %H:%M')).replace('COUNTS',json.dumps(counts)).replace('FILES',json.dumps(artifacts)).replace('TIME',str(int(now.timestamp()*1000))))
file.chmod(0o600)
print(file)
if '--no-open' not in sys.argv:webbrowser.open(file.as_uri())
