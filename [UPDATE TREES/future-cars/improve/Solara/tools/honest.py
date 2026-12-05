"""Honest renders of an exported Solara: what Roblox will draw.

blender --background --python tools/honest.py -- --set LABEL=DIR [--set LABEL2=DIR2 ...] --out DIR
        [--views front3q,front,side,top,fp,nose,dusk,...] [--sun x,y,z] [--paint r,g,b] [--steer DEG] [--res WxH]

Each set is a folder of the uploader's OBJs (Paint / Trim / Accent / HeadLamp / TailLamp / Glass / Interior). Every mesh is
rebuilt EXACTLY as the file says: one Blender vertex per OBJ vertex (no welding), its own 'vn' as the vertex's normal (custom
normals; no auto-smooth, no modifiers, no bevel shader). Roblox draws the file's normals and nothing else, so a facet exported
with averaged normals shows here as the same soft patch it is in Studio, and a split edge as the same hard line.
Light: one hard sun and a flat sky (no image lighting, no ray-traced reflections), plain paint. The cameras are the Roblox
stills' own (improve\\round13\\stills), fitted from their silhouettes (tools\\fit_camera.py), vertical field of view 70.
Frame: the game's (studs, +Y up, -Z the nose, +X the car's right); Blender's own (z up) only inside g2b.
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
SOLARA = os.path.dirname(HERE)
sys.path.insert(0, SOLARA)

ROLES = ("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior")
PAINT = (176, 148, 104)
RES = (1089, 761)
# the stills' cameras: position, yaw (0 = looking along +Z, 90 = along +X), pitch, vertical field of view
CAMS = {
    "front3q": ((-7.52, 4.88, -8.95), 43.5, -17.0, 70.0),
    "front": ((0.0, 1.65, -13.0), 0.0, -2.4, 70.0),
    "side": ((-13.06, 5.18, 0.92), 93.9, -15.5, 67.0),
    "top": ((0.0, 19.6, -1.0), 0.0, -89.9, 70.0),
    "nose": ((0.38, 2.64, -11.30), 13.95, -21.0, 70.0),
    "fp": ((-1.30, 3.45, 1.05), 180.0, -8.0, 70.0),
    # extra views (no still): the other front three-quarter, a low front three-quarter, a far one (30 studs), a high one
    "front3q_r": ((7.52, 4.88, -8.95), -43.5, -17.0, 70.0),
    "low3q": ((-6.6, 1.9, -12.2), 33.0, -3.0, 70.0),
    "far3q": ((-17.0, 7.5, -24.5), 34.5, -11.5, 40.0),
    "high3q": ((-6.0, 9.5, -12.5), 30.0, -37.0, 70.0),
    "chase": ((0.0, 7.0, 21.0), 180.0, -12.0, 70.0),
    # close looks for checking the work: the front wheel arch and cheek, the windscreen base from above, the nose from low
    "arch": ((-9.5, 2.6, -8.6), 62.0, -10.0, 45.0),
    "cowl": ((-3.2, 8.5, -8.0), 28.0, -52.0, 55.0),
    "under": ((-2.6, 0.9, -12.6), 14.0, 4.0, 50.0),
    "sideflat": ((-40.0, 2.2, -4.0), 90.0, -0.5, 14.0),
    "frontflat": ((0.0, 2.0, -48.0), 0.0, 0.0, 9.5),
    "steer": ((-7.52, 4.88, -8.95), 43.5, -17.0, 70.0),
    "tip": ((-1.6, 2.1, -10.9), 32.0, -18.0, 40.0),
    "corner": ((-5.2, 2.0, -9.2), 62.0, -8.0, 40.0),
}
SUN = (-0.39, 0.92, -0.05)       # toward the sun (the stills: a high sun on the car's left)
SUN_DUSK = (-0.80, 0.16, -0.58)


def g2b(co):
    co = np.asarray(co, float).reshape(-1, 3)
    return np.c_[co[:, 0], -co[:, 2], co[:, 1]]


def read_obj(path):
    V, N, F, c = [], [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            p = [x.split("/") for x in line.split()[1:4]]
            assert all(q[0] == q[2] for q in p), "the uploader's form is f a/a/a"
            F.append([int(q[0]) - 1 for q in p])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(N), np.array(F)


def obj_object(path, name):
    V, N, F = read_obj(path)
    me = bpy.data.meshes.new(name)
    me.from_pydata(g2b(V).tolist(), [], F.tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    nb = g2b(N)
    nb /= np.maximum(np.linalg.norm(nb, axis=1), 1e-12)[:, None]
    # free custom normals, one per vertex, exactly the file's (the tangent-space kind cannot hold a normal far off its face)
    a = me.attributes.new("custom_normal", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", nb.astype("f4").ravel())
    me.update()
    # proof that Blender shades with the file's normals: every face corner's normal against its vertex's 'vn'
    cn = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", cn); cn = cn.reshape(-1, 3)
    lv = np.empty(len(me.loops), "i4"); me.loops.foreach_get("vertex_index", lv)
    dev = np.degrees(np.arccos(np.clip((cn * nb[lv]).sum(1), -1, 1)))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, float(dev.max()), len(F)


def material(name, rgb, rough=0.5, spec=0.5, glow=0.0, alpha=1.0, metallic=0.0):
    m = bpy.data.materials.new(name)
    b = m.node_tree.nodes["Principled BSDF"]
    lin = [(c / 255) ** 2.2 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Specular IOR Level"].default_value = spec
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
        m.use_backface_culling = False
        m.use_transparency_overlap = False
    if glow:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


def looks(paint):
    return {
        "Paint": dict(rgb=paint, rough=0.55, spec=0.35),          # Roblox's SmoothPlastic: a broad soft highlight
        "Trim": dict(rgb=(30, 31, 35), rough=0.6, spec=0.3),
        "Accent": dict(rgb=(255, 128, 24), rough=0.4, glow=6.0),    # Neon
        "HeadLamp": dict(rgb=(236, 243, 255), rough=0.3, glow=7.0),
        "TailLamp": dict(rgb=(200, 16, 24), rough=0.3, glow=5.0),
        "Glass": dict(rgb=(24, 26, 30), rough=0.2, spec=0.6, alpha=0.90),
        "Interior": dict(rgb=(150, 92, 52), rough=0.7, spec=0.2),
    }


def setup(sun_dir, sun_power=5.0, sky_power=0.5, dusk=False):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = 64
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
    if dusk:
        bg.inputs["Color"].default_value = (0.20, 0.16, 0.34, 1); bg.inputs["Strength"].default_value = 0.10
        seen.inputs["Color"].default_value = (0.05, 0.03, 0.11, 1)
    else:
        bg.inputs["Color"].default_value = (0.78, 0.86, 1.0, 1); bg.inputs["Strength"].default_value = sky_power
        seen.inputs["Color"].default_value = (0.36, 0.62, 0.90, 1)
    seen.inputs["Strength"].default_value = 1.0
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs[0])
    nt.links.new(bg.outputs[0], mix.inputs[1])
    nt.links.new(seen.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    L = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    L.data.energy = 0.35 if dusk else sun_power
    L.data.color = (1.0, 0.55, 0.35) if dusk else (1.0, 0.97, 0.90)
    L.data.angle = math.radians(1.0)
    for k, v in (("use_shadow_jitter", True), ("shadow_jitter_overblur", 5.0), ("shadow_maximum_resolution", 0.0005), ("shadow_filter_radius", 1.0)):
        try:
            setattr(L.data, k, v)
        except (AttributeError, TypeError):
            pass
    d = Vector(g2b([sun_dir])[0]).normalized()
    L.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam); sc.camera = cam
    cam.data.sensor_fit = "VERTICAL"
    cam.data.sensor_height = 24.0
    cam.data.clip_start, cam.data.clip_end = 0.05, 4000.0
    g = bpy.data.meshes.new("ground")
    s = 1500.0
    g.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
    go = bpy.data.objects.new("ground", g)
    g.materials.append(material("ground", (86, 74, 50), 0.95, 0.05))
    sc.collection.objects.link(go)
    ng = bpy.data.node_groups.new("comp", "CompositorNodeTree")
    sc.compositing_node_group = ng
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    gl.inputs["Type"].default_value = "Bloom"
    gl.inputs["Threshold"].default_value = 1.6
    gl.inputs["Strength"].default_value = 0.55
    gl.inputs["Size"].default_value = 0.45
    o = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs[0], o.inputs[0])
    return cam


def aim(cam, view, res):
    pos, yaw, pitch, fov = CAMS[view]
    y, p = math.radians(yaw), math.radians(pitch)
    f = np.array((math.cos(p) * math.sin(y), math.sin(p), math.cos(p) * math.cos(y)))
    cam.location = Vector(g2b([pos])[0])
    d = Vector(g2b([f])[0])
    up = "Y"
    cam.rotation_euler = d.to_track_quat("-Z", up).to_euler()
    if view == "top":
        # (straight down: the nose at the bottom of the frame, as the still)
        cam.rotation_euler = (0.0, 0.0, math.pi)
    cam.data.lens = (cam.data.sensor_height / 2) / math.tan(math.radians(fov) / 2)
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100


def wheels(steer_deg):
    import model as M
    k = M.WHEEL_R / 1.3
    out = []
    for z, hw, st in ((M.AXLE_F, M.TYRE_HW[0], steer_deg), (M.AXLE_R, M.TYRE_HW[1], 0.0)):
        r_lip = 1.105 * k
        tyre = M.lathe([(r_lip, -hw), (M.WHEEL_R - 0.07, -hw), (M.WHEEL_R, -hw + 0.09), (M.WHEEL_R, hw - 0.09),
                        (M.WHEEL_R - 0.07, hw), (r_lip, hw), (r_lip, -hw)], 36, [0] * 6, axis="x")
        disc = M.lathe([(0.0, hw - 0.03), (r_lip, hw - 0.03)], 36, [1], axis="x")
        parts = [tyre, disc, M.lathe([(0.0, hw + 0.04), (0.205 * k, hw + 0.04)], 16, [2], axis="x")]
        for a in np.linspace(0, 2 * math.pi, 7)[:-1]:
            bar = M.box_part((hw - 0.04, 0.20, -0.11), (hw + 0.025, 0.97 * k, 0.11), 2)
            c, s = math.cos(a), math.sin(a)
            co = bar.co.copy()
            co[:, 1], co[:, 2] = c * bar.co[:, 1] - s * bar.co[:, 2], s * bar.co[:, 1] + c * bar.co[:, 2]
            parts.append(M.Part(co, bar.tv, bar.mi))
        w = M.join_parts(parts)
        for sx in (1, -1):
            p = w if sx == 1 else w.mirrored()
            a = math.radians(st)          # (both wheels turn the same way about the vertical)
            co = p.co.copy()
            co[:, 0], co[:, 2] = math.cos(a) * p.co[:, 0] + math.sin(a) * p.co[:, 2], -math.sin(a) * p.co[:, 0] + math.cos(a) * p.co[:, 2]
            out.append(M.Part(co + np.array((sx * M.WHEEL_X, M.WHEEL_R, z)), p.tv, p.mi))
    ob = M.to_object(M.join_parts(out), "wheels", 3)
    # (slots set in place: clearing the slots would put every face on the first one)
    for k, m in enumerate((material("tyre", (22, 22, 24), 0.85, 0.2), material("disc", (228, 230, 234), 0.4, 0.5),
                           material("bars", (22, 23, 27), 0.35, 0.5))):
        ob.data.materials[k] = m
    return ob


def yoke():
    import model as M
    ob = M.to_object(M.yoke_standin(), "yoke", 1)
    ob.data.materials.clear(); ob.data.materials.append(material("yoke", (232, 232, 236), 0.4, 0.4))
    return ob


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    def opt(name, default=None):
        return args[args.index(name) + 1] if name in args else default
    # (absolute paths: Blender resolves a relative render path against the drive's root, not the working directory)
    sets = [(a.split("=", 1)[0], os.path.abspath(a.split("=", 1)[1])) for i, a in enumerate(args) if i and args[i - 1] == "--set"]
    out = os.path.abspath(opt("--out"))
    views = opt("--views", "front3q,front,side,top,fp,nose").split(",")
    sun = tuple(float(v) for v in opt("--sun", ",".join(map(str, SUN))).split(","))
    paint = tuple(int(v) for v in opt("--paint", ",".join(map(str, PAINT))).split(","))
    steer = float(opt("--steer", "0"))
    res = tuple(int(v) for v in opt("--res", "%dx%d" % RES).split("x"))
    os.makedirs(out, exist_ok=True)
    for label, folder in sets:
        for dusk in (False, True):
            vs = [v for v in views if (v.endswith("dusk")) == dusk]
            if not vs:
                continue
            bpy.ops.wm.read_factory_settings(use_empty=True)
            import model as M
            M.PLACEHOLDER[:] = []
            cam = setup(SUN_DUSK if dusk else sun, dusk=dusk)
            lk = looks(paint)
            car = {}
            for r in ROLES:
                p = os.path.join(folder, r + ".obj")
                if not os.path.exists(p):
                    continue
                ob, dev, nt = obj_object(p, label + "_" + r)
                ob.data.materials.append(material(label + r, **lk[r]))
                ob.visible_shadow = r != "Glass"
                car[r] = ob
                print("[honest] %s %s: %d triangles, corner normals off the file's by at most %.4f degrees" % (label, r, nt, dev), flush=True)
            wh = wheels(steer)
            yk = yoke()
            for v in vs:
                base = v[:-5] if v.endswith("_dusk") else v
                aim(cam, base, res)
                fp = base == "fp"
                if "Glass" in car:
                    car["Glass"].hide_render = fp          # (the game hides the glass in first person)
                yk.hide_render = not fp
                bpy.context.scene.render.filepath = os.path.join(out, "%s_%s.png" % (label, v))
                bpy.ops.render.render(write_still=True)
                print("[honest] wrote", bpy.context.scene.render.filepath, flush=True)


if __name__ == "__main__":
    main()
