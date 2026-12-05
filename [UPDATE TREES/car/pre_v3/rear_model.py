# build/tools/rear_model.py: the Roadster's back end under the light bar, modelled in Blender from the user's references of the real car
# (assets/references/roadster-rear/: reference_sheet.png and rear_daylight_straight.png are the ones to follow). Run it in the connected Blender:
#   exec(compile(open(r"...\build\tools\rear_model.py").read(), "rear_model.py", "exec"), globals())
#   build_rear()    -> the collection "RoadsterRear" (replaces itself), triangle counts
#   views(name)     -> sets the camera: "straight", "three", "chase", "low", "close"
#   export_rear()   -> assets/rear/RearDiffuser.obj, RearPanel.obj, rear_manifest.json (Roblox car frame)
#
# Units: 1 Blender unit = 1 stud. All coordinates below are the CAR's (Visuals / RoadsterGeometry: x across, y up from
# the road, +z = the tail), turned into Blender's frame by B(): Blender (x, -z, y), a rotation, so windings hold.
#
# The depth (user, 2026-11-04: "bottom grill in back needs to cave in, see the shape of the car", "the bottom of the grill shouldnt be
# there", "you seem to have a poor depth perception look at this image closely"; before that, of the corners: "the gap you made is not
# correct and needs to aprear over left and right brake lights"). From the rear 3/4 and exhaust details of the sheet, rearmost first:
#   the panel and plate; the cheeks' tabs on the tail's plane; the pipes' mouths, long tubes coming out of the header; the grill's thin
#   rim BEHIND the panel's lower edge and leaning in further going down (blades' feet are deeper than their tops); the cells' dark back.
#   No tray under the grill: a thin lip, then open air and the road, the posts ending in small feet.
# The corners: the panel stops short of the body's corner. Between its outer edge and the body's side, over each brake light: a black
# slit (RoadsterGeometry: the tail's corners are open). The band's top runs diagonally from the panel's edge out to the body's side, a
# thin red line along it, and comes down to hook inward over the tyre as a rounded tab. Under the panel: black, the reflectors on it, the
# top of the tyre showing above the tab.
#
# Two meshes:
#   RearDiffuser  Metal, white Part.Color, every shade a vertex colour: everything dark. Plain near-black Metal under the sun reads as one
#                 flat black shape, so forms are painted in.
#   RearPanel     the paint's part list: the body-colour facets, and the bands and tabs round the openings, darker by vertex colour, so they
#                 take every paint and the car's finish.
import bpy, json, math, os
from mathutils import Vector

ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
OUT = os.path.join(ROOT, "[UPDATE TREES", "car", "assets")
COLLECTION = "RoadsterRear"

# 2026-11-04 evening, the real car (the stage photo, the rear render with the jets, the first frames of "The Ramp Roadster.mp4"; user: "back of the car needs to be more accurate",
# "back sticks out too much"). The back is a wall: nothing stands behind the tail's top edge, it leans in going down. Top to bottom:
#   the deck's edge; the black band with the red bar; the panel's lit lip, the rearmost thing on it; the panel's face leaning in, a raised centre round the plate; a black line right
#   across; the black side plates, flat on the wall, stopping over the tyres, so the tread stands in the open under them; between them the grill's thin frame, flush with the wall:
#   chamfered shoulders, four rings in a row that hardly stand out of it, a lit ledge, four dark cells, a plain dark panel under them caving in.
# Measured in the render: 128 pixels a stud across its width.
ZT, LEANT, YT = 7.05, 0.18, 3.33  # RoadsterGeometry: ZTAIL, LEANT, the tail's top edge
# x of the body's corner at height y (Geometry.sideX at ZTAIL)
TAIL_X = [(1.25, 3.58), (1.7, 3.6), (2.45, 3.6), (3.33, 3.2)]
# The panel
Y_PANEL_TOP = 3.05  # RoadsterGeometry REAR_OPEN_Y: the black band above it is the body's
Y_LIP = 2.97  # the lit lip's lower edge
PANEL_BOTTOM = 2.28
PANEL_X_TOP, PANEL_X_LIP, PANEL_X_BOTTOM = 3.27, 3.27, 3.25
OFF_LIP_TOP, OFF_BOTTOM, RAISE = -0.05, -0.10, 0.05  # from the wall's plane
OFF_WALL = -0.25  # the black behind the panel
# The grill
Y_TOP = 2.24
# outline, right half, top to bottom
HALF = [(1.93, Y_TOP), (2.30, 1.99), (2.36, 1.93), (2.37, 1.74), (2.37, 0.80), (2.12, 0.38), (0.6, 0.38)]
N_RUN = 5  # the first five points run down the outside: the opening's half width comes from these
RIM = 0.05  # the rim's width
RECESS = -0.06  # the header's back plane, from the rim's face
Y_SEAM, Y_CEIL, Y_FLOOR = 1.74, 1.68, 0.98
ZBACK = 6.32  # the cells' back wall
ZWALL = 6.3  # the grill's outer walls run forward to here
CELL_W = 2.2  # the cells' half width: the posts stand outside it
POST_DEEP = 0.2
RIBS = (-1.13, 0.0, 1.13)
BELLS = (-1.68, -0.56, 0.56, 1.68)
CHIPS = ((-1.95, 1.2), (-0.84, 1.26), (0.84, 1.26), (1.95, 1.2))
TIPS = (-1.38, -0.46, 0.46, 1.38)
TIP_Y = 1.97
TIP_SEG = 14
R_TUBE, R_RIM, R_IN, R_END = 0.15, 0.18, 0.14, 0.11
TIP_OUT = 0.02  # the rings hardly stand out of the frame: no long pipes
BELL_SEG = 8
BLADE_DEPTH = 0.13
# The side plates
PLATE_OFF = -0.015
PLATE_DEPTH = 0.25


def lerp(a, b, t):
    return a + (b - a) * t


def table_at(t, y):
    if y <= t[0][0]:
        i = 0
    elif y >= t[-1][0]:
        i = len(t) - 2
    else:
        i = next(k for k in range(len(t) - 1) if t[k][0] <= y <= t[k + 1][0])
    a, b = t[i], t[i + 1]
    return a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0])


