"""Two original futuristic cars, modelled procedurally as lean game meshes (Blender 5.2, headless).

blender --background --factory-startup --python tools\\model_cars.py -- [Nightfall] [Solara] [--quick] [--views v1,v2]

Writes reduced\\<Car>\\<Role>.fbx + report.json and the stills in shots\\modelled\\. No car names = both.
--quick: build and render the named views only (no export, no checks, no report). Frame of every output: Roblox studs,
+Y up, nose toward -Z, +X = the car's right (built in Blender's frame: x right, y toward the nose, z up; the export turns
it, as tools\\reduce_cars.py does).
"""
import bpy, bmesh, json, math, os, struct, sys, time, zlib
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(HERE, "shots", "modelled")
CARS = ("Nightfall", "Solara")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Tyre", "Rim")
TONED = ("Trim", "Interior", "Tyre", "Rim")  # roles with vertex colours
CAR_BUDGET, WHEEL_PAIR_MAX, INTERIOR_MAX, MESH_MAX = 12000, 520, 600, 10000
SMOOTH_ANGLE = 40.0  # degrees: edges sharper than this are hard; designed creases are marked hard whatever their angle
T0 = time.time()


def log(*a):
    print("[%6.1f]" % (time.time() - T0), *a, flush=True)


# ---------------------------------------------------------------- small maths

def unit(*v):
    v = np.array(v, float)
    return v / np.linalg.norm(v)


def pchip(xs, ys):
    """Monotone cubic interpolation of a table (Fritsch-Carlson): a function of x, clamped at the ends."""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    h, n = np.diff(xs), len(xs)
    d = np.diff(ys) / h
    m = np.empty(n)
    m[0], m[-1] = d[0], d[-1]
    for k in range(1, n - 1):
        if d[k - 1] * d[k] <= 0:
            m[k] = 0.0
        else:
            w1, w2 = 2 * h[k] + h[k - 1], h[k] + 2 * h[k - 1]
            m[k] = (w1 + w2) / (w1 / d[k - 1] + w2 / d[k])

    def f(x):
        x = np.clip(np.asarray(x, float), xs[0], xs[-1])
        k = np.clip(np.searchsorted(xs, x, side="right") - 1, 0, n - 2)
        t = (x - xs[k]) / h[k]
        return ((2 * t ** 3 - 3 * t ** 2 + 1) * ys[k] + (t ** 3 - 2 * t ** 2 + t) * h[k] * m[k] +
                (-2 * t ** 3 + 3 * t ** 2) * ys[k + 1] + (t ** 3 - t ** 2) * h[k] * m[k + 1])
    return f


def curves(table):
    """{name: f(y)} from a table {"y": [...], name: [...]} (one column per station)."""
    return {k: pchip(table["y"], v) for k, v in table.items() if k != "y"}


def resample(poly, n):
    """n points evenly spaced by arc length along a 2D or 3D polyline, ends included."""
    poly = np.asarray(poly, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(poly, axis=0), axis=1))]
    if d[-1] < 1e-12:
        return np.repeat(poly[:1], n, 0)
    s = np.linspace(0, d[-1], n)
    return np.stack([np.interp(s, d, poly[:, k]) for k in range(poly.shape[1])], 1)


def bez(p0, p1, p2, p3, n=128):
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t ** 2 * p2 + t ** 3 * p3


def hseg(p0, d0, p1, d1, n, k0=0.38, k1=0.38):
    """n points (p0 excluded, p1 included) along a cubic leaving p0 along unit d0 and arriving at p1 along unit d1,
    handles k * chord long; evenly spaced by arc length."""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    c = np.linalg.norm(p1 - p0)
    if c < 1e-9:
        return np.repeat(p1[None], n, 0)
    return resample(bez(p0, p0 + np.asarray(d0) * k0 * c, p1 - np.asarray(d1) * k1 * c, p1), n + 1)[1:]


def lin(p0, p1, n):
    t = np.linspace(0, 1, n + 1)[1:, None]
    return (1 - t) * np.asarray(p0, float) + t * np.asarray(p1, float)


def smooth01(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- mesh parts (arrays)

class Part:
    """Triangles with a material index per face (an index into the car's MATS table) and optional hard edges
    (vertex pairs)."""

    def __init__(self, co, tv, mi, sharp=()):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.tv = np.asarray(tv, np.int64).reshape(-1, 3)
        self.mi = np.broadcast_to(np.asarray(mi, np.int64), (len(self.tv),)).copy()
        self.sharp = np.asarray(sharp, np.int64).reshape(-1, 2)

    def mirrored(self):
        co = self.co * (-1, 1, 1)
        return Part(co, self.tv[:, ::-1], self.mi, self.sharp)


def join_parts(parts):
    cos, tvs, mis, sh, base = [], [], [], [], 0
    for p in parts:
        cos.append(p.co); tvs.append(p.tv + base); mis.append(p.mi); sh.append(p.sharp + base); base += len(p.co)
    return Part(np.vstack(cos), np.vstack(tvs), np.concatenate(mis), np.vstack(sh) if sh else ())


def quads_to_tris(grid, wrap_j=False):
    """Triangles of a structured grid of vertex ids (rows i, columns j); each quad split along its shorter diagonal
    (decided later, in tri_split, once coordinates exist). Returns (m, 4) quads."""
    g = np.asarray(grid)
    ni, nj = g.shape
    js = range(nj if wrap_j else nj - 1)
    return np.array([(g[i, j], g[i, (j + 1) % nj], g[i + 1, (j + 1) % nj], g[i + 1, j]) for i in range(ni - 1) for j in js])


def tri_split(co, quads):
    """Each quad (a, b, c, d) as two triangles along its shorter diagonal; degenerate ones (repeated ids) dropped."""
    a, b, c, d = quads.T
    ac = np.linalg.norm(co[a] - co[c], axis=1)
    bd = np.linalg.norm(co[b] - co[d], axis=1)
    t1 = np.where((ac <= bd)[:, None], np.c_[a, b, c], np.c_[a, b, d])
    t2 = np.where((ac <= bd)[:, None], np.c_[a, c, d], np.c_[b, c, d])
    tv = np.vstack([t1, t2])
    src = np.r_[np.arange(len(quads)), np.arange(len(quads))]
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2])
    return tv[ok], src[ok]


def coons(bottom, top, left, right):
    """Grid (len(left), len(bottom), 3) filling four boundary curves: bottom / top run along u (same count), left /
    right along v (same count); bottom[0] = left[0], bottom[-1] = right[0], top[0] = left[-1], top[-1] = right[-1]."""
    b, t, l, r = (np.asarray(c, float) for c in (bottom, top, left, right))
    nu, nv = len(b), len(l)
    u = np.linspace(0, 1, nu)[None, :, None]
    v = np.linspace(0, 1, nv)[:, None, None]
    P = (1 - v) * b[None] + v * t[None] + (1 - u) * l[:, None] + u * r[:, None]
    P -= ((1 - u) * (1 - v) * b[0] + u * (1 - v) * b[-1] + (1 - u) * v * t[0] + u * v * t[-1])
    P[0], P[-1], P[:, 0], P[:, -1] = b, t, l, r
    return P


def orient_by(part, core):
    """Each face turned to face away from core(face centre), a point inside the solid near it."""
    c = part.co[part.tv].mean(1)
    n = np.cross(part.co[part.tv[:, 1]] - part.co[part.tv[:, 0]], part.co[part.tv[:, 2]] - part.co[part.tv[:, 0]])
    want = c - np.array([core(x) for x in c])
    flip = (n * want).sum(1) < 0
    part.tv[flip] = part.tv[flip][:, ::-1]
    return part


def lathe(profile, n, mats, centre=(0, 0, 0), axis="z", start=0.0, sharp_rows=(), outward=1):
    """Surface of revolution: profile = [(r, h)] (h along the axis), n steps round; mats = material index per profile
    segment. Points with r = 0 collapse to one vertex. sharp_rows: profile indices whose ring is a hard edge."""
    profile = np.asarray(profile, float)
    ang = start + 2 * math.pi * np.arange(n) / n
    co, rings = [], []
    for r, h in profile:
        if r < 1e-6:
            rings.append([len(co)] * n); co.append((0.0, 0.0, h))
        else:
            rings.append(list(range(len(co), len(co) + n)))
            co += [(r * math.cos(a), r * math.sin(a), h) for a in ang]
    co = np.array(co)
    quads, qm = [], []
    for k in range(len(profile) - 1):
        for j in range(n):
            quads.append((rings[k][j], rings[k][(j + 1) % n], rings[k + 1][(j + 1) % n], rings[k + 1][j]))
            qm.append(mats[k])
    quads = np.array(quads)
    tv, src = tri_split(co, quads)
    # winding: the first profile segment faces away from the axis (outward = 1) or toward it (-1); the rest follows
    first = src < n
    nrm = np.cross(co[tv[first, 1]] - co[tv[first, 0]], co[tv[first, 2]] - co[tv[first, 0]])
    rad = co[tv[first]].mean(1) * (1, 1, 0)
    if (nrm * rad).sum() * outward < 0:
        tv = tv[:, ::-1]
    sharp = [(rings[k][j], rings[k][(j + 1) % n]) for k in sharp_rows for j in range(n) if profile[k][0] > 1e-6]
    if axis == "x":
        co = co[:, [2, 0, 1]]
    elif axis == "y":
        co = co[:, [1, 2, 0]]
    return Part(co + np.asarray(centre, float), tv, np.asarray(qm)[src], sharp)


def box_part(lo, hi, mi):
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    co = np.array([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], float)
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    tv = np.array([t for a, b, c, d in q for t in ((a, b, c), (a, c, d))])
    return Part(co, tv, mi, [(a, b) for a, b in ((0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4),
                                                  (0, 4), (1, 5), (2, 6), (3, 7))])


def sym_box(x1, y0, y1, z0, z1, mi):
    """A box centred on x = 0 (x -x1..x1), built as its right half and mirrored (close_half), so its triangles are
    exactly symmetric (a whole box crossing x = 0 is split along one diagonal per face)."""
    return close_half(box_part((0.0, y0, z0), (x1, y1, z1), mi))


