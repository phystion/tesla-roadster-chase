r"""The expansion's layout as numbers + its drawn overview (PLAN.md's picture). Nothing here touches Studio.
python -I plan_overview.py  ->  ..\plan_overview.png, and the lengths / areas printed."""
import math
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S = 20.0                                    # studs per pixel
WORLD = (-22000, -13000, 38000, 11000)      # x0, z0, x1, z1
PAD_T, PAD = 150, 40
F = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", n)

# ---- what stands today (measured 2026-11-21 from RoadNetwork)
OLD_BOX = (-2300, -1550, 11150, 2950)
RING = [(-830, -1150), (359, -1150), (1130, -1150), (1405, -1048), (1545, -790), (1550, -110), (1550, 630), (1447, 905), (1189, 1045), (-160, 1050),
        (-830, 1050), (-1106, 947), (-1246, 689), (-1250, 280), (-1250, -575), (-1184, -958), (-949, -1133), (-830, -1150)]
COAST = [(-1250, -110), (-1815, -88), (-1995, 131), (-2000, 612), (-2000, 1850), (-1867, 2099), (-1580, 2152), (-740, 2223), (-160, 2212), (700, 2150),
         (1840, 2229), (3000, 2150), (3249, 2016), (3300, 1540), (3300, 131), (3114, -88), (1857, -110)]
BAYLINE = [(3300, 300), (4800, 576), (5500, 420), (6250, 780), (6950, 576)]
BELT = [(6950, 576), (6950, -350), (7900, -1050), (10300, -1050), (10850, 0), (10850, 576), (10850, 1500), (9800, 2050), (7700, 2050), (6950, 1500), (6950, 576)]

# ---- new land (corner lists; the real shores get the builders' rounding and noise)
LAND = {
    "MAINLAND": [(-4200, 2290), (-4600, -800), (-3600, -4200), (-600, -5400), (6000, -5600), (12500, -5000), (16200, -3200), (16800, 300), (15800, 2290)],
    "WEST LAND": [(-9200, -600), (-9800, -4800), (-13000, -6800), (-17500, -6400), (-20200, -3500), (-20000, 600), (-17000, 3000), (-12000, 2900)],
    "EAST LAND": [(24500, -800), (25200, -5200), (28500, -7600), (33500, -7200), (36400, -4000), (36200, 800), (33000, 3400), (27500, 3000)],
    "SOUTH ISLAND": [(1800, 6900), (3200, 5700), (8000, 5500), (13000, 5800), (14600, 7300), (13200, 9500), (7500, 9900), (3000, 9300)],
}
ROCKS = [(2000, -10400, 800), (16500, -10600, 800)]
# ---- cities: name, ring expressway box (x0, z0, x1, z1), corner radius
CITIES = [
    ("CITY A (west)", (-17200, -3600, -12800, 0), 700),
    ("CITY B (east)", (28200, -4100, 32800, -300), 700),
    ("CITY C (island)", (5500, 6400, 11000, 8900), 600),
]
# ---- trunk highways: name, points, where it is a sea bridge (index pairs)
TRUNKS = [
    ("WESTWAY", [(-2000, 612), (-3200, 400), (-4500, -200), (-9300, -1500), (-12800, -1800)], [(2, 3)]),
    ("EASTWAY", [(10850, 576), (13000, 300), (16600, -300), (24700, -1800), (28200, -2200)], [(2, 3)]),
    ("NORTH SPUR", [(360, -1150), (600, -2400), (1400, -5300), (2000, -10400)], [(2, 3)]),
    ("NORTHERN CAUSEWAY", [(-15000, -3600), (-14600, -6300), (2000, -10400), (16500, -10600), (27800, -7300), (30500, -4100)], [(1, 2), (2, 3), (3, 4)]),
    ("COAST BRIDGE", [(3000, 2150), (3900, 2150), (6500, 5200), (6500, 6400)], [(1, 2)]),   # leaves the Coast highway at node C150: straight on where it bends north
    ("HALO BRIDGE", [(8900, 2050), (8900, 2700), (8250, 5400), (8250, 6400)], [(1, 2)]),   # leaves the beltway at node C2BS_33
    ("BAYSHORE WEST", [(5500, 7650), (2000, 7800), (-11500, 2800), (-15000, 0)], [(1, 2)]),
    ("BAYSHORE EAST", [(11000, 7650), (14400, 7400), (27400, 2900), (30500, -300)], [(1, 2)]),
]
BLOCK = (500, 420)                          # a city block, street centre to street centre
BORDER = [(-21300, -4200), (-18200, -7600), (-13200, -8000), (1500, -11900), (17200, -12100), (28300, -8800), (34200, -8300), (37400, -4400),
          (37300, 1300), (33600, 4500), (27800, 4200), (15600, 10300), (7500, 10800), (2400, 10300), (-11500, 4200), (-17200, 4100), (-21100, 1100)]


