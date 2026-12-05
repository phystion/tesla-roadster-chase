r"""tools/z1_catalogue.py (contract Z1, 2026-11-22): read-only dump of the building catalogue 57_fill.lua and 71_structure_NH.lua
stand (ServerStorage.MapProps.Buildings.Pack and .Prefab), from a local .rbxl of the main place (read with the project's own
build/tools/rbxl_parse.py; never written to): per prototype its Width / Depth / Height attributes (when it has them), the
box of its parts (world axes: the prototypes stand unturned), its parts and lights. Also whether MapProps.Fall holds
Tree1 / Tree3. For tools/z1_check.py's section J (which lot gets which building).

    python -I tools/z1_catalogue.py <place.rbxl> <out.json>
"""
import json
import os
import sys
import time

sys.path.insert(0, r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\build\tools")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbxl_parse import load  # noqa: E402
from z1_place_dump import attrs, PARTS, LIGHTS  # noqa: E402

PACK9 = ["building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12"]
KIT = ["A", "B", "C", "E", "F", "G", "M", "H", "I", "J", "K"]


def box_of(model):
    lo, hi = [1e18] * 3, [-1e18] * 3
    n = nl = 0
    for d in model.descendants():
        if d.cls in PARTS:
            n += 1
            cf = d.props.get("CFrame")
            s = d.props.get("size") or d.props.get("Size")
            if not cf or not s:
                continue
            p, R = cf[0:3], cf[3:12]
            for a in (-1, 1):
                for b in (-1, 1):
                    for c in (-1, 1):
                        v = (s[0] / 2 * a, s[1] / 2 * b, s[2] / 2 * c)
                        w = [p[k] + R[3 * k] * v[0] + R[3 * k + 1] * v[1] + R[3 * k + 2] * v[2] for k in range(3)]
                        for k in range(3):
                            lo[k] = min(lo[k], w[k])
                            hi[k] = max(hi[k], w[k])
        elif d.cls in LIGHTS:
            nl += 1
    return lo, hi, n, nl


def main():
    t0 = time.time()
    p = load(sys.argv[1])
    ss = p.service("ServerStorage")
    mp = ss.child("MapProps")
    bl = mp.child("Buildings")
    out = {"source": sys.argv[1], "protos": [], "fall": []}
    for folder, names, is_pack in ((bl.child("Pack"), PACK9, True), (bl.child("Prefab"), KIT, False)):
        for nm in names:
            m = folder.child(nm) if folder else None
            if m is None:
                out["protos"].append({"name": nm, "pack": is_pack, "missing": True})
                continue
            a = attrs(m)
            lo, hi, n, nl = box_of(m)
            out["protos"].append({"name": nm, "pack": is_pack, "attrs": {k: a[k] for k in ("Width", "Depth", "Height", "Kind") if k in a},
                                  "box": [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]], "parts": n, "lights": nl})
    fall = mp.child("Fall")
    out["fall"] = sorted(c.name for c in (fall.children if fall else []))
    with open(sys.argv[2], "w") as fh:
        json.dump(out, fh, indent=1)
    for q in out["protos"]:
        print(q)
    print(f"Fall: {out['fall']}; {round(time.time() - t0)} s")


if __name__ == "__main__":
    main()
