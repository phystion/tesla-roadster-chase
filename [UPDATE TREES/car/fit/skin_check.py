# With the lid shut: does anything of the cavity, or of the tail's meshes, stand outside the skin? Every vertex against the skin over it (from above) and, for the side, against the skin at its height. Also holes: rays straight down over the top, each must hit the skin.
import json, os, sys, numpy as np
np.set_printoptions(precision=3, suppress=True)
d = json.load(open(sys.argv[1], encoding="utf-8"))
def tris_of(names):
    out = []
    for n in names:
        g = d["groups"].get(n)
        if not g or not g["tris"]:
            continue
        v = np.array(g["verts"]).reshape(-1, 3); t = np.array(g["tris"]).reshape(-1, 3)
        out.append(v[t])
    return np.concatenate(out)
SKIN = ["Paint", "WingBlade", "Glass", "GlassDeck", "DoorGlassL", "DoorGlassR", "DoorRoofGlassL", "DoorRoofGlassR", "DoorRoofFrameL", "DoorRoofFrameR", "DoorPaintL", "DoorPaintR"]
T = tris_of(SKIN)
A, B, C = T[:, 0], T[:, 1], T[:, 2]
D0 = (B[:, 0] - A[:, 0]) * (C[:, 2] - A[:, 2]) - (C[:, 0] - A[:, 0]) * (B[:, 2] - A[:, 2])
OK = np.abs(D0) > 1e-9
def top_at(x, z):
    u = np.where(OK, ((x - A[:, 0]) * (C[:, 2] - A[:, 2]) - (C[:, 0] - A[:, 0]) * (z - A[:, 2])) / np.where(OK, D0, 1), -1)
    w = np.where(OK, ((B[:, 0] - A[:, 0]) * (z - A[:, 2]) - (x - A[:, 0]) * (B[:, 2] - A[:, 2])) / np.where(OK, D0, 1), -1)
    ins = OK & (u >= -1e-5) & (w >= -1e-5) & (u + w <= 1 + 1e-5)
    if not ins.any():
        return None
    y = A[:, 1] + (B[:, 1] - A[:, 1]) * u + (C[:, 1] - A[:, 1]) * w
    return y[ins].max()
for name in ("WingWell", "WingHole", "WingUnder"):
    g = d["groups"].get(name)
    v = np.array(g["verts"]).reshape(-1, 3)
    worst = (1e9, None); past = 0
    for p in v:
        y = top_at(p[0], p[2])
        if y is None:
            past += 1
        elif y - p[1] < worst[0]:
            worst = (y - p[1], p)
    print("%-10s verts %4d  y %.2f..%.2f z %.2f..%.2f  least room under the skin %.3f at %s, %d past its edge" % (name, len(v), v[:, 1].min(), v[:, 1].max(), v[:, 2].min(), v[:, 2].max(), worst[0], worst[1], past))
# holes in the top: a grid straight down, between the centre line and the side
holes = []
for z in np.arange(-7.9, 6.85, 0.1):
    # how far the skin reaches at this z
    xs = np.arange(0.0, 3.6, 0.1)
    last = None
    for x in xs:
        y = top_at(x, z)
        if y is None:
            last = x
            break
    if last is not None and last < 2.2:
        holes.append((round(float(z), 2), round(float(last), 2)))
print("rows with a hole in the top (z, x):", holes[:40])
# symmetry
for name in ("Paint", "WingBlade"):
    g = d["groups"][name]
    v = np.array(g["verts"]).reshape(-1, 3)
    print(name, "x range", v[:, 0].min(), v[:, 0].max(), "z range", v[:, 2].min(), v[:, 2].max(), "y max", v[:, 1].max())
print("tris:", {k: len(g["tris"]) // 3 for k, g in d["groups"].items()})
print("total", sum(len(g["tris"]) // 3 for g in d["groups"].values()))
