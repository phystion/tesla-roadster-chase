--!strict
-- CashBoostService: timed cash boosts (2026-11-07, the codes agent; user: reward code ROADSTERADMIN1 "5 Minutes of x2 Cash").
--   Saved: profile.cashBoost = { mult = 2, left = seconds } (nil = none; DataService FIELD_OWNERS cashBoost = this service).
--   PLAY time: the clock runs only while the player is on a server (the menu and the garage count, a closed game doesn't). Leaving
--   keeps what is left (DataService:beforeRelease), so a rejoin, or another server, carries on where it stopped. While it runs the
--   profile's `left` is rewritten every second, so an autosave holds it too (a server crash gives back at most the minute since).
--   While it runs: player attributes CashBoostMulti (its x) and CashBoostUntil (workspace:GetServerTimeNow() when it ends);
--   Shared/CashBoost multiplies the cash earned in play by it (with the passes and Admin Abuse's) and UI/CashChips shows it.
--   One boost at a time: a second one while one runs adds its time on, at the bigger of the two x.
--   Givers: CodeService (reward codes) and ShopService (the Robux product Boost_2x30, 2026-11-21; it checks CashBoost.fits first).
-- API: CashBoostService:give(player, mult, seconds) -> boolean   (false: no profile yet, or numbers out of range)
--      CashBoostService:left(player) -> (mult, seconds)          (1, 0 when none runs)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CashBoost = require(Shared:WaitForChild("CashBoost"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local CashBoostService = {}

local MAX_SECONDS = CashBoost.MaxSeconds or 24 * 3600 -- a saved boost never holds more than a day of play (Shared/CashBoost)

type Live = { mult: number, untilT: number }
local live: { [Player]: Live } = {}

-- (mult, whole seconds) when they make a boost, else nil
local function valid(mult: any, seconds: any): (number?, number?)
	if type(mult) ~= "number" or type(seconds) ~= "number" or mult ~= mult or seconds ~= seconds then
		return nil, nil
	end
	if not (mult > 1) or not (seconds >= 1) then
		return nil, nil
	end
	return math.min(mult, CashBoost.MaxPart), math.min(math.floor(seconds), MAX_SECONDS)
end

local function publish(player: Player, l: Live?)
	local m = if l then l.mult else nil
	local u = if l then l.untilT else nil
	if player:GetAttribute("CashBoostMulti") ~= m then
		player:SetAttribute("CashBoostMulti", m)
	end
	if player:GetAttribute("CashBoostUntil") ~= u then
		player:SetAttribute("CashBoostUntil", u)
	end
end

-- What is left of a running boost into the profile (every second, and as the player leaves); it ends once none is left.
local function keep(player: Player, now: number)
	local l = live[player]
	if not l then
		return
	end
	local profile = DataService:get(player)
	local left = l.untilT - now
	if left <= 0 then
		live[player] = nil
		if profile then
			profile.cashBoost = nil
		end
		publish(player, nil)
		return
	end
	if profile then
		profile.cashBoost = { mult = l.mult, left = math.ceil(left) }
	end
end

-- The profile's saved boost starts counting (its profile loaded on this server).
local function start(player: Player, profile: any)
	local b = if type(profile) == "table" then profile.cashBoost else nil
	local mult, left = valid(type(b) == "table" and b.mult, type(b) == "table" and b.left)
	if not mult or not left then
		if type(profile) == "table" then
			profile.cashBoost = nil
		end
		live[player] = nil
		publish(player, nil)
		return
	end
	local l = { mult = mult, untilT = CashBoost.now() + left }
	live[player] = l
	publish(player, l)
end

function CashBoostService:give(player: Player, mult: number, seconds: number): boolean
	local profile = DataService:get(player)
	local m, s = valid(mult, seconds)
	if not profile or not m or not s then
		return false
	end
	local now = CashBoost.now()
	local was = live[player]
	local left = if was then math.max(0, was.untilT - now) else 0
	local l = { mult = math.max(m, if was then was.mult else 1), untilT = now + math.min(MAX_SECONDS, left + s) }
	live[player] = l
	profile.cashBoost = { mult = l.mult, left = math.ceil(l.untilT - now) }
	publish(player, l)
	return true
end

function CashBoostService:left(player: Player): (number, number)
	return CashBoost.timed(player)
end

function CashBoostService:Init()
	DataService:addSanitizer(function(profile, raw)
		local b = raw.cashBoost
		local mult, left = valid(type(b) == "table" and b.mult, type(b) == "table" and b.left)
		profile.cashBoost = if mult and left then { mult = mult, left = left } else nil
	end, "CashBoostService")
	-- leaving: what is left goes into the release save
	DataService:beforeRelease(function(player: Player)
		keep(player, CashBoost.now())
		live[player] = nil
	end)
end

function CashBoostService:Start()
	DataService:OnProfileReady(function(player: Player, profile: any)
		start(player, profile)
	end)
	for _, p in Players:GetPlayers() do
		local profile = DataService:get(p)
		if profile and not live[p] then
			start(p, profile)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local now = CashBoost.now()
			for p in live do
				if p.Parent ~= Players then
					live[p] = nil -- (gone: its release hook already kept what was left)
				else
					keep(p, now)
				end
			end
		end
	end)
end

return CashBoostService
