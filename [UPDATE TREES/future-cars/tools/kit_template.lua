-- Kit car template: turn ServerStorage.CarIntake.<name> (made by toolbox_strip.lua: Models Body and Wheel_FL .. Wheel_RR, every
-- part anchored in the car frame, 0 scripts) into the body template Shared/KitCar clones, ReplicatedStorage.RoadsterAssets.Bodies.<name>
-- (CONTRACT 1.6). LOCAL COPY only. The intake model stays where it is; an old template of that name is replaced.
-- Set _G.KIT_TEMPLATE = { name =, roles =, wheelPart =, rename = { [old] = new }, wheelScale = | nil, mode = "dry" | "apply" } first.
--   roles      { [part name] = KitRole }; a key "name|Material" wins over the plain name, for two parts sharing a name (the Devlo's
--              gold Metal "Paint Job" panels take the paint, its Neon "Paint Job" is an accent line)
--   wheelPart  the part in each Wheel_* model that the wheel turns about (centred on the axle): it becomes the wheel's "Tyre" with
--              KitWheel = its corner, the model's other pieces welded to it
--   rename     new names for parts whose name other scripts read on a car visual (CONTRACT 1.3); the tool refuses such a name
local cfg = _G.KIT_TEMPLATE
assert(type(cfg) == "table" and cfg.name and cfg.roles and cfg.wheelPart, "set _G.KIT_TEMPLATE")
assert(game.PlaceId == 0, "local copy only")
-- toolbox_strip.lua's whitelist; the Welds are the only class this tool adds
local KEEP = {
	Model = true, Part = true, MeshPart = true, WedgePart = true, CornerWedgePart = true, UnionOperation = true,
	SpecialMesh = true, CylinderMesh = true, BlockMesh = true, Decal = true, Texture = true, SurfaceAppearance = true,
}
local ROLES = { Paint = true, Trim = true, Accent = true, Interior = true, HeadLamp = true, TailLamp = true, ReverseLamp = true }
local CORNERS = { FL = true, FR = true, RL = true, RR = true }
local RESERVED = {
	WheelKnuckle = true, Tyre = true, LicensePlate = true, CenterScreen = true, RimDisc = true, WheelRim = true, RimEdge = true,
	StarSpoke = true, WheelDisc = true, HubCap = true, WheelHub = true, BodyGlass = true, BodyGlassShut = true, DoorHinge = true,
	YokeSoft = true, ChassisRoot = true, Galaxy = true,
}
local RESERVED_PREFIX = { "Driver", "RearPort", "Exhaust", "Thruster", "Mirror", "Wing", "BodyWing", "DoorGlass", "DoorRoofGlass" }
-- glass the TINT item tints shows this while no tint is worn: a neutral dark (the source's own colour, the Devlo's red, showed through)
local GLASS = Color3.fromRGB(24, 26, 30)
local SHADOW_MIN = 1.5 -- parts whose largest side is under this cast no shadow (the optimize rule: no small shadows)

local src = game.ServerStorage.CarIntake:FindFirstChild(cfg.name)
assert(src, "no ServerStorage.CarIntake." .. cfg.name)
local car = src:Clone()

local out = Instance.new("Model")
out.Name = cfg.name
out:SetAttribute("SourceAsset", src:GetAttribute("SourceAsset"))
local root = Instance.new("Part")
root.Name = "ChassisRoot"
root.Size = Vector3.new(0.4, 0.4, 0.4)
root.CFrame = CFrame.identity
root.Transparency = 1
root.Anchored = true
root.CanCollide = false
root.CanTouch = false
root.CanQuery = false
root.CastShadow = false
root.TopSurface = Enum.SurfaceType.Smooth
root.BottomSurface = Enum.SurfaceType.Smooth
root.Parent = out
out.PrimaryPart = root

-- The intake's y = 0 is the kit's invisible physics wheels; here it is the drawn tyres' lowest point (the road, CONTRACT 1.1).
local function bottom(p)
	local cf, h = p.CFrame, p.Size / 2
	return cf.Y - (math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z)
end
-- cfg.wheelScale: each wheel drawn that many times as big across (its pieces' sizes and meshes square to the axle, the car's X), standing
-- on the same road point, so the body keeps its height (the Neon Rider's rings reached 0.30 into its fenders). Box / cylinder meshes
-- draw their part's Size (bike_intake.lua), file meshes their Scale.
local low = math.huge
for _, m in car:GetChildren() do
	if m.Name ~= "Body" then
		local k, foot = cfg.wheelScale or 1, math.huge
		for _, p in m:GetChildren() do foot = math.min(foot, bottom(p)) end
		for _, p in m:GetChildren() do
			local ax = p.CFrame:VectorToObjectSpace(Vector3.xAxis)
			local s = Vector3.new(if math.abs(ax.X) > 0.9 then 1 else k, if math.abs(ax.Y) > 0.9 then 1 else k, if math.abs(ax.Z) > 0.9 then 1 else k)
			p.Size *= s
			local mesh = p:FindFirstChildWhichIsA("SpecialMesh")
			if mesh and mesh.MeshType == Enum.MeshType.FileMesh then mesh.Scale *= s end
			p.CFrame += Vector3.new(0, (p.Position.Y - foot) * (k - 1), 0)
			low = math.min(low, bottom(p))
		end
	end
end
local lift = CFrame.new(0, -low, 0)

local welds, shadowOff = 0, 0
local function weld(part0, part1)
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	w.Parent = part1
	welds += 1
end
local function prep(p)
	p.Name = cfg.rename and cfg.rename[p.Name] or p.Name
	p.CFrame = lift * p.CFrame
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- no grain (user: "dont make the parts have that classic part texture"): smooth plastic but for the Neon glow and the glass, every
	-- face smooth (the bike's sides were Weld)
	if p.Material ~= Enum.Material.Neon and p.Material ~= Enum.Material.Glass then p.Material = Enum.Material.SmoothPlastic end
	for _, face in { "Top", "Bottom", "Left", "Right", "Front", "Back" } do
		p[face .. "Surface"] = Enum.SurfaceType.Smooth
	end
	-- it never collides: a box is the cheapest collision data to keep (not settable at runtime, so set here)
	if p:IsA("TriangleMeshPart") then p.CollisionFidelity = Enum.CollisionFidelity.Box end
	if p:IsA("MeshPart") then p.RenderFidelity = Enum.RenderFidelity.Automatic end
	local s = p.Size
	if p.CastShadow and math.max(s.X, s.Y, s.Z) < SHADOW_MIN then
		p.CastShadow = false
		shadowOff += 1
	end
	p.Parent = out
end

local roles, used = {}, {}
-- (a wheel's pieces take roles too: the Neon Rider's glowing wheel rings are Accent)
local function setRole(p)
	local key = p.Name .. "|" .. p.Material.Name
	if cfg.roles[key] == nil then key = p.Name end
	local role = cfg.roles[key]
	if role then
		assert(ROLES[role], "not a KitRole: " .. tostring(role))
		used[key] = true
		p:SetAttribute("KitRole", role)
		roles[role] = (roles[role] or 0) + 1
		-- a union shows its pieces' own colours until told to show its Color (the Devlo's roof line stayed red under a cyan accent)
		if p:IsA("UnionOperation") then p.UsePartColor = true end
	end
end
for _, p in car.Body:GetChildren() do
	setRole(p)
	prep(p)
	if p.Material == Enum.Material.Glass and string.sub(p.Name, 1, 4) ~= "Body" then
		p.Color = GLASS
	end
	weld(root, p)
end
for key in cfg.roles do
	assert(used[key], "no part for the role key " .. key)
end

local wheels, hubs = {}, {}
for _, m in car:GetChildren() do
	if m.Name ~= "Body" then
		local corner = string.match(m.Name, "^Wheel_(%u%u)$")
		assert(corner and CORNERS[corner], "not a wheel model: " .. m.Name)
		local hub, radius = nil, 0
		local parts = m:GetChildren()
		for _, p in parts do
			if p.Name == cfg.wheelPart then
				assert(hub == nil, "two " .. cfg.wheelPart .. " in " .. m.Name)
				hub = p
			end
			radius = math.max(radius, p.Size.X, p.Size.Y, p.Size.Z) -- (the whole diameter here; halved below)
			setRole(p)
			prep(p)
		end
		assert(hub, "no " .. cfg.wheelPart .. " in " .. m.Name)
		hub.Name = "Tyre"
		hub:SetAttribute("KitWheel", corner)
		hubs[hub] = true
		weld(root, hub)
		for _, p in parts do
			if p ~= hub then weld(hub, p) end
		end
		local at = hub.Position
		wheels[corner] = string.format("at (%.3f, %.3f, %.3f) r %.4f", at.X, at.Y, at.Z, radius / 2)
	end
end
car:Destroy()

local function reserved(name)
	if RESERVED[name] then return true end
	for _, pre in RESERVED_PREFIX do
		if string.sub(name, 1, #pre) == pre then return true end
	end
	return false
end
local classes, parts = {}, 0
for _, d in out:GetDescendants() do
	assert(KEEP[d.ClassName] or d.ClassName == "Weld", "not whitelisted: " .. d:GetFullName() .. " " .. d.ClassName)
	assert(#d:GetTags() == 0, "tagged: " .. d:GetFullName())
	assert(d == root or hubs[d] or not reserved(d.Name), "reserved name: " .. d:GetFullName() .. " (rename it)")
	classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
	if d:IsA("BasePart") then parts += 1 end
end
out.WorldPivot = CFrame.identity
local box, size = out:GetBoundingBox()
local report = {
	name = cfg.name, parts = parts, welds = welds, roles = roles, wheels = wheels, classes = classes, lift = -low,
	shadowOff = shadowOff, bounds = string.format("centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)", box.X, box.Y, box.Z, size.X, size.Y, size.Z),
}

if cfg.mode == "apply" then
	local CH = game:GetService("ChangeHistoryService")
	CH:SetWaypoint("Before kit template " .. cfg.name)
	local function folder(parent, name)
		local f = parent:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = parent
		end
		return f
	end
	local bodies = folder(folder(game.ReplicatedStorage, "RoadsterAssets"), "Bodies")
	local old = bodies:FindFirstChild(cfg.name)
	if old then old:Destroy() end
	out.Parent = bodies
	CH:SetWaypoint("Kit template " .. cfg.name)
	report.stored = out:GetFullName()
else
	out:Destroy()
end
return report
