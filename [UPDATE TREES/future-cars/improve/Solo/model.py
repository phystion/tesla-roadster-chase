"""Lambro Solo: a cabin round the game's fixed seats (phase 1: files + pictures; nothing in any place, nothing uploaded).

blender --background --python model.py -- [--out export] [--quick]

The uploaded meshes (upload\\Solo\\<Role>.obj) are edited, never remodelled: every triangle this script does not have to touch
is written back exactly as it was (positions, normals, vertex colours), and a role it does not touch is copied byte for byte.
Frame: the game's car frame (studs, wheels on y 0, -Z the nose, +X the car's right).

THE PROBLEM (measured: work\\Solo_profiles.json, tools\\probe.py): the game seats every driver with the hips at x -1.30,
z +0.60 (the passenger at x +1.30), the head's top at 3.83. The Solo's canopy is a single-seat bubble on the centre line
(x -1.6 .. 1.6, ending at z -0.04); behind it the deck's flanks slope from the spine (4.1 .. 4.2 at x -0.8) down to 3.3 at
x -1.8. A seated head (the project's dummy: x -1.85 .. -0.75, z 0.57 .. 1.67) stands 0.08 (at x -1.3) to 0.55 (at x -1.85)
through the deck.
THE CHANGE (DESIGN.md): the canopy's glass carried back over both seats as two glass "lobes" either side of the spine (their
tops 3.96 .. 4.03); the deck's flank under them cut away; inside, a two-seat cabin; the canopy's frame bars kept (moved
from Interior to Trim so they stay dark), their rear arch between canopy and lobes taken out (it crossed the driver's view).
"""
import json, math, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "tools"))
import carlib as C
import meshedit as M

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def opt(name, default=None):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else default


ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))      # ...\future-cars
UP = os.path.join(ROOT, "upload", "Solo")
OUT = os.path.join(HERE, opt("--out", "export"))
WORK = os.path.join(HERE, "work")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Rim", "Tyre")
CAR_ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")   # Rim / Tyre: unused (the game's wheel)
TRIM_COLOUR = (0.0667, 0.0667, 0.0667)     # the uploaded Trim's own vertex colour (the template draws Trim WHITE x this)

# ---------------------------------------------------------------- the row's fixed facts and the proposal
WHEELS = [((-2.8335, 1.2365, -4.455), 1.2365), ((2.7234, 1.2365, -4.4633), 1.2365), ((-2.8348, 1.2365, 4.4789), 1.2365),
          ((2.7545, 1.2365, 4.4797), 1.2365)]
ARCH = 1.33                 # the row's arch (the axle may rise this high)
OLD_EYE = np.array((-0.06, 3.45, -1.77))
EYE = np.array((-1.30, 3.60, 0.75))
EYE_P = EYE * (-1, 1, 1)
YOKE = {"at": np.array((-1.30, 2.62, -0.88)), "tilt": 20.0}
SCREEN = {"at": np.array((0.08, 2.74, -0.98)), "yaw": 28.0, "tilt": 14.0, "width": 1.1, "stalk": np.array((0.06, 2.38, -1.40))}

# the cut (left side; the right one mirrored): everything of the old body over the seats goes
R_X = (-2.08, -0.86)
R_Z = (-0.02, 2.20)
R_Y = (2.90, 4.45)
# the visor's wings (the spine's front plate overhanging the canopy's rear corners, x 0.86 .. 1.32): they stood in the
# lobes' front and, seen from the seat, hung over the view as loose shards
R2_X = (-1.36, -0.44)
R2_Z = (-0.97, -0.02)
R2_Y = (3.70, 4.45)
# the lobe (left; right mirrored): its inner edge on the spine's cut, a top falling gently aft to the crest, a side facet at
# 60 degrees to the foot on the deck's outer flat; full height to Z_FULL, then a 25 degree rear slope drawn in to the tip
X_RIM, X_CREST, X_FOOT = -0.86, -1.86, -2.34
SIDE_SLOPE, REAR_SLOPE = math.tan(math.radians(60.0)), math.tan(math.radians(25.0))
Z_FRONT = -0.03
Z_ROOF0 = 0.45             # the roof's front row: the glass facet slants up to it from the canopy's rear edge
Z_FULL, Z_TIP = 1.80, 3.00


def top_y(z):
    return 4.03 - 0.035 * np.asarray(z, float)


NEWPARTS = {}


