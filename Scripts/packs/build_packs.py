import json, os, time, concurrent.futures as cf, urllib.request
S = os.environ.get("EXTRA_BOARDS_DIR", "")
UA = {'User-Agent': 'Scout/0.2 (+https://github.com/Joeal64/scout)'}
packs = {
 "Big tech": ["greenhouse:stripe","greenhouse:databricks","greenhouse:cloudflare","greenhouse:dropbox","greenhouse:airbnb","greenhouse:pinterest","greenhouse:reddit","greenhouse:discord","greenhouse:figma","greenhouse:twilio","greenhouse:mongodb","greenhouse:datadog","greenhouse:okta","greenhouse:elastic","greenhouse:gitlab","greenhouse:hubspot","greenhouse:zscaler","greenhouse:squarespace","greenhouse:asana","greenhouse:airtable","greenhouse:lyft","greenhouse:robinhood","greenhouse:coinbase","greenhouse:affirm","greenhouse:samsara","greenhouse:roblox","greenhouse:unity3d","greenhouse:toast","greenhouse:intercom","greenhouse:zendesk","greenhouse:yext","greenhouse:pagerduty","greenhouse:newrelic","greenhouse:confluent","greenhouse:hashicorp","greenhouse:snowflake","lever:palantir","lever:spotify","greenhouse:canva","greenhouse:atlassian","greenhouse:doordash","greenhouse:instacart","greenhouse:grammarly","greenhouse:duolingo","greenhouse:nvidia","greenhouse:twitch","greenhouse:vercel","greenhouse:fivetran","greenhouse:sentry"],
 "AI companies": ["greenhouse:anthropic","greenhouse:scaleai","ashby:openai","ashby:cohere","greenhouse:mistral","ashby:perplexity","ashby:elevenlabs","greenhouse:huggingface","ashby:synthesia","greenhouse:deepmind","ashby:langchain","ashby:runway","greenhouse:stabilityai","ashby:poolside","ashby:harvey","ashby:cursor","greenhouse:wandb","ashby:pinecone","greenhouse:characterai","ashby:sierra","ashby:decagon","greenhouse:glean","ashby:writer","greenhouse:dataiku","greenhouse:graphcore","ashby:lovable","ashby:n8n","ashby:replit","ashby:modal","ashby:baseten","ashby:together-ai","ashby:fireworks-ai","ashby:anysphere"],
 "Fintech and banking": ["greenhouse:revolut","greenhouse:monzo","greenhouse:wise","ashby:wise","greenhouse:n26","greenhouse:klarna","greenhouse:adyen","greenhouse:checkoutcom","greenhouse:gocardless","greenhouse:starlingbank","greenhouse:plaid","greenhouse:brex","greenhouse:ramp","ashby:ramp","greenhouse:chime","greenhouse:sumup","greenhouse:mollie","greenhouse:traderepublic","greenhouse:bunq","lever:qonto","greenhouse:truelayer","greenhouse:paddle","greenhouse:marqeta","greenhouse:carta","greenhouse:mercury","ashby:mercury","greenhouse:nubank","greenhouse:flywire","greenhouse:remitly","greenhouse:payoneer","greenhouse:fireblocks","greenhouse:circle","greenhouse:kraken","ashby:kraken.com","greenhouse:bitpanda","greenhouse:solarisbank","greenhouse:wealthsimple"],
 "Trading and quant": ["greenhouse:janestreet","greenhouse:hudsonrivertrading","greenhouse:imc","greenhouse:citadel","greenhouse:citadelsecurities","greenhouse:optiver","greenhouse:jumptrading","greenhouse:drw","greenhouse:twosigma","greenhouse:squarepointcapital","greenhouse:gresearch","greenhouse:flowtraders","greenhouse:tower-research","greenhouse:towerresearchcapital","greenhouse:aquaticcapitalmanagement","greenhouse:virtu","greenhouse:xtxmarkets","greenhouse:maven","greenhouse:qube","lever:susquehanna","greenhouse:radix","greenhouse:mako","greenhouse:da-vinci","greenhouse:sigma"],
 "Ireland": ["greenhouse:intercom","greenhouse:wayflyer","ashby:wayflyer","greenhouse:tines","ashby:tines","greenhouse:fenergo","greenhouse:workvivo","greenhouse:flipdish","greenhouse:manna","greenhouse:fire","greenhouse:huckletree","greenhouse:soapbox","ashby:soapboxlabs","greenhouse:lettsgetchecked","greenhouse:letsgetchecked","greenhouse:boxever","greenhouse:evervault","ashby:evervault","greenhouse:nory","ashby:nory","greenhouse:jentic","ashby:jentic","greenhouse:bluescape","greenhouse:outmin","greenhouse:pointy","greenhouse:aylien","greenhouse:solidroad","ashby:solidroad","greenhouse:nium","greenhouse:fexco","greenhouse:squarespace","greenhouse:hubspot","greenhouse:stripe","greenhouse:workday","greenhouse:zalando","greenhouse:datadog","greenhouse:mastercard"],
 "UK and Europe startups": ["greenhouse:deliveroo","greenhouse:skyscanner","greenhouse:transferwise","greenhouse:babylon","greenhouse:cleo","ashby:cleo","greenhouse:thought-machine","greenhouse:thoughtmachine","greenhouse:improbable","greenhouse:depop","greenhouse:bloomandwild","greenhouse:yoti","greenhouse:onfido","greenhouse:tractable","greenhouse:cera","greenhouse:zego","greenhouse:paddle","greenhouse:sorare","greenhouse:alan","ashby:alan","greenhouse:doctolib","greenhouse:backmarket","greenhouse:contentsquare","greenhouse:mirakl","greenhouse:pennylane","greenhouse:spendesk","greenhouse:personio","greenhouse:celonis","greenhouse:getyourguide","greenhouse:hellofresh","greenhouse:delivery-hero","greenhouse:flix","greenhouse:gorillas","greenhouse:wolt","greenhouse:supercell","greenhouse:miro","greenhouse:messagebird","greenhouse:bolt","greenhouse:pipedrive","greenhouse:wefox","greenhouse:taxfix","greenhouse:sennder","greenhouse:contentful","greenhouse:typeform","greenhouse:glovo","greenhouse:cabify","greenhouse:factorial","ashby:factorial","greenhouse:travelperk","greenhouse:paack","greenhouse:ocadogroup","greenhouse:arm","greenhouse:octopusenergy","greenhouse:multiverse","greenhouse:synthesia","greenhouse:gousto","greenhouse:farfetch","greenhouse:improbableio"],
}
packs["Big tech"] += ["smartrecruiters:Canva", "smartrecruiters:ServiceNow"]
packs["AI companies"] += ["workable:huggingface"]
packs["Fintech and banking"] += ["smartrecruiters:Wise", "workable:starling-bank"]
packs["Ireland"] += ["smartrecruiters:Version1"]
packs["Large European employers"] = ["smartrecruiters:" + t for t in "AbbVie Alten BoschGroup CERN Continental DeliveryHero Devoteam Endava Entain Experian Freshworks Intuitive Nagarro1 Nexthink NielsenIQ SIXT SopraSteria1 Ubisoft2 Version1 WesternDigital".split()]
# Add every Greenhouse/Lever/Ashby board from earlier scans to "More companies"
more = []
for f in ['boards.json','boards_west.json']:
    try:
        for row in json.load(open(os.path.join(S, f))):
            ats, tok = row[0], row[1]
            if ats in ('greenhouse','lever','ashby'): more.append(f"{ats}:{tok}")
    except Exception: pass
