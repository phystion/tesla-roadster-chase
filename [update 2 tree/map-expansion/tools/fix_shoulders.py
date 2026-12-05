"""One-off edit (2026-11-21): the user: "for the highhways dont add a breakdown lane". This layout's highways (the
island's ring road, both bridges) were 96 wall to wall = six lanes (66) + a 15-stud paved shoulder each side; they become
66, the old Ring's and Coast's width. With the barrier at the lanes' edge the game's slip roads fit as they were made:
the ring gets a flat opening at each junction, half the meeting road + 10 (sliproads.lua's NOSE_PAD), which that
builder's nose barrier fills exactly (at 96 its noses stood 15 inside the ring's own barrier). The fork keeps one width.
Run from the work folder; the file before: pre/before_shoulders/layout.lua."""
import io

def edit(path, pairs):
    s = io.open(path, encoding="utf-8").read()
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)

edit("layout.lua", [
("""local RING_W = 96 -- the game's highway, wall to wall: the ring and the bridges
""",
 """-- the highways' width: six lanes, the barriers at their edge. NO BREAKDOWN LANE (the user, 2026-11-21: "for the
-- highhways dont add a breakdown lane"; until then 96 = the lanes + a 15-stud paved shoulder each side, the look of
-- Halo City's beltway, which is narrowed too). The old Ring's and Coast's width.
local RING_W = 66
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD: a junction's flat opening in a highway's barrier = half the road + this
"""),
("""-- (no opening in the ring's barriers: the slip roads' builder cuts them where an exit or a merge lane crosses; no lamp
-- within 150 of a junction, where those lanes run)
local quiet = {}
for _, s in stops do table.insert(quiet, { side = 1, i = (ringNode(s)), half = 0, lamps = 150 }) end
local ringLampGaps = {}
do
	local arc = 0
	for i = 2, #ringPts do
		arc += (ringPts[i] - ringPts[i - 1]).Magnitude
		for _, q in quiet do
			if q.i == i then table.insert(ringLampGaps, { arc - q.lamps, arc + q.lamps }) end
		end
	end
end
table.insert(W.Chains, { name = "CRing", root = ROOT, kind = "highway", width = RING_W, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, lampGaps = ringLampGaps })
""",
 """-- At each junction the ring's barrier has the flat opening the slip roads' builder expects (half the meeting road +
-- NOSE: its nose barrier fills exactly that, and it trims the barrier only where an exit or a merge lane crosses): on the
-- inside for a link, on the outside for a bridge. No lamp within 150 of a junction, where those lanes run.
local mouths, ringLampGaps = {}, {}
for _, l in LINKS do
	table.insert(mouths, { side = 1, i = (ringNode(l[2])), half = (if l.wide then WIDE else NARROW).width / 2 + NOSE })
end
for _, b in BRIDGES do table.insert(mouths, { side = -1, i = (ringNode(b.verts[#b.verts])), half = RING_W / 2 + NOSE }) end
do
	local arc, at = 0, {}
	for i = 2, #ringPts do
		arc += (ringPts[i] - ringPts[i - 1]).Magnitude
		at[i] = arc
	end
	for _, m in mouths do table.insert(ringLampGaps, { at[m.i] - 150, at[m.i] + 150 }) end
end
table.insert(W.Chains, { name = "CRing", root = ROOT, kind = "highway", width = RING_W, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, lampGaps = ringLampGaps, mouths = mouths })
"""),
("""	local across, open, halfAt = RING_W / 2 + 4, nil, nil
""",
 """	-- (a bridge that meets its highway square on: the opening the slip roads' nose fills, as at the ring)
	local across, open, halfAt = RING_W / 2 + NOSE, nil, nil
"""),
])
print("ok")
