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
    def agent(key,body):
        f = root/("fake-"+key)
        f.write_text("#!/bin/sh\ncat >/dev/null\n"+body)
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
    print("Agent limit, privacy, switch, AI-only retry, pause and termination passed")
