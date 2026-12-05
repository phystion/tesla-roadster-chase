# Contract T1 (tunnels and an underground system, PLAN ONLY): the design as data, and every check the plan states.
# Files only, read only: the world from tools/t1_data/world.json (tools/t1_dump.luau: today's layouts + src), the layouts' own
# ground along the lines (tools/t1_ground.luau, run by this script through Lune), reports/X_obstacles_from_studio.csv.
#   python -I tools/t1_design.py            -> prints the checks, writes tools/t1_data/design.json (t1_plan.py draws it)
# Heights are RoadNetwork node heights (the deck's top is node + 0.4), studs.
import json, os, sys, math, csv, subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
DATA = os.path.join(HERE, "t1_data")
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
W = json.load(open(os.path.join(DATA, "world.json")))

# ---------------------------------------------------------------------------------------------------------------------
# THE SECTIONS (every number here is the plan's)
CLEAR = 18.0          # deck top to the roof's underside in a tube (the car 4, the chase camera 6.6 .. 14.3 up: section 2.2)
CLEAR_HALL = 26.0     # in a hall
SLAB = 3.0            # roof slab
EARTH = 4.0           # one terrain cell of ground over the slab at the least (section 2.1)
TOP = 0.4             # RoadNetwork.ROAD_TOP
WIDTH = 40.0          # a tube's inside: a 32 roadway (2 lanes of 16) + a 4 walkway each side
WALL = 4.0            # a tube's wall / a cutting's retaining wall
GLASS = 4.0           # the sea tube's glass shell
KILL_Y = -60.0        # VehicleService: WorldMin.Y (70_border.lua:23, :169)
SEA_Y, FLOOR_Y = -3.0, -22.0


def crown_top(y):  # the roof slab's top over a deck at node height y
    return y + TOP + CLEAR + SLAB


# ---------------------------------------------------------------------------------------------------------------------
# geometry helpers: a centre line from control points with circular fillets, densified every STEP studs
STEP = 4.0


def fillet_line(ctrl, radii):
    """ctrl: [(x, z)], radii: fillet radius at each inner point (len(ctrl) - 2). -> dense [(x, z)] list"""
    pts = [ctrl[0]]
    cur = ctrl[0]
    for i in range(1, len(ctrl) - 1):
        a, b, c = ctrl[i - 1], ctrl[i], ctrl[i + 1]
        r = radii[i - 1]
        d1 = (b[0] - a[0], b[1] - a[1]); l1 = math.hypot(*d1); d1 = (d1[0] / l1, d1[1] / l1)
        d2 = (c[0] - b[0], c[1] - b[1]); l2 = math.hypot(*d2); d2 = (d2[0] / l2, d2[1] / l2)
        cosang = max(-1, min(1, d1[0] * d2[0] + d1[1] * d2[1]))
        turn = math.acos(cosang)
        if turn < 1e-4 or r <= 0:
            seg_to(pts, b)
            continue
        t = r * math.tan(turn / 2)
        t = min(t, l1 * 0.49, l2 * 0.49)
        r = t / math.tan(turn / 2)
        p1 = (b[0] - d1[0] * t, b[1] - d1[1] * t)
        p2 = (b[0] + d2[0] * t, b[1] + d2[1] * t)
        seg_to(pts, p1)
        cross = d1[0] * d2[1] - d1[1] * d2[0]
        sgn = 1 if cross > 0 else -1
        n = (-d1[1] * sgn, d1[0] * sgn)
        cen = (p1[0] + n[0] * r, p1[1] + n[1] * r)
        a0 = math.atan2(p1[1] - cen[1], p1[0] - cen[0])
        steps = max(2, int(r * turn / STEP))
        for k in range(1, steps + 1):
            ang = a0 + sgn * turn * k / steps
            pts.append((cen[0] + r * math.cos(ang), cen[1] + r * math.sin(ang)))
    seg_to(pts, ctrl[-1])
    return pts


def seg_to(pts, q):
    p = pts[-1]
    L = math.hypot(q[0] - p[0], q[1] - p[1])
    n = max(1, int(L / STEP))
    for k in range(1, n + 1):
        pts.append((p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n))


def stations(pts):
    s = [0.0]
    for i in range(1, len(pts)):
        s.append(s[-1] + math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]))
    return s


