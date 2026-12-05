# A2 plan picture: RING RUN, the third Admin Abuse event (design only).
# python -I tools/a2_plan_picture.py  ->  reports/A2_plan.png
# One picture for a non-programmer: the timeline (film -> dives -> X rings -> the item), the film as a strip,
# the bar, the item. Few words, large. Numbers are the design's (reports/A2_design.md).
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "reports", "A2_plan.png")

W, H = 2400, 1660
BG = (20, 24, 30)
PANEL = (31, 37, 47)
PANEL_EDGE = (46, 54, 68)
TEXT = (236, 242, 248)
DIM = (150, 162, 178)
CYAN = (95, 215, 255)
SKY = (40, 140, 255)
ICE = (205, 240, 255)
GOLD = (255, 206, 90)
GOLD_DK = (150, 110, 30)
NAVY = (14, 28, 54)
NAVY_EDGE = (8, 40, 90)
GREY = (120, 130, 146)
RED = (235, 80, 80)
GREEN = (120, 220, 140)

FONT_B = "C:/Windows/Fonts/arialbd.ttf"
FONT_R = "C:/Windows/Fonts/arial.ttf"


def font(size, bold=True):
    return ImageFont.truetype(FONT_B if bold else FONT_R, size)


img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)


def text(x, y, s, size, color=TEXT, bold=True, anchor="la"):
    d.text((x, y), s, font=font(size, bold), fill=color, anchor=anchor)


def text_w(s, size, bold=True):
    return d.textlength(s, font=font(size, bold))


def panel(x0, y0, x1, y1, edge=PANEL_EDGE, fill=PANEL, r=18, width=3):
    d.rounded_rectangle((x0, y0, x1, y1), radius=r, fill=fill, outline=edge, width=width)


def ring(cx, cy, r, color, width):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=color, width=width)


def disc(cx, cy, r, color, outline=None, width=0):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color, outline=outline, width=width)


def car(cx, cy, w, color=(225, 230, 238), body_dark=(40, 44, 52), angle=0.0):
    # a little side-on car: body, cabin, wheels (rotated about its centre)
    pts_body = [(-w / 2, 0), (w / 2, 0), (w / 2 - w * 0.05, -w * 0.16), (-w / 2 + w * 0.04, -w * 0.17)]
    pts_cab = [(-w * 0.18, -w * 0.16), (w * 0.22, -w * 0.16), (w * 0.12, -w * 0.29), (-w * 0.08, -w * 0.29)]
    ca, sa = math.cos(angle), math.sin(angle)

    def tr(p):
        return (cx + p[0] * ca - p[1] * sa, cy + p[0] * sa + p[1] * ca)

    d.polygon([tr(p) for p in pts_body], fill=color, outline=body_dark)
    d.polygon([tr(p) for p in pts_cab], fill=(60, 70, 88), outline=body_dark)
    for wx in (-w * 0.3, w * 0.3):
        c = tr((wx, 0))
        disc(c[0], c[1], w * 0.1, (30, 32, 36))


def arrow_up(cx, cy, s, color):
    d.polygon([(cx, cy - s), (cx + s * 0.8, cy), (cx + s * 0.3, cy), (cx + s * 0.3, cy + s),
               (cx - s * 0.3, cy + s), (cx - s * 0.3, cy), (cx - s * 0.8, cy)], fill=color)


def clock_icon(cx, cy, r, color):
    ring(cx, cy, r, color, max(3, int(r * 0.18)))
    d.line((cx, cy, cx, cy - r * 0.6), fill=color, width=max(3, int(r * 0.16)))
    d.line((cx, cy, cx + r * 0.45, cy), fill=color, width=max(3, int(r * 0.16)))


def crate_icon(cx, cy, s, color):
    d.rounded_rectangle((cx - s, cy - s * 0.8, cx + s, cy + s * 0.8), radius=int(s * 0.18), fill=color,
                        outline=tuple(int(c * 0.55) for c in color), width=3)
    d.line((cx - s, cy - s * 0.2, cx + s, cy - s * 0.2), fill=tuple(int(c * 0.55) for c in color), width=3)
    d.rectangle((cx - s * 0.16, cy - s * 0.8, cx + s * 0.16, cy + s * 0.8), fill=tuple(int(c * 0.75) for c in color))


