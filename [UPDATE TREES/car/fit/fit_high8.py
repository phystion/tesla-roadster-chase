# The high rear view's camera from the top only: tail corners, red bar ends, the crest at the tail, the glass's back corners and its kink, and the roof's
# silhouette (the glass's top corners in the photo: the highest point on screen of the glass's edge, each side). fy / fx and the principal point free.
# Then where the plate and rings land on it (not fitted): if the top fits, what's left on the rear face is shape or stretch.
import numpy as np
from scipy.optimize import least_squares
np.set_printoptions(precision=4, suppress=True)
W, H = 1808, 1808


def curve(keys):
    xs = np.array([k[0] for k in keys], float); ys = np.array([k[1] for k in keys], float); n = len(xs)
    ds = np.diff(ys) / np.diff(xs); ms = np.zeros(n); ms[0], ms[-1] = ds[0], ds[-1]
    for i in range(1, n - 1):
        ms[i] = 0 if ds[i - 1] * ds[i] <= 0 else (ds[i - 1] + ds[i]) / 2
    for i in range(n - 1):
        if ds[i] == 0:
            ms[i] = ms[i + 1] = 0
        else:
            a, b = ms[i] / ds[i], ms[i + 1] / ds[i]; s = a * a + b * b
            if s > 9:
                t = 3 / np.sqrt(s); ms[i], ms[i + 1] = t * a * ds[i], t * b * ds[i]
    def f(x):
        if x <= xs[0]: return ys[0]
        if x >= xs[-1]: return ys[-1]
        lo = np.searchsorted(xs, x) - 1; hi = lo + 1; h = xs[hi] - xs[lo]; t = (x - xs[lo]) / h
        return (2*t**3 - 3*t**2 + 1) * ys[lo] + (t**3 - 2*t**2 + t) * h * ms[lo] + (-2*t**3 + 3*t**2) * ys[hi] + (t**3 - t**2) * h * ms[hi]
    return f


def straight(keys):
    xs = [k[0] for k in keys]; ys = [k[1] for k in keys]
    return lambda z: float(np.interp(z, xs, ys))


ZCOWL, ZAP, ZBP0, ZSW, ZGE, ZTIP = -4.46, -3.55, 1.17, 3.0, 5.58, 5.62
COWL_Y = 2.89
roofTop = curve([(-1.62, 3.81), (-1.25, 3.925), (-0.9, 3.98), (-0.5, 4.01), (-0.18, 4.02), (0.74, 4.02), (1.68, 3.97), (2.64, 3.89), (3.3, 3.8), (3.94, 3.71), (4.8, 3.57), (ZTIP, 3.46)])
roofY = lambda z: COWL_Y + (3.81 - COWL_Y) * min(1, max(0, (z - ZCOWL) / (-1.62 - ZCOWL))) if z <= -1.62 else roofTop(z)
crown = straight([(ZCOWL, 0), (ZAP, 0.27), (-3, 0.15), (-2, 0.11), (-1, 0.07), (1, 0.05), (ZSW, 0.02), (4.25, 0), (ZTIP, 0)])
xGlass = straight([(ZCOWL, 2.0), (ZAP, 2.78), (-2.35, 2.3), (-1.25, 2.03), (-0.5, 1.96), (ZBP0, 1.92), (2.4, 1.88), (ZSW, 1.78), (3.65, 1.62), (4.25, 1.42), (ZGE, 1.02)])
EDGE = [(xGlass(z), roofY(z) - crown(z), z) for z in np.linspace(-3.5, 3.0, 131)]

PTS = [
    ((-3.16, 3.10, 6.87), (142, 1097)), ((3.16, 3.10, 6.87), (1645, 1087)),
    ((-3.2, 3.24, 6.9), (125, 1068)), ((3.2, 3.24, 6.9), (1683, 1060)),
    ((-1.5, 3.24, 6.9), (545, 1062)), ((1.5, 3.24, 6.9), (1240, 1060)),
    ((-1.02, 3.465, 5.58), (672, 887)), ((1.02, 3.465, 5.58), (1120, 887)),
    ((-1.78, roofY(3.0) - crown(3.0), 3.0), (573, 563)), ((1.78, roofY(3.0) - crown(3.0), 3.0), (1227, 550)),
]
FACE = [
    ((-0.565, 2.675, 6.73), (760, 1195)), ((0.565, 2.675, 6.73), (1028, 1195)),
    ((-0.565, 2.135, 6.56), (762, 1320)), ((0.565, 2.135, 6.56), (1026, 1320)),
    ((-1.32, 1.83, 6.44), (588, 1408)), ((-0.42, 1.83, 6.44), (794, 1408)), ((0.42, 1.83, 6.44), (1000, 1408)), ((1.32, 1.83, 6.44), (1207, 1406)),
]
TOP_L, TOP_R = (573, 217), (1227, 217)


def basis(eye, target, roll):
    fw = target - eye; fw /= np.linalg.norm(fw)
    right = np.cross(fw, [0, 1, 0]); right /= np.linalg.norm(right)
    up = np.cross(right, fw)
    c, s = np.cos(roll), np.sin(roll)
    return right * c + up * s, -(-right * s + up * c), fw


def projector(p):
    eye, target, roll, f, asp, cx, cy = p[0:3], np.array([p[3], p[4], 4.0]), p[5], p[6], p[7], p[8], p[9]
    r, d, fw = basis(eye, target, roll)
    def pr(X):
        v = np.array(X) - eye; z = v @ fw
        return np.array([cx + f * (v @ r) / z, cy + f * asp * (v @ d) / z])
    return pr


def silhouette(pr, side):
    best = None
    for x, y, z in EDGE:
        q = pr((side * x, y, z))
        if best is None or q[1] < best[1]: best = q
    return best


def res(p, use_face=False):
    pr = projector(p)
    out = []
    for X, uv in PTS + (FACE if use_face else []):
        q = pr(X); out += [q[0] - uv[0], q[1] - uv[1]]
    for side, uv in ((-1, TOP_L), (1, TOP_R)):
        q = silhouette(pr, side); out += [q[0] - uv[0], q[1] - uv[1]]
    return np.array(out)


def fit(asp_free, use_face=False):
    best = None
    lo = [-30, 3, 6, -3, -3, -0.3, 600, 0.999 if not asp_free else 0.6, 300, 300]
    hi = [30, 80, 90, 3, 6, 0.3, 40000, 1.001 if not asp_free else 1.8, 1500, 1500]
    for p0 in ([0.28, 8.22, 16.59, 0, 2.5, 0, 2618, 1.0, 904, 904], [0.2, 14, 16, 0, 2.5, 0, 2600, 1.0, 904, 904], [0.2, 20, 22, 0, 2.5, 0, 3500, 1.1, 904, 904],
               [0.2, 12, 24, 0, 2.5, 0, 4000, 1.2, 904, 904], [0.2, 30, 30, 0, 2.5, 0, 6000, 1.0, 904, 904]):
        if not asp_free: p0[7] = 1.0
        s = least_squares(lambda p: res(p, use_face), np.array(p0, float), bounds=(lo, hi), max_nfev=1500)
        if best is None or s.cost < best.cost: best = s
    return best


for label, asp_free in (("square pixels", False), ("fy/fx free", True)):
    s = fit(asp_free)
    p = s.x; pr = projector(p)
    r, d, fw = basis(p[0:3], np.array([p[3], p[4], 4.0]), p[5])
    print("==", label, "rms %.2f" % np.sqrt(np.mean(res(p) ** 2)), "eye", p[0:3], "f %.0f fy/fx %.3f cx %.0f cy %.0f" % (p[6], p[7], p[8], p[9]), "looks down %.1f" % np.degrees(np.arcsin(-fw[1])))
    print("  top residuals", np.round(res(p).reshape(-1, 2), 1).tolist())
    print("  rear face (not fitted)", [np.round(pr(X) - np.array(uv), 1).tolist() for X, uv in FACE])
    np.save(r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\fit\cam_high8_%s.npy" % ("sq" if not asp_free else "asp"), p)
