"""Blender side of build/tools/paint_preview.py: one still of the Roadster wearing a moving paint's tile (a paint preview before any upload).

    blender --background --factory-startup --python build/tools/paint_preview_blender.py -- <export.json> <tile.png|-> <out.png> <view> <r,g,b>

export.json: build/tools/car_shape_export.lua's dump of the car (the body's mesh groups from the geometry it is built from, every other part).
The galaxy groups (the ones the game puts the tile on) get the paint row's base colour with the tile over it, projected from the six sides
like Roblox's Textures on a body panel, 9 studs a tile (Visuals GALAXY.tile). view: front (the shop's 3/4 front, a little above) or rear.
Roblox -> Blender: (x, y, z) -> (x, -z, y). Approximate by design: lighting, the paint's clear coat and the wheels (cylinders and six bars)
are stand-ins; the shape, the tile's scale and colours are the game's.
"""
import json
import math
import os
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
EXPORT, TILE, OUT, VIEW = argv[0], argv[1], argv[2], (argv[3] if len(argv) > 3 else "front")
BASE = tuple(int(c) for c in (argv[4] if len(argv) > 4 else "8,24,78").split(","))
TILE_STUDS = 9.0

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def lin(c):
    """sRGB 0-255 -> linear 0-1."""
    out = []
    for v in c[:3]:
        v = v / 255.0
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (out[0], out[1], out[2], 1.0)


def bl(p):
    return (p[0], -p[2], p[1])


