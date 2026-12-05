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
# upside-down U (chamfered shoulders, four rings, a ledge), its legs stopping where the cells do. The cells cave in. NOTHING under them: no lower band, no lower frame, a black wall far in, then the road. (The fourth and fifth versions. The sixth closes the frame, as the user's rear shot has it.)
# 2026-11-05, the sixth version (user: "make back and top shape of car 1:1 with last 2 images"), the rear shot from its own fitted camera: a calm lit panel with a bright middle (no hard facets on it), the frame closed by a plain dark bar, bell mouths, dividers and pipe ends in the cells.
# 2026-11-05, user: "the sides and jet in referenced image this looks way thicker and blockier vs actual refernece image which the grame is way thinner". The same outlines as the photo (the real legs measure about as wide), but
# lit faces and wide bevels read as thick blocks: the real frame is black with one hairline of light along its outer top edge, the real beams a soft satin dark with rounded edges and nothing drawn on them.
ZT, LEANT, YT = 6.9, 0.31, 3.24  # RoadsterGeometry: ZTAIL, LEANT, the shelf
XB, YB, ZB = 3.6, 2.166, 6.2  # the fender's rear edge at the arch (RoadsterGeometry: xD, yRear at ZFEND)
XT, YTE = 3.2, 3.22  # ... and at the shelf's corner (at ZT)
XK, YK, ZK = 3.386, 2.73, 6.742  # ... at the foot of the tail's short upright face (RoadsterGeometry: xD, yRear at ZTAIL, with the tail's lean)
FIN_TOP = (3.2, 3.1, 6.84)  # the pale fin's inner edge, from here (RoadsterGeometry WING_CUT.finTop)
FIN_LOW = (3.32, 2.36, 6.52)  # ... to here (WING_CUT.finLow)
# The panel
Y_PANEL_TOP = 2.96  # RoadsterGeometry REAR_OPEN_Y: the black block above it is Visuals'
Y_LIP = 2.84  # the lit lip's lower edge (rear shot and daylight photo: about 0.12 tall)
PANEL_BOTTOM = 2.17
X_LIP, X_END_TOP, X_END_BOT = 3.2, 3.2, 3.23
X_FOLD = 2.75  # where the face folds forward toward its end
OFF_LIP_TOP, OFF_LIP = -0.10, 0.0  # from the wall's plane: the lip tilts up to the sky
OFF_FACE_TOP, OFF_FACE_BOT = -0.05, -0.11  # the face under it steps in, and leans in further going down
OFF_END = -0.24  # the face's end, wrapped forward
OFF_RAISED = -0.02  # the raised centre, parallel to the wall: the plate stands on it
OFF_WALL = -0.26  # the black behind the panel
# The frame, right half, from the top of the U down its leg to the lower bar's corner. Its face is flush with the wall.
# 2026-11-05 (user: "make back and top shape of car 1:1 with last 2 images"; the rear shot, its camera fitted to 0.7 px, and the daylight photo brightened): the legs run on down to a lower bar, the frame is closed, as the photos have it. The bar is dark and plain: not the lit "grill" the user objected to on 11-04.
# Ninth version (user: "this is way too bulky and complex"): the legs come straight down onto a slim flat bar (BAR_TOP / BAR_BOT); they used to angle in to the
# sixth's tall bar's corners at y 0.46.
BAR_TOP, BAR_BOT = 0.87, 0.72
OUTER_R = [(1.64, 2.13), (2.205, 1.87), (2.29, 1.73), (2.29, BAR_BOT)]
# seventh version (user: "The back back of car why are the left and right frames so thick?"): the legs 0.08 wide (were 0.16)
INNER_R = [(1.63, 2.095), (2.18, 1.855), (2.21, 1.72), (2.21, BAR_BOT)]
# Seventh version, 2026-11-05 (user: "the back of the car instead of making it so the model goes in you added the shading your self which is weird"): NO light or shade
# painted on anywhere: each piece is one plain tone, and its form (bevels, rolls, recesses, the cells going in) is real geometry that the real light shades.
DARK = (0.045, 0.047, 0.052)  # the satin black of the frame, the cells, the bars
BEAM = (0.1, 0.103, 0.11)  # the corner beams: a shade lighter than DARK, so their bevels read (the eighth version had them body colour; black again from the ninth, as the stage photo has them)
INSIDE = (0.02, 0.02, 0.022)  # deep inside: the cells' backs, behind the panel
Y_LEDGE_TOP, Y_LEDGE, Y_CEIL, Y_CELLS = 1.66, 1.645, 1.6, 0.95
# Fourteenth version (2026-11-06, user: "also fix back you make it have some depth but not nearly enough as the actual image does"; the rear stage photo and the night photo):
# the ring band lies well in behind the frame's face, the rings are pipes standing out of it with deep black bores, the cells are deep boxes split by fins that run in to
# the back wall, with a floor, the fans far in. Until now all of it sat within 0.03 to 0.22 of the frame's face, the dividers flat strips: from any angle it read flat.
RECESS = -0.12  # the header's back plane, from the frame's face (-0.03 until the fourteenth)
TIP_PROUD = 0.08  # the rings: pipes standing this far out of the header (their mouths still 0.04 inside the frame's face)
TUBE_DEEP = 0.26  # ... their bores running this far in behind the header, black
TILE_HW = 0.21  # half the width of the header's tile round each ring (the header with the ring's hole in it)
RIB_T, RIB_IN = 0.015, 0.03  # the fins between the cells: half their thickness, how far inside the frame's face their back edges stand
BELL_IN = 0.38  # the fans' mouths this far inside the frame's face (0.22 until the fourteenth)
ZBACK = 5.72  # the cells' back wall: deep, and it runs on down between the tyres
ZWALL = 5.85  # the frame's outer walls run forward to here
CELL_W = 2.22  # wider than the opening: from straight behind its sides stay out of sight (Metal mirrors the sky at a grazing angle)
RIBS = (-1.09, 0.0, 1.09)
BELLS = (-1.64, -0.55, 0.55, 1.64)
TIPS = (-1.32, -0.42, 0.42, 1.32)
TIP_Y = 1.83
TIP_SEG = 16
R_RIM, R_IN, R_END = 0.17, 0.125, 0.105
# (TIP_OUT 0.006 until the fourteenth: the rims lay 0.006 off the header, two surfaces in one place, flickering)
# Thirteenth version (user, with the rear stage photo: "also we can see how the rings arent yellow", "they are shiny grey like what we had before"): the grey of the ninth
# version and before again. (The tenth's brass, 196, 162, 96, came off the high rear view, where the rims read gold.)
RIM_COL = (128, 122, 104)
RIM_COL_OLD = (128, 122, 104)  # the rear shot's dull bronze grey (user, 11-03: "for the exhaust pipes keep them black", about the long pipes of the time; the rims read in every photo, and "1:1" is the later word. Told the user)
BELL_SEG = 12
# The hooks and the recess
HOOK_TIP = (3.36, 2.3)  # the beam's top tip: from there the outline goes down the outer side, round the foot, along the top of the foot and up the inside
# (ninth: 2.3, under the fin's lower edge at FIN_LOW y 2.36, so the black top joining them rises from the beam to the fin; higher, it sloped down to it and faced forward)
# seventh version (user: "why are the left and right frames so thick?"): the sixth's foot ran down to y 1.0 and in to x 2.45, a block 1.2 wide over the whole tyre;
# then a slim upright 0.43 wide down the corner and a small hook in at y 1.32-1.56, so the tyre shows under it, as in the daylight photo.
# Ninth version (user: "improve the back specifically -> the engine part looks better -> but this is way too bulky and complex"; asked which part, "no preference"):
# slimmer and plainer: the upright 0.27 wide (0.41), a straight foot 0.15 tall (0.25) in to x 2.97 (2.77) with a plain rounded end, no curl back up at it.
# The same depth as before (bevel and wall: the user's "how is it flat if theres a beam", 11-04).
HOOK_CURVE = [(3.63, 2.12), (3.62, 1.76), (3.58, 1.53), (3.48, 1.4), (3.28, 1.35), (3.02, 1.35), (2.97, 1.39), (2.97, 1.46), (3.02, 1.5), (3.27, 1.5), (3.33, 1.56), (3.35, 1.9), (3.36, 2.2)]
BEVEL, BEVEL_DROP = 0.035, 0.045  # the rounded edge all round: how wide on the face, how far it falls away forward (ninth: drop 0.06 -> 0.045)
WALL_DEEP = 0.12  # (ninth, user: "needs to be slimmer": 0.2 -> 0.12, so from the chase camera its top reads thin)
BEAM_SUB = 4  # Catmull pieces a span of HOOK_CURVE (ninth, user: "Make edges proper": 2 -> 4, its rounded corners smooth, not a few flat cuts)
HOOK_Z0, HOOK_LEAN = 6.38, 0.2  # the beam's own flat plane: z at y 1, how far it comes back a stud: just behind the tyre (6.29) low down, on the wall's plane at its top tip
RECESS_OFF = -0.3  # the slot between the panel's foot and the frame's top (-0.14 until the fourteenth)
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
    """The frame's hairline: brightest over the top, still there down the legs."""
    return tuple(lerp(lo[i], hi[i], clamp01((y - 1.45) / 0.5)) for i in range(3))


