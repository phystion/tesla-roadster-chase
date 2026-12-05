r"""Fourth world layout (2026-11-21, after the user drove the built frames: "neon harbor is way too far, summit city is
too far too. same with coral loop a little"; asked with the measured drives: about 1 min 30 s from the old map's edge
at stock top speed for Neon Harbor and Summit City, Coral Key's bridge about 35 s, the Northern Causeway held).
python -I frame_overview_v4.py  ->  ..\frame_overview_v4.png (+ _small), and the lengths printed.
World studs, (x, z), +x east, +z south. Grey dashed = where a thing stands today; colour = the proposal.
Nothing here touches Studio."""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import frame_overview as fo  # the third layout's numbers (what is built)

S = 16.0
WORLD = (-30000, -10600, 30000, 10900)
PAD_T, PAD = 250, 40
F = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", n)
SPEED, BOOST = 120.0, 162.0

# ---- the moves
T_WEST = (10400, 0)        # Neon Harbor's land, ring, streets, docks: as built, shifted
T_EAST = (-6200, 2200)     # Summit City's ring, streets, ridge (its land is redrawn smaller: it sits between Halo's cape and Coral Key)
T_CORAL = (-800, -1800)    # Coral Key's island, ring, streets
sh = lambda pts, t: [(x + t[0], z + t[1]) for x, z in pts]
box = lambda b, t: (b[0] + t[0], b[1] + t[1], b[2] + t[0], b[3] + t[1])

OLD = fo.LAND
MAIN = [(-7600, 2290), (-8300, 300), (-7700, -2200), (-6500, -4200), (-4200, -6900), (-1600, -8400), (-900, -9500), (1500, -9500), (2200, -8400),
        (6500, -8200), (12300, -7800), (14600, -5800), (14600, -3300), (13000, -2600), (12300, -200), (12000, 2290)]
WEST = sh(OLD["WEST LAND"], T_WEST)
EAST = [(13900, 2400), (13900, -756), (15944, -2800), (21000, -3600), (23300, -1800), (23200, 2200), (20800, 4500), (16200, 4300)]
CORAL = sh(OLD["CORAL KEY"], T_CORAL)
NEON_BOX = box(fo.CITIES["NEON HARBOR"][0], T_WEST)
SUMMIT_BOX = box(fo.CITIES["SUMMIT CITY"][0], T_EAST)
CORAL_BOX = box(fo.CITIES["CORAL KEY"][0], T_CORAL)

# ---- highways: name, points, sea-bridge legs (index pairs); "edge" = the old map's last junction on the way
C003, CO_HS, C150 = (-1700, -110), (3300, 300), (3000, 2150)
WESTWAY = [C003, (-3000, -110), (-4400, -700), (-5800, 0), (-7950, 0), (-8500, 0), (-10300, -1800), (NEON_BOX[2], -1800)]
EASTWAY = [(6950, 576), (10948, 576), (11900, 576), (12500, 576), (14400, 200), (SUMMIT_BOX[0], 200)]
COAST_BRIDGE = [C150, (3900, 2150), (5700, 3400), (5700, CORAL_BOX[1])]
HALO_BRIDGE = [(8900, 576), (8900, 2050), (8900, 2700), (7450, 3700), (7450, CORAL_BOX[1])]
ROADS = [
    ("Westway", WESTWAY, [(4, 7)]), ("Eastway", EASTWAY, [(2, 5)]), ("Coast Bridge", COAST_BRIDGE, [(1, 3)]), ("Halo Bridge", HALO_BRIDGE, [(2, 4)]),
    ("Halo Spur", [(fo.HALO_S[0], 576), fo.HALO_S], []), ("North Spur", [(360, -1150), (360, -3500), (-700, -4300), (-700, -7900), (300, -8700), (300, -9100)], []),
    ("Mesa Road", [(1300, -5480), (4600, -5480), (7200, fo.HALO_W[1]), fo.HALO_W], []),
]
BORDER = [(-19300, -3700), (-17000, -7300), (-11500, -7700), (-9300, -5300), (-7200, -4900), (-4900, -7500), (-2000, -9200), (-1200, -10300), (1800, -10300),
          (2700, -9100), (6500, -8900), (12600, -8700), (15400, -6600), (16300, -4500), (21300, -4600), (24300, -2000), (24200, 2600), (21300, 5500),
          (15600, 6500), (14300, 9000), (12000, 9200), (6500, 9100), (1500, 8500), (-700, 5200), (-2312, 4600), (-9000, 4300), (-14800, 4000), (-19100, 900)]

