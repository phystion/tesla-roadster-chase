"""Honest renders of the Cyclone: the OBJs drawn as Roblox draws them (Blender EEVEE).

Each OBJ is rebuilt exactly (one Blender vertex per OBJ vertex, the file's own 'vn' as custom normals, its vertex colours),
and every material is ONE-SIDED (backface culling): a Roblox MeshPart draws only the faces turned toward the camera, so a
body with no inner skin is see-through from inside, as in the game.
Game frame in the arguments (studs, +Y up, -Z the nose, +X the car's right); Blender's z-up only inside g2b.

blender --background --factory-startup --python render.py -- --job <name> [options]   (see JOBS at the bottom)
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cyc  # noqa: E402

PAINT = (4, 175, 236)            # the row's Config colour (Lambro blue)
TRIM_DARK = (30, 31, 35)
IVORY = (225, 220, 206)          # Visuals COLORS.Ivory: the cabin colour a player has by default (Interior)
GLASS_RGB = (24, 26, 30)         # kit_from_meshes' GLASS
RES = (1280, 720)


def g2b(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], -co[:, 2], co[:, 1]]


def srgb2lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


# ---------------------------------------------------------------- materials
def material(name, rgb, rough=0.5, spec=0.5, glow=0.0, alpha=1.0, metallic=0.0, vcol=False, cull=True):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    lin = [float(v) for v in srgb2lin(np.array(rgb) / 255.0)]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Specular IOR Level"].default_value = spec
    if vcol:
        a = nt.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        mul.inputs[6].default_value = (*lin, 1)
        nt.links.new(a.outputs["Color"], mul.inputs[7])
        nt.links.new(mul.outputs[2], b.inputs["Base Color"])
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = glow
    m.use_backface_culling = cull
    try:
        m.use_backface_culling_shadow = False
    except AttributeError:
        pass
    return m


def looks(glass_alpha, roof_alpha=None):
    return {
        "Paint": dict(rgb=PAINT, rough=0.45, spec=0.45),
        "Trim": dict(rgb=(255, 255, 255), rough=0.6, spec=0.3, vcol=True),
        "HeadLamp": dict(rgb=(236, 243, 255), rough=0.3, glow=5.0),
        "TailLamp": dict(rgb=(200, 16, 24), rough=0.3, glow=4.0),
        "Glass": dict(rgb=GLASS_RGB, rough=0.15, spec=0.7, alpha=glass_alpha),
        "GlassRoof": dict(rgb=GLASS_RGB, rough=0.15, spec=0.7, alpha=roof_alpha if roof_alpha is not None else glass_alpha),
        "Interior": dict(rgb=IVORY, rough=0.75, spec=0.2),
        "CabinTrim": dict(rgb=TRIM_DARK, rough=0.7, spec=0.25),
        "Rim": dict(rgb=(255, 255, 255), rough=0.4, vcol=True),
        "Tyre": dict(rgb=(255, 255, 255), rough=0.8, vcol=True),
    }


# ---------------------------------------------------------------- objects
def obj_object(path, name, cut=None):
    """cut: (y_above, box) faces to leave out (cutaways): a face whose centre is above y_above, or inside box (lo, hi)
    (game frame); done here on the arrays (a bmesh round trip with free custom normals hung Blender 5.2)."""
    V, N, F, C, centre, size = cyc.read_obj(path)
    if cut is not None and (cut[0] is not None or cut[1] is not None):
        cen = V[F].mean(1)
        drop = np.zeros(len(F), bool)
        if cut[0] is not None:
            drop |= cen[:, 1] > cut[0]
        if cut[1] is not None:
            lo, hi = np.asarray(cut[1][0]), np.asarray(cut[1][1])
            drop |= np.all((cen >= lo) & (cen <= hi), axis=1)
        F = F[~drop]
        used = np.unique(F)
        remap = -np.ones(len(V), int)
        remap[used] = np.arange(len(used))
        V, N, C, F = V[used], N[used], C[used], remap[F]
    me = bpy.data.meshes.new(name)
    me.from_pydata(g2b(V).tolist(), [], F.tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    nb = g2b(N)
    nb /= np.maximum(np.linalg.norm(nb, axis=1), 1e-12)[:, None]
    a = me.attributes.new("custom_normal", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", nb.astype("f4").ravel())
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    lin = srgb2lin(np.clip(C, 0, 1))
    col.data.foreach_set("color", np.c_[lin, np.ones(len(lin))].astype("f4").ravel())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, len(F)


def mesh_object(V, F, name, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(g2b(V).tolist(), [], np.asarray(F).tolist())
    me.update()
    ob = bpy.data.objects.new(name, me)
    ob.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def cylinder(c, axis, r, h, n=32):
    """(V, F) of a closed cylinder: centre c, unit axis, radius, length."""
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    u = np.cross(axis, (0, 1, 0) if abs(axis[1]) < 0.9 else (1, 0, 0))
    u /= np.linalg.norm(u)
    v = np.cross(axis, u)
    ang = np.linspace(0, 2 * math.pi, n, endpoint=False)
    ring = np.cos(ang)[:, None] * u + np.sin(ang)[:, None] * v
    c = np.asarray(c, float)
    V = np.vstack([c - axis * h / 2 + r * ring, c + axis * h / 2 + r * ring, [c - axis * h / 2], [c + axis * h / 2]])
    F = []
    for i in range(n):
        j = (i + 1) % n
        F += [(i, j, n + j), (i, n + j, n + i), (2 * n, j, i), (2 * n + 1, n + i, n + j)]
    return V, np.array(F)


def wheel_objects():
    """Stand-ins for the game's Roadster wheel at the row's corners (renders only): a dark tyre, a light rim face."""
    tyre_m = material("standin_tyre", (24, 24, 26), 0.85, 0.2)
    rim_m = material("standin_rim", (205, 208, 214), 0.35, 0.5)
    obs = []
    for k, (x, y, z) in cyc.WHEELS.items():
        s = -1 if x < 0 else 1
        V, F = cylinder((x, y, z), (1, 0, 0), cyc.WHEEL_R, 0.95)
        obs.append(mesh_object(V, F, "tyre_" + k, tyre_m))
        V, F = cylinder((x + s * 0.47, y, z), (1, 0, 0), cyc.WHEEL_R * 0.72, 0.03)
        obs.append(mesh_object(V, F, "rim_" + k, rim_m))
    return obs


def yoke_objects(at=cyc.ROADSTER_YOKE, tilt=20.0):
    """A stand-in of the game's yoke (Visuals buildYoke: hex hub 0.3, white grips at x +-0.43, corners at y 0.255 / -0.27)."""
    R = np.array(Matrix.Rotation(math.radians(-tilt), 3, "X"))
    at = np.asarray(at, float)

    def tf(V):
        return V @ R.T + at
    white = material("yoke_white", (236, 236, 238), 0.45, 0.4, cull=False)
    dark = material("yoke_dark", (40, 40, 44), 0.6, 0.3, cull=False)
    chrome = material("yoke_chrome", (196, 199, 204), 0.25, 0.8, metallic=0.6, cull=False)
    obs = []
    V, F = cylinder((0, 0, 0), (0, 0, 1), 0.17, 0.08, 6)
    obs.append(mesh_object(tf(V), F, "yoke_hub", dark))
    for s in (-1, 1):
        V, F = cylinder((s * 0.43, -0.01, 0), (0, 1, 0), 0.065, 0.42, 12)
        obs.append(mesh_object(tf(V), F, "yoke_grip%d" % s, white))
        for (x0, y0), (x1, y1) in (((s * 0.425, 0.18), (s * 0.30, 0.255)), ((s * 0.43, -0.20), (s * 0.31, -0.27))):
            a, b = np.array((x0, y0, 0.0)), np.array((x1, y1, 0.0))
            V, F = cylinder((a + b) / 2, b - a, 0.06, np.linalg.norm(b - a) + 0.1, 12)
            obs.append(mesh_object(tf(V), F, "yoke_corner", white))
        for (x0, y0), (x1, y1) in (((s * 0.11, 0.05), (s * 0.31, 0.16)), ((s * 0.11, -0.06), (s * 0.31, -0.2))):
            a, b = np.array((x0, y0, 0.01)), np.array((x1, y1, 0.01))
            V, F = cylinder((a + b) / 2, b - a, 0.02, np.linalg.norm(b - a), 8)
            obs.append(mesh_object(tf(V), F, "yoke_spoke", chrome))
    return obs


