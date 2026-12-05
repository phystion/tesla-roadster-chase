"""Pack the generated icons/VFX PNGs for upload from Studio: resize to SIZE (premultiplied, so
transparent edges don't darken), raw RGBA -> zstd -> base64 into build/upload/<group>_<name>.b64,
plus build/upload/manifest.json. Studio side decodes with EncodingService (see pack_atlas.py).

Usage: python -I build/tools/pack_uploads.py [size]
"""
import base64
import glob
import json
import os
import sys

import zstandard
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SIZE = int(sys.argv[1]) if len(sys.argv) > 1 else 512
OUT = os.path.join(ROOT, "build", "upload")


def main():
    os.makedirs(OUT, exist_ok=True)
    entries = []
    for group in ("icons", "vfx"):
        for path in sorted(glob.glob(os.path.join(ROOT, "assets", group, "*.png"))):
            name = os.path.splitext(os.path.basename(path))[0]
            img = Image.open(path).convert("RGBA").convert("RGBa")
            img = img.resize((SIZE, SIZE), Image.LANCZOS).convert("RGBA")
            raw = img.tobytes()
            packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
            fname = f"{group}_{name}.b64"
            with open(os.path.join(OUT, fname), "wb") as fh:
                fh.write(base64.b64encode(packed))
            entries.append({"group": group, "name": name, "file": "build/upload/" + fname, "w": SIZE, "h": SIZE})
            print(f"{fname}: {len(raw)} -> {len(packed)}")
    with open(os.path.join(OUT, "manifest.json"), "w") as fh:
        json.dump(entries, fh, indent=1)
    print(len(entries), "packed")


if __name__ == "__main__":
    main()
