# Z5 phase 2 (Halo City, "DOUBLE HELIX"): writes the layout. layouts/main_z5.lua = layouts/main.lua (as built, never
# edited; kept as pre/Z5/layouts/main.lua) with the block "CONTRACT Z5" put in right before its last line `return W`
# (after the layout's own checks: the block checks its own decks), from tools/z5_data/gen.json (tools/z5_gen.py).
# The delivered set is B (Cyan Way and AeroEast carry AI traffic: the planner's odds, reports/Z5.md); the others:
# tools/z5_data/main_z5_traffic_A.lua (both boulevards: the design's, which the planner drops too often) and
# main_z5_traffic_C.lua (AeroEast alone, as today): only the set letter differs.
#   python -I z5_layout.py
import hashlib
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MX = os.path.normpath(os.path.join(HERE, ".."))
DATA = os.path.join(HERE, "z5_data")
G = json.load(open(os.path.join(DATA, "gen.json"), encoding="utf-8"))
BUILT = os.path.join(MX, "layouts", "main.lua")
BUILT_SHA = "3E77135ECA362D53F65CF9A310425FB1F63C9BF490D49CE76BB931C45FE9551F"   # (layouts/main.lua on 2026-11-24: T1b + Z2b)


def f2(v):
    s = "%.2f" % v
    s = s.rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def f3(v):
    s = "%.3f" % v
    s = s.rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def nums(vals, fmt=f2):
    return ", ".join(fmt(v) for v in vals)


