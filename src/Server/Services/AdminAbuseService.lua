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
--   * The MONEY DROP (Lib/AdminDrop, Shared/AdminAbuse/DropConfig; 2026-11-13): the panel's amount and time go out as one packet; every server
--     that hears it (or reads it from the row while its time is still running) drops that amount as money bags over that time. START drops at
--     once and says so through the message system; STOP ends it everywhere.
--   * WHICH FILM (2026-11-13; Shared/AdminAbuse/CineFilms): the PLAY packet names it,
--       Cine { Start = server time of the press, By = the presser's user id, Film = a CineFilms name (none = "chase") }
--     and the state attribute CineFilm says it to the clients (written before CineId). The film's stop time, cineBusy and the grace use that
--     film's own real length (Config.cineSeconds(film)).
--   * THE MONEY RUN (2026-11-13; Lib/AdminEvent, Shared/AdminAbuse/EventConfig): what the drop film opens now (the MONEY DROP row has
--     START and STOP only again; its PLAY, the film then a plain drop, is gone). The MONEY RUN row's PLAY = the drop film on every
--     server, then the event: ONE packet,
--       Cine { Start, By, Film = "drop" }     in the row slots Cine and Event
--     (the Event slot too, as the chase's PLAY also sits in the Run slot: a server opened after a film STOP still runs the event). Every
--     server that hears it starts the event with from = Start + the film's real length + Config.Cine.DropAfter and until = from +
--     EventConfig.Total, whether or not it shows the film (a server opened since, or too late for it: its players get the film one by
--     one as they come into the world, Lib/AdminEvent). START = the event at once with no film: Event { Start, By } in the Event slot;
--     STOP: EventStop in the same slot ends it everywhere. Newest wins by Stamp then Id, as the run's and the drop's. A film STOP
--     stops the films of that PLAY for good, the event goes on. No film called "drop" in this place: PLAY is START.
--     The event and the last event's run never both hold a player: PLAY / START of one is refused while the other is on (EVENT ALREADY
--     ON / RUN ALREADY ON), and on a server where both would be on the newer command ends the older.
--   * RING RUN 2026-11-27 (Lib/AdminSky, Shared/AdminAbuse/SkyConfig; contract [update 2 tree/map-expansion/contracts/
--     A2b_ring_run_build.md): the THIRD event. The panel's RING RUN row: PLAY = the skydive's "event" cut for every free player on
--     every server, then SkyConfig.Total s of dives through the skydive's rings; START = the same with the short "run" cut; STOP
--     ends it everywhere. ONE packet in the row slot "Sky":
--       Sky { Start = server time of the press, By = the presser's user id, Cut = "event" | "run" }      SkyStop { Target }
--     from = Start + SkyConfig.cutSeconds(Cut) + SkyConfig.After, until = from + SkyConfig.Total; newest wins by Stamp then Id
--     (skyKey), a STOP newer than a PLAY stops it (skyStopStamp), a PLAY whose time is over is ignored. The three events never
--     run together: the panel refuses one while another is on (EVENT ALREADY ON / RUN ALREADY ON), and on a server where two
--     would be on the newer command ends the older (runMayStart, startEvent, startSky). A CineDirector film up: FILM ALREADY ON.
--     EventReady goes to both events. State attributes: SkyId, SkyFrom, SkyUntil, SkyCut, SkyGoal, SkyPress, SkyBy.
--   * V5 2026-11-28 (design A19; reports/V5_design.md): the command word "panel" { ax, ay, k, h, order } (the admin panel's
--     layout, sent by UI/AdminAbusePanel at a drag's end / an arrow press, at most once a second) cleans the layout and keeps it
--     in the admin's profile (profile.adminPanel; no push). Behind isAdmin; it does not use up CommandGap. No other command changes.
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
local Films = require(AA:WaitForChild("CineFilms"))

local Lib = script.Parent.Parent:WaitForChild("Lib")
local Sync = require(Lib:WaitForChild("AdminAbuseSync"))
local Freeze = require(Lib:WaitForChild("AdminFreeze"))
local FilmSet = require(Lib:WaitForChild("AdminFilmSet"))
local AdminRun = require(Lib:WaitForChild("AdminRun"))
local AdminDrop = require(Lib:WaitForChild("AdminDrop"))
local DropConfig = require(AA:WaitForChild("DropConfig"))
local AdminEvent = require(Lib:WaitForChild("AdminEvent"))
local EventConfig = require(AA:WaitForChild("EventConfig"))
local AdminSky = require(Lib:WaitForChild("AdminSky")) -- RING RUN 2026-11-27
local SkyConfig = require(AA:WaitForChild("SkyConfig")) -- RING RUN 2026-11-27

local Service = {}

local folder: Folder = nil :: any
local sync: any = nil
local seen: { [string]: number } = {}
local nextAllowed: { [Player]: number } = {}
local boostStamp = 0
local countdownStamp = 0
local cineStopStamp = 0
local runStopStamp = 0
local dropStopStamp = 0
local dropKey: { stamp: number, id: string } = { stamp = 0, id = "" } -- the drop this server has (or last had): newest wins
local eventStopStamp = 0
local eventKey: { stamp: number, id: string } = { stamp = 0, id = "" } -- the MONEY RUN this server has (or last had): newest wins
local skyStopStamp = 0 -- RING RUN 2026-11-27
local skyKey: { stamp: number, id: string } = { stamp = 0, id = "" } -- RING RUN 2026-11-27: the RING RUN this server has (or last had)
local serverBorn = 0 -- server time this server opened
local activeCine: any = nil -- { id, start, stop, stamp, pressed, film (its CineFilms name), seconds (its real length) }
local runKey: { stamp: number, id: string }? = nil -- the PLAY or START whose run this server has (or last had)
local countdownKey: { stamp: number, id: string } = { stamp = 0, id = "" } -- the countdown command shown (newest wins, as the row)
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
	-- newest wins, a tie by Id (as the row and Verity's AdminCountdownSync): the same command on every server, whatever order they heard them in
	local stamp, id = tonumber(packet.Stamp) or 0, tostring(packet.Id)
	if not newer(stamp, id, countdownKey.stamp, countdownKey.id) then
		return
	end
	countdownKey = { stamp = stamp, id = id }
	countdownStamp = stamp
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
	setAttr("CineFilm", "")
	Freeze.releaseAll()
	AdminRun.joinAll() -- (anyone whose client never said its film was over; nothing while no run is on: the drop film starts none)
end

-- A film's picture is still up on this server (past it, only its grace is left: a new one may start). Whichever film: its own real length.
local function cineBusy(): boolean
	return activeCine ~= nil and now() < activeCine.start + (activeCine.seconds or Config.cineSeconds())
end

-- THE MONEY RUN and the last event's run never both hold a player (2026-11-13). The panel refuses one while the other is on; on a
-- server where a command for one still arrives while the other is on (it missed something), the newer command wins and ends the older.
-- -> may this run command (its Stamp) start a run here?
local function runMayStart(stamp: number): boolean
	if AdminSky.active() and skyKey.stamp > stamp then -- RING RUN 2026-11-27: (older than the RING RUN that is on)
		return false
	end
	if AdminEvent.active() then
		if eventKey.stamp > stamp then
			return false -- (older than the event that is on: a row read again)
		end
		AdminEvent.stop()
	end
	if AdminSky.active() then -- RING RUN 2026-11-27: the newer command ends the older event
		AdminSky.stop()
	end
	return true
end

-- The MONEY RUN on this server, from a PLAY (its film's name and real length) or a START (no film): newest wins, the same on every
-- server; never one stopped since, never one whose time is over.
local function startEvent(id: string, stamp: number, from: number, untilT: number, film: string?, filmSeconds: number)
	if stamp < eventStopStamp or not (id == eventKey.id or newer(stamp, id, eventKey.stamp, eventKey.id)) then
		return
	end
	if untilT <= now() then
		return
	end
	if AdminSky.active() and skyKey.stamp > stamp then -- RING RUN 2026-11-27: (older than the RING RUN that is on)
		return
	end
	if AdminRun.active() then
		local k = runKey
		if k and k.stamp > stamp then
			return -- (older than the run that is on)
		end
		AdminRun.stop()
	end
	if AdminSky.active() then -- RING RUN 2026-11-27: the newer command ends the older event
		AdminSky.stop()
	end
	eventKey = { stamp = stamp, id = id }
	if film then
		sendFilmSet() -- (its players get the film here: now, or one by one as they come into the world)
	end
	AdminEvent.start(id, from, untilT, { film = film, filmSeconds = filmSeconds })
end

handlers.Cine = function(data, packet, _recovered)
	local pressed = tonumber(data.Start)
	local stamp, id = packet.Stamp or 0, tostring(packet.Id)
	if not pressed then
		return
	end
	-- which film (2026-11-13): the packet's Film, none = the chase; how long it really runs on its own clock (a name this place has no film for:
	-- no film here, and nothing to wait for)
	local filmName = if type(data.Film) == "string" and data.Film ~= "" then data.Film else Films.default
	local film = Films.get(filmName)
	local filmSeconds = if film then Config.cineSeconds(film) else 0
	local isEvent = filmName == EventConfig.Film.Name
	-- THE DROP FILM'S EVENT (the MONEY RUN): on every server that hears this, whether or not it shows the film, with one start and one
	-- end for all (from = the press + the film's real length + Cine.DropAfter, until = from + EventConfig.Total). Its own rule, before
	-- the film's (an older PLAY than the film showing here still counts). A film STOP since this PLAY: the event, with no film for anyone.
	if isEvent then
		local from = pressed + filmSeconds + (Config.Cine.DropAfter or 0)
		startEvent(id, stamp, from, from + EventConfig.Total, if film ~= nil and stamp >= cineStopStamp then filmName else nil, filmSeconds)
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
	local filmHere = film ~= nil and not (stopped or twin or serverBorn > pressed or t > pressed + C.LateWindow)
	if filmHere and activeCine then
		endCine(activeCine.id)
	end
	-- the run: the newest PLAY's or START's, the same id on every server (a run a player finished on one server is finished on all); everyone at
	-- once where there's no film; with the film (or one still showing), each player as their film ends (onCine "done" / "skip", endCine)
	-- (the drop film starts no run: its event, above)
	-- (2026-11-13: a run whose hour is still on never starts beside a MONEY RUN newer than it, and ends one that is older: runMayStart)
	if not isEvent and stamp >= runStopStamp and newerRun(stamp, id) and (pressed + Config.Run.Window <= t or runMayStart(stamp)) then
		runKey = { stamp = stamp, id = id }
		AdminRun.start(id, pressed + Config.Run.Window, filmHere or cineBusy())
	end
	if not filmHere then
		-- (two presses at once: the first one's film is still showing here, and it opens the newer press's event: its players are in it)
		if isEvent and activeCine and activeCine.film == filmName and t < activeCine.stop then
			AdminEvent.filmWide(tostring(activeCine.id), activeCine.stop)
		end
		return
	end
	local stop = t + filmSeconds + C.Grace -- (how long it really runs: its Rate plays it faster than it's cut)
	sendFilmSet()
	activeCine = { id = id, start = t, stop = stop, stamp = stamp, pressed = pressed, film = filmName, seconds = filmSeconds }
	-- nobody gets arrested from here on (a client that skips the film lets its player go at once); an arrest already running ends first:
	-- AdminAbuseController waits for it
	for _, player in Players:GetPlayers() do
		Freeze.holdChase(player)
	end
	if isEvent then
		AdminEvent.filmWide(id, stop) -- (the event's players here are in its film until they say done or skip, `stop` at the latest)
	end
	setAttr("CineStart", t)
	setAttr("CineBy", tonumber(data.By) or 0)
	setAttr("CineFilm", filmName) -- (before CineId: a client acts on CineId changing and reads which film then)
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
	-- (2026-11-13, the MONEY RUN: its players' own films, shown as they come into the world, stop too, and nobody gets one from a PLAY
	-- older than this STOP; the event itself goes on)
	if AdminEvent.active() and stamp >= eventKey.stamp then
		AdminEvent.filmStop()
	end
end

-- The run without a film (the panel's RUN START), and its end everywhere (RUN STOP: the same row, so a late server knows).
handlers.Run = function(data, packet)
	local from = tonumber(data.Start)
	local stamp, id = packet.Stamp or 0, tostring(packet.Id)
	if not from or stamp < runStopStamp or not newerRun(stamp, id) then
		return -- (stopped since; or older than the run this server has: newest wins)
	end
	-- (2026-11-13: a run whose hour is still on never starts beside a MONEY RUN newer than it, and ends one that is older)
	if from + Config.Run.Window > now() and not runMayStart(stamp) then
		return
	end
	runKey = { stamp = stamp, id = id }
	AdminRun.start(id, from + Config.Run.Window)
end

-- THE MONEY RUN without a film (the panel's START), and its end everywhere (STOP: the same row slot, so a late server knows).
handlers.Event = function(data, packet)
	local from = tonumber(data.Start)
	if not from then
		return
	end
	startEvent(tostring(packet.Id), tonumber(packet.Stamp) or 0, from, from + EventConfig.Total, nil, 0)
end

handlers.EventStop = function(_data, packet)
	local stamp = tonumber(packet.Stamp) or 0
	eventStopStamp = math.max(eventStopStamp, stamp)
	-- (whichever event this server has, if it is older than the STOP: STOP ends it everywhere)
	if AdminEvent.active() and eventKey.stamp <= stamp then
		AdminEvent.stop()
	end
end

-- RING RUN 2026-11-27: THE RING RUN on this server (Lib/AdminSky), from a PLAY (cut "event") or a START (cut "run"): newest wins,
-- the same on every server; never one stopped since, never one whose time is over; the newer command ends an older MONEY RUN or
-- CIA run on this server (an older one changes nothing).
local function startSky(id: string, stamp: number, pressed: number, by: number, cut: string)
	if stamp < skyStopStamp or not (id == skyKey.id or newer(stamp, id, skyKey.stamp, skyKey.id)) then
		return
	end
	local from = SkyConfig.fromFor(pressed, cut)
	local untilT = from + SkyConfig.Total
	if untilT <= now() then
		return
	end
	if AdminEvent.active() and eventKey.stamp > stamp then
		return -- (older than the MONEY RUN that is on)
	end
	local k = runKey
	if AdminRun.active() and k and k.stamp > stamp then
		return -- (older than the CIA run that is on)
	end
	if AdminEvent.active() then
		AdminEvent.stop()
	end
	if AdminRun.active() then
		AdminRun.stop()
	end
	skyKey = { stamp = stamp, id = id }
	AdminSky.start(id, from, untilT, { cut = cut, press = pressed, by = by })
end

handlers.Sky = function(data, packet)
	local pressed = tonumber(data.Start)
	if not pressed then
		return
	end
	local cut = if data.Cut == "event" then "event" else "run"
	startSky(tostring(packet.Id), tonumber(packet.Stamp) or 0, pressed, tonumber(data.By) or 0, cut)
end

handlers.SkyStop = function(_data, packet)
	local stamp = tonumber(packet.Stamp) or 0
	skyStopStamp = math.max(skyStopStamp, stamp)
	if AdminSky.active() and skyKey.stamp <= stamp then
		AdminSky.stop()
	end
end

handlers.RunStop = function(data, packet)
	runStopStamp = math.max(runStopStamp, packet.Stamp or 0)
	if data.Target == nil or data.Target == AdminRun.id() then
		AdminRun.stop()
	end
end

-- The MONEY DROP: `Amount` as bags over `Seconds`, from `Start` + `Wait` (a film first). Newest wins, the same on every server; a server that
-- hears late or opens meanwhile drops what is still to fall (AdminDrop passes over the bags due before it heard).
handlers.Drop = function(data, packet)
	local pressed, seconds, amount = tonumber(data.Start), tonumber(data.Seconds), tonumber(data.Amount)
	local stamp, id = tonumber(packet.Stamp) or 0, tostring(packet.Id)
	if not pressed or not seconds or not amount or stamp < dropStopStamp then
		return
	end
	if id ~= dropKey.id and not newer(stamp, id, dropKey.stamp, dropKey.id) then
		return
	end
	dropKey = { stamp = stamp, id = id }
	AdminDrop.start(id, pressed + math.clamp(tonumber(data.Wait) or 0, 0, 600), seconds, amount)
end

handlers.DropStop = function(data, packet)
	dropStopStamp = math.max(dropStopStamp, tonumber(packet.Stamp) or 0)
	if data.Target == nil or data.Target == AdminDrop.id() then
		AdminDrop.stop()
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
	else
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "textBlocked") end) -- (UI/Notice)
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

commands.countdown = function(player, mins, secs)
	local untilT = 0
	if mins ~= "stop" then
		local m, s = number(mins, 0, 1440) or 0, number(secs, 0, 86400) or 0
		local total = math.min(m * 60 + s, Config.MaxCountdownSeconds)
		if total <= 0 then
			pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "noTime") end) -- (UI/Notice)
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
		if what == "play" then
			pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "filmOn") end) -- (UI/Notice)
		end
		return
	end
	if AdminEvent.active() or AdminSky.active() then -- (RING RUN 2026-11-27: nor beside the RING RUN)
		-- (2026-11-13: this film starts the last event's run, which never runs beside the MONEY RUN)
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "eventOn") end) -- (UI/Notice)
		return
	end
	-- Start: when it was pressed. By: whoever pressed PLAY always gets the film (AdminAbuseController), wherever they are in the game. In the row
	-- twice: the Cine slot (a film STOP replaces it there) and the Run slot, so a server opened after a film STOP still runs its hour (11-07)
	sync:publish("Cine", { Start = now(), By = player.UserId }, { Cine = true, Run = true })
end

commands.run = function(player, what)
	if what == "stop" then
		sync:publish("RunStop", { Target = AdminRun.id() }, { Run = true })
	elseif what == "start" and (AdminEvent.active() or AdminSky.active()) then -- (RING RUN 2026-11-27: nor beside the RING RUN)
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "eventOn") end) -- (UI/Notice; 2026-11-13: never beside the MONEY RUN)
	elseif what == "start" and not AdminRun.active() then
		sync:publish("Run", { Start = now() }, { Run = true })
	elseif what == "start" then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "runOn") end) -- (UI/Notice)
	end