# ---- as built (the measured drives, NOTES.md "HOW FAR THE CITIES ARE, AS BUILT")
BEFORE = {"Neon Harbor": 20055, "Summit City": 18601, "Coral Key": 6057, "Halo City": 11520, "Jackpot City": 5871}


def length(pts):
    return sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(pts, pts[1:]))


def clock(studs, v=SPEED):
    s = round(studs / v)
    return f"{s // 60} min {s % 60:02d} s" if s >= 60 else f"{s} s"


def main():
    x0, z0, x1, z1 = WORLD
    W, H = int((x1 - x0) / S) + 2 * PAD, int((z1 - z0) / S) + PAD_T + PAD
    img = Image.new("RGB", (W, H), (12, 26, 44))
    d = ImageDraw.Draw(img)
    P = lambda x, z: (PAD + (x - x0) / S, PAD_T + (z - z0) / S)
    PP = lambda pts: [P(*p) for p in pts]

    def dashed(pts, fill, width, on=14, off=12, closed=False):
        q = pts + [pts[0]] if closed else pts
        for a, b in zip(q, q[1:]):
            (ax, ay), (bx, by) = P(*a), P(*b)
            L = math.hypot(bx - ax, by - ay)
            t = 0.0
            while t < L:
                u = min(L, t + on)
                d.line([(ax + (bx - ax) * t / L, ay + (by - ay) * t / L), (ax + (bx - ax) * u / L, ay + (by - ay) * u / L)], fill=fill, width=width)
                t += on + off

    def lab(x, z, t, n=24, col=(240, 244, 250), anchor="la"):
        d.text(P(x, z), t, font=F(n), fill=col, anchor=anchor)

    def ring(b, r, col, width, dash=False):
        (ax, ay), (bx, by) = P(b[0], b[1]), P(b[2], b[3])
        if dash:
            dashed([(b[0], b[1]), (b[2], b[1]), (b[2], b[3]), (b[0], b[3])], col, width, closed=True)
        else:
            d.rounded_rectangle([ax, ay, bx, by], radius=r / S, outline=col, width=width)

    for gx in range(-30000, 30001, 5000):
        d.line([P(gx, z0), P(gx, z1)], fill=(20, 38, 60))
    for gz in range(-10000, 10001, 5000):
        d.line([P(x0, gz), P(x1, gz)], fill=(20, 38, 60))
    grey = (120, 128, 142)
    # where things stand today
    for name in ("WEST LAND", "EAST LAND", "CORAL KEY", "MAINLAND"):
        dashed(OLD[name], grey, 2, closed=True)
    for name in ("NEON HARBOR", "SUMMIT CITY", "CORAL KEY"):
        ring(fo.CITIES[name][0], 700, grey, 2, dash=True)
    # the proposal's land
    d.polygon(PP(MAIN), fill=(34, 70, 52), outline=(90, 150, 110))
    d.polygon(PP(WEST), fill=(34, 70, 52), outline=(90, 150, 110))
    d.polygon(PP(EAST), fill=(150, 164, 178), outline=(220, 226, 234))
    d.polygon(PP(CORAL), fill=(120, 104, 70), outline=(200, 180, 130))
    d.polygon(PP(fo.DESERT), fill=(146, 120, 78))
    ob = fo.OLD_BOX
    d.rectangle([P(ob[0], ob[1]), P(ob[2], ob[3])], fill=(46, 96, 66), outline=(130, 230, 160), width=3)
    # roads that exist
    for pts in (fo.RING, fo.COAST, fo.BAYLINE, fo.BELT):
        d.line(PP(pts), fill=(190, 200, 210), width=3)
    # the proposal's roads
    for name, pts, bridges in ROADS:
        d.line(PP(pts), fill=(255, 190, 90), width=5)
        for i, j in bridges:
            d.line(PP(pts[i:j + 1]), fill=(120, 220, 255), width=5)
    ring(NEON_BOX, 700, (255, 190, 90), 5)
    ring(SUMMIT_BOX, 700, (255, 190, 90), 5)
    ring(CORAL_BOX, 600, (255, 190, 90), 5)
    d.line(PP(fo.JACKPOT["strip"]), fill=(255, 190, 90), width=5)
    for name, tx, tz in fo.TOWNS:
        px, pz = P(tx, tz)
        d.rectangle([px - 28, pz - 20, px + 28, pz + 20], outline=(220, 200, 150), width=2)
    dashed(BORDER, (255, 90, 110), 3, closed=True)
    # arrows: from today's place to the new one
    def arrow(a, b):
        (ax, ay), (bx, by) = P(*a), P(*b)
        d.line([ax, ay, bx, by], fill=(255, 255, 255), width=4)
        ang = math.atan2(by - ay, bx - ax)
        for s in (-0.45, 0.45):
            d.line([bx, by, bx - 26 * math.cos(ang + s), by - 26 * math.sin(ang + s)], fill=(255, 255, 255), width=4)
    mid = lambda b: ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)
    arrow((-20800, -4600), (-16000, -4600))
    arrow((20500, -4700), (19900, -2700))
    arrow((12200, 9700), (11700, 8300))

    # the numbers
    edge_w = length(WESTWAY)
    edge_e = length(fo.BAYLINE) + length(EASTWAY)
    edge_c = length(COAST_BRIDGE)
    after = {"Neon Harbor": edge_w, "Summit City": edge_e, "Coral Key": edge_c, "Halo City": BEFORE["Halo City"], "Jackpot City": BEFORE["Jackpot City"]}
    gold, soft = (255, 220, 150), (220, 224, 240)
    lab(0, -250, "DOWNTOWN", 26, (255, 255, 255), "ma")
    lab(-2250, 1800, "OLD MAP", 20)
    n = mid(NEON_BOX)
    lab(n[0], NEON_BOX[1] - 1150, "NEON HARBOR", 34, gold, "ma")
    lab(n[0], NEON_BOX[1] - 600, f"{clock(BEFORE['Neon Harbor'])}  ->  {clock(edge_w)}", 24, (255, 255, 255), "ma")
    s = mid(SUMMIT_BOX)
    lab(s[0] + 600, SUMMIT_BOX[3] + 250, "SUMMIT CITY", 34, gold, "ma")
    lab(s[0] + 600, SUMMIT_BOX[3] + 900, f"{clock(BEFORE['Summit City'])}  ->  {clock(edge_e)}", 24, (255, 255, 255), "ma")
    c = mid(CORAL_BOX)
    lab(c[0], CORAL_BOX[3] + 120, "CORAL KEY", 30, gold, "ma")
    lab(c[0], CORAL_BOX[3] + 700, f"bridge {clock(BEFORE['Coral Key'])}  ->  {clock(edge_c)}", 24, (255, 255, 255), "ma")
    lab(fo.HALO[0], fo.HALO[1] - 250, "HALO CITY", 28, gold, "ma")
    lab(fo.HALO[0], fo.HALO[1] + 300, f"stays: {clock(BEFORE['Halo City'])}", 20, soft, "ma")
    lab(1700, -6900, "JACKPOT CITY", 26, gold)
    lab(1700, -6350, f"stays: {clock(BEFORE['Jackpot City'])}", 20, soft)
    lab(-25800, -1900, "Neon Harbor today", 20, grey)
    lab(22000, -6500, "Summit City today", 20, grey)
    lab(9200, 10050, "Coral Key today", 20, grey)
    lab(-5400, -1300, "Westway", 20, gold)
    lab(8600, 900, "Eastway", 20, gold)
    lab(-9700, 600, "short sea bridge", 18, (120, 220, 255), "ma")
    lab(13000, 1100, "short sea bridge", 18, (120, 220, 255), "ma")
    lab(-12600, 3600, "the mainland's empty west end is trimmed", 18, soft, "ma")
    lab(13400, -1400, "trimmed", 18, soft, "ma")

    d.rectangle([0, 0, W, PAD_T - 20], fill=(14, 17, 24))
    d.text((PAD, 16), "MAP EXPANSION: THE CITIES PULLED IN (north is up)", font=F(44), fill=(240, 244, 250))
    d.text((PAD, 74), "Times: the drive from the edge of the old map to the city's ring road in a STOCK car at top speed (120 studs/s); with BOOST about a quarter less. "
           "Grey dashed = where it stands today.", font=F(22), fill=(160, 170, 188))
    d.text((PAD, 106), f"The world shrinks from 59,200 to about {BORDER and (max(p[0] for p in BORDER) - min(p[0] for p in BORDER)):,} studs wide. Grid squares 5,000 studs = 42 s in a stock car. "
           "Nothing of this is built: the three cities' frames are taken down and laid again in their new places.", font=F(22), fill=(160, 170, 188))
    rows = [("", "today", "proposed", "the empty road on the way")]
    rows.append(("Neon Harbor", clock(BEFORE["Neon Harbor"]), clock(edge_w), f"Westway {length(WESTWAY[:5]):,.0f} + bridge {length(WESTWAY[4:]):,.0f}  (was 7,941 + 12,114)"))
    rows.append(("Summit City", clock(BEFORE["Summit City"]), clock(edge_e), f"Bayline + Midway 3,876 + Eastway {length(EASTWAY[:3]):,.0f} + bridge {length(EASTWAY[2:]):,.0f}  (was 3,876 + 7,237 + 7,488)"))
    rows.append(("Coral Key", clock(BEFORE["Coral Key"]), clock(edge_c), f"Coast Bridge {edge_c:,.0f}  (was 6,057)"))
    rows.append(("Halo City", clock(BEFORE["Halo City"]), "stays", "the yardstick: no complaint"))
    xs = [PAD, PAD + 230, PAD + 430, PAD + 640]
    for i, r in enumerate(rows):
        for j, t in enumerate(r):
            d.text((xs[j] + (W - 2 * PAD) * 0.42 * 0, 140 + i * 0 + 0), "", font=F(20))
    for i, r in enumerate(rows):
        y = 138 + i * 17 if False else 138 + i * 18
        for j, t in enumerate(r):
            d.text((xs[j], y), t, font=F(17), fill=(255, 220, 150) if i == 0 else (230, 234, 240))
    out = os.path.join(os.path.dirname(HERE), "frame_overview_v4.png")
    img.save(out)
    sm = img.copy()
    sm.thumbnail((1900, 1900))
    sm.save(os.path.join(os.path.dirname(HERE), "frame_overview_v4_small.png"))

    for name in ("Neon Harbor", "Summit City", "Coral Key", "Halo City", "Jackpot City"):
        print(f"{name:13s} from the old map's edge: {BEFORE[name]:6.0f} -> {after[name]:6.0f} studs; stock {clock(BEFORE[name])} -> {clock(after[name])}; "
              f"BOOST {clock(BEFORE[name], BOOST)} -> {clock(after[name], BOOST)}")
    print("Westway on land", round(length(WESTWAY[:5])), "bridge", round(length(WESTWAY[4:])), "| Eastway on land", round(length(EASTWAY[:3])), "bridge",
          round(length(EASTWAY[2:])), "| Halo Bridge (from 8900, 2050)", round(length(HALO_BRIDGE[1:])))
    print("boxes: Neon", NEON_BOX, "Summit", SUMMIT_BOX, "Coral", CORAL_BOX)
    print("border x", min(p[0] for p in BORDER), max(p[0] for p in BORDER), "z", min(p[1] for p in BORDER), max(p[1] for p in BORDER))


if __name__ == "__main__":
    main()
