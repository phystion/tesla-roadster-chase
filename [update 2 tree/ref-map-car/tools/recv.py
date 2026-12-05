"""Tiny POST receiver for the ref-map-car tools: Studio (execute_luau in the copy) PostAsync's a body to
http://127.0.0.1:58764/<name>; it is written to tools/recv/<name> (plain names only, nothing outside recv).
Start (background): python -I "[update 2 tree/ref-map-car/tools/recv.py" """
import http.server
import os
import re
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "recv")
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


http.server.ThreadingHTTPServer(("127.0.0.1", 58764), H).serve_forever()
