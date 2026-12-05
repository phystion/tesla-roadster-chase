# [UPDATE TREES/car/tools/compare_sheet.py: the user's sheet | the new car | the published car, row by row, from Studio shots. python -I compare_sheet.py <ref_crops> <shots> <out>
import sys
from PIL import Image, ImageDraw, ImageFont
ref, shots, out = sys.argv[1], sys.argv[2], sys.argv[3]
font = ImageFont.truetype("arial.ttf", 26)
small = ImageFont.truetype("arial.ttf", 20)
W, GAP = 760, 8
rows = [
    ("Front 3/4", "front34.png", (20, 170, 1740, 950), "front34", (215, 115, 1125, 515)),
    ("Back 3/4", "rear34.png", (40, 220, 1740, 930), "rear34", (265, 110, 1205, 520)),
    ("Side", "side.png", (60, 60, 1960, 640), "side", (385, 205, 985, 395)),
    ("Chase camera / back", "rear.png", (60, 60, 1160, 690), "chase", (440, 145, 920, 430)),
]
def fit(im, w, h):
    r = min(w / im.width, h / im.height)
    return im.resize((int(im.width * r), int(im.height * r)), Image.LANCZOS)
RH = 430
sheet = Image.new("RGB", (W * 3 + GAP * 4, 44 + (RH + GAP) * len(rows)), (13, 14, 18))
d = ImageDraw.Draw(sheet)
for i, t in enumerate(("Your sheet", "New car, in Studio", "Published car, in Studio")):
    d.text((GAP + i * (W + GAP) + 8, 8), t, fill=(240, 240, 240), font=font)
y = 44
for label, rf, rbox, shot, sbox in rows:
    a = Image.open(ref + "\\" + rf).convert("RGB").crop(rbox)
    b = Image.open(shots + "\\n_" + shot + ".png").convert("RGB").crop(sbox)
    c = Image.open(shots + "\\o_" + shot + ".png").convert("RGB").crop(sbox)
    for i, im in enumerate((a, b, c)):
        f = fit(im, W, RH)
        sheet.paste(f, (GAP + i * (W + GAP) + (W - f.width) // 2, y + (RH - f.height) // 2))
    d.rectangle((GAP, y, GAP + 8 + d.textlength(label, font=small) + 8, y + 26), fill=(0, 0, 0))
    d.text((GAP + 8, y + 2), label, fill=(255, 255, 255), font=small)
    y += RH + GAP
sheet.save(out, quality=90)
print(sheet.size, out)
