r"""tools/z1c_layout.py (contract Z1c, 2026-11-23): writes layouts/west_z1c.lua = today's layouts/west.lua (as built: the flat
Bowline, traffic variant B; kept byte for byte as pre/Z1c/layouts/west.lua) with its block "CONTRACT Z1b" replaced by the
block "CONTRACT Z1c" (the revised district: the same seams and old-grid removals, the chains WITH THEIR HEIGHTS and the
Chandler bridge, the blocks on their levels, sidewalks, walls, abutments, pavings, buildings at the game's scale, trees,
benches, bays, and the district's own GROUND: W.Z1c.groundAt, tools/z1c_ground.py's rules), W.height asking it first
inside the seams, and the layout's own deck check told of the bridge (W.Z1c.overpasses). Never edit the .lua by hand.
    python -I tools/z1c_layout.py
"""
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.dirname(HERE)
DATA = os.path.join(HERE, "z1c_data")
SRC = os.path.join(MX, "pre", "Z1c", "layouts", "west.lua")
OUT = os.path.join(MX, "layouts", "west_z1c.lua")
R = json.load(open(os.path.join(DATA, "z1c_roads.json")))
B = json.load(open(os.path.join(DATA, "z1c_blocks.json")))
F = json.load(open(os.path.join(DATA, "z1c_fill.json")))
KREAL = {r["name"]: r for r in json.load(open(os.path.join(DATA, "kit_real.json")))}
Z = json.load(open(os.path.join(HERE, "z1b_data", "z1b_district.json")))

text = open(SRC, "rb").read().decode("utf-8")
assert "\r" not in text
sha_src = hashlib.sha256(text.encode("utf-8")).hexdigest().upper()


def f2(v):
    s = "%.2f" % v
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def f3(v):
    s = "%.3f" % v
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def flat(pts, fmt=f2):
    return ", ".join("%s, %s" % (fmt(p[0]), fmt(p[1])) for p in pts)


# ------------------------------------------------------------------------------------------------- the block
a = text.index("----------------------------------------------------------------------------------------\n-- CONTRACT Z1b (")
e0 = text.index("\tZB.spots = { { \"Bowline's middle (Z1b)\"", a)
e = text.index("\nend\n", e0) + len("\nend\n")
old_block = text[a:e]
# its first part (the seams, the old grid's chains out, the avenues cut, the lights gone) stays, with ZB named ZC
k4 = old_block.index("\t-- 4. THE NEW CHAINS")
first = old_block[:k4]
first = first.replace("local ZB = { Traffic = true } -- THE SWITCH: true = the district's main streets carry AI traffic",
                      "local ZC = { Traffic = true } -- THE SWITCH: true = the district's main streets carry AI traffic (variant B)")
first = first.replace("W.Z1b = ZB", "W.Z1c = ZC")
first = first.replace("ZB.", "ZC.")
first = first.replace('"Z1b: ', '"Z1c: ')
head_end = first.index("do\n")
hdr = """----------------------------------------------------------------------------------------
-- CONTRACT Z1c (2026-11-23, contracts/Z1c_bowline_relief.md): BOWLINE REVISED: THE SAME DISTRICT (Neon Harbor's
-- south-west inside the same SEAMS, the same street plan, names, block kinds, the five-way and its triangular square)
-- WITH REAL HEIGHT AND ITS BUILDINGS AT THE GAME'S SCALE. It replaces contract Z1b's flat block (the flat Bowline as built
-- this morning: pre/Z1c/layouts/west.lua); the old grid's chains go as they went then.
--   THE BLUFF: the land north-west of Broadway rises from the seams (0) to a crest of 22 on Chandler Avenue at Linden Row;
--     Rigging Row, Linden Row, Mill Street, Cooper Street and Grove Avenue's north half are hill streets over it.
--   BROADWAY keeps its line AND its level (0 all along: the quest BROADWAY's gates stand where they stand) and runs along
--     the bluff's foot; it passes UNDER THE CHANDLER BRIDGE: Chandler Avenue crosses over it at 24 (22 clear), no
--     junction there (MXWT_J01 is a plain node of Broadway's now), an abutment on each side.
--   THE CHANDLER RAMP: Chandler Avenue comes down from the bridge on an embankment between walls to Wharf Street (0).
--   THE BASIN south-east of Broadway: Wharf Street and Quay Street dip to -5 / -5.5 round Grove Avenue's south half;
--     THE MARKET, the yard between them, sunk to -12 behind walls, a ramp down from Grove Avenue.
--   THE QUARTERDECK: the triangular square at the five-way raised to +6 behind its walls (the hill streets meet it at its
--     level), THE CAPSTAN on it.
-- Every junction a level plateau; between them each street's grade changes 0.25 % a stud at most (vertical curves of
-- chords of 11 or less); streets 8 % at most, lanes 10 %; every seam leg level for 60. Every block's lot levelled (one
-- level or two to four terraces cut square to its long axis); where a lot meets its street more than 1 off: a paved bank
-- (the lot higher, by 3.5 at most), the sidewalk thickened down (the lot lower, by 3 at most) or a retaining wall (6
-- thick, solid, a Model per run in Map.MXBuildings.DistrictNH: the ride-wall pass measures each).
-- The plan: reports/Z1c_plan.png, Z1c_relief.png; the numbers and checks: reports/Z1c.md; the data is made by
-- tools/z1c_roads.py, z1c_blocks.py (+ z1c_levels.py), z1c_fill.py and written here by tools/z1c_layout.py (never by hand).
-- 72_district_NH.lua (revised) builds everything of it that is not a road from W.Z1c.
-- AI TRAFFIC: W.Z1c.Traffic (true: variant B, as built this morning: Broadway, Mill Street, Quay Street and all of
-- Chandler Avenue carry street traffic); no traffic edge under 6.
----------------------------------------------------------------------------------------
"""
first = hdr + first[head_end:]

