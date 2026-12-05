"""Nightfall, remodel round 5: the aggressive hypercar of the three future cars for Tesla Roadster Chase, built by code
(Blender 5.2, headless). Round 4 put it on the game's own six-spoke wheel in real arches; round 5 (the user: "make sure
models look like modern futuristic cars"; improve/BRIEF_Round6_modern.md) restyles it as a 2030 design-studio car: ONE line
from a blade nose over a cab-forward dark canopy and a fastback to a flat active-aero pad and a Kamm edge; a taut skin with
two feature lines a side; a closed nose with two air curtains outlined in light under slim lamp blades; light lines along
the sill undercuts and round a deep diffuser; flying buttresses over dark tunnels beside the canopy; a near-black violet.

"D:\\Program Files\\Steam\\steamapps\\common\\Blender\\blender.exe" --background --factory-startup --python model.py -- [--quick]
    [--views front3q,side,...] [--round N]

Everything is built in the GAME frame: studs, +Y up from the road (y = 0), nose toward -Z, +X = the car's right. The renders
turn it into Blender's frame (x, -z, y). Writes (all beside this file):
  export/<Role>.obj           one mesh per role in the game frame (absolute positions, per-corner normals)
  export/upload/<Role>.obj    the same in the form tools/upload_obj.py writes and tools/kit_upload.lua reads (positions
                              about the mesh's box centre, "# center" / "# size", one v + vn per corner key, white colour)
  export/report.json          triangles, bounds, the BodyKits numbers, every check
  renders/*.png               front3q, rear3q, side, silhouette_side (the car black on white), top, front, rear, below,
                              low, steer (top, fronts turned 32 degrees), interior_driver, interior_cutaway, wire,
                              front3q_colour, rear3q_colour, colours (the game's wheel is drawn by a stand-in in every
                              outside view; it is never exported); sheet.py then writes old_vs_new_side.png
--quick: build and render the named views only (renders/wip_<view>.png), no export, no checks.
--round N: also copy front3q.png, side.png and silhouette_side.png to renders/rounds/<view>_r<N>.png.
Helpers for meshes, booleans and stills follow [UPDATE TREES\\future-cars\\tools\\model_cars.py (the script that made the old
Nightfall); the shapes are new.
"""
import bpy, bmesh, json, math, os, shutil, sys, time
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT = os.path.join(HERE, "export")
RENDERS = os.path.join(HERE, "renders")
T0 = time.time()
DEBUG = False

# material slots (one tone per role; Interior has two slots only so the checks can tell the cabin shell from the seats)
# Round 3 (the Roadsters' language): the cabin is dark (its shell IN and the seats' frames IS export as Trim, which the row's
# `trim` colour paints and the player cannot recolour); the seats' inserts IC are the only Interior (the player's cabin colour).
# Two glass meshes: GL the side windows, GR the windscreen / roof / rear sheet (darker: its own transparency in the template).
P, TR, AC, HL, TL, GL, IN, IS, IC, GR = range(10)
ROLE_OF = ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Trim", "Trim", "Interior", "GlassRoof"]
ROLES = ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "GlassRoof", "Interior"]
GLASS_ROLES = ("Glass", "GlassRoof")
GLASS_T = {"Glass": 0.28, "GlassRoof": 0.20}  # recommended Transparency of each glass part (the brief: 0.2 .. 0.4)
NSLOTS = 10
CAR_MAX, INTERIOR_MAX, MESH_MAX = 12000, 4000, 10000
SMOOTH_ANGLE = 28.0  # degrees: sharper edges are hard; the designed creases are marked hard whatever their angle


def log(*a):
    print("[%6.1f]" % (time.time() - T0), *a, flush=True)


# ---------------------------------------------------------------- small maths

def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-12)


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
    poly = np.asarray(poly, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(poly, axis=0), axis=1))]
    if d[-1] < 1e-12:
        return np.repeat(poly[:1], n, 0)
    s = np.linspace(0, d[-1], n)
    return np.stack([np.interp(s, d, poly[:, k]) for k in range(poly.shape[1])], 1)


# ---------------------------------------------------------------- mesh parts (arrays)

class Part:
    """Triangles with a material slot per face and optional hard edges (vertex pairs)."""

    def __init__(self, co, tv, mi, sharp=()):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.tv = np.asarray(tv, np.int64).reshape(-1, 3)
        self.mi = np.broadcast_to(np.asarray(mi, np.int64), (len(self.tv),)).copy()
        self.sharp = np.asarray(sharp, np.int64).reshape(-1, 2)

    def mirrored(self):
        return Part(self.co * (-1, 1, 1), self.tv[:, ::-1], self.mi, self.sharp)

    def moved(self, M3=None, t=(0, 0, 0)):
        co = self.co if M3 is None else self.co @ np.asarray(M3).T
        return Part(co + np.asarray(t, float), self.tv, self.mi, self.sharp)


def join_parts(parts):
    cos, tvs, mis, sh, base = [], [], [], [], 0
    for p in parts:
        cos.append(p.co); tvs.append(p.tv + base); mis.append(p.mi); sh.append(p.sharp + base); base += len(p.co)
    return Part(np.vstack(cos), np.vstack(tvs), np.concatenate(mis), np.vstack(sh) if sh else ())


def tri_split(co, quads):
    """Each quad (a, b, c, d) as two triangles along its shorter diagonal; degenerate ones dropped."""
    quads = np.asarray(quads)
    a, b, c, d = quads.T
    ac = np.linalg.norm(co[a] - co[c], axis=1)
    bd = np.linalg.norm(co[b] - co[d], axis=1)
    t1 = np.where((ac <= bd)[:, None], np.c_[a, b, c], np.c_[a, b, d])
    t2 = np.where((ac <= bd)[:, None], np.c_[a, c, d], np.c_[b, c, d])
    tv = np.vstack([t1, t2])
    src = np.r_[np.arange(len(quads)), np.arange(len(quads))]
    area = np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    ok = (tv[:, 0] != tv[:, 1]) & (tv[:, 1] != tv[:, 2]) & (tv[:, 0] != tv[:, 2]) & (area > 1e-10)
    return tv[ok], src[ok]


def grid_quads(grid, wrap=False):
    g = np.asarray(grid)
    ni, nj = g.shape
    js = range(nj if wrap else nj - 1)
    return [(g[i, j], g[i, (j + 1) % nj], g[i + 1, (j + 1) % nj], g[i + 1, j]) for i in range(ni - 1) for j in js]


def cap_polygon(verts, loop):
    """Triangles filling a planar loop of vertex ids (bmesh triangle fill: concave loops too)."""
    bm = bmesh.new()
    vs = [bm.verts.new(verts[i]) for i in loop]
    es = [bm.edges.new((vs[k], vs[(k + 1) % len(vs)])) for k in range(len(vs))]
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=es)
    idx = {v: loop[k] for k, v in enumerate(vs)}
    tris = [[idx[v] for v in f.verts] for f in bm.faces if len(f.verts) == 3 and all(v in idx for v in f.verts)]
    bm.free()
    return np.array(tris, np.int64).reshape(-1, 3)


# ---------------------------------------------------------------- Blender objects and mesh operations

PLACEHOLDER = []


def placeholder_materials():
    while len(PLACEHOLDER) < NSLOTS:
        PLACEHOLDER.append(bpy.data.materials.new("slot%02d" % len(PLACEHOLDER)))
    return PLACEHOLDER


def to_object(part, name):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(part.co)); me.vertices.foreach_set("co", part.co.astype("f4").ravel())
    me.loops.add(len(part.tv) * 3); me.loops.foreach_set("vertex_index", part.tv.astype("i4").ravel())
    me.polygons.add(len(part.tv))
    me.polygons.foreach_set("loop_start", np.arange(0, len(part.tv) * 3, 3, dtype="i4"))
    me.update(calc_edges=True)
    me.polygons.foreach_set("material_index", part.mi.astype("i4"))
    for m in placeholder_materials():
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
    if me is not None and me.users == 0:
        bpy.data.meshes.remove(me)


def boolean(base, operands, op="DIFFERENCE"):
    """base Part minus / plus closed operand Parts (Blender's exact solver); faces keep their material slots."""
    if not operands:
        return base
    ob = to_object(base, "bool_base")
    cobs = [to_object(c, "bool_op") for c in operands]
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
    """Merge coincident vertices; drop degenerate and doubled faces and loose vertices (sharp edges kept)."""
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


def solid(part):
    return outward(weld(part))


def planar_dissolve(part, angle=0.4):
    """Merge coplanar faces of one material and re-triangulate (fewer triangles, same shape); sharp edges and material
    borders stay."""
    ob = to_object(part, "dissolve")
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), use_dissolve_boundaries=False, verts=bm.verts,
                             edges=bm.edges, delimit={"MATERIAL", "SHARP"})
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges)  # (a sliver left by the triangulation)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3], quad_method="BEAUTY", ngon_method="BEAUTY")
    bm.to_mesh(ob.data); bm.free()
    out = from_object(ob)
    drop(ob)
    return out


def close_half(part):
    """Drop the faces on the symmetry plane, snap its vertices to x = 0, mirror, weld: the whole part, exactly symmetric."""
    co = part.co.copy()
    on = np.abs(co[:, 0]) < 2e-5
    co[on, 0] = 0.0
    plane = on[part.tv].all(1)
    half = Part(co, part.tv[~plane], part.mi[~plane], part.sharp)
    return weld(join_parts([half, half.mirrored()]), 1e-6)


def bvh(part):
    return BVHTree.FromPolygons(part.co.tolist(), part.tv.tolist())


# ---------------------------------------------------------------- solids

