--!strict
-- TalkPanel (heist copy, TALK agent): the conversation UI, in the game's Midnight Chrome look (the QUESTS panel / UIKit:
-- smoked charcoal glass, silver text, Michroma names, a colour stripe per person; user: "For the talking system use a ui
-- similar style to the one used").
--   * A bottom panel with depth: a soft shadow, a darker lip under the face, a top-to-bottom gradient, a stroke that is
--     a darker shade of the panel (fills reach under every stroke: BorderStrokePosition Center).
--   * The speaker's name plate in their colour (stroke a darker shade of it) over the panel's top edge; the same colour
--     as a stripe down the panel's left.
--   * The line types out with every word already in place: the whole text is in the label, the untyped rest is fully
--     transparent (RichText), so lines never jump or re-wrap while they type; one fixed text size per device. Each new
--     letter fades in over TalkPanel.FADE (its own <font transparency>), so the typing reads as a soft wave, not a
--     hard edge. The person's voice plays while the line reveals (TalkPanel.VOICE): three of the four mumble sounds (the
--     fourth is switched off: sped up to match, it was the bright, piercing one), each played whole, one after another,
--     higher for women than for men, both a little over the recordings (one PlaybackSpeed per voice, by the speaker's
--     Cast gender), each as loud as the others, through a SoundGroup with a room reverb nested in the SFX group (the
--     SOUND setting scales it). It lasts exactly as long as the reveal (on
--     through the typing's pauses): it fades out the moment the line is fully shown, by itself or by a click.
--   * A pulsing chevron (+ SPACE / A) once a line has typed out; the X (+ B on a pad) leaves.
--   * The offer card: the mission's icon in a pressed-in well, its title, the reward (ShopIcons.money: the dollar icon +
--     the number), the time limit (clock icon), ACCEPT / LATER (UIKit.button) with 1 / 2 keycaps, or the A glyph on the
--     highlighted one with a pad (D-pad left / right moves it), tap on touch. A card can take no ACCEPT for its first
--     `arm` s (the next quest's card, after a quest's end in the same talk: TalkController); LATER always goes.
--   * Phone / tablet / PC / console: sizes from UIController (ui.phone, ui.scale, ui:_t touch floor), inside the safe
--     area; the tap-anywhere catcher and the dip-to-black are full screen (ScreenInsets None).
-- The panel animates itself while it is open (its own RenderStepped: the typing, the fade, the chevron), so a line
-- types out by itself the moment it is given (2026-11-06: nothing called step() before, so every line sat invisible
-- until a click finished it). TalkController drives the conversation: new(ui, opts?), open(), close(), setSpeaker(),
-- setVoice(), say(), finish(), offer(), move(), pick(), chip(), dip(), topShare(), refresh(), destroy() (step(dt) only
-- with opts.manual = true, for tests). Callbacks it calls: onAdvance(), onLeave(), onChar(ch), onTyped(), onPick(choice).
-- TalkPanel.newCall(ui, opts?): a call card (a person speaking from afar, no camera, the HUD stays): the same look,
-- name plate, typing and voice, sized and placed in a free spot of the HUD (never over a control, the
-- speedometer or the minimap); see Call below.
-- TalkPanel.icon(name, parent, size, color): MAP's MapIcons when it has the name, else a drawn fallback (talk bubble,
-- "!" offer badge, the head markers bang / bubble, token, ring, zone, sky, target, check, boss).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.new, UIKit.tween
local X = UIKit.X

local TalkPanel = {}
TalkPanel.__index = TalkPanel