def main():
    os.makedirs(OUT, exist_ok=True); os.makedirs(WORK, exist_ok=True)
    old = {r: M.Mesh.read(os.path.join(UP, r + ".obj"), r) for r in ROLES}
    body = C.join_parts([C.Part(old[r].V, old[r].F, k) for k, r in enumerate(("Paint", "Trim", "Accent", "HeadLamp", "TailLamp"))])
    tree = C.bvh(body)
    rep = {}
    meshes = exterior(old, tree, rep)
    cabin(old, meshes, rep)
    sets = write_set(meshes, OUT, rep)
    with open(os.path.join(WORK, "build_report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=float)
    with open(os.path.join(OUT, "proposal.json"), "w") as f:
        json.dump(proposal(), f, indent=1)
    # the new pieces alone (for the checks: the wheels against what was added), never a deliverable
    npd = os.path.join(WORK, os.path.basename(OUT.rstrip("\\/")) + "_newparts")
    os.makedirs(npd, exist_ok=True)
    for r, m in NEWPARTS.items():
        m.write(os.path.join(npd, r + ".obj"), "Solo new pieces only: " + r)
    C.log("built", sets)


def proposal():
    """The row numbers this cabin is built for (BodyKits' meaning: improve\\systems3\\stage\\src\\Shared\\BodyKits.lua's doc)."""
    return {"eye": EYE.round(3).tolist(), "eyePassenger": EYE_P.round(3).tolist(), "old_eye": OLD_EYE.tolist(),
            "yoke": {"at": YOKE["at"].round(3).tolist(), "tilt": YOKE["tilt"]},
            "screen": {"at": SCREEN["at"].round(3).tolist(), "yaw": SCREEN["yaw"], "tilt": SCREEN["tilt"], "width": SCREEN["width"],
                       "stalk": SCREEN["stalk"].round(3).tolist()},
            "wheels": [[list(a), r] for a, r in WHEELS], "arch_rise": round(ARCH - WHEELS[0][1], 4)}


# ---------------------------------------------------------------- the exterior: the cut, the lobes, the canopy frame

def surf_top(tree, x, z, y0=6.0):
    h = tree.ray_cast((x, y0, z), (0, -1, 0))
    return h[0][1] if h[0] is not None else None


def exterior(old, tree, rep):
    meshes = {}
    for r in ("Paint", "Trim", "Accent", "TailLamp", "HeadLamp"):
        m = old[r]
        counts = []
        for s in (-1, 1):
            for RX, RY, RZ in ((R_X, R_Y, R_Z), (R2_X, R2_Y, R2_Z)):
                lo = (min(s * RX[0], s * RX[1]), RY[0], RZ[0])
                hi = (max(s * RX[0], s * RX[1]), RY[1], RZ[1])
                m, c = M.cut_region(m, M.box_planes(lo, hi))
                counts.append(c)
        rep["cut_" + r] = counts
        if any(c["split"] or c["removed_whole"] for c in counts):
            meshes[r] = m
    glass = old["Glass"].copy()
    gb = glass_rear_boundary(old["Glass"])
    # the lobes stand on the body as it is after the cuts
    cut_tree = C.bvh(C.join_parts([C.Part(meshes.get(r, old[r]).V, meshes.get(r, old[r]).F) for r in ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp")]))
    lobes = M.Mesh(np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 3), np.int64), "Glass")
    for s in (-1, 1):
        V, N, F = lobe(cut_tree, s, gb)
        glass.add(V, N, F)
        lobes.add(V, N, F)
    NEWPARTS["Glass"] = lobes
    meshes["Glass"] = glass
    rep["glass_rear_boundary"] = gb.round(4).tolist()
    return meshes


def glass_rear_boundary(g):
    """The canopy glass's open rear edge (z > -0.2): points ordered by x."""
    key = {}
    pid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in g.V])
    pos = np.zeros((len(key), 3))
    for i, k in enumerate(pid):
        pos[k] = g.V[i]
    T = pid[g.F]
    E = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    u, cnt = np.unique(E, axis=0, return_counts=True)
    pts = sorted({int(a) for e in u[cnt == 1] for a in e if pos[a][2] > -0.2}, key=lambda a: pos[a][0])
    return pos[pts]


def edge_y(gb, x):
    """The canopy's rear edge height at x (|x| <= its end), else None."""
    xs, ys = gb[:, 0], gb[:, 1]
    if x < xs.min() or x > xs.max():
        return None
    return float(np.interp(x, xs, ys))


def crest_x(z):
    """The lobe's crest (|x|) along z: straight to Z_FULL, then drawn in toward the tip."""
    return abs(X_CREST) - max(0.0, z - Z_FULL) * 0.30


def foot_x(z):
    return abs(X_FOOT) - max(0.0, z - Z_FULL) * 0.25


def roof(x, z, s):
    """The lobe's designed roof height at (x, z) (s = side): a top falling gently aft, a side facet at 60 degrees from the
    crest, a rear slope at 25 degrees from Z_FULL."""
    a = abs(x)
    zz = min(z, Z_FULL)
    y = float(top_y(zz))
    c = crest_x(z)
    if a > c:
        y -= (a - c) * SIDE_SLOPE
    if z > Z_FULL:
        y -= (z - Z_FULL) * REAR_SLOPE
    return y


def lobe(tree, s, gb):
    """One lobe of glass: the roof over the plan x in [X_FOOT, X_RIM] (side s), z in [Z_FRONT, Z_TIP] where it stands over
    the old deck, plus its front facet from the canopy's rear edge / the sill up to the roof, plus the little panel under the
    visor (x 0.52 .. 0.86) closing the gap between the canopy's edge and the spine. Faces flat, out of the cabin."""
    V, N, F = [], [], []

    def quad(q, out_hint):
        q = [np.asarray(p, float) for p in q]
        n = np.cross(q[1] - q[0], q[3] - q[0]) + np.cross(q[3] - q[2], q[1] - q[2])
        if np.linalg.norm(n) < 1e-10:
            return
        n /= np.linalg.norm(n)
        if n @ out_hint < 0:
            q = q[::-1]; n = -n
        b = len(V)
        V.extend(q); N.extend([n] * 4)
        F.extend([(b, b + 1, b + 2), (b, b + 2, b + 3)])

    zs = np.r_[np.linspace(Z_ROOF0, Z_FULL, 5), np.linspace(Z_FULL, Z_TIP, 4)[1:]]
    xr = s * abs(X_RIM)

    def spine(z):
        """The spine's top along the cut (x = X_RIM): the lobe's inner edge hangs from it."""
        return surf_top(tree, xr - s * 0.003, z) - 0.003

    def cols(z):
        """The section's knots (|x|) at z: the rim, half way to the crest, the crest, the foot."""
        c = crest_x(z)
        return [abs(X_RIM), (abs(X_RIM) + c) / 2, c, foot_x(z)]

    def ry(k, x, z):
        """The roof; its inner edge on the spine, its foot and tip on the old deck (never under it there)."""
        if k == 0:
            return spine(z)
        y = roof(x, z, s)
        if k == 3 or z >= Z_TIP - 1e-6:
            y = max(y, surf_top(tree, x, z) - 0.012)
        return y

    G = np.array([[(s * cols(z)[k], ry(k, s * cols(z)[k], z), z) for z in zs] for k in range(4)])
    xs = [s * v for v in cols(Z_ROOF0)]
    up = np.array((0.0, 1.0, 0.0))
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            quad([G[i, j], G[i + 1, j], G[i + 1, j + 1], G[i, j + 1]], up + np.array((s * 0.5, 0, 0)))
    # the front facet, slanted like a windscreen: from the canopy's rear edge (inside its x) or the old surface just ahead of
    # the cut up to the roof's front row (z Z_ROOF0), along the same x columns
    zg = float(gb[:, 2].mean())

    def foot(x):
        e = edge_y(gb, x)
        if e is not None:
            return np.array((x, e, zg))
        return np.array((x, surf_top(tree, x, R_Z[0] - 0.01) - 0.005, R_Z[0]))
    for i in range(len(xs) - 1):
        quad([foot(xs[i]), foot(xs[i + 1]), G[i + 1, 0], G[i, 0]], np.array((0.0, 0.5, -1.0)))
    # the inner side, in the plane x = X_RIM: between the facet's inner edge and the spine's top, z from the canopy to the
    # roof's front row (a glass triangle: the spine stands over the facet there)
    f0, r0 = foot(xr), G[0, 0]
    zz = np.linspace(zg, Z_ROOF0, 6)
    for za, zb in zip(zz[:-1], zz[1:]):
        ta, tb = (za - zg) / (Z_ROOF0 - zg), (zb - zg) / (Z_ROOF0 - zg)
        la, lb = f0 + (r0 - f0) * ta, f0 + (r0 - f0) * tb
        sa, sb = spine(max(za, R_Z[0] + 0.005)), spine(max(zb, R_Z[0] + 0.005))
        if sa - la[1] > 0.004 or sb - lb[1] > 0.004:
            quad([la, lb, (xr, max(sb, lb[1]), zb), (xr, max(sa, la[1]), za)], np.array((s * 1.0, 0.0, 0.0)))
    # under the visor: x from the rim in to where the canopy's edge meets the spine, between them (facing back)
    xi = [s * v for v in np.linspace(abs(X_RIM), 0.50, 5)]
    for a_, b_ in zip(xi[:-1], xi[1:]):
        ya, yb = edge_y(gb, a_), edge_y(gb, b_)
        if ya is None or yb is None:
            continue
        ta = surf_top(tree, a_, R_Z[0] - 0.01) - 0.004
        tb = surf_top(tree, b_, R_Z[0] - 0.01) - 0.004
        if ta - ya > 0.01 or tb - yb > 0.01:
            quad([(a_, ya, zg), (b_, yb, zg), (b_, max(tb, yb), zg), (a_, max(ta, ya), zg)], np.array((0.0, 0.0, -1.0)))
    return np.array(V), np.array(N), np.array(F)


# ---------------------------------------------------------------- the cabin (Interior) and its dark parts (Trim)

FLOOR_Y = 0.75          # the cabin floor (the underbody is at 0.60)
DOOR_X = 2.55           # the door cards, z from DOOR_Z0 back to the bulkhead
DOOR_Z0 = -3.00
WELL_X = 1.62           # the footwell's sides between the front wheels (z ahead of DOOR_Z0)
WELL_Z = -3.70          # the footwell's front wall
DOOR_TOP = 2.98         # the door cards' top: just under the sill / the deck's outer flat
DOOR_UPPER = 2.40       # the door cards' upper band (dark: the dash's dark wraps round the doors) starts here
BULK_Z = 2.25           # the rear bulkhead (the seat backs' headrests end at z 2.15)
DASH_Z = -1.30          # the dash's rear face; the column comes out of it
DASH_LIP = 2.80         # the dash's top at its lip, rising 0.13 to the canopy's front
DASH_KNEE = 1.80        # the dash face's lower edge (the knees pass under it)
SEAT_ORIGIN = (0.88, 1.12)   # (y, z): where the seat back's front face meets the cushion (the game's seat, the Solara's seat)
CONSOLE_X = 0.30


def visor_lining(tree):
    """A dark lining 0.015 under the canopy brow's two wings (the spine's front plates over the canopy's rear shoulders,
    |x| 0.45 .. 0.86 after the cut): seen from the seat they are the view's header, and their paint undersides read as loose
    grey shards against the sky. One-sided, facing down."""
    out = []
    for s in (-1, 1):
        xs = np.linspace(0.44, 0.86, 6)
        zs = np.linspace(-0.45, -0.03, 7)
        G = np.full((len(xs), len(zs), 3), np.nan)
        for i, a in enumerate(xs):
            for j, z in enumerate(zs):
                h = tree.ray_cast((s * a, 3.55, z), (0, 1, 0), 0.8)
                if h[0] is not None and h[0][1] > 3.65:
                    G[i, j] = (s * a, h[0][1] - 0.015, z)
        Q = []
        for i in range(len(xs) - 1):
            for j in range(len(zs) - 1):
                q = [G[i, j], G[i + 1, j], G[i + 1, j + 1], G[i, j + 1]]
                if all(np.isfinite(p).all() for p in q):
                    Q.append(q)
        if Q:
            out.append(quads_part(Q, (0.0, -1.0, 0.0)))
    return out


def headliner_y(z):
    """The lining under the spine (x +-0.86): just under the spine plate, over the console."""
    return 3.95 - 0.045 * z


def cabin(old, meshes, rep):
    body = C.join_parts([C.Part(old[r].V, old[r].F, k) for k, r in enumerate(("Paint", "Trim", "Accent", "HeadLamp", "TailLamp"))])
    tree = C.bvh(body)
    gfront = glass_front_edge(old["Glass"])
    inner, dark = [], []            # Parts: the cabin colour (Interior), the dark pieces (Trim)
    # the floor, the door cards, the footwell, the bulkhead, the headliner: one-sided panels facing the cabin
    p_in, p_dark = shell_panels(tree)
    inner += p_in
    dark += p_dark
    # the dash (dark: its top, face and lip), the column (dark)
    d_top, d_face = dash(tree, gfront)
    dark += [d_top, d_face]
    dark += column()
    # the seats, the console
    for s in (-1, 1):
        inner.append(seat(s))
    inner += console()
    rep["cabin_parts"] = {"inner": int(sum(len(p.tv) for p in inner)), "dark": int(sum(len(p.tv) for p in dark))}
    rep["headliner_y"] = np.round(HEADLINER["y"], 3).tolist()
    # Interior: every new piece in the cabin colour, white vertex colours (the template's part colour / KitRole shows)
    meshes["Interior"] = finish_mesh(C.join_parts(inner), "Interior")
    # Trim: the old Trim (after the cut) + the canopy's frame bars (from the old Interior, minus the rear arch) + the dark pieces
    trim = meshes.get("Trim") or old["Trim"].copy()
    frame, removed = canopy_frame(old["Interior"])
    rep["canopy_frame"] = {"kept_tris": int(len(frame.F)), "arch_tris_removed": removed}
    trim.add(frame.V, frame.N, frame.F, colour=TRIM_COLOUR)
    dk = C.join_parts(dark)
    V, N, F = flat_vertices(dk)
    trim.add(V, N, F, colour=TRIM_COLOUR)
    meshes["Trim"] = trim
    NEWPARTS["Trim"] = M.Mesh(V, N, np.ones((len(V), 3)), F, "Trim")
    NEWPARTS["Interior"] = meshes["Interior"]


def flat_vertices(p):
    """A Part as triangles with their own vertices and face normals (hard everywhere: each facet one tone)."""
    P = p.co[p.tv]
    n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    return P.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(P) * 3).reshape(-1, 3)


