"""Compose a seamless galaxy paint tile from a Codex nebula PNG (model agent, 2026-10-21).

The tile is transparent between the nebula and the stars, so on the car the paint row's dark base
colour shows through (Visuals GALAXY). Everything is pasted with wrap-around, so the tile repeats
without seams. The nebula becomes a diagonal band of stretched, softened wisps (a milky-way streak)
plus one faint cloud, with dark space and stars between.

  python -I build/tools/galaxy_tile.py <nebula.png> <out.png> --base 16,10,34 [--seed 7] [--size 1024]
      [--stars 255,255,255;200,220,255] [--preview preview.png]
"""
import argparse
import random

from PIL import Image, ImageDraw, ImageFilter


def wrap_paste(canvas, img, x, y):
    """alpha_composite img onto canvas at (x, y), wrapping round all four edges."""
    w, h = canvas.size
    for dx in (-w, 0, w):
        for dy in (-h, 0, h):
            px, py = x + dx, y + dy
            if px + img.width <= 0 or py + img.height <= 0 or px >= w or py >= h:
                continue
            left, top = max(0, -px), max(0, -py)
            right, bottom = min(img.width, w - px), min(img.height, h - py)
            canvas.alpha_composite(img.crop((left, top, right, bottom)), (px + left, py + top))


def trimmed(path):
    img = Image.open(path).convert("RGBA")
    box = img.getchannel("A").point(lambda a: 255 if a > 6 else 0).getbbox()
    return img.crop(box) if box else img


def soft(src):
    """Fade the cloud's alpha toward its rim, so it melts into space instead of a round blob."""
    w, h = src.size
    grad = Image.radial_gradient("L").resize((w, h))  # 0 at the centre .. 255 at the rim
    keep = grad.point(lambda v: max(0, min(255, int(255 * (1 - (v / 255) ** 1.6)))))
    alpha = Image.composite(src.getchannel("A"), Image.new("L", (w, h), 0), keep)
    out = src.copy()
    out.putalpha(alpha)
    return out


def nebula_layer(src, size, rng):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    src = soft(src)
    angle = rng.uniform(26, 34)
    n = 6
    for k in range(n):
        t = (k + rng.uniform(-0.15, 0.15)) / n
        cx, cy = t, 0.30 + 0.62 * t + rng.uniform(-0.05, 0.05)
        scale = rng.uniform(0.42, 0.62)
        kk = size * scale / max(src.width, src.height)
        img = src.resize((max(1, int(src.width * kk * 1.45)), max(1, int(src.height * kk * 0.62))), Image.LANCZOS)
        img = img.rotate(angle + rng.uniform(-12, 12), resample=Image.BICUBIC, expand=True)
        f = rng.uniform(0.55, 0.95)
        img.putalpha(img.getchannel("A").point(lambda v, f=f: int(v * f)))
        wrap_paste(layer, img, int(cx * size - img.width / 2), int((cy % 1) * size - img.height / 2))
    img = src.resize((int(size * 0.34), int(size * 0.34)), Image.LANCZOS)
    img = img.rotate(rng.uniform(0, 360), resample=Image.BICUBIC, expand=True)
    img.putalpha(img.getchannel("A").point(lambda v: int(v * 0.5)))
    wrap_paste(layer, img, int(0.78 * size - img.width / 2), int(0.12 * size - img.height / 2))
    return layer


def star_layer(size, rng, colours):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    small = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(small)
    # many faint pin-point stars
    for _ in range(int(size * size / 1700)):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        r = rng.choice((0.6, 0.8, 1.0, 1.0, 1.3))
        c = rng.choice(colours)
        a = int(rng.uniform(120, 255))
        for dx in (-size, 0, size):
            for dy in (-size, 0, size):
                d.ellipse((x + dx - r, y + dy - r, x + dx + r, y + dy + r), fill=c + (a,))
    layer.alpha_composite(small)
    # brighter stars with a soft halo, every third with a cross flare
    for i in range(int(size / 52)):
        x, y = rng.uniform(0, size), rng.uniform(0, size)
        c = rng.choice(colours)
        halo = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        hd = ImageDraw.Draw(halo)
        hd.ellipse((24, 24, 40, 40), fill=c + (150,))
        halo = halo.filter(ImageFilter.GaussianBlur(5))
        hd = ImageDraw.Draw(halo)
        hd.ellipse((29.5, 29.5, 34.5, 34.5), fill=(255, 255, 255, 255))
        if i % 3 == 0:
            for k in range(14):
                f = int(200 * (1 - k / 14))
                hd.point([(32 + k, 32), (32 - k, 32), (32, 32 + k), (32, 32 - k)], fill=c + (f,))
        wrap_paste(layer, halo, int(x) - 32, int(y) - 32)
    return layer


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("nebula")
    ap.add_argument("out")
    ap.add_argument("--base", default="16,10,34")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--stars", default="255,255,255;205,222,255;255,236,250")
    ap.add_argument("--preview", default=None)
    a = ap.parse_args()
    rng = random.Random(a.seed)
    colours = [tuple(int(v) for v in s.split(",")) for s in a.stars.split(";")]
    src = trimmed(a.nebula)
    tile = nebula_layer(src, a.size, rng)
    tile.alpha_composite(star_layer(a.size, rng, colours))
    tile.save(a.out)
    print("saved", a.out, tile.size)
    if a.preview:
        base = tuple(int(v) for v in a.base.split(","))
        big = Image.new("RGBA", (a.size * 2, a.size * 2), base + (255,))
        for ox in (0, a.size):
            for oy in (0, a.size):
                big.alpha_composite(tile, (ox, oy))
        big.convert("RGB").resize((a.size, a.size), Image.LANCZOS).save(a.preview)
        print("preview (2x2 over the base colour)", a.preview)


if __name__ == "__main__":
    main()
