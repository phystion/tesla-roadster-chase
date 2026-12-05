"""Meshy OBJ -> Roblox vehicle-body intake (Blender 5.2, headless).

blender --background --factory-startup --python meshy_intake.py -- <in.obj> <out_dir> <shots_dir> [length_studs] [tri_budget]

Writes <name>_<budget/1000>k.fbx/.glb, <name>_6k.fbx/.glb, <name>_1024.png and report.json to out_dir
(<name> = out_dir's folder name) and the stills to shots_dir. Only reads the input folder.
"""
import bpy, bmesh, colorsys, json, math, os, struct, sys, zlib
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import convex_hull_2d

# Axes in the OBJ file's own coordinates. Blender's OBJ importer leaves the mesh data in those
# coordinates and puts its Y-up -> Z-up turn on the object, which is discarded below.
LENGTH_AXIS = 0  # OBJ X: longest extent; asserted below.
UP_AXIS, UP_SIGN = 1, +1  # OBJ +Y: canopy dome on top, rounded hull below (probe renders);
#                           the other short axis (Z) must be the mirror-symmetric one; asserted below.
FRONT_SIGN = -1  # OBJ -X is the bow. Evidence (probe renders, top/side/end-on): -X ends in one
#                  pointed nose and the canopy's long sloping windscreen faces it; +X is a square
#                  transom with a recessed jet-outlet tunnel split by a vertical fin, two forked tail
#                  points, and the canopy ends steeply toward it.
LOD_TRIS = 6000
WELD_REL = 1e-6  # merge distance as a fraction of length: only coincident verts
TINY_ISLAND = 0.002  # islands under 0.2 % of the surface area count as floating fragments
SMOOTH_ANGLE = 40.0  # degrees: edges sharper than this stay hard; see set_normals()
SEAM_WEIGHT = 0.5  # decimate weight of UV-seam verts (others 1); see reduce()
MAX_DEVIATION = 0.002  # of length (0.023 studs at 11.5): below a pixel at any normal camera distance
CANDIDATES = {  # name: (planar pre-pass angle in degrees or None, weight UV-seam verts)
    "collapse": (None, False),
    "collapse_seamweight": (None, True),
    "planar1_collapse_seamweight": (1.0, True),
}
VIEWS = {"front3q": (0.75, 1.0, 0.5), "side": (1.0, 0.0, 0.0), "top": (0.0, 0.0, 1.0), "rear3q": (-0.75, -1.0, 0.5)}


def components(n, pairs):
    parent = list(range(n))
    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for a, b in pairs:
        ra, rb = root(a), root(b)
        if ra != rb:
            parent[ra] = rb
    return [root(i) for i in range(n)]


def arrays(me):
    """Vertex coords, triangle vertex ids, per-triangle corner UVs and areas (all as numpy)."""
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3, "f8"); me.vertices.foreach_get("co", co)
    tv = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("vertices", tv)
    tl = np.empty(len(me.loop_triangles) * 3, "i4"); me.loop_triangles.foreach_get("loops", tl)
    uv = np.empty(len(me.loops) * 2, "f8"); me.attributes[me.uv_layers.active.name].data.foreach_get("vector", uv)
    co, tv = co.reshape(-1, 3), tv.reshape(-1, 3)
    tuv = uv.reshape(-1, 2)[tl.reshape(-1, 3)]
    area = 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)
    return co, tv, tuv, area


def bvh(co, tv):
    return BVHTree.FromPolygons(co.tolist(), tv.tolist())


def nearest(tree, pts):
    hits = [tree.find_nearest(Vector(p)) for p in pts]
    return np.array([h[0] for h in hits]), np.array([h[2] for h in hits]), np.array([h[3] for h in hits])


def seam_edges(bm):
    """Edges whose two faces disagree on the UV of either end (UV-island boundaries)."""
    uvl = bm.loops.layers.uv.active
    for e in bm.edges:
        if len(e.link_loops) == 2:
            l1, l2 = e.link_loops
            if (l1[uvl].uv - l2.link_loop_next[uvl].uv).length > 1e-6 or (l1.link_loop_next[uvl].uv - l2[uvl].uv).length > 1e-6:
                yield e