def finish_mesh(part, name):
    """A new mesh (white vertex colours): smooth by angle 35 degrees with the part's hard edges, face-weighted normals."""
    ob = C.finish(C.weld(part, 1e-5), name, smooth_angle=35.0)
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
    V = np.array([v[0] for v in verts]); N = np.array([v[1] for v in verts])
    return M.Mesh(V, N, np.ones((len(V), 3)), np.array(tris), name)


def glass_front_edge(g):
    """The canopy glass's outer boundary ahead of z -3.0 as z_front(x): the front edge (x, z) points sorted by x."""
    key = {}
    pid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in g.V])
    pos = np.zeros((len(key), 3))
    for i, k in enumerate(pid):
        pos[k] = g.V[i]
    T = pid[g.F]
    E = np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), 1)
    u, cnt = np.unique(E, axis=0, return_counts=True)
    pts = [pos[a] for a in {int(a) for e in u[cnt == 1] for a in e} if pos[a][2] < -3.8 and pos[a][1] < 3.1]
    pts.sort(key=lambda p: p[0])
    return np.array(pts)


def quads_part(Q, out_hint, mi=0):
    """Quads [(p0, p1, p2, p3)] as a Part, each turned to face out_hint (a vector, or a function of the quad's centre)."""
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
    sharp = [(i, i + 1) for i in range(0, len(co), 4)] + [(i + 1, i + 2) for i in range(0, len(co), 4)] + \
            [(i + 2, i + 3) for i in range(0, len(co), 4)] + [(i + 3, i) for i in range(0, len(co), 4)]
    return C.Part(np.array(co), np.array(tv), mi, sharp)


