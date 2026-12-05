"""Big USA City reference: where roads lie over each other, street widths, block sizes. Read only.
    python -I tools/bigusa_levels.py refs/bigusa/bigusa refs/bigusa_levels.png
"""
import sys
import json
import numpy as np
from PIL import Image

name, out = sys.argv[1], sys.argv[2]
a = np.load(name + ".npz")["a"]
paths = json.load(open(name + ".json"))["paths"]
ok = np.isfinite(a[:, :15]).all(1) & (np.abs(a[:, 0:3]) < 1e6).all(1)
a = a[ok]
pos, R, size = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15]
pidx = a[:, 20].astype(int)
road = np.array(["Road_Hitbox" in paths[i] for i in pidx])
X0, Z0, X1, Z1, C = -1400, -2700, 5500, 2500, 8
W, H = (X1 - X0) // C, (Z1 - Z0) // C
lo = np.full((H, W), np.inf)
hi = np.full((H, W), -np.inf)
# sample each road part's surface: its centre and the middles toward its corners (wedges are small here)
P = pos[road]
S = size[road]
RR = R[road]
print("road parts", len(P), "size median", np.median(np.sort(S, 1), 0).round(1), "p90", np.percentile(np.sort(S, 1), 90, 0).round(1))
for f in ((0, 0), (0.3, 0.3), (-0.3, 0.3), (0.3, -0.3), (-0.3, -0.3)):
    # the two largest local axes span the surface
    order = np.argsort(S, 1)
    i1, i2 = order[:, 2], order[:, 1]
    n = np.arange(len(P))
    w = P + RR[n, :, i1] * (S[n, i1] * f[0])[:, None] + RR[n, :, i2] * (S[n, i2] * f[1])[:, None]
    cx = ((w[:, 0] - X0) // C).astype(int)
    cz = ((w[:, 2] - Z0) // C).astype(int)
    m = (cx >= 0) & (cx < W) & (cz >= 0) & (cz < H)
    np.minimum.at(lo, (cz[m], cx[m]), w[m, 1])
    np.maximum.at(hi, (cz[m], cx[m]), w[m, 1])
has = np.isfinite(lo)
span = np.where(has, hi - lo, 0)
print("road cells", int(has.sum()), "= %.2e studs2" % (has.sum() * C * C))
print("road height: p1 %.0f p10 %.0f p50 %.0f p90 %.0f p99 %.0f" % tuple(np.percentile(hi[has], [1, 10, 50, 90, 99])))
print("cells where two road levels lie 14+ apart: %d (%.1f %% of road cells)" % ((span >= 14).sum(), 100 * (span >= 14).sum() / has.sum()))
img = np.zeros((H, W, 3), np.uint8)
y = np.clip((hi - (-70)) / 95, 0, 1)
img[has] = np.stack([40 + 215 * y[has], 200 - 120 * np.abs(y[has] - 0.5) * 2, 255 - 215 * y[has]], 1).astype(np.uint8)
img[span >= 14] = (255, 255, 255)
Image.fromarray(img).resize((W * 2, H * 2), Image.NEAREST).save(out)
print("saved", out, "(blue = low road, red = high road, white = two levels in one spot)")
# street widths: run lengths of road along rows / columns
runs = []
for row in has:
    d = np.diff(np.concatenate([[0], row.astype(int), [0]]))
    s, e = np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]
    runs += list((e - s) * C)
for col in has.T:
    d = np.diff(np.concatenate([[0], col.astype(int), [0]]))
    s, e = np.nonzero(d == 1)[0], np.nonzero(d == -1)[0]
    runs += list((e - s) * C)
runs = np.array(runs)
runs = runs[(runs >= 24) & (runs <= 200)]
hist, edges = np.histogram(runs, bins=np.arange(24, 208, 8))
print("road run lengths (studs: count):", ", ".join("%d: %d" % (edges[i], hist[i]) for i in range(len(hist)) if hist[i] > 40))
