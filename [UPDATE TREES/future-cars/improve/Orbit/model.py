"""Orbit, the hover coupe of Tesla Roadster Chase, modelled by code (Blender 5.2, headless; improve\\BRIEF_COMMON.md and,
for round 6, improve\\BRIEF_Round6_modern.md).

  "D:\\Program Files\\Steam\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python model.py -- [--quick] [--round N]

Every mesh is built straight in the GAME'S frame: Roblox studs, +Y up, the nose toward -Z, +X = the car's right, the road
at y = 0 (Blender keeps the numbers as they are; both frames are right-handed, so nothing is turned or mirrored at export).
Writes export\\<Role>.obj (the upload form tools\\kit_upload.lua reads: "# center" / "# size", one v + vn per corner vertex,
positions about the mesh's box centre) + export\\report.json and the renders in renders\\; --round N also keeps
renders\\rounds\\front3q_r<N>.png, side_r<N>.png, low_side_r<N>.png, silhouette_side_r<N>.png and front3q_colour_r<N>.png.
The checks fail loudly (exit code 1) after the report is written.
--quick: build and render renders\\wip_*.png only (front3q, side, low side, top, rear3q, front, below and the side
silhouette; no checks, no export); --colour paints them Orbit Yellow, --wire adds a wireframe still.
--vis: build and measure the flat wheels' visibility only (VIS_CAMERAS: the treads, and round 8's rims); --tilt F,R and
--lip F,R try other tilts / pod lips; --checks: the measurements and checks only (no export, no stills).
Round 6 (the user: "make sure models look like modern futuristic cars"): one volume and one line from the nose to the
Kamm tail, one pillarless glass canopy, the flat wheels (the game's own wheels lying flat: stand-ins in the renders, never
exported) in round nacelles at the corners. Round 7 (the user: "Show flat tyres"): the wheels out to x +-2.45 under caps,
their outer halves open from the road up, a violet line along each cap's lower edge. Round 8 (the user: "Tilt wheels
first"): every wheel tilted 37 degrees outward by the row's own rule (BodyKits.flatFrame), its white six-bar rim and the
tyre's lettered sidewall facing the side and the 3/4 views; each turns in a cylinder round its tilted axle under a
turbine pod, a lit violet line along the pod's lip over the rim. DESIGN.md holds the plan.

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


# ---------------------------------------------------------------- the game's fixed numbers: seats, eye, yoke, flat wheels

# the cabin (the game's seats: hips x +-1.30, z 0.60, cushion top 0.88, head top 3.83, recline 18 degrees)
SEAT_X, HIP_Y, HIP_Z, RECLINE = 1.30, 1.30, 0.60, math.radians(18)
FLOOR_IN, WALL_X, CABIN_Z = 0.89, 2.48, (-3.15, 2.45)
EYE = (-1.30, 3.50, 1.10)
YOKE = dict(at=(-1.30, 2.60, -0.36), tilt=20.0, disc=0.92, depth=0.55)
HIP_Z_GAME = 0.75   # where the game's pose puts the hip joint (DriverPose.HIP, Visuals SEAT.hipZ): checked too

# The hover units (round 4, the user: "remember each car even floating ones need to have the same tieres"): the GAME'S OWN WHEEL
# (Visuals.Kit.wheel: the Roadster's six-bar wheel and tyre, scaled about its axle to the row's radius; the shop's RIMS items repaint
# it) lying flat, its axle vertical, its rim face (the wheel frame's +X, the outer face) DOWN toward the road. Never modelled or
# exported here: drawn in the renders by a stand-in (wheel_standin). Visuals.lua: the tyre is 2.6 across (RW 1.3) and TW 0.9 wide at
# the front, TWR 1.1 at the rear, the rim pieces on its outer face; KitCar scales every piece by radius / 1.3.
# Round 6: the wheels sat in closed round turbine nacelles (x +-2.10), seen only from below. Round 7 (the user: "Show flat
# tyres"): out to x +-2.45, each under a cap whose underside is CLEAR over the tyre; below the cap the wheel's outer half is
# open from the road up, so the tread is seen from the side and the 3/4 views; the tyre stands 0.32 out of the waist.
# Round 8 (the user: "Tilt wheels first"): each wheel TILTED OUTWARD by the row's `tilt` (BodyKits.flatFrame: the knuckle at
# `at` turned about the car's Z axis by side * (tilt - 90 deg), side = the sign of at.X; the rim's outer face, the wheel
# frame's +X, looks `tilt` degrees outward from straight down, left and right mirrored), so its white six-bar rim and the
# tyre's lettered sidewall face the side and the 3/4 views. The wheel's outboard edge rises and its inboard edge drops: the
# highest point of the tyre is its back's outboard edge, the lowest its rim face's inboard edge. Each wheel turns in a
# housing round its tilted axle (a cylinder CLEAR wider than the tyre, open along the axle down and out to the road) under a
# turbine pod (POD): a shroud round the axle over the tyre's back and upper tread, its lip just above the rim face.
WHEEL_R = 1.25                     # the radius
WHEEL_S = WHEEL_R / 1.30           # the scale Kit.wheel puts on the whole wheel, tyre width too
WHEEL_TW = dict(F=0.90, R=1.10)    # tyre widths before that scale (TW, TWR): the flat wheel's height = width x WHEEL_S
WHEEL_X = 2.45                     # the centres' x
WHEEL_Z = dict(F=-4.95, R=4.60)
TILT = dict(F=37.0, R=37.0)        # degrees outward from straight down (the row's `tilt`; round 7: 0)
WHEEL_LOW = 0.55                   # the wheels' lowest point over the road (the bounding cylinder's lowest corner)
CLEAR = 0.15                       # the housing's clearance round each wheel and over it
CLEAR_MIN = 0.12                   # the least clearance the check accepts
HOUSING_N = 20                     # sides of a housing's round wall (its flats 0.017 inside the circle: 0.133 of clearance)


def wheel_drop(fr):
    """How far a tilted wheel reaches under (and over) its middle: half its width x cos(tilt) + its radius x sin(tilt)."""
    t = math.radians(TILT[fr])
    return WHEEL_TW[fr] * WHEEL_S / 2 * math.cos(t) + WHEEL_R * math.sin(t)


# the tyres' middles (`at`.Y): the lowest point WHEEL_LOW over the road (front 1.6215, rear 1.7002 at 35 degrees)
WHEEL_Y = {fr: round(WHEEL_LOW + wheel_drop(fr) + 5e-5, 4) for fr in ("F", "R")}


def wheel_axes(sx, tilt_deg):
    """(U, V, A) of a flat wheel by BodyKits.flatFrame (the knuckle turned about the car's Z by side * (tilt - 90 deg)):
    A = the rim's outer face (the wheel frame's +X: a right wheel's knuckle +X, a left wheel's knuckle -X, Visuals turning
    the left tyre half round) = (side sin t, -cos t, 0); V = the car's Z; U = (cos t, side sin t, 0) in the wheel's plane
    (U x V = A)."""
    t = math.radians(tilt_deg)
    A = np.array((sx * math.sin(t), -math.cos(t), 0.0))
    V = np.array((0.0, 0.0, 1.0))
    U = np.array((math.cos(t), sx * math.sin(t), 0.0))
    return U, V, A


# the turbine pods (round 8): a shroud round each tilted axle, in the wheel's frame (r from the axle, a along A from the
# wheel's middle): its top SKIN_C over the housing's ceiling (CLEAR over the tyre's back), domed toward the axle by DOME; its
# side SKIN_O round the housing's wall (radius WHEEL_R + CLEAR), a CROWN rounding the two; the paint down to LIP - BAND, then
# a dark band down to the lip at a = LIP (above the rim face's level: the pod never hides the rim from a camera facing it);
# only the outboard ARC degrees each side of the wheel's outboard-up direction (the rest lies inside the body)
POD = dict(skin_c=0.09, skin_o=0.12, crown=0.20, dome=0.10, lip=dict(F=0.12, R=0.18), band=0.18, arc=120.0, n=28)

# ---------------------------------------------------------------- round 6: a one-volume future hover coupe (DESIGN.md)

ZN, ZT = -6.85, 6.95               # the nose's leading edge, the Kamm edge
ZWS, ZCS, ZCT = -4.40, 1.20, 4.40  # the canopy: its front tip on the centre line (ON the one curve: no cowl step), where its
                                   # sides start to taper, its rear point
CANOPY_A, CANOPY_X = 0.90, 2.95    # the canopy's base line z = ZWS + CANOPY_A (x / CANOPY_X)^2; its sides run on the shoulder
                                   # crease (0.003 inside it: the glass comes right down to the crease)
DECK_X = 2.24                      # the tail deck's half width: the wing pad, 4.48
STEP = 0.04                        # the dark nacelle walls sit this far inside the paint's edge over them
WING_Z = 5.66                      # the wing's middle on the tail deck
LEANT, WARPLT = 0.30, 1.0          # the Kamm face leans in toward its foot (set-back per stud of height), over its last WARPLT
Z_BLADE = 4.60                     # from here back the tail deck's side walls are dark: the deck reads as one aero blade
                                   # (the wing pad) standing over the haunches, the Kamm face under it dark
DW = pchip([ZN, 4.3, 5.0, ZT], [0.08, 0.08, -0.06, -0.06])   # how far the flank steps out under the shoulder crease (at
                                   # the tail deck its dark side wall leans in under the deck's edge: the deck overhangs it
                                   # like a blade over the haunches, and the wing's endplates hang beside it)
BULGE = pchip([ZN, -6.0, -4.95, -3.6, 3.4, 4.4, 5.6, 6.4, ZT], [0.06, 0.12, 0.13, 0.10, 0.12, 0.17, 0.18, 0.21, 0.16])   # how full it
                                   # is between there and the lower crease (rounder over the wheels; round 7: the rear
                                   # haunches crowned, with a crisp crest line (HAUNCH_LINE), they read as flat slabs in
                                   # Roblox's sun; round 8: the tail's corners behind the rear pods rounder still)
HAUNCH_LINE = None                 # (round 7: the rear haunches' crest P was a crisp line over z 3.5 .. 6.6; round 8: the
                                   # rear pods are the haunches' crowned tops, the line is gone)

# the one-line silhouette: the top on the centre line, nose to Kamm edge, one curve; the canopy starts ON it (ZWS) and the
# roof's peak (4.36 at z -0.40) stands ahead of the car's middle; the fastback runs on over the wing pad to the Kamm edge
# (round 7: the crown 0.10 higher over the heads: Roblox's seated avatar had only 0.064 of glass over it)
Y_TOP = pchip([ZN, -6.75, -6.60, -6.40, -6.00, -5.40, -4.80, ZWS, -3.60, -2.80, -2.00, -1.20, -0.40, 0.40, 1.20, 2.00,
               2.80, 3.60, 4.30, 5.00, 5.70, 6.40, ZT],
              [1.85, 2.10, 2.30, 2.46, 2.62, 2.74, 2.82, 2.90, 3.14, 3.48, 3.86, 4.16, 4.36, 4.34, 4.28, 4.10,
               3.82, 3.53, 3.28, 3.08, 2.99, 2.92, 2.86])
# the shoulder crease (the bonnet's edge, the canopy's edge along the cabin, the tail deck's edge): half width and height
X_S_BASE = pchip([ZN, -6.70, -6.45, -6.00, -5.40, -4.80, ZWS, -3.60, -2.60, -1.00, 0.50, 1.50, 2.50, 3.50, 4.30, 5.00, ZT],
                 [1.40, 1.85, 2.14, 2.40, 2.56, 2.66, 2.74, 2.82, 2.88, 2.90, 2.90, 2.86, 2.75, 2.56, 2.38, DECK_X, DECK_X])
Y_S_LINE = pchip([ZN, -6.70, -6.50, -6.20, -5.40, -4.80, ZWS, -3.60, -2.60, -1.00, 0.50, 1.50, 2.50, 3.50, 4.30, 5.00],
                 [1.72, 1.94, 2.12, 2.30, 2.50, 2.56, 2.60, 2.62, 2.64, 2.67, 2.70, 2.73, 2.78, 2.86, 2.93, 2.98])
# the top arc (centre line to shoulder) as a superellipse: low exponent = domed, high = flat with round shoulders
# (over the seats 5.5: the canopy stands full over the occupants' heads; over the tail deck flat: the wing pad)
ARC_P = pchip([ZN, -5.00, ZWS, -3.40, -1.20, 1.50, 3.00, 4.30, 5.00, ZT], [2.0, 2.2, 2.6, 3.6, 5.5, 5.5, 4.2, 3.6, 9.0, 12.0])
ARC_U = (0.20, 0.40, 0.58, 0.72, 0.84, 0.93, 0.98)
# how far the flank drops under the shoulder crease before it swells
H_W = pchip([ZN, -6.0, ZWS, -3.0, 3.0, 4.6, 5.2, ZT], [0.10, 0.15, 0.22, 0.25, 0.25, 0.28, 0.32, 0.30])
# the lower crease (paint over the dark undertray): its half width between the nacelles (their circles are added in plan
# by a smooth max) and its height: low along the sills, up over each nacelle (its arch), up again at the tail over the
# diffuser
X_F_BASE = pchip([ZN, -6.70, -6.40, -6.00, -5.00, -4.00, -2.00, 0.00, 1.50, 2.60, 3.60, 4.50, 5.30, 6.20, ZT],
                 [1.45, 1.95, 2.30, 2.66, 3.05, 3.25, 3.36, 3.38, 3.36, 3.28, 3.14, 3.06, 3.02, 2.96, 2.90])
YF_LINE = pchip([ZN, -6.55, -6.30, 5.50, 6.30, ZT], [1.25, 1.40, 1.55, 1.55, 1.82, 1.88])
FLOOR = pchip([ZN, -6.55, -6.20, 6.20, 6.60, ZT], [1.00, 0.90, 0.86, 0.86, 0.92, 1.02])
# the canopy's shelf: the dark floor under the glass where there is no cabin (the dash top cut level with the door tops,
# the space behind the seats); always 0.08 or more under the canopy's edge
SHELF_TAB = pchip([ZWS, -3.15, -2.90, 2.45, 3.30, 4.00, ZCT], [2.40, 2.50, 2.52, 2.52, 2.85, 3.05, 3.18])
# the nacelles round the flat wheels (radii about the wheel's axis): the lower crease = the nacelle's top edge (f), the dark
# wall under it (sh) and its foot (e); the arch: the lower crease's height over each one
NAC = dict(r_f=1.12, r_sh=1.08, r_e=1.06, lip=0.18, flat=1.45, ends=2.15, blend=(1.15, 1.50))
# (round 7: the caps' plan round each wheel 1.12 out from its axis (3.57); the paint ends LIP over each cap's underside,
# flat over the opening (+-1.45), its ends easing down to the sill line by +-2.15; round 8: the lower crease rises only to
# the pod's paint edge where the pod's ends meet the body (pod_edge_y), the pod's own band carrying the line over the wheel)


def pod_edge_y(fr):
    """The pod's paint edge (its band's top, a = LIP - BAND) at the pod's front and rear ends (beside the axle): where the
    body's lower crease meets it."""
    t = math.radians(TILT[fr])
    return WHEEL_Y[fr] - (POD["lip"][fr] - POD["band"]) * math.cos(t)
