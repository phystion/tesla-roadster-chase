# Contract T1 (plan only): the land / sea and the layouts' ground along a line, from contract X's 32-stud grids (the shore's
# signed distance: negative on land; the ground's height) and the dump's road chains near it. Read only.
#   python -I tools/t1_probe.py x0 z0 x1 z1 [step]
import json, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658
xd = os.path.join(HERE, "x_dump")
land = np.fromfile(os.path.join(xd, "land32.f32"), dtype="<f4").reshape(NZ, NX)
height = np.fromfile(os.path.join(xd, "height32.f32"), dtype="<f4").reshape(NZ, NX)
W = json.load(open(os.path.join(HERE, "t1_data", "world.json")))


def grid(a, x, z):
    fx, fz = (x - X0) / STEP, (z - Z0) / STEP
    ix, iz = int(math.floor(fx)), int(math.floor(fz))
    if ix < 0 or iz < 0 or ix >= NX - 1 or iz >= NZ - 1:
        return float("nan")
    tx, tz = fx - ix, fz - iz
    p = a[iz, ix] * (1 - tx) + a[iz, ix + 1] * tx
    q = a[iz + 1, ix] * (1 - tx) + a[iz + 1, ix + 1] * tx
    return float(p * (1 - tz) + q * tz)


x0, z0, x1, z1 = [float(v) for v in sys.argv[1:5]]
step = float(sys.argv[5]) if len(sys.argv) > 5 else 100
L = math.hypot(x1 - x0, z1 - z0)
n = max(1, int(L / step))
segs = []
for r, R in W["regions"].items():
    for ch in R["chains"]:
        pts = ch["pts"]
        for i in range(len(pts) - 1):
            segs.append((r, ch["name"], ch["width"], pts[i], pts[i + 1]))


def near_roads(x, z, rad):
    out = set()
    for r, nm, w, a, b in segs:
        dx, dz = b[0] - a[0], b[2] - a[2]
        l2 = dx * dx + dz * dz
        t = 0 if l2 < 1e-9 else max(0, min(1, ((x - a[0]) * dx + (z - a[2]) * dz) / l2))
        qx, qz = a[0] + dx * t, a[2] + dz * t
        if math.hypot(x - qx, z - qz) < rad + w / 2:
            out.add("%s(%.0f)" % (nm, a[1] + (b[1] - a[1]) * t))
    return sorted(out)


for k in range(n + 1):
    t = k / n
    x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
    print("%7.0f %7.0f  s %6.0f  shore %7.1f  ground %6.1f  %s" % (x, z, t * L, grid(land, x, z), grid(height, x, z), " ".join(near_roads(x, z, 20))))
