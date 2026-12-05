--!nonstrict
-- EngineSoundController: every car near you makes its sound, locally on each client.
--  * Police and other non-A-Chassis cars: the engine hum (Config.Sounds.Engine), louder and
--    higher with speed (ported from the reference game).
--  * Roadsters (A-Chassis cars), 2026-10-20 feel pass: a layered combustion engine per engine
--    tier (car attribute "Engine": Stock / Sport / Race / Hyper, CarFeelConfig.Engines):
--      - on-load loops crossfaded by rpm (one or two recordings per tier), each pitched from
--        the rpm against the rpm it was recorded at;
--      - the same loops through a muffling EQ as the off-throttle (overrun) layer, crossfaded
--        with the on layer by engine load;
--      - an idle loop under ~2600 rpm; a turbo whistle under load (turbo tiers);
--      - the rev limiter: a volume dip on every fuel cut (+ the tier's limiter one-shot);
--      - shift clunk on each gear change; on lift-off at high rpm a blow-off (turbo tiers)
--        and an overrun crackle loop (the pops and flames are ExhaustFxController's).
--    Your own car reads the real AChassis/Drive state (engineRpm, throttle, gear, the shift
--    being made, limiter cuts). Other players' cars rebuild it from replicated attributes
--    (Gear, EngineLoad, Engine; CarFxService mirrors them, no per-frame traffic):
--    rpm from road speed x the gear ratio, an upshift torque cut when Gear rises, a limiter
--    bounce when the estimate reaches the redline under load.
--    SINGLE-SPEED since 2026-10-28 (user: "make it so there arent gears anymore"; one ratio in
--    CarFeelConfig.Gearbox): every car's revs come from road speed (CarFeelConfig.heardRpm), so
--    there are no gear steps, shift clunks, limiter bounces, bog or judder; the tiers' voices are
--    unchanged (user: "current engine sound is fine", "honestly all of them are"). The overrun
--    crackle is switched off with the exhaust pops (CarFeelConfig.Exhaust.Enabled; kept, "save
--    the burst flame vfx + sfx just in case. but it should not be active"). One drive feel
--    (CarFeelConfig.Feel) scales loudness since the drive modes went.
--    A voice tier (2026-10-28, CarFeelConfig.Engines.Aurora, the Roadster Aurora pass's engine: `voice`,
--    `stack`, layers with lo / hi) plays stacked electric / sci-fi layers pitched from ROAD SPEED (no gear
--    steps, no shift clunk, crackle, limiter or blow-off) instead of combustion loops.
--  * Jets: FLY ignites with a whoosh (DP VEXA blow-off 112954561712691, pitched down), BOOST
--    hisses (DP VEXA turbo whine 240323039, pitched up) and FLY hums (DP VEXA turbo spool
--    10185333704, pitched down) while held.
--  * Crashes (user's set, 2026-10-20): 7340406427, 7340406517, 7340406603, one at random per
--    crash (never the same twice in a row), pitch +-8 %, volume and pitch by severity, played
--    at the impact point, one per car per CrashCooldown. Prop hits never use them
--    (PropController plays its own; prop bumps stay under the chassis crash threshold).
--    Loud (user: "make car crashing sound much louder"): your own car's hard hits play at
--    CRASH_VOL[2], light ones still at CRASH_VOL[1], heard out to CRASH_RANGE; they go through
--    the SoundGroup "RoadsterCrash" (inside SettingsController's SFX group). Nothing ducks on a
--    crash (2026-10-23, user: "dont adjust radio when crashed", "no need to lower engine
--    audio"): no side-chained compressor on the music / radio, no engine duck.
--  * Radio on (2026-10-23, user: "make it so the engine is louder when the radio is on"): while
--    your own car's radio plays, your engine is lifted x ES.RadioBoost (scaled by the radio
--    volume setting, 0 when muted), eased over ES.RadioBoostTime, so the 2D radio at full
--    volume doesn't bury it. Radio off = the normal mix.
-- Events (for ExhaustFxController / CarShakeController):
--   EngineSoundController.Events:Connect(fn(car, kind, power, own))
--     kind = "Upshift" | "Downshift" | "Lift" | "Limiter"; power 0-1 (rpm share)
-- The engine voice itself (building the tier's sounds, the per-frame mix) is Shared/EngineVoice since
-- 2026-10-31, shared with the shop / garage rev (ShowcaseEngine); this controller feeds it each car's state.
-- Studio test hooks: EngineSoundController.mix(car?) -> current layer table;
--   EngineSoundController.record(seconds) then .recorded() -> samples at 20 Hz (own car).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local Tune = require(Shared:WaitForChild("AChassis"):WaitForChild("Tune"))
local Net = require(Shared:WaitForChild("Net"))
local CopView = require(Shared:WaitForChild("CopView"))
local EngineVoice = require(Shared:WaitForChild("EngineVoice"))

local player = Players.LocalPlayer
local ES = CarFeelConfig.EngineSound
local GB = CarFeelConfig.Gearbox
local FEEL = CarFeelConfig.Feel
local GEARED = #GB.Ratios > 1 -- a gearbox (else single-speed: revs from road speed)

local EngineSoundController = {}
local eventBus = Instance.new("BindableEvent")
EngineSoundController.Events = eventBus.Event

local MAX_VOLUME = 0.32 -- police hum
local OWN_HUM = 0.42
local SND = {
	CrashSet = { "rbxassetid://7340406427", "rbxassetid://7340406517", "rbxassetid://7340406603" },
	Ignite = "rbxassetid://112954561712691",
	BoostLoop = "rbxassetid://240323039",
	FlyLoop = "rbxassetid://10185333704",
}
-- Sounds kept loaded (2026-11-06, user: "right now dont hear sfx when crashing into cars": a minute with no internet in a test, and none of the
-- crash set had loaded yet): one silent copy of each one-shot sound (the crash set, the FLY ignite, the engines' blow-offs) in
-- SoundService.RoadsterPreload, made at the start. A copy not loaded KEEP_RETRY x its tries s after it was made (at most 6 x) is made again: a
-- new Sound asks for its asset again. A crash picks only sounds whose copy has loaded (any of them while none has).
local KEEP_RETRY = 10
local kept: { [string]: { sound: Sound, at: number, tries: number } } = {}
local keepFolder: Folder? = nil
local CRASH_COOLDOWN = 0.45
local CRASH_VOL = { 1.1, 3.2 } -- own car: light bump .. hard hit (other cars x 0.75)
local CRASH_RANGE = { 30, 700 } -- RollOffMin / Max
local crashGroup: SoundGroup? = nil
local CRASH_MIN = 45 -- studs/s of sudden velocity change on other cars

type Layer = { on: Sound, off: Sound, ref: number, from: number, to: number, w: number }
local recs: { [Model]: any } = {}
local DriveController: any = nil
local lastCrashId = 0
local recording: { any }? = nil
local recordUntil = 0
local recordAcc = 0
local netLast = { Gear = -math.huge, Load = -math.huge }
local netSent = { Gear = nil, Load = nil }
local netWant = { Gear = nil, Load = nil }

local newSound = EngineVoice.newSound
local oneShot = EngineVoice.oneShot
local play = EngineVoice.play

local function fire(car: Model, kind: string, power: number, own: boolean)
	eventBus:Fire(car, kind, power, own)
end

---------------------------------------------------------------------------------------------
-- Records
---------------------------------------------------------------------------------------------
-- the tier's sounds on the chassis (Shared/EngineVoice; rebuilt when the Engine attribute changes)
local destroyEngine = EngineVoice.destroy
local buildEngine = EngineVoice.build

local function recFor(car: Model, own: boolean)
	local r = recs[car]
	if r and r.hum.Parent then
		return r
	end
	local ch = car.PrimaryPart
	if not ch then
		return nil
	end
	local hum = newSound(Config.Sounds.Engine, ch, true, ES.HearDistance)
	hum.Name = "EngineLocal"
	r = {
		car = car, own = own, hum = hum, ac = car:GetAttribute("AChassis") == true,
		jetsOn = false, lastImpact = -math.huge, crashAt = -math.huge, lastVel = nil,
		load = 0, rpm = 0, lastShiftSeq = nil, lastLimiterSeq = nil, lastGear = nil,
		shiftCutUntil = 0, shiftDir = 0, shiftAt = -math.huge, shiftDur = 0, dipUntil = 0,
		crackleUntil = 0, crackleK = 0, prevLoad = 0, limiterAt = -math.huge, acc = 0,
		tuneTop = nil, fd = nil, wdr = nil, ratios = nil, mix = {},
	}
	if r.ac then
		buildEngine(r, ch)
		r.boost = newSound(SND.BoostLoop, ch, true)
		r.boost.Name = "BoostJet"
		r.fly = newSound(SND.FlyLoop, ch, true)
		r.fly.Name = "FlyJets"
	end
	recs[car] = r
	return r
end

local function all(r): { Sound }
	local list = { r.hum, r.idle, r.crackle, r.turbo, r.boost, r.fly }
	for _, l in r.layers or {} do
		table.insert(list, l.on)
		table.insert(list, l.off)
	end
	return list
end

local function stopAll(r)
	for _, s in all(r) do
		if s and s.IsPlaying then
			s:Stop()
		end
	end
end

---------------------------------------------------------------------------------------------
-- Crashes
---------------------------------------------------------------------------------------------
-- The crash SoundGroup (inside the SFX group so the settings' volume still applies). No
-- side-chained duck on anything (user: "dont adjust radio when crashed"; the old "CrashDuck"
-- compressor on RoadsterMusic is gone).
local function crashSoundGroup(): SoundGroup
	local SoundService = game:GetService("SoundService")
	if not crashGroup or not crashGroup.Parent then
		local g = Instance.new("SoundGroup")
		g.Name = "RoadsterCrash"
		g.Volume = 1
		g.Parent = SoundService:FindFirstChild("RoadsterSfx") or SoundService
		crashGroup = g
	end
	return crashGroup :: SoundGroup
end

-- A silent copy of this sound in SoundService.RoadsterPreload, made again while it hasn't loaded (KEEP_RETRY).
local function keep(id: string)
	local k = kept[id]
	if k and k.sound.Parent and (k.sound.IsLoaded or os.clock() - k.at < KEEP_RETRY * math.min(6, k.tries)) then
		return
	end
	if not keepFolder or not keepFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "RoadsterPreload"
		f.Parent = game:GetService("SoundService")
		keepFolder = f
	end
	if k then
		k.sound:Destroy()
	end
	local s = Instance.new("Sound")
	s.Name = "Kept"
	s.SoundId = id
	s.Volume = 0
	s.Parent = keepFolder
	kept[id] = { sound = s, at = os.clock(), tries = if k then k.tries + 1 else 1 }
end

local function keptLoaded(id: string): boolean
	local k = kept[id]
	return k ~= nil and k.sound.IsLoaded
end

-- The one-shot sounds kept loaded: the crash set, the FLY ignite and every engine's blow-off.
local function keepList(): { string }
	local list = table.clone(SND.CrashSet)
	table.insert(list, SND.Ignite)
	local seen: { [string]: boolean } = {}
	for _, prof in CarFeelConfig.Engines do
		if type(prof) == "table" and type(prof.bov) == "string" and not seen[prof.bov] then
			seen[prof.bov] = true
			table.insert(list, prof.bov)
		end
	end
	return list
end
EngineSoundController.debugKept = { kept = kept, keep = keep, loaded = keptLoaded, list = keepList } -- (tests)

-- Which of the crash set plays: one whose kept copy has loaded (never the same twice in a row while another has), any while none has.
local function pickCrash(): number
	local choices: { number } = {}
	for i, id in SND.CrashSet do
		if keptLoaded(id) and i ~= lastCrashId then
			table.insert(choices, i)
		end
	end
	if #choices == 0 and keptLoaded(SND.CrashSet[lastCrashId] or "") then
		table.insert(choices, lastCrashId)
	end
	local pick
	if #choices > 0 then
		pick = choices[math.random(1, #choices)]
	else
		pick = math.random(1, #SND.CrashSet)
		if pick == lastCrashId then
			pick = pick % #SND.CrashSet + 1
		end
	end
	lastCrashId = pick
	return pick
end
EngineSoundController.debugKept.pick = pickCrash

-- own (optional) overrides the record's: a car hitting me on foot counts as my own; gain (optional) scales the volume.
local function crash(r, severity: number, at: Vector3?, own: boolean?, gain: number?)
	local now = os.clock()
	if now - r.crashAt < CRASH_COOLDOWN then
		return
	end
	-- a traffic car (it ran someone over) has no Model here, only the point
	local holder: Instance? = r.car and r.car.PrimaryPart
	if not holder and not at then
		return
	end
	r.crashAt = now
	local pick = pickCrash()
	local k = math.clamp((severity - 15) / 75, 0, 1) -- light bump .. hard hit
	local loud = if own == nil then r.own else own
	local vol = (CRASH_VOL[1] + (CRASH_VOL[2] - CRASH_VOL[1]) * k) * (if loud then 1 else 0.75) * (gain or 1)
	local pitch = (1.06 - 0.12 * k) * (0.92 + math.random() * 0.16)
	if at then
		local a = Instance.new("Attachment")
		a.Name = "CrashPoint"
		a.WorldPosition = at
		a.Parent = workspace.Terrain
		holder = a
		task.delay(5, function()
			a:Destroy()
		end)
	end
	local s = oneShot(SND.CrashSet[pick], holder :: Instance, vol, pitch, CRASH_RANGE[2])
	s.RollOffMinDistance = CRASH_RANGE[1]
	s.SoundGroup = crashSoundGroup()
end

---------------------------------------------------------------------------------------------
-- Engine state
---------------------------------------------------------------------------------------------
-- other players' cars: gearing from their upgrade attributes (cached until TopSpeed changes)
local function gearing(r)
	local top = r.car:GetAttribute("TopSpeed")
	if r.fd and r.tuneTop == top then
		return
	end
	local t = Tune.forCar(r.car)
	r.tuneTop = top
	r.fd = t.FinalDrive * t.FDMult
	r.wdr = 2 * t.Rig.WheelRadius * math.pi / 60
	r.ratios = t.Ratios
end

local function ownState(r, sim, now: number)
	local d = sim.drive
	if not d then
		return nil
	end
	local st = {
		rpm = d.engineRpm or d.rpm or 0,
		redline = d.redline or GB.Redline,
		throttle = d.throttle or 0,
		pedal = d.pedal or d.InThrot or 0, -- the raw foot (InThrot ramps too slowly for a quick tap)
		gear = d.gear or 0,
		cut = d.Shifting == true and d.shiftDir > 0,
		launch = d.launch == true,
		judder = d.judder or 0,
		limiting = d.limiting == true,
	}
	-- shift / limiter events straight from the gearbox
	if r.lastShiftSeq ~= d.shiftSeq then
		if r.lastShiftSeq ~= nil then
			local up = (d.shiftDir or 0) > 0
			fire(r.car, if up then "Upshift" else "Downshift", math.clamp((d.shiftFrom or st.rpm) / st.redline, 0, 1), true)
			r.clunk = true
			r.shiftAt = now
		end
		r.lastShiftSeq = d.shiftSeq
	end
	if r.lastLimiterSeq ~= d.limiterSeq then
		if r.lastLimiterSeq ~= nil then
			r.dipUntil = now + 0.07
			r.limiterAt = now
			fire(r.car, "Limiter", 1, true)
		end
		r.lastLimiterSeq = d.limiterSeq
	end
	-- mirror gear + load for everyone else (CarFxService), only on change, rate-limited
	netWant.Gear = st.gear
	netWant.Load = if st.pedal > 0.25 then 1 else 0
	for kind, v in netWant do
		if v ~= netSent[kind] and now - netLast[kind] > 0.1 then
			netSent[kind] = v
			netLast[kind] = now
			Net.send("CarFx", kind, v)
		end
	end
	return st
end

local function remoteState(r, ch: BasePart, now: number)
	gearing(r)
	local car = r.car
	local gear = car:GetAttribute("Gear") or 1
	local loadOn = car:GetAttribute("EngineLoad") == 1
	local redline = GB.Redline
	local mode = FEEL
	if r.lastGear ~= gear then
		if r.lastGear ~= nil and gear >= 1 and r.lastGear >= 1 then
			local up = gear > r.lastGear
			local prof = r.profile or CarFeelConfig.engine(nil)
			local dur = if up then GB.ShiftUpTime * (prof.ShiftTime or 1) * (mode.ShiftTime or 1) else GB.ShiftDnTime
			r.shiftDir, r.shiftAt, r.shiftDur = if up then 1 else -1, now, dur
			if not up and car:GetAttribute("EngineLoad") ~= 1 then
				r.judderUntil = now + CarFeelConfig.Gearbox.JudderTime
			end
			fire(car, if up then "Upshift" else "Downshift", math.clamp(r.rpm / redline, 0, 1), false)
			r.clunk = true
		end
		r.lastGear = gear
	end
	local v = ch.AssemblyLinearVelocity.Magnitude
	local ratio = (r.ratios and r.ratios[gear + 2]) or 1
	local target = if gear == 0 then GB.IdleRPM else v / (r.wdr or 0.136) * ratio * (r.fd or 9)
	if not GEARED then
		-- single-speed: from road speed, like the driver's own (AChassis/Drive engineRpm)
		target = CarFeelConfig.heardRpm(r.speedK or 0, if loadOn then 1 else 0)
	elseif (gear == 1 or gear == -1) and loadOn then
		target = math.max(target, GB.LaunchRPM)
	end
	target = math.clamp(target, GB.IdleRPM, redline)
	-- upshift: the rpm falls over the shift; downshift: a quick blip
	local k = math.clamp((now - r.shiftAt) / math.max(r.shiftDur, 0.05), 0, 1)
	local rate = if k < 1 then 26000 else 16000
	r.estRpm = (r.estRpm or target) + math.clamp(target - (r.estRpm or target), -rate * 0.05, rate * 0.05)
	local cut = r.shiftDir > 0 and k < 1
	-- limiter estimate: on the redline under load below top gear
	if loadOn and r.estRpm >= redline * 0.985 and gear < #CarFeelConfig.Gearbox.Ratios and now - r.limiterAt > 0.09 then
		r.limiterAt = now
		r.dipUntil = now + 0.07
		fire(car, "Limiter", 1, false)
	end
	-- launch bog: the load comes on at a standstill -> the revs sag, then catch (a gearbox only)
	if GEARED and loadOn and not r.wasLoaded and v < 3 then
		r.bogUntil = now + CarFeelConfig.Gearbox.BogTime
	end
	r.wasLoaded = loadOn
	if r.bogUntil and now < r.bogUntil then
		local b = (r.bogUntil - now) / CarFeelConfig.Gearbox.BogTime
		r.estRpm = GB.IdleRPM + (r.estRpm - GB.IdleRPM) * (1 - 0.55 * b * math.min(mode.Stutter or 1, 1.5))
	end
	-- engine-braking judder after a lift or a down-shift from high revs
	local judder = 0
	if not loadOn and r.judderUntil and now < r.judderUntil and v > 12 then
		local fade = (r.judderUntil - now) / CarFeelConfig.Gearbox.JudderTime
		local revs = math.clamp((r.estRpm / redline - 0.3) / 0.5, 0, 1)
		judder = (if (now * CarFeelConfig.Gearbox.JudderHz) % 1 < 0.5 then 1 else 0) * fade * revs * math.min(mode.Stutter or 1, 1.5)
	end
	return { rpm = r.estRpm, redline = redline, throttle = if loadOn and not cut then 1 else 0, pedal = if loadOn then 1 else 0, gear = gear, cut = cut, launch = false, judder = judder }
end

---------------------------------------------------------------------------------------------
-- Mixing
---------------------------------------------------------------------------------------------
-- (the per-frame mix is Shared/EngineVoice.mix since 2026-10-31)

local function update(dt: number, ownOnly: boolean)
	local cam = workspace.CurrentCamera
	local cars = workspace:FindFirstChild("Cars")
	if not cam or not cars then
		return
	end
	local now = os.clock()
	local at = cam.CFrame.Position
	local driving = player:GetAttribute("ClientMode") == "Driving"
	if not ownOnly then
		for car, r in recs do
			if not car.Parent or not r.hum.Parent then
				destroyEngine(r)
				for _, s in { r.hum, r.boost, r.fly } do
					if s then
						s:Destroy()
					end
				end
				recs[car] = nil
			end
		end
	end
	local ownSim = DriveController and DriveController.sim()
	for _, car in cars:GetChildren() do
		if not car:IsA("Model") then
			continue
		end
		local ch = car.PrimaryPart
		if not ch then
			continue
		end
		local own = car:GetAttribute("Owner") == player.UserId and car:GetAttribute("Police") ~= true
		if ownOnly ~= own then
			continue
		end
		-- parked player cars (attribute Driver = 0) are silent; AI police have no Driver attribute;
		-- another player's cops are silent here (not shown: Shared/CopView, 2026-10-29)
		local parked = car:GetAttribute("Driver") == 0
		local hidden = car:GetAttribute("Police") == true and not CopView.shows(car)
		local inRange = not hidden and (ch.Position - at).Magnitude < ES.HearDistance and (if own then driving else not parked)
		local r = if inRange then recFor(car, own) else recs[car]
		if not r then
			continue
		end
		if not inRange or car:GetAttribute("Frozen") == true then
			stopAll(r)
			continue
		end
		local v = ch.AssemblyLinearVelocity
		local speed = v.Magnitude
		local top = car:GetAttribute("TopSpeed") or DriveConfig.TopSpeed
		local k = math.clamp(speed / top, 0, 1.3)
		r.speedK = k -- a voice (Aurora) pitches from this, not the revs
		if not r.ac then
			if not r.hum.IsPlaying then
				r.hum:Play()
			end
			local boost = car:GetAttribute("BoostActive") == true
			r.hum.Volume = MAX_VOLUME * (0.35 + 0.65 * math.min(k, 1))
			r.hum.PlaybackSpeed = 0.7 + 0.6 * k + (if boost then 0.12 else 0)
			continue
		end
		if r.hum.IsPlaying then
			r.hum:Stop()
		end
		-- engine tier changed (progression): rebuild the layers
		local _, en = CarFeelConfig.engineOf(car)
		if en ~= r.engineName then
			buildEngine(r, ch)
		end
		local sim = if own and ownSim and ownSim.model == car then ownSim else nil
		local st
		if sim then
			st = ownState(r, sim, now)
			local a = sim.arcade
			if a and a.impactAt ~= r.lastImpact then
				r.lastImpact = a.impactAt
				local hit = a.impact or 0
				-- a fresh impact only (an old one the car had before this record = no sound). It used
				-- to skip the first change it saw, and as impactAt starts at -math.huge that was the
				-- first real hit: "first car you hit doesnt play a sound" (2026-10-27)
				if now - a.impactAt < 0.5 and hit > 0 then
					crash(r, hit, ch.Position + ch.CFrame.LookVector * 3)
				end
			end
		else
			st = remoteState(r, ch, now)
			-- crashes on other cars: a sudden velocity change between ticks
			if r.lastVel then
				local dvv = v - r.lastVel
				local dv = dvv.Magnitude
				if dv > CRASH_MIN then
					local dir = if dv > 0 then -dvv.Unit else Vector3.zero
					crash(r, dv, ch.Position + dir * 3)
				end
			end
			r.lastVel = v
		end
		if st then
			EngineVoice.mix(r, st, if own then ES.OwnVolume else ES.RemoteVolume, dt, now, fire)
		end
		-- jets
		local ownJets = if own and DriveController then DriveController.state() else nil
		local boostOn = if ownJets then ownJets.boostActive else car:GetAttribute("BoostActive") == true
		local flyOn = if ownJets then ownJets.flying else car:GetAttribute("Flying") == true
		if flyOn and not r.jetsOn then
			oneShot(SND.Ignite, ch, if own then 0.9 else 0.6, 0.75)
		end
		r.jetsOn = flyOn
		play(r.boost, if boostOn then 0.5 * (if own then 1 else 0.7) else 0, 1.7 + 0.15 * math.min(k, 1))
		play(r.fly, if flyOn then 0.4 * (if own then 1 else 0.7) else 0, 0.7 + 0.15 * math.min(k, 1))
		if own and recording and now <= recordUntil then
			recordAcc += dt
			if recordAcc >= 0.05 then
				recordAcc = 0
				local m = r.mix
				table.insert(recording, {
					t = now, speed = speed, rpm = math.floor(m.rpm or 0), gear = m.gear, load = math.floor((m.load or 0) * 100) / 100,
					on = (m.layers[1] and m.layers[1].on) or 0, off = (m.layers[1] and m.layers[1].off) or 0,
					on2 = (m.layers[2] and m.layers[2].on) or 0, pitch = (m.layers[1] and m.layers[1].pitch) or 0,
					idle = m.idle or 0, crackle = m.crackle or 0, cut = st and st.cut or false,
				})
			end
		end
	end
end

-- Studio test hooks ---------------------------------------------------------------------
function EngineSoundController.mix(car: Model?)
	local c = car or (DriveController and DriveController.getCar())
	local r = c and recs[c]
	return r and r.mix
end

function EngineSoundController.record(seconds: number)
	recording = {}
	recordUntil = os.clock() + (tonumber(seconds) or 10)
	recordAcc = 0
end

function EngineSoundController.recorded()
	return recording
end

-- A one-off crash-set hit at a point (PedHitController: a car ran someone over). severity in
-- studs/s like a car crash; own = my car, or me hit on foot (louder). car is nil for traffic. gain scales the volume.
function EngineSoundController.impact(car: Model?, severity: number, at: Vector3, own: boolean?, gain: number?)
	local r = car and recs[car]
	if not r then
		r = { crashAt = -math.huge, own = own == true, car = car }
	end
	crash(r, severity, at, own == true, gain)
end

function EngineSoundController:Init() end

function EngineSoundController:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	-- the one-shot sounds kept loaded, checked again every KEEP_RETRY s (keep)
	task.spawn(function()
		local list = keepList()
		while true do
			for _, id in list do
				keep(id)
			end
			task.wait(KEEP_RETRY)
		end
	end)
	local acc = 0
	-- own car every frame (the rpm moves fast), everyone else at 20 Hz
	RunService.Heartbeat:Connect(function(dt)
		local ok1, err1 = pcall(update, dt, true)
		if not ok1 then
			warn("[EngineSoundController]", err1)
		end
		acc += dt
		if acc >= ES.TickRemote then
			local ok2, err2 = pcall(update, acc, false)
			if not ok2 then
				warn("[EngineSoundController]", err2)
			end
			acc = 0
		end
	end)
end

return EngineSoundController
