# f5_picture.py (F5, 2026-11-24): reports\F5_jumps.png from reports\F5_jumps_data.json (as it stands),
# reports\F5_design_data.json (after the proposed fix) and f5_tube.py (the tunnel). Side views to scale (1:1).
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
import f5_tube as TB

MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B = json.load(open(os.path.join(MX, "reports", "F5_jumps_data.json"), encoding="utf-8"))
A = json.load(open(os.path.join(MX, "reports", "F5_design_data.json"), encoding="utf-8"))
F = "C:/Windows/Fonts/"
f_title = ImageFont.truetype(F + "arialbd.ttf", 40)
f_head = ImageFont.truetype(F + "arialbd.ttf", 28)
f_sub = ImageFont.truetype(F + "arialbd.ttf", 22)
f_txt = ImageFont.truetype(F + "arial.ttf", 20)
f_small = ImageFont.truetype(F + "arial.ttf", 18)

BG = (246, 244, 239)
PANEL = (252, 251, 248)
INK = (34, 36, 42)
GREY = (115, 117, 123)
COL = {
    "Apron": (168, 168, 166), "Ground": (196, 190, 172), "Kicker": (150, 104, 70), "MegaLanding": (150, 104, 70), "Table": (88, 92, 104),
    "Barrier": (110, 110, 112), "LandingBack": (60, 150, 90), "Rail": (95, 200, 230), "Lip": (255, 170, 60), "LandDeck": (196, 150, 104),
    "RampDown": (196, 150, 104), "Lane": (90, 92, 98),
}
PLATE = (40, 190, 225)
GOOD, HARD, BAD = (30, 145, 65), (225, 140, 10), (205, 35, 35)
NEW = (30, 140, 75)
RING = (70, 170, 225)

W = 2600
img = Image.new("RGB", (W, 4200), BG)
d = ImageDraw.Draw(img)


def text(xy, s, font=f_txt, fill=INK, anchor="la"):
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


class Panel:
    def __init__(self, x, y, w, h, s0, s1, y0, y1, same=True):
        self.x, self.y, self.w, self.h = x, y, w, h
        self.s0, self.s1, self.y0, self.y1 = s0, s1, y0, y1
        kx, ky = w / (s1 - s0), h / (y1 - y0)
        self.kx, self.ky = (min(kx, ky), min(kx, ky)) if same else (kx, ky)
        d.rectangle([x, y, x + w, y + h], fill=PANEL, outline=(200, 198, 190))

    def P(self, s, yy):
        return (self.x + (s - self.s0) * self.kx, self.y + self.h - (yy - self.y0) * self.ky)

    def solids(self, profile, shift=0.0, skip=()):
        for (s, iv) in profile:
            s = s + shift
            if not (self.s0 <= s <= self.s1):
                continue
            for (a, b, n) in iv:
                if n in skip:
                    continue
                a2, b2 = max(a, self.y0), min(b, self.y1)
                if b2 <= a2:
                    continue
                x0, yb = self.P(s - 1.0, a2)
                x1, yt = self.P(s + 1.0, b2)
                d.rectangle([x0, yt, x1, yb], fill=COL.get(n, (150, 150, 150)))

    def path(self, pts, color, shift=0.0, num=None):
        q = [self.P(a + shift, b) for (a, b) in pts if self.s0 <= a + shift <= self.s1 and b >= self.y0 - 2]
        if len(q) > 1:
            d.line(q, fill=color, width=4, joint="curve")
            x, y = q[-1]
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=color)
            if num is not None:
                d.ellipse([x - 13, y - 34, x + 13, y - 8], fill=color)
                text((x, y - 21), str(num), f_small, (255, 255, 255), anchor="mm")

    def plate(self, s, yy):
        x0, y0 = self.P(s - 12, yy)
        x1, _ = self.P(s + 12, yy)
        d.rectangle([x0, y0 - 5, x1, y0 + 1], fill=PLATE)

    def scale_bar(self, studs=50):
        x0, y0 = self.x + self.w - 330 - studs * self.kx, self.y + 22
        d.line([x0, y0, x0 + studs * self.kx, y0], fill=INK, width=3)
        for xx in (x0, x0 + studs * self.kx):
            d.line([xx, y0 - 6, xx, y0 + 6], fill=INK, width=3)
        text((x0 + studs * self.kx + 8, y0 - 11), f"{studs} studs, to scale both ways", f_small, GREY)

    def legend(self, title, items, color=INK):
        text((self.x + 16, self.y + 12), title, f_sub, color)
        for i, (c, s) in enumerate(items):
            yy = self.y + 46 + i * 26
            d.ellipse([self.x + 16, yy - 2, self.x + 38, yy + 20], fill=c)
            text((self.x + 27, yy + 9), str(i + 1), f_small, (255, 255, 255), anchor="mm")
            text((self.x + 48, yy), s, f_small, c)


