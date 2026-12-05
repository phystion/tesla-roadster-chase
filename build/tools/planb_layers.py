"""Card-art layers from in-game renders (ART agent, 2026-10-21; plan B to the Codex art).

    python -I build/tools/planb_layers.py <kind> <car_rgba.png> <points.json> <out_dir> [--extra <rgba.png>]

The car comes from art_render_client.lua (our real Roadster in a ViewportFrame, two-background
matted by matte_capture.py, both at the ViewportFrame's own pixel size); points.json are the
projected key points (VP pixels) for the effect. Writes <out_dir>/<kind>_base.png (the car) and
<kind>_fx.png (the effect, white, alpha = strength, tinted per item in the UI), same canvas, cropped
to the union + margin in a 4:3 box, 512 px wide, with the icon-set outline round the car.

kinds: glow  - a pool of light on the ground under the car (hidden where the car covers it) and
               its light on the car's lower edges
       jets  - four tapered flames from the nozzles straight down to the ground + splashes, and
               the two side jets firing level (the far one behind the car)
       trail - two light ribbons from the rear corners along the projected paths
       tint  - --extra = the glass-only render in white: its shading is the effect
"""
import argparse
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SS = 4


def blur(a: np.ndarray, r: float) -> np.ndarray:
    if r <= 0:
        return a
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255


def poly_mask(w: int, h: int, pts, ss: int = SS) -> np.ndarray:
    m = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(m).polygon([(x * ss, y * ss) for x, y in pts], fill=255)
    m = m.resize((w, h), Image.LANCZOS)
    return np.asarray(m, dtype=np.float32) / 255


def ellipse_from(points):
    """Centre and axes (screen px) of the ellipse round a projected ground quad."""
    p = np.array(points, dtype=np.float32)
    c = p.mean(axis=0)
    d = p - c
    cov = d.T @ d / len(p)
    vals, vecs = np.linalg.eigh(cov)
    axes = np.sqrt(np.maximum(vals, 1e-6)) * math.sqrt(2)
    ang = math.atan2(vecs[1, 1], vecs[0, 1])
    return c, axes[::-1], ang  # major first


def soft_ellipse(w, h, c, axes, ang, scale=1.0, power=1.6):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    dx, dy = xx - c[0], yy - c[1]
    ca, sa = math.cos(ang), math.sin(ang)
    u = (dx * ca + dy * sa) / (axes[0] * scale)
    v = (-dx * sa + dy * ca) / (axes[1] * scale)
    r = np.sqrt(u * u + v * v)
    return np.clip(1 - r, 0, 1) ** power


def flame(w, h, a, b, w0, w1):
    """A tapered flame from a (width w0) to b (width w1), soft-edged."""
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    L = math.hypot(dx, dy) or 1
    nx, ny = -dy / L, dx / L
    pts = [(ax + nx * w0 / 2, ay + ny * w0 / 2), (bx + nx * w1 / 2, by + ny * w1 / 2),
           (bx - nx * w1 / 2, by - ny * w1 / 2), (ax - nx * w0 / 2, ay - ny * w0 / 2)]
    body = poly_mask(w, h, pts)
    core_pts = [(ax + nx * w0 * 0.18, ay + ny * w0 * 0.18), (ax + dx * 0.7, ay + dy * 0.7),
                (ax - nx * w0 * 0.18, ay - ny * w0 * 0.18)]
    core = poly_mask(w, h, core_pts)
    return body, core


def ribbon(w, h, path, width_fn):
    """A ribbon along a polyline of (x, y, pps) points; returns its alpha (0..1)."""
    # resample to 64 points so the fade along the ribbon has no visible steps
    src = np.array(path, dtype=np.float32)
    t_src = np.linspace(0, 1, len(src))
    t_new = np.linspace(0, 1, 64)
    path = np.stack([np.interp(t_new, t_src, src[:, k]) for k in range(3)], axis=1).tolist()
    m = Image.new("L", (w * SS, h * SS), 0)
    d = ImageDraw.Draw(m)
    n = len(path)
    for i in range(n - 1):
        (x0, y0, p0), (x1, y1, p1) = path[i], path[i + 1]
        u0, u1 = i / (n - 1), (i + 1) / (n - 1)
        w0, w1 = width_fn(u0, p0), width_fn(u1, p1)
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1
        nx, ny = -dy / L, dx / L
        poly = [(x0 + nx * w0 / 2, y0 + ny * w0 / 2), (x1 + nx * w1 / 2, y1 + ny * w1 / 2),
                (x1 - nx * w1 / 2, y1 - ny * w1 / 2), (x0 - nx * w0 / 2, y0 - ny * w0 / 2)]
        val = int(255 * max(0.0, 1 - u0 ** 1.4))
        d.polygon([(px * SS, py * SS) for px, py in poly], fill=val)
    m = m.resize((w, h), Image.LANCZOS)
    return np.asarray(m, dtype=np.float32) / 255


