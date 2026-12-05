"""Tiny POST receiver for MAP tools: Studio (execute_luau) PostAsync's a body to http://127.0.0.1:58799/<name>,
it is written to OUT/<name> (plain names only: letters, digits, _ - . ; nothing outside OUT)."""
import http.server
import os
import re
import sys

OUT = os.path.dirname(os.path.abspath(__file__)) + os.sep + "recv"
os.makedirs(OUT, exist_ok=True)


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = self.path.strip("/")
        if not re.fullmatch(r"[A-Za-z0-9_.\-]{1,80}", name) or name.startswith("."):
            self.send_response(400)
            self.end_headers()
            return
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(body))

    def log_message(self, *a):
        sys.stderr.write("recv %s\n" % (a[1] if len(a) > 1 else ""))


http.server.ThreadingHTTPServer(("127.0.0.1", 58799), H).serve_forever()
