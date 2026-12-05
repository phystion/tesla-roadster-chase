"""Procedural chrome upgrade icons (ART agent, 2026-10-21; user: "fix upgrade icons, change speed and
handling", "handling doenst have a valid icon"). No Codex: rendered here so they match the shop icon set
(the chrome JETS thruster, assets/icons/flame.png): brushed chrome with a reflected-horizon band and
bevelled edges lit from the upper left, dark gunmetal parts, thin glowing cyan accents, and the set's
soft #101318 outline (0.035 of the canvas).

    python -I build/tools/chrome_icons.py [handling] [speed] [--out assets/icons/cardart] [--size 512]

  handling.png  a sports steering wheel (chrome rim with dark grips, a cyan centre marker, three chrome
                spokes, a dark hub with a cyan ring) and a bold glowing cyan cornering arrow over it
  speed.png     a chrome-bezel speedometer (dark face, white ticks, red zone, a white-hot needle pinned
                in the red, chrome hub cap) with three cyan speed streaks trailing off its left side

Rendering: shapes are drawn at 4x (N = 4 * size + room), shaded per pixel (normals from a blurred height
field), then fitted into the canvas with an 8% margin and downsampled (premultiplied) for clean edges.
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUTLINE = (16, 19, 24)
CYAN = np.array([95, 227, 255], dtype=np.float32)
RED = np.array([255, 60, 70], dtype=np.float32)
N = 2400  # working canvas


# ---- helpers -------------------------------------------------------------------------------------
def gblur(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur via FFT (float precision, wraps at the edges: keep shapes away from them)."""
    if sigma <= 0:
        return a
    h, w = a.shape
    fy = np.fft.fftfreq(h)[:, None]
    fx = np.fft.rfftfreq(w)[None, :]
    g = np.exp(-2 * (math.pi ** 2) * (sigma ** 2) * (fx ** 2 + fy ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape).astype(np.float32)


def mask(draw_fn) -> np.ndarray:
    m = Image.new("L", (N, N), 0)
    draw_fn(ImageDraw.Draw(m))
    return np.asarray(m, dtype=np.float32) / 255.0


def polar(c, r, deg):
    a = math.radians(deg)
    return (c[0] + r * math.cos(a), c[1] + r * math.sin(a))


def ring(c, r_out, r_in):
    def f(d):
        d.ellipse([c[0] - r_out, c[1] - r_out, c[0] + r_out, c[1] + r_out], fill=255)
        d.ellipse([c[0] - r_in, c[1] - r_in, c[0] + r_in, c[1] + r_in], fill=0)
    return mask(f)


def disc(c, r):
    return mask(lambda d: d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=255))


def poly(points):
    return mask(lambda d: d.polygon([tuple(p) for p in points], fill=255))


def sector_ring(c, r_out, r_in, a0, a1):
    """An annulus between angles a0..a1 (PIL degrees: 0 = 3 o'clock, clockwise)."""
    def f(d):
        d.pieslice([c[0] - r_out, c[1] - r_out, c[0] + r_out, c[1] + r_out], a0, a1, fill=255)
        d.ellipse([c[0] - r_in, c[1] - r_in, c[0] + r_in, c[1] + r_in], fill=0)
    return mask(f)


def normals(m: np.ndarray, bevel: float, strength: float = 1.0):
    h = gblur(m, bevel) * m
    gy, gx = np.gradient(h)
    s = 2.6 * bevel * strength
    nx, ny, nz = -gx * s, -gy * s, np.ones_like(h)
    ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    return nx / ln, ny / ln, nz / ln


L = np.array([-0.55, -0.7, 0.62])
L = L / np.linalg.norm(L)


def chrome(m: np.ndarray, bevel: float, yy: np.ndarray, top: float, bottom: float, tint=(0.97, 0.99, 1.03),
           brushed: np.ndarray = None, strength: float = 1.0, dark: float = 1.0):
    """Polished chrome: the environment (bright sky, dark horizon band, mid ground) seen in the
    reflection, pushed by the vertical position across flat faces, plus a hot specular."""
    nx, ny, nz = normals(m, bevel, strength)
    return chrome_n(nx, ny, nz, yy, top, bottom, tint, brushed, dark)


