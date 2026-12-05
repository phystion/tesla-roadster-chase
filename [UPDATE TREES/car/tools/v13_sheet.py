# The thirteenth round's preview sheet: reference | new | in your Studio now. The glass solid, the edges straight, the nozzles inside, the back's corners thin and open, grey rings.
# python -I v13_sheet.py <tool-results folder> <user images folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, imgs, out = sys.argv[1:4]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
REF = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\references\roadster-rear"
WING = os.path.join(CAR, "ref_wingside_user_2026-11-05.webp")
HIGH = os.path.join(CAR, "ref_rear_high_user_2026-11-06.webp")
NIGHT = os.path.join(CAR, "ref_rear_night_user_2026-11-06.webp")
STAGE = os.path.join(CAR, "ref_rear_user_2026-11-05.png")
DAY = os.path.join(REF, "rear_daylight_straight.png")
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


FULL = (0, 0, 634, 779)
GLASS = (0, 150, 634, 640)
FIN = (0, 120, 634, 640)
SIDE = (0, 160, 634, 620)
NOZ = (100, 250, 634, 700)
BACK = (0, 203, 634, 576)
CORNER = (0, 60, 634, 700)
R34 = (0, 200, 634, 700)
ROWS = [
    ("the rear glass from the driving camera: solid now (the seats showed through its last 2 % as the two light lines in your picture)", (os.path.join(imgs, "11.png"), (0, 0, 165, 79)),
     (blob("1793972013790-qvw10k"), GLASS), (blob("1793972034093-qhmznh"), GLASS)),
    ("the edges, driving camera: the rear glass's side and the fin's crest straight (the glass's edge bulged, the crest rose and bent)", (HIGH, (120, 150, 760, 760)),
     (blob("1793972040094-9jx7ce"), FIN), (blob("1793972041213-841tkk"), FIN)),
    ("the side: the band's white edge, the shoulder and the window line now smooth lines; the jet nozzle no longer pokes out of the band (left)", (WING, (480, 330, 1260, 830)),
     (blob("1793972050450-hi35r5"), SIDE), (blob("1793972051666-5nkfqo"), SIDE)),
    ("the clipping on the side: the jet nozzle behind the front wheel (and ahead of each rear wheel) poked out of the set-in band", None,
     (blob("1793972059707-jle1tb"), NOZ), (blob("1793972060672-ee17fv"), NOZ)),
    ("the back, straight behind: the light panel out to the corners (no black decal), the corners one thin piece, the rings grey", (DAY, (300, 300, 1150, 800)),
     (blob("1793972112223-sbi8t0"), BACK), (blob("1793972113328-nehsp3"), BACK)),
    ("a back corner: under the panel's end the gap is open into the car, the thin piece on its outside (the reflector on its arm)", (STAGE, (95, 85, 300, 265)),
     (blob("1793972120095-w3mjyt"), CORNER), (blob("1793972121241-jvs66h"), CORNER)),
    ("rear three-quarter", (NIGHT, (230, 260, 1460, 820)),
     (blob("1793972127472-bkeqnh"), R34), (blob("1793972128607-09j0hu"), R34)),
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