packs["More companies"] = more

WORKDAY = """Accenture|accenture.wd103/AccentureCareers
Adobe|adobe.wd5/external_experienced
Allstate|allstate.wd5/allstate_careers
Analog Devices|analogdevices.wd1/External
Autodesk|autodesk.wd1/Ext
Barclays|barclays.wd3/External_Career_Site_Barclays
Broadridge|broadridge.wd5/Careers
Cisco|cisco.wd5/Cisco_Careers
Citi|citi.wd5/2
Clearwater Analytics|clearwateranalytics.wd1/Clearwater_Analytics_Careers
CrowdStrike|crowdstrike.wd5/crowdstrikecareers
Deloitte Ireland (early careers)|deloitteie.wd3/Early_Careers
DXC Technology|dxctechnology.wd1/DXCJobs
eBay|ebay.wd5/apply
Euronext|hrhub.wd3/Euronext_Career_Page
Fidelity Investments|fmr.wd1/FidelityCareers
FIS|fis.wd5/SearchJobs
Guidewire|guidewire.wd5/external
Hewlett Packard Enterprise|hpe.wd5/ACJobSite
HP|hp.wd5/ExternalCareerSite
Intel|intel.wd1/External
IQVIA|iqvia.wd1/IQVIA
LSEG|lseg.wd3/Careers
LSEG (graduates)|lseg.wd3/Graduate_Careers
Mastercard|mastercard.wd1/CorporateCareers
Northern Trust|ntrs.wd1/northerntrust
NVIDIA|nvidia.wd5/NVIDIAExternalCareerSite
Palo Alto Networks|paloaltonetworks.wd5/panwexternalcareers
PayPal|paypal.wd1/jobs
Pfizer|pfizer.wd1/PfizerCareers
Proofpoint|proofpoint.wd5/ProofpointCareers
RELX|relx.wd3/relx
S&P Global|spgi.wd5/SPGI_Careers
Salesforce|salesforce.wd12/External_Career_Site
Salesforce (new grads)|salesforce.wd12/Futureforce_NewGradRoles
State Street|statestreet.wd1/Global
Stryker|stryker.wd1/StrykerCareers
Unum|unum.wd1/External
Visa|visa.wd5/Visa
Visa (early careers)|visa.wd5/Visa_Early_Careers
Workday|workday.wd5/Workday
Zendesk|zendesk.wd1/zendesk"""
packs["Big employers on Workday"] = ["workday:" + l.split('|')[1] for l in WORKDAY.split('\n')]
workday_names = {l.split('|')[1]: l.split('|')[0] for l in WORKDAY.split('\n')}

