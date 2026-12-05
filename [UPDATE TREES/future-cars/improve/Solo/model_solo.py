"""Lambro Solo as a ONE-SEAT car on its own seat (per-car seats, SEATS 2026-11-24; files + pictures, nothing in any place,
nothing uploaded). Its present outside look is kept: every mesh but Interior is today's file byte for byte.

blender --background --python model_solo.py -- [--out export_solo] [--params solo_params.json]

The game seats the driver on the row's `seat`: centred, the hips at (0, 1.85, -1.0), the seat of the pants on 1.33, the body
scaled so the head's box tops out at 4.05 (the default R15 at x0.745). Today's cockpit (the Interior mesh) is a tub 1.4 wide:
the thighs and feet stand through its walls; the model's own wheel (a mangled ring 2 studs ahead) is out of reach. The new
Interior:
  - today's canopy frame (piece k1, 92 triangles) exactly as it is;
  - today's tub (piece k0) exactly as it is outside a box |x| < 0.95, z -3.0 .. -0.15 under its own flared ledge: inside it the
    narrow walls and the ledge's inner part are cut away (exact clipping, the cut edges on the ledge at x -+0.95);
  - new walls at x -+0.95 up to the ledge, closing caps, a floor at today's height (y 1.18);
  - a seat fitted to the seated body (a cushion under the thighs, a back reclined 18 degrees behind the torso, side wings, a
    headrest behind the head);
  - a narrow binnacle on the centre line from the dash back over the footwell, carrying the yoke's column and the centre screen
    just above the yoke's hub;
  - today's seat, floor, headrest pieces and the wheel (k2 .. k10) go.
One colour, today's Interior tone; the template is unchanged (Interior WHITE, no KitRole): one upload, Interior.
"""
import json, math, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "tools"))
import carlib as C
import meshedit as M
import r15


def pieces(V, F):
    """the mesh's connected pieces (by shared corner positions), the largest first: lists of face indices"""
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in F])
    order = sorted(np.unique(comp), key=lambda k: -(comp == k).sum())
    return [np.nonzero(comp == k)[0] for k in order]


ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
UP = os.path.join(ROOT, "upload", "Solo")
OUT = os.path.join(HERE, opt("--out", "export_solo"))
WORK = os.path.join(HERE, "work")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Rim", "Tyre")
PP = os.path.join(HERE, opt("--params", "solo_params.json"))
P = json.load(open(PP)) if os.path.exists(PP) else {}

SEAT = {"hip": tuple(P.get("hip", (0.0, 1.85, -1.0))), "headTop": P.get("headTop", 4.05), "elbow": tuple(P.get("elbow", (-0.4, -1, 0))),
        "passenger": False}
YOKE = {"at": np.array(P.get("yoke", (0.0, 3.0, -1.95)), float), "tilt": float(P.get("tilt", 20.0))}
SCREEN = P.get("screen", {"at": [0.0, 3.06, -2.55], "yaw": 0.0, "tilt": 25.0, "width": 0.7, "stalk": [0.0, 2.80, -2.75]})
OLD_EYE = [-0.06, 3.45, -1.77]      # today's row
OLD_SCREEN = None
TUB_X = P.get("tub_x", 0.95)
TUB_Z = tuple(P.get("tub_z", (-3.0, -0.15)))
FLOOR_Y = 1.18
BIN = P.get("binnacle", {"x": 0.24, "z_rear": -2.42, "z_front": -4.55, "top_rear": 2.97, "top_front": 2.78, "bottom": 2.50})
WHEELS = [((-2.8335, 1.2365, -4.455), 1.2365), ((2.7234, 1.2365, -4.4633), 1.2365), ((-2.8348, 1.2365, 4.4789), 1.2365),
          ((2.7545, 1.2365, 4.4797), 1.2365)]


