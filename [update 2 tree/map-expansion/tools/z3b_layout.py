r"""tools/z3b_layout.py (contract Zb / Z3b, 2026-11-23; revised the same day for contract G1, the relief rule): writes
layouts/south_z3b.lua = a COPY of layouts/south.lua (the built state, never edited) with the block "CONTRACT Z3b" put in
before "WHERE A DECK IS", from tools/z3b_gen.py's z3b_district.json (the streets and their heights), tools/z3b_blocks.py's
z3b_blocks.json (what stands, at its heights) and tools/z3b_ground.py's z3b_ground.json (the district's own ground on its
voxel columns, the cutting's walls); two small edits further down: W.height asks the district's ground first, and the
district's places and road names join W.Spots / W.Map. Also writes the traffic variants
(tools/z3b_data/south_z3b_traffic_<v>.lua): B is the delivered one (layouts/south_z3b.lua); A has the axis too; C and D
are the fallbacks with fewer streets with AI traffic.

    python -I tools/z3b_layout.py <out_dir> <south_dump.json> [<dst> [A|B|C|D|off]]      (the default: layouts/south_z3b.lua, B)
"""
import hashlib
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z3b_geom import sub, unit, length, dot, add, mul, lerp, deck, rect  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT, DUMP = sys.argv[1], sys.argv[2]
DST = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "-" else os.path.join(ROOT, "layouts", "south_z3b.lua")
VARIANT = sys.argv[4] if len(sys.argv) > 4 else "B"
Z = json.load(open(os.path.join(OUT, "z3b_district.json")))
B = json.load(open(os.path.join(OUT, "z3b_blocks.json")))
G = json.load(open(os.path.join(OUT, "z3b_ground.json")))
D = json.load(open(DUMP))
SRC = os.path.join(ROOT, "layouts", "south.lua")
# layouts/south.lua as contract L left it and the planning session built it (41,553 bytes, written 2026-11-21 18:36Z)
BUILT_SHA = "907F5C2C839F3E946C9E4434734B36698B72A65E957562823CF189E1685FBC55"
raw = open(SRC, "rb").read()
sha = hashlib.sha256(raw).hexdigest().upper()
assert sha == BUILT_SHA, "layouts/south.lua is not the built state any more (%s): look before writing the copy" % sha
text = raw.decode("utf-8")
assert "\r" not in text

# which streets carry AI traffic in each variant (the switch Z3.Traffic turns the set on or off)
# (Beach Drive is in every one: it continues the ring's five links (0, 10, 12, 14, 1), whose traffic would end dead at
# their inner nodes without it; the spine and the crescent each run between two of avenue 3's lit junctions)
SETS = {"A": {"Spine", "Outer", "Axis", "Beach"}, "B": {"Spine", "Outer", "Beach"}, "C": {"Spine", "Beach"}, "D": {"Beach"}, "off": set()}
TSET = SETS[VARIANT]


def f2(v):
    s = "%.2f" % v
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def flat(pts):
    return ", ".join("%s, %s" % (f2(p[0]), f2(p[1])) for p in pts)


def lstr(s):
    return '"' + s.replace('"', '\\"') + '"'


L = []


def w(line=""):
    L.append(line)


F = Z["F"]
LAG = Z["lagoon"]
# THE DISTRICT'S OUTLINE (what 72's "clear" and "terrain" may touch): avenue 3's middle line on the east, the ring road's
# inner side 60 off its middle line (its lamps stand 37 off: outside) elsewhere, round its two west corners
seam = [(6478.0, 4860.0)]
for k in range(0, 13):
    a = math.radians(270 - 90 * k / 12)
    seam.append((5300.0 + 540 * math.cos(a), 5400.0 + 540 * math.sin(a)))
for k in range(0, 13):
    a = math.radians(180 - 90 * k / 12)
    seam.append((5300.0 + 540 * math.cos(a), 6700.0 + 540 * math.sin(a)))
seam.append((6478.0, 7240.0))

w("----------------------------------------------------------------------------------------")
w("-- CONTRACT Z3b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, \"SEA FAN\" (Coral Key's west: the grid's")
w("-- 12 blocks between its west edge and avenue 3, and the verge out to the ring road). Its standing streets go (avenues 0,")
w("-- 1, 2 and the five streets' west pieces, the Strip's among them); in their place A SHORE FAN round the point F = (6428,")
w("-- 6050), 50 west of avenue 3 on the Strip's line: the SPINE, a 52-wide crescent (radius 465) that leaves avenue 3 on")
w("-- streets 1 and 3's old lines (36 wide there, as they met it: avenue 3's junctions keep their boxes) and bows round the")
w("-- fan's SQUARE; an outer crescent (930) on streets 0 and 4's old lines; a crescent lane (700, 24 wide) between them; short")
w("-- streets that fan out toward the water square to the crescents, each at its own angle (degrees from due west, + north:")
w("-- inside 62 / 35 / 0 / -29 / -52, outside 40 / 20.0 / 0 / -10.2 / -40: the halves are not mirror images, so no block is its")
w("-- neighbour's twin), three of the outer ones bending onto the ring road's links 0, 10 and 1, the axis running on to link")
w("-- 12; BEACH DRIVE on avenue 0's old line, its corners rounded with the ring road's, bowing 30 west between links 12 and")
w("-- 14 (Tarpon Way's T at the bay's apex); THE LAGOON (water by terrain: W.height below), a crescent basin round F between")
w("-- the outer crescent and Beach Drive, crossed by three small bridges (the axis, Marlin Way, Tarpon Way). Every standing")
w("-- node the district's edge needs stays where it stands (avenue 3's five; the five links' inner ends: their slip sides")
w("-- unchanged).")
w("-- THE RELIEF (contract G1, 2026-11-23: no district is flat): the fan rises from the shore to a dune ridge. Beach Drive,")
w("-- avenue 3 and every standing node stay at the sea's level (0; each join level for its first 52 studs); Pearl Lane runs")
w("-- on the ridge (13 .. 17 at its junctions) and over LAGOON WAY's CUTTING on a level bridge at 25: the axis passes under it")
w("-- at 4 with 19 clear, between retaining walls (no junction: the crossing is not in the network); Sea Fan Crescent climbs")
w("-- from avenue 3 to 12 at the axis, round THE RAISED SQUARE (its plaza at 12, the east path a 9.4 % ramp up from avenue")
w("-- 3); the short streets climb over the ridge (Ibis 4 / 13 / 5, Pelican 9 / 17 / 8 ...: hill streets, 6 .. 8 %); the three")
w("-- lagoon bridges are humped (Lagoon Way's to 10.5, Tarpon Way's to 6) and MARLIN WAY's is a sharp crest meant to lift a")
w("-- fast car (8 % in, 8 % out, its run-out marked by white bars). Every junction is a level plateau; between them each")
w("-- street's grade changes at most 3 % per 16 studs (a vertical curve of 12-stud chords). The ground is the layout's own:")
w("-- Z3.ground (from tools/z3b_ground.py: under every deck its bed, under every sidewalk 1.0 under its top, every building")
w("-- on a pad at its door's street level, the courts and lawns relaxed between them).")
w("-- The plan: reports/Z3b_plan.png, Z3b_plan_big.png, Z3b_relief.png; the numbers and checks: reports/Z3b.md; the data is")
w("-- made by tools/z3b_gen.py, z3b_blocks.py and z3b_ground.py and written here by tools/z3b_layout.py (never by hand).")
w("-- 72_district_C.lua builds everything of it that is not a road from W.Z3b.")
w("-- How the chains are made: root MXSouth (laid by 40_roads.lua per chain); node names MXC_F.. (junctions MXC_FJ.. but the")
w("-- two lit ones, which keep the names of the Strip's lit crossings that go, MXC_5506_6050 and MXC_5992_6050; the")
w("-- end-to-end joins MXC_FM..: the region's own prefix, so 45_signals and 60_world treat them as City C's); a road that")
w("-- gives way STARTS at the junction under the other's deck (lowStart, its tuck and junction box by the layout's joint")
w("-- rule: tools/z3b_geom.py); lamps every 240 on the spine, 300 on the others, none over the lagoon.")
LABEL = {"Spine": "the spine", "Outer": "the outer crescent", "Axis": "the axis", "Beach": "Beach Drive"}
_on = [LABEL[k] for k in ("Spine", "Outer", "Axis", "Beach") if k in TSET]
w("-- AI TRAFFIC: W.Z3b.Traffic (%s here): %s carry street traffic" % ("true" if TSET else "false",
                                                                      (", ".join(_on[:-1]) + " and " + _on[-1]) if len(_on) > 1 else (_on[0] if _on else "no street")))
w("-- (variant %s. B is the delivered one: the spine, the outer crescent and Beach Drive. Offline, on src's RoadNetwork as of" % VARIANT)
w("-- 2026-11-23 06:34Z, the traffic planner scheduled every tour in 27 of 30 seeds with it, the same seeds as the flat district")
w("-- (the heights changed nothing), today's network 29, the fallbacks C = the spine and Beach Drive 30 and D = Beach Drive")
w("-- alone 29; tools/z3b_data also holds A = B and the axis. Beach Drive is in every one: it carries on the ring's five links,")
w("-- which would end dead without it. reports/Z3b.md section 6.)")
w("----------------------------------------------------------------------------------------")
w("do")
w("\tlocal Z3 = { Traffic = %s } -- THE SWITCH: true = the district's main streets carry AI traffic" % ("true" if TSET else "false"))
w("\tW.Z3b = Z3")
w("\tZ3.variant = %s" % lstr(VARIANT))
w("\tZ3.F = V3(%s, 0, %s)" % (f2(F[0]), f2(F[1])))
w("\tZ3.seam = { %s }" % flat(seam))
w("\tZ3.prefix = \"MXC_F\"")
w("\tlocal function inPoly(s: { number }, x: number, z: number): boolean")
w("\t\tlocal ins = false")
w("\t\tlocal n = #s // 2")
w("\t\tfor i = 1, n do")
w("\t\t\tlocal j = i % n + 1")
w("\t\t\tlocal ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]")
w("\t\t\tif (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
w("\t\tend")
w("\t\treturn ins")
w("\tend")
w("\tZ3.inPoly = inPoly")
w("\tfunction Z3.inDistrict(x: number, z: number): boolean")
w("\t\treturn inPoly(Z3.seam, x, z)")
w("\tend")

# 1. the chains that go, and their decks (the ground under them is written again by 72's "terrain")
w("\t-- 1. THE CHAINS THAT GO (the grid's streets inside): out of W.Chains; their decks' middle lines kept as Z3.goneSegs")
w("\t-- (ax, az, bx, bz, half) for 72's \"terrain\" (it writes the ground again where a deck went)")
w("\tZ3.gone = { %s }" % ", ".join(lstr(g) for g in Z["gone"]))
STAND = {c["name"]: c for c in D["chains"]}
segs = []
for g in Z["gone"]:
    c = STAND[g]
    pts3 = [(p[0], p[1], p[2]) for p in c["pts"]]
    pts, secs, quads = deck(pts3, c["width"], c.get("trim0"), c.get("trim1"), c.get("lowStart", False))
    for i in range(len(pts) - 1):
        segs += [pts[i][0], pts[i][2], pts[i + 1][0], pts[i + 1][2], c["width"] / 2]
w("\tZ3.goneSegs = { %s }" % ", ".join(f2(v) for v in segs))
w("\tlocal GONE = {}")
w("\tfor _, n in Z3.gone do GONE[n] = true end")
w("\tlocal kept = {}")
w("\tfor _, ch in W.Chains do")
w("\t\tif not GONE[ch.name] then table.insert(kept, ch) end")
w("\tend")
w("\tassert(#W.Chains - #kept == #Z3.gone, \"Z3b: a chain to go is not in the layout\")")
w("\tW.Chains = kept")
# 2. lights
w("\t-- 2. LIGHTS: the Strip's two lit crossings inside no longer stand; the district's two lit junctions (the axis at the")
w("\t-- spine and at the outer crescent) TAKE THEIR NAMES (%s)." % ", ".join("%s, %.0f studs off" % (k["name"], k["moved"]) for k in Z["signals_kept"]))
w("\t-- A junction's place in RoadNetwork.Signals sets its lights' offset and 60_world \"net\" keeps a standing name in its")
w("\t-- place, so no light anywhere changes its timing. Gone / new: none.")
w("\tZ3.signalsGone = { %s }" % ", ".join(lstr(s) for s in Z["signals_gone"]))
w("\tZ3.signalsNew = { %s }" % ", ".join(lstr(s) for s in Z["signals_new"]))
w("\tZ3.signalsKept = { %s }" % ", ".join(lstr(k["name"]) for k in Z["signals_kept"]))
w("\tlocal sig = {}")
w("\tfor _, n in W.Signals do")
w("\t\tif not table.find(Z3.signalsGone, n) then table.insert(sig, n) end")
w("\tend")
w("\tassert(#W.Signals - #sig == #Z3.signalsGone, \"Z3b: a junction with lights to go is not in the list\")")
w("\tfor _, n in Z3.signalsKept do assert(table.find(sig, n), \"Z3b: a lit name to keep is not in the list: \" .. n) end")
w("\tfor _, n in Z3.signalsNew do table.insert(sig, n) end")
w("\tW.Signals = sig")
# 3. the new chains
w("\t-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr may carry traffic (Z3.Traffic), p points (x, z), y their node")
w("\t-- heights (the deck's top 0.4 over), nd nodes, t0 / t1 trims, low lowStart, j junction marks (point index, half), s0 / s1")
w("\t-- stop lines, wd widths (the spine's throats), lg lamp gaps (studs along: none over the lagoon), ls lamp step, lab the")
w("\t-- map's name")
w("\tlocal CH = {")
for ch in Z["chains"]:
    tr = ch["street"] in TSET
    parts = ['n = %s' % lstr(ch["name"]), "w = %d" % ch["width"], "l = %d" % ch["lanes"], "sp = %d" % ch["speed"]]
    if tr:
        parts.append("tr = true")
    parts.append("lab = %s" % lstr(ch["label"]))
    if ch.get("trim0") is not None:
        parts.append("t0 = %s" % f2(ch["trim0"]))
    if ch.get("trim1") is not None:
        parts.append("t1 = %s" % f2(ch["trim1"]))
    if ch.get("lowStart"):
        parts.append("low = true")
    if ch.get("stop0"):
        parts.append("s0 = true")
    if ch.get("stop1"):
        parts.append("s1 = true")
    marks = []
    for m in ch["junctions"]:
        marks += [str(m["i"]), f2(m["half"])]
    parts.append("j = { %s }" % ", ".join(marks))
    if ch.get("widths"):
        parts.append("wd = { %s }" % ", ".join(f2(x) for x in ch["widths"]))
    if ch.get("lampGaps"):
        parts.append("lg = { %s }" % ", ".join("%s, %s" % (f2(g[0]), f2(g[1])) for g in ch["lampGaps"]))
    parts.append("ls = %d" % ch["lampStep"])
    parts.append("nd = { %s }" % ", ".join(lstr(n) for n in ch["nodes"]))
    parts.append("p = { %s }" % flat(ch["pts"]))
    parts.append("y = { %s }" % ", ".join(("%.3f" % v).rstrip("0").rstrip(".") if abs(v) > 1e-9 else "0" for v in ch["ys"]))
    w("\t\t{ %s }," % ", ".join(parts))
w("\t}")
w("\tZ3.chains, Z3.names = {}, {}")
w("\tfor _, c in CH do")
w("\t\tlocal pts = {}")
w("\t\tfor i = 1, #c.p, 2 do table.insert(pts, V3(c.p[i], c.y[(i + 1) // 2], c.p[i + 1])) end")
w("\t\tassert(#pts == #c.nd and #c.y == #c.nd, \"Z3b: \" .. c.n .. \": points, heights and nodes differ\")")
w("\t\tlocal js = {}")
w("\t\tfor i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end")
w("\t\tlocal gaps = nil")
w("\t\tif c.lg then")
w("\t\t\tgaps = {}")
w("\t\t\tfor i = 1, #c.lg, 2 do table.insert(gaps, { c.lg[i], c.lg[i + 1] }) end")
w("\t\tend")
w("\t\tlocal ch = { name = c.n, kind = \"road\", width = c.w, lanes = c.l, speed = c.sp, root = ROOT, district = \"CityC\",")
w("\t\t\ttraffic = if c.tr then Z3.Traffic else false, lampStep = c.ls, lampGaps = gaps, pts = pts, nodes = c.nd,")
w("\t\t\ttrim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd }")
w("\t\ttable.insert(W.Chains, ch)")
w("\t\ttable.insert(Z3.chains, c.n)")
w("\t\ttable.insert(Z3.names, { c.n, c.lab })")
w("\tend")
# junctions
w("\t-- the district's junctions: name, x, z, kind (cross | tee), the street that runs through, lit, height (each a level")
w("\t-- plateau: the crossing street's width and sidewalks and 6 more each way)")
w("\tZ3.junctions = {")
for j in Z["junctions"]:
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s }," % (lstr(j["name"]), f2(j["p"][0]), f2(j["p"][1]), lstr(j["kind"]), lstr(j["through"]),
                                             "true" if j["lit"] else "false", f2(j["y"])))
