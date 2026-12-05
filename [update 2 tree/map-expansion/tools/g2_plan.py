# Contract G2: the plan picture (reports/G2_plan.png), drawn from the design's own data (tools/g2_data/design.json, written
# by g2_design.py --write) and the world (g2_world.py): the whole map with every place by kind (standing roads grey, ours in
# colour), then close-ups: a racetrack, the golf course, a jump pad's arc (elevation), an updraft (elevation), ROADSTER LABS.
#   python -I tools/g2_plan.py
import os, sys, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont
from g2_world import World, X0, Z0, STEP, NX, NZ

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
W = World()
D = json.load(open(os.path.join(HERE, "g2_data", "design.json")))
XW = json.load(open(os.path.join(HERE, "x_dump", "world.json")))


def font(n, bold=False):
    for f in (("arialbd.ttf" if bold else "arial.ttf"), "segoeui.ttf", "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(f, n)
        except Exception:
            pass
    return ImageFont.load_default()


KIND_COL = {"trial": (226, 74, 51), "golf": (46, 160, 67), "bowl": (52, 132, 214), "pad": (140, 82, 214), "updraft": (16, 168, 150),
            "orbs": (0, 170, 210), "campus": (0, 170, 210)}
LABS_COL = (0, 170, 210)
SEA = (196, 222, 240)
LAND = (226, 230, 214)
SNOW = (238, 240, 246)
ROAD = (150, 150, 150)
INK = (30, 32, 36)

IMG_W = 2600
img = Image.new("RGB", (IMG_W, 2560), (250, 250, 248))
d = ImageDraw.Draw(img)


def is_labs(p):
    return p["id"].startswith("LABS")


def rect(q0, q1, **kw):
    d.rectangle([min(q0[0], q1[0]), min(q0[1], q1[1]), max(q0[0], q1[0]), max(q0[1], q1[1])], **kw)


def col_of(p):
    return LABS_COL if is_labs(p) else KIND_COL.get(p["kind"], INK)


# ---------------------------------------------------------------------------------------------------------------------
# panel 1: the whole map
MAP = (40, 90, IMG_W - 40, 1290)
bx0, bz0, bx1, bz1 = -19200, -10300, 24200, 10700
S = (bx1 - bx0) / (MAP[2] - MAP[0])
mh = int((bz1 - bz0) / S)
MAP = (MAP[0], MAP[1], MAP[2], MAP[1] + mh)


def P1(x, z):
    return (MAP[0] + (x - bx0) / S, MAP[1] + (z - bz0) / S)


land = Image.new("RGB", (MAP[2] - MAP[0], mh), SEA)
lp = land.load()
for j in range(mh):
    z = bz0 + (j + 0.5) * S
    iz = int((z - Z0) / STEP)
    if iz < 0 or iz >= NZ:
        continue
    for i in range(MAP[2] - MAP[0]):
        x = bx0 + (i + 0.5) * S
        ix = int((x - X0) / STEP)
        if 0 <= ix < NX and W.land[iz, ix] < 0:
            lp[i, j] = SNOW if W.region[iz, ix] == 4 else LAND
img.paste(land, (MAP[0], MAP[1]))
nodes = XW["roads"]["nodes"]
for e in XW["roads"]["edges"]:
    a, b = nodes.get(e[0]), nodes.get(e[1])
    if a and b:
        d.line([P1(a[0], a[2]), P1(b[0], b[2])], fill=ROAD, width=max(1, int((e[3] or 30) / S) + 1))
for r, R in W.w["regions"].items():
    for ch in R["chains"]:
        pts = [P1(q[0], q[2]) for q in ch["pts"]]
        if len(pts) > 1:
            d.line(pts, fill=(176, 176, 176) if r != "sky" else (190, 160, 200), width=max(1, int(ch["width"] / S) + 1))
# the cities' names (where they are), the lands
for (nm, x, z) in (("NEON HARBOR", -13100, -1800), ("SUMMIT CITY", 17300, 200), ("HALO CITY", 10500, -4600), ("JACKPOT CITY", 500, -6300),
                   ("CORAL KEY", 7400, 6000), ("CLOUD NINE", 2000, 4100), ("DOWNTOWN", 1300, 400)):
    q = P1(x, z)
    d.text((q[0] - 40, q[1] - 8), nm, fill=(120, 120, 120), font=font(15, True))
# our places: footprints, markers, names
for p in D["places"]:
    c = col_of(p)
    for nm, poly in p["prints"]:
        if len(poly) >= 3:
            d.polygon([P1(q[0], q[1]) for q in poly], fill=c, outline=c)
row_marks = []
for p in D["places"]:
    if p["kind"] == "campus" or is_labs(p):
        continue  # (the labs: one star and its name, below)
    xs, zs = [], []
    for nm, poly in p["prints"]:
        for q in poly:
            xs.append(q[0])
            zs.append(q[1])
    if p["id"] == "TT_SKYCLIMB":
        rt = p["row"]["route"]
        d.line([P1(q[0], q[2]) for q in rt], fill=KIND_COL["trial"], width=4)
        xs, zs = [rt[-1][0]], [rt[-1][2]]
    if not xs:
        continue
    cx, cz = sum(xs) / len(xs), sum(zs) / len(zs)
    row_marks.append((p, cx, cz))
f_lab = font(14, True)
placed = []
for p, cx, cz in row_marks:
    q = P1(cx, cz)
    c = col_of(p)
    r = 9
    k = p["kind"]
    if k == "trial":
        d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=c, outline=INK, width=2)
    elif k in ("golf", "bowl"):
        d.rectangle([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=c, outline=INK, width=2)
    elif k == "pad":
        d.polygon([(q[0], q[1] - r - 2), (q[0] + r + 1, q[1] + r), (q[0] - r - 1, q[1] + r)], fill=c, outline=INK)
    elif k == "updraft":
        d.polygon([(q[0], q[1] - r - 2), (q[0] + r + 2, q[1]), (q[0], q[1] + r + 2), (q[0] - r - 2, q[1])], fill=c, outline=INK)
    else:
        d.regular_polygon((q[0], q[1], r + 2), 5, fill=c, outline=INK)
    # the label: try below, above, right, left; skip a spot already used
    label = p["name"]
    tw = d.textlength(label, font=f_lab)
    for (dx, dy) in ((-tw / 2, 12), (-tw / 2, -28), (14, -8), (-tw - 14, -8), (-tw / 2, 26), (-tw / 2, -42)):
        box = (q[0] + dx - 2, q[1] + dy - 1, q[0] + dx + tw + 2, q[1] + dy + 16)
        if all(box[2] < b[0] or box[0] > b[2] or box[3] < b[1] or box[1] > b[3] for b in placed):
            break
    placed.append(box)
    d.rectangle(box, fill=(255, 255, 255))
    d.text((q[0] + dx, q[1] + dy), label, fill=c if not is_labs(p) else (0, 120, 160), font=f_lab)
# LABS: one star with its name
labs = [p for p in D["places"] if p["kind"] == "campus"][0]
q = P1(labs["o"][0], labs["o"][2])
d.regular_polygon((q[0] - 18, q[1] + 6, 16), 5, fill=LABS_COL, outline=INK)
d.text((q[0] + 2, q[1] + 18), "ROADSTER LABS", fill=(0, 110, 150), font=font(17, True))
# scale bar, title, key
sb = 2000 / S
d.rectangle([MAP[0] + 20, MAP[3] - 34, MAP[0] + 20 + sb, MAP[3] - 26], fill=INK)
d.text((MAP[0] + 20, MAP[3] - 56), "2,000 studs", fill=INK, font=font(16, True))
d.text((40, 20), "G2: THINGS TO DO WITH THE CAR (files only, nothing built)  -  25 places on 5 lands, every one on a road that stands",
       fill=INK, font=font(30, True))
d.text((40, 58), "standing roads grey, ours in colour; footprints to scale, markers by kind (labels = the names shown in the game)", fill=(90, 90, 90), font=font(18))
kx = IMG_W - 760
ky = MAP[1] + 10
d.rectangle([kx - 10, ky - 6, kx + 720, ky + 150], fill=(255, 255, 255), outline=(200, 200, 200))
items = [("trial", "circle: racetracks (3 circuits) + SKY CLIMB (a sprint up the sky road)"), ("golf", "square: CAR GOLF (3 holes), ICE LANES (car bowling)"),
         ("pad", "triangle: jump pads (10): decks, the road's far side, darts targets"), ("updraft", "diamond: turbine updrafts (5): rise, glide through rings, land"),
         ("campus", "star: ROADSTER LABS: MAG ROLL, ZERO-G, RAIL CANNON, HOLO RUN")]
for i, (k, t) in enumerate(items):
    y = ky + 6 + i * 28
    c = KIND_COL["bowl"] if k == "golf" else col_of({"id": "LABS" if k == "campus" else "", "kind": k})
    d.rectangle([kx, y + 2, kx + 18, y + 20], fill=c, outline=INK)
    d.text((kx + 28, y), t, fill=INK, font=font(17))


# ---------------------------------------------------------------------------------------------------------------------
# close-up helpers
def frame_px(p, a, b, ox, oz, sc, rot):
    # a world point -> panel px through the place's own frame (a along the road -> right, b away -> up the page)
    return None


def panel(x0, y0, w, h, title, sub):
    d.rectangle([x0, y0, x0 + w, y0 + h], fill=(255, 255, 255), outline=(190, 190, 190), width=2)
    d.text((x0 + 14, y0 + 10), title, fill=INK, font=font(22, True))
    d.text((x0 + 14, y0 + 40), sub, fill=(90, 90, 90), font=font(15))


def top_view(p, x0, y0, w, h, margin=40, extra=None, scale_studs=100):
    # every part of the place drawn from above in its own frame (the road along the bottom), coloured by height
    O, u, n = p["o"], p["u"], p["n"]
    pts = []
    for r in p["parts"]:
        pts.append(r["p"])
    for ring in p["rings"]:
        pts.append(ring["c"])
    if extra:
        for e in extra:
            for r in e["parts"]:
                pts.append(r["p"])
    def ab(q):
        rx, rz = q[0] - O[0], q[2] - O[2]
        return rx * u[0] + rz * u[2], rx * n[0] + rz * n[2]
    A = [ab(q) for q in pts]
    amin, amax = min(a for a, b in A) - 30, max(a for a, b in A) + 30
    bmin, bmax = -40, max(b for a, b in A) + 30
    sc = min((w - 2 * margin) / (amax - amin), (h - 2 * margin - 60) / (bmax - bmin))
    def px(a, b):
        return (x0 + margin + (a - amin) * sc, y0 + h - margin - (b - bmin) * sc)
    # the road
    d.polygon([px(amin, 0), px(amax, 0), px(amax, -28), px(amin, -28)], fill=(170, 170, 170))
    d.text(px(amin + 6, -6), p["road"], fill=(80, 80, 80), font=font(13))
    hmax = max(1.0, max(r["p"][1] for r in p["parts"]) - O[1])
    def colour(hh, base):
        k = max(0.0, min(1.0, hh / max(hmax, 1.0)))
        return tuple(int(base[i] * (1 - 0.55 * k) + 255 * 0.0 * k) for i in range(3))
    allparts = list(p["parts"])
    if extra:
        for e in extra:
            allparts += e["parts"]
    for r in sorted(allparts, key=lambda r: r["p"][1]):
        if r.get("g") in ("Zones",):
            continue
        c = r["p"]
        x, y = r["x"], r["y"]
        bk = (x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0])
        sx, sy, sz = r["s"]
        corners = []
        if r["k"] == "W":
            # a wedge: its triangle faces (the thin edge at its front, -Z)
            for (i, j, kk) in ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), (1, 1, 1), (-1, 1, 1)):
                corners.append((c[0] + x[0] * i * sx / 2 + y[0] * j * sy / 2 + bk[0] * kk * sz / 2, c[2] + x[2] * i * sx / 2 + y[2] * j * sy / 2 + bk[2] * kk * sz / 2))
        else:
            for (i, kk) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                for j in (-1, 1):
                    corners.append((c[0] + x[0] * i * sx / 2 + y[0] * j * sy / 2 + bk[0] * kk * sz / 2, c[2] + x[2] * i * sx / 2 + y[2] * j * sy / 2 + bk[2] * kk * sz / 2))
        pa = [ab((q[0], 0, q[1])) for q in corners]
        # convex hull of the projected corners
        pa = sorted(set((round(a, 2), round(b, 2)) for a, b in pa))
        if len(pa) < 3:
            continue
        def cr(o, a1, b1):
            return (a1[0] - o[0]) * (b1[1] - o[1]) - (a1[1] - o[1]) * (b1[0] - o[0])
        lower, upper = [], []
        for q in pa:
            while len(lower) >= 2 and cr(lower[-2], lower[-1], q) <= 0:
                lower.pop()
            lower.append(q)
        for q in reversed(pa):
            while len(upper) >= 2 and cr(upper[-2], upper[-1], q) <= 0:
                upper.pop()
            upper.append(q)
        hull = lower[:-1] + upper[:-1]
        if len(hull) < 3:
            continue
        col = tuple(r["c"])
        hh = c[1] - O[1]
        shade = tuple(int(col[i] * 0.85 + 30 * (hh / hmax)) for i in range(3)) if hmax > 0 else col
        d.polygon([px(a, b) for a, b in hull], fill=tuple(max(0, min(255, v)) for v in shade), outline=(60, 60, 60))
    for ring in p["rings"]:
        a, b = ab(ring["c"])
        rr = ring["r"] * sc
        q = px(a, b)
        d.ellipse([q[0] - rr * 0.35, q[1] - rr * 0.35, q[0] + rr * 0.35, q[1] + rr * 0.35], outline=(255, 120, 0), width=3)
    # scale bar
    L = scale_studs * sc
    d.rectangle([x0 + 18, y0 + h - 22, x0 + 18 + L, y0 + h - 16], fill=INK)
    d.text((x0 + 24 + L, y0 + h - 30), "%d studs" % scale_studs, fill=INK, font=font(13))
    return px, ab


