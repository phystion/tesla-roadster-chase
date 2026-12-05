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

# 2026-11-04, the new body (user: "add 1:1 rounding, car shape and depth in that image", "make back and car sharp like referenced model"): the tail is
# narrower and stands further forward. Read off the sheet and the daylight photo, with the camera's perspective taken out. Depth, rearmost first: the panel's
# lip and the red bar stand proud of the silver corners; the panel's face leaning in going down; the pipes' mouths; the hooks on the tail's plane; the grill's
# rim behind all of them; the black wall under the panel; the cells' back.
# The tail's plane (RoadsterGeometry: ZTAIL at y 3.33, LEANT 0.25): z at height y; x of the body's corner at height y (Geometry.sideX at ZTAIL)
TAIL = [(0.6, 6.8175), (3.33, 7.5)]
TAIL_X = [(1.05, 3.62), (1.7, 3.74), (2.78, 3.12), (3.33, 2.92)]
# The panel's outer edge: all but straight, just inside the body's corner
PANEL_X0, PANEL_Y0, PANEL_X1, PANEL_Y1 = 2.88, 2.08, 2.86, 2.95

XS = 0.775  # the grill is this much narrower than it was on the wide tail
# The grill: rim at z = F(y), behind the panel's lower edge and leaning in going down
ZF = 7.10  # at its top edge
LEAN = 0.40  # ... and it comes this much forward per stud down
Y_TOP = 2.01
ZBACK = 6.25  # the cells' back wall
ZWALL = 6.15  # the grill's outer walls run forward to here
# outline, right half, top to bottom: bar, shoulder, knuckle, seam, post, foot, up to the lip, the lip's step, the lip
HALF = [(x * XS, y) for x, y in [(2.06, Y_TOP), (2.62, 1.765), (2.70, 1.70), (2.745, 1.62), (2.755, 1.53), (2.76, 0.74),
        (2.71, 0.56), (2.62, 0.45), (2.52, 0.47), (2.44, 0.60), (2.38, 0.70), (1.60, 0.70), (1.46, 0.735), (1.32, 0.78)]]
N_RUN = 6  # the first six points run down the outside: the opening's half width comes from these
RIM = 0.05  # the rim's width
RECESS = -0.11  # the header's back plane, from the rim's face
Y_SEAM, Y_CEIL = 1.53, 1.49
CELL_W = 2.46 * XS  # the cells' half width: the posts stand outside it
POST_MID = 2.60 * XS  # the post's face turns inward here
POST_DEEP = 0.27  # ... and reaches the cell this far in
FLOOR_MID, FLOOR_OUT = 0.84, 0.76  # the lip's top edge: flat, then a curved step down
X_FLOOR_A, X_FLOOR_B = 1.32 * XS, 1.58 * XS
RIBS = (-1.28 * XS, 0.0, 1.28 * XS)
BELLS = (-1.94 * XS, -0.64 * XS, 0.64 * XS, 1.94 * XS)
CHIPS = ((-2.26 * XS, 0.90), (-1.01 * XS, 0.97), (1.01 * XS, 0.97), (2.26 * XS, 0.90))
TIPS = (-1.23, -0.41, 0.41, 1.23)
TIP_Y = 1.74
TIP_SEG = 10
R_TUBE, R_RIM, R_IN, R_END = 0.135, 0.152, 0.123, 0.105
TIP_OUT = 0.30  # how far the pipes' mouths stand out of the rim's plane: long tubes, as on the sheet's rear 3/4
BELL_SEG = 8
BLADE_DEPTH = 0.13  # the blades are thin fins, not walls between boxes
# The panel
PANEL_BOTTOM = 2.08  # its straight lower edge
Y_FOLD_TOP, Y_FOLD = 2.95, 2.86  # the lit lip under the lamp's block
OFF_FOLD_TOP, OFF_MAIN, OFF_RAISED = 0.12, 0.26, 0.29  # from the tail's plane
OFF_WALL = -0.16  # the black wall under the panel, from the tail's plane
# The openings
Y_WALL = 1.74  # the wall ends here; below it you see the tyre
BAND_IN = 3.06  # the band's inner edge under the panel
TAB_DEPTH = 0.40  # how far the tab's edges run forward: it reads as a solid piece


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
    return table_at(TAIL, y)


def tail_x(y):
    return table_at(TAIL_X, y)