def screen_objects(at, yaw, tilt, width, stalk=None):
    """A stand-in of the game's centre screen (BodyKits.screenFrame + Visuals buildCenterScreen): a piano-black bezel 0.04
    proud all round, the display (its face toward the cabin) dark with a lit frame line, and the stalk if any."""
    h = width * 387 / 800
    Ry = np.array(Matrix.Rotation(math.radians(-yaw), 3, "Y"))
    Rx = np.array(Matrix.Rotation(math.radians(-tilt), 3, "X"))
    # Blender Matrix.Rotation in the game frame: rotate about the game's axes (we apply to game-frame points directly)
    R = Ry @ Rx
    at = np.asarray(at, float)

    def tf(V):
        return V @ R.T + at
    bezel = material("screen_bezel", (14, 14, 16), 0.2, 0.7)
    disp = material("screen_display", (10, 14, 22), 0.15, 0.6, glow=0.0)
    line = material("screen_line", (220, 40, 40), 0.3, 0.3, glow=3.0)
    lit = material("screen_lit", (210, 214, 222), 0.3, 0.3, glow=1.2)
    obs = []
    V, F = cyc.box_mesh((0, 0, -0.028), np.eye(3), ((width + 0.08) / 2, (h + 0.08) / 2, 0.026))
    obs.append(mesh_object(tf(V), F, "screen_bezel", bezel))
    V, F = cyc.box_mesh((0, 0, 0), np.eye(3), (width / 2, h / 2, 0.02))
    obs.append(mesh_object(tf(V), F, "screen_display", disp))
    # a few lit marks on the display (the static picture's red top line, its speed block and bars), 0.005 proud
    for (cx, cy, hx, hy, m) in ((0.0, h / 2 - 0.05, width / 2 - 0.04, 0.008, line),
                                (-width * 0.22, -0.02, width * 0.1, h * 0.11, lit),
                                (width * 0.25, -h * 0.12, width * 0.17, 0.008, line),
                                (width * 0.25, -h * 0.26, width * 0.17, 0.008, line)):
        V, F = cyc.box_mesh((cx, cy, 0.024), np.eye(3), (hx, hy, 0.004))
        obs.append(mesh_object(tf(V), F, "screen_mark", m))
    if stalk is not None:
        a = tf(np.array([[0.0, -h * 0.12, -0.06]]))[0]
        b = np.asarray(stalk, float)
        V, F = cylinder((a + b) / 2, b - a, 0.045, np.linalg.norm(b - a), 12)
        obs.append(mesh_object(V, F, "screen_stalk", material("screen_stalk", (90, 92, 98), 0.4, 0.5)))
    return obs


