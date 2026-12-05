-- Intake of a Creator Store model that is not an A-Chassis kit (2026-11-21, the Neon Rider bike, Toolbox 182563380): what
-- toolbox_strip.lua makes, ServerStorage.CarIntake.<name> = Models Body and Wheel_<corner>, every part anchored in the car frame, 0 scripts,
-- for kit_template.lua. toolbox_strip reads the frame and the wheels from a kit's VehicleSeat and physics wheels; a plain model has neither,
-- so here they are given by hand. LOCAL COPY only (edit mode: nothing in the model ever runs).
-- Set _G.MODEL_INTAKE = { id =, name =, frame =, wheels =, glow =, mode = "dry" | "apply" } first:
--   frame   the car frame (nose -Z, y = 0 under the wheels, centred) as a CFrame in the model's pivot space
--   wheels  { [corner] = axle centre in the model's pivot space }: the parts centred on it (within 0.05) are that wheel's; the largest of
--           them is its hub, named "Hub" (kit_template's wheelPart)
--   glow    the hex colour of the parts that glow: named "Glow", Material Neon (kit_template gives them their role by that name)
-- Each part's Size becomes the box it draws (a FileMesh draws its own size x Scale whatever the part's Size; a Block / Cylinder mesh
-- the Size x Scale, its Scale then 1), so every box read after this (the wheels' lowest point, the bounds) is what shows.
local cfg = _G.MODEL_INTAKE
assert(type(cfg) == "table" and cfg.id and cfg.name and cfg.frame and cfg.wheels, "set _G.MODEL_INTAKE")
assert(game.PlaceId == 0, "local copy only")
-- toolbox_strip.lua's whitelist
local KEEP = {
	Model = true, Part = true, MeshPart = true, WedgePart = true, CornerWedgePart = true, UnionOperation = true,
	SpecialMesh = true, CylinderMesh = true, BlockMesh = true, Decal = true, Texture = true, SurfaceAppearance = true,
}

local objs = game:GetObjects("rbxassetid://" .. cfg.id)
assert(#objs == 1 and objs[1]:IsA("Model"), "expected one Model")
local src = objs[1]
local pivot = src:GetPivot()
local toCar = (pivot * cfg.frame):Inverse()

local out = Instance.new("Model")
out.Name = cfg.name
out:SetAttribute("SourceAsset", cfg.id)
local body = Instance.new("Model")
body.Name = "Body"
body.Parent = out
local wheels = {}
for corner, at in cfg.wheels do
	local m = Instance.new("Model")
	m.Name = "Wheel_" .. corner
	m.Parent = out
	wheels[corner] = { model = m, at = pivot * at, size = 0 }
end

local kept = {}
for _, d in src:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and KEEP[d.ClassName] then
		kept[#kept + 1] = d
	end
end
local fileSize = {}
for _, d in kept do
	for _, c in d:GetChildren() do
		-- a part's own mesh / decal / texture stays; anything else under it is left behind in the source
		if c:IsA("BasePart") or c:IsA("Model") or not KEEP[c.ClassName] then c.Parent = src end
	end
	local mesh = d:FindFirstChildWhichIsA("DataModelMesh")
	if mesh and mesh:IsA("SpecialMesh") and mesh.MeshType == Enum.MeshType.FileMesh then
		if not fileSize[mesh.MeshId] then
			local mp = game:GetService("AssetService"):CreateMeshPartAsync(mesh.MeshId)
			fileSize[mesh.MeshId] = mp.MeshSize
			mp:Destroy()
		end
		d.Size = fileSize[mesh.MeshId] * mesh.Scale
	elseif mesh then
		d.Size *= mesh.Scale
		mesh.Scale = Vector3.one
	end
	local target = body
	for _, w in wheels do
		if (d.Position - w.at).Magnitude < 0.05 then
			target = w.model
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > w.size then w.hub, w.size = d, v end
		end
	end
	for _, tag in d:GetTags() do d:RemoveTag(tag) end
	for name in d:GetAttributes() do d:SetAttribute(name, nil) end
	if cfg.glow and d.Color:ToHex() == cfg.glow then
		d.Name = "Glow"
		d.Material = Enum.Material.Neon
	end
	d.Anchored = true
	d.CanCollide = false
	d.CanTouch = false
	d.CanQuery = false
	d.Massless = true
	d.Locked = false
	d.CFrame = toCar * d.CFrame
	d.Parent = target
end
for corner, w in wheels do
	assert(w.hub, "no part centred on the " .. corner .. " axle")
	w.hub.Name = "Hub"
end

local removed = {}
for _, d in src:GetDescendants() do removed[d.ClassName] = (removed[d.ClassName] or 0) + 1 end
src:Destroy()

out.WorldPivot = CFrame.identity
local classes = {}
for _, d in out:GetDescendants() do
	assert(KEEP[d.ClassName], "not whitelisted: " .. d.ClassName)
	classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
end
local box, size = out:GetBoundingBox()
local report = { name = cfg.name, id = cfg.id, kept = #kept, removed = removed, classes = classes, wheels = {},
	bounds = string.format("centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)", box.X, box.Y, box.Z, size.X, size.Y, size.Z) }
for corner, w in wheels do
	report.wheels[corner] = string.format("%d parts, hub at (%.3f, %.3f, %.3f) r %.3f", #w.model:GetChildren(), w.hub.Position.X, w.hub.Position.Y,
		w.hub.Position.Z, w.hub.Size.Y / 2)
end

if cfg.mode == "apply" then
	local CH = game:GetService("ChangeHistoryService")
	CH:SetWaypoint("Before model intake " .. cfg.name)
	local folder = game.ServerStorage:FindFirstChild("CarIntake")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CarIntake"
		folder.Parent = game.ServerStorage
	end
	local old = folder:FindFirstChild(cfg.name)
	if old then old:Destroy() end
	out.Parent = folder
	CH:SetWaypoint("Model intake " .. cfg.name)
	report.stored = out:GetFullName()
else
	out:Destroy()
end
return report
