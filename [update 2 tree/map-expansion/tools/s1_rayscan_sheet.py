"""s1_rayscan_sheet.py: draw stage_readback/S1Scan_<name>.lua (JSON depth maps from tools/s1_rayscan.lua) as one sheet.
usage: python -I s1_rayscan_sheet.py <stage_readback dir> <out.png>"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

src, out = Path(sys.argv[1]), Path(sys.argv[2])
files = sorted(p for p in src.glob("S1Scan_*.lua") if p.stem != "S1Scan_done")
CELL, PAD, HEAD = 190, 14, 40
ORDER = ["from -Z (looking +Z)", "from +Z (looking -Z)", "from -X (looking +X)", "from +X (looking -X)",
         "from above (image up = -Z, right = +X)"]
try:
    font = ImageFont.truetype("segoeui.ttf", 14)
    small = ImageFont.truetype("segoeui.ttf", 11)
except OSError:
    font = small = ImageFont.load_default()
W = PAD + len(ORDER) * (CELL + PAD)
H = PAD + len(files) * (CELL + HEAD + PAD)
sheet = Image.new("RGB", (W, H), (24, 26, 32))
d = ImageDraw.Draw(sheet)
for r, f in enumerate(files):
    data = json.loads(f.read_text(encoding="utf-8"))
    y0 = PAD + r * (CELL + HEAD + PAD)
    sx, sy, sz = data["size"]
    d.text((PAD, y0), f"{data['name']}   {sx:.2f} x {sy:.2f} x {sz:.2f} (X x Y x Z)   {data['parts']} parts, {data['fidelity']}",
           font=font, fill=(240, 240, 240))
    for c, key in enumerate(ORDER):
        v = data["views"][key]
        n = data["n"]
        img = Image.new("RGB", (n, n), (40, 44, 54))
        px = img.load()
        vals = [x for row in v["rows"] for x in row if x >= 0]
        lo, hi = (min(vals), max(vals)) if vals else (0, 1)
        for yy, row in enumerate(v["rows"]):
            for xx, val in enumerate(row):
                if val >= 0:
                    t = 1 - (val - lo) / max(1, hi - lo)  # near = bright
                    g = int(70 + 185 * t)
                    px[xx, yy] = (g, g, int(g * 0.82))
        w, h = max(v["w"], 1e-3), max(v["h"], 1e-3)
        s = CELL / max(w, h)
        im = img.resize((max(1, int(w * s)), max(1, int(h * s))), Image.NEAREST)
        x0 = PAD + c * (CELL + PAD)
        sheet.paste(im, (x0 + (CELL - im.width) // 2, y0 + 20 + (CELL - im.height) // 2))
        d.text((x0, y0 + 22 + CELL), key, font=small, fill=(160, 170, 190))
sheet.save(out)
print(out, sheet.size, len(files))
