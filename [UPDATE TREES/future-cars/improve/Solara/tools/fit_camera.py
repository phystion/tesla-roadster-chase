"""Fit a Roblox still's camera from the car's painted silhouette (plain Python: python -I fit_camera.py <still> <export dir>
<x y z> <yaw deg> <pitch deg> [fov]).  The camera: position (game frame), yaw (0 = looking along +Z, toward the tail; 90 =
looking along +X), pitch (negative = down), vertical field of view 70 (Roblox's default).  The paint mesh of the export is
projected and filled; the still's tan pixels are the target; Nelder-Mead on 1 - IoU.  Prints the fitted camera as JSON.
"""
import json, math, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.optimize import minimize


def read_obj(path):
    V, F, c = [], [], np.zeros(3)
    for line in open(path):
        if line.startswith("v "):
            V.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("f "):
            F.append([int(x.split("/")[0]) - 1 for x in line.split()[1:4]])
        elif line.startswith("# center"):
            c = np.array([float(x) for x in line.split()[2:5]])
    return np.array(V) + c, np.array(F)


SCALE = 0.5


def basis(yaw, pitch):
    y, p = math.radians(yaw), math.radians(pitch)
    f = np.array((math.cos(p) * math.sin(y), math.sin(p), math.cos(p) * math.cos(y)))
    r = np.cross(f, (0.0, 1.0, 0.0)); r /= np.linalg.norm(r)
    u = np.cross(r, f)
    return f, r, u


def project(P, cam, size):
    pos, yaw, pitch, fov = np.array(cam[:3]), cam[3], cam[4], cam[5]
    f, r, u = basis(yaw, pitch)
    d = P - pos
    z = d @ f
    k = (size[1] / 2) / math.tan(math.radians(fov) / 2)
    x = size[0] / 2 + k * (d @ r) / np.maximum(z, 1e-6)
    y = size[1] / 2 - k * (d @ u) / np.maximum(z, 1e-6)
    return np.c_[x, y], z


def mask_of(V, F, cam, size, scale=0.25):
    xy, z = project(V, cam, size)
    w, h = int(size[0] * scale), int(size[1] * scale)
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    ok = (z[F] > 0.2).all(1)
    for t in F[ok]:
        dr.polygon([tuple(xy[i] * scale) for i in t], fill=255)
    return np.asarray(im) > 0


def tan_mask(path, scale=0.25):
    im = Image.open(path).convert("RGB")
    size = im.size
    im = im.resize((int(size[0] * scale), int(size[1] * scale)), Image.BILINEAR)
    a = np.asarray(im).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (r > 120) & (r > b + 35) & (g > 0.6 * r) & (g < 0.98 * r)
    return m, size


def main():
    still, exp = sys.argv[1], sys.argv[2]
    x0 = [float(v) for v in sys.argv[3:8]]
    fov = float(sys.argv[8]) if len(sys.argv) > 8 else 70.0
    V, F = read_obj(exp + "/Paint.obj")
    target, size = tan_mask(still, SCALE)

    free_fov = len(sys.argv) > 10 and sys.argv[10] == "fov"

    def cost(p):
        m = mask_of(V, F, list(p[:5]) + [p[5] if free_fov else fov], size, SCALE)
        inter, union = (m & target).sum(), (m | target).sum()
        return 1.0 - inter / max(union, 1) + 0.01 * abs(p[4] - x0[4])   # (the pitch is read off the horizon: a soft prior)
    best = None
    n = 6 if free_fov else 5
    if free_fov:
        x0 = x0 + [fov]
    for step in (1.5, 0.5, 0.2):
        start = x0 if best is None else best.x
        simplex = [np.array(start)] + [np.array(start) + np.eye(n)[k] * (step if k < 3 else 4 * step) for k in range(n)]
        res = minimize(cost, start, method="Nelder-Mead",
                       options={"initial_simplex": simplex, "xatol": 0.01, "fatol": 1e-4, "maxiter": 600})
        if best is None or res.fun < best.fun:
            best = res
    if free_fov:
        fov = float(best.x[5])
    out = {"pos": [round(float(v), 3) for v in best.x[:3]], "yaw": round(float(best.x[3]), 2),
           "pitch": round(float(best.x[4]), 2), "fov": round(fov, 2), "iou": round(1 - float(best.fun), 4)}
    print(json.dumps(out))
    if len(sys.argv) > 9:
        m = mask_of(V, F, list(best.x[:5]) + [fov], size, SCALE)
        a = np.zeros(m.shape + (3,), np.uint8)
        a[..., 0] = np.where(target, 255, 0); a[..., 1] = np.where(m, 255, 0)
        Image.fromarray(a).save(sys.argv[9])


if __name__ == "__main__":
    main()
