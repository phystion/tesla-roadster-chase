# V5 design: THE PLAN PICTURE (reports/V5_plan.png). python -I v5_plan_picture.py
import math, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import v5_bounce_sim as BS
import v5_layout as LY

OUT = os.path.normpath(os.path.join(HERE, "..", "..", "reports", "V5_plan.png"))
W, H = 2400, 3480
BG = (15, 17, 21)
PANEL = (27, 30, 36)
PANEL2 = (36, 40, 48)
EDGE = (10, 11, 14)
TEXT = (232, 234, 238)
DIM = (150, 156, 168)
CYAN = (95, 227, 255)
GOLD = (255, 196, 40)
RED = (226, 58, 58)
GREEN = (120, 230, 140)

FD = "C:/Windows/Fonts/"
def font(size, bold=True):
    for n in (("arialbd.ttf" if bold else "arial.ttf"), "segoeuib.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(FD + n, size)
        except OSError:
            pass
    return ImageFont.load_default()

F48, F34, F28, F24, F21, F18, F16 = font(48), font(34), font(28), font(24), font(21), font(18), font(16)
R21, R18, R16 = font(21, False), font(18, False), font(16, False)

img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

def text(x, y, s, f=F21, c=TEXT, anchor="la"):
    d.text((x, y), s, font=f, fill=c, anchor=anchor)

def box(x0, y0, x1, y1, fill=PANEL, edge=EDGE, r=14, w=2):
    d.rounded_rectangle((x0, y0, x1, y1), radius=r, fill=fill, outline=edge, width=w)

def section(x0, y0, x1, y1, title):
    box(x0, y0, x1, y1, PANEL, EDGE, 18, 2)
    text(x0 + 22, y0 + 14, title, F28, CYAN)

def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)

# ---------------------------------------------------------------------------------------------------------------------
text(30, 24, "V5  GLIDERS / THE FILMS RE-CUT / THE DIVE HUD / THE BOUNCER / THE ADMIN PANEL  -  the plan (design, nothing built)", F34, TEXT)
text(30, 70, "Tesla Roadster Chase, 2026-11-28. Every number is the spec's (reports/V5_design.md). Device sizes: true proportions; red hatch = safe insets / top bar.", R21, DIM)

# =====================================================================================================================
# 1. THE GLIDERS
# =====================================================================================================================
GL = [
    ("Classic", "CLASSIC", 25000, "Epic", "ram", [(214, 52, 48), (240, 240, 236)], 9, "today's canopy", "your car's paint + white"),
    ("Dome", "SUNSET DOME", 28000, "Epic", "dome", [(236, 108, 38), (240, 240, 236)], 9, "a round chute", "8 gores"),
    ("Para", "PARAGLIDER", 32000, "Legendary", "para", [(120, 220, 80), (20, 120, 110)], 11, "a wide flat arc", "11 cells"),
    ("Kite", "DIAMOND KITE", 36000, "Legendary", "kite", [(214, 40, 46), (255, 214, 0)], 4, "a flat diamond", "+ a tail ribbon"),
    ("Delta", "DELTA WING", 40000, "Legendary", "delta", [(35, 107, 237), (240, 244, 250), (60, 64, 72)], 8, "a hang-glider", "triangle + bar"),
    ("Twin", "TWIN ARC", 45000, "Legendary", "twin", [(180, 30, 50), (235, 239, 244)], 12, "two arcs,", "one over the other"),
    ("Checker", "CHECKER", 50000, "Legendary", "checker", [(27, 31, 40), (240, 240, 236)], 18, "ram-air,", "chequered"),
    ("Neon", "NEON PULSE", 60000, "Legendary", "neon", [(255, 60, 200), (150, 80, 255), (60, 230, 255)], 9, "ram-air, colours", "sweep a wave"),
    ("Admin", "ADMIN GLIDER", None, "Event", "admin", [(232, 178, 52), (40, 43, 50), (14, 15, 18)], 14, "gold + carbon,", "the admin mark"),
]
RAR = {"Epic": (175, 100, 255), "Legendary": (255, 190, 60), "Event": (255, 214, 110)}

def arc_cells(cx, cy, R, span, n, depth, colors, pattern=None):
    # a canopy seen from behind and a little above: cells on an arc (a band), each a quad
    a0 = -span / 2
    for k in range(n):
        aa = math.radians(a0 + span * k / n)
        ab = math.radians(a0 + span * (k + 1) / n)
        p1 = (cx + R * math.sin(aa), cy - R * math.cos(aa))
        p2 = (cx + R * math.sin(ab), cy - R * math.cos(ab))
        p3 = (cx + (R - depth) * math.sin(ab), cy - (R - depth) * math.cos(ab))
        p4 = (cx + (R - depth) * math.sin(aa), cy - (R - depth) * math.cos(aa))
        if pattern == "checker":
            mid1 = ((p1[0] + p4[0]) / 2, (p1[1] + p4[1]) / 2)
            mid2 = ((p2[0] + p3[0]) / 2, (p2[1] + p3[1]) / 2)
            ca, cb = (colors[0], colors[1]) if k % 2 == 0 else (colors[1], colors[0])
            d.polygon([p1, p2, mid2, mid1], fill=ca, outline=EDGE)
            d.polygon([mid1, mid2, p3, p4], fill=cb, outline=EDGE)
        else:
            c = colors[k % len(colors)] if pattern != "neon" else colors[k % 3]
            d.polygon([p1, p2, p3, p4], fill=c, outline=shade(c, 0.55))
    return (cx + R * math.sin(math.radians(a0)), cy - R * math.cos(math.radians(a0))), (cx - R * math.sin(math.radians(a0)), cy - R * math.cos(math.radians(a0)))

