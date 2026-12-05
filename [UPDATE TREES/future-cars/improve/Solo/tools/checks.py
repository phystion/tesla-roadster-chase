"""The measured proof for a proposed first-person cabin (files only). Blender (BVH) on the exported OBJs.

blender --background --python tools/checks.py -- --new DIR --old DIR --proposal JSON --car Solo|Devlo --out JSON

Measures (the game's frame, studs):
  seats     the project's seated dummy (improve\\Solara: head box 1.1 wide, top 3.83; torso; legs) at x -+1.30: the head's and
            shoulders' least distance to the shell (every role but Interior), the roof over each head (a ray up from the head
            top must meet glass or body), the legs' least distance to everything (> 0 = clear), and systems3's stand-in
            capsules (DriverPose's numbers) against the cabin
  yoke      the game's yoke (Visuals buildYoke, part for part) swept a full turn about its axis: the car's points inside it
            (the column stub, ours on purpose, left out), the least gap
  screen    systems3 section 8's measures: 50 display points seen from the eye past the car and the unturned yoke; degrees off
            the display's normal; the corners' reach in the rest picture (pitch -5, 100 degrees across; 16:9 and 19.5:9); the
            bezel rim's rise into the road view (negative = under the car's own line at its bearing); clear of the yoke's swept
            solid and of the stand-in capsules
  road      improve\\Solara's fp_view: the eye, pitch -8, 70 degrees high, 16:9, 96 x 27 rays in the lower half; the share no
            part of the car stops within 60 (Solara: 0.098); also at the game's rest pitch -5, and with Roblox's one-sided faces
  wheels    the game's tyre at each corner (the row's radius, 1.0 wide), steered +-30 at the front, against every changed mesh
  outline   the car seen from the side, from above and from the front, old against new: where the outline moved
"""
import json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import carlib as C
from mathutils import Vector

A = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(n, d=None):
    return A[A.index(n) + 1] if n in A else d


ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")


def load(folder, roles=ROLES):
    out = {}
    for r in roles:
        p = os.path.join(folder, r + ".obj")
        if os.path.exists(p):
            out[r] = C.obj_part(p)
    return out


def tree_of(parts, roles):
    ps = [parts[r] for r in roles if r in parts]
    return C.bvh(C.join_parts(ps)), C.join_parts(ps)


def nearest(tree, pts):
    return np.array([tree.find_nearest(Vector(p))[3] for p in pts])


# ---------------------------------------------------------------- seats

def seat_fit(parts, yoke_at):
    shell_tree, _ = tree_of(parts, ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass"))
    # the legs against everything but the seats they sit on (Interior triangles inside a seat's footprint)
    ps = []
    for r in ROLES:
        if r not in parts:
            continue
        p = parts[r]
        if r == "Interior":
            cen = p.co[p.tv].mean(1)
            seat = (np.abs(np.abs(cen[:, 0]) - C.SEAT_X) < 0.66) & (cen[:, 2] > -0.45) & (cen[:, 2] < 2.3) & (cen[:, 1] < 3.6)
            p = C.Part(p.co, p.tv[~seat], 0)
        ps.append(p)
    cab_tree = C.bvh(C.join_parts(ps))
    out = {}
    for sx, name in ((-1, "driver"), (1, "passenger")):
        B = C.dummy_boxes(sx, arms_to=yoke_at if sx < 0 else None)
        c, Ax, h = B["torso"]
        shoulders = (np.asarray(c) + C.TORSO_U * 0.55, Ax, (h[0], 0.40, h[2]))
        head = nearest(shell_tree, C.box_points(*B["head"]))
        sh = nearest(shell_tree, C.box_points(*shoulders))
        x = sx * C.SEAT_X
        roof, open_up = [], 0
        for dx in (-0.5, -0.25, 0.0, 0.25, 0.5):
            for z in np.linspace(0.6, 1.65, 8):
                hit = shell_tree.ray_cast(Vector((x + dx, C.HEAD_TOP, z)), Vector((0, 1, 0)), 3.0)
                if hit[0] is None:
                    open_up += 1
                else:
                    roof.append(hit[0].y)
        legs = []
        for k in ("thighs", "shins", "feet"):
            cc, AA, hh = B[k]
            # inside points too: a panel through the box shows as a near-zero distance
            g = np.stack(np.meshgrid(*[np.linspace(-v, v, 5) for v in hh], indexing="ij"), -1).reshape(-1, 3)
            pts = np.vstack([C.box_points(cc, AA, hh, 0.08), g @ np.asarray(AA) + np.asarray(cc)])
            legs.append((k, float(nearest(cab_tree, pts).min())))
        out[name] = {"head_least_distance": round(float(head.min()), 3), "shoulders_least_distance": round(float(sh.min()), 3),
                     "roof_over_head_lowest_y": round(float(min(roof)), 3) if roof else None, "rays_up_from_head_top_meeting_nothing": open_up,
                     "legs_least_distance": {k: round(v, 3) for k, v in legs}}
    return out


def capsule_fit(parts, yoke):
    """systems3's stand-in capsules (fuller than any avatar part) against the cabin (every role): the least clearance per
    capsule kind and how deep the worst overlaps (negative)."""
    tree, allp = tree_of(parts, ROLES)
    pts = C.surface_pts(allp, 0.04) if hasattr(C, "surface_pts") else None
    caps = C.capsules(yoke)
    res = {}
    P = sample_surface(allp, 0.05)
    for name, a, b, r in caps:
        ab = b - a
        l2 = ab @ ab
        t = np.clip(((P - a) @ ab) / l2, 0, 1) if l2 > 1e-12 else np.zeros(len(P))
        d = np.linalg.norm(P - (a + t[:, None] * ab), axis=1) - r
        res[name] = min(res.get(name, 9e9), float(d.min()))
    return {k: round(v, 3) for k, v in res.items()}


def sample_surface(p, step):
    co, tv = p.co, p.tv
    a, b, c = co[tv[:, 0]], co[tv[:, 1]], co[tv[:, 2]]
    k = np.ceil(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1)) / step).astype(int)
    out = []
    for n in np.unique(np.maximum(k, 1)):
        m = np.maximum(k, 1) == n
        i, j = (g.ravel() for g in np.meshgrid(np.arange(n + 1), np.arange(n + 1)))
        u, v = (i[i + j <= n] / n)[None, :, None], (j[i + j <= n] / n)[None, :, None]
        out.append((a[m][:, None] * (1 - u - v) + b[m][:, None] * u + c[m][:, None] * v).reshape(-1, 3))
    return np.vstack(out)