def panel_x(y):
    return PANEL_X0 + (PANEL_X1 - PANEL_X0) * (y - PANEL_Y0) / (PANEL_Y1 - PANEL_Y0)


def F(y):
    """z of the grill's rim at height y."""
    return ZF - LEAN * (Y_TOP - y)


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
E_LEG = E_RING[N_RUN - 1:len(HALF) - 3]  # round the post's foot, from its outside to where it meets the lip


def ex(y):
    """Half width of the grill's opening at height y (the seam and the posts' run)."""
    r = E_RIGHT
    if y >= r[0][1]:
        return r[0][0]
    if y <= r[-1][1]:
        return r[-1][0]
    for a, b in zip(r, r[1:]):
        if a[1] >= y >= b[1] and a[1] > b[1]:
            return a[0] + (b[0] - a[0]) * (a[1] - y) / (a[1] - b[1])
    return r[-1][0]


def ey(x):
    """Height of the opening's shoulder at half width x."""
    r = E_RIGHT
    for a, b in zip(r, r[1:]):
        if a[0] <= x <= b[0] and b[0] > a[0]:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return r[0][1]


def floor_y(x):
    """The cells' floor = the lip's top edge: flat in the middle, a curved step down, flat again."""
    a = abs(x)
    if a <= X_FLOOR_A:
        return FLOOR_MID
    if a >= X_FLOOR_B:
        return FLOOR_OUT
    t = (a - X_FLOOR_A) / (X_FLOOR_B - X_FLOOR_A)
    return lerp(FLOOR_MID, FLOOR_OUT, t * t * (3 - 2 * t))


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
    """The grill's thin rim all round: walls running forward into the car, a lit chamfer, the rim, a dark inner chamfer."""
    ra = [(x, y, ZWALL) for x, y in OUTER]
    rb = [(x, y, F(y) - 0.03) for x, y in OUTER]
    rc = [(x, y, F(y)) for x, y in inset(OUTER, 0.015)]
    rd = [(x, y, F(y)) for x, y in inset(OUTER, RIM - 0.02)]
    re = [(x, y, F(y) - 0.04) for x, y in E_RING]
    loft(pc, OUTER, ra, rb, 1, 0.0, rgb(5, 5, 6), rgb(18, 18, 20))
    loft(pc, OUTER, rb, rc, 1, 1.0, rgb(96, 98, 102), rgb(96, 98, 102))
    loft(pc, OUTER, rc, rd, 0, 1.0, rgb(58, 59, 63), rgb(58, 59, 63))
    loft(pc, OUTER, rd, re, -1, 1.0, rgb(30), rgb(10))


def make_header(pc):
    top = E_RIGHT[0][1] + 0.02
    # a dark back plane the pipes come out of, one faint upper slat, the lit slat through the pipes' middles, the shelf at the seam
    band(pc, top, 1.90, -0.05, RECESS, rgb(30, 31, 34), rgb(16, 17, 19), (0, 0.6, 1))
    band(pc, 1.90, 1.888, RECESS, RECESS, rgb(40, 41, 44), rgb(40, 41, 44))
    band(pc, 1.888, 1.762, RECESS, RECESS, rgb(12, 13, 15), rgb(10, 11, 13))
    band(pc, 1.762, 1.742, RECESS, RECESS, rgb(74, 75, 79), rgb(74, 75, 79))
    band(pc, 1.742, 1.585, RECESS, RECESS, rgb(10, 11, 13), rgb(9, 10, 12))
    band(pc, 1.585, 1.555, RECESS, -0.045, rgb(70, 72, 76), rgb(70, 72, 76), (0, 1, 0.4))
    band(pc, 1.555, Y_SEAM, -0.045, -0.045, rgb(20, 21, 24), rgb(16, 17, 19))
    # the seam: a lit edge over a dark line, right across, posts too
    band(pc, Y_SEAM, 1.515, -0.02, -0.02, rgb(96, 98, 102), rgb(96, 98, 102), (0, 0.8, 1))
    band(pc, 1.515, Y_CEIL, -0.045, -0.045, rgb(12, 13, 15), rgb(12, 13, 15))
    # the knuckle: a lit facet where each shoulder runs into the seam
    for s in (-1, 1):
        y0 = ey(2.40 * XS)
        pts = [(2.40 * XS, y0)] + [p for p in E_RIGHT if Y_SEAM < p[1] < y0 and p[0] > 2.40 * XS] + [(ex(Y_SEAM), Y_SEAM), (2.565 * XS, Y_SEAM)]
        cols = [rgb(64, 65, 69) if p[1] > 1.65 else rgb(44, 45, 49) for p in pts]
        pc.flat([(s * x, y, F(y) - 0.035) for x, y in pts], (0, 0, 1), cols)