def body(cx, by):
    # the diver hanging under it: head, torso (the red vest), legs
    d.ellipse((cx - 7, by - 34, cx + 7, by - 20), fill=(222, 190, 160), outline=EDGE)
    d.rounded_rectangle((cx - 9, by - 20, cx + 9, by + 2), radius=4, fill=(214, 52, 48), outline=EDGE)
    d.line((cx - 5, by + 2, cx - 8, by + 22), fill=(60, 64, 80), width=5)
    d.line((cx + 5, by + 2, cx + 8, by + 22), fill=(60, 64, 80), width=5)
    d.line((cx - 9, by - 18, cx - 16, by - 40), fill=(222, 190, 160), width=4)
    d.line((cx + 9, by - 18, cx + 16, by - 40), fill=(222, 190, 160), width=4)

def lines(pts, to):
    for p in pts:
        d.line((p[0], p[1], to[0], to[1]), fill=(40, 40, 44), width=2)

def draw_glider(style, cols, cx, top):
    shoulder = (cx, top + 190)
    if style in ("ram", "admin", "neon", "checker"):
        R = 105
        l, r = arc_cells(cx, top + 120, R, 120, 9, 30, cols[:2] if style != "neon" else cols, "checker" if style == "checker" else ("neon" if style == "neon" else None))
        if style == "admin":
            # the admin mark on the middle cell: a black shield with a gold bolt
            sx, sy = cx, top + 30
            d.polygon([(sx - 11, sy - 8), (sx + 11, sy - 8), (sx + 11, sy + 4), (sx, sy + 16), (sx - 11, sy + 4)], fill=cols[2], outline=(232, 178, 52))
            d.polygon([(sx + 2, sy - 6), (sx - 5, sy + 3), (sx, sy + 3), (sx - 3, sy + 12), (sx + 5, sy + 1), (sx, sy + 1)], fill=(232, 178, 52))
        lines([l, r, (cx - 25, top + 46), (cx + 25, top + 46)], shoulder)
    elif style == "dome":
        R = 88
        cy = top + 112
        for k in range(8):
            a0 = math.radians(-90 + 180 * k / 8)
            a1 = math.radians(-90 + 180 * (k + 1) / 8)
            p = [(cx, cy - 4)]
            for j in range(7):
                a = a0 + (a1 - a0) * j / 6
                p.append((cx + R * math.sin(a), cy - R * 0.9 * math.cos(a)))
            c = cols[k % 2]
            d.polygon(p, fill=c, outline=shade(c, 0.6))
        d.ellipse((cx - 10, cy - R * 0.9 - 6, cx + 10, cy - R * 0.9 + 8), fill=cols[0], outline=EDGE)
        d.chord((cx - R, cy - 18, cx + R, cy + 18), 0, 180, fill=shade(cols[0], 0.6))
        lines([(cx - R + 4, cy + 4), (cx + R - 4, cy + 4), (cx - 40, cy + 12), (cx + 40, cy + 12)], shoulder)
    elif style == "para":
        l, r = arc_cells(cx, top + 210, 175, 76, 11, 22, cols)
        lines([l, r, (cx - 40, top + 40), (cx + 40, top + 40)], shoulder)
    elif style == "kite":
        n, e, s_, w_ = (cx, top + 20), (cx + 70, top + 95), (cx, top + 165), (cx - 70, top + 95)
        c = (cx, top + 95)
        d.polygon([n, e, c], fill=cols[1], outline=EDGE)
        d.polygon([e, s_, c], fill=cols[0], outline=EDGE)
        d.polygon([s_, w_, c], fill=cols[1], outline=EDGE)
        d.polygon([w_, n, c], fill=cols[0], outline=EDGE)
        # its tail ribbon
        pts = [(cx + 4 * math.sin(i * 0.8) + i * 2, top + 165 + i * 6) for i in range(12)]
        d.line(pts, fill=cols[1], width=4)
        lines([c], (cx, top + 200))
        shoulder = (cx, top + 200)
    elif style == "delta":
        tip, lw, rw = (cx, top + 40), (cx - 110, top + 130), (cx + 110, top + 130)
        d.polygon([tip, (cx, top + 120), lw], fill=cols[0], outline=EDGE)
        d.polygon([tip, rw, (cx, top + 120)], fill=shade(cols[0], 0.85), outline=EDGE)
        d.line((tip, lw), fill=cols[1], width=5)
        d.line((tip, rw), fill=cols[1], width=5)
        d.line((tip, (cx, top + 125)), fill=cols[2], width=4)
        # the A-frame control bar
        d.line(((cx, top + 110), (cx - 26, top + 160)), fill=cols[2], width=3)
        d.line(((cx, top + 110), (cx + 26, top + 160)), fill=cols[2], width=3)
        d.line(((cx - 26, top + 160), (cx + 26, top + 160)), fill=cols[2], width=3)
        shoulder = (cx, top + 168)
    elif style == "twin":
        l1, r1 = arc_cells(cx, top + 95, 80, 110, 6, 22, [cols[0]])
        l2, r2 = arc_cells(cx, top + 135, 80, 110, 6, 22, [cols[1]])
        lines([l2, r2, (cx - 20, top + 60), (cx + 20, top + 60)], shoulder)
        d.line((l1, l2), fill=(40, 40, 44), width=2)
        d.line((r1, r2), fill=(40, 40, 44), width=2)
    body(shoulder[0], shoulder[1] + 34)