w("\t}")
# the crossing with no junction
w("\t-- THE UNDERPASS (no junction): Pearl Lane over Lagoon Way at 25 over 4 (19 clear under its deck); Z3.cut: the cutting's")
w("\t-- walls (the axis's sidewalks' inner edges, edge off its middle line, wall thick), between radii r0 .. r1 from F")
CUT = B["cut"]
w("\tZ3.cut = { r0 = %s, r1 = %s, edge = %s, wall = %s, rl = %s, laneY = %s, axisY = %s }" % (f2(CUT["r0"]), f2(CUT["r1"]), f2(CUT["edge"]), f2(CUT["wall"]),
                                                                                   f2(Z["RL"]), f2(Z["relief"]["lane_bridge"]["y"]), f2(Z["relief"]["axis_cut"]["y"])))
# 4. the lagoon
w("\t-- 4. THE LAGOON: a crescent round F at radius r, +-span degrees (0 = due west), its ends round; from its middle line out")
w("\t-- to `water` the water's surface (y -3, the sea's), the floor at `bed` within `floor`, sand banks up to the plain (-0.2)")
w("\t-- at `half` (the bank's top: the lots and walks end there)")
w("\tZ3.lagoon = { r = %s, half = %s, water = %s, floor = %s, span = %s, bed = %s }" % (f2(LAG["r"]), f2(LAG["half"]), f2(LAG["water"]), f2(LAG["floor"]), f2(LAG["span"]), f2(LAG["bed"])))
w("\tfunction Z3.lagoonDist(x: number, z: number): number")
w("\t\tlocal dx, dz = Z3.F.X - x, Z3.F.Z - z")
w("\t\tlocal r = math.sqrt(dx * dx + dz * dz)")
w("\t\tlocal t = math.deg(math.atan2(dz, dx))")
w("\t\tlocal G = Z3.lagoon")
w("\t\tif math.abs(t) <= G.span then return math.abs(r - G.r) end")
w("\t\tlocal a = math.rad(if t > 0 then G.span else -G.span)")
w("\t\tlocal ex, ez = Z3.F.X - G.r * math.cos(a), Z3.F.Z - G.r * math.sin(a)")
w("\t\treturn math.sqrt((x - ex) ^ 2 + (z - ez) ^ 2)")
w("\tend")
w("\t-- the lagoon's ground at distance d from its middle line (nil: not the lagoon's)")
w("\tfunction Z3.lagoonGround(d: number): number?")
w("\t\tlocal G = Z3.lagoon")
w("\t\tif d >= G.half then return nil end")
w("\t\tif d >= G.water then return W.SURF + (W.SEA - W.SURF) * (G.half - d) / (G.half - G.water) end")
w("\t\tif d >= G.floor then return W.SEA + (G.bed - W.SEA) * (G.water - d) / (G.water - G.floor) end")
w("\t\treturn G.bed")
w("\tend")
# 5. the ground: tools/z3b_ground.py's columns, packed (heights in tenths, a column's first absolute and then the change
# from the one before, runs of no change as one mark; materials as runs)
ALPHA = "".join(chr(c) for c in range(33, 127) if chr(c) not in '"\\')
assert len(ALPHA) == 92
GX0, GX1, GZ0, GZ1 = G["box"]
GNX, GNZ = G["nx"], G["nz"]
Hq = [int(round(v * 10)) for v in G["h"]]
IND = G["in"]
MATS_ = G["mat"]
k0s, ns, hs, ms = [], [], [], []
for i in range(GNX):
    ks = [k for k in range(GNZ) if IND[i * GNZ + k] == "1"]
    if not ks:
        k0s.append(0)
        ns.append(0)
        continue
    k0, k1 = ks[0], ks[-1]
    assert ks == list(range(k0, k1 + 1)), "a column of the district in two runs"
    k0s.append(k0)
    ns.append(k1 - k0 + 1)
    vals = [Hq[i * GNZ + k] for k in range(k0, k1 + 1)]
    out = []
    v0 = vals[0] + 1000
    assert 0 <= v0 < 92 * 92
    out.append(ALPHA[82] + ALPHA[v0 // 92] + ALPHA[v0 % 92])
    prev = vals[0]
    j = 1
    while j < len(vals):
        d = vals[j] - prev
        if d == 0:
            r = 1
            while j + r < len(vals) and vals[j + r] == prev and r < 93:
                r += 1
            if r >= 2:
                out.append(ALPHA[81] + ALPHA[r - 2])
            else:
                out.append(ALPHA[40])
            j += r
            continue
        if -40 <= d <= 40:
            out.append(ALPHA[d + 40])
        else:
            v = vals[j] + 1000
            assert 0 <= v < 92 * 92
            out.append(ALPHA[82] + ALPHA[v // 92] + ALPHA[v % 92])
        prev = vals[j]
        j += 1
    hs.append("".join(out))
    run = []
    mcol = [MATS_[i * GNZ + k] for k in range(k0, k1 + 1)]
    j = 0
    while j < len(mcol):
        r = 1
        while j + r < len(mcol) and mcol[j + r] == mcol[j] and r < 92:
            r += 1
        run.append(mcol[j] + ALPHA[r - 1])
        j += r
    ms.append("".join(run))
HSTR, MSTR = "".join(hs), "".join(ms)
w("\t-- 5. THE GROUND (W.height asks this first): the district's own, on its voxel columns (4 studs: x = x0 + 4 i + 2, z = z0")
w("\t-- + 4 k + 2), from tools/z3b_ground.py: under every new deck its bed (the node height - 1.4), under every sidewalk 1.0 under")
w("\t-- its top, under every building its pad (its door's street level - 0.2), the plaza at 12, the lagoon's basin; the lawns,")
w("\t-- courts, banks and verges relaxed between (Laplace's equation: no step); the cutting's floor does not pull the land")
w("\t-- beside it (its walls stand there). Packed: per column of x its first z column (k0) and count (n); the heights in")
w("\t-- tenths: a mark of 82 and two digits = the value + 1000, a mark of 81 and a digit = that many + 2 of no change, any other")
w("\t-- = the change + 40 (digits: the 92 printable characters from '!' but the quote and the backslash); the materials as")
w("\t-- runs (a letter: P Pavement, G Grass, S Sand, D Ground, C Cobblestone (the courts), A Asphalt (the car parks), R Rock (a")
w("\t-- bank steeper than 0.8 : 1); a digit: the run - 1). The courts and car parks are this ground, paved: no part.")
w("\tZ3.grid = { x0 = %d, z0 = %d, nx = %d, nz = %d }" % (GX0, GZ0, GNX, GNZ))
w("\tZ3.grid.k0 = { %s }" % ", ".join(str(k) for k in k0s))
w("\tZ3.grid.n = { %s }" % ", ".join(str(n) for n in ns))
w("\tZ3.grid.h = \"%s\"" % HSTR)
w("\tZ3.grid.m = \"%s\"" % MSTR)
w("\tdo")
w("\t\tlocal A = {}")
w("\t\tlocal alpha = \"%s\"" % ALPHA)
w("\t\tfor i = 1, #alpha do A[string.byte(alpha, i)] = i - 1 end")
w("\t\tlocal g = Z3.grid")
w("\t\tlocal H, M = table.create(g.nx), table.create(g.nx)")
w("\t\tlocal hp, mp = 1, 1")
w("\t\tlocal hs, ms = g.h, g.m")
w("\t\tfor i = 1, g.nx do")
w("\t\t\tlocal n = g.n[i]")
w("\t\t\tlocal col, mc = table.create(n), table.create(n)")
w("\t\t\tlocal v = 0")
w("\t\t\twhile #col < n do")
w("\t\t\t\tlocal c = A[string.byte(hs, hp)]")
w("\t\t\t\thp += 1")
w("\t\t\t\tif c == 82 then")
w("\t\t\t\t\tv = A[string.byte(hs, hp)] * 92 + A[string.byte(hs, hp + 1)] - 1000")
w("\t\t\t\t\thp += 2")
w("\t\t\t\t\ttable.insert(col, v)")
w("\t\t\t\telseif c == 81 then")
w("\t\t\t\t\tfor _ = 1, A[string.byte(hs, hp)] + 2 do table.insert(col, v) end")
w("\t\t\t\t\thp += 1")
w("\t\t\t\telse")
w("\t\t\t\t\tv += c - 40")
w("\t\t\t\t\ttable.insert(col, v)")
w("\t\t\t\tend")
w("\t\t\tend")
w("\t\t\twhile #mc < n do")
w("\t\t\t\tlocal letter = string.sub(ms, mp, mp)")
w("\t\t\t\tfor _ = 1, A[string.byte(ms, mp + 1)] + 1 do table.insert(mc, letter) end")
w("\t\t\t\tmp += 2")
w("\t\t\tend")
w("\t\t\tassert(#col == n and #mc == n, \"Z3b: the ground's column \" .. i .. \" does not unpack\")")
w("\t\t\tH[i], M[i] = col, mc")
w("\t\tend")
w("\t\tassert(hp == #hs + 1 and mp == #ms + 1, \"Z3b: the ground does not unpack to its end\")")
w("\t\tg.H, g.M = H, M")
w("\tend")
w("\tlocal NAME = { P = \"Pavement\", G = \"Grass\", S = \"Sand\", D = \"Ground\", C = \"Cobblestone\", A = \"Asphalt\", R = \"Rock\" }")
w("\tlocal PLAIN = { Cobblestone = \"Pavement\", Asphalt = \"Pavement\" } -- (W.height's names: the ones City 2's 20_terrain.lua knows)")
w("\t-- the column (i, k) of the district holding (x, z), or nil")
w("\tlocal function cell(i: number, k: number): number?")
w("\t\tlocal g = Z3.grid")
w("\t\tif i < 1 or i > g.nx then return nil end")
w("\t\tlocal kk = k - g.k0[i]")
w("\t\tif kk < 1 or kk > g.n[i] then return nil end")
w("\t\treturn g.H[i][kk] / 10")
w("\tend")
w("\t-- the ground at (x, z): its height between the four column middles round it (each that is the district's), and the")
w("\t-- nearest column's material (fine: Cobblestone, Asphalt; W.height gets Pavement for those); nil outside the district")
w("\tfunction Z3.groundFine(x: number, z: number): (number?, string?)")
w("\t\tlocal g = Z3.grid")
w("\t\tif not Z3.inDistrict(x, z) then return nil, nil end")
w("\t\tlocal fx, fz = (x - g.x0 - 2) / 4, (z - g.z0 - 2) / 4")
w("\t\tlocal i0, k0 = math.floor(fx), math.floor(fz)")
w("\t\tlocal u, v = fx - i0, fz - k0")
w("\t\tlocal sum, wsum = 0, 0")
w("\t\tfor _, c in { { 0, 0, (1 - u) * (1 - v) }, { 1, 0, u * (1 - v) }, { 0, 1, (1 - u) * v }, { 1, 1, u * v } } do")
w("\t\t\tlocal h = cell(i0 + c[1] + 1, k0 + c[2] + 1)")
w("\t\t\tif h and c[3] > 1e-9 then")
w("\t\t\t\tsum += h * c[3]")
w("\t\t\t\twsum += c[3]")
w("\t\t\tend")
w("\t\tend")
w("\t\tlocal ni, nk = math.floor(fx + 0.5) + 1, math.floor(fz + 0.5) + 1")
w("\t\tlocal hn = cell(ni, nk)")
w("\t\tif wsum < 1e-9 then")
w("\t\t\tif not hn then return nil, nil end")
w("\t\t\tsum, wsum = hn, 1")
w("\t\tend")
w("\t\tlocal m = \"Grass\"")
w("\t\tif hn then m = NAME[g.M[ni][nk - g.k0[ni]]] or \"Grass\" end")
w("\t\treturn sum / wsum, m")
w("\tend")
w("\tfunction Z3.ground(x: number, z: number): (number?, string?)")
w("\t\tlocal h, m = Z3.groundFine(x, z)")
w("\t\tif not h then return nil, nil end")
w("\t\treturn h, PLAIN[m :: string] or m")
w("\tend")
# the new decks' and the gone decks' gap (for 72's terrain mask)
w("\t-- how far (x, z) is from the edge of a deck that went (Z3.goneSegs); 72's \"terrain\" writes the ground again within 4")
w("\tlocal GB = {}")
w("\tfor i = 1, #Z3.goneSegs, 5 do")
w("\t\tlocal s = { ax = Z3.goneSegs[i], az = Z3.goneSegs[i + 1], bx = Z3.goneSegs[i + 2], bz = Z3.goneSegs[i + 3], full = Z3.goneSegs[i + 4] }")
w("\t\tfor gx = math.floor((math.min(s.ax, s.bx) - s.full - 48) / 128), math.floor((math.max(s.ax, s.bx) + s.full + 48) / 128) do")
w("\t\t\tfor gz = math.floor((math.min(s.az, s.bz) - s.full - 48) / 128), math.floor((math.max(s.az, s.bz) + s.full + 48) / 128) do")
w("\t\t\t\tlocal key = gx * 4096 + gz")
w("\t\t\t\tGB[key] = GB[key] or {}")
w("\t\t\t\ttable.insert(GB[key], s)")
w("\t\t\tend")
w("\t\tend")
w("\tend")
w("\tfunction Z3.goneGap(x: number, z: number): number")
w("\t\tlocal list = GB[math.floor(x / 128) * 4096 + math.floor(z / 128)]")
w("\t\tif not list then return math.huge end")
w("\t\tlocal best = math.huge")
w("\t\tfor _, s in list do")
w("\t\t\tlocal dx, dz = s.bx - s.ax, s.bz - s.az")
w("\t\t\tlocal u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)")
w("\t\t\tbest = math.min(best, math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2) - s.full)")
w("\t\tend")
w("\t\treturn best")
w("\tend")
# 6. what stands
SQ = B["square"]
bs = SQ["bandshell"]
w("\t-- 6. WHAT STANDS (72_district_C.lua builds it). BLOCKS: id, kind, lot (inside the sidewalks)")
w("\tZ3.blocks = {")
for b in B["blocks"]:
    w("\t\t{ id = %s, kind = %s, lot = { %s } }," % (lstr(b["id"]), lstr(b["kind"]), flat(b["lot"]) if b["lot"] else ""))
w("\t}")
w("\t-- the sidewalks: each piece's kerb k0 k1 and inner l1 l0, its top at its two mitred ends (h0 at k0 / l0, h1 at k1 / l1:")
w("\t-- 0.8 over its street's node height there; level across each end, a box between them climbing, a right-angled end")
w("\t-- piece level: no step at any joint), its thickness (2, or down to 0.3 into the ground at its inner edge where its lot")
w("\t-- falls away: its own retaining wall); b = a bridge's walk (over the lagoon or the cutting: its inner edge gets the")
w("\t-- parapet, nothing under it)")
w("\tZ3.walks = {")
for wq, th in zip(B["walks"], G["walk_th"]):
    w("\t\t{ %s, %s, %s, %s%s }," % (flat(wq["q"]), f2(wq["h"][0]), f2(wq["h"][1]), f2(th), ", b = true" if wq["bridge"] else ""))
w("\t}")
w("\t-- the pavings (courts, yards, car parks): the ground itself, paved (Z3.ground's Cobblestone and Asphalt): their kind and")
w("\t-- block, for the count; the car parks' bays (a, b of each line) are painted on that ground where a ray finds it")
w("\tZ3.pavings = {")
for pv in B["pavings"]:
    w("\t\t{ kind = %s, block = %s }," % (lstr(pv["kind"]), lstr(pv["block"])))
w("\t}")
w("\tZ3.bays = { %s }" % ", ".join("%s, %s, %s, %s" % (f2(b["a"][0]), f2(b["a"][1]), f2(b["b"][0]), f2(b["b"][1])) for b in B["bays"]))
w("\t-- the pool decks: centre, front (the hotel's way), deck width / depth, pool width / depth, the ground under the deck")
w("\t-- (its hotel's pad: the deck's top 0.8 over it)")
w("\tZ3.pools = {")
for pl in B.get("pools", []):
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s, %s, %s }," % (f2(pl["c"][0]), f2(pl["c"][1]), f2(pl["f"][0]), f2(pl["f"][1]), f2(pl["w"]), f2(pl["d"]),
                                                     f2(pl["pool"][0]), f2(pl["pool"][1]), f2(pl["y"])))
w("\t}")
w("\t-- the buildings (57_fill's catalogue): id, model, scale, centre x, z, front x, z, width, depth, height, block, group, kind,")
w("\t-- PAD (its base: its door's street level - 0.2, level; where the ground under it is lower its foundation reaches down)")
w("\t-- (each at its proper scale: a Pack design x0.62 or more, a Prefab x0.9 or more: the assert after the list)")
w("\tZ3.buildings = {")
for i, bd in enumerate(B["buildings"]):
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s }," % (lstr("CF_%03d" % (i + 1)), lstr(bd["model"]), ("%.4f" % bd["scale"]).rstrip("0"),
                                                                         f2(bd["c"][0]), f2(bd["c"][1]), ("%.4f" % bd["f"][0]), ("%.4f" % bd["f"][1]), f2(bd["w"]), f2(bd["d"]),
                                                                         f2(bd["h"]), lstr(bd["block"]), lstr(bd["group"]), lstr(bd["kind"]), f2(bd["y"])))
