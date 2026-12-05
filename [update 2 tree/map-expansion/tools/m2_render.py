# m1_render.py (contract M1): draws the frames m1_icons_dump.luau wrote (the real UI/MapIcons run on stand-ins) the way
# Roblox draws them: a Frame = a rounded box (UICorner) turned about its middle (and with the frames it sits in), cut by a
# UIGradient's transparency, tinted by its colour sequence; a UIStroke = the band outside its edge (Border) or centred
# on it (BorderStrokePosition Center). Coverage by supersampling. Not Roblox's own rasteriser: it snaps edges to whole
# pixels, this one blends; at 10-18 px that is the difference to expect on a real screen.
import math
import numpy as np


def _seq(keys, t):
    """piecewise-linear value of a keypoint list [(time, v...)] at t (array)"""
    keys = sorted(keys, key=lambda k: k[0])
    times = np.array([k[0] for k in keys], dtype=np.float64)
    out = []
    for ch in range(1, len(keys[0])):
        vals = np.array([k[ch] for k in keys], dtype=np.float64)
        out.append(np.interp(t, times, vals))
    return out


def _rounded(px, py, w, h, r):
    """inside test of a rounded box centred on the origin (arrays of local points)"""
    r = max(0.0, min(r, w / 2, h / 2))
    qx = np.abs(px) - (w / 2 - r)
    qy = np.abs(py) - (h / 2 - r)
    outside = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - r
    return outside <= 0


def _radius(node, w, h, grow=0.0):
    c = node.get("corner")
    if not c:
        return max(0.0, grow)
    r = c[0] * min(w, h) / 2 + c[1]
    r = min(r, min(w, h) / 2)
    return max(0.0, r + grow)


def _grad_t(g, lx, ly, w, h):
    a = math.radians(g.get("rot", 0))
    dx, dy = math.cos(a), math.sin(a)
    length = abs(w * dx) + abs(h * dy)
    if length < 1e-9:
        return np.full(lx.shape, 0.5)
    return np.clip(0.5 + (lx * dx + ly * dy) / length, 0, 1)


def render(nodes, origin, size_px, zoom, ss=4, pad=0.0):
    """nodes (paint order) -> RGBA float image of (size_px + 2 pad) * zoom square, the item's centre in the middle"""
    side = int(round((size_px + 2 * pad) * zoom))
    n = side * ss
    img = np.zeros((n, n, 4), dtype=np.float64)
    # sample points in layout px
    idx = (np.arange(n) + 0.5) / (zoom * ss)
    gx, gy = np.meshgrid(idx, idx)
    half = (size_px + 2 * pad) / 2
    gx = gx + origin[0] - half
    gy = gy + origin[1] - half

    def over(cov, rgb):
        # cov: alpha array; rgb: 3 arrays or scalars
        a = cov
        for i in range(3):
            img[..., i] = img[..., i] * (1 - a) + rgb[i] * a
        img[..., 3] = img[..., 3] * (1 - a) + a

    for nd in nodes:
        w, h = nd["w"], nd["h"]
        cx, cy = nd["x"] + w / 2, nd["y"] + h / 2
        # undo the turns of the frames it sits in (outermost first), ending with its own
        px, py = gx, gy
        for (rx, ry, rot) in nd["chain"]:
            a = -math.radians(rot)
            ca, sa = math.cos(a), math.sin(a)
            ox, oy = px - rx, py - ry
            px, py = rx + ox * ca - oy * sa, ry + ox * sa + oy * ca
        lx, ly = px - cx, py - cy
        f = nd.get("fill")
        if f and w > 0 and h > 0:
            inside = _rounded(lx, ly, w, h, _radius(nd, w, h))
            a = np.where(inside, f["a"], 0.0)
            rgb = [f["c"][0], f["c"][1], f["c"][2]]
            g = f.get("grad")
            if g:
                t = _grad_t(g, lx, ly, w, h)
                if g.get("tr"):
                    a = a * (1 - _seq(g["tr"], t)[0])
                if g.get("col"):
                    cr, cg, cb = _seq(g["col"], t)
                    rgb = [rgb[0] * cr, rgb[1] * cg, rgb[2] * cb]
            over(a, rgb)
        s = nd.get("stroke")
        if s and s["t"] > 0:
            t0 = s["t"]
            if s.get("center"):
                grow_out, grow_in = t0 / 2, -t0 / 2
            else:
                grow_out, grow_in = t0, 0.0
            r_out = _radius(nd, w, h, grow_out) if not s.get("miter") else 0.0
            outer = _rounded(lx, ly, w + 2 * grow_out, h + 2 * grow_out, r_out)
            wi, hi = w + 2 * grow_in, h + 2 * grow_in
            if wi > 0 and hi > 0:
                inner = _rounded(lx, ly, wi, hi, _radius(nd, w, h, grow_in))
            else:
                inner = np.zeros(lx.shape, dtype=bool)
            a = np.where(outer & ~inner, s["a"], 0.0)
            g = s.get("grad")
            if g and g.get("tr"):
                t = _grad_t(g, lx, ly, w + 2 * grow_out, h + 2 * grow_out)
                a = a * (1 - _seq(g["tr"], t)[0])
            over(a, s["c"])
    # box filter down
    img = img.reshape(side, ss, side, ss, 4).mean(axis=(1, 3))
    return img


def to_rgba8(img):
    out = np.zeros(img.shape, dtype=np.uint8)
    a = img[..., 3:4]
    rgb = np.where(a > 1e-6, img[..., :3] / np.maximum(a, 1e-6), 0)
    out[..., :3] = np.clip(rgb * 255 + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(img[..., 3] * 255 + 0.5, 0, 255).astype(np.uint8)
    return out
