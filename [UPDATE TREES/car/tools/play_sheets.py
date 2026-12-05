# [UPDATE TREES/car/tools/play_sheets.py: the two sheets of the real test: your sheet | new car | published car, and the rest of what was checked.
# python -I play_sheets.py <tool-results folder> <ref crops folder> <out folder>
import sys
from PIL import Image, ImageDraw, ImageFont
shots, ref, out = sys.argv[1], sys.argv[2], sys.argv[3]
font = ImageFont.truetype("arial.ttf", 26)
small = ImageFont.truetype("arial.ttf", 20)
P = "mcp-robloxstudio-blob-%s.jpg"
def fit(im, w, h):
    r = min(w / im.width, h / im.height)
    return im.resize((int(im.width * r), int(im.height * r)), Image.LANCZOS)
def shot(name, box=None):
    im = Image.open(shots + "\\" + P % name).convert("RGB")
    return im.crop(box) if box else im

# 1: the three cars, row by row
W, RH, GAP = 760, 400, 8
rows = [
    ("Front 3/4", ("front34.png", (20, 170, 1740, 950)), ("1793830376261-qvxueg", (380, 140, 1500, 640)), ("1793830424004-kl1km6", (300, 170, 1510, 640))),
    ("Back 3/4", ("rear34.png", (40, 220, 1740, 930)), ("1793830391735-ms55rf", (470, 140, 1590, 650)), ("1793830418882-ztylkh", (450, 170, 1650, 640))),
    ("Side", ("side.png", (60, 60, 1960, 640)), ("1793830397725-fik2c1", (540, 240, 1380, 500)), ("1793830444381-ct064l", (520, 270, 1400, 500))),
    ("Chase camera", ("rear.png", (60, 60, 1160, 690)), ("1793830411846-fhg3n8", (650, 190, 1250, 530)), ("1793830428919-wd6j1h", (650, 190, 1250, 530))),
]
sheet = Image.new("RGB", (W * 3 + GAP * 4, 44 + (RH + GAP) * len(rows)), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(("Your sheet", "New car, real test", "Published car, same test")):
    d.text((GAP + i * (W + GAP) + 8, 8), t, fill=(240, 240, 240), font=font)
y = 44
for label, a, b, c in rows:
    ims = [Image.open(ref + "\\" + a[0]).convert("RGB").crop(a[1]), shot(*b), shot(*c)]
    for i, im in enumerate(ims):
        f = fit(im, W, RH)
        sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    d.rectangle((GAP, y, GAP + 16 + d.textlength(label, font=small), y + 26), fill=(0, 0, 0))
    d.text((GAP + 8, y + 2), label, fill=(255, 255, 255), font=small)
    y += RH + GAP
sheet.save(out + "\\v2_real_test_sheet_new_published.jpg", quality=90)
print(sheet.size)

# 2: everything else that was looked at
W2, H2 = 760, 302
cells = [
    ("Night", "1793829802630-1738bv", (380, 90, 1700, 640)),
    ("Low graphics, night", "1793829813545-k7d7py", (380, 90, 1700, 640)),
    ("Low graphics, day", "1793829823790-wlmezp", (380, 90, 1700, 640)),
    ("Paints and rims", "1793830132712-mp3jnn", None),
    ("Window tints", "1793830150305-0b4r5k", (150, 250, 1760, 500)),
    ("VIP plate, title screen", "1793830534385-iifo5g", None),
    ("Shop", "1793830456793-g5ihzu", (710, 130, 1890, 740)),
    ("Garage", "1793830273719-w1fw3s", (700, 120, 1914, 740)),
    ("Plain plate", "1793830640190-7d945p", None),
    ("Doors open", "1793830651029-jcyjw3", None),
    ("First person", "1793829899830-n4j53j", None),
    ("FLY + BOOST from above", "1793830692623-z3se08", (560, 0, 1360, 761)),
]
cols = 3
n_rows = (len(cells) + cols - 1) // cols
sheet = Image.new("RGB", (W2 * cols + GAP * (cols + 1), GAP + (H2 + GAP) * n_rows), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, (label, name, box) in enumerate(cells):
    x = GAP + (i % cols) * (W2 + GAP)
    y = GAP + (i // cols) * (H2 + GAP)
    f = fit(shot(name, box), W2, H2)
    sheet.paste(f, (x + (W2 - f.width) // 2, y + (H2 - f.height) // 2))
    d.rectangle((x, y, x + 16 + d.textlength(label, font=small), y + 26), fill=(0, 0, 0))
    d.text((x + 8, y + 2), label, fill=(255, 255, 255), font=small)
sheet.save(out + "\\v2_real_test_details.jpg", quality=88)
print(sheet.size)
