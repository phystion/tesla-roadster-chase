-- build/tools/interior_lab.lua (interior agent, 2026-10-25): edit-mode lab for the mesh cabin.
-- Through execute_luau (edit mode only; tell main while a lab exists, delete it in the same stretch):
--   local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/interior_lab.lua", true))()
--   L.setup(useUploads)  workspace._InteriorLab at y 800: "MeshCar" (the mesh cabin: EditableMesh
--                        templates from assets/interior/*.obj, or the uploaded ids with useUploads)
--                        and "PartsCar" 40 studs to its left (the parts cabin, ForcePartsCabin)
--   L.view(name, car)    camera presets (car "mesh" | "parts"): fp, fpLeft, fpRight, back (behind the
--                        front seats, like the reference photo), passenger, top, side, front, chase
--   L.steer(v)           turns both yokes (-1 .. 1)
--   L.doors(state, style) opens the doors ("Both" / nil, "Butterfly" / "GullWing")
--   L.cleanup()          removes the lab, the debug templates and the ScreenLock
-- Visuals and RoadsterGeometry are loaded from src/ over the local file server (no script is made).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local ws = workspace
local BASE = "http://127.0.0.1:58761/"
local L = {}
local ORIGIN = Vector3.new(0, 800, 0)
local LEFT = Vector3.new(-40, 0, 0)

local function loadVisuals()
	local geo = assert(loadstring(HS:GetAsync(BASE .. "src/Shared/RoadsterGeometry.lua", true), "=RoadsterGeometry"))()
	local shared = setmetatable({}, { __index = function(_, k)
		if k == "WaitForChild" or k == "FindFirstChild" then
			return function(_, name)
				if name == "RoadsterGeometry" then return "SRC_GEOMETRY" end
				return RS.Shared:FindFirstChild(name)
			end
		end
		return (RS.Shared :: any)[k]
	end })
	local fn = assert(loadstring(HS:GetAsync(BASE .. "src/Shared/Visuals.lua", true), "=Visuals"))
	setfenv(fn, setmetatable({
		script = { Parent = shared },
		require = function(m) if m == "SRC_GEOMETRY" then return geo end return require(m) end,
	}, { __index = getfenv(0) }))
	return fn()
end

function L.lock()
	local owner, untilT = ws:GetAttribute("ScreenLock"), ws:GetAttribute("ScreenLockUntil") or 0
	if owner and owner ~= "interior" and os.clock() < untilT then return "busy " .. tostring(owner) end
	ws:SetAttribute("ScreenLock", "interior")
	ws:SetAttribute("ScreenLockUntil", os.clock() + 90)
	return "ok"
end

function L.setup(useUploads)
	local CHS = game:GetService("ChangeHistoryService")
	CHS:SetWaypoint("Before interior lab")
	local Visuals = loadVisuals()
	local I = loadstring(HS:GetAsync(BASE .. "build/tools/interior_mesh_upload.lua", true))()
	if not useUploads then
		Visuals.debugCabinTemplates(I.templates())
	end
	local lab = ws:FindFirstChild("_InteriorLab")
	if lab then lab:Destroy() end
	lab = Instance.new("Folder")
	lab.Name = "_InteriorLab"
	lab.Parent = ws
	local plate = Instance.new("Part")
	plate.Name = "Ground"
	plate.Anchored = true
	plate.Size = Vector3.new(200, 1, 200)
	plate.CFrame = CFrame.new(ORIGIN - Vector3.new(20, 0.5, 0))
	plate.Material = Enum.Material.Asphalt
	plate.Color = Color3.fromRGB(62, 64, 68)
	plate.TopSurface = Enum.SurfaceType.Smooth
	plate.BottomSurface = Enum.SurfaceType.Smooth
	plate.Parent = lab
	local look = { Paint = "Silver", Interior = "Ivory" }
	local mesh = Visuals.createRoadster(lab, look, nil)
	mesh.Name = "MeshCar"
	Visuals.place(mesh, CFrame.new(ORIGIN))
	local folder = RS:FindFirstChild("RoadsterEscape")
	local prev = folder and folder:GetAttribute("ForcePartsCabin")
	Visuals.debugCabinTemplates(nil)
	if folder then folder:SetAttribute("ForcePartsCabin", true) end
	local parts = Visuals.createRoadster(lab, look, nil)
	if folder then folder:SetAttribute("ForcePartsCabin", prev) end
	parts.Name = "PartsCar"
	Visuals.place(parts, CFrame.new(ORIGIN + LEFT))
	for _, car in { mesh, parts } do
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then d:Destroy() end
		end
		Visuals.animate(car, 0.016, { speed = 0, steer = 0 })
	end
	L.Visuals, L.mesh, L.parts = Visuals, mesh, parts
	_G.__InteriorLab = L
	CHS:SetWaypoint("Interior lab built")
	return { mesh = mesh:GetAttribute("CabinMode"), parts = parts:GetAttribute("CabinMode") }
end

local EYE = Vector3.new(-1.3, 3.45, 1.05)
local VIEWS = {
	back = { Vector3.new(0, 3.55, 3.3), Vector3.new(0, 2.4, -1.6), 80 },
	passenger = { Vector3.new(1.3, 3.45, 1.05), Vector3.new(-1.2, 2.3, -0.6), 80 },
	top = { Vector3.new(0, 14, 1.5), Vector3.new(0, 1.5, 0.3), 40 },
	side = { Vector3.new(-9.5, 4.2, 1.0), Vector3.new(0, 2.3, 0.2), 45 },
	front = { Vector3.new(-3.5, 4.6, -10), Vector3.new(0, 2.6, 0), 40 },
	chase = { Vector3.new(0, 6.6, 12.5), Vector3.new(0, 4.2, -10), 70 },
	doorL = { Vector3.new(0.6, 3.3, 1.6), Vector3.new(-2.8, 1.9, -0.2), 70 },
	doorR = { Vector3.new(-1.0, 3.3, 1.6), Vector3.new(2.8, 1.9, -0.2), 70 },
	yoke = { Vector3.new(-1.3, 3.15, 0.75), Vector3.new(-1.3, 2.6, -0.36), 50 },
}
function L.view(name, which)
	local lock = L.lock()
	if lock ~= "ok" then return lock end
	local base = which == "parts" and ORIGIN + LEFT or ORIGIN
	local cam = ws.CurrentCamera
	if name == "fp" or name == "fpLeft" or name == "fpRight" then
		local yaw = name == "fpLeft" and math.rad(55) or (name == "fpRight" and math.rad(-60) or 0)
		local eye = CFrame.new(base + EYE) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-5), 0, 0)
		cam.CFrame = eye
		cam.Focus = eye * CFrame.new(0, 0, -6)
		cam.FieldOfView = 68 -- FP_HFOV 100 on a 16:9 screen
		return name
	end
	local v = assert(VIEWS[name], "no view " .. tostring(name))
	cam.Focus = CFrame.new(base + v[2])
	cam.CFrame = CFrame.lookAt(base + v[1], base + v[2])
	cam.FieldOfView = v[3]
	return name
end

function L.steer(v)
	for _, car in { L.mesh, L.parts } do
		for _ = 1, 40 do L.Visuals.animate(car, 0.05, { speed = 0, steer = v }) end
	end
	return v
end

function L.doors(state, style)
	for _, car in { L.mesh, L.parts } do
		L.Visuals.setDoors(car, state, style)
		for _ = 1, 40 do L.Visuals.animate(car, 0.05, { speed = 0, steer = 0 }) end
	end
	return state
end

function L.cleanup()
	local lab = ws:FindFirstChild("_InteriorLab")
	if lab then lab:Destroy() end
	if L.Visuals then L.Visuals.debugCabinTemplates(nil) end
	if ws:GetAttribute("ScreenLock") == "interior" then
		ws:SetAttribute("ScreenLock", nil)
		ws:SetAttribute("ScreenLockUntil", nil)
	end
	_G.__InteriorLab = nil
	game:GetService("ChangeHistoryService"):SetWaypoint("Interior lab removed")
	return "clean"
end

return L
