"""The phase-1 pictures of a car's first-person cabin proposal (files only):

blender --background --python tools/deliver.py -- --car Solo --old DIR --new DIR --proposal JSON --out DIR [--cabin-cam ...]
  renders\\fp_before.png        today's first person: the uploaded OBJs, the row's eye, glass hidden (the game hides it), 16:9,
                                vertical field 70, pitch -5
  renders\\fp_after.png         the proposal from its eye, the game's yoke and centre screen at the proposed numbers
  renders\\fp_after_right.png   the same eye turned 35 degrees right (the screen, the passenger side)
  renders\\cabin.png            into the cabin from above / behind (glass hidden)
  renders\\outside_*.png        four outside cameras, old and new (composed by tools/sheet.py)
  renders\\seats_*.png          the seated dummies (the project's: head top 3.83) at the game's seats, old and new
Colours: the template's (the Solo / Devlo templates draw Trim and the old Interior WHITE x their vertex colours: Trim 17,
the old Interior (27, 41, 53)); the new Interior in the default cabin colour (Ivory 225, 220, 206: KitRole "Interior").
Every face one-sided, as Roblox draws a MeshPart.
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import render as Rr

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


CARS = {
    "Solo": {"paint": (205, 205, 205), "accent": (60, 220, 255), "glass_alpha": 0.5, "old_interior": (27, 41, 53), "trim": (17, 17, 17), "new_interior": (225, 220, 206),
             "wheels": [((-2.8335, 1.2365, -4.455), 1.2365), ((2.7234, 1.2365, -4.4633), 1.2365), ((-2.8348, 1.2365, 4.4789), 1.2365),
                        ((2.7545, 1.2365, 4.4797), 1.2365)]},
    "Devlo": {"paint": (205, 205, 205), "accent": (60, 220, 255), "glass_alpha": 0.5, "old_interior": (27, 27, 27), "trim": (27, 27, 27), "new_interior": (27, 27, 27),
              "wheels": [((-2.7867, 1.2625, -5.1743), 1.2625), ((2.7986, 1.2625, -5.1743), 1.2625), ((-2.9196, 1.2625, 5.0582), 1.2625),
                         ((2.9094, 1.2625, 5.0582), 1.2625)]},
}
OUTSIDE = {
    "front3q": ((-7.52, 4.88, -8.95), 43.5, -17.0, 70.0),
    "rear3q": ((-8.0, 6.0, 10.5), 142.0, -22.0, 60.0),
    "side": ((-13.06, 5.18, 0.92), 93.9, -15.5, 67.0),
    "front": ((0.0, 4.6, -13.0), 0.0, -12.0, 50.0),
}
SCREEN_PNG = os.path.join(HERE, "screen_static.png")


def scene(folder, car, interior_rgb, glass_alpha=None):
    cam = Rr.setup()
    cfg = CARS[car]
    lk = Rr.looks(paint=cfg["paint"], accent=cfg["accent"], interior=interior_rgb, trim=cfg["trim"])
    lk["Glass"]["alpha"] = glass_alpha if glass_alpha is not None else cfg["glass_alpha"]
    obs = Rr.load_car(folder, car, lk)
    Rr.wheels_object([dict(at=np.array(a), radius=r) for a, r in cfg["wheels"]])
    return cam, obs


def main():
    car, out = opt("--car"), opt("--out")
    os.makedirs(out, exist_ok=True)
    pr = json.load(open(opt("--proposal")))
    cfg = CARS[car]
    res = (1280, 720)
    which = (opt("--only") or "fp,outside,seats,cabin").split(",")
    # ---- first person, before: the row's eye in today's car
    if "fp" in which:
        cam, obs = scene(opt("--old"), car, cfg["old_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        os_ = pr.get("old_screen")
        if os_:
            Rr.screen_object(os_["at"], os_["yaw"], os_["tilt"], os_["width"], os_.get("stalk"), image=SCREEN_PNG, name="old_screen")
        Rr.aim(cam, pr["old_eye"], 180.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_before.png"))
        if pr.get("game_seat_eye"):
            # the view from the game's seated driver's head (where the game puts the avatar): the proof it cannot be the eye
            Rr.aim(cam, pr["game_seat_eye"], 180.0, -5.0, 70.0, res)
            Rr.shot(os.path.join(out, "fp_at_game_seat.png"))
        # ---- after: the proposal, the game's yoke and screen at the proposed numbers
        cam, obs = scene(opt("--new"), car, cfg["new_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        y = pr.get("yoke")
        if y:
            Rr.yoke_object(y["at"], y["tilt"])
        s = pr.get("screen")
        if s:
            Rr.screen_object(s["at"], s["yaw"], s["tilt"], s["width"], s.get("stalk"), image=SCREEN_PNG)
        Rr.aim(cam, pr["eye"], 180.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_after.png"))
        Rr.aim(cam, pr["eye"], 180.0 - 35.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_after_right.png"))
        Rr.aim(cam, pr["eyePassenger"], 180.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_after_passenger.png"))
    if "cabin" in which:
        cam, obs = scene(opt("--new"), car, cfg["new_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        y = pr.get("yoke")
        if y:
            Rr.yoke_object(y["at"], y["tilt"])
        s = pr.get("screen")
        if s:
            Rr.screen_object(s["at"], s["yaw"], s["tilt"], s["width"], s.get("stalk"), image=SCREEN_PNG)
        cc = [float(v) for v in (opt("--cabin-cam") or "-3.2,8.2,6.2,152,-50,48").split(",")]
        Rr.aim(cam, cc[:3], cc[3], cc[4], cc[5], (1280, 800))
        Rr.shot(os.path.join(out, "cabin.png"))
    # ---- outside, old and new, four cameras
    if "outside" in which:
        for tag, folder, inter in (("old", opt("--old"), cfg["old_interior"]), ("new", opt("--new"), cfg["new_interior"])):
            cam, obs = scene(folder, car, inter)
            for name, (pos, yaw, pitch, fov) in OUTSIDE.items():
                Rr.aim(cam, pos, yaw, pitch, fov, (960, 640))
                Rr.shot(os.path.join(out, "outside_%s_%s.png" % (name, tag)))
    # ---- the seated dummies at the game's seats, old and new (glass see-through)
    if "seats" in which:
        for tag, folder, inter in (("old", opt("--old"), cfg["old_interior"]), ("new", opt("--new"), cfg["new_interior"])):
            cam, obs = scene(folder, car, inter, glass_alpha=0.35)
            Rr.dummy_object()
            for name, (pos, yaw, pitch, fov) in (("rear", ((-4.6, 6.4, 7.4), 148.0, -32.0, 45.0)), ("front", ((0.0, 4.8, -10.5), 0.0, -10.0, 34.0))):
                Rr.aim(cam, pos, yaw, pitch, fov, (960, 640))
                Rr.shot(os.path.join(out, "seats_%s_%s.png" % (name, tag)))


main()