def leg_face(y):
    """A flat black over the header, a soft grey down the legs: the rear shot's lit legs."""
    k = clamp01((1.75 - y) / 0.2)
    return rgb(lerp(7, 34, k) - 14 * clamp01((0.95 - y) / 0.5))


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
    """The frame, an upside-down U flush with the wall, plain black: its walls run forward into the car, a real chamfer along its outer edge that the light can catch, a flat face, a short inner return. Its legs run down to the lower bar."""
    chamfer = inset_open(OUTER, 0.014)
    ra = [(x, y, ZWALL) for x, y in OUTER]
    rb = [(x, y, F(y) - 0.014) for x, y in OUTER]
    rc = [(x, y, F(y)) for x, y in chamfer]
    rd = [(x, y, F(y)) for x, y in INNER]
    re = [(x, y, F(y) + RECESS) for x, y in INNER]  # (fourteenth: its inner walls run in to the header's plane; 0.03 in, on a 0.012 draft, until then)
    k = lambda y: DARK
    strip(pc, OUTER, ra, rb, 1, 0.0, k, k)
    strip(pc, OUTER, rb, rc, 1, 1.0, k, k)
    strip(pc, OUTER, rc, rd, 0, 1.0, k, k)
    strip(pc, INNER, rd, re, -1, 1.0, k, k)
    # the feet of the legs
    for s in (-1, 1):
        (xo, yo), (xi, yi) = OUTER_R[-1], INNER_R[-1]
        pc.flat([(s * xo, yo, F(yo) - 0.014), (s * xi, yi, F(yi)), (s * xi, yi, ZWALL), (s * xo, yo, ZWALL)], (0, -1, 0), DARK)

HOLES = []  # per ring: (x, its angles, its hole's vertices): make_header cuts the holes, make_tips stands the pipes in them


def ring_angles(cx, cy, box):
    """TIP_SEG even steps round a ring plus the directions of its tile's corners, so the tile meets its box exactly."""
    angs = [2 * math.pi * k / TIP_SEG for k in range(TIP_SEG)]
    x0, x1, y0, y1 = box
    for px, py in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)):
        a = math.atan2(py - cy, px - cx) % (2 * math.pi)
        if all(min(abs(a - b), 2 * math.pi - abs(a - b)) > 1e-3 for b in angs):
            angs.append(a)
    return sorted(angs)


