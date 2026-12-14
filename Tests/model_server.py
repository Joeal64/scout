"""Opt-in test. Requires port 1234 free. No paid services or API keys."""
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import threading

requests = []

class Model(BaseHTTPRequestHandler):
    def do_POST(self):
        assert self.path == "/v1/chat/completions"
        assert not self.headers.get("Authorization")
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        assert body["model"] == "test-only" and body["response_format"]["type"] == "json_object"
        jobs = json.loads(body["messages"][0]["content"].splitlines()[-1])["jobs"]
        requests.append(len(jobs))
        decisions = {"0":{"keep":True,"reason":"Graduate software engineer"},
                     "1":{"keep":False,"reason":"The most ambitious companies"},
                     "2":{"keep":False,"reason":"Applications are closed"},
                     "3":{"keep":False,"reason":"invented quote"},
                     "4":{"keep":"false","reason":"invalid"}}
        result = {"choices":[{"message":{"content":json.dumps(decisions)}}],"usage":{"prompt_tokens":12,"completion_tokens":8}}
        self.send_response(200)
        self.send_header("Content-Type","application/json")
        self.end_headers()
        self.wfile.write(json.dumps(result).encode())

with HTTPServer(("127.0.0.1",1234),Model) as server, tempfile.TemporaryDirectory() as folder:
    threading.Thread(target=server.serve_forever,daemon=True).start()
    root = Path(folder)
    day = "2026-12-14"
    run = root/"runs"/day
    run.mkdir(parents=True)
    (root/"config.json").write_text(json.dumps({"ai":{"mode":"lmstudio","model":"test-only"}}))
    rows = [{"title":"Developer","url":"https://example.org/"+str(i)} for i in range(6)]
    (run/"SUMMARY.json").write_text(json.dumps({"date":day,"roles":rows,"state":"success"}))
    texts = ["Graduate software engineer","The most ambitious companies","Applications are closed","No experience required","Graduate engineer","Graduate software engineer"]
    (run/"review-text.json").write_text(json.dumps(dict(zip([r["url"] for r in rows],texts))))
    subprocess.run(["bash","Engine/run.sh",Path(sys.argv[1]).resolve(),root,day,"manual"],check=True,timeout=20,
                   env={**os.environ,"SCOUT_DATA":folder,"SCOUT_REVIEW_ONLY":"lmstudio"})
    saved = json.loads((run/"SUMMARY.json").read_text())
    assert requests == [5,1]
    assert len(saved["excluded"]) == 1 and saved["excluded"][0]["url"] == rows[2]["url"]
    assert sum(bool(r.get("unchecked")) for r in saved["roles"]) == 3
    assert len(saved["roles"]) == 5
    server.shutdown()
    print("Local compatible endpoint passed. Two batches, one confirmed exclusion and three safe fallbacks.")
