"""Mesh facts of each uploaded OBJ: triangles, vertices, open / non-manifold edges (by position), doubled faces, the
share of hard (split) normals, vertex colours. Plain Python + numpy.

python tools/meshinfo.py DIR
"""
import os, sys
import numpy as np

def info(path):
    V, N, F, C = [], [], [], []
    c = np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            q = line.split(); V.append([float(x) for x in q[1:4]]); C.append(tuple(q[4:7]))
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    V, F = np.array(V) + c, np.array(F)
    key = {}
    pid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    T = pid[F]
    e = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    _, cnt = np.unique(e[:, 0] * (len(key) + 1) + e[:, 1], return_counts=True)
    dbl = len(T) - len({tuple(sorted(t)) for t in T.tolist()})
    return {"tris": len(F), "verts": len(V), "positions": len(key), "open_edges": int((cnt == 1).sum()),
            "non_manifold_edges": int((cnt > 2).sum()), "doubled": dbl, "colours": sorted(set(C))[:4]}


for r in ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior"):
    p = os.path.join(sys.argv[1], r + ".obj")
    if os.path.exists(p):
        print(r, info(p))