def grid_quads(P):
    """A grid of points (n, m, 3) as quads."""
    return [(P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]) for i in range(P.shape[0] - 1) for j in range(P.shape[1] - 1)]


def spine_under(tree, x, z):
    """The lowest surface over the cabin at (x, z) under the spine: the first thing a ray up from y 3.0 meets."""
    h = tree.ray_cast((x, 3.0, z), (0, 1, 0), 2.0)
    return h[0][1] if h[0] is not None else 4.2


def shell_panels(tree):
    """The cabin's walls, one-sided toward the cabin: the floor, the door cards (x +-DOOR_X behind DOOR_Z0), the footwell's
    sides (x +-WELL_X ahead of it) and the step between, the footwell's front wall, the rear bulkhead (also seen from behind,
    through the lobes' rear glass: two-sided), the headliner under the spine and its two edges. -> (cabin colour, dark)."""
    parts, darks = [], []
    # floor
    xs = [-DOOR_X, -WELL_X, -CONSOLE_X, CONSOLE_X, WELL_X, DOOR_X]
    zs = [WELL_Z, DOOR_Z0, DASH_Z, 0.0, BULK_Z]
    Q = []
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            if zs[j] < DOOR_Z0 and (xs[i] < -WELL_X + 1e-6 or xs[i + 1] > WELL_X - 1e-6):
                continue
            Q.append([(xs[i], FLOOR_Y, zs[j]), (xs[i + 1], FLOOR_Y, zs[j]), (xs[i + 1], FLOOR_Y, zs[j + 1]), (xs[i], FLOOR_Y, zs[j + 1])])
    darks.append(quads_part(Q, (0, 1, 0)))
    for s in (-1, 1):
        # door card: from the floor to its top, with a armrest ledge (a shallow step) at 1.75
        zd = [DOOR_Z0, DASH_Z, -0.2, 0.9, BULK_Z]
        Q = []
        for za, zb in zip(zd[:-1], zd[1:]):
            Q.append([(s * DOOR_X, FLOOR_Y, za), (s * DOOR_X, FLOOR_Y, zb), (s * DOOR_X, 1.62, zb), (s * DOOR_X, 1.62, za)])
            Q.append([(s * (DOOR_X - 0.16), 1.62, za), (s * (DOOR_X - 0.16), 1.62, zb), (s * (DOOR_X - 0.16), 1.74, zb), (s * (DOOR_X - 0.16), 1.74, za)])
            Q.append([(s * DOOR_X, 1.62, za), (s * DOOR_X, 1.62, zb), (s * (DOOR_X - 0.16), 1.62, zb), (s * (DOOR_X - 0.16), 1.62, za)])
            Q.append([(s * (DOOR_X - 0.16), 1.74, za), (s * (DOOR_X - 0.16), 1.74, zb), (s * DOOR_X, 1.80, zb), (s * DOOR_X, 1.80, za)])
            Q.append([(s * DOOR_X, 1.80, za), (s * DOOR_X, 1.80, zb), (s * DOOR_X, DOOR_UPPER, zb), (s * DOOR_X, DOOR_UPPER, za)])
        parts.append(quads_part(Q, (-s, 0.0, 0.0)))
        # the door's top in the dash's dark, wrapping round from the dash
        Q = [[(s * DOOR_X, DOOR_UPPER, za), (s * DOOR_X, DOOR_UPPER, zb), (s * DOOR_X, DOOR_TOP, zb), (s * DOOR_X, DOOR_TOP, za)]
             for za, zb in zip(zd[:-1], zd[1:])]
        darks.append(quads_part(Q, (-s, 0.0, 0.0)))
        # the step from the door card in to the footwell's side, and the footwell's side
        Q = [[(s * DOOR_X, FLOOR_Y, DOOR_Z0), (s * WELL_X, FLOOR_Y, DOOR_Z0), (s * WELL_X, DOOR_TOP, DOOR_Z0), (s * DOOR_X, DOOR_TOP, DOOR_Z0)]]
        parts.append(quads_part(Q, (0.0, 0.0, 1.0)))
        Q = [[(s * WELL_X, FLOOR_Y, WELL_Z), (s * WELL_X, FLOOR_Y, DOOR_Z0), (s * WELL_X, DOOR_TOP, DOOR_Z0), (s * WELL_X, DOOR_TOP, WELL_Z)]]
        parts.append(quads_part(Q, (-s, 0.0, 0.0)))
    # the footwell's front wall, up to the dash's underside
    Q = [[(-WELL_X, FLOOR_Y, WELL_Z), (WELL_X, FLOOR_Y, WELL_Z), (WELL_X, 2.70, WELL_Z), (-WELL_X, 2.70, WELL_Z)]]
    parts.append(quads_part(Q, (0.0, 0.0, 1.0)))
    # the headliner under the spine (facing down, dark): 0.02 under whatever is lowest there, sampled
    hx = np.linspace(-abs(X_RIM), abs(X_RIM), 5)
    hz = np.r_[np.linspace(-0.02, 2.15, 6), BULK_Z]
    H = np.array([[(x, spine_under(tree, x * 0.98, min(z, 2.15)) - 0.02, z) for z in hz] for x in hx])
    HEADLINER.clear()
    HEADLINER.update({"x": hx, "z": hz, "y": H[:, :, 1]})
    darks.append(quads_part(grid_quads(H), (0.0, -1.0, 0.0)))
    # the rear bulkhead (cabin colour): up to the roof (the lobes' glass, the headliner); two-sided
    xs = np.linspace(-DOOR_X, DOOR_X, 23)
    top = []
    for x in xs:
        a = abs(x)
        if a <= abs(X_RIM):
            y = float(np.interp(x, hx, H[:, -1, 1]))
        elif a <= abs(X_FOOT):
            y = roof(x, BULK_Z, np.sign(x)) - 0.03
        else:
            y = DOOR_TOP
        top.append(y)
    Q = [[(xs[i], FLOOR_Y, BULK_Z), (xs[i + 1], FLOOR_Y, BULK_Z), (xs[i + 1], top[i + 1], BULK_Z), (xs[i], top[i], BULK_Z)]
         for i in range(len(xs) - 1)]
    parts.append(quads_part(Q, (0.0, 0.0, -1.0)))
    parts.append(quads_part(Q, (0.0, 0.0, 1.0)))
    return parts, darks