def chrome_n(nx, ny, nz, yy: np.ndarray, top: float, bottom: float, tint=(0.97, 0.99, 1.03),
             brushed: np.ndarray = None, dark: float = 1.0):
    """chrome() for explicit normals (curved parts: spheres, domes)."""
    # reflection of the view ray (0, 0, -1) about n: r = v - 2 (v.n) n -> its "up" component
    ry = 2 * nz * ny  # (screen y is down: negative = up)
    pos = (yy - top) / max(1.0, bottom - top)  # 0 top .. 1 bottom of this part
    t = -ry * 0.9 + (0.5 - pos) * 1.1  # +1 = reflects the sky, -1 = the ground
    xs = [-1.6, -0.75, -0.3, -0.06, 0.02, 0.12, 0.45, 0.9, 1.6]
    ys = [70, 120, 150, 95, 40, 205, 230, 250, 255]
    g = np.interp(t, xs, ys).astype(np.float32) * dark
    if brushed is not None:
        g = g * (1 + brushed)
    rx = 2 * nz * nx
    rz = 2 * nz * nz - 1
    spec = np.clip(rx * L[0] + ry * L[1] + rz * L[2], 0, 1) ** 28 * 255
    rgb = np.stack([g * tint[0], g * tint[1], g * tint[2]], axis=-1) + spec[..., None]
    return np.clip(rgb, 0, 255)


def matte(m: np.ndarray, bevel: float, base, shine: float = 0.35, strength: float = 1.0):
    nx, ny, nz = normals(m, bevel, strength)
    diff = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
    rx, ry, rz = 2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1
    spec = np.clip(rx * L[0] + ry * L[1] + rz * L[2], 0, 1) ** 18 * 255 * shine
    base = np.asarray(base, dtype=np.float32)
    rgb = base[None, None, :] * (0.55 + 0.6 * diff[..., None]) + spec[..., None]
    return np.clip(rgb, 0, 255)


