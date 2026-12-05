-- map-expansion/68_rural_roads.lua (contract X, 2026-11-22): THE SIDE ROADS' GROUND AND CHECKS, for the region "rural"
-- (_G.MX_REGION = "rural": layouts/rural.lua). The decks themselves are laid by the road layer as every region's are
-- (40_roads.lua: city2/40_roads.lua into Map.Roads.MXRural), their road data by 60_world.lua; what no builder did for a
-- road laid over land that stands already is here:
--   "dry"     read only: per road the real ground under its line (rays every 8 studs) against its levels (the most it
--             would cut and fill), what stands in its way (every part within the deck + 8 each side up to 14 over it that
--             is not terrain: trees and lamps 10_clear.lua moves, the rest named), and per join to a highway what stands
--             where its exit and merge lanes go (the ramps' corridor along the highway on the road's side: a stunt bay, a
--             roadside stop, a road stunt there means the join's other candidate: tools/x_out.py --join)
--   "heights" read only: the real ground under every road's dense samples (every ~8 studs, as tools/x_gen.py samples
--             them), as JSON (returned): save it and run tools/x_out.py with --heights <file> --write to lay the levels on
--             the real ground rather than the layouts' 32-stud grids (BEFORE "grade": it reads the ground as it is)
--   "grade-dry" the ground "grade" would write: per road the studs^3 it cuts and fills and the columns it leaves alone
--   "grade"   the ground under and beside every deck (in the background: _G.MX_RuralRoads): under the deck bare and 1.2
--             under the plain's level (the mainland's cuttings' rule), from 3 inside the deck's edge to 2 beyond it at the
--             plain's level (the node line + W.SURF), then out over a shoulder 3 x as wide as the height it makes up (6 ..
--             48) back to the ground as it was (a smooth step). Never under or within 8 of a standing road's deck (its own
--             bed), never a column whose ground lies outside the stretch's band (counted). Each stretch is first kept by
--             Terrain:CopyRegion in ServerStorage.MXRemoved.RuralTerrain (attributes Corner, Order)
--   "grade-undo" those stretches pasted back, newest first
--   "check"   read only, after 40_roads.lua: every deck's top on its node line (rays every 8: within 0.05), no terrain at or
--             over a deck (rays at its middle and 1 inside each edge), each join's two surfaces level (a slip join's deck
--             0.04 .. 0.06 under the highway's; a T's stem and its through road, a dead end and its town street: within
--             0.05), nothing in a lane (a car's box, 8 x 5 x 16, over each lane every 8 studs: every part but the roads')
-- Run order (reports/X.md has it whole): 10_clear "apply"; 68_rural_roads "grade"; 40_roads "apply"; 60_world "net",
-- "slip"; build/map/sliproads.lua; 68_rural_places; then "check".
local C, mode = ...
local W = C.world()
assert(W.region == "rural", "68_rural_roads.lua is the rural region's (_G.MX_REGION = \"rural\")")
local map = C.map
local T = workspace.Terrain
local MAT = Enum.Material
local V3 = Vector3.new
local HALF = W.HALF
local CORE, EDGE_IN, OUT = HALF - 3, 3, 2 -- under the deck to half - 3; the plain's level from there to half + 2
local SH_MIN, SH_MAX, SH_K = 6, 48, 3 -- the shoulder: 3 x the height it makes up, 6 .. 48
local STD_KEEP = 8 -- never within this of a standing road's deck edge
local REACH = HALF + OUT + SH_MAX
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local function place(v: Vector3): string
	return ("(%.0f, %.0f)"):format(v.X, v.Z)
end