HEADLINER = {}


def dash(tree, gfront):
    """The dash: a long low top (dark) from its lip at DASH_Z forward under the canopy to the canopy's front edge, kept 0.04
    under any body surface near its height; its face down to the knees and a rounded lip (cabin colour)."""
    def design(z):
        return DASH_LIP + 0.13 * (DASH_Z - z) / 3.8

    def zfront(x):
        a = abs(x)
        if a > gfront[:, 0].max() or a > abs(gfront[:, 0].min()):
            return -3.95
        return float(np.interp(x, gfront[:, 0], gfront[:, 2])) + 0.02

    def y_at(x, z):
        y = design(z)
        for h in C.all_hits(tree, (x, 4.6, z), (0, -1, 0), 4.2):
            hy = h[1][1]
            if y - 0.08 < hy < y + 0.05:
                y = min(y, hy - 0.04)
        return y
    xs = np.r_[np.linspace(-DOOR_X, -WELL_X, 3), np.linspace(-WELL_X, WELL_X, 15)[1:-1], np.linspace(WELL_X, DOOR_X, 3)]
    rows = []
    for x in xs:
        zf = zfront(x) if abs(x) <= WELL_X + 1e-6 else DOOR_Z0
        zz = np.linspace(DASH_Z, zf, 9)
        rows.append([(x, y_at(x, z), z) for z in zz])
    P = np.array(rows)
    top = quads_part(grid_quads(P), (0.0, 1.0, 0.0))
    # the face: from the knee line up to a lip rolled over to the top's rear edge
    Q = []
    for i in range(len(xs) - 1):
        xa, xb = xs[i], xs[i + 1]
        ya, yb = P[i, 0, 1], P[i + 1, 0, 1]
        Q.append([(xa, DASH_KNEE, DASH_Z + 0.06), (xb, DASH_KNEE, DASH_Z + 0.06), (xb, yb - 0.10, DASH_Z + 0.10), (xa, ya - 0.10, DASH_Z + 0.10)])
        Q.append([(xa, ya - 0.10, DASH_Z + 0.10), (xb, yb - 0.10, DASH_Z + 0.10), (xb, yb, DASH_Z), (xa, ya, DASH_Z)])
        # the face's underside back to the footwell (the knees see it)
        Q.append([(xa, DASH_KNEE, DASH_Z + 0.06), (xb, DASH_KNEE, DASH_Z + 0.06), (xb, DASH_KNEE - 0.06, DASH_Z - 0.35), (xa, DASH_KNEE - 0.06, DASH_Z - 0.35)])
    face = quads_part(Q, lambda c: np.array((0.0, -0.2 if c[1] < DASH_KNEE + 0.01 else 0.3, 1.0)))
    return top, face


