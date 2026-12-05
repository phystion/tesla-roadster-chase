"""carlib: shared helpers for the Toolbox cars' first-person cabins (phase 1: files + pictures), Blender 5.2 headless.

FRAME: every number here is the game's car frame (studs, the wheels stand on y = 0, +Y up, -Z = the nose, +X = the car's
right). Blender's own frame (z up) is used only inside g2b / b2g: game (x, y, z) -> Blender (x, -z, y), a proper rotation.
Mesh helpers after improve\\Solara\\model.py, render helpers after improve\\Solara\\tools\\honest.py (the exported OBJs drawn
with their own normals, as Roblox draws them). Imported by the cars' own scripts (sys.path), never run alone.
"""
import bpy, bmesh, hashlib, json, math, os, time
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

T0 = time.time()
ROLES_ALL = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior", "Rim", "Tyre")


def log(*a):
    print("[%6.1f]" % (time.time() - T0), *a, flush=True)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 16), b""):
            h.update(b)
    return h.hexdigest()


# ---------------------------------------------------------------- frames

def g2b(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], -co[:, 2], co[:, 1]]


def b2g(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], co[:, 2], -co[:, 1]]


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


# ---------------------------------------------------------------- the uploader's OBJ form

def read_obj(path):
    """An uploaded OBJ: positions in the car frame (the '# center' line added), one 'vn' per vertex, faces, vertex colours."""
    V, N, F, C, c, s = [], [], [], [], np.zeros(3), None
    for line in open(path):
        if line.startswith("v "):
            q = line.split()
            V.append([float(x) for x in q[1:4]])
            C.append([float(x) for x in q[4:7]] if len(q) >= 7 else [1.0, 1.0, 1.0])
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            p = [x.split("/") for x in line.split()[1:4]]
            F.append([int(q[0]) - 1 for q in p])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
        elif line.startswith("# size"):
            s = np.array([float(x) for x in line.split()[2:5]])
    return {"V": np.array(V) + c, "N": np.array(N), "F": np.array(F, np.int64), "C": np.array(C), "center": c, "size": s}


def write_obj(path, co, nrm, tris, title, colour=(1.0, 1.0, 1.0)):
    """The uploader's form: '# center' / '# size' (the box centre in the car frame and the box size), one
    'v x y z r g b' (positions relative to the centre) and one 'vn' per vertex, 'f a/a/a'. co / nrm per vertex (a vertex
    with two normals is two vertices: a hard edge), tris 0-based. Read back and checked."""
    co, nrm, tris = np.asarray(co, float), np.asarray(nrm, float), np.asarray(tris, np.int64)
    nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=1), 1e-12)[:, None]
    lo, hi = co.min(0), co.max(0)
    c, s = (lo + hi) / 2, hi - lo
    with open(path, "w", newline="\n") as f:
        f.write("# %s\n" % title)
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*c, *s))
        for p in co - c:
            f.write("v %.5f %.5f %.5f %.4f %.4f %.4f\n" % (*p, *colour))
        for n in nrm:
            f.write("vn %.4f %.4f %.4f\n" % tuple(n))
        for a, b, d in tris + 1:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, d, d, d))
    r = read_obj(path)
    assert len(r["F"]) == len(tris) and np.abs(r["V"] - co).max() < 2e-5, (path, "OBJ read-back")
    fn = np.cross(r["V"][r["F"][:, 1]] - r["V"][r["F"][:, 0]], r["V"][r["F"][:, 2]] - r["V"][r["F"][:, 0]])
    agree = float(((fn * r["N"][r["F"]].mean(1)).sum(1) > 0).mean())
    return {"tris": int(len(tris)), "verts": int(len(co)), "center": c.round(4).tolist(), "size": s.round(4).tolist(),
            "faces_agreeing_with_normals": round(agree, 4)}