def tail_z(y):
    return ZT - LEANT * (YT - y)


def tail_x(y):
    return table_at(TAIL_X, y)


def F(y):
    """z of the grill's rim at height y: flush with the wall."""
    return tail_z(y)


def rgb(r, g=None, b=None):
    if g is None:
        g, b = r, r
    return (r / 255, g / 255, b / 255)


def grey(k):
    return (k, k, min(1.0, k * 1.01))


def B(p):
    return Vector((p[0], -p[2], p[1]))


def BR(v):
    """Blender -> the Roblox car frame."""
    return (v[0], v[2], -v[1])


class Piece:
    def __init__(self, name):
        self.name = name
        self.co = []
        self.faces = []

    def v(self, co):
        self.co.append(Vector(co))
        return len(self.co) - 1

    def face(self, idx, facing, col, smooth=False):
        n = Vector((0, 0, 0))
        for i in range(len(idx)):
            p, q = self.co[idx[i]], self.co[idx[(i + 1) % len(idx)]]
            n += p.cross(q)
        cols = list(col) if isinstance(col, list) else [col] * len(idx)
        idx = list(idx)
        if n.dot(Vector(facing)) < 0:
            idx.reverse()
            cols.reverse()
        self.faces.append((idx, smooth, cols))

    def flat(self, cos, facing, col):
        self.face([self.v(c) for c in cos], facing, col, False)

    def tris(self):
        return sum(len(f[0]) - 2 for f in self.faces)


def full_outline():
    right = list(HALF)
    left = [(-x, y) for x, y in reversed(HALF)]
    return right + left  # clockwise seen from behind (+x on the viewer's right)


def inset(poly, d):
    out = []
    n = len(poly)
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        a = (p1 - p0).normalized()
        b = (p2 - p1).normalized()
        na = Vector((a.y, -a.x))  # clockwise: inside is on the right
        nb = Vector((b.y, -b.x))
        m = (na + nb)
        k = d / (1 + na.dot(nb))
        q = p1 + m * k
        out.append((q.x, q.y))
    return out


OUTER = full_outline()
E_RING = inset(OUTER, RIM)
E_RIGHT = E_RING[:N_RUN]  # top to bottom, the outside run


def ex(y):
    """Half width of the grill's opening at height y."""
    r = E_RIGHT
    if y >= r[0][1]:
        return r[0][0]
    if y <= r[-1][1]:
        return r[-1][0]
    for a, b in zip(r, r[1:]):
        if a[1] >= y >= b[1] and a[1] > b[1]:
            return a[0] + (b[0] - a[0]) * (a[1] - y) / (a[1] - b[1])
    return r[-1][0]


def loft(pc, outline, ra, rb, sign, zb, ca, cb):
    """A strip round the closed outline between two rings of points. The outline runs clockwise from behind, so its outside is on the left."""
    n = len(ra)
    ia = [pc.v(p) for p in ra]
    ib = [pc.v(p) for p in rb]
    for i in range(n):
        j = (i + 1) % n
        d = Vector(outline[j]) - Vector(outline[i])
        nx, ny = -d.y, d.x
        f = (nx * sign, ny * sign, zb)
        pc.face([ia[i], ia[j], ib[j], ib[i]], f, [ca, ca, cb, cb], False)


def band(pc, y1, y2, z1, z2, ca, cb, facing=(0, 0, 1)):
    """A strip across the opening from y1 (top) down to y2, split where the opening's outline bends. z1, z2: from the rim's face."""
    ys = [y1] + sorted([p[1] for p in E_RIGHT if y2 < p[1] < y1], reverse=True) + [y2]
    for a, b in zip(ys, ys[1:]):
        ka, kb = (y1 - a) / (y1 - y2), (y1 - b) / (y1 - y2)
        za, zb = F(a) + z1 + (z2 - z1) * ka, F(b) + z1 + (z2 - z1) * kb
        ca2 = tuple(ca[i] + (cb[i] - ca[i]) * ka for i in range(3))
        cb2 = tuple(ca[i] + (cb[i] - ca[i]) * kb for i in range(3))
        xa, xb = ex(a) + 0.012, ex(b) + 0.012
        pc.flat([(-xa, a, za), (xa, a, za), (xb, b, zb), (-xb, b, zb)], facing, [ca2, ca2, cb2, cb2])


