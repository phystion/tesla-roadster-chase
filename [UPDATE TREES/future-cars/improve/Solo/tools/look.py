"""Quick looks at a set of OBJs from named or given cameras (files only; for working and for the deliverable stills).

blender --background --python tools/look.py -- --set DIR --out DIR --tag NAME --cams name:x,y,z:yaw:pitch:fov[:WxH] ...
        [--hide Glass,Interior] [--fp name,name] [--dummy] [--yoke x,y,z,tilt] [--screen x,y,z,yaw,tilt,width[,sx,sy,sz]]
        [--wheels Solo|Devlo] [--xray] [--interior r,g,b] [--paint r,g,b] [--accent r,g,b] [--glass-alpha a]
Cameras named in --fp hide the glass (the game hides it in first person); the others show it.
"""
import math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import render as Rr

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


def multi(n):
    return [A[i + 1] for i, a in enumerate(A) if a == n]


def rgb(s, d):
    return tuple(int(v) for v in s.split(",")) if s else d


WHEELS = {
    "Solo": [((-2.8335, 1.2365, -4.455), 1.2365), ((2.7234, 1.2365, -4.4633), 1.2365), ((-2.8348, 1.2365, 4.4789), 1.2365), ((2.7545, 1.2365, 4.4797), 1.2365)],
    "Devlo": [((-2.7867, 1.2625, -5.1743), 1.2625), ((2.7986, 1.2625, -5.1743), 1.2625), ((-2.9196, 1.2625, 5.0582), 1.2625), ((2.9094, 1.2625, 5.0582), 1.2625)],
}
SCREEN_PNG = os.path.join(HERE, "screen_static.png")


def main():
    folder, out, tag = opt("--set"), opt("--out"), opt("--tag", "look")
    os.makedirs(out, exist_ok=True)
    cam = Rr.setup()
    lk = Rr.looks(paint=rgb(opt("--paint"), (205, 205, 205)), accent=rgb(opt("--accent"), (60, 220, 255)),
                  interior=rgb(opt("--interior"), (225, 220, 206)))
    if opt("--glass-alpha"):
        lk["Glass"]["alpha"] = float(opt("--glass-alpha"))
    car = Rr.load_car(folder, tag, lk)
    hide = [h for h in (opt("--hide", "") or "").split(",") if h]
    for h in hide:
        if h in car:
            car[h].hide_render = True
    if opt("--wheels"):
        Rr.wheels_object([dict(at=np.array(a), radius=r) for a, r in WHEELS[opt("--wheels")]])
    if "--dummy" in A:
        Rr.dummy_object()
    if opt("--yoke"):
        y = [float(v) for v in opt("--yoke").split(",")]
        Rr.yoke_object(y[:3], y[3] if len(y) > 3 else 20.0)
    if opt("--screen"):
        q = [float(v) for v in opt("--screen").split(",")]
        Rr.screen_object(q[:3], q[3], q[4], q[5], q[6:9] if len(q) >= 9 else None,
                         image=SCREEN_PNG if os.path.exists(SCREEN_PNG) else None)
    if "--roles" in A:
        # each role its own loud colour (to tell what a surface is)
        loud = {"Paint": (230, 60, 60), "Trim": (40, 40, 40), "Accent": (0, 200, 220), "HeadLamp": (255, 220, 0), "TailLamp": (255, 0, 160),
                "Glass": (60, 90, 255), "Interior": (80, 200, 80)}
        for r, ob in car.items():
            ob.data.materials.clear()
            ob.data.materials.append(Rr.material("loud" + r, loud[r], 0.7, 0.2))
    if "--xray" in A:
        for r, ob in car.items():
            ob.data.materials.clear()
            ob.data.materials.append(Rr.material("xray" + r, (200, 200, 200) if r != "Interior" else (60, 90, 200), 0.6, 0.2, alpha=0.35))
    fp = set((opt("--fp", "") or "").split(","))
    for spec in multi("--cams"):
        q = spec.split(":")
        name, pos, yaw, pitch, fov = q[0], tuple(float(v) for v in q[1].split(",")), float(q[2]), float(q[3]), float(q[4])
        res = tuple(int(v) for v in q[5].split("x")) if len(q) > 5 else (1280, 720)
        if "Glass" in car and "Glass" not in hide:
            car["Glass"].hide_render = name in fp
        Rr.aim(cam, pos, yaw, pitch, fov, res)
        Rr.shot(os.path.join(out, "%s_%s.png" % (tag, name)))


main()