-- typing speed and pauses (s)
TalkPanel.CPS = 44
TalkPanel.PAUSE = { [","] = 0.11, [";"] = 0.14, [":"] = 0.14, ["."] = 0.24, ["!"] = 0.24, ["?"] = 0.24 }
TalkPanel.FADE = 0.1 -- s: each new letter fades in over this (~4 letters at once at CPS)
-- The voice (user, 2026-11-06: "Make them use sounds "117138471132867","78566355879660","136969027013552","5646714647",
-- use reverb, make it have vocal chops and higher pitched and sped up like "110943912384377" and make it duration of
-- the dialgue"; "Same pitch for all"; then, after hearing chops: "These vocal chops sound so weird and are so fast" and
-- "just use a reverb, higher pitched, faster sfx of the 4 sounds i gave you"; then, after hearing them at x1.3: "i dont
-- like the super higher pitched voice, slightly higher pitch use for girls and slightly lower pitch use for guys"; then,
-- after hearing women x1.1 / men x0.9: "make girl npcs pitched higher then they are now and guy npcs should be pitched
-- like the girl ones are"):
-- four public mumble recordings (The Order of Cobalt's "Mumble_NEW D / E / C" and "mumble"; "mumble", 5646714647, is
-- switched off, see its row), each played WHOLE (no chopping), one after another while a line reveals.
-- Two voices: every woman at `pitch.f`, every man at `pitch.m` (the speaker's Cast `gender`; the same for everyone in a
-- group, as "Same pitch for all" still holds), x each file's own `factor`. By PlaybackSpeed only (a
-- PitchShiftSoundEffect smears and reads robotic; coordinator, 2026-11-06), so the pace follows the pitch: women 25 %
-- faster than the recordings, men 10 % faster (the men now where the women were; the women's x1.25 is the coordinator's
-- pick for "higher", under the x1.3 everyone had when the user called it "super higher pitched"). Each sound is levelled
-- to the same loudness (Volume = level / its RMS),
-- through a room reverb (DecayTime 0.7 s, the wet ~9 dB under the dry). Each line opens on the next sound in turn
-- (never the one heard last), the next sound starts `join` s before the last one ends, and the voice fades out over
-- `fade` the moment the line is fully shown. `from` / `to` skip only each sound's quiet lead-in and tail (room noise
-- and breath at -28 .. -38 dB, up to 0.48 s: kept, they left pauses of up to 0.43 s between two sounds mid-line).
-- Measured by tools/talk_voice_export.lua + tools/talk_voice_analyse.py (AudioPlayer:GetWaveformAsync at 32 kHz; pitch per
-- syllable by YIN, the octave settled by subharmonic summation; RMS gated over 50 ms windows; brightness as heard: the
-- spectral centroid and the share of energy above 2.5 kHz at each voice's speed): lengths 0.62 / 0.75 / 1.07 s, played
-- 0.53 / 0.63 / 0.63 s; natural pitch 294 / 341 / 346 Hz. Heard: women (x1.25) 368 / 426 / 432 Hz, 0.42 / 0.50 / 0.50 s,
-- 11.8 / 16.0 / 12.0 syllables a second, centroid 1922 / 1424 / 1852 Hz, 12.2 / 3.0 / 17.8 % of the energy above
-- 2.5 kHz; men (x1.1) 324 / 375 / 380 Hz, 0.48 / 0.57 / 0.57 s, 10.4 / 14.1 / 10.6 a second, centroid 1691 / 1253 /
-- 1630 Hz, 6.6 / 2.4 / 11.5 % (the three within 2.8 semitones of each other in each voice; the women 2.2 semitones over
-- the men). Renders of 5 real lines x 4 openings: women 4.4 sounds a line, longest silence 76 ms (80 at worst); men 3.9,
-- 80 ms (the sounds' own gaps between syllables); each sound within 0.5 dB of the level. `level` 0.085 RMS sits ~0.5 dB
-- under the radio's music at its default volume.
TalkPanel.VOICE = {
	-- PlaybackSpeed by the speaker's Cast gender (x the recordings' own pitch): women x1.25 (and so 25 % faster), men
	-- x1.1 (10 % faster: where the women were until 2026-11-06); someone with no gender plays at x1
	pitch = { f = 1.25, m = 1.1 },
	level = 0.085, -- RMS every sound is levelled to
	join = 0.03, -- s: the next sound starts this long before the last one ends (and a frame early rather than late)
	attack = 0.015, -- s: each sound's fade-in (some start on a syllable)
	fade = 0.08, -- s: the voice fades out when the line is fully shown (by itself or a click)
	pool = 2, -- Sounds per file
	reverb = { DecayTime = 0.7, Density = 0.9, Diffusion = 0.9, DryLevel = 0, WetLevel = -9 },
	-- in the order they play: { id, from, to (the part played, source s), rms (of that part), factor? (x pitch),
	-- off? (true: never played; the row stays so it can come back) }
	files = {
		{ id = 117138471132867, from = 0.000, to = 0.530, rms = 0.0272 }, -- 0.62 s, 294 Hz (syllables 340 / 294 / 294)
		{ id = 78566355879660, from = 0.050, to = 0.675, rms = 0.0166 }, -- 0.75 s, 341 Hz (150 - 378)
		{ id = 136969027013552, from = 0.105, to = 0.730, rms = 0.0133 }, -- 1.07 s, 346 Hz (308 - 361)
		-- SWITCHED OFF (coordinator, 2026-11-06, after the user: "some parts of the vocal chopping for some reason are
		-- really high pitched", "the end vocal chopping is really high and piercing"): 2.30 s, 171 Hz whole, 143 Hz
		-- (142 - 178) as played from 0.390 (its opening glides down from ~299 Hz, an octave over the rest of it). An
		-- octave under the others, so it had to play 1.94x faster than its voice (at the voices then, women x1.1 / men
		-- x0.9: x2.134 / x1.746), and that doubles its formants: as heard it was by far the brightest, centroid 2406 Hz
		-- (women) / 1969 Hz (men) against 1025 - 1691 Hz for the other three, 53 / 33 % of its energy above 2.5 kHz
		-- against 2.0 - 11.5 %, its loudest moments 55 - 76 %, and twice the others' pace (22.5 / 18.4 syllables a
		-- second). It is the fourth (last) of the four in turn. At today's voices (x1.25 / x1.1) it would play at x2.425 /
		-- x2.134: centroid 2734 / 2406 Hz, 60 / 53 % above 2.5 kHz. To bring it back: delete `off = true` (then it plays
		-- from 0.390, levelled to rms 0.0138).
		{ id = 5646714647, from = 0.390, to = 1.815, rms = 0.0138, factor = 1.94, off = true },
	},
}
TalkPanel.soundParent = nil :: Instance? -- (tests: where the voice's group and Sounds go; nil = under the SFX group)
TalkPanel.played = 0 -- (tests: sounds started)
TalkPanel.lastSound = nil :: any -- (tests: the last sound started: file, from, to, speed, pitch, gender, volume, start, length)
TalkPanel.debugVoice = nil :: { any }? -- (tests: set to {} and every sound's record goes in: t0, len, outAt, outLen...)
TalkPanel.mute = false -- (tests: the voice's group at volume 0, so a check in Studio stays silent)

local function shade(c: Color3, k: number?): Color3
	local m = k or 0.5
	return Color3.new(c.R * m, c.G * m, c.B * m)
end
TalkPanel.shade = shade

-- dark text on a light plate, white on a dark one
local function inkFor(c: Color3): Color3
	local lum = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
	return if lum > 0.58 then C.charcoal else C.white
end

-- every Border stroke here sits centred on the edge (fill reaches under it: no seam)
local function stroke(o: Instance, color: Color3, thick: number?, transp: number?): UIStroke
	local s = UIKit.stroke(o, color, thick or 1, transp or 0)
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return s
end

local function escape(s: string): string
	return (string.gsub(s, "[&<>\"']", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }))
end

---------------------------------------------------------------------------------------------------------------------
-- The typewriter (the panel and the call card): letters at CPS with pauses after punctuation; the whole line is in the
-- label from the start (the rest fully transparent, so nothing moves or re-wraps); each typed letter fades in over FADE
---------------------------------------------------------------------------------------------------------------------
local Typer = {}
Typer.__index = Typer

function Typer.new(lbl: TextLabel): any
	return setmetatable({
		label = lbl, chars = {} :: { string }, born = {} :: { number }, typed = 0, acc = 0, cps = TalkPanel.CPS,
		typing = false, fading = false, onChar = nil :: ((string) -> ())?,
	}, Typer)
end

function Typer:render(now: number)
	local chars = self.chars
	local n = #chars
	local lbl = self.label
	if n == 0 then
		if lbl.Text ~= "" then
			lbl.Text = ""
		end
		self.fading = false
		return
	end
	local typed = math.clamp(self.typed, 0, n)
	local fade = TalkPanel.FADE
	-- the letters still fading in: from the last typed one back while younger than FADE
	local f = typed + 1
	while f > 1 and now - (self.born[f - 1] or -math.huge) < fade do
		f -= 1
	end
	local parts = { escape(table.concat(chars, "", 1, f - 1)) }
	for i = f, typed do
		local a = math.clamp((now - self.born[i]) / fade, 0, 1)
		local t = 1 - a * a * (3 - 2 * a) -- (smoothstep from fully clear to solid)
		t = math.floor(t * 20 + 0.5) / 20 -- (5 % steps)
		if t <= 0 then
			table.insert(parts, escape(chars[i]))
		else
			table.insert(parts, string.format('<font transparency="%.2f">%s</font>', t, escape(chars[i])))
		end
	end
	if typed < n then
		table.insert(parts, '<font transparency="1">' .. escape(table.concat(chars, "", typed + 1, n)) .. "</font>")
	elseif f > typed then
		self.fading = false -- (every letter solid)
	end
	local text = table.concat(parts)
	if lbl.Text ~= text then
		lbl.Text = text
	end
end

function Typer:set(text: string, cps: number?)
	local chars = {}
	for _, code in utf8.codes(text) do
		table.insert(chars, utf8.char(code))
	end
	self.chars = chars
	self.born = {}
	self.typed = 0
	self.acc = 0
	self.cps = cps or TalkPanel.CPS
	self.typing = #chars > 0
	self.fading = false
	self:render(os.clock())
end

-- the whole line at once (a click while typing); returns whether it was still typing
function Typer:finish(): boolean
	local was = self.typing
	if not was and not self.fading then
		return false
	end
	self.typed = #self.chars
	for i = 1, #self.chars do
		self.born[i] = -math.huge
	end
	self.typing, self.fading = false, false
	self:render(os.clock())
	return was
end

-- one frame: types the letters due (onChar each), renders while anything changes; true on the frame the line completes
function Typer:step(dt: number, now: number): boolean
	if self.typing then
		self.acc += dt
		local per = 1 / math.max(1, self.cps)
		local n = #self.chars
		while self.acc >= per and self.typed < n do
			self.acc -= per
			self.typed += 1
			self.born[self.typed] = now - self.acc -- (its own moment inside this frame: an even wave at any frame rate)
			local ch = self.chars[self.typed]
			if self.onChar then
				self.onChar(ch)
			end
			local pause = TalkPanel.PAUSE[ch]
			if pause and self.typed < n then
				self.acc -= pause
			end
		end
		local done = self.typed >= n
		if done then
			self.typing = false
			self.fading = true
		end
		self:render(now)
		return done
	elseif self.fading then
		self:render(now)
	end
	return false
end
TalkPanel.Typer = Typer

---------------------------------------------------------------------------------------------------------------------
-- The voice: a SoundGroup "HeistTalkVoice" (a room reverb on it) inside the SFX group, VOICE.pool Sounds per file.
-- While a line reveals, the sounds play WHOLE (`from` .. `to`: their quiet lead-in and tail skipped; a file with
-- `off` never plays), one after another, each starting VOICE.join s before the last one ends (a frame
-- early rather than late, so a slow frame never leaves a gap), each at the speaker's voice (VOICE.pitch by their Cast
-- gender, set by setVoice / the call card's setSpeaker) x the file's own factor, each levelled (Volume = level / its
-- rms) and faded in over VOICE.attack. Each line opens on the next sound in turn, never the one heard last. The line
-- fully shown (by itself or by a click): whatever sounds fades out over VOICE.fade. A faded Sound goes silent first and
-- stops QUIET_STOP s later (a Sound stopped while still audible clicks). The volumes are written by the voice's own
-- RenderStepped while anything sounds.
---------------------------------------------------------------------------------------------------------------------
type VoiceSound = { snd: Sound, busy: boolean, stopAt: number? }
type Playing = {
	vs: VoiceSound,
	fi: number,
	t0: number,
	len: number,
	vol: number,
	outAt: number?,
	outLen: number,
	last: number,
	file: number,
	speed: number,
	pitch: number,
	gender: string?,
	first: boolean,
}
local QUIET_STOP = 0.1
local voicePools: { [number]: { VoiceSound } } = {}
local voiceFolder: Folder? = nil
local voiceGroup: SoundGroup? = nil
local playing: { Playing } = {}
local stream = { on = false, owner = nil :: any, nextAt = 0, opening = 0, lastFi = 0, dt = 1 / 60, lastStep = 0 }
local voiceConn: RBXScriptConnection? = nil

local function voiceSetup()
	if voiceFolder and voiceFolder.Parent and voiceGroup and voiceGroup.Parent then
		-- the SFX group may have come after us: move under it (the SOUND setting then scales the voice)
		local sfx = SoundService:FindFirstChild("RoadsterSfx")
		if not TalkPanel.soundParent and sfx and sfx:IsA("SoundGroup") and voiceGroup.Parent ~= sfx then
			voiceGroup.Parent = sfx
		end
		return
	end
	local V = TalkPanel.VOICE
	local group = Instance.new("SoundGroup")
	group.Name = "HeistTalkVoice"
	group.Volume = if TalkPanel.mute then 0 else 1
	local rv = Instance.new("ReverbSoundEffect")
	for k, v in V.reverb do
		(rv :: any)[k] = v
	end
	rv.Parent = group
	local sfx = SoundService:FindFirstChild("RoadsterSfx")
	group.Parent = TalkPanel.soundParent or (if sfx and sfx:IsA("SoundGroup") then sfx else SoundService)
	voiceGroup = group
	local folder = Instance.new("Folder")
	folder.Name = "HeistTalkVoiceSounds"
	local all = {}
	table.clear(playing)
	table.clear(voicePools)
	for fi, f in V.files do
		local pool = {}
		for i = 1, V.pool do
			local snd = Instance.new("Sound")
			snd.Name = "Voice" .. fi .. "_" .. i
			snd.SoundId = "rbxassetid://" .. f.id
			snd.Volume = 0
			snd.Looped = false
			snd.PlaybackRegionsEnabled = true
			snd.PlaybackRegion = NumberRange.new(f.from, f.to)
			snd.SoundGroup = group
			snd.Parent = folder
			table.insert(pool, { snd = snd, busy = false, stopAt = nil })
			if not f.off then
				table.insert(all, snd)
			end
		end
		voicePools[fi] = pool
	end
	folder.Parent = TalkPanel.soundParent or SoundService
	voiceFolder = folder
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(all)
		end)
	end)
end
TalkPanel.voiceSetup = voiceSetup

-- the next file after `fi` in turn that plays (an `off` one is skipped; fi 0 = the first); nil when none does
local function nextOn(fi: number): number?
	local files = TalkPanel.VOICE.files
	local n = #files
	for k = 1, n do
		local j = (fi + k - 1) % n + 1
		if not files[j].off then
			return j
		end
	end
	return nil
end
local function onCount(): number
	local c = 0
	for _, f in TalkPanel.VOICE.files do
		if not f.off then
			c += 1
		end
	end
	return c
end

-- a sound that has faded or played out: silent now, stopped QUIET_STOP s later (unless taken again first)
local function quiet(vs: VoiceSound, now: number)
	vs.snd.Volume = 0
	vs.busy = false
	vs.stopAt = now + QUIET_STOP
end

-- sound `fi`, whole, from now (its fade-in starting at 0); the next one is due VOICE.join s before it ends; first = a
-- line's opening sound
local function playSound(fi: number, now: number, first: boolean?)
	local V = TalkPanel.VOICE
	local f = V.files[fi]
	local pool = voicePools[fi]
	if not f or not pool or #pool == 0 then
		return
	end
	local vs: VoiceSound = pool[1]
	for _, c in pool do
		if not c.busy then
			vs = c
			break
		end
	end
	for i = #playing, 1, -1 do
		local old = playing[i]
		if old.vs == vs then
			old.outAt = now -- (cut: its Sound is taken again; only when every Sound of the file is busy)
			old.outLen = 0
			table.remove(playing, i)
		end
	end
	local owner = stream.owner
	local gender: string? = owner and owner.gender
	local pitch = (if gender then (V.pitch :: any)[gender] else nil) or 1 -- (the voice: women's or men's; no gender x1)
	local speed = pitch * (f.factor or 1)
	local vol = math.min(10, V.level / math.max(f.rms, 1e-4))
	local snd = vs.snd
	snd:Stop()
	snd.Volume = if V.attack > 0 then 0 else vol
	snd.PlaybackSpeed = speed
	snd.TimePosition = f.from
	snd:Play()
	vs.busy = true
	vs.stopAt = nil
	local len = (f.to - f.from) / speed
	local rec: Playing = {
		vs = vs,
		fi = fi,
		t0 = now,
		len = len,
		vol = vol,
		outAt = nil,
		outLen = V.fade,
		last = if V.attack > 0 then 0 else vol,
		file = f.id,
		speed = speed,
		pitch = pitch,
		gender = gender,
		first = first == true,
	}
	table.insert(playing, rec)
	stream.lastFi = fi
	stream.nextAt = now + len - V.join
	TalkPanel.played += 1
	TalkPanel.lastSound = { file = f.id, from = f.from, to = f.to, speed = speed, pitch = pitch, gender = gender, vol = vol, t0 = now, len = len }
	local log = TalkPanel.debugVoice
	if log then
		table.insert(log, rec)
	end
end

-- every frame while anything sounds: the next sound when it's due, every sound's fades, the silent Sounds' stops
local function voiceStep()
	local now = os.clock()
	local dt = now - stream.lastStep
	stream.lastStep = now
	if dt > 0 and dt < 0.25 then
		stream.dt += (dt - stream.dt) * 0.25 -- (the frame time, smoothed)
	end
	local V = TalkPanel.VOICE
	if stream.on and now + stream.dt >= stream.nextAt then
		local nxt = nextOn(stream.lastFi)
		if nxt then
			playSound(nxt, now) -- (up to a frame early: never late)
		end
	end
	for i = #playing, 1, -1 do
		local rec = playing[i]
		local t = now - rec.t0
		local gain = 1
		if V.attack > 0 and t < V.attack then
			gain = math.sin(math.clamp(t / V.attack, 0, 1) * math.pi / 2)
		end
		local done = t >= rec.len + 0.02 -- (played to its end: the Sound has stopped by itself)
		local out = rec.outAt
		if out then
			local e = (now - out) / math.max(rec.outLen, 1e-3)
			if e > 0 then
				gain = math.min(gain, math.cos(math.clamp(e, 0, 1) * math.pi / 2))
			end
			done = done or e >= 1
		end
		if done then
			if not rec.outAt then
				rec.outAt = rec.t0 + rec.len -- (for the record: it played out)
				rec.outLen = 0
			end
			quiet(rec.vs, now)
			table.remove(playing, i)
		else
			local v = rec.vol * gain
			if math.abs(v - rec.last) > 0.004 then
				rec.vs.snd.Volume = v
				rec.last = v
			end
		end
	end
	local tails = false
	for _, pool in voicePools do
		for _, vs in pool do
			local at = vs.stopAt
			if at then
				if now >= at then
					vs.snd:Stop()
					vs.stopAt = nil
				else
					tails = true
				end
			end
		end
	end
	if not stream.on and #playing == 0 and not tails and voiceConn then
		voiceConn:Disconnect()
		voiceConn = nil
	end
end

-- the voice starts for `owner` (a panel or a call card): the line's opening sound now (the next one in turn, never the
-- one heard last), then the others one after another until voiceStop
function TalkPanel.voiceStart(owner: any)
	voiceSetup()
	local V = TalkPanel.VOICE
	local first = nextOn(stream.opening)
	if not first then
		return -- (every file switched off)
	end
	stream.on = true
	stream.owner = owner
	local o: number = first
	if o == stream.lastFi and onCount() > 1 then
		o = nextOn(o) or o
	end
	stream.opening = o
	local now = os.clock()
	stream.lastStep = now
	if not voiceConn then
		voiceConn = RunService.RenderStepped:Connect(voiceStep)
	end
	-- (whatever still sounds from the line before fades out under the new one)
	for _, rec in playing do
		if not rec.outAt or rec.outAt > now then
			rec.outAt = now
			rec.outLen = V.fade
		end
	end
	playSound(o, now, true)
