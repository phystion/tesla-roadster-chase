"""The Lambro Cyclone's first-person cabin (phase 1: files only).

blender --background --factory-startup --python model.py

Reads the uploaded meshes (upload\\Cyclone\\*.obj) and builds, in the game frame (wheels on y 0, -Z the nose, +X right):
  Interior   the cabin pieces in the player's CABIN colour (KitRole Interior): seats, door cards, the armrest
  CabinTrim  the dark cabin pieces (no KitRole, Color (30, 31, 35), Detail): floor, firewall, kick panels, dash, column stub,
             console, rear lower bulkhead, headliner, window sills, A-pillar liners
  Glass      the uploaded glass without its inner sheet: the outer sheet and the slab's edge faces kept exactly (every kept
             triangle is an uploaded one), the inner sheet 0.18 behind the outer dropped, so Transparency 0.3 reads as 0.3
             (two sheets at 0.3 pass 0.09)
Every cabin panel is placed by rays on the real body, 0.03 .. 0.05 inside the inner skin it covers, so it cannot stand
outside the body (checks.py proves it). Paint, Trim, HeadLamp, TailLamp, Rim, Tyre are copied byte for byte.
Writes ..\\export\\<Role>.obj, ..\\export\\report.json, ..\\export\\row.json (the proposed row numbers; screen from checks.py).
"""
import hashlib
import json
import math
import os
import shutil
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402
import geom as G  # noqa: E402

# ---------------------------------------------------------------- the variant (A: the cabin under today's painted roof;
# B: the roof over the cabin turned into dark glass, its own role GlassRoof): CYC_VARIANT=A|B, B's eye CYC_EYE="x,y,z"
VARIANT = os.environ.get("CYC_VARIANT", "A").upper()
ROADSTER_EYE_TO_HUB = np.array((0.0, -0.85, -1.41))   # the Roadster's own eye (-1.3, 3.45, 1.05) to its yoke hub (-1.3, 2.6, -0.36)

# ---------------------------------------------------------------- the design's numbers (game frame, studs)
SEAT_X = cyc.SEAT_X
if VARIANT == "B":
    EYE = np.array([float(v) for v in os.environ.get("CYC_EYE", "-1.30,3.45,1.05").split(",")])
    YOKE_HUB = EYE + ROADSTER_EYE_TO_HUB                  # framed exactly as the Roadster's yoke in its own first person
else:
    EYE = np.array((-1.30, 3.22, 0.85))      # 0.31 under the headliner over it; the seated head's face (head centre z 1.12)
    YOKE_HUB = np.array((-1.30, 2.40, -0.60))  # the eye-to-hub offset (0, -0.82, -1.45) = the Roadster's own (0, -0.85, -1.41)
YOKE_TILT_DEG = 20.0
YOKE_TILT = math.radians(YOKE_TILT_DEG)
YOKE_AXIS = np.array((0.0, -math.sin(YOKE_TILT), -math.cos(YOKE_TILT)))   # from the hub into the dash
FLOOR_Y = 0.75            # the game's cabin floor (BRIEF_COMMON)
FIRE_Z = -3.0             # the footwells' front (the front tyres reach z -3.45 at rest)
LIP_Z = -1.32             # the dash's rear face (the yoke's swept disc reaches z -1.27 at its top)
LIP_Y = 2.60              # the dash's top at its lip, between the A-pillars
DASH_FALL = 0.03          # the dash top falls this much per stud forward
KNEE_Y = 2.22             # the dash's rear face turns back here into the knee panel
KNEE_BACK = 0.10          # ... which leans back this much toward the floor
DASH_UNDER_Y = 1.80       # the dash's underside over the footwells (the seated knees reach about 1.5)
INSET = 0.04              # panels stand this far inside the skin they cover
SLAB = 0.03               # the closing panels (floor, firewall, kick panels, lower bulkhead) are slabs this thick, so no
                          # ray through the body's own gaps (under the sills, the wheel wells) passes on into the cabin

roles = cyc.load_roles()
bv = cyc.role_bvhs({r: m for r, m in roles.items() if r in cyc.BODY_ROLES})


# ---------------------------------------------------------------- 1. the glass's outer sheet
def cabin_axis(c):
    """The cabin's middle line point opposite c (x 0, y 2.5, z held to the cabin's length)."""
    return np.array((0.0, 2.5, min(max(c[2], -3.5), 1.6)))


