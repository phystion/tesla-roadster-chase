# tools/t1_pilot.py (contract T1b): reports/T1_pilot.png, THE LOOP pilot as 79_tunnels.lua builds it, over what stands
# today: the plan (the layout's streets from layouts/main_t1.lua via tools/t1_data/pilot.json, the fill buildings from the
# place's dump fixes/dump_building_scale.json, Z2's Skyway Park lawns and car park tiles as 71_structure_J.lua lays them, the
# bank, the quest people), the long section along the line z -5,720, and three cross-sections (a tube, THE VAULT, THE
# SPIRAL's shaft) with the voxel cells the carve clears and the cell of ground left over every roof.
#   python -I tools/t1_pilot.py
import json, math, pathlib
from PIL import Image, ImageDraw, ImageFont
WORK = pathlib.Path(__file__).resolve().parent.parent
D = json.loads((WORK / "tools" / "t1_data" / "pilot.json").read_text())
DUMP = json.loads((WORK / "fixes" / "dump_building_scale.json").read_text())
S = D["S"]
def font(sz, bold=False):
    for f in (["arialbd.ttf", "Arial Bold.ttf"] if bold else ["arial.ttf", "Arial.ttf"]):
        try:
            return ImageFont.truetype(f, sz)
        except OSError:
            pass
    return ImageFont.load_default()
F12, F14, F16, F18, F22, F36 = font(13), font(15), font(17), font(19, True), font(22, True), font(36, True)
BG = (246, 244, 238); INK = (30, 32, 38); MUTED = (110, 112, 120); PAVE = (222, 220, 214); LAWN = (178, 204, 150); BLD = (176, 178, 186)
STREET = (150, 152, 160); SKY = (124, 158, 206); CUT = (214, 168, 76); TUBE = (152, 64, 150); HALL = (198, 154, 52); SHAFT = (210, 120, 60)
EARTH = (196, 170, 132); AIR = (250, 250, 252); RED = (200, 40, 40); CONC = (150, 148, 144); ROOF = (120, 118, 114); DECK = (82, 82, 84)
W, H = 2600, 2790
img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)
def rect(dd, a, b, **kw):
    dd.rectangle([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], **kw)
def ell(dd, a, b, **kw):
    dd.ellipse([min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1])], **kw)
d.text((40, 24), "THE LOOP PILOT: THE VAULT LINE, as 79_tunnels.lua builds it (contract T1b, 2026-11-23)", font=F36, fill=INK)
d.text((40, 72), "West Gate (a T on AvWest, an open cutting, the portal) - west tube - THE VAULT (a round hall under the Strip) - east tube - THE SPIRAL (one turn down an open "
       "shaft) - East Gate (a T on AvEast). No AI traffic on any of it; every number is the pilot's own.", font=F16, fill=MUTED)

# ---------------------------------------------------------------------------------------------------------------- plan
class Pane:
    def __init__(self, dd, w, h, wx0, wx1, wz0, wz1):
        self.d, self.w, self.h = dd, w, h
        self.wx0, self.wz0 = wx0, wz0
        self.k = min(w / (wx1 - wx0), h / (wz1 - wz0))
    def p(self, x, z):
        return ((x - self.wx0) * self.k, (z - self.wz0) * self.k)
    def rect(self, x0, z0, x1, z1, **kw):
        rect(self.d, self.p(x0, z0), self.p(x1, z1), **kw)
    def circle(self, x, z, r, **kw):
        ell(self.d, self.p(x - r, z - r), self.p(x + r, z + r), **kw)
    def line(self, pts, **kw):
        self.d.line([self.p(x, z) for x, z in pts], **kw)
    def band(self, pts, half, fill):
        for i in range(len(pts) - 1):
            (ax, az), (bx, bz) = pts[i], pts[i + 1]
            l = math.hypot(bx - ax, bz - az)
            if l < 1e-6:
                continue
            nx, nz = -(bz - az) / l * half, (bx - ax) / l * half
            self.d.polygon([self.p(ax + nx, az + nz), self.p(bx + nx, bz + nz), self.p(bx - nx, bz - nz), self.p(ax - nx, az - nz)], fill=fill)
            ell(self.d, self.p(bx - half, bz - half), self.p(bx + half, bz + half), fill=fill)
    def label(self, x, z, text, f=F14, fill=INK, anchor="mm"):
        self.d.text(self.p(x, z), text, font=f, fill=fill, anchor=anchor)

