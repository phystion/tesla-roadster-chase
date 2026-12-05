-- Export layout: copies of intake models set out in workspace._Export for the user's File > Export Selection (the only way to get
-- another creator's mesh geometry out of Studio), each part renamed uniquely so the OBJ's groups can be told apart, with a sidecar
-- (JSON, returned to the caller) saying what each part was. LOCAL COPY only. Nothing else in the place is touched;
-- _G.EXPORT_LAYOUT = { names = { intake names under ServerStorage.CarIntake }, raw = { [name] = asset id loaded as it is }, mode = "apply" | "clear" }.
-- A model stands with its car frame's origin at (SPACING x index, HEIGHT, 0), unrotated: subtract that to get the car frame back.
local cfg = _G.EXPORT_LAYOUT
assert(type(cfg) == "table", "set _G.EXPORT_LAYOUT")
assert(game.PlaceId == 0, "local copy only")
local HEIGHT, SPACING = 1000, 40
local KEEP = { Model = true, Part = true, MeshPart = true, WedgePart = true, CornerWedgePart = true, UnionOperation = true,
	SpecialMesh = true, CylinderMesh = true, BlockMesh = true }

local old = workspace:FindFirstChild("_Export")
if old then old:Destroy() end
if cfg.mode == "clear" then return "cleared" end

local folder = Instance.new("Folder")
folder.Name = "_Export"
local sidecar = {}
local function lay(model, index)
	local at = Vector3.new(SPACING * index, HEIGHT, 0)
	local rows, n = {}, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
			local name = string.format("p%03d", n)
			rows[#rows + 1] = {
				name = name, was = d.Name, group = d.Parent.Name, class = d.ClassName, material = d.Material.Name,
				color = { math.round(d.Color.R * 255), math.round(d.Color.G * 255), math.round(d.Color.B * 255) },
				transparency = d.Transparency, size = { d.Size.X, d.Size.Y, d.Size.Z }, at = { d.Position.X, d.Position.Y, d.Position.Z },
			}
			d.Name = name
			d.Anchored = true
			d.CFrame = d.CFrame + at
		elseif not KEEP[d.ClassName] then
			d:Destroy() -- (decals and textures do not export as geometry)
		end
	end
	model.Parent = folder
	local wheels = {}
	for _, m in model:GetChildren() do
		if m:GetAttribute("Axle") then
			local a = m:GetAttribute("Axle")
			wheels[m.Name] = { axle = { a.X, a.Y, a.Z }, radius = m:GetAttribute("Radius") }
		end
	end
	sidecar[model.Name] = { offset = { at.X, at.Y, at.Z }, parts = rows, wheels = wheels }
end

local index = 0
for _, name in cfg.names or {} do
	lay(game.ServerStorage.CarIntake[name]:Clone(), index)
	index += 1
end
for name, id in cfg.raw or {} do
	local objs = game:GetObjects("rbxassetid://" .. id)
	assert(#objs == 1 and objs[1]:IsA("Model"), "expected one Model")
	local m = objs[1]
	for _, d in m:GetDescendants() do
		assert(not d:IsA("LuaSourceContainer"), "scripts in a raw model: strip it first")
	end
	m.Name = name
	m:PivotTo(CFrame.new(0, 0, 0)) -- (its own pivot at the origin; its frame is worked out later from the geometry)
	lay(m, index)
	index += 1
end
folder.Parent = workspace
return game:GetService("HttpService"):JSONEncode(sidecar)
