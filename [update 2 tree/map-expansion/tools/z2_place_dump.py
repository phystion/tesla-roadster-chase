r"""tools/z2_place_dump.py (contract Z2, 2026-11-22): read-only dump of what stands in and round JACKPOT CITY, from a local
.rbxl of the main place (the user's download `[ new models\cars2.rbxl`, 2026-11-22 21:02Z: the newest copy on disk; read
with the project's own build/tools/rbxl_parse.py, never written to). For contract Z2's offline checks (z2_check.py):
every BasePart and Light under Workspace in the box (its owner path under Workspace down to the first Model), the city's
fill buildings (attribute C2Rect, their parts), the kerb palms and roadside trees, the signals and stop signs, the road
lamps of the mainland's chains, the North Spur's barrier pieces, the banks, stores and road stunt pieces.

    python -I tools/z2_place_dump.py <place.rbxl> <out.json>

What the place file does not hold: anything built after it was saved (the v10 stores of 22:08Z: z2_check.py adds them
from their rows).
"""
import json
import struct
import sys
import time

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
from rbxl_parse import load  # noqa: E402

BOX = (-1400, 2400, -8700, -2900)  # x0, x1, z0, z1: the city box (x -320 .. 1320, z -7620 .. -3980) and 1,080 round it
PARTS = {"Part", "WedgePart", "CornerWedgePart", "MeshPart", "UnionOperation", "TrussPart", "Seat", "VehicleSeat", "SpawnLocation",
         "PartOperation", "IntersectOperation", "NegateOperation"}
LIGHTS = {"PointLight", "SpotLight", "SurfaceLight"}


def attrs(inst):
    """Roblox's AttributesSerialize blob -> dict (strings, bools, numbers, Vector3; stops at a type it does not know)."""
    v = inst.props.get("AttributesSerialize")
    if v is None:
        return {}
    b = v.encode("utf-8", "surrogateescape") if isinstance(v, str) else bytes(v)
    out, i = {}, 0
    try:
        n = struct.unpack_from("<I", b, i)[0]
        i += 4
        for _ in range(n):
            ln = struct.unpack_from("<I", b, i)[0]
            i += 4
            key = b[i:i + ln].decode("utf-8", "replace")
            i += ln
            t = b[i]
            i += 1
            if t == 0x02:
                ln = struct.unpack_from("<I", b, i)[0]
                i += 4
                out[key] = b[i:i + ln].decode("utf-8", "replace")
                i += ln
            elif t == 0x03:
                out[key] = b[i] != 0
                i += 1
            elif t == 0x05:
                out[key] = struct.unpack_from("<f", b, i)[0]
                i += 4
            elif t == 0x06:
                out[key] = struct.unpack_from("<d", b, i)[0]
                i += 8
            elif t in (0x0E, 0x0F, 0x11):
                out[key] = list(struct.unpack_from("<3f", b, i))
                i += 12
            else:
                break
    except (struct.error, IndexError):
        pass
    return out


def size_of(inst):
    s = inst.props.get("size") or inst.props.get("Size")
    return list(s) if s else None


def cf_of(inst):
    c = inst.props.get("CFrame")
    return list(c) if c else None


def main():
    t0 = time.time()
    p = load(sys.argv[1])
    ws = p.service("Workspace")
    m = ws.child("Map")
    x0, x1, z0, z1 = BOX

    def inside(c):
        return c is not None and x0 <= c[0] <= x1 and z0 <= c[2] <= z1

    def owner(inst):
        """the path under Workspace from its first child down to the first Model above the instance"""
        chain = []
        cur = inst.parent
        while cur is not None and cur is not ws:
            chain.append(cur)
            cur = cur.parent
        if cur is not ws:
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
    stack = [c for c in ws.children if c.cls != "Terrain"]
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
    mb = m.child("MXBuildings")
    for g in (mb.children if mb else []):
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
                    n = sum(1 for d in t.descendants() if d.cls in PARTS)
                    trees.append({"folder": g.name, "name": t.name, "x": round(base[0], 2), "y": round(base[1], 2), "z": round(base[2], 2),
                                  "parts": n, "r": a.get("HitRadius"), "h": a.get("Height")})
    furniture = []
    for g in (land.children if land else []):
        if g.name.startswith("Signals") or g.name.startswith("StopSigns"):
            for s in g.children:
                a = attrs(s)
                base = a.get("Base")
                if base and x0 <= base[0] <= x1 and z0 <= base[2] <= z1:
                    n = sum(1 for d in s.descendants() if d.cls in PARTS)
                    furniture.append({"folder": g.name, "name": s.name, "x": round(base[0], 2), "z": round(base[2], 2), "kind": a.get("Kind"),
                                      "junction": a.get("SignalJunction"), "parts": n})
    lamps, barriers = [], []
    roads = m.child("Roads")
    mx = roads.child("MXMain") if roads else None
    for ch in (mx.children if mx else []):
        for d in ch.children:
            if d.cls == "Model" and d.name in ("StreetLamp", "HighwayLamp", "DeckLamp"):
                pole = d.child("Pole")
                cf = cf_of(pole) if pole is not None and pole.cls in PARTS else None
                if cf is None:
                    for q in d.descendants():
                        if q.cls in PARTS:
                            cf = cf_of(q)
                            break
                if inside(cf):
                    n = sum(1 for q in d.descendants() if q.cls in PARTS)
                    nl = sum(1 for q in d.descendants() if q.cls in LIGHTS)
                    lamps.append({"chain": ch.name, "name": d.name, "x": round(cf[0], 2), "y": round(cf[1], 2), "z": round(cf[2], 2), "parts": n, "lights": nl})
            elif ch.name == "NorthSpur" and d.cls in PARTS and d.name == "Barrier":
                cf, sz = cf_of(d), size_of(d)
                if cf and sz and -6200 <= cf[2] <= -5600:
                    barriers.append({"cf": cf, "size": sz})
    places = []
    for folder in ("Banks", "Stores"):
        f = m.child(folder)
        for b in (f.children if f else []):
            xs, zs, n = [], [], 0
            for d in b.descendants():
                if d.cls in PARTS:
                    cf, sz = cf_of(d), size_of(d)
                    if cf and sz:
                        n += 1
                        xs.append(cf[0])
                        zs.append(cf[2])
            if xs and x0 <= sum(xs) / len(xs) <= x1 and z0 <= sum(zs) / len(zs) <= z1:
                places.append({"folder": folder, "name": b.name, "box": [min(xs), max(xs), min(zs), max(zs)], "parts": n})
    others = {}
    for g in (land.children if land else []):
        n = 0
        for d in g.descendants():
            if d.cls in PARTS and inside(cf_of(d)):
                n += 1
        if n:
            others[g.name] = n
    # the catalogue 57_fill.lua and 71_structure_J.lua take buildings from: each prototype's attributes, parts, lights
    catalogue = []
    ss = p.service("ServerStorage")
    mp = ss.child("MapProps") if ss else None
    bl = mp.child("Buildings") if mp else None
    for setName in ("Pack", "Prefab"):
        f = bl.child(setName) if bl else None
        for b in (f.children if f else []):
            a = attrs(b)
            ds = b.descendants()
            xs, ys, zs = [], [], []
            for d in ds:
                if d.cls in PARTS:
                    cf, sz = cf_of(d), size_of(d)
                    if cf and sz:
                        r = [abs(cf[3]) * sz[0] + abs(cf[4]) * sz[1] + abs(cf[5]) * sz[2], abs(cf[6]) * sz[0] + abs(cf[7]) * sz[1] + abs(cf[8]) * sz[2],
                             abs(cf[9]) * sz[0] + abs(cf[10]) * sz[1] + abs(cf[11]) * sz[2]]
                        xs += [cf[0] - r[0] / 2, cf[0] + r[0] / 2]
                        ys += [cf[1] - r[1] / 2, cf[1] + r[1] / 2]
                        zs += [cf[2] - r[2] / 2, cf[2] + r[2] / 2]
            catalogue.append({"set": setName, "name": b.name, "cls": b.cls, "attrs": {k: v for k, v in a.items() if isinstance(v, (int, float, str, bool))},
                              "parts": sum(1 for d in ds if d.cls in PARTS), "lights": sum(1 for d in ds if d.cls in LIGHTS),
                              "box": [max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)] if xs else None})
    out = {"source": sys.argv[1], "box": BOX, "owners": sorted(owners, key=owners.get), "parts": parts, "lights": lights,
           "models": models, "trees": trees, "furniture": furniture, "lamps": lamps, "spurBarriers": barriers, "places": places,
           "land": others, "catalogue": catalogue}
    with open(sys.argv[2], "w") as fh:
        json.dump(out, fh)
    print(f"{len(parts)} parts, {len(lights)} lights, {len(models)} fill buildings, {len(trees)} trees, {len(furniture)} signals / signs,"
          f" {len(lamps)} road lamps, {len(barriers)} North Spur barrier pieces, {len(places)} banks / stores in the box;"
          f" {round(time.time() - t0)} s")


if __name__ == "__main__":
    main()