# the head-lamp blade, the nose slot, the tail blade, the plate, the diffuser, the BOOST outlets, the sill lines
NOSE_BLADE = dict(y=1.62, h=0.10, d=0.05)
NOSE_SLOT = dict(y=1.40, hw=0.95, hh=0.04, d=0.15)
TAIL_BLADE = dict(y=2.76, h=0.08, d=0.04, wrap=0.40)
PLATE = dict(y=2.30, hw=0.84, hh=0.29)        # the plate recess on the Kamm face (1.68 x 0.58: the plate is 1.5 x 0.44)
DIFFUSER = dict(hw=1.95, y0=0.60, y1=1.72, r=0.12, d=0.40, fins=(0.35, 1.30), fin_t=0.035)
THRUST = dict(x=0.82, y=1.36, r=0.19, depth=0.50)
SILL_LINE = dict(y=1.24, h=0.06, d=0.03)


def smax(a, b, k=0.20):
    """A smooth maximum (blends two plan outlines without a kink)."""
    return 0.5 * (a + b + math.sqrt((a - b) ** 2 + k * k))


def circ_x(r, dz):
    """x of a nacelle's circle of radius r at dz from its centre; past its tips falling steeply (continuous, so a blend with
    the waist has no step there)."""
    return WHEEL_X + math.sqrt(r * r - dz * dz) if abs(dz) < r else WHEEL_X - 8.0 * (abs(dz) - r)


def nac_x(base, r, dzf, dzr):
    """The plan line `base` joined with the front and rear nacelles' circles of radius r: a smooth max whose blend widens
    toward the car's ends (the nose's corners in front of the front nacelles, the tail's behind the rear ones), so the
    nacelles flow into the nose and the tail without a fold."""
    kf = 0.20 + 0.40 * min(max((-dzf - 0.9) / 0.5, 0.0), 1.0)
    kr = 0.20 + 0.40 * min(max((dzr - 0.9) / 0.5, 0.0), 1.0)
    return smax(smax(base, circ_x(r, dzf), kf), circ_x(r, dzr), kr)


def nac_weight(z):
    """(front, rear) nacelle weights: 1 over a nacelle's middle, fading to 0 where its circle meets the waist."""
    out = []
    for c in (WHEEL_Z["F"], WHEEL_Z["R"]):
        d = abs(z - c)
        t = min(max((NAC["blend"][1] - d) / (NAC["blend"][1] - NAC["blend"][0]), 0.0), 1.0)
        out.append(t * t * (3 - 2 * t))
    return out


