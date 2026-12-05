# The twelfth round's preview sheet: reference | new | in your Studio now. The glass in one piece, the side set in, the plate's frame.
# python -I v12_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
WING = os.path.join(CAR, "ref_wingside_user_2026-11-05.webp")
HIGH = os.path.join(CAR, "ref_rear_high_user_2026-11-06.webp")
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


FULL = (0, 0, 634, 779)
GLASS = (0, 100, 634, 640)
SIDE = (0, 60, 634, 560)
R34 = (0, 220, 634, 560)
PLATE = (0, 160, 634, 779)
ROWS = [
    ("the glass from above, every piece its own colour: in Studio now five pieces (a seam wherever two meet: the cracks); new, one piece while the doors are shut", None,
     (blob("1793967497169-iqvky8"), FULL), (blob("1793967492723-2eicpx"), FULL)),
    ("the windshield, the game's day light", (WING, (1050, 330, 1900, 620)),
     (blob("1793967467776-5le6yj"), GLASS), (blob("1793967476783-0usx1w"), GLASS)),
    ("the side from low down: the black band set in under the white edge (a dark ledge, the black face behind it)", (WING, (480, 560, 1260, 880)),
     (blob("1793967449818-p80kku"), SIDE), (blob("1793967443830-52ti41"), SIDE)),
    ("front three-quarter", (WING, (250, 300, 2000, 900)),
     (blob("1793967430873-svpu2v"), R34), (blob("1793967436233-fcltl1"), R34)),
    ("the licence plate's frame", (HIGH, (690, 1120, 1100, 1360)),
     (blob("1793967457130-6hwa2x"), PLATE), (blob("1793967462936-9g5hal"), PLATE)),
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
    return int(min(max(hs), 640))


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
