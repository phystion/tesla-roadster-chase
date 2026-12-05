"""The contact picture for ADMIN RED 2026-11-28 (round 2): [update 2 tree/map-expansion/reports/AP1_admin_red.png.

    python -I "[update 2 tree/map-expansion/fixes/stage_adminpurple/tools/ap1_red_sheet.py"

Row 1: the trail's palette as a strip (adminred, Config.AnimPalettes; Admin Blue's adminblue under it for comparison), its sparkle's
three colours and the card glint. Row 2: the prize picture (assets/event/admin_red/trail_red_512.png) at 260 / 96 / 68 / 46 px, and
the stand-in until it is uploaded (the shop's TRAIL card art: base + ribbons tinted 255, 48, 40 + white top). Row 3: a MOCK of the
MONEY RUN's shared bar's last circle (EventConfig.Theme: the prize ring orange -> gold -> white, the track's brown) with the stand-in
and with the picture, EXCLUSIVE under it. A drawing of the numbers, not a capture of the game.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", ".."))
MX = os.path.join(ROOT, "[update 2 tree", "map-expansion")
CA = os.path.join(ROOT, "assets", "icons", "cardart", "planb")
RED = [(190, 14, 30), (255, 48, 40), (255, 196, 176), (255, 104, 44)]
BLUE = [(24, 80, 235), (70, 225, 255), (170, 240, 255), (40, 120, 255)]
SPARK = [(255, 255, 255), (255, 170, 150), (255, 60, 40)]
TINT = (255, 48, 40)
BG = (20, 23, 28)
INK = (236, 240, 246)
GREY = (170, 176, 186)
GOLD, DEEP, TRACK, DIM, TEXT_EDGE = (255, 198, 44), (255, 140, 30), (48, 29, 12), (196, 164, 122), (62, 31, 6)


def font(size, bold=True):
    return ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf" if bold else "C:/Windows/Fonts/segoeui.ttf", size)


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def strip(colors, w, h):
    """Config.animSequence: the colours evenly along it, the first again at the end."""
    keys = [(i / len(colors), c) for i, c in enumerate(colors)] + [(1.0, colors[0])]
    a = np.zeros((h, w, 3), dtype=np.float32)
    for x in range(w):
        u = x / (w - 1)
        for (x0, c0), (x1, c1) in zip(keys, keys[1:]):
            if x0 <= u <= x1:
                a[:, x] = lerp(c0, c1, (u - x0) / (x1 - x0))
                break
    return Image.fromarray(a.astype(np.uint8), "RGB")


def tinted(im, tint):
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    a[..., :3] *= np.asarray(tint, dtype=np.float32) / 255.0
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def standin():
    base = Image.open(os.path.join(CA, "trail_base.png")).convert("RGBA")
    fx = tinted(Image.open(os.path.join(CA, "trail_fx.png")), TINT)
    top = Image.open(os.path.join(CA, "trail_top.png")).convert("RGBA")
    out = base.copy()
    out.alpha_composite(fx)
    out.alpha_composite(top)
    side = max(out.size)
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(out, ((side - out.width) // 2, (side - out.height) // 2))
    return sq


def paste(sheet, im, xy):
    sheet.paste(im.convert("RGB"), xy, im)


def disc(D, pic, angle):
    S = D * 3
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    c = (S - 1) / 2
    r = np.hypot(xx - c, yy - c)
    R = S / 2
    ring = max(2, math.floor(D * 0.11)) * 3
    img = np.zeros((S, S, 4), dtype=np.float32)
    inside = r <= R - ring
    img[inside, :3] = np.asarray(TRACK) * 0.85 + np.asarray(BG) * 0.15
    img[inside, 3] = 255
    keys = [(0, DEEP), (0.6, GOLD), (0.92, (255, 255, 255)), (1, GOLD)]
    ang = ((np.degrees(np.arctan2(yy - c, xx - c)) - angle) % 360) / 360
    rm = (r > R - ring) & (r <= R)

    def at(u):
        for (x0, c0), (x1, c1) in zip(keys, keys[1:]):
            if x0 <= u <= x1:
                return lerp(c0, c1, (u - x0) / (x1 - x0))
        return keys[-1][1]

    lut = np.asarray([at(i / 255) for i in range(256)], dtype=np.float32)
    img[rm, :3] = lut[(ang[rm] * 255).astype(int)]
    img[rm, 3] = 255
    out = Image.fromarray(img.astype(np.uint8), "RGBA")
    p = pic.resize((int(S * 0.78), int(S * 0.78)), Image.LANCZOS)
    out.alpha_composite(p, ((S - p.width) // 2, (S - p.height) // 2))
    return out.resize((D, D), Image.LANCZOS)


def main():
    pic = Image.open(os.path.join(ROOT, "assets", "event", "admin_red", "trail_red_512.png")).convert("RGBA")
    sin = standin()
    W, H = 1600, 1180
    sheet = Image.new("RGB", (W, H), BG)
    dr = ImageDraw.Draw(sheet)
    dr.text((24, 14), "ADMIN RED  (Trail AdminRed: the MONEY RUN's group reward)", font=font(30), fill=INK)
    f = font(20)
    y = 70
    dr.text((24, y), "palette adminred (3.2 s a loop), as it runs along the ribbons", font=f, fill=INK)
    sheet.paste(strip(RED, 900, 70), (24, y + 34))
    dr.text((24, y + 116), "Admin Blue's adminblue (unchanged), for comparison", font=font(17, False), fill=GREY)
    sheet.paste(strip(BLUE, 900, 30), (24, y + 142))
    for i, c in enumerate(RED):
        dr.rectangle((24 + i * 225, y + 186, 24 + i * 225 + 36, y + 222), fill=c, outline=tuple(int(v * 0.55) for v in c), width=2)
        dr.text((68 + i * 225, y + 192), "%d, %d, %d" % c, font=font(17, False), fill=INK)
    x0 = 980
    dr.text((x0, y), "sparkle adminred (Admin Blue's numbers)", font=f, fill=INK)
    for i, (c, n) in enumerate(zip(SPARK + [(255, 190, 175)], ["birth", "middle", "death", "card glint"])):
        dr.rectangle((x0, y + 40 + i * 46, x0 + 36, y + 76 + i * 46), fill=c, outline=tuple(int(v * 0.55) for v in c), width=2)
        dr.text((x0 + 48, y + 46 + i * 46), "%s  %d, %d, %d" % (n, c[0], c[1], c[2]), font=font(17, False), fill=INK)
    # row 2
    y = 340
    dr.text((24, y), "its prize picture (AdminRedTrailIcon)", font=f, fill=INK)
    paste(sheet, pic.resize((260, 260), Image.LANCZOS), (24, y + 34))
    for k, s in enumerate((96, 68, 46)):
        paste(sheet, pic.resize((s, s), Image.LANCZOS), (300, y + 34 + [0, 110, 190][k]))
    dr.text((460, y), "until uploaded: the shop's TRAIL card art in its red", font=f, fill=INK)
    paste(sheet, sin.resize((260, 260), Image.LANCZOS), (460, y + 34))
    for k, s in enumerate((96, 68, 46)):
        paste(sheet, sin.resize((s, s), Image.LANCZOS), (736, y + 34 + [0, 110, 190][k]))
    dr.text((900, y + 40), "The TRAIL tab's Astra icon, its cyans turned", font=font(17, False), fill=GREY)
    dr.text((900, y + 64), "red per pixel, with Admin Blue's own glint", font=font(17, False), fill=GREY)
    dr.text((900, y + 88), "in red / white on the ribbons. Local only, id 0.", font=font(17, False), fill=GREY)
    # row 3: the shared bar's last circle
    y = 680
    dr.text((24, y), "MOCK: the MONEY RUN's shared bar, its last circle (EventConfig.Theme)", font=f, fill=INK)
    bar = Image.new("RGBA", (1100, 420), (12, 13, 16, 255))
    bd = ImageDraw.Draw(bar)
    bd.rounded_rectangle((20, 40, 1080, 66), radius=13, fill=TRACK, outline=(22, 13, 5), width=3)
    bd.rounded_rectangle((20, 40, 760, 66), radius=13, fill=GOLD, outline=(96, 44, 4), width=3)
    for i, (label, D, p, a) in enumerate((("nothing uploaded (stand-in)", 96, sin, 40), ("picture uploaded", 96, pic, 160), ("phone size", 56, sin, 260))):
        cx = 170 + i * 360
        bar.alpha_composite(disc(D, p, a), (cx - D // 2, 96))
        fs = 24 if D > 60 else 16
        fo = font(fs)
        tw = fo.getlength("EXCLUSIVE")
        bd.text((cx - tw / 2, 96 + D + 6), "EXCLUSIVE", font=fo, fill=DIM, stroke_width=2, stroke_fill=TEXT_EDGE)
        bd.text((cx - 110, 360), label, font=font(16, False), fill=GREY)
    sheet.paste(bar.convert("RGB"), (24, y + 34))
    dr.text((1150, y + 40), "Ring: orange -> gold -> white", font=font(17, False), fill=GREY)
    dr.text((1150, y + 64), "(every prize's, unchanged)", font=font(17, False), fill=GREY)
    dr.text((1150, y + 100), "Toast: EVERYONE  EXCLUSIVE TRAIL", font=font(17, False), fill=GREY)
    dr.text((1150, y + 136), "Results: a gold prize card", font=font(17, False), fill=GREY)
    dr.text((1150, y + 160), "with the same picture", font=font(17, False), fill=GREY)
    out = os.path.join(MX, "reports", "AP1_admin_red.png")
    sheet.save(out)
    print("sheet", out, sheet.size)


if __name__ == "__main__":
    main()