def color_of(row):
    v = row.get("verdict", "")
    if row.get("ok") is True:
        return GOOD if row.get("vn", 0) <= 45 else HARD
    if v.startswith("LANDS") and "WRECK" not in v and "wreck" not in v and "UNDERSIDE" not in v:
        return GOOD if "clean" in v else HARD
    return BAD


def caption(x, y, lines, color=INK):
    for i, s in enumerate(lines):
        text((x, y + i * 25), s, f_small, color)
    return y + len(lines) * 25


LEFT, RIGHT, PW = 40, 1320, 1240


def pair(y, title, intro, before, after, ph=300):
    text((LEFT, y), title, f_head)
    yy = y + 38
    for s in intro:
        text((LEFT, yy), s, f_txt)
        yy += 26
    yb = before(yy + 8, ph)
    ya = after(yy + 8, ph)
    return max(yb, ya) + 26


def row_paths(p, rows, picks, shift=0.0):
    items = []
    for i, (v, lab) in enumerate(picks):
        rr = [x for x in rows if x["v"] == v]
        if not rr:
            continue
        r = rr[0]
        c = color_of(r)
        p.path(r["path"], c, shift=shift, num=i + 1)
        items.append((c, lab))
    return items


# ---------------------------------------------------------------- 1. bay
def bay_before(y, ph):
    r = B["StuntBaysmain/jump_07"]
    lip = r["lip_s"]
    p = Panel(LEFT, y, PW, ph, -60, 400, -2, 60)
    p.solids(r["profile"], shift=lip)
    p.scale_bar()
    items = row_paths(p, r["rows"], [(120, "120: short, lands under the landing; its roof meets the ramp's underside"),
                                     (160, "160: lands (only 152-163 work)"),
                                     (180, "180 (stock car + the pad): over the landing, 63 into the flat: wreck"),
                                     (240, "240 (maxed + the pad): out of the bay into its end barrier")], shift=lip)
    p.legend("AS IT STANDS", items)
    return caption(LEFT, y + ph + 8, ["Kicker: 10 high, 15.5 deg. Landing: the park's mega landing, its top 16.6 high (6 over the lip), 92 past the lip, 80 long,",
                                      "with 14 studs of open space under its high end."])


def bay_after(y, ph):
    a = A["StuntBaysmain/jump_07"]
    q = Panel(RIGHT, y, PW, ph, -60, 400, -2, 60)
    q.solids(a["profile"])
    q.plate(a["plate_s"], 0.62)
    dz = a["design"]
    items = row_paths(q, dz["rows"], [(60, "60: lands, 16 into it"), (160, "160: lands, 26 into it"), (310, "310 (the fastest car, BOOST held): lands, 33 into it")])
    q.legend("AFTER: A LAUNCH PLATE, A LONGER SOLID LANDING", items, NEW)
    q.scale_bar()
    return caption(RIGHT, y + ph + 8, [f"Kicker out; a launch plate (cyan) 40 before it: LaunchV {dz['V']}, LaunchU {dz['U']}, LaunchTime {dz['T']}, MinSpeed 60.",
                                       "Landing: same high edge, 140 long at 6.6 deg, solid; a 12-deg back wedge (green) so nothing overhangs. The approach pad moves",
                                       "to the run-out. Every entry 60-310 lands, 16-34 into it; under 60: no throw, it drives up and over."], NEW)


