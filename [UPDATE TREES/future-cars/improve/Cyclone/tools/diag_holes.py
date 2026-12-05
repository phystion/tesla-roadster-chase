"""Where the seat rays leave the car without glass, which cabin pieces meet the steered tyres, which liner faces look out.

blender --background --factory-startup --python diag_holes.py
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
import vis  # noqa: E402
from mathutils import Vector  # noqa: E402

EXP = cyc.EXPORT
row = json.load(open(os.path.join(EXP, "row.json")))
EYE = np.array(row["eye"])
ex = cyc.load_roles(EXP, roles=("Paint", "Trim", "HeadLamp", "TailLamp", "Glass", "Interior", "CabinTrim"))
L = {r: (cyc.bvh_of([(ex[r][0], ex[r][2])]), ex[r][0], ex[r][2]) for r in ex if r != "Glass"}
L["GlassOuter"] = (cyc.bvh_of([(ex["Glass"][0], ex["Glass"][2])]), ex["Glass"][0], ex["Glass"][2])

# 1. the hole rays: every back face crossed on the way out, and where
for eye, lab in ((EYE, "driver"), (EYE * np.array((-1, 1, 1)), "passenger")):
    for d in vis.sphere_dirs((-150, 150), (-45, 35), 1.5):
        h, cross = vis.trace(L, eye, d, 120.0, pass_roles=("GlassOuter",))
        if (h is None or np.linalg.norm(h[1] - eye) > 9.0) and not cross:
            # list the crossings (back faces) along the ray
            o = Vector(eye)
            dd = Vector(d).normalized()
            seq = []
            for _ in range(12):
                best = None
                for r, (t, V, F) in L.items():
                    hh = t.ray_cast(o, dd, 30.0)
                    if hh[0] is not None and (best is None or hh[3] < best[3]):
                        best = (r, hh[0], hh[1], hh[3])
                if best is None:
                    break
                seq.append((best[0], [round(v, 2) for v in best[1]], "back" if best[2].dot(dd) >= 0 else "front"))
                o = best[1] + dd * 1e-4
            yaw = math.degrees(math.atan2(d[0], -d[2]))
            pitch = math.degrees(math.asin(d[1]))
            print("[hole] %s yaw %.1f pitch %.1f: %s" % (lab, yaw, pitch, seq[:5]))

# 2. cabin points inside the steered / raised tyres
def tyre_sdf(q, hw, R):
    d = np.c_[np.abs(q[:, 0]) - hw, np.hypot(q[:, 1], q[:, 2]) - R]
    return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)


for role in ("Interior", "CabinTrim"):
    V = ex[role][0]
    for k, (x, y, z) in cyc.WHEELS.items():
        if k[0] != "F":
            continue
        for rise in (0.0, 1.14 - cyc.WHEEL_R):
            for a in (-30, -15, 0, 15, 30):
                c = np.array((x, y + rise, z))
                q = V - c
                ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
                q = np.c_[q[:, 0] * ca + q[:, 2] * sa, q[:, 1], -q[:, 0] * sa + q[:, 2] * ca]
                s = tyre_sdf(q, 0.50, cyc.WHEEL_R)
                bad = np.nonzero(s < 0.02)[0]
                if len(bad):
                    print("[tyre] %s %s rise %.2f steer %d: %d vertices, e.g. %s" % (role, k, rise, a, len(bad),
                          np.round(V[bad[:4]], 3).tolist()))

# 3. the CabinTrim faces that face out of the car (normal away from the cabin's axis) and the liner faces outside the side skins
V, F = ex["CabinTrim"][0], ex["CabinTrim"][2]
cen = V[F].mean(1)
print("[cabin] CabinTrim x range", V[:, 0].min().round(3), V[:, 0].max().round(3), "z range", V[:, 2].min().round(3), V[:, 2].max().round(3))
far = np.nonzero(np.abs(cen[:, 0]) > 2.95)[0]
print("[cabin] CabinTrim faces with |x| > 2.95:", len(far), np.round(cen[far[:10]], 2).tolist())
