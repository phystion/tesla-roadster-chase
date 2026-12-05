"""Design-space numbers for the front (run in Blender: blender --background --python tools/analyse.py -- <what> ...).

  fpmap DIR            the driver's lower-half view of an export as text: R road, c cabin, F fender, b bonnet (model.fp_view's
                       own rays and classes) and the shares
  free DIR             for the car of DIR with everything ahead of z -3.17 taken away: at each (x, z) ahead of it, the height
                       above which a point starts to show from the driver's eye (it hides a ray that now reaches the road or
                       the sky), and that ray's elevation; plus the swept front wheel's top (the least skin height)
  sections             round 8's half-sections at a few stations
"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
SOLARA = os.path.dirname(HERE)
sys.path.insert(0, SOLARA)
import model as M

EYE = np.array((-M.SEAT_X, 3.45, 1.05))


def read_obj(path):
    V, F, c = [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(F)


def load(folder, roles=("Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Interior"), z_min=None):
    Vs, Fs, base = [], [], 0
    for r in roles:
        p = os.path.join(folder, r + ".obj")
        if not os.path.exists(p):
            continue
        V, F = read_obj(p)
        if z_min is not None:
            F = F[(V[F][:, :, 2] >= z_min).all(1)]
        Vs.append(V); Fs.append(F + base); base += len(V)
    return np.vstack(Vs), np.vstack(Fs)


def fp_rays(nx=96, ny=54):
    pitch = math.radians(-8.0)
    fwd = np.array((0.0, math.sin(pitch), -math.cos(pitch)))
    right = np.array((1.0, 0.0, 0.0))
    up = np.cross(right, fwd)
    ty = math.tan(math.radians(35.0)); tx = ty * 16 / 9
    out = []
    for j in range(ny // 2):
        v = -(j + 0.5) / (ny // 2)
        row = []
        for i in range(nx):
            u = (i + 0.5) / nx * 2 - 1
            d = fwd + right * u * tx + up * v * ty
            row.append(d / np.linalg.norm(d))
        out.append(row)
    return np.array(out)


def fpmap(folder):
    V, F = load(folder)
    tree = BVHTree.FromPolygons(V.tolist(), F.tolist())
    xV = M.curves(M.BODY)["xV"]
    D = fp_rays()
    n = {"R": 0, "c": 0, "F": 0, "b": 0}
    lines = []
    for row in D:
        s = ""
        for d in row:
            h = tree.ray_cast(Vector(EYE), Vector(d), 60.0)
            if h[0] is None:
                k = "R"
            elif h[0].z > -2.45:
                k = "c"
            elif abs(h[0].x) > float(xV(h[0].z)) + 0.05:
                k = "F"
            else:
                k = "b"
            n[k] += 1; s += k
        lines.append(s)
    tot = sum(n.values())
    print("\n".join(lines))
    print({k: round(v / tot, 4) for k, v in n.items()}, {k: v for k, v in n.items()})
    # the road rays' split: left of the left pillar (the side window), ahead (the windscreen), right
    cols = np.array([[c == "R" for c in l] for l in lines])
    print("road rays per column:", "".join(str(min(int(c), 9)) for c in cols.sum(0)))


def free(folder):
    V, F = load(folder, z_min=-3.171)
    tree = BVHTree.FromPolygons(V.tolist(), F.tolist())

    def hidden(p):
        d = p - EYE
        L = float(np.linalg.norm(d))
        h = tree.ray_cast(Vector(EYE), Vector(d / L), 80.0)
        return h[0] is not None        # (anything of the fixed car on the ray, before or behind the point, hides it or is hidden by it)
    zs = [-3.4, -3.8, -4.2, -4.6, -4.9, -5.3, -5.7, -6.1, -6.5, -7.0, -7.5, -8.0, -8.4, -8.8]
    xs = np.arange(-3.6, 3.61, 0.2)
    print("free height (a point above it at (x, z) is seen from the eye past the fixed car); the ray's elevation in degrees")
    print("   z \\ x " + " ".join("%5.1f" % x for x in xs))
    for z in zs:
        hs, es = [], []
        for x in xs:
            lo, hi = 0.3, 4.5
            if not hidden(np.array((x, lo, z))):
                hs.append(0.0); es.append(-99); continue
            if hidden(np.array((x, hi, z))):
                hs.append(9.9); es.append(99); continue
            for _ in range(24):
                mid = 0.5 * (lo + hi)
                if hidden(np.array((x, mid, z))):
                    lo = mid
                else:
                    hi = mid
            hs.append(hi)
            d = np.array((x, hi, z)) - EYE
            es.append(math.degrees(math.atan2(d[1], math.hypot(d[0], d[2]))))
        print("%7.2f " % z + " ".join("%5.2f" % h for h in hs))
        print("   elev " + " ".join("%5.1f" % e for e in es))
    # the swept wheel's top over the front right wheel
    cut = M.swept_wheel((M.WHEEL_X, M.WHEEL_R, M.AXLE_F), M.TYRE_HW[0], M.STEER, M.TRIM)
    ct = M.bvh(cut)
    print("the swept front wheel cutter's top (the skin must stay above it)")
    xs2 = np.arange(1.3, 3.71, 0.1)
    print("   z \\ x " + " ".join("%5.1f" % x for x in xs2))
    for z in np.arange(-6.7, -3.09, 0.2):
        row = []
        for x in xs2:
            h = ct.ray_cast(Vector((x, 9.0, z)), Vector((0, -1, 0)))
            row.append(h[0].y if h[0] is not None else 0.0)
        print("%7.2f " % z + " ".join("%5.2f" % v for v in row))
    print("the cutter's reach: x %.3f .. %.3f, z %.3f .. %.3f, top %.3f" % (cut.co[:, 0].min(), cut.co[:, 0].max(),
          cut.co[:, 2].min(), cut.co[:, 2].max(), cut.co[:, 1].max()))


def sections():
    C = M.curves(M.BODY)
    names = ["K", "k1", "F", "f1", "f2", "W", "w1", "w2", "w3", "H", "h1", "h2", "B0", "B", "B1", "v1", "v2", "V1", "V2", "V3",
             "P1", "P2", "P3", "T"]
    for z in (-3.17, -2.80, -3.45, -4.9):
        S = M.section(z, C)
        print("z %.2f:" % z, " ".join("%s(%.3f,%.3f)" % (n, p[0], p[1]) for n, p in zip(names, S)))


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    if a[0] == "fpmap":
        fpmap(a[1])
    elif a[0] == "free":
        free(a[1])
    elif a[0] == "sections":
        sections()