def box(lo, hi, mats):
    """An axis box; mats = one slot or six (-x, +x, -y, +y, -z, +z)."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    co = np.array([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], float)
    faces = [(0, 4, 7, 3), (1, 2, 6, 5), (0, 1, 5, 4), (3, 7, 6, 2), (0, 3, 2, 1), (4, 5, 6, 7)]
    m6 = [mats] * 6 if np.isscalar(mats) else list(mats)
    tv, mi = [], []
    for (a, b, c, d), m in zip(faces, m6):
        tv += [(a, b, c), (a, c, d)]; mi += [m, m]
    edges = [(0, 1), (1, 2), (2, 3), (3, 0), (4, 5), (5, 6), (6, 7), (7, 4), (0, 4), (1, 5), (2, 6), (3, 7)]
    return solid(Part(co, tv, mi, edges))


def oriented_box(centre, axes, half, mats):
    """A box at `centre` with unit `axes` (3 x 3 rows) and half sizes; mats as box()."""
    b = box((-half[0], -half[1], -half[2]), (half[0], half[1], half[2]), mats)
    return Part(b.co @ np.asarray(axes, float) + np.asarray(centre, float), b.tv, b.mi, b.sharp)


AXES = {"x": (1, 2, 0), "y": (0, 2, 1), "z": (0, 1, 2)}  # (outline u, outline v, extrusion axis)


def prism(outline, a0, a1, axis, mats):
    """A closed prism: a convex 2D outline [(u, v)] extruded from a0 to a1 along `axis` (u / v = the other two axes in
    AXES order). mats = one slot, or (side slots per outline edge list, cap slot)."""
    o = np.asarray(outline, float)
    n = len(o)
    iu, iv, ia = AXES[axis]
    co = np.zeros((2 * n, 3))
    for k, a in enumerate((a0, a1)):
        co[k * n:(k + 1) * n, iu], co[k * n:(k + 1) * n, iv], co[k * n:(k + 1) * n, ia] = o[:, 0], o[:, 1], a
    if np.isscalar(mats):
        side, cap = [mats] * n, mats
    else:
        side, cap = mats
    tv, mi = [], []
    for j in range(n):
        j1 = (j + 1) % n
        tv += [(j, j1, n + j1), (j, n + j1, n + j)]; mi += [side[j], side[j]]
    for k in range(1, n - 1):
        tv += [(0, k + 1, k), (n, n + k, n + k + 1)]; mi += [cap, cap]
    edges = [(j, (j + 1) % n) for j in range(n)] + [(n + j, n + (j + 1) % n) for j in range(n)] + [(j, n + j) for j in range(n)]
    return solid(Part(co, tv, mi, edges))


def slab(poly, normal, d_in, d_out, mats):
    """A prism from a planar convex polygon in 3D (points on a surface), from d_in under it to d_out over it along
    `normal`. mats = one slot or (floor, walls)."""
    poly = np.asarray(poly, float)
    n = unit(normal)
    lo, hi = poly - n * d_in, poly + n * d_out
    k = len(poly)
    co = np.vstack([lo, hi])
    floor, wall = (mats, mats) if np.isscalar(mats) else mats
    tv, mi = [], []
    for j in range(k):
        j1 = (j + 1) % k
        tv += [(j, j1, k + j1), (j, k + j1, k + j)]; mi += [wall, wall]
    for j in range(1, k - 1):
        tv += [(0, j + 1, j), (k, k + j, k + j + 1)]; mi += [floor, wall]
    edges = [(j, (j + 1) % k) for j in range(k)] + [(k + j, k + (j + 1) % k) for j in range(k)] + [(j, k + j) for j in range(k)]
    return solid(Part(co, tv, mi, edges))


def lathe(profile, n, mats, centre=(0, 0, 0), start=0.0, hard_meridians=True):
    """Surface of revolution about +Y: profile [(r, y)], n steps round (n = 8: an octagon; start rotates it); mats = slot
    per profile segment. r = 0 collapses to one vertex. Every ring is a hard edge."""
    profile = np.asarray(profile, float)
    ang = start + 2 * math.pi * np.arange(n) / n
    co, rings = [], []
    for r, y in profile:
        if r < 1e-6:
            rings.append([len(co)] * n); co.append((0.0, y, 0.0))
        else:
            rings.append(list(range(len(co), len(co) + n)))
            co += [(r * math.sin(a), y, r * math.cos(a)) for a in ang]
    co = np.array(co)
    quads, qm = [], []
    for k in range(len(profile) - 1):
        for j in range(n):
            quads.append((rings[k][j], rings[k][(j + 1) % n], rings[k + 1][(j + 1) % n], rings[k + 1][j]))
            qm.append(mats[k])
    tv, src = tri_split(co, quads)
    sharp = [(rings[k][j], rings[k][(j + 1) % n]) for k in range(len(profile)) for j in range(n) if profile[k][0] > 1e-6]
    if hard_meridians:
        sharp += [(rings[k][j], rings[k + 1][j]) for k in range(len(profile) - 1) for j in range(n)
                  if profile[k][0] > 1e-6 and profile[k + 1][0] > 1e-6]
    return solid(Part(co + np.asarray(centre, float), tv, np.asarray(qm)[src], sharp))


def ribbon(path, normals, width, depth, out, mats, mitre0=False, mitre1=False):
    """A closed bar along `path` (points on a surface): its section a rectangle `width` across (in the surface, square to
    the path) from `depth` under the surface to `out` over it, along the surface `normals`. mats = (floor, walls): the
    floor is the face `depth` under the surface (a groove's lit floor when the bar is cut away). mitre0 / mitre1: that end
    is cut by the plane x = 0 (a half part that meets its mirror image there)."""
    Pt = np.asarray(path, float)
    N = unit(np.asarray(normals, float))
    T = unit(np.gradient(Pt, axis=0))
    E = unit(np.cross(N, T))
    N = unit(np.cross(T, E))
    hw = (np.full(len(Pt), width) if np.isscalar(width) else np.asarray(width, float))[:, None] / 2
    rows = [Pt - E * hw - N * depth, Pt + E * hw - N * depth, Pt + E * hw + N * out, Pt - E * hw + N * out]
    R = np.stack(rows, 1)  # (n, 4, 3)
    for end, on in ((0, mitre0), (-1, mitre1)):
        if on:
            t = T[end]
            R[end] = R[end] - t[None, :] * (R[end][:, 0] / t[0])[:, None]
    n = len(Pt)
    co = R.reshape(-1, 3)
    g = np.arange(n * 4).reshape(n, 4)
    floor, wall = mats
    quads, qm = [], []
    for i in range(n - 1):
        for j in range(4):
            quads.append((g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]))
            qm.append(floor if j == 0 else wall)
    quads += [(g[0, 3], g[0, 2], g[0, 1], g[0, 0]), (g[-1, 0], g[-1, 1], g[-1, 2], g[-1, 3])]
    qm += [wall, wall]
    tv, src = tri_split(co, quads)
    sharp = [(g[i, j], g[i + 1, j]) for i in range(n - 1) for j in range(4)] + \
            [(g[i, j], g[i, (j + 1) % 4]) for i in (0, n - 1) for j in range(4)]
    return solid(Part(co, tv, np.asarray(qm)[src], sharp))




def lathe_z(profile, n, mats, centre=(0, 0, 0), start=0.0, hard_meridians=True):
    """lathe() with its axis along +Z: profile [(r, z)]."""
    p = lathe(profile, n, mats, start=start, hard_meridians=hard_meridians)
    co = np.c_[p.co[:, 0], p.co[:, 2], p.co[:, 1]] + np.asarray(centre, float)
    return outward(Part(co, p.tv, p.mi, p.sharp))


def extrude(outline, a0, a1, axis, mats):
    """prism() for any simple outline (concave too): side faces per outline edge, caps by triangle fill. mats = one slot
    or (side slots, cap slot)."""
    o = np.asarray(outline, float)
    n = len(o)
    iu, iv, ia = AXES[axis]
    co = np.zeros((2 * n, 3))
    for k, a in enumerate((a0, a1)):
        co[k * n:(k + 1) * n, iu], co[k * n:(k + 1) * n, iv], co[k * n:(k + 1) * n, ia] = o[:, 0], o[:, 1], a
    side, cap = ([mats] * n, mats) if np.isscalar(mats) else mats
    tv, mi = [], []
    for j in range(n):
        j1 = (j + 1) % n
        tv += [(j, j1, n + j1), (j, n + j1, n + j)]; mi += [side[j], side[j]]
    for base in (0, n):
        t = cap_polygon(co, list(range(base, base + n)))
        tv += [tuple(r) for r in t]; mi += [cap] * len(t)
    edges = [(j, (j + 1) % n) for j in range(n)] + [(n + j, n + (j + 1) % n) for j in range(n)] + [(j, n + j) for j in range(n)]
    return solid(Part(co, tv, mi, edges))


def ngon(cx, cy, r, n, start=0.0):
    a = start + 2 * math.pi * np.arange(n) / n
    return [(cx + r * math.cos(t), cy + r * math.sin(t)) for t in a]


def smooth01(t):
    t = float(np.clip(t, 0.0, 1.0))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the game's wheels (round 4: no longer a hover car)
# The user, after the round-3 renders: "Nightfall needs to not be floating". It stands on THE GAME'S OWN wheel: the
# Roadster's six-spoke wheel and tyre (Visuals: 2.6 across at r 1.3, tyres 0.9 wide at the front and 1.1 at the rear),
# here at the Roadster's own radius. Nothing of the wheel is modelled or exported; the renders put a stand-in there.
WHEEL_R = 1.30                  # the row's radius; the centres stand at y = WHEEL_R
WHEEL_X = 2.80                  # the tyre's middle (the rig's unseen wheels are near x +-2.8)
AXLE_F, AXLE_R = -4.85, 4.95    # where the round-3 arches were
AXLES = (AXLE_F, AXLE_R)
TYRE_HW = (0.45, 0.55)          # half widths of the game's front and rear tyres at r 1.3
STEER = 32.0                    # degrees either way (the rig: 30.9 at full lock, plus Ackermann)
CLEAR = 0.14                    # the well round the tyre inside the body (the brief: 0.12 .. 0.2)
ARCH_R = WHEEL_R + CLEAR        # the well's radius
# the arch opening on the side: the rear one is the well's own edge; the front one 0.03 bigger, because the body's waist
# behind it is inside the tyre's outer face and a steered tyre's shoulder sweeps past the opening's edge there
OPEN_R = {AXLE_F: WHEEL_R + 0.17, AXLE_R: WHEEL_R + 0.14}
LIP_W, LIP_OUT, LIP_DEPTH = 0.11, 0.065, 0.05   # (r19: a bolder rim, so it reads on the black rear quarter too)
LIP_R = {a: OPEN_R[a] + LIP_W / 2 - 0.005 for a in AXLES}   # the lip's middle: its inner edge 0.005 inside the opening
FENDER_R = {a: LIP_R[a] + LIP_W / 2 + 0.06 for a in AXLES}  # the widest crease (and the rear waist line) stay over this


# ---------------------------------------------------------------- the body: lines along the car (GAME frame)
# Round 5 (the user: "make sure models look like modern futuristic cars"; BRIEF_Round6_modern.md): ONE line from the nose
# over the canopy to the tail, a closed blade nose, a taut skin with two feature lines a side (the shoulder crease H that
# wraps the arches and rises to the tail, the sill undercut W), a dark undertray (the lower ~22 %), a fastback to a flat
# active-aero pad and a Kamm edge. Each line is a monotone cubic through 24 knots (x and y against z); the body is a loft
# of sections through them. A half section (right side) runs from the belly's centre round to the top's centre:
#   B belly centre, Bf the flat belly's edge, K the sill blade's foot, R the sill blade's edge, W the undercut's crease
#   (the paint starts here; a light line runs just over it), H the shoulder crease (the widest line), C the body's top
#   edge (the front fender's top that runs into the A pillar's foot, the beltline under the glass, the rear haunch),
#   V the hood's / deck's edge, T top centre.
# Panels: belly and sill blade (Trim), the undercut R-W leaning in (Trim), the door W-H leaning out (Paint, lightly
# crowned), the shoulder H-C, the fender's inner slope / beltline shelf / haunch top C-V, the hood / spine / deck V-T.
LZ = np.array([-8.05, -7.88, -7.66, -7.35, -6.9, -6.2, -5.5, -4.85, -4.2, -3.4, -2.6, -1.6, -0.4, 0.8, 2.0, 3.0,
               3.8, 4.4, 4.95, 5.6, 6.2, 6.6, 7.3, 8.05])
#     z:     -8.05  -7.88  -7.66  -7.35  -6.9   -6.2   -5.5   -4.85  -4.2   -3.4   -2.6   -1.6   -0.4   0.8    2.0    3.0
#             3.8    4.4    4.95   5.6    6.2    6.6    7.3    8.05
LX = {
    "B": [0.0] * 24,
    "Bf": [0.75, 1.05, 1.40, 1.75, 2.02, 2.18, 2.25, 2.28, 2.30, 2.32, 2.32, 2.32, 2.32, 2.32, 2.32, 2.32,
           2.32, 2.30, 2.28, 2.25, 2.22, 2.18, 2.12, 2.05],
    "K": [1.10, 1.50, 1.95, 2.40, 2.72, 2.88, 2.92, 2.94, 2.94, 2.94, 2.94, 2.94, 2.94, 2.94, 2.95, 2.97,
          3.00, 3.02, 3.03, 3.02, 3.00, 2.98, 2.95, 2.90],
    "R": [1.20, 1.65, 2.12, 2.60, 2.92, 3.06, 3.10, 3.12, 3.12, 3.12, 3.12, 3.12, 3.12, 3.12, 3.13, 3.15,
          3.18, 3.20, 3.21, 3.20, 3.18, 3.16, 3.12, 3.06],
    "W": [1.25, 1.72, 2.20, 2.68, 2.98, 3.08, 3.08, 3.06, 3.02, 2.97, 2.95, 2.95, 2.95, 2.96, 2.98, 3.01,
          3.05, 3.08, 3.09, 3.08, 3.06, 3.04, 3.00, 2.95],
    "H": [1.27, 1.78, 2.28, 2.78, 3.08, 3.28, 3.36, 3.40, 3.38, 3.32, 3.28, 3.26, 3.26, 3.28, 3.34, 3.42,
          3.48, 3.51, 3.52, 3.51, 3.48, 3.44, 3.38, 3.30],
    "C": [1.18, 1.62, 2.02, 2.30, 2.44, 2.54, 2.60, 2.62, 2.66, 2.74, 2.84, 2.88, 2.89, 2.89, 2.86, 2.84,
          2.86, 2.90, 2.94, 2.98, 3.00, 3.00, 3.00, 3.00],
    "V": [0.06, 0.30, 0.54, 0.82, 1.08, 1.30, 1.41, 1.48, 1.55, 1.85, 2.25, 2.45, 2.48, 2.48, 2.40, 2.05,
          1.70, 1.50, 1.40, 1.40, 1.50, 1.60, 1.70, 1.80],
    "T": [0.0] * 24,
}
LY = {
    "B": [0.94, 0.66, 0.57, 0.53, 0.51, 0.49, 0.475, 0.46, 0.45, 0.44, 0.43, 0.43, 0.43, 0.43, 0.43, 0.43,
          0.44, 0.46, 0.48, 0.49, 0.50, 0.51, 0.52, 0.53],
    "K": [0.95, 0.68, 0.595, 0.555, 0.535, 0.525, 0.515, 0.51, 0.505, 0.50, 0.50, 0.50, 0.50, 0.50, 0.50, 0.51,
          0.52, 0.53, 0.545, 0.56, 0.575, 0.59, 0.61, 0.63],
    "R": [0.99, 0.80, 0.73, 0.71, 0.73, 0.77, 0.79, 0.80, 0.81, 0.82, 0.82, 0.82, 0.82, 0.82, 0.83, 0.85,
          0.88, 0.92, 0.95, 0.98, 1.00, 1.02, 1.04, 1.06],
    "W": [1.02, 1.01, 1.01, 1.02, 1.04, 1.06, 1.07, 1.08, 1.08, 1.08, 1.08, 1.08, 1.08, 1.09, 1.10, 1.12,
          1.15, 1.18, 1.20, 1.22, 1.24, 1.26, 1.28, 1.30],
    "H": [1.07, 1.16, 1.26, 1.38, 1.70, 2.06, 2.74, 2.88, 2.74, 2.46, 2.34, 2.29, 2.28, 2.32, 2.42, 2.62,
          2.84, 2.97, 3.00, 2.86, 2.72, 2.62, 2.58, 2.54],
    "C": [1.14, 1.36, 1.58, 1.86, 2.30, 2.70, 2.96, 3.08, 3.13, 3.16, 3.14, 3.12, 3.12, 3.13, 3.16, 3.22,
          3.28, 3.28, 3.15, 2.95, 2.77, 2.66, 2.66, 2.66],
    "V": [1.16, 1.40, 1.58, 1.78, 2.00, 2.25, 2.45, 2.60, 2.74, 2.96, 3.06, 3.08, 3.09, 3.10, 3.12, 3.14,
          3.15, 3.14, 3.12, 2.98, 2.80, 2.66, 2.66, 2.66],
    "T": [1.16, 1.40, 1.58, 1.78, 2.00, 2.26, 2.46, 2.62, 2.76, 2.98, 3.04, 3.06, 3.08, 3.10, 3.12, 3.14,
          3.15, 3.14, 3.12, 2.98, 2.80, 2.66, 2.66, 2.66],
}
LY["Bf"] = LY["B"]
KEYS = ["B", "Bf", "K", "R", "W", "H", "C", "V", "T"]
# (from, to, sub segments, crown as a share of the chord, where the crown fades, slot): taut, lightly crowned panels
SEGS = [("B", "Bf", 1, 0.0, None, TR), ("Bf", "K", 1, 0.0, None, TR), ("K", "R", 1, 0.0, None, TR),
        ("R", "W", 1, 0.0, None, TR), ("W", "H", 2, 0.012, None, P), ("H", "C", 1, 0.0, None, P),
        ("C", "V", 2, 0.03, "top", P), ("V", "T", 2, 0.02, "top", P)]
NOSE_DARK_Z = -99.0
SHARP_KEYS = ("K", "R", "W", "H", "C", "V")  # (V: the two creases along the hood, converging to the nose)
DECK_Y = 2.66       # the flat rear pad (z 6.6 .. 8.05): the wing's mount, the fastback's last step
_LP = {k: (pchip(LZ, LX[k]), pchip(LZ, LY[k])) for k in KEYS}
SEG_MATS, KEY_IDX = [], {"B": 0}
for _a, _b, _n, _c, _k, _m in SEGS:
    SEG_MATS += [_m] * _n
    KEY_IDX[_b] = len(SEG_MATS)
NSEC = len(SEG_MATS) + 1
ZST = [-8.05, -7.97, -7.88, -7.78, -7.66, -7.52, -7.35, -7.15, -6.9, -6.6, -6.2, -5.8, -5.4, -4.85,
       -4.3, -3.8, -3.4, -3.1, -2.8, -2.2, -1.6, -1.0, -0.4, 0.2, 0.8, 1.4, 2.0, 2.6, 3.0, 3.4, 3.8, 4.2, 4.6, 4.95,
       5.3, 5.7, 6.1, 6.6, 7.05, 7.5, 7.85, 8.05]
Z_NOSE, Z_TAIL = ZST[0], ZST[-1]


def arch_circle(z, radii):
    """The height of the circle round each wheel centre (y = WHEEL_R; radius radii[axle]) over z, or -9 outside both."""
    best = -9.0
    for a in AXLES:
        r = radii[a]
        dz = z - a
        if abs(dz) < r:
            best = max(best, WHEEL_R + math.sqrt(r * r - dz * dz))
    return best


def key_pts(z):
    kp = {k: np.array([float(fx(z)), float(fy(z))]) for k, (fx, fy) in _LP.items()}
    kp["H"][1] = max(kp["H"][1], arch_circle(z, FENDER_R))   # the shoulder crease wraps over each arch's lip
    return kp


def crown_factor(kind, z):
    if kind == "scoop":   # the scoop's concave crown only between the arches
        return smooth01((z + 3.6) / 0.6) * smooth01((3.4 - z) / 0.8)
    if kind == "top":     # no crown on the flat deck (the wing's mount)
        return smooth01((6.55 - z) / 0.65)
    return 1.0


def section(z):
    """The half section at z: NSEC points (x, y), bottom centre round to top centre."""
    kp = key_pts(z)
    pts = [kp["B"]]
    for a, b, n, c, kind, m in SEGS:
        pa, pb = kp[a], kp[b]
        d = pb - pa
        L = float(np.linalg.norm(d))
        nrm = np.array([d[1], -d[0]]) / max(L, 1e-9)   # outward (the section runs counter-clockwise)
        sg = c * L * crown_factor(kind, z)
        for k in range(1, n + 1):
            t = k / n
            pts.append(pa + d * t + nrm * 4 * sg * t * (1 - t))
    return np.array(pts)


sec_at = section


def half_body():
    ns = len(ZST)
    secs = np.array([section(z) for z in ZST])
    co = np.zeros((ns, NSEC, 3))
    co[:, :, 0], co[:, :, 1], co[:, :, 2] = secs[:, :, 0], secs[:, :, 1], np.asarray(ZST)[:, None]
    grid = np.arange(ns * NSEC).reshape(ns, NSEC)
    verts = list(co.reshape(-1, 3))
    quads, qm = [], []
    iR, iW = KEY_IDX["R"], KEY_IDX["W"]
    for i in range(ns - 1):
        for j in range(NSEC - 1):
            m = SEG_MATS[j]
            if iR <= j < iW and ZST[i + 1] <= NOSE_DARK_Z:
                m = TR
            quads.append((grid[i, j], grid[i, j + 1], grid[i + 1, j + 1], grid[i + 1, j])); qm.append(m)
    V = np.array(verts)
    tv, src = tri_split(V, quads)
    tvs, mats = [tv], list(np.asarray(qm)[src])
    ccf = len(verts); verts.append(np.array([0.0, secs[0, iW, 1], ZST[0]]))
    ccr = len(verts); verts.append(np.array([0.0, secs[-1, iR, 1], ZST[-1]]))
    V = np.array(verts)
    # the nose tip: dark under the cyan line (W), paint above; the tail face: dark under the rocker line, paint above
    for row, cc, js in ((0, ccf, iW), (-1, ccr, iR)):
        for loop, m in (([grid[row, j] for j in range(js + 1)] + [cc], TR), ([cc] + [grid[row, j] for j in range(js, NSEC)], P)):
            t = cap_polygon(V, loop)
            tvs.append(t); mats += [m] * len(t)
    loop = [ccf] + list(grid[:, 0]) + [ccr] + list(grid[::-1, -1])
    t = cap_polygon(V, loop)
    tvs.append(t); mats += [P] * len(t)
    sharp = [(grid[i, KEY_IDX[k]], grid[i + 1, KEY_IDX[k]]) for k in SHARP_KEYS for i in range(ns - 1)]
    for row, cc, js in ((0, ccf, iW), (-1, ccr, iR)):
        sharp += [(grid[row, j], grid[row, j + 1]) for j in range(NSEC - 1)] + [(grid[row, js], cc)]
    return solid(Part(V, np.vstack(tvs), mats, sharp))


def sec_s(z):
    s = section(z)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(s, axis=0), axis=1))]
    return d, s


def at_s(z, sv):
    d, s = sec_s(z)
    return np.array([np.interp(sv, d, s[:, 0]), np.interp(sv, d, s[:, 1]), z])


def s_key(z, key):
    return float(sec_s(z)[0][KEY_IDX[key]])


def s_at_y_side(z, y):
    """Arc length on the side (R .. F) where the section is at height y."""
    d, s = sec_s(z)
    a, b = KEY_IDX["R"], KEY_IDX["C"]
    return float(np.interp(y, s[a:b + 1, 1], d[a:b + 1]))


def s_at_x_top(z, x):
    """Arc length on the top (F .. T) where the section is at x."""
    d, s = sec_s(z)
    a = KEY_IDX["C"]
    return float(np.interp(x, s[a:, 0][::-1], d[a:][::-1]))


def surf_frame(z, sv, dz=0.03, ds=0.012):
    """A point on the body at (z, arc length) and the outward normal there."""
    p = at_s(z, sv)
    a = at_s(z + dz, sv) - at_s(z - dz, sv)
    b = at_s(z, sv + ds) - at_s(z, sv - ds)
    n2 = np.array([b[1], -b[0], 0.0])
    n = np.cross(a, b)
    if n @ n2 < 0:
        n = -n
    return p, unit(n)


def key3(z, key):
    return np.array([*key_pts(z)[key], z])


# ---------------------------------------------------------------- the greenhouse: glass and its body-colour frame
# Round 3: a closed coupe's greenhouse in the Roadsters' manner: the windscreen, roof and rear glass are ONE dark sheet
# (GR) between body-colour rails; under the rails the side windows (GL) sit on a beltline raised to ~3.0, divided by a thin
# dark B pillar where the door ends; body-colour C pillars behind them run onto the rear haunches.
CZ = np.array([-3.80, -3.0, -2.2, -1.4, -0.6, 0.2, 1.0, 1.8, 2.6, 3.4, 4.3, 5.30])
# round 5: the cowl 0.55 further forward (cab-forward); the A pillar's foot on the front fender's top; the roof's crest
# just ahead of the car's middle; the glass narrows behind the seats to a point on the fastback (a teardrop from above)
G0X = [2.50, 2.60, 2.66, 2.70, 2.73, 2.75, 2.75, 2.70, 2.22, 1.60, 1.02, 0.34]   # the glass's base half width
G1X = [2.47, 2.44, 2.40, 2.37, 2.36, 2.36, 2.34, 2.26, 1.88, 1.36, 0.86, 0.30]   # the A pillar, the roof rail
G1Y = [None, 3.24, 3.54, 3.82, 3.99, 4.02, 4.01, 3.96, 3.74, 3.46, 3.18, None]
G2X = [1.20, 1.20, 1.20, 1.20, 1.20, 1.20, 1.19, 1.15, 0.98, 0.74, 0.48, 0.16]   # the roof's crown line
G2Y = [None, 3.17, 3.55, 3.91, 4.15, 4.16, 4.15, 4.11, 3.92, 3.64, 3.30, None]
G3Y = [None, 3.18, 3.57, 3.93, 4.19, 4.185, 4.17, 4.13, 3.94, 3.66, 3.32, None]   # the centre line
Z_HEADER = -0.6    # where the windscreen turns into the roof (the A pillar's top, for the first-person check)
Z_BPILLAR = (1.40, 1.52)  # (round 4's dark B pillar: not built since round 5)
_WB = pchip(CZ, G0X)


def WB(z):
    """The glass's base half width at z."""
    return float(_WB(z))


TUCK = 0.03       # the glass's lower edge under the body's surface
INSET = 0.12      # the cabin's walls inside the glass's base
FLOOR = 0.83      # the cabin floor (fixed by the seats; the belly under it is at 0.43 since round 4)
X_SILL, Y_SILL = 2.28, 1.20  # the sill along each side of the cabin floor (the belly chamfers up outside it)
DASH_FACE = -0.72  # the dash's face toward the seats
DASH_Y = 2.62     # the dash's top at its rear (the brief's limit: 2.75 at z -1.0)
REAR_WALL = 2.75  # the cabin's rear bulkhead
SEAT_X, HIP = 1.30, (1.35, 0.75)  # the game's seats (hip joint y, z: DriverPose.HIP)
RECLINE = math.radians(18)
EYE = (-1.30, 3.45, 1.05)  # the first-person eye (the Roadster's, BodyKits)
YOKE = (-1.30, 2.60, -0.36)  # the game's yoke centre (Visuals YOKE_CF), tilted 20 degrees


def top_y(surf, x, z):
    h = surf.ray_cast(Vector((x, 20.0, z)), Vector((0, -1, 0)))
    return h[0].y if h[0] is not None else None


def dash_top(z):
    """The dash's top: 2.62 over the rear (z >= -1.2), falling toward the windscreen's base."""
    return DASH_Y - 0.16 * float(np.clip((-1.2 - z) / 1.7, 0, 1))


class Canopy:
    """The glass's surface: per z a section G0 (base, on the body), G1 (rail line), G2 (roof crown), G3 (centre), with a
    crown point between each pair (7 points); t = 0 .. 3 runs G0 -> G3 along it."""

    def __init__(self, surf):
        self.surf = surf
        self.cache = {}

        def ends(vals, xs):
            v = list(vals)
            v[0] = top_y(surf, xs[0], CZ[0]) - TUCK
            v[-1] = top_y(surf, xs[-1], CZ[-1]) - TUCK
            return v
        self.g1x, self.g1y = pchip(CZ, G1X), pchip(CZ, ends(G1Y, G1X))
        self.g2x, self.g2y = pchip(CZ, G2X), pchip(CZ, ends(G2Y, G2X))
        self.g3y = pchip(CZ, ends(G3Y, [0.0] * len(CZ)))

    def keys(self, z):
        x0 = WB(z)
        y0 = top_y(self.surf, x0, z)
        return np.array([(x0, y0 - TUCK), (float(self.g1x(z)), float(self.g1y(z))),
                         (float(self.g2x(z)), float(self.g2y(z))), (0.0, float(self.g3y(z)))])

    def section(self, z):
        key = round(float(z), 6)
        if key not in self.cache:
            k = self.keys(z)
            e = smooth01((z - CZ[0]) / 0.5) * smooth01((CZ[-1] - z) / 0.5)  # no crown where the glass meets the body
            pts = [k[0]]
            for a, b, c in ((0, 1, 0.025), (1, 2, 0.035), (2, 3, 0.015)):
                pa, pb = k[a], k[b]
                d = pb - pa
                L = float(np.linalg.norm(d))
                n = np.array([d[1], -d[0]]) / max(L, 1e-9)
                pts += [(pa + pb) / 2 + n * c * L * e, pb]
            self.cache[key] = np.array(pts)
        return self.cache[key]

    def point(self, z, t):
        s = self.section(z)
        t = float(np.clip(t, 0.0, 3.0))
        k = min(int(t), 2)
        f = t - k
        a, m, b = s[2 * k], s[2 * k + 1], s[2 * k + 2]
        L1, L2 = np.linalg.norm(m - a), np.linalg.norm(b - m)
        u = f * (L1 + L2)
        p = a + (m - a) * (u / max(L1, 1e-9)) if u <= L1 else m + (b - m) * ((u - L1) / max(L2, 1e-9))
        return np.array([p[0], p[1], z])

    def normal(self, z, t, dz=0.03, dt=0.012):
        a = self.point(z + dz, t) - self.point(z - dz, t)
        b = self.point(z, min(t + dt, 3.0)) - self.point(z, max(t - dt, 0.0))
        n = np.cross(b, a)
        p = self.point(z, t)
        if n @ (p - np.array([0.0, 1.5, z])) < 0:
            n = -n
        return unit(n)

    def y_at_x(self, z, x):
        """The glass's height at x (on the roof part G1 .. G3)."""
        s = self.section(z)[2:]
        return float(np.interp(x, s[::-1, 0], s[::-1, 1]))


def canopy_glass(cn):
    zs = np.linspace(CZ[0], CZ[-1], 24)
    zs[0] += 0.001
    zs[-1] -= 0.001
    co = np.array([[(p[0], p[1], z) for p in cn.section(z)] for z in zs]).reshape(-1, 3)
    grid = np.arange(len(co)).reshape(len(zs), 7)
    quads = grid_quads(grid)
    tv, src = tri_split(co, quads)
    cols = np.tile(np.arange(6), len(zs) - 1)  # (grid_quads: row by row, 6 quads a row)
    sharp = [(grid[i, 2], grid[i + 1, 2]) for i in range(len(zs) - 1)]
    p = Part(co, tv, np.where(cols[src] < 2, GL, GR), sharp)  # the side windows under the rail, the dark sheet over it
    c = p.co[p.tv].mean(1)
    n = np.cross(p.co[p.tv[:, 1]] - p.co[p.tv[:, 0]], p.co[p.tv[:, 2]] - p.co[p.tv[:, 0]])
    core = np.c_[np.zeros(len(c)), np.full(len(c), 1.5), c[:, 2]]
    flip = (n * (c - core)).sum(1) < 0
    p.tv[flip] = p.tv[flip][:, ::-1]
    return p


PILLAR = {}  # the A pillar's ribbon sections, kept for the first-person check


def a_pillar(cn):
    """The A pillar and the roof rail as one member along G1: from the cowl corner up to the roof (0.19 wide), on along
    the roof's edge (0.17) into the C pillar; 0.06 under the glass, 0.07 over it; its inner face dark (IN: exported as
    Trim), so the driver sees no cabin colour round the view."""
    zs = np.r_[np.linspace(CZ[0] + 0.004, Z_HEADER, 9), np.linspace(Z_HEADER, 2.30, 9)[1:]]
    path = np.array([cn.point(z, 1.0) for z in zs])
    nn = np.array([cn.normal(z, 1.0) for z in zs])
    width = np.where(zs <= Z_HEADER, 0.19, 0.17)
    k = int(np.searchsorted(zs, Z_HEADER)) + 1
    PILLAR.update(path=path[:k], normals=nn[:k], width=0.19, depth=0.06, out=0.07)
    return ribbon(path, nn, width, 0.06, 0.07, (IN, TR))  # (round 5: dark outside too: one dark visor)


def b_pillar(cn):
    """A thin dark B pillar across the side glass where the door ends (the door window in front, a quarter glass behind)."""
    ts = np.linspace(-0.05, 1.04, 7)
    zs = Z_BPILLAR[0] + (Z_BPILLAR[1] - Z_BPILLAR[0]) * np.clip(ts, 0, 1)
    path = np.array([cn.point(z, max(t, 0.0)) for z, t in zip(zs, ts)])
    path[0, 1] -= 0.05
    nn = np.array([cn.normal(z, float(np.clip(t, 0.01, 0.99))) for z, t in zip(zs, ts)])
    return ribbon(path, nn, 0.13, 0.04, 0.035, (TR, TR))


def window_seal(cn, surf):
    """A dark seal along the side glass's foot from the A pillar to where the tunnels begin."""
    zs = np.linspace(CZ[0] + 0.12, 2.50, 15)
    path = np.array([(WB(z) + 0.012, top_y(surf, WB(z) + 0.012, z), z) for z in zs])
    nn = normals_at(surf, path, smooth=1)
    return ribbon(path, nn, 0.07, 0.03, 0.03, (TR, TR))


def roof_rail(cn):
    zs = np.linspace(Z_HEADER - 0.05, 2.30, 10)
    path = np.array([cn.point(z, 1.0) for z in zs])
    nn = np.array([cn.normal(z, 1.0) for z in zs])
    return ribbon(path, nn, 0.17, 0.06, 0.07, (IN, P))


def loft_closed(secs, edge_mats, cap_mat, sharp_all=True):
    """A closed solid through polygon sections (each a list of 3D points, all the same count); edge_mats per section edge."""
    co = np.array(secs, float).reshape(-1, 3)
    m = len(secs[0])
    g = np.arange(len(co)).reshape(-1, m)
    quads, qm = [], []
    for i in range(len(g) - 1):
        for j in range(m):
            quads.append((g[i, j], g[i, (j + 1) % m], g[i + 1, (j + 1) % m], g[i + 1, j])); qm.append(edge_mats[j])
    tv, src = tri_split(co, quads)
    tvs, mis = [tv], list(np.asarray(qm)[src])
    for row in (0, -1):
        t = cap_polygon(co, list(g[row]))
        tvs.append(t); mis += [cap_mat] * len(t)
    sharp = [(g[i, j], g[i + 1, j]) for i in range(len(g) - 1) for j in range(m)] if sharp_all else []
    sharp += [(g[row, j], g[row, (j + 1) % m]) for row in (0, -1) for j in range(m)]
    return solid(Part(co, np.vstack(tvs), mis, sharp))


def spine(cn, surf):
    """The body-colour spine down the centre: from the header over the roof and the fastback onto the deck (half: x 0 ..
    hw), fading into the deck at z 6.45."""
    zs = np.r_[np.linspace(Z_HEADER - 0.06, CZ[-1] - 0.03, 17), np.linspace(CZ[-1] + 0.08, 6.45, 4)]
    secs = []
    for z in zs:
        tp = float(np.clip((6.45 - z) / 0.55, 0, 1))
        rise = 0.3 + 0.7 * smooth01((z - Z_HEADER) / 0.45)
        hw, top = 0.11 + 0.16 * tp, 0.015 + 0.07 * tp * rise
        if z < CZ[-1]:
            y0, y1 = cn.y_at_x(z, 0.0), cn.y_at_x(z, hw)
        else:
            y0, y1 = top_y(surf, 0.0, z), top_y(surf, hw, z)
        secs.append([(0.0, y0 - 0.06, z), (hw, y1 - 0.06, z), (hw, y1 + top - 0.012, z), (0.0, y0 + top, z)])
    return loft_closed(secs, [IN, P, P, P], P, sharp_all=False)


def buttress(cn):
    """The C pillars: over the glass behind the side window, from the rail's end (z 2.12) down and back onto the rear
    haunch; their front edge runs from the rail (z 2.12) to the beltline (z 3.05)."""
    zs = np.linspace(2.12, 5.22, 13)
    secs = []
    for z in zs:
        g = smooth01((z - 2.12) / 0.45)  # it starts just round the rail (no face shared with it) and grows into the pillar
        tl = min(float(np.clip((3.05 - z) / 0.93, 0, 1)), 0.92)
        ts = np.linspace(tl, 1.09 + 0.03 * g, 4)
        out = 0.085
        ins = [cn.point(z, t) - cn.normal(z, t) * 0.06 for t in ts]
        outs = [cn.point(z, t) + cn.normal(z, t) * out for t in ts[::-1]]
        secs.append(ins + outs)
    return loft_closed(secs, [IN] * 3 + [P] * 5, P, sharp_all=False)


def canopy_seal(cn, surf):
    """The cowl: a dark strip across the windscreen's base, from the centre to the A pillar's foot."""
    zc = CZ[0] - 0.03
    pts = [(x, zc) for x in np.linspace(0.0, WB(zc) - 0.02, 7)]
    path = np.array([(x, top_y(surf, x, z), z) for x, z in pts])
    nn = normals_at(surf, path, smooth=1)
    return ribbon(path, nn, 0.09, 0.03, 0.035, (TR, TR), mitre0=True)


def normals_at(surf, pts, smooth=2):
    nn = []
    for p in pts:
        h = surf.find_nearest(Vector(p))
        nn.append(h[1] if h[0] is not None else Vector((0, 1, 0)))
    nn = np.array(nn)
    for _ in range(smooth):
        nn = np.array([np.mean(nn[max(0, i - 1):i + 2], 0) for i in range(len(nn))])
    return unit(nn)


# ---------------------------------------------------------------- the cabin's void
def tub_cutters(surf):
    """The cabin's void (right half, past x = 0): the tub under the glass (walls INSET inside the glass's base) over the
    sill behind the dash and over the dash's top in front of it, the floor between the sills, and the footwell under the
    dash. The dash's top stays 0.05 under the body's skin across the whole tub."""
    def dash(z):
        w = max(WB(z) - INSET, 0.05)
        skin = min(top_y(surf, x, z) for x in np.linspace(0.0, w + 0.02, 12))
        return min(dash_top(z), skin - 0.05)
    zs = list(np.linspace(CZ[0] + 0.10, DASH_FACE - 0.001, 18)) + list(np.linspace(DASH_FACE, REAR_WALL, 14))
    secs = []
    for z in zs:
        w = max(WB(z) - INSET, 0.05)
        yb = dash(z) if z < DASH_FACE else Y_SILL
        secs.append([(-0.5, yb, z), (w, yb, z), (w, 6.0, z), (-0.5, 6.0, z)])
    co = np.array(secs).reshape(-1, 3)
    g = np.arange(len(co)).reshape(len(zs), 4)
    quads, qm = [], []
    for i in range(len(zs) - 1):
        for j in range(4):
            quads.append((g[i, j], g[i, (j + 1) % 4], g[i + 1, (j + 1) % 4], g[i + 1, j]))
            step = zs[i] < DASH_FACE <= zs[i + 1]  # the dash face (the step from the dash's top down to the sill)
            qm.append(TR if j == 0 and not step else IN)
    quads += [tuple(g[0][::-1]), tuple(g[-1])]
    qm += [IN, IN]
    tv, src_ = tri_split(co, quads)
    tub = solid(Part(co, tv, np.asarray(qm)[src_]))
    low = box((-0.5, FLOOR, DASH_FACE + 0.01), (X_SILL, Y_SILL + 0.05, REAR_WALL - 0.01), [IN, IN, TR, IN, IN, IN])
    foot = box((-0.5, FLOOR + 0.004, -3.00), (X_SILL - 0.04, 2.08, DASH_FACE + 0.02), [IN, IN, TR, IN, IN, IN])
    return [tub, low, foot]


def shelf_cutter():
    """A shallow dark recess (the engine cover) under the fastback glass behind the cabin's bulkhead."""
    zs = np.linspace(REAR_WALL + 0.10, 4.85, 14)
    secs = []
    for z in zs:
        w = max(WB(z) - 0.16, 0.05)
        secs.append([(-0.5, 2.60, z), (w, 2.60, z), (w, 6.0, z), (-0.5, 6.0, z)])
    co = np.array(secs).reshape(-1, 3)
    g = np.arange(len(co)).reshape(len(zs), 4)
    quads = grid_quads(g, wrap=True) + [tuple(g[0][::-1]), tuple(g[-1])]
    tv, src = tri_split(co, quads)
    return solid(Part(co, tv, TR))


def shelf_slats():
    out = []
    for z in (3.15, 3.55, 3.95, 4.35):
        w = WB(z) - 0.16
        out.append(box((0.0, 2.58, z - 0.03), (w + 0.05, 2.695, z + 0.03), TR))
    return out


# ---------------------------------------------------------------- the wheel wells (round 4)
C225 = math.cos(math.radians(22.5))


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


def clip_u(poly, u_max):
    """A convex polygon [(u, v)] cut by the half plane u <= u_max (Sutherland-Hodgman)."""
    out = []
    n = len(poly)
    for k in range(n):
        a, b = poly[k], poly[(k + 1) % n]
        ia, ib = a[0] <= u_max, b[0] <= u_max
        if ia:
            out.append(a)
        if ia != ib:
            t = (u_max - a[0]) / (b[0] - a[0])
            out.append(a + (b - a) * t)
    return np.array(out)


WELL_YS = np.r_[[-0.4], WHEEL_R + np.sin(np.linspace(0, math.pi / 2, 17))[:-1], [WHEEL_R + 0.997]]  # (x r)
# (the steering sweep lies inside the body, where nobody sees its facets: fewer slices and angles keep the triangles down;
# the openings on the side keep the fine slices)
WELL_YS_INNER = np.r_[[-0.4], WHEEL_R + np.sin(np.linspace(0, math.pi / 2, 9))[:-1], [WHEEL_R + 0.997]]


def slice_l(y, r):
    """The half length (along z) of a well's slice at height y: the circle over the axle, straight down under it."""
    yy = WHEEL_R + (y - WHEEL_R) * r  # (WELL_YS are in units of the radius over the axle)
    return yy, (r if y <= WHEEL_R else r * math.sqrt(max(1.0 - (y - WHEEL_R) ** 2, 0.0002)))


def well_points(axle, hw, steer, u_clip=None, x_out=4.8):
    """The corners of a wheel well's slices: the tyre grown by CLEAR (radius ARCH_R, half width hw + CLEAR, axle along x)
    swept through the steering angles +-steer about the vertical. Over the axle each slice follows the circle; under it
    the axle's slice goes straight down through the belly (the opening's legs are vertical, as the Roadsters'). Each
    slice is the convex hull of its rectangles at every angle, cut at u <= u_clip (a steered well inside the body) or
    carried straight out to x_out (the opening)."""
    cx, cz = WHEEL_X, axle
    w = hw + CLEAR
    angles = np.linspace(-steer, steer, 9) if steer else [0.0]
    out = []
    for y in (WELL_YS_INNER if steer else WELL_YS):
        yy, L = slice_l(y, ARCH_R)
        pts = [] if u_clip is not None else [(x_out - cx, -L), (x_out - cx, L)]
        for a in angles:
            ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
            for u, v in ((-w, -L), (w, -L), (w, L), (-w, L)):
                pts.append((u * ca - v * sa, u * sa + v * ca))
        hull = hull2d(np.array(pts))
        if u_clip is not None:
            hull = clip_u(hull, u_clip)
        out.append(np.c_[cx + hull[:, 0], np.full(len(hull), yy), cz + hull[:, 1]])
    return out


def hull_part(points, mat):
    """The convex hull of 3D points: a closed solid in one slot."""
    bm = bmesh.new()
    vs = [bm.verts.new(tuple(p)) for p in np.asarray(points, float)]
    res = bmesh.ops.convex_hull(bm, input=vs)
    junk = list({v for v in res["geom_interior"] + res["geom_unused"] if isinstance(v, bmesh.types.BMVert)})
    bmesh.ops.delete(bm, geom=junk, context="VERTS")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update()
    co = np.array([v.co[:] for v in bm.verts])
    tv = np.array([[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return solid(Part(co, tv, mat))


def wells():
    """The wheel wells (cutters; their faces are the dark liner closing each arch: no cabin, no ground seen through it).
    The rear well is the tyre's slice carried straight out. The front well is two cutters: the steering sweep (its hull cut
    inside the body at x 3.18) and the opening (the circle OPEN_R, from x 3.08 out), so the opening on the side stays the
    arch's circle while the well inside has room for 32 degrees of steering."""
    out = [hull_part(np.vstack(well_points(AXLE_R, TYRE_HW[1], 0.0)), TR),
           hull_part(np.vstack(well_points(AXLE_F, TYRE_HW[0], STEER, u_clip=3.18 - WHEEL_X)), TR)]
    pts = []
    for y in WELL_YS:
        yy, L = slice_l(y, OPEN_R[AXLE_F])
        pts += [(3.08, yy, AXLE_F - L), (4.8, yy, AXLE_F - L), (4.8, yy, AXLE_F + L), (3.08, yy, AXLE_F + L)]
    out.append(hull_part(np.array(pts), TR))
    return out


def arch_lip(axle):
    """The arch's crisp rim: a dark band LIP_W wide standing LIP_OUT proud of the side round the opening's upper half."""
    a = np.linspace(0.06, math.pi - 0.06, 12)
    pts = []
    for t in a:
        zz, yy = axle - LIP_R[axle] * math.cos(t), WHEEL_R + LIP_R[axle] * math.sin(t)
        pts.append(surf_frame(zz, s_at_y_side(zz, yy)))
    path = np.array([p for p, n in pts])
    nn = np.array([n for p, n in pts])
    return ribbon(path, nn, LIP_W, LIP_DEPTH, LIP_OUT, (TR, TR))


# ---------------------------------------------------------------- round 5: light, the nose, the flanks, the tail
# Light is the decoration (BRIEF_Round6_modern.md): thin continuous lines that outline the car's forms, never patches.
# Each is a groove with a lit floor, LIGHT_W wide and LIGHT_D deep (the coordinator: Neon blooms in Roblox, 0.05 .. 0.08
# is plenty); every opening is dark inside and at least 0.12 deep (a shallower dark recess reads grey in Roblox's sun).
LIGHT_W, LIGHT_D = 0.06, 0.05


def snap(surf, pts):
    """Points near the skin -> the nearest points on it and its outward normals there."""
    out, nn = [], []
    for p in pts:
        h = surf.find_nearest(Vector(tuple(float(v) for v in p)))
        out.append(np.array(h[0])); nn.append(np.array(h[1]))
    return np.array(out), unit(np.array(nn))


def front_pts(surf, xys):
    """(x, y) points seen from in front -> the points on the nose's skin behind them and the normals there."""
    out, nn = [], []
    for x, y in xys:
        h = surf.ray_cast(Vector((float(x), float(y), -12.0)), Vector((0, 0, 1)))
        out.append(np.array(h[0])); nn.append(np.array(h[1]))
    return np.array(out), unit(np.array(nn))


def smooth_normals(nn, k=1):
    for _ in range(k):
        nn = np.array([np.mean(nn[max(0, i - 1):i + 2], 0) for i in range(len(nn))])
    return unit(nn)


# The nose: a blade (its front face 1.27 wide each side, the paint from y 1.00) over a dark receding chin and a clean
# splitter blade; at each corner a vertical AIR CURTAIN (a real channel from the nose's face into the front wheel arch,
# dark inside) under a slim head-lamp blade. ONE light line runs across the nose just over the chin and, at each corner,
# wraps round the curtain's mouth (its inner side, its foot, its outer side up to the lamp): ref1's outlined openings as
# two outlined curtains, not grille shapes, no badge.
CURTAIN = dict(x0=2.04, x1=2.42, y0=0.70, y1=1.26, z1=-6.0)   # (a tall slot: 0.38 wide, 0.56 tall)
LAMP = dict(w=0.11, depth=0.12)
SPLITTER_Y = (0.42, 0.565)  # the blade under the nose (the lowest point of the car)


def air_curtain():
    """The right air curtain: a channel 0.51 wide and 0.52 tall from in front of the nose back into the front wheel well
    (the well's steering sweep reaches z -6.17 there): dark inside, the tyre seen through it."""
    c = CURTAIN
    return box((c["x0"], c["y0"], Z_NOSE - 0.6), (c["x1"], c["y1"], c["z1"]), TR)


def nose_signature(surf):
    """The right curtain's light signature: a line 0.08 off the curtain's mouth all the way round (down its inner side,
    along its foot, up its outer side, back along its top), its two ends 0.10 apart at the top-inner corner."""
    c = CURTAIN
    xi, xo, yb, yt = c["x0"] - 0.08, c["x1"] + 0.08, c["y0"] - 0.08, c["y1"] + 0.08
    xys = [(xi + 0.10, yt), (xi + 0.02, yt - 0.02), (xi, yt - 0.10), (xi, 1.00), (xi, 0.86), (xi, yb + 0.10),
           (xi + 0.02, yb + 0.02), (xi + 0.10, yb), (2.20, yb), (xo - 0.10, yb), (xo - 0.02, yb + 0.02), (xo, yb + 0.10),
           (xo, 0.86), (xo, 1.00), (xo, yt - 0.10), (xo - 0.02, yt - 0.02), (xo - 0.10, yt), (2.20, yt),
           (xi + 0.21, yt)]
    path, nn = front_pts(surf, xys)
    return ribbon(path, smooth_normals(nn), LIGHT_W, LIGHT_D, 0.25, (AC, TR))


def lamp_blades(surf):
    """The right head lamp: one slim blade (lens 0.11 tall, 0.12 deep in a dark slot) along the nose's upper corner,
    rising toward the outside, wrapping round the corner onto the fender."""
    path, nn = front_pts(surf, [(1.58, 1.40), (1.88, 1.44), (2.18, 1.485), (2.46, 1.53), (2.70, 1.575)])
    wp, wn = snap(surf, [(2.98, 1.62, -7.02), (3.08, 1.66, -6.84)])
    path, nn = np.vstack([path, wp]), np.vstack([nn, wn])
    return ribbon(path, smooth_normals(nn), LAMP["w"], LAMP["depth"], 0.25, (HL, TR))


def splitter():
    """A clean dark blade under the chin: the sill blade's foot line (K) offset 0.16 outward, from the tip round the
    corners to the front arches; no teeth."""
    zz = np.linspace(Z_NOSE, -6.55, 18)
    P2 = np.array([(key_pts(z)["K"][0], z) for z in zz])
    T2 = unit(np.gradient(P2, axis=0))
    N2 = np.c_[T2[:, 1], -T2[:, 0]]
    off = P2 + N2 * 0.16
    o = [(0.0, off[0, 1])] + [tuple(p) for p in off] + [(off[-1, 0], -6.30), (0.0, -6.30)]
    return extrude(o, SPLITTER_Y[0], SPLITTER_Y[1], "y", TR)


def sill_line():
    """The light line along the sill undercut: a groove 0.05 over the undercut's crease W, from behind the front arch's
    lip to in front of the rear one's."""
    zs = np.linspace(-3.15, 3.30, 25)
    fr = [surf_frame(z, s_key(z, "W") + 0.05) for z in zs]
    path = np.array([p for p, n in fr])
    nn = np.array([unit(n + np.array([0.0, 0.45, 0.0])) for p, n in fr])
    return ribbon(path, nn, LIGHT_W, LIGHT_D, 0.25, (AC, TR))


def face_z(x, key="W"):
    """The z where a nose line reaches x (the nose's plan line)."""
    zz = np.linspace(Z_NOSE, -6.9, 240)
    xx = np.array([key_pts(z)[key][0] for z in zz])
    return float(np.interp(x, xx, zz))


# The rear: two dark TUNNELS between the canopy's tail and the rear haunches, a FLYING BUTTRESS (body colour) over each.
TUNNEL = dict(x_out=2.05, floor=2.50, ramp=5.2, z1=6.55, min_in=0.62)


def tunnel():
    """The right tunnel: its inner wall 0.07 outside the glass's base (0.62 off the centre line where the spine runs on
    behind the canopy's point), its outer wall at x 2.05 (inside the rear well's inner wall, 2.11), its floor at 2.62,
    rising out onto the deck by z 6.55. It begins where the canopy has narrowed enough for 0.2 of channel."""
    zs = np.linspace(2.6, TUNNEL["z1"], 200)
    z0 = float(next(z for z in zs if WB(z) + 0.07 <= TUNNEL["x_out"] - 0.20))
    zs = np.r_[np.linspace(z0, TUNNEL["ramp"], 12), np.linspace(TUNNEL["ramp"], TUNNEL["z1"], 8)[1:]]
    secs = []
    for z in zs:
        xi = max(WB(z) + 0.07, TUNNEL["min_in"])
        f = TUNNEL["floor"] + (DECK_Y + 0.06 - TUNNEL["floor"]) * float(np.clip((z - TUNNEL["ramp"]) /
                                                                                (TUNNEL["z1"] - TUNNEL["ramp"]), 0, 1))
        secs.append([(xi, f, z), (TUNNEL["x_out"], f, z), (TUNNEL["x_out"], 4.6, z), (xi, 4.6, z)])
    return loft_closed(secs, [TR] * 4, TR)


def flying_buttress(cn):
    """The right flying buttress: a body-colour blade (0.54 wide and 0.14 thick at the roof, tapering to 0.34 x 0.10 at
    the pad) from the roof rail's end (z 2.0) back
    and down over the tunnel's outer edge onto the deck (z 6.45); the shelf and the canopy's flank show under its front
    half, the tunnel under its back half."""
    p0 = cn.point(2.0, 1.0)
    zk = [2.0, 3.0, 4.0, 5.0, 5.8, 6.45]
    y_of = pchip(zk, [p0[1] + 0.03, 3.78, 3.44, 3.10, 2.84, DECK_Y + 0.02])
    x_of = pchip([2.0, 3.0, 4.0, 5.0, 6.45], [p0[0], 2.22, 2.10, 2.02, 2.00])
    secs = []
    for z in np.linspace(2.0, 6.45, 16):
        x, y = float(x_of(z)), float(y_of(z))
        t = (z - 2.0) / 4.45
        hw, th = 0.27 - 0.10 * t, 0.14 - 0.04 * t   # (broad and deep at the roof, slim at the pad)
        secs.append([(x - hw, y - th, z), (x + hw, y - th, z), (x + hw, y, z), (x - hw, y, z)])
    return loft_closed(secs, [P] * 4, P)


# The tail: a fastback onto a flat pad (the wing's mount) ending in a sharp Kamm edge; ONE thin light blade on that edge,
# wrapping the corners; the plate's patch on the body-colour panel under it; the DEEPEST DIFFUSER of the three cars (a
# dark venturi 1.0 deep, open below, five vertical fins, a lit line round its mouth); the four BOOST outlets inside it.
TAIL_BLADE = dict(y=DECK_Y - 0.13, h=0.10, depth=0.045)
PLATE = dict(centre=(0.0, 1.96), size=(1.7, 0.55))    # the flat patch for a licence plate (on the body-colour panel)
DIFF = dict(x=2.30, top=1.40, back=7.05, roof_back=1.28)
OUTLETS_X, OUTLET_Y, OUTLET_R = (0.56, 1.68), 0.90, 0.21  # four outlets in the diffuser's back wall (thrusters)
OUTLET_SEG = 16  # smooth-shaded round


def tail_cutters(surf):
    zt = Z_TAIL
    out = []
    # the light blade on the Kamm edge, wrapping round each corner
    pts = [np.array([x, TAIL_BLADE["y"], zt]) for x in (0.0, 0.8, 1.6, 2.4, 2.95)]
    nn = [np.array([0.0, 0.0, 1.0])] * len(pts)
    wp, wn = snap(surf, [(3.24, TAIL_BLADE["y"], 7.99), (3.34, TAIL_BLADE["y"], 7.80), (3.38, TAIL_BLADE["y"], 7.58)])
    out.append(ribbon(np.vstack([pts, wp]), np.vstack([nn, wn]), TAIL_BLADE["h"], TAIL_BLADE["depth"], 0.25, (TL, TR),
                      mitre0=True))
    pc, ps = PLATE["centre"], PLATE["size"]
    out.append(box((-0.2, pc[1] - ps[1] / 2 - 0.04, zt - 0.04), (ps[0] / 2 + 0.06, pc[1] + ps[1] / 2 + 0.04, zt + 0.5), P))
    # the diffuser's lit outline: a band 0.08 wide and LIGHT_D deep round its mouth's top and sides (its inner part goes
    # with the diffuser), then the diffuser: open below and behind, its roof rising from 1.28 at the back wall to 1.40
    out.append(box((-0.2, -0.5, zt - LIGHT_D), (DIFF["x"] + 0.08, DIFF["top"] + 0.08, zt + 0.5), [TR, TR, TR, TR, AC, TR]))
    out.append(prism([(-0.5, DIFF["back"]), (-0.5, zt + 0.6), (DIFF["top"], zt + 0.6), (DIFF["top"], zt),
                      (DIFF["roof_back"], DIFF["back"])], -0.2, DIFF["x"], "x", TR))
    zb = DIFF["back"]
    prof = [(0.0, zb - 0.70), (OUTLET_R, zb - 0.70), (OUTLET_R, zb - 0.04), (OUTLET_R + 0.06, zb + 0.04),
            (OUTLET_R + 0.06, zb + 0.6), (0.0, zb + 0.6)]
    for x in OUTLETS_X:
        out.append(lathe_z(prof, OUTLET_SEG, [TR] * 5, centre=(x, OUTLET_Y, 0.0), start=0.0, hard_meridians=False))
    return out


def tail_solids():
    """At the bottom of each outlet a lit ring round a dark cone; five vertical fins across the diffuser."""
    out = []
    zb = DIFF["back"] - 0.70
    prof = [(0.0, zb + 0.40), (0.10, zb + 0.14), (0.10, zb + 0.08), (OUTLET_R + 0.015, zb + 0.08), (OUTLET_R + 0.015, zb - 0.02),
            (0.0, zb - 0.02)]
    for x in OUTLETS_X:  # (turned half a step against the tube: corners of the two never line up)
        out.append(lathe_z(prof, OUTLET_SEG, [TR, TR, AC, TR, TR], centre=(x, OUTLET_Y, 0.0), start=math.pi / OUTLET_SEG,
                           hard_meridians=False))
    for x0, x1 in ((0.0, 0.025), (1.095, 1.145), (2.035, 2.085)):  # (0.30 inside the mouth: no comb seen from above)
        out.append(box((x0, 0.56, DIFF["back"] - 0.02), (x1, DIFF["top"] + 0.03, Z_TAIL - 0.30), TR))
    return out


def seat_half():
    """The right seat (x = +SEAT_X; the left one is its mirror): a cushion with a raised front, side bolsters, a back
    reclined 18 degrees with side wings, and a headrest. Its front face sits 0.5 behind the occupant's torso line."""
    xs = SEAT_X
    parts = [prism([(FLOOR - 0.015, -0.32), (FLOOR - 0.015, 1.22), (0.89, 1.22), (1.00, -0.20), (0.96, -0.32)],
                   xs - 0.60, xs + 0.60, "x", IS)]
    for x0, x1 in ((xs - 0.78, xs - 0.60), (xs + 0.60, xs + 0.78)):
        parts.append(prism([(FLOOR - 0.015, -0.25), (FLOOR - 0.015, 1.10), (1.12, 1.10), (1.22, 0.10), (1.10, -0.25)],
                           x0, x1, "x", IS))
    # the back's frame: v up the back, w toward the rear; its front face passes 0.5 behind the torso line
    v = np.array([0.0, math.cos(RECLINE), math.sin(RECLINE)])
    w = np.array([0.0, -math.sin(RECLINE), math.cos(RECLINE)])
    hip = np.array([0.0, HIP[0], HIP[1]])
    base = hip + w * 0.5
    base = base + v * ((0.86 - base[1]) / v[1])  # the front face's foot, at the cushion
    ax = np.array([1.0, 0.0, 0.0])

    def piece(x0, x1, v0, v1, w0, w1):
        c = base + v * (v0 + v1) / 2 + w * (w0 + w1) / 2
        c[0] = (x0 + x1) / 2
        return oriented_box(c, [ax, v, w], ((x1 - x0) / 2, (v1 - v0) / 2, (w1 - w0) / 2), IS)

    def shaped(outline, w0, w1, mat=IS):  # an outline in (x from the seat's centre, v) extruded from w0 to w1 behind the face
        p = prism(outline, w0, w1, "z", mat)
        M = np.array([ax, v, w])
        return Part(p.co @ M + base + np.array([xs, 0, 0]), p.tv, p.mi, p.sharp)
    # the back, its shoulders cut in, then the headrest above a neck (its rear foot stays inside the floor)
    parts.append(shaped([(-0.62, 0.05), (0.62, 0.05), (0.62, 2.30), (0.45, 2.48), (-0.45, 2.48), (-0.62, 2.30)], 0.0, 0.28))
    parts.append(shaped([(-0.36, 2.44), (0.36, 2.44), (0.36, 3.00), (0.26, 3.12), (-0.26, 3.12), (-0.36, 3.00)], 0.04, 0.24))
    parts.append(piece(xs - 0.80, xs - 0.62, 0.10, 1.95, -0.16, 0.24))
    parts.append(piece(xs + 0.62, xs + 0.80, 0.10, 1.95, -0.16, 0.24))
    # round 3: the seats' frames are dark (IS: Trim); a coloured insert (IC: Interior, the player's cabin colour) on the
    # cushion and up the back, framed by the dark bolsters
    parts.append(prism([(0.884, 1.10), (0.977, -0.08), (1.012, -0.08), (0.919, 1.10)], xs - 0.40, xs + 0.40, "x", IC))
    parts.append(shaped([(-0.40, 0.28), (0.40, 0.28), (0.40, 2.12), (-0.40, 2.12)], -0.025, 0.015, IC))
    return parts


def cabin_solids():
    """The centre console (half: a tunnel from the firewall back between the seats, an arm rest at its rear) and the
    door card's arm rest (right)."""
    out = [box((0.0, FLOOR - 0.015, -3.05), (0.30, 1.45, 0.95), IN), box((0.0, 1.40, 0.20), (0.27, 1.68, 0.95), IN)]
    out.append(box((2.42, 1.70, -0.45), (2.80, 1.86, 1.70), IN))
    return out


def cabin_cutters():
    """The dash face's centre screen recess and two air vents, and the door cards' sunk panels (right half)."""
    f = DASH_FACE
    return [box((-0.2, 2.16, f - 0.07), (0.42, 2.42, f + 0.10), IN),
            box((1.80, 2.28, f - 0.06), (2.25, 2.37, f + 0.10), IN),
            box((2.55, 1.90, -0.30), (2.82, 2.32, 1.70), IN),
            # thin lit lines (Accent) cut 0.03 into the dash face across the cabin and along each door card's top
            box((-0.2, 2.435, f - 0.03), (2.62, 2.475, f + 0.10), [IN, IN, IN, IN, AC, IN]),
            box((2.55, 2.38, -0.30), (2.72, 2.42, 1.70), [IN, AC, IN, IN, IN, IN])]


def driver_side(body):
    """The left-hand (driver's) parts after the mirror: a steering pod on the dash in front of the driver (an
    instrument hood on top), the recess in its rear face round the yoke's column, and the column stub along the yoke's
    20-degree tilt (the game draws the yoke itself at YOKE)."""
    x = YOKE[0]
    f = DASH_FACE + 0.02  # (the pod stands a little proud of the dash face: no faces in one plane)
    pod = prism([(2.30, -1.25), (2.30, f), (2.68, f), (2.70, -0.90), (2.62, -1.25)], x - 0.565, x + 0.565, "x", IN)
    body = boolean(body, [pod], "UNION")
    recess = box((x - 0.36, 2.34, DASH_FACE - 0.20), (x + 0.36, 2.60, DASH_FACE + 0.2), IN)
    body = boolean(body, [recess])
    axis = unit(np.array([0.0, math.sin(math.radians(20)), math.cos(math.radians(20))]))  # toward the driver
    tip = np.array(YOKE) - axis * 0.16
    foot = np.array(YOKE) - axis * ((YOKE[2] - (DASH_FACE - 0.30)) / axis[2])
    L = np.linalg.norm(tip - foot)
    col = lathe([(0.0, 0.0), (0.10 / C225, 0.0), (0.10 / C225, L), (0.0, L)], 8, [IN, IN, IN], start=math.radians(22.5))
    up = np.array([1.0, 0.0, 0.0])
    yv = unit(tip - foot)
    zv = unit(np.cross(up, yv))
    M = np.array([up, yv, zv])
    col = Part(col.co @ M + foot, col.tv, col.mi, col.sharp)
    return boolean(body, [col], "UNION")



def build():
    hb = half_body()
    surf = bvh(hb)
    log("half body", len(hb.tv))
    cn = Canopy(surf)
    glass = canopy_glass(cn)
    # round 5: no bonnet panel, no shut lines, no louvres, no teeth: light lines, two air curtains, the tunnels
    cut = tub_cutters(surf) + [shelf_cutter(), sill_line(), nose_signature(surf), lamp_blades(surf), air_curtain(),
                               tunnel()] + cabin_cutters() + tail_cutters(surf)
    hb = boolean(hb, cut)
    log("cut", len(hb.tv))
    add = seat_half() + cabin_solids() + tail_solids() + [splitter()]
    add += [arch_lip(a) for a in AXLES]
    add += [a_pillar(cn), flying_buttress(cn), canopy_seal(cn, surf), window_seal(cn, surf)]
    hb = boolean(hb, add, "UNION")
    log("united", len(hb.tv))
    # the wheel wells last: they trim the lips flush with the opening (a crisp rim) and anything else out of the wells
    hb = boolean(hb, wells())
    log("wells", len(hb.tv))
    hb = planar_dissolve(hb)
    if DEBUG:
        log("half manifold (closed with its centre plane)", manifold(hb))
    body = close_half(hb)
    if DEBUG:
        log("whole manifold", manifold(body))
    body = driver_side(body)
    body = weld(body, 1e-6)
    if DEBUG:
        log("after the driver's side", manifold(body))
        pp = Part(body.co, body.tv[body.mi == P], P)
        kc = KDTree(len(pp.tv))
        cen = pp.co[pp.tv].mean(1)
        for i, p in enumerate(cen):
            kc.insert(p, i)
        kc.balance()
        lone = [np.round(p, 2).tolist() for p in cen if kc.find((-p[0], p[1], p[2]))[2] > 1e-4]
        log("paint faces without a mirror", len(lone), lone[:12])
    gl = weld(join_parts([glass, glass.mirrored()]), 1e-6)
    log("body", len(body.tv), "glass", len(gl.tv))
    return body, gl, surf

# ---------------------------------------------------------------- roles, normals, export

def split_roles(body, glass):
    car = join_parts([body, glass])
    out = {}
    for role in ROLES:
        ids = [k for k, r in enumerate(ROLE_OF) if r == role]
        sel = np.isin(car.mi, ids)
        if not sel.any():
            continue
        tv = car.tv[sel]
        used = np.unique(tv)
        remap = np.full(len(car.co), -1); remap[used] = np.arange(len(used))
        sharp = car.sharp[(remap[car.sharp] >= 0).all(1)] if len(car.sharp) else car.sharp
        out[role] = Part(car.co[used], remap[tv], car.mi[sel], remap[sharp] if len(sharp) else ())
    return out


def finish(part, name, smooth=True):
    """A finished mesh object: smooth by angle, designed creases kept hard, face-area weighted normals."""
    ob = to_object(part, name)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE if smooth else 60.0), keep_sharp_edges=True)
    ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = name
    return ob


def corner_data(ob):
    me = ob.data
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    me.calc_loop_triangles()
    tris = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", tris)
    lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
    cn = np.array([n.vector[:] for n in me.corner_normals])
    return co, lv, cn, tris.reshape(-1, 3)


def write_obj(ob, role):
    """export/<Role>.obj (absolute, game frame) and export/upload/<Role>.obj (tools/upload_obj.py's form)."""
    co, lv, cn, tris = corner_data(ob)
    path = os.path.join(EXPORT, role + ".obj")
    nkey, nlist = {}, []
    for n in cn:
        k = tuple(np.round(n, 4))
        if k not in nkey:
            nkey[k] = len(nlist) + 1; nlist.append(k)
    nid = [nkey[tuple(np.round(n, 4))] for n in cn]
    lo, hi = co.min(0), co.max(0)
    centre, size = (lo + hi) / 2, hi - lo
    with open(path, "w", newline="\n") as f:
        f.write("# Nightfall %s: studs, game frame (+Y up, nose -Z, +X right, road y = 0)\n" % role)
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*centre, *size))
        for p in co:
            f.write("v %.5f %.5f %.5f\n" % tuple(p))
        for n in nlist:
            f.write("vn %.4f %.4f %.4f\n" % n)
        for t in tris:
            f.write("f %d//%d %d//%d %d//%d\n" % (lv[t[0]] + 1, nid[t[0]], lv[t[1]] + 1, nid[t[1]], lv[t[2]] + 1, nid[t[2]]))
    # the upload form: one v + vn per (position, normal) key, positions about the box centre, white
    ukey, verts, ftri = {}, [], []
    for t in tris:
        tri = []
        for li in t:
            k = (tuple(np.round(co[lv[li]], 5)), tuple(np.round(cn[li], 4)))
            if k not in ukey:
                ukey[k] = len(verts) + 1; verts.append(k)
            tri.append(ukey[k])
        ftri.append(tri)
    os.makedirs(os.path.join(EXPORT, "upload"), exist_ok=True)
    with open(os.path.join(EXPORT, "upload", role + ".obj"), "w", newline="\n") as f:
        f.write("# center %.6f %.6f %.6f\n# size %.6f %.6f %.6f\n" % (*centre, *size))
        for p, n in verts:
            f.write("v %.5f %.5f %.5f 1.0000 1.0000 1.0000\n" % tuple(np.array(p) - centre))
        for p, n in verts:
            f.write("vn %.4f %.4f %.4f\n" % n)
        for a, b, c in ftri:
            f.write("f %d/%d/%d %d/%d/%d %d/%d/%d\n" % (a, a, a, b, b, b, c, c, c))
    return {"tris": int(len(tris)), "centre": [round(float(v), 4) for v in centre],
            "size": [round(float(v), 4) for v in size], "obj": os.path.relpath(path, HERE)}


