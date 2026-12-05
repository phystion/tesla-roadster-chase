# build/tools/wheel_model.py: the Roadster's wheel, modelled in Blender from the user's two references
# (assets/references/roadster-wheels/). Run it in the connected Blender:
#   exec(compile(open(r"...\build\tools\wheel_model.py").read(), "wheel_model.py", "exec"))
#   build_wheel()            -> the collection "RoadsterWheel" (replaces itself), counts per mesh
#   export_wheel()           -> assets/wheels/<Mesh>.obj + wheel_manifest.json (Roblox wheel frame)
#
# Units: 1 Blender unit = 1 stud. Blender frame: X = the axle, +X = the OUTER face; seen from outside
# Y is right and Z is up. An angle `a` runs CLOCKWISE from up, seen from outside. Roblox frame =
# (x, z, -y): the MeshPart's +X is the wheel's outer face, on left wheels Visuals turns it 180 degrees
# about Y (a rotation, not a mirror: the references show the same handedness on both sides of the car).
#
# What the references show (rectified and unwrapped: six bars at 60 degrees, not five, not pairs):
#   * a low-profile dark tyre, lettering on a flat sidewall band (texture, build/tools/wheel_tyre_texture.py)
#   * a thin dark lip, then a white disc: a bright flat outer ring and a dished, greyer inner panel
#   * six wide gloss black bars, near-parallel sides, thin light chamfers along both sides, a light
#     sloped chamfer where each bar's end runs down under the lip, all meeting in a faceted star at the hub
#   * each 60 degree window between two bars holds a white triangular panel whose point stops short of
#     the hub: dark slits between the panel and the bars, wider on the bar's clockwise side, with warm
#     gold brake hardware glinting in them near the hub
#   * a dark round cap with a small emblem (a neutral chevron here: no real brand's mark)
#
# One mesh per thing the shop can paint (CosmeticFxController roles, by part name):
#   WheelTyre   -> Tyre      never repainted. Its colour is the part's Color (Visuals: COLORS.Tyre), white vertices,
#                            because vertex colours also multiply the overlay image (the lettering)
#   WheelLip    -> RimEdge   RimLip
#   WheelDisc   -> RimDisc   RimFace: panels, chamfers, emblem, and what shows through the slits: the dark cone and
#                            the gold glints (in the rim's colour too: a black rim has no gold in it)
#   WheelSpokes -> StarSpoke RimSpoke: the six bars and the star
#   WheelHub    -> HubCap    RimHub
# Vertex colours multiply the part's Color, so a shade baked here (the greyer inner panel) works on every rim.
#
# Budget: the old wheel of parts measured 409 triangles (20 clones on a test client,
# GetTriangleCompositionAsync); this one stays near that.
import bpy, json, math, os
from mathutils import Vector

ROOT = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape"
OUT = os.path.join(ROOT, "assets", "wheels")
COLLECTION = "RoadsterWheel"

SEG = 30  # round silhouettes: divisible by 6 (vertices line up with the bars); a Roblox cylinder has about 22 sides

R = 1.30  # tyre radius (RoadsterGeometry RW)
W = 0.90  # design width = the front tyre (TW); Visuals stretches the tyre to TWR at the rear

# X levels, measured from the wheel's centre plane on a 0.9 wide tyre
X_CREST = 0.450  # the tyre's outermost plane
X_LIP_OUT, R_LIP_OUT = 0.432, 1.105
X_LIP_IN, R_LIP_IN = 0.365, 1.035
X_BAR = 0.415  # bar tops
X_CROWN = 0.012  # bars rise this much along their centre line
X_RING_OUT = 0.355  # the bright outer ring, at the lip
X_RING_IN = 0.347  # at its inner edge
X_TIP = 0.300  # the dish's deepest point: the panels' tips
X_FRAME_LOW = 0.318  # the chamfers' lower edge
X_HUB = 0.442  # cap top
X_SHARD = 0.285  # the gold glints, behind the panels

