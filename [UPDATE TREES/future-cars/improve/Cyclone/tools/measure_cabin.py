"""The cabin cavity of the uploaded Cyclone, measured for the cabin's panels (game frame).

blender --background --factory-startup --python measure_cabin.py   -> ..\\measure\\cabin.json
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cyc  # noqa: E402

OUT = os.path.join(cyc.CAR, "measure")
roles = cyc.load_roles(roles=cyc.BODY_ROLES)
bv = cyc.role_bvhs(roles)
shell = {r: bv[r] for r in ("Paint", "Trim", "Glass")}
opaque = {r: bv[r] for r in ("Paint", "Trim")}
res = {}


def hit(o, d, which=shell):
    h = cyc.first_hit(which, o, d)
    return None if h is None else [round(float(v), 4) for v in h[2]] + [h[1]]


# 1. side skins seen from the cabin's middle line: per z and y, the first surface going out (left and right)
side = []
for z in np.arange(-5.0, 3.01, 0.25):
    for y in np.arange(0.5, 3.61, 0.1):
        side.append({"z": round(float(z), 2), "y": round(float(y), 2),
                     "L": hit((0.0, y, z), (-1, 0, 0)), "R": hit((0.0, y, z), (1, 0, 0))})
res["side"] = side

# 2. the roof's underside: per x, z the first surface straight up from y 2.6
roof = []
for x in np.arange(-2.4, 2.41, 0.2):
    for z in np.arange(-5.2, 3.01, 0.2):
        roof.append({"x": round(float(x), 2), "z": round(float(z), 2), "up": hit((x, 2.6, z), (0, 1, 0)),
                     "up_opaque": hit((x, 2.6, z), (0, 1, 0), opaque)})
res["roof"] = roof

# 3. below: per x, z the first surface straight down from y 2.0 (a floor?), and from y 1.2
below = []
for x in np.arange(-2.6, 2.61, 0.2):
    for z in np.arange(-5.0, 3.01, 0.25):
        below.append({"x": round(float(x), 2), "z": round(float(z), 2), "down2": hit((x, 2.0, z), (0, -1, 0)),
                      "down1": hit((x, 1.2, z), (0, -1, 0))})
res["below"] = below

# 4. forward and back from the seats' plane: per x, y the first surface ahead (from z 0) and behind (from z 0.6)
fb = []
for x in np.arange(-2.6, 2.61, 0.2):
    for y in np.arange(0.5, 3.61, 0.1):
        fb.append({"x": round(float(x), 2), "y": round(float(y), 2), "fwd": hit((x, y, 0.0), (0, 0, -1)),
                   "back": hit((x, y, 0.6), (0, 0, 1)), "fwd_opaque": hit((x, y, 0.0), (0, 0, -1), opaque)})
res["fwd_back"] = fb

# 5. the glass's outline: for the side glass, per z its lowest and highest y (outer sheet, from outside); the windscreen's
#    lower edge per x (from above, the lowest glass y), its top edge per x
V, N, F, C, centre, size = roles["Glass"]
cen = V[F].mean(1)
outline = {"side_L": [], "side_R": [], "ws_bottom": [], "ws_top": []}
for z in np.arange(-4.0, 3.01, 0.1):
    for key, sx in (("side_L", -1), ("side_R", 1)):
        ys = []
        for y in np.arange(2.0, 3.8, 0.02):
            h = cyc.first_hit(shell, (sx * 9.0, y, z), (-sx, 0, 0))
            if h is not None and h[1] == "Glass":
                ys.append(y)
        outline[key].append([round(float(z), 2), round(min(ys), 3) if ys else None, round(max(ys), 3) if ys else None])
for x in np.arange(-2.8, 2.81, 0.1):
    zs = []
    for z in np.arange(-5.6, -1.0, 0.02):
        h = cyc.first_hit(shell, (x, 9.0, z), (0, -1, 0))
        if h is not None and h[1] == "Glass":
            zs.append((z, float(h[2][1])))
    if zs:
        outline["ws_bottom"].append([round(float(x), 2), round(zs[0][0], 3), round(zs[0][1], 3)])
        outline["ws_top"].append([round(float(x), 2), round(zs[-1][0], 3), round(zs[-1][1], 3)])
res["glass_outline"] = outline

# 6. the windscreen's inner sheet height over x, z (rays up from y 2.2 meeting glass), for the dash top
ws = []
for x in np.arange(-2.6, 2.61, 0.2):
    for z in np.arange(-5.4, -1.4, 0.2):
        ws.append({"x": round(float(x), 2), "z": round(float(z), 2), "up": hit((x, 2.2, z), (0, 1, 0)),
                   "down": hit((x, 4.5, z), (0, -1, 0))})
res["windscreen"] = ws

with open(os.path.join(OUT, "cabin.json"), "w") as f:
    json.dump(res, f)

# ---------------------------------------------------------------- summary
print("== side skin, z = -2, 0, 1: (y: L x role | R x role)")
for z in (-3.0, -2.0, 0.0, 1.0, 2.0):
    for r in side:
        if abs(r["z"] - z) < 1e-6 and abs((r["y"] * 10) % 3) < 1e-6:
            print("  z %5.2f y %.2f  L %s  R %s" % (r["z"], r["y"], r["L"], r["R"]))
print("== below from y 2.0 at x -1.3 / 0 / 1.3")
for x in (-1.4, 0.0, 1.4):
    print("  x", x, [(r["z"], r["down2"]) for r in below if abs(r["x"] - x) < 1e-6 and abs((r["z"] * 4) % 2) < 1e-6])
print("== forward from z 0 at x -1.4 (y: hit)")
for r in fb:
    if abs(r["x"] + 1.4) < 1e-6 and abs((r["y"] * 10) % 2) < 1e-6:
        print("  y %.2f fwd %s back %s" % (r["y"], r["fwd"], r["back"]))
print("== forward from z 0 at x 0")
for r in fb:
    if abs(r["x"]) < 1e-6 and abs((r["y"] * 10) % 2) < 1e-6:
        print("  y %.2f fwd %s back %s" % (r["y"], r["fwd"], r["back"]))
print("== glass outline side_L (z, lowest y, highest y)")
print("  ", [o for o in outline["side_L"] if abs((o[0] * 10) % 5) < 1e-6])
print("== windscreen bottom (x, z, y)", outline["ws_bottom"][::4])
print("== windscreen top (x, z, y)", outline["ws_top"][::4])