def sweep(path, shape, mi, up=(0, 0, 1), closed_shape=True, cap=True):
    """A cross-section `shape` [(s, t)] swept along a 3D path: s along the path's side vector (up x tangent), t along
    `up` corrected to be square to the tangent. Ends capped (fans) when cap."""
    path = np.asarray(path, float)
    shape = np.asarray(shape, float)
    n = len(path)
    tan = np.gradient(path, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    up = np.broadcast_to(np.asarray(up, float), path.shape)
    side = np.cross(up, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    upc = np.cross(tan, side)
    co = (path[:, None, :] + shape[None, :, 0, None] * side[:, None, :] + shape[None, :, 1, None] * upc[:, None, :])
    co = co.reshape(-1, 3)
    m = len(shape)
    grid = np.arange(n * m).reshape(n, m)
    q = quads_to_tris(grid, wrap_j=closed_shape)
    tv, src = tri_split(co, q)
    if not cap:
        return Part(co, tv, mi)
    cen = np.array([co[grid[0]].mean(0), co[grid[-1]].mean(0)])
    co2 = np.vstack([co, cen])
    caps = []
    for i, ci, rev in ((0, len(co), True), (n - 1, len(co) + 1, False)):
        ring = grid[i]
        for j in range(m if closed_shape else m - 1):
            t = (ring[j], ring[(j + 1) % m], ci)
            caps.append(t[::-1] if rev else t)
    return Part(co2, np.vstack([tv, caps]), mi, [(grid[i, j], grid[i, (j + 1) % m]) for i in (0, n - 1) for j in range(m)])


# ---------------------------------------------------------------- Blender objects

PLACEHOLDER = []


def placeholder_materials(n):
    while len(PLACEHOLDER) < n:
        PLACEHOLDER.append(bpy.data.materials.new("m%02d" % len(PLACEHOLDER)))
    return PLACEHOLDER[:n]


def to_object(part, name, nmat=32):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(part.co)); me.vertices.foreach_set("co", part.co.astype("f4").ravel())
    me.loops.add(len(part.tv) * 3); me.loops.foreach_set("vertex_index", part.tv.astype("i4").ravel())
    me.polygons.add(len(part.tv))
    me.polygons.foreach_set("loop_start", np.arange(0, len(part.tv) * 3, 3, dtype="i4"))
    me.update(calc_edges=True)
    me.polygons.foreach_set("material_index", part.mi.astype("i4"))
    for m in placeholder_materials(nmat):
        me.materials.append(m)
    if len(part.sharp):
        key = {tuple(sorted(e.vertices)): e.index for e in me.edges}
        flags = np.zeros(len(me.edges), bool)
        for a, b in part.sharp:
            k = key.get((min(a, b), max(a, b)))
            if k is not None:
                flags[k] = True
        me.attributes.new("sharp_edge", "BOOLEAN", "EDGE").data.foreach_set("value", flags)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def from_object(ob):
    """Part from a mesh object (triangulated first); sharp edges kept."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3], quad_method="BEAUTY", ngon_method="BEAUTY")
    me = bpy.data.meshes.new("tmp"); bm.to_mesh(me); bm.free()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    tv = np.empty(len(me.polygons) * 3, "i4"); me.polygons.foreach_get("vertices", tv)
    mi = np.empty(len(me.polygons), "i4"); me.polygons.foreach_get("material_index", mi)
    sharp = []
    if "sharp_edge" in me.attributes:
        f = np.zeros(len(me.edges), bool); me.attributes["sharp_edge"].data.foreach_get("value", f)
        ev = np.empty(len(me.edges) * 2, "i4"); me.edges.foreach_get("vertices", ev)
        sharp = ev.reshape(-1, 2)[f]
    bpy.data.meshes.remove(me)
    return Part(co.reshape(-1, 3), tv.reshape(-1, 3), mi, sharp)


def drop(ob):
    me = ob.data
    bpy.data.objects.remove(ob)
    if me.users == 0:
        bpy.data.meshes.remove(me)


def boolean(base, cutters, op="DIFFERENCE", solver="EXACT"):
    """base Part minus (or plus) cutter Parts, faces keeping their material indices. Returns a Part."""
    ob = to_object(base, "bool_base")
    cobs = [to_object(c, "bool_cut") for c in cutters]
    for c in cobs:
        mod = ob.modifiers.new("b", "BOOLEAN")
        mod.operation, mod.solver, mod.object, mod.material_mode = op, solver, c, "INDEX"
        c.hide_render = c.hide_viewport = True
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear(); ob.data = me
    bpy.data.meshes.remove(old)
    out = from_object(ob)
    drop(ob)
    for c in cobs:
        drop(c)
    return out


def weld(part, dist=1e-5):
    """Merge coincident vertices; drop degenerate and doubled faces and unused vertices (sharp edges kept)."""
    ob = to_object(part, "weld")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context="FACES")
    seen, dup = set(), []
    for f in bm.faces:
        k = frozenset(v.index for v in f.verts)
        if k in seen:
            dup.append(f)
        seen.add(k)
    bmesh.ops.delete(bm, geom=dup, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def outward(part):
    """Faces turned consistently outward (a closed, manifold part)."""
    ob = to_object(part, "orient")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def bvh(part):
    return BVHTree.FromPolygons(part.co.tolist(), part.tv.tolist())


# ---------------------------------------------------------------- solids (cutters and small parts)

AXES = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}  # (outline u axis, outline v axis, extrusion axis)


def prism(outline, a0, a1, axis, mi, sharp=True):
    """A closed prism: a convex 2D outline [(u, v)] (any winding) extruded from a0 to a1 along `axis`; the outline's
    u / v are the other two axes in AXES order (x: (y, z), y: (x, z), z: (x, y))."""
    o = np.asarray(outline, float)
    n = len(o)
    iu, iv, ia = AXES[axis]
    co = np.zeros((2 * n + 2, 3))
    for k, a in enumerate((a0, a1)):
        co[k * n:(k + 1) * n, iu], co[k * n:(k + 1) * n, iv], co[k * n:(k + 1) * n, ia] = o[:, 0], o[:, 1], a
    c = o.mean(0)
    for k, a in enumerate((a0, a1)):
        co[2 * n + k, iu], co[2 * n + k, iv], co[2 * n + k, ia] = c[0], c[1], a
    tv = []
    for j in range(n):
        j1 = (j + 1) % n
        tv += [(j, j1, n + j1), (j, n + j1, n + j)]
        tv += [(2 * n, j1, j), (2 * n + 1, n + j, n + j1)]
    sh = [(j, (j + 1) % n) for j in range(n)] + [(n + j, n + (j + 1) % n) for j in range(n)] if sharp else ()
    p = Part(co, tv, mi, sh)
    centre = co.mean(0)
    return orient_by(p, lambda x: centre)


def stadium(u0, u1, v0, v1, n=6):
    """A convex outline: the rectangle u0..u1 x v0..v1 with both u ends rounded (half circles of radius (v1-v0)/2)."""
    r = (v1 - v0) / 2
    vc = (v0 + v1) / 2
    pts = []
    for cu, a0 in ((u1 - r, -math.pi / 2), (u0 + r, math.pi / 2)):
        for k in range(n + 1):
            a = a0 + math.pi * k / n
            pts.append((cu + r * math.cos(a), vc + r * math.sin(a)))
    return pts


def bezel(surf, cx, cz, r_in, r_out, mi, n=16, depth=0.30, proud=0.05):
    """A raised round bezel at an outlet (a hole along -y in a tail face at (cx, cz)): a short tube inside the hole,
    a lip facing back `proud` behind the face and a skirt into the body. The face's position is measured."""
    ys = []
    for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
        h = surf.ray_cast(Vector((cx + (r_out + 0.02) * math.cos(a), -20.0, cz + (r_out + 0.02) * math.sin(a))),
                          Vector((0, 1, 0)))
        if h[0] is not None:
            ys.append(h[0].y)
    face = min(ys) if ys else -8.0
    lip = face - proud
    p = lathe([(r_in, lip + depth), (r_in, lip), (r_out, lip), (r_out, lip + depth)], n, [mi, mi, mi], axis="y",
              centre=(cx, 0, cz), outward=-1, sharp_rows=(1, 2))
    p.lip_y = lip  # the outlet's exit plane (Blender y), for the game's BOOST anchors
    return p


def ellipsoid(centre, radii, mi, nu=20, nv=10):
    prof = [(math.sin(math.pi * k / nv), -math.cos(math.pi * k / nv)) for k in range(nv + 1)]
    p = lathe(prof, nu, [mi] * nv)
    p.co = p.co * np.asarray(radii, float) + np.asarray(centre, float)
    c = np.asarray(centre, float)
    p.sharp = np.zeros((0, 2), np.int64)
    return orient_by(p, lambda x: c)


def airfoil_wing(x0, x1, y_le, chord, z, thick, mi, sweep=0.0, n_span=10, droop=0.0):
    """A wing (closed) spanning x0..x1: a flat-bottomed airfoil of `chord` (leading edge at y_le, toward +y),
    `thick` deep, at height z; the leading edge sweeps back by `sweep` per stud of span and the tips droop."""
    prof = [(0.00, 0.00), (0.06, 0.55), (0.25, 0.95), (0.55, 0.80), (1.00, 0.10), (1.00, 0.00), (0.55, -0.22),
            (0.20, -0.30), (0.05, -0.20)]
    xs = np.linspace(x0, x1, n_span + 1)
    rings = []
    for x in xs:
        s = abs(x) * sweep
        dz = -droop * (abs(x) / max(abs(x0), abs(x1))) ** 3
        rings.append([(x, y_le - s - c * chord, z + dz + t * thick) for c, t in prof])
    co = np.array(rings).reshape(-1, 3)
    m = len(prof)
    grid = np.arange(len(co)).reshape(len(xs), m)
    tv, _ = tri_split(co, quads_to_tris(grid, wrap_j=True))
    caps = []
    for i, rev in ((0, False), (len(xs) - 1, True)):
        ring = grid[i]
        for j in range(1, m - 1):
            t = (ring[0], ring[j], ring[j + 1])
            caps.append(t[::-1] if rev else t)
    p = Part(co, np.vstack([tv, caps]), mi, [(grid[i, 0], grid[i + 1, 0]) for i in range(len(xs) - 1)] +
             [(grid[i, 4], grid[i + 1, 4]) for i in range(len(xs) - 1)] +
             [(grid[i, j], grid[i, (j + 1) % m]) for i in (0, len(xs) - 1) for j in range(m)])
    return outward(weld(p))


# ---------------------------------------------------------------- half bodies and symmetry

def half_body(sections, ys, n_floor, n_side, cap_bulge=(0.0, 0.0)):
    """A closed half body (x >= 0) from half-sections (each K points from the bottom centre (x = 0) round the right
    side to the top centre (x = 0)) at stations ys (tail first): the loft, a Coons patch closing each end (the end
    section's floor part, side part and top part are its edges; n_floor floor segments = top segments) bulged by
    cap_bulge (tail, nose) along y, and the centre-plane cap at x = 0. Sharp: each end's outline. Returns (Part,
    grid ids)."""
    S = np.asarray(sections, float)  # (ns, K, 2)
    ns, K, _ = S.shape
    co = np.zeros((ns, K, 3))
    co[:, :, 0], co[:, :, 2] = S[:, :, 0], S[:, :, 1]
    co[:, :, 1] = np.asarray(ys)[:, None]
    grid = np.arange(ns * K).reshape(ns, K)
    co = co.reshape(-1, 3)
    quads = list(quads_to_tris(grid))
    verts = list(co)
    sharp = []
    centre_ids = {}
    for end, i, bulge in (("tail", 0, cap_bulge[0]), ("nose", ns - 1, cap_bulge[1])):
        ids = grid[i]
        nf = n_floor
        ntop = K - 1 - (nf + n_side)
        assert ntop == nf, (ntop, nf)
        bottom = [co[ids[j]] for j in range(nf, -1, -1)]          # F .. B (u: 0 at the side, 1 at the centre)
        top = [co[ids[j]] for j in range(nf + n_side, K)]          # S .. T
        right = [co[ids[j]] for j in range(nf, nf + n_side + 1)]   # F .. S
        zb, zt = co[ids[0]][2], co[ids[-1]][2]
        left = [np.array((0.0, co[ids[0]][1], zb + (zt - zb) * t)) for t in np.linspace(0, 1, n_side + 1)]
        P = coons(bottom, top, right, left)  # (n_side+1, nf+1, 3): rows v (bottom->top), columns u (side->centre)
        nv, nu = P.shape[:2]
        u = np.linspace(0, 1, nu)[None, :]
        v = np.linspace(0, 1, nv)[:, None]
        sgn = 1 if end == "nose" else -1
        P[:, :, 1] += sgn * bulge * (u * (2 - u)) * (4 * v * (1 - v))
        pid = np.zeros((nv, nu), np.int64)
        for a in range(nv):
            for b in range(nu):
                if a == 0:
                    pid[a, b] = ids[nf - b]
                elif a == nv - 1:
                    pid[a, b] = ids[nf + n_side + b]
                elif b == 0:
                    pid[a, b] = ids[nf + a]
                else:
                    pid[a, b] = len(verts); verts.append(P[a, b])
        quads += list(quads_to_tris(pid))
        centre_ids[end] = [pid[a, nu - 1] for a in range(nv)]  # bottom -> top at x = 0
        sharp += [(ids[j], ids[j + 1]) for j in range(K - 1)]
    verts = np.array(verts)
    tv, src = tri_split(verts, np.array(quads))
    # where each triangle came from: the loft column j (section segment), or for a cap the side segment its row
    # starts from (so a column rule colours the caps' bands too); -1 = the centre-plane cap
    nl = (ns - 1) * (K - 1)
    ncap = n_side * n_floor
    col = np.where(src < nl, src % (K - 1), n_floor + ((src - nl) % ncap) // n_floor)
    # centre-plane cap: bottom row tail->nose, nose centre line up, top row nose->tail, tail centre line down
    loop = list(grid[:, 0]) + centre_ids["nose"][1:] + list(grid[::-1, K - 1])[1:] + centre_ids["tail"][::-1][1:-1]
    cap = cap_polygon(verts, loop)
    part = Part(verts, np.vstack([tv, cap]), 0, sharp)
    part.col = np.r_[col, np.full(len(cap), -1)]
    return part, grid


def cap_polygon(verts, loop):
    """Triangles filling a planar loop of vertex ids (x = 0 plane), by bmesh's triangle fill."""
    bm = bmesh.new()
    vs = [bm.verts.new(verts[i]) for i in loop]
    es = [bm.edges.new((vs[k], vs[(k + 1) % len(vs)])) for k in range(len(vs))]
    res = bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=es)
    idx = {v: loop[k] for k, v in enumerate(vs)}
    tris = [[idx[v] for v in f.verts] for f in bm.faces if len(f.verts) == 3 and all(v in idx for v in f.verts)]
    bm.free()
    return np.array(tris, np.int64).reshape(-1, 3)


def close_half(part):
    """Drop the faces on the symmetry plane, snap the plane's vertices to x = 0, mirror, weld: the whole part, exactly
    symmetric."""
    co = part.co.copy()
    on = np.abs(co[:, 0]) < 2e-5
    co[on, 0] = 0.0
    plane = on[part.tv].all(1)
    keep = ~plane
    half = Part(co, part.tv[keep], part.mi[keep], part.sharp)
    whole = join_parts([half, half.mirrored()])
    return weld(whole, 1e-6)


def mirror_whole(part):
    """A part built on the right (x > 0) plus its mirror image."""
    return join_parts([part, part.mirrored()])


# ---------------------------------------------------------------- surface strips (lights and accents)

def surface_strip(surf, path, width, mi, proud=0.03, sink=0.04, taper=0.0, n=None, up_hint=None, centre=False):
    """A thin bar following `path` (3D points near the surface `surf`, a BVH), its top `proud` above the surface and
    its walls going `sink` into it (no coplanar faces; no bottom: it is inside the body). width may be a number or a
    function of the path parameter t in [0, 1]; taper rounds the ends over that fraction of the length. centre: the
    path runs along the symmetry plane and only the bar's right half is built (its left wall on x = 0: close_half
    drops that wall and mirrors the rest, so the bar is exactly symmetric)."""
    path = resample(np.asarray(path, float), n or len(path))
    hits = []
    for p in path:  # straight onto the body along -up_hint (a smooth curve on a faceted surface), else the nearest
        h = surf.ray_cast(Vector(p), -Vector(up_hint)) if up_hint is not None else (None,)
        hits.append(h if h[0] is not None else surf.find_nearest(Vector(p)))
    pts = np.array([h[0] for h in hits])
    nrm = np.array([h[1] for h in hits])
    if centre:
        pts[:, 0] = 0.0
        nrm[:, 0] = 0.0
    if up_hint is not None:
        nrm = np.where((nrm @ np.asarray(up_hint, float) < 0)[:, None], -nrm, nrm)
    for _ in range(2):
        nrm = np.array([np.mean(nrm[max(0, i - 1):i + 2], 0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    tan = np.gradient(pts, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(nrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    if centre:
        side = np.c_[np.ones(len(side)), np.zeros(len(side)), np.zeros(len(side))]
    t = np.linspace(0, 1, len(pts))
    w = np.array([width(x) for x in t]) if callable(width) else np.full(len(pts), float(width))
    if taper:
        w *= np.sqrt(np.clip(np.minimum(t, 1 - t) / taper, 0.0, 1.0)) * 0.85 + 0.15
    hw = w[:, None] / 2
    left = pts if centre else pts - side * hw  # centre: the half bar from the plane out to +hw
    rows = [left - nrm * sink, left + nrm * proud, pts + side * hw + nrm * proud, pts + side * hw - nrm * sink]
    co = np.stack(rows, 1).reshape(-1, 3)
    m = len(pts)
    grid = np.arange(m * 4).reshape(m, 4)
    q = [(grid[i, j], grid[i, j + 1], grid[i + 1, j + 1], grid[i + 1, j]) for i in range(m - 1) for j in range(3)]
    q += [(grid[0, 3], grid[0, 2], grid[0, 1], grid[0, 0]), (grid[-1, 0], grid[-1, 1], grid[-1, 2], grid[-1, 3])]
    tv, src = tri_split(co, np.array(q))
    sharp = [(grid[i, 1], grid[i + 1, 1]) for i in range(m - 1)] + [(grid[i, 2], grid[i + 1, 2]) for i in range(m - 1)]
    # each face turned outward: the end caps along the path's ends, the rest away from a line inside the bar
    inner = pts + nrm * ((proud - sink) / 2) + (side * hw / 2 if centre else 0.0)
    cen = co[tv].mean(1)
    fn = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    nq = (m - 1) * 3
    want = np.array([-tan[0] if s == nq else tan[-1] if s == nq + 1 else
                     c - inner[int(np.argmin(np.linalg.norm(inner - c, axis=1)))] for s, c in zip(src, cen)])
    flip = (fn * want).sum(1) < 0
    tv[flip] = tv[flip][:, ::-1]
    return Part(co, tv, mi, sharp)


# ---------------------------------------------------------------- NIGHTFALL

NF_MATS = [("Paint", None), ("Trim", (22, 22, 25)), ("Trim", (36, 37, 42)), ("Trim", (60, 62, 68)),
           ("Accent", None), ("HeadLamp", None), ("TailLamp", None), ("Glass", None),
           ("Interior", (30, 31, 35)), ("Interior", (48, 49, 55)), ("Interior", (72, 74, 80))]
NP, NT0, NT1, NT2, NA, NH, NTL, NG, NI0, NI1, NI2 = range(11)

# Defining curves, Blender frame (y toward the nose, z up), studs. One column per station.
NF_TABLE = {
    "y":  [-8.00, -7.70, -7.20, -6.40, -5.50, -4.60, -3.60, -2.60, -1.60, -0.60, 0.40, 1.40, 2.40, 3.40, 4.40, 5.40,
           6.30, 7.00, 7.50, 7.85],
    "zf": [1.20, 1.08, 0.98, 0.92, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90, 0.90,
           0.91, 0.94, 0.98, 1.04],
    "wf": [2.55, 2.75, 2.88, 2.98, 3.00, 2.94, 2.80, 2.66, 2.60, 2.60, 2.62, 2.68, 2.80, 2.90, 2.95, 2.93,
           2.85, 2.72, 2.52, 2.28],
    # W: the widest line. Over the pods it is the fenders' belly, high; along the door it drops to the sill blade's
    # edge (the cyan line) and rises gently toward the rear
    "wm": [3.05, 3.24, 3.38, 3.47, 3.50, 3.46, 3.34, 3.27, 3.25, 3.25, 3.26, 3.28, 3.32, 3.40, 3.45, 3.43,
           3.36, 3.22, 3.02, 2.76],
    "zm": [1.95, 2.00, 2.05, 2.08, 2.08, 2.02, 1.80, 1.56, 1.45, 1.40, 1.36, 1.33, 1.36, 1.55, 1.82, 1.88,
           1.84, 1.78, 1.70, 1.62],
    # S: the shoulder. Over the door it stands out almost as far as the sill blade (an overhanging crease over a
    # concave door); over the pods it is the fenders' crest, inboard of a rounded flank
    "ws": [2.72, 2.88, 2.98, 3.04, 3.06, 3.06, 3.10, 3.16, 3.18, 3.18, 3.18, 3.18, 3.14, 3.00, 2.88, 2.82,
           2.70, 2.56, 2.40, 2.22],
    "zs": [2.85, 3.10, 3.40, 3.62, 3.70, 3.62, 3.30, 3.14, 3.10, 3.08, 3.08, 3.09, 3.16, 3.32, 3.45, 3.40,
           3.24, 3.08, 2.95, 2.85],
    "xr": [0.34, 0.35, 0.36, 0.38, 0.40, 0.44, 0.70, 1.10, 1.40, 1.50, 1.50, 1.40, 0.82, 0.80, 0.78, 0.76,
           0.73, 0.70, 0.66, 0.62],
    # R / T: the bonnet's raised middle panel (and the decks under the glass) falling from the cowl to a full,
    # gently arched nose edge
    "zr": [2.78, 2.86, 2.94, 3.00, 3.06, 3.10, 3.24, 3.32, 3.34, 3.34, 3.34, 3.34, 3.22, 3.04, 2.88, 2.80,
           2.74, 2.70, 2.68, 2.66],
    "zc": [2.83, 2.91, 2.99, 3.05, 3.12, 3.16, 3.28, 3.38, 3.40, 3.40, 3.40, 3.40, 3.26, 3.10, 2.96, 2.85,
           2.77, 2.72, 2.70, 2.68],
    "scoop": [0.00, 0.00, 0.00, 0.00, 0.00, 0.00, 0.05, 0.12, 0.15, 0.16, 0.16, 0.14, 0.06, 0.00, 0.00, 0.00,
              0.00, 0.00, 0.00, 0.00],
    # how the top leaves the shoulder inward: + down into the bonnet's / deck's valley, - up toward the glass
    "dip":  [0.10, 0.14, 0.18, 0.20, 0.22, 0.10, -0.20, -0.35, -0.35, -0.35, -0.35, -0.35, -0.10, 0.16, 0.16, 0.12,
             0.08, 0.05, 0.03, 0.02],
    # the side's lean leaving W (lw: - = inward) and arriving at S (ls: + = outward, an overhang; - = a tumblehome)
    "lw": [-0.10, -0.10, -0.10, -0.08, -0.05, -0.10, -0.50, -0.95, -1.00, -1.00, -1.00, -1.00, -0.90, -0.45, -0.08,
           -0.05, -0.08, -0.10, -0.10, -0.10],
    "ls": [-1.40, -1.40, -1.50, -1.60, -1.60, -1.20, -0.05, 0.70, 0.80, 0.80, 0.80, 0.80, 0.65, -0.30, -1.40, -1.60,
           -1.50, -1.40, -1.30, -1.20],
}
NF_N = dict(floor=6, corner=4, side=8, top=4, bulge=2)
NF_Y_END = (-8.00, 8.00)  # the end caps (tail, nose)


def nf_stations():
    a = [-7.88, -7.70, -7.48, -7.20, -6.88, -6.52, -6.14]
    b = list(np.round(np.arange(-5.76, 5.80, 0.36), 3))
    c = [6.10, 6.42, 6.72, 7.00, 7.25, 7.46, 7.63, 7.76, 7.86]
    return np.array(a + b + c)


def nf_section(y, C):
    v = {k: float(f(y)) for k, f in C.items()}
    B, F = (0.0, v["zf"]), (v["wf"], v["zf"])
    W, S = (v["wm"], v["zm"]), (v["ws"], v["zs"])
    R, T = (v["xr"], v["zr"]), (0.0, v["zc"])
    side = hseg(W, unit(v["lw"], 1), S, unit(v["ls"], 1), NF_N["side"], 0.45, 0.42)
    if v["scoop"] > 0:  # the door scallop: the side pushed in, most just under the shoulder
        t = np.linspace(0, 1, NF_N["side"] + 1)[1:]
        g = np.sin(np.pi * np.clip(t / 0.92, 0, 1)) ** 1.4
        tan = np.gradient(np.vstack([W, side]), axis=0)[1:]
        inward = np.c_[-tan[:, 1], tan[:, 0]]
        inward /= np.linalg.norm(inward, axis=1)[:, None]
        inward *= np.sign((inward * np.array([-1.0, 0.0])).sum(1))[:, None]  # pointing toward the centre
        side = side + inward * (v["scoop"] * g)[:, None]
    half = np.vstack([[B], lin(B, F, NF_N["floor"]),
                      hseg(F, (1, 0), W, (0, 1), NF_N["corner"], 0.55, 0.55),
                      side,
                      hseg(S, unit(-1, -v["dip"]), R, unit(-1, 0.12), NF_N["top"], 0.40, 0.40),
                      hseg(R, unit(-1, 0.12), T, (-1, 0), NF_N["bulge"], 0.45, 0.45)])
    return half


def nf_anchor(name):
    n = NF_N
    return {"B": 0, "F": n["floor"], "W": n["floor"] + n["corner"], "S": n["floor"] + n["corner"] + n["side"],
            "R": n["floor"] + n["corner"] + n["side"] + n["top"],
            "T": n["floor"] + n["corner"] + n["side"] + n["top"] + n["bulge"]}[name]


def nf_body():
    """The closed half body (Paint, underside Trim), before any cut."""
    C = curves(NF_TABLE)
    ys = np.r_[NF_Y_END[0] + 0.0, nf_stations(), NF_Y_END[1] - 0.0]
    secs = []
    for y in ys:
        yy = np.clip(y, NF_TABLE["y"][0], NF_TABLE["y"][-1])
        s = nf_section(yy, C)
        secs.append(s)
    # the ends: the sections narrow as the nose / tail rounds off in plan view (the caps fill what is left)
    secs = np.array(secs)
    for k, y in enumerate(ys):
        for y0, y1, shrink in ((7.45, 8.00, 0.12), (-7.30, -8.00, 0.16)):
            t = (y - y0) / (y1 - y0)
            if 0 < t <= 1:
                secs[k][:, 0] *= 1 - shrink * t ** 2
    part, grid = half_body(secs, ys, NF_N["floor"], NF_N["corner"] + NF_N["side"], cap_bulge=(0.05, 0.0))
    # the floor and the tumble-under below the widest line are dark cladding (a clean border along that grid line)
    part.mi[(part.col >= 0) & (part.col < nf_anchor("W"))] = NT0
    part.mi[part.col == -1] = NT0
    # the shoulder line and the widest line are designed creases
    S, W = nf_anchor("S"), nf_anchor("W")
    sharp = [(grid[i, a], grid[i + 1, a]) for a in (S, W) for i in range(len(ys) - 1)]
    part.sharp = np.vstack([part.sharp, np.array(sharp)])
    # plan-view sweep of the nose: the corners pulled back
    co = part.co
    # (above the bumper only: the bumper's face stays square across, so the intake's side walls reach its front)
    w = smooth01((co[:, 1] - 5.5) / 2.5) * smooth01((co[:, 2] - 1.70) / 0.30)
    co[:, 1] -= 0.05 * w * co[:, 0] ** 2  # a blunt, wide nose face as in the reference
    w = smooth01((-co[:, 1] - 6.3) / 1.7)
    co[:, 1] += 0.055 * w * co[:, 0] ** 2
    return outward(weld(part))


def planar_dissolve(part, angle=0.6, keep=()):
    """Merge coplanar faces of one material (flat floors, cut walls) and re-triangulate: fewer triangles, same
    shape. Sharp edges and material borders stay; faces of the `keep` materials (the lofted paint skin, whose long
    merged slivers would streak its smooth shading) are left as they are."""
    ob = to_object(part, "dissolve")
    bm = bmesh.new(); bm.from_mesh(ob.data)

    def free(el):
        return all(f.material_index not in keep for f in el.link_faces)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False,
                             verts=[v for v in bm.verts if free(v)], edges=[e for e in bm.edges if free(e)],
                             delimit={"MATERIAL", "SHARP"})
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


NF_POD = 0.92  # thruster pod radius
NF_PODS = ((2.55, 4.90), (2.55, -4.85))  # right-hand pod centres (x, y); the left ones mirrored
NF_OUTLET = (1.05, 1.95, 0.27)  # right-hand BOOST outlet in the tail: x, z, hole radius
EXITS = {}  # car -> the BOOST outlets' exit plane (Blender y of the bezel lips), set by the builders


def nf_pod(cx, cy):
    """A thruster pod: a dark can whose top is buried in the body, a glowing ring wrapping its bottom edge (seen from
    the side as a line, from below as a ring) and a dark nozzle cone inside it; lowest point exactly 0.6."""
    r = NF_POD
    prof = [(r - 0.03, 1.92), (r, 1.20), (r, 0.84), (r - 0.07, 0.66), (r - 0.13, 0.60), (r - 0.36, 0.60),
            (r - 0.42, 0.67), (0.20, 0.92), (0.0, 0.96)]
    mats = [NT1, NT1, NA, NA, NA, NT0, NT0, NT0]
    return lathe(prof, 24, mats, centre=(cx, cy, 0.0), sharp_rows=(2, 5))


def nf_strip_paths(C):
    """Paths (right side) of the light lines, as 3D points near the body (projected onto it later)."""
    # the nose signature: a blade across the nose's upper face with a shallow V at the centre, its ends turning down
    # into short fangs at the corners
    blade = [(0.00, 9.0, 1.95), (0.45, 9.0, 2.04), (1.00, 9.0, 2.11), (1.55, 9.0, 2.14), (1.95, 9.0, 2.13),
             (2.17, 9.0, 2.05), (2.27, 9.0, 1.86), (2.30, 9.0, 1.56)]
    head = [(1.12, 9.0, 2.37), (1.55, 9.0, 2.41), (1.92, 9.0, 2.43), (2.12, 9.0, 2.39)]
    sill = [(4.5, y, float(C["zm"](y))) for y in np.linspace(3.30, -3.30, 28)]  # along the sill blade's edge W
    tail = [(x, -9.5, 2.55) for x in np.linspace(0.0, 2.40, 14)]  # clear above the BOOST bezels (top 2.28)
    return blade, head, sill, tail


def seat(x0, x1, y_front, y_back, f, recline, cushion_tone, frame_tone, back_h=1.45):
    """A bucket seat (right-hand one; mirror it for the other): a cushion with raised side bolsters, a reclined back
    with side wings, and a headrest; all boxes, the back turned back by `recline` degrees about its foot."""
    xc = (x0 + x1) / 2
    parts = [box_part((x0 + 0.12, y_back, f), (x1 - 0.12, y_front, f + 0.40), cushion_tone),
             box_part((x0, y_back, f), (x0 + 0.14, y_front - 0.15, f + 0.56), frame_tone),
             box_part((x1 - 0.14, y_back, f), (x1, y_front - 0.15, f + 0.56), frame_tone)]
    yb = y_back
    back = [box_part((x0 + 0.10, yb - 0.32, f + 0.30), (x1 - 0.10, yb, f + 0.30 + back_h), cushion_tone),
            box_part((x0, yb - 0.36, f + 0.36), (x0 + 0.14, yb + 0.04, f + 0.20 + back_h * 0.75), frame_tone),
            box_part((x1 - 0.14, yb - 0.36, f + 0.36), (x1, yb + 0.04, f + 0.20 + back_h * 0.75), frame_tone),
            box_part((xc - 0.26, yb - 0.30, f + 0.30 + back_h), (xc + 0.26, yb - 0.04, f + 0.62 + back_h), frame_tone)]
    # + about X tips the top toward -y, the back of the car (the first version's - leaned the backs over the cushions)
    tilt = (Matrix.Translation((0, yb, f + 0.3)) @ Matrix.Rotation(math.radians(recline), 4, "X") @
            Matrix.Translation((0, -yb, -(f + 0.3))))
    for b in back:
        b.co = np.array([tilt @ Vector(v) for v in b.co])
    return join_parts(parts + back)


def nf_interior():
    """Two bucket seats, a centre spine and a dash under the windscreen (right half + mirror; Interior tones). The
    cabin's floor and walls are the cut's own faces."""
    f = NF_CABIN_FLOOR
    seats = mirror_whole(seat(0.42, 1.68, -0.25, -1.45, f, 18, NI1, NI2))
    spine = sym_box(0.28, -1.7, 1.2, f, f + 0.55, NI2)
    dash = sym_box(1.95, 1.05, 1.85, f + 0.85, f + 1.25, NI2)
    screen = sym_box(0.55, 1.10, 1.30, f + 1.25, f + 1.48, NI1)
    return join_parts([seats, spine, dash, screen])


def build_nightfall():
    body = nf_body()
    surf = bvh(body)
    glass = glass_canopy(surf, NF_CANOPY)
    cutters = [cabin_cutter(NF_CANOPY, inset=0.45, span=NF_CABIN_Y)]  # walls well inside the concave doors
    # front intake: one wide low opening across the nose, rounded ends (the grille-less nose)
    cutters.append(prism(stadium(-0.6, 1.50, 1.15, 1.66, 6), 7.35, 9.0, "y", NT0))  # solid cheeks either side
    # side intakes at the back of the concave door, ahead of the rear haunch: a tall trapezoid, its front edge
    # raked back, 0.5-0.6 deep
    cutters.append(prism([(-2.30, 1.85), (-3.95, 1.85), (-3.70, 2.85), (-3.05, 2.85)], 2.50, 4.0, "x", NT0))
    # pockets over the thruster pods (shallow domes into the underside, scalloping the lower edge of the side)
    for cx, cy in NF_PODS:
        cutters.append(ellipsoid((cx, cy, 1.0), (1.25, 1.30, 0.84), NT1, 24, 10))
    # diffuser channel and the two BOOST outlets in the tail (the outlets' bezels clear of the diffuser's roof and
    # of the lamp bar above them)
    cutters.append(prism([(-0.6, 0.9), (2.2, 0.9), (2.2, 1.46), (-0.6, 1.56)], -9.0, -7.20, "y", NT0))
    cutters.append(prism([(NF_OUTLET[0] + NF_OUTLET[2] * math.cos(a), NF_OUTLET[1] + NF_OUTLET[2] * math.sin(a))
                          for a in np.linspace(0, 2 * math.pi, 17)[:-1]], -9.0, -7.50, "y", NT0))
    body = boolean(body, cutters)
    body = planar_dissolve(body, keep=(NP,))
    log("nightfall half body", len(body.tv))
    surf = bvh(body)
    blade, head, sill, tail = nf_strip_paths(curves(NF_TABLE))
    strips = [
        surface_strip(surf, blade, 0.085, NA, proud=0.04, n=30, up_hint=(0, 1, 0)),  # its fangs cross a twist
        surface_strip(surf, head, lambda t: 0.07 + 0.06 * t, NH, n=12, taper=0.3, up_hint=(0, 1, 0)),
        surface_strip(surf, sill, 0.075, NA, n=40, up_hint=(1, 0, 0)),
        surface_strip(surf, tail, 0.15, NTL, n=18, up_hint=(0, -1, 0)),
    ]
    # diffuser fins: their lower edge follows the floor rising toward the tail
    fins = [prism([(-7.12, 1.12), (-8.05, 1.36), (-8.05, 1.62), (-7.12, 1.62)], x - 0.035, x + 0.035, "x", NT1)
            for x in (0.55, 1.40)]
    # a raised bezel round each BOOST outlet: a short tube inside the hole, a lip facing back, a skirt into the body
    ox, oz, orad = NF_OUTLET
    rings = [bezel(surf, ox, oz, orad - 0.04, orad + 0.06, NT2)]
    EXITS["Nightfall"] = rings[0].lip_y
    wing = airfoil_wing(0.0, 3.0, -6.75, 1.05, 3.92, 0.20, NT0, sweep=0.05, droop=0.05)
    # end plates: thin raked fins just covering the wing's tips
    plate = prism([(-6.85, 3.78), (-7.92, 3.73), (-8.00, 4.04), (-7.25, 4.20)], 3.00, 3.045, "x", NT0)
    struts = [prism([(-6.90, 2.85), (-7.50, 2.85), (-7.44, 4.02), (-7.06, 4.02)], 1.22, 1.35, "x", NT0)]
    blade_bar = sym_box(1.40, 7.30, 7.62, 1.37, 1.43, NT1)
    pods = [nf_pod(cx, cy) for cx, cy in NF_PODS]
    half = close_half(body)
    rest = mirror_whole(join_parts(pods + [glass] + strips + fins + struts + [plate] + rings))
    car = weld(join_parts([half, rest, close_half(wing), nf_interior(), blade_bar]), 1e-6)
    return car, NF_MATS, {}, half


# The canopy: plan-view half-width of the glass's base and the roof's centre line (Blender y).
NF_CANOPY = {  # a tall dark canopy: a steep screen from the cowl, a domed roof and a fastback onto the rear deck
    "y":  [-6.30, -6.00, -5.40, -4.50, -3.40, -2.30, -1.20, -0.10, 1.00, 1.90, 2.55, 2.95, 3.15],
    "wb": [0.00, 0.95, 1.75, 2.30, 2.62, 2.78, 2.84, 2.84, 2.80, 2.66, 2.40, 1.90, 0.00],
    "zr": [3.30, 3.42, 3.62, 3.92, 4.10, 4.22, 4.30, 4.30, 4.22, 3.95, 3.55, 3.30, 3.15],
    "lean": [0.20, 0.30, 0.40, 0.45, 0.48, 0.50, 0.50, 0.50, 0.48, 0.42, 0.30, 0.15, 0.05],
}
NF_CABIN_FLOOR = 1.30
NF_CABIN_Y = (-2.90, 2.30)  # the cabin cut spans the seats and the dash; the glass runs on over the decks


def glass_canopy(surf, table, n_round=9, tuck=0.04, mi=NG, k=(0.58, 0.72), n_st=28):
    """The canopy glass (right half): stations along y; each section a curve from the base on the body (tucked
    `tuck` under its surface) leaning in by `lean`, over to the roof's centre line. The ends close to a point."""
    C = curves(table)
    y0, y1 = table["y"][0], table["y"][-1]
    t = np.linspace(0, 1, n_st)
    ys = y0 + (y1 - y0) * (0.5 - 0.5 * np.cos(np.pi * t))  # denser toward both ends
    secs = []
    for y in ys:
        wb = max(float(C["wb"](y)), 0.0)
        hit = surf.ray_cast(Vector((wb, y, 10.0)), Vector((0, 0, -1)))
        zb = (hit[0].z if hit[0] else 2.8) - tuck
        zr = max(float(C["zr"](y)), zb)
        lean = float(C["lean"](y))
        B, A = np.array((wb, zb)), np.array((0.0, zr))
        sec = np.vstack([[B], hseg(B, unit(-lean, 1), A, (-1, 0), n_round, k[0], k[1])])
        secs.append(np.c_[sec[:, 0], np.full(len(sec), y), sec[:, 1]])
    co = np.array(secs).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(len(ys), n_round + 1)
    tv, src = tri_split(co, quads_to_tris(grid))
    p = Part(co, tv, mi)
    return orient_by(p, lambda c: np.array((0.0, c[1], 1.6)))


def cabin_cutter(table, inset=0.08, floor=NF_CABIN_FLOOR, mi=NI0, span=None):
    """A prism standing on the cabin floor, its plan view the glass's base outline moved `inset` inside (only over
    `span` (y0, y1) when given: flat end walls there): cut from the body it opens the cabin under the glass; its
    walls and floor are the cabin's."""
    C = curves(table)
    y0, y1 = table["y"][0] + inset, table["y"][-1] - inset
    if span:
        y0, y1 = max(y0, span[0]), min(y1, span[1])
    ys = np.linspace(y0, y1, 24)
    secs = []
    for y in ys:
        w = max(float(C["wb"](y)) - inset, 0.0)
        secs.append([(-0.5, y, floor), (w, y, floor), (w, y, 6.0), (-0.5, y, 6.0)])
    co = np.array(secs).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(len(ys), 4)
    q = list(quads_to_tris(grid, wrap_j=True))
    q += [tuple(grid[0][::-1]), tuple(grid[-1])]
    tv, src = tri_split(co, np.array(q))
    return outward(weld(Part(co, tv, mi)))


# ---------------------------------------------------------------- SOLARA

SO_MATS = [("Paint", None), ("Trim", (24, 24, 27)), ("Trim", (42, 43, 48)), ("Trim", (74, 76, 82)),
           ("Accent", None), ("HeadLamp", None), ("TailLamp", None), ("Glass", None),
           ("Interior", (86, 60, 42)), ("Interior", (214, 204, 190)), ("Interior", (150, 118, 92)),
           ("Tyre", (26, 26, 28)), ("Rim", (198, 200, 205)), ("Rim", (236, 104, 28)), ("Rim", (120, 123, 130))]
SP, ST0, ST1, ST2, SA, SH, STL, SG, SI0, SI1, SI2, SY, SR0, SR1, SR2 = range(15)

SO_R, SO_W = 1.35, 1.02          # wheel radius and width
SO_AXLES = (4.90, -5.10)         # Blender y of the front and rear axles
SO_TRACK = 2.83                  # wheel centre |x|
SO_CLEAR = 0.135                 # the wheel wells' clearance round the wheel (0.12 asked)
SO_STEER = 17.0                  # degrees the front wheels steer

SO_TABLE = {
    "y":  [-8.00, -7.60, -7.00, -6.20, -5.10, -4.00, -3.00, -2.00, -1.00, 0.00, 1.00, 2.00, 3.00, 3.90, 4.90, 5.90,
           6.70, 7.30, 7.70, 7.95],
    "zf": [0.95, 0.78, 0.62, 0.50, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45, 0.45,
           0.47, 0.51, 0.58, 0.68],
    "wf": [1.45, 2.05, 2.45, 2.72, 2.82, 2.74, 2.66, 2.62, 2.60, 2.60, 2.60, 2.62, 2.68, 2.78, 2.84, 2.80,
           2.62, 2.30, 1.85, 1.35],
    "wm": [1.80, 2.48, 3.06, 3.38, 3.50, 3.40, 3.22, 3.14, 3.12, 3.12, 3.13, 3.18, 3.30, 3.42, 3.48, 3.44,
           3.28, 3.02, 2.62, 2.10],
    "zm": [1.42, 1.40, 1.38, 1.37, 1.36, 1.32, 1.24, 1.20, 1.18, 1.18, 1.18, 1.20, 1.25, 1.32, 1.36, 1.34,
           1.28, 1.20, 1.10, 1.00],
    "ws": [1.40, 2.00, 2.48, 2.70, 2.72, 2.70, 2.64, 2.60, 2.58, 2.58, 2.60, 2.62, 2.66, 2.70, 2.72, 2.70,
           2.60, 2.42, 2.14, 1.78],
    "zs": [2.02, 2.30, 2.64, 2.95, 3.08, 2.95, 2.72, 2.56, 2.50, 2.50, 2.52, 2.58, 2.76, 2.96, 3.07, 2.95,
           2.68, 2.34, 2.00, 1.66],
    "xr": [0.70, 0.95, 1.10, 1.20, 1.25, 1.30, 1.40, 1.50, 1.50, 1.50, 1.50, 1.45, 1.40, 1.30, 1.20, 1.05,
           0.88, 0.70, 0.52, 0.38],
    "zr": [1.96, 2.16, 2.36, 2.52, 2.60, 2.62, 2.58, 2.52, 2.50, 2.50, 2.50, 2.45, 2.35, 2.25, 2.12, 1.95,
           1.76, 1.56, 1.40, 1.24],
    "zc": [2.03, 2.24, 2.44, 2.60, 2.68, 2.70, 2.66, 2.60, 2.58, 2.58, 2.58, 2.54, 2.45, 2.36, 2.24, 2.08,
           1.90, 1.72, 1.55, 1.36],
}
SO_N = dict(floor=8, corner=3, side=7, top=6, bulge=2)  # top: the pods' inner flanks are an S-curve; 4 left creases

SO_CANOPY = {
    "y":  [-3.75, -3.45, -2.85, -2.00, -1.00, 0.00, 1.00, 2.00, 2.90, 3.60, 4.10, 4.45, 4.62],
    "wb": [0.00, 0.85, 1.55, 1.95, 2.18, 2.26, 2.26, 2.18, 1.98, 1.65, 1.15, 0.55, 0.00],
    "zr": [2.78, 2.92, 3.18, 3.45, 3.64, 3.74, 3.72, 3.58, 3.32, 3.00, 2.64, 2.40, 2.32],
    "lean": [0.45, 0.55, 0.65, 0.72, 0.78, 0.80, 0.80, 0.78, 0.72, 0.62, 0.50, 0.40, 0.30],
}
SO_CABIN_FLOOR = 0.80


def so_anchor(name):
    n = SO_N
    acc = {"B": 0}
    acc["F"] = n["floor"]; acc["W"] = acc["F"] + n["corner"]; acc["S"] = acc["W"] + n["side"]
    acc["R"] = acc["S"] + n["top"]; acc["T"] = acc["R"] + n["bulge"]
    return acc[name]


def so_section(y, C):
    v = {k: float(f(y)) for k, f in C.items()}
    B, F = (0.0, v["zf"]), (v["wf"], v["zf"])
    W, S = (v["wm"], v["zm"]), (v["ws"], v["zs"])
    R, T = (v["xr"], v["zr"]), (0.0, v["zc"])
    return np.vstack([[B], lin(B, F, SO_N["floor"]),
                      hseg(F, (1, 0), W, (0, 1), SO_N["corner"], 0.55, 0.55),
                      hseg(W, (0, 1), S, unit(-1, 0.06), SO_N["side"], 0.52, 0.55),
                      hseg(S, unit(-1, -0.06), R, unit(-1, 0.10), SO_N["top"], 0.62, 0.30),
                      hseg(R, unit(-1, 0.10), T, (-1, 0), SO_N["bulge"], 0.45, 0.45)])


def so_stations():
    a = [-7.90, -7.74, -7.54, -7.30, -7.02, -6.70, -6.36]
    b = list(np.round(np.arange(-6.00, 6.05, 0.45), 3))  # the long middle changes slowly along y
    c = [6.30, 6.62, 6.92, 7.18, 7.40, 7.58, 7.73, 7.85]
    return np.array(a + b + c)


def so_body():
    C = curves(SO_TABLE)
    ys = np.r_[-8.0, so_stations(), 7.95]
    secs = np.array([so_section(np.clip(y, -8.0, 7.95), C) for y in ys])
    for k, y in enumerate(ys):  # the nose and tail round off in plan view
        for y0, y1, shrink in ((7.30, 7.95, 0.10), (-7.20, -8.00, 0.12)):
            t = (y - y0) / (y1 - y0)
            if 0 < t <= 1:
                secs[k][:, 0] *= 1 - shrink * t ** 2
    part, grid = half_body(secs, ys, SO_N["floor"], SO_N["corner"] + SO_N["side"], cap_bulge=(0.30, 0.42))
    part.mi[(part.col >= 0) & (part.col < so_anchor("F"))] = ST0   # the flat floor is dark
    part.mi[part.col == -1] = ST0
    co = part.co
    w = smooth01((co[:, 1] - 5.8) / 2.15)     # the nose: the pods' fronts swept back, the beak ahead of them
    co[:, 1] -= 0.065 * w * co[:, 0] ** 2
    return outward(weld(part))


SO_CAVE = dict(centre=(1.42, 7.80, 1.20), radii=(0.86, 1.10, 0.31), tilt=10.0)  # tilt: outer end raised, degrees


def so_cave():
    c, (a, b, cz), tilt = np.array(SO_CAVE["centre"]), SO_CAVE["radii"], math.radians(SO_CAVE["tilt"])
    e = ellipsoid((0, 0, 0), (a, b, cz), SA, 24, 10)
    rot = np.array(Matrix.Rotation(-tilt, 3, "Y"))  # about y: +x end goes up
    e.co = e.co @ rot.T + c
    return e


def so_cave_lip():
    """The headlamp line: just above the cave's upper outline (front view), following its tilt."""
    c, (a, b, cz), tilt = np.array(SO_CAVE["centre"]), SO_CAVE["radii"], math.radians(SO_CAVE["tilt"])
    pts = []
    for t in np.linspace(math.radians(22), math.radians(165), 14):
        u, v = (a + 0.03) * math.cos(t), (cz + 0.10) * math.sin(t)
        x = c[0] + u * math.cos(tilt) - v * math.sin(tilt)
        z = c[2] + u * math.sin(tilt) + v * math.cos(tilt)
        pts.append((x, 9.5, z))
    return pts[::-1]


def hull2d(p):
    """Convex hull of 2D points (monotone chain), counter-clockwise."""
    p = sorted(set(map(tuple, np.round(p, 9))))
    if len(p) < 3:
        return np.array(p)

    def half(pts):
        h = []
        for q in pts:
            while len(h) >= 2 and ((h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0])) <= 0:
                h.pop()
            h.append(q)
        return h
    lo, hi = half(p), half(p[::-1])
    return np.array(lo[:-1] + hi[:-1])


def swept_wheel(centre, r, x_in, x_w, x_out, angles, mi, n_z=18, n_ring=40):
    """A closed solid: a wheel cylinder (axle along x, radius r, from x_in to x_w about its centre) swept through
    the steering angles about the vertical axis, plus a straight exit out to x_out. Each horizontal slice is the
    convex hull of the slice's rectangles at every angle, taken as the polygon of its support lines in n_ring
    directions (a multiple of 4, so the square sides are among them): that polygon contains the hull, where points
    sampled on the hull along rays cut its corners off and left body inside the clearance. The slices are lofted
    and capped (corners shared by several directions weld into one). One clean manifold cutter (overlapping
    cylinders would share lines exactly, which the exact boolean cannot take)."""
    cx, cy, cz = centre
    zs = cz + r * -np.cos(np.linspace(0.02, math.pi - 0.02, n_z))
    phis = np.linspace(0, 2 * math.pi, n_ring, endpoint=False)
    U = np.c_[np.cos(phis), np.sin(phis)]
    rings = []
    for z in zs:
        h = math.sqrt(max(r * r - (z - cz) ** 2, 0.0004))
        pts = [(x_out, -h), (x_out, h)]
        for a in angles:
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            for u, v in ((x_in, -h), (x_w, -h), (x_w, h), (x_in, h)):
                pts.append((u * ca - v * sa, u * sa + v * ca))
        hull = hull2d(np.array(pts))
        s = (hull @ U.T).max(0)  # the support line's offset in each direction
        ring = []
        for k in range(n_ring):  # the corner between the support lines k and k + 1
            k1 = (k + 1) % n_ring
            p = np.linalg.solve(np.array([U[k], U[k1]]), np.array([s[k], s[k1]]))
            ring.append((cx + p[0], cy + p[1], z))
        rings.append(ring)
    co = np.array(rings).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(n_z, n_ring)
    tv, _ = tri_split(co, quads_to_tris(grid, wrap_j=True))
    cen = np.array([co[grid[0]].mean(0), co[grid[-1]].mean(0)])
    caps = [(grid[0][(j + 1) % n_ring], grid[0][j], len(co)) for j in range(n_ring)] + \
           [(grid[-1][j], grid[-1][(j + 1) % n_ring], len(co) + 1) for j in range(n_ring)]
    p = Part(np.vstack([co, cen]), np.vstack([tv, caps]), mi)
    return outward(weld(p))


def so_wheel_cutters():
    """The wheel wells: the wheel (grown by SO_CLEAR) swept through the steering range at the front, plain at the
    back; outer end well outside the body. Their walls are the dark arch liners."""
    r = SO_R + SO_CLEAR
    x_in, x_w = -SO_W / 2 - SO_CLEAR, SO_W / 2 + SO_CLEAR
    return [swept_wheel((SO_TRACK, SO_AXLES[0], SO_R), r, x_in, x_w, 1.6, np.linspace(-SO_STEER, SO_STEER, 9), ST0),
            swept_wheel((SO_TRACK, SO_AXLES[1], SO_R), r, x_in, x_w, 1.6, (0.0,), ST0)]


def so_channel_cutter():
    """The flank channel: a slot along the lower flank between the wheels, deepest in the middle, pointed at both
    ends in side view; its floor (the face toward the car) glows, its upper and lower walls are body colour."""
    ys = np.linspace(3.30, -3.50, 26)
    secs = []
    for y in ys:
        t = (y - ys[0]) / (ys[-1] - ys[0])
        s = math.sin(math.pi * t) ** 0.45            # 0 at both ends, 1 in the middle
        zc = 1.30 + 0.05 * math.sin(math.pi * t)
        h = 0.05 + 0.36 * s                          # half height of the opening in the flank
        hf = 0.04 + 0.21 * s                         # half height of the glowing floor: the walls flare outward
        depth = 0.08 + 0.42 * s
        xo = 3.25 - 0.03 * math.cos(2 * math.pi * t)  # about the flank's surface there
        xi = xo - depth - 0.10
        # the walls run from the floor out to well past the flank, opening as they go (a trapezoid slot)
        k = (4.2 - xi) / max(xo - xi, 0.05)
        secs.append([(xi, y, zc - hf), (4.2, y, zc - hf - (h - hf) * k * 0.8), (4.2, y, zc + hf + (h - hf) * k),
                     (xi, y, zc + hf)])
    co = np.array(secs).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(len(ys), 4)
    q = quads_to_tris(grid, wrap_j=True)
    tv, src = tri_split(co, q)
    side = src % 4  # 0 = bottom wall, 1 = outer (outside the body), 2 = top wall, 3 = the floor of the slot
    mi = np.where(side == 3, SA, SP)
    g0, g1 = grid[0], grid[-1]
    caps = [(g0[0], g0[1], g0[2]), (g0[0], g0[2], g0[3]), (g1[0], g1[1], g1[2]), (g1[0], g1[2], g1[3])]
    p = Part(co, np.vstack([tv, caps]), np.r_[mi, [SP] * 4])
    return outward(weld(p))


def so_glass(surf):
    return glass_canopy(surf, SO_CANOPY, n_round=9, tuck=0.04, mi=SG, k=(0.55, 0.70), n_st=28)


def so_interior():
    f = SO_CABIN_FLOOR
    seats = mirror_whole(seat(0.38, 1.58, 0.05, -1.20, f, 22, SI1, SI2, back_h=1.55))
    spine = sym_box(0.26, -1.5, 1.6, f, f + 0.50, SI2)
    dash = sym_box(1.80, 1.55, 2.35, f + 0.95, f + 1.30, SI2)
    pod = sym_box(0.50, 1.45, 1.75, f + 1.30, f + 1.55, SI1)
    return join_parts([seats, spine, dash, pod])


SO_STEPS = (24, 12)  # steps round the wheel: tyre, lip and barrel / hub


def on_ring(c, x, rad):
    """The point at axial position x and radius rad in the direction of point c (axle along X)."""
    rho = max(math.hypot(c[1], c[2]), 1e-9)
    return np.array((x, rad * c[1] / rho, rad * c[2] / rho))


def so_tyre():
    """The tyre at the origin, axle along X, outer face +X: a low band, a chamfered inner side, a rounded outer
    shoulder and a crisp outer sidewall meeting the rim's lip."""
    r, w = SO_R, SO_W / 2
    prof = [(1.08, -w + 0.05), (r, -w + 0.15), (r, w - 0.15), (1.28, w - 0.01), (1.09, w - 0.05)]
    p = lathe(prof, SO_STEPS[0], [SY] * 4, axis="x", sharp_rows=())
    return orient_by(p, lambda c: on_ring(c, 0.0, 1.20))  # away from the middle of the tyre's section


def so_rim():
    """The turbine rim at the origin, axle along X, outer face +X: a silver lip, a barrel and back plate in the
    glow's orange, fourteen thin curved silver blades sweeping from the hub to the barrel, set back inside the lip,
    and a domed hub."""
    w = SO_W / 2
    parts = []
    # lip and barrel: the lip's chamfer toward +x, then down into the barrel (seen from outside: its inner surface)
    # and the back plate facing out; all seen from the open side of the wheel
    lip = lathe([(1.10, w - 0.06), (1.03, w - 0.12), (1.00, -w + 0.12), (0.30, -w + 0.12)], SO_STEPS[0],
                [SR0, SR1, SR1], axis="x", sharp_rows=(1, 2))
    parts.append(orient_by(lip, lambda c: on_ring(c, -1.0, 1.6)))  # toward the open side and the axle
    hub = lathe([(0.30, -w + 0.12), (0.30, 0.08), (0.20, 0.30), (0.0, 0.38)], SO_STEPS[1], [SR2, SR0, SR0],
                axis="x", sharp_rows=(1,))
    parts.append(orient_by(hub, lambda c: np.array((c[0] - 0.15, 0.0, 0.0))))
    # blades
    nb, segs = 14, 3
    for b in range(nb):
        a0 = 2 * math.pi * b / nb
        pts = []
        for k in range(segs + 1):
            t = k / segs
            rr = 0.30 + (0.99 - 0.30) * t
            a = a0 + 0.75 * t ** 1.2              # the sweep: blades curve as they run out
            pitch = 0.11                          # half chord, as an angle about the axle
            for side, dx in ((-1, -0.10), (1, 0.22)):   # trailing edge deep, leading edge near the lip
                aa = a + side * pitch * (1 - 0.35 * t)
                pts.append((dx - 0.02 * t, rr * math.cos(aa), rr * math.sin(aa)))
        co = np.array(pts)
        grid = np.arange(len(co)).reshape(segs + 1, 2)
        tv, _ = tri_split(co, quads_to_tris(grid))
        blade = Part(co, tv, SR0)
        parts.append(orient_by(blade, lambda c: c - np.array((1.0, 0, 0))))
    return join_parts(parts)


def build_solara():
    body = so_body()
    surf = bvh(body)
    glass = so_glass(surf)
    cutters = [cabin_cutter(SO_CANOPY, inset=0.08, floor=SO_CABIN_FLOOR, mi=SI0)]
    cutters += so_wheel_cutters()
    cutters.append(so_channel_cutter())
    # the nose caves: two deep ovals either side of the beak, slanting up toward the fenders, glowing inside
    cutters.append(so_cave())
    # the tail: a dark diffuser channel and two round BOOST outlets
    cutters.append(prism([(-0.6, 0.3), (1.9, 0.3), (1.9, 0.78), (-0.6, 0.88)], -9.0, -7.05, "y", ST0))
    cutters.append(prism([(0.85 + 0.26 * math.cos(a), 1.12 + 0.26 * math.sin(a))
                          for a in np.linspace(0, 2 * math.pi, 17)[:-1]], -9.0, -7.40, "y", ST0))
    body = boolean(body, cutters)
    body = planar_dissolve(body, keep=(SP,))
    log("solara half body", len(body.tv))
    surf = bvh(body)
    gsurf = bvh(join_parts([body, glass]))
    spine = close_half(surface_strip(gsurf, [(0.0, y, 5.0) for y in np.linspace(4.95, -4.05, 40)], 0.40, SP,
                                     proud=0.05, sink=0.06, n=44, up_hint=(0, 0, 1), centre=True))
    head = surface_strip(surf, so_cave_lip(), 0.095, SH, proud=0.035, n=20, taper=0.12, up_hint=(0, 1, 0))
    tail = surface_strip(surf, [(x, -9.5, 1.62 + 0.10 * (1 - (x / 1.6) ** 2)) for x in np.linspace(0.0, 1.60, 14)],
                         0.09, STL, n=16, up_hint=(0, -1, 0))
    rings = [bezel(surf, 0.85, 1.12, 0.23, 0.31, ST2)]
    EXITS["Solara"] = rings[0].lip_y
    half = close_half(body)
    rest = mirror_whole(join_parts([glass, head, tail] + rings))
    car = weld(join_parts([half, rest, spine, so_interior()]), 1e-6)
    wheels = {"Tyre": so_tyre(), "Rim": so_rim()}
    return car, SO_MATS, wheels, half


# ---------------------------------------------------------------- roles, normals

def split_roles(car, mats):
    """{role: (Part, tones)}: one mesh per role; toned roles keep a tone per face."""
    out = {}
    for role in ROLES:
        ids = [k for k, (r, _) in enumerate(mats) if r == role]
        sel = np.isin(car.mi, ids)
        if not sel.any():
            continue
        tv = car.tv[sel]
        used = np.unique(tv)
        remap = np.full(len(car.co), -1); remap[used] = np.arange(len(used))
        sharp = car.sharp[(remap[car.sharp] >= 0).all(1)] if len(car.sharp) else car.sharp
        out[role] = Part(car.co[used], remap[tv], car.mi[sel], remap[sharp] if len(sharp) else ())
    return out


def finish(part, name, mats, role):
    """A finished mesh object: smooth by angle, designed creases kept hard, face-area weighted normals; tones as
    sRGB vertex colours (one colour on all three corners of a face)."""
    ob = to_object(part, name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE), keep_sharp_edges=True)
    ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = name
    me.materials.clear()
    tones = []
    if role in TONED:
        rgb = np.array([mats[i][1] for i in part.mi], "f4") / 255.0
        a = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        a.data.foreach_set("color_srgb", np.repeat(np.hstack([rgb, np.ones((len(rgb), 1), "f4")]), 3, 0).ravel())
        tones = sorted({tuple(mats[i][1]) for i in np.unique(part.mi)})
    return ob, tones


# ---------------------------------------------------------------- export (from tools\reduce_cars.py)

def to_roblox(p):
    """Blender working frame (x, y = nose, z = up) -> Roblox car frame (x, y up, z back)."""
    return [round(float(p[0]), 4), round(float(p[2]), 4), round(float(-p[1]), 4)]


def arrays(me):
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    tv = np.empty(len(me.polygons) * 3, "i4"); me.polygons.foreach_get("vertices", tv)
    return co.reshape(-1, 3), tv.reshape(-1, 3)


def bounds(co):
    """Box centre and size in the Roblox car frame (Roblox places an imported MeshPart by its box centre)."""
    lo, hi = co.min(0), co.max(0)
    return {"centre": to_roblox((lo + hi) / 2), "size": [round(float(v), 4) for v in (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1])]}


def fbx_array(data, name, kind):
    pos = data.find(name.encode()) + len(name)
    assert data[pos:pos + 1] == kind.encode(), name
    n, enc, size = struct.unpack_from("<III", data, pos + 1)
    raw = data[pos + 13:pos + 13 + size]
    return np.frombuffer(zlib.decompress(raw) if enc else raw, "<f8" if kind == "d" else "<i4")


def fbx_check(path):
    """Read back the binary FBX: axis / unit settings, the mesh object's own transform (the last occurrence: the
    first ones are the property templates), its vertex bounds, triangle count and colours."""
    with open(path, "rb") as f:
        data = f.read()
    out = {}
    for key in ("UpAxis", "UpAxisSign", "FrontAxis", "FrontAxisSign", "CoordAxis", "CoordAxisSign", "UnitScaleFactor",
                "Lcl Translation", "Lcl Rotation", "Lcl Scaling"):
        tag = b"S" + struct.pack("<I", len(key)) + key.encode()
        idx = data.rfind(tag)
        assert idx > 0, key
        if data[idx - len(tag):idx] == tag:
            idx -= len(tag)
        pos = idx + len(tag)
        for _ in range(3):
            assert data[pos:pos + 1] == b"S", key
            pos += 5 + struct.unpack_from("<I", data, pos + 1)[0]
        vals = []
        while data[pos:pos + 1] in (b"I", b"D"):
            vals.append(round(struct.unpack_from("<i" if data[pos:pos + 1] == b"I" else "<d", data, pos + 1)[0], 6))
            pos += 5 if data[pos:pos + 1] == b"I" else 9
        out[key] = vals[0] if len(vals) == 1 else vals
    v = fbx_array(data, "Vertices", "d").reshape(-1, 3)
    out["vertices_min"], out["vertices_max"] = v.min(0).round(4).tolist(), v.max(0).round(4).tolist()
    idx = fbx_array(data, "PolygonVertexIndex", "i")
    ends = np.flatnonzero(idx < 0)
    out["triangles"] = len(ends)
    out["all_triangles"] = bool((np.diff(np.concatenate([[-1], ends])) == 3).all())
    if b"LayerElementColor" in data:
        c = fbx_array(data, "Colors", "d").reshape(-1, 4)
        out["vertex_colours_srgb"] = np.unique(np.rint(c[:, :3] * 255).astype(int), axis=0).tolist()
    out["has_normals"] = b"LayerElementNormal" in data
    return out


def export(ob, path):
    """FBX in studs, Y up, nose -Z, identity transform; read back and checked."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True, apply_scale_options="FBX_SCALE_UNITS", path_mode="STRIP",
                             bake_anim=False, colors_type="SRGB")
    r = fbx_check(path)
    co = arrays(ob.data)[0]
    b = bounds(co)
    lo = np.array(b["centre"]) - np.array(b["size"]) / 2
    assert (r["UpAxis"], r["UpAxisSign"], r["FrontAxis"], r["FrontAxisSign"], r["CoordAxis"], r["CoordAxisSign"]) == \
        (1, 1, 2, 1, 0, 1), r
    assert r["UnitScaleFactor"] == 100 and r["Lcl Translation"] == [0, 0, 0] and r["Lcl Rotation"] == [0, 0, 0] \
        and r["Lcl Scaling"] == [1, 1, 1], r
    assert np.abs(np.array(r["vertices_min"]) - lo).max() < 2e-3, (r["vertices_min"], lo)
    assert r["triangles"] == len(ob.data.polygons) and r["all_triangles"], r
    # every vertex and every triangle read back against the mesh as exported (Roblox frame, studs)
    with open(path, "rb") as f:
        data = f.read()
    fv = fbx_array(data, "Vertices", "d").reshape(-1, 3)
    fi = fbx_array(data, "PolygonVertexIndex", "i")
    fi = np.where(fi < 0, -fi - 1, fi).reshape(-1, 3)
    mco, mtv = arrays(ob.data)
    mv = np.c_[mco[:, 0], mco[:, 2], -mco[:, 1]]
    same_n = len(fv) == len(mv)
    diff = float(np.abs(fv - mv).max()) if same_n else 9e9
    tris_equal = bool(same_n and len(fi) == len(mtv) and (fi == mtv).all())
    r["readback"] = {"vertices": int(len(fv)), "max_vertex_diff": round(diff, 7), "triangles_equal": tris_equal}
    assert diff < 1e-4 and tris_equal, (path, r["readback"])
    return r


# ---------------------------------------------------------------- measurements

def surface_points(co, tv, step):
    """Points about `step` apart over every triangle."""
    a, b, c = co[tv[:, 0]], co[tv[:, 1]], co[tv[:, 2]]
    k = np.ceil(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1)) / step).astype(int)
    out = []
    for n in np.unique(np.maximum(k, 1)):
        m = np.maximum(k, 1) == n
        i, j = (g.ravel() for g in np.meshgrid(np.arange(n + 1), np.arange(n + 1)))
        u, v = (i[i + j <= n] / n)[None, :, None], (j[i + j <= n] / n)[None, :, None]
        out.append((a[m][:, None] * (1 - u - v) + b[m][:, None] * u + c[m][:, None] * v).reshape(-1, 3))
    return np.vstack(out)


def face_normals(co, tv):
    n = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-15)[:, None]


def islands_of(tv):
    """Connected-component label per face (faces sharing a vertex)."""
    parent = np.arange(tv.max() + 1)

    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for a, b, c in tv:
        for x, y in ((a, b), (b, c)):
            rx, ry = root(x), root(y)
            if rx != ry:
                parent[rx] = ry
    return np.array([root(a) for a in tv[:, 0]])


def quality(part, mirror=True):
    """Mesh checks: triangles only (by construction), degenerate and doubled faces, unused vertices, islands, closed
    islands whose signed volume is negative (faces turned inward), exact left-right symmetry (body meshes)."""
    co, tv = part.co, part.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keys = {tuple(sorted(t)) for t in tv.tolist()}
    used = np.zeros(len(co), bool); used[tv.ravel()] = True
    lab = islands_of(tv)
    closed, inward, open_ = 0, 0, 0
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1)
    ek = e[:, 0] * (len(co) + 1) + e[:, 1]
    _, inv, cnt = np.unique(ek, return_inverse=True, return_counts=True)
    face_open = np.zeros(len(tv), bool)
    np.logical_or.at(face_open, np.tile(np.arange(len(tv)), 3), cnt[inv] != 2)
    for L in np.unique(lab):
        f = lab == L
        if face_open[f].any():
            open_ += 1
            continue
        closed += 1
        t = tv[f]
        vol = np.einsum("ij,ij->i", co[t[:, 0]], np.cross(co[t[:, 1]], co[t[:, 2]])).sum() / 6
        inward += vol < 0
    base = {"tris": int(len(tv)), "degenerate": int((area < 1e-9).sum()), "doubled": int(len(tv) - len(keys)),
            "unused_vertices": int((~used).sum()), "islands_closed": int(closed), "islands_open": int(open_),
            "closed_islands_turned_inward": int(inward)}
    if not mirror:
        return dict(base, mirror="n/a: one wheel, cloned and turned for the left side")
    # symmetry: every vertex has a mirror image, every face a mirrored face
    from mathutils.kdtree import KDTree
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    mis = max(kd.find((-p[0], p[1], p[2]))[2] for p in co)
    cen = co[tv].mean(1)
    kc = KDTree(len(cen))
    for i, p in enumerate(cen):
        kc.insert(p, i)
    kc.balance()
    face_mis = sum(kc.find((-p[0], p[1], p[2]))[2] > 1e-5 for p in cen)
    return dict(base, mirror_vertex_max_miss=round(float(mis), 7), faces_without_mirror=int(face_mis))


def tree(parts):
    p = join_parts(parts)
    return BVHTree.FromPolygons(p.co.tolist(), p.tv.tolist()), p


def separation(roles, lit=("Accent", "HeadLamp", "TailLamp"), under=("Paint", "Trim")):
    """For every light face: from its centre back along its own normal, the distance to the Paint / Trim surface
    under it, counted where that surface lies nearly parallel (within 25 degrees: where a z-fight could happen).
    Also how many light faces have such a surface closer than 0.02."""
    t, _ = tree([roles[r] for r in under if r in roles])
    out = {}
    for r in lit:
        if r not in roles:
            continue
        p = roles[r]
        n = face_normals(p.co, p.tv)
        c = p.co[p.tv].mean(1)
        seps, at = [], []
        for ci, ni in zip(c, n):
            h = t.ray_cast(Vector(ci + ni * 1e-4), Vector(-ni), 0.5)
            if h[0] is not None and abs(Vector(ni).dot(h[1])) > math.cos(math.radians(25)):
                seps.append(h[3]); at.append(ci)
        seps = np.array(seps)
        out[r] = {"faces": int(len(p.tv)), "faces_over_a_parallel_surface": int(len(seps)),
                  "min_separation": round(float(seps.min()), 4) if len(seps) else None,
                  "under_0.02": int((seps < 0.02).sum()) if len(seps) else 0,
                  "under_0.02_at": [to_roblox(at[i]) for i in np.flatnonzero(seps < 0.02)[:6]] if len(seps) else []}
    return out


def coplanar(roles, gap=0.01, cos_par=math.cos(math.radians(10))):
    """Overlapping, nearly coplanar faces between roles (z-fighting): faces whose centre lies within `gap` of
    another role's surface whose normal there is within 10 degrees of parallel. Counted per role pair."""
    out = {}
    names = list(roles)
    trees = {r: tree([roles[r]])[0] for r in names}
    for a in names:
        p = roles[a]
        c = p.co[p.tv].mean(1)
        n = face_normals(p.co, p.tv)
        for b in names:
            if b == a:
                continue
            at = []
            for ci, ni in zip(c, n):
                h = trees[b].find_nearest(Vector(ci), gap)
                if h[0] is None or abs(Vector(ni).dot(h[1])) <= cos_par:
                    continue
                v = h[0] - Vector(ci)
                # over the other face (the offset is along the normal), not beside it in the same plane
                if h[3] < 1e-6 or abs(v.normalized().dot(Vector(ni))) > 0.9:
                    at.append(to_roblox(ci))
            if at:
                out["%s/%s" % (a, b)] = {"faces": len(at), "at": at[:6]}
    return out


def daylight(roles, opaque_extra, shell_part):
    """Rays straight across and straight up through the car that meet nothing opaque, 0.1 studs apart (as in
    tools\\reduce_cars.py). Across: at every y, every height inside the body shell's own cross-section at exactly
    that y, from its lowest point up to its waistline. The shell is the closed lofted body after its cuts (no pods,
    wing, struts, lamps or glass); its section is read by vertical rays every 0.1 across the width: at each x the
    first surface from below and the next one above it. The waistline is the highest of those tops, held under the
    glass there. Up: every point of the body's footprint (glass does not count).
    band_*: the first rule, which took each y's heights from every Paint / Trim vertex within 0.1 of it, so it also
    tested heights between a deck and its wing and past the end of a tapering nose or tail; kept to show that every
    ray it alone counts lies outside the shell's section at that y (band_through_outside_section)."""
    opaque = [p for r, p in roles.items() if r not in ("Glass",)] + list(opaque_extra)
    side, _ = tree(opaque + [roles["Glass"]])
    up, _ = tree(opaque)
    shell = bvh(shell_part)
    body = join_parts([roles[r] for r in ("Paint", "Trim") if r in roles])
    paint, glass = body.co, roles["Glass"].co
    lo, hi = paint.min(0), paint.max(0)
    ups = Vector((0, 0, 1))
    across, band, section = [], [], {}
    for y in np.arange(lo[1] + 0.05, hi[1], 0.1):
        gmin = glass[np.abs(glass[:, 1] - y) < 0.1, 2].min(initial=9e9)
        bots, tops = [], []
        for x in np.arange(lo[0] + 0.05, hi[0], 0.1):
            h1 = shell.ray_cast(Vector((x, y, lo[2] - 1.0)), ups)
            h2 = shell.ray_cast(h1[0] + ups * 1e-4, ups) if h1[0] is not None else (None,)
            if h2[0] is not None:
                bots.append(h1[0].z); tops.append(h2[0].z)
        if bots:
            z0, waist = min(bots), min(max(tops), gmin)
            section[round(y, 3)] = (z0, waist)
            across += [(y, z) for z in np.arange(z0 + 0.03, waist - 0.05, 0.1)]
        col = paint[np.abs(paint[:, 1] - y) < 0.1, 2]
        if len(col):
            c0 = col.min()
            band += [(y, z) for z in np.arange(c0 + 0.03, col[col < gmin].max(initial=c0) - 0.05, 0.1)]

    def seen(p):
        return side.ray_cast(Vector((-20.0, *p)), Vector((1, 0, 0)))[0] is None
    through = [p for p in across if seen(p)]
    band_through = [p for p in band if seen(p)]
    outside = [p for p in band_through if not (section.get(round(p[0], 3), (9e9, -9e9))[0] <= p[1] <=
                                               section.get(round(p[0], 3), (9e9, -9e9))[1])]
    inside = [(x, y) for x in np.arange(lo[0] + 0.05, hi[0], 0.1) for y in np.arange(lo[1] + 0.05, hi[1], 0.1)
              if side.ray_cast(Vector((x, y, 50.0)), Vector((0, 0, -1)))[0] is not None]
    upward = [p for p in inside if up.ray_cast(Vector((*p, -1.0)), ups)[0] is None]
    return {"across_tested": len(across), "across_through": len(through), "up_tested": len(inside),
            "up_through": len(upward), "across_through_at": [to_roblox((0, y, z)) for y, z in through[:6]],
            "up_through_at": [to_roblox((x, y, 0)) for x, y in upward[:6]],
            "band_tested": len(band), "band_through": len(band_through),
            "band_through_outside_section": len(outside),
            "band_through_at": [to_roblox((0, y, z)) for y, z in band_through[:6]]}


def interior_clearance(roles, car_mats, furniture_tones):
    """The cabin furniture (seats, dash, consoles: Interior faces of the furniture tones) against the glass and the
    body's outer surfaces: least distance, crossings, and furniture vertices with no glass or body above them."""
    p = roles["Interior"]
    sel = np.isin(p.mi, furniture_tones)
    fur = Part(p.co, p.tv[sel], p.mi[sel])
    pts = surface_points(fur.co, fur.tv, 0.03)
    out = {}
    for r in ("Glass", "Paint", "Trim"):
        t, q = tree([roles[r]])
        d = np.array([t.find_nearest(Vector(x))[3] for x in pts])
        ft = BVHTree.FromPolygons(fur.co.tolist(), fur.tv.tolist())
        out[r] = {"min_distance": round(float(d.min()), 4), "closest_at": to_roblox(pts[d.argmin()]),
                  "crossing_face_pairs": len(ft.overlap(t))}
    cover, _ = tree([roles[r] for r in ("Glass", "Paint", "Trim")])
    used = np.unique(fur.tv)
    out["vertices_with_nothing_above"] = int(sum(cover.ray_cast(Vector(fur.co[i] + (0, 0, 1e-4)), Vector((0, 0, 1)))[0]
                                                 is None for i in used))
    out["tris"] = int(len(p.tv)); out["furniture_tris"] = int(len(fur.tv))
    return out


def wheel_clearance(roles, spots, steer_deg=SO_STEER):
    """How far every body mesh stays from each solid wheel (radius SO_R, width SO_W, axle along x), at rest and, for
    the front wheels, steered through -17..17 degrees; points 0.03 apart on the meshes. Negative = cut that deep."""
    body = [roles[r] for r in roles if r not in ("Tyre", "Rim")]
    out = {}
    for k, (c, left) in spots.items():
        c = np.array(c)
        near = []
        for p in body:
            pts = surface_points(p.co, p.tv, 0.03)
            pts = pts[np.linalg.norm(pts - c, axis=1) < SO_R + 1.2]
            near.append(pts)
        pts = np.vstack(near)
        angles = np.linspace(-steer_deg, steer_deg, 35) if k[0] == "F" else [0.0]
        worst = (9e9, None, None)
        for a in angles:
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            q = pts - c
            lx = q[:, 0] * ca + q[:, 1] * sa          # into the wheel's own frame (turned by -a about z)
            ly = -q[:, 0] * sa + q[:, 1] * ca
            d = np.c_[np.abs(lx) - SO_W / 2, np.hypot(ly, q[:, 2]) - SO_R]
            sd = np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)
            i = int(sd.argmin())
            if sd[i] < worst[0]:
                worst = (float(sd[i]), a, pts[i])
        rest = (lambda q: (np.minimum(np.c_[np.abs(q[:, 0]) - SO_W / 2, np.hypot(q[:, 1], q[:, 2]) - SO_R].max(1), 0) +
                           np.linalg.norm(np.maximum(np.c_[np.abs(q[:, 0]) - SO_W / 2,
                                                           np.hypot(q[:, 1], q[:, 2]) - SO_R], 0), axis=1)).min())(pts - c)
        out[k] = {"at_rest": round(float(rest), 4), "least_over_steering": round(worst[0], 4),
                  "least_at_steer_deg": round(float(worst[1]), 1), "least_at": to_roblox(worst[2])}
    return out


# ---------------------------------------------------------------- stills

LOOK = {
    "Nightfall": {"Paint": ((24, 25, 28), 0.62, 0.0), "Accent": ((40, 230, 255), 0.4, 6.0),
                  "HeadLamp": ((255, 255, 255), 0.3, 4.0), "TailLamp": ((255, 30, 20), 0.3, 4.0),
                  "Glass": ((14, 18, 24), 0.08, 0.0)},
    "Solara": {"Paint": ((236, 234, 228), 0.25, 0.0), "Accent": ((255, 100, 10), 0.4, 0.55),
               "HeadLamp": ((255, 255, 255), 0.3, 4.0), "TailLamp": ((255, 30, 20), 0.3, 4.0),
               "Glass": ((14, 18, 24), 0.08, 0.0)},
}
GLASS_ALPHA = {"Nightfall": 0.84, "Solara": 0.5}  # Nightfall's canopy reads near black, as in its reference
RED = (200, 22, 26)
DEBUG_LOOK = {"Paint": ((150, 152, 158), 0.45, 0.0), "Accent": ((40, 230, 255), 0.4, 3.0),
              "HeadLamp": ((255, 255, 255), 0.3, 3.0), "TailLamp": ((255, 30, 20), 0.3, 3.0),
              "Glass": ((120, 170, 230), 0.15, 0.0)}


def material(name, rgb, rough=0.5, glow=0.0, alpha=1.0, vertex_colours=False, metallic=0.0):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin_ = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin_, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"  # sorted transparency: no dither grain
        m.use_backface_culling = True        # only the near side of a dome: no mis-sorted far faces
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin_, 1)
        b.inputs["Emission Strength"].default_value = glow
    if vertex_colours:
        a = m.node_tree.nodes.new("ShaderNodeAttribute"); a.attribute_name = "Col"
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    try:  # AgX keeps a white car's highlights from burning out; its plain look turns a glowing orange to salmon,
        sc.view_settings.view_transform = "AgX"  # so: the medium-high contrast look and a low, pure emission
        sc.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("plain")
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.44, 0.47, 1)
    sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    for name, energy, rot in (("key", 3.0, (40, 0, 35)), ("fill", 1.0, (55, 0, -140)), ("rim", 1.2, (20, 0, 180))):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        L.data.energy = energy
        L.data.angle = math.radians(8)
        L.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    # a plain studio floor at road level in the background's grey: it only adds the contact shadow (the hover gap)
    floor = to_object(Part([(-80, -80, 0), (80, -80, 0), (80, 80, 0), (-80, 80, 0)], [(0, 1, 2), (0, 2, 3)], 0), "floor")
    floor.data.materials.clear(); floor.data.materials.append(material("floor", (150, 154, 160), 0.9))
    floor["keep"] = True
    ng = bpy.data.node_groups.new("comp", "CompositorNodeTree")
    sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    gl.inputs["Type"].default_value = "Bloom"
    gl.inputs["Threshold"].default_value = 1.0
    gl.inputs["Strength"].default_value = 0.6
    gl.inputs["Size"].default_value = 0.5
    out = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs[0], out.inputs[0])
    return cam