def block(set_letter):
    L = []
    w = L.append
    w("----------------------------------------------------------------------------------------")
    w("-- CONTRACT Z5 (2026-11-24, contracts/Z5_halo_city.md, PHASE 2): HALO CITY'S EAST SIDE RE-LAID AS \"DOUBLE HELIX\" (the plan")
    w("-- reports/Z5_plan.png and reports/Z5_design.md, accepted by the user: \"Yes, build it\"; the build: reports/Z5.md).")
    w("-- Two boulevards, CYAN WAY and MAGENTA WAY, wind round each other along an arc round the core's east side, from a fork")
    w("-- on the Outer Avenue's north stretch to one on its south stretch; four times one climbs over the other on a bridge")
    w("-- (+15 over -9: DOCK, LAB, CAPE, GARDEN BRIDGE, 22 clear, no junction); AeroEast keeps its line and level and crosses")
    w("-- both at grade in HALO GREEN (THE RING over it), its two lit crossings keep their names and list places")
    w("-- (C2G9800_576, C2G10250_576: their nodes are this block's now); two rungs at +3 and four lanes join the boulevards.")
    w("-- Halo City's own roads are text in Shared/RoadNetwork's -- CITY2 BEGIN .. END block: 72_district_H.lua \"netcut\" takes")
    w("-- AeroEast, Av9800N / S, St0E, St1152E and the Outer Avenue's east part out of it (each line commented, \"netuncut\" puts")
    w("-- them back) before this block's 60_world \"net\"; the Outer Avenue's two first stretches east of its standing junctions")
    w("-- are Cyan Way's first chord now (one chord to the fork, 52 wide: the AI cars' outer lane needs it; its last point at the")
    w("-- standing junction 0.05 low, so its corners under Radial's and Link's deck ends never flicker).")
    w("-- Written by tools/z5_layout.py from tools/z5_data/gen.json (tools/z5_gen.py), never by hand. 72_district_H.lua builds")
    w("-- everything of it that is not a road deck from W.Z5.")
    w("-- AI TRAFFIC: W.Z5.Traffic (true) with the set W.Z5.Set: \"B\" (DELIVERED) = Cyan Way and AeroEast, \"A\" = both")
    w("-- boulevards and AeroEast (the design's: the planner drops a tour in 11 of 30 seeds, 7 at the gate's junction), \"C\" =")
    w("-- AeroEast alone (today's). The rungs and lanes never carry traffic. reports/Z5.md section 6 has the odds.")
    w("----------------------------------------------------------------------------------------")
    w("do")
    w('\tlocal ZH = { Traffic = true, Set = "%s" } -- THE SWITCH: true = the boulevards of the set carry AI traffic (sets A, B, C)' % set_letter)
    w("\tW.Z5 = ZH")
    w('\tZH.prefix = "%s"' % G["prefix"])
    w("\tZH.base = %s" % f2(G["base"]))
    w("\t-- 1. WHERE: the district's edge (the design's red line), the beltway's centre line (no ground written within beltKeep)")
    w("\tZH.outline = { %s }" % nums([v for p in G["outline"] for v in p]))
    w("\tZH.belt = { %s }" % nums([v for p in G["belt"] for v in p]))
    w("\tZH.beltKeep = %s" % f2(G["beltKeep"]))
    w("\tlocal OUT, BELT = ZH.outline, ZH.belt")
    w("\tlocal function inOutline(x: number, z: number): boolean")
    w("\t\tlocal c, n = false, #OUT // 2")
    w("\t\tfor i = 1, n do")
    w("\t\t\tlocal j = i % n + 1")
    w("\t\t\tlocal x1, z1, x2, z2 = OUT[2 * i - 1], OUT[2 * i], OUT[2 * j - 1], OUT[2 * j]")
    w("\t\t\tif (z1 > z) ~= (z2 > z) and x < x1 + (x2 - x1) * (z - z1) / (z2 - z1) then c = not c end")
    w("\t\tend")
    w("\t\treturn c")
    w("\tend")
    w("\tlocal function beltD(x: number, z: number): number")
    w("\t\tlocal best = math.huge")
    w("\t\tfor i = 1, #BELT // 2 - 1 do")
    w("\t\t\tlocal ax, az, bx, bz = BELT[2 * i - 1], BELT[2 * i], BELT[2 * i + 1], BELT[2 * i + 2]")
    w("\t\t\tlocal dx, dz = bx - ax, bz - az")
    w("\t\t\tlocal l2 = dx * dx + dz * dz")
    w("\t\t\tlocal u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0")
    w("\t\t\tbest = math.min(best, math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2))")
    w("\t\tend")
    w("\t\treturn best")
    w("\tend")
    w("\t-- a point of the district (its own ground: its voxel column's middle inside the edge and off the beltway)")
    w("\tfunction ZH.inDistrict(x: number, z: number): boolean")
    w("\t\tlocal cx, cz = 4 * math.floor(x / 4) + 2, 4 * math.floor(z / 4) + 2")
    w("\t\treturn inOutline(cx, cz) and beltD(cx, cz) > ZH.beltKeep")
    w("\tend")
    w("\tZH.inOutline = inOutline")
    # 2. the chains
    w("\t-- 2. THE CHAINS: n name, cls (blvd | aero | rung | lane), w width, l lanes, sp speed, tr the traffic sets it is in, lab the")
    w("\t-- map's name, ls lampStep, t0 / t1 trims, low lowStart (it gives way at its start: tucked under the deck it meets,")
    w("\t-- tools/z5_gen.py's tuck), s0 / s1 stop lines, j junction marks (40_roads: index, half: no paint, no lamp, a stop line")
    w("\t-- each way), np / lg its own no-paint and lamp gaps (studs along: the boxes of the junctions it runs through, the lower")
    w("\t-- road's stretch under a bridge), ws widths per point, one = per traffic set, how many of its first edges carry one")
    w("\t-- traffic lane each way (city2's netOneLane; set A: both boulevards' strands, so two lanes in from a gate go on one")
    w("\t-- to each boulevard and no car turns back at a fork; Cyan Way's halves are written from the lit crossing to the gate")
    w("\t-- for that), nd nodes, p points (x, y, z: y the street's height, its deck's top 0.4 over it)")
    w("\tlocal CH = {")
    for c in G["chains"]:
        parts = ['n = %s' % lua_str(c["n"]), 'cls = %s' % lua_str(c["cls"]), "w = %s" % f2(c["w"]), "l = %d" % c["l"], "sp = %d" % c["sp"],
                 'tr = %s' % lua_str(c["tr"]), 'lab = %s' % lua_str(c["lab"]), "ls = %d" % c["ls"]]
        if c["t0"]:
            parts.append("t0 = %s" % f2(c["t0"]))
        if c["t1"]:
            parts.append("t1 = %s" % f2(c["t1"]))
        if c["low"]:
            parts.append("low = true")
        if c["s0"]:
            parts.append("s0 = true")
        if c["s1"]:
            parts.append("s1 = true")
        if c["j"]:
            parts.append("j = { %s }" % ", ".join("%d, %s" % (j["i"], f2(j["half"])) for j in c["j"]))
        if c["np"]:
            parts.append("np = { %s }" % nums([v for r in c["np"] for v in r]))
        if c["lg"]:
            parts.append("lg = { %s }" % nums([v for r in c["lg"] for v in r]))
        if c["ws"]:
            parts.append("ws = { %s }" % nums(c["ws"]))
        if c["one"]:
            parts.append("one = { %s }" % ", ".join("%s = %d" % (k, v) for k, v in sorted(c["one"].items())))
        parts.append("nd = { %s }" % ", ".join(lua_str(n) for n in c["nd"]))
        parts.append("p = { %s }" % nums([v for p in c["p"] for v in p]))
        w("\t\t{ " + ", ".join(parts) + " },")
    w("\t}")
    w('\tfor _, n in { "C2G9430_m550", "C2G9430_1702", "C2H3", "C2JE" } do W.Existing[n] = true end -- (City 2\'s nodes its chains meet)')
    w("\tZH.chains, ZH.names, ZH.byName = {}, {}, {}")
    w("\tfor _, c in CH do")
    w("\t\tlocal pts = {}")
    w("\t\tfor i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end")
    w('\t\tassert(#pts == #c.nd, "Z5: " .. c.n .. ": points and nodes differ")')
    w("\t\tlocal js = {}")
    w("\t\tfor i = 1, #(c.j or {}), 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end")
    w("\t\tlocal function pairsOf(t: { number }?): { { number } }?")
    w("\t\t\tif not t then return nil end")
    w("\t\t\tlocal out = {}")
    w("\t\t\tfor i = 1, #t, 2 do table.insert(out, { t[i], t[i + 1] }) end")
    w("\t\t\treturn out")
    w("\t\tend")
    w("\t\tlocal on = ZH.Traffic and c.tr ~= \"\" and string.find(c.tr, ZH.Set, 1, true) ~= nil")
    w('\t\tlocal ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXMain", district = "HaloCity",')
    w("\t\t\ttraffic = if on then nil else false, lampStep = c.ls, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,")
    w("\t\t\tstop0 = c.s0, stop1 = c.s1, junctions = if #js > 0 then js else nil, noPaint = pairsOf(c.np), lampGaps = pairsOf(c.lg),")
    w("\t\t\twidths = c.ws, netOneLane = if c.one and on then c.one[ZH.Set] else nil, z5 = c.cls, walk = %s }" % "({ blvd = 14, aero = 14, rung = 12, lane = 8 })[c.cls]")
    w("\t\ttable.insert(W.Chains, ch)")
    w("\t\ttable.insert(ZH.chains, c.n)")
    w("\t\ttable.insert(ZH.names, { c.n, c.lab })")
    w("\t\tZH.byName[c.n] = ch")
    w("\tend")
    w("\tZH.mine = {}")
    w("\tfor _, n in ZH.chains do ZH.mine[n] = true end")
    # junctions, tucks, bridges
    w("\t-- 3. THE JUNCTIONS (node, x, z), THE BRIDGES (upper over lower: their crossing, the two levels, the upper deck's span")
    w("\t-- half along it over the lower road's deck and sidewalks, the zone of its bridge sidewalks and parapets)")
    w("\tZH.junctions = {")
    for k, j in sorted(G["junctions"].items()):
        w("\t\t%s = { node = %s, x = %s, z = %s, what = %s }," % (k, lua_str(j["node"]), f2(j["x"]), f2(j["z"]), lua_str(j["what"])))
    w("\t}")
    w("\tZH.bridges = {")
    for b in G["bridges"]:
        w("\t\t{ id = %s, name = %s, upper = %s, lower = %s, x = %s, z = %s, aUp = %s, aLo = %s, yUp = %s, yLo = %s, angle = %s, span = %s, zone = %s, clear = %s }," % (
            lua_str(b["id"]), lua_str(b["name"]), lua_str(b["upper_chain"]), lua_str(b["lower_chain"]), f2(b["x"][0]), f2(b["x"][1]), f2(b["a_up"]),
            f2(b["a_lo"]), f2(b["y_up"]), f2(b["y_lo"]), f2(b["angle"]), f2(b["span"]), f2(b["zone"]), f2(b["clear"])))
    w("\t}")
    # walks
    w("\t-- 4. THE SIDEWALKS (tools/z5_gen.py: every chord's two strips, 14 / 12 / 8 wide, the gate's none as today; off every")
    w("\t-- other road's deck at about their height, a give-way road's starting beyond the road it meets): q = whole pieces")
    w("\t-- { kerb0 x, z, kerb1 x, z, outer1 x, z, outer0 x, z, top0, top1, thick } (72's walkPiece3), p = cut pieces")
    w("\t-- { thick, x, z, top, x, z, top, ... } (convex: laid as triangles). Tops 0.8 over the street's node, 1.2 thick (2.4 on")
    w("\t-- a bridge's span)")
    wq = [x for x in G["walks"] if x["whole"]]
    wp = [x for x in G["walks"] if not x["whole"]]
    w("\tZH.walkQ = {")
    for x in wq:
        q = x["poly"]
        w("\t\t{ %s, %s, %s, %s }," % (nums([v for p in q for v in p], f3), f3(x["hs"][0]), f3(x["hs"][1]), f2(x["t"])))
    w("\t}")
    w("\tZH.walkP = {")
    for x in wp:
        vals = [x["t"]]
        for p, h in zip(x["poly"], x["hs"]):
            vals += [p[0], p[1], h]
        w("\t\t{ %s }," % nums(vals, f3))
    w("\t}")
    # walls, parapets
    w("\t-- 5. THE RETAINING WALLS (where the ground beside a sidewalk stands more than 1 over it: the bridges' abutments and")
    w("\t-- wing walls, the lower road in its cutting): { front a x, z, front b x, z, out x, z, thick, bottom, top at a, top at b,")
    w("\t-- run }: 8 thick on the higher side, the ground's 4-stud step inside it, its foot 1.2 under the lower ground, its top 1")
    w("\t-- over the ground it holds (a parapet), under a bridge's deck or sidewalk up to their underside")
    w("\tZH.walls = {")
    for x in G["walls"]:
        w("\t\t{ %s, %s, %s, %s, %s, %d }," % (nums(list(x["a"]) + list(x["b"]) + list(x["out"]), f3), f2(x["thick"]), f2(x["bottom"]), f2(x["top0"]),
                                                f2(x["top1"]), x["run"]))
    w("\t}")
    w("\t-- the parapets on the upper road's sidewalks along each bridge: { a x, z, b x, z, the walk's top at a, at b }")
    w("\tZH.parapets = {")
    for x in G["parapets"]:
        w("\t\t{ %s, %s, %s }," % (nums(list(x["a"]) + list(x["b"]), f3), f2(x["ya"]), f2(x["yb"])))
    w("\t}")
    # pavings, lots, courts
    w("\t-- 6. THE PAVINGS (the six courts at their pads, the three lots: finished small squares, no sign) { kind, name, 4 corners")
    w("\t-- x, z, top }; THE LOTS kept for a later job (a bank, two shops: the design's proposal): their door on AeroEast's walk")
    w("\tZH.pavings = {")
    for x in G["pavings"]:
        w("\t\t{ kind = %s, name = %s, q = { %s }, top = %s }," % (lua_str(x["kind"]), lua_str(x["name"]), nums([v for p in x["poly"] for v in p]), f2(x["top"])))
    w("\t}")
    w("\tZH.lots = {")
    for x in G["lots"]:
        w("\t\t{ id = %s, name = %s, door = { %s }, front = { %s }, w = %s, d = %s, q = { %s } }," % (lua_str(x["id"]), lua_str(x["name"]), nums(x["door"]),
                                                                                           nums(x["front"]), f2(x["w"]), f2(x["d"]), nums([v for p in x["poly"] for v in p])))
    w("\t}")
    # buildings
    w("\t-- 7. THE BUILDINGS (74: the design's 37 of the catalogue's Pack at x0.62 .. 0.70 and 37 of the city kit, look \"halo\",")
    w("\t-- x1, doors 7.5; six groups of three round a paved court): id, kind, x, z (its footprint's middle), fx / fz its front,")
    w("\t-- w along its front, d deep, pad (its base: its street's sidewalk ground where its street is level along its front,")
    w("\t-- else the plain's beyond the street's bank); Pack: model, scale, door; Kit: storeys, seed, maxParts (1.6 x the kit's")
    w("\t-- own cap: its side and back walls dressed where a curved street shows them)")
    w("\tZH.buildings = {")
    for b in G["buildings"]:
        parts = ['id = %s' % lua_str(b["id"]), 'kind = %s' % lua_str(b["kind"]), "x = %s" % f2(b["x"]), "z = %s" % f2(b["z"]), "fx = %s" % f3(b["fx"]),
                 "fz = %s" % f3(b["fz"]), "w = %s" % f2(b["w"]), "d = %s" % f2(b["d"]), "pad = %s" % f2(b["pad"]), 'street = %s' % lua_str(b["street"])]
        if b.get("group"):
            parts.append("group = %s" % lua_str(b["group"]))
        if b["kind"] == "Pack":
            parts += ['model = %s' % lua_str(b["model"]), "scale = %s" % f2(b["scale"])]
            if b.get("door"):
                parts.append("door = %s" % f2(b["door"]))
            parts.append("parts = %d" % b["parts"])
        else:
            parts += ["storeys = %d" % b["storeys"], "seed = %d" % b["seed"], "maxParts = %d" % b["maxParts"]]
        w("\t\t{ " + ", ".join(parts) + " },")
    w("\t}")
    # props
    w("\t-- 8. THE PROPS: trees { x, z, ground, model } (MapProps.Fall), benches { x, z, ground, facing x, z }; HALO GREEN's")
    w("\t-- plaza and fountain, its two paths, THE RING (an upright ring astride AeroEast: centre x, z, the height of its middle,")
    w("\t-- outer and inner radius, depth along the road, degrees a segment)")
    w("\tZH.trees = {")
    for t in G["trees"]:
        w("\t\t{ %s, %s, %s, %s }," % (f2(t["x"]), f2(t["z"]), f2(t["y"]), lua_str(t["model"])))
    w("\t}")
    w("\tZH.benches = {")
    for b in G["benches"]:
        w("\t\t{ %s, %s, %s, %s, %s }," % (f2(b["x"]), f2(b["z"]), f2(b["y"]), f3(b["fx"]), f3(b["fz"])))
    w("\t}")
    pl, fo, ri = G["plaza"], G["fountain"], G["ring"]
    w("\tZH.plaza = { x = %s, z = %s, r = %s, top = %s }" % (f2(pl["c"][0]), f2(pl["c"][1]), f2(pl["r"]), f2(G["base"] + 1.0)))
    w("\tZH.fountain = { x = %s, z = %s, r = %s }" % (f2(fo["c"][0]), f2(fo["c"][1]), f2(fo["r"])))
    w("\tZH.paths = {")
    for pa in G["paths"]:
        w("\t\t{ %s, %s, %s, %s, %s }," % (f2(pa["a"][0]), f2(pa["a"][1]), f2(pa["b"][0]), f2(pa["b"][1]), f2(pa["w"])))
    w("\t}")
    w("\tZH.ring = { x = %s, z = %s, hc = %s, rOut = %s, rIn = %s, depth = %s, step = %d }" % (f2(ri["x"]), f2(ri["z"]), f2(ri["hc"]), f2(ri["rOut"]),
                                                                                         f2(ri["rIn"]), f2(ri["depth"]), ri["step"]))
    gr = G["green"]
    w("\tZH.green = { x0 = %s, x1 = %s, zn = %s, zs = %s }" % (f2(gr["x0"]), f2(gr["x1"]), f2(gr["zn"]), f2(gr["zs"])))
    # removal data
    w("\t-- 9. WHAT GOES (72_district_H.lua \"clear\" moves it to ServerStorage.MXRemoved.DistrictH; \"netcut\" comments the chains")
    w("\t-- out of RoadNetwork's CITY2 block): City 2's road folders that go whole, the two it cuts (their pieces east of cutX),")
    w("\t-- the old junctions (stop signs within 40 go; AeroEast's at C2JE stays), the lights' poles of the two old crossings,")
    w("\t-- the 46 standing buildings (44 inside the edge, 2 of the 3 that straddle its west side: Cyan Way's gate meets their lots)")
    w("\tZH.goneChains = { %s }" % ", ".join(lua_str(n) for n in G["goneChains"]))
    w("\tZH.cutChains = { %s }" % ", ".join("%s = %s" % (k, lua_str(v)) for k, v in G["cutChains"].items()))
    w("\tZH.cutX = %s" % f2(G["cutX"]))
    w("\tZH.oldJunctions = { %s }" % ", ".join("%s = { %s }" % (k, nums(v)) for k, v in sorted(G["oldJunctions"].items())))
    w("\tZH.goneSignals = { %s }" % ", ".join(lua_str(n) for n in G["goneSignals"]))
    w("\tZH.keepStop = { %s }" % nums(G["keepStop"]))
    w("\tZH.goesBuildings = { %s }" % ", ".join(lua_str(s["name"]) for s in G["goesBuildings"]))
    w("\tZH.straddlers = {")
    for s in G["straddlers"]:
        w("\t\t{ %s, %s, %s, %s }," % (lua_str(s["name"]), f2(s["c"][0]), f2(s["c"][1]), lua_str(s["why"])))
    w("\t}")
    w("\t-- UI/MapData's City 2 footprints of the buildings that go (exact items of the buildings line's --[[C2B]] piece)")
    w("\tZH.mapCut = { %s }" % ", ".join(lua_str(x) for x in G["mapCut"]))
    w("\tZH.mapPieceCount = %d" % G["mapPieceCount"])
    # circles
    w("\t-- 10. THE BUDGET'S CIRCLES (within 1,024 of each: at most 12,500 parts and 165 lights)")
    w("\tZH.circles = {")
    for c in G["circles"]:
        w("\t\t{ %s, %s, %s }," % (lua_str(c[0]), f2(c[1]), f2(c[2])))
    w("\t}")
    # the ground
    g = G["ground"]
    w("\t-- 11. THE GROUND (W.height asks this first): the district's own, on its voxel columns (4 studs: x = x0 + 4 i + 2, z =")
    w("\t-- z0 + 4 k + 2), from tools/z5_gen.py: under every new deck its bed (the node - 1.4), under every sidewalk and 3 beyond")
    w("\t-- it 1.0 under its top, under every building and court its pad; the banks 1 up for 2 across from them (cuttings first,")
    w("\t-- then fills over them: where a bank meets a cutting the cutting's wall holds it, its 4-stud step inside the wall);")
    w("\t-- elsewhere the plain's -0.2. Packed as Sea Fan's (layouts/south.lua, Z3.grid): per column of x its first z column")
    w("\t-- (k0) and count (n); heights in tenths: a mark of 82 and two digits = the value + 1000, a mark of 81 and a digit = that")
    w("\t-- many + 2 of no change, any other = the change + 40; materials as runs (G Grass, D Ground: a letter and the run - 1)")
    w("\tZH.grid = { x0 = %d, z0 = %d, nx = %d, nz = %d }" % (g["x0"], g["z0"], g["nx"], g["nz"]))
    w("\tZH.grid.k0 = { %s }" % ", ".join(str(v) for v in g["k0"]))
    w("\tZH.grid.n = { %s }" % ", ".join(str(v) for v in g["n"]))
    w("\tZH.grid.h = %s" % lua_str(g["h"]))
    w("\tZH.grid.m = %s" % lua_str(g["m"]))
    alpha = "".join(chr(c) for c in range(33, 127) if chr(c) not in '"\\')
    w("\tdo")
    w("\t\tlocal A = {}")
    w("\t\tlocal alpha = %s" % lua_str(alpha))
    w("\t\tfor i = 1, #alpha do A[string.byte(alpha, i)] = i - 1 end")
    w("\t\tlocal g = ZH.grid")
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
    w('\t\t\tassert(#col == n and #mc == n, "Z5: the ground\'s column " .. i .. " does not unpack")')
    w("\t\t\tH[i], M[i] = col, mc")
    w("\t\tend")
    w('\t\tassert(hp == #hs + 1 and mp == #ms + 1, "Z5: the ground does not unpack to its end")')
    w("\t\tg.H, g.M = H, M")
    w("\tend")
    w('\tlocal MATNAME = { G = "Grass", D = "Ground" }')
    w("\t-- the district's ground at (x, z): its voxel column's value; nil outside the district")
    w("\tfunction ZH.groundAt(x: number, z: number): (number?, string?)")
    w("\t\tif not ZH.inDistrict(x, z) then return nil, nil end")
    w("\t\tlocal g = ZH.grid")
    w("\t\tlocal i = math.floor((x - g.x0) / 4) + 1")
    w("\t\tif i < 1 or i > g.nx then return nil, nil end")
    w("\t\tlocal k = math.floor((z - g.z0) / 4) + 1 - g.k0[i]")
    w("\t\tif k < 1 or k > g.n[i] then return nil, nil end")
    w("\t\treturn g.H[i][k] / 10, MATNAME[g.M[i][k]] or \"Grass\"")
    w("\tend")
    w("\tlocal height0 = W.height")
    w("\tfunction W.height(x: number, z: number): (number, string)")
    w("\t\tlocal h, m = ZH.groundAt(x, z)")
    w("\t\tif h then return h, m :: string end")
    w("\t\treturn height0(x, z)")
    w("\tend")
    # own deck check
    w("\t-- 12. THIS BLOCK'S OWN CHECK (it stands after the layout's: the same rule for its chains against every chain of the")
    w("\t-- mainland): no two decks overlap but round a node both use, or where they pass over and under each other 18+ apart")
    w("\tdo")
    w("\t\tlocal segs = {}")
    w("\t\tfor _, ch in W.Chains do")
    w("\t\t\tfor i = 2, #ch.pts do")
    w("\t\t\t\tlocal a, b = ch.pts[i - 1], ch.pts[i]")
    w("\t\t\t\tif i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end")
    w("\t\t\t\tif i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end")
    w("\t\t\t\ttable.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch })")
    w("\t\t\tend")
    w("\t\tend")
    w("\t\tlocal function sd(ax: number, az: number, bx: number, bz: number, x: number, z: number): (number, number)")
    w("\t\t\tlocal dx, dz = bx - ax, bz - az")
    w("\t\t\tlocal l2 = dx * dx + dz * dz")
    w("\t\t\tlocal u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0")
    w("\t\t\treturn math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2), u")
    w("\t\tend")
    w("\t\tlocal where = {}")
    w("\t\tfor _, ch in W.Chains do")
    w("\t\t\tfor i, n in ch.nodes do where[n] = ch.pts[i] end")
    w("\t\tend")
    w("\t\tlocal checked, overs = 0, 0")
    w("\t\tfor _, p in segs do")
    w("\t\t\tif not ZH.mine[p.ch.name] then continue end")
    w("\t\t\tfor _, q in segs do")
    w("\t\t\t\tif q == p or (ZH.mine[q.ch.name] and q.ch.name < p.ch.name) then continue end")
    w("\t\t\t\tif q.ch == p.ch then continue end")
    w("\t\t\t\tlocal reach = p.half + q.half")
    w("\t\t\t\tif math.max(math.abs(p.a.X - q.a.X), math.abs(p.a.Z - q.a.Z)) > 200 + reach then continue end")
    w("\t\t\t\tchecked += 1")
    w("\t\t\t\tlocal len = math.sqrt((p.b.X - p.a.X) ^ 2 + (p.b.Z - p.a.Z) ^ 2)")
    w("\t\t\t\tlocal n = math.max(2, math.ceil(len / 2))")
    w("\t\t\t\tfor k = 0, n do")
    w("\t\t\t\t\tlocal pp = p.a:Lerp(p.b, k / n)")
    w("\t\t\t\t\tlocal d, u = sd(q.a.X, q.a.Z, q.b.X, q.b.Z, pp.X, pp.Z)")
    w("\t\t\t\t\tif d < reach - 0.01 then")
    w("\t\t\t\t\t\tlocal pq = q.a:Lerp(q.b, u)")
    w("\t\t\t\t\t\tif math.abs(pp.Y - pq.Y) >= 18 then")
    w("\t\t\t\t\t\t\tovers += 1")
    w("\t\t\t\t\t\telse")
    w("\t\t\t\t\t\t\tlocal shared = false")
    w("\t\t\t\t\t\t\tfor _, nn in p.ch.nodes do")
    w("\t\t\t\t\t\t\t\tif table.find(q.ch.nodes, nn) and (V3(where[nn].X, 0, where[nn].Z) - V3(pp.X, 0, pp.Z)).Magnitude <= reach + 60 then shared = true end")
    w("\t\t\t\t\t\t\tend")
    w('\t\t\t\t\t\t\tassert(shared, ("Z5: decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, pp.X, pp.Z))')
    w("\t\t\t\t\t\tend")
    w("\t\t\t\t\tend")
    w("\t\t\t\tend")
    w("\t\t\tend")
    w("\t\tend")
    w("\t\tZH.ownCheck = { pairs = checked, overPoints = overs }")
    w("\tend")
    # maps, spots
    w("\t-- 13. THE MAPS' NAMES (W.Map.roads: 75_map.lua writes them into UI/MapRoadNames' NAMES; tools/z5_data/names.json gives the")
    w("\t-- same to contract M4) and the count's spots (90_check)")
    w("\tfor _, r in ZH.names do table.insert(W.Map.roads, r) end")
    w("\tfor _, c in ZH.circles do table.insert(W.Spots, { \"Z5 \" .. c[1], V3(c[2], 0, c[3]) }) end")
    w("end")
    return "\n".join(L) + "\n"


def main():
    src = open(BUILT, "rb").read()
    sha = hashlib.sha256(src).hexdigest().upper()
    assert sha == BUILT_SHA, "layouts/main.lua is not the file this block was made for: " + sha
    text = src.decode("utf-8")
    assert "\r" not in text
    tail = "return W\n"
    assert text.endswith(tail), "layouts/main.lua does not end with return W"
    outs = {}
    for letter, path in (("B", os.path.join(MX, "layouts", "main_z5.lua")), ("A", os.path.join(DATA, "main_z5_traffic_A.lua")),
                         ("C", os.path.join(DATA, "main_z5_traffic_C.lua"))):
        new = text[: len(text) - len(tail)] + block(letter) + tail
        for i, ch in enumerate(new):
            if ord(ch) > 127:
                raise SystemExit("non-ASCII at %d" % i)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(new)
        outs[letter] = (path, len(new.encode("utf-8")), hashlib.sha256(new.encode("utf-8")).hexdigest().upper())
    for k, v in outs.items():
        print("set %s: %s %d bytes SHA-256 %s" % (k, os.path.relpath(v[0], MX), v[1], v[2]))


if __name__ == "__main__":
    main()
