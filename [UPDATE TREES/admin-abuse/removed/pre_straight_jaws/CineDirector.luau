--!strict
-- CineDirector: plays the Admin Abuse cinematic on this client (user: "An animation where the black bars fade from top to
-- bottom. Then an animation plays ..."). The film is a pure function of the time since its first frame: a frame is drawn from
-- CineShots by pose(t). It starts at once: the screen fades to black as the street builds behind it, black until it's there, then t = 0 on this
-- client's own clock (user: "why 10s, make it no delay"), so a slow device sees all of it, a little later. Self-contained: its street
-- is far off the map and built here, so it looks the same wherever the player is and whatever has streamed in. The world stays as it
-- is; the server holds the player's car (Lib/AdminFreeze), this keeps the rest of the client out of the way and puts every
-- single thing back in restore(), which runs whatever happens.
--   local d = Director.new({ id =, onDone = fn })   then d:run() (yields until its end)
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
local PoliceCar = require(Shared:WaitForChild("PoliceCar"))
local WorldQuiet = require(Shared:WaitForChild("WorldQuiet"))
local DayNightConfig = require(Shared:WaitForChild("DayNightConfig")) :: any

local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local Shots = require(AA:WaitForChild("CineShots"))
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

function Director.new(opts: any): any
	local self = setmetatable({}, Director) :: any
	self.id = opts.id
	self.onDone = opts.onDone
	self.cops = {}
	self.flareSizes = {}
	self.civ = {}
	self.people = {}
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
	if math.abs(Config.Cine.Length - Shots.Length) > 0.01 then
		warn("[AdminCine] Config.Cine.Length", Config.Cine.Length, "isn't the film's length", Shots.Length)
	end
	-- the map's own coordinates, far off the map: the copy of its streets stands here (Stage), a shot's place is relative to this
	local origin = CF(Config.Cine.StageAt)
	self.base = origin
	self.origin = origin
	self.stage = Stage.build(origin, Shots)
	local f = Instance.new("Folder")
	f.Name = "AdminAbuseCast"
	f.Parent = workspace
	self.folder = f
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
	task.wait()
	-- the game's own FLY jets on the film's car (the garage turntable's way)
	pcall(function()
		self.exhaust = require(player.PlayerScripts:WaitForChild("Controllers"):WaitForChild("ExhaustFxController"))
	end)
	-- cruisers: three whole (the barricade is close up); one model each, moved shot to shot
	for _ = 1, 3 do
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
	street("red", "sedan", Color3.fromRGB(170, 40, 40))
	street("dark", "sedan", Color3.fromRGB(30, 32, 36))
	street("suv", "suv", Color3.fromRGB(60, 70, 60))
	-- the people
	local me = Rig.fromUser(player.UserId) or Rig.fromCharacter(player)
	if me then
		self.driver = Cast.seated(me, f, false, origin * HIDDEN)
	end
	self.friendPick = Cast.pickFriend()
	local fm = if self.friendPick then Rig.fromUser(self.friendPick) else nil
	if not fm then
		fm = Cast.standIn()
	end
	if fm then
		self.friend = Cast.seated(fm, f, true, origin * HIDDEN)
	end
	self.people.chief = Cast.chief(f)
	self.people.off1 = Cast.officer(f, "officer1")
	self.people.off2 = Cast.officer(f, "officer2")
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
	-- sound, and everything fetched before the black opens
	self.audio = Audio.new(look)
	self.audio:prepare()
	local list = {}
	local seen = {}
	if self.boost then
		for _, e in self.boost.list do
			table.insert(list, e)
		end
	end
	for _, root in { self.stage.folder :: Instance, self.stage.set :: Instance, f :: Instance } do
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("MeshPart") and not seen[d.MeshId] then
					seen[d.MeshId] = true
					table.insert(list, d)
				elseif d:IsA("Decal") and not seen[d.Texture] then -- (Texture too: it is a Decal)
					seen[d.Texture] = true
					table.insert(list, d)
				end
			end
		end
	end
	local done = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
		done = true
	end)
	local t0 = os.clock()
	while not done and os.clock() - t0 < 5 do
		task.wait(0.1)
	end
	self.preloaded = #list
	self.preloadDone = done
	self.prepareSeconds = os.clock() - prepareFrom
	self.state = "ready"
end

---------------------------------------------------------------------------------------------
-- The way in (user: "make it fade black then smooth out like cc-jaws to the black bars on top and bottom"): at the press the whole screen fades to black, the
-- world is swapped behind that, and on the film's first frame the black opens like After Effects' CC Jaws: two jaws shut along a zigzag, tooth in gap, the
-- picture showing through as they part, the teeth flattening out as they settle into the bars. The bars: solid black, hard edged, at one place from then on
-- (user: "make black bars solid for cinematic and fade in and fade out"). The way out is the way in backwards (user: "close the same way"): on the last shot the
-- bars come back in, teeth and all, until the jaws are shut; the world is put back behind that black; the black fades away over the game, no bars.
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
	-- Along each jaw's edge while the black opens: one black frame for each slope of the zigzag, turned to lie along it and reaching back into the jaw. A frame's
	-- corner is square, so together they are exactly the zigzag as long as a tooth's point is 90 degrees or wider (Config.Cine.Jaws.Sharp). No image to load.
	self.slopes = {}
	local teeth = Config.Cine.Jaws.Teeth
	local function jaw(name: string, up: number, out: number): Frame
		local row = Instance.new("Frame")
		row.Name = name
		row.BackgroundTransparency = 1
		row.BorderSizePixel = 0
		row.Size = UDim2.fromScale(1, 1)
		row.ZIndex = 5
		row.Visible = false
		row.Parent = g
		for j = 0, 2 * teeth - 1 do
			local f = Instance.new("Frame")
			f.Name = "Slope"
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.BackgroundColor3 = Color3.new(0, 0, 0)
			f.BorderSizePixel = 0
			f.Parent = row
			local turn = if j % 2 == 0 then 1 else -1
			table.insert(self.slopes, { frame = f, x = (j + 0.5) / (2 * teeth), turn = turn, out = out * turn, up = up })
		end
		return row
	end
	self.jawTop = jaw("JawTop", -1, 1)
	self.jawBottom = jaw("JawBottom", 1, -1) -- (a top tooth's point is at a bottom gap: the same zigzag, the other side of it)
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

-- The jaws at x: 0 shut .. 1 at rest, just the bars (Config.jawShape). The row moves with one write a frame; the slopes are only written while the teeth are changing.
function Director:_jaws(x: number)
	if self.jawX == x then
		return
	end
	self.jawX = x
	local size = self.barsGui.AbsoluteSize
	local w, h = math.max(size.X, 1), math.max(size.Y, 1)
	local edge, tooth = Config.jawShape(w, h, self.barShare, x)
	self.barTop.Size = UDim2.fromScale(1, edge)
	self.barBottom.Size = UDim2.fromScale(1, edge)
	local show = tooth >= 0.5
	self.jawTop.Visible = show
	self.jawBottom.Visible = show
	if not show then
		return
	end
	self.jawTop.Position = UDim2.fromScale(0, edge)
	self.jawBottom.Position = UDim2.fromScale(0, 1 - edge)
	if self.jawTooth ~= tooth then
		self.jawTooth = tooth
		local half = w / Config.Cine.Jaws.Teeth / 2
		local reach = half + 4 -- back into the jaw: past all a slope has to fill
		local angle = math.atan2(tooth, half)
		local sin, cos = math.sin(angle), math.cos(angle)
		local long = UDim2.fromScale(math.sqrt(half * half + tooth * tooth) / w, reach / h)
		local degrees = math.deg(angle)
		local dy = (cos * reach - tooth) / 2 / h
		for _, slope in self.slopes do
			local f = slope.frame
			f.Size = long
			f.Rotation = slope.turn * degrees
			f.Position = UDim2.fromScale(slope.x + slope.out * sin * reach / 2 / w, slope.up * dy)
		end
	end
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
	-- (the jaws and their teeth are sized on the screen)
	local x = self.jawX
	self.jawX, self.jawTooth = nil, nil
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

function Director:_placeHero(shot: any, t: number, u: number): CFrame?
	local h = shot.hero
	local origin = self.origin
	local pose: CFrame? = nil
	if h == "flip" then
		pose = Shots.flipPose(t)
	elseif h == "land" then
		pose = Shots.landPose(t)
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
	self.heroShown = heroCF ~= nil
	-- the people in it
	if heroCF then
		for _, who in { { self.driver, "driver" }, { self.friend, "friend" } } do
			local rig, key = who[1], who[2]
			if rig then
				local clipName = shot.rigs and shot.rigs[key]
				if clipName then
					rig:play(Clips[clipName], u)
				end
				rig:blink(t)
				rig:place(heroCF * rig.seat)
			end
		end
	elseif newShot then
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
			PoliceCar.animate(info.model, dt, { speed = speed, steer = steer, chasing = not fx.copsCalm, time = t, near = true, height = 0 })
			local redOn, blueOn = phase == 0 or phase == 2, phase == 4 or phase == 6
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
				rig:play(Clips[clipName], u)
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
			self.glow.Brightness = if redOn or blueOn then 1.25 * sf else 0.1 * sf
			self.glow.Color = if redOn then Color3.fromRGB(255, 44, 44) elseif blueOn then Color3.fromRGB(60, 100, 255) else Color3.fromRGB(255, 60, 60)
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
	if self.blurFx then
		local size = math.floor(blur + 0.5)
		if self.blurFx.Size ~= size then
			self.blurFx.Size = size
		end
		self.blurFx.Enabled = size > 0
	end
	-- focus (the engine only draws it from Level 15 or so up)
	local d = self.dofFx
	if d then
		local want = shot.dof
		if shot.rack then
			-- a distance blur, as a lens does it (user: "its supposed to be a distance blur not a blur for the entire background even close"): at
			-- first the far cruisers are sharp and what's near is soft; focus comes down to the leg, and then the further a thing is the softer
			local k = smooth((u - shot.rack.from) / (shot.rack.to - shot.rack.from))
			d.Enabled = true
			d.FocusDistance = 36 * (3 / 36) ^ k
			d.InFocusRadius = 14 + (5 - 14) * k
			d.NearIntensity = (1 - k) * 0.7
			d.FarIntensity = k * shot.rack.far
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
end

-- The chief talks with his voice lines: mouth from the file's loudness (Config.Voices env), the subtitle from its word times.
function Director:_frameVoice(t: number)
	local text = ""
	local open = 0
	for _, v in Shots.Voices do
		local row = Config.Voices[v[2]]
		local lt = t - v[1]
		if lt >= 0 and lt <= row.length then
			for _, line in row.lines do
				if lt >= line[1] and lt <= line[2] then
					text = line[3]
				end
			end
			if row.env then
				local i = math.floor(lt * row.envRate) + 1
				open = row.env[i] or 0
			end
		end
	end
	if self.subtitle and self.subtitle.Text ~= text then
		self.subtitle.Text = text
	end
	local chief = self.people.chief
	if chief then
		self.mouthOpen = (self.mouthOpen or 0) + (open - (self.mouthOpen or 0)) * 0.5
		Cast.setMouth(chief, self.mouthOpen)
	end
end

-- One frame of the film at time t. Everything shown is decided here.
function Director:pose(t: number, dt: number)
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
	self:_frameCamera(shot, t, u)
	self:_frameLight(shot, t, u)
	self:_frameVoice(t)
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
	DayNightConfig.Looks.AdminNight = Config.Night.Look
	DayNightConfig.Overrides.AdminCine = { Clock = Config.Night.Clock, Sky = Config.Night.Sky, Look = "AdminNight" }
	local DNC = require(player.PlayerScripts:WaitForChild("Controllers"):WaitForChild("DayNightController")) :: any
	self.DNC = DNC
	pcall(DNC.setOverride, "AdminCine")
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
					if self.state == "ready" then
						filmFrom = clock
						self.filmStartedMs = DateTime.now().UnixTimestampMillis -- (for the recording tools)
					elseif clock - closeFrom > C.ReadyLimit then
						warn("[AdminCine] not ready in time")
						finished = true
					end
				end
				if not filmFrom then
					return
				end
			end
			local t = clock - (filmFrom :: number)
			if t >= Shots.Length then
				setCurtain(self, 1, 1)
				finished = true
				return
			end
			self:pose(t, dt)
			-- the black opens on the first shot, into solid bars, and closes the same way on the last
			self:_jaws(math.min(math.min(t, Shots.Length - t) / C.Jaws.Open, 1))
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
		self:_jaws(1) -- (the frames' sizes back at rest and the teeth gone, whenever it ended)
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
