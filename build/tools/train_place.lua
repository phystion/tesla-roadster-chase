-- train_place.lua: the place-side changes for the train (edit mode, the main place, under build\PORT_LOCK.txt).
--   local run = loadstring(source)()
--   run({ mode = "dry" })     what would change
--   run({ mode = "apply", model = <the Model from train_model.lua> })
--   run({ mode = "arms" })    take the six GateArm props out of Map.Escapes.RailCrossings (TrainController draws its own)
--   run({ mode = "undo" })    everything back (model out, plants back, added rails out, arms back)
-- What it does (each step is skipped when already done, so a second run changes nothing):
--   1. ReplicatedStorage.RoadsterAssets.FreightTrain = the stored model (replaced if there).
--   2. Four plants of Map.Downtown.Greenery that stand on / over the track are moved clear of it (their old pivots kept
--      in attribute TrainMovedFrom; a Breakable tree's Base attribute moves with it).
--   3. The two steel rails are 2,048 long (Roblox's part limit) on a 2,450 bed: four more rail pieces fill both ends
--      (attribute TrainRailFill = true).
--   4. (mode "arms") the six GateArm parts go to ServerStorage.TrainRemoved.GateArms.
local CHS = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local TRACK_X = -560
local Z0, Z1 = -1500, 950
local CLEAR = 16 -- studs from the track's centre a tree's trunk must keep (train half width 5.25 + the widest crown 8.2 + 2.5)
local PLANTS = { -- which way each goes: the nearest free ground
	{ near = Vector3.new(-546, 0, 259), to = Vector3.new(-538, -0.1875, 259.35) },
	{ near = Vector3.new(-558.5, 0, -139), to = Vector3.new(-584, -0.19, -139.0) },
	{ near = Vector3.new(-555.9, 0, 7.2), to = Vector3.new(-584, -0.19, 7.2) },
	{ near = Vector3.new(-559.6, 0, -211.5), to = Vector3.new(-584, -0.07, -211.5) },
}

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local out = {}
	local function note(s)
		table.insert(out, s)
	end
	local greenery = workspace.Map.Downtown.Greenery
	local rail = workspace.Map.Roads.Rail
	local assets = ReplicatedStorage:FindFirstChild("RoadsterAssets")
	assert(assets, "no ReplicatedStorage.RoadsterAssets")

	local function plantAt(p)
		for _, m in greenery:GetChildren() do
			if m:IsA("Model") then
				local from = m:GetAttribute("TrainMovedFrom")
				local pos = if typeof(from) == "Vector3" then from else m:GetPivot().Position
				if math.abs(pos.X - p.near.X) < 2 and math.abs(pos.Z - p.near.Z) < 2 then
					return m
				end
			end
		end
		return nil
	end
	local function rails()
		local list = {}
		for _, d in rail:GetChildren() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Metal and d.Size.X < 1 and d.Size.Z > 100 then
				table.insert(list, d)
			end
		end
		return list
	end

	if mode == "undo" then
		CHS:SetWaypoint("Before train place undo")
		local m = assets:FindFirstChild("FreightTrain")
		if m then
			m:Destroy()
			note("model removed")
		end
		for _, g in greenery:GetChildren() do
			local from = g:GetAttribute("TrainMovedFrom")
			if typeof(from) == "Vector3" and g:IsA("Model") then
				g:PivotTo(g:GetPivot().Rotation + from)
				if typeof(g:GetAttribute("Base")) == "Vector3" then
					g:SetAttribute("Base", from)
				end
				g:SetAttribute("TrainMovedFrom", nil)
				note("plant back at " .. tostring(from))
			end
		end
		for _, d in rail:GetChildren() do
			if d:GetAttribute("TrainRailFill") then
				d:Destroy()
				note("rail fill removed")
			end
		end
		local store = ServerStorage:FindFirstChild("TrainRemoved")
		local arms = store and store:FindFirstChild("GateArms")
		if arms then
			for _, a in arms:GetChildren() do
				if a:GetAttribute("TrainWasBreakable") then
					CollectionService:AddTag(a, "Breakable")
					a:SetAttribute("TrainWasBreakable", nil)
				end
				a.Parent = workspace.Map.Escapes.RailCrossings
				note("gate arm back")
			end
			store:Destroy()
		end
		CHS:SetWaypoint("Train place undone")
		return table.concat(out, "\n")
	end

	if mode == "arms" then
		local rc = workspace.Map.Escapes.RailCrossings
		local list = {}
		for _, d in rc:GetChildren() do
			if d.Name == "GateArm" then
				table.insert(list, d)
			end
		end
		note(#list .. " GateArm parts in RailCrossings")
		if opts.dry or #list == 0 then
			return table.concat(out, "\n")
		end
		CHS:SetWaypoint("Before train: gate arm props out of RailCrossings")
		local store = ServerStorage:FindFirstChild("TrainRemoved") or Instance.new("Folder")
		store.Name = "TrainRemoved"
		store.Parent = ServerStorage
		local f = store:FindFirstChild("GateArms") or Instance.new("Folder")
		f.Name = "GateArms"
		f.Parent = store
		for _, d in list do
			-- (a stored prop keeps no Breakable tag: PropService and others take every tagged instance, in the world or not)
			if CollectionService:HasTag(d, "Breakable") then
				CollectionService:RemoveTag(d, "Breakable")
				d:SetAttribute("TrainWasBreakable", true)
			end
			d.Parent = f
		end
		CHS:SetWaypoint("Train: gate arm props out of RailCrossings (TrainController draws its own)")
		note("moved to ServerStorage.TrainRemoved.GateArms: " .. #f:GetChildren())
		return table.concat(out, "\n")
	end

	local apply = mode == "apply"
	if apply then
		CHS:SetWaypoint("Before train: stored model, plants off the track, rails to both ends")
	end
	-- 1. the model
	local old = assets:FindFirstChild("FreightTrain")
	if apply then
		assert(opts.model and opts.model:IsA("Model"), "apply needs opts.model")
		if old then
			old:Destroy()
		end
		local m = opts.model:Clone()
		m.Name = "FreightTrain"
		m.Parent = assets
		note(("model stored: %d instances, Length %.2f"):format(#m:GetDescendants(), m:GetAttribute("Length")))
	else
		note("model: " .. (if old then "already stored (would be replaced)" else "not stored yet"))
	end
	-- 2. the plants
	for i, p in PLANTS do
		local m = plantAt(p)
		if not m then
			note(("plant %d: none found near %s"):format(i, tostring(p.near)))
			continue
		end
		local pivot = m:GetPivot()
		local done = typeof(m:GetAttribute("TrainMovedFrom")) == "Vector3"
		if done then
			note(("plant %d %s: already moved, now at %s"):format(i, m.Name, tostring(pivot.Position)))
			continue
		end
		if math.abs(p.to.X - TRACK_X) < CLEAR then
			note(("plant %d: target too close to the track, skipped"):format(i))
			continue
		end
		note(("plant %d %s: %s -> %s"):format(i, m.Name, tostring(pivot.Position), tostring(p.to)))
		if apply then
			m:SetAttribute("TrainMovedFrom", pivot.Position)
			m:PivotTo(pivot.Rotation + p.to)
			if typeof(m:GetAttribute("Base")) == "Vector3" then
				m:SetAttribute("Base", p.to)
			end
		end
	end
	-- 3. the rails
	for _, r in rails() do
		if r:GetAttribute("TrainRailFill") then
			continue
		end
		local a, b = r.Position.Z - r.Size.Z / 2, r.Position.Z + r.Size.Z / 2
		for _, gap in { { Z0, a }, { b, Z1 } } do
			local len = gap[2] - gap[1]
			if len > 0.5 then
				local mid = (gap[1] + gap[2]) / 2
				local have = false
				for _, o in rail:GetChildren() do
					if o:GetAttribute("TrainRailFill") and math.abs(o.Position.X - r.Position.X) < 0.1 and math.abs(o.Position.Z - mid) < 1 then
						have = true
					end
				end
				note(("rail x %.1f: %s %.0f..%.0f (%.0f long)"):format(r.Position.X, if have then "fill already there" else "fill", gap[1], gap[2], len))
				if apply and not have then
					local c = r:Clone()
					c.Size = Vector3.new(r.Size.X, r.Size.Y, len)
					c.CFrame = CFrame.new(r.Position.X, r.Position.Y, mid)
					c:SetAttribute("TrainRailFill", true)
					c.Parent = rail
				end
			end
		end
	end
	if apply then
		CHS:SetWaypoint("Train: stored model, plants off the track, rails to both ends")
	end
	return table.concat(out, "\n")
end
