# Contract T1 (plan only): every quest spot, course point, zone, bank, store and activity place inside a box, from the dump
# (src/Shared/Missions/Places.lua, BankHeist.Places, Activities.Places). Read only.
#   python -I tools/t1_places.py x0 z0 x1 z1
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))
x0, z0, x1, z1 = [float(v) for v in sys.argv[1:5]]


def pos(v):
    if isinstance(v, dict) and "cf" in v:
        c = v["cf"]
        if isinstance(c, dict):
            return pos(c)
        return c[0], c[1], c[2]
    if isinstance(v, dict) and "p" in v:
        return v["p"][0], v["p"][1], v["p"][2]
    if isinstance(v, list) and len(v) >= 3 and all(isinstance(c, (int, float)) for c in v[:3]):
        return v[0], v[1], v[2]
    return None


def inside(p):
    return p and x0 <= p[0] <= x1 and z0 <= p[2] <= z1


M = W["places"]["missions"]
for name, s in (M.get("Spots") or {}).items():
    p = pos(s.get("cf")) if isinstance(s, dict) else None
    if inside(p):
        print("SPOT   %-24s (%.0f, %.1f, %.0f)" % (name, *p))
for name, c in (M.get("Courses") or {}).items():
    pts = c.get("points") or []
    hit = [pos(q) for q in pts if inside(pos(q))]
    st = pos(c.get("start"))
    if hit or inside(st):
        print("COURSE %-24s %d of %d points inside; start %s; %s" % (name, len(hit), len(pts), st, " ".join("(%.0f,%.0f,%.0f)" % q for q in hit[:40])))
for name, z in (M.get("Zones") or {}).items():
    p = pos(z.get("cf")) if isinstance(z, dict) else None
    if inside(p):
        print("ZONE   %-24s (%.0f, %.1f, %.0f) size %s" % (name, *p, z.get("size")))
for name, c in (M.get("Climbs") or {}).items():
    print("CLIMB  %s" % name) if any(inside(pos(q)) for q in (c.get("pads") or []) if isinstance(q, (list, dict))) else None
bank = W["places"].get("bank") or []
for b in bank if isinstance(bank, list) else bank.values():
    m = pos(b.get("mark"))
    if inside(m):
        print("BANK   %-12s %-6s mark (%.0f, %.0f)" % (b.get("id"), b.get("kind"), m[0], m[2]))
for a in W["places"].get("activities") or []:
    st = pos(a.get("start")) or pos((a.get("startGate") or {}).get("box"))
    pts = a.get("route") or []
    hit = [pos(q) for q in pts if inside(pos(q))]
    if inside(st) or hit:
        print("ACT    %-16s start %s, route points inside %d" % (a.get("id"), st, len(hit)))
