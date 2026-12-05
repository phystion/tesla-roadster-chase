"""Build the ROADSTER / ESCAPE logo (user 2026-10-21: "game is renamed Roadster Escape - fix lobby icon").

The approved police logo (assets/menu/logo_trc_police.png) is the neutral chrome Codex logo
assets/menu/logo_trc.png recoloured by recolor_logo.py. This keeps its real ROADSTER lettering, its
plate and its tail-light bar, drops TESLA, and puts a Codex-made ESCAPE word
(assets/menu/raw/escape/word_escape.png, drawn to match the CHASE lettering) where CHASE was:
  - TESLA (and the chrome rail under it) is cut off above row CUT, where ROADSTER's plate begins;
    the cut edge gets a thin dark rim like the plate's own edges.
  - ESCAPE is scaled so its chrome letters are exactly as tall as CHASE's were (rows 662..840)
    and centred on CHASE's old span; ROADSTER and the bar are drawn back over its plate margins.
  - recolor_logo.py "police" then tints by row band exactly as before: ROADSTER blue, the second
    word red, the bar red | blue.
  - Finally it is trimmed to its alpha box (+ PAD), like pack_menu.py does.

Usage: python -I build/tools/compose_logo_escape.py   ->  assets/menu/logo_re_police.png
"""
import os
import subprocess
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "assets", "menu", "logo_trc.png")
WORD = os.path.join(ROOT, "assets", "menu", "raw", "escape", "word_escape.png")
CHROME = os.path.join(ROOT, "assets", "menu", "raw", "escape", "logo_re_chrome.png")
POLICE_FULL = os.path.join(ROOT, "assets", "menu", "raw", "escape", "logo_re_police_canvas.png")
OUT = os.path.join(ROOT, "assets", "menu", "logo_re_police.png")

CUT = 478            # first row of ROADSTER's plate (TESLA + its rail end above it)
ROAD_END = 655       # ROADSTER letters + plate end here (its chrome ends at 644)
BAR_TOP = 843        # CHASE's chrome ends here; the old pixels below are the bar's zone
BAR_RIM = 853        # the bar's own bright top rim (CHASE letter bottoms / ledges sit in 843..852)
CHASE_TOP, CHASE_BOTTOM = 662, 840   # CHASE's chrome letter rows
CHASE_X0, CHASE_X1 = 32, 1217        # CHASE's span
PAD = 4


def chrome_rows(a: np.ndarray, y0: int, y1: int) -> tuple:
    rgb = a[..., :3].astype(np.float64) / 255
    L = rgb @ np.array([0.2126, 0.7152, 0.0722])
    sat = rgb.max(-1) - rgb.min(-1)
    m = (L > 0.5) & (sat < 0.12) & (a[..., 3] > 230)
    rows = np.nonzero(m[y0:y1].sum(1) > 200)[0]
    return int(rows[0]) + y0, int(rows[-1]) + y0


def main() -> None:
    base = np.array(Image.open(SRC).convert("RGBA"))
    H, W = base.shape[:2]

    # layers kept from the real logo
    road = base.copy()
    road[:CUT, :, 3] = 0
    road[ROAD_END + 1:, :, 3] = 0
    rim = road.astype(np.float32)
    rim[CUT, :, 3] *= 0.55
    for k, f in ((0, 0.55), (1, 0.65), (2, 0.8)):
        rim[CUT + k, :, :3] *= f
    road = np.clip(rim, 0, 255).astype(np.uint8)
    bar = base.copy()
    bar[:BAR_TOP, :, 3] = 0

    # the ESCAPE word, chrome letters scaled to CHASE's letter height
    word = np.array(Image.open(WORD).convert("RGBA"))
    word[word[..., 3] < 8] = 0
    ys, xs = np.nonzero(word[..., 3] > 0)
    word = word[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    t, b = chrome_rows(word, 0, word.shape[0])
    k = (CHASE_BOTTOM - CHASE_TOP + 1) / (b - t + 1)
    wimg = Image.fromarray(word, "RGBA").convert("RGBa")
    ww, wh = round(wimg.width * k), round(wimg.height * k)
    wimg = wimg.resize((ww, wh), Image.LANCZOS).convert("RGBA")
    top = CHASE_TOP - round(t * k)
    left = (CHASE_X0 + CHASE_X1) // 2 - ww // 2
    print(f"ESCAPE chrome rows {t}..{b} of {word.shape[0]}, scale {k:.4f} -> {ww}x{wh} at ({left}, {top})")

    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    canvas.alpha_composite(wimg, (left, top))
    # rows BAR_TOP..BAR_RIM-1 of the old logo still hold CHASE's letter bottoms and plate ledges: there
    # ESCAPE's own plate wins, and the old pixels only fill in where ESCAPE has none (the bar's end caps)
    esc_a = np.asarray(canvas)[..., 3].astype(np.float32) / 255
    bar = bar.astype(np.float32)
    bar[BAR_TOP:BAR_RIM, :, 3] *= 1 - esc_a[BAR_TOP:BAR_RIM]
    bar = np.clip(bar, 0, 255).astype(np.uint8)
    canvas.alpha_composite(Image.fromarray(road, "RGBA"))
    canvas.alpha_composite(Image.fromarray(bar, "RGBA"))
    canvas.save(CHROME)
    subprocess.check_call([sys.executable, "-I", os.path.join(ROOT, "build", "tools", "recolor_logo.py"), CHROME, POLICE_FULL, "police"])

    img = Image.open(POLICE_FULL).convert("RGBA")
    box = img.getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()
    l, t2, r, b2 = box
    img = img.crop((max(0, l - PAD), max(0, t2 - PAD), min(W, r + PAD), min(H, b2 + PAD)))
    img.save(OUT)
    print("saved", OUT, img.size, "aspect %.4f" % (img.width / img.height))


if __name__ == "__main__":
    main()
