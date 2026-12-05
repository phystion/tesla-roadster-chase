"""One-off edit (2026-11-21): the user's answers on the highways: "Ground-level merges", "Every boulevard + every 2nd
street", "New roads only", "just lane merging onto highways and exits like actual highways".
layout.lua: 16 links instead of 6 (avenues 2, 4, 6, 8, 10 north and south; streets 1, 3, 5 west and east), none with a
stop line or a flat mouth at the ring: each meets it by an exit lane and a merge lane (W.Slips -> RoadNetwork.SlipRoads,
laid by the game's own build/map/sliproads.lua). The bridges' landings on the ring and the Halo Bridge's start the same.
50_sidewalks.lua: the grid's outside sidewalk is broken at every link (W.CityC.links). 60_world.lua: "slip" / "slip-undo"."""
import io

def edit(path, pairs):
    s = io.open(path, encoding="utf-8").read()
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)

edit("layout.lua", [
("""-- the links (g1_network.py's order): the boulevards on from the grid's edge to the ring, avenues 3 and 7 north and
-- south, the Strip west and east
local LINKS = {}
for _, i in { 4, 8 } do
	table.insert(LINKS, { V3(xs[i], 0, zs[1]), V3(xs[i], 0, RING.z0) })
	table.insert(LINKS, { V3(xs[i], 0, zs[5]), V3(xs[i], 0, RING.z1) })
end
table.insert(LINKS, { V3(xs[1], 0, zs[3]), V3(RING.x0, 0, zs[3]) })
table.insert(LINKS, { V3(xs[11], 0, zs[3]), V3(RING.x1, 0, zs[3]) })
""",
"""-- THE LINKS: the grid's roads that run on to the ring (the user, 2026-11-21: "need more highway merging ... more
-- realistic in a city"; asked how many: "Every boulevard + every 2nd street"): avenues 2, 4, 6, 8, 10 (1-based; 4 and 8
-- the boulevards) north and south, streets 1, 3, 5 (3 the Strip) west and east: 16. Each { from (its grid node), to
-- (on the ring), wide, side }. None crosses the ring or stops at it: it meets it by an exit lane and a merge lane
-- (SLIP below).
local LINKS = {}
for _, i in { 2, 4, 6, 8, 10 } do
	table.insert(LINKS, { V3(xs[i], 0, zs[1]), V3(xs[i], 0, RING.z0), wide = WIDE_X[i] == true, side = "n" })
	table.insert(LINKS, { V3(xs[i], 0, zs[5]), V3(xs[i], 0, RING.z1), wide = WIDE_X[i] == true, side = "s" })
end
for _, k in { 1, 3, 5 } do
	table.insert(LINKS, { V3(xs[1], 0, zs[k]), V3(RING.x0, 0, zs[k]), wide = WIDE_Z[k] == true, side = "w" })
	table.insert(LINKS, { V3(xs[11], 0, zs[k]), V3(RING.x1, 0, zs[k]), wide = WIDE_Z[k] == true, side = "e" })
end
-- (50_sidewalks.lua) where the grid's outside sidewalk is broken: per side, each link's place along it and its width
W.CityC.links = { n = {}, s = {}, w = {}, e = {} }
for _, l in LINKS do
	table.insert(W.CityC.links[l.side], { at = if l.side == "n" or l.side == "s" then l[1].X else l[1].Z, width = (if l.wide then WIDE else NARROW).width })
end
-- EXITS AND MERGES like a real highway's (the user: "just lane merging onto highways and exits like actual highways"):
-- the game's own slip roads (RoadNetwork.SlipRoads, laid by build/map/sliproads.lua): the highway's kerb lane leaves
-- `exit` studs before the junction and curves into the road, the road's lane curves out and joins the kerb lane `merge`
-- studs after it; the road reaches its lanes `reach` studs from the junction. The Ring's own numbers of 2026-10-27.
local SLIP = { exit = 110, merge = 110, reach = 80 }
W.Slips = {} -- { node, street = the road's neighbour node | road = its chain, exit, merge, reach } for 60_world "slip"
"""),
("""-- an opening in the inner barrier at each link, in the outer one at each bridge
local mouths = {}
for _, l in LINKS do table.insert(mouths, { side = 1, i = (ringNode(l[2])), half = 26 }) end
for _, b in BRIDGES do table.insert(mouths, { side = -1, i = (ringNode(b.verts[#b.verts])), half = 52 }) end
table.insert(W.Chains, { name = "CRing", root = ROOT, kind = "highway", width = RING_W, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, mouths = mouths })
""",
"""-- (no opening in the ring's barriers: the slip roads' builder cuts them where an exit or a merge lane crosses; no lamp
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
"""),
("""-- THE AVENUES: one chain each through every crossing. Avenues 3 and 7 run on into links at both ends. Every other""",
 """-- THE AVENUES: one chain each through every crossing. Avenues 3 and 7 (the boulevards) run on into links at both ends
-- (the other avenues with a link: that link starts at the avenue deck's end). Every other"""),
("""-- THE LINKS: no sidewalk, a STOP line at the ring. The Strip's start at its edge avenue's deck edge; avenues 3 and 7's at
-- their end crossing, whose outer half they cover.
for n, l in LINKS do
	local _, ringName = ringNode(l[2])
	local ch = with(WIDE, { name = "CLink" .. (n - 1), root = ROOT, lampStep = LAMPS, district = "CityC", pts = { l[1], l[2] },
		nodes = { crossName(l[1].X, l[1].Z), ringName }, trim1 = RING_W / 2, stop1 = true })
	if l[1].Z == zs[3] then
		ch.trim0, ch.stop0 = EDGE, true
	else
		ch.junctions = { { i = 1, half = EDGE } }
	end
	table.insert(W.Chains, ch)
end
""",
"""-- THE LINKS' CHAINS: no sidewalk, no stop line at the ring (its deck ends at the ring's: the exit and merge lanes leave
-- and join it `reach` studs before). A west / east link starts at its edge avenue's deck edge with a stop line; a
-- boulevard's north / south link at its end crossing, whose outer half it covers; another avenue's at that avenue's
-- deck end (the edge street's far side).
for n, l in LINKS do
	local _, ringName = ringNode(l[2])
	local from = crossName(l[1].X, l[1].Z)
	local ch = with(if l.wide then WIDE else NARROW, { name = "CLink" .. (n - 1), root = ROOT, lampStep = LAMPS, district = "CityC", pts = { l[1], l[2] },
		nodes = { from, ringName }, trim1 = RING_W / 2, lampGaps = { { 320 - SLIP.reach - 20, 321 } } })
	if l.side == "w" or l.side == "e" then
		ch.trim0, ch.stop0 = EDGE, true
	elseif l.wide then
		ch.junctions = { { i = 1, half = EDGE } }
	else
		ch.trim0 = EDGE
	end
	table.insert(W.Chains, ch)
	table.insert(W.Slips, { node = ringName, street = from, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
end
"""),
("""	piece(b.name .. "Stub0", 1, split[1], stub0)
	piece(b.name .. "Stub1", split[2], #pts, { traffic = false, trim1 = RING_W / 2 })
""",
"""	piece(b.name .. "Stub0", 1, split[1], stub0)
	piece(b.name .. "Stub1", split[2], #pts, { traffic = false, trim1 = RING_W / 2 })
	-- the landing on the ring, and a bridge that leaves a highway square on (the Halo Bridge at the beltway; the Coast
	-- Bridge forks off the Coast highway: lanes that run straight on need none), by an exit and a merge lane
	table.insert(W.Slips, { node = landing, road = b.name .. "Stub1", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	if not b.fork then
		table.insert(W.Slips, { node = b.from, road = b.name .. "Stub0", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	end
"""),
])

