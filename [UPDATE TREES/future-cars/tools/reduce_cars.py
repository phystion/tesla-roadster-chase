"""Four Creator Store cars -> lean game meshes, one mesh per role (Blender 5.2, headless).

blender --background --factory-startup --python tools\\reduce_cars.py -- [Car ...]

Reads export\\export_cars.obj + sidecar.json; writes reduced\\<Car>\\<Role>.fbx + report.json and the stills in
shots\\reduced\\. No car names = all four. Frame of every output: Roblox studs, +Y up, nose toward -Z, +X = the car's right.
"""
import bpy, bmesh, json, math, os, struct, sys, tempfile, zlib
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXPORT = os.path.join(HERE, "export")
CARS = ("Devlo", "Solo", "Cyclone", "Orbit")
BODY_ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass")
WELD = 1e-3  # studs: the OBJ has 6 significant digits, so heights near y = 1000 are rounded to 0.01
VIS_VIEWS = 160  # visibility cameras (Fibonacci sphere) from straight above down to MIN_ELEVATION
MIN_ELEVATION = -20.0  # degrees: "from below at shallow angles"
VIS_RES = 1024  # pixels: one pixel ~0.02 studs at the car
LENGTH = 16.0  # studs: Orbit's shell is scaled to this; the other three already are about this long
HOLE_AREA = 0.25  # studs^2: unseen regions this small and enclosed by seen faces are kept (see fill_holes)
CLUTTER_AREA = 1.0  # studs^2: interior islands smaller than this (steering wheels, levers, belts) are left out
METHODS = {"collapse": 0, "planar2_collapse": 2.0}  # reduction candidates: planar pre-pass angle (degrees) or none
WHEEL_METHODS = (*METHODS, "lathe")  # a wheel part is also tried as a surface of revolution (see lathe)
LATHE_CUTS, LATHE_MIN_STEPS = 12, 6  # half-planes through the axle a part is cut by; fewest steps round
LATHE_GAP = 0.05  # studs: a part is turned when its cuts lie within this of each other (tyres, lips, discs: up to
#                   0.025; spoked rims: 0.10 to 0.13), and a lathe face this far from the source has no surface under it
LADDER = (0.7, 0.5, 0.35, 0.25, 0.18, 0.12, 0.08, 0.05, 0.03, 0.02, 0.012)  # fractions of a mesh's faces tried
MIN_TRIS = 12
CAR_BUDGET, WHEEL_PAIR_MAX, INTERIOR_MAX, MESH_MAX = 12000, 520, 600, 10000  # triangles as drawn (4 wheels)
INTERIOR_TOL = 0.004  # of length: the interior is only seen through dark glass; the fewest triangles within this
WEIGHT = {"Accent": 0.5, "HeadLamp": 0.5, "TailLamp": 0.5}  # lamp and accent shapes held twice as close (others 1)
WEIGHT_WHEEL = {"Tyre": 0.5, "Rim": 1.0}  # the tyre's round outline is the wheel's silhouette
BEST_WHEEL = "FR"  # outer face already +X, and on every car it carries all of the wheel's parts
WHEEL_DETAIL = 0.1  # studs^2: wheel islands smaller than this (lug nuts, drilled-disc holes) are left out
SMOOTH_ANGLE = 40.0  # degrees: on Solo (whose vertex splits follow its normals) the source draws 32 % of the edges
#                      at 25-30 degrees hard, 59 % at 35-40, 75 %+ above 40 (the other sources also split at UV seams)
FLIP_REACH = 0.05  # studs (see check)
ORBIT_FLOOR_MAX = 400  # triangles kept free for Orbit's modelled floor and wheel wells
SHOTS = os.path.join(HERE, "shots", "reduced")
SHOT_VIEWS = {"front3q": (0.75, 1.0, 0.5), "rear3q": (-0.75, -1.0, 0.5), "side": (1.0, 0.0, 0.0), "top": (0.0, 0.0, 1.0),
              "lineup": (0.4, 1.0, 0.6), "below_rear": (0.45, -1.0, -0.55)}
ROLE_LOOK = {"Paint": ((96, 118, 150),), "Accent": ((60, 220, 255),), "HeadLamp": ((255, 255, 255), 1.0, 2.0),
             "TailLamp": ((255, 30, 20), 1.0, 2.0), "Glass": ((18, 22, 28), 0.5)}  # sRGB, alpha, glow
LINEUP_STEP = 9.0  # studs between the cars in the line-up
CLEAR = 0.15  # studs between Orbit's fitted wheels and its body
ARCH_BAND, ARCH_Z = 0.6, 1.5  # Orbit arches: the outer band (studs) whose lowest body point, when above ARCH_Z, is arch
ARCH_SPINE = 0.8  # Orbit's wheel-well walls stand at this |x| (studs): the fitted wheels' inner limit
WELL_STEP = 0.25  # studs between the points along a wheel-well wall where its top follows the body
FLOOR_Z = 0.3  # Orbit's cabin floor, in the shell frame (lowest shell point = 0)
UNDERBODY_RGB, INTERIOR_RGB = (24, 24, 27), (44, 44, 50)  # Orbit's modelled meshes (no source colour)
NOTES = {
    "frame": "Roblox studs, +Y up, nose toward -Z, +X = the car's right; origin between the wheels, wheels' lowest "
             "points at about y = 0; Tyre and Rim at the origin, axle along X, outer face +X (left wheels: turn them "
             "180 degrees about Y), built from the front-right wheel turned square to its own axle (axle_tilt_deg). "
             "Roblox places an imported MeshPart by its box centre: see each mesh's box.",
    "hidden_faces": "Two id-buffer renders per camera (160 cameras on a sphere at 2.4 x a 10-stud radius, straight "
                    "above down to 20 degrees below the horizon, 1024 px): with everything drawn, then without the "
                    "glass and see-through parts (a see-through lamp cover stays: it is the lens). Faces no camera "
                    "sees are removed, except small regions closed in by seen faces (missed slivers, pockets under "
                    "details). One side drawn per face, as Roblox draws it, but both sides of see-through parts "
                    "(turned to face away from the car's centre for the output) and of Orbit's double-sided shell. "
                    "Wheels: the same with a full sphere round the lone wheel.",
    "interior": "Trim islands seen mostly through the glass are Interior; interior islands under 1 stud^2 "
                "(steering wheels, levers) are left out.",
    "reduction": "Each mesh (and the tyre and each rim part) is reduced by quadric edge collapse, with and without a "
                 "2-degree planar pre-pass, at a ladder of counts; a turned wheel piece (every cut through the axle "
                 "alike: tyre, lip, barrel, disc, not spokes) is also rebuilt as a lathe (its own cross-section "
                 "turned round the axle). The triangles are split so every mesh sits at "
                 "the same deviation (lamps and accents, and the tyre, held to half of it), and at its count each "
                 "mesh keeps the best method. Deviation = from the visible source's vertices and face centres to "
                 "the reduced surface (and back: reduced_to_orig), as a fraction of the car's length; the split "
                 "and the choice use the worse 99th percentile of the two, or a quarter of the largest miss.",
    "normals": "Smooth, hard where faces meet at over 40 degrees (Solo's source, whose vertex splits follow its "
               "normals, draws most edges above 40 degrees hard and most below 30 smooth), then face-area weighted, "
               "for every role: the reduced meshes leave long thin triangles that the weighting keeps from "
               "shading crumpled.",
}


# ---------------------------------------------------------------- frames

def to_blender(p):
    """Roblox car frame (x, y up, z back) -> Blender working frame (x, y = nose, z = up)."""
    return Vector((p[0], -p[2], p[1]))


def to_roblox(p):
    return [round(float(p[0]), 4), round(float(p[2]), 4), round(float(-p[1]), 4)]


# ---------------------------------------------------------------- roles

def classify(car, p):
    """(role, reason) for one sidecar part; role None = left out. Reasons only where I judged."""
    was, mat, col, tr = p["was"], p["material"], tuple(p["color"]), p["transparency"]
    if car == "Devlo":  # the planner's table
        if p["group"] != "Body":
            return ("Tyre" if mat == "Concrete" else "Rim"), ""
        if was == "Paint Job":
            return ("Accent" if mat == "Neon" else "Paint"), ""
        return {"BackNeons": "Accent", "Light Housing": "Accent", "Light Shield": "Accent", "Head Lights": "HeadLamp",
                "Tail Lights": "TailLamp", "Tail Lights 2": "TailLamp", "Parts": "Trim", "Back Vent": "Trim",
                "Tail Bolts": "Trim", "Windows": "Glass"}[was], ""
    if car == "Solo":
        if was == "Detail" and col != (17, 17, 17):
            return None, "the light grey Detail mesh is only the nose shield badge and the rear maker lettering"
        return {
            "Color": ("Paint", "the body colour"),
            "Color2": ("Glass", "the orange Color2 at transparency 0.5 is the canopy") if tr > 0 else
                      ("Accent", "orange accents: nose bar, lamp surrounds, side panels, exhaust frames, wing fins"),
            "Detail": ("Trim", "dark trim"),
            "Interior": ("Interior", "seat, tub, dash"),
            "Lights": ("HeadLamp", "white Neon dots") if col == (248, 248, 248) else
                      ("TailLamp", "red Neon dots: tail rows, centre lamp, roof and side markers"),
            "FrontGlass": ("HeadLamp", "frosted cover over the head-lamp dots: its outline is the lamp's shape, so it is "
                                       "the lens; the dots under it are then hidden"),
            "RearGlass": ("TailLamp", "frosted covers over the tail-lamp dots and the centre lamp: the lens, as in front"),
            "Tire": ("Tyre", ""), "Rim": ("Rim", ""),
        }[was]
    if car == "Cyclone":
        if p["group"] != "Body":
            if mat == "Metal" or col == (27, 42, 53):
                return None, "brake caliper bolted to the rear-left wheel only: it would spin with a cloned wheel"
            return ("Tyre", "") if was == "Tire" else ("Rim", "spokes, lip, barrel, lug nuts, brake disc: all turn with the wheel")
        if col == (4, 175, 236):
            return "Paint", "the bright blue body"
        if was == "WINERS":
            return "Glass", "'WINERS' is the windows union: windscreen, side and rear windows (opaque black in the " \
                            "source, and there is no cabin behind it: see-through glass would show an empty shell)"
        if was in ("Light1", "Light2"):
            return "HeadLamp", "the white Neon Y-shaped lamps"
        if was == "BrakeLights" or col == (151, 0, 0):
            return "TailLamp", "the red rear lamps: tail clusters and the high stop strip"
        if tr > 0 and p["class"] == "WedgePart":
            return None, "smoked lens covers (black at 0.3 transparency) over the head lamps: the game's dark glass " \
                         "would hide the Y lamps; the lamps under them are the lens"
        return "Trim", "dark structure, splitter, diffuser, vents, mirrors, exhaust pipes and burnt-titanium tips"
    if p["name"] == "p002":
        return "Glass", "the canopy (Material Glass)"
    if p["name"] == "p006":
        return "Accent", "green Neon outline strips (its two round discs are split off as head lamps)"
    return "Paint", "the body shell pieces"


# ---------------------------------------------------------------- meshes as arrays

def arrays(me):
    """Vertex coords (n, 3) and triangle vertex ids (m, 3); every mesh here is triangles."""
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", co)
    tv = np.empty(len(me.polygons) * 3, "i4"); me.polygons.foreach_get("vertices", tv)
    return co.reshape(-1, 3), tv.reshape(-1, 3)


def new_mesh(name, co, tv, attrs=()):
    """A new object in the scene from (co, tv); attrs = (name, type, values) face attributes."""
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(co)); me.vertices.foreach_set("co", np.asarray(co, "f4").ravel())
    me.loops.add(len(tv) * 3); me.loops.foreach_set("vertex_index", np.asarray(tv, "i4").ravel())
    me.polygons.add(len(tv))
    me.polygons.foreach_set("loop_start", np.arange(0, len(tv) * 3, 3, dtype="i4"))
    me.update()
    for a, kind, vals in attrs:
        me.attributes.new(a, kind, "FACE").data.foreach_set("value", np.asarray(vals))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def face_ints(me, name):
    out = np.empty(len(me.polygons), "i4")
    me.attributes[name].data.foreach_get("value", out)
    return out


