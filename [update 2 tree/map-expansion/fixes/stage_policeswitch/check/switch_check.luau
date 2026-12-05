--!nocheck
-- fixes/stage_policeswitch/check/switch_check.luau (contract C1, POLICE SWITCH 2026-11-24; Lune 0.10):
--   lune run "fixes/stage_policeswitch/check/switch_check.luau"     (from MX; prints, and writes check/switch_check_output.txt)
-- Drives the REAL ChaseService (today's = stage pre/src, and the staged one = stage src) with the REAL Shared modules (Config,
-- ChaseConfig, SafeZone, CashBoost, AdminAbuse/State) in the host of the B2 job (tools/b2_host.luau: a fake clock, players, Net).
-- Stand-ins (logged): DataService (a profile; addCash / fine / recordChase / push), PoliceService (observe: a cop at a set distance),
-- ArrestService (isArresting flag, begin, airGap 0), CharacterService (the body = the car), ProgressionService (record, onReward).
-- NOT Roblox: no cops drive, nobody is pulled over unless this script says so: what it proves is the module's own money logic.
-- PART 1  every difficulty row x pots 0 .. 50 x its fine (exact, by a stunt top-up) x cash held 0 / 1,000,000:
--         staged switch vs staged caught vs today's switch, from the same chase.
-- PART 2  an hour of farming per row and cash multiplier: a switcher (chase T s, switch to NO POLICE and back at once), a caught
--         farmer (chase T s, stop, the caught bar and the arrest as the game times them, picked again at once) and one long chase.
-- PART 3  the untouched paths, today's file against the staged one, every log compared value for value.
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("../../../tools/b2_host")
local QUICK = table.find(process.args, "quick") ~= nil -- (a short Part 2 for trying the script)

local STAGE = H.WORK .. "fixes/stage_policeswitch/"
local NEW = STAGE .. "src/"
local PRE = STAGE .. "pre/src/"
local T = H.tally()
local V3 = H.Vector3
local OUT = {}
local function say(s: string)
	print(s)
	table.insert(OUT, s)
end
local WARNS = {}

-- serialise anything the logs hold, keys sorted (Instances by name, numbers to 6 decimals)
local function ser(v: any, depth: number?): string
	depth = depth or 0
	local t = type(v)
	if t == "table" then
		if v.__class ~= nil then
			return "<" .. tostring(v.Name) .. ">"
		end
		if (depth :: number) > 4 then
			return "{...}"
		end
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local parts = {}
		for _, k in keys do
			table.insert(parts, tostring(k) .. "=" .. ser(v[k], (depth :: number) + 1))
		end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "number" then
		return string.format("%.6f", v)
	end
	return tostring(v)
end

---------------------------------------------------------------------------------------------------------------------
-- a world: which = "new" (the staged ChaseService) or "pre" (today's)
---------------------------------------------------------------------------------------------------------------------
local function makeWorld(which: string, opt: any)
	opt = opt or {}
	H.ST = if which == "new" then NEW else PRE
	local W = H.world({ stage = true, warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		table.insert(WARNS, which .. ": " .. table.concat(parts, " "))
	end })
	local Config = W:shared("Config")
	W.CC = W:shared("ChaseConfig")
	local levels = {}
	for track, prices in Config.UpgradePrices do
		levels[track] = if opt.maxed then #prices else 0
	end
	local profile = {
		cash = opt.cash or 0,
		levels = levels,
		equipped = { Engine = if opt.maxed then "Aurora" else "Stock" },
		owned = { Engine = if opt.maxed then { Aurora = true } else {} },
		chases = if opt.chases ~= nil then opt.chases else 5,
		tutorial = opt.tutorial or { done = true },
		settings = { police = "None" },
		bestChase = 0,
		longestChase = 0,
	}
	W.profile = profile
	local log = {}
	W.log = log
	local function L(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = ser((select(i, ...)))
		end
		table.insert(log, table.concat(parts, " "))
	end
	W.cashCalls = 0
	W.serviceMods.DataService = {
		get = function(_, _p)
			return profile
		end,
		addCash = function(_, _p, amount, reason)
			W.cashCalls += 1
			L("addCash", amount, reason)
			if type(amount) == "number" and amount > 0 then
				profile.cash += math.floor(amount)
			end
		end,
		fine = function(_, _p, amount)
			W.cashCalls += 1
			local taken = math.min(profile.cash, math.floor(amount))
			profile.cash -= taken
			L("fine", amount, taken)
			return taken
		end,
		recordChase = function(_, _p, earned, seconds)
			L("recordChase", earned, seconds)
			profile.bestChase = math.max(profile.bestChase or 0, math.floor(earned))
			profile.longestChase = math.max(profile.longestChase, math.floor(seconds))
			profile.chases = (profile.chases or 0) + 1
		end,
		push = function()
			L("push")
		end,
	}
	W.near = 100
	W.serviceMods.PoliceService = {
		observe = function(_, _p, _pos)
			return true, W.near, W.near
		end,
		isStuntAt = function()
			return false
		end,
		release = function()
			L("release")
		end,
	}
	W.arresting = false
	W.begins = 0
	W.serviceMods.ArrestService = {
		isArresting = function()
			return W.arresting
		end,
		begin = function()
			W.begins += 1
		end,
		airGap = function()
			return 0
		end,
	}
	W.serviceMods.CharacterService = {
		bodyOf = function(_, pl)
			return pl.root
		end,
		rideOf = function(_, pl)
			return pl.root
		end,
		isDriving = function()
			return false
		end,
	}
	W.serviceMods.ProgressionService = {
		record = function(_, _p, key, n)
			L("PG.record", key, n)
		end,
		onReward = function(_, _p, kind)
			L("PG.onReward", kind)
		end,
	}
	W.CS = W:service("ChaseService")
	W.CS:Init()
	W.CS:Start()
	local p = W:player("P1", 101)
	p.__log = {}
	W.p = p
	W.x = 1000
	p:at(V3.new(W.x, 0, 0))
	return W
end

-- the cash multiplier: passes (CashMulti), timed (CashBoostMulti), Admin Abuse's event (ReplicatedStorage.AdminAbuseState)
local function setMulti(W: any, passes: number, timed: number, event: number)
	local p = W.p
	p:SetAttribute("CashMulti", if passes > 1 then passes else nil)
	p:SetAttribute("CashBoostMulti", if timed > 1 then timed else nil)
	p:SetAttribute("CashBoostUntil", if timed > 1 then 1e12 else nil)
	local RS = W.game:GetService("ReplicatedStorage")
	local f = RS:FindFirstChild("AdminAbuseState") or H.inst("Folder", "AdminAbuseState", RS)
	f:SetAttribute("CashMulti", if event > 1 then event else nil)
	f:SetAttribute("CashFrom", 0)
	f:SetAttribute("CashUntil", 1e12)
end

local function step(W: any, dt: number, moving: boolean)
	if moving then
		W.x += 30 * dt
		W.p:at(V3.new(W.x, 0, 0))
	end
	W:step(dt)
end
local function run(W: any, seconds: number, moving: boolean, dt: number?)
	local d = dt or 0.5
	local n = math.floor(seconds / d + 0.5)
	for _ = 1, n do
		step(W, d, moving)
	end
end
local function attr(W: any, name: string): any
	return W.p:GetAttribute(name)
end
local function startChase(W: any, level: string): boolean
	W.CS:setMode(W.p, level)
	for _ = 1, 40 do
		if (attr(W, "Heat") or 0) > 0 then
			return true
		end
		step(W, 0.5, true)
	end
	return (attr(W, "Heat") or 0) > 0
end

-- the pot to exactly `target` (floor of st.earned, as ChaseEarned shows it and caught / switchEnd read it): driven (fast with a x100
-- multiplier, then x1 in quarter seconds), then the rest as one stunt reward (Rewards.CashBucket 120 holds it)
local function fillTo(W: any, target: number, stuntMult: number, perSecond: number): boolean
	local e = attr(W, "ChaseEarned") or 0
	if target - e > 2000 then
		setMulti(W, 10, 10, 1)
		local last = perSecond * 1.5 * 0.5 * 100 + 1 -- (the most one step can add: the rate at its growth cap)
		local guard = 0
		while true do
			e = attr(W, "ChaseEarned") or 0
			if e + 2 * last + 500 >= target - 200 then
				break
			end
			guard += 1
			if guard > 5000 then
				error(string.format("fillTo: no progress in phase A (pot %s, target %d)", tostring(e), target))
			end
			step(W, 0.5, true)
			last = (attr(W, "ChaseEarned") or 0) - e
		end
	end
	setMulti(W, 1, 1, 1)
	local last = perSecond * 1.5 * 0.25 + 1
	local guard = 0
	while true do
		e = attr(W, "ChaseEarned") or 0
		if e + 1.3 * last + 15 >= target - 5 then
			break
		end
		guard += 1
		if guard > 20000 then
			error(string.format("fillTo: no progress in phase B (pot %s, target %d)", tostring(e), target))
		end
		step(W, 0.25, true)
		last = (attr(W, "ChaseEarned") or 0) - e
	end
	W.near = 1e9 -- no cop in range: nothing more goes in
	step(W, 0.5, false)
	e = attr(W, "ChaseEarned") or 0
	local k = target - e
	if k > 0 then
		W.CS:reward(W.p, "Stunt", k / (1.5 * stuntMult))
		step(W, 0.25, false)
	end
	return (attr(W, "ChaseEarned") or 0) == target
end

local function lastEvent(W: any, kind: string): any
	for i = #W.Net.fired, 1, -1 do
		local f = W.Net.fired[i]
		if f[2] == "Event" and type(f[3]) == "table" and f[3].type == kind then
			return f[3]
		end
	end
	return nil
end
local function eventsSince(W: any, from: number, strip: boolean?): string
	local parts = {}
	for i = from + 1, #W.Net.fired do
		local f = W.Net.fired[i]
		local payload = f[3]
		if strip and type(payload) == "table" and payload.type == "ChaseOff" then
			payload = table.clone(payload)
			payload.earned, payload.fined, payload.net = nil, nil, nil
		end
		table.insert(parts, ser({ f[1], f[2], payload }))
	end
	return table.concat(parts, "\n")
end

---------------------------------------------------------------------------------------------------------------------
-- 0. the staged file compiles; the pre copy is today's src byte for byte
---------------------------------------------------------------------------------------------------------------------
say("== 0. files")
do
	local okC, err = H.compiles(NEW .. "Server/Services/ChaseService.lua")
	T.ok(okC, "the staged ChaseService compiles: " .. tostring(err))
	local srcB = fs.readFile(H.SRC .. "Server/Services/ChaseService.lua")
	local preB = fs.readFile(PRE .. "Server/Services/ChaseService.lua")
	local newB = fs.readFile(NEW .. "Server/Services/ChaseService.lua")
	T.ok(srcB == preB, "pre/src ChaseService = src byte for byte")
	T.ok(not string.find(newB, "\r", 1, true) and not string.find(preB, "\r", 1, true), "both LF (as src)")
	say(string.format("  src %d B, staged %d B", #srcB, #newB))
end

local CC0 = makeWorld("new").CC
local ROWS = {}
for _, name in CC0.Difficulties do
	if not CC0.Difficulty[name].NoPolice then
		table.insert(ROWS, name)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- 1. every row x pots: switch (staged) <= caught (staged); at or under the fine the switch = today's (no cash call)
---------------------------------------------------------------------------------------------------------------------
say("\n== 1. pots 0 .. 50 x the fine, every row (maxed car: every row unlocked), cash held 0 and 1,000,000")
local p1 = { rows = 0, paid = 0, same = 0 }
for _, row in ROWS do
	local d0 = CC0.Difficulty[row]
	local fine = d0.Fine
	local pots = { 0, 1, math.floor(fine / 2), fine - 1, fine, fine + 1, math.ceil(fine * 1.5), 2 * fine, 3 * fine, 5 * fine, 10 * fine, 20 * fine, 35 * fine, 50 * fine }
	local line = {}
	for _, cash0 in { 0, 1000000 } do
		for _, pot in pots do
			local worlds = {}
			for _, kind in { "newSwitch", "newCaught", "preSwitch" } do
				local W = makeWorld(if kind == "preSwitch" then "pre" else "new", { maxed = true, cash = cash0 })
				local okS = startChase(W, row)
				T.ok(okS, row .. " chase starts (" .. kind .. ")")
				local okF = fillTo(W, pot, d0.StuntMult or 1, d0.Earn.PerSecond)
				T.ok(okF, string.format("%s pot filled to exactly %d (%s): got %s", row, pot, kind, tostring(attr(W, "ChaseEarned"))))
				T.ok(attr(W, "ChaseFine") == fine, row .. " ChaseFine = the row's Fine " .. fine .. " (" .. kind .. ")")
				W.mark = #W.Net.fired
				W.logMark = #W.log
				W.cash0 = W.profile.cash
				W.chases0 = W.profile.chases
				W.calls0 = W.cashCalls
				if kind == "newCaught" then
					W.CS:caught(W.p)
				else
					W.CS:setMode(W.p, "None")
				end
				step(W, 0.5, true)
				W.delta = W.profile.cash - W.cash0
				worlds[kind] = W
			end
			local S, C, P = worlds.newSwitch, worlds.newCaught, worlds.preSwitch
			local tag = string.format("%s pot %d cash %d", row, pot, cash0)
			T.ok((attr(S, "Heat") or 0) == 0 and (attr(P, "Heat") or 0) == 0, tag .. ": the chase is over after the switch")
			T.ok(P.delta == 0 and P.cashCalls == P.calls0, tag .. ": today's switch pays nothing (the report's vanish)")
			local want = if pot > fine then pot - fine else 0
			T.ok(S.delta == want, string.format("%s: switch pays %d (got %d)", tag, want, S.delta))
			T.ok(C.delta == pot - math.min(fine, cash0 + pot), string.format("%s: caught's net = earned - min(fine, cash + earned) (got %d)", tag, C.delta))
			if pot >= fine then
				T.ok(S.delta <= C.delta, string.format("%s: switch %d <= caught %d", tag, S.delta, C.delta))
			end
			local ev = lastEvent(S, "ChaseOff")
			T.ok(ev ~= nil and ev.difficulty == row, tag .. ": ChaseOff fired with its difficulty")
			if pot > fine then
				p1.paid += 1
				T.ok(ev and ev.earned == pot and ev.fined == fine and ev.net == pot - fine, tag .. ": ChaseOff earned / fined / net")
				T.ok(S.cashCalls - S.calls0 == 1, tag .. ": ONE cash call (addCash), no fine call")
				T.ok(S.profile.bestChase == pot, tag .. ": Best Chase saved = the pot")
				T.ok(S.profile.chases == S.chases0, tag .. ": the catch count (profile.chases) is not touched")
				local pg = false
				for i = S.logMark + 1, #S.log do
					if string.find(S.log[i], "PG.record", 1, true) then
						pg = true
					end
				end
				T.ok(not pg, tag .. ": no quest count (PG.record)")
			else
				p1.same += 1
				T.ok(ev and ev.earned == 0 and ev.fined == 0 and ev.net == 0, tag .. ": ChaseOff earned / fined / net all 0")
				-- bit for bit as today: the same logs, the same events (the three new zero fields aside), the same attributes
				local sLog = table.concat(S.log, "\n", S.logMark + 1)
				local pLog = table.concat(P.log, "\n", P.logMark + 1)
				T.ok(sLog == pLog, tag .. ": service calls as today")
				T.ok(eventsSince(S, S.mark, true) == eventsSince(P, P.mark, true), tag .. ": events as today")
				T.ok(ser(S.p.__attrs) == ser(P.p.__attrs), tag .. ": player attributes as today")
				T.ok(S.profile.bestChase == 0 and S.profile.chases == S.chases0, tag .. ": nothing recorded")
			end
			p1.rows += 1
			if cash0 == 1000000 then
				table.insert(line, string.format("%d:%d/%d", pot, S.delta, C.delta))
			end
		end
	end
	say(string.format("  %-8s fine %6d   pot:switch/caught  %s", row, fine, table.concat(line, "  ")))
end
say(string.format("  %d cases (%d paid, %d at or under the fine = today's)", p1.rows, p1.paid, p1.same))

---------------------------------------------------------------------------------------------------------------------
-- 2. an hour of farming
---------------------------------------------------------------------------------------------------------------------
say("\n== 2. an hour of farming (real ChaseService, cops always in range from the first second = the most a farmer can get)")
local CCD = CC0.Chase
local function farm(which: string, strat: string, row: string, T0: number, multi: { number }): (number, number)
	local W = makeWorld(which, { maxed = true, cash = 1e7 })
	setMulti(W, multi[1], multi[2], multi[3])
	local start = W.clock
	local cash0 = W.profile.cash
	local chases = 0
	W.CS:setMode(W.p, row)
	local HOUR = 3600
	if strat == "long" then
		run(W, HOUR, true)
		W.CS:caught(W.p)
		return W.profile.cash - cash0, 1
	end
	while W.clock - start < HOUR do
		if (attr(W, "Heat") or 0) <= 0 then
			step(W, 0.5, true) -- (the wait before the next chase: the cooldown, cuffed)
			continue
		end
		local chaseStart = W.clock
		while W.clock - chaseStart < T0 and W.clock - start < HOUR do
			step(W, 0.5, true)
		end
		chases += 1
		if strat == "switch" then
			W.CS:setMode(W.p, "None")
			W.CS:setMode(W.p, row) -- (picked again at once: the next chase starts when the cooldown is over)
		else
			-- caught: stopped by a cop for the pull-over hold, then the officer's run, his wait at the door, the door, the pull-out,
			-- the cuffs (ArrestService holds the chase meanwhile: nothing goes into the pot), CAUGHT; cuffed for ReleaseDelay; picked again
			local pt = attr(W, "PullTimes")
			local hold, runT, door = pt and pt.X or 1, pt and pt.Y or 0.5, pt and pt.Z or 0
			W.CS:hold(W.p, true)
			run(W, hold + runT + door + CCD.DoorSeconds + CCD.PullSeconds + CCD.PoseSeconds, false, 0.1)
			W.CS:caught(W.p)
			W.p:SetAttribute("Cuffed", true)
			W.CS:setMode(W.p, row)
			run(W, CCD.ReleaseDelay, false, 0.1)
			W.p:SetAttribute("Cuffed", nil)
		end
	end
	if (attr(W, "Heat") or 0) > 0 then -- (the hour is over: the last chase settled the farmer's way)
		if strat == "switch" then
			W.CS:setMode(W.p, "None")
		else
			W.CS:caught(W.p)
		end
	end
	return W.profile.cash - cash0, chases
end

local MULTIS = {
	{ name = "x1", m = { 1, 1, 1 } },
	{ name = "x6 (2x Cash + VIP + the Robux 2x boost: the most a player can buy)", m = { 3, 2, 1 } },
	{ name = "x300 (passes 3 x a timed boost at its cap 10 x Admin Abuse at its cap 10)", m = { 3, 10, 10 } },
}
local TS = { 30, 60, 120, 300, 600, 1200, 1800 }
if QUICK then
	TS = { 60 }
	MULTIS = { MULTIS[1] }
end
local p2 = { runs = 0, above = 0, beatsCaught = 0, pairs = 0 }
local FARM = {}
for _, M in MULTIS do
	say("  multiplier " .. M.name)
	for _, row in ROWS do
		local long = farm("new", "long", row, 0, M.m)
		local bestSwitch, bestCaught = -math.huge, -math.huge
		local cells = {}
		for _, T0 in TS do
			local sw, nS = farm("new", "switch", row, T0, M.m)
			local ca, nC = farm("new", "caught", row, T0, M.m)
			local old = farm("pre", "switch", row, T0, M.m)
			p2.runs += 3
			bestSwitch = math.max(bestSwitch, sw)
			bestCaught = math.max(bestCaught, ca)
			local better = math.max(ca, long)
			T.ok(sw <= better, string.format("%s %s T %d: switcher %d <= max(caught %d, long %d)", M.name, row, T0, sw, ca, long))
			T.ok(old == 0, string.format("%s %s T %d: today's switcher earns 0 (got %d)", M.name, row, T0, old))
			if sw > better then
				p2.above += 1
			end
			p2.pairs += 1
			if sw > ca then
				p2.beatsCaught += 1
			end
			table.insert(cells, string.format("T%d %s/%s (%d/%d)", T0, tostring(sw), tostring(ca), nS, nC))
			table.insert(FARM, { multi = M.name, row = row, T = T0, switch = sw, caught = ca, long = long, nSwitch = nS, nCaught = nC })
		end
		say(string.format("    %-8s long %d | switch/caught an hour: %s", row, long, table.concat(cells, "  ")))
		say(string.format("    %-8s best switch %d (%.1f %% of the long chase), best caught %d", row, bestSwitch, 100 * bestSwitch / math.max(1, long), bestCaught))
	end
end
say(string.format("  %d hour runs; switcher above the better of caught / long: %d; switcher above the caught farmer at the same T: %d of %d", p2.runs, p2.above, p2.beatsCaught, p2.pairs))

---------------------------------------------------------------------------------------------------------------------
-- 3. the untouched paths: today's file and the staged one, every log the same
---------------------------------------------------------------------------------------------------------------------
say("\n== 3. untouched paths (pot 5 x the fine first, so a wrong payout would show)")
local function scenario(name: string, setup: (any) -> (), act: (any) -> (), opt: any?)
	local res = {}
	for _, which in { "pre", "new" } do
		local W = makeWorld(which, opt or { maxed = true, cash = 50000 })
		setup(W)
		W.mark, W.logMark, W.cash0, W.calls0 = #W.Net.fired, #W.log, W.profile.cash, W.cashCalls
		act(W)
		run(W, 3, true)
		res[which] = W
	end
	local P, N = res.pre, res.new
	local same = table.concat(P.log, "\n") == table.concat(N.log, "\n")
		and eventsSince(P, 0) == eventsSince(N, 0)
		and ser(P.p.__attrs) == ser(N.p.__attrs)
		and ser(P.p.__log) == ser(N.p.__log)
		and ser(P.profile) == ser(N.profile)
	T.ok(same, name .. ": every log, event, attribute and the profile as today")
	if not (opt and opt.pays) then
		T.ok(N.cashCalls == N.calls0 and N.profile.cash == N.cash0, name .. ": no cash call")
	end
	say(string.format("  %-44s %s (events %d, service calls %d, attribute writes %d)", name, if same then "same" else "DIFFERENT", #N.Net.fired, #N.log, #N.p.__log))
end
local function chaseWithPot(W: any, row: string, direct: boolean?)
	if direct then
		-- (a chase quest's / Admin Abuse's chase is started by its own service with startChase, not by a POLICE pick: a pick is refused
		-- while a quest's table is on)
		W.CS:startChase(W.p, row)
		step(W, 0.5, true)
		T.ok((attr(W, "Heat") or 0) > 0, "chase starts (startChase)")
	else
		T.ok(startChase(W, row), "chase starts")
	end
	T.ok(fillTo(W, 5 * W.CC.Difficulty[row].Fine, 1, W.CC.Difficulty[row].Earn.PerSecond), "pot filled")
	W.near = 100
	run(W, 1, true)
end
local function overrideWith(W: any, flag: string)
	local od = table.clone(W.CC.Difficulty.Normal)
	od[flag] = if flag == "MissionChase" then "losethem" else true
	W.CS.override = function()
		return od, "Normal"
	end
end
scenario("chase quest: quit (NO POLICE)", function(W)
	overrideWith(W, "MissionChase")
	chaseWithPot(W, "Normal", true)
end, function(W)
	W.CS:setMode(W.p, "None")
end)
scenario("chase quest: another level picked", function(W)
	overrideWith(W, "MissionChase")
	chaseWithPot(W, "Normal", true)
end, function(W)
	W.CS:setMode(W.p, "Hard")
end)
scenario("Admin Abuse's run (AdminRun) switched", function(W)
	overrideWith(W, "AdminRun")
	chaseWithPot(W, "Normal", true)
end, function(W)
	W.CS:setMode(W.p, "None")
end)
scenario("Admin Abuse's event chase (AdminEvent) switched", function(W)
	overrideWith(W, "AdminEvent")
	chaseWithPot(W, "Normal", true)
end, function(W)
	W.CS:setMode(W.p, "None")
end)
scenario("the tutorial's chase switched", function(W)
	chaseWithPot(W, "Normal")
end, function(W)
	W.CS:setMode(W.p, "None")
end, { maxed = false, cash = 50000, tutorial = { done = false, step = "police" } })
scenario("safeEnd (StopsPolice on, into the Home lot)", function(W)
	chaseWithPot(W, "Normal")
	W:shared("SafeZone").Config.StopsPolice = true
end, function(W)
	W.x = -81
	W.p:at(V3.new(-81, 0, 520))
	W:step(0.5)
end)
scenario("a switch during an arrest", function(W)
	chaseWithPot(W, "Hard")
	W.arresting = true
end, function(W)
	W.CS:setMode(W.p, "None")
	W.CS:setMode(W.p, "Normal")
end)
scenario("a switch with no chase running", function(W)
	W.p:SetAttribute("Cuffed", true) -- (no chase can start)
	W.CS:setMode(W.p, "Normal")
	run(W, 3, true)
end, function(W)
	W.CS:setMode(W.p, "Hard")
	W.CS:setMode(W.p, "None")
end)
scenario("a pick from the profile (SkydiveService's net)", function(W)
	chaseWithPot(W, "Extreme")
end, function(W)
	W.CS:setMode(W.p, "None", true)
end)
scenario("caught (ArrestService's path)", function(W)
	chaseWithPot(W, "Insane")
end, function(W)
	W.CS:caught(W.p)
end, { maxed = true, cash = 50000, pays = true })
scenario("a free chase raised by a hit-and-run (escalate)", function(W)
	chaseWithPot(W, "Normal")
end, function(W)
	W.CS:escalate(W.p, "Hard")
end)

---------------------------------------------------------------------------------------------------------------------
say("")
if #WARNS > 0 then
	say(string.format("warnings from the modules: %d (first: %s)", #WARNS, WARNS[1]))
end
local fails = T.done("switch_check")
table.insert(OUT, string.format("switch_check: %d passed, %d failed", T.pass, T.fail))
for _, l in T.lines do
	table.insert(OUT, l)
end
fs.writeFile(STAGE .. "check/switch_check_output.txt", table.concat(OUT, "\n") .. "\n")
local rows = {}
for _, r in FARM do
	table.insert(rows, string.format("%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d", r.multi, r.row, r.T, r.switch, r.caught, r.long, r.nSwitch, r.nCaught))
end
fs.writeFile(STAGE .. "check/farm_table.tsv", "multi\trow\tT\tswitch\tcaught\tlong\tchases_switch\tchases_caught\n" .. table.concat(rows, "\n") .. "\n")
if fails > 0 then
	error(string.format("%d checks failed", fails), 0)
end
