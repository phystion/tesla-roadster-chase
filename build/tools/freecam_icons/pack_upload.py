"""Pack ONE free cam icon for upload from Studio (the set's recipe, build/tools/pack_uploads.py):
assets/icons/freecam_<key>.png -> 512 px (premultiplied resize, so transparent edges don't darken) -> raw RGBA ->
zstd -> base64 in build/upload/freecam_<key>.b64, and its checksums in build/upload/freecam_checksums.json
(key -> [sum alpha, sum red x alpha, pixels with alpha > 128, w, h]: what build/tools/verify_upload.lua reads back).

Usage: python -I build/tools/freecam_icons/pack_upload.py <key>      (one key per run: one upload at a time)
"""
import base64
import json
import os
import sys

import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
SIZE = 512
OUT = os.path.join(ROOT, "build", "upload")
KEYS = ("speed", "zoom", "reset", "hide", "exit", "fast", "zoomin", "zoomout", "zoomnormal")
# the second round's keys -> their art (zoomnormal = the "1x" glass the user picked: "Upload, 1x glass")
SOURCE = {"zoomin": "freecam_zoomin", "zoomout": "freecam_zoomout", "zoomnormal": "freecam_zoomreset_b"}


def main():
    if len(sys.argv) != 2 or sys.argv[1] not in KEYS:
        print("usage: pack_upload.py <" + "|".join(KEYS) + ">")
        return 2
    key = sys.argv[1]
    src = os.path.join(ROOT, "assets", "icons", SOURCE.get(key, "freecam_" + key) + ".png")
    img = Image.open(src).convert("RGBA").convert("RGBa")
    img = img.resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
    raw = img.tobytes()
    sa = sr = op = 0
    for i in range(0, len(raw), 4):
        a = raw[i + 3]
        sa += a
        sr += raw[i] * a
        if a > 128:
            op += 1
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "freecam_" + key + ".b64"), "wb") as fh:
        fh.write(base64.b64encode(packed))
    sums_path = os.path.join(OUT, "freecam_checksums.json")
    sums = {}
    if os.path.exists(sums_path):
        with open(sums_path) as fh:
            sums = json.load(fh)
    sums[key] = [sa, sr, op, SIZE, SIZE]
    with open(sums_path, "w") as fh:
        json.dump(sums, fh)
    # the corners must be clear (a leftover background would show as a square on the button)
    corners = [img.getpixel(p)[3] for p in ((0, 0), (SIZE - 1, 0), (0, SIZE - 1), (SIZE - 1, SIZE - 1))]
    print("freecam_%s: %d -> %d bytes, sums %s, corner alpha %s" % (key, len(raw), len(packed), sums[key], corners))
    return 0


if __name__ == "__main__":
    sys.exit(main())