def box_point(cx, cy, a, box):
    """Where the ray from the ring's centre at angle a leaves the tile's box."""
    x0, x1, y0, y1 = box
    dx, dy = math.cos(a), math.sin(a)
    ts = []
    if dx > 1e-9:
        ts.append((x1 - cx) / dx)
    if dx < -1e-9:
        ts.append((x0 - cx) / dx)
    if dy > 1e-9:
        ts.append((y1 - cy) / dy)
    if dy < -1e-9:
        ts.append((y0 - cy) / dy)
    t = min(ts)
    return (cx + dx * t, cy + dy * t)


def face_unique(pc, idx, facing, col, smooth=False):
    """A face through these vertices, a corner given twice in a row dropped (a tile touching its ring)."""
    out = []
    for i in idx:
        if not out or (pc.co[i] - pc.co[out[-1]]).length > 1e-7:
            out.append(i)
    while len(out) > 1 and (pc.co[out[0]] - pc.co[out[-1]]).length <= 1e-7:
        out.pop()
    if len(out) >= 3:
        pc.face(out, facing, col, smooth)


def make_header(pc):
    """Inside the top of the U: the plane the rings stand out of, RECESS in from the frame's face (fourteenth version: 0.12, 0.03 until then), a round hole for each ring
    (a tile round each, from the hole out to a box; between the tiles and out to the U's shoulders plain faces through every point the tiles have on their sides, so no
    cracks); then the ledge right across, its top running from the header's plane out to the face (it faces up: the real light draws it as a line under the rings)."""
    z = lambda y: F(y) + RECESS
    P = lambda x, y: (x, y, z(y))
    y0, y1 = Y_LEDGE_TOP, INNER_R[0][1]
    HOLES.clear()
    sides = []
    for cx in TIPS:
        box = (cx - TILE_HW, cx + TILE_HW, y0, y1)
        angs = ring_angles(cx, TIP_Y, box)
        hole = [pc.v(P(cx + R_RIM * math.cos(a), TIP_Y + R_RIM * math.sin(a))) for a in angs]
        edge = []
        for k, a in enumerate(angs):
            bx, by = box_point(cx, TIP_Y, a, box)
            h = pc.co[hole[k]]
            edge.append(hole[k] if abs(bx - h.x) < 1e-6 and abs(by - h.y) < 1e-6 else pc.v(P(bx, by)))
        n = len(angs)
        for k in range(n):
            m = (k + 1) % n
            face_unique(pc, [hole[k], hole[m], edge[m], edge[k]], (0, 0, 1), DARK)
        HOLES.append((cx, angs, hole))
        on = lambda xb: sorted({(round(pc.co[i].x, 7), round(pc.co[i].y, 7)) for i in edge if abs(pc.co[i].x - xb) < 1e-6}, key=lambda q: q[1])
        sides.append((box, on(box[0]), on(box[1])))
    sides.sort(key=lambda t: t[0][0])
    # the plain parts: the left end (the U's shoulder down to the ledge), between each pair of tiles, the right end
    right_end = [(INNER_R[0][0], y1), INNER_R[1], INNER_R[2], (INNER_R[2][0], y0)]
    left_end = [(-x, y) for x, y in reversed(right_end)]
    pc.flat([P(x, y) for x, y in left_end] + [P(x, y) for x, y in reversed(sides[0][1])], (0, 0, 1), DARK)
    for a, b in zip(sides, sides[1:]):
        pc.flat([P(x, y) for x, y in a[2]] + [P(x, y) for x, y in reversed(b[1])], (0, 0, 1), DARK)
    pc.flat([P(x, y) for x, y in sides[-1][2]] + [P(x, y) for x, y in right_end], (0, 0, 1), DARK)
    xb = INNER_R[3][0]
    pc.flat([(-xb, Y_LEDGE_TOP, z(Y_LEDGE_TOP)), (xb, Y_LEDGE_TOP, z(Y_LEDGE_TOP)), (xb, Y_LEDGE, F(Y_LEDGE)), (-xb, Y_LEDGE, F(Y_LEDGE))], (0, 1, 0.4), DARK)
    pc.flat([(-xb, Y_LEDGE, F(Y_LEDGE)), (xb, Y_LEDGE, F(Y_LEDGE)), (xb, Y_CEIL, F(Y_CEIL) - 0.01), (-xb, Y_CEIL, F(Y_CEIL) - 0.01)], (0, 0, 1), DARK)

def make_cells(pc):
    """The cells cave in: the ceiling runs from the ledge deep into the car, thin dividers stand part way in, straight down onto the lower bar, behind them the black wall (Visuals' part RearHole)."""
    w = CELL_W
    xb = INNER_R[3][0]
    zc = F(Y_CEIL) - 0.01
    pc.flat([(-xb, Y_CEIL, zc), (xb, Y_CEIL, zc), (w, Y_CEIL, ZBACK), (-w, Y_CEIL, ZBACK)], (0, -1, 0), INSIDE)
    # the fins between the cells (fourteenth version): thin walls from just inside the frame's face all the way in to the back wall, so from any angle you see down
    # their sides into the cells (until then a flat strip 0.028 wide, 0.12 in: no depth at all)
    for x in RIBS:
        h = RIB_T
        z = lambda y: F(y) - RIB_IN
        pc.flat([(x - h, Y_CEIL, z(Y_CEIL)), (x + h, Y_CEIL, z(Y_CEIL)), (x + h, BAR_TOP, z(BAR_TOP)), (x - h, BAR_TOP, z(BAR_TOP))], (0, 0, 1), DARK)
        for s in (-1, 1):
            xs = x + s * h
            pc.flat([(xs, Y_CEIL, z(Y_CEIL)), (xs, BAR_TOP, z(BAR_TOP)), (xs, BAR_TOP, ZBACK), (xs, Y_CEIL, ZBACK)], (s, 0, 0), DARK)
    # the outer cells' side walls: the frame's legs run on in to the back wall; and the cells' floor, from the lower bar's top in to the back wall
    for s in (-1, 1):
        xs = s * xb
        zr = lambda y: F(y) + RECESS
        pc.flat([(xs, Y_CEIL, zr(Y_CEIL)), (xs, BAR_TOP, zr(BAR_TOP)), (xs, BAR_TOP, ZBACK), (xs, Y_CEIL, ZBACK)], (-s, 0, 0), INSIDE)
    pc.flat([(-xb, BAR_TOP, F(BAR_TOP) - 0.12), (xb, BAR_TOP, F(BAR_TOP) - 0.12), (w, BAR_TOP, ZBACK), (-w, BAR_TOP, ZBACK)], (0, 1, 0), INSIDE)

