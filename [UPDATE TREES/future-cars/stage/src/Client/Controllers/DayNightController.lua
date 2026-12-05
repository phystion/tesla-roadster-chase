--!strict
--[[
	DayNightController (map agent): the client-side day-night cycle.

	Every UpdateInterval it works out the time of day from workspace:GetServerTimeNow()
	(so every player sees the same sky), sets Lighting.ClockTime, and blends the two
	DayNightConfig looks either side of it into Lighting and its effects (Atmosphere,
	BloomEffect, SunRaysEffect, ColorCorrectionEffect: the first of each class; created if
	missing). DayNightConfig.FixedClock pins the clock for everyone when set (nil since 2026-11-20).

	Skies: since 2026-11-20 the cycle keeps the DayNightConfig.Sky.Day faces up all night (Roblox
	fades a skybox out by itself as the sun goes down and brings the stars in) and nothing is
	hidden behind haze: one continuous change. With Sky.SwapDusk / SwapDawn and DayNightConfig.Swap
	set again it swaps to the Sky.Night faces between those times behind a haze swell and a dip
	(Swap: Hours either side, Density, Haze, Brightness, Exposure), as it did before.

	Lamps and windows: when the night weight crosses DayNightConfig.LightsOn every
	NightLight-tagged instance (finish.lua tags them) switches, staggered over
	DayNightConfig.LightStagger seconds (a fixed delay per lamp from its position, so they
	come on one by one, and go off the same way at dawn): lights Enabled on/off; lit parts
	their NightMaterial (never Neon) + NightColor / NightTransparency at night, DayMaterial +
	DayColor (+ optional DayTransparency) by day. Parts that stream in later (and respawned
	breakable lamps) get the current state at once. Fallen lamp copies have their tags
	stripped by PropController, so they stay dark.

	It leaves Lighting alone while LocalPlayer.ClientMode is in DayNightConfig.PauseModes
	(Title, Garage, Intro): Showroom.lua snapshots Lighting when it shows and restores it
	exactly when it hides, and the Cinematic plays in whatever look is current, so the cycle
	must not write Lighting underneath them (lamps and windows still follow the clock). It
	resumes on the next tick after the mode changes.

	Overrides (2026-10-23, the lobby showcase's own bright look, whatever the world's clock is):
	setOverride(name) replaces the clock's look with DayNightConfig.Overrides[name] (its Clock,
	Sky set and Look) and writes it AT ONCE, lamps and windows switched instantly; setOverride(nil)
	writes the clock's look back at once the same way, even while paused (the premiere intro starts
	in Intro mode and must play in the world's own look). MenuController sets it with the showcase and
	clears it on PLAY / GARAGE / the intro, so nothing of the lobby look survives into the world.

	Settings, for this player only (SettingsController's LocalPlayer attributes): DAY / NIGHT CYCLE
	(SettingDayCycle, 2026-11-20, user: "in settings make it so players can turn on/off day/night
	sequence and if off they can adjust whether they want it day or night") on = the cycle (NIGHT is
	ignored); off = the world holds still at DayNightConfig.DayClock, or at NightClock while NIGHT
	(SettingNight, 2026-10-23: "in settings add a Night time section that turns it into nighttime")
	is on. A switch between those three runs the clock forward to the new time over
	DayNightConfig.NightFade seconds (updated every frame meanwhile), so the sun sets or rises, the
	sky swaps behind the usual swell and the lamps follow. Overrides (the lobby) and PauseModes still
	win.

	API: DayNightController.clockTime() -> number   (current cycle ClockTime, even while paused)
	     DayNightController.cycling() -> boolean      (this player's world plays the cycle: the HUD badge shows)
	     DayNightController.isNight() -> boolean      (the HUD badge reads this)
	     DayNightController.nightWeight() -> number   (0 day .. 1 night, blended; ambient VFX)
	     DayNightController.setFrozen(clock: number?)  -- tests: hold a ClockTime (nil resumes)
	     DayNightController.setOverride(name: string?) -- a DayNightConfig.Overrides look, nil = the clock
	     DayNightController.override() -> string?      -- the override in force (tests)
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DayNightConfig")) :: any

local DayNightController = {}

local player = Players.LocalPlayer
local lightsOn: boolean? = nil -- the target state lamps are switching (or have switched) to
local frozen: number? = nil
local override: string? = nil -- a DayNightConfig.Overrides key in force (the lobby showcase)
local currentClock = 12
-- a settings switch: the clock runs from `from` forward to the wanted clock
local fade: { from: number, t0: number }? = nil
local shownState: string? = nil -- the settingState() the clock last played
local currentNight = 0
local skySet: string? = nil

local function lerp(a: any, b: any, t: number): any
	if typeof(a) == "number" then
		return a + (b - a) * t
	elseif typeof(a) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	end
	return if t < 0.5 then a else b
end

-- ClockTime for a cycle phase 0..1: daytime gets DayShare of the cycle.
local function clockAt(phase: number): number
	local rise, set = Config.Sunrise, Config.Sunset
	local dayLen = set - rise
	local nightLen = 24 - dayLen
	if phase < Config.DayShare then
		return rise + dayLen * (phase / Config.DayShare)
	end
	local u = (phase - Config.DayShare) / (1 - Config.DayShare)
	return (set + nightLen * u) % 24
end

-- What this player's world plays: "cycle", or the held "day" / "night" (see the header).
local function settingState(): string
	if player and player:GetAttribute("SettingDayCycle") == false then
		return if player:GetAttribute("SettingNight") == true then "night" else "day"
	end
	return "cycle"
end

-- The clock a setting state wants at server time `now`.
local function wantedClock(state: string, now: number): number
	if state == "night" then
		return Config.NightClock
	elseif state == "day" then
		return Config.DayClock
	end
	return Config.FixedClock or clockAt(((now / Config.CycleSeconds) + Config.Offset) % 1)
end

-- The two looks either side of a ClockTime and the blend between them.
local function looksAt(clock: number): (any, any, number)
	local keys = Config.Keys
	local n = #keys
	for i = 1, n do
		local k0, k1 = keys[i], keys[i % n + 1]
		local t0, t1 = k0[1], k1[1]
		if t1 <= t0 then
			t1 += 24 -- wraps past midnight
		end
		local c = clock
		if c < t0 then
			c += 24
		end
		if c >= t0 and c < t1 then
			local u = (c - t0) / (t1 - t0)
			u = u * u * (3 - 2 * u)
			return Config.Looks[k0[2]], Config.Looks[k1[2]], u
		end
	end
	return Config.Looks.Day, Config.Looks.Day, 0
end

-- Hours between two clock times on the 24 h circle.
local function hoursApart(a: number, b: number): number
	local d = math.abs(a - b) % 24
	return math.min(d, 24 - d)
end

-- 0..1 bell around the sky swap times (the haze swell that hides the skybox change).
local function swell(clock: number): number
	if not Config.Swap then
		return 0 -- no sky swap in the cycle (DayNightConfig.Sky, 2026-11-20): nothing to hide
	end
	local w = Config.Swap.Hours
	local best = 0
	for _, t in { Config.Sky.SwapDusk or false, Config.Sky.SwapDawn or false } :: { any } do
		if not t then
			continue
		end
		local x = hoursApart(clock, t) / w
		if x < 1 then
			best = math.max(best, (1 - x * x) ^ 2)
		end
	end
	return best
end

-- Which sky the clock wants: Night between the dusk and dawn swap points.
local function skyFor(clock: number): string
	local dusk, dawn = Config.Sky.SwapDusk, Config.Sky.SwapDawn
	if dusk and dawn and (clock >= dusk or clock < dawn) then
		return "Night"
	end
	return "Day"
end

local function setSky(name: string)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Parent = Lighting
	end
	-- Common first, so a set that changes one of its keys (the lobby's sky hides the sun disc)
	-- never leaves that change behind when another set comes back
	for _, set in { Config.Sky.Common or {}, Config.Sky[name] or {} } do
		for key, v in set do
			pcall(function()
				(sky :: any)[key] = v
			end)
		end
	end
	skySet = name
end

local function effect(class: string): Instance
	local found = Lighting:FindFirstChildOfClass(class)
	if not found then
		found = Instance.new(class)
		found.Name = class
		found.Parent = Lighting
	end
	return found :: Instance
end

local function applyBlock(target: Instance, a: { [string]: any }, b: { [string]: any }, t: number)
	for key, va in a do
		local vb = b[key]
		if vb ~= nil then
			pcall(function()
				(target :: any)[key] = lerp(va, vb, t)
			end)
		end
	end
end

local function setNightLight(inst: Instance, on: boolean)
	if inst:IsA("Light") then
		inst.Enabled = on
	elseif inst:IsA("BasePart") then
		if on then
			-- the built lens material (SmoothPlastic); never Neon (user: no Neon on the lights)
			local nm = inst:GetAttribute("NightMaterial")
			local ok, mat = pcall(function()
				return (Enum.Material :: any)[nm]
			end)
			inst.Material = if ok and mat and mat ~= Enum.Material.Neon then mat else Enum.Material.SmoothPlastic
			local c = inst:GetAttribute("NightColor")
			if typeof(c) == "Color3" then
				inst.Color = c
			end
			local tr = inst:GetAttribute("NightTransparency")
			if type(tr) == "number" then
				inst.Transparency = tr
			end
		else
			local dm = inst:GetAttribute("DayMaterial")
			local ok, mat = pcall(function()
				return (Enum.Material :: any)[dm]
			end)
			inst.Material = if ok and mat then mat else Enum.Material.Glass
			local c = inst:GetAttribute("DayColor")
			if typeof(c) == "Color3" then
				inst.Color = c
			end
			local dt = inst:GetAttribute("DayTransparency") -- 1 = hidden by day
			inst.Transparency = if type(dt) == "number" then dt else 0
		end
	end
end

-- A fixed delay per lamp (0..LightStagger s) from where it stands, so lamps come on one by
-- one and every client sees the same order.
local function staggerOf(inst: Instance): number
	local part = if inst:IsA("BasePart") then inst else inst:FindFirstAncestorWhichIsA("BasePart")
	if not part then
		return 0
	end
	local p = part.Position
	local h = math.sin(p.X * 12.9898 + p.Z * 78.233) * 43758.5453
	return (h - math.floor(h)) * Config.LightStagger
end

local function setAllLights(on: boolean, instant: boolean)
	lightsOn = on
	for _, inst in CollectionService:GetTagged("NightLight") do
		if instant then
			setNightLight(inst, on)
		else
			task.delay(staggerOf(inst), function()
				-- only if the target hasn't flipped back meanwhile
				if lightsOn == on and inst.Parent then
					setNightLight(inst, on)
				end
			end)
		end
	end
end

local function paused(): boolean
	local mode = player and player:GetAttribute("ClientMode")
	return type(mode) == "string" and Config.PauseModes[mode] == true
end

-- force: write now even while paused, lamps switched instantly (setOverride)
local function step(force: boolean?)
	local ov = if override and Config.Overrides then Config.Overrides[override] else nil
	local clock, a, b, t
	if ov then
		clock = ov.Clock or 12
		local look = Config.Looks[ov.Look] or Config.Looks.Day
		a, b, t = look, look, 0
	else
		local state = settingState()
		local want = wantedClock(state, workspace:GetServerTimeNow())
		if force then
			fade = nil -- coming back from an override (the lobby): straight to the saved setting
		elseif shownState ~= nil and state ~= shownState then
			fade = { from = currentClock, t0 = os.clock() }
		end
		shownState = state
		clock = frozen or want
		if fade and not frozen then
			local u = (os.clock() - fade.t0) / math.max(Config.NightFade or 0, 0.01)
			if u >= 1 then
				fade = nil
			else
				u = u * u * (3 - 2 * u)
				clock = (fade.from + ((want - fade.from) % 24) * u) % 24
			end
		end
		a, b, t = looksAt(clock)
	end
	currentClock = clock
	currentNight = lerp(a.Night, b.Night, t)
	-- lamps and windows follow the clock even while paused (they are map parts, not Lighting)
	local on = currentNight >= Config.LightsOn
	if on ~= lightsOn then
		setAllLights(on, lightsOn == nil or force == true) -- the first state at join is instant
	end
	if paused() and not force then
		return
	end
	local want = if ov then (ov.Sky or "Day") else skyFor(clock)
	if want ~= skySet then
		setSky(want)
	end
	Lighting.ClockTime = clock
	-- the sun's height by day only (Config.DayLatitude): night and an override keep GeographicLatitude
	local dayLat = if ov then nil else Config.DayLatitude
	Lighting.GeographicLatitude = if dayLat then dayLat + (Config.GeographicLatitude - dayLat) * math.clamp(currentNight, 0, 1) else Config.GeographicLatitude
	applyBlock(Lighting, a.Lighting, b.Lighting, t)
	local atm = effect("Atmosphere")
	applyBlock(atm, a.Atmosphere, b.Atmosphere, t)
	applyBlock(effect("BloomEffect"), a.Bloom, b.Bloom, t)
	applyBlock(effect("SunRaysEffect"), a.SunRays, b.SunRays, t)
	applyBlock(effect("ColorCorrectionEffect"), a.ColorCorrection, b.ColorCorrection, t)
	-- the swell that hides the sky swap (the clock's looks only)
	local s = if ov then 0 else swell(clock)
	if s > 0 then
		local S = Config.Swap
		local A = atm :: Atmosphere
		A.Density = math.min(1, A.Density + S.Density * s)
		A.Haze = A.Haze + S.Haze * s
		Lighting.Brightness = Lighting.Brightness * (1 - S.Brightness * s)
		Lighting.ExposureCompensation = Lighting.ExposureCompensation - S.Exposure * s
	end
end

function DayNightController.clockTime(): number
	return currentClock
end

function DayNightController.cycling(): boolean
	return Config.FixedClock == nil and settingState() == "cycle"
end

function DayNightController.isNight(): boolean
	return currentNight >= Config.LightsOn
end

function DayNightController.nightWeight(): number
	return currentNight
end

function DayNightController.setFrozen(clock: number?)
	frozen = clock
end

-- A DayNightConfig.Overrides look in place of the clock's (nil = back to the clock), written at
-- once, lamps switched instantly, even while paused (see the header).
function DayNightController.setOverride(name: string?)
	if name ~= nil and not (Config.Overrides and Config.Overrides[name]) then
		warn("[DayNightController] unknown override", name)
		name = nil
	end
	if name == override then
		return
	end
	override = name
	local ok, err = pcall(step, true)
	if not ok then
		warn("[DayNightController]", err)
	end
end

function DayNightController.override(): string?
	return override
end

function DayNightController:Init()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		for key, v in Config.Sky.Common do
			pcall(function()
				(sky :: any)[key] = v
			end)
		end
	end
	Lighting.GeographicLatitude = Config.GeographicLatitude
end

function DayNightController:Start()
	-- streamed-in NightLight parts and respawned lamps take the current state at once
	CollectionService:GetInstanceAddedSignal("NightLight"):Connect(function(inst: Instance)
		if lightsOn ~= nil then
			setNightLight(inst, lightsOn)
		end
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("[DayNightController]", err)
			end
			-- every frame while a settings switch runs (or a setting just changed)
			local t0 = os.clock()
			while os.clock() - t0 < Config.UpdateInterval do
				task.wait()
				if fade ~= nil or (shownState ~= nil and settingState() ~= shownState) then
					break
				end
			end
		end
	end)
end

return DayNightController
