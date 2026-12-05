"""Packs the Admin Blue paint images for tools/blue_upload.lua: raw RGBA -> zstd -> base64 into admin-abuse/upload/<key>.b64, plus
upload/manifest.json with each one's size, asset name and description (the build/tools/pack_galaxy.py way, kept in this folder so the
game's own build/upload manifest is left alone).

    python -I "[UPDATE TREES]/admin-abuse/tools/blue_pack.py"
"""
import base64
import json
import os

import zstandard
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
AA = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(AA, "..", ".."))
OUT = os.path.join(AA, "upload")

ITEMS = [
    ("tile", "assets/paint/galaxy_adminblue_tile.png", "NC_TRL_Galaxy_AdminBlue",
     "Tesla Roadster Chase: Admin Blue moving paint tile"),
    ("bucket", "assets/icons/paintbucket/bucket_galaxy_adminblue.png", "NC_TRC_Icon_PaintBucket_GalaxyAdminBlue",
     "Tesla Roadster Chase: paint bucket, Admin Blue paint layer"),
]


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    entries = []
    for key, rel, name, desc in ITEMS:
        img = Image.open(os.path.join(ROOT, rel)).convert("RGBA")
        raw = img.tobytes()
        packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
        fname = f"{key}.b64"
        with open(os.path.join(OUT, fname), "wb") as fh:
            fh.write(base64.b64encode(packed))
        entries.append({"key": key, "file": "upload/" + fname, "w": img.width, "h": img.height, "name": name, "description": desc})
        print(f"{fname}: {img.width}x{img.height} {len(raw)} -> {len(packed)}")
    with open(os.path.join(OUT, "manifest.json"), "w") as fh:
        json.dump(entries, fh, indent=1)


if __name__ == "__main__":
    main()