L = []


def w(s=""):
    L.append(s)


w("\t-- 4. THE FLAT BOWLINE's own chains (\"clear\" takes their road folders out of Map.Roads.MXWest; \"undo\" puts them back)")
w("\tZC.flat = { %s }" % ", ".join('"%s"' % c["name"] for c in Z["chains"]))
w("\t-- 5. THE NEW CHAINS WITH THEIR HEIGHTS: n name, w width, l lanes, sp speed, tr may carry traffic (ZC.Traffic), lab the map's")
w("\t-- name, p points (x, y, z: y the node line's height), nd nodes, t0 / t1 trims, low lowStart, j junction marks (point, half),")
w("\t-- s0 / s1 stop lines, wd widths, lg lamp gaps (studs along, from the trimmed start)")
w("\tlocal CH = {")
for c in R["chains"]:
    parts = ['n = "%s"' % c["name"], "w = %d" % c["width"], "l = %d" % c["lanes"], "sp = %d" % c["speed"]]
    if c["traffic"]:
        parts.append("tr = true")
    parts.append('lab = "%s"' % c["label"])
    if c.get("trim0") is not None:
        parts.append("t0 = %s" % f2(c["trim0"]))
    if c.get("trim1") is not None:
        parts.append("t1 = %s" % f2(c["trim1"]))
    if c.get("lowStart"):
        parts.append("low = true")
    if c.get("stop0"):
        parts.append("s0 = true")
    if c.get("stop1"):
        parts.append("s1 = true")
    parts.append("j = { %s }" % ", ".join("%d, %s" % (j["i"], f2(j["half"])) for j in c["junctions"]))
    if c.get("widths"):
        parts.append("wd = { %s }" % ", ".join(f2(v) for v in c["widths"]))
    if c.get("lampGaps"):
        parts.append("lg = { %s }" % ", ".join("%s, %s" % (f2(g[0]), f2(g[1])) for g in c["lampGaps"]))
    parts.append("nd = { %s }" % ", ".join('"%s"' % n for n in c["nodes"]))
    parts.append("p = { %s }" % ", ".join("%s, %s, %s" % (f2(p[0]), f2(p[1]), f2(p[2])) for p in c["pts"]))
    w("\t\t{ " + ", ".join(parts) + " },")
w("\t}")
w("""	ZC.chains, ZC.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end
		assert(#pts == #c.nd, "Z1c: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local lg = nil
		if c.lg then
			lg = {}
			for i = 1, #c.lg, 2 do table.insert(lg, { c.lg[i], c.lg[i + 1] }) end
		end
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXWest", district = "NeonHarbor",
			traffic = if c.tr then ZC.Traffic else false, lampStep = if c.w >= 52 then 240 else 300, pts = pts, nodes = c.nd,
			trim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd, lampGaps = lg }
		table.insert(W.Chains, ch)
		table.insert(ZC.chains, c.n)
		table.insert(ZC.names, { c.n, c.lab })
	end""")
br = R["bridge"]
w("\t-- THE CHANDLER BRIDGE: Chandler Avenue (TC1e) over Broadway (WDiagT3) at the old crossing MXWT_J01, no junction (the layout's")
w("\t-- own deck check below is told of it: its node lines 18+ apart where the decks overlap)")
w('\tZC.bridge = { node = "%s", x = %s, z = %s, y = %s, over = "TC1e", under = "WDiagT3", clear = %s }' % (br["node"], f2(br["p"][0]), f2(br["p"][1]), f2(br["y"]),
                                                                                                    f2(br["y"] + 0.4 - 2 - 0.4)))
w('\tZC.overpasses = { { over = "TC1e", under = "WDiagT3" } }')
cn = B["corner"]
ubq = [cn["-1,1"][2], cn["1,1"][2], cn["1,-1"][2], cn["-1,-1"][2]]
w("\t-- under the bridge: between its abutments' faces (the four corner blocks' lot corners) the ground is Broadway's")
w("\tZC.underBridge = { px = { %s }, pz = { %s } }" % (", ".join(f2(p[0]) for p in ubq), ", ".join(f2(p[1]) for p in ubq)))
w("\t-- the district's junctions and their heights: name, x, z, kind, the road that runs on, y")
w("\tZC.junctions = {")
for j in Z["junctions"]:
    if j["name"] == br["node"]:
        continue
    w('\t\t{ "%s", %s, %s, "%s", "%s", %s },' % (j["name"], f2(j["p"][0]), f2(j["p"][1]), j["kind"], j.get("through") or "", f2(R["JH"][j["name"]])))
