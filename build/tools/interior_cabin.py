# build/tools/interior_cabin.py (interior agent, 2026-10-25)
# Blender (5.x) generator for the Roadster's mesh cabin: the ~120-part cabin of Visuals.buildInterior
# rebuilt as 9 low-poly meshes after the user's photos (assets/reference/interior-reference-2026-10-25.webp,
# interior-ref-2026-10-25-wide.png / -side.png, yoke-ref-2026-10-25-front.png / -back.png; user: "make
# a more optimized model of referenced image for internal car ... most important make sure its
# optimized"). Performance first: a few thousand triangles in all, every colour a vertex colour.
# No headliner / roof lining (user: "the roof obstructs too much"); the glass is not touched here.
#
# Run inside Blender (Blender MCP execute_blender_code):
#     exec(open(r"<project>/build/tools/interior_cabin.py", encoding="utf-8").read())
#     cabin_build()      # rebuilds collections "Cabin" (exported) and "CabinRef" (body + old parts)
#     cabin_export()     # writes assets/interior/<Mesh>.obj + cabin_manifest.json
#     cabin_stats()      # triangles per Roblox mesh
#
# Coordinates: everything is written in the Roblox car frame (x right, y up, -z forward, wheels on
# y = 0); RB() maps it to Blender (x right, y forward, z up) and BR() back. Both are proper
# rotations, so winding and normals carry over unchanged.
# A face's material is "<RobloxMesh>|<tag>": the exporter routes the face to that Roblox mesh and
# gives its corners the material's sRGB colour (custom property "rgb") as the vertex colour.
# The yoke, mirror pieces, screen bezel / stalk and pedals are exact copies of today's parts
# (assets/interior/ref_interior_parts.json, dumped from a car built by src Visuals), the yoke merged by
# material only (user: "the wheel revert to what we had before which was much better").
import bpy, bmesh, json, math, os
from mathutils import Vector, Matrix

PROJECT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
DATA = os.path.join(PROJECT, "assets", "interior")


def RB(p):
    return Vector((p[0], -p[2], p[1]))


def BR(v):
    return (v[0], v[2], -v[1])


# Roblox mesh -> (MeshPart Material, Reflectance, frame). frame None = the car frame (identity
# rotation, centred on the mesh bounds); "yoke" = the yoke frame, so the yoke meshes turn about it.
MESHES = {
    "CabinShell": ("SmoothPlastic", 0.0, None),
    "CabinTrim": ("Metal", 0.06, None),
    # SmoothPlastic, not Leather: on the big curved seat surfaces Roblox's Leather texture reads as
    # rough stone (lab, 2026-10-25); MeshPart.Color (the Cabin item) still colours it
    "CabinLeather": ("SmoothPlastic", 0.0, None),
    "DoorTrimL": ("SmoothPlastic", 0.0, None),
    "DoorTrimR": ("SmoothPlastic", 0.0, None),
    "YokeSoft": ("SmoothPlastic", 0.0, "yoke"),  # 0: the dark hub would mirror the sky
    "YokePad": ("Rubber", 0.0, "yoke"),  # (only when the yoke has Rubber parts)
    "YokeMetal": ("Metal", 0.35, "yoke", "RE_Chrome"),  # chrome spokes / paddles, piano-black pods
    "MirrorMount": ("Metal", 0.04, None),
}

# The yoke frame (Visuals.buildInterior: CF(x0, 2.6, -0.36) * CFrame.Angles(rad(-20), 0, 0)).
def rx(a):
    c, s = math.cos(a), math.sin(a)
    return Matrix(((1, 0, 0), (0, c, -s), (0, s, c)))


YOKE_FRAME = (Vector((-1.3, 2.6, -0.36)), rx(math.radians(-20)))

# Colours (sRGB 0-255). Leather is white: MeshPart.Color (the Cabin item) multiplies it.
C = {
    "dashTop": (34, 35, 38), "dashFace": (25, 26, 29), "groove": (10, 10, 12), "dashKnee": (31, 32, 35),
    "dashUnder": (18, 18, 20), "cowl": (38, 39, 42), "column": (16, 16, 18),
    "console": (23, 23, 25), "consoleTop": (31, 32, 35), "slot": (11, 11, 13),
    "seatGrey": (92, 94, 98), "seatShell": (56, 57, 61), "seatDark": (36, 37, 40),
    "leather": (255, 255, 255), "insert": (226, 226, 226),
    "doorTop": (88, 90, 95), "doorMid": (62, 64, 68), "doorLow": (44, 45, 48), "doorArm": (30, 31, 34),
    "speakerRing": (58, 60, 65), "speaker": (20, 20, 22),
    "tray": (14, 15, 18), "bezel": (8, 9, 12), "stalk": (58, 60, 65), "pedal": (44, 46, 50),
    "rimWhite": (228, 228, 225), "piping": (246, 246, 244), "yokeBlack": (18, 18, 20), "pad": (20, 20, 22),
    "padFace": (24, 24, 27), "emblem": (66, 67, 72), "hub": (14, 14, 16), "diamond": (232, 232, 230),
    "backWhite": (236, 236, 236),
}


