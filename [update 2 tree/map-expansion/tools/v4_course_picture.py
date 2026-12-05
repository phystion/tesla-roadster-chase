# tools/v4_course_picture.py (contract V4 section 5, 2026-11-27): THE COURSE PICTURE. LEFT today's course (SKYDIVE 3), RIGHT
# the new one (SKYDIVE 4), to the SAME scale: a SIDE view (heights every 1,000 studs and in the game's metres, 2.5 studs
# each; the cloud deck as a band; the sky and ground stages named; each section named in its kind's colour; ring sizes to
# scale across) and under it a TOP view of both (north up). Drawn from tools/v4_data/course.json (tools/v4_course_dump.luau:
# the staged Shared modules' own Skydive.rings()) and, when it exists, tools/v4_data/paths.json (tools/v4_skydive_sim.luau:
# the autopilots' real flights).
#   python -I tools/v4_course_picture.py      -> reports/V4_course.png
import json, math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
DATA = os.path.join(HERE, "v4_data")
OUT = os.path.join(MX, "reports", "V4_course.png")
J = json.load(open(os.path.join(DATA, "course.json")))
PATHS = None
if os.path.exists(os.path.join(DATA, "paths.json")):
    PATHS = json.load(open(os.path.join(DATA, "paths.json")))

FB, FR = "C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/arial.ttf"
def font(size, bold=True):
    return ImageFont.truetype(FB if bold else FR, size)

BG, PANEL, INK, MUTED, LINE, GRID = (17, 20, 25), (27, 31, 38), (236, 239, 243), (146, 153, 163), (64, 71, 81), (40, 45, 53)
SKY_TINT, DECK = (24, 36, 54), (214, 222, 232)
SEA, ROCK, ISLET = (22, 46, 70), (92, 84, 74), (214, 196, 140)
OLD_LINE, OLD_CANOPY = (95, 227, 255), (240, 200, 80)
WORDS = {"A": "WARM-UP", "B": "SLALOM", "C": "CHAIN", "D": "THE GAP", "E": "GATES", "F": "THE FORK", "G": "MOVERS", "H": "BREAKOUT", "I": "CANOPY"}
HINT = {"A": "big rings, nobody misses", "B": "hard left, hard right", "C": "hold still", "D": "flare + track across", "E": "track through sideways",
        "F": "easy line or hard line", "G": "time the moving rings", "H": "under the clouds", "I": "under the canopy"}

W, H = 2400, 3140
img = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(img)

old, new = J["old"], J["new"]
fwd, right = new["fwd"], new["right"]
apex = new["apex"]
def frame(p):
    # (f, r) of a world point in the course's frame (from the apex's flat point)
    dx, dz = p[0] - apex[0], p[2] - apex[2]
    return dx * fwd[0] + dz * fwd[2], dx * right[0] + dz * right[2]

def col(r, newCourse):
    if newCourse and r.get("color"):
        return tuple(r["color"])
    return OLD_CANOPY if r["kind"] == "canopy" else OLD_LINE

# ------------------------------------------------------------------------------------------------- the side view's scales
TOP_Y, BOT_Y = 10600, -150
SV_T, SV_B = 150, 2010
def sy(y):
    return SV_T + (TOP_Y - y) / (TOP_Y - BOT_Y) * (SV_B - SV_T)
rs = []
for course in (old, new):
    for r in course["rings"]:
        f, rr = frame(r["pos"])
        amp = r["move"]["amp"] if r.get("move") else 0
        rs += [rr - r["r"] - amp, rr + r["r"] + amp]
R0, R1 = min(rs) - 120, max(rs) + 120
PANELS = [(40, 1180), (1220, 2360)]
PLOT_W = 690  # the plot's width in each panel (the rest: the section names)
def sx(panel, rr):
    x0 = PANELS[panel][0] + 150
    return x0 + (rr - R0) / (R1 - R0) * PLOT_W
SCALE_X = PLOT_W / (R1 - R0)

def panel_box(i, y0, y1):
    x0, x1 = PANELS[i]
    d.rounded_rectangle([x0, y0, x1, y1], radius=18, fill=PANEL, outline=LINE, width=2)

panel_box(0, 40, SV_B + 30)
panel_box(1, 40, SV_B + 30)
d.text((PANELS[0][0] + 28, 52), "TODAY", font=font(54), fill=INK)
d.text((PANELS[1][0] + 28, 52), "NEW", font=font(54), fill=INK)
d.text((PANELS[0][0] + 250, 66), "%d rings  ·  need %d  ·  starts at 2,800" % (old["total"], old["need"]), font=font(32, False), fill=MUTED)
d.text((PANELS[1][0] + 180, 66), "%d rings  ·  need %d  ·  starts at 10,000" % (new["total"], new["need"]), font=font(32, False), fill=MUTED)

# the sky stage's tint over the deck (new panel only), the deck band, the stage names
x0n, x1n = sx(1, R0), sx(1, R1)
deck, band = new["deck"], new["band"]
d.rectangle([x0n, sy(TOP_Y - 120), x1n, sy(band[0])], fill=SKY_TINT)
d.rectangle([x0n, sy(band[0]), x1n, sy(band[1])], fill=(120, 128, 140))
d.rectangle([x0n, sy(deck + 60), x1n, sy(deck - 60)], fill=DECK)
d.text((x0n + 12, sy(deck) - 20), "CLOUD DECK  3,400", font=font(30), fill=(30, 34, 40))
def stage_names():
    d.text((x0n + 14, sy(10420) - 8), "SKY STAGE", font=font(36), fill=(150, 190, 235))
    d.text((x0n + 14, sy(10420) + 34), "sky, clouds and rings:", font=font(22, False), fill=(150, 170, 200))
    d.text((x0n + 14, sy(10420) + 60), "no ground in sight", font=font(22, False), fill=(150, 170, 200))
    d.text((x0n + 14, sy(band[1]) + 10), "GROUND STAGE", font=font(36), fill=(170, 205, 160))

# the height grid: every 1,000 studs, with metres
for i in (0, 1):
    for y in range(0, 10001, 1000):
        Y = sy(y)
        d.line([sx(i, R0), Y, sx(i, R1), Y], fill=GRID, width=2)
        lab = "{:,}".format(y)
        d.text((PANELS[i][0] + 20, Y - 22), lab, font=font(26), fill=MUTED)
        d.text((PANELS[i][0] + 20, Y + 2), "%s m" % "{:,}".format(int(y / 2.5)), font=font(20, False), fill=(110, 117, 127))
    # the sea and the islet's bull's-eye
    d.rectangle([sx(i, R0), sy(0), sx(i, R1), sy(BOT_Y)], fill=SEA)
stage_names()

# the canopy's floor: OpenMaxY (new) and the auto-open height
Y = sy(new["openMax"])
for k in range(int(sx(1, R0)), int(sx(1, R1)), 26):
    d.line([k, Y, k + 13, Y], fill=(240, 200, 80), width=2)
d.text((sx(1, R1) - 330, Y - 30), "the canopy opens under 1,400", font=font(22, False), fill=(240, 200, 80))

def ring_side(panel, r, newCourse, c):
    f, rr = frame(r["pos"])
    y = r["pos"][1]
    lk = r["look"]
    # the disc seen edge-on in the (r, y) plane: the in-plane direction across the way through
    ln = (lk[0] * right[0] + lk[2] * right[2], lk[1])  # the way through in (r, y)
    m = math.hypot(*ln)
    if m < 0.2:  # an upright ring facing along f: seen face-on, a full circle
        cx, cy = sx(panel, rr), sy(y)
        rx, ry = r["r"] * SCALE_X, r["r"] * (SV_B - SV_T) / (TOP_Y - BOT_Y)
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=c, width=4)
        return
    across = (-ln[1] / m, ln[0] / m)
    ax, ay = rr + across[0] * r["r"], y + across[1] * r["r"]
    bx, by = rr - across[0] * r["r"], y - across[1] * r["r"]
    wdt = 7 if newCourse else 6
    d.line([sx(panel, ax), sy(ay), sx(panel, bx), sy(by)], fill=c, width=wdt)
    if r.get("move"):
        mv = r["move"]
        a = (mv["axis"][0] * right[0] + mv["axis"][2] * right[2])
        span = mv["amp"] * max(abs(a), 0.35 if mv.get("circle") else abs(a))
        if mv.get("circle"):
            span = mv["amp"]
        X0, X1 = sx(panel, rr - span - r["r"]), sx(panel, rr + span + r["r"])
        Yc = sy(y) + 14
        d.line([X0, Yc, X1, Yc], fill=c, width=3)
        d.polygon([(X0, Yc), (X0 + 12, Yc - 7), (X0 + 12, Yc + 7)], fill=c)
        d.polygon([(X1, Yc), (X1 - 12, Yc - 7), (X1 - 12, Yc + 7)], fill=c)