def money(n):
    return "${:,}".format(n)

Y1 = 110
section(20, Y1, W - 20, Y1 + 470, "1  THE GLIDERS  (Config.Cosmetics.Glider: looks only; built by ONE module, Shared/Gliders, for the dive and the shop)")
tw = (W - 60) / 9
for i, (gid, name, price, rar, style, cols, parts, note, note2) in enumerate(GL):
    x0 = 30 + i * tw
    box(x0 + 6, Y1 + 60, x0 + tw - 6, Y1 + 455, PANEL2, EDGE, 14)
    d.rectangle((x0 + 7, Y1 + 61, x0 + tw - 7, Y1 + 69), fill=RAR[rar])
    draw_glider(style, cols, x0 + tw / 2, Y1 + 78)
    text(x0 + tw / 2, Y1 + 340, name, F21, TEXT, "ma")
    text(x0 + tw / 2, Y1 + 366, money(price) if price else "RING RUN prize", F24, GREEN if price else GOLD, "ma")
    text(x0 + tw / 2, Y1 + 396, f"{rar}  |  {parts} parts", F16, RAR[rar], "ma")
    text(x0 + tw / 2, Y1 + 416, note, R16, DIM, "ma")
    text(x0 + tw / 2, Y1 + 434, note2, R16, DIM, "ma")

# =====================================================================================================================
# 2. THE SHOP'S GLIDER TAB   +   3. THE GLIDER BUTTON   +   LAND IN TARGET
# =====================================================================================================================
Y2 = Y1 + 490
section(20, Y2, 1450, Y2 + 560, "2  THE SHOP: a GLIDER tab right after TINT (grid, cash, the shop's own BUY / EQUIP)")
tabs = ["UPGRADES", "BODY", "ENGINE", "WING", "PAINT", "RIMS", "DOORS", "TINT", "GLIDER", "GLOW", "JETS", "TRAIL", "CABIN", "CRATES", "ROBUX"]
tx = 40
for t in tabs:
    wdt = d.textlength(t, font=F16) + 26
    on = t == "GLIDER"
    box(tx, Y2 + 62, tx + wdt, Y2 + 100, (48, 56, 70) if on else PANEL2, CYAN if on else EDGE, 8, 3 if on else 1)
    text(tx + wdt / 2, Y2 + 72, t, F16, CYAN if on else DIM, "ma")
    if on:
        d.line((tx + 6, Y2 + 104, tx + wdt - 6, Y2 + 104), fill=RED, width=4)
    tx += wdt + 6