def srgb_to_lin(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


_mats = {}


def mat(mesh, tag, rgb=None):
    """The Blender material for faces of Roblox mesh `mesh` with colour `rgb` (sRGB 0-255)."""
    rgb = tuple(int(round(v)) for v in (rgb if rgb is not None else C[tag]))
    name = "%s|%s" % (mesh, tag)
    m = _mats.get(name)
    if m is None or m.name not in bpy.data.materials:
        m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
        _mats[name] = m
    m["rgb"] = list(rgb)
    lin = [srgb_to_lin(v) for v in rgb]
    m.diffuse_color = (lin[0], lin[1], lin[2], 1.0)
    m.roughness = 0.6
    return m


def vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vcross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def newell(pts):
    n = [0.0, 0.0, 0.0]
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        n[0] += (a[1] - b[1]) * (a[2] + b[2])
        n[1] += (a[2] - b[2]) * (a[0] + b[0])
        n[2] += (a[0] - b[0]) * (a[1] + b[1])
    return tuple(n)


class Mesh:
    """Faces in Roblox car coordinates, built into one Blender object (positions shared, so the
    normals smooth across faces whose fold is under sharp_angle degrees)."""

    def __init__(self, name, sharp_angle=40.0):
        self.name = name
        self.sharp_angle = sharp_angle
        self.verts, self.faces, self.mats, self.key = [], [], [], {}

    def v(self, p):
        k = (round(p[0], 5), round(p[1], 5), round(p[2], 5))
        i = self.key.get(k)
        if i is None:
            i = len(self.verts)
            self.key[k] = i
            self.verts.append((float(p[0]), float(p[1]), float(p[2])))
        return i

    def face(self, pts, m, hint=None):
        """pts in Roblox coords; hint = a direction the front side should face (or None: as given)."""
        idx = []
        for p in pts:
            i = self.v(p)
            if not idx or idx[-1] != i:
                idx.append(i)
        if len(idx) > 1 and idx[0] == idx[-1]:
            idx.pop()
        if len(set(idx)) < 3:
            return
        if hint is not None:
            n = newell([self.verts[i] for i in idx])
            if vdot(n, hint) < 0:
                idx.reverse()
        self.faces.append(idx)
        self.mats.append(m)

    def grid(self, rows, mat_fn, hint_fn, close_u=False):
        """Quads between consecutive rows (lists of points). mat_fn(i, j) -> material,
        hint_fn(centre, i, j) -> direction the face should face."""
        for i in range(len(rows) - 1):
            a, b = rows[i], rows[i + 1]
            n = len(a)
            for j in range(n if close_u else n - 1):
                j1 = (j + 1) % n
                q = [a[j], a[j1], b[j1], b[j]]
                c = tuple(sum(p[k] for p in q) / 4 for k in range(3))
                self.face(q, mat_fn(i, j), hint_fn(c, i, j))

    def fan(self, pts, m, hint, centre=None):
        if centre is None:
            centre = tuple(sum(p[k] for p in pts) / len(pts) for k in range(3))
        for j in range(len(pts)):
            self.face([centre, pts[j], pts[(j + 1) % len(pts)]], m, hint)

    def build(self, collection):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([RB(p) for p in self.verts], [], self.faces)
        slots, index = [], {}
        for m in self.mats:
            if m.name not in index:
                index[m.name] = len(slots)
                slots.append(m)
        for m in slots:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", [index[m.name] for m in self.mats])
        me.update()
        # smooth faces, sharp edges where the fold is steeper than sharp_angle (and open edges)
        bm = bmesh.new()
        bm.from_mesh(me)
        lim = math.radians(self.sharp_angle)
        for e in bm.edges:
            if len(e.link_faces) != 2:
                e.smooth = False
            else:
                f0, f1 = e.link_faces
                e.smooth = f0.normal.angle(f1.normal, 0.0) <= lim
        for f in bm.faces:
            f.smooth = True
        bm.to_mesh(me)
        bm.free()
        obj = bpy.data.objects.new(self.name, me)
        collection.objects.link(obj)
        return obj


# --- reference data -------------------------------------------------------------------------

def load_json(name):
    with open(os.path.join(DATA, name), "r", encoding="utf-8") as f:
        return json.load(f)


class Body:
    """Body surfaces sampled by Studio (RoadsterGeometry.edgeY / section on a 0.1-stud grid)."""

    def __init__(self, geo):
        self.geo = geo
        self.rows = geo["samples"]
        self.z0, self.dz = self.rows[0]["z"], 0.1

    def _row(self, z):
        f = (z - self.z0) / self.dz
        i = max(0, min(len(self.rows) - 2, int(math.floor(f))))
        return i, max(0.0, min(1.0, f - i))

    def sec(self, z, key):
        i, t = self._row(z)
        a, b = self.rows[i][key], self.rows[i + 1][key]
        return a + (b - a) * t

    def glassY(self, x, z):
        """Height of the body's top chain (roof glass over the cabin) at half-width |x| and z."""
        ax = min(abs(x), 2.999)
        i, t = self._row(z)
        fx = ax / 0.1
        jx = int(math.floor(fx))
        u = fx - jx

        def at(row):
            ys = self.rows[row]["ys"]
            return ys[jx] + (ys[jx + 1] - ys[jx]) * u

        return at(i) + (at(i + 1) - at(i)) * t

    def tubX(self, y, z):
        """Half-width of the cabin wall (RoadsterGeometry tubProfile, hi) at height y and z."""
        xB, yB = self.sec(z, "xB"), self.sec(z, "yB")
        pts = [(xB, yB), (xB - 0.2, yB - 0.03), (xB - 0.3, yB - 0.24), (xB - 0.36, 0.75)]
        if y >= pts[0][1]:
            return pts[0][0]
        for k in range(len(pts) - 1):
            (x0, y0), (x1, y1) = pts[k], pts[k + 1]
            if y <= y0 and y >= y1:
                t = (y0 - y) / max(1e-9, y0 - y1)
                return x0 + (x1 - x0) * t
        return pts[-1][0]


# --- exact primitives (today's parts) -----------------------------------------------------------

def cf_of(part):
    c = part["cf"]
    pos = Vector((c[0], c[1], c[2]))
    R = Matrix(((c[3], c[4], c[5]), (c[6], c[7], c[8]), (c[9], c[10], c[11])))
    return pos, R


def world(cf, p):
    pos, R = cf
    v = pos + R @ Vector(p)
    return (v.x, v.y, v.z)


def prim_box(m, cf, size, mt):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    c = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                c[(sx, sy, sz)] = world(cf, (sx * hx, sy * hy, sz * hz))
    centre = world(cf, (0, 0, 0))
    faces = [
        [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)], [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)],
        [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)], [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
        [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)], [(-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)],
    ]
    for f in faces:
        pts = [c[k] for k in f]
        fc = tuple(sum(p[i] for p in pts) / 4 for i in range(3))
        m.face(pts, mt, vsub(fc, centre))


