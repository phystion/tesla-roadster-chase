# The high rear view's camera with radial lens distortion (k1, k2): every point we trust at once, the rear face (matches the daylight photo) and the top (the overhead frames' fit).
# If it fits to a few pixels, the photo's camera is consistent with our model there, and what's left over elsewhere is shape.
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808
PTS = [
    ((-3.16, 3.10, 6.87), (142, 1097)), ((3.16, 3.10, 6.87), (1645, 1087)),          # the red bar's ends
    ((-0.565, 2.675, 6.73), (760, 1195)), ((0.565, 2.675, 6.73), (1028, 1195)),      # the plate's corners (on the leaning wall)
    ((-0.565, 2.135, 6.56), (762, 1320)), ((0.565, 2.135, 6.56), (1026, 1320)),
    ((-1.32, 1.83, 6.44), (588, 1408)), ((-0.42, 1.83, 6.44), (794, 1408)),          # the rings
    ((0.42, 1.83, 6.44), (1000, 1408)), ((1.32, 1.83, 6.44), (1207, 1406)),
    ((-3.2, 3.24, 6.9), (125, 1068)), ((3.2, 3.24, 6.9), (1683, 1060)),              # the tail's top corners
    ((-1.5, 3.24, 6.9), (545, 1062)), ((1.5, 3.24, 6.9), (1240, 1060)),              # the fin's crease at the tail
    ((-1.02, 3.465, 5.58), (672, 887)), ((1.02, 3.465, 5.58), (1120, 887)),          # the rear glass's back corners
]


def basis(eye, target, roll):
    fw = target - eye; fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    return right * c + up * s, -(-right * s + up * c), fw


def project(p, X, distort=True):
    eye, target, roll, f, k1, k2 = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6], p[7], p[8]
    r, d, fw = basis(eye, target, roll)
    v = np.array(X) - eye; z = v @ fw
    x, y = (v @ r) / z, (v @ d) / z
    if distort:
        rr = x * x + y * y
        k = 1 + k1 * rr + k2 * rr * rr
        x, y = x * k, y * k
    return np.array([W / 2 + f * x, H / 2 + f * y])


def res(p):
    out = []
    for X, uv in PTS:
        q = project(p, X); out += [q[0] - uv[0], q[1] - uv[1]]
    return np.array(out)


best = None
for ey in (6, 10, 16, 24):
    for ez in (12, 18, 26, 36):
        for f in (1500, 2600, 4400):
            for k1 in (-0.3, 0.0, 0.3):
                p0 = np.array([0.0, ey, ez, 0.0, 2.5, 0.0, f, k1, 0.0])
                s = least_squares(res, p0, bounds=([-30, 3, 6, -3, -3, -0.3, 600, -2, -5], [30, 80, 90, 3, 6, 0.3, 40000, 2, 5]), max_nfev=8000)
                if best is None or s.cost < best.cost: best = s
p = best.x
eye, target, roll, f, k1, k2 = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6], p[7], p[8]
r, d, fw = basis(eye, target, roll)
print("rms px %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", eye, "f %.1f" % f, "k1 %.3f k2 %.3f" % (k1, k2), "looks down %.1f deg" % np.degrees(np.arcsin(-fw[1])))
print("residuals", [np.round(project(p, X) - np.array(uv), 1).tolist() for X, uv in PTS])
np.save(r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\fit\cam_high4.npy", p)