def smooth(e0: float, e1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def glow_color(m: np.ndarray, color: np.ndarray, core: float = 0.55, width: float = 10, deep=None, bevel: float = 0.0):
    """A self-lit part (cyan / red): a deeper shade at its edges, the full colour across it and a
    white-hot spine (core = how white); bevel > 0 adds a soft upper-left light so it reads as solid."""
    inner = np.clip(gblur(m, width) * m, 0, 1)
    e = np.clip((inner - 0.5) / 0.5, 0, 1)  # 0 at the edge .. 1 deep inside
    deep = color * 0.42 if deep is None else np.asarray(deep, dtype=np.float32)
    rgb = deep[None, None, :] + (color - deep)[None, None, :] * smooth(0.0, 0.5, e)[..., None]
    rgb = rgb + (255 - rgb) * (smooth(0.55, 1.0, e) * core)[..., None]
    if bevel > 0:
        nx, ny, nz = normals(m, bevel)
        lit = np.clip(nx * L[0] + ny * L[1] + nz * L[2], 0, 1)
        rgb = rgb * (0.78 + 0.32 * lit[..., None])
    return np.clip(rgb, 0, 255)


def over(dst_rgb, dst_a, src_rgb, src_a):
    a = src_a[..., None]
    out_a = src_a + dst_a * (1 - src_a)
    out = (src_rgb * a + dst_rgb * dst_a[..., None] * (1 - a)) / np.maximum(out_a[..., None], 1e-6)
    return out, out_a


def add_glow(rgb, a, m, color, sigma, amount):
    g = np.clip(gblur(m, sigma) * amount, 0, 1)
    lit = rgb + color[None, None, :] * g[..., None]  # light adds over whatever is there
    out_a = np.maximum(a, g * 0.85)
    return np.clip(lit, 0, 255), out_a


def brushed_noise(seed=3):
    rng = np.random.default_rng(seed)
    n = rng.standard_normal((N, N)).astype(np.float32)
    # streaks: blur along x only (FFT with an anisotropic kernel)
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.rfftfreq(N)[None, :]
    g = np.exp(-2 * (math.pi ** 2) * ((60 ** 2) * fx ** 2 + (1.2 ** 2) * fy ** 2))
    s = np.fft.irfft2(np.fft.rfft2(n) * g, s=n.shape).astype(np.float32)
    return s / (np.abs(s).max() + 1e-6) * 0.05


def finish(rgb, a, size: int, out: str, solid: np.ndarray):
    """Outline (#101318, 0.035 of the final canvas) round the solid silhouette, fit + downsample."""
    ys, xs = np.nonzero(np.maximum(a, solid) > 0.02)
    l, r, t, b = xs.min(), xs.max(), ys.min(), ys.max()
    side = max(r - l, b - t)
    canvas = side / 0.9  # 5% margin each side (the outline sits inside it)
    stroke = 0.035 * canvas
    # the outline: solid mask dilated by `stroke` (distance via blurred mask threshold)
    sm = (solid > 0.5).astype(np.float32)
    dil = gblur(sm, stroke * 0.5)
    ring_a = np.clip((dil - 0.02) / 0.06, 0, 1)
    # tighten: a true dilation would be sharper; this soft one reads like the set's outline
    base_rgb = np.zeros_like(rgb)
    base_rgb[...] = np.array(OUTLINE, dtype=np.float32)
    rgb2, a2 = over(base_rgb, ring_a, rgb, a)
    cx, cy = (l + r) / 2, (t + b) / 2
    x0, y0 = int(round(cx - canvas / 2)), int(round(cy - canvas / 2))
    C = int(round(canvas))
    img = np.zeros((C, C, 4), dtype=np.float32)
    sx0, sy0 = max(0, x0), max(0, y0)
    sx1, sy1 = min(N, x0 + C), min(N, y0 + C)
    img[sy0 - y0 : sy1 - y0, sx0 - x0 : sx1 - x0, :3] = rgb2[sy0:sy1, sx0:sx1]
    img[sy0 - y0 : sy1 - y0, sx0 - x0 : sx1 - x0, 3] = a2[sy0:sy1, sx0:sx1] * 255
    pil = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA")
    pil = pil.convert("RGBa").resize((size, size), Image.LANCZOS).convert("RGBA")
    pil.save(out)
    print("saved", out, pil.size)


# ---- HANDLING ------------------------------------------------------------------------------------
def handling(size: int, out: str):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    br = brushed_noise(5)
    c = (1080.0, 1300.0)
    R_out, R_in = 600.0, 462.0
    rgb = np.zeros((N, N, 3), dtype=np.float32)
    a = np.zeros((N, N), dtype=np.float32)
    solid = np.zeros((N, N), dtype=np.float32)

    # spokes (under the rim): left, right, bottom; tapered toward the rim
    def spoke(deg, w_hub, w_rim):
        p_hub = polar(c, 150, deg)
        p_rim = polar(c, R_in + 40, deg)
        nx_, ny_ = -math.sin(math.radians(deg)), math.cos(math.radians(deg))
        return [(p_hub[0] + nx_ * w_hub, p_hub[1] + ny_ * w_hub), (p_rim[0] + nx_ * w_rim, p_rim[1] + ny_ * w_rim),
                (p_rim[0] - nx_ * w_rim, p_rim[1] - ny_ * w_rim), (p_hub[0] - nx_ * w_hub, p_hub[1] - ny_ * w_hub)]
    sp = np.zeros((N, N), dtype=np.float32)
    for deg, wh, wr in ((180, 92, 70), (0, 92, 70), (90, 104, 86)):
        sp = np.maximum(sp, poly(spoke(deg, wh, wr)))
    sp_rgb = chrome(sp, 26, yy, c[1] - 120, c[1] + R_in, brushed=br)
    rgb, a = over(rgb, a, sp_rgb, sp)
    solid = np.maximum(solid, sp)

    # rim: chrome ring
    rim = ring(c, R_out, R_in)
    rim_rgb = chrome(rim, 34, yy, c[1] - R_out, c[1] + R_out, brushed=br, strength=1.25)
    rgb, a = over(rgb, a, rim_rgb, rim)
    solid = np.maximum(solid, rim)
    # dark leather grips at 9 and 3 o'clock, a touch proud of the rim
    grips = np.maximum(sector_ring(c, R_out + 14, R_in - 14, 145, 215), sector_ring(c, R_out + 14, R_in - 14, -35, 35))
    g_rgb = matte(grips, 30, (46, 50, 58), shine=0.45, strength=1.2)
    # fine perforation-like stitching line along the middle of each grip
    stitch = sector_ring(c, (R_out + R_in) / 2 + 5, (R_out + R_in) / 2 - 5, 145, 215) + sector_ring(c, (R_out + R_in) / 2 + 5, (R_out + R_in) / 2 - 5, -35, 35)
    g_rgb = g_rgb * (1 - 0.35 * np.clip(stitch, 0, 1)[..., None]) + 30 * np.clip(stitch, 0, 1)[..., None]
    rgb, a = over(rgb, a, g_rgb, grips)
    solid = np.maximum(solid, grips)
    # cyan centre marker at 12 o'clock
    mark = sector_ring(c, R_out + 6, R_in - 6, 262, 278)
    rgb, a = over(rgb, a, glow_color(mark, CYAN, 0.45), mark)

    # hub: dark gunmetal disc, chrome ring edge, cyan ring
    hub = disc(c, 190)
    rgb, a = over(rgb, a, chrome(hub, 20, yy, c[1] - 190, c[1] + 190, brushed=br, dark=0.95), hub)
    hub_in = disc(c, 150)
    rgb, a = over(rgb, a, matte(hub_in, 40, (34, 38, 46), shine=0.6), hub_in)
    hub_ring = ring(c, 118, 98)
    rgb, a = over(rgb, a, glow_color(hub_ring, CYAN, 0.5), hub_ring)
    solid = np.maximum(solid, hub)

    # the cornering arrow: a thick arc over the top, arrowhead pointing down the right side
    R_arc, w = 860.0, 92.0
    a0, a1 = 196.0, 318.0
    arc = sector_ring(c, R_arc + w, R_arc - w, a0, a1)
    th = math.radians(a1)
    tan = (-math.sin(th), math.cos(th))  # clockwise direction
    rad = (math.cos(th), math.sin(th))
    base_c = polar(c, R_arc, a1 - 0.5)
    hw = 215.0
    tip = (base_c[0] + tan[0] * 330, base_c[1] + tan[1] * 330)
    head = poly([(base_c[0] + rad[0] * hw, base_c[1] + rad[1] * hw), tip, (base_c[0] - rad[0] * hw, base_c[1] - rad[1] * hw)])
    arrow = np.clip(arc + head, 0, 1)
    # round tail cap
    tail = polar(c, R_arc, a0)
    arrow = np.maximum(arrow, disc(tail, w))
    ar_rgb = glow_color(arrow, CYAN, 0.5, width=34, deep=(14, 92, 196), bevel=24)
    rgb, a = add_glow(rgb, a, arrow, np.array([40, 160, 255], dtype=np.float32), 50, 0.6)
    rgb, a = over(rgb, a, ar_rgb, arrow)
    solid = np.maximum(solid, arrow)
    finish(rgb, a, size, out, solid)


# ---- SPEED ---------------------------------------------------------------------------------------
def speed(size: int, out: str):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    br = brushed_noise(7)
    c = (1360.0, 1220.0)
    R_out, R_in = 720.0, 600.0
    rgb = np.zeros((N, N, 3), dtype=np.float32)
    a = np.zeros((N, N), dtype=np.float32)
    solid = np.zeros((N, N), dtype=np.float32)

    # speed streaks on the left, tucked under the bezel (one connected silhouette)
    streaks = np.zeros((N, N), dtype=np.float32)
    for dy, length, hw in ((-330, 330, 56), (0, 450, 70), (330, 330, 56)):
        y = c[1] + dy
        x_end = c[0] - math.sqrt(max(0.0, R_out ** 2 - dy ** 2)) + 80
        x_start = x_end - length
        streaks = np.maximum(streaks, poly([(x_start, y - hw * 0.18), (x_end, y - hw), (x_end, y + hw), (x_start, y + hw * 0.18)]))
        streaks = np.maximum(streaks, disc((x_start, y), hw * 0.18))
    s_rgb = glow_color(streaks, CYAN, 0.45, width=26, deep=(14, 92, 196), bevel=18)
    # fade toward the tail: the far left end thins out
    fade = np.clip((xx - (c[0] - R_out - 420)) / 300, 0.25, 1)
    rgb, a = add_glow(rgb, a, streaks * fade, np.array([40, 160, 255], dtype=np.float32), 40, 0.5)
    rgb, a = over(rgb, a, s_rgb, streaks * fade)
    solid = np.maximum(solid, streaks * (fade > 0.7))

    # face: dark radial gradient
    face = disc(c, R_in + 4)
    d = np.sqrt((xx - c[0]) ** 2 + (yy - c[1]) ** 2) / R_in
    face_rgb = np.stack([np.full_like(d, 1.0)] * 3, axis=-1) * np.array([30, 35, 44], dtype=np.float32)
    face_rgb = face_rgb * (1.15 - 0.45 * np.clip(d, 0, 1)[..., None])
    # a faint glass sheen across the upper face
    sheen = np.clip(1 - np.abs((yy - (c[1] - 0.45 * R_in)) / (0.32 * R_in)), 0, 1) * np.clip(1 - d, 0, 1) * 26
    face_rgb = face_rgb + sheen[..., None]
    rgb, a = over(rgb, a, face_rgb, face)

    # scale: 135 deg (7:30) clockwise to 405 deg (4:30); the last quarter red
    start, sweep = 135.0, 270.0
    red_from = start + sweep * 0.72
    band = sector_ring(c, R_in - 10, R_in - 52, red_from, start + sweep)
    rgb, a = over(rgb, a, glow_color(band, RED, 0.3, width=12, deep=(170, 24, 34)), band)
    ticks_w = np.zeros((N, N), dtype=np.float32)
    ticks_r = np.zeros((N, N), dtype=np.float32)
    for i in range(0, 41):
        deg = start + sweep * i / 40
        major = i % 5 == 0
        r1 = R_in - 66
        r0 = r1 - (140 if major else 60)
        w = 24 if major else 11
        p0, p1 = polar(c, r0, deg), polar(c, r1, deg)
        nx_, ny_ = -math.sin(math.radians(deg)), math.cos(math.radians(deg))
        t = poly([(p0[0] + nx_ * w, p0[1] + ny_ * w), (p1[0] + nx_ * w, p1[1] + ny_ * w), (p1[0] - nx_ * w, p1[1] - ny_ * w), (p0[0] - nx_ * w, p0[1] - ny_ * w)])
        if deg >= red_from - 0.1:
            ticks_r = np.maximum(ticks_r, t)
        else:
            ticks_w = np.maximum(ticks_w, t)
    rgb, a = over(rgb, a, np.full((N, N, 3), 238, dtype=np.float32), ticks_w)
    rgb, a = over(rgb, a, glow_color(ticks_r, RED, 0.5, width=6, deep=(200, 40, 50)), ticks_r)

    # needle: pinned in the red (about 4 o'clock), white-hot with a cyan glow
    nd = start + sweep * 0.9
    th = math.radians(nd)
    dirv = (math.cos(th), math.sin(th))
    perp = (-dirv[1], dirv[0])
    tip = (c[0] + dirv[0] * (R_in - 40), c[1] + dirv[1] * (R_in - 40))
    tail = (c[0] - dirv[0] * 150, c[1] - dirv[1] * 150)
    needle = poly([(tail[0] + perp[0] * 52, tail[1] + perp[1] * 52), (tip[0] + perp[0] * 12, tip[1] + perp[1] * 12),
                   (tip[0] - perp[0] * 12, tip[1] - perp[1] * 12), (tail[0] - perp[0] * 52, tail[1] - perp[1] * 52)])
    rgb, a = add_glow(rgb, a, needle, np.array([40, 160, 255], dtype=np.float32), 36, 0.6)
    n_rgb = glow_color(needle, CYAN, 0.85, width=14, deep=(30, 130, 230))
    rgb, a = over(rgb, a, n_rgb, needle)

    # hub cap
    cap = disc(c, 110)
    rgb, a = over(rgb, a, chrome(cap, 30, yy, c[1] - 110, c[1] + 110, brushed=br, strength=1.4), cap)

    # bezel: thick polished chrome ring
    bez = ring(c, R_out, R_in)
    rgb, a = over(rgb, a, chrome(bez, 40, yy, c[1] - R_out, c[1] + R_out, brushed=br, strength=1.3), bez)
    # an inner lip shadow where the bezel meets the face
    lip = ring(c, R_in + 2, R_in - 26)
    rgb = rgb * (1 - 0.35 * lip[..., None] * (1 - bez[..., None]))
    solid = np.maximum(solid, disc(c, R_out))
    finish(rgb, a, size, out, solid)


# ---- INVITE --------------------------------------------------------------------------------------
def round_box_sdf(xx, yy, cx, cy, hx, hy, r):
    """Signed distance (px) to a rounded rectangle (half sizes hx, hy, corner radius r)."""
    qx = np.abs(xx - cx) - (hx - r)
    qy = np.abs(yy - cy) - (hy - r)
    outside = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2)
    return outside + np.minimum(np.maximum(qx, qy), 0) - r


