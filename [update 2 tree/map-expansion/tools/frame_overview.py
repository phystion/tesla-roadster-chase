r"""The frames of every region as numbers + the drawn overview (third layout, 2026-11-21: the user, of the first
overview: "put downtown dead center, and halo more top right in that gap"). Nothing here touches Studio.
python -I frame_overview.py  ->  ..\frame_overview.png (+ _small), and the lengths / areas printed.
Everything is world studs, (x, z), +x east, +z south. What is BUILT is marked so; the rest is the proposal."""
import math
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
S = 20.0                                     # studs per pixel
WORLD = (-30000, -12000, 30000, 12000)       # x0, z0, x1, z1: Downtown (MapData.districts.Downtown = -160, -235) at its centre
PAD_T, PAD = 170, 40
F = lambda n: ImageFont.truetype(r"C:\Windows\Fonts\arialbd.ttf", n)

# ---- what stands today (RoadNetwork, measured 2026-11-21)
OLD_BOX = (-2300, -1550, 3600, 2290)         # the old map without Halo City's platform
RING = [(-830, -1150), (359, -1150), (1130, -1150), (1405, -1048), (1545, -790), (1550, -110), (1550, 630), (1447, 905), (1189, 1045), (-160, 1050),
        (-830, 1050), (-1106, 947), (-1246, 689), (-1250, 280), (-1250, -575), (-1184, -958), (-949, -1133), (-830, -1150)]
COAST = [(-1250, -110), (-1815, -88), (-1995, 131), (-2000, 612), (-2000, 1850), (-1867, 2099), (-1580, 2152), (-740, 2223), (-160, 2212), (700, 2150),
         (1840, 2229), (3000, 2150), (3249, 2016), (3300, 1540), (3300, 131), (3114, -88), (1857, -110)]
BAYLINE = [(3300, 300), (4800, 576), (5500, 420), (6250, 780), (6950, 576)]   # Bayline + Midway: stay, and become the Eastway's start
BELT_OLD = [(6950, 576), (6950, -350), (7900, -1050), (10300, -1050), (10850, 0), (10850, 576), (10850, 1500), (9800, 2050), (7700, 2050), (6950, 1500), (6950, 576)]
HALO_OLD = (8900, 576)
# ---- HALO CITY MOVES: one rigid shift of everything inside its beltway (multiples of 256 = whole terrain tiles)
T_HALO = (2048, -5120)
BELT = [(x + T_HALO[0], z + T_HALO[1]) for x, z in BELT_OLD]
HALO = (HALO_OLD[0] + T_HALO[0], HALO_OLD[1] + T_HALO[1])
HALO_S = (8900 + T_HALO[0], 2050 + T_HALO[1])     # the beltway's south-side node C2BS_33 after the shift
HALO_W = (6950 + T_HALO[0], 576 + T_HALO[1])      # its west junction (the Midway met it there)

# ---- land (corner lists; the builders round the corners)
LAND = {
    "MAINLAND": [(-9000, 2290), (-9800, 300), (-9200, -2200), (-6500, -4200), (-4200, -6900), (-1600, -8400), (-900, -9500), (1500, -9500), (2200, -8400),
                 (6500, -8200), (12300, -7800), (14600, -5800), (14600, -2500), (14200, 2290)],
    "WEST LAND": [(-20200, -400), (-20500, -4300), (-22500, -6600), (-26000, -6400), (-28700, -3500), (-28500, 600), (-25500, 3000), (-21200, 2700)],
    "EAST LAND": [(19000, -800), (19600, -5000), (21800, -7300), (26300, -7100), (28800, -4000), (28700, 800), (26000, 3300), (21000, 3000)],
    "CORAL KEY": [(1800, 6900), (3200, 5700), (8000, 5500), (13000, 5800), (14600, 7300), (13200, 9500), (7500, 9900), (3000, 9300)],   # BUILT (frame)
}
DESERT = [(-2600, -3300), (-3300, -6300), (-1500, -8000), (2000, -8000), (3900, -6500), (3600, -3500), (1500, -3100)]   # Jackpot City's ground
SNOW = LAND["EAST LAND"]                                                                                                # Summit City's whole land
HILLS = [(-900, -1900, 1500, -3200)]                                                                                    # the hills north of Downtown (a box)
ROCKS = [(-11500, -9900, 800), (11000, -10100, 800)]
# ---- cities with a ring expressway: name, box (x0, z0, x1, z1), corner radius
CITIES = {
    "NEON HARBOR": ((-25700, -3600, -21300, 0), 700),
    "SUMMIT CITY": ((21200, -3900, 25800, -100), 700),
    "CORAL KEY": ((5500, 6400, 11000, 8900), 600),          # BUILT (frame)
}
JACKPOT = dict(strip=[(400, -4200), (400, -7400)], box=(-300, -4200, 1300, -7400), cross=[-4200, -4840, -5480, -6120, -6760, -7400], back=[-300, 1300])
TOWNS = [("TOWN (west)", -6800, 600), ("TOWN (east): Halo City's old ground", 7900, 1200), ("TOWN (north)", 1300, -3100)]
SKY = (-6500, 7400, 800)                     # the floating city (its own later stage): centre, radius; its road climbs from the mainland
SKY_ROAD = [(-6000, 2290), (-5600, 4600), (-6500, 7400)]
# ---- trunk highways: name, points, sea-bridge legs (index pairs), built?
TRUNKS = [
    ("WESTWAY", [(-2000, 1150), (-4000, 1150), (-5400, 0), (-9400, 0), (-20300, -1500), (-21300, -1800)], [(3, 4)], False),
    ("EASTWAY", [(6950, 576), (HALO_S[0], 576), (11400, 576), (13000, 300), (14150, 120), (19100, -1700), (21200, -2000)], [(4, 5)], False),
    ("HALO SPUR", [(HALO_S[0], 576), HALO_S], [], False),
    ("NORTH SPUR", [(360, -1150), (360, -3500), (-700, -4300), (-700, -7900), (300, -8700), (300, -9100)], [], False),
    ("MESA ROAD", [(1300, -5480), (4600, -5480), (7200, HALO_W[1]), HALO_W], [], False),
    ("NORTHERN CAUSEWAY", [(-23500, -3600), (-23000, -6300), (-11500, -9900), (-900, -9100), (300, -9100), (1500, -9100), (11000, -10100), (21500, -7200), (23500, -3900)],
        [(1, 2), (2, 3), (5, 6), (6, 7)], False),
    ("COAST BRIDGE", [(3000, 2150), (3900, 2150), (6500, 5200), (6500, 6400)], [(1, 2)], True),
    ("HALO BRIDGE", [(8900, 576), (8900, 2050), (8900, 2700), (8250, 5400), (8250, 6400)], [(2, 3)], True),   # built from (8900, 2050) south; the first leg is new
    ("BAYSHORE WEST", [(5500, 7650), (2000, 7800), (-20000, 2500), (-23500, 0)], [(1, 2)], False),
    ("BAYSHORE EAST", [(11000, 7650), (14400, 7400), (21300, 2800), (23500, -100)], [(1, 2)], False),
]
TUNNELS = [("tunnel", 360, -2550), ("tunnel", -11500, -9900), ("tunnel", 11000, -10100), ("ridge tunnel", 23500, -3900), ("sea tunnel 3,000", 17800, 5100)]
BORDER = [(-29600, -3700), (-27000, -7300), (-21800, -7700), (-12000, -11300), (300, -10600), (11500, -11500), (22000, -8300), (26800, -7900), (29600, -4200),
          (29500, 1200), (26500, 4200), (21500, 4000), (15600, 10300), (7500, 10800), (2400, 10300), (-6500, 9500), (-11500, 7600), (-21000, 3900),
          (-25800, 3900), (-29300, 900)]


def length(pts, closed=False):
    q = pts + [pts[0]] if closed else pts
    return sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(q, q[1:]))