def wheel(cx, cy, r, glow=True):
    # the SKY RING rims: tyre, a lit ring round the face, the face, lit spokes, a gold hub, a lit hub ring
    if glow:
        for i in range(10, 0, -1):
            k = i / 10
            col = tuple(int(BG[j] + (CYAN[j] - BG[j]) * (0.06 * (11 - i))) for j in range(3))
            disc(cx, cy, r * (1.0 + 0.16 * k), col)
    disc(cx, cy, r, (24, 26, 30))
    ring(cx, cy, r * 0.97, (40, 42, 48), max(2, int(r * 0.05)))
    ring(cx, cy, r * 0.74, ICE, max(3, int(r * 0.08)))
    ring(cx, cy, r * 0.69, CYAN, max(2, int(r * 0.04)))
    disc(cx, cy, r * 0.64, (206, 222, 240))
    for k in range(5):
        a = k * 2 * math.pi / 5 - math.pi / 2
        x1, y1 = cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r * 0.6
        d.line((cx, cy, x1, y1), fill=CYAN, width=max(4, int(r * 0.13)))
        d.line((cx, cy, x1, y1), fill=ICE, width=max(2, int(r * 0.05)))
    disc(cx, cy, r * 0.2, GOLD, outline=GOLD_DK, width=max(2, int(r * 0.03)))
    ring(cx, cy, r * 0.26, GOLD, max(2, int(r * 0.04)))


# ---------------------------------------------------------------------------------------------------------
# TITLE
# ---------------------------------------------------------------------------------------------------------
text(48, 34, "RING RUN", 84, CYAN)
text(48 + text_w("RING RUN", 84) + 36, 66, "the 3rd Admin Abuse event", 40, DIM, bold=False)
text(W - 48, 52, "5 MIN   EVERY SERVER", 40, TEXT, anchor="ra")

# ---------------------------------------------------------------------------------------------------------
# 1. THE EVENT: rings over time for three divers, the X line, the dives as blocks
# ---------------------------------------------------------------------------------------------------------
P1 = (40, 140, W - 40, 640)
panel(*P1)
text(70, 158, "1  THE EVENT", 44, TEXT)
text(70 + text_w("1  THE EVENT", 44) + 30, 166, "rings you pass, over the 5 minutes", 34, DIM, bold=False)

cx0, cx1 = 330, 1880  # chart x for t = -20 .. 300 s
cy_top, cy_bot = 230, 520  # chart y for rings 80 .. 0
T0, T1 = -20.0, 300.0
RMAX = 80.0


def tx(t):
    return cx0 + (t - T0) / (T1 - T0) * (cx1 - cx0)


def ry(r):
    return cy_bot - r / RMAX * (cy_bot - cy_top)


# grid: rings
for r in (0, 20, 40, 60, 80):
    y = ry(r)
    d.line((cx0, y, cx1, y), fill=(44, 52, 66), width=2)
    text(cx0 - 18, y, str(r), 28, DIM, bold=False, anchor="rm")

# X line (on to the item at its end)
X = 58
yX = ry(X)
for x in range(cx0, 2170, 34):
    d.line((x, yX, min(x + 20, 2170), yX), fill=GOLD, width=5)


def dive_curve(per_dive, dur, gap, color, label, label_dy):
    # rings rise through a dive (most of them in its first 75 %), flat between dives
    pts = []
    t, total, reached = 0.0, 0, None
    while t < T1:
        for k in range(0, 41):
            u = k / 40
            tt = t + u * dur
            if tt > T1:
                break
            got = total + per_dive * min(1.0, u / 0.75)
            pts.append((tx(tt), ry(min(got, RMAX))))
            if reached is None and got >= X:
                reached = tt
        total += per_dive
        t += dur
        if t < T1:
            pts.append((tx(min(t + gap, T1)), ry(min(total, RMAX))))
        t += gap
    d.line(pts, fill=color, width=7, joint="curve")
    end = pts[-1]
    text(cx1 + 22, end[1] + label_dy, label, 30, color, anchor="lm")
    return reached


r_good = dive_curve(29, 85, 10, CYAN, "29 a dive", 0)
r_ok = dive_curve(23, 95, 12, ICE, "23 a dive", -10)
r_weak = dive_curve(18, 100, 15, GREY, "18 a dive", 22)

