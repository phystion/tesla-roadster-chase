"""Top-down plan + numbers of a dumped place (dump_place.py). Read only."""
import sys
import json
import collections
import numpy as np
from PIL import Image, ImageDraw

name, scale = sys.argv[1], float(sys.argv[2])          # studs per pixel
a = np.load(name + ".npz")["a"]
info = json.load(open(name + ".json"))
paths, meta = info["paths"], info["meta"]
ok = np.isfinite(a[:, :15]).all(1) & (np.abs(a[:, 0:3]) < 1e6).all(1)
print("dropped non-finite", int((~ok).sum()))
a = a[ok]
meta = [m for m, k in zip(meta, ok) if k]
pos, R, size = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15]
collide, transp, pidx, has_img, cls = a[:, 15], a[:, 16], a[:, 20].astype(int), a[:, 21], a[:, 22].astype(int)

top = collections.Counter()
for i in pidx:
    top[paths[i].split("/")[0]] += 1
print("top folders:", dict(top.most_common(8)))

hit = np.array(["itbox" in paths[i] or "HITBOX" in paths[i] for i in pidx])
print("hitbox parts", int(hit.sum()), "other", int((~hit).sum()))

# thin axis = triangle normal for collider wedges
thin = size.argmin(1)
normal = R[np.arange(len(a)), :, thin]                 # column 'thin' of the rotation = that local axis in world
ny = np.abs(normal[:, 1])
others = np.sort(size, 1)[:, 1:]
area = others[:, 0] * others[:, 1] * np.where(cls == 2, 0.5, 1.0)
H = hit
flat = H & (ny > 0.94)
slope = H & (ny <= 0.94) & (ny > 0.5)
wall = H & (ny <= 0.5)
print("collider area (studs^2): flat %.3e  slope %.3e  wall %.3e" % (area[flat].sum(), area[slope].sum(), area[wall].sum()))
print("collider height (y) percentiles 1/10/50/90/99:", np.percentile(pos[H, 1], [1, 10, 50, 90, 99]).round(0))
# how tall are the walls: bucket wall colliders into 64-stud cells, vertical span per cell
cell = 64
wk = np.floor(pos[wall][:, [0, 2]] / cell).astype(np.int64)
keys = wk[:, 0] * 100000 + wk[:, 1]
order = np.argsort(keys)
ks, ys = keys[order], pos[wall][order, 1]
uniq, start = np.unique(ks, return_index=True)
ymin = np.minimum.reduceat(ys, start)
ymax = np.maximum.reduceat(ys, start)
span = ymax - ymin
print("wall cells", len(uniq), "vertical span of wall colliders per 64-stud cell: p50 %.0f p90 %.0f p99 %.0f max %.0f; cells with span>60: %d, >150: %d" % (
    np.percentile(span, 50), np.percentile(span, 90), np.percentile(span, 99), span.max(), (span > 60).sum(), (span > 150).sum()))

# visual (non-hitbox) parts: what are they
vis = ~H
names = collections.Counter((meta[i][0], meta[i][1]) for i in np.nonzero(vis)[0])
print("visual part names:", names.most_common(25))
big = np.nonzero(vis & (size.max(1) > 400))[0]
print("visual parts with a side > 400:", len(big))
vs = size[vis]
print("visual size max-side percentiles 50/90/99/max:", np.percentile(vs.max(1), [50, 90, 99, 100]).round(0))
print("visual collide true:", int(collide[vis].sum()), "of", int(vis.sum()), "; with image child:", int(has_img[vis].sum()))

# ---- picture
x0, z0 = pos[:, 0].min() - 200, pos[:, 2].min() - 200
x1, z1 = pos[:, 0].max() + 200, pos[:, 2].max() + 200
W, Hh = int((x1 - x0) / scale), int((z1 - z0) / scale)
print("image", W, Hh, "studs", round(x1 - x0), round(z1 - z0))
img = Image.new("RGB", (W, Hh), (16, 18, 24))
d = ImageDraw.Draw(img)
ylo, yhi = np.percentile(pos[flat | slope, 1], [2, 98])


def poly(i):
    ax = [k for k in range(3) if k != thin[i]]
    u = R[i][:, ax[0]] * size[i, ax[0]] / 2
    v = R[i][:, ax[1]] * size[i, ax[1]] / 2
    c = pos[i]
    pts = [c + u + v, c + u - v, c - u - v, c - u + v]
    return [((p[0] - x0) / scale, (p[2] - z0) / scale) for p in pts]


# visual big parts first (scenery), dim
for i in np.nonzero(vis & (transp < 0.9))[0]:
    sx, sz = size[i, 0], size[i, 2]
    r = max(sx, sz) / 2
    if r < 6:
        continue
    cx, cz = (pos[i, 0] - x0) / scale, (pos[i, 2] - z0) / scale
    rr = max(1, r / scale * 0.5)
    d.rectangle([cx - rr, cz - rr, cx + rr, cz + rr], fill=(46, 52, 70))
idx = np.nonzero(flat | slope)[0]
idx = idx[np.argsort(pos[idx, 1])]
for i in idx:
    t = min(1.0, max(0.0, (pos[i, 1] - ylo) / max(1.0, yhi - ylo)))
    col = (int(70 + 185 * t), int(200 - 60 * t), int(235 - 190 * t))     # low = cyan, high = orange
    p = poly(i)
    if max(abs(p[0][0] - p[2][0]), abs(p[0][1] - p[2][1])) < 1.2:
        d.point(p[0], fill=col)
    else:
        d.polygon(p, fill=col)
img.save(name + "_plan.png")
print("y colour range", round(ylo), round(yhi), "saved")
json.dump({"x0": x0, "z0": z0, "scale": scale, "W": W, "H": Hh, "ylo": ylo, "yhi": yhi}, open(name + "_plan.json", "w"))
