r"""tools/z1_place_dump.py (contract Z1, 2026-11-22): read-only dump of what stands in and round Neon Harbor, from a local
.rbxl of the main place (the user's download `[ new models\cars2.rbxl`, 2026-11-22 21:02Z, read with the project's own
build/tools/rbxl_parse.py; never written to). For the offline checks and the plan picture of contract Z1:
every BasePart and Light in the west box (its owner under Workspace.Map, place and size), every Model of the city's
fill (attributes C2Rect, Height, Style), the kerb palms, the sidewalk parts, the signals and stop signs, the road lamps,
the roadside trees and the road stunt pieces of the west.

    python -I tools/z1_place_dump.py <place.rbxl> <out.json>
"""
import json
import struct
import sys
import time

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
from rbxl_parse import load  # noqa: E402

BOX = (-16200, -8600, -4400, 1000)  # x0, x1, z0, z1: the west land's city, its ring, docks and piers
PARTS = {"Part", "WedgePart", "CornerWedgePart", "MeshPart", "UnionOperation", "TrussPart", "Seat", "VehicleSeat", "SpawnLocation",
         "PartOperation", "IntersectOperation", "NegateOperation"}
LIGHTS = {"PointLight", "SpotLight", "SurfaceLight"}


def attrs(inst):
    """Roblox's AttributesSerialize blob -> dict (strings, bools, numbers, Color3, Vector3; stops at a type it does not know)."""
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
            elif t == 0x0F:
                out[key] = list(struct.unpack_from("<3f", b, i))
                i += 12
            elif t == 0x11:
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
        """the path under Map from its first folder down to the first Model above the instance (a building, a lamp, a tree),
        else to the instance's own folder"""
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
    for folder in ("MXBuildings",):
        f = m.child(folder)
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
        if g.name.startswith("RoadStunts"):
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
    out = {"source": sys.argv[1], "box": BOX, "owners": sorted(owners, key=owners.get), "parts": parts, "lights": lights,
           "models": models, "trees": trees, "furniture": furniture, "stunts": stunts}
    with open(sys.argv[2], "w") as fh:
        json.dump(out, fh)
    print(f"{len(parts)} parts, {len(lights)} lights, {len(models)} fill buildings, {len(trees)} trees, {len(furniture)} signals / signs,"
          f" {len(stunts)} stunt pieces in the box; {round(time.time() - t0)} s")


if __name__ == "__main__":
    main()