end

-- THE MONEY RUN (2026-11-13; Shared/AdminAbuse/EventConfig): "play" = the drop film on every server, then the event; "start" = the
-- event at once, no film; "stop" ends it everywhere. Refused while the last event's run is on (RUN ALREADY ON), while an event is on or
-- coming (EVENT ALREADY ON), and PLAY while a film is up (FILM ALREADY ON). A place with no film of that name: PLAY is START.
commands.event = function(player, what)
	local function tell(key: string)
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, key) end) -- (UI/Notice)
	end
	if what == "stop" then
		sync:publish("EventStop", { Target = AdminEvent.id() }, { Event = true })
		return
	end
	if what ~= "play" and what ~= "start" then
		return
	end
	if AdminRun.active() then
		tell("runOn")
		return
	end
	if AdminEvent.active() or AdminSky.active() then -- (RING RUN 2026-11-27: nor beside the RING RUN)
		tell("eventOn")
		return
	end
	local film = if what == "play" then Films.get(EventConfig.Film.Name) else nil
	if film then
		if cineBusy() then
			tell("filmOn")
			return
		end
		-- ONE packet: the film's PLAY, which every server reads the event's start and end from. In the Cine slot (a film STOP replaces it
		-- there) and the Event slot (a server opened after a film STOP still runs the event; the event's STOP replaces it there)
		sync:publish("Cine", { Start = now(), By = player.UserId, Film = EventConfig.Film.Name }, { Cine = true, Event = true })
		return
	end
	sync:publish("Event", { Start = now(), By = player.UserId }, { Event = true })
end

-- RING RUN 2026-11-27 (Lib/AdminSky, Shared/AdminAbuse/SkyConfig): "play" = the skydive's "event" cut for every free player on
-- every server, then the dives; "start" = the same with the short "run" cut; "stop" ends it everywhere. Refused while the CIA
-- run is on (RUN ALREADY ON), while the MONEY RUN or a RING RUN is on or coming (EVENT ALREADY ON), while a CineDirector film is
-- up (FILM ALREADY ON).
commands.sky = function(player, what)
	local function tell(key: string)
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, key) end) -- (UI/Notice)
	end
	if what == "stop" then
		sync:publish("SkyStop", { Target = AdminSky.id() }, { Sky = true })
		return
	end
	if what ~= "play" and what ~= "start" then
		return
	end
	if AdminRun.active() then
		tell("runOn")
		return
	end
	if AdminEvent.active() or AdminSky.active() then
		tell("eventOn")
		return
	end
	if cineBusy() then
		tell("filmOn")
		return
	end
	local cut = if what == "play" then SkyConfig.Cuts.play else SkyConfig.Cuts.start
	sync:publish("Sky", { Start = now(), By = player.UserId, Cut = cut }, { Sky = true })
