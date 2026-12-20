#!/usr/bin/env python3
"""Builds Engine/guides.json (bundled with both apps) and docs/guides.json (the copy apps refresh from).

Company lines come from companies.json, or from the opening of the company's Wikipedia page.
Interview guides are hand-written in interviews.json. Run it after editing either one:
    python3 Scripts/guides/build_guides.py            # uses the saved Wikipedia text
    python3 Scripts/guides/build_guides.py --refresh  # asks Wikipedia again, takes about a minute
"""
import datetime, json, os, re, sys, time, urllib.parse, urllib.request
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.join(here, "../..")
load = lambda n: json.load(open(os.path.join(here, n)))
CLEAN = {"Careers at Tide": "Tide", "Chime Financial, Inc": "Chime", "Cleo (US)": "Cleo", "Form3 - External": "Form3", "Five Rings LLC - Careers": "Five Rings", "General Assembly Remote Jobs": "General Assembly", "Wise Worksite Field Sales": "Wise", "Wolt - English": "Wolt", "Deloitte Ireland (early careers)": "Deloitte", "LSEG (graduates)": "LSEG", "Salesforce (new grads)": "Salesforce", "Visa (early careers)": "Visa", "Isar Aerospace SE": "Isar Aerospace", "Krakentech": "Kraken Technologies", "Vestiairecollective": "Vestiaire Collective", "Lightspeedhq": "Lightspeed Commerce", "Lightspeed": "LightSpeed Build Technologies", "Openai": "OpenAI", "Elevenlabs": "ElevenLabs", "Langchain": "LangChain", "RAMP": "Ramp", "Backmarket": "Back Market", "Blablacar": "BlaBlaCar", "Deepl": "DeepL", "N8N": "N8N"}
# Everyday words, or names several companies share. These only match when the job link is on that company's own board or site.
SHARED = "Affirm Alan Asana Bird Carta Chime Cohere Contentful Continental Discord Elastic Faculty Fin Finn Flix Harvey Improbable Intuitive Kraken Lattice Ledger Linear Lovable Malt Marshmallow Mercury Modal Motorway Multiverse Notion Paddle Proton Raisin Ramp Resend Runway Samsara Sierra Snowflake Solaris Toast Tide Writer Visa Unum Mako IMC Wise Relay Alten FIS HP LSEG DRW Showpad Wolt Citi".lower().split()
BOARD = {"greenhouse": "https://job-boards.greenhouse.io/{}", "lever": "https://jobs.lever.co/{}", "ashby": "https://jobs.ashbyhq.com/{}", "smartrecruiters": "https://careers.smartrecruiters.com/{}", "workable": "https://apply.workable.com/{}"}

def board(ats, i):
    if ats == "workday":
        host, _, site = i.partition("/"); return f"https://{host}.myworkdayjobs.com/{site}"
    return BOARD[ats].format(i) if ats in BOARD else ""

def opening(text):
    """The first sentence, without pronunciations and the list of legal names."""
    text = re.sub(r"\s+", " ", text)
    for _ in range(3): text = re.sub(r"\s*\([^()]*\)", "", text)
    text = re.sub(r"\b(U\.S|Inc|Ltd|Corp|Co|St|plc|LLC|No)\.(?=[ ,])", lambda m: m.group(0).replace(".", "\u0001"), text)
    s = re.split(r"(?<=[a-z0-9\"”])\.\s+(?=[A-Z])", text)
    out = s[0] if len(s[0]) > 70 or len(s) < 2 else s[0] + ". " + s[1]
    out = out.replace("\u0001", ".").replace(" ,", ",").strip().rstrip(".") + "."
    return out if len(out) < 330 else out[:320].rsplit(" ", 1)[0] + "…"

