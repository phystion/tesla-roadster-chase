r"""tools/z2b_layout.py (contract Z2b, 2026-11-23): writes layouts/main_z2b.lua = layouts/main.lua (the built state, never
edited) + the block "CONTRACT Z2b" (STARBURST: tools/z2b_gen.py's roads, z2b_blocks.py's blocks, z2b_fill.py's
buildings and things) after contract Z2's block, a ground rule for the gardens in W.height, the spots and road names at
the end. And the two fallback variants of the AI traffic set (tools/z2b_data/main_z2b_traffic_B.lua, _C.lua: the same
file, the set letter changed).
    python -I tools/z2b_layout.py
"""
import hashlib
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import z2b_gen as G  # noqa: E402
import z2b_blocks as B
import z2b_relief as RL  # noqa: E402

WORK = os.path.dirname(HERE)
SRC = os.path.join(WORK, "layouts", "main.lua")
OUT = os.path.join(WORK, "layouts", "main_z2b.lua")
FILL = json.load(open(os.path.join(G.DATA, "z2b_fill.json")))
TAB = "\t"


def f2(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def lstr(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def flat_list(pts):
    return ", ".join("%s, %s" % (f2(p[0]), f2(p[1])) for p in pts)


def f3(v):
    s = ("%.3f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def chain_row(c):
    parts = ["n = %s" % lstr(c["name"]), "w = %d" % c["width"], "l = %d" % c["lanes"], "sp = %d" % c["speed"]]
    if c.get("tr"):
        parts.append("tr = %s" % lstr(c["tr"]))
    parts.append("lab = %s" % lstr(c["label"]))
    parts.append("ls = %d" % c["lampStep"])
    if c.get("trim0") is not None:
        parts.append("t0 = %s" % f2(c["trim0"]))
    if c.get("trim1") is not None:
        parts.append("t1 = %s" % f2(c["trim1"]))
    if c.get("lowStart"):
        parts.append("low = true")
    if c.get("closed"):
        parts.append("closed = true")
    if c.get("stop0"):
        parts.append("s0 = true")
    if c.get("stop1"):
        parts.append("s1 = true")
    js = []
    for j in c["junctions"]:
        js += [str(j["i"]), f2(j["half"])]
    parts.append("j = { %s }" % ", ".join(js))
    parts.append("nd = { %s }" % ", ".join(lstr(n) for n in c["nodes"]))
    parts.append("p = { %s }" % ", ".join("%s, %s, %s" % (f2(q[0]), f3(q[1]), f2(q[2])) for q in c["pts"]))
    return "{ " + ", ".join(parts) + " }"


LIGHTS = ["MXJ_400_m4340"]


def block_text(trafficSet, lights=None):
    global LIGHTS
    LIGHTS = lights if lights is not None else []
    L = []
    w = L.append
    w("----------------------------------------------------------------------------------------")
    w("-- CONTRACT Z2b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, \"STARBURST\" (Jackpot City's south")
    w("-- half: the grid's four blocks inside its SEAMS, the standing streets that stay: AvWest x -300, the wide street z -5,480,")
    w("-- AvEast x 1,300, street 0 z -4,200). Its two cross streets JSt1_0 / JSt1_1 (z -4,840), the Strip's stretch between")
    w("-- the seams and contract Z2's two court streets inside (JDriveW2, JCourtE2) go; in their place A STAR: JACKPOT CIRCUS")
    w("-- (radius 130, 40 wide, a furnished island) at the old crossing (400, -4,840); six avenues radiate from it: the Strip")
    w("-- itself north and south (52, the spine: straight on x 400 under NEON MILE's four gates there) and four streets at 56,")
    w("-- 122, 236 and 302 degrees (36: Ace, King, Queen and Jack Avenue); two ring streets cross them, the Crown Ring (radius")
    w("-- 320) and the Golden Ring (radius 500, the rim: the avenues end on it); past the rim Ace and King Avenue run on as")
    w("-- lanes (24: Diamond Lane, Heart Lane) hooking round into Spade Street, Queen and Jack Avenue as lanes to turning")
    w("-- courts (Chip Lane, Token Lane); the old cross street's line comes in from each avenue as a leg to the rim (Spade")
    w("-- Street east, Club Street west: as JSt1_1 / JSt1_0 met the avenues, square, a stop line). The Strip north of the")
    w("-- district is laid again from a joint at (400, -5,382), 1,200 studs (5 lamp steps, 40 paint periods) north of where")
    w("-- its deck began, so every lamp and dash of it outside stays where it stands.")
    w("-- The plan: reports/Z2b_plan.png, Z2b_plan_big.png; the numbers and checks: reports/Z2b.md; the data is made by")
    w("-- tools/z2b_gen.py, z2b_blocks.py and z2b_fill.py and written here by tools/z2b_layout.py (never by hand).")
    w("-- 72_district_J.lua builds everything of it that is not a road from W.Z2b.")
    w("-- How the chains are made: root MXMain (laid by 40_roads.lua per chain); node names MXJ_S.. (45_signals' Jackpot pass,")
    w("-- prefix MXJ_, stands their stop signs); a road that gives way STARTS at its junction under the other's deck (lowStart,")
    w("-- its tuck by the pilot's joint rule); a stretch that gives way at both ends is two chains meeting end to end in a")
    w("-- straight chord; every curve in chords of 44 or less.")
    w("-- AI TRAFFIC: W.Z2b.Traffic (true) with the set W.Z2b.Set: \"A\" (delivered) = the Strip through Jackpot Circus, and an")
    w("-- east-west way through it: Spade Street, the rim to Ace Avenue, Ace Avenue, the circus, Queen Avenue, the rim to Club")
    w("-- Street, Club Street; \"B\" = the Strip and the east half of that way; \"C\" = the Strip and the circus alone. The rim")
    w("-- never carries traffic across the Strip (reports/Z2b.md 'AI traffic': the planner dropped tours there).")
    w("----------------------------------------------------------------------------------------")
    w("do")
    w(TAB + "local Z2 = W.Z2")
    w(TAB + "local ZB = { Traffic = true, Set = %s } -- THE SWITCH: true = the district's main streets carry AI traffic (the set: A, B or C)" % lstr(trafficSet))
    w(TAB + "W.Z2b = ZB")
    w(TAB + "ZB.seam = { -300, -5480, 1300, -5480, 1300, -4200, -300, -4200 }")
    w(TAB + "ZB.prefix = \"MXJ_S\"")
    w(TAB + "ZB.centre = V3(400, 0, -4840)")
    w(TAB + "-- a point inside the seams' middle lines")
    w(TAB + "local function inDistrict(x: number, z: number): boolean")
    w(TAB + TAB + "return x > -300 and x < 1300 and z > -5480 and z < -4200")
    w(TAB + "end")
    w(TAB + "ZB.inDistrict = inDistrict")
    w(TAB + "local function drop(list: { any }, bad: (any) -> boolean): { any }")
    w(TAB + TAB + "local out = {}")
    w(TAB + TAB + "for _, v in list do")
    w(TAB + TAB + TAB + "if not bad(v) then table.insert(out, v) end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "return out")
    w(TAB + "end")
    w(TAB + "-- 1. THE CHAINS THAT GO (the grid's two cross streets inside, contract Z2's two court streets); Z2's lists lose")
    w(TAB + "-- their legs, plates, fills, cuts and pads, and the service alley's cuts (its things stood inside)")
    w(TAB + "ZB.gone = { \"JSt1_0\", \"JSt1_1\", \"JDriveW2\", \"JCourtE2\" }")
    w(TAB + "local GONE = {}")
    w(TAB + "for _, n in ZB.gone do GONE[n] = true end")
    w(TAB + "local kept = {}")
    w(TAB + "for _, ch in W.Chains do")
    w(TAB + TAB + "if not GONE[ch.name] then table.insert(kept, ch) end")
    w(TAB + "end")
    w(TAB + "assert(#W.Chains - #kept == #ZB.gone, \"Z2b: a chain to go is not in the layout\")")
    w(TAB + "W.Chains = kept")
    w(TAB + "local LEGS = { MXJ_m300_m4840 = true, MXJ_1300_m4840 = true } -- (the two court streets' legs: no other leg of Z2's there)")
    w(TAB + "for _, n in { \"JDriveW2\", \"JCourtE2\" } do Z2.chains[n] = nil end")
    w(TAB + "Z2.order = drop(Z2.order, function(n) return GONE[n] end)")
    w(TAB + "Z2.legs = drop(Z2.legs, function(l) return LEGS[l.node] end)")
    w(TAB + "Z2.plates = drop(Z2.plates, function(p) return LEGS[p.at] end)")
    w(TAB + "Z2.fills = drop(Z2.fills, function(p) return LEGS[p.at] end)")
    w(TAB + "Z2.cuts = drop(Z2.cuts, function(c) return LEGS[c.by] or c.by == \"the service alley\" end)")
    w(TAB + "Z2.pads = drop(Z2.pads, function(p) return GONE[p.name] end)")
    w(TAB + "Z2.placeCuts = drop(Z2.placeCuts, function(c) return c.by == \"the service alley\" end)")
    w(TAB + "for _, g in W.Grids do")
    w(TAB + TAB + "if g.tag == \"J\" then")
    w(TAB + TAB + TAB + "local legs = {}")
    w(TAB + TAB + TAB + "for _, i in Z2.legs do")
    w(TAB + TAB + TAB + TAB + "local a = i.c + i.u * i.t0")
    w(TAB + TAB + TAB + TAB + "table.insert(legs, { x0 = a.X, z0 = a.Z, x1 = a.X + i.u.X * 300, z1 = a.Z + i.u.Z * 300 })")
    w(TAB + TAB + TAB + "end")
    w(TAB + TAB + TAB + "g.diagonal = { cuts = Z2.cuts, legs = legs, width = g.diagonal.width }")
    w(TAB + TAB + "end")
    w(TAB + "end")
    w(TAB + "-- 2. LIGHTS: the old crossing in the middle (the circus now) leaves W.Signals; the seam's lit crossings keep theirs")
    w(TAB + "ZB.signalsGone = { \"MXJ_400_m4840\" }")
    w(TAB + "W.Signals = drop(W.Signals, function(n) return table.find(ZB.signalsGone, n) ~= nil end)")
    w(TAB + "-- no new light (the planner runs best without one: reports/Z2b.md)")
    w(TAB + "ZB.lights = { %s }" % ", ".join(lstr(n) for n in LIGHTS))
    w(TAB + "for _, n in ZB.lights do table.insert(W.Signals, n) end")
    w(TAB + "-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr the traffic sets it is in (A, B, C), lab the map's name,")
    w(TAB + "-- ls lampStep, t0 / t1 trims, low lowStart, closed, s0 / s1 stop lines, j junction marks (point, half), nd nodes,")
    w(TAB + "-- p points (x, y, z: y the street's height, its deck's top 0.4 over it; contract G1, the relief: tools/z2b_heights.py)")
    w(TAB + "local CH = {")
    for c in G.CH:
        if c.get("again"):
            continue
        w(TAB + TAB + chain_row(c) + ",")
    w(TAB + "}")
    js = G.STAND["JStrip"]
    st = [c for c in G.CH if c.get("again")][0]
    w(TAB + "-- 4. THE STRIP north of the district: laid again from the joint MXJ_SJN (its stretch inside replaced by JStarN /")
    w(TAB + "-- JStarS); its options as they stand. JStarS takes the Strip's place in the chain order (the lit crossing at")
    w(TAB + "-- MXJ_400_m4200 keeps its first neighbour north: its light phases as they are)")
    w(TAB + "local strip")
    w(TAB + "for _, ch in W.Chains do")
    w(TAB + TAB + "if ch.name == \"JStrip\" then strip = ch end")
    w(TAB + "end")
    w(TAB + "assert(strip and strip.nodes[3] == \"MXJ_400_m5480\", \"Z2b: the Strip is not as it was built\")")
    pts = ", ".join("V3(%s, 0, %s)" % (f2(p[0]), f2(p[2])) for p in st["pts"])
    w(TAB + "strip.pts = { %s }" % pts)
    w(TAB + "strip.nodes = { %s }" % ", ".join(lstr(n) for n in st["nodes"]))
    w(TAB + "strip.trim0 = nil")
    w(TAB + "strip.junctions = { %s }" % ", ".join("{ i = %d, half = %s }" % (j["i"], f2(j["half"])) for j in st["junctions"]))
    w(TAB + "ZB.chains, ZB.names = {}, {}")
    w(TAB + "local STRIP_AT = table.find(W.Chains, strip)")
    w(TAB + "for _, c in CH do")
    w(TAB + TAB + "local pts = {}")
    w(TAB + TAB + "for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end")
    w(TAB + TAB + "assert(#pts == #c.nd, \"Z2b: \" .. c.n .. \": points and nodes differ\")")
    w(TAB + TAB + "local js = {}")
    w(TAB + TAB + "for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end")
    w(TAB + TAB + "local on = ZB.Traffic and c.tr ~= nil and string.find(c.tr, ZB.Set, 1, true) ~= nil")
    w(TAB + TAB + "local ch = { name = c.n, kind = \"road\", width = c.w, lanes = c.l, speed = c.sp, root = \"MXMain\", district = \"Jackpot\",")
    w(TAB + TAB + TAB + "traffic = if on then nil else false, lampStep = c.ls, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,")
    w(TAB + TAB + TAB + "closed = c.closed, stop0 = c.s0, stop1 = c.s1, junctions = js }")
    w(TAB + TAB + "if c.n == \"JStarS\" then")
    w(TAB + TAB + TAB + "table.insert(W.Chains, STRIP_AT, ch)")
    w(TAB + TAB + "else")
    w(TAB + TAB + TAB + "table.insert(W.Chains, ch)")
    w(TAB + TAB + "end")
    w(TAB + TAB + "table.insert(ZB.chains, c.n)")
    w(TAB + TAB + "table.insert(ZB.names, { c.n, c.lab })")
    w(TAB + "end")
    w(TAB + "ZB.again = { \"JStrip\" } -- (laid again shorter: its old folder is kept for undo)")
    # junctions
    w(TAB + "-- the district's junctions: node, x, z, kind (circus | cross | tee), the road that runs on")
    w(TAB + "ZB.junctions = {")
    for jn in junctions():
        w(TAB + TAB + "{ %s, %s, %s, %s, %s }," % (lstr(jn[0]), f2(jn[1]), f2(jn[2]), lstr(jn[3]), lstr(jn[4])))
    w(TAB + "}")
    # gates
    w(TAB + "-- NEON MILE's four gates inside (66_quests_mx.lua: JACKPOT.strip, thirds of each block; fixed): chain, x, z")
    w(TAB + "ZB.gates = { { \"JStarS\", 400, -4413.33 }, { \"JStarS\", 400, -4626.67 }, { \"JStarN\", 400, -5053.33 }, { \"JStarN\", 400, -5266.67 } }")
    # courts (lane ends)
    w(TAB + "-- the west lanes' turning courts: chain, x, z, radius, the pad less the lane's own deck in triangles (0.05 under the")
    w(TAB + "-- decks' top, as contract Z2's courts)")
    w(TAB + "ZB.courts = {")
    for c in G.CH:
        if c.get("court"):
            tris = court_tris(c)
            w(TAB + TAB + "{ %s, %s, %s, %s, tris = { %s } }," % (lstr(c["name"]), f2(c["court"]["at"][0]), f2(c["court"]["at"][1]), f2(c["court"]["r"]),
                                                             ", ".join("{ " + ", ".join(f2(v) for p in t for v in p) + " }" for t in tris)))
    w(TAB + "}")
    # blocks
    w(TAB + "-- 5. THE BLOCKS (72_district_J.lua): id, kind (square | court | carpark | yard | garden), the kerb (the decks' edges),")
    w(TAB + "-- the lot (inside the sidewalk ring)")
    w(TAB + "ZB.blocks = {")
    for b in B.BLOCKS:
        w(TAB + TAB + "{ id = %s, kind = %s, level = %s, kerb = { %s }, lot = { %s } }," % (lstr(b["id"]), lstr(b["kind"]), f3(RL.LEVEL[b["id"]]),
                                                                              flat_list(b["kerb"]), flat_list(b["lot"])))
    w(TAB + "}")
    w(TAB + "-- the sidewalk pieces (each block's ring: kerb edge and inner edge, mitred; 3 points = a corner triangle): each corner")
    w(TAB + "-- x, top, z (the top 0.8 over its street's y: every piece follows its street)")
    w(TAB + "ZB.walks = {")
    for bid, q in RL.WALKS3:
        w(TAB + TAB + "{ %s }," % ", ".join("%s, %s, %s" % (f2(c[0]), f3(c[1]), f2(c[2])) for c in q))
    w(TAB + "}")
    w(TAB + "-- THE RETAINING WALLS (contract G1): every stretch of a lot's edge more than a step (1) off its sidewalk: block,")
    w(TAB + "-- x0, z0, x1, z1 (the lot's edge: the wall's middle line, 5 thick), bottom0, bottom1, top0, top1 (1.2 under the lower")
    w(TAB + "-- ground, 1 over the higher top), run (one Model per run)")
    w(TAB + "ZB.walls = {")
    for wl in RL.WALLS:
        w(TAB + TAB + "{ %s, %s }," % (lstr(wl[0]), ", ".join(f3(v) for v in wl[1:9]) + ", %d" % wl[9]))
    w(TAB + "}")
    m = RL.MOUND
    w(TAB + "-- THE MOUND: the island's plaza (radius r at y, its paving's top 0.6 over), its ring wall (r .. r + wall), the spiral")
    w(TAB + "-- ramp (rIn .. rOut) from azimuth a0 to a1 (ramp: azimuth, its top over the island's paving), the landing to a2")
    w(TAB + "ZB.mound = { c = V3(%s, 0, %s), r = %s, wall = %s, y = %s, rIn = %s, rOut = %s, side = %s, a0 = %s, a1 = %s, a2 = %s," % (
        f2(m["c"][0]), f2(m["c"][1]), f2(m["r"]), f2(m["wall"]), f2(m["y"]), f2(m["rIn"]), f2(m["rOut"]), f2(m["side"]), f2(m["a0"]), f2(m["a1"]), f2(m["a2"])))
    w(TAB + TAB + "ramp = { %s } }" % ", ".join("{ %s, %s }" % (f2(a), f3(y)) for a, y in RL.RAMP_PTS))
    pt = RL.PIT
    w(TAB + "-- THE PIT: block, its ramp's way out (dx, dz), width, side walls, the ramp's pieces (radius from the circus' centre, top)")
    w(TAB + "ZB.pit = { block = %s, dx = %s, dz = %s, w = %s, side = %s, ramp = { %s } }" % (
        lstr(pt["block"]), "%.5f" % RL.PIT_DIR[0], "%.5f" % RL.PIT_DIR[1], f2(pt["w"]), f2(pt["side"]),
        ", ".join("{ %s, %s }" % (f2(r), f3(y)) for r, y in RL.PIT_PTS)))
    k = RL.KICKER
    w(TAB + "-- THE KICKER: Chip Lane's crest (x, z) and the run-out's stripes past it: x0, z0, x1, z1, y (the deck's top), colour")
    w(TAB + "ZB.kicker = { lane = %s, crest = { %s, %s }, marks = { %s } }" % (lstr(k["lane"]), f2(k["crest"][0]), f2(k["crest"][1]),
        ", ".join("{ %s, %s, %s, %s, %s, %s }" % (f2(a), f2(b2), f2(c2), f2(d2), f3(e2), lstr(g2)) for a, b2, c2, d2, e2, g2 in k["marks"])))
    w(TAB + "-- the pavings: block, kind, triangles (x, z, x, z, x, z)")
    w(TAB + "ZB.pavings = {")
    for p in FILL["pavings"]:
        w(TAB + TAB + "{ block = %s, kind = %s, tris = { %s } }," % (lstr(p["block"]), lstr(p["kind"]), ", ".join("{ " + ", ".join(f2(v) for v in t) + " }" for t in p["tris"])))
    w(TAB + "}")
    w(TAB + "-- the gardens' ground (grass by terrain: W.height below)")
    w(TAB + "ZB.grass = {")
    for b in B.BLOCKS:
        if b["kind"] == "garden":
            w(TAB + TAB + "{ %s }," % flat_list(b["lot"]))
    w(TAB + "}")
    w(TAB + "-- the car parks' bays: painted lines x0, z0, x1, z1")
    w(TAB + "ZB.bays = {")
    for ln in FILL["bays"]:
        w(TAB + TAB + "{ %s }," % ", ".join(f2(v) for v in ln))
    w(TAB + "}")
    w(TAB + "-- 6. THE BUILDINGS: id, model (57_fill.lua's catalogue, or KIT = the city kit's, 78_citykit.lua), scale, centre x, z,")
    w(TAB + "-- front x, z (toward its street or court), width, depth, height, block, group, kind (Pack | Prefab | Kit), storeys")
    w(TAB + "-- (Kit), door height, base (its foot: its block's paving), the kit's style and seed. Every catalogue design at its")
    w(TAB + "-- proper scale (Pack x0.62 .. 1, Prefab x0.9 .. 1; doors 6.2 and more); the kit's at x1 on its 7.5 grid (storeys 15)")
    w(TAB + "ZB.buildings = {")
    for b in FILL["buildings"]:
        w(TAB + TAB + "{ %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %d, %s, %s, %s, %d }," % (
            lstr(b["id"]), lstr(b["model"]), f2(b["scale"]), f2(b["cx"]), f2(b["cz"]), "%.4f" % b["fx"], "%.4f" % b["fz"], f2(b["w"]), f2(b["d"]),
            f2(b["h"]), lstr(b["block"]), lstr(b["group"] or ""), lstr(b["kind"]), b["storeys"] or 0, f2(b["door"]), f3(b["base"]),
            lstr(b.get("style", "")), b.get("seed", 0)))
    w(TAB + "}")
    w(TAB + "-- THE KIT'S BUDGET (72 \"apply\": Kit.estimate at run time): the offline count took 60 parts for a two-storey kit")
    w(TAB + "-- building up to 30 x 37.5, 75 a bigger one, 90 for three storeys (the coordinator's estimate); with those the densest")
    w(TAB + "-- 1,024 circle had this many parts to spare (tools/z2b_check.py 6, less the model's own error): if the kit's real")
    w(TAB + "-- estimates come to more, the frontage kit buildings go, the last laid first, until they fit")
    w(TAB + "ZB.kitSlack = 1000")
    w(TAB + "-- the L / U / pair groups round paved courts: id, kind, block, the court's middle x, z, its buildings")
    w(TAB + "ZB.groups = {")
    for g in FILL["groups"]:
        w(TAB + TAB + "{ %s, %s, %s, %s, %s, { %s } }," % (lstr(g["id"]), lstr(g["kind"]), lstr(g["block"]), f2(g["court"][0]), f2(g["court"][1]),
                                                       ", ".join(lstr(x) for x in g["buildings"])))
    w(TAB + "}")
    w(TAB + "-- trees: x, z, kind (57_fill's Fall props); benches: x, z, facing x, z")
    w(TAB + "ZB.trees = {")
    allt = FILL["trees"] + FILL["circus"]["palms"]
    for t in allt:
        w(TAB + TAB + "{ %s, %s, %s }," % (f2(t[0]), f2(t[1]), lstr(t[2])))
    w(TAB + "}")
    w(TAB + "ZB.benches = {")
    for bn in FILL["benches"] + FILL["circus"]["benches"]:
        w(TAB + TAB + "{ %s, %s, %s, %s }," % (f2(bn["x"]), f2(bn["z"]), "%.4f" % bn["fx"], "%.4f" % bn["fz"]))
    w(TAB + "}")
    ci = FILL["circus"]
    w(TAB + "-- 7. JACKPOT CIRCUS's island: the Lucky Star (a gilded star on a marble obelisk on a stepped plinth in a fountain")
    w(TAB + "-- basin), its lamps (x, z, the arm's way x, z)")
    w(TAB + "ZB.circus = {")
    w(TAB + TAB + "centre = V3(400, 0, -4840),")
    w(TAB + TAB + "plinth = { %s }," % ", ".join("{ %s, %s }" % (f2(a), f2(b2)) for a, b2 in ci["plinth"]))
    w(TAB + TAB + "basin = { rOut = %s, rIn = %s, h = %s, n = %d }," % (f2(ci["basin"]["rOut"]), f2(ci["basin"]["rIn"]), f2(ci["basin"]["h"]), ci["basin"]["n"]))
    w(TAB + TAB + "shaft = { %s }," % ", ".join("{ %s, %s }" % (f2(a), f2(b2)) for a, b2 in ci["shaft"]))
    w(TAB + TAB + "star = { r = %s, inner = %s, gap = %s }," % (f2(ci["star"]["r"]), f2(ci["star"]["inner"]), f2(ci["star"]["gap"])))
    w(TAB + TAB + "lamps = { %s }," % ", ".join("{ %s, %s, %s, %s }" % (f2(l["x"]), f2(l["z"]), "%.4f" % l["ix"], "%.4f" % l["iz"]) for l in ci["lamps"]))
    w(TAB + "}")
    w(TAB + "ZB.look = { walls = { { 236, 224, 196 }, { 226, 200, 152 }, { 212, 166, 140 }, { 196, 128, 96 }, { 222, 196, 150 }, { 232, 214, 178 } },")
    w(TAB + TAB + "trim = { 200, 162, 64 } }")
    w(TAB + "local GRASS = {}")
    w(TAB + "for _, g in ZB.grass do")
    w(TAB + TAB + "local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge")
    w(TAB + TAB + "for i = 1, #g, 2 do")
    w(TAB + TAB + TAB + "x0, x1, z0, z1 = math.min(x0, g[i]), math.max(x1, g[i]), math.min(z0, g[i + 1]), math.max(z1, g[i + 1])")
    w(TAB + TAB + "end")
    w(TAB + TAB + "table.insert(GRASS, { poly = g, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })")
    w(TAB + "end")
    w(TAB + "function ZB.grassAt(x: number, z: number): boolean")
    w(TAB + TAB + "for _, g in GRASS do")
    w(TAB + TAB + TAB + "if x > g.x0 and x < g.x1 and z > g.z0 and z < g.z1 then")
    w(TAB + TAB + TAB + TAB + "local s, ins = g.poly, false")
    w(TAB + TAB + TAB + TAB + "local n = #s // 2")
    w(TAB + TAB + TAB + TAB + "for i = 1, n do")
    w(TAB + TAB + TAB + TAB + TAB + "local j = i % n + 1")
    w(TAB + TAB + TAB + TAB + TAB + "local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]")
    w(TAB + TAB + TAB + TAB + TAB + "if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
    w(TAB + TAB + TAB + TAB + "end")
    w(TAB + TAB + TAB + TAB + "if ins then return true end")
    w(TAB + TAB + TAB + "end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "return false")
    w(TAB + "end")
    w(TAB + "-- THE GROUND (contract G1: the layout's own, W.height asks ZB.groundAt first inside the seams): in a lot its level")
    w(TAB + "-- 0.2 under (a garden's grass, a paving on the rest; THE MOUND's plaza, ramp and landing and THE PIT's ramp their own);")
    w(TAB + "-- on a sidewalk its street's y 0.2 under; on a deck 1.4 under (40_roads' cap lowers it 1.2 more); nil elsewhere")
    w(TAB + "local LOTS = {}")
    w(TAB + "for _, b in ZB.blocks do")
    w(TAB + TAB + "local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge")
    w(TAB + TAB + "for i = 1, #b.lot, 2 do")
    w(TAB + TAB + TAB + "x0, x1, z0, z1 = math.min(x0, b.lot[i]), math.max(x1, b.lot[i]), math.min(z0, b.lot[i + 1]), math.max(z1, b.lot[i + 1])")
    w(TAB + TAB + "end")
    w(TAB + TAB + "table.insert(LOTS, { b = b, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })")
    w(TAB + "end")
    w(TAB + "local function inPoly(s: { number }, x: number, z: number): boolean")
    w(TAB + TAB + "local ins = false")
    w(TAB + TAB + "local n = #s // 2")
    w(TAB + TAB + "for i = 1, n do")
    w(TAB + TAB + TAB + "local j = i % n + 1")
    w(TAB + TAB + TAB + "local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]")
    w(TAB + TAB + TAB + "if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "return ins")
    w(TAB + "end")
    w(TAB + "ZB.inPoly = inPoly")
    w(TAB + "-- the district's decks' middle lines in a 64-stud grid: { ax, az, ay, bx, bz, by, half }")
    w(TAB + "local SEG = {}")
    w(TAB + "for _, ch in W.Chains do")
    w(TAB + TAB + "if table.find(ZB.chains, ch.name) then")
    w(TAB + TAB + TAB + "for i = 2, #ch.pts do")
    w(TAB + TAB + TAB + TAB + "local a, b = ch.pts[i - 1], ch.pts[i]")
    w(TAB + TAB + TAB + TAB + "local s = { a.X, a.Z, a.Y, b.X, b.Z, b.Y, ch.width / 2 }")
    w(TAB + TAB + TAB + TAB + "for gx = math.floor((math.min(a.X, b.X) - 40) / 64), math.floor((math.max(a.X, b.X) + 40) / 64) do")
    w(TAB + TAB + TAB + TAB + TAB + "for gz = math.floor((math.min(a.Z, b.Z) - 40) / 64), math.floor((math.max(a.Z, b.Z) + 40) / 64) do")
    w(TAB + TAB + TAB + TAB + TAB + TAB + "local key = gx * 4096 + gz")
    w(TAB + TAB + TAB + TAB + TAB + TAB + "SEG[key] = SEG[key] or {}")
    w(TAB + TAB + TAB + TAB + TAB + TAB + "table.insert(SEG[key], s)")
    w(TAB + TAB + TAB + TAB + TAB + "end")
    w(TAB + TAB + TAB + TAB + "end")
    w(TAB + TAB + TAB + "end")
    w(TAB + TAB + "end")
    w(TAB + "end")
    w(TAB + "-- the street's y at (x, z) and how far off its deck's middle line (nil: no deck of the district within 40)")
    w(TAB + "function ZB.streetAt(x: number, z: number): (number?, number?, number?)")
    w(TAB + TAB + "local list = SEG[math.floor(x / 64) * 4096 + math.floor(z / 64)]")
    w(TAB + TAB + "if not list then return nil end")
    w(TAB + TAB + "local best, y, half = math.huge, 0, 0")
    w(TAB + TAB + "for _, s in list do")
    w(TAB + TAB + TAB + "local dx, dz = s[4] - s[1], s[5] - s[2]")
    w(TAB + TAB + TAB + "local L2 = dx * dx + dz * dz")
    w(TAB + TAB + TAB + "local t = if L2 < 1e-12 then 0 else math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / L2, 0, 1)")
    w(TAB + TAB + TAB + "local qx, qz = s[1] + dx * t, s[2] + dz * t")
    w(TAB + TAB + TAB + "local d = math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2)")
    w(TAB + TAB + TAB + "if d < best then best, y, half = d, s[3] + (s[6] - s[3]) * t, s[7] end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "if best > 40 then return nil end")
    w(TAB + TAB + "return y, best, half")
    w(TAB + "end")
    w(TAB + "local M, PIT = ZB.mound, ZB.pit")
    w(TAB + "local function moundAt(x: number, z: number): number?")
    w(TAB + TAB + "local r = math.sqrt((x - M.c.X) ^ 2 + (z - M.c.Z) ^ 2)")
    w(TAB + TAB + "if r <= M.r then return M.y - 0.2 end")
    w(TAB + TAB + "if r < M.r or r > M.rOut then return nil end")
    w(TAB + TAB + "local a = math.deg(math.atan2(x - M.c.X, -(z - M.c.Z))) % 360")
    w(TAB + TAB + "local da = (a - M.a0) % 360")
    w(TAB + TAB + "if da <= M.a1 - M.a0 and r >= M.rIn then")
    w(TAB + TAB + TAB + "local aa = M.a0 + da")
    w(TAB + TAB + TAB + "for k = 1, #M.ramp - 1 do")
    w(TAB + TAB + TAB + TAB + "local p, q = M.ramp[k], M.ramp[k + 1]")
    w(TAB + TAB + TAB + TAB + "if aa >= p[1] and aa <= q[1] then return p[2] + (q[2] - p[2]) * (aa - p[1]) / (q[1] - p[1]) - 0.2 end")
    w(TAB + TAB + TAB + "end")
    w(TAB + TAB + "elseif da > M.a1 - M.a0 and da <= M.a2 - M.a0 then -- (the landing: in over the ring wall's gap to the plaza)")
    w(TAB + TAB + TAB + "return M.y - 0.2")
    w(TAB + TAB + "end")
    w(TAB + TAB + "return nil")
    w(TAB + "end")
    w(TAB + "local function pitAt(x: number, z: number): number?")
    w(TAB + TAB + "local v = (x - ZB.centre.X) * PIT.dx + (z - ZB.centre.Z) * PIT.dz")
    w(TAB + TAB + "local u = (x - ZB.centre.X) * -PIT.dz + (z - ZB.centre.Z) * PIT.dx")
    w(TAB + TAB + "if math.abs(u) > PIT.w / 2 then return nil end")
    w(TAB + TAB + "local r0, r1 = PIT.ramp[1][1], PIT.ramp[#PIT.ramp][1]")
    w(TAB + TAB + "if v > r0 or v < r1 then return nil end")
    w(TAB + TAB + "for k = 1, #PIT.ramp - 1 do")
    w(TAB + TAB + TAB + "local p, q = PIT.ramp[k], PIT.ramp[k + 1]")
    w(TAB + TAB + TAB + "if v <= p[1] and v >= q[1] then return p[2] + (q[2] - p[2]) * (p[1] - v) / (p[1] - q[1]) - 1.0 end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "return nil")
    w(TAB + "end")
    w(TAB + "function ZB.groundAt(x: number, z: number): (number?, string?)")
    w(TAB + TAB + "if not inDistrict(x, z) then return nil end")
    w(TAB + TAB + "for _, l in LOTS do")
    w(TAB + TAB + TAB + "if x > l.x0 and x < l.x1 and z > l.z0 and z < l.z1 and inPoly(l.b.lot, x, z) then")
    w(TAB + TAB + TAB + TAB + "if l.b.id == \"island\" then")
    w(TAB + TAB + TAB + TAB + TAB + "local h = moundAt(x, z)")
    w(TAB + TAB + TAB + TAB + TAB + "if h then return h, \"Pavement\" end")
    w(TAB + TAB + TAB + TAB + "elseif l.b.id == PIT.block then")
    w(TAB + TAB + TAB + TAB + TAB + "local h = pitAt(x, z)")
    w(TAB + TAB + TAB + TAB + TAB + "if h then return h, \"Pavement\" end")
    w(TAB + TAB + TAB + TAB + "end")
    w(TAB + TAB + TAB + TAB + "return l.b.level - 0.2, if l.b.kind == \"garden\" then \"Grass\" else \"Pavement\"")
    w(TAB + TAB + TAB + "end")
    w(TAB + TAB + "end")
    w(TAB + TAB + "local y, d, half = ZB.streetAt(x, z)")
    w(TAB + TAB + "if not y then return nil end")
    w(TAB + TAB + "if d <= half then return y - 1.4, \"Ground\" end")
    w(TAB + TAB + "return y - 0.2, \"Pavement\"")
    w(TAB + "end")
    w(TAB + "ZB.spots = { { \"Starburst's circus (Z2b)\", V3(400, 0, -4840) }, { \"Starburst's rim, east (Z2b)\", V3(900, %s, -4840) } }" % f3(
        [c for c in G.CH if c["name"] == "JStarFeedE"][0]["pts"][0][1]))
    w("end")
    return "\n".join(L) + "\n"


def clip_half(poly, a, nrm):
    out = []
    n = len(poly)
    for i in range(n):
        p, q = poly[i], poly[(i + 1) % n]
        dp = (p[0] - a[0]) * nrm[0] + (p[1] - a[1]) * nrm[1]
        dq = (q[0] - a[0]) * nrm[0] + (q[1] - a[1]) * nrm[1]
        if dp >= 0:
            out.append(p)
        if (dp >= 0) != (dq >= 0):
            t = dp / (dp - dq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def area(poly):
    a = 0.0
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        a += p[0] * q[1] - q[0] * p[1]
    return abs(a) / 2


def minus(poly, obs):
    """a convex polygon less a convex one: convex pieces (layout W.Z2.minus)"""
    out, rest = [], poly
    o = 1 if sum(obs[i][0] * obs[(i + 1) % len(obs)][1] - obs[(i + 1) % len(obs)][0] * obs[i][1] for i in range(len(obs))) > 0 else -1
    for i in range(len(obs)):
        a, b = obs[i], obs[(i + 1) % len(obs)]
        d = (b[0] - a[0], b[1] - a[1])
        l = math.hypot(*d)
        inward = (-d[1] / l * o, d[0] / l * o)
        outside = clip_half(rest, a, (-inward[0], -inward[1]))
        if len(outside) >= 3 and area(outside) > 0.05:
            out.append(outside)
        rest = clip_half(rest, a, inward)
        if len(rest) < 3 or area(rest) < 0.05:
            break
    return out


def court_tris(c):
    from z2b_geom import deck_quads
    cx, cz = c["court"]["at"]
    r = c["court"]["r"]
    circle = [(cx + r * math.cos(2 * math.pi * k / 24), cz + r * math.sin(2 * math.pi * k / 24)) for k in range(24)]
    pieces = [circle]
    for q in deck_quads(c):
        nxt = []
        for pc in pieces:
            nxt += minus(pc, q)
        pieces = nxt
    tris = []
    for pc in pieces:
        for k in range(1, len(pc) - 1):
            t = (pc[0], pc[k], pc[k + 1])
            if area(t) > 0.05:
                tris.append(t)
    return tris


def junctions():
    """the district's junctions: (node, x, z, kind, the road that runs on)"""
    out = []
    seen = set()
    for c in G.CH:
        if not c.get("lowStart"):
            continue
        n0 = c["nodes"][0]
        if n0 in seen:
            continue
        seen.add(n0)
        runs = sorted(set(t for t in G.THROUGH.get(n0, []) if t != c["name"]))
        kind = "circus" if runs == ["JStarCircus"] else ("cross" if sum(1 for o in G.CH if o.get("lowStart") and o["nodes"][0] == n0) >= 2 else "tee")
        p = G.NODE[n0]
        out.append((n0, p[0], p[1], kind, G.BYNAME[runs[0]]["label"]))
    return out


def main():
    src = open(SRC, newline="").read()
    assert "\r" not in src
    anchor = "table.sort(W.Signals) -- (south's way: a junction's place in RoadNetwork.Signals sets its lights' offset)\n"
    assert src.count(anchor) == 1, "the anchor after contract Z2's block"
    assert "CONTRACT Z2b" not in src, "layouts/main.lua already has contract Z2b's block"
    grass_anchor = "\t-- RULE 1, the sea: south's beach (36 wide down to -4.6), then down to the floor over 114\n"
    assert src.count(grass_anchor) == 1
    end_anchor = "\nreturn W\n"
    assert src.endswith(end_anchor)
    variants = {}
    for sset in ("A", "B", "C"):
        text = src.replace(anchor, block_text(sset) + anchor)
        text = text.replace(grass_anchor, grass_anchor.replace("\t-- RULE 1", "\t-- (contract Z2b + G1: STARBURST's ground is its own: its lots at their levels, its sidewalks and decks with their streets)\n\tif W.Z2b and d <= 0 then\n\t\tlocal zh, zm = W.Z2b.groundAt(x, z)\n\t\tif zh then return zh, zm end\n\tend\n\t-- RULE 1"))
        text = text[: -len(end_anchor)] + "\n-- (contract Z2b) the district's spots and road names\nfor _, s in W.Z2b.spots do table.insert(W.Spots, s) end\nfor _, r in W.Z2b.names do table.insert(W.Map.roads, r) end\nreturn W\n"
        for ch in text:
            assert ord(ch) < 128, "a non-ASCII character"
        variants[sset] = text
    open(OUT, "w", newline="\n").write(variants["A"])
    for sset in ("B", "C"):
        open(os.path.join(G.DATA, "main_z2b_traffic_%s.lua" % sset), "w", newline="\n").write(variants[sset])
    h = hashlib.sha256(variants["A"].encode()).hexdigest().upper()
    print("%s: %d bytes, SHA-256 %s" % (OUT, len(variants["A"]), h))
    json.dump({"bytes": len(variants["A"]), "sha256": h}, open(os.path.join(G.DATA, "z2b_layout_info.json"), "w"))


if __name__ == "__main__":
    main()