def object_to_obj(ob, path, title):
    """A finished Blender mesh object (its corner normals: smooth by angle, hard edges split) to the uploader's form: one
    vertex per (position, normal) pair."""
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
                index[key] = len(verts); verts.append(key)
            ids.append(index[key])
        tris.append(ids)
    P = np.array([v[0] for v in verts]); Nn = np.array([v[1] for v in verts])
    return write_obj(path, P, Nn, np.array(tris), title)


# ---------------------------------------------------------------- triangle parts (arrays, game frame)

class Part:
    """Triangles with a material index per face and optional hard edges (vertex pairs)."""

    def __init__(self, co, tv, mi=0, sharp=()):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.tv = np.asarray(tv, np.int64).reshape(-1, 3)
        self.mi = np.broadcast_to(np.asarray(mi, np.int64), (len(self.tv),)).copy()
        self.sharp = np.asarray(sharp, np.int64).reshape(-1, 2)

    def mirrored(self):
        return Part(self.co * (-1, 1, 1), self.tv[:, ::-1], self.mi, self.sharp)

    def moved(self, d):
        return Part(self.co + np.asarray(d, float), self.tv, self.mi, self.sharp)

    def turned(self, R, about=(0, 0, 0)):
        a = np.asarray(about, float)
        return Part((self.co - a) @ np.asarray(R, float).T + a, self.tv, self.mi, self.sharp)


def join_parts(parts):
    parts = [p for p in parts if p is not None and len(p.tv)]
    cos, tvs, mis, sh, base = [], [], [], [], 0
    for p in parts:
        cos.append(p.co); tvs.append(p.tv + base); mis.append(p.mi); sh.append(p.sharp + base); base += len(p.co)
    return Part(np.vstack(cos), np.vstack(tvs), np.concatenate(mis), np.vstack(sh) if sh else ())


def obj_part(path, mi=0):
    r = read_obj(path)
    return Part(r["V"], r["F"], mi)


def tri_split(co, quads):
    a, b, c, d = np.asarray(quads).T
    ac = np.linalg.norm(co[a] - co[c], axis=1)
    bd = np.linalg.norm(co[b] - co[d], axis=1)
    t1 = np.where((ac <= bd)[:, None], np.c_[a, b, c], np.c_[a, b, d])
    t2 = np.where((ac <= bd)[:, None], np.c_[a, c, d], np.c_[b, c, d])
    tv = np.vstack([t1, t2])
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2])
    return tv[ok]


def orient_by(part, core):
    c = part.co[part.tv].mean(1)
    n = np.cross(part.co[part.tv[:, 1]] - part.co[part.tv[:, 0]], part.co[part.tv[:, 2]] - part.co[part.tv[:, 0]])
    want = c - np.array([core(x) for x in c])
    flip = (n * want).sum(1) < 0
    part.tv[flip] = part.tv[flip][:, ::-1]
    return part


def box_part(lo, hi, mi=0):
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    co = np.array([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], float)
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    tv = np.array([t for a, b, c, d in q for t in ((a, b, c), (a, c, d))])
    return Part(co, tv, mi, [(a, b) for a, b in ((0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4),
                                                  (0, 4), (1, 5), (2, 6), (3, 7))])


def obox(centre, axes, half, mi=0):
    """An oriented box: centre, three unit axes (rows: the box's x, y, z in the car frame), half sizes."""
    b = box_part(-np.asarray(half, float), np.asarray(half, float), mi)
    return Part(b.co @ np.asarray(axes, float) + np.asarray(centre, float), b.tv, b.mi, b.sharp)


AXES = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}  # (outline u axis, outline v axis, extrusion axis)


def prism(outline, a0, a1, axis, mi=0, sharp=True):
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
    sh = ([(j, (j + 1) % n) for j in range(n)] + [(n + j, n + (j + 1) % n) for j in range(n)]) if sharp else ()
    p = Part(co, tv, mi, sh)
    centre = co.mean(0)
    return orient_by(p, lambda x: centre)