def make_lower_bar(pc):
    """The bar across the bottom of the box, between the legs: ninth version (user: "this is way too bulky and complex"), slim and plain: 0.15 tall, flat on top (the
    sixth's was up to 0.58 tall with a raised middle, a ledge 0.3 deep and the dividers' feet flaring onto it). A short top running into the cells (faces up: the real light
    finds its edge), its underside running back into the dark. It closes the frame."""
    xi = INNER_R[-1][0]
    pc.flat([(-xi, BAR_TOP, F(BAR_TOP)), (xi, BAR_TOP, F(BAR_TOP)), (xi, BAR_BOT, F(BAR_BOT)), (-xi, BAR_BOT, F(BAR_BOT))], (0, 0, 1), DARK)
    pc.flat([(-xi, BAR_TOP, F(BAR_TOP)), (xi, BAR_TOP, F(BAR_TOP)), (xi, BAR_TOP, F(BAR_TOP) - 0.12), (-xi, BAR_TOP, F(BAR_TOP) - 0.12)], (0, 1, 0), DARK)
    pc.flat([(-xi, BAR_BOT, F(BAR_BOT)), (xi, BAR_BOT, F(BAR_BOT)), (xi, BAR_BOT, ZBACK), (-xi, BAR_BOT, ZBACK)], (0, -1, 0), INSIDE)

def make_bells(pc):
    """What sits in the cells: four round bell mouths far in, one plain dark tone, smooth, so their lower lips catch the real light; a small ring high up inside."""
    cy = 1.24
    n = BELL_SEG
    for cx in BELLS:
        z0 = F(cy) - BELL_IN
        z1 = z0 - 0.14
        def ring(r, z, dy=0.0):
            return [pc.v((cx + r * math.cos(2 * math.pi * k / n), cy + dy + r * math.sin(2 * math.pi * k / n), z)) for k in range(n)]
        outer, mid, inner = ring(0.25, z0), ring(0.205, z0 - 0.02), ring(0.12, z1, 0.06)
        for k in range(n):
            m = (k + 1) % n
            pc.face([outer[k], outer[m], mid[m], mid[k]], (0, 0, 1), DARK, True)
            pc.face([mid[k], mid[m], inner[m], inner[k]], (0, 0, 1), DARK, True)
        pc.flat([pc.co[i] for i in inner], (0, 0, 1), INSIDE)
        ra, rb = ring(0.07, z1 + 0.002, 0.08), ring(0.052, z1 + 0.002, 0.08)
        for k in range(n):
            m = (k + 1) % n
            pc.face([ra[k], ra[m], rb[m], rb[k]], (0, 0, 1), DARK, True)

def make_tips(pc):
    """The rings (fourteenth version): pipes standing TIP_PROUD out of the header's holes, in the rims' dull bronze grey (a colour, not a painted light), their bores black
    and TUBE_DEEP in behind the header. Until then a lip lying 0.006 off the header and a bore 0.16 deep."""
    rim = rgb(*RIM_COL)
    for x, angs, hole in HOLES:
        def ring(r, dz):
            out = []
            for a in angs:
                y = TIP_Y + r * math.sin(a)
                out.append(pc.v((x + r * math.cos(a), y, F(y) + RECESS + dz)))
            return out
        r_out, r_in, r_end = ring(R_RIM, TIP_PROUD), ring(R_IN, TIP_PROUD), ring(R_END, -TUBE_DEEP)
        n = len(angs)
        for k in range(n):
            m = (k + 1) % n
            a = angs[k] + ((angs[m] - angs[k]) % (2 * math.pi)) / 2
            c, sn = math.cos(a), math.sin(a)
            pc.face([hole[k], hole[m], r_out[m], r_out[k]], (c, sn, 0), rim, True)  # the pipe's outside, from the hole out
            pc.face([r_out[k], r_out[m], r_in[m], r_in[k]], (0, 0, 1), rim, False)  # its rim
            pc.face([r_in[k], r_in[m], r_end[m], r_end[k]], (-c, -sn, 0.2), DARK, True)  # the bore
        pc.flat([pc.co[i] for i in r_end], (0, 0, 1), INSIDE)

def tyre_z(y):
    """How far back the rear tyre reaches at height y (RoadsterGeometry: ZR 5, radius 1.3, centre 1.3)."""
    return 5.0 + math.sqrt(max(0.0, 1.69 - (y - 1.3) ** 2))