def profile(ctrl, s):
    """ctrl: [(station, y)] corner points of a graded line; vertical curves (parabolas) at each inner corner long enough
    that the grade changes at most 3 % in 16 studs (G1_relief_rule point 7)."""
    def lin(x):
        if x <= ctrl[0][0]:
            return ctrl[0][1]
        for i in range(len(ctrl) - 1):
            if ctrl[i][0] <= x <= ctrl[i + 1][0]:
                t = (x - ctrl[i][0]) / max(1e-9, ctrl[i + 1][0] - ctrl[i][0])
                return ctrl[i][1] + (ctrl[i + 1][1] - ctrl[i][1]) * t
        return ctrl[-1][1]
    curves = []
    for i in range(1, len(ctrl) - 1):
        g1 = (ctrl[i][1] - ctrl[i - 1][1]) / max(1e-9, ctrl[i][0] - ctrl[i - 1][0])
        g2 = (ctrl[i + 1][1] - ctrl[i][1]) / max(1e-9, ctrl[i + 1][0] - ctrl[i][0])
        Lc = max(16.0, abs(g2 - g1) / 0.03 * 16)
        Lc = min(Lc, 0.9 * (ctrl[i][0] - ctrl[i - 1][0]), 0.9 * (ctrl[i + 1][0] - ctrl[i][0]))
        curves.append((ctrl[i][0], ctrl[i][1], g1, g2, Lc))
    out = []
    for x in s:
        y = lin(x)
        for (sc, yc, g1, g2, Lc) in curves:
            if abs(x - sc) < Lc / 2:
                u = x - (sc - Lc / 2)
                y = (yc - g1 * Lc / 2) + g1 * u + (g2 - g1) * u * u / (2 * Lc)
        out.append(y)
    return out


def run(name, kind, ctrl, radii, yctrl, width=WIDTH, region="main", note=""):
    pts = fillet_line(ctrl, radii)
    s = stations(pts)
    # yctrl stations may be given as fractions of the length (negative = from the end)
    L = s[-1]
    yc = [((L + a) if a < 0 else a, y) for a, y in yctrl]
    ys = profile(yc, s)
    return {"name": name, "kind": kind, "pts": [[p[0], y, p[1]] for p, y in zip(pts, ys)], "s": s, "len": L, "width": width,
            "region": region, "note": note, "yctrl": yc}


def helix(name, cx, cz, r, y0, y1, turns, a0, ccw=True, width=28, region="main"):
    n = max(8, int(2 * math.pi * r * turns / STEP))
    pts = []
    for k in range(n + 1):
        t = k / n
        a = a0 + (1 if ccw else -1) * 2 * math.pi * turns * t
        pts.append([cx + r * math.cos(a), y0 + (y1 - y0) * t, cz + r * math.sin(a)])
    s = stations([(p[0], p[2]) for p in pts])
    return {"name": name, "kind": "helix", "pts": pts, "s": s, "len": 2 * math.pi * r * turns, "width": width, "region": region,
            "centre": [cx, cz], "r": r, "turns": turns, "grade": abs(y1 - y0) / (2 * math.pi * r * turns)}


# ---------------------------------------------------------------------------------------------------------------------
# THE PIECES
pieces = []

# === A. THE LOOP: Jackpot City's underground (region main) ===============================================================
VAULT = (400.0, -5720.0)
SPIRAL = (1170.0, -5650.0)
loop = {"id": "LOOP", "name": "THE LOOP", "city": "Jackpot City", "runs": [], "halls": [], "portals": [], "helices": []}
# W: the WEST GATE, a T on AvWest (JAvWest, x -300) at z -5720, a cutting east through the Skyway Park, the tube on to THE VAULT
loop["runs"].append(run("LoopWest", "gate+cut+tube", [(-300, -5720), (310, -5720)], [],
                        [(0, 0), (40, 0), (302.5, -21), (377.5, -27), (430, -27), (-0.001, -36)], note="AvWest T -> THE VAULT"))
# E: from THE VAULT east under the Skyway Car Park, a hump, to the foot of THE SPIRAL (the car park's lower floors)
loop["runs"].append(run("LoopEast", "tube", [(490, -5720), (880, -5720), (1170, -5710)], [300],
                        [(0, -36), (150, -30), (-150, -30), (-0.001, -36)], note="THE VAULT -> THE SPIRAL's foot"))