def weld(ob):
    """Merge coincident vertices, then drop the faces that leaves degenerate or doubled."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=WELD)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-8], context="FACES")
    bm.verts.index_update()
    seen, dup = set(), []
    for f in bm.faces:  # two faces on the same three verts (a back-to-back pair or a copy): keep one
        k = frozenset(v.index for v in f.verts)
        if k in seen:
            dup.append(f)
        seen.add(k)
    bmesh.ops.delete(bm, geom=dup, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(ob.data); bm.free()


# ---------------------------------------------------------------- loading

def count_obj_faces(path):
    """Triangles per OBJ group as written in the file (Blender's importer drops a few doubled ones)."""
    out, g = {}, None
    with open(path) as f:
        for line in f:
            if line.startswith("g "):
                g = line.split()[1]
            elif line.startswith("f "):
                out[g] = out.get(g, 0) + 1
    return out


def load():
    """{car: {"parts": [sidecar part + ob (welded working copy), shown (as imported, with the source's normals, for
    the stills), role, reason, file_tris]}}, both meshes in the car frame; Orbit's also "scale" (see orbit_frame)."""
    side = json.load(open(os.path.join(EXPORT, "sidecar.json")))
    obj = os.path.join(EXPORT, "export_cars.obj")
    file_tris = count_obj_faces(obj)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.obj_import(filepath=obj, use_split_groups=True)
    obs = {o.name: o for o in bpy.context.scene.objects}
    cars = {}
    for car in CARS:
        d = side[car]
        off = to_blender(d["offset"])
        parts = []
        cars[car] = {"parts": parts}
        for p in d["parts"]:
            g = car + p["name"] + "1"
            shown = obs[g]
            shown.data.transform(Matrix.Translation(-off) @ shown.matrix_world)  # the importer's Y-up turn is on it
            shown.matrix_world = Matrix.Identity(4)
            shown.data.materials.clear()
            ob = copy_object(shown, car + "_" + p["name"])
            for a in [a.name for a in ob.data.attributes if a.name in ("custom_normal", "sharp_edge", "sharp_face")]:
                ob.data.attributes.remove(ob.data.attributes[a])
            weld(ob)
            role, reason = classify(car, p)
            parts.append(dict(p, ob=ob, shown=shown, role=role, reason=reason, file_tris=file_tris[g]))
    cars["Orbit"]["scale"] = orbit_frame(cars["Orbit"]["parts"])
    return cars


def orbit_frame(parts):
    """Orbit comes raw. Its nose is already toward Blender +Y (= Roblox -Z): the two round lamp discs, the upright
    grille end and the long sloping canopy front are at that end; the sloped deck, the spine fin and the open pod ends
    at the other. Scale the shell (the Paint pieces, without the Neon outline or the glass) to LENGTH long, centre it
    across and along, lowest shell point at y = 0 (the ride height is set later from the arches)."""
    co = np.vstack([arrays(p["ob"].data)[0] for p in parts if p["role"] == "Paint"])
    lo, hi = co.min(0), co.max(0)
    s = LENGTH / (hi[1] - lo[1])
    m = Matrix.Scale(s, 4) @ Matrix.Translation(-Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2])))
    for p in parts:
        p["ob"].data.transform(m); p["shown"].data.transform(m)
    return s


# ---------------------------------------------------------------- visibility

def sphere_dirs(n, min_elev):
    """About n Fibonacci-sphere directions at or above min_elev degrees."""
    zmin = math.sin(math.radians(min_elev))
    m = round(n * 2 / (1 - zmin))
    golden = math.pi * (3 - math.sqrt(5))
    out = []
    for i in range(m):
        z = 1 - 2 * (i + 0.5) / m
        if z >= zmin:
            r = math.sqrt(1 - z * z)
            out.append(Vector((r * math.cos(golden * i), r * math.sin(golden * i), z)))
    return out


def seen_faces(meshes, dirs, centre, radius, cull):
    """For each (co, tv, two_sided) in meshes: bool per face, True where a camera at centre + d * 2.4 radius, framing
    that radius, sees any pixel of it. One Workbench render per direction, every face drawn flat in its own id colour;
    with cull, back faces are not drawn (Roblox draws one side), except for two_sided meshes (Roblox draws both sides
    of a transparent part), which get a flipped copy of each face under the same id."""
    dist = 2.4 * radius
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_backface_culling = "FLAT", "VERTEX", cull
    sh.show_object_outline = sh.show_cavity = sh.show_shadows = sh.show_specular_highlight = False
    sc.display.render_aa = "OFF"
    sc.render.dither_intensity = 0
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = VIS_RES
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "16"
    sc.render.image_settings.exr_codec = "NONE"
    drawn = [o for o in sc.objects if not o.hide_render]
    for o in drawn:
        o.hide_render = True
    obs, first = [], 1
    for co, tv, two_sided in meshes:
        ids = np.arange(first, first + len(tv)); first += len(tv)
        if two_sided:
            tv, ids = np.vstack([tv, tv[:, ::-1]]), np.concatenate([ids, ids])
        ob = new_mesh("ids", co, tv)
        rgb = np.stack([(ids >> s) & 255 for s in (0, 8, 16)], 1) / 255.0
        a = ob.data.color_attributes.new("id", "FLOAT_COLOR", "CORNER")
        a.data.foreach_set("color", np.repeat(np.hstack([rgb, np.ones((len(tv), 1))]), 3, 0).astype("f4").ravel())
        ob.data.color_attributes.active_color = a
        obs.append(ob)
    assert first < 1 << 24
    cam = bpy.data.objects.new("idcam", bpy.data.cameras.new("idcam"))
    sc.collection.objects.link(cam); sc.camera = cam
    cam.data.angle = 2 * math.atan(radius / dist)
    cam.data.clip_start, cam.data.clip_end = 0.05 * radius, dist * 3
    seen = np.zeros(first, bool)
    with tempfile.TemporaryDirectory() as tmp:
        sc.render.filepath = path = os.path.join(tmp, "ids.exr")
        for d in dirs:
            cam.location = centre + d * dist
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            bpy.ops.render.render(write_still=True)
            img = bpy.data.images.load(path)
            px = np.empty(VIS_RES * VIS_RES * 4, "f4"); img.pixels.foreach_get(px)
            bpy.data.images.remove(img)
            px = px.reshape(-1, 4)
            c = np.rint(px[px[:, 3] > 0.5, :3] * 255).astype(np.int64)
            seen[c[:, 0] | c[:, 1] << 8 | c[:, 2] << 16] = True
    for ob in obs:
        drop(ob)
    bpy.data.objects.remove(cam)
    for o in drawn:
        o.hide_render = False
    out, first = [], 1
    for co, tv, _ in meshes:
        out.append(seen[first:first + len(tv)]); first += len(tv)
    return out


# ---------------------------------------------------------------- topology

def edges_of(tv):
    """Per face-edge (3 per face): the face, a key for the undirected edge, and how many faces share that edge."""
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1).astype(np.int64)
    key = e[:, 0] * (int(tv.max()) + 1) + e[:, 1]
    _, inv, cnt = np.unique(key, return_inverse=True, return_counts=True)
    return np.tile(np.arange(len(tv)), 3), inv, cnt[inv]


def labels(n, pairs):
    """Connected-component label per element 0..n-1 joined by the (a, b) pairs (union-find)."""
    parent = np.arange(n)
    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for a, b in pairs:
        ra, rb = root(a), root(b)
        if ra != rb:
            parent[ra] = rb
    return np.array([root(i) for i in range(n)])


def face_pairs(face, edge, mask=None):
    """Pairs of faces that share an edge (both in mask, if given)."""
    order = np.argsort(edge, kind="stable")
    f, e = face[order], edge[order]
    same = e[1:] == e[:-1]
    a, b = f[:-1][same], f[1:][same]
    if mask is not None:
        keep = mask[a] & mask[b]
        a, b = a[keep], b[keep]
    return zip(a.tolist(), b.tolist())