# Radii
R_RING_OUT = 1.05  # the disc runs under the lip
R_RING_IN = 0.885  # the bright ring ends, the dish starts
R_BAR_END = 0.97  # the black top stops, the end chamfer starts
HI, HO = 0.093, 0.109  # black top half width: at the hub, at the bar's end
FW = 0.030  # chamfer width, seen from the front
K = (HO - HI) / (R_BAR_END - 0.2)
PANEL_TIP = 0.46  # how close the panel's point comes to the hub
PANEL_SHIFT = 3.0  # degrees: its point leans to the next bar, so the slit on a bar's clockwise side is the wide one
SLIT_END_A = 0.78  # the wide slit closes at this radius
SLIT_END_B = 0.62  # the narrow one here
UNDER = 0.012  # the panel runs this far under the chamfer

R_HUB_RING = 0.17
R_CAP_SKIRT, R_CAP = 0.205, 0.122

# Colours, sRGB 0..1
WHITE = (1.0, 1.0, 1.0)
DARK = (11 / 255, 11 / 255, 12 / 255)  # the cone behind the disc
GOLD = (205 / 255, 158 / 255, 100 / 255)
BRONZE = (58 / 255, 38 / 255, 22 / 255)
# The overlay image's rows (wheel_tyre_texture.py, 128 rows, v down; it wraps, so its first and
# last rows are clear)
V_CLEAR = 1.5 / 128  # the shoulder and the lid
V_SIDE_OUT, V_SIDE_IN = 2 / 128, 62 / 128  # the sidewall band
V_TREAD_IN, V_TREAD_OUT = 66 / 128, 126 / 128  # the tread
NO_UV = (0.5, V_CLEAR)


def grey(v):
    return (v, v, v)


def pt(x, r, a):
    return Vector((x, r * math.sin(a), r * math.cos(a)))


def sp(x, r, t, a):
    """A point on the spoke at angle a: r along it, t to its clockwise side."""
    s, c = math.sin(a), math.cos(a)
    return Vector((x, r * s + t * c, r * c - t * s))


def t_edge(r):
    return HI + K * (r - 0.2)


def t_frame(r):
    return t_edge(r) + FW


def corner_rho(base):
    """Where a line t = base + K * (r - 0.2) meets the bisector between two bars."""
    return (base - 0.2 * K) / (0.5 - K * math.cos(math.radians(30)))


def dish_x(r):
    """The dished panel's depth at radius r."""
    return X_TIP + (r - PANEL_TIP) / (R_RING_IN - PANEL_TIP) * (X_RING_IN - X_TIP)


class Piece:
    def __init__(self, name):
        self.name = name
        self.co = []
        self.faces = []  # (indices, smooth, colours per corner, uvs per corner or None)

    def v(self, co):
        self.co.append(Vector(co))
        return len(self.co) - 1

    def face(self, idx, facing, col, smooth=False, uv=None):
        """Winding by `facing`: the polygon's normal must point to that side."""
        n = Vector((0, 0, 0))
        for i in range(len(idx)):
            p, q = self.co[idx[i]], self.co[idx[(i + 1) % len(idx)]]
            n += p.cross(q)
        cols = list(col) if isinstance(col, list) else [col] * len(idx)
        uvs = list(uv) if uv else None
        if n.dot(Vector(facing)) < 0:
            idx = list(reversed(idx))
            cols.reverse()
            if uvs:
                uvs.reverse()
        self.faces.append((list(idx), smooth, cols, uvs))

    def flat(self, cos, facing, col, uv=None):
        self.face([self.v(c) for c in cos], facing, col, False, uv)

    def tris(self):
        return sum(len(f[0]) - 2 for f in self.faces)


def lathe_band(pc, a_ring, b_ring, x_axis_facing, seg, cols, smooth=True, uv=None):
    """Quads between two rings of vertex ids; facing is worked out per quad from x_axis_facing(a)."""
    for i in range(seg):
        j = (i + 1) % seg
        a = 2 * math.pi * (i + 0.5) / seg
        idx = [a_ring[i], a_ring[j], b_ring[j], b_ring[i]]
        col = [cols[0](i), cols[0](j), cols[1](j), cols[1](i)]
        pc.face(idx, x_axis_facing(a), col, smooth, uv(i) if uv else None)


def ring(pc, x, r, seg, phase=0.0):
    return [pc.v(pt(x, r, 2 * math.pi * i / seg + phase)) for i in range(seg)]