B = D["box"]
PW, PH = W - 80, 1180
pimg = Image.new("RGB", (PW, PH), BG)
P = Pane(ImageDraw.Draw(pimg), PW, PH, B["x0"], B["x1"], B["z0"], B["z1"])
d.text((40, 100), "PLAN (north up): grey = today's streets, blue = the Skyway (raised 21), buildings = the place's fill buildings (the F4 dump), green = the Skyway Park's lawns", font=F18, fill=INK)
P.rect(-300, -6300, 1300, -5150, fill=PAVE)
for x in range(-90, 151, 38):
    for z in range(-5910, -5735, 42):
        P.rect(x, z, x + 30, z + 34, fill=LAWN)
for x in range(616, 953, 48):
    for z in range(-5912, -5731, 40):
        P.rect(x, z, x + 48, z + 40, fill=(204, 204, 208), outline=(186, 186, 190))
P.label(800, -5885, "the Skyway car park", F12, MUTED)
for b in DUMP["buildings"]:
    if b["f"] != "FillJ":
        continue
    x, z, hx, hz = b["x"], b["z"], b["sx"] / 2, b["sz"] / 2
    if abs(abs(b.get("yaw") or 0) - 90) < 1:
        hx, hz = hz, hx
    if x + hx < B["x0"] or x - hx > B["x1"] or z + hz < B["z0"] or z - hz > B["z1"]:
        continue
    taken = b["n"] == "J_030"
    P.rect(x - hx, z - hz, x + hx, z + hz, fill=(240, 206, 206) if taken else BLD, outline=RED if taken else (140, 142, 150), width=3 if taken else 1)
    if taken:
        P.line([(x - hx, z - hz), (x + hx, z + hz)], fill=RED, width=2)
        P.line([(x - hx, z + hz), (x + hx, z - hz)], fill=RED, width=2)
        TAKEN_LABEL = (x, z - hz - 14)
    else:
        P.label(x, z, b["n"], F12, (70, 72, 80))
P.rect(264, -5677, 376, -5575, fill=(214, 200, 150), outline=(150, 120, 40), width=2)
P.label(320, -5600, "BANK", F14, (120, 90, 20))
for name, x, z in (("DICE", 1021, -5513), ("ACE", 433, -5923)):
    P.circle(x, z, 7, fill=(40, 120, 200))
    P.label(x + 12, z, name, F12, (40, 120, 200), "lm")
for ch in D["chains"]:
    if ch["pilot"]:
        continue
    P.band([(p[0], p[2]) for p in ch["pts"]], ch["width"] / 2, SKY if ch["raised"] else STREET)
P.label(TAKEN_LABEL[0], TAKEN_LABEL[1], "J_030 TAKEN (to a record; undo puts it back)", F12, RED)
for name, x, z in (("AvWest", -300, -5300), ("the Strip", 400, -5300), ("AvEast", 1300, -5300), ("the wide street z -5,480", 150, -5480), ("the Skyway", -200, -5906)):
    P.label(x, z, name, F14, (40, 42, 50))
def chain(name):
    for c in D["chains"]:
        if c["name"] == name:
            return c
gate = chain("LoopWestGate")
P.rect(-270, -5745, 128, -5695, fill=(232, 196, 120))
P.rect(-270, -5740, 123, -5700, fill=CUT)
P.label(-75, -5720, "WEST GATE: open cutting, 8 %, walls 5 thick", F14, INK)
P.rect(123, -5745, 128, -5695, fill=(90, 70, 40))
P.label(126, -5770, "portal x 123 (deck -28.9) \"THE LOOP\"", F12, INK)
for (x0, x1) in ((128, 305), (495, 975)):
    P.rect(x0, -5745, x1, -5695, fill=(218, 196, 226), outline=TUBE, width=2)
    for x in range(int(x0), int(x1), 24):
        P.line([(x, -5720), (min(x + 14, x1), -5720)], fill=TUBE, width=3)
