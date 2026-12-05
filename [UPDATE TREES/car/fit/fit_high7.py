# Is the square high rear view stretched? Our model as it is, a camera with its own vertical scale (fy / fx).
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808
PTS = [
    ((-3.16, 3.10, 6.87), (142, 1097)), ((3.16, 3.10, 6.87), (1645, 1087)),
    ((-0.565, 2.675, 6.73), (760, 1195)), ((0.565, 2.675, 6.73), (1028, 1195)),
    ((-0.565, 2.135, 6.56), (762, 1320)), ((0.565, 2.135, 6.56), (1026, 1320)),
    ((-1.32, 1.83, 6.44), (588, 1408)), ((-0.42, 1.83, 6.44), (794, 1408)), ((0.42, 1.83, 6.44), (1000, 1408)), ((1.32, 1.83, 6.44), (1207, 1406)),
    ((-3.2, 3.24, 6.9), (125, 1068)), ((3.2, 3.24, 6.9), (1683, 1060)),
    ((-1.5, 3.24, 6.9), (545, 1062)), ((1.5, 3.24, 6.9), (1240, 1060)),
    ((-1.02, 3.465, 5.58), (672, 887)), ((1.02, 3.465, 5.58), (1120, 887)),
]
def basis(eye, target, roll):
    fw = target - eye; fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    return right * c + up * s, -(-right * s + up * c), fw
def project(p, X):
    eye, target, roll, f, asp, cy, cx = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6], 1.0, p[8], p[9]
    r, d, fw = basis(eye, target, roll)
    v = np.array(X) - eye; z = v @ fw
    return np.array([cx + f * (v @ r) / z, cy + f * asp * (v @ d) / z])
def res(p):
    out = []
    for X, uv in PTS:
        q = project(p, X); out += [q[0] - uv[0], q[1] - uv[1]]
    return np.array(out)
best = None
for p0 in ([0.28, 8.22, 16.59, 0.0, 2.5, 0.0, 2618, 1.0, 904, 904], [0.22, 8.74, 24.19, 0.0, 2.5, 0.0, 4315, 1.0, 600, 904], [0.0, 12, 20, 0.0, 2.5, 0.0, 3500, 1.0, 400, 904], [0.0, 20, 30, 0.0, 2.5, 0.0, 6000, 1.0, 200, 904]):
    s_ = least_squares(res, np.array(p0, float), bounds=([-30, 3, 6, -3, -3, -0.3, 600, 0.99, -3000, -1500], [30, 80, 90, 3, 6, 0.3, 40000, 1.01, 5000, 3500]), max_nfev=3000)
    if best is None or s_.cost < best.cost: best = s_
p = best.x
r, d, fw = basis(p[0:3], np.array([p[3], p[4], 4.0]), p[5])
print("rms px %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", p[0:3], "f %.0f" % p[6], "fy/fx %.3f" % p[7], "cy %.0f cx %.0f" % (p[8], p[9]), "looks down %.1f" % np.degrees(np.arcsin(-fw[1])))
print("residuals", [np.round(project(p, X) - np.array(uv), 1).tolist() for X, uv in PTS])
