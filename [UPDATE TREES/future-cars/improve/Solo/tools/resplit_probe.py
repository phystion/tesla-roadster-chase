"""Which triangles of the Solo's one-seat Interior (upload\\Solo2\\Interior.obj) are the canopy bars a driver sees? The first split took
only the old Interior's piece k1 (92 triangles) and the bars stayed (hidebars1\\REPORT.md). This prints where every triangle comes from
(old piece k0 = the tub with the canopy lining, k1, the modeller's new pieces) and how the old tub's triangles lie in height, and casts
rays from the row's eye to say which groups cover the upper half of the first-person picture."""
import collections, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M
from split_frame_lib import pieces, tri_key

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
old = M.Mesh.read(os.path.join(ROOT, "upload", "Solo", "Interior.obj"))
new = M.Mesh.read(os.path.join(ROOT, "upload", "Solo2", "Interior.obj"))
ps = pieces(old.V, old.F)
src = {}
for name, idx in (("k0", ps[0]), ("k1", ps[1])):
    for f in old.F[idx]:
        src.setdefault(tri_key(old.V, f), []).append(name)
kind = []
for f in new.F:
    lst = src.get(tri_key(new.V, f))
    kind.append(lst.pop() if lst else "new")
kind = np.array(kind)
T = new.V[new.F]                      # (n, 3, 3)
ymin, ymax = T[:, :, 1].min(1), T[:, :, 1].max(1)
print("triangles by source:", dict(collections.Counter(kind)))
for k in ("k0", "k1", "new"):
    m = kind == k
    print(" %s: y %.2f .. %.2f, z %.2f .. %.2f, |x| up to %.2f" % (k, ymin[m].min(), ymax[m].max(), T[m][:, :, 2].min(), T[m][:, :, 2].max(), np.abs(T[m][:, :, 0]).max()))
print("old tub (k0) triangles by their LOWEST corner's height:")
m0 = kind == "k0"
edges = np.arange(1.0, 4.4, 0.2)
h, _ = np.histogram(ymin[m0], edges)
for a, n in zip(edges, h):
    print("   %.1f .. %.1f: %3d %s" % (a, a + 0.2, n, "#" * n))
print("old tub triangles that straddle a height (lowest corner under it, highest over it):")
for cut in (2.5, 2.7, 2.8, 2.9, 3.0, 3.1, 3.2):
    print("   y %.1f: %d straddle, %d wholly above" % (cut, int((m0 & (ymin < cut) & (ymax > cut)).sum()), int((m0 & (ymin >= cut)).sum())))

# rays from the row's eye: the game's first-person rest view (100 degrees across a 16:9 picture, pitch -5), nose = -Z
EYE = np.array((0.0, 3.759, -0.9))


def cast(mask, pitch=-5.0, W=96, H=54):
    hf = math.radians(100.0) / 2
    tx = math.tan(hf)
    ty = tx * 9 / 16
    p = math.radians(pitch)
    fwd = np.array((0.0, math.sin(p), -math.cos(p)))
    right = np.array((1.0, 0.0, 0.0))
    up = np.cross(right, fwd)
    A, B, C = T[mask][:, 0], T[mask][:, 1], T[mask][:, 2]
    e1, e2 = B - A, C - A
    hit = np.full((H, W), -1, int)
    ids = np.nonzero(mask)[0]
    for j in range(H):
        for i in range(W):
            d = fwd + right * ((i + 0.5) / W * 2 - 1) * tx + up * (1 - (j + 0.5) / H * 2) * ty
            d = d / np.linalg.norm(d)
            pv = np.cross(d, e2)
            det = (e1 * pv).sum(1)
            ok = np.abs(det) > 1e-12
            inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
            tv = EYE - A
            u = (tv * pv).sum(1) * inv
            qv = np.cross(tv, e1)
            v = (qv * d).sum(1) * inv
            t = (e2 * qv).sum(1) * inv
            good = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4)
            if good.any():
                k = np.argmin(np.where(good, t, np.inf))
                hit[j, i] = ids[k]
    return hit


allm = np.ones(len(new.F), bool)
hit = cast(allm)
upper = hit[:27]
first = upper[upper >= 0]
print("upper half of the first-person picture (glass left out): %.3f covered by the Interior" % (len(first) / upper.size))
c = collections.Counter(kind[first])
print("  met first there, by source:", {k: round(v / upper.size, 3) for k, v in c.items()})
tri_first = np.unique(first)
print("  triangles met first there: %d; their lowest corners y %.2f .. %.2f" % (len(tri_first), ymin[tri_first].min(), ymin[tri_first].max()))
for k in ("k0", "k1", "new"):
    t = tri_first[kind[tri_first] == k]
    if len(t):
        print("   %s: %d triangles, lowest corner y %.2f .. %.2f, highest %.2f .. %.2f" % (k, len(t), ymin[t].min(), ymin[t].max(), ymax[t].min(), ymax[t].max()))
np.save(os.path.join(HERE, "..", "work", "resplit_kind.npy"), kind)
