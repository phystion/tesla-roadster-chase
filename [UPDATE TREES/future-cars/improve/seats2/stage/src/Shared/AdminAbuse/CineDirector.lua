--!strict
-- CineDirector: plays the Admin Abuse cinematic on this client (user: "An animation where the black bars fade from top to
-- bottom. Then an animation plays ..."). The film is a pure function of the time since its first frame: a frame is drawn from
-- CineShots by pose(t). It starts at once: the screen fades to black as the street builds behind it, black until it's there, then t = 0 on this
-- client's own clock (user: "why 10s, make it no delay"), so a slow device sees all of it, a little later. Self-contained: its street
-- is far off the map and built here, so it looks the same wherever the player is and whatever has streamed in. The world stays as it
-- is; the server holds the player's car (Lib/AdminFreeze), this keeps the rest of the client out of the way and puts every
-- single thing back in restore(), which runs whatever happens.
-- 2026-11-13: WHICH film is a table (Shared/AdminAbuse/CineFilms, its header lists every field): its shots, voices, sounds, clock, look, who and
-- what to build, its named hero paths, and hooks of its own (build / assets / settle / frame / restore). Everything here that read the one film's
-- modules reads self.film; a film that has no cruisers, no chief, no crash gets none of them built or posed. For a film's hooks:
--   d.film, d.folder (everything the film builds; destroyed in restore), d.props (a Folder in it for the film's own props: preloaded with the
--   rest), d.car (the Roadster: Visuals.place(d.car, cf)), d.heroCF (where it is this frame, nil = hidden), d.driver / d.friend, d.people[name]
--   (standing people: posed by a shot's people[name]), d.rigs[name] (every rig by name: a voice row's `who` moves its mouth), d.civ[name] =
--   { model } (street cars), d.cops[i], d.base (the map's (0, 0, 0)), d.origin (this shot's place = d.base * Shots.placeCF(shot.place)),
--   d.stage, d.audio (d.audio.sounds[name], d.audio.folder), d.subtitle, d.flashFx (the screen's ColorCorrection).
--   local d = Director.new({ id =, film = Films.get(name)?, onDone = fn })   then d:run() (yields until its end)
--   d:stop()                                                 the admin's STOP
--   Director.debugBuild() / d:pose(t)                        tests: a frame at time t, no clock running

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GameConfig = require(Shared:WaitForChild("Config"))
local Visuals = require(Shared:WaitForChild("Visuals"))
local BodyKits = require(Shared:WaitForChild("BodyKits")) -- SEATS 2026-11-24: the film car's seats (BodyKits.seat)
local PoliceCar = require(Shared:WaitForChild("PoliceCar"))
local WorldQuiet = require(Shared:WaitForChild("WorldQuiet"))
local DayNightConfig = require(Shared:WaitForChild("DayNightConfig")) :: any

local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local Films = require(AA:WaitForChild("CineFilms"))
local Clips = require(AA:WaitForChild("CineClips"))
local Stage = require(AA:WaitForChild("CineStage"))
local Rig = require(AA:WaitForChild("CineRig"))
local Cast = require(AA:WaitForChild("CineCast"))
local Fx = require(AA:WaitForChild("CineFx"))
local Audio = require(AA:WaitForChild("CineAudio"))

local player = Players.LocalPlayer

local Director = {}
Director.__index = Director

local BIND = "AdminAbuseCinematic"
local HIDDEN = CFrame.new(0, -400, 0) -- stage-local: under the ground plate
local GLOW_RED, GLOW_BLUE = Color3.fromRGB(255, 44, 44), Color3.fromRGB(60, 100, 255) -- the police lights on the people outside
local GLOW_SWAY = 2 -- s: red to blue and back, where a shot's light doesn't flash (fx.glowSteady)
local GLOW_STEADY = 0.54 -- its brightness there (the flashing averaged 0.675 x strobeFace: 0.47 to 0.61 in those shots)
local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

-- Catmull-Rom through numeric keys { t, a, b, c, ... }: out holds the values at u.
local function sampleKeys(keys: { any }, u: number, out: { number }): { number }
	local n = #keys
	local width = #keys[1]
	for i = width + 1, 8 do
		out[i] = nil
	end
	if u <= keys[1][1] then
		for i = 2, width do
			out[i] = keys[1][i] or 0
		end
		return out
	end
	if u >= keys[n][1] then
		for i = 2, width do
			out[i] = keys[n][i] or 0
		end
		return out
	end
	local j = 1
	while keys[j + 1][1] < u do
		j += 1
	end
	local k1, k2 = keys[j], keys[j + 1]
	local k0, k3 = keys[j - 1] or k1, keys[j + 2] or k2
	local x = (u - k1[1]) / math.max(1e-4, k2[1] - k1[1])
	local x2, x3 = x * x, x * x * x
	for i = 2, width do
		local p0, p1, p2, p3 = k0[i] or 0, k1[i] or 0, k2[i] or 0, k3[i] or 0
		out[i] = 0.5 * (2 * p1 + (p2 - p0) * x + (2 * p0 - 5 * p1 + 4 * p2 - p3) * x2 + (3 * p1 - p0 - 3 * p2 + p3) * x3)
	end
	return out
end

local function carPose(keys: { any }, u: number, buf: { number }): CFrame
	sampleKeys(keys, u, buf)
	-- keys: t, x, z, yaw, y?, pitch?, roll?
	return CF(buf[2], buf[5] or 0, buf[3]) * CFrame.Angles(0, RAD(buf[4]), 0) * CFrame.Angles(RAD(buf[6] or 0), 0, RAD(buf[7] or 0))
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

---------------------------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------------------------
local function noCollide(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
end

local function flareAt(self: any, part: BasePart, pos: Vector3, color: Color3, size: number, on: boolean): ParticleEmitter
	local a = Instance.new("Attachment")
	a.Position = pos
	a.Parent = part
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Flare"
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Size = NumberSequence.new(size)
	pe.Transparency = NumberSequence.new(0.25)
	pe.Lifetime = NumberRange.new(0.1, 0.14)
	pe.Rate = 26
	pe.Speed = NumberRange.new(0, 0)
	pe.LockedToPart = true
	pe.ZOffset = 1
	pe.Enabled = on
	pe.Parent = a
	table.insert(self.flareSizes, { pe, size })
	return pe
end

local function rearEmitter(part: BasePart, pos: Vector3, kind: string): ParticleEmitter
	local a = Instance.new("Attachment")
	a.Position = pos
	a.Parent = part
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 0
	pe.Rotation = NumberRange.new(0, 360)
	if kind == "smoke" then
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(104, 112, 130))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2), NumberSequenceKeypoint.new(1, 11) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.9, 1.5)
		pe.Speed = NumberRange.new(2, 6)
		pe.SpreadAngle = Vector2.new(40, 40)
		pe.RotSpeed = NumberRange.new(-40, 40)
		pe.LightInfluence = 0.6
	else
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0.04) })
		pe.Lifetime = NumberRange.new(0.2, 0.5)
		pe.Speed = NumberRange.new(16, 42)
		pe.SpreadAngle = Vector2.new(50, 18)
		pe.Acceleration = V3(0, -60, 0)
	end
	pe.Parent = a
	return pe
end

