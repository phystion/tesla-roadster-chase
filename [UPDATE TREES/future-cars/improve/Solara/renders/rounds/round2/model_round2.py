"""Solara, remodelled (2026-11-22, round 1 of the future cars' improvement; files only): the white wheeled streamliner of
"Tesla Roadster Chase", built by code in Blender (headless) after the user's reference
[ new models\\refs\\ref2_white_concept_car_orange_glow.webp. No wheels are modelled: the car wears the game's own wheel.

blender --background --python model.py -- [--quick] [--views front3q,side,...] [--round N]

Writes export\\<Role>.obj (one per role) + export\\report.json and renders\\*.png (renders\\rounds\\front3q_r<N>.png keeps each
round's look). --quick: build and render the named views only (no export, no checks).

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

# Body feature lines along z (control stations), right half, interpolated monotone (pchip). A half-section runs from the
# floor's centre K round the side to the top centre T:
#   K (0, yK) - floor - F (xF, yK) - bottom corner - W (xW, yW) the widest low line (sill / fender belly)
#   - side - H (xH, yH) the shoulder line (the cove is carved between W and H) - tumblehome - B (xB, yB) the crown (fender
#   pod / beltline / haunch) - inner flank - V (xV, yV) the valley crease (the fender / bonnet cut) - bonnet / deck - T (0, yT)
# vang: how steeply the fender's inner flank arrives at the valley (degrees below horizontal).
BODY = {
    "z":   [-8.35, -8.18, -7.95, -7.60, -7.10, -6.40, -5.60, -4.90, -4.15, -3.45, -2.80, -2.00, -1.00, 0.00, 1.00, 2.00,
            2.80, 3.50, 4.20, 5.00, 5.70, 6.30, 6.70, 7.15, 7.60, 7.95, 8.20, 8.35],
    "yK":  [0.42, 0.40, 0.38, 0.37, 0.37, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36, 0.36,
            0.36, 0.36, 0.36, 0.36, 0.37, 0.38, 0.39, 0.40, 0.40, 0.40, 0.40, 0.40],
    "xF":  [1.40, 1.80, 1.95, 2.10, 2.20, 2.28, 2.30, 2.30, 2.30, 2.30, 2.30, 2.32, 2.33, 2.33, 2.33, 2.32,
            2.30, 2.30, 2.30, 2.30, 2.27, 2.20, 2.12, 2.00, 1.84, 1.66, 1.50, 1.40],
    "xW":  [1.85, 2.40, 2.72, 3.00, 3.22, 3.38, 3.43, 3.45, 3.42, 3.32, 3.20, 3.13, 3.10, 3.10, 3.10, 3.13,
            3.20, 3.32, 3.42, 3.45, 3.41, 3.31, 3.20, 3.03, 2.80, 2.56, 2.32, 2.16],
    "yW":  [0.66, 0.70, 0.75, 0.82, 0.90, 0.98, 1.03, 1.05, 1.02, 0.95, 0.88, 0.84, 0.82, 0.82, 0.82, 0.84,
            0.88, 0.95, 1.02, 1.05, 1.06, 1.05, 1.04, 1.03, 1.01, 0.99, 0.97, 0.96],
    "xH":  [1.80, 2.32, 2.62, 2.90, 3.12, 3.28, 3.35, 3.37, 3.35, 3.28, 3.20, 3.16, 3.15, 3.15, 3.15, 3.17,
            3.22, 3.30, 3.36, 3.38, 3.33, 3.21, 3.08, 2.90, 2.66, 2.42, 2.18, 2.02],
    "yH":  [0.92, 1.25, 1.55, 1.90, 2.18, 2.38, 2.47, 2.50, 2.48, 2.44, 2.40, 2.37, 2.35, 2.34, 2.34, 2.36,
            2.41, 2.47, 2.54, 2.58, 2.53, 2.43, 2.34, 2.25, 2.12, 1.98, 1.84, 1.74],
    "xB":  [1.55, 1.95, 2.25, 2.52, 2.66, 2.77, 2.81, 2.82, 2.82, 2.82, 2.80, 2.78, 2.78, 2.78, 2.78, 2.80,
            2.83, 2.86, 2.90, 2.92, 2.88, 2.76, 2.62, 2.42, 2.18, 1.96, 1.76, 1.62],
    "yB":  [1.10, 1.55, 1.92, 2.32, 2.66, 2.92, 3.06, 3.12, 3.08, 2.96, 2.82, 2.74, 2.72, 2.72, 2.72, 2.74,
            2.82, 2.96, 3.10, 3.18, 3.00, 2.66, 2.45, 2.45, 2.45, 2.32, 2.12, 1.94],   # (the haunch lands on the pad gently)
    "xV":  [0.55, 1.05, 1.30, 1.40, 1.45, 1.47, 1.48, 1.48, 1.52, 1.70, 2.10, 2.45, 2.55, 2.55, 2.55, 2.50,
            2.38, 2.20, 2.05, 1.98, 2.02, 2.04, 2.04, 2.00, 1.92, 1.72, 1.55, 1.44],
    "yV":  [1.16, 1.28, 1.46, 1.70, 2.00, 2.26, 2.42, 2.48, 2.52, 2.56, 2.62, 2.70, 2.72, 2.72, 2.72, 2.72,
            2.74, 2.82, 2.84, 2.80, 2.72, 2.55, 2.45, 2.45, 2.45, 2.32, 2.12, 1.94],
    "yT":  [1.20, 1.34, 1.52, 1.78, 2.05, 2.30, 2.45, 2.52, 2.56, 2.59, 2.64, 2.70, 2.72, 2.72, 2.72, 2.72,
            2.74, 2.82, 2.86, 2.82, 2.72, 2.55, 2.45, 2.45, 2.45, 2.32, 2.12, 1.94],
    # (level from the pad on: a valley tangent there lifted the deck 0.0044)
    "vang": [20, 35, 48, 58, 64, 68, 70, 70, 68, 55, 30, 8, 5, 5, 5, 8,
             10, 30, 50, 62, 60, 40, 0, 0, 0, 0, 0, 0],
    # the bonnet's shut line: the depth of the notch at the valley crease (the bonnet is its own panel between the pods)
    "gd":  [0.0, 0.0, 0.0, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
            0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
}
N_KF, N_FW, N_WH, N_HB, N_BV, N_VT = 2, 3, 4, 4, 4, 4   # segments per piece of a half-section (+ the 2 of the notch: 24)
NS = 13                   # the end caps' centre line: segments
assert N_WH + N_HB + N_BV + 1 == NS
NOTCH = N_KF + N_FW + N_WH + N_HB + N_BV   # the section index of the notch's first lip (V1); V2 its bottom, V3 the other lip
GROOVE_GAP = 0.028                         # the shut line's half opening

TAIL_LEAN = 0.30
TAIL_LEAN_Z = (7.2, 1.1)   # where the lean starts along z, and over how long it comes in (brought in over 0.6 it squeezed
                           # the side's last stations and dented the tail's bottom corners)
NOSE_SWEEP, TAIL_SWEEP = 0.030, 0.035   # plan view: the ends' sides swept back / forward by this x the half-width squared
TAIL_SWEEP_Z = (6.4, 1.9)               # where the tail's sweep starts along z, and over how long it comes in (0.05 over 1.5
                                        # squeezed the haunches' last stations: a kink in their highlight)
SHOULDER_M = 2.6   # the shoulder's superellipse exponent (2 = a quarter ellipse; more = fuller)


STATIONS = np.r_[[-8.35, -8.29, -8.20, -8.08, -7.93, -7.74, -7.50, -7.20, -6.85, -6.45, -6.00, -5.50, -4.95, -4.40,
                  -3.85, -3.30, -2.75, -2.10, -1.00, 0.60, 2.35, 3.00, 3.60, 4.20, 4.80, 5.40,
                  5.85, 6.20, 6.50, 6.80, 7.10, 7.38, 7.62, 7.88, 8.07, 8.20, 8.29, 8.35]]


def section(z, C):
    v = {k: float(f(z)) for k, f in C.items()}
    K, F = (0.0, v["yK"]), (v["xF"], v["yK"])
    W, H = (v["xW"], v["yW"]), (v["xH"], v["yH"])
    B, V, T = (v["xB"], v["yB"]), (v["xV"], v["yV"]), (0.0, v["yT"])
    a = math.radians(v["vang"])
    dV = (-math.cos(a), -math.sin(a))
    pts = [K]
    pts += list(lin(K, F, N_KF))
    pts += list(hseg(F, (1, 0), W, (0, 1), N_FW, 0.55, 0.55))
    pts += list(hseg(W, (0, 1), H, (0, 1), N_WH, 0.40, 0.40))
    # the shoulder rounds over to the crown as a superellipse quarter (upright at H, level at B): the same family of curve at
    # every station and never above the crown, so a low flat crown (the wing pad) stays flat
    t = np.linspace(0, math.pi / 2, 4 * N_HB + 1)[1:]
    q = np.c_[v["xB"] + (v["xH"] - v["xB"]) * np.cos(t) ** (2 / SHOULDER_M),
              v["yH"] + (v["yB"] - v["yH"]) * np.sin(t) ** (2 / SHOULDER_M)]
    pts += list(resample(np.vstack([[H], q]), N_HB + 1)[1:])
    bv = hseg(B, (-1, 0), V, dV, N_BV, 0.50, 0.50)
    # the valley crease as a small V-notch: lips GROOVE_GAP up the flank and along the bonnet, its bottom v["gd"] deep along
    # the crease's inward bisector (a hair deep where there is no shut line)
    Vp = np.asarray(V)
    inward = -unit(-math.sin(a), 1.0 + math.cos(a))
    V1, V3 = Vp - np.asarray(dV) * GROOVE_GAP, Vp + np.array((-1.0, 0.0)) * GROOVE_GAP
    V2 = Vp + inward * max(v["gd"], 0.002)
    pts += list(bv[:-1]) + [V1, V2, V3]
    pts += list(hseg(V3, (-1, 0.0), T, (-1, 0), N_VT, 0.40, 0.40))
    return np.array(pts)


def cdt_cap(ring, centre, step):
    """A flat end cap: the outline ring (K .. T round the half section, (x, y)) and the centre line (centre: points on x = 0
    strictly between K and T, bottom to top) filled by a constrained Delaunay triangulation with interior points on a grid
    `step` apart. Returns the interior points and the triangles, indexed into ring + centre (top to bottom) + interior."""
    from mathutils.geometry import delaunay_2d_cdt
    loop2 = np.vstack([ring, centre[::-1]])          # anticlockwise in (x, y): the floor, up the side, the top, down the centre
    a, ab = loop2, np.roll(loop2, -1, 0) - loop2
    lo, hi = loop2.min(0), loop2.max(0)
    gx, gy = np.meshgrid(np.arange(lo[0] + step / 2, hi[0], step), np.arange(lo[1] + step / 2, hi[1], step))
    pts = np.c_[gx.ravel(), gy.ravel()]
    inside = np.zeros(len(pts), bool)
    for p0, d in zip(a, ab):
        if abs(d[1]) < 1e-12:
            continue
        cross = (p0[1] > pts[:, 1]) != (p0[1] + d[1] > pts[:, 1])
        inside ^= cross & (pts[:, 0] < p0[0] + (pts[:, 1] - p0[1]) * d[0] / d[1])
    t = np.clip(((pts[:, None, :] - a[None]) * ab[None]).sum(2) / np.maximum((ab ** 2).sum(1), 1e-12)[None], 0.0, 1.0)
    dist = np.linalg.norm(pts[:, None, :] - (a[None] + t[..., None] * ab[None]), axis=2).min(1)
    pts = pts[inside & (dist > 0.6 * step)]
    vin = [Vector(p) for p in np.vstack([loop2, pts])]
    ov, _, of, orig, _, _ = delaunay_2d_cdt(vin, [], [list(range(len(loop2)))], 1, 1e-7)
    assert all(len(o) for o in orig), "the cap's triangulation added vertices"
    return pts, [[orig[j][0] for j in f] for f in of]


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
        cid = list(range(len(verts), len(verts) + len(cen))); verts += cen
        inner, tris = cdt_cap(co[ids][:, :2], np.array(cen)[:, :2], CAP_STEP)
        iid = list(range(len(verts), len(verts) + len(inner))); verts += [np.array((x, y, ze)) for x, y in inner]
        look = list(ids) + cid[::-1] + iid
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


def body_shell():
    """The closed half body before any cut, its underside dark, the valley crease marked hard."""
    C = curves(BODY)
    S = np.array([section(z, C) for z in STATIONS])
    part, grid = half_loft(S, STATIONS)
    # the valley crease (fender pod / bonnet and haunch / deck) is a designed cut where it is steep
    vang = C["vang"](STATIONS)
    sharp = [(grid[i, c], grid[i + 1, c]) for i in range(len(STATIONS) - 1) if min(vang[i], vang[i + 1]) >= 24
             for c in (NOTCH, NOTCH + 1, NOTCH + 2)]
    part.sharp = np.array(sharp, np.int64).reshape(-1, 2)
    co = part.co
    # plan view: the nose's sides swept back from its centre (the bonnet's leading edge leads), the tail's sides forward
    w = smooth01((-co[:, 2] - 6.6) / 1.7)
    co[:, 2] += NOSE_SWEEP * w * co[:, 0] ** 2
    w = smooth01((co[:, 2] - TAIL_SWEEP_Z[0]) / TAIL_SWEEP_Z[1])
    co[:, 2] -= TAIL_SWEEP * w * co[:, 0] ** 2
    # the tail face leans forward toward its foot (a lighter tail, the diffuser tucked under)
    w = smooth01((co[:, 2] - TAIL_LEAN_Z[0]) / TAIL_LEAN_Z[1])
    co[:, 2] -= TAIL_LEAN * w * smooth01((2.10 - co[:, 1]) / 1.70)   # (a smooth step in y: a clipped ramp creased the shoulder)
    # the underside is dark, its edge a clean line along the car: the floor's columns and the first of the bottom corner's
    # (the end caps stay paint: the splitter covers the nose's foot, the tail's dark is its diffuser, cut)
    dark = {"loft": N_KF + 1, "nose": 0, "tail": 0, "centre": -1}
    gd = C["gd"]((STATIONS[:-1] + STATIONS[1:]) / 2)
    part.mi[np.array([k < dark[w] or (w == "loft" and k in (NOTCH, NOTCH + 1) and gd[i] > 0.008) for w, k, i in part.origin])] = TRIM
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

# The cove: a scoop carved along each flank between the wheels, under the shoulder line, its floor a ledge that glows.
# Per station: the floor (ledge) height, the shoulder lip's height, the back wall's x (the deepest).
COVE = {  # a teardrop in side view: tall behind the front wheel, its floor rising and its roof falling to a point at the rear
    "z":    [-2.95, -2.70, -2.20, -1.40, -0.40, 0.60, 1.60, 2.40, 2.95, 3.30, 3.55],
    "ylo":  [0.96, 0.95, 0.95, 0.95, 0.96, 0.98, 1.03, 1.12, 1.24, 1.40, 1.58],
    "yhi":  [2.42, 2.42, 2.41, 2.39, 2.37, 2.35, 2.32, 2.25, 2.12, 1.95, 1.74],
    "xd":   [2.82, 2.80, 2.80, 2.82, 2.84, 2.87, 2.92, 3.02, 3.14, 3.28, 3.48],
}


def cove_cutter():
    C = curves(COVE)
    zs = np.r_[np.linspace(-2.95, -2.55, 3), np.linspace(-2.25, 3.05, 9), [3.30, 3.55]]
    rings = []
    for z in zs:
        ylo, yhi, xd = float(C["ylo"](z)), float(C["yhi"](z)), float(C["xd"](z))
        far = 4.6
        h = yhi - ylo
        f = min(0.12, 0.22 * h)
        # the floor (a ledge) in from outside, a small fillet, the back wall straight up, a tight turn into the ceiling
        # under the shoulder, the ceiling out
        sec = [(far, ylo), (xd + 0.10, ylo), (xd + 0.025, ylo + 0.3 * f), (xd, ylo + f)]
        wall = hseg((xd, ylo + f), (0, 1), (xd + 0.30, yhi), unit(1, 0.04), 7, 0.72, 0.22)
        sec += [tuple(p) for p in wall] + [(far, yhi + 0.06)]
        # the front end (the fender's trailing edge) rakes back toward the bottom
        lean = 0.32 * float(smooth01((-2.2 - z) / 0.75))
        rings.append([(x, y, z + lean * float(np.clip((2.42 - y) / 1.46, 0, 1))) for x, y in sec])
    p = loft_closed(rings, PAINT)
    # the floor (the ledge) glows: faces looking up at the floor's height
    c = p.co[p.tv].mean(1)
    n = np.cross(p.co[p.tv[:, 1]] - p.co[p.tv[:, 0]], p.co[p.tv[:, 2]] - p.co[p.tv[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    ylo = C["ylo"](c[:, 2])
    p.mi[(np.abs(c[:, 1] - ylo) < 0.01) & (np.abs(n[:, 1]) > 0.95)] = ACCENT
    return p


# ---------------------------------------------------------------- canopy (glass) and cabin

CANOPY = {  # plan half-width of the glass's base, the roof's centre line, the base's lean, the section's fullness
    "z":    [-2.95, -2.72, -2.35, -1.70, -0.80, 0.20, 1.10, 2.00, 2.80, 3.50, 4.05, 4.42, 4.58],
    "wb":   [0.00, 0.95, 1.58, 2.16, 2.50, 2.65, 2.68, 2.61, 2.40, 2.02, 1.42, 0.72, 0.00],
    "zr":   [2.55, 2.74, 3.00, 3.42, 3.86, 4.16, 4.28, 4.24, 4.04, 3.70, 3.34, 3.06, 2.97],
    "lean": [0.80, 0.75, 0.62, 0.45, 0.36, 0.33, 0.33, 0.34, 0.38, 0.48, 0.62, 0.75, 0.80],
}
CANOPY_TUCK = 0.04
CABIN_FLOOR = 0.75


def canopy_base(C, z, surf):
    wb = max(float(C["wb"](z)), 0.0)
    h = surf.ray_cast(Vector((wb, 9.0, z)), Vector((0, -1, 0)))
    return wb, (h[0].y if h[0] is not None else 2.7)


def glass_canopy(surf, n_round=7, n_st=15):
    """The canopy glass (right half): stations along z; each section a curve from its base on the body (tucked under it)
    leaning in, over to the roof's centre line. The ends close to a point."""
    C = curves(CANOPY)
    z0, z1 = CANOPY["z"][0], CANOPY["z"][-1]
    t = np.linspace(0, 1, n_st)
    zs = z0 + (z1 - z0) * (0.5 - 0.5 * np.cos(np.pi * t))
    secs = []
    for z in zs:
        wb, yb = canopy_base(C, z, surf)
        yb -= CANOPY_TUCK
        yr = max(float(C["zr"](z)), yb)
        lean = float(C["lean"](z))
        B, A = np.array((wb, yb)), np.array((0.0, yr))
        sec = np.vstack([[B], hseg(B, unit(-lean, 1), A, (-1, 0), n_round, 0.55, 0.72)])
        secs.append(np.c_[sec[:, 0], sec[:, 1], np.full(len(sec), z)])
    co = np.array(secs).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(len(zs), n_round + 1)
    tv, _ = tri_split(co, quads_to_tris(grid))
    p = Part(co, tv, GLASS)
    return orient_by(p, lambda c: np.array((0.0, 1.6, c[2])))


CABIN_Z = (-2.30, -0.95, 2.35)   # firewall, the dash's rear face, the rear bulkhead
DASH_TOP = 2.55                   # the dash's top (the brief's limit: 2.75 at z -1.0)
KNEE_TOP = 1.85                   # the footwell's roof under the dash


def canopy_outline(z0, z1, inset, n=24):
    C = curves(CANOPY)
    right = [(max(float(C["wb"](z)) - inset, 0.03), z) for z in np.linspace(z0, z1, n)]
    return right + [(-x, z) for x, z in right[::-1]]


def cabin_cutters(surf):
    """The cabin: the upper tub (seats) and the footwell under the dash, the glass's outline cut from the dash's top up,
    and shallow dark panels under the glass ahead of the dash and behind the bulkhead. The dash is the body's own block
    between the footwell's roof and the column's floor."""
    fw, dash, bulk = CABIN_Z
    upper = prism(rrect(-CABIN_HALF, CABIN_HALF, dash, bulk, 0.35, 3), CABIN_FLOOR, 2.60, "y", TRIM)
    foot = prism(rrect(-2.45, 2.45, fw, dash + 0.05, 0.30, 3), CABIN_FLOOR, KNEE_TOP, "y", TRIM)
    # under the glass from the firewall back, from the dash's top up (behind the bulkhead a dark tray: no paint shows through
    # the glass there); ahead of the firewall the windscreen's foot lies on the painted cowl
    column = prism(canopy_outline(fw, CANOPY["z"][-1] - 0.10, COLUMN_INSET, 30), DASH_TOP, 6.0, "y", TRIM)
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
                   lambda x: 0.10 * math.sqrt(max(1.0 - (2 * lamp_t(x) - 1) ** 6, 0.0)) + 0.02, 0.22, True, HEAD)
    return [brow, lamp]


