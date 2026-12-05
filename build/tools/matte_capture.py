"""Two-background matting of a ViewportFrame capture (ART agent, 2026-10-21).

    python -I build/tools/matte_capture.py <black.png> <white.png> <out.png> --rect x,y,w,h [--size 512]

The same render captured over a black and over a white ViewportFrame background (art_render_client.lua):
  alpha  = 1 - (white - black) / 255      (per channel, averaged; exact for anything drawn over the bg)
  colour = black / alpha                  (un-premultiplied)
Crops the ViewportFrame rect, trims to the subject (+ margin), keeps the aspect of the rect and saves
an RGBA PNG whose long side is --size.
"""
import argparse

import numpy as np
from PIL import Image


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("black")
    ap.add_argument("white")
    ap.add_argument("out")
    ap.add_argument("--rect", required=True, help="x,y,w,h of the ViewportFrame in the capture")
    ap.add_argument("--size", type=int, default=0, help="0 = keep the crop size")
    ap.add_argument("--inset", type=int, default=2, help="px trimmed off each rect edge (AA seams)")
    a = ap.parse_args()
    x, y, w, h = (int(round(float(v))) for v in a.rect.split(","))
    i = a.inset
    box = (x + i, y + i, x + w - i, y + h - i)
    B = np.asarray(Image.open(a.black).convert("RGB").crop(box), dtype=np.float32)
    W = np.asarray(Image.open(a.white).convert("RGB").crop(box), dtype=np.float32)
    alpha = 1 - np.clip((W - B).mean(axis=2) / 255.0, 0, 1)
    alpha[alpha < 0.02] = 0
    col = np.where(alpha[..., None] > 0, B / np.maximum(alpha[..., None], 1e-3), 0)
    rgba = np.dstack([np.clip(col, 0, 255), alpha * 255]).astype(np.uint8)
    img = Image.fromarray(rgba, "RGBA")
    if a.size:
        k = a.size / max(img.size)
        img = img.convert("RGBa").resize((round(img.width * k), round(img.height * k)), Image.LANCZOS).convert("RGBA")
    img.save(a.out)
    print("saved", a.out, img.size, "alpha>0.5:", int((np.asarray(img)[..., 3] > 127).sum()))


if __name__ == "__main__":
    main()
