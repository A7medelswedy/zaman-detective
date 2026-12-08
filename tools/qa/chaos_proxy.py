"""V17.4 fault-injection proxy (stdlib only). Two modes:

  delay:  python tools/qa/chaos_proxy.py delay <port> <target> <seconds> [path_prefix]
          forwards every request to <target> after <seconds> (only for paths starting with path_prefix,
          default all), like a slow mobile link in front of the real backend.
  status: python tools/qa/chaos_proxy.py status <port> <code>
          answers every request with <code> and a Gemini-style error body; point GEMINI_BASE_URL at it to
          play "429 on every key" or "wrong key (401)" without spending real quota.
"""
import json
import sys
import time
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MODE, PORT = sys.argv[1], int(sys.argv[2])


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_args):  # keep the chaos output short
        pass

    def _send(self, code: int, body: bytes, ctype: str = "application/json") -> None:
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _handle(self) -> None:
        n = int(self.headers.get("Content-Length") or 0)
        data = self.rfile.read(n) if n else None
        if MODE == "status":
            code = int(sys.argv[3])
            msg = {429: "Resource has been exhausted (e.g. check quota). quota per minute",
                   401: "API key not valid. Please pass a valid API key."}.get(code, "chaos")
            status = {429: "RESOURCE_EXHAUSTED", 401: "UNAUTHENTICATED"}.get(code, "UNKNOWN")
            self._send(code, json.dumps({"error": {"code": code, "message": msg, "status": status}}).encode())
            return
        target, delay = sys.argv[3].rstrip("/"), float(sys.argv[4])
        prefix = sys.argv[5] if len(sys.argv) > 5 else "/"
        if self.path.startswith(prefix):
            time.sleep(delay)
        req = urllib.request.Request(target + self.path, data=data, method=self.command)
        for k in ("Content-Type",):
            if self.headers.get(k):
                req.add_header(k, self.headers[k])
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                self._send(r.status, r.read(), r.headers.get("Content-Type", "application/json"))
        except urllib.error.HTTPError as e:
            self._send(e.code, e.read())
        except (OSError, urllib.error.URLError):
            try:
                self._send(502, b'{"detail":"chaos proxy: target down"}')
            except OSError:
                pass

    do_GET = _handle
    do_POST = _handle


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