# the autopilots' flights, if the sim has drawn them (thin, under the rings)
if PATHS:
    for key, panel, c in (("old_perfect", 0, (120, 126, 136)), ("perfect_hard", 1, (232, 40, 46)), ("perfect_easy", 1, (165, 172, 182))):
        pts = PATHS.get(key)
        if pts:
            xy = []
            for p in pts:
                f, rr = frame(p)
                xy.append((sx(panel, rr), sy(p[1])))
            d.line(xy, fill=c, width=2)
    lx0, ly = sx(1, R0) + 4, SV_B + 16
    d.line([lx0, ly, lx0 + 40, ly], fill=(165, 172, 182), width=3)
    d.text((lx0 + 48, ly - 12), "the perfect autopilot's flight", font=font(20, False), fill=MUTED)
    d.line([lx0 + 340, ly, lx0 + 380, ly], fill=(232, 40, 46), width=3)
    d.text((lx0 + 388, ly - 12), "on the hard line", font=font(20, False), fill=MUTED)

for r in old["rings"]:
    ring_side(0, r, False, col(r, False))
for r in new["rings"]:
    ring_side(1, r, True, col(r, True))

# the section names: a column at each panel's right, each at its section's mean height, pushed apart where they would meet
def section_labels(panel, course, newCourse):
    secs = {}
    for r in course["rings"]:
        s = r.get("section") or ("I" if r["kind"] == "canopy" else "L")
        secs.setdefault(s, []).append(r)
    rows = []
    for s, rr in secs.items():
        ys = [q["pos"][1] for q in rr]
        mid = (max(ys) + min(ys)) / 2
        c = col(rr[0], newCourse)
        if not newCourse:
            name, hint = ("CANOPY", "3 upright rings") if s == "I" else ("ONE LINE", "15 same rings, one spiral")
        else:
            name, hint = s + "  " + WORDS.get(s, s), HINT.get(s, "")
        rows.append([sy(mid) - 30, name, hint, c, sy(max(ys)), sy(min(ys)), s])
    rows.sort(key=lambda q: q[0])
    for k in range(1, len(rows)):
        if rows[k][0] < rows[k - 1][0] + 66:
            rows[k][0] = rows[k - 1][0] + 66
    for k in range(len(rows) - 2, -1, -1):
        if rows[k][0] > rows[k + 1][0] - 66:
            rows[k][0] = rows[k + 1][0] - 66
    xL = sx(panel, R1) + 16
    for yL, name, hint, c, ytop, ybot, s in rows:
        d.line([xL - 8, ytop, xL - 8, ybot], fill=c, width=5)
        d.line([xL - 8, (ytop + ybot) / 2, xL + 2, yL + 20], fill=c, width=2)
        d.text((xL + 6, yL), name, font=font(31), fill=c)
        d.text((xL + 6, yL + 36), hint, font=font(21, False), fill=MUTED)
        if newCourse and s == "F":
            d.text((xL + 6, yL + 60), "EASY", font=font(22), fill=tuple(J["new"]["rings"][24]["color"]))
            d.text((xL + 72, yL + 60), "or", font=font(22, False), fill=MUTED)
            d.text((xL + 102, yL + 60), "HARD", font=font(22), fill=tuple(J["new"]["rings"][25]["color"]))