P.label(216, -5680, "west tube, under", F12, TUBE)
P.label(735, -5680, "east tube, level -36, under the car park", F12, TUBE)
h = D["hall"]
P.circle(h["c"][0], h["c"][2], h["wallIn"] + 5, fill=(236, 214, 160), outline=HALL, width=3)
P.circle(h["c"][0], h["c"][2], h["ringR"] + h["ringW"] / 2, outline=(160, 120, 30), width=2)
P.circle(h["c"][0], h["c"][2], h["ringR"] - h["ringW"] / 2, outline=(160, 120, 30), width=2)
P.circle(h["c"][0], h["c"][2], h["drum"], fill=HALL)
P.label(h["c"][0], h["c"][2] - 108, "THE VAULT (floor -36, 25 clear)", F16, (120, 90, 20))
s = D["shaft"]
P.circle(s["c"][0], s["c"][2], s["wallOut"], fill=(240, 200, 170), outline=SHAFT, width=3)
P.circle(s["c"][0], s["c"][2], s["core"], fill=(200, 190, 180), outline=(120, 110, 100))
sp = chain("LoopSpiral")
P.line([(p[0], p[2]) for p in sp["pts"]], fill=SHAFT, width=4)
P.label(s["c"][0], s["c"][2], "core", F12, (90, 80, 70))
P.label(s["c"][0], s["c"][2] - 112, "THE SPIRAL: one turn, r 72, 7.96 %", F16, SHAFT)
eg = chain("LoopEastGate")
P.band([(p[0], p[2]) for p in eg["pts"]], 16, (238, 150, 110))
P.label(1180, -5765, "EAST GATE: a bridge over the shaft, then at grade", F12, INK, "lm")
for t in D["tees"]:
    P.circle(t["x"], t["z"], 9, fill=RED)
    P.label(t["x"] + (14 if t["x"] < 0 else -14), t["z"] + 30, "T " + t["node"], F12, RED, "lm" if t["x"] < 0 else "rm")
sx, sy = P.p(B["x0"] + 40, B["z1"] - 40)
P.d.line([(sx, sy), (sx + 200 * P.k, sy)], fill=INK, width=4)
P.d.text((sx, sy + 6), "200 studs", font=F14, fill=INK)
P.d.rectangle([0, 0, PW - 1, PH - 1], outline=(180, 180, 186))
img.paste(pimg, (40, 126))

# ------------------------------------------------------------------------------------------------- long section
SY0, SH_ = 1370, 600
d.text((40, SY0 - 36), "LONG SECTION along the line z -5,720, x -320 .. 1,320 (heights x 4): the layout's ground, the decks, the roofs, the cells the carve clears (white)", font=F18, fill=INK)
XS0, XS1, YS0, YS1 = -330, 1330, -64, 16
def sp_(x, y):
    return (60 + (x - XS0) / (XS1 - XS0) * (W - 120), SY0 + (YS1 - y) / (YS1 - YS0) * SH_)
rect(d, sp_(XS0, YS1), sp_(XS1, YS0), fill=EARTH)
def F(t): return 4 * math.floor((t - S["margin"]) / 4)
def C(t, clear): return 4 * math.ceil((t + clear + S["margin"]) / 4)
wt = chain("LoopWestTube"); et = chain("LoopEastTube")
def yAt(ch, x):
    pts = ch["pts"]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if (x - a[0]) * (x - b[0]) <= 0 and abs(b[0] - a[0]) > 1e-9:
            return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
    return None
SC = s["c"]
def helixTop(x, z):
    a = math.degrees(math.atan2(z - SC[2], x - SC[0]))
    return -36 + 36 * (((90 - a) % 360) / 360) + 0.4
for x in range(-270, 1200, 4):
    xc = x + 2
    lo = hi = None
    rs = math.hypot(xc - SC[0], -5720 - SC[2])
    if xc < 127:
        y = yAt(gate, xc)
        if y is not None:
            lo, hi = F(y + 0.4), 16
    elif xc < 305:
        y = yAt(wt, xc)
        lo, hi = F(y + 0.4), C(y + 0.4, S["clear"])
    elif xc < 495:
        lo, hi = F(-35.6), C(-35.6, S["hallClear"])
    elif xc < 975 or (xc < 1060 and rs >= s["wallOut"]):
        lo, hi = F(-35.6), C(-35.6, S["clear"])
    elif xc <= 1060:
        lo, hi = F(-35.6), 16
    elif rs < s["wallOut"]:
        lo, hi = F(helixTop(xc, -5720)), 16
    if lo is not None:
        rect(d, sp_(x, hi), sp_(x + 4, lo), fill=AIR)
d.line([sp_(g[0], g[1]) for g in D["ground"]], fill=(90, 120, 60), width=3)
def deckLine(ch, col):
    d.line([sp_(p[0], p[1] + 0.4) for p in ch["pts"]], fill=col, width=5)
deckLine(gate, CUT); deckLine(wt, TUBE); deckLine(et, TUBE)
for (x0, x1, flat) in ((123, 305, False), (495, 975, True)):
    for off, wdt in ((S["clear"] + S["roof"], 5), (S["clear"], 2)):
        pts = []
        for x in range(x0, x1 + 1, 4):
            y = -35.6 if flat else (yAt(wt, x) + 0.4)
            pts.append(sp_(x, y + off))
        d.line(pts, fill=(80, 80, 90), width=wdt)
