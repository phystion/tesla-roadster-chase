"""Section drawings of a car's OBJs (plain Python: numpy + PIL, no Blender): the triangles cut by planes, drawn as lines by
role, with the game's seated stand-ins and the eye. For looking, not for numbers.

python tools/sections.py --set DIR [--set2 DIR2] --out PNG --planes z=0.6,z=1.2,x=-1.3 [--eye x,y,z] [--box x0,x1,y0,y1,z0,z1]
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")
COL = {"Paint": (40, 40, 40), "Trim": (130, 90, 40), "Accent": (0, 170, 200), "HeadLamp": (200, 170, 0), "TailLamp": (220, 30, 30),
       "Glass": (40, 90, 255), "Interior": (200, 0, 200)}
COL2 = {k: (0, 160, 60) for k in ROLES}


def read_obj(path):
    V, F, c = [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(F)


def cut(V, F, axis, value, normals=False):
    """Segments where the plane coord[axis] = value cuts the triangles: (n, 2, 3) (+ each triangle's unit normal)."""
    P = V[F]                       # (n, 3, 3)
    d = P[:, :, axis] - value
    segs = []
    for k in range(3):
        a, b = k, (k + 1) % 3
        m = (d[:, a] * d[:, b]) < 0
        t = d[m, a] / (d[m, a] - d[m, b])
        segs.append((np.nonzero(m)[0], P[m, a] + (P[m, b] - P[m, a]) * t[:, None]))
    out = {}
    for idx, pts in segs:
        for i, p in zip(idx, pts):
            out.setdefault(i, []).append(p)
    keys = [k for k, v in out.items() if len(v) >= 2]
    S = np.array([out[k][:2] for k in keys]).reshape(-1, 2, 3)
    if not normals:
        return S
    n = np.cross(P[keys, 1] - P[keys, 0], P[keys, 2] - P[keys, 0]) if keys else np.zeros((0, 3))
    n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None] if keys else n
    return S, n


def head_capsule_pts():
    rec = math.radians(18)
    up = np.array((0, math.cos(rec), math.sin(rec)))
    H = np.array((-1.30, 1.35, 0.75))
    return H + up * 2.05, 0.65