def outline(base: np.ndarray, ratio=0.035, color=(16, 19, 24)) -> np.ndarray:
    h, w = base.shape[:2]
    px = max(1, round(ratio * w))
    a = base[..., 3] / 255
    m = Image.fromarray(((a >= 0.5) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * px + 1)).filter(ImageFilter.GaussianBlur(0.8))
    ring = np.asarray(m, dtype=np.float32) / 255
    out = np.zeros_like(base)
    out[..., 0], out[..., 1], out[..., 2] = color
    out[..., 3] = ring * 255
    # base over the ring
    ba = a[..., None]
    rgb = base[..., :3] * ba + out[..., :3] * (ring[..., None]) * (1 - ba)
    alpha = ba[..., 0] + ring * (1 - ba[..., 0])
    rgb = rgb / np.maximum(alpha[..., None], 1e-6)
    return np.dstack([rgb, alpha * 255])


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("kind", choices=["glow", "jets", "trail", "tint", "doors"])
    ap.add_argument("car")
    ap.add_argument("points")
    ap.add_argument("out_dir")
    ap.add_argument("--extra", default=None)
    ap.add_argument("--name", default=None)
    ap.add_argument("--offset", type=float, default=2.0, help="the matte's inset (px) to take off the points")
    ap.add_argument("--crop", type=float, default=0.12, help="union alpha that sets the canvas (faint tails fade off)")
    a = ap.parse_args()
    car = np.asarray(Image.open(a.car).convert("RGBA"), dtype=np.float32)
    h, w = car.shape[:2]
    ca = car[..., 3] / 255
    P = json.load(open(a.points)) if a.points != "-" else {}

    # the matte crops the ViewportFrame rect with an inset (matte_capture.py --inset 2): shift the
    # projected points (VP pixels) into the cutout's pixels
    def shift(v):
        if isinstance(v, list) and len(v) == 3 and all(isinstance(x, (int, float)) for x in v):
            return [v[0] - a.offset, v[1] - a.offset, v[2]]
        if isinstance(v, list):
            return [shift(x) for x in v]
        if isinstance(v, dict):
            return {k: shift(x) for k, x in v.items()}
        return v

    P = shift(P)
    # the ViewportFrame's flat light clips the up-facing panels to pure white: roll the highlights off
    rgb = car[..., :3]
    car[..., :3] = np.where(rgb > 205, 205 + (rgb - 205) * 0.45, rgb)

    fx = np.zeros((h, w), dtype=np.float32)  # effect strength (white, tinted per item)
    top = np.zeros((h, w), dtype=np.float32)  # untinted white on top (hot cores, glints)
    if a.kind == "glow":
        quad = [(p[0], p[1]) for p in P["footprint"] if p]
        c, axes, ang = ellipse_from(quad)
        outer = soft_ellipse(w, h, c, axes * np.array([1.0, 1.25]), ang, 1.5, 1.05)
        inner = soft_ellipse(w, h, c, axes, ang, 1.0, 0.6)
        pool = np.clip(outer * 0.95 + inner * 0.7, 0, 1)
        fx = pool * (1 - ca)
        # the light on the car: strongest at the bottom of the silhouette (sills, splitter, tyres)
        below = np.zeros_like(ca)
        acc = np.zeros(w, dtype=np.float32)
        for yy in range(h - 1, -1, -1):  # distance (px) up from the lowest car pixel in each column
            row = ca[yy]
            acc = np.where(row > 0.5, acc + 1, np.where(acc > 0, acc + 1, 0))
            below[yy] = acc
        spill = np.exp(-below / max(8.0, h * 0.03)) * (below > 0) * ca
        fx = np.clip(fx + spill * 0.85 * np.clip(blur(pool, 8) * 2.5, 0, 1), 0, 1)
    elif a.kind == "jets":
        for n, g in zip(P["nozzles"], P["ground"]):
            if not n or not g:
                continue
            pps = n[2]
            body, core = flame(w, h, (n[0], n[1]), (g[0], g[1]), pps * 0.95, pps * 0.28)
            halo = blur(body, pps * 0.35) * 0.55
            fx = np.maximum(fx, np.maximum(blur(body, 1.0), halo))
            top = np.maximum(top, blur(core, 1.0) * 0.9)
            splash = soft_ellipse(w, h, np.array([g[0], g[1]]), np.array([pps * 1.7, pps * 0.5]), 0.0, 1.0, 1.3)
            fx = np.maximum(fx, splash * 0.85)
        fx = fx * (1 - ca)
        top = top * (1 - ca)
        for s in P["side"]:
            A_, B_ = s["a"], s["b"]
            if not A_ or not B_:
                continue
            body, core = flame(w, h, (A_[0], A_[1]), (B_[0], B_[1]), A_[2] * 0.7, A_[2] * 0.16)
            halo = blur(body, A_[2] * 0.3) * 0.5
            jet = np.maximum(blur(body, 1.0), halo)
            near = s.get("near", s["sgn"] < 0)
            keep = 1 if near else (1 - ca)
            fx = np.maximum(fx, jet * keep)
            top = np.maximum(top, blur(core, 1.0) * 0.9 * keep)
    elif a.kind == "trail":
        for t in P["trail"]:
            path = [p for p in t["path"] if p]
            path = path[: max(3, int(len(path) * 0.8))]
            rib = ribbon(w, h, path, lambda u, pps: max(3.0, pps * 0.62 * (1 + 0.5 * u)))
            glow_ = blur(rib, 6) * 0.45
            fx = np.maximum(fx, np.maximum(blur(rib, 0.8), glow_))
            core = ribbon(w, h, path, lambda u, pps: max(1.5, pps * 0.16 * (1 + 0.3 * u)))
            top = np.maximum(top, blur(core, 0.8) * 0.85)
    elif a.kind == "tint":
        g = np.asarray(Image.open(a.extra).convert("RGBA"), dtype=np.float32)
        ga = g[..., 3] / 255
        fx = ga * 0.9  # a hint of the cabin shows through, so it reads as glass, not paint
        shade = 0.72 + 0.28 * (g[..., :3].mean(axis=2) / 255)
        # two soft diagonal glints across the canopy (untinted, on top)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        ys_, xs_ = np.nonzero(ga > 0.5)
        if len(xs_):
            gx0, gx1 = xs_.min(), xs_.max()
            d = (xx - gx0) / max(1, gx1 - gx0) + (yy - ys_.min()) / max(1, ys_.max() - ys_.min()) * 0.55
            band = np.exp(-((d - 0.42) / 0.035) ** 2) * 0.55 + np.exp(-((d - 0.52) / 0.015) ** 2) * 0.4
            top = band * (ga > 0.5)
    # canvas: union of car + fx, 4:3, margin (faint glow tails fade off at the edge)
    union = np.maximum(ca, fx)
    ys, xs = np.nonzero(union > a.crop)
    l, r, t, b = xs.min(), xs.max(), ys.min(), ys.max()
    bw, bh = r - l, b - t
    m = 0.05 * max(bw, bh)
    W, H = bw + 2 * m, bh + 2 * m
    if W / H > 4 / 3:
        H = W * 3 / 4
    else:
        W = H * 4 / 3
    cx, cy = (l + r) / 2, (t + b) / 2
    x0, y0 = int(round(cx - W / 2)), int(round(cy - H / 2))
    Wi, Hi = int(round(W)), int(round(H))

    def place(arr):
        out = np.zeros((Hi, Wi) + arr.shape[2:], dtype=np.float32)
        sx0, sy0 = max(0, x0), max(0, y0)
        sx1, sy1 = min(w, x0 + Wi), min(h, y0 + Hi)
        out[sy0 - y0 : sy1 - y0, sx0 - x0 : sx1 - x0] = arr[sy0:sy1, sx0:sx1]
        return out

    base = outline(place(car))
    fxa = place(fx)
    if a.kind == "tint":
        v = place(shade)
        fx_rgb = np.clip(v * 255, 0, 255)
    else:
        fx_rgb = np.full(fxa.shape, 255, dtype=np.float32)
    fx_img = np.dstack([fx_rgb, fx_rgb, fx_rgb, fxa * 255])
    topa = place(top)
    layers = [(base, "base"), (fx_img, "fx")]
    if topa.max() > 0.01:
        white = np.full(topa.shape, 255, dtype=np.float32)
        layers.append((np.dstack([white, white, white, np.clip(topa, 0, 1) * 255]), "top"))
    name = a.name or a.kind
    os.makedirs(a.out_dir, exist_ok=True)
    for arr, suffix in layers:
        img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        img = img.convert("RGBa").resize((512, 384), Image.LANCZOS).convert("RGBA")
        p = os.path.join(a.out_dir, f"{name}_{suffix}.png")
        img.save(p)
        print("saved", p)


if __name__ == "__main__":
    main()