def dummy_objects(which=("driver", "passenger")):
    m = material("dummy", (226, 120, 60), 0.6, 0.3, cull=False)
    obs = []
    for sx, name in ((-1, "driver"), (1, "passenger")):
        if name not in which:
            continue
        for k, (c, A, h) in cyc.dummy_boxes(sx).items():
            V, F = cyc.box_mesh(c, A, h)
            obs.append(mesh_object(V, F, "dummy_%s_%s" % (name, k), m))
    return obs


# ---------------------------------------------------------------- scene
def setup(sun_dir=(-0.39, 0.92, -0.05), sun_power=4.5, sky_power=0.55):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    for k, v in (("shadow_ray_count", 2), ("shadow_step_count", 10), ("shadow_resolution_scale", 1.0)):
        try:
            setattr(sc.eevee, k, v)
        except (AttributeError, TypeError):
            pass
    try:
        sc.eevee.use_raytracing = False
    except AttributeError:
        pass
    sc.render.film_transparent = False
    sc.render.image_settings.file_format = "PNG"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    w = bpy.data.worlds.new("sky")
    sc.world = w
    nt = w.node_tree
    bg = nt.nodes["Background"]
    out = nt.nodes["World Output"]
    seen = nt.nodes.new("ShaderNodeBackground")
    mix = nt.nodes.new("ShaderNodeMixShader")
    lp = nt.nodes.new("ShaderNodeLightPath")
    bg.inputs["Color"].default_value = (0.78, 0.86, 1.0, 1)
    bg.inputs["Strength"].default_value = sky_power
    seen.inputs["Color"].default_value = (0.42, 0.66, 0.92, 1)
    seen.inputs["Strength"].default_value = 1.0
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(bg.outputs[0], mix.inputs[1])
    nt.links.new(seen.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    L = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    L.data.energy = sun_power
    L.data.color = (1.0, 0.97, 0.90)
    L.data.angle = math.radians(1.0)
    d = Vector(g2b([sun_dir])[0]).normalized()
    L.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24.0
    cam.data.clip_start, cam.data.clip_end = 0.1, 4000.0     # Roblox's near plane: 0.1
    g = bpy.data.meshes.new("ground")
    s = 2000.0
    g.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    go = bpy.data.objects.new("ground", g)
    gm = material("ground", (104, 92, 66), 0.95, 0.05, cull=False)
    g.materials.append(gm)
    sc.collection.objects.link(go)
    # a few far road marks so the road's place and the horizon read in first person
    marks = material("marks", (230, 226, 210), 0.9, 0.1, cull=False)
    for zz in np.arange(-12.0, -400.0, -9.0):
        V, F = cyc.box_mesh((0.0, 0.02, zz), np.eye(3), (0.25, 0.01, 1.8))
        mesh_object(V, F, "mark", marks)
    for xx in (-8.5, 8.5):
        V, F = cyc.box_mesh((xx, 0.02, -200.0), np.eye(3), (0.2, 0.01, 196.0))
        mesh_object(V, F, "edge", marks)
    return cam


def aim(cam, pos, yaw, pitch, fov_v, res=RES, ortho=None):
    """yaw 0 = looking along -Z (the car's forward), + = turned to the right; pitch + = up; degrees."""
    y, p = math.radians(yaw), math.radians(pitch)
    f = np.array((math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p)))
    cam.location = Vector(g2b([pos])[0])
    d = Vector(g2b([f])[0])
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.type = "PERSP"
        cam.data.lens = (cam.data.sensor_height / 2) / math.tan(math.radians(fov_v) / 2)
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100