# ---------------------------------------------------------------- yoke

def yoke_clear(parts, yk, column_r=0.20):
    """The car's surface points inside the yoke's swept solid; the column stub (within column_r of the axis, behind the hub
    by 0.10 or more) is ours on purpose and left out."""
    sw = C.yoke_swept(yk["at"], yk["tilt"])
    allp = C.join_parts([parts[r] for r in ROLES if r in parts and r != "Glass"])
    P = sample_surface(allp, 0.03)
    q = (P - sw["o"]) @ sw["R"]
    near_axis = (np.hypot(q[:, 0], q[:, 1]) <= column_r) & (q[:, 2] <= -0.10)
    P = P[~near_axis & (np.linalg.norm(P - sw["o"], axis=1) < 1.5)]
    d, n_in, msk = C.clear_of_swept(sw, P, mask=True)
    inside = np.round(P[msk], 3).tolist()
    return {"points_tested": int(len(P)), "points_inside_swept_solid": n_in, "inside_at": inside[:6], "least_gap": round(d, 3),
            "swept_radius": round(sw["rmax"], 3), "swept_depth": round(sw["zmax"] - sw["zmin"], 3)}


# ---------------------------------------------------------------- screen (systems3 section 8)

def screen_proof(parts, eye, yk, sc, eye_p=None):
    yoke = C.yoke_part(yk["at"], yk["tilt"]) if yk else None
    opaque = [parts[r] for r in ROLES if r in parts and r != "Glass"]
    if yoke is not None:
        opaque.append(yoke)
    W = C.join_parts(opaque)
    tree = C.bvh(W)
    sp, Sc, SR, Ss, Bc, Bs = C.screen_part(sc["at"], sc["yaw"], sc["tilt"], sc["width"], sc.get("stalk"))
    pts = [Sc + SR @ np.array((0, 0, Ss[2] / 2))]
    for cx, cy in ((-1, 1), (1, 1), (-1, -1), (1, -1)):
        pts.append(Sc + SR @ np.array((cx * 0.98 * Ss[0] / 2, cy * 0.98 * Ss[1] / 2, Ss[2] / 2)))
    for i in range(9):
        for j in range(5):
            pts.append(Sc + SR @ np.array(((i / 4 - 1) * 0.98 * Ss[0] / 2, (j / 2 - 1) * 0.98 * Ss[1] / 2, Ss[2] / 2)))
    hidden, hidden_at = 0, []
    nyoke = len(yoke.tv) if yoke is not None else 0
    for p in pts:
        d = p - eye
        h = tree.ray_cast(Vector(eye), Vector(d / np.linalg.norm(d)), float(np.linalg.norm(d)) - 0.01)
        if h[0] is not None:
            hidden += 1
            hidden_at.append({"point": np.round(p, 3).tolist(), "by": "yoke" if h[2] >= len(W.tv) - nyoke else "car",
                              "at": np.round(np.array(h[0]), 3).tolist()})
    to_eye = (eye - pts[0]) / np.linalg.norm(eye - pts[0])
    off = math.degrees(math.acos(np.clip(SR[:, 2] @ to_eye, -1, 1)))
    view = {}
    for name, aspect in (("16x9", 16 / 9), ("19.5x9", 19.5 / 9)):
        worst, front, corners = 0.0, True, {}
        for cn, p in zip(("top left", "top right", "bottom left", "bottom right"), pts[1:5]):
            nx, ny, f = C.in_view(eye, p, aspect)
            worst = max(worst, abs(nx), abs(ny)); front = front and f
            corners[cn] = [round(nx, 3), round(ny, 3)]
        cx, cy, _ = C.in_view(eye, pts[0], aspect)
        view[name] = {"corners_reach": round(worst, 3), "centre": [round(cx, 3), round(cy, 3)], "in_front": front, "corners": corners}
    # the rim's rise into the road view (section 8's measure)
    rim = []
    for i in range(9):
        rim.append(Bc + SR @ np.array(((i / 4 - 1) * Bs[0] / 2, Bs[1] / 2, Bs[2] / 2)))
        rim.append(Bc + SR @ np.array(((i / 4 - 1) * Bs[0] / 2, -Bs[1] / 2, Bs[2] / 2)))
    for j in range(1, 4):
        rim.append(Bc + SR @ np.array((-Bs[0] / 2, (j / 2 - 1) * Bs[1] / 2, Bs[2] / 2)))
        rim.append(Bc + SR @ np.array((Bs[0] / 2, (j / 2 - 1) * Bs[1] / 2, Bs[2] / 2)))
    car = C.bvh(C.join_parts([parts[r] for r in ROLES if r in parts and r != "Glass"] + ([yoke] if yoke is not None else [])))

    def blocked(az, el):
        d = np.array((math.sin(az) * math.cos(el), math.sin(el), -math.cos(az) * math.cos(el)))
        return car.ray_cast(Vector(eye), Vector(d), 60.0)[0] is not None

    def rise(p):
        d = p - eye
        az, el = math.atan2(d[0], -d[2]), math.atan2(d[1], math.hypot(d[0], d[2]))
        step = math.radians(0.1)
        if blocked(az, el):
            for k in range(1, 400):
                if not blocked(az, el + k * step):
                    return -k * 0.1
            return -40.0
        for k in range(1, 400):
            if blocked(az, el - k * step):
                return k * 0.1
        return 40.0
    rise_max = max(rise(p) for p in rim)
    # clear of the yoke's swept solid and the stand-in capsules
    solid = [p for p in C.box_points(Bc, SR.T, Bs / 2, 0.08)] + [p for p in C.box_points(Sc, SR.T, Ss / 2, 0.08)]
    if sc.get("stalk") is not None:
        a0 = Sc + SR @ np.array((0, -Ss[1] * 0.12, -0.06))
        for t in np.linspace(0, 1, 9):
            solid.append(a0 + (np.asarray(sc["stalk"]) - a0) * t)
    solid = np.array(solid)
    out = {"display_points": len(pts), "hidden_from_eye": int(hidden), "hidden_at": hidden_at[:4], "deg_off_normal": round(off, 1),
           "distance": round(float(np.linalg.norm(eye - pts[0])), 2), "view": view, "rim_rise_deg": round(rise_max, 1),
           "roadster_yardstick": {"reach_16x9": 1.20, "rim_rise_deg": -4.2}}
    if yk:
        sw = C.yoke_swept(yk["at"], yk["tilt"])
        d, n_in = C.clear_of_swept(sw, solid, 0.0)
        out["yoke_swept_points_inside"] = n_in
        out["yoke_swept_least_gap"] = round(d, 3)
    least, who = 9e9, ""
    for name, a, b, r in C.capsules(C.yoke_frame(yk["at"], yk["tilt"]) if yk else None):
        for p in solid:
            dd = C.seg_dist(p, a, b) - r
            if dd < least:
                least, who = dd, name
    out["capsules_least_gap"] = round(least, 3)
    out["capsules_nearest"] = who
    if eye_p is not None:
        d = pts[0] - eye_p
        h = tree.ray_cast(Vector(eye_p), Vector(d / np.linalg.norm(d)), float(np.linalg.norm(d)) - 0.01)
        out["from_passenger_eye"] = {"centre_seen": h[0] is None, "deg_off_normal": round(math.degrees(math.acos(np.clip(SR[:, 2] @ (-d / np.linalg.norm(d)), -1, 1))), 1)}
    return out


