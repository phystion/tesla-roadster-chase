"""old_vs_new_side.png: the round-4 side view (uploaded as Nightfall2) over the round-5 one, and the same for the black
silhouettes, labelled. Run with any Python that has Pillow, after model.py:  python sheet.py"""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
R = os.path.join(HERE, "renders")
OLD = os.path.join(R, "rounds", "round4", "side.png")
NEW = os.path.join(R, "side.png")
SIL_NEW = os.path.join(R, "silhouette_side.png")
SIL_OLD = os.path.join(R, "rounds", "round4", "silhouette_side.png")


def crop(im):
    """The middle band of a 1280 x 960 side view (the car sits between rows ~250 and ~700)."""
    w, h = im.size
    return im.crop((0, int(h * 0.27), w, int(h * 0.73)))


def label(im, text):
    d = ImageDraw.Draw(im)
    try:
        f = ImageFont.truetype("arial.ttf", 30)
    except OSError:
        f = ImageFont.load_default()
    d.rectangle((0, 0, 20 + 17 * len(text), 44), fill=(20, 20, 24))
    d.text((10, 6), text, fill=(240, 240, 240), font=f)
    return im


tiles = [label(crop(Image.open(OLD).convert("RGB")), "ROUND 4 (as uploaded): side"),
         label(crop(Image.open(NEW).convert("RGB")), "ROUND 5: side")]
if os.path.exists(SIL_NEW):
    if os.path.exists(SIL_OLD):
        tiles.append(label(crop(Image.open(SIL_OLD).convert("RGB")), "ROUND 4: silhouette"))
    tiles.append(label(crop(Image.open(SIL_NEW).convert("RGB")), "ROUND 5: silhouette"))
w = max(t.size[0] for t in tiles)
sheet = Image.new("RGB", (w, sum(t.size[1] for t in tiles) + 8 * (len(tiles) - 1)), (255, 255, 255))
y = 0
for t in tiles:
    sheet.paste(t, (0, y))
    y += t.size[1] + 8
sheet.save(os.path.join(R, "old_vs_new_side.png"))
print("wrote", os.path.join(R, "old_vs_new_side.png"), sheet.size)
