"""Solara, remodelled (2026-11-22, round 1 of the future cars' improvement; files only): the white wheeled streamliner of
"Tesla Roadster Chase", built by code in Blender (headless) after the user's reference
[ new models\\refs\\ref2_white_concept_car_orange_glow.webp. No wheels are modelled: the car wears the game's own wheel.

blender --background --python model.py -- --round 10             round 10 (the wedge prow): every check, export\\, report.json,
                                                                 creases.json; the pictures: tools\\honest.py (--studio adds
                                                                 the old studio set under renders\\)
blender --background --python model.py -- --export-to DIR [--numbers]    a trial: the OBJs to DIR, the driver's view; export\\ untouched
blender --background --python model.py -- [--quick] [--views front3q,side,...] [--round N]
blender --background --python model.py -- --front A|B|C|NOW --options [--views front3q,front,side,top,interior_driver,numbers]

Writes export\\<Role>.obj (one per role) + export\\report.json and renders\\*.png (renders\\rounds\\front3q_r<N>.png keeps each
round's look). --quick: build and render the named views only (no export, no checks).
Round 9: --front builds one of the three front options (FRONTS) or round 8's own (NOW); with --options it writes only that
front's render set and its numbers to renders\\front_options\\<front>_*.png / _numbers.json (never export\\: a front option
without --options stops).

FRAME: every number in this file is in the game's car frame: studs, the wheels stand on y = 0 (the road), +Y up, -Z = the nose,
+X = the car's right. Blender's own frame (z up) is used only inside to_object / from_object (booleans, renders):
game (x, y, z) -> Blender (x, -z, y), a proper rotation (windings and outward normals are kept).
Helpers come from tools\\model_cars.py (the first Solara), turned to this frame.
"""
import bpy, bmesh, json, math, os, sys, time
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "export")
REN = os.path.join(HERE, "renders")
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")
PAINT, TRIM, ACCENT, HEAD, TAIL, GLASS, INTERIOR = range(7)
CAR_BUDGET, INTERIOR_MAX, MESH_MAX = 12000, 4000, 10000
SMOOTH_ANGLE = 38.0  # degrees: sharper edges are hard; designed creases are marked hard whatever their angle
T0 = time.time()


def log(*a):
    print("[%6.1f]" % (time.time() - T0), *a, flush=True)


# ---------------------------------------------------------------- small maths

def unit(*v):
    v = np.array(v, float)
    return v / np.linalg.norm(v)


def pchip(xs, ys):
    """Monotone cubic interpolation of a table (Fritsch-Carlson), clamped at the ends."""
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


def curves(table, key="z"):
    return {k: pchip(table[key], v) for k, v in table.items() if k != key}


def resample(poly, n):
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


# ---------------------------------------------------------------- mesh parts (arrays, game frame)

class Part:
    """Triangles with a material (role) index per face and optional hard edges (vertex pairs)."""

    def __init__(self, co, tv, mi, sharp=()):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.tv = np.asarray(tv, np.int64).reshape(-1, 3)
        self.mi = np.broadcast_to(np.asarray(mi, np.int64), (len(self.tv),)).copy()
        self.sharp = np.asarray(sharp, np.int64).reshape(-1, 2)

    def mirrored(self):
        return Part(self.co * (-1, 1, 1), self.tv[:, ::-1], self.mi, self.sharp)

    def moved(self, d):
        return Part(self.co + np.asarray(d, float), self.tv, self.mi, self.sharp)


def join_parts(parts):
    parts = [p for p in parts if p is not None and len(p.tv)]
    cos, tvs, mis, sh, base = [], [], [], [], 0
    for p in parts:
        cos.append(p.co); tvs.append(p.tv + base); mis.append(p.mi); sh.append(p.sharp + base); base += len(p.co)
    return Part(np.vstack(cos), np.vstack(tvs), np.concatenate(mis), np.vstack(sh) if sh else ())


def quads_to_tris(grid, wrap_j=False):
    g = np.asarray(grid)
    ni, nj = g.shape
    js = range(nj if wrap_j else nj - 1)
    return np.array([(g[i, j], g[i, (j + 1) % nj], g[i + 1, (j + 1) % nj], g[i + 1, j]) for i in range(ni - 1) for j in js])


def tri_split(co, quads):
    """Each quad as two triangles along its shorter diagonal; degenerate ones (repeated ids) dropped."""
    a, b, c, d = quads.T
    ac = np.linalg.norm(co[a] - co[c], axis=1)
    bd = np.linalg.norm(co[b] - co[d], axis=1)
    t1 = np.where((ac <= bd)[:, None], np.c_[a, b, c], np.c_[a, b, d])
    t2 = np.where((ac <= bd)[:, None], np.c_[a, c, d], np.c_[b, c, d])
    tv = np.vstack([t1, t2])
    src = np.r_[np.arange(len(quads)), np.arange(len(quads))]
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2])
    return tv[ok], src[ok]


def orient_by(part, core):
    """Each face turned to face away from core(face centre), a point inside the solid near it."""
    c = part.co[part.tv].mean(1)
    n = np.cross(part.co[part.tv[:, 1]] - part.co[part.tv[:, 0]], part.co[part.tv[:, 2]] - part.co[part.tv[:, 0]])
    want = c - np.array([core(x) for x in c])
    flip = (n * want).sum(1) < 0
    part.tv[flip] = part.tv[flip][:, ::-1]
    return part


def lathe(profile, n, mats, centre=(0, 0, 0), axis="z", start=0.0, sharp_rows=(), outward_=1):
    """Surface of revolution: profile = [(r, h)] (h along the axis), n steps round; mats = material per profile segment."""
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
    first = src < n
    nrm = np.cross(co[tv[first, 1]] - co[tv[first, 0]], co[tv[first, 2]] - co[tv[first, 0]])
    rad = co[tv[first]].mean(1) * (1, 1, 0)
    if (nrm * rad).sum() * outward_ < 0:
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


# ---------------------------------------------------------------- Blender objects (the frame turns here only)

PLACEHOLDER = []


def g2b(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], -co[:, 2], co[:, 1]]


def b2g(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], co[:, 2], -co[:, 1]]


def placeholder_materials(n):
    while len(PLACEHOLDER) < n:
        PLACEHOLDER.append(bpy.data.materials.new("m%02d" % len(PLACEHOLDER)))
    return PLACEHOLDER[:n]


def to_object(part, name, nmat=8):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(part.co)); me.vertices.foreach_set("co", g2b(part.co).astype("f4").ravel())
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
    """Part (game frame) from a mesh object (triangulated first); sharp edges kept."""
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
    return Part(b2g(co.reshape(-1, 3)), tv.reshape(-1, 3), mi, sharp)


def drop(ob):
    me = ob.data
    bpy.data.objects.remove(ob)
    if me.users == 0:
        bpy.data.meshes.remove(me)


def boolean(base, cutters, op="DIFFERENCE"):
    """base Part minus (or plus) cutter Parts (EXACT solver), faces keeping their role indices."""
    cutters = [c for c in cutters if c is not None]
    if not cutters:
        return base
    ob = to_object(base, "bool_base")
    cobs = [to_object(c, "bool_cut") for c in cutters]
    for c in cobs:
        mod = ob.modifiers.new("b", "BOOLEAN")
        mod.operation, mod.solver, mod.object, mod.material_mode = op, "EXACT", c, "INDEX"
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


def planar_dissolve(part, angle=0.6, keep=()):
    """Merge coplanar faces of one role (flat floors, cut walls) and re-triangulate; the `keep` roles are left alone."""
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


# ---------------------------------------------------------------- solids

AXES = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}  # (outline u axis, outline v axis, extrusion axis)


def prism(outline, a0, a1, axis, mi, sharp=True):
    """A closed prism: a convex 2D outline [(u, v)] extruded from a0 to a1 along `axis` (x: (y, z); y: (x, z); z: (x, y))."""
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
    """The rectangle u0..u1 x v0..v1 with both u ends rounded (half circles of radius (v1-v0)/2)."""
    r = (v1 - v0) / 2
    vc = (v0 + v1) / 2
    pts = []
    for cu, a0 in ((u1 - r, -math.pi / 2), (u0 + r, math.pi / 2)):
        for k in range(n + 1):
            a = a0 + math.pi * k / n
            pts.append((cu + r * math.cos(a), vc + r * math.sin(a)))
    return pts


def rrect(u0, u1, v0, v1, r, n=4):
    """A rectangle with rounded corners of radius r (n steps a corner), counter-clockwise."""
    pts = []
    for cu, cv, a0 in ((u1 - r, v0 + r, -math.pi / 2), (u1 - r, v1 - r, 0.0), (u0 + r, v1 - r, math.pi / 2),
                       (u0 + r, v0 + r, math.pi)):
        for k in range(n + 1):
            a = a0 + (math.pi / 2) * k / n
            pts.append((cu + r * math.cos(a), cv + r * math.sin(a)))
    return pts


def loft_closed(rings, mi, cap=True):
    """A closed solid from rings (each the same number of 3D points, a closed loop), capped at both ends by fans."""
    R = np.asarray(rings, float)
    n, m, _ = R.shape
    co = R.reshape(-1, 3)
    grid = np.arange(n * m).reshape(n, m)
    tv, _ = tri_split(co, quads_to_tris(grid, wrap_j=True))
    if cap:
        cen = np.array([R[0].mean(0), R[-1].mean(0)])
        caps = [(grid[0][(j + 1) % m], grid[0][j], n * m) for j in range(m)] + \
               [(grid[-1][j], grid[-1][(j + 1) % m], n * m + 1) for j in range(m)]
        co = np.vstack([co, cen]); tv = np.vstack([tv, caps])
    p = Part(co, tv, mi)
    return outward(weld(p))


def close_half(part):
    """Drop the faces on the symmetry plane, snap its vertices to x = 0, mirror, weld: exactly symmetric."""
    co = part.co.copy()
    on = np.abs(co[:, 0]) < 2e-5
    co[on, 0] = 0.0
    plane = on[part.tv].all(1)
    half = Part(co, part.tv[~plane], part.mi[~plane], part.sharp)
    return weld(join_parts([half, half.mirrored()]), 1e-6)


def mirror_whole(part):
    return join_parts([part, part.mirrored()])


def cap_polygon(verts, loop):
    bm = bmesh.new()
    vs = [bm.verts.new(verts[i]) for i in loop]
    es = [bm.edges.new((vs[k], vs[(k + 1) % len(vs)])) for k in range(len(vs))]
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=es)
    idx = {v: loop[k] for k, v in enumerate(vs)}
    tris = [[idx[v] for v in f.verts] for f in bm.faces if len(f.verts) == 3 and all(v in idx for v in f.verts)]
    bm.free()
    return np.array(tris, np.int64).reshape(-1, 3)


# ---------------------------------------------------------------- surface strips (frames, light lines)

