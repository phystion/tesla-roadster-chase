--!nonstrict
-- EngineVoice: the sound of one Roadster engine tier (CarFeelConfig.Engines): its on-load loops
-- crossfaded by rpm, the same loops muffled as the off-throttle layer, the idle, the turbo whistle,
-- the blow-off and limiter one-shots, an electric voice's stacked layers (the Aurora) and the
-- (switched-off) overrun crackle. Built on a parent, then mixed every frame from an engine state.
-- Moved out of EngineSoundController (2026-10-31) so the shop / garage rev (ShowcaseEngine: a virtual
-- engine blipped once) plays exactly what the road does (user: "aurora sounds poor. all revs sound
-- poor except the 1st two which are not supposed to sound better than last 2"; on 10-29, of the
-- Aurora: "the actual engine is perfect"). The mixing below is EngineSoundController's, unchanged.
--
-- API:
--   EngineVoice.newSound(id, parent, looped, maxDist?) -> Sound   (silent, 3D rolloff from EngineSound)
--   EngineVoice.oneShot(id, parent, volume, speed, maxDist?) -> Sound   (destroys itself)
--   EngineVoice.play(sound?, volume, speed)   starts / sets / stops a loop
--   EngineVoice.build(r, parent)   (re)builds r's sounds on parent for r.car's Engine attribute, or the
--                                  tier named r.engine when there is no car; sets r.profile, r.engineName,
--                                  r.parent, r.layers, r.idle, r.idleRef, r.crackle, r.turbo
--   EngineVoice.destroy(r)         its sounds gone
--   EngineVoice.sounds(r) -> { Sound }
--   EngineVoice.mix(r, st, base, dt, now, fire?)   one frame. st = { rpm, redline, throttle, pedal, gear,
--                                  cut, launch, judder, limiting }; r.speedK = road speed / top speed (a
--                                  voice pitches from it); fire(car, kind, power, own) for the exhaust /
--                                  shake events (nil: none). r keeps the mixer's state (load, timers ...).

local CarFeelConfig = require(script.Parent:WaitForChild("CarFeelConfig"))

local ES = CarFeelConfig.EngineSound
local GB = CarFeelConfig.Gearbox
local FEEL = CarFeelConfig.Feel
local GEARED = #GB.Ratios > 1 -- a gearbox (else single-speed: revs from road speed)

local EngineVoice = {}