def catmull(points, sub):
    """An open Catmull-Rom curve through the points, `sub` pieces a span."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = Vector(points[max(i - 1, 0)]), Vector(points[i]), Vector(points[i + 1]), Vector(points[min(i + 2, n - 1)])
        for k in range(sub):
            t = k / sub
            q = 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
            out.append((q.x, q.y))
    out.append(tuple(points[-1]))
    return out


def inset_closed(poly, d):
    """Offset a closed clockwise line to its right, inward."""
    out = []
    n = len(poly)
    for i in range(n):
        p0, p1, p2 = Vector(poly[i - 1]), Vector(poly[i]), Vector(poly[(i + 1) % n])
        a, b = (p1 - p0).normalized(), (p2 - p1).normalized()
        na, nb = Vector((a.y, -a.x)), Vector((b.y, -b.x))
        q = p1 + (na + nb).normalized() * (d / max(0.5, (na + nb).normalized().dot(na)))
        out.append((q.x, q.y))
    return out


# ---- the back's corners ------------------------------------------------------------------------------------------------
# Thirteenth version (2026-11-06; the user, after playing the twelfth: "the back of car doesnt have the holes on side instead of a black decal"; with the rear stage
# photo: "you can see the gaps on side", "i dont like how the bottom left and right sides of back stick out its one thin pieces as you can see too", "you can clearly see
# the frame is super thin but the left and right back is thick"). Under each end of the panel the real car is OPEN: a dark gap between the exhaust's frame and the
# body's corner, and the corner itself is one thin piece. Until now each corner was one thick black mass: a beam (a 0.27 wide upright, a 0.035 bevel, a 0.12 wall,
# a foot curling in over the tyre), a flat black plate filling the gap at the wall's plane (the "decal"), a flat black side behind the fender and a black top to the fin.
# Now: ONE thin piece each side, an upside-down L about as thin as the frame's legs: a leg down the body's outer corner, an arm along under the panel's foot (the red
# reflector on it, Visuals' RearReflector); between the arm, the leg and the frame's leg the gap is open into the car: the tyre's back, and a black wall far in where the
# tyre isn't. From the side, between the fender's rear edge and the piece, the same opening shows as a dark slot (the night photo's).
CORNER_Z0, CORNER_LEAN = 6.37, 0.15  # the piece's own plane: z at y 1.3 (the tyre's rearmost point is 6.3 there), coming back 0.15 a stud going up
CORNER_T = 0.05  # how thick it is: its walls run this far forward from its face
LEG_IN, LEG_OUT, LEG_BOT = 3.44, 3.6, 0.85  # the leg: 0.16 wide, from x 3.44 out to the body's widest point (the fender's rear edge at the arch, 3.6), down to y 0.85
ARM_IN, ARM_BOT, ARM_TOP = 2.5, 1.98, 2.12  # the arm: 0.14 tall, in to x 2.5 (the frame's leg is at 2.29), its top just under the panel's foot (2.17)
GAP_WALL_Z = 5.86  # the black wall far inside the gap, just behind the end of the frame's outer walls (ZWALL 5.85)
GAP_CEIL_Y = PANEL_BOTTOM - 0.01  # the gap's ceiling, level with the bottom edge of the black behind the panel (make_cavity)


def corner_z(y):
    return CORNER_Z0 + CORNER_LEAN * (y - 1.3)


def arc(cx, cy, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * k / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * k / n))) for k in range(n + 1)]


def corner_outline():
    """The L, right side, seen from behind (x to the right, y up), clockwise: along the arm's top out to the outer corner, down the leg's outside, round its foot, up
    its inside, a fillet into the arm's underside, back along it, round the arm's inner end. Every end and corner rounded."""
    ra = (ARM_TOP - ARM_BOT) / 2
    rl = (LEG_OUT - LEG_IN) / 2
    ro, rf = 0.06, 0.05
    ym = (ARM_TOP + ARM_BOT) / 2
    pts = []
    pts += arc(LEG_OUT - ro, ARM_TOP - ro, ro, 90, 0, 4)  # the outer top corner (from the arm's top)
    pts += arc((LEG_IN + LEG_OUT) / 2, LEG_BOT + rl, rl, 0, -180, 8)  # the leg's foot
    pts += arc(LEG_IN - rf, ARM_BOT - rf, rf, 0, 90, 4)  # the fillet where the leg meets the arm's underside
    pts += arc(ARM_IN + ra, ym, ra, 270, 90, 8)  # the arm's inner end
    out = []
    for p in pts:
        if not out or (abs(out[-1][0] - p[0]) > 1e-6 or abs(out[-1][1] - p[1]) > 1e-6):
            out.append(p)
    if abs(out[0][0] - out[-1][0]) < 1e-6 and abs(out[0][1] - out[-1][1]) < 1e-6:
        out.pop()
    return out


def make_corners(pc):
    """See the block above: per side one thin L (BEAM, a shade lighter than DARK so its form reads), its face on its own plane, walls CORNER_T deep all round
    (smooth, so the rounded ends shade round), a dark back. Then the gap's black wall far in and its ceiling."""
    outline = corner_outline()
    n = len(outline)
    for s in (-1, 1):
        face = [pc.v((s * x, y, corner_z(y))) for x, y in outline]
        back = [pc.v((s * x, y, corner_z(y) - CORNER_T)) for x, y in outline]
        pc.face(face, (0, 0, 1), BEAM)
        pc.face(list(reversed(back)), (0, 0, -1), DARK)
        for i in range(n):
            j = (i + 1) % n
            (xa, ya), (xb, yb) = outline[i], outline[j]
            # clockwise outline: outward is to the left of each edge
            pc.face([face[i], face[j], back[j], back[i]], (s * -(yb - ya), (xb - xa), 0), BEAM, True)
        # the black wall far inside the gap where the tyre isn't: from the frame's leg and shoulder out past the tyre's inner face (2.53, it hides the rest)
        wall = [(1.64, GAP_CEIL_Y), (2.6, GAP_CEIL_Y), (2.6, BAR_BOT), (OUTER_R[3][0], BAR_BOT), (OUTER_R[2][0], OUTER_R[2][1]), (OUTER_R[1][0], OUTER_R[1][1]), (OUTER_R[0][0], OUTER_R[0][1])]
        pc.face([pc.v((s * x, y, GAP_WALL_Z)) for x, y in wall], (0, 0, 1), INSIDE)
        # its ceiling, from that wall back to the black behind the panel (its bottom edge, OFF_WALL), over the part of the gap where the tyre isn't
        zc = tail_z(GAP_CEIL_Y) + OFF_WALL
        pc.flat([(s * 1.64, GAP_CEIL_Y, GAP_WALL_Z), (s * 2.5, GAP_CEIL_Y, GAP_WALL_Z), (s * 2.5, GAP_CEIL_Y, zc), (s * 1.64, GAP_CEIL_Y, zc)], (0, -1, 0), INSIDE)


