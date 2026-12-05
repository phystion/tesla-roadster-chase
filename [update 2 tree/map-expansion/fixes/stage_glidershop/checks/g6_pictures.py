# fixes/stage_glidershop/checks/g6_pictures.py (G6 2026-11-28): two offline pictures for the report (NOT renders of the game)
#   g6_colours.png      every glider row's colours before / after, side by side (flat swatches; the game also changed the cloth
#                       from Fabric to SmoothPlastic and the shop's light, which a flat swatch cannot show)
#   g6_admin_hex.png    the Admin Glider seen from straight above, before (gold / carbon stripes) and after (the honeycomb), from
#                       g6_admin_top.json (written by g6_check.luau from the modules' own parts on the fake)
# Run: python g6_pictures.py   (Pillow)
import json, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONT = ImageFont.truetype("arialbd.ttf", 22)
SMALL = ImageFont.truetype("arial.ttf", 17)
BG = (24, 27, 34)
INK = (230, 233, 240)

ROWS = [
    ("Classic", [(214, 52, 48), (240, 240, 236)], [(238, 30, 38), (252, 252, 250)]),
    ("Sunset Dome", [(236, 108, 38), (240, 240, 236)], [(255, 112, 0), (252, 252, 250)]),
    ("Paraglider", [(120, 220, 80), (20, 120, 110)], [(110, 240, 20), (0, 160, 140)]),
    ("Diamond Kite", [(214, 40, 46), (255, 214, 0)], [(238, 24, 36), (255, 212, 0)]),
    ("Delta Wing", [(35, 107, 237), (240, 244, 250), (60, 64, 72)], [(18, 92, 255), (252, 252, 255), (60, 64, 72)]),
    ("Twin Arc", [(180, 30, 50), (235, 239, 244)], [(228, 18, 48), (252, 252, 255)]),
    ("Checker", [(27, 31, 40), (240, 240, 236)], [(16, 18, 24), (252, 252, 250)]),
    ("Neon Pulse", [(255, 60, 200), (150, 80, 255), (60, 230, 255)], [(255, 30, 190), (140, 50, 255), (20, 220, 255)]),
    ("Admin Glider", [(232, 178, 52), (40, 43, 50), (14, 15, 18)], [(255, 184, 20), (40, 43, 50), (14, 15, 18)]),
]


def colours():
    sw, gap, rowh = 64, 10, 84
    left = 190
    colw = 3 * sw + 2 * gap
    w = left + 2 * colw + 120
    h = 70 + rowh * len(ROWS) + 20
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    d.text((left, 20), "BEFORE", font=FONT, fill=INK)
    d.text((left + colw + 60, 20), "AFTER", font=FONT, fill=INK)
    for i, (name, old, new) in enumerate(ROWS):
        y = 60 + i * rowh
        d.text((16, y + 20), name, font=SMALL, fill=INK)
        for j, c in enumerate(old):
            x = left + j * (sw + gap)
            d.rounded_rectangle([x, y, x + sw, y + sw], 8, fill=c, outline=(70, 74, 84), width=2)
        d.text((left + colw + 18, y + 18), "->", font=FONT, fill=(150, 156, 170))
        for j, c in enumerate(new):
            x = left + colw + 60 + j * (sw + gap)
            d.rounded_rectangle([x, y, x + sw, y + sw], 8, fill=c, outline=(70, 74, 84), width=2)
    im.save(os.path.join(HERE, "g6_colours.png"))


def hull(pts):
    pts = sorted(set((round(x, 3), round(y, 3)) for x, y in pts))
    if len(pts) < 3:
        return pts
    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


def admin():
    data = json.load(open(os.path.join(HERE, "g6_admin_top.json")))
    scale, pad = 34, 40
    pw = int(20 * scale)
    ph = int(10 * scale)
    w = pw * 2 + pad * 3
    h = ph + pad * 2 + 40
    im = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(im)
    for k, (key, label) in enumerate((("old", "BEFORE (stripes)"), ("new", "AFTER (honeycomb, 28 parts)"))):
        ox = pad + k * (pw + pad) + pw / 2
        oy = pad + 40 + ph / 2
        d.text((pad + k * (pw + pad), 14), label, font=FONT, fill=INK)
        # lowest first, so the badge lies on top of its cell
        for part in sorted(data[key], key=lambda p: p["y"]):
            pts = hull([(ox + x * scale, oy + z * scale) for x, z in part["c"]])
            d.polygon(pts, fill=tuple(part["rgb"]), outline=(10, 11, 14))
    d.text((pad, h - 26), "seen from above, nose up; open seams between the cells show as the background", font=SMALL, fill=(150, 156, 170))
    im.save(os.path.join(HERE, "g6_admin_hex.png"))


colours()
admin()
print("ok")
