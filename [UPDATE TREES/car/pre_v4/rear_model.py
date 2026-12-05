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

# 2026-11-04 night, read off the daylight photo straight from behind (rear_daylight_straight.png, 109 pixels a stud across the tyres, ground at y 785) and the first frames of "The Ramp Roadster.mp4".
# User: "why is there a bottom grill back sticks out way too much", "back needs to be improved too to look shaped and sharper like actual model". The back is a wall that leans in 0.31 a stud.
# Top to bottom: the black block with the red bar (Visuals' parts); the panel's lit lip, tilted up to the sky, its lower edge the rearmost thing on the panel; the panel's face leaning in further,
# a raised centre round the plate, its ends wrapping forward and going dark; a black slit each end; the pale fin each side, from the shelf's corner flaring out to the fender's widest point.
# Under the panel: the black hook each side, a plate of its own standing proud round a black recess with the reflector in it, down the side and in over the tyre; between them a frame shaped like an
# upside-down U (chamfered shoulders, four rings, a ledge), its legs stopping where the cells do. The cells cave in. NOTHING under them: no lower band, no lower frame, a black wall far in, then the road.
ZT, LEANT, YT = 6.9, 0.31, 3.24  # RoadsterGeometry: ZTAIL, LEANT, the shelf
XB, YB, ZB = 3.6, 2.166, 6.2  # the fender's rear edge at the arch (RoadsterGeometry: xD, yRear at ZFEND)
XT, YTE = 3.2, 3.22  # ... and at the shelf's corner (at ZT)
FIN_TOP = (3.2, 3.1, 6.84)  # the pale fin's inner edge, from here (RoadsterGeometry WING_CUT.finTop)
FIN_LOW = (3.38, 2.4, 6.52)  # ... to here (WING_CUT.finLow)
# The panel
Y_PANEL_TOP = 2.96  # RoadsterGeometry REAR_OPEN_Y: the black block above it is Visuals'
Y_LIP = 2.80  # the lit lip's lower edge
PANEL_BOTTOM = 2.17
X_LIP, X_END_TOP, X_END_BOT = 3.2, 3.2, 3.23
X_FOLD = 2.55  # where the face folds forward toward its end
OFF_LIP_TOP, OFF_LIP = -0.10, 0.0  # from the wall's plane: the lip tilts up to the sky
OFF_FACE_TOP, OFF_FACE_BOT = -0.05, -0.11  # the face under it steps in, and leans in further going down
OFF_END = -0.24  # the face's end, wrapped forward
OFF_RAISED = -0.02  # the raised centre, parallel to the wall: the plate stands on it
OFF_WALL = -0.26  # the black behind the panel
# The frame, right half, from the top of the U down its leg. Its face is flush with the wall.
OUTER_R = [(1.64, 2.13), (2.205, 1.87), (2.29, 1.73), (2.29, 1.05), (2.16, 0.90)]
INNER_R = [(1.60, 2.07), (2.09, 1.83), (2.12, 1.72), (2.10, 1.05), (2.10, 0.90)]
Y_LEDGE_TOP, Y_LEDGE, Y_CEIL, Y_CELLS = 1.66, 1.60, 1.54, 0.95
RECESS = -0.06  # the header's back plane, from the frame's face
ZBACK = 5.72  # the cells' back wall: deep, and it runs on down between the tyres
ZWALL = 5.85  # the frame's outer walls run forward to here
CELL_W = 2.22  # wider than the opening: from straight behind its sides stay out of sight (Metal mirrors the sky at a grazing angle)
RIBS = (-1.09, 0.0, 1.09)
BELLS = (-1.64, -0.55, 0.55, 1.64)
TIPS = (-1.32, -0.42, 0.42, 1.32)
TIP_Y = 1.83
TIP_SEG = 14
R_RIM, R_IN, R_END = 0.159, 0.135, 0.11
TIP_OUT = 0.02  # the rings hardly stand out of the header
BELL_SEG = 12
# The hooks and the recess
HOOK = [(3.25, 2.59), (3.63, 2.12), (3.62, 1.70), (3.49, 1.27), (3.40, 1.185), (3.05, 1.08), (2.52, 1.01), (2.45, 1.10), (2.445, 1.415), (2.47, 1.50), (2.54, 1.556), (3.12, 1.60), (3.17, 1.64), (3.19, 1.73), (3.23, 2.17)]
BEVEL_FROM, BEVEL_TO = 1, 5  # these corners of the outline get the bevel: the outside
BEVEL, BEVEL_DROP = 0.11, 0.2  # how wide it is on the face, how far it falls away forward
CHAMFER, CHAMFER_DEEP = 0.035, 0.03  # the inside edges: a small lit chamfer, so the piece's edge reads from behind at the chase camera's distance (a wall seen end on is only a dotted line)
HOOK_Z0, HOOK_LEAN = 6.38, 0.2  # the beam's own flat plane: z at y 1, how far it comes back a stud: just behind the tyre (6.29) low down, on the wall's plane at its top tip
RECESS_OFF = -0.14
# The plate itself: solid, so it also shows where Visuals' picture of it can't be drawn (the shop's 3D preview: SurfaceGuis don't draw in a ViewportFrame, and the new car had no plate at all there). In the world the picture covers it.
PLATE_Y, PLATE_W, PLATE_H = 2.405, 1.13, 0.54  # Visuals RearMesh.FIT: plateY, plate
PLATE_INSET, PLATE_RIM, PLATE_R = 0.02, 0.03, 0.07
PLATE_BACK = -0.008  # from the wall's plane: between the picture (+0.01, FIT.plateOut 0) and the raised centre (OFF_RAISED)


def lerp(a, b, t):
    return a + (b - a) * t


def clamp01(t):
    return max(0.0, min(1.0, t))


def tail_z(y):
    return ZT - LEANT * (YT - y)


def hook_z(y):
    return HOOK_Z0 + HOOK_LEAN * (y - 1.0)


def F(y):
    """z of the frame's face at height y: flush with the wall."""
    return tail_z(y)


def face_off(y):
    return lerp(OFF_FACE_TOP, OFF_FACE_BOT, clamp01((Y_LIP - y) / (Y_LIP - PANEL_BOTTOM)))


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


def path_of(right):
    """The right half, from the top of the U down -> the whole U, from the left leg's foot up, across and down the right leg."""
    return [(-x, y) for x, y in reversed(right)] + list(right)


OUTER, INNER = path_of(OUTER_R), path_of(INNER_R)


def inset_open(path, d):
    """Offset an open line to its right (for the U, that's inward)."""
    out = []
    n = len(path)
    for i in range(n):
        p = Vector(path[i])
        ns = []
        if i > 0:
            s = (p - Vector(path[i - 1])).normalized()
            ns.append(Vector((s.y, -s.x)))
        if i < n - 1:
            s = (Vector(path[i + 1]) - p).normalized()
            ns.append(Vector((s.y, -s.x)))
        m = sum(ns, Vector((0, 0))).normalized()
        k = d / max(0.4, m.dot(ns[0]))
        q = p + m * k
        out.append((q.x, q.y))
    return out


def lit(y, lo, hi):
    """The frame only catches the light at its top: the lower part stays black, no outline."""
    return tuple(lerp(lo[i], hi[i], clamp01((y - 1.45) / 0.5)) for i in range(3))


def strip(pc, outline, ra, rb, sign, zb, col_a, col_b):
    """A strip along the open line between two rows of (x, y, z). col_a, col_b: functions of y."""
    ia = [pc.v(p) for p in ra]
    ib = [pc.v(p) for p in rb]
    for i in range(len(ra) - 1):
        j = i + 1
        d = Vector(outline[j]) - Vector(outline[i])
        f = (-d.y * sign, d.x * sign, zb)
        pc.face([ia[i], ia[j], ib[j], ib[i]], f, [col_a(ra[i][1]), col_a(ra[j][1]), col_b(rb[j][1]), col_b(rb[i][1])], False)


def make_frame(pc):
    """The frame, an upside-down U flush with the wall: its walls run forward into the car, a small chamfer that catches the light at the top, a flat face, a short inner return. Its legs just stop."""
    chamfer = inset_open(OUTER, 0.024)
    ra = [(x, y, ZWALL) for x, y in OUTER]
    rb = [(x, y, F(y) - 0.02) for x, y in OUTER]
    rc = [(x, y, F(y)) for x, y in chamfer]
    rd = [(x, y, F(y)) for x, y in INNER]
    re = [(x, y, F(y) - 0.03) for x, y in inset_open(INNER, 0.012)]
    strip(pc, OUTER, ra, rb, 1, 0.0, lambda y: rgb(3), lambda y: rgb(5))
    strip(pc, OUTER, rb, rc, 1, 1.0, lambda y: lit(y, rgb(44), rgb(84)), lambda y: lit(y, rgb(44), rgb(84)))
    strip(pc, OUTER, rc, rd, 0, 1.0, lambda y: rgb(38), lambda y: rgb(38))
    strip(pc, INNER, rd, re, -1, 1.0, lambda y: rgb(20), lambda y: rgb(4))
    # the feet of the legs
    for s in (-1, 1):
        (xo, yo), (xi, yi) = OUTER_R[-1], INNER_R[-1]
        pc.flat([(s * xo, yo, F(yo) - 0.02), (s * xi, yi, F(yi)), (s * xi, yi, ZWALL), (s * xo, yo, ZWALL)], (0, -1, 0), rgb(3))


def make_header(pc):
    """Inside the top of the U: a dark plane the rings sit on, then a thin ledge right across, hardly lit, with a pale tab under each ring."""
    z = lambda y: F(y) + RECESS
    right = INNER_R[:3] + [(INNER_R[3][0], Y_LEDGE_TOP)]
    poly = [(-x, y) for x, y in reversed(right)] + right
    pc.flat([(x, y, z(y)) for x, y in poly], (0, 0, 1), [rgb(lerp(6, 11, clamp01((y - 1.66) / 0.4))) for x, y in poly])
    xb = INNER_R[3][0]
    pc.flat([(-xb, Y_LEDGE_TOP, z(Y_LEDGE_TOP)), (xb, Y_LEDGE_TOP, z(Y_LEDGE_TOP)), (xb, Y_LEDGE, F(Y_LEDGE)), (-xb, Y_LEDGE, F(Y_LEDGE))], (0, 1, 0.4), rgb(30, 31, 33))
    pc.flat([(-xb, Y_LEDGE, F(Y_LEDGE)), (xb, Y_LEDGE, F(Y_LEDGE)), (xb, Y_CEIL, F(Y_CEIL) - 0.01), (-xb, Y_CEIL, F(Y_CEIL) - 0.01)], (0, 0, 1), [rgb(14), rgb(14), rgb(6), rgb(6)])
    for x in TIPS:
        zl = z(Y_LEDGE_TOP)
        pc.flat([(x - 0.12, Y_LEDGE_TOP, zl + 0.004), (x + 0.12, Y_LEDGE_TOP, zl + 0.004), (x + 0.09, Y_LEDGE_TOP + 0.025, zl - 0.005), (x - 0.09, Y_LEDGE_TOP + 0.025, zl - 0.005)], (0, 0.4, 1), rgb(96, 98, 102))


def make_cells(pc):
    """The cells cave in: no floor, no lip. The ceiling runs from the ledge deep into the car, the back wall runs on down between the tyres to below the car's floor, thin blades hang in front of it. It reads as one dark hole."""
    w = CELL_W
    xb = INNER_R[3][0]
    zc = F(Y_CEIL) - 0.01
    Y_LOW = 0.44  # just under the top of the car's floor plate, whose end is hidden behind this wall
    X_LOW = 2.7  # inside the tyres: from behind, no gap between the wall and a tyre to see through
    pc.flat([(-xb, Y_CEIL, zc), (xb, Y_CEIL, zc), (w, Y_CEIL, ZBACK), (-w, Y_CEIL, ZBACK)], (0, -1, 0), rgb(3))
    # (the back wall itself is Visuals' part RearHole: Neon, pure black. Any lit material reads as a flat panel out here: that was the "bottom grill")
    for s in (-1, 1):
        # the cell's side: the inside of the leg, running in to the back wall
        yf = INNER_R[-1][1]
        pc.flat([(s * xb, Y_CEIL, zc), (s * w, Y_CEIL, ZBACK), (s * w, yf, ZBACK), (s * xb, yf, F(yf) - 0.03)], (-s, 0, 0), [rgb(7), rgb(2), rgb(2), rgb(5)])
        # outside the leg, under it: from the frame's wall in to the back wall, so nothing shows behind the leg
        xo = OUTER_R[-2][0]
        pc.flat([(s * xo, 1.73, ZWALL), (s * X_LOW, 1.73, ZBACK), (s * X_LOW, Y_LOW, ZBACK), (s * xo, Y_LOW + 0.1, ZWALL)], (s, 0, 1), rgb(2))
    # the three dividers: thin lines far back on the wall. (As blades standing in the opening, with nothing under them, they read as sticks hanging in the air)
    for x in RIBS:
        h = 0.016
        z = ZBACK + 0.012
        pc.flat([(x - h, Y_CEIL, z), (x + h, Y_CEIL, z), (x + h, Y_CELLS, z), (x - h, Y_CELLS, z)], (0, 0, 1), rgb(10))


def make_bells(pc):
    """What sits in the cells: flat rings on the back wall, far back and hardly there, no highlights."""
    cy = 1.24
    z = ZBACK + 0.006
    for cx in BELLS:
        def ring(r):
            return [pc.v((cx + r * math.cos(2 * math.pi * k / BELL_SEG), cy + r * math.sin(2 * math.pi * k / BELL_SEG), z)) for k in range(BELL_SEG)]
        ra, rb = ring(0.19), ring(0.12)
        for k in range(BELL_SEG):
            m = (k + 1) % BELL_SEG
            pc.face([ra[k], ra[m], rb[m], rb[k]], (0, 0, 1), rgb(6), False)


def make_tips(pc):
    # black rings (user: "for the exhaust pipes keep them black"): sunk in the header, a thin lighter edge at the mouth so the round reads against the black, black inside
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
            pc.face([r0[k], r0[m], r1[m], r1[k]], (math.cos(a), math.sin(a), 0), [rgb(6), rgb(6), rgb(16), rgb(16)], True)
            pc.face([r4[k], r4[m], r5[m], r5[k]], (0, 0, 1), rgb(84, 86, 90), False)
            pc.face([r6[k], r6[m], r7[m], r7[k]], (-math.cos(a), -math.sin(a), 0.2), [rgb(18), rgb(18), rgb(5), rgb(5)], True)
        pc.flat([(x + R_END * math.cos(2 * math.pi * k / TIP_SEG), TIP_Y + R_END * math.sin(2 * math.pi * k / TIP_SEG), z_in)
                 for k in range(TIP_SEG)], (0, 0, 1), rgb(2))


def tyre_z(y):
    """How far back the rear tyre reaches at height y (RoadsterGeometry: ZR 5, radius 1.3, centre 1.3)."""
    return 5.0 + math.sqrt(max(0.0, 1.69 - (y - 1.3) ** 2))


def make_plates(pc):
    """The beams (user, with the picture from behind: "do you not see the beam on left and right back side how is it flat if theres a beam"): solid satin black pieces standing out of the back, one each side, down from the
    pale fin and in over the tyre. A flat face on their own plane, lit a shade more up and out; along the outside it rolls away forward in a bevel; a lit top edge on the inside; a black recess round the reflector behind them; a thin red line along the top; a dark side running forward to the fender."""
    n = len(HOOK)
    # the outline runs clockwise from behind (x right, y up): the top tip, the outer side down, along the bottom, back up the inside. Its corners 1..5 are beveled
    Q = []
    for i in range(n):
        if i == 0:
            Q.append(HOOK[i])
            continue
        d = BEVEL if BEVEL_FROM <= i <= BEVEL_TO else CHAMFER
        p0, p1, p2 = Vector(HOOK[i - 1]), Vector(HOOK[i]), Vector(HOOK[(i + 1) % n])
        a, b = (p1 - p0).normalized(), (p2 - p1).normalized()
        na, nb = Vector((a.y, -a.x)), Vector((b.y, -b.x))
        q = p1 + (na + nb) * (d / (1 + na.dot(nb)))
        Q.append((q.x, q.y))

    def shade(x, y, more=0.0):
        t = 0.55 * clamp01((y - 1.05) / 1.4) + 0.45 * clamp01((x - 2.5) / 1.1)
        return rgb(lerp(32, 100, t) + more)

    for s in (-1, 1):
        def H(c, dz=0.0):
            return (s * c[0], c[1], hook_z(c[1]) + dz)

        def outer(i):
            c = HOOK[i]
            if BEVEL_FROM <= i <= BEVEL_TO:
                return (s * c[0], c[1], max(hook_z(c[1]) - BEVEL_DROP, tyre_z(c[1]) + 0.03))
            return H(c, 0.0 if i == 0 else -CHAMFER_DEEP)
        # the flat face
        pc.flat([H(c) for c in Q], (0, 0, 1), [shade(c[0], c[1]) for c in Q])
        # the bevel round the outside
        for i in range(BEVEL_FROM - 1, BEVEL_TO + 1):
            j = i + 1
            ca, cb = HOOK[i], HOOK[j]
            nx, ny = (cb[1] - ca[1]) * -1, (cb[0] - ca[0])  # outward, for this clockwise outline
            lit_k = 18 if ny > -0.2 else -14
            pc.flat([outer(i), outer(j), H(Q[j]), H(Q[i])], (s * nx, ny, 0.45), [shade(ca[0], ca[1], lit_k), shade(cb[0], cb[1], lit_k), shade(Q[j][0], Q[j][1]), shade(Q[i][0], Q[i][1])])
            # on forward from the bevel's edge
            pa, pb = outer(i), outer(j)
            pc.flat([pa, pb, (pb[0], pb[1], pb[2] - 0.22), (pa[0], pa[1], pa[2] - 0.22)], (s * nx, ny, 0), [rgb(10), rgb(10), rgb(3), rgb(3)])
        # the inside: a chamfer, lit along the top like the real one's, then walls back to the recess
        for i in range(BEVEL_TO + 1, n):
            j = (i + 1) % n
            ca, cb = HOOK[i], HOOK[j]
            nx, ny = (cb[1] - ca[1]) * -1, (cb[0] - ca[0])
            k = rgb(150) if ny > 0.2 else (rgb(74) if ny > -0.2 else rgb(22))
            depth = 0.22
            pc.flat([H(Q[i]), H(Q[j]), outer(j), outer(i)], (s * nx, ny, 1), k)
            pc.flat([outer(i), outer(j), H(cb, -depth), H(ca, -depth)], (s * nx, ny, 0.05), [rgb(12), rgb(12), rgb(4), rgb(4)])
        # the recess: right across from the frame to the panel's end, the reflector sits on it
        xt = HOOK[-1][0]
        rec = lambda x, y: (s * x, y, tail_z(y) + RECESS_OFF)
        pc.flat([rec(1.6, PANEL_BOTTOM), rec(xt, PANEL_BOTTOM), rec(HOOK[11][0], 1.56), rec(2.25, 1.56)], (0, 0, 1), rgb(2))
        # the thin red line along the top edge
        A, B1 = Vector(outer(0)), Vector(outer(1))
        Q1 = Vector(H(Q[1]))
        off = Vector((0, 0, 0.004))
        pc.flat([tuple(A + off), tuple(B1 + off), tuple(B1 + (Q1 - B1) * 0.22 + off), tuple(A.lerp(B1, 0.1) + (Q1 - B1) * 0.22 + off)], (0, 0.3, 1), rgb(120, 12, 18))
        # from that edge forward: closes the gap up to the fin's lower edge
        C = (s * FIN_LOW[0], FIN_LOW[1], FIN_LOW[2])
        Bp = (s * XB, YB, ZB)
        pc.flat([outer(0), outer(1), Bp, C], (s * 0.4, 1, 0.2), rgb(6))
        # the side behind the fender, seen from the side: black, from the arch to the beam's outer edge, stopping behind the tyre
        side = [outer(1), outer(2), outer(3), (s * 3.47, 1.27, tyre_z(1.27) + 0.02), (s * 3.58, 1.70, tyre_z(1.70) + 0.02), Bp]
        pc.flat(side, (s, 0, 0), [rgb(14), rgb(12), rgb(8), rgb(4), rgb(4), rgb(6)])


def make_cavity(pc):
    """The black behind the panel, right across: you see it in the slits at the panel's ends. The strip between the panel and the frame's top."""
    xw = 3.46
    z = lambda y: tail_z(y) + OFF_WALL
    pc.flat([(-3.22, Y_PANEL_TOP + 0.09, z(Y_PANEL_TOP + 0.09)), (3.22, Y_PANEL_TOP + 0.09, z(Y_PANEL_TOP + 0.09)), (xw, 2.36, z(2.36)), (xw, PANEL_BOTTOM - 0.01, z(PANEL_BOTTOM)), (-xw, PANEL_BOTTOM - 0.01, z(PANEL_BOTTOM)), (-xw, 2.36, z(2.36))], (0, 0, 1), rgb(2))
    # under the panel's lower edge, over the frame: flat black
    xs = OUTER_R[0][0]
    yt = PANEL_BOTTOM + 0.01
    xr = 1.62
    zf = lambda y: tail_z(y) + RECESS_OFF
    pc.flat([(-xr, yt, zf(yt)), (xr, yt, zf(yt)), (xs + 0.02, OUTER_R[0][1], zf(OUTER_R[0][1])), (-xs - 0.02, OUTER_R[0][1], zf(OUTER_R[0][1]))], (0, 0, 1), rgb(2))


def make_plate_base(pc):
    """The solid plate: a rim and a face, rounded corners, parallel to the wall (see PLATE_Y)."""
    k = 1 / math.sqrt(1 + LEANT * LEANT)  # how much of the wall's length is height

    def outline(inset):
        hw, hh = PLATE_W / 2 - inset, PLATE_H / 2 - inset
        r = max(0.01, PLATE_R - (inset - PLATE_INSET))
        pts = []
        for cx, cy, a0 in ((hw - r, hh - r, 0), (r - hw, hh - r, 90), (r - hw, r - hh, 180), (hw - r, r - hh, 270)):
            for t in range(4):
                a = math.radians(a0 + 30 * t)
                pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        return pts

    def P(c):
        y = PLATE_Y + c[1] * k
        return (c[0], y, tail_z(y) + PLATE_BACK)
    rim, face = outline(PLATE_INSET), outline(PLATE_INSET + PLATE_RIM)
    pc.flat([P(c) for c in face], (0, 0, 1), rgb(222, 224, 228))
    ia, ib = [pc.v(P(c)) for c in rim], [pc.v(P(c)) for c in face]
    m = len(rim)
    for i in range(m):
        j = (i + 1) % m
        pc.face([ia[i], ia[j], ib[j], ib[i]], (0, 0, 1), rgb(128, 132, 138), False)


# ---- the paint's part list ---------------------------------------------------------------------------------------
def make_panel(pc):
    """Hard flat facets in the paint's colour, darker toward the outer ends by vertex colour (as the real one falls away into shadow): the lit lip, the raised centre, its slanted sides, the face leaning in, folding forward to its end, and the pale fins."""
    def P(x, y, off=None):
        return (x, y, tail_z(y) + (face_off(y) if off is None else off))

    def end_off(x, y):
        """The face from the fold out to its end."""
        return lerp(face_off(y), OFF_END, clamp01((x - X_FOLD) / (X_END_BOT - X_FOLD)))
    Yt = Y_LIP - 0.008
    xe0, xe1 = X_END_TOP, X_END_BOT
    # the lit lip under the black block: it tilts up to the sky, its lower edge the rearmost thing here
    pc.flat([P(-X_LIP, Y_PANEL_TOP, OFF_LIP_TOP), P(X_LIP, Y_PANEL_TOP, OFF_LIP_TOP), P(X_LIP, Y_LIP, OFF_LIP), P(-X_LIP, Y_LIP, OFF_LIP)], (0, 0.6, 1), grey(0.98))
    # the raised centre: its top meets the lip; flat, then a slanted side each way
    ft, fb = (1.40, Yt), (1.78, PANEL_BOTTOM)
    rt, rb = (1.15, 2.72), (1.40, PANEL_BOTTOM)
    r = OFF_RAISED
    pc.flat([P(-ft[0], ft[1], OFF_LIP), P(ft[0], ft[1], OFF_LIP), P(rt[0], rt[1], r), P(-rt[0], rt[1], r)], (0, 1, 1), grey(0.86))
    pc.flat([P(-rt[0], rt[1], r), P(rt[0], rt[1], r), P(rb[0], rb[1], r), P(-rb[0], rb[1], r)], (0, 0, 1), grey(1.0))
    pc.flat([P(-rb[0], PANEL_BOTTOM, r), P(rb[0], PANEL_BOTTOM, r), P(rb[0], PANEL_BOTTOM - 0.008, OFF_WALL), P(-rb[0], PANEL_BOTTOM - 0.008, OFF_WALL)], (0, -1, 0.2), grey(0.2))
    for s in (-1, 1):
        # the lip's underside: a sharp step in to the face
        pc.flat([P(s * ft[0], Y_LIP, OFF_LIP), P(s * X_LIP, Y_LIP, OFF_LIP), P(s * xe0, Yt, OFF_END), P(s * X_FOLD, Yt), P(s * ft[0], Yt)], (0, -1, 0.2), [grey(0.3), grey(0.16), grey(0.12), grey(0.22), grey(0.3)])
        # the slanted side of the raised centre
        pc.flat([P(s * ft[0], ft[1]), P(s * fb[0], fb[1]), P(s * rb[0], rb[1], r), P(s * rt[0], rt[1], r)], (s, 0, 1), [grey(0.8), grey(0.72), grey(0.88), grey(0.92)])
        # the face: from the raised centre to the fold, leaning in and going dark
        pc.flat([P(s * ft[0], ft[1]), P(s * X_FOLD, Yt), P(s * X_FOLD, PANEL_BOTTOM), P(s * fb[0], fb[1])], (0, 0, 1), [grey(0.86), grey(0.66), grey(0.46), grey(0.72)])
        # the fold to the end: darker still
        pc.flat([P(s * X_FOLD, Yt), P(s * xe0, Yt, OFF_END), P(s * xe1, PANEL_BOTTOM, OFF_END), P(s * X_FOLD, PANEL_BOTTOM)], (s * 0.5, 0, 1), [grey(0.66), grey(0.34), grey(0.12), grey(0.46)])
        # its end, running forward: you see it in the slit
        pc.flat([P(s * xe0, Yt, OFF_END), P(s * xe1, PANEL_BOTTOM, OFF_END), P(s * xe1, PANEL_BOTTOM, OFF_WALL), P(s * xe0, Yt, OFF_WALL)], (s, 0, 0.3), grey(0.08))
        # the lower edge, forward to the black: a sharp shadow line
        for xa, xb, oa, ob in ((rb[0], fb[0], r, None), (fb[0], X_FOLD, None, None), (X_FOLD, xe1, None, OFF_END)):
            pc.flat([P(s * xa, PANEL_BOTTOM, oa), P(s * xb, PANEL_BOTTOM, ob), P(s * xb, PANEL_BOTTOM - 0.008, OFF_WALL), P(s * xa, PANEL_BOTTOM - 0.008, OFF_WALL)], (0, -1, 0.2), grey(0.16))
        # the pale fin: the fender's rear closure, from the shelf's corner flaring out to the widest point
        T = (s * XT, YTE, ZT - 0.002)
        Bp = (s * XB, YB, ZB)
        T2 = (s * FIN_TOP[0], FIN_TOP[1], FIN_TOP[2])
        C = (s * FIN_LOW[0], FIN_LOW[1], FIN_LOW[2])
        pc.flat([T, Bp, C, T2], (s * 0.6, 0.05, 1), [grey(0.98), grey(0.84), grey(0.72), grey(0.9)])


# ---- the nose --------------------------------------------------------------------------------------------------------
NOSE_Y = 1.95  # RoadsterGeometry: the hood's front edge
Z_NOSE = -8.0
def nose_z(x, y, back=0.0):
    """z of the nose's section at (x, y): RoadsterGeometry's endWarp at ZNOSE, plus how far it lies back."""
    return Z_NOSE + 0.08 * min(1.0, abs(x) / 2.2) ** 4 + 0.26 * max(0.0, NOSE_Y - y) + back


def nose_x(y):
    """x of the silver corner's edge at height y (RoadsterGeometry: the hood's corner to D at ZNOSE)."""
    return 2.2 + 0.18 * (NOSE_Y - y) / (NOSE_Y - 0.98)


def make_mouth(pc):
    """The black under the light bar, with the sheet's depth: a smooth band leaning back, the intake set deep behind it, a lip, the thin splitter jutting out with kinks at its
    corners. The silver corners stand proud of all of it (RoadsterGeometry: the cap's recess). Metal, white Part.Color, the shades are vertex colours, as the back's."""
    def back(y):  # the cap's recess at y
        return 0.32 * max(0.0, min(1.0, (NOSE_Y - 0.12 - y) / 0.6))
    def S(x, y, off=0.0):
        return (x, y, nose_z(x, y, back(y) + off))
    y_band, y_in_top, y_in_bot, y_lip = NOSE_Y - 0.14, NOSE_Y - 0.4, 0.84, 0.70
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
    for y in (1.33, 1.2, 1.07, 0.94):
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
    for maker in (make_frame, make_header, make_cells, make_bells, make_tips, make_cavity, make_plates, make_plate_base):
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
