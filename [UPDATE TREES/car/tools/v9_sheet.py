# The ninth version's preview sheet: real car | ninth (new) | eighth (in the car model Studio now). The back only.
# python -I v9_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
REFS = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\references\roadster-rear"
STAGE = r"C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a2e54ee6-a97f-4810-8326-bc441710e063\images\3.png"
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name)


STAGEV = (0, 166, 648, 585)
DAY = (0, 197, 648, 555)
CHASE = (70, 200, 580, 500)
CORNER = (0, 60, 648, 700)
ROWS = [
    ("rear 3/4 from the stage photo's own camera: under the panel all black, as on the real car", (STAGE, (380, 200, 1000, 600)),
     (blob("1793947664576-mkjpds.jpg"), STAGEV), (blob("1793947671689-3vixuf.jpg"), STAGEV)),
    ("straight behind, from the daylight photo's camera", (os.path.join(REFS, "rear_daylight_straight.png"), (300, 330, 1150, 800)),
     (blob("1793947679702-l54kvg.jpg"), DAY), (blob("1793947095292-7mn3yt.jpg"), DAY)),
    ("chase camera, as you drive (left: your rear picture)", (os.path.join(CAR, "ref_rear_user_2026-11-05.png"), (95, 35, 450, 280)),
     (blob("1793947689374-xqc05h.jpg"), CHASE), (blob("1793947110059-b6f23o.jpg"), CHASE)),
    ("the left corner up close (left: the daylight photo's corner, straight on)", (os.path.join(REFS, "rear_daylight_straight.png"), (300, 400, 760, 800)),
     (blob("1793947648886-lvmevw.jpg"), CORNER), (blob("1793947282547-4bxneo.jpg"), CORNER)),
]
HEADS = ("real car", "ninth (new)", "eighth (in your Studio now)")


def heights(row):
    hs = []
    for e in row[1:]:
        if e is None:
            continue
        if e[1]:
            w, h = e[1][2] - e[1][0], e[1][3] - e[1][1]
        else:
            w, h = Image.open(e[0]).size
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
