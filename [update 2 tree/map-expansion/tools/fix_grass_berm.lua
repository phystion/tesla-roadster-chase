-- map-expansion/tools/fix_grass_berm.lua (the planning session's fix, 2026-11-21). The user, driving: "the intersection
-- im at right now between cost bridge and coast highway the ground sticks out and it shouldnt".
-- Cause, measured: the grass fill of that morning beside the narrowed highways ("AFTER THE SHOULDERS" in NOTES.md: 452
-- strips, 34 .. 50 off each line) stands as a berm 1.8 over the road's node height, about 2 over the ground beside it
-- and 1.4 over the road's surface, 16 wide, along both sides of the Midway, the Bayline east of its tunnel and the Coast
-- Bridge's first piece; at the Coast fork it runs across the old Coast highway's own deck.
-- This lowers it, never raises anything: per 4-stud column in the band BAND0 .. BAND1 off the line of those roads, where
-- grass stands LOW .. HIGH over the road's node height, the ground's top becomes a straight bank from the plain's level
-- beside the barrier (the road's node height - 0.2 at INNER off the line) to the ground just outside the band (read
-- before anything is written, never above what stands there); under any road surface in the band (the Coast's bend at
-- the fork) it becomes the game's bed, 1.8 under that surface, bare Ground.
--   mode "dry" (columns it would lower per road, the highest; writes nothing) | "apply" (in the background:
--   _G.MX_Berm; each edge's voxels first kept as a TerrainRegion in ServerStorage.MXRemoved.BermFix) | "undo"
--   local run = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/tools/fix_grass_berm.lua", true))()
--   return run("dry")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local T = workspace.Terrain
local MAT = Enum.Material
local ROADS = { Midway = true, Bayline = true, CoastBridgeStub0 = true }
local BAND0, BAND1, INNER, OUTER = 28, 56, 34, 52 -- the band looked at; the bank runs from INNER to OUTER off the line
local LOW, HIGH = 0.3, 2.4 -- a berm column: grass this far over the road's node height
local STORE = "BermFix"

return function(mode: string): string
	assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
	assert(not game:GetService("RunService"):IsRunning(), "refused: this is not the edit DataModel")
	local removed = ServerStorage:FindFirstChild("MXRemoved")
	assert(removed, "ServerStorage.MXRemoved is missing")
	if mode == "undo" then
		local held = removed:FindFirstChild(STORE)
		local list = if held then held:GetChildren() else {}
		table.sort(list, function(a, b) return a:GetAttribute("Order") > b:GetAttribute("Order") end)
		ChangeHistoryService:SetWaypoint("Before MX grass berm fix (undo)")
		for _, tr in list do
			local c = tr:GetAttribute("Corner")
			T:PasteRegion(tr, Vector3int16.new(c.X, c.Y, c.Z), true)
			tr:Destroy()
		end
		ChangeHistoryService:SetWaypoint("MX grass berm fix (undo)")
		return ("undo: %d stretches pasted back"):format(#list)
	end
	local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
	local function pos(name: string): Vector3
		local n = RN.Nodes[name]
		return if typeof(n) == "Vector3" then n else (n.pos or n.p)
	end
	local terr = RaycastParams.new()
	terr.FilterType = Enum.RaycastFilterType.Include
	terr.FilterDescendantsInstances = { T }
	terr.IgnoreWater = true
	local roads = RaycastParams.new()
	roads.FilterType = Enum.RaycastFilterType.Include
	roads.FilterDescendantsInstances = { workspace.Map.Roads }
	local function topAt(x: number, z: number, y: number): number?
		local r = workspace:Raycast(Vector3.new(x, y + 30, z), Vector3.new(0, -60, 0), terr)
		return if r then r.Position.Y else nil
	end
	-- the plan: per edge, the columns to lower and the top each gets (all read before anything is written)
	local plan, perRoad = {}, {}
	for _, e in RN.Edges do
		local name = tostring(e.road)
		if ROADS[name] then
			local a, b = pos(e.a), pos(e.b)
			local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local len = d.Magnitude
			if len > 1 then
				local u = d / len
				local r = Vector3.new(-u.Z, 0, u.X)
				local x0, x1 = math.floor((math.min(a.X, b.X) - BAND1) / 4) * 4, math.ceil((math.max(a.X, b.X) + BAND1) / 4) * 4
				local z0, z1 = math.floor((math.min(a.Z, b.Z) - BAND1) / 4) * 4, math.ceil((math.max(a.Z, b.Z) + BAND1) / 4) * 4
				local cols = {}
				for x = x0, x1 - 4, 4 do
					for z = z0, z1 - 4, 4 do
						local c = Vector3.new(x + 2, 0, z + 2)
						local s = (c - Vector3.new(a.X, 0, a.Z)):Dot(u)
						local w = (c - Vector3.new(a.X, 0, a.Z)):Dot(r)
						if s >= 0 and s < len and math.abs(w) >= BAND0 and math.abs(w) <= BAND1 then
							local roadY = a.Y + (b.Y - a.Y) * s / len
							local top = topAt(c.X, c.Z, roadY)
							if top and top - roadY >= LOW and top - roadY <= HIGH then
								-- the ground just outside the band on this side, at this place along the road
								local o = Vector3.new(a.X, 0, a.Z) + u * s + r * (math.sign(w) * (BAND1 + 4))
								local outer = math.min(topAt(o.X, o.Z, roadY) or (roadY - 0.2), top)
								local inner = roadY - 0.2
								local want = inner + (outer - inner) * math.clamp((math.abs(w) - INNER) / (OUTER - INNER), 0, 1)
								-- under a road surface here (another road's deck across the band): the game's bed under it
								local deck = workspace:Raycast(Vector3.new(c.X, roadY + 14, c.Z), Vector3.new(0, -22, 0), roads)
								local bed = if deck then deck.Position.Y - 1.8 else nil
								if bed and bed < want then want = bed end
								if want < top - 0.05 then
									table.insert(cols, { x = x, z = z, want = want, bed = bed ~= nil and want == bed, over = top - roadY })
								end
							end
						end
					end
				end
				if #cols > 0 then
					local y0 = math.floor((math.min(a.Y, b.Y) - 8) / 4) * 4
					local y1 = math.ceil((math.max(a.Y, b.Y) + 8) / 4) * 4
					table.insert(plan, { name = name, x0 = x0, x1 = x1, z0 = z0, z1 = z1, y0 = y0, y1 = y1, cols = cols })
					local p = perRoad[name] or { cols = 0, worst = 0, beds = 0 }
					p.cols += #cols
					for _, c in cols do
						p.worst = math.max(p.worst, c.over)
						if c.bed then p.beds += 1 end
					end
					perRoad[name] = p
				end
			end
		end
	end
	local lines = {}
	for name, p in perRoad do
		table.insert(lines, ("%s: %d columns to lower (%d of them under another road's surface), the highest %.1f over the road's node height"):format(name, p.cols, p.beds, p.worst))
	end
	table.sort(lines)
	if mode == "dry" then
		return ("DRY RUN (nothing written): %d stretches\n"):format(#plan) .. table.concat(lines, "\n")
	end
	local state = { done = 0, total = #plan, lowered = 0, finished = false, err = nil, report = nil }
	_G.MX_Berm = state
	local held = removed:FindFirstChild(STORE)
	if not held then
		held = Instance.new("Folder")
		held.Name = STORE
		held.Parent = removed
	end
	ChangeHistoryService:SetWaypoint("Before MX grass berm fix")
	task.spawn(function()
		local ok, err = pcall(function()
			local order = #held:GetChildren()
			for n, st in plan do
				local region = Region3.new(Vector3.new(st.x0, st.y0, st.z0), Vector3.new(st.x1, st.y1, st.z1))
				local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(st.x0 // 4, st.y0 // 4, st.z0 // 4), Vector3int16.new(st.x1 // 4 - 1, st.y1 // 4 - 1, st.z1 // 4 - 1)))
				order += 1
				copy.Name = ("%s_%03d"):format(st.name, n)
				copy:SetAttribute("Corner", Vector3.new(st.x0 // 4, st.y0 // 4, st.z0 // 4))
				copy:SetAttribute("Order", order)
				copy.Parent = held
				local mats, occ = T:ReadVoxels(region, 4)
				for _, c in st.cols do
					local ix, iz = (c.x - st.x0) // 4 + 1, (c.z - st.z0) // 4 + 1
					for iy = 1, mats.Size.Y do
						-- (smooth terrain's surface in a column stands at the top cell's CENTRE + 4 x its occupancy: City 2's tile
						-- writer's rule. The first run of this file measured from the cell's foot, wrote 0.95 where 0.95 already
						-- stood and so changed next to nothing: found by reading the columns back.)
						local want = math.clamp((c.want - (st.y0 + (iy - 1) * 4 + 2)) / 4, 0, 1)
						if occ[ix][iy][iz] > want then
							occ[ix][iy][iz] = want
							if want <= 0 then
								mats[ix][iy][iz] = MAT.Air
							elseif c.bed then
								mats[ix][iy][iz] = MAT.Ground
							end
						end
					end
					state.lowered += 1
				end
				T:WriteVoxels(region, 4, mats, occ)
				state.done = n
				task.wait()
			end
		end)
		state.err = if ok then nil else tostring(err)
		state.report = ("grass berm: %d of %d stretches, %d columns lowered\n"):format(state.done, #plan, state.lowered) .. table.concat(lines, "\n")
		state.finished = true
		ChangeHistoryService:SetWaypoint("MX grass berm fix")
	end)
	return ("started: %d stretches; poll _G.MX_Berm\n"):format(#plan) .. table.concat(lines, "\n")
end