def facing_lathe(nx, nr):
    def f(a):
        return Vector((nx, nr * math.sin(a), nr * math.cos(a)))
    return f


def constant(c):
    return lambda i: c


# UV layout of the tyre texture (wheel_tyre_texture.py): U runs half way round and repeats, so the
# lettering shows twice, on opposite sides; V (image space, down): top half = the sidewall band,
# bottom half = the tread.
def band_uv(seg, v0, v1):
    half = seg // 2

    def uv(i):
        k = i % half
        u0, u1 = k / half, (k + 1) / half
        return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    return uv


def make_tyre():
    pc = Piece("WheelTyre")
    # bead (on the lip) -> flat lettering band -> shoulder -> tread, straight to the back
    b = ring(pc, 0.440, 1.098, SEG)
    c = ring(pc, X_CREST, 1.235, SEG)
    d = ring(pc, 0.388, R, SEG)
    e = ring(pc, -X_CREST, R, SEG)
    tyre = constant(WHITE)
    lathe_band(pc, b, c, facing_lathe(1, 0.05), SEG, (tyre, tyre), uv=band_uv(SEG, V_SIDE_IN, V_SIDE_OUT))
    lathe_band(pc, c, d, facing_lathe(1, 1), SEG, (tyre, tyre), uv=band_uv(SEG, V_CLEAR, V_CLEAR))
    lathe_band(pc, d, e, facing_lathe(0, 1), SEG, (tyre, tyre), uv=band_uv(SEG, V_TREAD_OUT, V_TREAD_IN))
    # the back: one flat lid, hardly ever seen
    lid = [pc.v(pt(-X_CREST, R, 2 * math.pi * i / SEG)) for i in range(SEG)]
    pc.face(lid, (-1, 0, 0), WHITE, False, [NO_UV] * SEG)
    return pc


def make_lip():
    pc = Piece("WheelLip")
    a = ring(pc, X_LIP_IN, R_LIP_IN, SEG)
    b = ring(pc, X_LIP_OUT, R_LIP_OUT, SEG)
    lathe_band(pc, a, b, facing_lathe(1, -0.8), SEG, (constant(grey(0.72)), constant(WHITE)))
    return pc


