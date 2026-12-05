--!strict
-- RaceSchedule (server agent, races local copy 2026-11-06): who may join a race, and the scheduled race every 15 minutes
-- on the server clock (RaceConfig.Schedule; slot k at k * Every + Offset, the same moments on every server).
-- The track of slot k rotates through RaceTracks.all() (sorted by `order`): index (k mod n) + 1, or the next one in the
-- rotation that isn't running a custom race. ReplicatedStorage.RaceState attributes NextAt / NextTrack (nil with 0 tracks).
-- Scheduled races are OPT-IN (2026-11-06, user: "dont make the race automatic ... also make it not skip but Join"):
--   RaceJoin(true) = join the next scheduled race (any time before its count-in; once a slot's count-in has begun, the
--   slot after). Player attribute RaceJoined = that slot's NextAt (server time), nil when not joined. Cleared at
--   count-in, on RaceJoin(false) / RaceSkip (old clients: a leave), when the player stops being free (chase, arrest, car
--   away, lobby, custom race, profile / tutorial, no car and no character, leaving the game) and when the slot passes.
--   A refused join answers "joinNo" { why = a Schedule.busy reason, "lobby" or "tracks" }.
--   T - Warn: "soon" { at, track, joined } to every free player with NEXT RACE NOTIFICATION on, joined or not (and to
--   anyone who becomes free in the window; "soonGone" to anyone who stops being free). The setting only controls this
--   heads-up: anyone may join from the RACES screen with it off.
--   T - CountIn: the joined players still free race, MaxRacers by join order, on the slot's track; SecondMin+ more joined
--   = a second race on the next free track; joined but busy get "soonGone", and so does everyone else who had the
--   heads-up. Left over from a full race (the 9th of 9, the 17th on, or the rest when no second race could start) get
--   "soonGone", the notice RACE FULL (NoticeConfig raceFull) and a join for the next slot in their old place in the join
--   order, so they come first there (2026-11-07, user: "Yes, add that" to "Should a player left out of a full race get a
--   notice and a spot in the next one?"); like any join it goes if they stop being free or press LEAVE. Nobody joined =
--   no race that slot (NextAt moves on as usual).
-- Free = profile loaded, tutorial done (and not TutorialActive), not in a police chase (heat > 0), not being arrested /
-- cuffed, the car not put away by the menu / garage (VehicleService:isAway), a car or a living character, not in a lobby
-- or a race. (ClientMode Menu / Intro / Garage is client-side only.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local RaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Race"):WaitForChild("RaceConfig"))
local Flow = require(ServerScriptService:WaitForChild("Lib"):WaitForChild("RaceFlow"))

local Schedule = {}

-- The NEXT RACE NOTIFICATION setting (key `races`; off = no "soon" heads-up; joining from RACES still works).
function Schedule.racesOn(ctx: any, p: Player): boolean
	local DS = ctx.svc("DataService")
	local profile = DS and DS:get(p)
	return type(profile) == "table" and type(profile.settings) == "table" and profile.settings.races ~= false
end

-- The RACE INVITES setting (key `raceInvites`; off = no invites reach this player, INVITE ALL skips them too).
function Schedule.invitesOn(ctx: any, p: Player): boolean
	local DS = ctx.svc("DataService")
	local profile = DS and DS:get(p)
	return type(profile) == "table" and type(profile.settings) == "table" and profile.settings.raceInvites ~= false
end

-- A loaded profile with RACE INVITES switched off (a profile not loaded yet is neither on nor off: no attribute either way).
function Schedule.invitesOff(ctx: any, p: Player): boolean
	local DS = ctx.svc("DataService")
	local profile = DS and DS:get(p)
	return type(profile) == "table" and type(profile.settings) == "table" and profile.settings.raceInvites == false
end

-- Why this player can't be taken into a race or invited right now (nil = free). Lobbies are not checked here.
function Schedule.busy(ctx: any, p: Player): string?
	if not p.Parent then
		return "gone"
	end
	if ctx.raceOf[p] then
		return "racing"
	end
	local DS = ctx.svc("DataService")
	local profile = DS and DS:get(p)
	if type(profile) ~= "table" then
		return "profile"
	end
	if profile.tutorialDone ~= true or p:GetAttribute("TutorialActive") == true then
		return "tutorial"
	end
	-- (2026-11-14, user: "race popped up during animation no races should pop up") nobody is free from 35 s before an Admin Abuse film to
	-- 15 s after it (the heads-up comes 30 s before a race; the client drops a card too: UI/RaceAlerts)
	local okFilm, inFilm = pcall(function(): boolean
		local AA = game:GetService("ReplicatedStorage").Shared.AdminAbuse
		local State = require(AA.State)
		local start = State.get("CineStart")
		if type(start) ~= "number" then
			return false
		end
		local AConfig = require(AA.Config)
		local name = State.get("CineFilm")
		local film = require(AA.CineFilms).get(if type(name) == "string" and name ~= "" then name else nil)
		local now = workspace:GetServerTimeNow()
		return now >= start - 35 and now <= start + AConfig.cineSeconds(film) + 15
	end)
	if okFilm and inFilm then
		return "film"
	end
	local Chase = ctx.svc("ChaseService")
	if Chase and ((Chase.isChased and Chase:isChased(p)) or (Chase.heatOf and (Chase:heatOf(p) or 0) > 0)) then
		return "chase"
	end
	if (tonumber(p:GetAttribute("Heat")) or 0) > 0 then
		return "chase"
	end
	-- a quest under way (the heist's MissionService sets MissionId while one runs; added with the port into the main game,
	-- 2026-11-06): its falls, FLY floor and endless jets must never run inside a race, so finish or quit it first
	if p:GetAttribute("MissionId") ~= nil then
		return "quest"
	end
	local AS = ctx.svc("ArrestService")
	if (AS and AS.isArresting and AS:isArresting(p)) or p:GetAttribute("Cuffed") ~= nil or p:GetAttribute("Arrest") ~= nil then
		return "arrest"
	end
	local VS = ctx.svc("VehicleService")
	if VS and VS.isAway and VS:isAway(p) then
		return "away"
	end
	local CS = ctx.svc("CharacterService")
	local car = VS and VS:getCar(p)
	if not car and not (CS and CS:root(p)) then
		return "nobody"
	end
	return nil
end

-- Free to be told about / join / be taken into a scheduled race (a lobby counts as busy here).
function Schedule.free(ctx: any, p: Player): boolean
	return not ctx.lobbyOf[p] and Schedule.busy(ctx, p) == nil
end

-- Free and NEXT RACE NOTIFICATION on: gets the "soon" heads-up.
function Schedule.eligible(ctx: any, p: Player): boolean
	return Schedule.free(ctx, p) and Schedule.racesOn(ctx, p)
end

-- The first track from rotation index i on (wrapping) that isn't running and isn't in `skip`.
local function freeFrom(ctx: any, tracks: { any }, i: number, skip: { [string]: boolean }?): any?
	local n = #tracks
	for d = 0, n - 1 do
		local t = tracks[((i - 1 + d) % n) + 1]
		if t and not ctx.busyTracks[t.id] and not (skip and skip[t.id]) then
			return t
		end
	end
	return nil
end
Schedule.freeFrom = freeFrom

local function shuffled(list: { Player }): { Player }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = math.random(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- The slot a join made now is for: the next one, or the one after once the next one's count-in has begun.
local function joinSlot(ctx: any, now: number): (number, number)
	local k, T = RaceConfig.nextSlot(now)
	if ctx.slotDone == k or now >= T - RaceConfig.Schedule.CountIn then
		k += 1
		T = RaceConfig.slotAt(k)
	end
	return k, T
end
Schedule.joinSlot = joinSlot

local function unjoin(ctx: any, p: Player)
	ctx.joins[p] = nil
	if p.Parent then
		ctx.attr(p, "RaceJoined", nil)
	end
end
Schedule.unjoin = unjoin

local joinSeq = 0

-- RaceJoin(true / false). Joining needs a track and a free player. Joining again for the same slot keeps the player's
-- place in the join order.
function Schedule.join(ctx: any, p: Player, on: boolean)
	if not on then
		unjoin(ctx, p)
		return
	end
	local why: string? = nil
	if #ctx.tracks() == 0 then
		why = "tracks"
	elseif ctx.lobbyOf[p] then
		why = "lobby"
	else
		why = Schedule.busy(ctx, p)
	end
	if why then
		unjoin(ctx, p)
		ctx.fire(p, "joinNo", { why = why })
		return
	end
	local k, T = joinSlot(ctx, ctx.now())
	local j = ctx.joins[p]
	if not (j and j.k == k) then
		joinSeq += 1
		ctx.joins[p] = { k = k, at = T, n = joinSeq }
	end
	ctx.attr(p, "RaceJoined", T)
end

-- RaceSkip from an old client = a leave (there is no per-slot skip state any more).
function Schedule.skip(ctx: any, p: Player)
	unjoin(ctx, p)
end

-- Every tick: drop joins whose slot has passed (k = the next slot now) and joins of players no longer free.
local function sweepJoins(ctx: any, k: number)
	for p, j in ctx.joins do
		if not p.Parent then
			ctx.joins[p] = nil
		elseif j.k < k or not Schedule.free(ctx, p) then
			unjoin(ctx, p)
		end
	end
end

function Schedule.tick(ctx: any, now: number)
	local folder = ctx.stateFolder
	local tracks = ctx.tracks()
	if #tracks == 0 then
		ctx.attr(folder, "NextAt", nil)
		ctx.attr(folder, "NextTrack", nil)
		for p in ctx.joins do
			unjoin(ctx, p)
		end
		return
	end
	local k, T = RaceConfig.nextSlot(now)
	sweepJoins(ctx, k)
	local i = RaceConfig.rotation(k, #tracks)
	local track = freeFrom(ctx, tracks, i, nil)
	ctx.attr(folder, "NextAt", T)
	ctx.attr(folder, "NextTrack", track and track.id)
	if ctx.slotDone == k or not track then
		return
	end
	local S = RaceConfig.Schedule
	if now < T - S.Warn then
		return
	end
	for _, p in Players:GetPlayers() do
		if Schedule.eligible(ctx, p) then
			if ctx.soonSent[p] ~= k then
				ctx.soonSent[p] = k
				local j = ctx.joins[p]
				ctx.fire(p, "soon", { at = T, track = track.id, joined = j ~= nil and j.k == k })
			end
		elseif ctx.soonSent[p] == k then
			ctx.soonSent[p] = nil
			ctx.fire(p, "soonGone", {})
		end
	end
	if now < T - S.CountIn then
		return
	end
	ctx.slotDone = k
	-- this slot's join list in join order; every join is cleared now, the busy ones get soonGone
	local order: { any } = {}
	for p, j in ctx.joins do
		if j.k == k then
			table.insert(order, { p = p, n = j.n })
		end
	end
	table.sort(order, function(a, b)
		return a.n < b.n
	end)
	local pool: { Player } = {}
	local placeOf: { [Player]: number } = {} -- each one's place in the join order (kept when carried to the next slot)
	local told: { [Player]: boolean } = {}
	local function gone(p: Player)
		if not told[p] then
			told[p] = true
			ctx.soonSent[p] = nil
			ctx.fire(p, "soonGone", {})
		end
	end
	for _, e in order do
		unjoin(ctx, e.p)
		if Schedule.free(ctx, e.p) then
			table.insert(pool, e.p)
			placeOf[e.p] = e.n
		else
			gone(e.p)
		end
	end
	local taken: { [Player]: boolean } = {}
	local function race(t: any, from: number): (number, any?)
		local list = {}
		for j = from, math.min(#pool, from + RaceConfig.MaxRacers - 1) do
			table.insert(list, pool[j])
		end
		local r = Flow.start(ctx, { kind = "Scheduled", trackId = t.id, players = list, T = T })
		if r then
			for _, x in r.list do
				taken[x.player] = true
			end
		end
		return #list, r
	end
	local used = 0
	local first: any? = nil
	if #pool > 0 then
		used, first = race(track, 1)
	end
	local left = #pool - used
	if left >= S.SecondMin then
		local second = freeFrom(ctx, tracks, i + 1, { [track.id] = true })
		if second then
			race(second, used + 1)
		end
	end
	-- left over from the full first race and in no second race: RACE FULL, and joined to the next slot in their old place
	-- in the join order (ahead of everyone who joins it later). Not when the first race didn't start (nothing was full).
	if first then
		local k2 = k + 1
		local T2 = RaceConfig.slotAt(k2)
		for j = used + 1, #pool do
			local p = pool[j]
			if not taken[p] and p.Parent then
				gone(p) -- this slot's heads-up goes; the next slot's comes with JOINED
				ctx.joins[p] = { k = k2, at = T2, n = placeOf[p] }
				ctx.attr(p, "RaceJoined", T2)
				if ctx.notice then
					pcall(ctx.notice, p, "raceFull")
				end
			end
		end
	end
	for _, p in pool do
		if not taken[p] then
			gone(p)
		end
	end
	for _, p in Players:GetPlayers() do
		if ctx.soonSent[p] == k then
			if taken[p] then
				ctx.soonSent[p] = nil
			else
				gone(p)
			end
		end
	end
end

return Schedule