def read_obj(path):
    """Read an exported OBJ back (positions and triangles) for the check that the file is the mesh."""
    vs, fs = [], []
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                vs.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                fs.append([int(t.split("/")[0]) - 1 for t in line.split()[1:4]])
    return np.array(vs), np.array(fs)


# ---------------------------------------------------------------- the seated dummy (render and checks only)

def dummy_boxes(side=-1, driver=True):
    """Boxes standing for a seated R15 avatar at the game's seat (x = side * 1.30): hips, thighs, shins, torso along the
    18-degree recline, a LEVEL head whose top is 3.83 (DriverPose.ROOF_Y), arms to the yoke (driver) or the lap."""
    x = side * SEAT_X
    v = np.array([0.0, math.cos(RECLINE), math.sin(RECLINE)])
    w = np.array([0.0, -math.sin(RECLINE), math.cos(RECLINE)])
    hip = np.array([x, HIP[0], HIP[1]])
    ax = np.array([1.0, 0.0, 0.0])
    B = {}
    B["hips"] = (hip + v * 0.15, [ax, v, w], (1.0, 0.32, 0.45))
    B["torso"] = (hip + v * 0.95, [ax, v, w], (1.0, 0.62, 0.45))
    neck = hip + v * 1.62
    B["head"] = (np.array([x, 3.83 - 0.55, neck[2] + 0.05]), np.eye(3), (0.55, 0.55, 0.55))
    th = np.array([0.0, math.sin(math.radians(12)), -math.cos(math.radians(12))])
    for s in (-1, 1):
        hipL = hip + np.array([s * 0.47, 0, 0])
        knee = hipL + th * 1.20
        B["thigh%d" % s] = ((hipL + knee) / 2, [ax, unit(np.cross(th, ax)), th], (0.42, 0.36, 0.68))
        ankle = np.array([x + s * 0.47, 0.98, -1.70])
        sh = unit(ankle - knee)
        B["shin%d" % s] = ((knee + ankle) / 2, [ax, unit(np.cross(sh, ax)), sh], (0.38, 0.30, np.linalg.norm(ankle - knee) / 2 + 0.1))
        B["foot%d" % s] = (np.array([x + s * 0.47, 0.98, -1.98]), np.eye(3), (0.30, 0.13, 0.32))
    shoulder = hip + v * 1.45
    for s in (-1, 1):
        sp = shoulder + np.array([s * 0.80, -0.1, 0])
        if driver:
            grip = np.array([YOKE[0] + s * 0.43, YOKE[1], YOKE[2] + 0.05])
        else:
            grip = np.array([x + s * 0.55, 1.55, -0.10])
        d = grip - sp
        L = np.linalg.norm(d)
        a = unit(d)
        B["arm%d" % s] = ((sp + grip) / 2, [ax, unit(np.cross(a, ax)), a], (0.22, 0.22, L / 2))
    return B


