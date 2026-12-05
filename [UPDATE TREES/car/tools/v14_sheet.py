# The fourteenth round's preview sheet: reference | new | in your Studio now. The clipping and the dashes by the wheel, the wing's seam and edges straight, the tail's corner
# one straight edge, the back with depth, the arches round. Shots from the car model Studio's lab (tools/v11_lab.lua, old = what that Studio's own scripts and uploads build).
# python -I v14_sheet.py <tool-results folder> <user picture> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, user_pic, out = sys.argv[1:4]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
STAGE = os.path.join(CAR, "ref_rear_user_2026-11-05.png")
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".png")


FULL = (0, 0, 634, 779)
BAND = (180, 230, 634, 560)
SEAM = (0, 40, 634, 420)
WING = (0, 60, 634, 520)
CORNER = (150, 60, 634, 620)
BACK = (0, 280, 634, 680)
ARCH = (150, 150, 634, 720)
ROWS = [
    ("the black bottom by the wheel: the light wedge at its front end and the dashes along its top (your picture) are gone", (user_pic, (820, 300, 1240, 520)),
     (blob("1793978773798-o36rln"), BAND), (blob("1793978782017-z5a0mr"), BAND)),
    ("the wing's seam on the back's side (lid shut): no dotted line of pinholes along it", None,
     (blob("1793978559163-ypis64"), SEAM), (blob("1793978788765-ab1zm5"), SEAM)),
    ("the wing up: the lid's edges and the hole's edge straight (they were cut in steps), its corners square", None,
     (blob("1793978816961-seedti"), WING), (blob("1793978825106-eop87y"), WING)),
    ("a back corner: the fender's rear edge one straight line into the fin's edge (it bent twice, a dark notch beside it)", None,
     (blob("1793978563136-1splib"), CORNER), (blob("1793978795825-e7lzha"), CORNER)),
    ("the back: the ring band set in, the rings real pipes, deep fins between the cells, the fans far in", (STAGE, (150, 140, 410, 250)),
     (blob("1793978801558-7pak3u"), BACK), (blob("1793978807518-skvljm"), BACK)),
    ("the wheel arches round (their rims turned 12 degrees at every step)", None,
     (blob("1793978738616-w5qxbf"), ARCH), (blob("1793978835411-g88ul5"), ARCH)),
]
HEADS = ("reference", "new", "in your Studio now")


def size_of(e):
    if e[1]:
        return e[1][2] - e[1][0], e[1][3] - e[1][1]
    return Image.open(e[0]).size


def heights(row):
    hs = []
    for e in row[1:]:
        if e is None:
            continue
        w, h = size_of(e)
        hs.append(W * h / w)
    return int(min(max(hs), 560))


def cell(entry, h):
    im = Image.new("RGB", (W, h), (24, 25, 28))
    if entry is None:
        return im
    src = Image.open(entry[0]).convert("RGB")
    if entry[1]:
        src = src.crop(entry[1])
    k = min(W / src.width, h / src.height)
    sw, sh = max(1, int(src.width * k)), max(1, int(src.height * k))
    src = src.resize((sw, sh), Image.LANCZOS)
    im.paste(src, ((W - sw) // 2, (h - sh) // 2))
    return im


top = 44
LABEL = 30
hs = [heights(r) for r in ROWS]
total = top + sum(h + LABEL for h in hs) + (len(ROWS) + 1) * PAD
sheet = Image.new("RGB", (3 * W + 4 * PAD, total), (14, 15, 17))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 26)
    small = ImageFont.truetype("arial.ttf", 20)
except OSError:
    font = ImageFont.load_default()
    small = font
for c, text in enumerate(HEADS):
    d.text((PAD + c * (W + PAD) + 10, 8), text, fill=(235, 236, 240), font=font)
y = top
for row, h in zip(ROWS, hs):
    d.text((PAD + 10, y + 4), row[0], fill=(170, 174, 182), font=small)
    y += LABEL
    for c in range(3):
        sheet.paste(cell(row[c + 1], h), (PAD + c * (W + PAD), y))
    y += h + PAD
sheet.save(out, quality=92)
print(sheet.size)
