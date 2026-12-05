-- build/tools/wheel_lab.lua: edit-mode lab for the Blender wheel, before anything is uploaded.
-- Through execute_luau (edit mode only; delete it in the same stretch):
--   local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/wheel_lab.lua", true))()
--   L.setup(attrs)        a whole car under the edit camera (Archivable off: never saved, not in Team Create),
--                         EditableMesh wheels from assets/wheels, on the road by the Home lot; attrs = Rims etc.
--   L.view(name)          camera presets: wheel, wheelRight, three, rear, low, side, front
--   L.setLook(attrs)      CosmeticFxController.applyTo on the lab car
--   L.cleanup()           removes the lab and puts the edit camera back
-- Visuals, RoadsterGeometry and CosmeticFxController are loaded from src/ over the local file server.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/"
local L = {}
local SPOT = CFrame.new(-36, 0.39, 560) * CFrame.Angles(0, math.rad(90), 0)

local function fresh(file, scriptParent)
	local fn = assert(loadstring(string.gsub(HS:GetAsync(BASE .. file, true), "\r", ""), "=" .. file))
	setfenv(fn, setmetatable({ script = { Parent = scriptParent } }, { __index = getfenv(0) }))
	return fn()
end

function L.visuals()
	if _G.__wheelLabV then
		return _G.__wheelLabV
	end
	_G.__wheelLabV = fresh("src/Shared/Visuals.lua", RS.Shared)
	return _G.__wheelLabV
end

function L.tool()
	return loadstring(HS:GetAsync(BASE .. "build/tools/wheel_mesh_upload.lua", true))()
end

function L.setup(attrs)
	L.remove()
	local V = L.visuals()
	local W = L.tool()
	local Config = require(RS.Shared.Config)
	local tpl = W.templates()
	V.debugWheelTemplates(tpl)
	local lab = Instance.new("Model")
	lab.Name = "_WheelLab"
	lab.Archivable = false
	lab.Parent = workspace.CurrentCamera
	local car = V.createRoadster(nil, Config.lookAttributes(attrs or {}), Config)
	car:PivotTo(SPOT)
	car.Parent = lab
	_G.__wheelLab = { lab = lab, car = car }
	return { mode = car:GetAttribute("WheelMode"), parts = #car:GetDescendants() }
end

local VIEWS = {
	-- camera position, in the car's frame (nose = -Z, left = -X); looks at `at`
	wheel = { at = Vector3.new(-3.6, 1.3, -4.8), from = Vector3.new(-10.5, 2.2, -7.2), fov = 40 },
	wheelFace = { at = Vector3.new(-3.6, 1.3, -4.8), from = Vector3.new(-12, 1.5, -4.8), fov = 30 },
	wheelRight = { at = Vector3.new(3.6, 1.3, -4.8), from = Vector3.new(10.5, 2.2, -7.2), fov = 40 },
	rearLeft = { at = Vector3.new(-3.7, 1.3, 5.0), from = Vector3.new(-10.5, 2.2, 7.2), fov = 40 },
	three = { at = Vector3.new(0, 1.8, -0.5), from = Vector3.new(14, 4.5, -19), fov = 40 },
	rear = { at = Vector3.new(0, 1.8, 2), from = Vector3.new(-9, 5, 26), fov = 50 },
	low = { at = Vector3.new(-3.6, 1.3, -4.8), from = Vector3.new(-8, 0.5, -11), fov = 40 },
	side = { at = Vector3.new(0, 1.8, 0), from = Vector3.new(-26, 3, 0), fov = 40 },
}

function L.view(name)
	local s = _G.__wheelLab
	local v = VIEWS[name]
	local root = s.car.PrimaryPart.CFrame
	local cam = workspace.CurrentCamera
	if not _G.__wheelLabCam then
		_G.__wheelLabCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = v.fov
	local at = root:PointToWorldSpace(v.at)
	cam.CFrame = CFrame.lookAt(root:PointToWorldSpace(v.from), at)
	cam.Focus = CFrame.new(at)
	return name
end

function L.setLook(attrs)
	local s = _G.__wheelLab
	if not _G.__wheelLabFx then
		-- CosmeticFxController wants a Controllers parent only for siblings it requires late
		_G.__wheelLabFx = fresh("src/Client/Controllers/CosmeticFxController.lua", game:GetService("StarterPlayer").StarterPlayerScripts.Controllers)
	end
	local Config = require(RS.Shared.Config)
	_G.__wheelLabFx.applyTo(s.car, Config.lookAttributes(attrs))
	return "ok"
end

function L.remove()
	local s = _G.__wheelLab
	if s then
		s.lab:Destroy()
		_G.__wheelLab = nil
	end
	local old = workspace.CurrentCamera:FindFirstChild("_WheelLab")
	if old then
		old:Destroy()
	end
end

function L.cleanup()
	L.remove()
	if _G.__wheelLabV then
		_G.__wheelLabV.debugWheelTemplates(nil)
	end
	for k, em in pairs(_G.__WheelEditables or {}) do
		pcall(function() em:Destroy() end)
	end
	_G.__WheelEditables = nil
	_G.__wheelLabV, _G.__wheelLabFx = nil, nil
	local c = _G.__wheelLabCam
	if c then
		local cam = workspace.CurrentCamera
		cam.CameraType = c.type
		cam.FieldOfView = c.fov
		cam.CFrame = c.cf
		cam.Focus = c.focus
		_G.__wheelLabCam = nil
	end
	return "clean"
end

return L