# the tail: a full-width light blade, its main feature (orange in the middle, the red tail lamps at its ends), the plate's
# flat patch, the two BOOST outlets (their bottoms glow)
TAIL_BLADE_Y, TAIL_BLADE_H, TAIL_BLADE_D = 1.70, 0.11, 0.20   # centre, half-height (0.22 tall), depth of its recess
TAIL_LAMP_X = (1.28, 1.86)            # the right red tail lamp; the orange blade between them (x +-1.20)
PLATE = (0.85, 0.98, 1.50)            # half width, bottom, top
OUTLETS = ((1.42, 1.24),)             # right-hand outlet centre (x, y); the left mirrored
OUTLET_R, BEZEL_R = 0.20, 0.27


def tail_lights(surf):
    yc = lambda x: TAIL_BLADE_Y
    # (the whole slot glows, its walls too: deep as it is, it still reads from three-quarters behind)
    centre = channel(surf, np.linspace(-1.20, 1.20, 13), yc, lambda x: TAIL_BLADE_H, TAIL_BLADE_D, False, ACCENT,
                     wall_mi=ACCENT)
    # (the lamp's outer end narrows with the tail's rounded corner)
    lamp = channel(surf, np.linspace(TAIL_LAMP_X[0], TAIL_LAMP_X[1], 7), yc,
                   lambda x: TAIL_BLADE_H * (1.0 - 0.45 * float(smooth01((x - 1.66) / 0.20))), TAIL_BLADE_D, False, TAIL,
                   wall_mi=TAIL)
    # the plate's patch: a flat recess square to the leaning tail face, 0.05 deep at its centre
    P, n = surface_frame(surf, 0.0, (PLATE[1] + PLATE[2]) / 2)
    P[0], n[0] = 0.0, 0.0
    n /= np.linalg.norm(n)
    up = np.array((0.0, 1.0, 0.0)) - n * n[1]
    up /= np.linalg.norm(up)
    o = rrect(-PLATE[0], PLATE[0], PLATE[1] - P[1], PLATE[2] - P[1], 0.05, 2)
    plate = loft_closed([[P + np.array((u, 0.0, 0.0)) + up * v + n * w for u, v in o] for w in (0.4, -0.05)], TRIM)
    return [centre, lamp, plate], (P - n * 0.05, n)


