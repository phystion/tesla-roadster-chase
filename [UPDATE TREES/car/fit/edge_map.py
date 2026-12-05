# Where the body shows a line (fourteenth version, user: "you didnt make all surfaces straight theres still lines from surfaces not being perfectly straight", "i still see
# edges that are not straight"): every edge across which the shading jumps (the two triangles' normals differ at a shared corner: a crease, made on purpose or picked by
# smoothNormals' crease angle), every border between two pieces (a shut line, glass to paint, paint to the black), and every fold the smooth shading hides (faces
# meeting at more than FOLD degrees with one normal: it still shows in the outline and the reflections). Drawn from the side, the top, the back and the front, so a
# line that zigzags along triangle edges instead of running straight shows at once. Writes ../shots/edges_<dump>_<view>.png and prints the worst.
# python -I edge_map.py v14.json
import json, os, sys, math
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
dump = sys.argv[1]
d = json.load(open(os.path.join(HERE, "dump", dump), encoding="utf-8"))["groups"]
OUT = os.path.join(os.path.dirname(HERE), "shots")
HARD = 2.0  # degrees between the two sides' normals at a corner: a crease
FOLD = 6.0  # degrees between two faces shaded as one: a fold
GROUPS = ["Paint", "DoorPaintL", "DoorPaintR", "WingBlade", "Liner", "Trim", "GlassShut"]


def load(name):
    g = d[name]
    V = np.array(g["verts"], float).reshape(-1, 3)
    N = np.array(g["normals"], float).reshape(-1, 3)
    T = np.array(g["tris"], int).reshape(-1, 3)
    return V, N, T


def ang(a, b):
    c = np.clip(np.dot(a, b) / max(1e-12, np.linalg.norm(a) * np.linalg.norm(b)), -1, 1)
    return math.degrees(math.acos(c))


hard, fold, border = [], [], []
edge_owner = {}  # position edge -> set of groups (for borders between pieces)
for name in GROUPS:
    if name not in d:
        continue
    V, N, T = load(name)
    key = lambda i: tuple(np.round(V[i], 4))
    edges = {}
    for ti, t in enumerate(T):
        p = V[t]
        fn = np.cross(p[1] - p[0], p[2] - p[0])
        if np.linalg.norm(fn) < 1e-10:
            continue
        for k in range(3):
            a, b = t[k], t[(k + 1) % 3]
            ka, kb = key(a), key(b)
            e = (ka, kb) if ka < kb else (kb, ka)
            na, nb = (N[a], N[b]) if ka < kb else (N[b], N[a])
            edges.setdefault(e, []).append((ti, na, nb, fn))
            edge_owner.setdefault(e, set()).add(name)
    for e, uses in edges.items():
        if len(uses) == 2:
            (t1, a1, b1, f1), (t2, a2, b2, f2) = uses
            split = max(ang(a1, a2), ang(b1, b2))
            dih = ang(f1, f2)
            if split > HARD:
                hard.append((name, e, split, dih))
            elif dih > FOLD:
                fold.append((name, e, split, dih))
for e, owners in edge_owner.items():
    if len(owners) > 1:
        border.append(("/".join(sorted(owners)), e, 0, 0))

VIEWS = {
    # name: (axis u, axis v, (u0, u1), (v0, v1), filter on the edge's midpoint)
    "side": (2, 1, (-8.3, 7.2), (0.2, 4.6), lambda m: m[0] > 0.3),
    "top": (2, 0, (-8.3, 7.2), (-0.1, 3.8), lambda m: m[0] > -0.01 and m[1] > 1.2),
    "back": (0, 1, (-3.8, 3.8), (0.2, 4.6), lambda m: m[2] > 3.5),
    "front": (0, 1, (-3.8, 3.8), (0.2, 4.6), lambda m: m[2] < -4.0),
}
PX = 140
for vname, (u, v, (u0, u1), (v0, v1), keep) in VIEWS.items():
    W, H = int((u1 - u0) * PX), int((v1 - v0) * PX)
    img = Image.new("RGB", (W, H), (250, 250, 250))
    dr = ImageDraw.Draw(img)
    def P(p):
        return ((p[u] - u0) * PX, H - (p[v] - v0) * PX)
    for (lst, col, w) in ((fold, (255, 170, 40), 1), (border, (40, 90, 255), 1), (hard, (220, 20, 20), 2)):
        for name, e, split, dih in lst:
            a, b = np.array(e[0]), np.array(e[1])
            m = (a + b) / 2
            if keep(m):
                dr.line([P(a), P(b)], fill=col, width=w)
    path = os.path.join(OUT, "edges_%s_%s.png" % (os.path.splitext(dump)[0], vname))
    img.save(path)
    print("wrote", path, W, H)
print("hard", len(hard), "fold", len(fold), "border", len(border))
# the worst folds: faces shaded as one but bent the most
fold.sort(key=lambda r: -r[3])
for name, e, split, dih in fold[:25]:
    m = (np.array(e[0]) + np.array(e[1])) / 2
    print("fold %-10s %5.1f deg at %s" % (name, dih, tuple(np.round(m, 2))))
