"""Local relay between Roblox Studio and this folder (127.0.0.1 only).

Same pattern as Diva Roadtrip Makeover/build/relay.py, on its own port so both
games can run their relays at once.

GET  /<path>            serves files from the game folder (src/, build/, ...)
POST /upload/<name>     saves the request body to build/uploads/<name>
                        (Studio -> disk: template dumps, script backups, test logs)

Run:  python -I build/relay.py 8794
"""
import os
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UPLOADS = os.path.join(ROOT, "build", "uploads")


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def end_headers(self):
        # Studio caches GETs aggressively; always serve the file on disk now.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def do_POST(self):
        if not self.path.startswith("/upload/"):
            self.send_error(404)
            return
        name = os.path.basename(self.path[len("/upload/"):].split("?")[0])
        if not name or name.startswith("."):
            self.send_error(400)
            return
        length = int(self.headers.get("Content-Length", "0"))
        if length > 64 * 1024 * 1024:
            self.send_error(413)
            return
        data = self.rfile.read(length)
        os.makedirs(UPLOADS, exist_ok=True)
        with open(os.path.join(UPLOADS, name), "wb") as fh:
            fh.write(data)
        body = f"saved {name} ({len(data)} bytes)".encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        sys.stderr.write("%s\n" % (fmt % args))


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8794
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
