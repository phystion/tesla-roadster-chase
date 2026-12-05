"""Admin Red, the MONEY RUN's group reward as a prize's picture (ADMIN RED 2026-11-28; user: "for the group reward admin abuse item ->
just give me a different color trail for it a special one like the admin trail but a red color").

    python -I "[update 2 tree/map-expansion/fixes/stage_adminpurple/tools/admin_red_art.py"

Nothing new is drawn or generated (Admin Green's way, backups/2026-11-20-admin-rewards/tools/admin_green_art.py):
  assets/event/admin_red/trail_red_512.png   512 px RGBA: the TRAIL tab's Astra icon (assets/icons/trail.png, the car's tail with two
                                             ribbons; ProgressConfig.Icons.trail) with only its cyans turned red per pixel (deep cyan ->
                                             crimson 352 deg, the bright cyan -> hot red 4 deg; value and alpha kept; the steel, the
                                             outline and the white cores untouched), and the Admin Blue trail's own glint
                                             (assets/icons/cardart/trail_glint_256.png, Astra) laid over the ribbons six times, its cyan
                                             turned the same way, every other one pale red, as the shop card does (UI/CardArt TRAIL_GLINTS).
Nothing is uploaded here. Key (Shared/EventCosmetics.Images, 0 until uploaded): AdminRedTrailIcon.
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", ".."))  # Roadster Escape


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


def cyan_to_red(im: Image.Image) -> Image.Image:
    """Only the cyan / blue family (165 .. 235 deg, saturation 0.12+): its deep blue-cyan (205) -> 352, its bright cyan (185) -> 4,
    in between in step. Value and alpha kept."""
    a = np.asarray(im.convert("RGBA")).astype(np.float32) / 255
    h, s, v = hsv(a[..., :3])
    band = (h > 165) & (h < 235) & (s > 0.12)
    k = np.clip((205.0 - h) / (205.0 - 185.0), 0, 1)  # 0 at the deep, 1 at the bright cyan
    nh = 352.0 + (364.0 - 352.0) * k
    a[..., :3] = rgb_of(np.where(band, nh, h), s, v)
    return Image.fromarray(np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8), "RGBA")


def tinted(im: Image.Image, tint) -> Image.Image:
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    a[..., :3] *= np.asarray(tint, dtype=np.float32) / 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


# the glints over the 512 picture: (x, y, size px, pale red?) on the two ribbons (read off the 512 icon: the left ribbon through
# (200, 250), (120, 320), (60, 390); the right one through (310, 230), (350, 300), (420, 390))
GLINTS = [(205, 245, 84, False), (135, 305, 64, True), (70, 378, 88, False), (318, 238, 70, True), (362, 312, 88, False), (425, 395, 66, True)]


def main() -> None:
    src = Image.open(os.path.join(ROOT, "assets", "icons", "trail.png")).convert("RGBA")
    side = max(src.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(src, ((side - src.size[0]) // 2, (side - src.size[1]) // 2))
    red = cyan_to_red(sq).resize((512, 512), Image.LANCZOS)
    glint = cyan_to_red(Image.open(os.path.join(ROOT, "assets", "icons", "cardart", "trail_glint_256.png")).convert("RGBA"))
    out = red.copy()
    for x, y, s, pale in GLINTS:
        g = glint.resize((s, s), Image.LANCZOS)
        if pale:
            g = tinted(g, (255, 190, 175))
        # the glint over the picture only where the picture is (no star sticking out past the outline)
        layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
        layer.alpha_composite(g, (x - s // 2, y - s // 2))
        la = np.asarray(layer).astype(np.float32)
        ra = np.asarray(red)[..., 3:4].astype(np.float32) / 255
        la[..., 3:4] *= ra
        out.alpha_composite(Image.fromarray(la.astype(np.uint8), "RGBA"))
    out_dir = os.path.join(ROOT, "assets", "event", "admin_red")
    os.makedirs(out_dir, exist_ok=True)
    p = os.path.join(out_dir, "trail_red_512.png")
    out.save(p)
    ea = np.asarray(red)[..., 3]
    print("trail", p, out.size, "alpha = the icon's:", np.array_equal(np.asarray(out)[..., 3], ea))


if __name__ == "__main__":
    main()
