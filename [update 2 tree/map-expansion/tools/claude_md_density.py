"""Adds the per-road traffic share's push to this job's PUBLISH STATE bullet in the project's CLAUDE.md (once; bytes
and CRLF kept)."""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PATH = os.path.join(ROOT, "CLAUDE.md")
ANCHOR = b"(The numbers further down this bullet are the first build"
ADD = (
    "PUSHED, NOT PUBLISHED (13:46Z, under the lock; code by an Opus subagent from `contracts\\G_trunk_traffic.md`, read "
    "line by line): A ROAD CAN ASK FOR FEWER AI CARS: `Shared/Traffic` reads a chain option `density` (0 < share <= 1) "
    "from the road data (`Shared/RoadNetwork` `addEdge` carries it to the edges: one marked line); a route takes the "
    "largest share of its roads; highway clusters stand 1 / share as far apart, street slots are filled share as "
    "often; no timetable changes; a thinned route's cars come from their own seeded stream. NO ROAD CARRIES IT YET, and "
    "with none the plan is today's car for car: proven in Studio before the push (`tools\\g1_traffic.lua` "
    "`{ base = true, compare = true }`: old and new planner 1,469 cars, 47 routes, 0 dropped each, 1,517 plan lines "
    "identical, every car's pose identical at three moments). Why: the approved world adds about 150,000 studs of "
    "trunk highway (5,113 cars planned at the Coast's density; the mainland stage alone about 700 over the 1,600 cap). "
    "Before: `backups\\2026-11-21-map-expansion-stage1\\pre_density\\`; undo: push those two back. "
).encode("ascii")
d = open(PATH, "rb").read()
assert d.count(ANCHOR) == 1, d.count(ANCHOR)
if ADD not in d:
    d = d.replace(ANCHOR, ADD + ANCHOR)
    open(PATH, "wb").write(d)
print("ok; CRLF kept:", d.count(b"\r\n") == d.count(b"\n"))
