"""One-off edit (2026-11-21, the planning session's review of subagent A's files): the Coast Bridge forks off the Coast
highway at C150 with a deck of its own from the first stud (the contract had the deck start 223 studs out, which left a
hole in the road between the two decks). Run once from the work folder; the files as the agent left them: pre/agent/."""
import io

def edit(path, pairs):
    s = io.open(path, encoding="utf-8").read()
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)

edit("layout.lua", [
("""-- the Coast highway's south-east bend at C150 (RoadNetwork.CoastBounds: centre (X1, Z - R), radius R): its deck (66 wide)
-- and barrier reach 35 from its centre line (build/map/roads.lua). The Coast Bridge's deck starts where its own edge and
-- barrier (BRIDGE_REACH from its line) are clear of them.
local COAST_BEND = { x = 3000, z = 1850, r = 300, reach = 35 }
local BRIDGE_REACH = RING_W / 2 + 2
""",
"""-- the Coast highway's south-east bend at C150 (RoadNetwork.CoastBounds: centre (X1, Z - R), radius R): its deck (66 wide)
-- and barrier reach 35 from its centre line (build/map/roads.lua). THE COAST FORK: the bridge's deck begins AT C150, the
-- Coast's own width, 0.05 under it (as the Bayline leaves the Coast at CO_HS), and runs straight on where the highway
-- bends north; it keeps that width for FORK.keep studs and grows to the bridge's over FORK.grow. The bend's outer barrier
-- is opened from C150 to where it crosses the bridge's own left barrier (10_clear.lua); from there the bridge's begins.
-- `start` = where a deck of the bridge's full width would clear the bend: the profile's level stretch is counted from it.
local COAST_BEND = { x = 3000, z = 1850, r = 300, reach = 35 }
local BRIDGE_REACH = RING_W / 2 + 2
local FORK = { w0 = 66, keep = 250, grow = 150 }
"""),
("""leaves = { "Roads", "Coast" }, bend = COAST_BEND,""", """leaves = { "Roads", "Coast" }, bend = COAST_BEND, fork = FORK,"""),
("""	local up = b.start + 200
""",
"""	-- (never later than the first piece's end: that piece is the deck on today's land, level and capped)
	local up = math.min(b.start + 200, b.cut0)
"""),
("""	piece(b.name .. "Stub0", 1, split[1], { traffic = false, trim0 = b.start })
	piece(b.name .. "Stub1", split[2], #pts, { traffic = false, trim1 = RING_W / 2 })
	piece(b.name, split[1], split[2], {})
	table.insert(W.Bridges, { name = b.name, pts = pts, start = b.start, leaves = b.leaves, bend = b.bend })
""",
"""	-- the first piece lies on today's land, level with the road it leaves: a ground-level deck (the road layer caps the
	-- terrain under it and culls no lamp round it), lamps beside it, no piers
	local stub0 = { traffic = false, raised = false, piers = false, deckLamps = false }
	local across, open, halfAt = RING_W / 2 + 4, nil, nil
	if b.fork then
		local f = b.fork
		local function widthAt(s: number): number
			return f.w0 + (RING_W - f.w0) * math.clamp((s - f.keep) / f.grow, 0, 1)
		end
		local along, widths = 0, {}
		for i = 1, split[1] do
			if i > 1 then along += (pts[i] - pts[i - 1]).Magnitude end
			widths[i] = widthAt(along)
		end
		-- where the bend's outer barrier (bend.r + reach - 1 from its centre; the fork leaves it at a tangent) crosses the
		-- deck's left barrier (half the deck + 1 off its line; the deck's width runs straight from node to node)
		local s2 = (pts[2] - pts[1]).Magnitude
		local function gap(s: number): number
			local h = (widths[1] + (widths[2] - widths[1]) * s / s2) / 2 + 1
			return math.sqrt(s * s + (b.bend.r - h) ^ 2) - (b.bend.r + b.bend.reach - 1)
		end
		local lo, hi = 0, s2
		assert(gap(lo) < 0 and gap(hi) > 0, b.name .. ": the fork's first deck piece does not clear the bend")
		while hi - lo > 0.01 do
			local mid = (lo + hi) / 2
			if gap(mid) < 0 then lo = mid else hi = mid end
		end
		open = hi + 3
		across = (widths[1] + (widths[2] - widths[1]) * open / s2) / 2 + 2
		halfAt = function(s: number): number return widthAt(s) / 2 end
		stub0.lowStart, stub0.widths = true, widths
		stub0.barrierGaps = { [-1] = { { -1, open } } }
		stub0.lampGaps = { { -1, open + 60 } }
	else
		stub0.trim0 = b.start
	end
	piece(b.name .. "Stub0", 1, split[1], stub0)
	piece(b.name .. "Stub1", split[2], #pts, { traffic = false, trim1 = RING_W / 2 })
	piece(b.name, split[1], split[2], {})
	-- (10_clear.lua) the barrier of the road it leaves goes within `across` of the bridge's line, along its first `open`
	-- studs (nil: its whole first straight); trees and lamps within halfAt(along) + 12 of it (nil: the full deck's half)
	table.insert(W.Bridges, { name = b.name, pts = pts, leaves = b.leaves, bend = b.bend, across = across, open = open, halfAt = halfAt })
"""),
("""W.Bridges = {} -- (10_clear.lua) each bridge's nodes, where its deck starts, the road it leaves (its folder under Map)""",
 """W.Bridges = {} -- (10_clear.lua) each bridge's nodes, the road it leaves (its folder under Map), its opening in that road's barrier"""),
])