def seam_length(me):
    bm = bmesh.new(); bm.from_mesh(me)
    total = sum(e.calc_length() for e in seam_edges(bm))
    bm.free()
    return total


def stats(me, L):
    bm = bmesh.new(); bm.from_mesh(me)
    bm.verts.index_update()
    lab = components(len(bm.verts), [(e.verts[0].index, e.verts[1].index) for e in bm.edges])
    isl = {}
    for f in bm.faces:
        r = isl.setdefault(lab[f.verts[0].index], [0, 0.0])
        r[0] += len(f.verts) - 2
        r[1] += f.calc_area()
    bound = [e for e in bm.edges if len(e.link_faces) == 1]
    hole_lab = components(len(bm.verts), [(e.verts[0].index, e.verts[1].index) for e in bound])
    co = np.array([v.co for v in bm.verts])
    out = {
        "verts": len(bm.verts),
        "tris": sum(len(f.verts) - 2 for f in bm.faces),
        "non_triangle_faces": sum(1 for f in bm.faces if len(f.verts) != 3),
        "islands": sorted(({"tris": t, "area": round(a, 5)} for t, a in isl.values()), key=lambda d: -d["tris"]),
        "loose_verts": sum(1 for v in bm.verts if not v.link_faces),
        "non_manifold_edges": sum(1 for e in bm.edges if len(e.link_faces) > 2),
        "boundary_edges": len(bound),
        "holes": len({hole_lab[e.verts[0].index] for e in bound}),
        "degenerate_faces": sum(1 for f in bm.faces if f.calc_area() < 1e-10 * L * L),
        "bounds_min": co.min(0).round(4).tolist(), "bounds_max": co.max(0).round(4).tolist(),
    }
    bm.free()
    return out


def clean(me, L):
    bm = bmesh.new(); bm.from_mesh(me)
    n0 = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD_REL * L)
    merged = n0 - len(bm.verts)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=WELD_REL * L)
    bm.verts.index_update()
    lab = components(len(bm.verts), [(e.verts[0].index, e.verts[1].index) for e in bm.edges])
    area = {}
    for f in bm.faces:
        area[lab[f.verts[0].index]] = area.get(lab[f.verts[0].index], 0.0) + f.calc_area()
    total = sum(area.values())
    tiny = {r for r, a in area.items() if a < TINY_ISLAND * total}
    removed = []
    for r in tiny:
        vs = [v for v in bm.verts if lab[v.index] == r]
        c = np.array([v.co for v in vs])
        removed.append({"tris": sum(len(f.verts) - 2 for f in {f for v in vs for f in v.link_faces}),
                        "area_fraction": round(area[r] / total, 6), "size": (c.max(0) - c.min(0)).round(4).tolist()})
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if lab[v.index] in tiny], context="VERTS")
    before = [f.normal.copy() for f in bm.faces]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    flipped = sum(1 for f, n in zip(bm.faces, before) if f.normal.dot(n) < 0)
    bm.to_mesh(me); bm.free()
    return {"merged_verts": merged, "removed_fragments": removed, "faces_flipped_outward": flipped}


def axis_evidence(co, tv, L):
    ext = co.max(0) - co.min(0)
    tree = bvh(co, tv)
    sym = {}
    for a in range(3):
        if a == LENGTH_AXIS:
            continue
        m = co.copy()
        m[:, a] = co[:, a].max() + co[:, a].min() - m[:, a]
        sym["xyz"[a]] = round(float(nearest(tree, m)[2].mean() / L), 5)
    assert int(np.argmax(ext)) == LENGTH_AXIS, ext
    width = min(sym, key=sym.get)
    assert "xyz".index(width) not in (LENGTH_AXIS, UP_AXIS), sym
    return {"obj_extent_xyz": ext.round(4).tolist(), "mirror_error_by_axis_frac_of_length": sym,
            "length_axis": "xyz"[LENGTH_AXIS], "width_axis_most_symmetric": width,
            "up": ("+" if UP_SIGN > 0 else "-") + "xyz"[UP_AXIS], "front": ("+" if FRONT_SIGN > 0 else "-") + "xyz"[LENGTH_AXIS]}


