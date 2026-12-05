"""Pack the RACES / CREW HUD icons for upload from Studio (races local copy, main session, 2026-11-06).

    python -I "[UPDATE TREES/races/tools/main_pack_icons.py" helmet crew

Same format as build/tools/pack_menu.py's square icons: the finished 1024 icon (assets/icons/<file>.png) scaled to
512 (premultiplied, so the transparent edge doesn't darken), raw RGBA -> zstd -> base64 into
[UPDATE TREES/races/upload/<key>.b64, plus <key>.json = { w, h, sum_a, sum_ra, opaque } for the read-back check.
"""
import base64
import json
import os
import sys

import numpy as np
import zstandard
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
RACES = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(RACES))
OUT = os.path.join(RACES, "upload")
FILES = {"helmet": "races.png", "crew": "crew.png"}
SIDE = 512


def pack(key: str) -> None:
    img = Image.open(os.path.join(ROOT, "assets", "icons", FILES[key])).convert("RGBA")
    img = img.convert("RGBa").resize((SIDE, SIDE), Image.LANCZOS).convert("RGBA")
    raw = img.tobytes()
    a = np.frombuffer(raw, dtype=np.uint8).reshape(SIDE, SIDE, 4).astype(np.int64)
    info = {
        "w": SIDE, "h": SIDE,
        "sum_a": int(a[:, :, 3].sum()),
        "sum_ra": int((a[:, :, 0] * a[:, :, 3]).sum()),
        "opaque": int((a[:, :, 3] >= 250).sum()),
    }
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, key + ".png"))
    with open(os.path.join(OUT, key + ".b64"), "wb") as fh:
        fh.write(base64.b64encode(packed))
    with open(os.path.join(OUT, key + ".json"), "w") as fh:
        json.dump(info, fh)
    print(key, len(raw), "->", len(packed), info)


if __name__ == "__main__":
    for k in sys.argv[1:] or list(FILES):
        pack(k)