# ---------------------------------------------------------------- 2. gap
def gap_before(y, ph):
    r = B["RoadStuntsmain/gapjump_1"]
    lip = r["lip_s"]
    p = Panel(LEFT, y, PW, ph, -50, 440, -2, 55)
    p.solids(r["profile"], shift=lip, skip=("Rail",))
    p.scale_bar()
    items = row_paths(p, r["rows"], [(120, "120 (stock car): lands on the table"), (180, "180 (maxed car): lands, hard"),
                                     (240, "240 (maxed, BOOST held): past the table, 83 into the flat: wreck")], shift=lip)
    p.legend("AS IT STANDS", items)
    return caption(LEFT, y + ph + 8, ["Curved kicker 18 deg, 9 high; a 50 gap; a table 7 high (a wedge up, 90 flat, a wedge down). No pad: the car's own speed.",
                                      "Works from about 85 to 190. Three rings stand on the arc of 150."])


def gap_after(y, ph):
    a = A["RoadStuntsmain/gapjump_1"]
    q = Panel(RIGHT, y, PW, ph, -50, 440, -2, 55)
    q.solids(a["profile"], skip=("Rail",))
    for (rs, ry, rn) in a["rings"]:
        cx, cy = q.P(rs, ry)
        d.ellipse([cx - 4, cy - 12 * q.ky, cx + 4, cy + 12 * q.ky], outline=RING, width=3)
    q.plate(a["plate_s"], 0.62)
    dz = a["design"]
    items = row_paths(q, dz["rows"], [(30, "30: on the table, 36 into it, all three rings"), (160, "160: on the table, 38 into it, all three rings"),
                                      (310, "310: on the table, 31 into it (misses the last two rings)")])
    q.legend("AFTER: A LAUNCH PLATE THROUGH THE RINGS", items, NEW)
    q.scale_bar()
    return caption(RIGHT, y + ph + 8, [f"Kicker out; the plate at its foot: LaunchV {dz['V']}, LaunchU {dz['U']}, LaunchTime {dz['T']}. Table and rings stay.",
                                       "Every entry 30-310 lands on the table; the rings are threaded from 30 to 200."], NEW)


# ---------------------------------------------------------------- 3. glide
def glide_before(y, ph):
    r = B["RoadStuntsmain/glide_1"]
    lip = r["lip_s"]
    p = Panel(LEFT, y, PW, ph, -50, 720, -2, 70)
    p.solids(r["profile"], shift=lip, skip=("Rail",))
    fb = r.get("float_box")
    x0, y0 = p.P(fb[0] + lip * 0, fb[3])
    x1, y1 = p.P(fb[1], fb[2])
    d.rectangle([x0, y0, x1, y1], outline=(120, 170, 230), width=2)
    text((x0 + 6, y1 - 24), "low gravity, 220 long", f_small, (80, 130, 200))
    p.scale_bar()
    items = row_paths(p, r["rows"], [(120, "120 (only possible without the pads): lands"),
                                     (220, "220 (a stock car after the three pads): 88 into the ground: wreck"),
                                     (300, "300 (a maxed car after the pads): 107 into it: wreck")], shift=lip)
    p.legend("AS IT STANDS", items)
    return caption(LEFT, y + ph + 8, ["Three pads (+60 each, capped at 1.85 x the car's top speed) push every car to 222+; the kicker (14 deg) throws it into the box;",
                                      "it leaves the box 40-50 up and falls at full gravity. It never works at the speed the pads give."])


def glide_after(y, ph):
    a = A["RoadStuntsmain/glide_1"]
    q = Panel(RIGHT, y, PW, ph, -50, 720, -2, 70)
    q.solids(a["profile"], skip=("Rail",))
    z0, z1 = a["zone"]
    x0, y0 = q.P(z0, 60.4)
    x1, y1 = q.P(z1, 6.4)
    d.rectangle([x0, y0, x1, y1], outline=(120, 170, 230), width=2)
    text((x0 + 6, y1 - 24), f"low gravity, {a['zone_len']} long", f_small, (80, 130, 200))
    for (rs, ry, rn) in a["rings"]:
        cx, cy = q.P(rs, ry)
        d.ellipse([cx - 4, cy - 13 * q.ky, cx + 4, cy + 13 * q.ky], outline=RING, width=3)
    q.plate(a["plate_s"], 0.62)
    dz = a["design"]
    items = row_paths(q, dz["rows"], [(30, "30: lands, 42 into it"), (160, "160: lands, 46 into it"), (310, "310: lands, 44 into it")])
    q.legend("AFTER: A PLATE, A LONGER LOW-GRAVITY BOX, NO PADS", items, NEW)
    q.scale_bar()
    return caption(RIGHT, y + ph + 8, [f"Kicker and the three pads out; the plate: LaunchV {dz['V']}, LaunchU {dz['U']}, LaunchTime {dz['T']}; the box {a['zone_len']} long, so",
                                       "the car comes down inside it. Every entry 30-310 lands, 42-46 into it; the rings stay (threaded from 30 to 240)."], NEW)


