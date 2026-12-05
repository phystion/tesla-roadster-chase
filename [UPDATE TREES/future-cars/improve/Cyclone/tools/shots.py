"""The Cyclone cabin job's pictures.

blender --background --factory-startup --python shots.py -- --job before|diag|after|outside|cabin|all [--out DIR]
"""
import json
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
import render as R  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return args[args.index(name) + 1] if name in args else default


JOB = opt("--job", "before")
OUT = os.path.abspath(opt("--out", os.path.join(cyc.RENDERS, "work")))
os.makedirs(OUT, exist_ok=True)
AFTER = os.path.abspath(opt("--after", cyc.EXPORT))
ROW = os.path.join(AFTER, "row.json")
ROOF_ALPHA = 0.8                      # variant B's GlassRoof at Transparency 0.2
EXPORT_B = os.path.join(cyc.CAR, "export_B")


def row():
    with open(ROW) as f:
        return json.load(f)


def fp(cam, car, eye, yaw=0.0, path=None, glass_hidden=True, pitch=cyc.FP_PITCH):
    for g in ("Glass", "GlassRoof"):          # the game hides every glass part of the car in first person
        if g in car:
            car[g].hide_render = glass_hidden
    R.aim(cam, eye, yaw, pitch, cyc.FP_FOV_V)
    R.shoot(path)


def silhouette(car, extra=()):
    """Every car part flat black, the world white, no ground: the outline alone (the outside proof)."""
    import bpy
    black = R.material("sil_black", (0, 0, 0), 1.0, 0.0, cull=False)
    b = black.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0, 0, 0, 1)
    b.inputs["Specular IOR Level"].default_value = 0.0
    for ob in list(car.values()) + list(extra):
        ob.data.materials.clear()
        ob.data.materials.append(black)
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH" and (ob.name.startswith("ground") or ob.name.startswith("mark") or ob.name.startswith("edge")):
            ob.hide_render = True
    w = bpy.context.scene.world.node_tree
    for n in w.nodes:
        if n.type == "BACKGROUND":
            n.inputs["Color"].default_value = (1, 1, 1, 1)
            n.inputs["Strength"].default_value = 1.0
    for ob in bpy.context.scene.objects:
        if ob.type == "LIGHT":
            ob.hide_render = True


def eye_arg():
    e = opt("--eye")
    if e:
        return tuple(float(v) for v in e.split(","))
    if os.path.exists(ROW):
        return tuple(row()["eye"])
    return (-1.30, 3.20, 0.95)


def game_pieces():
    """The game's own yoke and centre screen at the row's numbers (stand-ins, renders only)."""
    obs = []
    rw = row() if os.path.exists(ROW) else {}
    y = rw.get("yoke", {"at": cyc.ROADSTER_YOKE.tolist(), "tilt": 20})
    obs += R.yoke_objects(y["at"], y.get("tilt", 20))
    s = rw.get("screen")
    if s:
        obs += R.screen_objects(s["at"], s.get("yaw", 22), s.get("tilt", 12), s.get("width", 1.3), s.get("stalk"))
    return obs


if JOB in ("after", "fp", "eyes"):
    cam = R.setup()
    car = R.load_car(AFTER, glass_alpha=0.7, roof_alpha=ROOF_ALPHA)
    wh = R.wheel_objects()
    gp = game_pieces()
    tag = opt("--tag", "")
    if JOB in ("after", "fp"):
        e = eye_arg()
        fp(cam, car, e, 0.0, os.path.join(OUT, "fp_after%s.png" % tag))
        fp(cam, car, e, 35.0, os.path.join(OUT, "fp_after_right%s.png" % tag))
    if JOB == "eyes":
        for e in [tuple(float(v) for v in s.split(",")) for s in opt("--list").split(";")]:
            fp(cam, car, e, 0.0, os.path.join(OUT, "eye_%.2f_%.2f_%.2f.png" % (e[1], e[2], e[0])))
    for yaw in [float(v) for v in opt("--yaws", "").split(",") if v]:
        fp(cam, car, eye_arg(), yaw, os.path.join(OUT, "look_%d%s.png" % (int(yaw), tag)))
    for vw in [v for v in opt("--views", "").split(";") if v]:          # "yaw:pitch" (free look, the game's camera rules)
        yaw, pitch = (float(q) for q in vw.split(":"))
        fp(cam, car, eye_arg(), yaw, os.path.join(OUT, "view_%d_%d%s.png" % (int(yaw), int(pitch), tag)), pitch=pitch)
    for yaw in [float(v) for v in opt("--pyaws", "").split(",") if v]:
        e = eye_arg()
        fp(cam, car, (-e[0], e[1], e[2]), yaw, os.path.join(OUT, "plook_%d%s.png" % (int(yaw), tag)))

if JOB in ("cabin", "after"):
    # the roof, the glass's upper part and the headliner cut away (faces above y 3.05 on the body, 3.35 on the cabin)
    cam = R.setup()
    car = R.load_car(AFTER, glass_alpha=0.7, cut_above=float(opt("--cut", "2.9")), cut_cabin=3.35, roof_alpha=ROOF_ALPHA)
    wh = R.wheel_objects()
    gp = game_pieces()
    dum = R.dummy_objects(("passenger",)) if "--dummy" in args else []
    R.look_at(cam, (1.4, 12.8, 6.4), (-0.2, 1.4, -0.9), 40.0)
    R.shoot(os.path.join(OUT, "cabin%s.png" % opt("--tag", "")))
    R.look_at(cam, (-5.2, 8.6, -7.8), (0.0, 1.6, -0.1), 40.0)
    R.shoot(os.path.join(OUT, "cabin_front%s.png" % opt("--tag", "")))
    R.aim(cam, (0.0, 15.0, -0.6), 0.0, -89.9, 34.0)
    R.shoot(os.path.join(OUT, "cabin_top%s.png" % opt("--tag", "")))