def surface_frame(surf, x, y):
    """The tail surface's point at (x, y) and its outward normal (toward +z)."""
    h = surf.ray_cast(Vector((x, y, 20.0)), Vector((0, 0, -1)))
    P, n = np.array(h[0]), np.array(h[1])
    return P, (n if n[2] > 0 else -n) / np.linalg.norm(n)


def outlet_parts(surf):
    """The two BOOST outlets: a raised bezel ring each (union) and the hole through it (cut)."""
    rings, holes, exits = [], [], []
    for sx in (-1, 1):
        for ox, oy in OUTLETS:
            # square to the tail face there: built round +z at the origin, turned onto the face's normal
            P, n = surface_frame(surf, sx * ox, oy)
            rot = np.array(Vector((0, 0, 1)).rotation_difference(Vector(n)).to_matrix())
            ring = lathe([(OUTLET_R - 0.01, -0.10), (OUTLET_R - 0.01, 0.045), (BEZEL_R, 0.045), (BEZEL_R, -0.10),
                          (OUTLET_R - 0.01, -0.10)], 16, [TRIM] * 4, sharp_rows=(1, 2))
            hole = prism([(OUTLET_R * math.cos(a), OUTLET_R * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 17)[:-1]],
                         0.45, -0.45, "z", TRIM)
            # its bottom (the inner end cap, around vertex 2 * 16 + 1) glows: the eye sees into the outlet
            hole.mi[(hole.tv == 2 * 16 + 1).any(1)] = ACCENT
            rings.append(outward(weld(Part(ring.co @ rot.T + P, ring.tv, ring.mi, ring.sharp))))
            holes.append(outward(weld(Part(hole.co @ rot.T + P, hole.tv, hole.mi))))
            exits.append((P + n * 0.045, n))
    return rings, holes, exits