def box_points(b, step=0.1):
    c, axes, h = b
    axes = np.asarray(axes, float)
    g = [np.linspace(-h[k], h[k], max(2, int(2 * h[k] / step) + 1)) for k in range(3)]
    pts = []
    for i in g[0]:
        for j in g[1]:
            for k in g[2]:
                if abs(abs(i) - h[0]) < 1e-9 or abs(abs(j) - h[1]) < 1e-9 or abs(abs(k) - h[2]) < 1e-9:
                    pts.append(c + i * axes[0] + j * axes[1] + k * axes[2])
    return np.array(pts)


HEAD_ROUND = 0.20  # an R15 head's top edges are round: the dummy's head is chamfered this much along them


def head_points(b, step=0.08):
    """The dummy head's surface points with its top edges chamfered (HEAD_ROUND)."""
    c, axes, h = b
    pts = box_points(b, step)
    d = pts - c
    r = HEAD_ROUND
    keep = np.ones(len(d), bool)
    for k in (0, 2):  # the top edges along x and along z
        over = (np.abs(d[:, k]) - (h[k] - r)) + (d[:, 1] - (h[1] - r))
        keep &= ~((np.abs(d[:, k]) > h[k] - r) & (d[:, 1] > h[1] - r) & (over > r))
    return pts[keep]


