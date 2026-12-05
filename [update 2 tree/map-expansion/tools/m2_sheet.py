# m2_sheet.py (contract M2): a working sheet of the badges m2_badges_dump.luau wrote: per icon a row: the bare icon at
# 96 px, the badge at 120, then the badge at each small size given, enlarged x8 (nearest) and at true pixels.
# Run: python -I m2_sheet.py <badges.json> <out.png> <size> [<size> ...]
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m2_render as R  # noqa: E402

DUMP = json.load(open(sys.argv[1], encoding="utf-8"))
OUT = sys.argv[2]
SIZES = [int(a) for a in sys.argv[3:]]
ITEMS = DUMP["items"]
LAND = (34, 47, 39)


def font(size):
    try:
        return ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", size)
    except OSError:
        return ImageFont.load_default()


def find(kind, name, size, lit):
    for it in ITEMS:
        if it["kind"] == kind and it["name"] == name and it["size"] == size and it.get("lit") == lit:
            return it
    raise KeyError((kind, name, size, lit))


def art(kind, name, size, lit, zoom, pad=3):
    it = find(kind, name, size, lit)
    return Image.fromarray(R.to_rgba8(R.render(it["nodes"], it["centre"], it["size"], zoom, pad=pad)), "RGBA")


rows = []
for it in ITEMS:
    key = (it["name"], it.get("lit"))
    if it["kind"] == "badge" and key not in rows:
        rows.append(key)
UP = 8
ROW = 190
W = 300 + 160 + sum(s * UP + 40 + s + 50 for s in SIZES) + 40
H = 40 + ROW * len(rows)
page = Image.new("RGBA", (W, H), (18, 20, 24, 255))
d = ImageDraw.Draw(page)
x = 460
for s in SIZES:
    d.text((x, 8), "%d px (icon %d)  x%d + true" % (s, int(s * 0.66 + 0.5), UP), font=font(14), fill=(150, 157, 166))
    x += s * UP + 40 + s + 50
for r, (name, lit) in enumerate(rows):
    cy = 40 + r * ROW + ROW // 2
    d.text((8, cy - 80), name + ("" if lit else " (grey)"), font=font(15), fill=(230, 233, 237))
    if lit:
        try:
            im = art("icon", name, 96, True, 1.2, 4)
            page.alpha_composite(im, (20, cy - im.height // 2 + 8))
        except KeyError:
            pass
    im = art("badge", name, 120, lit, 1.0, 8)
    d.rectangle([300 - 74, cy - 74, 300 + 74, cy + 74], fill=LAND)
    page.alpha_composite(im, (300 - im.width // 2, cy - im.height // 2))
    x = 460
    for s in SIZES:
        im = art("badge", name, s, lit, 1, 3)
        big = im.resize((im.width * UP, im.height * UP), Image.NEAREST)
        d.rectangle([x, cy - big.height // 2, x + big.width, cy + big.height // 2], fill=LAND)
        page.alpha_composite(big, (x, cy - big.height // 2))
        tx = x + big.width + 20
        d.rectangle([tx - 6, cy - im.height // 2 - 6, tx + im.width + 6, cy + im.height // 2 + 6], fill=LAND)
        page.alpha_composite(im, (tx, cy - im.height // 2))
        x += s * UP + 40 + s + 50
page.convert("RGB").save(OUT)
print("wrote", OUT, page.size)
