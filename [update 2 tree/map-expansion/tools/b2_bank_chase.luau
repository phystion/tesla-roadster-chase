--!nocheck
-- tools/b2_bank_chase.luau (contract B2, 2026-11-24; Lune): the bank getaway's police measured THROUGH THE REAL MODULES,
-- and the proof that every other quest chase is unchanged.
--   lune run tools/b2_bank_chase.luau            (from MX; prints the tables and the checks; writes tools/b2_data/b2_tables.json)
-- PART 1 (measure): a real getaway `bankjob` started by MissionService.startDirect and driven on the fake clock (30 studs/s,
--   10 ticks a second) by the REAL MissionService (tick -> chaseStep -> stage by c.counted) with the REAL ChaseService
--   (startChase builds st.d through ChaseService.override; pullTimes = the caught bar's three times with every multiplier a
--   quest chase gets: Ramp, the car's StockSteps, the tutorial's steps) and the REAL Missions/Config, ChaseRules, ChaseConfig,
--   BankHeist, Config, HeliConfig. Stand-ins: DataService (a profile: stock or maxed car), CharacterService (bodyOf),
--   Net. The override hook is set the way MissionService:Start sets it (Start itself runs endless loops).
--   Three ladders: PUBLISHED (to 3, every 40: the live game), PUSHED (src: to 5, every 45), AFTER (the stage: + ownFrom 5).
--   And the yardstick: a free EXTREME chase started by the real ChaseService:startChase(player, "Extreme"), at 0:00 and 2:00.
-- PART 2 (prove): every quest of Missions/Config with a `chase` x stages 0..9 x power 0, 0.1 .. 1: today's ChaseRules.difficulty
--   (src) against the staged one, deep, value by value; a spec with ownFrom: equal below it, and from it on equal to today's
--   but for Units / TopSpeed / Accel / CatchUpBoost / PullOver.Hold, which are the mode's own at the row's level.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local H = require("./b2_host")
H.STAGE = H.WORK .. "fixes/stage_bankchase/"
H.ST = H.STAGE .. "src/"
H.PRE = H.STAGE .. "pre/src/"
local T = H.tally()
local V3 = H.Vector3
local WARNS = {}

local CARS = {
	stock = { levels = { Boost = 0, Speed = 0, Handling = 0 }, equipped = { Engine = "Stock" } },
	maxed = { levels = { Boost = 5, Speed = 5, Handling = 5 }, equipped = { Engine = "Aurora" } },
}

local function world(stage: boolean, car: string, withMission: boolean)
	local W = H.world({ stage = stage, realMission = true, warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		local s = table.concat(parts, " ")
		if #WARNS < 1 then
			print("  WARN: " .. s)
		end
		table.insert(WARNS, s)
	end })
	local Config = W:shared("Config")
	local profiles = {}
	W.serviceMods.DataService = {
		get = function(_, player)
			if not profiles[player] then
				local c = CARS[car]
				profiles[player] = { levels = table.clone(c.levels), equipped = table.clone(c.equipped), chases = 5, tutorial = { done = true }, missions = { done = {}, last = {}, best = {} }, owned = {} }
			end
			return profiles[player]
		end,
		stats = function(self, player)
			local p = self:get(player)
			return Config.stats(p.levels, p.equipped)
		end,
		addCash = function() end,
		push = function() end,
	}
	W.serviceMods.CharacterService = {
		bodyOf = function(_, player) return player.root end,
		rideOf = function(_, player) return player.root end, -- (in a car: not on foot)
		isDriving = function() return false end, -- (no driving income: not what this measures)
	}
	W.CS = W:service("ChaseService") -- (today's file in both worlds: this job does not stage it)
	-- its own Heartbeat loop runs (Init + Start; W:step fires Heartbeat): the stage's table is swapped in there (override)
	W.CS:Init()
	W.CS:Start()
	if withMission then
		W.MSvc = W:service("MissionService")
		local MS = W.MSvc
		W.CS.override = function(player) -- (as MissionService:Start sets it)
			local d, name = MS.chaseOverride(player)
			if d then
				return d, name
			end
			return nil, nil
		end
	end
	W.CC = W:shared("ChaseConfig")
	W.Heli = W:shared("HeliConfig")
	W.Config = Config
	return W
end

local function r2(x)
	return math.floor(x * 100 + 0.5) / 100
end

-- what the police are now for this player: read from the real ChaseService
local function snapshot(W, player, carTop, heatFn)
	local CS, CC = W.CS, W.CC
	local d = CS:difficultyOf(player)
	if not d then
		return nil
	end
	local seconds = CS:elapsed(player)
	local heat = if heatFn then heatFn(d, seconds) else CS:heatOf(player)
	local ramp = CS:ramp(player)
	local hold, run, door = CS:pullTimes(player)
	local top = d.TopSpeed[heat] * (1 + ramp)
	local units = d.Units[heat]
	local otU, otO = CS:overtime(player)
	local st = CS:stock(player)
	local RB = d.Roadblocks
	local heliN = W.Heli.want(d.Stars, seconds)
	local heliFly = W.Heli.fly(d.Stars)
	return {
		mode = d.Word, stars = d.Stars, stage = d.MissionStage, heat = heat,
		units = math.min(units + otU + st.Units, st.UnitsCap), top = r2(top), catchUp = r2(d.CatchUpBoost or 1), farTop = r2(top * (d.CatchUpBoost or 1)),
		accel = r2(d.Accel[heat] * (1 + ramp)), car = r2(carTop),
		oncoming = (if d.Oncoming then d.Oncoming.Count[heat] else 0) + otO + st.Oncoming, oncomingEvery = if d.Oncoming then d.Oncoming.Every else nil,
		roadblockEvery = if RB and heat >= (RB.FromLevel or 1) then RB.Interval[heat] else nil,
		fly = d.Fly == true, noRam = d.NoRamThrough == true, heli = heliN, heliTop = if heliN > 0 then heliFly.Top else nil,
		hold = r2(hold), run = r2(run), door = r2(door), sum = r2(hold + run + door), ramp = r2(ramp), eased = d.Eased, weak = d.Weakened,
	}
end

-- one bank getaway, sampled at every 30 s of counted escape time
local function getaway(stage: boolean, car: string, ladder: any?)
	local W = world(stage, car, true)
	if ladder then
		local C = W:shared("BankHeist").Rules.bank.Chase
		for k, v in ladder do
			C[k] = v
		end
		C.ownFrom = ladder.ownFrom -- (nil clears it)
	end
	local player = W:player("robber", 1000)
	local ok, why = W.MSvc.startDirect(player, "bankjob")
	T.ok(ok == true, "bankjob starts (" .. tostring(why) .. ")")
	local carTop = W.Config.stats(CARS[car].levels, CARS[car].equipped).topSpeed
	local rows, nextAt = {}, 0
	local x = 50000
	for i = 1, 6000 do
		x += 3
		player:at(V3.new(x, 3, 0))
		W:step(0.1)
		W.MSvc:tick()
		local dbg = W.MSvc.debug(player)
		if not dbg or not dbg.chase then
			break
		end
		local counted = dbg.chase.counted
		-- (sampled 0.25 s after each mark: MissionService moves the stage in its tick, ChaseService swaps the table in at its next
		-- Heartbeat step, 0.1 s later, as in the game)
		if dbg.chase.on and (counted >= nextAt + 0.25 or (nextAt == 300 and counted >= 299.7)) then
			local s = snapshot(W, player, carTop)
			if s then
				s.t = nextAt
				s.counted = r2(counted)
				s.questStage = dbg.chase.stage
				table.insert(rows, s)
			end
			nextAt += 30
		end
	end
	T.ok(#rows == 11, string.format("%s / %s: 11 samples 0:00 .. 5:00 (%d)", if stage then "stage" else "src", car, #rows))
	return rows
end

local function freeExtreme(car: string, mode: string?)
	local W = world(true, car, false)
	local player = W:player("free", 2000)
	player:at(V3.new(50000, 3, 0))
	local ok = W.CS:startChase(player, mode or "Extreme")
	T.ok(ok == true, "a free " .. (mode or "Extreme") .. " chase starts (" .. car .. ")")
	local carTop = W.Config.stats(CARS[car].levels, CARS[car].equipped).topSpeed
	local out = {}
	local x = 50000
	for _, at in { 0, 120 } do
		while W.CS:elapsed(player) < at do
			x += 3
			player:at(V3.new(x, 3, 0))
			W:step(0.1) -- (ChaseService's own loop raises the level: heatOf)
		end
		local s = snapshot(W, player, carTop)
		s.t = at
		table.insert(out, s)
	end
	return out
end

local RESULT = { ladders = {}, free = {} }
local LADDERS = {
	{ name = "published", stage = false, ladder = { from = 1, to = 3, every = 40, grace = 8 } },
	{ name = "pushed", stage = false, ladder = nil },
	{ name = "after", stage = true, ladder = nil },
}
for _, L in LADDERS do
	RESULT.ladders[L.name] = {}
	for _, car in { "stock", "maxed" } do
		RESULT.ladders[L.name][car] = getaway(L.stage, car, L.ladder)
	end
end
for _, car in { "stock", "maxed" } do
	RESULT.free[car] = freeExtreme(car)
end
-- (the finding on the first three minutes: a free NORMAL chase beside them)
RESULT.freeNormal = { stock = freeExtreme("stock", "Normal"), maxed = freeExtreme("maxed", "Normal") }
for _, car in { "stock", "maxed" } do
	for _, s in RESULT.freeNormal[car] do
		print(string.format("free NORMAL, %s car: ", car) .. string.format("%d:%02d u%d top %.1f far %.1f | hold %.2f run %.2f door %.2f = %.2f", s.t // 60, s.t % 60, s.units, s.top, s.farTop, s.hold, s.run, s.door, s.sum))
	end
end

local function line(s)
	return string.format("%5s st%s %-7s u%-2d top %6.1f x%.2f far %6.1f car %5.1f | hold %.2f run %.2f door %.2f = %.2f | onc %d/%ss rb %s fly %s heli %d",
		string.format("%d:%02d", s.t // 60, s.t % 60), tostring(s.stage), tostring(s.mode), s.units, s.top, s.catchUp, s.farTop, s.car, s.hold, s.run, s.door, s.sum,
		s.oncoming, tostring(s.oncomingEvery), tostring(s.roadblockEvery), tostring(s.fly), s.heli)
end
for _, L in LADDERS do
	for _, car in { "stock", "maxed" } do
		print(string.format("== %s ladder, %s car ==", L.name, car))
		for _, s in RESULT.ladders[L.name][car] do
			print(line(s))
		end
	end
end
for _, car in { "stock", "maxed" } do
	print(string.format("== free EXTREME, %s car ==", car))
	for _, s in RESULT.free[car] do
		print(line(s) .. string.format(" heat %d ramp %.2f eased %s", s.heat, s.ramp, tostring(s.eased)))
	end
end

-- the asked properties of the AFTER ladder
do
	local A = RESULT.ladders.after
	local F = RESULT.free.stock[1]
	for _, car in { "stock", "maxed" } do
		for _, s in A[car] do
			if s.t >= 180 then
				T.ok(s.hold == F.hold and s.run == F.run and s.door == F.door, string.format("after, %s, %ds: the caught bar = a free EXTREME's at its start (%.2f %.2f %.2f)", car, s.t, s.hold, s.run, s.door))
				T.ok(s.units == 7 and s.top == 138 and s.catchUp == 1.5 and s.accel == 50 and s.stars == 4 and s.fly and s.noRam, string.format("after, %s, %ds: EXTREME level 1's own cops", car, s.t))
			else
				local P = RESULT.ladders.pushed[car]
				for _, p in P do
					if p.t == s.t then
						T.ok(p.sum == s.sum and p.units == s.units and p.top == s.top and p.farTop == s.farTop, string.format("after, %s, %ds: as pushed before 3:00", car, s.t))
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- PART 2: bit for bit
---------------------------------------------------------------------------------------------------------------------
local function deepEq(a, b, path, diffs, skip)
	if type(a) ~= type(b) then
		table.insert(diffs, path .. ": " .. type(a) .. " vs " .. type(b))
		return
	end
	if type(a) ~= "table" then
		if a ~= b and not (a ~= a and b ~= b) then
			table.insert(diffs, path .. ": " .. tostring(a) .. " vs " .. tostring(b))
		end
		return
	end
	local keys = {}
	for k in a do keys[k] = true end
	for k in b do keys[k] = true end
	for k in keys do
		local p = path .. "." .. tostring(k)
		if not (skip and skip[p]) then
			deepEq(a[k], b[k], p, diffs, skip)
		end
	end
end

local Wsrc = H.world({ stage = false, realMission = true })
local Wst = H.world({ stage = true, realMission = true })
local CRs, CRt = Wsrc:sharedSub("Missions", "ChaseRules"), Wst:sharedSub("Missions", "ChaseRules")
local MCs, MCt = Wsrc:sharedSub("Missions", "Config"), Wst:sharedSub("Missions", "Config")
local CCs, CCt = Wsrc:shared("ChaseConfig"), Wst:shared("ChaseConfig")
T.ok(CRs ~= CRt and CCs ~= CCt, "two worlds, two module sets")
local compared, ownCompared, quests, ownQuests = 0, 0, 0, 0
local BANKS, nBanks, nStores = {}, 0, 0
for _, place in Wst:shared("BankHeist").Places do
	if place.kind == "bank" then
		BANKS[place.mission] = true
		nBanks += 1
	else
		nStores += 1
	end
end
print(string.format("robbery places: %d banks, %d stores", nBanks, nStores))
local names = {}
for id, m in MCs.Missions do
	if m.chase then
		quests += 1
		local mt = MCt.Missions[id]
		T.ok(mt and mt.chase, id .. ": in the staged Config too")
		local ownFrom = mt.chase.ownFrom
		if ownFrom then
			ownQuests += 1
			T.ok(BANKS[id] == true, id .. ": only a bank's getaway has ownFrom")
		elseif BANKS[id] then
			T.ok(false, id .. ": a bank's getaway without ownFrom")
		end
		-- the spec itself: equal but for ownFrom
		local d0 = {}
		deepEq(m.chase, mt.chase, id .. ".chase", d0, { [id .. ".chase.ownFrom"] = true })
		T.ok(#d0 == 0, id .. ": the chase spec is today's but for ownFrom (" .. tostring(d0[1]) .. ")")
		local diffsHere = 0
		for stage = 0, #CRs.Stages - 1 do
			for k = 0, 10 do
				local power = k / 10
				local a, an = CRs.difficulty(CCs, id, m.chase, stage, power)
				local b, bn = CRt.difficulty(CCt, id, mt.chase, stage, power)
				local diffs = {}
				if ownFrom and stage >= ownFrom then
					local row = CRs.Stages[stage + 1]
					local base = CCs.Difficulty[row.from[1]]
					local lv = row.from[2]
					deepEq(a, b, "d", diffs, { ["d.Units"] = true, ["d.TopSpeed"] = true, ["d.Accel"] = true, ["d.CatchUpBoost"] = true, ["d.PullOver"] = true })
					for i = 1, CCs.MaxHeat do
						if b.Units[i] ~= base.Units[lv] or b.TopSpeed[i] ~= base.TopSpeed[lv] or b.Accel[i] ~= base.Accel[lv] then
							table.insert(diffs, "own list " .. i)
						end
					end
					if b.CatchUpBoost ~= base.CatchUpBoost then
						table.insert(diffs, "own CatchUpBoost")
					end
					deepEq(base.PullOver, b.PullOver, "own PullOver", diffs)
					deepEq(a.PullOver, b.PullOver, "d.PullOver", diffs, { ["d.PullOver.Hold"] = true })
					ownCompared += 1
				else
					deepEq(a, b, "d", diffs)
				end
				if an ~= bn then
					table.insert(diffs, "name " .. tostring(an) .. " vs " .. tostring(bn))
				end
				compared += 1
				if #diffs > 0 then
					diffsHere += 1
					if diffsHere <= 3 then
						print(string.format("  %s stage %d power %.1f: %s", id, stage, power, diffs[1]))
					end
				end
			end
		end
		T.ok(diffsHere == 0, string.format("%s: %d stage x power tables as required", id, #CRs.Stages * 11))
		table.insert(names, id .. (if ownFrom then "*" else ""))
	end
end
table.sort(names)
print("quests with a chase (" .. quests .. "; * = ownFrom): " .. table.concat(names, ", "))
print(string.format("tables compared: %d (%d of them own-from stages of a bank's getaway)", compared, ownCompared))
RESULT.proof = { quests = quests, ownQuests = ownQuests, compared = compared, ownCompared = ownCompared, names = names }

-- the cache key tells a spec with ownFrom from one without (same id, stage, power, grace)
do
	local spec = { from = 1, to = 5, every = 45, grace = 8 }
	local own = { from = 1, to = 5, every = 45, grace = 8, ownFrom = 5 }
	local a = CRt.difficulty(CCt, "keytest", spec, 5, 1)
	local b = CRt.difficulty(CCt, "keytest", own, 5, 1)
	T.ok(a ~= b and a.TopSpeed[1] == 142 and b.TopSpeed[1] == 138 and a.PullOver.Hold ~= b.PullOver.Hold, "cache key: the same id with and without ownFrom gives two tables")
	T.ok(CRt.difficulty(CCt, "keytest", own, 5, 1) == b, "cache: the same spec again gives the same table (ChaseService compares tables)")
	local c = CRt.cops(CCt, 5, own)
	T.ok(c.units == 7 and c.top == 138 and c.catchUp == 1.5, "ChaseRules.cops with the spec: EXTREME level 1's own")
	local c2 = CRt.cops(CCt, 5)
	T.ok(c2.units == 6 and c2.top == 142, "ChaseRules.cops without a spec: the row as before")
	T.ok(CCt.Difficulty.Extreme.PullOver.Hold == 0.9, "the mode's own table is not written to (Hold 0.9)")
end

-- every staged file compiles
for _, rel in { "Shared/Missions/ChaseRules.lua", "Shared/BankHeist.lua" } do
	local ok, err = H.compiles(H.ST .. rel)
	T.ok(ok, rel .. " compiles (" .. tostring(err) .. ")")
end
T.ok(#WARNS == 0, "no warning (" .. tostring(WARNS[1]) .. ")")

fs.writeDir(H.WORK .. "tools/b2_data")
fs.writeFile(H.WORK .. "tools/b2_data/b2_tables.json", serde.encode("json", RESULT, true))
local fails = T.done("b2_bank_chase")
if fails > 0 then
	error("b2_bank_chase failed")
end