# the spiral: its foot at the shaft's north point heading east (the east arm's own line), up 1.25 turns (radius 60) to the
# car park's paving at 0 at the shaft's east point, heading south; a short gate road bends east to a T on AvEast (JAvEast)
loop["helices"].append(helix("CarParkSpiral", SPIRAL[0], SPIRAL[1], 60, -36, 0, 1.25, -math.pi / 2, ccw=True))
loop["runs"].append(run("LoopEastGate", "gate", [(1230, -5650), (1234, -5606), (1300, -5604)], [36], [(0, 0), (-0.001, 0)],
                        note="the spiral's top -> AvEast T"))
# S: from THE VAULT south under the Strip, bearing south-west under THE PIT and THE WASH, up to the culvert mouth in the south-west
# car park and on as an open storm channel into THE WELL's turning court (MXJ_SLSW, -180.3, -12, -4448.6)
loop["runs"].append(run("LoopSouth", "tube+culvert+channel", [(400, -5630), (400, -5150), (210, -4820), (140, -4520), (70, -4400), (-180.3, -4448.6)],
                        [200, 300, 200, 100], [(0, -36), (120, -30), (420, -30), (620, -35), (-430, -35), (-340, -31), (-250, -31), (-170, -27), (-16, -12.4), (-0.001, -12)],
                        note="THE VAULT -> THE WELL"))
loop["halls"].append({"name": "THE VAULT", "c": list(VAULT), "r": 90, "floor": -36, "ceiling": -10, "ring": [44, 72], "drum": 30,
                      "arms": ["LoopWest", "LoopEast", "LoopSouth"], "region": "main"})
loop["portals"] += [
    {"name": "WEST GATE", "road": "JAvWest (AvWest)", "kind": "T + a cutting through the Skyway Park", "at": [-300, -5720], "mouth": [61, -5720]},
    {"name": "THE SPIRAL", "road": "JAvEast (AvEast)", "kind": "T + a spiral down an open shaft in the Skyway Car Park", "at": [1300, -5604], "mouth": list(SPIRAL)},
    {"name": "THE WELL", "road": "JStarLaneSW (Token Lane), its turning court", "kind": "an open storm channel from the court into a culvert", "at": [-180.3, -4448.6], "mouth": [-21, -4418]},
]
pieces.append(loop)

# === B. THE HARBOUR TUBE: Neon Harbor's docks <-> the west town, under the strait beside the Westway bridge ==============
harb = {"id": "HARBOUR", "name": "THE HARBOUR TUBE", "city": "Neon Harbor <-> the west town", "runs": [], "halls": [], "portals": [], "helices": []}
H = [(-10700, -840), (-10700, -700), (-10520, -560), (-10200, -400), (-9750, -320), (-9000, -180), (-8350, 330), (-7980, 600),
     (-7700, 600), (-7400, 600)]
harb["runs"].append(run("HarbourTube", "gate+cut+tube+glass+tube+cut+gate", H, [110, 160, 300, 400, 400, 300, 0, 0],
                        [(0, 0), (40, 0), (300, 0), (560, -21), (1020, -44), (1700, -46), (2330, -44), (-560, -21), (-300, 0), (-0.001, 0)],
                        region="west", note="WDock3 T -> TWSt2_0's west end"))
harb["halls"].append({"name": "THE DEEP", "kind": "a wide glass gallery at the strait's deepest point", "along": [1550, 1850], "region": "west"})
harb["portals"] += [
    {"name": "DOCK GATE", "road": "WDock3 (Neon Harbor's south dock road)", "kind": "T + a cutting across the dock apron", "at": [-10700, -840], "mouth": [-10257, -429]},
    {"name": "TOWN GATE", "road": "TWSt2_0 (the west town's street 2), its west end", "kind": "the street goes on into a cutting", "at": [-7400, 600], "mouth": [-8110, 506]},
]
pieces.append(harb)

# === C. THE ICE LINE: Summit City's west half <-> its east half, under the ridge, through an ice cavern ==================
ice = {"id": "ICE", "name": "THE ICE LINE", "city": "Summit City", "runs": [], "halls": [], "portals": [], "helices": []}
I = [(16148.2, 1060), (16462, 1060), (16800, 1060), (17140, 1080), (17400, 1100), (17720, 1130), (18040, 1150), (18400, 1150)]
ice["runs"].append(run("IceLine", "gate+tube+cavern+tube+cut", I, [0, 600, 600, 600, 600, 0],
                       [(0, 0), (650, 0), (960, 15), (1260, 15), (1580, 0), (-0.001, 0)], region="east", note="Foot Road (Brewery Row) -> EEAv1 T"))
