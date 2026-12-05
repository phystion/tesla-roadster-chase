--!nonstrict
-- ShowcaseEngine: the engine sound of a showcase car, shared by the shop's whole-car views
-- (UI/ItemVisual, one 2D player) and the garage turntable (Showroom, 3D from the stage): ONE rev
-- each time an engine card is clicked, then silence (2026-10-31, user: "fix it when i hover a engine
-- it plays the sound when i move. Play the sound just once when clicking on card not equipping it when
-- selected in game", "just make it play once like reved and then stop. same for first two engines.
-- same for aurora engine too"). Every engine revs (Config.engineSoundInShop). Two kinds of rev:
--   * LOOP (Stock, Sport, Race): the tier's top loop swept by hand, the rev the user liked (user: "all
--     revs sound poor except the 1st two", then "their sounds were good before why did you change it",
--     "Yes, put them back"): loud at once (ATTACK), the revs shoot up over RISE s and fall back
--     (FALL), faded over the last RELEASE s; the loop pitched x LO .. HI along the revs.
--   * VOICE (Hyper, the Aurora: CarFeelConfig ShowcaseVoice): the REAL engine voice (Shared/EngineVoice,
--     the mix your car plays on the road: both loops, the distortion of a raspy tier, the Aurora's three
--     layers) held on the throttle while the revs rise from V_FROM to V_TOP x the redline and fall back,
--     faded out at the end (an electric voice's road-speed share does the same up to PEAK). Never off the
--     throttle and never down to idle, so nothing else (overrun, blow-off, idle) follows the rev (user:
--     "aurora sounds poor", then "just fix it so it doesnt change the engine sound afterwards").
--
-- API: ShowcaseEngine.new(parent, prefix, setup?) -> player   its Sounds go in parent, named
--        <prefix>...; setup(sound) runs on each new Sound (e.g. a 3D rolloff)
--      player:rev(engine)          one rev of that engine (a CarFeelConfig.Engines key); a new call
--                                  restarts it
--      player:step(dt) -> bool     every frame while it sounds; false once it is over (all stopped)
--      player:stop()               silent at once

local CarFeelConfig = require(script.Parent:WaitForChild("CarFeelConfig"))
local EngineVoice = require(script.Parent:WaitForChild("EngineVoice"))

local GB = CarFeelConfig.Gearbox
local ES = CarFeelConfig.EngineSound

local ShowcaseEngine = {}
ShowcaseEngine.__index = ShowcaseEngine

-- LOOP
local REV_VOLUME = 0.5
local REV_TIME, RISE = 1.3, 0.3 -- seconds: the whole rev, and its climb to the top
local ATTACK, RELEASE = 0.05, 0.3 -- seconds: loud at once, fades out at the end
local FALL = 3.2 -- how fast the revs drop back after the top (per second)
local LO, HI = 0.6, 1.2 -- a combustion engine's top loop: PlaybackSpeed at idle .. at the top
local PEAK = 0.8 -- an electric voice: road speed / top speed at the top of the rev
-- VOICE (same timing; the revs as a share of the redline)
local V_FROM, V_TOP = 0.42, 0.9 -- above the idle's fade-out (EngineSound.IdleFadeRpm), up to near the redline
local V_PEAK = 0.85 -- an electric voice: road speed / top speed at the top
local V_BASE = ES.OwnVolume -- as loud as your own car on the road

-- the revs of a rev at t seconds (0 .. 1 .. back) and its loudness envelope
local function shape(t: number): (number, number)
	local revs = if t < RISE then math.sin(t / RISE * math.pi / 2) else math.exp(-(t - RISE) * FALL)
	local amp = math.min(1, t / ATTACK) * math.clamp((REV_TIME - t) / RELEASE, 0, 1)
	return revs, amp
end

function ShowcaseEngine.new(parent: Instance, prefix: string, setup: ((Sound) -> ())?)
	return setmetatable({
		parent = parent,
		prefix = prefix,
		setup = setup,
		revT = nil,
		mode = nil, -- "loop" | "voice" while revving
		-- LOOP
		revs = {}, -- rev Sounds, reused across engines
		layers = {}, -- the revving engine's layers (CarFeelConfig rows)
		stack = false,
		def = nil,
		-- VOICE
		r = nil, -- the EngineVoice record of the engine revving
	}, ShowcaseEngine)
end

function ShowcaseEngine:_sound(name: string): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.Looped = true
	if self.setup then
		self.setup(s)
	end
	s.Parent = self.parent
	return s
end

-- LOOP: the rev layers: a combustion engine's top loop ({ id, rpm, lo, hi, gain }), or every layer of
-- an electric voice ({ id, lo, hi, gain, flange? })
function ShowcaseEngine:_load(def)
	local on = def.on or {}
	self.layers = if def.stack then on elseif #on > 0 then { on[#on] } else {}
	self.stack = def.stack == true
	for i, e in self.layers do
		local r = self.revs[i] or self:_sound(self.prefix .. "Rev" .. i)
		self.revs[i] = r
		r:Stop()
		r.SoundId = e.id or e[1]
		local fl = r:FindFirstChildOfClass("FlangeSoundEffect")
		if e.flange then
			fl = fl or Instance.new("FlangeSoundEffect")
			fl.Depth, fl.Rate, fl.Mix = e.flange.Depth or 0.45, e.flange.Rate or 0.3, e.flange.Mix or 0.5
			fl.Parent = r
		elseif fl then
			fl:Destroy()
		end
	end
	for i = #self.layers + 1, #self.revs do
		self.revs[i]:Stop()
	end
end

-- VOICE: the road's voice of that engine (rebuilt when the engine changes)
function ShowcaseEngine:_voice(engine: string)
	local r = self.r
	if r and r.engine == engine then
		return r
	end
	if r then
		EngineVoice.destroy(r)
	end
	r = {
		engine = engine, own = false, load = 0, rpm = GB.IdleRPM, speedK = 0, shiftAt = -math.huge,
		dipUntil = 0, crackleUntil = 0, crackleK = 0, prevLoad = 0, limiterAt = -math.huge, mix = {},
	}
	EngineVoice.build(r, self.parent)
	for _, s in EngineVoice.sounds(r) do
		s.Name = self.prefix .. s.Name
		if self.setup then
			self.setup(s)
		end
	end
	self.r = r
	return r
end

function ShowcaseEngine:rev(engine: string?)
	local def = if engine then CarFeelConfig.Engines[engine] else nil
	if not def then
		self:stop()
		return
	end
	self:stop()
	if def.ShowcaseVoice then
		local r = self:_voice(engine :: string)
		r.load, r.liftArmed, r.prevPedal = 0, nil, nil
		self.mode = "voice"
		self.revT = 0
	else
		self.def = def
		self:_load(def)
		if #self.layers > 0 then
			self.mode = "loop"
			self.revT = 0
		end
	end
end

function ShowcaseEngine:step(dt: number): boolean
	if not self.revT or not self.mode then
		return false
	end
	self.revT += dt
	local t = self.revT
	if t >= REV_TIME then
		self:stop()
		return false
	end
	local revs, amp = shape(t)
	if self.mode == "voice" then
		local r = self.r
		r.speedK = V_PEAK * revs
		EngineVoice.mix(r, {
			rpm = GB.Redline * (V_FROM + (V_TOP - V_FROM) * revs), redline = GB.Redline, throttle = 1, pedal = 1,
			gear = 1, cut = false, launch = false, judder = 0, limiting = false,
		}, V_BASE * amp, dt, os.clock(), nil)
		return true
	end
	local def = self.def
	local sk = PEAK * revs
	local loud = def.Volume or 1
	for i, e in self.layers do
		local r = self.revs[i]
		if not r.IsPlaying then
			r:Play()
		end
		local v = REV_VOLUME * loud * (e.gain or e[5] or 1) * amp
		if self.stack then
			r.Volume = v * (0.35 + 0.65 * sk)
			r.PlaybackSpeed = e.lo + (e.hi - e.lo) * sk ^ 0.8
		else
			r.Volume = v * (0.6 + 0.4 * revs)
			r.PlaybackSpeed = LO + (HI - LO) * revs
		end
	end
	return true
end

function ShowcaseEngine:stop()
	for _, s in self.revs do
		s:Stop()
	end
	if self.r then
		for _, s in EngineVoice.sounds(self.r) do
			if s.IsPlaying then
				s:Stop()
			end
		end
	end
	self.revT, self.mode, self.def = nil, nil, nil
end

return ShowcaseEngine