def to_game_frame(ob, length):
    """Blender frame here: nose +Y, up +Z, right +X. The Y-up exporters turn that into Roblox's nose -Z."""
    e = [Vector(c) for c in Matrix.Identity(3)]
    fwd, up = e[LENGTH_AXIS] * FRONT_SIGN, e[UP_AXIS] * UP_SIGN
    R = Matrix((fwd.cross(up), fwd, up)).to_4x4()
    co = np.array([R @ v.co for v in ob.data.vertices])
    lo, hi = co.min(0), co.max(0)
    s = length / (hi[1] - lo[1])
    t = Vector((-(lo[0] + hi[0]) / 2 * s, -(lo[1] + hi[1]) / 2 * s, -lo[2] * s))
    ob.matrix_world = Matrix.Translation(t) @ Matrix.Scale(s, 4) @ R
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return s


def roblox(p):
    """Blender game frame (x, y, z) -> Roblox (x, z, -y): what the Y-up exporters write."""
    return [round(float(p[0]), 3), round(float(p[2]), 3), round(float(-p[1]), 3)]


def copy_object(src, name):
    ob = src.copy(); ob.data = src.data.copy(); ob.name = ob.data.name = name
    bpy.context.scene.collection.objects.link(ob)
    return ob


def reduce(src, name, target, planar, seamweight):
    ob = copy_object(src, name)
    if planar is not None:
        bm = bmesh.new(); bm.from_mesh(ob.data)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(planar), verts=bm.verts, edges=bm.edges, delimit={"UV"})
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.to_mesh(ob.data); bm.free()
    mod = ob.modifiers.new("decimate", "DECIMATE")
    mod.use_collapse_triangulate = True
    if seamweight:
        # Collapse reads a vertex's weight as how freely it may go. Measured on this model: weight 1 on
        # the seam verts and none elsewhere stalls at ~145k tris; seams at 0 hold every seam but stall at
        # ~7.2k; seams at SEAM_WEIGHT reach 6k and give the same 12k mesh as 0.
        bm = bmesh.new(); bm.from_mesh(ob.data)
        seam = {v.index for e in seam_edges(bm) for v in e.verts}
        bm.free()
        vg = ob.vertex_groups.new(name="free")
        vg.add([i for i in range(len(ob.data.vertices)) if i not in seam], 1.0, "REPLACE")
        vg.add(sorted(seam), SEAM_WEIGHT, "REPLACE")
        mod.vertex_group = vg.name
    base = len(ob.data.polygons)
    ratio = target / base
    for _ in range(8):
        mod.ratio = ratio
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        n = len(me.polygons)
        if n <= target:
            break
        bpy.data.meshes.remove(me)
        ratio *= target / n * 0.998
    assert n <= target, (name, n)
    old = ob.data
    ob.modifiers.clear(); ob.vertex_groups.clear()
    ob.data = me; me.name = name
    bpy.data.meshes.remove(old)
    assert all(len(p.vertices) == 3 for p in me.polygons)
    return ob


def bary(co, tv, fi, p):
    """Barycentric weights (n, 3) of points p in triangles fi of (co, tv)."""
    a, b, c = (co[tv[fi, k]] for k in range(3))
    v0, v1, v2 = b - a, c - a, p - a
    d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
    d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
    den = np.where(np.abs(d00 * d11 - d01 * d01) > 1e-20, d00 * d11 - d01 * d01, 1e-20)
    wb, wc = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
    return np.stack([1 - wb - wc, wb, wc], 1)


def set_normals(ob):
    """Hard edges recomputed by angle, then face-area weighted normals (see report "normals")."""
    for a in ("custom_normal", "sharp_edge"):  # both interpolated by the collapse
        ob.data.attributes.remove(ob.data.attributes[a])
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE), keep_sharp_edges=False)
    ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = ob.name


def sample(tex, uv):
    h, w, _ = tex.shape
    x = np.clip((np.mod(uv[:, 0], 1.0) * w).astype(int), 0, w - 1)
    y = np.clip((np.mod(uv[:, 1], 1.0) * h).astype(int), 0, h - 1)
    return tex[y, x, :3]


