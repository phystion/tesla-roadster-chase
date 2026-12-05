"""Aurora paint tile (economy agent, 2026-10-23; user: "Rework the aurora paint texture into
continuous curtains"): a seamless 1024 px RGBA tile of continuous aurora curtains that flow across
the whole tile, with no separate blobs and no big black gaps.

    python -I build/tools/aurora_tile.py [--out assets/paint/galaxy_aurora_tile.png] [--preview p.png]
        [--size 1024] [--seed 11]

Every curtain is a band whose bright lower edge follows a wavy line made of whole-period sines, so the
tile wraps left / right; band distances are measured modulo the tile height, so it wraps top / bottom.
Above the edge the light rises as vertical rays (a periodic streak pattern) and shifts from a white-mint
core through teal / green to violet. Between the bands a soft teal-violet haze keeps the tile covered
(the paint row's dark base colour {8, 12, 22} still shows through it, darkened). Blur and star specks
wrap round the edges too. Colours: teal 28EBBE, mint green 5AFF78, violet 965FFF (Config.AnimPalettes).
"""
import argparse
import math
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASE = (8, 12, 22)  # Config.Cosmetics Paint "Aurora"


def wrap_blur(a: np.ndarray, sigma: float) -> np.ndarray:
    """Gaussian blur that wraps round every edge (FFT), for one or more channels."""
    n = a.shape[0]
    f = np.fft.fftfreq(n)
    g = np.exp(-2 * (math.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    if a.ndim == 2:
        return np.real(np.fft.ifft2(np.fft.fft2(a) * g))
    return np.stack([np.real(np.fft.ifft2(np.fft.fft2(a[..., c]) * g)) for c in range(a.shape[2])], axis=-1)


def periodic_noise(x: np.ndarray, rng: np.random.Generator, lo: int, hi: int, n: int) -> np.ndarray:
    """Sum of whole-period sines (frequencies lo..hi): wraps at x = 0 / 1. Range about -1..1."""
    out = np.zeros_like(x)
    for _ in range(n):
        k = rng.integers(lo, hi + 1)
        out += rng.uniform(0.4, 1.0) * np.sin(2 * math.pi * (k * x + rng.uniform(0, 1)))
    return out / max(1e-6, np.abs(out).max())


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(ROOT, "assets", "paint", "galaxy_aurora_tile.png"))
    ap.add_argument("--preview", default=None)
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--seed", type=int, default=11)
    a = ap.parse_args()
    n = a.size
    rng = np.random.default_rng(a.seed)
    xs = (np.arange(n) + 0.5) / n
    X, Y = np.meshgrid(xs, xs)  # Y grows downward in the image

    core = np.array([150, 255, 210], dtype=np.float64) / 255  # mint edge (never white)
    teal = np.array([40, 235, 190], dtype=np.float64) / 255
    green = np.array([90, 255, 120], dtype=np.float64) / 255
    violet = np.array([150, 95, 255], dtype=np.float64) / 255
    magenta = np.array([200, 80, 255], dtype=np.float64) / 255

    light = np.zeros((n, n, 3))
    bands = 4
    for i in range(bands):
        y0 = (i + rng.uniform(0.35, 0.65)) / bands
        # the lower edge: long, gentle whole-period waves so it joins itself across the tile
        k1, k2 = 1, int(rng.integers(2, 4))
        edge = (y0 + rng.uniform(0.035, 0.06) * np.sin(2 * math.pi * (k1 * X + rng.uniform(0, 1)))
                + rng.uniform(0.012, 0.025) * np.sin(2 * math.pi * (k2 * X + rng.uniform(0, 1))))
        # signed distance above the edge (positive = up the curtain), wrapped to -0.5..0.5
        d = (edge - Y + 0.5) % 1.0 - 0.5
        height = rng.uniform(0.32, 0.42)  # tall: each curtain reaches past the next band's edge
        # every ray column has its own height, so the rays end at different heights (no barcode)
        colh = height * (0.5 + 0.5 * (0.5 + 0.5 * periodic_noise(X[0], rng, 30, 140, 24)))[None, :]
        up = np.clip(d / colh, 0, None)
        # slow folds brighten / dim stretches of the curtain; fine rays only show higher up
        fine = 0.5 + 0.5 * periodic_noise(X[0], rng, 24, 110, 20)[None, :]
        folds = 0.5 + 0.5 * periodic_noise(X[0], rng, 3, 9, 6)[None, :]
        along = 0.72 + 0.28 * periodic_noise(X[0], rng, 1, 3, 3)[None, :]
        rayness = np.clip(up * 1.6, 0, 1)  # 0 at the ribbon, 1 up the curtain
        rays = (1 - rayness) + rayness * (0.25 + 0.75 * fine)
        curtain = np.exp(-(up ** 1.25) * 2.3) * (d >= 0) * rays * (0.4 + 0.6 * folds) * along
        # the luminous ribbon just above the edge, and a soft fall below it
        ribbon = 0.75 * np.exp(-(((d - 0.018) / 0.03) ** 2)) * (0.55 + 0.45 * folds) * along
        under = 0.45 * np.exp(-((np.clip(-d, 0, None) / 0.035) ** 2)) * (d < 0) * along
        inten = curtain + ribbon + under
        # colour up the curtain: mint at the edge -> teal -> green -> violet -> magenta at the top;
        # every other curtain leans violet so the colours mix across the tile
        lean = 0.25 if i % 2 else 0.0
        t = np.clip(up + lean, 0, 1)[..., None]
        col = np.where(t < 0.1, core + (teal - core) * (t / 0.1),
                       np.where(t < 0.38, teal + (green - teal) * ((t - 0.1) / 0.28),
                                np.where(t < 0.7, green + (violet - green) * ((t - 0.38) / 0.32),
                                         violet + (magenta - violet) * np.clip((t - 0.7) / 0.3, 0, 1))))
        light += col * inten[..., None]

    # soft glow round everything, wrapped
    glow = wrap_blur(light, 7.0)
    light = light * 0.8 + glow * 0.6
    # haze between the curtains: teal / violet mist, so there are no big empty gaps
    hz = 0.5 + 0.5 * periodic_noise(X[0], rng, 1, 3, 3)[None, :] * np.cos(2 * math.pi * (Y + rng.uniform(0, 1)))
    haze_col = teal[None, None, :] * (1 - hz[..., None]) + violet[None, None, :] * hz[..., None]
    haze = 0.24 + 0.1 * (0.5 + 0.5 * np.sin(2 * math.pi * (2 * X + 3 * Y)))
    # tone map (keeps the colours saturated instead of clipping to white)
    light = 1 - np.exp(-light * 1.25)
    lum = light.max(axis=2)
    rgb = light + haze_col * haze[..., None] * (1 - np.clip(lum, 0, 1))[..., None]
    alpha = np.clip(0.5 + 0.8 * np.clip(lum, 0, 1), 0, 1)

    # a few pin-point stars in the dimmer parts (wrapped, tiny)
    stars = np.zeros((n, n))
    for _ in range(int(n * n / 9000)):
        sx, sy = rng.integers(0, n), rng.integers(0, n)
        stars[sy % n, sx % n] = rng.uniform(0.5, 1.0)
    stars = wrap_blur(stars, 0.7) * 6
    dim = 1 - np.clip(lum * 1.6, 0, 1)
    rgb += (stars * dim)[..., None]
    alpha = np.clip(alpha + stars * dim * 0.6, 0, 1)

    rgb = np.clip(rgb, 0, 1)
    img = Image.fromarray((np.dstack([rgb, alpha]) * 255 + 0.5).astype(np.uint8), "RGBA")
    img.save(a.out)
    print("saved", a.out, img.size, "alpha min/mean", round(float(alpha.min()), 3), round(float(alpha.mean()), 3))
    if a.preview:
        big = Image.new("RGBA", (n * 2, n * 2), BASE + (255,))
        for ox in (0, n):
            for oy in (0, n):
                big.alpha_composite(img, (ox, oy))
        big.convert("RGB").resize((n, n), Image.LANCZOS).save(a.preview)
        print("preview (2x2 over the base colour)", a.preview)


if __name__ == "__main__":
    main()
