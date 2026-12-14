"""Opt-in live integration test. Uses public boards and temporary data, never an AI account."""
import os, json, time, subprocess, tempfile, sys
from pathlib import Path
day = "2026-12-14"
binary = Path(sys.argv[1]).resolve()
for mode in ("pause","stop","linkedin"):
 with tempfile.TemporaryDirectory() as folder:
    root = Path(folder)
    run = root/"runs"/day
    sources = dict(arbeitnow=False, companies=[], packs=["ireland"], linkedin=mode=="linkedin")
    cfg = dict(sources=sources, locations=[], title_include=[], field_keywords=[], title_exclude=[], max_years_experience=30)
    (root/"config.json").write_text(json.dumps(cfg))
    p = subprocess.Popen(["bash","Engine/run.sh",binary,root,day,"manual"],env={**os.environ,"SCOUT_DATA":folder})
    def read():
        return json.loads((run/"progress.json").read_text())
    def wait_for(check):
        end = time.time()+180
        while p.poll() is None and time.time()<end:
            if (run/"progress.json").exists() and check(read()): return
            time.sleep(.1)
        raise AssertionError(read())
    def send(action):
        tmp=run/"next"
        tmp.write_text(json.dumps(dict(action=action)))
        tmp.replace(run/"control.json")
    try:
        if mode=="linkedin":
            wait_for(lambda s:"waiting" in s["current"].lower())
            print(read()["current"],flush=True)
            send("stop")
        else:
            wait_for(lambda s:s["matches_so_far"]>0)
            if mode=="pause":
                send("pause")
                wait_for(lambda s:s["state"]=="paused")
                before=read()
                time.sleep(20)
                assert before==read()
                send("resume")
            else: send("stop")
        assert p.wait(timeout=240)==0
        data=json.loads((run/"SUMMARY.json").read_text())
        assert read()["state"]=="done" and not (run/".active").exists()
        assert (run/"REPORT.md").exists() and (run/".done").exists()
        if mode!="linkedin": assert data["roles"]
        if mode=="pause": assert read()["done"]==read()["total"]>1
        else: assert data["state"]=="partial" and "Stopped early" in data["headline"]
        print(mode,read()["done"],data["headline"],flush=True)
    finally:
        if p.poll() is None: send("stop")