def look_at(cam, pos, target, fov_v, res=RES):
    pos, target = np.asarray(pos, float), np.asarray(target, float)
    d = target - pos
    yaw = math.degrees(math.atan2(d[0], -d[2]))
    pitch = math.degrees(math.atan2(d[1], math.hypot(d[0], d[2])))
    aim(cam, pos, yaw, pitch, fov_v, res)


def load_car(folder, glass_alpha=1.0, extra_roles=(), cut_above=None, cut_box=None, cut_cabin=None, roof_alpha=None):
    """The car's role meshes from `folder` (+ any extra role OBJs found there); returns {role: object}. cut_above cuts the
    body roles (cutaways), cut_cabin the cabin roles (default: the same). roof_alpha: the GlassRoof's (variant B)."""
    lk = looks(glass_alpha, roof_alpha)
    car = {}
    roles = list(cyc.BODY_ROLES) + ["GlassRoof", "Interior", "CabinTrim"] + list(extra_roles)
    for r in roles:
        p = os.path.join(folder, r + ".obj")
        if not os.path.exists(p):
            continue
        cut = (cut_cabin if cut_cabin is not None else cut_above) if r in ("Interior", "CabinTrim") else cut_above
        ob, nt = obj_object(p, r, (cut, cut_box))
        ob.data.materials.append(material("m_" + r, **lk.get(r, lk["Trim"])))
        ob.visible_shadow = r not in ("Glass", "GlassRoof")
        car[r] = ob
    return car


def shoot(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("[render] wrote", path, flush=True)
