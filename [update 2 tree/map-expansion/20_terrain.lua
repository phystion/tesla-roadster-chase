-- map-expansion/20_terrain.lua: the region's land and sea (W.Slabs, W.sdf, W.height) by City 2's tile writer
-- (city2/20_terrain.lua) in its new-terrain mode (W.TerrainRecord): the tiles written are recorded in
-- ServerStorage.MXRemoved.<W.TerrainRecord> and "undo" clears exactly those. A tile that holds terrain today is kept as
-- it is (south), or merged with it (the mainland: W.MergeHeld, its old voxels kept for "undo").
--   mode "count" (tiles by kind, how many hold terrain today, the heights' cost; writes nothing) | "apply" (in the
--   background: _G.MX_Terrain) | "undo" (the recorded tiles back as they were, in the background)
-- The mainland's (W.Seam, W.Reshape, W.Records.cuts) also:
--   "apply" first reads the old terrain's top every 16 studs along each edge where the new land meets it (W.Seam), so
--           its height can carry a backdrop mountain cut by the old edge on as a hill (the layout's rule 6, W.setSeam);
--   "reshape" Halo City's old ground (W.Reshape.tiles: City 2's tiles within 520 of its old beltway, east of x 6,400)
--           written again with this layout's height, at least up to W.Reshape.clearTo so the terraced hill goes; run
--           after the city has moved. No record: its undo is City 2's own terrain builder on City 2's layout.
--   "cut-dry" | "cut" | "cut-undo" THE CUTTINGS: where a deck of this layout crosses terrain that stands today (W.Old),
--           the terrain over the deck is cleared to 40 over it across the deck + 14 each side, the side walls sloping
--           out 1 : 1 above 12, and the bed under the deck (every one of the mainland's is on the ground) written as the
--           layout's rule 3 does (bare ground 1.2 under the plain's level; beside it the ground cut down to the plain's
--           level, never raised). Each stretch that changes is first kept with
--           Terrain:CopyRegion as a TerrainRegion in ServerStorage.MXRemoved.<W.Records.cuts> (named chain_index,
--           attributes Corner = where it pastes, Order), and "cut-undo" pastes them back newest first. "cut-dry" gives
--           per stretch its length and what it would clear and fill; "cut" runs in the background: _G.MX_Cut.
local C, mode = ...
local W = C.world()
local V3 = Vector3.new
if mode == "count" or mode == "apply" or mode == "undo" then
	if mode == "apply" and W.Seam then
		local lines = {}
		for _, s in W.Seam do
			local along = (s.b - s.a).Unit
			local samples = {}
			for k = 0, math.floor((s.b - s.a).Magnitude / 16) do
				local p = s.a + along * (16 * k)
				-- the old ground's top 2 studs inside the old edge (nil: none there, the plain's level)
				local q = p + s.inward * 2
				table.insert(samples, { p = p, h = C.groundY(q.X, q.Z) or W.SURF })
			end
			table.insert(lines, samples)
		end
		W.setSeam(lines)
	end
	return C.city2("20_terrain.lua", mode)
elseif mode == "reshape" then
	assert(W.Reshape, C.label .. ": no old ground to reshape")
	W.Slabs, W.TerrainRecord, W.MergeHeld, W.ClearTo = W.Reshape.tiles, nil, nil, W.Reshape.clearTo
	return C.city2("20_terrain.lua", mode)
end
assert(mode == "cut-dry" or mode == "cut" or mode == "cut-undo", "mode: count | apply | undo | reshape | cut-dry | cut | cut-undo")
assert(W.Records.cuts and W.Old, C.label .. ": no cuttings in this region")
local T = workspace.Terrain
local MAT = Enum.Material
local SIDE, HIGH, WALL = 14, 40, 12 -- the contract's: across the deck + 14 each side, to 40 over it, walls 1 : 1 above 12
local held = C.removed(W.Records.cuts)