def ball(xx, yy, c, r):
    """A chrome ball (a head): anti-aliased mask + exact hemisphere normals."""
    dx, dy = (xx - c[0]) / r, (yy - c[1]) / r
    q = dx * dx + dy * dy
    m = np.clip((1 - np.sqrt(q)) * r + 0.5, 0, 1).astype(np.float32)
    nz = np.sqrt(np.clip(1 - q, 1e-4, 1))
    ln = np.sqrt(dx * dx + dy * dy + nz * nz)
    return m, dx / ln, dy / ln, nz / ln


def shoulders(xx, yy, cx, bottom, a, b, p=2.6, depth=0.5):
    """A bust's shoulders: the upper half of a superellipsoid (half-width a, height b above the flat
    bottom cut) seen from the front: anti-aliased mask + the normals of its height field."""
    u = np.abs(xx - cx) / a
    v = np.clip((bottom - yy) / b, 0, None)
    f = u ** p + v ** p
    edge = (1 - f ** (1 / p)) * min(a, b)  # ~ px inside the curved edge
    m = np.clip(edge + 0.5, 0, 1) * np.clip(bottom - yy + 0.5, 0, 1)
    g = np.clip(1 - f, 1e-4, 1)
    k = depth * a * g ** (1 / p - 1)
    dhdx = -k * u ** (p - 1) * np.sign(xx - cx) / a
    dhdy = k * v ** (p - 1) / b
    nx, ny, nz = -dhdx, -dhdy, np.ones_like(dhdx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return m.astype(np.float32), nx / ln, ny / ln, nz / ln


def rim_light(nx, ny, nz, amount=1.0):
    """The set's thin cyan edge light: on the silhouette edges facing up-left."""
    facing = np.clip(-(nx * 0.8 + ny * 0.6) * 1.4, 0, 1)
    return smooth(0.62, 0.95, 1 - nz) * facing * amount


def invite(size: int, out: str, people: int = 2):
    """INVITE (lobby, replaces SHOP; user: "make it say invite - make icon for that"): one or two chrome
    head-and-shoulders busts (the back one dark gunmetal) and a bold glowing cyan plus at the upper right."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    br = brushed_noise(9)
    rgb = np.zeros((N, N, 3), dtype=np.float32)
    a = np.zeros((N, N), dtype=np.float32)
    solid = np.zeros((N, N), dtype=np.float32)
    from scipy.ndimage import distance_transform_edt as edt

    def person(cx, head_cy, r, bottom, sa, sb, dark, tint, rim):
        nonlocal rgb, a, solid
        parts = []
        sm, snx, sny, snz = shoulders(xx, yy, cx, bottom, sa, sb)
        parts.append((sm, snx, sny, snz, bottom - sb, bottom))
        hm, hnx, hny, hnz = ball(xx, yy, (cx, head_cy), r)
        parts.append((hm, hnx, hny, hnz, head_cy - r, head_cy + r))
        whole = np.zeros((N, N), dtype=np.float32)
        for m, nx, ny, nz, top, bot in parts:
            c = chrome_n(nx, ny, nz, yy, top, bot, tint=tint, brushed=br, dark=dark)
            c = c + CYAN[None, None, :] * rim_light(nx, ny, nz, rim)[..., None]
            rgb, a = over(rgb, a, np.clip(c, 0, 255), m)
            whole = np.maximum(whole, m)
        solid = np.maximum(solid, whole)
        return whole

    def separate(shape, width):
        """A dark (outline-colour) band round `shape` over whatever is drawn under it."""
        nonlocal rgb, a
        d = edt(shape < 0.5)
        band = np.clip(width + 0.5 - d, 0, 1) * (1 - shape)
        dark = np.zeros_like(rgb)
        dark[...] = np.array(OUTLINE, dtype=np.float32)
        rgb, a2 = over(rgb, a, dark, band * a)
        a = a2

    if people == 2:
        person(700.0, 905.0, 205.0, 1880.0, 400.0, 600.0, dark=0.46, tint=(0.9, 0.96, 1.08), rim=0.8)
        front_cx = 1140.0
    else:
        front_cx = 1000.0
    front = np.zeros((N, N), dtype=np.float32)
    # the front bust: drawn into its own layer first so the dark band can sit between it and the back one
    if people == 2:
        fm = np.maximum(shoulders(xx, yy, front_cx, 1880.0, 500.0, 520.0)[0], ball(xx, yy, (front_cx, 1050.0), 255.0)[0])
        separate(fm, 34)
    front = person(front_cx, 1050.0, 255.0, 1880.0, 500.0, 520.0, dark=1.0, tint=(0.97, 0.99, 1.03), rim=1.0)

    # the plus: bold, glowing cyan, upper right
    pc = (front_cx + 560.0, 860.0)
    hl, ht, rr = 290.0, 102.0, 52.0
    sd = np.minimum(round_box_sdf(xx, yy, pc[0], pc[1], hl, ht, rr), round_box_sdf(xx, yy, pc[0], pc[1], ht, hl, rr))
    plus = np.clip(0.5 - sd, 0, 1).astype(np.float32)
    separate(plus, 40)
    # its light spills onto the chrome next to it (never into the air: the halo stays inside the outline)
    spill = np.clip(gblur(plus, 70) * 1.3, 0, 1) * (1 - plus)
    rgb = np.clip(rgb + np.array([40, 160, 255], dtype=np.float32)[None, None, :] * (spill * a)[..., None] * 0.55, 0, 255)
    p_rgb = glow_color(plus, CYAN, 0.5, width=34, deep=(14, 92, 196), bevel=24)
    rgb, a = over(rgb, a, p_rgb, plus)
    solid = np.maximum(solid, plus)
    finish(rgb, a, size, out, solid)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("which", nargs="*", default=["handling", "speed"])
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "icons", "cardart"))
    ap.add_argument("--size", type=int, default=512)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for w in a.which:
        {"handling": handling, "speed": speed, "invite": invite,
         "invite1": lambda sz, o: invite(sz, o, people=1)}[w](a.size, os.path.join(a.out, w + ".png"))


if __name__ == "__main__":
    main()
