"""Measure listed screens (section 8) on a set from a proposal's eye and yoke, and their clearance to the seated bodies:
blender --background --python tools/screen_try.py -- --set DIR --proposal JSON --screens JSON_FILE
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import checks as K
import checks_seat as CS
import r15

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


parts = K.load(opt("--set"))
pr = json.load(open(opt("--proposal")))
eye = np.array(pr["eye"])
eye_p = np.array(pr["eyePassenger"]) if pr.get("eyePassenger") else None
yk = {"at": np.array(pr["yoke"]["at"]), "tilt": pr["yoke"]["tilt"]}
bodies = [("driver", r15.seated(pr["seat"], False, yk))]
if pr.get("passengerSeat", True):
    bodies.append(("passenger", r15.seated(pr["seat"], True, yk)))
import carlib as C
car = C.bvh(C.join_parts([parts[r] for r in K.ROLES if r in parts and r != "Glass"]))


def mounted(sc):
    hits = 0
    if sc.get("stalk") is not None:
        for dv in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
            hits += car.ray_cast(C.Vector(sc["stalk"]), C.Vector(dv), 1.5)[0] is not None
    sp, Sc, SR, Ss, Bc, Bs = C.screen_part(sc["at"], sc["yaw"], sc["tilt"], sc["width"], sc.get("stalk"))
    pts = np.vstack([C.box_points(Bc, SR.T, Bs / 2, 0.04), C.box_points(Sc, SR.T, Ss / 2, 0.04)])
    return hits, round(float(min(car.find_nearest(C.Vector(p))[3] for p in pts)), 3)


for s in json.load(open(opt("--screens"))):
    sc = dict(s, at=np.array(s["at"]), stalk=np.array(s["stalk"]) if s.get("stalk") else None)
    m = K.screen_proof(parts, eye, yk, sc, eye_p)
    m["mounted"] = mounted(sc)
    print("TRY", json.dumps({"screen": s, "hidden": m["hidden_from_eye"], "hidden_at": m["hidden_at"], "off": m["deg_off_normal"],
                             "reach16": m["view"]["16x9"]["corners_reach"], "reach19": m["view"]["19.5x9"]["corners_reach"],
                             "rise": m["rim_rise_deg"], "yoke_in": m.get("yoke_swept_points_inside"), "yoke_gap": m.get("yoke_swept_least_gap"),
                             "bodies": CS.bodies_clear(CS.screen_solid(sc), bodies), "passenger": m.get("from_passenger_eye"),
                             "stalk_rays_of_6": m["mounted"][0], "bezel_gap": m["mounted"][1]}), flush=True)