def dummy_part(B, mi=0):
    parts = []
    for name, (c, axes, h) in B.items():
        if name == "head":
            r = HEAD_ROUND
            outline = [(-h[0], -h[1]), (h[0], -h[1]), (h[0], h[1] - r), (h[0] - r, h[1]), (-h[0] + r, h[1]), (-h[0], h[1] - r)]
            p = prism(outline, -h[2], h[2], "z", mi)
            parts.append(Part(p.co + c, p.tv, p.mi))
            continue
        b = box((-h[0], -h[1], -h[2]), (h[0], h[1], h[2]), mi)
        parts.append(Part(b.co @ np.asarray(axes, float) + c, b.tv, b.mi))
    return join_parts(parts)


# ---------------------------------------------------------------- the game's wing on the mount (checks)

WING_Z, WING_W = 7.40, 6.9  # the wing mount's z (its y is measured on the deck) and the wing's span for this body


def wing_parts(at, width=WING_W):
    """The game's deck wing on `at` (the coordinator's numbers, 2026-11-22): deployed, the blade (0.9 chord, 0.06 thick)
    about 0.72 over `at`, its end plates hanging 0.56 under it and leaning 0.2 out at the tips, the two posts at x
    +-1.65, z +0.05 .. +0.25 from `at`, reaching 0.19 under it; everything in x scaled by width / 6.9. Returns the
    blade with its plates, and the posts."""
    ax_, ay, az = at
    k = width / 6.9
    half, chord, thick = width / 2, 0.9, 0.06
    yb = ay + 0.72
    z0, z1 = az - chord / 2, az + chord / 2
    wing = [box((-half, yb, z0), (half, yb + thick, z1), 0)]
    for s in (-1, 1):
        x = s * (half - 0.025)
        quad = [(x, yb + thick, z0), (x, yb + thick, z1), (x + s * 0.2 * k, yb - 0.56, z0 + 0.60), (x + s * 0.2 * k, yb - 0.56, z0 + 0.06)]
        wing.append(slab(quad, (1, 0, 0), 0.025, 0.025, 0))
    posts = [box((s * 1.65 * k - 0.035, ay - 0.19, az + 0.05), (s * 1.65 * k + 0.035, yb, az + 0.25), 0) for s in (-1, 1)]
    return join_parts(wing), join_parts(posts)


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

