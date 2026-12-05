# Run G: Solara's Roadster wheels against its body. Each wheel = its Tyre's solid cylinder as built in the copy (g_build_check.lua's boxes:
# radius 1.35, the scaled Roadster tyre's width: front 0.9346, rear 1.1423, centred on the row's `at`; the rim parts lie inside that
# cylinder's outer face), against every triangle of the seven body meshes (upload\Solara\*.obj placed at their records' centres), the
# triangles sampled every 0.02. The least gap (negative = into the tyre): at rest, the fronts steered +-17.2 degrees (KitCar's 0.3 rad),
# and the rise at which the tyre first touches (axle raised in 0.005 steps) = the honest `arch` (axle height).
# python -I wheel_gap.py <future-cars dir>
import json, os, sys
import numpy as np

ROOT = sys.argv[1]
rec = json.load(open(os.path.join(ROOT, "upload", "records.json")))
ROLES = ["Paint", "Trim", "Accent", "HeadLamp", "TailLamp", "Glass", "Interior"]
R = 1.35
WHEELS = {"FL": (-2.83, -4.9, 0.9346, True), "FR": (2.83, -4.9, 0.9346, True), "RL": (-2.83, 5.1, 1.1423, False), "RR": (2.83, 5.1, 1.1423, False)}


def tris_of(car):
    out = []
    for role in ROLES:
        c = np.array(rec[car + "/" + role]["center"])
        vs, fs = [], []
        for l in open(os.path.join(ROOT, "upload", car, role + ".obj")):
            a = l.split()
            if not a:
                continue
            if a[0] == "v":
                vs.append([float(a[1]), float(a[2]), float(a[3])])
            elif a[0] == "f":
                idx = [int(t.split("/")[0]) - 1 for t in a[1:]]
                for i in range(1, len(idx) - 1):
                    fs.append((idx[0], idx[i], idx[i + 1], role))
        vs = np.array(vs) + c
        for f in fs:
            out.append((vs[f[0]], vs[f[1]], vs[f[2]], f[3]))
    return out


def samples(tris, near, step=0.02):
    pts, roles = [], []
    for a, b, c, role in tris:
        lo = np.minimum(np.minimum(a, b), c)
        hi = np.maximum(np.maximum(a, b), c)
        if np.any(hi < near[0]) or np.any(lo > near[1]):
            continue
        n = int(max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / step) + 1
        u, v = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        m = (u + v) <= n
        u, v = u[m] / n, v[m] / n
        p = a + np.outer(u, b - a) + np.outer(v, c - a)
        pts.append(p)
        roles += [role] * len(p)
    return np.vstack(pts), np.array(roles)


def gap(pts, centre, half, yaw_deg):
    # signed distance from each point to the solid cylinder (axis = the axle along x, turned yaw about y through its centre)
    q = pts - centre
    t = np.radians(yaw_deg)
    cs, sn = np.cos(t), np.sin(t)
    x = cs * q[:, 0] - sn * q[:, 2]
    z = sn * q[:, 0] + cs * q[:, 2]
    y = q[:, 1]
    dr = np.sqrt(y * y + z * z) - R
    da = np.abs(x) - half
    out = np.sqrt(np.maximum(dr, 0) ** 2 + np.maximum(da, 0) ** 2)
    inside = np.maximum(dr, da)
    return np.where((dr < 0) & (da < 0), inside, out)


tris = tris_of("Solara")
res = {}
for corner, (wx, wz, w, steer) in WHEELS.items():
    centre0 = np.array([wx, R, wz])
    pts, roles = samples(tris, (centre0 - 3.2, centre0 + 3.2))
    rows = []
    for yaw in ([-17.2, 0, 17.2] if steer else [0]):
        g = gap(pts, centre0, w / 2, yaw)
        i = int(np.argmin(g))
        rows.append("yaw %+.1f least %.4f (%s at %.3f, %.3f, %.3f)" % (yaw, g[i], roles[i], *pts[i]))
    # rise to touch, straight ahead (and steered for the fronts)
    rise = {}
    for yaw in ([0, 17.2] if steer else [0]):
        r = 0.0
        while r < 1.0:
            g = gap(pts, centre0 + np.array([0, r, 0]), w / 2, yaw)
            if g.min() <= 0:
                break
            r += 0.005
        rise[yaw] = r
    res[corner] = (rows, rise)
    print(corner, "width %.4f" % w, " | ".join(rows), "| touches at a rise of", {k: round(v, 3) for k, v in rise.items()})
