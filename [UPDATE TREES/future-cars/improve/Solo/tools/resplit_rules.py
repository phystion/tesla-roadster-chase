"""Try rules for "the canopy bars" among the Solo Interior's old-tub (k0) triangles: for each rule, what the driver's eye still meets in
the upper half of the first-person picture once k1 and the rule's triangles are hidden."""
import collections, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
new = M.Mesh.read(os.path.join(ROOT, "upload", "Solo2", "Interior.obj"))
kind = np.load(os.path.join(HERE, "..", "work", "resplit_kind.npy"))
T = new.V[new.F]
ymin, ymax = T[:, :, 1].min(1), T[:, :, 1].max(1)
EYE = np.array((0.0, 3.759, -0.9))
m0 = kind == "k0"
print("old tub (k0) triangles by their HIGHEST corner:")
edges = np.arange(1.0, 4.4, 0.2)
h, _ = np.histogram(ymax[m0], edges)
for a, n in zip(edges, h):
    print("   %.1f .. %.1f: %3d %s" % (a, a + 0.2, n, "#" * n))


def cast(mask, pitch=-5.0, yaw=0.0, W=96, H=54):
    tx = math.tan(math.radians(100.0) / 2)
    ty = tx * 9 / 16
    p, yw = math.radians(pitch), math.radians(yaw)
    fwd = np.array((math.sin(yw) * math.cos(p), math.sin(p), -math.cos(yw) * math.cos(p)))
    right = np.array((math.cos(yw), 0.0, math.sin(yw)))
    up = np.cross(right, fwd)
    A, B, C = T[mask][:, 0], T[mask][:, 1], T[mask][:, 2]
    e1, e2 = B - A, C - A
    ids = np.nonzero(mask)[0]
    hit = np.full((H, W), -1, int)
    tv = EYE - A
    qv = np.cross(tv, e1)
    for j in range(H):
        for i in range(W):
            d = fwd + right * ((i + 0.5) / W * 2 - 1) * tx + up * (1 - (j + 0.5) / H * 2) * ty
            d = d / np.linalg.norm(d)
            pv = np.cross(d, e2)
            det = (e1 * pv).sum(1)
            ok = np.abs(det) > 1e-12
            inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
            u = (tv * pv).sum(1) * inv
            v = (qv * d).sum(1) * inv
            t = (e2 * qv).sum(1) * inv
            good = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4)
            if good.any():
                hit[j, i] = ids[np.argmin(np.where(good, t, np.inf))]
    return hit


for cut in (3.0, 3.25, 3.5, 3.9):
    bars = (kind == "k1") | (m0 & (ymax > cut))
    out = []
    for yaw in (0.0, 20.0, -20.0):
        hit = cast(~bars, yaw=yaw)
        up = hit[:27]
        f = up[up >= 0]
        low = hit[27:]
        out.append("yaw %+3.0f: upper %.3f, lower %.3f" % (yaw, len(f) / up.size, (low >= 0).mean()))
        if yaw == 0.0:
            left = np.unique(f)
            what = collections.Counter(kind[left])
            rng = "" if not len(left) else " (their corners y %.2f .. %.2f, z %.2f .. %.2f)" % (ymin[left].min(), ymax[left].max(), T[left][:, :, 2].min(), T[left][:, :, 2].max())
    k0_left = m0 & ~bars
    print("rule: k1 + old-tub triangles with a corner over y %.2f -> %d bar triangles (%d of the old tub stay, their top y %.2f)"
          % (cut, int(bars.sum()), int(k0_left.sum()), ymax[k0_left].max()))
    print("   " + "; ".join(out))
    print("   still met in the upper half straight ahead: %s%s" % (dict(what), rng))