def make_disc():
    pc = Piece("WheelDisc")
    fwd = (1, 0, 0)
    for k in range(6):
        th = math.radians(60 * k)
        tn = math.radians(60 * (k + 1))
        # --- one window: bar A (th) on its anticlockwise side, bar B (tn) on its clockwise side

        def arc(x, r):
            a0 = math.asin((t_frame(r) - UNDER) / r)
            return [pt(x, r, th + a) for a in (a0, math.radians(22.5), math.radians(37.5), math.radians(60) - a0)]

        out, inn = arc(X_RING_OUT, R_RING_OUT), arc(X_RING_IN, R_RING_IN)
        # the bright outer ring
        for i in range(3):
            pc.flat([out[i], out[i + 1], inn[i + 1], inn[i]], fwd, WHITE)
        # the dished panel, smooth: its point, the two slit ends, the ring's edge (the same points,
        # a shade darker: the line between them is the step the references show)
        tip = pt(X_TIP, PANEL_TIP, th + math.radians(30 + PANEL_SHIFT))
        ta = sp(dish_x(SLIT_END_A), SLIT_END_A, t_frame(SLIT_END_A) - UNDER, th)
        tb = sp(dish_x(SLIT_END_B), SLIT_END_B, -(t_frame(SLIT_END_B) - UNDER), tn)
        loop = [pc.v(tip), pc.v(ta)] + [pc.v(p) for p in inn] + [pc.v(tb)]
        cols = [grey(0.66), grey(0.76)] + [grey(0.84)] * 4 + [grey(0.72)]
        for i in range(1, len(loop) - 1):
            pc.face([loop[0], loop[i], loop[i + 1]], fwd, [cols[0], cols[i], cols[i + 1]], True)
        # --- the chamfers along bar A: a thin bright edge at the top, dark down the side (the 3/4
        # reference), running on under the lip
        ci = corner_rho(HI)  # top edges meet here, on the window's centre line
        co = corner_rho(HI + FW)  # lower edges
        for s, ang in ((1, th + math.radians(30)), (-1, th - math.radians(30))):
            top_in = pt(X_BAR, ci, ang)
            low_in = pt(X_FRAME_LOW, co, ang)
            top_end = sp(X_BAR, R_BAR_END, s * t_edge(R_BAR_END), th)
            low_end = sp(X_RING_OUT - 0.005, 1.055, s * t_frame(R_BAR_END), th)
            pc.flat([top_in, top_end, low_end, low_in], fwd, [grey(1.0), grey(0.92), grey(0.5), grey(0.55)])
        # the end chamfer: down under the lip
        ea, eb = sp(X_BAR, R_BAR_END, -t_edge(R_BAR_END), th), sp(X_BAR, R_BAR_END, t_edge(R_BAR_END), th)
        ra, rb = sp(X_RING_OUT - 0.005, 1.055, -t_frame(R_BAR_END), th), sp(X_RING_OUT - 0.005, 1.055, t_frame(R_BAR_END), th)
        pc.flat([ea, eb, rb, ra], fwd, [grey(0.86), grey(0.86), grey(0.6), grey(0.6)])
    # a gloss streak along each bar: a thin sliver just over it (the references' bars aren't one flat
    # black), in the rim's colour, dim, brightest near the hub and gone before the rim
    for k in range(6):
        th = math.radians(60 * k)
        x0 = X_BAR + X_CROWN * 0.58 + 0.003
        x1 = X_BAR + X_CROWN * 0.32 + 0.003
        pc.flat([sp(x0, 0.30, t_edge(0.30) * 0.42, th), sp(x1, 0.30, t_edge(0.30) * 0.68, th),
                 sp(x1, 0.86, t_edge(0.86) * 0.68, th), sp(x0, 0.86, t_edge(0.86) * 0.42, th)], fwd,
                [grey(0.3), grey(0.3), grey(0.03), grey(0.03)])
    # the dark cone behind the slits: every ray through a slit lands on it (hexagonal: six triangles)
    apex = pc.v((0.15, 0, 0))
    rim = [pc.v(pt(X_RING_OUT - 0.02, 1.2, math.radians(30 + 60 * i))) for i in range(6)]
    for i in range(6):
        am = math.radians(60 + 60 * i)
        pc.face([apex, rim[i], rim[(i + 1) % 6]], (1, -0.2 * math.sin(am), -0.2 * math.cos(am)), DARK)
    # gold glints: a thin shard lying in each slit near the hub (brake hardware behind), brightest at
    # its inner end, each a little different; the wide slit (a bar's clockwise side) gets the long one
    bright = (1.0, 0.7, 0.9, 0.62, 1.0, 0.78)
    for k in range(6):
        th = math.radians(60 * k)
        tn = math.radians(60 * (k + 1))
        g = tuple(GOLD[c_] * bright[k] for c_ in range(3))
        g2 = tuple(GOLD[c_] * bright[(k + 3) % 6] * 0.8 for c_ in range(3))
        # along bar A's clockwise side
        pc.flat([sp(X_SHARD, 0.36, t_frame(0.36) + 0.010, th), sp(X_SHARD, 0.36, t_frame(0.36) + 0.044, th),
                 sp(X_SHARD, 0.60, t_frame(0.60) + 0.008, th)], fwd, [g, g, BRONZE])
        # along bar B's anticlockwise side
        pc.flat([sp(X_SHARD, 0.34, -(t_frame(0.34) + 0.006), tn), sp(X_SHARD, 0.34, -(t_frame(0.34) + 0.026), tn),
                 sp(X_SHARD, 0.48, -(t_frame(0.48) + 0.004), tn)], fwd, [g2, g2, BRONZE])
    # the emblem on the cap: a neutral chevron, dimmed so it sits low-key like the reference
    y, z, e = 0.052, 0.03, 0.03
    x = X_HUB + 0.003
    col = grey(0.3)
    v = lambda a, b: Vector((x, a, b))
    pc.flat([v(-y, z - 0.05), v(0, z), v(0, z - e), v(-y, z - 0.05 - e)], fwd, col)
    pc.flat([v(y, z - 0.05), v(y, z - 0.05 - e), v(0, z - e), v(0, z)], fwd, col)
    return pc


