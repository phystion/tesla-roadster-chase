"""The uploaded Cyclone glass: which faces look out of the car, which into it, and the slab's edges (plain Python + numpy).

python -I glass_layers.py
"""
import os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
UP = os.path.join(os.path.dirname(os.path.dirname(HERE)), "..", "upload", "Cyclone")
UP = os.path.normpath(os.path.join(HERE, "..", "..", "..", "upload", "Cyclone"))


def read(path):
    V, N, F, c = [], [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vn "):
            N.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(q.split("/")[0]) - 1 for q in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(N), np.array(F)


V, N, F = read(os.path.join(UP, "Glass.obj"))
a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
n = np.cross(b - a, c - a)
area = np.linalg.norm(n, axis=1) / 2
n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
cen = (a + b + c) / 3
# the file's vertex normals against the face winding
vn = N[F].mean(1)
agree = (vn * n).sum(1) > 0
# outward = away from a point on the car's middle line at the same z (the cabin's axis), y 2.6
axis = np.c_[np.zeros(len(cen)), np.full(len(cen), 2.6), cen[:, 2]]
out = cen - axis
out /= np.linalg.norm(out, axis=1)[:, None]
d = (n * out).sum(1)
print("faces", len(F), "area %.2f" % area.sum(), "winding agrees with vn: %d / %d" % (agree.sum(), len(F)))
for name, m in (("outward (d > 0.3)", d > 0.3), ("inward (d < -0.3)", d < -0.3), ("edge-on (|d| <= 0.3)", np.abs(d) <= 0.3)):
    print("  %-22s faces %3d area %6.2f" % (name, m.sum(), area[m].sum()))
# per island, the layer gap: for outward faces' centres, the distance along -normal to the nearest inward face plane
for k in range(len(F)):
    pass
# the windscreen (|x| < 2.4, z < -1.7): outward vs inward
ws = cen[:, 2] < -1.7
for name, m in (("windscreen out", ws & (d > 0.3)), ("windscreen in", ws & (d < -0.3)), ("windscreen edge", ws & (np.abs(d) <= 0.3)),
                ("sides out", ~ws & (d > 0.3)), ("sides in", ~ws & (d < -0.3)), ("sides edge", ~ws & (np.abs(d) <= 0.3))):
    print("  %-16s faces %3d area %6.2f" % (name, m.sum(), area[m].sum()))
# the gap between the layers: ray from each outward face centre inward along -n to the inward faces
def ray_tri(o, dvec, A, B, C):
    e1, e2 = B - A, C - A
    p = np.cross(dvec, e2)
    det = (e1 * p).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
    t0 = o - A
    u = (t0 * p).sum(1) * inv
    q = np.cross(t0, e1)
    v = (dvec * q).sum(1) * inv
    t = (e2 * q).sum(1) * inv
    hit = ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-5)
    return np.where(hit, t, np.inf)
gaps = []
inn = np.nonzero(d < -0.3)[0]
for i in np.nonzero(d > 0.3)[0]:
    t = ray_tri(cen[i], -n[i], a[inn], b[inn], c[inn])
    gaps.append(t.min())
gaps = np.array(gaps)
fin = gaps[np.isfinite(gaps)]
print("layer gap from outer faces inward: n %d with a hit %d, median %.3f, min %.3f, max %.3f" % (len(gaps), len(fin), np.median(fin), fin.min(), fin.max()))
