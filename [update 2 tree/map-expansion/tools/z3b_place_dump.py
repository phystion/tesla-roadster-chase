r"""tools/z3b_place_dump.py (contract Zb / Z3b, 2026-11-23): read-only dump of what stands in and round CORAL KEY, from a
local .rbxl of the main place (the user's download `[ new models\cars2.rbxl`, 2026-11-22 21:02Z: the newest copy on disk;
read with the project's own build/tools/rbxl_parse.py; never written to). Modelled on tools/z1_place_dump.py (contract
Z1). For the offline checks, the parts / lights budget and the plan pictures of contract Z3b: every BasePart and Light in
the box (its owner path under Workspace.Map down to the first Model, place, size, rotation), the fill buildings
(attribute C2Rect), the kerb palms and roadside trees, the signals and stop signs, the road stunt pieces, the top-level
folders under Map that hold anything in the box.

What the file does not hold: anything built after 2026-11-22 21:02Z (the v10 store `coral1` and its lot taken out of
FillC; contract X's side roads and places round the island). z3b_check.py adds those from their own data.

    python -I tools/z3b_place_dump.py <place.rbxl> <out.json>
"""
import json
import struct
import sys
import time

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
from rbxl_parse import load  # noqa: E402

BOX = (3300, 11600, 3500, 8700)  # x0, x1, z0, z1: Coral Key's ring box (x 4,700 .. 10,200, z 4,800 .. 7,300) and 1,100+ round it
PARTS = {"Part", "WedgePart", "CornerWedgePart", "MeshPart", "UnionOperation", "TrussPart", "Seat", "VehicleSeat", "SpawnLocation",
         "PartOperation", "IntersectOperation", "NegateOperation"}
LIGHTS = {"PointLight", "SpotLight", "SurfaceLight"}


def attrs(inst):
    """Roblox's AttributesSerialize blob -> dict (strings, bools, numbers, Color3, Vector3; stops at a type it does not know)"""
    v = inst.props.get("AttributesSerialize")
    if v is None:
        return {}
    b = v.encode("utf-8") if isinstance(v, str) else bytes(v)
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
            elif t in (0x0F, 0x11):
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
                shape = c.props.get("shape") if c.props.get("shape") is not None else c.props.get("Shape")
                parts.append([k, c.cls, c.name, round(cf[0], 2), round(cf[1], 2), round(cf[2], 2)] + [round(v, 4) for v in cf[3:12]]
                             + [round(v, 3) for v in (size_of(c) or [0, 0, 0])] + [1 if c.props.get("CanCollide", True) else 0,
                                                                                  round(c.props.get("Transparency", 0) or 0, 3),
                                                                                  shape if isinstance(shape, int) else -1])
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
    bld = m.child("MXBuildings")
    for g in (bld.children if bld else []):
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
                if base is None:
                    cf = cf_of(t.children[0]) if t.children and t.children[0].cls in PARTS else None
                    base = [cf[0], cf[1], cf[2]] if cf else None
                if base and x0 <= base[0] <= x1 and z0 <= base[2] <= z1:
                    trees.append({"folder": g.name, "name": t.name, "x": round(base[0], 2), "z": round(base[2], 2),
                                  "r": a.get("HitRadius"), "h": a.get("Height")})
    furniture = []
    for g in (land.children if land else []):
        if g.name.startswith("Signals") or g.name.startswith("StopSigns"):
            for s in g.children:
                a = attrs(s)
                base = a.get("Base")
                if base and x0 <= base[0] <= x1 and z0 <= base[2] <= z1:
                    furniture.append({"folder": g.name, "name": s.name, "x": round(base[0], 2), "z": round(base[2], 2), "kind": a.get("Kind"),
                                      "junction": a.get("SignalJunction")})
    stunts = []
    for g in (land.children if land else []):
        if g.name.startswith("RoadStunts") or g.name.startswith("StuntBays") or g.name.startswith("Stops"):
            for s in g.children:
                xs, zs = [], []
                for d in s.descendants():
                    if d.cls in PARTS:
                        cf, sz = cf_of(d), size_of(d)
                        if cf and sz:
                            r = max(sz) / 2
                            xs += [cf[0] - r, cf[0] + r]
                            zs += [cf[2] - r, cf[2] + r]
                if xs and min(xs) <= x1 and max(xs) >= x0 and min(zs) <= z1 and max(zs) >= z0:
                    stunts.append({"folder": g.name, "name": s.name, "box": [min(xs), max(xs), min(zs), max(zs)]})
    # every folder one level under Map.MXBuildings / Map.MXLand / Map and Map.Roads with something in the box: its count
    folders = {}
    names = sorted(owners, key=owners.get)
    for prt in parts:
        top = ".".join(names[prt[0]].split(".")[:2])
        folders[top] = folders.get(top, 0) + 1
    out = {"source": sys.argv[1], "box": BOX, "owners": names, "parts": parts, "lights": lights,
           "models": models, "trees": trees, "furniture": furniture, "stunts": stunts, "folders": folders}
    with open(sys.argv[2], "w") as fh:
        json.dump(out, fh)
    print(f"{len(parts)} parts, {len(lights)} lights, {len(models)} fill buildings, {len(trees)} trees, {len(furniture)} signals / signs,"
          f" {len(stunts)} stunt pieces / bays / stops in the box; {round(time.time() - t0)} s")
    for k in sorted(folders, key=lambda k: -folders[k])[:60]:
        print(f"  {k}: {folders[k]}")


if __name__ == "__main__":
    main()