-- THE STANDING ROADS (every edge of the road data that is not this region's): their decks, flat, in a 64 grid
local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
local STD = {}
local function addTo(grid: any, s: any, reach: number)
	for gx = math.floor((math.min(s.ax, s.bx) - reach) / 64), math.floor((math.max(s.ax, s.bx) + reach) / 64) do
		for gz = math.floor((math.min(s.az, s.bz) - reach) / 64), math.floor((math.max(s.az, s.bz) + reach) / 64) do
			local k = gx * 65536 + gz
			grid[k] = grid[k] or {}
			table.insert(grid[k], s)
		end
	end
end
do
	local seen = {}
	for name, list in RN.Adjacency do
		for _, a in list do
			local e = a.edge
			if not seen[e] and string.sub(name, 1, 5) ~= "MXRU_" and string.sub(a.node, 1, 5) ~= "MXRU_" then
				seen[e] = true
				local p, q = RN.Nodes[name], RN.Nodes[a.node]
				addTo(STD, { ax = p.X, az = p.Z, bx = q.X, bz = q.Z, ay = p.Y, by = q.Y, half = e.width / 2, road = e.road }, REACH + 40)
			end
		end
	end
end
-- THE SIDE ROADS' OWN SEGMENTS (the layout's chains as laid, untrimmed: the bed reaches to the node)
local MINE = {}
local pieces = {}
for _, ch in W.Chains do
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		local s = { ax = a.X, az = a.Z, bx = b.X, bz = b.Z, ay = a.Y, by = b.Y, ch = ch, i = i - 1 }
		addTo(MINE, s, REACH)
		table.insert(pieces, s)
	end
end
local function segAt(s: any, x: number, z: number): (number, number)
	local dx, dz = s.bx - s.ax, s.bz - s.az
	local l2 = dx * dx + dz * dz
	local u = if l2 > 0 then math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / l2, 0, 1) else 0
	return math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2), s.ay + (s.by - s.ay) * u
end
-- the nearest side road's centre line at (x, z): its distance and its node line's level there (nil: none within REACH)
local function nearest(x: number, z: number): (number?, number?)
	local best, y = math.huge, nil
	for _, s in MINE[math.floor(x / 64) * 65536 + math.floor(z / 64)] or {} do
		local d, yy = segAt(s, x, z)
		if d < best then best, y = d, yy end
	end
	if best == math.huge then return nil, nil end
	return best, y
end
-- how far (x, z) lies outside the nearest standing deck's edge (math.huge: none near)
local function standingGap(x: number, z: number): number
	local best = math.huge
	for _, s in STD[math.floor(x / 64) * 65536 + math.floor(z / 64)] or {} do
		local d = segAt(s, x, z)
		best = math.min(best, d - s.half)
	end
	return best
end

