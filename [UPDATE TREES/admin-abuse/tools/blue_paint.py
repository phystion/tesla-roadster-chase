"""Admin Abuse's run prize, "Admin Blue", as a moving paint (2026-11-06, user: "for the end paint 50k paint that should be a moving rare
texture, but make it say EXCLUSIVE instead of 50k. and have it have a cool blue color").

    python -I "[UPDATE TREES]/admin-abuse/tools/blue_paint.py" [--seed 23] [--preview-dir <dir>]

Makes, like the game's own moving paints (Visuals GALAXY, MenuKit.BucketGalaxy):
  assets/paint/galaxy_adminblue_tile.png           a seamless 1024 px RGBA tile: the Aurora paint's continuous curtains
                                                   (build/tools/aurora_tile.py, the same method) in cool blues only: an
                                                   ice-white edge, cyan, electric blue, royal blue, a touch of indigo at
                                                   the top, a blue haze between; Visuals drifts it over the row's base colour
  assets/icons/paintbucket/bucket_galaxy_adminblue.png
                                                   the shop bucket's paint layer filled with that tile
                                                   (build/tools/galaxy_bucket.py's own bake), drawn untinted over the can
Previews (2 x 2 tiles over the base colour; the bucket on the can) go to --preview-dir.
"""
import argparse
import importlib.util
import math
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))  # Roadster Escape
BASE = (8, 24, 78)  # the paint row's base colour (Config.Cosmetics Paint "Blaze"): deep blue under the tile


