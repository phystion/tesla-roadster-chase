"""city2/port/receiver.py: takes script sources POSTed by Studio (the main place, during the City 2 port) and writes
them into a stage folder, so the scripts the builders changed in Studio can be mirrored to src/ (Studio = disk).
Local only (127.0.0.1, port 58762 or argv[2]). Only names from the list below are accepted; nothing outside the stage folder is written.
    python -I receiver.py <stage folder>
POST /save/<name>   body = the source (UTF-8)   ->  <stage>/<name>.lua
"""
import os
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

STAGE = os.path.abspath(sys.argv[1])
NAMES = {"RoadNetwork", "ChaseConfig", "Missions_Config", "Missions_Places", "Missions_Cast", "MissionController", "BalloonFerryController", "MapData", "MinimapPOI"}


class H(BaseHTTPRequestHandler):
    def do_POST(self):
        name = self.path.rsplit("/", 1)[-1]
        if not self.path.startswith("/save/") or name not in NAMES:
            self.send_response(403)
            self.end_headers()
            return
        n = int(self.headers.get("Content-Length", "0"))
        data = self.rfile.read(n).replace(b"\r\n", b"\n")
        os.makedirs(STAGE, exist_ok=True)
        with open(os.path.join(STAGE, name + ".lua"), "wb") as f:
            f.write(data)
        body = str(len(data)).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


HTTPServer(("127.0.0.1", int(sys.argv[2]) if len(sys.argv) > 2 else 58762), H).serve_forever()