end

-- the voice fades out (the line is fully shown): nothing new starts, whatever sounds fades over VOICE.fade; instant =
-- silent and stopped now
function TalkPanel.voiceStop(instant: boolean?)
	stream.on = false
	stream.owner = nil
	local now = os.clock()
	local V = TalkPanel.VOICE
	local hard = instant or V.fade <= 0
	for i = #playing, 1, -1 do
		local rec = playing[i]
		if hard then
			rec.outAt = now
			rec.outLen = 0
			rec.vs.snd.Volume = 0
			rec.vs.snd:Stop()
			rec.vs.busy = false
			rec.vs.stopAt = nil
			table.remove(playing, i)
		elseif not rec.outAt or rec.outAt > now then
			rec.outAt = now
			rec.outLen = V.fade
		end
	end
	if hard then
		for _, pool in voicePools do
			for _, vs in pool do
				if vs.stopAt then
					vs.snd:Stop()
					vs.stopAt = nil
				end
			end
		end
	end
	-- (voiceStep lets go of its RenderStepped once nothing sounds)
end

-- (tests) how many Sounds are audible now; the stream's state
function TalkPanel.voicePlaying(): number
	local n = 0
	for _, pool in voicePools do
		for _, vs in pool do
			if vs.snd.IsPlaying and vs.snd.Volume > 0.001 then
				n += 1
			end
		end
	end
	return n
end
function TalkPanel.voiceState(): any
	local tails = 0
	for _, pool in voicePools do
		for _, vs in pool do
			if vs.stopAt then
				tails += 1
			end
		end
	end
	return {
		on = stream.on,
		sounding = #playing,
		tails = tails,
		stepping = voiceConn ~= nil,
		opening = stream.opening,
		last = stream.lastFi,
		nextIn = stream.nextAt - os.clock(),
	}
end

-- a revealed letter: the voice starts with the line's first letter or digit and runs by time from then on (through
-- spaces and the typing's pauses) until the line is fully shown
local function letterVoice(owner: any, ch: string)
	if (not stream.on or stream.owner ~= owner) and string.match(ch, "^%w$") then
		TalkPanel.voiceStart(owner)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Icons: MapIcons (MAP) when it has the name, else these drawings (same line-icon language: rounded bars, outlines,
-- Icon / IconStroke attributes so UIKit.tint recolours them)
---------------------------------------------------------------------------------------------------------------------
local mapIcons: any = nil
local function MapIcons(): any
	if mapIcons == nil then
		local m = script.Parent:FindFirstChild("MapIcons")
		if not m then
			return nil -- (not pushed yet: look again next time)
		end
		local ok, mod = pcall(require, m)
		mapIcons = if ok and type(mod) == "table" then mod else false
	end
	return mapIcons or nil
end

local function holder(parent: Instance?, s: number, pos: UDim2?): Frame
	return frame(parent, { Name = "Icon", Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = pos or UDim2.fromScale(0.5, 0.5) })
end
local function bar(h: Instance, color: Color3, w: number, ht: number, x: number, y: number, rot: number?): Frame
	local b = frame(h, { BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(w, ht), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Rotation = rot or 0 })
	corner(b, "full")
	b:SetAttribute("Icon", true)
	return b
end
local function ring(h: Instance, color: Color3, d: number, t: number, x: number?, y: number?): Frame
	local f = frame(h, { Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x or 0, 0.5, y or 0) })
	corner(f, "full")
	local s = UIKit.stroke(f, color, t)
	s:SetAttribute("IconStroke", true)
	return f
end

local FALLBACK: { [string]: (Frame, number, Color3) -> () } = {}
FALLBACK.talk = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.1 + 0.5))
	local box = frame(h, { Size = UDim2.fromOffset(s * 0.86, s * 0.6), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -s * 0.08) })
	corner(box, math.floor(s * 0.2))
	UIKit.stroke(box, c, t):SetAttribute("IconStroke", true)
	bar(h, c, s * 0.24, t, -s * 0.2, s * 0.3, -50)
	for i = -1, 1 do
		bar(h, c, t + 1, t + 1, i * s * 0.2, -s * 0.08)
	end
end
FALLBACK.talkOffer = function(h, s, c)
	local disc = frame(h, { BackgroundTransparency = 0, BackgroundColor3 = c, Size = UDim2.fromOffset(s * 0.86, s * 0.86), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(disc, "full")
	disc:SetAttribute("Icon", true)
	stroke(disc, shade(c, 0.5), math.max(1.5, s * 0.06))
	local ink = shade(c, 0.28)
	local t = math.max(2, math.floor(s * 0.13 + 0.5))
	local b1 = bar(h, ink, t, s * 0.36, 0, -s * 0.08)
	local b2 = bar(h, ink, t, t, 0, s * 0.22)
	b1:SetAttribute("Icon", nil)
	b2:SetAttribute("Icon", nil)
end
FALLBACK.talkDone = function(h, s, c)
	ShopIcons.draw("check", h, s, c)
end
-- MAP's head markers over people (NpcController; these until MapIcons has them): "bang" = just the "!" (its bar and
-- dot in the colour, edged a darker shade of it), "bubble" = just a speech bubble (the talk drawing)
FALLBACK.bang = function(h, s, c)
	local t = math.max(3, math.floor(s * 0.2 + 0.5))
	local edge = shade(c, 0.45)
	local w = math.max(1.5, s * 0.05)
	stroke(bar(h, c, t, s * 0.5, 0, -s * 0.13), edge, w)
	stroke(bar(h, c, t, t, 0, s * 0.32), edge, w)
end
FALLBACK.bubble = FALLBACK.talk
FALLBACK.token = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.1 + 0.5))
	ring(h, c, s * 0.8, t)
	bar(h, c, s * 0.3, s * 0.3, 0, 0, 45)
end
FALLBACK.ring = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.12 + 0.5))
	ring(h, c, s * 0.82, t)
	ring(h, c, s * 0.42, math.max(1, t - 1))
end
FALLBACK.zone = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.1 + 0.5))
	bar(h, c, t, s * 0.7, -s * 0.18, 0)
	bar(h, c, s * 0.36, s * 0.24, s * 0.02, -s * 0.2, 0)
	bar(h, c, s * 0.7, t, 0, s * 0.34)
end
FALLBACK.sky = function(h, s, c)
	UIKit.flyIcon(h, s, c)
end
FALLBACK.target = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.1 + 0.5))
	ring(h, c, s * 0.82, t)
	bar(h, c, s * 0.24, s * 0.24, 0, 0)
end
FALLBACK.check = function(h, s, c)
	ShopIcons.draw("check", h, s, c)
end
FALLBACK.clock = function(h, s, c)
	ShopIcons.draw("clock", h, s, c)
