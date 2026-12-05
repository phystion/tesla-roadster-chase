-- build/tools/model_lab.lua: Studio lab for the Roadster's model body (2026-10-20 "model" pass).
-- Edit mode only, through execute_luau:
--   local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/model_lab.lua", true))()
--   L.setup()            builds workspace._ModelLab: "NewCar" (src Visuals, real materials) at
--                        ORIGIN and "Probe" (same car, parts coloured by role) 16 studs to its right
--   L.view(name)         camera presets: front, rear, side, top, probeFront, probeRear, probeSide,
--                        probeTop, under, fp (driver's eye), fpLeft / fpRight (yoke turned)
--   L.night(on)          Lighting.ClockTime 23.5 / back to the value saved by setup
--   L.look(name)         the in-game "Day" / "Night" / "Dusk" / "Dawn" look (DayNightConfig)
--   L.setupBefore()      the previous car (backups/2026-10-20-model) 40 studs left: "before*" views
--   L.release()          clears the ScreenLock between capture sessions (do it every time)
--   L.cleanup()          removes the lab, restores Lighting, releases the ScreenLock
-- Visuals is loaded from src/ over the local file server (no script is created in the place).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local ws = workspace

local L = {}
local ORIGIN = Vector3.new(0, 800, 0)
L.ORIGIN = ORIGIN

-- Visuals and RoadsterGeometry straight from src/ (so unpushed edits to either show up).
local function loadVisuals()
	local geo = assert(loadstring(HS:GetAsync("http://127.0.0.1:58761/src/Shared/RoadsterGeometry.lua", true), "=RoadsterGeometry"))()
	local shared = setmetatable({}, { __index = function(_, k)
		if k == "WaitForChild" or k == "FindFirstChild" then
			return function(_, name)
				if name == "RoadsterGeometry" then return "SRC_GEOMETRY" end
				return RS.Shared:FindFirstChild(name)
			end
		end
		return (RS.Shared :: any)[k]
	end })
	local src = HS:GetAsync("http://127.0.0.1:58761/src/Shared/Visuals.lua", true)
	local fn = assert(loadstring(src, "=Visuals"))
	setfenv(fn, setmetatable({
		script = { Parent = shared },
		require = function(m) if m == "SRC_GEOMETRY" then return geo end return require(m) end,
	}, { __index = getfenv(0) }))
	return fn()
end

local ROLE_COLORS = {
	BodyPaint = Color3.fromRGB(200, 200, 200), BodyTrim = Color3.fromRGB(10, 10, 10), BodySatin = Color3.fromRGB(255, 140, 0),
	BodyUnder = Color3.fromRGB(255, 0, 255), BodyRoof = Color3.fromRGB(20, 40, 160), BodyGlass = Color3.fromRGB(0, 220, 255),
	BodyHeadliner = Color3.fromRGB(255, 230, 0), BodyCabin = Color3.fromRGB(120, 70, 30), BodyCabinMetal = Color3.fromRGB(0, 200, 60),
	BodyCarpet = Color3.fromRGB(120, 0, 200), BodyDoorCard = Color3.fromRGB(255, 120, 180), BodyUpholstery = Color3.fromRGB(255, 255, 255),
	BodyMirror = Color3.fromRGB(255, 0, 0), BodyHeadGlass = Color3.fromRGB(160, 255, 255), BodyHeadHousing = Color3.fromRGB(0, 60, 255),
	BodyHeadLens = Color3.fromRGB(255, 255, 120), BodyIndicator = Color3.fromRGB(150, 255, 0), BodyTailLens = Color3.fromRGB(255, 20, 20),
	BodyTailCorner = Color3.fromRGB(120, 0, 0), BodyReverseLens = Color3.fromRGB(0, 140, 140),
}

function L.setup(look)
	ws:SetAttribute("ScreenLock", "model")
	ws:SetAttribute("ScreenLockUntil", os.clock() + 300)
	if ws:GetAttribute("ModelLabClock") == nil then
		ws:SetAttribute("ModelLabClock", Lighting.ClockTime)
	end
	local Visuals = loadVisuals()
	local lab = ws:FindFirstChild("_ModelLab")
	if not lab then
		lab = Instance.new("Folder")
		lab.Name = "_ModelLab"
		lab.Parent = ws
	end
	for _, m in lab:GetChildren() do
		m:Destroy()
	end
	local plate = Instance.new("Part")
	plate.Name = "Ground"
	plate.Anchored = true
	plate.Size = Vector3.new(300, 1, 300)
	plate.CFrame = CFrame.new(ORIGIN - Vector3.new(0, 0.5, 0))
	plate.Material = Enum.Material.Asphalt
	plate.Color = Color3.fromRGB(62, 64, 68)
	plate.TopSurface = Enum.SurfaceType.Smooth
	plate.BottomSurface = Enum.SurfaceType.Smooth
	plate.Parent = lab
	local car = Visuals.createRoadster(lab, look or { Paint = "Silver", Interior = "Ivory" }, nil)
	car.Name = "NewCar"
	Visuals.place(car, CFrame.new(ORIGIN))
	Visuals.animate(car, 0.016, { speed = 0, steer = 0 })
	local probe = Visuals.createRoadster(lab, { Paint = "Silver" }, nil)
	probe.Name = "Probe"
	Visuals.place(probe, CFrame.new(ORIGIN + Vector3.new(16, 0, 0)))
	for _, p in probe:GetDescendants() do
		if p:IsA("BasePart") and ROLE_COLORS[p.Name] then
			p.Color = ROLE_COLORS[p.Name]
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0
			p.Transparency = if p.Name == "BodyGlass" then 0.55 else 0
		end
	end
	L.Visuals, L.car, L.probe = Visuals, car, probe
	_G.__ModelLab = L
	return car
end

-- The car as it was before the model pass (backups/2026-10-20-model/Visuals.lua), 40 studs to
-- the left of NewCar, for before / after shots from the same camera.
function L.setupBefore(look)
	local src = HS:GetAsync("http://127.0.0.1:58761/backups/2026-10-20-model/Visuals.lua", true)
	local fn = assert(loadstring(src, "=VisualsBefore"))
	setfenv(fn, setmetatable({ script = { Parent = RS.Shared } }, { __index = getfenv(0) }))
	local Old = fn()
	local lab = ws:FindFirstChild("_ModelLab")
	local old = lab and lab:FindFirstChild("BeforeCar")
	if old then
		old:Destroy()
	end
	local car = Old.createRoadster(lab, look or { Paint = "Silver", Interior = "Ivory" }, nil)
	car.Name = "BeforeCar"
	Old.place(car, CFrame.new(ORIGIN + Vector3.new(-40, 0, 0)))
	Old.animate(car, 0.016, { speed = 0, steer = 0 })
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
			d:Destroy() -- in game the player's character sits there instead
		end
	end
	L.Old, L.before = Old, car
	return car
end

local EYE = Vector3.new(-1.3, 3.45, 1.05)
local VIEWS = {
	-- the in-game chase camera at rest (CameraController: focus = chassis + 2.35 up, chassis
	-- 1.85 above the road, DIST 12.5 behind, HEIGHT 2.4 up, LOOK_AHEAD 10, FOV 70)
	chase = { Vector3.new(0, 6.6, 12.5), Vector3.new(0, 4.2, -10), 70 },
	-- the same camera cruising at ~85 mph (speed / top 0.56: DIST_AT_SPEED and FOV_SPEED added)
	chaseRun = { Vector3.new(0, 6.6, 14.46), Vector3.new(0, 4.2, -10), 80 },
	front = { Vector3.new(-9, 3.6, -12.5), Vector3.new(0, 1.7, 0), 42 },
	rear = { Vector3.new(-9, 3.8, 12.5), Vector3.new(0, 1.7, 0), 42 },
	side = { Vector3.new(-17, 2.3, 0), Vector3.new(0, 1.9, 0), 40 },
	top = { Vector3.new(0, 22, 0.01), Vector3.new(0, 1.5, 0), 45 },
	under = { Vector3.new(-12, 0.8, -6), Vector3.new(0, 0.6, 0), 40 },
	rearLow = { Vector3.new(-3, 1.6, 10), Vector3.new(0, 1.2, 6.5), 45 },
}
function L.view(name, extra)
	ws:SetAttribute("ScreenLockUntil", os.clock() + 300)
	local cam = ws.CurrentCamera
	local base = ORIGIN
	local probeView = string.sub(name, 1, 5) == "probe"
	if probeView then
		base = ORIGIN + Vector3.new(16, 0, 0)
		name = string.lower(string.sub(name, 6, 6)) .. string.sub(name, 7)
	elseif string.sub(name, 1, 6) == "before" then
		-- the previous procedural car (L.before), 40 studs to the left
		base = ORIGIN + Vector3.new(-40, 0, 0)
		name = string.lower(string.sub(name, 7, 7)) .. string.sub(name, 8)
	end
	if name == "fp" or name == "fpLeft" or name == "fpRight" then
		local car = L.car
		if name ~= "fp" and car and L.Visuals then
			L.Visuals.animate(car, 0.1, { speed = 0, steer = if name == "fpLeft" then -1 else 1 })
			for _ = 1, 30 do L.Visuals.animate(car, 0.1, { speed = 0, steer = if name == "fpLeft" then -1 else 1 }) end
		elseif car and L.Visuals then
			for _ = 1, 30 do L.Visuals.animate(car, 0.1, { speed = 0, steer = 0 }) end
		end
		local eye = CFrame.new(base + EYE) * CFrame.Angles(math.rad(-5) + (extra or 0), 0, 0)
		cam.CFrame = eye
		cam.Focus = eye * CFrame.new(0, 0, -6)
		cam.FieldOfView = 58
		return "fp"
	end
	local v = VIEWS[name]
	assert(v, "no view " .. tostring(name))
	cam.Focus = CFrame.new(base + v[2])
	cam.CFrame = CFrame.lookAt(base + v[1], base + v[2])
	cam.FieldOfView = v[3]
	return name
end

-- Give the screen back between capture sessions (the ScreenLock setup / view take).
function L.release()
	if ws:GetAttribute("ScreenLock") == "model" then
		ws:SetAttribute("ScreenLock", nil)
		ws:SetAttribute("ScreenLockUntil", nil)
	end
	return "released"
end

function L.night(on)
	if on then
		Lighting.ClockTime = 23.5
	else
		Lighting.ClockTime = ws:GetAttribute("ModelLabClock") or 14
	end
	local car = L.car
	if car and L.Visuals then
		L.Visuals.animate(car, 0.016, { speed = 0, steer = 0 })
	end
	return Lighting.ClockTime
end

-- The in-game looks in edit mode: DayNightConfig.Looks[name] ("Day", "Night", "Dusk", "Dawn")
-- on Lighting and the first Atmosphere / BloomEffect / SunRaysEffect / ColorCorrectionEffect,
-- the way DayNightController plays them at runtime. The first call saves what it touches and
-- L.cleanup() puts it back.
local LOOK_CLOCK = { Day = 13.5, Night = 23.5, Dusk = 18.9, Dawn = 6.6 }
local LOOK_TARGET = { Atmosphere = "Atmosphere", Bloom = "BloomEffect", SunRays = "SunRaysEffect", ColorCorrection = "ColorCorrectionEffect" }
-- kept in _G so reloading this module never re-saves values a previous L.look already changed
local savedLook = _G.__ModelLabSavedLook
function L.look(name)
	local DNC = require(RS.Shared.DayNightConfig)
	local look = assert(DNC.Looks[name], "no look " .. tostring(name))
	local targets = { Lighting = Lighting }
	for key, class in LOOK_TARGET do
		targets[key] = Lighting:FindFirstChildOfClass(class)
	end
	if not savedLook then
		savedLook = { { inst = Lighting, props = { ClockTime = Lighting.ClockTime } } }
		_G.__ModelLabSavedLook = savedLook
		for key, inst in targets do
			if inst and look[key] then
				local props = {}
				for k in look[key] do
					props[k] = (inst :: any)[k]
				end
				table.insert(savedLook, { inst = inst, props = props })
			end
		end
	end
	for key, inst in targets do
		if inst and look[key] then
			for k, v in look[key] do
				(inst :: any)[k] = v
			end
		end
	end
	Lighting.ClockTime = LOOK_CLOCK[name] or Lighting.ClockTime
	for _, car in { L.car, L.before } do
		local V = if car == L.before then L.Old else L.Visuals
		if car and V then
			V.animate(car, 0.016, { speed = 0, steer = 0 })
		end
	end
	return name
end

function L.cleanup()
	local lab = ws:FindFirstChild("_ModelLab")
	if lab then
		lab:Destroy()
	end
	if savedLook then
		for _, s in savedLook do
			for k, v in s.props do
				(s.inst :: any)[k] = v
			end
		end
		savedLook = nil
		_G.__ModelLabSavedLook = nil
	end
	local clock = ws:GetAttribute("ModelLabClock")
	if clock then
		Lighting.ClockTime = clock
		ws:SetAttribute("ModelLabClock", nil)
	end
	if ws:GetAttribute("ScreenLock") == "model" then
		ws:SetAttribute("ScreenLock", nil)
	end
	_G.__ModelLab = nil
	return "clean"
end

return L