def surfaces_y(T, x, z):
    """every height of the triangles T on the vertical line (x, z), sorted"""
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    v0x, v0z = (b - a)[:, 0], (b - a)[:, 2]
    v1x, v1z = (c - a)[:, 0], (c - a)[:, 2]
    den = v0x * v1z - v1x * v0z
    ok = np.abs(den) > 1e-12
    den = np.where(ok, den, 1.0)
    px, pz = x - a[:, 0], z - a[:, 2]
    u = (px * v1z - v1x * pz) / den
    v = (v0x * pz - px * v0z) / den
    ins = ok & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9)
    Y = a[:, 1] + u * (b - a)[:, 1] + v * (c - a)[:, 1]
    return np.sort(Y[ins])


def ledge(T, x, z):
    """today's flared ledge over the tub at (x, z): its lowest surface over y 1.9 (the canopy lining stands higher)"""
    ys = [y for y in surfaces_y(T, x, z) if 1.9 < y < 3.25]
    return float(min(ys)) if ys else None


def wall_x(T, z, side, y=1.6):
    """today's tub wall at height y: the first k0 surface a ray from the centre line meets going out to `side`"""
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    o = np.array((0.0, y, z))
    d = np.array((float(side), 0.0, 0.0))
    e1, e2 = b - a, c - a
    p = np.cross(d, e2)
    det = (e1 * p).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = o - a
    u = (s * p).sum(1) * inv
    q = np.cross(s, e1)
    v = (q * d).sum(1) * inv
    t = (e2 * q).sum(1) * inv
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)
    return float(side * t[hit].min()) if hit.any() else None


def quads_part(Q, out_hint, mi=0):
    co, tv = [], []
    for q in Q:
        q = [np.asarray(p, float) for p in q]
        n = np.cross(q[1] - q[0], q[3] - q[0]) + np.cross(q[3] - q[2], q[1] - q[2])
        if np.linalg.norm(n) < 1e-12:
            continue
        h = out_hint(np.mean(q, 0)) if callable(out_hint) else np.asarray(out_hint, float)
        if n @ h < 0:
            q = q[::-1]
        b = len(co)
        co += q
        tv += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
    return C.Part(np.array(co), np.array(tv), mi)


def flat_vertices(p):
    Pp = p.co[p.tv]
    n = np.cross(Pp[:, 1] - Pp[:, 0], Pp[:, 2] - Pp[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    return Pp.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(Pp) * 3).reshape(-1, 3)


def smooth_vertices(part, name, angle=40.0):
    ob = C.finish(part, name, smooth_angle=angle)
    me = ob.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = C.b2g(co.reshape(-1, 3))
    cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn); cn = C.b2g(cn.reshape(-1, 3))
    lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
    lt = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", lt); lt = lt.reshape(-1, 3)
    verts, index, tris = [], {}, []
    for tri in lt:
        ids = []
        for li in tri:
            n = cn[li] / max(np.linalg.norm(cn[li]), 1e-12)
            key = (tuple(np.round(co[lv[li]], 5)), tuple(np.round(n, 4)))
            if key not in index:
                index[key] = len(verts); verts.append(key)
            ids.append(index[key])
        tris.append(ids)
    C.drop(ob)
    return np.array([v[0] for v in verts]), np.array([v[1] for v in verts]), np.array(tris)


# ------------------------------------------------------------------ the seat, fitted to the seated body

def seat_geometry():
    """the seat's numbers from the seated body: the back plane (the torso's back face), the cushion line (the thighs' underside)"""
    b = r15.seated(SEAT, False, YOKE)
    B = r15.boxes(b)
    c, Ax, h = B["LowerTorso"]
    back_pt = c + Ax[2] * h[2]                     # on the torso's back face, at the hips
    up = Ax[1]                                     # the reclined back's up
    w = Ax[2]                                      # backward, normal to the back
    butt = b["butt"]
    # where the back plane meets the cushion's top at the seat of the pants' height (minus a 0.02 sink)
    y0 = butt - 0.02
    t = (y0 - back_pt[1]) / up[1]
    origin = back_pt + up * t + w * 0.012
    return b, origin, up, w


