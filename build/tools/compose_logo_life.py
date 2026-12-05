"""Build the TESLA / ROADSTER / LIFE logo from the approved chrome logo (user 2026-10-21: the game
is published as "Tesla Roadster Life"): keep the approved TESLA + ROADSTER lettering and the
underline bar from assets/menu/logo_trc.png, replace the CHASE band with a Codex-made LIFE word
(assets/menu/raw/word_life.png) scaled to the same letter height and centred, then recolour with
recolor_logo.py's police theme (TESLA white, ROADSTER blue, LIFE red, bar red|blue).

Usage: python -I build/tools/compose_logo_life.py [clear_top] [clear_bottom]
"""
import os
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets", "menu", "logo_trc.png")
WORD = os.path.join(ROOT, "assets", "menu", "raw", "word_life.png")
CHROME = os.path.join(ROOT, "assets", "menu", "raw", "logo_trl_chrome.png")
OUT = os.path.join(ROOT, "assets", "menu", "logo_trl_police.png")

CLEAR_TOP = int(sys.argv[1]) if len(sys.argv) > 1 else 663
CLEAR_BOTTOM = int(sys.argv[2]) if len(sys.argv) > 2 else 841


def main():
    base = Image.open(SRC).convert("RGBA")
    arr = np.array(base)
    # the CHASE letters: rows CLEAR_TOP..CLEAR_BOTTOM (the bar starts below, ROADSTER ends above)
    band = arr[CLEAR_TOP:CLEAR_BOTTOM + 1]
    cols = np.nonzero(band[..., 3].max(axis=0) > 128)[0]
    x0, x1 = int(cols[0]), int(cols[-1])
    arr[CLEAR_TOP:CLEAR_BOTTOM + 1, :, 3] = 0
    base = Image.fromarray(arr, "RGBA")

    word = Image.open(WORD).convert("RGBA")
    word = word.crop(word.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())
    h = CLEAR_BOTTOM - CLEAR_TOP + 1
    w = round(word.width * h / word.height)
    word = word.resize((w, h), Image.LANCZOS)
    cx = (x0 + x1) // 2
    base.alpha_composite(word, (cx - w // 2, CLEAR_TOP))
    base.save(CHROME)
    print("chrome", CHROME, "word", w, "x", h, "centre", cx, "old CHASE span", x0, x1)
    subprocess.check_call([sys.executable, "-I", os.path.join(ROOT, "build", "tools", "recolor_logo.py"), CHROME, OUT, "police"])


if __name__ == "__main__":
    main()