w("\t}")
w("\tZ3.leastScale = { Pack = 0.62, Prefab = 0.9 }")
w("\tfor _, b in Z3.buildings do")
w("\t\tassert(Z3.leastScale[b[13]] and b[3] >= Z3.leastScale[b[13]] - 1e-6, \"Z3b: building \" .. b[1] .. \" under its proper scale\")")
w("\tend")
w("\t-- the palms: x, z (the lawns, the square, the lagoon's banks, the lido, the verges)")
w("\tZ3.trees = { %s }" % ", ".join("%s, %s" % (f2(t["p"][0]), f2(t["p"][1])) for t in B["trees"]))
w("\t-- the kerb palms: x, z on a sidewalk, the way to its street (ax, az), the sidewalk's top there (its ground): 72 drops one")
w("\t-- that reaches over the lanes")
w("\tZ3.kerb = { %s }" % ", ".join("%s, %s, %s, %s, %s" % (f2(k["p"][0]), f2(k["p"][1]), f2(k["toward"][0]), f2(k["toward"][1]), f2(k["y"])) for k in B["kerb"]))
w("\t-- the props (each a unit the breakables pass knows): kind (lamp | bench | umbrella), x, z, facing x, z, and on the plaza its")
w("\t-- top (its ground; elsewhere the layout's ground)")
w("\tZ3.props = {")
for pp in B["props"]:
    w("\t\t{ %s, %s, %s, %s, %s%s }," % (lstr(pp["kind"]), f2(pp["p"][0]), f2(pp["p"][1]), f2(pp["face"][0]), f2(pp["face"][1]),
                                       (", " + f2(pp["y"])) if pp.get("y") is not None else ""))
