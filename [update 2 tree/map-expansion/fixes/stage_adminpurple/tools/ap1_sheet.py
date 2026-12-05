"""The contact picture for ADMIN PURPLE 2026-11-28: [update 2 tree/map-expansion/reports/AP1_admin_purple.png.

    python -I "[update 2 tree/map-expansion/fixes/stage_adminpurple/tools/ap1_sheet.py"

Row 1: the tile 2 x 2 as the user's sheet showed it (its RGB, alpha dropped) | the same tile over the row's base 78, 8, 128 (what the
car's moving paint is: the arcs over flat violet) | the base alone.
Row 2: the shop bucket with the baked layer (after its upload) at 260 / 96 / 68 / 46 px | the bucket until then (the plain layer tinted
the base) | the paint's own icon at 260 / 96 / 68 / 46 px.
Row 3: a MOCK of RUN FROM THE CIA's last circle and EXCLUSIVE word in the bar's colours (Config.Run: deep 78, 8, 128, shine 150, 45,
240, light 220, 100, 255; the ring's light, the sheen, the word's waves at t = 0 and t = 0.6 s, its edge the deep x 0.4), with the
stand-in picture (nothing uploaded) and with the icon (once uploaded); and a mock of the results card (plate 86, 26, 148, its outline
the plate x 0.55). A drawing of the numbers, not a capture of the game (fonts are Windows', not Michroma).
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", ".."))
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
PB = os.path.join(ROOT, "assets", "icons", "paintbucket")
BASE = (78, 8, 128)
DEEP, SHINE, LIGHT, PLATE = (78, 8, 128), (150, 45, 240), (220, 100, 255), (86, 26, 148)
BG = (20, 23, 28)
INK = (236, 240, 246)


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def font(size, bold=True):
    return ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf" if bold else "C:/Windows/Fonts/segoeui.ttf", size)


def tinted(layer: Image.Image, tint) -> Image.Image:
    a = np.asarray(layer.convert("RGBA")).astype(np.float32)
    a[..., :3] *= np.asarray(tint, dtype=np.float32) / 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def can_with(layer: Image.Image) -> Image.Image:
    c = Image.open(os.path.join(PB, "bucket_body.png")).convert("RGBA")
    c.alpha_composite(layer)
    return c


def paste(sheet, im, xy):
    sheet.paste(im.convert("RGB"), xy, im if im.mode == "RGBA" else None)


def shine(t):
    """AdminRunBar's shine(t): 17 keypoints across the word."""
    lo, hi = SHINE, lerp(LIGHT, (255, 255, 255), 0.15)
    out = []
    glint = (t * 1.8) % 2.2 - 0.6
    for i in range(17):
        x = i / 16
        c = lerp(lo, hi, 0.5 + 0.5 * math.sin((x * 1.3 - t * 1.6) * math.pi * 2))
        g = max(0.0, 1 - abs(x - glint) / 0.18)
        out.append((x, lerp(c, (255, 255, 255), g * 0.85)))
    return out


def seq_at(keys, x):
    for (x0, c0), (x1, c1) in zip(keys, keys[1:]):
        if x0 <= x <= x1:
            return lerp(c0, c1, 0 if x1 == x0 else (x - x0) / (x1 - x0))
    return keys[-1][1]


def word_image(text, size, t):
    f = font(size)
    box = f.getbbox(text, stroke_width=max(1, size // 10))
    w, h = box[2] + 4, box[3] + 4
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text((2, 2), text, font=f, fill=255)
    edge = Image.new("L", (w, h), 0)
    ImageDraw.Draw(edge).text((2, 2), text, font=f, fill=255, stroke_width=max(1, size // 10), stroke_fill=255)
    keys = shine(t)
    grad = np.zeros((h, w, 3), dtype=np.float32)
    for x in range(w):
        grad[:, x] = seq_at(keys, x / max(1, w - 1))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ec = tuple(int(v) for v in lerp(DEEP, (0, 0, 0), 0.6))
    out.paste(Image.new("RGBA", (w, h), ec + (255,)), (0, 0), edge)
    out.paste(Image.fromarray(grad.astype(np.uint8), "RGB").convert("RGBA"), (0, 0), mask)
    return out


def disc(D, picture: Image.Image, angle_deg: float) -> Image.Image:
    """The last circle: the sheen (dark edges, the deep colour in the middle), at 0.15 transparency over the bar; the ring a conic
    gradient deep -> shine -> light -> white -> light; the picture at 0.78 of it."""
    S = D * 3  # drawn big, then down
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx = cy = (S - 1) / 2
    r = np.hypot(xx - cx, yy - cy)
    R = S / 2
    ring_w = max(2, math.floor(D * 0.11)) * 3
    # sheen across x
    u = xx / (S - 1)
    edge_c = np.asarray(lerp(DEEP, (0, 0, 0), 0.55))
    mid = np.asarray(DEEP)
    k = 1 - np.abs(u - 0.5) * 2
    fillc = edge_c[None, None, :] * (1 - k[..., None]) + mid[None, None, :] * k[..., None]
    fillc = fillc * 0.85 + np.asarray(BG) * 0.15
    img = np.zeros((S, S, 4), dtype=np.float32)
    inside = r <= R - ring_w
    img[inside, :3] = fillc[inside]
    img[inside, 3] = 255
    # the ring
    ang = ((np.degrees(np.arctan2(yy - cy, xx - cx)) - angle_deg) % 360) / 360
    keys = [(0, DEEP), (0.45, SHINE), (0.8, LIGHT), (0.94, (255, 255, 255)), (1, LIGHT)]
    ringm = (r > R - ring_w) & (r <= R)
    lut = np.asarray([seq_at(keys, i / 255) for i in range(256)], dtype=np.float32)
    img[ringm, :3] = lut[(ang[ringm] * 255).astype(int)]
    img[ringm, 3] = 255
    out = Image.fromarray(img.astype(np.uint8), "RGBA")
    p = picture.resize((int(S * 0.78), int(S * 0.78)), Image.LANCZOS)
    out.alpha_composite(p, ((S - p.width) // 2, (S - p.height) // 2))
    return out.resize((D, D), Image.LANCZOS)


def glow(D):
    """the glow ring behind the circle in the paint's light"""
    S = D + 40
    g = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    for i in range(14, 0, -1):
        a = int(10 + (14 - i) * 6)
        d.ellipse((20 - i, 20 - i, 20 + D + i, 20 + D + i), outline=LIGHT + (a,), width=2)
    return g


def main():
    tile = Image.open(os.path.join(ROOT, "assets", "paint", "galaxy_adminpurple_tile.png")).convert("RGBA")
    bucket_layer = Image.open(os.path.join(PB, "bucket_galaxy_adminpurple.png")).convert("RGBA")
    plain_layer = tinted(Image.open(os.path.join(PB, "bucket_paint.png")), BASE)
    icon = Image.open(os.path.join(ROOT, "assets", "event", "admin_purple", "paint_icon_512.png")).convert("RGBA")
    can_baked, can_plain = can_with(bucket_layer), can_with(plain_layer)

    W, H = 1900, 1320
    sheet = Image.new("RGB", (W, H), BG)
    dr = ImageDraw.Draw(sheet)
    dr.text((24, 14), "ADMIN PURPLE  (Paint AdminPurple: RUN FROM THE CIA's last reward)", font=font(30), fill=INK)
    # row 1
    y = 70
    T = 420
    N = tile.width
    two = Image.new("RGB", (N * 2, N * 2))
    rgb = tile.convert("RGB")  # alpha dropped, as the user's sheet showed it
    for ox in (0, N):
        for oy in (0, N):
            two.paste(rgb, (ox, oy))
    sheet.paste(two.resize((T, T), Image.LANCZOS), (24, y + 34))
    over = Image.new("RGBA", (N * 2, N * 2), BASE + (255,))
    for ox in (0, N):
        for oy in (0, N):
            over.alpha_composite(tile, (ox, oy))
    sheet.paste(over.convert("RGB").resize((T, T), Image.LANCZOS), (24 + T + 24, y + 34))
    sheet.paste(Image.new("RGB", (70, 250), BASE), (24 + 2 * (T + 24), y + 34))
    f = font(20)
    dr.text((24, y), "the tile you picked (2 x 2, as the sheet)", font=f, fill=INK)
    dr.text((24 + T + 24, y), "the tile over the base 78, 8, 128 (the car)", font=f, fill=INK)
    dr.text((24 + 2 * (T + 24), y), "base", font=f, fill=INK)
    # the car renders the user saw (row A), small, for reference
    for j, n in enumerate(("car_front", "car_rear")):
        p = os.path.join(ROOT, "assets", "paint", "next", "galaxy_adminviolet_%s.png" % n)
        if os.path.exists(p):
            car = Image.open(p).convert("RGB")
            k = min(430 / car.width, 250 / car.height)
            car = car.resize((int(car.width * k), int(car.height * k)), Image.LANCZOS)
            sheet.paste(car, (1010 + j * 440, y + 34))
    dr.text((1010, y), "the sheet's car renders (row A), for reference", font=f, fill=INK)
    dr.text((1010, y + 300), "Images 0 until uploaded: the car wears the plain base", font=font(18, False), fill=(170, 176, 186))
    dr.text((1010, y + 324), "with its door lines (220, 100, 255) till then", font=font(18, False), fill=(170, 176, 186))
    # row 2
    y = 560
    dr.text((24, y), "the shop bucket (AdminPurpleBucket)", font=f, fill=INK)
    paste(sheet, can_baked.resize((260, 260), Image.LANCZOS), (24, y + 34))
    for k2, s in enumerate((96, 68, 46)):
        paste(sheet, can_baked.resize((s, s), Image.LANCZOS), (300, y + 34 + [0, 110, 190][k2]))
    dr.text((440, y), "until uploaded (plain layer x base)", font=f, fill=INK)
    paste(sheet, can_plain.resize((260, 260), Image.LANCZOS), (440, y + 34))
    for k2, s in enumerate((96, 68, 46)):
        paste(sheet, can_plain.resize((s, s), Image.LANCZOS), (716, y + 34 + [0, 110, 190][k2]))
    dr.text((860, y), "the paint's own icon (AdminPurplePaintIcon)", font=f, fill=INK)
    paste(sheet, icon.resize((260, 260), Image.LANCZOS), (860, y + 34))
    for k2, s in enumerate((96, 68, 46)):
        paste(sheet, icon.resize((s, s), Image.LANCZOS), (1136, y + 34 + [0, 110, 190][k2]))
    dr.text((1290, y + 34), "Admin Green's Astra can, its greens", font=font(18, False), fill=(170, 176, 186))
    dr.text((1290, y + 58), "turned to the tile's violets: the paint", font=font(18, False), fill=(170, 176, 186))
    dr.text((1290, y + 82), "surface keeps its circuit lines", font=font(18, False), fill=(170, 176, 186))
    # row 3: the bar's last circle and EXCLUSIVE, mock
    y = 900
    dr.text((24, y), "MOCK: the bar's last circle + EXCLUSIVE (Config.Run colours), and the results card", font=f, fill=INK)
    bar = Image.new("RGB", (1080, 370), (12, 13, 16))
    bd = ImageDraw.Draw(bar)
    # a strip of the track and the nine other marks' look (red fill), for context
    bd.rounded_rectangle((20, 40, 1060, 64), radius=12, fill=(40, 44, 52), outline=(8, 8, 10), width=3)
    bd.rounded_rectangle((20, 40, 600, 64), radius=12, fill=(220, 40, 40))
    for i, (label, D, pic, t) in enumerate((("nothing uploaded", 88, can_plain, 0.0), ("icon uploaded", 88, icon, 0.6), ("small phone size", 52, can_plain, 0.3))):
        cx = 150 + i * 340
        g = glow(D)
        bimg = bar.convert("RGBA")
        bimg.alpha_composite(g, (cx - (D + 40) // 2, 92 - 20))
        bimg.alpha_composite(disc(D, pic, 30 + i * 100), (cx - D // 2, 92))
        wsize = 26 if D > 60 else 17
        wi = word_image("EXCLUSIVE", wsize, t)
        bimg.alpha_composite(wi, (cx - wi.width // 2, 92 + D + 4))
        bar = bimg.convert("RGB")
        bd = ImageDraw.Draw(bar)
        bd.text((cx - 80, 300), label + ("  (t %.1f s)" % t), font=font(16, False), fill=(170, 176, 186))
    sheet.paste(bar, (24, y + 34))
    # the results card
    card = Image.new("RGBA", (300, 370), (0, 0, 0, 0))
    cd = ImageDraw.Draw(card)
    S = 220
    x0, y0 = 40, 40
    outline = tuple(int(v * 0.55) for v in PLATE)
    for i in range(16, 0, -1):
        cd.rounded_rectangle((x0 - i, y0 - i, x0 + S + i, y0 + S + i), radius=24 + i, outline=LIGHT + (int(8 + (16 - i) * 5),), width=2)
    cd.rounded_rectangle((x0, y0, x0 + S, y0 + S), radius=22, fill=PLATE + (255,), outline=outline + (255,), width=max(2, int(S * 0.045)))
    pic = can_plain.resize((int(S * 0.66), int(S * 0.66)), Image.LANCZOS)
    card.alpha_composite(pic, (x0 + (S - pic.width) // 2, y0 + int(S * 0.4) - pic.height // 2))
    ft = font(24)
    tw = ft.getlength("EXCLUSIVE")
    cd.text((x0 + (S - tw) / 2, y0 + S - 44), "EXCLUSIVE", font=ft, fill=LIGHT)
    rc = Image.new("RGB", (300, 370), (22, 18, 34))
    rc.paste(card.convert("RGB"), (0, 0), card)
    sheet.paste(rc, (1130, y + 34))
    dr.text((1130, y + 34 + 300), "results card: plate 86, 26, 148", font=font(16, False), fill=(170, 176, 186))
    dr.text((1130, y + 34 + 322), "outline x 0.55, word 220, 100, 255", font=font(16, False), fill=(170, 176, 186))
    dr.text((1460, y + 34), "Colours (Config.Run)", font=font(20), fill=INK)
    for i, (n, c) in enumerate((("PaintColor", DEEP), ("PaintShine", SHINE), ("PaintLabelColor", LIGHT), ("PaintPlate", PLATE), ("word edge", tuple(int(v) for v in lerp(DEEP, (0, 0, 0), 0.6))))):
        yy = y + 74 + i * 52
        dr.rectangle((1460, yy, 1500, yy + 40), fill=c, outline=tuple(int(v * 0.55) for v in c), width=2)
        dr.text((1512, yy + 8), "%s  %d, %d, %d" % (n, c[0], c[1], c[2]), font=font(18, False), fill=INK)
    out = os.path.join(MX, "reports", "AP1_admin_purple.png")
    sheet.save(out)
    print("sheet", out, sheet.size)


if __name__ == "__main__":
    main()