def seat_part(b, origin, up, w):
    """cushion + bolsters + back + wings + headrest: closed low-poly solids standing in each other"""
    parts = []
    rec = math.atan2(up[2], up[1])                 # 18 degrees
    y0, z0 = origin[1], origin[2]
    tan12 = math.tan(math.radians(12.0))
    z_lip = -1.92
    y_lip = y0 + (z0 - z_lip) * tan12
    # cushion: a side profile (z, y) extruded across x (convex quad), then bolsters (the profile 0.09 higher)
    def side_profile(lift, zl=z_lip):
        yl = y0 + (z0 - zl) * tan12
        return [(FLOOR_Y - 0.02, z0 + 0.10), (FLOOR_Y - 0.02, zl), (yl + lift - 0.05, zl), (yl + lift, zl + 0.08), (y0 + lift, z0 + 0.10)]
    parts.append(C.prism(side_profile(0.0), -0.79, 0.79, "x"))
    for s in (-1, 1):            # the bolsters beside the thighs (their outer faces: 0.75, 0.78 at the knees)
        parts.append(C.prism(side_profile(0.09, zl=z_lip + 0.10), min(s * 0.79, s * 0.92), max(s * 0.79, s * 0.92), "x"))

    def frame(x, v, ww):
        return (x, origin[1] + v * up[1] + ww * w[1], origin[2] + v * up[2] + ww * w[2])

    def back_box(x0, x1, v0, v1, w0, w1, r):
        o = C.rrect(x0, x1, v0, v1, r, 1)
        return C.loft_closed([[frame(u, v, ww) for u, v in o] for ww in (w0, w1)])
    top_v = (3.18 - origin[1]) / up[1]             # the back's top just under the shoulders' top
    parts.append(back_box(-0.77, 0.77, -0.10, top_v, 0.0, 0.20, 0.10))
    for s in (-1, 1):            # low side wings beside the hips (the elbows hang over them)
        parts.append(back_box(min(s * 0.77, s * 0.90), max(s * 0.77, s * 0.90), 0.10, 0.65, -0.13, 0.18, 0.05))
    # the headrest behind the head (the head's box back + 0.02), under the canopy
    hc = b["head_centre"]
    hh = b["rig"].size["Head"] / 2
    hz = hc[2] + hh[2] + 0.02
    hr = C.loft_closed([[(x, y, hz + dz) for x, y in C.rrect(-0.30, 0.30, hc[1] - 0.30, hc[1] + 0.22, 0.10, 1)] for dz in (0.0, 0.18)])
    parts.append(hr)
    # the headrest's stem down into the back
    parts.append(C.box_part((-0.10, frame(0, top_v - 0.2, 0.08)[1], hz + 0.04), (0.10, hc[1] - 0.25, hz + 0.14)))
    return C.join_parts(parts), {"origin_y_z": [round(float(origin[1]), 3), round(float(origin[2]), 3)], "lip_y": round(float(y_lip), 3),
                                 "back_top_y": round(float(frame(0, top_v, 0)[1]), 3), "headrest_front_z": round(float(hz), 3), "recline_deg": round(math.degrees(rec), 2)}


# ------------------------------------------------------------------ binnacle, column

def binnacle_part():
    """a narrow box on the centre line from inside the dash back over the footwell, its top sloping down to the front"""
    x, zr, zf = BIN["x"], BIN["z_rear"], BIN["z_front"]
    rings = []
    # the rear end stands up round the column; just ahead of it the top drops (the screen stands over it)
    stations = [(zr, BIN["top_rear"])]
    if BIN.get("z_step") is not None:
        stations.append((BIN["z_step"], BIN["top_step"]))
    stations.append((zf, BIN["top_front"]))
    for z, top in stations:
        rings.append([(xx, yy, z) for xx, yy in C.rrect(-x, x, BIN["bottom"], top, 0.06, 1)])
    return C.loft_closed(rings)