MOUTH = (1.30, 0.20, 0.56, 0.96, 1.035)   # straight part's half width, the rounded ends' reach, bottom, top at the middle and at x 1.30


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
    x = float(curves(BODY)["xV"](-3.22))
    return groove(surf, [(u, 0.0, -3.22) for u in np.linspace(-x, x, 15)], 0.045, 0.05)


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
    return prism([(-0.5, 6.50), (0.30, 6.50), (1.00, 8.75), (-0.5, 8.75)], -DIFF_X, DIFF_X, "x", TRIM)


def mouth_vane():
    """A slim vane across the intake at half its height, its ends run into the intake's walls."""
    return prism(rrect(-1.56, 1.56, 0.74, 0.78, 0.018, 2), -8.22, -7.40, "z", TRIM)


def canopy_frame(surf):
    """The thin dark frame round the glass's base: a strip on the body along the base outline, each half run from just past
    the centre line at the front tip to just past it at the rear tip (the two halves overlap there)."""
    C = curves(CANOPY)
    zs = np.r_[CANOPY["z"][0], np.linspace(CANOPY["z"][0] + 0.02, CANOPY["z"][-1] - 0.02, 60), CANOPY["z"][-1]]
    path = [(max(float(C["wb"](z)), 0.0), 9.0, z) for z in zs]
    path = [(-0.06, 9.0, zs[0] - 0.005)] + path + [(-0.06, 9.0, zs[-1] + 0.005)]
    right = surface_strip(surf, path, FRAME_W, TRIM, proud=0.03, sink=0.05, n=20, up_hint=(0, 1, 0))
    return [outward(weld(right)), outward(weld(right.mirrored()))]


