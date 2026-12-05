"""One-off edit (2026-11-21): the user: "for the highhways dont add a breakdown lane"; asked whether Halo City's
highways go too: "Halo's highways too". City 2's highways were 96 wall to wall (six lanes = 66, + a 15-stud paved
shoulder each side): the Bayline east of its tunnel, the Midway, the beltway. They become 66 (the old Ring's and
Coast's width); everything that met their deck edge at 48 meets it at 33. Run from the [update 2 tree folder; the files
before: map-expansion/pre/city2_shoulders/."""
import io

def edit(path, pairs):
    s = io.open(path, encoding="utf-8").read()
    for a, b, n in pairs:
        assert s.count(a) == n, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)

edit("city2/layout.lua", [
("""	widths[i] = if t == nil then 96 elseif t <= 826 then 66 else 66 + 30 * math.clamp((t - 826) / 120, 0, 1)
""",
 """	-- (2026-11-21, the user: "for the highhways dont add a breakdown lane": 66 all the way; until then it widened to 96
	-- past the tunnel, the six lanes + a paved shoulder each side)
	widths[i] = 66
""", 1),
("""	{ name = "Bayline", kind = "highway", width = 96, widths = widths, lanes = 6, speed = 95, pts = pts, nodes = names,""",
 """	{ name = "Bayline", kind = "highway", width = 66, widths = widths, lanes = 6, speed = 95, pts = pts, nodes = names,""", 1),
("""bench = true, lampStep = 190, newLand = true, traffic = false, trim0 = 48, stop0 = true, endPad = 46 })""",
 """bench = true, lampStep = 190, newLand = true, traffic = false, trim0 = 33, stop0 = true, endPad = 46 })""", 1),
("""	table.insert(W.Chains, { name = "Midway", root = "City2", kind = "highway", width = 96, lanes = 6, speed = 95, pts = mp, nodes = mn,
		lampStep = 150, newLand = true, traffic = false, bench = true, benchAll = true, blend = 70, trim1 = 48, stop1 = true })""",
 """	table.insert(W.Chains, { name = "Midway", root = "City2", kind = "highway", width = 66, lanes = 6, speed = 95, pts = mp, nodes = mn,
		lampStep = 150, newLand = true, traffic = false, bench = true, benchAll = true, blend = 70, trim1 = 33, stop1 = true })""", 1),
("""	local HW = { kind = "highway", width = 96, lanes = 6, speed = 95, lampStep = 220, net = NET, bench = true, benchAll = true, blend = 70 }""",
 """	-- (66 wide since 2026-11-21: no breakdown lane; the openings at the two junctions = the meeting road's half width + 4)
	local HW = { kind = "highway", width = 66, lanes = 6, speed = 95, lampStep = 220, net = NET, bench = true, benchAll = true, blend = 70 }""", 1),
("""with(HW, { gapStart = { side = -1, len = 52 }, gapStart2 = { side = 1, len = 30 }, gapEnd = { side = 1, len = 30 } }))""",
 """with(HW, { gapStart = { side = -1, len = 37 }, gapStart2 = { side = 1, len = 30 }, gapEnd = { side = 1, len = 30 } }))""", 1),
("""with(HW, { gapStart = { side = 1, len = 30 }, gapEnd = { side = -1, len = 52 }, gapEnd2 = { side = 1, len = 30 } }))""",
 """with(HW, { gapStart = { side = 1, len = 30 }, gapEnd = { side = -1, len = 37 }, gapEnd2 = { side = 1, len = 30 } }))""", 1),
("""with(BV, { trim0 = 18, trim1 = 48 }))""", """with(BV, { trim0 = 18, trim1 = 33 }))""", 2),
("""with(ST, { trim0 = 20, trim1 = 48 }))""", """with(ST, { trim0 = 20, trim1 = 33 }))""", 1),
])
print("ok")
