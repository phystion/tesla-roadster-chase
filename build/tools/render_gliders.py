"""Reference renders of the game's own gliders (parts dumped from Shared/Gliders in Studio) for the shop art.

    python -I render_gliders.py gliders.json outdir

One 768 x 768 picture a glider on neutral grey: flat-shaded boxes / wedges / cylinders with a z-buffer, the camera below and
in front at three-quarters, the suspension lines as thin dark strokes. Also sheet.jpg with all nine.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

SRC, OUT = sys.argv[1], sys.argv[2]
SS = 2
W = 768 * SS
BG = (196, 200, 206)


def box_tris(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    v = [(-x, -y, -z), (x, -y, -z), (x, y, -z), (-x, y, -z), (-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)]
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]
    t = []
    for a, b, c, d in q:
        t += [(v[a], v[b], v[c]), (v[a], v[c], v[d])]
    return t


def wedge_tris(sx, sy, sz):
    x, y, z = sx / 2, sy / 2, sz / 2
    # Roblox wedge: the slope runs from the bottom front edge (-Z) up to the top back edge (+Z)
    a0, b0, c0 = (-x, -y, -z), (-x, -y, z), (-x, y, z)
    a1, b1, c1 = (x, -y, -z), (x, -y, z), (x, y, z)
    return [(a0, b0, c0), (a1, c1, b1), (a0, a1, b1), (a0, b1, b0), (b0, b1, c1), (b0, c1, c0), (a0, c0, c1), (a0, c1, a1)]


def cyl_tris(sx, sy, sz, n=20):
    r, h = min(sy, sz) / 2, sx / 2
    t = []
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        p0, p1 = (r * math.cos(a0), r * math.sin(a0)), (r * math.cos(a1), r * math.sin(a1))
        l0, l1, r0, r1 = (-h, *p0), (-h, *p1), (h, *p0), (h, *p1)
        t += [(l0, r0, r1), (l0, r1, l1), ((-h, 0, 0), l1, l0), ((h, 0, 0), r0, r1)]
    return t


def ball_tris(sx, sy, sz, n=12):
    r = min(sx, sy, sz) / 2
    t = []
    for i in range(n):
        for j in range(2 * n):
            def p(u, v):
                th, ph = math.pi * u / n, math.pi * v / n
                return (r * math.sin(th) * math.cos(ph), r * math.cos(th), r * math.sin(th) * math.sin(ph))
            a, b, c, d = p(i, j), p(i + 1, j), p(i + 1, j + 1), p(i, j + 1)
            t += [(a, b, c), (a, c, d)]
    return t


def world(cf, pts):
    px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    R = np.array([[r00, r01, r02], [r10, r11, r12], [r20, r21, r22]])
    return pts @ R.T + np.array([px, py, pz])


def render(g, path):
    tris, cols = [], []
    for p in g["parts"]:
        if p["t"] >= 0.95:
            continue
        s = p["s"]
        f = wedge_tris if s == "Wedge" else cyl_tris if s == "Cylinder" else ball_tris if s == "Ball" else box_tris
        for t in f(*p["size"]):
            tris.append(world(p["cf"], np.array(t, dtype=float)))
            cols.append(p["c"])
    T = np.array(tris)  # n, 3, 3
    pts = T.reshape(-1, 3)
    lo, hi = pts.min(0), pts.max(0)
    line_pts = np.array([[l[0:3], l[3:6]] for l in g["lines"]], dtype=float) if g["lines"] else np.zeros((0, 2, 3))
    allp = np.vstack([pts, line_pts.reshape(-1, 3)]) if len(line_pts) else pts
    lo, hi = allp.min(0), allp.max(0)
    centre = (lo + hi) / 2
    radius = np.linalg.norm(hi - lo) / 2
    # the camera: in front (-Z), to the left (-X), below (-Y)
    d = np.array([float(x) for x in sys.argv[3].split(",")]) if len(sys.argv) > 3 else np.array([-0.55, -0.42, -0.72])  # (argv 3: another camera side, e.g. "-0.5,0.55,-0.7" = from above)
    d /= np.linalg.norm(d)
    fov = math.radians(32)
    eye = centre + d * (radius / math.sin(fov / 2)) * 1.02
    fwd = (centre - eye) / np.linalg.norm(centre - eye)
    right = np.cross(fwd, np.array([0, 1, 0.0]))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    f = (W / 2) / math.tan(fov / 2)

    def proj(P):
        q = P - eye
        x, y, z = q @ right, q @ up, q @ fwd
        return np.stack([W / 2 + f * x / z, W / 2 - f * y / z, z], -1)

    S = proj(T.reshape(-1, 3)).reshape(-1, 3, 3)
    img = np.empty((W, W, 3), dtype=float)
    img[:] = BG
    zb = np.full((W, W), np.inf)
    light = right * -0.45 + up * 0.75 - fwd * 0.5
    light /= np.linalg.norm(light)
    for k in range(len(T)):
        a, b, c = T[k]
        nrm = np.cross(b - a, c - a)
        ln = np.linalg.norm(nrm)
        if ln < 1e-9:
            continue
        nrm /= ln
        view = eye - (a + b + c) / 3
        if nrm @ view < 0:
            nrm = -nrm
        shade = 0.52 + 0.48 * max(0.0, float(nrm @ light))
        col = np.array(cols[k], dtype=float) * shade
        (x0, y0, z0), (x1, y1, z1), (x2, y2, z2) = S[k]
        minx, maxx = max(0, int(min(x0, x1, x2))), min(W - 1, int(max(x0, x1, x2)) + 1)
        miny, maxy = max(0, int(min(y0, y1, y2))), min(W - 1, int(max(y0, y1, y2)) + 1)
        if minx > maxx or miny > maxy:
            continue
        den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
        if abs(den) < 1e-9:
            continue
        ys, xs = np.mgrid[miny : maxy + 1, minx : maxx + 1]
        xs, ys = xs + 0.5, ys + 0.5
        w0 = ((y1 - y2) * (xs - x2) + (x2 - x1) * (ys - y2)) / den
        w1 = ((y2 - y0) * (xs - x2) + (x0 - x2) * (ys - y2)) / den
        w2 = 1 - w0 - w1
        z = w0 * z0 + w1 * z1 + w2 * z2
        sub = zb[miny : maxy + 1, minx : maxx + 1]
        m = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (z < sub)
        sub[m] = z[m]
        img[miny : maxy + 1, minx : maxx + 1][m] = col
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    dr = ImageDraw.Draw(im)
    for seg in line_pts:
        s = proj(seg)
        dr.line([(s[0][0], s[0][1]), (s[1][0], s[1][1])], fill=(40, 42, 48), width=2 * SS)
    im = im.resize((W // SS, W // SS), Image.LANCZOS)
    im.save(path)
    return im


gl = json.load(open(SRC))
os.makedirs(OUT, exist_ok=True)
ims = []
for g in gl:
    ims.append(render(g, os.path.join(OUT, "ref_%s.png" % g["id"].lower())))
    print(g["id"], g["style"], len(g["parts"]), "parts", len(g["lines"]), "lines")
sheet = Image.new("RGB", (384 * 5, 384 * 2), BG)
for i, im in enumerate(ims):
    sheet.paste(im.resize((384, 384), Image.LANCZOS), ((i % 5) * 384, (i // 5) * 384))
sheet.save(os.path.join(OUT, "sheet.jpg"), quality=88)