w("\t}")
w('\tZC.fiveWay = "MXW_m13906_m1504"')
w("\t-- BROADWAY's gates (the quest finds them itself: the middle of each WDiag* chain's longest box deck; Broadway's points are")
w("\t-- as built, so they stand where they stand): chain, x, z")
w("\tZC.gates = {")
for g in (("WDiagT1", -14703, -673.19), ("WDiagT2", -14418.88, -924.56), ("WDiagT3", -14090.36, -1110.22), ("WDiagT4", -13767.59, -1216.38), ("WDiagT5", -13417.17, -1329.22)):
    w('\t\t{ "%s", %s, %s },' % (g[0], f2(g[1]), f2(g[2])))
w("\t}")
# blocks
w("\t-- 6. THE BLOCKS: id, kind, ground (the lot's terrain), the lot (inside the sidewalk ring), its long axis (x, z), its")
w("\t-- terraces (from, to along the axis: -1e9 / 1e9 open; the level L: the lot's ground L - 0.2, a paving's top L + 0.6), the")
w("\t-- steps between terraces (at, lower, higher, kind 0 none / 1 wall / 2 bank, a bank's width)")
w("\tZC.blocks = {")
KCODE = {None: 0, "wall": 1, "bank": 2}
for b in B["blocks"]:
    ter = ", ".join("%s, %s, %s" % ("-1e9" if t[0] < -1e8 else f2(t[0]), "1e9" if t[1] > 1e8 else f2(t[1]), f2(t[2])) for t in b["terraces"])
    cuts = ", ".join("%s, %s, %s, %d, %s" % (f2(c["u"]), f2(c["lo"]), f2(c["hi"]), KCODE[c["kind"]], f2(c["w"])) for c in b["cuts"])
    w('\t\t{ id = "%s", kind = "%s", ground = "%s", axis = { %s, %s }, terraces = { %s }, cuts = { %s }, lot = { %s } },' % (
        b["id"], b["kind"], b["ground"], "%.9f" % b["axis"][0], "%.9f" % b["axis"][1], ter, cuts, flat(b["lot"])))
# (the axis in full: a terrace's bounds are positions along it from the origin, 15,000 studs off; 3 decimals would move them
# up to 7 studs)
w("\t}")
# walks
w("\t-- 7. THE SIDEWALKS: the four corners (kerb k0 k1, lot side l1 l0), the top at k0 / l0 and at k1 / l1 (level across), the")
w("\t-- thickness, the block, a flag (\"\": a piece of a ring; \"b\": a bridge's walk, a parapet on its lot side, no ground under")
w("\t-- it; \"u\": Broadway's walk under the bridge; \"d\": thickened down to its lot's ground: its own retaining wall)")
w("\tZC.walks = {")
for wk in B["walks"]:
    flag = "b" if wk.get("bridge") else ("u" if wk.get("under") else ("d" if wk.get("deep") else ""))
    w('\t\t{ %s, %s, %s, %s, "%s", "%s" },' % (flat(wk["q"]), f2(wk["h0"]), f2(wk["h1"]), f2(wk["thick"]), wk["block"], flag))
w("\t}")
# edges for the ground
w("\t-- 8. EACH LOT's EDGE where it is not at its street's level: per block { a x, a z, b x, b z, the street's node height at a")
w("\t-- and at b, kind (1 wall: the ground switches 3 inside it; 2 bank: eased over w; 3 thickened sidewalk), w }")
w("\tZC.edges = {")
EK = {"wall": 1, "bank": 2, "thick": 3}
for bid in sorted(B["edges"]):
    rows = ", ".join("%s, %s, %s, %s, %s, %s, %d, %s" % (f2(e["a"][0]), f2(e["a"][1]), f2(e["b"][0]), f2(e["b"][1]), f2(e["y0"]), f2(e["y1"]), EK[e["kind"]], f2(e["w"]))
                     for e in B["edges"][bid])
    w('\t\t%s = { %s },' % (bid, rows))
w("\t}")
# walls
w("\t-- 9. THE RETAINING WALLS: a x, a z, b x, b z, the normal into the lot (x, z), thickness, its foot, its top at a and at b, its")
w("\t-- run (one Model per run), centred (1: across a terrace step, centred on the step's line; 0: on the lot's side of its edge),")
w("\t-- its block")
w("\tZC.walls = {")
for wl in B["walls"]:
    w('\t\t{ %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %d, %d, "%s" },' % (f2(wl["a"][0]), f2(wl["a"][1]), f2(wl["b"][0]), f2(wl["b"][1]), f3(wl["n"][0]), f3(wl["n"][1]),
                                                                       f2(wl["thick"]), f2(wl["bottom"]), f2(wl["top0"]), f2(wl["top1"]), wl["run"],
                                                                       1 if wl.get("centred") else 0, wl["block"]))
w("\t}")
w("\t-- the bridge's two abutments (behind Broadway's walks under it: a x, a z, b x, b z, the normal away from Broadway, thickness,")
w("\t-- foot, top = the bridge deck's underside) and its walks' parapets (a x, a z, b x, b z, the top, the height, the width)")
w("\tZC.abutments = {")
for ab in B["abutments"]:
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s, %s, %s }," % (f2(ab["a"][0]), f2(ab["a"][1]), f2(ab["b"][0]), f2(ab["b"][1]), f3(ab["n"][0]), f3(ab["n"][1]), f2(ab["thick"]),
                                                       f2(ab["bottom"]), f2(ab["top"])))