-- THE DENSE SAMPLES of a road (tools/x_gen.py's profile: n = ceil(length / 8) + 1 points evenly along its flat line)
local function dense(ch: any): { Vector3 }
	local arc = { 0 }
	for i = 2, #ch.pts do arc[i] = arc[i - 1] + (flat(ch.pts[i]) - flat(ch.pts[i - 1])).Magnitude end
	local total = arc[#arc]
	local n = math.max(2, math.ceil(total / 8) + 1)
	local list, k = {}, 1
	for j = 0, n - 1 do
		local s = total * j / (n - 1)
		while k < #ch.pts - 1 and arc[k + 1] < s do k += 1 end
		local u = if arc[k + 1] > arc[k] then (s - arc[k]) / (arc[k + 1] - arc[k]) else 0
		table.insert(list, ch.pts[k]:Lerp(ch.pts[k + 1], math.clamp(u, 0, 1)))
	end
	return list
end

if mode == "heights" then
	local HttpService = game:GetService("HttpService")
	local all, missing = {}, 0
	for _, ch in W.Chains do
		local list = {}
		for _, p in dense(ch) do
			local g = C.groundY(p.X, p.Z)
			if not g then missing += 1 end
			table.insert(list, math.floor((g or (p.Y + W.SURF)) * 100 + 0.5) / 100)
		end
		all[ch.name] = list
	end
	return HttpService:JSONEncode(all), ("(%d samples with no terrain under them: the layout's own level used)"):format(missing)
end

-- ONE STRETCH (a deck piece's corridor): its voxels now and as the grading wants them; the changes counted (studs^3)
local held = if mode == "grade" or mode == "grade-undo" then C.removed(W.Records.terrain) else nil
local function shape(st: any): (Region3?, any, Vector3?, number, number, number, number)
	local lo = V3(math.min(st.ax, st.bx) - REACH, 0, math.min(st.az, st.bz) - REACH)
	local hi = V3(math.max(st.ax, st.bx) + REACH, 0, math.max(st.az, st.bz) + REACH)
	-- the band: the decks' levels and the ground over the box (rays every 16)
	local gmin, gmax = math.min(st.ay, st.by) + W.SURF, math.max(st.ay, st.by) + W.SURF
	for x = lo.X, hi.X, 24 do
		for z = lo.Z, hi.Z, 24 do
			local g = C.groundY(x, z)
			if g then gmin, gmax = math.min(gmin, g), math.max(gmax, g) end
		end
	end
	local region = Region3.new(V3(lo.X, gmin - 10, lo.Z), V3(hi.X, gmax + 10, hi.Z)):ExpandToGrid(4)
	local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local corner = region.CFrame.Position - region.Size / 2
	local size = region.Size / 4
	local cut, fill, over, under = 0, 0, 0, 0
	for ix = 1, size.X do
		local x = corner.X + 4 * ix - 2
		for iz = 1, size.Z do
			local z = corner.Z + 4 * iz - 2
			-- only the columns this stretch is the nearest side road for (its neighbours shape their own)
			local d0, y0 = segAt(st, x, z)
			if d0 > REACH then continue end
			local d, deckY = nearest(x, z)
			if not d or d < d0 - 0.01 then continue end
			if standingGap(x, z) < STD_KEEP then continue end
			-- the ground as it is: the top solid cell's centre + 4 x its occupancy
			local top, g, surf = nil, nil, MAT.Grass
			for iy = size.Y, 1, -1 do
				local o = v.SolidOccupancy[ix][iy][iz]
				if o > 0 then
					top = iy
					g = corner.Y + 4 * iy - 2 + 4 * o
					surf = v.SolidMaterial[ix][iy][iz]
					break
				end
			end
			if not top then
				under += 1
				continue
			end
			if top == size.Y then
				over += 1
				continue
			end
			local plain = deckY + W.SURF
			local h
			if d <= CORE then
				h = plain - 1.2
			elseif d <= HALF + OUT then
				h = plain
			else
				local S = math.clamp(SH_K * math.abs(g - plain), SH_MIN, SH_MAX)
				if d >= HALF + OUT + S then continue end
				local t = (d - HALF - OUT) / S
				h = plain + (g - plain) * (t * t * (3 - 2 * t))
			end
			if math.abs(h - g) < 0.05 then continue end
			for iy = 1, size.Y do
				local y = corner.Y + 4 * iy - 2
				local eo = v.SolidOccupancy[ix][iy][iz]
				local o = math.clamp((h - y) / 4, 0, 1)
				if math.abs(o - eo) > 0.001 then
					cut += math.max(eo - o, 0) * 64
					fill += math.max(o - eo, 0) * 64
					v.SolidOccupancy[ix][iy][iz] = o
					if o <= 0 then
						v.SolidMaterial[ix][iy][iz] = MAT.Air
					elseif eo <= 0 then
						v.SolidMaterial[ix][iy][iz] = if d <= CORE then MAT.Ground else surf
					end
					v.LiquidOccupancy[ix][iy][iz] = 0
				end
			end
		end
	end
	return region, v, corner, cut, fill, over, under
end

if mode == "grade-undo" then
	local list = (held :: Folder):GetChildren()
	table.sort(list, function(a, b) return a:GetAttribute("Order") > b:GetAttribute("Order") end)
	C.waypoint("Before " .. C.label .. " ground (undo)")
	for _, tr in list do
		local c = tr:GetAttribute("Corner")
		T:PasteRegion(tr :: any, Vector3int16.new(c.X, c.Y, c.Z), true)
		tr:Destroy()
	end
	C.waypoint(C.label .. " ground (undo)")
	return ("the side roads' ground undone: %d stretches pasted back"):format(#list)
end

if mode == "grade-dry" or mode == "grade" then
	local state = { phase = mode, done = 0, total = #pieces, written = 0, cut = 0, fill = 0, over = 0, under = 0, finished = false, err = nil, report = nil, per = {} }
	_G.MX_RuralRoads = state
	if mode == "grade" then C.waypoint("Before " .. C.label .. " ground") end
	task.spawn(function()
		local ok, err = pcall(function()
			local order = if held then #held:GetChildren() else 0
			for n, st in pieces do
				local region, v, corner, cut, fill, over, under = shape(st)
				local key = st.ch.name
				local p = state.per[key] or { cut = 0, fill = 0, over = 0, under = 0 }
				p.cut += cut; p.fill += fill; p.over += over; p.under += under
				state.per[key] = p
				state.cut += cut; state.fill += fill; state.over += over; state.under += under
				if mode == "grade" and cut + fill >= 1 then
					local c0 = V3((corner :: Vector3).X // 4, (corner :: Vector3).Y // 4, (corner :: Vector3).Z // 4)
					local r = region :: Region3
					local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(c0.X, c0.Y, c0.Z),
						Vector3int16.new(c0.X + r.Size.X // 4 - 1, c0.Y + r.Size.Y // 4 - 1, c0.Z + r.Size.Z // 4 - 1)))
					order += 1
					copy.Name = ("%s_%03d"):format(st.ch.name, st.i)
					copy:SetAttribute("Corner", c0)
					copy:SetAttribute("Order", order)
					copy.Parent = held
					T:WriteVoxelChannels(r, 4, { SolidMaterial = v.SolidMaterial, SolidOccupancy = v.SolidOccupancy, LiquidOccupancy = v.LiquidOccupancy })
					state.written += 1
				end
				state.done = n
				task.wait()
			end
		end)
		state.err = if ok then nil else tostring(err)
		local lines = { ("%s: %d stretches, %d written; %.0f studs^3 cut, %.0f filled; columns left alone: %d with ground over the band, %d with none in it"):format(
			mode, state.done, state.written, state.cut, state.fill, state.over, state.under) }
		for _, ch in W.Chains do
			local p = state.per[ch.name]
			if p then table.insert(lines, ("  %s: cut %.0f, fill %.0f, left %d / %d"):format(ch.name, p.cut, p.fill, p.over, p.under)) end
		end
		state.report = table.concat(lines, "\n")
		state.finished = true
		if mode == "grade" then C.waypoint(C.label .. " ground") end
	end)
	return ("%s started: %d stretches; poll _G.MX_RuralRoads"):format(mode, #pieces)
end

-- THE ROUND END PADS ("pads-dry" | "pads" | "pads-undo"; 2026-11-22, after the build's "check"): city2/40_roads.lua lays a
-- road's end pad level, 0.03 under the deck's top at the end; where the last piece climbs toward the end, the level pad's
-- top stands over the deck behind the end (OrchardRoad 0.12, SaltPanLane 0.08: a real step). "pads" tilts each end pad
-- whose last piece climbs to the end to that piece: its top in the deck's own plane there, 0.03 under it, so the deck
-- and the pad behind the end meet without a step and the pad goes on at the deck's grade. A pad whose deck is level or
-- falls to the end stays level (its top is under the deck behind the end: no step; tilted, it would dip under the ground
-- graded round it). Its old CFrame kept (attribute PadCFrame0) for "pads-undo". Run after 40_roads.lua (again after any
-- re-lay of an end road).
local ownRoot = map.Roads:FindFirstChild(C.rootName)
if mode == "pads-dry" or mode == "pads" or mode == "pads-undo" then
	assert(ownRoot, "Map.Roads." .. C.rootName .. " is not laid (40_roads.lua \"apply\")")
	if mode == "pads" or mode == "pads-undo" then C.waypoint("Before " .. C.label .. " end pads (" .. mode .. ")") end
	local lines, n = {}, 0
	for _, r in W.Roads do
		if r.finish[1] ~= "end" then continue end
		local folder = ownRoot:FindFirstChild(r.name)
		local pad = folder and folder:FindFirstChild("EndPad")
		if not (pad and pad:IsA("BasePart")) then
			table.insert(lines, ("%s: no EndPad"):format(r.name))
			continue
		end
		if mode == "pads-undo" then
			local old = pad:GetAttribute("PadCFrame0")
			if old then
				pad.CFrame = old
				pad:SetAttribute("PadCFrame0", nil)
				n += 1
			end
			continue
		end
		local m = #r.pts
		local a, b = r.pts[m - 1] + V3(0, W.TOP, 0), r.pts[m] + V3(0, W.TOP, 0)
		local d = (b - a).Unit
		local across = V3(d.X, 0, d.Z).Unit:Cross(Vector3.yAxis)
		local up = across:Cross(d).Unit
		if up.Y < 0 then up = -up end
		local thick = pad.Size.X
		local want = CFrame.fromMatrix(b - up * (thick / 2 + 0.03), up, across)
		-- (how far the pad's top stands over the deck now: its top plane's height at 14 back along the deck from the end)
		local back = b - d * math.min(14, (b - a).Magnitude)
		local U = pad.CFrame.RightVector
		if U.Y < 0 then U = -U end
		local Q = pad.Position + U * (thick / 2)
		local over = Q.Y - (U.X * (back.X - Q.X) + U.Z * (back.Z - Q.Z)) / U.Y - back.Y
		local climbs = d.Y > 0.0005
		table.insert(lines, ("%s: the last piece's grade %.2f %% (%s), the pad's top %.2f over the deck 14 back"):format(r.name, 100 * d.Y / math.max(1e-6, V3(d.X, 0, d.Z).Magnitude),
			if climbs then "climbs to the end: tilted" else "level or falling: stays level", over))
		if mode == "pads" and climbs then
			if pad:GetAttribute("PadCFrame0") == nil then pad:SetAttribute("PadCFrame0", pad.CFrame) end
			pad.CFrame = want
			n += 1
		end
	end
	if mode == "pads" or mode == "pads-undo" then C.waypoint(C.label .. " end pads (" .. mode .. ")") end
	return ("%s: %d end pads %s\n%s"):format(mode, n, if mode == "pads-dry" then "(nothing changed)" elseif mode == "pads" then "tilted to their last piece (the climbing ones)" else "put back level",
		table.concat(lines, "\n"))
end
-- the part filters: the region's own decks; every road; the terrain
local roadsOnly = RaycastParams.new()
roadsOnly.FilterType = Enum.RaycastFilterType.Include
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { T }
terrainOnly.IgnoreWater = true
-- a tree's part (its Trunk or Foliage: the Model has a Trunk) or a lamp's (10_clear.lua moves those out of a bed)
local function treeOrLamp(p: Instance): boolean
	local m = p.Parent
	return p.Name == "Trunk" or (m ~= nil and m:IsA("Model") and (m:FindFirstChild("Trunk") ~= nil or m.Name == "StreetLamp" or m.Name == "HighwayLamp"))
end
local function ownerOf(p: Instance): string
	local m: Instance = p
	while m.Parent and m.Parent ~= map and m.Parent ~= workspace do
		m = m.Parent
		if m.Parent and m.Parent.Parent == map then break end
	end
	return m:GetFullName()
end

if mode == "dry" then
	-- the ground under each line
	for _, ch in W.Chains do
		local worstCut, worstFill, atC, atF, none = 0, 0, nil, nil, 0
		for _, p in dense(ch) do
			local g = C.groundY(p.X, p.Z)
			if not g then
				none += 1
			else
				local over = g - (p.Y + W.SURF)
				if over > worstCut then worstCut, atC = over, p end
				if -over > worstFill then worstFill, atF = -over, p end
			end
		end
		say("%s: the ground over its plain level by up to %.1f%s, under it by up to %.1f%s%s", ch.name, worstCut, if atC then " at " .. place(atC) else "",
			worstFill, if atF then " at " .. place(atF) else "", if none > 0 then (", %d samples with no terrain"):format(none) else "")
	end
	-- what stands in each road's way (the deck + 8 each side, from 4 under the ground to 14 over the deck)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = { ownRoot or Instance.new("Folder") }
	local trees, lamps, others = 0, 0, {}
	local seen = {}
	for _, st in pieces do
		local a, b = V3(st.ax, st.ay, st.az), V3(st.bx, st.by, st.bz)
		local len = (flat(b) - flat(a)).Magnitude
		if len < 1 then continue end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, mid + (b - a))
		for _, p in workspace:GetPartBoundsInBox(cf + V3(0, 5, 0), V3(2 * HALF + 16, 22, len + 2), op) do
			if seen[p] then continue end
			seen[p] = true
			local m = p.Parent
			if p.Name == "Trunk" then
				trees += 1
			elseif m and m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp") then
				if p.Name == "Pole" then lamps += 1 end
			elseif not treeOrLamp(p) and not p:IsDescendantOf(map.Roads) then
				local key = ownerOf(p)
				others[key] = (others[key] or 0) + 1
			end
		end
		task.wait()
	end
	say("in the roads' way: %d trees and %d lamps (10_clear.lua moves them), and:", trees, lamps)
	for key, n in others do say("  %s: %d parts", key, n) end
	-- each join to a highway: the ramps' corridor (exit + reach before the node, merge + reach after it, on the road's side,
	-- from the highway's edge out to 50) and what stands there that is not a road, a tree or a lamp
	for _, s in W.Slips do
		local J = RN.Nodes[s.node]
		local ch
		for _, c in W.Chains do
			if c.name == s.road then ch = c end
		end
		if not J or not ch then
			say("join %s / %s: the node is not in the road data", s.node, s.road)
			continue
		end
		local other = if ch.nodes[1] == s.node then ch.pts[2] else ch.pts[#ch.pts - 1]
		local outward = flat(other - J).Unit
		local along = V3(-outward.Z, 0, outward.X)
		local list = {}
		local lop = OverlapParams.new()
		lop.FilterType = Enum.RaycastFilterType.Exclude
		lop.FilterDescendantsInstances = { map.Roads }
		local L = s.exit + s.merge + 2 * s.reach
		local c = J + outward * (33 + 25) + V3(0, 8, 0)
		for _, p in workspace:GetPartBoundsInBox(CFrame.fromMatrix(c, along, Vector3.yAxis), V3(L + 40, 26, 50), lop) do
			if treeOrLamp(p) then continue end
			local key = ownerOf(p)
			list[key] = (list[key] or 0) + 1
		end
		local names = {}
		for key, n in list do table.insert(names, ("%s (%d)"):format(key, n)) end
		table.sort(names)
		say("join %s / %s at %s: %s", s.node, s.road, place(J), if #names == 0 then "clear" else "IN THE WAY: " .. table.concat(names, ", "))
	end
	return "DRY RUN (nothing written)\n" .. table.concat(out, "\n")
end

assert(mode == "check", "mode: dry | heights | grade-dry | grade | grade-undo | pads-dry | pads | pads-undo | check")
assert(ownRoot, "Map.Roads." .. C.rootName .. " is not laid (40_roads.lua \"apply\")")
roadsOnly.FilterDescendantsInstances = { ownRoot }
local fails = {}
local function bad(fmt: string, ...)
	table.insert(fails, string.format(fmt, ...))
end
-- decks on their node lines; no terrain at or over them
local samples, terrainHits = 0, 0
for _, ch in W.Chains do
	local n = #ch.pts
	local arc = { 0 }
	for i = 2, n do arc[i] = arc[i - 1] + (flat(ch.pts[i]) - flat(ch.pts[i - 1])).Magnitude end
	local lo, hi = ch.trim0 or 0, arc[n] - (ch.trim1 or 0)
	-- (a piece between two square sections is one box: its top IS the node line, so 0.05 is the tolerance there; a piece
	-- with a mitred end is laid as two triangles of four wedges, and where it climbs while it bends the two triangles fold
	-- along their diagonal: a crease up to ~0.2 off the straight line between the nodes, no step (QuarryLoop's bend at
	-- (-1263, -3217) read 0.08 after the build), so 0.2 there)
	local dirs = {}
	for i = 1, n - 1 do dirs[i] = (flat(ch.pts[i + 1]) - flat(ch.pts[i])).Unit end
	local function mitred(i: number): boolean
		local function turn(a: Vector3, b: Vector3): boolean return math.abs(a.X * b.Z - a.Z * b.X) > 1e-4 or a:Dot(b) < 0 end
		return (i > 1 and turn(dirs[i - 1], dirs[i])) or (i < n - 1 and turn(dirs[i], dirs[i + 1]))
	end
	local worst, at, worstTol = 0, nil, 0.05
	for i = 1, n - 1 do
		local a, b = ch.pts[i], ch.pts[i + 1]
		local len = arc[i + 1] - arc[i]
		local u = (flat(b) - flat(a)).Unit
		local r = V3(-u.Z, 0, u.X)
		local tol = if mitred(i) then 0.2 else 0.05
		for s = 4, len - 4, 8 do
			if arc[i] + s < lo + 2 or arc[i] + s > hi - 2 then continue end
			local p = a:Lerp(b, s / len)
			local top = p.Y + W.TOP
			samples += 1
			local hit = workspace:Raycast(V3(p.X, top + 10, p.Z), V3(0, -20, 0), roadsOnly)
			local off = if hit then math.abs(hit.Position.Y - top) else math.huge
			if off - tol > worst - worstTol then worst, at, worstTol = off, p, tol end
			for _, side in { 0, HALF - 1, -(HALF - 1) } do
				local q = p + r * side
				local t = workspace:Raycast(V3(q.X, top + 30, q.Z), V3(0, -60, 0), terrainOnly)
				if t and t.Position.Y >= top - 0.05 then
					terrainHits += 1
					if terrainHits <= 20 then bad("terrain at or over %s's deck at %s (%.2f over its top)", ch.name, place(q), t.Position.Y - top) end
				end
			end
		end
		if i % 8 == 0 then task.wait() end
	end
	if worst > worstTol then bad("%s: its deck %.2f off its node line at %s (%.2f allowed there)", ch.name, worst, if at then place(at) else "?", worstTol) end
end
-- the joins level
local function topAt(params: RaycastParams, p: Vector3): number?
	local hit = workspace:Raycast(V3(p.X, p.Y + 10, p.Z), V3(0, -20, 0), params)
	return if hit then hit.Position.Y else nil
end
local others = RaycastParams.new()
others.FilterType = Enum.RaycastFilterType.Exclude
others.FilterDescendantsInstances = { ownRoot, T }
local joins = 0
for _, r in W.Roads do
	local ch = r.chain
	local n = #ch.pts
	for k, j in { r.start, r.finish } do
		if j[1] == "end" then continue end
		local J, nxt = if k == 1 then ch.pts[1] else ch.pts[n], if k == 1 then ch.pts[2] else ch.pts[n - 1]
		local u = flat(nxt - J).Unit
		local edge = if j[1] == "slip" then 33 elseif j[1] == "tee" then HALF else 0
		local mineP, theirP = J + u * (edge + 1.5), J + u * (edge - 1.5)
		-- (a T's through road is this region's own: its deck is among the region's roads)
		local a, b = topAt(roadsOnly, mineP + V3(0, W.TOP, 0)), topAt(if j[1] == "tee" then roadsOnly else others, theirP + V3(0, W.TOP, 0))
		joins += 1
		if not a or not b then
			bad("%s: no surface found at its %s join %s (%s / %s)", r.name, j[1], place(J), tostring(a), tostring(b))
		else
			local d = b - a
			-- (a slip join at a road's start lies 0.05 under the highway at the node, rising: 0.03 .. 0.05 at the edge; at
			-- its end the deck abuts the highway's edge at its own level)
			local okay = if j[1] == "slip" then (d >= -0.01 and d <= 0.07) else math.abs(d) <= 0.05
			if not okay then bad("%s: its %s join at %s: the joined surface %.3f over its deck", r.name, j[1], place(J), d) end
		end
	end
end
-- nothing in a lane: a car's box over each lane every 8 studs (every part but the roads': props, buildings, anything)
local lane = OverlapParams.new()
lane.FilterType = Enum.RaycastFilterType.Exclude
lane.FilterDescendantsInstances = { map.Roads }
local boxes, blocked = 0, 0
for _, ch in W.Chains do
	local n = #ch.pts
	for i = 1, n - 1 do
		local a, b = ch.pts[i], ch.pts[i + 1]
		local len = (flat(b) - flat(a)).Magnitude
		for s = 8, len - 8, 8 do
			local p = a:Lerp(b, s / len)
			local u = (b - a).Unit
			for _, side in { 7, -7 } do
				local r = flat(b - a).Unit:Cross(Vector3.yAxis)
				local c = p + r * side + V3(0, W.TOP + 2.5 + 0.2, 0)
				boxes += 1
				local hits = workspace:GetPartBoundsInBox(CFrame.lookAt(c, c + u), V3(8, 5, 16), lane)
				for _, h in hits do
					-- (the boost pads lie on the deck in the lanes by design)
					if h.Name == "BoostPad" or h:HasTag("RaceBoost") then continue end
					if h:IsA("BasePart") and (h.CanCollide or h:HasTag("Breakable")) and h.Transparency < 1 then
						blocked += 1
						if blocked <= 20 then bad("%s: %s in a lane at %s", ch.name, h:GetFullName(), place(c)) end
						break
					end
				end
			end
		end
		if i % 8 == 0 then task.wait() end
	end
end
say("CHECK: %d deck samples (terrain at or over a deck: %d), %d joins, %d lane boxes (blocked %d); %d problems", samples, terrainHits, joins, boxes, blocked, #fails)
for _, f in fails do say("  %s", f) end
return table.concat(out, "\n")