def make_frame(pc):
    """The grill's thin rim all round, flush with the wall: walls running forward into the car, a lit chamfer, the rim, a dark inner chamfer."""
    ra = [(x, y, ZWALL) for x, y in OUTER]
    rb = [(x, y, F(y) - 0.02) for x, y in OUTER]
    rc = [(x, y, F(y)) for x, y in inset(OUTER, 0.012)]
    rd = [(x, y, F(y)) for x, y in inset(OUTER, RIM - 0.015)]
    re = [(x, y, F(y) - 0.03) for x, y in E_RING]
    loft(pc, OUTER, ra, rb, 1, 0.0, rgb(5, 5, 6), rgb(14, 14, 16))
    loft(pc, OUTER, rb, rc, 1, 1.0, rgb(90, 92, 96), rgb(90, 92, 96))
    loft(pc, OUTER, rc, rd, 0, 1.0, rgb(44, 45, 49), rgb(44, 45, 49))
    loft(pc, OUTER, rd, re, -1, 1.0, rgb(26), rgb(10))


def make_header(pc):
    top = E_RIGHT[0][1] + 0.02
    # a dark back plane the rings sit on, one faint upper slat, the lit ledge under them
    band(pc, top, 2.18, -0.03, RECESS, rgb(26, 27, 30), rgb(14, 15, 17), (0, 0.6, 1))
    band(pc, 2.18, Y_SEAM + 0.03, RECESS, RECESS, rgb(11, 12, 14), rgb(8, 9, 11))
    band(pc, Y_SEAM + 0.03, Y_SEAM, RECESS, -0.015, rgb(112, 114, 118), rgb(112, 114, 118), (0, 1, 0.4))
    band(pc, Y_SEAM, Y_CEIL, -0.015, -0.04, rgb(30, 31, 34), rgb(12, 13, 15))
    # small pale tabs on the ledge under each ring (the video's first frames)
    for x in TIPS:
        pc.flat([(x - 0.13, Y_SEAM + 0.03, F(Y_SEAM) + RECESS + 0.004), (x + 0.13, Y_SEAM + 0.03, F(Y_SEAM) + RECESS + 0.004),
                 (x + 0.1, Y_SEAM + 0.06, F(Y_SEAM) + RECESS + 0.002), (x - 0.1, Y_SEAM + 0.06, F(Y_SEAM) + RECESS + 0.002)], (0, 0.4, 1), rgb(120, 122, 126))


def make_posts(pc):
    """Between the frame and the cells: a thin post each side, a lit slope inward to the cells."""
    x0 = ex(1.2) + 0.012
    zf = lambda y: F(y) - 0.03
    zd = lambda y: F(y) - POST_DEEP
    yt, yb = Y_CEIL, Y_FLOOR
    mid = x0 - 0.05
    for s in (-1, 1):
        pc.flat([(s * x0, yt, zf(yt)), (s * mid, yt, zf(yt)), (s * mid, yb, zf(yb)), (s * x0, yb, zf(yb))], (0, 0, 1), [rgb(52, 53, 57), rgb(52, 53, 57), rgb(36, 37, 41), rgb(36, 37, 41)])
        pc.flat([(s * mid, yt, zf(yt)), (s * CELL_W, yt, zd(yt)), (s * CELL_W, yb, zd(yb)), (s * mid, yb, zf(yb))], (-s, 0, 1), [rgb(92, 94, 98), rgb(62, 64, 68), rgb(36, 37, 41), rgb(58, 60, 64)])


def make_cells(pc):
    w = CELL_W
    zc = F(Y_CEIL) - 0.04
    pc.flat([(-w, Y_CEIL, zc), (w, Y_CEIL, zc), (w, Y_CEIL, ZBACK), (-w, Y_CEIL, ZBACK)], (0, -1, 0), rgb(4))
    # the back wall in the dark
    pc.flat([(-w, Y_CEIL, ZBACK), (w, Y_CEIL, ZBACK), (w, Y_FLOOR, ZBACK), (-w, Y_FLOOR, ZBACK)], (0, 0, 1), [rgb(4), rgb(4), rgb(8), rgb(8)])
    pc.flat([(-w, Y_FLOOR, ZBACK), (w, Y_FLOOR, ZBACK), (w, Y_FLOOR, F(Y_FLOOR) - 0.04), (-w, Y_FLOOR, F(Y_FLOOR) - 0.04)], (0, 1, 0), [rgb(5), rgb(5), rgb(22), rgb(22)])
    for s in (-1, 1):
        pc.flat([(s * w, Y_CEIL, F(Y_CEIL) - POST_DEEP), (s * w, Y_CEIL, ZBACK), (s * w, Y_FLOOR, ZBACK), (s * w, Y_FLOOR, F(Y_FLOOR) - POST_DEEP)], (-s, 0, 0), [rgb(22), rgb(4), rgb(6), rgb(26)])
    # the three thin blades between the cells: a light front edge
    for x in RIBS:
        h = 0.018
        zt, zb = F(Y_CEIL) - 0.05, F(Y_FLOOR) - 0.05
        pc.flat([(x - h, Y_CEIL, zt), (x + h, Y_CEIL, zt), (x + h, Y_FLOOR, zb), (x - h, Y_FLOOR, zb)], (0, 0, 1), rgb(70, 72, 76))
        for s in (-1, 1):
            pc.flat([(x + s * h, Y_CEIL, zt), (x + s * h, Y_CEIL, zt - BLADE_DEPTH), (x + s * h, Y_FLOOR, zb - BLADE_DEPTH), (x + s * h, Y_FLOOR, zb)], (s, 0, 0), [rgb(10), rgb(3), rgb(3), rgb(10)])