w("\t}")
w("\tZC.parapets = {")
for pp in B["parapets"]:
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s }," % (f2(pp["a"][0]), f2(pp["a"][1]), f2(pp["b"][0]), f2(pp["b"][1]), f2(pp["top"]), f2(pp["h"]), f2(pp["w"])))
w("\t}")
rp = B["ramp"]
w("\t-- THE MARKET's ramp: from the sidewalk's lot edge (start x, z) along dir (x, z) into the court, 20 wide, a wall of `side`")
w("\t-- each side; its profile (studs along, the ramp's top)")
w('\tZC.ramp = { block = "%s", x = %s, z = %s, dx = %s, dz = %s, w = %s, side = %s, len = %s, grade = %s, profile = { %s } }' % (
    rp["block"], f2(rp["start"][0]), f2(rp["start"][1]), f3(rp["dir"][0]), f3(rp["dir"][1]), f2(rp["w"]), f2(rp["side"]), f2(rp["len"]), f3(rp["grade"]),
    ", ".join("%s, %s" % (f2(u), f2(y)) for u, y in rp["profile"])))
# pavings
w("\t-- 10. THE PAVINGS (parts): the car parks' and the market's asphalt, the Quarterdeck's granite: block, kind, top, triangles")
w("\tZC.pavings = {")
for pv in B["pavings"]:
    tris = ", ".join(flat(t) for t in pv["tris"])
    w('\t\t{ block = "%s", kind = "%s", top = %s, tris = { %s } },' % (pv["block"], pv["kind"], f2(pv["top"]), tris))
w("\t}")
w("\t-- the bays: painted lines on the pavings (a x, a z, b x, b z, the paving's top)")
w("\tZC.bays = {")
for i in range(0, len(F["bays"]), 4):
    w("\t\t" + " ".join("%s, %s, %s, %s, %s," % (f2(b["a"][0]), f2(b["a"][1]), f2(b["b"][0]), f2(b["b"][1]), f2(b["top"])) for b in F["bays"][i:i + 4]))
w("\t}")
# buildings
w("\t-- 11. THE BUILDINGS at the game's scale (contract F4's rule: Pack x0.62+; the city kit's at x1, look \"harbor\", its doors 7.5):")
w("\t-- id, kind (Pack | Kit), the Pack's model or the kit's spec (w, d, storeys, seed, maxParts), scale, centre x z (the Pack's")
w("\t-- pivot; the kit's walls' centre), front x z (toward its street), its footprint w d (the kit's whole extent), its base (the")
w("\t-- lot's ground: level - 0.2), block, fronts (1: at its street's level; 0: on its terrace behind a wall or a bank), parts")
w("\tZC.buildings = {")
for bd in F["buildings"]:
    base = bd["level"] - 0.2
    if bd["kind"] == "Pack":
        w('\t\t{ id = "%s", kind = "Pack", model = "%s", scale = %s, x = %s, z = %s, fx = %s, fz = %s, w = %s, d = %s, base = %s, block = "%s", fronts = %d, opt = %d, parts = %d },' % (
            bd["id"], bd["model"], f3(bd["scale"]), f2(bd["c"][0]), f2(bd["c"][1]), f3(bd["f"][0]), f3(bd["f"][1]), f2(bd["w"]), f2(bd["d"]), f2(base), bd["block"],
            1 if bd["fronts"] else 0, 1 if bd.get("optional") else 0, bd["parts"]))
    else:
        kr = KREAL[bd["id"]]
        sp = bd["spec"]
        wc = bd.get("wc", bd["c"])
        w('\t\t{ id = "%s", kind = "Kit", kw = %s, kd = %s, storeys = %d, seed = %d, maxParts = %d, scale = 1, x = %s, z = %s, fx = %s, fz = %s, w = %s, d = %s, base = %s, block = "%s", fronts = %d, opt = %d, parts = %d },' % (
            bd["id"], f2(sp["w"]), f2(sp["d"]), sp["storeys"], kr["seed"], bd.get("maxParts", 75), f2(wc[0]), f2(wc[1]), f3(bd["f"][0]), f3(bd["f"][1]),
            f2(kr["extent"][1] - kr["extent"][0]), f2(kr["extent"][3] - kr["extent"][2]), f2(base), bd["block"], 1 if bd["fronts"] else 0,
            1 if bd.get("optional") else 0, kr["parts"]))
w("\t}")
w("\t-- trees (x, z, its lot's ground, the Fall tree), benches (x, z, the way the sitter faces x z, its ground)")
w("\tZC.trees = {")
for i in range(0, len(F["trees"]), 4):
    w("\t\t" + " ".join('%s, %s, %s, "%s",' % (f2(t["p"][0]), f2(t["p"][1]), f2(t["level"] - 0.2), t["kind"]) for t in F["trees"][i:i + 4]))
w("\t}")
w("\tZC.benches = {")
for bn in F["benches"]:
    w("\t\t{ %s, %s, %s, %s, %s }," % (f2(bn["p"][0]), f2(bn["p"][1]), f3(bn["face"][0]), f3(bn["face"][1]), f2(bn["level"] - 0.2)))
