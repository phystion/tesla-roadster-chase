"""Pre-rounded galaxy paint swatches for the garage cards (2026-10-21; user: "galaxy and the skin
animation needs to be more smooth", main: the CanvasGroup + UICorner disc renders jagged / blurry).

    python -I build/tools/galaxy_swatch.py [--size 512] [--out assets/icons/cardart]

Per galaxy key (Violet, Rose) two 512 px layers on the same canvas, drawn at 4x and downsampled so
every edge is anti-aliased in the image itself (no CanvasGroup, no UICorner clipping at runtime):
  galaxy_<key>_disc.png  the nebula disc: the paint's dark base + its seamless tile
                         (assets/paint/galaxy_<key>_tile.png, the same art the car wears), zoomed on
                         the bright band, a soft vignette toward the rim. Round and centred, so the
                         UI may turn it slowly (ImageLabel.Rotation) without any edge stepping.
  galaxy_rim.png         shared static overlay: the icon-set outline ring (#101318, 0.035 of the
                         canvas), a thin silver bevel just inside it and a soft gloss arc at the
                         upper left. Drawn over the disc and never rotated.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASES = {"Violet": (16, 10, 34), "Rose": (30, 10, 26)}  # Config.Cosmetics Paint Purple / Pink colours
SS = 4  # supersampling
OUTLINE = (16, 19, 24)  # #101318, the icon set's outline
RATIO = 0.035


def radial(n: int) -> np.ndarray:
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    c = (n - 1) / 2
    return np.sqrt((x - c) ** 2 + (y - c) ** 2)


def circle_alpha(n: int, r: float) -> np.ndarray:
    """Coverage of a disc of radius r (in supersampled px), 1-px soft edge."""
    d = radial(n)
    return np.clip(r - d + 0.5, 0, 1)


def nebula_square(key: str, n: int) -> Image.Image:
    """The tile over its base colour, zoomed so the disc shows the brightest band (wrap-around crop)."""
    tile = Image.open(os.path.join(ROOT, "assets", "paint", f"galaxy_{key.lower()}_tile.png")).convert("RGBA")
    base = Image.new("RGBA", tile.size, BASES[key] + (255,))
    base.alpha_composite(tile)
    t = np.asarray(base.convert("RGB"), dtype=np.float32)
    # brightest region: blurred luminance on a 3x3 wrapped copy
    lum = Image.fromarray(t.mean(axis=2).astype(np.uint8)).filter(ImageFilter.GaussianBlur(60))
    l = np.asarray(lum, dtype=np.float32)
    w = tile.size[0]
    span = int(w * 0.62)  # the disc shows 62% of the tile
    best, bx, by = -1.0, 0, 0
    for yy in range(0, w, 32):
        for xx in range(0, w, 32):
            cx, cy = (xx + span // 2) % w, (yy + span // 2) % w
            v = l[cy, cx]
            if v > best:
                best, bx, by = v, xx, yy
    big = Image.new("RGB", (w * 2, w * 2))
    for dx in (0, w):
        for dy in (0, w):
            big.paste(base.convert("RGB"), (dx, dy))
    crop = big.crop((bx, by, bx + span, by + span))
    return crop.resize((n, n), Image.LANCZOS)


def disc(key: str, size: int) -> Image.Image:
    n = size * SS
    r_out = n / 2 - 2 * SS
    stroke = RATIO * n
    r_disc = r_out - stroke + 1.5 * SS  # tucks under the rim's ring
    neb = np.asarray(nebula_square(key, n), dtype=np.float32)
    # soft vignette: a touch darker toward the rim (reads as a rounded chip)
    d = radial(n) / r_disc
    shade = 1 - 0.28 * np.clip(d, 0, 1) ** 3
    rgb = np.clip(neb * shade[..., None], 0, 255)
    a = circle_alpha(n, r_disc) * 255
    img = np.dstack([rgb, a]).astype(np.uint8)
    return Image.fromarray(img, "RGBA").resize((size, size), Image.LANCZOS)


def rim(size: int) -> Image.Image:
    n = size * SS
    r_out = n / 2 - 2 * SS
    stroke = RATIO * n
    d = radial(n)
    # outline ring
    ring = np.clip(r_out - d + 0.5, 0, 1) * np.clip(d - (r_out - stroke) + 0.5, 0, 1)
    out = np.zeros((n, n, 4), dtype=np.float32)
    out[..., 0], out[..., 1], out[..., 2] = OUTLINE
    out[..., 3] = ring * 255
    # thin silver bevel just inside the ring, brighter at the top-left
    r_in = r_out - stroke
    bev_w = 0.012 * n
    bev = np.clip(r_in - d + 0.5, 0, 1) * np.clip(d - (r_in - bev_w) + 0.5, 0, 1)
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    c = (n - 1) / 2
    ang = np.arctan2(y - c, x - c)  # -pi..pi, 0 = right, -pi/2 = up
    light = 0.35 + 0.65 * np.clip(np.cos(ang - np.radians(-135)), 0, 1)  # lit from the upper left
    bev_a = bev * light * 0.85
    # soft gloss arc: a crescent near the upper-left rim
    g_center = (c - 0.16 * n, c - 0.18 * n)
    gd = np.sqrt((x - g_center[0]) ** 2 + (y - g_center[1]) ** 2)
    gloss = np.clip(1 - gd / (0.42 * n), 0, 1) ** 2.2 * np.clip((r_in - d) / (0.02 * n), 0, 1)
    hole = np.sqrt((x - (c - 0.06 * n)) ** 2 + (y - (c - 0.06 * n)) ** 2)
    gloss *= np.clip((hole - 0.30 * n) / (0.06 * n), 0, 1)  # keep only the crescent
    gloss_a = gloss * 0.30
    # composite bevel + gloss (white) over the ring (dark)
    white_a = np.clip(bev_a + gloss_a, 0, 1)
    ring_a = out[..., 3] / 255
    a = white_a + ring_a * (1 - white_a)
    for i in range(3):
        out[..., i] = np.where(a > 0, (255 * white_a + out[..., i] * ring_a * (1 - white_a)) / np.maximum(a, 1e-6), 0)
    out[..., 3] = a * 255
    img = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")
    return img.convert("RGBa").resize((size, size), Image.LANCZOS).convert("RGBA")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--size", type=int, default=512)
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "icons", "cardart"))
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    for key in BASES:
        p = os.path.join(a.out, f"galaxy_{key.lower()}_disc.png")
        disc(key, a.size).save(p)
        print("saved", p)
    p = os.path.join(a.out, "galaxy_rim.png")
    rim(a.size).save(p)
    print("saved", p)


if __name__ == "__main__":
    main()