end

-- "$1M Money Drop for 3 min!": said through the message system, from the admin who pressed it, on every server (as the cash boost)
local function dropText(amount: number, total: number): string
	local s = math.floor(total + 0.5)
	local length = if s % 60 == 0 then (s // 60) .. " min" elseif s < 60 then s .. " sec" else string.format("%d:%02d", s // 60, s % 60)
	return DropConfig.short(amount) .. " Money Drop for " .. length .. "!"
end

-- MONEY DROP: "start", amount, mins, secs (no time typed: DropConfig.DefaultSeconds) | "stop". Refused while a drop is on or coming
-- (DROP ALREADY ON). (Its "play", the drop film first and then the drop, was here for a few hours on 2026-11-13: the film opens the
-- MONEY RUN now, commands.event; the drop stays as a tool of its own, also while the event is on.)
commands.drop = function(player, what, amount, mins, secs)
	if what == "stop" then
		sync:publish("DropStop", { Target = AdminDrop.id() }, { Drop = true })
		return
	end
	if what ~= "start" then
		return
	end
	if AdminDrop.active() then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "dropOn") end) -- (UI/Notice)
		return
	end
	local a = number(amount, 0, DropConfig.MaxAmount)
	if not a or a < DropConfig.MinAmount then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "noAmount") end) -- (UI/Notice)
		return
	end
	local total = (number(mins, 0, 1440) or 0) * 60 + (number(secs, 0, 86400) or 0)
	if total <= 0 then
		total = DropConfig.DefaultSeconds
	end
	total = DropConfig.clampSeconds(total)
	a = DropConfig.clampAmount(a)
	sync:publish("Drop", { Start = now(), Wait = 0, Seconds = total, Amount = a, By = player.UserId }, { Drop = true })
	sync:publish("Message", { Text = dropText(a, total), By = player.DisplayName, ById = player.UserId, Verified = verified(player) }, { Message = true })