edit("10_clear.lua", [
("""local REACH, MOUTH = 96 / 2 + 12, 52
""",
"""local HALF, CLEAR = 96 / 2, 12 -- the deck's half width (a bridge's own halfAt where it is narrower), the clearance beside it
"""),
("""--     within the deck + 12 of the bridge's line (REACH) where that line is still on land (today's shore, W.OldShore);
--   * the barrier the bridge breaks through where it leaves its road: the Coast highway's outer barrier in its bend at
--     C150 (farther from the bend's centre than its centre line) and the beltway's south barrier at C2BS_33, within 52
--     of the bridge's line along its first straight (a trunk mouth's opening). A piece wholly in that opening goes; one
--     that reaches out of it goes too, and its stretch outside is laid again as a copy (attribute MX = "south").""",
"""--     within the deck + 12 of the bridge's line where that line is still on land (today's shore, W.OldShore);
--   * the barrier the bridge breaks through where it leaves its road, within the bridge's `across` of its line along its
--     first straight (its first `open` studs where the layout gives that): the Coast highway's outer barrier in its bend
--     from C150 to where it crosses the bridge's own (farther from the bend's centre than its centre line), and the
--     beltway's south barrier at C2BS_33. A piece wholly in that opening goes; one that reaches out of it goes too, and
--     its stretch outside is laid again as a copy (attribute MX = "south")."""),
("""	for i = 2, #b.pts do
		local a, e = flat(b.pts[i - 1]), flat(b.pts[i])
		if math.min(a.Z, e.Z) >= W.OldShore + REACH then break end
		local u, len = (e - a).Unit, (e - a).Magnitude
		local r = V3(-u.Z, 0, u.X)
		local function inBed(p: Vector3): boolean
			local d = flat(p) - a
			return math.abs(d:Dot(r)) <= REACH and d:Dot(u) >= 0 and d:Dot(u) <= len
		end
		local mid = (a + e) / 2
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 45, 0), e + V3(0, 45, 0)), V3(2 * REACH + 4, 100, len + 4), op) do""",
"""	local along = 0 -- studs along the bridge to the segment's end
	for i = 2, #b.pts do
		local a, e = flat(b.pts[i - 1]), flat(b.pts[i])
		if math.min(a.Z, e.Z) >= W.OldShore + HALF + CLEAR then break end
		local u, len = (e - a).Unit, (e - a).Magnitude
		local r = V3(-u.Z, 0, u.X)
		local from = along
		along += len
		local function inBed(p: Vector3): boolean
			local d = flat(p) - a
			local half = if b.halfAt then b.halfAt(from + d:Dot(u)) else HALF
			return math.abs(d:Dot(r)) <= half + CLEAR and d:Dot(u) >= 0 and d:Dot(u) <= len
		end
		local mid = (a + e) / 2
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 45, 0), e + V3(0, 45, 0)), V3(2 * (HALF + CLEAR) + 4, 100, len + 4), op) do"""),
("""		len = (flat(b.pts[i]) - o):Dot(u)
	end
""",
"""		len = (flat(b.pts[i]) - o):Dot(u)
	end
	len = math.min(len, b.open or len)
"""),
("""V3(2 * MOUTH + 8, 40, len + 8), rop) do""", """V3(2 * b.across + 8, 40, len + 8), rop) do"""),
("""		keep((e0 - o):Dot(r), (e1 - o):Dot(r), -MOUTH, MOUTH)""", """		keep((e0 - o):Dot(r), (e1 - o):Dot(r), -b.across, b.across)"""),
])
print("ok")
