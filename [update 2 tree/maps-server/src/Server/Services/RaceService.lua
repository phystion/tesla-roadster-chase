--!strict
--[[
	RaceService (server agent, races local copy 2026-11-06): races. User: "for Races -> add a way for races to occur every
	15 minutes, races can also be custom races with friends or inviting random people in the lobby. Players can turn this
	off in settings. Racing -> make 15 Different races -> players when races starts gets a Race in: 3, etc timer with sfx.
	It takes them to the game. And the player either can be in sky. or ground."
	Contract: [UPDATE TREES\races\SPEC.md (2 = design, 4 = data / remotes / messages / attributes / timing). Numbers and
	the reward maths: Shared/Race/RaceConfig. Tracks: Shared/Race/RaceTracks + TrackKit (the sky agent's); with none
	there, nothing is scheduled and RaceState.NextAt stays nil.
	The work is split into ServerScriptService/Lib:
	  RaceSchedule  the scheduled race every 15 minutes (opt-in: RaceJoin), who is free, the overflow race
	  RaceLobby     custom lobbies and invites
	  RaceFlow      one race: count, grid, GO, referee loop, finish, results, return; respawns; leaving
	  RaceReferee   the rules as maths (checkpoint crossing, laps, positions, respawn points)
	  RaceRig       what a race does to one racer and puts back (police, ghosting, placing, going home)
	  RaceBoard     the best time on each map (OrderedDataStore "RoadsterRaceBest_v1", scope = track id; never rename),
	                personal bests in profile.raceBest, the cached top lists behind the RaceBoard function
	Hooks other services call (lazy, pcall'd there):
	  RaceService:isRacing(player) -> boolean           Count / Grid / Racing / Finished (CharacterService: no exit,
	                                                      no call / despawn car, no riding along)
	  RaceService:onCarEvent(player, why) -> boolean     VehicleService: "reset" (RESET CAR), "road" (TELEPORT TO ROAD),
	                                                      "bounds" / "fall" / "water" / "destroyed" (its sanity loop);
	                                                      true = handled (back to the last checkpoint, or nothing: a sky
	                                                      track over the world's bounds)
	  RaceService:onCharacter(player) -> boolean         CharacterService: a racer's new character goes into the car at
	                                                      the last checkpoint instead of beside the car
	Studio only (never a remote): RaceService.debugStart(trackId, players?) and ServerStorage.RaceDebug (BindableFunction,
	made in Studio only) for the command bar during a play test:
	  game.ServerStorage.RaceDebug:Invoke("start", "SkyLoop")        a race on that track now, every player
	  game.ServerStorage.RaceDebug:Invoke("soon")                     the next scheduled race in 35 s
	  game.ServerStorage.RaceDebug:Invoke("state")                    a text dump of lobbies and races
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local RaceFolder = Shared:WaitForChild("Race")
local RaceConfig = require(RaceFolder:WaitForChild("RaceConfig"))
local Lib = ServerScriptService:WaitForChild("Lib")
local Flow = require(Lib:WaitForChild("RaceFlow"))
local Schedule = require(Lib:WaitForChild("RaceSchedule"))
local Lobby = require(Lib:WaitForChild("RaceLobby"))
local Board = require(Lib:WaitForChild("RaceBoard"))
local Notices = require(Lib:WaitForChild("Notices"))

local RaceService = {}

local services: { [string]: any } = {}
local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

-- RaceTracks / TrackKit (sky agent), loaded when they exist; retried every few seconds until then.
local tracksList: { any }? = nil
local tracksById: { [string]: any } = {}
local kit: any = nil
local nextTry = 0
local function load()
	if tracksList and kit then
		return
	end
	local now = os.clock()
	if now < nextTry then
		return
	end
	nextTry = now + 5
	local rt = RaceFolder:FindFirstChild("RaceTracks")
	local tk = RaceFolder:FindFirstChild("TrackKit")
	if rt and not tracksList then
		local ok, mod = pcall(require, rt)
		if ok and type(mod) == "table" and type(mod.all) == "function" then
			local okA, all = pcall(mod.all)
			if okA and type(all) == "table" and #all > 0 then
				tracksList = all
				for _, t in all do
					if type(t) == "table" and type(t.id) == "string" then
						tracksById[t.id] = t
					end
				end
			end
		end
	end
	if tk and not kit then
		local ok, mod = pcall(require, tk)
		if ok and type(mod) == "table" and type(mod.resolve) == "function" and type(mod.build) == "function" then
			kit = mod
		end
	end
end

local ctx: any = {
	lobbies = {}, -- [lobbyId] = lobby
	lobbyOf = {}, -- [Player] = lobby
	invites = {}, -- [Player] = { [lobbyId] = expires }
	races = {}, -- [raceId] = race
	raceOf = {}, -- [Player] = race
	busyTracks = {}, -- [trackId] = race
	joins = {}, -- [Player] = { k = slot, at = its NextAt, n = join order } (RaceJoin; Lib/RaceSchedule)
	soonSent = {}, -- [Player] = slot k whose "soon" they have
	slotDone = nil :: number?,
}
ctx.svc = svc
ctx.now = function(): number
	return workspace:GetServerTimeNow()
end
ctx.fire = function(p: Player, kind: string, data: any)
	if p.Parent then
		Net.fire(p, "Race", kind, data)
	end
end
-- a refusal's reason to the player who pressed (Lib/Notices -> UI/Notice: RaceLobby's create / invite / reply / start)
ctx.notice = function(p: Player, key: string, n: number?)
	Notices.tell(p, key, n)
end
ctx.attr = function(inst: Instance, k: string, v: any)
	if inst:GetAttribute(k) ~= v then
		inst:SetAttribute(k, v)
	end
end
ctx.tracks = function(): { any }
	load()
	return tracksList or {}
end
ctx.track = function(id: string): any
	load()
	return tracksById[id]
end
ctx.kit = function(): any
	load()
	return kit
end
ctx.folder = function(): Instance
	local f = workspace:FindFirstChild("Races")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Races"
		f.Parent = workspace
	end
	return f :: Instance
end

-- Hooks ------------------------------------------------------------------------------------------------------------

function RaceService:isRacing(player: Player): boolean
	return ctx.raceOf[player] ~= nil
end

-- The race a player is in (read-only use), or nil.
function RaceService:raceOf(player: Player): any
	return ctx.raceOf[player]
end

function RaceService:onCarEvent(player: Player, why: string): boolean
	local ok, handled = pcall(Flow.carEvent, ctx, player, why)
	return ok and handled == true
end

function RaceService:onCharacter(player: Player): boolean
	local race = ctx.raceOf[player]
	local r = race and race.racers[player]
	if not r or race.state == "Count" then
		return false
	end
	task.spawn(function()
		local char = player.Character
		local root = char and char:WaitForChild("HumanoidRootPart", 10)
		if not root or ctx.raceOf[player] ~= race then
			return
		end
		if race.state == "Grid" then
			local VS, CS = svc("VehicleService"), svc("CharacterService")
			local car = VS and VS:getCar(player)
			if car and CS then
				pcall(CS.seat, CS, player, car, "DriverSeat")
			end
		else
			Flow.respawn(ctx, race, r, "death")
		end
	end)
	return true
end

-- Studio only: a race on trackId now for these players (Player objects or names; nil = everyone in the server).
function RaceService.debugStart(trackId: string, players: { any }?): (boolean, string)
	if not RunService:IsStudio() then
		return false, "Studio only"
	end
	if not ctx.track(trackId) then
		return false, "no track " .. tostring(trackId) .. " (or no TrackKit)"
	end
	local list = {}
	for _, p in Players:GetPlayers() do
		local want = players == nil
		for _, x in players or {} do
			if x == p or x == p.Name then
				want = true
			end
		end
		if want and not ctx.raceOf[p] then
			if ctx.lobbyOf[p] then
				Lobby.leave(ctx, p)
			end
			table.insert(list, p)
		end
	end
	local race = Flow.start(ctx, { kind = "Debug", trackId = trackId, players = list, T = ctx.now() + RaceConfig.Schedule.CountIn })
	return race ~= nil, if race then race.id .. " with " .. race.count .. " racer(s)" else "nobody could be taken (or the track is running)"
end

local function dump(): string
	local out = {}
	for id, l in ctx.lobbies do
		table.insert(out, ("lobby %s host %s track %s members %d"):format(id, l.host.Name, l.trackId, #l.members))
	end
	for id, r in ctx.races do
		table.insert(out, ("race %s %s %s state %s racers %d"):format(id, r.kind, r.trackId, r.state, r.count))
	end
	return if #out > 0 then table.concat(out, "\n") else "no lobbies, no races"
end

-- Lifecycle --------------------------------------------------------------------------------------------------------

function RaceService:Init()
	Net.on("RaceCreate", function(p, trackId)
		Lobby.create(ctx, p, trackId)
	end)
	Net.on("RaceInvite", function(p, userId)
		Lobby.invite(ctx, p, userId)
	end)
	Net.on("RaceReply", function(p, lobbyId, accept)
		Lobby.reply(ctx, p, lobbyId, accept == true)
	end)
	Net.on("RaceStart", function(p)
		Lobby.start(ctx, p)
	end)
	Net.on("RaceLeave", function(p)
		if ctx.raceOf[p] then
			Flow.leave(ctx, p, false)
		else
			Lobby.leave(ctx, p)
		end
	end)
	Net.on("RaceJoin", function(p, on)
		Schedule.join(ctx, p, on == true)
	end)
	Net.on("RaceSkip", function(p) -- old clients' SKIP = leave the join list
		Schedule.skip(ctx, p)
	end)
	Net.on("RaceRespawn", function(p)
		local race = ctx.raceOf[p]
		local r = race and race.racers[p]
		if r and (race.state == "Racing" or race.state == "Results") then
			Flow.respawn(ctx, race, r, "ask")
		end
	end)
	-- the map best-time lists (Lib/RaceBoard): one map's list, or "*" = every map's record
	Net.handle("RaceBoard", function(p: Player, trackId: string): any
		if trackId == "*" then
			local ids = {}
			for _, t in ctx.tracks() do
				table.insert(ids, t.id)
			end
			return Board.summary(ids)
		end
		if not ctx.track(trackId) then
			return { ok = false, why = "track" }
		end
		local DS = svc("DataService")
		local profile = DS and DS:get(p)
		local mine = if type(profile) == "table" and type(profile.raceBest) == "table" then Board.validMs(profile.raceBest[trackId]) else nil
		return Board.query(trackId, p, mine, 3)
	end)
	-- the custom-race repeat count (RaceConfig.Pay.Decay) is saved: rejoining doesn't reset it; profile.raceBest = the
	-- player's best time per map in ms (Board.sanitize: string keys <= 40 chars, MinMs .. MaxMs, at most MaxProfile maps;
	-- always set, an empty table too, so DataService never copies an unchecked raw value back)
	local DS = svc("DataService")
	if DS and DS.addSanitizer then
		DS:addSanitizer(function(profile: any, raw: any)
			local f = raw.raceFarm
			if type(f) == "table" and type(f.n) == "number" and type(f.t) == "number" and f.n == f.n and f.t == f.t then
				profile.raceFarm = { n = math.clamp(f.n, 0, 1000), t = f.t }
			end
			profile.raceBest = Board.sanitize(raw.raceBest)
		end, "RaceService")
	end
	Players.PlayerRemoving:Connect(function(p)
		pcall(Flow.leave, ctx, p, true)
		pcall(Lobby.remove, ctx, p)
		ctx.joins[p] = nil
		ctx.soonSent[p] = nil
	end)
end

function RaceService:Start()
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).off("races") then
		return -- ([MAPS] Testing Server: Shared/MapsServer.Off)
	end
	local folder = ReplicatedStorage:FindFirstChild("RaceState")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "RaceState"
		folder.Parent = ReplicatedStorage
	end
	ctx.stateFolder = folder
	ctx.folder()
	-- best-time store (Lib/RaceBoard header): live = the ordered store; Studio = DataService's TestStore (published place)
	-- or the memory board seeded from this module's MockRaceBoard attribute
	local dsModule = script.Parent:FindFirstChild("DataService")
	Board.init({ seed = script:GetAttribute("MockRaceBoard"), testStore = dsModule and dsModule:GetAttribute("TestStore") })
	if RunService:IsStudio() then
		local ServerStorage = game:GetService("ServerStorage")
		local old = ServerStorage:FindFirstChild("RaceDebug")
		if old then
			old:Destroy()
		end
		local bf = Instance.new("BindableFunction")
		bf.Name = "RaceDebug"
		bf.OnInvoke = function(cmd: string, a: any, b: any): any
			if cmd == "start" then
				return RaceService.debugStart(a, b)
			elseif cmd == "soon" then
				local S = RaceConfig.Schedule
				S.Offset = (ctx.now() + 35) % S.Every
				ctx.slotDone = nil
				-- slots are renumbered by the new Offset: move existing joins to the new next slot
				local k, T = Schedule.joinSlot(ctx, ctx.now())
				for p, j in ctx.joins do
					j.k, j.at = k, T
					ctx.attr(p, "RaceJoined", T)
				end
				return "next scheduled race at " .. RaceConfig.slotAt(RaceConfig.nextSlot(ctx.now()))
			elseif cmd == "join" then
				-- every player (or the named one) joins the next scheduled race, as RaceJoin(true) would
				local n = 0
				for _, p in Players:GetPlayers() do
					if a == nil or a == p.Name then
						Schedule.join(ctx, p, true)
						if ctx.joins[p] then
							n += 1
						end
					end
				end
				return n .. " joined"
			end
			return dump()
		end
		bf.Parent = ServerStorage
	end
	local slowAt = 0
	RunService.Heartbeat:Connect(function()
		local now = ctx.now()
		for _, race in table.clone(ctx.races) do
			local ok, err = pcall(Flow.tick, ctx, race, now)
			if not ok then
				warn("[RaceService] race", race.id, err)
			end
		end
		if os.clock() >= slowAt then
			slowAt = os.clock() + 0.25
			local ok, err = pcall(Schedule.tick, ctx, now)
			if not ok then
				warn("[RaceService] schedule:", err)
			end
			ok, err = pcall(Lobby.tick, ctx, now)
			if not ok then
				warn("[RaceService] lobbies:", err)
			end
		end
	end)
end

return RaceService
