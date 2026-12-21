"""Run only with the SCOUT_TEST build. All agent calls are fake."""
from pathlib import Path
import tempfile, os, subprocess, time, json, sys
assert Path(sys.argv[1]).name == "scout-test-engine", "Use the test build only"
with tempfile.TemporaryDirectory() as folder:
    root = Path(folder)
    day = "2026-12-14"
    run = root/"runs"/day
    run.mkdir(parents=True)
    (root/"config.json").write_text(json.dumps({"sources":{"arbeitnow":False,"packs":[],"companies":[]},"ai":{"mode":"codex"}}))
    summary = run/"SUMMARY.json"
    summary.write_text(json.dumps({"date":day,"roles":[{"title":"Developer","url":"https://example.org"}],"headline":"Saved","state":"success"}))
    def agent(key,body,signed=True):
        f = root/("fake-"+key)
        # Answers the sign-in check like the real tools, then does whatever the test needs.
        f.write_text("#!/bin/sh\ncase \"$1 $2\" in \"auth status\") echo '{\"loggedIn\": %s}'; exit;; \"login status\") echo \"%s\"; exit;; esac\n"%(("true","Logged in") if signed else ("false","Not logged in"))+body)
        f.chmod(0o700)
    def start(key):
        return subprocess.Popen(["bash","Engine/run.sh",Path(sys.argv[1]).resolve(),root,day,"manual"],
                                env={**os.environ,"SCOUT_DATA":folder,"SCOUT_REVIEW_ONLY":key})
    agent("codex", """echo '{"type":"turn.failed","error":{"message":"You hit your usage limit. Try again at 6:22 PM"}}'
echo PRIVATE_SENTINEL >&2
exit 1""")
    assert start("codex").wait(timeout=10)==0
    s=json.loads(summary.read_text())
    assert s["roles"][0]["unchecked"] and "6:22 PM" in s["agentProblem"],s
    assert "PRIVATE_SENTINEL" not in (root/"ai_usage.jsonl").read_text()
    agent("claude","echo '429 quota PRIVATE_SENTINEL' >&2; exit 1")
    assert start("claude").wait(timeout=10)==0
    assert "ran out" in json.loads(summary.read_text())["agentProblem"]
    assert "PRIVATE_SENTINEL" not in (root/"ai_usage.jsonl").read_text()
    payload=json.dumps({"result":json.dumps({"checked":[{"url":"https://example.org","keep":True,"why":["Fits"]}]})})
    agent("claude","echo '"+payload+"'")
    assert start("claude").wait(timeout=10)==0
    s=json.loads(summary.read_text())
    assert "agentProblem" not in s and s["roles"][0]["why"]==["Fits"] and not (run/"results.json").exists(),s
    fresh={"date":day,"roles":[{"title":"Graduate Developer","url":"https://example.org"}],"headline":"Saved","state":"success"}
    summary.write_text(json.dumps(fresh))
    agent("claude","exec sleep 60")
    p=start("claude")
    time.sleep(1)
    def control(action):
        (run/"control.json").write_text(json.dumps(dict(action=action)))
        time.sleep(.6)
        return json.loads((run/"progress.json").read_text())
    assert control("pause")["state"]=="pausing"
    assert control("resume")["state"]=="running"
    control("stop")
    assert p.wait(timeout=8)==0
    s=json.loads(summary.read_text())
    assert s["state"]=="partial" and len(s["roles"])==1
    # Skip: the AI stops, the matches stay and the run counts as finished.
    summary.write_text(json.dumps(fresh))
    agent("claude","exec sleep 60")
    p=start("claude")
    time.sleep(1)
    control("skip")
    assert p.wait(timeout=8)==0
    s=json.loads(summary.read_text())
    assert s["state"]=="success" and s["roles"][0]["unchecked"] and s["agentProblem"]=="You skipped the AI check for 1 role.",s
    assert json.loads((run/"progress.json").read_text())["state"]=="done"
    # Signed out: say so, keep the roles, and never use the other agent instead.
    calls=root/"calls"
    summary.write_text(json.dumps(fresh))
    used="cat >/dev/null; echo x >> '%s'; "%calls
    agent("codex",used,signed=False); agent("claude",used+"echo '"+payload+"'")
    assert start("codex").wait(timeout=10)==0
    s=json.loads(summary.read_text())
    assert "signed out of Codex" in s["agentProblem"] and s["roles"][0]["unchecked"] and not calls.exists(),s
    (root/"fake-codex").unlink()
    assert start("codex").wait(timeout=10)==0
    s=json.loads(summary.read_text())
    assert "isn’t installed" in s["agentProblem"] and not calls.exists(),s
    # 130 roles: 25 at a time, 100 a run, and the next run only checks the ones left over.
    f=root/"fake-claude"
    f.write_text("#!"+sys.executable+"""
import sys,json
if sys.argv[1:3]==["auth","status"]: print('{"loggedIn": true}'); raise SystemExit
t=sys.stdin.read(); d=json.loads(t[t.rindex('\\n{"')+1:].strip()) if '\\n{"' in t else {}
urls=[r["url"] for r in d["roles"]]
open(%r,"a").write(str(len(urls))+"\\n")
print(json.dumps({"result":json.dumps({"checked":[dict(url=u,keep=not u.endswith("7"),why=["ok"],reason="no") for u in urls]})}))
"""%str(calls)); f.chmod(0o700)
    summary.write_text(json.dumps({"date":day,"roles":[{"title":"Dev","url":"https://example.org/%d"%i} for i in range(130)],"headline":"Saved","state":"success"}))
    assert start("claude").wait(timeout=60)==0
    s=json.loads(summary.read_text())
    left=[r for r in s["roles"] if r.get("unchecked")]
    assert calls.read_text().split()==["25"]*4 and len(left)==30 and "30 roles still need checking" in s["agentProblem"],(calls.read_text(),len(left),s.get("agentProblem"))
    assert start("claude").wait(timeout=60)==0
    s=json.loads(summary.read_text())
    assert calls.read_text().split()==["25"]*5+["5"] and not any(r.get("unchecked") for r in s["roles"]) and "agentProblem" not in s
    assert len(s["roles"])==117 and len(s["excluded"])==13,(len(s["roles"]),len(s["excluded"]))
    # Second check: the other AI adds a role and leaves a doubt as a warning. If it's signed out, the first check still stands.
    (root/"config.json").write_text(json.dumps({"sources":{"arbeitnow":False,"gradireland":False,"packs":[],"companies":[]},"ai":{"mode":"claude","second_check":True}}))
    summary.write_text(json.dumps(fresh))
    agent("claude","echo '"+payload+"'")
    extra=json.dumps({"wrong":[{"url":"https://example.org","reason":"Closed last week"}],"added":[{"company":"New","title":"Graduate Dev","location":"Dublin","url":"https://example.org/new","closes":"2030-01-01"}]})
    agent("codex","cat >/dev/null; echo '"+json.dumps({"type":"item.completed","item":{"type":"agent_message","text":extra}})+"'")
    full=lambda: subprocess.run(["bash","Engine/run.sh",Path(sys.argv[1]).resolve(),root,day,"manual"],env={k:v for k,v in {**os.environ,"SCOUT_DATA":folder}.items() if k!="SCOUT_REVIEW_ONLY"},timeout=60)
    full(); s=json.loads(summary.read_text())
    assert s["reviewer"]=="Codex" and len(s["roles"])==2 and "Closed last week" in str(s["roles"][0]["flags"]) and s["deadlines"][0]["due"]=="2030-01-01",s
    agent("codex","exit 1",signed=False); summary.write_text(json.dumps(fresh)); full(); s=json.loads(summary.read_text())
    assert len(s["roles"])==1 and any("no second check" in e for e in s["errors"]),s
    print("Signed-out, missing agent, no silent switch and batched review passed")
    print("Agent limit, privacy, switch, AI-only retry, pause and termination passed")