def islands(tv):
    face, edge, _ = edges_of(tv)
    return labels(len(tv), face_pairs(face, edge))


def areas(co, tv):
    return 0.5 * np.linalg.norm(np.cross(co[tv[:, 1]] - co[tv[:, 0]], co[tv[:, 2]] - co[tv[:, 0]]), axis=1)


def fill_holes(co, tv, vis):
    """Unseen face regions closed in on every side by seen faces across plain two-face edges, smaller than
    HOLE_AREA and smaller than the seen part of their island: slivers the renders missed and pockets under small
    details. Kept, so the cut leaves no hole for the reduction to work around. (On a closed part every unseen region
    is closed in; the second size test keeps the hidden back of a brick out.)"""
    hid = ~vis
    if not hid.any():
        return vis
    face, edge, cnt = edges_of(tv)
    a = areas(co, tv)
    isl = np.unique(islands(tv), return_inverse=True)[1]
    _, comp = np.unique(labels(len(tv), face_pairs(face, edge, hid))[hid], return_inverse=True)
    open_ = np.zeros(len(tv), bool)  # touches an open edge or one shared by 3+ faces
    np.logical_or.at(open_, face, cnt != 2)
    bad = np.zeros(comp.max() + 1, bool)
    bad[comp[open_[hid]]] = True
    size, home = np.bincount(comp, a[hid]), np.zeros(comp.max() + 1, int)
    home[comp] = isl[hid]
    small = (size < HOLE_AREA) & (size < np.bincount(isl, a * vis)[home])
    out = vis.copy()
    out[hid] = (small & ~bad)[comp]
    return out


# ---------------------------------------------------------------- role sources

def sources(car, parts):
    """Hidden-face removal and the face-level role split. Returns {role: (co, tv, part index per face)} of the kept
    faces and the counts for the report."""
    body = [i for i, p in enumerate(parts) if p["role"] in BODY_ROLES + ("Interior",)]
    arr = {i: arrays(parts[i]["ob"].data) for i in body}
    co = np.vstack([arr[i][0] for i in body])
    centre = (co.min(0) + co.max(0)) / 2
    stats = {"faces_welded": 0, "hidden_removed": 0, "interior_from_trim": 0, "clutter_removed": 0, "turned_outward": 0}
    for i in body:  # see-through parts are drawn from both sides in the source: give them one side, the outside
        if parts[i]["transparency"] > 0:
            pco, ptv = arr[i]
            n = np.cross(pco[ptv[:, 1]] - pco[ptv[:, 0]], pco[ptv[:, 2]] - pco[ptv[:, 0]])
            inward = (n * (pco[ptv].mean(1) - centre)).sum(1) < 0
            ptv[inward] = ptv[inward][:, ::-1]
            stats["turned_outward"] += int(inward.sum())
    dirs = sphere_dirs(VIS_VIEWS, MIN_ELEVATION)
    cull = car != "Orbit"  # Orbit's shell is double-sided in the source (rbx_doublesided)
    meshes = [arr[i] + (parts[i]["transparency"] > 0,) for i in body]
    ext = dict(zip(body, seen_faces(meshes, dirs, Vector(centre), 10.0, cull)))  # everything drawn
    # Then without the glass and the other see-through parts (a lamp shield, exhaust grilles): what they cover is
    # seen through them; their own faces count as seen where the first pass saw them. A see-through lamp cover
    # stays: it is the lens, what it covers is not seen.
    opaque = [i for i in body if parts[i]["role"] != "Glass" and
              (parts[i]["transparency"] == 0 or parts[i]["role"] in ("HeadLamp", "TailLamp"))]
    seen = dict(ext)
    seen.update(zip(opaque, seen_faces([m for m, i in zip(meshes, body) if i in opaque], dirs, Vector(centre), 10.0,
                                       cull)))
    out = {}
    for i in body:
        p, (pco, ptv) = parts[i], arr[i]
        vis = seen[i]
        keep = fill_holes(pco, ptv, vis)
        stats["faces_welded"] += len(ptv)
        stats["hidden_removed"] += int((~keep).sum())
        role = np.full(len(ptv), p["role"], object)
        lab = np.unique(islands(ptv), return_inverse=True)[1]
        if p["role"] == "Trim":  # cabin furniture in the Trim meshes: islands mostly seen through the glass
            through = np.bincount(lab, vis & ~ext[i]) > np.bincount(lab, ext[i])
            inner = keep & through[lab]
            role[inner] = "Interior"
            stats["interior_from_trim"] += int(inner.sum())
        if car == "Orbit" and p["name"] == "p006":  # the two round Neon discs at the nose are the head lamps
            for k in range(lab.max() + 1):
                if np.ptp(pco[np.unique(ptv[lab == k])], 0).max() < 1.0:
                    role[lab == k] = "HeadLamp"
        small = np.bincount(lab, areas(pco, ptv)) < CLUTTER_AREA  # driver, wheel, levers, belts
        clutter = keep & (role == "Interior") & small[lab]
        stats["clutter_removed"] += int(clutter.sum())
        keep &= ~clutter
        for r in np.unique(role[keep]):
            out.setdefault(r, []).append((pco, ptv[keep & (role == r)], i))
    return {r: join(items) for r, items in out.items()}, stats


def join(items):
    """[(co, tv, part index)] -> one (co, tv, part index per face) with only the used vertices."""
    cos, tvs, pis, base = [], [], [], 0
    for co, tv, i in items:
        used = np.unique(tv)
        remap = np.full(len(co), -1); remap[used] = np.arange(len(used)) + base
        cos.append(co[used]); tvs.append(remap[tv]); pis.append(np.full(len(tv), i)); base += len(used)
    return np.vstack(cos), np.vstack(tvs), np.concatenate(pis)


# ---------------------------------------------------------------- reduction

def copy_object(src, name):
    ob = src.copy(); ob.data = src.data.copy(); ob.name = ob.data.name = name
    bpy.context.scene.collection.objects.link(ob)
    return ob


def drop(ob):
    me = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)


def decimate(src, target, planar):
    """A copy of src with at most target triangles: an optional planar pre-pass (dissolve faces meeting at under
    `planar` degrees, keeping tone borders, re-triangulate), then Blender's quadric edge collapse."""
    ob = copy_object(src, src.name + "_red")
    if planar:
        bm = bmesh.new(); bm.from_mesh(ob.data)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(planar), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.to_mesh(ob.data); bm.free()
    n = len(ob.data.polygons)
    if n > target:
        mod = ob.modifiers.new("collapse", "DECIMATE")
        mod.use_collapse_triangulate = True
        # The ratio is only roughly the share of faces kept (and on non-manifold meshes not even monotone):
        # bisect it, keeping the result closest under the target, or the smallest if the collapse stalls above.
        rank = lambda m: (m <= target, m if m <= target else -m)
        lo, hi, ratio, me = 0.0, 1.0, target / n, None
        for _ in range(14):
            mod.ratio = ratio
            new = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            if len(new.polygons) <= target:
                lo = ratio
            else:
                hi = ratio
            if me is None or rank(len(new.polygons)) > rank(len(me.polygons)):
                me, new = new, me
            if new:
                bpy.data.meshes.remove(new)
            if target * 0.99 <= len(me.polygons) <= target:
                break
            ratio = (lo + hi) / 2
        old = ob.data
        ob.modifiers.clear()
        ob.data = me; me.name = ob.name
        bpy.data.meshes.remove(old)
    weld(ob)  # the collapse can leave a zero-area face, a vertex with no face, or a thin part squashed flat into
    #           two faces on the same three vertices (Blender's FBX import drops one; Roblox's might not)
    assert all(len(p.vertices) == 3 for p in ob.data.polygons)
    return ob


def reduce(src, target, method):
    """src at most target triangles by one method; None if the method cannot get that low."""
    return lathe(src, target) if method == "lathe" else decimate(src, target, METHODS[method])


def distances(tree, pts):
    return np.array([tree.find_nearest(Vector(p))[3] for p in pts])


def deviation(orig, red, L):
    """Both ways, as fractions of the car's length: from the original's vertices and face centres to the reduced
    surface (o2r: detail lost) and from the reduced vertices and face centres to the original (r2o: surface added)."""
    (oc, ot), (rc, rt) = orig, red
    o2r = distances(BVHTree.FromPolygons(rc.tolist(), rt.tolist()), np.vstack([oc[np.unique(ot)], oc[ot].mean(1)])) / L
    r2o = distances(BVHTree.FromPolygons(oc.tolist(), ot.tolist()), np.vstack([rc[np.unique(rt)], rc[rt].mean(1)])) / L
    return {"max": round(float(o2r.max()), 5), "p99": round(float(np.percentile(o2r, 99)), 5),
            "mean": round(float(o2r.mean()), 6), "reduced_to_orig_max": round(float(r2o.max()), 5),
            "reduced_to_orig_p99": round(float(np.percentile(r2o, 99)), 5)}


def score(dev):
    """The one number the triangle split equalises: the worse of the two 99th percentiles, or a quarter of the
    largest miss (an island the collapse removed whole hides under the 99th percentile when it is small)."""
    return max(dev["p99"], dev["reduced_to_orig_p99"], dev["max"] / 4)


def envelope(lad):
    """Over every method, the lowest score reachable with at most n triangles: a staircase for split_budget."""
    out, best = [], math.inf
    for n, d in sorted(((n, d) for pts in lad.values() for n, d in pts), key=lambda x: (x[0], score(x[1]))):
        if score(d) < best:
            out.append((n, d)); best = score(d)
    return out


def ladder(src, L, methods):
    """Deviation at a ladder of triangle counts for each method: {method: [(tris, deviation), ...]}."""
    orig = arrays(src.data)
    n0 = len(orig[1])
    counts = sorted({max(MIN_TRIS, round(n0 * f)) for f in LADDER if n0 * f >= MIN_TRIS} | {n0}, reverse=True)
    out = {}
    for method in methods:
        out[method] = []
        for n in counts:
            red = reduce(src, n, method)
            if red is not None:
                out[method].append((len(red.data.polygons), deviation(orig, arrays(red.data), L)))
                drop(red)
    return out