def make_posts(pc):
    """Below the seam the rim widens into a post: a face on the rim's plane, a lit slope inward to the cells, a small foot."""
    x0 = ex(1.2) + 0.012
    zf = lambda y: F(y) - 0.04
    zd = lambda y: F(y) - POST_DEEP
    yt, yb = Y_CEIL, FLOOR_OUT
    for s in (-1, 1):
        pc.flat([(s * x0, yt, zf(yt)), (s * POST_MID, yt, zf(yt)), (s * POST_MID, yb, zf(yb)), (s * x0, yb, zf(yb))], (0, 0, 1),
                [rgb(70, 71, 75), rgb(70, 71, 75), rgb(50, 51, 55), rgb(50, 51, 55)])
        pc.flat([(s * POST_MID, yt, zf(yt)), (s * CELL_W, yt, zd(yt)), (s * CELL_W, yb, zd(yb)), (s * POST_MID, yb, zf(yb))], (-s, 0, 1),
                [rgb(130, 132, 136), rgb(92, 94, 98), rgb(54, 55, 59), rgb(84, 86, 90)])
        # the foot: down to the rim's inner edge
        pts = [(x0, yb)] + [p for p in E_LEG if p[1] < yb - 0.005] + [(E_LEG[-1][0], yb)]
        cols = [rgb(lerp(30, 50, min(1, max(0, (y - 0.45) / 0.3)))) for x, y in pts]
        pc.flat([(s * x, y, zf(y)) for x, y in pts], (0, 0, 1), cols)


def make_cells(pc):
    w = CELL_W
    zc = F(Y_CEIL) - 0.045
    pc.flat([(-POST_MID, Y_CEIL, zc), (POST_MID, Y_CEIL, zc), (POST_MID, Y_CEIL, ZBACK), (-POST_MID, Y_CEIL, ZBACK)], (0, -1, 0), rgb(4))
    # the back wall in the dark; floors that hardly catch the sky: no tray, the lip is only a thin edge
    xs = [-POST_MID, -X_FLOOR_B, -1.45 * XS, -X_FLOOR_A, X_FLOOR_A, 1.45 * XS, X_FLOOR_B, POST_MID]
    for a, b in zip(xs, xs[1:]):
        fa, fb = floor_y(a), floor_y(b)
        pc.flat([(a, Y_CEIL, ZBACK), (b, Y_CEIL, ZBACK), (b, fb, ZBACK), (a, fa, ZBACK)], (0, 0, 1), [rgb(4), rgb(4), rgb(8), rgb(8)])
        pc.flat([(a, fa, ZBACK), (b, fb, ZBACK), (b, fb, F(fb) - 0.04), (a, fa, F(fa) - 0.04)], (0, 1, 0), [rgb(5), rgb(5), rgb(24), rgb(24)])
    for s in (-1, 1):
        fy = FLOOR_OUT
        pc.flat([(s * w, Y_CEIL, F(Y_CEIL) - POST_DEEP), (s * w, Y_CEIL, ZBACK), (s * w, fy, ZBACK), (s * w, fy, F(fy) - POST_DEEP)], (-s, 0, 0),
                [rgb(22), rgb(4), rgb(6), rgb(26)])
    # the three thin blades: their feet are deeper than their tops (F leans in), a light front edge, flared feet
    for x in RIBS:
        h = 0.018
        fy = floor_y(x)
        zt, zb = F(Y_CEIL) - 0.06, F(fy) - 0.06
        pc.flat([(x - h, Y_CEIL, zt), (x + h, Y_CEIL, zt), (x + h, fy, zb), (x - h, fy, zb)], (0, 0, 1), rgb(84, 86, 90))
        for s in (-1, 1):
            pc.flat([(x + s * h, Y_CEIL, zt), (x + s * h, Y_CEIL, zt - BLADE_DEPTH), (x + s * h, fy, zb - BLADE_DEPTH), (x + s * h, fy, zb)], (s, 0, 0),
                    [rgb(10), rgb(3), rgb(3), rgb(10)])
            ft = fy + 0.18
            pc.flat([(x + s * h, ft, F(ft) - 0.07), (x + s * 0.12, fy, F(fy) - 0.07), (x + s * h, fy, F(fy) - 0.07)], (0, 0, 1),
                    [rgb(62, 63, 67), rgb(40, 41, 45), rgb(50, 51, 55)])