# ---------------------------------------------------------------- 4. pads
def pad_before(y, ph):
    r = B["Activities/PAD_MESA"]
    p = Panel(LEFT, y, PW, ph, -40, 240, -2, 42)
    p.solids(r["profile"])
    p.plate(0, r["plate_y"])
    p.scale_bar(25)
    items = row_paths(p, r["rows"], [(35, "35: on the deck, 54 into it"), (150, "150: on the deck, 54 into it"), (250, "250: on the deck, 57 into it")])
    p.legend("MESA HOP AS IT STANDS (the same at every pad)", items)
    return caption(LEFT, y + ph + 8, ["The plate SETS the car's speed (LaunchV 90 along, LaunchU 71 up): the same arc at any entry speed."])


def pad_after(y, ph):
    d.rectangle([RIGHT, y, RIGHT + PW, y + ph], fill=PANEL, outline=(200, 198, 190))
    lines = [("THEY WORK: NO CHANGE PROPOSED", NEW, f_sub),
             ("All 10 pads and the RAIL CANNON, entry 35 / 60 / 100 / 150 / 200 / 250:", INK, f_txt),
             ("each lands on its own deck, raft or target.", INK, f_txt),
             ("Touchdown 51-57 into the surface: under the wreck line (60), but nearer", INK, f_txt),
             ("to it than the fixed jumps (16-46): a drop test in Studio says how close.", INK, f_txt),
             ("A player sees a round cyan plate with an arrow and a lit arc to the deck.", INK, f_txt),
             ("These are the model for every fix above.", NEW, f_txt)]
    for i, (s, c, f) in enumerate(lines):
        text((RIGHT + 20, y + 18 + i * 36), s, f, c)
    return y + ph