def tris_for(curve, t):
    """Fewest triangles whose score is within t, read off a ladder curve between its rungs."""
    pts = sorted((n, score(d)) for n, d in curve)  # (tris, score) by tris
    for (n0, d0), (n1, d1) in zip(pts, pts[1:]):
        if d0 <= t:
            return n0
        if d1 <= t:  # score taken as linear in log(tris) between two rungs
            return math.ceil(n0 * (n1 / n0) ** ((d0 - t) / (d0 - d1)))
    return pts[-1][0]


def split_budget(curves, budget, weight):
    """Triangles per mesh so that every mesh sits at the same weighted score and the total fits the budget: the
    triangles go where the shape needs them. curves = {name: best-of-methods ladder}."""
    lo, hi = 1e-7, 1.0
    for _ in range(60):
        t = math.sqrt(lo * hi)
        if sum(tris_for(c, t * weight[k]) for k, c in curves.items()) > budget:
            lo = t
        else:
            hi = t
    return {k: tris_for(c, hi * weight[k]) for k, c in curves.items()}, hi


# ---------------------------------------------------------------- wheels

def wheel_corners(parts):
    """The drawn wheel at each corner, measured on its tyre: centre, radius about the axle, width along it, and how
    far the axle (the tyre's least-spread direction) is off the X axis."""
    out = {}
    for corner in ("FL", "FR", "RL", "RR"):
        co = np.vstack([arrays(p["ob"].data)[0] for p in parts if p["group"] == "Wheel_" + corner and p["role"] == "Tyre"])
        lo, hi = co.min(0), co.max(0)
        c = (lo + hi) / 2
        axis = np.linalg.eigh(np.cov((co - co.mean(0)).T))[1][:, 0]
        axis *= np.sign(axis[0])
        out[corner] = {"centre": to_roblox(c), "radius": round(float(np.hypot(co[:, 1] - c[1], co[:, 2] - c[2]).max()), 4),
                       "width": round(float(hi[0] - lo[0]), 4),
                       "axle_tilt_deg": round(math.degrees(math.acos(min(1.0, axis[0]))), 2), "_c": c, "_axis": axis}
    return out


def wheel_sources(parts, corners, corner):
    """The tyre and rim parts of one corner moved to the origin and turned square, its own axle (measured on the
    tyre) onto X, outer face +X (a right-hand wheel as it is): the game spins the wheel about X, and a wheel tilted
    on it wobbles. Unseen faces removed (a camera sphere round the lone wheel). One unit for the tyre (its parts are
    one round shape: reduced together, their outlines match) and one per rim part: {(role, part names): (co, tv,
    part index per face)}."""
    sel = [p for p in parts if p["group"] == "Wheel_" + corner and p["role"] in ("Tyre", "Rim")]
    c = corners[corner]["_c"]
    square = np.array(Vector(corners[corner]["_axis"]).rotation_difference(Vector((1, 0, 0))).to_matrix())
    arr = [arrays(p["ob"].data) for p in sel]
    arr = [((co - c) @ square.T, tv) for co, tv in arr]
    r = corners[corner]["radius"]
    vis = seen_faces([a + (False,) for a in arr], sphere_dirs(VIS_VIEWS, -90.0), Vector((0, 0, 0)), 1.3 * r, True)
    units, removed, detail = {}, 0, 0
    for p, (co, tv), v in zip(sel, arr, vis):
        keep = fill_holes(co, tv, v)
        removed += int((~keep).sum())
        lab = np.unique(islands(tv), return_inverse=True)[1]
        small = keep & (np.bincount(lab, areas(co, tv)) < WHEEL_DETAIL)[lab]  # lug nuts, drilled-disc holes
        detail += int(small.sum())
        if (keep & ~small).any():
            units.setdefault(p["role"] if p["role"] == "Tyre" else p["name"], []).append(
                (p, (co, tv[keep & ~small], parts.index(p))))
    return {(u[0][0]["role"], "+".join(p["name"] for p, _ in u)): join([i for _, i in u]) for u in units.values()}, \
        removed, detail


def cross_section(co, tv, theta):
    """The mesh (axle = X axis) cut by the half-plane through the axle at angle theta: [(points (n, 2) as (x, r),
    closed)], one polyline per piece the cut meets."""
    s = co @ np.array((0.0, -math.sin(theta), math.cos(theta)))  # signed distance to the plane
    e = np.sort(np.vstack([tv[:, [0, 1]], tv[:, [1, 2]], tv[:, [2, 0]]]), 1).astype(np.int64)
    face = np.tile(np.arange(len(tv)), 3)
    x = (s[e[:, 0]] > 0) != (s[e[:, 1]] > 0)  # a face the plane passes through is cut on exactly two edges
    (a, b), face = e[x].T, face[x]
    p = co[a] + (s[a] / (s[a] - s[b]))[:, None] * (co[b] - co[a])
    key = a * len(co) + b
    pt = dict(zip(key.tolist(), np.c_[p[:, 0], p @ np.array((0.0, math.cos(theta), math.sin(theta)))].tolist()))
    adj = {}
    for k0, k1 in key[np.argsort(face, kind="stable")].reshape(-1, 2).tolist():  # one segment per face
        if pt[k0][1] > 0 and pt[k1][1] > 0:  # on this half of the plane
            adj.setdefault(k0, []).append(k1); adj.setdefault(k1, []).append(k0)
    out, done = [], set()
    for k in sorted(adj, key=lambda k: len(adj[k]) != 1):  # open polylines from an end, then the loops
        if k not in done:
            chain = [k]; done.add(k)
            while nxt := [n for n in adj[chain[-1]] if n not in done]:
                chain.append(nxt[0]); done.add(nxt[0])
            q = np.array([pt[k] for k in chain])
            q = q[np.r_[True, np.linalg.norm(np.diff(q, axis=0), axis=1) > 1e-6]]
            if len(q) > 1:
                out.append((q, len(chain) > 2 and chain[0] in adj[chain[-1]]))
    return out


def seg_distance(q, polys):
    """Distance from each 2D point in q to the nearest segment of the polylines."""
    s = np.vstack([np.stack([p[:-1], p[1:]], 1) for p in (np.vstack([p, p[:1]]) if c else p for p, c in polys)])
    a, ab = s[:, 0], s[:, 1] - s[:, 0]
    t = np.clip(((q[:, None] - a) * ab).sum(2) / np.maximum((ab * ab).sum(1), 1e-18), 0, 1)
    return np.linalg.norm(q[:, None] - a - t[..., None] * ab, axis=2).min(1)


def douglas_peucker(p, eps):
    """Indices of the open polyline p that Douglas-Peucker keeps at tolerance eps."""
    keep, todo = {0, len(p) - 1}, [(0, len(p) - 1)]
    while todo:
        i, j = todo.pop()
        if j > i + 1:
            ab = p[j] - p[i]
            t = np.clip((p[i + 1:j] - p[i]) @ ab / max(ab @ ab, 1e-18), 0, 1)
            d = np.linalg.norm(p[i + 1:j] - p[i] - t[:, None] * ab, axis=1)
            if d.max() > eps:
                k = i + 1 + int(d.argmax())
                keep.add(k); todo += [(i, k), (k, j)]
    return sorted(keep)


def simplify(p, closed, eps):
    """(points, closed) of a polyline simplified to eps; a loop as two open halves between its farthest points."""
    if not closed:
        return p[douglas_peucker(p, eps)], False
    far = int(np.linalg.norm(p - p[0], axis=1).argmax())
    idx = douglas_peucker(p[:far + 1], eps)[:-1] + [far + i for i in douglas_peucker(np.vstack([p[far:], p[:1]]), eps)[:-1]]
    return p[idx], len(idx) > 2


def lathe(src, target):
    """A wheel part rebuilt as a surface of revolution about the axle (the X axis), as a tyre or a rim lip is turned:
    its profile is its own cross-section (cut by LATHE_CUTS half-planes through the axle, the cut nearest the others
    kept: one through a tread groove or a vent is the odd one out), simplified (Douglas-Peucker) and turned in N
    steps, the profile and the steps held to one tolerance, the smallest whose triangles fit target. Every piece of
    the profile gets the same N, so the halves of a tyre keep one outline. None if the part is not a turned shape
    (some two cuts lie more than LATHE_GAP apart: spokes) or target is too few."""
    co, tv = arrays(src.data)
    cuts = [cross_section(co, tv, 2 * math.pi * (k + 0.1) / LATHE_CUTS) for k in range(LATHE_CUTS)]
    if not all(cuts):
        return None
    pts = [np.vstack([p for p, _ in c]) for c in cuts]
    apart = np.array([[np.percentile(seg_distance(p, c), 95) for c in cuts] for p in pts])
    apart = np.maximum(apart, apart.T)  # 95 % of one cut's points within this of the other's lines, both ways
    k = int(np.argmin(apart.mean(1)))
    if apart[k].max() > LATHE_GAP:
        return None
    prof = cuts[k]
    rmax = max(p[:, 1].max() for p, _ in prof)
    tree, part = BVHTree.FromPolygons(co.tolist(), tv.tolist()), face_ints(src.data, "part")

    def turned(eps):
        """(vertices, faces, part per face): the profile within eps turned in steps that sag no more than eps, each
        piece facing as the source does there. Where the source has no surface (removed as unseen, e.g. the tyre's
        inside behind the spokes) the turned shape adds none: faces farther from it than LATHE_GAP (on a coarse
        lathe, than 2 eps) go."""
        n = max(LATHE_MIN_STEPS, math.ceil(math.pi / math.acos(max(-1.0, 1 - eps / rmax))))
        ang = 2 * math.pi * np.arange(n) / n
        V, F, piece = [], [], []
        for k, (q, closed) in enumerate(simplify(p, c, eps) for p, c in prof):
            rings = []
            for x, r in q:
                if r < 1e-4:  # on the axle: one vertex
                    rings.append([len(V)] * n); V.append((x, 0.0, 0.0))
                else:
                    rings.append(range(len(V), len(V) + n)); V += [(x, r * math.cos(t), r * math.sin(t)) for t in ang]
            order = list(range(len(q))) + [0] * closed
            for a, b in zip(order, order[1:]):
                for j in range(n):
                    quad = rings[a][j], rings[a][(j + 1) % n], rings[b][(j + 1) % n], rings[b][j]
                    for f in (quad[:3], (quad[0], quad[2], quad[3])):
                        if len(set(f)) == 3:
                            F.append(f); piece.append(k)
        V, F, piece = np.array(V), np.array(F), np.array(piece)
        near = [tree.find_nearest(Vector(c)) for c in V[F].mean(1)]
        nrm = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        agree = np.array([h[1].dot(Vector(m)) for h, m in zip(near, nrm)])
        for k in np.unique(piece):
            if agree[piece == k].sum() < 0:
                F[piece == k] = F[piece == k][:, ::-1]
        keep = np.array([h[3] for h in near]) <= max(LATHE_GAP, 2 * eps)
        return V, F[keep], part[[h[2] for h in near]][keep]
    lo, hi = 1e-4 * rmax, rmax
    best = turned(hi)
    if not 0 < len(best[1]) <= target:
        return None
    for _ in range(12):
        mid = math.sqrt(lo * hi)
        t = turned(mid)
        if 0 < len(t[1]) <= target:
            hi, best = mid, t
        else:
            lo = mid
    V, F, fpart = best
    used = np.unique(F)
    remap = np.full(len(V), -1); remap[used] = np.arange(len(used))
    return new_mesh(src.name + "_lathe", V[used], remap[F], [("part", "INT", fpart)])