def make_bells(pc):
    cy = 1.13
    for cx in BELLS:
        prof = [(0.25, ZBACK + 0.02, rgb(5)), (0.115, ZBACK + 0.2, rgb(16)), (0.10, ZBACK + 0.2, rgb(58)), (0.03, ZBACK + 0.13, rgb(4))]
        rings = []
        for r, z, c in prof:
            rings.append(([pc.v((cx + r * math.cos(2 * math.pi * k / BELL_SEG), cy + r * math.sin(2 * math.pi * k / BELL_SEG), z))
                           for k in range(BELL_SEG)], c))
        for (ra, ca), (rb, cb) in zip(rings, rings[1:]):
            for k in range(BELL_SEG):
                a = 2 * math.pi * (k + 0.5) / BELL_SEG
                m = (k + 1) % BELL_SEG
                pc.face([ra[k], ra[m], rb[m], rb[k]], (0, 0, 1), [ca, ca, cb, cb], True)


def make_chips(pc):
    """The small pale pieces beside the domes (the photos): what catches the eye in the dark cells."""
    z = ZBACK + 0.14
    for x, y in CHIPS:
        d = 1 if x > 0 else -1
        pts = [(-0.085, 0.015), (-0.03, 0.07), (0.055, 0.06), (0.1, -0.015), (0.05, -0.065), (-0.06, -0.05)]
        cols = [rgb(92, 94, 98), rgb(116, 118, 122), rgb(108, 110, 114), rgb(76, 78, 82), rgb(54, 55, 59), rgb(62, 63, 67)]
        pc.flat([(x + d * a, y + b, z) for a, b in pts], (0, 0, 1), cols)


def make_tips(pc):
    # black pipes (user: "for the exhaust pipes keep them black"): a long gloss black tube, only a thin dark steel edge at the mouth so the
    # round reads against the black header, black inside
    outer_back, outer_front = rgb(8, 8, 10), rgb(30, 31, 34)
    flare, face_col = rgb(50, 51, 55), rgb(92, 94, 99)
    in_a, in_b, end = rgb(26, 26, 28), rgb(8, 8, 9), rgb(3, 3, 3)
    ZM = F(TIP_Y) + TIP_OUT
    z_back = F(TIP_Y) + RECESS - 0.03
    z_in = ZM - 0.22
    for x in TIPS:
        def ring(r, z):
            return [pc.v((x + r * math.cos(2 * math.pi * k / TIP_SEG), TIP_Y + r * math.sin(2 * math.pi * k / TIP_SEG), z))
                    for k in range(TIP_SEG)]
        r0 = ring(R_TUBE, z_back)
        r1 = ring(R_TUBE, ZM - 0.035)
        r2 = ring(R_TUBE, ZM - 0.035)
        r3 = ring(R_RIM, ZM)
        r4 = ring(R_RIM, ZM)
        r5 = ring(R_IN, ZM)
        r6 = ring(R_IN, ZM)
        r7 = ring(R_END, z_in)
        for k in range(TIP_SEG):
            m = (k + 1) % TIP_SEG
            a = 2 * math.pi * (k + 0.5) / TIP_SEG
            out = (math.cos(a), math.sin(a), 0)
            pc.face([r0[k], r0[m], r1[m], r1[k]], out, [outer_back, outer_back, outer_front, outer_front], True)
            pc.face([r2[k], r2[m], r3[m], r3[k]], (math.cos(a), math.sin(a), 0.7), [outer_front, outer_front, flare, flare], True)
            pc.face([r4[k], r4[m], r5[m], r5[k]], (0, 0, 1), face_col, False)
            pc.face([r6[k], r6[m], r7[m], r7[k]], (-math.cos(a), -math.sin(a), 0.2), [in_a, in_a, in_b, in_b], True)
        pc.flat([(x + R_END * math.cos(2 * math.pi * k / TIP_SEG), TIP_Y + R_END * math.sin(2 * math.pi * k / TIP_SEG), z_in)
                 for k in range(TIP_SEG)], (0, 0, 1), end)
        # a small bracket each side of the pipe, on the slat
        z = F(TIP_Y) + RECESS + 0.012
        for s in (-1, 1):
            c = x + s * (R_RIM + 0.05)
            pc.flat([(c - 0.045, TIP_Y, z), (c, TIP_Y + 0.04, z), (c + 0.045, TIP_Y, z), (c, TIP_Y - 0.04, z)], (0, 0, 1), rgb(70, 71, 75))


