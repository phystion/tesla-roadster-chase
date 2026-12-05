"""Orbit, the hover runabout of Tesla Roadster Chase, modelled by code (Blender 5.2, headless; improve\\BRIEF_COMMON.md).

  "D:\\Program Files\\Steam\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python model.py -- [--quick] [--round N]

Every mesh is built straight in the GAME'S frame: Roblox studs, +Y up, the nose toward -Z, +X = the car's right, the road
at y = 0 (Blender keeps the numbers as they are; both frames are right-handed, so nothing is turned or mirrored at export).
Writes export\\<Role>.obj (the upload form tools\\kit_upload.lua reads: "# center" / "# size", one v + vn per corner vertex,
positions about the mesh's box centre) + export\\report.json and the renders in renders\\; --round N also keeps
renders\\rounds\\front3q_r<N>.png. The checks fail loudly (exit code 1) after the report is written.
--quick: build and render renders\\wip_*.png only (front3q, side, top, rear3q, front, below; no checks, no export);
--colour paints them Orbit Yellow, --wire adds a wireframe still.
The hover units are the game's own wheels lying flat (round 4): stand-ins in the renders, never exported.

Helpers (Part, booleans, lofts, strips, close_half, measurements, stills) follow tools\\model_cars.py (Nightfall / Solara).
"""
import bpy, bmesh, json, math, os, sys, time
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT = os.path.join(HERE, "export")
RENDERS = os.path.join(HERE, "renders")
ROUNDS = os.path.join(RENDERS, "rounds")
T0 = time.time()

# material indices while building; Cap = the half body's x = 0 face (dropped by close_half)
P_, T_, A_, H_, L_, G_, I_, C_ = range(8)
ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")
SMOOTH_ANGLE = 48.0  # degrees: sharper edges render hard; designed creases are marked hard whatever their angle
                     # (48: the ring's and the hoop's ten-sided sections turn up to 45 degrees a facet and stay round)
BUDGET = dict(car=12000, interior=4000, mesh=10000)


def log(*a):
    print("[%6.1f]" % (time.time() - T0), *a, flush=True)


CHECKS = []


def check(ok, what, value=None):
    CHECKS.append({"check": what, "ok": bool(ok), "value": value})
    log("CHECK", "ok  " if ok else "FAIL", what, value if value is not None else "")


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


def resample(poly, n):
    """n + 1 points evenly spaced by arc length along a polyline, ends included."""
    poly = np.asarray(poly, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(poly, axis=0), axis=1))]
    s = np.linspace(0, d[-1], n + 1)
    return np.stack([np.interp(s, d, poly[:, k]) for k in range(poly.shape[1])], 1)


def resample_weighted(poly, n, k_turn):
    """n + 1 points along a 2D polyline spaced by arc length plus k_turn studs per radian of turning (denser where it
    curves), ends included."""
    poly = np.asarray(poly, float)
    seg = np.linalg.norm(np.diff(poly, axis=0), axis=1)
    d = np.diff(poly, axis=0)
    ang = np.unwrap(np.arctan2(d[:, 1], d[:, 0]))
    turn = np.abs(np.diff(ang))
    w = seg.copy()
    w[:-1] += k_turn * turn / 2
    w[1:] += k_turn * turn / 2
    s = np.r_[0, np.cumsum(w)]
    t = np.linspace(0, s[-1], n + 1)
    return np.stack([np.interp(t, s, poly[:, k]) for k in range(poly.shape[1])], 1)


# ---------------------------------------------------------------- mesh parts (arrays)

class Part:
    """Triangles with a material index per face and optional hard edges (vertex pairs)."""

    def __init__(self, co, tv, mi, sharp=()):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.tv = np.asarray(tv, np.int64).reshape(-1, 3)
        self.mi = np.broadcast_to(np.asarray(mi, np.int64), (len(self.tv),)).copy()
        self.sharp = np.asarray(sharp, np.int64).reshape(-1, 2)

    def mirrored(self):
        return Part(self.co * (-1, 1, 1), self.tv[:, ::-1], self.mi, self.sharp)


def join_parts(parts):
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
    """Each quad (a, b, c, d) as two triangles along its shorter diagonal; degenerate ones (repeated ids) dropped."""
    a, b, c, d = np.asarray(quads).T
    ac = np.linalg.norm(co[a] - co[c], axis=1)
    bd = np.linalg.norm(co[b] - co[d], axis=1)
    t1 = np.where((ac <= bd)[:, None], np.c_[a, b, c], np.c_[a, b, d])
    t2 = np.where((ac <= bd)[:, None], np.c_[a, c, d], np.c_[b, c, d])
    tv = np.vstack([t1, t2])
    src = np.r_[np.arange(len(a)), np.arange(len(a))]
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2])
    return tv[ok], src[ok]


def coons(bottom, top, left, right):
    """Grid (len(left), len(bottom), dim) filling four boundary curves (bottom / top along u, left / right along v)."""
    b, t, l, r = (np.asarray(c, float) for c in (bottom, top, left, right))
    if b.ndim == 1:
        b, t, l, r = b[:, None], t[:, None], l[:, None], r[:, None]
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


def box_part(lo, hi, mi):
    lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    co = np.array([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], float)
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    tv = np.array([t for a, b, c, d in q for t in ((a, b, c), (a, c, d))])
    return Part(co, tv, mi, [(a, b) for a, b in ((0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4),
                                                  (0, 4), (1, 5), (2, 6), (3, 7))])


def lathe(profile, n, mats, centre=(0, 0, 0), axis="y", start=0.0, sharp_rows=()):
    """Surface of revolution: profile [(r, h)] (h along the axis), n steps round; mats = material per profile segment.
    Points with r = 0 collapse to one vertex. axis "x" / "y" / "z" (cyclic permutations: the handedness is kept), or a
    3x3 matrix whose columns are the local (u, v, axis) frame. Faces are not oriented here (outward() does it)."""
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
    tv, src = tri_split(co, np.array(quads))
    sharp = [(rings[k][j], rings[k][(j + 1) % n]) for k in sharp_rows for j in range(n) if profile[k][0] > 1e-6]
    if isinstance(axis, str):
        co = co[:, {"z": [0, 1, 2], "x": [2, 0, 1], "y": [1, 2, 0]}[axis]]
    else:
        co = co @ np.asarray(axis, float).T
    return Part(co + np.asarray(centre, float), tv, np.asarray(qm)[src], sharp)


def frame_of(n, up=(0, 1, 0)):
    """A right-handed frame (U, V, n): V = `up` made square to n, U = V x n (so U x V = n)."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    V = np.asarray(up, float) - np.dot(up, n) * n
    V /= np.linalg.norm(V)
    U = np.cross(V, n)
    return U, V, n


def prism3(outline, origin, U, V, W, w0, w1, mat, mat0=None, mat1=None):
    """A closed prism: a convex outline [(u, v)] in the plane through origin spanned by U, V, extruded from w0 to w1
    along W; sides `mat` (one material, or a list: one per outline segment j -> j + 1), the w0 cap mat0, the w1 cap
    mat1 (default: the first side's). Oriented outward."""
    o = np.asarray(outline, float)
    n = len(o)
    seg = list(mat) if isinstance(mat, (list, tuple)) else [mat] * n
    O, U, V, W = (np.asarray(a, float) for a in (origin, U, V, W))
    co = [O + U * u + V * v + W * w for w in (w0, w1) for u, v in o]
    c = o.mean(0)
    co += [O + U * c[0] + V * c[1] + W * w0, O + U * c[0] + V * c[1] + W * w1]
    tv, mi = [], []
    for j in range(n):
        j1 = (j + 1) % n
        tv += [(j, j1, n + j1), (j, n + j1, n + j)]; mi += [seg[j], seg[j]]
        tv.append((2 * n, j1, j)); mi.append(seg[0] if mat0 is None else mat0)
        tv.append((2 * n + 1, n + j, n + j1)); mi.append(seg[0] if mat1 is None else mat1)
    sharp = [(j, (j + 1) % n) for j in range(n)] + [(n + j, n + (j + 1) % n) for j in range(n)]
    p = Part(np.array(co), tv, mi, sharp)
    centre = np.array(co)[:2 * n].mean(0)
    return orient_by(p, lambda x: centre)


def stadium(u0, u1, v0, v1, n=6):
    """A convex outline: the rectangle u0..u1 x v0..v1 with both u ends rounded (half circles)."""
    r = (v1 - v0) / 2
    vc = (v0 + v1) / 2
    pts = []
    for cu, a0 in ((u1 - r, -math.pi / 2), (u0 + r, math.pi / 2)):
        for k in range(n + 1):
            a = a0 + math.pi * k / n
            pts.append((cu + r * math.cos(a), vc + r * math.sin(a)))
    return pts


def rounded_rect(u0, u1, v0, v1, r, n=3):
    """A convex outline: a rectangle with its four corners rounded by r (n steps each)."""
    pts = []
    for cu, cv, a0 in ((u1 - r, v0 + r, -math.pi / 2), (u1 - r, v1 - r, 0.0), (u0 + r, v1 - r, math.pi / 2),
                       (u0 + r, v0 + r, math.pi)):
        for k in range(n + 1):
            a = a0 + (math.pi / 2) * k / n
            pts.append((cu + r * math.cos(a), cv + r * math.sin(a)))
    return pts


def clip_poly(poly, keep):
    """Sutherland-Hodgman: a convex polygon [(x, z)] clipped by half-planes keep = [(axis, value, sign)] (keep the side
    where sign * (p[axis] - value) >= 0)."""
    pts = [np.asarray(p, float) for p in poly]
    for ax, val, sg in keep:
        out = []
        for k in range(len(pts)):
            a, b = pts[k], pts[(k + 1) % len(pts)]
            fa, fb = sg * (a[ax] - val), sg * (b[ax] - val)
            if fa >= 0:
                out.append(a)
            if fa * fb < 0:
                out.append(a + (b - a) * (fa / (fa - fb)))
        pts = out
    # a cut landing next to an outline point leaves two almost on top of each other: one is enough (a sliver side
    # face on the prism made from it breaks the boolean)
    keep = [p for k, p in enumerate(pts) if np.linalg.norm(p - pts[k - 1]) > 2e-3]
    return np.array(keep)


# ---------------------------------------------------------------- Blender objects

PLACEHOLDER = []


def placeholder_materials(n):
    while len(PLACEHOLDER) < n:
        PLACEHOLDER.append(bpy.data.materials.new("m%02d" % len(PLACEHOLDER)))
    return PLACEHOLDER[:n]


def to_object(part, name, nmat=8):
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


def boolean(base, cutters, op="DIFFERENCE"):
    """base Part minus (or plus) cutter Parts (exact solver), faces keeping their material indices."""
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
    """Merge coincident vertices; collapse degenerate edges and faces (dissolve_degenerate keeps a closed surface
    closed, where deleting them would leave holes); drop doubled faces and unused vertices (sharp edges kept)."""
    ob = to_object(part, "weld")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bmesh.ops.dissolve_degenerate(bm, dist=dist, edges=bm.edges[:])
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
    return drop_specks(out)


def drop_specks(part):
    """A speck a boolean left floating over a surface already closed round it (a few faces, almost no area, edges of
    their own only): dropped."""
    if not len(part.tv):
        return part
    tv = part.tv
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1)
    _, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    face_open = (cnt[inv.ravel()] != 2).reshape(3, -1).any(0)
    lab = islands_of(tv)
    area = 0.5 * np.linalg.norm(np.cross(part.co[tv[:, 1]] - part.co[tv[:, 0]], part.co[tv[:, 2]] - part.co[tv[:, 0]]), axis=1)
    bad = np.zeros(len(tv), bool)
    for L in np.unique(lab[face_open]):
        f = lab == L
        if f.sum() <= 4 and area[f].sum() < 1e-5:
            bad |= f
    if not bad.any():
        return part
    return Part(part.co, tv[~bad], part.mi[~bad], part.sharp)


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


def open_edges(part):
    """Edges not shared by exactly two faces, with where they are."""
    e = np.sort(np.vstack([part.tv[:, [0, 1]], part.tv[:, [1, 2]], part.tv[:, [2, 0]]]), 1)
    ue, cnt = np.unique(e, axis=0, return_counts=True)
    bad = np.flatnonzero(cnt != 2)
    return len(bad), [[round(float(v), 3) for v in part.co[ue[i]].mean(0)] + [int(cnt[i])] for i in bad[:16]]


def planar_dissolve(part, angle=0.6, keep=()):
    """Merge coplanar faces of one material and re-triangulate; faces of the `keep` materials are left as they are."""
    ob = to_object(part, "dissolve")
    bm = bmesh.new(); bm.from_mesh(ob.data)

    def free(el):
        return all(f.material_index not in keep for f in el.link_faces)
    fv, fe = [v for v in bm.verts if free(v)], [e for e in bm.edges if free(e)]
    if "--debug" in sys.argv:
        log("  dissolve: verts %d/%d edges %d/%d sharp %d smooth faces %d/%d" % (
            len(fv), len(bm.verts), len(fe), len(bm.edges), sum(not e.smooth for e in bm.edges),
            sum(f.smooth for f in bm.faces), len(bm.faces)))
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False,
                             verts=fv, edges=fe, delimit={"MATERIAL", "SHARP"})
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def cap_polygon(verts, loop):
    """Triangles filling a planar loop of vertex ids (bmesh triangle fill)."""
    bm = bmesh.new()
    vs = [bm.verts.new(verts[i]) for i in loop]
    for k in range(len(vs)):
        bm.edges.new((vs[k], vs[(k + 1) % len(vs)]))
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=list(bm.edges))
    idx = {v: loop[k] for k, v in enumerate(vs)}
    tris = [[idx[v] for v in f.verts] for f in bm.faces if len(f.verts) == 3 and all(v in idx for v in f.verts)]
    bm.free()
    return np.array(tris, np.int64).reshape(-1, 3)


def close_half(part):
    """Drop the faces on the symmetry plane, snap its vertices to x = 0, mirror, weld: the whole part, exactly
    symmetric."""
    co = part.co.copy()
    on = np.abs(co[:, 0]) < 2e-5
    co[on, 0] = 0.0
    keep = ~on[part.tv].all(1)
    half = Part(co, part.tv[keep], part.mi[keep], part.sharp)
    return weld(join_parts([half, half.mirrored()]), 1e-6)


def mirror_whole(part):
    return join_parts([part, part.mirrored()])


