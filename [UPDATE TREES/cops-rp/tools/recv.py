"""COPS RP local POST receiver: Studio (execute_luau) PostAsync's a body to http://127.0.0.1:58802/<dir>/<path>,
it is written to cops-rp/<dir>/<path>. <dir> must be one of ALLOWED; every path segment is letters, digits,
space, _ - . + only, never "." or "..". 127.0.0.1 only. Used to snapshot the COPS RP Studio's scripts (pre/) and
to receive check reports (recv/)."""
import http.server
import os
import re
import sys
import urllib.parse

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # cops-rp/
ALLOWED = {"pre", "recv", "studio"}
SEG = re.compile(r"[A-Za-z0-9 _\-.+]{1,120}")


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        rel = urllib.parse.unquote(self.path.split("?")[0]).strip("/")
        parts = rel.split("/")
        ok = len(parts) >= 2 and parts[0] in ALLOWED and all(
            SEG.fullmatch(p) and p not in (".", "..") for p in parts)
        if not ok:
            self.send_response(400)
            self.end_headers()
            self.wfile.write(b"bad path")
            return
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        out = os.path.join(ROOT, *parts)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, "wb") as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(body))

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 58802
    http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
