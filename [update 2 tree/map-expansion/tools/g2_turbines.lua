-- map-expansion/tools/g2_turbines.lua (the coordinator, 2026-11-23): A VISIBLE WIND TURBINE AT EACH UPDRAFT. The user asked
-- for a "wind turbine blowing you up"; contract G2's updrafts (77_activities.lua) put the fan in a pit under a grille, so a
-- driver saw only a pad on the ground. This stands the game's own windmill (ServerStorage.MXKit.Windmill: 6 parts, 106 x
-- 149 x 19, its Rotor tagged MXSpin for Controllers/SpinController) beside each updraft's pit, facing the column, on the
-- side away from the glide to the landing deck, on ground (never on a deck or paving).
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/tools/g2_turbines.lua", true))()
-- Edit mode, under build\PORT_LOCK.txt. Again = the same (it removes its own first). It lays Map.MXLand.Activities.<id>.
-- Turbine (a Folder with the windmill Model "Turbine"): the place's own folder, so 77_activities.lua "undo" takes it and an
-- "apply" of that place drops it: RUN THIS AGAIN after any 77_activities.lua "apply" of an updraft.
local CH = game:GetService("ChangeHistoryService")
local SS = game:GetService("ServerStorage")
local A = workspace.Map.MXLand.Activities
local proto = SS.MXKit.Windmill
local IDS = { "UP_DUSTDEVIL", "UP_WINDFALL", "UP_GULLLIFT", "UP_SNOWSPOUT", "UP_WATERSPOUT" }
local OFF = 78 -- studs from the pit's middle to the turbine's foot (the pit is 52 across, the rotor 106)
local rpT = RaycastParams.new()
rpT.FilterType = Enum.RaycastFilterType.Include
rpT.FilterDescendantsInstances = { workspace.Terrain }
rpT.IgnoreWater = false
local out = {}
CH:SetWaypoint("Before updraft turbines (coordinator)")
for _, id in IDS do
	local f = A:FindFirstChild(id)
	if not f then
		table.insert(out, id .. ": not built")
		continue
	end
	local old = f:FindFirstChild("Turbine")
	if old then
		old:Destroy()
	end
	local pit: BasePart?, land: BasePart? = nil, nil
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name == "PitFloor" then
				pit = d
			elseif d.Name == "LandDeck" then
				land = d
			end
		end
	end
	if not pit then
		table.insert(out, id .. ": no pit found")
		continue
	end
	local c = Vector3.new(pit.Position.X, 0, pit.Position.Z)
	local glide = if land then Vector3.new(land.Position.X - c.X, 0, land.Position.Z - c.Z) else Vector3.new(1, 0, 0)
	glide = if glide.Magnitude > 1 then glide.Unit else Vector3.new(1, 0, 0)
	local side = Vector3.new(-glide.Z, 0, glide.X)
	-- candidates: either side, a little behind the pit (against the glide), then straight behind
	local best, bestWhy = nil, ""
	for _, cand in { side * OFF - glide * 20, -side * OFF - glide * 20, -glide * OFF, side * (OFF + 30) - glide * 30, -side * (OFF + 30) - glide * 30 } do
		local p = c + cand
		local r = workspace:Raycast(Vector3.new(p.X, 400, p.Z), Vector3.new(0, -900, 0), rpT)
		if r and r.Material ~= Enum.Material.Water then
			-- nothing built within the foot's box (a road deck, paving, a prop, a building)
			-- (2026-11-23: the box now reaches 4 under the ground and is 34 square: the first one began 1 over it and missed a
			-- road deck lying flush with the ground: SNOW SPOUT's turbine stood with its base on PassRoad's edge)
			local hits = workspace:GetPartBoundsInBox(CFrame.new(p.X, r.Position.Y + 9, p.Z), Vector3.new(34, 26, 34))
			local clear = true
			for _, h in hits do
				if h.CanCollide or h.Name == "Deck" then
					clear = false
					break
				end
			end
			if clear then
				best = Vector3.new(p.X, r.Position.Y, p.Z)
				break
			else
				bestWhy = "a spot was built on"
			end
		else
			bestWhy = "a spot was water or had no ground"
		end
	end
	if not best then
		table.insert(out, id .. ": no free spot (" .. bestWhy .. ")")
		continue
	end
	local m = proto:Clone()
	m.Name = "Turbine"
	local _, size = m:GetBoundingBox()
	-- its foot on the ground (0.4 in), its rotor's face (the model's thin Z axis) turned to the column
	local look = Vector3.new(c.X, best.Y, c.Z)
	local cf = CFrame.lookAt(Vector3.new(best.X, best.Y + size.Y / 2 - 0.4, best.Z), Vector3.new(look.X, best.Y + size.Y / 2 - 0.4, look.Z))
	local bb = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() * bb:ToObjectSpace(cf))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
		end
	end
	-- its rotor spins as the scenery windmills' do (tag MXSpin on the Rotor model, attribute SpinSpeed: theirs is 1; a
	-- working fan turns faster). The prototype in ServerStorage carries neither.
	local rotor = m:FindFirstChild("Rotor")
	if rotor then
		rotor:SetAttribute("SpinSpeed", 2.5)
		-- ACTIVITIES 2 2026-11-23 (contract G2b): it spins up while a car is over the fan (Controllers/SpinController:
		-- SpinAt = the fan's middle, SpinNear = studs, flat, from there; SpinFast = radians a second meanwhile)
		rotor:SetAttribute("SpinAt", Vector3.new(c.X, pit.Position.Y + 11, c.Z))
		rotor:SetAttribute("SpinNear", 34)
		rotor:SetAttribute("SpinFast", 7)
		game:GetService("CollectionService"):AddTag(rotor, "MXSpin")
	end
	local folder = Instance.new("Folder")
	folder.Name = "Turbine"
	folder:SetAttribute("By", "coordinator 2026-11-23: a turbine the driver can see (tools/g2_turbines.lua)")
	m.Parent = folder
	folder.Parent = f
	table.insert(out, ("%s: a turbine at (%d, %d, %d), %d from the pit"):format(id, best.X, best.Y, best.Z, (Vector3.new(best.X, 0, best.Z) - c).Magnitude))
end
CH:SetWaypoint("Updraft turbines (coordinator)")
return table.concat(out, "\n")