def surface_strip(surf, path, width, mi, proud=0.03, sink=0.04, n=None, up_hint=None, taper=0.0):
    """A thin bar following `path` (points near the surface BVH `surf`), its top `proud` above the surface and its walls
    going `sink` into it (no coplanar faces; no bottom). width: a number or a function of t in [0, 1]."""
    path = resample(np.asarray(path, float), n or len(path))
    hits = []
    for p in path:
        h = surf.ray_cast(Vector(p), -Vector(up_hint)) if up_hint is not None else (None,)
        hits.append(h if h[0] is not None else surf.find_nearest(Vector(p)))
    pts = np.array([h[0] for h in hits])
    nrm = np.array([h[1] for h in hits])
    if up_hint is not None:
        nrm = np.where((nrm @ np.asarray(up_hint, float) < 0)[:, None], -nrm, nrm)
    for _ in range(2):
        nrm = np.array([np.mean(nrm[max(0, i - 1):i + 2], 0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    tan = np.gradient(pts, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(nrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    t = np.linspace(0, 1, len(pts))
    w = np.array([width(x) for x in t]) if callable(width) else np.full(len(pts), float(width))
    if taper:
        w *= np.sqrt(np.clip(np.minimum(t, 1 - t) / taper, 0.0, 1.0)) * 0.85 + 0.15
    hw = w[:, None] / 2
    rows = [pts - side * hw - nrm * sink, pts - side * hw + nrm * proud, pts + side * hw + nrm * proud,
            pts + side * hw - nrm * sink]
    co = np.stack(rows, 1).reshape(-1, 3)
    m = len(pts)
    grid = np.arange(m * 4).reshape(m, 4)
    q = [(grid[i, j], grid[i, j + 1], grid[i + 1, j + 1], grid[i + 1, j]) for i in range(m - 1) for j in range(3)]
    q += [(grid[0, 3], grid[0, 2], grid[0, 1], grid[0, 0]), (grid[-1, 0], grid[-1, 1], grid[-1, 2], grid[-1, 3])]
    tv, src = tri_split(co, np.array(q))
    sharp = [(grid[i, 1], grid[i + 1, 1]) for i in range(m - 1)] + [(grid[i, 2], grid[i + 1, 2]) for i in range(m - 1)]
    inner = pts + nrm * ((proud - sink) / 2)
    cen = co[tv].mean(1)
    fn = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    nq = (m - 1) * 3
    want = np.array([-tan[0] if s == nq else tan[-1] if s == nq + 1 else
                     c - inner[int(np.argmin(np.linalg.norm(inner - c, axis=1)))] for s, c in zip(src, cen)])
    flip = (fn * want).sum(1) < 0
    tv[flip] = tv[flip][:, ::-1]
    return Part(co, tv, mi, sharp)


# ================================================================ THE DESIGN (game frame)

# Round 3 (the Roadsters' language: flat facets meeting in straight crisp creases). Body feature lines along z (control
# stations), right half, interpolated monotone (pchip). A half-section is a chain of straight facets from the floor's centre K
# round the side to the top centre T:
#   K (0, yK) - floor - F (xF, yK) - the black chamfer - W (xW, yW): the paint / black line (the door's bottom edge)
#   - the side, leaning out - H (xH, yH): the shoulder, the car's main crease - the shoulder facet - B (xB, yB): the crown, a
#   narrow flat top between two creases (fender / beltline / haunch) - the inner facet - V (xV, yV): the valley / gutter
#   - the gutter floor - L: the lid's or bonnet's edge (xL; a step up to ye at the rear lid) - the lid / bonnet - T (0, yT)
BODY = {
    "z":   [-8.35, -8.18, -7.95, -7.60, -7.10, -6.40, -5.60, -4.90, -4.15, -3.45, -2.80, -2.00, -1.00, 0.00, 1.00, 2.00,
            2.80, 3.50, 4.20, 5.00, 5.70, 6.20, 6.50, 7.15, 7.60, 7.95, 8.20, 8.35],
    # (6.20 / 6.50: the gutter swings out between the rear arch's top and the wing's endplates, over one loft station gap)
    "yK":  [0.42, 0.40, 0.38, 0.37, 0.37, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36,
            0.36, 0.36, 0.36, 0.36, 0.37, 0.38, 0.39, 0.40, 0.40, 0.40, 0.40, 0.40],
    "xF":  [1.40, 1.80, 1.95, 2.10, 2.20, 2.28, 2.30, 2.30, 2.30, 2.30, 2.30, 2.32, 2.33, 2.33, 2.33, 2.32,
            2.30, 2.30, 2.30, 2.30, 2.27, 2.20, 2.12, 2.00, 1.84, 1.66, 1.50, 1.40],
    "xW":  [1.85, 2.38, 2.70, 2.96, 3.16, 3.30, 3.34, 3.36, 3.33, 3.23, 3.10, 3.02, 2.99, 2.99, 2.99, 3.02,
            3.09, 3.21, 3.31, 3.35, 3.32, 3.24, 3.14, 3.02, 2.88, 2.62, 2.38, 2.22],
    "yW":  [0.66, 0.70, 0.75, 0.82, 0.90, 0.98, 1.03, 1.05, 1.05, 1.05, 1.05, 1.05, 1.05, 1.05, 1.05, 1.05,
            1.05, 1.05, 1.05, 1.05, 1.06, 1.06, 1.06, 1.06, 1.05, 1.03, 1.00, 0.98],
    # (round 4: the shoulder crease 0.05 further out along the doors and the rear quarter, a harder bend between the side
    # and the shoulder facet: in Roblox's daylight the old one barely read)
    "xH":  [1.88, 2.42, 2.74, 3.02, 3.24, 3.40, 3.45, 3.46, 3.43, 3.33, 3.22, 3.19, 3.17, 3.17, 3.17, 3.19,
            3.26, 3.36, 3.43, 3.46, 3.42, 3.33, 3.24, 3.14, 3.02, 2.74, 2.50, 2.34],
    "yH":  [0.92, 1.25, 1.55, 1.88, 2.14, 2.34, 2.42, 2.45, 2.42, 2.36, 2.32, 2.32, 2.36, 2.38, 2.40, 2.42,
            2.46, 2.50, 2.53, 2.55, 2.53, 2.48, 2.36, 2.32, 2.27, 2.21, 2.15, 2.10],
    # ROUND 6 (modern): ONE SURFACE over the front. The fenders' crowns stay over the steered tyres' swept tops (3.08 at the
    # axle: the sweep reaches up to 2.97 over x 2.28 .. 3.38 and in to x 1.61 at y 2.2), but the bonnet between them is no
    # longer sunk behind a valley: from the crown's inner edge the top falls in one smooth arch to the centre line (0.4
    # lower at the axle, 0.1 at the cowl), no crease, no shut line. The crown line does not dip behind the front wheel: it
    # runs on at 3.05 .. 3.12 to the windscreen's feet and becomes the canopy's base along the cabin (the beltline 2.98), so
    # the side's top line goes nose - fender - canopy in one sweep. Behind the rear wheel the haunches fall under the
    # tail's centre: the tail is a convex dome (a teardrop, no lid, no gutters) whose shoulders roll off under the wing's
    # endplates.
    # (round 6 finishing pass: the fender crest is a sharp RIDGE (B, a hard crease; its flanks fall rd either side) from the
    # head lamp's outer end up into the windscreen pillar's foot (x 2.45 at z -2.80); between the two ridges the bonnet is
    # a low valley, one smooth surface, so the road shows from the seat over the centre line)
    "xB":  [1.55, 1.95, 2.25, 2.52, 2.66, 2.72, 2.70, 2.68, 2.66, 2.55, 2.45, 2.82, 2.80, 2.80, 2.80, 2.82,
            2.84, 2.82, 2.80, 2.80, 2.80, 2.86, 2.84, 2.80, 2.72, 2.50, 2.30, 2.16],
    # (finishing pass: the beltline under the side glass back down to 2.76 .. 2.86: at 2.98 the doors' tops cut the road
    # off the driver's view to the left; the crest's peak stays at the windscreen pillar's foot, so the side line holds)
    "yB":  [1.10, 1.52, 1.90, 2.32, 2.66, 2.95, 3.12, 3.24, 3.27, 3.32, 3.40, 2.95, 2.78, 2.76, 2.76, 2.78,
            2.86, 3.02, 3.04, 3.06, 2.86, 2.58, 2.40, 2.36, 2.31, 2.25, 2.19, 2.14],
    "rd":  [0.02, 0.03, 0.05, 0.08, 0.12, 0.15, 0.16, 0.15, 0.15, 0.14, 0.10, 0.03, 0.01, 0.01, 0.01, 0.01,
            0.02, 0.03, 0.04, 0.04, 0.03, 0.02, 0.02, 0.02, 0.02, 0.02, 0.02, 0.02],
    "b0":  [0.20, 0.20, 0.20, 0.22, 0.40, 0.55, 0.62, 0.72, 0.70, 0.56, 0.30, 0.20, 0.19, 0.19, 0.19, 0.20,
            0.30, 0.45, 0.58, 0.60, 0.56, 0.36, 0.22, 0.20, 0.12, 0.10, 0.10, 0.10],
    "b1":  [0.20, 0.20, 0.20, 0.30, 0.55, 0.70, 0.75, 0.76, 0.76, 0.70, 0.40, 0.20, 0.20, 0.20, 0.20, 0.20,
            0.30, 0.50, 0.70, 0.72, 0.70, 0.30, 0.25, 0.20, 0.20, 0.20, 0.20, 0.20],
    "xV":  [0.55, 1.05, 1.30, 1.70, 1.62, 1.56, 1.52, 1.50, 1.50, 1.58, 1.80, 2.30, 2.55, 2.55, 2.55, 2.55,
            2.50, 2.25, 2.05, 1.98, 2.02, 1.95, 1.95, 1.90, 1.85, 1.70, 1.55, 1.45],
    "yV":  [1.16, 1.28, 1.46, 1.80, 1.98, 2.12, 2.22, 2.32, 2.42, 2.54, 2.66, 2.80, 2.70, 2.70, 2.70, 2.70,
            2.80, 2.95, 2.96, 2.96, 2.92, 2.62, 2.52, 2.49, 2.43, 2.35, 2.28, 2.23],
    "xL":  [0.45, 0.95, 1.20, 1.58, 1.50, 1.44, 1.40, 1.38, 1.38, 1.46, 1.68, 2.18, 2.43, 2.43, 2.43, 2.43,
            2.38, 2.13, 1.93, 1.86, 1.90, 1.83, 1.83, 1.78, 1.73, 1.58, 1.43, 1.33],
    # (the lid's edge P1 / P2 level with the valley: no step anywhere on the top, so the smooth shading has nothing to catch)
    "ye":  [1.16, 1.28, 1.46, 1.80, 1.98, 2.12, 2.22, 2.32, 2.42, 2.54, 2.66, 2.80, 2.70, 2.70, 2.70, 2.70,
            2.80, 2.95, 2.96, 2.96, 2.92, 2.62, 2.52, 2.49, 2.43, 2.35, 2.28, 2.23],
    # (the tail's centre line nearly level under the wing's blade, 6.5 .. 7.15, then falling to the Kamm edge)
    "yT":  [1.20, 1.36, 1.58, 1.70, 1.88, 2.02, 2.12, 2.22, 2.32, 2.44, 2.56, 2.66, 2.66, 2.66, 2.66, 2.66,
            2.78, 2.90, 2.92, 2.92, 2.90, 2.72, 2.68, 2.64, 2.58, 2.49, 2.41, 2.36],
    "gd":  [0.0] * 28,      # (no shut lines on the bonnet: round 6)
    # (round 9: where the lid's middle point P3 sits between the lid's edge and the centre line, as a share of their height
    # difference: 0.7 a crowned lid; 0.5 a straight plane, so a centre line higher than the edge is a spine)
    "pk":  [0.7] * 28,
}
N_KF, N_FW, N_WH, N_HB, N_BV, N_VT = 2, 3, 4, 4, 4, 4   # segments per piece of a half-section (+ the 2 of the notch: 24)
NS = 13                   # the end caps' centre line: segments
assert N_WH + N_HB + N_BV + 1 == NS
NOTCH = N_KF + N_FW + N_WH + N_HB + N_BV   # the section index of the notch's first lip (V1); V2 its bottom, V3 the other lip
GROOVE_GAP = 0.055                         # the shut line's half opening (0.11 wide)
SHUT = 0.11                                # every shut line's width and depth (round 4: 0.09 barely read in Roblox's sun)
NOTCH_END = (-3.28, -3.17)                 # the bonnet's side shut lines: full depth to the first station, none from the
                                           # second; the rear shut line (z -3.22, SHUT wide) cuts the taper between away,
                                           # so the grooves end in each other (a taper past it read as a dark fin)


NOTCH_RAMP = (-4.40, 0.04)                 # from here back the side lines ease to this depth at NOTCH_END[0]: a full
                                           # V opening into the rear line read from the seat as a dark fin


def notch_depth(z, v):
    """The bonnet side shut line's depth at station z: none since round 6 (a taut skin: no drawn panel lines)."""
    return 0.0


CREASES = (N_KF, N_KF + N_FW, N_KF + N_FW + N_WH + N_HB)
# (round 6: the only hard creases all along are the floor's edge, the sill undercut (W: the paint / black line) and the
# crest (B): a sharp ridge over the front fender into the windscreen pillar's foot, then the beltline under the side glass
# and the haunch's line to the tail; the shoulder (H) and the top are smooth)

TAIL_LEAN = 0.30
TAIL_LEAN_Z = (7.2, 1.1)   # where the lean starts along z, and over how long it comes in (brought in over 0.6 it squeezed
                           # the side's last stations and dented the tail's bottom corners)
NOSE_SWEEP, TAIL_SWEEP = 0.030, 0.035   # plan view: the ends' sides swept back / forward by this x the half-width squared
TAIL_SWEEP_Z = (6.4, 1.9)               # where the tail's sweep starts along z, and over how long it comes in (0.05 over 1.5
                                        # squeezed the haunches' last stations: a kink in their highlight)


STATIONS = np.r_[[-8.35, -8.29, -8.20, -8.08, -7.93, -7.74, -7.50, -7.20, -6.85, -6.45, -6.00, -5.50, -4.95, -4.40,
                  -3.85, -3.28, -3.17, -2.75, -2.10, -1.00, 0.60, 2.35, 3.00, 3.60, 4.20, 4.80, 5.40,
                  5.85, 6.20, 6.50, 6.80, 7.10, 7.38, 7.62, 7.88, 8.07, 8.20, 8.29, 8.35]]


# ================================================================ ROUND 9: FRONT OPTIONS (files only, for the user to pick)
# The user, of the uploaded car (round 8) in Roblox: "left is okay, not a big fan of the front". Three fronts, each changing
# only the car ahead of the windscreen's feet: a front option is its own feature-line table for the front (FRONTS[k]
# ["table"], its own z knots) blended into the round-8 table between FRONT_BLEND's two z (behind the second, the round-8
# body exactly), its own loft stations ahead of z -2.75, extra hard creases there, its own plan sweep and nose lean, its own
# lights, intake and splitter. FRONT None = the round-8 front.
FRONT = None
FRONTS = {}
FRONT_BLEND = (-3.45, -2.80)


def body_curves():
    """The body's feature-line curves: the round-8 table's, or a front option's blended into them."""
    C0 = curves(BODY)
    fo = FRONTS.get(FRONT)
    if not fo or "table" not in fo:      # (round 10's front draws its own sections: FRONTS["R10"]["sections"])
        return C0
    if fo.get("interp") == "linear":
        # (a faceted front: every feature line straight between the table's knots, so the faces between them are flat
        # and meet at the knots in crisp edges)
        T = fo["table"]
        CF = {k: (lambda zs, ys: (lambda z: np.interp(np.asarray(z, float), zs, ys)))(np.asarray(T["z"], float),
                                                                                   np.asarray(v, float))
              for k, v in T.items() if k != "z"}
    else:
        CF = curves(fo["table"])
    z0, z1 = fo.get("blend", FRONT_BLEND)

    def mix(fa, fb):
        def f(z):
            w = smooth01((np.asarray(z, float) - z0) / (z1 - z0))
            return (1.0 - w) * fa(z) + w * fb(z)
        return f
    out = {k: (mix(CF[k], C0[k]) if k in CF else C0[k]) for k in C0}
    # (the option's own keys: behind the blend "ri" becomes round 8's rd, the others nothing)
    zero = lambda z: np.zeros_like(np.asarray(z, float))
    for k in CF:
        if k not in C0:
            out[k] = mix(CF[k], C0["rd"] if k == "ri" else zero)
    return out


def body_stations():
    fo = FRONTS.get(FRONT)
    if not fo or "stations" not in fo:
        return STATIONS
    return np.r_[np.asarray(fo["stations"], float), STATIONS[STATIONS > -2.76]]


def section(z, C):
    """A half-section of straight facets (24 points, the indices CREASES name the hard creases)."""
    v = {k: float(f(z)) for k, f in C.items()}
    K, F = np.array((0.0, v["yK"])), np.array((v["xF"], v["yK"]))
    W, H = np.array((v["xW"], v["yW"])), np.array((v["xH"], v["yH"]))
    B, V = np.array((v["xB"], v["yB"])), np.array((v["xV"], v["yV"]))
    pts = [K] + list(lin(K, F, N_KF)) + list(lin(F, W, N_FW)) + list(lin(W, H, N_WH))
    # the crown: a narrow flat top between two creases (B0 outside, B1 inside), the facets running straight to them
    B0 = B + (min(v["b0"], max(H[0] - B[0] - 0.04, 0.03)), -v["rd"])   # (round 6: the crest a ridge, its flanks rd down)
    # (the inner crease kept clear of the valley, continuously: a switch between two rules made neighbouring sections jump
    # and the facets between them fold through each other)
    lo, hi = V[0] + 0.06, B[0] - 0.03
    # (round 9: "ri" the inner flank's own drop (a front option's; negative: the crown's inner edge above the crest point,
    # so the crown is one plane falling outward)
    B1 = np.array((min(max(B[0] - v["b1"], lo), hi) if lo <= hi else 0.5 * (V[0] + B[0]), B[1] - v.get("ri", v["rd"])))
    # (round 9, a front option's "shelf" (sh 0 .. 1): the crest a narrow ridge standing on a level shelf each side: outside
    # it the shelf runs out to "so" inside the shoulder line, then the shoulder falls; inside it the shelf runs in to the
    # wall's top, "wt" out from the valley, then the wall falls to the valley)
    s = float(v.get("sh", 0.0))
    outer = list(lin(H, B0, N_HB - 1))            # (the shoulder facet's two points, B0)
    wall_top = None
    if s > 0:
        h2 = np.array((max(H[0] - v["so"], B0[0] + 0.01), B0[1]))
        outer[0] = (1 - s) * outer[0] + s * (0.5 * (H + h2))
        outer[1] = (1 - s) * outer[1] + s * h2
        wall_top = np.array((min(V[0] + v["wt"], B1[0] - 0.01), B1[1]))
    pts += outer + [B]
    # the valley as a notch: lips GROOVE_GAP up the inner facet and along the gutter (never past the facets' other points:
    # on a short facet a lip beyond them folded the surface), its bottom gd deep into the body
    xL, ye, yT = v["xL"], v["ye"], v["yT"]
    P1, P2 = np.array((xL + 0.02, v["yV"])), np.array((xL - 0.02, ye))
    dV = unit(*(V - (B1 if wall_top is None else (1 - s) * B1 + s * wall_top)))   # the facet's direction arriving at V
    u2 = np.array((-1.0, 0.0))
    t = dV + u2
    t /= max(np.linalg.norm(t), 1e-9)
    inward = np.array((-t[1], t[0]))              # (the ring runs anticlockwise: the body lies on its left, at a ridge too)
    V1 = V - dV * min(GROOVE_GAP, 0.4 * np.linalg.norm(V - B1))
    V3 = V + u2 * min(GROOVE_GAP, 0.4 * max(V[0] - P1[0], 0.0))
    V2 = V + inward * max(notch_depth(z, v), 0.0005)
    bv = [B1] + list(lin(B1, V1, N_BV - 1))       # (B1, the facet's points, V1)
    if wall_top is not None:
        bv[1] = (1 - s) * bv[1] + s * wall_top
        bv[2] = (1 - s) * bv[2] + s * (0.5 * (wall_top + V1))
    pts += bv[:-1] + [V1, V2, V3]
    # the gutter's floor in to the lid's edge, the edge stepping up to ye, the lid / bonnet over to the centre
    P3 = np.array((0.5 * (xL - 0.02), ye + v["pk"] * (yT - ye)))
    pts += [P1, P2, P3, np.array((0.0, yT))]
    return np.array(pts)


def cdt_cap(ring, centre, step, y_line=None, line_ends=None):
    """A flat end cap: the outline ring (K .. T round the half section, (x, y)) and the centre line (centre: points on x = 0
    strictly between K and T, bottom to top) filled by a constrained Delaunay triangulation with interior points on a grid
    `step` apart, and (y_line) a level line of points held as edges across it (a clean edge where the cap's colour
    changes). Returns the interior points and the triangles, indexed into ring + centre (top to bottom) + interior."""
    from mathutils.geometry import delaunay_2d_cdt
    loop2 = np.vstack([ring, centre[::-1]])          # anticlockwise in (x, y): the floor, up the side, the top, down the centre
    a, ab = loop2, np.roll(loop2, -1, 0) - loop2
    lo, hi = loop2.min(0), loop2.max(0)
    gx, gy = np.meshgrid(np.arange(lo[0] + step / 2, hi[0], step), np.arange(lo[1] + step / 2, hi[1], step))
    pts = np.c_[gx.ravel(), gy.ravel()]

    def inside_of(q):
        res = np.zeros(len(q), bool)
        for p0, d in zip(a, ab):
            if abs(d[1]) < 1e-12:
                continue
            cross = (p0[1] > q[:, 1]) != (p0[1] + d[1] > q[:, 1])
            res ^= cross & (q[:, 0] < p0[0] + (q[:, 1] - p0[1]) * d[0] / d[1])
        return res

    def dist_of(q):
        t = np.clip(((q[:, None, :] - a[None]) * ab[None]).sum(2) / np.maximum((ab ** 2).sum(1), 1e-12)[None], 0.0, 1.0)
        return np.linalg.norm(q[:, None, :] - (a[None] + t[..., None] * ab[None]), axis=2).min(1)
    keep = inside_of(pts) & (dist_of(pts) > 0.6 * step)
    edges = []
    if callable(y_line):
        # (round 10: the colour line follows the leading edge: y_line(x); it starts on the centre line's vertex at its
        # height (loop index line_ends[0]) and ends on the outline's vertex line_ends[1], so it is held edge to edge)
        keep &= np.abs(pts[:, 1] - y_line(pts[:, 0])) > 0.5 * step
        x_end = loop2[line_ends[1]][0]
        xs = np.linspace(0.0, x_end, max(int(round(x_end / (step * 0.8))), 2) + 1)[1:-1]
        line = np.c_[xs, y_line(xs)]
        pts = np.vstack([line, pts[keep]])
        n0 = len(loop2)
        edges = [(line_ends[0], n0)] + [(n0 + i, n0 + i + 1) for i in range(len(line) - 1)] + \
                [(n0 + len(line) - 1, line_ends[1])]
    elif y_line is not None:
        keep &= np.abs(pts[:, 1] - y_line) > 0.5 * step
        line = np.c_[np.arange(0.02, hi[0], step * 0.8), np.full(len(np.arange(0.02, hi[0], step * 0.8)), y_line)]
        line = line[inside_of(line) & (dist_of(line) > 0.02)]
        pts = np.vstack([line, pts[keep]])
        n0 = len(loop2)
        edges = [(n0 + i, n0 + i + 1) for i in range(len(line) - 1)]
    else:
        pts = pts[keep]
    vin = [Vector(p) for p in np.vstack([loop2, pts])]
    ov, _, of, orig, _, _ = delaunay_2d_cdt(vin, edges, [list(range(len(loop2)))], 1, 1e-7)
    assert all(len(o) for o in orig), "the cap's triangulation added vertices"
    CAP_LINE[:] = edges if callable(y_line) else []      # (round 10: the colour line's edges, for its hard edge)
    return pts, [[orig[j][0] for j in f] for f in of]


CAP_LINE = []     # the nose cap's colour line as index pairs (cdt_cap's own numbering), then as vertex pairs (half_loft)
NOSE_LINE = []    # the nose face's colour line as vertex pairs of the half loft


CAP_STEP = 0.25   # the end caps' interior points' spacing


def half_loft(S, zs):
    """A closed half body (x >= 0) from half-sections S (ns, K, 2) at stations zs (ascending: the nose first): the loft,
    each end closed by a flat triangulated cap (the plan sweeps and the tail's lean curve them later) and the centre-plane
    cap at x = 0. (Bulged Coons patches closed the ends before: a patch needs two corners on the outline besides the centre
    line's, and the outline is smooth all round, so its grid folded at them: lumps under the bonnet's leading edge.)"""
    ns, K, _ = S.shape
    co = np.zeros((ns, K, 3))
    co[:, :, 0], co[:, :, 1] = S[:, :, 0], S[:, :, 1]
    co[:, :, 2] = np.asarray(zs)[:, None]
    grid = np.arange(ns * K).reshape(ns, K)
    co = co.reshape(-1, 3)
    quads = list(quads_to_tris(grid))
    verts = list(co)
    centre_ids, caps = {}, {}
    for end, i in (("nose", 0), ("tail", ns - 1)):
        ids = grid[i]
        y0, y1, ze = co[ids[0]][1], co[ids[-1]][1], co[ids[0]][2]
        cen = [np.array((0.0, y0 + (y1 - y0) * t, ze)) for t in np.linspace(0, 1, NS + 1)[1:-1]]
        fo = FRONTS.get(FRONT) or {}
        dark, ends = (NOSE_DARK if end == "nose" else TAIL_VALANCE), None
        # (round 10: the lines that meet at the prow's point give the nose's outline one point there, not ten)
        ring = co[ids][:, :2]
        kept = [0] + [j for j in range(1, len(ids)) if np.linalg.norm(ring[j] - ring[j - 1]) > 1e-7]
        if end == "nose" and fo.get("dark_line"):
            # (round 10: the nose's colour line runs under the leading edge, from the centre line to the outline's point
            # fo["dark_end"]: held as edges all the way)
            dark = fo["dark_line"]
            yd = float(dark(0.0))
            k = int(np.argmin([abs(c[1] - yd) for c in cen]))
            cen[k] = np.array((0.0, yd, ze))
            # (the cap's loop: the outline, then the centre line downward)
            # (the outline's point it ends on, or the kept one standing where that one stands)
            j_end = next(j for j in kept if np.linalg.norm(ring[j] - ring[fo["dark_end"]]) <= 1e-7)
            ends = (len(kept) + (len(cen) - 1 - k), kept.index(j_end))
        elif end == "nose" and FRONT and y0 < NOSE_DARK < y1:
            # (round 9: a front option's nose: a centre point on the colour line, so the dark meets the paint level
            # across the centre, not in a notch)
            k = int(np.argmin([abs(c[1] - NOSE_DARK) for c in cen]))
            cen[k] = np.array((0.0, NOSE_DARK, ze))
        cid = list(range(len(verts), len(verts) + len(cen))); verts += cen
        inner, tris = cdt_cap(ring[kept], np.array(cen)[:, :2], CAP_STEP, dark, ends)
        iid = list(range(len(verts), len(verts) + len(inner))); verts += [np.array((x, y, ze)) for x, y in inner]
        look = [ids[j] for j in kept] + cid[::-1] + iid
        if end == "nose":
            NOSE_LINE[:] = [(look[a], look[b]) for a, b in CAP_LINE]
        t = [[look[k] for k in tri] for tri in tris]          # (anticlockwise in (x, y): facing +z, the tail's way out)
        caps[end] = t if end == "tail" else [r[::-1] for r in t]
        centre_ids[end] = [ids[0]] + cid + [ids[-1]]
    verts = np.array(verts)
    tv, src = tri_split(verts, np.array(quads))
    loop = list(grid[:, 0]) + centre_ids["tail"][1:] + list(grid[::-1, K - 1])[1:] + centre_ids["nose"][::-1][1:-1]
    cap = cap_polygon(verts, loop)
    part = Part(verts, np.vstack([tv, np.array(caps["nose"] + caps["tail"], np.int64).reshape(-1, 3), cap]), PAINT)
    # where each triangle came from: ("loft", column, row) for the loft, ("nose") / ("tail") for an end cap, ("centre", -1)
    # for the centre-plane cap
    part.origin = [("loft", q % (K - 1), q // (K - 1)) for q in src] + [("nose", 99, 0)] * len(caps["nose"]) + \
                  [("tail", 99, 0)] * len(caps["tail"]) + [("centre", -1, 0)] * len(cap)
    return part, grid


def prow_dz(x, fo):
    """The nose's plan sweep at half-width x (how far back it sets the sides): k2 x squared, plus (a front option's prow)
    k1 times a rounded hinge: nothing over the tip's flat front (|x| under "tip_flat"), then straight back at k1, the hinge
    rounded over "tip_round" (round 9's prow: a short upright face at the point, not a spike)."""
    k2, k1 = fo.get("sweep", (NOSE_SWEEP, 0.0))[:2]
    c, e = fo.get("tip_flat", 0.0), fo.get("tip_round", 0.0)
    u = np.maximum(np.abs(np.asarray(x, float)) - c, 0.0)
    return k2 * np.asarray(x, float) ** 2 + k1 * (np.sqrt(u * u + e * e) - e)


def body_shell():
    """The closed half body before any cut, its underside dark, the valley crease marked hard."""
    C = body_curves()
    stations = body_stations()
    fo = FRONTS.get(FRONT) or {}
    # (round 10: the front draws its own half-sections, fo["sections"](z, round 8's curves))
    S = np.array([fo["sections"](z, C) if "sections" in fo else section(z, C) for z in stations])
    part, grid = half_loft(S, stations)
    # the feature lines are hard creases all along the car (where two facets lie flat the crease does not show)
    sharp = [(grid[i, c], grid[i + 1, c]) for i in range(len(stations) - 1) for c in CREASES]
    # (round 9: a front option's own creases, ahead of its end only)
    sharp += [(grid[i, c], grid[i + 1, c]) for i in range(len(stations) - 1) if stations[i + 1] <= fo.get("crease_end", -9)
              for c in fo.get("creases", ())]
    # (round 10: each crease with its own end, {column: the last station's z}; the nose face's outline all round)
    for c, z_end in fo.get("creases_to", {}).items():
        sharp += [(grid[i, c], grid[i + 1, c]) for i in range(len(stations) - 1) if stations[i + 1] <= z_end + 1e-9]
    if fo.get("rim"):
        # (where several of the outline's points stand in one place (the prow's point, the nose face's corners), every
        # copy's edge to the next place is the outline's)
        K_ = grid.shape[1]
        place = [0]
        for c in range(1, K_):
            place.append(place[-1] + (np.linalg.norm(S[0, c] - S[0, c - 1]) > 1e-7))
        sharp += [(grid[0, a], grid[0, b]) for a in range(K_) for b in range(K_) if place[b] == place[a] + 1]
        # (the lines that meet at the prow's point share one vertex there after the weld: whichever of its copies an
        # edge to a crease's next point started from, it is that crease)
        # (so too where the crest and the shoulder's top edge leave the nose face's corner together)
        for c in list(CREASES) + list(fo.get("creases_to", {})):
            sharp += [(grid[0, cc], grid[1, c]) for cc in range(grid.shape[1]) if np.linalg.norm(S[0, cc] - S[0, c]) < 1e-7]
    if fo.get("dark_line"):
        sharp += list(NOSE_LINE)
    GRID[:] = [grid, np.asarray(stations, float)]
    # (a faceted front's crisp edges across the car: at these stations, from the shoulder over the top to the centre line,
    # or over the section columns "kink_cols" names)
    c0, c1 = fo.get("kink_cols", (N_KF + N_FW + N_WH, grid.shape[1] - 1))
    for zk in fo.get("kinks", ()):
        i = int(np.argmin(np.abs(stations - zk)))
        sharp += [(grid[i, c], grid[i, c + 1]) for c in range(c0, c1)]
    co = part.co
    if fo.get("stem"):
        # (the nose cap's centre line, bottom to top: the prow's upright stem)
        ids = np.where((np.abs(co[:, 0]) < 1e-9) & (np.abs(co[:, 2] - stations[0]) < 1e-9))[0]
        ids = ids[np.argsort(co[ids, 1])]
        sharp += list(zip(ids[:-1], ids[1:]))
    part.sharp = np.array(sharp, np.int64).reshape(-1, 2)
    # plan view: the nose's sides swept back from its centre (the bonnet's leading edge leads), the tail's sides forward
    k2, k1, zs, zl = fo.get("sweep", (NOSE_SWEEP, 0.0, 6.6, 1.7))
    # (round 10: "sweep_linear": the stations fan evenly from the leading edge's own sweep at the point to square across
    # at zs, so every line drawn straight in space stays straight)
    w = np.clip((-co[:, 2] - zs) / zl, 0.0, 1.0) if fo.get("sweep_linear") else smooth01((-co[:, 2] - zs) / zl)
    # (round 9: lean first, on the unswept stations: the nose's face under its top edge set back toward its foot)
    if "lean" in fo:
        L, y_top, y_h, z0, z_len = fo["lean"]
        if callable(y_top):                    # (round 10: under a leading edge that climbs outward)
            y_top = y_top(co[:, 0])
        t = np.clip((co[:, 2] - z0) / z_len, 0.0, 1.0)
        d = L * (1.0 - t) ** 2 * smooth01((y_top - co[:, 1]) / y_h)
        if fo.get("lean_cols") is not None:
            # (round 10: behind the nose face only the dark underbody tucks back (the points under the sill line): the
            # painted cheek above the line stays one flat face)
            keep = np.zeros(len(co), bool)
            keep[grid[1:, fo["lean_cols"]:].ravel()] = True
            d[keep] = 0.0
        co[:, 2] += d
    co[:, 2] += w * prow_dz(co[:, 0], fo)
    if fo.get("nose_lines"):
        # (round 9: the nose's edges as built, for the light line to sit on: the prow's leading edge (the tip station's top
        # outline, the centre line out to the fender's outer top edge B0), the cap's outer corner down to the shoulder line
        # H, and H's line back along the nose's side)
        iH = N_KF + N_FW + N_WH
        POINTS["nose_lines"] = {
            "edge": [co[grid[0, c]].copy() for c in range(grid.shape[1] - 1, iH + 2, -1)],
            "corner": [co[grid[0, c]].copy() for c in (iH + 2, iH + 1, iH)],
            "H": [co[grid[i, iH]].copy() for i in range(len(stations)) if stations[i] <= -7.5],
        }
    w = smooth01((co[:, 2] - TAIL_SWEEP_Z[0]) / TAIL_SWEEP_Z[1])
    co[:, 2] -= TAIL_SWEEP * w * co[:, 0] ** 2
    # the tail face leans forward toward its foot (a lighter tail, the diffuser tucked under)
    w = smooth01((co[:, 2] - TAIL_LEAN_Z[0]) / TAIL_LEAN_Z[1])
    co[:, 2] -= TAIL_LEAN * w * smooth01((2.10 - co[:, 1]) / 1.70)   # (a smooth step in y: a clipped ramp creased the shoulder)
    # the dark lower body (the Roadsters'): the floor and the chamfer up to the paint line W all along; the nose's foot under
    # the intake and the tail's valance; the bonnet's shut lines; the rear lid's gutters and its stepped edge
    dep = np.array([notch_depth(z, {k: float(f(z)) for k, f in C.items()}) for z in stations])
    gd = np.minimum(dep[:-1], dep[1:])     # (the notch's faces dark only where it is open at both ends of the strip)
    ymax = co[part.tv][:, :, 1].max(1)     # (the caps hold a level line of vertices where their colour changes)
    cen = co[part.tv].mean(1)
    line = fo.get("dark_line")             # (round 10: the nose's colour line follows the leading edge)
    nose_dark = (cen[:, 1] < line(cen[:, 0])) if line else (ymax <= NOSE_DARK + 1e-6)
    # (the rear lid's stepped edge is paint: dark, it read as a gash across the haunch)
    dark = [(w == "loft" and (k < N_KF + N_FW or (k in (NOTCH, NOTCH + 1) and gd[i] > 0.008)))
            or (w == "nose" and nd) or (w == "tail" and y <= TAIL_VALANCE + 1e-6)
            for (w, k, i), y, nd in zip(part.origin, ymax, nose_dark)]
    part.mi[np.array(dark)] = TRIM
    GRID.append(co[grid].copy())           # (the grid's points as built: the designed creases' own lines)
    return outward(weld(part))


# ---------------------------------------------------------------- wheels and arches

WHEEL_R = 1.35
WHEEL_X = 2.83
AXLE_F, AXLE_R = -4.90, 5.00
TYRE_HW = (0.9 * WHEEL_R / 1.3 / 2, 1.1 * WHEEL_R / 1.3 / 2)  # the Roadster's tyre widths scaled to r: front, rear halves
STEER = 32.0      # degrees either way (the rig: 30.9 at full lock, plus Ackermann)
RISE = 0.12       # suspension rise the arches are cut for
CLEAR = 0.15      # clearance round the swept tyre


def hull2d(p):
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


def swept_wheel(centre, hw, steer, mi, x_out=4.8, n_ring=20):
    """The wheel well cutter: the tyre (radius WHEEL_R + CLEAR, half-width hw + CLEAR, axle along x) swept through the
    steering angles +-steer about the vertical and up RISE, plus a straight exit out to x_out. Each horizontal slice is the
    convex hull of the slice's rectangles at every angle, as the polygon of its support lines in n_ring directions (it holds
    the hull, corners included). The lower part goes straight down below the floor. One clean closed cutter."""
    cx, cy, cz = centre
    r, w = WHEEL_R + CLEAR, hw + CLEAR
    angles = np.linspace(-steer, steer, 17) if steer else [0.0]
    y_floor = 0.30
    ys = np.r_[[-0.4], np.linspace(y_floor, cy, 5)[:-1], np.linspace(cy, cy + RISE, 3)[:-1],
               cy + RISE + r * np.sin(np.linspace(0, math.pi / 2, 7))[:-1], [cy + RISE + r - 0.004]]
    phis = np.linspace(0, 2 * math.pi, n_ring, endpoint=False)
    U = np.c_[np.cos(phis), np.sin(phis)]
    rings = []
    for y in ys:
        yy = max(y, y_floor)
        if yy < cy:
            L = math.sqrt(max(r * r - (cy - yy) ** 2, 0.0))
        elif yy <= cy + RISE:
            L = r
        else:
            L = math.sqrt(max(r * r - (yy - cy - RISE) ** 2, 0.0004))
        pts = [(x_out - cx, -L), (x_out - cx, L)]
        for a in angles:
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            for u, v in ((-w, -L), (w, -L), (w, L), (-w, L)):
                pts.append((u * ca - v * sa, u * sa + v * ca))
        hull = hull2d(np.array(pts))
        s = (hull @ U.T).max(0)
        ring = []
        for k in range(n_ring):
            k1 = (k + 1) % n_ring
            p = np.linalg.solve(np.array([U[k], U[k1]]), np.array([s[k], s[k1]]))
            ring.append((cx + p[0], y, cz + p[1]))
        rings.append(ring)
    return loft_closed(rings, mi)


# ---------------------------------------------------------------- the flank cove

# The cove: a scoop carved along each flank between the wheels, under the shoulder crease, above the black sill. Its back
# wall is upright and crisp; a band along the wall's foot glows (facing out: a camera at car height sees it, round 2's
# upward-facing ledge only showed from above). Per station: the floor's height, the ceiling's, the back wall's x.
COVE = {  # a teardrop in side view: tall behind the front wheel, its floor rising and its roof falling to a point at the rear
    "z":    [-2.95, -2.70, -2.20, -1.40, -0.40, 0.60, 1.60, 2.40, 2.95, 3.30, 3.55],
    "ylo":  [1.14, 1.13, 1.12, 1.12, 1.13, 1.15, 1.20, 1.28, 1.38, 1.52, 1.68],
    "yhi":  [2.24, 2.24, 2.24, 2.24, 2.24, 2.22, 2.20, 2.14, 2.04, 1.92, 1.78],
    "xd":   [2.80, 2.78, 2.76, 2.76, 2.78, 2.80, 2.84, 2.92, 3.02, 3.14, 3.30],
}
COVE_GLOW = 0.15   # the lit band's height at the wall's foot


def cove_cutter():
    C = curves(COVE)
    zs = np.r_[np.linspace(-2.95, -2.55, 3), np.linspace(-2.25, 3.05, 9), [3.30, 3.55]]
    rings = []
    for z in zs:
        ylo, yhi, xd = float(C["ylo"](z)), float(C["yhi"](z)), float(C["xd"](z))
        far, g = 4.6, min(COVE_GLOW, 0.4 * (yhi - ylo))
        # the floor in from outside to a sharp corner, the wall straight up (its foot the lit band), a small chamfer into the
        # ceiling under the shoulder, the ceiling out
        sec = [(far, ylo), (xd, ylo), (xd, ylo + g), (xd + 0.025, yhi - 0.08), (xd + 0.09, yhi), (far, yhi)]
        # the front end (the fender's trailing edge) rakes back toward the bottom
        lean = 0.32 * float(smooth01((-2.2 - z) / 0.75))
        rings.append([(x, y, z + lean * float(np.clip((2.42 - y) / 1.46, 0, 1))) for x, y in sec])
    p = loft_closed(rings, PAINT)
    # the lit band: the wall's faces (the cutter's, looking -x into the body) at its foot
    c = p.co[p.tv].mean(1)
    n = np.cross(p.co[p.tv[:, 1]] - p.co[p.tv[:, 0]], p.co[p.tv[:, 2]] - p.co[p.tv[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    ylo = C["ylo"](c[:, 2])
    p.mi[(c[:, 1] < ylo + COVE_GLOW + 0.005) & (n[:, 0] < -0.9)] = ACCENT
    return p


# ---------------------------------------------------------------- the greenhouse (a closed coupe's glass and frame) and cabin

# The Roadsters' greenhouse: a raked windscreen in a body-colour frame, side windows (the door's window, the B-pillar, the
# rear quarter), a dark glass roof between body-colour rails, a fastback down onto the deck. One glass skin (lofted along z;
# its sections run from the base on the body up the side to the roof's edge and over the roof) with frame strips laid on it.
GH = {  # the glass's base half-width on the body, the roof edge's half-width
    # ROUND 6: one dark teardrop canopy from the windscreen's feet (on the fender crowns' inner edges, z -2.80) to the
    # fastback's foot on the tail's dome (z 6.20): no B-pillar, no body-colour sails, dark rails
    "z":  [-2.80, -2.35, -1.80, -1.15, -0.55, 0.05, 0.70, 1.40, 2.40, 3.10, 3.80, 4.50, 5.20, 6.20],
    "xb": [2.42, 2.55, 2.66, 2.72, 2.72, 2.72, 2.72, 2.72, 2.62, 2.50, 2.24, 2.12, 2.12, 2.05],
    "xe": [2.42, 2.30, 2.24, 2.21, 2.20, 2.20, 2.20, 2.18, 2.12, 1.98, 1.70, 1.45, 1.20, 0.85],
}
GH_Z = (-2.80, 0.05, 1.40, 2.40, 6.20)    # the windscreen's foot (cowl), the header, (a station), the roof's rear, the foot
# (round 4: the header 0.30 further back, so from the driver's eye it sits above the view's top edge (8 degrees down,
# 70-degree field): at z -0.25 its dark band crossed the top of the view)
GH_EDGE = 4.06                            # the roof edge's height (the rails)
GH_CROWN = ((0.05, 4.26), (0.70, 4.24), (1.40, 4.18), (2.40, 4.06))    # the roof's centre line: highest over the
                                                                        # windscreen's top, falling from there to the tail
GH_TUCK = 0.04
CABIN_FLOOR = 0.75
FRAME_W = 0.14   # the body-colour frame strips (A-pillars, rails, header, B-pillars; the Roadster's FRAME is 0.13)


def gh_base(surf, x, z):
    h = surf.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
    return (h[0].y if h[0] is not None else 2.7) - GH_TUCK


def gh_grid(surf):
    """The glass skin's points: (stations, 9, 3), each section from the left base over the roof to the right base. The
    windscreen and the fastback are planar ramps from the base line up to the roof."""
    C = curves(GH)
    zc, zh, _, zr, ze = GH_Z
    cz, cy = zip(*GH_CROWN)
    rows = []
    for z in GH["z"]:
        xb, xe = float(C["xb"](z)), float(C["xe"](z))
        yb = gh_base(surf, xb, z)
        ycr = float(np.interp(z, cz, cy))
        # the roof-level heights of the roof's edge, the roof's side and its centre; the windscreen and the fastback ramp
        # each of them down to the body's top at its own x at the ramp's foot (the cowl, the rear lid), so both feet hug
        # the body's cross-section
        # (round 6: the ramps are curves, not straight: the windscreen leaves the cowl steeper and rolls level into the roof
        # (no corner at the header); the fastback leaves the roof gently, falls, and meets the tail's dome at its slope)
        h01 = lambda s: -2 * s ** 3 + 3 * s ** 2
        h10 = lambda s: s ** 3 - 2 * s ** 2 + s
        h11 = lambda s: s ** 3 - s ** 2
        if z <= zh:
            v = (z - zc) / (zh - zc)
            t, zf = h01(v) + 0.6 * h10(v), zc         # (leaves the fender ridge / the valley bonnet at their own slope)
        elif z >= zr:
            u = (z - zr) / (ze - zr)
            t, zf = 1.0 - (h01(u) + 0.38 * h10(u) + 0.58 * h11(u)), ze
        else:
            t, zf = 1.0, None
        xs = (xe, 0.55 * xe, 0.0)
        top = (GH_EDGE, GH_EDGE + 0.7 * (ycr - GH_EDGE), ycr)
        ys = []
        for x, yt in zip(xs, top):
            y = yt if zf is None else gh_base(surf, x, zf) + t * (yt - gh_base(surf, x, zf))
            ys.append(max(y, gh_base(surf, x, z), yb if x == xe else -9.0))
        ye, yr, yc = ys
        right = [(xb, yb), (xb + 0.5 * (xe - xb), yb + 0.5 * (ye - yb)), (xe, ye), (xs[1], yr)]
        sec = [(-x, y) for x, y in right] + [(0.0, yc)] + right[::-1]
        if z in (zc, ze):
            # (round 6: the canopy's two feet bow in plan, the windscreen's forward and the fastback's back at the centre,
            # so from above the canopy is a shield / teardrop, not a coffin with square ends)
            s, bow = (-1.0, GH_FOOT_BOW[0]) if z == zc else (1.0, GH_FOOT_BOW[1])
            pts = []
            for x, y in sec:
                zp = z + s * bow * (1.0 - min(abs(x) / xb, 1.0) ** 2)
                pts.append((x, gh_base(surf, x, zp), zp))
            rows.append(pts)
            continue
        rows.append([(x, y, z) for x, y in sec])
    return np.array(rows)


GH_FOOT_BOW = (0.30, 0.25)   # how far the canopy's front / rear foot reaches past its corners at the centre line


def gh_normals(G):
    """Outward normals at the grid's points (central differences; the degenerate base rows borrow their neighbour's)."""
    n_st, n_s, _ = G.shape
    N = np.zeros_like(G)
    for i in range(n_st):
        for j in range(n_s):
            dz = G[min(i + 1, n_st - 1), j] - G[max(i - 1, 0), j]
            ds = G[i, min(j + 1, n_s - 1)] - G[i, max(j - 1, 0)]
            n = np.cross(ds, dz)
            if np.linalg.norm(n) < 1e-6:
                ii = 1 if i == 0 else n_st - 2 if i == n_st - 1 else i
                dz = G[min(ii + 1, n_st - 1), j] - G[max(ii - 1, 0), j]
                ds = G[ii, min(j + 1, n_s - 1)] - G[ii, max(j - 1, 0)]
                n = np.cross(ds, dz)
            n /= max(np.linalg.norm(n), 1e-9)
            if (n * (G[i, j] - (0.0, 2.9, G[i, j][2]))).sum() < 0:
                n = -n
            N[i, j] = n
    return N


def glass_house(surf):
    """The glass skin; behind the B-pillar its sides are the body's (solid sails beside the rear glass, as the Roadsters')."""
    G = gh_grid(surf)
    n_st, n_s = G.shape[:2]
    grid = np.arange(n_st * n_s).reshape(n_st, n_s)
    tv, src = tri_split(G.reshape(-1, 3), quads_to_tris(grid))
    i_b = GH["z"].index(GH_Z[2])
    row, col = src // (n_s - 1), src % (n_s - 1)
    # (round 6: all glass, the sides behind the doors too: one dark canopy)
    p = weld(Part(G.reshape(-1, 3), tv, np.full(len(tv), GLASS)))
    return orient_by(p, lambda c: np.array((0.0, 2.9, c[2]))), G


SAIL_FLOOR = 2.50   # the sails' bottoms: under the cabin tray's floor (2.55), so the union lands them on solid body


def sail_solids(surf, G):
    """The C-pillars behind the B-pillar: closed solids joined onto the body. Each section: A just under the haunch's crest
    at the glass's base (inside the rear wheel's swept tyre, which starts at x 2.11), B the skin's middle, C the roof's
    edge (under the rail), then straight down to the floor and back. The outer faces (A-B-C) are paint, the inner wall and
    the front end (seen through the door window) dark. At the fastback's foot the middle drops onto the deck, so the
    pillar runs down into it; the union leaves one clean line where its face leaves the crest."""
    i_b = GH["z"].index(GH_Z[2])
    rows = range(i_b, G.shape[0])
    secs = []
    for i in rows:
        z = float(G[i, 8][2])
        A = np.array((G[i, 8][0] - 0.03, G[i, 8][1] - 0.03, z))
        B, C = G[i, 7].copy(), G[i, 6].copy()
        if i == G.shape[0] - 1:
            B[1] = gh_base(surf, B[0], z) - 0.06
        bot = min(SAIL_FLOOR, B[1] - 0.10, C[1] - 0.10, A[1] - 0.10)
        D = np.array((C[0], bot, z))
        E = np.array((A[0] - 0.08, bot, z))
        secs.append([A, B, C, D, E])
    S = np.array(secs)                                  # (rows, 5, 3)
    k = S.shape[1]
    co = S.reshape(-1, 3)
    tv, mi = [], []
    side_mi = (PAINT, PAINT, TRIM, TRIM, PAINT)         # A-B, B-C outer; C-D inner wall; D-E floor; E-A buried
    for r in range(len(secs) - 1):
        for j in range(k):
            a, b = r * k + j, r * k + (j + 1) % k
            c, d = b + k, a + k
            tv += [(a, b, c), (a, c, d)]; mi += [side_mi[j]] * 2
    # the front end (behind the door window) and the foot: fans from B (at the foot B dips under the A-C chord, the one
    # reflex corner: a fan from A overlapped itself and the exact boolean then lost the whole body)
    order = (1, 2, 3, 4, 0)
    for r, m in ((0, TRIM), (len(secs) - 1, PAINT)):
        base = r * k
        for t in range(1, k - 1):
            tv.append((base + order[0], base + order[t], base + order[t + 1])); mi.append(m)
    right = outward(weld(Part(co, np.array(tv), np.array(mi))))
    return [right, outward(right.mirrored())]


def frame_strip(P, N, width, proud, sink, outer=PAINT, inner=TRIM, inner_from=0):
    """A closed bar laid along points P on a surface with normals N: `proud` over it, `sink` under it; the face toward the
    surface (the cabin side, seen from inside) is `inner` from segment `inner_from` on (before it `outer`), the others
    `outer`."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    T = np.gradient(P, axis=0)
    T /= np.maximum(np.linalg.norm(T, axis=1), 1e-9)[:, None]
    S = np.cross(N, T)
    S /= np.maximum(np.linalg.norm(S, axis=1), 1e-9)[:, None]
    rings = np.stack([P - S * width / 2 - N * sink, P + S * width / 2 - N * sink, P + S * width / 2 + N * proud,
                      P - S * width / 2 + N * proud], 1)
    k = len(P)
    g = np.arange(k * 4).reshape(k, 4)
    tv, mi = [], []
    for i in range(k - 1):
        for j in range(4):
            a, b, c, d = g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]
            tv += [(a, b, c), (a, c, d)]; mi += [inner if j == 0 and i >= inner_from else outer] * 2
    for i in (0, k - 1):
        tv += [(g[i, 0], g[i, 1], g[i, 2]), (g[i, 0], g[i, 2], g[i, 3])]; mi += [outer, outer]
    return outward(weld(Part(rings.reshape(-1, 3), tv, mi)))


def gh_frames(G):
    """The frame on the glass: the A-pillar + roof rail + C-pillar edge along each roof edge, the header over the windscreen's
    top, the B-pillars down the sides, all body colour with dark inner faces; the dark seal along the glass's base and across
    the cowl."""
    N = gh_normals(G)
    i_h, i_b = GH["z"].index(GH_Z[1]), GH["z"].index(GH_Z[2])
    out = []
    for j in (2, 6):                                                    # the roof edges, nose to tail
        # (the A-pillar's foot run on 0.20 down into the cowl, and its first segment's cabin face body colour: dark, the
        # face showed where the pillar left the cowl at a slant, a notch from the seat and in the front three-quarter)
        # (round 6: the rails end at the roof's rear: from behind, struts down the fastback; the fastback is one pane)
        i_r = GH["z"].index(GH_Z[3])
        P, Nj = G[:i_r + 1, j].copy(), N[:i_r + 1, j].copy()
        t0 = (P[1] - P[0]) / np.linalg.norm(P[1] - P[0])
        P = np.vstack([P[0] - t0 * 0.20, P])
        Nj = np.vstack([Nj[0], Nj])
        # (round 6: the rails are dark, part of the one dark canopy (the Roadster V2's way), never body colour)
        out.append(frame_strip(P, Nj, FRAME_W, 0.04, 0.05, TRIM, TRIM))
    out.append(frame_strip(G[i_h, 2:7], N[i_h, 2:7], FRAME_W + 0.02, 0.04, 0.05, TRIM, TRIM))   # the header
    # (no B-pillars since round 6: the side glass runs on unbroken from the windscreen to the fastback's foot)
    # (no seals along the glass's base: tucked under the body's top they showed only where it dipped between stations, a
    # ragged black line; the dark glass meets the light body cleanly, as on the Roadsters)
    return out


CABIN_Z = (-2.30, -0.95, 2.35)   # firewall, the dash's rear face, the rear bulkhead
DASH_TOP = 2.55                   # the dash's top (the brief's limit: 2.75 at z -1.0)
KNEE_TOP = 1.85                   # the footwell's roof under the dash


def gh_outline(z0, z1, inset, n=24):
    """The greenhouse's base in plan, `inset` inside it, from z0 to z1 (x, z), both sides."""
    C = curves(GH)
    right = [(max(float(C["xb"](z)) - inset, 0.03), z) for z in np.linspace(z0, z1, n)]
    left = [(-x, z) for x, z in right[::-1]]
    # (round 6: the ends bow like the canopy's feet: the rear end back, the front end forward, at the centre line)
    x0, x1 = right[0][0], right[-1][0]
    rear = [(x, z1 + GH_FOOT_BOW[1] * 0.9 * (1.0 - (x / x1) ** 2)) for x in np.linspace(x1, -x1, 9)[1:-1]]
    front = [(x, z0 - GH_FOOT_BOW[0] * 0.9 * (1.0 - (x / x0) ** 2)) for x in np.linspace(-x0, x0, 9)[1:-1]]
    return right + rear + left + front


def cabin_cutters(surf):
    """The cabin: the upper tub (seats) and the footwell under the dash, the glass's outline cut from the dash's top up,
    and shallow dark panels under the glass ahead of the dash and behind the bulkhead. The dash is the body's own block
    between the footwell's roof and the column's floor."""
    fw, dash, bulk = CABIN_Z
    upper = prism(rrect(-CABIN_HALF, CABIN_HALF, dash, bulk, 0.35, 3), CABIN_FLOOR, 2.60, "y", TRIM)
    foot = prism(rrect(-2.45, 2.45, fw, dash + 0.05, 0.30, 3), CABIN_FLOOR, KNEE_TOP, "y", TRIM)
    # under the glass from the firewall back, from the dash's top up (behind the bulkhead a dark tray: no paint shows through
    # the glass there); ahead of the firewall the windscreen's foot lies on the painted cowl
    # (to the fastback's foot: ended short of it, the tray's end wall stood under the rear glass, a dark box)
    # (round 6: from the windscreen's foot, not the firewall: the whole canopy lies over dark, so it reads as one dark
    # visor from outside; ahead of the firewall the dash's top runs on under the glass)
    # (finishing pass: from z -2.55, the dark tray shortened 0.2 ahead of the firewall: from the seat the valley bonnet,
    # not a dark tray, fills the view between dash and cowl)
    column = prism(gh_outline(-2.55, GH_Z[-1] - 0.03, COLUMN_INSET, 30), DASH_TOP, 6.0, "y", TRIM)
    # the centre screen: a recess in the dash's rear face
    screen = prism(rrect(-0.42, 0.42, 1.98, 2.42, 0.05, 2), dash - 0.07, dash + 0.30, "z", TRIM)
    return [column, upper, foot, screen]   # (the column first: a box cut before it leaves a closed void that broke later cuts)


# ---------------------------------------------------------------- openings in the nose and the tail (cut along z)

def surf_z(surf, x, y, front):
    """z of the body's front surface (front: the first one met from ahead) or of its tail surface at (x, y). The shell is
    the right half (x >= 0); the body is symmetric."""
    h = surf.ray_cast(Vector((abs(x), y, -20.0 if front else 20.0)), Vector((0, 0, 1 if front else -1)))
    assert h[0] is not None, ("no surface at", x, y, front)
    return h[0].z


def channel(surf, xs, yc, half_h, depth, front, back_mi, out=0.5, wall_mi=TRIM):
    """A cutter for a slim recessed light in the nose (front) or the tail: along the curve y = yc(x) at stations xs,
    half_h(x) either side of it, `depth` into the body from the surface at each station (along z). Its back face is
    back_mi, so the cut leaves the lens at the back of the channel; its walls wall_mi (dark Trim, or the light's own role
    so the whole slot glows and still reads from an angle)."""
    s = 1.0 if front else -1.0
    rings = []
    for x in xs:
        y, h = yc(x), half_h(x)
        z0 = surf_z(surf, x, y, front)
        zo, zi = z0 - s * out, z0 + s * depth
        rings.append([(x, y - h, zo), (x, y + h, zo), (x, y + h, zi), (x, y - h, zi)])
    R = np.array(rings)
    n = len(R)
    g = np.arange(n * 4).reshape(n, 4)
    wall = [TRIM, wall_mi, back_mi, wall_mi]  # outside, the top wall, the back (the lens), the bottom wall
    tv, mi = [], []
    for i in range(n - 1):
        for j in range(4):
            a, b, c, d = g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]
            tv += [(a, b, c), (a, c, d)]; mi += [wall[j]] * 2
    for i in (0, n - 1):
        tv += [(g[i, 0], g[i, 1], g[i, 2]), (g[i, 0], g[i, 2], g[i, 3])]; mi += [wall_mi, wall_mi]
    return outward(Part(R.reshape(-1, 3), tv, mi))


# the nose's light signature (the reference's orange face): two wide swept orange brows (Accent), each from beside the nose's
# centre up and out over its head lamp, and the lamp (a HeadLamp lens at the back of a pocket) under the brow's outer half
BROW_X = (0.26, 2.78)     # the right brow's inner and outer ends
LAMP_X = (1.62, 2.66)     # the right head lamp's


def brow_t(x):
    return (abs(x) - BROW_X[0]) / (BROW_X[1] - BROW_X[0])


def brow_y(x):
    """The brow's centre line: low beside the nose's centre, rising out over the lamp."""
    return 1.12 + 0.40 * max(brow_t(x), 0.0) ** 1.5


def brow_h(x):
    """The brow's half-height: 0.05 at its inner end, a bold 0.09 from its middle on (0.18 tall), narrowing at its outer end."""
    t = brow_t(x)
    return (0.05 + 0.04 * float(smooth01(t / 0.5))) * math.sqrt(1.0 - 0.75 * float(np.clip((t - 0.9) / 0.1, 0.0, 1.0)))


def lamp_t(x):
    return (x - LAMP_X[0]) / (LAMP_X[1] - LAMP_X[0])


def lamp_y(x):
    """The lamp's centre: its top 0.05 under the brow's lower edge, the lamp 0.24 tall in its middle."""
    return brow_y(x) - brow_h(x) - 0.05 - 0.12


def nose_lights(surf):
    """The right-hand brow and head lamp (mirrored by the build)."""
    brow = channel(surf, np.linspace(BROW_X[0], BROW_X[1], 15), brow_y, brow_h, 0.07, True, ACCENT, wall_mi=ACCENT)
    lamp = channel(surf, np.linspace(LAMP_X[0], LAMP_X[1], 11), lamp_y,
                   lambda x: 0.05 * math.sqrt(max(1.0 - (2 * lamp_t(x) - 1) ** 6, 0.0)) + 0.02, 0.22, True, HEAD)
    # (round 6: at most 0.14 tall: a thin blade)
    return [brow, lamp]


# the tail (the Roadsters' layout): the full-width light blade along the tail's top edge (orange in the middle, the red tail
# lamps at its ends), the plate's upright patch under it, the black valance below with a recessed band holding four round
# BOOST cells (their bottoms glow) and fins between them
TAIL_BLADE_Y, TAIL_BLADE_H, TAIL_BLADE_D = 2.22, 0.06, 0.18   # centre, half-height (0.12 tall), depth of its recess
                                                              # (round 6: right under the tail's Kamm edge, thinner)
TAIL_LAMP_X = (1.32, 2.02)            # the right red tail lamp; the orange blade between them (x +-1.25)
TAIL_VALANCE = 1.12                   # the tail face is black under this
NOSE_DARK = 0.50                      # and the nose's face under this
PLATE = (0.85, 1.24, 1.76)            # half width, bottom, top
BAND = (1.78, 0.58, 1.02, 0.14)       # the cells' recessed band: half width, bottom, top, depth
OUTLETS = ((0.42, 0.80), (1.22, 0.80))   # right-hand cell centres (x, y); the left mirrored
OUTLET_R, BEZEL_R = 0.15, 0.27
FINS_X = (0.0, 0.82)                  # the fins between the cells (x >= 0; mirrored)


def tail_lights(surf):
    # (round 6: the blade follows the Kamm edge's arc, just under it, from the centre out into the corners)
    yc = lambda x: TAIL_BLADE_Y - 0.27 * min(abs(x) / 1.96, 1.05) ** 2
    # (the whole slot glows, its walls too: it still reads from three-quarters behind)
    centre = channel(surf, np.linspace(-1.25, 1.25, 13), yc, lambda x: TAIL_BLADE_H, TAIL_BLADE_D, False, ACCENT,
                     wall_mi=ACCENT)
    # (the lamp's outer end narrows into the tail's corner)
    lamp = channel(surf, np.linspace(TAIL_LAMP_X[0], TAIL_LAMP_X[1], 7), yc,
                   lambda x: TAIL_BLADE_H * (1.0 - 0.5 * float(smooth01((x - 1.80) / 0.22))), TAIL_BLADE_D, False, TAIL,
                   wall_mi=TAIL)
    # the plate's patch: a flat recess standing upright (its normal straight back: the plate reads from three-quarters
    # behind), 0.05 deep at its centre
    P, _ = surface_frame(surf, 0.0, (PLATE[1] + PLATE[2]) / 2)
    n, up = np.array((0.0, 0.0, 1.0)), np.array((0.0, 1.0, 0.0))
    o = rrect(-PLATE[0], PLATE[0], PLATE[1] - P[1], PLATE[2] - P[1], 0.05, 2)
    plate = loft_closed([[P + np.array((u, 0.0, 0.0)) + up * v + n * w for u, v in o] for w in (0.6, -0.05)], TRIM)
    # the valance's recessed band (dark), following the leaning face
    band = channel(surf, np.linspace(-BAND[0], BAND[0], 11), lambda x: (BAND[1] + BAND[2]) / 2,
                   lambda x: (BAND[2] - BAND[1]) / 2, BAND[3], False, TRIM)
    return [centre, lamp, plate, band], (P - n * 0.05, n)


def tail_fins(surf):
    """Thin dark fins standing in the band between the cells (unions)."""
    out = []
    for x in sorted({sx * f for f in FINS_X for sx in (-1, 1)}):
        z0 = surf_z(surf, x, (BAND[1] + BAND[2]) / 2, False)
        out.append(box_part((x - 0.025, BAND[1] - 0.02, z0 - BAND[3] - 0.03), (x + 0.025, BAND[2] + 0.02, z0 - 0.015), TRIM))
    return out


def surface_frame(surf, x, y):
    """The tail surface's point at (x, y) and its outward normal (toward +z)."""
    h = surf.ray_cast(Vector((x, y, 20.0)), Vector((0, 0, -1)))
    P, n = np.array(h[0]), np.array(h[1])
    return P, (n if n[2] > 0 else -n) / np.linalg.norm(n)


def outlet_parts(surf):
    """The four BOOST cells in the valance's band: a round hole each (cut), its bottom glowing. Returns (bezels: none here,
    holes, exits: each cell's mouth at the band's back and its axis)."""
    holes, exits = [], []
    for sx in (-1, 1):
        for ox, oy in OUTLETS:
            # square to the tail face there: built round +z at the origin, turned onto the face's normal
            P, n = surface_frame(surf, sx * ox, oy)
            rot = np.array(Vector((0, 0, 1)).rotation_difference(Vector(n)).to_matrix())
            hole = prism([(OUTLET_R * math.cos(a), OUTLET_R * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 15)[:-1]],
                         0.45, -0.45, "z", TRIM)
            # its bottom (the inner end cap, around vertex 2 * 14 + 1) glows: the eye sees into the cell
            hole.mi[(hole.tv == 2 * 14 + 1).any(1)] = ACCENT
            holes.append(outward(weld(Part(hole.co @ rot.T + P, hole.tv, hole.mi))))
            exits.append((P - n * (BAND[3] - 0.02), n))
    return [], holes, exits


MOUTH = (1.05, 0.06, 0.62, 0.74, 0.74)    # straight part's half width, the rounded ends' reach, bottom, top at the middle and at the ends
# (round 6: a closed EV nose: one thin dark air slot low down, 0.12 tall, its ends at x +-1.11)
# (round 4: its ends at x +-1.26, inside the nose's swept tip (1.29 wide at z -8.30): at +-1.50 they broke out of its sides)


def mouth_outline(n=5):
    """The intake in the front view: its top a smile under the brows (0.96 at the middle, 1.035 at x +-1.30), its bottom
    level (0.06 over the splitter's top), its ends rounded out to x +-1.50."""
    xs, xr, y0, ym, ye = MOUTH
    top = [(x, ym + (ye - ym) * (x / xs) ** 2) for x in np.linspace(-xs, xs, 11)]
    cy, ry = (ye + y0) / 2, (ye - y0) / 2
    right = [(xs + xr * math.cos(a), cy + ry * math.sin(a)) for a in np.linspace(math.pi / 2, -math.pi / 2, n + 2)[1:-1]]
    bottom = [(x, y0) for x in np.linspace(xs, -xs, 7)]
    left = [(-x, y) for x, y in right[::-1]]
    return top + right + bottom + left   # (clockwise in (x, y); the prism turns its faces outward)


def mouth_cutter(surf):
    """The intake: 1.15 deep at the middle (its back wall at z -7.20)."""
    return prism(mouth_outline(), -9.0, -7.20, "z", TRIM)


def groove(surf, path, width, depth, out=0.25):
    """A shut line: a thin cutter `width` wide and `depth` deep along a path on the body (each point dropped onto the
    surface from above); its faces are dark."""
    pts, nrm = [], []
    for p in np.asarray(path, float):
        h = surf.ray_cast(Vector((p[0], 9.0, p[2])), Vector((0, -1, 0)))
        pts.append(np.array(h[0])); n = np.array(h[1]); nrm.append(n if n[1] > 0 else -n)
    pts, nrm = np.array(pts), np.array(nrm)
    for _ in range(3):
        nrm = np.array([np.mean(nrm[max(0, i - 1):i + 2], 0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    tan = np.gradient(pts, axis=0); tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(nrm, tan); side /= np.linalg.norm(side, axis=1)[:, None]
    rings = [[p - s * width / 2 - n * depth, p - s * width / 2 + n * out, p + s * width / 2 + n * out, p + s * width / 2 - n * depth]
             for p, n, s in zip(pts, nrm, side)]
    return loft_closed(rings, TRIM)


def bonnet_rear_groove(surf):
    """The bonnet's rear shut line, across in front of the windscreen between the two valley grooves (the loft's notch)."""
    # (z between the notch's last full station and its first empty one, so this groove cuts the notch's taper away; its
    # ends run past the notch's outer lip)
    # (its ends at the valley, where the side lines run: carried on up the fender pod's steep inner facet, its front wall
    # stood there as a dark triangle, the fin seen from the seat and in the front three-quarter; 0.22 deep, so nothing of
    # the side lines' V stays in its floor)
    x = float(curves(BODY)["xV"](-3.22)) + 0.01
    return groove(surf, [(u, 0.0, -3.22) for u in np.linspace(-x, x, 15)], SHUT, 2 * SHUT)


DOOR_Z = (-2.55, 1.80)   # the door's front and rear shut lines (the rear one under the B-pillar)


def door_grooves(surf):
    """The door's front and rear shut lines on the right flank: thin dark slots 0.09 wide from the paint line up to the
    crown's edge, their floor 0.12 under the side's outermost point there (deeper where the side leans in; they pass behind
    the cove's open recess)."""
    C = curves(BODY)
    out = []
    for z in DOOR_Z:
        y0, y1 = float(C["yW"](z)) + 0.02, float(C["yB"](z)) - 0.01
        xs = [surf.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))[0] for y in np.linspace(y0, y1, 9)]
        x_in = min(h.x for h in xs if h is not None) - 0.13
        out.append(box_part((x_in, y0, z - SHUT / 2), (4.6, y1, z + SHUT / 2), TRIM))
    return out


def door_lines(surf):
    """Round 6: the door's only panel lines, hairlines 0.05 wide and 0.08 deep, from the sill line (W) up to just under the
    shoulder line (H): the two lines carry the door's outline between those two feature lines (no slot through the
    shoulder's overhang, no tick at the crease)."""
    C = curves(BODY)
    out = []
    for z in DOOR_Z:
        y0, y1 = float(C["yW"](z)) + 0.03, float(C["yH"](z)) - 0.05
        xs = [surf.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))[0] for y in np.linspace(y0, y1, 9)]
        x_in = min(h.x for h in xs if h is not None) - 0.08
        out.append(box_part((x_in, y0, z - 0.025), (4.6, y1, z + 0.025), TRIM))
    return out


VENT = ((2.45, 2.25), (3.35, 2.29), 0.09, 0.14, -0.12)   # bottom edge front (z, y), rear (z, y); height; depth (round 6:
                                                         # 0.14: under 0.12 a recess reads grey in Roblox's sun); the
                                                         # top edge's shift along z (raked ends)


def rear_vent(surf):
    """A slim vent on the rear quarter (round 4: in Roblox's daylight the quarter read as one blank panel): a dark slot
    under the shoulder crease and over the cove's roof, rising a little toward the rear arch, its ends raked forward."""
    (z0, y0), (z1, y1), h, depth, s = VENT
    out = [(y0, z0), (y1, z1), (y1 + h, z1 + s), (y0 + h, z0 + s)]        # (y, z), a parallelogram
    xs = [surf.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))[0] for y, z in out]
    x_in = min(p.x for p in xs if p is not None) - depth
    return prism(out, x_in, 4.6, "x", TRIM)


def door_backers(surf):
    """A dark plate across each door slot at the shoulder crease (the side leans out under the crease, so the slot opened
    the overhang through from below): it closes the slot at its widest, its outer end inside the crease."""
    C = curves(BODY)
    out = []
    for z in DOOR_Z:
        yh = float(C["yH"](z))
        xs = [surf.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))[0] for y in np.linspace(float(C["yW"](z)) + 0.02, yh, 9)]
        x_in = min(h.x for h in xs if h is not None) - 0.15
        # (its top just under the crease, where the overhang is widest: lower, a ray at x 3.2 passed outside its end)
        h = surf.ray_cast(Vector((9.0, yh - 0.006, z)), Vector((-1, 0, 0)))[0]
        out.append(box_part((x_in, yh - 0.05, z - SHUT / 2 - 0.02), (h.x - 0.004, yh - 0.006, z + SHUT / 2 + 0.02), TRIM))
    return out


def vent_cutter():
    """A vertical air outlet through the front fender's trailing wall, from the wheel well into the cove."""
    return prism(rrect(2.97, 3.25, 1.36, 2.08, 0.12, 2), -3.64, -2.45, "z", TRIM)


def splitter():
    """A slim dark lip under the nose, just proud of it."""
    xs = np.linspace(-1.75, 1.75, 11)
    arc = [(x, -8.42 + 0.045 * x * x) for x in xs]   # (0.07 proud of the nose at the middle, 0.02 at its ends)
    # (its top well inside the nose: a top level with the floor left near-coplanar faces that broke the later unions there)
    return prism([(1.80, -7.75), (1.92, -7.98)] + arc[::-1] + [(-1.92, -7.98), (-1.80, -7.75)], 0.31, 0.50, "y", TRIM)


DIFF_X = 1.10   # the diffuser tunnel's half width (inside the tail foot's flat floor: it never opens sideways)


def diffuser():
    """The diffuser: a tunnel rising under the tail to its foot, its roof 17 degrees up (strakes in it read as teeth below the
    leaning tail face: left out)."""
    return prism([(-0.5, 6.50), (0.30, 6.50), (0.56, 8.75), (-0.5, 8.75)], -DIFF_X, DIFF_X, "x", TRIM)   # (its roof under the band)


def mouth_vane():
    """A slim vane across the intake at half its height, its ends run into the intake's walls."""
    return prism(rrect(-1.56, 1.56, 0.74, 0.78, 0.018, 2), -8.22, -7.40, "z", TRIM)


# ---------------------------------------------------------------- round 9: the front options' own parts

def surface_path(surf, rays):
    """Points on the body and their outward normals, one per ray (origin, direction) cast from outside onto it."""
    P, N = [], []
    for o, d in rays:
        o, d = Vector(o), Vector(d).normalized()
        h = surf.ray_cast(o, d, 60.0)
        assert h[0] is not None, ("no surface on the ray", tuple(o), tuple(d))
        n = Vector(h[1])
        if n.dot(d) > 0:
            n = -n
        P.append(np.array(h[0])); N.append(np.array(n))
    return np.array(P), np.array(N)


def front_rays(xs, yc):
    """Rays straight back (+z) onto the nose's face at (x, yc(x))."""
    return [((float(x), float(yc(x)), -20.0), (0.0, 0.0, 1.0)) for x in xs]


def contour_rays(phis, yc, centre=(0.0, -6.2)):
    """Level rays onto the nose from outside toward a point inside it ((x, z) = centre), phi degrees off straight ahead
    toward +x, at height yc(phi): they run round the nose's face and its corner."""
    out = []
    for p in phis:
        a = math.radians(p)
        d = np.array((-math.sin(a), 0.0, math.cos(a)))
        o = np.array((centre[0], yc(p), centre[1])) - d * 12.0
        out.append((tuple(o), tuple(d)))
    return out


def slot(P, N, half_w, depth, back_mi, wall_mi, out=0.35, smooth=2):
    """A cutter for a slim slot along surface points P (outward normals N): half_w either side of the path in the surface
    (a number or a function of t in [0, 1]), `depth` into the body along the normal; its back face back_mi (a light's lens,
    or dark), its walls wall_mi (the light's own role: the whole slot glows and still reads from an angle)."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    for _ in range(smooth):
        N = np.array([np.mean(N[max(0, i - 1):i + 2], 0) for i in range(len(N))])
    N /= np.linalg.norm(N, axis=1)[:, None]
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    S = np.cross(N, T)
    S /= np.linalg.norm(S, axis=1)[:, None]
    t = np.linspace(0, 1, len(P))
    hw = (np.array([half_w(x) for x in t]) if callable(half_w) else np.full(len(P), float(half_w)))[:, None]
    rings = np.stack([P - S * hw - N * depth, P - S * hw + N * out, P + S * hw + N * out, P + S * hw - N * depth], 1)
    k = len(P)
    g = np.arange(k * 4).reshape(k, 4)
    wall = [wall_mi, TRIM, wall_mi, back_mi]
    tv, mi = [], []
    for i in range(k - 1):
        for j in range(4):
            a, b, c, d = g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]
            tv += [(a, b, c), (a, c, d)]; mi += [wall[j]] * 2
    for i in (0, k - 1):
        tv += [(g[i, 0], g[i, 1], g[i, 2]), (g[i, 0], g[i, 2], g[i, 3])]; mi += [wall_mi, wall_mi]
    return outward(Part(rings.reshape(-1, 3), tv, mi))


ZF = [-8.35, -8.18, -7.95, -7.60, -7.10, -6.40, -5.60, -4.90, -4.15, -3.45, -2.80, -2.00]   # the options' table knots
# (the last two knots carry round 8's own values: the option's curves arrive at round 8's where the blend hands over)


def lights_A(surf):
    """A (PROW): one thin light line right across the prow's face under its lip and round both corners: amber across the
    middle (one cutter over the centre line), the white head lamps (0.10 tall) where it wraps the corners."""
    yc = lambda p: 1.06 + 0.24 * (min(abs(p), 72.0) / 72.0) ** 1.6
    amber = slot(*surface_path(surf, contour_rays(np.linspace(-25.2, 25.2, 15), yc)), 0.04, 0.05, ACCENT, ACCENT)
    white = slot(*surface_path(surf, contour_rays(np.linspace(26.0, 70.0, 14), yc)), 0.05, 0.08, HEAD, HEAD)
    POINTS["lamp_design"] = {"HeadLamp": "the outer parts of the line, 0.10 tall", "Accent": "the middle, 0.08 tall"}
    return [white], [amber]


def lights_B(surf):
    """B (BLADE): an L of white light at each corner under the blade (a level leg under the edge, an upright leg down the
    corner, both 0.09 wide), and inboard of it an upright air curtain: a dark slot 0.12 wide whose walls glow amber."""
    hz = slot(*surface_path(surf, front_rays(np.linspace(1.70, 2.50, 9), lambda x: 1.06)), 0.045, 0.08, HEAD, HEAD)
    vt = slot(*surface_path(surf, [((2.50, y, -20.0), (0.0, 0.0, 1.0)) for y in np.linspace(1.08, 0.64, 7)]),
              0.045, 0.09, HEAD, HEAD)
    curtain = slot(*surface_path(surf, [((2.24, y, -20.0), (0.0, 0.0, 1.0)) for y in np.linspace(0.98, 0.55, 6)]),
                   0.06, 0.30, TRIM, ACCENT)
    POINTS["lamp_design"] = {"HeadLamp": "an L: legs 0.09 wide", "Accent": "the curtains' walls"}
    return [hz, vt, curtain], []


def lights_C(surf):
    """C (TWIN CREST): a thin V across the nose's face from each crest's front end down to the middle: white head lamps
    (0.10 tall) under the crests' ends, amber down to the point."""
    yc = lambda x: 0.88 + 0.21 * x
    amber = slot(*surface_path(surf, front_rays(np.linspace(0.03, 1.26, 10), yc)), 0.04, 0.07, ACCENT, ACCENT)
    white = slot(*surface_path(surf, front_rays(np.linspace(1.30, 2.02, 7), yc)), 0.05, 0.08, HEAD, HEAD)
    POINTS["lamp_design"] = {"HeadLamp": "the V's outer ends, 0.10 tall", "Accent": "the V's arms, 0.08 tall"}
    return [amber, white], []


def splitter_A():
    """The prow's splitter: the round-8 lip turned to the prow's point in plan."""
    k = FRONTS.get(FRONT, FRONTS["A0"])["sweep"][1]
    arc = [(x, -8.42 + 0.045 * x * x + k * abs(x)) for x in np.linspace(-1.75, 1.75, 15)]
    return [prism([(1.80, -7.75 + k * 1.80), (1.92, -7.98 + k * 1.92)] + arc[::-1] +
                  [(-1.92, -7.98 + k * 1.92), (-1.80, -7.75 + k * 1.80)], 0.31, 0.50, "y", TRIM)]


def splitter_B():
    """The blade's lower blade: a wide dark lip under the set-back face, its front 0.07 behind the edge above it."""
    arc = [(x, -8.28 + 0.03 * x * x) for x in np.linspace(-2.40, 2.40, 13)]
    return [prism([(2.45, -7.70), (2.55, -7.95)] + arc[::-1] + [(-2.55, -7.95), (-2.45, -7.70)], 0.31, 0.50, "y", TRIM)]


def _tail(a, b):
    return list(a) + list(b)


# The three options' first, smooth versions (A0, B0, C0: feature lines curved through their knots). Their faceted versions
# A, B, C below (every line straight between fewer knots, crisp edges across at the fenders' fronts) read much sharper in
# the renders and are the ones shown; these stay as their parts' source (lights, intake, splitter, creases) and for a
# softer variant of each.
FRONTS.update({
    # A, PROW (the coordinator's shark nose): the nose pointed in plan, a crisp spine along the bonnet's centre from the
    # prow's point to the windscreen, the bonnet's two halves straight planes falling away from it, the fenders' tops flat
    # planes falling outward between crisp edges; one thin light line right across the prow and round its corners
    "A0": {
        "table": {
            "z": ZF,
            # (the spine: one straight line in side view from the prow's point to the windscreen's foot; the bonnet's
            # halves fall from it to their edges, kept as high as the steered tyres need (x 1.25: a lower edge further out
            # let the swept tyre cut through the fenders' inner faces))
            "yT": _tail([1.30, 1.342, 1.400, 1.487, 1.611, 1.786, 1.985, 2.159, 2.346, 2.52], [2.56, 2.66]),
            "ye": _tail([1.22, 1.182, 1.160, 1.167, 1.271, 1.486, 1.725, 1.929, 2.166, 2.44], [2.66, 2.80]),
            "yV": _tail([1.22, 1.182, 1.160, 1.167, 1.271, 1.486, 1.725, 1.929, 2.166, 2.44], [2.66, 2.80]),
            "pk": _tail([0.5] * 10, [0.7, 0.7]),
            "xV": _tail([0.60, 0.95, 1.10, 1.20, 1.25, 1.25, 1.25, 1.25, 1.28, 1.45], [1.80, 2.30]),
            "xL": _tail([0.48, 0.83, 0.98, 1.08, 1.13, 1.13, 1.13, 1.13, 1.16, 1.33], [1.68, 2.18]),
            # (the fenders' tops: flat planes leaning 2 degrees outward between crisp edges, their inner edge at round 8's
            # height (the view from the seat), the outer one over the swept tyres)
            "yB": _tail([1.23, 1.39, 1.705, 2.157, 2.551, 2.872, 3.033, 3.074, 3.094, 3.152], [3.40, 2.95]),
            "rd": _tail([0.01, 0.01, 0.015, 0.017, 0.021, 0.022, 0.023, 0.024, 0.024, 0.022], [0.10, 0.03]),
            "ri": _tail([-0.01, -0.01, -0.015, -0.023, -0.029, -0.028, -0.027, -0.026, -0.026, 0.0], [0.10, 0.03]),
        },
        "sweep": (0.03, 0.34, 5.9, 2.45),     # plan: x squared, |x| (the prow's point), from z -5.9 over 2.45
        "creases": (N_KF + N_FW + N_WH, N_KF + N_FW + N_WH + N_HB + N_BV + 6),   # H, the shoulder; T, the spine
        "crease_end": -3.17,
        "stem": True,                          # the prow's upright stem (the nose cap's centre line) a crisp edge
        "nose_dark": 0.55,
        "lights": lights_A, "intake": lambda s: [mouth_cutter(s)], "splitter": splitter_A,
    },
    # B, BLADE (the coordinator's blade wing nose): one flat low plane from a sharp level edge right across the nose's full
    # width back to the windscreen, the face under the edge set back into the dark, the fenders crisp pods rising out of the
    # plane behind the edge; white L lamps at the corners, upright air curtains outlined in amber
    "B0": {
        "table": {
            "z": ZF,
            "yT": _tail([1.24, 1.282, 1.338, 1.424, 1.546, 1.717, 1.912, 2.083, 2.266, 2.437], [2.56, 2.66]),
            "ye": _tail([1.24, 1.282, 1.338, 1.424, 1.546, 1.717, 1.912, 2.083, 2.266, 2.437], [2.66, 2.80]),
            "yV": _tail([1.24, 1.282, 1.338, 1.424, 1.546, 1.717, 1.912, 2.083, 2.266, 2.437], [2.66, 2.80]),
            "pk": _tail([0.5] * 10, [0.7, 0.7]),
            # (the pods' inner walls at x 1.25 over the wheels: further out the steered tyres cut through them)
            "xV": _tail([2.20, 2.15, 2.00, 1.70, 1.42, 1.28, 1.25, 1.25, 1.28, 1.50], [1.80, 2.30]),
            "xL": _tail([2.08, 2.03, 1.88, 1.58, 1.30, 1.16, 1.13, 1.13, 1.16, 1.38], [1.68, 2.18]),
            "xB": _tail([2.45, 2.50, 2.56, 2.62, 2.68, 2.72, 2.72, 2.70, 2.66, 2.55], [2.45, 2.82]),
            # (the pods: flat tops between crisp edges, their fronts rising steeply out of the plane behind the edge)
            "yB": _tail([1.24, 1.282, 1.40, 1.95, 2.70, 3.05, 3.14, 3.18, 3.22, 3.30], [3.40, 2.95]),
            "rd": _tail([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.04], [0.10, 0.03]),
            "b0": _tail([0.25, 0.30, 0.35, 0.40, 0.50, 0.60, 0.66, 0.70, 0.70, 0.56], [0.30, 0.20]),
            "b1": _tail([0.20, 0.25, 0.35, 0.50, 0.62, 0.68, 0.68, 0.68, 0.66, 0.55], [0.40, 0.20]),
            "xH": _tail([2.70, 2.88, 3.02, 3.16, 3.30, 3.40, 3.45, 3.46, 3.43, 3.33], [3.22, 3.19]),
            "yH": _tail([1.12, 1.18, 1.26, 1.55, 1.95, 2.30, 2.42, 2.45, 2.42, 2.36], [2.32, 2.32]),
            "xW": _tail([2.60, 2.80, 2.95, 3.05, 3.18, 3.30, 3.34, 3.36, 3.33, 3.23], [3.10, 3.02]),
            "xF": _tail([1.90, 2.10, 2.20, 2.25, 2.28, 2.30, 2.30, 2.30, 2.30, 2.30], [2.30, 2.32]),
        },
        "lean": (0.28, 1.18, 0.40, -8.35, 0.70),   # the face under the edge: back 0.28 at its foot, from y 1.18 down
        "creases": (N_KF + N_FW + N_WH,),           # H: the pods' shoulders
        "crease_end": -3.17,
        "nose_dark": 1.10,                          # (the face under the edge dark: the blade floats over it)
        "lights": lights_B, "intake": lambda s: [], "splitter": splitter_B,
    },
    # C, TWIN CREST (the coordinator's): the two fender crests razor ridges, straight from over the wheels to the nose's
    # corners, closing in toward the nose; the bonnet a flat plane sunk between them; a thin V of light across the nose's
    # face from the crests' front ends down to its middle
    "C0": {
        "table": {
            "z": ZF,
            "yT": _tail([1.18, 1.222, 1.280, 1.367, 1.492, 1.666, 1.865, 2.040, 2.226, 2.40], [2.56, 2.66]),
            "ye": _tail([1.18, 1.222, 1.280, 1.367, 1.492, 1.666, 1.865, 2.040, 2.226, 2.40], [2.66, 2.80]),
            "yV": _tail([1.18, 1.222, 1.280, 1.367, 1.492, 1.666, 1.865, 2.040, 2.226, 2.40], [2.66, 2.80]),
            "pk": _tail([0.5] * 10, [0.7, 0.7]),
            # (the deck's edges at x 1.25 over the wheels, the walls up from them steep: further out, or less steep, the
            # steered tyres cut through them)
            "xV": _tail([0.72, 0.85, 0.98, 1.10, 1.20, 1.25, 1.25, 1.25, 1.28, 1.45], [1.80, 2.30]),
            "xL": _tail([0.60, 0.73, 0.86, 0.98, 1.08, 1.13, 1.13, 1.13, 1.16, 1.33], [1.68, 2.18]),
            # (the ridge: a blade 0.6 wide standing rd over a level shelf each side; the shelf over the swept tyres)
            "xB": _tail([2.10, 2.13, 2.17, 2.24, 2.34, 2.47, 2.63, 2.76, 2.74, 2.62], [2.45, 2.82]),
            "yB": _tail([1.48, 1.65, 1.88, 2.23, 2.66, 3.09, 3.33, 3.39, 3.42, 3.43], [3.40, 2.95]),
            "rd": _tail([0.08, 0.11, 0.15, 0.19, 0.23, 0.26, 0.27, 0.27, 0.27, 0.22], [0.10, 0.03]),
            "b0": _tail([0.20, 0.22, 0.24, 0.26, 0.26, 0.26, 0.26, 0.26, 0.26, 0.26], [0.30, 0.20]),
            "b1": _tail([0.20, 0.22, 0.24, 0.26, 0.26, 0.26, 0.26, 0.26, 0.26, 0.26], [0.40, 0.20]),
            "sh": _tail([1.0] * 10, [0.0, 0.0]),
            "wt": _tail([0.60, 0.65, 0.70, 0.74, 0.77, 0.77, 0.77, 0.77, 0.76, 0.70], [0.0, 0.0]),
            "so": _tail([0.06] * 10, [0.0, 0.0]),
            "xH": _tail([2.35, 2.62, 2.86, 3.08, 3.26, 3.40, 3.45, 3.46, 3.43, 3.33], [3.22, 3.19]),
            "yH": _tail([1.00, 1.20, 1.45, 1.80, 2.12, 2.34, 2.42, 2.45, 2.42, 2.36], [2.32, 2.32]),
            "xW": _tail([2.20, 2.50, 2.75, 2.98, 3.16, 3.30, 3.34, 3.36, 3.33, 3.23], [3.10, 3.02]),
            "xF": _tail([1.60, 1.90, 2.05, 2.15, 2.22, 2.28, 2.30, 2.30, 2.30, 2.30], [2.30, 2.32]),
        },
        "creases": (N_KF + N_FW + N_WH + 3, N_KF + N_FW + N_WH + 5),   # B0, B1: the ridge's feet on the shelves
        "crease_end": -3.17,
        "nose_dark": 0.70,
        "lights": lights_C, "intake": lambda s: [], "splitter": lambda: [splitter()],
    },
})

ZC = [-8.35, -7.90, -6.60, -4.90, -3.45, -2.80, -2.00]
FRONTS["C"] = dict(FRONTS["C0"], **{
    # C faceted: every line straight between these knots, crisp edges across at the fenders' front (z -6.60), the
    # nose's shoulder (-7.90) and over the axle (-4.90)
    "table": {
        "z": ZC,
        # (the ridge 0.19 tall over the axle, falling to 0.10 at the windscreen's feet: taller, it took more of the view
        # from the seat over the left fender than round 8's crest)
        "yT": _tail([1.18, 1.292, 1.616, 2.04, 2.40], [2.56, 2.66]),
        "ye": _tail([1.18, 1.292, 1.616, 2.04, 2.40], [2.66, 2.80]),
        "yV": _tail([1.18, 1.292, 1.616, 2.04, 2.40], [2.66, 2.80]),
        "pk": _tail([0.5] * 5, [0.7, 0.7]),
        "xV": _tail([0.72, 0.95, 1.20, 1.25, 1.30], [1.80, 2.30]),
        "xL": _tail([0.60, 0.83, 1.08, 1.13, 1.18], [1.68, 2.18]),
        "xB": _tail([2.10, 2.19, 2.43, 2.76, 2.62], [2.45, 2.82]),
        "yB": _tail([1.48, 2.00, 3.10, 3.30, 3.26], [3.40, 2.95]),
        "rd": _tail([0.08, 0.14, 0.24, 0.19, 0.10], [0.10, 0.03]),
        "b0": _tail([0.20, 0.24, 0.26, 0.26, 0.26], [0.30, 0.20]),
        "b1": _tail([0.20, 0.24, 0.26, 0.26, 0.26], [0.40, 0.20]),
        # (the shelves fade out over the blend only: fading them from the axle on let the swept tyres cut the fenders'
        # outer edges behind the axle)
        "sh": _tail([1.0] * 5, [0.0, 0.0]),
        "wt": _tail([0.60, 0.70, 0.77, 0.77, 0.70], [0.0, 0.0]),
        "so": _tail([0.06] * 5, [0.0, 0.0]),
        "xH": _tail([2.35, 2.90, 3.40, 3.46, 3.33], [3.22, 3.19]),
        "yH": _tail([1.00, 1.45, 2.30, 2.45, 2.36], [2.32, 2.32]),
        "xW": _tail([2.20, 2.75, 3.28, 3.36, 3.23], [3.10, 3.02]),
        "yW": _tail([0.66, 0.74, 0.96, 1.05, 1.05], [1.05, 1.05]),
        "xF": _tail([1.60, 2.05, 2.28, 2.30, 2.30], [2.30, 2.32]),
        "yK": _tail([0.42, 0.385, 0.36, 0.36, 0.36], [0.36, 0.36]),
    },
    "interp": "linear",
    # (stations close together where the faces twist most, ahead of the fenders' front edge: wider apart, the twisted
    # faces broke into odd facets)
    "stations": [-8.35, -8.12, -7.90, -7.68, -7.45, -7.22, -7.00, -6.80, -6.60, -6.10, -5.60, -5.25, -4.90, -4.40, -3.90,
                 -3.45, -3.28, -3.10, -2.95],
    "kinks": (-6.60, -4.90),
})

ZA = [-8.35, -7.80, -6.60, -4.90, -3.45, -2.80, -2.00]
FRONTS["A1"] = dict(FRONTS["A0"], **{
    # A1 (the option the user picked, as shown on the sheet: renders\front_options\A_*.png): the spine and the bonnet's
    # halves straight, the fenders' flat tops ending at the front in a crisp edge (z -6.60) over a steep front face
    "table": {
        "z": ZA,
        # (the bonnet's edges rising all the way from the prow's point: a dip in them at -7.80 dented the nose)
        "yT": _tail([1.30, 1.437, 1.736, 2.159, 2.52], [2.56, 2.66]),
        "ye": _tail([1.22, 1.25, 1.416, 1.929, 2.44], [2.66, 2.80]),
        "yV": _tail([1.22, 1.25, 1.416, 1.929, 2.44], [2.66, 2.80]),
        "pk": _tail([0.5] * 5, [0.7, 0.7]),
        "xV": _tail([0.60, 1.05, 1.25, 1.25, 1.45], [1.80, 2.30]),
        "xL": _tail([0.48, 0.93, 1.13, 1.13, 1.33], [1.68, 2.18]),
        "xB": _tail([1.55, 2.39, 2.71, 2.68, 2.55], [2.45, 2.82]),
        "yB": _tail([1.22, 1.78, 2.93, 3.08, 3.16], [3.40, 2.95]),
        "rd": _tail([0.01, 0.02, 0.02, 0.02, 0.02], [0.10, 0.03]),
        "ri": _tail([-0.01, -0.02, -0.02, -0.02, 0.0], [0.10, 0.03]),
        # (b0 0.68 at -3.45: straight from 0.72 at the axle it keeps the fenders' tops wide enough over the swept tyres
        # behind the axle; 0.56 let them cut a notch in the outer edge there)
        "b0": _tail([0.20, 0.204, 0.519, 0.72, 0.68], [0.30, 0.20]),
        # (b1 0.70 at -7.80: the fenders' inner faces nearly as steep at the nose as over the wheels; turning from 26 to
        # 63 degrees in 1.2 they twisted into dimples)
        "b1": _tail([0.20, 0.70, 0.673, 0.76, 0.70], [0.40, 0.20]),
        "xH": _tail([1.88, 2.88, 3.371, 3.46, 3.33], [3.22, 3.19]),
        "yH": _tail([0.92, 1.709, 2.30, 2.45, 2.36], [2.32, 2.32]),
        "xW": _tail([1.85, 2.831, 3.275, 3.36, 3.23], [3.10, 3.02]),
        "yW": _tail([0.66, 0.781, 0.961, 1.05, 1.05], [1.05, 1.05]),
        "xF": _tail([1.40, 2.025, 2.266, 2.30, 2.30], [2.30, 2.32]),
        "yK": _tail([0.42, 0.374, 0.362, 0.36, 0.36], [0.36, 0.36]),
    },
    "interp": "linear",
    "stations": [-8.35, -8.10, -7.80, -7.60, -7.40, -7.20, -7.00, -6.80, -6.60, -6.10, -5.60, -5.25, -4.90, -4.40, -3.90,
                 -3.45, -3.28, -3.10, -2.95],
    "kinks": (-6.60, -4.90),
    # (the prow's sweep from z -6.2: from -5.9 it narrowed the nose over the wheel arch's front, and the arch's cut showed
    # from above at the fenders' outer front corners)
    "sweep": (0.03, 0.34, 6.2, 2.3),
    # (the point rounded over 0.12, and the intake a short slot: a knife-edge point let the light line's slot and the
    # round-8 intake cut through the prow's tip, seen through from the side)
    "tip_round": 0.20,
    # (no intake slot: a straight one cut along z broke out through the pointed nose's sides, and one along the prow's
    # face still nicked its point; the closed prow reads cleaner with the light line alone)
    "intake": lambda s: [],
})


def _edge_run(P, step=0.08):
    """A polyline resampled about every `step`."""
    P = np.asarray(P, float)
    L = float(np.linalg.norm(np.diff(P, axis=0), axis=1).sum())
    return resample(P, max(int(round(L / step)) + 1, 2))


def _on_surface(surf, P, down):
    """Points `down` below each of P (straight down: the nose's face and the side under the shoulder line are upright),
    put on the body's surface, with its outward normals."""
    pts, nrm = [], []
    for p in np.asarray(P, float):
        q = p - np.array((0.0, down, 0.0))
        h = surf.find_nearest(Vector(q))
        n = np.array(h[1])
        if n @ (q - np.array((0.0, 1.0, q[2] + 3.0))) < 0:   # (outward: away from a point inside the nose)
            n = -n
        pts.append(np.array(h[0])); nrm.append(n)
    return np.array(pts), np.array(nrm)


def lights_A2(surf):
    """Round 9's light line: ONE thin line right under the prow's leading edge (the nose's top outline as built, so it sits
    on the form's own edge, not on its face): amber across the middle (one cutter over the centre line, 0.08 tall), the
    white head lamps (0.10 tall) on from there to the nose's corners, where it turns back along the shoulder line H, the
    nose side's one crease, and ends on it."""
    L = POINTS["nose_lines"]
    E = np.array(L["edge"])                                  # (the centre line out to the corner, x rising)
    xa = 0.95                                                # (amber to here, white beyond)
    amber_half = E[E[:, 0] <= xa]
    amber = np.vstack([amber_half[::-1] * (-1, 1, 1), amber_half[1:]])
    P, N = _on_surface(surf, _edge_run(amber, 0.10), 0.055)
    # (0.04 deep: across the point's upright face a deeper slot cut through the nose's first 0.05, seen through sideways)
    a = slot(P, N, 0.04, 0.04, ACCENT, ACCENT)
    # (the white: on along the edge from just past the amber's end to the corner, round the cap's short corner onto H,
    # then back along H's line to z -8.10 of the unswept stations, where H leaves the lamp and runs on alone to the arch)
    white = np.vstack([E[E[:, 0] > xa + 0.03], np.array(L["corner"])[1:], np.array(L["H"])[1:3]])
    P, N = _on_surface(surf, _edge_run(white, 0.10), 0.065)
    wl = slot(P, N, 0.05, 0.05, HEAD, HEAD)
    POINTS["lamp_design"] = {"HeadLamp": "the line's outer parts, 0.10 tall, round the corners onto the shoulder line",
                             "Accent": "the line's middle, 0.08 tall"}
    return [wl], [a]


def splitter_A2():
    """The prow's splitter: the round-8 lip turned to the prow in plan (its own plan sweep), 0.07 proud of the nose."""
    fo = FRONTS["A"]
    xs = np.linspace(-1.75, 1.75, 15)
    arc = [(x, -8.42 + 0.015 * x * x + float(prow_dz(x, fo))) for x in xs]
    back = [(1.80, -7.75 + float(prow_dz(1.80, fo))), (1.92, -7.98 + float(prow_dz(1.92, fo)))]
    return [prism(back + arc[::-1] + [(-x, z) for x, z in back[::-1]], 0.31, 0.50, "y", TRIM)]


ZA2 = [-8.35, -8.10, -7.80, -6.60, -6.10, -4.90, -3.45, -2.80, -2.00]
FRONTS["A"] = dict(FRONTS["A1"], **{
    # ROUND 9 = A, built for real (the coordinator's notes on the sketch): the nose's side ONE crease, the shoulder line H, a
    # real fold from the white head lamp's end up to the wheel arch, lined up with the flank's shoulder (and the sill line
    # W carried on across the nose's face as the dark line); the light line on the prow's leading edge; a short upright
    # face at the point; the spine dying into round 8's cowl; everything from z -3.17 back round 8's exactly (the blend
    # ends on round 8's own station, so the windscreen's foot stands on the same triangles and the glass is unchanged)
    "table": {
        "z": ZA2,
        # (the spine starts AT the leading edge (1.24, the edge level across the point's upright face) and rises from
        # there; near the windscreen it and the bonnet's edges sit a little under round 8's, so the blend into round 8's
        # cowl keeps the bonnet's share of the view from the seat at the sketch's)
        "yT": _tail([1.24, 1.362, 1.437, 1.736, 1.860, 2.159, 2.44], [2.56, 2.66]),
        "ye": _tail([1.22, 1.23, 1.25, 1.416, 1.567, 1.929, 2.36], [2.66, 2.80]),
        "yV": _tail([1.22, 1.23, 1.25, 1.416, 1.567, 1.929, 2.36], [2.66, 2.80]),
        "pk": _tail([0.5] * 7, [0.7, 0.7]),
        "xV": _tail([0.60, 0.85, 1.05, 1.25, 1.25, 1.25, 1.45], [1.80, 2.30]),
        "xL": _tail([0.48, 0.73, 0.93, 1.13, 1.13, 1.13, 1.33], [1.68, 2.18]),
        "xB": _tail([1.55, 1.93, 2.39, 2.71, 2.701, 2.68, 2.55], [2.45, 2.82]),
        "yB": _tail([1.22, 1.475, 1.78, 2.93, 2.974, 3.08, 3.16], [3.40, 2.95]),
        "rd": _tail([0.01, 0.015, 0.02, 0.02, 0.02, 0.02, 0.02], [0.10, 0.03]),
        "ri": _tail([-0.01, -0.015, -0.02, -0.02, -0.02, -0.02, 0.0], [0.10, 0.03]),
        # (the fender's outer top edge B0 drawn in at the wheel's front (b0 0.40 at -6.60): the face above H leans in
        # 23 degrees there, the face under it out 8, so H reads as one fold the whole way from the lamp to the arch; out
        # again by -6.10 (0.62), over the steered tyre's sweep: drawn in there too, the sweep cut a notch in the edge)
        "b0": _tail([0.20, 0.20, 0.204, 0.36, 0.62, 0.72, 0.68], [0.30, 0.20]),
        # (b1 kept at 0.45 / 0.70 by the nose: wider fender tops there (0.62 / 0.80) evened the inner faces' twist but
        # showed the fenders' inner edges more from the seat (fenders 0.030, bonnet 0.035: over the sketch's))
        "b1": _tail([0.20, 0.45, 0.70, 0.673, 0.699, 0.76, 0.70], [0.40, 0.20]),
        # (H: just under the leading edge's end at the nose's corner (1.17: no dip there), so the white lamp turns the
        # corner onto it; then up and back to the arch's front at 2.30 and on into the flank's shoulder)
        "xH": _tail([1.88, 2.33, 2.88, 3.371, 3.397, 3.46, 3.33], [3.22, 3.19]),
        "yH": _tail([1.17, 1.40, 1.66, 2.30, 2.344, 2.45, 2.36], [2.32, 2.32]),
        "xW": _tail([1.85, 2.34, 2.831, 3.15, 3.233, 3.36, 3.23], [3.10, 3.02]),
        "yW": _tail([0.66, 0.72, 0.781, 0.961, 0.987, 1.05, 1.05], [1.05, 1.05]),
        "xF": _tail([1.40, 1.71, 2.025, 2.266, 2.276, 2.30, 2.30], [2.30, 2.32]),
        "yK": _tail([0.42, 0.40, 0.374, 0.362, 0.361, 0.36, 0.36], [0.36, 0.36]),
    },
    "blend": (-3.90, -3.17),
    "stations": [-8.35, -8.22, -8.10, -7.95, -7.80, -7.60, -7.40, -7.20, -7.00, -6.80, -6.60, -6.10, -5.60, -5.25, -4.90,
                 -4.40, -3.90, -3.55, -3.28, -3.17],
    # (crisp: the shoulder line H and the spine T, to where the blend takes over; across the fender only (H .. the inner
    # wall's foot) at its front edge, z -6.60: across the bonnet too that edge drew a seam over the spine's planes)
    "creases": (N_KF + N_FW + N_WH, N_KF + N_FW + N_WH + N_HB + N_BV + 6),
    "crease_end": -3.55,
    "kinks": (-6.60,),
    "kink_cols": (N_KF + N_FW + N_WH, N_KF + N_FW + N_WH + N_HB + N_BV),
    "sweep": (0.03, 0.34, 6.2, 2.3),
    "tip_flat": 0.26, "tip_round": 0.08,      # (a short upright face 0.52 wide at the point, its hinges rounded)
    "stem": False,
    "nose_lines": True,
    "nose_dark": 0.66,                        # (= the sill line W at the tip: the dark line runs on across the face)
    "lights": lights_A2, "intake": lambda s: [], "splitter": splitter_A2,
})

ZB = [-8.35, -7.75, -7.05, -4.90, -3.45, -2.80, -2.00]
FRONTS["B"] = dict(FRONTS["B0"], **{
    # B faceted: the plane straight from the blade to the windscreen, the pods' fronts steep faces with a crisp top edge
    # (z -7.05) rising out of it
    "table": {
        "z": ZB,
        "yT": _tail([1.24, 1.387, 1.558, 2.083, 2.437], [2.56, 2.66]),
        "ye": _tail([1.24, 1.387, 1.558, 2.083, 2.437], [2.66, 2.80]),
        "yV": _tail([1.24, 1.387, 1.558, 2.083, 2.437], [2.66, 2.80]),
        "pk": _tail([0.5] * 5, [0.7, 0.7]),
        "xV": _tail([2.20, 1.90, 1.30, 1.25, 1.50], [1.80, 2.30]),
        "xL": _tail([2.08, 1.78, 1.18, 1.13, 1.38], [1.68, 2.18]),
        "xB": _tail([2.45, 2.58, 2.70, 2.70, 2.55], [2.45, 2.82]),
        "yB": _tail([1.24, 1.40, 3.02, 3.18, 3.30], [3.40, 2.95]),
        "rd": _tail([0.0, 0.0, 0.0, 0.0, 0.04], [0.10, 0.03]),
        "b0": _tail([0.25, 0.38, 0.62, 0.70, 0.56], [0.30, 0.20]),
        "b1": _tail([0.20, 0.40, 0.70, 0.70, 0.55], [0.40, 0.20]),
        "xH": _tail([2.70, 3.05, 3.32, 3.46, 3.33], [3.22, 3.19]),
        "yH": _tail([1.12, 1.30, 2.10, 2.45, 2.36], [2.32, 2.32]),
        "xW": _tail([2.60, 2.98, 3.20, 3.36, 3.23], [3.10, 3.02]),
        "yW": _tail([0.66, 0.76, 0.89, 1.05, 1.05], [1.05, 1.05]),
        "xF": _tail([1.90, 2.22, 2.28, 2.30, 2.30], [2.30, 2.32]),
        "yK": _tail([0.42, 0.38, 0.37, 0.36, 0.36], [0.36, 0.36]),
    },
    "interp": "linear",
    "stations": [-8.35, -8.12, -7.95, -7.75, -7.58, -7.40, -7.22, -7.05, -6.60, -6.10, -5.60, -5.25, -4.90, -4.40, -3.90,
                 -3.45, -3.28, -3.10, -2.95],
    "kinks": (-7.75, -7.05, -4.90),
})


# ================================================================ ROUND 10: THE WEDGE PROW (the front as built)
# Round 9's pointed prow stood in Roblox and failed there: flat facets shaded with averaged normals (soft light and dark
# patches), two tall fender towers with a valley and a low nose between them, another surface style than the body behind,
# a light line in three pieces. Round 10 keeps the pointed prow and draws the front as ONE WEDGE:
#   - THE WEDGE: one flat plane across the whole car, from the leading edge up to the tops of the front wheels (it climbs
#     R10_RISE per stud: the least the swept tyres allow). The leading edge's two arms and both fenders' tops lie IN it:
#     in side view one straight line from the point to the wheel's top; from ahead the fenders are the wedge's own upper
#     corners, not boxes behind a low nose. Over the wheels it rolls level (one even curve) and climbs on to round 8's
#     fender tops at the windscreen pillars' feet.
#   - THE ARROW: the bonnet is sunk into the wedge as an arrow that starts with no width and no depth AT the point and
#     opens toward the windscreen: two flat halves falling from a hard keel (one straight line from the point to round
#     8's cowl), a flat inner slope each side up to the wedge. Its corner stands beside each wheel's front; from there it
#     runs straight back between the wheels into the windscreen base's own corners. The bonnet stays low between the
#     fenders because the driver looks over it (the road's share of the view is the uploaded car's); the arrow is what
#     makes that low bonnet a drawn thing and not a valley.
#   - THE LEADING EDGE is a V in plan AND from ahead (it climbs outward from the point at the wedge's own slope), the
#     keel runs into its point: the prow reads from the front and the front three-quarter, not only from above.
#   - THE NOSE FACE under the leading edge: a thin body-colour lip, ONE light blade (one slot cut by one cutter: amber in
#     the middle, the white head lamps its two ends, no gap), dark below it and raked back, a dark splitter. The sill line
#     (paint over dark) climbs each cheek from the wheel arch straight to the blade's end, so the dark underbody sweeps up
#     into the nose face and the body colour comes to a point at the lamp.
#   - HARD EDGES, each marked and proved on the exported files (tools\check_normals.py): the keel, the arrow's two edges,
#     the fender tops' inner edges, the inner slopes' fold at the arrow's corner, the shoulders' top edges, the crest
#     (round 8's own crease: it rises out of the wedge over the wheel), the sill line, the nose face's outline and its
#     centre line. Ahead of the arrow's corner every face between them is flat (three straight lines from one point);
#     behind it the sheets turn smoothly into round 8's.
# The stations ahead of R10_FAN[0] are vertical planes fanned in plan: parallel to the leading edge's arm at the point,
# square across the car at R10_FAN[0]. A station's point at half-width x stands at z + sweep(z) * u(x); a feature line is
# drawn in space (half-width and height against the true z) and met with each station's plane, so a line drawn straight
# is straight on the car and the facets between two straight lines are flat.
R10_TIP = (-8.60, 1.20)          # the point: its z, the leading edge's height there
R10_FAN = (-6.40, 0.50, 0.0)     # the stations are square across from this z; the leading edge's sweep (dz / dx); the
                                 # point's rounding in plan (none: a true point, the nose face's halves two flat planes)
R10_RISE = 0.60                  # the leading edge and the fender's crest climb this per stud of z (the least that
                                 # clears the swept tyre's top by 0.07)
R10_CAP = 2.00                   # the nose face's half width (its corners)
R10_BLEND = (-4.15, -3.17)       # the sections turn into round 8's between these; round 8's exactly from the second
R10_LIP, R10_BLADE, R10_BLADE_D = 0.12, 0.04, 0.05   # the light blade: its centre under the leading edge, half height, depth
R10_BLADE_X = (1.10, 1.93)       # amber to the first, white head lamps on to the second (each side)
R10_LEAN = 0.20                  # the nose face's foot stands this far behind its lip
R10_ROLL = (-5.967, -5.00)       # the wedge rolls level over the front wheel between these
R10_STATIONS = [-8.60, -8.42, -8.22, -8.00, -7.75, -7.50, -7.25, -7.00, -6.80, -6.60, -6.40, -6.20, -6.00, -5.80, -5.60,
                -5.40, -5.15, -4.90, -4.65, -4.40, -4.15, -3.90, -3.65, -3.40, -3.17]
R10_COLS = {"F": 2, "W": 5, "H": 9, "B0": 12, "B": 13, "S": 14, "E": 18, "T": 23}   # the half-section's named points


def r10_u(x):
    """The plan sweep's measure of the half-width: |x| with the point rounded."""
    e = R10_FAN[2]
    return np.sqrt(np.asarray(x, float) ** 2 + e * e) - e


def r10_sweep(z):
    """A station's sweep (dz per unit of r10_u) by its flat z: the leading edge's own at the point, none from R10_FAN[0]."""
    return R10_FAN[1] * np.clip((R10_FAN[0] - np.asarray(z, float)) / (R10_FAN[0] - R10_TIP[0]), 0.0, 1.0)


def r10_z(x, z):
    """Where the point at half-width x of the station at flat z stands along the car."""
    return z + r10_sweep(z) * r10_u(x)


def r10_cap_z(x):
    """The leading edge in plan."""
    return r10_z(x, R10_TIP[0])


def r10_edge_y(x):
    """The leading edge's height at x: it climbs outward from the point."""
    return R10_TIP[1] + R10_RISE * (r10_cap_z(x) - R10_TIP[0])


_R10 = {}
R10_SOFT = ()                    # (a trial's switch: the names of creases left smooth, of "E", "kink", "B")
R10_LEAF = False                 # (a trial's switch: the arrow's two edges even curves through their knots, no corner)
# the design's knots (true z, value); R10_OVERRIDE (a JSON object in the environment) replaces any of them for a trial build
R10_P = {
    # the keel: ONE straight line from the point to round 8's cowl (under the driver's third row of sight, 11.7 degrees
    # down, all the way: the road shows over it)
    "keel": [(-8.60, 1.20), (-3.17, 2.493)],
    # the arrow's edge in plan: straight from the point to its corner beside the wheel's front (ahead of the corner the
    # keel, this edge and the fender top's inner edge are three straight lines from one point: every facet between them
    # is flat); from the corner straight back between the wheels, then out to the windscreen base's corner
    "arrow": [(-8.60, 0.0), (-6.40, 1.05), (-5.00, 1.05), (-4.15, 1.25), (-3.17, 1.653)],
    # the arrow's halves fall this much per stud out from the keel (at round 8's cowl the bonnet is a shallow dish)
    "tilt": [(-8.60, 0.16), (-6.20, 0.16), (-4.90, 0.10), (-4.15, 0.04), (-3.17, -0.059)],
    # the fender top's inner edge in plan: straight from the point to the swept tyre's inner front, along the tyre, in to
    # the top of round 8's wall at the windscreen base
    "inner": [(-8.60, 0.0), (-6.40, 2.10), (-4.40, 2.10), (-3.17, 1.906)],
}
if os.environ.get("R10_OVERRIDE"):
    R10_P.update({k: [tuple(q) for q in v] for k, v in json.loads(os.environ["R10_OVERRIDE"]).items() if k in R10_P})
    for _k, _v in json.loads(os.environ["R10_OVERRIDE"]).items():
        if _k == "rise":
            R10_RISE = float(_v)
        if _k == "soft":
            R10_SOFT = tuple(_v)
        if _k == "leaf":
            R10_LEAF = bool(_v)


def r10_lines():
    """The front's feature lines in space, each (half-width, height) against the true z."""
    if _R10:
        return _R10
    zt, yt = R10_TIP
    cz = lambda x: float(r10_cap_z(x))
    zc, yc = cz(R10_CAP), float(r10_edge_y(R10_CAP))          # the nose face's corner

    def straight(k):
        zs, vs = np.array([a for a, b in k], float), np.array([b for a, b in k], float)
        return lambda z: np.interp(z, zs, vs)

    def curve(k):
        return pchip([a for a, b in k], [b for a, b in k])
    keel = straight(R10_P["keel"])
    # the bonnet's arrow: its edges from the point to the windscreen base's corners (straight to the corner, an even
    # curve behind it)
    ak = R10_P["arrow"]
    ex_front, ex_back = straight(ak[:2]), curve(ak[1:])
    ex = curve(ak) if R10_LEAF else (lambda z: np.where(np.asarray(z, float) <= ak[1][0], ex_front(z), ex_back(z)))
    tilt = straight(R10_P["tilt"])
    wedge = lambda z: yt + R10_RISE * (z - zt)                  # THE WEDGE: one plane across the car from the leading edge
    CHEEK = (-6.90, 2.84)     # the nose's cheek in plan: straight from the nose face's corner to here (an upright flat face)
    # the wedge rolls level over the wheel: from R10_ROLL[0] its slope falls evenly to none at R10_ROLL[1] (0.06 or more
    # over the swept tyre's top all the way)
    za, zb = R10_ROLL

    def top(z):
        z = np.asarray(z, float)
        t = np.clip(z, za, zb) - za
        return np.where(z <= za, wedge(z), wedge(za) + R10_RISE * t - R10_RISE * t * t / (2.0 * (zb - za)))
    top_end = float(top(zb))
    # (behind the roll the fender's top climbs on to round 8's at the windscreen base: its inner edge and its crest)
    after_s = straight([(zb, 0.0), (-4.15, 3.14 - top_end), (-3.17, 3.233 - top_end)])
    after_b = straight([(za, 0.0), (-4.90, 3.18 - float(top(-4.90))), (-4.15, 3.26 - top_end), (-3.17, 3.360 - top_end)])
    # (the shoulder's top edge too: ON the wedge from the nose face's corner to the roll, so the wedge is one flat face
    # from the fender top's inner edge right out to the car's side; round 8's own heights behind the axle)
    after_b0 = straight([(za, 0.0), (-4.90, 3.09 - top_end), (-4.15, 3.12 - top_end), (-3.90, 3.136 - top_end),
                         (-3.65, 3.159 - top_end), (-3.40, 3.187 - top_end), (-3.17, 3.233 - top_end)])
    _R10.update({
        "T": (lambda z: 0.0 * z, keel),
        "E": (ex, lambda z: keel(z) - tilt(z) * ex(z)),
        # the fender top's inner edge: from the point straight to the swept tyre's inner top, on to round 8's own (the
        # top of the wall at the windscreen base); on the wedge to the wheel, rolling over it
        "S": ((curve if R10_LEAF else straight)(R10_P["inner"]), lambda z: top(z) + after_s(z)),
        # the crest: from the nose face's corner straight up the wedge to the wheel's top, over it, on to the pillar's foot
        "B": (straight([(zc, R10_CAP), (-5.70, 3.00), (-4.90, 3.05), (-4.15, 2.84), (-3.17, 2.496)]),
              lambda z: top(z) + after_b(z)),
        # the shoulder's top edge: right over the side from the wheel arch's front on (the swept tyre comes out through
        # the side up to 2.97), round the arch's front, down to the corner; round 8's own behind the axle
        "B0": (straight([(zc, R10_CAP), CHEEK, (-6.70, 3.02), (-6.52, 3.17), (-6.35, 3.27), (-6.10, 3.35), (-5.70, 3.39),
                         (-4.90, 3.40), (-4.15, 3.36), (-3.90, 3.302), (-3.65, 3.199), (-3.40, 3.087), (-3.17, 2.942)]),
               lambda z: top(z) + after_b0(z)),
        "H": (straight([(zc, R10_CAP), CHEEK, (-6.70, 3.06), (-6.52, 3.22), (-6.35, 3.33), (-6.10, 3.41),
                        (-5.60, 3.45), (-4.90, 3.46), (-4.15, 3.43),
                        (-3.90, 3.403), (-3.65, 3.363), (-3.40, 3.322), (-3.17, 3.277)]),
              curve([(zc, yc - R10_LIP), (-6.90, 1.98), (-6.52, 2.12), (-5.60, 2.40),
                     (-4.90, 2.45), (-4.15, 2.42), (-3.17, 2.338)])),
        # the sill line (paint over dark): from the flank it climbs the nose's cheek straight to the light blade's end at
        # the nose face's corner, so the dark underbody sweeps up into the nose face and the blade carries the line on
        "W": (straight([(zc, R10_CAP), CHEEK, (-6.70, 3.03), (-6.52, 3.17), (-6.35, 3.26), (-6.10, 3.32),
                        (-5.60, 3.34), (-4.90, 3.36), (-4.15, 3.33), (-3.90, 3.304),
                        (-3.65, 3.264), (-3.40, 3.221), (-3.17, 3.173)]),
              straight([(zc, yc - R10_LIP), (-6.52, 0.95), (-5.60, 1.03), (-4.90, 1.05), (-3.17, 1.05)])),
        "F": (straight([(cz(1.45), 1.45), (-7.20, 1.95), (-6.52, 2.26), (-5.60, 2.30), (-3.17, 2.30)]),
              straight([(zt, 0.42), (-7.60, 0.385), (-6.60, 0.36), (-3.17, 0.36)])),
    })
    return _R10


def r10_meet(line, z):
    """Where a feature line meets the station at flat z: (x, y, true z)."""
    X, Y = line
    x = float(X(z))
    for _ in range(60):
        x = float(X(r10_z(x, z)))
    zt = float(r10_z(x, z))
    return np.array((x, float(Y(zt)), zt))


R10_WING = (0.75, 0.50, 0.25)            # the inner slope's points between the fender top's inner edge and the arrow's edge
R10_ROOF = (0.20, 0.40, 0.60, 0.80)      # the arrow half's points between its edge and the keel


def r10_section(z, C0):
    """The front's half-section at the station z (24 points, the body's own order), turned into round 8's over R10_BLEND."""
    z0, z1 = R10_BLEND
    if z >= z1 - 1e-9:
        return section(z, C0)
    L = r10_lines()
    P = {k: r10_meet(L[k], z) for k in ("T", "E", "S", "B", "B0", "H", "W", "F")}
    K = np.array((0.0, float(L["F"][1](z))))
    F, W, H, B0, B, S_, E, T = (P[k][:2] for k in ("F", "W", "H", "B0", "B", "S", "E", "T"))
    pts = [K] + list(lin(K, F, N_KF)) + list(lin(F, W, N_FW)) + list(lin(W, H, N_WH)) + list(lin(H, B0, N_HB - 1)) + [B]
    # the fender's top (the crest to its inner edge: one facet), its inner slope down to the arrow's edge (one facet), the
    # arrow's half up to the keel (one facet)
    pts += [S_] + [E + f * (S_ - E) for f in R10_WING] + [E]
    pts += [E + f * (T - E) for f in R10_ROOF] + [T]
    S = np.array(pts)
    assert S.shape == (N_KF + N_FW + N_WH + N_HB + N_BV + 7, 2), S.shape
    if z > z0:
        w = float(smooth01((z - z0) / (z1 - z0)))
        S = (1.0 - w) * S + w * section(z, C0)
    return S


def lights_R10(surf):
    """Round 10's light blade: ONE slot right across the nose face under the leading edge, cut by one cutter: amber
    (Accent) across the middle, the white head lamps (HeadLamp) its two ends; the colours meet edge to edge on a shared
    ring of the cutter, so there is no wall and no gap between them. The whole slot glows (walls and back)."""
    k1 = R10_FAN[1]
    xa, xe = R10_BLADE_X
    xs = np.r_[np.linspace(-xe, -xa, 4), np.linspace(-xa, 0.0, 5)[1:], np.linspace(0.0, xa, 5)[1:], np.linspace(xa, xe, 4)[1:]]
    up = np.array((0.0, 1.0, 0.0))
    mitre = math.sqrt(1.0 + k1 * k1)                          # (at the point the two flat halves' slots meet in a mitre)
    rings = []
    for x in xs:
        P = np.array((x, float(r10_edge_y(x)) - R10_LIP, float(r10_cap_z(x))))
        n = np.array((k1 * np.sign(x), 0.0, -1.0))
        n = n / np.linalg.norm(n) if abs(x) > 1e-9 else np.array((0.0, 0.0, -mitre))    # (out of the face)
        rings.append([P - up * R10_BLADE + n * 0.30, P + up * R10_BLADE + n * 0.30,
                      P + up * R10_BLADE - n * R10_BLADE_D, P - up * R10_BLADE - n * R10_BLADE_D])
    R = np.array(rings)
    n = len(R)
    g = np.arange(n * 4).reshape(n, 4)
    tv, mi = [], []
    for i in range(n - 1):
        m = HEAD if abs(0.5 * (xs[i] + xs[i + 1])) > xa else ACCENT
        for j, w in enumerate((TRIM, m, m, m)):               # outside, the top wall, the back, the bottom wall
            a, b, c, d = g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]
            tv += [(a, b, c), (a, c, d)]; mi += [w] * 2
    for i in (0, n - 1):
        tv += [(g[i, 0], g[i, 1], g[i, 2]), (g[i, 0], g[i, 2], g[i, 3])]; mi += [HEAD, HEAD]
    POINTS["lamp_design"] = {"HeadLamp": "the blade's two ends, 0.08 tall", "Accent": "the blade's middle, 0.08 tall",
                             "blade": "one slot, x -%.2f .. %.2f; amber inside +-%.2f" % (xe, xe, xa)}
    return [], [outward(Part(R.reshape(-1, 3), tv, mi))]


def splitter_R10():
    """The prow's splitter: a dark blade under the raked nose face, its front edge under the leading edge's own V."""
    xs = np.linspace(-1.70, 1.70, 15)
    front = [(x, float(r10_cap_z(x)) + 0.03) for x in xs]
    zb = float(r10_cap_z(1.80)) + 0.80
    return [prism([(1.80, zb), (1.82, float(r10_cap_z(1.82)) + 0.20)] + front[::-1] +
                  [(-1.82, float(r10_cap_z(1.82)) + 0.20), (-1.80, zb)], 0.31, 0.50, "y", TRIM)]


def _r10_creases():
    c = {R10_COLS["T"]: -4.15, R10_COLS["E"]: -3.17, R10_COLS["S"]: -3.17, R10_COLS["B0"]: -3.17}
    if "E" in R10_SOFT:
        del c[R10_COLS["E"]]
    return c


FRONTS["R10"] = {
    "sections": r10_section,
    "stations": R10_STATIONS,
    "sweep": (0.0, R10_FAN[1], -R10_FAN[0], R10_FAN[0] - R10_TIP[0]), "sweep_linear": True,
    "tip_flat": 0.0, "tip_round": R10_FAN[2],
    "lean": (R10_LEAN, lambda x: r10_edge_y(x) - R10_LIP - R10_BLADE - 0.01, 0.35, R10_TIP[0], 1.30),
    "lean_cols": R10_COLS["W"],
    # hard: the keel (to where it has died into the cowl), the arrow's edges and the shoulder's top edge (to round 8's own)
    "creases_to": _r10_creases(),
    "rim": True, "stem": True,
    # (the arrow's corner beside the wheel's front: the inner slope folds there, across from its edge to the fender top's)
    "kinks": () if ("kink" in R10_SOFT or R10_LEAF) else (R10_P["arrow"][1][0],),
    "kink_cols": (R10_COLS["S"], R10_COLS["E"]),
    "dark_line": lambda x: r10_edge_y(x) - R10_LIP, "dark_end": R10_COLS["H"],
    "lights": lights_R10, "intake": lambda s: [], "splitter": splitter_R10,
}


def use_front(opt):
    """Build with a front option (A, B, C), or round 8's own front (None / NOW)."""
    global FRONT, NOSE_DARK
    FRONT = None if opt in (None, "NOW") else opt
    if FRONT:
        NOSE_DARK = FRONTS[FRONT].get("nose_dark", NOSE_DARK)


# ---------------------------------------------------------------- the cabin's furniture (seats, door cards, console, yoke column)

SEAT_X, RECLINE = 1.30, math.radians(18.0)
SEAT_ORIGIN = (0.88, 1.12)            # (y, z) where the seat back's front face meets the cushion


def seat_frame(x, v, w):
    """A point of the seat back: x across, v up the back, w behind its front face (the back leans RECLINE degrees)."""
    y0, z0 = SEAT_ORIGIN
    return (x, y0 + v * math.cos(RECLINE) - w * math.sin(RECLINE), z0 + v * math.sin(RECLINE) + w * math.cos(RECLINE))


def back_box(x0, x1, v0, v1, w0, w1, r, mi):
    """A rounded slab on the seat back: rounded in its (x, v) outline, extruded along w."""
    o = rrect(x0, x1, v0, v1, r, 2)
    rings = [[seat_frame(u, v, w) for u, v in o] for w in (w0, w1)]
    return loft_closed(rings, mi)


def seat_right():
    """The right-hand seat (the left one mirrored): a low cushion on the floor between two bolsters, a reclined back with
    side wings and a headrest, all one shell (union)."""
    c = SEAT_X
    parts = [prism(rrect(c - 0.58, c + 0.58, -0.40, 1.04, 0.12, 2), 0.70, 0.88, "y", INTERIOR),
             prism(rrect(c - 0.62, c - 0.42, -0.30, 1.00, 0.08, 2), 0.70, 1.08, "y", INTERIOR),
             prism(rrect(c + 0.42, c + 0.62, -0.30, 1.00, 0.08, 2), 0.70, 1.08, "y", INTERIOR),
             back_box(c - 0.56, c + 0.56, -0.05, 2.12, 0.0, 0.24, 0.14, INTERIOR),
             back_box(c - 0.62, c - 0.40, 0.15, 1.75, -0.16, 0.20, 0.08, INTERIOR),
             back_box(c + 0.40, c + 0.62, 0.15, 1.75, -0.16, 0.20, 0.08, INTERIOR),
             back_box(c - 0.30, c + 0.30, 2.08, 2.66, 0.02, 0.22, 0.12, INTERIOR)]
    s = parts[0]
    s = boolean(s, parts[1:], "UNION")
    return outward(weld(s))


def door_card_right():
    x0, x1 = CABIN_HALF - 0.12, CABIN_HALF + 0.03
    # (an x extrusion's outline is (y, z))
    card = prism(rrect(0.95, 2.45, -0.80, 2.20, 0.18, 3), x0, x1, "x", INTERIOR)
    rest = prism(rrect(1.70, 1.86, -0.15, 1.55, 0.06, 2), x0 - 0.16, x1, "x", INTERIOR)
    line = prism(rrect(2.29, 2.33, -0.62, 2.02, 0.015, 1), x0 - 0.02, x0 + 0.01, "x", ACCENT)
    return [card, rest, line]


def dash_line():
    return prism(rrect(DASH_TOP - 0.11, DASH_TOP - 0.07, CABIN_Z[1] - 0.02, CABIN_Z[1] + 0.015, 0.01, 1), -2.25, 2.25, "x", ACCENT)


def console():
    """The centre tunnel from the firewall back between the seats, a light line along its top."""
    body = prism(rrect(-0.26, 0.26, CABIN_Z[0] - 0.03, 1.40, 0.08, 3), 0.70, 1.30, "y", TRIM)
    line = prism(rrect(-0.035, 0.035, CABIN_Z[0] + 0.25, 1.25, 0.03, 1), 1.28, 1.32, "y", ACCENT)
    return [body, line]


YOKE_HUB = np.array((-1.30, 2.60, -0.36))
YOKE_TILT = math.radians(20.0)       # the yoke leans back 20 degrees (the Roadster's YOKE_CF: -20 about x)
YOKE_AXIS = np.array((0.0, -math.sin(YOKE_TILT), -math.cos(YOKE_TILT)))  # from the hub into the dash


def yoke_column():
    """The steering column stub from the dash's face toward the hub (the game draws its own yoke at the hub)."""
    def rod(d0, d1, r0, r1, n=14):
        return lathe([(0.0, d0), (r0, d0), (r1, d1), (0.0, d1)], n, [TRIM] * 3)
    parts = [rod(0.13, 0.80, 0.065, 0.065), rod(0.46, 0.70, 0.12, 0.19)]
    # lathe builds round +z: turn +z onto the column's axis (into the dash) and move to the hub
    zaxis = Vector((0, 0, 1))
    rot = np.array(zaxis.rotation_difference(Vector(YOKE_AXIS)).to_matrix())
    out = []
    for p in parts:
        q = Part(p.co @ rot.T + YOKE_HUB, p.tv, p.mi, p.sharp)
        out.append(outward(weld(q)))
    return out


def yoke_recess():
    """A shallow round scoop in the dash's face round the column, the yoke's clear zone."""
    d0, d1 = 0.52, 0.72
    p = lathe([(0.0, d0), (0.36, d0), (0.36, d1), (0.0, d1)], 24, [TRIM] * 3)
    rot = np.array(Vector((0, 0, 1)).rotation_difference(Vector(YOKE_AXIS)).to_matrix())
    return outward(weld(Part(p.co @ rot.T + YOKE_HUB, p.tv, p.mi)))


# ---------------------------------------------------------------- the build

CABIN_HALF = 2.56   # (not the column's 2.60 at its widest: coincident walls left the cut open)
COLUMN_INSET = 0.08
FRAME_W = 0.16
POINTS = {}   # the game's numbers worked out while building (outlets, the plate's patch)
GRID = []     # the half loft's vertex grid (stations x section points, ids before the weld) and its stations
SHELL = []    # the uncut half shell (the light-gap rays test where it is solid)
REF = []      # the uncut whole shell: the paint's shading is taken from it (shade_like_shell)


def counts(p):
    return {ROLES[k]: int((p.mi == k).sum()) for k in range(len(ROLES)) if (p.mi == k).any()}


def build():
    body = body_shell()
    SHELL[:] = [body]
    log("shell", len(body.tv))
    surf0 = bvh(join_parts([body, body.mirrored()]))  # the whole shell, for rays on both sides of the centre line
    glass, G = glass_house(surf0)
    # A: the cuts, on the whole (mirrored) shell: cut on the half shell, cutters that cross its centre plane left it open (the
    # exact solver then misjudged inside / outside in the later booleans and dropped whole parts). Right-hand cutters go in
    # with their mirror images; the small openings first, then the wells and the cove, the cabin last; one boolean each
    # (a many-operand boolean lost a cutter's faces, measured on the head lamps' lenses)
    tl, plate = tail_lights(surf0)
    fo = FRONTS.get(FRONT)
    if fo:
        # (round 9: a front option's lights: right-hand cutters (mirrored here) and whole ones across the centre line)
        nl, nose_whole = fo["lights"](surf0)
        intake, split = fo["intake"](surf0), fo["splitter"]()
    else:
        nl, nose_whole, intake, split = nose_lights(surf0), [], [mouth_cutter(surf0)], [splitter()]
    right = nl + [tl[1], swept_wheel((WHEEL_X, WHEEL_R, AXLE_F), TYRE_HW[0], STEER, TRIM),
                  swept_wheel((WHEEL_X, WHEEL_R, AXLE_R), TYRE_HW[1], 0.0, TRIM), cove_cutter()] + door_lines(surf0) + \
        [rear_vent(surf0)]
    # (round 6: no bonnet shut lines; the doors' lines are hairlines)
    cut = intake + nose_whole + [tl[0], tl[2], tl[3], diffuser()]
    cut += [q for c in right for q in (c, outward(c.mirrored()))] + cabin_cutters(surf0)
    whole = close_half(body)
    REF[:] = [whole]
    for c in cut:
        whole = boolean(whole, [c])
    # (the dark faces' flat runs merged; the re-triangulation can leave a doubled face where a wall's run meets the centre
    # line's seam: the weld drops it. The paint's flat facets are not dissolved: on the round-3 body's large planar panels
    # that left doubled faces and non-manifold edges)
    whole = weld(planar_dissolve(whole, keep=(PAINT, ACCENT, HEAD, TAIL)), 1e-3)   # (1e-6 left 3 open edges at a brow;
                                                                                    # round 6: 1e-4 left 6 at the tail lamps)
    log("A: cut", len(whole.tv), counts(whole), quality(whole))
    # B: the parts joined on, each a closed solid (the union drops what is buried in the body). One boolean per part: in one
    # multi-operand boolean the exact solver dropped the later parts (measured: the seats vanished)
    rings, holes, exits = outlet_parts(surf0)
    seat = seat_right()
    add = split + [seat, seat.mirrored()]      # (round 6: the intake is a thin slot: no vane)
    for p in door_card_right():
        add += [p, p.mirrored()]
    add += console() + [dash_line()] + tail_fins(surf0)
    for p in add:
        whole = boolean(whole, [p], "UNION")
    log("B: joined", len(whole.tv), counts(whole))
    # C: the asymmetric / second cuts: the outlet holes, the yoke's recess (driver's side only)
    for p in holes + [yoke_recess()]:
        whole = boolean(whole, [p])
    # D: the yoke's column stub, standing out of its recess
    for p in yoke_column():
        whole = boolean(whole, [p], "UNION")
    whole = planar_dissolve(whole, keep=(PAINT, ACCENT, HEAD, TAIL, INTERIOR))
    q = quality(whole)
    log("C: done", len(whole.tv), counts(whole), q)
    if q["open_edges"] or q["non_manifold_edges"]:
        raise SystemExit("CHECK FAILED: the body is not closed: %s" % q)
    POINTS.update(exits=exits, plate=plate)
    # the greenhouse's glass and its frame strips stay separate closed parts set onto the glass and the body: joined by a
    # boolean, a strip split the body's faces along its whole edge (measured: about 1,550 more triangles per strip)
    # (round 4: the C-pillars, closed solids standing in the body: the depth test draws one clean line where each leaves
    # the haunch's crest (a union split the body's faces along it: about 390 more triangles a side); the backers closing
    # the rear door slots likewise)
    extra = []      # (round 6: no sails (the canopy is all glass behind the doors), no door slots to back)
    car = weld(join_parts([whole, glass] + gh_frames(G) + extra + rings), 1e-6)
    # (a cut can leave a sliver whose area Blender's own test, in single precision, does not catch: dropped here)
    co, tv = car.co, car.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keep = area >= 1e-9
    car = Part(co, tv[keep], car.mi[keep], car.sharp)
    return car, body

# ---------------------------------------------------------------- roles and normals

def split_roles(car):
    out = {}
    for k, role in enumerate(ROLES):
        sel = car.mi == k
        if not sel.any():
            continue
        tv = car.tv[sel]
        used = np.unique(tv)
        remap = np.full(len(car.co), -1); remap[used] = np.arange(len(used))
        sharp = car.sharp[(remap[car.sharp] >= 0).all(1)] if len(car.sharp) else car.sharp
        out[role] = Part(car.co[used], remap[tv], car.mi[sel], remap[sharp] if len(sharp) else ())
    return out


def finish(part, name):
    """A finished mesh object: smooth by angle, designed creases hard, face-area weighted normals; the paint takes the
    uncut shell's own shading (shade_like_shell)."""
    ob = to_object(part, name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE), keep_sharp_edges=True)
    if not name.endswith("Paint"):
        # (face-area weighted normals keep the flat trim panels flat; on the lofted paint, whose faces vary in size, they
        # rippled the highlights)
        ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = name
    me.materials.clear()
    if name.endswith("Paint") and REF:
        log("paint shaded like the uncut shell", shade_like_shell(ob))
    return ob


SHADING = []


def shell_shading():
    """The uncut whole shell's own smooth shading (by angle, its designed creases hard): a BVH over its triangles, their
    corners and their corner normals, in the game frame. Made once."""
    if not SHADING:
        ob = to_object(REF[0], "shell_shading")
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True); bpy.context.view_layer.objects.active = ob
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE), keep_sharp_edges=True)
        me = ob.data
        me.calc_loop_triangles()
        co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = b2g(co.reshape(-1, 3))
        cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn); cn = b2g(cn.reshape(-1, 3))
        lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
        lt = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", lt); lt = lt.reshape(-1, 3)
        SHADING[:] = [BVHTree.FromPolygons(co.tolist(), lv[lt].tolist()), co[lv[lt]], cn[lt]]
        drop(ob)
    return SHADING