def make_lower(pc):
    """Under the cells: a plain dark panel inside the frame, caving in going down, a thin lit edge along its top. Then the car's floor: no tray, nothing sticks out."""
    xt = ex(Y_FLOOR)
    yt = Y_FLOOR
    z = lambda y, k: F(y) - 0.05 - k * (yt - y) / (yt - 0.42)
    pc.flat([(-xt, yt, F(yt) - 0.04), (xt, yt, F(yt) - 0.04), (xt, yt - 0.018, z(yt - 0.018, 0.0)), (-xt, yt - 0.018, z(yt - 0.018, 0.0))], (0, 0.5, 1), rgb(84, 86, 90))
    ring = [p for p in E_RING[:len(HALF)] if p[1] < yt]
    xa = [(xt, yt - 0.018)] + ring
    pts = xa + [(-x, y) for x, y in reversed(xa)]
    cols = [rgb(lerp(7, 20, max(0.0, min(1.0, (y - 0.42) / 0.55)))) for x, y in pts]
    pc.flat([(x, y, z(y, 0.16)) for x, y in pts], (0, 0, 1), cols)
    # its underside, forward to the floor plate (RoadsterGeometry: it stops at z 5.85)
    bx = ring[-2][0]
    pc.flat([(-bx, 0.42, z(0.42, 0.16)), (bx, 0.42, z(0.42, 0.16)), (bx, 0.475, 5.85), (-bx, 0.475, 5.85)], (0, -1, 0.2), rgb(3))


def make_bells(pc):
    cy = 1.33
    for cx in BELLS:
        prof = [(0.25, ZBACK + 0.02, rgb(4)), (0.115, ZBACK + 0.2, rgb(10)), (0.10, ZBACK + 0.2, rgb(30)), (0.03, ZBACK + 0.13, rgb(3))]
        rings = []
        for r, z, c in prof:
            rings.append(([pc.v((cx + r * math.cos(2 * math.pi * k / BELL_SEG), cy + r * math.sin(2 * math.pi * k / BELL_SEG), z))
                           for k in range(BELL_SEG)], c))
        for (ra, ca), (rb, cb) in zip(rings, rings[1:]):
            for k in range(BELL_SEG):
                m = (k + 1) % BELL_SEG
                pc.face([ra[k], ra[m], rb[m], rb[k]], (0, 0, 1), [ca, ca, cb, cb], True)


def make_chips(pc):
    """The small pale pieces beside the domes (the photos): what catches the eye in the dark cells."""
    z = ZBACK + 0.14
    for x, y in CHIPS:
        d = 1 if x > 0 else -1
        pts = [(-0.085, 0.015), (-0.03, 0.07), (0.055, 0.06), (0.1, -0.015), (0.05, -0.065), (-0.06, -0.05)]
        cols = [rgb(44), rgb(56), rgb(52), rgb(36), rgb(26), rgb(30)]
        pc.flat([(x + d * a, y + b, z) for a, b in pts], (0, 0, 1), cols)


def make_tips(pc):
    # black rings (user: "for the exhaust pipes keep them black"): a short tube sunk in the header, a thin lighter edge at the mouth so the round reads against the black, black inside
    outer_back, outer_front = rgb(8, 8, 10), rgb(26, 27, 30)
    face_col = rgb(112, 114, 118)
    in_a, in_b, end = rgb(30, 30, 32), rgb(8, 8, 9), rgb(3, 3, 3)
    ZM = F(TIP_Y) + TIP_OUT
    z_back = F(TIP_Y) + RECESS - 0.02
    z_in = ZM - 0.16
    for x in TIPS:
        def ring(r, z):
            return [pc.v((x + r * math.cos(2 * math.pi * k / TIP_SEG), TIP_Y + r * math.sin(2 * math.pi * k / TIP_SEG), z))
                    for k in range(TIP_SEG)]
        r0 = ring(R_RIM, z_back)
        r1 = ring(R_RIM, ZM)
        r4 = ring(R_RIM, ZM)
        r5 = ring(R_IN, ZM)
        r6 = ring(R_IN, ZM)
        r7 = ring(R_END, z_in)
        for k in range(TIP_SEG):
            m = (k + 1) % TIP_SEG
            a = 2 * math.pi * (k + 0.5) / TIP_SEG
            out = (math.cos(a), math.sin(a), 0)
            pc.face([r0[k], r0[m], r1[m], r1[k]], out, [outer_back, outer_back, outer_front, outer_front], True)
            pc.face([r4[k], r4[m], r5[m], r5[k]], (0, 0, 1), face_col, False)
            pc.face([r6[k], r6[m], r7[m], r7[k]], (-math.cos(a), -math.sin(a), 0.2), [in_a, in_a, in_b, in_b], True)
        pc.flat([(x + R_END * math.cos(2 * math.pi * k / TIP_SEG), TIP_Y + R_END * math.sin(2 * math.pi * k / TIP_SEG), z_in)
                 for k in range(TIP_SEG)], (0, 0, 1), end)