# ---------------------------------------------------------------- finishing a mesh

def set_tones(ob, colours):
    """Vertex colours: each face the sRGB colour of the source part it was reduced from (its "part"; one colour on
    all three corners, so tones stay crisp; not the nearest source face: Cyclone's white rim lip lies on the black
    dish's edge). colours = {part index: (r, g, b)}."""
    part = face_ints(ob.data, "part")
    rgb = np.array([colours[i] for i in part], "f4") / 255.0
    a = ob.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    a.data.foreach_set("color_srgb", np.repeat(np.hstack([rgb, np.ones((len(rgb), 1), "f4")]), 3, 0).ravel())
    return sorted({tuple(colours[i]) for i in np.unique(part)})


def set_normals(ob):
    """Smooth shading, hard where faces meet at over SMOOTH_ANGLE, then face-area weighted normals (big faces set
    the shading of the long fan triangles a reduction leaves), baked as custom normals for the export."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(SMOOTH_ANGLE), keep_sharp_edges=False)
    ob.modifiers.new("weighted", "WEIGHTED_NORMAL").keep_sharp = True
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    old, ob.data = ob.data, me
    ob.modifiers.clear()
    bpy.data.meshes.remove(old)
    me.name = ob.name


def bounds(ob):
    """Box centre and size in the Roblox car frame (Roblox places an imported MeshPart by its box centre)."""
    co = arrays(ob.data)[0]
    lo, hi = co.min(0), co.max(0)
    return {"centre": to_roblox((lo + hi) / 2), "size": [round(float(v), 4) for v in (hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1])]}


def fbx_array(data, name, kind):
    """The values of one binary-FBX array property ('d' doubles or 'i' int32)."""
    pos = data.find(name.encode()) + len(name)
    assert data[pos:pos + 1] == kind.encode(), name
    n, enc, size = struct.unpack_from("<III", data, pos + 1)
    raw = data[pos + 13:pos + 13 + size]
    return np.frombuffer(zlib.decompress(raw) if enc else raw, "<f8" if kind == "d" else "<i4")


def fbx_check(path):
    """Read back the binary FBX: the axis / unit settings it declares, the mesh object's own transform (the last
    occurrence: the first ones are the property templates), its vertex bounds, triangle count and colours."""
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
    v = fbx_array(data, "Vertices", "d").reshape(-1, 3)
    out["vertices_min"], out["vertices_max"] = v.min(0).round(4).tolist(), v.max(0).round(4).tolist()
    idx = fbx_array(data, "PolygonVertexIndex", "i")
    ends = np.flatnonzero(idx < 0)
    out["triangles"] = len(ends)
    out["all_triangles"] = bool((np.diff(np.concatenate([[-1], ends])) == 3).all())
    if b"LayerElementColor" in data:
        c = fbx_array(data, "Colors", "d").reshape(-1, 4)
        out["vertex_colours_srgb"] = np.unique(np.rint(c[:, :3] * 255).astype(int), axis=0).tolist()
    return out


def export(ob, path):
    """FBX in studs, Y up, nose -Z, identity transform; read back and checked."""
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, axis_forward="-Z", axis_up="Y",
                             bake_space_transform=True, apply_scale_options="FBX_SCALE_UNITS", path_mode="STRIP",
                             bake_anim=False, colors_type="SRGB")
    # FBX_SCALE_UNITS writes the vertices in Blender units (= studs) and declares metres (UnitScaleFactor 100).
    r = fbx_check(path)
    b = bounds(ob)
    lo = np.array(b["centre"]) - np.array(b["size"]) / 2
    assert (r["UpAxis"], r["UpAxisSign"], r["FrontAxis"], r["FrontAxisSign"], r["CoordAxis"], r["CoordAxisSign"]) == \
        (1, 1, 2, 1, 0, 1), r
    assert r["UnitScaleFactor"] == 100 and r["Lcl Translation"] == [0, 0, 0] and r["Lcl Rotation"] == [0, 0, 0] \
        and r["Lcl Scaling"] == [1, 1, 1], r
    assert np.abs(np.array(r["vertices_min"]) - lo).max() < 2e-3, (r["vertices_min"], lo)
    assert r["triangles"] == len(ob.data.polygons) and r["all_triangles"], r
    return r


def check(ob, src):
    """All triangles, nothing loose or degenerate, and the flipped faces: those with no source face facing their
    way within FLIP_REACH beyond the nearest one (a face may lie nearest the far side of a thin part)."""
    bm = bmesh.new(); bm.from_mesh(ob.data)
    out = {"tris": len(bm.faces), "non_triangles": sum(len(f.verts) != 3 for f in bm.faces),
           "degenerate": sum(f.calc_area() < 1e-8 for f in bm.faces), "loose_verts": sum(not v.link_faces for v in bm.verts),
           "doubled": len(bm.faces) - len({frozenset(v.index for v in f.verts) for f in bm.faces})}
    bm.free()
    co, tv = src[:2]
    tree = BVHTree.FromPolygons(co.tolist(), tv.tolist())
    rco, rtv = arrays(ob.data)
    rn = np.cross(rco[rtv[:, 1]] - rco[rtv[:, 0]], rco[rtv[:, 2]] - rco[rtv[:, 0]])
    out["flipped"] = int(sum(not any(h[1].dot(Vector(n)) > 0 for h in
                                     tree.find_nearest_range(Vector(c), tree.find_nearest(Vector(c))[3] + FLIP_REACH))
                             for c, n in zip(rco[rtv].mean(1), rn)))
    assert out["non_triangles"] == out["loose_verts"] == out["doubled"] == 0, out
    return out


# ---------------------------------------------------------------- one car

def process(car, c):
    """Everything for one car: {role: finished object}, report. What is reduced on its own (a unit) is a body role,
    the tyre, or one part of the rim: a rim is a few parts of very different size (a thin lip ring beside a spoked
    disc), and reduced together the collapse spends the pair's few triangles on the big one."""
    parts = c["parts"]
    rep = {"roles": {p["name"]: {"was": p["was"], "role": p["role"], **({"why": p["reason"]} if p["reason"] else {})}
                     for p in parts}}
    units, rep["removal"] = sources(car, parts)
    rep["removal"]["parts_left_out"] = {p["name"]: p["file_tris"] for p in parts if p["role"] is None}
    L = float(np.ptp(np.vstack([s[0] for s in units.values()])[:, 1]))
    if car != "Orbit":
        corners = wheel_corners(parts)
        w, rep["removal"]["wheel_hidden_removed"], rep["removal"]["wheel_detail_removed"] = \
            wheel_sources(parts, corners, BEST_WHEEL)
        units.update(w)
        rep["wheels"] = {k: {kk: vv for kk, vv in v.items() if kk[0] != "_"} for k, v in corners.items()}
        rep["wheels"]["built_from"] = BEST_WHEEL
    role_of = lambda u: u[0] if isinstance(u, tuple) else u
    methods = lambda u: WHEEL_METHODS if isinstance(u, tuple) else METHODS
    colours = {i: tuple(p["color"]) for i, p in enumerate(parts)}
    obs = {}
    for u, (uco, utv, pidx) in units.items():
        ob = new_mesh(car + "_" + str(u), uco, utv, [("part", "INT", pidx)])
        weld(ob)
        tone = {t: k for k, t in enumerate(sorted({colours[i] for i in np.unique(pidx)}))}
        ob.data.polygons.foreach_set("material_index", np.array([tone[colours[i]] for i in face_ints(ob.data, "part")], "i4"))
        obs[u] = ob
    curves = {u: ladder(ob, L, methods(u)) for u, ob in obs.items()}
    env = {u: envelope(cv) for u, cv in curves.items()}
    wheel_units = [u for u in obs if isinstance(u, tuple)]
    count = split_budget({u: env[u] for u in wheel_units}, WHEEL_PAIR_MAX, {u: WEIGHT_WHEEL[u[0]] for u in wheel_units})[0]
    wheels = 4 * sum(count.values()) if wheel_units else 4 * WHEEL_PAIR_MAX  # Orbit: room for the game's wheels
    if "Interior" in obs:
        count["Interior"] = min(INTERIOR_MAX, tris_for(env["Interior"], INTERIOR_TOL))
    budget = CAR_BUDGET - wheels - count.get("Interior", INTERIOR_MAX if car == "Orbit" else 0) - \
        (ORBIT_FLOOR_MAX if car == "Orbit" else 0)
    body = {r: env[r] for r in BODY_ROLES if r in obs}
    split, level = split_budget(body, budget, {r: WEIGHT.get(r, 1.0) for r in body})
    count.update(split)
    rep["split"] = {"body_budget": budget, "common_score": round(level, 6), "weights": WEIGHT, "wheel_weights": WEIGHT_WHEEL}
    reduced, picked = {}, {}
    for u, ob in obs.items():  # each unit by the method that does it best at its count
        orig = arrays(ob.data)
        trials = {m: t for m in methods(u) if (t := reduce(ob, count[u], m)) is not None}
        devs = {m: deviation(orig, arrays(t.data), L) for m, t in trials.items()}
        picked[u] = min(devs, key=lambda m: score(devs[m]))
        for m, t in trials.items():
            if m != picked[u]:
                drop(t)
        reduced[u] = trials[picked[u]], devs
    out, rep["meshes"] = {}, {}
    for r in dict.fromkeys(role_of(u) for u in obs):
        mine = [u for u in obs if role_of(u) == r]
        src = merge(car + "_" + r + "_src", [obs[u] for u in mine])
        red = out[r] = merge(car + "_" + r, [reduced[u][0] for u in mine])
        orig = arrays(src.data)
        dev = deviation(orig, arrays(red.data), L)
        chk = check(red, orig)
        set_normals(red)
        before = [p for p in parts if p["role"] == r and p["group"] in ("Body", "Orbit", "Wheel_" + BEST_WHEEL)]
        m = rep["meshes"][r] = {"tris_before": int(sum(p["file_tris"] for p in before)),
                                "tris_after_removal": len(orig[1]), "tris": len(red.data.polygons), "deviation": dev,
                                "check": chk}
        if mine == [r]:
            m["method"], m["candidates"] = picked[r], reduced[r][1]
            m["ladder"] = {k: [[n, score(d)] for n, d in pts] for k, pts in curves[r].items()}
        else:
            m["parts"] = {u[1]: {"tris": len(reduced[u][0].data.polygons), "method": picked[u],
                                 "candidates": reduced[u][1]} for u in mine}
        if r in ("Trim", "Interior", "Tyre", "Rim"):
            m["vertex_colours_srgb"] = set_tones(red, colours)
        for u in mine:
            drop(obs[u]); drop(reduced[u][0])
        drop(src)
    rep["L"] = L
    return out, rep


