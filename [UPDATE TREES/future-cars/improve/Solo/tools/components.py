"""Connected pieces of one uploaded OBJ (shared vertex positions), with their boxes; optional picture by piece.

blender --background --python tools/components.py -- --obj PATH --out DIR --tag NAME [--pictures] [--set DIR]
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import render as Rr

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def pieces(r):
    V, F = r["V"], r["F"]
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in F])
    out = []
    for k in np.unique(comp):
        idx = np.nonzero(comp == k)[0]
        P = V[F[idx]].reshape(-1, 3)
        out.append({"faces": idx, "lo": P.min(0), "hi": P.max(0)})
    out.sort(key=lambda p: -len(p["faces"]))
    return out


def main():
    r = C.read_obj(opt("--obj"))
    ps = pieces(r)
    rows = [{"k": k, "tris": int(len(p["faces"])), "lo": p["lo"].round(3).tolist(), "hi": p["hi"].round(3).tolist()} for k, p in enumerate(ps)]
    os.makedirs(opt("--out"), exist_ok=True)
    with open(os.path.join(opt("--out"), opt("--tag") + "_pieces.json"), "w") as f:
        json.dump(rows, f, indent=0)
    for row in rows:
        print(row, flush=True)
    if "--pictures" in A:
        cam = Rr.setup()
        if opt("--set"):
            lk = Rr.looks()
            car = Rr.load_car(opt("--set"), "ctx", lk, roles=("Paint", "Trim", "Accent"))
            for ob in car.values():
                ob.data.materials.clear(); ob.data.materials.append(Rr.material("ghost", (220, 220, 220), 0.6, 0.2, alpha=0.18))
        cols = [(230, 40, 40), (40, 160, 40), (40, 80, 230), (230, 160, 0), (160, 0, 200), (0, 180, 180), (120, 80, 40), (230, 90, 170),
                (90, 90, 90), (180, 180, 40)]
        mats = [Rr.material("c%d" % k, c, 0.6, 0.3) for k, c in enumerate(cols)]
        part = C.Part(r["V"], r["F"], 0)
        mi = np.zeros(len(r["F"]), int)
        for k, p in enumerate(ps):
            mi[p["faces"]] = k % len(cols)
        part.mi = mi
        Rr.part_object(part, "pieces", mats)
        for name, pos, yaw, pitch, fov in (("top", (0.0, 14.0, -2.4), 0, -90, 34), ("side", (-12.0, 2.8, -2.4), 90, 0, 34),
                                           ("q", (-6.0, 7.5, 3.5), 140, -38, 45), ("front", (0.0, 4.0, -12.0), 0, -8, 30)):
            Rr.aim(cam, pos, yaw, pitch, fov, (1200, 800))
            Rr.shot(os.path.join(opt("--out"), "%s_pieces_%s.png" % (opt("--tag"), name)))


main()