def make_plates(pc):
    """The black plates beside the grill, flat on the wall, stopping over the tyres; a rounded corner runs them down the frame's side. Their lower edges run forward, so they read as solid."""
    outline = [(1.93, PANEL_BOTTOM - 0.008), (tail_x(2.27) - 0.012, PANEL_BOTTOM - 0.008), (tail_x(1.66) - 0.012, 1.66), (2.95, 1.66), (2.72, 1.655), (2.58, 1.6), (2.48, 1.5), (2.41, 1.32), (2.37, 1.32),
               (2.37, 1.74), (2.36, 1.93), (2.30, 1.99), (1.93, Y_TOP)]
    lower = [(tail_x(1.66) - 0.012, 1.66), (2.95, 1.66), (2.72, 1.655), (2.58, 1.6), (2.48, 1.5), (2.41, 1.32), (2.37, 1.32)]
    for s in (-1, 1):
        cols = [rgb(lerp(10, 15, (y - 1.3))) for x, y in outline]
        pc.flat([(s * x, y, tail_z(y) + PLATE_OFF) for x, y in outline], (0, 0, 1), cols)
        for (xa, ya), (xb, yb) in zip(lower, lower[1:]):
            za, zb = tail_z(ya) + PLATE_OFF, tail_z(yb) + PLATE_OFF
            pc.flat([(s * xa, ya, za), (s * xb, yb, zb), (s * xb, yb, zb - PLATE_DEPTH), (s * xa, ya, za - PLATE_DEPTH)], (0, -1, 0), [rgb(14), rgb(14), rgb(3), rgb(3)])


def make_cavity(pc):
    """What you see through the openings: black. A mesh shows one side only, so without these you'd look out through the body's skin."""
    # the black behind the panel, right across and out to the body's corners: the dark wedge between the panel's end and the side's rear edge, over the brake lights
    x0 = tail_x(Y_PANEL_TOP) - 0.005
    x1 = tail_x(2.45) - 0.005
    pts = [(-x0, Y_PANEL_TOP), (x0, Y_PANEL_TOP), (x1, 2.45), (x1, PANEL_BOTTOM - 0.01), (-x1, PANEL_BOTTOM - 0.01), (-x1, 2.45)]
    pc.flat([(x, y, tail_z(y) + OFF_WALL) for x, y in pts], (0, 0, 1), rgb(4, 4, 5))
    # the strip from the panel's bottom to the frame's top, between the plates
    pc.flat([(-1.94, PANEL_BOTTOM, tail_z(PANEL_BOTTOM) + PLATE_OFF), (1.94, PANEL_BOTTOM, tail_z(PANEL_BOTTOM) + PLATE_OFF), (1.94, Y_TOP, tail_z(Y_TOP) + PLATE_OFF), (-1.94, Y_TOP, tail_z(Y_TOP) + PLATE_OFF)], (0, 0, 1), rgb(6, 6, 8))
    for s in (-1, 1):
        # the inside of the body's skin behind the tyre
        ya, yb = 1.66, 1.25
        xa, xb = tail_x(ya) - 0.03, tail_x(yb) - 0.03
        pc.flat([(s * xa, ya, tail_z(ya) - 0.01), (s * xa, ya, 6.3), (s * xb, yb, 6.3), (s * xb, yb, tail_z(yb) - 0.01)], (-s, 0, 0), rgb(4))
        # the wall in the gap between the panel's end and the side, closing it at the bottom
        pc.flat([(s * PANEL_X_BOTTOM, PANEL_BOTTOM, tail_z(PANEL_BOTTOM) + OFF_BOTTOM), (s * x1, PANEL_BOTTOM - 0.01, tail_z(PANEL_BOTTOM) + PLATE_OFF), (s * x1, PANEL_BOTTOM - 0.01, tail_z(PANEL_BOTTOM) + OFF_WALL), (s * PANEL_X_BOTTOM, PANEL_BOTTOM, tail_z(PANEL_BOTTOM) + OFF_WALL)], (0, 1, 0), rgb(10))
    # the two small lamps over the plate, either side of the camera (the video's first frames)
    for x in (-0.36, 0.36):
        y0, y1 = 2.915, 2.885
        pc.flat([(x - 0.07, y0, tail_z(y0) + panel_off(y0) + 0.006), (x + 0.07, y0, tail_z(y0) + panel_off(y0) + 0.006), (x + 0.07, y1, tail_z(y1) + panel_off(y1) + 0.006), (x - 0.07, y1, tail_z(y1) + panel_off(y1) + 0.006)], (0, 0, 1), rgb(235, 238, 242))


# ---- the paint's part list ---------------------------------------------------------------------------------------
def panel_off(y):
    """The panel's face from the wall's plane at height y: flush at the lip's lower edge, leaning in going down."""
    return OFF_BOTTOM * (Y_LIP - y) / (Y_LIP - PANEL_BOTTOM)