section_labels(0, old, False)
section_labels(1, new, True)
d.text((sx(0, R0) + 10, sy(9000)), "nothing up here today", font=font(34, False), fill=(90, 97, 107))
for i in (0, 1):
    d.text((PANELS[i][0] + 28, 116), "side view, as you fall:  LEFT  <->  RIGHT", font=font(22, False), fill=MUTED)
    # where the dive starts
    ax_, ay_ = sx(i, 0), sy((old if i == 0 else new)["apex"][1])
    d.line([ax_ - 12, ay_ - 12, ax_ + 12, ay_ + 12], fill=INK, width=4)
    d.line([ax_ - 12, ay_ + 12, ax_ + 12, ay_ - 12], fill=INK, width=4)
    d.text((ax_ + 16, ay_ - 14), "start", font=font(22), fill=INK)

# --------------------------------------------------------------------------------------------------------- the top view
TV_T, TV_B = SV_B + 70, H - 40
X0w, X1w, Z0w, Z1w = 1700, 3950, 2880, 4880
TSCALE = min((PANELS[0][1] - PANELS[0][0] - 60) / (X1w - X0w), (TV_B - TV_T - 90) / (Z1w - Z0w))
def tx(panel, x):
    x0 = PANELS[panel][0] + 30
    return x0 + (x - X0w) * TSCALE
