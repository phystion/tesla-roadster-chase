--!strict
-- AdminSky: Admin Abuse's RING RUN on this server (RING RUN 2026-11-27; contract [update 2 tree/map-expansion/contracts/
-- A2b_ring_run_build.md, design reports/A2_design.md 1.3; every number and the user's words: Shared/AdminAbuse/SkyConfig).
-- Modelled on Lib/AdminEvent (MONEY RUN), which stays as it is: the same members loop and once-only film rule, no chase, no
-- bags, no cross-server count.
--
-- THE EVENT is { id, from, untilT, cut, press, by, goal }: the same on every server (AdminAbuseService hands them over from the
-- Sky packet), so it begins and ends at one server time everywhere.
-- A PLAYER (a "member" once their profile has loaded) goes through:
--   1. THEIR FILM, ordered once they are FREE: in the world by their client's word (EventReady, at most ReadyStale s old), not in
--      the tutorial, a race lobby or a race, no police chase (Heat 0), not cuffed or being arrested, no other story quest
--      (MissionId nil or LEAP OF FAITH). The order: profile.adminSky.film = true FIRST (saved: never twice, on any server), the
--      parachute lent, then SkydiveService:intro(player, "event", nil, cut). Refused: film = nil again and the lent parachute
--      back, asked again Film.Retry s later, Film.Tries times at most; after that (or with less than the film + Film.MinLeft
--      left, or a film already seen): in the event with no film. A player already in a skydive: film = true, no film.
--   2. IN THE EVENT (inIt) from their film's order on, to the event's end: player attribute SkyEvent = true (ChaseService
--      starts no chase and takes no police pick meanwhile), SkyRings / SkyPaid (on change only), the parachute lent
--      (SkydiveService:lend). Every ring SkydiveService's own judge counts (its watcher: "ring") before `untilT` adds 1 to
--      profile.adminSky.rings; each mark reached (SkyConfig.marksPassed with the event's goal) is written (rec.paid = i) BEFORE
--      its reward is given (cash, a crate, the SKY RING rims), then the profile pushed, then Net "AdminAbuse" "skyPaid"
--      { from, to }. "bail" (a dive begins) = dives + 1 and this dive's count 0; "land" / "putback" = best = max(best, it).
-- THE END (finish: "time" | "stop" | "replaced"): every member's lent parachute back and SkyEvent / SkyRings / SkyPaid cleared;
-- one who was in it gets Net "AdminAbuse" "skyOver" { id, why, rings, paid, best, dives, goal }; on "stop" only, an intro of
-- the event's own ("event" / "again") that has not reached its dive is called off (SkydiveService.endIntro "stopped": the car
-- put back where it stood, the player in it if they were). A dive in the air goes on as a normal dive (its rings no longer
-- count). Then the state attributes are cleared, SkyId first.
-- SAVED: profile.adminSky = { id, from, film, rings, paid, best, dives } (SkyConfig.record; DataService keeps the field as stored).
-- State attributes (AdminAbuseState, through bind's set): SkyId ("" = none; written last), SkyFrom, SkyUntil, SkyCut, SkyGoal,
-- SkyPress, SkyBy.
--   Sky.bind({ skydive =, data =, shop =, chase =, net =, set = function(name, value) end })
--   Sky.start(id, from, untilT, { cut, press, by }) / Sky.stop() / Sky.active() / Sky.id()
--   Sky.join(player) / Sky.leave(player) / Sky.ready(player, on)
--   Sky.againOk(player) -> boolean                  (SkydiveService.againCheck: DIVE AGAIN)
--   Sky.onDive(player, kind, data)                  (SkydiveService.watch)
--   Sky.isIn(player) -> boolean / Sky.state(player) / Sky.debug() / Sky.step(dt)     (tests)
-- V5 2026-11-28 (GLIDERS; design [update 2 tree/map-expansion/reports/V5_design.md G6 / R8; report reports/V5_S.md):
--   * NO LENT PARACHUTE ANY MORE (lend and its five calls are gone): a member without a glider is GIVEN CLASSIC for good
--     (SkydiveService:give(player, "Classic", "event"): saved, equipped, Net "AdminAbuse" "skyGlider"), before their film's
--     order and, for a member put straight in with no film, on their first step in the event.
--   * THE GOAL IS 20 (SkyConfig.goal()); a ring count pays only the ring marks (1 .. SkyConfig.ringMarks() = 9: 2 .. 18
--     rings); THE LANDING MARK (SkyConfig.landMark() = 10) is paid by "land" (an islet landing: SkydiveService.landIslet) with
--     rec.rings >= goal and the ring marks paid: rec.paid = 10 written FIRST, then the ADMIN GLIDER (equipped only when none is)
--     and the SKY RING rims while Marks[10].rims, pushed, Net "skyPaid" { from = 10, to = 10 }. "putback" keeps the count.
--   * LATE LANDERS: at the end (any why), a member in an intro or a dive (SkydiveService:isDiving) with the goal reached and
--     the landing not paid is kept in `late` (their SkyEvent / SkyRings / SkyPaid stay): their "land" pays mark 10, then
--     "skyOver"; a "putback" or a leave: "skyOver" with what they have; at most SkydiveConfig.Judge.MaxTime s. Rings after
--     untilT never count. "skyOver" carries `glider` (the landing's glider id) once the landing is paid.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local K = require(AA:WaitForChild("SkyConfig"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))

local Sky = {}

type Member = {
	rec: any, -- their saved record of this event (profile.adminSky)
	ready: boolean, -- their client's word: in the world and free
	readyAt: number, -- Sky.clock() of that word
	film: string?, -- nil = none ordered yet | "ordered" | "done" (none to come)
	tries: number, -- orders refused
	orderAt: number?, -- Sky.clock() of the last refused order
	inIt: boolean, -- in the event (their film ordered, or none to come)
	wasIn: boolean,
	dive: number, -- this dive's rings counted for the event
	written: { [string]: any },
}

local S: any = {}
local current: any = nil -- { id, from, untilT, cut, press, by, goal }
local members: { [Player]: Member } = {}
-- V5 2026-11-28: members whose dive was under way at the end with the goal reached and the landing not paid
type Late = { m: Member, rec: any, goal: number, id: string, from: number, untilT: number, why: string, at: number }
local late: { [Player]: Late } = {}
local said: { [Player]: { on: boolean, at: number } } = {}
local conn: RBXScriptConnection? = nil
local acc = 0
local unwatch: (() -> ())? = nil

local ATTRS = { "SkyEvent", "SkyRings", "SkyPaid" }

Sky.now = function(): number
	return workspace:GetServerTimeNow()
end
Sky.clock = os.clock -- (tests put fakes here)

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

-- V5 2026-11-28 (design G6): a member without a glider gets CLASSIC for good (was: a lent parachute while in the event)
local function giveGlider(player: Player)
	local SD = S.skydive
	if not SD or not SD.owns or not SD.give then
		return
	end
	local okO, has = pcall(SD.owns, SD, player)
	if okO and has ~= true then
		local okG, err = pcall(SD.give, SD, player, "Classic", "event")
		if not okG then
			warn("[AdminSky] glider gift: " .. tostring(err))
		end
	end
end

local function diving(player: Player): boolean
	local SD = S.skydive
	local ok, v = pcall(function()
		return SD and SD.isDiving and SD:isDiving(player)
	end)
	return ok and v == true
end

local function heat(player: Player): number
	local h = tonumber(player:GetAttribute("Heat")) or 0
	local C = S.chase
	if h <= 0 and C and C.heatOf then
		local ok, v = pcall(C.heatOf, C, player)
		h = if ok then tonumber(v) or 0 else 0
	end
	return h
end

-- free for the film: their client's word (in the world, not old), no tutorial, race lobby or race, no chase, no arrest, no
-- other quest
local function free(player: Player, m: Member, clock: number): boolean
	if not m.ready or clock - m.readyAt > K.ReadyStale then
		return false
	end
	if player:GetAttribute("TutorialActive") == true or player:GetAttribute("RaceState") ~= nil then
		return false
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return false
	end
	local mid = player:GetAttribute("MissionId")
	if mid ~= nil and mid ~= SkydiveConfig.Mission.Id then
		return false
	end
	return heat(player) <= 0
end

---------------------------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------------------------
local function own(profile: any, slot: string, id: string)
	profile.owned = if type(profile.owned) == "table" then profile.owned else {}
	profile.owned[slot] = if type(profile.owned[slot]) == "table" then profile.owned[slot] else {}
	profile.owned[slot][id] = true
end

-- One mark's reward (the mark itself is written in the record before this is called).
local function grant(player: Player, mark: any)
	if mark.rims then
		local profile = profileOf(player)
		if profile then
			own(profile, K.RimsSlot, K.RimsId)
		end
	end
	-- V5 2026-11-28: the landing's glider (the ADMIN GLIDER), equipped only when the player has none equipped
	if type(mark.glider) == "string" then
		local profile = profileOf(player)
		if profile then
			local slot = K.GliderSlot or "Glider"
			own(profile, slot, mark.glider)
			profile.equipped = if type(profile.equipped) == "table" then profile.equipped else {}
			local eq = profile.equipped[slot]
			if type(eq) ~= "string" or profile.owned[slot][eq] ~= true then
				profile.equipped[slot] = mark.glider
			end
		end
	end
	if mark.crate and S.shop and S.shop.giveCrate then
		pcall(S.shop.giveCrate, S.shop, player, mark.crate, 1)
	end
	if mark.cash and mark.cash > 0 and S.data and S.data.addCash then
		pcall(S.data.addCash, S.data, player, mark.cash, K.CashReason) -- (it pushes the profile)
	end
end

-- marks rec.paid + 1 .. upTo: each written, then given (AdminEvent.payOwn's order)
local function pay(player: Player, m: Member, upTo: number)
	local from = m.rec.paid + 1
	if upTo < from then
		return
	end
	for i = from, upTo do
		m.rec.paid = i -- (first: whatever comes after, this mark is never paid again, on any server)
		grant(player, K.Marks[i])
	end
	if S.data and S.data.push then
		pcall(S.data.push, S.data, player)
	end
	put(player, m, "SkyPaid", m.rec.paid)
	if S.net then
		pcall(S.net.fire, player, "AdminAbuse", "skyPaid", { from = from, to = upTo })
	end
end

---------------------------------------------------------------------------------------------
-- Players
---------------------------------------------------------------------------------------------
function Sky.join(player: Player)
	local cur = current
	if not cur or members[player] or late[player] then -- (V5 2026-11-28: a late lander of an older event joins once that dive is over)
		return
	end
	local profile = profileOf(player)
	if not profile then
		return -- (not loaded yet: the loop asks again)
	end
	local rec = K.record(profile, cur.id, cur.from)
	if not rec then
		return -- (their record is a newer event's: this server is behind and leaves it alone)
	end
	local m: Member = {
		rec = rec, ready = false, readyAt = -math.huge, film = if rec.film then "done" else nil, tries = 0, orderAt = nil,
		inIt = false, wasIn = false, dive = 0, written = {},
	}
	local word = said[player]
	if word then
		m.ready, m.readyAt = word.on, word.at
	end
	members[player] = m
end

function Sky.leave(player: Player)
	said[player] = nil
	local lt = late[player] -- V5 2026-11-28: a late lander who left: nothing to send, nothing left on them
	if lt then
		late[player] = nil
		clear(player, lt.m)
	end
	local m = members[player]
	if not m then
		return
	end
	members[player] = nil
	clear(player, m)
end

-- Their client: in the world and free (on), or not (the garage, a menu, a film).
function Sky.ready(player: Player, on: boolean)
	local at = Sky.clock()
	said[player] = { on = on == true, at = at }
	local m = members[player]
	if m then
		m.ready = on == true
		m.readyAt = at
	end
end

function Sky.isIn(player: Player): boolean
	local m = members[player]
	return m ~= nil and m.inIt and current ~= nil
end

-- DIVE AGAIN: a player in the event while it is on, with at least Again.MinLeft s of it left
function Sky.againOk(player: Player): boolean
	local cur = current
	local m = members[player]
	if not cur or not m or not m.inIt then
		return false
	end
	local now = Sky.now()
	return now < cur.untilT and cur.untilT - now >= K.Again.MinLeft
end

-- V5 2026-11-28: the ring marks a count has reached (never the landing's: SkyConfig.ringMarks())
local function ringPassed(rings: number, goal: number): number
	return math.min(K.marksPassed(rings, goal), K.ringMarks())
end

-- V5 2026-11-28: THE LANDING MARK: an islet landing with the goal reached pays SkyConfig.landMark() (the ring marks first if a
-- step failed half way). true = paid now.
local function payLanding(player: Player, m: Member, goal: number): boolean
	local land = K.landMark()
	if m.rec.rings < goal or m.rec.paid >= land or not K.Marks[land] then
		return false
	end
	local rp = ringPassed(m.rec.rings, goal)
	if rp > m.rec.paid then
		pay(player, m, rp)
	end
	if m.rec.paid ~= land - 1 then
		return false
	end
	pay(player, m, land)
	return true
end

-- the results' packet: Net "AdminAbuse" "skyOver" (V5 2026-11-28: + glider once the landing is paid)
local function sendOver(player: Player, m: Member, id: string, why: string, goal: number)
	if not player.Parent or not S.net then
		return
	end
	local land = K.landMark()
	local landed = m.rec.paid >= land
	local mark = K.Marks[land]
	pcall(S.net.fire, player, "AdminAbuse", "skyOver", {
		id = id, why = why, rings = m.rec.rings, paid = m.rec.paid, best = m.rec.best, dives = m.rec.dives, goal = goal,
		glider = if landed and mark then mark.glider else nil,
	})
end

-- V5 2026-11-28: a late lander's dive is over (why = "land" | "putback" | "left" | "late"): the results, then nothing left
local function endLate(player: Player, lt: Late)
	late[player] = nil
	sendOver(player, lt.m, lt.id, lt.why, lt.goal)
	clear(player, lt.m)
end

-- SkydiveService.watch: the skydive's own events. Only the judge's "ring" counts, only for a player in the event, only
-- before its end.
-- V5 2026-11-28: a ring pays only the ring marks; "land" pays the landing's mark with the goal reached; a late lander (the
-- event over, their dive under way) is heard here too.
function Sky.onDive(player: Player, kind: string, _data: any?)
	local lt = late[player]
	if lt then
		if kind == "land" then
			payLanding(player, lt.m, lt.goal)
			endLate(player, lt)
		elseif kind == "putback" then
			endLate(player, lt)
		end
		return -- (a late lander's rings never count: the event is over)
	end
	local cur = current
	local m = members[player]
	if not cur or not m or not m.inIt then
		return
	end
	local inTime = Sky.now() < cur.untilT
	if kind == "ring" then
		if not inTime then
			return
		end
		m.rec.rings += 1
		m.dive += 1
		put(player, m, "SkyRings", m.rec.rings)
		local passed = ringPassed(m.rec.rings, cur.goal)
		if passed > m.rec.paid then
			pay(player, m, passed)
		end
	elseif kind == "land" and inTime then
		if m.dive > m.rec.best then
			m.rec.best = m.dive
		end
		m.dive = 0
		payLanding(player, m, cur.goal)
	elseif kind == "bail" then
		m.dive = 0
		if inTime then
			m.rec.dives += 1
		end
	elseif kind == "land" or kind == "putback" then
		if m.dive > m.rec.best then
			m.rec.best = m.dive
		end
		m.dive = 0
	end
end

---------------------------------------------------------------------------------------------
-- The film
---------------------------------------------------------------------------------------------
local function stepFilm(player: Player, m: Member, cur: any, now: number, clock: number)
	if m.film ~= nil then
		return
	end
	if m.rec.film then
		m.film = "done"
		return
	end
	if diving(player) then
		m.rec.film = true -- (up there already: no film, in the event)
		m.film = "done"
		return
	end
	if cur.untilT - now < K.cutSeconds(cur.cut) + K.Film.MinLeft or m.tries >= K.Film.Tries then
		m.film = "done" -- too little of the event left for it, or it was refused too often: straight in
		return
	end
	if not free(player, m, clock) then
		return -- (the menu, the garage, the tutorial, a race, a chase, another quest: when that is over)
	end
	if m.orderAt and clock - m.orderAt < K.Film.Retry then
		return
	end
	-- THE ORDER: saved as seen from here (a disconnect mid-film never replays it). V5 2026-11-28: a player without a glider is
	-- GIVEN CLASSIC first (for good: the intro needs a glider; was a lent parachute)
	giveGlider(player)
	m.rec.film = true
	local SD = S.skydive
	local ok, began = false, false
	if SD and SD.intro then
		ok, began = pcall(SD.intro, SD, player, "event", nil, cur.cut)
	end
	if ok and began == true then
		m.film = "ordered"
		return
	end
	-- refused: not seen, not in yet; asked again later
	m.rec.film = nil
	m.tries += 1
	m.orderAt = clock
	if not ok then
		warn("[AdminSky] film order: " .. tostring(began))
	end
end

---------------------------------------------------------------------------------------------
-- The end
---------------------------------------------------------------------------------------------
local function finish(why: string)
	local cur = current
	if not cur then
		return
	end
	current = nil
	local SD = S.skydive
	local land = K.landMark()
	for player, m in members do
		if why == "stop" and SD and SD.introOf and SD.endIntro then
			local okF, from = pcall(SD.introOf, player)
			if okF and (from == "event" or from == "again") then
				pcall(SD.endIntro, player, "stopped")
			end
		end
		-- V5 2026-11-28: A LATE LANDER (in an intro or a dive, the goal reached, the landing not paid): kept until that dive ends;
		-- their attributes stay; "skyOver" then (Sky.onDive)
		if m.wasIn and player.Parent and m.rec.rings >= cur.goal and m.rec.paid < land and diving(player) then
			late[player] = { m = m, rec = m.rec, goal = cur.goal, id = cur.id, from = cur.from, untilT = cur.untilT, why = why, at = Sky.clock() }
			continue
		end
		if m.wasIn then
			sendOver(player, m, cur.id, why, cur.goal)
		end
		clear(player, m)
	end
	table.clear(members)
	if S.set then
		S.set("SkyId", "") -- (first: clients act on it)
		S.set("SkyFrom", 0)
		S.set("SkyUntil", 0)
		S.set("SkyCut", "")
		S.set("SkyGoal", 0)
		S.set("SkyPress", 0)
		S.set("SkyBy", 0)
	end
end

---------------------------------------------------------------------------------------------
-- The loop
---------------------------------------------------------------------------------------------
local function stepPlayer(player: Player, m: Member, cur: any, now: number, clock: number)
	stepFilm(player, m, cur, now, clock)
	local inIt = m.film ~= nil
	m.inIt = inIt
	if not inIt then
		return
	end
	m.wasIn = true
	put(player, m, "SkyEvent", true)
	put(player, m, "SkyRings", m.rec.rings)
	put(player, m, "SkyPaid", m.rec.paid)
	giveGlider(player) -- V5 2026-11-28: a member put straight in (no film) without a glider gets CLASSIC (was the lent parachute)
	-- (a mark reached but not paid: a step that failed half way; never twice: rec.paid is the saved word)
	-- V5 2026-11-28: the ring marks only (the landing's is paid by "land")
	local passed = ringPassed(m.rec.rings, cur.goal)
	if passed > m.rec.paid then
		pay(player, m, passed)
	end
end

-- V5 2026-11-28: the late landers' clock: a dive no longer under way (a landing the watcher missed) or older than
-- SkydiveConfig.Judge.MaxTime s ends with what they have
local function stepLate(clock: number)
	local maxT = tonumber(SkydiveConfig.Judge and SkydiveConfig.Judge.MaxTime) or 1500
	for player, lt in late do
		if not player.Parent then
			late[player] = nil
		elseif clock - lt.at > maxT or not diving(player) then
			endLate(player, lt)
		end
	end
end

local function step(_dt: number)
	if next(late) ~= nil then -- V5 2026-11-28
		stepLate(Sky.clock())
	end
	local cur = current
	if not cur then
		if conn and next(late) == nil then -- V5 2026-11-28: the loop runs on while a late lander waits
			conn:Disconnect()
			conn = nil
		end
		return
	end
	local now, clock = Sky.now(), Sky.clock()
	if now >= cur.untilT then
		finish("time")
		return
	end
	for _, player in Players:GetPlayers() do
		local m = members[player]
		if not m then
			Sky.join(player) -- (their profile may have loaded since)
			m = members[player]
		end
		if m then
			stepPlayer(player, m, cur, now, clock)
		end
	end
	for player in members do
		if not player.Parent then
			Sky.leave(player)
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
		if acc >= K.Tick then
			local d = acc
			acc = 0
			local ok, err = pcall(step, d)
			if not ok then
				warn("[AdminSky] " .. tostring(err))
			end
		end
	end)
end

---------------------------------------------------------------------------------------------

function Sky.bind(services: any)
	S = services
	local SD = S.skydive
	if SD then
		if unwatch then
			unwatch()
		end
		if SD.watch then
			unwatch = SD.watch(Sky.onDive)
		end
		SD.againCheck = Sky.againOk
	end
end

function Sky.active(): boolean
	return current ~= nil and Sky.now() < current.untilT
end

function Sky.id(): string?
	return if current then current.id else nil
end

-- opts: { cut = "event" | "run", press = server time of the press, by = the presser's user id }
function Sky.start(id: string, from: number, untilT: number, opts: any?)
	if current and current.id == id then
		return -- (the same PLAY again: a row read again, the same packet by another path)
	end
	if untilT <= Sky.now() then
		return -- (its time is over: never over the one that is on)
	end
	if current then
		finish("replaced")
	end
	local cut = if opts and (opts.cut == "event" or opts.cut == "run") then opts.cut else "run"
	current = {
		id = id, from = from, untilT = untilT, cut = cut, press = tonumber(opts and opts.press) or from,
		by = math.floor(tonumber(opts and opts.by) or 0), goal = K.goal(),
	}
	if S.set then
		S.set("SkyFrom", from)
		S.set("SkyUntil", untilT)
		S.set("SkyCut", cut)
		S.set("SkyGoal", current.goal)
		S.set("SkyPress", current.press)
		S.set("SkyBy", current.by)
		S.set("SkyId", id) -- (last: clients act on it)
	end
	for _, player in Players:GetPlayers() do
		Sky.join(player)
	end
	ensureLoop()
end

function Sky.stop()
	finish("stop")
end

function Sky.state(player: Player): any
	local m = members[player]
	if not m then
		return nil
	end
	return { film = m.film, tries = m.tries, ready = m.ready, inIt = m.inIt, wasIn = m.wasIn, dive = m.dive, rec = m.rec }
end

function Sky.debug(): any
	return { current = current, members = members, said = said, late = late } -- (V5 2026-11-28: + late)
end

Sky.step = step -- (tests drive it by hand)
Sky.finish = finish -- (tests)

return Sky
