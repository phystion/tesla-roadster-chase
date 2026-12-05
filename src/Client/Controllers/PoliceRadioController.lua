--!strict
-- PoliceRadioController (2026-11-21): MY police scanner. User: "when police starts add a police call sfx that plays constantly - think
-- the helicoper has it". Every number is in Shared/ChaseConfig.PoliceRadio.
--
--   * While my police chase is on it plays the police radio calls one after another: a call, a short random gap (Gap), the next
--     call (never the same one twice running while there are two or more, never two at once). From the step the chase starts to
--     the step it ends; then the call playing fades out over FadeOut s and stops.
--   * "My police chase is on" = the LocalPlayer attribute Heat > 0 (Services/ChaseService writeAttrs: every chase starts in
--     ChaseService:startChase, a plain one, hit-and-run, a chase quest, Admin Abuse's run and Money Run, the tutorial's; it is
--     0 again from ChaseService:caught / a chase switched off / a safe zone). Not while I am cuffed (attribute Cuffed: the
--     arrest's last phase, Heat is still up then), in an Admin Abuse film (AdminCine / ClientMode "AdminCine") or outside the
--     world (ClientMode not in PoliceRadio.Modes: menu, garage, intro).
--   * A 2D sound (heard the same wherever the camera is) in SoundService, in the SFX group "RoadsterSfx" so the SOUND setting
--     rules it (set by hand here: SettingsController also routes a Sound with no group).
--   * A call that never loads or never ends is cut at MaxCall s; a loaded one at its own length + 0.3 s.
--   * One Heartbeat step; with no chase it reads one attribute and returns.
-- Tests: PoliceRadioController.debugPlayer, .deps = { sound = function(i, id) -> a Sound-like, now = function() -> s,
-- group = function() -> SoundGroup? }, .step(dt), .state(). No Sound is made outside a running game unless deps.sound makes it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))

local PoliceRadioController = {}
local C: any = PoliceRadioController

local SLACK = 0.3 -- s past a loaded call's own length before it is cut

local sounds: { any } = {} -- made on the first chase
local made = false
local running = false -- a chase is on and the radio is playing it
local cur: any = nil -- the call playing: { s, i, at, seen, loadedAt }
local gapUntil: number? = nil -- the next call starts at this time
local fade: any = nil -- the call fading out: { s, at }
local last = 0 -- index of the last call started
local lastT: number? = nil -- the last step's time while on
local rng = Random.new()

local function me(): any
	return C.debugPlayer or Players.LocalPlayer
end

local function now(): number
	local D = C.deps
	return if D and D.now then D.now() else os.clock()
end

local function sfxGroup(): SoundGroup?
	local D = C.deps
	if D and D.group then
		return D.group()
	end
	local g = SoundService:FindFirstChild("RoadsterSfx", true)
	return if g and g:IsA("SoundGroup") then g else nil
end

local function folder(): Instance
	local f = SoundService:FindFirstChild("PoliceRadio")
	if not f then
		f = Instance.new("Folder")
		f.Name = "PoliceRadio"
		f.Parent = SoundService
	end
	return f
end

-- the calls' Sounds, once (a check's fakes through deps.sound; none in edit mode without them)
local function ensure(R: any)
	if made then
		return
	end
	made = true
	local D = C.deps
	for i, id in R.Sounds or {} do
		local s: any = nil
		if D and D.sound then
			s = D.sound(i, id)
		elseif RunService:IsRunning() then
			s = Instance.new("Sound")
			s.Name = "PoliceRadio" .. i
			s.SoundId = id
			s.Looped = false
			s.Volume = R.Volume
			s.SoundGroup = sfxGroup()
			s.Parent = folder()
		end
		if s then
			table.insert(sounds, s)
		end
	end
end

local function stopFade()
	if fade then
		fade.s:Stop()
		fade = nil
	end
end

