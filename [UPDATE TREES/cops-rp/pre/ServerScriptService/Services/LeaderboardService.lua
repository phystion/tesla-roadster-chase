--!strict
-- LeaderboardService: the scores behind Roblox's own player list (2026-10-28, user: "for that top right
-- leaderboard make it Here, Friends , and Global sections. Remove Cash ... Add Rank to left", then "its
-- not a manually constructed leaderboard its the classic roblox api leaderboard. They just changed it so
-- you can add the things i asked for", then "make it chase whatever was text leaderboard initially, just
-- no cash", then, with a picture of Roblox's leaderboard (Rank | People | Level | Drift points): "leaderboard
-- like this but with Best Chase and theres no level"; MPH and Longest Chase were the stat for a few hours).
-- Roblox's leaderboard (top right; MenuController keeps it off on phones and during the tutorial) reads
-- Rank | People | Best Chase, its Rank column (#1, #2 ...) its own, and has three tabs:
--   HERE     this server, from leaderstats (DataService): "Best Chase" (IsPrimary, the most earned in one
--            chase, profile.bestChase). Until the board below is Active (and in Studio) Roblox shows its
--            plain list instead: People | Best Chase, best first, no rank numbers. (A Rank stat kept here,
--            13:10Z-~14:10Z, could only sit right of Best Chase: the plain list sorts by its leftmost stat.)
--   FRIENDS  and GLOBAL: Roblox reads them from the ordered data store registered for the experience
--            in Creator Hub (the game's Leaderboard page > Create: DataService's BOARD_NAME
--            "RoadsterBestChase_v1", scope "global"; keys are UserIds, values the dollars) once Active.
-- This service writes that store: your best chase (player attribute BestChase) goes on it when your
-- profile loads (every player gets a score, so the FRIENDS / GLOBAL tabs aren't empty), WRITE_DELAY s
-- after it changes (a new record when a chase ends) and when you leave.
-- DataService:boardSet refuses a profile that did not load from the store, so a temporary session never
-- overwrites a real score, and Studio never writes the live store (a TEST or in-memory board).
-- Studio: LeaderboardService:state() = { written = { [name] = dollars } }.
local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)

local LeaderboardService = {}

local ATTRIBUTE = "BestChase"
local WRITE_DELAY = 15

local written: { [Player]: number } = {}
local writeAt: { [Player]: number } = {}

local function scoreOf(player: Player): number?
	local v = player:GetAttribute(ATTRIBUTE)
	return if type(v) == "number" then v else nil
end

local function write(player: Player)
	writeAt[player] = nil
	local v = scoreOf(player)
	if not v or written[player] == v then
		return
	end
	if DataService:boardSet(player, v) then
		written[player] = v
	end
end

function LeaderboardService:state(): any
	local wrote = {}
	for p, v in written do
		wrote[p.Name] = v
	end
	return { written = wrote }
end

function LeaderboardService:Start()
	local function ready(player: Player)
		if player.Parent ~= Players then
			return
		end
		task.spawn(write, player)
		player:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
			if not writeAt[player] then
				writeAt[player] = os.clock() + WRITE_DELAY
			end
		end)
	end
	DataService:OnProfileReady(ready)
	for _, player in Players:GetPlayers() do
		if DataService:get(player) then
			task.spawn(ready, player)
		end
	end
	-- a change still waiting is written as the player leaves (before the profile's release save)
	DataService:beforeRelease(function(player: Player)
		local v = scoreOf(player)
		if v and written[player] ~= v then
			task.spawn(write, player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		task.delay(30, function()
			written[player], writeAt[player] = nil, nil
		end)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for player, t in writeAt do
				if now >= t then
					task.spawn(write, player)
				end
			end
		end
	end)
end

return LeaderboardService