# ---------------------------------------------------------------- checks

def design_checks(roles):
    """The brief's design language, by number (BRIEF_Round6_modern.md):
    point 1: the side silhouette's top line (every mesh, the glass too) from nose to tail: ONE crest (no dip before it,
    no rise after it beyond 0.03), its crest ahead of the car's middle (z < 0); at the cowl the bonnet's and the
    windscreen's centre lines within 12 degrees of each other;
    point 5: the lamp blades' heights;
    point 6: the share of the side view (glass left out) that is dark (Trim), and the height where the paint starts."""
    out = {}
    names = list(roles)
    allp = join_parts([roles[r] for r in names])
    owner = np.concatenate([[r] * len(roles[r].tv) for r in names])
    tree = bvh(allp)
    zs = np.round(np.arange(-8.30, 8.301, 0.05), 3)
    prof = []
    for z in zs:
        best = None
        for x in np.arange(0.0, 3.61, 0.08):
            h = tree.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
            if h[0] is not None and (best is None or h[0].y > best):
                best = h[0].y
        prof.append(best)
    ok = np.array([p is not None for p in prof])
    zz, yy = zs[ok], np.array([p for p in prof if p is not None])
    k = int(np.argmax(yy))
    run_max = np.maximum.accumulate(yy[:k + 1])
    dip = float((run_max - yy[:k + 1]).max())
    run_min = np.minimum.accumulate(yy[k:])
    rise = float((yy[k:] - run_min).max())
    out["silhouette"] = {"crest_y": round(float(yy[k]), 3), "crest_z": round(float(zz[k]), 2),
                         "largest_dip_before_the_crest": round(dip, 3), "largest_rise_after_the_crest": round(rise, 3),
                         "profile_every_0.5": [[round(float(z), 2), round(float(y), 3)] for z, y in zip(zz, yy)
                                               if abs(z * 2 - round(z * 2)) < 1e-6]}

    def top_at(x, z):
        h = tree.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
        return h[0].y if h[0] is not None else None
    zc = CZ[0]
    hood = [(z, top_at(0.02, z)) for z in np.linspace(zc - 0.60, zc - 0.12, 7)]
    wind = [(z, top_at(0.02, z)) for z in np.linspace(zc + 0.12, zc + 0.60, 7)]
    a_h = math.degrees(math.atan(np.polyfit([p[0] for p in hood], [p[1] for p in hood], 1)[0]))
    a_w = math.degrees(math.atan(np.polyfit([p[0] for p in wind], [p[1] for p in wind], 1)[0]))
    out["cowl"] = {"bonnet_rise_deg": round(a_h, 1), "windscreen_rise_deg": round(a_w, 1),
                   "difference_deg": round(a_w - a_h, 1)}
    out["lamps"] = {"head_lamp_blade_height": LAMP["w"], "tail_blade_height": TAIL_BLADE["h"],
                    "light_line_width": LIGHT_W}
    # the side view's shares (rays from the right side), the glass left out of the total
    cnt = {}
    for z in np.arange(-8.35, 8.36, 0.05):
        for y in np.arange(0.30, 4.30, 0.05):
            if any(abs(z - a) < OPEN_R[a] and (y < WHEEL_R or (z - a) ** 2 + (y - WHEEL_R) ** 2 < OPEN_R[a] ** 2)
                   for a in AXLES):
                continue
            h = tree.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))
            if h[0] is not None:
                r = owner[h[2]]
                cnt[r] = cnt.get(r, 0) + 1
    body = sum(v for r, v in cnt.items() if r not in GLASS_ROLES)
    out["side_view_share"] = {r: round(v / max(body, 1), 3) for r, v in sorted(cnt.items()) if r not in GLASS_ROLES}
    out["side_view_share"]["glass_against_the_body"] = round(sum(cnt.get(r, 0) for r in GLASS_ROLES) / max(body, 1), 3)
    out["paint_starts_at_y_mid_doors"] = round(float(key_pts(0.0)["W"][1]), 3)
    fails = []
    if out["cowl"]["difference_deg"] > 12.0:
        fails.append("cowl step %.1f deg" % out["cowl"]["difference_deg"])
    if out["silhouette"]["crest_z"] >= 0.0:
        fails.append("roof crest at z %.2f (not ahead of the middle)" % out["silhouette"]["crest_z"])
    if dip > 0.03 or rise > 0.03:
        fails.append("silhouette not one line (dip %.3f, rise %.3f)" % (dip, rise))
    out["fail"] = fails
    return out


def tyre_sdf(q, hw):
    """Signed distance from points q (the wheel's frame: axle along x) to a solid tyre of radius WHEEL_R, half width hw
    (square shoulders: the game's tyre is rounder, so this is on the safe side)."""
    d = np.c_[np.abs(q[:, 0]) - hw, np.hypot(q[:, 1], q[:, 2]) - WHEEL_R]
    return np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)


def wheel_clearance(roles):
    """Every body mesh (not the glass) against the game's tyre at each corner: at rest, steered through +-STEER (the
    fronts), and raised; the rise at which a tyre first touches gives the row's arch limit (radius + rise - 0.02)."""
    body = [p for r, p in roles.items() if r not in GLASS_ROLES]
    pts_all = np.vstack([surface_points(p.co, p.tv, 0.03) for p in body])
    out, touch = {}, []
    for name, sx, axle, hw, steer in (("FL", -1, AXLE_F, TYRE_HW[0], STEER), ("FR", 1, AXLE_F, TYRE_HW[0], STEER),
                                      ("RL", -1, AXLE_R, TYRE_HW[1], 0.0), ("RR", 1, AXLE_R, TYRE_HW[1], 0.0)):
        c = np.array((sx * WHEEL_X, WHEEL_R, axle))
        near = (np.abs(pts_all[:, 0] - c[0]) < 2.6) & (np.abs(pts_all[:, 2] - c[2]) < 2.6)
        pts = pts_all[near]
        pts = pts[np.linalg.norm(pts - c, axis=1) < WHEEL_R + 1.2] - c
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
        out[name] = {"at_rest": round(rest0, 3), "least_over_steering": round(least(0.0), 3), "touch_rise": round(rise, 2),
                     "points_near": int(len(pts))}
    out["arch"] = round(WHEEL_R + min(touch) - 0.02, 2)
    return out


def face_normals(co, tv):
    n = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-15)[:, None]


def manifold(part):
    """Edges used other than twice, edges used twice the same way (inconsistent winding), and signed volume; vertices
    at the same place are one (the role meshes each carry their own copy of a seam)."""
    key = np.round(part.co / 1e-5).astype(np.int64)
    _, ids, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    part = Part(part.co[ids], inv.reshape(-1)[part.tv], part.mi)
    tv = part.tv
    e = np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]])
    key = np.sort(e, 1)
    k = key[:, 0] * (len(part.co) + 1) + key[:, 1]
    u, inv, cnt = np.unique(k, return_inverse=True, return_counts=True)
    bad = int((cnt != 2).sum())
    if DEBUG and bad:
        where = key[np.isin(k, u[cnt != 2])][:6]
        log("  open edges at", [np.round((part.co[a] + part.co[b]) / 2, 3).tolist() for a, b in where])
    dirk = e[:, 0] * (len(part.co) + 1) + e[:, 1]
    same = len(dirk) - len(np.unique(dirk))
    vol = np.einsum("ij,ij->i", part.co[tv[:, 0]], np.cross(part.co[tv[:, 1]], part.co[tv[:, 2]])).sum() / 6
    return {"edges_not_twice": bad, "edges_same_direction": int(same), "volume": round(float(vol), 3)}


def quality(part, mirror=True):
    co, tv = part.co, part.tv
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    keys = {tuple(sorted(t)) for t in tv.tolist()}
    out = {"tris": int(len(tv)), "degenerate": int((area < 1e-9).sum()), "doubled": int(len(tv) - len(keys))}
    if mirror:
        kc = KDTree(len(tv))
        cen = co[tv].mean(1)
        for i, p in enumerate(cen):
            kc.insert(p, i)
        kc.balance()
        out["faces_without_mirror"] = int(sum(kc.find((-p[0], p[1], p[2]))[2] > 1e-4 for p in cen))
    return out