def make_panel(pc):
    """Hard flat facets in the paint's colour, darker toward the lower corners by vertex colour. It stands inside the wall's plane, stops short of the body's corner: the dark wedge."""
    def P(x, y, off=None):
        return (x, y, tail_z(y) + (panel_off(y) if off is None else off))
    center, mid, up_out, low_out = grey(1.0), grey(0.86), grey(0.72), grey(0.42)
    lip = grey(0.2)
    xt, xl, xb = PANEL_X_TOP, PANEL_X_LIP, PANEL_X_BOTTOM
    # the lit lip under the black band: it tilts up to the sky
    pc.flat([P(-xt, Y_PANEL_TOP, OFF_LIP_TOP), P(xt, Y_PANEL_TOP, OFF_LIP_TOP), P(xl, Y_LIP), P(-xl, Y_LIP)], (0, 0.6, 1), center)
    # the raised centre's foot and top: the plate stands on it
    bt, bb = (1.55, 2.76), (2.05, PANEL_BOTTOM)
    pt, pb = (1.38, 2.7), (1.72, PANEL_BOTTOM)
    # above it, across the car
    pc.flat([P(-xl, Y_LIP), P(xl, Y_LIP), P(bt[0], bt[1]), P(-bt[0], bt[1])], (0, 0.1, 1), [up_out, up_out, center, center])
    for s in (-1, 1):
        # the wing beside it, out to the wedge, its lower edge straight
        pc.flat([P(s * bt[0], bt[1]), P(s * xl, Y_LIP), P(s * xb, PANEL_BOTTOM), P(s * bb[0], bb[1])], (0, 0, 1), [center, up_out, low_out, mid])
        # its outer wall running forward: you see it in the wedge
        pc.flat([P(s * xt, Y_PANEL_TOP, OFF_LIP_TOP), P(s * xl, Y_LIP), P(s * xb, PANEL_BOTTOM), P(s * xb, PANEL_BOTTOM, OFF_WALL), P(s * xt, Y_PANEL_TOP, OFF_WALL)], (s, 0, 0.3), [grey(0.3), grey(0.3), grey(0.14), grey(0.03), grey(0.03)])
        # the lip under the straight edge, forward to the black: the line under the panel
        pc.flat([P(s * bb[0], PANEL_BOTTOM), P(s * xb, PANEL_BOTTOM), P(s * xb, PANEL_BOTTOM - 0.008, OFF_WALL), P(s * bb[0], PANEL_BOTTOM - 0.008, OFF_WALL)], (0, -1, 0.2), lip)
        # the raised centre's slanted side, and the lip's corner under it
        pc.flat([P(s * bt[0], bt[1]), P(s * bb[0], bb[1]), P(s * pb[0], pb[1], panel_off(pb[1]) + RAISE), P(s * pt[0], pt[1], panel_off(pt[1]) + RAISE)], (s, 0, 1), grey(0.82))
        pc.flat([P(s * pb[0], PANEL_BOTTOM, panel_off(PANEL_BOTTOM) + RAISE), P(s * bb[0], PANEL_BOTTOM), P(s * bb[0], PANEL_BOTTOM - 0.008, OFF_WALL), P(s * pb[0], PANEL_BOTTOM - 0.008, OFF_WALL)], (0, -1, 0.2), lip)
        # the thin bright edge of the body's side, from the bar's end down to the side's lower corner (the rear render's white lines)
        fin = [(tail_x(3.33), 3.33), (tail_x(2.45), 2.45), (tail_x(2.45) - 0.05, 2.45), (tail_x(3.33) - 0.04, 3.33)]
        pc.flat([(s * x, y, tail_z(y) + 0.006) for x, y in fin], (0, 0, 1), grey(0.92))
    # its top slope and flat face, and the lip under it
    r = RAISE
    pc.flat([P(-bt[0], bt[1]), P(bt[0], bt[1]), P(pt[0], pt[1], panel_off(pt[1]) + r), P(-pt[0], pt[1], panel_off(pt[1]) + r)], (0, 1, 1), center)
    pc.flat([P(-pt[0], pt[1], panel_off(pt[1]) + r), P(pt[0], pt[1], panel_off(pt[1]) + r), P(pb[0], pb[1], panel_off(pb[1]) + r), P(-pb[0], pb[1], panel_off(pb[1]) + r)], (0, 0, 1), center)
    pc.flat([P(-pb[0], PANEL_BOTTOM, panel_off(PANEL_BOTTOM) + r), P(pb[0], PANEL_BOTTOM, panel_off(PANEL_BOTTOM) + r), P(pb[0], PANEL_BOTTOM - 0.008, OFF_WALL), P(-pb[0], PANEL_BOTTOM - 0.008, OFF_WALL)], (0, -1, 0.2), grey(0.28))


# ---- the nose --------------------------------------------------------------------------------------------------------
NOSE_Y = 1.74  # RoadsterGeometry: the hood's front edge
Z_NOSE = -8.0
def nose_z(x, y, back=0.0):
    """z of the nose's section at (x, y): RoadsterGeometry's endWarp at ZNOSE, plus how far it lies back."""
    return Z_NOSE + 0.08 * min(1.0, abs(x) / 2.2) ** 4 + 0.26 * max(0.0, NOSE_Y - y) + back


def nose_x(y):
    """x of the silver corner's edge at height y (RoadsterGeometry: the hood's corner to D at ZNOSE)."""
    return 2.2 + 0.18 * (NOSE_Y - y) / 0.76


