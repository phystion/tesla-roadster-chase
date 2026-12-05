"""A stand-in for the game's static centre-screen picture (800 x 387, after the stills in systems3\\stills): for renders only.

python tools/make_screen_png.py OUT.png
"""
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = 800, 387
im = Image.new("RGB", (W, H), (8, 9, 12))
d = ImageDraw.Draw(im)
d.line([(20, 30), (W - 20, 30)], fill=(150, 20, 28), width=3)
try:
    big = ImageFont.truetype("arialbd.ttf", 96)
    small = ImageFont.truetype("arial.ttf", 26)
except OSError:
    big = small = ImageFont.load_default()
d.text((W - 170, 6), "P R N D", fill=(200, 200, 205), font=small)
# the car, from above: a white rounded body with a dark glass
d.rounded_rectangle([90, 140, 330, 250], radius=40, fill=(235, 236, 240))
d.rounded_rectangle([150, 160, 270, 230], radius=24, fill=(20, 20, 26))
d.rectangle([86, 160, 96, 230], fill=(200, 30, 40))
d.text((470, 80), "0", fill=(240, 240, 244), font=big)
d.text((470, 190), "MPH", fill=(200, 200, 205), font=small)
for k, w in enumerate((260, 190, 120)):
    y = 250 + k * 36
    d.rectangle([470, y, 470 + 280, y + 8], fill=(60, 12, 16))
    d.rectangle([470, y, 470 + w, y + 8], fill=(220, 30, 40))
im.save(sys.argv[1])
print("wrote", sys.argv[1])