end

-- MY CASH (11-06, user: "make it so you can set cash amount in the [test] game via admin panel. not in live game though the admin panel shouldnt do
-- that"): the presser's own cash set to what they typed, through DataService's own credit and spend (its limits, its save). The [TEST] game only
-- (Config.testTools): anywhere else it's refused and logged, from Cedar_RB too.
commands.cash = function(player, amount)
	if not Config.testTools(game.PlaceId, game.GameId) then
		warn(("[AdminAbuse] refused cash from %s (%d): only in the test game"):format(player.Name, player.UserId))
		Service.refused += 1
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "testOnly") end) -- (UI/Notice)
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

-- V5 2026-11-28 (design A19): THE PANEL'S LAYOUT, kept in the admin's own profile: profile.adminPanel = { ax, ay, k, h, order }
-- (ax / ay = the panel's centre as a share of the screen 0 .. 1; k = its size multiplier 0.6 .. 1.6; h = its height in units,
-- 0 = every row, else 120 .. 4000; order = the sections' ids). Behind onCommand's isAdmin like every command. Finite numbers
-- clamped (a bad one = its default), order = known Config.Panel ids only, no duplicate, at most 40. No push: the client holds
-- the layout; DataService saves the field as stored.
local PANEL_DEFAULT = { ax = 0.5, ay = 0.5, k = 1, h = 0 }
local function panelLayout(data: any): any?
	if type(data) ~= "table" then
		return nil
	end
	local function num(v: any, lo: number, hi: number, d: number): number
		if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
			return d
		end
		return math.clamp(v, lo, hi)
	end
	local h = num(data.h, 0, 4000, PANEL_DEFAULT.h)
	if h > 0 and h < 120 then
		h = 120
	end
	local known: { [string]: boolean } = {}
	for _, row in Config.Panel do
		if type(row) == "table" and type(row.id) == "string" then
			known[row.id] = true
		end
	end
	local order: { string } = {}
	local seenIds: { [string]: boolean } = {}
	if type(data.order) == "table" then
		for _, id in data.order do
			if #order >= 40 then
				break
			end
			if type(id) == "string" and known[id] and not seenIds[id] then
				seenIds[id] = true
				table.insert(order, id)
			end
		end
	end
	return {
		ax = num(data.ax, 0, 1, PANEL_DEFAULT.ax),
		ay = num(data.ay, 0, 1, PANEL_DEFAULT.ay),
		k = num(data.k, 0.6, 1.6, PANEL_DEFAULT.k),
		h = h,
		order = order,
	}
end
Service.panelLayout = panelLayout -- (checks)

commands.panel = function(player, data)
	local clean = panelLayout(data)
	if not clean then
		return
	end
	local ds = svc("DataService")
	local profile = ds and ds:get(player)
	if type(profile) == "table" then
		profile.adminPanel = clean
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
	if cmd == "panel" then -- V5 2026-11-28: the layout's save never uses up the commands' CommandGap (a press right after a drag works)
		fn(player, ...)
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
		AdminEvent.filmSaid(player, what, id) -- (the MONEY RUN: their film, the server's or their own, is over or was sat out)
		return
	end
	if what == "freeze" then
		-- held for the film this server shows, or for their own late film of the MONEY RUN (only while that one is on for them)
		local wide = activeCine ~= nil and activeCine.id == id and now() < activeCine.stop
		local own = AdminEvent.filmSaid(player, "freeze", id)
		if wide or own then
			Freeze.hold(player)
		end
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
	folder:SetAttribute("CineFilm", "")
	folder:SetAttribute("CineId", "")
	folder:SetAttribute("CineStart", 0)
	folder:SetAttribute("CineBy", 0)
	folder:SetAttribute("DropId", "")
	folder:SetAttribute("DropFrom", 0)
	folder:SetAttribute("DropUntil", 0)
	folder:SetAttribute("EventFilm", "")
	folder:SetAttribute("EventFrom", 0)
	folder:SetAttribute("EventUntil", 0)
	folder:SetAttribute("EventTotal", 0)
	folder:SetAttribute("EventId", "")
	-- RING RUN 2026-11-27 (Lib/AdminSky; SkyId last: clients act on it)
	folder:SetAttribute("SkyFrom", 0)
	folder:SetAttribute("SkyUntil", 0)
	folder:SetAttribute("SkyCut", "")
	folder:SetAttribute("SkyGoal", 0)
	folder:SetAttribute("SkyPress", 0)
	folder:SetAttribute("SkyBy", 0)
	folder:SetAttribute("SkyId", "")
	folder.Parent = ReplicatedStorage
	Net.on("AdminAbuse", onCommand)
	Net.on("AdminCine", onCine)
	Net.on("DropBag", AdminDrop.claim)
	Net.handle("DropSync", AdminDrop.sync)
	-- RING RUN 2026-11-27: the client's word goes to both events (each ignores it while it is not on)
	Net.on("EventReady", function(player: Player, on: boolean)
		AdminEvent.ready(player, on)
		AdminSky.ready(player, on)
	end)
	local function added(player: Player)
		if isAdmin(player) then
			player:SetAttribute("AdminAbuseAdmin", true)
		end
		AdminRun.join(player) -- (nothing while no run is on)
		AdminEvent.join(player) -- (nothing while no MONEY RUN is on; a profile still loading: its loop asks again)
		AdminSky.join(player) -- RING RUN 2026-11-27 (nothing while no RING RUN is on)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		nextAllowed[p] = nil
		Freeze.release(p)
		AdminRun.leave(p)
		AdminDrop.leave(p)
		AdminEvent.leave(p)
		AdminSky.leave(p) -- RING RUN 2026-11-27
	end)
end

function Service:Start()
	Freeze.bind({ chase = svc("ChaseService"), police = svc("PoliceService"), character = svc("CharacterService") })
	AdminRun.bind({ chase = svc("ChaseService"), data = svc("DataService"), shop = svc("ShopService"), police = svc("PoliceService"), net = Net })
	AdminDrop.bind({ vehicle = svc("VehicleService"), data = svc("DataService"), net = Net, set = setAttr })
	AdminEvent.bind({
		chase = svc("ChaseService"), data = svc("DataService"), shop = svc("ShopService"), police = svc("PoliceService"),
		arrest = svc("ArrestService"), freeze = Freeze, drop = AdminDrop, net = Net, set = setAttr,
	})
	-- RING RUN 2026-11-27: the third event (its rings from SkydiveService's own judge: SkydiveService.watch)
	AdminSky.bind({
		skydive = svc("SkydiveService"), data = svc("DataService"), shop = svc("ShopService"), chase = svc("ChaseService"), net = Net, set = setAttr,
	})
	-- (the MONEY RUN's count: this server's last pick-ups are written as it closes, a few seconds at most)
	pcall(function()
		game:BindToClose(function()
			AdminEvent.closing()
		end)
	end)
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
			drop = AdminDrop,
			event = AdminEvent,
			sky = AdminSky, -- RING RUN 2026-11-27
			seen = seen,
			state = function()
				return { cine = activeCine, refused = Service.refused, kit = kitN, log = sync.log }
			end,
			-- as a server that opened just now: nothing seen, the state row read
			lateServer = function()
				table.clear(seen)
				boostStamp, countdownStamp = 0, 0
				countdownKey = { stamp = 0, id = "" }
				sync:debugPoll()
			end,
			command = onCommand,
		}
	end
end

return Service
