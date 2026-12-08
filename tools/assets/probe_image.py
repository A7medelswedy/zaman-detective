"""One raw image request to the router; prints status and a short body (never the key)."""
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

cfg = json.loads((Path(__file__).resolve().parents[1] / "providers.local.json").read_text())
model = sys.argv[1] if len(sys.argv) > 1 else "@cf/black-forest-labs/flux-1-schnell"
req = urllib.request.Request(
    cfg["base_url"].rstrip("/") + "/images/generations",
    json.dumps({"model": model, "prompt": "a red clay jar on a table, no text"}).encode(),
    {"Content-Type": "application/json", "Authorization": "Bearer " + cfg["api_key"]})
try:
    with urllib.request.urlopen(req, timeout=180) as r:
        body = r.read()
        print(r.status, len(body), body[:200])
except urllib.error.HTTPError as e:
    print(e.code, e.read()[:500])
except Exception as e:
    print("ERR", type(e).__name__, e)