def merge(name, objs):
    """One object from several (their face attribute "part" kept)."""
    if len(objs) == 1:
        return copy_object(objs[0], name)
    items = [arrays(o.data) + (face_ints(o.data, "part"),) for o in objs]
    base = np.cumsum([0] + [len(co) for co, _, _ in items])
    return new_mesh(name, np.vstack([co for co, _, _ in items]), np.vstack([tv + b for (_, tv, _), b in zip(items, base)]),
                    [("part", "INT", np.concatenate([p for _, _, p in items]))])


# ---------------------------------------------------------------- Orbit: arches, underbody, interior

def surface_points(obs, step):
    """Points about `step` apart over every triangle of the objects."""
    out = []
    for ob in obs:
        co, tv = arrays(ob.data)
        a, b, c = co[tv[:, 0]], co[tv[:, 1]], co[tv[:, 2]]
        k = np.ceil(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - a, axis=1)) / step).astype(int)
        for n in np.unique(np.maximum(k, 1)):
            m = np.maximum(k, 1) == n
            i, j = (g.ravel() for g in np.meshgrid(np.arange(n + 1), np.arange(n + 1)))
            u, v = (i[i + j <= n] / n)[None, :, None], (j[i + j <= n] / n)[None, :, None]
            out.append((a[m][:, None] * (1 - u - v) + b[m][:, None] * u + c[m][:, None] * v).reshape(-1, 3))
    return np.vstack(out)


def box(lo, hi, top=None):
    """A closed box as (co, tv), outward faces; top = optional heights of the 4 top corners (x-, y-), (x+, y-),
    (x+, y+), (x-, y+) for a top that follows the body."""
    (x0, y0, z0), (x1, y1, z1) = lo, hi
    t = top or (z1, z1, z1, z1)
    co = np.array([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, t[0]), (x1, y0, t[1]), (x1, y1, t[2]), (x0, y1, t[3])])
    q = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return co, np.array([t3 for a, b, c, d in q for t3 in ((a, b, c), (a, c, d))])


def wall(x, ys, bottom, tops, facing):
    """A one-sided vertical strip at x along ys, from bottom up to tops, its face toward +x (facing 1) or -x."""
    co = np.array([(x, y, z) for y, t in zip(ys, tops) for z in (bottom, max(t, bottom + 0.05))])
    n = len(ys) - 1
    tv = np.array([t for k in range(n) for t in ((2 * k, 2 * k + 2, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 1))])
    return co, (tv if facing * (ys[-1] - ys[0]) > 0 else tv[:, ::-1])


def solids(name, items, tone):
    """One object from several (co, tv) solids, all in one sRGB tone (vertex colours)."""
    cos, tvs, base = [], [], 0
    for co, tv in items:
        cos.append(co); tvs.append(tv + base); base += len(co)
    ob = new_mesh(name, np.vstack(cos), np.vstack(tvs))
    a = ob.data.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    a.data.foreach_set("color_srgb", np.tile(np.array([*tone, 255], "f4") / 255, len(ob.data.loops)))
    return ob


