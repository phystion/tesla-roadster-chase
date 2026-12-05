# F4: reports/F4_plan.png from the offline proof's own plan (tools/f4_data/proof.json, written by tools/f4_proof.luau
# running 76_scale_fix.lua's planner on the place's dump) and the road network (tools/f2_data/net.json): one town block
# and one city block, before and after, top down; a side view of the designs at the game's scale with a car and a player.
#   python -I tools/f4_plan.py
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import f4_geom as G

P = json.load(open(os.path.join(HERE, "f4_data", "proof.json"), encoding="utf-8"))
DUMP, _ = G.load_dump()
NET = json.load(open(os.path.join(HERE, "f2_data", "net.json"), encoding="utf-8"))


def font(size, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


F_T, F_S, F_XS = font(30, True), font(20), font(16)
BG = (246, 244, 238)
ROAD, WALK = (84, 86, 92), (186, 182, 172)
OLD = (150, 150, 152)  # existing, not changed
UNDER = (214, 68, 60)  # under the rule (before)
SCALED = (58, 118, 214)
YARD = (232, 206, 160)
KIND = {"kit": (232, 140, 44), "suburb": (214, 116, 150), "house": (200, 90, 130), "prefab": (196, 160, 40)}
SQUARE = (200, 196, 120)

rows = P["buildings"]
by_name = {(r["f"], r["n"]): r for r in rows}


def window_for(folder, w, h, want=("replaced", "scaled")):
    pts = [r for r in rows if r["f"] == folder]
    best, bs = None, -1
    for r in pts:
        x0, z0 = r["x"] - w / 2, r["z"] - h / 2
        s = 0
        for q in pts:
            if x0 <= q["x"] <= x0 + w and z0 <= q["z"] <= z0 + h:
                s += {"replaced": 3, "scaled": 2, "out": 3}.get(q["what"], 0.5)
        if s > bs:
            best, bs = (x0, z0), s
    return best


def to_px(x, z, win, scale, ox, oy):
    return ox + (x - win[0]) * scale, oy + (z - win[1]) * scale


def poly_px(cx, cz, ux, uz, hw, hd, win, scale, ox, oy):
    pts = []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        x = cx + ux * hw * a - uz * hd * b
        z = cz + uz * hw * a + ux * hd * b
        pts.append(to_px(x, z, win, scale, ox, oy))
    return pts


def draw_roads(d, win, scale, ox, oy, wpx, hpx):
    nodes = NET["nodes"]
    x0, z0, x1, z1 = win[0] - 80, win[1] - 80, win[0] + wpx / scale + 80, win[1] + hpx / scale + 80
    for layer in ("walk", "deck"):
        for ch in NET["chains"]:
            wdt = ch.get("width") or 36
            seg = {"kind": ch.get("kind"), "w": wdt}
            walk = G.walk_of((0, 0, 0, 0, wdt / 2, ch.get("kind"), wdt, 0))
            ns = ch["nodes"]
            for i in range(1, len(ns)):
                a, b = nodes.get(ns[i - 1]), nodes.get(ns[i])
                if not a or not b:
                    continue
                if max(a[0], b[0]) < x0 or min(a[0], b[0]) > x1 or max(a[2], b[2]) < z0 or min(a[2], b[2]) > z1:
                    continue
                dx, dz = b[0] - a[0], b[2] - a[2]
                L = math.hypot(dx, dz)
                if L < 0.01:
                    continue
                ux, uz = dx / L, dz / L
                half = wdt / 2 + (walk if layer == "walk" else 0)
                if layer == "walk" and walk == 0:
                    continue
                pts = poly_px((a[0] + b[0]) / 2, (a[2] + b[2]) / 2, ux, uz, L / 2 + (walk if layer == "walk" else 0.5), half, win, scale, ox, oy)
                d.polygon(pts, fill=WALK if layer == "walk" else ROAD)


def panel(img, folder, win, wpx, hpx, px, py, after, title):
    # (drawn on its own canvas and pasted: nothing drawn past its edges reaches another panel)
    sub = Image.new("RGB", (wpx, hpx), (222, 226, 214))
    d = ImageDraw.Draw(sub)
    ox, oy = 0, 0
    scale = wpx / win[2]
    w = (win[0], win[1])
    draw_roads(d, w, scale, ox, oy, wpx, hpx)
    # every building of the dump in the window (the ones of other folders grey)
    for b in DUMP:
        if not (w[0] - 150 <= b["x"] <= w[0] + win[2] + 150 and w[1] - 150 <= b["z"] <= w[1] + hpx / scale + 150):
            continue
        R = G.footprint(b)
        r = by_name.get((G.folder_of(b), b["n"]))
        base = poly_px(R.cx, R.cz, R.ux, R.uz, R.hw, R.hd, w, scale, ox, oy)
        if r is None or r["what"] == "right":
            d.polygon(base, fill=OLD, outline=(110, 110, 112))
            continue
        if not after:
            d.polygon(base, fill=(236, 170, 160), outline=UNDER, width=3)
            continue
        if r["what"] == "scaled":
            nw = r["new"]
            d.polygon(poly_px(nw["x"], nw["z"], R.ux, R.uz, nw["hw"], nw["hd"], w, scale, ox, oy), fill=(170, 196, 240), outline=SCALED, width=3)
            d.polygon(base, outline=(60, 60, 60))
        elif r["what"] == "replaced":
            d.polygon(base, fill=YARD, outline=(170, 140, 96))
            for m in r["modules"]:
                d.polygon(poly_px(m["x"], m["z"], R.ux, R.uz, m["hw"], m["hd"], w, scale, ox, oy), fill=KIND.get(m["kind"], (90, 90, 90)), outline=(40, 40, 40))
        else:
            d.polygon(base, fill=SQUARE, outline=(120, 110, 60), width=2)
    d.rectangle([0, 0, wpx - 1, hpx - 1], outline=(60, 60, 60), width=2)
    img.paste(sub, (px, py))
    return scale


W, H = 2400, 2260
img = Image.new("RGB", (W, H), BG)

PW, PH = 1140, 700
# (each a whole block and the streets round it: the west town's block between TWMain, street 2 and street 3; Coral Key's
# block between avenue 9, the ring and streets 1 and 2)
blocks = [("FillTW", 460, "a town block (FillTW, the west town: TWMain, streets 2 and 3)", (-6840, 555)),
          ("FillC", 740, "a city block (FillC, Coral Key: avenue 9, streets 1 and 2)", (9267, 5590))]
y = 110
wins = []
for folder, span, label, at in blocks:
    hspan = span * PH / PW
    x0, z0 = at if at else window_for(folder, span, hspan)
    win = (x0, z0, span)
    wins.append((folder, win))
    for k, after in enumerate((False, True)):
        ox = 40 + k * (PW + 40)
        panel(img, folder, win, PW, PH, ox, y + 40, after, label)
    y += PH + 80
d = ImageDraw.Draw(img)
d.text((40, 24), "F4: every building at the game's own scale (76_scale_fix.lua's own plan, run offline on the place's dump)", font=F_T, fill=(30, 30, 30))
d.text((40, 66), "Grey: as it stands and right. Before: red = under the rule (Pack < x0.62, kit prefab < x0.9, house < x1). After: blue = scaled where it stands "
       "(thin line: its old footprint); yard (sand) with its replacement buildings; olive = a square.", font=F_XS, fill=(60, 60, 60))
y = 110
for folder, span, label, _at in blocks:
    for k, after in enumerate((False, True)):
        ox = 40 + k * (PW + 40)
        d.text((ox, y + 6), ("AFTER: " if after else "BEFORE: ") + label, font=F_S, fill=(30, 30, 30))
        # scale bar: 50 studs
        scale = PW / span
        bx, by = ox + 20, y + 40 + PH - 30
        d.rectangle([bx, by, bx + 50 * scale, by + 8], fill=(30, 30, 30))
        d.text((bx + 50 * scale + 10, by - 6), "50 studs", font=F_XS, fill=(30, 30, 30))
    # the counts of the folder (the proof's)
    fo = P["folders"][folder]
    d.text((40 + PW + 40, y + 40 + PH + 6), "%s, the whole folder: %d right, %d scaled where they stand, %d replaced, %d taken out" % (
        folder, fo["right"], fo["scaled"], fo["replaced"], fo["out"]), font=F_XS, fill=(50, 50, 50))
    y += PH + 80

# legend
lx, ly = 40, y - 30
for name, col in [("city-kit building (78_citykit.lua)", KIND["kit"]), ("suburb house (clone)", KIND["suburb"]), ("the towns' house", KIND["house"]),
                  ("kit prefab M G A B C E F", KIND["prefab"]), ("yard", YARD), ("square / car park", SQUARE)]:
    d.rectangle([lx, ly, lx + 22, ly + 22], fill=col, outline=(40, 40, 40))
    d.text((lx + 30, ly), name, font=F_XS, fill=(40, 40, 40))
    lx += 60 + int(d.textlength(name, font=F_XS))

# SIDE VIEW: at the game's scale, a car and a player; the Pack before / at the rule; the plan's own city-kit buildings drawn
# as their OUTLINES on the kit's grid (78_citykit.lua is another agent's and not written yet: its modules 7.5 wide, its
# storeys 15, its door 7.5, all times the building's scale), the suburbs' house, the towns' house
S = 3.2  # px a stud
gy = H - 70  # the ground line
d.text((40, y + 10), "SIDE VIEW, one scale (grid 10 studs): a player 5.4 tall, the Roadster 14.6 x 4, a Pack building before (x0.35, door 3.5) and at the rule "
       "(x0.62, door 6.2), city-kit buildings of the plan as outlines on the kit's grid (modules 7.5, storeys 15, door 7.5, times x0.9 .. 1.1)",
       font=F_XS, fill=(40, 40, 40))
for k in range(0, 100, 10):
    d.line([(40, gy - k * S), (W - 40, gy - k * S)], fill=(226, 224, 216), width=1)
d.line([(40, gy), (W - 40, gy)], fill=(80, 80, 80), width=2)
x = 70
d.rectangle([x, gy - 4.4 * S, x + 1.6 * S, gy], fill=(60, 90, 160))
d.ellipse([x - 0.1 * S, gy - 5.4 * S, x + 1.7 * S, gy - 3.8 * S], fill=(230, 190, 150))
d.text((x - 10, gy + 6), "player", font=F_XS, fill=(40, 40, 40))
x += 40
d.rounded_rectangle([x, gy - 4 * S, x + 14.6 * S, gy - 0.9 * S], radius=6, fill=(196, 30, 40))
for wx in (x + 2.6 * S, x + 12 * S):
    d.ellipse([wx - 1.3 * S, gy - 2.6 * S, wx + 1.3 * S, gy], fill=(30, 30, 30))
d.text((x + 10, gy + 6), "car", font=F_XS, fill=(40, 40, 40))
x += 14.6 * S + 50


def pack(x, s, label):
    w, h = 143.9 * s, 117 * s
    w = min(w, 70)  # (drawn cut to its first 70 studs)
    d.rectangle([x, gy - h * S, x + w * S, gy], fill=(196, 150, 120), outline=(90, 70, 60))
    for fl in range(1, int(h / (14.6 * s))):
        d.line([(x, gy - fl * 14.6 * s * S), (x + w * S, gy - fl * 14.6 * s * S)], fill=(150, 110, 90))
    d.rectangle([x + 6 * S, gy - 10 * s * S, x + (6 + 5 * s) * S, gy], fill=(70, 50, 40))
    d.text((x, gy + 6), label, font=F_XS, fill=(40, 40, 40))
    return x + w * S + 40


x = pack(x, 0.35, "Pack x0.35 (before)")
x = pack(x, 0.62, "Pack x0.62 (the rule)")

# the plan's kit buildings: one of each look and storey count that the plan holds (the first met)
LOOKCOL = {"town": (206, 150, 110), "coast": (240, 196, 176), "harbor": (120, 112, 120), "alpine": (186, 170, 150), "casino": (150, 110, 150)}
seen, samples = set(), []
for r in P["buildings"]:
    for m in r.get("modules") or []:
        if m["kind"] == "kit":
            key = (m["look"], m["storeys"])
            if key not in seen and len(samples) < 5:
                seen.add(key)
                samples.append(m)
samples.sort(key=lambda m: (m["look"], m["storeys"]))
for m in samples:
    s = m["scale"]
    w = m["w"]
    ht = m["storeys"] * 15 * s
    col = LOOKCOL.get(m["look"], (200, 200, 200))
    d.rectangle([x, gy - ht * S, x + w * S, gy], fill=col, outline=(70, 70, 70))
    for st_ in range(1, m["storeys"]):
        d.line([(x, gy - st_ * 15 * s * S), (x + w * S, gy - st_ * 15 * s * S)], fill=(90, 90, 90), width=2)
    # the kit's modules: a window in each 7.5 bay of every storey, the door in the middle bay of the ground storey
    nb = int(round(w / (7.5 * s)))
    for b in range(nb):
        bx0 = x + (b * 7.5 * s + 1.8 * s) * S
        bx1 = x + ((b + 1) * 7.5 * s - 1.8 * s) * S
        for st_ in range(m["storeys"]):
            yb = gy - (st_ * 15 * s + 5 * s) * S
            yt = gy - (st_ * 15 * s + 11.5 * s) * S
            if st_ == 0 and b == nb // 2:
                d.rectangle([bx0, gy - 7.5 * s * S, bx1, gy], fill=(80, 56, 40))
            else:
                d.rectangle([bx0, yt, bx1, yb], fill=(60, 84, 110))
    if m["look"] == "alpine":
        d.polygon([(x - 2 * S, gy - ht * S), (x + w * S + 2 * S, gy - ht * S), (x + w * S / 2, gy - (ht + w * 0.3) * S)], fill=(70, 72, 80))
    else:
        d.rectangle([x - 0.6 * S, gy - (ht + 2.5) * S, x + (w + 0.6) * S, gy - ht * S], fill=(230, 226, 214), outline=(90, 90, 90))
    lab = "kit %s %d st. x%.2f" % (m["look"], m["storeys"], s)
    d.text((x, gy + 6), lab, font=F_XS, fill=(40, 40, 40))
    x += max(w * S, d.textlength(lab, font=F_XS)) + 30
d.rectangle([x, gy - 10 * S, x + 30 * S, gy], fill=(150, 148, 144), outline=(80, 80, 80))
d.rectangle([x + 3 * S, gy - 19 * S, x + 26 * S, gy - 10 * S], fill=(120, 92, 70), outline=(80, 80, 80))
d.rectangle([x + 2 * S, gy - 8 * S, x + 13 * S, gy], fill=(64, 66, 72))
d.text((x, gy + 6), "suburb house", font=F_XS, fill=(40, 40, 40))
x += 30 * S + 40
d.polygon([(x, gy - 9 * S), (x + 61.7 * S, gy - 9 * S), (x + 30.8 * S, gy - 15.6 * S)], fill=(150, 80, 60))
d.rectangle([x + 2 * S, gy - 9 * S, x + 59.7 * S, gy], fill=(226, 214, 196), outline=(80, 80, 80))
d.rectangle([x + 28 * S, gy - 8 * S, x + 32 * S, gy], fill=(90, 60, 42))
d.text((x, gy + 6), "the towns' house x1", font=F_XS, fill=(40, 40, 40))
out = os.path.join(MX, "reports", "F4_plan.png")
img.save(out, optimize=True)
print("wrote", out, img.size, "side view ends at x", int(x + 61.7 * S))