def check(key):
    ats, tok = key.split(':', 1)
    if ats == 'workday':      # needs a POST, and is read slowly
        host, site = tok.split('/')
        try:
            time.sleep(0.6)
            r = urllib.request.Request(f"https://{host}.myworkdayjobs.com/wday/cxs/{host.split('.')[0]}/{site}/jobs", headers={**UA, 'Content-Type': 'application/json'},
                                       data=json.dumps(dict(appliedFacets={}, limit=1, offset=0, searchText='')).encode())
            return key, json.loads(urllib.request.urlopen(r, timeout=20).read()).get('total', 0), workday_names[tok]
        except Exception: return key, -1, None
    url = {'greenhouse': f'https://boards-api.greenhouse.io/v1/boards/{tok}/jobs',
           'lever': f'https://api.lever.co/v0/postings/{tok}?mode=json',
           'smartrecruiters': f'https://api.smartrecruiters.com/v1/companies/{tok}/postings?limit=1',
           'workable': f'https://apply.workable.com/api/v1/widget/accounts/{tok}',
           'ashby': f'https://api.ashbyhq.com/posting-api/job-board/{tok}'}[ats]
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=20) as r:
            d = json.loads(r.read().decode('utf-8', 'replace'))
        n = (d.get('totalFound') or len(d.get('jobs', []))) if isinstance(d, dict) else len(d)
        name = d.get('name') if ats == 'workable' else ((d.get('content') or [{}])[0].get('company') or {}).get('name') if ats == 'smartrecruiters' else None
        if ats == 'greenhouse':
            try:
                with urllib.request.urlopen(urllib.request.Request(f'https://boards-api.greenhouse.io/v1/boards/{tok}', headers=UA), timeout=20) as r2:
                    name = json.loads(r2.read()).get('name')
            except Exception: pass
        return key, n, name
    except Exception:
        return key, -1, None

allkeys = sorted({k for v in packs.values() for k in v})
results = {}
with cf.ThreadPoolExecutor(max_workers=6) as ex:
    for key, n, name in ex.map(check, allkeys):
        results[key] = (n, name)
pretty = lambda tok: tok.replace('-', ' ').replace('.com','').title().replace('Ai', 'AI')
out, used = [], set()
for title, keys in packs.items():
    comps = []
    for k in keys:
        n, name = results.get(k, (-1, None))
        if n <= 0: continue
        ats, tok = k.split(':', 1)
        disp = name or pretty(tok)
        dkey = disp.lower()
        if title == "More companies" and dkey in used: continue
        if any(c['name'].lower() == dkey for c in comps): continue
        comps.append({"name": disp, "ats": ats, "id": tok}); used.add(dkey)
    out.append({"id": title.lower().replace(' and ', '-').replace(' ', '-'), "title": title, "companies": sorted(comps, key=lambda c: c['name'].lower())})
json.dump({"version": 1, "checked": time.strftime('%Y-%m-%d'), "packs": out}, open(os.path.join(os.path.dirname(__file__), 'packs.json'), 'w'), indent=1)
for p in out: print(f"{p['title']:24} {len(p['companies'])}")
print("total unique", len(used), "of", len(allkeys), "checked")