def orbit_extras(obs):
    """Orbit has no wheels, floor or cabin. On the reduced shell: find the four arches and one wheel radius /
    centre height that fits all four with CLEAR; build the underbody (Trim) and a simple interior; then set the
    ride height so those wheels touch y = 0 and the origin between them, as for the other cars."""
    body = [obs[r] for r in ("Paint", "Accent", "HeadLamp", "Glass")]
    shell = surface_points(body, 0.03)  # the glass included: a wheel must clear it too
    arches = {}
    for end, sy in (("F", 1), ("R", -1)):
        for side, sx in (("L", -1), ("R", 1)):
            Q = shell[(sx * shell[:, 0] > 0) & (sy * shell[:, 1] > 0)]
            x_out = float((sx * Q[:, 0]).max())
            band = Q[sx * Q[:, 0] > x_out - ARCH_BAND]  # the outer band, where the wheel stands
            ys = np.arange(0.05, 8.0, 0.1) * sy
            low = np.array([band[np.abs(band[:, 1] - y) < 0.05, 2].min(initial=9.0) for y in ys])
            run, best = [], []
            for y, z in zip(ys, low):  # the arch: the longest run of y where the body's lowest point is high
                run = run + [(y, z)] if z > ARCH_Z else []
                best = run if len(run) > len(best) else best
            o = np.array([p for p in best if p[1] < 9.0])  # its outline (bins with body above them)
            a, b, c = np.linalg.lstsq(np.c_[2 * o, np.ones(len(o))], (o ** 2).sum(1), rcond=None)[0]  # circle fit
            x_in = ARCH_SPINE + CLEAR
            near = shell[(sx * shell[:, 0] > x_in - CLEAR) & (sx * shell[:, 0] < x_out + CLEAR)]
            kd = KDTree(len(near))
            for i, (y, z) in enumerate(near[:, 1:]):
                kd.insert((y, z, 0.0), i)
            kd.balance()
            arches[end + side] = {"x": sx * (x_in + x_out) / 2, "width": x_out - x_in, "y": a, "kd": kd,
                                  "arch_circle": {"centre_y_z": [a, b], "radius": math.sqrt(c + a * a + b * b)},
                                  "y_span": sorted((best[0][0], best[-1][0]))}
    # The wheel goes where the arch is drawn round it: centres at the fitted circles' y, one height for all four
    # (the mean of the fitted heights); at each, the room to the nearest body point within the wheel's width.
    zc = float(np.mean([a["arch_circle"]["centre_y_z"][1] for a in arches.values()]))
    room = {k: a["kd"].find((a["y"], zc, 0.0))[2] - CLEAR for k, a in arches.items()}
    R = min(room.values())
    h = R - zc  # lift so that wheels of radius R centred at zc touch y = 0
    dy = -float(np.mean([a["y"] for a in arches.values()]))
    move = Matrix.Translation(Vector((0, dy, h)))
    fit = {"wheels": {k: {"centre": to_roblox((a["x"], a["y"] + dy, R)), "largest_radius": round(room[k], 3),
                          "width": round(a["width"], 3), "arch_y_span": sorted(round(-(v + dy), 3) for v in a["y_span"]),
                          "arch_outline_circle_radius": round(a["arch_circle"]["radius"], 3)}
                      for k, a in sorted(arches.items())},
           "radius_all_four": round(R, 3), "ride_height_lift": round(h, 3), "clearance": CLEAR}

    # Underbody (Trim): a pan at axle height under the cabin, a bulkhead across each end of the cabin with a lid on
    # to its arch, a wall just inside each wheel (its top following the body above it), and a shelf over the wheels
    # where the canopy reaches out over an arch. Built in the shell frame, then moved with everything else. Every
    # piece stands outside the wheels grown by CLEAR at its own heights: a wheel standing below the body reaches past
    # its arch's opening, most at the axle's height.
    yF, yR = arches["FR"]["y_span"], arches["RR"]["y_span"]

    def ends(z0, z1):
        """The rear and front y a piece from z0 to z1 high may reach: inside the arch openings and out of every
        wheel's circle of R + CLEAR (about its axle, in y and z) at the height of the piece nearest the axle."""
        dz = max(z0 - zc, zc - z1, 0.0)
        reach = math.sqrt(max((R + CLEAR) ** 2 - dz * dz, 0.0))
        return (max([yR[1]] + [a["y"] + reach for k, a in arches.items() if k[0] == "R"]),
                min([yF[0]] + [a["y"] - reach for k, a in arches.items() if k[0] == "F"]))
    width = lambda pts, y: np.abs(pts[np.abs(pts[:, 1] - y) < 0.1, 0]).max()  # half-width of points at y
    cabin = shell[(shell[:, 1] > yR[1]) & (shell[:, 1] < yF[0]) & (np.abs(shell[:, 0]) > 1.5)]  # the side walls
    between = lambda z0, z1: np.abs(cabin[(cabin[:, 2] > z0) & (cabin[:, 2] < z1), 0]).min()
    half = between(FLOOR_Z, FLOOR_Z + 2.3) - 0.2  # the cabin's free half-width
    plate = FLOOR_Z - 0.2  # the pan's top layer, which reaches further round the wheels than the slab under it
    p0, p1 = ends(zc, plate)
    q0, q1 = ends(plate, FLOOR_Z)
    pan = min(between(-9.0, FLOOR_Z + 0.1), width(shell, q0), width(shell, q1)) - 0.1  # inside the body
    pieces = [box((-pan, p0, zc), (pan, p1, plate)), box((-pan, q0, plate), (pan, q1, FLOOR_Z))]
    opaque = surface_points([obs[r] for r in ("Paint", "Accent", "HeadLamp")], 0.03)
    glass = arrays(obs["Glass"].data)[0]
    z = zc + R + CLEAR  # just above the wheels
    rb, fb = ends(FLOOR_Z, z + 0.1)  # the bulkheads' outer faces
    for face, edge, out in ((fb, yF[0], 1), (rb, yR[1], -1)):
        pieces.append(box((-half, min(face, face - 0.3 * out), FLOOR_Z), (half, max(face, face - 0.3 * out), z + 0.1)))
        pieces.append(box((-half, min(face, edge), z), (half, max(face, edge), z + 0.1)))  # the lid
        beyond = glass[out * (glass[:, 1] - edge) > 0]
        if len(beyond):  # the shelf: out to the canopy's end, or to where the body comes down to it
            x, reach, d = np.abs(beyond[:, 0]).max(), (out * (beyond[:, 1] - edge)).max(), 0.0
            while d < reach and opaque[(np.abs(opaque[:, 0]) < x) & (np.abs(opaque[:, 1] - edge - out * (d + 0.05)) <
                                                                      0.05), 2].min(initial=9.0) > z + 0.2:
                d += 0.1
            if d:
                pieces.append(box((-x, min(edge, edge + out * d), z), (x, max(edge, edge + out * d), z + 0.1)))
    for (y0, y1), lead in ((yF, (p1, yF[0])), (yR, (yR[1], p0))):
        ys = np.arange(y0, y1 + 1e-6, WELL_STEP)
        for sx in (-1, 1):
            band = lambda pts, y: pts[np.abs(pts[:, 1] - y) < WELL_STEP]
            near = lambda pts, y: band(pts, y)[np.abs(band(pts, y)[:, 0] - sx * ARCH_SPINE) < 0.3, 2]
            # under bodywork: up to it (or to glass tucked under it); under glass only: up to the shelf; under a
            # notch: up to the body's lowest point across the car there; past the body's end: no wall
            tops = np.array([near(shell, y).min() - 0.05 if len(near(opaque, y)) else z + 0.1 if len(near(shell, y))
                             else band(shell, y)[:, 2].min() - 0.05 if len(band(shell, y)) else np.nan for y in ys])
            under = np.isfinite(tops)
            pieces.append(wall(sx * ARCH_SPINE, ys[under], zc, tops[under], sx))
            pieces.append(wall(sx * ARCH_SPINE, np.array(lead), zc, (z + 0.1, z + 0.1), sx))  # on to the pan, under the lid
    trim = solids("Orbit_Trim", pieces, UNDERBODY_RGB)

    # interior on the pan between the bulkheads, clear of the walls: a tub, two seats (base + reclined back), a dash
    # under the windscreen
    cy0, cy1 = rb + 0.3, fb - 0.3
    seat_y = cy0 + 0.45 * (cy1 - cy0)
    items = [box((-half, cy0, FLOOR_Z), (half, cy1, FLOOR_Z + 0.35))]
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 0.3, sx * min(1.7, half)))
        items.append(box((x0, seat_y - 0.6, FLOOR_Z + 0.35), (x1, seat_y + 0.6, FLOOR_Z + 0.8)))
        back = box((x0, seat_y - 0.85, FLOOR_Z + 0.35), (x1, seat_y - 0.55, FLOOR_Z + 2.0))
        tilt = Matrix.Translation((0, seat_y - 0.7, FLOOR_Z + 0.35)) @ Matrix.Rotation(math.radians(14), 4, "X") @ \
            Matrix.Translation((0, -(seat_y - 0.7), -(FLOOR_Z + 0.35)))  # top leans back (toward -y)
        items.append((np.array([tilt @ Vector(v) for v in back[0]]), back[1]))
    dash = min(half, width(glass, cy1 - 0.7), width(glass, cy1)) - 0.2  # under the windscreen, not beside it
    items.append(box((-dash, cy1 - 0.7, FLOOR_Z + 1.1), (dash, cy1, FLOOR_Z + 1.7)))
    interior = solids("Orbit_Interior", items, INTERIOR_RGB)

    for ob in list(obs.values()) + [trim, interior]:
        ob.data.transform(move)
    obs["Trim"], obs["Interior"] = trim, interior
    fit["interior_clearance"] = clearance(interior, body)
    fit["underbody_clearance"] = clearance(trim, body)
    # the wheel each arch will really hold: R, the arch's whole width (a slightly wider tyre still clears)
    fit["wheel_clearance"] = wheel_clearance(obs, {k: (np.array((a["x"], a["y"] + dy, R)), R, a["width"])
                                                   for k, a in sorted(arches.items())})
    assert min(v[r] for v in fit["wheel_clearance"].values() for r in ("Trim", "Interior")) >= CLEAR - 0.01, \
        fit["wheel_clearance"]
    stand_ins = wheel_stand_ins(fit)
    fit["daylight_rays_through"] = daylight(obs, stand_ins, [a["y"] + dy for a in arches.values()], R)
    return fit, move, stand_ins


def clearance(ob, others):
    """How close the object comes to the others (studs, over points 0.03 apart on its surface), and how many of
    its vertices have none of the others straight above them (would show outside the body)."""
    co = np.vstack([arrays(o.data)[0] for o in others])
    base = np.cumsum([0] + [len(arrays(o.data)[0]) for o in others])
    tv = np.vstack([arrays(o.data)[1] + b for o, b in zip(others, base)])
    tree = BVHTree.FromPolygons(co.tolist(), tv.tolist())
    pts = surface_points([ob], 0.03)
    d = np.array([tree.find_nearest(Vector(p))[3] for p in pts])
    out = [p for p in arrays(ob.data)[0] if tree.ray_cast(Vector(p), Vector((0, 0, 1)))[0] is None]
    return {"min_distance": round(float(d.min()), 4), "closest_at": to_roblox(pts[d.argmin()]),
            "vertices_not_covered": len(out), "first_not_covered": [to_roblox(p) for p in out[:4]]}


def wheel_clearance(obs, wheels):
    """How far each mesh stays from each solid wheel cylinder (axle along X), over points 0.03 apart on the mesh;
    negative = cut that deep. wheels = {corner: (centre, radius, width)} -> {corner: {role: studs}}."""
    pts = {r: surface_points([ob], 0.03) for r, ob in obs.items()}
    out = {}
    for k, (c, radius, width) in wheels.items():
        out[k] = {}
        for r, p in pts.items():
            q = p - c
            d = np.c_[np.abs(q[:, 0]) - width / 2, np.hypot(q[:, 1], q[:, 2]) - radius]  # beyond the side, the rim
            out[k][r] = round(float((np.minimum(d.max(1), 0) + np.linalg.norm(np.maximum(d, 0), axis=1)).min()), 4)
    return out


def wheel_stand_ins(fit):
    """Plain cylinders where the fitted wheels go (the daylight test and the stills; not exported)."""
    out = []
    for w in fit["wheels"].values():
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=fit["radius_all_four"], depth=w["width"],
                                            location=to_blender(w["centre"]), rotation=(0, math.pi / 2, 0))
        ob = bpy.context.active_object
        ob.data.transform(ob.matrix_world); ob.matrix_world = Matrix.Identity(4)
        bm = bmesh.new(); bm.from_mesh(ob.data)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(ob.data); bm.free()
        out.append(ob)
    return out


def daylight(obs, wheels, wheel_ys, radius):
    """Rays straight across and straight up through the car that meet nothing opaque, 0.1 studs apart.
    Across: at every y, every height from the body's lowest point (over a wheel: from the wheel's top, if lower)
    up to the waistline: the highest body point below the canopy there (above it are the windows, glazed or open,
    as in the source). Up: every point of the body's footprint (the glass does not count: the sky through the
    canopy is what a floor must hide)."""
    def tree(objs):
        cos, tvs, base = [], [], 0
        for o in objs:
            co, tv = arrays(o.data)
            cos.append(co); tvs.append(tv + base); base += len(co)
        return BVHTree.FromPolygons(np.vstack(cos).tolist(), np.vstack(tvs).tolist())
    opaque = [o for r, o in obs.items() if r not in ("Glass", "Tyre", "Rim")] + wheels
    side, up = tree(opaque + [obs["Glass"]]), tree(opaque)
    paint, glass = arrays(obs["Paint"].data)[0], arrays(obs["Glass"].data)[0]
    lo, hi = paint.min(0), paint.max(0)
    across = []
    for y in np.arange(lo[1], hi[1], 0.1):
        col, win = paint[np.abs(paint[:, 1] - y) < 0.1, 2], glass[np.abs(glass[:, 1] - y) < 0.1, 2]
        if len(col):  # from the body's lowest point, or over a wheel from its top if that is lower (the gap)
            z0 = min([col.min()] + [radius + math.sqrt(radius ** 2 - (y - w) ** 2) for w in wheel_ys if abs(y - w) < radius])
            waist = col[col < win.min(initial=9e9)].max(initial=z0)
            across += [(y, z) for z in np.arange(z0, waist - 0.05, 0.1)]
    through = [p for p in across if side.ray_cast(Vector((-20.0, *p)), Vector((1, 0, 0)))[0] is None]
    inside = [(x, y) for x in np.arange(lo[0], hi[0], 0.1) for y in np.arange(lo[1], hi[1], 0.1)
              if side.ray_cast(Vector((x, y, 50.0)), Vector((0, 0, -1)))[0] is not None]  # under the body's top
    upward = [p for p in inside if up.ray_cast(Vector((*p, -1.0)), Vector((0, 0, 1)))[0] is None]
    return {"across": len(through), "across_tested": len(across), "up": len(upward), "up_tested": len(inside),
            "across_at_z": sorted({round(-p[0], 1) for p in through}), "up_at_xz": [to_roblox((*p, 0))[::2] for p in upward]}


