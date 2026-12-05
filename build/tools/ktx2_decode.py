"""Decode a Roblox content-cache texture (RBXH wrapper + KTX2, BC1/BC3/BC7-less, zstd) to PNG.

Usage: python -I ktx2_decode.py <cache file> <out.png>
Only BC1 (vkFormat 131/133) and BC3 (137) are supported; the CarPack atlases are BC1.
Read only: never writes to the cache.
"""
import struct
import sys

import numpy as np
import zstandard
from PIL import Image

MAGIC = b"\xabKTX 20\xbb\r\n\x1a\n"


def parse(blob):
    k = blob.find(MAGIC)
    if k < 0:
        raise ValueError("no KTX2 header")
    b = blob[k:]
    vk, _ts, w, h, _d, _layers, _faces, levels, scheme = struct.unpack_from("<9I", b, 12)
    idx = 12 + 9 * 4 + 4 * 4 + 2 * 8
    out = []
    for i in range(max(levels, 1)):
        off, length, raw_len = struct.unpack_from("<3Q", b, idx + i * 24)
        data = b[off:off + length]
        if scheme == 2:
            data = zstandard.ZstdDecompressor().decompress(data, max_output_size=raw_len)
        elif scheme != 0:
            raise ValueError("supercompression %d unsupported" % scheme)
        out.append((max(w >> i, 1), max(h >> i, 1), data))
    return vk, out


def rgb565(c):
    r = ((c >> 11) & 31) * 255 // 31
    g = ((c >> 5) & 63) * 255 // 63
    b = (c & 31) * 255 // 31
    return np.stack([r, g, b], -1).astype(np.int32)


def bc1_colors(blocks):
    c0 = blocks[:, 0].astype(np.int32) | (blocks[:, 1].astype(np.int32) << 8)
    c1 = blocks[:, 2].astype(np.int32) | (blocks[:, 3].astype(np.int32) << 8)
    p0, p1 = rgb565(c0), rgb565(c1)
    four = (c0 > c1)[:, None]
    p2 = np.where(four, (2 * p0 + p1) // 3, (p0 + p1) // 2)
    p3 = np.where(four, (p0 + 2 * p1) // 3, 0)
    pal = np.stack([p0, p1, p2, p3], 1)  # n,4,3
    bits = blocks[:, 4:8].astype(np.uint32)
    word = bits[:, 0] | (bits[:, 1] << 8) | (bits[:, 2] << 16) | (bits[:, 3] << 24)
    sel = np.stack([(word >> (2 * i)) & 3 for i in range(16)], 1)  # n,16
    return np.take_along_axis(pal, sel[:, :, None].astype(np.int64).repeat(3, 2), 1)  # n,16,3


def decode(vk, w, h, data):
    bw, bh = (w + 3) // 4, (h + 3) // 4
    if vk in (131, 132, 133, 134):
        blocks = np.frombuffer(data, np.uint8).reshape(-1, 8)
        px = bc1_colors(blocks)
    elif vk in (137, 138):
        blocks = np.frombuffer(data, np.uint8).reshape(-1, 16)
        px = bc1_colors(blocks[:, 8:])
    else:
        raise ValueError("vkFormat %d unsupported" % vk)
    img = px.reshape(bh, bw, 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(bh * 4, bw * 4, 3)
    return img[:h, :w].astype(np.uint8)


def main():
    blob = open(sys.argv[1], "rb").read()
    vk, levels = parse(blob)
    w, h, data = levels[0]
    Image.fromarray(decode(vk, w, h, data)).save(sys.argv[2])
    print(vk, w, h, len(levels))


if __name__ == "__main__":
    main()
