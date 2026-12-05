"""Make a texture tile seamless and white-on-transparent.

python -I build/tools/seamless_tile.py in.png out.png [size]

Cross-fades the tile with a copy rolled by half its size: the middle keeps the original, the
edges come from the rolled copy (whose own edges meet across the wrap), so the tile repeats with
no seam. Colour is forced to white; only the alpha carries the strokes (tinted in the UI).
Used for the loading-screen hatch pattern (ProgressConfig.Branding.pattern).
"""
import sys

import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
size = int(sys.argv[3]) if len(sys.argv) > 3 else 512

im = Image.open(src).convert("RGBA").resize((size, size), Image.LANCZOS)
a = np.asarray(im, dtype=np.float32)[..., 3] / 255.0
r = np.roll(np.roll(a, size // 2, axis=0), size // 2, axis=1)

# weight: 1 in the middle, 0 at the edges (smooth, separable)
t = np.linspace(0, 1, size)
w1 = np.clip(np.minimum(t, 1 - t) / 0.25, 0, 1)
w1 = w1 * w1 * (3 - 2 * w1)
w = np.outer(w1, w1)
mixed = a * w + r * (1 - w)
# where both copies overlap the blend doubles strokes: keep the max look, not a grey sum
mixed = np.clip(mixed, 0, 1)

rgba = np.zeros((size, size, 4), dtype=np.uint8)
rgba[..., :3] = 255
rgba[..., 3] = (mixed * 255 + 0.5).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(out)
print("saved", out, size, "alpha mean", float(mixed.mean()))
