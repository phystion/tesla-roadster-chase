# [UPDATE TREES/car/tools/v3_play_sheets.py: the third version in a real test. python -I v3_play_sheets.py <tool-results folder> <photos folder> <out folder>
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
rows = [
    ("Side", photo("4.png", (35, 120, 465, 250)), shot("1793835454414-ed8h9n", (540, 240, 1380, 500)), shot("1793830397725-fik2c1", (540, 240, 1380, 500))),
    ("Front 3/4", photo("6.png", (170, 190, 1030, 530)), shot("1793835447516-rh6gah", (530, 180, 1370, 560)), shot("1793830376261-qvxueg", (380, 140, 1500, 640))),
    ("Back 3/4, wing up", photo("3.png", (370, 220, 1170, 590)), shot("1793835463777-qbmwfq", (480, 130, 1430, 620)), shot("1793830391735-ms55rf", (470, 140, 1590, 650))),
    ("Straight from behind", photo("5.png", (5, 40, 265, 250)), shot("1793836120639-qnt572", (630, 205, 1290, 545)), shot("1793830411846-fhg3n8", (650, 190, 1250, 530))),
    ("Door lines, one side window", photo("2.png", (540, 240, 1100, 620)), shot("1793834993162-5kv68h", (60, 180, 800, 650)), shot("1793830397725-fik2c1", (780, 270, 1200, 470))),
]
sheet = Image.new("RGB", (W * 3 + GAP * 4, 44 + (RH + GAP) * (len(rows) + 1)), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(("The real car", "This version", "The last version")):
    d.text((GAP + i * (W + GAP) + 8, 8), t, fill=(240, 240, 240), font=font)
def label(x, y, text):
    d.rectangle((x, y, x + 16 + d.textlength(text, font=small), y + 26), fill=(0, 0, 0))
    d.text((x + 8, y + 2), text, fill=(255, 255, 255), font=small)
y = 44
for row in rows:
    for i, im in enumerate(row[1:]):
        f = fit(im, W, RH)
        sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    label(GAP, y, row[0])
    y += RH + GAP
cells = [("The real wing coming up", photo("8.png", (40, 10, 460, 294))), ("This wing coming up (garage display)", shot("1793834975748-fhtoxt", (180, 230, 780, 640))), ("Shut: it's the deck", shot("1793834980105-c0dl9d", (180, 230, 780, 640)))]
for i, (t, im) in enumerate(cells):
    f = fit(im, W, RH)
    sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    label(GAP + i * (W + GAP), y, t)
sheet.save(out + "\\v3_real_test_real_car_new_last.jpg", quality=90)
print(sheet.size)

W2, H2 = 760, 302
cells = [
    ("Chase view", "1793836125917-bf44np", (560, 170, 1360, 530)),
    ("Night", "1793835578366-7hk3s0", (380, 130, 1500, 640)),
    ("Low graphics", "1793835588843-642e6y", (420, 120, 1480, 640)),
    ("Wing finishes and paints", "1793835488631-liqesn", (100, 230, 1340, 480)),
    ("Gold wing", "1793836104683-4mwedm", (500, 220, 1340, 720)),
    ("Shop", "1793835613322-e3u6aj", (710, 130, 1890, 740)),
    ("Garage", "1793835699833-5l9d1f", (760, 130, 1890, 740)),
    ("Title screen", "1793836014687-r6o7x9", (560, 200, 1500, 700)),
    ("BOOST", "1793835633048-qp4i56", (540, 100, 1400, 560)),
    ("FLY + BOOST", "1793835650481-o0en7p", (540, 0, 1500, 761)),
    ("Butterfly doors", "1793835810558-r5t56v", (300, 0, 1420, 740)),
    ("Gull-wing doors", "1793836113345-m7uii4", (440, 150, 1400, 700)),
    ("Underglow", "1793836006018-p9c0gt", (300, 60, 1300, 500)),
    ("First person", "1793836132665-6jceg9", None),
]
cols = 3
n_rows = (len(cells) + cols - 1) // cols
sheet = Image.new("RGB", (W2 * cols + GAP * (cols + 1), GAP + (H2 + GAP) * n_rows), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, (lab, name, box) in enumerate(cells):
    x = GAP + (i % cols) * (W2 + GAP)
    y = GAP + (i // cols) * (H2 + GAP)
    f = fit(shot(name, box), W2, H2)
    sheet.paste(f, (x + (W2 - f.width) // 2, y + (H2 - f.height) // 2))
    d.rectangle((x, y, x + 16 + d.textlength(lab, font=small), y + 26), fill=(0, 0, 0))
    d.text((x + 8, y + 2), lab, fill=(255, 255, 255), font=small)
sheet.save(out + "\\v3_real_test_details.jpg", quality=88)
print(sheet.size)