edit("50_sidewalks.lua", [
("""-- the grid's outside: every boulevard runs on to the ring as a link of its own width, both ends
local function pieces(lo: number, hi: number, wide: { [number]: boolean }, at: { number }): { { number } }
	local links = {}
	for k in wide do table.insert(links, at[k]) end
	table.sort(links)
	local out, from = {}, lo
	for _, c in links do
		table.insert(out, { from, c - CC.widths.wide / 2 })
		from = c + CC.widths.wide / 2
	end
	table.insert(out, { from, hi })
	return out
end
""",
"""-- the grid's outside, broken where a link runs on to the ring (W.CityC.links: its place along the side, its width)
local function pieces(lo: number, hi: number, links: { any }): { { number } }
	local list = table.clone(links)
	table.sort(list, function(a, b) return a.at < b.at end)
	local out, from = {}, lo
	for _, l in list do
		if l.at - l.width / 2 - from > 0.1 then table.insert(out, { from, l.at - l.width / 2 }) end
		from = l.at + l.width / 2
	end
	if hi - from > 0.1 then table.insert(out, { from, hi }) end
	return out
end
"""),
("""for _, p in pieces(X0 - wW, X1 + wE, CC.wideX, xs) do
	add(p[1], p[2], Z0 - wN, Z0)
	add(p[1], p[2], Z1, Z1 + wS)
end
for _, p in pieces(Z0, Z1, CC.wideZ, zs) do
	add(X0 - wW, X0, p[1], p[2])
	add(X1, X1 + wE, p[1], p[2])
end
""",
"""for _, p in pieces(X0 - wW, X1 + wE, CC.links.n) do add(p[1], p[2], Z0 - wN, Z0) end
for _, p in pieces(X0 - wW, X1 + wE, CC.links.s) do add(p[1], p[2], Z1, Z1 + wS) end
for _, p in pieces(Z0, Z1, CC.links.w) do add(X0 - wW, X0, p[1], p[2]) end
for _, p in pieces(Z0, Z1, CC.links.e) do add(X1, X1 + wE, p[1], p[2]) end
"""),
("""local what = ("%d sidewalk parts (%d blocks x 4, %d round the grid), top %.2f on a %.2f road"):format(#rects, blocks, #rects - 4 * blocks, top, roadTop)""",
 """local what = ("%d sidewalk parts (%d blocks x 4, %d round the grid between its links), top %.2f on a %.2f road"):format(#rects, blocks, #rects - 4 * blocks, top, roadTop)"""),
])