def glass_outer():
    """The glass without its inner sheet: a face is dropped only when it looks into the cabin (its normal within 60 degrees
    of the way to the cabin's middle line) AND none of 9 rays from its centre (its normal and 8 tilted 35 degrees round
    it) gets 40 studs out past the whole body. Kept: the outer sheet and the slab's edge faces (they close the seams
    between the outer sheet and the body's frames, and were seen from outside before)."""
    from mathutils import Vector
    V, N, F, C, centre, size = roles["Glass"]
    n, _ = G.tri_normals(V, F)
    cen = V[F].mean(1)
    gb = cyc.bvh_of([(V, F)])
    middle = np.array((0.0, 2.7, -1.2))             # the cabin's middle
    keep = np.ones(len(F), bool)
    for t in range(len(F)):
        h = gb.ray_cast(Vector(cen[t] - n[t] * 0.002), Vector(-n[t]), 0.35)
        if h[0] is None:
            continue                                # no partner across: an edge face of the slab (kept)
        partner = np.array(h[0])
        if np.linalg.norm(cen[t] - middle) < np.linalg.norm(partner - middle):
            keep[t] = False                         # the nearer of the pair: the inner sheet
    for t in range(len(F)):
        if keep[t]:
            continue
        d0 = n[t]
        u = np.cross(d0, (0, 1, 0) if abs(d0[1]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        w = np.cross(d0, u)
        dirs = [d0] + [math.cos(math.radians(35)) * d0 + math.sin(math.radians(35)) * (math.cos(a) * u + math.sin(a) * w)
                       for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
        o = cen[t] + d0 * 0.003
        for d in dirs:
            if cyc.first_hit(bv, o, d, 40.0) is None:
                keep[t] = True
                break
    return keep


KEEP = glass_outer()                     # (on today's whole body in both variants: B's Glass is A's)
GV, GN, GF, GC, _, _ = roles["Glass"]
GFo = GF[KEEP]

# ---------------------------------------------------------------- 1b. variant B: the roof panel becomes glass (roof.py)
P0 = roles["Paint"]                      # today's Paint, kept for the seals' sampling and the proofs
ROOF = None
if VARIANT == "B":
    import roof as RF
    from mathutils import Vector

    # a face's part inside the panel is the outside surface when, from points spread over it, some ray in its own half of
    # the sky (not looking down more than 0.25) gets 60 studs out past today's whole body (glass included: what is seen
    # only through the windscreen stays out of the glass roof)
    blk = cyc.bvh_of([(roles[r][0], roles[r][2]) for r in cyc.BODY_ROLES])
    exposure, witness, wall_clip = {}, {}, {}

    def seen_dir(p, n, dirs):
        # (a ray counts when it gets out from two starts, 0.001 and 0.003 off the face: a start that happens to lie on
        # another face's plane, as where a wall's top edge touches the next panel, proves nothing)
        for d in dirs:
            if all(blk.ray_cast(Vector(p + n * off), Vector(d), 60.0)[0] is None for off in (0.001, 0.003)):
                return d
        return None

    WALL_MARGIN = 0.04            # a wall's glass reaches this far under its lowest point seen from outside

    def outer_fn(t, poly, n):
        dirs = RF.hemisphere_dirs(n)
        if abs(n[1]) >= 0.5:      # skins: seen anywhere -> the whole piece is glass
            for tri_pts, _ in RF.fan(poly):                 # the pieces as exported
                for p in RF.sample_points(np.array(tri_pts)):
                    d = seen_dir(p, n, dirs)
                    if d is not None:
                        exposure[int(t)] = True
                        witness[int(t)] = [np.round(p, 7).tolist(), np.round(d, 7).tolist()]   # checks.py re-traces it
                        return True
            exposure[int(t)] = False
            return False
        # walls between the panels: glass only from WALL_MARGIN under the lowest point of them seen from outside (the lip
        # of a step); the rest of the wall hangs under the glass, unseen, and is dropped
        low, wit = None, None
        for p in RF.sample_points(poly) + RF.grid_points(poly):
            if low is not None and p[1] >= low:
                continue
            d = seen_dir(p, n, dirs)
            if d is not None:
                low, wit = float(p[1]), (p, d)
        if low is None:
            exposure[int(t)] = False
            return False
        exposure[int(t)] = True
        witness[int(t)] = [np.round(wit[0], 7).tolist(), np.round(wit[1], 7).tolist()]
        ys = [float(p[1]) for p, _ in poly]
        y_clip = low - WALL_MARGIN
        if y_clip <= min(ys) + 1e-4:
            return True
        wall_clip[int(t)] = round(y_clip, 6)
        return y_clip

    ROOF = RF.cut_paint(P0[0], P0[1], P0[2], outer_fn)
    pts = np.array([t[0] for t in ROOF["paint"]]).reshape(-1, 3)
    nrm = np.array([t[1] for t in ROOF["paint"]]).reshape(-1, 3)
    Fb = np.arange(len(pts)).reshape(-1, 3)
    roles["Paint"] = (pts, nrm, Fb, np.ones_like(pts), P0[4], P0[5])
    bv["Paint"] = cyc.bvh_of([(pts, Fb)])
    RV = np.array([t[0] for t in ROOF["glass"]]).reshape(-1, 3)
    RN = np.array([t[1] for t in ROOF["glass"]]).reshape(-1, 3)
    RF_ = np.arange(len(RV)).reshape(-1, 3)
    bv_roof = cyc.bvh_of([(RV, RF_)])

samp = {"Paint": bv["Paint"], "Trim": bv["Trim"], "GlassOuter": cyc.bvh_of([(GV, GFo)])}
if VARIANT == "B":
    samp["GlassRoof"] = bv_roof
opaque = {"Paint": bv["Paint"], "Trim": bv["Trim"]}
gl_only = {"GlassOuter": samp["GlassOuter"]}


def hit(o, d, which=samp, dist=30.0):
    return cyc.first_hit(which, o, d, dist)


# ---------------------------------------------------------------- 2. sampling the cavity
def side_x(y, z, s, which=opaque):
    """|x| of the first skin met going out from the middle line at (y, z) on side s (-1 left, +1 right); None = none within
    3.3 (a window opening)."""
    h = hit((0.0, y, z), (s, 0, 0), which, 3.3)
    return None if h is None else abs(float(h[2][0]))


def up_y(x, z, y0=2.0, which=samp):
    h = hit((x, y0, z), (0, 1, 0), which, 3.0)
    return (None, None) if h is None else (float(h[2][1]), h[1])


def bulk_z(x, y):
    """The rear bulkhead's z at (x, y) (from the seats' plane going back); None = not met within 2 studs."""
    h = hit((x, y, 0.6), (0, 0, 1), opaque, 2.0)
    return None if h is None else float(h[2][2])


def tyre_clear(P):
    """The least distance from points P to the game's tyres (radius 1.0482, half width 0.50) at rest, steered +-30 degrees
    (fronts) and raised to the row's arch (1.14)."""
    best = 9.0
    for k, (x, y, z) in cyc.WHEELS.items():
        for rise in (0.0, 1.14 - cyc.WHEEL_R):
            for a in ((-30, -15, 0, 15, 30) if k[0] == "F" else (0,)):
                q = np.asarray(P, float) - np.array((x, y + rise, z))
                ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
                q = np.c_[q[:, 0] * ca + q[:, 2] * sa, q[:, 1], -q[:, 0] * sa + q[:, 2] * ca]
                d = np.c_[np.abs(q[:, 0]) - 0.50, np.hypot(q[:, 1], q[:, 2]) - cyc.WHEEL_R]
                s = np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)
                best = min(best, float(s.min()))
    return best


def side_glass_low(z, s):
    """The side glass's lower edge at this z: (|x|, y) of its outer sheet's lowest point seen from outside."""
    best = None
    for y in np.arange(2.2, 3.4, 0.01):
        h = hit((s * 9.0, y, z), (-s, 0, 0))
        if h is not None and h[1] == "GlassOuter":
            best = (abs(float(h[2][0])), float(y))
            break
    return best


# ---------------------------------------------------------------- 3. the pieces
pieces = {"Interior": [], "CabinTrim": []}
notes = {}


def add(role, V, F, name):
    pieces[role].append((np.asarray(V, float), np.asarray(F, int), name))


def both_sides(role, V, F, name):
    add(role, V, F, name + "_L")
    add(role, *G.mirror_x(V, F), name + "_R")


# 3a. floor: from the firewall to the rear lower bulkhead, between the kick panels / door cards, facing up
zs_floor = [FIRE_Z, -2.5, -1.95, -1.0, 0.0, 1.0, 1.36]
rows = []
for z in zs_floor:
    # the floor's edge 0.01 inside the skin just over the floor (no gap for the eye to look down into); the kick panels and
    # door cards come down past it
    xs = [side_x(y, z, -1) for y in (0.76, 0.80)]
    x = min(v for v in xs if v is not None) - 0.01
    if z < -1.95:          # in the footwells: tucked 0.005 under the kick panels, never out into the wheel wells' space (the
        x = min(x, side_x(1.0, z, -1) - INSET + 0.005)   # side ray at y 0.8 passes under the wheel well's wall to the sill)
    rows.append([(-x, FLOOR_Y, z), (x, FLOOR_Y, z)])
V, F = G.grid_surface(np.array(rows))
V, F = G.orient_toward(V, F, lambda c: (0, 1, 0))
add("CabinTrim", *G.thicken(V, F, SLAB), "floor")
notes["floor_half_width_by_z"] = {str(z): round(r[1][0], 3) for z, r in zip(zs_floor, rows)}

# 3b. firewall at FIRE_Z from the floor to the dash's underside, facing back
xf = min(side_x(y, FIRE_Z, -1) for y in (0.9, 1.3, 1.7)) - INSET + SLAB      # reaching behind the kick panels' slabs
V, F = G.grid_surface(np.array([[(-xf, FLOOR_Y - 0.02, FIRE_Z), (xf, FLOOR_Y - 0.02, FIRE_Z)],
                                [(-xf, DASH_UNDER_Y + 0.02, FIRE_Z), (xf, DASH_UNDER_Y + 0.02, FIRE_Z)]]))
V, F = G.orient_toward(V, F, lambda c: (0, 0, 1))
add("CabinTrim", *G.thicken(V, F, SLAB), "firewall")
notes["firewall_half_width"] = round(xf, 3)

# 3c. kick panels: the footwells' sides from the firewall back to the door cards, floor to dash underside, facing in
kz = [FIRE_Z, -2.5, -1.95]
grid = []
for y in (FLOOR_Y - 0.02, 1.25, DASH_UNDER_Y + 0.02):
    # (the wheel well's wall from y 0.9 up; under it the side ray would run out to the sill: the panel stays straight)
    grid.append([(-(side_x(min(max(y, 1.0), 1.75), z, -1) - INSET), y, z) for z in kz])
V, F = G.grid_surface(np.array(grid))
V, F = G.orient_toward(V, F, lambda c: (1, 0, 0))
both_sides("CabinTrim", *G.thicken(V, F, SLAB), "kick")

# 3d. door cards (cabin colour) from z -1.95 back to the bulkhead, the floor to 0.05 under the side glass's lower edge
#     (the window's frame), facing in; then a dark sill from the card's top edge out to the glass's lower edge
CORNER_Z = 1.40          # the rear corners' closing slabs (3d2) stand here; the door cards end just in front of them
dz = [-1.95, -1.1, -0.25, 0.6, CORNER_Z - 0.02]
low = {z: side_glass_low(z, -1) for z in dz}
levels = [FLOOR_Y - 0.02, 1.05, 1.35, 1.62, 1.90]
grid, sill_in, sill_out = [], [], []
for k in range(len(levels) + 2):
    row = []
    for z in dz:
        top = low[z][1] - 0.05
        y = levels[k] if k < len(levels) else (min(2.30, top - 0.12) if k == len(levels) else top)
        x = side_x(max(y, 0.78), z, -1)
        row.append((-(x - INSET), y, z))
    grid.append(row)
for z, p in zip(dz, grid[-1]):
    sill_in.append(p)
    gx, gy = low[z]
    sill_out.append((-(gx - 0.004), gy - 0.004, z))
V, F = G.grid_surface(np.array(grid))
V, F = G.orient_toward(V, F, lambda c: (1, 0, 0))
both_sides("Interior", V, F, "door_card")
V, F = G.grid_surface(np.array([sill_in, sill_out]))
V, F = G.orient_toward(V, F, lambda c: (0.45, 0.89, 0))
both_sides("CabinTrim", V, F, "sill")
notes["side_glass_low_by_z"] = {str(z): [round(v, 3) for v in low[z]] for z in dz}

# 3d2. the rear corners: the body's own bulkhead covers only |x| < 2.1; beside it an open duct runs back between the engine
#      bay's wall (x 2.12) and the side skin (x 2.7 .. 2.87), its paint seen from both seats. A dark slab at z 1.40 closes
#      it, from 1.60 (over the lower bulkhead panel's top) to the side window's lower edge, the bulkhead's edge to the skin.
gxc, gyc = side_glass_low(CORNER_Z, -1)
rows = []
for y in (1.60, 2.05, 2.45, gyc - 0.004):
    xo = side_x(min(y, gyc - 0.03), CORNER_Z, -1)
    xo = (xo - 0.01) if y < gyc - 0.01 else (gxc - 0.004)
    rows.append([(-1.88, y, CORNER_Z), (-xo, y, CORNER_Z)])     # (the body's bulkhead reaches x 1.9 .. 2.1 behind it)
V, F = G.grid_surface(np.array(rows))
V, F = G.orient_toward(V, F, lambda c: (0, 0, -1))
both_sides("CabinTrim", *G.thicken(V, F, SLAB), "rear_corner")
notes["rear_corner"] = {"z": CORNER_Z, "rows": [[round(v, 3) for v in r[1]] for r in rows]}

# 3e. the dash: a closed solid lofted across x from sections in the (y, z) plane
#     section: the lip -> deck points forward -> its front edge right under the windscreen's base -> down 0.14 -> the
#     sloped underside back to the firewall's top -> the underside -> the knee panel's foot -> the knee crease
ws_base = {}
for x in np.arange(-2.6, 2.61, 0.05):
    found = None
    for z in np.arange(-5.4, -2.0, 0.01):
        h = hit((x, 9.0, z), (0, -1, 0))
        if h is not None and h[1] == "GlassOuter":
            found = (z, float(h[2][1]))
            break
    ws_base[round(float(x), 2)] = found


def base_at(x):
    for k in (round(round(x / 0.05) * 0.05, 2), round(math.copysign(2.4, x), 2)):
        if ws_base.get(k):
            return ws_base[k]


xcols = [-2.45, -2.1, -1.7, -1.3, -0.85, -0.4, 0.0, 0.4, 0.85, 1.3, 1.7, 2.1, 2.45]
deck_z = [LIP_Z, -2.0, -2.8, -3.6]
sections = []
lip_top = []
for x in xcols:
    zb_, yb_ = base_at(x)
    zf, yf = zb_ + 0.015, yb_ - 0.02
    sec = []
    for z in deck_z + [zf]:
        if z != zf and z <= zf + 0.10:
            z = zf + 0.10 + 0.01 * deck_z.index(z)
        y = LIP_Y - DASH_FALL * (LIP_Z - z) if z != zf else yf
        ax = abs(x)
        if ax > 1.9:                       # the ends fall to meet the door tops under the belt line
            y -= (ax - 1.9) / 0.55 * 0.16
        yu, ru = up_y(x, z, 1.9)
        if yu is not None:
            y = min(y, yu - 0.04)
        sec.append([x, y, z])
    sec.append([x, yf - 0.14, zf])
    sec.append([x, DASH_UNDER_Y, FIRE_Z])
    sec.append([x, DASH_UNDER_Y, LIP_Z + KNEE_BACK])
    sec.append([x, KNEE_Y, LIP_Z])
    sections.append(sec)
    lip_top.append(sec[0][1])
lens = {len(s) for s in sections}
assert len(lens) == 1, ("dash sections differ in length", lens)
S = np.array(sections, float)
# the end columns meet the side skins (door top, pillar base or the side glass's outer sheet) 0.03 inside them at every
# point, so no slit is left beside the dash's ends; the next columns in are held at least 0.12 inside the ends
for i in (0, len(xcols) - 1):
    s = -1 if xcols[i] < 0 else 1
    for k in range(S.shape[1]):
        y, z = S[i, k, 1], S[i, k, 2]
        xs = side_x(y, z, s, samp)
        if xs is not None:
            S[i, k, 0] = s * (xs - 0.03)
        # never into the game's tyres (rest, steered, raised): pull the point in until 0.10 clear
        for _ in range(40):
            if tyre_clear(S[i, k][None, :]) >= 0.10:
                break
            S[i, k, 0] -= s * 0.02
    j = 1 if i == 0 else len(xcols) - 2
    for k in range(S.shape[1]):
        if abs(S[j, k, 0]) > abs(S[i, k, 0]) - 0.12:
            S[j, k, 0] = s * (abs(S[i, k, 0]) - 0.12)
V, F = G.loft(S)
add("CabinTrim", V, F, "dash")
notes["dash"] = {"lip_z": LIP_Z, "lip_top_y_max": round(max(lip_top), 3), "front_edge_by_x": {str(x): [round(v, 3) for v in base_at(x)] for x in xcols}}

# 3f. the steering column stub along the yoke's axis: from 0.13 behind the hub into the dash face
t_face = (abs(LIP_Z) - abs(YOKE_HUB[2])) / math.cos(YOKE_TILT)
V, F = G.lathe([(0.065, 0.13), (0.065, 0.48), (0.14, 0.50), (0.19, t_face + 0.04)], 10, YOKE_HUB, YOKE_AXIS)
add("CabinTrim", V, F, "column")
notes["column"] = {"enters_dash_at_t": round(t_face, 3)}

# 3g. the console: the stack under the dash, the tunnel between the seats; the armrest on it (cabin colour)
V, F = G.prism(G.chamfer_rect(-0.36, 0.36, FLOOR_Y - 0.02, DASH_UNDER_Y + 0.02, 0.06), FIRE_Z + 0.02, LIP_Z + KNEE_BACK - 0.01, "z")
add("CabinTrim", V, F, "console_stack")
V, F = G.prism(G.chamfer_rect(-0.30, 0.30, FLOOR_Y - 0.02, 1.30, 0.07), LIP_Z + KNEE_BACK - 0.02, 1.34, "z")
add("CabinTrim", V, F, "console_tunnel")
V, F = G.prism(G.rrect(-0.27, 0.27, 0.30, 1.32, 0.08, 1), 1.29, 1.44, "y")
add("Interior", V, F, "armrest")

# 3h. the rear lower bulkhead (under the body's own sloped bulkhead, which starts about y 1.4), facing forward
xb = min(side_x(y, 1.36, -1) for y in (0.85, 1.2, 1.55)) - INSET
zb = min(bulk_z(x, 1.62) or 1.40 for x in (-2.0, -1.3, 0.0, 1.3, 2.0)) - 0.02
V, F = G.grid_surface(np.array([[(-xb, FLOOR_Y, zb), (xb, FLOOR_Y, zb)], [(-xb, 1.66, zb), (xb, 1.66, zb)]]))
V, F = G.orient_toward(V, F, lambda c: (0, 0, -1))
add("CabinTrim", *G.thicken(V, F, SLAB), "bulkhead_low")
notes["bulkhead_low"] = {"z": round(zb, 3), "half_width": round(xb, 3)}


# 3i. the seats (cabin colour): a low cushion; the back as a bucket hugging the body's bulkhead (no room for a seat back
#     of its own: the bulkhead stands where a seat back's front face would be): a centre pad and two wings; a headrest
def zb_at(x, y):
    z = bulk_z(x, y)
    return (zb + 0.02) if (z is None or y < 1.62) else min(z, 2.2)


def back_loft(x0, x1, levels, front, rear, r):
    """A loft along y of rounded rings hugging the bulkhead: at each level (y, front depth, half-width scale)."""
    rings = []
    for y, fd, sc in levels:
        xm, hw = (x0 + x1) / 2, (x1 - x0) / 2 * sc
        zmid = min(zb_at(x, y) for x in (xm - hw, xm, xm + hw))
        o = G.rrect(xm - hw, xm + hw, zmid - fd, zmid - rear, r, 1)
        rings.append([(u, y, v) for u, v in o])
    return G.loft(rings)


def seat(c):
    out = []
    out.append(G.prism(G.rrect(c - 0.58, c + 0.58, -0.42, zb - 0.05, 0.12, 1), FLOOR_Y - 0.02, 0.88, "y"))
    out.append(back_loft(c - 0.44, c + 0.44, [(0.86, 0.12, 1.0), (1.70, 0.12, 1.0), (2.68, 0.12, 0.92)], None, 0.02, 0.06))
    for x0, x1 in ((c - 0.62, c - 0.36), (c + 0.36, c + 0.62)):
        out.append(back_loft(x0, x1, [(0.86, 0.30, 1.0), (1.85, 0.30, 1.0), (2.45, 0.14, 0.8)], None, 0.02, 0.05))
    out.append(back_loft(c - 0.30, c + 0.30, [(2.74, 0.15, 1.0), (3.12, 0.15, 0.94)], None, 0.02, 0.07))
    return out


for k, (V, F) in enumerate(seat(-SEAT_X)):
    both_sides("Interior", V, F, "seat%d" % k)


# 3j. the headliner (dark): under the roof's inner skin from the header to the bulkhead, 0.025 below it, facing down
def roof_edge(z, s):
    last = 0.0
    for x in np.arange(0.0, 2.6, 0.02):
        y, r = up_y(s * x, z, 2.6)
        if y is not None and r in ("Paint", "Trim"):
            last = x
        else:
            break
    return last


def header_z(x):
    """The most forward z at which the roof's opaque inner skin is still over (x, z), searched forward from z -1.0."""
    last = None
    for z in np.arange(-1.0, -2.6, -0.02):
        y, r = up_y(x, z, 2.6)
        if y is not None and r in ("Paint", "Trim"):
            last = z
        elif last is not None:
            break
    return last if last is not None else -1.0


lz = [None, -1.3, -0.6, 0.1, 0.8, 1.35, "back"]


def roof_back_z(x):
    """The last z (going back from 1.4) at which the roof's paint is met straight up from y 3.30 while that point is still
    in front of the leaning bulkhead (its top meets the roof near z 1.9, y 3.4). (B: from just behind the glass roof's
    back edge, on the paint alone.)"""
    z0 = 1.4 if VARIANT == "A" else RF.Z_CUT + 0.005
    last = z0
    for z in np.arange(z0, 2.3, 0.02):
        behind = hit((x, 3.30, z), (0, 0, -1), opaque, 0.25)
        if behind is not None and behind[1] == "Trim":
            break
        y, r = up_y(x, z, 3.30) if VARIANT == "A" else up_y(x, z, 3.30, opaque)
        if y is not None and r == "Paint":
            last = z
        else:
            break
    return last
xs_frac = np.linspace(-1, 1, 9)
grid = []
xe_front = min(roof_edge(-1.3, -1), roof_edge(-1.3, 1)) - 0.04
if VARIANT == "A":
    for i, z in enumerate(lz):
        row = []
        for f in xs_frac:
            if z is None:                     # the header row: each column at its own header (the header curves back in the middle)
                x = f * xe_front
                zz = header_z(x) + 0.03
            elif z == "back":                 # the back row: each column where its roof meets the bulkhead
                x = grid[-1][len(row)][0]
                zz = roof_back_z(x) - 0.02
            else:
                zz = z
                x = f * (min(roof_edge(zz, -1), roof_edge(zz, 1)) - 0.04)
            y, r = up_y(x, zz, 3.30 if z == "back" else 2.6)
            if r == "Trim" and grid:                  # the sloping bulkhead met before the roof: stay at the row before's height
                y = grid[-1][len(row)][1] + 0.025
            row.append((x, y - 0.025, zz))
        grid.append(row)
else:
    # B: no headliner under the glass; only under the roof's painted rear part, from 0.01 in front of the panel's back edge
    # (its edge tucks under the rear seal's foot) to where the roof meets the bulkhead, in four rows that follow the skin
    z_f = RF.Z_CUT - 0.01
    xs_b = [f * (min(roof_edge(RF.Z_CUT + 0.03, -1), roof_edge(RF.Z_CUT + 0.03, 1)) - 0.04) for f in xs_frac]
    zb = [max(roof_back_z(x) - 0.02, z_f + 0.06) for x in xs_b]
    for k in range(4):
        row = []
        for j, x in enumerate(xs_b):
            zz = z_f + (zb[j] - z_f) * k / 3
            y, r = up_y(x, max(zz, RF.Z_CUT + 0.005), 3.30 if k == 3 else 2.6, opaque)
            if y is None or r != "Paint":
                y = grid[-1][j][1] + 0.025 if grid else RF.Y_MIN + 0.2
            row.append((x, y - 0.025, zz))
        grid.append(row)
V, F = G.grid_surface(np.array(grid))
V, F = G.orient_toward(V, F, lambda c: (0, -1, 0))
add("CabinTrim", V, F, "headliner" if VARIANT == "A" else "rear_headliner")
notes["headliner_front_edge"] = [[round(p[0], 3), round(p[1], 3), round(p[2], 3)] for p in grid[0]]

# 3j2. variant B: dark seals on the cut faces (the rails' inner faces at x +-X_CUT and the painted rear part's front face at
#      z Z_CUT): each of today's roof shells the cut opened is closed by its own section on that plane (roof.section_seals),
#      facing the panel (a glass roof's black frame seen through the glass; the rails' inner faces from the seats)
if VARIANT == "B":
    seals = RF.section_seals(P0[0], P0[2])
    for name, (T, info) in seals.items():
        if len(T):
            add("CabinTrim", T.reshape(-1, 3), np.arange(len(T) * 3).reshape(-1, 3), name)
    notes["seals"] = {name: info for name, (T, info) in seals.items()}
    # the panel's floor plane (y = Y_MIN) must open nothing: no kept paint corner lies on it inside the panel's plan
    notes["kept_corners_on_the_floor_plane"] = int(sum(
        1 for tri, _, _ in ROOF["paint"] for p in tri
        if abs(p[1] - RF.Y_MIN) < 1e-6 and abs(p[0]) <= RF.X_CUT + 1e-6 and p[2] <= RF.Z_CUT + 1e-6))
    notes["exposure"] = {"parents_cut": len(exposure), "seen_from_outside": int(sum(exposure.values())),
                         "walls_cut_at_their_lip": len(wall_clip)}
    # (the rails' own inner skin stays as it is: the inner liner below copies it dark, as everywhere else in the cabin)


# 3k. the inner liner: whatever of the body's own paint is still seen from the seats inside the cabin (the A-pillars' inner
#     faces, the window frames, the header's corners): every Paint face met first (front side, as Roblox draws) by rays from
#     both eyes over the whole free look (yaw +-150, pitch -45 .. +35), with no glass crossed before it, is copied 0.02
#     toward the cabin (vertices moved along their averaged normals, so the copy stays one closed sheet) as dark trim.
import vis  # noqa: E402

PV, PN, PF, _, _, _ = roles["Paint"]


GLASS_ROLES = ("GlassOuter", "GlassRoof") if VARIANT == "B" else ("GlassOuter",)


def layers_now():
    L = {r: (bv[r], roles[r][0], roles[r][2]) for r in ("Paint", "Trim", "HeadLamp", "TailLamp")}
    L["GlassOuter"] = (samp["GlassOuter"], GV, GFo)
    if VARIANT == "B":
        L["GlassRoof"] = (bv_roof, RV, RF_)
    for role in ("Interior", "CabinTrim"):
        V, F = G.join([(v, f) for v, f, _ in pieces[role]])
        L[role] = (cyc.bvh_of([(V, F)]), V, F)
    return L


def liner_faces(L, eyes, step=2.0):
    """Paint faces seen from the eyes inside the cabin: met first (front side), no glass crossed before them, inside the
    cabin's box (|x| <= 2.95, y 1.0 .. 3.8, z -5.0 .. 2.2), above the front wheels' zone (y >= 2.3 where z < -2.9), and
    facing the cabin's middle line (so no outer skin is ever copied)."""
    seen = set()
    dirs = vis.sphere_dirs((-150, 150), (-45, 35), step)
    PVn, PFn = roles["Paint"][0], roles["Paint"][2]
    pn, _ = G.tri_normals(PVn, PFn)
    for e in eyes:
        for d in dirs:
            h, cross = vis.trace(L, e, d, 60.0, pass_roles=GLASS_ROLES, record=GLASS_ROLES)
            if h is not None and h[0] == "Paint" and not cross:
                seen.add(int(h[2]))
    keep = []
    for t in sorted(seen):
        P = PVn[PFn[t]]
        c = P.mean(0)
        if not (np.all(np.abs(P[:, 0]) <= 2.95) and np.all(P[:, 1] >= 0.9) and np.all(P[:, 1] <= 3.9)
                and np.all(P[:, 2] >= -5.0) and np.all(P[:, 2] <= 2.6)):
            continue
        if pn[t] @ (cabin_axis(c) - c) <= 0.0:
            continue
        if c[1] > 3.0 and pn[t][1] > 0.30:       # a face looking up near the roof: its copy would rise toward the outer skin
            continue
        if VARIANT == "B" and c[1] > 3.3 and pn[t][1] > 0.10:   # (B: under the rails the skin is near: keep copies down)
            continue
        if c[2] < -1.9 and c[1] < DASH_UNDER_Y + 0.05:   # the footwells' front corners: the kick panels cover them, and
            continue                                       # a copy there is seen from outside through the wheel wells
        if c[1] > 3.3 and c[2] > 1.4 and abs(c[0]) < 1.75:   # the roof's join with the engine cover (a seam above, seen
            continue                                          # from outside at x -1.41): the headliner's back row covers it
        if tyre_clear(P) < 0.10:
            continue
        keep.append(t)
    notes["inner_liner_seen_faces"] = len(seen)
    return keep


EYES = [EYE + np.array(j) for j in ((0, 0, 0), (0.08, 0, 0), (-0.08, 0, 0), (0, 0, 0.08), (0, 0, -0.08), (0, 0.06, 0),
                                    (0, -0.06, 0), (0.06, 0.04, 0.06))]
EYES += [e * np.array((-1, 1, 1)) for e in EYES]
L = layers_now()
idx = liner_faces(L, EYES, 1.25)
if idx:
    F = PF[idx]
    w = cyc.weld_ids(PV)
    n, a = G.tri_normals(PV, F)
    acc = np.zeros((int(w.max()) + 1, 3))
    for t, tri in enumerate(F):
        for v in tri:
            acc[w[v]] += n[t] * a[t]
    vn = acc / np.maximum(np.linalg.norm(acc, axis=1), 1e-12)[:, None]
    V = PV + vn[w] * 0.02
    used = np.unique(F)
    remap = -np.ones(len(PV), int)
    remap[used] = np.arange(len(used))
    add("CabinTrim", V[used], remap[F], "inner_liner")
notes["inner_liner_faces"] = len(idx)

# ---------------------------------------------------------------- 4. join, normals, export
EXP = os.environ.get("CYC_EXPORT_OUT") or (cyc.EXPORT if VARIANT == "A" else os.path.join(cyc.CAR, "export_B"))
os.makedirs(EXP, exist_ok=True)


def write_obj(path, V, F, label, cn=None):
    """The uploader's form: '# center' / '# size', positions relative to the centre, white colours, one 'vn' per vertex."""
    V, F = np.asarray(V, float), np.asarray(F, int)
    if cn is None:
        cn = G.corner_normals(V, F)
    verts, index, tris = [], {}, []
    for t, tri in enumerate(F):
        ids = []
        for k, vi in enumerate(tri):
            n = cn[t * 3 + k]
            key = (tuple(np.round(V[vi], 5)), tuple(np.round(n / max(np.linalg.norm(n), 1e-12), 4)))
            if key not in index:
                index[key] = len(verts) + 1
                verts.append(key)
            ids.append(index[key])
        tris.append(ids)
    P = np.array([v[0] for v in verts])
    lo, hi = P.min(0), P.max(0)
    c, s = (lo + hi) / 2, hi - lo
    with open(path, "w", newline="\n") as f:
        f.write("# Cyclone %s (improve, first-person cabin): game frame (+Y up, nose -Z, +X right), studs; positions relative to the centre\n" % label)
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*c, *s))
        for p, n in verts:
            f.write("v %.5f %.5f %.5f 1.0000 1.0000 1.0000\n" % tuple(np.array(p) - c))
        for p, n in verts:
            f.write("vn %.4f %.4f %.4f\n" % n)
        for a, b, d in tris:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, d, d, d))
    return {"tris": len(tris), "verts": len(verts), "center": c.round(4).tolist(), "size": s.round(4).tolist()}


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


