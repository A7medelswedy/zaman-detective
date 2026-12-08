"""QA: time a few real /npc/talk turns against the local backend. Usage: python tools/qa/talk_once.py"""
import json
import sys
import time
import urllib.error
import urllib.request

sys.stdout.reconfigure(encoding="utf-8")
URL = sys.argv[1] if len(sys.argv) > 1 else "http://127.0.0.1:8000"
for npc, text in [("oba", "ايه اللي حصل لحجر النار"), ("sosa", "كنت فين وقت الفجر"), ("mimo", "السلام عليكم")]:
    body = {"era": "prehistoric", "npc_id": npc, "text": text, "case_id": None,
            "allowed_fact_ids": [], "broken_lie_ids": []}
    req = urllib.request.Request(URL + "/npc/talk", json.dumps(body).encode(), {"Content-Type": "application/json"})
    t = time.time()
    try:
        with urllib.request.urlopen(req, timeout=40) as r:
            out = json.load(r)
        print(npc, round(time.time() - t, 1), "s", out.get("source"), out.get("say", "")[:80])
    except urllib.error.HTTPError as e:
        print(npc, round(time.time() - t, 1), "s HTTP", e.code, e.read()[:150])
    except OSError as e:
        print(npc, round(time.time() - t, 1), "s", e)