def mat_basic(name, color, rough=0.4, metal=0.0, emit=0.0, coat=0.0, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if coat > 0:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = 0.04
    if emit > 0:
        b.inputs["Emission Color"].default_value = lin(color)
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
    return m


def mat_paint(name, base, tile_path):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    # (a clear coat like the game's RE_Paint + Reflectance 0.18: some sky in it, never a mirror)
    b.inputs["Roughness"].default_value = 0.34
    b.inputs["Specular IOR Level"].default_value = 0.35
    b.inputs["Coat Weight"].default_value = 0.3
    b.inputs["Coat Roughness"].default_value = 0.08
    if tile_path == "-":
        b.inputs["Base Color"].default_value = lin(base)
        return m
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    s = 1.0 / TILE_STUDS
    mp.inputs["Scale"].default_value = (s, s, s)
    img = nt.nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(tile_path)
    img.image.alpha_mode = "STRAIGHT"
    img.projection = "BOX"
    img.projection_blend = 0.25
    img.extension = "REPEAT"
    img.interpolation = "Cubic"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = lin(base)  # A
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    nt.links.new(mp.outputs["Vector"], img.inputs["Vector"])
    nt.links.new(img.outputs["Alpha"], mix.inputs["Factor"])
    nt.links.new(img.outputs["Color"], mix.inputs[7])  # B
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    return m


def add_mesh(name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata([bl(v) for v in verts], [], faces)
    me.update()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(mat)
    scene.collection.objects.link(ob)
    return ob


def xform(cf, p):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    return (x + r00 * p[0] + r01 * p[1] + r02 * p[2], y + r10 * p[0] + r11 * p[1] + r12 * p[2], z + r20 * p[0] + r21 * p[1] + r22 * p[2])


def box(cf, size, name, mat):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    vs = [xform(cf, (sx * hx, sy * hy, sz * hz)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    ob = add_mesh(name, vs, fs, mat)
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def cylinder(cf, length, radius, name, mat, seg=40, offset=0.0):
    """Roblox's cylinder: its axis along the part's X."""
    vs, fs = [], []
    for side in (-1, 1):
        for k in range(seg):
            a = 2 * math.pi * k / seg
            vs.append(xform(cf, (offset + side * length / 2, math.cos(a) * radius, math.sin(a) * radius)))
    for k in range(seg):
        n = (k + 1) % seg
        fs.append((k, n, seg + n, seg + k))
    fs.append(tuple(range(seg - 1, -1, -1)))
    fs.append(tuple(range(seg, 2 * seg)))
    return add_mesh(name, vs, fs, mat)


def tube(cf, length, r_out, r_in, name, mat, seg=40):
    """A tyre: a ring along the part's X (outer and inner walls, two flat rings), so the rim shows inside it."""
    vs, fs = [], []
    for side in (-1, 1):
        for r in (r_out, r_in):
            for k in range(seg):
                a = 2 * math.pi * k / seg
                vs.append(xform(cf, (side * length / 2, math.cos(a) * r, math.sin(a) * r)))
    def idx(side, ring, k):
        return (side * 2 + ring) * seg + (k % seg)
    for k in range(seg):
        fs.append((idx(0, 0, k), idx(0, 0, k + 1), idx(1, 0, k + 1), idx(1, 0, k)))  # outer wall
        fs.append((idx(0, 1, k), idx(1, 1, k), idx(1, 1, k + 1), idx(0, 1, k + 1)))  # inner wall
        fs.append((idx(0, 0, k), idx(0, 1, k), idx(0, 1, k + 1), idx(0, 0, k + 1)))  # inner side ring
        fs.append((idx(1, 0, k), idx(1, 0, k + 1), idx(1, 1, k + 1), idx(1, 1, k)))  # outer side ring
    return add_mesh(name, vs, fs, mat)


def wedge(cf, size, name, mat):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    p = [(-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz), (-hx, hy, hz), (hx, hy, hz)]
    vs = [xform(cf, q) for q in p]
    fs = [(0, 1, 2, 3), (3, 2, 5, 4), (0, 4, 5, 1), (0, 3, 4), (1, 5, 2)]
    return add_mesh(name, vs, fs, mat)


data = json.load(open(EXPORT))
mats = {}


def part_mat(e):
    key = (tuple(e["color"]), e["material"], e["name"])
    if key in mats:
        return mats[key]
    c, mt, n = e["color"], e["material"], e["name"]
    if n in ("FrontLightBar",):
        m = mat_basic(n, c, rough=0.2, emit=6.0)
    elif n in ("RearLightBar",):
        m = mat_basic(n, c, rough=0.2, emit=4.0)
    elif n in ("RearLightLens",):
        m = mat_basic(n, c, rough=0.1, emit=1.0)
    elif mt == "Metal":
        m = mat_basic(n, c, rough=0.3, metal=0.8)
    elif mt == "Rubber":
        m = mat_basic(n, c, rough=0.85)
    elif mt == "Glass":
        m = mat_basic(n, c, rough=0.05, coat=1.0)
    elif mt == "Neon":
        m = mat_basic(n, c, emit=4.0)
    else:
        m = mat_basic(n, c, rough=0.35)
    mats[key] = m
    return m


# the body: its mesh groups
paint_mat = mat_paint("Paint", BASE, TILE)
for name, g in data["groups"].items():
    look = g.get("look") or {"color": [28, 29, 32], "material": "SmoothPlastic", "transparency": 0}
    if g.get("galaxy"):
        m = paint_mat
    elif look["material"] == "Glass":
        m = mats.get("glass") or mat_basic("Glass", look["color"], rough=0.12, coat=0.35)  # dark tinted, some sky in it
        mats["glass"] = m
    elif name == "Trim":
        m = mat_basic(name, look["color"], rough=0.75)  # the cowl / vents: satin black, no studio light in it
    elif look["material"] == "Metal":
        m = mat_basic(name, look["color"], rough=0.5, metal=0.25)
    else:
        m = mat_basic(name, look["color"], rough=0.7)
    v = g["verts"]
    verts = [(v[i], v[i + 1], v[i + 2]) for i in range(0, len(v), 3)]
    t = g["tris"]
    faces = [(t[i] - 1, t[i + 1] - 1, t[i + 2] - 1) for i in range(0, len(t), 3)]
    add_mesh(name, verts, faces, m)

# every other part (the interior meshes, the driver and anything hidden left out: the dark glass shows nothing of them)
SKIP = {"CabinShell", "CabinTrim", "CabinLeather", "DoorTrimL", "DoorTrimR", "YokeSoft", "YokeMetal", "MirrorMount", "CenterScreen"}
for e in data["parts"]:
    n = e["name"]
    if e["transparency"] >= 0.95 or n.startswith("Driver") or n in SKIP:
        continue
    m = part_mat(e)
    cf, size = e["cf"], e["size"]
    if e.get("mesh"):
        if n == "Tyre":
            tube(cf, size[0], size[1] / 2 * 0.985, size[1] / 2 * 0.8, n, m)
        elif n in ("RimDisc", "RimEdge", "HubCap"):
            cylinder(cf, size[0], size[1] / 2, n, m)
        elif n == "StarSpoke":
            # six bars from the hub to the rim, across the face
            r = size[1] / 2
            for k in range(6):
                a = math.radians(60 * k + 30)
                ca, sa = math.cos(a), math.sin(a)
                mid = 0.6 * r
                rot = (cf[0], cf[1], cf[2])
                # the bar's own frame: X = the wheel's axis, Y = along the bar, Z = across it
                ax = (cf[3], cf[6], cf[9])
                up = (cf[4], cf[7], cf[10])
                bk = (cf[5], cf[8], cf[11])
                along = tuple(up[i] * ca + bk[i] * sa for i in range(3))
                across = tuple(-up[i] * sa + bk[i] * ca for i in range(3))
                centre = tuple(rot[i] + along[i] * mid for i in range(3))
                bcf = (centre[0], centre[1], centre[2], ax[0], along[0], across[0], ax[1], along[1], across[1], ax[2], along[2], across[2])
                box(bcf, (max(size[0], 0.06), 0.74 * r, 0.2), n, m)
        continue
    cls, shape = e["class"], e.get("shape")
    if cls == "WedgePart":
        wedge(cf, size, n, m)
    elif shape == "Cylinder":
        cylinder(cf, size[0], min(size[1], size[2]) / 2, n, m, seg=28)
    elif shape == "Ball":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=min(size) / 2, location=bl(cf[:3]))
        bpy.context.active_object.data.materials.append(m)
    else:
        box(cf, size, n, m)

# the ground: dark asphalt
gm = mat_basic("Ground", (17, 18, 21), rough=0.9)
add_mesh("Ground", [(-200, 0, -200), (200, 0, -200), (200, 0, 200), (-200, 0, 200)], [(0, 1, 2, 3)], gm)

# light: an HDRI for the reflections (not seen), a sun for the shadows, a plain dark backdrop behind the car
world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
wn = world.node_tree
bg = wn.nodes["Background"]
env = wn.nodes.new("ShaderNodeTexEnvironment")
hdri = os.path.join(bpy.utils.system_resource("DATAFILES"), "studiolights", "world", "studio.exr")
env.image = bpy.data.images.load(hdri)
wn.links.new(env.outputs["Color"], bg.inputs["Color"])
bg.inputs["Strength"].default_value = 0.75
sun = bpy.data.lights.new("Sun", "SUN")
sun.energy = 2.6
sun.angle = math.radians(3)
so = bpy.data.objects.new("Sun", sun)
so.rotation_euler = (math.radians(50), math.radians(10), math.radians(-35))
scene.collection.objects.link(so)

# the camera: the shop's 3/4 front, a little above (ItemVisual VIEWS.Paint's direction), or the rear
centre = (0.0, 1.9, -0.2)
d = (-0.95, 0.42, -0.8) if VIEW == "front" else (0.95, 0.62, 0.85)
ln = math.sqrt(sum(c * c for c in d))
dist = 33.0
eye = tuple(centre[i] + d[i] / ln * dist for i in range(3))
cam = bpy.data.cameras.new("Cam")
cam.lens_unit = "FOV"
cam.angle = math.radians(36)
co = bpy.data.objects.new("Cam", cam)
scene.collection.objects.link(co)
co.location = bl(eye)
target = bl(centre)
direction = tuple(target[i] - co.location[i] for i in range(3))
from mathutils import Vector  # noqa: E402

co.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()
scene.camera = co

for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        continue
try:
    scene.eevee.taa_render_samples = 64
except AttributeError:
    pass
scene.render.resolution_x = 1280
scene.render.resolution_y = 720
scene.render.film_transparent = True  # the sky: a dark backdrop added by paint_preview.py
scene.view_settings.view_transform = "Standard"  # (literal colours, closer to the game's than AgX's)
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("RESULT", json.dumps({"out": OUT, "engine": scene.render.engine}))
