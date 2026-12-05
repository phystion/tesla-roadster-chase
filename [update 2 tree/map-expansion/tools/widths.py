"""Road widths + centre-line length from the flat colliders, tile by tile. Read only."""
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

name, s = sys.argv[1], float(sys.argv[2])       # studs per px
a = np.load(name + ".npz")["a"]
ok = np.isfinite(a[:, :15]).all(1) & (np.abs(a[:, 0:3]) < 1e6).all(1)
a = a[ok]
pos, R, size, pidx = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15], a[:, 20].astype(int)
import json
paths = json.load(open(name + ".json"))["paths"]
hit = np.array(["itbox" in paths[i] or "HITBOX" in paths[i] for i in pidx])
thin = size.argmin(1)
ny = np.abs(R[np.arange(len(a)), 1, thin])
sel = np.nonzero(hit & (ny > 0.94))[0]
print("flat colliders", len(sel))
P, RR, S, T = pos[sel], R[sel], size[sel], thin[sel]
TILE, PAD = 1536, 96
x0, z0 = P[:, 0].min() - 50, P[:, 2].min() - 50
tx = np.floor((P[:, 0] - x0) / (TILE * s)).astype(int)
tz = np.floor((P[:, 2] - z0) / (TILE * s)).astype(int)
tiles = sorted(set(zip(tx.tolist(), tz.tolist())))
print("tiles", len(tiles))
widths = []
skel_px = 0
area_px = 0
slopes = []
for (ix, iz) in tiles:
    ox, oz = x0 + ix * TILE * s - PAD * s, z0 + iz * TILE * s - PAD * s
    n = TILE + 2 * PAD
    m = (P[:, 0] > ox - 300) & (P[:, 0] < ox + n * s + 300) & (P[:, 2] > oz - 300) & (P[:, 2] < oz + n * s + 300)
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    for i in np.nonzero(m)[0]:
        ax = [k for k in range(3) if k != T[i]]
        u = RR[i][:, ax[0]] * S[i, ax[0]] / 2
        v = RR[i][:, ax[1]] * S[i, ax[1]] / 2
        c = P[i]
        pts = [c + u + v, c + u - v, c - u - v, c - u + v]
        d.polygon([((p[0] - ox) / s, (p[2] - oz) / s) for p in pts], fill=255)
    g = np.asarray(img) > 0
    g = ndimage.binary_closing(g, iterations=1)
    e = ndimage.distance_transform_edt(g)
    mx = ndimage.maximum_filter(e, size=5)
    ridge = (e == mx) & (e > 3)
    inner = np.zeros_like(g)
    inner[PAD:-PAD, PAD:-PAD] = True
    widths.append(2 * e[ridge & inner] * s)
    area_px += int((g & inner).sum())
allw = np.concatenate(widths)
print("ridge samples", len(allw))
print("width percentiles 5/25/50/75/90/97:", np.percentile(allw, [5, 25, 50, 75, 90, 97]).round(0))
hist, edges = np.histogram(allw, bins=np.arange(10, 260, 10))
print("width histogram (10-stud bins from 10):", hist.tolist())
area = area_px * s * s
print("flat area %.3e studs^2; / median width = centre-line length %.0f studs" % (area, area / np.median(allw)))
# slopes from the colliders' own normals (all hit colliders that are road-like)
selr = np.nonzero(hit & (ny > 0.5))[0]
gr = np.sqrt(1 - ny[selr] ** 2) / ny[selr]
print("grade %% percentiles 50/90/99:", (np.percentile(gr, [50, 90, 99]) * 100).round(1))