w("\t}")
sq = next(b for b in B["blocks"] if b["id"] == "B03")
sqL = sq["terraces"][0][2]
w("\t-- THE QUARTERDECK's capstan (the square's middle; its plaza's top)")
w("\tZC.capstan = { x = %s, z = %s, top = %s }" % (f2(sq["c"][0]), f2(sq["c"][1]), f2(sqL + 0.6)))
w("""	-- BOWLINE's look (its own quarter: brick and plaster on the bluff over the harbour; the walls' stone)
	ZC.look = { walls = { { 178, 92, 64 }, { 196, 128, 88 }, { 160, 74, 58 }, { 214, 176, 128 }, { 140, 96, 76 }, { 226, 204, 168 } },
		trim = { 70, 46, 38 }, awning = { { 40, 108, 96 }, { 150, 52, 44 }, { 214, 160, 52 } }, wall = { 168, 146, 120 }, abutment = { 112, 106, 100 } }""")

# ------------------------------------------------------------------------------------------------- the ground function (Lua)
w("""	-- 12. THE GROUND (the relief rule's point 3: the layout's own; tools/z1c_ground.py's rules, in order): (1) the near half
	-- of an abutment: Broadway's sidewalk's ground; (2) on a new deck its bed (its node line - 1.4), on a sidewalk piece its top
	-- - 1.0 (a bridge's walk is no ground), the lowest where several, a thickened sidewalk's inner 3 studs its lot's ground;
	-- (3) in a lot its terrace's level - 0.2, within 3 of a walled edge the street's side, eased across a bank, on the market's
	-- ramp the ramp's top - 1.0; (4) within 40 of a new street (off any standing deck) its ground; else nil (W.height's own)
	local CELL = 64
	local GRID = {}
	local function addItem(item: any, xs: { number }, zs: { number }, pad: number)
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, #xs do
			x0, x1, z0, z1 = math.min(x0, xs[i]), math.max(x1, xs[i]), math.min(z0, zs[i]), math.max(z1, zs[i])
		end
		for gx = math.floor((x0 - pad) / CELL), math.floor((x1 + pad) / CELL) do
			for gz = math.floor((z0 - pad) / CELL), math.floor((z1 + pad) / CELL) do
				local key = gx * 4096 + gz
				GRID[key] = GRID[key] or {}
				table.insert(GRID[key], item)
			end
		end
	end
	local function inPolyXZ(px: { number }, pz: { number }, x: number, z: number): boolean
		local ins, n = false, #px
		for i = 1, n do
			local j = i % n + 1
			if (pz[i] > z) ~= (pz[j] > z) and x < px[i] + (px[j] - px[i]) * (z - pz[i]) / (pz[j] - pz[i]) then ins = not ins end
		end
		return ins
	end
	-- a convex quad holds (x, z), on its edges too (its corners in either turn)
	local function inQuad(px: { number }, pz: { number }, x: number, z: number): boolean
		local area = 0
		for k = 1, 4 do
			local j = k % 4 + 1
			area += px[k] * pz[j] - px[j] * pz[k]
		end
		local o = if area >= 0 then 1 else -1
		for k = 1, 4 do
			local j = k % 4 + 1
			local ex, ez = px[j] - px[k], pz[j] - pz[k]
			local l = math.sqrt(ex * ex + ez * ez)
			if l > 1e-6 and o * (ex * (z - pz[k]) - ez * (x - px[k])) / l < 0 then return false end
		end
		return true
	end
	local function segDist(ax: number, az: number, bx: number, bz: number, x: number, z: number): (number, number)
		local dx, dz = bx - ax, bz - az
		local L2 = dx * dx + dz * dz
		local u = if L2 > 1e-12 then math.clamp(((x - ax) * dx + (z - az) * dz) / L2, 0, 1) else 0
		local qx, qz = ax + dx * u, az + dz * u
		return math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2), u
	end
	-- a sidewalk piece's top at (x, z) EXACTLY as 72_district_NH.lua's walkPiece3 lays it (tools/z1c_ground.py's walk_top):
	-- parallel sides (and, climbing, its inner side's ends within 0.5 of its kerb's): one box climbing along the kerb (level
	-- across), a wedge at each end level at its end's height; else two triangles (k0 k1 l1) and (k0 l1 l0) through the
	-- corners' heights
	local function triH(ax: number, az: number, bx: number, bz: number, cx: number, cz: number, ha: number, hb: number, hc: number, x: number, z: number): (number?, number)
		local det = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
		if math.abs(det) < 1e-9 then return nil, -math.huge end
		local wa = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / det
		local wb = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / det
		return wa * ha + wb * hb + (1 - wa - wb) * hc, math.min(wa, wb, 1 - wa - wb)
	end
	local function walkTop(px: { number }, pz: { number }, h0: number, h1: number, x: number, z: number): number
		local k0x, k0z, k1x, k1z, l1x, l1z, l0x, l0z = px[1], pz[1], px[2], pz[2], px[3], pz[3], px[4], pz[4]
		local function two(): number
			local ha, ma = triH(k0x, k0z, k1x, k1z, l1x, l1z, h0, h1, h1, x, z)
			local hb, mb = triH(k0x, k0z, l1x, l1z, l0x, l0z, h0, h1, h0, x, z)
			if ha and (not hb or ma > mb) then return ha end
			if hb then return hb end
			return (h0 + h1) / 2
		end
		local dx, dz = k1x - k0x, k1z - k0z
		local Lk = math.sqrt(dx * dx + dz * dz)
		if Lk < 0.1 then
			local h = triH(k0x, k0z, l1x, l1z, l0x, l0z, h0, h1, h0, x, z)
			return h or (h0 + h1) / 2
		end
		local tx, tz = dx / Lk, dz / Lk
		local nx, nz = -tz, tx
		if (l0x - k0x) * nx + (l0z - k0z) * nz < 0 then nx, nz = -nx, -nz end
		local w0 = (l0x - k0x) * nx + (l0z - k0z) * nz
		local w1 = (l1x - k0x) * nx + (l1z - k0z) * nz
		if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then return two() end
		local u0 = (l0x - k0x) * tx + (l0z - k0z) * tz
		local u1 = (l1x - k0x) * tx + (l1z - k0z) * tz
		-- (a climbing piece whose inner side's ends are 0.5+ along from its kerb's: two triangles)
		if math.abs(h1 - h0) >= 0.01 and (math.abs(u0) > 0.5 or math.abs(u1 - Lk) > 0.5) then return two() end
		local a, b = math.max(0, u0), math.min(Lk, u1)
		if b - a <= 0.05 then return two() end
		local u = (x - k0x) * tx + (z - k0z) * tz
		if u < a then return h0 end
		if u > b then return h1 end
		return h0 + (h1 - h0) * u / Lk
	end
	-- the most a lot's ground may stand within 2.9 of a sidewalk's lot edge: 0.15 under that sidewalk's top at the edge's
	-- point (uu along l0 -> l1) and 2.5 in from it toward the kerb
	local function walkCap(px: { number }, pz: { number }, h0: number, h1: number, uu: number): number
		local ex, ez = px[4] + (px[3] - px[4]) * uu, pz[4] + (pz[3] - pz[4]) * uu
		local kx, kz = px[1] + (px[2] - px[1]) * uu, pz[1] + (pz[2] - pz[1]) * uu
		local dx, dz = kx - ex, kz - ez
		local L = math.sqrt(dx * dx + dz * dz)
		local f = if L > 1e-6 then math.min(1, 2.5 / L) else 0
		return math.min(walkTop(px, pz, h0, h1, ex, ez), walkTop(px, pz, h0, h1, ex + dx * f, ez + dz * f)) - 0.15
	end
	-- the decks: each chain's sections as 40_roads lays them (trims, the give-way start, the mitre), a chord's quad at the
	-- wider of its two widths
	for _, ch in W.Chains do
		if not table.find(ZC.chains, ch.name) then continue end
		local n = #ch.pts
		local P = {}
		for i, p in ch.pts do P[i] = { p.X, p.Y, p.Z } end
		if ch.trim0 then
			local dx, dz = P[2][1] - P[1][1], P[2][3] - P[1][3]
			local l = math.sqrt(dx * dx + dz * dz)
			P[1] = { P[1][1] + dx / l * ch.trim0, P[1][2], P[1][3] + dz / l * ch.trim0 }
		end
		if ch.trim1 then
			local dx, dz = P[n - 1][1] - P[n][1], P[n - 1][3] - P[n][3]
			local l = math.sqrt(dx * dx + dz * dz)
			P[n] = { P[n][1] + dx / l * ch.trim1, P[n][2], P[n][3] + dz / l * ch.trim1 }
		end
		local S = {}
		for i = 1, n do
			local tx, tz = 0, 0
			local inx, inz, outx, outz = nil, nil, nil, nil
			if i > 1 then
				local dx, dz = P[i][1] - P[i - 1][1], P[i][3] - P[i - 1][3]
				local l = math.sqrt(dx * dx + dz * dz)
				inx, inz = dx / l, dz / l
			end
			if i < n then
				local dx, dz = P[i + 1][1] - P[i][1], P[i + 1][3] - P[i][3]
				local l = math.sqrt(dx * dx + dz * dz)
				outx, outz = dx / l, dz / l
			end
			if inx and outx then tx, tz = inx + outx, inz + outz elseif inx then tx, tz = inx, inz else tx, tz = outx, outz end
			if math.sqrt(tx * tx + tz * tz) < 1e-4 then tx, tz = outx or inx, outz or inz end
			local l = math.sqrt(tx * tx + tz * tz)
			tx, tz = tx / l, tz / l
			local rx, rz = -tz, tx
			local m = 1
			if inx and outx then m = 1 / math.max(0.5, rx * -inz + rz * inx) end
			S[i] = { P[i][1], P[i][3], rx, rz, m }
		end
		for i = 1, n - 1 do
			local w1 = if ch.widths then ch.widths[i] else ch.width
			local w2 = if ch.widths then ch.widths[i + 1] else ch.width
			local hw = math.max(w1, w2) / 2
			local a, b = S[i], S[i + 1]
			local px = { a[1] - a[3] * hw * a[5], a[1] + a[3] * hw * a[5], b[1] + b[3] * hw * b[5], b[1] - b[3] * hw * b[5] }
			local pz = { a[2] - a[4] * hw * a[5], a[2] + a[4] * hw * a[5], b[2] + b[4] * hw * b[5], b[2] - b[4] * hw * b[5] }
			addItem({ t = 1, px = px, pz = pz, ax = a[1], az = a[2], bx = b[1], bz = b[2], y0 = ch.pts[i].Y, y1 = ch.pts[i + 1].Y, chain = ch.name }, px, pz, 0)
		end
		for i = 1, n - 1 do
			local a, b = ch.pts[i], ch.pts[i + 1]
			addItem({ t = 4, ax = a.X, az = a.Z, bx = b.X, bz = b.Z, ya = a.Y, yb = b.Y, half = ch.width / 2 }, { a.X, b.X }, { a.Z, b.Z }, 40)
		end
	end
	ZC.blockById = {}
	for _, b in ZC.blocks do
		ZC.blockById[b.id] = b
		local px, pz = {}, {}
		for i = 1, #b.lot, 2 do
			table.insert(px, b.lot[i])
			table.insert(pz, b.lot[i + 1])
		end
		b.px, b.pz = px, pz
		addItem({ t = 3, b = b }, px, pz, 0)
	end
	for _, wk in ZC.walks do
		if wk[13] ~= "b" then
			local px, pz = { wk[1], wk[3], wk[5], wk[7] }, { wk[2], wk[4], wk[6], wk[8] }
			addItem({ t = 2, px = px, pz = pz, h0 = wk[9], h1 = wk[10], deep = wk[13] == "d", block = wk[12] }, px, pz, 0)
		end
	end
	for _, ab in ZC.abutments do
		local half = ab[7] / 2
		local px = { ab[1], ab[3], ab[3] + ab[5] * half, ab[1] + ab[5] * half }
		local pz = { ab[2], ab[4], ab[4] + ab[6] * half, ab[2] + ab[6] * half }
		addItem({ t = 0, px = px, pz = pz, y = ab[8] + 1.2 }, px, pz, 0)
	end
	-- a lot's ground at (x, z)
	local function lotGround(b: any, x: number, z: number): (number, string)
		local u = x * b.axis[1] + z * b.axis[2]
		local T = b.terraces
		local L = T[#T]
		for i = 1, #T, 3 do
			if u >= T[i] and u < T[i + 1] then
				L = T[i + 2]
				break
			end
		end
		local h = L - 0.2
		local C_ = b.cuts
		for i = 1, #C_, 5 do
			if C_[i + 3] == 2 then
				local d = u - C_[i]
				local wb = C_[i + 4]
				if math.abs(d) < wb / 2 then h = (C_[i + 1] + (C_[i + 2] - C_[i + 1]) * ((d + wb / 2) / wb)) - 0.2 end
			end
		end
		local R = ZC.ramp
		if b.id == R.block then
			local vx, vz = x - R.x, z - R.z
			local v = vx * R.dx + vz * R.dz
			local across = math.abs(R.dx * vz - R.dz * vx)
			if v >= -0.5 and v <= R.len and across <= R.w / 2 + R.side then
				local pr = R.profile
				for i = 1, #pr - 2, 2 do
					if v <= pr[i + 2] or i + 2 >= #pr - 1 then
						local s = if pr[i + 2] > pr[i] then math.clamp((v - pr[i]) / (pr[i + 2] - pr[i]), 0, 1) else 0
						return pr[i + 1] + (pr[i + 3] - pr[i + 1]) * s - 1.0, "Pavement"
					end
				end
			end
		end
		local best, bh = math.huge, nil
		local E = ZC.edges[b.id] or {}
		for i = 1, #E, 8 do
			local kind = E[i + 6]
			if kind == 1 or kind == 2 then
				local d, s = segDist(E[i], E[i + 1], E[i + 2], E[i + 3], x, z)
				local yst = E[i + 4] + (E[i + 5] - E[i + 4]) * s - 0.2
				if kind == 1 and d < 3 and d < best then
					best, bh = d, yst
				elseif kind == 2 and d < E[i + 7] and d < best then
					best, bh = d, yst + (h - yst) * (d / E[i + 7])
				end
			end
		end
		if bh then return bh, b.ground end
		return h, b.ground
	end
	ZC.lotGround = lotGround
	function ZC.groundAt(x: number, z: number): (number?, string?)
		local items = GRID[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
		if not items then return nil end
		for _, it in items do
			if it.t == 0 and inQuad(it.px, it.pz, x, z) then return it.y, "Pavement" end
		end
		local low, mat = nil, nil
		-- (under the bridge, between its abutments' faces, the ground is Broadway's: the bridge's deck is no ground there)
		local ub = inQuad(ZC.underBridge.px, ZC.underBridge.pz, x, z)
		for _, it in items do
			if it.t == 1 and ub and it.chain == ZC.bridge.over then continue end
			if it.t == 1 and inQuad(it.px, it.pz, x, z) then
				local dx, dz = it.bx - it.ax, it.bz - it.az
				local L2 = dx * dx + dz * dz
				local s = if L2 > 1e-9 then math.clamp(((x - it.ax) * dx + (z - it.az) * dz) / L2, 0, 1) else 0
				local h = it.y0 + (it.y1 - it.y0) * s - 1.4
				if not low or h < low then low, mat = h, "Ground" end
			elseif it.t == 2 and inPolyXZ(it.px, it.pz, x, z) then
				local h = walkTop(it.px, it.pz, it.h0, it.h1, x, z) - 1.0
				if it.deep and (segDist(it.px[4], it.pz[4], it.px[3], it.pz[3], x, z)) < 3 then
					local b = ZC.blockById[it.block]
					if b then h = math.min(h, (lotGround(b, x, z))) end
				end
				if not low or h < low then low, mat = h, "Pavement" end
			end
		end
		if low then return low, mat end
		if ub then return -0.2, "Pavement" end
		for _, it in items do
			if it.t == 3 and inPolyXZ(it.b.px, it.b.pz, x, z) then
				local h, m = lotGround(it.b, x, z)
				-- (a voxel is 4 studs: a column within 2.9 of a sidewalk's lot edge reaches under the sidewalk; its ground stays
				-- 0.15 under that sidewalk's top there, so a lot level with its sidewalk never meets the sidewalk's face)
				for _, w in items do
					if w.t == 2 then
						local d, uu = segDist(w.px[4], w.pz[4], w.px[3], w.pz[3], x, z)
						if d < 2.9 then h = math.min(h, walkCap(w.px, w.pz, w.h0, w.h1, uu)) end
					end
				end
				return h, m
			end
		end
		if W.roadGap(x, z) < -5 then return nil end -- (a standing street's deck: W.height's own rule)
		local best, by, half = math.huge, 0, 0
		for _, it in items do
			if it.t == 4 then
				local d, s = segDist(it.ax, it.az, it.bx, it.bz, x, z)
				if d < best then best, by, half = d, it.ya + (it.yb - it.ya) * s, it.half end
			end
		end
		if best <= 40 then return (if best <= half then by - 1.4 else by - 0.2), "Pavement" end
		return nil
	end
	ZC.spots = { { "Bowline's bluff (Z1c)", V3(-14612, 22, -1754) }, { "the Chandler bridge (Z1c)", V3(@BX@, 0, @BZ@) }, { "Bowline's five-way (Z1c)", V3(-13906, 0, -1504) } }
end""".replace("@BX@", f2(br["p"][0])).replace("@BZ@", f2(br["p"][1])))

