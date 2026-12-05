# The fifth version's preview sheet: real car | this version | last version (the uploaded fourth, from the same cameras). python -I v5_sheet.py <tool-results folder> <photos folder> <references folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, photos, refs, out = sys.argv[1:5]
W = 640  # a cell's width
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


# crops of the 1914 x 761 shots, per camera
ST = (590, 160, 1330, 575)
R34 = (450, 190, 1440, 620)
WI = (580, 200, 1570, 710)
WIN = (180, 240, 1320, 700)
SI = (580, 270, 1330, 490)
FR = (550, 215, 1350, 540)
SHUT = (230, 60, 1590, 760)
CH = (690, 200, 1230, 510)
ROWS = [
    ((os.path.join(refs, "rear_daylight_straight.png"), (300, 330, 1150, 795)), (blob("1793849081378-3b114c"), ST), (blob("1793849152105-rqnhuz"), ST), 380),
    ((os.path.join(photos, "3.png"), (360, 210, 1180, 590)), (blob("1793849083552-syj5nj"), R34), (blob("1793849125914-z66t9b"), R34), 300),
    ((os.path.join(photos, "z8_wing.png"), None), (blob("1793849085560-roibzp"), WI), (blob("1793849127898-vbdrj1"), WI), 340),
    ((os.path.join(photos, "6.png"), (620, 190, 900, 330)), (blob("1793849078994-fcd4dc"), WIN), (blob("1793849129822-3g86ug"), WIN), 280),
    ((os.path.join(photos, "4.png"), (40, 110, 480, 250)), (blob("1793849073265-7qpgi9"), SI), (blob("1793849131897-181jsb"), SI), 210),
    ((os.path.join(photos, "6.png"), (170, 190, 1030, 530)), (blob("1793849075215-fnfx03"), FR), (blob("1793849133915-7pcnlu"), FR), 260),
    ((os.path.join(photos, "5.png"), None), (blob("1793849087774-302v79"), CH), (blob("1793849154244-ykoese"), CH), 300),
    (None, (blob("1793849077054-zrwnp8"), SHUT), (blob("1793849135801-zx7i44"), SHUT), 330),
]
HEADS = ("real car", "this version", "what you just played")


def cell(entry, h):
    im = Image.new("RGB", (W, h), (24, 25, 28))
    if entry is None:
        return im
    src = Image.open(entry[0]).convert("RGB")
    if entry[1]:
        src = src.crop(entry[1])
    k = min(W / src.width, h / src.height)
    src = src.resize((int(src.width * k), int(src.height * k)), Image.LANCZOS)
    im.paste(src, ((W - src.width) // 2, (h - src.height) // 2))
    return im


top = 44
total = top + sum(r[3] for r in ROWS) + (len(ROWS) + 1) * PAD
sheet = Image.new("RGB", (3 * W + 4 * PAD, total), (14, 15, 17))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 26)
except OSError:
    font = ImageFont.load_default()
for c, text in enumerate(HEADS):
    d.text((PAD + c * (W + PAD) + 10, 8), text, fill=(235, 236, 240), font=font)
y = top
for row in ROWS:
    for c in range(3):
        sheet.paste(cell(row[c], row[3]), (PAD + c * (W + PAD), y))
    y += row[3] + PAD
sheet.save(out, quality=92)
print(sheet.size)