rect(d, sp_(305, -7.6), sp_(495, -10.6), fill=(80, 80, 90))
d.line([sp_(305, -35.6), sp_(495, -35.6)], fill=HALL, width=5)
rect(d, sp_(370, -10.6), sp_(430, -35.2), fill=HALL)
d.text(sp_(400, -22), "DRUM", font=F14, fill=INK, anchor="mm")
rect(d, sp_(123, -7.5), sp_(128, 4.0), fill=(90, 70, 40))
d.text(sp_(126, 10), "portal", font=F12, fill=INK, anchor="mm")
# the spiral's first quarter under the line (its deck where it crosses z -5,720 east of the foot) and the bridge over it
pts = [sp_(x, helixTop(x, -5720)) for x in range(1060, 1124, 2) if math.hypot(x - SC[0], -5720 - SC[2]) < 88]
if len(pts) > 1:
    d.line(pts, fill=SHAFT, width=5)
d.line([sp_(1060, -35.6), sp_(1060, 0.4)], fill=SHAFT, width=2)
d.text(sp_(1070, -24), "THE SPIRAL: its foot (-36) right under its top (0) at x 1,060", font=F14, fill=SHAFT, anchor="lm")
d.line([sp_(1060, 0.4), sp_(1300, 0.4)], fill=(238, 150, 110), width=5)
for y, name in ((0, "ground -0.2"), (-36, "-36"), (-60, "-60: below it the game puts a car back")):
    d.line([sp_(XS0, y), sp_(XS0 + 20, y)], fill=INK, width=2)
    d.text(sp_(XS0 + 24, y), name, font=F12, fill=INK, anchor="lm")
d.line([sp_(XS0, -60), sp_(XS1, -60)], fill=RED, width=1)
for x, name in ((-300, "AvWest"), (400, "the Strip"), (1300, "AvEast")):
    d.line([sp_(x, 2), sp_(x, 12)], fill=INK, width=3)
    d.text(sp_(x, 14), name, font=F14, fill=INK, anchor="mb")
d.text((60, SY0 + SH_ + 10), "White = the cells the carve clears (Air, no water). Everything over them stays as it stands: the city's ground, one full cell or more over every roof "
       "(the tubes' cleared tops at -8 .. -12, the hall's at -8; the surface cell [-4, 0)).", font=F14, fill=MUTED)

# ---------------------------------------------------------------------------------------------- cross-sections
CY0 = 2080
d.text((40, CY0 - 36), "CROSS-SECTIONS: a tube at -36 (1 stud = 8 px), THE VAULT's half (4.5 px), THE SPIRAL's shaft north-south (3.2 px)", font=F18, fill=INK)
def sec(ox, oy, k):
    return lambda lat, y: (ox + lat * k, oy - y * k)
# A TUBE
k = 8
top = -35.6
f = sec(400, CY0 + 60 + 6 * k, k)
R = lambda a, b, fill, outline=None: rect(d, a, b, fill=fill, outline=outline)
base = -46
R(f(-44, base), f(44, 6), EARTH)
Fv, Cv = F(top), C(top, S["clear"])
for cx in range(-28, 28, 4):
    for cy in range(Fv, Cv, 4):
        R(f(cx, cy), f(cx + 4, cy + 4), AIR, (228, 228, 234))