def barycentric(t, p):
    a, b, c = t
    v0, v1, v2 = b - a, c - a, p - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-18:
        return np.full(3, 1 / 3)
    v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    l = np.clip(np.array((1 - v - w, v, w)), 0.0, None)
    return l / l.sum()


def shade_like_shell(ob, tol=2e-3):
    """The paint's normals: where a face lies on the uncut shell, each corner takes the shell's own smooth normal at that
    point (the cuts re-triangulate the surface round every opening into long thin fans; their own smooth normals rippled
    the highlights at the tail's corners and round the nose's light blade). Faces off the shell (the cove's walls) keep
    theirs. The OBJ carries the normals (the uploader sets them per face corner)."""
    tree, tri, nrm = shell_shading()
    me = ob.data
    nl = len(me.loops)
    lv = np.empty(nl, "i4"); me.loops.foreach_get("vertex_index", lv)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = b2g(co.reshape(-1, 3))
    cn = np.empty(nl * 3); me.corner_normals.foreach_get("vector", cn); cn = b2g(cn.reshape(-1, 3))
    ls = np.empty(len(me.polygons), "i4"); me.polygons.foreach_get("loop_start", ls)
    lt = np.empty(len(me.polygons), "i4"); me.polygons.foreach_get("loop_total", lt)
    out, on = cn.copy(), 0
    for s, k in zip(ls, lt):
        ids = np.arange(s, s + k)
        P = co[lv[ids]]
        fn = np.cross(P[1] - P[0], P[2] - P[0])
        if np.linalg.norm(fn) < 1e-12:
            continue
        fn /= np.linalg.norm(fn)
        h = tree.find_nearest(Vector(P.mean(0)))
        if h[0] is None or h[3] > tol or fn @ np.array(h[1]) < 0.9:
            continue
        new = []
        for q in P:
            # (of the shell's triangles within reach, the one facing as this face does: a corner on a designed crease takes
            # its own side's normal)
            best = max(((fn @ np.array(f), i, np.array(loc)) for loc, f, i, d in tree.find_nearest_range(Vector(q), tol)),
                       key=lambda b: b[0], default=None)
            if best is None or best[0] < 0.7:
                break
            v = barycentric(tri[best[1]], best[2]) @ nrm[best[1]]
            new.append(v / np.linalg.norm(v))
        else:
            out[ids] = new
            on += 1
    me.normals_split_custom_set([tuple(v) for v in g2b(out)])
    return {"faces_on_shell": on, "faces": int(len(ls))}