if JOB in ("outside", "after"):
    # four outside cameras, the same for both sets: the before = the uploaded meshes with today's opaque glass; the after =
    # the export with the glass at Transparency 0.3 (alpha 0.7); "--opaque" renders the after with the glass opaque too
    # (the proof that nothing changed outside the glass)
    cams = {"front3q": ((-9.0, 5.2, -11.5), (0.0, 1.9, -0.6), 45.0), "side": ((-17.0, 3.0, -0.3), (0.0, 1.9, -0.3), 45.0),
            "rear3q": ((9.5, 5.6, 12.0), (0.0, 1.9, 0.6), 45.0), "top": ((0.0, 22.0, -0.4), (0.0, 0.0, -0.5), 45.0)}
    sets = [("before", cyc.UPLOAD, 1.0), ("after", AFTER, 0.7), ("after_opaque", AFTER, 1.0)]
    for label, folder, alpha in sets:
        cam = R.setup()
        car = R.load_car(folder, glass_alpha=alpha)
        wh = R.wheel_objects()
        for name, (pos, tgt, fov) in cams.items():
            if name == "top":
                R.aim(cam, pos, 0.0, -89.9, fov)
            else:
                R.look_at(cam, pos, tgt, fov)
            R.shoot(os.path.join(OUT, "out_%s_%s.png" % (label, name)))

if JOB in ("ab", "sil"):
    # variant A over variant B from the same four outside cameras (B's glass roof at Transparency 0.2); "sil": today's car
    # and B as black outlines on white (the proof that the silhouette did not move)
    cams = {"front3q": ((-9.0, 5.2, -11.5), (0.0, 1.9, -0.6), 45.0), "side": ((-17.0, 3.0, -0.3), (0.0, 1.9, -0.3), 45.0),
            "rear3q": ((9.5, 5.6, 12.0), (0.0, 1.9, 0.6), 45.0), "top": ((0.0, 22.0, -0.4), (0.0, 0.0, -0.5), 45.0)}
    if JOB == "ab":
        sets = [("A", cyc.EXPORT, 0.7, None, False), ("B", EXPORT_B, 0.7, ROOF_ALPHA, False),
                ("B_opaque", EXPORT_B, 1.0, 1.0, False)]
    else:
        sets = [("sil_today", cyc.UPLOAD, 1.0, None, True), ("sil_B", EXPORT_B, 1.0, 1.0, True)]
    for label, folder, alpha, ralpha, sil in sets:
        cam = R.setup()
        car = R.load_car(folder, glass_alpha=alpha, roof_alpha=ralpha)
        wh = R.wheel_objects()
        if sil:
            silhouette(car, wh)
        for name, (pos, tgt, fov) in cams.items():
            if name == "top":
                R.aim(cam, pos, 0.0, -89.9, fov)
            else:
                R.look_at(cam, pos, tgt, fov)
            R.shoot(os.path.join(OUT, "out_%s_%s.png" % (label, name)))

if JOB in ("before", "diag", "all"):
    cam = R.setup()
    car = R.load_car(cyc.UPLOAD, glass_alpha=1.0)        # today's template: the glass opaque (Transparency 0)
    wh = R.wheel_objects()
    if JOB in ("before", "all"):
        fp(cam, car, cyc.ROW_EYE_NOW, 0.0, os.path.join(OUT, "fp_before.png"))
    if JOB in ("diag", "all"):
        # the 11-21 cabin eye the user saw (glass opaque then, and hidden: both)
        fp(cam, car, cyc.ROW_EYE_FIRST, 0.0, os.path.join(OUT, "diag_first_eye_glass_opaque.png"), glass_hidden=False)
        fp(cam, car, cyc.ROW_EYE_FIRST, 0.0, os.path.join(OUT, "diag_first_eye_glass_hidden.png"), glass_hidden=True)
        # the Roadster's eye at the game's seat, in today's body
        fp(cam, car, (-1.30, 3.45, 1.05), 0.0, os.path.join(OUT, "diag_seat_eye_roadster.png"), glass_hidden=True)
        fp(cam, car, (-1.30, 3.45, 1.05), 35.0, os.path.join(OUT, "diag_seat_eye_roadster_right.png"), glass_hidden=True)
        # the seated dummies in today's body from outside (side, front three-quarter, high)
        dum = R.dummy_objects()
        car["Glass"].hide_render = False
        R.aim(cam, (-14.0, 3.2, 0.6), 90.0, -4.0, 40.0)
        R.shoot(os.path.join(OUT, "diag_dummy_side.png"))
        R.look_at(cam, (-7.0, 7.5, -6.5), (-0.6, 3.3, 0.8), 40.0)
        R.shoot(os.path.join(OUT, "diag_dummy_front3q.png"))
        R.look_at(cam, (0.0, 5.0, -9.5), (0.0, 3.3, 0.8), 40.0)
        R.shoot(os.path.join(OUT, "diag_dummy_front.png"))
        # inside today's body, glass hidden, from over the passenger's seat looking at the driver's side
        for d in dum:
            d.hide_render = True
        R.look_at(cam, (1.0, 3.2, 1.6), (-2.6, 2.6, -0.5), 75.0)
        R.shoot(os.path.join(OUT, "diag_inside_left.png"))
        R.look_at(cam, (-0.2, 3.2, 1.8), (0.0, 1.0, -4.0), 75.0)
        R.shoot(os.path.join(OUT, "diag_inside_down.png"))
