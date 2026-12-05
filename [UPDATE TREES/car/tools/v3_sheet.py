# [UPDATE TREES/car/tools/v3_sheet.py: the real car's photos | this version | the last version. python -I v3_sheet.py <tool-results folder> <photos folder> <out jpg>
import sys
from PIL import Image, ImageDraw, ImageFont
shots, photos, out = sys.argv[1], sys.argv[2], sys.argv[3]
font = ImageFont.truetype("arial.ttf", 26)
small = ImageFont.truetype("arial.ttf", 20)
P = "mcp-robloxstudio-blob-%s.jpg"
def fit(im, w, h):
    r = min(w / im.width, h / im.height)
    return im.resize((int(im.width * r), int(im.height * r)), Image.LANCZOS)
def shot(name, box=None):
    im = Image.open(shots + "\\" + P % name).convert("RGB")
    return im.crop(box) if box else im
def photo(name, box=None):
    im = Image.open(photos + "\\" + name).convert("RGB")
    return im.crop(box) if box else im
W, RH, GAP = 760, 400, 8
# each row: label, three (caption, image)
rows = [
    ("Side", photo("4.png", (35, 120, 465, 250)), shot("1793834867917-h6ddcb", (170, 250, 920, 490)), shot("1793830397725-fik2c1", (540, 240, 1380, 500))),
    ("Front 3/4", photo("6.png", (170, 190, 1030, 530)), shot("1793834856250-usp00o", (130, 190, 950, 540)), shot("1793830376261-qvxueg", (380, 140, 1500, 640))),
    ("Back 3/4, wing up", photo("3.png", (370, 220, 1170, 590)), shot("1793834875542-08iiu6", (70, 130, 1020, 620)), shot("1793830391735-ms55rf", (470, 140, 1590, 650))),
    ("Straight from behind", photo("5.png", (5, 40, 265, 250)), shot("1793834880352-hfmgeq", (220, 165, 870, 565)), shot("1793830411846-fhg3n8", (650, 190, 1250, 530))),
    ("Door lines, one side window", photo("2.png", (540, 240, 1100, 620)), shot("1793834993162-5kv68h", (60, 180, 800, 650)), shot("1793830397725-fik2c1", (780, 270, 1200, 470))),
]
sheet = Image.new("RGB", (W * 3 + GAP * 4, 44 + (RH + GAP) * (len(rows) + 1)), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(("The real car", "This version", "The last version")):
    d.text((GAP + i * (W + GAP) + 8, 8), t, fill=(240, 240, 240), font=font)
y = 44
def label(x, y, text):
    d.rectangle((x, y, x + 16 + d.textlength(text, font=small), y + 26), fill=(0, 0, 0))
    d.text((x + 8, y + 2), text, fill=(255, 255, 255), font=small)
for row in rows:
    for i, im in enumerate(row[1:]):
        f = fit(im, W, RH)
        sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    label(GAP, y, row[0])
    y += RH + GAP
# the wing: the real one half way up, then this one half way up and shut
cells = [("The real wing coming up", photo("8.png", (40, 10, 460, 294))), ("This wing coming up", shot("1793834975748-fhtoxt", (180, 230, 780, 640))), ("Shut: it's the deck", shot("1793834980105-c0dl9d", (180, 230, 780, 640)))]
for i, (t, im) in enumerate(cells):
    f = fit(im, W, RH)
    sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    label(GAP + i * (W + GAP), y, t)
sheet.save(out, quality=90)
print(sheet.size, out)