# ---------------------------------------------------------------- renders

LOOK = {  # role: (sRGB, roughness, emission, metallic)
    "Paint": ((128, 129, 132), 0.32, 0.0, 0.15),
    "Trim": ((30, 31, 35), 0.55, 0.0, 0.0),
    "Accent": ((255, 128, 24), 0.4, 3.0, 0.0),       # warm amber-orange
    "HeadLamp": ((236, 243, 255), 0.3, 4.0, 0.0),
    "TailLamp": ((200, 16, 24), 0.3, 4.0, 0.0),
    "Glass": ((24, 26, 30), 0.05, 0.0, 0.0),          # the game's dark glass
    "Interior": ((150, 92, 52), 0.6, 0.0, 0.0),       # saddle tan
}
COLOUR_PAINT = (176, 148, 104)   # the car's own colour: a deep warm champagne (round 4: (214, 196, 160) came out pale cream
                                 # under Roblox's strong sun; this reads as champagne there; the Roadster is silver)
GLASS_ALPHA = 0.80   # opacity: the game's glass is Transparency 0.2, Reflectance 0.26 (Visuals.lua GLASS_T)
COLOURS = (COLOUR_PAINT, (196, 26, 32), (26, 50, 132), (20, 20, 22))   # colours.png: its own, bright red, deep blue, black


