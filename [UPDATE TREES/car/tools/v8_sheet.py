# The eighth version's preview sheet: real car | eighth (new) | seventh (in the car model Studio now). The corner beams circled where they changed.
# python -I v8_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
REFS = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\references\roadster-rear"
SIDE = r"C:\Users\physt\AppData\Local\Temp\claude\b07dc0221fa454cb\a2e54ee6-a97f-4810-8326-bc441710e063\images\4.png"
W = 640
PAD = 8
RING = (255, 200, 0)


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name)


DAY = (0, 200, 634, 551)
CHASE = (60, 200, 580, 500)
F34 = (0, 150, 634, 620)
SIDEV = (30, 300, 620, 470)
TOPV = (0, 60, 634, 700)
# rings: boxes in the CROP's own pixels
DAY_RINGS = [(8, 85, 100, 245), (534, 85, 626, 245)]
REAL_DAY_RINGS = [(20, 175, 178, 355), (677, 175, 828, 355)]  # in the daylight photo crop (850 x 470 from (300, 330)): the beams, as on v8_back_frame_which_part.jpg mark 1
CHASE_RINGS = [(18, 170, 100, 255), (420, 170, 502, 255)]
ROWS = [
    ("straight behind (the daylight photo's camera): the corner beams now body colour, as on the real car", (os.path.join(REFS, "rear_daylight_straight.png"), (300, 330, 1150, 800), REAL_DAY_RINGS),
     (blob("1793926572877-e3exg1.jpg"), DAY, DAY_RINGS), (blob("1793926587267-zzovjw.jpg"), DAY, DAY_RINGS)),
    ("chase camera, as you drive (left: your own rear picture, brightened)", (os.path.join(REFS, "crop_rear_x3_brightened.jpg"), None, None),
     (blob("1793926596584-9f4duh.jpg"), CHASE, CHASE_RINGS), (blob("1793926592989-ap6on0.jpg"), CHASE, CHASE_RINGS)),
    ("front 3/4: the fender's top one flat face, the side crease straight over the wheel", (os.path.join(CAR, "ref_front34_user_2026-11-05.png"), (150, 170, 1050, 530), None),
     (blob("1793926613661-04v0ky.jpg"), F34, None), (blob("1793926609514-v4dcjh.jpg"), F34, None)),
    ("from above the front: the seventh's bulge over the front wheel is gone", None,
     (blob("1793926642354-o950ky.jpg"), TOPV, None), (blob("1793926638350-qdsdfz.jpg"), TOPV, None)),
    ("side: the same as the seventh except the fender over the front wheel", (SIDE, (40, 118, 460, 238), None),
     (blob("1793926631495-xqtgjs.jpg"), SIDEV, None), (blob("1793926628013-d8ixzv.jpg"), SIDEV, None)),
]
HEADS = ("real car", "eighth (new)", "seventh (in your Studio now)")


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
    ox, oy = (W - sw) // 2, (h - sh) // 2
    im.paste(src, (ox, oy))
    if entry[2]:
        d = ImageDraw.Draw(im)
        for b in entry[2]:
            d.ellipse((ox + b[0] * k, oy + b[1] * k, ox + b[2] * k, oy + b[3] * k), outline=RING, width=4)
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
