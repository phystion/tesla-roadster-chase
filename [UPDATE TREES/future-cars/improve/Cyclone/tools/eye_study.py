"""Variant B: where should the eye be? Measured on export_B (or any export folder) for a list of eyes.

blender --background --factory-startup --python eye_study.py -- [--exp DIR] --eyes "x,y,z;x,y,z;..."
For each eye (glass and glass roof hidden, as the game draws first person): straight ahead, the elevations at which rays
leave the car (through the windscreen and through the roof), the windscreen frame's span, the road share of the lower half
(fp_view's way at pitch -8 and at the rest pitch -5), the bonnet share (lower-half rays meeting the car's own outside ahead
of the windscreen after passing a window), and the open-sky share of the upper half.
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

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return args[args.index(name) + 1] if name in args else default


EXP = os.path.abspath(opt("--exp", os.path.join(cyc.CAR, "export_B")))
eyes = [np.array([float(v) for v in s.split(",")]) for s in opt("--eyes").split(";")]
roles = ("Paint", "Trim", "HeadLamp", "TailLamp", "Interior", "CabinTrim", "Glass", "GlassRoof")
ex = cyc.load_roles(EXP, roles=roles)
L = {}
for r, m in ex.items():
    key = {"Glass": "GlassOuter"}.get(r, r)
    L[key] = (cyc.bvh_of([(m[0], m[2])]), m[0], m[2])
GLASS = ("GlassOuter", "GlassRoof")


def ray(eye, d):
    return vis.trace(L, eye, d, 200.0, pass_roles=GLASS, record=GLASS)


def straight_ahead(eye):
    clear, frame = [], []
    for el in np.arange(-20.0, 60.01, 0.1):
        d = np.array((0.0, math.sin(math.radians(el)), -math.cos(math.radians(el))))
        h, cross = ray(eye, d)
        if h is None and cross:
            clear.append(round(float(el), 1))
        elif h is not None and h[0] == "Trim" and h[1][2] < -1.4 and h[1][1] > 3.2:
            frame.append(round(float(el), 1))
    # clear intervals
    iv = []
    for e in clear:
        if iv and abs(e - iv[-1][1] - 0.1) < 1e-6:
            iv[-1][1] = e
        else:
            iv.append([e, e])
    return iv, ([min(frame), max(frame)] if frame else None)


def shares(eye, pitch):
    dirs = cyc.view_dirs(0.0, pitch, 70.0, 16 / 9, 96, 54)
    lower, upper = dirs[27:].reshape(-1, 3), dirs[:27].reshape(-1, 3)
    road = bonnet = 0
    for d in lower:
        h, cross = ray(eye, d)
        if h is None:
            road += 1
        elif cross and h[0] in ("Paint", "Trim", "HeadLamp") and h[1][2] < -4.4:
            bonnet += 1
    sky = 0
    for d in upper:
        h, cross = ray(eye, d)
        sky += h is None
    return round(road / len(lower), 3), round(bonnet / len(lower), 3), round(sky / len(upper), 3)


out = []
for e in eyes:
    iv, fr = straight_ahead(e)
    r8 = shares(e, -8.0)
    r5 = shares(e, -5.0)
    res = {"eye": e.round(3).tolist(), "clear_straight_ahead_deg": iv, "windscreen_frame_deg": fr,
           "road_share_pitch_-8": r8[0], "bonnet_share_pitch_-8": r8[1], "road_share_rest_-5": r5[0],
           "bonnet_share_rest_-5": r5[1], "open_sky_upper_half_rest": r5[2]}
    out.append(res)
    print("[eye]", json.dumps(res), flush=True)
with open(os.path.abspath(opt("--out", os.path.join(EXP, "eye_study.json"))), "w") as f:
    json.dump(out, f, indent=1)
