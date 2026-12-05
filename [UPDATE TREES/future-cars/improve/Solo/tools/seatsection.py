"""Sections of a car's OBJs with the game's seated avatars (tools\\r15.py) cut by the same planes (numpy + PIL): for looking.

python tools/seatsection.py --set DIR --row JSON --out PNG --planes x=-1.0,z=-1.6 [--win u0,u1,v0,v1] [--scale 120] [--set2 DIR]
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import r15
from sections import read_obj, cut, ROLES, COL

COL2 = {k: (0, 170, 60) for k in ROLES}
BODY_COL = {"Head": (255, 110, 0), "UpperTorso": (230, 0, 120), "LowerTorso": (230, 0, 120), "LeftUpperArm": (0, 120, 230),
            "RightUpperArm": (0, 120, 230), "LeftLowerArm": (0, 160, 230), "RightLowerArm": (0, 160, 230), "LeftHand": (0, 190, 190),
            "RightHand": (0, 190, 190), "LeftUpperLeg": (150, 0, 200), "RightUpperLeg": (150, 0, 200), "LeftLowerLeg": (190, 60, 220),
            "RightLowerLeg": (190, 60, 220), "LeftFoot": (220, 120, 255), "RightFoot": (220, 120, 255)}


def main():
    a = sys.argv[1:]

    def opt(n, d=None):
        return a[a.index(n) + 1] if n in a else d
    row = json.load(open(opt("--row")))
    yk = row.get("yoke")
    if yk:
        yk = {"at": np.array(yk["at"], float), "tilt": float(yk["tilt"])}
    bodies = [r15.seated(row["seat"], False, yk)]
    if row.get("passenger", True):
        bodies.append(r15.seated(row["seat"], True, yk))
    meshes = []
    for folder, col in [(opt("--set"), COL)] + ([(opt("--set2"), COL2)] if opt("--set2") else []):
        for r in ROLES:
            p = os.path.join(folder, r + ".obj")
            if os.path.exists(p):
                V, F = read_obj(p)
                meshes.append((r, V, F, col))
    S = float(opt("--scale", "110"))
    win = [float(v) for v in opt("--win").split(",")] if opt("--win") else None
    planes = [(p.split("=")[0], float(p.split("=")[1])) for p in opt("--planes", "x=-1.0").split(",")]
    tiles = []
    for ax, val in planes:
        if ax == "z":
            u_ax, v_ax, ur, vr, axis = 0, 1, (-3.6, 3.6), (0.0, 4.6), 2
        elif ax == "x":
            u_ax, v_ax, ur, vr, axis = 2, 1, (-6.0, 1.5), (0.0, 4.6), 0
        else:
            u_ax, v_ax, ur, vr, axis = 0, 2, (-3.6, 3.6), (-6.0, 1.5), 1
        if win:
            ur, vr = (win[0], win[1]), (win[2], win[3])
        W, H = int((ur[1] - ur[0]) * S), int((vr[1] - vr[0]) * S)
        im = Image.new("RGB", (W, H + 30), (250, 250, 248))
        dr = ImageDraw.Draw(im)

        def px(u, v):
            if ax == "y":
                return ((u - ur[0]) * S, 30 + (v - vr[0]) * S)
            return ((u - ur[0]) * S, 30 + (vr[1] - v) * S)
        for g in np.arange(math.ceil(ur[0] * 10) / 10, ur[1], 0.1):
            dr.line([px(g, vr[0]), px(g, vr[1])], fill=(238, 238, 238) if abs(g * 2 - round(g * 2)) > 1e-6 else ((200, 200, 200) if abs(g - round(g)) > 1e-6 else (170, 170, 170)))
        for g in np.arange(math.ceil(vr[0] * 10) / 10, vr[1], 0.1):
            dr.line([px(ur[0], g), px(ur[1], g)], fill=(238, 238, 238) if abs(g * 2 - round(g * 2)) > 1e-6 else ((200, 200, 200) if abs(g - round(g)) > 1e-6 else (170, 170, 170)))
        for g in np.arange(math.ceil(ur[0]), ur[1], 1.0):
            dr.text(px(g + 0.02, vr[0] + 0.05), "%.0f" % g, fill=(110, 110, 110))
        for g in np.arange(math.ceil(vr[0]), vr[1], 1.0):
            dr.text(px(ur[0] + 0.03, g + 0.03), "%.0f" % g, fill=(110, 110, 110))
        for r, V, F, col in meshes:
            segs = cut(V, F, axis, val)
            for s in segs:
                dr.line([px(s[0][u_ax], s[0][v_ax]), px(s[1][u_ax], s[1][v_ax])], fill=col[r], width=2)
        for b in bodies:
            for n, (c, Ax, h) in r15.boxes(b).items():
                P, T = r15.box_mesh(c, Ax, h)
                segs = cut(P, T, axis, val)
                for s in segs:
                    dr.line([px(s[0][u_ax], s[0][v_ax]), px(s[1][u_ax], s[1][v_ax])], fill=BODY_COL.get(n, (0, 0, 0)), width=2)
            e = b["head_centre"] + np.array((0, 0.15, -0.35))
            q = px(e[u_ax], e[v_ax])
            dr.ellipse([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], fill=(0, 150, 0))
        if yk is not None:
            yf = r15.yoke_frame(yk["at"], yk["tilt"])
            for gx in (-0.43, 0.43):
                g = r15.pt(yf, (gx, -0.01, 0))
                q = px(g[u_ax], g[v_ax])
                dr.ellipse([q[0] - 4, q[1] - 4, q[0] + 4, q[1] + 4], outline=(0, 0, 0), width=2)
        dr.text((6, 6), "%s = %.2f   grid 0.1 / 0.5 / 1   %s" % (ax, val, {"z": "from behind: x right, y up", "x": "from the left: nose left",
                                                                         "y": "from above: nose up"}[ax]), fill=(0, 0, 0))
        tiles.append(im)
    Wt = max(t.width for t in tiles)
    Ht = sum(t.height for t in tiles)
    out = Image.new("RGB", (Wt, Ht), (255, 255, 255))
    y = 0
    for t in tiles:
        out.paste(t, (0, y))
        y += t.height
    out.save(opt("--out"))
    print("wrote", opt("--out"), out.size)


if __name__ == "__main__":
    main()