def column_part():
    hub = YOKE["at"]
    t = math.radians(YOKE["tilt"])
    axis = np.array((0.0, -math.sin(t), -math.cos(t)))
    d_face = (hub[2] - BIN["z_rear"]) / math.cos(t)
    parts = []
    for d0, d1, r0, r1, n in ((0.12, d_face + 0.06, 0.065, 0.065, 12), (d_face - 0.12, d_face + 0.04, 0.10, 0.13, 12)):
        p = C.lathe([(0.0, d0), (r0, d0), (r1, d1), (0.0, d1)], n, [0, 0, 0], sharp_rows=(1, 2))
        R = np.array(C.Vector((0, 0, 1)).rotation_difference(C.Vector(axis)).to_matrix())
        parts.append(C.Part(p.co @ R.T + hub, p.tv, p.mi, p.sharp))
    return C.join_parts(parts), {"length": round(float(d_face), 3), "enters_binnacle_at": np.round(hub + axis * d_face, 3).tolist()}


# ------------------------------------------------------------------

def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(WORK, exist_ok=True)
    old = M.Mesh.read(os.path.join(UP, "Interior.obj"), "Interior")
    tone = tuple(np.round(old.C[0], 4))
    ps = pieces(old.V, old.F)
    k0, k1 = ps[0], ps[1]
    T0 = old.V[old.F[k0]]
    rep = {"pieces_today": [int(len(p)) for p in ps], "tone": list(tone)}
    # today's tub (k0) cut in z slices under its ledge
    tub = M.Mesh(old.V, old.N, old.C, old.F[k0], "tub")
    tub.compact()
    zs = np.linspace(TUB_Z[0], TUB_Z[1], 12)
    tops = []
    for za, zb in zip(zs[:-1], zs[1:]):
        hs = [ledge(T0, sx * TUB_X, z) for sx in (-1, 1) for z in np.linspace(za, zb, 5)]
        hs = [h for h in hs if h is not None]
        top = (max(hs) if hs else 2.6) + 0.03
        tops.append(round(top, 3))
        tub, cnt = M.cut_region(tub, M.box_planes((-TUB_X, 0.9, za), (TUB_X, top, zb)), keep_inside=False)
    rep["cut_tops"] = tops
    # the walls up to the ledge's cut edge, the caps, the floor
    quads = []
    zw = np.linspace(TUB_Z[0], TUB_Z[1], 30)
    for sx in (-1, 1):
        x = sx * TUB_X
        ys = [ledge(T0, x, z) for z in zw]
        for i in range(len(zw) - 1):
            ya, yb = ys[i] or 2.5, ys[i + 1] or 2.5
            quads.append(((x, FLOOR_Y, zw[i]), (x, FLOOR_Y, zw[i + 1]), (x, yb - 0.003, zw[i + 1]), (x, ya - 0.003, zw[i])))
    walls = quads_part([q for q in quads if q[0][0] < 0], (1, 0, 0))
    walls = C.join_parts([walls, quads_part([q for q in quads if q[0][0] > 0], (-1, 0, 0))])
    # caps: at the front (today's narrow walls go on toward the dash), at the back (behind the seat)
    caps = []
    zf = TUB_Z[0]
    for sx in (-1, 1):
        xo = wall_x(T0, zf - 0.02, sx)
        xo = xo if xo is not None else sx * 0.70
        xs = np.linspace(xo, sx * TUB_X, 4)
        for i in range(3):
            ya = ledge(T0, xs[i], zf - 0.005) or 2.5
            yb = ledge(T0, xs[i + 1], zf - 0.005) or 2.5
            caps.append(((xs[i], FLOOR_Y, zf), (xs[i + 1], FLOOR_Y, zf), (xs[i + 1], yb - 0.003, zf), (xs[i], ya - 0.003, zf)))
        rep.setdefault("front_old_wall_x", []).append(round(float(xo), 3))
    capf = quads_part(caps, (0, 0, 1))
    zb = TUB_Z[1]
    back_top = 2.30
    capb = quads_part([((-TUB_X, FLOOR_Y, zb), (TUB_X, FLOOR_Y, zb), (TUB_X, back_top, zb), (-TUB_X, back_top, zb))], (0, 0, -1))
    xl, xr = rep["front_old_wall_x"]
    floor = quads_part([((-TUB_X, FLOOR_Y, TUB_Z[0]), (TUB_X, FLOOR_Y, TUB_Z[0]), (TUB_X, FLOOR_Y, TUB_Z[1]), (-TUB_X, FLOOR_Y, TUB_Z[1])),
                        ((xl, FLOOR_Y, -3.93), (xr, FLOOR_Y, -3.93), (xr, FLOOR_Y, TUB_Z[0]), (xl, FLOOR_Y, TUB_Z[0]))], (0, 1, 0))
    b, origin, up, w = seat_geometry()
    seat, srep = seat_part(b, origin, up, w)
    rep["seat"] = srep
    binn = binnacle_part()
    col, crep = column_part()
    rep["column"] = crep
    # assemble: kept tub + kept frame + new pieces
    new = M.Mesh(tub.V, tub.N, tub.C, tub.F, "Interior")
    new.center0 = old.center0
    frame_m = M.Mesh(old.V, old.N, old.C, old.F[k1], "frame")
    frame_m.compact()
    new.add(frame_m.V, frame_m.N, frame_m.F, tone)
    new.C[-len(frame_m.V):] = frame_m.C
    flat = C.join_parts([walls, capf, capb, floor])
    V, N, F = flat_vertices(flat)
    new.add(V, N, F, tone)
    for part, name, ang in ((seat, "seat", 32.0), (binn, "binnacle", 32.0), (col, "column", 50.0)):
        V, N, F = smooth_vertices(part, name, ang)
        new.add(V, N, F, tone)
    new.compact()
    setrep = {}
    for r in ROLES:
        dst = os.path.join(OUT, r + ".obj")
        if r == "Interior":
            setrep[r] = dict(new.write(dst, "Solo Interior (one-seat cockpit on its own seat; improve\\Solo\\model_solo.py)"), changed=True)
        else:
            shutil.copyfile(os.path.join(UP, r + ".obj"), dst)
            setrep[r] = {"changed": False}
        setrep[r]["sha256"] = C.sha256(dst)
    rep["set"] = setrep
    eye = (b["head_centre"] + np.array((0.0, 0.15, -0.35))).round(3)
    if P.get("eye") is not None:
        eye = np.array(P["eye"], float)
    rep["eye"] = eye.tolist()
    rep["scale"] = round(b["k"], 4)
    with open(os.path.join(WORK, "solo_build_report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    seat_box = [[-0.86, FLOOR_Y - 0.05, -1.98], [0.86, 4.0, 0.35]]
    prop = {"eye": eye.tolist(), "eyePassenger": None, "old_eye": OLD_EYE, "old_screen": OLD_SCREEN,
            "yoke": {"at": YOKE["at"].round(3).tolist(), "tilt": YOKE["tilt"]}, "screen": SCREEN,
            "seat": {"hip": list(SEAT["hip"]), "passenger": False, "headTop": SEAT["headTop"], "elbow": list(SEAT["elbow"])},
            "passengerSeat": False, "shell_roles": ["Paint", "Trim", "Accent", "Glass", "Interior"], "today_skip": [],
            "seats_mask": [seat_box], "wheels": [[list(a), r] for a, r in WHEELS], "arch_rise": 0.0}
    with open(os.path.join(OUT, "proposal.json"), "w") as f:
        json.dump(prop, f, indent=1)
    npd = os.path.join(WORK, os.path.basename(OUT.rstrip("\\/")) + "_newparts")
    os.makedirs(npd, exist_ok=True)
    allnew = M.Mesh(np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3), np.int64))
    for part in (flat, seat, binn, col):
        V, N, F = flat_vertices(part)
        allnew.add(V, N, F, tone)
    allnew.write(os.path.join(npd, "Interior.obj"), "Solo new pieces only")
    C.log("built", {r: v.get("tris") for r, v in setrep.items()}, {k: rep[k] for k in ("cut_tops", "seat", "column", "front_old_wall_x")})


main()
