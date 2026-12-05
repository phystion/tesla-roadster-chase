"""Packs the new moving paints' images (tools/admin_paints.py: Admin Blue's shields, Career Gold) for tools/paints_upload.lua: raw RGBA -> zstd
-> base64 into admin-abuse/upload_paints/<key>.b64, plus upload_paints/manifest.json (as tools/blue_pack.py does for the first Admin Blue).

    python -I "[UPDATE TREES]/admin-abuse/tools/paints_pack.py"
"""
import base64
import json
import os

import zstandard
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
AA = os.path.normpath(os.path.join(HERE, ".."))
ROOT = os.path.normpath(os.path.join(AA, "..", ".."))
OUT = os.path.join(AA, "upload_paints")

ITEMS = [
    ("shieldTile", "assets/paint/galaxy_adminshield_tile.png", "NC_TRL_Galaxy_AdminShield",
     "Tesla Roadster Chase: Admin Blue moving paint tile, shield badges"),
    ("shieldBucket", "assets/icons/paintbucket/bucket_galaxy_adminshield.png", "NC_TRC_Icon_PaintBucket_GalaxyAdminShield",
     "Tesla Roadster Chase: paint bucket, Admin Blue paint layer, shield badges"),
    ("goldTile", "assets/paint/galaxy_careergold_tile.png", "NC_TRL_Galaxy_CareerGold",
     "Tesla Roadster Chase: Career Gold moving paint tile"),
    ("goldBucket", "assets/icons/paintbucket/bucket_galaxy_careergold.png", "NC_TRC_Icon_PaintBucket_GalaxyCareerGold",
     "Tesla Roadster Chase: paint bucket, Career Gold paint layer"),
    # 2026-11-07: Career Gold's car tile without the star glints (admin_paints.py --only careergoldflakes; the stars are an effect on the car)
    ("goldFlakesTile", "assets/paint/galaxy_careergoldflakes_tile.png", "NC_TRL_Galaxy_CareerGold_B",
     "Tesla Roadster Chase: Career Gold moving paint tile, flakes"),
    # 2026-11-07: Admin Blue's new moving paint, the user's pick of three (admin_blue_tiles.py "hex", its bucket by --bucket hex)
    ("hexTile", "assets/paint/galaxy_adminhex_tile.png", "NC_TRL_Galaxy_AdminHex",
     "Tesla Roadster Chase: Admin Blue moving paint tile, hex energy field"),
    ("hexBucket", "assets/icons/paintbucket/bucket_galaxy_adminhex.png", "NC_TRC_Icon_PaintBucket_GalaxyAdminHex",
     "Tesla Roadster Chase: paint bucket, Admin Blue paint layer, hex energy field"),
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
        entries.append({"key": key, "file": "upload_paints/" + fname, "w": img.width, "h": img.height, "name": name, "description": desc})
        print(f"{fname}: {img.width}x{img.height} {len(raw)} -> {len(packed)}")
    with open(os.path.join(OUT, "manifest.json"), "w") as fh:
        json.dump(entries, fh, indent=1)


if __name__ == "__main__":
    main()