report = {"roles": {}, "notes": notes}
for role in ("Interior", "CabinTrim"):
    V, F = G.join([(v, f) for v, f, _ in pieces[role]])
    V, F = G.weld(V, F, 1e-6)
    q = G.quality(V, F)
    info = write_obj(os.path.join(EXP, role + ".obj"), V, F, role)
    info.update(quality=q, pieces=[(n, int(len(f))) for v, f, n in pieces[role]])
    report["roles"][role] = info

gcn = GN[GF[KEEP]].reshape(-1, 3)
info = write_obj(os.path.join(EXP, "Glass.obj"), GV, GFo, "Glass (the uploaded glass without its inner sheet)", cn=gcn)
info["kept_faces"] = int(KEEP.sum())
info["dropped_faces"] = int((~KEEP).sum())
report["roles"]["Glass"] = info

copied = ("Paint", "Trim", "HeadLamp", "TailLamp", "Rim", "Tyre") if VARIANT == "A" else ("Trim", "HeadLamp", "TailLamp", "Rim", "Tyre")
for role in copied:
    src = os.path.join(cyc.UPLOAD, role + ".obj")
    dst = os.path.join(EXP, role + ".obj")
    shutil.copyfile(src, dst)
    report["roles"][role] = {"tris": int(len(roles[role][2])), "copied_from_upload": True}

