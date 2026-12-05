--!strict
-- AdminFilmSet: the film's world, a copy of the real map's streets (Config.FilmSet), far off the map at Config.Cine.StageAt. Made once as the server starts,
-- off the server's whole map, so it's the map this place really has, hand edits and all. Nothing here is a script, a sound, a joint or solid; of the tags,
-- only the game's own night switch and traffic lights stay on, so those work on the copy and nothing else takes it for the real map.
-- A big building that's only ever seen far off keeps only its big parts: every player gets this over the network at once.
--   FilmSet.build(Config, map) -> (set: Folder, copied: number): not parented, yields every few models

local CollectionService = game:GetService("CollectionService")

local FilmSet = {}

local STRIP = { "LuaSourceContainer", "Sound", "ProximityPrompt", "ClickDetector", "JointInstance", "WeldConstraint", "Constraint", "Humanoid", "ForceField", "BodyMover", "TouchTransmitter" }
local BIG_MODEL = 50 -- parts: this big, a model counts by where its middle is; smaller ones (a long road piece) by anything of it touching a rect

local function inRects(rects: { any }, x: number, z: number): boolean
	for _, r in rects do
		if x >= r[1] and x <= r[3] and z >= r[2] and z <= r[4] then
			return true
		end
	end
	return false
end

-- The box's footprint, turned or not: its reach either way.
local function touches(rects: { any }, cf: CFrame, size: Vector3): boolean
	local r, l = cf.RightVector, cf.LookVector
	local hx = math.abs(r.X) * size.X / 2 + math.abs(l.X) * size.Z / 2
	local hz = math.abs(r.Z) * size.X / 2 + math.abs(l.Z) * size.Z / 2
	for _, rect in rects do
		if cf.X + hx >= rect[1] and cf.X - hx <= rect[3] and cf.Z + hz >= rect[2] and cf.Z - hz <= rect[4] then
			return true
		end
	end
	return false
end

function FilmSet.build(Config: any, map: Instance): (Folder, number)
	local S = Config.FilmSet
	local offset = Config.Cine.StageAt
	local set = Instance.new("Folder")
	set.Name = "AdminAbuseSet"
	local copied = 0

	local function take(inst: Instance, far: boolean)
		local was = inst.Archivable
		inst.Archivable = true
		local c = inst:Clone()
		inst.Archivable = was
		if not c then
			return
		end
		local all = c:GetDescendants()
		table.insert(all, c)
		for _, d in all do
			for _, tag in CollectionService:GetTags(d) do
				if not S.KeepTags[tag] then
					d:RemoveTag(tag)
				end
			end
			-- (a traffic light's "near the camera" reads this: TrafficSignalController)
			local base = d:GetAttribute("Base")
			if typeof(base) == "Vector3" then
				d:SetAttribute("Base", base + offset)
			end
			if d.Parent or d == c then
				local strip = false
				for _, class in STRIP do
					if d:IsA(class) then
						strip = true
						break
					end
				end
				if not strip and far and d:IsA("BasePart") then
					strip = math.max(d.Size.X, d.Size.Y, d.Size.Z) < S.FarMinSize
				end
				if strip then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanTouch = false
					d.CanQuery = false
					d.CFrame += offset
				end
			end
		end
		if c:IsA("Model") and not c.PrimaryPart then
			c.WorldPivot += offset -- (its parts have moved: its pivot goes with them; with a PrimaryPart it already has)
		end
		c.Parent = set
		copied += 1
		if copied % 25 == 0 then
			task.wait()
		end
	end

	local function walk(inst: Instance)
		for _, c in inst:GetChildren() do
			if c:IsA("Model") then
				local cf, size = c:GetBoundingBox()
				local parts = 0
				for _, d in c:GetDescendants() do
					if d:IsA("BasePart") then
						parts += 1
					end
				end
				if parts >= BIG_MODEL then
					if inRects(S.Rects, cf.X, cf.Z) then
						take(c, not inRects(S.NearRects, cf.X, cf.Z))
					end
				elseif parts > 0 then
					-- (a traffic light is 34 instances: only where the film goes close)
					if touches(if S.NearOnly[c.Name] then S.NearRects else S.Rects, cf, size) then
						take(c, false)
					end
				end
			elseif c:IsA("BasePart") then
				if (c.Transparency < 1 or #c:GetChildren() > 0) and touches(S.Rects, c.CFrame, c.Size) then
					take(c, false)
				end
			elseif c:IsA("Folder") then
				walk(c)
			end
		end
	end

	for _, path in S.Sources do
		local at: Instance? = map
		for _, name in string.split(path, "/") do
			at = at and at:FindFirstChild(name)
		end
		if at and at:IsA("Folder") then
			walk(at)
		elseif at and at:IsA("Model") then
			take(at, false)
		end
	end
	set:SetAttribute("Count", #set:GetDescendants())
	return set, copied
end

return FilmSet