def make_mouth(pc):
    """The black under the light bar, with the sheet's depth: a smooth band leaning back, the intake set deep behind it, a lip, the thin splitter jutting out with kinks at its
    corners. The silver corners stand proud of all of it (RoadsterGeometry: the cap's recess). Metal, white Part.Color, the shades are vertex colours, as the back's."""
    def back(y):  # the cap's recess at y
        return 0.32 * max(0.0, min(1.0, (NOSE_Y - 0.12 - y) / 0.6))
    def S(x, y, off=0.0):
        return (x, y, nose_z(x, y, back(y) + off))
    y_band, y_in_top, y_in_bot, y_lip = 1.60, 1.34, 0.84, 0.70
    def e(y, m=0.075):
        return nose_x(y) * 0.97 - m + 0.04
    # the band under the light bar: a lit hairline, then a smooth dark face
    for y0, y1, c0, c1, off in ((y_band, y_band - 0.02, rgb(150, 153, 158), rgb(110, 112, 118), -0.012), (y_band - 0.02, y_in_top, rgb(92, 94, 100), rgb(52, 54, 58), -0.012)):
        xs = [-e(y0), -1.2, 0.0, 1.2, e(y0)]
        xb = [-e(y1), -1.2, 0.0, 1.2, e(y1)]
        for a in range(4):
            pc.flat([S(xs[a], y0, off), S(xs[a + 1], y0, off), S(xb[a + 1], y1, off), S(xb[a], y1, off)], (0, 0.3, -1), [c0, c0, c1, c1])
    # the intake: dark, set deep; a lip of light along its top edge, walls down its sides, three faint slats on its back
    deep = 0.34
    xt, xb = e(y_in_top), e(y_in_bot)
    pc.flat([S(-xt, y_in_top, -0.012), S(xt, y_in_top, -0.012), S(xt - 0.02, y_in_top - 0.01, deep), S(-xt + 0.02, y_in_top - 0.01, deep)], (0, -1, -0.3), rgb(6))
    pc.flat([S(-xt, y_in_top - 0.01, deep), S(xt, y_in_top - 0.01, deep), S(xb, y_in_bot, deep), S(-xb, y_in_bot, deep)], (0, 0, -1), [rgb(4), rgb(4), rgb(9), rgb(9)])
    for s in (-1, 1):
        pc.flat([S(s * xt, y_in_top, -0.012), S(s * xb, y_in_bot, -0.012), S(s * xb, y_in_bot, deep), S(s * xt, y_in_top - 0.01, deep)], (-s, 0, -0.2), [rgb(30), rgb(14), rgb(6), rgb(6)])
    for y in (1.2, 1.07, 0.94):
        h = 0.012
        xa, xc = e(y) - 0.02, e(y - h) - 0.02
        pc.flat([S(-xa, y, deep - 0.03), S(xa, y, deep - 0.03), S(xc, y - h, deep - 0.03), S(-xc, y - h, deep - 0.03)], (0, 0.3, -1), rgb(70, 71, 75))
    # the lip under the intake, down to the splitter
    pc.flat([S(-xb, y_in_bot, deep), S(xb, y_in_bot, deep), S(xb, y_in_bot, -0.012), S(-xb, y_in_bot, -0.012)], (0, 1, -0.2), rgb(26))
    xl = e(y_lip)
    pc.flat([S(-xb, y_in_bot, -0.012), S(xb, y_in_bot, -0.012), S(xl, y_lip, -0.012), S(-xl, y_lip, -0.012)], (0, 0, -1), [rgb(18), rgb(18), rgb(11), rgb(11)])
    # the splitter: right half outline in plan, front edge first (x, y, z); inner edge back along the body
    fr = [(0.0, 0.63, -8.05), (2.2, 0.63, -8.01), (2.6, 0.5, -7.66), (3.2, 0.42, -6.62)]
    bk = [(0.0, 0.63, -7.45), (2.3, 0.63, -7.45), (2.6, 0.5, -7.4), (2.95, 0.42, -6.62)]
    t = 0.055
    for s in (-1, 1):
        def m(p, dy=0.0):
            return (s * p[0], p[1] + dy, p[2])
        for a in range(3):
            pc.flat([m(fr[a]), m(fr[a + 1]), m(bk[a + 1]), m(bk[a])], (0, 1, 0), [rgb(14), rgb(14), rgb(5), rgb(5)])
            # the front edge catches the light: the sheet's thin bright line along the splitter
            pc.flat([m(fr[a]), m(fr[a + 1]), m(fr[a + 1], -t), m(fr[a], -t)], (0, 0, -1), rgb(84, 86, 90))
            pc.flat([m(fr[a], -t), m(fr[a + 1], -t), m(bk[a + 1], -t), m(bk[a], -t)], (0, -1, 0), rgb(5))


def build_front():
    col = collection(COLLECTION + "Front")
    pc = Piece("FrontMouth")
    make_mouth(pc)
    to_object(pc, col, preview_material("RearPreview", None, 0.85, 0.42))
    return pc.tris()


def export_front():
    os.makedirs(OUT, exist_ok=True)
    return export_one("FrontMouth", COLLECTION + "Front")


def preview_material(name, base, metal, rough, use_vcol=True):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    if use_vcol:
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        nt.links.new(attr.outputs[0], bs.inputs["Base Color"])
    else:
        bs.inputs["Base Color"].default_value = (base[0], base[1], base[2], 1)
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = rough
    nt.links.new(bs.outputs[0], out.inputs["Surface"])
    return m