-- The headlight / tail light flares; both are bright on the film, not on the game's own car.
local function dressHero(self: any, car: Model)
	local root = car.PrimaryPart :: BasePart
	self.heroFlares = {
		flareAt(self, root, V3(-2.5, 2.05, -7.2), Color3.fromRGB(255, 244, 226), 1.8, true),
		flareAt(self, root, V3(2.5, 2.05, -7.2), Color3.fromRGB(255, 244, 226), 1.8, true),
		flareAt(self, root, V3(-2.8, 2.3, 7.3), Color3.fromRGB(255, 50, 44), 1, true),
		flareAt(self, root, V3(2.8, 2.3, 7.3), Color3.fromRGB(255, 50, 44), 1, true),
	}
	self.heroFlareSizes = { 1.8, 1.8, 1, 1 }
	-- the car's own lamps: at their game strength they burn the film's wet road white
	for _, l in car:GetDescendants() do
		if l:IsA("SpotLight") or l:IsA("SurfaceLight") or l:IsA("PointLight") then
			l.Brightness *= Config.Cine.HeroLights
		end
	end
	self.heroSmoke = { rearEmitter(root, V3(-3.2, 0.4, 4.9), "smoke"), rearEmitter(root, V3(3.2, 0.4, 4.9), "smoke") }
	self.heroSparks = { rearEmitter(root, V3(-2.2, 0.3, -2), "sparks"), rearEmitter(root, V3(2.2, 0.3, 2), "sparks") }
	-- BOOST, in the car's own jet colour (the game's flames only burn on cars in workspace.Cars)
	local item = GameConfig.findCosmetic("BoostColor", self.look and self.look.BoostColor) or GameConfig.defaultItem("BoostColor")
	local c = item and item.color
	local tint = if typeof(c) == "Color3" then c elseif type(c) == "table" and c[1] then Color3.fromRGB(c[1], c[2], c[3]) else Color3.fromRGB(112, 223, 255)
	if tint:ToHex() == Color3.fromRGB(112, 223, 255):ToHex() then
		tint = Color3.fromRGB(130, 190, 255) -- Ice: the game's afterburner blue
	end
	self.boost = Fx.boost(car, tint)
	-- the cabin's light: lamps sweeping over, police lights through the back glass
	local lp = Instance.new("Part")
	lp.Name = "CabinLight"
	lp.Size = V3(0.2, 0.2, 0.2)
	lp.Transparency = 1
	lp.CanCollide, lp.CanQuery, lp.CanTouch, lp.Massless, lp.CastShadow = false, false, false, true, false
	lp.CFrame = root.CFrame * CF(0, 3.2, 0.2)
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = root, lp, CF(0, 3.2, 0.2)
	w.Parent = lp
	lp.Parent = car
	local l = Instance.new("PointLight")
	l.Range = 8
	l.Brightness = 0
	l.Shadows = false
	l.Parent = lp
	self.cabin = l
	-- the police behind: through the back glass, so red and blue catch hair and shoulders, not faces
	local bp = Instance.new("Part")
	bp.Name = "CabinBack"
	bp.Size = V3(0.2, 0.2, 0.2)
	bp.Transparency = 1
	bp.CanCollide, bp.CanQuery, bp.CanTouch, bp.Massless, bp.CastShadow = false, false, false, true, false
	bp.CFrame = root.CFrame * CF(0, 3.6, 3.3)
	local bw = Instance.new("Weld")
	bw.Part0, bw.Part1, bw.C0 = root, bp, CF(0, 3.6, 3.3)
	bw.Parent = bp
	bp.Parent = car
	local bl = Instance.new("PointLight")
	bl.Range = 7
	bl.Brightness = 0
	bl.Shadows = false
	bl.Parent = bp
	self.cabinBack = bl
	-- the police ahead: through the windscreen, on their faces
	local af = Instance.new("Part")
	af.Name = "CabinFront"
	af.Size = V3(0.2, 0.2, 0.2)
	af.Transparency = 1
	af.CanCollide, af.CanQuery, af.CanTouch, af.Massless, af.CastShadow = false, false, false, true, false
	af.CFrame = root.CFrame * CF(0, 3.5, -2.2)
	local aw = Instance.new("Weld")
	aw.Part0, aw.Part1, aw.C0 = root, af, CF(0, 3.5, -2.2)
	aw.Parent = af
	af.Parent = car
	local al = Instance.new("PointLight")
	al.Range = 7
	al.Brightness = 0
	al.Shadows = false
	al.Enabled = false
	al.Parent = af
	self.cabinFront = al
	local fp = Instance.new("Part")
	fp.Name = "HeroFill"
	fp.Anchored = true
	fp.Size = V3(0.2, 0.2, 0.2)
	fp.Transparency = 1
	fp.CanCollide, fp.CanQuery, fp.CanTouch, fp.CastShadow = false, false, false, false
	fp.Parent = self.folder
	self.heroFillPart = fp
	local out = Instance.new("PointLight")
	out.Range = 34
	out.Brightness = 0
	out.Color = Color3.fromRGB(216, 226, 255)
	out.Shadows = false
	out.Enabled = false
	out.Parent = fp
	self.heroFill = out
end

