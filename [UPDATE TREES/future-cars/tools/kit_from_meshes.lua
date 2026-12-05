-- Kit car template from the reduced meshes (2026-11-21): ReplicatedStorage.RoadsterAssets.Bodies.<name>, the template Shared/KitCar
-- clones (CONTRACT 1.6, the form tools\kit_template.lua makes), built from the car's uploaded meshes (upload\records.json: one Mesh
-- asset per role, `center` = where its box centre sits in the car frame) and its reduction report (reduced\<name>\report.json: the
-- wheels' centres). LOCAL COPY only; an old template of that name is replaced. Nothing is uploaded: the meshes are on Roblox already.
-- The template has no wheels (2026-11-21, user: "make them use the wheels we already have for the roadster"): KitCar puts the Roadster's
-- wheel at each corner of the car's BodyKits row; the report lists those corners for the row. A hover car (its report's `hover`:
-- Nightfall) has none.
-- Set _G.KIT_MESHES = { name =, mode = "dry" | "apply", opaqueGlass = true | nil, glass = | nil, doubleSided = true | nil,
-- wheels = { radius = } | nil, lift = | nil }.
--   opaqueGlass  the windows stay opaque dark (Cyclone: opaque in the source, and no cabin behind them)
--   glass        the windows' Transparency (smoked glass over a modelled cabin: Nightfall, Solara); nil = opaqueGlass's 0, else 0.5
--   doubleSided  the shell is one sheet seen from both sides (Orbit: its report's notes): DoubleSided on Paint, Accent, HeadLamp and Glass
--   wheels       the wheels' radius (the axle's height) for the row; nil = the car's own uploaded tyre's (record <name>/Tyre)
--   lift         studs added to every body mesh's height (negative = lower; Orbit -1.609)
local cfg = _G.KIT_MESHES
assert(type(cfg) == "table" and cfg.name, "set _G.KIT_MESHES")
assert(game.PlaceId == 0, "local copy only")
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local function fetch(path)
	return HS:JSONDecode(HS:GetAsync(BASE .. path .. "?t=" .. os.clock(), true))
end
local records = fetch("upload/records.json")
local rep = fetch("reduced/" .. cfg.name .. "/report.json")

local WHITE = Color3.new(1, 1, 1)
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
-- glass the TINT item tints shows this while no tint is worn (kit_template's), at the first template's Windows transparency
local GLASS = Color3.fromRGB(24, 26, 30)
-- How each role's mesh is drawn, in build order. The vertex-coloured meshes (Trim, Interior) are white: Color multiplies
-- their tones. KitRole only where KitCar colours the part (the paint, the row's accent, the lenses); without one it is left as it is.
-- Glass has no KitRole: Material Glass under a name not starting "Body" is what the TINT item tints (CONTRACT 1.3).
-- `sheet`: the roles a one-sheet shell is made of (cfg.doubleSided).
local BODY = {
	{ role = "Paint", material = SMOOTH, color = Color3.fromRGB(160, 160, 160), kit = true, sheet = true }, -- (the player's paint replaces it)
	{ role = "Trim", material = SMOOTH, color = WHITE },
	{ role = "Accent", material = NEON, color = WHITE, kit = true, sheet = true },
	{ role = "Interior", material = SMOOTH, color = WHITE },
	{ role = "HeadLamp", material = NEON, color = WHITE, kit = true, sheet = true },
	{ role = "TailLamp", material = NEON, color = WHITE, kit = true },
	{ role = "Glass", material = Enum.Material.Glass, color = GLASS, transparency = cfg.glass or if cfg.opaqueGlass then 0 else 0.5, sheet = true },
}
local radius = if cfg.wheels then cfg.wheels.radius else records[cfg.name .. "/Tyre"] and records[cfg.name .. "/Tyre"].size[2] / 2
assert(radius or rep.hover, "no wheels.radius and no uploaded tyre for " .. cfg.name)
local REQUIRED = { cfg.name .. "/Paint" }
local CORNERS = { "FL", "FR", "RL", "RR" }
local KEEP = { Model = true, Part = true, MeshPart = true, Weld = true }
local SHADOW_MIN = 1.5 -- parts whose largest side is under this cast no shadow (the optimize rule: no small shadows)

for _, key in REQUIRED do
	assert(records[key], "no uploaded mesh for " .. key .. " (a required role)")
end
local out = Instance.new("Model")
out.Name = cfg.name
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

local welds, tris, roles = 0, 0, {}
local function weld(part0, part1)
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	w.Parent = part1
	welds += 1
end

-- Car `car`'s mesh of a role as a MeshPart, drawn as `look` says, at the car frame's origin; returns it and its record (nil: no such mesh).
local function mesh(car, role, look)
	local e = records[car .. "/" .. role]
	if not e then return nil end
	local ok, p = pcall(function()
		return AS:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. e.id), {
			CollisionFidelity = Enum.CollisionFidelity.Box, -- (it never collides: the cheapest collision data)
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	assert(ok, "CreateMeshPartAsync " .. role .. " (" .. e.id .. "): " .. tostring(p))
	local d = p.Size - Vector3.new(e.size[1], e.size[2], e.size[3])
	assert(math.max(math.abs(d.X), math.abs(d.Y), math.abs(d.Z)) <= 0.02, role .. " size " .. tostring(p.Size) .. " is not its record's")
	p.Name = role
	p.Material = look.material
	p.Color = look.color
	p.Transparency = look.transparency or 0
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = math.max(p.Size.X, p.Size.Y, p.Size.Z) >= SHADOW_MIN
	if look.kit then p:SetAttribute("KitRole", role) end
	if look.sheet and cfg.doubleSided then p.DoubleSided = true end
	return p, e
end
local function at(e)
	return CFrame.new(e.center[1], e.center[2], e.center[3])
end

for _, look in BODY do
	local p, e = mesh(cfg.name, look.role, look)
	if p then
		p.CFrame = at(e) + Vector3.new(0, cfg.lift or 0, 0)
		p.Parent = out
		weld(root, p)
		tris += e.tris
		table.insert(roles, look.role)
	end
end

-- The row's wheels (CONTRACT 1.5): the report's corners, the axle at the radius (so the wheel meets y = 0), along the car in the middle
-- of its arch where the report measured the arch (Orbit: `arch_y_span`, the arch's z extent), else at the source wheel's centre.
local placed = {}
local wheels = rep.wheels or rep.orbit and rep.orbit.wheels or rep.hover and {}
assert(wheels, "no wheels in reduced/" .. cfg.name .. "/report.json")
for _, corner in CORNERS do
	local w = wheels[corner]
	if w then
		local z = if w.arch_y_span then (w.arch_y_span[1] + w.arch_y_span[2]) / 2 else w.centre[3]
		placed[corner] = string.format("at (%.4f, %.4f, %.4f) r %.4f", w.centre[1], radius, z, radius)
	end
end

local classes, parts = {}, 0
for _, d in out:GetDescendants() do
	assert(KEEP[d.ClassName], "not whitelisted: " .. d:GetFullName() .. " " .. d.ClassName)
	assert(#d:GetTags() == 0, "tagged: " .. d:GetFullName())
	classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
	if d:IsA("BasePart") then parts += 1 end
end
out.WorldPivot = CFrame.identity
local box, size = out:GetBoundingBox()
local report = {
	name = cfg.name, parts = parts, welds = welds, roles = roles, wheels = placed, classes = classes, tris = tris,
	bounds = string.format("centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)", box.X, box.Y, box.Z, size.X, size.Y, size.Z),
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
