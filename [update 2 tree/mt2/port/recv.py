"""port/recv.py: takes text POSTed from a Studio window (HttpService:PostAsync) and writes it under port/recv/<name>.
`python -I recv.py` listens on 127.0.0.1:58799 until killed. Names are flattened to [A-Za-z0-9_.-] (no folders)."""
import os
import re
from http.server import BaseHTTPRequestHandler, HTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "recv")
os.makedirs(OUT, exist_ok=True)


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        name = re.sub(r"[^A-Za-z0-9_.-]", "_", self.path.strip("/")) or "unnamed.txt"
        n = int(self.headers.get("Content-Length", "0"))
        data = self.rfile.read(n).replace(b"\r\n", b"\n")
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(data)
        body = ("ok %s %d" % (name, len(data))).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


HTTPServer(("127.0.0.1", 58799), Handler).serve_forever()