HOOP_Z, HOOP_W = 2.55, 0.14   # the hoop over the glass behind the seats (the rear bulkhead is at z 2.35): where, how wide


def canopy_hoop(surf):
    """A slim hoop over the glass behind the seats, in the body's colour (so the bubble is not a bare dome): a band round the
    glass's own section at HOOP_Z, from 0.06 under the glass to 0.05 over it, its feet run 0.12 on into the body."""
    C = curves(CANOPY)
    wb, yb = canopy_base(C, HOOP_Z, surf)
    B, A = np.array((wb, yb - CANOPY_TUCK)), np.array((0.0, max(float(C["zr"](HOOP_Z)), yb)))
    sec = np.vstack([[B], hseg(B, unit(-float(C["lean"](HOOP_Z)), 1), A, (-1, 0), 7, 0.55, 0.72)])    # base to top
    foot = B + unit(*(B - sec[1])) * 0.12
    half = np.vstack([[foot], sec])                                       # the foot, the base .. the top
    path = np.vstack([half * (-1, 1), half[::-1][1:]])                    # left foot .. top .. right foot
    tan = np.gradient(path, axis=0)
    nrm = np.c_[tan[:, 1], -tan[:, 0]]
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    nrm *= np.sign(((path - (0.0, 1.8)) * nrm).sum(1))[:, None]           # out of the bubble
    rings = []
    for p, n in zip(path, nrm):
        pi, po = p - n * 0.06, p + n * 0.05
        rings.append([(pi[0], pi[1], HOOP_Z - HOOP_W / 2), (pi[0], pi[1], HOOP_Z + HOOP_W / 2),
                      (po[0], po[1], HOOP_Z + HOOP_W / 2), (po[0], po[1], HOOP_Z - HOOP_W / 2)])
    return loft_closed(rings, PAINT)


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
SHELL = []    # the uncut half shell (the light-gap rays test where it is solid)
REF = []      # the uncut whole shell: the paint's shading is taken from it (shade_like_shell)


