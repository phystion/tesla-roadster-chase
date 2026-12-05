"""Track-card screenshots (races local copy, 2026-11-06): plan and stitch big pictures from the small races viewport.

The races Studio viewport is about 675 x 752 (portrait). A 16:9 picture of 1280 x 720 is made from several captures
taken from the SAME camera position, each turned toward a different part of the frame (CFrame.lookAt with world up,
so no roll). Turning a camera about its own centre maps one picture plane onto another by a homography, exactly, at
every depth, so each output pixel's ray is looked up in whichever captures see it and blended with feathered weights
(screen-space effects like bloom differ a little near a capture's edge: those edges are left out).

    python -I shots_stitch.py plan  <run> <id> <eye x,y,z> <target x,y,z> [fov] [W H]   -> <run>/plan_<id>.json
    python -I shots_stitch.py stitch <run> <id> [out.png]                                 -> the big picture
    python -I shots_stitch.py check  <run> <id>                                           -> seam residuals

Roblox camera model (checked against Camera:WorldToViewportPoint): looks along -Z of its CFrame, FieldOfView is the
vertical angle, square pixels: x = W/2 + f * cx / -cz, y = H/2 - f * cy / -cz, f = (H/2) / tan(fov/2). A captured
pixel (i, j) covers [i, i+1) x [j, j+1) in those viewport coordinates.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

# the viewport as captured (vp.json overrides), the margins left out of every capture, the view-selector corner
DEFAULT = {"vw": 675, "vh": 752, "margin": 28, "cube": [150, 150], "feather": 70}


def look_at(eye, target, up=(0.0, 1.0, 0.0)):
    """Roblox CFrame.lookAt rotation: columns = right, up, back (look = -back)."""
    eye, target, up = np.asarray(eye, float), np.asarray(target, float), np.asarray(up, float)
    look = target - eye
    look /= np.linalg.norm(look)
    right = np.cross(look, up)
    right /= np.linalg.norm(right)
    upv = np.cross(right, look)
    return np.stack([right, upv, -look], axis=1)


def focal(h, fov_deg):
    return (h / 2.0) / math.tan(math.radians(fov_deg) / 2.0)


def out_rays(W, H, fov, R):
    """World ray directions of every output pixel centre: (H, W, 3)."""
    f = focal(H, fov)
    xs = (np.arange(W) + 0.5 - W / 2.0) / f
    ys = -(np.arange(H) + 0.5 - H / 2.0) / f
    X, Y = np.meshgrid(xs, ys)
    c = np.stack([X, Y, -np.ones_like(X)], axis=-1)
    return c @ R.T


def project(d, R, vw, vh, fov):
    """World directions (..., 3) -> viewport coords (x, y) of a camera with rotation R; z < 0 = in front."""
    c = d @ R  # = R^T d per vector
    f = focal(vh, fov)
    z = -c[..., 2]
    with np.errstate(divide="ignore", invalid="ignore"):
        x = vw / 2.0 + f * c[..., 0] / z
        y = vh / 2.0 - f * c[..., 1] / z
    return x, y, z


def valid_mask(cfg):
    vw, vh, m = cfg["vw"], cfg["vh"], cfg["margin"]
    mask = np.zeros((vh, vw), bool)
    mask[m:vh - m, m:vw - m] = True
    cw, ch = cfg["cube"]
    mask[0:ch, vw - cw:vw] = False  # Studio's view selector
    return mask


def weight_map(cfg):
    dist = ndimage.distance_transform_edt(valid_mask(cfg))
    w = np.clip(dist / cfg["feather"], 0, 1)
    return w * w * (3 - 2 * w)


def load_cfg(run):
    cfg = dict(DEFAULT)
    p = os.path.join(run, "vp.json")
    if os.path.exists(p):
        with open(p) as fh:
            vp = json.load(fh)
        cfg["vw"], cfg["vh"] = vp["w"], vp["h"]
        for k in ("margin", "cube", "feather"):
            if k in vp:
                cfg[k] = vp[k]
    return cfg


def plan(run, tid, eye, target, fov=45.0, W=1280, H=720, tile_fov=None, preview=False):
    cfg = load_cfg(run)
    R = look_at(eye, target)
    vw, vh = cfg["vw"], cfg["vh"]
    if preview:
        # one capture that holds the whole 16:9 frame (its width spans the output's horizontal angle)
        th = math.atan(math.tan(math.radians(fov) / 2) * W / H)
        # inside the margins and clear of the view-selector corner (the frame's top edge is low enough)
        usable = (vw / 2.0 - cfg["margin"] - 2)
        tf = 2 * math.degrees(math.atan(math.tan(th) * (vh / 2.0) / usable))
        tiles = [{"name": "%s_p0" % tid, "target": list(map(float, np.asarray(eye) + R[:, 2] * -100.0)), "fov": tf}]
        W, H = 640, 360
    else:
        f_out = focal(H, fov)
        tf = tile_fov or 2 * math.degrees(math.atan((vh / 2.0) / f_out))  # tile pixels as dense as the output's
        rays = out_rays(W, H, fov, R)
        wmap = weight_map(cfg)
        best = None
        for ny in (1, 2, 3):
            for nx in (2, 3, 4, 5):
                pts = []
                for j in range(ny):
                    for i in range(nx):
                        u = (i + 0.5) / nx * W
                        v = (j + 0.5) / ny * H
                        pts.append((u, v))
                # spread the outer tiles out a little so the frame's corners stay inside the usable areas
                tiles = []
                total = np.zeros((H, W))
                for k, (u, v) in enumerate(pts):
                    su = (u - W / 2) * 1.08 + W / 2
                    sv = (v - H / 2) * 1.10 + H / 2
                    f = focal(H, fov)
                    c = np.array([(su - W / 2) / f, -(sv - H / 2) / f, -1.0])
                    d = R @ c
                    d /= np.linalg.norm(d)
                    tgt = np.asarray(eye, float) + d * 100.0
                    Rt = look_at(eye, tgt)
                    x, y, z = project(rays, Rt, vw, vh, tf)
                    w = ndimage.map_coordinates(wmap, [y - 0.5, x - 0.5], order=1, mode="constant", cval=0.0)
                    w[z <= 0] = 0
                    total += w
                    tiles.append({"name": "%s_t%d" % (tid, k), "target": tgt.tolist(), "fov": tf})
                cover = float((total > 0.35).mean())
                if cover >= 0.99999:
                    best = (nx * ny, nx, ny, tiles, float(total.min()))
                    break
            if best:
                break
        if not best:
            raise SystemExit("no tile grid covers the frame")
        tiles = best[3]
        print("tiles %d x %d, min weight %.3f, tile fov %.2f" % (best[1], best[2], best[4], tf))
    spec = {"id": tid, "eye": list(map(float, eye)), "target": list(map(float, target)), "fov": fov,
            "W": W, "H": H, "tiles": tiles, "preview": preview}
    with open(os.path.join(run, ("prev_%s.json" if preview else "plan_%s.json") % tid), "w") as fh:
        json.dump(spec, fh, indent=1)
    return spec


def load_shot(run, tid, preview=False):
    with open(os.path.join(run, ("prev_%s.json" if preview else "plan_%s.json") % tid)) as fh:
        spec = json.load(fh)
    got_p = os.path.join(run, ("prevgot_%s.json" if preview else "got_%s.json") % tid)
    with open(got_p) as fh:
        got = json.load(fh)  # Studio: the camera CFrames read back after each tile
    return spec, got


def rot_from(cf):
    # cf = 12 numbers of a Roblox CFrame: x y z, R00 R01 R02, R10 R11 R12, R20 R21 R22 (row-major)
    m = np.array(cf[3:12], float).reshape(3, 3)
    return np.array(cf[0:3], float), m


def stitch(run, tid, out=None, preview=False):
    cfg = load_cfg(run)
    spec, got = load_shot(run, tid, preview)
    W, H, fov = spec["W"], spec["H"], spec["fov"]
    eye = np.asarray(spec["eye"], float)
    R = look_at(eye, spec["target"])
    rays = out_rays(W, H, fov, R)
    wmap = weight_map(cfg)
    acc = np.zeros((H, W, 3))
    wsum = np.zeros((H, W))
    for t in got["tiles"]:
        pos, Rt = rot_from(t["cf"])
        if np.linalg.norm(pos - eye) > 0.05:
            print("WARN %s: camera moved %.3f studs" % (t["name"], np.linalg.norm(pos - eye)))
        img = np.asarray(Image.open(os.path.join(run, t["name"] + ".png")).convert("RGB")).astype(np.float64)
        if img.shape[0] != cfg["vh"] or img.shape[1] != cfg["vw"]:
            raise SystemExit("%s is %s, expected %dx%d" % (t["name"], img.shape, cfg["vw"], cfg["vh"]))
        x, y, z = project(rays, Rt, cfg["vw"], cfg["vh"], t["fov"])
        w = ndimage.map_coordinates(wmap, [y - 0.5, x - 0.5], order=1, mode="constant", cval=0.0)
        w[z <= 0] = 0
        sel = w > 0
        if not sel.any():
            continue
        for ch in range(3):
            v = ndimage.map_coordinates(img[:, :, ch], [y[sel] - 0.5, x[sel] - 0.5], order=3, mode="nearest")
            acc[:, :, ch][sel] += w[sel] * v
        wsum[sel] += w[sel]
    hole = wsum <= 1e-6
    if hole.any():
        print("WARN %d uncovered pixels" % int(hole.sum()))
    res = acc / np.maximum(wsum, 1e-6)[..., None]
    res = np.clip(np.round(res), 0, 255).astype(np.uint8)
    out = out or os.path.join(run, ("prev_%s.png" if preview else "shot_%s.png") % tid)
    Image.fromarray(res).save(out)
    print("saved", out, res.shape[1], "x", res.shape[0], "min weight %.3f" % float(wsum.min()))
    return out


def check(run, tid):
    """Seam check: where two tiles overlap (both weights > 0.5), compare their colours and estimate the shift."""
    cfg = load_cfg(run)
    spec, got = load_shot(run, tid)
    W, H, fov = spec["W"], spec["H"], spec["fov"]
    eye = np.asarray(spec["eye"], float)
    R = look_at(eye, spec["target"])
    rays = out_rays(W, H, fov, R)
    wmap = weight_map(cfg)
    layers = []
    for t in got["tiles"]:
        _, Rt = rot_from(t["cf"])
        img = np.asarray(Image.open(os.path.join(run, t["name"] + ".png")).convert("L")).astype(np.float64)
        x, y, z = project(rays, Rt, cfg["vw"], cfg["vh"], t["fov"])
        w = ndimage.map_coordinates(wmap, [y - 0.5, x - 0.5], order=1, mode="constant", cval=0.0)
        w[z <= 0] = 0
        v = ndimage.map_coordinates(img, [y - 0.5, x - 0.5], order=3, mode="nearest")
        layers.append((t["name"], w, v))
    for a in range(len(layers)):
        for b in range(a + 1, len(layers)):
            na, wa, va = layers[a]
            nb, wb, vb = layers[b]
            both = (wa > 0.5) & (wb > 0.5)
            if both.sum() < 2000:
                continue
            d = va[both] - vb[both]
            # sub-pixel shift: gradient-based least squares (vb ~ va + gx dx + gy dy)
            gy, gx = np.gradient(va)
            A = np.stack([gx[both], gy[both]], axis=1)
            sh, *_ = np.linalg.lstsq(A, -d, rcond=None)
            print("%s / %s: %d px, mean diff %.2f, rms %.2f, shift %.3f, %.3f px" % (
                na, nb, int(both.sum()), float(d.mean()), float(np.sqrt((d * d).mean())), sh[0], sh[1]))


def vec(s):
    return [float(v) for v in s.split(",")]


if __name__ == "__main__":
    cmd, run, tid = sys.argv[1], sys.argv[2], sys.argv[3]
    if cmd in ("plan", "preview"):
        eye, target = vec(sys.argv[4]), vec(sys.argv[5])
        fov = float(sys.argv[6]) if len(sys.argv) > 6 else 45.0
        W = int(sys.argv[7]) if len(sys.argv) > 7 else 1280
        H = int(sys.argv[8]) if len(sys.argv) > 8 else 720
        plan(run, tid, eye, target, fov, W, H, preview=(cmd == "preview"))
    elif cmd == "stitch":
        stitch(run, tid, sys.argv[4] if len(sys.argv) > 4 else None)
    elif cmd == "pstitch":
        stitch(run, tid, None, preview=True)
    elif cmd == "check":
        check(run, tid)