local function dressCop(self: any, cop: Model)
	local root = cop.PrimaryPart :: BasePart
	-- the bar's own lenses aren't Neon (the game's rule): for the film, a flare each side
	local sum = { Red = Vector3.zero, Blue = Vector3.zero }
	local n = { Red = 0, Blue = 0 }
	for _, d in cop:GetDescendants() do
		if d:IsA("BasePart") then
			local k = d:GetAttribute("Lens")
			if k == "Red" or k == "Blue" then
				sum[k] += root.CFrame:PointToObjectSpace(d.Position)
				n[k] += 1
			end
		end
	end
	local info = {
		model = cop,
		smokeE = { rearEmitter(root, V3(-3, 0.4, 5), "smoke"), rearEmitter(root, V3(3, 0.4, 5), "smoke") },
		sparkE = { rearEmitter(root, V3(0, 0.3, -3), "sparks"), rearEmitter(root, V3(0, 0.3, 3), "sparks") },
		red = if n.Red > 0 then flareAt(self, root, sum.Red / n.Red, Color3.fromRGB(255, 40, 40), 4.5, false) else nil,
		blue = if n.Blue > 0 then flareAt(self, root, sum.Blue / n.Blue, Color3.fromRGB(60, 110, 255), 4.5, false) else nil,
		head = { flareAt(self, root, V3(-2.6, 2, -7.4), Color3.fromRGB(255, 248, 235), 2.2, true), flareAt(self, root, V3(2.6, 2, -7.4), Color3.fromRGB(255, 248, 235), 2.2, true) },
		shown = true,
		last = nil :: Vector3?,
	}
	table.insert(self.cops, info)
end

-- A film's own hook (film.build / assets / settle / frame / restore), if it has one: an error in it is a warning, once per hook, and the film
-- goes on. Answers what the hook returned.
local function hook(self: any, name: string, ...: any): any
	local fn = self.film[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, out = pcall(fn, self, ...)
	if not ok then
		self.hookWarned = self.hookWarned or {}
		if not self.hookWarned[name] then
			self.hookWarned[name] = true
			warn("[AdminCine] film " .. tostring(self.film.name) .. " " .. name .. ":", out)
		end
		return nil
	end
	return out
end

function Director.new(opts: any): any
	local self = setmetatable({}, Director) :: any
	self.id = opts.id
	self.onDone = opts.onDone
	self.film = opts.film or Films.get() -- (2026-11-13: none given = the chase, as before)
	self.cops = {}
	self.flareSizes = {}
	self.civ = {}
	self.people = {}
	self.rigs = {} -- every rig by name (driver, friend, the people, what a film's build adds): a voice row's `who` moves its mouth
	self.buf = {}
	self.camBuf = {}
	self.chaseBuf = {}
	self.state = "new"
	self.shotIndex = 0
	self.lastT = nil
	return self
end

-- Everything for the film: nothing is shown yet. Yields (a little at a time) and may take a few seconds on a slow device.
function Director:prepare()
	local prepareFrom = os.clock()
	self.timing = { from = prepareFrom } -- (11-06) where the black's time goes: one line in the log as the picture opens
	local film = self.film
	local Shots = film.Shots
	local cast, cars = film.cast or {}, film.cars or {}
	if math.abs(film.Length - Shots.Length) > 0.01 then
		warn("[AdminCine] Config.Cine.Length", film.Length, "isn't the film's length", Shots.Length)
	end
	if Shots.naturalWindows then
		local want, have = Shots.naturalWindows(film.Voices or {}), film.Natural or {}
		local same = #want == #have
		for i, w in want do
			same = same and have[i] ~= nil and math.abs(have[i][1] - w[1]) < 0.01 and math.abs(have[i][2] - w[2]) < 0.01
		end
		if not same then
			warn("[AdminCine] Config.Cine.Natural isn't the chief's lines' shots:", game:GetService("HttpService"):JSONEncode(want))
		end
	end
	-- the map's own coordinates, far off the map: the copy of its streets stands here (Stage), a shot's place is relative to this
	local origin = CF(Config.Cine.StageAt)
	self.base = origin
	self.origin = origin
	self.stage = Stage.build(origin, Shots, film.stage)
	self.timing.stage = os.clock() - prepareFrom -- (the film's streets: copied by the server, sent to every client when the film is ordered)
	local f = Instance.new("Folder")
	f.Name = "AdminAbuseCast"
	f.Parent = workspace
	self.folder = f
	-- a film's own props (film.build puts them here): in the cast's folder, so they're downloaded with it and go with it
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = f
	self.props = props
	-- the player's own car, in their look
	local UI = require(player.PlayerScripts:WaitForChild("UI"):WaitForChild("UIController")) :: any
	local look = GameConfig.lookAttributes(UI.profile and UI.profile.equipped)
	self.look = look
	local car = Visuals.createRoadster(f, look, GameConfig)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
			d:Destroy()
		end
	end
	noCollide(car)
	pcall(Visuals.setPlate, car, player.Name)
	self.car = car
	dressHero(self, car)
	Visuals.place(car, origin * HIDDEN)
	-- the star that twinkles on it as it goes (a shot's fx.twinkle: the bye's last beat)
	self.twinkle = Fx.twinkle(f)
	-- the yoke (Visuals' cabin: YokeSoft's weld, the one that turns with the steering; the rest of the yoke rides on it): Shots.YokePull slides it
	-- toward the driver along its own axis in the pull close-up. The axis in the weld's Part0 space, from Visuals' yoke frame (20 degrees back).
	local yokePart = car:FindFirstChild("YokeSoft", true)
	local yw = yokePart and yokePart:FindFirstChildOfClass("Weld")
	if yw and yw.Part0 then
		local rel = car:GetPivot():ToObjectSpace(yw.Part0.CFrame)
		local axisCar = -(CFrame.Angles(math.rad(-20), 0, 0)).LookVector
		self.yoke = { weld = yw, base = yw.C0, axis = rel:VectorToObjectSpace(axisCar), now = 0 }
	end
	task.wait()
	-- the game's own FLY jets on the film's car (the garage turntable's way)
	pcall(function()
		self.exhaust = require(player.PlayerScripts:WaitForChild("Controllers"):WaitForChild("ExhaustFxController"))
	end)
	-- cruisers: as many as the film has (the chase: three whole, the barricade is close up); one model each, moved shot to shot
	for _ = 1, cars.cops or 0 do
		local cop = PoliceCar.create(f, { siren = false })
		if cop then
			noCollide(cop)
			dressCop(self, cop)
			PoliceCar.place(cop, origin * HIDDEN)
		end
		task.wait()
	end
	-- street cars
	local function street(name: string, kind: string, colorName: Color3)
		local ok, m = pcall(Visuals.createTraffic, f, kind)
		if ok and m then
			noCollide(m)
			pcall(function()
				local best, bestD = 1, math.huge
				for i, c in GameConfig.TrafficColors do
					local col = if typeof(c) == "Color3" then c else Color3.fromRGB(c[1], c[2], c[3])
					local d = math.abs(col.R - colorName.R) + math.abs(col.G - colorName.G) + math.abs(col.B - colorName.B)
					if d < bestD then
						best, bestD = i, d
					end
				end
				Visuals.setTrafficColor(m, best)
			end)
			Visuals.place(m, origin * HIDDEN)
			self.civ[name] = { model = m }
		end
		task.wait()
	end
	for _, row in cars.street or {} do
		street(row[1], row[2], row[3])
	end
	-- the people, all five at once (11-06, user: "also takes way too long to load"): each is its own avatar download from Roblox, and one after
	-- another they added up; now they're fetched side by side and the black waits for the slowest, at most Cine.CastWait s (one that isn't
	-- there by then is left out of the film, as a failed one always was)
	local castFrom = os.clock()
	local pending = 0
	local closed = false
	local function job(fn: () -> ())
		pending += 1
		task.spawn(function()
			local ok, err = pcall(fn)
			if not ok then
				warn("[AdminCine] cast:", err)
			end
			pending -= 1
		end)
	end
	local function keep(rig: any): any
		if closed and rig and rig.model then
			rig.model:Destroy() -- came after the black stopped waiting for it
			return nil
		end
		return rig
	end
	-- (who: the film's cast. The chase: the driver, the friend, the chief and two officers)
	if cast.driver then
		job(function()
			local me = Rig.fromUser(player.UserId) or Rig.fromCharacter(player)
			if me then
				self.driver = keep(Cast.seated(me, f, false, origin * HIDDEN, BodyKits.seat(look.Body, false))) -- SEATS 2026-11-24: + the car's seat
				self.rigs.driver = self.driver
			end
		end)
	end
	-- SEATS2 2026-11-24: a one-seat car (BodyKits.hasPassenger false) has no seat for the friend: the film runs without them, as it
	-- always has when the friend's avatar fails to load
	if cast.friend and BodyKits.hasPassenger(look.Body) then
		job(function()
			self.friendPick = Cast.pickFriend()
			local fm = if self.friendPick then Rig.fromUser(self.friendPick) else nil
			if not fm then
				fm = Cast.standIn()
			end
			if fm then
				self.friend = keep(Cast.seated(fm, f, true, origin * HIDDEN, BodyKits.seat(look.Body, true))) -- SEATS 2026-11-24: + the car's seat
				self.rigs.friend = self.friend
			end
		end)
	end
	for _, row in cast.people or {} do
		job(function()
			local make = row.make
			local rig = if type(make) == "function" then make(f, self) elseif make == "chief" then Cast.chief(f) else Cast.officer(f, row.look)
			rig = keep(rig)
			self.people[row.name] = rig
			self.rigs[row.name] = rig
		end)
	end
	local castBy = os.clock() + (Config.Cine.CastWait or 10)
	while pending > 0 and os.clock() < castBy and not self.stopped do
		task.wait(0.05)
	end
	closed = true
	self.timing.cast = os.clock() - castFrom
	for _, rig in self.people do
		rig:place(origin * HIDDEN)
	end
	-- the lights on the people outside: the police lights round them, a soft light on their faces (shots move both: fx.glowAt, fillAt)
	local function lightPart(name: string): Part
		local g = Instance.new("Part")
		g.Name = name
		g.Anchored = true
		g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = false, false, false, false
		g.Transparency = 1
		g.Size = V3(0.2, 0.2, 0.2)
		g.CFrame = origin * CF(-2, 7, -708)
		g.Parent = f
		return g
	end
	self.glowPart = lightPart("PoliceGlow")
	self.fillPart = lightPart("FaceFill")
	self.glow = Instance.new("PointLight")
	self.glow.Range = 34
	self.glow.Brightness = 0
	self.glow.Shadows = false
	self.glow.Parent = self.glowPart
	self.fill = Instance.new("PointLight")
	self.fill.Range = 26
	self.fill.Brightness = 0
	self.fill.Color = Color3.fromRGB(255, 232, 210)
	self.fill.Shadows = false
	self.fill.Parent = self.fillPart
	-- sound
	self.audio = Audio.new(look, film)
	self.audio:prepare()
	-- the film's own things (film.build: props into self.props, more rigs, more cars), before the downloads so they're fetched with the rest
	hook(self, "build")
	-- Everything it draws and plays with, downloaded before the black opens (user 11-06: "assets dont fully load in animation keep screen black until it
	-- fully loads"): the street, the cars, the people (clothes, faces, hair), the materials, the flames and the sounds, each root whole (PreloadAsync
	-- fetches every kind under it: meshes, textures, clothes, surface looks, particles, sounds), then the download queue quiet for a moment. It used to
	-- fetch only the meshes and decals and give up after 5 s, so clothes, faces and hair could come in during the film. At most until Cine.LoadBy s from
	-- the press: a device still downloading then starts with what it has (ReadyLimit, a little later, would give up on the film).
	local roots = { f } :: { any }
	if self.stage.folder then
		table.insert(roots, self.stage.folder)
	end
	if self.stage.set then
		table.insert(roots, self.stage.set)
	end
	if self.audio.folder then
		table.insert(roots, self.audio.folder)
	end
	if self.boost then
		for _, e in self.boost.list do
			table.insert(roots, e)
		end
	end
	table.insert(roots, game:GetService("MaterialService"))
	-- (and what the film itself names: film.assets, instances or content ids)
	local more = hook(self, "assets")
	if type(more) == "table" then
		for _, a in more do
			table.insert(roots, a)
		end
	end
	local loadBy = prepareFrom + (Config.Cine.LoadBy or 20)
	local done, fetched, failed = false, 0, 0
	local downloadFrom = os.clock()
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(roots, function(_, status)
				if status == Enum.AssetFetchStatus.Success then
					fetched += 1
				else
					failed += 1
				end
			end)
		end)
		done = true
	end)
	while not done and os.clock() < loadBy do
		task.wait(0.1)
	end
	self.timing.downloads = os.clock() - downloadFrom
	-- then the download queue quiet for a moment (what the film's own list doesn't name). That queue is the whole game's, and a busy game
	-- (traffic, the police, other players) may never let it go quiet: at most Cine.QuietMax s of this (11-06; it could run to LoadBy)
	local quiet = 0
	local quietFrom = os.clock()
	local quietBy = math.min(loadBy, quietFrom + (Config.Cine.QuietMax or 1))
	while quiet < 0.3 and os.clock() < quietBy do
		quiet = if ContentProvider.RequestQueueSize == 0 then quiet + 0.05 else 0
		task.wait(0.05)
	end
	self.timing.quiet = os.clock() - quietFrom
	self.timing.files, self.timing.failed = fetched + failed, failed
	self.preloaded = fetched + failed
	self.preloadFailed = failed
	self.preloadDone = done
	self.prepareSeconds = os.clock() - prepareFrom
	if not done then
		warn(string.format("[AdminCine] still downloading after %.1f s: %d fetched, the film starts with what it has", os.clock() - prepareFrom, fetched))
	end
	self.state = "ready"
end

---------------------------------------------------------------------------------------------
-- The way in (user: "make it fade black then smooth out like cc-jaws to the black bars on top and bottom", "cc jaws black bars are straight not spiked"): at the press
-- the whole screen fades to black, no bars; the world is swapped behind that; on the film's first frame the black splits along a straight line across the middle and
-- the two halves ease out to the top and bottom. The bars: solid black, hard edged, at one place from then on (user: "make black bars solid for cinematic and fade
-- in and fade out"). The way out is the way in backwards (user: "close the same way"): on the last shot the bars come back in until they meet; the world is put back
-- behind that black; the black fades away over the game, no bars.
-- The subtitle lives in the bottom one on every screen (user: "the text from the cinematic will be in the bottom cinematic bar").
---------------------------------------------------------------------------------------------
local function buildBars(self: any)
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local g = Instance.new("ScreenGui")
	g.Name = "AdminCineBars"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.DisplayOrder = 95
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function black(name: string, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = g
		return f
	end
	self.barTop = black("Top", 5)
	self.barBottom = black("Bottom", 5)
	self.barBottom.AnchorPoint = Vector2.new(0, 1)
	self.barBottom.Position = UDim2.fromScale(0, 1)
	self.jawX = 1 -- at rest until the screen's black
	self.veil = black("Veil", 7) -- over everything, the subtitle too
	self.veil.Size = UDim2.fromScale(1, 1)
	-- the subtitle: in the bottom bar (_fitScreen sizes and places it)
	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.BackgroundTransparency = 1
	sub.AnchorPoint = Vector2.new(0.5, 0.5)
	sub.Font = Enum.Font.BuilderSansBold
	sub.TextColor3 = Color3.fromRGB(245, 245, 240)
	sub.TextWrapped = true
	sub.Text = ""
	sub.ZIndex = 6
	sub.Parent = g
	self.subtitle = sub
	g.Parent = pg
	self.barsGui = g
	self:_fitScreen()
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_fitScreen()
	end)
end

-- The bars at x: 0 shut, meeting in the middle .. 1 at rest.
function Director:_jaws(x: number)
	if self.jawX == x then
		return
	end
	self.jawX = x
	local edge = Config.jawEdge(self.barShare, x)
	self.barTop.Size = UDim2.fromScale(1, edge)
	self.barBottom.Size = UDim2.fromScale(1, edge)
end

-- The picture is 2.39:1 where that leaves bars the subtitle fits in, wider where it doesn't (phones); the bars take the rest. fovK makes
-- the lens match, so the picture's height shows exactly what the 16:9 master's does (a shot's fov is the master's): a tall screen has
-- wide bars, not a cropped face, and a phone sees the same picture with a little more at its sides.
function Director:_fitScreen()
	local g = self.barsGui
	if not g then
		return
	end
	local size = g.AbsoluteSize
	local bar, fovK, textSize = Config.filmShape(size.X, size.Y)
	self.barShare, self.fovK = bar, fovK
	-- (the bars are sized on the screen, wherever they are on their way)
	local x = self.jawX
	self.jawX = nil
	self:_jaws(x)
	if self.subtitle then
		self.subtitle.Position = UDim2.fromScale(0.5, 1 - bar * 0.5)
		self.subtitle.Size = UDim2.new(0.9, 0, 0, math.floor(bar * size.Y))
		self.subtitle.TextSize = textSize
	end
end

-- bars, veil: 0 not there .. 1 solid black
local function setCurtain(self: any, bars: number, veil: number)
	if self.barTop then
		self.barTop.BackgroundTransparency = 1 - bars
		self.barBottom.BackgroundTransparency = 1 - bars
		self.veil.BackgroundTransparency = 1 - veil
	end
end

---------------------------------------------------------------------------------------------
-- A frame
---------------------------------------------------------------------------------------------
local function scaleFlares(self: any, k: number)
	if self.flareK == k then
		return
	end
	self.flareK = k
	for _, row in self.flareSizes do
		row[1].Size = NumberSequence.new(row[2] * k)
	end
end

local function setRate(list: { ParticleEmitter }?, rate: number)
	if list then
		for _, pe in list do
			if pe.Rate ~= rate then
				pe.Rate = rate
			end
		end
	end
end

-- A clip by name: the film's own (film.Clips) first, then CineClips.
local function clipOf(self: any, name: string): any
	local own = self.film.Clips
	return (own and own[name]) or Clips[name]
end

function Director:_placeHero(shot: any, t: number, u: number): CFrame?
	local h = shot.hero
	if shot.heroTo and u >= shot.heroTo then
		return nil
	end
	local origin = self.origin
	local pose: CFrame? = nil
	if type(h) == "string" then
		-- a path of the film's own, by name (the chase: "flip" / "land", one curve across the flip's shots)
		local path = self.film.paths and self.film.paths[h]
		if path then
			pose = path(t, u, shot)
		end
	elseif h then
		pose = carPose(h, u, self.buf)
	end
	return if pose then origin * pose else nil
end

-- Moves a car to a key pose and reads its speed and steer from the last frame.
local function motion(prev: any, cf: CFrame, dt: number): (number, number)
	local speed, steer = 0, 0
	if prev.cf and dt > 0 then
		local d = cf.Position - prev.cf.Position
		speed = d:Dot(-cf.LookVector) / dt
		local look0, look1 = prev.cf.LookVector, cf.LookVector
		local yawRate = math.atan2(look0:Cross(look1).Y, look0:Dot(look1)) / dt
		steer = math.clamp(-yawRate * 1.1, -1, 1)
	end
	prev.cf = cf
	return speed, steer
end

-- The game's FLY jets on the film's car: on for the flip and the fly-off.
function Director:_setJets(on: boolean)
	if on == (self.jetsOn == true) then
		return
	end
	self.jetsOn = on
	if self.exhaust then
		self.exhaust.display(if on then self.car else nil, if self.look then self.look.BoostColor else nil)
	else
		Visuals.setFlight(self.car, on, false)
	end
end

function Director:_frameCars(shot: any, t: number, u: number, dt: number, newShot: boolean)
	local origin = self.origin
	local fx = shot.fx or {}
	-- the Roadster
	local heroCF = self:_placeHero(shot, t, u)
	self.heroCF = heroCF
	if newShot then
		self.heroPrev = {}
	end
	local car = self.car
	if heroCF then
		local speed, steer = motion(self.heroPrev, heroCF, dt)
		Visuals.place(car, heroCF)
		local height = heroCF.Position.Y - origin.Position.Y
		self:_setJets(fx.jets == true or (fx.jetsTo ~= nil and u < fx.jetsTo) or (fx.jetsFrom ~= nil and u >= fx.jetsFrom))
		if self.boost then
			local on = false
			for _, w in fx.boostAt or {} do
				if u >= w[1] and u < w[2] then
					on = true
				end
			end
			self.boost:set(on)
		end
		Visuals.animate(car, dt, { speed = speed, steer = steer, time = t, height = height, thrust = 1, wingDeploy = true, brake = false })
		local smokeRate = fx.smoke or 0
		local sparkRate = fx.sparks or 0
		if fx.sparksAt and u >= fx.sparksAt[1] and u < fx.sparksAt[1] + fx.sparksAt[2] then
			sparkRate = 34
		end
		if fx.smokeAt and u >= fx.smokeAt[1] and u < fx.smokeAt[1] + fx.smokeAt[2] then
			smokeRate = 50
		end
		setRate(self.heroSmoke, smokeRate)
		setRate(self.heroSparks, sparkRate)
	elseif self.heroShown ~= false then
		Visuals.place(car, origin * HIDDEN)
		setRate(self.heroSmoke, 0)
		setRate(self.heroSparks, 0)
		self:_setJets(false)
		if self.boost then
			self.boost:set(false)
		end
	end
	-- (the car taken away in the middle of a shot, heroTo: the two in it go with it)
	local justHidden = heroCF == nil and self.heroShown ~= false
	self.heroShown = heroCF ~= nil
	-- the people in it
	if heroCF then
		for _, who in { { self.driver, "driver" }, { self.friend, "friend" } } do
			local rig, key = who[1], who[2]
			if rig then
				local clipName = shot.rigs and shot.rigs[key]
				if clipName then
					rig:play(clipOf(self, clipName), u)
				end
				-- a head never goes up through the roof (user 11-06: "When the car is in air and we see the 2 lose gravity, they clip though the
				-- ceiling fix that"): a clip lifts someone (the float, the slam's start) only as far as their own room under the glass (CineCast:
				-- rig.room, measured seated; none until it's measured)
				local room = rig.room or 0
				if rig.offset.Y > room then
					rig.offset = CF(rig.offset.X, room, rig.offset.Z)
				end
				rig:blink(t)
				rig:place(heroCF * rig.seat)
			end
		end
	elseif newShot or justHidden then
		if self.driver then
			self.driver:place(origin * HIDDEN)
		end
		if self.friend then
			self.friend:place(origin * HIDDEN)
		end
	end
	-- cruisers
	local phase = math.floor(t * 8) % 8
	for i, info in self.cops do
		local keys = shot.cops and shot.cops[i]
		if keys then
			if newShot then
				info.prev = {}
			end
			local cf = origin * carPose(keys, u, self.buf)
			local speed, steer = motion(info.prev or {}, cf, dt)
			PoliceCar.place(info.model, cf)
			-- where the police light round the people doesn't flash (fx.glowSteady: the chief's scene), nothing blinks behind them either: each
			-- cruiser's bar held on one colour, the odd ones red, the even ones blue (user 11-06, after the light on him stopped flashing: "when the
			-- guy pulls out his phone his roblox model still flashes - should not happen": these flares and bars blink right behind his head)
			local steady = fx.glowSteady == true
			local barTime = if steady then (if i % 2 == 1 then 0 else 0.5) else t
			PoliceCar.animate(info.model, dt, { speed = speed, steer = steer, chasing = not fx.copsCalm, time = barTime, near = true, height = 0 })
			local redOn, blueOn = phase == 0 or phase == 2, phase == 4 or phase == 6
			if steady then
				redOn, blueOn = i % 2 == 1, i % 2 == 0
			end
			if fx.copsCalm then
				redOn, blueOn = false, false
			end
			-- the first cruiser's tyres and the crash
			local smokeOn, sparksOn = false, false
			if i == 1 then
				local a, b = fx.cop1Smoke, fx.cop1Sparks
				smokeOn = a ~= nil and u >= a[1] and u < a[2]
				sparksOn = b ~= nil and u >= b[1] and u < b[2]
			end
			setRate(info.smokeE, if smokeOn then 46 else 0)
			setRate(info.sparkE, if sparksOn then 44 else 0)
			if info.red and info.red.Enabled ~= redOn then
				info.red.Enabled = redOn
			end
			if info.blue and info.blue.Enabled ~= blueOn then
				info.blue.Enabled = blueOn
			end
			info.shown = true
		elseif info.shown then
			info.shown = false
			setRate(info.smokeE, 0)
			setRate(info.sparkE, 0)
			PoliceCar.place(info.model, origin * HIDDEN)
			PoliceCar.animate(info.model, 0, { speed = 0, steer = 0, chasing = false, time = t, near = false })
			if info.red then
				info.red.Enabled = false
			end
			if info.blue then
				info.blue.Enabled = false
			end
		end
	end
	-- street cars
	for name, info in self.civ do
		local keys = shot.civ and shot.civ[name]
		if keys then
			Visuals.place(info.model, origin * carPose(keys, u, self.buf))
			info.shown = true
		elseif info.shown then
			info.shown = false
			Visuals.place(info.model, origin * HIDDEN)
		end
	end
	-- people standing about
	for name, rig in self.people do
		local keys = shot.people and shot.people[name]
		if keys then
			local clipName = shot.rigs and shot.rigs[name]
			if clipName then
				rig:play(clipOf(self, clipName), u)
			end
			rig:blink(t)
			sampleKeys(keys, u, self.buf)
			rig:place(origin * CF(self.buf[2], rig.standY, self.buf[3]) * CFrame.Angles(0, RAD(self.buf[4]), 0))
			rig.wasShown = true
		elseif rig.wasShown then
			rig.wasShown = false
			rig:place(origin * HIDDEN)
		end
	end
end

function Director:_frameCamera(shot: any, t: number, u: number)
	local cam = workspace.CurrentCamera
	local b = sampleKeys(shot.cam, u, self.camBuf)
	local origin = self.origin
	local eye, at
	if shot.camChase and self.heroCF then
		-- the game's own camera: behind the car, along the way it was heading a moment ago, so a car going sideways shows its side.
		-- Keys here: back, up, ahead, lookUp, lag, roll, fov.
		local lagged = carPose(shot.hero, math.max(0, u - b[6]), self.chaseBuf)
		local look = origin:VectorToWorldSpace(lagged.LookVector)
		local flat = V3(look.X, 0, look.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else V3(0, 0, -1)
		local p = (self.heroCF :: CFrame).Position
		eye = p - flat * b[2] + V3(0, b[3], 0)
		at = p + flat * b[4] + V3(0, b[5], 0)
	elseif shot.camIn and self.heroCF then
		local heroCF = self.heroCF :: CFrame
		-- from that person's head, whatever their size
		local rig = shot.camHead and self[shot.camHead]
		local base = if rig and rig.headAt then rig.headAt else Vector3.zero
		eye = heroCF * (base + V3(b[2], b[3], b[4]))
		at = heroCF * (base + V3(b[5], b[6], b[7]))
	elseif shot.camRide and self.heroCF then
		local p = (self.heroCF :: CFrame).Position
		eye = p + V3(b[2], b[3], b[4])
		at = p + V3(b[5], b[6], b[7])
	elseif shot.camFace and self.people[shot.camFace] then
		-- close on someone standing (the gasp, 11-06): keys in their own frame from their head at rest (x to their right, y up, z behind them), so
		-- it's framed on them whatever their size; their head's own moves (the clip) show against it
		local rig = self.people[shot.camFace]
		local frame = rig.root.CFrame
		local head = rig.headRest or V3(0, 1.5, 0)
		eye = frame * (head + V3(b[2], b[3], b[4]))
		at = frame * (head + V3(b[5], b[6], b[7]))
	else
		eye = origin * V3(b[2], b[3], b[4])
		at = origin * V3(b[5], b[6], b[7])
	end
	local up = if shot.camIn and self.heroCF then (self.heroCF :: CFrame).UpVector else V3(0, 1, 0)
	local cf = CFrame.lookAt(eye, at, up)
	if shot.camChase then
		cf *= CFrame.Angles(0, 0, RAD(b[7]))
	end
	-- a jolt (the crash, the landing), gone in under a second
	local fx = shot.fx or {}
	if fx.jolt then
		local since = u - (fx.joltAt or 0)
		if since >= 0 then
			local k = math.exp(-5 * since) * fx.jolt
			cf *= CFrame.Angles(0.05 * k * math.sin(since * 37), 0.03 * k * math.sin(since * 29), 0.03 * k * math.sin(since * 23))
		end
	elseif shot.camIn then
		-- a hand on the camera, hardly there
		cf *= CFrame.Angles(0.0016 * math.sin(t * 2.7), 0.0016 * math.sin(t * 2.1 + 1), 0)
	end
	-- the master's lens through this screen's shape
	local fov = 2 * math.deg(math.atan(math.tan(RAD(b[8]) / 2) * (self.fovK or 1)))
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.Focus = CF(at)
	cam.FieldOfView = fov
	return cf, fov
end

-- The star that twinkles on the Roadster as it goes (a shot's fx.twinkle = { at, len, size, near }: the bye's last beat, user 11-06). It sits on the
-- line from the lens to the car, `near` studs out, so on screen it's on the speck whatever the car's distance, and clear of the haze; `size` of the
-- picture's height across at its biggest. Fired once in the shot, cleared at the next cut. (The car itself goes at the shot's heroTo, under it.)
-- The line to the car is clear (the car's seen), but a lamp or a signal arm can stand beside it: where one would cut into the star, it goes further
-- out along the line (TWINKLE_OUT), as big on screen.
local TWINKLE_OUT = { 1, 1.7, 2.6, 3.8, 0.6 }
function Director:_frameTwinkle(shot: any, u: number, newShot: boolean, camCF: CFrame, fov: number)
	local tw = self.twinkle
	if not tw then
		return
	end
	if newShot then
		tw:clear()
		self.twinkled = nil
		self.twinkleNear = nil
	end
	local spec = shot.fx and shot.fx.twinkle
	if not spec then
		return
	end
	local heroCF = self.heroCF
	local to = if heroCF then heroCF.Position - camCF.Position else nil
	local dir = if to and to.Magnitude > 1e-3 then to.Unit else nil
	local across = spec.size * 2 * math.tan(RAD(fov) / 2) -- studs across per stud out
	if self.twinkled ~= self.shotIndex and u >= spec.at and u < spec.at + spec.len then
		self.twinkled = self.shotIndex
		local base = spec.near or 120
		local near = base
		if dir then
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { self.folder }
			for _, k in TWINKLE_OUT do
				local d = base * k
				local clear = true
				for _, p in workspace:GetPartBoundsInRadius(camCF.Position + dir * d, across * d * 0.45, params) do
					if p.Transparency < 0.95 then
						clear = false
						break
					end
				end
				if clear then
					near = d
					break
				end
			end
		end
		self.twinkleNear = near
		if dir then
			tw:place(camCF.Position + dir * near)
		end
		-- (a first frame that comes late still ends it on time; its particles live in real seconds: the film's clock from now to its end)
		tw:fire(across * near, Config.cineReal(shot.t + u, shot.t + spec.at + spec.len, self.film))
	elseif dir and self.twinkleNear then
		tw:place(camCF.Position + dir * self.twinkleNear)
	end
end

-- The yoke pulled back (Shots.YokePull: eased in with the driver's arms, held through the flip, let go on the landing). Written every frame while it's
-- pulled (Visuals writes the same weld when the steering moves); its rest again once, after.
function Director:_frameYoke(t: number)
	local y, P = self.yoke, self.film.Shots.YokePull
	if not y or not P then
		return
	end
	local k = 0
	if t >= P.from and t < P.to then
		local x = (t - P.from) / (P.to - P.from)
		k = x * x * (3 - 2 * x)
	elseif t >= P.to and t < P.back then
		k = 1
	elseif t >= P.back and t < P.backTo then
		local x = (t - P.back) / (P.backTo - P.back)
		k = 1 - x * x * (3 - 2 * x)
	end
	local d = k * (P.studs or 0.3)
	if d > 0 then
		y.weld.C0 = CF(y.axis * d) * y.base
	elseif y.now > 0 then
		y.weld.C0 = y.base
	end
	y.now = d
end

function Director:_frameLight(shot: any, t: number, u: number)
	local fx = shot.fx or {}
	local phase = math.floor(t * 8) % 8
	local redOn, blueOn = phase == 0 or phase == 2, phase == 4 or phase == 6
	-- the cabin
	local cabin = self.cabin
	if cabin then
		if shot.kind == "INT" and self.heroCF then
			local sweep = self.stage:lampNear((self.heroCF :: CFrame).Position)
			local strobe = fx.strobe or 0
			cabin.Enabled = true
			cabin.Brightness = 0.55 + sweep * 0.8
			cabin.Color = Color3.fromRGB(255, 232, 208)
			local back = self.cabinBack
			if back then
				back.Enabled = strobe > 0
				back.Brightness = if redOn or blueOn then strobe * 2.2 else 0
				back.Color = if blueOn then Color3.fromRGB(70, 110, 255) else Color3.fromRGB(255, 50, 50)
			end
			local front = self.cabinFront
			if front then
				local k = (fx.strobeFront or 0) * (if fx.strobeFrontFrom then smooth((u - fx.strobeFrontFrom) / 0.25) else 1)
				front.Enabled = k > 0
				front.Brightness = if redOn or blueOn then k * 2.4 else 0
				front.Color = if blueOn then Color3.fromRGB(70, 110, 255) else Color3.fromRGB(255, 50, 50)
			end
		else
			cabin.Enabled = false
			if self.cabinBack then
				self.cabinBack.Enabled = false
			end
			if self.cabinFront then
				self.cabinFront.Enabled = false
			end
		end
	end
	if self.heroFill then
		local fill = if self.heroCF then fx.heroFill or 0 else 0
		self.heroFill.Enabled = fill > 0
		if fill > 0 then
			local p = (self.heroCF :: CFrame).Position
			self.heroFill.Brightness = fill
			self.heroFillPart.CFrame = CF(p + (workspace.CurrentCamera.CFrame.Position - p).Unit * 14)
		end
	end
	-- the police lights round the people at the roadblock, from behind them; or on the Roadster's tail, from the cruisers behind it
	local sf = fx.strobeFace or 0
	if fx.strobeBehind and self.heroCF and self.glow then
		sf = fx.strobeBehind
		self.glowPart.CFrame = (self.heroCF :: CFrame) * CF(0, 6, 20)
		self.glowAtNow = nil
	end
	if self.glow then
		if sf > 0 then
			if fx.glowAt ~= self.glowAtNow then
				self.glowAtNow = fx.glowAt
				if fx.glowAt then
					self.glowPart.CFrame = self.origin * CF(fx.glowAt[1], fx.glowAt[2], fx.glowAt[3])
				end
			end
			self.glow.Enabled = true
			if fx.glowSteady then
				-- no flashing: one steady light, its colour easing red -> blue -> red every GLOW_SWAY s by the film's clock, so the cuts don't jump
				-- (user 11-06 on the chief's phone scene, asked what flickered: "Flashing light on him")
				local k = 0.5 - 0.5 * math.cos(t / GLOW_SWAY * 2 * math.pi)
				self.glow.Brightness = GLOW_STEADY -- (the same in every such shot: no step at a cut between two of them)
				self.glow.Color = GLOW_RED:Lerp(GLOW_BLUE, k)
			else
				self.glow.Brightness = if redOn or blueOn then 1.25 * sf else 0.1 * sf
				self.glow.Color = if redOn then GLOW_RED elseif blueOn then GLOW_BLUE else Color3.fromRGB(255, 60, 60)
			end
		else
			self.glow.Enabled = false
		end
	end
	-- a soft steady light from in front: on faces, or on a street car in the dark middle of the junction
	if self.fill then
		if fx.fillAt then
			if fx.fillAt ~= self.fillAtNow then
				self.fillAtNow = fx.fillAt
				self.fillPart.CFrame = self.origin * CF(fx.fillAt[1], fx.fillAt[2], fx.fillAt[3])
			end
			self.fill.Enabled = true
			self.fill.Brightness = fx.fill or 0.9
		else
			self.fill.Enabled = false
		end
	end
	-- a bright sweep over the lens, a blur on a whip-by
	local flash = 0
	if fx.flash then
		for _, f in fx.flash do
			if u >= f[1] and u < f[1] + f[2] then
				flash = math.max(flash, f[3] * math.sin((u - f[1]) / f[2] * math.pi))
			end
		end
	end
	local blur = 0
	if fx.blurAt then
		for _, f in fx.blurAt do
			if u >= f[1] - f[2] / 2 and u < f[1] + f[2] / 2 then
				blur = math.max(blur, f[3] * math.sin((u - f[1] + f[2] / 2) / f[2] * math.pi))
			end
		end
	end
	if self.flashFx then
		self.flashFx.Brightness = flash
	end
	-- the screen tinted toward a colour for a moment (2026-11-13; fx.tint = { { at, len, color = Color3, k = 0..1, flat = true? } }): the same
	-- ColorCorrection as the white flash, its TintColor, up and down like the flash (flat: held at k from at to at + len). The strongest row wins.
	if self.flashFx and (fx.tint or self.tintOn) then
		local amount, color = 0, nil
		for _, f in fx.tint or {} do
			local at, len = f[1], f[2]
			if u >= at and u < at + len then
				local k = (f.k or 1) * (if f.flat then 1 else math.sin((u - at) / len * math.pi))
				if k > amount then
					amount, color = k, f.color
				end
			end
		end
		if amount > 0 and color then
			self.flashFx.TintColor = Color3.new(1, 1, 1):Lerp(color, math.clamp(amount, 0, 1))
			self.tintOn = true
		elseif self.tintOn then
			self.flashFx.TintColor = Color3.new(1, 1, 1)
			self.tintOn = false
		end
	end
	if self.blurFx then
		local size = math.floor(blur + 0.5)
		if self.blurFx.Size ~= size then
			self.blurFx.Size = size
		end
		self.blurFx.Enabled = size > 0
	end
	self:_focus(shot, u)
end

-- Focus (the engine only draws it from Level 15 or so up)
function Director:_focus(shot: any, u: number)
	local d = self.dofFx
	if not d then
		return
	end
	local rack = shot.rack
	local want = shot.dof
	if rack then
		-- a distance blur, as a lens does it (user: "its supposed to be a distance blur not a blur for the entire background even close"), with no line sliding through the
		-- picture as focus moves (user: "a smoother transition from background to close up like not whatever slider blurt transition you have"). So the sharp distance stays
		-- put, past the shoe and short of the officers, and the blur just eases from all that's nearer (the far cruisers sharp) to all that's further (the leg sharp).
		local k = Config.soft((u - rack.from) / (rack.to - rack.from))
		d.Enabled = true
		d.FocusDistance = rack.focus
		d.InFocusRadius = rack.radius
		d.NearIntensity = (1 - k) * rack.near
		d.FarIntensity = k * rack.far
	elseif want then
		d.Enabled = true
		d.FocusDistance = want.focus
		d.InFocusRadius = want.radius
		d.NearIntensity = 0
		d.FarIntensity = want.far
	else
		d.Enabled = false
	end
end

-- The voices: the chief's lines and the friend's (Config.Voices `who`): a mouth from the file's loudness (env), the subtitle from its word times; words in a
-- one-shot (Shots.Captions) get their subtitle too.
-- 2026-11-13: the rows are the film's (film.Voices, its Shots.Voices / Captions); `who` may also be "driver" or any name in self.rigs (the film's
-- people, rigs its build added): that rig's jaw, the officers' way.
function Director:_frameVoice(t: number)
	local Shots = self.film.Shots
	local voiceRows = self.film.Voices or {}
	local text = ""
	local open, talking = { chief = 0 }, {} :: { [string]: boolean }
	for _, v in Shots.Voices or {} do
		local row = voiceRows[v[2]]
		local lt = t - v[1]
		if row and lt >= 0 and lt <= row.length then
			for _, line in row.lines do
				if lt >= line[1] and lt <= line[2] then
					text = line[3]
				end
			end
			if row.env then
				local who = row.who or "chief"
				local i = math.floor(lt * row.envRate) + 1
				open[who] = math.max(open[who] or 0, (row.env[i] or 0) * (row.mouth or 1))
				talking[who] = true
			end
		end
	end
	for _, c in Shots.Captions or {} do
		if t >= c[1] and t <= c[2] then
			text = c[3]
		end
	end
	if self.subtitle and self.subtitle.Text ~= text then
		self.subtitle.Text = text
	end
	local chief = self.people.chief
	if chief then
		self.mouthOpen = (self.mouthOpen or 0) + (open.chief - (self.mouthOpen or 0)) * 0.5
		Cast.setMouth(chief, self.mouthOpen)
	end
	-- the friend's mouth on his lines, over what his clip's face says (this runs after the clip, so it wins the frame); his clip's again after
	local friend = self.friend
	if friend then
		if talking.friend then
			self.friendOpen = (self.friendOpen or 0) + ((open.friend or 0) - (self.friendOpen or 0)) * 0.5
			friend:setFace("JawDrop", 0.08 + 0.92 * self.friendOpen)
		else
			self.friendOpen = 0
		end
	end
	-- an officer's line (who = "off1" / "off2"): his jaw the same way, over his clip's face while he talks. So for every other rig a line names
	-- (2026-11-13: the driver, a film's own people; the chief and the friend have their own ways, above)
	self.peopleOpen = self.peopleOpen or {}
	for who, rig in self.rigs do
		if who == "chief" or who == "friend" then
			continue
		end
		if rig and talking[who] then
			local k = (self.peopleOpen[who] or 0) + ((open[who] or 0) - (self.peopleOpen[who] or 0)) * 0.5
			self.peopleOpen[who] = k
			rig:setFace("JawDrop", 0.05 + 0.95 * k)
		else
			self.peopleOpen[who] = 0
		end
	end
end

-- One frame of the film at time t. Everything shown is decided here.
function Director:pose(t: number, dt: number)
	local Shots = self.film.Shots
	local shot, index = Shots.shotAt(t)
	local newShot = index ~= self.shotIndex
	self.shotIndex = index
	local u = t - shot.t
	if newShot then
		self.origin = self.base * Shots.placeCF(shot.place)
		local fx = shot.fx or {}
		-- no glare from the car's own lamps while the lens is inside it
		for _, pe in self.heroFlares do
			pe.Enabled = not shot.camIn
		end
		scaleFlares(self, fx.flareScale or 1)
		-- (the Roadster's own, on their own scale: a lens right behind it mustn't be blinded by its tail lights)
		local heroK = (fx.flareScale or 1) * (fx.heroFlare or 1)
		for i, pe in self.heroFlares do
			pe.Size = NumberSequence.new(self.heroFlareSizes[i] * heroK)
		end
		for name, pe in self.stage.smoke do
			local rate = fx.stage and fx.stage[name] or 0
			if pe.Rate ~= rate then
				pe.Rate = rate
			end
		end
		if fx.crash then
			self.crashAt = shot.t + fx.crash
		end
		if self.people.chief then
			Cast.showPhone(self.people.chief, false)
		end
		if shot.camIn then
			Visuals.setInteriorView(self.car, true)
		else
			Visuals.setInteriorView(self.car, false)
		end
		self.lastShotId = index
	end
	local chief = self.people.chief
	if chief and shot.phoneFrom then
		Cast.showPhone(chief, u >= shot.phoneFrom)
	end
	self:_frameCars(shot, t, u, dt, newShot)
	self:_frameYoke(t)
	if self.crashAt and t >= self.crashAt then
		self.crashAt = nil
		if self.stage.debris then
			self.stage.debris:Emit(70)
		end
		-- and the smoke's there at once
		local smoke = self.stage.smoke and self.stage.smoke.Junction
		if smoke then
			smoke:Emit(7)
		end
	end
	local camCF, camFov = self:_frameCamera(shot, t, u)
	self:_frameTwinkle(shot, u, newShot, camCF, camFov)
	self:_frameLight(shot, t, u)
	self:_frameVoice(t)
	-- the film's own part of the frame (film.frame: its props, more cars, a dash screen), over everything posed above
	hook(self, "frame", shot, t, u, dt, newShot)
	if self.audio then
		self.audio:update(t, shot, dt)
	end
end

---------------------------------------------------------------------------------------------
-- In and out
---------------------------------------------------------------------------------------------
local function hideEverythingElse(self: any)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	self.hiddenGuis = {}
	if pg then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g ~= self.barsGui and g.Enabled and g.Name ~= "RoadsterFade" then
				g.Enabled = false
				table.insert(self.hiddenGuis, g)
			end
		end
	end
	self.coreWas = {}
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
		local ok, on = pcall(function()
			return StarterGui:GetCoreGuiEnabled(kind)
		end)
		if ok and on then
			self.coreWas[kind] = true
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, false)
			end)
		end
	end
	self.mouseWas = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false
end

-- Swaps the world for the film behind the black.
function Director:_enter()
	if self.entered then
		return
	end
	self.entered = true
	local cam = workspace.CurrentCamera
	self.camWas = { type = cam.CameraType, subject = cam.CameraSubject, fov = cam.FieldOfView, cf = cam.CFrame }
	-- my car's motion, to give it back (the server stops it as it freezes it)
	local cars = workspace:FindFirstChild("Cars")
	local mine = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	local ch = mine and (mine :: Model).PrimaryPart
	if ch then
		self.carPart = ch
		self.carVel = ch.AssemblyLinearVelocity
		self.carSpin = ch.AssemblyAngularVelocity
	end
	Net.send("AdminCine", "freeze", self.id)
	-- this client's own switches: the mode, the keys, the look
	self.modeWas = player:GetAttribute("ClientMode")
	player:SetAttribute("AdminCine", true)
	player:SetAttribute("ClientMode", "AdminCine")
	local UI = require(player.PlayerScripts:WaitForChild("UI"):WaitForChild("UIController")) :: any
	self.modalWas = UI.modal
	UI.modal = true
	self.UI = UI
	hideEverythingElse(self)
	DayNightConfig.PauseModes.AdminCine = true
	-- the film's own light (film.Look: the chase's night, Config.Night; another film's day): its look by name (a DayNightConfig.Looks row, "Day"),
	-- or a look table of its own, added here as AdminNight
	local L = self.film.Look
	local DNC = require(player.PlayerScripts:WaitForChild("Controllers"):WaitForChild("DayNightController")) :: any
	self.DNC = DNC
	if L then
		local lookName = L.Look
		if type(lookName) == "table" then
			DayNightConfig.Looks.AdminNight = lookName
			lookName = "AdminNight"
		end
		DayNightConfig.Overrides.AdminCine = { Clock = L.Clock, Sky = L.Sky, Look = lookName }
		pcall(DNC.setOverride, "AdminCine")
	end
	self.blurFx = Instance.new("BlurEffect")
	self.blurFx.Name = "AdminCineBlur"
	self.blurFx.Size = 0
	self.blurFx.Enabled = false
	self.blurFx.Parent = Lighting
	self.flashFx = Instance.new("ColorCorrectionEffect")
	self.flashFx.Name = "AdminCineFlash"
	self.flashFx.Parent = Lighting
	self.dofFx = Instance.new("DepthOfFieldEffect")
	self.dofFx.Name = "AdminCineFocus"
	self.dofFx.Enabled = false
	self.dofFx.Parent = cam
end

-- Everything back. Runs once whatever happened; each step is on its own, so one failing can't strand the player.
function Director:restore()
	if self.restored then
		return
	end
	self.restored = true
	local function try(fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			warn("[AdminCine] restore:", err)
		end
	end
	try(function()
		RunService:UnbindFromRenderStep(BIND)
	end)
	-- the film's own things back first (film.restore; its props go with the cast's folder below)
	hook(self, "restore")
	if self.audio then
		try(function()
			self.audio:stop(0.4)
		end)
	end
	if self.exhaust and self.jetsOn then
		try(function()
			self.exhaust.display(nil)
		end)
	end
	if self.entered then
		try(function()
			self.DNC.setOverride(nil)
		end)
		try(function()
			player:SetAttribute("AdminCine", nil)
			-- (in the world MenuController writes it every frame anyway; in the garage or a menu nothing else would)
			player:SetAttribute("ClientMode", self.modeWas)
		end)
		try(function()
			local cam = workspace.CurrentCamera
			local w = self.camWas
			cam.CameraType = w.type
			cam.CameraSubject = w.subject
			cam.FieldOfView = w.fov
			cam.CFrame = w.cf
		end)
		try(function()
			for _, g in self.hiddenGuis or {} do
				if g.Parent then
					g.Enabled = true
				end
			end
			for kind in self.coreWas or {} do
				StarterGui:SetCoreGuiEnabled(kind, true)
			end
			UserInputService.MouseIconEnabled = if self.mouseWas == nil then true else self.mouseWas
		end)
		try(function()
			self.UI.modal = self.modalWas
		end)
		for _, e in { self.blurFx, self.flashFx, self.dofFx } do
			if e then
				e:Destroy()
			end
		end
	end
	try(function()
		if self.stage then
			self.stage:destroy()
		end
	end)
	try(function()
		if self.folder then
			self.folder:Destroy()
		end
	end)
	-- the server lets go, then my car carries on as it was
	try(function()
		Net.send("AdminCine", "done", self.id or "")
	end)
	if self.quiet then
		try(function()
			self.quiet:stop()
		end)
	end
	if self.entered and self.carPart then
		task.spawn(function()
			local ch = self.carPart
			local t0 = os.clock()
			while ch.Parent and ch.Anchored and os.clock() - t0 < 2 do
				task.wait()
			end
			if ch.Parent and not ch.Anchored and self.carVel then
				pcall(function()
					ch.AssemblyLinearVelocity = self.carVel
					ch.AssemblyAngularVelocity = self.carSpin
				end)
			end
		end)
	end
end

-- The whole thing, from the press: the screen fades to black at once, the world is swapped behind it, black until the street's built, then the
-- film from its first frame on this client's own clock, so a slow device never misses a shot. Yields until the end.
function Director:run()
	local C = Config.Cine
	local film = self.film
	local length = film.Shots.Length -- (the film's own: its clock is film.Rate / film.Natural, Config.cineFilmAt)
	if self.stopped then
		self:restore()
		return
	end
	task.spawn(function()
		local ok, err = pcall(self.prepare, self)
		if not ok then
			warn("[AdminCine] prepare:", err)
			self.failed = true
		end
	end)
	buildBars(self)
	self.quiet = WorldQuiet.new({ fadeOut = C.WorldFade, fadeIn = 1 })
	self.quiet:start()
	local closeFrom = os.clock()
	local filmFrom = nil :: number?
	local last = closeFrom
	local errors = 0
	local finished = false
	local finishedAt = nil
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 20, function()
		local clock = os.clock()
		local dt = math.min(clock - last, 0.1)
		last = clock
		local ok, err = pcall(function()
			if self.stopped or self.failed then
				finished = true
				return
			end
			if not filmFrom then
				-- the whole screen fades to black; then the street's still building behind that: black until it's there
				local since = clock - closeFrom
				local k = smooth(since / C.FadeBlack)
				setCurtain(self, if k >= 1 then 1 else 0, k)
				if k >= 1 then
					self:_jaws(0) -- shut, behind the black
					if not self.entered then
						self:_enter()
					end
					if self.state == "ready" and not self.settled then
						-- everything downloaded: now drawn behind the black at a few of its moments, so nothing is fitted or sharpened on screen
						if not self.settling then
							self.settling = true
							task.spawn(function()
								local okS, errS = pcall(self._settle, self)
								if not okS then
									warn("[AdminCine] settle:", errS)
								end
								self.settled = true
							end)
						end
					elseif self.state == "ready" then
						filmFrom = clock
						self.filmStartedMs = DateTime.now().UnixTimestampMillis -- (for the recording tools)
						-- where the black's time went, one line (11-06: "takes way too long to load"; read it in the log after a slow start)
						local tm = self.timing or {}
						print(string.format(
							"[AdminCine] picture opened %.1f s after the press: streets %.1f s, people %.1f s, downloads %.1f s (%d files, %d failed), queue %.1f s, settle %.1f s",
							clock - closeFrom, tm.stage or 0, tm.cast or 0, tm.downloads or 0, tm.files or 0, tm.failed or 0, tm.quiet or 0, self.settleSeconds or 0
						))
					elseif clock - closeFrom > C.ReadyLimit then
						warn("[AdminCine] not ready in time")
						finished = true
					end
				end
				if not filmFrom then
					return
				end
			end
			-- film time: Config.Cine.Rate times the real time since the picture opened (11-07: "a little faster"), x1 over the chief's lines
			-- (Config.Cine.Natural, 11-07 later: the speed changes on their cuts); the sounds go at the same rate
			local t = Config.cineFilmAt(clock - (filmFrom :: number), film)
			local rate = Config.cineRateAt(t, film)
			if t >= length then
				setCurtain(self, 1, 1)
				finished = true
				return
			end
			self:pose(t, dt * rate)
			-- the black opens on the first shot, into solid bars, and closes the same way on the last
			self:_jaws(math.min(math.min(t, length - t) / C.JawsOpen, 1))
			setCurtain(self, 1, 0)
		end)
		if not ok then
			errors += 1
			warn("[AdminCine] frame:", err)
			if errors > 5 then
				finished = true
			end
		end
	end)
	while not finished do
		task.wait()
	end
	finishedAt = os.clock()
	-- black here: the world back behind it, then the black fades away over the game, no bars: the first fade, backwards
	if self.barsGui then
		setCurtain(self, 0, 1)
		self:_jaws(1) -- (the bars' sizes back at rest, whenever it ended)
	end
	self:restore()
	if self.barsGui then
		local g = self.barsGui
		if self.subtitle then
			self.subtitle.Text = ""
		end
		task.spawn(function()
			local t0 = os.clock()
			while os.clock() - t0 < C.FadeBlack do
				setCurtain(self, 0, 1 - smooth((os.clock() - t0) / C.FadeBlack))
				task.wait()
			end
			g:Destroy()
		end)
	end
	if self.onDone then
		task.spawn(self.onDone, finishedAt)
	end
end

-- Behind the black, once everything is downloaded: the film posed at Shots.Settle's moments for a beat each, silent (no cues, no mix), so the renderer
-- fetches and fits what it shows there (faces, clothes, hair, the full-size textures) before anyone sees it; then the download queue quiet. At most
-- Cine.SettleMax s. The film then starts from its first frame as before (user 11-06: "keep screen black until it fully loads").
function Director:_settle()
	local audio = self.audio
	self.audio = nil
	local from = os.clock()
	local most = Config.Cine.SettleMax or 5
	local ok, err = pcall(function()
		for _, at in self.film.Shots.Settle or {} do
			if os.clock() - from > most or self.stopped then
				break
			end
			self:pose(at, 1 / 60)
			local hold = os.clock() + 0.25
			while os.clock() < hold and not self.stopped do
				task.wait()
			end
		end
		-- (what the film itself wants drawn or warmed behind the black: film.settle)
		hook(self, "settle")
		-- the queue quiet a moment (what drawing fetched: hair and clothes fitted on screen), at most Cine.QuietMax s: the whole game's queue
		-- may never go quiet (11-06; it could run to SettleMax)
		local quiet = 0
		local quietBy = math.min(from + most, os.clock() + (Config.Cine.QuietMax or 1))
		while quiet < 0.5 and os.clock() < quietBy and not self.stopped do
			quiet = if ContentProvider.RequestQueueSize == 0 then quiet + 0.05 else 0
			task.wait(0.05)
		end
	end)
	self.audio = audio
	if self.subtitle then
		self.subtitle.Text = ""
	end
	self.settleSeconds = os.clock() - from
	if not ok then
		error(err)
	end
end

function Director:stop()
	self.stopped = true
end

-- Tests: everything built and the world swapped, the bars at rest, no clock: then pose(t, 1/60) as often as wanted, restore() to end.
function Director:debugOpen()
	self:prepare()
	buildBars(self)
	self.quiet = WorldQuiet.new({ fadeOut = 0.1, fadeIn = 0.1 })
	self.quiet:start()
	self:_enter()
	setCurtain(self, 1, 0)
end

return Director