def rrect(u0, u1, v0, v1, r, n=4):
    """A rectangle with rounded corners of radius r (n steps a corner), counter-clockwise."""
    pts = []
    for cu, cv, a0 in ((u1 - r, v0 + r, -math.pi / 2), (u1 - r, v1 - r, 0.0), (u0 + r, v1 - r, math.pi / 2),
                       (u0 + r, v0 + r, math.pi)):
        for k in range(n + 1):
            a = a0 + (math.pi / 2) * k / n
            pts.append((cu + r * math.cos(a), cv + r * math.sin(a)))
    return pts


def lathe(profile, n, mats, axis="z", centre=(0, 0, 0), sharp_rows=()):
    """A surface of revolution: profile [(r, h)] (h along the axis), n steps round, mats = material per profile segment."""
    profile = np.asarray(profile, float)
    ang = 2 * math.pi * np.arange(n) / n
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
    a, b, c, d = quads.T
    tv = np.vstack([np.c_[a, b, c], np.c_[a, c, d]])
    src = np.r_[np.arange(len(quads)), np.arange(len(quads))]
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2])
    tv, src = tv[ok], src[ok]
    # outward: the faces of the first band point away from the axis
    nrm = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    rad = co[tv].mean(1) * (1, 1, 0)
    if (nrm * rad).sum() < 0:
        tv = tv[:, ::-1]
    sharp = [(rings[k][j], rings[k][(j + 1) % n]) for k in sharp_rows for j in range(n) if profile[k][0] > 1e-6]
    if axis == "x":
        co = co[:, [2, 0, 1]]
    elif axis == "y":
        co = co[:, [1, 2, 0]]
    return Part(co + np.asarray(centre, float), tv, np.asarray(qm)[src], sharp)


def rod(a, b, r, n=12, mi=0):
    """A closed cylinder from a to b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    p = lathe([(0.0, 0.0), (r, 0.0), (r, L), (0.0, L)], n, [mi] * 3, sharp_rows=(1, 2))
    R = np.array(Vector((0, 0, 1)).rotation_difference(Vector(unit(b - a))).to_matrix())
    return Part(p.co @ R.T + a, p.tv, p.mi, p.sharp)


def ball(c, r, n=10, mi=0):
    prof = [(r * math.sin(t), -r * math.cos(t)) for t in np.linspace(0, math.pi, n // 2 + 1)]
    prof[0], prof[-1] = (0.0, -r), (0.0, r)
    p = lathe(prof, n, [mi] * (len(prof) - 1))
    return p.moved(c)


def loft_closed(rings, mi=0):
    """A closed solid from rings (each the same count of 3D points, a closed loop), capped at both ends by fans."""
    R = np.asarray(rings, float)
    n, m, _ = R.shape
    co = R.reshape(-1, 3)
    grid = np.arange(n * m).reshape(n, m)
    quads = [(grid[i, j], grid[i, (j + 1) % m], grid[i + 1, (j + 1) % m], grid[i + 1, j]) for i in range(n - 1) for j in range(m)]
    tv = tri_split(co, np.array(quads))
    cen = np.array([R[0].mean(0), R[-1].mean(0)])
    caps = [(grid[0][(j + 1) % m], grid[0][j], n * m) for j in range(m)] + [(grid[-1][j], grid[-1][(j + 1) % m], n * m + 1) for j in range(m)]
    co = np.vstack([co, cen]); tv = np.vstack([tv, caps])
    sharp = [(grid[0][j], grid[0][(j + 1) % m]) for j in range(m)] + [(grid[-1][j], grid[-1][(j + 1) % m]) for j in range(m)]
    return outward(Part(co, tv, mi, sharp))


# ---------------------------------------------------------------- Blender objects (the frame turns here only)

PLACEHOLDER = []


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
    if me is not None and me.users == 0:
        bpy.data.meshes.remove(me)


def boolean(base, cutters, op="DIFFERENCE"):
    """base minus (or plus / and) cutter parts, the EXACT solver, faces keeping their material indices. One cutter a call is
    safest (a many-operand boolean has dropped parts before: improve\\Solara)."""
    cutters = [c for c in cutters if c is not None and len(c.tv)]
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
    ob = to_object(part, "weld")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-10], context="FACES")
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
    ob = to_object(part, "orient")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def planar_dissolve(part, angle=0.6):
    ob = to_object(part, "dissolve")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False,
                             verts=list(bm.verts), edges=list(bm.edges), delimit={"MATERIAL", "SHARP"})
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def quality(part):
    co, tv = part.co, part.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keys = {tuple(sorted(t)) for t in tv.tolist()}
    used = np.zeros(len(co), bool); used[tv.ravel()] = True
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1)
    _, cnt = np.unique(e[:, 0] * (len(co) + 1) + e[:, 1], return_counts=True)
    return {"tris": int(len(tv)), "degenerate": int((area < 1e-10).sum()), "doubled": int(len(tv) - len(keys)),
            "unused_vertices": int((~used).sum()), "open_edges": int((cnt == 1).sum()), "non_manifold_edges": int((cnt > 2).sum())}


def bvh(part):
    return BVHTree.FromPolygons(part.co.tolist(), part.tv.tolist())


def finish(part, name, smooth_angle=35.0, weighted=True):
    """A finished mesh object: smooth by angle, the part's hard edges kept, face-area weighted normals."""
    ob = to_object(part, name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth_angle), keep_sharp_edges=True)
    if weighted:
        ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = name
    return ob


