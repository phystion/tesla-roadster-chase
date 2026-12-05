"""Variant B: the roof's own triangles over the cabin, seen from above, to choose the glass panel along existing edges.

python -I roof_map.py      (plain Python + numpy + PIL)  ->  ..\\renders\\work\\roof_map.png, ..\\measure\\roof_faces.json
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
CAR = os.path.dirname(HERE)
UP = os.path.normpath(os.path.join(CAR, "..", "..", "upload", "Cyclone"))


def read(path):
    V, F, c = [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(q.split("/")[0]) - 1 for q in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(F)


V, F = read(os.path.join(UP, "Paint.obj"))
GV, GF = read(os.path.join(UP, "Glass.obj"))
TV, TF = read(os.path.join(UP, "Trim.obj"))
a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
n = np.cross(b - a, c - a)
n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
cen = (a + b + c) / 3
sel = (cen[:, 1] > 3.2) & (cen[:, 2] > -2.6) & (cen[:, 2] < 2.6) & (np.abs(cen[:, 0]) < 2.6)
up = sel & (n[:, 1] > 0.25)
down = sel & (n[:, 1] < -0.25)
print("roof region faces: up", up.sum(), "down", down.sum(), "other", (sel & ~up & ~down).sum())

S = 140.0
W, H = int(6.0 * S) + 80, int(5.6 * S) + 80


def P(x, z):
    return (40 + (x + 3.0) * S, 40 + (z + 2.8) * S)


im = Image.new("RGB", (W, H), (250, 250, 248))
d = ImageDraw.Draw(im)
f = ImageFont.truetype("arial.ttf", 11)
rec = []
for i in np.nonzero(up)[0]:
    tri = [P(V[k][0], V[k][2]) for k in F[i]]
    shade = int(120 + 120 * n[i][1])
    d.polygon(tri, fill=(shade // 2, shade // 2 + 40, min(255, shade + 30)), outline=(20, 20, 30))
    d.text(P(cen[i][0], cen[i][2]), str(int(i)), font=f, fill=(255, 255, 255))
    rec.append({"i": int(i), "c": np.round(cen[i], 3).tolist(), "n": np.round(n[i], 3).tolist(),
                "v": np.round(V[F[i]], 3).tolist()})
# the glass (outline of its faces seen from above, faint) and the trim (engine cover) for orientation
for (VV, FF, col) in ((GV, GF, (120, 200, 210)), (TV, TF, (90, 90, 96))):
    cc = VV[FF].mean(1)
    for i in np.nonzero((cc[:, 1] > 3.0) & (cc[:, 2] > -2.6) & (cc[:, 2] < 2.6))[0]:
        d.polygon([P(VV[k][0], VV[k][2]) for k in FF[i]], outline=col)
for z in np.arange(-2.5, 2.6, 0.5):
    d.text((4, P(0, z)[1] - 6), "z %.1f" % z, font=f, fill=(0, 0, 0))
for x in np.arange(-2.5, 2.6, 0.5):
    d.text((P(x, 0)[0] - 10, 8), "x %.1f" % x, font=f, fill=(0, 0, 0))
d.line((P(-1.3, -2.8), P(-1.3, 2.8)), fill=(230, 110, 40))
d.line((P(1.3, -2.8), P(1.3, 2.8)), fill=(230, 110, 40))
im.save(os.path.join(CAR, "renders", "work", "roof_map.png"))
json.dump(rec, open(os.path.join(CAR, "measure", "roof_faces.json"), "w"), indent=0)
print("wrote roof_map.png,", len(rec), "up-facing roof faces")
