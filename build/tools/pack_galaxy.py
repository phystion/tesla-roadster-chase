"""Pack the galaxy paint tiles for upload from Studio (model agent, 2026-10-21): raw RGBA -> zstd ->
base64 into build/upload/galaxy_<key>.b64 (+ galaxy_manifest.json), like pack_uploads.py.
Studio side: build/tools/galaxy_upload.lua.

  python -I build/tools/pack_galaxy.py Violet=assets/paint/galaxy_violet_tile.png Rose=assets/paint/galaxy_rose_tile.png
"""
import base64
import json
import os
import sys

import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "build", "upload")


def main():
    os.makedirs(OUT, exist_ok=True)
    entries = []
    for arg in sys.argv[1:]:
        key, path = arg.split("=", 1)
        img = Image.open(os.path.join(ROOT, path)).convert("RGBA")
        raw = img.tobytes()
        packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
        fname = f"galaxy_{key}.b64"
        with open(os.path.join(OUT, fname), "wb") as fh:
            fh.write(base64.b64encode(packed))
        entries.append({"key": key, "file": "build/upload/" + fname, "w": img.width, "h": img.height})
        print(f"{fname}: {img.width}x{img.height} {len(raw)} -> {len(packed)}")
    with open(os.path.join(OUT, "galaxy_manifest.json"), "w") as fh:
        json.dump(entries, fh, indent=1)


if __name__ == "__main__":
    main()