def make_spokes():
    pc = Piece("WheelSpokes")
    fwd = (1, 0, 0)
    ci = corner_rho(HI)
    hub_x = X_BAR + 0.03
    for k in range(6):
        th = math.radians(60 * k)
        # the crown line and the two top edges; each half its own shade (a gloss bar never reads as one flat tone)
        c_in = pt(X_BAR + X_CROWN, ci * math.cos(math.radians(30)), th)
        c_end = pt(X_BAR + X_CROWN, R_BAR_END, th)
        a_in = pt(X_BAR, ci, th - math.radians(30))
        b_in = pt(X_BAR, ci, th + math.radians(30))
        a_end = sp(X_BAR, R_BAR_END, -t_edge(R_BAR_END), th)
        b_end = sp(X_BAR, R_BAR_END, t_edge(R_BAR_END), th)
        hub = pt(hub_x, R_HUB_RING, th)
        next_hub = pt(hub_x, R_HUB_RING, th + math.radians(60))
        pc.flat([a_in, c_in, c_end, a_end], fwd, [grey(0.7), WHITE, WHITE, grey(0.7)])
        pc.flat([c_in, b_in, b_end, c_end], fwd, [grey(0.8), grey(0.42), grey(0.42), grey(0.8)])
        # the star at the hub: the bar's root rises to the hub ring, and a facet between each two bars
        pc.flat([a_in, hub, c_in], fwd, [grey(0.6), grey(0.9), WHITE])
        pc.flat([c_in, hub, b_in], fwd, [grey(0.8), grey(0.5), grey(0.42)])
        pc.flat([b_in, next_hub, hub], fwd, [grey(0.9), grey(0.5), grey(0.5)])
    return pc


def make_hub():
    pc = Piece("WheelHub")
    n = 12
    skirt = ring(pc, X_BAR + 0.018, R_CAP_SKIRT, n)
    edge = ring(pc, X_HUB, R_CAP, n)
    lathe_band(pc, skirt, edge, facing_lathe(1, 0.6), n, (constant(grey(0.7)), constant(WHITE)))
    lid = [pc.v(pt(X_HUB, R_CAP, 2 * math.pi * i / n)) for i in range(n)]
    pc.face(lid, (1, 0, 0), grey(0.8))
    return pc


# Blender side --------------------------------------------------------------------------------

PREVIEW = {  # colour, metallic, roughness (a Blender look only; Roblox materials are set in Visuals)
    "WheelTyre": ((0.008, 0.008, 0.009), 0.0, 0.85),  # COLORS.Tyre, linear
    "WheelLip": ((0.036, 0.036, 0.04), 0.5, 0.35),
    "WheelDisc": ((0.8, 0.81, 0.83), 0.0, 0.45),
    "WheelSpokes": ((0.012, 0.012, 0.014), 0.2, 0.08),
    "WheelHub": ((0.02, 0.02, 0.022), 0.2, 0.2),
}


def preview_material(name):
    full = "RW_" + name
    m = bpy.data.materials.get(full) or bpy.data.materials.new(full)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    mul = nt.nodes.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    col, metal, rough = PREVIEW[name]
    mul.inputs[1].default_value = (col[0], col[1], col[2], 1)
    nt.links.new(attr.outputs[0], mul.inputs[2])
    tex_path = os.path.join(OUT, "tyre_lettering.png")
    if name == "WheelTyre" and os.path.exists(tex_path):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(tex_path, check_existing=True)
        tex.image.reload()
        over = nt.nodes.new("ShaderNodeMixRGB")
        nt.links.new(tex.outputs["Alpha"], over.inputs[0])
        nt.links.new(mul.outputs[0], over.inputs[1])
        nt.links.new(tex.outputs["Color"], over.inputs[2])
        nt.links.new(over.outputs[0], bs.inputs["Base Color"])
    else:
        nt.links.new(mul.outputs[0], bs.inputs["Base Color"])
    bs.inputs["Metallic"].default_value = metal
    bs.inputs["Roughness"].default_value = rough
    nt.links.new(bs.outputs[0], out.inputs["Surface"])
    return m