# ---------------------------------------------------------------- 5. tunnel
def tunnel(y):
    text((LEFT, y), "5. THE \"SPIN\": THE WALL-RIDE TUNNEL ON THE HALO SPUR  (StuntBaysmain/tunnel_06, the Halo Spur's west side)", f_head)
    text((LEFT, y + 38), "From above: traffic drives LEFT TO RIGHT (+z) on the near lanes; the bay is on its right. The tube: 360 long, 68 across inside, 20 flat panels.", f_txt)
    y += 76
    # from above: z horizontal (travel left -> right), x vertical (the highway at the top)
    p = Panel(LEFT, y, 2520, 560, -800, 160, 10790, 11000)

    def A(x, z):  # world (x, z) -> picture: z along, x up (bigger x = up = the highway side)
        return p.P(z, x)

    def poly(pts, fill):
        d.polygon([A(x, z) for (x, z) in pts], fill=fill)
    poly([(10916, -800), (10982, -800), (10982, 160), (10916, 160)], (92, 94, 100))
    for lx in (10925.5, 10940.5, 10957.5, 10972.5):
        pass
    for zz in range(-800, 160, 40):
        for lx in (10933, 10965):
            d.line([A(lx, zz), A(lx, zz + 20)], fill=(235, 235, 235), width=2)
    d.line([A(10949, -800), A(10949, 160)], fill=(240, 200, 60), width=3)
    poly([(10825, -532.7), (10916, -532.7), (10916, -52.7), (10825, -52.7)], (168, 168, 166))
    poly([(10916, -662.7), (10916, -532.7), (10825, -532.7)], (182, 182, 178))
    poly([(10916, 77.3), (10916, -52.7), (10825, -52.7)], (182, 182, 178))
    poly([(10835, -452.7), (10905, -452.7), (10905, -92.7), (10835, -92.7)], (66, 68, 74))
    poly([(10864.4, -452.7), (10875.6, -452.7), (10875.6, -92.7), (10864.4, -92.7)], (100, 102, 108))
    poly([(10860, -509.7), (10880, -509.7), (10880, -483.7), (10860, -483.7)], PLATE)
    for zz in (-760, -300, 100):
        a = A(10925.5, zz)
        d.polygon([(a[0] + 20, a[1]), (a[0], a[1] - 9), (a[0], a[1] + 9)], fill=(255, 255, 255))
    pts = [A(10925.5, -790), A(10925.5, -700), A(10905, -620), A(10880, -545), A(10870, -497), A(10870, -452.7), A(10870, -92.7), A(10870, 40), A(10910, 120)]
    d.line(pts, fill=(255, 140, 30), width=6)
    gx = [(-442.7, "gate 1"), (-272.7, "gate 2 (high: 95+ deg up the right wall)"), (-102.7, "gate 3")]
    for zz, lab in gx:
        a = A(10912, zz)
        text((a[0], a[1] + 4), lab, f_small, (200, 60, 160), anchor="ma")
    text((A(10985, -790)[0] + 6, A(10985, -790)[1] + 4), "Halo Spur: traffic this way on the near lanes", f_small, (255, 255, 255))
    text((A(10829, -455)[0] - 8, A(10829, -455)[1] + 4), "mouth: floor 0.60, apron 0.37 (a 0.23 step)", f_small, INK, anchor="ra")
    text((A(10829, -95)[0] + 8, A(10829, -95)[1] + 4), "far mouth: a car still high on the wall falls up to 66 here", f_small, BAD)
    text((A(10884, -496.7)[0], A(10884, -496.7)[1] - 4), "pad +60, on the axis", f_small, INK, anchor="mb")
    text((A(10829, -640)[0], A(10829, -640)[1] + 4), "taper 130", f_small, INK, anchor="ma")
    text((A(10800, -790)[0] + 6, A(10800, -790)[1] - 26), "Orange: the line a driver takes: 55 across from the near lane in about 210 studs, straight in on the floor, straight out.",
         f_small, (200, 100, 10))
    x0, y0 = p.x + 16, p.y + 18
    d.line([x0, y0, x0 + 50 * p.kx, y0], fill=(255, 255, 255), width=3)
    text((x0 + 50 * p.kx + 8, y0 - 10), "50 studs", f_small, (255, 255, 255))
    y += 560 + 20
    # the unrolled tube (not to scale: along = 0..360 studs, round = 0..360 degrees)
    text((LEFT, y), "Inside the tube, unrolled: along the tube left to right, round the tube upward (0 = the floor, 90 = the right-hand wall, 180 = the ceiling). Entering at 150.", f_txt)
    y += 32
    q = Panel(LEFT + 140, y, 1500, 520, 0, 360, 0, 360, same=False)
    for (lo, hi) in ((60, 120), (240, 300)):
        a, b = q.P(0, hi), q.P(360, lo)
        d.rectangle([a[0], a[1], b[0], b[1]], fill=(250, 226, 224))
    for deg, lab in ((0, "floor"), (90, "right wall"), (180, "ceiling"), (270, "left wall"), (360, "floor")):
        a = q.P(0, deg)
        text((a[0] - 10, a[1] - 11), lab, f_small, GREY, anchor="ra")
    text((q.P(0, 0)[0], q.P(0, 0)[1] + 6), "mouth", f_small, GREY)
    text((q.P(360, 0)[0], q.P(360, 0)[1] + 6), "far mouth", f_small, GREY, anchor="ra")
    text((q.P(4, 103)[0], q.P(4, 103)[1]), "wall-guide band", f_small, (190, 90, 90))
    text((q.P(4, 283)[0], q.P(4, 283)[1]), "wall-guide band", f_small, (190, 90, 90))

    def draw(r, color, num):
        seg, segs = [], []
        for (z, u) in r["path"]:
            dd = ((u / TB.R) * 180 / math.pi) % 360
            if seg and abs(dd - seg[-1][1]) > 180:
                segs.append(seg)
                seg = []
            seg.append((max(0, min(360, z)), dd))
        segs.append(seg)
        for s_ in segs:
            if len(s_) > 1:
                d.line([q.P(*pp) for pp in s_], fill=color, width=5)
        e = q.P(*segs[-1][-1])
        d.ellipse([e[0] - 13, e[1] - 13, e[0] + 13, e[1] + 13], fill=color)
        text(e, str(num), f_small, (255, 255, 255), anchor="mm")

    draw(TB.run(150, math.radians(30), "today"), BAD, 1)
    draw(TB.run(150, 0.0, "steer"), HARD, 2)
    draw(TB.run(150, 0.0, "tube"), GOOD, 3)
    lx = LEFT + 1680
    leg = [(BAD, "1. TODAY, hands off after steering 30 deg up the wall:", "    the wall guide turns it back along the tube; 40 deg round at most."),
           (HARD, "2. TODAY, steering held (any steer of 0.3+ turns the guide off):", "    a tight circle: round and back out the mouth it came in by."),
           (GOOD, "3. PROPOSED, hands off, from 80 studs/s:", "    one full corkscrew turn, back on the floor before the far mouth.")]
    yy = y
    for c, a1, a2 in leg:
        text((lx, yy), a1, f_small, c)
        text((lx, yy + 24), a2, f_small, c)
        yy += 64
    yy = caption(lx, yy + 10, ["Straight in (the pad's line): the floor, nothing else, at any speed.",
                               "A full turn round the tube is impossible hands off: the tube's",
                               "panels (TunnelPanel) are in the wall guide's list.",
                               "Proposed: attribute StickGuide = \"tube\" on this bay's 20 panels",
                               "(and tunnel_05's), read by AChassis/Arcade: no wall guide; the",
                               "heading eased to a 55-deg corkscrew; the last 180 studs bring it",
                               "down. The Stunt Park's tube keeps its rules."])
    return max(y + 520, yy) + 26


