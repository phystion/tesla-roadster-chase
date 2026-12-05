"""How flat the front's paint is shaded, by zone (python -I tools/flatness.py EXPORT_DIR): for each zone the share of
its area whose faces carry corner normals within 0.2 / 1 / 5 degrees of the face itself, and the worst. A flat facet
between hard edges shows 0; a flat facet shaded with averaged normals (round 9's fault) shows 10 .. 30."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_normals import read_obj, angle
V, N, F = read_obj(os.path.join(sys.argv[1], "Paint.obj"))
N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
T = V[F]
fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); area = 0.5 * np.linalg.norm(fn, axis=1)
fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-18)[:, None]
c = T.mean(1)
dev = np.array([max(angle(fn[t], N[v]) for v in F[t]) if area[t] > 1e-6 else 0.0 for t in range(len(F))])
def zone(name, m):
    m = m & (area > 1e-6)
    a = area[m].sum()
    if a < 1e-6:
        print("  %-34s none" % name); return
    print("  %-34s area %6.2f  within 0.2 deg %5.1f%%  within 1 deg %5.1f%%  within 5 %5.1f%%  max %5.1f" % (
        name, a, 100 * area[m & (dev <= 0.2)].sum() / a, 100 * area[m & (dev <= 1.0)].sum() / a, 100 * area[m & (dev <= 5.0)].sum() / a, dev[m].max()))
up = fn[:, 1] > 0.5
side = np.abs(fn[:, 0]) > 0.6
zone("top faces, z < -6.3", up & (c[:, 2] < -6.3))
zone("top faces, -6.3 .. -5.0", up & (c[:, 2] >= -6.3) & (c[:, 2] < -5.0))
zone("top faces, -5.0 .. -4.15", up & (c[:, 2] >= -5.0) & (c[:, 2] < -4.15))
zone("top faces, -4.15 .. -3.17 (blend)", up & (c[:, 2] >= -4.15) & (c[:, 2] < -3.17))
zone("side-ish faces, z < -6.3 (cheek)", side & ~up & (c[:, 2] < -6.3))
zone("side-ish faces, -6.3 .. -3.17", side & ~up & (c[:, 2] >= -6.3) & (c[:, 2] < -3.17))
zone("front-facing faces (lip)", (fn[:, 2] < -0.7) & (c[:, 2] < -7.0))
zone("all front paint", c[:, 2] < -3.17)
zone("rest of the car's paint", c[:, 2] >= -3.17)