block = first + "\n".join(L) + "\n"
new = text[:a] + block + text[e:]
# W.height asks the district's own ground first inside the seams; Z1b's gardens line goes
old_g = '\tif W.Z1b.grassAt(x, z) then return W.SURF, "Grass" end -- (contract Z1b: Bowline\'s gardens)\n'
assert old_g in new
new = new.replace(old_g, "")
hook_at = '\tif SEA_ONLY then return W.FLOOR, "Sand" end -- (the reshape\'s undo: the header)\n'
assert hook_at in new
new = new.replace(hook_at, hook_at + """	-- (contract Z1c: BOWLINE's ground is its own inside its seams: its lots at their levels, its sidewalks and decks with
	-- their streets, its walls' and banks' steps; W.Z1c.groundAt, tools/z1c_ground.py's rules)
	if W.Z1c and W.Z1c.inDistrict(x, z) then
		local zh, zm = W.Z1c.groundAt(x, z)
		if zh then return zh, zm end
	end
""")
new = new.replace("-- (contract Z1b) Bowline's places and its streets' names, after Z1's\nfor _, s in W.Z1b.spots do table.insert(W.Spots, s) end\nfor _, r in W.Z1b.names do table.insert(W.Map.roads, r) end",
                  "-- (contract Z1c) Bowline's places and its streets' names, after Z1's\nfor _, s in W.Z1c.spots do table.insert(W.Spots, s) end\nfor _, r in W.Z1c.names do table.insert(W.Map.roads, r) end")