def make_cavity(pc):
    """The black behind the panel, right across: you see it in the slits at the panel's ends. The strip between the panel and the frame's top."""
    xw = 3.46
    z = lambda y: tail_z(y) + OFF_WALL
    pc.flat([(-3.22, Y_PANEL_TOP + 0.09, z(Y_PANEL_TOP + 0.09)), (3.22, Y_PANEL_TOP + 0.09, z(Y_PANEL_TOP + 0.09)), (xw, 2.36, z(2.36)), (xw, PANEL_BOTTOM - 0.01, z(PANEL_BOTTOM)), (-xw, PANEL_BOTTOM - 0.01, z(PANEL_BOTTOM)), (-xw, 2.36, z(2.36))], (0, 0, 1), INSIDE)
    xs = OUTER_R[0][0]
    yt = PANEL_BOTTOM + 0.01
    xr = 1.64
    zf = lambda y: tail_z(y) + RECESS_OFF
    pc.flat([(-xr, yt, zf(yt)), (xr, yt, zf(yt)), (xs + 0.02, OUTER_R[0][1], zf(OUTER_R[0][1])), (-xs - 0.02, OUTER_R[0][1], zf(OUTER_R[0][1]))], (0, 0, 1), INSIDE)

def make_plate_base(pc):
    """The solid plate: a rim and a face, rounded corners, parallel to the wall (see PLATE_Y). Then the black that closes the panel's ends and foot to the wall behind."""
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
        # (eleventh: upright on the upright face; it leaned with the wall until then, PLATE_BACK from its plane, k its height share)
        return (c[0], PLATE_Y + c[1], FACE_Z + PLATE_STAND)
    rim, face = outline(PLATE_INSET), outline(PLATE_INSET + PLATE_RIM)
    pc.flat([P(c) for c in face], (0, 0, 1), rgb(222, 224, 228))
    ia, ib = [pc.v(P(c)) for c in rim], [pc.v(P(c)) for c in face]
    m = len(rim)
    for i in range(m):
        j = (i + 1) % m
        pc.face([ia[i], ia[j], ib[j], ib[i]], (0, 0, 1), rgb(128, 132, 138), False)
    # Eleventh version (user: "add a frame for the license plate too"): a satin black frame round it, standing proud of the plate and of Visuals' picture
    # (FIT.plateZ 6.75, its face 6.76): the face FRAME_W wide, a wall in to the plate's face, a wall out and back toward the panel. Its inner edge just inside
    # the picture's own edge, so the frame covers that edge. Real depth, one plain tone (no light drawn on it).
    zf = FACE_Z + PLATE_STAND + FRAME_PROUD
    inner, outer = outline(FRAME_IN), outline(-FRAME_W)

    def Pz(c, z):
        return (c[0], PLATE_Y + c[1], z)
    fi = [pc.v(Pz(c, zf)) for c in inner]
    fo = [pc.v(Pz(c, zf)) for c in outer]
    wi = [pc.v(Pz(c, FACE_Z + PLATE_STAND)) for c in inner]
    wo = [pc.v(Pz(c, zf - FRAME_DEPTH)) for c in outer]
    n = len(inner)
    for i in range(n):
        j = (i + 1) % n
        pc.face([fo[i], fo[j], fi[j], fi[i]], (0, 0, 1), FRAME_COL, False)  # the face
        cx, cy = (inner[i][0] + inner[j][0]) / 2, (inner[i][1] + inner[j][1]) / 2
        pc.face([fi[i], fi[j], wi[j], wi[i]], (-cx, -cy, 0), FRAME_COL, False)  # in to the plate, facing its middle
        ox, oy = (outer[i][0] + outer[j][0]) / 2, (outer[i][1] + outer[j][1]) / 2
        pc.face([fo[i], fo[j], wo[j], wo[i]], (ox, oy, 0), FRAME_COL, False)  # the outside, facing out
    # the panel's foot and ends, closed back to the wall: black (in the panel's own material they mirrored the sky)
    xs = row_xs(PANEL_BOTTOM)  # (the face's own foot columns)
    for a, b in zip(xs, xs[1:]):
        pa, pb = face_point(a, PANEL_BOTTOM), face_point(b, PANEL_BOTTOM)
        pc.flat([pa, pb, (pb[0], pb[1] - 0.008, tail_z(pb[1]) + OFF_WALL), (pa[0], pa[1] - 0.008, tail_z(pa[1]) + OFF_WALL)], (0, -1, 0.2), INSIDE)
    for s in (-1, 1):
        ys = panel_ys()
        for a, b in zip(ys, ys[1:]):
            pa, pb = panel_point(s * 3.2, a), panel_point(s * 3.2, b)
            pc.flat([pa, pb, (pb[0], pb[1], tail_z(pb[1]) + OFF_WALL), (pa[0], pa[1], tail_z(pa[1]) + OFF_WALL)], (s, 0, 0.3), INSIDE)



# ---- the paint's part list ---------------------------------------------------------------------------------------
def patch_x(y):
    """The bright middle's edge, right half (rear shot: x 1.64 at the panel's top, 2.3 at its foot, curving out)."""
    t = clamp01((Y_LIP - y) / (Y_LIP - PANEL_BOTTOM))
    return lerp(1.64, 2.3, t * t * 0.55 + t * 0.45)


