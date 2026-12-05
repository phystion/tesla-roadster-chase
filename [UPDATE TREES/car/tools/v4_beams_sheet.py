# The back's corner beams, marked, on the user's picture and on this version. python -I v4_beams_sheet.py <tool-results folder> <photos folder> <references folder> <out>
import os
import sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFont

tr, photos, refs, out = sys.argv[1:5]


def blob(name):
    return os.path.join(tr, "mcp-robloxstudio-blob-" + name + ".jpg")


CW, CH = 1156, 765
PAD = 8
pic = Image.open(os.path.join(refs, "rear_beams_left_right_user_2026-11-04.png")).convert("RGB").crop((105, 50, 445, 275)).resize((CW, CH), Image.LANCZOS)
pic = ImageEnhance.Brightness(pic).enhance(1.7)
mine = Image.open(blob("1793843082867-wgmfe0")).convert("RGB").crop((152, 88, 958, 621)).resize((CW, CH), Image.LANCZOS)
try:
    font = ImageFont.truetype("arialbd.ttf", 34)
except OSError:
    font = ImageFont.load_default()


def marks(im, boxes, text):
    d = ImageDraw.Draw(im)
    for b in boxes:
        d.ellipse(b, outline=(60, 225, 255), width=6)
    d.rectangle((0, 0, 8 + d.textlength(text, font=font) + 8, 46), fill=(14, 15, 17))
    d.text((8, 4), text, fill=(235, 236, 240), font=font)
    return im


def fit(path, box, w):
    im = Image.open(path).convert("RGB").crop(box)
    return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


BEAMS = [(24, 235, 262, 735), (866, 235, 1104, 735)]
w3 = (2 * CW + PAD - 2 * PAD) // 3
day = fit(os.path.join(refs, "rear_daylight_straight.png"), (300, 330, 1150, 795), w3)
m34 = fit(blob("1793843084446-2murve"), (40, 180, 1060, 620), w3)
shop = fit(blob("1793843087725-czr3a4"), (40, 180, 1060, 620), w3)
h2 = max(day.height, m34.height, shop.height)
sheet = Image.new("RGB", (2 * CW + 3 * PAD, CH + h2 + 3 * PAD), (14, 15, 17))
sheet.paste(marks(pic, BEAMS, "your picture (brightened)"), (PAD, PAD))
sheet.paste(marks(mine, BEAMS, "this version"), (2 * PAD + CW, PAD))
y = CH + 2 * PAD
sheet.paste(marks(day, [], "the real car in daylight"), (PAD, y))
sheet.paste(marks(m34, [], "this version"), (2 * PAD + w3, y))
sheet.paste(marks(shop, [], "the solid plate, as the shop draws it"), (3 * PAD + 2 * w3, y))
sheet.save(out, quality=92)
print(sheet.size)