def length(pts, closed=False):
    t = 0.0
    q = pts + [pts[0]] if closed else pts
    for a, b in zip(q, q[1:]):
        t += math.hypot(b[0] - a[0], b[1] - a[1])
    return t


def area(poly):
    s = 0.0
    for a, b in zip(poly, poly[1:] + [poly[0]]):
        s += a[0] * b[1] - b[0] * a[1]
    return abs(s) / 2


def main():
    x0, z0, x1, z1 = WORLD
    W, H = int((x1 - x0) / S) + 2 * PAD, int((z1 - z0) / S) + PAD_T + PAD
    img = Image.new("RGB", (W, H), (12, 26, 44))
    d = ImageDraw.Draw(img)
    P = lambda x, z: (PAD + (x - x0) / S, PAD_T + (z - z0) / S)
    PP = lambda pts: [P(*p) for p in pts]
    d.rectangle([0, 0, W, PAD_T - 20], fill=(14, 17, 24))
    d.text((PAD, 22), "MAP EXPANSION: THE PLAN'S OVERVIEW (north is up)", font=F(44), fill=(240, 244, 250))
    d.text((PAD, 80), "World 60,000 x 24,000 studs. Grid squares 5,000 studs = 26 s at the Roadster's 190 studs/s (42 s in a stock car).  Blue = sea.", font=F(24), fill=(160, 170, 188))
    for gx in range(-20000, 38001, 5000):
        d.line([P(gx, z0), P(gx, z1)], fill=(20, 38, 60))
    for gz in range(-10000, 11001, 5000):
        d.line([P(x0, gz), P(x1, gz)], fill=(20, 38, 60))
    # land
    for name, poly in LAND.items():
        d.polygon(PP(poly), fill=(34, 62, 46))
    for (cx, cz, r) in ROCKS:
        d.ellipse([P(cx - r, cz - r), P(cx + r, cz + r)], fill=(70, 72, 70))
    # today's land (the old slab + Halo's platform): drawn a shade lighter so it reads as "exists"
    d.rectangle([P(OLD_BOX[0], OLD_BOX[1]), P(OLD_BOX[2], 2290)], fill=(52, 92, 62), outline=(130, 230, 160), width=3)
    # the sea border
    d.line(PP(BORDER + [BORDER[0]]), fill=(255, 90, 110), width=5)
    # existing roads
    d.line(PP(RING), fill=(190, 200, 210), width=4)
    d.line(PP(COAST), fill=(190, 200, 210), width=4)
    d.line(PP(BAYLINE), fill=(190, 200, 210), width=4)
    d.line(PP(BELT), fill=(190, 200, 210), width=4)
    # cities
    for name, (cx0, cz0, cx1, cz1), r in CITIES:
        d.rounded_rectangle([P(cx0, cz0), P(cx1, cz1)], radius=r / S, fill=(58, 60, 84), outline=(255, 190, 90), width=6)
        gx = cx0 + BLOCK[0]
        while gx < cx1 - 150:
            d.line([P(gx, cz0 + 60), P(gx, cz1 - 60)], fill=(120, 124, 160), width=1)
            gx += BLOCK[0]
        gz = cz0 + BLOCK[1]
        while gz < cz1 - 150:
            d.line([P(cx0 + 60, gz), P(cx1 - 60, gz)], fill=(120, 124, 160), width=1)
            gz += BLOCK[1]
    # trunks
    for name, pts, bridges in TRUNKS:
        d.line(PP(pts), fill=(255, 190, 90), width=6, joint="curve")
        for (i, j) in bridges:
            d.line(PP(pts[i:j + 1]), fill=(120, 220, 255), width=6)
    for (cx, cz, r) in ROCKS:
        d.ellipse([P(cx - 260, cz - 260), P(cx + 260, cz + 260)], outline=(20, 20, 20), width=5)
    # labels
    lab = lambda x, z, t, n=26, col=(240, 244, 250): d.text(P(x, z), t, font=F(n), fill=col)
    lab(-1900, -1300, "OLD MAP", 28)
    lab(-1100, -300, "Downtown", 22, (210, 220, 232))
    lab(7600, 300, "HALO CITY", 26)
    lab(-16900, -3300, "CITY A", 34, (255, 220, 150))
    lab(-16900, -2700, "west: harbour + dense towers", 22, (220, 224, 240))
    lab(28500, -3800, "CITY B", 34, (255, 220, 150))
    lab(28500, -3200, "east: hill city, climbing streets", 22, (220, 224, 240))
    lab(5800, 6700, "CITY C", 34, (255, 220, 150))
    lab(5800, 7300, "island: one long strip + shore road", 22, (220, 224, 240))
    lab(-7900, -700, "Westway", 24, (255, 220, 150))
    lab(18500, -500, "Eastway", 24, (255, 220, 150))
    lab(-7500, -9300, "Northern Causeway", 24, (255, 220, 150))
    lab(20500, -10300, "Northern Causeway", 24, (255, 220, 150))
    lab(2300, -8200, "North Spur", 24, (255, 220, 150))
    lab(2400, 3600, "Coast Bridge", 24, (255, 220, 150))
    lab(10200, 3600, "Halo Bridge", 24, (255, 220, 150))
    lab(-6500, 6200, "Bayshore West", 24, (255, 220, 150))
    lab(19500, 6000, "Bayshore East", 24, (255, 220, 150))
    lab(600, -11400, "rock island + tunnel", 20, (200, 204, 210))
    lab(15100, -11600, "rock island + tunnel", 20, (200, 204, 210))
    lab(3000, -3600, "MAINLAND, grown: hills, the old walls moved out", 22, (190, 220, 196))
    # legend
    lx, ly = P(-21500, 6300)
    items = [((130, 230, 160), "today's map (13,450 x 4,500)"), ((255, 190, 90), "new highway on land / city ring expressway"), ((120, 220, 255), "new highway as a sea bridge"),
             ((190, 200, 210), "highways that exist"), ((255, 90, 110), "the sea border: nothing passes it"), ((34, 62, 46), "new land")]
    for i, (col, t) in enumerate(items):
        d.rectangle([lx, ly + i * 44, lx + 60, ly + i * 44 + 22], fill=col)
        d.text((lx + 76, ly + i * 44 - 4), t, font=F(24), fill=(230, 234, 240))
    out = os.path.join(os.path.dirname(HERE), "plan_overview.png")
    img.save(out)
    sm = img.copy()
    sm.thumbnail((1600, 1600))
    sm.save(os.path.join(os.path.dirname(HERE), "plan_overview_small.png"))

    # ---- numbers
    print("world", x1 - x0, "x", z1 - z0)
    tot, sea = 0.0, 0.0
    for name, pts, bridges in TRUNKS:
        L = length(pts)
        b = sum(length(pts[i:j + 1]) for i, j in bridges)
        tot += L
        sea += b
        print(f"  {name:18s} {L:8.0f} studs, of it sea bridge {b:7.0f}  ({L / 190:4.0f} s at 190)")
    print(f"trunks {tot:.0f}, of it bridge {sea:.0f}")
    rings = 0.0
    for name, (a, b, c, e), r in CITIES:
        per = 2 * ((c - a) + (e - b)) - 8 * r + 2 * math.pi * r
        rings += per
        nx, nz = round((c - a) / BLOCK[0]), round((e - b) / BLOCK[1])
        blocks = nx * nz
        streets = (nx - 1) * (e - b) + (nz - 1) * (c - a)
        print(f"  {name:16s} ring {per:6.0f}, inside {c - a} x {e - b}, ~{blocks:.0f} blocks, ~{streets:.0f} studs of street")
    print(f"rings {rings:.0f}; new highway {tot + rings:.0f}")
    la = 0.0
    for name, poly in LAND.items():
        A = area(poly)
        la += A
        print(f"  {name:13s} {A / 1e6:6.1f} M studs2")
    old = (OLD_BOX[2] - OLD_BOX[0]) * (2290 - OLD_BOX[1])
    print(f"land {la / 1e6:.0f} M (today's {old / 1e6:.0f} M inside the mainland) -> new land {(la - old) / 1e6:.0f} M = {(la - old) / 65536:.0f} tiles of 256; world {(x1 - x0) * (z1 - z0) / 1e6:.0f} M")
    print(f"border {length(BORDER, True):.0f} studs, {sum(math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]) / 2000) for a, b in zip(BORDER, BORDER[1:] + [BORDER[0]]))} straight pieces of <= 2000; inside it {area(BORDER) / 1e6:.0f} M studs2")


if __name__ == "__main__":
    main()