def counts(p):
    return {ROLES[k]: int((p.mi == k).sum()) for k in range(len(ROLES)) if (p.mi == k).any()}


def build():
    body = body_shell()
    SHELL[:] = [body]
    log("shell", len(body.tv))
    surf0 = bvh(join_parts([body, body.mirrored()]))  # the whole shell, for rays on both sides of the centre line
    glass = glass_canopy(surf0)
    # A: the cuts, on the whole (mirrored) shell: cut on the half shell, cutters that cross its centre plane left it open (the
    # exact solver then misjudged inside / outside in the later booleans and dropped whole parts). Right-hand cutters go in
    # with their mirror images; the small openings first, then the wells and the cove, the cabin last; one boolean each
    # (a many-operand boolean lost a cutter's faces, measured on the head lamps' lenses)
    tl, plate = tail_lights(surf0)
    nl = nose_lights(surf0)
    right = nl + [tl[1], vent_cutter(), swept_wheel((WHEEL_X, WHEEL_R, AXLE_F), TYRE_HW[0], STEER, TRIM),
                  swept_wheel((WHEEL_X, WHEEL_R, AXLE_R), TYRE_HW[1], 0.0, TRIM), cove_cutter()]
    cut = [mouth_cutter(surf0), bonnet_rear_groove(surf0), tl[0], tl[2], diffuser()]
    cut += [q for c in right for q in (c, outward(c.mirrored()))] + cabin_cutters(surf0)
    whole = close_half(body)
    REF[:] = [whole]
    for c in cut:
        whole = boolean(whole, [c])
    whole = planar_dissolve(whole, keep=(PAINT, ACCENT, HEAD, TAIL))
    whole = planar_dissolve(whole, angle=0.05, keep=(TRIM, ACCENT, HEAD, TAIL))
    log("A: cut", len(whole.tv), counts(whole), quality(whole))
    # B: the parts joined on, each a closed solid (the union drops what is buried in the body). One boolean per part: in one
    # multi-operand boolean the exact solver dropped the later parts (measured: the seats vanished)
    rings, holes, exits = outlet_parts(surf0)
    seat = seat_right()
    add = [mouth_vane(), splitter(), seat, seat.mirrored()]
    for p in door_card_right():
        add += [p, p.mirrored()]
    add += console() + [dash_line()]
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
    # the canopy's frame strips and the outlets' bezels stay separate closed parts set into the surface: joined by a boolean,
    # each split the body's curved faces along its whole edge (measured: about 1,550 more triangles per frame strip)
    car = weld(join_parts([whole, mirror_whole(glass)] + canopy_frame(surf0) + rings + [canopy_hoop(surf0)]), 1e-6)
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
    "Accent": ((255, 100, 10), 0.4, 3.0, 0.0),
    "HeadLamp": ((236, 243, 255), 0.3, 4.0, 0.0),
    "TailLamp": ((200, 16, 24), 0.3, 4.0, 0.0),
    "Glass": ((40, 46, 54), 0.05, 0.0, 0.0),
    "Interior": ((232, 226, 212), 0.6, 0.0, 0.0),
}
COLOUR_PAINT = (240, 240, 236)   # the car's own colour (the game's default paint is near white)
GLASS_ALPHA = 0.60   # opacity: the game's glass is Transparency 0.2 .. 0.4 (the brief); the renders show 0.4