def tz(z):
    return TV_T + 70 + (z - Z0w) * TSCALE
MW, MH = int((X1w - X0w) * TSCALE), int((Z1w - Z0w) * TSCALE)
for i, course in ((0, old), (1, new)):
    panel_box(i, TV_T, TV_B)
    d.text((PANELS[i][0] + 28, TV_T + 14), "TOP VIEW", font=font(36), fill=INK)
    d.text((PANELS[i][0] + 230, TV_T + 22), "north up  ·  same scale", font=font(24, False), fill=MUTED)
    # the map drawn on its own sheet (so the rock is cut at its edges), then put in the panel
    sub = Image.new("RGB", (MW, MH), SEA)
    sd = ImageDraw.Draw(sub)
    def lx(x):
        return (x - X0w) * TSCALE
    def lz(z):
        return (z - Z0w) * TSCALE
    rk = course["rock"]
    sd.ellipse([lx(rk[0] - rk[2]), lz(rk[1] - rk[3]), lx(rk[0] + rk[2]), lz(rk[1] + rk[3])], fill=ROCK)
    sd.text((lx(rk[0]) - 90, lz(rk[1] - rk[3]) + 40), "CLOUD NINE", font=font(28), fill=(220, 210, 196))
    il = course["islet"]
    sd.ellipse([lx(il[0] - il[3]), lz(il[2] - il[3]), lx(il[0] + il[3]), lz(il[2] + il[3])], fill=ISLET)
    sd.text((lx(il[0]) - 34, lz(il[2] + il[3]) + 4), "ISLET", font=font(24), fill=ISLET)
    # the rings: the sky stage's thin and first, the ground stage's bold on top
    for passNo in (0, 1):
        for r in course["rings"]:
            sky = r.get("stage") == "sky"
            if (passNo == 0) != sky:
                continue
            c = col(r, i == 1)
            cx, cz = lx(r["pos"][0]), lz(r["pos"][2])
            rad = r["r"] * TSCALE
            lk = r["look"]
            if abs(lk[1]) > 0.95:
                sd.ellipse([cx - rad, cz - rad, cx + rad, cz + rad], outline=c, width=2 if sky else 6)
            else:
                h = math.hypot(lk[0], lk[2]) or 1
                ux, uz = -lk[2] / h, lk[0] / h
                sd.line([cx - ux * rad, cz - uz * rad, cx + ux * rad, cz + uz * rad], fill=c, width=3 if sky else 6)
            if r.get("move"):
                mv = r["move"]
                if mv.get("circle"):
                    rr = mv["amp"] * TSCALE
                    sd.ellipse([cx - rr, cz - rr, cx + rr, cz + rr], outline=c, width=1)
                else:
                    ex, ez = mv["axis"][0] * mv["amp"] * TSCALE, mv["axis"][2] * mv["amp"] * TSCALE
                    sd.line([cx - ex, cz - ez, cx + ex, cz + ez], fill=c, width=2)
    if PATHS:
        key = "old_perfect" if i == 0 else "perfect_easy"
        pts = PATHS.get(key)
        if pts:
            sd.line([(lx(p[0]), lz(p[2])) for p in pts], fill=(165, 172, 182), width=1)
    # the apex (where the dive starts)
    ax, az = lx(course["apex"][0]), lz(course["apex"][2])
    sd.line([ax - 14, az - 14, ax + 14, az + 14], fill=INK, width=4)
    sd.line([ax - 14, az + 14, ax + 14, az - 14], fill=INK, width=4)
    sd.text((ax - 190, az - 40), "start %s" % "{:,}".format(int(course["apex"][1])), font=font(24), fill=INK)
    # a scale bar: 500 studs
    bx0, bz = MW - 40 - 500 * TSCALE, MH - 30
    sd.line([bx0, bz, bx0 + 500 * TSCALE, bz], fill=INK, width=4)
    sd.text((bx0, bz - 34), "500 studs (200 m)", font=font(22, False), fill=INK)
    if i == 1:
        sd.text((14, 10), "thin = sky stage, far above      bold = ground stage", font=font(22, False), fill=(190, 198, 210))
    img.paste(sub, (int(tx(i, X0w)), int(tz(Z0w))))
img.save(OUT)
print("wrote", OUT, img.size)