def material(name, rgb, rough=0.5, glow=0.0, alpha=1.0, metallic=0.0):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin_ = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin_, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        if "Specular IOR Level" in b.inputs:       # (the game's glass reflects: Reflectance 0.26)
            b.inputs["Specular IOR Level"].default_value = 1.0
        m.surface_render_method = "BLENDED"
        # (culling on, EEVEE dropped the open glass skin seen from outside: the renders showed no glass at all; with the
        # overlap off only the nearest layer is drawn)
        m.use_backface_culling = False
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin_, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    try:
        sc.view_settings.view_transform = "AgX"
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
    floor = to_object(Part([(-80, 0, 80), (80, 0, 80), (80, 0, -80), (-80, 0, -80)], [(0, 1, 2), (0, 2, 3)], 0), "floor")
    floor.data.materials.clear(); floor.data.materials.append(material("floor", (150, 154, 160), 0.9))
    floor["keep"] = True
    ng = bpy.data.node_groups.new("comp", "CompositorNodeTree")
    sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    gl.inputs["Type"].default_value = "Bloom"
    gl.inputs["Threshold"].default_value = 1.0
    gl.inputs["Strength"].default_value = 0.5
    gl.inputs["Size"].default_value = 0.5
    out = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs[0], out.inputs[0])
    return cam


