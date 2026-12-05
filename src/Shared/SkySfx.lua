--!strict
-- SkySfx (V5 2026-11-28, design reports/V5_design.md D13 / B15, rows reports/V5_sounds.md): THE DIVE'S AND THE BOUNCER'S SOUND
-- PLAYER on a client. The rows are SkydiveConfig.Sfx's (S writes them with id 0; the coordinator fills the ids):
--   Sfx[name] = { id, volume, pitch, loop, start }
-- A row with id 0, no row, or no Sfx table at all = NOTHING PLAYS and nothing breaks: no error, no warning per call (a row
-- that is not a table / has a non-number id is warned about ONCE).
--   * One-shots are pooled (a few Sounds a name, reused when they have finished), all through the SoundGroup "RoadsterSfx"
--     (SoundService; the game's own effects group: its volume slider applies). `at` = a BasePart (the Sound rides on it), a
--     Vector3 (a pooled Attachment in the Terrain there) or nil (2D: heard everywhere, e.g. the HUD's sting).
--   * A loop = one Sound kept while it is wanted; `set` writes Volume / PlaybackSpeed only when a value moves by 0.02 or
--     more (no property write, no allocation, most frames); `stop(fade)` fades it out and frees it.
--   * Nothing plays outside a running game (Studio edit mode: RunService:IsRunning() false).
-- API (section 9):
--   SkySfx.row(name) -> row?          the row when it has a sound (a non-zero id), else nil (the caller's fallback)
--   SkySfx.play(name, at?, opts?) -> Sound?    opts.volume / opts.pitch MULTIPLY the row's
--   SkySfx.loop(name, parent?) -> { set(volume, pitch?), stop(fade?) }   volume / pitch multiply the row's
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = script.Parent
local okCfg, Cfg = pcall(function()
	return require(Shared:WaitForChild("SkydiveConfig") :: any)
end)
local SkydiveConfig: any = if okCfg then Cfg else nil

local SkySfx = {}

local POOL_PER_NAME = 3
local STEP = 0.02 -- a loop's value is written only when it moved this much

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, ...: any)
	if not warned[key] then
		warned[key] = true
		warn("[SkySfx]", ...)
	end
end

function SkySfx.row(name: string): any?
	local t = SkydiveConfig and SkydiveConfig.Sfx
	if type(t) ~= "table" then
		return nil
	end
	local r = t[name]
	if r == nil then
		return nil
	end
	if type(r) ~= "table" then
		warnOnce("row:" .. name, "Sfx row", name, "is not a table")
		return nil
	end
	local id = r.id
	if type(id) == "string" then
		id = tonumber((id :: string):match("%d+"))
	end
	if type(id) ~= "number" then
		warnOnce("id:" .. name, "Sfx row", name, "has no number id")
		return nil
	end
	if id == 0 then
		return nil
	end
	return r
end

local function idOf(r: any): string
	local id = r.id
	if type(id) == "string" then
		id = tonumber((id :: string):match("%d+")) or 0
	end
	return "rbxassetid://" .. tostring(math.floor(id))
end

local function group(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx")
	return if g and g:IsA("SoundGroup") then g else nil
end

local function home(): Folder
	local f = SoundService:FindFirstChild("SkySfx")
	if not f then
		f = Instance.new("Folder")
		f.Name = "SkySfx"
		f.Parent = SoundService
	end
	return f :: Folder
end

-- pooled one-shots: name -> Sounds; spots = pooled Attachments for a Vector3 place
local pools: { [string]: { Sound } } = {}
local spots: { Attachment } = {}
local spotAt = 0

local function spot(at: Vector3): Attachment
	spotAt = spotAt % 6 + 1
	local a = spots[spotAt]
	if not a or not a.Parent then
		a = Instance.new("Attachment")
		a.Name = "SkySfxSpot"
		a.Parent = workspace.Terrain
		spots[spotAt] = a
	end
	a.WorldPosition = at
	return a
end

local function freeSound(name: string, r: any): Sound
	local pool = pools[name]
	if not pool then
		pool = {}
		pools[name] = pool
	end
	-- a finished one (still alive)
	for i = #pool, 1, -1 do
		local s = pool[i]
		if not s.Parent then
			table.remove(pool, i)
		elseif not s.IsPlaying then
			return s
		end
	end
	if #pool >= POOL_PER_NAME then
		-- all busy: the oldest is cut and reused
		local s = table.remove(pool, 1) :: Sound
		table.insert(pool, s)
		s:Stop()
		return s
	end
	local s = Instance.new("Sound")
	s.Name = "SkySfx_" .. name
	s.SoundId = idOf(r)
	s.Looped = false
	s.RollOffMinDistance = 60 -- (V5 ROUND 2: was 12: a bounce was not heard from the chase camera)
	s.RollOffMaxDistance = 600
	s.Parent = home()
	table.insert(pool, s)
	return s
end

function SkySfx.play(name: string, at: (BasePart | Vector3)?, opts: { volume: number?, pitch: number? }?): Sound?
	local r = SkySfx.row(name)
	if not r or not RunService:IsRunning() then
		return nil
	end
	local ok, res = pcall(function(): Sound
		local s = freeSound(name, r)
		local g = group()
		if g and s.SoundGroup ~= g then
			s.SoundGroup = g
		end
		local parent: Instance
		if typeof(at) == "Instance" and (at :: Instance).Parent then
			parent = at :: Instance
		elseif typeof(at) == "Vector3" then
			parent = spot(at :: Vector3)
		else
			parent = home()
		end
		if s.Parent ~= parent then
			s.Parent = parent
		end
		s.Volume = (tonumber(r.volume) or 1) * (if opts and opts.volume then opts.volume else 1)
		s.PlaybackSpeed = (tonumber(r.pitch) or 1) * (if opts and opts.pitch then opts.pitch else 1)
		s.TimePosition = tonumber(r.start) or 0
		s:Play()
		return s
	end)
	if not ok then
		warnOnce("play:" .. name, "could not play", name, res)
		return nil
	end
	return res
end

local NOOP = { set = function(_: number, _p: number?) end, stop = function(_: number?) end }

function SkySfx.loop(name: string, parent: Instance?): any
	local r = SkySfx.row(name)
	if not r or not RunService:IsRunning() then
		return NOOP
	end
	local s = Instance.new("Sound")
	s.Name = "SkySfxLoop_" .. name
	s.SoundId = idOf(r)
	s.Looped = true
	s.Volume = 0
	s.PlaybackSpeed = tonumber(r.pitch) or 1
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 400
	local g = group()
	if g then
		s.SoundGroup = g
	end
	s.Parent = if parent and parent.Parent then parent else home()
	s.TimePosition = tonumber(r.start) or 0
	s:Play()
	local baseV, baseP = tonumber(r.volume) or 1, tonumber(r.pitch) or 1
	local lastV, lastP = -1, -1
	local stopped = false
	local h = {}
	function h.set(volume: number, pitch: number?)
		if stopped then
			return
		end
		if math.abs(volume - lastV) >= STEP then
			lastV = volume
			s.Volume = baseV * volume
		end
		local p = pitch or 1
		if math.abs(p - lastP) >= STEP then
			lastP = p
			s.PlaybackSpeed = baseP * p
		end
	end
	function h.stop(fade: number?)
		if stopped then
			return
		end
		stopped = true
		local f = fade or 0
		if f > 0 and s.Parent then
			local tw = TweenService:Create(s, TweenInfo.new(f, Enum.EasingStyle.Linear), { Volume = 0 })
			tw:Play()
			task.delay(f + 0.05, function()
				s:Destroy()
			end)
		else
			s:Destroy()
		end
	end
	return h
end

return SkySfx
