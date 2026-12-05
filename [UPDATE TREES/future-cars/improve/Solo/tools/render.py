"""render: the pictures (after improve\\Solara\\tools\\honest.py): EEVEE, one hard sun and a flat sky, plain materials; the
exported OBJs drawn with THEIR OWN normals (custom normals, no auto-smooth): what Roblox draws. Game frame outside, Blender's
inside (carlib.g2b). Imported by the cars' scripts, never run alone."""
import bpy, math, os
import numpy as np
from mathutils import Vector

import carlib as C

SUN = (-0.39, 0.92, -0.05)


def material(name, rgb, rough=0.5, spec=0.5, glow=0.0, alpha=1.0, metallic=0.0, image=None, cull=True):
    """cull: Roblox draws a MeshPart's faces one-sided (a face seen from behind is not drawn): so do the pictures."""
    m = bpy.data.materials.new(name)
    m.use_backface_culling = cull
    b = m.node_tree.nodes["Principled BSDF"]
    lin = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Specular IOR Level"].default_value = spec
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = glow
    if image is not None:
        nt = m.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image)
        nt.links.new(tex.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = glow or 1.0
        nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
    return m


def looks(paint=(205, 205, 205), accent=(60, 220, 255), interior=(46, 48, 54), trim=(30, 31, 35)):
    return {
        "Paint": dict(rgb=paint, rough=0.55, spec=0.35),
        "Trim": dict(rgb=trim, rough=0.6, spec=0.3),
        "Accent": dict(rgb=accent, rough=0.4, glow=5.0),
        "HeadLamp": dict(rgb=(236, 243, 255), rough=0.3, glow=6.0),
        "TailLamp": dict(rgb=(200, 16, 24), rough=0.3, glow=5.0),
        "Glass": dict(rgb=(24, 26, 30), rough=0.2, spec=0.6, alpha=0.80),
        "Interior": dict(rgb=interior, rough=0.7, spec=0.2),
        "Rim": dict(rgb=(200, 204, 210), rough=0.35, spec=0.5),
        "Tyre": dict(rgb=(26, 26, 25), rough=0.85, spec=0.2),
    }


def setup(sun_dir=SUN, sun_power=5.0, sky_power=0.5, ground=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    C.PLACEHOLDER[:] = []
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 48
    for k, v in (("shadow_ray_count", 3), ("shadow_step_count", 12), ("shadow_resolution_scale", 2.0)):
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
    bg.inputs["Color"].default_value = (0.78, 0.86, 1.0, 1); bg.inputs["Strength"].default_value = sky_power
    seen.inputs["Color"].default_value = (0.36, 0.62, 0.90, 1)
    seen.inputs["Strength"].default_value = 1.0
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(bg.outputs[0], mix.inputs[1])
    nt.links.new(seen.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    L = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    L.data.energy = sun_power
    L.data.color = (1.0, 0.97, 0.90)
    L.data.angle = math.radians(1.0)
    d = Vector(C.g2b([sun_dir])[0]).normalized()
    L.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24.0
    cam.data.clip_start, cam.data.clip_end = 0.03, 4000.0
    if ground:
        g = bpy.data.meshes.new("ground")
        s = 1500.0
        g.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
        go = bpy.data.objects.new("ground", g)
        g.materials.append(material("ground", (86, 74, 50), 0.95, 0.05))
        sc.collection.objects.link(go)
        # a road band under the car's path (the first-person pictures: the lane ahead), lighter grey
        r = bpy.data.meshes.new("road")
        r.from_pydata([(-9, -400, 0.01), (9, -400, 0.01), (9, 60, 0.01), (-9, 60, 0.01)], [], [(0, 1, 2, 3)])
        ro = bpy.data.objects.new("road", r)
        r.materials.append(material("road", (70, 70, 74), 0.9, 0.1))
        sc.collection.objects.link(ro)
        # dashes on the road (scale and motion in the first-person view)
        dm = bpy.data.meshes.new("dash")
        vs, fs = [], []
        for k in range(40):
            y0 = 30 - k * 10.0
            i = len(vs)
            vs += [(-0.15, y0 - 4.0, 0.02), (0.15, y0 - 4.0, 0.02), (0.15, y0, 0.02), (-0.15, y0, 0.02)]
            fs.append((i, i + 1, i + 2, i + 3))
        dm.from_pydata(vs, [], fs)
        do = bpy.data.objects.new("dash", dm)
        dm.materials.append(material("dashpaint", (230, 220, 160), 0.8, 0.1))
        sc.collection.objects.link(do)
    ng = bpy.data.node_groups.new("comp", "CompositorNodeTree")
    sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    gl.inputs["Type"].default_value = "Bloom"
    gl.inputs["Threshold"].default_value = 1.6
    gl.inputs["Strength"].default_value = 0.5
    gl.inputs["Size"].default_value = 0.45
    o = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs[0], o.inputs[0])
    return cam


def obj_object(path, name):
    """One uploaded OBJ as a Blender object, EXACTLY as the file says: one vertex per OBJ vertex, the file's 'vn' as custom
    normals (what Roblox draws)."""
    r = C.read_obj(path)
    me = bpy.data.meshes.new(name)
    me.from_pydata(C.g2b(r["V"]).tolist(), [], r["F"].tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    nb = C.g2b(r["N"])
    nb /= np.maximum(np.linalg.norm(nb, axis=1), 1e-12)[:, None]
    a = me.attributes.new("custom_normal", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", nb.astype("f4").ravel())
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, r


def part_object(part, name, mats):
    """A Part as a flat-shaded object with materials by index (stand-ins: dummy, wheels, yoke, screen)."""
    ob = C.to_object(part, name, nmat=len(mats))
    for k, m in enumerate(mats):
        ob.data.materials[k] = m
    return ob


def load_car(folder, prefix, lk, roles=None, skip=("Rim", "Tyre")):
    """Every role OBJ of a folder (Rim / Tyre left out: the game draws the Roadster's wheel at the row's corners)."""
    car = {}
    for r in roles or C.ROLES_ALL:
        if r in skip:
            continue
        p = os.path.join(folder, r + ".obj")
        if not os.path.exists(p):
            continue
        ob, _ = obj_object(p, prefix + "_" + r)
        ob.data.materials.append(material(prefix + r, **lk[r]))
        ob.visible_shadow = r != "Glass"
        car[r] = ob
    return car


def aim(cam, pos, yaw, pitch, fov, res, ortho=None):
    """yaw 0 = looking along +Z (from the nose toward the tail), 180 = along -Z (forward, the driver's view), 90 = along +X;
    pitch + = up; fov = vertical field in degrees (or the ortho scale)."""
    y, p = math.radians(yaw), math.radians(pitch)
    f = np.array((math.cos(p) * math.sin(y), math.sin(p), math.cos(p) * math.cos(y)))
    cam.location = Vector(C.g2b([pos])[0])
    d = Vector(C.g2b([f])[0])
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    if abs(pitch) > 89.5:
        cam.rotation_euler = (0.0, 0.0, math.pi) if pitch < 0 else (math.pi, 0.0, 0.0)
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.type = "PERSP"
        cam.data.lens = (cam.data.sensor_height / 2) / math.tan(math.radians(fov) / 2)
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100


def look_at(cam, pos, target, fov, res):
    d = np.asarray(target, float) - np.asarray(pos, float)
    yaw = math.degrees(math.atan2(d[0], d[2]))
    pitch = math.degrees(math.atan2(d[1], math.hypot(d[0], d[2])))
    aim(cam, pos, yaw, pitch, fov, res)


def shot(path):
    bpy.context.scene.render.filepath = os.path.abspath(path)
    bpy.ops.render.render(write_still=True)
    C.log("wrote", path)


def wheel_part(at, radius, side, width=1.0):
    """The Roadster's wheel as a plain stand-in (tyre, a pale disc, dark bars) at the row's corner: axle along x."""
    k = radius / 1.3
    hw = width / 2
    r_lip = 1.105 * k
    tyre = C.lathe([(r_lip, -hw), (radius - 0.07, -hw), (radius, -hw + 0.09), (radius, hw - 0.09), (radius - 0.07, hw), (r_lip, hw),
                    (r_lip, -hw)], 36, [0] * 6, axis="x")
    disc = C.lathe([(0.0, side * (hw - 0.03)), (r_lip, side * (hw - 0.03))], 36, [1], axis="x")
    parts = [tyre, disc]
    for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
        bar = C.box_part((side * hw - 0.04, 0.20, -0.11), (side * hw + 0.025, 0.97 * k, 0.11), 2)
        c, s = math.cos(a), math.sin(a)
        co = bar.co.copy()
        co[:, 1], co[:, 2] = c * bar.co[:, 1] - s * bar.co[:, 2], s * bar.co[:, 1] + c * bar.co[:, 2]
        parts.append(C.Part(co, bar.tv, bar.mi))
    w = C.join_parts(parts)
    return w.moved(at)


def wheels_object(wheels, name="wheels"):
    parts = [wheel_part(np.array(w["at"]), w["radius"], -1 if w["at"][0] < 0 else 1) for w in wheels]
    return part_object(C.join_parts(parts), name, [material("tyre", (22, 22, 24), 0.85, 0.2, cull=False), material("disc", (228, 230, 234), 0.4, 0.5, cull=False),
                                                   material("bars", (22, 23, 27), 0.35, 0.5, cull=False)])


def yoke_object(at, tilt=20.0, name="yoke"):
    return part_object(C.yoke_part(at, tilt), name, [material("yoke_hub", (36, 34, 34), 0.6, 0.3, cull=False), material("yoke_grip", (236, 236, 238), 0.45, 0.4, cull=False),
                                                     material("yoke_chrome", (196, 199, 204), 0.25, 0.6, metallic=0.8, cull=False)])


def screen_object(at, yaw, tilt, width, stalk=None, image=None, name="screen"):
    p = C.screen_part(at, yaw, tilt, width, stalk)[0]
    disp = material("screen_disp", (10, 12, 16), 0.2, 0.5, glow=0.6) if image is None else material("screen_disp", (255, 255, 255), 0.3, 0.3, glow=0.9, image=image)
    ob = part_object(p, name, [material("bezel", (14, 14, 16), 0.15, 0.6, cull=False), disp, material("stalk", (60, 62, 68), 0.3, 0.5, metallic=0.7, cull=False)])
    if image is not None:
        # UVs: the display's back face (+Z of the screen frame, toward the cabin) gets the picture
        c, R, size = C.screen_frame(at, yaw, tilt, width)
        me = ob.data
        uv = me.uv_layers.new(name="uv")
        co = C.b2g(np.array([v.co for v in me.vertices]))
        for poly in me.polygons:
            for li in poly.loop_indices:
                q = (co[me.loops[li].vertex_index] - c) @ R
                uv.data[li].uv = (0.5 + q[0] / size[0], 0.5 + q[1] / size[1])
    return ob


def dummy_object(arms_to=None, name="dummy"):
    return part_object(C.dummy_part(arms_to), name, [material("dummy", (226, 120, 40), 0.7, 0.2, alpha=0.75, cull=False)])
