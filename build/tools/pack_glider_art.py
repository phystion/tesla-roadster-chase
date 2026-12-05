"""Pack the GLIDER tab's finished art for an upload from Studio (2026-11-28; as pack_uploads.py / verify_upload.lua).

    python -I build/tools/pack_glider_art.py

Each 512 x 512 final -> raw RGBA -> zstd -> base64 in build/upload/glider_<key>.b64, and build/upload/glider_checksums.json:
key -> { file, asset (the Roblox name), w, h, sa (sum alpha), sr (sum red x alpha), op (pixels with alpha > 128) }.
"""
import base64
import json
import os

import numpy as np
import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ICONS = os.path.join(ROOT, "assets", "icons")
OUT = os.path.join(ROOT, "build", "upload")
ITEMS = [("icon", os.path.join(ICONS, "glider_512.png"), "NC_TRC_Icon_Glider")] + [
    # (admin: the honeycomb card of 2026-11-28 has its own asset name; the striped one was NC_TRC_Card_Glider_Admin 85040798835750)
    (k, os.path.join(ICONS, "cardart", "glider_%s.png" % k), "NC_TRC_Card_Glider_" + ("AdminHex" if k == "admin" else k.capitalize()))
    for k in ("classic", "dome", "para", "kite", "delta", "twin", "checker", "neon", "admin")
]

sums = {}
for key, path, asset in ITEMS:
    im = Image.open(path).convert("RGBA")
    assert im.size == (512, 512), (key, im.size)
    a = np.asarray(im).astype(np.int64)
    raw = im.tobytes()
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    fname = "glider_%s.b64" % key
    with open(os.path.join(OUT, fname), "wb") as f:
        f.write(base64.b64encode(packed))
    sums[key] = {"file": "build/upload/" + fname, "asset": asset, "w": 512, "h": 512, "sa": int(a[..., 3].sum()),
                 "sr": int((a[..., 0] * a[..., 3]).sum()), "op": int((a[..., 3] > 128).sum())}
    print(key, asset, len(raw), "->", len(packed))
with open(os.path.join(OUT, "glider_checksums.json"), "w") as f:
    json.dump(sums, f, indent=1)