ice["halls"].append({"name": "THE ICE CAVERN", "kind": "a cavern of blue ice under the crest road", "along": [990, 1250], "floor": 15, "ceiling": 55,
                     "w": 100, "region": "east"})
ice["helices"].append(helix("Corkscrew", 17200, 935, 55, 15, 60, 1.75, math.pi / 2, ccw=True, region="east"))
ice["portals"] += [
    {"name": "BREWERY GATE", "road": "Z4Foot (Foot Road) at MXE_T_JF4, Brewery Row's corner", "kind": "a street across Foot Road to an arch in the terrace wall", "at": [16148.2, 1060], "mouth": [16406, 1060]},
    {"name": "FLANK GATE", "road": "EEAv1 (the east grid's first avenue)", "kind": "T + a cutting into the ridge's east flank", "at": [18400, 1150], "mouth": [18016, 1148]},
    {"name": "CORKSCREW TOP (optional)", "road": "Z4Lane2bs (Woodpile Lane, the Upper Terrace)", "kind": "an arch in the top terrace wall", "at": [17020, 990], "mouth": [17125, 990]},
]
pieces.append(ice)

# ---------------------------------------------------------------------------------------------------------------------
# where each run is covered (a tube), open (a cutting / a gate road) and, for the sea tube, glass: by its own profile and ground
# The ground along every run and helix, from the layouts (Lune)
req = {"sets": []}
for P in pieces:
    for r in P["runs"] + P["helices"]:
        req["sets"].append({"id": P["id"] + ":" + r["name"], "region": r["region"], "pts": [[p[0], p[2]] for p in r["pts"]]})
        if P["id"] == "HARBOUR":
            req["sets"].append({"id": P["id"] + ":" + r["name"] + ":main", "region": "main", "pts": [[p[0], p[2]] for p in r["pts"]]})
gin = os.path.join(DATA, "ground_req.json")
gout = os.path.join(DATA, "ground_out.json")
json.dump(req, open(gin, "w"))
res = subprocess.run([LUNE, "run", "t1_ground.luau", gin, gout], cwd=HERE, capture_output=True, text=True)
if res.returncode != 0:
    print(res.stdout, res.stderr)
    sys.exit(1)
G = json.load(open(gout))

# contract X's land grid: the sea (shore distance > 0) and the sea floor
import numpy as np
X0g, Z0g, STEPg, NXg, NZg = -19200, -10304, 32, 1357, 658
land = np.fromfile(os.path.join(HERE, "x_dump", "land32.f32"), dtype="<f4").reshape(NZg, NXg)


def shore(x, z):
    ix, iz = int(round((x - X0g) / STEPg)), int(round((z - Z0g) / STEPg))
    if ix < 0 or iz < 0 or ix >= NXg or iz >= NZg:
        return 1e9
    return float(land[iz, ix])


for P in pieces:
    for r in P["runs"] + P["helices"]:
        g = G[P["id"] + ":" + r["name"]]
        gr = [h for h, m in g]
        if P["id"] == "HARBOUR":
            gm = [h for h, m in G[P["id"] + ":" + r["name"] + ":main"]]
            # the west layout's own ground on Neon Harbor's land, the mainland's on its land, the sea floor between
            out = []
            for p, a, b in zip(r["pts"], gr, gm):
                sd = shore(p[0], p[2])
                if sd > 0:
                    out.append(FLOOR_Y if sd > 140 else min(a, b))
                else:
                    out.append(a if p[0] < -9000 else b)
            gr = out
        r["ground"] = gr
        r["shore"] = [shore(p[0], p[2]) for p in r["pts"]]
        # the section along it: open where the ground over the would-be roof is under EARTH (a cutting or a gate road), a
        # tube where it is covered, glass where the tube lies in the sea's water
        sec = []
        for p, gh, sd in zip(r["pts"], gr, r["shore"]):
            y = p[1]
            cover = gh - crown_top(y)
            if sd > 0 and P["id"] == "HARBOUR":
                # in the sea: the shell's crown (glass 4 over the 18 inside) must stay 3 under the water's surface
                sec.append("glass" if y + TOP + CLEAR + GLASS < SEA_Y - 3 else "SEA-PROBLEM")
            elif r["kind"] == "helix":
                sec.append("shaft" if P["id"] == "LOOP" else "tube")
            elif cover >= EARTH:
                sec.append("tube")
            elif y > -0.5 and gh - y < 3:
                sec.append("road")
            else:
                sec.append("cut")
        r["section"] = sec