def by_id(pid):
    return [p for p in D["places"] if p["id"] == pid][0]


Y1 = MAP[3] + 30
PW, PH = 500, 590
xs = [40 + i * (PW + 20) for i in range(5)]

# 1 a racetrack: MUDLARK (figure eight, the bridge 12 up over the crossing)
p = by_id("TT_MUDLARK")
panel(xs[0], Y1, PW, PH, "RACETRACK: MUDLARK", "dirt figure eight, lap 1,233; the bridge climbs 12 over the crossing")
px, ab = top_view(p, xs[0], Y1 + 50, PW, PH - 60, scale_studs=100)
for cp in p["row"]["cps"]:
    a, b = ab(cp["box"]["p"])
    q = px(a, b)
    d.ellipse([q[0] - 6, q[1] - 6, q[0] + 6, q[1] + 6], fill=(255, 255, 255), outline=INK, width=2)
    d.text((q[0] + 8, q[1] - 8), cp["name"], fill=INK, font=font(13, True))

# 2 the golf course
p = by_id("GOLF_UPLAND")
panel(xs[1], Y1, PW, PH, "CAR GOLF: 3 HOLES", "push the 8-stud ball into the cup: THE DROP par 2, THE STEP par 3, THE HUMP par 3")
px, ab = top_view(p, xs[1], Y1 + 50, PW, PH - 60, scale_studs=100)
for k, hole in enumerate(p["row"]["holes"]):
    a, b = ab(hole["tee"])
    q = px(a, b)
    d.ellipse([q[0] - 7, q[1] - 7, q[0] + 7, q[1] + 7], fill=(255, 255, 255), outline=INK, width=2)
    a2, b2 = ab(hole["cup"]["c"])
    q2 = px(a2, b2)
    d.line([q, q2], fill=(200, 60, 60), width=2)
    d.text((q[0] + 9, q[1] - 6), "%d  par %d" % (k + 1, hole["par"]), fill=INK, font=font(14, True))