# ---------------------------------------------------------------- rays

def cast(tree, o, d, dist=1e9):
    h = tree.ray_cast(Vector(o), Vector(d), dist)
    return h if h[0] is not None else None


def all_hits(tree, o, d, dist=60.0):
    """Every surface the ray o + t d (d unit) meets: [(t, point, normal, face index)]."""
    out, o, d, t = [], Vector(o), Vector(d).normalized(), 0.0
    while t < dist:
        h = tree.ray_cast(o + d * t, d, dist - t)
        if h[0] is None:
            break
        tt = t + (h[0] - (o + d * t)).length
        out.append((tt, np.array(h[0]), np.array(h[1]), h[2]))
        t = tt + 1e-4
    return out


def inside_solid(tree, p):
    """Ray parity straight up: p inside the closed parts of tree."""
    n, o, d = 0, Vector(p), Vector((0.0, 1.0, 0.0))
    while True:
        h = tree.ray_cast(o, d)
        if h[0] is None:
            return n % 2 == 1
        n += 1
        o = h[0] + d * 1e-5


# ---------------------------------------------------------------- the game's fixed numbers

SEAT_X = 1.30                 # VehicleService SEATS: the hips at x -+1.30, z +0.60; the cushion top about 0.88
SEAT_Z = 0.60
RECLINE = math.radians(18.0)  # DriverPose.RECLINE
HEAD_TOP = 3.83               # VehicleService MaxHead 1.98 + the chassis centre's 1.85 (CharacterService scales a taller one)
DP_HIP = np.array((-1.30, 1.35, 0.75))   # DriverPose.HIP (the stand-in capsules of systems3's section 8)
DP_THIGH = 102.0              # DriverPose.POSE.thigh
DP_GRIP = np.array((0.43, -0.01, 0.0))   # DriverPose.YOKE.grip (right grip in the yoke frame; left = -x)
TORSO_U = np.array((0.0, math.cos(RECLINE), math.sin(RECLINE)))
TORSO_B = np.array((0.0, -math.sin(RECLINE), math.cos(RECLINE)))
FP_PITCH = -5.0               # CameraController FP_REST_PITCH
FP_HFOV = 100.0               # CameraController FP_HFOV (the vertical field from the aspect)
SCREEN_RATIO = 387 / 800      # BodyKits.Screen
ROADSTER = {"screen_reach_16x9": 1.20, "screen_rise": -4.2}   # the yardstick (systems3\REPORT.md)


def yoke_frame(at, tilt=20.0):
    """BodyKits.yokeFrame: CFrame.new(at) * Angles(-tilt, 0, 0): x right, y up, +z toward the driver. -> (origin, R) with
    R's columns the frame's axes in the car frame."""
    t = math.radians(-tilt)
    R = np.array(((1, 0, 0), (0, math.cos(t), -math.sin(t)), (0, math.sin(t), math.cos(t))))
    return np.asarray(at, float), R