for rt, col in ((r_good, CYAN), (r_ok, ICE)):
    if rt is not None:
        x, y = tx(rt), yX
        disc(x, y, 17, GOLD, outline=GOLD_DK, width=3)
        m, s = int(rt // 60), int(rt % 60)
        text(x, y - 30, f"{m}:{s:02d}", 32, col, anchor="ms")

# X label + the item at the line's end
text(cx0 + 12, yX - 12, "X = 58", 40, GOLD, anchor="ls")
wheel(2236, yX, 50)
text(2236, yX + 66, "ITEM", 30, GOLD, anchor="ma")

# the dives as blocks along the bottom (the 29-a-dive player)
yb0, yb1 = 548, 612
blocks = [(-20, 0, "FILM", GOLD), (0, 85, "DIVE 1", SKY), (85, 95, "", None), (95, 180, "DIVE 2", SKY), (180, 190, "", None),
          (190, 275, "DIVE 3", SKY), (275, 285, "", None), (285, 300, "", SKY)]
for a, b, name, col in blocks:
    x0, x1 = tx(a), tx(b)
    if col is None:
        # the short "again" film between dives
        d.rounded_rectangle((x0 + 2, yb0 + 14, x1 - 2, yb1 - 14), radius=8, fill=(90, 100, 118))
        continue
    d.rounded_rectangle((x0 + 2, yb0, x1 - 2, yb1), radius=12, fill=col)
    if name:
        text((x0 + x1) / 2, (yb0 + yb1) / 2, name, 30, (12, 16, 24) if col == GOLD else TEXT, anchor="mm")
for t, lab in ((0, "0:00"), (60, "1:00"), (120, "2:00"), (180, "3:00"), (240, "4:00"), (300, "5:00")):
    d.line((tx(t), yb1 + 2, tx(t), yb1 + 12), fill=DIM, width=3)
    text(tx(t), yb1 + 14, lab, 24, DIM, bold=False, anchor="ma")

# ---------------------------------------------------------------------------------------------------------
# 2. THE FILM: one strip, the new shots and the skydive's own
# ---------------------------------------------------------------------------------------------------------
P2 = (40, 664, W - 40, 1080)
panel(*P2)
text(70, 682, "2  THE FILM", 44, TEXT)
text(70 + text_w("2  THE FILM", 44) + 30, 690, "19 s, once for each player", 34, DIM, bold=False)
# legend
lx = W - 640
d.rounded_rectangle((lx, 688, lx + 40, 724), radius=8, outline=CYAN, width=5)
text(lx + 54, 706, "NEW", 30, CYAN, anchor="lm")
d.rounded_rectangle((lx + 170, 688, lx + 210, 724), radius=8, outline=GREY, width=5)
text(lx + 224, 706, "SKYDIVE'S OWN", 30, GREY, anchor="lm")

shots = [
    ("CALL", "2.2", True), ("UP THE ROCK", "3.2", True), ("THE TOP", "2.4", True), ("THE CITY", "2.4", True),
    ("RUN", "2.6", False), ("BOUNCE", "2.0", False), ("UP", "2.4", False), ("SKY DIVE", "2.0", False),
]
n = len(shots)
sx0, sx1 = 70, W - 70
gap = 18
bw = (sx1 - sx0 - gap * (n - 1)) / n
by0, by1 = 752, 962


def pict(i, x0, y0, x1, y1):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    w = x1 - x0
    if i == 0:  # the call: the car's screen with the admin's face and an up arrow
        d.rounded_rectangle((cx - w * 0.36, cy - 52, cx + w * 0.36, cy + 52), radius=12, fill=(12, 14, 18), outline=(70, 76, 90), width=4)
        disc(cx - w * 0.14, cy, 30, (232, 186, 146), outline=GOLD, width=4)
        arrow_up(cx + w * 0.16, cy, 30, CYAN)
    elif i == 1:  # up the rock: the road winding round the rock, cars climbing
        d.ellipse((cx - w * 0.30, cy - 30, cx + w * 0.30, cy + 66), fill=(96, 82, 66))
        d.rectangle((cx - w * 0.24, cy - 64, cx - w * 0.14, cy - 22), fill=(150, 160, 176))
        d.rectangle((cx - w * 0.06, cy - 82, cx + w * 0.05, cy - 22), fill=(170, 180, 196))
        d.rectangle((cx + w * 0.12, cy - 58, cx + w * 0.22, cy - 22), fill=(150, 160, 176))
        d.arc((cx - w * 0.42, cy - 40, cx + w * 0.42, cy + 84), start=200, end=340, fill=(70, 74, 84), width=14)
        car(cx + w * 0.24, cy - 6, 52, angle=-0.55)
        car(cx + w * 0.36, cy + 20, 44, color=(200, 70, 70), angle=-0.7)
    elif i == 2:  # the top: over the crest
        d.polygon([(x0 + 14, y1 - 30), (cx - 10, cy - 10), (cx + 50, cy - 10), (x1 - 14, y1 - 30)], fill=(70, 74, 84))
        car(cx + 12, cy - 12, 70, angle=0.0)
        car(cx - w * 0.3, cy + 26, 46, color=(70, 120, 220), angle=-0.35)
    elif i == 3:  # the city: towers, the avenue, the car
        for k, (hx, hh) in enumerate(((0.12, 0.62), (0.26, 0.85), (0.70, 0.75), (0.86, 0.55))):
            d.rectangle((x0 + w * hx - 18, y1 - 30 - (y1 - y0 - 40) * hh, x0 + w * hx + 18, y1 - 30), fill=(120 + 10 * k, 130 + 10 * k, 150 + 8 * k))
        d.polygon([(cx - 26, cy - 30), (cx + 26, cy - 30), (cx + w * 0.38, y1 - 22), (cx - w * 0.38, y1 - 22)], fill=(66, 70, 80))
        car(cx, cy + 28, 76)
    elif i == 4:  # the run: the runway, the bouncer ahead
        d.polygon([(cx - 20, cy - 40), (cx + 20, cy - 40), (cx + w * 0.4, y1 - 22), (cx - w * 0.4, y1 - 22)], fill=(66, 70, 80))
        d.rounded_rectangle((cx - 34, cy - 70, cx + 34, cy - 36), radius=8, fill=(70, 140, 230))
        d.rectangle((cx - 34, cy - 84, cx - 22, cy - 66), fill=(230, 80, 80))
        d.rectangle((cx + 22, cy - 84, cx + 34, cy - 66), fill=(230, 80, 80))
        car(cx, cy + 30, 80)
    elif i == 5:  # the bounce: the castle squashes, the car thrown up
        d.rounded_rectangle((cx - 60, cy + 20, cx + 60, cy + 64), radius=10, fill=(70, 140, 230))
        d.rectangle((cx - 60, cy + 4, cx - 40, cy + 24), fill=(230, 80, 80))
        d.rectangle((cx + 40, cy + 4, cx + 60, cy + 24), fill=(230, 80, 80))
        car(cx + 10, cy - 34, 72, angle=-0.9)
        for k in range(3):
            d.line((cx - 30 + k * 22, cy + 6, cx - 40 + k * 22, cy - 20), fill=ICE, width=4)
    elif i == 6:  # up: through the clouds into the sky
        for k, (ox, oy, rr) in enumerate(((-0.25, 0.35, 34), (0.0, 0.42, 42), (0.26, 0.36, 32))):
            disc(cx + w * ox, cy + 40 * oy + 20, rr, (232, 238, 246))
        car(cx, cy - 26, 72, angle=-1.2)
        arrow_up(cx + w * 0.3, cy - 30, 22, CYAN)
    else:  # the hold: the car hanging, the SKY DIVE button
        car(cx, cy - 30, 76)
        d.rounded_rectangle((cx - w * 0.42, cy + 26, cx + w * 0.42, cy + 78), radius=26, fill=(196, 202, 212), outline=(150, 158, 170), width=3)
        text(cx, cy + 52, "SKY DIVE", 28, (30, 32, 38), anchor="mm")


for i, (name, secs, new) in enumerate(shots):
    x0 = sx0 + i * (bw + gap)
    x1 = x0 + bw
    edge = CYAN if new else GREY
    d.rounded_rectangle((x0, by0, x1, by1), radius=14, fill=(40, 70, 110) if i in (6, 7) else (52, 60, 74), outline=edge, width=5)
    pict(i, x0 + 6, by0 + 6, x1 - 6, by1 - 6)
    text((x0 + x1) / 2, by1 + 12, name, 30, edge if new else TEXT, anchor="ma")
    text((x0 + x1) / 2, by1 + 50, secs + " s", 26, DIM, bold=False, anchor="ma")
    if i < n - 1:
        ax = x1 + gap / 2
        d.polygon([(ax - 6, (by0 + by1) / 2 - 10), (ax + 6, (by0 + by1) / 2), (ax - 6, (by0 + by1) / 2 + 10)], fill=DIM)

# ---------------------------------------------------------------------------------------------------------
# 3. THE BAR
# ---------------------------------------------------------------------------------------------------------
P3 = (40, 1104, 1530, 1636)
panel(*P3)
text(70, 1122, "3  THE BAR", 44, TEXT)

bx0, bx1 = 130, 1380
bar_y0, bar_y1 = 1300, 1340
title = "FLY THROUGH THE RINGS"
tw = text_w(title, 46)
tcx = (bx0 + bx1) / 2
# title with a dark edge
for ox, oy in ((-3, 0), (3, 0), (0, -3), (0, 3)):
    text(tcx + ox, 1180 + oy, title, 46, NAVY_EDGE, anchor="ma")
text(tcx, 1180, title, 46, ICE, anchor="ma")
# the count at the right end: a ring glyph + 23 / 58
ring(bx1 - 205, 1252, 17, ICE, 6)
text(bx1 - 176, 1252, "23", 38, ICE, anchor="lm")
text(bx1 - 120, 1252, "/ 58", 38, TEXT, anchor="lm")
# the bar: lip, track, fill (deep sky blue to ice), outline
d.rounded_rectangle((bx0, bar_y0 + 7, bx1, bar_y1 + 7), radius=20, fill=(8, 36, 84))
d.rounded_rectangle((bx0, bar_y0, bx1, bar_y1), radius=20, fill=NAVY)
fill_k = 23 / 58
fx1 = bx0 + (bx1 - bx0) * fill_k
grad = Image.new("RGB", (int(fx1 - bx0), int(bar_y1 - bar_y0)))
gd = ImageDraw.Draw(grad)
for x in range(grad.width):
    u = x / max(1, grad.width - 1)
    c = tuple(int(SKY[j] + (ICE[j] - SKY[j]) * u) for j in range(3))
    gd.line((x, 0, x, grad.height), fill=c)
mask = Image.new("L", grad.size, 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, grad.width - 1, grad.height - 1), radius=20, fill=255)
img.paste(grad, (bx0, bar_y0), mask)
d.rounded_rectangle((bx0, bar_y0, bx1, bar_y1), radius=20, outline=NAVY_EDGE, width=4)
# ten marks under the bar
marks = [("$1K", "cash"), ("$2.5K", "cash"), ("1 CRATE", "street"), ("$7.5K", "cash"), ("1 CRATE", "street"),
         ("$15K", "cash"), ("1 CRATE", "pro"), ("$30K", "cash"), ("1 CRATE", "pro"), ("EXCLUSIVE", "rims")]
