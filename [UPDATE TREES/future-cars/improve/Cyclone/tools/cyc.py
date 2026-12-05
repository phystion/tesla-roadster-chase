"""Shared helpers for the Cyclone cabin job (run inside Blender: needs mathutils).

Frame everywhere: the game's (studs, wheels on y = 0, +Y up, -Z = the nose, +X = the car's right).
The uploaded meshes are read exactly as the uploader wrote them (one vertex per 'v', the '# center' added back).
"""
import math
import os

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
CAR = os.path.dirname(HERE)                                   # ...\improve\Cyclone
IMPROVE = os.path.dirname(CAR)
FUTURE = os.path.dirname(IMPROVE)
UPLOAD = os.path.join(FUTURE, "upload", "Cyclone")
EXPORT = os.path.join(CAR, "export")
RENDERS = os.path.join(CAR, "renders")

BODY_ROLES = ("Paint", "Trim", "Glass", "HeadLamp", "TailLamp")
WHEEL_ROLES = ("Rim", "Tyre")
ALL_ROLES = BODY_ROLES + WHEEL_ROLES

# ---------------------------------------------------------------- the game's fixed facts (BRIEF_COMMON SEATS, BodyKits)
SEAT_X = 1.30                    # driver -1.30, passenger +1.30
HIP_Z = 0.60                     # the hips' z (VehicleService SEATS: chassis z 0.6)
CUSHION_Y = 0.88                 # the cushion's top under the hips
HEAD_TOP = 3.83                  # a seated avatar's head top (MaxHead 1.98 over a chassis riding 1.85)
FLOOR_Y = 0.75
RECLINE = math.radians(18.0)     # VehicleService / DriverPose recline
HIP = np.array((1.10, 0.62))     # (y, z) of the hip joint (as Solara's model.py)
TORSO_U = np.array((0.0, math.cos(RECLINE), math.sin(RECLINE)))
TORSO_B = np.array((0.0, -math.sin(RECLINE), math.cos(RECLINE)))

# the row as it stands (systems3\stage\src\Shared\BodyKits.lua)
ROW_EYE_NOW = np.array((0.0, 3.02, -5.47))
ROW_EYE_FIRST = np.array((-0.26, 3.45, 0.32))      # the 11-21 cabin eye the user saw clip ("the top covers all view")
WHEELS = {"FL": (-2.8945, 1.0482, -4.4933), "FR": (2.973, 1.0482, -4.51),
          "RL": (-3.0631, 1.0482, 4.4652), "RR": (3.086, 1.0482, 4.5454)}
WHEEL_R = 1.0482
ROADSTER_YOKE = np.array((-1.30, 2.60, -0.36))

# the game's first-person camera
FP_FOV_V = 70.0
FP_PITCH = -5.0


def read_obj(path):
    """(V absolute, N, F, colours, header center, header size, raw text lines) of an uploader-form OBJ."""
    V, N, F, C = [], [], [], []
    centre, size = np.zeros(3), np.zeros(3)
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                s = line.split()
                V.append([float(x) for x in s[1:4]])
                C.append([float(x) for x in s[4:7]] if len(s) >= 7 else [1.0, 1.0, 1.0])
            elif line.startswith("vn "):
                N.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                F.append([int(q.split("/")[0]) - 1 for q in line.split()[1:4]])
            elif line.startswith("# center"):
                centre = np.array([float(x) for x in line.split()[2:5]])
            elif line.startswith("# size"):
                size = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + centre, np.array(N), np.array(F, int), np.array(C), centre, size


def load_roles(folder=UPLOAD, roles=ALL_ROLES):
    out = {}
    for r in roles:
        p = os.path.join(folder, r + ".obj")
        if os.path.exists(p):
            out[r] = read_obj(p)
    return out


def bvh_of(meshes):
    """One BVH over several (V, F) pairs."""
    verts, polys, off = [], [], 0
    for V, F in meshes:
        verts.extend(V.tolist())
        polys.extend((F + off).tolist())
        off += len(V)
    return BVHTree.FromPolygons(verts, polys, all_triangles=True, epsilon=0.0)


def role_bvhs(roles):
    return {r: bvh_of([(m[0], m[2])]) for r, m in roles.items()}


def first_hit(bvhs, origin, direction, dist=100.0, skip=()):
    """The nearest hit over several role BVHs: (distance, role, point, normal) or None."""
    best = None
    o, d = Vector(origin), Vector(direction).normalized()
    for r, t in bvhs.items():
        if r in skip:
            continue
        h = t.ray_cast(o, d, dist)
        if h[0] is not None and (best is None or h[3] < best[0]):
            best = (h[3], r, np.array(h[0]), np.array(h[1]))
    return best


def all_hits(bvh, origin, direction, dist=100.0):
    """Every crossing of one BVH along a ray (points and distances), stepping past each hit."""
    o, d = Vector(origin), Vector(direction).normalized()
    out, travelled = [], 0.0
    while travelled < dist:
        h = bvh.ray_cast(o, d, dist - travelled)
        if h[0] is None:
            break
        travelled += h[3]
        out.append((travelled, np.array(h[0]), np.array(h[1])))
        o = h[0] + d * 1e-4
        travelled += 1e-4
    return out


def components(F, nverts):
    """Connected components of a triangle list by shared vertex POSITION index (the uploader splits vertices by normal,
    so islands are found over welded positions by the caller)."""
    parent = list(range(nverts))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for a, b, c in F:
        for x, y in ((a, b), (b, c)):
            rx, ry = find(x), find(y)
            if rx != ry:
                parent[rx] = ry
    lab = np.array([find(i) for i in range(nverts)])
    return lab


def weld_ids(V, tol=1e-4):
    """Map each vertex to a welded position id."""
    key = np.round(V / tol).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    return inv.ravel()


def islands(V, F):
    """Triangle islands over welded positions: a list of triangle index arrays."""
    w = weld_ids(V)
    Fw = w[F]
    lab = components(Fw, int(w.max()) + 1)
    tl = lab[Fw[:, 0]]
    return [np.nonzero(tl == u)[0] for u in np.unique(tl)]


def tri_normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    a = np.linalg.norm(n, axis=1)
    return n / np.maximum(a, 1e-12)[:, None], a / 2


# ---------------------------------------------------------------- the seated dummy (as Solara's model.py, the game's seats)
def dummy_boxes(sx, yoke_hub=ROADSTER_YOKE):
    """{name: (centre, axes rows x y z, half sizes)} of the seated dummy at x = sx * SEAT_X."""
    x = sx * SEAT_X
    I = np.eye(3)
    hip = np.array((x, HIP[0], HIP[1]))
    T = np.array(((1.0, 0, 0), TORSO_U, TORSO_B))
    shin = np.array((0.0, -0.53, -0.85)) / np.linalg.norm((0.0, -0.53, -0.85))
    S = np.array(((1.0, 0, 0), shin, np.cross((1.0, 0, 0), shin)))
    boxes = {
        "pelvis": ((x, 1.12, 0.62), I, (0.95, 0.26, 0.50)),
        "thighs": ((x, 1.22, -0.30), I, (0.90, 0.24, 0.85)),
        "shins": ((x, 1.06, -1.48), S, (0.88, 0.36, 0.20)),
        "feet": ((x, 0.90, -1.95), I, (0.88, 0.13, 0.26)),
        "torso": (hip + TORSO_U * 0.95, T, (1.0, 0.95, 0.45)),
        "head": ((x, HEAD_TOP - 0.55, 1.12), I, (0.55, 0.55, 0.55)),
    }
    if sx < 0 and yoke_hub is not None:
        for s in (-1, 1):
            sh = np.array((x + s * 0.80, 2.72, 1.05))
            el = np.array((x + s * 0.62, 2.05, 0.35))
            hand = np.asarray(yoke_hub) + np.array((s * 0.40, -0.02, 0.0))
            for name, a, b in (("upper%d" % s, sh, el), ("fore%d" % s, el, hand)):
                d = (b - a) / np.linalg.norm(b - a)
                side = np.cross(d, (1.0, 0, 0))
                side /= np.linalg.norm(side)
                boxes[name] = ((a + b) / 2, np.array((np.cross(side, d), d, side)), (0.18, np.linalg.norm(b - a) / 2, 0.18))
    return boxes


def box_points(centre, axes, half, step=0.06):
    c, A, h = np.asarray(centre, float), np.asarray(axes, float), np.asarray(half, float)
    pts = []
    for k in range(3):
        i, j = [m for m in range(3) if m != k]
        u = np.linspace(-h[i], h[i], max(2, int(2 * h[i] / step) + 1))
        v = np.linspace(-h[j], h[j], max(2, int(2 * h[j] / step) + 1))
        U, Vv = np.meshgrid(u, v)
        for s in (-1, 1):
            q = np.zeros((U.size, 3))
            q[:, i], q[:, j], q[:, k] = U.ravel(), Vv.ravel(), s * h[k]
            pts.append(q @ A + c)
    return np.vstack(pts)


def box_mesh(centre, axes, half):
    """(V, F) of an oriented box."""
    c, A, h = np.asarray(centre, float), np.asarray(axes, float), np.asarray(half, float)
    corners = np.array([(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)], float) * h
    V = corners @ A + c
    F = [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4),
         (1, 5, 7), (1, 7, 3)]
    return V, np.array(F)


def view_dirs(eye_yaw_deg, pitch_deg, fov_v_deg, aspect, nx, ny):
    """Unit ray directions of a pinhole camera looking along -Z turned yaw (degrees, + = to the right) and pitch
    (degrees, + = up): an (ny, nx, 3) array, row 0 = the TOP of the picture."""
    yaw, pitch = math.radians(eye_yaw_deg), math.radians(pitch_deg)
    fwd = np.array((math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch)))
    right = np.array((math.cos(yaw), 0.0, math.sin(yaw)))
    up = np.cross(right, fwd)
    ty = math.tan(math.radians(fov_v_deg) / 2)
    tx = ty * aspect
    u = ((np.arange(nx) + 0.5) / nx * 2 - 1) * tx
    v = (1 - (np.arange(ny) + 0.5) / ny * 2) * ty
    U, Vv = np.meshgrid(u, v)
    d = fwd[None, None] + U[..., None] * right[None, None] + Vv[..., None] * up[None, None]
    return d / np.linalg.norm(d, axis=2, keepdims=True)
