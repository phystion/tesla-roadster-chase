"""A LOOK at the next Admin Abuse exclusive paint (2026-11-28, user: "do the run for rewards again -> instead of admin green, do a
different admin color -> actually a diffferent texture too let me see it"). Nothing is uploaded or wired here.

    python -I build/tools/admin_next_paint_preview.py

The texture: STORM (crackling electric arcs), the tile made on 2026-11-07 as one of Admin Blue's three candidates and never used
(Admin Blue took the hex field, Admin Green the circuit board; Admin Gold has the money weave). Its blues are turned to each
candidate colour pixel by pixel (hue only: shape, shading and alpha kept, so the tile stays seamless), and so are the two car
renders made with it then. Writes assets/paint/next/galaxy_admin<key>_tile.png, ..._car_front.png, ..._car_rear.png and the
sheet assets/paint/admin_next_candidates.jpg.
"""
import colorsys
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PAINT = os.path.join(ROOT, "assets", "paint")
OUT = os.path.join(PAINT, "next")
# key, name, the hue the tile's deep blue (222 deg) goes to, the hue its cyan arcs (195 deg) go to, saturation x, value x
CANDS = [
    ("violet", "ADMIN VIOLET", 272.0, 300.0, 1.0, 1.0),
    ("crimson", "ADMIN CRIMSON", 352.0, 18.0, 1.0, 1.0),
    ("ember", "ADMIN EMBER", 18.0, 44.0, 1.0, 1.05),
]


def hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    dd = np.maximum(d, 1e-6)
    h = np.where(m & (mx == r), ((g - b) / dd) % 6, h)
    h = np.where(m & (mx == g) & (mx != r), (b - r) / dd + 2, h)
    h = np.where(m & (mx == b) & (mx != r) & (mx != g), (r - g) / dd + 4, h)
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h * 60, s, mx


def rgb_of(h, s, v):
    h = (h % 360) / 60
    i = np.floor(h).astype(int) % 6
    f = h - np.floor(h)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = i == k
        out[m] = np.stack([a[m], b[m], c[m]], -1)
    return out


def turn(im: Image.Image, deep: float, arc: float, sx: float, vx: float) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    h, s, v = hsv(a[..., :3])
    # only the blue family (cyan 170 .. indigo 265): the car's red tail lamp, grey rims and glass stay as they are
    band = (h > 165) & (h < 270) & (s > 0.12)
    k = np.clip((222.0 - h) / (222.0 - 195.0), 0, 1)  # 0 at the deep blue, 1 at the cyan arcs
    d0 = (deep - 222.0 + 540) % 360 - 180
    d1 = (arc - 195.0 + 540) % 360 - 180
    nh = h + d0 + (d1 - d0) * k
    out = rgb_of(np.where(band, nh, h), np.clip(np.where(band, s * sx, s), 0, 1), np.clip(np.where(band, v * vx, v), 0, 1))
    a[..., :3] = out
    return Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8), "RGBA")


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    src = {n: Image.open(os.path.join(PAINT, "galaxy_adminstorm_%s.png" % n)) for n in ("tile", "car_front", "car_rear")}
    rows = []
    for key, name, deep, arc, sx, vx in CANDS:
        made = {}
        for n, im in src.items():
            made[n] = turn(im, deep, arc, sx, vx)
            made[n].save(os.path.join(OUT, "galaxy_admin%s_%s.png" % (key, n)))
        base = np.asarray(made["tile"].convert("RGB")).reshape(-1, 3)
        dark = base[base.sum(1) < np.percentile(base.sum(1), 40)].mean(0)
        rows.append((name, made, tuple(int(x) for x in dark)))
        print(name, "base about", tuple(int(x) for x in dark))
    T, CW, CH, PAD, HEAD = 400, 708, 400, 16, 40
    sheet = Image.new("RGB", (PAD * 4 + T + CW * 2, (CH + HEAD + PAD) * len(rows) + PAD), (20, 23, 28))
    dr = ImageDraw.Draw(sheet)
    font = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 24)
    for i, (name, made, _) in enumerate(rows):
        y = PAD + i * (CH + HEAD + PAD)
        dr.text((PAD, y + 4), "%s  %s: storm arcs" % ("ABC"[i], name), fill=(236, 240, 246), font=font)
        y += HEAD
        tile = made["tile"].convert("RGB")
        two = Image.new("RGB", (tile.width * 2, tile.height * 2))
        for dx in (0, 1):
            for dy in (0, 1):
                two.paste(tile, (dx * tile.width, dy * tile.height))
        sheet.paste(two.resize((T, T), Image.LANCZOS), (PAD, y))
        for j, n in enumerate(("car_front", "car_rear")):
            car = made[n].convert("RGB")
            k = min(CW / car.width, CH / car.height)
            car = car.resize((int(car.width * k), int(car.height * k)), Image.LANCZOS)
            sheet.paste(car, (PAD * 2 + T + j * (CW + PAD) + (CW - car.width) // 2, y + (CH - car.height) // 2))
    out = os.path.join(PAINT, "admin_next_candidates.jpg")
    sheet.save(out, quality=90)
    print("sheet", out, sheet.size)


if __name__ == "__main__":
    main()
