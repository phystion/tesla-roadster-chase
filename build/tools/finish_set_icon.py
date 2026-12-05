"""Finish a raw Codex icon like the lobby / shop icon set (ART agent, 2026-10-21; used for INVITE and LIKE).

    python -I build/tools/finish_set_icon.py assets/icons/raw/<name>.png assets/icons/<name>.png [--long 876]

The set's finals (settings, shop, garage, daily ...) are 1024 squares with a #101318 outline of ~34 px and
~35-50 px of empty margin. So: crop the raw to its alpha box (alpha >= 8; fainter specks cleared), scale the
long side to --long (876 -> subject + outline ~944, margin ~40), centre it in 1024, add the outline with the
codex-images skill's add_stroke.py (34 px, round, anti-aliased) and crop back to 1024.
"""
import argparse
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

STROKE = os.path.join(os.path.expanduser("~"), ".claude", "skills", "codex-images", "scripts", "add_stroke.py")
SIZE = 1024
PX = 34


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("raw")
    ap.add_argument("out")
    ap.add_argument("--long", type=int, default=876)
    a = ap.parse_args()
    im = Image.open(a.raw).convert("RGBA")
    arr = np.asarray(im).copy()
    arr[arr[..., 3] < 8] = 0
    im = Image.fromarray(arr, "RGBA")
    box = im.getchannel("A").getbbox()
    crop = im.crop(box)
    k = a.long / max(crop.size)
    w, h = max(1, round(crop.width * k)), max(1, round(crop.height * k))
    crop = crop.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(crop, ((SIZE - w) // 2, (SIZE - h) // 2))
    tmp = tempfile.mkdtemp(prefix="seticon_")
    fit, stroked = os.path.join(tmp, "fit.png"), os.path.join(tmp, "stroked.png")
    canvas.save(fit)
    subprocess.run([sys.executable, "-I", STROKE, fit, stroked, "--px", str(PX), "--color", "101318"], check=True)
    s = Image.open(stroked)
    o = (s.width - SIZE) // 2
    s.crop((o, o, o + SIZE, o + SIZE)).save(a.out)
    print("saved", a.out, "subject", (w, h), "bbox", Image.open(a.out).getchannel("A").getbbox())


if __name__ == "__main__":
    main()