text(40, Y2 + 112, "tab icon: ProgressConfig.Icons.glider (Astra art, \"\" today) -> the game's FLY icon until then", R16, DIM)
# the detail card (left) with the 3D view of the picked glider over the car
box(40, Y2 + 140, 470, Y2 + 540, PANEL2, EDGE, 14)
text(60, Y2 + 152, "DETAIL CARD", F18, DIM)
box(58, Y2 + 180, 452, Y2 + 410, (22, 26, 34), EDGE, 10)
draw_glider("ram", [(214, 52, 48), (240, 240, 236)], 255, Y2 + 186)
d.rounded_rectangle((200, Y2 + 385, 312, Y2 + 404), radius=6, fill=(185, 191, 202), outline=EDGE)
text(255, Y2 + 412, "3D: ItemVisual \"Glider\" (only the camera moves)", R16, DIM, "ma")
text(60, Y2 + 440, "CLASSIC   Epic", F21, TEXT)
box(60, Y2 + 474, 450, Y2 + 524, (40, 150, 80), (22, 90, 46), 10)
text(255, Y2 + 486, "BUY   $25,000", F24, (240, 255, 240), "ma")
# the card strip (swatches while card = 0)
cx = 500
for i, (gid, name, price, rar, style, cols, parts, note, note2) in enumerate(GL[:8]):
    x = cx + (i % 4) * 232
    y = Y2 + 150 + (i // 4) * 196
    box(x, y, x + 214, y + 180, cols[0], shade(cols[0], 0.55), 12, 3)
    for k in range(12):
        f = k / 11
        d.line((x + 3, y + 4 + k * 8, x + 211, y + 4 + k * 8), fill=tuple(int(c * (1 - 0.25 * f) + 255 * 0.05) for c in cols[0]), width=8)
    d.rectangle((x + 3, y + 112, x + 211, y + 140), fill=cols[1])
    if style == "checker":
        for k in range(8):
            d.rectangle((x + 3 + k * 26, y + 112 + (k % 2) * 14, x + 29 + k * 26, y + 126 + (k % 2) * 14), fill=cols[0])
    d.rectangle((x + 3, y + 3, x + 211, y + 9), fill=RAR[rar])
    box(x + 8, y + 146, x + 206, y + 174, (16, 18, 22), EDGE, 8)
    text(x + 107, y + 151, money(price), F18, GREEN, "ma")
    text(x + 107, y + 40, name, F18, (12, 12, 14) if sum(cols[0]) > 500 else TEXT, "ma")
    if i == 0:
        d.rounded_rectangle((x - 3, y - 3, x + 217, y + 183), radius=14, outline=CYAN, width=4)
text(500, Y2 + 540 - 18, "card = 0 today: the glider's own colours as a swatch (as PAINT / TINT); the Astra card later. ADMIN GLIDER: shown to its owner only.", R16, DIM)

# 3. the glider button states
section(1470, Y2, W - 20, Y2 + 560, "3  THE GLIDER BUTTON (one button, the device's own control)")
def glyph_open(cx, cy, r, ink):
    d.pieslice((cx - r * 0.62, cy - r * 0.55, cx + r * 0.62, cy + r * 0.4), 180, 360, fill=ink)
    for dx in (-0.5, 0, 0.5):
        d.line((cx + dx * r * 0.6, cy - r * 0.08, cx, cy + r * 0.42), fill=ink, width=max(2, int(r * 0.07)))
    d.ellipse((cx - r * 0.1, cy + r * 0.36, cx + r * 0.1, cy + r * 0.56), fill=ink)
def arrows(cx, cy, r, ink, out=True):
    for s_ in (-1, 1):
        x = cx + s_ * r * 0.82
        tip = x + s_ * r * 0.14 if out else x - s_ * r * 0.14
        back = x - s_ * r * 0.1 if out else x + s_ * r * 0.1
        d.polygon([(tip, cy - r * 0.12), (back, cy - r * 0.3), (back, cy + r * 0.06)], fill=ink)
def gbutton(cx, cy, r, state, key):
    face = (110, 226, 255) if state == "open" else (255, 186, 70)
    lip = shade(face, 0.55)
    d.ellipse((cx - r, cy - r + 6, cx + r, cy + r + 6), fill=lip)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=face, outline=shade(face, 0.6), width=3)
    ink = (8, 40, 58) if state == "open" else (70, 36, 0)
    glyph_open(cx, cy - r * 0.08, r, ink)
    arrows(cx, cy - r * 0.15, r, ink, state == "open")
    if key == "SPACE":
        box(cx - r * 0.62, cy + r + 14, cx + r * 0.62, cy + r + 44, (230, 232, 236), (90, 94, 104), 6)
        text(cx, cy + r + 18, "SPACE", F16, (30, 32, 38), "ma")
    elif key == "A":
        d.ellipse((cx - 17, cy + r + 12, cx + 17, cy + r + 46), fill=(60, 190, 90), outline=(20, 90, 40), width=2)
        text(cx, cy + r + 17, "A", F21, (255, 255, 255), "ma")
cols3 = [("KEYBOARD", "SPACE"), ("GAMEPAD", "A"), ("TOUCH", None)]
for j, (lab, key) in enumerate(cols3):
    x = 1560 + j * 290
    text(x, Y2 + 60, lab, F18, DIM, "ma")
    gbutton(x, Y2 + 160, 50, "open", key)
    text(x, Y2 + 262, "OPEN", F16, CYAN, "ma")
    gbutton(x, Y2 + 360, 50, "close", key)
    text(x, Y2 + 462, "CLOSE", F16, (255, 186, 70), "ma")
text(1490, Y2 + 494, "any height, any time; 0.35 s debounce; opens by itself at 220 (60 over the ground in a free dive)", R16, DIM)
text(1490, Y2 + 516, "unless you switched it by hand below that floor. Touch: the BOOST button's size, above Roblox's jump.", R16, DIM)
text(1490, Y2 + 538, "Keyboard / pad: 76 units, right of the readout. No words: the picture + the key.", R16, DIM)

# =====================================================================================================================
# 4. THE DIVE HUD ON REAL DEVICES
# =====================================================================================================================
Y3 = Y2 + 580
section(20, Y3, W - 20, Y3 + 1010, "4  THE DIVE HUD on real devices (true proportions; units x the HUD's own UI scale = one ratio)")

