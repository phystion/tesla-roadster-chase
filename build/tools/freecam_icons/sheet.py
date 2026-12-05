"""Contact sheet of the FREE CAM icons beside two set icons.

    python -I build/tools/freecam_icons/sheet.py [out.png]

Row 1: the 6 finished icons at 128 px, then settings.png and races.png; row 2: the same at 32 px.
Background #1C2026. Also writes <out>_x4.png: the 32 px row enlarged 4x (nearest), for judging small-size reading.
"""
import os
import sys

from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ICONS = os.path.join(ROOT, "assets", "icons")
NAMES = ["freecam_speed", "freecam_zoom", "freecam_reset", "freecam_hide", "freecam_exit", "freecam_fast",
         "settings", "races"]
BG = (0x1C, 0x20, 0x26, 255)
BIG, SMALL, PAD = 128, 32, 24


def fit(im: Image.Image, px: int) -> Image.Image:
    return im.convert("RGBa").resize((px, px), Image.LANCZOS).convert("RGBA")


def main() -> int:
    # sheet.py [out.png] [name,name,...]   (the last two names are the set icons shown for comparison)
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "shots", "freecam", "icons_sheet.png")
    names = sys.argv[2].split(",") if len(sys.argv) > 2 else NAMES
    own = len(names) - 2
    os.makedirs(os.path.dirname(out), exist_ok=True)
    cell = BIG + PAD
    w = PAD + cell * len(names) + PAD  # extra gap before the two set icons
    h = PAD + BIG + PAD + SMALL + PAD
    sheet = Image.new("RGBA", (w, h), BG)
    row2 = Image.new("RGBA", (PAD + (SMALL + PAD) * len(names) + PAD, SMALL + 2 * PAD), BG)
    for i, n in enumerate(names):
        im = Image.open(os.path.join(ICONS, n + ".png")).convert("RGBA")
        x = PAD + cell * i + (PAD if i >= own else 0)
        sheet.alpha_composite(fit(im, BIG), (x, PAD))
        s = fit(im, SMALL)
        sheet.alpha_composite(s, (x + (BIG - SMALL) // 2, PAD + BIG + PAD))
        row2.alpha_composite(s, (PAD + (SMALL + PAD) * i + (PAD if i >= own else 0), PAD))
    sheet.convert("RGB").save(out)
    x4 = os.path.splitext(out)[0] + "_x4.png"
    row2.convert("RGB").resize((row2.width * 4, row2.height * 4), Image.NEAREST).save(x4)
    print("saved", out, sheet.size, "and", x4)
    return 0


if __name__ == "__main__":
    sys.exit(main())