def main():
    a = sys.argv[1:]

    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    sets = [(opt("--set"), COL)] + ([(opt("--set2"), COL2)] if opt("--set2") else [])
    planes = [(p.split("=")[0], float(p.split("=")[1])) for p in opt("--planes", "z=0.6").split(",")]
    eye = np.array([float(v) for v in opt("--eye").split(",")]) if opt("--eye") else None
    meshes = []
    for folder, col in sets:
        for r in ROLES:
            p = os.path.join(folder, r + ".obj")
            if os.path.exists(p):
                V, F = read_obj(p)
                meshes.append((r, V, F, col))
    S = float(opt("--scale", "90"))          # pixels per stud
    win = [float(v) for v in opt("--win").split(",")] if opt("--win") else None   # u0,u1,v0,v1
    tiles = []
    for ax, val in planes:
        if ax == "z":       # looking from behind (+Z) toward the nose: x to the right, y up
            u_ax, v_ax, ur, vr, axis = 0, 1, (-3.8, 3.8), (0.0, 4.8), 2
        elif ax == "x":     # from the left: z to the right (nose left), y up
            u_ax, v_ax, ur, vr, axis = 2, 1, (-8.8, 8.0), (0.0, 4.8), 0
        else:               # y: from above, x right, z down (nose up)
            u_ax, v_ax, ur, vr, axis = 0, 2, (-3.8, 3.8), (-8.8, 8.0), 1
        if win:
            ur, vr = (win[0], win[1]), (win[2], win[3])
        W, H = int((ur[1] - ur[0]) * S), int((vr[1] - vr[0]) * S)
        im = Image.new("RGB", (W, H + 30), (250, 250, 248))
        dr = ImageDraw.Draw(im)

        def px(u, v):
            if ax == "y":
                return ((u - ur[0]) * S, 30 + (v - vr[0]) * S)
            return ((u - ur[0]) * S, 30 + (vr[1] - v) * S)
        # grid every 0.5 (1.0 darker); every 0.1 when zoomed in
        if S >= 200:
            for g in np.arange(math.ceil(ur[0] * 10) / 10, ur[1], 0.1):
                dr.line([px(g, vr[0]), px(g, vr[1])], fill=(236, 236, 236))
            for g in np.arange(math.ceil(vr[0] * 10) / 10, vr[1], 0.1):
                dr.line([px(ur[0], g), px(ur[1], g)], fill=(236, 236, 236))
        for g in np.arange(math.ceil(ur[0] * 2) / 2, ur[1], 0.5):
            dr.line([px(g, vr[0]), px(g, vr[1])], fill=(215, 215, 215) if g % 1 else (185, 185, 185))
            if S >= 200:
                dr.text(px(g, vr[0] + 0.02 * (vr[1] - vr[0])), "%.1f" % g, fill=(120, 120, 120))
        for g in np.arange(math.ceil(vr[0] * 2) / 2, vr[1], 0.5):
            dr.line([px(ur[0], g), px(ur[1], g)], fill=(215, 215, 215) if g % 1 else (185, 185, 185))
            if S >= 200:
                dr.text(px(ur[0] + 0.01 * (ur[1] - ur[0]), g), "%.1f" % g, fill=(120, 120, 120))
        for r, V, F, col in meshes:
            segs, nrm = cut(V, F, axis, val, normals=True)
            for s, n in zip(segs, nrm):
                p0 = px(s[0][u_ax] if u_ax < 3 else 0, s[0][v_ax])
                p1 = px(s[1][u_ax], s[1][v_ax])
                dr.line([p0, p1], fill=col[r], width=2)
                if S >= 200:
                    # the face's front side: a short tick toward its normal (Roblox draws only that side)
                    m = (s[0] + s[1]) / 2
                    nu, nv = n[u_ax], n[v_ax]
                    L = math.hypot(nu, nv)
                    if L > 1e-6:
                        q = px(m[u_ax] + nu / L * 0.03, m[v_ax] + nv / L * 0.03)
                        dr.line([px(m[u_ax], m[v_ax]), q], fill=col[r], width=1)
        # the seated stand-ins: the Solara dummy's head box and the capsule head, both seats
        for sx in (-1, 1):
            hc, hr = head_capsule_pts()
            hc = hc * (sx * -1, 1, 1) if sx > 0 else hc
            box = ((sx * 1.3 - 0.55, sx * 1.3 + 0.55), (2.73, 3.83), (0.57, 1.67))
            if ax == "z" and box[2][0] <= val <= box[2][1]:
                dr.rectangle([px(box[0][0], box[1][1]), px(box[0][1], box[1][0])], outline=(255, 120, 0), width=2)
            if ax == "x" and box[0][0] <= val <= box[0][1]:
                dr.rectangle([px(box[2][0], box[1][1]), px(box[2][1], box[1][0])], outline=(255, 120, 0), width=2)
            # capsule head circle cut by the plane
            dd = val - hc[axis]
            if abs(dd) < hr:
                rr = math.sqrt(hr * hr - dd * dd)
                cu, cv = hc[u_ax], hc[v_ax]
                p0, p1 = px(cu - rr, cv + rr), px(cu + rr, cv - rr)
                dr.ellipse([min(p0[0], p1[0]), min(p0[1], p1[1]), max(p0[0], p1[0]), max(p0[1], p1[1])], outline=(255, 0, 120), width=2)
        if eye is not None:
            e = px(eye[u_ax], eye[v_ax])
            dr.ellipse([e[0] - 5, e[1] - 5, e[0] + 5, e[1] + 5], fill=(0, 150, 0))
        dr.text((6, 6), "%s = %.2f   (grid 0.5; %s)" % (ax, val, {"z": "from behind: x right, y up", "x": "from the left: nose left",
                                                                    "y": "from above: nose up"}[ax]), fill=(0, 0, 0))
        tiles.append(im)
    # stack
    Wt = max(t.width for t in tiles)
    Ht = sum(t.height for t in tiles)
    out = Image.new("RGB", (Wt, Ht), (255, 255, 255))
    y = 0
    for t in tiles:
        out.paste(t, (0, y)); y += t.height
    out.save(opt("--out"))
    print("wrote", opt("--out"), out.size)


if __name__ == "__main__":
    main()