# Eleventh version (user: "1:1 with" the high rear view and the night photo): under the lip the face stands UPRIGHT down to ROLL_Y, then rolls in a little to its foot.
# In every one of the user's photos it's a light body-colour panel round the plate; ours leaned in 22 to 31 degrees (the wall's 0.31 a stud and a roll on top), so it
# faced the road and read black. Upright it faces straight back and takes the light as the photos' does. The plate stands upright on it (PLATE_STAND, Visuals FIT.plateZ).
FACE_Z = ZT - LEANT * (YT - Y_LIP) + OFF_FACE_TOP  # 6.726: the upright face's z, the lip's lower edge 0.05 behind it
ROLL_Y, ROLL_IN = 2.3, 0.06
PLATE_STAND = 0.012  # the solid plate's face stands this proud of the upright face (further back, +z)
# the plate's frame (eleventh, user: "add a frame for the license plate too"): its inner edge FRAME_IN inside the plate's outline (over the picture's edge),
# FRAME_W wide outside it, its face FRAME_PROUD in front of the plate's (0.012 in front of Visuals' picture), FRAME_DEPTH deep on the outside
FRAME_IN, FRAME_W, FRAME_PROUD, FRAME_DEPTH = 0.005, 0.055, 0.034, 0.045
FRAME_COL = (0.085, 0.087, 0.094)  # satin black, a shade over DARK so its form reads


def panel_off(x, y):
    """How far the panel's face lies in front of the wall's plane at (x, y): upright, rolling in a little toward its foot, wrapping forward round each end."""
    zf = FACE_Z
    if y < ROLL_Y:
        t = clamp01((ROLL_Y - y) / (ROLL_Y - PANEL_BOTTOM))
        zf -= ROLL_IN * t * t
    roll = zf - tail_z(y)
    u = clamp01((abs(x) - 2.15) / (X_END_BOT - 2.15))
    return roll + (OFF_END - roll) * (u * u * (3 - 2 * u))


def panel_xs():
    return [-3.2, -3.12, -3.0, -2.84, -2.62, -2.38, -2.15, -1.5, -0.75, 0.0, 0.75, 1.5, 2.15, 2.38, 2.62, 2.84, 3.0, 3.12, 3.2]


def panel_ys():
    # (eleventh: more rows near the foot, where the face's ends sweep in)
    return [Y_LIP - 0.008, 2.74, 2.64, 2.54, 2.44, 2.36, 2.3, 2.25, 2.21, 2.19, PANEL_BOTTOM]


# Thirteenth version (the user: "the back of car doesnt have the holes on side instead of a black decal"; the rear stage photo and the daylight photo straight from behind:
# the light panel runs right out to the corners, its ends darker only because they turn forward): the body-colour face is the whole width again, its ends wrapping
# forward (panel_off) so the real light darkens them. The eleventh version stopped the light face at a quarter ellipse (2.15 under the lip, 1.5 at its foot) and laid the
# same surface on out to the corner in black: a black decal.
FACE_COLS = [0.0, 0.6, 1.2, 1.7, 2.15, 2.4, 2.62, 2.82, 2.98, 3.1]  # the face's columns, |x|, inside its end; the wrap (2.15 to the end) gets the closest ones


def outer_end(y):
    Yt = Y_LIP - 0.008
    return lerp(X_END_TOP, X_END_BOT, clamp01((Yt - y) / (Yt - PANEL_BOTTOM)))


def face_point(x, y):
    return (x, y, tail_z(y) + panel_off(x, y))


def row_xs(y):
    """Every column at height y, left corner to right corner (shared by the face, the lip's underside and the foot's closure, so no cracks)."""
    xo = outer_end(y)
    right = [c for c in FACE_COLS if c < xo - 0.02] + [xo]
    return [-x for x in reversed(right[1:])] + right


def panel_point(x, y):
    """A point of the face: x given at full width (+-3.2), narrowed to the face's end at that height."""
    Yt = Y_LIP - 0.008
    xe = lerp(X_END_TOP, X_END_BOT, clamp01((Yt - y) / (Yt - PANEL_BOTTOM)))
    xx = x / 3.2 * xe
    return (xx, y, tail_z(y) + panel_off(xx, y))