# 3 a jump pad's arc, in elevation: MESA HOP (and the profile of FARM DARTS under it)
panel(xs[2], Y1, PW, PH, "JUMP PAD: MESA HOP", "elevation along the launch: the plate's push, the marked arc, the mesa 22 up")
def elevation(pid, ex0, ey0, ew, eh, label):
    p = by_id(pid)
    row = p["row"]
    O, u, n = p["o"], p["u"], p["n"]
    look = row["launch"]["box"]["l"]
    sgn = 1 if (look[0] * n[0] + look[2] * n[2]) > 0 else -1
    def bb(q):
        rx, rz = q[0] - O[0], q[2] - O[2]
        return (rx * n[0] + rz * n[2]) * sgn
    parts = [r for r in p["parts"] if r.get("g") not in ("Zones", "Props", "Signs")]
    bmin = min(bb(r["p"]) - r["s"][2] for r in parts) - 10
    bmax = max(bb(r["p"]) + r["s"][2] for r in parts) + 10
    hmin = -6
    hmax = max(40.0, max(r["p"][1] + r["s"][1] / 2 for r in parts) - O[1] + 20)
    sc = min(ew / (bmax - bmin), eh / (hmax - hmin))
    def px(b, h):
        return (ex0 + (b - bmin) * sc, ey0 + eh - (h - hmin) * sc)
    d.line([px(bmin, -0.6), px(bmax, -0.6)], fill=(120, 140, 90), width=2)
    for r in parts:
        b = bb(r["p"])
        h = r["p"][1] - O[1]
        half_b = abs(r["s"][2] / 2 * (r["x"][0] * 0 + 1)) if r["n"] in ("LandDeck", "Lane", "RunUp", "FarPaving") else r["s"][2] / 2
        hh = r["s"][1] / 2
        if r["n"] in ("LandDeck", "Lane", "Apron", "RunUp", "TurnPad", "FarPaving") and r["k"] == "B":
            q0, q1 = px(b - r["s"][2] / 2, h - hh), px(b + r["s"][2] / 2, h + hh)
            d.rectangle([min(q0[0], q1[0]), min(q0[1], q1[1]), max(q0[0], q1[0]), max(q0[1], q1[1])], fill=tuple(r["c"]), outline=(60, 60, 60))
        elif r["n"] == "RampDown":
            run = r["s"][2]
            top = h + hh
            d.polygon([px(b - sgn * 0 - run / 2, top), px(b + run / 2, -0.6), px(b - run / 2, -0.6)] if sgn > 0 else
                      [px(b + run / 2, top), px(b - run / 2, -0.6), px(b + run / 2, -0.6)], fill=tuple(r["c"]), outline=(60, 60, 60))
    # the launch's own maths (g2_kit.sim_launch): the arc from the plate's middle for 35 / 60 / 150 studs/s entries
    sys.path.insert(0, HERE)
    from g2_kit import sim_launch, PUSH_END
    pc = bb(row["start"]["p"])
    Hland = row["land"]["box"]["p"][1] - 5 - O[1]
    for v_in, colr in ((35, (180, 180, 255)), (60, (140, 82, 214)), (150, (255, 150, 40))):
        pts = []
        x, y, vx, vy, t, tl = 0.0, 0.0, v_in, 0.0, 0.0, 0.0
        T, V, U = row["T"], row["V"], row["U"]
        while t < 6:
            dt = 1 / 120
            if tl < T:
                left = max(T - tl, dt)
                ax = (V - vx) / left
                ay = (U - vy) / left + 90
                m = math.hypot(ax, ay)
                if m > 420:
                    ax, ay = ax * 420 / m, ay * 420 / m
                ay -= 90
                tl += dt
            else:
                ax, ay = 0.0, -90.0
            vx += ax * dt
            vy += ay * dt
            x += vx * dt
            y += vy * dt
            t += dt
            pts.append(px(pc + x, 1.85 + y))
            if vy < 0 and y <= Hland:
                break
        d.line(pts, fill=colr, width=3)
    q = px(pc, 0)
    d.ellipse([q[0] - 6, q[1] - 6, q[0] + 6, q[1] + 6], fill=(255, 90, 160), outline=INK)
    d.text((ex0 + 6, ey0 + 4), label, fill=INK, font=font(14, True))
    d.text((ex0 + 6, ey0 + 22), "V %d along, U %.0f up for %.2f s; apex %.0f; lands at <= 54 down" % (row["V"], row["U"], row["T"], max(1, row["U"] ** 2 / 180 + row["T"] * row["U"] / 2)), fill=(70, 70, 70), font=font(13))
    d.text((ex0 + 6, ey0 + 40), "entries 35 / 60 / 150 studs/s (light / purple / orange)", fill=(70, 70, 70), font=font(13))
    L = 50 * sc
    d.rectangle([ex0 + 6, ey0 + eh + 8, ex0 + 6 + L, ey0 + eh + 13], fill=INK)
    d.text((ex0 + 12 + L, ey0 + eh + 2), "50 studs", fill=INK, font=font(12))
