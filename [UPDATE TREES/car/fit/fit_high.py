# A camera for the user's high rear view (2026-11-06, shots\ref_rear_high_user_2026-11-06.webp, 1808 x 1808) from points on the car's rear face that our
# model already has right (the red bar's ends, the plate's corners, the four rings: their ratios match the photo's), so the top can be compared freely.
# Prints the lab's CAMS row (eye, right, down, fw in the car's frame, f in pixels).
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808
PTS = [
    ((-3.16, 3.10, 6.87), (142, 1097), 1.0), ((3.16, 3.10, 6.87), (1645, 1087), 1.0),          # the red bar's ends
    ((-0.565, 2.675, 6.76), (760, 1195), 1.0), ((0.565, 2.675, 6.76), (1028, 1195), 1.0),      # the plate's top corners
    ((-0.565, 2.135, 6.59), (762, 1320), 1.0), ((0.565, 2.135, 6.59), (1026, 1320), 1.0),      # ... its bottom corners
    ((-1.32, 1.83, 6.47), (588, 1408), 1.0), ((-0.42, 1.83, 6.47), (794, 1408), 1.0),          # the rings
    ((0.42, 1.83, 6.47), (1000, 1408), 1.0), ((1.32, 1.83, 6.47), (1207, 1406), 1.0),
    ((-1.02, 3.465, 5.58), (672, 887), 0.6), ((1.02, 3.465, 5.58), (1120, 887), 0.6),         # the rear glass's back corners (off the rear face; ours from the overhead frames)
]


def basis(eye, target, roll):
    fw = target - eye
    fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0])
    right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    r2, u2 = right * c + up * s, -right * s + up * c
    return r2, -u2, fw  # right, down, forward


def project(p, X):
    eye, target, roll, f = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6]
    r, d, fw = basis(eye, target, roll)
    v = np.array(X) - eye
    z = v @ fw
    return np.array([W / 2 + f * (v @ r) / z, H / 2 + f * (v @ d) / z])


def res(p):
    out = []
    for X, uv, k in PTS:
        q = project(p, X)
        out += [(q[0] - uv[0]) * k, (q[1] - uv[1]) * k]
    return np.array(out)


best = None
for ey in (8, 14, 22, 35):
    for ez in (14, 22, 32, 45):
        for f in (2000, 3500, 6000):
            p0 = np.array([0.0, ey, ez, 0.0, 2.5, 0.0, f])
            lo = [-30, 5, 7, -3, -3, -0.3, 1200]
            hi = [30, 80, 90, 3, 6, 0.3, 40000]
            s = least_squares(res, p0, bounds=(lo, hi), max_nfev=6000)
            if best is None or s.cost < best.cost:
                best = s
p = best.x
eye, target, roll, f = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6]
r, d, fw = basis(eye, target, roll)
print("rms px %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", eye, "f %.1f" % f, "pitch %.1f deg" % np.degrees(np.arcsin(-fw[1])))
print("residuals", [np.round(project(p, X) - np.array(uv), 1).tolist() for X, uv, k in PTS])
print('\t["high"] = { eye = Vector3.new(%.4f,%.4f,%.4f), right = Vector3.new(%.6f,%.6f,%.6f), down = Vector3.new(%.6f,%.6f,%.6f), fw = Vector3.new(%.6f,%.6f,%.6f), f = %.3f, w = %d, h = %d },' % (*eye, *r, *d, *fw, f, W, H))
