# The eighth version's back from the chase camera (top) and straight behind (bottom), its parts numbered, to ask which read "way too bulky and complex".
# python -I v9_back_marks.py <in: scratchpad v8_back_now_zoom.png> <out>
import sys
from PIL import Image, ImageDraw, ImageFont

src, out = sys.argv[1:3]
im = Image.open(src).convert("RGB")
d = ImageDraw.Draw(im)
try:
    font = ImageFont.truetype("arialbd.ttf", 34)
    small = ImageFont.truetype("arialbd.ttf", 24)
except OSError:
    font = small = ImageFont.load_default()
COL = {"1": (255, 205, 0), "2": (255, 90, 200), "3": (0, 225, 255), "4": (120, 255, 120)}
BOT = 535  # the straight-behind picture starts here
# (label, box) in the picture's pixels: 1 the corner hooks, 2 the black band under the panel, 3 the bar under the openings, 4 the exhaust box (rings + openings: my reading of "the engine part")
MARKS = [
    ("1", (30, 185, 195, 380)), ("1", (1040, 185, 1210, 380)),
    ("2", (100, 245, 262, 332)), ("2", (968, 245, 1140, 332)),
    ("3", (285, 398, 950, 500)),
    ("4", (262, 250, 968, 402)),
    ("1", (30, BOT + 205, 190, BOT + 420)), ("1", (1050, BOT + 205, 1215, BOT + 420)),
    ("2", (100, BOT + 205, 262, BOT + 290)), ("2", (978, BOT + 205, 1140, BOT + 290)),
    ("3", (275, BOT + 410, 960, BOT + 490)),
    ("4", (258, BOT + 215, 980, BOT + 410)),
]
for label, b in MARKS:
    d.rectangle(b, outline=COL[label], width=4)
    tx, ty = b[0] + 6, b[1] + 4
    d.rectangle((tx - 3, ty - 2, tx + 24, ty + 36), fill=(0, 0, 0))
    d.text((tx, ty), label, fill=COL[label], font=font)
d.text((14, 6), "chase camera (as you drive)", fill=(255, 255, 255), font=small)
d.text((14, BOT + 6), "straight behind", fill=(255, 255, 255), font=small)
im.save(out, quality=92)
print(im.size)
