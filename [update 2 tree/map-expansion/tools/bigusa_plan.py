"""Top-down plan of the Big USA City reference (dump_place.py output), coloured by its hitbox layers. Read only.

    python -I tools/bigusa_plan.py refs/bigusa/bigusa <studs per px> <out.png> [x0 z0 x1 z1]
"""
import sys
import json
import collections
import numpy as np
from PIL import Image, ImageDraw

name, scale, out = sys.argv[1], float(sys.argv[2]), sys.argv[3]
a = np.load(name + ".npz")["a"]
info = json.load(open(name + ".json"))
paths = info["paths"]
ok = np.isfinite(a[:, :15]).all(1) & (np.abs(a[:, 0:3]) < 1e6).all(1)
a = a[ok]
pos, R, size = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15]
pidx, cls = a[:, 20].astype(int), a[:, 22].astype(int)

LAYERS = [  # (substring of the path, colour, name), drawn in this order
    ("Terrain_Hitbox", (36, 44, 40), "terrain"),
    ("Grass_Hitbox", (52, 110, 60), "grass"),
    ("Sidewalk_Hitbox", (150, 150, 150), "sidewalk"),
    ("Road_Hitbox", (58, 58, 64), "road"),
    ("RoadTrim_Hitbox", (220, 200, 90), "road trim"),
    ("TramLine_Hitbox", (240, 120, 40), "tram line"),
    ("TrainTracks_Hitbox", (200, 60, 200), "train tracks"),
    ("Building_Hitbox", (70, 120, 220), "building"),
    ("Wall_Hitbox", (230, 70, 70), "wall"),
    ("Guardrail_Hitbox", (255, 255, 255), "guardrail"),
]
layer = np.full(len(a), -1)
for li, (sub, _, _) in enumerate(LAYERS):
    hit = np.array([sub in paths[i] for i in pidx])
    layer[hit] = li
H = layer >= 0
print("parts in hitbox layers", int(H.sum()), "of", len(a))

# numbers per layer
thin = size.argmin(1)
normal = R[np.arange(len(a)), :, thin]
ny = np.abs(normal[:, 1])
others = np.sort(size, 1)[:, 1:]
area = others[:, 0] * others[:, 1] * np.where(cls == 2, 0.5, 1.0)
for li, (sub, _, nm) in enumerate(LAYERS):
    m = layer == li
    if not m.any():
        continue
    p = pos[m]
    print("%-12s n %6d  x %7.0f..%7.0f  z %7.0f..%7.0f  y p1/p50/p99 %6.0f %6.0f %6.0f  flat area %.3e  steep area %.3e" % (
        nm, m.sum(), p[:, 0].min(), p[:, 0].max(), p[:, 2].min(), p[:, 2].max(),
        *np.percentile(p[:, 1], [1, 50, 99]), area[m & (ny > 0.9)].sum(), area[m & (ny <= 0.9)].sum()))

road = layer == 3
x0, x1 = pos[H, 0].min(), pos[H, 0].max()
z0, z1 = pos[H, 2].min(), pos[H, 2].max()
if len(sys.argv) >= 8:
    x0, z0, x1, z1 = map(float, sys.argv[4:8])
print("extent x %.0f..%.0f z %.0f..%.0f = %.0f x %.0f studs" % (x0, x1, z0, z1, x1 - x0, z1 - z0))
W, Hh = int((x1 - x0) / scale) + 1, int((z1 - z0) / scale) + 1
img = Image.new("RGB", (W, Hh), (14, 16, 20))
d = ImageDraw.Draw(img)

# each part: wedges (cls 2) are triangles in their local Y-Z plane; everything else its box's top-down outline
def corners(i):
    s = size[i] / 2
    r = R[i]
    if cls[i] == 2:  # WedgePart: right triangle, vertices (y,z) = (-,-), (-,+), (+,+); thickness along x
        loc = [(-s[0], -s[1], -s[2]), (-s[0], -s[1], s[2]), (-s[0], s[1], s[2]), (s[0], -s[1], -s[2]), (s[0], -s[1], s[2]), (s[0], s[1], s[2])]
    else:
        loc = [(sx * s[0], sy * s[1], sz * s[2]) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    w = pos[i] + np.array(loc) @ r.T
    return w[:, [0, 2]]

def hull(pts):
    pts = sorted(set(map(tuple, np.round(pts, 2))))
    if len(pts) < 3:
        return pts
    def cross(o, p, q):
        return (p[0] - o[0]) * (q[1] - o[1]) - (p[1] - o[1]) * (q[0] - o[0])
    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]

for li, (sub, col, nm) in enumerate(LAYERS):
    idx = np.nonzero(layer == li)[0]
    for i in idx:
        if pos[i, 0] < x0 - 200 or pos[i, 0] > x1 + 200 or pos[i, 2] < z0 - 200 or pos[i, 2] > z1 + 200:
            continue
        h = hull(corners(i))
        if len(h) < 3:
            continue
        d.polygon([((x - x0) / scale, (z - z0) / scale) for x, z in h], fill=col)

# scale bar + legend
bar = 1000 / scale
d.rectangle([20, Hh - 30, 20 + bar, Hh - 22], fill=(255, 255, 255))
d.text((20, Hh - 20), "1000 studs", fill=(255, 255, 255))
y = 10
for sub, col, nm in LAYERS:
    d.rectangle([10, y, 24, y + 10], fill=col)
    d.text((30, y), nm, fill=(255, 255, 255))
    y += 14
img.save(out)
print("saved", out, img.size)