assert "W.Z1b" not in new, "a W.Z1b reference is left"
old_ov = "\tlocal overs = {}\n\tfor _, o in W.Z1.overpasses do overs[o.over .. \"|\" .. o.under] = true end\n"
assert old_ov in new
new = new.replace(old_ov, old_ov + "\tfor _, o in (if W.Z1c then W.Z1c.overpasses else {}) do overs[o.over .. \"|\" .. o.under] = true end -- (contract Z1c: the Chandler bridge)\n")
# the header
h0 = new.index("-- map-expansion/layouts/west.lua: the WEST")
new = ("-- layouts/west_z1c.lua (contract Z1c, 2026-11-23): a COPY of layouts/west.lua as built this morning (the flat Bowline,\n"
       "-- traffic variant B; SHA-256 %s, kept as pre/Z1c/layouts/west.lua) with its\n"
       "-- block CONTRACT Z1b replaced by CONTRACT Z1c (Bowline with its relief and its buildings at the game's scale), written by\n"
       "-- tools/z1c_layout.py. To build it, copy it over layouts/west.lua: reports/Z1c.md, \"Run order\".\n" % sha_src) + new[h0:]
with open(OUT, "wb") as fh:
    fh.write(new.encode("utf-8"))
print("wrote", OUT, len(new), "bytes; SHA-256", hashlib.sha256(new.encode("utf-8")).hexdigest().upper())
