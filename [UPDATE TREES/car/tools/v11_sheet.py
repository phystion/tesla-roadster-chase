# The eleventh version's preview sheet: reference | new | in your Studio now.
# python -I v11_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
SHEET = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\references\roadster-rear\reference_sheet.png"
HIGH_PHOTO = os.path.join(CAR, "ref_rear_high_user_2026-11-06.webp")
NIGHT = os.path.join(CAR, "ref_rear_night_user_2026-11-06.webp")
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


HIGH = (100, 0, 852, 752)  # the square photo's frame in the 952 x 752 viewport
R34 = (60, 170, 952, 700)
CHASE = (190, 180, 762, 520)
DECK = (0, 100, 952, 700)
SIDE = (90, 270, 830, 500)
ROWS = [
    ("your high rear view, from its camera, the game's day light: the glass sunk between the fins, a light panel round the plate, black corners, a slim red line",
     (HIGH_PHOTO, None), (blob("1793956313334-0sczrz"), HIGH), (blob("1793955574434-3qb1zv"), HIGH)),
    ("the same, light from the side like the photo's: the fins' inner walls and the triangles behind the glass",
     (HIGH_PHOTO, None), (blob("1793956317754-yhb6m7"), HIGH), (blob("1793956322237-0rmtz5"), HIGH)),
    ("rear three-quarter, about your night photo's angle (day light)",
     (NIGHT, (560, 260, 1600, 790)), (blob("1793955879143-sr4lg7"), R34), (blob("1793956326978-m222mk"), R34)),
    ("the deck from above and behind", (HIGH_PHOTO, (60, 380, 1748, 1150)),
     (blob("1793955886599-ghuiga"), DECK), (blob("1793956331413-8qspdp"), DECK)),
    ("the game's chase camera", None,
     (blob("1793955846267-p0ww8q"), CHASE), (blob("1793955852096-8kqhcy"), CHASE)),
    ("from the side: the line over the back unchanged (26 pixels differ, at the window's tip and the lamp)", (SHEET, (0, 330, 706, 560)),
     (blob("1793955858396-450sjr"), SIDE), (blob("1793955862361-odtydg"), SIDE)),
]
HEADS = ("reference", "new (eleventh)", "in your Studio now")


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
