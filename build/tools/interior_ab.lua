-- build/tools/interior_ab.lua (interior agent, 2026-10-25): edit-mode A/B of the parts cabin vs the
-- mesh cabin (main: "is the blender version more optimized, or the initial model"). Same body, same
-- look, cars built by src Visuals; the mesh cabin from assets/interior/*.obj (EditableMesh templates).
-- Through execute_luau, one step per call (tell main while the lab exists; clean up in the stretch):
--   local A = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/interior_ab.lua", true))()
--   A.memory()            -> per-tag MB snapshot (Stats)
--   A.build(variant, n)   -> builds n cars ("parts" | "mesh") in workspace._InteriorLab (grid at y 800)
--   A.counts()            -> per car: instances by class, whole car and cabin (Detail parts)
--   A.show(variant)       -> parents that variant's cars, unparents the other
--   A.measure(view, frames, animate) -> camera "fp" | "tp"; averages over `frames`: frame dt, render
--                            CPU / GPU ms, scene triangles / draw calls; animate = steer + move every car
--   A.weldTest()          -> whether welded cabin parts follow a root CFrame write in edit mode
--   A.destroy(variant), A.cleanup()
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local ws = workspace
local BASE = "http://127.0.0.1:58761/"
local A = _G.__InteriorAB or {}
_G.__InteriorAB = A
local ORIGIN = Vector3.new(0, 800, 0)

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

local function lab()
	local f = ws:FindFirstChild("_InteriorLab")
	if not f then
		f = Instance.new("Folder")
		f.Name = "_InteriorLab"
		f.Parent = ws
	end
	return f
end

function A.memory()
	local out = { total = Stats:GetTotalMemoryUsageMb(), instances = Stats.InstanceCount }
	for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
		local v = Stats:GetMemoryUsageMbForTag(tag)
		if v > 0 then out[tag.Name] = math.floor(v * 1000 + 0.5) / 1000 end
	end
	return out
end

local function slot(i)
	local col, row = (i - 1) % 5, (i - 1) // 5
	return CFrame.new(ORIGIN + Vector3.new((col - 2) * 9, 0, -row * 20))
end

function A.build(variant, n)
	A.V = A.V or loadVisuals()
	local V = A.V
	if variant == "mesh" then
		if not A.tpl then
			local I = loadstring(HS:GetAsync(BASE .. "build/tools/interior_mesh_upload.lua", true))()
			A.tpl = I.templates()
		end
		V.debugCabinTemplates(A.tpl)
	else
		V.debugCabinTemplates(nil)
	end
	A.cars = A.cars or {}
	A.cars[variant] = {}
	local folder = lab()
	local t0 = os.clock()
	for i = 1, n do
		local car = V.createRoadster(nil, { Paint = "Silver", Interior = "Ivory" }, nil)
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then d:Destroy() end -- as in game
		end
		car.Name = variant .. i
		V.place(car, slot(i))
		V.animate(car, 0.016, { speed = 0, steer = 0 })
		car.Parent = folder
		A.cars[variant][i] = car
	end
	V.debugCabinTemplates(nil)
	return { variant = variant, n = n, buildMsPerCar = (os.clock() - t0) * 1000 / n, mode = A.cars[variant][1]:GetAttribute("CabinMode") }
end

local function classCounts(list)
	local c = { total = 0 }
	for _, d in list do
		c.total += 1
		c[d.ClassName] = (c[d.ClassName] or 0) + 1
	end
	return c
end

function A.counts()
	local out = {}
	for variant, cars in A.cars or {} do
		local car = cars[1]
		local all, cabin = car:GetDescendants(), {}
		for _, p in car:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Detail") == true then
				cabin[#cabin + 1] = p
				for _, d in p:GetDescendants() do cabin[#cabin + 1] = d end
			end
		end
		out[variant] = { car = classCounts(all), cabin = classCounts(cabin) }
	end
	return out
end

function A.show(variant)
	local folder = lab()
	for v, cars in A.cars or {} do
		for _, car in cars do
			car.Parent = if v == variant then folder else nil
		end
	end
	return variant
end

function A.destroy(variant)
	for _, car in (A.cars or {})[variant] or {} do car:Destroy() end
	if A.cars then A.cars[variant] = nil end
	return variant
end

-- the cabins hidden (LocalTransparencyModifier) or shown, to read the scene triangles they add
function A.cabinVisible(variant, on)
	for _, car in A.cars[variant] do
		for _, p in car:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Detail") == true then
				p.LocalTransparencyModifier = if on then 0 else 1
			end
		end
	end
	return on
end

local VIEW = {
	-- inside car 3 (the middle of the front row) at the driver's eye, looking along the grid
	fp = function() return CFrame.new(ORIGIN + Vector3.new(-1.3, 3.45, 1.05)) * CFrame.Angles(math.rad(-5), 0, 0), 68 end,
	-- the chase camera behind the front row, every car in view
	tp = function() return CFrame.lookAt(ORIGIN + Vector3.new(0, 6.6, 14), ORIGIN + Vector3.new(0, 2, -14)), 70 end,
}

function A.measure(view, frames, animate)
	local owner, untilT = ws:GetAttribute("ScreenLock"), ws:GetAttribute("ScreenLockUntil") or 0
	if owner and owner ~= "interior" and os.clock() < untilT then return "busy " .. tostring(owner) end
	ws:SetAttribute("ScreenLock", "interior")
	ws:SetAttribute("ScreenLockUntil", os.clock() + 60)
	local cam = ws.CurrentCamera
	local cf, fov = VIEW[view]()
	cam.CFrame = cf
	cam.Focus = cf * CFrame.new(0, 0, -8)
	cam.FieldOfView = fov
	local cars = {}
	for _, list in A.cars do
		for _, car in list do
			if car.Parent then cars[#cars + 1] = car end
		end
	end
	for _ = 1, 15 do Run.Heartbeat:Wait() end
	local sum = { dt = 0, cpu = 0, gpu = 0, tris = 0, draws = 0, shadowTris = 0, lua = 0 }
	local dts = {}
	local t = 0
	for f = 1, frames do
		local dt = Run.Heartbeat:Wait()
		t += dt
		if animate then
			local c0 = os.clock()
			local steer = math.sin(t * 3)
			for i, car in cars do
				A.V.animate(car, dt, { speed = 0, steer = steer })
				-- move the whole car a little (welded parts follow their root in game; here PivotTo)
				A.V.place(car, slot(i) * CFrame.new(0, 0, math.sin(t * 2 + i) * 0.5))
			end
			sum.lua += (os.clock() - c0) * 1000
		end
		sum.dt += dt * 1000
		dts[f] = dt * 1000
		sum.cpu += Stats.RenderCPUFrameTime * 1000
		sum.gpu += Stats.RenderGPUFrameTime * 1000
		sum.tris += Stats.SceneTriangleCount
		sum.draws += Stats.SceneDrawcallCount
		sum.shadowTris += Stats.ShadowsTriangleCount
	end
	table.sort(dts)
	local out = { view = view, cars = #cars, frames = frames, animate = animate == true }
	for k, v in sum do out[k] = math.floor(v / frames * 1000 + 0.5) / 1000 end
	out.dtP50 = math.floor(dts[math.ceil(frames * 0.5)] * 100 + 0.5) / 100
	out.dtP95 = math.floor(dts[math.ceil(frames * 0.95)] * 100 + 0.5) / 100
	return out
end

-- Render stats in edit mode: the viewport only re-renders when something changes, so the camera is
-- nudged 0.001 studs every frame while Stats is sampled (settle s, then sample s).
local RVIEWS = {
	tp = function() return CFrame.lookAt(ORIGIN + Vector3.new(0, 6.6, 14), ORIGIN + Vector3.new(0, 2, -14)), 70 end,
	fp = function() return CFrame.new(ORIGIN + Vector3.new(-1.3, 3.45, 1.05)) * CFrame.Angles(math.rad(-5), 0, 0), 68 end,
}
function A.render(view, variant, cabinOn, settle, seconds)
	ws:SetAttribute("ScreenLock", "interior")
	ws:SetAttribute("ScreenLockUntil", os.clock() + 60)
	A.show(variant)
	A.cabinVisible(variant, cabinOn ~= false)
	local cam = ws.CurrentCamera
	local base, fov = RVIEWS[view]()
	cam.FieldOfView = fov
	local t0, k, n = os.clock(), 0, 0
	local s = { tris = 0, draws = 0, cpu = 0, gpu = 0 }
	while os.clock() - t0 < settle + seconds do
		k += 1
		local cf = base * CFrame.new((k % 2) * 0.001, 0, 0)
		cam.CFrame = cf
		cam.Focus = cf * CFrame.new(0, 0, -8)
		task.wait()
		if os.clock() - t0 >= settle then
			n += 1
			s.tris += Stats.SceneTriangleCount
			s.draws += Stats.SceneDrawcallCount
			s.cpu += Stats.RenderCPUFrameTime * 1000
			s.gpu += Stats.RenderGPUFrameTime * 1000
		end
	end
	A.cabinVisible(variant, true)
	for key, v in s do s[key] = math.floor(v / n * 100 + 0.5) / 100 end
	s.samples = n
	return s
end

-- Lua-side cost per frame for every car of a variant (parented or not): Visuals.animate with the
-- steering changing every frame (writes the yoke welds), and moving each car (edit mode: PivotTo,
-- which moves every part: the cost scales with the part count like the assembly update in game).
function A.cpu(variant, frames)
	local cars = A.cars[variant]
	local V = A.V
	local t0 = os.clock()
	for f = 1, frames do
		local steer = math.sin(f * 0.2)
		for _, car in cars do
			V.animate(car, 0.016, { speed = 0, steer = steer })
		end
	end
	local animMs = (os.clock() - t0) * 1000 / frames
	t0 = os.clock()
	for f = 1, frames do
		for i, car in cars do
			V.place(car, slot(i) * CFrame.new(0, 0, (f % 2) * 0.01))
		end
	end
	local moveMs = (os.clock() - t0) * 1000 / frames
	for i, car in cars do V.place(car, slot(i)) end
	return { variant = variant, cars = #cars, animateMsPerFrame = math.floor(animMs * 1000 + 0.5) / 1000,
		moveMsPerFrame = math.floor(moveMs * 1000 + 0.5) / 1000 }
end

-- In edit mode, does a cabin part follow its anchored root when the root's CFrame is written?
function A.weldTest()
	local car = (A.cars.mesh or A.cars.parts)[1]
	local root = car.PrimaryPart
	local p
	for _, c in car:GetChildren() do
		if c:IsA("BasePart") and c:GetAttribute("Detail") == true then p = c break end
	end
	local before = p.Position
	root.CFrame = root.CFrame * CFrame.new(0, 0, 3)
	Run.Heartbeat:Wait()
	local moved = (p.Position - before).Magnitude
	root.CFrame = root.CFrame * CFrame.new(0, 0, -3)
	Run.Heartbeat:Wait()
	return { partFollowedRootBy = moved }
end

function A.cleanup()
	local f = ws:FindFirstChild("_InteriorLab")
	if f then f:Destroy() end
	for _, list in (A.cars or {}) do
		for _, car in list do car:Destroy() end
	end
	A.cars, A.tpl = nil, nil
	if A.V then A.V.debugCabinTemplates(nil) end
	_G.__CabinEditables = nil
	_G.__InteriorAB = nil
	if ws:GetAttribute("ScreenLock") == "interior" then
		ws:SetAttribute("ScreenLock", nil)
		ws:SetAttribute("ScreenLockUntil", nil)
	end
	game:GetService("ChangeHistoryService"):SetWaypoint("Interior A/B removed")
	return "clean"
end

return A
