"""Compare two terrain surveys (tools/recv/heights*.csv): where did the old land change, and by how much.
  python diff_heights.py [before.csv] [after.csv]"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from draw_terrain import read_heights  # noqa: E402

a = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "recv", "heights.csv")
b = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "recv", "heights_after.csv")
H0, W0, g = read_heights(a)
H1, W1, _ = read_heights(b)
x0, x1, z0, z1, step = g
xs = np.arange(x0, x1 + 1, step)
zs = np.arange(z0, z1 + 1, step)
had = ~np.isnan(H0)
d = np.where(had & ~np.isnan(H1), H1 - H0, 0.0)
print("samples that had terrain before:", int(had.sum()), "; now:", int((~np.isnan(H1)).sum()))
print("old samples changed by > 0.3:", int((np.abs(d) > 0.3).sum()), "; raised > 2:", int((d > 2).sum()), "; lowered > 2:", int((d < -2).sum()))
print("water samples before / after:", int(W0.sum()), int(W1.sum()), "; old samples now missing:", int((had & np.isnan(H1)).sum()))
# where: a coarse table of changed samples per 500-stud cell
print("changed old samples per 500 x 500 cell (rows z, cols x):")
cells = {}
for iz, z in enumerate(zs):
    for ix, x in enumerate(xs):
        if abs(d[iz, ix]) > 0.3:
            k = (int(z // 500) * 500, int(x // 500) * 500)
            v = cells.setdefault(k, [0, 0.0, 0.0])
            v[0] += 1
            v[1] = max(v[1], d[iz, ix])
            v[2] = min(v[2], d[iz, ix])
for k in sorted(cells):
    v = cells[k]
    print("  z %6d x %6d: %3d samples, up to +%.0f / %.0f" % (k[0], k[1], v[0], v[1], v[2]))
