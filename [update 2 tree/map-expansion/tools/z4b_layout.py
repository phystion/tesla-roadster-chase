"""tools/z4b_layout.py (contract Z4b, 2026-11-23): writes layouts/east_z4b.lua = layouts/east.lua as built (read, never
written) with the block "CONTRACT Z4b" (Highstep, Summit City's terraced district) before "WHERE A DECK IS", and four
small edits, each marked "contract Z4b": a chain's own bench width in WHERE A DECK IS (ch.blend / ch.blends: nil on every
chain the east had, so they keep 36 / 120), the district's ground in W.height, its spots and its streets' names on the
maps. Never edit the written file by hand: run this again.

    python -I tools/z4b_layout.py <z4b_roads.json> <z4b_blocks.json or -> <out layout> [Streets] [lights | nolights]"""
import hashlib
import json
import math
import sys

MX = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\[update 2 tree\map-expansion"
SRC = MX + r"\layouts\east.lua"


def f(v, nd=3):
    s = f"{v:.{nd}f}"
    s = s.rstrip("0").rstrip(".") if "." in s else s
    return "0" if s in ("-0", "") else s


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def flat_list(vals, nd=3, per=16):
    out, line = [], []
    for v in vals:
        line.append(f(v, nd) if isinstance(v, (int, float)) else lua_str(v))
        if len(line) >= per:
            out.append(", ".join(line))
            line = []
    if line:
        out.append(", ".join(line))
    return (",\n\t\t\t").join(out)


def chain_row(c, nd=3):
    parts = [f"n = {lua_str(c['name'])}", f"w = {f(c['width'])}", f"l = {c['lanes']}", f"sp = {c['speed']}"]
    if c.get("traffic"):
        parts.append(f"tl = {c['tl']}")
    if c.get("label"):
        parts.append(f"lab = {lua_str(c['label'])}")
    for k, key in (("trim0", "t0"), ("trim1", "t1")):
        if c.get(k) is not None:
            parts.append(f"{key} = {f(c[k])}")
    if c.get("lowStart"):
        parts.append("low = true")
    if c.get("stop0"):
        parts.append("s0 = true")
    if c.get("stop1"):
        parts.append("s1 = true")
    if c.get("lampStep"):
        parts.append(f"ls = {c['lampStep']}")
    if c.get("blend"):
        parts.append(f"bl = {c['blend']}")
    if c.get("junctions"):
        parts.append("j = { " + ", ".join(f"{j['i']}, {f(j['half'])}" for j in c["junctions"]) + " }")
    if c.get("noPaint"):
        parts.append("np = { " + ", ".join("{ " + f(a) + ", " + f(b) + " }" for a, b in c["noPaint"]) + " }")
    if c.get("lampGaps"):
        parts.append("lg = { " + ", ".join("{ " + f(a) + ", " + f(b) + " }" for a, b in c["lampGaps"]) + " }")
    pts = []
    for p in c["pts"]:
        pts += [p[0], p[1], p[2]]
    parts.append("nd = { " + ", ".join(lua_str(n) for n in c["nodes"]) + " }")
    parts.append("p = { " + ", ".join(f(v, nd) for v in pts) + " }")
    return "\t\t{ " + ", ".join(parts) + " },"


def main():
    roads = json.load(open(sys.argv[1]))
    blocks = json.load(open(sys.argv[2])) if sys.argv[2] != "-" else None
    out_path = sys.argv[3]
    streets = int(sys.argv[4]) if len(sys.argv) > 4 else 3
    lights = (sys.argv[5] if len(sys.argv) > 5 else "nolights") == "lights"
    if not lights:
        roads["signals"] = []
    raw = open(SRC, "rb").read()
    sha = hashlib.sha256(raw).hexdigest().upper()
    text = raw.decode("ascii")
    assert "\r" not in text

    # ---- the traffic levels: the foot 1, the lower terrace 2, the upper terrace 3 (ZE.Streets says how many carry it) ----
    for c in roads["roads"]:
        n = c["name"]
        if n == "Z4Foot":
            c["traffic"], c["tl"] = True, 1
        elif n.startswith("Z4T1"):
            c["traffic"], c["tl"] = True, 2
        elif n.startswith("Z4T2"):
            c["traffic"], c["tl"] = True, 3
        else:
            c["traffic"] = False
        if n.startswith("Z4Link") or n.startswith("Z4Bend"):
            c["blend"] = 60
    # the foot's ends: the corner rule of the grid's edge avenues (EWAv3's: no paint and no lamp over the end boxes)
    foot = next(c for c in roads["roads"] if c["name"] == "Z4Foot")
    tot = 0.0
    q = [(p[0], p[1] + 0.4, p[2]) for p in foot["pts"]]
    # (the deck reaches 18 past each end: trims -18)
    tot = sum(math.dist(q[i - 1], q[i]) for i in range(1, len(q))) + 36
    foot["noPaint"] = [(-1, 2 * 18 + 1.5), (tot - 2 * 18 - 1.5, tot + 1)]
    foot["lampGaps"] = [(-1, 2 * 18 + 16), (tot - 2 * 18 - 16, tot + 1)]

    L = []
    w = L.append
    w("----------------------------------------------------------------------------------------")
    w("-- CONTRACT Z4b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, \"HIGHSTEP\", Summit City's")
    w("-- TERRACES (the ridge's west flank from the foot avenue to the crest road, between the ring road's two sides, and the")
    w("-- west flank grid's east column of eight blocks: avenue 2 to the foot, street 1 to street 9). The flank is re-made")
    w("-- as steps: the foot at 0, the LOWER TERRACE at 30, the UPPER TERRACE at 60, the crest at 90, each step a stone")
    w("-- retaining wall (72_district_E.lua lays them); the two terraces follow their shelves' contours, bowing west between")
    w("-- the streets over the ridge, and meet at each end in a climbing U-turn (the NORTH and SOUTH BENDS); two switchback")
    w("-- links climb from the foot to the lower terrace (GOAT STEPS, BELL STEPS: a hairpin each); lanes loop behind each")
    w("-- terrace between chalet rows; BELL SQUARE (furnished) sits on the lower terrace where the Bell Steps arrive. The")
    w("-- foot avenue is laid again as FOOT ROAD, bowing west; the lower town in the grid's east column has four streets that")
    w("-- go on from the grid's and bend into it. The three streets over the ridge (EOver1 .. 3) are laid again WHOLE: their")
    w("-- west half climbs in three ramps with a level crossing at each terrace, their east half keeps every node, and the")
    w("-- west half's deck is as long as before (to 1e-6), so every piece, lamp and dash east of the crest is laid where it")
    w("-- stands (tools/z4b_roadlay.luau). Streets that go: the foot avenue EWAv3 and the column's EWSt3_2, 4_2, 6_2, 7_2.")
    w("-- The data is made by tools/z4b_gen.py and z4b_blocks.py and written here by tools/z4b_layout.py (never by hand).")
    w("-- AI TRAFFIC: ZE.Traffic (true) and ZE.Streets (3: Foot Road and both terraces between the outer streets over the")
    w("-- ridge; 2: Foot Road and the lower terrace; 1: Foot Road alone). The plan and the checks: reports/Z4b.md.")
    w("----------------------------------------------------------------------------------------")
    w("do")
    w(f"\tlocal ZE = {{ Traffic = true, Streets = {streets} }} -- THE SWITCH (reports/Z4b.md 'AI traffic')")
    w("\tW.Z4b = ZE")
    w(f"\tZE.prefix = {lua_str('MXE_T_')}")
    w("\tlocal function chainNamed(name: string): any")
    w("\t\tfor _, ch in W.Chains do")
    w("\t\t\tif ch.name == name then return ch end")
    w("\t\tend")
    w("\t\terror(\"Z4b: no chain \" .. name)")
    w("\tend")
    # 1. the chains that go
    w("\t-- 1. THE CHAINS THAT GO (their road folders: 72_district_E.lua \"clear\" keeps them for undo)")
    w("\tZE.gone = { " + ", ".join(lua_str(n) for n in roads["gone"]) + " }")
    w("\tdo")
    w("\t\tlocal GONE, kept = {}, {}")
    w("\t\tfor _, n in ZE.gone do GONE[n] = true end")
    w("\t\tfor _, ch in W.Chains do")
    w("\t\t\tif not GONE[ch.name] then table.insert(kept, ch) end")
    w("\t\tend")
    w("\t\tassert(#W.Chains - #kept == #ZE.gone, \"Z4b: a chain to go is not in the layout\")")
    w("\t\tW.Chains = kept")
    w("\tend")
    # 2. the over streets
    w("\t-- 2. THE STREETS OVER THE RIDGE, laid again whole: the west half new (its points and nodes below), the east half")
    w("\t-- the very points the east laid (from the crest node on); a junction at each terrace's crossing; the west half's")
    w("\t-- bench 70 wide (the ramps' ground), the east half's 36 as before")
    w("\tZE.relaid = { " + ", ".join(lua_str(n) for n in roads["relaid"]) + " }")
    w("\tZE.over = {")
    for z, o in sorted(roads["over"].items(), key=lambda kv: float(kv[0])):
        pts = []
        for p in o["west"]:
            pts += [p[0], p[1], p[2]]
        w(f"\t\t{{ name = {lua_str(o['name'])}, crest = {lua_str(o['crest'])}, levelHalf2 = {f(o['levelHalf2'], 6)}, arc = {f(o['arc'], 6)},")
        w("\t\t\tnd = { " + ", ".join(lua_str(n) for n in o["westNodes"]) + " },")
        w("\t\t\tp = { " + ", ".join(f(v, 6) for v in pts) + " },")
        w("\t\t\tj = { " + ", ".join(f"{{ {lua_str(jj['node'])}, {f(jj['half'])} }}" for jj in o["junctionsWest"]) + " } },")
    w("\t}")
    w("\tfor _, ov in ZE.over do")
    w("\t\tlocal ch = chainNamed(ov.name)")
    w("\t\tlocal ci = assert(table.find(ch.nodes, ov.crest), \"Z4b: no crest node on \" .. ov.name)")
    w("\t\tlocal pts, nodes = {}, {}")
    w("\t\tfor i = 1, #ov.nd do")
    w("\t\t\tpts[i] = V3(ov.p[3 * i - 2], ov.p[3 * i - 1], ov.p[3 * i])")
    w("\t\t\tnodes[i] = ov.nd[i]")
    w("\t\tend")
    w("\t\tassert(nodes[#nodes] == ov.crest and (pts[#pts] - ch.pts[ci]).Magnitude < 1e-4, \"Z4b: \" .. ov.name .. \"'s west half does not end at its crest\")")
    w("\t\tlocal west = #pts")
    w("\t\tfor i = ci + 1, #ch.pts do")
    w("\t\t\ttable.insert(pts, ch.pts[i])")
    w("\t\t\ttable.insert(nodes, ch.nodes[i])")
    w("\t\tend")
    w("\t\tlocal js = {}")
    w("\t\tfor _, jj in ov.j do table.insert(js, { i = assert(table.find(nodes, jj[1])), half = jj[2] }) end")
    w("\t\tfor _, jj in ch.junctions do")
    w("\t\t\tif ch.nodes[jj.i] == ov.crest then table.insert(js, { i = west, half = jj.half }) end")
    w("\t\tend")
    w("\t\tassert(#js == 3, \"Z4b: \" .. ov.name .. \": the crest's junction is not where it was\")")
    w("\t\tlocal blends = {}")
    w("\t\tfor i = 1, #pts - 1 do blends[i] = if i < west then 70 else 36 end")
    w("\t\tch.pts, ch.nodes, ch.junctions, ch.blends = pts, nodes, js, blends")
    w("\tend")
    # 3. the new chains
    w("\t-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tl the traffic level that switches it on (ZE.Streets),")
    w("\t-- lab its name on the maps, t0 / t1 trims, low lowStart (a road that gives way starts under the other's deck),")
    w("\t-- s0 / s1 stop lines, ls lamp step, bl bench width, j junctions (point index, half), np no paint, lg lamp gaps,")
    w("\t-- nd nodes, p points (x, y, z)")
    w("\tlocal CH = {")
    for c in roads["roads"]:
        w(chain_row(c))
    w("\t}")
    w("\tZE.chains, ZE.names = {}, {}")
    w("\tfor _, c in CH do")
    w("\t\tlocal pts = {}")
    w("\t\tfor i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end")
    w("\t\tassert(#pts == #c.nd, \"Z4b: \" .. c.n .. \": points and nodes differ\")")
    w("\t\tlocal js = {}")
    w("\t\tfor i = 1, #(c.j or {}), 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end")
    w("\t\tlocal ch = { name = c.n, kind = \"road\", width = c.w, lanes = c.l, speed = c.sp, root = ROOT, district = DISTRICT, lampStep = c.ls,")
    w("\t\t\ttraffic = c.tl ~= nil and ZE.Traffic and ZE.Streets >= c.tl, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,")
    w("\t\t\tstop0 = c.s0, stop1 = c.s1, junctions = js, noPaint = c.np, lampGaps = c.lg, blend = c.bl }")
    w("\t\ttable.insert(W.Chains, ch)")
    w("\t\ttable.insert(ZE.chains, c.n)")
    w("\t\tif c.lab then table.insert(ZE.names, { c.n, c.lab }) end")
    w("\tend")
    w("\tfor _, ov in ZE.over do")
    w("\t\ttable.insert(ZE.names, { ov.name, ({ EOver1 = \"North Stair\", EOver2 = \"Grand Stair\", EOver3 = \"South Stair\" })[ov.name] })")
    w("\tend")
    # 4. junctions and lights
    w("\t-- 4. THE DISTRICT'S JUNCTIONS (name, x, y, z, kind, the road that runs on) and the two it lights (the Grand Stair's")
    w("\t-- crossings with the terraces); the others give way by RoadNetwork's own rule (45_signals, grid ET)")
    w("\tZE.junctions = {")
    for j in roads["junctions"]:
        w(f"\t\t{{ {lua_str(j['name'])}, {f(j['x'])}, {f(j['y'])}, {f(j['z'])}, {lua_str(j['kind'])}, {lua_str(j['through'])} }},")
    w("\t}")
    w("\tZE.signals = { " + ", ".join(lua_str(n) for n in roads["signals"]) + " }")
    w("\tfor _, n in ZE.signals do table.insert(W.Signals, n) end")
    w("\ttable.insert(W.Grids, { tag = \"ET\", district = DISTRICT, prefix = ZE.prefix, axis = \"z\", runs = {}, crosses = {}, roads = ZE.chains,")
    w("\t\twidths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF, lights = true, joinClear = SLIP.reach + 20 })")
    # 5. the ground
    G = roads["ground"]
    w("\t-- 5. THE GROUND (W.height's base inside the district: the ridge's flank made steps). Each riser is a sharp step")
    w("\t-- (8 wide, inside its 14-thick wall) along its line (x every 8 of z from z0), widened into a smooth slope where a")
    w("\t-- road climbs through (a gap: the slope centred where the road is half way up), and the steps fade into the ridge's")
    w("\t-- own slope beyond the bends; the foot and the column at 0, the crest at 90")
    w("\tlocal G = {")
    w(f"\t\tz0 = {G['z0']}, dz = {G['dz']}, sharp = {G['sharp']}, ease = {G['ease']}, thick = {G['thick']},")
    w(f"\t\tlevels = {{ {', '.join(str(v) for v in G['levels'])} }},")
    w(f"\t\tfade = {{ n0 = {G['fade']['N'][0]}, n1 = {G['fade']['N'][1]}, s0 = {G['fade']['S'][0]}, s1 = {G['fade']['S'][1]} }},")
    w("\t\tpoly = { " + ", ".join(f"{f(p[0])}, {f(p[1])}" for p in G["poly"]) + " },")
    w("\t\tr = {")
    for r in ("1", "2", "3"):
        w("\t\t\t{ " + ", ".join(f(v, 2) for v in G["risers"][r]) + " },")
    w("\t\t},")
    w("\t\tgaps = {")
    for r in ("1", "2", "3"):
        w("\t\t\t{ " + ", ".join(f"{{ z0 = {f(g['z0'])}, z1 = {f(g['z1'])}, " + (f"cx = {f(g['cx'])}, " if g['cx'] is not None else "") + f"w = {f(g['w'])} }}" for g in G["gaps"][r]) + " },")
    w("\t\t},")
    w("\t}")
    w("\tZE.ground = G")
    w("\tlocal function inPoly(poly: { number }, x: number, z: number): boolean")
    w("\t\tlocal ins, n = false, #poly // 2")
    w("\t\tfor i = 1, n do")
    w("\t\t\tlocal j = i % n + 1")
    w("\t\t\tlocal ax, az, bx, bz = poly[2 * i - 1], poly[2 * i], poly[2 * j - 1], poly[2 * j]")
    w("\t\t\tif (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end")
    w("\t\tend")
    w("\t\treturn ins")
    w("\tend")
    w("\t-- the district's outline (\"clear\" and \"terrain\" work inside it; the ground is the ridge's at its edge)")
    w("\tfunction ZE.inside(x: number, z: number): boolean")
    w("\t\treturn inPoly(G.poly, x, z)")
    w("\tend")
    w("\t-- riser r's line at z")
    w("\tfunction ZE.riserX(r: number, z: number): number")
    w("\t\tlocal list = G.r[r]")
    w("\t\tlocal t = (z - G.z0) / G.dz")
    w("\t\tlocal i = math.clamp(math.floor(t), 0, #list - 2)")
    w("\t\tlocal u = math.clamp(t - i, 0, 1)")
    w("\t\treturn list[i + 1] + (list[i + 2] - list[i + 1]) * u")
    w("\tend")
    w("\t-- riser r's step at z: its centre and its width (sharp under a wall; in a gap and GAP's ease beside it, wider)")
    w("\tfunction ZE.stepAt(r: number, z: number): (number, number, number)")
    w("\t\tlocal c, wd, open = ZE.riserX(r, z), G.sharp, 0")
    w("\t\tfor _, g in G.gaps[r] do")
    w("\t\t\tlocal d = math.max(g.z0 - z, 0, z - g.z1)")
    w("\t\t\tif d < G.ease then")
    w("\t\t\t\tlocal u = 1 - smooth(d / G.ease)")
    w("\t\t\t\tif g.cx then c += (g.cx - c) * u end")
    w("\t\t\t\twd += (g.w - wd) * u")
    w("\t\t\t\topen = math.max(open, u)")
    w("\t\t\tend")
    w("\t\tend")
    w("\t\treturn c, wd, open")
    w("\tend")
    w("\t-- how much of the steps stands at z (1 between the bends, fading to 0 beyond them: the ridge's own slope)")
    w("\tfunction ZE.steps(z: number): number")
    w("\t\tif z < G.fade.n0 then return 1 - smooth((G.fade.n0 - z) / (G.fade.n0 - G.fade.n1)) end")
    w("\t\tif z > G.fade.s0 then return 1 - smooth((z - G.fade.s0) / (G.fade.s1 - G.fade.s0)) end")
    w("\t\treturn 1")
    w("\tend")
    w("\t-- the ground's height over the plain at (x, z) in the district (W.height adds the plain's level, the beds and benches)")
    w("\tfunction ZE.base(x: number, z: number, rise: number): number")
    w("\t\tlocal h = 0")
    w("\t\tfor r = 1, 3 do")
    w("\t\t\tlocal c, wd = ZE.stepAt(r, z)")
    w("\t\t\th += (G.levels[r + 1] - G.levels[r]) * smooth((x - c) / wd + 0.5)")
    w("\t\tend")
    w("\t\tlocal a = ZE.steps(z)")
    w("\t\treturn h * a + rise * (1 - a)")
    w("\tend")
    # 6. the rest of the district (blocks, buildings, walls, props): z4b_blocks.py's data
    if blocks:
        for line in blocks["lua"]:
            w(line)
    w("\tZE.spots = { { \"Highstep's middle (Z4b)\", P(16560, 200) }, { \"Bell Square (Z4b)\", V3(16520, 30, 790) } }")
    w("end")
    w("")
    block = "\n".join(L) + "\n"

    anchor = "----------------------------------------------------------------------------------------\n-- WHERE A DECK IS:"
    a = text.index(anchor)
    assert text.count(anchor) == 1
    out = text[:a] + block + "\n" + text[a:]
    # the edits, each found once
    def rep(old, new):
        nonlocal out
        assert out.count(old) == 1, "not once: " + old[:80]
        out = out.replace(old, new)
    rep("full = full, blend = if ch.kind == \"highway\" then 120 else 36,",
        "full = full, blend = (ch.blends and ch.blends[i - 1]) or ch.blend or (if ch.kind == \"highway\" then 120 else 36), -- (contract Z4b: a chain's own bench)")
    rep("\tlocal rise, out = ridge(x, z)\n",
        "\tlocal rise, out = ridge(x, z)\n\tif W.Z4b and W.Z4b.inside(x, z) then rise = W.Z4b.base(x, z, rise) end -- (contract Z4b: Highstep's steps)\n")
    rep("----------------------------------------------------------------------------------------\n-- THE LAYOUT'S OWN CHECKS",
        "-- (contract Z4b) Highstep's places and its streets' names, after the east's\nfor _, s in W.Z4b.spots do table.insert(W.Spots, s) end\n"
        "for _, r in W.Z4b.names do table.insert(W.Map.roads, r) end\n\n"
        "----------------------------------------------------------------------------------------\n-- THE LAYOUT'S OWN CHECKS")
    header = ("-- layouts/east_z4b.lua (contract Z4b, 2026-11-23): a COPY of layouts/east.lua as built (SHA-256\n"
              f"-- {sha}) with Summit City's terraced district \"Highstep\" (the block CONTRACT Z4b, written by\n"
              "-- tools/z4b_layout.py). To build it, copy it over layouts/east.lua (the built one kept as pre/Z4b/layouts/east.lua):\n"
              "-- reports/Z4b.md, \"Run order\".\n")
    out = header + out
    open(out_path, "w", newline="\n").write(out)
    print(f"wrote {out_path}: {len(out)} bytes (east.lua {len(text)} bytes, SHA-256 {sha}); Streets = {streets}")


if __name__ == "__main__":
    main()