elevation("PAD_MESA", xs[2] + 14, Y1 + 70, PW - 28, 230, "MESA HOP (desert, OrchardRoad)")
elevation("PAD_FARMDARTS", xs[2] + 14, Y1 + 350, PW - 28, 180, "FARM DARTS: the bull where a hard brake stops")

# 4 an updraft, in elevation
p = by_id("UP_DUSTDEVIL")
panel(xs[3], Y1, PW, PH, "UPDRAFT: DUST DEVIL", "the turbine's column lifts the car 110 (4.3 s), BOOST out, glide through 4 rings")
row = p["row"]
O, u, n = p["o"], p["u"], p["n"]
g = row["glide"]
gd = (u[0] * g[0] + n[0] * g[1], u[2] * g[0] + n[2] * g[1])
fc = row["fan"]["c"]
def gb(q):
    return (q[0] - fc[0]) * gd[0] + (q[2] - fc[2]) * gd[1]
ex0, ey0, ew, eh = xs[3] + 20, Y1 + 80, PW - 40, PH - 130
smin, smax = -80, 820
hmin, hmax = -15, 150
sc = min(ew / (smax - smin), eh / (hmax - hmin))
def epx(s, h):
    return (ex0 + (s - smin) * sc, ey0 + eh - (h - hmin) * sc)