def load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def tile(n: int, seed: int, aur) -> Image.Image:
    rng = np.random.default_rng(seed)
    xs = (np.arange(n) + 0.5) / n
    X, Y = np.meshgrid(xs, xs)

    def c(r, g, b):
        return np.array([r, g, b], dtype=np.float64) / 255

    core, cyan, blue, royal, indigo = c(205, 242, 255), c(50, 205, 255), c(45, 125, 255), c(60, 75, 240), c(105, 85, 255)
    light = np.zeros((n, n, 3))
    bands = 4
    for i in range(bands):
        y0 = (i + rng.uniform(0.35, 0.65)) / bands
        k1, k2 = 1, int(rng.integers(2, 4))
        edge = (y0 + rng.uniform(0.035, 0.06) * np.sin(2 * math.pi * (k1 * X + rng.uniform(0, 1)))
                + rng.uniform(0.012, 0.025) * np.sin(2 * math.pi * (k2 * X + rng.uniform(0, 1))))
        d = (edge - Y + 0.5) % 1.0 - 0.5
        height = rng.uniform(0.32, 0.42)
        colh = height * (0.5 + 0.5 * (0.5 + 0.5 * aur.periodic_noise(X[0], rng, 30, 140, 24)))[None, :]
        up = np.clip(d / colh, 0, None)
        fine = 0.5 + 0.5 * aur.periodic_noise(X[0], rng, 24, 110, 20)[None, :]
        folds = 0.5 + 0.5 * aur.periodic_noise(X[0], rng, 3, 9, 6)[None, :]
        along = 0.72 + 0.28 * aur.periodic_noise(X[0], rng, 1, 3, 3)[None, :]
        rayness = np.clip(up * 1.6, 0, 1)
        rays = (1 - rayness) + rayness * (0.25 + 0.75 * fine)
        curtain = np.exp(-(up ** 1.25) * 2.3) * (d >= 0) * rays * (0.4 + 0.6 * folds) * along
        ribbon = 0.75 * np.exp(-(((d - 0.018) / 0.03) ** 2)) * (0.55 + 0.45 * folds) * along
        under = 0.45 * np.exp(-((np.clip(-d, 0, None) / 0.035) ** 2)) * (d < 0) * along
        inten = curtain + ribbon + under
        # up the curtain: ice at the edge -> cyan -> electric blue -> royal -> indigo; every other curtain leans royal
        lean = 0.22 if i % 2 else 0.0
        t = np.clip(up + lean, 0, 1)[..., None]
        col = np.where(t < 0.1, core + (cyan - core) * (t / 0.1),
                       np.where(t < 0.38, cyan + (blue - cyan) * ((t - 0.1) / 0.28),
                                np.where(t < 0.7, blue + (royal - blue) * ((t - 0.38) / 0.32),
                                         royal + (indigo - royal) * np.clip((t - 0.7) / 0.3, 0, 1))))
        light += col * inten[..., None]
    glow = aur.wrap_blur(light, 7.0)
    light = light * 0.8 + glow * 0.6
    hz = 0.5 + 0.5 * aur.periodic_noise(X[0], rng, 1, 3, 3)[None, :] * np.cos(2 * math.pi * (Y + rng.uniform(0, 1)))
    haze_col = blue[None, None, :] * (1 - hz[..., None]) + royal[None, None, :] * hz[..., None]
    haze = 0.26 + 0.1 * (0.5 + 0.5 * np.sin(2 * math.pi * (2 * X + 3 * Y)))
    light = 1 - np.exp(-light * 1.25)
    lum = light.max(axis=2)
    rgb = light + haze_col * haze[..., None] * (1 - np.clip(lum, 0, 1))[..., None]
    alpha = np.clip(0.5 + 0.8 * np.clip(lum, 0, 1), 0, 1)
    stars = np.zeros((n, n))
    for _ in range(int(n * n / 9000)):
        sx, sy = rng.integers(0, n), rng.integers(0, n)
        stars[sy % n, sx % n] = rng.uniform(0.5, 1.0)
    stars = aur.wrap_blur(stars, 0.7) * 6
    dim = 1 - np.clip(lum * 1.6, 0, 1)
    rgb += (stars * dim)[..., None] * np.array([0.85, 0.95, 1.0])[None, None, :]
    alpha = np.clip(alpha + stars * dim * 0.6, 0, 1)
    rgb = np.clip(rgb, 0, 1)
    return Image.fromarray((np.dstack([rgb, alpha]) * 255 + 0.5).astype(np.uint8), "RGBA")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=23)
    ap.add_argument("--size", type=int, default=1024)
    ap.add_argument("--preview-dir", default=None)
    a = ap.parse_args()
    aur = load("aurora_tile", os.path.join(ROOT, "build", "tools", "aurora_tile.py"))
    img = tile(a.size, a.seed, aur)
    out = os.path.join(ROOT, "assets", "paint", "galaxy_adminblue_tile.png")
    img.save(out)
    al = np.asarray(img)[..., 3] / 255
    print("tile", out, img.size, "alpha min/mean", round(float(al.min()), 3), round(float(al.mean()), 3))
    # the bucket's paint layer, by galaxy_bucket.py's own bake (it reads assets/paint/galaxy_<key>_tile.png over BASES[key])
    gb = load("galaxy_bucket", os.path.join(ROOT, "build", "tools", "galaxy_bucket.py"))
    gb.BASES["adminblue"] = BASE
    paint = np.asarray(Image.open(os.path.join(gb.PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    bk = gb.bake("adminblue", paint)
    bout = os.path.join(gb.PB, "bucket_galaxy_adminblue.png")
    bk.save(bout)
    print("bucket", bout, bk.size)
    if a.preview_dir:
        os.makedirs(a.preview_dir, exist_ok=True)
        n = a.size
        big = Image.new("RGBA", (n * 2, n * 2), BASE + (255,))
        for ox in (0, n):
            for oy in (0, n):
                big.alpha_composite(img, (ox, oy))
        p1 = os.path.join(a.preview_dir, "adminblue_tile_2x2.png")
        big.convert("RGB").resize((n, n), Image.LANCZOS).save(p1)
        body = Image.open(os.path.join(gb.PB, "bucket_body.png")).convert("RGBA")
        can = body.copy()
        can.alpha_composite(bk)
        sheet = Image.new("RGBA", (body.width + 260, body.height), (22, 26, 33, 255))
        sheet.alpha_composite(can, (0, 0))
        for j, s in enumerate((96, 68, 46)):
            sheet.alpha_composite(can.resize((s, s), Image.LANCZOS), (body.width + 20 + (j % 2) * 110, 30 + j * 120))
        p2 = os.path.join(a.preview_dir, "adminblue_bucket.png")
        sheet.convert("RGB").save(p2)
        print("previews", p1, p2)


if __name__ == "__main__":
    main()