def make_panel(pc):
    """Seventh version (user: "the back of the car instead of making it so the model goes in you added the shading your self which is weird"): one plain body-colour surface with
    real depth, nothing painted on. Under the lip the face rolls in toward its foot, and toward each end it wraps forward round the corner; smooth shading, so the real
    light gives it its bright top and its darker foot and ends, as on the real car. Then the pale fins, plain."""
    Wc = grey(1.0)
    def P(x, y, o):
        return (x, y, tail_z(y) + o)
    Yt = Y_LIP - 0.008
    # the lip under the black block: it tilts up to the sky
    pc.flat([P(-X_LIP, Y_PANEL_TOP, OFF_LIP_TOP), P(X_LIP, Y_PANEL_TOP, OFF_LIP_TOP), P(X_LIP, Y_LIP, OFF_LIP), P(-X_LIP, Y_LIP, OFF_LIP)], (0, 0.6, 1), Wc)
    # its underside: a sharp step in to the face, full width (its lower edge on the face's top columns, so no cracks)
    xs, ys = row_xs(Yt), panel_ys()
    xo = outer_end(Yt)
    top = [face_point(x, Yt) for x in xs]
    lipv = [P(x / xo * X_LIP, Y_LIP, OFF_LIP) for x in xs]
    for a in range(len(xs) - 1):
        pc.flat([lipv[a], lipv[a + 1], top[a + 1], top[a]], (0, -1, 0.2), Wc)
    # the face, corner to corner: one grid, shared corners, smooth
    idx = [[pc.v(face_point(x, y)) for x in row_xs(y)] for y in ys]
    for r in range(len(ys) - 1):
        for c in range(len(idx[r]) - 1):
            pc.face([idx[r][c], idx[r][c + 1], idx[r + 1][c + 1], idx[r + 1][c]], (0, 0, 1), Wc, True)
    for s in (-1, 1):
        # the pale fin: the fender's rear closure, from the shelf's corner flaring out to the widest point
        T = (s * XT, YTE, ZT - 0.002)
        Bp = (s * XB, YB, ZB)
        T2 = (s * FIN_TOP[0], FIN_TOP[1], FIN_TOP[2])
        C = (s * FIN_LOW[0], FIN_LOW[1], FIN_LOW[2])
        Kp = (s * XK, YK, ZK)
        # three triangles sharing their corners, smooth (ninth version, user: "Make edges proper"): the five corners aren't on one plane (FIN_LOW is 0.19 off the
        # others' line), and as one flat face it folded with a single normal: the jagged white wedge at the corner
        iT, iK, iB, iC, iT2 = (pc.v(p) for p in (T, Kp, Bp, C, T2))
        for tri in ((iK, iB, iC), (iK, iC, iT2), (iK, iT2, iT)):
            pc.face(list(tri), (s * 0.6, 0.05, 1), Wc, True)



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
    """The black under the light bar (seventh version, user: "improve front and back and make them more smooth"): plain tones only, no painted light; a smooth band leaning back,
    the intake set deep behind it with its corners cut, a lip, and a slim splitter that stays inside the body's outline (the sixth's jutted out past the nose's corners like a board).
    The silver corners stand proud of all of it (RoadsterGeometry: the cap's recess)."""
    def back(y):  # the cap's recess at y
        return 0.32 * max(0.0, min(1.0, (NOSE_Y - 0.12 - y) / 0.6))
    def S(x, y, off=0.0):
        return (x, y, nose_z(x, y, back(y) + off))
    y_band, y_in_top, y_in_bot, y_lip = NOSE_Y - 0.14, NOSE_Y - 0.4, 0.84, 0.70
    BAND, MOUTHC = (0.07, 0.072, 0.078), (0.025, 0.025, 0.028)
    def e(y, m=0.075):
        return nose_x(y) * 0.97 - m + 0.04
    # the band under the light bar: one smooth dark face, leaning back with the cap
    rows = [y_band, y_band - 0.1, y_band - 0.18, y_in_top]
    cols = [-1.0, -0.6, 0.0, 0.6, 1.0]
    ids = [[pc.v(S(c * e(y), y, -0.012)) for c in cols] for y in rows]
    for r in range(len(rows) - 1):
        for c in range(len(cols) - 1):
            pc.face([ids[r][c], ids[r][c + 1], ids[r + 1][c + 1], ids[r + 1][c]], (0, 0.3, -1), BAND, True)
    # the intake, set deep: its top corners cut at 45 degrees so the opening has no hard square corners
    deep = 0.34
    xt, xb = e(y_in_top), e(y_in_bot)
    ch = 0.12
    pc.flat([S(-xt, y_in_top, -0.012), S(xt, y_in_top, -0.012), S(xt - 0.02, y_in_top - 0.01, deep), S(-xt + 0.02, y_in_top - 0.01, deep)], (0, -1, -0.3), MOUTHC)
    pc.flat([S(-xt + ch, y_in_top - 0.01, deep), S(xt - ch, y_in_top - 0.01, deep), S(xt, y_in_top - 0.01 - ch, deep), S(xb, y_in_bot, deep), S(-xb, y_in_bot, deep), S(-xt, y_in_top - 0.01 - ch, deep)], (0, 0, -1), MOUTHC)
    for s in (-1, 1):
        pc.flat([S(s * xt, y_in_top, -0.012), S(s * xb, y_in_bot, -0.012), S(s * xb, y_in_bot, deep), S(s * xt, y_in_top - 0.01 - ch, deep), S(s * (xt - ch), y_in_top - 0.01, deep)], (-s, 0, -0.2), MOUTHC)
    # the lip under the intake, down to the splitter
    pc.flat([S(-xb, y_in_bot, deep), S(xb, y_in_bot, deep), S(xb, y_in_bot, -0.012), S(-xb, y_in_bot, -0.012)], (0, 1, -0.2), BAND)
    xl = e(y_lip)
    pc.flat([S(-xb, y_in_bot, -0.012), S(xb, y_in_bot, -0.012), S(xl, y_lip, -0.012), S(-xl, y_lip, -0.012)], (0, 0, -1), BAND)
    # the splitter: right half outline in plan, front edge first (x, y, z); inner edge back along the body. Inside the nose's corners now
    fr = [(0.0, 0.63, -8.02), (2.1, 0.63, -7.99), (2.45, 0.53, -7.68), (2.85, 0.46, -6.9)]
    bk = [(0.0, 0.63, -7.5), (2.2, 0.63, -7.5), (2.45, 0.53, -7.42), (2.7, 0.46, -6.9)]
    t = 0.04
    for s in (-1, 1):
        def m(p, dy=0.0):
            return (s * p[0], p[1] + dy, p[2])
        for a in range(3):
            pc.flat([m(fr[a]), m(fr[a + 1]), m(bk[a + 1]), m(bk[a])], (0, 1, 0), BAND)
            pc.flat([m(fr[a]), m(fr[a + 1]), m(fr[a + 1], -t), m(fr[a], -t)], (0, 0, -1), BAND)
            pc.flat([m(fr[a], -t), m(fr[a + 1], -t), m(bk[a + 1], -t), m(bk[a], -t)], (0, -1, 0), MOUTHC)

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
    for maker in (make_frame, make_header, make_cells, make_lower_bar, make_bells, make_tips, make_cavity, make_corners, make_plate_base):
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
