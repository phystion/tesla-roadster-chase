# City agent's local POST receiver: Studio tools post exports here; the body is written to
# <this folder>/city_work/<name> (name from the URL path: letters, digits, . _ - only). 127.0.0.1 only.
import http.server
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "city_work")
os.makedirs(ROOT, exist_ok=True)


class H(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        name = self.path.strip("/").split("?")[0]
        if not re.fullmatch(r"[A-Za-z0-9._-]{1,80}", name):
            self.send_response(400)
            self.end_headers()
            return
        n = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(n)
        with open(os.path.join(ROOT, name), "wb") as f:
            f.write(body)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok %d" % len(body))

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 58773
    http.server.ThreadingHTTPServer(("127.0.0.1", port), H).serve_forever()
