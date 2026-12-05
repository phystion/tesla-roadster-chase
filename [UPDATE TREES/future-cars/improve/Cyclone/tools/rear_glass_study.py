"""Variant C study: which Interior (cabin-colour) faces of variant B are seen from OUTSIDE through the rear glass, and which
of them are also seen from the seats.

blender --background --factory-startup --python rear_glass_study.py -- [--exp DIR] [--out JSON]
Outside: cameras above and behind the car (azimuth within 90 degrees of straight behind, 10 .. 89 degrees up, 8 .. 30 studs
off), every ray aimed at a random point ON a rear-glass triangle (the glass behind the roof, z > 1.3), so each one looks
through that glass; traced as Roblox draws (one-sided faces), the glass passed; the first front-facing face met after the
rear glass is tallied by role (Trim also by its own vertex colour). The rear deck (the engine lid behind that glass) is
sampled the same way with targets on the deck, no glass needed. Inside: the first front-facing face from both eyes (and 16
points round each, the head's own sway) over the free look (yaw +-150, pitch -45 .. 35, 1 degree), the glass hidden (first
person). A face is "seen from outside only" when the outside rays meet it and no inside ray does.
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
OUT = os.path.abspath(opt("--out", os.path.join(cyc.CAR, "measure", "rear_glass_study_B.json")))
roles = ("Paint", "Trim", "HeadLamp", "TailLamp", "Interior", "CabinTrim", "Glass", "GlassRoof")
ex = cyc.load_roles(EXP, roles=roles)
L = {}
for r, m in ex.items():
    L["GlassOuter" if r == "Glass" else r] = (cyc.bvh_of([(m[0], m[2])]), m[0], m[2])
GL = ("GlassOuter", "GlassRoof")
row = json.load(open(os.path.join(EXP, "row.json")))
rep = json.load(open(os.path.join(EXP, "report.json")))
iV, iF = ex["Interior"][0], ex["Interior"][2]
pieces = rep["roles"]["Interior"].get("pieces") or [["Interior", int(len(iF))]]     # (variant C's report names no pieces)
starts = np.cumsum([0] + [n for _, n in pieces])
tC, tF = ex["Trim"][3], ex["Trim"][2]


def piece_of(i):
    return pieces[int(np.searchsorted(starts, i, side="right") - 1)][0]


def colour_of_trim(i):
    return tuple(int(round(v * 255)) for v in tC[tF[i]].mean(0))


# the rear glass: the glass behind the roof that looks up (the rear window over the bulkhead; the rear quarter windows look
# sideways and are not part of the rear deck)
gV, gF = ex["Glass"][0], ex["Glass"][2]
gN = np.cross(gV[gF[:, 1]] - gV[gF[:, 0]], gV[gF[:, 2]] - gV[gF[:, 0]])
gN /= np.maximum(np.linalg.norm(gN, axis=1), 1e-12)[:, None]
rear = [t for t in range(len(gF)) if gV[gF[t]].mean(0)[2] > 1.3 and gN[t][1] > 0.3]
gA = np.array([np.linalg.norm(np.cross(gV[gF[t]][1] - gV[gF[t]][0], gV[gF[t]][2] - gV[gF[t]][0])) / 2 for t in rear])
rng = np.random.default_rng(23)


def point_on_rear_glass():
    t = rear[int(rng.choice(len(rear), p=gA / gA.sum()))]
    a, b = rng.random(2)
    if a + b > 1:
        a, b = 1 - a, 1 - b
    A, B, C = gV[gF[t]]
    return A + (B - A) * a + (C - A) * b


def camera():
    az = math.radians(rng.uniform(-90, 90))        # 0 = straight behind (+z)
    el = math.radians(rng.uniform(10, 89))
    r = rng.uniform(8, 30)
    return np.array((0.0, 2.0, 2.0)) + r * np.array((math.cos(el) * math.sin(az), math.sin(el), math.cos(el) * math.cos(az)))


out = {"exp": EXP, "rear_glass_triangles": len(rear),
       "rear_glass_box": [np.round(gV[gF[rear]].reshape(-1, 3).min(0), 3).tolist(), np.round(gV[gF[rear]].reshape(-1, 3).max(0), 3).tolist()]}
# 1. through the rear glass
tally, outside_faces = {}, {}
n = 0
for k in range(300):
    cam = camera()
    for j in range(200):
        tgt = point_on_rear_glass()
        d = tgt - cam
        dist_to = float(np.linalg.norm(d))
        h, cross = vis.trace(L, cam, d, 80.0, pass_roles=GL, record=GL)
        # it must really cross the rear glass at that target (a crossing within 0.01 of it), not stop before
        if not any(rl == "GlassOuter" and abs(dd - dist_to) < 0.02 for rl, dd in cross):
            continue
        n += 1
        if h is None:
            key = "nothing (out the other side)"
        elif h[0] == "Trim":
            key = "Trim %s" % (colour_of_trim(int(h[2])),)
        else:
            key = h[0]
        if h is not None and float(np.linalg.norm(h[1] - cam)) < dist_to - 0.02:
            key = "in front of the glass: " + key           # (met before the glass: not seen through it)
        tally[key] = tally.get(key, 0) + 1
        if h is not None and h[0] == "Interior" and not key.startswith("in front"):
            outside_faces[int(h[2])] = outside_faces.get(int(h[2]), 0) + 1
out["through_rear_glass"] = {"rays": n, "first_met": {k: [v, round(v / max(n, 1), 4)] for k, v in sorted(tally.items(), key=lambda kv: -kv[1])}}
print("[rear glass] rays through it:", n, json.dumps(out["through_rear_glass"]["first_met"]), flush=True)

# 2. the rear deck behind it (no glass): what is met first
tally2 = {}
n2 = 0
for k in range(150):
    cam = camera()
    for j in range(150):
        tgt = np.array((rng.uniform(-1.9, 1.9), 3.2, rng.uniform(2.6, 5.4)))
        h, cross = vis.trace(L, cam, tgt - cam, 80.0, pass_roles=(), record=GL)
        if h is None or not (abs(h[1][0]) < 1.9 and 2.6 < h[1][2] < 5.4 and h[1][1] > 2.6):
            continue
        n2 += 1
        key = ("Trim %s" % (colour_of_trim(int(h[2])),)) if h[0] == "Trim" else h[0]
        tally2[key] = tally2.get(key, 0) + 1
out["rear_deck"] = {"rays": n2, "first_met": {k: [v, round(v / max(n2, 1), 4)] for k, v in sorted(tally2.items(), key=lambda kv: -kv[1])}}
print("[rear deck] rays landing on it:", n2, json.dumps(out["rear_deck"]["first_met"]), flush=True)

# 3. from the seats (first person: every glass passed)
eye = np.array(row["eye"], float)
eyes = []
for e0 in (eye, eye * np.array((-1, 1, 1))):
    eyes.append(e0)
    for a in range(8):
        for rad in (0.08, 0.16):
            eyes.append(e0 + rad * np.array((math.cos(a * math.pi / 4), 0.5 * math.sin(a * math.pi / 4), math.sin(a * math.pi / 4))))
inside_faces = {}
dirs = vis.sphere_dirs((-150, 150), (-45, 35), 1.0)
for e in eyes:
    for d in dirs:
        h, cross = vis.trace(L, e, d, 60.0, pass_roles=GL, record=GL)
        if h is not None and h[0] == "Interior":
            inside_faces[int(h[2])] = inside_faces.get(int(h[2]), 0) + 1
print("[seats] Interior faces seen from the seats:", len(inside_faces), "of", len(iF), flush=True)


def mirror_face(i):
    """The Interior face mirrored in x (the other seat's twin), by its centre."""
    c = iV[iF[i]].mean(0) * np.array((-1, 1, 1))
    cen = iV[iF].mean(1)
    j = int(np.argmin(np.linalg.norm(cen - c, axis=1)))
    return j if np.linalg.norm(cen[j] - c) < 1e-3 else None


only_out = sorted(f for f in outside_faces if f not in inside_faces)
both = sorted(f for f in outside_faces if f in inside_faces)
out["interior_seen_through_rear_glass"] = {
    "faces": len(outside_faces),
    "by_piece": {p: sorted(int(f) for f in outside_faces if piece_of(f) == p) for p in sorted({piece_of(f) for f in outside_faces})},
    "also_seen_from_the_seats": [[int(f), piece_of(f), inside_faces[f]] for f in both],
    "seen_from_outside_only": [[int(f), piece_of(f), outside_faces[f], (lambda m: None if m is None else int(m))(mirror_face(f))] for f in only_out],
    "interior_faces_seen_from_the_seats": len(inside_faces), "interior_faces": int(len(iF))}
print("[interior] seen through the rear glass:", len(outside_faces), "also from the seats:", len(both), "outside only:", len(only_out), flush=True)
print("[interior] by piece:", json.dumps({p: len(v) for p, v in out["interior_seen_through_rear_glass"]["by_piece"].items()}), flush=True)
for f in only_out:
    print("    outside only: face %d (%s) rays %d centre %s mirror %s seen-from-seats(mirror) %s" % (
        f, piece_of(f), outside_faces[f], np.round(iV[iF[f]].mean(0), 3).tolist(), mirror_face(f),
        None if mirror_face(f) is None else inside_faces.get(mirror_face(f), 0)), flush=True)
for f in both:
    print("    also from the seats: face %d (%s) outside rays %d seat rays %d centre %s" % (
        f, piece_of(f), outside_faces[f], inside_faces[f], np.round(iV[iF[f]].mean(0), 3).tolist()), flush=True)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w") as fh:
    json.dump(out, fh, indent=1)
print("[study] wrote", OUT)
