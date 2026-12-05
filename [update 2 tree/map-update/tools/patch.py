"""Small exact-text patcher: python tools/patch.py <patchfile.json>
The JSON: { "file": "relative/path", "edits": [ { "old": "...", "new": "...", "count": 1 } ] } or a list of those.
Every "old" must occur exactly `count` times (default 1), else nothing is written."""
import io
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.abspath(os.path.join(HERE, ".."))


def apply(job):
    path = os.path.join(BASE, job["file"])
    s = io.open(path, encoding="utf-8", newline="").read().replace("\r\n", "\n")
    for e in job["edits"]:
        n = s.count(e["old"])
        want = e.get("count", 1)
        if n != want:
            raise SystemExit("patch %s: expected %d of %r, found %d" % (job["file"], want, e["old"][:70], n))
        s = s.replace(e["old"], e["new"])
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)
    print("patched", job["file"], len(job["edits"]), "edit(s)")


jobs = json.load(io.open(sys.argv[1], encoding="utf-8"))
if isinstance(jobs, dict):
    jobs = [jobs]
for j in jobs:
    apply(j)