R(f(-25, Fv), f(-20, top + S["clear"] + 0.2), CONC)
R(f(20, Fv), f(25, top + S["clear"] + 0.2), CONC)
R(f(-25.2, top + S["clear"]), f(25.2, top + S["clear"] + 3), ROOF)
R(f(-16, top - 2), f(16, top), DECK)
R(f(-20.2, Fv), f(-15.8, top + 0.4), (150, 146, 140))
R(f(15.8, Fv), f(20.2, top + 0.4), (150, 146, 140))
R(f(-20, top + 16.2), f(-19.6, top + 17.4), (236, 64, 170))
R(f(19.6, top + 16.2), f(20, top + 17.4), (255, 196, 70))
R(f(-11.5, top + 0.4), f(-4.5, top + 4.4), (60, 90, 200))
ell(d, f(-8.5, top + 6.1), f(-7.5, top + 7.1), fill=RED)
ell(d, f(-8.5, top + 11.9), f(-7.5, top + 12.9), outline=RED, width=2)
d.text(f(-6, top + 6.6), "the chase camera 6.6 over the road", font=F12, fill=RED, anchor="lm")
d.text(f(-6, top + 12.4), "12.4 at most (boosted, looking down)", font=F12, fill=RED, anchor="lm")
d.line([f(-44, -0.2), f(44, -0.2)], fill=(90, 120, 60), width=3)
d.text(f(0, 9), "A TUBE: 40 inside x 18 clear, walls 5, roof 3, walkways 4 (+0.4), light bands under the roof", font=F14, fill=INK, anchor="mm")
d.text(f(0, base - 2), "cleared cells %d .. %d (white, 4 x 4); over them a full cell [-12, -8), a full cell [-8, -4), the surface cell" % (Fv, Cv), font=F12, fill=MUTED, anchor="mm")
# THE VAULT (half; its centre at the left edge)
k2 = 4.5
g = sec(900, CY0 + 60 + 6 * k2, k2)
R(g(0, -46), g(112, 6), EARTH)
R(g(0, F(-35.6)), g(95, C(-35.6, S["hallClear"])), AIR)
R(g(90, F(-35.6)), g(95, -10.4), CONC)
R(g(0, -10.6), g(95.5, -7.6), ROOF)
R(g(0, -38.15), g(91, -35.75), (88, 92, 100))
R(g(0, -40), g(44.2, -35.2), (70, 72, 80))
R(g(0, -35.4), g(30, -10.4), HALL)
R(g(44, -37.6), g(72, -35.6), DECK)
R(g(55, -10.9), g(61, -11.5), (255, 236, 196))
d.line([g(0, -0.2), g(112, -0.2)], fill=(90, 120, 60), width=3)
d.text(g(56, 9), "THE VAULT (half): r 90, floor -36, ceiling -10.6", font=F14, fill=INK, anchor="mm")
d.text(g(15, -24), "drum", font=F12, fill=INK, anchor="mm")
d.text(g(58, -33), "ring", font=F12, fill=(240, 240, 240), anchor="mm")
d.text(g(58, -14), "a light", font=F12, fill=INK, anchor="mm")
d.text(g(56, -44), "cleared %d .. %d; a full cell [-8, -4) under the Strip's bed" % (F(-35.6), C(-35.6, S["hallClear"])), font=F12, fill=MUTED, anchor="mm")
# THE SPIRAL's shaft, north-south through its centre
k3 = 3.4
h3 = sec(1960, CY0 + 60 + 8 * k3, k3)
R(h3(-112, -46), h3(112, 8), EARTH)
R(h3(-97, -40), h3(97, 8), AIR)
R(h3(-97, -40), h3(-92, 4.0), CONC)
R(h3(92, -40), h3(97, -1.6), CONC)
R(h3(-52.2, -40), h3(52.2, 4.4), (180, 176, 168))
R(h3(52, -37.6), h3(92, -35.2), DECK)
R(h3(52, -1.6), h3(92, 0.8), (238, 150, 110))
R(h3(90, -1.6), h3(92, 4.0), (181, 181, 185))
R(h3(-92, -19.6), h3(-52, -17.2), DECK)
d.text(h3(72, 6), "the top: the gate's bridge (z -5,720)", font=F12, fill=INK, anchor="mb")
d.text(h3(72, -30), "the foot: the tube comes in", font=F12, fill=INK, anchor="mm")
d.text(h3(-72, -14), "half a turn up: -18", font=F12, fill=INK, anchor="mm")
d.text(h3(0, -18), "CORE r 52", font=F12, fill=INK, anchor="mm")
d.line([h3(-112, -0.2), h3(112, -0.2)], fill=(90, 120, 60), width=3)
d.text(h3(0, 13), "THE SPIRAL's shaft: the rim wall 92 .. 97 (top 4.0), the core, the ramp on the ground", font=F14, fill=INK, anchor="mm")
# a legend and the source line
ly = CY0 + 560
for i, (col, name) in enumerate(((CUT, "the open cutting"), (TUBE, "a tube (under the ground)"), (HALL, "THE VAULT"), (SHAFT, "THE SPIRAL"), ((238, 150, 110), "the east gate"),
                                 (EARTH, "the ground left as it stands"), (AIR, "cells the carve clears"), (RED, "the two T's; the building taken"))):
    x = 60 + i * 310
    d.rectangle([x, ly, x + 26, ly + 18], fill=col, outline=(120, 120, 120))
    d.text((x + 34, ly + 9), name, font=F14, fill=INK, anchor="lm")
d.text((40, H - 40), "Drawn by tools/t1_pilot.py from tools/t1_data/pilot.json (tools/t1_pilot_dump.luau: layouts/main_t1.lua) and fixes/dump_building_scale.json. "
       "Proof: tools/t1_world.luau (every mode in a fake world, the carve on a voxel model), t1_net.luau, t1_traffic.luau, t1_stage_check.luau.", font=F14, fill=MUTED)
out = WORK / "reports" / "T1_pilot.png"
img.save(out)
print("written", out, img.size)