def material(name, rgb, rough=0.5, glow=0.0, alpha=1.0, metallic=0.0):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin_ = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin_, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
        m.use_backface_culling = True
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
    """Plain dark cylinders where the game's wheels go (never exported), a light disc on each outer face."""
    out = []
    for z, hw in ((AXLE_F, TYRE_HW[0]), (AXLE_R, TYRE_HW[1])):
        tyre = lathe([(0.0, -hw), (WHEEL_R - 0.25, -hw), (WHEEL_R, -hw + 0.12), (WHEEL_R, hw - 0.12),
                      (WHEEL_R - 0.25, hw), (0.0, hw)], 32, [0, 0, 0, 0, 0], axis="x")
        disc = lathe([(0.0, hw + 0.03), (WHEEL_R - 0.30, hw + 0.03)], 32, [1], axis="x")
        right = join_parts([tyre, disc]).moved((WHEEL_X, WHEEL_R, z))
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


def standin_objects():
    w = to_object(wheel_standins(), "wheels_standin")
    # (slots set in place: clearing the slots would put every face on the first one)
    w.data.materials[0] = material("standin_tyre", (22, 22, 24), 0.8)
    w.data.materials[1] = material("standin_disc", (176, 178, 182), 0.5)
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


WING_AT = np.array((0.0, 2.45, 7.35))
WING_W = 4.3      # the game's wing span here (the flat deck's width at `at`, 4.84, less about 0.5: the coordinator's rule)