VIEWS = {  # camera direction from the target in Blender's frame (x right, y = the nose, z up), lens mm, frame fill
    "front3q": ((0.75, 1.0, 0.5), 50, 0.86),
    "rear3q": ((-0.75, -1.0, 0.5), 50, 0.86),
    "side": ((1.0, 0.0, 0.0), 50, 0.9),
    "top": ((0.0, 0.0, 1.0), 50, 0.9),
    "front": ((0.0, 1.0, 0.06), 50, 0.9),
    "rear": ((0.0, -1.0, 0.06), 50, 0.9),
    "low3q": ((0.85, 1.0, 0.12), 40, 0.9),
    "above3q": ((0.55, 0.7, 1.0), 50, 0.86),
}


def shoot(cam, obs, view, path, frame, res=(1280, 960)):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    d, lens, fill = VIEWS[view]
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not (o.get("keep") and d[2] >= 0)
    d = Vector(d).normalized()
    cam.data.lens = lens
    cam.data.sensor_fit = "AUTO"
    if view == "top":
        rot = Matrix.Rotation(-math.pi / 2, 3, "Z").to_euler()
    else:
        rot = (-d).to_track_quat("-Z", "Y").to_euler()
    tan_x = math.tan(cam.data.angle / 2); tan_y = tan_x * res[1] / res[0]
    inv = rot.to_matrix().transposed()
    lo, hi = frame
    centre = (lo + hi) / 2
    corners = [Vector((x, y, z)) - centre for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    dist = max(max(abs(c.x) / (fill * tan_x), abs(c.y) / (fill * tan_y)) + c.z for c in (inv @ p for p in corners))
    cam.location = centre + rot.to_matrix() @ Vector((0, 0, 1)) * dist
    cam.rotation_euler = rot
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def wheel_standins():
    """Where the game's wheels go, drawn like them (never exported): the Roadster's wheel scaled to r 1.35 (Visuals.lua's
    WHEEL_MESHES: tyre 2.6 across at r 1.3, rim lip 2.21, a light disc, six wide gloss-black bars, a dark cap 0.41 across).
    Slots: 0 tyre, 1 the light disc, 2 the bars and cap."""
    k = WHEEL_R / 1.3
    out = []
    for z, hw in ((AXLE_F, TYRE_HW[0]), (AXLE_R, TYRE_HW[1])):
        r_lip = 1.105 * k
        tyre = lathe([(r_lip, -hw), (WHEEL_R - 0.07, -hw), (WHEEL_R, -hw + 0.09), (WHEEL_R, hw - 0.09),
                      (WHEEL_R - 0.07, hw), (r_lip, hw), (r_lip, -hw)], 36, [0] * 6, axis="x")
        disc = lathe([(0.0, hw - 0.03), (r_lip, hw - 0.03)], 36, [1], axis="x")
        parts = [tyre, disc, lathe([(0.0, hw + 0.04), (0.205 * k, hw + 0.04)], 16, [2], axis="x")]
        for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
            bar = box_part((hw - 0.04, 0.20, -0.11), (hw + 0.025, 0.97 * k, 0.11), 2)
            c, s = math.cos(a), math.sin(a)
            co = bar.co.copy()
            co[:, 1], co[:, 2] = c * bar.co[:, 1] - s * bar.co[:, 2], s * bar.co[:, 1] + c * bar.co[:, 2]
            parts.append(Part(co, bar.tv, bar.mi))
        right = join_parts(parts).moved((WHEEL_X, WHEEL_R, z))
        out += [right, right.mirrored()]
    return join_parts(out)


def show(car_obs, cam, views, prefix, paint=None, extra=(), frame=None, res=(1280, 960)):
    for r, ob in car_obs.items():
        rgb, rough, glow, metal = LOOK[r]
        if r == "Paint" and paint:
            rgb = paint
        m = material("%s_%s" % (prefix, r), rgb, rough, glow, GLASS_ALPHA if r == "Glass" else 1.0, metal)
        ob.data.materials.clear(); ob.data.materials.append(m)
        ob.visible_shadow = r != "Glass"
    obs = list(car_obs.values()) + list(extra)
    if frame is None:
        co = np.vstack([np.array([ob.matrix_world @ v.co for v in ob.data.vertices]) for ob in car_obs.values()])
        frame = (Vector(co.min(0)), Vector(co.max(0)))
    out = []
    for v in views:
        out.append(shoot(cam, obs, v, os.path.join(REN, "%s%s.png" % (prefix, v)), frame, res))
    return out


def silhouette_shot(cam, objs, path, frame):
    """The car black on white, side on: the brief's test that the shape alone says 'future car'."""
    sc = bpy.context.scene
    bg = sc.world.node_tree.nodes["Background"].inputs["Color"]
    old_bg, old_vt, old_look = tuple(bg.default_value), sc.view_settings.view_transform, sc.view_settings.look
    bg.default_value = (1, 1, 1, 1)
    sc.view_settings.view_transform = "Standard"
    black = material("silhouette_black", (0, 0, 0), 1.0)
    bs = black.node_tree.nodes["Principled BSDF"]
    if "Specular IOR Level" in bs.inputs:
        bs.inputs["Specular IOR Level"].default_value = 0.0
    saved = [(o, [s.material for s in o.material_slots]) for o in objs]
    for o in objs:
        for s in o.material_slots:
            s.material = black
    floor = sc.objects.get("floor")
    keep = floor.get("keep") if floor else None
    if floor:
        floor["keep"] = False
    try:
        out = shoot(cam, objs, "side", path, frame)
    finally:
        for o, mats in saved:
            for s, m in zip(o.material_slots, mats):
                s.material = m
        bg.default_value = old_bg
        sc.view_settings.view_transform = old_vt
        try:
            sc.view_settings.look = old_look
        except TypeError:
            pass
        if floor:
            floor["keep"] = keep
    return out


def standin_objects():
    w = to_object(wheel_standins(), "wheels_standin")
    # (slots set in place: clearing the slots would put every face on the first one)
    w.data.materials[0] = material("standin_tyre", (22, 22, 24), 0.8)
    w.data.materials[1] = material("standin_disc", (228, 230, 234), 0.35, metallic=0.3)
    w.data.materials[2] = material("standin_bars", (22, 23, 27), 0.25, metallic=0.6)
    return [w]


# ---------------------------------------------------------------- the seated dummy (renders and the fit check; never exported)

HIP = np.array((1.10, 0.62))     # (y, z) of the hip joint: the game's seat (hips at z 0.60, the cushion's top 0.88)
HEAD_TOP = 3.83                  # a seated avatar's head top (the game scales a taller one down: VehicleService MaxHead)
TORSO_U = np.array((0.0, math.cos(RECLINE), math.sin(RECLINE)))     # up the reclined torso
TORSO_B = np.array((0.0, -math.sin(RECLINE), math.cos(RECLINE)))    # out of its back


def obox(centre, axes, half, mi=0):
    """An oriented box Part: centre, three unit axes (rows: x, y, z of the box), half sizes."""
    b = box_part(-np.asarray(half, float), np.asarray(half, float), mi)
    return Part(b.co @ np.asarray(axes, float) + np.asarray(centre, float), b.tv, b.mi)


def dummy_boxes(sx):
    """The seated dummy at the seat x = sx * SEAT_X: {name: (centre, axes, half)}. Torso 2.0 wide (shoulders to +-2.3 at the
    seats), head 1.1 with its top at HEAD_TOP, the legs to the floor at z -2.2."""
    x = sx * SEAT_X
    I = np.eye(3)
    hip = np.array((x, HIP[0], HIP[1]))
    T = np.array(((1.0, 0, 0), TORSO_U, TORSO_B))
    shin = np.array((0.0, -0.53, -0.85)) / np.linalg.norm((0.0, -0.53, -0.85))
    S = np.array(((1.0, 0, 0), shin, np.cross((1.0, 0, 0), shin)))
    boxes = {
        "pelvis": ((x, 1.12, 0.62), I, (0.95, 0.26, 0.50)),
        "thighs": ((x, 1.22, -0.30), I, (0.90, 0.24, 0.85)),
        "shins": ((x, 1.06, -1.48), S, (0.88, 0.36, 0.20)),
        "feet": ((x, 0.90, -1.95), I, (0.88, 0.13, 0.26)),
        "torso": (hip + TORSO_U * 0.95, T, (1.0, 0.95, 0.45)),
        "head": ((x, HEAD_TOP - 0.55, 1.12), I, (0.55, 0.55, 0.55)),
    }
    if sx < 0:  # the driver's arms reach the yoke's grips
        for s in (-1, 1):
            sh = np.array((x + s * 0.80, 2.72, 1.05))
            el = np.array((x + s * 0.62, 2.05, 0.35))
            hand = YOKE_HUB + np.array((s * 0.40, -0.02, 0.0))
            for name, a, b in (("upper%d" % s, sh, el), ("fore%d" % s, el, hand)):
                d = (b - a) / np.linalg.norm(b - a)
                side = np.cross(d, (1.0, 0, 0)); side /= np.linalg.norm(side)
                boxes[name] = ((a + b) / 2, np.array((np.cross(side, d), d, side)), (0.18, np.linalg.norm(b - a) / 2, 0.18))
    return boxes


def dummy_part():
    return join_parts([obox(*v) for sx in (-1, 1) for v in dummy_boxes(sx).values()])


def box_points(centre, axes, half, step=0.06):
    """Points over an oriented box's surface, about `step` apart."""
    c, A, h = np.asarray(centre, float), np.asarray(axes, float), np.asarray(half, float)
    pts = []
    for k in range(3):
        i, j = [m for m in range(3) if m != k]
        u = np.linspace(-h[i], h[i], max(2, int(2 * h[i] / step) + 1))
        v = np.linspace(-h[j], h[j], max(2, int(2 * h[j] / step) + 1))
        U, V = np.meshgrid(u, v)
        for s in (-1, 1):
            q = np.zeros((U.size, 3)); q[:, i], q[:, j], q[:, k] = U.ravel(), V.ravel(), s * h[k]
            pts.append(q @ A + c)
    return np.vstack(pts)


# ---------------------------------------------------------------- measurements (game frame)

def surface_points(co, tv, step):
    a, b, c = co[tv[:, 0]], co[tv[:, 1]], co[tv[:, 2]]
    k = np.ceil(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1)) / step).astype(int)
    out = []
    for n in np.unique(np.maximum(k, 1)):
        m = np.maximum(k, 1) == n
        i, j = (g.ravel() for g in np.meshgrid(np.arange(n + 1), np.arange(n + 1)))
        u, v = (i[i + j <= n] / n)[None, :, None], (j[i + j <= n] / n)[None, :, None]
        out.append((a[m][:, None] * (1 - u - v) + b[m][:, None] * u + c[m][:, None] * v).reshape(-1, 3))
    return np.vstack(out)


