"""Alpha report for raw icons: corner alphas, faint-alpha coverage, loose blobs (leftover background check).

    python -I build/tools/freecam_icons/alpha_stats.py raw1.png [raw2.png ...]
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

for p in sys.argv[1:]:
    a = np.asarray(Image.open(p).convert("RGBA"))[..., 3]
    h, w = a.shape
    corners = [int(a[0, 0]), int(a[0, w - 1]), int(a[h - 1, 0]), int(a[h - 1, w - 1])]
    faint = float(((a > 0) & (a < 8)).mean()) * 100
    mid = float(((a >= 8) & (a < 200)).mean()) * 100
    solid = float((a >= 200).mean()) * 100
    lab, n = ndimage.label(a >= 8)
    sizes = sorted(ndimage.sum(np.ones_like(a), lab, range(1, n + 1)).astype(int).tolist(), reverse=True) if n else []
    ys, xs = np.nonzero(a >= 8)
    print(p)
    print("  size", (w, h), "corners", corners, "faint(1-7) %.2f%% mid(8-199) %.2f%% solid %.2f%%" % (faint, mid, solid))
    print("  bbox(alpha>=8)", (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1),
          "blobs", n, "sizes", sizes[:8])