# ---------------------------------------------------------------- road share (improve\Solara fp_view)

def road_share(parts, eye, pitch=-8.0, nx=96, ny=54, one_sided=False):
    P = C.join_parts([parts[r] for r in ROLES if r in parts and r != "Glass"])
    tree = C.bvh(P)
    fn = np.cross(P.co[P.tv[:, 1]] - P.co[P.tv[:, 0]], P.co[P.tv[:, 2]] - P.co[P.tv[:, 0]])
    fwd, right, up = C.fp_basis(pitch)
    ty = math.tan(math.radians(35.0))
    tx = ty * 16 / 9
    road = total = 0
    for j in range(ny // 2):
        v = -(j + 0.5) / (ny // 2)
        for i in range(nx):
            u = (i + 0.5) / nx * 2 - 1
            d = fwd + right * u * tx + up * v * ty
            d /= np.linalg.norm(d)
            o, t_left = Vector(eye), 60.0
            stopped = False
            while t_left > 0:
                h = tree.ray_cast(o, Vector(d), t_left)
                if h[0] is None:
                    break
                if not one_sided or fn[h[2]] @ d < 0:
                    stopped = True
                    break
                step = (h[0] - o).length + 1e-4
                o = h[0] + Vector(d) * 1e-4
                t_left -= step
            total += 1
            road += not stopped
    return {"road": round(road / total, 3), "road_rays": int(road), "rays": int(total)}


def own_line(parts, eye, azimuths=(-20.0, 0.0, 20.0)):
    """The car's own line seen from the eye: per azimuth (degrees, + right), the steepest angle down at which a sight line
    still meets the car is the line; the road shows from there, eye_y / tan(line) studs ahead (flat ground)."""
    tree = C.bvh(C.join_parts([parts[r] for r in ROLES if r in parts and r != "Glass"]))
    out = {}
    for az in azimuths:
        a = math.radians(az)
        el = -60.0
        # up from steeply down while every sight line still meets the car: the top of the car's solid lower view (a thin
        # frame bar higher up is not the line: road shows under it)
        while el < 10.0:
            e = math.radians(el + 0.1)
            d = np.array((math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)))
            if tree.ray_cast(Vector(eye), Vector(d), 60.0)[0] is None:
                break
            el += 0.1
        out["%+.0f" % az] = {"line_deg": round(el, 1), "road_from_studs": round(float(eye[1] / math.tan(math.radians(-el))), 1) if el < -0.6 else None}
    return out


# ---------------------------------------------------------------- wheels

def tyre_sdf(q, hw, R):
    d = np.c_[np.abs(q[:, 0]) - hw, np.hypot(q[:, 1], q[:, 2]) - R]
    return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)