function EngineVoice.newSound(id: string, parent: Instance, looped: boolean, maxDist: number?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = looped
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = ES.RollOffMin
	s.RollOffMaxDistance = maxDist or ES.RollOffMax
	s.Parent = parent
	return s
end
local newSound = EngineVoice.newSound

function EngineVoice.oneShot(id: string, parent: Instance, volume: number, speed: number, maxDist: number?)
	local s = newSound(id, parent, false, maxDist or 300)
	s.Volume = volume
	s.PlaybackSpeed = speed
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end
local oneShot = EngineVoice.oneShot

function EngineVoice.play(s: Sound?, vol: number, speed: number)
	if not s then
		return
	end
	if vol <= 0.002 then
		if s.IsPlaying then
			s:Stop()
		end
		return
	end
	if not s.IsPlaying then
		s.TimePosition = math.random() * math.max(s.TimeLength - 0.05, 0)
		s:Play()
	end
	s.Volume = vol
	s.PlaybackSpeed = speed
end
local play = EngineVoice.play

function EngineVoice.destroy(r)
	for _, l in r.layers or {} do
		l.on:Destroy()
		l.off:Destroy()
	end
	for _, s in { r.idle, r.crackle, r.turbo } do
		if s then
			s:Destroy()
		end
	end
	r.layers, r.idle, r.crackle, r.turbo = nil, nil, nil, nil
end

function EngineVoice.build(r, parent: Instance)
	EngineVoice.destroy(r)
	local prof, name
	if r.car then
		prof, name = CarFeelConfig.engineOf(r.car)
	else
		prof = CarFeelConfig.engine(r.engine)
		name = if CarFeelConfig.Engines[r.engine] then r.engine else CarFeelConfig.DefaultEngine
	end
	r.profile, r.engineName, r.parent = prof, name, parent
	r.layers = {}
	for i, e in prof.on do
		-- a tier's loop is { id, refRpm, fromRpm, toRpm, gain? }; a voice layer (CarFeelConfig.AuroraVoice)
		-- is { id, lo, hi, gain, flange? }: pitched from road speed, every layer at once
		local sid = e.id or e[1]
		local on = newSound(sid, parent, true)
		on.Name = "EngineOn" .. i
		if (prof.Rasp or 0) > 0 then
			local dist = Instance.new("DistortionSoundEffect")
			dist.Level = prof.Rasp
			dist.Parent = on
		end
		local off = newSound(sid, parent, true)
		off.Name = "EngineOff" .. i
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain = ES.OffEq.Low, ES.OffEq.Mid, ES.OffEq.High
		eq.Parent = off
		if e.flange then
			for _, s in { on, off } do
				local fl = Instance.new("FlangeSoundEffect")
				fl.Depth, fl.Rate, fl.Mix = e.flange.Depth or 0.45, e.flange.Rate or 0.3, e.flange.Mix or 0.5
				fl.Parent = s
			end
		end
		table.insert(r.layers, { on = on, off = off, ref = e[2] or 6000, from = e[3] or 0, to = e[4] or math.huge, w = 0, g = e.gain or e[5] or 1, lo = e.lo, hi = e.hi }) -- g: per-layer gain (CarFeelConfig)
	end
	r.idle = newSound(prof.idle[1], parent, true)
	r.idle.Name = "EngineIdle"
	r.idleRef = prof.idle[2]
	if prof.crackle and CarFeelConfig.Exhaust.Enabled then -- (the bursts' sound: off since 2026-10-28)
		r.crackle = newSound(prof.crackle, parent, true)
		r.crackle.Name = "Crackle"
	end
	if (prof.Turbo or 0) > 0 then
		r.turbo = newSound(CarFeelConfig.Sounds.Turbo, parent, true)
		r.turbo.Name = "TurboWhistle"
	end
end

function EngineVoice.sounds(r): { Sound }
	local list = {}
	for _, l in r.layers or {} do
		table.insert(list, l.on)
		table.insert(list, l.off)
	end
	for _, s in { r.idle, r.crackle, r.turbo } do
		if s then
			table.insert(list, s)
		end
	end
	return list
end

local function smooth01(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function EngineVoice.mix(r, st, base: number, dt: number, now: number, fire: ((Model?, string, number, boolean) -> ())?)
	local prof = r.profile
	local mode = FEEL
	local vol = base * (prof.Volume or 1) * (mode.Volume or 1)
	if r.own then
		-- my radio playing: lift my engine so the 2D radio doesn't bury it (eased in and out)
		local want = 0
		if r.car:GetAttribute("RadioOn") == true then
			local g = game:GetService("SoundService"):FindFirstChild("RoadsterRadio")
			want = if g and g:IsA("SoundGroup") then math.clamp(g.Volume, 0, 1) else 1
		end
		local cur = r.radioK or 0
		local step = dt / math.max(ES.RadioBoostTime or 0.3, 0.01)
		r.radioK = if want > cur then math.min(cur + step, want) else math.max(cur - step, want)
		vol *= 1 + ((ES.RadioBoost or 1) - 1) * r.radioK
	end
	local rpm = st.rpm
	r.rpm = rpm
	local rk = math.clamp(rpm / st.redline, 0, 1.05)
	local stutter = (mode.Stutter or 1) * (prof.Stutter or 1)
	local targetLoad = if st.cut then 0 else math.clamp(st.throttle * 1.4, 0, 1)
	r.load += (targetLoad - r.load) * math.clamp(dt * ES.LoadRate * (if targetLoad < r.load then 2 else 1), 0, 1)
	if st.cut and stutter > 0.3 then
		r.load = math.min(r.load, 0.12) -- the up-shift cut drops out at once
		if not r.inCut then
			r.inCut = true
			r.shiftCrackleUntil = now + ES.ShiftCrackle * math.min(stutter, 1.5)
		end
	elseif not st.cut then
		r.inCut = false
	end
	local load = r.load
	-- lift-off at high rpm: blow-off + crackle (+ ExhaustFx pops)
	-- a throttle tap at low revs: a blip spit (own pedal, or a remote car's load coming on)
	local pedalNow = st.pedal or 0
	if pedalNow > 0.6 and (r.prevPedal or 0) < 0.2 and rk < 0.5 and not st.cut and fire then
		fire(r.car, "Blip", rk, r.own)
	end
	r.prevPedal = pedalNow
	-- a lift = the load falling from on (> 0.7) to off (< 0.35) outside a shift's torque cut
	if load > 0.7 then
		r.liftArmed = true
	end
	local lifted = false
	if r.liftArmed and load < 0.35 and (st.pedal or 0) < 0.3 then
		r.liftArmed = false
		lifted = not st.cut and not st.limiting and now - r.shiftAt > 0.4
		if lifted and rk > 0.55 and not r.own and GEARED then
			r.judderUntil = now + CarFeelConfig.Gearbox.JudderTime
		end
	end
	if lifted and rk > ES.CrackleMinRpm then
		r.crackleUntil = now + ES.CrackleTime * (mode.Crackle or 1)
		r.crackleK = rk
		if fire then
			fire(r.car, "Lift", rk, r.own)
		end
		if prof.bov and (prof.Turbo or 0) > 0 and rk > ES.BovMinRpm then
			oneShot(prof.bov, r.parent, vol * 1.1 * prof.Turbo, 0.95 + math.random() * 0.1)
		end
	end
	r.prevLoad = load
	if st.launch and now - r.limiterAt < 0.2 then
		r.crackleUntil = math.max(r.crackleUntil, now + 0.25)
		r.crackleK = 1
	end
	if r.clunk then
		r.clunk = false
		if not prof.voice then -- (an electric voice has no gearbox clunk)
			oneShot(CarFeelConfig.Sounds.Shift, r.parent, vol * 0.9, 1.05 + math.random() * 0.2, 120)
		end
	end
	local dip = if now < r.dipUntil and not prof.voice then 1 - ES.LimiterDip * math.min(stutter, 1.3) else 1
	if now - r.limiterAt < 0.01 and prof.limiter and (r.lastLimiterSound or 0) < now - 0.35 then
		r.lastLimiterSound = now
		oneShot(prof.limiter, r.parent, vol * 0.9, 1, 220)
	end
	-- on / off layers crossfaded by rpm, each pitched from its recording rpm
	local layers = r.layers
	local n = #layers
	local revScale = prof.RevScale or 1
	local mix = { rpm = rpm, load = load, gear = st.gear, layers = {} }
	local sk = math.min(r.speedK or 0, 1.25) -- road speed / top speed (voices)
	for i, l in layers do
		local w = 1
		if prof.stack then
			-- a voice: every layer at once
		elseif i > 1 then
			local prev = layers[i - 1]
			w *= smooth01((rpm - l.from) / math.max(prev.to - l.from, 1))
		end
		if i < n and not prof.stack then
			local nxt = layers[i + 1]
			w *= 1 - smooth01((rpm - nxt.from) / math.max(l.to - nxt.from, 1))
		end
		w = math.sqrt(math.max(w, 0))
		local pitch = if l.lo then l.lo + (l.hi - l.lo) * sk ^ 0.8 else math.clamp(rpm / l.ref * revScale, ES.PitchMin, ES.PitchMax)
		local body = if prof.voice then 0.35 + 0.65 * math.min(sk, 1) else 0.3 + 0.7 * math.min(rk, 1)
		local onV = vol * w * body * load * dip * (l.g or 1)
		local jd = st.judder or 0
		local offV = vol * w * ES.OffVolume * (1 - load) * (0.15 + 0.85 * math.min(if prof.voice then sk else rk, 1)) * (1 - ES.JudderDepth * jd) * (l.g or 1)
		play(l.on, onV, pitch)
		play(l.off, offV, pitch * ES.OffPitch * (1 - 0.03 * jd))
		table.insert(mix.layers, { on = onV, off = offV, pitch = pitch })
	end
	local idleK = 1 - smooth01((rpm - ES.IdleFadeRpm[1]) / (ES.IdleFadeRpm[2] - ES.IdleFadeRpm[1]))
	local idleV = vol * 0.7 * idleK
	local idleP = math.clamp(rpm / r.idleRef, 0.85, 1.6)
	play(r.idle, idleV, idleP)
	mix.idle = idleV
	-- crackle loop after a lift (and on the launch limiter)
	local cr = 0
	if r.crackle and now < r.crackleUntil then
		local left = (r.crackleUntil - now) / math.max(ES.CrackleTime, 0.1)
		cr = vol * 0.75 * (prof.Pops or 1) * math.min(mode.Crackle or 1, 1.5) * math.clamp(left, 0, 1) * (0.5 + 0.5 * r.crackleK) * (1 - load)
		if st.launch then
			cr = vol * 0.6 * (prof.Pops or 1)
		end
	end
	-- the overrun burble: coasting off the throttle at revs, fading as they drop, with the odd pop
	local coasting = (st.pedal or 0) < 0.2 and not st.cut and not st.limiting
	local overrun = if coasting then (1 - load) * math.clamp((rk - ES.OverrunMinRpm) / 0.4, 0, 1) * math.min(stutter, 1.5) * math.min(mode.Crackle or 1, 1.5) else 0
	if r.crackle and overrun > 0 and not st.cut then
		cr = math.max(cr, vol * ES.OverrunBurble * (prof.Pops or 1) * overrun)
		if overrun > 0.25 and now >= (r.nextOverrunPop or 0) then
			r.nextOverrunPop = now + (0.15 + math.random() * 0.3) / overrun
			if fire then
				fire(r.car, "Overrun", rk, r.own)
			end
		end
	end
	if r.crackle and r.shiftCrackleUntil and now < r.shiftCrackleUntil then
		cr = math.max(cr, vol * 0.7 * (prof.Pops or 1) * math.min(stutter, 1.5))
	end
	if st.limiting then
		cr = math.max(cr, vol * 0.35 * (prof.Pops or 1) * math.min(stutter, 1.5))
	end
	play(r.crackle, cr, 0.96 + 0.08 * math.sin(now * 7))
	mix.crackle = cr
	mix.judder = st.judder or 0
	-- turbo whistle under load
	if r.turbo then
		local tv = vol * 0.3 * (prof.Turbo or 0) * load * rk * rk
		play(r.turbo, tv, 0.75 + 0.65 * rk)
		mix.turbo = tv
	end
	r.mix = mix
end

return EngineVoice
