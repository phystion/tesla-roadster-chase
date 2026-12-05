"""Pack a cleaned atlas PNG for Studio: raw RGBA -> zstd (with content size) -> base64.

Usage: python -I pack_atlas.py <in.png> <out.b64> [r g b]   (optional multiply tint, 0-255)
Studio side: EncodingService:Base64Decode(buffer.fromstring(HttpService:GetAsync(url)))
then EncodingService:DecompressBuffer(..., Enum.CompressionAlgorithm.Zstd) gives the RGBA
rows (top-left first) for EditableImage:WritePixelsBuffer.
"""
import base64
import sys

import numpy as np
import zstandard
from PIL import Image


def main():
    img = np.asarray(Image.open(sys.argv[1]).convert("RGBA"), np.float64)
    if len(sys.argv) > 5:
        tint = np.array([float(v) / 255 for v in sys.argv[3:6]] + [1.0])
        img = img * tint
    raw = np.clip(np.rint(img), 0, 255).astype(np.uint8).tobytes()
    packed = zstandard.ZstdCompressor(level=19, write_content_size=True).compress(raw)
    with open(sys.argv[2], "wb") as fh:
        fh.write(base64.b64encode(packed))
    print(sys.argv[2], len(raw), "->", len(packed))


if __name__ == "__main__":
    main()
