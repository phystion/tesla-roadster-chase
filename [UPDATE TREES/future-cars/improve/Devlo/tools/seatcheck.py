"""The seated avatars (tools\\r15.py: the default R15 the way the game seats and scales it on a body's own seat) against a car's
meshes, files only (Blender BVH). seats1\\tools\\measure_cabin.lua's measures, plus the least distance of every body part:

blender --background --python tools/seatcheck.py -- --set DIR --row JSON --out JSON [--skip Interior] [--seats-mask JSON]

  --row      {"seat": {hip, headTop, elbow?, passenger?, recline?}, "yoke": {at, tilt}?, "passenger": true|false}
  head       the head's box (an upper bound) and the ellipsoid inside it (a round head): the most THROUGH the outside (rays down
             from y 8, the highest of five 0.04 apart) and INTO the underside over it (rays up from the head centre's height)
  shoulders  UpperTorso + the outer upper arm + forearm over the LowerTorso's centre + 1.0: the least gap to the side's inside (rays
             out from the hip's x; negative = into it) and the most past the side's OUTSIDE (rays in from x +-6)
  butt       LowerTorso + thighs within 0.6 of the hips in z, under the LowerTorso's centre: the most INTO what is under them
  feet       the soles (each foot's lowest points): the most under the first surface found going down from 0.6 over them (negative = over it)
  parts      every body part's least distance to the shell (Paint, Trim, Accent, Glass) and to everything (+ Interior), the
             seat triangles it sits on left out for the pelvis / thighs (where the butt measure says how deep it sinks)
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
import r15
from mathutils import Vector

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


SHELL_ROLES = ("Paint", "Trim", "Accent", "Glass")
ALL_ROLES = ("Paint", "Trim", "Accent", "Glass", "Interior", "HeadLamp", "TailLamp")
GROUPS = {"head": ("Head",), "torso": ("UpperTorso", "LowerTorso"), "upper arms": ("LeftUpperArm", "RightUpperArm"),
          "forearms": ("LeftLowerArm", "RightLowerArm"), "hands": ("LeftHand", "RightHand"), "thighs": ("LeftUpperLeg", "RightUpperLeg"),
          "shins": ("LeftLowerLeg", "RightLowerLeg"), "feet": ("LeftFoot", "RightFoot")}


def load(folder, roles):
    ps = []
    for r in roles:
        p = os.path.join(folder, r + ".obj")
        if os.path.exists(p):
            ps.append(C.obj_part(p))
    return C.join_parts(ps)


def first(tree, o, d, dist=20.0):
    h = tree.ray_cast(Vector(o), Vector(d), dist)
    return None if h[0] is None else np.array(h[0])


def measure(body, shell, every, every_noseat, side):
    B = r15.boxes(body)
    fr = body["frames"]
    out = {"scale": round(body["k"], 4), "head_top": round(body["head_top"], 3),
           "head_centre": np.round(body["head_centre"], 3).tolist(),
           "eye_at_face": np.round(body["head_centre"] + np.array((0, 0.15, -0.35)), 3).tolist(),
           "hip_mid": np.round(body["hip_mid"], 3).tolist(), "seat_of_pants": round(body["butt"], 3)}
    # head
    hc, hAx, hh = B["Head"]
    for shape in ("box", "ellipsoid"):
        through, into, t_at, i_at = -9e9, -9e9, None, None
        for i in range(-4, 5):
            for j in range(-4, 5):
                for f in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                    u, w = i / 4, j / 4
                    q = np.array((f[0], u, w) if f[0] else ((u, f[1], w) if f[1] else (u, w, f[2])), float)
                    if shape == "ellipsoid":
                        q = q / np.linalg.norm(q)
                    p = (q * hh) @ hAx + hc
                    best = None
                    for o in ((0, 0, 0), (0.04, 0, 0), (-0.04, 0, 0), (0, 0, 0.04), (0, 0, -0.04)):
                        h = first(shell, (p[0] + o[0], 8.0, p[2] + o[2]), (0, -1, 0), 10.0)
                        if h is not None and (best is None or h[1] > best):
                            best = h[1]
                    if best is not None and p[1] - best > through:
                        through, t_at = p[1] - best, p
                    h = first(shell, (p[0], hc[1], p[2]), (0, 1, 0), 4.0)
                    if h is not None and p[1] - h[1] > into:  # rays up from the head centre's height: the roof over it (a headrest behind the head is not a roof)
                        into, i_at = p[1] - h[1], p
        out["head_" + shape] = {"most_through_outside": round(float(through), 3), "at": None if t_at is None else np.round(t_at, 2).tolist(),
                                "most_into_underside": round(float(into), 3), "into_at": None if i_at is None else np.round(i_at, 2).tolist()}
    # shoulders / upper arms
    ltc = r15.pos(fr["LowerTorso"])
    least, past, l_at, p_at = 9e9, -9e9, None, None
    outer = "Left" if side < 0 else "Right"
    for pn in ("UpperTorso", outer + "UpperArm", outer + "LowerArm"):
        c, Ax, h = B[pn]
        for p in r15.box_points(c, Ax, h, 0.06):
            if p[1] > ltc[1] + 1.0:
                hit = first(shell, (ltc[0], p[1], p[2]), (side, 0, 0), 5.0)
                if hit is not None:
                    gap = side * (hit[0] - p[0])
                    if gap < least:
                        least, l_at = gap, (pn, np.round(p, 2).tolist())
                hit = first(shell, (side * 6.0, p[1], p[2]), (-side, 0, 0), 6.0)
                if hit is not None:
                    v = side * (p[0] - hit[0])
                    if v > past:
                        past, p_at = v, (pn, np.round(p, 2).tolist())
    out["shoulders"] = {"least_gap_to_side_inside": round(float(least), 3), "at": l_at, "most_past_outside": round(float(past), 3), "past_at": p_at}
    # seat of the pants
    butt, b_at = -9e9, None
    for pn in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg"):
        c, Ax, h = B[pn]
        for p in r15.box_points(c, Ax, h, 0.06):
            if abs(p[2] - ltc[2]) < 0.6 and p[1] < ltc[1]:
                hit = first(every, (p[0], ltc[1] + 0.5, p[2]), (0, -1, 0), 3.0)
                if hit is not None and hit[1] - p[1] > butt:
                    butt, b_at = hit[1] - p[1], np.round(p, 2).tolist()
    out["seat_of_pants_into_what_is_under"] = {"most": round(float(butt), 3), "at": b_at}
    feet, f_at = -9e9, None
    for pn in ("LeftFoot", "RightFoot"):
        c, Ax, h = B[pn]
        P = r15.box_points(c, Ax, h, 0.05)
        for p in P[P[:, 1] < P[:, 1].min() + 0.08]:      # the sole: the foot's lowest points
            hit = first(every, (p[0], p[1] + 0.6, p[2]), (0, -1, 0), 3.0)
            if hit is not None and hit[1] - p[1] > feet:
                feet, f_at = hit[1] - p[1], np.round(p, 2).tolist()
    out["feet_into_floor"] = {"most": round(float(feet), 3), "at": f_at}
    # every part's least distance
    parts = {}
    for g, names in GROUPS.items():
        d_shell, d_all = 9e9, 9e9
        w_shell, w_all = None, None
        for pn in names:
            c, Ax, h = B[pn]
            P = r15.box_points(c, Ax, h, 0.06, inside=True)
            tree_all = every_noseat if g in ("torso", "thighs") else every
            for p in P:
                a = shell.find_nearest(Vector(p))
                if a[0] is not None and a[3] < d_shell:
                    d_shell, w_shell = a[3], np.round(p, 2).tolist()
                b = tree_all.find_nearest(Vector(p))
                if b[0] is not None and b[3] < d_all:
                    d_all, w_all = b[3], np.round(p, 2).tolist()
        parts[g] = {"to_shell": round(float(d_shell), 3), "shell_at": w_shell, "to_everything": round(float(d_all), 3), "at": w_all}
    out["parts_least_distance"] = parts
    if body["arms"]:
        out["hands"] = {s: {"off_grip": round(v["off_grip"], 3), "shoulder_slid": round(v["shoulder_shift"], 3)} for s, v in body["arms"].items()}
    return out


def seat_mask(part, mask):
    """the triangles of `part` NOT inside any of the mask boxes (each [lo, hi])"""
    if not mask:
        return part
    cen = part.co[part.tv].mean(1)
    keep = np.ones(len(part.tv), bool)
    for lo, hi in mask:
        keep &= ~np.all((cen >= np.array(lo)) & (cen <= np.array(hi)), axis=1)
    return C.Part(part.co, part.tv[keep], 0)


def main():
    folder = opt("--set")
    row = json.load(open(opt("--row")))
    skip = set((opt("--skip") or "").split(",")) - {""}
    roles = tuple(opt("--shell").split(",")) if opt("--shell") else SHELL_ROLES
    shell = C.bvh(load(folder, [r for r in roles if r not in skip]))
    allp = load(folder, [r for r in ALL_ROLES if r not in skip])
    every = C.bvh(allp)
    mask = json.loads(opt("--seats-mask")) if opt("--seats-mask") else row.get("seats_mask")
    every_noseat = C.bvh(seat_mask(allp, mask))
    yk = row.get("yoke")
    if yk:
        yk = {"at": np.array(yk["at"], float), "tilt": float(yk["tilt"])}
    rep = {"row": row}
    seat = row["seat"]
    rep["driver"] = measure(r15.seated(seat, False, yk), shell, every, every_noseat, -1 if seat["hip"][0] < -0.01 else (1 if seat["hip"][0] > 0.01 else -1))
    if row.get("passenger", True):
        rep["passenger"] = measure(r15.seated(seat, True, yk), shell, every, every_noseat, 1)
    json.dump(rep, open(opt("--out"), "w"), indent=1, default=float)
    C.log("seatcheck written", opt("--out"))


if __name__ == "__main__":
    main()