def nearest(tree, pts):
    return np.array([tree.find_nearest(Vector(p))[3] for p in pts])


def seat_fit(roles):
    """The seated dummies against everything but the seats and door cards (Interior): the least distance of the head and of
    the shoulders (the torso box's top 0.8) to the body, glass and dash; the canopy's height over both seats."""
    # (the cabin's shell: paint, trim (tub, dash, console) and glass; the seats, door cards and their light lines are furniture)
    shell = bvh(join_parts([p for r, p in roles.items() if r in ("Paint", "Trim", "Glass")]))
    out = {}
    for sx, name in ((-1, "driver"), (1, "passenger")):
        B = dummy_boxes(sx)
        c, A, h = B["torso"]
        shoulders = (np.asarray(c) + TORSO_U * 0.55, A, (h[0], 0.40, h[2]))
        head = nearest(shell, box_points(*B["head"]))
        sh = nearest(shell, box_points(*shoulders))
        x = sx * SEAT_X
        roof = []
        for dx in (-0.6, 0.0, 0.6):
            for z in np.linspace(0.55, 1.75, 7):
                hit = shell.ray_cast(Vector((x + dx, 3.0, z)), Vector((0, 1, 0)))
                roof.append(hit[0].y if hit[0] is not None else 99.0)
        out[name] = {"head_least_distance": round(float(head.min()), 3), "shoulders_least_distance": round(float(sh.min()), 3),
                     "canopy_inner_over_seat_least_y": round(float(min(roof)), 3),
                     "head_top_y": HEAD_TOP, "shoulder_outer_x": round(abs(x) + 1.0, 3)}
    return out


def tyre_sdf(q, hw):
    """Signed distance from points q (wheel frame: axle along x) to a solid tyre of radius WHEEL_R, half width hw."""
    d = np.c_[np.abs(q[:, 0]) - hw, np.hypot(q[:, 1], q[:, 2]) - WHEEL_R]
    return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)


def wheel_clearance(roles):
    """Every body mesh against the game's tyre at each corner: at rest, steered +-STEER (fronts), and raised; the rise at
    which a tyre first touches (the arch limit)."""
    body = [p for r, p in roles.items() if r != "Glass"]
    pts_all = np.vstack([surface_points(p.co, p.tv, 0.03) for p in body])
    out, touch = {}, []
    for name, (x, z, hw, steer) in {"FL": (-WHEEL_X, AXLE_F, TYRE_HW[0], STEER), "FR": (WHEEL_X, AXLE_F, TYRE_HW[0], STEER),
                                     "RL": (-WHEEL_X, AXLE_R, TYRE_HW[1], 0.0), "RR": (WHEEL_X, AXLE_R, TYRE_HW[1], 0.0)}.items():
        c = np.array((x, WHEEL_R, z))
        pts = pts_all[np.linalg.norm(pts_all - c, axis=1) < WHEEL_R + 1.4] - c
        angles = np.linspace(-steer, steer, 17) if steer else [0.0]

        def least(rise):
            best = 9e9
            for a in angles:
                ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
                q = np.c_[pts[:, 0] * ca + pts[:, 2] * sa, pts[:, 1] - rise, -pts[:, 0] * sa + pts[:, 2] * ca]
                best = min(best, float(tyre_sdf(q, hw).min()))
            return best
        rest0 = float(tyre_sdf(pts, hw).min())
        rise = 0.0
        while least(rise + 0.01) > 0.0 and rise < 0.6:
            rise += 0.01
        touch.append(rise)
        out[name] = {"at_rest": round(rest0, 3), "least_over_steering": round(least(0.0), 3),
                     "touch_rise": round(rise, 2)}
    out["arch"] = round(WHEEL_R + min(touch) - 0.02, 2)   # (0.02 short of the first touch)
    return out


def deck_height(tree, x, z):
    h = tree.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
    return h[0].y if h[0] is not None else -9.0


WING_AT = np.array((0.0, 2.68, 7.00))   # (round 6: on the tail's dome; the endplates hang beside its rolling shoulders)
_OLD_WING_NOTE = None                   # (round 4: the gutters swing out to the endplates by z 6.5, behind the rear arch's top:
                                        # further back, the endplates' footprint would meet the tail's taper at z 7.6)
WING_W = 4.6      # the game's wing span here: the raised lid (3.7 wide) narrower than the span, the endplates hanging in the
                  # gutters either side of it, as on the Roadster (the coordinator's Studio test, round 2: they dug 0.104 into
                  # a deck as wide as the span)


def wing_pad(roles):
    """The game's wing over the deck lid (the coordinator's numbers, with his Studio correction): stowed blade x +-w/2,
    z +-0.45 over `at` (the deck never above `at`); posts at x +-1.65 * w / 6.9, z +0.05 .. +0.25 (the deck within 0.15 of
    `at`); with the wing OUT the endplates' feet reach 0.105 under `at`.y over x +-(w/2 + 0.05 .. 0.25), z +-0.45: the deck
    there must leave 0.1 of air (at most `at`.y - 0.205)."""
    tree = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    s = WING_W / 6.9
    blade = [deck_height(tree, x, z) for x in np.linspace(-WING_W / 2, WING_W / 2, 33)
             for z in np.linspace(WING_AT[2] - 0.45, WING_AT[2] + 0.45, 10)]
    posts = [deck_height(tree, sx * 1.65 * s, z) for sx in (-1, 1) for z in np.linspace(WING_AT[2] + 0.05, WING_AT[2] + 0.25, 5)]
    plates = [deck_height(tree, sx * (WING_W / 2 + dx), z) for sx in (-1, 1) for dx in np.linspace(0.05, 0.25, 5)
              for z in np.linspace(WING_AT[2] - 0.45, WING_AT[2] + 0.45, 7)]
    foot = WING_AT[1] - 0.105
    flat = [x for x in np.linspace(0, 3, 301) if abs(deck_height(tree, x, WING_AT[2]) - WING_AT[1]) < 0.01]
    return {"at": WING_AT.round(3).tolist(), "normal": [0, 1, 0], "width": WING_W,
            "deck_highest_under_stowed_blade": round(max(blade) - WING_AT[1], 4),
            "posts_x": round(1.65 * s, 3), "posts_deck_offset": [round(min(posts) - WING_AT[1], 4), round(max(posts) - WING_AT[1], 4)],
            "endplates_x": [round(WING_W / 2 + 0.05, 3), round(WING_W / 2 + 0.25, 3)], "endplate_foot_y": round(foot, 3),
            "deck_highest_under_endplates": round(max(plates), 3), "air_under_endplates": round(foot - max(plates), 3),
            "lid_half_width_at_at": round(max(flat) if flat else 0.0, 2)}


def inside_solid(tree, p):
    """Whether point p is inside the closed parts of tree (ray parity straight up)."""
    n, o, d = 0, Vector(p), Vector((0.0, 1.0, 0.0))
    while True:
        h = tree.ray_cast(o, d)
        if h[0] is None:
            return n % 2 == 1
        n += 1
        o = h[0] + d * 1e-5


def yoke_clear(roles):
    """The game's yoke turning +-75 degrees at the hub (the coordinator's numbers): a disc 0.92 across, here taken from
    0.275 in front of the hub to 0.55 behind it along the column, must be free of the car. (The column stub standing in its
    middle, r <= 0.20 from 0.10 behind the hub, is ours on purpose.)"""
    tree = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    a = YOKE_AXIS / np.linalg.norm(YOKE_AXIS)
    u1 = np.array((1.0, 0.0, 0.0))
    u2 = np.cross(a, u1)
    least, n_in, n = 9.0, 0, 0
    for t in np.linspace(-0.275, 0.55, 23):
        for r in np.linspace(0.0, 0.46, 9):
            if t >= 0.10 and r <= 0.20:
                continue
            for ph in np.linspace(0, 2 * math.pi, 36, endpoint=False):
                q = YOKE_HUB + a * t + r * (math.cos(ph) * u1 + math.sin(ph) * u2)
                least = min(least, tree.find_nearest(Vector(q))[3])
                n_in += inside_solid(tree, q)
                n += 1
    return {"points": n, "points_inside_the_car": int(n_in), "least_distance": round(least, 3)}


def fp_view(roles, nx=96, ny=54):
    """The driver's first-person view (the eye, 8 degrees down, 70-degree vertical field, 16:9; the game hides the glass):
    of the rays in the view's lower half, the share stopped by the front fenders (ahead of the cowl, |x| over the bonnet's
    edge), by the bonnet and nose, by the cabin (dash, pillars), and the share reaching the road ahead."""
    tree = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    eye = np.array((-SEAT_X, 3.45, 1.05))
    pitch = math.radians(-8.0)
    fwd = np.array((0.0, math.sin(pitch), -math.cos(pitch)))
    right = np.array((1.0, 0.0, 0.0))
    up = np.cross(right, fwd)
    xV = curves(BODY)["xV"]
    ty = math.tan(math.radians(35.0))
    tx = ty * 16 / 9
    n = {"fenders": 0, "bonnet": 0, "cabin": 0, "road": 0}
    total = 0
    for j in range(ny // 2):                                  # the lower half: v from 0 down to -1
        v = -(j + 0.5) / (ny // 2)
        for i in range(nx):
            u = (i + 0.5) / nx * 2 - 1
            d = fwd + right * u * tx + up * v * ty
            d /= np.linalg.norm(d)
            h = tree.ray_cast(Vector(eye), Vector(d), 60.0)
            total += 1
            if h[0] is None:
                n["road"] += 1
            elif h[0].z > -2.45:
                n["cabin"] += 1
            elif abs(h[0].x) > float(xV(h[0].z)) + 0.05:
                n["fenders"] += 1
            else:
                n["bonnet"] += 1
    out = {k: round(c / total, 3) for k, c in n.items()}
    out.update(road_rays=int(n["road"]), rays=int(total))
    # the upper half: the header (the roof's front edge over the windscreen) and the rest of the frame (A-pillars, rails)
    up_n = {"header": 0, "pillars_and_rails": 0, "clear": 0}
    hz = GH_Z[1]
    for j in range(ny // 2):
        v = (j + 0.5) / (ny // 2)
        for i in range(nx):
            u = (i + 0.5) / nx * 2 - 1
            d = fwd + right * u * tx + up * v * ty
            d /= np.linalg.norm(d)
            h = tree.ray_cast(Vector(eye), Vector(d), 60.0)
            if h[0] is None:
                up_n["clear"] += 1
            elif h[0].y > 3.7 and abs(h[0].z - hz) < 0.45 and abs(h[0].x) < GH["xe"][GH["z"].index(hz)] - 0.10:
                up_n["header"] += 1
            else:
                up_n["pillars_and_rails"] += 1
    out.update({"upper_" + k: round(c / total, 3) for k, c in up_n.items()})
    return out


def dash_limit(roles):
    tree = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    hs = [tree.ray_cast(Vector((x, 3.3, z)), Vector((0, -1, 0)))[0] for x in np.linspace(-1.9, -0.7, 13)
          for z in np.linspace(-1.10, -0.95, 4)]
    return round(max(h.y for h in hs if h is not None), 3)


def mirror_misses(part):
    """Left-right symmetry of the shape: how many vertices have their mirror image off the mesh's surface by more than
    1e-3, and the largest such distance (a join can split an edge on one side only: a vertex test would count that)."""
    tree = bvh(part)
    d = np.array([tree.find_nearest(Vector((-p[0], p[1], p[2])))[3] for p in part.co])
    return int((d > 1e-3).sum()), round(float(d.max()), 5)


def quality(part):
    co, tv = part.co, part.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keys = {tuple(sorted(t)) for t in tv.tolist()}
    used = np.zeros(len(co), bool); used[tv.ravel()] = True
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1)
    _, cnt = np.unique(e[:, 0] * (len(co) + 1) + e[:, 1], return_counts=True)
    return {"tris": int(len(tv)), "degenerate": int((area < 1e-9).sum()), "doubled": int(len(tv) - len(keys)),
            "unused_vertices": int((~used).sum()), "open_edges": int((cnt == 1).sum()), "non_manifold_edges": int((cnt > 2).sum())}


def light_gaps(roles, shell):
    """Rays straight across and straight up through the car where the uncut shell is solid: each must meet the finished car
    (glass counts across, not from below)."""
    car = bvh(join_parts(list(roles.values())))
    opaque = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    sh = bvh(join_parts([shell, shell.mirrored()]))
    across = up = n_a = n_u = 0
    at_a, at_u = [], []
    for z in np.arange(-8.3, 8.31, 0.1):
        for y in np.arange(0.40, 3.0, 0.1):
            if sh.ray_cast(Vector((-20.0, y, z)), Vector((1, 0, 0)))[0] is None:
                continue
            n_a += 1
            if car.ray_cast(Vector((-20.0, y, z)), Vector((1, 0, 0)))[0] is None:
                across += 1; at_a.append((round(y, 2), round(z, 2)))
        for x in np.arange(-3.4, 3.41, 0.1):
            # (not under the wheel arches: there the arch opening is meant to show the tyre)
            if abs(x) > 1.4 and (abs(z - AXLE_F) < 1.85 or abs(z - AXLE_R) < 1.75):
                continue
            zr = z
            if FRONT == "R10" and abs(x) <= R10_CAP and abs(z - float(r10_cap_z(x))) < 0.004:
                zr = z + 0.012      # (the ray would run in the nose face's own plane: tested a hair behind it)
            if sh.ray_cast(Vector((x, -5.0, zr)), Vector((0, 1, 0)))[0] is None:
                continue
            n_u += 1
            if opaque.ray_cast(Vector((x, -5.0, zr)), Vector((0, 1, 0)))[0] is None:
                up += 1; at_u.append((round(x, 2), round(z, 2)))
    return {"across_tested": n_a, "across_through": across, "across_at": at_a[:6],
            "up_tested": n_u, "up_through": up, "up_at": at_u[:6]}


# ---------------------------------------------------------------- the game's numbers

def plan_half_width(tree, y, z):
    h = tree.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))
    return h[0].x if h[0] is not None else 0.0


def game_numbers(roles, wc, wp):
    body = [p for r, p in roles.items() if r != "Glass"]
    allp = join_parts(list(roles.values()))
    lo, hi = allp.co.min(0), allp.co.max(0)
    # the row's size: (W, H, L) of the visual with the game's wheels on, standing on y = 0 (H = the roof's peak)
    size = np.array((max(hi[0] - lo[0], 2 * (WHEEL_X + TYRE_HW[1])), hi[1], hi[2] - lo[2])).round(3)
    tree = bvh(join_parts(body))
    # the underglow's outline (CosmeticTiers.kitOf), measured as the first Solara's rows\Solara.lua did, on the uncut shell
    # (the arch openings are not the car's plan)
    shell = bvh(join_parts([SHELL[0], SHELL[0].mirrored()]))
    zs_plan = np.arange(-9.0, 8.41, 0.05)       # (round 10: from ahead of the longer nose)
    xs_plan = [max(plan_half_width(shell, y, z) for y in np.arange(0.5, 3.21, 0.1)) for z in zs_plan]
    half_x = round(max(xs_plan), 2)
    nose = float(min(z for z, x in zip(zs_plan, xs_plan) if x > 0.05))
    side0, side1 = AXLE_F + 1.56 + 0.15, AXLE_R - 1.48 - 0.15
    narrow = min(plan_half_width(tree, 0.6, z) for z in np.linspace(side0, side1, 30))
    under = min(deck_height_from_below(tree, x, z) for x in (2.4, 2.6) for z in np.linspace(side0, side1, 30))
    nose_y = deck_height_from_below(tree, 0.0, lo[2] + 0.75)
    def holds(r, zc, s):
        # (the arc's two tangent ends never fit a rounded plan: from 20 degrees off the side to 15 off the end)
        return all(half_x - r + r * math.cos(th) <= float(np.interp(zc + s * r * math.sin(th), zs_plan, xs_plan)) + 1e-3
                   for th in np.linspace(math.radians(20), math.radians(75), 12))
    # the largest round each end of the plan holds; the smaller of the two
    corner = min(max([r for r in np.arange(0.5, 3.01, 0.05) if holds(r, nose + r, -1)], default=0.5),
                 max([r for r in np.arange(0.5, 3.01, 0.05) if holds(r, float(hi[2]) - r, 1)], default=0.5))
    glow = {"halfX": half_x, "front": round(nose, 2), "back": round(float(hi[2]), 2), "corner": round(float(corner), 2),
            "sillX": round(narrow - 0.3, 2), "sillY": round(under - 0.05, 2), "endY": round(nose_y - 0.05, 2),
            "noseW": round(2 * plan_half_width(tree, 0.6, lo[2] + 0.75) - 0.2, 2),
            "tailW": round(2 * plan_half_width(tree, 1.0, hi[2] - 0.40) - 0.2, 2), "tailZ": round(float(hi[2]) - 0.40, 2),
            "sideZ0": round(side0, 2), "sideZ1": round(side1, 2), "trailX": WHEEL_X, "trailZ": round(AXLE_R + 0.55, 2)}
    exits = POINTS["exits"]
    plate_c, plate_n = POINTS["plate"]
    return {
        "size": size.tolist(),
        "wheels": [{"corner": k, "at": [round(sx * WHEEL_X, 3), WHEEL_R, z], "radius": WHEEL_R, "steer": k[0] == "F"}
                   for k, sx, z in (("FL", -1, AXLE_F), ("FR", 1, AXLE_F), ("RL", -1, AXLE_R), ("RR", 1, AXLE_R))],
        "arch": wc["arch"],
        "jets": [[-1.30, 0.36, AXLE_F], [1.30, 0.36, AXLE_F], [-1.85, 0.36, AXLE_R], [1.85, 0.36, AXLE_R]],
        "thrusters": [np.round(p, 3).tolist() for p, n in exits],
        "thruster_normal": np.round(exits[0][1], 3).tolist(),
        "eye": [-SEAT_X, 3.45, 1.05], "eyePassenger": [SEAT_X, 3.45, 1.05],
        "hit": [round(0.4605 * float(size[0]), 2), round(0.45625 * float(size[2]), 2)],
        "glow": glow,
        "accent": list(LOOK["Accent"][0]), "trim": list(LOOK["Trim"][0]),
        "wingMount": {"at": wp["at"], "normal": wp["normal"], "width": wp["width"]},
        "yoke": {"hub": YOKE_HUB.round(3).tolist(), "tilt_deg": 20.0, "frame": "CFrame.new(hub) * CFrame.Angles(math.rad(-20), 0, 0)",
                 "column_axis": YOKE_AXIS.round(4).tolist(), "clear_disc": {"diameter": 0.92, "depth": 0.55}},
        "plate": {"centre": np.round(plate_c, 3).tolist(), "normal": np.round(plate_n, 4).tolist(),
                  "size": [2 * PLATE[0], round(PLATE[2] - PLATE[1], 2)]},
    }


def deck_height_from_below(tree, x, z):
    h = tree.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    return h[0].y if h[0] is not None else 9.0


# ---------------------------------------------------------------- export (the uploader's OBJ form)

def write_obj(ob, role, path):
    """One role as an OBJ in the form tools\\upload_obj.py writes and tools\\kit_upload.lua reads: the game's axes (+Y up,
    nose -Z), positions relative to the mesh's box centre (the '# center' line, where that centre sits in the car frame),
    one 'v x y z r g b' (white: one tone per role, the part's Color) and one 'vn' per corner vertex, 'f a/a/a'."""
    me = ob.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co); co = b2g(co.reshape(-1, 3))
    cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn); cn = b2g(cn.reshape(-1, 3))
    lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
    lt = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", lt); lt = lt.reshape(-1, 3)
    verts, index, tris = [], {}, []
    for tri in lt:
        ids = []
        for li in tri:
            n = cn[li] / max(np.linalg.norm(cn[li]), 1e-12)
            key = (tuple(np.round(co[lv[li]], 5)), tuple(np.round(n, 4)))
            if key not in index:
                index[key] = len(verts) + 1; verts.append(key)
            ids.append(index[key])
        tris.append(ids)
    P = np.array([v[0] for v in verts])
    lo, hi = P.min(0), P.max(0)
    c, s = (lo + hi) / 2, hi - lo
    with open(path, "w", newline="\n") as f:
        f.write("# Solara %s (improve round 1): game frame (+Y up, nose -Z, +X right), studs; positions relative to the centre\n" % role)
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*c, *s))
        for p, n in verts:
            f.write("v %.5f %.5f %.5f 1.0000 1.0000 1.0000\n" % tuple(np.array(p) - c))
        for p, n in verts:
            f.write("vn %.4f %.4f %.4f\n" % n)
        for a, b, d in tris:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, d, d, d))
    # read back: positions (+ centre) equal the mesh's, every triangle faces the way its corner normals do
    rv, rn, rf, rc = [], [], [], None
    for line in open(path):
        if line.startswith("v "):
            rv.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vn "):
            rn.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            rf.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            rc = np.array([float(x) for x in line.split()[2:5]])
    rv, rn, rf = np.array(rv) + rc, np.array(rn), np.array(rf)
    fn = np.cross(rv[rf[:, 1]] - rv[rf[:, 0]], rv[rf[:, 2]] - rv[rf[:, 0]])
    agree = float(((fn * rn[rf].mean(1)).sum(1) > 0).mean())
    assert len(rf) == len(lt) and np.abs(rv - P).max() < 2e-5, (role, "OBJ read-back")
    return {"tris": len(tris), "verts": len(verts), "center": c.round(4).tolist(), "size": s.round(4).tolist(),
            "faces_agreeing_with_normals": round(agree, 4)}


# ---------------------------------------------------------------- renders (the full set)

def yoke_standin():
    """Where the game draws its yoke (a stand-in for the first-person still only; never exported)."""
    R = np.array(Matrix.Rotation(-YOKE_TILT, 3, "X"))
    parts = [box_part((-0.46, -0.06, -0.05), (-0.36, 0.20, 0.05), 0), box_part((0.36, -0.06, -0.05), (0.46, 0.20, 0.05), 0),
             box_part((-0.40, -0.26, -0.05), (0.40, -0.14, 0.05), 0), box_part((-0.12, -0.14, -0.06), (0.12, 0.06, 0.06), 0)]
    p = join_parts(parts)
    return Part(p.co @ R.T + YOKE_HUB, p.tv, p.mi)


def extra_object(part, name, rgb, rough=0.6):
    ob = to_object(part, name)
    ob.data.materials.clear(); ob.data.materials.append(material(name, rgb, rough))
    return ob


def set_looks(obs, paint=None, glass=True):
    for r, ob in obs.items():
        rgb, rough, glow, metal = LOOK[r]
        if r == "Paint" and paint:
            rgb = paint
        m = material("look_%s" % r, rgb, rough, glow, GLASS_ALPHA if r == "Glass" else 1.0, metal)
        ob.data.materials.clear(); ob.data.materials.append(m)
        ob.visible_shadow = r != "Glass"
        if r == "Glass":
            ob.hide_render = not glass