def measure(orig, red, tex, L):
    """Surface deviation both ways (fraction of length) and texture error at the original's triangle centroids."""
    co, tv, tuv, area = orig
    rco, rtv, rtuv, _ = red
    rtree, otree = bvh(rco, rtv), bvh(co, tv)
    d_o = nearest(rtree, co)[2] / L
    d_r = nearest(otree, rco)[2] / L
    cen = co[tv].mean(1)
    loc, fi, _ = nearest(rtree, cen)
    ruv = (bary(rco, rtv, fi, loc)[:, :, None] * rtuv[fi]).sum(1)
    err = np.linalg.norm(sample(tex, tuv.mean(1)) - sample(tex, ruv), axis=1) * 255
    w = area / area.sum()
    uvsign = lambda t: np.sign((t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 2, 0] - t[:, 0, 0]) * (t[:, 1, 1] - t[:, 0, 1]))
    major = np.sign((uvsign(tuv) * area).sum())
    return {
        "tris": len(rtv),
        "orig_to_reduced_max": round(float(d_o.max()), 5), "orig_to_reduced_mean": round(float(d_o.mean()), 6),
        "orig_to_reduced_p99": round(float(np.percentile(d_o, 99)), 5),
        "reduced_to_orig_max": round(float(d_r.max()), 5), "reduced_to_orig_mean": round(float(d_r.mean()), 6),
        "texture_error_mean_rgb255": round(float((err * w).sum()), 2),
        "surface_share_texture_error_over_48": round(float(w[err > 48].sum()), 4),
        "uv_flipped_tris": int((uvsign(rtuv) != major).sum()),
    }


def texture_regions(orig, tex, k=6):
    """Area-weighted k-means of the colour at each triangle centroid; per cluster: where it sits and how pure it is."""
    co, tv, tuv, area = orig
    col = sample(tex, tuv.mean(1))
    corners = [sample(tex, tuv[:, i]) for i in range(3)]
    w = area / area.sum()
    rng = np.random.default_rng(0)
    cen = col[[rng.choice(len(col), p=w)]]
    for _ in range(1, k):  # k-means++ seeding
        d = ((col[:, None] - cen[None]) ** 2).sum(2).min(1) * w
        cen = np.vstack([cen, col[rng.choice(len(col), p=d / d.sum())]])
    for _ in range(40):
        lab = ((col[:, None] - cen[None]) ** 2).sum(2).argmin(1)
        cen = np.array([np.average(col[lab == j], axis=0, weights=w[lab == j]) for j in range(k)])
    corner_lab = [((c[:, None] - cen[None]) ** 2).sum(2).argmin(1) for c in corners]
    pure = (corner_lab[0] == lab) & (corner_lab[1] == lab) & (corner_lab[2] == lab)
    nz = np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]])
    nz = nz[:, 2] / np.maximum(np.linalg.norm(nz, axis=1), 1e-20)
    p = co[tv].mean(1)
    ymin, ymax = co[:, 1].min(), co[:, 1].max()
    third = np.clip(((ymax - p[:, 1]) / (ymax - ymin) * 3).astype(int), 0, 2)  # 0 = front third
    mx, mn = col.max(1), col.min(1)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    lum = col @ np.array([0.2126, 0.7152, 0.0722])
    out = []
    for j in np.argsort(-np.array([w[lab == j].sum() for j in range(k)])):
        m = lab == j
        wj = w[m] / w[m].sum()
        out.append({
            "mean_colour": "#%02x%02x%02x" % tuple(int(round(v * 255)) for v in cen[j]),
            "surface_share": round(float(w[m].sum()), 4),
            "luminance_p5_p95": [round(float(np.percentile(lum[m], q)), 3) for q in (5, 95)],
            "saturation_mean": round(float((sat[m] * wj).sum()), 3),
            "hue_deg": round(float(colorsys.rgb_to_hsv(*cen[j])[0] * 360)),
            "facing_up_side_down": [round(float(wj[nz[m] > 0.5].sum()), 3), round(float(wj[abs(nz[m]) <= 0.5].sum()), 3), round(float(wj[nz[m] < -0.5].sum()), 3)],
            "front_mid_rear_thirds": [round(float(wj[third[m] == t].sum()), 3) for t in range(3)],
            "centroid_roblox": roblox((p[m] * wj[:, None]).sum(0)),
            "share_in_single_cluster_faces": round(float(wj[pure[m]].sum()), 3),
        })
    return out