def to_object(pc, col):
    me = bpy.data.meshes.new(pc.name)
    me.from_pydata([tuple(c) for c in pc.co], [], [f[0] for f in pc.faces])
    me.update()
    colors = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    uvs = me.uv_layers.new(name="UVMap")
    for pi, poly in enumerate(me.polygons):
        f = pc.faces[pi]
        poly.use_smooth = f[1]
        for k in range(poly.loop_total):
            c = f[2][k]
            colors.data[poly.loop_start + k].color_srgb = (c[0], c[1], c[2], 1.0)
            if f[3]:
                uvs.uv[poly.loop_start + k].vector = (f[3][k][0], 1 - f[3][k][1])  # Blender's v is up
    me.materials.append(preview_material(pc.name))
    ob = bpy.data.objects.new(pc.name, me)
    col.objects.link(ob)
    return ob


def build_wheel():
    col = bpy.data.collections.get(COLLECTION)
    if col is None:
        col = bpy.data.collections.new(COLLECTION)
        bpy.context.scene.collection.children.link(col)
    for ob in list(col.objects):
        me = ob.data
        bpy.data.objects.remove(ob)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    counts = {}
    for maker in (make_tyre, make_lip, make_disc, make_spokes, make_hub):
        pc = maker()
        to_object(pc, col)
        counts[pc.name] = pc.tris()
    counts["total"] = sum(counts.values())
    return counts


def BR(v):
    """Blender wheel frame -> Roblox wheel frame."""
    return (v[0], v[2], -v[1])


def export_wheel():
    os.makedirs(OUT, exist_ok=True)
    col = bpy.data.collections[COLLECTION]
    manifest = {}
    for ob in col.objects:
        me = ob.data
        me.calc_loop_triangles()
        cn = me.corner_normals
        colors = me.color_attributes["Col"]
        uvs = me.uv_layers["UVMap"]
        tris = []
        for lt in me.loop_triangles:
            corners = []
            for li in lt.loops:
                vi = me.loops[li].vertex_index
                p = BR(me.vertices[vi].co)
                n = BR(cn[li].vector)
                c = colors.data[li].color_srgb
                uv = uvs.uv[li].vector
                corners.append((p, n, (c[0], c[1], c[2]), (uv[0], 1 - uv[1])))  # image space: v down
            tris.append(corners)
        mn = [min(c[0][i] for t in tris for c in t) for i in range(3)]
        mx = [max(c[0][i] for t in tris for c in t) for i in range(3)]
        centre = [(mn[i] + mx[i]) / 2 for i in range(3)]
        size = [mx[i] - mn[i] for i in range(3)]
        verts, index, faces = [], {}, []
        for t in tris:
            f = []
            for p, n, c, uv in t:
                q = [p[i] - centre[i] for i in range(3)]
                key = (round(q[0], 5), round(q[1], 5), round(q[2], 5), round(n[0], 4), round(n[1], 4), round(n[2], 4),
                       round(c[0], 4), round(c[1], 4), round(c[2], 4), round(uv[0], 4), round(uv[1], 4))
                i = index.get(key)
                if i is None:
                    i = len(verts)
                    index[key] = i
                    verts.append(key)
                f.append(i + 1)
            faces.append(f)
        lines = ["# NC wheel mesh %s (build/tools/wheel_model.py)" % ob.name,
                 "# center %.6f %.6f %.6f" % tuple(centre),
                 "# size %.6f %.6f %.6f" % tuple(size),
                 "# tris %d verts %d" % (len(faces), len(verts))]
        for k in verts:
            lines.append("v %.5f %.5f %.5f %.4f %.4f %.4f" % (k[0], k[1], k[2], k[6], k[7], k[8]))
        for k in verts:
            lines.append("vn %.4f %.4f %.4f" % (k[3], k[4], k[5]))
        for k in verts:
            lines.append("vt %.4f %.4f" % (k[9], k[10]))
        for f in faces:
            lines.append("f %d/%d/%d %d/%d/%d %d/%d/%d" % (f[0], f[0], f[0], f[1], f[1], f[1], f[2], f[2], f[2]))
        with open(os.path.join(OUT, ob.name + ".obj"), "w", encoding="ascii", newline="\n") as fh:
            fh.write("\n".join(lines) + "\n")
        manifest[ob.name] = {"center": centre, "size": size, "tris": len(faces), "verts": len(verts)}
    with open(os.path.join(OUT, "wheel_manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=1)
    return manifest
