# tools/v2_flow_png.py (contract V2, 2026-11-23): draws reports/V2_flow.png from tools/v2_data/flow.json (written by
# tools/v2_dump.luau from the STAGED SkydiveConfig / Skydive: no number here is typed by hand except the look of things).
# Left: the ascent and the fall in elevation, to scale (looking west: south on the left, north on the right), what stands
# in grey, the skydive in colour. Right: the four screens a player sees, with the controls and the camera's place.
#   python -I tools/v2_flow_png.py
import json, math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "v2_data", "flow.json"), encoding="utf-8"))
OUT = os.path.join(HERE, "..", "reports", "V2_flow.png")

W, H = 2900, 1600
BG = (16, 20, 28)
img = Image.new("RGB", (W, H), BG)
dr = ImageDraw.Draw(img, "RGBA")


def font(size, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


F12, F14, F16, F18, F22, F28, F36 = font(13), font(15), font(17), font(19, True), font(23, True), font(29, True), font(38, True)
GREY, GREY2, TXT, DIM = (96, 104, 116), (62, 68, 78), (228, 232, 238), (150, 158, 170)
ORANGE, CYAN, GREEN, PINK, SAND, SEA, RED, GOLD = (255, 150, 60), (95, 227, 255), (120, 230, 140), (255, 110, 190), (214, 196, 150), (36, 70, 110), (224, 60, 56), (240, 200, 80)

# ---------------------------------------------------------------- the elevation (to scale)
X0, Y0 = 110, 1490  # px of z = ZS (south, left) and y = 0
ZS, ZN = 5560, 2900
S = 0.46  # px per stud
EW = (ZS - ZN) * S


def px(z, y):
    return (X0 + (ZS - z) * S, Y0 - y * S)


def text(xy, s, f=F14, fill=TXT, anchor="la"):
    dr.text(xy, s, font=f, fill=fill, anchor=anchor)


dr.rectangle([X0 - 60, 86, X0 + EW + 60, Y0 + 76], fill=(20, 26, 36))
# sky bands every 500 studs
for h in range(0, 3001, 500):
    x, y = px(ZS, h)
    dr.line([X0, y, X0 + EW, y], fill=(40, 48, 60), width=1)
    text((X0 - 8, y), f"{h:,}", F14, DIM, "rm")
    text((X0 + EW + 6, y), f"{round(h / 2.5):,} m", F12, DIM, "lm")
text((X0 + EW + 6, 96), "studs / game metres over the sea", F12, DIM, "rm")
# the sea
sea = D["world"]["sea"]
dr.rectangle([X0, px(0, sea)[1], X0 + EW, Y0 + 40], fill=SEA + (255,))
text((X0 + 10, Y0 + 14), "SEA", F14, (120, 160, 200))
# the floating rock and the sky city (grey: what stands)
rock, cen, street = D["world"]["rock"], D["world"]["centre"], D["world"]["street"]
pts = []
for k in range(0, 41):
    a = math.pi * k / 40
    z = cen[2] + rock["b"] * math.cos(a)
    y = street - rock["tip"] * math.sin(a) ** 0.7
    pts.append(px(z, y))
dr.polygon(pts, fill=GREY2)
import random
rng = random.Random(9)
z = cen[2] - rock["b"] + 40
while z < cen[2] + rock["b"] - 60:
    w, h = rng.randint(36, 80), rng.randint(40, 150)
    dr.rectangle([px(z + w, 0)[0], px(0, street + h)[1], px(z, 0)[0], px(0, street)[1]], fill=GREY)
    z += w + rng.randint(8, 30)
rw = D["world"]["runway"]
dr.rectangle([px(rw["z1"], 0)[0], px(0, street + 3)[1], px(rw["z0"], 0)[0], px(0, street - 6)[1]], fill=GREY)
text((px(cen[2], 0)[0], px(0, street - 75)[1]), "CLOUD NINE (the sky city, y 420)", F14, DIM, "mm")
text((px(rw["z1"] + 10, 0)[0], px(0, street - 26)[1]), "the jump runway", F12, DIM, "rm")
# the islet
isl = D["islet"]
dr.polygon([px(isl["z"] + isl["r"] + 30, sea), px(isl["z"] + isl["r"], isl["top"] + 2), px(isl["z"] - isl["r"], isl["top"] + 2), px(isl["z"] - isl["r"] - 30, sea)], fill=SAND)
bx = px(isl["z"], 0)[0]
dr.rectangle([bx - 38 * S, px(0, 6)[1], bx + 38 * S, px(0, 2)[1]], fill=RED)
dr.rectangle([bx - 10 * S, px(0, 6)[1], bx + 10 * S, px(0, 2)[1]], fill=(245, 245, 245))
text((bx, Y0 + 14), "THE ISLET: the target, your car, pad 2", F14, SAND, "mm")

# auto-open and cut-away floors
for y, lab in ((D["canopy"]["AutoOpenY"], "below this the parachute opens by itself"), (D["canopy"]["CutMinY"], "no cut-away below this")):
    yy = px(0, y)[1]
    for x in range(int(X0 + EW * 0.52), int(X0 + EW), 14):
        dr.line([x, yy, x + 7, yy], fill=(200, 200, 120), width=1)
    text((X0 + EW - 6, yy - 3), f"y {y}: {lab}", F12, (200, 200, 120), "rb")

# the two ascents
apex = D["apex"]
for i, asc in enumerate(D["ascents"]):
    line = [px(s[3], s[2]) for s in asc["samples"]]
    dr.line(line, fill=ORANGE, width=4, joint="curve")
    for s in asc["samples"]:
        if abs(s[0] - round(s[0])) < 1e-6 and int(round(s[0])) % 2 == 0 and 0 < s[0] < D["time"]:
            x, y = px(s[3], s[2])
            dr.ellipse([x - 4, y - 4, x + 4, y + 4], fill=ORANGE)
            text((x + (9 if i == 0 else -9), y), f"{int(s[0])} s", F12, ORANGE, "lm" if i == 0 else "rm")
    pad = D["pads"][i]["pos"]
    x, y = px(pad[2], pad[1])
    dr.rectangle([x - 11 * S - 2, y - 5, x + 11 * S + 2, y + 3], fill=ORANGE)
ax, ay = px(apex[2], apex[1])
dr.regular_polygon((ax, ay, 13), 4, rotation=45, fill=GOLD)
text((ax + 20, ay - 30), "THE APEX", F22, GOLD)
text((ax + 20, ay - 4), f"{apex[1]:,.0f} studs over the islet  ({apex[1] / 2.5:,.0f} m)", F16, TXT)
text((ax + 20, ay + 18), "the dive starts by itself: you tumble out,", F14, DIM)
text((ax + 20, ay + 36), "the car flies on and is gone", F14, DIM)
p1, p2 = D["pads"][0]["pos"], D["pads"][1]["pos"]
x, y = px(p1[2], p1[1])
text((x, y - 44), "PAD 1: on the runway", F18, ORANGE, "mm")
text((x, y - 22), "stop on it 1 s: the Roadster takes off", F14, TXT, "mm")
x, y = px(p2[2], p2[1])
text((x - 14, y - 40), "PAD 2: go again", F18, ORANGE, "rm")
mid = D["ascents"][0]["samples"][44]
x, y = px(mid[3], mid[2])
text((x - 18, y), f"THE ASCENT: {D['time']} s, up to {D['ascents'][0]['peak']:.0f} studs/s", F18, ORANGE, "rm")
text((x - 18, y + 22), "jets lit, light steer, you can't stop it", F14, TXT, "rm")

# the rings
for i, r in enumerate(D["rings"]):
    x, y = px(r["pos"][2], r["pos"][1])
    rr = r["radius"] * S
    if abs(r["face"][1]) > 0.9:
        dr.ellipse([x - rr, y - 4, x + rr, y + 4], outline=CYAN, width=3)
    else:
        dr.ellipse([x - 5, y - rr, x + 5, y + rr], outline=CYAN, width=3)
st = {}
for r in D["rings"]:
    st.setdefault(r["stack"], []).append(r)
for k, rs in st.items():
    zs = [r["pos"][2] for r in rs]
    ys = [r["pos"][1] for r in rs]
    x, y = px(min(zs), sum(ys) / len(ys))
    if k <= 5:
        text((x + 30, y), f"STACK {k}", F14, CYAN, "lm")
x, y = px(4560, 1330)
text((x, y), "RING STACKS: no cash,", F18, CYAN)
text((x, y + 24), "each ring is a SPEED BOOST", F18, CYAN)
text((x, y + 50), "one is easy; the row of three", F14, TXT)
text((x, y + 68), "takes the boosts", F14, TXT)
r16 = D["rings"][15]["pos"]
x, y = px(r16[2], r16[1])
text((x - 16, y - 8), "3 canopy rings round the islet", F14, CYAN, "rm")

# the dives
cols = {"easy": GREEN, "chain": PINK}
for dv in D["dives"]:
    c = cols.get(dv["name"])
    if not c:
        continue
    seg, prev = [], None
    for s in dv["trace"]:
        p = px(s[3], s[2])
        if prev is not None and s[4] != prev:
            if len(seg) > 1:
                dr.line(seg, fill=c, width=3 if prev == "fall" else 2)
            seg = [seg[-1]] if seg else []
        seg.append(p)
        prev = s[4]
    if len(seg) > 1:
        dr.line(seg, fill=c, width=2)
    op = next((s for s in dv["trace"] if s[4] == "canopy"), None)
    if op:
        x, y = px(op[3], op[2])
        dr.pieslice([x - 12, y - 18, x + 12, y + 6], 180, 360, fill=c)
lx, ly = X0 + 30, 104
dr.line([lx, ly + 8, lx + 46, ly + 8], fill=GREEN, width=3)
e = next(d for d in D["dives"] if d["name"] == "easy")
text((lx + 56, ly), f"an easy dive: the middle ring of each stack, {len(e['rings'])} rings, {e['t']:.0f} s, lands on the islet", F14, TXT)
dr.line([lx, ly + 30, lx + 46, ly + 30], fill=PINK, width=3)
c = next(d for d in D["dives"] if d["name"] == "chain")
text((lx + 56, ly + 22), f"a hard dive: tracking along the rows ({len(c['rings'])} rings, top flat speed {c['maxFlat']:.0f} studs/s with boosts)", F14, TXT)
text((lx + 56, ly + 46), f"free fall: {D['fall']['Down']} studs/s, dive x{D['fall']['DiveMul']}, flare x{D['fall']['FlareMul']}, track {D['fall']['Track']} across (a 45 degree glide)", F14, DIM)
# scale bar
sx, sy = X0 + 30, Y0 + 48
dr.line([sx, sy, sx + 500 * S, sy], fill=TXT, width=3)
dr.line([sx, sy - 6, sx, sy + 6], fill=TXT, width=2)
dr.line([sx + 500 * S, sy - 6, sx + 500 * S, sy + 6], fill=TXT, width=2)
text((sx + 500 * S + 10, sy), "500 studs (to scale, looking west: south left, north right)", F14, TXT, "lm")
text((X0 - 60, 22), "THE SKYDIVE, REWORKED: UP IN YOUR ROADSTER, DOWN ON YOUR OWN", F36, TXT)

# ---------------------------------------------------------------- the four screens
PX, PY, PW, PH, GAP = 1500, 100, 990, 330, 40


def keycap(x, y, s, w=None, h=34):
    w = w or (h if len(s) <= 1 else int(h * (0.6 + 0.42 * len(s))))
    dr.rounded_rectangle([x, y, x + w, y + h], 6, fill=(44, 50, 60), outline=(170, 176, 186), width=2)
    text((x + w / 2, y + h / 2), s, F16, TXT, "mm")
    return w


def glyph_row(x, y, items):
    for keys, word in items:
        for k in keys:
            x += keycap(x, y, k) + 5
        text((x + 4, y + 17), word, F16, TXT, "lm")
        x += dr.textlength(word, font=F16) + 26


def pill(x, y, s, col=TXT, f=F22):
    w = dr.textlength(s, font=f) + 34
    dr.rounded_rectangle([x - w / 2, y, x + w / 2, y + 40], 20, fill=(20, 23, 27, 220), outline=(58, 64, 73), width=2)
    text((x, y + 20), s, f, col, "mm")


def diver(cx, cy, s=1.0, col=(240, 240, 236)):
    dr.ellipse([cx - 9 * s, cy - 30 * s, cx + 9 * s, cy - 12 * s], fill=col)
    dr.rounded_rectangle([cx - 11 * s, cy - 12 * s, cx + 11 * s, cy + 16 * s], 5, fill=RED)
    for sx_ in (-1, 1):
        dr.line([cx + sx_ * 10 * s, cy - 8 * s, cx + sx_ * 34 * s, cy - 24 * s], fill=col, width=int(6 * s))
        dr.line([cx + sx_ * 7 * s, cy + 14 * s, cx + sx_ * 22 * s, cy + 40 * s], fill=(60, 66, 80), width=int(7 * s))


def camera_note(x, y, s):
    dr.polygon([(x, y + 4), (x + 18, y + 4), (x + 18, y + 8), (x + 26, y + 2), (x + 26, y + 18), (x + 18, y + 12), (x + 18, y + 16), (x, y + 16)], fill=GOLD)
    text((x + 34, y + 10), s, F14, GOLD, "lm")


def screen(n, title):
    x, y = PX, PY + n * (PH + GAP)
    dr.rectangle([x, y, x + 560, y + PH], fill=(70, 120, 180))
    for k in range(8):
        dr.rectangle([x, y + k * PH / 8, x + 560, y + (k + 1) * PH / 8], fill=(60 + k * 7, 110 + k * 9, 176 + k * 6))
    dr.rectangle([x, y, x + 560, y + PH], outline=(200, 206, 214), width=2)
    text((x + 580, y + 2), title, F28, TXT)
    return x, y


# 1 at the pad
x, y = screen(0, "1  AT THE PAD")
dr.rectangle([x + 1, y + 210, x + 559, y + PH - 1], fill=(88, 92, 98))
dr.ellipse([x + 150, y + 232, x + 410, y + 292], fill=(60, 64, 70), outline=ORANGE, width=6)
dr.rounded_rectangle([x + 215, y + 200, x + 345, y + 248], 14, fill=(200, 40, 44))
dr.rounded_rectangle([x + 240, y + 182, x + 320, y + 214], 10, fill=(30, 34, 40))
cx, cy = x + 280, y + 96
dr.ellipse([cx - 52, cy - 52, cx + 52, cy + 52], outline=(58, 64, 73), width=10)
dr.arc([cx - 52, cy - 52, cx + 52, cy + 52], -90, 150, fill=ORANGE, width=10)
dr.line([cx - 20, cy + 10, cx, cy - 12], fill=TXT, width=7)
dr.line([cx + 20, cy + 10, cx, cy - 12], fill=TXT, width=7)
tx = x + 580
text((tx, y + 46), "Drive onto the orange pad and stop: a ring fills (1 s).", F16)
text((tx, y + 70), "No button. Then your Roadster takes off by itself.", F16)
text((tx, y + 104), "No parachute yet? The pad shows its price ($25,000);", F16)
text((tx, y + 128), "one press buys it and launches. Not enough cash: the", F16)
text((tx, y + 152), "game's own NOT ENOUGH CASH.", F16)
glyph_row(tx, y + 190, [(["E"], "buy (pad: X, touch: the card)")])
camera_note(tx, y + 250, "the car's own camera")
text((tx, y + 284), "The pad is painted SKYDIVE with an arrow; the word floats over it.", F14, DIM)

# 2 the ascent
x, y = screen(1, "2  THE ASCENT")
for k in range(5):
    dr.line([x + 60 + k * 100, y + 20 + k * 6, x + 40 + k * 100, y + PH - 10], fill=(255, 255, 255, 50), width=2)
dr.polygon([(x + 250, y + 150), (x + 330, y + 96), (x + 352, y + 124), (x + 276, y + 180)], fill=(200, 40, 44))
dr.polygon([(x + 250, y + 150), (x + 276, y + 180), (x + 230, y + 250), (x + 212, y + 232)], fill=(255, 190, 80, 200))
dr.rectangle([x + 380, y + 250, x + 520, y + 300], fill=GREY)
text((x + 450, y + 275), "the city, falling away", F12, TXT, "mm")
pill(x + 280, y + 18, "^  640 m", TXT)
tx = x + 580
text((tx, y + 46), "12 seconds straight up and across to 2,800 studs, jets", F16)
text((tx, y + 70), "lit (the game's FLY look). You stay in the seat.", F16)
glyph_row(tx, y + 104, [(["A", "D"], "a light steer (touch: the wheel, pad: the stick)")])
text((tx, y + 150), "EXIT, brake, BOOST and FLY do nothing: it can't be stopped.", F16)
text((tx, y + 174), "The height counts up. First time only: AUTO JUMP AT THE TOP.", F16)
camera_note(tx, y + 214, "behind and above the car, looking down past it: 34 studs, FOV 78")
text((tx + 34, y + 240), "(look round freely: right mouse, a finger, the right stick)", F14, DIM)
text((tx, y + 284), "The radio keeps playing from here to the landing.", F14, DIM)

# 3 free fall
x, y = screen(2, "3  FREE FALL")
dr.rectangle([x + 1, y + 250, x + 559, y + PH - 1], fill=SEA)
dr.ellipse([x + 300, y + 262, x + 372, y + 290], fill=SAND)
for k in range(9):
    xx = x + 40 + k * 60
    dr.line([xx, y + 30 + (k % 3) * 40, xx, y + 80 + (k % 3) * 40], fill=(255, 255, 255, 90), width=2)
dr.ellipse([x + 215, y + 196, x + 345, y + 226], outline=CYAN, width=5)
diver(x + 280, y + 120, 1.25)
pill(x + 280, y + 14, "v  940 m", TXT)
dr.ellipse([x + 470, y + 226, x + 546, y + 302], fill=(20, 23, 27, 220), outline=CYAN, width=4)
text((x + 508, y + 264), "OPEN", F18, CYAN, "mm")
keycap(x + 478, y + 196, "SPACE", 60, 26)
dr.polygon([(x + 16, y + 150), (x + 40, y + 136), (x + 40, y + 164)], fill=GOLD)
text((x + 46, y + 150), "310 m", F16, GOLD, "lm")
tx = x + 580
glyph_row(tx, y + 44, [(["W"], "DIVE"), (["S"], "FLARE"), (["A", "D"], "TRACK")])
text((tx, y + 88), "forward = faster down (x1.6) and forward; back = slower (x0.55);", F16)
text((tx, y + 112), "sideways = across the ground as fast as you fall (45 degrees).", F16)
text((tx, y + 136), "Phone: the thumbstick. Controller: the left stick.", F16)
glyph_row(tx, y + 168, [(["SPACE"], "OPEN the parachute (pad: A, touch: the round button)")])
text((tx, y + 212), "A ring = a burst of speed the way you face, and a little lift.", F16)
text((tx, y + 236), "The gold arrow at the screen's edge points at the islet.", F16)
camera_note(tx, y + 266, "behind and above, looking down the fall: 17 studs, FOV 72 + 16 by speed, wind shake")
text((tx + 34, y + 290), "wind streaks, trails from hands and feet; the body arches, flutters, leans", F14, DIM)

# 4 the canopy
x, y = screen(3, "4  UNDER THE PARACHUTE")
dr.rectangle([x + 1, y + 250, x + 559, y + PH - 1], fill=SEA)
dr.ellipse([x + 180, y + 252, x + 400, y + 300], fill=SAND)
dr.ellipse([x + 262, y + 264, x + 318, y + 288], fill=RED)
dr.ellipse([x + 278, y + 271, x + 302, y + 281], fill=(245, 245, 245))
for k in range(9):
    a0 = 200 + k * 15.5
    dr.pieslice([x + 170, y + 30, x + 390, y + 190], a0, a0 + 15.5, fill=RED if k % 2 == 0 else (240, 240, 236))
dr.pieslice([x + 190, y + 62, x + 370, y + 200], 180, 360, fill=(70 + 3 * 7, 110 + 3 * 9, 176 + 3 * 6))
dr.line([x + 176, y + 110, x + 272, y + 178], fill=(40, 40, 44), width=2)
dr.line([x + 384, y + 110, x + 288, y + 178], fill=(40, 40, 44), width=2)
diver(x + 280, y + 200, 0.8)
pill(x + 280, y + 6, "v  96 m", TXT, F18)
dr.ellipse([x + 470, y + 226, x + 546, y + 302], fill=(20, 23, 27, 220), outline=RED, width=4)
text((x + 508, y + 264), "CUT", F18, RED, "mm")
keycap(x + 478, y + 196, "SPACE", 60, 26)
dr.ellipse([x + 276, y + 240, x + 284, y + 248], fill=GOLD)
text((x + 292, y + 236), "38 m", F14, GOLD)
tx = x + 580
glyph_row(tx, y + 44, [(["A", "D"], "TURN"), (["W"], "SPEED UP"), (["S"], "BRAKE")])
text((tx, y + 88), "It flies forward at 80 sinking 9; sped up 110 / 22; on the brake", F16)
text((tx, y + 112), "34 / 7. Near the ground the brake is the FLARE: a soft landing.", F16)
glyph_row(tx, y + 144, [(["SPACE"], "CUT AWAY: back to free fall (above 400 studs)")])
text((tx, y + 188), "Land on the islet: your distance from the bull's-eye is the score", F16)
text((tx, y + 212), "(shown, saved as your best, never paid). The car waits there, facing", F16)
text((tx, y + 236), "pad 2. The sea or anything else: a fade, back in the car on the runway.", F16)
camera_note(tx, y + 266, "pulls back to 26 studs behind the canopy as it opens; a low sweep at the landing")
text((tx + 34, y + 290), "hanging seat, swing in turns, legs up for the flare, a run-out; a ribbon from the tips", F14, DIM)

img.save(OUT)
print("wrote", os.path.normpath(OUT), img.size)
