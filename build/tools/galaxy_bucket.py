"""Galaxy paint buckets (2026-10-21, user: "make the 2 last galaxy and other crate in a bucket").

    python -I build/tools/galaxy_bucket.py [--preview preview.png]

The paint bucket's paint layer (assets/icons/paintbucket/bucket_paint.png, uploaded as
NC_TRC_Icon_PaintBucket_Paint 121741065889829) filled with each galaxy skin's own seamless nebula tile
(assets/paint/galaxy_<key>_tile.png over the paint row's dark base colour: the art the car wears)
instead of a flat tint. Same 512 px canvas and alpha as the paint layer, so the UI draws it over the
same can (NC_TRC_Icon_PaintBucket_Body 122253967811150) exactly where the tinted paint goes, UNTINTED.

Mapping: across the paint surface the tile is foreshortened (half height, the surface is seen at an
angle); down the drip it is stretched (the paint runs). The paint layer's own greyscale is the
shading (the main tone ~0.91 = full colour; the darker far rim, brighter highlights turn white).
Out: assets/icons/paintbucket/bucket_galaxy_violet.png, bucket_galaxy_rose.png
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PB = os.path.join(ROOT, "assets", "icons", "paintbucket")
BASES = {"violet": (16, 10, 34), "rose": (30, 10, 26)}  # Config.Cosmetics Paint Purple / Pink colours


def tile_rgb(key: str) -> np.ndarray:
    tile = Image.open(os.path.join(ROOT, "assets", "paint", f"galaxy_{key}_tile.png")).convert("RGBA")
    base = Image.new("RGBA", tile.size, BASES[key] + (255,))
    base.alpha_composite(tile)
    return np.asarray(base.convert("RGB"), dtype=np.float32)


def brightest(t: np.ndarray, span: int) -> tuple:
    """Top-left of the span x span window (wrapping) whose centre is the brightest blurred spot."""
    n = t.shape[0]
    lum = Image.fromarray(t.mean(axis=2).astype(np.uint8)).filter(ImageFilter.GaussianBlur(50))
    l = np.asarray(lum, dtype=np.float32)
    y, x = np.unravel_index(np.argmax(l), l.shape)
    return (x - span // 2) % n, (y - span // 2) % n


def bake(key: str, paint: np.ndarray) -> Image.Image:
    A = paint[..., 3]
    S = paint[..., 0] / 255.0
    h, w = A.shape
    ys, xs = np.nonzero(A > 128)
    # the surface ellipse: the widest rows; its front (lower) edge is where the width collapses
    x0, x1 = xs.min(), xs.max()
    cx, W = (x0 + x1) / 2, x1 - x0
    rows = [(y, (A[y] > 128).sum()) for y in range(h)]
    top = ys.min()
    front = max(y for y, c in rows if c > W * 0.45)  # last row still at least ~half the surface width
    cy = (top + front) / 2

    t = tile_rgb(key)
    n = t.shape[0]
    span = int(n * 0.55)  # tile pixels across the surface width
    ox, oy = brightest(t, span)
    k = span / W  # tile px per canvas px, across
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx - cx) * k + span / 2
    v_surf = (yy - cy) * k * 2.0 + span / 2  # foreshortened: the surface is seen at an angle
    v_front = (front - cy) * k * 2.0 + span / 2
    v_drip = v_front + (yy - front) * k * 0.45  # down the drip: stretched, the paint runs
    v = np.where(yy <= front, v_surf, v_drip)
    ui = ((u + ox).astype(np.int64)) % n
    vi = ((v + oy).astype(np.int64)) % n
    tex = t[vi, ui]
    # a touch brighter and richer so the nebula reads at card size
    lum = tex.mean(axis=2, keepdims=True)
    tex = np.clip(lum + (tex - lum) * 1.18, 0, 255) * 1.12

    shade = np.clip(S / 0.91, 0, 1.15)
    rgb = tex * np.clip(shade, 0, 1)[..., None] ** 1.15
    hi = np.clip((S - 0.935) / 0.05, 0, 1)[..., None] * 0.55  # the paint's own specular highlights
    rgb = rgb * (1 - hi) + 255 * hi
    # colour only where the paint is (plus a few px of bleed for clean edges when scaled)
    near = np.asarray(Image.fromarray(((A > 0) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(13)), dtype=np.float32) > 0
    rgb = rgb * near[..., None]
    out = np.dstack([np.clip(rgb, 0, 255), A]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default=None)
    a = ap.parse_args()
    paint = np.asarray(Image.open(os.path.join(PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    body = Image.open(os.path.join(PB, "bucket_body.png")).convert("RGBA")
    made = []
    for key in BASES:
        img = bake(key, paint)
        p = os.path.join(PB, f"bucket_galaxy_{key}.png")
        img.save(p)
        print("saved", p, img.size)
        made.append(img)
    if a.preview:
        sheet = Image.new("RGBA", (1100, 700), (22, 26, 33, 255))
        for i, img in enumerate(made):
            c = body.copy()
            c.alpha_composite(img)
            sheet.alpha_composite(c, (20 + i * 540, 10))
            for j, s in enumerate((68, 58, 46)):
                sheet.alpha_composite(c.resize((s, s), Image.LANCZOS), (40 + i * 540 + j * 90, 560))
        sheet.convert("RGB").save(a.preview)
        print("preview", a.preview)


if __name__ == "__main__":
    main()