def screen_frame(at, yaw=22.0, tilt=12.0, width=1.3):
    """BodyKits.screenFrame: CFrame.new(at) * Angles(0, -yaw, 0) * Angles(-tilt, 0, 0); its +Z = the display's face (toward
    the cabin). -> (centre, R (columns = axes), size)."""
    w = min(max(width, 0.6), 1.5)
    a, t = math.radians(-yaw), math.radians(-tilt)
    Ry = np.array(((math.cos(a), 0, math.sin(a)), (0, 1, 0), (-math.sin(a), 0, math.cos(a))))
    Rx = np.array(((1, 0, 0), (0, math.cos(t), -math.sin(t)), (0, math.sin(t), math.cos(t))))
    return np.asarray(at, float), Ry @ Rx, np.array((w, w * SCREEN_RATIO, 0.04))


def fp_basis(pitch_deg, yaw_deg=0.0):
    """The first-person camera's axes: yaw (degrees, + = turned to the right) then pitch (+ = up), looking along -Z at 0."""
    y, p = math.radians(yaw_deg), math.radians(pitch_deg)
    fwd = np.array((math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p)))
    right = np.array((math.cos(y), 0.0, math.sin(y)))
    up = np.cross(right, fwd)
    return fwd, right, up


def in_view(eye, p, aspect, pitch=FP_PITCH):
    """systems3 section 8's inView: the game's rest camera (pitch -5, 100 degrees across, the vertical field from the
    aspect, clamped 56 .. 74): the point's place in the half picture (+-1 = the edges) and whether it is in front."""
    fwd, right, up = fp_basis(pitch)
    q = np.asarray(p, float) - np.asarray(eye, float)
    z = q @ fwd
    vfov = min(max(math.degrees(2 * math.atan(math.tan(math.radians(FP_HFOV / 2)) / aspect)), 56), 74)
    th = math.tan(math.radians(vfov) / 2)
    return (q @ right) / z / (th * aspect), (q @ up) / z / th, z > 0


# ---------------------------------------------------------------- seated stand-ins

def dummy_boxes(sx, hip=(1.10, 0.62), head_z=1.12, arms_to=None):
    """The seated dummy (improve\\Solara's) at x = sx * SEAT_X: {name: (centre, axes, half)}: torso 2.0 wide, head 1.1 with
    its top at HEAD_TOP, legs to the floor at z -2.2; the driver's arms to the yoke's grips (arms_to = the hub)."""
    x = sx * SEAT_X
    I = np.eye(3)
    H = np.array((x, hip[0], hip[1]))
    T = np.array(((1.0, 0, 0), TORSO_U, TORSO_B))
    shin = unit((0.0, -0.53, -0.85))
    S = np.array(((1.0, 0, 0), shin, np.cross((1.0, 0, 0), shin)))
    boxes = {
        "pelvis": ((x, 1.12, 0.62), I, (0.95, 0.26, 0.50)),
        "thighs": ((x, 1.22, -0.30), I, (0.90, 0.24, 0.85)),
        "shins": ((x, 1.06, -1.48), S, (0.88, 0.36, 0.20)),
        "feet": ((x, 0.90, -1.95), I, (0.88, 0.13, 0.26)),
        "torso": (H + TORSO_U * 0.95, T, (1.0, 0.95, 0.45)),
        "head": ((x, HEAD_TOP - 0.55, head_z), I, (0.55, 0.55, 0.55)),
    }
    if arms_to is not None and sx < 0:
        hub = np.asarray(arms_to, float)
        for s in (-1, 1):
            sh = np.array((x + s * 0.80, 2.72, 1.05))
            el = np.array((x + s * 0.62, 2.05, 0.35))
            hand = hub + np.array((s * 0.40, -0.02, 0.0))
            for name, a, b in (("upper%d" % s, sh, el), ("fore%d" % s, el, hand)):
                d = unit(b - a)
                side = unit(np.cross(d, (1.0, 0, 0)))
                boxes[name] = ((a + b) / 2, np.array((np.cross(side, d), d, side)), (0.18, np.linalg.norm(b - a) / 2, 0.18))
    return boxes