w("\t}")
w("\t-- THE RAISED SQUARE (the fan's square inside the spine, furnished, its plaza at the crescent's crest, y): its middle,")
w("\t-- the plaza's and the fountain's radii, the paths (a at the plaza's rim, b at a sidewalk, width, the ground at a and at b:")
w("\t-- each a ramp, the east one from avenue 3 the car's way up), the bandshell (centre, front, width, depth)")
w("\tZ3.square = { x = %s, z = %s, y = %s, plaza = %s, fountain = %s, paths = { %s }," % (f2(SQ["c"][0]), f2(SQ["c"][1]), f2(SQ["y"]), f2(SQ["plaza"]), f2(SQ["fountain"]),
                                                                                       ", ".join("{ %s, %s, %s, %s, %s, %s, %s }" % (f2(p["a"][0]), f2(p["a"][1]), f2(p["b"][0]), f2(p["b"][1]), f2(p["w"]), f2(p["ya"]), f2(p["yb"])) for p in SQ["paths"])))
w("\t\tbandshell = { x = %s, z = %s, fx = %s, fz = %s, w = %s, d = %s } }" % (f2(bs["c"][0]), f2(bs["c"][1]), f2(bs["f"][0]), f2(bs["f"][1]), f2(bs["w"]), f2(bs["d"])))
w("\t-- the bridges: the chain, its stretch over the lagoon (a, b on its middle line), deck width; its piers' rows (x, z, the")
w("\t-- node height of its deck there: the pier's top 1.6 under it)")
w("\tZ3.bridges = {")
for br in B["bridges"]:
    w("\t\t{ chain = %s, ax = %s, az = %s, bx = %s, bz = %s, width = %s, piers = { %s } }," % (
        lstr(br["chain"]), f2(br["a"][0]), f2(br["a"][1]), f2(br["b"][0]), f2(br["b"][1]), f2(br["width"]),
        ", ".join("%s, %s, %s" % (f2(pp["p"][0]), f2(pp["p"][1]), f2(pp["y"])) for pp in br["piers"])))