def surface_strip(surf, path, width, mi, proud=0.03, sink=0.04, n=None, up_hint=None):
    """A thin bar following `path` (points near the surface `surf`, a BVH), its top `proud` above the surface and its
    walls going `sink` into it (no bottom: it is inside the body). Projected along -up_hint."""
    path = resample(np.asarray(path, float), (n or len(path)) - 1)
    hits = [surf.ray_cast(Vector(p), -Vector(up_hint)) for p in path]
    hits = [h if h[0] is not None else surf.find_nearest(Vector(p)) for h, p in zip(hits, path)]
    pts = np.array([h[0] for h in hits])
    nrm = np.array([h[1] for h in hits])
    nrm = np.where((nrm @ np.asarray(up_hint, float) < 0)[:, None], -nrm, nrm)
    for _ in range(2):
        nrm = np.array([np.mean(nrm[max(0, i - 1):i + 2], 0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    tan = np.gradient(pts, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(nrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    hw = width / 2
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


def ribbon(pts, nrm, side, width, depth, height, mi, back_mi=None):
    """A closed tube along pts: at each point the rectangle side * [-w/2, w/2] x nrm * [-depth, height] (a groove
    cutter: it dips `depth` under the surface). End caps; oriented outward. back_mi: the material of its deepest face
    (the groove's floor), default mi."""
    pts, nrm, side = (np.asarray(a, float) for a in (pts, nrm, side))
    corners = [(-1, -depth), (1, -depth), (1, height), (-1, height)]
    co = np.array([[p + s * sd * width / 2 + n * h for sd, h in corners] for p, n, s in zip(pts, nrm, side)]).reshape(-1, 3)
    m = len(pts)
    grid = np.arange(m * 4).reshape(m, 4)
    tv, src = tri_split(co, quads_to_tris(grid, wrap_j=True))
    mis = np.where(src % 4 == 0, mi if back_mi is None else back_mi, mi)
    caps = [(grid[0][0], grid[0][1], grid[0][2]), (grid[0][0], grid[0][2], grid[0][3]),
            (grid[-1][0], grid[-1][2], grid[-1][1]), (grid[-1][0], grid[-1][3], grid[-1][2])]
    return outward(weld(Part(co, np.vstack([tv, caps]), np.r_[mis, [mi] * 4])))


# ---------------------------------------------------------------- Orbit in the Roadsters' language (round 3): stations and lines

# z stations along the car (the nose toward -Z)
ZN, ZT = -6.80, 6.65        # the bonnet's front edge, the tail's top edge
ZCW, ZAP = -3.60, -3.48     # the windscreen's base (the cowl) on the centre line, the A-pillar's foot
ZRF, ZRR = -1.45, 2.50      # the roof's front and rear corners
ZSW, ZHE = 2.45, 4.70       # the door glass's rear end (the C-pillar's front, behind the heads), the hatch glass's end
LEANN, WARPLN = 0.30, 1.0   # the nose face leans back toward its foot; the lean fades over WARPLN
LEANT, WARPLT = 0.25, 1.2   # the tail face leans in toward its foot
Y_DECK = 3.05               # the rear deck (and the shelf under the hatch glass)
WING_Z = 5.66               # the wing lid's middle
LID = dict(hw=2.22, z0=4.82, zf=5.12, z1=6.30, z2=6.48, h=0.27)   # the raised ducktail lid the game's wing stands on:
                            # it rises out of the hatch's foot (z0 -> zf), flat to z1, then down to the tail; the
                            # wing's endplates hang outside it

# the lower body's crease lines (right half), functions of z
Y_BON = lambda z: 1.96 + 0.84 * (z - ZN) / (ZCW - ZN)          # the bonnet: one flat plane
Y_BELT = pchip([ZCW, ZAP, -2.0, 0.0, ZSW], [2.80, 2.82, 2.88, 2.94, 3.05])
X_T1 = pchip([ZN, -6.0, ZCW, ZAP, -1.5, 0.0, ZSW, 3.6, ZT], [2.05, 2.25, 2.48, 2.60, 2.70, 2.74, 2.68, 2.62, 2.52])
X_K = pchip([ZN, -6.2, -5.2, -4.2, ZAP, 0.0, ZSW, 3.5, 5.0, ZT], [2.35, 2.85, 3.00, 2.98, 2.76, 2.84, 2.78, 2.82, 2.92, 2.88])
DK = pchip([ZN, ZCW, ZAP, ZSW, 3.5, ZT], [0.03, 0.04, 0.03, 0.03, 0.08, 0.08])
X_M = pchip([ZN, -6.4, -5.6, -4.6, -3.4, -2.0, 2.0, 3.4, 4.6, 5.8, ZT],     # (flared over the hover units: the rear
            [2.55, 3.05, 3.28, 3.36, 3.31, 3.28, 3.28, 3.32, 3.40, 3.30, 3.14])  # haunch the widest point)
Y_M = pchip([ZN, -6.2, -5.4, -4.6, -2.0, 2.0, 4.6, ZT], [1.92, 2.06, 2.28, 2.38, 2.40, 2.46, 2.58, 2.70])
Y_D = pchip([ZN, -4.6, -2.0, 2.0, 4.0, 5.6, ZT], [1.25, 1.28, 1.30, 1.40, 1.52, 1.68, 1.80])
Y_L = pchip([ZN, -5.5, -3.6, 2.6, 5.5, ZT], [1.02, 0.96, 0.90, 0.90, 0.98, 1.06])
FLOOR_Y = pchip([ZN, -5.6, -3.6, 2.6, 5.0, ZT], [1.00, 0.92, 0.84, 0.84, 0.92, 1.05])
CH_T0, CH_T1, CH_K, CH_M, CH_D, CH_L, CH_E, CH_F = range(8)


def se_bn(o, dz):
    return (o["bf"], o["nf"]) if dz < 0 else (o["br"], o["nr"])


def se_xz(o, phi):
    """A superellipse outline (half-width a, front / rear half-lengths, exponents) at phi: -pi/2 the front tip, 0 the
    right side, +pi/2 the rear tip."""
    c, s = math.cos(phi), math.sin(phi)
    b, n = se_bn(o, s)
    return o["a"] * abs(c) ** (2.0 / n), o["zc"] + b * math.copysign(abs(s) ** (2.0 / n), s)


def se_normal(o, x, z):
    dz = z - o["zc"]
    b, n = se_bn(o, dz)
    g = np.array((n * abs(x) ** (n - 1) / o["a"] ** n * math.copysign(1, x), n * abs(dz) ** (n - 1) / b ** n * math.copysign(1, dz)))
    return g / np.linalg.norm(g)


def tube(stations, U, V, sec, seg_mats, cap_mat, sharp_pts=(), hub=None):
    """An open tube capped at both ends: at station i the section points sec (u, v) at stations[i] + u U[i] + v V[i];
    seg_mats = the material of each section segment j -> j + 1 (the last one closes the section); the ends are fans
    from each end section's middle (cap_mat), or from the section point `hub` (u, v) for a section that is not convex but
    is star-shaped round it. sharp_pts: section points whose lines along the tube are hard."""
    stations, U, V, sec = (np.asarray(a, float) for a in (stations, U, V, sec))
    S, K = len(stations), len(sec)
    co = (stations[:, None, :] + sec[None, :, 0, None] * U[:, None, :] + sec[None, :, 1, None] * V[:, None, :]).reshape(-1, 3)
    grid = np.arange(S * K).reshape(S, K)
    quads, qm = [], []
    for i in range(S - 1):
        for j in range(K):
            quads.append((grid[i, j], grid[i, (j + 1) % K], grid[i + 1, (j + 1) % K], grid[i + 1, j]))
            qm.append(seg_mats[j])
    tv, src = tri_split(co, np.array(quads))
    if hub is None:
        e0, e1 = co[grid[0]].mean(0), co[grid[-1]].mean(0)
    else:
        e0 = stations[0] + hub[0] * U[0] + hub[1] * V[0]
        e1 = stations[-1] + hub[0] * U[-1] + hub[1] * V[-1]
    co = np.vstack([co, e0, e1])
    c0, c1 = len(co) - 2, len(co) - 1
    caps = [(grid[0][(j + 1) % K], grid[0][j], c0) for j in range(K)] + [(grid[-1][j], grid[-1][(j + 1) % K], c1) for j in range(K)]
    sharp = [(grid[i, j], grid[i + 1, j]) for j in sharp_pts for i in range(S - 1)]
    p = Part(co, np.vstack([tv, caps]), np.r_[np.asarray(qm)[src], np.full(len(caps), cap_mat)], sharp)
    return outward(weld(p, 1e-7))


# the greenhouse: one dark glass sheet from the cowl over the roof down the hatch (as the Roadsters'), framed by a
# body-colour rail each side (the A-pillar, the roof rail, the hatch's side)
X1 = pchip([ZCW - 0.25, ZCW, ZRF, 0.0, ZRR, ZHE + 0.3], [2.48, 2.46, 2.00, 1.97, 1.92, 1.70])
G_ROOF = pchip([ZRF, -0.6, 0.6, 1.6, ZRR], [4.20, 4.27, 4.30, 4.28, 4.22])
CROWN = pchip([ZCW - 0.3, ZRF, 0.0, ZRR, ZHE + 0.3], [0.02, 0.04, 0.06, 0.05, 0.03])
FRAME_SEC = [(-0.07, 0.03), (0.08, 0.03), (0.08, -0.12), (-0.07, -0.12)]   # the rail's section (u out, v up)

# the cabin (the game's seats: hips x +-1.30, z 0.60, cushion top 0.88, head top 3.83, recline 18 degrees)
SEAT_X, HIP_Y, HIP_Z, RECLINE = 1.30, 1.30, 0.60, math.radians(18)
FLOOR_IN, WALL_X, CABIN_Z = 0.89, 2.48, (-3.15, 2.45)
EYE = (-1.30, 3.50, 1.10)
YOKE = dict(at=(-1.30, 2.60, -0.36), tilt=20.0, disc=0.92, depth=0.55)
HEAD_LAMP = dict(x=1.86, y=1.53, hw=0.50, hh=0.18)   # the right head lamp on the nose face (lens 1.00 x 0.36)
THRUST = dict(x=0.72, y=1.43, r=0.19, depth=0.50)    # the two BOOST outlets in the tail valance
PLATE = dict(y=2.15, hw=0.84, hh=0.29)         # the plate recess on the tail (1.68 x 0.58: the plate is 1.5 x 0.44)
TAIL_BAR_Y = 2.90                              # the full-width red tail light bar
HALO_DROP = 0.10                               # the halo's middle under the waist crease M
GROOVES = (-3.25, 1.85)                        # door shut lines (z)
GROOVE = dict(w=0.05, d=0.07)                  # shut lines: width, depth (round 4: deeper, 0.04 x 0.04 before)
# the cowl vent panel (round 5, the user of the round-4 twin vents in Studio: "fix radiator on this car looks strange"):
# ONE dark band at the windscreen's base, the Roadster V1's hood vent; 3.00 of the bonnet's 4.96 (60 %) across, its
# rear edge 0.002 into the dark cowl (z ZCW), 0.66 front to back in plan, 0.14 deep, front corners rounded
PANEL = dict(hw=1.50, z0=-4.26, z1=ZCW + 0.002, depth=0.14, r=0.06)
INTAKE = [(2.30, 2.14), (3.08, 2.14), (3.08, 1.58), (2.72, 1.58)]        # the side intake ahead of each rear arch: (z, y)
INTAKE_DEPTH = 0.14
HIP_Z_GAME = 0.75   # where the game's pose puts the hip joint (DriverPose.HIP, Visuals SEAT.hipZ): checked too

# The hover units (round 4, the user: "remember each car even floating ones need to have the same tieres"): the GAME'S OWN WHEEL
# (Visuals.Kit.wheel: the Roadster's six-bar wheel and tyre, scaled about its axle to the row's radius; the shop's RIMS items repaint
# it) lying flat, its axle vertical, its rim face (the wheel frame's +X, the outer face) DOWN toward the road. Never modelled or
# exported here: drawn in the renders by a stand-in (wheel_standin). Visuals.lua: the tyre is 2.6 across (RW 1.3) and TW 0.9 wide at
# the front, TWR 1.1 at the rear, the rim pieces on its outer face; KitCar scales every piece by radius / 1.3.
WHEEL_R = 1.25                     # the radius
WHEEL_S = WHEEL_R / 1.30           # the scale Kit.wheel puts on the whole wheel, tyre width too
WHEEL_TW = dict(F=0.90, R=1.10)    # tyre widths before that scale (TW, TWR): the flat wheel's height = width x WHEEL_S
WHEEL_X = 2.45                     # the centres' x: the tread pokes about 0.3 past the waist crease M
WHEEL_Z = dict(F=-4.75, R=4.50)
WHEEL_Y = dict(F=1.255, R=1.350)   # the tyres' middles: each rim face 0.82 over the road, the car's lowest point (the hover gap)
CLEAR = 0.15                       # the housing's clearance round each wheel and over it
CLEAR_MIN = 0.12                   # the least clearance the check accepts
BEVEL, RING = 0.06, 0.10           # the emitter (Accent): the arch's bevelled top edge; the lit step round the housing's mouth
HOUSING_N = 32                     # sides of a housing's round wall


def y_top(z):
    """The top on the centre line: the bonnet, the belt deck across the cabin (cut away inside it), the deck."""
    if z <= ZCW:
        return Y_BON(z)
    if z <= ZSW:
        return float(Y_BELT(z))
    return Y_DECK


def chain(z):
    """The lower body's section at z, right half: T0 (the top on the centre line), T1 (the top's edge: the bonnet's
    side crease, the door glass's foot, the deck's edge), K (the shoulder's crest), M (the waist: the widest crease, the
    main line from the nose's corner to the tail's), D (where the paint ends and the black lower body begins), L (the
    sill's foot), E (the floor's edge), F (the floor on the centre line)."""
    yt = y_top(z)
    xm = float(X_M(z))
    xd = xm - 0.05
    xl = xd - 0.17
    yf = float(FLOOR_Y(z))
    return [(0.0, yt), (float(X_T1(z)), yt), (float(X_K(z)), yt - float(DK(z))), (xm, float(Y_M(z))),
            (xd, float(Y_D(z))), (xl, float(Y_L(z))), (xl - 0.34, yf), (0.0, yf)]


def warp(y, z):
    """The nose face leans back toward its foot, the tail face in toward its foot (each lean fading over WARPLN /
    WARPLT from its end, so the stations stay in order)."""
    if z < ZN + WARPLN:
        z = z + LEANN * (Y_BON(ZN) - y) * (1 - (z - ZN) / WARPLN) ** 2
    if z > ZT - WARPLT:
        z = z - LEANT * (Y_DECK - y) * (1 - (ZT - z) / WARPLT) ** 2
    return z


def seg_mat(j, z):
    """The material of the chain's segment j (point j -> j + 1) at z."""
    if j == CH_T0:     # the top: bonnet and deck in the paint; the cowl, the door glass's ledge and the shelf under the
        return T_ if ZCW <= z <= ZHE + 0.05 else P_     # hatch glass dark
    if j == CH_T1:     # the door glass's foot: a dark seal along the cabin; the fender's and the haunch's tops in paint
        return T_ if ZAP <= z <= ZSW else P_
    if j in (CH_K, CH_M):
        return P_      # the shoulder facet, the tall flat side
    return T_          # the black lower body: the sill's face, its foot, the floor


def lower_body_half():
    """The closed right half (x >= 0) of the lower body before any cut: a loft of the crease chain along the car, its
    nose and tail faces (each split at the paint / black line) and the x = 0 cap. Returns (Part, info)."""
    zs = np.unique(np.round(np.r_[np.linspace(ZN, ZT, 46), [ZCW, ZAP, ZSW, ZHE + 0.05]], 5))
    S, R = len(zs), 8
    V = np.zeros((S, R, 3))
    for i, z in enumerate(zs):
        for j, (x, y) in enumerate(chain(z)):
            V[i, j] = (x, y, warp(y, z))
    V[:, CH_T0, 0] = V[:, CH_F, 0] = 0.0
    vid = np.arange(S * R).reshape(S, R)
    verts = list(V.reshape(-1, 3))
    faces, mats, sharp = [], [], []
    for i in range(S - 1):
        zm = (zs[i] + zs[i + 1]) / 2
        for j in range(R - 1):
            faces.append((vid[i, j], vid[i + 1, j], vid[i + 1, j + 1], vid[i, j + 1]))
            mats.append(seg_mat(j, zm))
    for j in (CH_T1, CH_K, CH_M, CH_D, CH_L, CH_E):
        sharp += [(vid[i, j], vid[i + 1, j]) for i in range(S - 1)]
    nD = len(verts); verts.append(np.array((0.0, V[0, CH_D, 1], V[0, CH_D, 2])))
    tD = len(verts); verts.append(np.array((0.0, V[-1, CH_D, 1], V[-1, CH_D, 2])))
    verts = np.array(verts)
    caps = []
    for loop, m in (([vid[0, j] for j in range(CH_D + 1)] + [nD], P_), ([nD] + [vid[0, j] for j in range(CH_D, R)], T_),
                    ([vid[-1, j] for j in range(CH_D + 1)] + [tD], P_), ([tD] + [vid[-1, j] for j in range(CH_D, R)], T_),
                    ([vid[i, CH_T0] for i in range(S)] + [tD] + [vid[i, CH_F] for i in range(S - 1, -1, -1)] + [nD], C_)):
        caps.append((cap_polygon(verts, loop), m))
    # the nose's and the tail's edges are hard
    sharp += [(vid[0, j], vid[0, j + 1]) for j in range(R - 1)] + [(vid[-1, j], vid[-1, j + 1]) for j in range(R - 1)]
    tv, src = tri_split(verts, np.array(faces))
    allv = np.vstack([tv] + [c for c, _ in caps])
    mi = np.r_[np.array(mats)[src], np.concatenate([np.full(len(c), m) for c, m in caps])]
    part = outward(weld(Part(verts, allv, mi, sharp), 1e-7))
    info = dict(stations=zs, V=V)
    return part, info


# ---------------------------------------------------------------- the greenhouse: glass sheet, rail, C-pillar, door glass

def g_centre(z):
    """The glass sheet's height on the centre line: the windscreen one straight rake up to the roof's front corner, the
    roof a shallow arc, the hatch straight down to the deck."""
    y_rf, y_rr = float(G_ROOF(ZRF)), float(G_ROOF(ZRR))
    if z <= ZRF:
        return 2.80 + (y_rf - 2.80) * (z - ZCW) / (ZRF - ZCW)
    if z <= ZRR:
        return float(G_ROOF(z))
    return y_rr + (Y_DECK - 0.02 - y_rr) * (z - ZRR) / (ZHE - ZRR)


def glass_y(x, z):
    return g_centre(z) - float(CROWN(z)) * (x / float(X1(z))) ** 2


def glass_top_half():
    """The right half of the glass sheet: from 0.10 under the bonnet at the cowl, over the roof, to 0.2 into the deck;
    its edge 0.04 inside the rail. The roof's two corners are hard rows."""
    zs = np.unique(np.round(np.r_[np.linspace(ZCW - 0.10, ZRF, 6), np.linspace(ZRF, ZRR, 12),
                                  np.linspace(ZRR, ZHE + 0.20, 8)], 5))
    s = np.linspace(0, 1, 8)
    co = []
    for z in zs:
        w = float(X1(z)) + 0.04
        for si in s:
            co.append((w * si, glass_y(w * si, z), z))
    co = np.array(co)
    co[np.abs(co[:, 0]) < 1e-9, 0] = 0.0
    n = len(s)
    grid = np.arange(len(co)).reshape(len(zs), n)
    tv, _ = tri_split(co, quads_to_tris(grid))
    sharp = [(grid[i, k], grid[i, k + 1]) for i, z in enumerate(zs) if min(abs(z - ZRF), abs(z - ZRR)) < 1e-4
             for k in range(n - 1)]
    p = weld(Part(co, tv, G_, sharp), 1e-7)
    return orient_by(p, lambda c: np.array((0.0, 2.4, c[2])))


def frame_right():
    """The right rail: the body-colour frame along the glass's edge, from inside the fender at the A-pillar's foot up
    the pillar, along the roof and down the hatch into the deck. Its top and outer faces are paint, its underside and
    inner face (what the driver sees) dark. Returns the Part and its edge lines (for the door glass and the C-pillar)."""
    zs = np.unique(np.round(np.r_[np.linspace(ZCW - 0.20, ZRF, 8), np.linspace(ZRF, ZRR, 10),
                                  np.linspace(ZRR, ZHE + 0.15, 8)], 5))
    e = 1e-3
    P, N = [], []
    for z in zs:
        x = float(X1(z))
        P.append((x, glass_y(x, z), z))
        dydx = (glass_y(x + e, z) - glass_y(x - e, z)) / (2 * e)
        dydz = (glass_y(x, z + e) - glass_y(x, z - e)) / (2 * e)   # (across a roof corner: the two sides averaged)
        nv = np.array((-dydx, 1.0, -dydz))
        N.append(nv / np.linalg.norm(nv))
    P, N = np.array(P), np.array(N)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    A = np.cross(T, N)
    A /= np.linalg.norm(A, axis=1)[:, None]
    A[A[:, 0] < 0] *= -1
    sec = np.array(FRAME_SEC)
    part = tube(P, A, N, sec, [P_, P_, T_, T_], T_, sharp_pts=(0, 1, 2, 3))
    lines = dict(z=zs, P=P, A=A, N=N,
                 lower_outer=P + 0.06 * A - 0.10 * N,      # 0.02 inside the rail's lower outer edge
                 lower_outer_c=P + 0.07 * A - 0.08 * N,    # (the C-pillar's top runs 0.04 up inside the rail)
                 lower_inner=P - 0.06 * A - 0.08 * N)
    return part, lines


def along(line, zs_line, z):
    """A point of a frame line at z (the line's points sorted by their own z)."""
    o = np.argsort(line[:, 2])
    return np.array([np.interp(z, line[o, 2], line[o, k]) for k in range(3)])


def door_glass_right(fl):
    """The right door glass: straight lines from the rail's lower outer edge (0.02 inside it) down to the door's top
    (0.04 inside it), from where the window is 0.05 tall behind the A-pillar's foot to 0.03 into the C-pillar."""
    zz = np.linspace(ZAP, ZSW + 0.03, 400)
    tops = np.array([along(fl["lower_outer"], fl["z"], z) for z in zz])
    bots = np.array([(float(X_T1(z)) + 0.02, y_top(z) - 0.04, z) for z in zz])
    ok = np.flatnonzero(tops[:, 1] - bots[:, 1] > 0.05)
    z0 = zz[ok[0]]
    zs = np.linspace(z0, ZSW + 0.03, 16)
    co = []
    for z in zs:
        t = along(fl["lower_outer"], fl["z"], z)
        t[2] = z
        co += [t, (float(X_T1(z)) + 0.02, y_top(z) - 0.04, z)]
    co = np.array(co)
    grid = np.arange(len(co)).reshape(len(zs), 2)
    tv, _ = tri_split(co, quads_to_tris(grid))
    p = weld(Part(co, tv, G_), 1e-7)
    return orient_by(p, lambda c: np.array((0.0, c[1], c[2])))


def loft_closed(rings, seg_mats, cap_mats):
    """A closed loft through rings of equal length (3D points), quads between them (segment j -> j + 1 of a ring takes
    seg_mats[j]), each end fanned from its ring's middle (cap_mats = (first, last)). Oriented outward."""
    rings = np.asarray(rings, float)
    S, K = rings.shape[:2]
    co = rings.reshape(-1, 3)
    g = np.arange(S * K).reshape(S, K)
    quads, qm = [], []
    for i in range(S - 1):
        for j in range(K):
            quads.append((g[i, j], g[i, (j + 1) % K], g[i + 1, (j + 1) % K], g[i + 1, j]))
            qm.append(seg_mats[j])
    tv, src = tri_split(co, np.array(quads))
    co = np.vstack([co, rings[0].mean(0), rings[-1].mean(0)])
    c0, c1 = len(co) - 2, len(co) - 1
    caps = [(g[0][(j + 1) % K], g[0][j], c0) for j in range(K)] + [(g[-1][j], g[-1][(j + 1) % K], c1) for j in range(K)]
    sharp = [(g[i, j], g[i + 1, j]) for j in range(K) for i in range(S - 1)]
    mi = np.r_[np.asarray(qm)[src], [cap_mats[0]] * K, [cap_mats[1]] * K]
    return outward(weld(Part(co, np.vstack([tv, caps]), mi, sharp), 1e-7))


def c_pillar_right(fl):
    """The right C-pillar: from the door glass's blunt rear end back along the hatch, between the rail and the deck,
    its outer face carrying the door glass's slope down to the haunch; dark inside and at its front (the window's jamb)."""
    zz = np.linspace(ZSW, ZHE, 300)
    lo = np.array([along(fl["lower_outer_c"], fl["z"], z) for z in zz])
    z_end = zz[np.flatnonzero(lo[:, 1] - (Y_DECK - 0.06) > 0.12)[-1]]
    yb = Y_DECK - 0.06
    pt = lambda line, z: np.r_[along(fl[line], fl["z"], z)[:2], z]
    f_ot, r_ot, f_it, r_it = pt("lower_outer_c", ZSW), pt("lower_outer_c", z_end), pt("lower_inner", ZSW), pt("lower_inner", z_end)
    f_ob = np.array((float(X_T1(ZSW)) + 0.04, yb, ZSW))
    # its outer face ONE plane (through the rail's edge at both ends and the deck's edge at the front): crisp, no twist
    nv = np.cross(r_ot - f_ot, f_ob - f_ot)
    r_ob = np.array((f_ot[0] - (nv[1] * (yb - f_ot[1]) + nv[2] * (z_end - f_ot[2])) / nv[0], yb, z_end))
    co = np.array([(f_it[0], yb, ZSW), f_ob, f_ot, f_it, (r_it[0], yb, z_end), r_ob, r_ot, r_it])
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    mq = [T_, P_, T_, P_, P_, T_]     # front (the door glass's jamb), rear, bottom, outer face, top, inner face
    tv = np.array([t for a, b, c, d in q for t in ((a, b, c), (a, c, d))])
    mi = np.repeat(mq, 2)
    sharp = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
    return outward(weld(Part(co, tv, mi, sharp), 1e-7))


def lid_right():
    """The right half of the raised ducktail lid the game's wing stands on: rising out of the hatch's foot, flat over
    the blade, falling to the tail's edge; upright sides (the endplates hang outside them). Its x = 0 face is a cap."""
    yd, yt = Y_DECK - 0.05, Y_DECK + LID["h"]
    side = [(LID["z0"], yd), (LID["zf"], yt), (LID["z1"], yt), (LID["z2"], Y_DECK + 0.08), (LID["z2"], yd)]   # (z, y)
    return prism3(side, (0, 0, 0), (0, 0, 1), (0, 1, 0), (1, 0, 0), 0.0, LID["hw"], P_, mat0=C_, mat1=P_)


# ---------------------------------------------------------------- the flat wheels in their housings (round 4)

def wheels():
    """The four flat wheels (FL FR RL RR): centre (the tyre's middle), half height (half the scaled tyre width), the
    tyre's top (its back) and its rim face (its outer face, down)."""
    out = []
    for corner in ("FL", "FR", "RL", "RR"):
        fr = corner[0]
        h = WHEEL_TW[fr] * WHEEL_S / 2
        c = np.array((-WHEEL_X if corner[1] == "L" else WHEEL_X, WHEEL_Y[fr], WHEEL_Z[fr]))
        out.append(dict(corner=corner, at=c, h=h, top=float(c[1] + h), low=float(c[1] - h), front=fr == "F"))
    return out


def wheel_housing(surf, w):
    """The housing round the flat wheel w (a right-side one): the wheel's cylinder grown CLEAR all round, from under the
    car up to CLEAR over the tyre, so the wheel sits half in the body's side (the arch: the cylinder leaving the side) and
    half out of it; the arch's top edge bevelled 45 degrees where it leaves the side. The liner is dark. The emitter ring
    (Accent): the bevel along the arch's top edge and its ends (seen from the side and the 3/4 views) and, round the
    housing's mouth under the car, a step RING wider than the liner, up to just over the floor's highest point round it
    (seen from below round the tyre)."""
    xc, yc, zc = w["at"]
    rh, top = WHEEL_R + CLEAR, w["top"] + CLEAR
    cyl = lathe([(0.0, -1.0), (rh, -1.0), (rh, top), (rh, top + 1.2), (0.0, top + 1.2)], HOUSING_N,
                [T_, T_, A_, T_], centre=(xc, 0, zc), axis="y", sharp_rows=(1, 2))
    cyl = outward(weld(cyl))
    # what the housing may take: everything under its ceiling, plus a wedge along the body's side over the arch (the bevel)
    zs = np.linspace(zc - rh - 0.25, zc + rh + 0.25, 23)
    xs = np.array([surface_at(surf, (8.0, top + BEVEL / 2, z), (-1, 0, 0))[0][0] for z in zs])
    sec = [(-3.6, -2.0), (0.8, -2.0), (0.8, BEVEL + 0.8), (-BEVEL, 0.0), (-3.6, 0.0)]
    st = np.c_[xs, np.full(len(zs), top), zs]
    U, V = np.tile((1.0, 0.0, 0.0), (len(zs), 1)), np.tile((0.0, 1.0, 0.0), (len(zs), 1))
    region = tube(st, U, V, sec, [T_, T_, A_, T_, T_], T_, sharp_pts=(2, 3), hub=(0.3, -1.0))
    # (the region's stations leave slivers across the flat ceiling where they meet the wall: merged into one face)
    core = weld(planar_dissolve(boolean(cyl, [region], "INTERSECT")), 1e-4)
    # the lit step round the housing's mouth under the car: RING wider than the liner, up to just over the floor's highest
    # point round it; it stops 0.25 short of the floor's outer edge (a "C" open to the side, where the tyre leaves the body:
    # run on to the sill it left lit notches at the foot of the arch (r14), and 0.12 short its ends still showed as lit dots
    # under the sill in the side view (r15))
    ych = max(float(FLOOR_Y(z)) for z in np.linspace(zc - rh - 0.1, zc + rh + 0.1, 41)) + 0.04
    ring = outward(weld(lathe([(rh - 0.05, -1.0), (rh + RING, -1.0), (rh + RING, ych), (rh - 0.05, ych), (rh - 0.05, -1.0)],
                              HOUSING_N, [A_] * 4, centre=(xc, 0, zc), axis="y", sharp_rows=(1, 2, 3))))
    zs = np.linspace(zc - rh - RING - 0.1, zc + rh + RING + 0.1, 17)
    edge = [(float(X_M(z)) - 0.56 - 0.25, float(z)) for z in zs]      # the floor's edge E (chain point E), less 0.25
    clip = plan_prism([(xc - 3.0, zs[0])] + edge + [(xc - 3.0, zs[-1])], -2.0, 3.0, A_)
    ring = boolean(ring, [clip], "INTERSECT")
    return weld(planar_dissolve(boolean(core, [ring], "UNION"), keep=(A_,)), 1e-4)


def hub_stub(w):
    """The wheel's mount: a short dark stub from the housing's ceiling down to 0.02 over the wheel's middle (its back), with a
    flange, so the wheel reads as folded under the car on its axle, not a loose disc."""
    xc, yc, zc = w["at"]
    tw, top = w["top"], w["top"] + CLEAR
    prof = [(0.0, top + 0.10), (0.24, top + 0.10), (0.24, tw + 0.055), (0.34, tw + 0.055), (0.34, tw + 0.02), (0.0, tw + 0.02)]
    return outward(weld(lathe(prof, 16, [T_] * 5, centre=(xc, 0, zc), axis="y", sharp_rows=(1, 2, 3, 4))))


# the stand-in's looks (renders only): the game's tyre, RimEdge, RimDisc, StarSpoke, HubCap (Visuals.lua WHEEL_LOOK / COLORS.Tyre)
SI_TY, SI_LIP, SI_DISC, SI_SPOKE, SI_CAP = range(5)
STANDIN_LOOK = [((22, 22, 24), 0.85, 0.0), ((34, 35, 38), 0.35, 0.6), ((228, 230, 234), 0.35, 0.0),
                ((22, 23, 27), 0.25, 0.5), ((34, 35, 38), 0.35, 0.6)]


def wheel_standin(w):
    """The game's wheel lying flat at w, drawn for the renders only (never exported): the tyre's section and the rim's
    levels from build\\tools\\wheel_model.py (the uploaded wheel), the rear tyre stretched to TWR with the rim carried out on
    its face, as Visuals.buildMeshWheel does; six wide black bars; all scaled by WHEEL_S. Its +X (outer face) is down."""
    s = WHEEL_S
    k = 1.0 if w["front"] else WHEEL_TW["R"] / WHEEL_TW["F"]
    o = 0.0 if w["front"] else (WHEEL_TW["R"] - WHEEL_TW["F"]) / 2
    prof = [(0.0, -0.45 * k), (1.30, -0.45 * k), (1.30, 0.388 * k), (1.235, 0.45 * k), (1.098, 0.44 * k), (1.105, 0.432 + o),
            (1.035, 0.365 + o), (0.885, 0.347 + o), (0.46, 0.300 + o), (0.205, 0.300 + o), (0.205, 0.433 + o),
            (0.122, 0.442 + o), (0.0, 0.442 + o)]
    mats = [SI_TY, SI_TY, SI_TY, SI_TY, SI_LIP, SI_LIP, SI_DISC, SI_DISC, SI_DISC, SI_CAP, SI_CAP, SI_CAP]
    U, V, A = np.array((1.0, 0.0, 0.0)), np.array((0.0, 0.0, 1.0)), np.array((0.0, -1.0, 0.0))   # U x V = A (down)
    c = w["at"]
    tyre = outward(weld(lathe([(r * s, x * s) for r, x in prof], 36, mats, centre=c, axis=np.c_[U, V, A],
                              sharp_rows=(1, 2, 4, 6, 9, 11))))
    bars = []
    for kk in range(6):
        th = 2 * math.pi * kk / 6 + math.radians(15 if w["front"] else -15)
        rad = math.cos(th) * U + math.sin(th) * V
        tng = -math.sin(th) * U + math.cos(th) * V
        bars.append(obox(c + rad * 0.575 * s + A * (0.3575 + o) * s, np.c_[rad, tng, A], (0.79 * s, 0.24 * s, 0.115 * s),
                         SI_SPOKE))
    return join_parts([tyre] + bars)


# ---------------------------------------------------------------- the cabin (an "air" cutter: the tub minus its furniture)

def plan_prism(poly_xz, y0, y1, mat):
    """A closed prism standing on a convex plan outline [(x, z)] from y0 to y1."""
    return prism3(poly_xz, (0, 0, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), -y0, -y1, mat)


def dash_solid():
    """The dashboard: a wedge across the cabin, low (its lip 2.62 at z -1.05, under 2.75); its top dark, its face
    toward the occupants in the cabin colour with a dark centre screen recess and an air vent at each end."""
    sec = [(-3.60, 2.08), (-3.60, 2.72), (-2.20, 2.69), (-1.25, 2.65), (-1.05, 2.62), (-1.02, 2.55), (-1.20, 2.10),
           (-1.50, 2.06)]
    mats = [T_, T_, T_, T_, T_, I_, I_, T_]
    dash = prism3(sec, (0, 0, 0), (0, 0, 1), (0, 1, 0), (-1, 0, 0), -2.62, 2.62, mats, mat0=T_, mat1=T_)
    a, b = np.array((-1.02, 2.55)), np.array((-1.20, 2.10))   # the face (z, y)
    D = (b - a) / np.linalg.norm(b - a)
    mid = (a + b) / 2
    V = np.array((0.0, D[1], D[0]))           # down the face
    Wn = np.cross((1.0, 0.0, 0.0), V)        # into the dash
    cuts = [prism3(rounded_rect(-0.55, 0.55, -0.16, 0.16, 0.04, 2), (0.0, mid[1], mid[0]), (1, 0, 0), V, Wn,
                   -0.3, 0.035, T_)]
    for sx in (1, -1):   # the vents, outboard of the seats
        cuts.append(prism3(rounded_rect(-0.26, 0.26, -0.06, 0.06, 0.03, 2), (sx * 2.16, mid[1] + 0.06, mid[0] - 0.02),
                           (1, 0, 0), V, Wn, -0.3, 0.035, T_))
    return boolean(dash, cuts)


def cabin_air():
    """The cabin as an "air" solid cut out of the lower body: the tub (door cards and the rear bulkhead in the cabin
    colour, the floor dark; its lower edges chamfered) and the space up to the glass over the door tops (dark), minus the
    furniture (dash, console, stack, armrests), plus a door pull and a speaker in each door card and the yoke's recess."""
    X, X0, Y0, Y1, Yc = WALL_X, WALL_X - 0.20, FLOOR_IN, 2.78, FLOOR_IN + 0.21
    sec = [(-X0, Y0), (X0, Y0), (X, Yc), (X, Y1), (-X, Y1), (-X, Yc)]
    tub = prism3(sec, (0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), CABIN_Z[0], CABIN_Z[1], [T_, T_, I_, T_, I_, T_],
                 mat0=T_, mat1=I_)
    upper = box_part((-2.46, 2.70, ZCW + 0.08), (2.46, 3.40, CABIN_Z[1] - 0.05), T_)
    pockets = []
    for sx in (1, -1):
        pockets.append(box_part((sx * (X - 0.02), 1.86, -0.55), (sx * (X + 0.07), 1.95, 0.05), T_))   # door pull
        spk = lathe([(0.0, -0.03), (0.17, -0.03), (0.17, 0.07), (0.0, 0.07)], 14, [T_] * 3, axis="x",
                    centre=(sx * X, 1.30, -1.05))
        spk.co[:, 0] = sx * X + (spk.co[:, 0] - sx * X) * sx     # (the left one recessed toward -x)
        pockets.append(outward(weld(spk)))
    air = boolean(tub, [upper] + pockets, "UNION")
    console = prism3([(-0.24, 0.87), (0.24, 0.87), (0.24, 1.37), (0.18, 1.43), (-0.18, 1.43), (-0.24, 1.37)],
                     (0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), -1.0, 1.45, [T_, I_, T_, T_, T_, I_], mat0=T_, mat1=I_)
    stack = prism3([(-0.75, 0.87), (-0.75, 1.40), (-1.25, 2.12), (-1.62, 2.12), (-1.62, 0.87)],
                   (0, 0, 0), (0, 0, 1), (0, 1, 0), (-1, 0, 0), -0.22, 0.22, T_)
    arms = [box_part((sx * (WALL_X - 0.20), 1.60, -0.75), (sx * (WALL_X + 0.04), 1.76, 1.30), T_) for sx in (1, -1)]
    log("air: tub + upper + pockets", open_edges(air))
    air = boolean(air, [dash_solid(), console, stack] + arms)
    log("air: minus the furniture", open_edges(air))
    # the yoke's recess round the driver's column, and its twin on the passenger's side (a cubby): cut into the dash's
    # face on both sides, so the cabin-colour face stays mirrored
    air = boolean(air, [yoke_notch(), yoke_notch().mirrored()], "UNION")
    # (the union leaves a speck 0.0005 across where the recesses' sides meet the dash's face: merged here, inside the
    # closed air solid, before it is cut out of the body)
    air = weld(air, 1e-3)
    log("air: plus the yoke recesses", open_edges(air))
    return air


def yoke_notch():
    """The driver's yoke recess: a pocket in the dash's face round the column."""
    x = YOKE["at"][0]
    return box_part((x - 0.45, 2.24, -1.48), (x + 0.45, 2.60, -0.90), T_)


COLUMN = ((-1.30, 2.50, -1.52), (-1.30, 2.585, -0.47))


def column_stub():
    """The yoke's column (Trim), from inside the notch to just before the game's yoke hub."""
    a, b = np.array(COLUMN[0]), np.array(COLUMN[1])
    ax = (b - a) / np.linalg.norm(b - a)
    U = np.cross(ax, (1.0, 0, 0)); U /= np.linalg.norm(U)
    V = np.cross(ax, U)
    L = np.linalg.norm(b - a)
    prof = [(0.0, 0.0), (0.07, 0.0), (0.07, L - 0.02), (0.05, L), (0.0, L)]
    p = lathe(prof, 12, [T_] * 4, centre=a, axis=np.c_[U, V, ax], sharp_rows=(1,))
    return outward(weld(p))


# ---------------------------------------------------------------- details cut into / added onto the body

def surface_at(surf, origin, direction):
    h = surf.ray_cast(Vector(origin), Vector(direction))
    assert h[0] is not None, (origin, direction)
    n = np.array(h[1])
    if np.dot(n, direction) > 0:
        n = -n
    return np.array(h[0]), n / np.linalg.norm(n)


def surface_at_sym(surf, origin, direction):
    """surface_at on the right half body for any x: a point left of the centre line is found at its mirror."""
    o, d = np.array(origin, float), np.array(direction, float)
    if o[0] < 0:
        S, n = surface_at(surf, o * (-1, 1, 1), d * (-1, 1, 1))
        return S * (-1, 1, 1), n * (-1, 1, 1)
    return surface_at(surf, o, d)


def head_lamp(surf):
    """The right head lamp: a slim pocket 0.16 deep at the nose's corner under the halo, its back the lens (HeadLamp),
    0.86 x 0.34 (tall enough to read in daylight)."""
    S, n = surface_at(surf, (HEAD_LAMP["x"], HEAD_LAMP["y"], -12.0), (0, 0, 1))
    U, V, n = frame_of(n)
    if U[0] < 0:
        U = -U
    out = rounded_rect(-HEAD_LAMP["hw"], HEAD_LAMP["hw"], -HEAD_LAMP["hh"], HEAD_LAMP["hh"], 0.07, 2)
    return prism3(out, S, U, V, n, -0.16, 0.5, T_, mat0=H_), dict(at=S, normal=n)


def nose_intake(surf):
    """The dark lower intake across the black chin: a slot 0.15 tall and 0.18 deep, a bar across it (added)."""
    S, n = surface_at(surf, (0.05, 1.135, -12.0), (0, 0, 1))
    U, V, n = frame_of(n)
    if U[0] < 0:
        U = -U
    c = S * (0, 1, 1)
    cut = prism3(rounded_rect(-1.55, 1.55, -0.075, 0.075, 0.05, 2), c, U, V, n, -0.18, 0.5, T_)
    bar = prism3([(-1.56, -0.012), (1.56, -0.012), (1.56, 0.012), (-1.56, 0.012)], c, U, V, n, -0.16, -0.03, T_)
    return cut, bar


def halo_ribbon(surf):
    """The signature: a lit band set into the body all round at the waist, 0.08 tall and 0.05 deep, just under the M
    crease: across the nose under the bonnet's edge, round the corner, along the side over the arches, across the tail
    (one cutter; its right half meets the half body). Its floor is Accent."""
    g = dict(a=3.95, zc=-0.17, bf=7.55, br=7.55, nf=5.0, nr=5.0)   # a guide outside the body; rays from it straight in
    pts, nrm = [], []
    for phi in np.linspace(-math.pi / 2, math.pi / 2, 121):
        gx, gz = se_xz(g, phi)
        nv = se_normal(g, max(gx, 1e-6), gz)
        if abs(phi) > math.pi / 2 - 1e-9:
            nv = np.array((0.0, -1.0 if phi < 0 else 1.0))
        o = np.array((max(gx, 0.004), float(Y_M(min(max(gz, ZN), ZT))) - HALO_DROP, gz))
        S, n = surface_at(surf, o, (-nv[0], 0.0, -nv[1]))
        o[1] = float(Y_M(min(max(S[2], ZN), ZT))) - HALO_DROP     # (again at the height where it lands)
        S, n = surface_at(surf, o, (-nv[0], 0.0, -nv[1]))
        pts.append(S); nrm.append(n)
    pts, nrm = np.array(pts), np.array(nrm)
    for _ in range(3):   # (the creases' normals eased, so the band turns the corners without folding)
        nrm = np.array([nrm[max(0, i - 1):i + 2].mean(0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    # past the centre line at both ends (mirrored), so the band runs right across the nose and the tail
    pts = np.vstack([pts[1] * (-1, 1, 1), pts, pts[-2] * (-1, 1, 1)])
    nrm = np.vstack([nrm[1] * (-1, 1, 1), nrm, nrm[-2] * (-1, 1, 1)])
    side = np.tile((0.0, 1.0, 0.0), (len(pts), 1))
    return ribbon(pts, nrm, side, 0.09, 0.05, 0.3, T_, back_mi=A_)


def tail_bar(surf):
    """The full-width red light bar across the tail's top edge: a slot 0.09 tall, 0.04 deep, its floor the lamp."""
    pts, nrm = [], []
    for x in np.linspace(-2.86, 2.86, 24):
        S, n = surface_at_sym(surf, (x, TAIL_BAR_Y, 12.0), (0, 0, -1))
        pts.append(S); nrm.append(n)
    side = np.tile((0.0, 1.0, 0.0), (len(pts), 1))
    return ribbon(pts, nrm, side, 0.09, 0.04, 0.3, T_, back_mi=L_)


def tail_parts(surf):
    """The tail under the light bar: the plate recess, the black valance's recessed band with two BOOST outlets
    (raised bezels, bores 0.50 deep with a lit throat and a dark cone) and three fins. Returns (cuts before the adds,
    adds, cuts after the adds, extra parts, info)."""
    # the plate recess: a flat back 0.03 under the deepest point of the tail over the plate's rectangle
    pts = np.array([surface_at_sym(surf, (x, y, 12.0), (0, 0, -1))[0]
                    for x in np.linspace(-PLATE["hw"], PLATE["hw"], 10)
                    for y in np.linspace(PLATE["y"] - PLATE["hh"], PLATE["y"] + PLATE["hh"], 5)])
    c = pts.mean(0)
    _, _, vt = np.linalg.svd(pts - c)
    nP = vt[2] if vt[2][2] > 0 else -vt[2]
    back = float(((pts - c) @ nP).min()) - 0.03
    U, V, _ = frame_of(nP)
    if U[0] < 0:
        U = -U
    c[0] = 0.0
    rec = prism3(rounded_rect(-PLATE["hw"], PLATE["hw"], -PLATE["hh"], PLATE["hh"], 0.05, 2), c, U, V, nP, back, 0.5,
                 P_)
    # the valance's band: 3.4 x 0.46, 0.12 deep
    S0, n0 = surface_at(surf, (0.05, THRUST["y"], 12.0), (0, 0, -1))
    U0, V0, n0 = frame_of(n0)
    if U0[0] < 0:
        U0 = -U0
    c0 = S0 * (0, 1, 1)
    band = prism3(rounded_rect(-1.70, 1.70, -0.23, 0.23, 0.08, 2), c0, U0, V0, n0, -0.12, 0.5, T_)
    # the outlets stand on the band's floor, pointing straight back (the BOOST flame runs level)
    S2 = c0 + U0 * THRUST["x"] - n0 * 0.12
    n_out = np.array((0.0, 0.0, 1.0))
    U0b, V0b, _ = frame_of(n_out)
    if U0b[0] < 0:
        U0b = -U0b
    F2 = np.c_[U0b, V0b, n_out]
    rt, dep = THRUST["r"], THRUST["depth"]
    bezel = lathe([(rt, -0.10), (rt, 0.03), (rt + 0.045, 0.03), (rt + 0.065, 0.01), (rt + 0.065, -0.10), (rt, -0.10)], 14,
                  [T_] * 5, centre=S2, axis=F2, sharp_rows=(1, 2))
    bore = lathe([(0.0, -dep), (rt, -dep), (rt, 0.45), (0.0, 0.45)], 14, [A_, T_, T_], centre=S2, axis=F2, start=0.13,
                 sharp_rows=(1,))
    cone = lathe([(0.13, -dep - 0.01), (0.10, -dep + 0.10), (0.0, -dep + 0.34)], 12, [T_, T_], centre=S2, axis=F2,
                 start=0.05)
    cone = orient_by(cone, lambda q: S2 + n_out * np.dot(q - S2, n_out))
    fins = []
    for xf in (-1.30, 0.0, 1.30):
        fc = c0 + U0 * xf
        fins.append(prism3([(-0.21, -0.115), (0.21, -0.115), (0.21, -0.005), (-0.21, -0.005)], fc, V0, n0, U0,
                           -0.016, 0.016, T_))
    info = dict(thrust=dict(at=S2, normal=n_out, exit=S2 + n_out * 0.03), plate=dict(at=c + nP * back, normal=nP))
    return [rec, band], [outward(weld(bezel))], [outward(weld(bore))], [cone, cone.mirrored()] + fins, info


def door_groove(surf, zg):
    """A door shut line at z = zg: a 0.04 wide, 0.04 deep groove up the side from just above the black, over the
    shoulder and across the door's top to the glass."""
    pts, nrm = [], []
    yk = y_top(zg) - float(DK(zg))
    for y in np.linspace(float(Y_D(zg)) + 0.07, yk - 0.03, 10):
        S, n = surface_at(surf, (8.0, y, zg), (-1, 0, 0))
        pts.append(S); nrm.append(n)
    for x in np.linspace(float(X_K(zg)) - 0.05, float(X_T1(zg)) + 0.01, 3):
        S, n = surface_at(surf, (x, 8.0, zg), (0, -1, 0))
        pts.append(S); nrm.append(n)
    side = np.tile((0.0, 0.0, 1.0), (len(pts), 1))
    return ribbon(pts, nrm, side, GROOVE["w"], GROOVE["d"], 0.3, T_)


def bonnet_groove(surf):
    """The bonnet's shut line: a thin groove 0.08 inside both of its side creases from near the nose back to 0.18 ahead
    of the cowl vent panel and across there (the lid ends there; the panel sits in the cowl behind it), its corners
    rounded (one cutter; its right half meets the half body). Round 4: across at ZCW - 0.30."""
    zb, rc = PANEL["z0"] - 0.18, 0.22
    xr = lambda z: float(X_T1(z)) - 0.08
    right = [(xr(z), z) for z in np.linspace(ZN + 0.20, zb - rc, 12)]
    xc = xr(zb - rc)
    arc = [(xc - rc + rc * math.cos(p), zb - rc + rc * math.sin(p)) for p in np.linspace(0, math.pi / 2, 5)[1:]]
    across = [(x, zb) for x in np.linspace(xc - rc, -(xc - rc), 10)[1:-1]]
    path = right + arc + across + [(-x, z) for x, z in arc[::-1]] + [(-x, z) for x, z in right[::-1]]
    pts, nrm = [], []
    for x, z in path:
        S, n = surface_at_sym(surf, (x, 8.0, z), (0, -1, 0))
        pts.append(S); nrm.append(n)
    pts, nrm = np.array(pts), np.array(nrm)
    tan = np.gradient(pts, axis=0)
    side = np.cross(nrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    return ribbon(pts, nrm, side, GROOVE["w"], GROOVE["d"] - 0.01, 0.3, T_)


def cowl_panel(surf):
    """ONE dark vent panel at the cowl, the Roadster V1's way (its hood vent: a single dark band at the windscreen's base;
    round 4's twin louvred vents read in Roblox's sun as two little yellow-striped radiators): a recess PANEL depth deep in
    the bonnet's own plane, straight across like the windscreen's base line, its rear edge 0.002 into the dark cowl (so no
    paint is left between it and the glass) with square corners there, its front corners rounded; floor and walls dark
    (Trim), no slats (thin edges catch the sun and read as stripes). It crosses the centre line: one cutter, the half body's
    right half of it."""
    zc = (PANEL["z0"] + PANEL["z1"]) / 2
    S, n = surface_at(surf, (0.05, 8.0, zc), (0, -1, 0))
    S[0] = 0.0
    U, V, n = frame_of(n, up=(0.0, 0.0, 1.0))   # V up the bonnet's slope toward the cowl, n out of it
    if U[0] < 0:
        U = -U
    hw, r = PANEL["hw"], PANEL["r"]
    v0, v1 = (PANEL["z0"] - S[2]) / V[2], (PANEL["z1"] - S[2]) / V[2]
    outline = [(hw, v1), (-hw, v1)]
    outline += [(-hw + r + r * math.cos(a), v0 + r + r * math.sin(a)) for a in np.linspace(math.pi, 1.5 * math.pi, 4)]
    outline += [(hw - r + r * math.cos(a), v0 + r + r * math.sin(a)) for a in np.linspace(1.5 * math.pi, 2 * math.pi, 4)]
    return prism3(outline, S, U, V, n, -PANEL["depth"], 0.5, T_)


def side_intake(surf):
    """The right side intake ahead of the rear arch: a recess INTAKE_DEPTH deep in the flank under the halo (its floor one
    plane under the side's deepest point there), its front edge raked forward, dark inside."""
    zs, ys = [z for z, _ in INTAKE], [y for _, y in INTAKE]
    pts = np.array([surface_at(surf, (8.0, y, z), (-1, 0, 0))[0] for z in np.linspace(min(zs), max(zs), 7)
                    for y in np.linspace(min(ys), max(ys), 5)])
    c = pts.mean(0)
    _, _, vt = np.linalg.svd(pts - c)
    nP = vt[2] if vt[2][0] > 0 else -vt[2]
    back = float(((pts - c) @ nP).min()) - INTAKE_DEPTH
    U, V, nP = frame_of(nP)
    outline = []
    for z, y in INTAKE:   # the (z, y) outline on the plane through c
        p = np.array((c[0], y, z))
        outline.append((float((p - c) @ U), float((p - c) @ V)))
    return prism3(outline, c, U, V, nP, back, 0.5, T_)


# ---------------------------------------------------------------- seats

def seat_right():
    """The passenger's bucket seat (the driver's is its mirror): cushion and bolsters in the CABIN colour (Interior),
    a reclined back with side wings and an integral headrest, faced in Interior with a centre stripe in the body colour
    (Paint: the cabin's one bright detail), its shell dark (Trim). Built round the hip point the game's pose uses (z 0.75:
    DriverPose.HIP, the Roadster's own seats), 0.15 behind the seat part's z 0.60, so the seated body rests against it."""
    xc = SEAT_X
    dz = HIP_Z_GAME - HIP_Z

    def sp(L, o, xl):
        return seat_point(xc, L, o, xl, hip_z=HIP_Z_GAME)

    def loft(secs, face_cols, cap_mat, stripe_cols=()):
        m = len(secs[0])
        co = np.array(secs).reshape(-1, 3)
        grid = np.arange(len(co)).reshape(len(secs), m)
        tv, src = tri_split(co, quads_to_tris(grid, wrap_j=True))
        mi = np.where(np.isin(src % m, face_cols), I_, T_)
        mi = np.where(np.isin(src % m, stripe_cols), P_, mi)
        co = np.vstack([co, co[grid[0]].mean(0), co[grid[-1]].mean(0)])
        caps = [(grid[0][(j + 1) % m], grid[0][j], len(co) - 2) for j in range(m)] + \
               [(grid[-1][j], grid[-1][(j + 1) % m], len(co) - 1) for j in range(m)]
        return outward(weld(Part(co, np.vstack([tv, caps]), np.r_[mi, [cap_mat] * len(caps)])))

    cush = []
    for z, lift in ((-0.24, 0.0), (-0.14, 0.03), (0.35, 0.02), (0.80, 0.0), (1.04, -0.01)):
        ring = [(-0.80, 0.87), (-0.80, 1.04 + lift), (-0.70, 1.12 + lift), (-0.56, 1.00 + lift), (-0.36, 0.925 + lift),
                (0.36, 0.925 + lift), (0.56, 1.00 + lift), (0.70, 1.12 + lift), (0.80, 1.04 + lift), (0.80, 0.87)]
        cush.append([(xc + x, y, z + dz) for x, y in ring])
    cushion = loft(cush, list(range(0, 9)), I_)
    rows = [  # L, half-width, wing (forward of the face), face depth, rear depth
        (-0.20, 0.72, 0.16, 0.50, 0.74), (0.15, 0.74, 0.18, 0.50, 0.74), (0.55, 0.74, 0.18, 0.50, 0.75),
        (0.95, 0.72, 0.16, 0.50, 0.76), (1.30, 0.66, 0.12, 0.52, 0.77), (1.48, 0.46, 0.04, 0.58, 0.78),
        (1.62, 0.34, 0.02, 0.62, 0.80), (1.76, 0.40, 0.04, 0.62, 0.84), (2.05, 0.42, 0.05, 0.62, 0.86),
        (2.30, 0.40, 0.04, 0.63, 0.85), (2.42, 0.32, 0.02, 0.66, 0.80)]
    back = []
    for L, hw, wg, f0, r0 in rows:
        ring = [(-hw, f0 - wg), (-hw + 0.10, f0 - wg + 0.03), (-hw + 0.24, f0), (-0.18, f0 + 0.015), (0.18, f0 + 0.015),
                (hw - 0.24, f0), (hw - 0.10, f0 - wg + 0.03), (hw, f0 - wg), (hw - 0.03, r0 - 0.08), (hw - 0.14, r0),
                (-hw + 0.14, r0), (-hw + 0.03, r0 - 0.08)]
        back.append([sp(L, o, xl) for xl, o in ring])
    seatback = loft(back, list(range(0, 7)), T_, stripe_cols=(3,))
    seat = join_parts([cushion, seatback])
    c = seat.co[seat.tv].mean(1)
    n = np.cross(seat.co[seat.tv[:, 1]] - seat.co[seat.tv[:, 0]], seat.co[seat.tv[:, 2]] - seat.co[seat.tv[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    hidden = (c[:, 1] < 1.0) & (n[:, 1] < -0.5)   # bottoms resting on (or sunk into) the cabin floor
    return Part(seat.co, seat.tv[~hidden], seat.mi[~hidden], seat.sharp)


def seat_point(xc, L, o, xl=0.0, hip_z=HIP_Z):
    """A point on the seat frame: L studs up the reclined back from the hip, o studs behind that line, xl across."""
    c, s = math.cos(RECLINE), math.sin(RECLINE)
    return np.array((xc + xl, HIP_Y + L * c - o * s, hip_z + L * s + o * c))


# ---------------------------------------------------------------- the dummy (renders and checks only, never exported)

def obox(centre, R, size, mi=0):
    """An oriented box: centre, rotation R (3x3, columns = its axes), size."""
    h = np.asarray(size, float) / 2
    b = box_part(-h, h, mi)
    b.co = b.co @ np.asarray(R, float).T + np.asarray(centre, float)
    return b


def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return np.array(((1, 0, 0), (0, c, -s), (0, s, c)))


def dummy(xc, hip_z=HIP_Z):
    """A seated occupant at the game's seat: pelvis, torso and head leaning back 18 degrees (head top 3.83), thighs,
    shins and feet. Returns {part name: Part}."""
    R = rot_x(RECLINE)   # turns +y back toward +z
    out = {}
    out["pelvis"] = obox((xc, 1.10, hip_z + 0.02), np.eye(3), (2.0, 0.44, 1.0))
    out["torso"] = obox(seat_point(xc, 0.70, 0.0, hip_z=hip_z), R, (2.0, 1.15, 0.9))
    top_front = R @ np.array((0, 0.6, -0.6))
    L = (3.83 - top_front[1] - HIP_Y) / math.cos(RECLINE)
    out["head"] = obox(seat_point(xc, L, 0.0, hip_z=hip_z), R, (1.2, 1.2, 1.2))
    dz = hip_z - HIP_Z   # the legs move back with the hips
    out["thighs"] = obox((xc, 1.25, -0.18 + dz), rot_x(math.radians(-4)), (1.9, 0.56, 1.62))
    knee, ankle = np.array((xc, 1.52, -0.95 + dz)), np.array((xc, 1.14, -1.80 + dz))
    Z = (ankle - knee) / np.linalg.norm(ankle - knee)
    X = np.array((1.0, 0, 0))
    out["shins"] = obox((knee + ankle) / 2, np.c_[X, np.cross(Z, X), Z], (1.9, 0.46, np.linalg.norm(ankle - knee)))
    out["feet"] = obox((xc, 1.06, -1.88 + dz), np.eye(3), (1.9, 0.30, 0.46))
    return out


def yoke_standin():
    """The game's yoke drawn as a plain ring (renders only): hub (-1.30, 2.60, -0.36), its face leaning back 20 deg."""
    a = YOKE["at"]
    R = rot_x(-math.radians(YOKE["tilt"]))
    ring = [(0.46 * math.cos(2 * math.pi * k / 28), 0.27 * math.sin(2 * math.pi * k / 28)) for k in range(28)]
    parts = []
    for k in range(28):
        p0, p1 = np.array((*ring[k], 0.0)), np.array((*ring[(k + 1) % 28], 0.0))
        c = (p0 + p1) / 2
        d = p1 - p0
        ang = math.atan2(d[1], d[0])
        Rz = np.array(((math.cos(ang), -math.sin(ang), 0), (math.sin(ang), math.cos(ang), 0), (0, 0, 1)))
        parts.append(obox(R @ c + a, R @ Rz, (np.linalg.norm(d) + 0.02, 0.09, 0.09)))
    parts.append(obox(a, R, (0.28, 0.22, 0.10)))
    return join_parts(parts)


# ---------------------------------------------------------------- the car

def build():
    half, info = lower_body_half()
    log("lower body", len(half.tv), "tris", "open edges", open_edges(half))
    surf = bvh(half)
    lamp, head_info = head_lamp(surf)
    intake, intake_bar = nose_intake(surf)
    halo = halo_ribbon(surf)
    bar = tail_bar(surf)
    t_cuts, t_adds, t_bores, t_extra, tail_info = tail_parts(surf)
    # (each door line kept 0.03 clear of the loft's stations: a groove wall a few ten-thousandths from one left a
    # degenerate sliver on the shoulder's crease)
    zst = info["stations"]
    zgs = []
    for zg in GROOVES:
        while np.abs(np.abs(zst - zg) - 0.02).min() < 0.03 or np.abs(zst - zg).min() < 0.03:
            zg += 0.01
        zgs.append(zg)
    info["grooves"] = zgs
    grooves = [door_groove(surf, zg) for zg in zgs] + [bonnet_groove(surf)]
    right = [w for w in wheels() if w["at"][0] > 0]
    housings = [wheel_housing(surf, w) for w in right]
    details = [cowl_panel(surf), side_intake(surf)]
    air = cabin_air()
    log("cabin air", len(air.tv))
    half = boolean(half, [air, lamp, intake, halo, bar] + t_cuts + grooves + housings + details)
    log("cut (raw)", len(half.tv), "open edges", open_edges(half))
    half = weld(half, 1e-5)
    frame, fl = frame_right()
    adds = [frame, c_pillar_right(fl), lid_right()] + [hub_stub(w) for w in right] + t_adds
    half = boolean(half, adds, "UNION")
    log("frame, C-pillar, lid, hubs joined", len(half.tv), "open edges", open_edges(half))
    half = boolean(half, t_bores)
    half = weld(half, 1e-5)
    half = planar_dissolve(half, keep=(A_, C_))
    # (where a groove's wall crosses a crease the cut can leave three vertices within 0.0001: merged)
    half = weld(half, 3e-4)
    log("dissolved", len(half.tv), "open edges", open_edges(half))
    body = close_half(half)
    log("joined", len(body.tv), "open edges", open_edges(body))
    log("body", len(body.tv), {ROLES[k]: int((body.mi == k).sum()) for k in range(7)})
    glass = join_parts([close_half(glass_top_half()), mirror_whole(door_glass_right(fl))])
    seats = mirror_whole(seat_right())
    car = weld(join_parts([body, glass, seats, column_stub(), intake_bar] + t_extra), 1e-6)
    frame_full = mirror_whole(frame)
    info.update(head=head_info, tail=tail_info, body=body, frame=fl, frame_part=frame_full)
    return car, info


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
        out[role] = Part(car.co[used], remap[tv], k, remap[sharp] if len(sharp) else ())
    return out


def finish(part, name):
    """A finished mesh object: smooth by angle, designed creases kept hard, face-area weighted normals."""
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
    return ob


# ---------------------------------------------------------------- export (the upload form of tools\kit_upload.lua)

def write_obj(ob, path):
    """One 'v x y z r g b' (white: no vertex colours) and one 'vn' per corner vertex (same index), 'f a/a/a ...',
    positions about the mesh's box centre, '# center' (where that centre sits in the car frame) and '# size'."""
    me = ob.data
    me.calc_loop_triangles()
    verts, index, tris = [], {}, []
    dropped = 0
    for t in me.loop_triangles:
        ps = [np.array([round(v, 5) for v in me.vertices[vi].co]) for vi in t.vertices]
        if np.linalg.norm(np.cross(ps[1] - ps[0], ps[2] - ps[0])) < 2e-9:
            dropped += 1   # (no area left at the file's precision: nothing to draw)
            log("zero-area triangle dropped from", os.path.basename(path), np.round(np.mean(ps, 0), 3))
            continue
        tri = []
        for li, vi in zip(t.loops, t.vertices):
            p = tuple(round(v, 5) for v in me.vertices[vi].co)
            n = tuple(round(v, 4) for v in me.corner_normals[li].vector)
            key = (p, n)
            if key not in index:
                index[key] = len(verts) + 1
                verts.append(key)
            tri.append(index[key])
        tris.append(tri)
    pos = np.array([v[0] for v in verts])
    lo, hi = pos.min(0), pos.max(0)
    centre, size = (lo + hi) / 2, hi - lo
    with open(path, "w", newline="\n") as f:
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*centre, *size))
        for p, n in verts:
            f.write("v %.5f %.5f %.5f 1.0000 1.0000 1.0000\n" % tuple(np.array(p) - centre))
        for p, n in verts:
            f.write("vn %.4f %.4f %.4f\n" % n)
        for a, b, c in tris:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, c, c, c))
    # read back: the same corners and triangles (positions within the file's 5 decimals)
    rv, rn, rf, rc = [], [], [], None
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                rv.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("vn "):
                rn.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                rf.append([int(x.split("/")[0]) for x in line.split()[1:4]])
            elif line.startswith("# center"):
                rc = np.array([float(x) for x in line.split()[2:5]])
    rv = np.array(rv) + rc
    ok = len(rv) == len(rn) == len(verts) and len(rf) == len(me.loop_triangles) - dropped
    diff = float(np.abs(rv - pos).max()) if ok else 9e9
    return {"tris": len(rf), "vertices": len(rv), "center": [round(float(v), 4) for v in centre],
            "size": [round(float(v), 4) for v in size], "zero_area_dropped": dropped,
            "readback_max_diff": round(diff, 6), "readback_ok": bool(ok and diff < 2e-5)}


UPLOADED = os.path.join(os.path.dirname(os.path.dirname(HERE)), "upload", "Orbit2")   # the round-4 meshes as uploaded


def obj_triangles(path):
    """The triangles of one of these OBJs, order-free: each a tuple of its corners ((x, y, z) in the car frame to 4
    decimals, (nx, ny, nz) as written), turned to start at its smallest corner (the winding kept); the list sorted."""
    vs, ns, fs, centre = [], [], [], (0.0, 0.0, 0.0)
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                vs.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("vn "):
                ns.append(tuple(float(x) for x in line.split()[1:4]))
            elif line.startswith("f "):
                fs.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
            elif line.startswith("# center"):
                centre = tuple(float(x) for x in line.split()[2:5])
    tris = []
    for f in fs:
        cs = [(tuple(round(vs[i][k] + centre[k], 4) for k in range(3)), ns[i]) for i in f]
        k = cs.index(min(cs))
        tris.append(tuple(cs[k:] + cs[:k]))
    return sorted(tris)


def same_surface(path_a, path_b, tol=1e-3, ntol=0.05):
    """True when two of these OBJs draw the same surface with the same shading, whatever their triangle order or the
    triangulation of their flat polygons: the same area, and every sample point inside each one's triangles (centroid,
    and half way from it to each corner) lies within `tol` of the other's surface with the other's interpolated corner
    normal within `ntol` of its own. (The last weld (3e-4) and the dissolve's re-triangulation depend on everything cut
    before them, so a part nobody touched comes out up to ~5e-4 studs and ~0.04 in normal off its last build: measured in
    round 5 on Interior and Accent; the bonnet's real change is 0.3 .. 0.6.)"""
    def load(path):
        t = obj_triangles(path)
        co = np.array([c[0] for tri in t for c in tri], float)
        nm = np.array([c[1] for tri in t for c in tri], float)
        return co, nm, np.arange(len(co)).reshape(-1, 3)
    meshes = [load(path_a), load(path_b)]
    areas = [0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1).sum()
             for co, nm, tv in meshes]
    if abs(areas[0] - areas[1]) > 1e-4 * max(areas[0], 1e-9):
        return False
    def normal_at(qc, qn, qt, idx, loc):
        qa, qb, qc_ = qc[qt[idx]]
        uv = np.linalg.lstsq(np.c_[qb - qa, qc_ - qa], np.array(loc) - qa, rcond=None)[0]
        nq = np.array((1 - uv.sum(), uv[0], uv[1])) @ qn[qt[idx]]
        return nq / max(np.linalg.norm(nq), 1e-12)

    for (pc, pn, pt), (qc, qn, qt) in (meshes, meshes[::-1]):
        tq = BVHTree.FromPolygons(qc.tolist(), qt.tolist())
        for tri in pt:
            a, b, c = pc[tri]
            na, nb, nc = pn[tri]
            g, ng = (a + b + c) / 3, (na + nb + nc) / 3
            for s, ns in ((g, ng), ((g + a) / 2, (ng + na) / 2), ((g + b) / 2, (ng + nb) / 2), ((g + c) / 2, (ng + nc) / 2)):
                ns = ns / max(np.linalg.norm(ns), 1e-12)
                # (a point on a shared edge is as near to the faces on both sides: any of them with the same shading will do)
                near = tq.find_nearest_range(Vector(s), tol)
                if not near or not any(np.linalg.norm(normal_at(qc, qn, qt, idx, loc) - ns) <= ntol
                                       for loc, _, idx, _ in near):
                    return False
    return True


# ---------------------------------------------------------------- measurements

def tree(parts):
    p = join_parts(parts)
    return BVHTree.FromPolygons(p.co.tolist(), p.tv.tolist()), p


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


def islands_of(tv):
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


def quality(part):
    """Triangles, degenerate / doubled faces, unused vertices, closed and open islands, closed islands turned inward,
    and left-right symmetry (vertex and face mirror misses)."""
    co, tv = part.co, part.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keys = {tuple(sorted(t)) for t in tv.tolist()}
    used = np.zeros(len(co), bool); used[tv.ravel()] = True
    lab = islands_of(tv)
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1)
    ek = e[:, 0] * (len(co) + 1) + e[:, 1]
    _, inv, cnt = np.unique(ek, return_inverse=True, return_counts=True)
    face_open = np.zeros(len(tv), bool)
    np.logical_or.at(face_open, np.tile(np.arange(len(tv)), 3), cnt[inv] != 2)
    closed = inward = open_ = 0
    for Lb in np.unique(lab):
        f = lab == Lb
        if face_open[f].any():
            open_ += 1
            continue
        closed += 1
        t = tv[f]
        vol = np.einsum("ij,ij->i", co[t[:, 0]], np.cross(co[t[:, 1]], co[t[:, 2]])).sum() / 6
        inward += vol < 0
    from mathutils.kdtree import KDTree
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    vmiss = np.array([kd.find((-p[0], p[1], p[2]))[2] for p in co])
    cen = co[tv].mean(1)
    kc = KDTree(len(cen))
    for i, p in enumerate(cen):
        kc.insert(p, i)
    kc.balance()
    fmiss = np.array([kc.find((-p[0], p[1], p[2]))[2] > 1e-4 for p in cen])
    if (area < 1e-9).any():
        log("  degenerate faces at", [np.round(co[t], 4).tolist() for t in tv[area < 1e-9][:4]])
    return {"tris": int(len(tv)), "degenerate": int((area < 1e-9).sum()), "doubled": int(len(tv) - len(keys)),
            "unused_vertices": int((~used).sum()), "islands_closed": int(closed), "islands_open": int(open_),
            "closed_islands_turned_inward": int(inward), "mirror_vertex_max_miss": round(float(vmiss.max()), 6),
            "faces_without_mirror": int(fmiss.sum()),
            "faces_without_mirror_at": [[round(float(v), 2) for v in cen[i]] for i in np.flatnonzero(fmiss)[:4]]}


def coplanar(roles, gap=0.008, cos_par=math.cos(math.radians(10))):
    """Overlapping, nearly coplanar faces between roles (z-fighting), per role pair."""
    out = {}
    names = list(roles)
    trees = {r: tree([roles[r]])[0] for r in names}
    for a in names:
        p = roles[a]
        c = p.co[p.tv].mean(1)
        n = np.cross(p.co[p.tv[:, 1]] - p.co[p.tv[:, 0]], p.co[p.tv[:, 2]] - p.co[p.tv[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-15)[:, None]
        for b in names:
            if b == a:
                continue
            at = []
            for ci, ni in zip(c, n):
                h = trees[b].find_nearest(Vector(ci), gap)
                if h[0] is None or abs(Vector(ni).dot(h[1])) <= cos_par:
                    continue
                v = h[0] - Vector(ci)
                if h[3] < 1e-6 or abs(v.normalized().dot(Vector(ni))) > 0.9:
                    at.append([round(float(x), 3) for x in ci])
            if at:
                out["%s/%s" % (a, b)] = {"faces": len(at), "at": at[:4]}
    return out


def inside(tree_, p, dirs=((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1))):
    """True when every ray from p in `dirs` meets the meshes (p is enclosed)."""
    return all(tree_.ray_cast(Vector(p), Vector(d))[0] is not None for d in dirs)


def measure(roles, info, cabin_parts):
    m = {}
    tris = {r: int(len(p.tv)) for r, p in roles.items()}
    total = sum(tris.values())
    m["tris"] = dict(tris, total=total)
    check(total <= BUDGET["car"], "triangles <= 12,000 (whole car)", total)
    check(max(tris.values()) < BUDGET["mesh"], "each mesh < 10,000 triangles", max(tris.values()))
    check(tris.get("Interior", 0) <= BUDGET["interior"], "Interior <= 4,000 triangles", tris.get("Interior", 0))
    # quality
    m["quality"] = {r: quality(p) for r, p in roles.items()}
    for r, q in m["quality"].items():
        check(q["degenerate"] == 0 and q["doubled"] == 0 and q["closed_islands_turned_inward"] == 0,
              "%s: no degenerate / doubled / inward faces" % r, {k: q[k] for k in ("degenerate", "doubled", "closed_islands_turned_inward")})
    for r in ("Paint", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior"):
        if r in m["quality"]:
            q = m["quality"][r]
            check(q["faces_without_mirror"] == 0, "%s: left-right mirrored" % r, q["faces_without_mirror"])
    m["coplanar_overlaps"] = coplanar(roles)
    check(not m["coplanar_overlaps"], "no coplanar overlaps between roles (z-fighting)", m["coplanar_overlaps"])
    # hover clearance: the body's lowest point, and nothing under 0.8; the flat wheels lower still, and clear of the body
    allco = np.vstack([p.co for p in roles.values()])
    lo = float(allco[:, 1].min())
    m["lowest_y"] = round(lo, 4)
    m["lowest_at"] = [round(float(v), 3) for v in allco[allco[:, 1].argmin()]]
    check(0.8 <= lo <= 1.1, "lowest body point 0.8 .. 1.1 over the road (hover)", lo)
    m["flat_wheels"] = wheel_checks(roles)
    lo_b, hi_b = allco.min(0), allco.max(0)
    m["size"] = [round(float(v), 3) for v in hi_b - lo_b]
    m["bounds"] = {"min": [round(float(v), 3) for v in lo_b], "max": [round(float(v), 3) for v in hi_b]}
    # the cabin: the dummies' heads and shoulders 0.15 clear of the body and glass, and enclosed; legs not crossing
    shell_tree, _ = tree([cabin_parts["shell_trim_free"], cabin_parts["paint_free"]] +
                         [roles[r] for r in ("Accent", "Glass") if r in roles])
    enclosed_tree, _ = tree(list(roles.values()))   # (inside: every way out meets the car: shell, glass or cabin)
    m["seats"] = {}
    for name, xc, hz in (("driver", -SEAT_X, HIP_Z), ("passenger", SEAT_X, HIP_Z),
                         ("driver_hip_0.75", -SEAT_X, HIP_Z_GAME), ("passenger_hip_0.75", SEAT_X, HIP_Z_GAME)):
        d = dummy(xc, hz)
        res = {"hip_z": hz}
        for piece in ("head", "torso"):
            pts = surface_points(d[piece].co, d[piece].tv, 0.05)
            if piece == "torso":   # the shoulders: the torso's upper third
                top = pts[:, 1].max()
                pts = pts[pts[:, 1] > top - 0.45]
            dist = np.array([shell_tree.find_nearest(Vector(p))[3] for p in pts])
            misses = [(p, d) for p in pts[::7] for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1))
                      if enclosed_tree.ray_cast(Vector(p), Vector(d))[0] is None]
            enc = not misses
            res[piece] = {"min_clearance": round(float(dist.min()), 3), "closest_at": [round(float(v), 3) for v in pts[dist.argmin()]],
                          "enclosed": bool(enc),
                          "rays_out": [[round(float(v), 3) for v in p] + list(d) for p, d in misses[:4]]}
            if misses:
                log("  rays out of the cabin from", name, piece, res[piece]["rays_out"])
            check(dist.min() >= 0.15 and enc, "%s %s: 0.15 clear of body / glass and inside the cabin" % (name, piece),
                  res[piece]["min_clearance"])
        legs = join_parts([d["thighs"], d["shins"], d["feet"]])
        lt = BVHTree.FromPolygons(legs.co.tolist(), legs.tv.tolist())
        cross = len(lt.overlap(shell_tree))
        res["legs_crossing_face_pairs"] = cross
        check(cross == 0, "%s legs (z -2.05 .. +0.6) cross nothing of the body / cabin" % name, cross)
        glass_tree, _ = tree([roles["Glass"]])
        hc = d["head"].co.mean(0)
        hit = glass_tree.ray_cast(Vector(hc), Vector((0, 1, 0)))
        res["glass_over_head_centre"] = round(hit[0].y, 3) if hit[0] is not None else None
        res["head_top"] = round(float(d["head"].co[:, 1].max()), 3)
        m["seats"][name] = res
    # the dash under 2.75 at z = -1.0 (and -1.1, the lip's front) across the cabin
    furn, _ = tree([roles[r] for r in ("Trim", "Interior") if r in roles])
    dash = {}
    for z in (-1.0, -1.1):
        ys = []
        for x in np.arange(-2.4, 2.41, 0.1):
            h = furn.ray_cast(Vector((x, 3.6, z)), Vector((0, -1, 0)))
            ys.append(h[0].y if h[0] is not None else 0.0)
        dash[str(z)] = round(float(max(ys)), 3)
    m["dash_top"] = dash
    check(max(dash.values()) <= 2.75, "dash top <= 2.75 at z -1.0 (and -1.1)", dash)
    # the yoke's clear disc (0.92 wide x 0.55 deep round the hub, the hub's face leaning back 20 deg)
    R = rot_x(-math.radians(YOKE["tilt"]))
    disc = []
    for rr in np.linspace(0, YOKE["disc"] / 2, 6):
        for t in np.linspace(0, 2 * math.pi, 24, endpoint=False):
            for dd in np.linspace(-YOKE["depth"] / 2, YOKE["depth"] / 2, 5):
                disc.append(np.array(YOKE["at"]) + R @ np.array((rr * math.cos(t), rr * math.sin(t), dd)))
    disc = np.array(disc)
    clear_tree, _ = tree([cabin_parts["no_column"]] + [roles[r] for r in ("Paint", "Glass", "Interior") if r in roles])
    near = [clear_tree.find_nearest(Vector(p)) for p in disc]
    k = int(np.argmin([h[3] for h in near]))
    dmin = near[k][3]
    m["yoke_disc_min_clearance"] = round(float(dmin), 3)
    m["yoke_disc_closest"] = {"disc_point": [round(float(v), 3) for v in disc[k]], "surface": [round(float(v), 3) for v in near[k][0]]}
    check(dmin > 0.02, "yoke disc 0.92 x 0.55 round the hub clear (the column stub aside)", m["yoke_disc_min_clearance"])
    # the wing deck
    m["wing"] = wing_mount(roles)
    # the plate patch
    m["plate"] = plate_patch(roles)
    # see-through: the shell closed, the cabin enclosed under its glass, nothing open seen from under the car
    m["enclosure"] = enclosure(roles, info["body"])
    # first person
    m["first_person"] = first_person(roles, info)
    return m


def wheel_checks(roles):
    """The flat wheels against the body: (1) their rim faces 0.80 .. 0.95 over the road and under every body point (the
    car's lowest point: the hover gap); (2) no body point inside a wheel's cylinder grown CLEAR_MIN all round (radially,
    over and under it), the hub stubs aside (each comes to 0.02 over its wheel's back by design). Per wheel: the least
    distance from the body to the wheel's solid cylinder and where, the radial clearance to the liner (body points level
    with the tyre), the clearance over the tyre (points over its disc) and the hub stub's gap."""
    body_lo = min(float(p.co[:, 1].min()) for p in roles.values())
    allp = join_parts(list(roles.values()))
    co, tv = allp.co, allp.tv
    cen = co[tv].mean(1)
    out = {"wheels": []}
    for w in wheels():
        c, h, tw = w["at"], w["h"], w["top"]
        near = (np.abs(cen[:, 0] - c[0]) < WHEEL_R + 0.7) & (np.abs(cen[:, 2] - c[2]) < WHEEL_R + 0.7) & (cen[:, 1] < tw + 0.7)
        # the hub stub: faces all of whose corners lie within 0.36 of the axis, over the tyre's back
        rho_v = np.hypot(co[:, 0] - c[0], co[:, 2] - c[2])
        hub_v = (rho_v < 0.36) & (co[:, 1] > tw + 0.01) & (co[:, 1] < tw + 0.30)
        hub_f = near & hub_v[tv].all(1)
        sel = near & ~hub_f
        pts = np.vstack([surface_points(co, tv[sel], 0.04), co[np.unique(tv[sel])]])
        rho = np.hypot(pts[:, 0] - c[0], pts[:, 2] - c[2])
        dy = np.abs(pts[:, 1] - c[1])
        d = np.hypot(np.maximum(rho - WHEEL_R, 0), np.maximum(dy - h, 0))
        ins = (rho < WHEEL_R) & (dy < h)
        d[ins] = -np.minimum(WHEEL_R - rho[ins], h - dy[ins])
        k = int(np.argmin(d))
        level = dy <= h
        over = (rho <= WHEEL_R) & (pts[:, 1] > c[1])
        hub_gap = float(co[np.unique(tv[hub_f])][:, 1].min() - tw) if hub_f.any() else None
        rec = {"corner": w["corner"], "min_clearance": round(float(d[k]), 3), "closest_at": [round(float(v), 3) for v in pts[k]],
               "radial_to_liner": round(float((rho[level] - WHEEL_R).min()), 3) if level.any() else None,
               "over_tyre": round(float((pts[over, 1] - tw).min()), 3) if over.any() else None,
               "hub_stub_gap": round(hub_gap, 3) if hub_gap is not None else None}
        out["wheels"].append(rec)
        check(d[k] >= CLEAR_MIN, "%s flat wheel: no body point inside its cylinder + %.2f all round (the hub stub aside)" %
              (w["corner"], CLEAR_MIN), rec["min_clearance"])
    lows = [w["low"] for w in wheels()]
    out["rim_faces_y"] = [round(v, 4) for v in lows]
    out["body_lowest_y"] = round(body_lo, 4)
    check(all(0.80 <= v <= 0.95 for v in lows) and max(lows) < body_lo,
          "flat wheels' rim faces 0.80 .. 0.95 over the road and under every body point (the car's lowest point)",
          out["rim_faces_y"])
    return out


def wing_mount(roles):
    paint, _ = tree([roles["Paint"]])
    allt, _ = tree(list(roles.values()))
    zc = WING_Z
    best = None
    for half_w in np.arange(2.60, 1.79, -0.02):   # the widest flat pad (the raised lid) round `at`
        ys, ok = [], True
        for x in np.linspace(-half_w, half_w, 23):
            for z in np.linspace(zc - 0.45, zc + 0.45, 7):
                h = allt.ray_cast(Vector((x, 6.0, z)), Vector((0, -1, 0)))
                hp = paint.ray_cast(Vector((x, 6.0, z)), Vector((0, -1, 0)))
                if h[0] is None or hp[0] is None or abs(h[0].y - hp[0].y) > 1e-4:
                    ok = False
                    break
                ys.append(h[0].y)
            if not ok:
                break
        if ok and max(ys) - min(ys) <= 0.12:
            best = (half_w, ys)
            break
    assert best, "no flat deck for the wing"
    half_w, ys = best
    at = (0.0, round(float(max(ys)), 4), zc)
    # the blade's span = the pad (stowed it lies on it); the endplates hang outside it (the game's real wing, out:
    # their feet 0.105 under `at` at x = +-(width / 2 + 0.05 .. 0.25), z = +-0.45 round `at`; asked for 0.1 of air)
    width = round(2 * half_w, 2)
    s = width / 6.9
    posts = []
    for sx in (-1, 1):
        for dz in (0.05, 0.25):
            h = allt.ray_cast(Vector((sx * 1.65 * s, 6.0, zc + dz)), Vector((0, -1, 0)))
            posts.append(round(float(at[1] - h[0].y), 4))
    plate_air = []
    for sx in (-1, 1):
        worst = 9.0
        for dx in np.linspace(0.05, 0.25, 5):
            for z in np.linspace(zc - 0.45, zc + 0.45, 7):
                h = allt.ray_cast(Vector((sx * (width / 2 + dx), 6.0, z)), Vector((0, -1, 0)))
                yb = h[0].y if h[0] is not None else 0.0
                worst = min(worst, at[1] - 0.105 - yb)
        plate_air.append(round(float(worst), 3))
    out = {"at": list(at), "normal": [0.0, 1.0, 0.0], "flat_width": round(2 * half_w, 2), "width": width,
           "deck_rise_in_blade_rectangle": round(float(max(ys) - min(ys)), 4),
           "posts_below_at": posts, "endplate_air_deployed": plate_air}
    check(out["flat_width"] >= 4.4, "wing pad flat >= 4.4 wide x 0.9 long (the blade's rectangle)", out["flat_width"])
    check(max(abs(p) for p in posts) <= 0.15, "deck at the wing posts within 0.15 of `at`", posts)
    check(min(plate_air) >= 0.10, "deployed endplates (feet 0.105 under `at`, outside the pad) 0.1 clear of the body",
          plate_air)
    return out


def plate_patch(roles):
    allt, _ = tree(list(roles.values()))
    pts = []
    for x in np.linspace(-0.8, 0.8, 9):
        for y in np.linspace(PLATE["y"] - 0.25, PLATE["y"] + 0.25, 6):
            h = allt.ray_cast(Vector((x, y, 12.0)), Vector((0, 0, -1)))
            pts.append(h[0][:] if h[0] is not None else (x, y, 0.0))
    pts = np.array(pts)
    c = pts.mean(0)
    u, s, vt = np.linalg.svd(pts - c)
    n = vt[2] if vt[2][2] > 0 else -vt[2]
    dev = float(np.abs((pts - c) @ n).max())
    out = {"centre": [round(float(v), 3) for v in c], "normal": [round(float(v), 3) for v in n], "size": [1.6, 0.5],
           "max_off_plane": round(dev, 4)}
    check(dev <= 0.02, "plate patch 1.6 x 0.5 flat within 0.02", out["max_off_plane"])
    return out


def enclosure(roles, body):
    """No see-through gaps: (1) the body shell (cut and joined, before the glass, frame and furniture go on) is closed:
    every edge has two faces; (2) from points all through the cabin, rays level and downward meet an opaque surface,
    so the cabin is seen only through its glass and nothing outside shows into it; (3) rays straight up from under the
    car meet an opaque surface everywhere over its footprint."""
    e = np.sort(np.vstack([body.tv[:, [0, 1]], body.tv[:, [1, 2]], body.tv[:, [2, 0]]]), 1)
    ue, cnt = np.unique(e, axis=0, return_counts=True)
    open_edges = int((cnt != 2).sum())
    open_at = [[round(float(v), 3) for v in body.co[ue[i]].mean(0)] + [int(cnt[i])] for i in np.flatnonzero(cnt != 2)[:8]]
    opaque, _ = tree([p for r, p in roles.items() if r != "Glass"])
    dirs = [(math.cos(a), 0.0, math.sin(a)) for a in np.linspace(0, 2 * math.pi, 16, endpoint=False)]
    dirs += [(0.7 * math.cos(a), -0.714, 0.7 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 8, endpoint=False)]
    dirs.append((0.0, -1.0, 0.0))
    n = 0
    escaped = []
    for x in np.arange(-2.3, 2.31, 0.4):
        for y in np.arange(1.0, 2.56, 0.3):
            for z in np.arange(-2.9, 2.11, 0.4):
                for d in dirs:
                    n += 1
                    if opaque.ray_cast(Vector((x, y, z)), Vector(d).normalized())[0] is None:
                        escaped.append([round(float(v), 2) for v in (x, y, z, *d)])
    full, _ = tree(list(roles.values()))
    lo, hi = body.co.min(0), body.co.max(0)
    up_n = 0
    up_through = []
    for x in np.arange(lo[0] + 0.1, hi[0], 0.1):
        for z in np.arange(lo[2] + 0.1, hi[2], 0.1):
            if full.ray_cast(Vector((x, 20.0, z)), Vector((0, -1, 0)))[0] is None:
                continue
            up_n += 1
            if opaque.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0] is None:
                up_through.append([round(float(x), 2), round(float(z), 2)])
    out = {"body_open_edges": open_edges, "body_open_edges_at": open_at, "cabin_rays": n, "cabin_rays_escaping": len(escaped),
           "cabin_escapes_at": escaped[:6], "up_tested": up_n, "up_through": len(up_through), "up_through_at": up_through[:6]}
    check(open_edges == 0, "body shell closed (every edge between two faces)", open_edges)
    check(not escaped, "cabin enclosed below its glass (rays level and down all meet the body)", len(escaped))
    check(not up_through, "no gap seen from under the car", len(up_through))
    return out


def pillar_width(fl):
    """The driver's A-pillar as the driver sees it: at each of its stations, its section's width across the line of
    sight from the eye (studs)."""
    P, A, N = fl["P"] * (-1, 1, 1), fl["A"] * (-1, 1, 1), fl["N"] * (-1, 1, 1)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1)[:, None]
    eye = np.array(EYE)
    widths = []
    for k, z in enumerate(fl["z"]):
        if not (ZCW <= z <= ZRF):
            continue
        corners = np.array([P[k] + u * A[k] + v * N[k] for u, v in FRAME_SEC])
        d = corners.mean(0) - eye
        d /= np.linalg.norm(d)
        across = np.cross(d, T[k])
        across /= np.linalg.norm(across)
        w = corners @ across
        widths.append(float(w.max() - w.min()))
    return max(widths)


EYE_ROADSTER = (-1.30, 3.45, 1.05)   # the Roadster's driver's eye (BodyKits.Rows.Roadster.eye): the coordinator's view


def in_cowl_panel(p):
    """True for a point inside the cowl vent panel's recess (under the bonnet's plane, within its outline)."""
    x, y, z = p
    y_plane = Y_BON(ZCW) + (Y_BON(ZCW) - Y_BON(ZN)) / (ZCW - ZN) * (z - ZCW)
    return abs(x) <= PANEL["hw"] + 0.01 and PANEL["z0"] - 0.01 <= z <= PANEL["z1"] + 0.06 and y < y_plane - 0.004


def lower_view_share(opaque, eye, region, pitch_deg=-8.0, vfov=70.0, aspect=16 / 9, nx=128, ny=72):
    """The share (%) of the first-person view below the horizon (70 degrees tall, 16:9, pitched 8 degrees down; the glass
    hidden) whose first hit lies in `region`."""
    e = Vector(eye)
    vf = math.radians(vfov)
    hf = 2 * math.atan(math.tan(vf / 2) * aspect)
    pitch = math.radians(pitch_deg)
    lower = hit = 0
    for i in range(nx):
        for j in range(ny):
            ax, ay = (i + 0.5) / nx - 0.5, 0.5 - (j + 0.5) / ny
            d = Vector((math.tan(hf / 2) * 2 * ax, math.tan(vf / 2) * 2 * ay, -1.0)).normalized()
            d = Vector((d.x, d.y * math.cos(pitch) - d.z * math.sin(pitch), d.y * math.sin(pitch) + d.z * math.cos(pitch)))
            if d.y >= 0:
                continue
            lower += 1
            h = opaque.ray_cast(e, d)
            if h[0] is not None and region(tuple(h[0])):
                hit += 1
    return 100.0 * hit / max(lower, 1)


def first_person(roles, info=None):
    """From the driver's eye, pitched 8 degrees down, a 70 degree vertical / 16:9 view: what share of the view above the
    horizon is covered (the glass is hidden in first person: the rails and pillars stay), how wide the A-pillar is
    across the view, and where the dash and the bonnet are."""
    opaque, _ = tree([p for r, p in roles.items() if r != "Glass"])
    eye = Vector(EYE)
    vf = math.radians(70)
    hf = 2 * math.atan(math.tan(vf / 2) * 16 / 9)
    pitch = math.radians(-8)
    above = above_hit = 0
    road = {}
    for i in range(64):
        for j in range(36):
            ax = (i + 0.5) / 64 - 0.5
            ay = 0.5 - (j + 0.5) / 36
            d = Vector((math.tan(hf / 2) * 2 * ax, math.tan(vf / 2) * 2 * ay, -1.0)).normalized()
            d = Vector((d.x, d.y * math.cos(pitch) - d.z * math.sin(pitch), d.y * math.sin(pitch) + d.z * math.cos(pitch)))
            if d.y > 0:
                above += 1
                if opaque.ray_cast(eye, d)[0] is not None:
                    above_hit += 1
    # straight ahead: the first angle below the horizon at which the road is seen over the bonnet
    first_road = None
    for deg in np.arange(0.5, 30.0, 0.25):
        d = Vector((0.0, -math.sin(math.radians(deg)), -math.cos(math.radians(deg))))
        if opaque.ray_cast(eye, d)[0] is not None:
            first_road = float(deg)
            break
    dash_deg = None
    for deg in np.arange(first_road or 0.5, 45.0, 0.25):
        d = Vector((0.0, -math.sin(math.radians(deg)), -math.cos(math.radians(deg))))
        h = opaque.ray_cast(eye, d)
        if h[0] is not None and h[0].z > -3.6:
            dash_deg = float(deg)
            break
    pw = pillar_width(info["frame"]) if info else None
    out = {"eye": list(EYE), "above_horizon_covered_pct": round(100.0 * above_hit / max(above, 1), 2),
           "road_seen_down_to_deg": first_road, "bonnet_or_cowl_from_deg": first_road, "cabin_from_deg": dash_deg,
           "a_pillar_width_across_view": round(pw, 3) if pw is not None else None}
    # the cowl vent panel's share of the view below the horizon (round 5), from this row's eye and from the Roadster's
    out["cowl_panel_share_of_lower_view_pct"] = {
        "eye %s" % list(e): round(lower_view_share(opaque, e, in_cowl_panel), 3) for e in (EYE, EYE_ROADSTER)}
    check(out["above_horizon_covered_pct"] <= 25.0, "first person: the view above the horizon mostly open (rails and "
          "pillars only; the glass is hidden)", out["above_horizon_covered_pct"])
    check(pw is not None and pw <= 0.25, "first person: A-pillars 0.25 or less across the view", out["a_pillar_width_across_view"])
    check(first_road is not None and first_road <= 12.0, "first person: the road seen over the bonnet from 12 degrees down",
          first_road)
    return out


# ---------------------------------------------------------------- stills

# Orbit's own palette (round 3): a warm yellow no other car has, a violet light (not the cyan of Devlo X and the bike), a
# graphite cabin whose one bright detail is the seats' stripe in the body colour
PALETTE = dict(body=(255, 198, 26), accent=(176, 72, 255), interior=(54, 56, 62), trim=(30, 31, 35))
LOOK = {"Paint": ((150, 152, 158), 0.42, 0.0), "Trim": (PALETTE["trim"], 0.55, 0.0), "Accent": (PALETTE["accent"], 0.4, 5.0),
        "HeadLamp": ((236, 243, 255), 0.3, 4.0), "TailLamp": ((200, 16, 24), 0.3, 3.0),
        "Glass": ((24, 26, 30), 0.22, 0.0), "Interior": (PALETTE["interior"], 0.7, 0.0)}
GLASS_ALPHA = 0.6   # the game's glass: colour (24, 26, 30) at transparency 0.4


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


def look_rot(direction, up=(0, 1, 0)):
    f = Vector(direction).normalized()
    r = f.cross(Vector(up))
    if r.length < 1e-6:
        r = f.cross(Vector((0, 0, -1)))
    r.normalize()
    u = r.cross(f)
    return Matrix((r, u, -f)).transposed().to_euler()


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
    for name, energy, d in (("key", 3.0, (-0.55, -1.0, 0.65)), ("fill", 1.0, (0.7, -0.6, -0.4)), ("rim", 1.3, (0.2, -0.45, 1.0))):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        L.data.energy = energy
        L.data.angle = math.radians(8)
        L.rotation_euler = look_rot(d)
        sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    floor = to_object(Part([(-90, 0, -90), (90, 0, -90), (90, 0, 90), (-90, 0, 90)], [(0, 2, 1), (0, 3, 2)], 0), "floor")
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


VIEWS = {  # where the camera sits from the target (game frame), lens mm, fill, image up
    "front3q": ((0.80, 0.45, -1.0), 50, 0.86, (0, 1, 0)),
    "rear3q": ((-0.80, 0.45, 1.0), 50, 0.86, (0, 1, 0)),
    "side": ((1.0, 0.04, 0.0), 50, 0.92, (0, 1, 0)),
    "top": ((0.0, 1.0, 0.0), 50, 0.92, (0, 0, -1)),
    "front": ((0.0, 0.08, -1.0), 50, 0.9, (0, 1, 0)),
    "rear": ((0.0, 0.08, 1.0), 50, 0.9, (0, 1, 0)),
    "cutaway": ((-0.45, 1.25, 0.95), 45, 0.9, (0, 1, 0)),
    "below": ((0.35, -0.75, 0.55), 50, 0.86, (0, 1, 0)),
    "housing": ((0.62, -0.42, -0.66), 50, 0.95, (0, 1, 0)),   # up into the front right housing, its wheel out
}


def shoot(cam, obs, view, path, frame, size=(1280, 960)):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = size
    d, lens, fill, up = VIEWS[view]
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not (o.get("keep") and d[1] >= 0)
    d = Vector(d).normalized()
    cam.data.lens = lens
    cam.data.sensor_fit = "AUTO"
    rot = look_rot(-d, up)
    tan_x = math.tan(cam.data.angle / 2)
    tan_y = tan_x * size[1] / size[0]
    inv = rot.to_matrix().transposed()
    lo, hi = frame
    centre = (lo + hi) / 2
    corners = [Vector((x, y, z)) - centre for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    dist = max(max(abs(c.x) / (fill * tan_x), abs(c.y) / (fill * tan_y)) + c.z for c in (inv @ p for p in corners))
    cam.location = centre + d * dist
    cam.rotation_euler = rot
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def shoot_eye(cam, obs, path):
    """The first-person view: the camera at the driver's eye, 8 degrees down, 70 degrees vertical, 16:9."""
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not o.get("keep")
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(70)
    cam.location = Vector(EYE)
    p = math.radians(-8)
    cam.rotation_euler = look_rot((0, math.sin(p), -math.cos(p)))
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    cam.data.sensor_fit = "AUTO"
    return path


def role_objects(roles, paint=None):
    obs = {}
    for r, p in roles.items():
        ob = finish(p, "Orbit_" + r)
        rgb, rough, glow = LOOK[r]
        if r == "Paint" and paint:
            rgb = paint
        m = material("Orbit_" + r, rgb, rough, glow, GLASS_ALPHA if r == "Glass" else 1.0,
                     metallic=0.25 if r == "Paint" else 0.0)
        ob.data.materials.append(m)
        ob.visible_shadow = r != "Glass"
        obs[r] = ob
    return obs


def repaint(obs, rgb):
    m = obs["Paint"].data.materials[0]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*[(c / 255) ** 2.2 for c in rgb], 1)


def composite_row(paths, out):
    """Stills of one size side by side in one PNG."""
    ims = [bpy.data.images.load(p) for p in paths]
    w, h = ims[0].size
    px = [np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4) for im in ims]
    row = np.concatenate(px, axis=1)
    img = bpy.data.images.new("colours", w * len(ims), h, alpha=False)
    img.pixels.foreach_set(row.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    for im in ims + [img]:
        bpy.data.images.remove(im)
    return out


def extra_object(part, name, rgb, rough=0.6):
    ob = to_object(part, name)
    ob.data.materials.clear(); ob.data.materials.append(material(name, rgb, rough))
    return ob


def wire_copies(obs):
    """Flat grey copies of the objects with a black wireframe over them."""
    flat, wmat = material("flat", (185, 185, 185)), material("wire", (5, 5, 5))
    over = []
    for ob in obs:
        for mat, wire in ((flat, False), (wmat, True)):
            c = bpy.data.objects.new(ob.name + "_w", ob.data.copy()); bpy.context.scene.collection.objects.link(c)
            c.data.materials.clear(); c.data.materials.append(mat)
            if wire:
                mod = c.modifiers.new("wire", "WIREFRAME"); mod.thickness, mod.use_even_offset = 0.008, False
            over.append(c)
    return over


def standin_objects():
    """The four flat wheels' stand-ins (renders only, never exported), shaded like the game's wheel."""
    mats = [material("standin_%d" % k, rgb, rough, metallic=met) for k, (rgb, rough, met) in enumerate(STANDIN_LOOK)]
    obs = []
    for w in wheels():
        p = wheel_standin(w)
        ob = finish(p, "standin_" + w["corner"])
        for m in mats:
            ob.data.materials.append(m)
        # (finish's materials.clear() resets every face to slot 0: the faces are in the part's order, set them again)
        assert len(ob.data.polygons) == len(p.tv)
        ob.data.polygons.foreach_set("material_index", p.mi.astype("i4"))
        obs.append(ob)
    return obs


# ---------------------------------------------------------------- main

def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    rnd = int(args[args.index("--round") + 1]) if "--round" in args else None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for d in (EXPORT, RENDERS, ROUNDS):
        os.makedirs(d, exist_ok=True)
    cam = setup_render()
    car, info = build()
    roles = split_roles(car)
    log("roles", {r: len(p.tv) for r, p in roles.items()}, "total", sum(len(p.tv) for p in roles.values()))
    obs = role_objects(roles)
    carobs = list(obs.values())
    standins = standin_objects()   # the game's wheels lying flat (renders only)
    allobs = carobs + standins
    co = np.vstack([np.array([v.co for v in ob.data.vertices]) for ob in allobs])
    frame = (Vector(co.min(0)), Vector(co.max(0)))
    # (drawn at the hip point the game's pose uses, where the seats are; the checks test both hip points)
    dummies = [extra_object(join_parts(list(dummy(x, HIP_Z_GAME).values())), "dummy%d" % k, (214, 120, 60))
               for k, x in enumerate((-SEAT_X, SEAT_X))]
    yoke = extra_object(yoke_standin(), "yoke_standin", (90, 92, 98), 0.4)
    if quick:
        if "--colour" in args:
            repaint(obs, PALETTE["body"])
        for v in ("front3q", "side", "top", "rear3q", "front", "below"):
            shoot(cam, allobs, v, os.path.join(RENDERS, "wip_%s.png" % v), frame)
        if "--wire" in args:
            shoot(cam, wire_copies(carobs) + standins, "front3q", os.path.join(RENDERS, "wip_wire.png"), frame)
        log("quick done")
        return
    # ---- measurements
    trim_parts = roles["Trim"]
    cabin_parts = {"shell_trim_free": trim_parts, "no_column": trim_parts}
    # the seats' Trim shells and the yoke column are cabin furniture, not the shell: take them out of the clearance
    # and yoke checks (the furniture lies inside x +-2.2, y < 3.5 and z 0.2 .. 2.3 / the column round x -1.3, z > -1.6)
    cen = trim_parts.co[trim_parts.tv].mean(1)
    seat_faces = (np.abs(np.abs(cen[:, 0]) - SEAT_X) < 0.95) & (cen[:, 2] > -0.35) & (cen[:, 2] < CABIN_Z[1] - 0.05) & \
                 (cen[:, 1] > 0.86) & (cen[:, 1] < 3.55)   # (the rails over the heads stay in)
    # the column: faces whose three corners all lie within 0.09 of its axis
    ca, cb = np.array(COLUMN[0]), np.array(COLUMN[1])
    t = np.clip(((trim_parts.co - ca) @ (cb - ca)) / np.dot(cb - ca, cb - ca), 0, 1)
    near_axis = np.linalg.norm(trim_parts.co - (ca + t[:, None] * (cb - ca)), axis=1) < 0.09
    col_faces = near_axis[trim_parts.tv].all(1)
    cabin_parts["shell_trim_free"] = Part(trim_parts.co, trim_parts.tv[~seat_faces], T_)
    # (the seats' stripe is Paint: furniture too, out of the clearance check)
    pp = roles["Paint"]
    pc = pp.co[pp.tv].mean(1)
    seat_paint = (np.abs(np.abs(pc[:, 0]) - SEAT_X) < 0.95) & (pc[:, 2] > -0.35) & (pc[:, 2] < CABIN_Z[1] - 0.05) & \
                 (pc[:, 1] > 0.86) & (pc[:, 1] < 3.55)
    cabin_parts["paint_free"] = Part(pp.co, pp.tv[~seat_paint], P_)
    cabin_parts["no_column"] = Part(trim_parts.co, trim_parts.tv[~col_faces], T_)
    m = measure(roles, info, cabin_parts)
    rep = {"car": "Orbit", "frame": "Roblox studs, +Y up, nose toward -Z, +X = the car's right, road at y = 0",
           "measurements": m, "checks": CHECKS}
    rep["points"] = points(info, m, roles)
    # ---- export
    rep["meshes"] = {}
    import shutil
    for r, ob in obs.items():
        path = os.path.join(EXPORT, r + ".obj")
        rep["meshes"][r] = write_obj(ob, path)
        check(rep["meshes"][r]["readback_ok"], "%s.obj read back = the mesh" % r, rep["meshes"][r]["readback_max_diff"])
        # against the uploaded round-4 mesh: the same triangles in another order, or the same surface and shading with its
        # flat polygons triangulated another way, keep the uploaded file's bytes, so only a mesh that really changed has to
        # go up again
        up = os.path.join(UPLOADED, r + ".obj")
        if os.path.exists(up):
            with open(path, "rb") as a, open(up, "rb") as b:
                identical = a.read() == b.read()
            same_tris = identical or obj_triangles(path) == obj_triangles(up)
            same_surf = same_tris or same_surface(path, up)
            if same_surf and not identical:
                shutil.copyfile(up, path)
                with open(path) as f:   # (the file now in export\ is the uploaded one: its own numbers)
                    lines = f.read().splitlines()
                rep["meshes"][r].update(
                    tris=sum(ln.startswith("f ") for ln in lines), vertices=sum(ln.startswith("v ") for ln in lines),
                    center=[float(x) for x in lines[0].split()[2:5]], size=[float(x) for x in lines[1].split()[2:5]])
            rep["meshes"][r].update(bytes_as_written_equal_round4=identical, triangles_same_as_round4=same_tris,
                                    surface_same_as_round4=same_surf, bytes_changed_vs_uploaded_round4=not same_surf)
            log("mesh", r, "unchanged against uploaded round 4" if same_surf else "CHANGED against uploaded round 4",
                {"bytes": identical, "triangles": same_tris, "surface": same_surf})
    # ---- stills
    shots = []
    for v in ("front3q", "rear3q", "side", "top", "front", "rear"):
        show = allobs + (dummies if v == "side" else [])
        shots.append(shoot(cam, show, v, os.path.join(RENDERS, v + ".png"), frame))
    if rnd is not None:
        import shutil
        shutil.copy(os.path.join(RENDERS, "front3q.png"), os.path.join(ROUNDS, "front3q_r%d.png" % rnd))
    cabin_frame = (Vector((-2.9, 0.9, -3.9)), Vector((2.9, 3.9, 3.0)))   # the cutaway frames the cabin
    shots.append(shoot(cam, [o for o in allobs if o is not obs["Glass"]] + dummies, "cutaway",
                       os.path.join(RENDERS, "interior_cutaway.png"), cabin_frame))
    shots.append(shoot(cam, [o for o in allobs if o is not obs["Glass"]], "cutaway",
                       os.path.join(RENDERS, "interior_cutaway_empty.png"), cabin_frame))
    shots.append(shoot(cam, allobs, "below", os.path.join(RENDERS, "below.png"), frame))
    # the front right housing with its wheel taken out: liner, hub stub, the lit ring round its mouth and the arch's lit bevel
    fr = [w for w in wheels() if w["corner"] == "FR"][0]
    hx, hy, hz = fr["at"]
    housing_frame = (Vector((hx - 1.6, 0.8, hz - 1.6)), Vector((hx + 1.4, fr["top"] + 0.35, hz + 1.6)))
    shots.append(shoot(cam, carobs, "housing", os.path.join(RENDERS, "housing_FR_no_wheel.png"), housing_frame))
    shots.append(shoot_eye(cam, [o for o in carobs if o is not obs["Glass"]] + [yoke], os.path.join(RENDERS, "interior_driver.png")))
    # wireframe over flat grey (the exported meshes; the wheel stand-ins shaded, not wired: they are not exported)
    over = wire_copies(carobs)
    shots.append(shoot(cam, over + standins, "front3q", os.path.join(RENDERS, "wire.png"), frame))
    for c in over:
        drop(c)
    # in its own colours, and the same front 3/4 under four paints side by side
    repaint(obs, PALETTE["body"])
    shots.append(shoot(cam, allobs, "front3q", os.path.join(RENDERS, "front3q_colour.png"), frame))
    shots.append(shoot(cam, allobs, "rear3q", os.path.join(RENDERS, "rear3q_colour.png"), frame))
    parts = []
    for k, rgb in enumerate((PALETTE["body"], (215, 30, 38), (24, 52, 140), (18, 18, 20))):
        repaint(obs, rgb)
        parts.append(shoot(cam, allobs, "front3q", os.path.join(RENDERS, "_colour_%d.png" % k), frame, size=(800, 600)))
    shots.append(composite_row(parts, os.path.join(RENDERS, "colours.png")))
    for p in parts:
        os.remove(p)
    rep["renders"] = [os.path.relpath(p, HERE) for p in shots]
    rep["failed"] = [c["check"] for c in CHECKS if not c["ok"]]
    with open(os.path.join(EXPORT, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
    log("report written; failed checks:", rep["failed"])
    if rep["failed"]:
        print("\n!!! ORBIT CHECKS FAILED:\n  " + "\n  ".join(rep["failed"]), flush=True)
        sys.exit(1)
    log("DONE")


def points(info, m, roles):
    """The numbers for the BodyKits row (game frame)."""
    ws = wheels()
    rh = WHEEL_R + CLEAR
    t = info["tail"]
    ex = t["thrust"]["exit"]
    lo, hi = m["bounds"]["min"], m["bounds"]["max"]
    # the underglow / trail kit (CosmeticTiers.kitOf): the outline the road glow hugs = the waist crease M in plan; the
    # side strips just under the black sills between the housings, the nose and tail strips under the floor's ends; the
    # trails behind the rear wheels
    sill_x = float(X_M(0.0)) - 0.24
    reach = math.sqrt(rh ** 2 - (sill_x - WHEEL_X) ** 2)     # where a housing crosses the sill strips' line
    zz = np.linspace(ZN, 0.0, 400)
    mx = np.array([float(X_M(q)) for q in zz])
    half_x, front = float(max(float(X_M(q)) for q in np.linspace(ZN, ZT, 200))), lo[2]
    d = np.gradient(mx, zz)
    k45 = int(np.argmin(np.abs(np.abs(d) - 1.0)))
    corner = ((half_x - mx[k45]) + (zz[k45] - front)) / 2 / (1 - math.sqrt(0.5))
    x_e = lambda q: float(X_M(q)) - 0.56     # the floor's edge
    z_nose, z_tail = front + 0.75, ZT - 0.6
    glow = {"halfX": round(half_x, 2), "front": round(float(front), 2), "back": round(float(hi[2]), 2),
            "corner": round(float(corner), 2),
            "sillX": round(sill_x, 2), "sillY": 0.86, "endY": round(float(FLOOR_Y(z_nose)) - 0.06, 2),
            "noseW": round(2 * x_e(z_nose) - 0.3, 2), "tailW": round(2 * x_e(z_tail) - 0.3, 2), "tailZ": round(z_tail, 2),
            "sideZ0": round(WHEEL_Z["F"] + reach + 0.1, 2), "sideZ1": round(WHEEL_Z["R"] - reach - 0.1, 2),
            "trailX": WHEEL_X, "trailZ": round(WHEEL_Z["R"] + WHEEL_R + 0.3, 2),
            "_note": "the nose strip sits at front + 0.75 (KitCar), under the nose's black chin; the side strips stop 0.1 "
                     "short of the wheel housings"}
    wheel_rows = [{"corner": w["corner"], "at": [round(float(v), 4) for v in w["at"]], "radius": WHEEL_R, "flat": True,
                   "axis": [0, -1, 0], "steer": False, "tyre_width": round(2 * w["h"], 4),
                   "rim_face_y": round(w["low"], 4), "tyre_top_y": round(w["top"], 4)} for w in ws]
    wx = max(float(abs(w["at"][0])) + WHEEL_R for w in ws)
    lamps = {}
    for r in ("HeadLamp", "TailLamp"):   # the right head lamp; the tail bar is one piece right across
        co = roles[r].co[roles[r].co[:, 0] > 1e-6] if r == "HeadLamp" else roles[r].co
        lamps[r] = {"centre": [round(float(v), 3) for v in (co.min(0) + co.max(0)) / 2],
                    "size": [round(float(v), 3) for v in co.max(0) - co.min(0)]}
    return {
        "size_box": m["size"], "size_row": [round(max(m["size"][0], 2 * wx), 2), round(float(hi[1]), 2), m["size"][2]],
        "hover": True,
        "wheels": wheel_rows,
        "wheels_note": "the game's own wheel (Visuals.Kit.wheel, scaled about its axle to `radius`) lying flat: `at` = the "
                       "tyre's middle, axis (0, -1, 0) = the wheel frame's +X (its outer face, the rim) straight down, no "
                       "tilt; front tyres TW 0.9 x %.4f wide, rear TWR 1.1 x %.4f, as Kit.wheel builds them; keep them "
                       "fixed to the body (no suspension travel): %.2f over each tyre to its housing, %.2f round it"
                       % (WHEEL_S, WHEEL_S, CLEAR, CLEAR),
        "jets_FL_FR_RL_RR": [[round(float(v), 4) for v in w["at"]] for w in ws], "jets_direction": [0, -1, 0],
        "glow": glow, "lamps_right_piece": lamps,
        "wing": {"at": m["wing"]["at"], "normal": m["wing"]["normal"], "width": m["wing"]["width"]},
        "plate": {"at": m["plate"]["centre"], "normal": m["plate"]["normal"], "size": m["plate"]["size"]},
        "palette": {"body": list(PALETTE["body"]), "accent": list(PALETTE["accent"]), "interior": list(PALETTE["interior"]),
                    "trim": list(PALETTE["trim"]), "glass": [24, 26, 30], "glass_transparency": 0.4},
        "accent": list(PALETTE["accent"]), "trim": list(PALETTE["trim"]),
        "thrusters": [[round(-float(ex[0]), 3), round(float(ex[1]), 3), round(float(ex[2]), 3)],
                      [round(float(ex[0]), 3), round(float(ex[1]), 3), round(float(ex[2]), 3)]],
        "thruster_out": [round(float(v), 3) for v in t["thrust"]["normal"]], "thruster_radius": THRUST["r"],
        "eye": list(EYE), "eyePassenger": [-EYE[0], EYE[1], EYE[2]],
        "hit": [round(max(abs(lo[0]), abs(hi[0]), wx), 2), round(max(abs(lo[2]), abs(hi[2])), 2)],
        "hit_note": "half width over the flat wheels' treads (the body alone: %.2f)" % max(abs(lo[0]), abs(hi[0])),
        "yoke": {"hub": list(YOKE["at"]), "tilt_deg": YOKE["tilt"], "column_from": list(COLUMN[0]), "column_to": list(COLUMN[1]),
                 "clear_disc": [YOKE["disc"], YOKE["depth"]]},
        "head_lamp_right": {"at": [round(float(v), 3) for v in info["head"]["at"]], "normal": [round(float(v), 3) for v in info["head"]["normal"]]},
        "tail_light_bar_y": TAIL_BAR_Y,
        "plate_recess": {"at": [round(float(v), 3) for v in t["plate"]["at"]], "normal": [round(float(v), 3) for v in t["plate"]["normal"]]},
    }


if __name__ == "__main__":
    main()