# ---------------------------------------------------------------- stills

def material(name, rgb, alpha=1.0, glow=0.0, vertex_colours=False):
    """Plain material: sRGB colour (0-255), optional see-through, glow, or the mesh's own vertex colours."""
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = 0.5
    b.inputs["Alpha"].default_value = alpha
    if glow:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = glow
    if vertex_colours:
        a = m.node_tree.nodes.new("ShaderNodeAttribute"); a.attribute_name = "Col"
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
    return m


def set_material(ob, m):
    ob.data.materials.clear(); ob.data.materials.append(m)


def stills(cars, done):
    """ORIGINAL (source colours) and REDUCED (flat role colours as the game shows them) from the same four
    cameras, a wireframe-over-flat of each reduced car, Orbit's underbody from below and its wheel wells, and (when
    all four are run) the reduced cars in one line-up at one scale."""
    os.makedirs(SHOTS, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 32
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "Standard"
    sc.world = bpy.data.worlds.new("plain")
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.5
    sun.rotation_euler = (math.radians(40), 0, math.radians(35))
    sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    tan_x = math.tan(cam.data.angle / 2); tan_y = tan_x * 960 / 1280
    role_mat = {r: material(r, *look) for r, look in ROLE_LOOK.items()}
    tone_mat = material("tones", (255, 255, 255), vertex_colours=True)
    flat_mat, wire_mat = material("flat", (180, 180, 180)), material("wire", (5, 5, 5))
    stand_in_mat = material("stand_in", (60, 60, 64))
    src_mats = {}

    def shoot(obs, view, name, frame):
        for o in sc.objects:
            o.hide_render = o.type == "MESH" and o not in obs
        d = Vector(SHOT_VIEWS[view]).normalized()
        rot = Matrix.Identity(3).to_euler() if view == "top" else (-d).to_track_quat("-Z", "Y").to_euler()
        inv = rot.to_matrix().transposed()
        lo, hi = frame
        centre = (lo + hi) / 2
        corners = [Vector((x, y, z)) - centre for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
        dist = max(max(abs(c.x) / (0.9 * tan_x), abs(c.y) / (0.9 * tan_y)) + c.z for c in (inv @ p for p in corners))
        cam.location, cam.rotation_euler = centre + d * dist, rot
        sc.render.filepath = os.path.join(SHOTS, name + ".png")
        bpy.ops.render.render(write_still=True)
        return sc.render.filepath

    def world(o):
        m = np.array(o.matrix_world)
        return arrays(o.data)[0] @ m[:3, :3].T + m[:3, 3]

    def place(obs, rep, stand_ins, at):
        """Instances of the role meshes moved by `at`, the wheel pair at each corner (left ones turned 180 degrees
        about up), Orbit's stand-in wheels; materials: the role's flat colour, or the mesh's vertex colours."""
        out = []
        for ob in stand_ins:
            set_material(ob, stand_in_mat)
            o = bpy.data.objects.new(ob.name + "_shot", ob.data); sc.collection.objects.link(o)
            o.matrix_world = Matrix.Translation(at)
            out.append(o)
        for r, ob in obs.items():
            set_material(ob, tone_mat if ob.data.color_attributes.get("Col") else role_mat[r])
            spots = [Matrix.Translation(at)]
            if r in ("Tyre", "Rim"):
                spots = [Matrix.Translation(to_blender(w["centre"]) + at) @
                         (Matrix.Rotation(math.pi, 4, "Z") if w["centre"][0] < 0 else Matrix.Identity(4))
                         for k, w in rep["wheels"].items() if k in ("FL", "FR", "RL", "RR")]
            for m in spots:
                o = bpy.data.objects.new(ob.name + "_shot", ob.data); sc.collection.objects.link(o)
                o.matrix_world = m
                out.append(o)
        return out

    paths, row = [], []
    for i, (car, (obs, rep, stand_ins)) in enumerate(done.items()):
        src = []
        for p in cars[car]["parts"]:
            k = (tuple(p["color"]), round(p["transparency"], 2), p["material"] == "Neon")
            if k not in src_mats:
                src_mats[k] = material(str(k), k[0], 1 - k[1], 1.0 if k[2] else 0.0)
            set_material(p["shown"], src_mats[k]); src.append(p["shown"])
        red = place(obs, rep, stand_ins, Vector())
        co = np.vstack([world(o) for o in src + red])  # one frame for both (Orbit's source has no wheels)
        frame = (Vector(co.min(0)), Vector(co.max(0)))
        for view in ("front3q", "rear3q", "side", "top"):
            paths.append(shoot(src, view, "%s_original_%s" % (car, view), frame))
            paths.append(shoot(red, view, "%s_reduced_%s" % (car, view), frame))
        over = []
        for o in red:
            for mat, wire in ((flat_mat, False), (wire_mat, True)):
                c = bpy.data.objects.new(o.name + "_wire", o.data.copy()); sc.collection.objects.link(c)
                c.matrix_world = o.matrix_world; set_material(c, mat)
                if wire:
                    m = c.modifiers.new("wire", "WIREFRAME"); m.thickness, m.use_even_offset = 0.012, False
                over.append(c)
        paths.append(shoot(over, "front3q", "%s_reduced_wire" % car, frame))
        if stand_ins:  # Orbit's modelled underbody from below, and its wheel wells without the stand-in wheels
            paths.append(shoot(red, "below_rear", "%s_reduced_below_rear" % car, frame))
            paths.append(shoot([o for o in red if o.data not in [s.data for s in stand_ins]], "side",
                               "%s_reduced_side_wells" % car, frame))
        if len(done) == len(CARS):  # the line-up needs all four
            row += place(obs, rep, stand_ins, Vector((i * LINEUP_STEP, 0, 0)))
    if row:
        co = np.vstack([world(o) for o in row])
        paths.append(shoot(row, "lineup", "lineup", (Vector(co.min(0)), Vector(co.max(0)))))
    return paths


# ---------------------------------------------------------------- main

def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    assert set(want) <= set(CARS), want
    cars = load()
    done = {}
    for car in [c for c in CARS if c in want or not want]:
        obs, rep = process(car, cars[car])
        stand_ins = []
        if car == "Orbit":
            rep["orbit"], move, stand_ins = orbit_extras(obs)
            rep["orbit"]["shell_scale"] = round(cars[car]["scale"], 6)  # raw source -> LENGTH long
            for p in cars[car]["parts"]:  # the source in the same frame, for the stills
                p["shown"].data.transform(move)
            for r in ("Trim", "Interior"):
                set_normals(obs[r])
                rep["meshes"][r] = {"tris_before": 0, "tris": len(obs[r].data.polygons), "modelled": True,
                                    "check": check(obs[r], arrays(obs[r].data)),
                                    "vertex_colours_srgb": [UNDERBODY_RGB if r == "Trim" else INTERIOR_RGB]}
        out_dir = os.path.join(HERE, "reduced", car)
        os.makedirs(out_dir, exist_ok=True)
        for r, ob in obs.items():
            ob.name = r  # the FBX object's name
            m = rep["meshes"][r]
            m["box"] = bounds(ob)
            m["vertex_colours"] = "vertex_colours_srgb" in m
            m["fbx"] = export(ob, os.path.join(out_dir, r + ".fbx"))
            assert {tuple(c) for c in m["fbx"].get("vertex_colours_srgb", [])} == \
                {tuple(c) for c in m.get("vertex_colours_srgb", [])}, (r, m["fbx"].get("vertex_colours_srgb"))
            ob.name = car + "_" + r
        drawn = {r: m["tris"] * (4 if r in ("Tyre", "Rim") else 1) for r, m in rep["meshes"].items()}
        rep["tris_as_drawn"] = sum(drawn.values()) + (4 * WHEEL_PAIR_MAX if car == "Orbit" else 0)
        rep["notes"] = dict(NOTES, **({"tris_as_drawn": "includes 2,080 kept for the wheels the game fits",
                                       "double_sided": "set DoubleSided on Paint, Accent, HeadLamp and Glass, as the "
                                                       "source has it (rbx_doublesided): the shell is one sheet, and the "
                                                       "faces seen only from behind (through the open sides) were kept"}
                                      if car == "Orbit" else {}))
        assert rep["tris_as_drawn"] <= CAR_BUDGET and max(drawn.values()) <= MESH_MAX, drawn
        assert rep["meshes"].get("Interior", {"tris": 0})["tris"] <= INTERIOR_MAX
        assert sum(rep["meshes"][r]["tris"] for r in ("Tyre", "Rim") if r in rep["meshes"]) <= WHEEL_PAIR_MAX
        co = np.vstack([arrays(ob.data)[0] for r, ob in obs.items() if r not in ("Tyre", "Rim")])
        rep["size"] = [round(float(v), 3) for v in (np.ptp(co[:, 0]), np.ptp(co[:, 2]), np.ptp(co[:, 1]))]
        done[car] = (obs, rep, stand_ins)
    paths = stills(cars, done)
    for car, (obs, rep, _) in done.items():
        rep["stills"] = [p for p in paths if os.path.basename(p).startswith(car + "_") or "lineup" in p]
        with open(os.path.join(HERE, "reduced", car, "report.json"), "w") as f:
            json.dump(rep, f, indent=1, default=lambda o: o.item())
    print("DONE", {car: rep["tris_as_drawn"] for car, (_, rep, _) in done.items()})


if __name__ == "__main__":
    main()