def column():
    """The yoke's column stub (dark): from the dash face toward the hub, its shroud at the dash (the game draws the yoke)."""
    hub = YOKE["at"]
    t = math.radians(YOKE["tilt"])
    axis = np.array((0.0, -math.sin(t), -math.cos(t)))       # from the hub into the dash
    d_face = (hub[2] - DASH_Z) / math.cos(t)
    out = []
    for d0, d1, r0, r1, n in ((0.12, d_face + 0.05, 0.06, 0.06, 10), (d_face - 0.22, d_face + 0.05, 0.12, 0.17, 12)):
        p = C.lathe([(0.0, d0), (r0, d0), (r1, d1), (0.0, d1)], n, [0, 0, 0], sharp_rows=(1, 2))
        R = np.array(C.Vector((0, 0, 1)).rotation_difference(C.Vector(axis)).to_matrix())
        out.append(C.Part(p.co @ R.T + hub, p.tv, p.mi, p.sharp))
    return out


RECLINE = math.radians(18.0)


def seat_frame(x, v, w):
    y0, z0 = SEAT_ORIGIN
    return (x, y0 + v * math.cos(RECLINE) - w * math.sin(RECLINE), z0 + v * math.sin(RECLINE) + w * math.cos(RECLINE))


def back_box(x0, x1, v0, v1, w0, w1, r):
    o = C.rrect(x0, x1, v0, v1, r, 1)
    rings = [[seat_frame(u, v, w) for u, v in o] for w in (w0, w1)]
    return C.loft_closed(rings)