def run_checks(roles, body, glass, surf0):
    rep = {}
    fail = []
    tris = {r: int(len(p.tv)) for r, p in roles.items()}
    total = sum(tris.values())
    rep["budget"] = {"tris": tris, "total": total, "car_max": CAR_MAX, "interior_max": INTERIOR_MAX, "mesh_max": MESH_MAX}
    if total > CAR_MAX or tris.get("Interior", 0) > INTERIOR_MAX or max(tris.values()) >= MESH_MAX:
        fail.append("budget")
    allco = np.vstack([p.co for p in roles.values()])
    low = float(allco[:, 1].min())
    rep["lowest_point_y"] = round(low, 4)
    if not (0.30 <= low <= 0.45):  # (the coordinator: a wheeled stance, the lowest body point 0.30 .. 0.45; never under 0.25)
        fail.append("stance: lowest point %.3f" % low)
    solid_part = join_parts([p for r, p in roles.items() if r not in GLASS_ROLES])
    rep["body_manifold"] = manifold(solid_part)
    if rep["body_manifold"]["edges_not_twice"] or rep["body_manifold"]["edges_same_direction"] or rep["body_manifold"]["volume"] <= 0:
        fail.append("body not a closed outward solid")
    rep["quality"] = {r: quality(p, mirror=r != "Interior") for r, p in roles.items()}
    # the seats are exact mirror images (the Interior role holds the driver's column, recess and hood too)
    seats = Part(body.co, body.tv[body.mi == IS], IS)
    rep["seats_mirrored"] = quality(seats)
    if rep["seats_mirrored"]["faces_without_mirror"]:
        fail.append("seats not mirrored")
    for r, q in rep["quality"].items():
        if q["degenerate"] or q["doubled"]:
            fail.append("mesh quality " + r)
    # cabin fit: the dummy's head and shoulders against the cabin (glass, body, the cabin shell; not the seats)
    seat = np.isin(body.mi, (IS, IC))
    shell = Part(body.co, body.tv[~seat], body.mi[~seat])
    cab = bvh(join_parts([shell, glass]))
    every = bvh(join_parts([body, glass]))
    fit = {}
    for side, driver in ((-1, True), (1, False)):
        B = dummy_boxes(side, driver)
        pts = {"head": head_points(B["head"], 0.08)}
        c, axes, h = B["torso"]
        tp = box_points(B["torso"], 0.08)
        top = (tp - c) @ np.asarray(axes)[1]
        pts["shoulders"] = tp[top > h[1] - 0.35]
        for k, ps in pts.items():
            d = [cab.find_nearest(Vector(p))[3] for p in ps]
            up = sum(cab.ray_cast(Vector(p), Vector((0, 1, 0)))[0] is None for p in ps)
            inside = sum(every.ray_cast(Vector(p), Vector((s * 1.0, 0, 0)))[0] is None for p in ps for s in (-1, 1))
            fit["%s_%s" % ("driver" if driver else "passenger", k)] = {
                "least_clearance": round(float(min(d)), 3), "points": len(ps), "open_above": int(up), "open_sideways": int(inside)}
            if min(d) < 0.15 or up or inside:
                fail.append("fit %s %s" % ("driver" if driver else "passenger", k))
        # head top under the glass at the head's corners
        hc, _, hh = B["head"]
        heads = []
        for dx in (-hh[0], 0, hh[0]):
            for dz in (-hh[2], 0, hh[2]):
                p = Vector((hc[0] + dx, 3.83, hc[2] + dz))
                g = cab.ray_cast(p, Vector((0, 1, 0)))
                heads.append(round(g[0].y, 3) if g[0] else None)
        fit["%s_glass_over_head_top" % ("driver" if driver else "passenger")] = heads
        # legs: nothing of the cabin shell inside the leg boxes from z -2.0 to 1.6
        legs = np.vstack([box_points(B[k], 0.1) for k in B if k.startswith(("thigh", "shin", "foot"))])
        legs = legs[(legs[:, 2] >= -2.0) & (legs[:, 2] <= 1.6)]
        dl = np.array([cab.find_nearest(Vector(p))[3] for p in legs])
        hit_floor = legs[:, 1] < FLOOR + 0.02
        fit["%s_legs_least_clearance" % ("driver" if driver else "passenger")] = round(float(dl[~hit_floor].min()), 3)
    # shoulder room: the cabin walls at shoulder height over the seats
    walls = []
    for z in (0.3, 0.8, 1.3, 1.8):  # over the seats, where the shoulders are (the torso box spans z 0.6 .. 1.8)
        for y in (2.2, 2.8, 3.3):
            h = cab.ray_cast(Vector((0.0, y, z)), Vector((1, 0, 0)))
            walls.append(round(h[0].x, 3) if h[0] else None)
    fit["wall_x_at_shoulders"] = walls
    if min(w for w in walls if w is not None) < 2.45:
        fail.append("shoulder room")
    rep["fit"] = fit
    # dash top at z = -1.0 across the cabin (the body only: the glass is over it)
    solid_tree = bvh(body)
    dash = []
    for x in np.linspace(-2.2, 2.2, 23):
        h = solid_tree.ray_cast(Vector((x, 3.30, -1.0)), Vector((0, -1, 0)))
        dash.append(h[0].y if h[0] else 0.0)
    rep["dash_top_at_z_minus_1"] = round(float(max(dash)), 3)
    if max(dash) > 2.75:
        fail.append("dash top %.3f" % max(dash))
    # wing mount: the deck flat over 4.4 x 1.2 (the brief); nothing over `at` under the stowed blade (x +-width / 2,
    # z +-0.45); the deck within 0.15 of `at` where the posts stand; the deployed blade and plates clear of the body
    y_m = top_y(surf0, 0.0, WING_Z)
    at = (0.0, y_m, WING_Z)
    ys = [top_y(every, x, z) for x in np.linspace(-2.2, 2.2, 23) for z in np.linspace(WING_Z - 0.6, WING_Z + 0.6, 7)]
    ns = []
    for x in np.linspace(-2.2, 2.2, 9):
        for z in np.linspace(WING_Z - 0.6, WING_Z + 0.6, 4):
            ns.append(every.ray_cast(Vector((x, 10.0, z)), Vector((0, -1, 0)))[1].y)
    under = [top_y(every, x, z) for x in np.linspace(-WING_W / 2, WING_W / 2, 33) for z in np.linspace(WING_Z - 0.45, WING_Z + 0.45, 7)]
    under = [u for u in under if u is not None] or [-9.0]  # (the full-width blade's tips stand past the tail's sides)
    k = WING_W / 6.9
    posts_y = [top_y(every, s * 1.65 * k + dx, z) for s in (-1, 1) for dx in (-0.035, 0.035) for z in (WING_Z + 0.05, WING_Z + 0.25)]
    wing, posts = wing_parts(at)
    wtree = bvh(wing)
    over = every.overlap(wtree)
    clear = min(every.find_nearest(Vector(p))[3] for p in surface_points(wing.co, wing.tv, 0.05))
    # the deployed wing's end plates as the game builds them (the coordinator's Studio measure, round 3): their feet hang to
    # at.y - 0.105 over x +-(width / 2 + 0.05 .. 0.25), z -0.45 .. +0.45 round `at`; ask for 0.1 of air under them
    plate_foot = y_m - 0.105
    feet = []
    for s in (-1, 1):
        for x in np.linspace(WING_W / 2 + 0.05, WING_W / 2 + 0.25, 9):
            for z in np.linspace(WING_Z - 0.45, WING_Z + 0.45, 10):
                h = every.ray_cast(Vector((s * x, plate_foot + 0.001, z)), Vector((0, -1, 0)))
                feet.append(plate_foot - (h[0].y if h[0] is not None else -10.0))
    rep["wing_mount"] = {"at": [0.0, round(y_m, 4), WING_Z], "normal": [0, 1, 0], "width": WING_W,
                         "deck_height_spread_4.4x1.2": round(float(max(ys) - min(ys)), 4),
                         "least_normal_y": round(float(min(ns)), 5),
                         "highest_deck_under_stowed_blade_over_at": round(float(max(under) - y_m), 4),
                         "deck_at_posts_from_at": [round(float(v - y_m), 4) for v in posts_y],
                         "deployed_wing_faces_crossing_body": len(over), "deployed_wing_least_clearance": round(float(clear), 3),
                         "deployed_endplate_feet_least_air": round(float(min(feet)), 3)}
    if max(ys) - min(ys) > 0.02 or min(ns) < 0.999 or max(under) > y_m + 0.005 or over or \
            max(abs(v - y_m) for v in posts_y) > 0.15 or min(feet) < 0.1:
        fail.append("wing mount")
    # the yoke's clear disc (0.92 across, 0.55 deep along its 20-degree axis, round the hub): only the column stub in it
    axis = np.array([0.0, math.sin(math.radians(20)), math.cos(math.radians(20))])
    nocol = Part(body.co, body.tv[body.mi != IN], body.mi[body.mi != IN])
    pts = surface_points(join_parts([nocol, glass]).co, join_parts([nocol, glass]).tv, 0.03)
    shell_in = Part(body.co, body.tv[body.mi == IN], IN)
    pin = surface_points(shell_in.co, shell_in.tv, 0.03)
    d = pin - np.array(YOKE)
    along = d @ axis
    radial = np.linalg.norm(d - along[:, None] * axis, axis=1)
    inside_in = (np.abs(along) < 0.275) & (radial < 0.46)
    d2 = pts - np.array(YOKE)
    a2 = d2 @ axis
    r2 = np.linalg.norm(d2 - a2[:, None] * axis, axis=1)
    inside_other = int(((np.abs(a2) < 0.275) & (r2 < 0.46)).sum())
    col_r = radial[inside_in]  # the column stub (radius 0.10 / cos 22.5) is the only Interior allowed in the disc
    rep["yoke"] = {"hub": list(YOKE), "tilt_deg": 20, "clear_disc": "0.92 across, 0.55 deep",
                   "other_surface_points_in_disc": inside_other,
                   "interior_points_in_disc_beyond_the_column": int((col_r > 0.11).sum())}
    if inside_other or (col_r > 0.11).any():
        fail.append("yoke disc")
    # the licence plate patch (on the tail panel's floor): flat, facing back, nothing in front of it
    zt = Z_TAIL
    pc, ps = PLATE["centre"], PLATE["size"]
    hits = []
    for x in np.linspace(pc[0] - ps[0] / 2, pc[0] + ps[0] / 2, 9):
        for y in np.linspace(pc[1] - ps[1] / 2, pc[1] + ps[1] / 2, 5):
            h = every.ray_cast(Vector((x, y, zt + 3.0)), Vector((0, 0, -1)))
            hits.append((h[0].z if h[0] else -99.0, h[1].z if h[0] else 0.0))
    rep["plate"] = {"centre": [pc[0], pc[1], round(zt, 3)], "normal": [0, 0, 1], "size": list(ps),
                    "z_spread": round(float(max(h[0] for h in hits) - min(h[0] for h in hits)), 4),
                    "least_normal_z": round(float(min(h[1] for h in hits)), 4)}
    if rep["plate"]["z_spread"] > 0.005 or rep["plate"]["least_normal_z"] < 0.999:
        fail.append("plate patch")
    # daylight: rays straight across (at every height inside the body's own section) and straight up meet something
    opaque = bvh(join_parts([p for r, p in roles.items() if r not in GLASS_ROLES]))
    with_glass = every
    lo, hi = solid_part.co.min(0), solid_part.co.max(0)
    across, through = 0, []
    for z in np.arange(Z_NOSE + 0.05, Z_TAIL, 0.1):
        s = sec_at(z)
        ytop = min(s[:, 1].max(), 3.0)
        for y in np.arange(s[:, 1].min() + 0.04, ytop - 0.04, 0.1):
            across += 1
            if with_glass.ray_cast(Vector((-20.0, y, z)), Vector((1, 0, 0)))[0] is None:
                through.append((round(y, 2), round(z, 2)))
    up_n, up_through = 0, []
    for x in np.arange(lo[0] + 0.05, hi[0], 0.1):
        for z in np.arange(lo[2] + 0.05, hi[2], 0.1):
            if with_glass.ray_cast(Vector((x, 50.0, z)), Vector((0, -1, 0)))[0] is None:
                continue
            up_n += 1
            if opaque.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0] is None:
                up_through.append((round(x, 2), round(z, 2)))
    rep["daylight"] = {"across_tested": across, "across_through": len(through), "across_at": through[:6],
                       "up_tested": up_n, "up_through": len(up_through), "up_at": up_through[:6]}
    if through or up_through:
        fail.append("daylight")
    # the cabin is seen from outside only through the glass: rays leaving Interior faces meet glass before the open air
    gtree = bvh(glass)
    inner = Part(body.co, body.tv[np.isin(body.mi, (IN, IS, IC))], IN)
    cen = inner.co[inner.tv].mean(1)
    fn = face_normals(inner.co, inner.tv)
    rng = np.random.default_rng(1)
    leaks = 0
    tested = 0
    for c, n in zip(cen, fn):
        for _ in range(3):
            d = unit(n + rng.normal(0, 0.45, 3))
            if d @ n <= 0.05:
                continue
            tested += 1
            o = Vector(c + n * 1e-4)
            hb_ = opaque.ray_cast(o, Vector(d))
            hg = gtree.ray_cast(o, Vector(d))
            if hb_[0] is None and hg[0] is None:
                leaks += 1
    rep["interior_seen_only_through_glass"] = {"rays": tested, "rays_escaping_without_glass": leaks}
    if leaks:
        fail.append("interior seen without glass")
    # first person: the eye's frustum (70 deg vertical, 16:9, 8 deg down), glass hidden as in game
    nog = bvh(join_parts([body]))
    fv, aspect, pitch = math.radians(70), 16 / 9, math.radians(8)
    th = math.tan(fv / 2)
    blocked_up, n_up, road, n_down, nose, far = 0, 0, 0, 0, False, 9.0
    n_band, blocked_band = 0, 0
    for j in range(36):
        for i in range(64):
            u = (2 * (i + 0.5) / 64 - 1) * th * aspect
            v = (1 - 2 * (j + 0.5) / 36) * th
            d = unit(np.array([u, v, -1.0]))
            c, s_ = math.cos(-pitch), math.sin(-pitch)
            d = np.array([d[0], d[1] * c - d[2] * s_, d[1] * s_ + d[2] * c])
            h = nog.ray_cast(Vector(EYE), Vector(d), 200)
            if d[1] > 0:
                n_up += 1
                blocked_up += h[0] is not None
                if math.degrees(math.asin(d[1])) < 10.0:  # the band just over the horizon: only the pillars may cross it
                    n_band += 1
                    blocked_band += h[0] is not None
            else:
                n_down += 1
                if h[0] is None:
                    road += 1
                else:
                    far = min(far, h[0].z)
                    nose = nose or h[0].z < -7.5
    # the header's lower edge straight ahead of the driver (elevation of the first ray up that meets the body)
    hdr = None
    for k in range(450):
        a = math.radians(k * 0.1)
        if nog.ray_cast(Vector(EYE), Vector((0.0, math.sin(a), -math.cos(a))), 60)[0] is not None:
            hdr = round(k * 0.1, 1)
            break
    # the A pillars' width across the view: each pillar section's silhouette seen from the eye, measured square to the
    # line of sight and to the pillar (left pillar = the right one mirrored)
    widths = {}
    pp, pn = PILLAR["path"], PILLAR["normals"]
    for side in (1, -1):
        ws = []
        for k in range(1, len(pp) - 1):
            path = pp * np.array([side, 1, 1])
            nrm = pn[k] * np.array([side, 1, 1])
            t = unit(path[k + 1] - path[k - 1])
            e = unit(np.cross(nrm, t))
            nn_ = unit(np.cross(t, e))
            hw = PILLAR["width"] / 2
            corners = [path[k] + e * a + nn_ * b for a in (-hw, hw) for b in (-PILLAR["depth"], PILLAR["out"])]
            cen = path[k]
            v = unit(cen - np.array(EYE))
            w = unit(np.cross(v, t))
            proj = [(cc - cen) @ w for cc in corners]
            ws.append(max(proj) - min(proj))
        widths["left" if side < 0 else "right"] = round(float(max(ws)), 3)
    rep["first_person"] = {"eye": list(EYE), "blocked_above_horizon_pct": round(100 * blocked_up / max(n_up, 1), 2),
                           "blocked_0_to_10_deg_over_horizon_pct": round(100 * blocked_band / max(n_band, 1), 2),
                           "header_lower_edge_elevation_deg": hdr, "a_pillar_width_across_view": widths,
                           "road_seen_below_horizon_pct": round(100 * road / max(n_down, 1), 2), "nose_in_view": nose,
                           "farthest_body_point_seen_z": round(far, 2)}
    if blocked_band / max(n_band, 1) > 0.10 or blocked_up / max(n_up, 1) > 0.35:
        fail.append("first person view blocked over the horizon")
    if hdr is not None and hdr < 15.0:  # (round 3: no header; the glass is hidden in first person, so None = open above)
        fail.append("header too low in the first-person view")
    if max(widths.values()) > 0.25:
        fail.append("A pillar wider than 0.25 across the view")
    # the nearest surface to the eye (the camera's near plane is 0.1)
    rep["first_person"]["nearest_surface"] = round(nog.find_nearest(Vector(EYE))[3], 3)
    # how far forward the bonnet is seen straight ahead of the driver, for eye heights in the brief's range: rays down the
    # driver's own line (x -1.3) and the centre line, every 0.05 degree
    reach = {}
    for ey in (3.45, 3.55, 3.65):
        far_z = 9.0
        for x_t in (-1.3, -0.6, 0.0):
            for k in range(600):
                a = math.radians(2.0 + k * 0.05)
                tgt = np.array([x_t, ey - math.tan(a) * 20.0, EYE[2] - 20.0])
                d = unit(tgt - np.array([EYE[0], ey, EYE[2]]))
                h = nog.ray_cast(Vector((EYE[0], ey, EYE[2])), Vector(d), 200)
                if h[0] is not None:
                    far_z = min(far_z, h[0].z)
                    break
        reach["eye_y_%.2f" % ey] = round(far_z, 2)
    rep["first_person"]["farthest_bonnet_point_seen_z_by_eye_height"] = reach
    rep["fail"] = fail
    return rep

# ---------------------------------------------------------------- stills

G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # game (x, y up, z back) -> Blender (x, -z, y)


def gb(p):
    return Vector((p[0], -p[2], p[1]))


# Round 3 palette (the coordinator's direction: a deep dark body with character, a blue-violet light that is not the cyan of
# Devlo X / Neon Rider, a dark cabin with a coloured seat insert). Mid grey is the neutral render paint.
PALETTE = {"body": (34, 22, 58), "accent": (108, 108, 255), "trim": (24, 25, 28), "interior": (146, 104, 232),
           "glass": (24, 26, 30)}
LOOK = {"Paint": ((150, 152, 158), 0.38, 0.0, 0.3), "Trim": (PALETTE["trim"], 0.5, 0.0, 0.0),
        "Accent": (PALETTE["accent"], 0.4, 5.0, 0.0), "HeadLamp": ((255, 255, 255), 0.3, 4.0, 0.0),
        "TailLamp": ((255, 30, 20), 0.3, 4.0, 0.0), "Glass": (PALETTE["glass"], 0.05, 0.0, 0.0),
        "GlassRoof": (PALETTE["glass"], 0.05, 0.0, 0.0), "Interior": (PALETTE["interior"], 0.6, 0.0, 0.0)}
BLACK = (27, 31, 40)  # the game's Black paint (Config.Cosmetics.Paint)
SWATCHES = [("own", PALETTE["body"]), ("red", (196, 28, 32)), ("deep blue", (22, 44, 128)), ("black", BLACK)]


def material(name, rgb, rough=0.5, glow=0.0, metallic=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin_ = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin_, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin_, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    try:
        sc.eevee.shadow_pool_size = "1024"
    except (AttributeError, TypeError):
        pass
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("studio")
    nt = sc.world.node_tree
    bg = nt.nodes["Background"]
    bg.inputs["Strength"].default_value = 1.0
    tc, sep, mr, ramp = (nt.nodes.new(t) for t in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange",
                                                    "ShaderNodeValToRGB"))
    mr.inputs["From Min"].default_value, mr.inputs["From Max"].default_value = -1.0, 1.0
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.0, (0.10, 0.10, 0.11, 1)
    els[1].position, els[1].color = 1.0, (0.62, 0.64, 0.68, 1)
    for pos, v in ((0.50, 0.26), (0.515, 0.52), (0.60, 0.46)):
        e = els.new(pos)
        e.color = (v, v * 1.02, v * 1.06, 1)
    for name, energy, rot in (("key", 3.0, (40, 0, 35)), ("fill", 1.0, (55, 0, -140)), ("rim", 1.2, (20, 0, 180))):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        L.data.energy = energy
        L.data.angle = math.radians(8)
        L.rotation_euler = [math.radians(a) for a in rot]
        sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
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
    gl.inputs["Strength"].default_value = 0.5
    gl.inputs["Size"].default_value = 0.5
    out = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs[0], out.inputs[0])
    return cam


# views: direction from the target in the GAME frame (x right, y up, z back), lens mm (0 = orthographic), frame fill
VIEWS = {
    "front3q": ((0.80, 0.42, -1.0), 50, 0.88),
    "rear3q": ((-0.80, 0.45, 1.0), 50, 0.88),
    "side": ((1.0, 0.0, 0.0), 0, 0.92),
    "top": ((0.0, 1.0, 0.0), 0, 0.92),
    "front": ((0.0, 0.0, -1.0), 0, 0.92),
    "rear": ((0.0, 0.0, 1.0), 0, 0.92),
    "low": ((0.75, 0.12, -1.0), 40, 0.9),
    "below": ((0.45, -0.75, -0.55), 45, 0.9),
}


