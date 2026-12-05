"""What a per-seat passenger arm pose would buy (code, not built): the passenger's lap pose with its arms swung further in
(DriverPose POSE.lapIn 22 -> 32 / 40), measured as seatcheck does, plus the inner arms' overlap with the driver's.
blender --background --python tools/laptuck.py -- --set DIR --proposal JSON --out JSON
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import r15
import seatcheck as SC

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


pr = json.load(open(opt("--proposal")))
folder = opt("--set")
shell = C.bvh(SC.load(folder, SC.SHELL_ROLES))
allp = SC.load(folder, SC.ALL_ROLES)
every = C.bvh(allp)
every_noseat = C.bvh(SC.seat_mask(allp, pr.get("seats_mask")))
yk = {"at": np.array(pr["yoke"]["at"]), "tilt": pr["yoke"]["tilt"]}
out = {}
d = r15.boxes(r15.seated(pr["seat"], False, yk))
for lap_in in (22, 32, 40):
    r15.POSE["lapIn"] = lap_in
    b = r15.seated(pr["seat"], True, yk)
    m = SC.measure(b, shell, every, every_noseat, 1)
    pb = r15.boxes(b)
    worst = 9e9
    for dn in ("RightUpperArm", "RightLowerArm", "RightHand", "UpperTorso"):
        c, Ax, h = d[dn]
        P = r15.box_points(c, Ax, h, 0.04, inside=True)
        for pn in ("LeftUpperArm", "LeftLowerArm", "LeftHand"):
            c2, A2, h2 = pb[pn]
            worst = min(worst, float(r15.obb_sdf(P, c2, A2, h2).min()))
    out["lapIn %d" % lap_in] = {"shoulders": m["shoulders"], "forearms": m["parts_least_distance"]["forearms"],
                               "hands": m["parts_least_distance"]["hands"], "inner_arms_overlap_with_driver": round(-worst, 3)}
r15.POSE["lapIn"] = 22
json.dump(out, open(opt("--out"), "w"), indent=1, default=float)
C.log("laptuck written", opt("--out"))
