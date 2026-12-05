"""One picture, one scale: today's map, the Night City reference, the Highway reference."""
import re
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

S = 50.0                                   # studs per pixel
F = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", n)
f1, f2, f3 = F(40), F(26), F(20)


def flats(name):
    a = np.load(name + ".npz")["a"]
    ok = np.isfinite(a[:, :15]).all(1) & (np.abs(a[:, 0:3]) < 1e6).all(1)
    a = a[ok]
    paths = json.load(open(name + ".json"))["paths"]
    pidx = a[:, 20].astype(int)
    hit = np.array(["itbox" in paths[i] or "HITBOX" in paths[i] for i in pidx])
    pos, R, size = a[:, 0:3], a[:, 3:12].reshape(-1, 3, 3), a[:, 12:15]
    thin = size.argmin(1)
    ny = np.abs(R[np.arange(len(a)), 1, thin])
    sel = np.nonzero(hit & (ny > 0.9))[0]
    return pos[sel], R[sel], size[sel], thin[sel]


def draw_roads(d, name, ox, oy, col, grow=0.0):
    P, R, Sz, T = flats(name)
    x0, z0, x1, z1 = P[:, 0].min(), P[:, 2].min(), P[:, 0].max(), P[:, 2].max()
    for i in range(len(P)):
        ax = [k for k in range(3) if k != T[i]]
        u = R[i][:, ax[0]] * (Sz[i, ax[0]] / 2 + grow)
        v = R[i][:, ax[1]] * (Sz[i, ax[1]] / 2 + grow)
        c = P[i]
        pts = [c + u + v, c + u - v, c - u - v, c - u + v]
        d.polygon([(ox + (p[0] - x0) / S, oy + (p[2] - z0) / S) for p in pts], fill=col)
    return (x1 - x0), (z1 - z0)


W, H = 2780, 2640
img = Image.new("RGB", (W, H), (14, 17, 24))
d = ImageDraw.Draw(img)
d.text((40, 28), "TODAY'S MAP AND THE TWO REFERENCE MAPS, ALL AT ONE SCALE", font=f1, fill=(240, 244, 250))
d.text((40, 80), "1 pixel = 50 studs. The grid squares are 5,000 x 5,000 studs (26 s at the Roadster's 190 studs/s).", font=f3, fill=(150, 160, 178))
for gx in range(0, W, 100):
    d.line([(gx, 130), (gx, H)], fill=(24, 28, 38))
for gy in range(130, H, 100):
    d.line([(0, gy), (W, gy)], fill=(24, 28, 38))

# ---- today's map
src = open(r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\src\Shared\RoadNetwork.lua", encoding="utf-8").read()
nodes = {m.group(1): (float(m.group(2)), float(m.group(4))) for m in re.finditer(r'node\("([^"]+)",\s*(-?[\d.]+),\s*(-?[\d.]+),\s*(-?[\d.]+)\)', src)}
chains = []
for m in re.finditer(r'chain\("([^"]+)",\s*\{([^}]*)\}\s*,\s*\{([^}]*)\}', src):
    names = re.findall(r'"([^"]+)"', m.group(2))
    chains.append((m.group(1), names, 'kind = "highway"' in m.group(3)))
TX, TY = 60, 230
wx0, wz0, wx1, wz1 = -2300, -1550, 11150, 2950


def tp(x, z):
    return (TX + (x - wx0) / S, TY + (z - wz0) / S)


d.rectangle([tp(wx0, wz0), tp(wx1, wz1)], fill=(26, 40, 34), outline=(120, 220, 150), width=2)
d.rectangle([tp(wx0, 2290), tp(wx1, wz1)], fill=(22, 44, 70))
for nm, names, hw in chains:
    pts = [tp(*nodes[n]) for n in names if n in nodes]
    if len(pts) >= 2:
        d.line(pts, fill=(255, 190, 90) if hw else (120, 220, 150), width=2 if hw else 1)
# old map's ring + grid are computed in the file: mark the area
d.rectangle([tp(-1500, -1250), tp(3300, 2250)], outline=(120, 220, 150))
d.text((TX, TY - 62), "TESLA ROADSTER CHASE TODAY", font=f2, fill=(120, 220, 150))
d.text((TX, TY - 30), "13,450 x 4,500 studs", font=f3, fill=(170, 180, 196))
d.text(tp(-1300, 300), "old map", font=f3, fill=(210, 220, 232))
d.text(tp(8300, 2380), "Halo City", font=f3, fill=(210, 220, 232))

# ---- Night City
NX, NY = 60, 560
w, h = draw_roads(d, "nightcity", NX, NY, (110, 190, 255))
d.text((NX, NY - 62), 'REFERENCE "NIGHT CITY"', font=f2, fill=(110, 190, 255))
d.text((NX, NY - 30), "roads cover %s x %s studs; about 152,000 studs of road" % (format(int(round(w, -2)), ","), format(int(round(h, -2)), ",")), font=f3, fill=(170, 180, 196))

# ---- Highway (Shuto)
HX, HY = 1300, 190
w, h = draw_roads(d, "shuto", HX, HY, (255, 150, 70), grow=18.0)
d.text((HX + 60, HY + 30), 'REFERENCE "HIGHWAY"', font=f2, fill=(255, 150, 70))
d.text((HX + 60, HY + 64), "(the Shuto Expressway map)", font=f3, fill=(170, 180, 196))
d.text((HX + 60, HY + 92), "%s x %s studs" % (format(int(round(w, -2)), ","), format(int(round(h, -2)), ",")), font=f3, fill=(170, 180, 196))
d.text((HX + 60, HY + 120), "about 617,000 studs of road, most 54-92 wide", font=f3, fill=(170, 180, 196))
d.text((HX + 60, HY + 148), "(drawn 36 studs fatter so it shows)", font=f3, fill=(110, 120, 138))

# ---- the size options, drawn from today's map's west edge
OX, OY = 60, 1000
d.text((OX, OY - 62), "HOW BIG? THE THREE SIZES IN THE QUESTION", font=f2, fill=(240, 244, 250))
d.text((OX, OY - 30), "each drawn with today's map (green) inside it", font=f3, fill=(170, 180, 196))
opts = [("A  26,000 x 12,000", 26000, 12000, (255, 220, 90)), ("B  40,000 x 16,000", 40000, 16000, (255, 150, 70)), ("C  60,000 x 24,000", 60000, 24000, (255, 90, 110))]
y = OY
for label, ww, hh, col in opts:
    # today's map sits at the bottom-left (south-west) of each
    d.rectangle([OX, y, OX + ww / S, y + hh / S], outline=col, width=3)
    d.rectangle([OX, y + hh / S - 4500 / S, OX + 13450 / S, y + hh / S], fill=(26, 40, 34), outline=(120, 220, 150), width=2)
    d.text((OX + 12, y + 10), label + " studs", font=f2, fill=col)
    y += hh / S + 46
img.save("compare.png")
small = img.copy()
small.thumbnail((1250, 1350))
small.save("compare_small.png")
print("ok", len(nodes), len(chains))