if VARIANT == "B":
    # Paint without the roof panel (whole uploaded triangles + the rails' / rear part's pieces), the panel as GlassRoof
    for role, key, label in (("Paint", "paint", "Paint (today's paint without the roof panel over the cabin)"),
                             ("GlassRoof", "glass", "GlassRoof (today's roof skin over the cabin, as glass)")):
        tris = ROOF[key]
        V = np.array([t[0] for t in tris]).reshape(-1, 3)
        cn = np.array([t[1] for t in tris]).reshape(-1, 3)
        info = write_obj(os.path.join(EXP, role + ".obj"), V, np.arange(len(V)).reshape(-1, 3), label, cn=cn)
        report["roles"][role] = info
    report["roof"] = {"X_CUT": RF.X_CUT, "Z_CUT": RF.Z_CUT, "Y_MIN": RF.Y_MIN, "paint_whole": len(ROOF["whole"]),
                      "paint_pieces": len(ROOF["paint"]) - len(ROOF["whole"]), "glass_roof_pieces": len(ROOF["glass"]),
                      "dropped_pieces": len(ROOF["dropped"]),
                      "parents_cut": len({t[2] for t in ROOF["glass"] + ROOF["dropped"]})}
    with open(os.path.join(EXP, "roof_split.json"), "w") as f:
        json.dump({"paint_parent": [int(t[2]) for t in ROOF["paint"]], "glass_parent": [int(t[2]) for t in ROOF["glass"]],
                   "dropped_parent": [int(t[2]) for t in ROOF["dropped"]], "whole": [int(t) for t in ROOF["whole"]],
                   "dropped": [[np.round(t[0], 6).tolist(), int(t[2])] for t in ROOF["dropped"]],
                   "glass_witness": {str(k): v for k, v in witness.items()},
                   "wall_clip_y": {str(k): v for k, v in wall_clip.items()}}, f)