w("\t}")
w("\t-- THE CUTTING's retaining walls: each piece a box whose top runs from a to b (x, top, z: its middle line, the wall's")
w("\t-- face on the axis sidewalk's inner edge, `thick` into the land), `height` deep from its higher end (to 2.2 under the")
w("\t-- sidewalk): 3.2 over the land (a parapet) or, under Pearl Lane's bridge, up to its deck's or its walk's underside")
w("\tZ3.walls = {")
for wl in G["walls"]:
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s, %s }," % (f2(wl["a"][0]), f2(wl["a"][1]), f2(wl["a"][2]), f2(wl["b"][0]), f2(wl["b"][1]), f2(wl["b"][2]),
                                                 f2(wl["thick"]), f2(wl["height"])))
w("\t}")
w("\t-- the underpass's lamps: on the walls' faces under the bridge (x, y, z, facing x, z): 4 lights")
w("\tZ3.lamps = { %s }" % ", ".join("{ %s, %s, %s, %s, %s }" % (f2(l["p"][0]), f2(l["p"][1]), f2(l["p"][2]), f2(l["face"][0]), f2(l["face"][2])) for l in G["lamps"]))
w("\t-- THE JUMP's run-out: white bars across Marlin Way's deck past its crest each way (x, y, z of each end: on the deck's top)")
w("\tZ3.marks = { %s }" % ", ".join("{ %s, %s, %s, %s, %s, %s }" % (f2(m["a"][0]), f2(m["a"][1]), f2(m["a"][2]), f2(m["b"][0]), f2(m["b"][1]), f2(m["b"][2])) for m in B["marks"]))
w("\t-- Sea Fan's look: the walls (pastel Art Deco: coral, mint, sky, lemon, shell white, peach, lilac, flamingo), the trim")
w("\tZ3.look = { walls = { { 246, 148, 130 }, { 156, 222, 196 }, { 150, 202, 238 }, { 248, 226, 150 }, { 248, 244, 236 }, { 255, 196, 156 },")
w("\t\t{ 204, 186, 236 }, { 255, 170, 196 } }, trim = { 252, 250, 244 }, accent = { 32, 170, 178 } }")
w("\t-- where a player stands in Sea Fan (90_check.lua \"count\")")
sq = SQ["c"]
mid_lag = (F[0] - LAG["r"], F[1])
w("\tZ3.spots = { { \"Sea Fan Square\", V3(%s, 0, %s) }, { \"the lagoon's middle\", V3(%s, 0, %s) }, { \"the hotel row\", V3(5980, 0, 5000) } }" % (
    f2(sq[0]), f2(sq[1]), f2(mid_lag[0]), f2(mid_lag[1])))