def shoot(cam, obs, view, path, frame, res=(1280, 960), floor=True):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    d, lens, fill = VIEWS[view]
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not (o.get("keep") and d[1] >= 0 and floor)
    dg = unit(np.array(d, float))
    db = gb(dg).normalized()
    up = Vector((0, 1, 0)) if view == "top" else Vector((0, 0, 1))
    rot = (-db).to_track_quat("-Z", "Y" if view != "top" else "Y")
    if view == "top":
        rot = Matrix.Rotation(math.pi / 2, 3, "Z").to_quaternion()  # nose up the image... turned: nose to the left
    lo, hi = frame
    corners = [gb((x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    centre = sum(corners, Vector()) / 8
    inv = rot.to_matrix().transposed()
    loc = [inv @ (c - centre) for c in corners]
    aspect = res[0] / res[1]
    if lens == 0:
        cam.data.type = "ORTHO"
        w = max(max(abs(p.x) for p in loc) * 2, max(abs(p.y) for p in loc) * 2 * aspect)
        cam.data.ortho_scale = w / fill
        dist = 40.0
    else:
        cam.data.type = "PERSP"
        cam.data.lens = lens
        cam.data.sensor_fit = "AUTO"
        tan_x = math.tan(cam.data.angle / 2)
        tan_y = tan_x / aspect
        dist = max(max(abs(p.x) / (fill * tan_x), abs(p.y) / (fill * tan_y)) + p.z for p in loc)
    view_dir = rot.to_matrix() @ Vector((0, 0, 1))
    cam.location = centre + view_dir * dist
    cam.rotation_euler = rot.to_euler()
    cam.data.clip_start, cam.data.clip_end = 0.05, 500
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def shoot_at(cam, obs, eye, look_dir, vfov_deg, path, res=(1280, 720), keep_floor=True):
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in obs and not (o.get("keep") and keep_floor)
    cam.data.type = "PERSP"
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle_y = math.radians(vfov_deg)
    cam.data.clip_start, cam.data.clip_end = 0.05, 500
    db = gb(unit(np.array(look_dir, float))).normalized()
    cam.location = gb(eye)
    cam.rotation_euler = db.to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    cam.data.sensor_fit = "AUTO"
    return path


def make_render_objects(roles, paint_rgb):
    obs = {}
    for r, p in roles.items():
        ob = finish(p, "NF_" + r)
        ob.matrix_world = G2B
        obs[r] = ob
    set_look(obs, paint_rgb)
    return obs


def set_look(obs, paint_rgb):
    for r, ob in obs.items():
        rgb, rough, glow, metal = LOOK[r]
        if r == "Paint":
            rgb = paint_rgb
        m = material("%s_look" % r, rgb, rough, glow, metal, alpha=(1 - GLASS_T[r]) if r in GLASS_ROLES else 1.0)
        if r in GLASS_ROLES:
            m.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.9
        ob.data.materials.clear(); ob.data.materials.append(m)
        ob.visible_shadow = r not in GLASS_ROLES


def lathe_x(profile, n, mats):
    """lathe() with its axis along +X: profile [(r, x)]."""
    p = lathe(profile, n, mats, hard_meridians=False)
    return outward(Part(np.c_[p.co[:, 1], p.co[:, 0], p.co[:, 2]], p.tv, p.mi, p.sharp))


def wheel_standins(steer_deg=0.0):
    """Where the game's wheels go, drawn like them (renders only, never exported): the Roadster's wheel at r 1.3 (Visuals'
    WHEEL_MESHES: a tyre 2.6 across, the rim's lip 2.21 across, a light disc, six wide gloss-black bars, a dark cap 0.41
    across), the front tyres 0.9 wide and the rear 1.1. Slots: 0 tyre, 1 the light disc, 2 the bars and cap. The front
    pair turned steer_deg to the left."""
    k = WHEEL_R / 1.3
    r_lip = 1.105 * k
    out = []
    for axle, hw, st in ((AXLE_F, TYRE_HW[0], steer_deg), (AXLE_R, TYRE_HW[1], 0.0)):
        parts = [lathe_x([(r_lip, -hw), (WHEEL_R - 0.07, -hw), (WHEEL_R, -hw + 0.09), (WHEEL_R, hw - 0.09),
                          (WHEEL_R - 0.07, hw), (r_lip, hw), (r_lip, -hw)], 36, [0] * 6),
                 lathe_x([(0.0, hw - 0.03), (r_lip, hw - 0.03)], 36, [1]),
                 lathe_x([(0.0, hw + 0.04), (0.205 * k, hw + 0.04)], 16, [2])]
        for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
            bar = box((hw - 0.04, 0.20, -0.15), (hw + 0.025, 0.97 * k, 0.15), 2)  # (six wide bars)
            c, s = math.cos(a), math.sin(a)
            co = bar.co.copy()
            co[:, 1], co[:, 2] = c * bar.co[:, 1] - s * bar.co[:, 2], s * bar.co[:, 1] + c * bar.co[:, 2]
            parts.append(Part(co, bar.tv, bar.mi))
        right = join_parts(parts)
        t = math.radians(st)
        M = np.array([[math.cos(t), 0, math.sin(t)], [0, 1, 0], [-math.sin(t), 0, math.cos(t)]])
        for sx, w in ((1, right), (-1, right.mirrored())):
            out.append(w.moved(M, (sx * WHEEL_X, WHEEL_R, axle)))
    return join_parts(out)


def standin_object(steer_deg=0.0):
    ob = finish(wheel_standins(steer_deg), "wheels_standin_%d" % int(steer_deg))
    # (slots set in place: clearing the slots would put every face on the first one)
    ob.data.materials[0] = material("standin_tyre", (22, 22, 24), 0.8)
    ob.data.materials[1] = material("standin_disc", (228, 230, 234), 0.35, metallic=0.3)
    ob.data.materials[2] = material("standin_bars", (22, 23, 27), 0.25, metallic=0.6)
    ob.matrix_world = G2B
    return ob


def silhouette(cam, objs, path, frame):
    """The car black on white from the side (the brief: if the black shape alone does not say "future car", the round
    is not done): every object a flat black, a plain white world, no floor, no bloom, the Standard view transform."""
    sc = bpy.context.scene
    blk = bpy.data.materials.new("silhouette_black")
    nt = blk.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL":
            nt.nodes.remove(n)
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0, 0, 0, 1)
    nt.links.new(em.outputs[0], nt.nodes["Material Output"].inputs["Surface"])
    saved = {ob.name: list(ob.data.materials) for ob in objs}
    for ob in objs:
        for k in range(len(ob.data.materials)):
            ob.data.materials[k] = blk
    world, vt, look, comp = sc.world, sc.view_settings.view_transform, sc.view_settings.look, sc.render.use_compositing
    white = bpy.data.worlds.new("white")
    white.node_tree.nodes["Background"].inputs["Color"].default_value = (1, 1, 1, 1)
    sc.world = white
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.use_compositing = False
    try:
        shoot(cam, objs, "side", path, frame, floor=False)
    finally:
        sc.world, sc.view_settings.view_transform = world, vt
        sc.view_settings.look, sc.render.use_compositing = look, comp
        for ob in objs:
            for k, m in enumerate(saved[ob.name]):
                ob.data.materials[k] = m
    return path


def dummy_objects():
    obs = []
    for side, drv in ((-1, True), (1, False)):
        dp = dummy_part(dummy_boxes(side, drv))
        ob = to_object(dp, "dummy%d" % side)
        ob.data.materials.clear(); ob.data.materials.append(material("dummy", (235, 120, 40), 0.6))
        ob.matrix_world = G2B
        obs.append(ob)
    return obs


def wire_objects(obs):
    flat, wmat = material("flat", (185, 185, 185)), material("wire", (5, 5, 5))
    over = []
    for ob in obs:
        for mat, wire in ((flat, False), (wmat, True)):
            c = bpy.data.objects.new(ob.name + "_w", ob.data.copy()); bpy.context.scene.collection.objects.link(c)
            c.matrix_world = ob.matrix_world
            c.data.materials.clear(); c.data.materials.append(mat)
            if wire:
                mod = c.modifiers.new("wire", "WIREFRAME"); mod.thickness, mod.use_even_offset = 0.008, False
            over.append(c)
    return over


def render_all(obs, views, prefix, frame, cam, rounds=None):
    os.makedirs(RENDERS, exist_ok=True)
    wheels = [standin_object(0.0)]
    body_obs = list(obs.values())
    out = []
    dums = None
    for v in views:
        name = os.path.join(RENDERS, "%s%s.png" % (prefix, v))
        if v in ("front3q", "rear3q", "top", "front", "rear", "low", "below"):
            out.append(shoot(cam, body_obs + wheels, v, name, frame))
        elif v == "silhouette_side":
            out.append(silhouette(cam, body_obs + wheels, name, frame))
        elif v == "steer":  # from above, the front wheels turned 32 degrees: the room in the front arches
            st = standin_object(STEER)
            out.append(shoot(cam, body_obs + [st], "top", name, frame))
            drop(st)
        elif v == "side":
            dums = dums or dummy_objects()
            out.append(shoot(cam, body_obs + dums + wheels, "side", name, frame))
        elif v in ("front3q_colour", "rear3q_colour"):  # the car's own colours (round 3 palette)
            set_look(obs, PALETTE["body"])
            out.append(shoot(cam, body_obs + wheels, v.split("_")[0], name, frame))
            set_look(obs, LOOK["Paint"][0])
        elif v == "colours":  # the same front 3/4 in four body colours, side by side
            tiles = []
            for label, rgb in SWATCHES:
                tmp = os.path.join(RENDERS, "_swatch_%s.png" % label.replace(" ", "_"))
                set_look(obs, rgb)
                shoot(cam, body_obs + wheels, "front3q", tmp, frame, res=(800, 600))
                img = bpy.data.images.load(tmp)
                px = np.array(img.pixels[:], dtype=np.float32).reshape(600, 800, 4)
                tiles.append(px[60:560, 40:760])  # (crop the empty margin)
                bpy.data.images.remove(img)
                os.remove(tmp)
            set_look(obs, LOOK["Paint"][0])
            row = np.concatenate(tiles, axis=1)
            h, w = row.shape[:2]
            out_img = bpy.data.images.new("colours", width=w, height=h, alpha=True)
            out_img.pixels = row.ravel().tolist()
            out_img.filepath_raw = name
            out_img.file_format = "PNG"
            out_img.save()
            bpy.data.images.remove(out_img)
            out.append(name)
        elif v == "interior_driver":
            vis = [o for r, o in obs.items() if r not in GLASS_ROLES]
            out.append(shoot_at(cam, vis, EYE, (0, -math.sin(math.radians(8)), -math.cos(math.radians(8))), 70, name))
        elif v == "interior_cutaway":
            dums = dums or dummy_objects()
            vis = [o for r, o in obs.items() if r not in GLASS_ROLES] + dums
            eye = (2.6, 9.0, 8.5)
            target = np.array((0.0, 1.6, 0.4))
            out.append(shoot_at(cam, vis, eye, target - np.array(eye), 40, name, res=(1280, 960)))
        elif v == "wire":
            over = wire_objects(body_obs)
            out.append(shoot(cam, over + wheels, "front3q", name, frame))
            for c in over:
                drop(c)
    if dums:
        for d in dums:
            drop(d)
    for w in wheels:
        drop(w)
    if rounds:
        os.makedirs(os.path.join(RENDERS, "rounds"), exist_ok=True)
        for v in ("front3q", "side", "silhouette_side"):  # (round 5: every round's front 3/4, side and silhouette)
            if os.path.exists(os.path.join(RENDERS, "%s.png" % v)):
                shutil.copy(os.path.join(RENDERS, "%s.png" % v), os.path.join(RENDERS, "rounds", "%s_r%s.png" % (v, rounds)))
    return out




# ---------------------------------------------------------------- main

def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    quick = "--quick" in args
    global DEBUG
    DEBUG = "--debug" in args
    views = args[args.index("--views") + 1].split(",") if "--views" in args else None
    rnd = args[args.index("--round") + 1] if "--round" in args else None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body, glass, surf0 = build()
    roles = split_roles(body, glass)
    log("roles", {r: len(p.tv) for r, p in roles.items()}, "total", sum(len(p.tv) for p in roles.values()))
    cam = setup_render()
    obs = make_render_objects(roles, LOOK["Paint"][0])
    allco = np.vstack([p.co for p in roles.values()])
    frame = (allco.min(0) * (1, 0, 1), allco.max(0))  # (down to the road: the wheels stand on it)
    if quick:
        render_all(obs, views or ["front3q", "side", "rear3q"], "wip_", frame, cam)
        log("DONE quick")
        return
    os.makedirs(EXPORT, exist_ok=True)
    rep = {"car": "Nightfall", "round": rnd, "frame": "studs; +Y up from the road (y = 0), nose -Z, +X = the car's right",
           "wheeled": True, "meshes": {}}
    for r, ob in obs.items():
        rep["meshes"][r] = write_obj(ob, r)
        vs, fs = read_obj(os.path.join(EXPORT, r + ".obj"))
        co = corner_data(ob)[0]
        assert len(fs) == len(roles[r].tv) and np.abs(vs - co).max() < 1e-4, ("obj read-back", r)
        rep["meshes"][r]["bounds_min"] = [round(float(v), 4) for v in co.min(0)]
        rep["meshes"][r]["bounds_max"] = [round(float(v), 4) for v in co.max(0)]
    rep["checks"] = run_checks(roles, body, glass, surf0)
    dc = rep["checks"]["design"] = design_checks(roles)
    log("design", json.dumps(dc)[:1500])
    rep["checks"]["fail"] += dc["fail"]
    wc = rep["checks"]["wheels"] = wheel_clearance(roles)
    log("wheels", wc)
    for k in ("FL", "FR", "RL", "RR"):
        if wc[k]["at_rest"] < 0.12 or wc[k]["least_over_steering"] < 0.12:
            rep["checks"]["fail"].append("wheel %s clearance %s" % (k, wc[k]))
    flat = [r for r, m in rep["meshes"].items() if min(m["size"]) < 0.02]  # a MeshPart needs thickness on every axis
    if flat:
        rep["checks"]["fail"].append("flat meshes %s" % flat)
    log("checks", json.dumps(rep["checks"], default=str)[:5000])
    lo, hi = allco.min(0), allco.max(0)
    rep["size"] = [round(float(v), 3) for v in hi - lo]
    rep["bounds"] = [[round(float(v), 3) for v in lo], [round(float(v), 3) for v in hi]]
    rep["numbers"] = numbers(rep["checks"], lo, hi, body, surf0)
    with open(os.path.join(EXPORT, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=lambda o: o.item() if hasattr(o, "item") else str(o))
    render_all(obs, views or ["front3q", "rear3q", "side", "top", "front", "rear", "interior_driver", "interior_cutaway",
                              "wire", "front3q_colour", "rear3q_colour", "colours", "below", "steer", "low",
                              "silhouette_side"], "", frame,
               cam,
               rounds=rnd)
    if rep["checks"]["fail"]:
        log("CHECKS FAILED:", rep["checks"]["fail"])
        raise SystemExit("checks failed: %s" % rep["checks"]["fail"])
    log("DONE")


def plan_half_width(tree, y, z):
    h = tree.ray_cast(Vector((9.0, y, z)), Vector((-1, 0, 0)))
    return h[0].x if h[0] is not None else 0.0


def under_y(tree, x, z):
    h = tree.ray_cast(Vector((x, -5.0, z)), Vector((0, 1, 0)))
    return h[0].y if h[0] is not None else 9.0


def numbers(checks, lo, hi, body, surf0):
    """The BodyKits row's numbers in the game frame, measured on the meshes."""
    tree = bvh(body)
    wc = checks["wheels"]
    # the underglow (CosmeticTiers.kitOf), measured as the Solara modeller measured it: the plan outline on the uncut shell
    # (the arch openings are not the car's plan), the side strips between the arches' lips (+-0.15), 0.3 inside the
    # narrowest plan there at y 0.6 and 0.05 under the underside; the nose strip 0.75 in from the front, the tail strip 0.40
    # in from the back; the trail 0.55 behind the rear axle
    zs_plan = np.arange(-8.4, 8.41, 0.05)
    xs_plan = [max(plan_half_width(surf0, y, z) for y in np.arange(0.5, 3.21, 0.1)) for z in zs_plan]
    half_x = round(max(xs_plan), 2)
    nose = float(min(z for z, x in zip(zs_plan, xs_plan) if x > 0.05))
    back = float(max(z for z, x in zip(zs_plan, xs_plan) if x > 0.05))
    side0, side1 = AXLE_F + LIP_R[AXLE_F] + LIP_W / 2 + 0.15, AXLE_R - LIP_R[AXLE_R] - LIP_W / 2 - 0.15
    narrow = min(plan_half_width(tree, 0.6, z) for z in np.linspace(side0, side1, 30))
    under = min(under_y(tree, x, z) for x in (2.4, 2.6) for z in np.linspace(side0, side1, 30))
    front = float(lo[2])
    nose_y = under_y(tree, 0.0, front + 0.75)

    def holds(r, zc, s):
        # (the arc's two tangent ends never fit a rounded plan: from 20 degrees off the side to 15 off the end)
        return all(half_x - r + r * math.cos(th) <= float(np.interp(zc + s * r * math.sin(th), zs_plan, xs_plan)) + 1e-3
                   for th in np.linspace(math.radians(20), math.radians(75), 12))
    corner = min(max([r for r in np.arange(0.5, 3.01, 0.05) if holds(r, nose + r, -1)], default=0.5),
                 max([r for r in np.arange(0.5, 3.01, 0.05) if holds(r, back - r, 1)], default=0.5))
    corner_measured = round(float(corner), 2)
    if corner <= 0.5:  # (a V nose holds no round: the pool's rounded corners stay the round-3 2.4)
        corner = 2.4
    glow = {"halfX": half_x, "front": round(front, 2), "back": round(float(hi[2]), 2), "corner": round(float(corner), 2),
            "sillX": round(narrow - 0.3, 2), "sillY": round(under - 0.05, 2), "endY": round(nose_y - 0.05, 2),
            "noseW": round(2 * plan_half_width(tree, 0.6, front + 0.75) - 0.2, 2),
            "tailW": round(2 * plan_half_width(tree, 1.0, float(hi[2]) - 0.40) - 0.2, 2), "tailZ": round(float(hi[2]) - 0.40, 2),
            "sideZ0": round(side0, 2), "sideZ1": round(side1, 2), "trailX": WHEEL_X, "trailZ": round(AXLE_R + 0.55, 2),
            "_corner_by_the_solara_rule": corner_measured}
    # FLY jets: on the underside, inboard of each well (0.25 inside its inner wall at the belly), 0.02 under the surface
    xf = round(float(well_points(AXLE_F, TYRE_HW[0], STEER, u_clip=3.18 - WHEEL_X)[0][:, 0].min()) - 0.25, 2)
    xr = round(float(well_points(AXLE_R, TYRE_HW[1], 0.0)[0][:, 0].min()) - 0.25, 2)
    jets = []
    for sx, x, z in ((-1, xf, AXLE_F), (1, xf, AXLE_F), (-1, xr, AXLE_R), (1, xr, AXLE_R)):
        jets.append([sx * x, round(under_y(tree, sx * x, z) - 0.02, 2), z])
    W = max(float(hi[0] - lo[0]), 2 * (WHEEL_X + TYRE_HW[1]))
    return {
        "size_W_H_L": [round(W, 3), round(float(hi[1]), 3), round(float(hi[2] - lo[2]), 3)],
        "size_note": "W = the rear haunches (wider than the game's rear tyres, 6.70); H = the roof's top over the road; "
                     "L includes the splitter (body z -8.05 .. 8.05)",
        "wheels": [{"corner": k, "at": [round(sx * WHEEL_X, 3), WHEEL_R, z], "radius": WHEEL_R, "steer": k[0] == "F"}
                   for k, sx, z in (("FL", -1, AXLE_F), ("FR", 1, AXLE_F), ("RL", -1, AXLE_R), ("RR", 1, AXLE_R))],
        "arch": wc["arch"],
        "jets": jets,
        "hit": [3.25, 7.35], "accent": list(PALETTE["accent"]), "trim": list(PALETTE["trim"]),
        "palette": {"body_default": list(PALETTE["body"]), "accent": list(PALETTE["accent"]), "trim": list(PALETTE["trim"]),
                    "interior_default": list(PALETTE["interior"]), "glass_colour": list(PALETTE["glass"])},
        "glass_transparency": dict(GLASS_T),
        "glow": glow,
        # (the four outlets' mouths in the diffuser's back wall, 0.04 out of it: the jets fire through the diffuser)
        "thrusters": [[sx * x, OUTLET_Y, round(DIFF["back"] + 0.04, 3)] for sx, x in
                      ((-1, OUTLETS_X[1]), (-1, OUTLETS_X[0]), (1, OUTLETS_X[0]), (1, OUTLETS_X[1]))],
        "eye": list(EYE), "eyePassenger": [-EYE[0], EYE[1], EYE[2]],
        "wingMount": {"at": checks["wing_mount"]["at"], "normal": [0, 1, 0], "width": WING_W},
        "yoke": {"hub": list(YOKE), "tilt_deg": 20},
        "plate": {"centre": checks["plate"]["centre"], "normal": [0, 0, 1]},
    }


if __name__ == "__main__":
    main()
