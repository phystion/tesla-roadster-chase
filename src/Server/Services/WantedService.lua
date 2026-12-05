--!strict
--[[
	WantedService: hit-and-run (2026-11-20, user: "Make it so that if you hit an npc or npc cars. After 1+ hits a normal police chase
	starts. More cars hit the higher the star rating, but it can only go up tho the players max difficulty they have unlocked").
	Every number is in ChaseConfig.Wanted.

	Since 2026-11-21 a traffic car counts only when it is hit and flipped (user: "for the hitting cars to start police, lets make it how
	many cars you hit and flip"): TrafficController reports only its throws (Traffic.Hits.Fly+), not the medium-speed jolt.
	A player's client reports its own car's hits (remote NpcHit "ped" | "car", id, server time): PedController a pedestrian it threw,
	TrafficController a traffic car it hit and flipped (not one that ran into it). The server checks them lightly (a report only ever
	works against its sender): driving their own car, the time within Late s of now, a traffic car's timetable pose within
	Reach + ReachPerSpeed x their speed of their car then (as TrafficService's BUMP), a pedestrian's id one Shared/Peds knows
	(Peds.groupOf: PEDS EVERYWHERE 2026-11-24, every city's people), the same one not within Again s. Nothing counts in the
	tutorial, a race (lobby included), a chase quest or Admin Abuse's run / event (ChaseService.override gives them a table),
	cuffed or being arrested.
	Each hit that counts: hits + 1; the target = the highest mode in ChaseConfig.Difficulties order that the count reaches
	(Wanted.Hits) and that is not locked for the profile (ChaseConfig.locked). In a chase: ChaseService:escalate (it refuses a mode
	with no more stars and every chase but a plain one). With no chase: a target above the pick becomes the pick (ChaseService:setMode,
	the POLICE picker's path: the chase starts by itself). The count drops to 0 when a chase of theirs ends (Heat back to 0); with
	no chase each hit stops counting Forget s after it (since 2026-11-21; until then the whole count dropped Forget s after the LAST
	hit, so hits a little under a minute apart chained up without end).

	API: WantedService:hits(player) -> number. Player attribute WantedHits (nil at 0; tests, any later HUD).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Peds = require(Shared:WaitForChild("Peds")) -- PEDS EVERYWHERE 2026-11-24: which ped ids exist (every city's people)
local Traffic = require(Shared:WaitForChild("Traffic"))

local W = ChaseConfig.Wanted
local WantedService = {}

-- seen: "ped12" / "car40" -> os.clock() it last counted; epoch: + 1 at every clear, so the expiries of hits counted before it do nothing
type Record = { hits: number, epoch: number, seen: { [string]: number } }
local records: { [Player]: Record } = {}

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function setHits(player: Player, rec: Record, n: number)
	rec.hits = n
	player:SetAttribute("WantedHits", if n > 0 then n else nil)
end

local function clear(player: Player)
	local rec = records[player]
	if rec then
		rec.epoch += 1
		if rec.hits > 0 then
			setHits(player, rec, 0)
		end
	end
end

-- Forget s after a hit: with no chase running it stops counting (each hit on its own: only hits within Forget s of each other add up
-- to a chase); a hit still counted when the chase starts stays until that chase ends (clear).
local function expire(player: Player, epoch: number)
	local rec = records[player]
	local CS = svc("ChaseService")
	if rec and rec.epoch == epoch and rec.hits > 0 and not (CS and CS:difficultyOf(player)) then
		setHits(player, rec, rec.hits - 1)
	end
end

-- The profile when hits may count for this player now, else nil.
local function countsFor(player: Player, CS: any): any
	if player:GetAttribute("TutorialActive") == true or player:GetAttribute("RaceState") ~= nil or player:GetAttribute("Cuffed") ~= nil then
		return nil
	end
	local DS = svc("DataService")
	local profile = DS and DS:get(player)
	if type(profile) ~= "table" or profile.tutorialDone ~= true then
		return nil
	end
	if CS.override and CS.override(player) then
		return nil
	end
	local AS = svc("ArrestService")
	if AS and AS:isArresting(player) then
		return nil
	end
	return profile
end

local function onHit(player: Player, kind: string, id: number, t: number)
	if not W.Enabled or (kind ~= "ped" and kind ~= "car") or id ~= math.floor(id) or not (math.abs(workspace:GetServerTimeNow() - t) <= W.Late) then
		return
	end
	local CS = svc("ChaseService")
	local CharS = svc("CharacterService")
	local car = CS and CS:carOf(player)
	local body = car and car.PrimaryPart
	if not body or not (CharS and CharS:isDriving(player)) then
		return
	end
	if kind == "ped" then
		-- PEDS EVERYWHERE 2026-11-24: Downtown / Uptown's 1 .. Count, or a city's (PedWalks row id x 1000 + i)
		if not Peds.groupOf(id) then
			return
		end
	else
		local TS = svc("TrafficService")
		local plan = TS and TS:plan()
		local tcar = plan and plan.cars[id]
		if not tcar or (Traffic.state(tcar, t).Position - body.Position).Magnitude > W.Reach + body.AssemblyLinearVelocity.Magnitude * W.ReachPerSpeed then
			return
		end
	end
	local profile = countsFor(player, CS)
	if not profile then
		return
	end
	local rec = records[player]
	if not rec then
		rec = { hits = 0, epoch = 0, seen = {} }
		records[player] = rec
	end
	local key = kind .. id
	local now = os.clock()
	if now - (rec.seen[key] or -math.huge) < W.Again then
		return
	end
	rec.seen[key] = now
	setHits(player, rec, rec.hits + 1)
	task.delay(W.Forget, expire, player, rec.epoch)
	local target: string? = nil
	for _, name in ChaseConfig.Difficulties do
		local need = W.Hits[name]
		if need and rec.hits >= need and not ChaseConfig.locked(ChaseConfig.Difficulty[name], profile.levels, profile.owned) then
			target = name
		end
	end
	if not target then
		return
	end
	if CS:difficultyOf(player) then
		CS:escalate(player, target)
	elseif ChaseConfig.Difficulty[target].Stars > ChaseConfig.Difficulty[CS:modeOf(player)].Stars then
		CS:setMode(player, target)
	end
end

function WantedService:hits(player: Player): number
	local rec = records[player]
	return if rec then rec.hits else 0
end

function WantedService:Init()
	Net.on("NpcHit", onHit)
	local function watch(player: Player)
		player:GetAttributeChangedSignal("Heat"):Connect(function()
			if (tonumber(player:GetAttribute("Heat")) or 0) <= 0 then
				clear(player) -- a chase of theirs ended
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		records[p] = nil
	end)
end

return WantedService
