# The sixth version's preview sheet: real car | this version | last upload (fifth), the first four rows from cameras fitted to the photos. python -I v6_sheet.py <tool-results folder> <this session's images> <the earlier photos> <references folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, imgs, photos, refs, out = sys.argv[1:6]
W = 640  # a cell's width
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name)


def centred(box):
    """The part of a 1914 x 761 shot the photo's crop fills (the lab narrows the camera to the crop's height)."""
    wide = (box[2] - box[0]) / (box[3] - box[1]) * 761
    return (int(957 - wide / 2), 0, int(957 + wide / 2), 761)


B3 = (95, 35, 450, 280)
B4 = (20, 15, 190, 195)
BS = (360, 220, 1180, 590)
BD = (300, 330, 1150, 800)
SI = (560, 270, 1310, 500)
FR = (430, 190, 1400, 590)
CH = (680, 200, 1240, 520)
ROWS = [
    # the photo, its crop; this version's shot, its crop; the last version's, its crop; the row's height
    ((os.path.join(imgs, "3.png"), B3), (blob("1793859330460-0ne1vd.png"), centred(B3)), (blob("1793858792941-ju2dfs.png"), centred(B3)), 440),
    ((os.path.join(imgs, "4.png"), B4), (blob("1793859346568-1k309g.png"), centred(B4)), (blob("1793858960017-rek6j0.png"), centred(B4)), 680),
    ((os.path.join(photos, "3.png"), BS), (blob("1793859331748-y0sr0e.png"), centred(BS)), (blob("1793858796336-608u85.png"), centred(BS)), 290),
    ((os.path.join(refs, "rear_daylight_straight.png"), BD), (blob("1793859333239-ktig33.png"), centred(BD)), (blob("1793858799551-tc4i56.png"), centred(BD)), 350),
    ((os.path.join(photos, "4.png"), (30, 90, 490, 260)), (blob("1793859349294-spu43e.png"), SI), (blob("1793858966057-0yziyz.png"), SI), 240),
    ((os.path.join(imgs, "1.png"), (150, 170, 1050, 530)), (blob("1793859347937-bzav6d.png"), FR), (blob("1793858963117-3vj2at.png"), FR), 265),
    (None, (blob("1793859334755-hhzmbl.png"), CH), (blob("1793858942842-guyof7.png"), CH), 370),
]
HEADS = ("real car", "new", "last upload")


def cell(entry, h):
    im = Image.new("RGB", (W, h), (24, 25, 28))
    if entry is None:
        return im
    src = Image.open(entry[0]).convert("RGB")
    if entry[1]:
        src = src.crop(entry[1])
    k = min(W / src.width, h / src.height)
    src = src.resize((max(1, int(src.width * k)), max(1, int(src.height * k))), Image.LANCZOS)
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