def prim_wedge(m, cf, size, mt):
    """Roblox WedgePart: right angle at the bottom (-y) back (+z) edge, slope facing front-up."""
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    P = lambda x, y, z: world(cf, (x * hx, y * hy, z * hz))
    centre = world(cf, (0, -hy / 3, hz / 3))
    quads = [
        [P(-1, -1, -1), P(1, -1, -1), P(1, -1, 1), P(-1, -1, 1)],  # bottom
        [P(-1, -1, 1), P(1, -1, 1), P(1, 1, 1), P(-1, 1, 1)],  # back
        [P(-1, -1, -1), P(-1, 1, 1), P(1, 1, 1), P(1, -1, -1)],  # slope
    ]
    for q in quads:
        fc = tuple(sum(p[i] for p in q) / 4 for i in range(3))
        m.face(q, mt, vsub(fc, centre))
    for sx in (-1, 1):
        tri = [P(sx, -1, -1), P(sx, -1, 1), P(sx, 1, 1)]
        fc = tuple(sum(p[i] for p in tri) / 3 for i in range(3))
        m.face(tri, mt, vsub(fc, centre))


def prim_cyl(m, cf, size, mt, seg=16, caps=(True, True)):
    """Roblox Cylinder: axis = local x, diameter = min(y, z)."""
    L, r = size[0] / 2, min(size[1], size[2]) / 2
    ring = lambda x: [world(cf, (x, r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg))) for k in range(seg)]
    a, b = ring(-L), ring(L)
    ca, cb = world(cf, (-L, 0, 0)), world(cf, (L, 0, 0))
    for k in range(seg):
        k1 = (k + 1) % seg
        q = [a[k], a[k1], b[k1], b[k]]
        mid = world(cf, (0, r * math.cos(2 * math.pi * (k + 0.5) / seg), r * math.sin(2 * math.pi * (k + 0.5) / seg)))
        m.face(q, mt, vsub(mid, world(cf, (0, 0, 0))))
    if caps[0]:
        m.face(list(reversed(a)), mt, vsub(ca, cb))
    if caps[1]:
        m.face(b, mt, vsub(cb, ca))


def prim_ball(m, cf, size, mt, seg=10, rings=6):
    r = min(size) / 2
    centre = world(cf, (0, 0, 0))
    pts = []
    for i in range(rings + 1):
        th = math.pi * i / rings
        row = []
        for k in range(seg):
            ph = 2 * math.pi * k / seg
            row.append(world(cf, (r * math.sin(th) * math.cos(ph), r * math.cos(th), r * math.sin(th) * math.sin(ph))))
        pts.append(row)
    for i in range(rings):
        for k in range(seg):
            k1 = (k + 1) % seg
            q = [pts[i][k], pts[i][k1], pts[i + 1][k1], pts[i + 1][k]]
            fc = tuple(sum(p[j] for p in q) / 4 for j in range(3))
            m.face(q, mt, vsub(fc, centre))


def prim_part(m, part, mt, seg=None):
    cf = cf_of(part)
    if part["class"] == "WedgePart":
        prim_wedge(m, cf, part["size"], mt)
    elif part.get("shape") == "Cylinder":
        prim_cyl(m, cf, part["size"], mt, seg or 16)
    elif part.get("shape") == "Ball":
        prim_ball(m, cf, part["size"], mt)
    else:
        prim_box(m, cf, part["size"], mt)


# --- builders -----------------------------------------------------------------------------------