y = 30
text((40, y), "THE JUMPS AND THE SPIN: what a car gets today, and after the proposed fix", f_title)
text((40, y + 52), "Side views to scale from the place's dump (stage_readback\\F5_stunts*.lua). Flights by the game's own rules: the car feels gravity 90 (AChassis Tune.GravComp,"
     " not 196.2), no air drag, no BOOST or FLY in the air; a touchdown over 60 into the surface is a wreck (Crash.WreckSpeed).", f_txt, GREY)
text((40, y + 78), "Speeds are at the kicker's foot (studs/s; 100 reads 90 mph). Green = lands, orange = lands hard (45-60 into it), red = misses or wrecks. "
     "Numbered dots = where each flight ends.", f_txt, GREY)
y += 124
y = pair(y, "1. STUNT BAY JUMP  (jump_07 on the Mesa Road, jump_08 on the North Spur: the same piece)",
         ["A small kicker paired with the Stunt Park's MEGA landing, which belongs to the park's 22-high ramp. The bay's pad adds 60: a stock car comes at ~180."],
         bay_before, bay_after)
y = pair(y, "2. GAP JUMP  (gapjump_1, gapjump_2: both on the Mesa Road)", ["Works for most drivers; only BOOST held (or the fastest crate cars) carries a car past the table."],
         gap_before, gap_after, ph=270)
y = pair(y, "3. GLIDE  (glide_1, glide_2: on the Eastway, one each way)", ["Its own three boost pads make it fail every time."], glide_before, glide_after, ph=270)
y = pair(y, "4. JUMP PADS OF THE THINGS TO DO  (10 pads + the RAIL CANNON)", ["The game's LAUNCH push: the right way to make a jump."], pad_before, pad_after, ph=270)
y = tunnel(y)
text((40, y), "17 jump pieces judged: 13 work as they stand (the 11 launch plates; the 2 gap jumps without BOOST); the 2 bay jumps and the 2 glides do not.", f_sub)
text((40, y + 32), "Not knowable from files: how hard a 50-60 touchdown is on the springs; how the 18-deg panel joints and the steering feel on the tube's wall. "
     "Numbers: tools\\f5_jumps.py, f5_design.py, f5_tube.py.", f_txt, GREY)
img = img.crop((0, 0, W, y + 80))
img.save(os.path.join(MX, "reports", "F5_jumps.png"))
print("saved", img.size)