local function startCall(R: any, t: number)
	stopFade()
	local n = #sounds
	if n == 0 then
		return
	end
	local i = rng:NextInteger(1, n)
	if n >= 2 and i == last then
		i = i % n + 1 -- never the same one twice running
	end
	local s = sounds[i]
	s.Volume = R.Volume
	if s.SoundGroup == nil then
		s.SoundGroup = sfxGroup()
	end
	s.TimePosition = 0
	s:Play()
	last = i
	cur = { s = s, i = i, at = t, seen = false, loadedAt = if s.TimeLength > 0 then t else nil }
	gapUntil = nil
end

-- is the call over? nil = still on; "ended" = it played and ended (somewhere since the last step); "cut" = its time is up
local function callOver(R: any, t: number): string?
	local s = cur.s
	if s.IsPlaying then
		cur.seen = true
	elseif cur.seen then
		return "ended"
	end
	local len = s.TimeLength
	if len > 0 and not cur.loadedAt then
		cur.loadedAt = t
	end
	if t - cur.at >= (R.MaxCall or 12) then
		return "cut"
	end
	return if len > 0 and t - cur.loadedAt >= len / math.max(0.01, s.PlaybackSpeed) + SLACK then "cut" else nil
end

local function wanted(p: any, R: any): boolean
	local heat = p:GetAttribute("Heat")
	if not (type(heat) == "number" and heat > 0) then
		return false
	end
	if p:GetAttribute("Cuffed") ~= nil or p:GetAttribute("AdminCine") ~= nil then
		return false
	end
	local mode = p:GetAttribute("ClientMode")
	return type(mode) == "string" and R.Modes ~= nil and R.Modes[mode] == true
end

function C.step(_dt: number)
	local R = ChaseConfig.PoliceRadio
	local p = me()
	local on = false
	if p and R and R.Enabled then
		local heat = p:GetAttribute("Heat") -- (the one read with no chase on)
		if not running and not fade and not (type(heat) == "number" and heat > 0) then
			return
		end
		on = wanted(p, R)
	end
	local t = now()
	if on then
		ensure(R :: any)
		if not running then
			running = true
			startCall(R, t)
		elseif cur then
			local over = callOver(R, t)
			if over then
				cur.s:Stop()
				cur = nil
				-- the gap counts from when it went quiet: an ended call from the last step it was still heard (it ended after that)
				local from = if over == "ended" and lastT then lastT else t
				gapUntil = from + rng:NextNumber(R.Gap.min, R.Gap.max)
			end
		end
		if not cur and (gapUntil == nil or t >= (gapUntil :: number)) then
			startCall(R, t)
		end
		lastT = t
	elseif running or cur then
		-- the chase is over (or the radio silenced): the call playing fades out
		running = false
		gapUntil = nil
		lastT = nil
		if cur then
			stopFade()
			fade = { s = cur.s, at = t }
			cur = nil
		end
	end
	if fade then
		local k = (t - fade.at) / math.max(0.01, if R then R.FadeOut else 0)
		if k >= 1 - 1e-6 then
			fade.s:Stop()
			fade.s.Volume = if R then R.Volume else fade.s.Volume
			fade = nil
		else
			fade.s.Volume = (if R then R.Volume else 0) * (1 - k)
		end
	end
end

function C.state(): any
	return {
		running = running,
		made = made,
		sounds = sounds,
		current = cur and cur.s,
		index = cur and cur.i,
		gapUntil = gapUntil,
		fading = fade and fade.s,
		last = last,
	}
end

-- (tests) back to the start: nothing playing, nothing made
function C.reset()
	running, cur, gapUntil, fade, last, made, lastT = false, nil, nil, nil, 0, false, nil
	sounds = {}
end

function PoliceRadioController:Init() end

function PoliceRadioController:Start()
	local R = ChaseConfig.PoliceRadio
	if not (R and R.Enabled) then
		return
	end
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(C.step, dt)
		if not ok then
			warn("[PoliceRadio]", err)
		end
	end)
end

return PoliceRadioController
