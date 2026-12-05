"""Admin Purple, the art of RUN FROM THE CIA's new exclusive paint (ADMIN PURPLE 2026-11-28; user: "do the run for rewards again ->
instead of admin green, do a different admin color -> actually a diffferent texture too let me see it", then of the three storm
candidates: "actually the purple thunder paint looks good").

    python -I "[update 2 tree/map-expansion/fixes/stage_adminpurple/tools/admin_purple_art.py" [--sheet <png>]

Nothing new is drawn or generated (Admin Green's way, backups/2026-11-20-admin-rewards/tools/admin_green_art.py):
  assets/paint/galaxy_adminpurple_tile.png               1024 px RGBA, seamless: THE TILE THE USER PICKED, byte for byte:
                                                         assets/paint/next/galaxy_adminviolet_tile.png (the storm tile of 11-07,
                                                         galaxy_adminstorm_tile.png, its blues turned violet per pixel by
                                                         build/tools/admin_next_paint_preview.py; row A of admin_next_candidates.jpg)
  assets/icons/paintbucket/bucket_galaxy_adminpurple.png 512 px RGBA: the shop bucket's paint layer with that tile baked in
                                                         (build/tools/galaxy_bucket.py's own bake, over the row's base), untinted
  assets/event/admin_purple/paint_icon_512.png           512 px RGBA: Admin Green's paint icon (assets/event/admin_green/
                                                         paint_icon_512.png, Astra) with only its greens turned to the tile's
                                                         violets (deep green -> 272 deg, the bright lime -> 300 deg, the arcs');
                                                         the steel can, the handle, the outline and the alpha untouched
Nothing is uploaded here. Keys (Shared/EventCosmetics.Images, 0 until uploaded): AdminPurpleTile, AdminPurpleBucket, AdminPurplePaintIcon.
"""
import argparse
import hashlib
import importlib.util
import os
import shutil

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", ".."))  # Roadster Escape
PAINT = os.path.join(ROOT, "assets", "paint")
KEY = "adminpurple"
BASE = (78, 8, 128)  # Config Paint "AdminPurple": the base under the tile (the tile's own dark field, about 79, 5, 130)


def load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def sha(p: str) -> str:
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()[:16]


def hsv(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    d = mx - mn
    dd = np.maximum(d, 1e-6)
    h = np.zeros_like(mx)
    m = d > 1e-6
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
        mm = i == k
        out[mm] = np.stack([a[mm], b[mm], c[mm]], -1)
    return out


def green_to_violet(im: Image.Image) -> Image.Image:
    """Only the green family (65 .. 175 deg, saturation 0.15+): its deep green (125 deg) -> 272, its bright lime (90 deg) -> 300,
    in between in step (the storm tile's turn, admin_next_paint_preview.py, for greens). Value and alpha kept."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    h, s, v = hsv(a[..., :3])
    band = (h > 65) & (h < 175) & (s > 0.15)
    k = np.clip((125.0 - h) / (125.0 - 90.0), 0, 1)  # 0 at the deep green, 1 at the lime
    nh = 272.0 + (300.0 - 272.0) * k
    a[..., :3] = rgb_of(np.where(band, nh, h), s, v)
    return Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8), "RGBA")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", default=None)
    args = ap.parse_args()

    # 1. the tile: the picked file, copied byte for byte
    src = os.path.join(PAINT, "next", "galaxy_adminviolet_tile.png")
    tp = os.path.join(PAINT, f"galaxy_{KEY}_tile.png")
    shutil.copyfile(src, tp)
    tile = Image.open(tp).convert("RGBA")
    same = np.array_equal(np.asarray(Image.open(src).convert("RGBA")), np.asarray(tile))
    print("tile", tp, tile.size, tile.mode, "sha", sha(tp), "= picked file", sha(src), "pixels equal:", same)
    green = load("admin_green_art", os.path.join(ROOT, "backups", "2026-11-20-admin-rewards", "tools", "admin_green_art.py"))
    green.BASE = BASE  # its seam_report composites over the base
    print(green.seam_report(tile))

    # 2. the bucket layer: galaxy_bucket.py's own bake over the row's base
    gb = load("galaxy_bucket", os.path.join(ROOT, "build", "tools", "galaxy_bucket.py"))
    gb.BASES[KEY] = BASE
    layer = np.asarray(Image.open(os.path.join(gb.PB, "bucket_paint.png")).convert("RGBA"), dtype=np.float32)
    bp = os.path.join(gb.PB, f"bucket_galaxy_{KEY}.png")
    gb.bake(KEY, layer).save(bp)
    print("bucket", bp, Image.open(bp).size)

    # 3. the paint's own icon: Admin Green's, its greens turned violet
    gi = Image.open(os.path.join(ROOT, "assets", "event", "admin_green", "paint_icon_512.png")).convert("RGBA")
    icon = green_to_violet(gi)
    out_dir = os.path.join(ROOT, "assets", "event", "admin_purple")
    os.makedirs(out_dir, exist_ok=True)
    ip = os.path.join(out_dir, "paint_icon_512.png")
    icon.save(ip)
    ga, ia = np.asarray(gi)[..., 3], np.asarray(icon)[..., 3]
    print("icon", ip, icon.size, "alpha equal to Admin Green's:", np.array_equal(ga, ia))


if __name__ == "__main__":
    main()