def make_tail_bits(pc):
    pass


def make_cavity(pc):
    """What you see in the openings: black. A mesh shows one side only, so without these you'd look out through the body's skin."""
    zw = lambda y: tail_z(y) + OFF_WALL
    xw = BAND_IN + 0.02
    # the wall under the panel, behind the grill too; the reflector is on it (Visuals RearReflector)
    pc.flat([(-xw, PANEL_BOTTOM, zw(PANEL_BOTTOM)), (xw, PANEL_BOTTOM, zw(PANEL_BOTTOM)), (xw, Y_WALL, zw(Y_WALL)), (-xw, Y_WALL, zw(Y_WALL))], (0, 0, 1), rgb(6, 6, 8))
    # the black behind the panel's lip and the lamp's block, right across: nothing to see through between them and the wall
    pc.flat([(-xw, PANEL_BOTTOM, zw(PANEL_BOTTOM)), (xw, PANEL_BOTTOM, zw(PANEL_BOTTOM)), (xw, Y_FOLD_TOP, tail_z(Y_FOLD_TOP) - 0.02), (-xw, Y_FOLD_TOP, tail_z(Y_FOLD_TOP) - 0.02)], (0, 0, 1), rgb(4, 4, 5))
    for s in (-1, 1):
        # its underside runs forward to the tyre's top
        pc.flat([(s * 2.0, Y_WALL, zw(Y_WALL)), (s * (tail_x(Y_WALL) - 0.03), Y_WALL, zw(Y_WALL)), (s * (tail_x(Y_WALL) - 0.03), Y_WALL, 6.25), (s * 2.0, Y_WALL, 6.25)],
                (0, -1, 0), rgb(4))
        # the inside of the body's skin
        ya, yb = Y_WALL, 0.95
        xa, xb = tail_x(ya) - 0.03, tail_x(yb) - 0.03
        pc.flat([(s * xa, ya, tail_z(ya) - 0.01), (s * xa, ya, 6.40), (s * xb, yb, 6.40), (s * xb, yb, tail_z(yb) - 0.01)], (-s, 0, 0), rgb(4))
        # behind the slit between the tab and the grill: black, not the tyre's back
        pc.flat([(s * 2.14, 1.52, 6.3), (s * 2.66, 1.52, 6.3), (s * 2.66, 0.93, 6.3), (s * 2.14, 0.93, 6.3)], (0, 0, 1), rgb(3))
        # under the lip a dark ramp rises from the car's floor plate (RoadsterGeometry: it stops at z 5.85): no tray, you see its underside
        # and then the road under the car
        lip = [(0.0, 0.78), (1.32 * XS, 0.78), (1.46 * XS, 0.735), (1.60 * XS, 0.70), (2.46 * XS, 0.70)]
        for (xa, ya), (xb, yb) in zip(lip, lip[1:]):
            pc.flat([(s * xa, ya, F(ya) - 0.031), (s * xb, yb, F(yb) - 0.031), (s * xb, 0.475, 5.85), (s * xa, 0.475, 5.85)], (0, -1, 0.3), [rgb(7), rgb(7), rgb(3), rgb(3)])
        # the top of the tyre in the opening above the tab, as in the photo: tread ribs just behind the opening
        ribs = [(2.66, 2.78), (2.82, 2.98), (3.02, 3.04)]
        for x1, x2 in ribs:
            z0, z1, z2 = 6.40, 6.36, 6.30
            pc.flat([(s * x1, 1.42, z0), (s * x2, 1.42, z0), (s * x2, 1.6, z1), (s * x1, 1.6, z1)], (0, 0, 1), [rgb(64), rgb(64), rgb(70), rgb(70)])
            pc.flat([(s * x1, 1.6, z1), (s * x2, 1.6, z1), (s * x2, Y_WALL, z2), (s * x1, Y_WALL, z2)], (0, 0, 1), [rgb(70), rgb(70), rgb(16), rgb(16)])
        # the thin strut from the post's foot up to the tab
        pc.flat([(s * 2.08, 0.60, 6.5), (s * 2.12, 0.56, 6.5), (s * 2.42, 0.965, 6.85), (s * 2.37, 0.985, 6.85)], (0, 0, 1), [rgb(50), rgb(50), rgb(90), rgb(90)])
        # THE SLIT over the brake light, between the panel's outer edge and the body's side (the tail's corners are open): a black back
        ya, yb = 3.0, PANEL_BOTTOM
        za, zb = tail_z(ya) - 0.1, tail_z(yb) - 0.1
        pc.flat([(s * 2.7, ya, za), (s * (tail_x(ya) + 0.02), ya, za), (s * (tail_x(2.78) + 0.02), 2.78, tail_z(2.78) - 0.1), (s * (tail_x(yb) + 0.02), yb, zb), (s * 2.7, yb, zb)], (0, 0, 1), rgb(3))


