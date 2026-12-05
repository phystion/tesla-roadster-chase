"""Pack Admin Purple's and Admin Red's art for an upload from Studio (2026-11-28; the form of pack_glider_art.py).

    python -I build/tools/pack_admin_purple_red.py

Each final -> raw RGBA -> zstd -> base64 in build/upload/apr_<key>.b64, and build/upload/apr_checksums.json:
key (= the Shared/EventCosmetics.Images key) -> { file, asset, w, h, sa, sr, op }.
"""
import base64
import json
import os

import numpy as np
import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "upload")
ITEMS = [
    ("AdminPurplePaintIcon", "assets/event/admin_purple/paint_icon_512.png", "NC_TRC_Icon_AdminPurplePaint", 512),
    ("AdminPurpleBucket", "assets/icons/paintbucket/bucket_galaxy_adminpurple.png", "NC_TRC_Icon_PaintBucket_GalaxyAdminPurple", 512),
    ("AdminPurpleTile", "assets/paint/galaxy_adminpurple_tile.png", "NC_TRL_Galaxy_AdminPurple", 1024),
    ("AdminRedTrailIcon", "assets/event/admin_red/trail_red_512.png", "NC_TRC_Icon_AdminRedTrail", 512),
]
sums = {}
for key, rel, asset, size in ITEMS:
    im = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
    assert im.size == (size, size), (key, im.size)
    a = np.asarray(im).astype(np.int64)
    raw = im.tobytes()
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    fname = "apr_%s.b64" % key
    with open(os.path.join(OUT, fname), "wb") as f:
        f.write(base64.b64encode(packed))
    sums[key] = {"file": "build/upload/" + fname, "asset": asset, "w": size, "h": size, "sa": int(a[..., 3].sum()),
                 "sr": int((a[..., 0] * a[..., 3]).sum()), "op": int((a[..., 3] > 128).sum()), "from": rel}
    print(key, asset, size, len(raw), "->", len(packed))
with open(os.path.join(OUT, "apr_checksums.json"), "w") as f:
    json.dump(sums, f, indent=1)
