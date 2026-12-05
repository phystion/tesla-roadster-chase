# fixes/stage_skydive3/checks/v3_storyboard.py (contract V3 "F", 2026-11-26): THE SKYDIVE INTRO's storyboard, drawn from
# checks/v3_frames.json (written by v3_intro_check.luau from the staged Shared/SkydiveIntro). One panel per shot of cut "full"
# (and THE HOLD): the shot's job and length, a mock of the frame (boxes seen through the film's own lens: the car, the copy,
# the vest, the castle, the runway, the rock, the islet, the rings), the camera's place as a top or side sketch with the map's
# real coordinates; under them the four cuts on one time line.
#   python -I v3_storyboard.py      -> [update 2 tree]/map-expansion/reports/V3_storyboard.png
import json, math, os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
J = json.load(open(os.path.join(HERE, "v3_frames.json")))
OUT = os.path.join(MX, "reports", "V3_storyboard.png")

FONT_B = "C:/Windows/Fonts/arialbd.ttf"
FONT_R = "C:/Windows/Fonts/arial.ttf"
def font(size, bold=True):
    return ImageFont.truetype(FONT_B if bold else FONT_R, size)

BG, PANEL, INK, MUTED, CYAN, RED, LINE = (20, 23, 27), (30, 34, 41), (232, 235, 239), (150, 157, 166), (95, 227, 255), (224, 64, 60), (58, 64, 73)

# --- little vector maths -------------------------------------------------------------------------------------------------
def add(a, b): return [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
def sub(a, b): return [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
def mul(a, k): return [a[0] * k, a[1] * k, a[2] * k]
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
def norm(a):
    m = math.sqrt(dot(a, a)) or 1
    return [a[0] / m, a[1] / m, a[2] / m]
class CF:
    def __init__(self, c):
        self.p = c[0:3]
        r = c[3:12]
        self.R = [[r[0], r[1], r[2]], [r[3], r[4], r[5]], [r[6], r[7], r[8]]]
    def vec(self, v):
        R = self.R
        return [R[0][0] * v[0] + R[0][1] * v[1] + R[0][2] * v[2], R[1][0] * v[0] + R[1][1] * v[1] + R[1][2] * v[2], R[2][0] * v[0] + R[2][1] * v[1] + R[2][2] * v[2]]
    def point(self, v):
        return add(self.p, self.vec(v))
    def col(self, i):
        return [self.R[0][i], self.R[1][i], self.R[2][i]]

# --- the mock frame: boxes and polygons through the film's lens ------------------------------------------------------------
class Lens:
    def __init__(self, cam, fov, w, h):
        self.c = CF(cam)
        self.pos = self.c.p
        self.right, self.up, self.back = self.c.col(0), self.c.col(1), self.c.col(2)
        self.tan = math.tan(math.radians(fov) / 2)
        self.w, self.h = w, h
    def cam(self, p):
        d = sub(p, self.pos)
        return [dot(d, self.right), dot(d, self.up), -dot(d, self.back)]
    def screen(self, q):
        x = self.w / 2 + q[0] / (q[2] * self.tan * self.w / self.h) * self.w / 2
        y = self.h / 2 - q[1] / (q[2] * self.tan) * self.h / 2
        return (x, y)

NEAR = 0.15
def clip_near(poly):
    out = []
    n = len(poly)
    for i in range(n):
        a, b = poly[i], poly[(i + 1) % n]
        ain, bin_ = a[2] >= NEAR, b[2] >= NEAR
        if ain:
            out.append(a)
        if ain != bin_:
            t = (NEAR - a[2]) / (b[2] - a[2])
            out.append([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, NEAR])
    return out

LIGHT = norm([0.4, 0.85, 0.3])
def shade(col, nrm):
    k = 0.55 + 0.45 * max(0, dot(nrm, LIGHT))
    return tuple(min(255, int(c * k)) for c in col)

def box_faces(cf, size, col, faces, offset=(0, 0, 0)):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    corners = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                corners[(sx, sy, sz)] = cf.point([offset[0] + sx * hx, offset[1] + sy * hy, offset[2] + sz * hz])
    quads = [((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1), [1, 0, 0]), ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1), [-1, 0, 0]),
             ((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1), [0, 1, 0]), ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1), [0, -1, 0]),
             ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1), [0, 0, 1]), ((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1), [0, 0, -1])]
    for q in quads:
        pts = [corners[q[i]] for i in range(4)]
        n = norm(cf.vec(q[4]))
        faces.append((pts, n, col))

