"""Split key-colour card art into two aligned layers (generalises split_paint_bucket.py).

    python -I build/tools/split_card_art.py <key.png> <out_dir> <name> [--key magenta|cyan]
        [--aspect 4:3] [--size 512] [--outline union|base|none] [--fx-solid 128] [--ratio 0.035]
        [--color 101318] [--margin 0.04] [--crop-alpha 8]

  <name>_base.png  everything that is not the key colour, neutralised where the key light spilled onto
                   it (so no magenta fringe shows under other colours), with the icon-set outline
                   (#101318, ratio x the canvas width) round the chosen silhouette, under the art
  <name>_fx.png    the key-coloured effect only, greyscale (white = full colour), so the UI tints it per
                   item with ImageLabel.ImageColor3 (or a UIGradient for rainbow / cycling items);
                   drawn over <name>_base.png

Both share one canvas: cropped to the union of the art (+ margin), centred in --aspect, scaled so the
long side is --size. Two ImageLabels of the same size and position stack exactly.
--key magenta: key = min(R, B) - G (the paint-bucket rule); cyan: key = min(G, B) - R (e.g. the engine
icon's glowing accents). --outline base keeps soft glows / flames free of the dark ring (only the solid
car and fx pixels of alpha >= --fx-solid get it); union = round everything, like the bucket.
"""
import argparse
import math
import os

import numpy as np
from PIL import Image, ImageFilter


def dilate(mask: np.ndarray, r: int) -> np.ndarray:
    h, w = mask.shape
    cs = np.zeros((h, w + 1), dtype=np.int32)
    np.cumsum(mask.astype(np.int32), axis=1, out=cs[:, 1:])
    out = np.zeros((h, w), dtype=bool)
    cols = np.arange(w)
    cache = {}
    for dy in range(-r, r + 1):
        half = int(math.floor(math.sqrt(r * r - dy * dy)))
        row = cache.get(half)
        if row is None:
            lo = np.clip(cols - half, 0, w)
            hi = np.clip(cols + half + 1, 0, w)
            row = (cs[:, hi] - cs[:, lo]) > 0
            cache[half] = row
        if dy >= 0:
            out[dy:, :] |= row[: h - dy, :]
        else:
            out[: h + dy, :] |= row[-dy:, :]
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out_dir")
    ap.add_argument("name")
    ap.add_argument("--key", default="magenta", choices=["magenta", "cyan"])
    ap.add_argument("--aspect", default="1:1")
    ap.add_argument("--size", type=int, default=512)
    ap.add_argument("--outline", default="union", choices=["union", "base", "none"])
    ap.add_argument("--fx-solid", type=int, default=128)
    ap.add_argument("--ratio", type=float, default=0.035)
    ap.add_argument("--color", default="101318")
    ap.add_argument("--margin", type=float, default=0.04)
    ap.add_argument("--crop-alpha", type=int, default=8)
    ap.add_argument("--lo", type=float, default=40, help="key value where the effect starts")
    ap.add_argument("--span", type=float, default=70, help="key range from start to full effect")
    a = ap.parse_args()

    im = Image.open(a.src).convert("RGBA")
    arr = np.asarray(im, dtype=np.float32)
    R, G, B, A = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3] / 255.0
    if a.key == "magenta":
        key = np.minimum(R, B) - G
        bright = np.maximum(R, B) / 255.0
        free = G  # the channel the key light doesn't touch
    else:
        key = np.minimum(G, B) - R
        bright = np.maximum(G, B) / 255.0
        free = R
    k = np.clip((key - a.lo) / a.span, 0, 1)
    k = np.asarray(Image.fromarray((k * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)), dtype=np.float32) / 255

    # effect layer: brightness of the key shading, the main tone ~0.92; highlights (the free channel
    # rising, i.e. toward white) stay near white
    solid = (k > 0.9) & (A > 0.5)
    ref = np.percentile(bright[solid], 70) if solid.any() else 1.0
    v = np.clip(bright / max(ref, 1e-3) * 0.92, 0, 1)
    v = np.clip(v + np.clip(free / 255.0 - 0.25, 0, 1) * 0.6, 0, 1)
    fx = np.zeros(arr.shape, dtype=np.float32)
    fx[..., 0] = fx[..., 1] = fx[..., 2] = v * 255
    fx[..., 3] = A * k * 255

    # base layer: the rest; where key light spilled (partial k) pull the colour to the free channel's grey
    base = arr.copy()
    for i in range(3):
        base[..., i] = arr[..., i] * (1 - k) + free * k
    base[..., 3] = A * (1 - k) * 255

    # crop to the union of both layers, centred in the aspect box (+ margin)
    union_a = np.maximum(base[..., 3], fx[..., 3])
    box = Image.fromarray(union_a.astype(np.uint8)).point(lambda x: 255 if x > a.crop_alpha else 0).getbbox()
    l, t, r, b = box
    aw, ah = (float(x) for x in a.aspect.split(":"))
    w, h = r - l, b - t
    m = a.margin * max(w, h)
    w2, h2 = w + 2 * m, h + 2 * m
    if w2 / h2 > aw / ah:
        h2 = w2 * ah / aw
    else:
        w2 = h2 * aw / ah
    cx, cy = (l + r) / 2, (t + b) / 2
    W, H = int(round(w2)), int(round(h2))
    ox, oy = int(round(cx - W / 2)), int(round(cy - H / 2))

    def place(x: np.ndarray) -> np.ndarray:
        c = np.zeros((H, W, 4), dtype=np.float32)
        sx0, sy0 = max(0, ox), max(0, oy)
        sx1, sy1 = min(x.shape[1], ox + W), min(x.shape[0], oy + H)
        c[sy0 - oy : sy1 - oy, sx0 - ox : sx1 - ox] = x[sy0:sy1, sx0:sx1]
        return c

    base_c, fx_c = place(base), place(fx)

    # outline (under the base art), its width a share of the final canvas width
    px = max(1, round(a.ratio * W))
    pad = px + 2
    def padded(x: np.ndarray) -> np.ndarray:
        p = np.zeros((H + 2 * pad, W + 2 * pad, 4), dtype=np.float32)
        p[pad : pad + H, pad : pad + W] = x
        return p
    base_p, fx_p = padded(base_c), padded(fx_c)
    rgb = tuple(int(a.color[i : i + 2], 16) for i in (0, 2, 4))
    base_img = Image.fromarray(np.clip(base_p, 0, 255).astype(np.uint8), "RGBA")
    if a.outline != "none":
        mask = base_p[..., 3] >= 128
        if a.outline == "union":
            mask |= fx_p[..., 3] >= 128
        else:
            mask |= fx_p[..., 3] >= a.fx_solid
        grown = dilate(mask, px)
        stroke_a = Image.fromarray((grown * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
        stroke = Image.new("RGBA", base_img.size, rgb + (0,))
        stroke.putalpha(stroke_a)
        stroke.alpha_composite(base_img)
        base_img = stroke
    fx_img = Image.fromarray(np.clip(fx_p, 0, 255).astype(np.uint8), "RGBA")

    # final size: long side = --size (premultiplied resize, so transparent edges don't darken)
    k2 = a.size / max(base_img.size)
    size = (max(1, round(base_img.width * k2)), max(1, round(base_img.height * k2)))
    os.makedirs(a.out_dir, exist_ok=True)
    for img, suffix in ((base_img, "base"), (fx_img, "fx")):
        img = img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
        p = os.path.join(a.out_dir, f"{a.name}_{suffix}.png")
        img.save(p)
        print("saved", p, img.size)


if __name__ == "__main__":
    main()