def lerp2(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


IX_S, IX_W, IX_P, IX_F, IX_F2, IX_U, IX_E, IX_B = 8, 9, 10, 11, 12, 13, 14, 15   # point indices in a section


def y_shoulder(z):
    return min(float(Y_S_LINE(min(z, 5.0))), float(Y_TOP(z)) - 0.02)


def x_shoulder(z):
    return float(X_S_BASE(z))


def shelf(z):
    return min(float(SHELF_TAB(z)), y_shoulder(z) - 0.08)


def section(z):
    """The right half of the body's section at z, from the top on the centre line round to the floor's middle: T0, the top
    arc (7), S (the shoulder crease), W (the flank's top, just out and down from it), P (the flank's fullest point, soft),
    F (the lower crease: paint over the dark undertray; a nacelle's top edge over each nacelle), F2 (the dark wall's top,
    STEP inside F), U, E (the floor's edge), B (the floor's middle). Returns (points, (front weight, rear weight))."""
    wf, wr = nac_weight(z)
    dzf, dzr = z - WHEEL_Z["F"], z - WHEEL_Z["R"]
    yt = float(Y_TOP(z))
    xs, ys = x_shoulder(z), y_shoulder(z)
    p = float(ARC_P(z))
    arc = [(xs * u, yt - (yt - ys) * u ** p) for u in ARC_U]
    W = (xs + float(DW(z)), ys - float(H_W(z)))
    yb = float(YF_LINE(z))

    def aw(d):   # each arch: flat over its wheel's opening, its ends easing into the sill line
        t = min(max((NAC["ends"] - abs(d)) / (NAC["ends"] - NAC["flat"]), 0.0), 1.0)
        return t * t * (3 - 2 * t)
    y_arch = max(yb, yb + (pod_edge_y("F") - yb) * aw(dzf), yb + (pod_edge_y("R") - yb) * aw(dzr))
    yf = min(y_arch, W[1] - 0.12)
    xb = float(X_F_BASE(z))
    F = (nac_x(xb, NAC["r_f"], dzf, dzr), yf)
    # the flank's fullest point: past the line W -> F by BULGE, square to it (outward); it follows a softer plan line
    # than the crease (a wider blend where a nacelle's circle leaves the waist), so the fender has no fold there
    Fs = (smax(smax(xb, circ_x(NAC["r_f"], dzf), 0.60), circ_x(NAC["r_f"], dzr), 0.60) - 0.15, yf)
    Fs = (min(Fs[0], F[0]), yf)
    mid = lerp2(W, Fs, 0.55)
    dx, dy = Fs[0] - W[0], Fs[1] - W[1]
    ln = math.hypot(dx, dy)
    bu = float(BULGE(z))
    P = (mid[0] - dy / ln * bu, mid[1] + dx / ln * bu)
    yfl = float(FLOOR(z))
    F2 = (nac_x(xb - STEP, NAC["r_sh"], dzf, dzr), yf - 0.04)
    U = (nac_x(xb - 0.22, NAC["r_sh"], dzf, dzr), yfl + 0.40 * (F2[1] - yfl))
    E = (nac_x(xb - 0.40, NAC["r_e"], dzf, dzr), yfl)
    pts = [(0.0, yt)] + arc + [(xs, ys), W, P, F, F2, U, E, (0.0, yfl)]
    return pts, (wf, wr)


def warp(y, z):
    """The Kamm face leans in toward its foot (the lean fading over WARPLT from the tail, so the stations stay in order)."""
    if z > ZT - WARPLT:
        z = z - LEANT * (float(Y_TOP(ZT)) - y) * (1 - (ZT - z) / WARPLT) ** 2
    return z


def stations():
    zs = [ZN, -6.80, -6.74, -6.67, -6.60, -6.55, -6.50, -6.45, -6.39, -6.32, -6.24, -6.12]   # the nose's rounding and its
                                                             # corners (dense where the front nacelles' circles leave it)
    zs += list(np.linspace(-6.0, -3.30, 10))                 # the front wheels' caps
    zs += [ZWS + d for d in (0.003, 0.03, 0.10, 0.22, 0.40, 0.62, 0.90)]   # the canopy's rounded front
    zs += list(np.linspace(-3.0, 1.20, 6))                   # the cabin
    zs += list(np.linspace(1.20, 2.90, 4))
    zs += list(np.linspace(2.90, 6.25, 18))                  # the rear wheels' caps and haunches, the canopy's taper
    zs += [ZCT - d for d in (0.25, 0.12, 0.05, 0.015, 0.003)]  # the canopy's point
    zs += list(np.linspace(6.25, ZT, 4))                     # the tail
    zs += [WHEEL_Z["F"], WHEEL_Z["R"], ZWS, ZCS, ZCT, WING_Z, CABIN_Z[0], CABIN_Z[1]]
    return np.unique(np.round(zs, 4))


def seg_mat(j, z):
    """The material of a section's segment j (point j -> j + 1) at z: the arc and the flank in paint; from the lower
    crease down (the nacelle wall / sill step, the undercut, the floor) dark; the tail deck's side walls dark."""
    if j == IX_S and z > Z_BLADE:
        return T_
    return P_ if j < IX_F else T_


def fuselage_half():
    """The closed right half (x >= 0) of the body before any cut: a loft of `section` along the car, its nose face split
    at the lower crease (paint above, trim below), its Kamm face dark, and the x = 0 cap. Returns (Part, info)."""
    zs = stations()
    secs, wts = zip(*[section(float(z)) for z in zs])
    S, R = len(zs), len(secs[0])
    V = np.zeros((S, R, 3))
    for i, z in enumerate(zs):
        for j, (x, y) in enumerate(secs[i]):
            V[i, j] = (x, y, warp(y, float(z)))
    V[:, 0, 0] = V[:, R - 1, 0] = 0.0
    vid = np.arange(S * R).reshape(S, R)
    verts = list(V.reshape(-1, 3))
    faces, mats, sharp = [], [], []
    for i in range(S - 1):
        for j in range(R - 1):
            faces.append((vid[i, j], vid[i + 1, j], vid[i + 1, j + 1], vid[i, j + 1]))
            mats.append(seg_mat(j, 0.5 * (zs[i] + zs[i + 1])))
    for i in range(S - 1):
        sharp += [(vid[i, j], vid[i + 1, j]) for j in (IX_S, IX_F, IX_F2, IX_E)]   # the two feature lines and the floor's edge
        if HAUNCH_LINE and HAUNCH_LINE[0] <= 0.5 * (zs[i] + zs[i + 1]) <= HAUNCH_LINE[1]:
            sharp.append((vid[i, IX_P], vid[i + 1, IX_P]))                         # the rear haunch's crest
    nF = len(verts); verts.append(np.array((0.0, V[0, IX_F, 1], V[0, IX_F, 2])))
    tF = len(verts); verts.append(np.array((0.0, V[-1, IX_F, 1], V[-1, IX_F, 2])))
    verts = np.array(verts)
    caps = []
    for loop, m in (([vid[0, j] for j in range(IX_F + 1)] + [nF], P_), ([nF] + [vid[0, j] for j in range(IX_F, R)], T_),
                    ([vid[-1, j] for j in range(IX_F + 1)] + [tF], T_), ([tF] + [vid[-1, j] for j in range(IX_F, R)], T_),
                    ([vid[i, 0] for i in range(S)] + [tF] + [vid[i, R - 1] for i in range(S - 1, -1, -1)] + [nF], C_)):
        caps.append((cap_polygon(verts, loop), m))
    sharp += [(vid[0, j], vid[0, j + 1]) for j in range(R - 1)] + [(vid[-1, j], vid[-1, j + 1]) for j in range(R - 1)]
    tv, src = tri_split(verts, np.array(faces))
    allv = np.vstack([tv] + [c for c, _ in caps])
    mi = np.r_[np.array(mats)[src], np.concatenate([np.full(len(c), m) for c, m in caps])]
    part = outward(weld(Part(verts, allv, mi, sharp), 1e-7))
    return part, dict(stations=zs, V=V)


# ---------------------------------------------------------------- the canopy: one dark glass teardrop, no pillars

def canopy_x(z):
    """The canopy's edge (half width) at z: its rounded front, straight sides wrapping the shoulder crease, the tapered
    point; 0 outside it."""
    if z <= ZWS or z >= ZCT:
        return 0.0
    edge = min(CANOPY_X, x_shoulder(z) - 0.003)
    x = edge
    if z < ZWS + CANOPY_A:
        x = min(x, CANOPY_X * math.sqrt((z - ZWS) / CANOPY_A))
    if z > ZCS:
        t = (z - ZCS) / (ZCT - ZCS)
        x = min(x, edge * max(1 - t ** 2.5, 0.0) ** (1 / 2.5))
    return x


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


def canopy_stations(zs):
    return [float(z) for z in zs if canopy_x(float(z)) > 1e-4]


def canopy_cutter(zs):
    """What the canopy opens: inside its outline, everything over the shelf (the cabin's headroom; the dash top and the
    space behind the seats become the dark shelf under the glass). Crosses the centre line, so it meets the half body."""
    rings = []
    for z in canopy_stations(zs):
        xc, ysh = canopy_x(z), shelf(z)
        rings.append([(-0.5, ysh, z), (xc, ysh, z), (xc, 9.0, z), (-0.5, 9.0, z)])
    return loft_closed(rings, [T_, T_, T_, T_], (T_, T_))


GLASS_U = (0.0, 0.30, 0.58, 0.72, 0.84, 0.93, 1.0)   # the glass's columns: fractions of the canopy's half width


def glass_half(zs):
    """The canopy's glass, right half: at each station the body's own section line (the top arc up to the shoulder) from
    the centre line to the canopy's edge, sampled at the fractions GLASS_U of the edge's x (in the cabin most of them fall
    on the section's own arc points, over the heads all of them); one sheet whose edges lie on the body's cut. Faces turned
    out (away from the cabin)."""
    rows = []
    for z in canopy_stations(zs):
        pts, _ = section(z)
        poly = np.array(pts[:IX_S + 1])
        xc = canopy_x(z)
        rows.append([(f * xc, float(np.interp(f * xc, poly[:, 0], poly[:, 1])), 0.0) for f in GLASS_U])
        rows[-1] = [(x, y, warp(y, z)) for x, y, _ in rows[-1]]
    co = np.array(rows).reshape(-1, 3)
    co[np.abs(co[:, 0]) < 1e-9, 0] = 0.0
    grid = np.arange(len(co)).reshape(len(rows), len(GLASS_U))
    tv, _ = tri_split(co, quads_to_tris(grid))
    p = weld(Part(co, tv, G_), 1e-6)
    return orient_by(p, lambda c: np.array((0.0, 2.2, c[2])))


# ---------------------------------------------------------------- the flat wheels in their housings (round 4; tilted round 8)

def wheels(tilt=None, x=None, y=None, z=None):
    """The four flat wheels (FL FR RL RR) posed by BodyKits.flatFrame: `at` (the tyre's middle), the wheel's frame (U, V, A:
    A = the rim's outer face, V = the car's Z), half the scaled tyre width (h), and its bounding cylinder's highest point
    (the back's outboard edge) and lowest point (the rim face's inboard edge). tilt / x / y / z replace TILT / WHEEL_X /
    WHEEL_Y / WHEEL_Z (old_vs_new draws round 7's wheels)."""
    tilt, y, z = tilt or TILT, y or WHEEL_Y, z or WHEEL_Z
    x = WHEEL_X if x is None else x
    out = []
    for corner in ("FL", "FR", "RL", "RR"):
        fr = corner[0]
        sx = -1.0 if corner[1] == "L" else 1.0
        h = WHEEL_TW[fr] * WHEEL_S / 2
        U, V, A = wheel_axes(sx, tilt[fr])
        t = math.radians(tilt[fr])
        dy = h * math.cos(t) + WHEEL_R * math.sin(t)
        c = np.array((sx * x, y[fr], z[fr]))
        out.append(dict(corner=corner, fr=fr, side=sx, at=c, h=h, U=U, V=V, A=A, tilt=tilt[fr],
                        top=float(c[1] + dy), low=float(c[1] - dy), front=fr == "F"))
    return out


def to_wheel(w, p):
    """Points p (n x 3) in wheel w's frame: (u, v, a) along its U, V, A from its middle."""
    q = np.asarray(p, float) - w["at"]
    return q @ w["U"], q @ w["V"], q @ w["A"]


def wheel_housing(w):
    """The cut round the tilted wheel w (a right-side one): a HOUSING_N-sided cylinder round its axle, radius WHEEL_R +
    CLEAR, from CLEAR over the tyre's back (the housing's ceiling) along the axle down and out past the rim face and through
    the road. The wheel turns in it with CLEAR all round (the whole solid it sweeps as it spins); its wall and ceiling are
    the dark liner; it lies open along the rim's own direction, so the rim face looks out of it."""
    rh = WHEEL_R + CLEAR
    poly = [(rh * math.cos(a), rh * math.sin(a)) for a in np.linspace(0, 2 * math.pi, HOUSING_N, endpoint=False)]
    return prism3(poly, w["at"], w["U"], w["V"], w["A"], -w["h"] - CLEAR, 6.0, T_)


def lathe_arc(profile, n, mats, centre, axes, a0, a1, cap_mat, sharp_rows=()):
    """A closed solid of revolution over the angles a0 .. a1 only (radians, from axes' first column toward its second,
    about its third): the closed outline `profile` [(r, h)] (r >= 0; points with r = 0 on the axis) swept in n steps, its
    two ends capped (cap_mat); mats = the material of each outline segment (the one closing it along the axis has none).
    Oriented outward."""
    profile = np.asarray(profile, float)
    m = len(profile)
    ang = np.linspace(a0, a1, n + 1)
    co, rings = [], []
    for r, h in profile:
        if r < 1e-6:
            rings.append([len(co)] * (n + 1)); co.append((0.0, 0.0, h))
        else:
            rings.append(list(range(len(co), len(co) + n + 1)))
            co += [(r * math.cos(a), r * math.sin(a), h) for a in ang]
    co = np.array(co)
    quads, qm = [], []
    for k in range(m):
        k1 = (k + 1) % m
        if profile[k][0] < 1e-6 and profile[k1][0] < 1e-6:
            continue
        for j in range(n):
            quads.append((rings[k][j], rings[k][j + 1], rings[k1][j + 1], rings[k1][j]))
            qm.append(mats[k])
    tv, src = tri_split(co, np.array(quads))
    mi = np.asarray(qm)[src]
    caps = [cap_polygon(co, [rings[k][j] for k in range(m)]) for j in (0, n)]
    sharp = [(rings[k][j], rings[k][j + 1]) for k in sharp_rows for j in range(n) if profile[k][0] > 1e-6]
    co = co @ np.asarray(axes, float).T + np.asarray(centre, float)
    part = Part(co, np.vstack([tv] + caps), np.r_[mi, np.full(sum(len(c) for c in caps), cap_mat)], sharp)
    return outward(weld(part, 1e-7))


def pod_profile(w):
    """The pod's section in the wheel's frame [(r, a)], a closed outline: from the axle over the dome to the crown, down
    the side to the paint's edge (LIP - BAND), the dark band to the lip (LIP), in under it to just inside the housing's
    wall and up it to just under the housing's ceiling (both inside the housing's cut: removed), back to the axle. And the
    material of each segment."""
    h, fr = w["h"], w["fr"]
    rh = WHEEL_R + CLEAR
    ceil = -h - CLEAR
    top = ceil - POD["skin_c"]
    ro = rh + POD["skin_o"]
    cr, lip = POD["crown"], POD["lip"][fr]
    rd = ro - cr
    prof = [(0.0, top - POD["dome"])]
    for k in range(1, 7):
        r = rd * k / 7
        prof.append((r, top - POD["dome"] * (1 - (r / rd) ** 2)))
    prof.append((rd, top))
    for a in (30.0, 60.0):
        a = math.radians(a)
        prof.append((rd + cr * math.sin(a), top + cr - cr * math.cos(a)))
    prof.append((ro, top + cr))
    prof += [(ro, lip - POD["band"]), (ro, lip), (rh - 0.05, lip), (rh - 0.05, ceil + 0.03), (0.0, ceil + 0.03)]
    mats = [P_] * 11 + [T_] * 4
    return prof, mats


POD_EDGE_ROWS = (11, 12)   # the profile's paint edge and the band's lower edge (hard)


def mark_seams(part, others, tol=2e-4):
    """Hard edges where faces lying on the surfaces of `others` (the pods just joined on) meet the rest: the union's seam
    reads as one crisp valley, not a smear of shading along its zigzag."""
    t = bvh(join_parts(others))
    cen = part.co[part.tv].mean(1)
    on = np.array([t.find_nearest(Vector(c))[3] < tol for c in cen])
    e = np.sort(np.vstack([part.tv[:, [0, 1]], part.tv[:, [1, 2]], part.tv[:, [2, 0]]]), 1)
    f = np.tile(np.arange(len(part.tv)), 3)
    order = np.lexsort((e[:, 1], e[:, 0]))
    e, f = e[order], f[order]
    pair = np.flatnonzero(np.all(e[1:] == e[:-1], axis=1))
    seam = np.array([e[i] for i in pair if on[f[i]] != on[f[i + 1]]]).reshape(-1, 2)
    log("pod seams", len(seam), "edges;", int(on.sum()), "faces on the pods")
    return Part(part.co, part.tv, part.mi, np.vstack([part.sharp, seam]) if len(seam) else part.sharp)


def pod(w):
    """The turbine pod over the tilted wheel w (a right-side one): pod_profile swept round the axle over the outboard ARC
    degrees each side of the wheel's outboard-up direction; its two ends lie inside the body."""
    prof, mats = pod_profile(w)
    a = math.radians(POD["arc"])
    Uo, Vo = w["side"] * w["U"], w["side"] * w["V"]
    return lathe_arc(prof, POD["n"], mats, w["at"], np.c_[Uo, Vo, w["A"]], -a, a, T_, sharp_rows=POD_EDGE_ROWS)


def pod_lip(w, phis):
    """Points on the pod's lip (its band's lower edge) at the angles phis (radians from the outboard-up direction), and the
    outward directions there (away from the axle)."""
    ro = WHEEL_R + CLEAR + POD["skin_o"]
    Uo, Vo = w["side"] * w["U"], w["side"] * w["V"]
    d = np.array([math.cos(p) * Uo + math.sin(p) * Vo for p in phis])
    return w["at"] + POD["lip"][w["fr"]] * w["A"] + ro * d, d


LIP_LINE = dict(h=0.07, d=0.06)   # the violet line along each pod's lip: a notch this tall (along the axle) and deep


def lip_line(surf, w):
    """The violet line along a pod's lip (Accent; the user's light ring, round 7): a notch LIP_LINE h tall and d deep cut
    into the dark band's lower edge, its back face lit, looking out from the axle over the rim face; along the lip where it
    stands clear of the body under the pod (its two ends 0.05 inside: the lip's own length, no hook on the body)."""
    phis = np.radians(np.linspace(-POD["arc"], POD["arc"], 241))
    pts, d = pod_lip(w, phis)
    # clear of the body: the base body's surface (surf) does not enclose the lip point (rays in five ways)
    free = np.array([not inside(surf, p + 0.02 * dd) for p, dd in zip(pts, d)])
    k0 = int(np.argmin(np.abs(phis)))
    if not free[k0]:
        raise RuntimeError("the pod's lip is inside the body at its outboard point: %s" % w["corner"])
    lo, hi = k0, k0
    while lo > 0 and free[lo - 1]:
        lo -= 1
    while hi < len(phis) - 1 and free[hi + 1]:
        hi += 1
    ro = WHEEL_R + CLEAR + POD["skin_o"]
    trim = 0.05 / ro
    sel = np.linspace(phis[lo] + trim, phis[hi] - trim, 41)
    pts, nrm = pod_lip(w, sel)
    side = np.tile(w["A"], (len(pts), 1))
    w["lip_arc_deg"] = [round(math.degrees(float(sel[0])), 1), round(math.degrees(float(sel[-1])), 1)]
    return ribbon(pts, nrm, side, 2 * LIP_LINE["h"], LIP_LINE["d"], 0.15, T_, back_mi=A_)


def hub_stub(w):
    """The wheel's mount: a short dark stub along the tilted axle from the housing's ceiling to 0.02 off the wheel's back,
    with a flange, so the wheel reads as hung on its axle, not a loose disc."""
    h = w["h"]
    prof = [(0.0, -h - CLEAR - 0.10), (0.24, -h - CLEAR - 0.10), (0.24, -h - 0.055), (0.34, -h - 0.055), (0.34, -h - 0.02),
            (0.0, -h - 0.02)]
    return outward(weld(lathe(prof, 16, [T_] * 5, centre=w["at"], axis=np.c_[w["U"], w["V"], w["A"]],
                              sharp_rows=(1, 2, 3, 4))))


# the stand-in's looks (renders only): the game's tyre, RimEdge, RimDisc, StarSpoke, HubCap (Visuals.lua WHEEL_LOOK / COLORS.Tyre)
SI_TY, SI_LIP, SI_DISC, SI_SPOKE, SI_CAP = range(5)
STANDIN_LOOK = [((22, 22, 24), 0.85, 0.0), ((34, 35, 38), 0.35, 0.6), ((228, 230, 234), 0.35, 0.0),
                ((22, 23, 27), 0.25, 0.5), ((34, 35, 38), 0.35, 0.6)]


def wheel_standin(w):
    """The game's wheel lying at w (tilted by the row's rule), drawn for the renders only (never exported): the tyre's
    section and the rim's levels from build\\tools\\wheel_model.py (the uploaded wheel), the rear tyre stretched to TWR with
    the rim carried out on its face, as Visuals.buildMeshWheel does; six wide black bars; all scaled by WHEEL_S. Its +X
    (outer face, the rim) is w's A."""
    s = WHEEL_S
    k = 1.0 if w["front"] else WHEEL_TW["R"] / WHEEL_TW["F"]
    o = 0.0 if w["front"] else (WHEEL_TW["R"] - WHEEL_TW["F"]) / 2
    prof = [(0.0, -0.45 * k), (1.30, -0.45 * k), (1.30, 0.388 * k), (1.235, 0.45 * k), (1.098, 0.44 * k), (1.105, 0.432 + o),
            (1.035, 0.365 + o), (0.885, 0.347 + o), (0.46, 0.300 + o), (0.205, 0.300 + o), (0.205, 0.433 + o),
            (0.122, 0.442 + o), (0.0, 0.442 + o)]
    mats = [SI_TY, SI_TY, SI_TY, SI_TY, SI_LIP, SI_LIP, SI_DISC, SI_DISC, SI_DISC, SI_CAP, SI_CAP, SI_CAP]
    U, V, A = w["U"], w["V"], w["A"]   # U x V = A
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
    """The cabin as an "air" solid cut out of the body: the tub (door cards and the rear bulkhead in the cabin colour, the
    floor dark; its lower edges chamfered) minus the furniture (dash, console, stack, armrests), plus a door pull and a
    speaker in each door card and the yoke's recess. Over it the canopy's cutter opens everything above the shelf (the
    door tops, the dash top cut level with them)."""
    X, X0, Y0, Y1, Yc = WALL_X, WALL_X - 0.20, FLOOR_IN, 2.78, FLOOR_IN + 0.21
    sec = [(-X0, Y0), (X0, Y0), (X, Yc), (X, Y1), (-X, Y1), (-X, Yc)]
    tub = prism3(sec, (0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), CABIN_Z[0], CABIN_Z[1], [T_, T_, I_, T_, I_, T_],
                 mat0=T_, mat1=I_)
    pockets = []
    for sx in (1, -1):
        pockets.append(box_part((sx * (X - 0.02), 1.86, -0.55), (sx * (X + 0.07), 1.95, 0.05), T_))   # door pull
        spk = lathe([(0.0, -0.03), (0.17, -0.03), (0.17, 0.07), (0.0, 0.07)], 14, [T_] * 3, axis="x",
                    centre=(sx * X, 1.30, -1.05))
        spk.co[:, 0] = sx * X + (spk.co[:, 0] - sx * X) * sx     # (the left one recessed toward -x)
        pockets.append(outward(weld(spk)))
    air = boolean(tub, pockets, "UNION")
    console = prism3([(-0.24, 0.87), (0.24, 0.87), (0.24, 1.37), (0.18, 1.43), (-0.18, 1.43), (-0.24, 1.37)],
                     (0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), -1.0, 1.45, [T_, I_, T_, T_, T_, I_], mat0=T_, mat1=I_)
    stack = prism3([(-0.75, 0.87), (-0.75, 1.40), (-1.25, 2.12), (-1.62, 2.12), (-1.62, 0.87)],
                   (0, 0, 0), (0, 0, 1), (0, 1, 0), (-1, 0, 0), -0.22, 0.22, T_)
    arms = [box_part((sx * (WALL_X - 0.20), 1.60, -0.75), (sx * (WALL_X + 0.04), 1.76, 1.30), T_) for sx in (1, -1)]
    log("air: tub + pockets", open_edges(air))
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


def guide_rays(surf, centre, a, b, phis, y):
    """Points and normals on the right half body at height y (a number, or a function of the angle), found by rays aimed
    in from an ellipse round it (centre (x 0, z c), half axes a across, b along) at the angles phis (-pi/2 = straight
    ahead of the centre, 0 = the right side)."""
    pts, nrm = [], []
    for phi in phis:
        gx, gz = a * math.cos(phi), centre + b * math.sin(phi)
        yy = y(phi) if callable(y) else y
        d = np.array((-math.cos(phi) / a, 0.0, -math.sin(phi) / b))
        d /= np.linalg.norm(d)
        S, n = surface_at(surf, (max(gx, 0.004), yy, gz), d)
        pts.append(S); nrm.append(n)
    pts, nrm = np.array(pts), np.array(nrm)
    for _ in range(2):   # (normals eased round the corners so the groove turns without folding)
        nrm = np.array([nrm[max(0, i - 1):i + 2].mean(0) for i in range(len(nrm))])
    nrm /= np.linalg.norm(nrm, axis=1)[:, None]
    return pts, nrm


def nose_blade(surf):
    """The head lamps: ONE thin blade (HeadLamp) NOSE_BLADE h tall across the nose shield's face, wrapping its corners back
    along the sides to where the front nacelles begin (a groove NOSE_BLADE d deep, its floor the lens)."""
    phis = np.linspace(-math.pi / 2, -0.32, 34)
    # (it rises toward the corners, staying in the paint band between the lower crease and the shield's edge)
    rise = lambda phi: NOSE_BLADE["y"] + 0.24 * ((phi + math.pi / 2) / (math.pi / 2 - 0.32)) ** 2
    pts, nrm = guide_rays(surf, -5.95, 3.2, 1.6, phis, rise)
    pts = np.vstack([pts[1] * (-1, 1, 1), pts])          # past the centre line (the half body meets its right half)
    nrm = np.vstack([nrm[1] * (-1, 1, 1), nrm])
    side = np.tile((0.0, 1.0, 0.0), (len(pts), 1))
    return ribbon(pts, nrm, side, NOSE_BLADE["h"], NOSE_BLADE["d"], 0.3, T_, back_mi=H_)


def nose_slot(surf):
    """The nose's one air slot: a thin dark slot low on the shield's face, under the lamp blade."""
    S, n = surface_at(surf, (0.05, NOSE_SLOT["y"], -12.0), (0, 0, 1))
    U, V, n = frame_of(n)
    if U[0] < 0:
        U = -U
    c = S * (0, 1, 1)
    return prism3(rounded_rect(-NOSE_SLOT["hw"], NOSE_SLOT["hw"], -NOSE_SLOT["hh"], NOSE_SLOT["hh"], 0.04, 2), c, U, V, n,
                  -NOSE_SLOT["d"], 0.5, T_)


def sill_line(surf):
    """One violet line (Accent) along the sill undercut between the nacelles' rings: a groove SILL_LINE h tall, d deep."""
    zs = np.linspace(WHEEL_Z["F"] + 1.62, WHEEL_Z["R"] - 1.62, 36)
    pts, nrm = [], []
    for z in zs:
        S, n = surface_at(surf, (8.0, SILL_LINE["y"], float(z)), (-1, 0, 0))
        pts.append(S); nrm.append(n)
    pts, nrm = np.array(pts), np.array(nrm)
    tan = np.gradient(pts, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(nrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    side *= np.sign(side[:, 1:2] + 1e-9)               # (the groove's width runs up the undercut)
    return ribbon(pts, nrm, side, SILL_LINE["h"], SILL_LINE["d"], 0.3, T_, back_mi=A_)


def tail_blade(surf):
    """The tail lamp: ONE thin blade (TailLamp) right under the Kamm edge, full width, wrapping round the corners onto
    the tail deck's side walls (a groove TAIL_BLADE d deep, its floor the lens)."""
    zc = ZT - 0.9
    phis = np.linspace(math.pi / 2, 0.42, 30)
    pts, nrm = guide_rays(surf, zc, 3.0, 1.6, phis, TAIL_BLADE["y"])
    keep = pts[:, 2] > ZT - 0.25 - TAIL_BLADE["wrap"]
    pts, nrm = pts[keep], nrm[keep]
    pts = np.vstack([pts[1] * (-1, 1, 1), pts])
    nrm = np.vstack([nrm[1] * (-1, 1, 1), nrm])
    side = np.tile((0.0, 1.0, 0.0), (len(pts), 1))
    return ribbon(pts, nrm, side, TAIL_BLADE["h"], TAIL_BLADE["d"], 0.3, T_, back_mi=L_)


def tail_parts(surf):
    """The Kamm face under the blade: the plate recess, the diffuser (a dark mouth DIFFUSER d deep, open underneath) with
    four fins, the BOOST outlets inside it (raised bezels on its back wall, bores 0.50 deep with a lit throat and a dark
    cone) and a violet line round its mouth. Returns (cuts before the adds, adds, cuts after the adds, extra parts, info)."""
    # the plate recess: a flat back 0.03 under the deepest point of the face over the plate's rectangle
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
    rec = prism3(rounded_rect(-PLATE["hw"], PLATE["hw"], -PLATE["hh"], PLATE["hh"], 0.05, 2), c, U, V, nP, back, 0.5, T_)
    # the diffuser's mouth: on the face's plane at its middle height, open below the floor
    ym = 0.5 * (DIFFUSER["y0"] + DIFFUSER["y1"])
    S0, n0 = surface_at(surf, (0.05, 1.45, 12.0), (0, 0, -1))
    U0, V0, n0 = frame_of(n0)
    if U0[0] < 0:
        U0 = -U0
    c0 = np.array((0.0, ym, S0[2] + (S0[1] - ym) * (n0[1] / n0[2])))
    hh = 0.5 * (DIFFUSER["y1"] - DIFFUSER["y0"])
    mouth = rounded_rect(-DIFFUSER["hw"], DIFFUSER["hw"], -hh, hh, DIFFUSER["r"], 3)
    dif = prism3(mouth, c0, U0, V0, n0, -DIFFUSER["d"], 0.6, T_)
    # its outline: a violet groove 0.05 wide round the mouth's top and sides, 0.07 outside it
    o = 0.07 + 0.025
    path = [(-DIFFUSER["hw"] - o, -hh + 0.25)] + \
           [(-DIFFUSER["hw"] + DIFFUSER["r"] + (DIFFUSER["r"] + o) * math.cos(a) - 0.0,
             hh - DIFFUSER["r"] + (DIFFUSER["r"] + o) * math.sin(a)) for a in np.linspace(math.pi, math.pi / 2, 5)] + \
           [(DIFFUSER["hw"] - DIFFUSER["r"] + (DIFFUSER["r"] + o) * math.cos(a),
             hh - DIFFUSER["r"] + (DIFFUSER["r"] + o) * math.sin(a)) for a in np.linspace(math.pi / 2, 0, 5)] + \
           [(DIFFUSER["hw"] + o, -hh + 0.25)]
    line = resample(np.array(path), 40)
    lpts = np.array([c0 + U0 * u + V0 * v for u, v in line])
    lnrm = np.tile(n0, (len(lpts), 1))
    tan = np.gradient(lpts, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    side = np.cross(lnrm, tan)
    side /= np.linalg.norm(side, axis=1)[:, None]
    outline = ribbon(lpts, lnrm, side, 0.05, 0.03, 0.3, T_, back_mi=A_)
    # the back wall of the diffuser, where the outlets stand (pointing straight back)
    S2 = c0 + U0 * THRUST["x"] + V0 * (THRUST["y"] - ym) - n0 * DIFFUSER["d"]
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
    # four fins standing in the diffuser, from its back wall to its mouth, floor to roof
    fins = []
    for xf in DIFFUSER["fins"]:
        fc = c0 + U0 * xf - n0 * (DIFFUSER["d"] / 2)
        v0 = 0.92 - ym                                   # (never under the floor: the hover gap stays the wheels')
        fins.append(prism3([(v0, -DIFFUSER["d"] / 2 - 0.02), (hh - 0.03, -DIFFUSER["d"] / 2 - 0.02),
                            (hh - 0.03, DIFFUSER["d"] / 2 - 0.03), (v0, DIFFUSER["d"] / 2 - 0.03)],
                           fc, V0, n0, U0, -DIFFUSER["fin_t"] / 2, DIFFUSER["fin_t"] / 2, T_))
    info = dict(thrust=dict(at=S2, normal=n_out, exit=S2 + n_out * 0.03), plate=dict(at=c + nP * back, normal=nP),
                diffuser=dict(centre=c0, normal=n0))
    return [rec, dif, outline], [outward(weld(bezel))] + fins, [outward(weld(bore))], [cone, cone.mirrored()], info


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
    half, info = fuselage_half()
    log("fuselage half", len(half.tv), "tris", "open edges", open_edges(half))
    surf = bvh(half)
    zs = info["stations"]
    right = [w for w in wheels() if w["at"][0] > 0]
    lamps = [nose_blade(surf), nose_slot(surf), sill_line(surf), tail_blade(surf)]
    t_cuts, t_adds, t_bores, t_extra, tail_info = tail_parts(surf)
    # the turbine pods over the tilted wheels joined on (round 8), then in three stacks: the wheels' housings and their
    # light lines, then the canopy alone, then the rest (in one stack the exact solver left open edges at the canopy's
    # tail, with the cabin's air: round 7)
    pods = [pod(w) for w in right]
    half = mark_seams(weld(boolean(half, pods, "UNION"), 1e-5), pods)
    log("pods joined", len(half.tv), "open edges", open_edges(half))
    half = boolean(half, [wheel_housing(w) for w in right] + [lip_line(surf, w) for w in right])
    half = weld(half, 1e-5)
    log("wheels' housings cut", len(half.tv), "open edges", open_edges(half), "lip arcs", [w.get("lip_arc_deg") for w in right])
    half = weld(boolean(half, [canopy_cutter(zs)]), 1e-5)
    log("canopy cut", len(half.tv), "open edges", open_edges(half))
    air = cabin_air()
    log("cabin air", len(air.tv))
    half = boolean(half, [air] + lamps + t_cuts)
    log("cut (raw)", len(half.tv), "open edges", open_edges(half))
    half = weld(half, 1e-5)
    half = boolean(half, [hub_stub(w) for w in right] + t_adds, "UNION")
    log("hubs, bezels, fins joined", len(half.tv), "open edges", open_edges(half))
    half = boolean(half, t_bores)
    half = weld(half, 1e-5)
    half = planar_dissolve(half, keep=(A_, C_))
    half = weld(half, 3e-4)
    log("dissolved", len(half.tv), "open edges", open_edges(half))
    body = close_half(half)
    log("joined", len(body.tv), "open edges", open_edges(body))
    log("body", len(body.tv), {ROLES[k]: int((body.mi == k).sum()) for k in range(7)})
    glass = close_half(glass_half(zs))
    seats = mirror_whole(seat_right())
    car = weld(join_parts([body, glass, seats, column_stub()] + t_extra), 1e-6)
    info.update(tail=tail_info, body=body)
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


UPLOADED = os.path.join(HERE, "export_uploaded")   # the meshes standing in cars2 (Paint, Trim = Orbit3; the rest Orbit2)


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
    m["caps"] = caps_cover(roles)
    vis = wheel_visibility(roles)
    m["tyre_visibility"] = vis["tread"]     # (round 7's numbers, still measured; round 8's targets are the rims')
    m["rim_visibility"] = vis["rim"]
    m["rim_visibility_white_only"] = vis["rim_white_only"]   # (the six bars blocking the white disc: reported)
    for cam, row in vis["rim"].items():
        for corner in ("FR", "RR"):     # the near-side wheels (every camera stands on the car's right)
            r = row[corner]
            if cam.startswith("side"):
                check(r["seen"] >= VIS_RIM_TARGET[cam] and r["mean_cos"] >= VIS_RIM_COS,
                      "%s rim %.0f %% or more seen from camera %s, mean cosine %.2f or more" % (
                          corner, VIS_RIM_TARGET[cam], cam, VIS_RIM_COS), r)
            else:
                check(r["seen"] >= VIS_RIM_TARGET[cam], "%s rim %.0f %% or more seen from camera %s" % (
                    corner, VIS_RIM_TARGET[cam], cam), r)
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
    """The tilted wheels against the body: (1) no body point inside a wheel's bounding cylinder (radius WHEEL_R, half width
    h, round its tilted axle: the whole solid the wheel sweeps as it spins) grown CLEAR_MIN all round, the hub stubs aside
    (each comes to 0.02 off its wheel's back by design); (2) the wheels' lowest points (each the rim face's inboard edge)
    WHEEL_LOW or more over the road and under every body point (the hover look). Per wheel: the least distance from the
    body to the cylinder and where, the clearance round it (body points level with the tyre), over its back (points over
    its disc), the hub stub's gap; the lowest point of its cylinder and of the game's tyre (the stand-in: its outer
    shoulder is rounded), and how far out it reaches."""
    body_lo = min(float(p.co[:, 1].min()) for p in roles.values())
    allp = join_parts(list(roles.values()))
    co, tv = allp.co, allp.tv
    cen = co[tv].mean(1)
    out = {"wheels": []}
    for w in wheels():
        c, h = w["at"], w["h"]
        near = np.linalg.norm(cen - c, axis=1) < WHEEL_R + 1.2
        # the hub stub: faces all of whose corners lie within 0.36 of the axle, over the tyre's back
        u, v, a = to_wheel(w, co)
        hub_v = (np.hypot(u, v) < 0.36) & (a < -h - 0.01) & (a > -h - 0.30)
        hub_f = near & hub_v[tv].all(1)
        sel = near & ~hub_f
        pts = np.vstack([surface_points(co, tv[sel], 0.04), co[np.unique(tv[sel])]])
        pu, pv, pa = to_wheel(w, pts)
        rho = np.hypot(pu, pv)
        d = np.hypot(np.maximum(rho - WHEEL_R, 0), np.maximum(np.abs(pa) - h, 0))
        ins = (rho < WHEEL_R) & (np.abs(pa) < h)
        d[ins] = -np.minimum(WHEEL_R - rho[ins], h - np.abs(pa[ins]))
        k = int(np.argmin(d))
        level = np.abs(pa) <= h
        over = (rho <= WHEEL_R) & (pa < 0)
        hub_gap = float(-h - to_wheel(w, co[np.unique(tv[hub_f])])[2].max()) if hub_f.any() else None
        si = wheel_standin(w)
        rec = {"corner": w["corner"], "tilt": w["tilt"], "min_clearance": round(float(d[k]), 3),
               "closest_at": [round(float(x), 3) for x in pts[k]],
               "radial_to_liner": round(float((rho[level] - WHEEL_R).min()), 3) if level.any() else None,
               "over_back": round(float((-h - pa[over]).min()), 3) if over.any() else None,
               "hub_stub_gap": round(hub_gap, 3) if hub_gap is not None else None,
               "lowest_cylinder_y": round(w["low"], 4), "lowest_tyre_y": round(float(si.co[:, 1].min()), 4),
               "highest_cylinder_y": round(w["top"], 4), "highest_tyre_y": round(float(si.co[:, 1].max()), 4),
               "outermost_cylinder_x": round(abs(float(c[0])) + h * math.sin(math.radians(w["tilt"])) +
                                             WHEEL_R * math.cos(math.radians(w["tilt"])), 4),
               "outermost_tyre_x": round(float(np.abs(si.co[:, 0]).max()), 4)}
        out["wheels"].append(rec)
        check(d[k] >= CLEAR_MIN, "%s flat wheel: no body point inside its tilted cylinder + %.2f all round (the hub stub "
              "aside)" % (w["corner"], CLEAR_MIN), rec["min_clearance"])
    lows = [r["lowest_cylinder_y"] for r in out["wheels"]]
    out["lowest_cylinder_y"] = lows
    out["lowest_tyre_y"] = [r["lowest_tyre_y"] for r in out["wheels"]]
    out["body_lowest_y"] = round(body_lo, 4)
    check(all(v >= WHEEL_LOW - 1e-4 for v in lows) and max(lows) < body_lo,
          "flat wheels' lowest points (their rim faces' inboard edges) %.2f or more over the road and under every body point "
          "(the hover look)" % WHEEL_LOW, {"cylinder": lows, "tyre": out["lowest_tyre_y"], "body": out["body_lowest_y"]})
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
    shell = bvh(body)

    def in_solid(p):
        """Inside the closed body shell (the dash, the console: furniture, not cabin air): an odd number of crossings."""
        o, d, k = Vector(p), Vector((0.31, 0.017, 0.951)).normalized(), 0
        while True:
            h = shell.ray_cast(o, d)
            if h[0] is None:
                return k % 2 == 1
            k += 1
            o = h[0] + d * 1e-4
    n = 0
    skipped = 0
    escaped = []
    for x in np.arange(-2.3, 2.31, 0.4):
        for y in np.arange(1.0, 2.56, 0.3):
            for z in np.arange(-2.9, 2.11, 0.4):
                if in_solid((x, y, z)):
                    skipped += 1
                    continue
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
    out = {"body_open_edges": open_edges, "body_open_edges_at": open_at, "cabin_points_inside_furniture_skipped": skipped,
           "cabin_rays": n, "cabin_rays_escaping": len(escaped),
           "cabin_escapes_at": escaped[:6], "up_tested": up_n, "up_through": len(up_through), "up_through_at": up_through[:6]}
    check(open_edges == 0, "body shell closed (every edge between two faces)", open_edges)
    check(not escaped, "cabin enclosed below its glass (rays level and down all meet the body)", len(escaped))
    check(not up_through, "no gap seen from under the car", len(up_through))
    return out


def view_ray(i, j, nx, ny, pitch_deg=-8.0, vfov=70.0, aspect=16 / 9):
    """The direction through pixel (i, j) of the first-person frame: 70 degrees tall, 16:9, pitched 8 degrees down."""
    vf = math.radians(vfov)
    hf = 2 * math.atan(math.tan(vf / 2) * aspect)
    pitch = math.radians(pitch_deg)
    ax, ay = (i + 0.5) / nx - 0.5, 0.5 - (j + 0.5) / ny
    d = Vector((math.tan(hf / 2) * 2 * ax, math.tan(vf / 2) * 2 * ay, -1.0)).normalized()
    return Vector((d.x, d.y * math.cos(pitch) - d.z * math.sin(pitch), d.y * math.sin(pitch) + d.z * math.cos(pitch)))


def widest_column(opaque, eye, rows_deg=(1.0, 3.0, 6.0, 10.0, 15.0, 20.0, 26.0), vfov=70.0, aspect=16 / 9):
    """The widest opaque thing the driver sees above the horizon (a pillar, a rail, a roof edge): along rows of rays at
    a few heights over the horizon, across the whole width of the view, the widest run of rays that meet something
    opaque (the glass is hidden in first person), as studs across the view at the run's middle distance. 0 when
    nothing opaque shows above the horizon."""
    e = Vector(eye)
    hf = 2 * math.atan(math.tan(math.radians(vfov) / 2) * aspect)
    angs = np.linspace(-hf / 2, hf / 2, 721)
    step = angs[1] - angs[0]
    worst, at = 0.0, None
    for el in rows_deg:
        ce, se = math.cos(math.radians(el)), math.sin(math.radians(el))
        hits = []
        for a in angs:
            h = opaque.ray_cast(e, Vector((math.sin(a) * ce, se, -math.cos(a) * ce)))
            hits.append(h[3] if h[0] is not None else None)
        k = 0
        while k < len(hits):
            if hits[k] is None:
                k += 1
                continue
            j = k
            while j < len(hits) and hits[j] is not None:
                j += 1
            w = (angs[j - 1] - angs[k] + step) * float(np.median(hits[k:j]))
            if w > worst:
                worst, at = w, [el, round(math.degrees(angs[k]), 1), round(math.degrees(angs[j - 1]), 1)]
            k = j
    return worst, at


EYE_ROADSTER = (-1.30, 3.45, 1.05)   # the Roadster's driver's eye (BodyKits.Rows.Roadster.eye): the coordinator's view


def lower_view_split(roles, eye, nx=128, ny=72):
    """What the view below the horizon shows from `eye` (the glass hidden): the share (%) of its rays whose first hit is
    each role's mesh, and the road (no hit)."""
    names = [r for r in roles if r != "Glass"]
    p = join_parts([roles[r] for r in names])
    owner = np.concatenate([np.full(len(roles[r].tv), k) for k, r in enumerate(names)])
    t = BVHTree.FromPolygons(p.co.tolist(), p.tv.tolist())
    e = Vector(eye)
    count = np.zeros(len(names) + 1)
    for i in range(nx):
        for j in range(ny):
            d = view_ray(i, j, nx, ny)
            if d.y >= 0:
                continue
            h = t.ray_cast(e, d)
            count[owner[h[2]] if h[0] is not None else len(names)] += 1
    pct = 100.0 * count / max(count.sum(), 1)
    out = {r: round(float(pct[k]), 2) for k, r in enumerate(names) if pct[k] > 0}
    out["road"] = round(float(pct[-1]), 2)
    return out


def first_person(roles, info=None):
    """From the driver's eye, pitched 8 degrees down, a 70 degree vertical / 16:9 view (the glass hidden in first
    person, as the game does): the share of the view above the horizon that is covered, the widest opaque column seen
    above the horizon (the canopy has no pillars), where the road disappears under the nose and where the cabin
    begins, and what the view below the horizon shows (the bonnet share), from this row's eye and the Roadster's."""
    opaque, _ = tree([p for r, p in roles.items() if r != "Glass"])
    eye = Vector(EYE)
    above = above_hit = 0
    for i in range(64):
        for j in range(36):
            d = view_ray(i, j, 64, 36)
            if d.y > 0:
                above += 1
                if opaque.ray_cast(eye, d)[0] is not None:
                    above_hit += 1
    # straight ahead: the first angle below the horizon at which the car itself is seen (the road is seen over the
    # nose down to there)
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
        if h[0] is not None and h[0].z > CABIN_Z[0]:
            dash_deg = float(deg)
            break
    col_w, col_at = widest_column(opaque, EYE)
    out = {"eye": list(EYE), "above_horizon_covered_pct": round(100.0 * above_hit / max(above, 1), 2),
           "road_seen_down_to_deg": first_road, "nose_from_deg": first_road, "cabin_from_deg": dash_deg,
           "widest_column_above_horizon": round(col_w, 3), "widest_column_at_deg": col_at,
           "lower_view_pct": {"eye %s" % list(e): lower_view_split(roles, e) for e in (EYE, EYE_ROADSTER)}}
    check(out["above_horizon_covered_pct"] <= 25.0, "first person: the view above the horizon mostly open (the glass is "
          "hidden)", out["above_horizon_covered_pct"])
    check(col_w <= 0.25, "first person: no pillar or rail wider than 0.25 across the view above the horizon",
          out["widest_column_above_horizon"])
    check(first_road is not None and first_road <= 12.0, "first person: the nose seen from 12 degrees down (the road "
          "over it above that)", first_road)
    return out


def caps_cover(roles):
    """Each wheel's pod covers it and its housing closes the wheel's inboard side (round 8: the wheels tilted): from points
    0.07 over the tyre's back (on its axle and round it 0.6, 1.0 and 1.2 out, all round), rays up along the axle, straight
    up, and the axle's direction leant 30 degrees fore, aft and outboard all meet the car's opaque surfaces; so do level rays
    toward the car's middle from points beside the tyre's inboard edge that stand over the floor."""
    opaque, _ = tree([p for r, p in roles.items() if r != "Glass"])
    out = {}
    ring12 = np.linspace(0, 2 * math.pi, 12, endpoint=False)
    for w in wheels():
        c, A, h = w["at"], w["A"], w["h"]
        Uo, Vo = w["side"] * w["U"], w["side"] * w["V"]
        up = -A
        dirs = [up, np.array((0.0, 1.0, 0.0)), unit(*(0.866 * up + 0.5 * Vo)), unit(*(0.866 * up - 0.5 * Vo)),
                unit(*(0.866 * up + 0.5 * Uo))]
        tests = []
        for rr, angs in ((0.0, (0.0,)), (0.6, ring12), (1.0, ring12), (1.2, ring12)):
            for ph in angs:
                p = c + (-h - 0.07) * A + rr * (math.cos(ph) * Uo + math.sin(ph) * Vo)
                tests += [(p, d) for d in dirs]
        for ph in np.linspace(math.pi / 2 + 0.2, 3 * math.pi / 2 - 0.2, 9):   # beside the inboard edge
            for aa in (-h + 0.05, 0.0):
                p = c + aa * A + 1.32 * (math.cos(ph) * Uo + math.sin(ph) * Vo)
                if p[1] >= float(FLOOR(p[2])) + 0.10:
                    tests.append((p, np.array((-w["side"], 0.0, 0.0))))
        esc = []
        for p, d in tests:
            if opaque.ray_cast(Vector(p), Vector(d).normalized())[0] is None:
                esc.append([round(float(v), 2) for v in (*p, *d)])
        out[w["corner"]] = {"rays": len(tests), "escaping": len(esc), "at": esc[:4]}
        check(not esc, "%s pod covers its tyre's back and its housing closes the tyre's inboard side" % w["corner"], len(esc))
    return out


# the cameras the flat wheels must be seen from (the coordinator's, round 7): the car's middle at x 0, z ZMID; the side
# ones 20 studs out on the right, the 3/4 ones 22 studs out at 45 degrees (front right, rear right), all at the heights given
ZMID = 0.05
VIS_CAMERAS = {
    "side_y2": (20.0, 2.0, ZMID),
    "side_y5": (20.0, 5.0, ZMID),
    "front3q_y5": (22.0 * math.sqrt(0.5), 5.0, ZMID - 22.0 * math.sqrt(0.5)),
    "rear3q_y5": (22.0 * math.sqrt(0.5), 5.0, ZMID + 22.0 * math.sqrt(0.5)),
}
VIS_TARGET = {"side_y2": 35.0, "side_y5": 35.0, "front3q_y5": 25.0, "rear3q_y5": 25.0}   # round 7: % of a near-side tread
# round 8 (the coordinator's): % of a near-side wheel's white rim disc seen and facing the camera (its normal within 80
# degrees of the way to the camera), and from the side cameras the mean cosine of the points seen
VIS_RIM_TARGET = {"side_y2": 30.0, "side_y5": 30.0, "front3q_y5": 20.0, "rear3q_y5": 20.0}
VIS_RIM_COS = 0.35
VIS_RIM_MAX_DEG = 80.0


def tread_points(w, n_ang=72, n_h=9):
    """Points (and outward normals) on a flat wheel's tread: the stand-in tyre's outer cylinder (radius 1.30 x WHEEL_S =
    the tyre's radius) round its tilted axle, from its back edge to where its outer shoulder begins (wheel_standin's
    profile)."""
    s = WHEEL_S
    k = 1.0 if w["front"] else WHEEL_TW["R"] / WHEEL_TW["F"]
    c, U, V, A = w["at"], w["U"], w["V"], w["A"]
    r = 1.30 * s
    hs = np.linspace(-0.45 * k * s, 0.388 * k * s, n_h)
    pts, nrm = [], []
    for a in np.linspace(0, 2 * math.pi, n_ang, endpoint=False):
        d = math.cos(a) * U + math.sin(a) * V
        for hh in hs:
            pts.append(c + d * r + A * hh)
            nrm.append(d)
    return np.array(pts), np.array(nrm)


def rim_points(w, n_r=14, n_ang=48):
    """Points on the stand-in's white rim disc (the RimDisc's outer face: its shallow cone from r 0.205 to 1.035 x WHEEL_S,
    each point at the profile's level), spread evenly over its area: n_r rings of equal area, n_ang points each."""
    s = WHEEL_S
    o = 0.0 if w["front"] else (WHEEL_TW["R"] - WHEEL_TW["F"]) / 2
    pr = np.array([0.205, 0.46, 0.885, 1.035])
    pa = np.array([0.300, 0.300, 0.347, 0.365]) + o
    rs = np.sqrt(pr[0] ** 2 + (np.arange(n_r) + 0.5) / n_r * (pr[-1] ** 2 - pr[0] ** 2))
    c, U, V, A = w["at"], w["U"], w["V"], w["A"]
    pts = []
    for i, r in enumerate(rs):
        a = float(np.interp(r, pr, pa))
        for ph in np.linspace(0, 2 * math.pi, n_ang, endpoint=False) + (i % 2) * math.pi / n_ang:
            pts.append(c + s * (r * (math.cos(ph) * U + math.sin(ph) * V) + a * A))
    return np.array(pts)


def wheel_visibility(roles, label=""):
    """For each camera and each flat wheel: (1) "tread": the share (%) of the tread's points the camera sees (facing it, with
    nothing of the car, its opaque meshes and the four wheels, on the line to it); (2) "rim": the share of the white rim
    disc's points it sees, a point counting only where the rim face's normal (the axle, A) is within VIS_RIM_MAX_DEG of the
    way to the camera and nothing of the car (its opaque meshes, the four tyres and rim discs; not the wheel's own bars and
    cap, which are the rim) is on the line, and the mean cosine of the points counted (a face seen edge-on shows nothing)."""
    ws = wheels()
    standins = [wheel_standin(w) for w in ws]
    opaque = [p for r, p in roles.items() if r != "Glass"]
    occ_tread, _ = tree(opaque + standins)
    flat = [Part(s.co, s.tv[np.isin(s.mi, (SI_TY, SI_LIP, SI_DISC))], s.mi[np.isin(s.mi, (SI_TY, SI_LIP, SI_DISC))])
            for s in standins]
    occ_rim, _ = tree(opaque + flat)
    cmin = math.cos(math.radians(VIS_RIM_MAX_DEG))
    out = {"tread": {}, "rim": {}, "rim_white_only": {}}
    for cam, cp in VIS_CAMERAS.items():
        cpos = np.array(cp)
        trow, rrow, wrow = {}, {}, {}
        for w in ws:
            pts, nrm = tread_points(w)
            seen = 0
            for p, nv in zip(pts, nrm):
                to = cpos - p
                dist = float(np.linalg.norm(to))
                to /= dist
                if float(np.dot(nv, to)) <= 0.0:
                    continue
                if occ_tread.ray_cast(Vector(p + nv * 0.004), Vector(to), dist)[0] is None:
                    seen += 1
            trow[w["corner"]] = round(100.0 * seen / len(pts), 1)
            rp = rim_points(w)
            cs, cw = [], []
            for p in rp:
                to = cpos - p
                dist = float(np.linalg.norm(to))
                to /= dist
                cosv = float(np.dot(w["A"], to))
                if cosv < cmin:
                    continue
                if occ_rim.ray_cast(Vector(p + w["A"] * 0.004), Vector(to), dist)[0] is None:
                    cs.append(cosv)
                    # (stricter: the white showing between the wheel's own six bars and over its cap)
                    if occ_tread.ray_cast(Vector(p + w["A"] * 0.004), Vector(to), dist)[0] is None:
                        cw.append(cosv)
            rrow[w["corner"]] = {"seen": round(100.0 * len(cs) / len(rp), 1),
                                 "mean_cos": round(float(np.mean(cs)), 3) if cs else 0.0}
            wrow[w["corner"]] = {"seen": round(100.0 * len(cw) / len(rp), 1),
                                 "mean_cos": round(float(np.mean(cw)), 3) if cw else 0.0}
        out["tread"][cam] = trow
        out["rim"][cam] = rrow
        out["rim_white_only"][cam] = wrow
    log("wheel visibility %s tread %%" % label, json.dumps(out["tread"]))
    log("wheel visibility %s rim (%% seen, mean cos)" % label, json.dumps(out["rim"]))
    log("wheel visibility %s rim, white only (the bars blocking)" % label, json.dumps(out["rim_white_only"]))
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


def shoot(cam, obs, view, path, frame, size=(1280, 960), cam_y=None):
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
    if cam_y is not None:   # (the same framing, the camera lowered or raised to cam_y and aimed at the frame's middle)
        cam.location.y = cam_y
        cam.rotation_euler = look_rot(centre - cam.location, up)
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


def standin_objects(ws=None, tag=""):
    """The four flat wheels' stand-ins (renders only, never exported), shaded like the game's wheel."""
    mats = [material("standin%s_%d" % (tag, k), rgb, rough, metallic=met) for k, (rgb, rough, met) in enumerate(STANDIN_LOOK)]
    obs = []
    for w in ws or wheels():
        p = wheel_standin(w)
        ob = finish(p, "standin%s_%s" % (tag, w["corner"]))
        for m in mats:
            ob.data.materials.append(m)
        # (finish's materials.clear() resets every face to slot 0: the faces are in the part's order, set them again)
        assert len(ob.data.polygons) == len(p.tv)
        ob.data.polygons.foreach_set("material_index", p.mi.astype("i4"))
        obs.append(ob)
    return obs


def silhouette_material():
    m = bpy.data.materials.get("silhouette")
    if m is None:
        m = bpy.data.materials.new("silhouette")
        nt = m.node_tree
        nt.nodes.clear()
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (0, 0, 0, 1)
        em.inputs["Strength"].default_value = 0.0
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def shoot_silhouette(cam, obs, path, frame, view="side"):
    """The side view as a black shape on white (the brief: every round, "the car black on white"): copies of the objects
    in one unlit black, the world white, no floor, no bloom, the Standard view transform."""
    sc = bpy.context.scene
    black = silhouette_material()
    copies = []
    for ob in obs:
        c = bpy.data.objects.new(ob.name + "_sil", ob.data.copy())
        sc.collection.objects.link(c)
        c.data.materials.clear()
        c.data.materials.append(black)
        copies.append(c)
    bg = sc.world.node_tree.nodes["Background"]
    keep = (tuple(bg.inputs["Color"].default_value), sc.view_settings.view_transform, sc.view_settings.look,
            sc.render.use_compositing)
    floor = bpy.data.objects.get("floor")
    bg.inputs["Color"].default_value = (1, 1, 1, 1)
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.use_compositing = False
    if floor is not None:
        floor["keep"] = False
    try:
        shoot(cam, copies, view, path, frame)
    finally:
        bg.inputs["Color"].default_value = keep[0]
        sc.view_settings.view_transform = keep[1]
        sc.view_settings.look = keep[2]
        sc.render.use_compositing = keep[3]
        if floor is not None:
            floor["keep"] = True
        for c in copies:
            drop(c)
    return path


def composite_grid(rows, out):
    """Stills of one size in a grid (a list of rows of paths, the first row on top) in one PNG."""
    ims = [[bpy.data.images.load(p) for p in row] for row in rows]
    w, h = ims[0][0].size
    px = [np.concatenate([np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4) for im in row], axis=1) for row in ims]
    grid = np.concatenate(px[::-1], axis=0)    # (an image's pixels start at its bottom row)
    img = bpy.data.images.new("sheet", grid.shape[1], grid.shape[0], alpha=False)
    img.pixels.foreach_set(grid.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    for row in ims:
        for im in row:
            bpy.data.images.remove(im)
    bpy.data.images.remove(img)
    return out


OLD_SET = os.path.join(HERE, "export_round7")         # the round before (round 8: round 7's export)
OLD_WHEELS = dict(x=2.45, y=dict(F=1.255, R=1.350), z=dict(F=-4.95, R=4.60), tilt=dict(F=0.0, R=0.0))   # round 7's wheels


def old_vs_new(cam, newobs, new_frame, name="old_vs_new_side.png"):
    """ONE sheet: the round before (round 7: its meshes read back from export_round7\\, its flat wheels as round 7 had
    them, untilted) over the new one, from the side at one scale: shaded on the left, the black silhouettes on the right."""
    olds = []
    for k, r in enumerate(ROLES):
        path = os.path.join(OLD_SET, r + ".obj")
        if not os.path.exists(path):
            continue
        tri = obj_triangles(path)
        co = np.array([c[0] for t_ in tri for c in t_], float)
        ob = finish(weld(Part(co, np.arange(len(co)).reshape(-1, 3), k), 1e-5), "old_" + r)
        rgb, rough, glow = LOOK[r]
        ob.data.materials.append(material("old_" + r, rgb, rough, glow, GLASS_ALPHA if r == "Glass" else 1.0,
                                          metallic=0.25 if r == "Paint" else 0.0))
        ob.visible_shadow = r != "Glass"
        olds.append(ob)
    ws = wheels(tilt=OLD_WHEELS["tilt"], x=OLD_WHEELS["x"], y=OLD_WHEELS["y"], z=OLD_WHEELS["z"])
    olds += standin_objects(ws, "_old")
    co = np.vstack([np.array([v.co for v in ob.data.vertices]) for ob in olds])
    lo = np.minimum(co.min(0), np.array(new_frame[0]))
    hi = np.maximum(co.max(0), np.array(new_frame[1]))
    frame = (Vector(lo), Vector(hi))
    tmp = [os.path.join(RENDERS, "_ovn_%d.png" % k) for k in range(4)]
    shoot(cam, olds, "side", tmp[0], frame)
    shoot_silhouette(cam, olds, tmp[1], frame)
    shoot(cam, newobs, "side", tmp[2], frame)
    shoot_silhouette(cam, newobs, tmp[3], frame)
    out = composite_grid([[tmp[0], tmp[1]], [tmp[2], tmp[3]]], os.path.join(RENDERS, name))
    for p in tmp:
        os.remove(p)
    for ob in olds:
        drop(ob)
    return out


# ---------------------------------------------------------------- main

def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    rnd = int(args[args.index("--round") + 1]) if "--round" in args else None
    if "--tilt" in args:   # (trials: --tilt F,R in degrees; the wheels' heights follow, WHEEL_LOW kept)
        tf, tr = (float(v) for v in args[args.index("--tilt") + 1].split(","))
        TILT.update(F=tf, R=tr)
        WHEEL_Y.update({fr: round(WHEEL_LOW + wheel_drop(fr) + 5e-5, 4) for fr in ("F", "R")})
    if "--lip" in args:    # (trials: --lip F,R, the pods' lips along the axle)
        lf, lr = (float(v) for v in args[args.index("--lip") + 1].split(","))
        POD["lip"].update(F=lf, R=lr)
    log("tilt", TILT, "wheel y", WHEEL_Y, "pod", POD)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for d in (EXPORT, RENDERS, ROUNDS):
        os.makedirs(d, exist_ok=True)
    cam = setup_render()
    car, info = build()
    roles = split_roles(car)
    log("roles", {r: len(p.tv) for r, p in roles.items()}, "total", sum(len(p.tv) for p in roles.values()))
    if "--vis" in args:   # the flat tyres' visibility only (no stills, no checks, no export)
        wheel_visibility(roles, "(--vis)")
        log("wheels", [(w["corner"], [round(float(v), 4) for v in w["at"]], w["tilt"], round(w["low"], 4), round(w["top"], 4))
                       for w in wheels()])
        return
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
    # the front right corner close up (the wheel, its pod and housing), from the front 3/4 at y 3
    frw = [w for w in wheels() if w["corner"] == "FR"][0]
    fx, fy, fz = frw["at"]
    corner_frame = (Vector((fx - 1.7, 0.45, fz - 1.9)), Vector((fx + 1.45, frw["top"] + 0.45, fz + 1.9)))
    if quick:
        if "--colour" in args:
            repaint(obs, PALETTE["body"])
        for v in ("front3q", "side", "top", "rear3q", "front", "rear", "below"):
            shoot(cam, allobs, v, os.path.join(RENDERS, "wip_%s.png" % v), frame)
        old_vs_new(cam, allobs, frame, "wip_old_vs_new.png")
        shoot(cam, allobs, "side", os.path.join(RENDERS, "wip_low_side.png"), frame, cam_y=2.0)
        shoot(cam, allobs, "front3q", os.path.join(RENDERS, "wip_wheel_closeup.png"), corner_frame, cam_y=3.0)
        shoot_silhouette(cam, allobs, os.path.join(RENDERS, "wip_silhouette.png"), frame)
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
    if "--checks" in args:   # (the measurements and checks only: no export, no stills)
        log("flat wheels", json.dumps(m["flat_wheels"]))
        log("caps", json.dumps(m["caps"]))
        log("seats", json.dumps({k: {p: v[p] for p in ("head", "glass_over_head_centre", "head_top")} for k, v in m["seats"].items()}))
        log("size", m["size"], "bounds", m["bounds"], "lowest", m["lowest_y"], m["lowest_at"])
        log("CHECKS FAILED:", [c["check"] + " " + str(c["value"]) for c in CHECKS if not c["ok"]])
        return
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
        # against the uploaded mesh (in export_uploaded): the same triangles in another order, or the same surface and
        # shading with its flat polygons triangulated another way, keep the uploaded file's bytes, so only a mesh that
        # really changed has to go up again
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
            rep["meshes"][r].update(bytes_as_written_equal_uploaded=identical, triangles_same_as_uploaded=same_tris,
                                    surface_same_as_uploaded=same_surf, changed_vs_uploaded=not same_surf)
            log("mesh", r, "unchanged against the uploaded one" if same_surf else "CHANGED against the uploaded one",
                {"bytes": identical, "triangles": same_tris, "surface": same_surf})
    # ---- stills
    shots = []
    for v in ("front3q", "rear3q", "side", "top", "front", "rear"):
        show = allobs + (dummies if v == "side" else [])
        shots.append(shoot(cam, show, v, os.path.join(RENDERS, v + ".png"), frame))
    shots.append(shoot(cam, allobs, "side", os.path.join(RENDERS, "low_side.png"), frame, cam_y=2.0))
    shots.append(shoot_silhouette(cam, allobs, os.path.join(RENDERS, "silhouette_side.png"), frame))
    shots.append(old_vs_new(cam, allobs, frame))
    if rnd is not None:
        for v in ("front3q", "side", "low_side", "silhouette_side"):
            shutil.copy(os.path.join(RENDERS, v + ".png"), os.path.join(ROUNDS, "%s_r%d.png" % (v, rnd)))
    cabin_frame = (Vector((-2.9, 0.9, -3.9)), Vector((2.9, 3.9, 3.0)))   # the cutaway frames the cabin
    shots.append(shoot(cam, [o for o in allobs if o is not obs["Glass"]] + dummies, "cutaway",
                       os.path.join(RENDERS, "interior_cutaway.png"), cabin_frame))
    shots.append(shoot(cam, [o for o in allobs if o is not obs["Glass"]], "cutaway",
                       os.path.join(RENDERS, "interior_cutaway_empty.png"), cabin_frame))
    shots.append(shoot(cam, allobs, "below", os.path.join(RENDERS, "below.png"), frame))
    # the front right housing with its wheel taken out: liner, hub stub, the lit ring round its mouth
    fr = [w for w in wheels() if w["corner"] == "FR"][0]
    hx, hy, hz = fr["at"]
    housing_frame = (Vector((hx - 1.7, 0.45, hz - 1.7)), Vector((hx + 1.45, fr["top"] + 0.35, hz + 1.7)))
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
    if rnd is not None:
        shutil.copy(os.path.join(RENDERS, "front3q_colour.png"), os.path.join(ROUNDS, "front3q_colour_r%d.png" % rnd))
    shots.append(shoot(cam, allobs, "rear3q", os.path.join(RENDERS, "rear3q_colour.png"), frame))
    shots.append(shoot(cam, allobs, "front3q", os.path.join(RENDERS, "wheel_closeup.png"), corner_frame, cam_y=3.0))
    if rnd is not None:
        for v in ("rear3q_colour", "wheel_closeup"):
            shutil.copy(os.path.join(RENDERS, v + ".png"), os.path.join(ROUNDS, "%s_r%d.png" % (v, rnd)))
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
    t = info["tail"]
    ex = t["thrust"]["exit"]
    lo, hi = m["bounds"]["min"], m["bounds"]["max"]
    # the underglow / trail kit (CosmeticTiers.kitOf): the outline the road glow hugs = the lower crease in plan, out to
    # the widest of the tilted tyres and the pods; the side strips under the sills' undercut between the wheels' openings;
    # the nose strip (KitCar puts it at front + 0.75) between the front wheels' housings, the tail strip under the
    # diffuser; the trails behind the rear wheels
    wr = m["flat_wheels"]["wheels"]
    wx = max(r["outermost_tyre_x"] for r in wr)          # the tyres' outer edges (the game's tyre: the stand-in)
    wx_cyl = max(r["outermost_cylinder_x"] for r in wr)  # (their bounding cylinders')
    zz = np.linspace(ZN, ZT, 561)
    secs = [section(float(q))[0] for q in zz]
    fx = np.array([s[IX_F][0] for s in secs])
    half_x, front = max(float(fx.max()), wx, float(max(abs(lo[0]), abs(hi[0])))), float(lo[2])
    d = np.gradient(fx, zz)
    k45 = int(np.argmin(np.where(zz <= WHEEL_Z["F"], np.abs(np.abs(d) - 1.0), 9.0)))
    corner = ((half_x - fx[k45]) + (zz[k45] - front)) / 2 / (1 - math.sqrt(0.5))
    x_e = lambda q: section(float(q))[0][IX_E][0]                 # the floor's edge
    sill_x = round(x_e(0.0) + 0.12, 2)
    z_nose, z_tail = front + 0.75, ZT - 0.6
    rh = WHEEL_R + CLEAR
    # the front housings' inner edge at the nose strip, at the floor: the tilted cylinder's slice there
    fw = [w for w in ws if w["corner"] == "FR"][0]
    tf = math.radians(fw["tilt"])
    wc = math.sqrt(max(rh ** 2 - (z_nose - WHEEL_Z["F"]) ** 2, 0.0))
    ring_in = WHEEL_X + (WHEEL_Y["F"] - float(FLOOR(z_nose))) * math.tan(tf) - wc / math.cos(tf)
    glow = {"halfX": round(half_x, 2), "front": round(front, 2), "back": round(float(hi[2]), 2), "corner": round(float(corner), 2),
            "sillX": sill_x, "sillY": round(float(FLOOR(0.0)), 2),
            "endY": round(min(float(FLOOR(z_nose)), float(FLOOR(z_tail))) - 0.06, 2),
            "noseW": round(2 * (ring_in - 0.05), 2), "tailW": round(2 * min(x_e(z_tail), DIFFUSER["hw"]) - 0.3, 2),
            "tailZ": round(z_tail, 2),
            "sideZ0": round(WHEEL_Z["F"] + rh + 0.1, 2), "sideZ1": round(WHEEL_Z["R"] - rh - 0.1, 2),
            "trailX": WHEEL_X, "trailZ": round(WHEEL_Z["R"] + WHEEL_R + 0.3, 2),
            "_note": "the side strips stop 0.1 short of the wheels' openings; the nose strip at front + 0.75 (KitCar) "
                     "between the front housings; the tail strip under the diffuser"}
    wheel_rows = [{"corner": w["corner"], "at": [round(float(v), 4) for v in w["at"]], "radius": WHEEL_R, "flat": True,
                   "tilt": w["tilt"], "steer": False, "rim_normal": [round(float(v), 4) for v in w["A"]],
                   "tyre_width": round(2 * w["h"], 4), "lowest_y": r["lowest_tyre_y"], "lowest_cylinder_y": r["lowest_cylinder_y"],
                   "highest_y": r["highest_tyre_y"], "outermost_x": r["outermost_tyre_x"]} for w, r in zip(ws, wr)]
    row_lines = ['{ corner = "%s", at = Vector3.new(%s, %s, %s), radius = %s, flat = true, tilt = %s, steer = false },' % (
        w["corner"], *(("%.4f" % float(v)).rstrip("0").rstrip(".") for v in w["at"]), ("%.4f" % WHEEL_R).rstrip("0").rstrip("."),
        ("%.1f" % w["tilt"]).rstrip("0").rstrip(".")) for w in ws]
    lamps = {}
    for r in ("HeadLamp", "TailLamp"):   # each one piece right across the car
        co = roles[r].co
        lamps[r] = {"centre": [round(float(v), 3) for v in (co.min(0) + co.max(0)) / 2],
                    "size": [round(float(v), 3) for v in co.max(0) - co.min(0)]}
    return {
        "size_box": m["size"], "size_row": [round(max(m["size"][0], 2 * wx), 2), round(float(hi[1]), 2), m["size"][2]],
        "hover": True,
        "wheels": wheel_rows,
        "wheels_row_lines": row_lines,
        "wheels_note": "the game's own wheel (Visuals.Kit.wheel, scaled about its axle to `radius`) laid by BodyKits.flatFrame: "
                       "`at` = the tyre's middle, the rim's outer face looking `tilt` degrees outward from straight down "
                       "(rim_normal); front tyres TW 0.9 x %.4f wide, rear TWR 1.1 x %.4f, as Kit.wheel builds them; fixed to "
                       "the body (no suspension travel): %.2f round each tilted tyre to its housing and over its back"
                       % (WHEEL_S, WHEEL_S, CLEAR),
        "jets_FL_FR_RL_RR": [[round(float(v), 4) for v in w["at"]] for w in ws], "jets_direction": [0, -1, 0],
        "glow": glow, "lamps": lamps,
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
        "hit_note": "half width over the tilted tyres and the pods (the tyres' outer edges %.3f, their bounding cylinders' "
                    "%.3f)" % (wx, wx_cyl),
        "yoke": {"hub": list(YOKE["at"]), "tilt_deg": YOKE["tilt"], "column_from": list(COLUMN[0]), "column_to": list(COLUMN[1]),
                 "clear_disc": [YOKE["disc"], YOKE["depth"]]},
        "tail_blade_y": TAIL_BLADE["y"], "head_blade_y_centre": NOSE_BLADE["y"],
        "plate_recess": {"at": [round(float(v), 3) for v in t["plate"]["at"]], "normal": [round(float(v), 3) for v in t["plate"]["normal"]]},
    }


if __name__ == "__main__":
    main()