ring_at = [6, 12, 18, 24, 29, 35, 41, 47, 53, 58]
for i, (lab, kind) in enumerate(marks):
    k = (i + 1) / 10
    mx = bx0 + (bx1 - bx0) * k
    if k < 0.999:
        d.line((mx, bar_y0 + 4, mx, bar_y1 - 4), fill=(205, 238, 255) if ring_at[i] > 23 else NAVY_EDGE, width=3)
    reached = ring_at[i] <= 23
    cyc = 1402
    rr = 40 if kind == "rims" else 34
    disc(mx, cyc, rr, (60, 150, 255) if reached else NAVY, outline=GOLD if kind == "rims" else (ICE if reached else (90, 110, 140)), width=6 if kind == "rims" else 4)
    if kind == "cash":
        text(mx, cyc, "$", 38, (120, 230, 140) if reached else (90, 150, 110), anchor="mm")
    elif kind in ("street", "pro"):
        crate_icon(mx, cyc, 18, (90, 150, 230) if kind == "street" else (150, 110, 230))
    else:
        wheel(mx, cyc, 30, glow=False)
    text(mx, cyc + rr + 10, lab, 22, GOLD if kind == "rims" else (ICE if reached else DIM), anchor="ma")
    text(mx, bar_y0 - 10, str(ring_at[i]), 22, DIM, bold=False, anchor="ms")
# the clock row
clock_icon(tcx - 150, 1532, 20, TEXT)
text(tcx - 118, 1532, "ENDS IN", 36, TEXT, anchor="lm")
text(tcx + 50, 1532, "3:12", 40, ICE, anchor="lm")
text(tcx, 1584, "your rings this event, against X", 28, DIM, bold=False, anchor="ma")

# ---------------------------------------------------------------------------------------------------------
# 4. THE ITEM
# ---------------------------------------------------------------------------------------------------------
P4 = (1560, 1104, W - 40, 1636)
panel(*P4)
text(1590, 1122, "4  THE ITEM", 44, TEXT)
wheel(1810, 1384, 150)
ix = 2010
text(ix, 1254, "SKY RING", 50, CYAN)
text(ix, 1312, "RIMS", 50, CYAN)
text(ix, 1388, "EXCLUSIVE", 38, GOLD)
text(ix, 1448, "glowing rings", 30, TEXT, bold=False)
text(ix, 1486, "sky blue, white, gold", 30, TEXT, bold=False)
text(ix, 1546, "no upload", 30, GREEN)

img.save(OUT)
print(OUT, img.size)