def collection(name):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    for ob in list(col.objects):
        me = ob.data
        bpy.data.objects.remove(ob)
        if me and getattr(me, "users", 1) == 0 and isinstance(me, bpy.types.Mesh):
            bpy.data.meshes.remove(me)
    return col


def to_object(pc, col, mat):
    me = bpy.data.meshes.new(pc.name)
    me.from_pydata([tuple(B(c)) for c in pc.co], [], [f[0] for f in pc.faces])
    me.update()
    colors = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for pi, poly in enumerate(me.polygons):
        f = pc.faces[pi]
        poly.use_smooth = f[1]
        for k in range(poly.loop_total):
            c = f[2][k]
            colors.data[poly.loop_start + k].color_srgb = (c[0], c[1], c[2], 1.0)
    me.materials.append(mat)
    ob = bpy.data.objects.new(pc.name, me)
    col.objects.link(ob)
    return ob


def build_rear():
    col = collection(COLLECTION)
    pc = Piece("RearDiffuser")
    counts = {}
    for maker in (make_frame, make_header, make_posts, make_cells, make_lower, make_bells, make_chips, make_tips, make_cavity, make_plates):
        before = pc.tris()
        maker(pc)
        counts[maker.__name__] = pc.tris() - before
    to_object(pc, col, preview_material("RearPreview", None, 0.85, 0.42))
    counts["total"] = pc.tris()
    panel = Piece("RearPanel")
    for maker in (make_panel,):
        before = panel.tris()
        maker(panel)
        counts[maker.__name__] = panel.tris() - before
    to_object(panel, col, preview_material("RearPanelPreview", None, 0.45, 0.45))
    counts["panel"] = panel.tris()
    return counts


def views(name):
    cam = bpy.data.objects.get("RearCam")
    if cam is None:
        cam = bpy.data.objects.new("RearCam", bpy.data.cameras.new("RearCam"))
        bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    spots = {
        "straight": ((0, 1.7, 26), (0, 1.55, 7), 85),
        "three": ((-8.5, 2.6, 19), (0.2, 1.5, 6.6), 70),
        "chase": ((0, 6.6, 22), (0, 2.0, 5), 45),
        "low": ((3.2, 1.3, 11), (0.5, 1.25, 7.4), 40),
        "close": ((0, 1.5, 15), (0, 1.35, 7), 85),
    }
    p, t, lens = spots[name]
    cam.data.lens = lens
    cam.data.clip_end = 500
    eye, tgt = B(p), B(t)
    d = (tgt - eye).normalized()
    cam.location = eye
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return name


def export_rear():
    os.makedirs(OUT, exist_ok=True)
    manifest = {}
    for name in ("RearDiffuser", "RearPanel"):
        manifest[name] = export_one(name)
    with open(os.path.join(OUT, "rear_manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
    return manifest


def export_one(name, col_name=COLLECTION):
    ob = bpy.data.collections[col_name].objects[name]
    me = ob.data
    me.calc_loop_triangles()
    cn = me.corner_normals
    colors = me.color_attributes["Col"]
    tris = []
    for lt in me.loop_triangles:
        corners = []
        for li in lt.loops:
            vi = me.loops[li].vertex_index
            c = colors.data[li].color_srgb
            corners.append((BR(me.vertices[vi].co), BR(cn[li].vector), (c[0], c[1], c[2])))
        tris.append(corners)
    mn = [min(c[0][i] for t in tris for c in t) for i in range(3)]
    mx = [max(c[0][i] for t in tris for c in t) for i in range(3)]
    centre = [(mn[i] + mx[i]) / 2 for i in range(3)]
    size = [mx[i] - mn[i] for i in range(3)]
    verts, index, faces = [], {}, []
    for t in tris:
        f = []
        for p, n, c in t:
            q = [p[i] - centre[i] for i in range(3)]
            key = (round(q[0], 5), round(q[1], 5), round(q[2], 5), round(n[0], 4), round(n[1], 4), round(n[2], 4),
                   round(c[0], 4), round(c[1], 4), round(c[2], 4))
            i = index.get(key)
            if i is None:
                i = len(verts)
                index[key] = i
                verts.append(key)
            f.append(i + 1)
        faces.append(f)
    lines = ["# NC rear mesh %s (build/tools/rear_model.py)" % name,
             "# center %.6f %.6f %.6f" % tuple(centre),
             "# size %.6f %.6f %.6f" % tuple(size),
             "# tris %d verts %d" % (len(faces), len(verts))]
    for k in verts:
        lines.append("v %.5f %.5f %.5f %.4f %.4f %.4f" % (k[0], k[1], k[2], k[6], k[7], k[8]))
    for k in verts:
        lines.append("vn %.4f %.4f %.4f" % (k[3], k[4], k[5]))
    for k in verts:
        lines.append("vt 0.5 0.5")
    for f in faces:
        lines.append("f %d/%d/%d %d/%d/%d %d/%d/%d" % (f[0], f[0], f[0], f[1], f[1], f[1], f[2], f[2], f[2]))
    with open(os.path.join(OUT, name + ".obj"), "w", encoding="ascii", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")
    return {"center": centre, "size": size, "tris": len(faces), "verts": len(verts)}
