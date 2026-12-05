# The back at one scale, the daylight photo over the seventh version, with the parts that could be "the back frame" numbered on both. python -I v8_back_marks.py <in> <out>
import sys
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1:3]
im = Image.open(src).convert("RGB")
d = ImageDraw.Draw(im)
try:
    font = ImageFont.truetype("arialbd.ttf", 34)
    small = ImageFont.truetype("arialbd.ttf", 26)
except OSError:
    font = small = ImageFont.load_default()
OFF = 712  # ours starts here
# (label, box on the photo, box on ours), boxes x0, y0, x1, y1
MARKS = [
    ("1", (40, 270, 255, 520), (36, 1035, 230, 1185)),
    ("1", (1020, 270, 1225, 520), (1040, 1035, 1218, 1185)),
    ("2", (258, 330, 312, 625), (255, 1045, 300, 1335)),
    ("2", (972, 330, 1022, 625), (958, 1045, 1002, 1335)),
    ("3", (110, 150, 1155, 202), (100, 862, 1150, 910)),
    ("4", (80, 395, 1180, 720), None),
]
COL = {"1": (255, 210, 0), "2": (0, 230, 255), "3": (255, 70, 200), "4": (120, 255, 120)}
for label, a, b in MARKS:
    if label == "4":
        continue
    for box in (a, b):
        if box:
            d.rectangle(box, outline=COL[label], width=4)
            d.text((box[0] + 4, box[1] - 36 if box[1] > 40 else box[3] + 4), label, fill=COL[label], font=font)
d.text((12, 8), "real car (daylight photo)", fill=(255, 255, 255), font=small)
d.text((12, OFF + 8), "ours now (seventh version), same camera and scale", fill=(255, 255, 255), font=small)
im.save(out, quality=92)
print(im.size)