def layout(me, L):
    """Footprint, rider surface, keel: measured on the final mesh, reported in Roblox axes."""
    co, tv, _, _ = arrays(me)
    hull = convex_hull_2d([(c[0], c[1]) for c in co])
    tree = bvh(co, tv)
    top, keel = [], []
    lo, hi = co[:, 1].min(), co[:, 1].max()
    for y in np.linspace(lo, hi, 25)[1:-1]:
        o, hits = Vector((0.0, y, co[:, 2].max() + 1)), []
        while (hit := tree.ray_cast(o, Vector((0, 0, -1))))[0] is not None:  # every surface the vertical line crosses
            hits.append(hit[0])
            o = hit[0] - Vector((0, 0, 1e-4))
        if hits:
            top.append(roblox(hits[0]) + [len(hits)])
        band = co[np.abs(co[:, 1] - y) < (hi - lo) / 48]
        if len(band):
            keel.append(roblox(band[band[:, 2].argmin()]))
    roof = max(top, key=lambda p: p[1])[:3]
    return {"bounds_min": roblox(co.min(0) * [1, 0, 1] + co.max(0) * [0, 1, 0]),
            "bounds_max": roblox(co.max(0) * [1, 0, 1] + co.min(0) * [0, 1, 0]),
            "size_xyz": [round(float(v), 3) for v in (np.ptp(co[:, 0]), np.ptp(co[:, 2]), np.ptp(co[:, 1]))],
            "footprint_convex_xz": [[round(float(co[i, 0]), 3), round(float(-co[i, 1]), 3)] for i in hull],
            "centreline_top_profile_xyz_layers": top,
            "centreline_highest_point": roof,
            "keel_line": keel}


def material(name, img):
    m = bpy.data.materials.new(name)
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.6
    t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
    m.node_tree.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def plain_material(name, rgb):
    m = bpy.data.materials.new(name)
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*rgb, 1)
    return m


def set_material(ob, m):
    ob.data.materials.clear(); ob.data.materials.append(m)