def smooth01(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def build_yoke(parts, col):
    """Today's yoke (the 2026-10-24 look the user prefers: light grey grips with dark tops, black
    shield pad, champagne ring, diamonds, chevrons and paddles), part for part, merged by material
    only: YokeSoft (SmoothPlastic, turns with the steering), YokePad (Rubber) and YokeMetal
    (Metal) welded to it. The pad's SurfaceGui emblem becomes thin quads on the cover."""
    soft = Mesh("Yoke_soft", 60)
    pad = Mesh("Yoke_pad", 60)
    metal = Mesh("Yoke_metal", 60)
    target = {"SmoothPlastic": (soft, "YokeSoft"), "Rubber": (pad, "YokePad"), "Metal": (metal, "YokeMetal")}
    for p in parts:
        if not p["name"].startswith("Yoke"):
            continue
        mesh, rname = target[p["material"]]
        mt = mat(rname, "c%d_%d_%d" % tuple(p["color"]), p["color"])
        if p.get("shape") == "Cylinder":
            d = min(p["size"][1], p["size"][2])
            if p["name"] == "YokeGrip" and abs(p["size"][0] - 0.4) < 1e-3:
                # the main grip bars: both ends sit inside the grip balls
                prim_cyl(mesh, cf_of(p), p["size"], mt, 10, (False, False))
            elif p["name"] == "YokeGrip":
                # the turned-in grip ends: from a ball (-x end, hidden) to a free end (+x, capped)
                prim_cyl(mesh, cf_of(p), p["size"], mt, 10, (False, True))
            else:
                prim_cyl(mesh, cf_of(p), p["size"], mt, 24 if d > 0.2 else 12)
        elif p.get("shape") == "Ball":
            prim_ball(mesh, cf_of(p), p["size"], mt, 8, 4)
        else:
            prim_part(mesh, p, mt)
        if p["name"] == "YokeHub" and any(k.startswith("SurfaceGui:Emblem") for k in p["kids"]):
            emblem(pad, cf_of(p), p["size"])
    for m in (soft, pad, metal):
        m.build(col)


def emblem(mesh, cf, size):
    """The pad's debossed shield outline (was the SurfaceGui "Emblem": 300 x 150 px on the
    cover's Back face, 1000 px per stud, 4 px lines) as thin quads just off that face."""
    mt = mat("YokePad", "emblem", (84, 86, 92))
    W, H = 300.0, 150.0
    z = size[2] / 2 + 0.0006

    def P(px, py):
        return (px / 1000.0 - W / 2000.0, H / 2000.0 - py / 1000.0)

    lines = [((122, 84), (178, 84)), ((122, 84), (122, 108)), ((178, 84), (178, 108)), ((122, 108), (150, 142)), ((178, 108), (150, 142))]
    for a, b in lines:
        ax, ay = P(*a)
        bx, by = P(*b)
        dx, dy = bx - ax, by - ay
        ln = math.hypot(dx, dy)
        ux, uy = dx / ln, dy / ln
        nx, ny = -uy * 0.002, ux * 0.002
        ex, ey = ux * 0.002, uy * 0.002
        q = [(ax - ex + nx, ay - ey + ny), (bx + ex + nx, by + ey + ny), (bx + ex - nx, by + ey - ny), (ax - ex - nx, ay - ey - ny)]
        pts = [world(cf, (x, y, z)) for x, y in q]
        mesh.face(pts, mt, vsub(world(cf, (0, 0, 1)), world(cf, (0, 0, 0))))


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return Matrix(((c, -s, 0), (s, c, 0), (0, 0, 1)))


def build_mirror(parts, col):
    """The mirror's mount, trims, stalk, arm and housing as they are today (MirrorRear stays a
    flat part: the live-mirror display contract)."""
    m = Mesh("Mirror", 60)
    for p in parts:
        if p.get("mirror") and p["name"] != "MirrorRear":
            mt = mat("MirrorMount", "c%d_%d_%d" % tuple(p["color"]), p["color"])
            prim_part(m, p, mt, 6)
    m.build(col)


def build_trim(parts, col):
    """The centre screen's bezel and stalk (the original screen hardware, exactly as buildCenterScreen
    makes it; the display itself stays the part "CenterScreen") and the pedals, dark metal."""
    m = Mesh("Trim", 50)
    for p in parts:
        if p["name"] == "ScreenBezel":
            prim_box(m, cf_of(p), p["size"], mat("CabinTrim", "bezel"))
        elif p["name"] == "ScreenStalk":
            # the original square rod, exactly (user: "the original handle and screen is much better")
            prim_box(m, cf_of(p), p["size"], mat("CabinTrim", "stalk"))
        elif p["name"] == "Pedal":
            prim_box(m, cf_of(p), p["size"], mat("CabinTrim", "pedal"))
    m.build(col)


def dash_half(z):
    """Half-width of the dash: to the door cards behind the front arch, inside the wheel well over it."""
    if z >= -2.6:
        return 2.70
    if z >= -3.1:
        return lerp(2.58, 2.70, smooth01((z + 3.1) / 0.5))
    return lerp(2.36, 2.58, smooth01((z + 3.25) / 0.15))


DASH_PROFILE = [  # (z, y, tag of the strip from this row to the next)
    (-3.47, 2.900, "dashTop"), (-2.90, 2.870, "dashTop"), (-2.30, 2.830, "dashTop"), (-1.75, 2.785, "dashTop"),
    (-1.45, 2.748, "dashTop"), (-1.32, 2.722, "dashTop"), (-1.250, 2.690, "dashTop"), (-1.215, 2.650, "dashFace"),
    (-1.205, 2.600, "dashFace"), (-1.205, 2.530, "groove"), (-1.235, 2.518, "groove"), (-1.235, 2.482, "groove"),
    (-1.210, 2.470, "dashKnee"), (-1.240, 2.400, "dashKnee"), (-1.320, 2.300, "dashKnee"), (-1.460, 2.215, "dashUnder"),
    (-1.900, 2.180, "dashUnder"), (-3.47, 2.20, None),
]


def build_dash(col):
    m = Mesh("Dash", 32)
    rows = []
    for z, y, _ in DASH_PROFILE:
        w = dash_half(z)
        rows.append([(-w, y, z), (w, y, z)])
    tags = [t for _, _, t in DASH_PROFILE]
    centre = (0.0, 2.55, -2.2)
    m.grid(rows, lambda i, j: mat("CabinShell", tags[i]), lambda c, i, j: vsub(c, centre))
    for s in (-1, 1):
        pts = [(s * dash_half(z), y, z) for z, y, _ in DASH_PROFILE]
        m.fan(pts, mat("CabinShell", "dashKnee"), (s, 0, 0))
    # the steering column (and its cowl, when the build has one), exactly as today's parts
    for p in PARTS:
        if p["name"] in ("SteeringColumn", "SteeringCowl"):
            prim_part(m, p, mat("CabinShell", "c%d_%d_%d" % tuple(p["color"]), p["color"]), 16)
    m.build(col)


def stack_top(z):
    """The waterfall's top line (today's CenterStack slab top: the screen stalk ends on it)."""
    return 1.5285 + (-0.6164 - z) / 0.88 * 0.84


def build_console(col):
    """Console between the seats (dark sides, a dark-metal tray at the front, a leather armrest at
    the back) rising at the front into the waterfall up to the dash."""
    m = Mesh("Console", 38)
    stations = [  # (z, top y, half-width)
        (2.16, 1.53, 0.37), (1.30, 1.53, 0.37), (0.48, 1.53, 0.37), (-0.62, 1.535, 0.36), (-0.72, 1.585, 0.34),
        (-0.95, stack_top(-0.95), 0.32), (-1.25, stack_top(-1.25), 0.31), (-1.55, stack_top(-1.55), 0.31),
    ]
    rows = []
    for z, yt, w in stations:
        k = w / 0.37
        prof = [(0.37, 0.76), (0.37, yt - 0.08), (0.33, yt), (0.12, yt), (-0.12, yt), (-0.33, yt), (-0.37, yt - 0.08), (-0.37, 0.76)]
        rows.append([(x * k, y, z) for x, y in prof])

    def mt(i, j):
        z0, z1 = stations[i][0], stations[i + 1][0]
        top = 2 <= j <= 4
        if top and z1 >= -0.62 and z0 <= 0.48 + 1e-6 and z1 <= 0.48 + 1e-6:
            return mat("CabinTrim", "tray")
        if top and z1 < -0.62:
            return mat("CabinShell", "slot" if j == 3 else "consoleTop")
        if top:
            return mat("CabinShell", "consoleTop")
        return mat("CabinShell", "console")

    def hint(c, i, j):
        if 2 <= j <= 4:
            # the top: up, tilting forward on the waterfall
            return (0, 1, -0.6) if c[2] < -0.62 else (0, 1, 0)
        return (1 if c[0] > 0 else -1, 0.25, 0)

    m.grid(rows, mt, hint)
    # rear end cap and the waterfall's front face under the dash
    m.fan(rows[0], mat("CabinShell", "console"), (0, 0, 1))
    m.fan(rows[-1], mat("CabinShell", "console"), (0, 0.2, -1))
    # leather armrest pad on the rear half
    pad = []
    zs = [(0.50, 0.0), (0.55, 0.75), (0.68, 1.0), (1.98, 1.0), (2.11, 0.75), (2.15, 0.0)]
    prof = [(0.345, 0.0), (0.345, 0.06), (0.27, 0.132), (0.0, 0.152), (-0.27, 0.132), (-0.345, 0.06), (-0.345, 0.0)]
    for z, h in zs:
        pad.append([(x * (0.9 + 0.1 * h), 1.53 + y * h + 0.002, z) for x, y in prof])
    m.grid(pad, lambda i, j: mat("CabinLeather", "leather"), lambda c, i, j: (c[0] * 2, 1, 0))
    m.build(col)


# Front seats: occupant surfaces exactly where today's are (VehicleService SEATS, DriverPose).
SEAT_X, SEAT_R, SEAT_HIP = 1.3, math.radians(18), (1.35, 0.75)


def seat_back_cf(sx, t, off):
    R = SEAT_R
    pos = Vector((sx, SEAT_HIP[0] + t * math.cos(R) - off * math.sin(R), SEAT_HIP[1] + t * math.sin(R) + off * math.cos(R)))
    return pos, rx(R)


def build_front_seat(sx, col):
    m = Mesh("SeatFront%s" % ("L" if sx < 0 else "R"), 62)
    # cushion: CF(sx, 0.82, 0.6) * Rx(4 deg); top (local y) 0.06 above its centre like today's
    ccf = (Vector((sx, 0.82, 0.6)), rx(math.radians(4)))
    U = [-0.66, -0.69, -0.57, -0.38, 0.0, 0.38, 0.57, 0.69, 0.66]
    Hh = [-0.10, 0.05, 0.205, 0.085, 0.06, 0.085, 0.205, 0.05, -0.10]
    W = [(-0.875, 0.0, -0.10), (-0.858, 0.6, -0.045), (-0.80, 1.0, 0.0), (-0.25, 1.0, 0.0), (0.30, 1.0, 0.0), (0.78, 1.0, 0.0)]
    rows = []
    for w, a, b in W:
        rows.append([world(ccf, (u, a * h + b, w)) for u, h in zip(U, Hh)])

    def cmat(i, j):
        if j == 0 or j == 7:
            return mat("CabinShell", "seatGrey")
        if 3 <= j <= 4:
            return mat("CabinLeather", "insert")
        return mat("CabinLeather", "leather")

    cc = world(ccf, (0, -0.4, 0))
    m.grid(rows, cmat, lambda c, i, j: vsub(c, cc))
    # back + integrated headrest: a closed loop (u across, d behind the torso line) lofted up t
    LOOP = [(0.0, 0.50), (0.36, 0.475), (0.52, 0.34), (0.625, 0.39), (0.645, 0.56), (0.55, 0.76), (0.0, 0.805),
            (-0.55, 0.76), (-0.645, 0.56), (-0.625, 0.39), (-0.52, 0.34), (-0.36, 0.475)]
    leather_j = {0, 1, 2, 9, 10, 11}  # quads j -> j+1 on the front (bolster crests to insert)
    insert_j = {0, 11}
    # (t up the torso line, width scale, bolster depth, thickness squeeze toward the middle 0.66):
    # full back, shoulders narrowing into the integrated headrest, a rounded top closed by a cap
    T = [(-0.30, 1.0, 1.0, 1.0), (0.45, 1.0, 1.0, 1.0), (1.20, 1.0, 1.0, 1.0), (1.55, 0.92, 0.7, 1.0),
         (1.78, 0.66, 0.1, 1.0), (2.20, 0.62, 0.0, 1.0), (2.38, 0.58, 0.0, 0.8), (2.47, 0.36, 0.0, 0.35)]
    rows = []
    for t, sw, bol, k in T:
        pos, R = seat_back_cf(sx, t, 0)
        row = []
        for u, d in LOOP:
            if d < 0.5:
                # the front: bolsters fade into a flat-fronted headrest
                d = 0.5 + (d - 0.5) * bol
            v = pos + R @ Vector((u * sw, 0, 0.66 + (d - 0.66) * k))
            row.append((v.x, v.y, v.z))
        rows.append(row)

    def bmat(i, j):
        if j in insert_j:
            return mat("CabinLeather", "insert")
        if j in leather_j:
            return mat("CabinLeather", "leather")
        if 5 <= j <= 6:
            return mat("CabinLeather", "backWhite")  # the photos: the seat backs are white leather too
        return mat("CabinShell", "seatGrey")

    def bhint(c, i, j):
        t = T[i][0]
        pos, R = seat_back_cf(sx, min(max(t, -0.2), 2.3), 0.62)
        out = vsub(c, (pos.x, pos.y, pos.z))
        return out

    m.grid(rows, bmat, bhint, close_u=True)
    top, R = seat_back_cf(sx, 2.493, 0.66)
    up = R @ Vector((0, 1, 0))
    m.fan(rows[-1], mat("CabinLeather", "backWhite"), (up.x, up.y, up.z), (top.x, top.y, top.z))
    m.build(col)


# No rear seats (2026-10-27, user: "the tesla roadster is only a 2- person car, remove the 2 seats in
# back"): build_rear_seat (two small seats against the rear bulkhead at x +-1.05, z 3.28 / 3.87) is
# gone; it is in backups/2026-10-27-twoseat/pre/interior_cabin.py.


DOOR_Y = [0.90, 1.02, 1.70, 1.84, 1.95, 2.06, 2.22, 2.42, 2.66, 2.80]
DOOR_OFF = [0.0, 0.03, 0.04, 0.06, 0.065, 0.065, 0.06, 0.105, 0.06, 0.0]
DOOR_ARM = [0.0, 0.03, 0.05, 0.19, 0.212, 0.09, 0.06, 0.105, 0.06, 0.0]
DOOR_TAG = ["doorLow", "doorLow", "doorArm", "doorArm", "doorArm", "doorMid", "doorTop", "doorTop", "doorMid"]
DOOR_CREASE = 6  # the row the red light line sits on; the upper roll (from here up) sweeps up toward the front
DOOR_Z = [-2.50, -2.38, -2.15, -1.30, -0.45, -0.22, 0.70, 1.40, 1.62, 1.70, 2.08]
# the red light line (user's cabin photos: red lines along the door cards): a straight crease under
# the upper roll from GLOW_Z[0] to GLOW_Z[1], rising toward the front; Visuals lays a thin self-lit
# part on it (no Neon), welded to the door like the card
GLOW_Z = (-2.15, 1.70)
GLOW = {}


def door_sweep(z):
    return 0.12 * max(0.0, min(1.0, (GLOW_Z[1] - z) / (GLOW_Z[1] - GLOW_Z[0])))


def build_door(side, body, col):
    """The door card (rides the door): lower panel with the speaker, an armrest, a sculpted upper
    alcantara roll rising toward the front over a straight crease that carries the red light line,
    all following the door's inner wall."""
    name = "DoorTrim%s" % ("L" if side < 0 else "R")
    m = Mesh(name, 40)

    def natural(k, z):
        arm = smooth01((z + 0.45) / 0.23) * smooth01((1.62 - z) / 0.22)
        end = smooth01((z + 2.50) / 0.25) * smooth01((2.08 - z) / 0.16)
        off = lerp(DOOR_OFF[k], DOOR_ARM[k], arm) * end
        yy = DOOR_Y[k] + (door_sweep(z) if DOOR_CREASE <= k <= len(DOOR_Y) - 2 else 0.0)
        return body.tubX(yy, z) - 0.012 - off, yy

    # the crease (k = 8) is straight between the line's ends
    xa, ya = natural(DOOR_CREASE, GLOW_Z[0])
    xb, yb = natural(DOOR_CREASE, GLOW_Z[1])
    dev = 0.0
    rows = []
    for z in DOOR_Z:
        row = []
        for k in range(len(DOOR_Y)):
            x, yy = natural(k, z)
            if k == DOOR_CREASE and GLOW_Z[0] <= z <= GLOW_Z[1]:
                t = (z - GLOW_Z[0]) / (GLOW_Z[1] - GLOW_Z[0])
                xl = lerp(xa, xb, t)
                dev = max(dev, abs(xl - x))
                x = xl
            row.append((side * x, yy, z))
        rows.append(row)
    m.grid(rows, lambda i, j: mat(name, DOOR_TAG[j]), lambda c, i, j: (-side, 0, 0))
    # speaker on the lower panel
    zc, yc = -0.95, 1.32
    ring_o, ring_i, seg = 0.25, 0.21, 10
    xs = lambda y, z, extra: side * (body.tubX(y, z) - 0.012 - 0.035 - extra)
    outer = [(xs(yc + ring_o * math.sin(a), zc + ring_o * math.cos(a), 0.004), yc + ring_o * math.sin(a), zc + ring_o * math.cos(a))
             for a in [2 * math.pi * k / seg for k in range(seg)]]
    inner = [(xs(yc + ring_i * math.sin(a), zc + ring_i * math.cos(a), 0.008), yc + ring_i * math.sin(a), zc + ring_i * math.cos(a))
             for a in [2 * math.pi * k / seg for k in range(seg)]]
    for k in range(seg):
        k1 = (k + 1) % seg
        m.face([outer[k], outer[k1], inner[k1], inner[k]], mat(name, "speakerRing"), (-side, 0, 0))
    m.fan(inner, mat(name, "speaker"), (-side, 0, 0), (xs(yc, zc, 0.006), yc, zc))
    m.build(col)
    # the light line's part: 0.02 thick, 0.022 tall, on the crease 0.012 inward (its centre)
    a = Vector((side * xa, ya, GLOW_Z[0]))
    b = Vector((side * xb, yb, GLOW_Z[1]))
    zax = (b - a).normalized()
    xax = (Vector((1, 0, 0)) - zax * zax.x).normalized()
    yax = zax.cross(xax)
    centre = (a + b) / 2 + Vector((-side * 0.012, 0, 0))
    GLOW[name] = {"cframe": [centre.x, centre.y, centre.z, xax.x, yax.x, zax.x, xax.y, yax.y, zax.y, xax.z, yax.z, zax.z],
                  "size": [0.02, 0.022, (b - a).length - 0.04], "crease_dev": dev}


# --- scene ----------------------------------------------------------------------------------

def collection(name, parent=None, hide=False):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        (parent or bpy.context.scene.collection).children.link(col)
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    col.hide_render = hide
    return col


def build_ref(geo, parts, col):
    """Body surfaces around the cabin and today's parts, for checking clearances (not exported)."""
    ref_mats = {}

    def rmat(name, rgb, alpha=1.0):
        m = ref_mats.get(name)
        if not m:
            m = bpy.data.materials.get("ref|" + name) or bpy.data.materials.new("ref|" + name)
            m.diffuse_color = (srgb_to_lin(rgb[0]), srgb_to_lin(rgb[1]), srgb_to_lin(rgb[2]), alpha)
            ref_mats[name] = m
        return m

    show = {"Glass": ((60, 120, 160), 0.25), "Cabin": ((120, 70, 30), 1.0), "DoorCardL": ((150, 90, 40), 1.0),
            "DoorCardR": ((150, 90, 40), 1.0), "DoorRoofFrameInL": ((200, 120, 40), 1.0), "DoorRoofFrameInR": ((200, 120, 40), 1.0),
            "DoorGlassL": ((60, 120, 160), 0.25), "DoorGlassR": ((60, 120, 160), 0.25), "DoorRoofGlassL": ((60, 120, 160), 0.25),
            "DoorRoofGlassR": ((60, 120, 160), 0.25), "Liner": ((40, 40, 40), 1.0)}
    for name, (rgb, alpha) in show.items():
        g = geo["groups"].get(name)
        if not g:
            continue
        me = bpy.data.meshes.new("ref_" + name)
        me.from_pydata([RB(v) for v in g["verts"]], [], [[t[0] - 1, t[1] - 1, t[2] - 1] for t in g["tris"]])
        me.materials.append(rmat(name, rgb, alpha))
        o = bpy.data.objects.new("ref_" + name, me)
        col.objects.link(o)
        o.display_type = "SOLID"
        o.show_transparent = alpha < 1
    m = Mesh("ref_oldParts", 60)
    for p in parts:
        if p.get("detail") and p["name"] not in ("ConsoleGlow",) and p["transp"] < 1:
            prim_part(m, p, rmat("old", (200, 60, 200)), 12)
    o = m.build(col)
    o.hide_set(True)


PARTS = []


def cabin_build():
    global PARTS
    geo = load_json("ref_body_geo.json")
    parts = load_json("ref_interior_parts.json")["parts"]
    PARTS = parts
    body = Body(geo)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1.0
    ref = collection("CabinRef", hide=True)
    build_ref(geo, parts, ref)
    col = collection("Cabin")
    build_yoke(parts, col)
    build_mirror(parts, col)
    build_trim(parts, col)
    build_dash(col)
    build_console(col)
    for sx in (-SEAT_X, SEAT_X):
        build_front_seat(sx, col)
    for side in (-1, 1):
        build_door(side, body, col)
    return cabin_stats()


def gather():
    """Triangles per Roblox mesh: [(pos, normal, rgb) x 3] in Roblox car coordinates."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = {name: [] for name in MESHES}
    col = bpy.data.collections["Cabin"]
    for obj in col.objects:
        if obj.type != "MESH":
            continue
        eo = obj.evaluated_get(dg)
        me = eo.to_mesh()
        me.calc_loop_triangles()
        cn = me.corner_normals
        mw = obj.matrix_world
        nm = mw.to_3x3().inverted().transposed()
        for lt in me.loop_triangles:
            mt = me.materials[lt.material_index]
            rname = mt.name.split("|")[0]
            rgb = tuple(mt["rgb"])
            tri = []
            for li in lt.loops:
                vi = me.loops[li].vertex_index
                p = mw @ me.vertices[vi].co
                n = (nm @ cn[li].vector).normalized()
                tri.append((BR(p), BR(n), rgb))
            out[rname].append(tri)
        eo.to_mesh_clear()
    return out


def cabin_stats():
    tris = gather()
    counts = {k: len(v) for k, v in tris.items()}
    counts["total"] = sum(len(v) for v in tris.values())
    return counts


def frame_of(name):
    f = MESHES[name][2]
    if f == "yoke":
        return YOKE_FRAME
    return (Vector((0, 0, 0)), Matrix.Identity(3))


def cabin_export():
    tris = gather()
    manifest = {}
    for name, list_ in tris.items():
        if not list_:
            continue
        fpos, fR = frame_of(name)
        inv = fR.transposed()
        local = []
        mn = Vector((1e9, 1e9, 1e9))
        mx = Vector((-1e9, -1e9, -1e9))
        for tri in list_:
            lt = []
            for p, n, rgb in tri:
                lp = inv @ (Vector(p) - fpos)
                ln = (inv @ Vector(n)).normalized()
                mn = Vector((min(mn.x, lp.x), min(mn.y, lp.y), min(mn.z, lp.z)))
                mx = Vector((max(mx.x, lp.x), max(mx.y, lp.y), max(mx.z, lp.z)))
                lt.append((lp, ln, rgb))
            local.append(lt)
        centre = (mn + mx) / 2
        verts, index, faces = [], {}, []
        for lt in local:
            f = []
            for lp, ln, rgb in lt:
                q = lp - centre
                key = (round(q.x, 5), round(q.y, 5), round(q.z, 5), round(ln.x, 4), round(ln.y, 4), round(ln.z, 4), rgb)
                i = index.get(key)
                if i is None:
                    i = len(verts)
                    index[key] = i
                    verts.append(key)
                f.append(i + 1)
            faces.append(f)
        # the MeshPart's CFrame in the car frame: frame * CF(centre)
        cpos = fpos + fR @ centre
        comps = [cpos.x, cpos.y, cpos.z] + [fR[r][c] for r in range(3) for c in range(3)]
        size = mx - mn
        lines = ["# NC cabin mesh %s (build/tools/interior_cabin.py)" % name,
                 "# cframe " + " ".join("%.6f" % v for v in comps),
                 "# size %.6f %.6f %.6f" % (size.x, size.y, size.z),
                 "# tris %d verts %d" % (len(faces), len(verts))]
        for k in verts:
            lines.append("v %.5f %.5f %.5f %.4f %.4f %.4f" % (k[0], k[1], k[2], k[6][0] / 255, k[6][1] / 255, k[6][2] / 255))
        for k in verts:
            lines.append("vn %.4f %.4f %.4f" % (k[3], k[4], k[5]))
        for f in faces:
            lines.append("f %d//%d %d//%d %d//%d" % (f[0], f[0], f[1], f[1], f[2], f[2]))
        with open(os.path.join(DATA, name + ".obj"), "w", encoding="ascii", newline="\n") as fh:
            fh.write("\n".join(lines) + "\n")
        mat_, refl, frame = MESHES[name][:3]
        variant = MESHES[name][3] if len(MESHES[name]) > 3 else ""
        manifest[name] = {"material": mat_, "reflectance": refl, "variant": variant, "frame": frame or "car", "cframe": comps,
                          "size": [size.x, size.y, size.z], "tris": len(faces), "verts": len(verts)}
    manifest["_glow"] = GLOW
    with open(os.path.join(DATA, "cabin_manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
    out = {k: (v["tris"], v["verts"]) for k, v in manifest.items() if not k.startswith("_")}
    out["total"] = sum(v[0] for v in out.values())
    out["glow"] = {k: round(v["crease_dev"], 4) for k, v in GLOW.items()}
    return out
