"""Where the front's paint is shaded off its faces (python -I tools/facet_report.py EXPORT_DIR [min degrees] [z limit]).
Lists the paint faces ahead of the z limit whose corner normals stand furthest from the face itself, largest first, and
the spread by height band: a flat facet bounded by hard edges must show 0."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_normals import read_obj, angle

folder = sys.argv[1]
lim = float(sys.argv[2]) if len(sys.argv) > 2 else 2.0
zlim = float(sys.argv[3]) if len(sys.argv) > 3 else -3.17
V, N, F = read_obj(os.path.join(folder, "Paint.obj"))
N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
T = V[F]
fn = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
area = 0.5 * np.linalg.norm(fn, axis=1)
fn /= np.maximum(np.linalg.norm(fn, axis=1), 1e-18)[:, None]
front = (T[:, :, 2].max(1) <= zlim + 1e-6) & (area > 1e-6)
rows = []
for t in np.where(front)[0]:
    d = [angle(fn[t], N[v]) for v in F[t]]
    rows.append((max(d), area[t], T[t].mean(0), fn[t], d))
rows.sort(key=lambda r: -r[0] * r[1])
tot = sum(r[1] for r in rows)
print("front paint: %d faces, %.2f studs2; area with corner normals over %.1f deg off: %.2f (%.1f%%)" % (
    len(rows), tot, lim, sum(r[1] for r in rows if r[0] > lim), 100 * sum(r[1] for r in rows if r[0] > lim) / tot))
print("   worst by angle x area:   off(deg)  area   centre (x, y, z)            face normal")
for r in rows[:28]:
    print("      %6.2f  %6.3f   (%6.2f, %5.2f, %6.2f)   (%5.2f, %5.2f, %5.2f)   corners %s" % (
        r[0], r[1], *r[2], *r[3], " ".join("%.1f" % v for v in r[4])))
