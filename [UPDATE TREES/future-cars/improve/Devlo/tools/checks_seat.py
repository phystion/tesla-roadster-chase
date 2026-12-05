"""The measured proof of a cabin on its own seats (per-car seats), files only (Blender BVH):

blender --background --python tools/checks_seat.py -- --new DIR --old DIR --proposal JSON --out JSON [--newparts DIR]
    [--seats-mask JSON] [--skip-old-seats]

  seats     tools\\seatcheck.py on the new set (and today's set with the same seat): the default R15 as the game seats it
  yoke      the game's yoke swept a full turn (tools\\checks.py yoke_clear) and its clearance to the seated driver's legs and
            torso (the arms hold it and are left out)
  screen    systems3 section 8 (tools\\checks.py screen_proof) and the screen's clearance to both seated bodies
  road      the road share from the eye (pitch -8 = improve\\Solara's fp_view, the game's rest pitch -5, one-sided faces),
            the passenger's, today's row eye on today's car; the car's own line ahead
  wheels    the game's tyres against the new pieces (steered, and at the arches' rise)
  outline   side / front / top outline, today's against the new set
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import checks as K
import r15
import seatcheck as SC

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


obb_sdf = r15.obb_sdf


def bodies_clear(P, bodies, skip=()):
    best, who = 9e9, ""
    for tag, b in bodies:
        for n, (c, Ax, h) in r15.boxes(b).items():
            if n in skip:
                continue
            d = obb_sdf(P, c, Ax, h).min()
            if d < best:
                best, who = d, "%s %s" % (tag, n)
    return round(float(best), 3), who


def screen_solid(sc):
    sp, Sc, SR, Ss, Bc, Bs = C.screen_part(sc["at"], sc["yaw"], sc["tilt"], sc["width"], sc.get("stalk"))
    solid = [p for p in C.box_points(Bc, SR.T, Bs / 2, 0.06)] + [p for p in C.box_points(Sc, SR.T, Ss / 2, 0.06)]
    if sc.get("stalk") is not None:
        a0 = Sc + SR @ np.array((0, -Ss[1] * 0.12, -0.06))
        for t in np.linspace(0, 1, 15):
            solid.append(a0 + (np.asarray(sc["stalk"]) - a0) * t)
    return np.array(solid)


def main():
    new, old = K.load(opt("--new")), K.load(opt("--old"))
    pr = json.load(open(opt("--proposal")))
    eye, eye_p = np.array(pr["eye"]), (np.array(pr["eyePassenger"]) if pr.get("eyePassenger") else None)
    yk = {"at": np.array(pr["yoke"]["at"]), "tilt": pr["yoke"]["tilt"]} if pr.get("yoke") else None
    sc = dict(pr["screen"], at=np.array(pr["screen"]["at"]), stalk=np.array(pr["screen"]["stalk"]) if pr["screen"].get("stalk") else None) if pr.get("screen") else None
    seat = pr["seat"]
    has_p = pr.get("passengerSeat", True)
    wheels = [(tuple(w[0]), w[1]) for w in pr["wheels"]]
    rep = {"eye": pr["eye"], "seat": seat}
    mask = json.loads(opt("--seats-mask")) if opt("--seats-mask") else pr.get("seats_mask")
    row = {"seat": seat, "yoke": pr.get("yoke"), "passenger": has_p, "seats_mask": mask}
    tmp = os.path.join(os.path.dirname(opt("--out")), "_row_tmp.json")
    json.dump(row, open(tmp, "w"))

    if pr.get("shell_roles"):
        SC.SHELL_ROLES = tuple(pr["shell_roles"])

    def seat_report(folder, skip=()):
        shell = C.bvh(SC.load(folder, [r for r in SC.SHELL_ROLES if r not in skip]))
        allp = SC.load(folder, [r for r in SC.ALL_ROLES if r not in skip])
        every = C.bvh(allp)
        every_noseat = C.bvh(SC.seat_mask(allp, mask))
        out = {"driver": SC.measure(r15.seated(seat, False, yk), shell, every, every_noseat, -1 if seat["hip"][0] < -0.01 else (1 if seat["hip"][0] > 0.01 else -1))}
        if has_p:
            out["passenger"] = SC.measure(r15.seated(seat, True, yk), shell, every, every_noseat, 1)
        return out
    C.log("seats")
    rep["seats_new"] = seat_report(opt("--new"))
    if "--skip-old-seats" not in A:
        rep["seats_today_same_seat"] = seat_report(opt("--old"), skip=tuple(pr.get("today_skip", ["Interior"])))
    bodies = [("driver", r15.seated(seat, False, yk))] + ([("passenger", r15.seated(seat, True, yk))] if has_p else [])
    C.log("yoke")
    if yk:
        rep["yoke"] = K.yoke_clear(new, yk)
        sw = C.yoke_swept(yk["at"], yk["tilt"])
        # the swept solid as points: a dense cloud inside its bounds tested by clear_of_swept's own mask
        g = np.stack(np.meshgrid(np.linspace(-sw["rmax"], sw["rmax"], 23), np.linspace(-sw["rmax"], sw["rmax"], 23),
                                 np.linspace(sw["zmin"], sw["zmax"], 7), indexing="ij"), -1).reshape(-1, 3)
        Pw = g @ sw["R"].T + sw["o"]
        _, _, msk = C.clear_of_swept(sw, Pw, mask=True)
        Pin = Pw[msk]
        rep["yoke_to_driver_body"] = bodies_clear(Pin, bodies[:1], skip=("LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm",
                                                                         "LeftUpperArm", "RightUpperArm"))
        rep["yoke_points_in_solid"] = int(len(Pin))
    C.log("screen")
    if sc:
        rep["screen"] = K.screen_proof(new, eye, yk, sc, eye_p)
        rep["screen"].pop("capsules_least_gap", None)
        rep["screen"].pop("capsules_nearest", None)
        rep["screen"]["clear_of_seated_bodies"] = bodies_clear(screen_solid(sc), bodies)
        # mounted: the stalk's end enclosed by the car (rays out of it in six directions all meet it within 1.5), the display and
        # bezel standing off the car (their least distance to it, the stalk left out)
        car = C.bvh(C.join_parts([new[r] for r in K.ROLES if r in new and r != "Glass"]))
        if sc.get("stalk") is not None:
            hits = 0
            for dv in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                hits += car.ray_cast(C.Vector(sc["stalk"]), C.Vector(dv), 1.5)[0] is not None
            rep["screen"]["stalk_end_rays_meeting_the_car"] = "%d of 6" % hits
        sp, Sc, SR, Ss, Bc, Bs = C.screen_part(sc["at"], sc["yaw"], sc["tilt"], sc["width"], sc.get("stalk"))
        pts = np.vstack([C.box_points(Bc, SR.T, Bs / 2, 0.04), C.box_points(Sc, SR.T, Ss / 2, 0.04)])
        rep["screen"]["bezel_least_gap_to_car"] = round(float(min(car.find_nearest(C.Vector(p))[3] for p in pts)), 3)
    # the eye: in the cabin box (Visuals CABIN_BOX: |x| <= 2.7, 0.9 .. 4.2, z -3.7 .. 4.2), its nearest surface (every role,
    # glass too) and the roof straight over it
    allt = C.bvh(C.join_parts([new[r] for r in K.ROLES if r in new]))
    for tag, e in (("eye", eye), ("eyePassenger", eye_p)):
        if e is None:
            continue
        near = allt.find_nearest(C.Vector(e))
        up = allt.ray_cast(C.Vector(e), C.Vector((0, 1, 0)), 3.0)
        rep[tag + "_room"] = {"in_cabin_box": bool(abs(e[0]) <= 2.7 and 0.9 <= e[1] <= 4.2 and -3.7 <= e[2] <= 4.2),
                              "nearest_surface": round(float(near[3]), 3), "straight_up": round(float(up[3]), 3) if up[0] is not None else None}
    C.log("road")
    rep["road_new_pitch8"] = K.road_share(new, eye)
    rep["road_new_pitch5"] = K.road_share(new, eye, pitch=-5.0)
    rep["road_new_pitch8_one_sided"] = K.road_share(new, eye, one_sided=True)
    rep["road_old_row_eye_pitch8"] = K.road_share(old, np.array(pr["old_eye"]))
    rep["road_old_row_eye_pitch5"] = K.road_share(old, np.array(pr["old_eye"]), pitch=-5.0)
    if eye_p is not None:
        rep["road_new_passenger_pitch8"] = K.road_share(new, eye_p)
    rep["own_line_new"] = K.own_line(new, eye)
    rep["own_line_old_row_eye"] = K.own_line(old, np.array(pr["old_eye"]))
    C.log("wheels")
    if opt("--newparts"):
        npset = K.load(opt("--newparts"))
        rep["wheels_new_pieces"] = K.wheel_clearance(npset, wheels, K.ROLES)
        rep["wheels_new_pieces_at_arch_rise"] = K.wheel_clearance(npset, wheels, K.ROLES, rise=float(pr.get("arch_rise", 0.0)))
    rep["wheels_new_all"] = K.wheel_clearance(new, wheels, ("Paint", "Trim", "Accent", "Interior"))
    rep["wheels_old_all"] = K.wheel_clearance(old, wheels, ("Paint", "Trim", "Accent", "Interior"))
    C.log("outline")
    rep["outline"] = {k: K.outline_diff(K.outline(old, k), K.outline(new, k)) for k in ("side", "front", "top")}
    with open(opt("--out"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    os.remove(tmp)
    C.log("checks written", opt("--out"))


if __name__ == "__main__":
    main()