def dummy_part(arms_to=None, mi=0):
    return join_parts([obox(*v, mi=mi) for sx in (-1, 1) for v in dummy_boxes(sx, arms_to=arms_to).values()])


def box_points(centre, axes, half, step=0.06):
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


def capsules(yoke=None):
    """systems3 section 8's stand-in capsules from DriverPose's numbers (a block rig's thickness, fuller than any avatar
    part): [(name, a, b, r)]; the driver's hands on the yoke's grips (yoke = (origin, R) or the Roadster's)."""
    yo, yR = yoke if yoke is not None else yoke_frame((-1.3, 2.6, -0.36))
    up = TORSO_U
    caps = []
    for who, m in (("driver", 1), ("passenger", -1)):
        H = np.array((DP_HIP[0] * m, DP_HIP[1], DP_HIP[2]))
        for s in (-1, 1):
            caps.append((who + " torso", H + (s * 0.45, 0, 0), H + (s * 0.45, 0, 0) + up * 1.5, 0.55))
            hipS = H + (s * 0.5, 0, 0)
            th = math.radians(DP_THIGH - 90)
            knee = hipS + np.array((0, math.sin(th), -math.cos(th))) * 1.1
            caps.append((who + " thigh", hipS, knee, 0.5))
            caps.append((who + " shin", knee, knee + np.array((0, -math.sin(th), -math.cos(th))) * 1.1, 0.45))
            shoulder = H + up * 1.45 + (s * 0.95, 0, 0)
            if who == "driver":
                hand = yo + yR @ np.array((s * DP_GRIP[0], DP_GRIP[1], DP_GRIP[2]))
            else:
                hand = np.array((H[0] + s * 0.35, 1.75, 0.0))
            elbow = (shoulder + hand) / 2 + np.array((s * 0.25, -0.2, 0))
            caps.append((who + " upper arm", shoulder, elbow, 0.5))
            caps.append((who + " forearm", elbow, hand, 0.45))
            caps.append((who + " hand", hand, hand, 0.4))
        caps.append((who + " head", H + up * 2.05, H + up * 2.05, 0.65))
    return caps


def seg_dist(p, a, b):
    ab = b - a
    l2 = ab @ ab
    t = 0.0 if l2 < 1e-12 else min(max((p - a) @ ab / l2, 0.0), 1.0)
    return float(np.linalg.norm(p - (a + ab * t)))


# ---------------------------------------------------------------- the game's yoke (Visuals buildYoke) as a mesh, for pictures and
# the swept solid

def yoke_part(at, tilt=20.0, angle=0.0, mi=(0, 1, 2)):
    """The Roadster's parts yoke (Visuals buildYoke, part for part, shapes simplified to boxes / rods / balls) in the yoke
    frame turned `angle` degrees about its axis (the steering), placed at the row's yoke. mi = (leather hub, white grips,
    chrome / piano): material indices for pictures."""
    hub_m, grip_m, chrome_m = mi
    parts = []
    for a in (0, 60, 120):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        R = np.array(((c, -s, 0), (s, c, 0), (0, 0, 1)))
        parts.append(obox((0, 0, 0), R.T, (0.085, 0.15, 0.04), hub_m))
    for s in (-1, 1):
        top, bottom = np.array((s * 0.425, 0.18, 0)), np.array((s * 0.43, -0.2, 0))
        parts.append(rod((s * 0.43, -0.21, 0), (s * 0.43, 0.19, 0), 0.065, 12, grip_m))
        parts.append(rod(top, (s * 0.3, 0.255, 0), 0.06, 10, grip_m))
        parts.append(rod(bottom, (s * 0.31, -0.27, 0), 0.06, 10, grip_m))
        parts.append(ball(top, 0.065, 10, grip_m)); parts.append(ball(bottom, 0.065, 10, grip_m))
        parts.append(box_part((s * 0.35 - 0.035, -0.18, -0.038), (s * 0.35 + 0.035, 0.16, 0.062), hub_m))
        parts.append(rod((s * 0.11, 0.05, 0.01), (s * 0.31, 0.16, 0.01), 0.02, 8, chrome_m))
        parts.append(rod((s * 0.11, -0.06, 0.01), (s * 0.31, -0.2, 0.01), 0.02, 8, chrome_m))
        parts.append(box_part((s * 0.21 - 0.05, -0.035, 0.015), (s * 0.21 + 0.05, 0.035, 0.045), chrome_m))
    p = join_parts(parts)
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    Rz = np.array(((c, -s, 0), (s, c, 0), (0, 0, 1)))
    o, R = yoke_frame(at, tilt)
    return Part((p.co @ Rz.T) @ R.T + o, p.tv, p.mi)