# ---------------------------------------------------------------------------------------------------------------------
# CHECKS
def flatd(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def seg_dist(px, pz, a, b):
    dx, dz = b[0] - a[0], b[2] - a[2]
    l2 = dx * dx + dz * dz
    t = 0 if l2 < 1e-9 else max(0, min(1, ((px - a[0]) * dx + (pz - a[2]) * dz) / l2))
    return math.hypot(px - (a[0] + dx * t), pz - (a[2] + dz * t)), a[1] + (b[1] - a[1]) * t


report = []


def say(s):
    report.append(s)
    print(s)


# the fixed things: quest people, course points, zones, banks, stores, stunt pieces, stops, windmills, the things to do
M = W["places"]["missions"]
spots = {}
for nm, s in (M.get("Spots") or {}).items():
    cf = s.get("cf") if isinstance(s, dict) else None
    if isinstance(cf, dict) and "cf" in cf:
        spots[nm] = (cf["cf"][0], cf["cf"][1], cf["cf"][2])
course_pts = []
for nm, c in (M.get("Courses") or {}).items():
    for q in c.get("points") or []:
        if isinstance(q, list) and len(q) >= 3:
            course_pts.append((nm, q[0], q[1], q[2]))
zones = []
for nm, z in (M.get("Zones") or {}).items():
    cf = z.get("cf") if isinstance(z, dict) else None
    if isinstance(cf, dict) and "cf" in cf:
        zones.append((nm, cf["cf"][0], cf["cf"][1], cf["cf"][2], z.get("size")))
boxes = []
with open(os.path.join(MX, "reports", "X_obstacles_from_studio.csv"), newline="") as fh:
    for row in csv.DictReader(fh):
        boxes.append((row["kind"], row["name"], float(row["centre_x"]), float(row["centre_z"]), float(row["box_size_x"]), float(row["box_size_z"]), float(row["yaw_deg"])))
acts = []
for a in W["places"].get("activities") or []:
    pts = [(q[0], q[2]) for q in (a.get("route") or []) if isinstance(q, list)]
    st = a.get("start")
    if isinstance(st, dict) and "p" in st:
        pts.append((st["p"][0], st["p"][2]))
    acts.append((a.get("id"), pts))


def box_dist(px, pz, b):
    kind, nm, cx, cz, sx, sz, yaw = b
    a = math.radians(yaw)
    ca, sa = math.cos(a), math.sin(a)
    dx, dz = px - cx, pz - cz
    lx = dx * ca - dz * sa
    lz = dx * sa + dz * ca
    ex = max(0, abs(lx) - sx / 2)
    ez = max(0, abs(lz) - sz / 2)
    return math.hypot(ex, ez)


all_segs = []
for rg, R in W["regions"].items():
    for ch in R["chains"]:
        P0 = ch["pts"]
        for i in range(len(P0) - 1):
            all_segs.append((rg, ch["name"], ch["width"], P0[i], P0[i + 1], ch.get("raised", False)))

results = {}
for P in pieces:
    say("")
    say("=== %s (%s) ===" % (P["name"], P["city"]))
    tot = {"tube": 0, "glass": 0, "cut": 0, "road": 0, "shaft": 0}
    worst_cover, worst_grade, deepest, highest = 1e9, 0, 1e9, -1e9
    surface_pts = []   # points of open works (cuttings, gate roads, shafts) for the 60-stud rules
    under_pts = []     # every point (for vertical clearances)
    crossings = {}
    for r in P["runs"] + P["helices"]:
        pts, s, sec, gr = r["pts"], r["s"], r["section"], r["ground"]
        for i in range(len(pts)):
            ds = (s[i] - s[i - 1]) if i > 0 else 0
            tot[sec[i]] = tot.get(sec[i], 0) + ds
            y = pts[i][1]
            deepest = min(deepest, y)
            highest = max(highest, y)
            if i > 0 and r["kind"] != "helix":
                g = abs(pts[i][1] - pts[i - 1][1]) / max(1e-9, ds)
                worst_grade = max(worst_grade, g)
            if sec[i] in ("tube",):
                worst_cover = min(worst_cover, gr[i] - crown_top(y))
            if sec[i] in ("cut", "road", "shaft"):
                surface_pts.append((pts[i][0], pts[i][2], r["name"], sec[i]))
            under_pts.append((pts[i][0], y, pts[i][2], r["name"], sec[i], r["width"]))
        if r["kind"] == "helix":
            worst_grade = max(worst_grade, r["grade"])
    # roads crossed: the road's deck over a covered point: its bed (deck top - 1.6) must stand EARTH over the roof's top
    for (x, y, z, rn, sc, w) in under_pts[:: 2]:
        if sc not in ("tube", "glass", "shaft"):
            continue
        for (rg, cn, cw, a, b, raised) in all_segs:
            if cn in ("LoopWest", "LoopEast"):
                continue
            d, ry = seg_dist(x, z, a, b)
            if d < (cw + w) / 2 + 2:
                key = cn
                gap = (ry + TOP - 1.6) - crown_top(y) if not raised else 999
                c = crossings.get(key)
                if c is None or gap < c[0]:
                    crossings[key] = (gap, round(x), round(z), round(ry, 1), round(y, 1))
    # the fixed things
    near = []
    for nm, (sx, sy, sz) in spots.items():
        dmin = min((math.hypot(sx - x, sz - z), nm2, sc) for (x, z, nm2, sc) in surface_pts) if surface_pts else (1e9, "", "")
        if dmin[0] < 400:
            near.append(("quest person " + nm, round(dmin[0]), dmin[1]))
        # under a person: the vertical gap
        for (x, y, z, rn, sc, w) in under_pts:
            if math.hypot(sx - x, sz - z) < w / 2 + 6:
                near.append(("UNDER quest person " + nm, round(sy - y), rn))
                break
    for b in boxes:
        if not surface_pts:
            continue
        dmin = min((box_dist(x, z, b), nm2) for (x, z, nm2, sc) in surface_pts)
        if dmin[0] < 300:
            near.append(("%s %s" % (b[0], b[1]), round(dmin[0]), dmin[1]))
    cp_min = {}
    for (cn, cx, cy, cz) in course_pts:
        for (x, z, nm2, sc) in surface_pts:
            d = math.hypot(cx - x, cz - z)
            if d < cp_min.get(cn, (1e9,))[0]:
                cp_min[cn] = (d, nm2)
        for (x, y, z, rn, sc, w) in under_pts[:: 3]:
            if math.hypot(cx - x, cz - z) < w / 2 + 25 and cy - y < 40:
                near.append(("COURSE POINT over the tunnel " + cn, round(cy - y), rn))
    for cn, (d, nm2) in cp_min.items():
        if d < 400:
            near.append(("course " + cn + " (nearest point)", round(d), nm2))
    for (zn, zx, zy, zz, zsize) in zones:
        for (x, y, z, rn, sc, w) in under_pts[:: 3]:
            if math.hypot(zx - x, zz - z) < 80:
                near.append(("zone " + zn, round(math.hypot(zx - x, zz - z)), rn))
                break
    for (an, apts) in acts:
        if not apts or not surface_pts:
            continue
        dmin = min(math.hypot(ax - x, az - z) for (ax, az) in apts for (x, z, nm2, sc) in surface_pts[:: 4])
        if dmin < 600:
            near.append(("activity " + an, round(dmin), ""))
    total_len = sum(r["len"] for r in P["runs"]) + sum(h["len"] for h in P["helices"])
    say("length %.0f studs (runs %s; helices %s)" % (total_len, ", ".join("%s %.0f" % (r["name"], r["len"]) for r in P["runs"]),
                                                       ", ".join("%s %.0f" % (h["name"], h["len"]) for h in P["helices"]) or "none"))
    say("sections: " + ", ".join("%s %.0f" % (k, v) for k, v in tot.items() if v > 0))
    say("decks: deepest node %.1f (deck top %.1f), highest %.1f; kill line %.0f: margin %.1f" % (deepest, deepest + TOP, highest, KILL_Y, deepest + TOP + 1.85 - KILL_Y))
    say("steepest grade on a run %.1f %%; ground over the roof's top in the tubes: least %.1f (need %.0f)" % (worst_grade * 100, worst_cover, EARTH))
    for r in P["runs"]:
        g = 0
        for i in range(1, len(r["pts"])):
            ds = r["s"][i] - r["s"][i - 1]
            if ds > 0:
                g = max(g, abs(r["pts"][i][1] - r["pts"][i - 1][1]) / ds)
        secs = {}
        for i in range(1, len(r["pts"])):
            secs[r["section"][i]] = secs.get(r["section"][i], 0) + r["s"][i] - r["s"][i - 1]
        say("  run %-14s %5.0f studs, steepest %.1f %%, y %.1f .. %.1f; %s" % (r["name"], r["len"], g * 100, min(p[1] for p in r["pts"]),
            max(p[1] for p in r["pts"]), ", ".join("%s %.0f" % kv for kv in secs.items())))
    for r in P["helices"]:
        turn_gap = abs(r["pts"][-1][1] - r["pts"][0][1]) / r["turns"]
        say("  helix %s: radius %.0f, %.2f turns, %.1f %%, %.1f between a turn and the one over it (clear %.1f under a 2-stud deck)" % (
            r["name"], r["r"], r["turns"], r["grade"] * 100, turn_gap, turn_gap - 2))
    cl = sorted(crossings.items(), key=lambda kv: kv[1][0])
    say("roads over the tunnels: %d; the least ground between a road's bed and the roof's top: %s" % (
        len(cl), ", ".join("%s %.1f" % (k, v[0]) for k, v in cl[:8])))
    bad = [k for k, v in cl if v[0] < EARTH - 0.01]
    say("  roads with less than %.0f over the roof: %s" % (EARTH, ", ".join("%s (%.1f at %d,%d)" % (k, crossings[k][0], crossings[k][1], crossings[k][2]) for k in bad) or "none"))
    near.sort(key=lambda t: t[1])
    for t in near[:24]:
        say("  near: %-48s %6s  (%s)" % t)
    results[P["id"]] = {"len": total_len, "sections": tot, "deepest": deepest, "highest": highest, "grade": worst_grade,
                        "cover": worst_cover, "crossings": cl, "near": near}

# ---------------------------------------------------------------------------------------------------------------------
# PARTS AND LIGHTS (the plan's model: section 3 of the report) and the most within 1,024
def parts_of_run(r):
    n = 0
    pts, sec, s = r["pts"], r["section"], r["s"]
    # straight / curved by heading change per 22 studs
    i = 0
    while i < len(pts) - 1:
        j = min(len(pts) - 1, i + 5)
        seglen = s[j] - s[i]
        k = sec[i]
        h1 = math.atan2(pts[min(i + 1, len(pts) - 1)][2] - pts[i][2], pts[min(i + 1, len(pts) - 1)][0] - pts[i][0])
        h2 = math.atan2(pts[j][2] - pts[j - 1][2], pts[j][0] - pts[j - 1][0])
        curved = abs((h2 - h1 + math.pi) % (2 * math.pi) - math.pi) > 0.02 or abs(pts[j][1] - pts[i][1]) / max(1, seglen) > 0.001
        if k == "tube":
            n += (11 if curved else 3.5) * seglen / 20
        elif k == "glass":
            n += 9 * seglen / 40
        elif k == "cut":
            n += 6 * seglen / 40
        elif k == "road":
            n += 1.2 * seglen / 40
        elif k == "shaft":
            n += 10 * seglen / 15
        i = j
    return n


budget = {}
for P in pieces:
    for r in P["runs"] + P["helices"]:
        say("  parts of %-14s about %d" % (r["name"], parts_of_run(r)))
    n = sum(parts_of_run(r) for r in P["runs"]) + sum(parts_of_run(h) for h in P["helices"])
    n += 12 * len([p for p in P["portals"] if "optional" not in p["name"]])
    lights = 0
    for hl in P["halls"]:
        if hl["name"] == "THE VAULT":
            n += 140
            lights += 4
        elif hl["name"] == "THE SUMP":
            n += 40
        elif hl["name"] == "THE DEEP":
            n += 90
        elif hl["name"] == "THE ICE CAVERN":
            n += 170
            lights += 4
    if P["id"] == "LOOP":
        n += 80  # THE SPIRAL's shaft wall, rail and lit rings over the helix's own deck
        n += 40  # THE WELL's culvert mouth (the storm-drain face, its grate bars, the channel's end walls)
    budget[P["id"]] = {"parts": round(n), "lights": lights}
    say("%s: about %d parts, %d lights" % (P["name"], n, lights))

# the most within 1,024 studs: today's measured densest spots (the builders' own checks, CLAUDE.md) + this plan's parts there
DENSE = {
    "LOOP": {"at": (412, -5248), "parts": 10471, "lights": 107, "src": "Starburst's check in the place (CLAUDE.md, 72_district_J \"check\")"},
    "HARBOUR": {"at": (-14200, -2200), "parts": 10405, "lights": 167, "src": "Z1's check (Neon Harbor's densest circle; the docks are lighter)"},
    "ICE": {"at": (16300, 100), "parts": 8503, "lights": 118, "src": "Highstep's check in the place"},
}
# the share of each piece within 1,024 of its own ways in (what a player standing at a gate has round them)
for P in pieces:
    for pt in P["portals"]:
        inside, total = 0.0, 0.0
        for r in P["runs"] + P["helices"]:
            for i in range(1, len(r["pts"])):
                ds = r["s"][i] - r["s"][i - 1]
                total += ds
                if math.hypot(r["pts"][i][0] - pt["at"][0], r["pts"][i][2] - pt["at"][1]) < 1024:
                    inside += ds
        pt["parts1024"] = round(budget[P["id"]]["parts"] * inside / max(1, total))
        say("  %s %s: about %d of its parts within 1,024" % (P["name"], pt["name"], pt["parts1024"]))
# what stands over the covered parts: the districts' own buildings (their footprints' middles within the tube's half width + 20)
for P in pieces:
    over = []
    for rg in ("main", "west", "east", "south"):
        R = W["regions"][rg]
        for key in ("Z1b", "Z2b", "Z3b", "Z4b"):
            Z = R.get(key)
            if not isinstance(Z, dict):
                continue
            for bd in Z.get("buildings", []):
                if isinstance(bd, dict) and "cx" in bd:
                    bx, bz, bid = bd["cx"], bd["cz"], bd.get("id")
                elif isinstance(bd, list) and len(bd) > 4 and isinstance(bd[3], (int, float)):
                    bx, bz, bid = bd[3], bd[4], bd[0]
                else:
                    continue
                for r in P["runs"] + P["helices"]:
                    hit = False
                    for p, sc in zip(r["pts"][:: 3], r["section"][:: 3]):
                        if math.hypot(p[0] - bx, p[2] - bz) < r["width"] / 2 + 20:
                            over.append((key, bid, sc, r["name"]))
                            hit = True
                            break
                    if hit:
                        break
    budget[P["id"]]["over"] = over
    say("%s: district buildings over or beside it: %d (%s)" % (P["name"], len(over), ", ".join("%s %s [%s]" % (o[1], o[3], o[2]) for o in over[:12])))
for P in pieces:
    D = DENSE[P["id"]]
    # every part of the piece within 1,024 of the measured densest spot (a share of the run's parts by length inside)
    inside, total = 0.0, 0.0
    for r in P["runs"] + P["helices"]:
        for i in range(1, len(r["pts"])):
            ds = r["s"][i] - r["s"][i - 1]
            total += ds
            if math.hypot(r["pts"][i][0] - D["at"][0], r["pts"][i][2] - D["at"][1]) < 1024:
                inside += ds
    share = inside / max(1, total)
    add = budget[P["id"]]["parts"] * share
    budget[P["id"]]["dense"] = {"at": D["at"], "before": D["parts"], "after": round(D["parts"] + add), "lights_before": D["lights"],
                                "lights_after": D["lights"] + (budget[P["id"]]["lights"] if share > 0.3 else 0), "src": D["src"], "share": round(share, 2)}
    say("%s: within 1,024 of %s: %d -> %d parts, %d -> %d lights (%s)" % (P["name"], D["at"], D["parts"], D["parts"] + add, D["lights"],
                                                                        budget[P["id"]]["dense"]["lights_after"], D["src"]))

# the network: nodes and edges the plan adds (every new chain traffic = false; police may use them)
net = {}
for P in pieces:
    nodes = 0
    for r in P["runs"]:
        nodes += max(2, int(r["len"] / 40))
    for h in P["helices"]:
        nodes += max(8, int(h["len"] / 20))
    for hl in P["halls"]:
        if "r" in hl and hl["r"] >= 60:
            nodes += 16
    net[P["id"]] = nodes
say("new road-data nodes (about): " + ", ".join("%s %d" % kv for kv in net.items()))

# ---------------------------------------------------------------------------------------------------------------------
out = {"pieces": pieces, "results": results, "budget": budget, "net": net, "consts": {"CLEAR": CLEAR, "CLEAR_HALL": CLEAR_HALL, "SLAB": SLAB,
       "EARTH": EARTH, "WIDTH": WIDTH, "WALL": WALL, "GLASS": GLASS, "KILL_Y": KILL_Y, "SEA_Y": SEA_Y, "FLOOR_Y": FLOOR_Y}, "report": report}
json.dump(out, open(os.path.join(DATA, "design.json"), "w"))
print("written", os.path.join(DATA, "design.json"))
