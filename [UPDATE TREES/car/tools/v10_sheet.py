# The tenth version's preview sheet: reference | new | in your Studio now. The high rear view (the regular car), the roof line, the wing open (chase, side) and shut.
# python -I v10_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name)


HIGH = (100, 0, 852, 752)  # the square photo's frame in the 952 x 752 viewport
SEAM = (0, 130, 952, 430)
CHASE = (180, 160, 772, 520)
SIDE = (420, 200, 900, 640)
ROWS = [
    ("your high rear view, the regular car (wing shut), the photo's fitted camera, light from the left: fins along the glass, brass rings",
     (os.path.join(CAR, "ref_rear_high_user_2026-11-06.webp"), None), (blob("1793952168060-zxf0ao.jpg"), HIGH), (blob("1793952202957-174pc6.jpg"), HIGH)),
    ("the roof behind the seats, very close (the light line in your picture)", None,
     (blob("1793951049131-d2gsfx.jpg"), SEAM), (blob("1793951005180-s6q12g.jpg"), SEAM)),
    ("wing open (moving), chase camera: higher and less far back, the red bar clear under it", None,
     (blob("1793950864703-mr1s0s.jpg"), CHASE), (blob("1793951098766-qm0wer.jpg"), CHASE)),
    ("wing open, from the side", None,
     (blob("1793950876212-b8qc2r.jpg"), SIDE), (blob("1793951108611-t8il0u.jpg"), SIDE)),
    ("wing shut (stopped, or no wing item): the deck flush, the back straight", None,
     (blob("1793951128354-on9utz.jpg"), CHASE), None),
]
HEADS = ("reference", "new", "in your Studio now")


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