def yoke_swept(at, tilt=20.0):
    """The yoke's swept solid (a full turn about its axis, more than its +-75 degree lock): its profile radius per 0.02 of
    depth along the axis, from the parts yoke's own points (systems3 section 8's measure)."""
    p = yoke_part(at, tilt)
    o, R = yoke_frame(at, tilt)
    q = (p.co - o) @ R
    r = np.hypot(q[:, 0], q[:, 1])
    return {"z": q[:, 2], "r": r, "zmin": float(q[:, 2].min()), "zmax": float(q[:, 2].max()), "rmax": float(r.max()), "o": o, "R": R}


def clear_of_swept(sw, pts, pad=0.0, mask=False):
    """The least clearance of points from the yoke's swept solid (< 0 = inside), the count inside (+ which, mask=True)."""
    q = (np.asarray(pts, float) - sw["o"]) @ sw["R"]
    r = np.hypot(q[:, 0], q[:, 1]) - pad
    SL = 0.02
    prof = {}
    for z, rr in zip(sw["z"], sw["r"]):
        k = int(math.floor(z / SL))
        prof[k] = max(prof.get(k, 0.0), rr)
    inside, near = 0, 9e9
    m = np.zeros(len(q), bool)
    for i, (qz, rr) in enumerate(zip(q[:, 2], r)):
        if sw["zmin"] - pad <= qz <= sw["zmax"] + pad:
            k = int(math.floor(qz / SL))
            Rs = max(prof.get(k - 1, 0.0), prof.get(k, 0.0), prof.get(k + 1, 0.0))
            if rr < Rs:
                inside += 1; m[i] = True
            near = min(near, rr - Rs)
        else:
            dz = sw["zmin"] - qz if qz < sw["zmin"] else qz - sw["zmax"]
            near = min(near, math.hypot(dz, max(0.0, rr - sw["rmax"])) - pad)
    return (float(near), int(inside), m) if mask else (float(near), int(inside))


def screen_part(at, yaw, tilt, width, stalk=None, mi=(0, 1, 2)):
    """Visuals buildCenterScreen: the bezel (the display + (0.08, 0.08, 0.012), 0.028 behind it), the display part
    "CenterScreen" (width x width*387/800 x 0.04) and the stalk (0.09 thick) from behind the display to `stalk`.
    -> (Part, display centre, R, size, bezel centre, bezel size). mi = (bezel, display, stalk)."""
    c, R, size = screen_frame(at, yaw, tilt, width)
    bez = size + np.array((0.08, 0.08, 0.012))
    bc = c + R @ np.array((0, 0, -0.028))
    parts = [obox(bc, R.T, bez / 2, mi[0]), obox(c, R.T, size / 2, mi[1])]
    if stalk is not None:
        parts.append(rod(c + R @ np.array((0, -size[1] * 0.12, -0.06)), np.asarray(stalk, float), 0.045, 10, mi[2]))
    return join_parts(parts), c, R, size, bc, bez
