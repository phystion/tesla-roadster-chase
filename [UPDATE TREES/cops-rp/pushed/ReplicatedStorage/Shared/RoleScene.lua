--!strict
--[[
	RoleScene (COPS RP, local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06; never in the live game until the user says so): the
	background of the cop / thief pick screen (UI/RolePick; user: "after pressing play cop and thief need to be in a new background -> no
	music. improve ui to look more like the title screen and cop is not a tesla roadster its a cop car").
	The police car (Shared/CopCarBody: the car cops drive, its light bar flashing) and your own Roadster in your look, parked side by side
	in front of the Police HQ downtown at night (CopsConfig.Scene; DayNightConfig.Overrides.RolePick), filmed from low in front of them:
	the police car on the left of the screen, the Roadster on the right. A slow sideways sway, no cuts, no shake; a hovered side
	(focus) eases the view a little toward its car and brightens the light over it. No sounds of its own, and the world's sounds fade out
	while it runs (Shared/WorldQuiet, the lobby showcase's numbers); every other car, the traffic, the police and every character are
	hidden on this client (Shared/LocalHide, ShowcaseConfig.Hide) and put back on stop. Client only, nothing replicates.
	Since the third change (user, 2026-11-06: "make the ui choise centered also have some backdrop of something when choosing like either
	camera in like a location or something or even a high view of the city") the scene is CopsConfig.Scene.Mode: "City" = no cars, a high
	view of the city at night, the camera circling slowly round it (CopsConfig.Scene.City; the city streamed in round its centre); "Cars"
	= the cars at the HQ as above. Sounds, hiding and the look are the same in both.
	  local s = RoleScene.new({ visuals =, config =, camera =, look = attrs, fx = fn(model, attrs), setLook = fn(name?) })
	  s:start() -> boolean   (yields: streaming, building; draws the first frame before it returns)
	  s:focus("Cop" | "Thief" | nil)
	  s:stop()               (everything back; the cars leave the workspace)
	  s:destroy()
	  s:state()              (tests)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CopsConfig = require(script.Parent:WaitForChild("CopsConfig"))
local CopCarBody = require(script.Parent:WaitForChild("CopCarBody"))
local PoliceCar = require(script.Parent:WaitForChild("PoliceCar"))

local RoleScene = {}
RoleScene.__index = RoleScene

local V3, CF = Vector3.new, CFrame.new
local S = CopsConfig.Scene

-- The camera at `eye` whose ray through screen point (sx, sy) (fractions of the half width / height from the centre, + = right / up)
-- hits `aim`, with no roll (the lobby showcase's framing, exact for any screen shape / FOV).
local function framed(eye: Vector3, aim: Vector3, sx: number, sy: number, fov: number, aspect: number): CFrame
	local w = aim - eye
	if w.Magnitude < 1e-4 then
		return CF(eye)
	end
	w = w.Unit
	local tv = math.tan(math.rad(fov) / 2)
	local d = V3(sx * tv * aspect, sy * tv, -1).Unit
	local A = math.sqrt(d.Y * d.Y + d.Z * d.Z)
	local phi = math.atan2(d.Z, d.Y)
	local c = math.acos(math.clamp(w.Y / A, -1, 1))
	local plain = math.asin(math.clamp(w.Y, -1, 1))
	local p1, p2 = -c - phi, c - phi
	p1 = (p1 + math.pi) % (2 * math.pi) - math.pi
	p2 = (p2 + math.pi) % (2 * math.pi) - math.pi
	local p = if math.abs(p1 - plain) <= math.abs(p2 - plain) then p1 else p2
	local v = CFrame.Angles(p, 0, 0):VectorToWorldSpace(d)
	local yaw = math.atan2(w.X, w.Z) - math.atan2(v.X, v.Z)
	return CF(eye) * CFrame.fromEulerAnglesYXZ(p, yaw, 0)
end

function RoleScene.new(opts: any)
	local self = setmetatable({}, RoleScene)
	opts = opts or {}
	self.visuals = opts.visuals
	self.config = opts.config or {}
	self.camera = opts.camera or workspace.CurrentCamera
	self.look = opts.look or {}
	self.fx = opts.fx
	self.setLook = opts.setLook
	self.bindName = "RoadsterRoleScene" .. tostring(math.random(1, 1e9))
	self.running = false
	self.built = false
	self.focusSide = nil
	self.focusK = { Cop = 0, Thief = 0 }
	return self
end

-- The lot's top surface (its CFrame, the top at Y 0), or the fallback while it isn't streamed in.
function RoleScene:_base(): CFrame
	local cur: Instance? = workspace:FindFirstChild("Map")
	for _, n in S.part do
		cur = cur and cur:FindFirstChild(n)
	end
	local cf = if cur and cur:IsA("BasePart") then cur.CFrame * CF(0, cur.Size.Y / 2, 0) else S.fallback * CF(0, 0.5, 0)
	local _, yaw = cf:ToOrientation()
	return CF(cf.Position) * CFrame.fromEulerAnglesYXZ(0, yaw, 0)
end

-- A car's ground frame: at (x, z) in the lot's space, on the ground found under it, nose toward `yaw`.
function RoleScene:_spot(base: CFrame, s: any): CFrame
	local p = base:PointToWorldSpace(V3(s.x, 0, s.z))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { map, workspace.Terrain } else { workspace.Terrain }
	local hit = workspace:Raycast(p + V3(0, 12, 0), V3(0, -40, 0), params)
	if hit then
		p = V3(p.X, hit.Position.Y, p.Z)
	end
	local _, baseYaw = base:ToOrientation()
	return CF(p) * CFrame.fromEulerAnglesYXZ(0, baseYaw + math.rad(s.yaw), 0)
end

function RoleScene:_vis(name: string, ...: any): any
	local f = self.visuals and self.visuals[name]
	if type(f) ~= "function" then
		return nil
	end
	local ok, r = pcall(f, ...)
	return if ok then r else nil
end

-- A light over a car (an invisible part, its SpotLight pointing down).
local function overhead(folder: Instance, at: Vector3): SpotLight
	local p = Instance.new("Part")
	p.Name = "SceneLight"
	p.Size = V3(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.CFrame = CF(at + V3(0, S.spot.height, 0))
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = S.spot.angle
	l.Range = S.spot.range
	l.Brightness = S.spot.brightness
	l.Color = Color3.fromRGB(255, 244, 228)
	l.Shadows = false
	l.Parent = p
	p.Parent = folder
	return l
end

function RoleScene:_build(): boolean
	if self.built then
		return true
	end
	if self.building then
		-- (PLAY while RolePick.prepare's build is still running: wait for that one, never a second set of cars)
		local t0 = os.clock()
		while self.building and os.clock() - t0 < 15 do
			task.wait()
		end
		return self.built
	end
	self.building = true
	local ok, result = pcall(self._make, self)
	self.building = false
	if not ok then
		error(result, 0)
	end
	return result == true
end

local function cityMode(): boolean
	return S.Mode == "City" and type(S.City) == "table"
end

function RoleScene:_make(): boolean
	local player = Players.LocalPlayer
	if cityMode() then
		-- no cars: the city round the centre streamed in (your character may be far away), an empty folder
		if player then
			pcall(player.RequestStreamAroundAsync, player, S.City.centre, 4)
		end
		local folder = Instance.new("Folder")
		folder.Name = "RoadsterRoleScene"
		self.folder = folder
		self.city = true
		self.built = true
		return true
	end
	local base = self:_base()
	if player then
		pcall(player.RequestStreamAroundAsync, player, base:PointToWorldSpace(V3(S.cop.x, 0, (S.cop.z + S.thief.z) / 2)), 4)
	end
	base = self:_base() -- (the lot may have streamed in meanwhile)
	self.base = base
	local folder = Instance.new("Folder")
	folder.Name = "RoadsterRoleScene"
	self.folder = folder
	-- your Roadster (no driver; nothing of it collides, is touched or queried)
	local car = self.visuals and self.visuals.createRoadster and self:_vis("createRoadster", folder, self.look, self.config)
	if car then
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				if string.sub(d.Name, 1, 6) == "Driver" then
					d:Destroy()
				else
					d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
				end
			end
		end
		self:_vis("setPlate", car, player and player.Name or "")
		self:_vis("setFlight", car, false, 0)
		self.car = car
	end
	-- the police car (the car cops drive)
	local cop = CopCarBody.create(folder)
	if cop then
		for _, d in cop:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
		self.cop = cop
	end
	if not car and not cop then
		folder:Destroy()
		self.folder = nil
		return false
	end
	self.copCF = self:_spot(base, S.cop)
	self.carCF = self:_spot(base, S.thief)
	self.copLight = overhead(folder, self.copCF.Position)
	self.carLight = overhead(folder, self.carCF.Position)
	self.built = true
	return true
end

-- The cars where they belong (and their own looks for the current Lighting).
function RoleScene:_park()
	if self.car and self.carCF then
		self:_vis("place", self.car, self.carCF)
		self:_vis("animate", self.car, 0, { speed = 0, steer = 0, thrust = 0, time = 0, height = 0 })
	end
	if self.cop and self.copCF then
		PoliceCar.place(self.cop, self.copCF)
	end
	if self.fx then
		if self.car then
			pcall(self.fx, self.car, self.look)
		end
		if self.cop then
			pcall(self.fx, self.cop, self.look) -- (CosmeticFxController draws only the cop car's effects: glow, trail)
		end
	end
end

function RoleScene:focus(side: string?)
	self.focusSide = if side == "Cop" or side == "Thief" then side else nil
end

-- The city: the camera on its circle round the centre, `angle` degrees round (0 = from +Z, the south), the centre framed above the
-- middle of the screen; the city kept streamed in.
function RoleScene:_cityFrame(dt: number)
	local C = S.City
	local cam = self.camera
	local t = os.clock()
	local a = math.rad(C.start + (t - (self.t0 or t)) * C.speed)
	local eye = C.centre + V3(math.sin(a) * C.radius, C.height, math.cos(a) * C.radius)
	local aim = C.centre + V3(0, C.aimY, 0)
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 1 then vp.X / vp.Y else 16 / 9
	local fov = math.deg(2 * math.atan(math.tan(math.rad(C.hfov) / 2) / aspect))
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = framed(eye, aim, 0, C.sy, fov, aspect)
	cam.FieldOfView = fov
	self.angle = math.deg(a) % 360
	if self.hider then
		self.hider:step(200)
	end
	if t >= (self.restreamAt or 0) then
		self.restreamAt = t + S.restream
		local player = Players.LocalPlayer
		if player then
			task.spawn(function()
				pcall(player.RequestStreamAroundAsync, player, C.centre, 1)
			end)
		end
	end
end

function RoleScene:_frame(dt: number)
	if self.city then
		self:_cityFrame(dt)
		return
	end
	local base = self.base :: CFrame
	local cam = self.camera
	local t = os.clock()
	-- the hovered side: its weight eases in, the other's out
	local k = math.clamp(dt * S.focus.rate, 0, 1)
	for _, side in { "Cop", "Thief" } do
		local want = if self.focusSide == side then 1 else 0
		self.focusK[side] += (want - self.focusK[side]) * k
	end
	local eye = base:PointToWorldSpace(S.eye)
	local aim = base:PointToWorldSpace(S.aim)
	-- toward the hovered car (flat)
	for side, w in self.focusK do
		local carCF = if side == "Cop" then self.copCF else self.carCF
		if carCF and w > 1e-3 then
			local d = carCF.Position - aim
			d = V3(d.X, 0, d.Z)
			if d.Magnitude > 1e-3 then
				aim += d.Unit * S.focus.shift * w
			end
		end
	end
	-- a slow sideways sway (along the view's right)
	local fwd = aim - eye
	local right = V3(-fwd.Z, 0, fwd.X)
	if right.Magnitude > 1e-3 then
		eye += right.Unit * (math.sin(t * 2 * math.pi / S.drift.period) * S.drift.amount)
	end
	local vp = cam.ViewportSize
	local aspect = if vp.Y > 1 then vp.X / vp.Y else 16 / 9
	local fov = math.deg(2 * math.atan(math.tan(math.rad(S.hfov) / 2) / aspect))
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = framed(eye, aim, 0, S.sy, fov, aspect)
	cam.FieldOfView = fov
	-- the cars: the light bar flashes; the Roadster's lamps follow the clock, its galaxy paint drifts
	if self.cop then
		PoliceCar.animate(self.cop, dt, { speed = 0, steer = 0, chasing = true, near = true, time = t, height = 0 })
	end
	if self.car then
		self:_vis("animate", self.car, dt, { speed = 0, steer = 0, thrust = 0, time = t, height = 0, wingDeploy = true })
		self:_vis("driftGalaxy", self.car)
	end
	if self.copLight then
		self.copLight.Brightness = S.spot.brightness + (S.spot.lit - S.spot.brightness) * self.focusK.Cop
	end
	if self.carLight then
		self.carLight.Brightness = S.spot.brightness + (S.spot.lit - S.spot.brightness) * self.focusK.Thief
	end
	if self.hider then
		self.hider:step(200)
	end
	-- keep the lot streamed in (your character may be far away)
	if t >= (self.restreamAt or 0) then
		self.restreamAt = t + S.restream
		local player = Players.LocalPlayer
		if player and self.copCF then
			local p = self.copCF.Position
			task.spawn(function()
				pcall(player.RequestStreamAroundAsync, player, p, 1)
			end)
		end
	end
end

function RoleScene:_hide(on: boolean)
	if on then
		if self.hider then
			return
		end
		local okH, LocalHide = pcall(function()
			return require(script.Parent:FindFirstChild("LocalHide") :: any)
		end)
		local okC, SC = pcall(function()
			return require(script.Parent:FindFirstChild("ShowcaseConfig") :: any)
		end)
		if not okH or type(LocalHide) ~= "table" then
			return
		end
		local H = if okC and type(SC) == "table" and SC.Hide then SC.Hide else { workspace = { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "Wrecks" }, characters = true }
		local h = LocalHide.new()
		self.hider = h
		for _, name in H.workspace or {} do
			h:watch(workspace, name)
		end
		for _, name in H.camera or {} do
			h:watch(self.camera, name)
		end
		if H.characters then
			h:characters()
		end
	elseif self.hider then
		local h = self.hider
		self.hider = nil
		h:restore()
	end
end

-- The world's sounds out while it runs (the lobby showcase's fade numbers).
function RoleScene:_quiet(on: boolean, instant: boolean?)
	if on then
		if not self.quiet then
			local okQ, WorldQuiet = pcall(function()
				return require(script.Parent:FindFirstChild("WorldQuiet") :: any)
			end)
			local okC, SC = pcall(function()
				return require(script.Parent:FindFirstChild("ShowcaseConfig") :: any)
			end)
			if not okQ or type(WorldQuiet) ~= "table" then
				return
			end
			local Q = if okC and type(SC) == "table" and SC.Quiet then SC.Quiet else { fadeOut = 0.4, fadeIn = 1 }
			self.quiet = WorldQuiet.new({ fadeOut = Q.fadeOut, fadeIn = Q.fadeIn })
		end
		self.quiet:start()
	elseif self.quiet then
		self.quiet:stop(instant)
	end
end

function RoleScene:start(): boolean
	if self.running then
		return true
	end
	self:_quiet(true)
	local ok, built = pcall(self._build, self)
	if not ok or not built then
		if not ok then
			warn("[RoleScene] build: " .. tostring(built))
		end
		self:_quiet(false)
		return false
	end
	if self.setLook then
		pcall(self.setLook, S.look) -- night, before the cars' lamps read the clock
	end
	self.folder.Parent = workspace
	self:_park()
	self:_hide(true)
	self.running = true
	self.t0 = os.clock() -- (the city's circle starts at City.start each time)
	self.restreamAt = os.clock() + S.restream
	self:_frame(0) -- the camera is in place before anything shows
	RunService:BindToRenderStep(self.bindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local okF, err = pcall(self._frame, self, math.clamp(dt, 0, 1 / 15))
		if not okF and not self.warned then
			self.warned = true
			warn("[RoleScene] " .. tostring(err))
		end
	end)
	return true
end

function RoleScene:stop()
	if self.running then
		self.running = false
		pcall(RunService.UnbindFromRenderStep, RunService, self.bindName)
	end
	self:_hide(false)
	self:_quiet(false)
	if self.setLook then
		pcall(self.setLook, nil) -- the world's own look on this very frame
	end
	if self.folder then
		self.folder.Parent = nil
	end
end

function RoleScene:destroy()
	self:stop()
	self:_quiet(false, true)
	if self.folder then
		self.folder:Destroy()
	end
	self.folder, self.car, self.cop, self.built, self.city = nil, nil, nil, false, nil
end

function RoleScene:state(): any
	return {
		running = self.running,
		built = self.built,
		mode = if self.city then "City" else "Cars",
		angle = self.angle,
		car = self.car ~= nil,
		cop = self.cop ~= nil,
		focus = self.focusSide,
		copAt = self.copCF and self.copCF.Position,
		carAt = self.carCF and self.carCF.Position,
		hidden = self.hider and self.hider:count() or 0,
		quiet = self.quiet and self.quiet:state() or nil,
	}
end

return RoleScene