end
-- THE BOSS (until MAP's MapIcons has "boss"): a crown, a band and three points (bars on a tilt)
FALLBACK.boss = function(h, s, c)
	local t = math.max(2, math.floor(s * 0.11 + 0.5))
	bar(h, c, s * 0.7, t, 0, s * 0.26)
	bar(h, c, t, s * 0.42, -s * 0.33, 0.02 * s)
	bar(h, c, t, s * 0.42, s * 0.33, 0.02 * s)
	bar(h, c, t, s * 0.34, -s * 0.19, -s * 0.02, 32)
	bar(h, c, t, s * 0.34, s * 0.19, -s * 0.02, -32)
	bar(h, c, t, s * 0.34, -s * 0.07, -s * 0.06, -28)
	bar(h, c, t, s * 0.34, s * 0.07, -s * 0.06, 28)
	for _, x in { -0.33, 0, 0.33 } do
		bar(h, c, t + 2, t + 2, x * s, if x == 0 then -s * 0.27 else -s * 0.22)
	end
end

function TalkPanel.icon(name: string, parent: Instance?, size: number, color: Color3, pos: UDim2?): Frame
	local MI = MapIcons()
	if MI and MI.has and MI.draw then
		local okHas, has = pcall(MI.has, name)
		if okHas and has then
			local ok, h = pcall(MI.draw, name, parent, size, color, pos)
			if ok and h then
				return h
			end
		end
	end
	local h = holder(parent, size, pos)
	local fn = FALLBACK[name] or FALLBACK.talk
	fn(h, size, color)
	return h
end

---------------------------------------------------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------------------------------------------------
type Layout = {
	W: number, H: number, bottom: number, text: number, plateText: number, plateH: number,
	padX: number, padY: number, iconD: number, title: number, info: number, btnW: number, btnH: number, btnText: number,
	glyph: number, leaveD: number,
}

local function layoutFor(ui: any, rootW: number): Layout
	local P = ui.phone == true
	if P then
		return {
			W = math.min(800, rootW - 24), H = 104, bottom = 10, text = 18, plateText = 12, plateH = 26,
			padX = 24, padY = 20, iconD = 58, title = 15, info = 13, btnW = 116, btnH = ui:_t(40), btnText = 12,
			glyph = 16, leaveD = ui:_t(30),
		}
	end
	return {
		W = math.min(900, rootW - 120), H = 140, bottom = 28, text = 23, plateText = 15, plateH = 32,
		padX = 32, padY = 26, iconD = 76, title = 21, info = 16, btnW = 156, btnH = ui:_t(46), btnText = 15,
		glyph = 20, leaveD = ui:_t(34),
	}
end

function TalkPanel.new(ui: any, opts: any?): any
	local self = setmetatable({}, TalkPanel) :: any
	self.ui = ui
	self.alive = true
	self.isOpen = false
	self.typing = false
	self.gender = nil :: string? -- (the speaker's Cast gender: their voice, VOICE.pitch)
	self.pulse = 0
	self.choice = 1
	self.offerOn = false
	self.speakerColor = C.silver
	self.conns = {} :: { RBXScriptConnection }
	local lp: any = ui.player or Players.LocalPlayer
	local playerGui = if typeof(lp) == "Instance" then lp:WaitForChild("PlayerGui") else lp.PlayerGui
	self.playerGui = playerGui

	-- full screen, under the panel: tap anywhere to go on, and the dip to black
	local back = new("ScreenGui", { Name = "HeistTalkBack", ResetOnSpawn = false, DisplayOrder = 49, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	back.IgnoreGuiInset = true
	back.ScreenInsets = Enum.ScreenInsets.None
	local tap = new("TextButton", {
		Name = "Tap", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1, Selectable = false,
		Size = UDim2.fromScale(1, 1),
	}, back)
	tap.Activated:Connect(function()
		if self.isOpen and not self.offerOn and self.onAdvance then
			self.onAdvance()
		end
	end)
	self.dipFrame = frame(back, { Name = "Dip", BackgroundTransparency = 1, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	back.Parent = playerGui
	self.back = back

	local gui = new("ScreenGui", { Name = "HeistTalk", ResetOnSpawn = false, DisplayOrder = 51, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	self.root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.scale = new("UIScale", nil, self.root)
	gui.Parent = playerGui
	self.gui = gui

	table.insert(self.conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self.alive then
			self:refresh()
		end
	end))
	table.insert(self.conns, UserInputService.LastInputTypeChanged:Connect(function()
		task.defer(function()
			if self.alive then
				self:glyphs()
			end
		end)
	end))
	self:build()
	-- it animates itself while open (the typing, the fade, the chevron): a line types out the moment it's given
	if not (opts and opts.manual) then
		table.insert(self.conns, RunService.RenderStepped:Connect(function(dt)
			if self.isOpen then
				local ok, err = pcall(self.step, self, dt)
				if not ok then
					warn("[TalkPanel]", err)
				end
			end
		end))
	end
	return self
end

function TalkPanel:fit(): number
	local s = UIKit.num(self.ui.scale)
	if s <= 0 then
		s = 1
	end
	self.scale.Scale = s
	local abs = self.gui.AbsoluteSize
	local w, h = math.max(abs.X, 320) / s, math.max(abs.Y, 200) / s
	self.root.Size = UDim2.fromOffset(w, h)
	return w
end

function TalkPanel:build()
	if self.holder then
		self.holder:Destroy()
	end
	local ui = self.ui
	local rootW = self:fit()
	local L = layoutFor(ui, rootW)
	self.L = L
	self.builtPhone = ui.phone == true
	local P = self.builtPhone

	local holderF = frame(self.root, {
		Name = "Panel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -L.bottom), Size = UDim2.fromOffset(L.W, L.H),
	})
	self.holder = holderF
	self.restY = -L.bottom
	-- depth: soft shadow, darker lip, the face
	local sh = frame(holderF, { Name = "Shadow", BackgroundTransparency = 0.62, BackgroundColor3 = C.black, Size = UDim2.new(1, 12, 1, 12), Position = UDim2.fromOffset(-6, 2), ZIndex = 1 })
	corner(sh, 22)
	local lip = frame(holderF, { Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = shade(C.panel, 0.55), Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 4), ZIndex = 2 })
	corner(lip, 16)
	local face = frame(holderF, { Name = "Face", BackgroundTransparency = 0.03, BackgroundColor3 = C.panel, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(face, 16)
	stroke(face, shade(C.panel, 0.5), 1.5)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)) }, face)
	self.face = face
	-- a hairline highlight along the top edge (smoked glass catching light)
	frame(face, { Name = "Highlight", BackgroundTransparency = 0.82, BackgroundColor3 = C.silver, Size = UDim2.new(1, -36, 0, 1), Position = UDim2.fromOffset(18, 3), ZIndex = 4 })
	-- the speaker's stripe
	self.stripe = frame(face, { Name = "Stripe", BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.new(0, 4, 1, -30), Position = UDim2.fromOffset(13, 15), ZIndex = 4 })
	corner(self.stripe, 2)

	-- the line
	self.text = label(face, "", L.text, F.body, C.silver, {
		Name = "Line", RichText = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(L.padX, L.padY), Size = UDim2.new(1, -L.padX - (if P then 56 else 74), 1, -L.padY - 12), ZIndex = 5,
		LineHeight = 1.08,
	})
	if self.typer then
		self.typer.label = self.text
	else
		self.typer = Typer.new(self.text)
		self.typer.onChar = function(ch: string)
			letterVoice(self, ch)
			if self.onChar then
				self.onChar(ch)
			end
		end
	end
	-- continue: [SPACE / A] + a pulsing chevron, bottom right
	local nextF = frame(face, { Name = "Next", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(0, L.glyph + 4), AutomaticSize = X, ZIndex = 5, Visible = false })
	UIKit.list(nextF, "x", 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.nextGlyph = frame(nextF, { Name = "Glyph", Size = UDim2.fromOffset(0, L.glyph), AutomaticSize = X, LayoutOrder = 1, ZIndex = 5 })
	UIKit.list(self.nextGlyph, "x", 4, nil, Enum.VerticalAlignment.Center)
	local chevBox = frame(nextF, { Name = "ChevronBox", Size = UDim2.fromOffset(L.glyph + 2, L.glyph + 4), LayoutOrder = 2, ZIndex = 5 })
	self.chevron = UIKit.chevron(chevBox, "down", L.glyph, math.max(2, math.floor(L.glyph * 0.16)), C.silver)
	self.next = nextF

	-- name plate over the top edge
	local plate = frame(holderF, {
		Name = "Plate", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(L.padX - 8, 0), Size = UDim2.fromOffset(0, L.plateH),
		AutomaticSize = X, BackgroundTransparency = 0, BackgroundColor3 = C.silver, ZIndex = 8,
	})
	corner(plate, "full")
	self.plateStroke = stroke(plate, shade(C.silver), 2)
	UIKit.pad(plate, if P then 12 else 16, if P then 12 else 16, 0, 0)
	self.plateText = label(plate, "", L.plateText, F.display, C.charcoal, { Name = "Name", AutomaticSize = X, Size = UDim2.fromScale(0, 1), ZIndex = 9, TextXAlignment = Enum.TextXAlignment.Center })
	self.plateScale = new("UIScale", nil, plate)
	self.plate = plate

	-- leave: a round X over the top-right edge (+ B with a pad)
	local leave = UIKit.button(holderF, {
		name = "Leave", style = "ghost", size = UDim2.fromOffset(L.leaveD, L.leaveD), radius = L.leaveD // 2,
		anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -14, 0, 0), selectable = false,
		onActivate = function()
			if self.onLeave then
				self.onLeave()
			end
		end,
	})
	leave.ZIndex = 8
	leave.BackgroundColor3 = C.raised
	UIKit.cross(leave, math.floor(L.leaveD * 0.38), 2, C.silver)
	UIKit.style(leave)
	leave:SetAttribute("Sfx", "back")
	local st = leave:FindFirstChild("Stroke")
	if st then
		pcall(function()
			(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
		end)
	end
	self.leave = leave
	self.leaveGlyph = frame(holderF, { Name = "LeaveGlyph", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18 - L.leaveD, 0, 0), Size = UDim2.fromOffset(0, L.glyph), AutomaticSize = X, ZIndex = 8 })
	UIKit.list(self.leaveGlyph, "x", 4, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

	-- a chip at the top right (a reward just paid, or the time until a repeat)
	local chip = frame(holderF, {
		Name = "Chip", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -26 - L.leaveD - 50, 0, 0), Size = UDim2.fromOffset(0, L.plateH),
		AutomaticSize = X, BackgroundTransparency = 0.05, BackgroundColor3 = C.charcoal, Visible = false, ZIndex = 8,
	})
	corner(chip, "full")
	self.chipStroke = stroke(chip, shade(C.charcoal, 0.5), 1.5)
	UIKit.pad(chip, 12, 12, 0, 0)
	UIKit.list(chip, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	self.chipF = chip

	-- the offer card (inside the face, replaces the line)
	local offer = frame(face, { Name = "Offer", Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 5 })
	self.offerF = offer
	local well = frame(offer, {
		Name = "Well", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.padX - 4, 0.5, 4), Size = UDim2.fromOffset(L.iconD, L.iconD),
		BackgroundTransparency = 0, BackgroundColor3 = shade(C.panel, 0.62), ZIndex = 5,
	})
	corner(well, 12)
	stroke(well, shade(C.panel, 0.4), 1.5)
	-- pressed in: the inside's top edge in shadow
	local inner = frame(well, { Name = "InnerShadow", BackgroundTransparency = 0, BackgroundColor3 = C.black, Size = UDim2.new(1, 0, 0, math.floor(L.iconD * 0.32)), ZIndex = 5 })
	corner(inner, 12)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1) }, inner)
	self.well = well
	local tx = L.padX - 4 + L.iconD + (if P then 14 else 20)
	self.offerTitle = label(offer, "", L.title, F.display, C.silver, {
		Name = "Title", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, tx, 0.5, -1), Size = UDim2.fromOffset(0, L.title + 8), AutomaticSize = X, ZIndex = 6,
	})
	local info = frame(offer, { Name = "Info", Position = UDim2.new(0, tx, 0.5, if P then 6 else 9), Size = UDim2.fromOffset(0, L.info + 8), AutomaticSize = X, ZIndex = 6 })
	UIKit.list(info, "x", if P then 12 else 18, nil, Enum.VerticalAlignment.Center)
	self.offerInfo = info
	local btnRow = frame(offer, {
		Name = "Buttons", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(if P then 16 else 22), 0.5, 4), Size = UDim2.fromOffset(L.btnW * 2 + 10, L.btnH), ZIndex = 6,
	})
	UIKit.list(btnRow, "x", 10, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.buttons = {}
	self.btnGlyphs = {}
	for i, def in { { "Accept", "ACCEPT", "primary", "accept" }, { "Later", "LATER", "ghost", "later" } } do
		local b = UIKit.button(btnRow, {
			name = def[1], style = def[3], size = UDim2.fromOffset(L.btnW, L.btnH), radius = 10, selectable = false,
			onActivate = function()
				if self.offerOn and self.onPick then
					self:pick(i)
				end
			end,
		})
		b.LayoutOrder = i
		b.ZIndex = 6
		if def[4] == "later" then
			b:SetAttribute("Sfx", "none") -- (TalkController plays "back")
		else
			b:SetAttribute("Sfx", "none") -- (TalkController plays "confirm")
		end
		local bs = b:FindFirstChild("Stroke")
		if bs then
			pcall(function()
				(bs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
			end)
		end
		local row = frame(b, { Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 7 })
		UIKit.list(row, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local g = frame(row, { Name = "Glyph", Size = UDim2.fromOffset(0, L.glyph), AutomaticSize = X, LayoutOrder = 1, ZIndex = 7 })
		UIKit.list(g, "x", 4, nil, Enum.VerticalAlignment.Center)
		label(row, def[2], L.btnText, F.display, C.silver, { Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 7 })
		UIKit.style(b)
		self.buttons[i] = b
		self.btnGlyphs[i] = g
	end
	self:glyphs()
	-- parked below the screen until open()
	if not self.isOpen then
		holderF.Position = UDim2.new(0.5, 0, 1, L.H + 40)
	end
end

-- the input glyphs for the current input kind (keyboard keycaps, the pad's own glyphs, nothing on touch)
function TalkPanel:glyphs()
	local input = self.ui.input or "Keyboard"
	local L = self.L
	local function clear(f: Instance)
		for _, c in f:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end
	clear(self.nextGlyph)
	clear(self.leaveGlyph)
	for _, g in self.btnGlyphs do
		clear(g)
	end
	if input == "Keyboard" then
		UIKit.keycap(self.nextGlyph, "SPACE", L.glyph, 1)
		UIKit.keycap(self.btnGlyphs[1], "1", L.glyph, 1)
		UIKit.keycap(self.btnGlyphs[2], "2", L.glyph, 1)
	elseif input == "Gamepad" then
		UIKit.padImage(self.nextGlyph, Enum.KeyCode.ButtonA, L.glyph + 2, 1)
		UIKit.padImage(self.leaveGlyph, Enum.KeyCode.ButtonB, L.glyph + 2, 1)
		UIKit.padImage(self.btnGlyphs[self.choice], Enum.KeyCode.ButtonA, L.glyph + 2, 1)
	end
	self.nextGlyph.Visible = input ~= "Touch"
	self.leaveGlyph.Visible = input == "Gamepad"
	self:highlight()
end

-- the highlighted choice (pad): a bright ring and a little lift; mouse / touch: UIKit's own hover
function TalkPanel:highlight()
	local pad = self.ui.input == "Gamepad"
	for i, b in self.buttons do
		local on = pad and self.offerOn and i == self.choice
		local focus = b:FindFirstChild("Focus")
		if focus then
			focus.Visible = on
			local fs = focus:FindFirstChildOfClass("UIStroke")
			if fs then
				fs.Thickness = if on then 3 else 2
			end
		end
		local sc = b:FindFirstChild("PressScale")
		if sc then
			(sc :: UIScale).Scale = if on then 1.05 else 1
		end
	end
end

function TalkPanel:refresh()
	-- (2026-11-07, the user's test log: "TalkPanel:1082: attempt to index nil with 'Text'" from the AbsoluteSize handler:
	-- the panel's first build reads the ScreenGui's AbsoluteSize (fit), and the size it gets fires that handler at once,
	-- while build is still before its name plate; nothing to refresh until the panel is built)
	if not self.alive or not self.plateText then
		return
	end
	if (self.ui.phone == true) ~= self.builtPhone then
		-- phone <-> not: everything at the other size (keeps what's on it)
		local name, color = self.plateText.Text, self.speakerColor
		self:build()
		self:setSpeaker(name, color)
		self:_render()
		if self.isOpen then
			self.holder.Position = UDim2.new(0.5, 0, 1, self.restY)
		end
		self.next.Visible = self.isOpen and not self.typing and not self.offerOn
		self.offerF.Visible = self.offerOn
		self.text.Visible = not self.offerOn
		return
	end
	local rootW = self:fit()
	local L = layoutFor(self.ui, rootW)
	self.L.W = L.W
	self.holder.Size = UDim2.fromOffset(L.W, self.L.H)
end

---------------------------------------------------------------------------------------------------------------------
-- Showing
---------------------------------------------------------------------------------------------------------------------
function TalkPanel:open()
	self.isOpen = true
	self:fit()
	self.back.Enabled = true
	self.gui.Enabled = true
	self.offerOn = false
	self.offerF.Visible = false
	self.text.Visible = true
	self.typer:set("")
	self.typing = false
	self.next.Visible = false
	self:chip(nil)
	self:glyphs()
	local L = self.L
	self.holder.Position = UDim2.new(0.5, 0, 1, L.H + 40)
	tween(self.holder, 0.42, { Position = UDim2.new(0.5, 0, 1, self.restY) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
end

function TalkPanel:close(instant: boolean?)
	self.isOpen = false
	self.typing = false
	self.offerOn = false
	self.typer.typing, self.typer.fading = false, false
	TalkPanel.voiceStop()
	local L = self.L
	local token = (self.closeToken or 0) + 1
	self.closeToken = token
	if instant then
		self.holder.Position = UDim2.new(0.5, 0, 1, L.H + 40)
		self.gui.Enabled = false
		self.back.Enabled = false
		return
	end
	tween(self.holder, 0.3, { Position = UDim2.new(0.5, 0, 1, L.H + 40) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.delay(0.32, function()
		if self.alive and self.closeToken == token and not self.isOpen then
			self.gui.Enabled = false
			self.back.Enabled = false
		end
	end)
end

function TalkPanel:setSpeaker(name: string, color: Color3?)
	local c = color or C.silver
	local changed = self.plateText.Text ~= name
	self.speakerColor = c
	self.plateText.Text = name
	self.plate.BackgroundColor3 = c
	self.plateText.TextColor3 = inkFor(c)
	self.plateStroke.Color = shade(c, 0.55)
	self.stripe.BackgroundColor3 = c
	if changed and self.isOpen then
		self.plateScale.Scale = 0.86
		tween(self.plateScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

-- the label's text: typed part shown (the newest letters fading in), the rest there but transparent
function TalkPanel:_render()
	self.typer:render(os.clock())
end

-- the speaker's Cast gender ("f" / "m"): their voice's pitch (VOICE.pitch); nil = the recordings' own pitch
function TalkPanel:setVoice(gender: string?)
	self.gender = gender
end

function TalkPanel:say(text: string, cps: number?)
	self.typer:set(text, cps)
	self.typing = self.typer.typing
	self.offerOn = false
	self.offerF.Visible = false
	self.text.Visible = true
	self.next.Visible = false
end

function TalkPanel:finish()
	if not self.typing then
		return
	end
	self.typer:finish()
	self.typing = false
	TalkPanel.voiceStop()
	self.next.Visible = true
	if self.onTyped then
		self.onTyped()
	end
end

function TalkPanel:step(dt: number)
	if not self.alive or not self.isOpen then
		return
	end
	if self.typer:step(dt, os.clock()) then
		-- the line is out: the voice stops, the chevron shows
		self.typing = false
		TalkPanel.voiceStop()
		self.next.Visible = not self.offerOn
		if self.onTyped then
			self.onTyped()
		end
	end
	if self.next.Visible then
		self.pulse += dt
		local k = (math.sin(self.pulse * 5) + 1) / 2
		self.chevron.Position = UDim2.new(0.5, 0, 0.5, math.floor(k * 3 + 0.5) - 1)
		UIKit.tint(self.chevron, C.silver:Lerp(C.muted, k * 0.6))
	end
end

-- o = { icon, title, reward?, time?, crates?, color?, arm?, price? }; onPick("accept" | "later"). price (SKYDIVE 2026-11-22) =
-- what ACCEPT costs (a card selling something: JETT's parachute), shown before the rest in red. crates = Config's
-- { [crate id] = n } (GETAWAY: 5 Pro): the crate's picture and xN beside the money. arm: s after it shows that an ACCEPT
-- (a key, the pad, a click or a tap) is ignored, LATER always goes (TalkController: the next quest's card after a quest's
-- end, so a press meant for the line before, or a key still being hit from the drive, never takes a quest)
function TalkPanel:offer(o: any, onPick: (string) -> ())
	local L = self.L
	self.onPick = onPick
	for _, c in self.well:GetChildren() do
		if c:IsA("GuiObject") and c.Name ~= "InnerShadow" then
			c:Destroy()
		end
	end
	local icon = TalkPanel.icon(o.icon or "talkOffer", self.well, math.floor(L.iconD * 0.6), o.color or C.cyan)
	icon.ZIndex = 6
	for _, d in icon:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 6
		end
	end
	self.offerTitle.Text = string.upper(tostring(o.title or ""))
	for _, c in self.offerInfo:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	if type(o.reward) == "number" and o.reward > 0 then
		local row = ShopIcons.money(self.offerInfo, o.reward, L.info, C.cyan, nil, nil, { LayoutOrder = 1 })
		row.ZIndex = 6
	end
	-- SKYDIVE 2026-11-22: a card that sells something (JETT's parachute) shows its price in red (what ACCEPT costs), first
	if type(o.price) == "number" and o.price > 0 then
		local row = ShopIcons.money(self.offerInfo, o.price, L.info, C.red, nil, nil, { LayoutOrder = 0 })
		row.ZIndex = 6
	end
	if type(o.crates) == "table" then
		for crateId, n in o.crates do
			if type(crateId) == "string" and type(n) == "number" and n > 0 then
				local cr = frame(self.offerInfo, { Name = "Crates", Size = UDim2.fromOffset(0, L.info + 6), AutomaticSize = X, LayoutOrder = 2, ZIndex = 6 })
				UIKit.list(cr, "x", 3, nil, Enum.VerticalAlignment.Center)
				local ic = ShopIcons.draw("crate_" .. string.lower(crateId), cr, math.floor(L.info * 1.45), C.silver)
				ic.LayoutOrder = 1
				label(cr, "x" .. n, L.info, F.display, C.cyan, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 6 })
				for _, d in cr:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 6
					end
				end
			end
		end
	end
	if type(o.time) == "number" and o.time > 0 then
		local t = frame(self.offerInfo, { Name = "Time", Size = UDim2.fromOffset(0, L.info + 6), AutomaticSize = X, LayoutOrder = 3, ZIndex = 6 })
		UIKit.list(t, "x", 5, nil, Enum.VerticalAlignment.Center)
		ShopIcons.draw("clock", t, math.floor(L.info * 1.15), C.muted).LayoutOrder = 1
		label(t, UIKit.time(o.time), L.info, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 6 })
	end
	self.choice = 1
	self.armUntil = os.clock() + math.max(0, tonumber(o.arm) or 0)
	self.offerOn = true
	self.typing = false
	self.typer.typing, self.typer.fading = false, false
	TalkPanel.voiceStop()
	self.text.Visible = false
	self.next.Visible = false
	self.offerF.Visible = true
	self:glyphs()
	-- in with a little rise
	self.offerF.Position = UDim2.fromOffset(0, 8)
	tween(self.offerF, 0.25, { Position = UDim2.fromOffset(0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
end

function TalkPanel:move(dir: number)
	if not self.offerOn then
		return
	end
	local n = math.clamp(self.choice + dir, 1, #self.buttons)
	if n ~= self.choice then
		self.choice = n
		UIKit.sound("hover", true)
		self:glyphs()
	end
end

function TalkPanel:pick(which: number?)
	if not self.offerOn then
		return
	end
	if (which or self.choice) == 1 and os.clock() < (self.armUntil or 0) then
		return -- (ACCEPT while the card has only just come up: not yet; LATER always goes)
	end
	if which then
		self.choice = which
	end
	self.offerOn = false
	local cb = self.onPick
	self.onPick = nil
	local b = self.buttons[self.choice]
	local sc = b and b:FindFirstChild("PressScale")
	if sc then
		(sc :: UIScale).Scale = 0.95
		tween(sc, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
	if cb then
		cb(if self.choice == 1 then "accept" else "later")
	end
end

-- the chip at the top right: ("reward", amount) | ("wait", seconds) | nil (hidden). (nil, nil, true): it shrinks away
-- over CHIP_OUT s first (TalkController: the reward just paid, as the talk goes on to the person's next quest)
local CHIP_OUT = 0.18
function TalkPanel:chip(kind: string?, value: number?, out: boolean?)
	local chip = self.chipF
	self.chipToken = (self.chipToken or 0) + 1
	if self.chipTween then
		self.chipTween:Cancel()
		self.chipTween = nil
	end
	local sc = chip:FindFirstChildOfClass("UIScale") or new("UIScale", nil, chip)
	if kind == nil and out == true and chip.Visible then
		local token = self.chipToken
		self.chipTween = tween(sc, CHIP_OUT, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.delay(CHIP_OUT + 0.02, function()
			if self.alive and self.chipToken == token then
				self:chip(nil)
			end
		end)
		return
	end
	for _, c in chip:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	sc.Scale = 1
	local L = self.L
	if kind == "reward" and type(value) == "number" and value > 0 then
		ShopIcons.money(chip, value, L.plateText, C.cyan, "+", nil, { LayoutOrder = 1 })
		chip.Visible = true
		sc.Scale = 0.6
		self.chipTween = tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	elseif kind == "wait" and type(value) == "number" and value > 0 then
		ShopIcons.draw("clock", chip, math.floor(L.plateText * 1.15), C.muted).LayoutOrder = 1
		label(chip, UIKit.time(value), L.plateText, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		chip.Visible = true
	else
		chip.Visible = false
	end
end

-- a quick dip to black: down over `t`, `mid()` at the bottom, back up over `t`
function TalkPanel:dip(t: number, mid: (() -> ())?)
	local f = self.dipFrame
	local info = TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local tw = TweenService:Create(f, info, { BackgroundTransparency = 0 })
	tw:Play()
	tw.Completed:Once(function()
		if mid then
			pcall(mid)
		end
		TweenService:Create(f, info, { BackgroundTransparency = 1 }):Play()
	end)
end

-- the panel's top edge (its name plate included) as a share of the whole screen's height, from the top
function TalkPanel:topShare(): number
	local full = self.back.AbsoluteSize.Y
	if full <= 0 then
		return 0.72
	end
	local s = self.scale.Scale
	local L = self.L
	-- every ScreenGui shares one space (no inset to add): the panel's top, measured from the full-screen gui's top
	local top = self.gui.AbsolutePosition.Y + self.gui.AbsoluteSize.Y - (L.bottom + L.H + L.plateH / 2) * s
	return math.clamp((top - self.back.AbsolutePosition.Y) / full, 0.3, 0.95)
end

function TalkPanel:destroy()
	self.alive = false
	TalkPanel.voiceStop()
	for _, c in self.conns do
		c:Disconnect()
	end
	self.gui:Destroy()
	self.back:Destroy()
end

---------------------------------------------------------------------------------------------------------------------
-- A person's face (user, 2026-11-06: "when he speaks at the end make it have his face instead of a random icon": the
-- call card at the end of GETAWAY): their Cast look (Missions.Cast: describe + dress, the way NpcController builds
-- them) built once on this client, every part put where its joint holds it at rest (joints don't move parts in a
-- ViewportFrame), anchored, in a ViewportFrame filling the card's well, the camera square on the face. The drawn
-- icon shows until it's ready; no Cast row or a failed build: the icon stays.
---------------------------------------------------------------------------------------------------------------------
local PORTRAIT_FOV = 24
local portraitCache: { [string]: Model | false } = {}
local portraitWaiting: { [string]: { (Model?) -> () } } = {}

local function castMod(): any
	local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	local missions = shared and shared:FindFirstChild("Missions")
	local m = missions and missions:FindFirstChild("Cast")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: ModuleScript)
	return if ok and type(mod) == "table" then mod else nil
end

-- every part where its joints hold it at rest, from the root out (Motor6D / Weld: Part0 * C0 = Part1 * C1;
-- AnimationConstraint / RigidConstraint: their two attachments meet)
local function restPose(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	if not root or not root:IsA("BasePart") then
		return
	end
	local known: { [BasePart]: boolean } = { [root] = true }
	local links = {}
	for _, d in model:GetDescendants() do
		local c = d :: any
		if d:IsA("JointInstance") and c.Part0 and c.Part1 then
			table.insert(links, { a = c.Part0, b = c.Part1, ab = c.C0 * c.C1:Inverse() })
		elseif (d:IsA("AnimationConstraint") or d:IsA("RigidConstraint")) and c.Attachment0 and c.Attachment1 then
			local a0, a1 = c.Attachment0 :: Attachment, c.Attachment1 :: Attachment
			local p0, p1 = a0.Parent, a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
				table.insert(links, { a = p0, b = p1, ab = a0.CFrame * a1.CFrame:Inverse() })
			end
		end
	end
	local moved = true
	while moved do
		moved = false
		for _, l in links do
			if known[l.a] and not known[l.b] then
				l.b.CFrame = l.a.CFrame * l.ab
				known[l.b] = true
				moved = true
			elseif known[l.b] and not known[l.a] then
				l.a.CFrame = l.b.CFrame * l.ab:Inverse()
				known[l.a] = true
				moved = true
			end
		end
	end
end

-- the person's model for a portrait, built once (cb gets it, or nil)
function TalkPanel.portrait(npc: string, cb: ((Model?) -> ())?)
	local have = portraitCache[npc]
	if have ~= nil then
		if cb then
			cb(if have then have else nil)
		end
		return
	end
	local waiting = portraitWaiting[npc]
	if waiting then
		if cb then
			table.insert(waiting, cb)
		end
		return
	end
	local list: { (Model?) -> () } = {}
	if cb then
		table.insert(list, cb)
	end
	portraitWaiting[npc] = list
	task.spawn(function()
		local model: Model? = nil
		local ok, err = pcall(function()
			local Cast = castMod()
			if not Cast or not Cast.People or not Cast.People[npc] or not Cast.describe then
				return
			end
			local desc = Cast.describe(npc)
			if not desc then
				return
			end
			local m = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
			if Cast.dress then
				pcall(Cast.dress, npc, m)
			end
			restPose(m)
			for _, d in m:GetDescendants() do
				if d:IsA("BaseScript") or d:IsA("Sound") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
				end
			end
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			if m:FindFirstChild("Head") then
				model = m
			else
				m:Destroy()
			end
		end)
		if not ok then
			warn("[TalkPanel] portrait of " .. npc .. ": " .. tostring(err))
		end
		portraitCache[npc] = model or false
		portraitWaiting[npc] = nil
		for _, f in list do
			pcall(f, model)
		end
	end)
end

-- a ViewportFrame showing the model's face, filling `parent` (inset 2, rounded)
function TalkPanel.faceView(template: Model, parent: Instance, z: number): (ViewportFrame?, FaceControls?)
	local model = template:Clone()
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		model:Destroy()
		return nil, nil
	end
	local vp = new("ViewportFrame", {
		Name = "Face", BackgroundTransparency = 1, Size = UDim2.new(1, -4, 1, -4), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), ZIndex = z, Ambient = Color3.fromRGB(150, 152, 160), LightColor = Color3.fromRGB(255, 246, 236),
	})
	corner(vp, 10)
	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	model.Parent = wm
	local hc = head.CFrame
	local tall = head.Size.Y * 1.75 -- (the head with its hair, the collar under it)
	local dist = (tall / 2) / math.tan(math.rad(PORTRAIT_FOV / 2))
	local focus = hc.Position + hc.UpVector * (head.Size.Y * 0.1)
	local cam = Instance.new("Camera")
	cam.FieldOfView = PORTRAIT_FOV
	cam.CFrame = CFrame.lookAt(focus + hc.LookVector * dist + hc.UpVector * (dist * 0.05), focus, hc.UpVector)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.LightDirection = (-hc.LookVector - hc.UpVector * 0.55 + hc.RightVector * 0.35).Unit
	vp.Parent = parent
	return vp, head:FindFirstChildOfClass("FaceControls")
end

---------------------------------------------------------------------------------------------------------------------
-- The call card: a person speaking from afar (THE BOSS's last word when the getaway is done, from his Sky Deck): no
-- camera, no TalkActive, the player keeps driving with the whole HUD. The panel's look at a smaller size: smoked glass
-- with depth, the caller's icon in a pressed-in well, the speaker's name plate over the top edge with a little live
-- "line" glyph (three bars breathing), the typed line (fade-in letters, the same voice as a talk), a thin
-- bar in the speaker's colour filling for the time until the next line (TalkController advances it by itself; a tap /
-- click on the card, Enter, T or LB sooner). Placed every half second in the first free spot that covers nothing of
-- the HUD (its controls, the speedometer, the minimap, the cash, the mission card, Roblox's thumbstick / jump) nor
-- the slots of the HUD's transient top-centre pieces (the caught bar, the air multiplier, the popups), even while they
-- are hidden: under the screen's middle first (between the cash and the speedometer on PC / console, between the
-- steering pad and the pedals on a wide phone), else down from the top bar. Its own ScreenGui at DisplayOrder 48 (under
-- MissionHud 49 and the HUD 50: anything of theirs opening over that spot draws on top).
-- TalkController drives it: open(o), close(instant?), setSpeaker(name, color, gender), say(text), finish(), readBar(s?),
-- isOpen, typing; callback onAdvance().
---------------------------------------------------------------------------------------------------------------------
local Call = {}
Call.__index = Call
TalkPanel.Call = Call

type CallLayout = { W: number, H: number, text: number, plateText: number, plateH: number, well: number, pad: number, glyph: number, gap: number }

local function callLayout(ui: any, rootW: number): CallLayout
	if ui.phone == true then
		return { W = math.min(330, rootW - 24), H = 78, text = 15, plateText = 11, plateH = 22, well = 46, pad = 12, glyph = 14, gap = 10 }
	end
	return { W = math.min(470, rootW - 48), H = 96, text = 19, plateText = 13, plateH = 26, well = 58, pad = 16, glyph = 16, gap = 14 }
end

-- the HUD's transient top-centre pieces: their slots stay free even while hidden
local RESERVE = { Caught = true, AirBar = true, Popups = true }
type Rect = { x: number, y: number, w: number, h: number }

local function rectOf(g: GuiObject, origin: Vector2, s: number): Rect
	local p, z = (g.AbsolutePosition - origin) / s, g.AbsoluteSize / s
	return { x = p.X, y = p.Y, w = z.X, h = z.Y }
end

local function hit(a: Rect, b: Rect, m: number): number
	local w = math.min(a.x + a.w, b.x + b.w + m) - math.max(a.x, b.x - m)
	local h = math.min(a.y + a.h, b.y + b.h + m) - math.max(a.y, b.y - m)
	return if w > 0 and h > 0 then w * h else 0
end

-- rects of what a GuiObject tree shows (big see-through containers are looked into, not counted)
local function collect(g: Instance, origin: Vector2, s: number, screen: Vector2, out: { Rect }, depth: number, reserveTop: boolean)
	for _, c in g:GetChildren() do
		if c:IsA("GuiObject") then
			local reserve = reserveTop and depth == 1 and RESERVE[c.Name] == true
			if c.Visible or reserve then
				local r = rectOf(c, origin, s)
				if reserve and c.Name == "Popups" then
					-- (an empty popup column is 0 x 0: keep the band its words take)
					r = { x = r.x + r.w / 2 - 180, y = r.y, w = 360, h = math.max(r.h, 90) }
				end
				local huge = r.w > screen.X * 0.45 or r.h > screen.Y * 0.45
				local container = (c:IsA("Frame") and c.BackgroundTransparency >= 1) or c:IsA("CanvasGroup")
				if huge and depth < 4 and container then
					collect(c, origin, s, screen, out, depth + 1, false)
				elseif r.w > 1 and r.h > 1 and not huge then
					table.insert(out, r)
				end
			end
		end
	end
end

function TalkPanel.newCall(ui: any, opts: any?): any
	local self = setmetatable({}, Call) :: any
	self.ui = ui
	self.alive = true
	self.isOpen = false
	self.typing = false
	self.gender = nil :: string? -- (the caller's Cast gender: their voice, VOICE.pitch)
	self.pulse = 0
	self.conns = {} :: { RBXScriptConnection }
	self.slot = nil :: number?
	self.placeAt = 0
	self.readT0, self.readLen = 0, 0
	local lp: any = ui.player or Players.LocalPlayer
	local playerGui = if typeof(lp) == "Instance" then lp:WaitForChild("PlayerGui") else lp.PlayerGui
	self.playerGui = playerGui
	local gui = new("ScreenGui", { Name = "HeistCall", ResetOnSpawn = false, DisplayOrder = 48, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false })
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	self.root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.scale = new("UIScale", nil, self.root)
	gui.Parent = playerGui
	self.gui = gui
	table.insert(self.conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self.alive and self.plateText then -- (not before its first build has made the name plate: TalkPanel:refresh)
			if (self.ui.phone == true) ~= self.builtPhone then
				local name, color = self.plateText.Text, self.color
				self:build()
				self:setSpeaker(name, color, self.gender)
				-- (the new well: the caller's face or icon again)
				if self.faceNpc then
					self:setFace(self.faceNpc, self.iconName, self.iconColor)
				elseif self.iconName then
					self:setIcon(self.iconName, self.iconColor)
				end
				self.typer:render(os.clock())
			end
			self.slot = nil
			self.placeAt = 0
		end
	end))
	table.insert(self.conns, UserInputService.LastInputTypeChanged:Connect(function()
		task.defer(function()
			if self.alive then
				self:glyphs()
			end
		end)
	end))
	self:build()
	if not (opts and opts.manual) then
		table.insert(self.conns, RunService.RenderStepped:Connect(function(dt)
			if self.isOpen then
				local ok, err = pcall(self.step, self, dt)
				if not ok then
					warn("[TalkPanel call]", err)
				end
			end
		end))
	end
	return self
end

function Call:fit(): number
	local s = UIKit.num(self.ui.scale)
	if s <= 0 then
		s = 1
	end
	self.scale.Scale = s
	local abs = self.gui.AbsoluteSize
	local w, h = math.max(abs.X, 320) / s, math.max(abs.Y, 200) / s
	self.root.Size = UDim2.fromOffset(w, h)
	return w
end

function Call:build()
	if self.holder then
		self.holder:Destroy()
	end
	local ui = self.ui
	local L = callLayout(ui, self:fit())
	self.L = L
	self.builtPhone = ui.phone == true
	local holder = frame(self.root, { Name = "Card", Size = UDim2.fromOffset(L.W, L.H), Position = UDim2.fromOffset(0, -400) })
	self.holder = holder
	self.pop = new("UIScale", nil, holder)
	-- depth: a soft shadow, a darker lip, the face
	local sh = frame(holder, { Name = "Shadow", BackgroundTransparency = 0.62, BackgroundColor3 = C.black, Size = UDim2.new(1, 10, 1, 10), Position = UDim2.fromOffset(-5, 2), ZIndex = 1 })
	corner(sh, 18)
	local lip = frame(holder, { Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = shade(C.panel, 0.55), Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 3), ZIndex = 2 })
	corner(lip, 14)
	local face = frame(holder, { Name = "Face", BackgroundTransparency = 0.03, BackgroundColor3 = C.panel, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(face, 14)
	stroke(face, shade(C.panel, 0.5), 1.5)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 205)) }, face)
	frame(face, { Name = "Highlight", BackgroundTransparency = 0.82, BackgroundColor3 = C.silver, Size = UDim2.new(1, -28, 0, 1), Position = UDim2.fromOffset(14, 3), ZIndex = 4 })
	-- the caller's icon in a pressed-in well
	local well = frame(face, {
		Name = "Well", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.pad - 2, 0.5, 3), Size = UDim2.fromOffset(L.well, L.well),
		BackgroundTransparency = 0, BackgroundColor3 = shade(C.panel, 0.62), ZIndex = 5,
	})
	corner(well, 12)
	stroke(well, shade(C.panel, 0.4), 1.5)
	local inner = frame(well, { Name = "InnerShadow", BackgroundTransparency = 0, BackgroundColor3 = C.black, Size = UDim2.new(1, 0, 0, math.floor(L.well * 0.32)), ZIndex = 5 })
	corner(inner, 12)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1) }, inner)
	self.well = well
	-- the line
	local tx = L.pad - 2 + L.well + L.gap
	local top = math.floor(L.plateH / 2) + 6
	self.text = label(face, "", L.text, F.body, C.silver, {
		Name = "Line", RichText = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(tx, top), Size = UDim2.new(1, -tx - (L.glyph + 30), 1, -top - 12), ZIndex = 5, LineHeight = 1.05,
	})
	if self.typer then
		self.typer.label = self.text
	else
		self.typer = Typer.new(self.text)
		self.typer.onChar = function(ch: string)
			letterVoice(self, ch)
		end
	end
	-- the time until the next line: a hairline in the speaker's colour
	local track = frame(face, {
		Name = "ReadTrack", BackgroundTransparency = 0, BackgroundColor3 = shade(C.panel, 0.6), AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, tx, 1, -7), Size = UDim2.new(1, -tx - 14, 0, 2), ZIndex = 5,
	})
	corner(track, "full")
	self.readFill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromScale(0, 1), ZIndex = 6 })
	corner(self.readFill, "full")
	self.readTrack = track
	track.Visible = false
	-- next: the talk key + a pulsing chevron, bottom right, once the line is out
	local nextF = frame(face, { Name = "Next", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.fromOffset(0, L.glyph + 4), AutomaticSize = X, ZIndex = 6, Visible = false })
	UIKit.list(nextF, "x", 5, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.nextGlyph = frame(nextF, { Name = "Glyph", Size = UDim2.fromOffset(0, L.glyph), AutomaticSize = X, LayoutOrder = 1, ZIndex = 6 })
	UIKit.list(self.nextGlyph, "x", 4, nil, Enum.VerticalAlignment.Center)
	local chevBox = frame(nextF, { Name = "ChevronBox", Size = UDim2.fromOffset(L.glyph + 2, L.glyph + 4), LayoutOrder = 2, ZIndex = 6 })
	self.chevron = UIKit.chevron(chevBox, "down", L.glyph, math.max(2, math.floor(L.glyph * 0.16)), C.silver)
	self.next = nextF
	-- the name plate + the live line glyph, over the top edge
	local row = frame(holder, { Name = "PlateRow", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(L.pad - 6, 0), Size = UDim2.fromOffset(0, L.plateH), AutomaticSize = X, ZIndex = 8 })
	UIKit.list(row, "x", 6, nil, Enum.VerticalAlignment.Center)
	local plate = frame(row, { Name = "Plate", Size = UDim2.fromOffset(0, L.plateH), AutomaticSize = X, BackgroundTransparency = 0, BackgroundColor3 = C.silver, LayoutOrder = 1, ZIndex = 8 })
	corner(plate, "full")
	self.plateStroke = stroke(plate, shade(C.silver), 2)
	UIKit.pad(plate, if self.builtPhone then 10 else 14, if self.builtPhone then 10 else 14, 0, 0)
	self.plateText = label(plate, "", L.plateText, F.display, C.charcoal, { Name = "Name", AutomaticSize = X, Size = UDim2.fromScale(0, 1), ZIndex = 9, TextXAlignment = Enum.TextXAlignment.Center })
	self.plateScale = new("UIScale", nil, plate)
	self.plate = plate
	local sig = frame(row, { Name = "Line", Size = UDim2.fromOffset(L.plateH, L.plateH), BackgroundTransparency = 0.05, BackgroundColor3 = C.charcoal, LayoutOrder = 2, ZIndex = 8 })
	corner(sig, "full")
	stroke(sig, shade(C.charcoal, 0.5), 1.5)
	self.sigBars = {}
	local bw = math.max(2, math.floor(L.plateH * 0.12))
	for i = 1, 3 do
		local hgt = math.floor(L.plateH * (0.18 + 0.14 * i))
		local b = frame(sig, {
			Name = "Bar" .. i, BackgroundTransparency = 0, BackgroundColor3 = C.silver, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, (i - 2) * (bw + 2), 0.5, math.floor(L.plateH * 0.28)), Size = UDim2.fromOffset(bw, hgt), ZIndex = 9,
		})
		corner(b, "full")
		self.sigBars[i] = b
	end
	-- tap / click anywhere on the card: on to the next line (or the whole line at once while it types)
	local tap = new("TextButton", {
		Name = "Tap", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1, Selectable = false,
		Size = UDim2.fromScale(1, 1), ZIndex = 10,
	}, holder)
	tap.Activated:Connect(function()
		if self.isOpen and self.onAdvance then
			self.onAdvance()
		end
	end)
	self:glyphs()
	if self.color then
		self:setSpeaker(self.plateText.Text, self.color, self.gender)
	end
end

-- the advance key's glyph: T (the talk key) on a keyboard, the pad's LB, nothing on touch (tap the card)
function Call:glyphs()
	local g = self.nextGlyph
	for _, c in g:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local input = self.ui.input or "Keyboard"
	if input == "Keyboard" then
		UIKit.keycap(g, "T", self.L.glyph, 1)
	elseif input == "Gamepad" then
		UIKit.padImage(g, Enum.KeyCode.ButtonL1, self.L.glyph + 2, 1)
	end
	g.Visible = input ~= "Touch"
end

function Call:setIcon(name: string?, color: Color3?)
	for _, c in self.well:GetChildren() do
		if c:IsA("GuiObject") and c.Name ~= "InnerShadow" then
			c:Destroy()
		end
	end
	local icon = TalkPanel.icon(name or "bubble", self.well, math.floor(self.L.well * 0.62), color or C.cyan)
	icon.ZIndex = 6
	for _, d in icon:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 6
		end
	end
	self.iconName, self.iconColor = name, color
	self.faceNpc, self.faceFc, self.faceJaw = nil, nil, 0
end

-- the caller's face in the well (TalkPanel.portrait / faceView), their drawn icon until it's ready
function Call:setFace(npc: string, icon: string?, color: Color3?)
	self:setIcon(icon or npc, color)
	self.faceNpc = npc
	TalkPanel.portrait(npc, function(model: Model?)
		if not model or not self.alive or self.faceNpc ~= npc or not self.well then
			return
		end
		local old = {}
		for _, c in self.well:GetChildren() do
			if c:IsA("GuiObject") and c.Name ~= "InnerShadow" then
				table.insert(old, c)
			end
		end
		local vp, fc = TalkPanel.faceView(model, self.well, 6)
		if vp then
			for _, c in old do
				c:Destroy()
			end
			self.faceFc, self.faceJaw = fc, 0
		end
	end)
end

function Call:setSpeaker(name: string, color: Color3?, gender: string?)
	local c = color or C.silver
	local changed = self.plateText.Text ~= name
	self.color = c
	self.gender = gender -- (their Cast gender: their voice, VOICE.pitch)
	self.plateText.Text = name
	self.plate.BackgroundColor3 = c
	self.plateText.TextColor3 = inkFor(c)
	self.plateStroke.Color = shade(c, 0.55)
	self.readFill.BackgroundColor3 = c
	if changed and self.isOpen then
		self.plateScale.Scale = 0.86
		tween(self.plateScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

function Call:say(text: string, cps: number?)
	self.typer:set(text, cps)
	self.typing = self.typer.typing
	self.next.Visible = false
	self:readBar(nil)
end

function Call:finish()
	if not self.typing then
		return
	end
	self.typer:finish()
	self.typing = false
	TalkPanel.voiceStop()
	self.next.Visible = true
end

-- the bar filling over `seconds` (the time until the next line); nil hides it
function Call:readBar(seconds: number?)
	if seconds and seconds > 0 then
		self.readT0, self.readLen = os.clock(), seconds
		self.readFill.Size = UDim2.fromScale(0, 1)
		self.readTrack.Visible = true
	else
		self.readLen = 0
		self.readTrack.Visible = false
	end
end

-- the first free spot (see the header); keeps the one it has while that stays free
function Call:place(force: boolean?)
	local L = self.L
	local s = math.max(0.01, self.scale.Scale)
	local origin = self.root.AbsolutePosition
	local screen = self.root.AbsoluteSize / s
	local W, H = L.W, L.H
	local obs: { Rect } = {}
	local pg = self.playerGui
	local rui = pg:FindFirstChild("RoadsterUI")
	local rroot = rui and rui:FindFirstChild("Root")
	local rscreen = rroot and rroot:FindFirstChild("Screen")
	local hud = rscreen and rscreen:FindFirstChild("HUD")
	if hud and hud:IsA("GuiObject") and hud.Visible then
		collect(hud, origin, s, screen, obs, 1, true)
	end
	local mh = pg:FindFirstChild("MissionHud")
	local mroot = mh and mh:FindFirstChild("Root")
	local card = mroot and mroot:FindFirstChild("Card")
	if card and card:IsA("GuiObject") and card.Visible then
		table.insert(obs, rectOf(card, origin, s))
	end
	local touch = pg:FindFirstChild("TouchGui")
	local tcf = touch and touch:FindFirstChild("TouchControlFrame")
	if touch and touch:IsA("ScreenGui") and touch.Enabled and tcf then
		collect(tcf, origin, s, screen, obs, 2, false)
	end
	local cands: { Vector2 } = {}
	local cx = math.floor((screen.X - W) / 2)
	for _, dy in { 0, 26, 52, 78, 104 } do
		table.insert(cands, Vector2.new(cx, screen.Y - H - 16 - dy))
	end
	for y = 14, math.floor(screen.Y * 0.42), 14 do
		table.insert(cands, Vector2.new(cx, y))
	end
	for _, dx in { 90, -90, 180, -180 } do
		for y = 14, math.floor(screen.Y * 0.42), 28 do
			table.insert(cands, Vector2.new(cx + dx, y))
		end
	end
	local function cost(p: Vector2): number
		if p.X < 4 or p.Y < 4 or p.X + W > screen.X - 4 or p.Y + H > screen.Y - 4 then
			return math.huge
		end
		local me = { x = p.X, y = p.Y, w = W, h = H }
		local sum = 0
		for _, o in obs do
			sum += hit(me, o, 8)
		end
		return sum
	end
	local pick: number? = nil
	if not force and self.slot and cands[self.slot] and cost(cands[self.slot]) == 0 then
		pick = self.slot
	else
		local best = math.huge
		for i, p in cands do
			local c = cost(p)
			if c == 0 then
				pick = i
				break
			elseif c < best then
				best, pick = c, i
			end
		end
	end
	pick = pick or 1
	self.slot = pick
	local p = cands[pick :: number]
	self.free = cost(p) == 0
	local want = UDim2.fromOffset(math.floor(p.X + 0.5), math.floor(p.Y + 0.5))
	self.at = want
	return want
end

function Call:open(o: any?)
	local opt = o or {}
	self.isOpen = true
	self.closeToken = (self.closeToken or 0) + 1
	self.gui.Enabled = true
	self:fit()
	if type(opt.face) == "string" then
		self:setFace(opt.face, opt.icon, opt.color)
	else
		self:setIcon(opt.icon, opt.color)
	end
	self.typer:set("")
	self.typing = false
	self.next.Visible = false
	self:readBar(nil)
	self:glyphs()
	local want = self:place(true)
	self.placeAt = os.clock()
	-- in: a little rise and pop
	self.holder.Position = want + UDim2.fromOffset(0, 14)
	self.pop.Scale = 0.92
	tween(self.holder, 0.32, { Position = want }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	tween(self.pop, 0.32, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

function Call:close(instant: boolean?)
	local wasOpen = self.isOpen
	self.isOpen = false
	self.typing = false
	self.typer.typing, self.typer.fading = false, false
	TalkPanel.voiceStop()
	local token = (self.closeToken or 0) + 1
	self.closeToken = token
	if instant or not wasOpen then
		self.gui.Enabled = false
		return
	end
	local at = self.at or self.holder.Position
	tween(self.holder, 0.26, { Position = at + UDim2.fromOffset(0, 12) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	tween(self.pop, 0.26, { Scale = 0.9 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	task.delay(0.28, function()
		if self.alive and self.closeToken == token and not self.isOpen then
			self.gui.Enabled = false
		end
	end)
end

function Call:step(dt: number)
	if not self.alive or not self.isOpen then
		return
	end
	local now = os.clock()
	if self.typer:step(dt, now) then
		self.typing = false
		TalkPanel.voiceStop()
		self.next.Visible = true
	end
	-- the live line breathes (bar by bar), the chevron pulses once the line is out, the read bar fills
	self.pulse += dt
	-- the caller's mouth moves while their line types (the face's FaceControls)
	local fc = self.faceFc
	if fc then
		local want = if self.typing then 0.16 + 0.3 * math.abs(math.sin(self.pulse * 13)) else 0
		local v = math.floor(want * 25 + 0.5) / 25
		if v ~= self.faceJaw then
			self.faceJaw = v
			pcall(function()
				(fc :: any).JawDrop = v
			end)
		end
	end
	for i, b in self.sigBars do
		local k = (math.sin(self.pulse * 6 - i * 0.9) + 1) / 2
		local tr = math.floor((0.05 + 0.55 * (1 - k)) * 20 + 0.5) / 20
		if b.BackgroundTransparency ~= tr then
			b.BackgroundTransparency = tr
		end
	end
	if self.next.Visible then
		local k = (math.sin(self.pulse * 5) + 1) / 2
		self.chevron.Position = UDim2.new(0.5, 0, 0.5, math.floor(k * 3 + 0.5) - 1)
		UIKit.tint(self.chevron, C.silver:Lerp(C.muted, k * 0.6))
	end
	if self.readLen > 0 then
		local k = math.clamp((now - self.readT0) / self.readLen, 0, 1)
		self.readFill.Size = UDim2.fromScale(math.floor(k * 200 + 0.5) / 200, 1)
	end
	-- a free spot, twice a second (the HUD moves: on foot / driving, a panel's fold-out, a resize)
	if now - self.placeAt >= 0.5 then
		self.placeAt = now
		local want = self:place(false)
		if want ~= self.holder.Position and not self.moving then
			self.moving = true
			local tw = TweenService:Create(self.holder, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = want })
			tw.Completed:Once(function()
				self.moving = false
			end)
			tw:Play()
		end
	end
end

function Call:destroy()
	self.alive = false
	self.isOpen = false
	TalkPanel.voiceStop()
	for _, c in self.conns do
		c:Disconnect()
	end
	self.gui:Destroy()
end

return TalkPanel