def wikipedia(names):
    def api(host, **k):
        u = f"https://{host}/w/api.php?" + urllib.parse.urlencode({**k, "format": "json", "formatversion": 2, "maxlag": 5})
        for i in range(5):
            try:
                r = json.load(urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "ScoutGuides/1.0 (https://github.com/Joeal64/scout)"}), timeout=20))
                if "error" not in r: return r
            except Exception: pass
            time.sleep(2 + 2 * i)
        return {}
    business = re.compile(r"\b(company|companies|corporation|bank|firm|start-?up|platform|software|retailer|manufacturer|provider|organi[sz]ation|business|subsidiary|marketplace|fintech|laborator\w*|conglomerate|publisher|brokerage|network|supermarket|delivery|trading)\b", re.I)
    forms = lambda n: [n, *(n + x for x in (" (company)", " (software)", " (website)", " (bank)", ", Inc.", " Inc.", " Group", " Technologies"))]
    titles = sorted({t for n in names for t in forms(n)}); pages = {}; alias = {}; out = {}
    for i in range(0, len(titles), 20):
        q = api("en.wikipedia.org", action="query", titles="|".join(titles[i:i+20]), redirects=1, prop="extracts|description|pageprops|info", exintro=1, explaintext=1, exlimit=20, inprop="url", ppprop="wikibase_item|disambiguation").get("query", {})
        for x in q.get("normalized", []) + q.get("redirects", []): alias[x["from"]] = x["to"]
        for p in q.get("pages", []):
            if not p.get("missing"): pages[p["title"]] = p
    for n in names:
        for t in forms(n):
            for _ in range(3): t = alias.get(t, t)
            p = pages.get(t)
            if p and "disambiguation" not in p.get("pageprops", {}) and p.get("extract") and business.search(p.get("description", "") + " " + p["extract"][:260]):
                out[n] = {"extract": p["extract"][:700], "page": p["fullurl"], "q": p.get("pageprops", {}).get("wikibase_item", "")}; break
    ids = [v["q"] for v in out.values() if v["q"]]; site = {}
    for i in range(0, len(ids), 50):
        for k, e in api("www.wikidata.org", action="wbgetentities", ids="|".join(ids[i:i+50]), props="claims").get("entities", {}).items():
            c = [x for x in e.get("claims", {}).get("P856", []) if x["rank"] != "deprecated" and "datavalue" in x["mainsnak"] and "P582" not in x.get("qualifiers", {})]
            c.sort(key=lambda x: x["rank"] != "preferred")
            if c: site[k] = c[0]["mainsnak"]["datavalue"]["value"]
    for v in out.values(): v["site"] = site.get(v.pop("q"), "")
    return out

names = {}
for p in json.load(open(os.path.join(root, "Engine/packs.json")))["packs"]:
    for c in p["companies"]:
        raw = c["name"].strip(); names.setdefault(CLEAN.get(raw, raw), {})[(raw, c["ats"], c["id"])] = 1
own = load("companies.json"); talks = load("interviews.json")["guides"]
cache = os.path.join(here, "wikipedia.json")
if "--refresh" in sys.argv:
    json.dump(wikipedia([n for n in names if n not in own["companies"] and n not in own["skip"]]), open(cache, "w"), indent=1, ensure_ascii=False, sort_keys=True)
wiki = json.load(open(cache))
# Explicit profiles also cover companies discovered on general boards.
for n in talks:
    if n in own["companies"]: names.setdefault(n, {})
unknown = [n for n in talks if n not in names]
if unknown: sys.exit("Interview guides for companies that aren't in packs.json: " + ", ".join(unknown))
out, missing = {}, []
for n, boards in sorted(names.items(), key=lambda x: x[0].lower()):
    if n in own["skip"]: continue
    g = {"names": sorted({n, *(r for r, _, _ in boards)}), "boards": sorted({f"{a}/{i}" for _, a, i in boards})}
    if n in own["companies"]: g["summary"], g["website"] = own["companies"][n]
    elif n in wiki: g["summary"], g["website"], g["credit"] = opening(wiki[n]["extract"]), wiki[n]["site"], wiki[n]["page"]
    else: missing.append(n); continue
    jobs = next((b for b in (board(a, i) for _, a, i in boards) if b), "")
    if jobs: g["jobs"] = jobs
    if n.lower() in SHARED: g["shared"] = True
    if n in talks: g["interviews"] = talks[n]
    out[n] = {k: v for k, v in g.items() if v}
data = {"version": 1, "updated": datetime.date.today().isoformat(), "companies": out}
for f in ("Engine/guides.json", "docs/guides.json"):
    json.dump(data, open(os.path.join(root, f), "w"), ensure_ascii=False, separators=(",", ":"))
print(len(out), "companies,", sum("interviews" in g for g in out.values()), "with interview guides,", os.path.getsize(os.path.join(root, "Engine/guides.json")) // 1024, "KB")
if missing: print("No description yet:", ", ".join(missing))
