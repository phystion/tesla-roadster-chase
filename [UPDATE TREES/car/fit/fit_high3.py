# The high rear view's camera again, from the top's points we trust in x and z (the overhead frames' fit) and the red bar's ends in x only: our rear face's
# heights are part of what's being compared, so they don't anchor it. Prints the CAMS row.
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808
PTS = [  # (X, (u, v), weight u, weight v)
    ((-3.2, 3.24, 6.9), (125, 1068), 1, 1), ((3.2, 3.24, 6.9), (1683, 1060), 1, 1),          # the tail's top corners
    ((-1.5, 3.24, 6.9), (545, 1062), 1, 1), ((1.5, 3.24, 6.9), (1240, 1060), 1, 1),          # the fin's crease at the tail
    ((-1.02, 3.465, 5.58), (672, 887), 1, 1), ((1.02, 3.465, 5.58), (1120, 887), 1, 1),     # the rear glass's back corners
    ((-3.16, 3.10, 6.87), (142, 1097), 1, 0), ((3.16, 3.10, 6.87), (1645, 1087), 1, 0),     # the red bar's ends, across only
    ((-2.2, 3.5, 2.85), (468, 560), 0.5, 0.5), ((2.2, 3.5, 2.85), (1335, 555), 0.5, 0.5),   # the side windows' rear ends (approximate)
]
def basis(eye, target, roll):
    fw = target - eye; fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    return right * c + up * s, -(-right * s + up * c), fw
def project(p, X):
    eye, target, roll, f = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6]
    r, d, fw = basis(eye, target, roll)
    v = np.array(X) - eye; z = v @ fw
    return np.array([W / 2 + f * (v @ r) / z, H / 2 + f * (v @ d) / z])
def res(p):
    out = []
    for X, uv, ku, kv in PTS:
        q = project(p, X); out += [(q[0] - uv[0]) * ku, (q[1] - uv[1]) * kv]
    return np.array(out)
best = None
for ey in (8, 14, 22):
    for ez in (14, 22, 32):
        for f in (2500, 4000, 6500):
            p0 = np.array([0.0, ey, ez, 0.0, 2.5, 0.0, f])
            s = least_squares(res, p0, bounds=([-30, 3, 7, -3, -3, -0.3, 1200], [30, 80, 90, 3, 6, 0.3, 40000]), max_nfev=6000)
            if best is None or s.cost < best.cost: best = s
p = best.x
eye, target, roll, f = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6]
r, d, fw = basis(eye, target, roll)
print("rms px %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", eye, "f %.1f" % f, "looks down %.1f deg" % np.degrees(np.arcsin(-fw[1])))
print("residuals", [np.round(project(p, X) - np.array(uv), 1).tolist() for X, uv, ku, kv in PTS])
# where our rear face lands against the photo with this camera (plate corners, rings): the comparison, not the fit
for name, X, uv in [("plate TL", (-0.565, 2.675, 6.76), (760, 1195)), ("plate BL", (-0.565, 2.135, 6.59), (762, 1320)), ("ring 1", (-1.32, 1.83, 6.47), (588, 1408))]:
    print(name, np.round(project(p, X), 1), "photo", uv)
print('\t["high"] = { eye = Vector3.new(%.4f,%.4f,%.4f), right = Vector3.new(%.6f,%.6f,%.6f), down = Vector3.new(%.6f,%.6f,%.6f), fw = Vector3.new(%.6f,%.6f,%.6f), f = %.3f, w = %d, h = %d },' % (*eye, *r, *d, *fw, f, W, H))