def render_all(obs, cam, stand, dummy, yoke, rnd):
    car = list(obs.values())
    co = np.vstack([np.array([ob.matrix_world @ v.co for v in ob.data.vertices]) for ob in car])
    frame = (Vector(co.min(0)), Vector(co.max(0)))
    done = []
    set_looks(obs)
    for v in ("front3q", "rear3q", "top", "front", "rear"):
        done.append(shoot(cam, car + stand, v, os.path.join(REN, v + ".png"), frame))
    done.append(shoot(cam, car + stand + [dummy], "side", os.path.join(REN, "side.png"), frame))
    # round 6: the silhouette (the car black on white, side on) and the old side view over the new one
    done.append(silhouette_shot(cam, car + stand, os.path.join(REN, "silhouette_side.png"), frame))
    old_side = os.path.join(REN, "rounds", "round8", "side.png")   # (round 9: the uploaded round 8 is the old)
    if os.path.exists(old_side):
        imgs = [bpy.data.images.load(p) for p in (old_side, os.path.join(REN, "side.png"))]
        w, h = imgs[0].size
        sheet = np.zeros((2 * h, w, 4), np.float32)
        for k, img in enumerate(imgs):            # (rows run bottom-up: the old view on top)
            px = np.array(img.pixels[:], np.float32).reshape(img.size[1], img.size[0], 4)
            sheet[(1 - k) * h:(2 - k) * h] = px[:h, :w]
            bpy.data.images.remove(img)
        ov = bpy.data.images.new("old_vs_new", w, 2 * h, alpha=True)
        ov.pixels[:] = sheet.ravel()
        ov.filepath_raw = os.path.join(REN, "old_vs_new_side.png"); ov.file_format = "PNG"
        ov.save()
        done.append(ov.filepath_raw)
    set_looks(obs, paint=COLOUR_PAINT)
    done.append(shoot(cam, car + stand, "front3q", os.path.join(REN, "front3q_colour.png"), frame))
    # (round 9: round 8's front three-quarter (left) beside this round's (right), both in the car's own colour)
    old_front = os.path.join(REN, "rounds", "round8", "front3q_colour.png")
    if os.path.exists(old_front):
        imgs = [bpy.data.images.load(p) for p in (old_front, os.path.join(REN, "front3q_colour.png"))]
        w, h = imgs[0].size
        sheet = np.zeros((h, 2 * w, 4), np.float32)
        for k, img in enumerate(imgs):
            px = np.array(img.pixels[:], np.float32).reshape(img.size[1], img.size[0], 4)
            sheet[:, k * w:(k + 1) * w] = px[:h, :w]
            bpy.data.images.remove(img)
        ov = bpy.data.images.new("old_vs_new_front", 2 * w, h, alpha=True)
        ov.pixels[:] = sheet.ravel()
        ov.filepath_raw = os.path.join(REN, "old_vs_new_front.png"); ov.file_format = "PNG"
        ov.save()
        done.append(ov.filepath_raw)
    done.append(shoot(cam, car + stand, "rear3q", os.path.join(REN, "rear3q_colour.png"), frame))
    # colours.png: the same front three-quarter in four body colours, side by side (its own, bright red, deep blue, black)
    tiles = []
    for k, rgb in enumerate(COLOURS):
        set_looks(obs, paint=rgb)
        tiles.append(shoot(cam, car + stand, "front3q", os.path.join(REN, "_colour_%d.png" % k), frame, (960, 720)))
    sheet = None
    for k, path in enumerate(tiles):
        img = bpy.data.images.load(path)
        w, h = img.size
        px = np.array(img.pixels[:], np.float32).reshape(h, w, 4)
        if sheet is None:
            sheet = np.zeros((h * 2, w * 2, 4), np.float32)
        r, c = divmod(k, 2)
        sheet[(1 - r) * h:(2 - r) * h, c * w:(c + 1) * w] = px      # (image rows run bottom-up)
        bpy.data.images.remove(img)
        os.remove(path)
    out = bpy.data.images.new("colours", sheet.shape[1], sheet.shape[0], alpha=True)
    out.pixels[:] = sheet.ravel()
    out.filepath_raw = os.path.join(REN, "colours.png"); out.file_format = "PNG"
    out.save()
    done.append(out.filepath_raw)
    # the cut-away: glass (the roof) hidden, the dummies in, from above and behind, framed on the cabin
    set_looks(obs, glass=False)
    VIEWS["cutaway"] = ((-0.45, -0.85, 1.05), 40, 0.92)
    cab = (Vector(g2b([(-2.9, 0.4, 2.8)])[0]), Vector(g2b([(2.9, 4.4, -3.2)])[0]))
    lo = Vector(np.minimum(cab[0], cab[1])); hi = Vector(np.maximum(cab[0], cab[1]))
    done.append(shoot(cam, [o for o in car if o.name != "Solara_Glass"] + stand + [dummy], "cutaway",
                      os.path.join(REN, "interior_cutaway.png"), (lo, hi)))
    # first person: the camera at the driver's eye, 8 degrees down, a 70-degree vertical field, 16:9; the game hides the glass
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    eye = Vector(g2b([(-SEAT_X, 3.45, 1.05)])[0])
    d = Vector(g2b([(0.0, -math.sin(math.radians(8)), -math.cos(math.radians(8)))])[0])
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(70)
    cam.data.clip_start = 0.05
    cam.location = eye
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = not (o in car or o in stand or o is yoke or o.get("keep")) or o.name == "Solara_Glass"
    sc.render.filepath = os.path.join(REN, "interior_driver.png")
    bpy.ops.render.render(write_still=True)
    done.append(sc.render.filepath)
    cam.data.sensor_fit = "AUTO"; cam.data.clip_start = 0.1
    # wire: a wireframe over flat grey, front three-quarter
    set_looks(obs)
    flat, wmat = material("flat", (185, 185, 185)), material("wire", (5, 5, 5))
    over = []
    for ob in car:
        for mat, wire in ((flat, False), (wmat, True)):
            c = bpy.data.objects.new(ob.name + "_w", ob.data.copy()); sc.collection.objects.link(c)
            c.data.materials.clear(); c.data.materials.append(mat)
            if wire:
                mod = c.modifiers.new("wire", "WIREFRAME"); mod.thickness, mod.use_even_offset = 0.008, False
            over.append(c)
    done.append(shoot(cam, over, "front3q", os.path.join(REN, "wire.png"), frame))
    for c in over:
        drop(c)
    if rnd:
        import shutil
        os.makedirs(os.path.join(REN, "rounds"), exist_ok=True)
        for v in ("front3q", "side", "silhouette_side"):
            shutil.copyfile(os.path.join(REN, v + ".png"), os.path.join(REN, "rounds", "%s_r%s.png" % (v, rnd)))
    return done


# ---------------------------------------------------------------- round 9: the front options' render sets and numbers

FO_DIR = os.path.join(REN, "front_options")
FO_FRAME = ((-3.45, 0.30, -8.52), (3.45, 4.32, 8.40))      # (game frame) every option framed alike: round 8's car's box
FO_FRONT_HALF = ((-3.45, 0.30, -8.60), (3.45, 4.32, 1.20))  # the side view: the front half


def game_box(lo, hi):
    a, b = g2b([lo])[0], g2b([hi])[0]
    return Vector(np.minimum(a, b)), Vector(np.maximum(a, b))


def lamp_runs(roles):
    """The lit lenses' sizes as seen from straight ahead: for each role the longest upright run of its faces at any x and
    the longest level run at any y (rays along +z on a 0.005 grid over the right half of the nose)."""
    allp = join_parts([roles[r] for r in ROLES if r in roles and r != "Glass"])
    tree = bvh(allp)
    out = {}
    for role in ("HeadLamp", "Accent"):
        k = ROLES.index(role)
        if role not in roles:
            continue
        def hit(x, y):
            h = tree.ray_cast(Vector((x, y, -20.0)), Vector((0, 0, 1)), 30.0)
            return h[0] is not None and allp.mi[h[2]] == k and h[0].z < -5.5
        ys, xs = np.arange(0.40, 2.40, 0.005), np.arange(0.0, 3.40, 0.005)
        best_v = 0.0
        for x in np.arange(0.02, 3.40, 0.04):
            run = 0
            for y in ys:
                run = run + 1 if hit(x, y) else 0
                best_v = max(best_v, run * 0.005)
        best_h = 0.0
        for y in np.arange(0.45, 2.30, 0.02):
            run = 0
            for x in xs:
                run = run + 1 if hit(x, y) else 0
                best_h = max(best_h, run * 0.005)
        out[role] = {"longest_upright_run": round(best_v, 3), "longest_level_run": round(best_h, 3)}
    return out


def fender_holes(roles):
    """Rays straight down over the front wheels' fenders and the bonnet beside them (x 1.0 .. 3.3 each side, z -6.6 ..
    -3.4): each must first meet paint; a dark first face there is the wheel well seen through the top (the steered tyre's
    sweep cut through the skin), no face at all a hole."""
    names = [r for r in ROLES if r in roles]
    allp = join_parts([roles[r] for r in names])
    tree = bvh(allp)
    shell = bvh(join_parts([SHELL[0], SHELL[0].mirrored()]))   # (rays that miss the uncut shell are outside the body)
    bad = []
    n = 0
    for x in np.r_[np.arange(-3.30, -0.99, 0.05), np.arange(1.0, 3.31, 0.05)]:
        for z in np.arange(-6.6, -3.39, 0.05):
            o = Vector((float(x), 9.0, float(z)))
            if shell.ray_cast(o, Vector((0, -1, 0)), 20.0)[0] is None:
                continue
            h = tree.ray_cast(o, Vector((0, -1, 0)), 20.0)
            n += 1
            if h[0] is None or allp.mi[h[2]] != PAINT:
                bad.append((round(float(x), 2), round(float(z), 2)))
    return {"rays": n, "not_paint": len(bad), "at": bad[:8]}


def first_person_shot(cam, car, stand, yoke, path):
    """The driver's view: the eye, 8 degrees down, a 70-degree vertical field, 16:9; the game hides the glass."""
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    eye = Vector(g2b([(-SEAT_X, 3.45, 1.05)])[0])
    d = Vector(g2b([(0.0, -math.sin(math.radians(8)), -math.cos(math.radians(8)))])[0])
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(70)
    cam.data.clip_start = 0.05
    cam.location = eye
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = not (o in car or o in stand or o is yoke or o.get("keep")) or o.name == "Solara_Glass"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    cam.data.sensor_fit = "AUTO"; cam.data.clip_start = 0.1
    return path


def front_option_run(tag, roles, obs, cam, stand, views):
    """A front option's quick render set and its numbers (no export): renders\\front_options\\<tag>_<view>.png and
    <tag>_numbers.json."""
    os.makedirs(FO_DIR, exist_ok=True)
    tris = {r: len(p.tv) for r, p in roles.items()}
    rep = {"option": tag, "tris": tris, "tris_total": sum(tris.values())}
    rep["first_person"] = fp_view(roles)
    log("first person", rep["first_person"])
    rep["fender_holes"] = fender_holes(roles)
    log("fender holes", rep["fender_holes"])
    if "numbers" in views:
        rep["wheel_clearance"] = wheel_clearance(roles)
        rep["quality"] = {r: quality(p) for r, p in roles.items()}
        rep["light_gaps"] = light_gaps(roles, SHELL[0])
        rep["lamps"] = lamp_runs(roles)
        rep["lamp_design"] = POINTS.get("lamp_design", {})
        rep["lowest_y"] = round(float(min(p.co[:, 1].min() for p in roles.values())), 3)
        allp = join_parts(list(roles.values()))
        rep["nose_z"] = round(float(allp.co[:, 2].min()), 3)
        log("numbers", {k: rep[k] for k in ("wheel_clearance", "light_gaps", "lamps", "lowest_y", "nose_z")})
    car = list(obs.values())
    set_looks(obs, paint=COLOUR_PAINT)
    full, half = game_box(*FO_FRAME), game_box(*FO_FRONT_HALF)
    done = []
    for v, frame, name in (("front3q", full, "front3q_colour"), ("front", full, "front"), ("side", half, "side"),
                           ("top", full, "top")):
        if v in views or name in views:
            done.append(shoot(cam, car + stand, v, os.path.join(FO_DIR, "%s_%s.png" % (tag, name)), frame))
    if "interior_driver" in views:
        yoke = extra_object(yoke_standin(), "yoke_standin", (190, 192, 196), 0.4)
        done.append(first_person_shot(cam, car, stand, yoke, os.path.join(FO_DIR, "%s_interior_driver.png" % tag)))
    rep["renders"] = [os.path.relpath(p, HERE) for p in done]
    if "numbers" in views:
        with open(os.path.join(FO_DIR, tag + "_numbers.json"), "w") as f:
            json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
    log("DONE (front option %s)" % tag, rep["tris_total"])
    return rep


# ---------------------------------------------------------------- main

ROUND_FRONT = "R10"                # round 10: the wedge prow (FRONTS["R10"]); export\ holds this car (round 9's: "A")
FP_LIMITS = (0.029, 0.034)         # first person: fenders, bonnet: no worse than the picked option's sketch (round 9's rule)
FP_NOW_RAYS = 254                  # round 10: the road's rays in the driver's lower view on the uploaded car (of 2,592:
                                   # 0.098); the aim is as many, the floor 0.090
BYTE_SAME = ("TailLamp", "Glass", "Interior")   # round 10: these stay round 8's uploaded files, byte for byte
KEPT_DIR = os.path.join(HERE, "export_round8_uploaded")   # round 8's uploaded set (Solara3)


def obj_triangles(path):
    """An OBJ's triangles in the car frame, each as its three corners (position to 1e-4, normal to 1e-3) turned to start
    at its least corner (the winding kept), sorted: two files with the same surface give the same list whatever order
    their vertices and faces were written in."""
    V, N, F, c = [], [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    V, N = np.array(V) + c, np.array(N)
    out = []
    for f in F:
        corners = [tuple(np.round(V[i], 4)) + tuple(np.round(N[i], 3)) for i in f]
        k = corners.index(min(corners))
        out.append(tuple(corners[k:] + corners[:k]))
    return sorted(out)


def obj_same(a, b):
    try:
        return obj_triangles(a) == obj_triangles(b)
    except (OSError, ValueError):
        return False


def obj_mesh(path):
    V, F, c = [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(F)


def obj_same_surface(a, b, tol=1e-3):
    """The same surface, however it is cut into triangles: the same area, and every triangle's centre and edge middles of
    each mesh on the other's surface (within tol, 0.001 studs) with the same facing. (An exact boolean can split a flat
    face along other diagonals when the rest of the car changes: the door cards' did in round 9: the same area to 1e-6,
    one edge middle 0.0003 off the other's outline.) Returns (same, how many triangles of each mesh have no twin in the
    other)."""
    try:
        meshes = [obj_mesh(p) for p in (a, b)]
    except (OSError, ValueError):
        return False, None
    trees, areas = [], []
    for V, F in meshes:
        trees.append(BVHTree.FromPolygons(V.tolist(), F.tolist()))
        areas.append(0.5 * np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1).sum())
    if abs(areas[0] - areas[1]) > 1e-4 * max(areas):
        return False, None
    for k in (0, 1):
        V, F = meshes[k]
        other = trees[1 - k]
        T = V[F]
        fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
        ok = np.linalg.norm(fn, axis=1) > 1e-12
        fn[ok] /= np.linalg.norm(fn[ok], axis=1)[:, None]
        for t, n, good in zip(T, fn, ok):
            if not good:
                continue
            for p in (t.mean(0), 0.5 * (t[0] + t[1]), 0.5 * (t[1] + t[2]), 0.5 * (t[2] + t[0])):
                # (of the other's faces within reach, one facing the same way: a point on an edge has two)
                hits = other.find_nearest_range(Vector(p), tol)
                if not any(np.dot(n, np.array(h[1])) > 0.999 for h in hits):
                    return False, None
    s0 = set(map(tuple, np.round(np.sort(meshes[0][0][meshes[0][1]], axis=1).reshape(len(meshes[0][1]), -1), 4)))
    s1 = set(map(tuple, np.round(np.sort(meshes[1][0][meshes[1][1]], axis=1).reshape(len(meshes[1][1]), -1), 4)))
    return True, (len(s0 - s1), len(s1 - s0))


def crease_lines():
    """The designed hard creases as lines in space (the shell grid's own points, right side; the left mirrored by the
    reader): {name: {"points": [...], "from": the first station's z, "to": the last one's}}. Only the stretch that is
    marked hard is given. Round 10's front adds the keel, the arrow's edges, the fender tops' inner edges, the shoulders'
    top edges and the nose face's outline to the body's own three (the floor's edge, the sill line, the crest)."""
    grid, stations, P = GRID[0], GRID[1], GRID[2]
    fo = FRONTS.get(FRONT) or {}
    names = {N_KF: "floor edge (F)", N_KF + N_FW: "sill line (W)", N_KF + N_FW + N_WH + N_HB: "crest (B)"}
    ends = {c: 99.0 for c in CREASES}
    if FRONT == "R10":
        names.update({R10_COLS["T"]: "keel (T)", R10_COLS["E"]: "arrow edge (E)", R10_COLS["S"]: "fender top inner edge (S)",
                      R10_COLS["B0"]: "shoulder top edge (B0)"})
        ends.update(fo.get("creases_to", {}))
    out = {}
    starts = {}
    if FRONT == "R10":
        # (the crest lies IN the flat wedge from the nose face's corner to the roll: a crease only from the last station
        # on the wedge back)
        starts[N_KF + N_FW + N_WH + N_HB] = max(z for z in stations if z <= R10_ROLL[0])
    for c, name in names.items():
        if c not in ends:
            continue
        rows = [i for i in range(len(stations)) if starts.get(c, -99.0) - 1e-9 <= stations[i] <= ends[c] + 1e-9]
        out[name] = {"points": P[rows, c].round(5).tolist(), "from": float(stations[rows[0]]), "to": float(stations[rows[-1]]),
                     "centre": bool(c == grid.shape[1] - 1)}
    if fo.get("rim"):
        out["nose face outline"] = {"points": P[0, :].round(5).tolist(), "from": float(stations[0]), "to": float(stations[0]),
                                    "centre": False}
    if fo.get("stem"):
        z0 = float(stations[0])
        L, y_top, y_h, _, _ = fo.get("lean", (0.0, lambda x: 0.0, 1.0, 0, 0))
        ys = np.linspace(P[0, 0][1], P[0, -1][1], 60)
        out["prow stem (the nose face's centre line)"] = {
            "points": [[0.0, round(float(y), 5), round(z0 + L * float(smooth01((float(y_top(0.0)) - y) / y_h)), 5)] for y in ys],
            "from": z0, "to": z0, "centre": True}
    for zk in fo.get("kinks", ()):
        i = int(np.argmin(np.abs(stations - zk)))
        c0, c1 = fo["kink_cols"]
        out["inner slope's fold at the arrow's corner"] = {"points": P[i, c0:c1 + 1].round(5).tolist(), "from": float(zk),
                                                           "to": float(zk), "centre": False}
    return out


def write_creases(path):
    with open(path, "w") as f:
        json.dump({"front": FRONT, "front_ends_at_z": (FRONTS.get(FRONT) or {}).get("stations", [0, -3.17])[-1],
                   "creases": crease_lines()}, f)


def fail_if(cond, what):
    if cond:
        raise SystemExit("CHECK FAILED: " + what)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    rnd = args[args.index("--round") + 1] if "--round" in args else None
    views = args[args.index("--views") + 1].split(",") if "--views" in args else ["front3q", "side", "top", "front", "rear", "rear3q"]
    # (round 9: --front A|B|C|NOW builds that front; with --options it writes only its render set and numbers under
    # renders\front_options\ and never touches export\)
    front = args[args.index("--front") + 1] if "--front" in args else ROUND_FRONT
    use_front(front)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(REN, exist_ok=True)
    cam = setup_render()
    car, half = build()
    roles = split_roles(car)
    tris = {r: len(p.tv) for r, p in roles.items()}
    log(tris, "total", sum(tris.values()))
    obs = {r: finish(p, "Solara_" + r) for r, p in roles.items()}
    stand = standin_objects()
    if "--options" in args:
        front_option_run(front or "NOW", roles, obs, cam, stand, views)
        return
    if "--export-to" in args:
        # (round 10: a trial export for the honest renders (tools\honest.py): the OBJs as they would be written, the
        # driver's view, the wheels' clearance and the fenders' top; no other check, export\ untouched)
        out = args[args.index("--export-to") + 1]
        os.makedirs(out, exist_ok=True)
        for r, ob in obs.items():
            write_obj(ob, r, os.path.join(out, r + ".obj"))
        write_creases(os.path.join(out, "creases.json"))
        log("first person", fp_view(roles))
        log("fender holes", fender_holes(roles))
        if "--numbers" in args:
            wc = wheel_clearance(roles)
            log("wheels", {k: wc[k] for k in ("FL", "FR")})
            log("quality", {r: quality(p) for r, p in roles.items() if r in ("Paint", "Trim")})
        log("DONE (trial export to %s)" % out)
        return
    if front != ROUND_FRONT:
        raise SystemExit("export\\ holds round 10 (front %s); another front builds only with --options or --export-to"
                         % ROUND_FRONT)
    if quick:
        show(obs, cam, [v for v in views if v != "silhouette"], "wip_", extra=stand)
        if "silhouette" in views:
            co = np.vstack([np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in obs.values()])
            silhouette_shot(cam, list(obs.values()) + stand, os.path.join(REN, "wip_silhouette.png"),
                            (Vector(co.min(0)), Vector(co.max(0))))
        log("DONE (quick)")
        return
    # ---- checks (fail loudly)
    rep = {"car": "Solara", "round": rnd, "front": front, "frame": "game: studs, +Y up, nose -Z, +X right, wheels on y = 0",
           "tris": tris, "tris_total": sum(tris.values())}
    fail_if(rep["tris_total"] > CAR_BUDGET, "triangles %d > %d" % (rep["tris_total"], CAR_BUDGET))
    fail_if(tris.get("Interior", 0) > INTERIOR_MAX, "interior triangles %d" % tris.get("Interior", 0))
    fail_if(max(tris.values()) > MESH_MAX, "a mesh over %d" % MESH_MAX)
    low = float(min(p.co[:, 1].min() for p in roles.values()))
    rep["lowest_y"] = round(low, 3)
    fail_if(low < 0.25, "geometry under y 0.25: %.3f" % low)
    rep["seat_fit"] = sf = seat_fit(roles)
    log("seat fit", sf)
    for s in sf.values():
        fail_if(s["head_least_distance"] < 0.15 or s["shoulders_least_distance"] < 0.15, "dummy closer than 0.15: %s" % s)
        fail_if(s["canopy_inner_over_seat_least_y"] < 4.0, "canopy under 4.0 over a seat: %s" % s)
    rep["wheel_clearance"] = wc = wheel_clearance(roles)
    log("wheels", wc)
    for k in ("FL", "FR", "RL", "RR"):
        fail_if(wc[k]["at_rest"] < 0.12 or wc[k]["least_over_steering"] < 0.12, "wheel %s clearance %s" % (k, wc[k]))
    rep["dash_top_at_z_-1.0"] = dl = dash_limit(roles)
    fail_if(dl > 2.75, "dash top %.3f > 2.75 at z -1.0" % dl)
    rep["yoke_clear"] = yc = yoke_clear(roles)
    log("yoke", yc)
    fail_if(yc["points_inside_the_car"] > 0, "the yoke's clear disc meets the car: %s" % yc)
    rep["wing_pad"] = wp = wing_pad(roles)
    log("wing", wp)
    fail_if(wp["deck_highest_under_stowed_blade"] > 0.0005, "deck above the wing's at: %s" % wp)
    fail_if(max(abs(v) for v in wp["posts_deck_offset"]) > 0.15, "deck at the wing posts: %s" % wp)
    fail_if(wp["air_under_endplates"] < 0.1, "deck under the endplates: %s" % wp)
    rep["first_person"] = fp = fp_view(roles)
    log("first person", fp)
    fail_if(fp["upper_header"] >= 0.03, "the header covers %.3f of the upper view" % fp["upper_header"])
    if front == "R10":
        # (round 10: the road from the seat: the uploaded car's own share is the aim (254 rays), never under 0.090)
        fail_if(fp["road"] < 0.090, "road share %.3f under 0.090" % fp["road"])
        rep["first_person_against_now"] = {"road_rays": fp["road_rays"], "now_road_rays": FP_NOW_RAYS,
                                           "aim_met": bool(fp["road_rays"] >= FP_NOW_RAYS)}
        log("road rays", fp["road_rays"], "of", fp["rays"], "(the uploaded car: %d)" % FP_NOW_RAYS)
    else:
        # (round 9: the road from the seat at least 0.10; the fenders and the bonnet no worse than the picked option's sketch)
        fail_if(fp["road"] < 0.10, "road share %.3f under 0.10" % fp["road"])
        fail_if(fp["fenders"] > FP_LIMITS[0] or fp["bonnet"] > FP_LIMITS[1], "fenders / bonnet over the sketch's: %s" % fp)
    fail_if(fp["upper_header"] > 0.0, "the header shows in the upper view: %.3f" % fp["upper_header"])
    rep["fender_holes"] = fh = fender_holes(roles)
    fail_if(fh["not_paint"] > 0, "the wheel well shows through the front's top: %s" % fh)
    rep["mirror"] = {r: mirror_misses(p) for r, p in roles.items()}
    fail_if(rep["mirror"]["Interior"][0] > 0, "seats / cabin not mirrored: %s" % (rep["mirror"]["Interior"],))
    rep["quality"] = {r: quality(p) for r, p in roles.items()}
    for r, q in rep["quality"].items():
        fail_if(q["degenerate"] or q["doubled"], "%s: degenerate / doubled faces %s" % (r, q))
    rep["light_gaps"] = lg = light_gaps(roles, SHELL[0])
    log("gaps", lg)
    # ---- export
    os.makedirs(OUT, exist_ok=True)
    rep["meshes"] = {}
    for r, ob in obs.items():
        rep["meshes"][r] = write_obj(ob, r, os.path.join(OUT, r + ".obj"))
    # (round 9: a role whose surface is round 8's to the last triangle keeps round 8's uploaded file, byte for byte, so
    # only the changed meshes are uploaded again)
    rep["meshes_vs_round8"] = {}
    import shutil
    for r in obs:
        new, old = os.path.join(OUT, r + ".obj"), os.path.join(KEPT_DIR, r + ".obj")
        if not os.path.exists(old):
            rep["meshes_vs_round8"][r] = "changed (no round-8 file)"
        elif obj_same(new, old):
            shutil.copyfile(old, new)
            rep["meshes_vs_round8"][r] = "unchanged (the same triangles): round 8's uploaded file kept byte for byte"
        else:
            same, odd = obj_same_surface(new, old)
            if same:
                shutil.copyfile(old, new)
                rep["meshes_vs_round8"][r] = ("unchanged surface (%d / %d triangles split along other diagonals): round "
                                              "8's uploaded file kept byte for byte" % odd)
            else:
                rep["meshes_vs_round8"][r] = "changed"
        if open(new, "rb").read() == open(old, "rb").read():
            V, F = obj_mesh(new)
            lines = open(new).read().splitlines()
            c = [float(x) for x in next(l for l in lines if l.startswith("# center")).split()[2:5]]
            s = [float(x) for x in next(l for l in lines if l.startswith("# size")).split()[2:5]]
            rep["meshes"][r] = {"tris": len(F), "verts": len(V), "center": c, "size": s,
                                "file": "round 8's (export_round8_uploaded), byte for byte"}
    log("meshes vs round 8", rep["meshes_vs_round8"])
    if front == "R10":
        # (round 10: the three meshes the front does not touch are round 8's uploaded files to the byte: by hash)
        import hashlib
        rep["byte_identical_to_round8"] = {}
        for r in BYTE_SAME:
            h = [hashlib.sha256(open(os.path.join(d, r + ".obj"), "rb").read()).hexdigest() for d in (OUT, KEPT_DIR)]
            rep["byte_identical_to_round8"][r] = {"sha256": h[0], "same": h[0] == h[1]}
            fail_if(h[0] != h[1], "%s.obj is not round 8's uploaded file" % r)
        log("byte-identical to round 8", {r: v["sha256"][:16] for r, v in rep["byte_identical_to_round8"].items()})
        # (and the proof on the files themselves: every designed crease hard, nothing else in the front, no flipped face)
        write_creases(os.path.join(OUT, "creases.json"))
        sys.path.insert(0, os.path.join(HERE, "tools"))
        import check_normals
        rep["normals"] = nr = check_normals.run(OUT, quiet=True)
        bad = {k: c["smooth_length"] for k, c in nr["creases"].items() if c.get("smooth_length", 0.0) > 0.02}
        fail_if(bad, "a designed crease is shaded smooth somewhere: %s" % bad)
        fail_if(nr["front_paint_edges_hard_but_not_designed"]["count"], "a hard edge in the front that was not designed: %s"
                % nr["front_paint_edges_hard_but_not_designed"]["at_xyz_normals_faces_length"][:4])
        fail_if(nr["flipped"]["faces_whose_normals_point_against_them"], "flipped faces: %s" % nr["flipped"])
        log("normals: every designed crease hard, 0 stray hard edges in the front, 0 flipped faces")
    rep["game"] = game_numbers(roles, wc, wp)
    log("game", rep["game"])
    # ---- renders (round 10: the pictures to judge by are tools\\honest.py's, drawn from the exported files; the studio
    # set below only with --studio)
    rep["renders"] = []
    if front != "R10" or "--studio" in args:
        dummy = extra_object(dummy_part(), "dummy", (70, 110, 170))
        yoke = extra_object(yoke_standin(), "yoke_standin", (190, 192, 196), 0.4)
        rep["renders"] = [os.path.relpath(p, HERE) for p in render_all(obs, cam, stand, dummy, yoke, rnd)]
    with open(os.path.join(OUT, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
    log("DONE")


if __name__ == "__main__":
    main()