def seat(s):
    """A sports seat at x = s * 1.30 (the game's seat): a cushion between two bolsters, a reclined back (18 degrees) with side
    wings and a headrest; closed pieces standing in each other."""
    c = s * C.SEAT_X
    parts = [C.prism(C.rrect(c - 0.58, c + 0.58, -0.40, 1.04, 0.12, 1), 0.70, 0.88, "y"),
             C.prism(C.rrect(c - 0.62, c - 0.42, -0.30, 1.00, 0.08, 1), 0.70, 1.08, "y"),
             C.prism(C.rrect(c + 0.42, c + 0.62, -0.30, 1.00, 0.08, 1), 0.70, 1.08, "y"),
             back_box(c - 0.56, c + 0.56, -0.05, 2.12, 0.0, 0.24, 0.14),
             back_box(c - 0.62, c - 0.40, 0.15, 1.75, -0.16, 0.20, 0.08),
             back_box(c + 0.40, c + 0.62, 0.15, 1.75, -0.16, 0.20, 0.08),
             back_box(c - 0.30, c + 0.30, 2.08, 2.66, 0.02, 0.22, 0.12)]
    # the cushion's plinth down to the floor
    parts.append(C.prism(C.rrect(c - 0.55, c + 0.55, -0.25, 1.0, 0.05, 1), FLOOR_Y - 0.01, 0.71, "y"))
    return C.join_parts(parts)