def glb_position_bounds(path):
    with open(path, "rb") as f:
        f.seek(12)
        n, _ = struct.unpack("<II", f.read(8))
        doc = json.loads(f.read(n))
    acc = doc["accessors"][doc["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]
    return {"min": [round(v, 3) for v in acc["min"]], "max": [round(v, 3) for v in acc["max"]],
            "node_transform": {k: doc["nodes"][0][k] for k in ("rotation", "scale", "translation") if k in doc["nodes"][0]}}


def fbx_check(path):
    """Read back from the binary FBX: the axis / unit settings it declares, the mesh object's own
    transform (last occurrence: the first ones are the property templates) and its raw vertex bounds."""
    with open(path, "rb") as f:
        data = f.read()
    out = {}
    for key in ("UpAxis", "UpAxisSign", "FrontAxis", "FrontAxisSign", "CoordAxis", "CoordAxisSign", "UnitScaleFactor",
                "Lcl Translation", "Lcl Rotation", "Lcl Scaling"):
        tag = b"S" + struct.pack("<I", len(key)) + key.encode()  # the P record: name, 3 more strings, values
        idx = data.rfind(tag)
        assert idx > 0, key
        if data[idx - len(tag):idx] == tag:  # "Lcl ..." records repeat the name as their type string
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
    pos = data.find(b"Vertices") + len(b"Vertices")
    assert data[pos:pos + 1] == b"d"
    n, enc, size = struct.unpack_from("<III", data, pos + 1)
    raw = data[pos + 13:pos + 13 + size]
    v = np.frombuffer(zlib.decompress(raw) if enc else raw, "<f8").reshape(-1, 3)
    out["vertices_min"], out["vertices_max"] = v.min(0).round(3).tolist(), v.max(0).round(3).tolist()
    return out


def export(ob, base):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=base + ".fbx", use_selection=True, object_types={"MESH"},
                             axis_forward="-Z", axis_up="Y", bake_space_transform=True,
                             apply_scale_options="FBX_SCALE_UNITS", path_mode="STRIP", bake_anim=False)
    # FBX_SCALE_UNITS writes the vertices in Blender units (= studs) and declares metres (UnitScaleFactor 100);
    # the default FBX_SCALE_NONE writes them x100 and declares centimetres.
    bpy.ops.export_scene.gltf(filepath=base + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_animations=False)
    return {"fbx": fbx_check(base + ".fbx"), "glb": glb_position_bounds(base + ".glb")}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    obj_path, out_dir, shots_dir = (os.path.abspath(a) for a in argv[:3])
    length = float(argv[3]) if len(argv) > 3 else 11.5
    budget = int(argv[4]) if len(argv) > 4 else 12000
    name = os.path.basename(os.path.normpath(out_dir))
    os.makedirs(out_dir, exist_ok=True); os.makedirs(shots_dir, exist_ok=True)
    rep = {"input": obj_path, "length_studs": length, "tri_budget": budget, "lod_tri_budget": LOD_TRIS}

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=obj_path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    assert len(meshes) == 1, meshes
    src = meshes[0]
    imgs = {n.image for m in src.data.materials for n in m.node_tree.nodes if n.type == "TEX_IMAGE"}
    assert len(imgs) == 1, imgs
    img4k = imgs.pop()
    src.matrix_world = Matrix.Identity(4)  # keep OBJ coordinates (see LENGTH_AXIS)
    L0 = float(np.ptp(arrays(src.data)[0][:, LENGTH_AXIS]))
    rep["raw"] = stats(src.data, L0)
    rep["raw"]["texture_px"] = list(img4k.size)
    rep["clean"] = clean(src.data, L0)
    co0, tv0, _, _ = arrays(src.data)
    rep["axes"] = axis_evidence(co0, tv0, L0)
    rep["axes"]["uniform_scale"] = round(to_game_frame(src, length), 5)
    src.name = src.data.name = name + "_original"
    rep["cleaned"] = stats(src.data, length)

    img = bpy.data.images.load(img4k.filepath_from_user(), check_existing=False)  # a second datablock: the 4096 one stays as read
    img.scale(1024, 1024)
    img.filepath_raw = os.path.join(out_dir, name + "_1024.png")
    img.file_format = "PNG"
    img.save()
    tex = np.empty(1024 * 1024 * 4, "f4"); img.pixels.foreach_get(tex)
    tex = tex.reshape(1024, 1024, 4)
    set_material(src, material("original_4096", img4k))
    game_mat = material(name, img)

    orig = arrays(src.data)
    rep["original_uv_seam_length"] = round(seam_length(src.data), 3)
    cands = {}
    for key, (planar, seamweight) in CANDIDATES.items():
        ob = reduce(src, key, budget, planar, seamweight)
        cands[key] = measure(orig, arrays(ob.data), tex, length)
        cands[key]["uv_seam_length"] = round(seam_length(ob.data), 3)
        bpy.data.objects.remove(ob)
        print("CANDIDATE", key, cands[key])
    # Best = least texture smear among the candidates whose surface stays within MAX_DEVIATION of the original.
    ok = [k for k, c in cands.items() if c["orig_to_reduced_max"] <= MAX_DEVIATION]
    assert ok, cands
    best = min(ok, key=lambda k: cands[k]["texture_error_mean_rgb255"])
    rep["candidates"], rep["chosen_method"] = cands, best

    finals = {}
    for tag, tris in ((str(budget // 1000) + "k", budget), ("6k", LOD_TRIS)):
        ob = reduce(src, name + "_" + tag, tris, *CANDIDATES[best])
        r = {"clean": clean(ob.data, length)}
        co = arrays(ob.data)[0]  # the collapse moves the extremes a little: re-centre and re-ground exactly
        shift = Vector((-(co[:, 0].min() + co[:, 0].max()) / 2, -(co[:, 1].min() + co[:, 1].max()) / 2, -co[:, 2].min()))
        ob.data.transform(Matrix.Translation(shift))
        r["regrounded_by"] = [round(v, 4) for v in shift]
        set_normals(ob)
        set_material(ob, game_mat)
        r["stats"] = stats(ob.data, length)
        assert r["stats"]["non_triangle_faces"] == 0 and r["stats"]["tris"] <= min(tris, 20000), r["stats"]
        r["measure"] = measure(orig, arrays(ob.data), tex, length)
        r["export_readback"] = export(ob, os.path.join(out_dir, ob.name))
        finals[tag] = (ob, r)
        rep[tag] = r
    rep["normals"] = ("smooth with hard edges above %g deg, then face-area weighted normals (custom, exported). The "
                      "reduction leaves long fan triangles that tilt about 14 deg off the true surface: plain smooth "
                      "normals, smooth-by-30-deg and normals copied from the original (Blender's custom normals are "
                      "clamped to each vertex fan) all showed crumpled shading; area weighting lets the big triangles "
                      "set the shading, which matched the original best in grey test renders" % SMOOTH_ANGLE)
    main_ob = finals[str(budget // 1000) + "k"][0]
    rep["layout_roblox"] = layout(main_ob.data, length)
    rep["texture"] = texture_regions(orig, tex)
    rep["frame"] = ("Roblox studs: +Y up, nose toward -Z, +X = the rider's right; origin at the footprint centre, "
                    "hull's lowest point y = 0. Blender held it nose +Y, up +Z; FBX axis_forward -Z / axis_up Y with "
                    "bake_space_transform and glTF +Y up both write vertices (x, z, -y), identity node transform.")

    rep["shots"] = shots(src, finals, shots_dir, name, length)
    with open(os.path.join(out_dir, "report.json"), "w") as f:
        json.dump(rep, f, indent=1, default=lambda o: o.item())  # numpy scalars
    print("DONE", best, {t: r["stats"]["tris"] for t, (_, r) in finals.items()})


def shots(src, finals, shots_dir, name, L):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 32
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("plain")
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.0
    sun.rotation_euler = (math.radians(40), 0, math.radians(35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 50
    co = arrays(src.data)[0]
    lo, hi = co.min(0), co.max(0)
    centre = Vector((lo + hi) / 2)
    corners = [Vector((x, y, z)) - centre for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    tan_x = math.tan(cam.data.angle / 2)  # horizontal: sensor fit AUTO on a landscape frame
    tan_y = tan_x * 960 / 1280

    wire_mat = plain_material("wire", (0.02, 0.02, 0.02))
    flat_mat = plain_material("flat", (0.7, 0.7, 0.7))
    extra = {}
    for tag, (ob, _) in finals.items():
        flat = copy_object(ob, ob.name + "_flat")
        set_material(flat, flat_mat)
        flat.data.attributes.remove(flat.data.attributes["custom_normal"])
        flat.data.polygons.foreach_set("use_smooth", [False] * len(flat.data.polygons))
        wire = copy_object(ob, ob.name + "_wire")
        set_material(wire, wire_mat)
        w = wire.modifiers.new("wire", "WIREFRAME")
        w.thickness, w.use_even_offset = 0.0012 * L, False  # even offset spikes out at the sharp tips
        extra[tag] = (flat, wire)
    every = [src] + [o for o, _ in finals.values()] + [o for pair in extra.values() for o in pair]

    def render(show, view, path):
        for o in every:
            o.hide_render = o not in show
        d = Vector(VIEWS[view]).normalized()
        rot = Euler((0, 0, 0)) if view == "top" else (-d).to_track_quat("-Z", "Y").to_euler()
        inv = rot.to_matrix().transposed()
        # nearest distance that keeps every bounding-box corner inside 90 % of the frame (camera looks down -Z)
        dist = max(max(abs(c.x) / (0.9 * tan_x), abs(c.y) / (0.9 * tan_y)) + c.z for c in (inv @ p for p in corners))
        cam.location, cam.rotation_euler = centre + d * dist, rot
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        return path

    out = []
    big = [t for t in finals if t != "6k"][0]
    for view in VIEWS:
        out.append(render([src], view, os.path.join(shots_dir, "original_%s.png" % view)))
        out.append(render([finals[big][0]], view, os.path.join(shots_dir, "%s_%s_%s.png" % (name, big, view))))
    for tag in finals:
        out.append(render(list(extra[tag]), "front3q", os.path.join(shots_dir, "%s_%s_wire_front3q.png" % (name, tag))))
    out.append(render([finals["6k"][0]], "front3q", os.path.join(shots_dir, "%s_6k_front3q.png" % name)))
    return out


main()
