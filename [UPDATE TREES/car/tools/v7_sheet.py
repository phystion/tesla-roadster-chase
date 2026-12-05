# The seventh version's preview sheet: real car | this version | last upload (sixth). Rows from the photos' own fitted cameras where there is a photo.
# python -I v7_sheet.py <tool-results folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageFont

tr, out = sys.argv[1:3]
CAR = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[UPDATE TREES\car\shots"
REFS = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\assets\references\roadster-rear"
W = 640
PAD = 8


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name)


def centred(box):
    wide = (box[2] - box[0]) / (box[3] - box[1]) * 761
    return (int(957 - wide / 2), 0, int(957 + wide / 2), 761)


B3 = (95, 35, 450, 280)
B4 = (20, 15, 190, 195)
BD = (300, 330, 1150, 800)
B1 = (150, 170, 1050, 530)
FLAP = (280, 150, 1320, 620)
CH = (680, 200, 1240, 520)
ROWS = [
    ("rear shot, wing up", (os.path.join(CAR, "ref_rear_user_2026-11-05.png"), B3), (blob("1793909087221-2xed0d.jpg"), centred(B3)), (blob("1793909032422-9plclz.jpg"), centred(B3)), 430),
    ("straight behind", (os.path.join(REFS, "rear_daylight_straight.png"), BD), (blob("1793909227692-6x1ddl.jpg"), centred(BD)), (blob("1793909235528-y45l8m.jpg"), centred(BD)), 350),
    ("wing up: endplates, hole", (os.path.join(CAR, "ref_wingside_user_2026-11-05.webp"), (130, 300, 760, 640)), (blob("1793909247325-zub4s1.jpg"), FLAP), (blob("1793907625247-ttbu6q.jpg"), FLAP), 300),
    ("chase camera", None, (blob("1793909256312-l1hrfd.jpg"), CH), (blob("1793906789252-lbtce3.jpg"), CH), 360),
    ("overhead, lid shut", (os.path.join(CAR, "ref_top_user_2026-11-05.png"), B4), (blob("1793909270079-9pgsyn.jpg"), centred(B4)), (blob("1793909276976-l1q878.jpg"), centred(B4)), 560),
    ("front", (os.path.join(CAR, "ref_front34_user_2026-11-05.png"), B1), (blob("1793909285479-4uxnk9.jpg"), (430, 0, 1914, 761)), (blob("1793909292209-kyt1du.jpg"), (430, 0, 1914, 761)), 330),
    ("side window where the door glass ends, very close", None, (blob("1793908918488-125nzy.jpg"), (400, 0, 1700, 761)), (blob("1793907918944-d0k800.jpg"), (400, 0, 1700, 761)), 380),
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
LABEL = 30
total = top + sum(r[4] + LABEL for r in ROWS) + (len(ROWS) + 1) * PAD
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
for row in ROWS:
    d.text((PAD + 10, y + 4), row[0], fill=(170, 174, 182), font=small)
    y += LABEL
    for c in range(3):
        sheet.paste(cell(row[c + 1], row[4]), (PAD + c * (W + PAD), y))
    y += row[4] + PAD
sheet.save(out, quality=92)
print(sheet.size)
