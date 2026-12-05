-- Toolbox car intake: load a Creator Store A-Chassis model UNPARENTED, keep only its visible geometry, put it in the game's car
-- frame (nose toward -Z, the wheels' lowest point at y = 0, centred on the wheels in X / Z) and store it in
-- ServerStorage.CarIntake.<name>. LOCAL COPY only (edit mode: nothing in the model ever runs).
-- Set _G.CAR_INTAKE = { id =, name =, drop = { part names to leave out }, scale = 1, mode = "dry" | "apply" } first.
-- Only whitelisted classes survive: scripts, values, GUIs, sounds, seats, welds, constraints, remotes, emitters, lights,
-- attributes and tags all go. The tool errors if anything else is left.
local cfg = _G.CAR_INTAKE
assert(type(cfg) == "table" and cfg.id and cfg.name, "set _G.CAR_INTAKE")
assert(game.PlaceId == 0, "local copy only")
local KEEP = {
	Model = true, Part = true, MeshPart = true, WedgePart = true, CornerWedgePart = true, UnionOperation = true,
	SpecialMesh = true, CylinderMesh = true, BlockMesh = true, Decal = true, Texture = true, SurfaceAppearance = true,
}
local drop = {}
for _, n in cfg.drop or {} do drop[n] = true end

local objs = game:GetObjects("rbxassetid://" .. cfg.id)
assert(#objs == 1 and objs[1]:IsA("Model"), "expected one Model")
local src = objs[1]

-- the frame and the wheels, read from the kit's own invisible parts before they go
local seat = src:FindFirstChildWhichIsA("VehicleSeat", true)
local wheelFolder = src:FindFirstChild("Wheels")
assert(seat and wheelFolder, "not an A-Chassis kit: no VehicleSeat / Wheels")
local wheels, sum, lowest = {}, Vector3.zero, math.huge
for _, w in wheelFolder:GetChildren() do
	if w:IsA("BasePart") then
		local radius = math.max(w.Size.X, w.Size.Y, w.Size.Z) / 2
		wheels[#wheels + 1] = { part = w, radius = radius }
		sum += w.Position
		lowest = math.min(lowest, seat.CFrame:PointToObjectSpace(w.Position).Y - radius)
	end
end
assert(#wheels > 0, "no wheels found")
local mid = seat.CFrame:PointToObjectSpace(sum / #wheels)
local toCar = (seat.CFrame * CFrame.new(mid.X, lowest, mid.Z)):Inverse()
local scale = cfg.scale or 1 -- applied about the car frame's origin at the end; the points below are stored already scaled

local out = Instance.new("Model")
out.Name = cfg.name
out:SetAttribute("SourceAsset", cfg.id)
out:SetAttribute("SourceScale", scale)
out:SetAttribute("SeatHip", (toCar * seat.Position) * scale)
local body = Instance.new("Model")
body.Name = "Body"
body.Parent = out
for _, w in wheels do
	local m = Instance.new("Model")
	m.Name = "Wheel_" .. w.part.Name
	m:SetAttribute("Axle", (toCar * w.part.Position) * scale)
	m:SetAttribute("Radius", w.radius * scale)
	m.Parent = out
	w.model = m
end

-- every visible, whitelisted part with the container it goes to (decided before anything is moved)
-- (a kit's wheel hub is its physics wheel, never a visual: some kits leave it half see-through, a ball round the wheel)
local hub = {}
for _, w in wheels do hub[w.part] = true end
local kept, dropped = {}, {}
for _, d in src:GetDescendants() do
	if d:IsA("BasePart") and not hub[d] then
		if drop[d.Name] then
			dropped[#dropped + 1] = d.Name
		elseif d.Transparency < 1 and KEEP[d.ClassName] then
			local target = body
			for _, w in wheels do
				if d:IsDescendantOf(w.part) then target = w.model break end
			end
			kept[#kept + 1] = { part = d, target = target }
		end
	end
end
for _, k in kept do
	local d = k.part
	for _, c in d:GetChildren() do
		-- a part's own mesh / decal / texture stays; anything else under it is left behind in the source
		if c:IsA("BasePart") or c:IsA("Model") or not KEEP[c.ClassName] then c.Parent = src end
	end
	for _, tag in d:GetTags() do d:RemoveTag(tag) end
	for name in d:GetAttributes() do d:SetAttribute(name, nil) end
	d.Anchored = true
	d.CanCollide = false
	d.CanTouch = false
	d.CanQuery = false
	d.Massless = true
	d.Locked = false
	d.CFrame = toCar * d.CFrame
	d.Parent = k.target
end

out.WorldPivot = CFrame.identity
out:ScaleTo(scale)

local removed = {}
for _, d in src:GetDescendants() do removed[d.ClassName] = (removed[d.ClassName] or 0) + 1 end
src:Destroy()

local classes = {}
for _, d in out:GetDescendants() do
	assert(KEEP[d.ClassName], "not whitelisted: " .. d.ClassName)
	classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
end
local _, size = out:GetBoundingBox()
local report = { name = cfg.name, id = cfg.id, kept = #kept, dropped = dropped, removed = removed, classes = classes, size = tostring(size), seatHip = tostring(out:GetAttribute("SeatHip")), wheels = {} }
for _, w in wheels do
	report.wheels[w.model.Name] = tostring(w.model:GetAttribute("Axle")) .. " r " .. w.model:GetAttribute("Radius")
end

if cfg.mode == "apply" then
	local CH = game:GetService("ChangeHistoryService")
	CH:SetWaypoint("Before car intake " .. cfg.name)
	local folder = game.ServerStorage:FindFirstChild("CarIntake")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CarIntake"
		folder.Parent = game.ServerStorage
	end
	local old = folder:FindFirstChild(cfg.name)
	if old then old:Destroy() end
	out.Parent = folder
	CH:SetWaypoint("Car intake " .. cfg.name)
	report.stored = out:GetFullName()
else
	out:Destroy()
end
return report
