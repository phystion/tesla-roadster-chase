--!strict
-- AdminAbuseService: the server side of Admin Abuse (2026-11-04, user: "add admin abuse panel that will apply to all
-- servers"). Modelled on +1 Jump Verity's AdminEventService, with the admin's own head in a circle and nothing of Verity.
--   * Only admins (Config.Admins, re-checked on every command): a refused call is logged. Net rate-limits and type-checks.
--     In the [TEST] game only, everyone (Config.OpenToAll, needing both its place and game id; never the live game); a message
--     carries Roblox's verified badge only if its sender has one.
--   * A command becomes a packet (Lib/AdminAbuseSync): this server at once, every other server by MessagingService, late
--     ones from a MemoryStore row. dispatch() drops ids it has seen and anything too old; handlers below do the work.
--   * What's running lives as attributes on ReplicatedStorage.AdminAbuseState (Shared/AdminAbuse/State): late joiners get it.
--   * The $ multiplier is a state attribute ChaseService's passMulti reads.
--   * The cinematic starts at once on PLAY, on every server as it hears: each client runs it on its own clock from when it's built. A
--     client asks to be frozen (Lib/AdminFreeze) once its screen has gone black, says "done" at the end, and the server lets go by itself if
--     it never does.
--   * A server that hears late still plays it whole, that much behind (up to Cine.LateWindow); one opened since PLAY doesn't. STOP goes
--     in the same row, so it can't be missed.
--   * The run (Lib/AdminRun, Config.Run): starts with the film on every server that hears it (a server too late for the film still runs it),
--     for its hour from PLAY; the panel's RUN START runs one without a film, RUN STOP ends it everywhere. Each client says when it's ready to
--     be chased (AdminCine "run", "on" | "off").
-- Test hooks: AdminAbuseService.debug (Studio only).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserService = game:GetService("UserService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))

local Lib = script.Parent.Parent:WaitForChild("Lib")
local Sync = require(Lib:WaitForChild("AdminAbuseSync"))
local Freeze = require(Lib:WaitForChild("AdminFreeze"))
local FilmSet = require(Lib:WaitForChild("AdminFilmSet"))
local AdminRun = require(Lib:WaitForChild("AdminRun"))

local Service = {}

local folder: Folder = nil :: any
local sync: any = nil
local seen: { [string]: number } = {}
local nextAllowed: { [Player]: number } = {}
local boostStamp = 0
local countdownStamp = 0
local cineStopStamp = 0
local runStopStamp = 0
local serverBorn = 0 -- server time this server opened
local activeCine: any = nil -- { id, start, stop, stamp, pressed }
local runKey: { stamp: number, id: string }? = nil -- the PLAY or START whose run this server has (or last had)
local handlers: { [string]: (any, any, boolean) -> () } = {}

-- Newest wins, the same on every server: by Stamp, a tie by Id (11-07, the all-servers check: an old row read again, or the other of two presses
-- at once, used to replace the run on now, so servers could end up on different runs and a run restarted every 15 minutes)
local function newer(stamp: number, id: string, thanStamp: number, thanId: string): boolean
	return stamp > thanStamp or (stamp == thanStamp and id > thanId)
end
local function newerRun(stamp: number, id: string): boolean
	local k = runKey
	return k == nil or k.id == id or newer(stamp, id, k.stamp, k.id)
end

local function svc(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok and type(mod) == "table" then mod else nil
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function isAdmin(player: Player): boolean
	if Config.Admins[player.UserId] then
		return true
	end
	-- everyone, in the [TEST] game only (Config.OpenToAll: both its ids; never the live game, Config.NeverOpenGames / Places)
	if Config.openToAll(game.PlaceId, game.GameId) then
		return true
	end
	local g = Config.AdminGroup
	if g then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(g.id)
		end)
		return ok and rank >= g.rank
	end
	return false
end

local function number(value: any, low: number, high: number): number?
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return nil
	end
	return math.clamp(n, low, high)
end

local function setAttr(name: string, value: any)
	if folder:GetAttribute(name) ~= value then
		folder:SetAttribute(name, value)
	end
end

---------------------------------------------------------------------------------------------
-- Packets
---------------------------------------------------------------------------------------------
local function setBoost(mult: number, from: number, untilT: number, stamp: number)
	if stamp < boostStamp then
		return
	end
	boostStamp = stamp
	setAttr("CashMulti", mult)
	setAttr("CashFrom", from)
	setAttr("CashUntil", untilT)
end

-- From the state row (this server missed the broadcast), a one-shot only counts while it's still news.
local function stale(packet: any, recovered: boolean): boolean
	return recovered and os.time() - (tonumber(packet.Sent) or 0) > Config.RowNews
end

handlers.Message = function(data, packet, recovered)
	if stale(packet, recovered) or type(data.Text) ~= "string" then
		return
	end
	Net.fireAll("AdminAbuse", "message", { by = data.By, byId = data.ById, text = data.Text, verified = data.Verified == true })
end

handlers.Rsvp = function(data, packet, recovered)
	if stale(packet, recovered) or type(data.Event) ~= "string" then
		return
	end
	Net.fireAll("AdminAbuse", "rsvp", data.Event)
end

-- The film's world (buildFilmSet below): it goes to the clients when it's wanted, not at every join.
local filmSet: Folder? = nil
local filmSetWanted = false
local function sendFilmSet()
	filmSetWanted = true
	if filmSet and filmSet.Parent ~= ReplicatedStorage then
		filmSet.Parent = ReplicatedStorage
	end
end

handlers.Countdown = function(data, packet)
	if (packet.Stamp or 0) < countdownStamp then
		return
	end
	countdownStamp = packet.Stamp or 0
	local u = tonumber(data.Until) or 0
	setAttr("CountdownUntil", if u > now() then u else 0)
	if u > now() then
		sendFilmSet() -- a film is coming: it has that long to arrive
	end
end

handlers.Boost = function(data, packet)
	local mult = number(data.Mult, 1, Config.MaxCashMulti) or 1
	local untilT = tonumber(data.Until) or 0
	if untilT <= now() and mult > 1 then
		return -- an old row: its time is over
	end
	setBoost(mult, tonumber(data.From) or 0, untilT, packet.Stamp or 0)
end

local function endCine(id: string)
	if not activeCine or activeCine.id ~= id then
		return
	end
	activeCine = nil
	setAttr("CineBy", 0)
	setAttr("CineId", "")
	Freeze.releaseAll()
	AdminRun.joinAll() -- (anyone whose client never said its film was over)
end

-- A film's picture is still up on this server (past it, only its grace is left: a new one may start).
local function cineBusy(): boolean
	return activeCine ~= nil and now() < activeCine.start + Config.cineSeconds()
end

handlers.Cine = function(data, packet, _recovered)
	local pressed = tonumber(data.Start)
	local stamp, id = packet.Stamp or 0, tostring(packet.Id)
	if not pressed then
		return
	end
	-- (a film STOP since: no film, but its run goes on, as on the servers that played it: STOP is the film's, RUN STOP the run's)
	local stopped = stamp < cineStopStamp
	if activeCine and not newer(stamp, id, activeCine.stamp or 0, tostring(activeCine.id)) then
		return -- an older PLAY (a row read again, or the other of two presses at once heard second): never over this one
	end
	local C = Config.Cine
	local t = now()
	-- A newer PLAY while this server still shows a film replaces it (11-07): the admin's own server refuses PLAY while its film is up, so a newer
	-- one means that film is over or stopped there, and this server heard it late or missed the STOP (it used to be dropped here for good).
	-- Two presses at once (two admins, two servers, under TwinWindow s apart) stay one film everywhere, not two in a row.
	local twin = activeCine ~= nil and math.abs(pressed - (activeCine.pressed or pressed)) < (C.TwinWindow or 3)
	-- A server opened since PLAY doesn't play it (its players are only arriving), nor one that heard very late. Anyone else: now, whole.
	local filmHere = not (stopped or twin or serverBorn > pressed or t > pressed + C.LateWindow)
	if filmHere and activeCine then
		endCine(activeCine.id)
	end
	-- the run: the newest PLAY's or START's, the same id on every server (a run a player finished on one server is finished on all); everyone at
	-- once where there's no film; with the film (or one still showing), each player as their film ends (onCine "done" / "skip", endCine)
	if stamp >= runStopStamp and newerRun(stamp, id) then
		runKey = { stamp = stamp, id = id }
		AdminRun.start(id, pressed + Config.Run.Window, filmHere or cineBusy())
	end
	if not filmHere then
		return
	end
	local stop = t + Config.cineSeconds() + C.Grace -- (how long it really runs: Cine.Rate plays it faster than it's cut)
	sendFilmSet()
	activeCine = { id = id, start = t, stop = stop, stamp = stamp, pressed = pressed }
	-- nobody gets arrested from here on (a client that skips the film lets its player go at once); an arrest already running ends first:
	-- AdminAbuseController waits for it
	for _, player in Players:GetPlayers() do
		Freeze.holdChase(player)
	end
	setAttr("CineStart", t)
	setAttr("CineBy", tonumber(data.By) or 0)
	setAttr("CineId", packet.Id)
	task.delay(stop - t, function()
		endCine(packet.Id)
	end)
end

handlers.CineStop = function(data, packet)
	local stamp = packet.Stamp or 0
	cineStopStamp = math.max(cineStopStamp, stamp)
	if activeCine and stamp >= activeCine.stamp and (data.Target == nil or data.Target == activeCine.id) then
		endCine(activeCine.id)
	end
end

-- The run without a film (the panel's RUN START), and its end everywhere (RUN STOP: the same row, so a late server knows).
handlers.Run = function(data, packet)
	local from = tonumber(data.Start)
	local stamp, id = packet.Stamp or 0, tostring(packet.Id)
	if not from or stamp < runStopStamp or not newerRun(stamp, id) then
		return -- (stopped since; or older than the run this server has: newest wins)
	end
	runKey = { stamp = stamp, id = id }
	AdminRun.start(id, from + Config.Run.Window)
end

handlers.RunStop = function(data, packet)
	runStopStamp = math.max(runStopStamp, packet.Stamp or 0)
	if data.Target == nil or data.Target == AdminRun.id() then
		AdminRun.stop()
	end
end

local function dispatch(packet: any, recovered: boolean)
	if type(packet) ~= "table" or type(packet.Id) ~= "string" or type(packet.Data) ~= "table" then
		return
	end
	if seen[packet.Id] then
		return
	end
	if not recovered and type(packet.Sent) == "number" and math.abs(os.time() - packet.Sent) > 120 then
		return
	end
	local fn = handlers[packet.Action]
	if not fn then
		return
	end
	seen[packet.Id] = os.clock()
	local ok, err = pcall(fn, packet.Data, packet, recovered)
	if not ok then
		warn("[AdminAbuse] " .. tostring(packet.Action) .. ": " .. tostring(err))
	end
end

---------------------------------------------------------------------------------------------
-- Commands from the panel (Net "AdminAbuse")
---------------------------------------------------------------------------------------------
local function filter(player: Player, text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local cut = string.sub(text, 1, Config.MessageMax)
	local whole, bad = utf8.len(cut)
	if not whole then
		cut = string.sub(cut, 1, (bad :: number) - 1) -- the limit fell inside a letter: the filter refuses broken text
	end
	local value = cut:match("^%s*(.-)%s*$")
	if not value or value == "" then
		return nil
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(value, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then result else nil
end

local commands: { [string]: (Player, ...any) -> () } = {}

-- Roblox's verified badge goes on a message only when its sender really has one (Cedar_RB does); since the [TEST] game lets everyone send
-- (Config.OpenToAll), nobody else's message may show it. Player.HasVerifiedBadge first; when that reads false, Roblox's own record of the account
-- (UserService, the Users API's hasVerifiedBadge), since a Studio test's player reads false there (11-07, user: "add the verified checkmark next
-- to name in message": it never showed in the main place's tests). Only an answer is kept; a failed lookup is asked again next time.
local badgeOf: { [number]: boolean } = {}
local function verified(player: Player): boolean
	local ok, v = pcall(function()
		return player.HasVerifiedBadge
	end)
	if ok and v == true then
		return true
	end
	local id = player.UserId
	if id <= 0 then
		return false
	end
	local known = badgeOf[id]
	if known ~= nil then
		return known
	end
	local okU, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync({ id })
	end)
	local info = if okU and type(infos) == "table" then infos[1] else nil
	if type(info) == "table" and info.Id == id then
		badgeOf[id] = info.HasVerifiedBadge == true
		return badgeOf[id]
	end
	return false
end

commands.message = function(player, text)
	local filtered = filter(player, text)
	if filtered then
		sync:publish("Message", { Text = filtered, By = player.DisplayName, ById = player.UserId, Verified = verified(player) }, { Message = true })
	end
end

commands.rsvp = function(_player, id)
	if id == nil or (type(id) == "string" and id:match("^%s*$")) then
		id = ProgressConfig.EventRsvp and ProgressConfig.EventRsvp.id
	end
	if type(id) ~= "string" then
		return
	end
	local digits = id:match("^%s*(%d+)%s*$") -- digits only: a typo never reaches every client's SocialService
	if digits and #digits >= 10 and #digits <= 25 then
		sync:publish("Rsvp", { Event = digits }, { Rsvp = true })
	end
end

commands.countdown = function(_player, mins, secs)
	local untilT = 0
	if mins ~= "stop" then
		local m, s = number(mins, 0, 1440) or 0, number(secs, 0, 86400) or 0
		local total = math.min(m * 60 + s, Config.MaxCountdownSeconds)
		if total <= 0 then
			return
		end
		untilT = now() + total
	end
	local data = { Until = untilT }
	sync:publish("Countdown", data, { Countdown = true })
end

-- "x2 Cash for 5 min activated!": the boost says so through the message system, from the admin who pressed it, on every server (user 11-06: "for
-- 2x cash -make it use the message system not its own")
local function boostText(m: number, total: number): string
	local mult = if m == math.floor(m) then tostring(math.floor(m)) else string.format("%.1f", m)
	local s = math.floor(total + 0.5)
	local length = if s % 60 == 0 then (s // 60) .. " min" elseif s < 60 then s .. " sec" else string.format("%d:%02d", s // 60, s % 60)
	return "x" .. mult .. " Cash for " .. length .. " activated!"
end

commands.boost = function(player, mult, mins, secs)
	if mult == "stop" then
		sync:publish("Boost", { Mult = 1, From = 0, Until = 0 }, { Boost = true })
		return
	end
	local m = number(mult, 1, Config.MaxCashMulti)
	if not m or m <= 1 then
		return
	end
	local total = math.min((number(mins, 0, 1440) or 0) * 60 + (number(secs, 0, 86400) or 0), Config.MaxBoostSeconds)
	if total <= 0 then
		total = 300
	end
	local t = now()
	sync:publish("Boost", { Mult = m, From = t, Until = t + total }, { Boost = true })
	sync:publish("Message", { Text = boostText(m, total), By = player.DisplayName, ById = player.UserId, Verified = verified(player) }, { Message = true })
end

commands.cine = function(player, what)
	if what == "stop" then
		local target = activeCine and activeCine.id
		sync:publish("CineStop", { Target = target }, { Cine = true }) -- (in the row too: a server that missed it, or opens now, knows)
		return
	end
	if what ~= "play" or cineBusy() then
		return
	end
	-- Start: when it was pressed. By: whoever pressed PLAY always gets the film (AdminAbuseController), wherever they are in the game. In the row
	-- twice: the Cine slot (a film STOP replaces it there) and the Run slot, so a server opened after a film STOP still runs its hour (11-07)
	sync:publish("Cine", { Start = now(), By = player.UserId }, { Cine = true, Run = true })
end

commands.run = function(_player, what)
	if what == "stop" then
		sync:publish("RunStop", { Target = AdminRun.id() }, { Run = true })
	elseif what == "start" and not AdminRun.active() then
		sync:publish("Run", { Start = now() }, { Run = true })
	end
end

-- MY CASH (11-06, user: "make it so you can set cash amount in the [test] game via admin panel. not in live game though the admin panel shouldnt do
-- that"): the presser's own cash set to what they typed, through DataService's own credit and spend (its limits, its save). The [TEST] game only
-- (Config.testTools): anywhere else it's refused and logged, from Cedar_RB too.
commands.cash = function(player, amount)
	if not Config.testTools(game.PlaceId, game.GameId) then
		warn(("[AdminAbuse] refused cash from %s (%d): only in the test game"):format(player.Name, player.UserId))
		Service.refused += 1
		return
	end
	local n = number(amount, 0, Config.SetCashMax)
	local data = svc("DataService")
	local profile = data and data:get(player)
	if not n or not profile then
		return
	end
	n = math.floor(n)
	local have = math.floor(tonumber(profile.cash) or 0)
	if n > have then
		data:addCash(player, n - have, "Admin cash")
	elseif n < have then
		data:spendCash(player, have - n)
	end
end

local function onCommand(player: Player, cmd: string, ...: any)
	if not isAdmin(player) then
		warn(("[AdminAbuse] refused %s from %s (%d): not an admin"):format(tostring(cmd), player.Name, player.UserId))
		Service.refused += 1
		return
	end
	local fn = commands[cmd]
	if not fn then
		warn("[AdminAbuse] unknown command " .. tostring(cmd))
		return
	end
	local t = os.clock()
	if t < (nextAllowed[player] or 0) then
		return
	end
	nextAllowed[player] = t + Config.CommandGap
	fn(player, ...)
end

-- A client about its own cinematic: anyone may, it only ever holds or frees that one player, and only while one runs.
local function onCine(player: Player, what: string, id: string)
	if what == "run" then
		AdminRun.ready(player, id == "on") -- (my client: in the world and free to be chased, or not)
		return
	end
	if what == "skip" or what == "done" then
		Freeze.release(player)
		AdminRun.join(player) -- (their film's over: the run now, if one's on)
		return
	end
	if what == "freeze" and activeCine and activeCine.id == id and now() < activeCine.stop then
		Freeze.hold(player)
	end
end

---------------------------------------------------------------------------------------------

function Service:Init()
	Service.refused = 0
	serverBorn = now()
	folder = Instance.new("Folder")
	folder.Name = State.FolderName
	folder:SetAttribute("CashMulti", 1)
	folder:SetAttribute("CashFrom", 0)
	folder:SetAttribute("CashUntil", 0)
	folder:SetAttribute("CountdownUntil", 0)
	folder:SetAttribute("CineId", "")
	folder:SetAttribute("CineStart", 0)
	folder:SetAttribute("CineBy", 0)
	folder.Parent = ReplicatedStorage
	Net.on("AdminAbuse", onCommand)
	Net.on("AdminCine", onCine)
	local function added(player: Player)
		if isAdmin(player) then
			player:SetAttribute("AdminAbuseAdmin", true)
		end
		AdminRun.join(player) -- (nothing while no run is on)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		nextAllowed[p] = nil
		Freeze.release(p)
		AdminRun.leave(p)
	end)
end

function Service:Start()
	Freeze.bind({ chase = svc("ChaseService"), police = svc("PoliceService"), character = svc("CharacterService") })
	AdminRun.bind({ chase = svc("ChaseService"), data = svc("DataService"), shop = svc("ShopService"), police = svc("PoliceService"), net = Net })
	-- the film's world: a copy of the real map's streets; it waits in ServerStorage until it's wanted (sendFilmSet)
	local kitN = 0
	task.spawn(function()
		local map = workspace:FindFirstChild("Map")
		if not map then
			return
		end
		local ok, set, n = pcall(FilmSet.build, Config, map)
		if not ok then
			warn("[AdminAbuse] film set:", set)
			return
		end
		kitN = n
		filmSet = set
		set.Parent = if filmSetWanted then ReplicatedStorage else game:GetService("ServerStorage")
	end)
	sync = Sync.new({ dispatch = dispatch })
	sync:start()
	-- forget old ids now and then
	task.spawn(function()
		while true do
			task.wait(60)
			local t = os.clock()
			for id, at in seen do
				if t - at > 900 then
					seen[id] = nil
				end
			end
		end
	end)
	if RunService:IsStudio() then
		Service.debug = {
			sync = sync,
			freeze = Freeze,
			run = AdminRun,
			seen = seen,
			state = function()
				return { cine = activeCine, refused = Service.refused, kit = kitN, log = sync.log }
			end,
			-- as a server that opened just now: nothing seen, the state row read
			lateServer = function()
				table.clear(seen)
				boostStamp, countdownStamp = 0, 0
				sync:debugPoll()
			end,
			command = onCommand,
		}
	end
end

return Service