def area(poly):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + [poly[0]]))) / 2


def main():
    x0, z0, x1, z1 = WORLD
    W, H = int((x1 - x0) / S) + 2 * PAD, int((z1 - z0) / S) + PAD_T + PAD
    img = Image.new("RGB", (W, H), (12, 26, 44))
    d = ImageDraw.Draw(img)
    P = lambda x, z: (PAD + (x - x0) / S, PAD_T + (z - z0) / S)
    PP = lambda pts: [P(*p) for p in pts]

    def dashed(pts, fill, width, on=18, off=14):
        for a, b in zip(pts, pts[1:]):
            (ax, ay), (bx, by) = P(*a), P(*b)
            L = math.hypot(bx - ax, by - ay)
            t = 0.0
            while t < L:
                u = min(L, t + on)
                d.line([(ax + (bx - ax) * t / L, ay + (by - ay) * t / L), (ax + (bx - ax) * u / L, ay + (by - ay) * u / L)], fill=fill, width=width)
                t += on + off

    def lab(x, z, t, n=26, col=(240, 244, 250), anchor="la"):
        d.text(P(x, z), t, font=F(n), fill=col, anchor=anchor)

    d.rectangle([0, 0, W, PAD_T - 20], fill=(14, 17, 24))
    d.text((PAD, 20), "MAP EXPANSION: THE FRAMES OF EVERY REGION (north is up)", font=F(46), fill=(240, 244, 250))
    d.text((PAD, 80), "World 60,000 x 24,000 studs, Downtown at its exact centre. Grid squares 5,000 studs = 26 s at the Roadster's 190 studs/s (42 s in a stock car).", font=F(24), fill=(160, 170, 188))
    d.text((PAD, 112), "Solid outline = built today.  Everything else = the proposal: nothing of it is built.", font=F(24), fill=(160, 170, 188))
    for gx in range(-30000, 30001, 5000):
        d.line([P(gx, z0), P(gx, z1)], fill=(20, 38, 60))
    for gz in range(-10000, 10001, 5000):
        d.line([P(x0, gz), P(x1, gz)], fill=(20, 38, 60))
    # land
    for name, poly in LAND.items():
        d.polygon(PP(poly), fill=(34, 62, 46))
    d.polygon(PP(SNOW), fill=(150, 164, 178))
    d.polygon(PP(DESERT), fill=(146, 120, 78))
    for (a, b, c, e) in HILLS:
        d.ellipse([P(a, e), P(c, b)], fill=(58, 74, 56))
    for (cx, cz, r) in ROCKS:
        d.ellipse([P(cx - r, cz - r), P(cx + r, cz + r)], fill=(84, 86, 84))
    # today's land: the old map (lighter) and Halo City's platform as it stands
    d.rectangle([P(OLD_BOX[0], OLD_BOX[1]), P(OLD_BOX[2], OLD_BOX[3])], fill=(52, 92, 62), outline=(130, 230, 160), width=3)
    # the centre cross
    cx, cz = P(0, 0)
    d.line([(cx - 70, cz), (cx + 70, cz)], fill=(255, 255, 255), width=2)
    d.line([(cx, cz - 70), (cx, cz + 70)], fill=(255, 255, 255), width=2)
    # the border
    d.line(PP(BORDER + [BORDER[0]]), fill=(255, 90, 110), width=5)
    # existing roads
    for line in (RING, COAST, BAYLINE):
        d.line(PP(line), fill=(190, 200, 210), width=4)
    # Halo City: where it stands (dashed, grey) -> where it goes
    dashed(BELT_OLD, (150, 156, 170), 3)
    d.polygon(PP(BELT[:-1]), fill=(58, 60, 84), outline=(190, 200, 210))
    d.line(PP(BELT), fill=(255, 190, 90), width=6)
    ax, az = P(*HALO_OLD)
    bx, bz = P(HALO[0] - 700, HALO[1] + 1700)
    d.line([(ax, az), (bx, bz)], fill=(255, 255, 255), width=3)
    d.polygon([(bx, bz), (bx - 22, bz + 2), (bx - 6, bz + 22)], fill=(255, 255, 255))
    # cities with rings
    for name, ((c0, e0, c1, e1), r) in CITIES.items():
        built = name == "CORAL KEY"
        d.rounded_rectangle([P(c0, e0), P(c1, e1)], radius=r / S, fill=(58, 60, 84), outline=(255, 190, 90), width=6)
        if name == "NEON HARBOR":            # tight grid, long narrow blocks, one diagonal avenue, a central park, docks on the east shore
            for k in range(1, 7):
                gx = c0 + 320 + (c1 - c0 - 640) * k / 7
                d.line([P(gx, e0 + 80), P(gx, e1 - 80)], fill=(120, 124, 160), width=1)
            for k in range(1, 10):
                gz = e0 + 320 + (e1 - e0 - 640) * k / 10
                d.line([P(c0 + 80, gz), P(c1 - 80, gz)], fill=(120, 124, 160), width=1)
            d.rectangle([P(c0 + 1650, e0 + 1150), P(c0 + 2900, e0 + 2250)], fill=(40, 96, 58))
            d.line([P(c0 + 400, e1 - 350), P(c1 - 400, e0 + 350)], fill=(255, 220, 150), width=3)
            for k in range(5):
                zz = e0 + 700 + k * 520
                d.rectangle([P(c1 + 120, zz), P(c1 + 700, zz + 150)], fill=(110, 100, 90))
        elif name == "SUMMIT CITY":          # two halves on the flanks of a ridge, a crest road, switchbacks
            mx = (c0 + c1) / 2
            d.polygon(PP([(mx - 420, e0 + 150), (mx + 420, e0 + 150), (mx + 520, e1 - 150), (mx - 520, e1 - 150)]), fill=(214, 224, 236))
            for k in range(1, 4):
                for sgn in (-1, 1):
                    gx = mx + sgn * (520 + (c1 - mx - 840) * k / 3)
                    d.line([P(gx, e0 + 80), P(gx, e1 - 80)], fill=(120, 124, 160), width=1)
            for k in range(1, 7):
                gz = e0 + 320 + (e1 - e0 - 640) * k / 7
                d.line([P(c0 + 80, gz), P(mx - 520, gz)], fill=(120, 124, 160), width=1)
                d.line([P(mx + 520, gz), P(c1 - 80, gz)], fill=(120, 124, 160), width=1)
            d.line([P(mx, e0 + 300), P(mx, e1 - 300)], fill=(255, 220, 150), width=3)
            for zz in (e0 + 1100, e0 + 2500):
                d.line(PP([(mx - 520, zz), (mx - 150, zz + 160), (mx - 420, zz + 320), (mx, zz + 480), (mx + 420, zz + 320), (mx + 150, zz + 160), (mx + 520, zz)]), fill=(120, 124, 160), width=2)
        else:                                # Coral Key: the grid that stands
            for k in range(11):
                gx = c0 + 320 + 486 * k
                d.line([P(gx, e0 + 320), P(gx, e1 - 320)], fill=(120, 124, 160), width=1)
            for k in range(5):
                gz = e0 + 320 + 465 * k
                d.line([P(c0 + 320, gz), P(c1 - 320, gz)], fill=(255, 220, 150) if k == 2 else (120, 124, 160), width=3 if k == 2 else 1)
    # Jackpot City: no ring, one long strip, big blocks
    jb = JACKPOT["box"]
    d.rectangle([P(jb[0], jb[3]), P(jb[2], jb[1])], fill=(74, 62, 70))
    for z in JACKPOT["cross"]:
        d.line([P(jb[0], z), P(jb[2], z)], fill=(120, 124, 160), width=1)
    for x in JACKPOT["back"]:
        d.line([P(x, jb[1]), P(x, jb[3])], fill=(120, 124, 160), width=1)
    d.line(PP(JACKPOT["strip"]), fill=(255, 110, 200), width=5)
    # towns
    for name, tx, tz in TOWNS:
        d.rectangle([P(tx - 600, tz - 450), P(tx + 600, tz + 450)], fill=(70, 84, 62), outline=(220, 200, 150), width=2)
        for k in range(-2, 3):
            d.line([P(tx + k * 240, tz - 450), P(tx + k * 240, tz + 450)], fill=(150, 150, 130), width=1)
        d.line([P(tx - 600, tz), P(tx + 600, tz)], fill=(220, 200, 150), width=2)
    # trunks
    for name, pts, bridges, built in TRUNKS:
        d.line(PP(pts), fill=(255, 190, 90), width=6, joint="curve")
        for (i, j) in bridges:
            d.line(PP(pts[i:j + 1]), fill=(120, 220, 255), width=6)
    for label, tx, tz in TUNNELS:
        px, pz = P(tx, tz)
        d.ellipse([px - 13, pz - 13, px + 13, pz + 13], fill=(20, 20, 20), outline=(255, 255, 255), width=3)
    # the sky city (later stage)
    sx, sz, sr = SKY
    px, pz = P(sx, sz)
    d.ellipse([px - sr / S, pz - sr / S, px + sr / S, pz + sr / S], outline=(200, 170, 255), width=4)
    dashed(SKY_ROAD, (200, 170, 255), 4)
    # labels
    gold, soft = (255, 220, 150), (220, 224, 240)
    lab(-2250, -1500, "OLD MAP", 24)
    lab(0, 150, "DOWNTOWN", 30, (255, 255, 255), "ma")
    lab(0, 760, "(dead centre)", 20, soft, "ma")
    lab(HALO[0], HALO[1] - 300, "HALO CITY", 32, gold, "ma")
    lab(HALO[0], HALO[1] + 300, "futuristic, moved here", 20, soft, "ma")
    lab(HALO_OLD[0], HALO_OLD[1] - 1500, "Halo City today", 20, (170, 176, 190), "ma")
    lab(-25500, -4600, "NEON HARBOR", 34, gold)
    lab(-25500, -3950 + 4400, "New York: tight grid, a diagonal avenue,", 20, soft)
    lab(-25500, -3950 + 4850, "a central park, docks on the east shore", 20, soft)
    lab(21300, -4900, "SUMMIT CITY", 34, gold)
    lab(21300, 250, "snowy, snowing: two halves on a ridge,", 20, soft)
    lab(21300, 700, "a crest road, switchbacks, a ridge tunnel", 20, soft)
    lab(5600, 9100, "CORAL KEY", 34, gold)
    lab(5600, 9780, "Miami beach city (frame built)", 20, soft)
    lab(1800, -7300, "JACKPOT CITY", 32, gold)
    lab(1800, -6600, "Las Vegas: one long strip", 20, soft)
    lab(1800, -6150, "in a desert, no ring road", 20, soft)
    for name, tx, tz in TOWNS:
        lab(tx, tz + 520, name, 18, (220, 200, 150), "ma")
    lab(-6500, 8300, "SKY CITY (a later stage)", 20, (200, 170, 255), "ma")
    lab(-14500, -1500, "Westway", 24, gold)
    lab(15800, -1500, "Eastway", 24, gold)
    lab(-19500, -8600, "Northern Causeway", 24, gold)
    lab(14500, -10300, "Northern Causeway", 24, gold)
    lab(-2900, -2700, "North Spur", 22, gold)
    lab(3600, -5100, "Mesa Road", 22, gold)
    lab(HALO_S[0] + 150, -1500, "Halo Spur", 22, gold)
    lab(3200, 3700, "Coast Bridge", 22, gold)
    lab(9200, 3700, "Halo Bridge", 22, gold)
    lab(-17500, 4300, "Bayshore West", 24, gold)
    lab(17600, 5900, "Bayshore East", 24, gold)
    lab(-11500, -9000, "rock island", 18, (200, 204, 210), "ma")
    lab(11000, -9200, "rock island", 18, (200, 204, 210), "ma")
    lab(300, -10200, "north cape: the Spur meets the Causeway", 18, (200, 204, 210), "ma")
    lab(-8000, -1500, "MAINLAND (hills, groves)", 20, (190, 220, 196))
    # legend
    lx, ly = P(-29500, 6600)
    items = [((130, 230, 160), "today's old map"), ((255, 190, 90), "highway on land / a city's ring road"), ((120, 220, 255), "highway as a sea bridge"),
             ((190, 200, 210), "highways that exist"), ((255, 90, 110), "the sea border: nothing passes it"), ((146, 120, 78), "desert"), ((150, 164, 178), "snow"),
             ((20, 20, 20), "tunnel (4 through hills, 1 under the sea)")]
    for i, (col, t) in enumerate(items):
        d.rectangle([lx, ly + i * 40, lx + 56, ly + i * 40 + 22], fill=col, outline=(200, 200, 200))
        d.text((lx + 72, ly + i * 40 - 3), t, font=F(22), fill=(230, 234, 240))
    out = os.path.join(os.path.dirname(HERE), "frame_overview.png")
    img.save(out)
    sm = img.copy()
    sm.thumbnail((1900, 1900))
    sm.save(os.path.join(os.path.dirname(HERE), "frame_overview_small.png"))

    # ---- numbers
    print("world", x1 - x0, "x", z1 - z0, "centre", ((x0 + x1) / 2, (z0 + z1) / 2))
    tot = sea = new = 0.0
    for name, pts, bridges, built in TRUNKS:
        L = length(pts)
        b = sum(length(pts[i:j + 1]) for i, j in bridges)
        tot += L
        sea += b
        if not built:
            new += L
        print(f"  {name:18s} {L:8.0f} studs, of it sea bridge {b:7.0f}  ({L / 190:4.0f} s at 190){'  BUILT' if built else ''}")
    print(f"trunks {tot:.0f}, of it bridge {sea:.0f}; not built yet {new:.0f}")
    for name, ((a, b, c, e), r) in CITIES.items():
        per = 2 * ((c - a) + (e - b)) - 8 * r + 2 * math.pi * r
        print(f"  {name:12s} ring {per:6.0f}, box {c - a} x {e - b}")
    print(f"  JACKPOT CITY strip {length(JACKPOT['strip']):.0f}, box {JACKPOT['box'][2] - JACKPOT['box'][0]} x {JACKPOT['box'][1] - JACKPOT['box'][3]}")
    la = 0.0
    for name, poly in LAND.items():
        A = area(poly)
        la += A
        print(f"  {name:10s} {A / 1e6:6.1f} M studs2 = {A / 65536:5.0f} tiles")
    today = (OLD_BOX[2] - OLD_BOX[0]) * (OLD_BOX[3] - OLD_BOX[1]) + (11424 - 4000) * (2290 + 1540) + area(LAND["CORAL KEY"])
    print(f"land {la / 1e6:.0f} M; standing today {today / 1e6:.0f} M; new land {(la - today) / 1e6:.0f} M = {(la - today) / 65536:.0f} tiles of 256")
    print(f"sea inside the border about {(area(BORDER) - la) / 1e6:.0f} M = {(area(BORDER) - la) / 65536:.0f} tiles; border {length(BORDER, True):.0f} studs; inside it {area(BORDER) / 1e6:.0f} M")
    print("Downtown -> Halo City (new) straight", round(math.hypot(*HALO)), "; Halo shift", T_HALO, "belt box x", min(p[0] for p in BELT), max(p[0] for p in BELT), "z", min(p[1] for p in BELT), max(p[1] for p in BELT))
    for n, c in (("Neon Harbor", (-23500, -1800)), ("Summit City", (23500, -2000)), ("Coral Key", (8250, 7650)), ("Jackpot City", (400, -5800)), ("Halo City", HALO)):
        print(f"  Downtown -> {n}: {math.hypot(*c):6.0f} straight = {math.hypot(*c) / 190:4.0f} s at 190")


if __name__ == "__main__":
    main()
