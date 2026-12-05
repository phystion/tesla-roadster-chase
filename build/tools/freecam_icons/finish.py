"""Finish the FREE CAM icons like the set, write the 512 copies and report sizes / boxes.

    python -I build/tools/freecam_icons/finish.py [name[=rawfile] ...]     (no names = all six from raw/<name>.png)

For each: build/tools/finish_set_icon.py raw -> assets/icons/<name>.png (1024, long side 876, 34 px #101318
outline, ~40 px margin, the set's convention), then assets/icons/<name>_512.png (LANCZOS, premultiplied).
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image
from scipy import ndimage

SPECK = 1500  # px at the raw's size: loose bits smaller than this are specks, not parts of the icon

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
ICONS = os.path.join(ROOT, "assets", "icons")
FIN = os.path.join(ROOT, "build", "tools", "finish_set_icon.py")
NAMES = ["freecam_speed", "freecam_zoom", "freecam_reset", "freecam_hide", "freecam_exit", "freecam_fast"]


def main() -> int:
    items = sys.argv[1:] or NAMES
    for it in items:
        name, _, rawname = it.partition("=")
        raw = os.path.join(ICONS, "raw", rawname or (name + ".png"))
        out = os.path.join(ICONS, name + ".png")
        # Despeckle a temp copy (the raw file itself is never changed): Codex leaves a few loose pixels of
        # alpha >= 8 off the subject, and the 34 px outline would turn each into a dark blob.
        arr = np.asarray(Image.open(raw).convert("RGBA")).copy()
        arr[arr[..., 3] < 8] = 0
        lab, n = ndimage.label(arr[..., 3] > 0)
        sizes = ndimage.sum(np.ones(lab.shape), lab, range(1, n + 1)) if n else []
        drop = [i + 1 for i, s in enumerate(sizes) if s < SPECK]
        arr[np.isin(lab, drop)] = 0
        kept = sorted((int(s) for s in sizes if s >= SPECK), reverse=True)
        tmp = os.path.join(tempfile.mkdtemp(prefix="freecam_"), name + "_clean.png")
        Image.fromarray(arr, "RGBA").save(tmp)
        print(name, "despeckle: removed", len(drop), "specks (largest",
              int(max([s for s in sizes if s < SPECK], default=0)), "px); kept parts", kept)
        subprocess.run([sys.executable, "-I", FIN, tmp, out], check=True)
        im = Image.open(out).convert("RGBA")
        small = im.convert("RGBa").resize((512, 512), Image.LANCZOS).convert("RGBA")
        out512 = os.path.join(ICONS, name + "_512.png")
        small.save(out512)
        print(name, "raw", Image.open(raw).size, "final", im.size, "bbox", im.getchannel("A").getbbox(),
              "| 512", small.size, "bbox", small.getchannel("A").getbbox())
    return 0


if __name__ == "__main__":
    sys.exit(main())