def wing_pad(roles):
    """The game's wing over the deck pad (the coordinator's numbers): stowed blade x +-w/2, z +-0.45 over `at` (the deck
    never above `at`); posts at x +-1.65 * w / 6.9, z +0.05 .. +0.25 (the deck within 0.15 of `at`); deployed endplates
    0.56 under a blade 0.72 over `at`, leaning 0.2 out (scaled)."""
    tree = bvh(join_parts([p for r, p in roles.items() if r != "Glass"]))
    s = WING_W / 6.9
    blade = [deck_height(tree, x, z) for x in np.linspace(-WING_W / 2, WING_W / 2, 33)
             for z in np.linspace(WING_AT[2] - 0.45, WING_AT[2] + 0.45, 10)]
    posts = [deck_height(tree, sx * 1.65 * s, z) for sx in (-1, 1) for z in np.linspace(WING_AT[2] + 0.05, WING_AT[2] + 0.25, 5)]
    ex = WING_W / 2 + 0.2 * s
    plates = [deck_height(tree, sx * (ex + dx), z) for sx in (-1, 1) for dx in (-0.06, 0.0, 0.06)
              for z in np.linspace(WING_AT[2] - 0.45, WING_AT[2] + 0.45, 7)]
    flat = [x for x in np.linspace(0, 3, 301) if abs(deck_height(tree, x, WING_AT[2]) - WING_AT[1]) < 0.01]
    return {"at": WING_AT.round(3).tolist(), "normal": [0, 1, 0], "width": WING_W,
            "deck_highest_under_stowed_blade": round(max(blade) - WING_AT[1], 4),
            "posts_x": round(1.65 * s, 3), "posts_deck_offset": [round(min(posts) - WING_AT[1], 4), round(max(posts) - WING_AT[1], 4)],
            "endplates_x": round(ex, 3), "endplate_bottom_y": round(WING_AT[1] + 0.72 - 0.56, 3),
            "deck_highest_under_endplates": round(max(plates), 3),
            "flat_half_width_at_at": round(max(flat) if flat else 0.0, 2)}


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
            if sh.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))[0] is None:
                continue
            n_u += 1
            if opaque.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))[0] is None:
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
    zs_plan = np.arange(-8.4, 8.41, 0.05)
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
        "accent": [255, 100, 10], "trim": list(LOOK["Trim"][0]),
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
    set_looks(obs, paint=COLOUR_PAINT)
    done.append(shoot(cam, car + stand, "front3q", os.path.join(REN, "front3q_colour.png"), frame))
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
        shutil.copyfile(os.path.join(REN, "front3q.png"), os.path.join(REN, "rounds", "front3q_r%s.png" % rnd))
    return done


# ---------------------------------------------------------------- main

def fail_if(cond, what):
    if cond:
        raise SystemExit("CHECK FAILED: " + what)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    rnd = args[args.index("--round") + 1] if "--round" in args else None
    views = args[args.index("--views") + 1].split(",") if "--views" in args else ["front3q", "side", "top", "front", "rear", "rear3q"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(REN, exist_ok=True)
    cam = setup_render()
    car, half = build()
    roles = split_roles(car)
    tris = {r: len(p.tv) for r, p in roles.items()}
    log(tris, "total", sum(tris.values()))
    obs = {r: finish(p, "Solara_" + r) for r, p in roles.items()}
    stand = standin_objects()
    if quick:
        show(obs, cam, views, "wip_", extra=stand)
        log("DONE (quick)")
        return
    # ---- checks (fail loudly)
    rep = {"car": "Solara", "round": rnd, "frame": "game: studs, +Y up, nose -Z, +X right, wheels on y = 0", "tris": tris,
           "tris_total": sum(tris.values())}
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
    fail_if(wp["deck_highest_under_endplates"] > wp["endplate_bottom_y"] - 0.02, "deck under the endplates: %s" % wp)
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
    rep["game"] = game_numbers(roles, wc, wp)
    log("game", rep["game"])
    # ---- renders
    dummy = extra_object(dummy_part(), "dummy", (70, 110, 170))
    yoke = extra_object(yoke_standin(), "yoke_standin", (190, 192, 196), 0.4)
    rep["renders"] = [os.path.relpath(p, HERE) for p in render_all(obs, cam, stand, dummy, yoke, rnd)]
    with open(os.path.join(OUT, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
    log("DONE")


if __name__ == "__main__":
    main()