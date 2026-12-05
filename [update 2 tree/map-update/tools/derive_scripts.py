"""Derives the copy's CHANGED scripts from MAIN's files (read only) + exact-text edits, so each stays "main's text with
these edits" and can be re-derived if main's file moves on.

  python "[update 2 tree/map-update/tools/derive_scripts.py"

Reads tools/derive.json: [ { "from": "src/Shared/DayNightConfig.lua" (under the project root), "to":
"src/ReplicatedStorage/Shared/DayNightConfig.lua" (under map-update/), "edits": [ { "old", "new", "count"? } ] } ].
Every "old" must occur exactly `count` times (default 1) in main's text, else nothing is written for that file.
(RoadNetwork has its own tool: assemble_roadnetwork.py.)"""
import io
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.abspath(os.path.join(HERE, ".."))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def main():
    jobs = json.load(io.open(os.path.join(HERE, "derive.json"), encoding="utf-8"))
    bad = 0
    for job in jobs:
        src = io.open(os.path.join(ROOT, job["from"]), encoding="utf-8", newline="").read().replace("\r\n", "\n")
        out = src
        ok = True
        for e in job["edits"]:
            n = out.count(e["old"])
            if n != e.get("count", 1):
                print("FAILED %s: expected %d of %r, found %d" % (job["from"], e.get("count", 1), e["old"][:80], n))
                ok = False
                break
            out = out.replace(e["old"], e["new"])
        if not ok:
            bad += 1
            continue
        dst = os.path.join(BASE, job["to"])
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        io.open(dst, "w", encoding="utf-8", newline="\n").write(out)
        print("wrote %s (%d bytes; main's %d bytes, %d edits)" % (job["to"], len(out), len(src), len(job["edits"])))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
