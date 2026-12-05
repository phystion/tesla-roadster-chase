"""Measure today's uploaded body round the game's seats and draw it (files only).

blender --background --python tools/analyse.py -- --car Solo [--pictures] [--eye x,y,z]

Writes work/<car>_profiles.json (vertical ray stacks at the seat lines and the centre line, cross sections at the seat
station) and with --pictures work/<car>_*.png (side, top, front, rear three-quarter with the seated stand-ins at the
game's seats, and today's first person from the row's eye, glass hidden).
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import render as Rr

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


CAR = opt("--car", "Solo")
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))           # ...\future-cars
UP = os.path.join(ROOT, "upload", CAR)
WORK = os.path.join(HERE, "..", "work")
ROWS = {
    "Solo": {"eye": (-0.06, 3.45, -1.77), "wheels": [{"at": (-2.8335, 1.2365, -4.455), "radius": 1.2365}, {"at": (2.7234, 1.2365, -4.4633), "radius": 1.2365},
                                                      {"at": (-2.8348, 1.2365, 4.4789), "radius": 1.2365}, {"at": (2.7545, 1.2365, 4.4797), "radius": 1.2365}]},
    "Devlo": {"eye": (-0.02, 3.45, -1.44), "wheels": [{"at": (-2.7867, 1.2625, -5.1743), "radius": 1.2625}, {"at": (2.7986, 1.2625, -5.1743), "radius": 1.2625},
                                                       {"at": (-2.9196, 1.2625, 5.0582), "radius": 1.2625}, {"at": (2.9094, 1.2625, 5.0582), "radius": 1.2625}]},
}
ROW = ROWS[CAR]
ROLES = [r for r in C.ROLES_ALL if r not in ("Rim", "Tyre") and os.path.exists(os.path.join(UP, r + ".obj"))]


def main():
    os.makedirs(WORK, exist_ok=True)
    parts = {r: C.obj_part(os.path.join(UP, r + ".obj"), k) for k, r in enumerate(ROLES)}
    out = {"roles": {}}
    for r, p in parts.items():
        out["roles"][r] = {"tris": int(len(p.tv)), "lo": p.co.min(0).round(3).tolist(), "hi": p.co.max(0).round(3).tolist()}
    allp = C.join_parts(list(parts.values()))
    tree = C.bvh(allp)
    role_of = allp.mi

    def stack(x, z, y0=9.0):
        hits = C.all_hits(tree, (x, y0, z), (0, -1, 0), 20.0)
        return [(round(float(h[1][1]), 3), ROLES[role_of[h[3]]], round(float(h[2][1]), 2)) for h in hits]

    prof = {}
    for x in (-2.3, -1.9, -1.3, -0.7, -0.06, 0.0, 0.7, 1.3, 1.9, 2.3):
        prof["%.2f" % x] = {"%.2f" % z: stack(x, z) for z in np.arange(-8.5, 8.01, 0.25)}
    out["vertical"] = prof

    def across(y, z):
        hits = C.all_hits(tree, (-6.0, y, z), (1, 0, 0), 12.0)
        return [(round(float(h[1][0]), 3), ROLES[role_of[h[3]]], round(float(h[2][0]), 2)) for h in hits]

    out["across"] = {"%.2f" % z: {"%.2f" % y: across(y, z) for y in np.arange(0.8, 4.31, 0.25)} for z in (-3.0, -2.0, -1.0, 0.0, 0.6, 1.2, 1.8, 2.4)}

    def along(x, y):
        hits = C.all_hits(tree, (x, y, -10.0), (0, 0, 1), 20.0)
        return [(round(float(h[1][2]), 3), ROLES[role_of[h[3]]], round(float(h[2][2]), 2)) for h in hits]

    out["along"] = {"%.2f" % x: {"%.2f" % y: along(x, y) for y in np.arange(1.0, 4.31, 0.25)} for x in (-1.3, -0.06, 1.3)}
    with open(os.path.join(WORK, CAR + "_profiles.json"), "w") as f:
        json.dump(out, f, indent=1)
    C.log("profiles written")

    if "--pictures" in ARGS:
        pictures()


def pictures():
    cam = Rr.setup()
    lk = Rr.looks()
    car = Rr.load_car(UP, CAR, lk)
    wh = Rr.wheels_object([dict(at=np.array(w["at"]), radius=w["radius"]) for w in ROW["wheels"]])
    dummy = Rr.dummy_object()
    eye = tuple(float(v) for v in opt("--eye", ",".join(map(str, ROW["eye"]))).split(","))
    views = {
        "side": dict(pos=(-30.0, 2.2, 0.0), yaw=90, pitch=0, fov=0, ortho=19.0, res=(1600, 700)),
        "top": dict(pos=(0.0, 30.0, 0.0), yaw=0, pitch=-90, fov=0, ortho=19.0, res=(900, 1400)),
        "front": dict(pos=(0.0, 2.2, -30.0), yaw=0, pitch=0, fov=0, ortho=9.0, res=(1000, 700)),
        "rear3q": dict(pos=(-8.0, 6.0, 10.5), yaw=142, pitch=-22, fov=60, ortho=None, res=(1200, 800)),
        "front3q": dict(pos=(-7.52, 4.88, -8.95), yaw=43.5, pitch=-17, fov=70, ortho=None, res=(1200, 800)),
    }
    for name, v in views.items():
        Rr.aim(cam, v["pos"], v["yaw"], v["pitch"], v["fov"], v["res"], v["ortho"])
        for with_dummy in (False, True):
            dummy.hide_render = not with_dummy
            if "Glass" in car:
                car["Glass"].hide_render = False
            Rr.shot(os.path.join(WORK, "%s_%s%s.png" % (CAR, name, "_dummy" if with_dummy else "")))
    # see-through body: the seats' stand-ins against the body (paint at 0.35 alpha)
    for r, ob in car.items():
        ob.data.materials.clear()
        ob.data.materials.append(Rr.material("xray" + r, (200, 200, 200) if r != "Interior" else (60, 90, 200), 0.6, 0.2, alpha=0.35))
    dummy.hide_render = False
    for name in ("side", "top", "front"):
        v = views[name]
        Rr.aim(cam, v["pos"], v["yaw"], v["pitch"], v["fov"], v["res"], v["ortho"])
        Rr.shot(os.path.join(WORK, "%s_%s_xray.png" % (CAR, name)))
    # today's first person (glass hidden as the game does), 16:9, field 70, pitch -5
    cam2 = Rr.setup()
    car = Rr.load_car(UP, CAR, lk)
    Rr.wheels_object([dict(at=np.array(w["at"]), radius=w["radius"]) for w in ROW["wheels"]])
    if "Glass" in car:
        car["Glass"].hide_render = True
    Rr.aim(cam2, eye, 180.0, -5.0, 70.0, (1280, 720))
    Rr.shot(os.path.join(WORK, "%s_fp_today.png" % CAR))


main()