for role, r in report["roles"].items():
    p = os.path.join(EXP, role + ".obj")
    r["sha256"] = sha(p)
    up = os.path.join(cyc.UPLOAD, role + ".obj")
    r["upload_sha256"] = sha(up) if os.path.exists(up) else None
    r["changed"] = r["upload_sha256"] != r["sha256"]
    r["new_role"] = r["upload_sha256"] is None
    if VARIANT == "B":
        pa = os.path.join(cyc.EXPORT, role + ".obj")
        r["same_as_variant_A"] = os.path.exists(pa) and sha(pa) == r["sha256"]

body = ("Paint", "Trim", "Glass", "HeadLamp", "TailLamp", "Interior", "CabinTrim") + (("GlassRoof",) if VARIANT == "B" else ())
report["tris_body"] = int(sum(report["roles"][r]["tris"] for r in body))
report["tris_with_uploaded_wheel_meshes"] = report["tris_body"] + report["roles"]["Rim"]["tris"] + report["roles"]["Tyre"]["tris"]
with open(os.path.join(EXP, "report.json"), "w") as f:
    json.dump(report, f, indent=1)

# the row's numbers this model was built for (checks.py adds the screen and the proofs)
rowp = os.path.join(EXP, "row.json")
rw = json.load(open(rowp)) if os.path.exists(rowp) else {}
rw.update({"eye": EYE.round(3).tolist(), "eyePassenger": [-EYE[0], EYE[1], EYE[2]],
           "yoke": {"at": YOKE_HUB.round(3).tolist(), "tilt": YOKE_TILT_DEG},
           "dash": {"lip_z": LIP_Z, "lip_y": LIP_Y, "knee_y": KNEE_Y, "under_y": DASH_UNDER_Y, "fire_z": FIRE_Z}})
if VARIANT == "B":
    rw["variant"] = "B"
    rw["glassRoof"] = {"transparency": 0.2, "x_cut": RF.X_CUT, "z_cut": RF.Z_CUT}
with open(rowp, "w") as f:
    json.dump(rw, f, indent=1)

print("[model] roles:", {r: (v["tris"], "changed" if v["changed"] else "same") for r, v in report["roles"].items()})
print("[model] body tris", report["tris_body"], "with the uploaded Rim + Tyre", report["tris_with_uploaded_wheel_meshes"])
print("[model] notes", json.dumps(notes)[:1500])
for role in ("Interior", "CabinTrim"):
    print("[model]", role, report["roles"][role]["quality"], report["roles"][role]["pieces"])
