"""The per-car-seat pictures (files only, Blender EEVEE, every face one-sided as Roblox draws a MeshPart):

blender --background --python tools/deliver_seat.py -- --car Devlo|Solo --old DIR --new DIR --proposal JSON --out DIR
    [--only fp,cabin,outside,seats] [--cabin-cam x,y,z,yaw,pitch,fov] [--tag NAME]
  fp_before.png / fp_after.png / fp_after_right.png (35 degrees right) / fp_after_passenger.png: 16:9, vertical field 70, pitch -5,
      glass hidden (the game hides Material Glass in first person); before = today's car from today's row eye with today's
      screen, after = the new set from the row's eye with the game's yoke and centre screen at the row's numbers
  cabin_dummies.png: from above and behind, glass hidden: the default R15 seated as the game seats it (tools\\r15.py), the yoke,
      the screen
  side_dummies.png / front_dummies.png: the seated bodies through the glass (drawn at 0.35) from outside
  outside_<cam>_old.png / _new.png: today's car against the new set, no bodies, four cameras
Colours: the template's (Trim and Interior WHITE x their vertex colours), the bodies in Roblox's default avatar colours.
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import render as Rr
import r15

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


CARS = {
    "Solo": {"paint": (205, 205, 205), "accent": (60, 220, 255), "glass_alpha": 0.5, "old_interior": (27, 41, 53), "trim": (17, 17, 17),
             "new_interior": (27, 41, 53),
             "wheels": [((-2.8335, 1.2365, -4.455), 1.2365), ((2.7234, 1.2365, -4.4633), 1.2365), ((-2.8348, 1.2365, 4.4789), 1.2365),
                        ((2.7545, 1.2365, 4.4797), 1.2365)],
             "outside": {"front3q": ((-7.52, 4.88, -8.95), 43.5, -17.0, 70.0), "rear3q": ((-8.0, 6.0, 10.5), 142.0, -22.0, 60.0),
                         "side": ((-13.06, 5.18, 0.92), 93.9, -15.5, 67.0), "top": ((0.0, 16.0, -0.8), 180.0, -89.9, 50.0)}},
    "Devlo": {"paint": (205, 205, 205), "accent": (60, 220, 255), "glass_alpha": 0.5, "old_interior": (27, 27, 27), "trim": (27, 27, 27),
              "new_interior": (27, 27, 27),
              "wheels": [((-2.7867, 1.2625, -5.1743), 1.2625), ((2.7986, 1.2625, -5.1743), 1.2625), ((-2.9196, 1.2625, 5.0582), 1.2625),
                         ((2.9094, 1.2625, 5.0582), 1.2625)],
              "outside": {"front3q": ((-7.52, 4.88, -8.95), 43.5, -17.0, 70.0), "rear3q": ((-8.0, 6.0, 10.5), 142.0, -22.0, 60.0),
                          "side": ((-13.06, 5.18, 0.92), 93.9, -15.5, 67.0), "top": ((0.0, 16.0, -0.8), 180.0, -89.9, 50.0)}},
}
SCREEN_PNG = os.path.join(HERE, "screen_static.png")
# Roblox's default avatar colours (BodyColors of a default HumanoidDescription)
SKIN = (245, 205, 48)
SHIRT = (13, 105, 172)
PANTS = (164, 189, 71)
PART_COL = {"Head": 0, "UpperTorso": 1, "LowerTorso": 1, "LeftUpperArm": 0, "RightUpperArm": 0, "LeftLowerArm": 0, "RightLowerArm": 0,
            "LeftHand": 0, "RightHand": 0, "LeftUpperLeg": 2, "RightUpperLeg": 2, "LeftLowerLeg": 2, "RightLowerLeg": 2, "LeftFoot": 2,
            "RightFoot": 2}


def scene(folder, car, interior_rgb, glass_alpha=None):
    cam = Rr.setup()
    cfg = CARS[car]
    lk = Rr.looks(paint=cfg["paint"], accent=cfg["accent"], interior=interior_rgb, trim=cfg["trim"])
    lk["Glass"]["alpha"] = glass_alpha if glass_alpha is not None else cfg["glass_alpha"]
    obs = Rr.load_car(folder, car, lk)
    Rr.wheels_object([dict(at=np.array(a), radius=r) for a, r in cfg["wheels"]])
    return cam, obs


def bodies_object(pr, name="bodies"):
    seat = pr["seat"]
    yk = pr.get("yoke")
    yk = {"at": np.array(yk["at"], float), "tilt": float(yk["tilt"])} if yk else None
    bodies = [r15.seated(seat, False, yk)]
    if pr.get("passengerSeat", True):
        bodies.append(r15.seated(seat, True, yk))
    parts = []
    for b in bodies:
        for n, (c, Ax, h) in r15.boxes(b).items():
            P, T = r15.box_mesh(c, Ax, h)
            parts.append(C.Part(P, T, PART_COL[n]))
    mats = [Rr.material("skin", SKIN, 0.6, 0.3), Rr.material("shirt", SHIRT, 0.7, 0.2), Rr.material("pants", PANTS, 0.7, 0.2)]
    return Rr.part_object(C.join_parts(parts), name, mats)


def cut_roof(obs, y_cut, box=(-2.6, 2.6, -5.0, 1.0)):
    """a cut-away: every face whose centre stands over y_cut inside the box (x0, x1, z0, z1, game frame) is left out of the
    picture (the roof over the cabin), so the cabin can be seen from above"""
    import bmesh
    for r, ob in obs.items():
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        gone = []
        for f in bm.faces:
            c = f.calc_center_median()
            gx, gy, gz = c.x, c.z, -c.y
            if gy > y_cut and box[0] <= gx <= box[1] and box[2] <= gz <= box[3]:
                gone.append(f)
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(ob.data)
        bm.free()


def fittings(pr):
    y = pr.get("yoke")
    if y:
        Rr.yoke_object(y["at"], y["tilt"])
    s = pr.get("screen")
    if s:
        Rr.screen_object(s["at"], s["yaw"], s["tilt"], s["width"], s.get("stalk"), image=SCREEN_PNG)


def main():
    car, out = opt("--car"), opt("--out")
    tag = opt("--tag", "")
    os.makedirs(out, exist_ok=True)
    pr = json.load(open(opt("--proposal")))
    cfg = CARS[car]
    res = (1280, 720)
    which = (opt("--only") or "fp,cabin,seats,outside").split(",")
    if "fp" in which:
        cam, obs = scene(opt("--old"), car, cfg["old_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        os_ = pr.get("old_screen")
        if os_:
            Rr.screen_object(os_["at"], os_["yaw"], os_["tilt"], os_["width"], os_.get("stalk"), image=SCREEN_PNG, name="old_screen")
        if pr.get("old_yoke"):
            Rr.yoke_object(pr["old_yoke"]["at"], pr["old_yoke"]["tilt"], name="old_yoke")
        Rr.aim(cam, pr["old_eye"], 180.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_before%s.png" % tag))
        cam, obs = scene(opt("--new"), car, cfg["new_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        fittings(pr)
        Rr.aim(cam, pr["eye"], 180.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_after%s.png" % tag))
        Rr.aim(cam, pr["eye"], 180.0 - 35.0, -5.0, 70.0, res)
        Rr.shot(os.path.join(out, "fp_after_right%s.png" % tag))
        if pr.get("eyePassenger"):
            Rr.aim(cam, pr["eyePassenger"], 180.0, -5.0, 70.0, res)
            Rr.shot(os.path.join(out, "fp_after_passenger%s.png" % tag))
    if "cabin" in which:
        cam, obs = scene(opt("--new"), car, cfg["new_interior"])
        if "Glass" in obs:
            obs["Glass"].hide_render = True
        if opt("--cut-roof"):
            cut_roof(obs, float(opt("--cut-roof")))
        fittings(pr)
        bodies_object(pr)
        cc = [float(v) for v in (opt("--cabin-cam") or "-3.0,8.6,4.4,155,-58,46").split(",")]
        Rr.aim(cam, cc[:3], cc[3], cc[4], cc[5], (1280, 800))
        Rr.shot(os.path.join(out, "cabin_dummies%s.png" % tag))
        tz = float(opt("--top-z", "-1.6"))
        Rr.aim(cam, (0.0, 13.0, tz), 180.0, -89.9, 34.0, (1280, 800))
        cam.rotation_euler = (0.0, 0.0, 0.0)      # straight down, the nose up, the car's left on the left
        Rr.shot(os.path.join(out, "cabin_dummies_top%s.png" % tag))
    if "seats" in which:
        cam, obs = scene(opt("--new"), car, cfg["new_interior"], glass_alpha=0.35)
        fittings(pr)
        bodies_object(pr)
        sz = float(opt("--side-z", "-1.8"))
        for name, (pos, yaw, pitch, fov) in (("side", ((-10.5, 6.8, sz), 90.0, -27.0, 30.0)), ("front", ((0.0, 4.6, -11.5), 0.0, -9.0, 30.0)),
                                             ("rear3q", ((-6.5, 6.6, 6.5), 145.0, -33.0, 42.0))):
            Rr.aim(cam, pos, yaw, pitch, fov, (1280, 800))
            Rr.shot(os.path.join(out, "%s_dummies%s.png" % (name, tag)))
    if "outside" in which:
        for t, folder, inter in (("old", opt("--old"), cfg["old_interior"]), ("new", opt("--new"), cfg["new_interior"])):
            cam, obs = scene(folder, car, inter)
            for name, (pos, yaw, pitch, fov) in cfg["outside"].items():
                Rr.aim(cam, pos, yaw, pitch, fov, (960, 640))
                Rr.shot(os.path.join(out, "outside_%s_%s%s.png" % (name, t, tag)))


main()
