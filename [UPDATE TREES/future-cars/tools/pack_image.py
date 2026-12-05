"""A car's colour texture packed for tools/kit_upload.lua's U.sendImage (the Meshy pod's, 2026-11-21): raw RGBA -> zstd -> base64
into <out>.b64 and its width, height and checksum into <out>.json, so the transfer and the read-back can be proven (the method of
backups/2026-11-13-event-cosmetics/tools/pack_event_images.py).

    python -I tools/pack_image.py meshy/jetski/jetski_1024.png upload/Pod/Texture

checksum = the sum of every byte times (its index mod 65521 + 1): a changed, moved or swapped pixel changes it (the event tool's sums
see only red and alpha). Under 2^53, so Luau's numbers add it up exactly.
"""
import base64
import json
import sys

import numpy as np
import zstandard
from PIL import Image

src, out = sys.argv[1:3]
img = Image.open(src).convert("RGBA")
raw = img.tobytes()
b = np.frombuffer(raw, np.uint8).astype(np.int64)
checksum = int((b * (np.arange(len(b), dtype=np.int64) % 65521 + 1)).sum())
packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
with open(out + ".b64", "wb") as fh:
    fh.write(base64.b64encode(packed))
with open(out + ".json", "w") as fh:
    json.dump({"w": img.width, "h": img.height, "checksum": checksum}, fh)
print("%s.b64: %dx%d %d -> %d bytes packed; checksum %d" % (out, img.width, img.height, len(raw), len(packed), checksum))