edit("60_world.lua", [
("""--   "dry":  what "net" would write; nothing written.
""",
"""--   "slip": RoadNetwork.SlipRoads = this layout's exits and merges (W.Slips), in place of the empty list the game has
--           had since 2026-10-27 (the old map's own nine are not switched on: the user, 2026-11-21, "New roads only");
--           then build/map/sliproads.lua lays them. "slip-undo": the empty list back.
--   "dry":  what "net" would write; nothing written.
"""),
("""assert(mode == "traffic" or mode == "traffic-undo", "mode: net | net-undo | traffic | traffic-undo | dry")
""",
"""if mode == "slip" or mode == "slip-undo" then
	local W = C.world()
	local rows = {}
	for _, s in W.Slips do
		table.insert(rows, ('\\t{ node = "%s", %s = "%s", exit = %d, merge = %d, reach = %d },\\n'):format(s.node, if s.street then "street" else "road", s.street or s.road, s.exit, s.merge, s.reach))
	end
	local OFF = "RoadNetwork.SlipRoads = {}\\n"
	local ON0, ON1 = "RoadNetwork.SlipRoads = { -- MX SOUTH (was {}: the old map's slip roads stay off)\\n", "} -- MX SOUTH SLIP END\\n"
	local road = game.ReplicatedStorage.Shared.RoadNetwork
	local text = string.gsub(road.Source, "\\r", "")
	local a = string.find(text, ON0, 1, true)
	if a then
		local _, b = string.find(text, ON1, a, true)
		text = string.sub(text, 1, a - 1) .. OFF .. string.sub(text, b + 1)
	end
	local o0, o1 = string.find(text, OFF, 1, true)
	assert(o0, "RoadNetwork: the SlipRoads line was not found")
	if mode == "slip" then
		text = string.sub(text, 1, o0 - 1) .. ON0 .. table.concat(rows) .. ON1 .. string.sub(text, o1 + 1)
	end
	assert(loadstring(text, "=RoadNetwork"), "the new RoadNetwork does not compile")
	C.waypoint("Before " .. C.label .. " slip roads data (" .. mode .. ")")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(road, function() return text end)
	C.waypoint(C.label .. " slip roads data (" .. mode .. ")")
	return ("RoadNetwork.SlipRoads: %d sides"):format(if mode == "slip" then #rows else 0)
end
assert(mode == "traffic" or mode == "traffic-undo", "mode: net | net-undo | slip | slip-undo | traffic | traffic-undo | dry")
"""),
])
print("ok")
