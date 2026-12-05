r"""tools/z4b_place_dump.py (contract Zb / Z4b, 2026-11-23): read-only dump of what stands in and round Summit City, from a
local .rbxl of the main place (the user's download `[ new models\cars2.rbxl`, 2026-11-22 21:02Z, read with the project's
own build/tools/rbxl_parse.py; never written to). tools/z1_place_dump.py's dump (Neon Harbor's), for the east box:
every BasePart and Light in the box (its owner under Workspace.Map, place, turn, size, collision), every fill building
(attributes C2Rect, Height, Style), the kerb pines and roadside trees, the signals and stop signs, and the road folders'
names in Map.Roads.MXEast. For the offline checks and the plan picture of contract Z4b.
NOTE: the download predates contract Y (the bank `summit`, the stores `summit1` / `summit2`, built 22:08Z), contract X's
side roads (outside the ring) and every later build: the checks add those from the records (reports/Z4b.md says how).

    python -I tools/z4b_place_dump.py <place.rbxl> <out.json>
"""
import json
import os
import sys
import time

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbxl_parse import load  # noqa: E402
from z1_place_dump import attrs, size_of, cf_of, PARTS, LIGHTS  # noqa: E402

BOX = (14200, 20400, -2600, 3000)  # x0, x1, z0, z1: the east land's city, its ring and round it


def main():
    t0 = time.time()
    p = load(sys.argv[1])
    ws = p.service("Workspace")
    m = ws.child("Map")
    x0, x1, z0, z1 = BOX

    def inside(c):
        return c is not None and x0 <= c[0] <= x1 and z0 <= c[2] <= z1

    def owner(inst):
        chain = []
        cur = inst.parent
        while cur is not None and cur is not m:
            chain.append(cur)
            cur = cur.parent
        if cur is not m:
            return None
        chain.reverse()
        names = []
        for c in chain:
            names.append(c.name)
            if c.cls == "Model":
                break
        return ".".join(names)

    parts, lights = [], []
    owners = {}
    stack = [m]
    while stack:
        c = stack.pop()
        stack.extend(c.children)
        if c.cls in PARTS:
            cf = cf_of(c)
            if inside(cf):
                o = owner(c) or "?"
                k = owners.setdefault(o, len(owners))
                parts.append([k, c.cls, c.name, round(cf[0], 2), round(cf[1], 2), round(cf[2], 2)] + [round(v, 4) for v in cf[3:12]]
                             + [round(v, 3) for v in (size_of(c) or [0, 0, 0])] + [1 if c.props.get("CanCollide", True) else 0,
                                                                                  round(c.props.get("Transparency", 0) or 0, 3)])
        elif c.cls in LIGHTS:
            host = c.parent
            cf = None
            if host is not None and host.cls in PARTS:
                cf = cf_of(host)
            elif host is not None and host.cls == "Attachment":
                hp = host.parent
                if hp is not None and hp.cls in PARTS:
                    cf = cf_of(hp)
            if inside(cf):
                lights.append([c.cls, round(cf[0], 1), round(cf[1], 1), round(cf[2], 1), owner(c) or "?"])
    models = []
    f = m.child("MXBuildings")
    for g in (f.children if f else []):
        for b in g.children:
            a = attrs(b)
            if "C2Rect" in a:
                r = [float(v) for v in a["C2Rect"].split(",")]
                if x0 <= r[0] <= x1 and z0 <= r[1] <= z1:
                    n = sum(1 for d in b.descendants() if d.cls in PARTS)
                    nl = sum(1 for d in b.descendants() if d.cls in LIGHTS)
                    models.append({"folder": g.name, "name": b.name, "rect": r, "height": a.get("Height"), "style": a.get("Style"),
                                   "parts": n, "lights": nl})
    land = m.child("MXLand")
    trees = []
    for g in (land.children if land else []):
        if g.name.startswith("Palms") or g.name.startswith("Roadside"):
            for t in g.children:
                a = attrs(t)
                base = a.get("Base")
                if base is None:
                    for d in t.descendants():
                        if d.cls in PARTS and d.name == "Trunk":
                            cf = cf_of(d)
                            base = [cf[0], cf[1], cf[2]] if cf else None
                            break
                if base and x0 <= base[0] <= x1 and z0 <= base[2] <= z1:
                    trees.append({"folder": g.name, "name": t.name, "x": round(base[0], 2), "z": round(base[2], 2),
                                  "r": a.get("HitRadius"), "h": a.get("Height"), "parts": sum(1 for d in t.descendants() if d.cls in PARTS)})
    furniture = []
    for g in (land.children if land else []):
        if g.name.startswith("Signals") or g.name.startswith("StopSigns"):
            for s in g.children:
                a = attrs(s)
                base = a.get("Base")
                if base and x0 <= base[0] <= x1 and z0 <= base[2] <= z1:
                    furniture.append({"folder": g.name, "name": s.name, "x": round(base[0], 2), "z": round(base[2], 2), "kind": a.get("Kind"),
                                      "junction": a.get("SignalJunction"), "parts": sum(1 for d in s.descendants() if d.cls in PARTS)})
    roads = []
    rf = m.child("Roads")
    east = rf.child("MXEast") if rf else None
    for ch in (east.children if east else []):
        n = sum(1 for d in ch.descendants() if d.cls in PARTS)
        nl = sum(1 for d in ch.descendants() if d.cls in LIGHTS)
        lamps = []
        for d in ch.children:
            if d.cls == "Model" and d.name in ("StreetLamp", "HighwayLamp", "DeckLamp"):
                for q in d.children:
                    if q.cls in PARTS and q.name == "Pole":
                        cf = cf_of(q)
                        lamps.append([round(cf[0], 3), round(cf[1], 3), round(cf[2], 3)])
        decks = []
        for d in ch.children:
            if d.cls in PARTS and d.name == "Deck":
                cf = cf_of(d)
                decks.append([d.cls] + [round(v, 3) for v in cf[0:12]] + [round(v, 3) for v in (size_of(d) or [0, 0, 0])])
        roads.append({"name": ch.name, "parts": n, "lights": nl, "lamps": lamps, "decks": decks})
    out = {"source": sys.argv[1], "box": BOX, "owners": sorted(owners, key=owners.get), "parts": parts, "lights": lights,
           "models": models, "trees": trees, "furniture": furniture, "roads": roads}
    with open(sys.argv[2], "w") as fh:
        json.dump(out, fh)
    print(f"{len(parts)} parts, {len(lights)} lights, {len(models)} fill buildings, {len(trees)} trees, {len(furniture)} signals / signs,"
          f" {len(roads)} road folders of MXEast in the box; {round(time.time() - t0)} s")


if __name__ == "__main__":
    main()
