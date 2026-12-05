# Tiny local receiver for Studio's HttpService posts: POST /name.json -> scratchpad/dump/name.json
import http.server, os, sys
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dump")
os.makedirs(OUT, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(n)
        name = os.path.basename(self.path.split("?")[0]) or "post.bin"
        with open(os.path.join(OUT, name), "wb") as fh:
            fh.write(body)
        self.send_response(200); self.end_headers(); self.wfile.write(b"saved %d" % n)
    def do_GET(self):
        self.send_response(200); self.end_headers(); self.wfile.write(b"ok")
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(("127.0.0.1", 58762), H).serve_forever()
