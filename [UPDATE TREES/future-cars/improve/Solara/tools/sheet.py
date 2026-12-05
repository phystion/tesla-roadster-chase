"""The comparison sheet: NOW, round 9 and round 10 from the front three-quarter and the straight front, labelled.

    python -I tools/sheet.py DIR_WITH_HONEST_RENDERS OUT.png [label=prefix ...]

Reads <prefix>_front3q.png and <prefix>_front.png (tools/honest.py's renders) for each column, in the order given
(default: now, r9, r10), and writes one image: a title row, the front three-quarter row, the straight-front row."""
import os, sys
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1], sys.argv[2]
cols = [a.split("=", 1) for a in sys.argv[3:]] or [["NOW (round 8, uploaded)", "now"], ["ROUND 9 (the prow that failed)", "r9"],
                                                  ["ROUND 10 (the wedge prow)", "r10"]]
rows = ["front3q", "front"]
tiles = [[Image.open(os.path.join(src, "%s_%s.png" % (p, v))).convert("RGB") for _, p in cols] for v in rows]
w, h = tiles[0][0].size
bar = 64
sheet = Image.new("RGB", (w * len(cols), bar + h * len(rows)), (24, 25, 28))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 30)
except OSError:
    font = ImageFont.load_default()
for k, (label, _) in enumerate(cols):
    tw = d.textlength(label, font=font)
    d.text((k * w + (w - tw) / 2, 14), label, fill=(240, 240, 240), font=font)
    for r in range(len(rows)):
        sheet.paste(tiles[r][k], (k * w, bar + r * h))
for k in range(1, len(cols)):
    d.line([(k * w, 0), (k * w, sheet.size[1])], fill=(24, 25, 28), width=4)
sheet.save(out)
print(out, sheet.size)