# ---- the paint's part list ---------------------------------------------------------------------------------------
def make_panel(pc):
    """Hard flat facets in the paint's colour, darker toward the lower corners by vertex colour. It stands proud of the tail's plane, stops short of the body's corner: the slit."""
    def P(x, y, off):
        return (x, y, tail_z(y) + off)
    center, mid, up_out, low_out = grey(1.0), grey(0.86), grey(0.72), grey(0.42)
    lip, lip_raised = grey(0.2), grey(0.28)
    xf_top, xf, xb = panel_x(Y_FOLD_TOP), panel_x(Y_FOLD), panel_x(PANEL_BOTTOM)
    z_lip = OFF_WALL - 0.005
    # the lit lip under the lamp's block: tilts up to the sky
    pc.flat([P(-xf_top, Y_FOLD_TOP, OFF_FOLD_TOP), P(xf_top, Y_FOLD_TOP, OFF_FOLD_TOP), P(xf, Y_FOLD, OFF_MAIN + 0.03), P(-xf, Y_FOLD, OFF_MAIN + 0.03)],
            (0, 0.6, 1), center)
    # the raised centre's foot and top: the plate stands on it
    bt, bb = (1.34, 2.72), (1.6, PANEL_BOTTOM)
    pt, pb = (1.2, 2.67), (1.42, PANEL_BOTTOM)
    # above it, across the car
    pc.flat([P(-xf, Y_FOLD, OFF_MAIN + 0.03), P(xf, Y_FOLD, OFF_MAIN + 0.03), P(bt[0], bt[1], OFF_MAIN), P(-bt[0], bt[1], OFF_MAIN)], (0, 0.1, 1),
            [up_out, up_out, center, center])
    for s in (-1, 1):
        # the wing beside it, out to the slit, its lower edge straight
        pc.flat([P(s * bt[0], bt[1], OFF_MAIN), P(s * xf, Y_FOLD, OFF_MAIN + 0.03), P(s * xb, PANEL_BOTTOM, OFF_MAIN), P(s * bb[0], bb[1], OFF_MAIN)],
                (0, 0, 1), [center, up_out, low_out, mid])
        # its outer wall running forward: you see it in the slit
        pc.flat([P(s * xf_top, Y_FOLD_TOP, OFF_FOLD_TOP), P(s * xf, Y_FOLD, OFF_MAIN + 0.03), P(s * xb, PANEL_BOTTOM, OFF_MAIN), P(s * xb, PANEL_BOTTOM, -0.1), P(s * xf_top, Y_FOLD_TOP, -0.1)],
                (s, 0, 0.3), [grey(0.3), grey(0.3), grey(0.14), grey(0.03), grey(0.03)])
        # the lip under the straight edge, forward to the black wall: the deep undercut under the panel
        pc.flat([P(s * bb[0], PANEL_BOTTOM, OFF_MAIN), P(s * xb, PANEL_BOTTOM, OFF_MAIN), P(s * xb, PANEL_BOTTOM - 0.008, z_lip), P(s * bb[0], PANEL_BOTTOM - 0.008, z_lip)],
                (0, -1, 0.2), lip)
        # the raised centre's slanted side, and the lip's corner under it
        pc.flat([P(s * bt[0], bt[1], OFF_MAIN), P(s * bb[0], bb[1], OFF_MAIN), P(s * pb[0], pb[1], OFF_RAISED), P(s * pt[0], pt[1], OFF_RAISED)], (s, 0, 1), grey(0.82))
        pc.flat([P(s * pb[0], PANEL_BOTTOM, OFF_RAISED), P(s * bb[0], PANEL_BOTTOM, OFF_MAIN), P(s * bb[0], PANEL_BOTTOM - 0.008, z_lip), P(s * pb[0], PANEL_BOTTOM - 0.008, z_lip)],
                (0, -1, 0.2), lip)
    # its top slope and flat face, and the lip under it
    pc.flat([P(-bt[0], bt[1], OFF_MAIN), P(bt[0], bt[1], OFF_MAIN), P(pt[0], pt[1], OFF_RAISED), P(-pt[0], pt[1], OFF_RAISED)], (0, 1, 1), center)
    pc.flat([P(-pt[0], pt[1], OFF_RAISED), P(pt[0], pt[1], OFF_RAISED), P(pb[0], pb[1], OFF_RAISED), P(-pb[0], pb[1], OFF_RAISED)], (0, 0, 1), center)
    pc.flat([P(-pb[0], PANEL_BOTTOM, OFF_RAISED), P(pb[0], PANEL_BOTTOM, OFF_RAISED), P(pb[0], PANEL_BOTTOM - 0.008, z_lip), P(-pb[0], PANEL_BOTTOM - 0.008, z_lip)],
            (0, -1, 0.2), lip_raised)


