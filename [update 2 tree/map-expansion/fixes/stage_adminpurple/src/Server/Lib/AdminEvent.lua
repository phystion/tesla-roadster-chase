--!strict
-- AdminEvent: Admin Abuse's MONEY RUN on this server (2026-11-13; every number and the user's words: Shared/AdminAbuse/EventConfig;
-- the rules as plain functions: Shared/AdminAbuse/EventRules). Modelled on the last event's Lib/AdminRun.
--
-- THE EVENT is { id, from, untilT }: the same three on every server (AdminAbuseService hands them over from the PLAY / START packet),
-- so it begins and ends at one server time everywhere, whenever a server heard of it or a player joined.
-- A PLAYER (a "member" here, once their profile has loaded) goes through:
--   1. THEIR FILM, when the event opens with one (start's opts.film) and they have not seen it (profile.adminEvent.film):
--        "wide"  this server shows it to everyone present (the PLAY's own path: AdminAbuseService tells filmWide); their client
--                answers "freeze" (it plays: saved as seen), "skip" (it sits out: not seen, their own one later) or "done"
--        "late"  their own one: ordered once they are in the world (their client's word, EventReady) by the player attribute
--                EventCine = the event's id, saved as seen at the order; the chase hold (Lib/AdminFreeze) from the order, the whole
--                hold from their "freeze", let go on "done" / "skip", when they leave, when the event ends, on the admin's film
--                STOP, and by itself at the film's real length + Film.Grace. A client that sits it out is asked again (Film.Tries).
--        "done"  seen, or none to show (no film, stopped, their save is a temporary one, too little of the event left)
--      Nothing here follows packets: a state row read again changes nothing (start with the id that is on is a no-op, a player's
--      film is decided by their saved record), so no film ever plays twice.
--   2. THE EVENT, from `from` on, while they are in the world (their client's word, at most ReadyStale s old), not in the tutorial,
--      not in a race lobby or race (player attribute AdminEvent = true while it is on for them):
--        * a chase of the event's whenever they have none (ChaseService:startChase; ChaseService.override gives the event's table,
--          chained with the missions' and the last event's): a GO. A chase of their own that was on becomes the event's; a quest's
--          chase is left alone. The cops play by EventRules.difficulty: the stage = this go's time in whole StageEvery steps.
--        * the own timer = real seconds since the go began (player attribute EventGo = that server time): it never stops.
--        * caught (their chase is over): ChaseService took the stage's fine once; the go is over, the timer 0:00, and the next
--          chase starts by itself Restart s later (a new go: the gentle opening again). No film.
--        * own marks (EventConfig.Own): paid when a go reaches them and they aren't being arrested, once per event (rec.own).
--        * shared marks (EventConfig.Shared): paid to everyone in the event as the count reaches them, and to anyone who comes
--          into it later (rec.shared). The count: Lib/EventTally.
--        * bags (Lib/AdminDrop's supply): one every Bags.Every s for each player in the event here; a bag taken pays its cash and
--          adds 1 to the count (onBag).
-- THE END (its time, or the panel's STOP): the bags vanish, every chase it started ends with no fine (an arrest already locked in
-- runs out on a no-fine table), every film hold is let go, each player who was in it gets their results ("eventOver"), and for
-- Settle s this server still reads the count: a shared mark the last pick-ups of other servers reach is paid to the players who
-- were in the event here at its end ("eventLate").
-- SAVED: profile.adminEvent = { id, from, film, own, shared, bags, cash, best }: marks are written there BEFORE their reward is
-- given, in the same step, so a rejoin or another server never pays one twice.
-- Player attributes (only on change): AdminEvent, EventGo, EventOwn, EventShared, EventBags, EventCash, EventBest, EventCine.
-- State attributes (AdminAbuseState, through bind's set): EventId ("" = none), EventFrom, EventUntil, EventFilm, EventTotal.
--   Event.bind({ chase =, data =, shop =, police =, arrest =, freeze =, drop =, net =, set = function(name, value) end })
--   Event.start(id, from, untilT, { film = name?, filmSeconds = its real length }) / Event.stop() / Event.active() / Event.id()
--   Event.join(player) / Event.leave(player) / Event.ready(player, on)
--   Event.filmWide(filmId, stop) / Event.filmSaid(player, what, filmId) -> boolean / Event.filmStop()
--   Event.difficultyFor(player) -> (d, name)?      (ChaseService.override)
--   Event.isIn(player) -> boolean / Event.inList() -> { Player } / Event.onBag(player, bag)     (the supply)
--   Event.closing()                                (the server is closing: the last pick-ups written)
--   Event.state(player) / Event.debug() / Event.step(dt)     (tests)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local E = require(AA:WaitForChild("EventConfig"))
local Rules = require(AA:WaitForChild("EventRules"))
local RunRules = require(AA:WaitForChild("RunRules"))
local CC = require(Shared:WaitForChild("ChaseConfig"))
local Tally = require(script.Parent:WaitForChild("EventTally"))

local Event = {}

type Member = {
	rec: any, -- their saved record of this event (a table inside their profile)
	ready: boolean, -- their client's word: in the world and free
	readyAt: number, -- Event.clock() of that word
	film: string?, -- nil = none offered yet | "wide" | "late" | "done"
	filmId: string?, -- the film's own id (what their client answers with)
	filmStop: number?, -- server time its hold ends at the latest
	frozen: boolean, -- their client's screen went black for it
	tries: number, -- late films ordered
	orderAt: number?, -- Event.clock() their last order ended unseen (a pause before the next)
	go: number?, -- server time this go began
	power: number,
	powerAt: number,
	starting: boolean, -- inside the event's own startChase (the override answers for a go about to begin)
	caught: boolean?, -- their last go ended by a catch: KEEP RUNNING! as the next one begins
	fined: boolean?, -- caught once in this event already: no more fines (EventConfig.FineOnce)
	stunt: number, -- s in a row on a stunt piece (StuntPause)
	inIt: boolean, -- in the event right now
	wasIn: boolean, -- has been in it on this server
	written: { [string]: any },
}

local S: any = {}
local current: any = nil -- { id, from, untilT, film, filmSeconds, filmStopped, wideId, wideStop, total, reached, bags }
local members: { [Player]: Member } = {}
local froze: { [Player]: string } = {} -- the film (its id) each player's client last went black for
local said: { [Player]: { on: boolean, at: number } } = {} -- each client's last word "in the world" (kept for one whose profile is still loading)
local wrap: { [Player]: number } = {} -- after the end: a chase an arrest had locked in runs out with no fine (Event.clock() it began)
local settle: any = nil -- after the end: { id, tally, untilC, roster = { [Player]: Member }, reached }
local tally: any = nil
local conn: RBXScriptConnection? = nil
local acc = 0

local ATTRS = { "AdminEvent", "EventGo", "EventOwn", "EventShared", "EventBags", "EventCash", "EventBest", "EventCine" }

Event.now = function(): number
	return workspace:GetServerTimeNow()
end
Event.clock = os.clock -- (tests put fakes here)
Event.spawn = task.spawn
Event.newTally = function(id: string, from: number?, untilT: number?): any
	-- (with the catch-up, EventConfig.CatchUp: the bar fills by the event's end whatever was picked up)
	local boost = if from and untilT and E.CatchUp then { from = from, untilT = untilT, goal = E.goal(), cfg = E.CatchUp } else nil
	return Tally.new({ id = id, cfg = E.Count, boost = boost })
end
-- A notice on that player's screen (Lib/Notices -> UI/Notice); nothing where there is no Notices (tests).
local function tell(player: Player, key: string)
	pcall(function()
		require((script.Parent :: any).Notices).tell(player, key)
	end)
end
-- A save that is kept: a loaded profile on a live server, any profile in Studio. A temporary session (the load failed, or the save
-- is open elsewhere) says nothing about what its player has seen: no film for them.
Event.persistent = function(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	local D = S.data
	local ok, v = pcall(function()
		return D and D.isPersistent and D:isPersistent(player)
	end)
	return ok and v == true
end

local function put(player: Player, m: Member, name: string, value: any)
	if m.written[name] ~= value then
		m.written[name] = value
		player:SetAttribute(name, value)
	end
end

local function clear(player: Player, m: Member)
	for _, name in ATTRS do
		if m.written[name] ~= nil then
			m.written[name] = nil
			player:SetAttribute(name, nil)
		end
	end
end

local function profileOf(player: Player): any
	local D = S.data
	local ok, p = pcall(function()
		return D and D:get(player)
	end)
	return if ok and type(p) == "table" then p else nil
end

local function powerOf(player: Player): number
	local D = S.data
	local ok, stats = pcall(function()
		return D and D.stats and D:stats(player)
	end)
	return if ok then RunRules.power(stats) else 0
end

local function cuffed(player: Player): boolean
	return player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil
end

-- In the world and free, as far as the server can tell: their client's word (not an old one), no tutorial, no race lobby or race.
local function worldOk(player: Player, m: Member, clock: number): boolean
	return m.ready
		and clock - m.readyAt <= E.ReadyStale
		and player:GetAttribute("TutorialActive") ~= true
		and player:GetAttribute("RaceState") == nil
end

---------------------------------------------------------------------------------------------
-- The chase
---------------------------------------------------------------------------------------------
-- The chase the event started, ended (no fine: nothing is settled). An officer only on his way is called off first. false = it
-- couldn't be ended (an arrest is locked in): that one runs out on a no-fine table (wrap).
local function endChase(player: Player): boolean
	local C = S.chase
	if not C then
		return true
	end
	local d = C:difficultyOf(player)
	if not (d and d.AdminEvent) then
		return true
	end
	if S.arrest and S.arrest.cancel then
		pcall(S.arrest.cancel, S.arrest, player)
	end
	pcall(C.setMode, C, player, "None", true)
	local after = C:difficultyOf(player)
	return not (after and after.AdminEvent)
end

local function openGo(player: Player, m: Member, now: number)
	m.go = now
	m.stunt = 0
	put(player, m, "EventGo", now)
end

local function closeGo(player: Player, m: Member, now: number)
	local go = m.go
	if not go then
		return
	end
	m.go = nil
	local lasted = math.max(0, math.floor(now - go))
	if lasted > m.rec.best then
		m.rec.best = lasted
	end
	put(player, m, "EventGo", nil)
	put(player, m, "EventBest", m.rec.best)
end

---------------------------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------------------------
local function own(profile: any, slot: string, id: string)
	profile.owned = if type(profile.owned) == "table" then profile.owned else {}
	profile.owned[slot] = if type(profile.owned[slot]) == "table" then profile.owned[slot] else {}
	profile.owned[slot][id] = true
end

-- One mark's reward into their profile (the mark itself is written in the record before this is called).
local function grant(player: Player, mark: any)
	local profile = profileOf(player)
	if not profile then
		return
	end
	if mark.paint then
		own(profile, E.PaintSlot, E.PaintId)
	end
	if mark.wing then
		own(profile, E.WingSlot, E.WingId)
	end
	if mark.boost then
		own(profile, E.BoostSlot, E.BoostId)
	end
	if mark.trail then -- ADMIN RED 2026-11-28: the shared bar's last reward, the Admin Red trail
		own(profile, E.TrailSlot, E.TrailId)
	end
	if mark.crate and S.shop and S.shop.giveCrate then
		pcall(S.shop.giveCrate, S.shop, player, mark.crate, 1)
	end
	if mark.cash and mark.cash > 0 and S.data then
		pcall(S.data.addCash, S.data, player, mark.cash, "Money run") -- (it pushes the profile)
	end
end

local function payOwn(player: Player, m: Member, upTo: number)
	local from = m.rec.own + 1
	for i = from, upTo do
		m.rec.own = i -- (first: whatever comes after, this mark is never paid again)
		grant(player, E.Own.Marks[i])
	end
	if S.data then
		pcall(S.data.push, S.data, player)
	end
	put(player, m, "EventOwn", m.rec.own)
	if S.net then
		pcall(S.net.fire, player, "AdminAbuse", "eventPaid", { kind = "own", from = from, to = upTo })
	end
end

local function payShared(player: Player, m: Member, upTo: number, late: boolean?)
	local from = m.rec.shared + 1
	for i = from, upTo do
		m.rec.shared = i
		grant(player, E.Shared.Marks[i])
	end
	if S.data then
		pcall(S.data.push, S.data, player)
	end
	put(player, m, "EventShared", m.rec.shared)
	if S.net then
		pcall(S.net.fire, player, "AdminAbuse", if late then "eventLate" else "eventPaid", { kind = "shared", from = from, to = upTo })
	end
end

---------------------------------------------------------------------------------------------
-- The film
---------------------------------------------------------------------------------------------
-- Their film is over for the server. seen: it counts as seen (never again); else it was sat out (their own one, another time).
local function endFilm(player: Player, m: Member, seen: boolean)
	if m.film ~= "wide" and m.film ~= "late" then
		return
	end
	local late = m.film == "late"
	m.film = if seen then "done" else nil
	m.filmStop = nil
	m.frozen = false
	if seen then
		m.rec.film = true
	elseif late then
		m.rec.film = nil -- (ordered, but their client never showed it)
		m.orderAt = Event.clock()
	end
	if late then
		-- its own hold, always let go; the order is withdrawn (a client still showing it stops)
		if S.freeze then
			pcall(S.freeze.release, player)
		end
		put(player, m, "EventCine", nil)
	end
end

-- This player's film, each look: its own time limit; the order of a late one.
local function stepFilm(player: Player, m: Member, cur: any, now: number, clock: number)
	if m.film == "done" then
		return
	end
	if m.film == "wide" or m.film == "late" then
		if now >= (m.filmStop or 0) then
			-- their client never said it's done: let go, and into the event (seen: never again)
			endFilm(player, m, true)
		elseif m.film == "late" and S.freeze then
			-- (kept up: the end of a server-wide film lets every hold on the server go; a hold asked for again changes nothing)
			pcall(if m.frozen then S.freeze.hold else S.freeze.holdChase, player)
		end
		return
	end
	-- none offered yet
	if not cur.film or cur.filmStopped then
		m.film = "done"
		return
	end
	if not worldOk(player, m, clock) then
		return -- (the menu, the garage, the tutorial, a race: when they are back in the world)
	end
	if cur.untilT - now < cur.filmSeconds + E.Film.MinLeft or m.tries >= E.Film.Tries then
		m.film = "done" -- too little of the event left for it, or their client keeps sitting it out: straight in
		return
	end
	if m.orderAt and clock - m.orderAt < E.Film.Retry then
		return
	end
	-- THE ORDER: saved as seen from here (a disconnect mid-film never replays it)
	m.rec.film = true
	m.film = "late"
	m.filmId = cur.id
	m.filmStop = now + cur.filmSeconds + E.Film.Grace
	m.frozen = false
	m.tries += 1
	if S.freeze then
		pcall(S.freeze.holdChase, player) -- (nobody is arrested from here on)
	end
	put(player, m, "EventCine", cur.id)
end

-- AdminAbuseService: this server shows the event's film to everyone present (the PLAY heard in time), until `stop` at the latest.
-- filmId: that film's own id (a twin press's film can open a newer press's event).
function Event.filmWide(filmId: string, stop: number)
	local cur = current
	if not cur then
		return
	end
	cur.wideId, cur.wideStop = filmId, stop
	for player, m in members do
		if m.film == nil then
			m.film = "wide"
			m.filmId = filmId
			m.filmStop = stop
			m.frozen = froze[player] == filmId
			if m.frozen then
				m.rec.film = true
			end
		end
	end
end

-- A client about its film: "freeze" (its screen is black: it plays), "done", "skip". -> true: their own (late) film is on and the
-- caller holds them for it (freeze), or the word was taken (done / skip).
function Event.filmSaid(player: Player, what: string, filmId: string): boolean
	local cur = current
	if not cur then
		return false
	end
	if what == "freeze" and (filmId == cur.id or filmId == cur.wideId) then
		froze[player] = filmId -- (kept for a player whose profile, or whose event, comes a moment later)
	end
	local m = members[player]
	if not m or (m.film ~= "wide" and m.film ~= "late") or m.filmId ~= filmId then
		return false
	end
	if what == "freeze" then
		if Event.now() >= (m.filmStop or 0) then
			return false
		end
		m.frozen = true
		m.rec.film = true -- their film has started: never again, on any server
		return m.film == "late"
	elseif what == "done" or what == "skip" then
		endFilm(player, m, m.frozen) -- (seen if it had started; sat out: not seen)
		return true
	end
	return false
end

-- The admin's film STOP: films in progress end, nobody gets one from this PLAY any more; the event goes on.
function Event.filmStop()
	local cur = current
	if not cur or cur.filmStopped then
		return
	end
	cur.filmStopped = true
	if S.set then
		S.set("EventFilm", "")
	end
	for player, m in members do
		if m.film == "wide" or m.film == "late" then
			endFilm(player, m, true)
		end
		m.film = "done"
	end
end

---------------------------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------------------------
function Event.join(player: Player)
	local cur = current
	if not cur or members[player] then
		return
	end
	local profile = profileOf(player)
	if not profile then
		return -- (not loaded yet: the loop asks again)
	end
	local rec = Rules.record(profile, cur.id, cur.from)
	if not rec then
		return -- (their record is a newer event's: this server is behind and leaves it alone)
	end
	local m: Member = {
		rec = rec, ready = false, readyAt = -math.huge, film = nil, filmId = nil, filmStop = nil, frozen = false, tries = 0, orderAt = nil,
		go = nil, power = powerOf(player), powerAt = Event.clock(), starting = false, stunt = 0, inIt = false, wasIn = false, written = {},
	}
	local word = said[player]
	if word then
		m.ready, m.readyAt = word.on, word.at
	end
	local did = froze[player]
	if did ~= nil and (did == cur.id or did == cur.wideId) then
		rec.film = true -- (their client went black for this film before their profile, or this event, was here)
	end
	if cur.wideId and did == cur.wideId and Event.now() < (cur.wideStop or 0) then
		m.film, m.filmId, m.filmStop, m.frozen = "wide", cur.wideId, cur.wideStop, true -- (still watching it)
	elseif rec.film or not cur.film or cur.filmStopped or not Event.persistent(player) then
		m.film = "done"
	end
	members[player] = m
	put(player, m, "EventOwn", rec.own)
	put(player, m, "EventShared", rec.shared)
	put(player, m, "EventBags", rec.bags)
	put(player, m, "EventCash", rec.cash)
	put(player, m, "EventBest", rec.best)
end

function Event.leave(player: Player)
	froze[player] = nil
	said[player] = nil
	wrap[player] = nil
	if settle then
		settle.roster[player] = nil
	end
	local m = members[player]
	if not m then
		return
	end
	members[player] = nil
	endFilm(player, m, true)
	if m.go then
		closeGo(player, m, Event.now())
	end
	endChase(player) -- (no fine: nothing is settled, and the event's table takes none from a player who leaves)
	clear(player, m)
end

-- Their client: in the world and free to be chased (on), or not (the garage, a menu, a film).
function Event.ready(player: Player, on: boolean)
	local at = Event.clock()
	said[player] = { on = on == true, at = at }
	local m = members[player]
	if m then
		m.ready = on == true
		m.readyAt = at
	end
end

function Event.isIn(player: Player): boolean
	local m = members[player]
	return m ~= nil and m.inIt
end

function Event.inList(): { Player }
	local out = {}
	for player, m in members do
		if m.inIt and player.Parent then
			table.insert(out, player)
		end
	end
	return out
end

-- The supply: this player took a bag (its cash is paid already).
function Event.onBag(player: Player, bag: any)
	local m = members[player]
	if not m or not current then
		return
	end
	m.rec.bags += 1
	m.rec.cash += math.max(0, math.floor(tonumber(bag and bag.value) or 0))
	if tally then
		tally:add(1)
	end
	put(player, m, "EventBags", m.rec.bags)
	put(player, m, "EventCash", m.rec.cash)
end

---------------------------------------------------------------------------------------------
-- The end
---------------------------------------------------------------------------------------------
local function endSettle()
	local s = settle
	if not s then
		return
	end
	settle = nil
	Event.spawn(function()
		s.tally:close() -- (the loops end; what this server still had to add is written)
	end)
end

local function finish(why: string)
	local cur = current
	if not cur then
		return
	end
	current = nil
	if S.drop and S.drop.supplyStop then
		pcall(S.drop.supplyStop) -- the bags vanish
	end
	local total = if tally then tally:total() else cur.total
	local roster: { [Player]: Member } = {}
	local now = Event.now()
	for player, m in members do
		endFilm(player, m, true)
		if m.go then
			closeGo(player, m, now)
		end
		if not endChase(player) then
			wrap[player] = Event.clock()
		end
		if m.wasIn and player.Parent then
			if S.net then
				pcall(S.net.fire, player, "AdminAbuse", "eventOver", {
					id = cur.id, why = why, bags = m.rec.bags, cash = m.rec.cash, own = m.rec.own, shared = m.rec.shared, best = m.rec.best,
					total = total, goal = E.goal(),
				})
			end
			if m.inIt then
				roster[player] = m
			end
		end
		clear(player, m)
	end
	table.clear(members)
	if S.set then
		S.set("EventId", "")
		S.set("EventFrom", 0)
		S.set("EventUntil", 0)
		S.set("EventFilm", "")
	end
	local t = tally
	tally = nil
	if t then
		t:flushSoon() -- this server's last pick-ups, now
		settle = { id = cur.id, tally = t, untilC = Event.clock() + E.Settle, roster = roster, reached = cur.reached }
	end
end

---------------------------------------------------------------------------------------------
-- The loop
---------------------------------------------------------------------------------------------
local function stepPlayer(player: Player, m: Member, cur: any, now: number, clock: number, dt: number, started: boolean)
	stepFilm(player, m, cur, now, clock)
	local on = started and m.film == "done"
	put(player, m, "AdminEvent", if on then true else nil)
	local inIt = on and worldOk(player, m, clock)
	m.inIt = inIt
	if not on then
		return
	end
	if inIt then
		m.wasIn = true
		-- the shared marks reached, theirs once (also for a player who comes into the event after one was reached)
		if m.rec.shared < cur.reached then
			payShared(player, m, cur.reached)
		end
	end
	local C = S.chase
	if not C then
		return
	end
	local heat = C:heatOf(player)
	local d = if heat > 0 then C:difficultyOf(player) else nil
	local held = cuffed(player)
	if m.go then
		if heat <= 0 then
			-- their chase is over: caught (ChaseService took the fine, once). The go is over; the next starts by itself
			closeGo(player, m, now)
			m.caught = true
			m.fined = true
		elseif d and (d.MissionChase or d.AdminRun) then
			closeGo(player, m, now) -- (a quest's chase took over: its own rules)
		end
	end
	if inIt and not m.go then
		if heat <= 0 then
			if not held then
				if clock - m.powerAt > 5 then
					m.power, m.powerAt = powerOf(player), clock
				end
				m.starting = true
				local ok, began = pcall(C.startChase, C, player, "Normal")
				m.starting = false
				if ok and began then
					openGo(player, m, now)
					-- (2026-11-14, user: "if a player gets caught and the police starts again, make it say Keep Running! somewhere")
					if m.caught then
						m.caught = nil
						tell(player, "keepRunning")
					end
				end
			end
		elseif d and not d.MissionChase and not d.AdminRun then
			-- a chase of their own was on: the event's from here (ChaseService takes the event's table on its next look)
			openGo(player, m, now)
		end
	end
	local go = m.go
	if go then
		local P = S.police
		if E.StuntPause.on and P and P.isStuntAt then
			local body = C:bodyOf(player)
			local onStunt = body ~= nil and P:isStuntAt(body.Position) == true
			m.stunt = if onStunt then m.stunt + dt else 0
			if m.stunt > E.StuntPause.grace then
				go += dt -- (the timer waits: the go began that much later)
				m.go = go
				put(player, m, "EventGo", go)
			end
		end
		if inIt and not held then
			local passed = Rules.ownPassed(now - go)
			if passed > m.rec.own then
				payOwn(player, m, passed)
			end
		end
	end
end

local function step(dt: number)
	local now, clock = Event.now(), Event.clock()
	-- after the end: arrests that were locked in, the last of the count
	for player, since in wrap do
		local C = S.chase
		local d = if C then C:difficultyOf(player) else nil
		if not player.Parent or not (d and d.AdminEvent) or clock - since > 30 then
			wrap[player] = nil
		end
	end
	local st = settle
	if st then
		local reached = Rules.sharedPassed(st.tally:total())
		if reached > st.reached then
			st.reached = reached
			for player, m in st.roster do
				if player.Parent and m.rec.shared < reached and profileOf(player) then
					payShared(player, m, reached, true)
				end
			end
		end
		if clock >= st.untilC then
			endSettle()
		end
	end
	local cur = current
	if not cur then
		if settle == nil and next(wrap) == nil and conn then
			conn:Disconnect()
			conn = nil
		end
		return
	end
	if now >= cur.untilT then
		finish("time")
		return
	end
	local started = now >= cur.from
	if started and not cur.bags then
		cur.bags = true
		if S.drop and S.drop.supply then
			S.drop.supply({
				id = cur.id, from = cur.from, untilT = cur.untilT, every = E.Bags.Every, maxLive = E.Bags.MaxLive, life = E.Bags.Life,
				perStep = E.Bags.PerStep, players = Event.inList, roll = Rules.bag, allow = Event.isIn, onTake = Event.onBag,
				tries = E.Bags.NearTries,
			})
		end
	end
	-- the count, as this server knows it
	if tally then
		local total = tally:total()
		if total ~= cur.total then
			cur.total = total
			if S.set then
				S.set("EventTotal", total)
			end
		end
		local reached = Rules.sharedPassed(total)
		if reached > cur.reached then
			cur.reached = reached
		end
	end
	for _, player in Players:GetPlayers() do
		local m = members[player]
		if not m then
			Event.join(player) -- (their profile may have loaded since)
			m = members[player]
		end
		if m then
			stepPlayer(player, m, cur, now, clock, dt, started)
		end
	end
	for player in members do
		if not player.Parent then
			Event.leave(player)
		end
	end
end

local function ensureLoop()
	if conn then
		return
	end
	acc = 0
	conn = RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= E.Tick then
			local d = acc
			acc = 0
			local ok, err = pcall(step, d)
			if not ok then
				warn("[AdminEvent] " .. tostring(err))
			end
		end
	end)
end

---------------------------------------------------------------------------------------------

function Event.bind(services: any)
	S = services
	if S.chase then
		-- chained, as the last event's and the missions': whichever binds last asks its own first, then the one that was there
		local prev = S.chase.override
		S.chase.override = function(player: Player)
			local d, name = Event.difficultyFor(player)
			if d then
				return d, name
			end
			if type(prev) == "function" then
				return prev(player)
			end
			return nil, nil
		end
	end
end

function Event.active(): boolean
	return current ~= nil and Event.now() < current.untilT
end

function Event.id(): string?
	return if current then current.id else nil
end

-- opts.film: the name of the film that opens it (none = no film: START, a place without it, a film STOP since);
-- opts.filmSeconds: how long that film really runs.
function Event.start(id: string, from: number, untilT: number, opts: any?)
	if current and current.id == id then
		return -- (the same PLAY or START again: a row read again, the same packet by another path)
	end
	if untilT <= Event.now() then
		return -- (its time is over: never over the one that is on)
	end
	if current then
		finish("replaced")
	end
	endSettle() -- (the last event's late count ends here)
	local film = opts and opts.film
	local seconds = tonumber(opts and opts.filmSeconds) or 0
	if type(film) ~= "string" or film == "" or seconds <= 0 then
		film, seconds = nil, 0
	end
	current = {
		id = id, from = from, untilT = untilT, film = film, filmSeconds = seconds, filmStopped = false, wideId = nil, wideStop = nil,
		total = 0, reached = 0, bags = false,
	}
	tally = Event.newTally(id, from, untilT)
	tally:start()
	if S.set then
		S.set("EventFrom", from)
		S.set("EventUntil", untilT)
		S.set("EventFilm", film or "")
		S.set("EventTotal", 0)
		S.set("EventId", id) -- (last: clients act on it)
	end
	for _, player in Players:GetPlayers() do
		Event.join(player)
	end
	ensureLoop()
end

function Event.stop()
	finish("stop")
end

-- ChaseService.override: the event's table for a player in a go (or whose go is just starting); the no-fine one for a chase the
-- event's end couldn't end; nil = not the event's business.
function Event.difficultyFor(player: Player): (any, string?)
	if wrap[player] then
		local C = S.chase
		local d = if C then C:difficultyOf(player) else nil
		if d and d.AdminEvent then
			return Rules.free(d), nil
		end
		return nil, nil
	end
	local m = members[player]
	if not m or not current then
		return nil, nil
	end
	-- (EventConfig.FineOnce: caught once already = the same table with no fine)
	local once = E.FineOnce == true and m.fined == true
	if m.starting then
		local d0 = Rules.difficulty(CC, 0, m.power, 0)
		return if once then Rules.free(d0) else d0
	end
	local go = m.go
	if not go then
		return nil, nil
	end
	local t = math.max(0, Event.now() - go)
	local d = Rules.difficulty(CC, Rules.stageAt(t), m.power, t)
	return if once then Rules.free(d) else d
end

-- The server is closing: this server's last pick-ups into the count (yields a few seconds at most).
function Event.closing()
	local t = tally or (settle and settle.tally)
	if t then
		t:close()
	end
end

function Event.state(player: Player): any
	local m = members[player]
	if not m then
		return nil
	end
	return {
		film = m.film, filmId = m.filmId, frozen = m.frozen, tries = m.tries, ready = m.ready, inIt = m.inIt, wasIn = m.wasIn, go = m.go,
		stage = if m.go then Rules.stageAt(Event.now() - m.go) else 0, power = m.power, rec = m.rec,
	}
end

function Event.debug(): any
	return { current = current, tally = tally, settle = settle, wrap = wrap, members = members, froze = froze }
end

Event.step = step -- (tests drive it by hand)

return Event
