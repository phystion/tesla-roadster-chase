# The fourth version's preview sheet: real car | this version | last version. python -I v4_sheet.py <tool-results folder> <photos folder> <references folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, photos, refs, out = sys.argv[1:5]
W = 620  # a cell's width
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


# each row: (image, crop box) per column; None leaves the cell empty
R34 = (40, 180, 1060, 620)
WI = (150, 180, 800, 650)
CH = (270, 180, 820, 510)
SI = (160, 240, 960, 490)
FR = (130, 190, 950, 540)
ROWS = [
    ((os.path.join(refs, "rear_daylight_straight.png"), (300, 330, 1150, 795)), (blob("1793840973751-3a1u3t"), (150, 140, 940, 590)), (blob("1793839664100-lsp35o"), (150, 90, 940, 590))),
    ((os.path.join(photos, "3.png"), (360, 210, 1180, 590)), (blob("1793840945393-92m2jk"), R34), (blob("1793839449543-xpwors"), (60, 130, 1040, 640))),
    ((os.path.join(photos, "z8_wing.png"), None), (blob("1793840943778-800akg"), WI), (blob("1793839452701-iacypq"), (200, 200, 850, 670))),
    ((os.path.join(refs, "rear_beams_left_right_user_2026-11-04.png"), (105, 50, 445, 275)), (blob("1793840975345-2gf9b7"), CH), (blob("1793839455832-olmwpp"), CH)),
    ((os.path.join(photos, "4.png"), (40, 110, 480, 250)), (blob("1793840977378-d2bmg2"), SI), (blob("1793839672763-yn59vw"), SI)),
    ((os.path.join(photos, "6.png"), (170, 190, 1030, 530)), (blob("1793840946978-qyvrym"), FR), (blob("1793840987836-jkrw2j"), FR)),
]
HEADS = ("real car", "this version", "last version")
heights = [400, 400, 400, 340, 260, 340]
SHUT = [(blob("1793840978941-bh0k7o"), CH), (blob("1793840980546-s6yega"), R34), (blob("1793840982252-wh7i32"), FR)]
SHUT_H = 340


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
sheet = Image.new("RGB", (3 * W + 4 * PAD, top + sum(heights) + (len(ROWS) + 1) * PAD + 38 + SHUT_H + PAD), (14, 15, 17))
d = ImageDraw.Draw(sheet)
try:
    font = ImageFont.truetype("arialbd.ttf", 26)
except OSError:
    font = ImageFont.load_default()
for c, text in enumerate(HEADS):
    d.text((PAD + c * (W + PAD) + 10, 8), text, fill=(235, 236, 240), font=font)
y = top
for row, h in zip(ROWS, heights):
    for c, entry in enumerate(row):
        sheet.paste(cell(entry, h), (PAD + c * (W + PAD), y))
    y += h + PAD
d.text((PAD + 10, y + 2), "this version, no wing: deck shut", fill=(235, 236, 240), font=font)
y += 38
for c, entry in enumerate(SHUT):
    sheet.paste(cell(entry, SHUT_H), (PAD + c * (W + PAD), y))
sheet.save(out, quality=92)
print(sheet.size)
