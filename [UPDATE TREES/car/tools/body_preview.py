# [UPDATE TREES/car/tools/body_preview.py: large pictures of the generated body in Blender, while shaping it (Studio's pane here is phone sized). Nothing is saved
# in the open .blend: it works in a scene of its own. Exec it in the connected Blender:
#   exec(compile(open(r"...\body_preview.py").read(), "body_preview.py", "exec"), globals())
#   load_body(path)         reads the JSON Studio posted (body_dump.lua): one mesh per group, the generator's own normals; wheels from assets/wheels
#   shot("side", out)       renders one view to a PNG. side / top / front / rear: orthographic, 125 px per stud; front34 / rear34: as on the sheet
import bpy, json, math, os, re
from mathutils import Vector

ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
SCENE = "BodyPreview"
COL = "BodyPreviewCar"
PX = 125.0  # px per stud in the orthographic views (the sheet's panels at 3x)


def B(p):
    return (p[0], -p[2], p[1])


def scene():
    sc = bpy.data.scenes.get(SCENE)
    if sc is None:
        sc = bpy.data.scenes.new(SCENE)
    return sc


def collection():
    sc = scene()
    col = bpy.data.collections.get(COL)
    if col is None:
        col = bpy.data.collections.new(COL)
        sc.collection.children.link(col)
    for ob in list(col.objects):
        me = ob.data
        bpy.data.objects.remove(ob)
        if isinstance(me, bpy.types.Mesh) and me.users == 0:
            bpy.data.meshes.remove(me)
    return col


def material(name, base, metal, rough, spec=0.5, vcol=False):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    if vcol:
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        nt.links.new(attr.outputs[0], bs.inputs["Base Color"])
    else:
        bs.inputs["Base Color"].default_value = (base[0], base[1], base[2], 1)
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = rough
    try:
        bs.inputs["Specular IOR Level"].default_value = spec
    except Exception:
        pass
    nt.links.new(bs.outputs[0], out.inputs["Surface"])
    m.use_backface_culling = True  # as Roblox draws a mesh
    return m


def srgb(r, g, b):
    def f(c):
        c /= 255.0
        return c / 12.92 if c < 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (f(r), f(g), f(b))


PAINT = None


def materials():
    return {
        "paint": material("PrevPaint", srgb(205, 209, 216), 0.0, 0.32),
        "trim": material("PrevTrim", srgb(10, 11, 13), 0.3, 0.4),
        "glass": material("PrevGlass", srgb(10, 12, 15), 0.0, 0.08, 0.8),
        "dark": material("PrevDark", srgb(22, 23, 26), 0.0, 0.6),
        "red": material("PrevRed", srgb(220, 20, 26), 0.0, 0.4),
        "white": material("PrevWhite", srgb(255, 255, 255), 0.0, 0.3),
        "vcol": material("PrevVcol", (1, 1, 1), 0.4, 0.45, 0.5, True),
        "vpaint": material("PrevVPaint", (1, 1, 1), 0.0, 0.32, 0.5, True),
    }


def style(name, mats):
    if name in ("Paint",) or name.startswith("DoorPaint") or (name.startswith("DoorRoofFrame") and "In" not in name):
        return mats["paint"]
    if name == "Trim":
        return mats["trim"]
    if name in ("Glass", "GlassDeck") or name.startswith("DoorGlass") or name.startswith("DoorRoofGlass"):
        return mats["glass"]
    return mats["dark"]


def add_mesh(col, name, verts, normals, tris, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata([B(v) for v in verts], [], tris)
    me.update()
    if normals:
        for p in me.polygons:
            p.use_smooth = True
        me.normals_split_custom_set_from_vertices([B(n) for n in normals])
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


def parse_obj(path):
    pos, nrm, col, tris, center = [], [], [], [], (0, 0, 0)
    with open(path, encoding="ascii") as fh:
        for line in fh:
            if line.startswith("v "):
                n = [float(x) for x in line.split()[1:]]
                pos.append(n[:3])
                col.append(n[3:6] if len(n) >= 6 else [1, 1, 1])
            elif line.startswith("vn"):
                nrm.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                tris.append([int(t.split("/")[0]) - 1 for t in line.split()[1:4]])
            elif line.startswith("# center"):
                center = tuple(float(x) for x in line.split()[2:5])
    return pos, nrm, col, tris, center


def add_obj(col, name, path, at, turn, mat, tint=None, scale_x=1.0):
    """An OBJ exported for Roblox: vertices relative to `center`; at = where its centre's origin goes; turn: half turn about y (left wheels)."""
    pos, nrm, cols, tris, center = parse_obj(path)
    verts, normals = [], []
    for p, n in zip(pos, nrm):
        q = [p[0] * scale_x + center[0], p[1] + center[1], p[2] + center[2]]
        m = list(n)
        if turn:
            q = [-q[0], q[1], -q[2]]
            m = [-m[0], m[1], -m[2]]
        verts.append((q[0] + at[0], q[1] + at[1], q[2] + at[2]))
        normals.append(tuple(m))
    ob = add_mesh(col, name, verts, normals, tris, mat)
    me = ob.data
    attr = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    for poly in me.polygons:
        for k in range(poly.loop_total):
            li = poly.loop_start + k
            c = cols[me.loops[li].vertex_index]
            attr.data[li].color_srgb = (c[0], c[1], c[2], 1.0)
    return ob


def box(col, name, a, b, mat):
    """An axis-aligned box in the car's frame between corners a and b."""
    xs, ys, zs = (a[0], b[0]), (a[1], b[1]), (a[2], b[2])
    verts = [(x, y, z) for x in xs for y in ys for z in zs]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me = bpy.data.meshes.new(name)
    me.from_pydata([B(v) for v in verts], [], faces)
    me.update()
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    return ob


def load_body(path, wheels=True, extras=None):
    col = collection()
    mats = materials()
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    n = 0
    for name, g in data["groups"].items():
        if not g["tris"]:
            continue
        verts = [tuple(g["verts"][i:i + 3]) for i in range(0, len(g["verts"]), 3)]
        norm = [tuple(g["normals"][i:i + 3]) for i in range(0, len(g["normals"]), 3)]
        tris = [tuple(g["tris"][i:i + 3]) for i in range(0, len(g["tris"]), 3)]
        ob = add_mesh(col, name, verts, norm, tris, style(name, mats))
        # a mesh shows both sides in Blender; Roblox shows one: back faces off, or you look at the inside of the far panels
        n += len(tris)
    for b in data.get("boxes", []):
        pass
    if wheels:
        wdir = os.path.join(ROOT, "assets", "wheels")
        tyre = material("PrevTyre", srgb(16, 16, 17), 0.0, 0.75)
        disc = material("PrevDisc", srgb(205, 208, 214), 0.1, 0.4)
        bars = material("PrevBars", srgb(10, 10, 12), 0.5, 0.3)
        for z, front in ((data["P"]["ZF"], True), (data["P"]["ZR"], False)):
            for side in (1, -1):
                at = (side * data["P"]["WX"], data["P"]["RW"], z)
                sx = 1.0 if front else data["P"]["TWR"] / data["P"]["TW"]
                for part, mat in (("WheelTyre", tyre), ("WheelDisc", disc), ("WheelSpokes", bars), ("WheelHub", bars), ("WheelLip", disc)):
                    # the rear tyre is wider: the rim pieces move out by the difference
                    off = 0.0 if part == "WheelTyre" else (data["P"]["TWR"] - data["P"]["TW"]) / 2 if not front else 0.0
                    p = (at[0] + side * off, at[1], at[2])
                    add_obj(col, part, os.path.join(wdir, part + ".obj"), p, side < 0, mat, scale_x=sx if part == "WheelTyre" else 1.0)
    for e in data.get("strips", []):
        box(col, e["name"], e["a"], e["b"], mats[e["mat"]])
    assets = os.path.join(ROOT, "[UPDATE TREES", "car", "assets")
    for name, mat in (("RearDiffuser", mats["vcol"]), ("RearPanel", mats["vpaint"]), ("FrontMouth", mats["vcol"])):
        path = os.path.join(assets, name + ".obj")
        if os.path.exists(path):
            add_obj(col, name, path, (0, 0, 0), False, mat)
    sc = scene()
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    world = bpy.data.worlds.get("PrevWorld") or bpy.data.worlds.new("PrevWorld")
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes.get("Background")
    bg.inputs[0].default_value = (0.20, 0.20, 0.215, 1)
    bg.inputs[1].default_value = 1.0
    sc.world = world
    # a soft sun from the camera's side and high up, like the sheet's studio
    sun = bpy.data.objects.get("PrevSun")
    if sun is None:
        ld = bpy.data.lights.new("PrevSun", "SUN")
        sun = bpy.data.objects.new("PrevSun", ld)
        sc.collection.objects.link(sun)
    sun.data.energy = 3.0
    sun.data.angle = math.radians(25)
    sun.rotation_euler = (math.radians(35), 0, math.radians(-60))
    ground = bpy.data.objects.get("PrevGround")
    if ground is None:
        me = bpy.data.meshes.new("PrevGround")
        s = 80
        me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
        me.update()
        ground = bpy.data.objects.new("PrevGround", me)
        sc.collection.objects.link(ground)
        me.materials.append(material("PrevFloor", srgb(58, 58, 62), 0.0, 0.8))
    return {"tris": n}


VIEWS = {
    # car frame; ortho: from, at, up, pixels (w, h) with PX per stud
    "side": dict(ortho=True, frm=(-60, 2.0, 0.0), at=(0, 2.0, 0.0), up=(0, 1, 0), size=(2130, 732), center=(0.0, 2.28)),
    "top": dict(ortho=True, frm=(0, 60, 0.3), at=(0, 0, 0.3), up=(1, 0, 0), size=(2130, 1200), center=(0.3, 0)),
    "front": dict(ortho=True, frm=(0, 2.2, -60), at=(0, 2.2, 0), up=(0, 1, 0), size=(1300, 800), center=None),
    "rear": dict(ortho=True, frm=(0, 2.2, 60), at=(0, 2.2, 0), up=(0, 1, 0), size=(1300, 800), center=None),
    "front34": dict(ortho=False, frm=(-13.5, 3.2, -21.5), at=(0.2, 1.75, -1.2), up=(0, 1, 0), size=(1764, 966), lens=62),
    "rear34": dict(ortho=False, frm=(-13.0, 3.6, 21.5), at=(0.0, 1.9, 1.6), up=(0, 1, 0), size=(1758, 966), lens=62),
    "chase": dict(ortho=False, frm=(0, 6.6, 22), at=(0, 2.0, 5), up=(0, 1, 0), size=(1400, 800), lens=35),
    "low": dict(ortho=False, frm=(0, 1.7, 26), at=(0, 1.55, 7), up=(0, 1, 0), size=(1300, 800), lens=70),
    "frontp": dict(ortho=False, frm=(0, 2.4, -26), at=(0, 1.8, -7), up=(0, 1, 0), size=(1086, 966), lens=70),
    "rearp": dict(ortho=False, frm=(0, 2.6, 26), at=(0, 1.9, 7), up=(0, 1, 0), size=(1218, 732), lens=70),
}


def shot(name, out, samples=24):
    v = VIEWS[name]
    sc = scene()
    cam = bpy.data.objects.get("PrevCam")
    if cam is None:
        cam = bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
        sc.collection.objects.link(cam)
    sc.camera = cam
    eye, tgt = Vector(B(v["frm"])), Vector(B(v["at"]))
    up = Vector(B(v["up"]))
    d = (tgt - eye).normalized()
    cam.location = eye
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    # roll so that `up` is up
    right = d.cross(up).normalized()
    realup = right.cross(d).normalized()
    from mathutils import Matrix
    m = Matrix((right, realup, -d)).transposed().to_4x4()
    m.translation = eye
    cam.matrix_world = m
    w, h = v["size"]
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.render.resolution_percentage = 100
    cam.data.clip_end = 500
    if v["ortho"]:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = max(w, h) / PX
    else:
        cam.data.type = "PERSP"
        cam.data.sensor_fit = "HORIZONTAL"
        cam.data.lens = v["lens"]
    sc.eevee.taa_render_samples = samples
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True, scene=sc.name)
    return out