def wheel_clearance(parts, wheels, roles, rise=0.0):
    """The least gap from the game's tyre (the row's radius, 1.0 wide) to the meshes, the fronts steered -30 .. +30, the
    axle raised `rise` (the row's arch over the rest axle: the suspension's travel the arches allow)."""
    ps = [parts[r] for r in roles if r in parts]
    if not ps:
        return {}
    P = sample_surface(C.join_parts(ps), 0.04)
    out = {}
    for name, (at, R) in zip(("FL", "FR", "RL", "RR"), wheels):
        c = np.array(at) + np.array((0.0, rise, 0.0))
        pts = P[np.linalg.norm(P - c, axis=1) < R + 1.5] - c
        steer = 30.0 if name[0] == "F" else 0.0
        best = 9e9
        for a in (np.linspace(-steer, steer, 13) if steer else [0.0]):
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            q = np.c_[pts[:, 0] * ca + pts[:, 2] * sa, pts[:, 1], -pts[:, 0] * sa + pts[:, 2] * ca]
            if len(q):
                best = min(best, float(tyre_sdf(q, 0.5, R).min()))
        out[name] = round(best, 3) if best < 9e8 else None
    return out


# ---------------------------------------------------------------- outline (old against new)

def outline(parts, axis):
    """Max extent seen along an axis: side (x): the top (max y) and bottom per z; top (y): the half widths per z; front
    (z): the top per x. Glass and body together (what the eye sees as the car's shape)."""
    P = C.join_parts([parts[r] for r in ROLES if r in parts])
    tree = C.bvh(P)
    res = []
    if axis == "side":
        for z in np.arange(-8.5, 7.6, 0.05):
            h = tree.ray_cast(Vector((0.0, 9.0, z)), Vector((0, -1, 0)))
            top = -9.0
            for x in np.arange(-3.4, 3.41, 0.05):
                hh = tree.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
                if hh[0] is not None:
                    top = max(top, hh[0].y)
            res.append((round(z, 2), round(top, 3)))
    elif axis == "front":
        for x in np.arange(-3.4, 3.41, 0.05):
            top = -9.0
            for z in np.arange(-8.5, 7.6, 0.1):
                hh = tree.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
                if hh[0] is not None:
                    top = max(top, hh[0].y)
            res.append((round(x, 2), round(top, 3)))
    else:
        for z in np.arange(-8.5, 7.6, 0.05):
            w = 0.0
            for y in np.arange(0.3, 4.3, 0.1):
                a = tree.ray_cast(Vector((-9.0, y, z)), Vector((1, 0, 0)))
                b = tree.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))
                if a[0] is not None:
                    w = max(w, -a[0].x)
                if b[0] is not None:
                    w = max(w, b[0].x)
            res.append((round(z, 2), round(w, 3)))
    return res