w("end")
w("")
BLOCK = "\n".join(L) + "\n"

anchor = "----------------------------------------------------------------------------------------\n-- WHERE A DECK IS"
assert text.count(anchor) == 1
text2 = text.replace(anchor, BLOCK + anchor)
# W.height: the district's ground first
h_old = "\tlocal d = W.sdf(x, z)\n\tif d <= 0 then\n\t\tif W.roadGap(x, z) < -5 then return W.SURF - 1.2, \"Ground\" end\n"
assert text2.count(h_old) == 1
h_new = ("\tlocal d = W.sdf(x, z)\n\tif d <= 0 then\n\t\tlocal zh, zm = W.Z3b.ground(x, z) -- (contract Z3b: Sea Fan's own ground, its relief: W.Z3b.grid)\n"
         "\t\tif zh then return zh, zm :: string end\n\t\tif W.roadGap(x, z) < -5 then return W.SURF - 1.2, \"Ground\" end\n")
text2 = text2.replace(h_old, h_new)
# the places and the road names
tail = "return W\n"
assert text2.endswith(tail)
add_lines = ("-- (contract Z3b) Sea Fan's places and its streets' names\n"
             "for _, s in W.Z3b.spots do table.insert(W.Spots, s) end\n"
             "for _, r in W.Z3b.names do table.insert(W.Map.roads, r) end\n")
text2 = text2[: -len(tail)] + add_lines + tail
# the file's own header: what it is
head_old = "-- map-expansion/layouts/south.lua (layout.lua's region \"south\""
assert text2.startswith(head_old)
text2 = ("-- map-expansion/layouts/south_z3b.lua (contract Z3b, 2026-11-23): layouts/south.lua as built with Coral Key's west re-laid\n"
         "-- (the block CONTRACT Z3b, written by tools/z3b_layout.py). To build it, copy it over layouts/south.lua (keep the built one\n"
         "-- as pre/Z3b/layouts/south.lua): reports/Z3b.md has the order.\n") + text2
with open(DST, "w", encoding="utf-8", newline="\n") as fh:
    fh.write(text2)
b2 = text2.encode("utf-8")
print("wrote %s: %d bytes (the block %d), SHA-256 %s, variant %s" % (DST, len(b2), len(BLOCK.encode("utf-8")), hashlib.sha256(b2).hexdigest().upper(), VARIANT))
