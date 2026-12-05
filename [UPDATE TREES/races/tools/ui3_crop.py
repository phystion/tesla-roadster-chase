"""races-ui (races local copy, 2026-11-06): crops full-window grabs of the races Studio (tools/shots_server.py, full = true)
to what matters and saves them next to the input with the prefix removed.

    python -I ui3_crop.py <dir> <glob> [--zoom 2] [--out <dir>]

* an emulated device (the phone / tablet frame drawn in the viewport): the device's screen = the bounding box of the bright
  pixels inside the viewport (the sky reaches every edge of the screen; the bezel and Studio's background are dark),
  upscaled by --zoom (Lanczos) so phone text can be read;
* no emulator: the viewport rect (x 11..645, y 215..967 of the 656 x 1047 window), not upscaled.
Writes <out>/<name without 'raw_'>.png and prints each rect.
"""
import glob
import os
import sys

import numpy as np
from PIL import Image

VIEWPORT = (11, 215, 645, 967)


def device_rect(arr):
    x0, y0, x1, y1 = VIEWPORT
    vp = arr[y0:y1, x0:x1, :3].astype(int)
    bright = vp.max(axis=2) > 120
    rows = np.where(bright.sum(axis=1) > 40)[0]
    cols = np.where(bright.sum(axis=0) > 40)[0]
    if len(rows) == 0 or len(cols) == 0:
        return None
    return (x0 + cols[0], y0 + rows[0], x0 + cols[-1] + 1, y0 + rows[-1] + 1)


def main():
    d, pattern = sys.argv[1], sys.argv[2]
    zoom = 2
    out = d
    if "--zoom" in sys.argv:
        zoom = int(sys.argv[sys.argv.index("--zoom") + 1])
    if "--out" in sys.argv:
        out = sys.argv[sys.argv.index("--out") + 1]
    for path in sorted(glob.glob(os.path.join(d, pattern))):
        im = Image.open(path).convert("RGB")
        arr = np.asarray(im)
        name = os.path.basename(path)
        if name.startswith("dev_"):
            r = device_rect(arr)
            if not r:
                print("no device screen in", name)
                continue
            crop = im.crop(r)
            if zoom > 1:
                crop = crop.resize((crop.width * zoom, crop.height * zoom), Image.LANCZOS)
        else:
            r = VIEWPORT
            crop = im.crop(r)
        dst = os.path.join(out, name.replace("raw_", ""))
        crop.save(dst)
        print(name, "->", os.path.basename(dst), r, crop.size)


if __name__ == "__main__":
    main()