def poly_face(pts, col, faces, n=None):
    if n is None:
        n = norm(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
    faces.append((pts, n, col))

def draw_faces(img, lens, faces):
    d = ImageDraw.Draw(img)
    items = []
    for pts, n, col in faces:
        # back faces off (but flat discs, marked n = None-ish, are drawn both sides)
        centre = [sum(p[i] for p in pts) / len(pts) for i in range(3)]
        if dot(n, sub(lens.pos, centre)) < 0 and col != "two":
            pass
        q = [lens.cam(p) for p in pts]
        q = clip_near(q)
        if len(q) < 3:
            continue
        depth = sum(v[2] for v in q) / len(q)
        facing = dot(n, sub(lens.pos, centre)) >= 0
        if not facing:
            continue
        items.append((depth, [lens.screen(v) for v in q], shade(col, n)))
    items.sort(key=lambda x: -x[0])
    for _, s, col in items:
        d.polygon(s, fill=col)

def disc(centre, rx, rz, y, col, faces, segs=56, up=True):
    pts = []
    for i in range(segs):
        a = (i / segs) * 2 * math.pi * (1 if up else -1)
        pts.append([centre[0] + rx * math.cos(a), y, centre[2] + rz * math.sin(a)])
    if up:
        pts.reverse()
    poly_face(pts, col, faces, [0, 1, 0] if up else [0, -1, 0])

def ring(lens, img, centre, face, radius, col):
    # an upright or flat ring: its axis `face`
    f = norm(face)
    a = norm(cross(f, [0, 1, 0])) if abs(f[1]) < 0.9 else [1, 0, 0]
    b = cross(f, a)
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(33):
        t = i / 32 * 2 * math.pi
        p = add(centre, add(mul(a, radius * math.cos(t)), mul(b, radius * math.sin(t))))
        q = lens.cam(p)
        if q[2] < NEAR:
            pts = []
            break
        pts.append(lens.screen(q))
    if len(pts) > 2:
        d.line(pts, fill=col, width=3)

def sky_and_sea(img, lens):
    w, h = img.size
    d = ImageDraw.Draw(img)
    # the horizon: far along the lens's flat way at its own height
    flat = norm([-lens.back[0], 0, -lens.back[2]])
    far = add(lens.pos, mul(flat, 1e6))
    q = lens.cam(far)
    hy = lens.screen(q)[1] if q[2] > 0 else (h * 2 if lens.back[1] > 0 else -h)
    hy = max(-5, min(h + 5, hy))
    for y in range(h):
        if y < hy:
            k = y / max(1, hy)
            col = (int(120 + 60 * k), int(170 + 40 * k), int(225 + 15 * k))
        else:
            k = (y - hy) / max(1, h - hy)
            col = (int(40 + 20 * (1 - k)), int(98 + 30 * (1 - k)), int(140 + 30 * (1 - k)))
        d.line([(0, y), (w, y)], fill=col)

def car_boxes(cf, faces, paint=(210, 214, 220)):
    c = CF(cf)
    box_faces(c, [7.4, 1.6, 15.6], paint, faces, (0, 1.2, 0))           # the body
    box_faces(c, [5.6, 0.45, 4.4], paint, faces, (0, 2.15, -5.8))       # the bonnet
    box_faces(c, [5.0, 1.5, 7.4], (40, 46, 56), faces, (0, 2.75, 0.3))   # the cabin (glass)
    box_faces(c, [6.6, 0.8, 3.6], paint, faces, (0, 2.4, 6.0))          # the deck
    for x in (-3.2, 3.2):
        for z in (-4.8, 5.0):
            box_faces(c, [0.9, 2.6, 2.6], (24, 24, 26), faces, (x, 1.3, z))

def castle_boxes(k, faces):
    base = 420.4 - 2.5
    h = 18.42 * k
    w = 1 + 0.3 * (1 - k) if k < 1 else 1 - 0.3 * (k - 1)
    cz = 5380.6
    c = CF([2000, base, cz, 1, 0, 0, 0, 1, 0, 0, 0, 1])
    box_faces(c, [26.64 * w, h * 0.55, 30 * w], (232, 196, 60), faces, (0, h * 0.275, 4))      # the castle (yellow)
    box_faces(c, [26.64 * w, h * 0.12, 30 * w], (205, 60, 52), faces, (0, h * 0.61, 4))       # its red rim
    for x in (-11.5, 11.5):
        for z in (-8, 17):
            box_faces(c, [2.2, h, 2.2], (70, 160, 80), faces, (x * w, h / 2, z))               # green pillars
    box_faces(c, [22 * w, 4.06 * k, 7.0], (60, 110, 220), faces, (-2 * w, 2.03 * k, -15.5))   # the blue mat

def runway(faces):
    c = CF([2000, 419.4, 5250, 1, 0, 0, 0, 1, 0, 0, 0, 1])
    box_faces(c, [30, 2, 300], (68, 70, 76), faces)
    for x in (-14.3, 14.3):
        box_faces(c, [1.2, 0.6, 300], (200, 200, 200), faces, (x, 1.3, 0))

def rock(faces):
    disc([2000, 0, 4700], 620, 500, 420.0, (176, 160, 128), faces)
    # its city: a few blocks
    for (x, z, s, hh) in ((1900, 4600, 60, 40), (2100, 4560, 50, 55), (1960, 4820, 70, 30), (2150, 4800, 45, 70), (1850, 4740, 40, 45)):
        box_faces(CF([x, 420 + hh / 2, z, 1, 0, 0, 0, 1, 0, 0, 0, 1]), [s, hh, s], (200, 196, 186), faces)

def islet(faces):
    disc([2260, 0, 3300], 110, 110, 0.4, (220, 200, 150), faces)
    disc([2260, 0, 3300], 38, 38, 0.45, (236, 236, 236), faces)
    disc([2260, 0, 3300], 10, 10, 0.5, (224, 64, 60), faces)

def body_boxes(parts, faces, vest, vest_on):
    cols = {"Head": (226, 190, 160), "UpperTorso": (70, 110, 190), "LowerTorso": (60, 64, 90)}
    for p in parts:
        c = CF(p["cf"])
        col = cols.get(p["name"], (70, 110, 190) if "Arm" in p["name"] else ((226, 190, 160) if "Hand" in p["name"] else (50, 56, 80)))
        box_faces(c, p["size"], col, faces)
    if vest:
        v = CF(vest)
        box_faces(v, [2.16, 2.1, 1.22], (214, 52, 48), faces, (0, -0.2, 0))
        box_faces(v, [2.2, 0.5, 1.28], (20, 20, 22), faces, (0, -0.85, 0))   # the strap

def render_frame(panel, w, h, rings):
    img = Image.new("RGB", (w, h))
    lens = Lens(panel["cam"], panel["fov"], w, h)
    sky_and_sea(img, lens)
    faces = []
    rock(faces)
    islet(faces)
    runway(faces)
    castle_boxes(panel["k"], faces)
    # the kiosk at the lifejacket's set (JETT's: x 2058 .. 2082, z 4673 .. 4707)
    box_faces(CF([2070, 426.4, 4690, 1, 0, 0, 0, 1, 0, 0, 0, 1]), [24, 12, 34], (212, 202, 182), faces)
    car_boxes(panel["car"], faces)
    if panel.get("parts"):
        body_boxes(panel["parts"], faces, panel.get("vest"), panel.get("vestOn"))
    draw_faces(img, lens, faces)
    for r in rings:
        ring(lens, img, r[0:3], [0, 1, 0] if r[1] > 400 else [1, 0, 0.5], r[3], CYAN)
    d = ImageDraw.Draw(img)
    # the film's bars (2.39:1 on the 16:9 master)
    bar = int(h * 0.128)
    d.rectangle([0, 0, w, bar], fill=(0, 0, 0))
    d.rectangle([0, h - bar, w, h], fill=(0, 0, 0))
    return img

# --- the sketches: the camera's place with the real coordinates ---------------------------------------------------------------
def sketch(panel, w, h):
    img = Image.new("RGB", (w, h), (24, 27, 33))
    d = ImageDraw.Draw(img)
    cam = CF(panel["cam"])
    car = CF(panel["car"])
    look = mul(cam.col(2), -1)
    cp, kp = cam.p, car.point([0, 1.4, 0])
    side = panel["id"] in ("C", "D1", "D2", "Hold")
    f = font(17, False)
    if not side:
        # top view, north up (-z up), round the camera and the subject
        cx, cz = (cp[0] + kp[0]) / 2, (cp[2] + kp[2]) / 2
        span = max(abs(cp[0] - kp[0]), abs(cp[2] - kp[2]), 12) * 2.6
        if panel["id"] == "B":
            span = 90
        s = (min(w, h) - 30) / span
        def P(x, z):
            return (w / 2 + (x - cx) * s, h / 2 + (z - cz) * s)
        # the runway, the castle (B) / the kiosk (A)
        if panel["id"] == "B":
            d.rectangle([P(1985, 5100), P(2015, 5400)], outline=(90, 94, 102), width=2)
        else:
            d.rectangle([P(2058, 4673), P(2082, 4707)], outline=(120, 116, 104), width=2)
        # the car's outline
        corners = [car.point([sx * 3.8, 0, sz * 8]) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        d.polygon([P(c[0], c[2]) for c in corners], outline=(210, 214, 220), width=3)
        nose = car.point([0, 0, -8])
        d.ellipse([P(nose[0], nose[2])[0] - 4, P(nose[0], nose[2])[1] - 4, P(nose[0], nose[2])[0] + 4, P(nose[0], nose[2])[1] + 4], fill=(210, 214, 220))
        if panel.get("parts"):
            for p in panel["parts"]:
                if p["name"] == "UpperTorso":
                    c = p["cf"]
                    q = P(c[0], c[2])
                    d.ellipse([q[0] - 9, q[1] - 9, q[0] + 9, q[1] + 9], fill=(70, 110, 190))
            if panel.get("vest"):
                v = panel["vest"]
                q = P(v[0], v[2])
                d.rectangle([q[0] - 6, q[1] - 6, q[0] + 6, q[1] + 6], fill=RED)
        # the camera and its view
        q = P(cp[0], cp[2])
        fl = norm([look[0], 0, look[2]])
        half = math.radians(panel["fov"]) * 0.9
        for sgn in (-1, 1):
            a = math.atan2(fl[2], fl[0]) + sgn * half
            d.line([q, (q[0] + math.cos(a) * 60, q[1] + math.sin(a) * 60)], fill=CYAN, width=2)
        d.ellipse([q[0] - 8, q[1] - 8, q[0] + 8, q[1] + 8], fill=CYAN)
        d.text((8, h - 22), "TOP  N up", font=f, fill=MUTED)
    else:
        # side view along the hold's way: across = flat distance, up = height (the sea at the bottom)
        horiz = norm([kp[0] - cp[0], 0, kp[2] - cp[2]]) if panel["id"] != "C" else [-1, 0, 0]
        if panel["id"] == "C":
            # C: seen from the south: x across (west left), y up, the runway's end, the castle
            def P(x, y):
                return (w / 2 + (x - 2020) * 0.55, h - 30 - (y - 415) * 0.55)
            d.rectangle([P(1985, 421.4), P(2015, 419.4)], fill=(90, 94, 102))
            hgt = 18.42 * panel["k"]
            d.rectangle([P(1986.7, 417.9 + hgt), P(2013.3, 417.9)], outline=(232, 196, 60), width=3)
            d.line([P(2000, kp[1] + 2), P(2000, kp[1] - 2)], fill=(210, 214, 220), width=8)
            q = P(cp[0], cp[1])
            d.ellipse([q[0] - 8, q[1] - 8, q[0] + 8, q[1] + 8], fill=CYAN)
            d.line([q, P(2000, 424)], fill=CYAN, width=2)
            d.text((8, h - 22), "FROM THE SOUTH", font=f, fill=MUTED)
        else:
            top = 3000.0
            s = (h - 50) / top
            def P(u, y):
                return (40 + u * s * 0.55, h - 25 - y * s)
            d.line([P(0, 0), P(w / s / 0.55, 0)], fill=(60, 110, 170), width=3)
            # the rock (from the bouncer 0 to 1,000 along) and the apex (1,600 along)
            d.rectangle([P(0, 420), P(1250, 160)], outline=(176, 160, 128), width=2)
            apex_u = 1602
            d.text(P(apex_u - 160, 2860), "APEX 2,800", font=f, fill=INK)
            # the car and the lens by their distance from the runway's bouncer along the hold's way
            F = norm([0.41, 0, -0.912])
            o = [2000, 0, 5365]
            uk = dot(sub(kp, o), F)
            uc = dot(sub(cp, o), F)
            qk, qc = P(uk, kp[1]), P(uc, cp[1])
            d.rectangle([qk[0] - 7, qk[1] - 4, qk[0] + 7, qk[1] + 4], fill=(210, 214, 220))
            d.ellipse([qc[0] - 7, qc[1] - 7, qc[0] + 7, qc[1] + 7], fill=CYAN)
            d.line([qc, qk], fill=CYAN, width=2)
            d.text((8, h - 22), "SIDE  along the dive's way", font=f, fill=MUTED)
    return img

# --- the sheet ---------------------------------------------------------------------------------------------------------------
PW, PH, M = 900, 560, 22
FW, FH = 600, 338
COLS = 3
panels = J["panels"]
full = J["frames"]["full"]["shots"]
LEN = {s["id"]: s["len"] for s in full}
JOB = {s["id"]: s["job"] for s in full}
JOB["Hold"] = "THE HOLD: hanging on its jets, SKY DIVE"
rows = math.ceil(len(panels) / COLS)
TL = 330
W = COLS * PW + (COLS + 1) * M
H = 120 + rows * PH + (rows + 1) * M + TL
sheet = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(sheet)
d.text((M, 26), "SKY DIVE INTRO", font=font(54), fill=INK)
d.text((M + 520, 40), "cut FULL  -  17.0 s to THE HOLD  -  GEARED UP > RUN > BOUNCED > UP THERE > (press) OUT", font=font(28, False), fill=MUTED)
for i, p in enumerate(panels):
    r, c = divmod(i, COLS)
    x0, y0 = M + c * (PW + M), 120 + M + r * (PH + M)
    d.rectangle([x0, y0, x0 + PW, y0 + PH], fill=PANEL)
    pid = p["id"]
    words = JOB[pid].split(": ")
    head = pid + ("  " + ("%.1f s" % LEN[pid]) if pid in LEN else "  loops")
    d.text((x0 + 18, y0 + 12), head, font=font(40), fill=CYAN if pid != "Hold" else RED)
    d.text((x0 + 18, y0 + 62), words[0], font=font(30), fill=INK)
    if len(words) > 1:
        d.text((x0 + 18, y0 + 98), words[1], font=font(24, False), fill=MUTED)
    frame = render_frame(p, FW, FH, J["rings"])
    sheet.paste(frame, (x0 + 18, y0 + 140))
    sk = sketch(p, PW - FW - 54, FH)
    sheet.paste(sk, (x0 + FW + 36, y0 + 140))
    cam = p["cam"]
    d.text((x0 + 18, y0 + 140 + FH + 12), "lens (%d, %d, %d)  %d deg" % (cam[0], cam[1], cam[2], p["fov"]), font=font(22, False), fill=MUTED)
    car = p["car"]
    d.text((x0 + 18, y0 + 140 + FH + 42), "car (%d, %d, %d)" % (car[0], car[1], car[2]), font=font(22, False), fill=MUTED)
    if pid == "Hold":
        # the button as it stands: one big pill low in the middle, its glyph beside it
        bx, by = x0 + 18 + FW // 2, y0 + 140 + FH - int(FH * 0.128) - 12
        d.rounded_rectangle([bx - 120, by - 46, bx + 120, by], radius=23, fill=(230, 233, 237), outline=(176, 183, 194), width=3)
        d.rounded_rectangle([bx - 108, by - 36, bx - 56, by - 10], radius=5, fill=(38, 43, 50))
        d.text((bx - 102, by - 32), "SPACE", font=font(13), fill=INK)
        d.text((bx - 44, by - 38), "SKY DIVE", font=font(24), fill=(20, 23, 27))

# the time line: the four cuts
ty = 120 + M + rows * (PH + M) + 10
d.text((M, ty), "THE FOUR CUTS", font=font(34), fill=INK)
scale = (W - 2 * M - 260) / 17.5
COLS_SHOT = {"A": (70, 110, 190), "B": (88, 150, 96), "C": (232, 180, 60), "D": (95, 200, 240)}
cuts = [("FULL", "full"), ("RUN", "run"), ("BOUNCE", "bounce"), ("JETS", "jets")]
for k, (name, key) in enumerate(cuts):
    yy = ty + 60 + k * 58
    d.text((M, yy + 6), name, font=font(28), fill=INK)
    x = M + 220
    for s in J["frames"][key]["shots"]:
        x1 = x + s["len"] * scale
        col = COLS_SHOT[s["id"][0]]
        d.rectangle([x, yy, x1 - 3, yy + 44], fill=col)
        d.text((x + 6, yy + 9), s["id"], font=font(22), fill=(16, 18, 22))
        x = x1
    d.rounded_rectangle([x + 4, yy + 4, x + 126, yy + 40], radius=18, fill=(230, 233, 237))
    d.text((x + 16, yy + 10), "SKY DIVE", font=font(18), fill=(20, 23, 27))
    tot = sum(s["len"] for s in J["frames"][key]["shots"])
    d.text((x + 136, yy + 9), "%.1f s" % tot, font=font(24, False), fill=MUTED)
for sec in range(0, 18):
    xx = M + 220 + sec * scale
    d.line([(xx, ty + 292), (xx, ty + 300)], fill=MUTED, width=2)
    if sec % 2 == 0:
        d.text((xx - 6, ty + 302), str(sec), font=font(16, False), fill=MUTED)
sheet.save(OUT)
print("wrote", OUT, sheet.size)
