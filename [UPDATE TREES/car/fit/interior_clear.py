# How much room the uploaded cabin meshes have under the body's skin: every vertex of each placed mesh against the highest skin over it. Also the sideways room to the window / door at its height. From a body dump.
import json, os, sys, numpy as np
np.set_printoptions(precision=3, suppress=True)
INT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\interior"
dump = sys.argv[1]
d = json.load(open(dump, encoding="utf-8"))
TOP = [n for n in d["groups"] if n in ("Paint", "Glass", "GlassDeck", "DoorGlassL", "DoorGlassR", "DoorRoofGlassL", "DoorRoofGlassR", "DoorRoofFrameL", "DoorRoofFrameR", "DoorPaintL", "DoorPaintR", "WingBlade")]
tris = []
for n in TOP:
    g = d["groups"][n]
    v = np.array(g["verts"]).reshape(-1, 3); t = np.array(g["tris"]).reshape(-1, 3)
    tris.append(v[t])
T = np.concatenate(tris)
A, B, C = T[:, 0], T[:, 1], T[:, 2]
D0 = (B[:, 0] - A[:, 0]) * (C[:, 2] - A[:, 2]) - (C[:, 0] - A[:, 0]) * (B[:, 2] - A[:, 2])
OK = np.abs(D0) > 1e-9
def top_at(x, z):
    u = np.where(OK, ((x - A[:, 0]) * (C[:, 2] - A[:, 2]) - (C[:, 0] - A[:, 0]) * (z - A[:, 2])) / np.where(OK, D0, 1), -1)
    w = np.where(OK, ((B[:, 0] - A[:, 0]) * (z - A[:, 2]) - (x - A[:, 0]) * (B[:, 2] - A[:, 2])) / np.where(OK, D0, 1), -1)
    ins = OK & (u >= -1e-4) & (w >= -1e-4) & (u + w <= 1 + 1e-4)
    if not ins.any():
        return None
    y = A[:, 1] + (B[:, 1] - A[:, 1]) * u + (C[:, 1] - A[:, 1]) * w
    return y[ins].max()
ROW = {
 "CabinShell": ((0, 2.089149, -0.640379), None), "CabinTrim": ((-0.463175, 1.941736, -0.621862), None), "CabinLeather": ((0, 2.149157, 0.971818), None),
 "DoorTrimL": ((-2.728386, 1.85, -0.21), None), "DoorTrimR": ((2.728386, 1.85, -0.21), None),
 "YokeSoft": ((-1.3, 2.592825, -0.357292), np.array([[1, 0, 0], [0, 0.939693, 0.34202], [0, -0.34202, 0.939693]])),
 "YokeMetal": ((-1.3, 2.580818, -0.371642), np.array([[1, 0, 0], [0, 0.939693, 0.34202], [0, -0.34202, 0.939693]])),
 "MirrorMount": ((0.007548, 3.768236, -0.721229), None),
}
for name, (at, R) in ROW.items():
    pos = []
    for line in open(os.path.join(INT, name + ".obj"), encoding="ascii"):
        if line.startswith("v "):
            pos.append([float(x) for x in line.split()[1:4]])
    P = np.array(pos)
    if R is not None:
        P = P @ R.T
    P = P + np.array(at)
    cells = {}
    for p in P:
        k = (round(p[0] / 0.05), round(p[2] / 0.05))
        if k not in cells or p[1] > cells[k][1]:
            cells[k] = p
    worst = (1e9, None); none = 0
    for p in cells.values():
        y = top_at(p[0], p[2])
        if y is None:
            none += 1
        elif y - p[1] < worst[0]:
            worst = (y - p[1], p)
    print("%-13s x %6.2f %6.2f  y %5.2f %5.2f  z %6.2f %6.2f  least room over it %.3f at %s (%d cells past the skin)" % (name, P[:, 0].min(), P[:, 0].max(), P[:, 1].min(), P[:, 1].max(), P[:, 2].min(), P[:, 2].max(), worst[0], worst[1], none))