d.line([epx(smin, -0.6), epx(smax, -0.6)], fill=(120, 140, 90), width=2)
rect(epx(-26, -10), epx(26, -0.6), fill=(60, 64, 70))
d.text(epx(-60, -12), "fan pit + grille", fill=INK, font=font(12))
top = row["top"] - fc[1]
rect(epx(-29, 0), epx(29, top), outline=(16, 168, 150), width=2)
for k in range(6):
    yy = top * (k + 0.5) / 6
    d.line([epx(-12, yy), epx(0, yy + 6), epx(12, yy)], fill=(16, 168, 150), width=2)
for rg in row["rings"]:
    s = gb(rg["c"])
    h = rg["c"][1] - fc[1]
    rr = rg["r"]
    if abs(rg["l"][1]) > 0.9:
        d.line([epx(s - rr, h), epx(s + rr, h)], fill=(255, 140, 0), width=4)
    else:
        d.line([epx(s, h - rr), epx(s, h + rr)], fill=(255, 140, 0), width=4)
# the glide path (the design's own: BOOST out level, 0.3 g + Lift 20 air)
x, y, vx, vy, bl = 0.0, top - 2, 0.0, 0.0, 3.0
pts = []
while y > 1.85 and x < 900:
    dt = 1 / 60
    if bl > 0 and vx < 162:
        vx = min(162, vx + 70 * dt)
        bl -= dt
    vy -= 7 * dt
    x += vx * dt
    y += vy * dt
    pts.append(epx(x, y))
