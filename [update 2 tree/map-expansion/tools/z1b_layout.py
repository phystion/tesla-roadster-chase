r"""tools/z1b_layout.py (contract Z1b, 2026-11-23): writes layouts/west_z1b.lua = a COPY of layouts/west.lua (the built
state, never edited) with the block "CONTRACT Z1b" put in before "WHERE A DECK IS", from tools/z1b_gen.py's
z1b_district.json and tools/z1b_blocks.py's z1b_blocks.json; three small edits further down (W.height's grass in the
district's gardens, its places and road names after Z1's). Prints what of contract Z1 lay inside the district.

    python -I tools/z1b_layout.py <out_dir> <west_dump.json>
"""
import hashlib
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from z1b_geom import sub, unit, length, dot, cross, lerp, add, mul, box_chords  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT, DUMP = sys.argv[1], sys.argv[2]
Z = json.load(open(os.path.join(OUT, "z1b_district.json")))
B = json.load(open(os.path.join(OUT, "z1b_blocks.json")))
D = json.load(open(DUMP))
# (the layout as it stood before Bowline: since the build layouts/west.lua IS the Bowline copy, and the planning session
# kept the one before as pre/Z1b/layouts/west.lua)
SRC = os.path.join(ROOT, "pre", "Z1b", "layouts", "west.lua")
DST = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "-" else os.path.join(ROOT, "layouts", "west_z1b.lua")
SWITCH = "true" if len(sys.argv) > 4 and sys.argv[4] == "on" else "false"  # (W.Z1b.Traffic as written)
# layouts/west.lua as contract Z1 left it and the coordinator built it (106,576 bytes, written 2026-11-22 23:29:20Z)
BUILT_SHA = "3B098A37FEFCC0E074E665725185F731F9E8F6D8364EDE894CE1F61DEB68B7F9"
text = open(SRC, encoding="utf-8").read()
sha = hashlib.sha256(open(SRC, "rb").read()).hexdigest().upper()
assert sha == BUILT_SHA, "layouts/west.lua is not the built state any more (%s): look before writing the copy" % sha


def f2(v):
    s = "%.2f" % v
    return s.rstrip("0").rstrip(".") if "." in s else s


def flat(pts):
    return "{ " + ", ".join(f2(c) for p in pts for c in p) + " }"


def lstr(s):
    return '"' + s.replace('"', '\\"') + '"'


seam = [tuple(p) for p in Z["seam"]]


def in_seam(x, z):
    ins = False
    for i in range(len(seam)):
        a, b = seam[i], seam[(i + 1) % len(seam)]
        if (a[1] > z) != (b[1] > z):
            xx = a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
            if x < xx:
                ins = not ins
    return ins


# what of contract Z1 lies inside (the layout drops it from W.Z1 by the same test: Z1B_IN below)
z1 = D["z1"]
inside_z1 = []
for key in ("lots", "pavings", "landmarks"):
    for it in z1[key]:
        x, zz = it.get("cx", it.get("x")), it.get("cz", it.get("z"))
        if x is not None and in_seam(x, zz):
            inside_z1.append("%s %s" % (key, it.get("id")))
for pr in z1["props"]:
    n = sum(1 for q in pr.get("list", []) if isinstance(q, dict) and "x" in q and in_seam(q["x"], q["z"]))
    if n:
        inside_z1.append("props %s: %d of %d" % (pr.get("id"), n, len(pr.get("list", []))))
swaps_in = []
PL = None
print("contract Z1 inside the district:", inside_z1, "swaps", z1["swaps"])

# BROADWAY's gates: the middle of each WDiagT chain's longest box deck (a segment both of whose sections are square)
gates = []
for ch in Z["chains"]:
    if not ch["name"].startswith("WDiag"):
        continue
    pts = [tuple(p) for p in ch["pts"]]
    n = len(pts)
    t0 = ch.get("trim0") or 0
    q = list(pts)
    if t0:
        q[0] = add(q[0], mul(unit(sub(q[1], q[0])), t0))

    best = None
    for i in box_chords(q):
        L = length(sub(q[i + 1], q[i]))
        if best is None or L > best[0] + 1e-6:
            best = (L, lerp(q[i], q[i + 1], 0.5), unit(sub(q[i + 1], q[i])))
    assert best, ch["name"] + ": no box deck (the quest BROADWAY needs one per stretch)"
    gates.append({"chain": ch["name"], "x": best[1][0], "z": best[1][1], "len": best[0], "dir": best[2]})

# ------------------------------------------------------------------------------------------------- the block
L = []
w = L.append
w("----------------------------------------------------------------------------------------")
w("-- CONTRACT Z1b (2026-11-23, contracts/Z1b_neon_harbor_turned_district.md): ONE DISTRICT RE-LAID, \"BOWLINE\" (Neon")
w("-- Harbor's south-west: 21 of the grid's blocks inside its SEAMS, the standing streets that stay: avenue 1 from street 4")
w("-- to 11, street 11 to avenue 5, avenue 5 up to street 8, street 8 to avenue 4, avenue 4 up to street 7, street 7 to")
w("-- avenue 3, avenue 3 up to street 4, street 4 back to avenue 1). Its 20 grid streets, Broadway's six stretches there,")
w("-- avenues 2, 3 and 4 south of the seam and contract Z1's V lane go; in their place a second grid turned to Broadway's")
w("-- own line (28.86 degrees): Broadway re-laid as the district's spine (52, a painted median; five stretches WDiagT1 .. 5,")
w("-- bowing 160 to the north-west; its ends at its old nodes MXWX_A1 and A4, under the avenues as before), six long")
w("-- streets parallel to it, each bowed 105 .. 235, cross streets square to them, lanes (24) between the small blocks; a")
w("-- FIVE-WAY at avenue 3 / street 7. Every standing street that met the district goes on into it: it leaves the seam on")
w("-- its own old line for a leg (the seam junction as it was built: the same square trim, its stop line) and then bends.")
w("-- The plan: reports/Z1b_plan.png, Z1b_plan_big.png; the numbers and checks: reports/Z1b.md; the data is made by")
w("-- tools/z1b_gen.py and z1b_blocks.py and written here by tools/z1b_layout.py (never by hand). 72_district_NH.lua builds")
w("-- everything of it that is not a road from W.Z1b.")
w("-- How the chains are made: root MXWest (laid by 40_roads.lua per chain); node names MXWT_ (junctions MXWT_J.., the")
w("-- end-to-end joins MXWT_M..); a road that gives way STARTS at the junction under the other's deck (lowStart, its tuck")
w("-- and junction box by the layout's own joint rule, tools/z1b_geom.py: Z1's); a piece that gives way at both ends is two")
w("-- chains meeting end to end on one straight; lamps every 240 on Broadway, 300 on the others (the budget: reports/Z1b.md).")
w("-- AI TRAFFIC: Broadway, Mill Street, Quay Street and Chandler Avenue's south end can carry it: W.Z1b.Traffic (false")
w("-- until the planner gate is run: reports/Z1b.md 'AI traffic').")
w("----------------------------------------------------------------------------------------")
w("do")
w("\tlocal Z1 = W.Z1")
w("\tlocal ZB = { Traffic = %s } -- THE SWITCH: true = the district's main streets carry AI traffic" % SWITCH)
w("\tW.Z1b = ZB")
w("\tZB.seam = %s" % flat(seam))
w("\tZB.prefix = \"MXWT_\"")
w("\tZB.turn = %s" % f2(Z["frame"]["turn"]))
w("\t-- a point inside the seams' middle lines")
w("\tlocal function inDistrict(x: number, z: number): boolean")
w("\t\tlocal s, ins = ZB.seam, false")
w("\t\tlocal n = #s // 2")
w("\t\tfor i = 1, n do")
w("\t\t\tlocal j = i % n + 1")
w("\t\t\tlocal ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]")
w("\t\t\tif (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
w("\t\tend")
w("\t\treturn ins")
w("\tend")
w("\tZB.inDistrict = inDistrict")
w("\t-- 1. THE CHAINS THAT GO (the standing ones and Z1's V lane): out of W.Chains; Z1's own lists lose the V lane and")
w("\t-- whatever of Z1 stood inside (W.Z1.standing: the standing chains before Z1's, less those gone)")
gone = Z["removed"] + Z["z1_removed"]
w("\tZB.gone = { %s }" % ", ".join(lstr(n) for n in gone))
w("\tlocal GONE = {}")
w("\tfor _, n in ZB.gone do GONE[n] = true end")
w("\tlocal kept, fewer = {}, 0")
w("\tfor i, ch in W.Chains do")
w("\t\tif GONE[ch.name] then")
w("\t\t\tif i <= Z1.standing then fewer += 1 end")
w("\t\telse")
w("\t\t\ttable.insert(kept, ch)")
w("\t\tend")
w("\tend")
w("\tassert(#W.Chains - #kept == #ZB.gone, \"Z1b: a chain to go is not in the layout\")")
w("\tW.Chains = kept")
w("\tZ1.standing -= fewer")
w("\tlocal function drop(list: { any }, bad: (any) -> boolean): { any }")
w("\t\tlocal out = {}")
w("\t\tfor _, v in list do")
w("\t\t\tif not bad(v) then table.insert(out, v) end")
w("\t\tend")
w("\t\treturn out")
w("\tend")
w("\tZ1.chains = drop(Z1.chains, function(n) return GONE[n] end)")
w("\tZ1.joints = drop(Z1.joints, function(j) return GONE[j.chain] end)")
w("\tZ1.names = drop(Z1.names, function(r) return GONE[r[1]] end)")
w("\tZ1.walks = drop(Z1.walks, function(k) return GONE[k.chain] end)")
w("\tZ1.lanes = drop(Z1.lanes, function(l) return GONE[l.name .. \"A\"] end)")
w("\tZ1.lots = drop(Z1.lots, function(l) return inDistrict(l.cx, l.cz) end)")
w("\tZ1.pavings = drop(Z1.pavings, function(p) return inDistrict(p.cx, p.cz) end)")
w("\tZ1.landmarks = drop(Z1.landmarks, function(l) return inDistrict(l.x, l.z) end)")
w("\tfor _, pr in Z1.props do")
w("\t\tif pr.list then pr.list = drop(pr.list, function(q) return type(q) == \"table\" and q.x ~= nil and inDistrict(q.x, q.z) end) end")
w("\tend")
w("\tZ1.swaps = drop(Z1.swaps, function(id) return id == \"NH_097\" end) -- (its footprint is inside: the swapped-in building goes)")
w("\t-- 2. THE AVENUES CUT at the seam: avenue 2 at street 4, avenue 3 at street 7, avenue 4 at street 8; each now ends")
w("\t-- 18 past its last node (over the box there, as each ended at street 11), no paint over its last 37.5")
w("\tZB.cut = { %s }" % ", ".join("%s = %s" % (k, lstr(v[0])) for k, v in Z["cut"].items()))
w("\tfor name, node in ZB.cut do")
w("\t\tlocal ch")
w("\t\tfor _, c in W.Chains do")
w("\t\t\tif c.name == name then ch = c end")
w("\t\tend")
w("\t\tlocal k = assert(table.find(ch.nodes, node), \"Z1b: no node \" .. node .. \" on \" .. name)")
w("\t\tch.pts = table.move(ch.pts, 1, k, 1, {})")
w("\t\tch.nodes = table.move(ch.nodes, 1, k, 1, {})")
w("\t\tch.trim1 = -18")
w("\t\tch.junctions = drop(ch.junctions, function(j) return j.i >= k end)")
w("\t\ttable.insert(ch.junctions, { i = k, half = 36 })")
w("\tend")
w("\t-- 3. LIGHTS: the junctions that no longer stand leave W.Signals; the seam's lit junctions keep theirs (45_signals")
w("\t-- for the west, run again after \"net\", sets their poles to the new legs); the district's own: stop signs by rule")
w("\tZB.signalsGone = { %s }" % ", ".join(lstr(n) for n in Z["signals_gone"]))
w("\tW.Signals = drop(W.Signals, function(n) return table.find(ZB.signalsGone, n) ~= nil end)")
w("\t-- 4. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr may carry traffic (ZB.Traffic), p points (x, z), nd nodes,")
w("\t-- t0 / t1 trims, low lowStart, j junction marks (point index, half), s0 / s1 stop lines, wd widths (Chandler Avenue's")
w("\t-- last leg widens to link S3's 52), lab the map's name")
w("\tlocal CH = {")
for ch in Z["chains"]:
    parts = ["n = %s" % lstr(ch["name"]), "w = %d" % ch["width"], "l = %d" % ch["lanes"], "sp = %d" % ch["speed"]]
    if ch["traffic"]:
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
    js = sorted(ch["junctions"], key=lambda j: j["i"])
    parts.append("j = { %s }" % ", ".join("%d, %s" % (j["i"], f2(j["half"])) for j in js))
    if ch.get("widths"):
        parts.append("wd = { %s }" % ", ".join(f2(v) for v in ch["widths"]))
    parts.append("nd = { %s }" % ", ".join(lstr(n) for n in ch["nodes"]))
    parts.append("p = %s" % flat(ch["pts"]))
    w("\t\t{ %s }," % ", ".join(parts))
w("\t}")
w("\tZB.chains, ZB.names = {}, {}")
w("\tfor _, c in CH do")
w("\t\tlocal pts = {}")
w("\t\tfor i = 1, #c.p, 2 do table.insert(pts, V3(c.p[i], 0, c.p[i + 1])) end")
w("\t\tassert(#pts == #c.nd, \"Z1b: \" .. c.n .. \": points and nodes differ\")")
w("\t\tlocal js = {}")
w("\t\tfor i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end")
w("\t\tlocal ch = { name = c.n, kind = \"road\", width = c.w, lanes = c.l, speed = c.sp, root = \"MXWest\", district = \"NeonHarbor\",")
w("\t\t\ttraffic = if c.tr then ZB.Traffic else false, lampStep = if c.w >= 52 then 240 else 300, pts = pts, nodes = c.nd,")
w("\t\t\ttrim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd }")
w("\t\ttable.insert(W.Chains, ch)")
w("\t\ttable.insert(ZB.chains, c.n)")
w("\t\ttable.insert(ZB.names, { c.n, c.lab })")
w("\tend")
# junctions
w("\t-- the district's junctions (where its roads meet one another): name, x, z, kind (cross | tee), the road that runs on")
w("\tZB.junctions = {")
for j in Z["junctions"]:
    w("\t\t{ %s, %s, %s, %s, %s }," % (lstr(j["name"]), f2(j["p"][0]), f2(j["p"][1]), lstr(j["kind"]), lstr(j["through"])))
w("\t}")
w("\tZB.fiveWay = \"MXW_m13906_m1504\"")
w("\t-- BROADWAY's gates (the quest finds them itself: the middle of each WDiag* chain's longest box deck; listed for the")
w("\t-- report and 72's check): chain, x, z")
w("\tZB.gates = {")
for g in gates:
    w("\t\t{ %s, %s, %s }," % (lstr(g["chain"]), f2(g["x"]), f2(g["z"])))
w("\t}")
# blocks and the rest
w("\t-- 5. THE BLOCKS (72_district_NH.lua): id, kind (court | yard | carpark | garden | square | pocket), the kerb (the decks'")
w("\t-- edges) and the lot (inside the sidewalk ring)")
w("\tZB.blocks = {")
for b in B["blocks"]:
    w("\t\t{ id = %s, kind = %s, kerb = %s, lot = %s }," % (lstr(b["id"]), lstr(b["kind"]), flat(b["kerb"]), flat(b["lot"]) if b.get("lot") else "{}"))
w("\t}")
w("\t-- the sidewalk ring's pieces (each four corners; 0.8 top, 2 deep, as the city's), the pavings' triangles (their edges 4")
w("\t-- under the sidewalks), the gardens' grass (terrain: W.height), the car parks' bays (painted lines)")
w("\tZB.walks = {")
for q in B["walks"]:
    w("\t\t%s," % flat(q["q"]))
w("\t}")
w("\tZB.pavings = {")
for pv in B["pavings"]:
    w("\t\t{ block = %s, kind = %s, tris = { %s } }," % (lstr(pv["block"]), lstr(pv["kind"]), ", ".join(flat(t) for t in pv["tris"])))
w("\t}")
w("\tZB.grass = {")
for g in B["grass"]:
    w("\t\t%s," % flat(g["poly"]))
w("\t}")
w("\tZB.bays = {")
for bay in B["bays"]:
    w("\t\t%s," % flat([bay["a"], bay["b"]]))
w("\t}")
w("\t-- 6. THE BUILDINGS (57_fill's catalogue: the pack at 0.3 .. 0.8, the kit's at 0.8 .. 1.15 only on Broadway's corners):")
w("\t-- id, model, scale, centre x z, front x z (toward its street), width, depth, height, block, corner")
w("\tZB.buildings = {")
for i, x in enumerate(B["buildings"]):
    w("\t\t{ %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s }," % (
        lstr("NHT_%03d" % (i + 1)), lstr(x["model"]), f2(x["scale"]), f2(x["c"][0]), f2(x["c"][1]), f2(x["f"][0]), f2(x["f"][1]),
        f2(x["w"]), f2(x["d"]), f2(x["h"]), lstr(x["block"]), "true" if x["corner"] else "false"))
w("\t}")
w("\tZB.trees = {")
for t in B["trees"]:
    w("\t\t{ %s, %s, %s }," % (f2(t["p"][0]), f2(t["p"][1]), lstr(t["kind"])))
w("\t}")
w("\t-- BOWLINE's look (its own quarter: low brick and plaster under the city's towers, warm against Neon Harbor's glass)")
w("\tZB.look = { walls = { { 178, 92, 64 }, { 196, 128, 88 }, { 160, 74, 58 }, { 214, 176, 128 }, { 140, 96, 76 }, { 226, 204, 168 } },")
w("\t\ttrim = { 70, 46, 38 }, awning = { { 40, 108, 96 }, { 150, 52, 44 }, { 214, 160, 52 } } }")
w("\t-- the gardens' grass in W.height (inside a garden or pocket park's lot, under no deck)")
w("\tlocal G = {}")
w("\tfor _, g in ZB.grass do")
w("\t\tlocal x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge")
w("\t\tfor i = 1, #g, 2 do x0, x1, z0, z1 = math.min(x0, g[i]), math.max(x1, g[i]), math.min(z0, g[i + 1]), math.max(z1, g[i + 1]) end")
w("\t\ttable.insert(G, { g = g, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })")
w("\tend")
w("\tfunction ZB.grassAt(x: number, z: number): boolean")
w("\t\tfor _, e in G do")
w("\t\t\tif x >= e.x0 and x <= e.x1 and z >= e.z0 and z <= e.z1 then")
w("\t\t\t\tlocal g, ins = e.g, false")
w("\t\t\t\tlocal n = #g // 2")
w("\t\t\t\tfor i = 1, n do")
w("\t\t\t\t\tlocal j = i % n + 1")
w("\t\t\t\t\tlocal ax, az, bx, bz = g[2 * i - 1], g[2 * i], g[2 * j - 1], g[2 * j]")
w("\t\t\t\t\tif (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
w("\t\t\t\tend")
w("\t\t\t\tif ins then return true end")
w("\t\t\tend")
w("\t\tend")
w("\t\treturn false")
w("\tend")
mid = (sum(p[0] for p in seam) / len(seam), sum(p[1] for p in seam) / len(seam))
w("\tZB.spots = { { \"Bowline's middle (Z1b)\", P(-14250, -1250) }, { \"Bowline's five-way (Z1b)\", P(-13906, -1504) } }")
w("end")
w("")
BLOCK = "\n".join(L) + "\n"

# ------------------------------------------------------------------------------------------------- the copy
anchor = "----------------------------------------------------------------------------------------\n-- WHERE A DECK IS:"
assert text.count(anchor) == 1, "the anchor WHERE A DECK IS is not once in the layout"
out = text.replace(anchor, BLOCK + anchor)
h_old = "\tif W.roadGap(x, z) < -5 then return W.SURF - 1.2, \"Ground\" end\n"
assert out.count(h_old) == 1
out = out.replace(h_old, h_old + "\tif W.Z1b.grassAt(x, z) then return W.SURF, \"Grass\" end -- (contract Z1b: Bowline's gardens)\n")
n_old = "for _, r in W.Z1.names do table.insert(W.Map.roads, r) end\n"
assert out.count(n_old) == 1
out = out.replace(n_old, n_old + "-- (contract Z1b) Bowline's places and its streets' names, after Z1's\nfor _, s in W.Z1b.spots do table.insert(W.Spots, s) end\n"
                  "for _, r in W.Z1b.names do table.insert(W.Map.roads, r) end\n")
head = ("-- layouts/west_z1b.lua (contract Z1b, 2026-11-23): a COPY of layouts/west.lua as built (SHA-256 %s) with Neon\n"
        "-- Harbor's south-west re-laid (the block CONTRACT Z1b, written by tools/z1b_layout.py). To build it, copy it over\n"
        "-- layouts/west.lua (the built one kept as pre/Z1b/layouts/west.lua): reports/Z1b.md, \"Run order\".\n") % BUILT_SHA
out = head + out
open(DST, "w", encoding="utf-8", newline="\n").write(out)
print("wrote", DST, len(out), "bytes; block", len(BLOCK), "bytes;", len(Z["chains"]), "chains;", len(gates), "gates")
for g in gates:
    print("  gate", g["chain"], "(%.1f, %.1f) over a box deck %.1f long" % (g["x"], g["z"], g["len"]))
json.dump({"gates": gates, "inside_z1": inside_z1}, open(os.path.join(OUT, "z1b_layout_info.json"), "w"))
