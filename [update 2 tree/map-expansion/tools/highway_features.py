r"""What makes the HIGHWAY reference (Shuto Expressway) complex, from its colliders (dump_place.py's shuto.npz).
Finds where decks are stacked (two or more road levels over one spot), where roads split / merge, and how the road
winds and climbs, and draws close-ups of the busiest places.  python -I highway_features.py <folder with shuto.npz> <out folder>"""
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
a = np.load(os.path.join(src, "shuto.npz"))["a"]
paths = json.load(open(os.path.join(src, "shuto.json")))["paths"]
ok = np.isfinite(a[:, :15]).all(1)
a = a[ok]
pidx = a[:, 20].astype(int)
hit = np.array(["itbox" in paths[i] for i in pidx])
pos, R, size = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15]
thin = size.argmin(1)
ny = np.abs(R[np.arange(len(a)), 1, thin])
flat = hit & (ny > 0.9)
P, RR, S, T = pos[flat], R[flat], size[flat], thin[flat]
print("road colliders", len(P))

# ---- levels per cell: every road collider's centre into a 24-stud cell; distinct heights (gaps > 14) = levels
CELL = 24
cx = np.floor(P[:, 0] / CELL).astype(np.int64)
cz = np.floor(P[:, 2] / CELL).astype(np.int64)
key = cx * 1000003 + cz
order = np.lexsort((P[:, 1], key))
k, y = key[order], P[order, 1]
levels = {}
start = 0
for i in range(1, len(k) + 1):
    if i == len(k) or k[i] != k[start]:
        ys = y[start:i]
        n = 1 + int((np.diff(ys) > 14).sum())
        levels[(int(cx[order[start]]), int(cz[order[start]]))] = (n, float(ys.min()), float(ys.max()))
        start = i
cells = np.array(list(levels.keys()))
nlev = np.array([levels[tuple(c)][0] for c in cells])
print("cells with road:", len(cells), " with 2 levels:", int((nlev == 2).sum()), " 3:", int((nlev == 3).sum()), " 4+:", int((nlev >= 4).sum()))
print("share of road cells that are stacked: %.1f %%" % (100 * (nlev >= 2).mean()))

# ---- clusters of stacked cells = interchanges / double decks
x0, z0 = cells[:, 0].min(), cells[:, 1].min()
grid = np.zeros((cells[:, 0].max() - x0 + 1, cells[:, 1].max() - z0 + 1), dtype=np.uint8)
for c, n in zip(cells, nlev):
    grid[c[0] - x0, c[1] - z0] = n
stacked = ndimage.binary_dilation(grid >= 2, iterations=3)
lab, count = ndimage.label(stacked)
found = []
for i in range(1, count + 1):
    m = (lab == i) & (grid >= 2)
    n = int(m.sum())
    if n < 12:
        continue
    xs, zs = np.nonzero(m)
    found.append(dict(cells=n, x=float((xs.mean() + x0 + 0.5) * CELL), z=float((zs.mean() + z0 + 0.5) * CELL),
                      w=float((xs.max() - xs.min() + 1) * CELL), d=float((zs.max() - zs.min() + 1) * CELL), maxlev=int(grid[m].max())))
found.sort(key=lambda f: -f["cells"])
print("stacked places (>= 12 cells):", len(found))
for f in found[:14]:
    print("  at (%.0f, %.0f): %d cells, %.0f x %.0f studs, up to %d levels" % (f["x"], f["z"], f["cells"], f["w"], f["d"], f["maxlev"]))
json.dump(found[:30], open(os.path.join(out, "highway_stacks.json"), "w"))

# ---- how the road winds: skeleton of the top-down mask, heading change per 100 studs along it
SC = 8.0
mx0, mz0 = P[:, 0].min() - 100, P[:, 2].min() - 100
W, H = int((P[:, 0].max() - mx0 + 200) / SC), int((P[:, 2].max() - mz0 + 200) / SC)


def close_up(f, name, half=900, sc=2.0):
    """A plan of one place: decks coloured by height, drawn low to high."""
    m = (np.abs(P[:, 0] - f["x"]) < half) & (np.abs(P[:, 2] - f["z"]) < half)
    idx = np.nonzero(m)[0]
    idx = idx[np.argsort(P[idx, 1])]
    n = int(2 * half / sc)
    img = Image.new("RGB", (n, n + 60), (14, 17, 24))
    d = ImageDraw.Draw(img)
    ylo, yhi = np.percentile(P[idx, 1], [1, 99]) if len(idx) else (0, 1)
    for i in idx:
        ax = [q for q in range(3) if q != T[i]]
        u = RR[i][:, ax[0]] * S[i, ax[0]] / 2
        v = RR[i][:, ax[1]] * S[i, ax[1]] / 2
        c = P[i]
        t = min(1.0, max(0.0, (c[1] - ylo) / max(1.0, yhi - ylo)))
        col = (int(60 + 195 * t), int(210 - 90 * t), int(240 - 200 * t))
        pts = [c + u + v, c + u - v, c - u - v, c - u + v]
        d.polygon([((p[0] - f["x"] + half) / sc, (p[2] - f["z"] + half) / sc) for p in pts], fill=col)
    font = ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", 22)
    d.rectangle([0, n, n, n + 60], fill=(14, 17, 24))
    d.text((12, n + 6), "%s  at (%.0f, %.0f): %d x %d studs shown; blue = low (y %.0f), orange = high (y %.0f); up to %d levels"
           % (name, f["x"], f["z"], 2 * half, 2 * half, ylo, yhi, f["maxlev"]), font=font, fill=(235, 238, 245))
    d.line([(n - 20 - 500 / sc, n + 44), (n - 20, n + 44)], fill=(235, 238, 245), width=4)
    d.text((n - 20 - 500 / sc, n + 14 + 24), "", font=font)
    img.save(os.path.join(out, name + ".png"))


for i, f in enumerate(found[:6]):
    close_up(f, "highway_place_%d" % (i + 1))
print("close-ups saved")

# ---- elevation: the height range in a 2,000-stud window along the road (how much it climbs and dips)
win = 2000
gx = np.floor(P[:, 0] / win).astype(int)
gz = np.floor(P[:, 2] / win).astype(int)
rng = {}
for a_, b_, yy in zip(gx, gz, P[:, 1]):
    lo, hi = rng.get((a_, b_), (1e9, -1e9))
    rng[(a_, b_)] = (min(lo, yy), max(hi, yy))
spans = np.array([hi - lo for lo, hi in rng.values()])
print("height range inside a 2,000-stud square of road: median %.0f, p90 %.0f, max %.0f" % (np.median(spans), np.percentile(spans, 90), spans.max()))
