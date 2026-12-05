"""Where a seated head fits in a body (files only, Blender BVH): for a head of a given top height centred at (x, z), the least
clearance of a rounded Roblox head (a cylinder 1.2 across with a 0.3 round top edge, plus the project's 1.1 box) to the
body's shell (every role but Interior); and the highest head top that clears by `pad` at that spot.

blender --background --python tools/seatfit.py -- --set DIR --out JSON
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
from mathutils import Vector

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def round_head(cx, cz, top, r=0.6, fillet=0.3, step=0.06):
    """Surface points of a rounded head: a vertical cylinder of radius r, height 1.2, its top edge rounded by `fillet`."""
    pts = []
    h = 1.2
    y0 = top - h
    for a in np.linspace(0, 2 * math.pi, 40, endpoint=False):
        ca, sa = math.cos(a), math.sin(a)
        for y in np.arange(y0, top - fillet + 1e-6, step):
            pts.append((cx + r * ca, y, cz + r * sa))
        for t in np.linspace(0, math.pi / 2, 6):
            rr = (r - fillet) + fillet * math.cos(t)
            pts.append((cx + rr * ca, top - fillet + fillet * math.sin(t), cz + rr * sa))
    for rr in np.arange(0, r - fillet + 1e-6, step):
        for a in np.linspace(0, 2 * math.pi, max(6, int(2 * math.pi * rr / step)), endpoint=False):
            pts.append((cx + rr * math.cos(a), top, cz + rr * math.sin(a)))
    return np.array(pts)


def main():
    parts = []
    for r in ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass"):
        p = os.path.join(opt("--set"), r + ".obj")
        if os.path.exists(p):
            parts.append(C.obj_part(p))
    tree = C.bvh(C.join_parts(parts))

    def clear(pts):
        return min(tree.find_nearest(Vector(p))[3] for p in pts)

    def inside_up(pts):
        """points with nothing over them (a ray up meets no body): the head stands out of the roof there"""
        return sum(1 for p in pts if tree.ray_cast(Vector(p), Vector((0, 1, 0)), 5.0)[0] is None)
    out = {}
    spots = json.loads(opt("--spots", '[["game seat", -1.30, 1.12], ["game seat (DriverPose head)", -1.30, 1.38], ["own seat", -1.10, -0.35], ["own seat, inboard", -0.90, -0.35], ["centre line", 0.0, -0.9]]'))
    for name, x, z in spots:
        res = {}
        for top in (3.83, 3.70, 3.60, 3.50, 3.40):
            P = round_head(x, z, top)
            res["%.2f" % top] = {"clear": round(float(clear(P)), 3), "points_open_above": int(inside_up(P))}
        # the highest top with 0.05 of clearance and a roof over every point
        best = None
        for top in np.arange(3.90, 2.95, -0.02):
            P = round_head(x, z, float(top))
            if inside_up(P) == 0 and clear(P) >= 0.05:
                best = round(float(top), 2)
                break
        res["highest_top_clearing_0.05"] = best
        out[name] = {"x": x, "z": z, "by_top": res}
        print(name, json.dumps(res), flush=True)
    json.dump(out, open(opt("--out"), "w"), indent=1)


main()
