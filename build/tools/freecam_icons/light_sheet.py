"""Finished icons on a LIGHT background (viewers show transparency as black, hiding the dark outline),
plus a measure of each outline: the share of the outer ring that is the set's #101318 and its width.

    python -I build/tools/freecam_icons/light_sheet.py [out.png]
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ICONS = os.path.join(ROOT, "assets", "icons")
NAMES = ["freecam_speed", "freecam_zoom", "freecam_reset", "freecam_hide", "freecam_exit", "freecam_fast",
         "settings", "lock"]
PX = 300


def main() -> int:
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "shots", "freecam", "work", "light_sheet.png")
    sheet = Image.new("RGBA", (PX * 4, PX * 2), (232, 232, 238, 255))
    for i, n in enumerate(NAMES):
        im = Image.open(os.path.join(ICONS, n + ".png")).convert("RGBA")
        arr = np.asarray(im).astype(int)
        a = arr[..., 3]
        solid = a >= 128
        dark = solid & (abs(arr[..., 0] - 0x10) <= 6) & (abs(arr[..., 1] - 0x13) <= 6) & (abs(arr[..., 2] - 0x18) <= 6)
        # outline width = how far the pure outline colour reaches in from the outside edge (median over the rim)
        outside = ~ndimage.binary_fill_holes(solid)
        dist = ndimage.distance_transform_edt(~outside)  # distance of each pixel from the outside
        rim = solid & (dist <= 20)
        share = float(dark[rim].mean()) * 100
        # walk inward: first distance at which under half of the pixels are outline-coloured
        width = 0
        for d in range(1, 80):
            band = solid & (dist > d - 1) & (dist <= d)
            if band.sum() == 0 or dark[band].mean() < 0.5:
                break
            width = d
        lab, parts = ndimage.label(a >= 8)
        print("%-14s size %s bbox %s parts %d  outline-colour share of outer 20 px %.0f%%  width ~%d px" % (
            n, im.size, im.getchannel("A").getbbox(), parts, share, width))
        s = im.convert("RGBa").resize((PX - 20, PX - 20), Image.LANCZOS).convert("RGBA")
        sheet.alpha_composite(s, (PX * (i % 4) + 10, PX * (i // 4) + 10))
    sheet.convert("RGB").save(out)
    print("saved", out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