def hatch(x0, y0, x1, y1):
    if x1 - x0 < 1 or y1 - y0 < 1:
        return
    ov = Image.new("RGBA", (int(x1 - x0) + 1, int(y1 - y0) + 1), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    for k in range(-int(y1 - y0), int(x1 - x0), 10):
        od.line((k, 0, k + (y1 - y0), y1 - y0), fill=(255, 60, 60, 90), width=3)
    img.paste(ov, (int(x0), int(y0)), ov)

def device(dev, ox, oy, k, show=("readout", "glider"), prompt=False, bar=False, note=None, compact=False):
    o = LY.layout(dev)
    Wd, Hd = o["W"], o["H"]
    def P(x, y):
        return (ox + x * k, oy + y * k)
    def R_(b, **kw):
        a, c = P(b[0], b[1]), P(b[2], b[3])
        return (a[0], a[1], c[0], c[1])
    # the sky
    for yy in range(int(Hd * k)):
        f = yy / max(1, Hd * k)
        d.line((ox, oy + yy, ox + Wd * k, oy + yy), fill=(int(70 + 80 * f), int(130 + 70 * f), int(205 + 30 * f)))
    for (cxr, cyr, rr) in ((0.2, 0.55, 0.16), (0.72, 0.42, 0.12), (0.45, 0.75, 0.2)):
        d.ellipse((ox + (cxr - rr) * Wd * k, oy + (cyr - rr * 0.35) * Hd * k, ox + (cxr + rr) * Wd * k, oy + (cyr + rr * 0.35) * Hd * k), fill=(236, 241, 247))
    x0, y0, x1, y1 = o["safe"]
    hatch(ox, oy, ox + x0 * k, oy + Hd * k)
    hatch(ox + x1 * k, oy, ox + Wd * k, oy + Hd * k)
    hatch(ox + x0 * k, oy, ox + x1 * k, oy + y0 * k)
    hatch(ox + x0 * k, oy + y1 * k, ox + x1 * k, oy + Hd * k)
    d.rectangle((ox, oy, ox + Wd * k, oy + Hd * k), outline=(200, 204, 214), width=3)
    if o["tv"]:
        d.rectangle(R_((x0, y0, x1, y1)), outline=(255, 120, 120), width=2)
    # the diver (a small figure in the middle) under a classic canopy
    cx, cy = ox + Wd * k / 2, oy + Hd * k * 0.5
    sc = max(0.35, k * 0.7)
    # the cash bar (never moves)
    c = R_(o["cash"])
    d.rounded_rectangle(c, radius=6, fill=(28, 31, 37), outline=(70, 74, 84))
    text(c[0] + 6, c[1] + (c[3] - c[1]) / 2, "$ 48,200", font(max(10, int((c[3] - c[1]) * 0.55))), GREEN, "lm")
    mm = R_(o["minimap"])
    d.rounded_rectangle(mm, radius=8, fill=(30, 40, 52), outline=(90, 100, 116), width=2)
    text((mm[0] + mm[2]) / 2, (mm[1] + mm[3]) / 2, "map", font(max(10, int((mm[2] - mm[0]) * 0.18))), DIM, "mm")
    if "jump" in o:
        j = R_(o["jump"])
        d.ellipse(j, fill=(200, 205, 214), outline=(90, 94, 104), width=2)
        text((j[0] + j[2]) / 2, (j[1] + j[3]) / 2, "JUMP", font(max(9, int((j[2] - j[0]) * 0.2))), (60, 64, 72), "mm")
        # the thumbstick zone (left half)
        r = 0.11 * Hd * k
        d.ellipse((ox + 0.16 * Wd * k - r, oy + 0.7 * Hd * k - r, ox + 0.16 * Wd * k + r, oy + 0.7 * Hd * k + r), outline=(240, 240, 240), width=2)
    # the readout
    rb = R_(o["readout"])
    d.rounded_rectangle(rb, radius=int((rb[3] - rb[1]) / 2), fill=(28, 31, 37), outline=(9, 11, 13), width=2)
    fs = max(9, int((rb[3] - rb[1]) * 0.6))
    text((rb[0] + rb[2]) / 2, (rb[1] + rb[3]) / 2, "v 2,418 m    o 12 / 20", font(fs), (200, 206, 216), "mm")
    # the glider button
    gb = R_(o["glider"])
    gcx, gcy, gr = (gb[0] + gb[2]) / 2, (gb[1] + gb[3]) / 2, (gb[2] - gb[0]) / 2
    d.ellipse((gcx - gr, gcy - gr + 3, gcx + gr, gcy + gr + 3), fill=shade((110, 226, 255), 0.55))
    d.ellipse((gcx - gr, gcy - gr, gcx + gr, gcy + gr), fill=(110, 226, 255), outline=shade((110, 226, 255), 0.6), width=2)
    glyph_open(gcx, gcy - gr * 0.08, gr, (8, 40, 58))
    if o["kind"] != "touch":
        lab = "SPACE" if o["kind"] == "keyboard" else "A"
        text(gcx, gb[3] + 4, lab, font(max(9, int(gr * 0.32))), TEXT, "ma")
    # the next ring's edge marker (right edge)
    er = 26 * o["s"] * k
    ex, ey = ox + (x1 - 46 * o["s"]) * k, oy + (y0 + 0.45 * (y1 - y0)) * k
    d.ellipse((ex - er / 2, ey - er / 2, ex + er / 2, ey + er / 2), outline=(240, 70, 190), width=max(2, int(er * 0.15)))
    if prompt:
        pb = R_(o["prompt"])
        d.rounded_rectangle(pb, radius=int((pb[3] - pb[1]) / 2), fill=GOLD, outline=(150, 104, 10), width=2)
        pf = max(9, int((pb[3] - pb[1]) * 0.5))
        rr2 = (pb[3] - pb[1]) * 0.32
        tx0 = pb[0] + (pb[3] - pb[1]) * 0.55
        d.ellipse((tx0 - rr2, (pb[1] + pb[3]) / 2 - rr2, tx0 + rr2, (pb[1] + pb[3]) / 2 + rr2), outline=(40, 26, 0), width=2)
        d.ellipse((tx0 - rr2 * 0.4, (pb[1] + pb[3]) / 2 - rr2 * 0.4, tx0 + rr2 * 0.4, (pb[1] + pb[3]) / 2 + rr2 * 0.4), fill=RED)
        text((pb[0] + pb[2]) / 2 + rr2, (pb[1] + pb[3]) / 2, "LAND IN TARGET", font(pf), (40, 26, 0), "mm")
    if bar:
        bw = min(560 * o["s"], 0.92 * (x1 - x0))
        bx0 = (x0 + x1) / 2 - bw / 2
        b0 = P(bx0, y0 + 6 * o["s"])
        b1 = P(bx0 + bw, y0 + 70 * o["s"])
        d.rounded_rectangle((b0[0], b0[1], b1[0], b1[1]), radius=8, fill=(16, 36, 70), outline=(6, 15, 32), width=2)
        text((b0[0] + b1[0]) / 2, b0[1] + 4, "FLY THROUGH THE RINGS     12 / 20", font(max(9, int((b1[1] - b0[1]) * 0.22))), (226, 246, 255), "ma")
        for q in range(10):
            qx = b0[0] + (b1[0] - b0[0]) * (q + 0.5) / 10
            rq = (b1[1] - b0[1]) * 0.14
            d.ellipse((qx - rq, b1[1] - 3 * rq, qx + rq, b1[1] - rq), fill=(64, 172, 255) if q < 6 else (40, 60, 90), outline=(186, 228, 255))
    # labels
    s = o["s"]
    if compact:
        text(ox, oy + Hd * k + 8, o["name"], F16, TEXT)
        text(ox, oy + Hd * k + 28, f"UI {s:.3f} | readout {(o['readout'][3]-o['readout'][1]):.0f} px | glider {(o['glider'][2]-o['glider'][0]):.0f} px", R16, DIM)
    else:
        text(ox, oy + Hd * k + 8, f"{o['name']}   UI scale {s:.3f}   readout {o['readoutUnits'][1]:.0f} u ({(o['readout'][3]-o['readout'][1]):.0f} px)   glider {o['gliderUnits']:.0f} u ({(o['glider'][2]-o['glider'][0]):.0f} px)", R16, TEXT)
        if note:
            text(ox, oy + Hd * k + 30, note, R16, DIM)

DEV = {dv[0]: dv for dv in LY.DEVICES}
yA = Y3 + 64
device(DEV["iPhone 12-14 844x390"], 40, yA, 0.93, prompt=True, note="touch: the glider button ABOVE Roblox's JUMP; readout bottom centre; LAND IN TARGET at 34 %")
device(DEV["iPad 1024x768"], 860, yA, 0.52, bar=True, note="tablet: x1.3 round buttons, x1.5 readout; RING RUN bar top centre")
device(DEV["TV 1920x1080"], 1420, yA, 0.47, prompt=False, note="TV: x1.15, title-safe 5 % (the red frame), every action on a pad glyph")
yB = Y3 + 620
device(DEV["iPhone SE 667x375"], 40, yB, 0.55, compact=True)
device(DEV["Android 640x360"], 440, yB, 0.55, compact=True)
device(DEV["iPhone Pro Max 932x430"], 830, yB, 0.55, compact=True)
device(DEV["iPad Pro 1366x1024"], 1370, yB, 0.27, compact=True)
device(DEV["PC 1920x1080"], 1770, yB, 0.31, compact=True)

# =====================================================================================================================
# 5. THE FILMS
# =====================================================================================================================
Y4 = Y3 + 1030
section(20, Y4, W - 20, Y4 + 520, "5  THE FILMS (seconds; new: G = GET IN between the gear-on and the run; RING RUN loses E1 and E3)")
SHOTCOL = {"E": (64, 120, 200), "A": (236, 140, 48), "G": (80, 190, 110), "B": (120, 126, 140), "C": (230, 80, 160), "D": (70, 200, 230)}
FULL = [("A1", 2.2, "vest on the bonnet", "rustle"), ("A2", 2.0, "arms through", "rustle"), ("A3", 1.8, "the strap", "click, tug"), ("A4", 2.0, "nod, to the door", "steps"),
        ("G", 3.2, "walk, door, sit, door, engine", "door, seat, START"), ("B", 2.6, "the run", "rev, tyres"), ("C", 2.0, "the bounce", "BOING, air, whoosh"),
        ("D1", 2.4, "up through clouds", "wind, jet"), ("D2", 2.0, "the top", "wind down, STING")]
EVENT = [("E2", 3.2, "convoy up the rock", "engines, pass-by"), ("E4", 2.4, "down the avenue, stop", "brake, idle")] + FULL
def strip(y, shots, title):
    total = sum(s[1] for s in shots)
    text(40, y, f"{title}   {total:.1f} s to the hold", F24, TEXT)
    pxs = (W - 330) / 25.8
    x = 40
    t = 0.0
    for sid, ln, job, snd in shots:
        wdt = ln * pxs
        col = SHOTCOL[sid[0]]
        box(x, y + 36, x + wdt - 4, y + 150, col, shade(col, 0.55), 10, 2)
        text(x + 8, y + 42, sid, F24, (12, 12, 14))
        text(x + 8, y + 72, f"{ln:.1f} s", F18, (12, 12, 14))
        text(x + 8, y + 98, job, R16, (12, 12, 14))
        text(x + 8, y + 122, snd, F16, (30, 20, 40))
        text(x, y + 156, f"{t:.1f}", R16, DIM)
        x += wdt
        t += ln
    text(x, y + 156, f"{t:.1f}  HOLD (SKY DIVE)", F16, CYAN)
strip(Y4 + 60, FULL, "LEAP OF FAITH  \"full\" (first time ever)")
strip(Y4 + 270, EVENT, "RING RUN  \"event\" (PLAY)")
text(40, Y4 + 490, "Unchanged: run 9.0 (B C D1 D2), bounce 7.0, jets 6.0. FK checked at every cut and at G's stand -> sit swap. Sounds: reports/V5_sounds.md (named rows of SkydiveConfig.Sfx).", R16, DIM)

# =====================================================================================================================
# 6. THE ADMIN PANEL   +   7. THE BOUNCER
# =====================================================================================================================
Y5 = Y4 + 540
section(20, Y5, 760, Y5 + 640, "6  THE ADMIN PANEL: size, scroll, order")
px0, py0, px1, py1 = 60, Y5 + 70, 560, Y5 + 600
box(px0, py0, px1, py1, (24, 26, 30), (10, 11, 13), 14, 3)
d.ellipse((px0 + 12, py0 + 10, px0 + 44, py0 + 42), fill=(200, 200, 210))
text(px0 + 54, py0 + 16, "ADMIN ABUSE", F21, (200, 204, 214))
for q in range(3):
    for p in range(2):
        d.ellipse((px1 - 92 + p * 8, py0 + 16 + q * 7, px1 - 88 + p * 8, py0 + 20 + q * 7), fill=DIM)
box(px1 - 42, py0 + 10, px1 - 12, py0 + 40, PANEL2, EDGE, 8)
text(px1 - 27, py0 + 25, "x", F21, DIM, "mm")
rows = ["CINEMATIC", "RUN FOR REWARDS", "MONEY DROP", "MONEY RUN", "RING RUN", "COUNTDOWN"]
for i, rname in enumerate(rows):
    ry = py0 + 56 + i * 84
    if ry + 76 > py1 - 10:
        break
    box(px0 + 12, ry, px1 - 40, ry + 74, (34, 37, 44), (18, 20, 24), 10)
    text(px0 + 26, ry + 8, rname, F16, CYAN)
    for q in range(3):
        for p in range(2):
            d.ellipse((px1 - 76 + p * 9, ry + 8 + q * 8, px1 - 71 + p * 9, ry + 13 + q * 8), fill=(170, 176, 188))
    for b, lab in enumerate(("PLAY", "START", "STOP")):
        bx = px0 + 26 + b * 96
        box(bx, ry + 36, bx + 86, ry + 64, (46, 112, 255) if lab != "STOP" else (214, 34, 46), (20, 50, 120), 7)
        text(bx + 43, ry + 50, lab, F16, (255, 255, 255), "mm")
    if i == 2:
        box(px1 - 108, ry + 36, px1 - 82, ry + 52, PANEL2, EDGE, 4)
        text(px1 - 95, ry + 44, "^", F16, TEXT, "mm")
        box(px1 - 108, ry + 54, px1 - 82, ry + 70, PANEL2, EDGE, 4)
        text(px1 - 95, ry + 62, "v", F16, TEXT, "mm")
# the scroll bar and the corner grip
d.rounded_rectangle((px1 - 24, py0 + 58, px1 - 14, py1 - 50), radius=5, fill=(48, 52, 60))
d.rounded_rectangle((px1 - 24, py0 + 58, px1 - 14, py0 + 300), radius=5, fill=(200, 204, 214))
box(px1 - 40, py1 - 40, px1 - 6, py1 - 6, PANEL2, EDGE, 6)
for q in range(3):
    d.line((px1 - 34 + q * 8, py1 - 10, px1 - 10, py1 - 34 + q * 8), fill=DIM, width=2)
text(575, py0 + 10, "header grip:", F16, TEXT)
text(575, py0 + 30, "move (as today)", R16, DIM)
text(575, py0 + 70, "section grip:", F16, TEXT)
text(575, py0 + 90, "drag up / down", R16, DIM)
text(575, py0 + 110, "= its order", R16, DIM)
text(575, py0 + 150, "^ v  arrows on", F16, TEXT)
text(575, py0 + 170, "a gamepad", R16, DIM)
text(575, py0 + 220, "scroll bar 8 u:", F16, TEXT)
text(575, py0 + 240, "wheel, touch,", R16, DIM)
text(575, py0 + 260, "right stick", R16, DIM)
text(575, py1 - 120, "corner grip:", F16, TEXT)
text(575, py1 - 100, "<-> the scale", R16, DIM)
text(575, py1 - 80, "(x0.6 .. x1.6)", R16, DIM)
text(575, py1 - 60, "up/down the", R16, DIM)
text(575, py1 - 40, "visible height", R16, DIM)
text(60, Y5 + 608, "kept: profile.adminPanel { ax, ay, k, h, order } via AdminAbuse \"panel\" (admin only)", R16, DIM)

section(780, Y5, W - 20, Y5 + 640, "7  THE BOUNCER: a car driven into the castle is kicked up and back; a soft landing (no wreck)")
r60 = BS.bounce(fps=60.0)
r20 = BS.bounce(fps=20.0)
gx0, gy0, gx1, gy1 = 830, Y5 + 80, W - 60, Y5 + 560
zmin, zmax = 5090.0, 5420.0
ymin, ymax = 400.0, 800.0
def G_(z, y):
    return (gx0 + (z - zmin) / (zmax - zmin) * (gx1 - gx0), gy1 - (y - ymin) / (ymax - ymin) * (gy1 - gy0))
# sky / sea
d.rectangle((gx0, gy0, gx1, gy1), fill=(34, 54, 84))
# the runway deck
a, b = G_(5100, BS.DECK), G_(5400, BS.DECK)
d.rectangle((a[0], a[1], b[0], b[1] + 18), fill=(90, 94, 104))
text(a[0] + 6, a[1] + 22, "the runway (z 5,100 .. 5,400, deck 420.4)", R16, TEXT)
# pad 1, the castle
p1a, p1b = G_(5335, BS.DECK), G_(5357, BS.DECK)
d.rectangle((p1a[0], p1a[1] - 4, p1b[0], p1a[1]), fill=(255, 140, 40))
text((p1a[0] + p1b[0]) / 2, p1a[1] - 30, "pad 1", F16, (255, 170, 80), "ma")
ca, cb = G_(5361.2, BS.DECK), G_(5400, BS.CASTLE_TOP)
d.rectangle((ca[0], cb[1], cb[0], ca[1]), fill=(60, 120, 220), outline=(20, 50, 120), width=2)
text((ca[0] + cb[0]) / 2, cb[1] - 26, "castle", F16, (150, 190, 255), "ma")
# the arcs (60 fps and 20 fps)
for r_, col, wdt in ((r20, (255, 220, 140), 2), (r60, GOLD, 4)):
    pts = [G_(z, y) for (t, z, y) in r_["path"]]
    d.line(pts, fill=col, width=wdt)
k0 = G_(r60["kick_z"], BS.DECK + BS.CENTRE_UP)
d.ellipse((k0[0] - 8, k0[1] - 8, k0[0] + 8, k0[1] + 8), fill=RED)
d.line((k0[0], k0[1] - 10, k0[0] + 40, gy0 + 250), fill=(255, 140, 140), width=1)
text(k0[0] + 44, gy0 + 232, "KICK at the castle's face", F16, (255, 140, 140))
text(k0[0] + 44, gy0 + 252, "(nose 0.3 short):", R16, TEXT)
text(k0[0] + 44, gy0 + 272, "30 back + 250 up", R16, TEXT)
ap = max(r60["path"], key=lambda p: p[2])
pa = G_(ap[1], ap[2])
d.line((pa[0], pa[1], pa[0], G_(0, BS.DECK)[1]), fill=(200, 200, 200), width=1)
text(gx0 + 20, gy0 + 16, f"APEX {r60['apex_over_deck']:.0f} studs over the runway (y {r60['apex_y']:.0f})", F24, GOLD)
text(gx0 + 20, gy0 + 48, f"air {r60['air']:.1f} s (60 fps) .. {r20['air']:.1f} s (20 fps); gravity 90", R18, TEXT)
la = G_(r60["land_z"], BS.DECK)
d.ellipse((la[0] - 8, la[1] - 8, la[0] + 8, la[1] + 8), fill=GREEN)
lx = la[0] - 300
text(lx, la[1] - 150, f"LANDS z {r60['land_z']:.0f} (20 fps {r20['land_z']:.0f}): on the runway", F18, GREEN)
text(lx, la[1] - 126, f"touch-down {r60['touch_v']:.0f} studs/s (a wreck is 60)", R16, TEXT)
text(lx, la[1] - 104, "soft brake from 29 (60 fps) .. 99 (20 fps) studs up", R16, (160, 255, 190))
d.line((lx + 150, la[1] - 82, la[0] - 4, la[1] - 10), fill=(160, 255, 190), width=1)
text(830, gy1 + 14, "Zone: RaceLaunch + Kick (instant, Arcade's lastVel set: no impact) + SoftLand 18 (every frame <= 21 studs/s change). Entry 30 .. 258 studs/s: the same arc.", R16, DIM)
text(830, gy1 + 36, "Biggest in the game x10: the next highest launch is an activity pad (U 77, apex 33). Under WorldMax y 960; VehicleService's rise check 205 < 305.", R16, DIM)

text(30, H - 40, "Files: reports/V5_design.md (the spec), V5_sounds.md, V5_art.md; numbers: tools/v5_data/v5_bounce_sim.py, v5_layout.py. Nothing uploaded, nothing built.", R18, DIM)

img.save(OUT)
print("wrote", OUT, img.size)
