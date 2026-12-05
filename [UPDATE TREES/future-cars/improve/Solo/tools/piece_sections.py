"""Sections of one OBJ coloured by connected piece (numpy + PIL), with the other roles in grey: which piece is which.
python tools/piece_sections.py --obj PATH --set DIR --out PNG --planes z=-1.0,x=0 [--win u0,u1,v0,v1] [--scale 100]
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sections import read_obj, cut, ROLES

COLS = [(230, 40, 40), (40, 160, 40), (40, 80, 230), (230, 160, 0), (160, 0, 200), (0, 180, 180), (120, 80, 40), (230, 90, 170),
        (90, 90, 90), (180, 180, 40), (255, 120, 60)]


def pieces(V, F):
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in F])
    order = sorted(np.unique(comp), key=lambda k: -(comp == k).sum())
    return [np.nonzero(comp == k)[0] for k in order]


def main():
    a = sys.argv[1:]

    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    V, F = read_obj(opt("--obj"))
    ps = pieces(V, F)
    others = []
    for r in ROLES:
        p = os.path.join(opt("--set"), r + ".obj")
        if os.path.exists(p) and os.path.abspath(p) != os.path.abspath(opt("--obj")):
            others.append(read_obj(p))
    S = float(opt("--scale", "100"))
    win = [float(v) for v in opt("--win").split(",")] if opt("--win") else None
    tiles = []
    for pl in opt("--planes").split(","):
        ax, val = pl.split("=")[0], float(pl.split("=")[1])
        if ax == "z":
            u_ax, v_ax, ur, vr, axis = 0, 1, (-2.6, 2.6), (0.5, 4.5), 2
        elif ax == "x":
            u_ax, v_ax, ur, vr, axis = 2, 1, (-5.8, 1.2), (0.5, 4.5), 0
        else:
            u_ax, v_ax, ur, vr, axis = 0, 2, (-2.6, 2.6), (-5.8, 1.2), 1
        if win:
            ur, vr = (win[0], win[1]), (win[2], win[3])
        W, H = int((ur[1] - ur[0]) * S), int((vr[1] - vr[0]) * S)
        im = Image.new("RGB", (W, H + 26), (252, 252, 250))
        dr = ImageDraw.Draw(im)

        def px(u, v):
            if ax == "y":
                return ((u - ur[0]) * S, 26 + (v - vr[0]) * S)
            return ((u - ur[0]) * S, 26 + (vr[1] - v) * S)
        for g in np.arange(math.ceil(ur[0] * 10) / 10, ur[1], 0.1):
            dr.line([px(g, vr[0]), px(g, vr[1])], fill=(225, 225, 225) if abs(g * 2 - round(g * 2)) < 1e-6 else (243, 243, 243))
        for g in np.arange(math.ceil(vr[0] * 10) / 10, vr[1], 0.1):
            dr.line([px(ur[0], g), px(ur[1], g)], fill=(225, 225, 225) if abs(g * 2 - round(g * 2)) < 1e-6 else (243, 243, 243))
        for g in np.arange(math.ceil(ur[0]), ur[1], 1.0):
            dr.text(px(g + 0.02, vr[0] + 0.05), "%.0f" % g, fill=(110, 110, 110))
        for g in np.arange(math.ceil(vr[0]), vr[1], 1.0):
            dr.text(px(ur[0] + 0.03, g + 0.03), "%.0f" % g, fill=(110, 110, 110))
        for (Vo, Fo) in others:
            for s in cut(Vo, Fo, axis, val):
                dr.line([px(s[0][u_ax], s[0][v_ax]), px(s[1][u_ax], s[1][v_ax])], fill=(170, 170, 170), width=1)
        for k, idx in enumerate(ps):
            for s in cut(V, F[idx], axis, val):
                dr.line([px(s[0][u_ax], s[0][v_ax]), px(s[1][u_ax], s[1][v_ax])], fill=COLS[k % len(COLS)], width=2)
        dr.text((6, 6), "%s = %.2f  pieces: k0 red, k1 green, k2 blue, k3 orange, k4 purple, k5 cyan, k6 brown, k7 pink, k8 grey, k9 olive, k10 coral" % (ax, val), fill=(0, 0, 0))
        tiles.append(im)
    out = Image.new("RGB", (max(t.width for t in tiles), sum(t.height for t in tiles)), (255, 255, 255))
    y = 0
    for t in tiles:
        out.paste(t, (0, y))
        y += t.height
    out.save(opt("--out"))
    print("wrote", opt("--out"), out.size, [len(p) for p in ps])


if __name__ == "__main__":
    main()