if mode == "cut-undo" then
	local list = held:GetChildren()
	table.sort(list, function(a, b) return a:GetAttribute("Order") > b:GetAttribute("Order") end)
	C.waypoint("Before " .. C.label .. " cuttings (undo)")
	for _, tr in list do
		local c = tr:GetAttribute("Corner")
		T:PasteRegion(tr, Vector3int16.new(c.X, c.Y, c.Z), true)
		tr:Destroy()
	end
	C.waypoint(C.label .. " cuttings (undo)")
	return ("cuttings undone: %d stretches pasted back"):format(#list)
end

-- the stretches: every segment of every chain whose cutting may reach terrain that stands today
local function nearOld(a: Vector3, b: Vector3, reach: number): boolean
	for _, o in W.Old do
		local z1 = math.min(o.z1, W.OldShore)
		if math.max(a.X, b.X) + reach >= o.x0 and math.min(a.X, b.X) - reach <= o.x1 and math.max(a.Z, b.Z) + reach >= o.z0 and math.min(a.Z, b.Z) - reach <= z1 then
			return true
		end
	end
	return false
end
local stretches = {}
for _, ch in W.Chains do
	local reach = ch.width / 2 + SIDE + (HIGH - WALL)
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if nearOld(a, b, reach) then table.insert(stretches, { ch = ch, i = i - 1, a = a, b = b, reach = reach }) end
	end
end

-- one stretch: its voxels now and as the cutting wants them; the changes counted (studs^3)
local function shape(st: any): (any, any, any, number, number)
	local a, b, ch = st.a, st.b, st.ch
	local half = ch.width / 2
	local band = half + SIDE
	local lo = V3(math.min(a.X, b.X) - st.reach, math.min(a.Y, b.Y) - 6, math.min(a.Z, b.Z) - st.reach)
	local hi = V3(math.max(a.X, b.X) + st.reach, math.max(a.Y, b.Y) + HIGH + 4, math.max(a.Z, b.Z) + st.reach)
	local region = Region3.new(lo, hi):ExpandToGrid(4)
	local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local corner = region.CFrame.Position - region.Size / 2
	local dx, dz = b.X - a.X, b.Z - a.Z
	local l2 = dx * dx + dz * dz
	local cleared, filled = 0, 0
	local size = region.Size / 4 -- (cells)
	for ix = 1, size.X do
		local x = corner.X + 4 * ix - 2
		for iz = 1, size.Z do
			local z = corner.Z + 4 * iz - 2
			local u = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / l2, 0, 1)
			local d = math.sqrt((a.X + dx * u - x) ^ 2 + (a.Z + dz * u - z) ^ 2)
			if d <= band + HIGH - WALL then
				local deckY = a.Y + (b.Y - a.Y) * u
				-- (a deck on the ground: its bed, bare and 1.2 under the plain's level, and level ground beside it)
				local top = deckY + (if d <= half - 5 then W.SURF - 1.2 else W.SURF)
				for iy = 1, size.Y do
					local y = corner.Y + 4 * iy - 2
					local t = y - deckY
					local eo = v.SolidOccupancy[ix][iy][iz]
					local o, m = eo, v.SolidMaterial[ix][iy][iz]
					if d <= band and t <= HIGH + 2 then
						-- (City 2's tile writer's occupancy: the same ground it writes)
						local want = math.clamp((top - y) / 4, 0, 1)
						if d <= half - 5 then
							o = want
							if o > 0 then m = MAT.Ground end
						else
							-- beside the deck the ground is only cut down to its level, never raised: another road's deck
							-- may stand over it (the Ring's at RN_N), whose own bed lies lower
							o = math.min(eo, want)
						end
					elseif d > band and t >= WALL + (d - band) and t <= HIGH + 2 then
						o = 0
					end
					if o ~= eo then
						cleared += math.max(eo - o, 0) * 64
						filled += math.max(o - eo, 0) * 64
						v.SolidOccupancy[ix][iy][iz] = o
						v.SolidMaterial[ix][iy][iz] = if o > 0 then m else MAT.Air
						v.LiquidOccupancy[ix][iy][iz] = 0
					end
				end
			end
		end
	end
	return region, v, corner, cleared, filled
end

if mode == "cut-dry" then
	local out, total = {}, { 0, 0 }
	for _, st in stretches do
		local _, _, _, cleared, filled = shape(st)
		total[1] += cleared
		total[2] += filled
		if cleared + filled >= 64 then
			table.insert(out, ("%s_%02d: %.0f long, clears %.0f studs^3, fills %.0f"):format(st.ch.name, st.i, (st.b - st.a).Magnitude, cleared, filled))
		end
	end
	table.insert(out, 1, ("DRY RUN: %d stretches near today's terrain, %d would change; %.0f studs^3 cleared, %.0f filled"):format(#stretches, #out, total[1], total[2]))
	return table.concat(out, "\n")
end

assert(mode == "cut")
local state = { phase = mode, done = 0, total = #stretches, cut = 0, cleared = 0, filled = 0, finished = false, err = nil, report = nil }
_G.MX_Cut = state
C.waypoint("Before " .. C.label .. " cuttings")
task.spawn(function()
	local ok, err = pcall(function()
		local order = #held:GetChildren()
		for n, st in stretches do
			local region, v, corner, cleared, filled = shape(st)
			if cleared + filled >= 64 then
				-- its voxels before, kept first (the cells of exactly the region written)
				local c0 = V3(corner.X // 4, corner.Y // 4, corner.Z // 4)
				local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(c0.X, c0.Y, c0.Z),
					Vector3int16.new(c0.X + region.Size.X // 4 - 1, c0.Y + region.Size.Y // 4 - 1, c0.Z + region.Size.Z // 4 - 1)))
				order += 1
				copy.Name = ("%s_%02d"):format(st.ch.name, st.i)
				copy:SetAttribute("Corner", c0)
				copy:SetAttribute("Order", order)
				copy.Parent = held
				T:WriteVoxelChannels(region, 4, { SolidMaterial = v.SolidMaterial, SolidOccupancy = v.SolidOccupancy, LiquidOccupancy = v.LiquidOccupancy })
				state.cut += 1
				state.cleared += cleared
				state.filled += filled
			end
			state.done = n
			task.wait()
		end
	end)
	state.err = if ok then nil else tostring(err)
	state.report = ("cuttings: %d of %d stretches looked at, %d cut; %.0f studs^3 cleared, %.0f filled"):format(state.done, #stretches, state.cut, state.cleared, state.filled)
	state.finished = true
	C.waypoint(C.label .. " cuttings")
end)
return ("cuttings started: %d stretches near today's terrain; poll _G.MX_Cut"):format(#stretches)
