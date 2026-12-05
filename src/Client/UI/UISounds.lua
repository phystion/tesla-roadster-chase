--!strict
-- UISounds: every button's hover tick and click, and the few meaningful stings (user: "no ui
-- sfx ? add ui click sfx and hover sfx"). UIKit.button calls UISounds.hover / .click, so the
-- HUD, menu, shop, panels, picker and crate reveal all get them without per-button code; a
-- button can pick its click with the attribute Sfx = "back" | "confirm" | "error" | "none".
-- Ids live in ProgressConfig.UISounds (Roblox-made "Roblox_UI_*" sounds). The sounds sit in
-- SoundService, so SettingsController routes them through the SFX group (sfxVolume, live).
-- Hover: desktop mouse and gamepad selection only (never touch), at most one per HOVER_GAP.
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UISounds = {}

local HOVER_GAP = 0.07
local sounds: { [string]: Sound } = {}
local lastHover = 0
local folder: Folder? = nil
local defs: any = nil

local function config(): any
	if defs == nil then
		local ok, PC = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProgressConfig") :: any)
		end)
		defs = if ok and type(PC) == "table" and type(PC.UISounds) == "table" then PC.UISounds else false
	end
	return defs or nil
end

local function get(kind: string): Sound?
	local s = sounds[kind]
	if s then
		return s
	end
	local cfg = config()
	local d = cfg and cfg[kind]
	if type(d) ~= "table" or type(d.id) ~= "string" or d.id == "" then
		return nil
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RoadsterUISounds"
		f.Parent = SoundService
		folder = f
	end
	local snd = Instance.new("Sound")
	snd.Name = "UI_" .. kind
	snd.SoundId = d.id
	snd.Volume = d.volume or 0.4
	snd.PlaybackSpeed = d.speed or 1
	snd.Parent = folder
	sounds[kind] = snd
	return snd
end

-- Plays a UI sound: "hover" | "click" | "back" | "confirm" | "error" | "reward" | "ring" ...
-- pitch (optional) scales the configured speed (crate reveals rise with rarity); gain (optional) scales its volume (a
-- Sky Park ring passed while its pay is on cooldown: quieter). A row's `start` (s into the file) skips silence at the head
-- of a file (confirm's). In Studio's edit mode (code checks) nothing is made or played in the real SoundService.
local lastPlayed: { [string]: number } = {}
local RunService = game:GetService("RunService")
function UISounds.play(kind: string, pitch: number?, gain: number?)
	if SoundService.Parent == game and not RunService:IsRunning() then
		lastPlayed[kind] = os.clock()
		return
	end
	local s = get(kind)
	if not s then
		return
	end
	local cfg = config()
	local row = cfg and cfg[kind]
	local base = (row and row.speed) or 1
	s.PlaybackSpeed = base * (pitch or 1)
	s.Volume = ((row and row.volume) or 0.4) * (gain or 1)
	s.TimePosition = (row and tonumber(row.start)) or 0
	s:Play()
	lastPlayed[kind] = os.clock()
end

-- Plays it unless it already played in the last `within` s (a quest start after the talk's ACCEPT played it: one sound).
-- true = it played now.
function UISounds.playOnce(kind: string, within: number, pitch: number?): boolean
	local t = lastPlayed[kind]
	if t and os.clock() - t < within then
		return false
	end
	UISounds.play(kind, pitch)
	return true
end

function UISounds.hover(fromSelection: boolean?)
	if not fromSelection and UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		return
	end
	local now = os.clock()
	if now - lastHover < HOVER_GAP then
		return
	end
	lastHover = now
	UISounds.play("hover")
end

-- The click for a button (its Sfx attribute picks the variant).
function UISounds.click(btn: Instance?)
	local kind = btn and btn:GetAttribute("Sfx")
	if kind == "none" then
		return
	end
	UISounds.play(if type(kind) == "string" then kind else "click")
end

-- Preload the ids once the game runs (so the first hover is not silent).
function UISounds:Start()
	local cfg = config()
	if not cfg then
		return
	end
	local list = {}
	for kind in cfg do
		local s = get(kind)
		if s then
			table.insert(list, s)
		end
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end

return UISounds