def outline_diff(old, new, tol=0.01):
    a, b = dict(old), dict(new)
    moved = [(k, a[k], b[k]) for k in a if k in b and abs(a[k] - b[k]) > tol]
    return {"samples": len(a), "moved": len(moved), "largest": max([abs(v - w) for _, v, w in moved], default=0.0),
            "where": [m[0] for m in moved][:3] + ([m[0] for m in moved][-3:] if len(moved) > 3 else []),
            "examples": moved[:4]}


def main():
    new, old = load(opt("--new")), load(opt("--old"))
    pr = json.load(open(opt("--proposal")))
    eye, eye_p = np.array(pr["eye"]), np.array(pr["eyePassenger"])
    yk = {"at": np.array(pr["yoke"]["at"]), "tilt": pr["yoke"]["tilt"]} if pr.get("yoke") else None
    sc = dict(pr["screen"], at=np.array(pr["screen"]["at"]), stalk=np.array(pr["screen"]["stalk"]) if pr["screen"].get("stalk") else None) if pr.get("screen") else None
    wheels = [(tuple(w[0]), w[1]) for w in pr["wheels"]]
    rep = {"eye": pr["eye"]}
    C.log("seats")
    rep["seats_new"] = seat_fit(new, yk["at"] if yk else None)
    rep["seats_old"] = seat_fit(old, None)

    C.log("yoke")
    if yk:
        rep["yoke"] = yoke_clear(new, yk)
    C.log("screen")
    if sc:
        rep["screen"] = screen_proof(new, eye, yk, sc, eye_p)
    C.log("road")
    rep["road_new_pitch8"] = road_share(new, eye)
    rep["road_new_pitch5"] = road_share(new, eye, pitch=-5.0)
    rep["road_new_pitch8_one_sided"] = road_share(new, eye, one_sided=True)
    rep["road_old_row_eye_pitch8"] = road_share(old, np.array(pr["old_eye"]))
    rep["road_old_row_eye_pitch8_one_sided"] = road_share(old, np.array(pr["old_eye"]), one_sided=True)
    rep["road_new_passenger_pitch8"] = road_share(new, eye_p)
    rep["own_line_new"] = own_line(new, eye)
    rep["own_line_old_row_eye"] = own_line(old, np.array(pr["old_eye"]))
    C.log("wheels")
    rep["wheels_new_cabin"] = wheel_clearance(new, wheels, ("Interior",))
    if opt("--newparts"):
        rep["wheels_new_pieces"] = wheel_clearance(load(opt("--newparts")), wheels, ROLES)
        rep["wheels_new_pieces_at_arch_rise"] = wheel_clearance(load(opt("--newparts")), wheels, ROLES, rise=float(pr.get("arch_rise", 0.0)))
    rep["wheels_new_all"] = wheel_clearance(new, wheels, ("Paint", "Trim", "Accent", "Interior"))
    rep["wheels_old_all"] = wheel_clearance(old, wheels, ("Paint", "Trim", "Accent", "Interior"))
    C.log("outline")
    rep["outline"] = {k: outline_diff(outline(old, k), outline(new, k)) for k in ("side", "front", "top")}
    with open(opt("--out"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    C.log("checks written", opt("--out"))


if __name__ == "__main__":
    main()
