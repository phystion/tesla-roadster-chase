"""Probe heights of the uploaded body: the top of every opaque role (no glass, no interior) along lines; the glass's open
boundary near a z. Plain Blender (BVH).

blender --background --python tools/probe.py -- --car Solo
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
CAR = A[A.index("--car") + 1] if "--car" in A else "Solo"
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
UP = os.path.join(ROOT, "upload", CAR)


def main():
    body = C.join_parts([C.obj_part(os.path.join(UP, r + ".obj")) for r in ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp")])
    tree = C.bvh(body)
    out = {}
    for x in (-0.80, -0.86, -0.95, -1.1, -1.3, -1.45, -1.6, -1.8, -2.0, -2.15, -2.32, -2.45):
        row = []
        for z in np.arange(-0.4, 3.61, 0.1):
            h = tree.ray_cast((x, 9.0, z), (0, -1, 0))
            row.append(round(h[0][1], 3) if h[0] is not None else None)
        out["%.2f" % x] = row
    out["z"] = [round(z, 2) for z in np.arange(-0.4, 3.61, 0.1)]
    # the glass's open boundary (edges used once), the points with z > -0.6
    g = C.read_obj(os.path.join(UP, "Glass.obj"))
    key = {}
    pid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in g["V"]])
    pos = np.zeros((len(key), 3))
    for i, k in enumerate(pid):
        pos[k] = g["V"][i]
    T = pid[g["F"]]
    E = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    u, cnt = np.unique(E, axis=0, return_counts=True)
    bnd = u[cnt == 1]
    pts = sorted({int(a) for e in bnd for a in e if pos[a][2] > -0.6}, key=lambda a: pos[a][0])
    out["glass_rear_boundary"] = [pos[a].round(4).tolist() for a in pts]
    with open(os.path.join(HERE, "..", "work", CAR + "_probe.json"), "w") as f:
        json.dump(out, f, indent=0)
    for k, v in out.items():
        print(k, v)


main()
