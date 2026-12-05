"""Split a Codex paint-bucket icon (paint drawn in key magenta #FF00FF) into two aligned layers.

python -I build/tools/split_paint_bucket.py key.png out_dir [--ratio 0.035] [--color 101318] [--size 512]

  bucket_body.png   the can + handle, plus the icon-set outline around the WHOLE silhouette (can
                    and paint drip), with the paint area cut out
  bucket_paint.png  the paint surface + drip only, greyscale (white = full colour) so the UI tints
                    it per paint with ImageLabel.ImageColor3; drawn over bucket_body

Both are the same canvas size and position, so two ImageLabels of the same size stack exactly.
The outline matches the shop icons (add_stroke.py ratio 0.035, #101318, keep-size).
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
    for dy in range(-r, r + 1):
        half = int(math.floor(math.sqrt(r * r - dy * dy)))
        lo = np.clip(cols - half, 0, w)
        hi = np.clip(cols + half + 1, 0, w)
        row = (cs[:, hi] - cs[:, lo]) > 0
        if dy >= 0:
            out[dy:, :] |= row[: h - dy, :]
        else:
            out[: h + dy, :] |= row[-dy:, :]
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("out_dir")
    ap.add_argument("--ratio", type=float, default=0.035)
    ap.add_argument("--color", default="101318")
    ap.add_argument("--size", type=int, default=512)
    a = ap.parse_args()

    im = Image.open(a.src).convert("RGBA")
    # trim to the subject with a small margin, square canvas
    box = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    l, t, r, b = box
    side = max(r - l, b - t)
    m = int(side * 0.04)
    cx, cy = (l + r) // 2, (t + b) // 2
    half = side // 2 + m
    sq = Image.new("RGBA", (2 * half, 2 * half), (0, 0, 0, 0))
    sq.alpha_composite(im.crop((cx - half, cy - half, cx + half, cy + half)))
    im = sq

    arr = np.asarray(im, dtype=np.float32)
    R, G, B, A = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3] / 255.0
    # magenta-ness: red and blue both well above green
    key = np.minimum(R, B) - G
    k = np.clip((key - 40) / 70, 0, 1)
    k = np.asarray(Image.fromarray((k * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)), dtype=np.float32) / 255

    # paint layer: brightness of the magenta shading, normalised so the main tone is ~0.92
    bright = np.maximum(R, B) / 255.0
    ref = np.percentile(bright[k > 0.9], 70) if (k > 0.9).any() else 1.0
    v = np.clip(bright / max(ref, 1e-3) * 0.92, 0, 1)
    # highlights (where green rises too) stay near white
    v = np.clip(v + np.clip(G / 255.0 - 0.25, 0, 1) * 0.6, 0, 1)
    paint = np.zeros(arr.shape, dtype=np.float32)
    paint[..., 0] = paint[..., 1] = paint[..., 2] = v * 255
    paint[..., 3] = A * k * 255

    body = arr.copy()
    body[..., 3] = A * (1 - k) * 255

    # outline round the whole silhouette, under the body
    w0 = im.size[0]
    px = max(1, round(a.ratio * w0))
    pad = px + 2
    n = w0 + 2 * pad

    def padded(x: np.ndarray) -> np.ndarray:
        p = np.zeros((n, n, 4), dtype=np.float32)
        p[pad : pad + w0, pad : pad + w0] = x
        return p

    full_a = padded(arr)[..., 3]
    grown = dilate(full_a >= 128, px)
    stroke_a = np.asarray(Image.fromarray((grown * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), dtype=np.float32)
    rgb = [int(a.color[i : i + 2], 16) for i in (0, 2, 4)]
    stroke = Image.new("RGBA", (n, n), tuple(rgb) + (0,))
    stroke.putalpha(Image.fromarray(stroke_a.astype(np.uint8)))
    body_img = Image.fromarray(padded(body).astype(np.uint8), "RGBA")
    stroke.alpha_composite(body_img)
    paint_img = Image.fromarray(padded(paint).astype(np.uint8), "RGBA")

    os.makedirs(a.out_dir, exist_ok=True)
    for img, name in ((stroke, "bucket_body.png"), (paint_img, "bucket_paint.png")):
        img = img.convert("RGBa").resize((a.size, a.size), Image.LANCZOS).convert("RGBA")
        img.save(os.path.join(a.out_dir, name))
        print("saved", name, img.size)


if __name__ == "__main__":
    main()
