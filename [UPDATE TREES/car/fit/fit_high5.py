# The high rear view's camera, plus the depths the other photos can't give: how far back the plate's top / bottom and the rings sit (z), and how high the rear glass's back edge is (y).
# Widths and heights of the rear face from the daylight photo, x and z of the top from the overhead frames, as before.
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808
def basis(eye, target, roll):
    fw = target - eye; fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    return right * c + up * s, -(-right * s + up * c), fw
def pts(q):
    zPT, zPB, zR, yG = q
    return [
        ((-3.16, 3.10, 6.87), (142, 1097)), ((3.16, 3.10, 6.87), (1645, 1087)),
        ((-0.565, 2.675, zPT), (760, 1195)), ((0.565, 2.675, zPT), (1028, 1195)),
        ((-0.565, 2.135, zPB), (762, 1320)), ((0.565, 2.135, zPB), (1026, 1320)),
        ((-1.32, 1.83, zR), (588, 1408)), ((-0.42, 1.83, zR), (794, 1408)), ((0.42, 1.83, zR), (1000, 1408)), ((1.32, 1.83, zR), (1207, 1406)),
        ((-3.2, 3.24, 6.9), (125, 1068)), ((3.2, 3.24, 6.9), (1683, 1060)),
        ((-1.5, 3.24, 6.9), (545, 1062)), ((1.5, 3.24, 6.9), (1240, 1060)),
        ((-1.02, yG, 5.58), (672, 887)), ((1.02, yG, 5.58), (1120, 887)),
    ]
def project(cam, X):
    eye, target, roll, f = cam[0:3], np.array([cam[3], cam[4], 4.0]), cam[5], cam[6]
    r, d, fw = basis(eye, target, roll)
    v = np.array(X) - eye; z = v @ fw
    return np.array([W / 2 + f * (v @ r) / z, H / 2 + f * (v @ d) / z])
def res(p):
    cam, q = p[:7], p[7:]
    out = []
    for X, uv in pts(q):
        e = project(cam, X); out += [e[0] - uv[0], e[1] - uv[1]]
    return np.array(out)
best = None
for ey in (8, 14, 22):
    for ez in (14, 22, 32):
        for f in (2000, 3500, 6000):
            p0 = np.array([0.0, ey, ez, 0.0, 2.5, 0.0, f, 6.73, 6.56, 6.44, 3.465])
            s = least_squares(res, p0, bounds=([-30, 3, 6, -3, -3, -0.3, 800, 5.8, 5.8, 5.6, 3.0], [30, 80, 90, 3, 6, 0.3, 40000, 7.6, 7.6, 7.6, 4.2]), max_nfev=8000)
            if best is None or s.cost < best.cost: best = s
p = best.x
cam, q = p[:7], p[7:]
eye = cam[0:3]; r, d, fw = basis(eye, np.array([cam[3], cam[4], 4.0]), cam[5])
print("rms px %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", eye, "f %.0f" % cam[6], "looks down %.1f" % np.degrees(np.arcsin(-fw[1])))
print("plate top z %.3f (ours 6.73), plate bottom z %.3f (ours 6.56), rings z %.3f (ours 6.44), glass back edge y %.3f (ours 3.465)" % tuple(q))
print("residuals", [np.round(project(cam, X) - np.array(uv), 1).tolist() for X, uv in pts(q)])