def make_cheeks(pc):
    """Black on every paint (dark by vertex colour, in the paint's part list only so it takes a galaxy's texture too... no: the sheet's cheek is black): the wall's band beside
    the panel, and the hook: its top runs in from the body's side under the opening, a rounded corner, the inner edge, the bottom edge rising outward, the big curve up the side."""
    dark = 0.1
    # right side, walking so the open side is on the right. x, y.
    band = [(tail_x(2.78) + 0.0, 2.78), (2.9, PANEL_BOTTOM), (BAND_IN, 2.0), (BAND_IN, 1.76), (tail_x(1.76) - 0.01, 1.76)]
    hook = [(tail_x(1.62) - 0.01, 1.62), (3.06, 1.56), (2.66, 1.53), (2.5, 1.52), (2.43, 1.49), (2.39, 1.44), (2.38, 1.36), (2.38, 1.14), (2.39, 1.06), (2.42, 1.0), (2.47, 0.975),
            (2.9, 1.03), (3.2, 1.1), (3.38, 1.2), (3.5, 1.32), (tail_x(1.45) - 0.01, 1.45)]
    for s in (-1, 1):
        for pts, facing in ((band, (0, 0, 1)), (hook, (0, 0, 1))):
            pc.flat([(s * x, y, tail_z(y) + 0.004) for x, y in pts], facing, [grey(dark) for x, y in pts])
        # the hook's edges run forward: tops catch the sky, the undersides stay dark
        def wall(a, b):
            (xa, ya), (xb, yb) = a, b
            n = Vector((yb - ya, -(xb - xa))).normalized()
            up = max(0.0, n.y)
            shade = lerp(0.03, 0.3, up * up) if n.y >= 0 else 0.03
            near, far = grey(shade), grey(shade * 0.3)
            za, zb = tail_z(ya) + 0.004, tail_z(yb) + 0.004
            pc.flat([(s * xa, ya, za), (s * xb, yb, zb), (s * xb, yb, zb - TAB_DEPTH), (s * xa, ya, za - TAB_DEPTH)], (s * n.x, n.y, 0), [near, near, far, far])
        for a, b in zip(hook, hook[1:]):
            wall(a, b)


# ---- the nose --------------------------------------------------------------------------------------------------------
NOSE_Y = 1.74  # RoadsterGeometry: the hood's front edge
Z_NOSE = -7.55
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
    fr = [(0.0, 0.63, -7.6), (2.2, 0.63, -7.56), (2.6, 0.5, -7.26), (3.2, 0.42, -6.42)]
    bk = [(0.0, 0.63, -7.0), (2.3, 0.63, -7.0), (2.6, 0.5, -6.95), (2.95, 0.42, -6.42)]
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
    for maker in (make_frame, make_header, make_posts, make_cells, make_bells, make_chips, make_tips, make_cavity, make_cheeks):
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