VIEWS = {  # camera direction from the target (Blender frame: x right, y nose, z up), lens mm, fill of the frame
    "ref1": ((-0.55, 0.83, 0.07), 26, 0.97),   # reference 1: low, close front three-quarter, the car's left side
    "ref2": ((0.66, 0.72, 0.30), 40, 0.86),    # reference 2: front three-quarter from slightly above, right side
    "front3q": ((0.75, 1.0, 0.5), 50, 0.86),
    "rear3q": ((-0.75, -1.0, 0.5), 50, 0.86),
    "side": ((1.0, 0.0, 0.0), 50, 0.9),
    "top": ((0.0, 0.0, 1.0), 50, 0.9),
    "front_low": ((0.0, 1.0, 0.05), 50, 0.9),
    "below": ((0.35, -0.6, -0.72), 50, 0.86),
}


def shoot(cam, obs, view, path, frame):
    sc = bpy.context.scene
    d, lens, fill = VIEWS[view]
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not (o.get("keep") and d[2] >= 0)
    d = Vector(d).normalized()
    cam.data.lens = lens
    rot = Matrix.Identity(3).to_euler() if view == "top" else (-d).to_track_quat("-Z", "Y").to_euler()
    if view == "top":
        rot = (Matrix.Rotation(-math.pi / 2, 3, "Z")).to_euler()
    tan_x = math.tan(cam.data.angle / 2); tan_y = tan_x * 960 / 1280
    inv = rot.to_matrix().transposed()
    lo, hi = frame
    centre = (lo + hi) / 2
    corners = [Vector((x, y, z)) - centre for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    dist = max(max(abs(c.x) / (fill * tan_x), abs(c.y) / (fill * tan_y)) + c.z for c in (inv @ p for p in corners))
    view_dir = rot.to_matrix() @ Vector((0, 0, 1))
    cam.location = centre + view_dir * dist
    cam.rotation_euler = rot
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def show(car, role_obs, cam, views, prefix, paint=None, debug=False):
    """Render the views of one car: role objects get the game look (paint = sRGB override; debug = light grey paint
    and light blue glass, to judge forms). View "wire" = wireframe over flat grey, from the front three-quarter."""
    look = DEBUG_LOOK if debug else LOOK[car]
    for r, obl in role_obs.items():
        if r in look:
            rgb, rough, glow = look[r]
            if r == "Paint" and paint:
                rgb = paint
            alpha = GLASS_ALPHA[car] if r == "Glass" and not debug else 0.55 if r == "Glass" else 1.0
            m = material("%s_%s" % (car, r), rgb, rough, glow, alpha, metallic=0.25 if r == "Paint" else 0.0)
        else:
            m = material("%s_%s" % (car, r), (255, 255, 255), 0.35 if r == "Rim" else 0.6, vertex_colours=True,
                         metallic=0.6 if r == "Rim" else 0.0)
        for ob in obl:
            ob.data.materials.clear(); ob.data.materials.append(m)
            ob.visible_shadow = r != "Glass"  # a see-through canopy's stochastic shadow speckles the decks under it
    allobs = [ob for obl in role_obs.values() for ob in obl]
    co = np.vstack([np.array([ob.matrix_world @ v.co for v in ob.data.vertices]) for ob in allobs])
    frame = (Vector(co.min(0)), Vector(co.max(0)))
    out = []
    for v in views:
        if v == "wire":
            flat, wmat = material("flat", (185, 185, 185)), material("wire", (5, 5, 5))
            over = []
            for ob in allobs:
                for mat, wire in ((flat, False), (wmat, True)):
                    c = bpy.data.objects.new(ob.name + "_w", ob.data.copy()); bpy.context.scene.collection.objects.link(c)
                    c.matrix_world = ob.matrix_world
                    c.data.materials.clear(); c.data.materials.append(mat)
                    if wire:
                        mod = c.modifiers.new("wire", "WIREFRAME"); mod.thickness, mod.use_even_offset = 0.01, False
                    over.append(c)
            out.append(shoot(cam, over, "front3q", os.path.join(SHOTS, "%s_wire.png" % prefix), frame))
            for c in over:
                drop(c)
            continue
        out.append(shoot(cam, allobs, v, os.path.join(SHOTS, "%s_%s.png" % (prefix, v)), frame))
    return out


def wheel_spots():
    """The four wheel centres (Blender frame) and whether each is a left wheel (turned 180 degrees about up)."""
    return {"FL": (Vector((-SO_TRACK, SO_AXLES[0], SO_R)), True), "FR": (Vector((SO_TRACK, SO_AXLES[0], SO_R)), False),
            "RL": (Vector((-SO_TRACK, SO_AXLES[1], SO_R)), True), "RR": (Vector((SO_TRACK, SO_AXLES[1], SO_R)), False)}


def placed(role_obs, steer=0.0):
    """{role: [objects]}: the body roles as they are, the wheel pair cloned at the four corners (the left ones turned
    180 degrees about up, as the game does; the front ones steered by `steer` degrees)."""
    out = {}
    for r, ob in role_obs.items():
        if r not in ("Tyre", "Rim"):
            out[r] = [ob]
            continue
        out[r] = []
        for k, (c, left) in wheel_spots().items():
            o = bpy.data.objects.new("%s_%s" % (ob.name, k), ob.data); bpy.context.scene.collection.objects.link(o)
            m = Matrix.Translation(c) @ Matrix.Rotation(math.radians(steer) if k[0] == "F" else 0.0, 4, "Z")
            o.matrix_world = m @ (Matrix.Rotation(math.pi, 4, "Z") if left else Matrix.Identity(4))
            out[r].append(o)
        ob.hide_render = True
    return out


# ---------------------------------------------------------------- the game's points, design notes

EYE_OVER_HIP = 1.75  # a seated driver's eye from the seat point along the seat back (estimate; the game tunes its own)


def lamp_boxes(roles):
    """Each lamp role's right-hand piece (x > 0; the left one is its mirror, x negated) as a box in the Roblox car
    frame: centre and size (W, H, L). Head lamps face -Z (forward), tail lamps +Z (back)."""
    out = {}
    for r in ("HeadLamp", "TailLamp"):
        if r in roles:
            co = roles[r].co
            out[r] = bounds(co[co[:, 0] > 1e-6])
    return out


def seat_points(x, hip_y, hip_z, recline):
    """Roblox-frame seat points: the hip (on the cushion near its back) and the eye EYE_OVER_HIP from it along the
    seat back, which leans back `recline` degrees (so the eye sits behind the hip, +z)."""
    a = math.radians(recline)
    ey, ez = round(hip_y + EYE_OVER_HIP * math.cos(a), 3), round(hip_z + EYE_OVER_HIP * math.sin(a), 3)
    return {"eye": [-x, ey, ez], "eye_passenger": [x, ey, ez], "hip": [-x, hip_y, hip_z],
            "hip_passenger": [x, hip_y, hip_z]}


def nf_points(roles):
    """Suggested points in the Roblox car frame (x right, y up, z back; ground at y = 0)."""
    jets = {k: [sx * NF_PODS[i][0], 0.6, -NF_PODS[i][1]] for k, sx, i in
            (("FL", -1, 0), ("FR", 1, 0), ("RL", -1, 1), ("RR", 1, 1))}
    ez = round(-EXITS["Nightfall"], 3)
    return dict({"fly_jets": {k: {"at": v, "direction": [0, -1, 0], "note": "centre of the pod's nozzle, its exit "
                                                                          "plane (the pod's underside)"}
                              for k, v in jets.items()},
                 "boost_outlets": [[-NF_OUTLET[0], NF_OUTLET[1], ez], [NF_OUTLET[0], NF_OUTLET[1], ez]],
                 "boost_outlet_radius": NF_OUTLET[2], "lamps_right": lamp_boxes(roles)},
                **seat_points(1.05, NF_CABIN_FLOOR + 0.45, 1.25, 18))


def so_points(roles):
    jets = {"FL": [-1.80, 0.44, -SO_AXLES[0]], "FR": [1.80, 0.44, -SO_AXLES[0]],
            "RL": [-1.80, 0.44, -SO_AXLES[1]], "RR": [1.80, 0.44, -SO_AXLES[1]]}
    ez = round(-EXITS["Solara"], 3)
    return dict({"fly_jets": {k: {"at": v, "direction": [0, -1, 0], "note": "under the floor just inboard of the "
                                                                          "wheel well (Solara has no pods)"}
                              for k, v in jets.items()},
                 "boost_outlets": [[-0.85, 1.12, ez], [0.85, 1.12, ez]], "boost_outlet_radius": 0.26,
                 "lamps_right": lamp_boxes(roles)},
                **seat_points(0.98, SO_CABIN_FLOOR + 0.45, 1.0, 22))


DESIGN = {
    "Nightfall": {
        "from_the_picture": "matte black low wide coupe floating with blue-white thrusters under its corners; long "
                            "bonnet between raised front fenders; a dark bubble canopy flowing into a fast roofline; a "
                            "rear wing; cyan light lines on the nose and along the sills",
        "own": "no grille and no badge: a blunt nose face with one low intake (a dark pill with a single bar) in a "
               "square bumper, under a cyan 'blade' that runs across the nose with a shallow V at the centre and "
               "turns down into fangs at the corners; slim white headlamps sit above the blade's outer thirds; high "
               "rounded front fenders over a bonnet with a raised middle panel; a wasp-waist flank: a concave door "
               "under an overhanging shoulder, over a sill blade carrying the cyan line, which drops behind the "
               "front fender and rises toward a tall rear haunch; a big raked side intake ahead of the haunch; the "
               "thrusters are turbine cans sunk into domed pockets in the underside, a cyan ring wrapping each can's "
               "bottom edge round a dark nozzle cone; a tall dark canopy with a fastback running onto the rear deck "
               "between the haunches; the tail is a Kamm cut with a full-width lamp bar over two bezelled BOOST "
               "outlets and a finned diffuser; the wing stands on two struts with thin raked end plates",
        "numbers": {"length": 16.0, "width": 7.0, "canopy_apex": 4.30, "body_underside": 0.90, "pods_lowest": 0.6,
                    "shoulder": "3.1 along the door, front fenders 3.45, rear haunches 3.70",
                    "canopy": "z_roblox -3.15 .. 6.3, apex over z_roblox 0.1 .. 1.2",
                    "pods": "x +-2.55, z -4.9 / 4.85, radius 0.92", "wing": "chord 1.05 at y 3.92, end plates to 4.20"},
    },
    "Solara": {
        "from_the_picture": "pearl-white teardrop: one flowing body, the front wheels in rounded pods that rise "
                            "above a low bonnet, a long glass canopy split down the middle, glowing channels along "
                            "the flanks and round the nose, big turbine wheels set flush in close-fitting openings",
        "own": "the nose is a narrow beak between two slanted oval caves that glow, each with a white lamp line "
               "running along its upper lip; the canopy is one long oval of glass from the bonnet to the deck with "
               "a painted spine down its middle; the flank channel is a trapezoid slot (its walls flare outward, "
               "its floor glows) pointed at both ends; the tail narrows to a rounded teardrop with a thin red lamp "
               "arc, two bezelled BOOST outlets and a dark diffuser; the turbine rims have fourteen thin swept "
               "blades set back inside a silver lip, a dark barrel and back plate, and a domed hub",
        "numbers": {"length": 16.0, "width": 7.0, "canopy_apex": 3.74, "floor": 0.45,
                    "wheels": "radius 1.35, width 1.02, centres x +-2.83, z -4.9 / 5.1 (wheelbase 10.0)",
                    "canopy": "z_roblox -4.62 .. 3.75", "channel": "z_roblox -3.3 .. 3.5, height 0.85 max"},
    },
}
NOTES = {
    "frame": "Roblox studs, +Y up, nose toward -Z, +X = the car's right; origin at the centre of the footprint; "
             "Tyre and Rim at the origin, axle along X, outer face +X (clone at each wheels.<corner>.centre; turn the "
             "left ones 180 degrees about Y). Roblox places an imported MeshPart by its box centre: see each box.",
    "modelling": "built procedurally by tools\\model_cars.py: a half body lofted from tabulated cross-sections "
                 "(floor, tumble-under, side, shoulder, bonnet / deck) closed by Coons-patch end caps, cut by "
                 "boolean solids (cabin, intakes, pockets, wheel wells, channels, outlets), mirrored exactly; light "
                 "lines as thin bars standing 0.03-0.035 proud of the surface with their walls sunk 0.04 into it; "
                 "glass as its own lofted surface tucked 0.04 under the body at its edge.",
    "normals": "smooth by angle: edges sharper than %.0f degrees are hard, and the designed creases (Nightfall's "
               "shoulder and widest lines, the end caps' outlines, the light bars' top edges) are hard whatever "
               "their angle; then face-area weighted normals (sharp edges kept)." % SMOOTH_ANGLE,
    "tris_as_drawn": "the sum of every mesh, Tyre and Rim counted four times",
}


def placed_parts(wheels):
    """The wheel pair as Parts at the four corners (left ones turned 180 degrees about up)."""
    out = []
    for k, (c, left) in wheel_spots().items():
        for p in wheels.values():
            co = p.co * ((-1, -1, 1) if left else (1, 1, 1)) + np.array(c)
            tv = p.tv if not left else p.tv  # a 180-degree turn keeps the winding
            out.append(Part(co, tv, p.mi))
    return out


# ---------------------------------------------------------------- main

def lineup(done, cam):
    """Both cars side by side with a 16 x 7.6 x 4 box standing for the game's Roadster."""
    sc = bpy.context.scene
    row = []
    for k, (car, placed_obs) in enumerate(done.items()):
        for obl in placed_obs.values():
            for ob in obl:
                o = bpy.data.objects.new(ob.name + "_row", ob.data); sc.collection.objects.link(o)
                o.matrix_world = Matrix.Translation((-9.0 + 9.0 * k, 0, 0)) @ ob.matrix_world
                row.append(o)
    bx = to_object(box_part((9.0 - 3.8, -8.0, 0.0), (9.0 + 3.8, 8.0, 4.0), 0), "roadster_box")
    bx.data.materials.clear(); bx.data.materials.append(material("box", (120, 124, 132), 0.8))
    row.append(bx)
    co = np.vstack([np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in row])
    VIEWS["lineup"] = ((0.45, 1.0, 0.55), 50, 0.92)
    return shoot(cam, row, "lineup", os.path.join(SHOTS, "lineup.png"), (Vector(co.min(0)), Vector(co.max(0))))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    views = None
    if "--views" in args:
        views = args[args.index("--views") + 1].split(",")
    want = [a for a in args if a in CARS] or list(CARS)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(SHOTS, exist_ok=True)
    cam = setup_render()
    done, stills = {}, []
    for car in want:
        part, mats, wheels, shell = build_nightfall() if car == "Nightfall" else build_solara()
        roles = split_roles(part, mats)
        roles.update(wheels)
        obs, tones = {}, {}
        for r, p in roles.items():
            obs[r], tones[r] = finish(p, "%s_%s" % (car, r), mats, r)
        log(car, {r: len(p.tv) for r, p in roles.items()}, "total", sum(len(p.tv) for p in roles.values()))
        if quick:
            show(car, placed(obs), cam, views or ["ref1", "front3q", "side", "top", "rear3q"], car + "_wip",
                 debug="--debug" in args)
            continue
        # ---- measurements
        rep = {"car": car, "design": DESIGN[car], "notes": NOTES, "meshes": {}}
        drawn = {r: len(p.tv) * (4 if r in ("Tyre", "Rim") else 1) for r, p in roles.items()}
        rep["tris_as_drawn"] = int(sum(drawn.values()))
        body_co = np.vstack([p.co for r, p in roles.items() if r not in ("Tyre", "Rim")])
        rep["size"] = [round(float(v), 3) for v in (np.ptp(body_co[:, 0]), np.ptp(body_co[:, 2]), np.ptp(body_co[:, 1]))]
        wparts = placed_parts(wheels) if wheels else []
        if wparts:
            allco = np.vstack([body_co] + [p.co for p in wparts])
            rep["size_with_wheels"] = [round(float(v), 3) for v in (np.ptp(allco[:, 0]), np.ptp(allco[:, 2]),
                                                                    np.ptp(allco[:, 1]))]
        rep["lowest_point_y"] = round(float(np.vstack([body_co] + [p.co for p in wparts])[:, 2].min()), 4)
        budget = {"car_max": CAR_BUDGET, "tris_as_drawn": rep["tris_as_drawn"], "mesh_max": MESH_MAX,
                  "largest_mesh": max(len(p.tv) for p in roles.values()), "interior_max": INTERIOR_MAX,
                  "interior": len(roles["Interior"].tv)}
        if wheels:
            budget["wheel_pair_max"] = WHEEL_PAIR_MAX
            budget["wheel_pair"] = len(roles["Tyre"].tv) + len(roles["Rim"].tv)
        budget["all_within"] = bool(budget["tris_as_drawn"] <= CAR_BUDGET and budget["largest_mesh"] <= MESH_MAX and
                                    budget["interior"] <= INTERIOR_MAX and
                                    budget.get("wheel_pair", 0) <= WHEEL_PAIR_MAX)
        m = rep["measurements"] = {"budget": budget}
        log(car, "budget", budget)
        body_roles = {r: p for r, p in roles.items() if r not in ("Tyre", "Rim")}
        m["daylight"] = daylight(body_roles, wparts, shell)
        log(car, "daylight", m["daylight"]["across_through"], m["daylight"]["up_through"])
        m["light_separation"] = separation(body_roles)
        m["coplanar_overlaps"] = coplanar(body_roles)
        log(car, "coplanar", m["coplanar_overlaps"])
        fur = [k for k, (r, t) in enumerate(mats) if r == "Interior" and k not in (NI0, SI0)]
        m["interior"] = interior_clearance(body_roles, mats, fur)
        log(car, "interior", m["interior"])
        if wheels:
            m["wheel_clearance"] = wheel_clearance(body_roles, {k: (np.array(c), l) for k, (c, l) in wheel_spots().items()})
            log(car, "wheels", m["wheel_clearance"])
            rep["wheels"] = {k: {"centre": to_roblox(c), "radius": SO_R, "width": SO_W, "axle_tilt_deg": 0.0}
                             for k, (c, left) in wheel_spots().items()}
            rep["wheels"]["built_from"] = "modelled at the origin (axle X, outer face +X)"
            rep["points"] = so_points(roles)
        else:
            rep["hover"] = True
            rep["thrusters"] = {"radius": NF_POD, "pods": {k: {"centre": [sx * NF_PODS[i][0], 0.6, -NF_PODS[i][1]]}
                                                          for k, sx, i in (("FL", -1, 0), ("FR", 1, 0), ("RL", -1, 1),
                                                                           ("RR", 1, 1))},
                                "note": "pod centres given at the pods' undersides (the lowest point, y 0.6); each "
                                        "pod is a can of that radius from y 0.6 up into the body"}
            rep["points"] = nf_points(roles)
        # the driver's eye: room round it, the glass over it, and what a level look ahead meets first
        e = rep["points"]["eye"]
        eb = Vector((e[0], -e[2], e[1]))
        allt, _ = tree(list(body_roles.values()))
        gt, _ = tree([body_roles["Glass"]])
        ahead = allt.ray_cast(eb, Vector((0, 1, 0)))
        m["eye"] = {"at": e, "nearest_surface": round(allt.find_nearest(eb)[3], 3),
                    "glass_above": round(gt.ray_cast(eb, Vector((0, 0, 1)))[3] or -1, 3),
                    "level_look_ahead_meets_glass": bool(ahead[0] is not None and
                                                         gt.find_nearest(ahead[0])[3] < 1e-4),
                    "level_look_ahead_first_hit": to_roblox(ahead[0]) if ahead[0] is not None else None,
                    "level_look_ahead_first_role": min(body_roles, key=lambda r: bvh(body_roles[r]).find_nearest(
                        ahead[0])[3]) if ahead[0] is not None else None}
        log(car, "eye", m["eye"])
        # ---- export
        out_dir = os.path.join(HERE, "reduced", car)
        os.makedirs(out_dir, exist_ok=True)
        for r, ob in obs.items():
            q = quality(roles[r], mirror=r not in ("Tyre", "Rim"))
            ob.name = r
            co = arrays(ob.data)[0]
            fb = export(ob, os.path.join(out_dir, r + ".fbx"))
            if tones[r]:
                assert {tuple(c) for c in fb.get("vertex_colours_srgb", [])} == {tuple(t) for t in tones[r]}, \
                    (r, fb.get("vertex_colours_srgb"), tones[r])
            else:
                assert "vertex_colours_srgb" not in fb, r
            rep["meshes"][r] = {"tris": int(len(roles[r].tv)), "box": bounds(co), "vertex_colours": bool(tones[r]),
                                "tones_srgb": [list(t) for t in tones[r]], "quality": q, "fbx": fb}
            ob.name = "%s_%s" % (car, r)
            log(car, r, "exported", q)
        # ---- stills
        pobs = placed(obs)
        ref = "ref1" if car == "Nightfall" else "ref2"
        stills += show(car, pobs, cam, [ref, "front3q", "rear3q", "side", "top", "front_low", "wire"], car)
        stills += show(car, pobs, cam, ["front3q"], car + "_red", paint=RED)
        show(car, pobs, cam, [], car)  # back to the game look for the line-up
        done[car] = pobs
        rep["stills"] = [os.path.relpath(p, HERE) for p in stills if os.path.basename(p).startswith(car)]
        with open(os.path.join(out_dir, "report.json"), "w") as f:
            json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
        log(car, "report written", rep["tris_as_drawn"])
    if len(done) == 2:
        p = lineup(done, cam)
        log("line-up", p)
    log("DONE")


if __name__ == "__main__":
    main()
