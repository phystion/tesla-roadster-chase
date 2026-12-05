"""Recolour the approved Tesla Roadster Chase logo per word band while keeping its chrome shading
(user 2026-10-21: "make the text colors not all the same", then "make the text like reed and blue
themed like cops"). Police theme: TESLA bright white chrome, ROADSTER police-blue chrome, CHASE
red chrome, and the tail-light bar split red | blue like a light bar.

Usage: python -I build/tools/recolor_logo.py in.png out.png [police|tail]
Bands are rows of the 1254 px Codex canvas (assets/menu/logo_trc.png), found from the word gaps.
"""
import sys

import numpy as np
from PIL import Image

TESLA_END, ROADSTER_END, CHASE_END = 469, 661, 843
FEATHER = 4.0


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def chrome_tint(Lc, tint, gain=1.15, hi=3.2):
    """Mids take the tint, highlights stay near white, darks go deep."""
    return np.clip(tint * (Lc * gain) + (1 - tint) * Lc ** hi, 0, 1)


def main():
    theme = sys.argv[3] if len(sys.argv) > 3 else "police"
    src = np.asarray(Image.open(sys.argv[1]).convert("RGBA")).astype(np.float64) / 255
    rgb, alpha = src[..., :3], src[..., 3:]
    L = rgb @ np.array([0.2126, 0.7152, 0.0722])
    sat = rgb.max(-1) - rgb.min(-1)
    chrome = smooth(L, 0.16, 0.42) * (1 - smooth(sat, 0.12, 0.3))  # neutral metal, not the dark bevel
    h, w = rgb.shape[:2]
    y = np.arange(h)[:, None].astype(np.float64)
    x = np.arange(w)[None, :].astype(np.float64)
    w_tesla = 1 - smooth(y, TESLA_END - FEATHER, TESLA_END + FEATHER)
    w_road = smooth(y, TESLA_END - FEATHER, TESLA_END + FEATHER) * (1 - smooth(y, ROADSTER_END - FEATHER, ROADSTER_END + FEATHER))
    w_chase = smooth(y, ROADSTER_END - FEATHER, ROADSTER_END + FEATHER) * (1 - smooth(y, CHASE_END - FEATHER, CHASE_END + FEATHER))
    w_bar = smooth(y, CHASE_END - FEATHER, CHASE_END + FEATHER)

    Lc = L[..., None]
    white = np.clip(Lc ** 0.42 * np.array([0.96, 0.99, 1.0]) + 0.12, 0, 1)
    red = chrome_tint(Lc, np.array([1.0, 0.16, 0.19]))
    blue = chrome_tint(Lc, np.array([0.16, 0.42, 1.0]), gain=1.25, hi=3.0)

    out = rgb.copy()

    def mix(weight, colour):
        nonlocal out
        k = (weight * chrome)[..., None]
        out = out * (1 - k) + colour * k

    mix(w_tesla, white)
    if theme == "police":
        mix(w_road, blue)
    mix(w_chase, red)
    if theme == "police":
        # light bar: the right half of the red bar turns police blue (channel swap keeps the glow)
        cx = w / 2
        right = smooth(x, cx - 6, cx + 6) * w_bar
        r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
        swapped = np.stack([b * 0.55, np.clip(g * 1.4 + r * 0.22, 0, 1), r], -1)
        k = right[..., None] * np.ones_like(out)
        out = out * (1 - k) + swapped * k
    res = np.concatenate([out, alpha], -1)
    Image.fromarray(np.clip(np.rint(res * 255), 0, 255).astype(np.uint8), "RGBA").save(sys.argv[2])
    print("saved", sys.argv[2], theme)


if __name__ == "__main__":
    main()