def console():
    """The centre console between the seats: a low box from the dash face back to the seat backs, its front rising into the
    dash (the screen's stalk goes in there)."""
    body = C.prism(C.rrect(-CONSOLE_X, CONSOLE_X, DASH_Z - 0.05, 1.55, 0.08, 1), FLOOR_Y - 0.01, 1.45, "y")
    # the rise at the front: a wedge from the console's top up to the dash's face
    a, b = 1.45, 2.40
    ring0 = [(x, y, DASH_Z + 0.05) for x, y in ((-CONSOLE_X, FLOOR_Y), (CONSOLE_X, FLOOR_Y), (CONSOLE_X, b), (-CONSOLE_X, b))]
    ring1 = [(x, y, DASH_Z + 0.75) for x, y in ((-CONSOLE_X, FLOOR_Y), (CONSOLE_X, FLOOR_Y), (CONSOLE_X, a), (-CONSOLE_X, a))]
    rise = C.loft_closed([ring0, ring1])
    return [body, rise]


def canopy_frame(interior):
    """The canopy's frame bars: the old Interior's second piece (92 triangles: the ring round the glass, the two bars and the
    crossbar), kept exactly, less its rear arch between the canopy and the lobes (centre x 0.55 .. 1.55 each side, z > -0.15):
    that arch crossed the driver's view."""
    m = interior
    key = {}
    vid = np.array([key.setdefault(tuple(np.round(p, 4)), len(key)) for p in m.V])
    parent = list(range(len(key)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for f in m.F:
        a, b, c = vid[f]
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                parent[ru] = rv
    comp = np.array([find(vid[f[0]]) for f in m.F])
    ids, counts = np.unique(comp, return_counts=True)
    frame_id = ids[np.argsort(-counts)][1]
    sel = comp == frame_id
    cen = m.V[m.F].mean(1)
    arch = sel & (cen[:, 2] > -0.15) & (np.abs(cen[:, 0]) > 0.55) & (np.abs(cen[:, 0]) < 1.55)
    keep = sel & ~arch
    out = M.Mesh(m.V, m.N, m.C, m.F[keep]).compact()
    return out, int(arch.sum())


# ---------------------------------------------------------------- writing

def write_set(meshes, folder, rep):
    os.makedirs(folder, exist_ok=True)
    out = {}
    for r in ROLES:
        dst = os.path.join(folder, r + ".obj")
        if r in meshes:
            info = meshes[r].write(dst, "Solo %s (first-person cabin proposal, improve\\Solo\\model.py)" % r)
            out[r] = dict(info, changed=True)
        else:
            shutil.copyfile(os.path.join(UP, r + ".obj"), dst)
            out[r] = {"changed": False}
        out[r]["sha256"] = C.sha256(dst)
        out[r]["sha256_uploaded"] = C.sha256(os.path.join(UP, r + ".obj"))
    rep["set"] = out
    return {r: (v["changed"], v.get("tris")) for r, v in out.items()}


main()