d.line(pts, fill=(140, 82, 214), width=3)
ls = gb(row["land"]["box"]["p"])
rect(epx(ls - 75, -0.6), epx(ls + 75, 0.6), fill=(200, 200, 200), outline=INK)
d.text(epx(ls - 60, -8), "landing deck", fill=INK, font=font(12))
d.text((ex0, ey0 - 18), "rings: 1 level at the top (the marked height), 2..5 on the boosted glide", fill=(70, 70, 70), font=font(13))
L = 100 * sc
d.rectangle([ex0, ey0 + eh + 14, ex0 + L, ey0 + eh + 19], fill=INK)
d.text((ex0 + L + 6, ey0 + eh + 8), "100 studs", fill=INK, font=font(12))

# 5 ROADSTER LABS
p = by_id("LABS")
panel(xs[4], Y1, PW, PH, "ROADSTER LABS", "south of Halo City off LighthouseRoad: four machines")
extra = [by_id("LABS_MAGROLL"), by_id("LABS_ZEROG"), by_id("LABS_CANNON"), by_id("LABS_HOLO")]
px, ab = top_view(p, xs[4], Y1 + 50, PW, PH - 60, margin=30, extra=extra, scale_studs=200)
for e, txt in zip(extra, ("MAG ROLL", "ZERO-G", "RAIL CANNON", "HOLO RUN")):
    xs_ = [ab(r["p"]) for r in e["parts"]]
    a = sum(q[0] for q in xs_) / len(xs_)
    b = sum(q[1] for q in xs_) / len(xs_)
    q = px(a, b)
    tw = d.textlength(txt, font=font(15, True))
    d.rectangle([q[0] - tw / 2 - 3, q[1] - 10, q[0] + tw / 2 + 3, q[1] + 9], fill=(255, 255, 255))
    d.text((q[0] - tw / 2, q[1] - 9), txt, fill=(0, 110, 150), font=font(15, True))

# the notes line under the panels
yb = Y1 + PH + 24
d.text((40, yb), "Built on what the game has: RaceReferee + RaceBoard (time trials), RaceFeatureController (boost pads, FLOAT air, a new LAUNCH beside them), "
                 "the loop guide (MAG ROLL), StuntRing rings, SpinController (the fans), the city kit (pit garages, clubhouse, LABS HQ).",
       fill=(70, 70, 70), font=font(16))
d.text((40, yb + 26), "Every launch flown at 35 / 60 / 100 / 150 studs/s (tools/g2_reach.py, world_reach's rules): lands on its target with room to stop, "
                      "nothing in the way, at most 54 studs/s down.  Pay: proposals only (reports/G2.md section 4).", fill=(70, 70, 70), font=font(16))
img = img.crop((0, 0, IMG_W, yb + 70))
out = os.path.join(MX, "reports", "G2_plan.png")
img.save(out)
print("saved", out, img.size)
