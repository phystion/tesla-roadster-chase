--!strict
--[[
	ActivityService (contract G2, 2026-11-23: [update 2 tree\map-expansion\contracts\G2_things_to_do.md, reports\G2.md):
	THINGS TO DO WITH THE CAR, judged here. Every place is a row of Shared/Activities; its kind's judge is a small module
	of Lib/Activity (Trial, Pad, Updraft, Orbs, Bowl), all with one shape: start(ctx, player, row, sample) -> run?,
	sample(ctx, run, sample) -> result?, report(ctx, run, what, data, sample) -> result? (a client's report).
	  * Every Hz times a second each driver's car is sampled (its chassis: position, the step since the last sample, its
	    roof axis). With a run, its judge advances it. One run at a time per player.
	  * ACTIVITIES 2 2026-11-23 (contract G2b; the user, after playing: "Dont like being forced into a race."): NOTHING
	    STARTS BY ITSELF. Every place has a START pad (its row's `pad`). A car stopped on it (Shared/Activities.Arm: slower
	    than Speed for Dwell s, its middle within Radius) makes the pad act, once per visit:
	      not armed for it  -> ARMED for that place (a run going on elsewhere is ended without a word first);
	      armed for it      -> not armed any more;
	      in that place's run -> the run ends without a word (why "quit": no card).
	    Armed lasts while the car stays on the pad and Arm.Time s after it leaves it. Only the armed place is ever asked
	    whether a sample starts a run (its judge's start, as before: the gate, the plate, the grille, the tee, the line);
	    the start uses the arming up. An unarmed car through any gate or over any plate: nothing (no run, no event, no
	    notice, no attribute). Player attributes, for the client's ring and HUD (the state is here, from this server's own
	    samples): ActivityArm = the place whose pad's ring is turning now + ActivityArmT0 (server time it began);
	    ActivityArmed = the armed place + ActivityArmedUntil (server time it lapses; 0 while the car is still on the pad).
	  * Never in a police chase (Heat), a race, a story quest (MissionId), the tutorial, cuffed or skydiving: ARMING is
	    refused (a notice for the chase / race / tutorial / cuffs when the pad would have acted, at most every 10 s a place;
	    a quest or a dive: silent, the ring never shows), an arming is lost and a run going on is dropped when one of them
	    begins. Out of the driver's seat: dropped.
	  * A circuit's next lap is under way as its finish line is crossed, as before, but only on trial: until that lap's
	    first checkpoint is passed, anything that ends it ends it without a word (finish data `quiet`): a driver who
	    finished a lap and drove away sees no OFF ROUTE.
	  * The BOOST rings (the updrafts' rings: no cash anywhere; the push is the client's): any driver's pass
	    through one refills BOOST and FLY (VehicleService:refillJets, as RingService does for the stunt rings), at most
	    once per ring every 2 s.
	  * The end: Shared/ActivityRules.pay (the kind's pay x its result's share x the place's repeat decay, under the rolling
	    hour's cap; a place's first clear on top) x Shared/CashBoost.multi (the passes, a timed boost, Admin Abuse's x: as
	    races and stunts), DataService:addCash. PAY NUMBERS ARE PROPOSALS (Shared/Activities.Pay).
	  * Records: profile.activities (owned here: { best, runs, first, farm, hour }); the time trials and ZERO-G's full
	    clears also go on the races' own best-time boards (Lib/RaceBoard: its OrderedDataStore, scope = the row's id;
	    profile.raceBest[id]), so a place's board shows the fastest anywhere.
	  * Net: "Activity" (kind, data) to the player: start / cp / ring / orb / hoop / touch / roll / deck / pins / finish;
	    ActivityReport (what, data) from a client: no judge takes one any more (J3: the golf run is gone), it is ignored;
	    ActivityBoard (id) -> the place's board (the best times / scores, the asker's own best).
	  * J3 2026-11-28 (reports\J3.md): the ten jump pads are gone (rows, world, maps); CAR GOLF IS NO RUN: no START pad
	    (its row has no `pad`, so nothing arms there), no judge, no pay. Its balls are the server's (Lib/Activity/Golf, made
	    in :Start() as the pins are): a ball in a cup = a GOAL, "Activity" ("goal", { id, hole, at }) to every player near
	    the cup (the effect is theirs), the ball back on its tee. A player's saved golf / pad bests in profile.activities
	    stay as stored (nothing reads them).
	  * Player attribute Activity = the running place's id (the client's HUD; nil between runs).
	  * Net "Activity" also: touch (an updraft's touchdown on its deck).
	  * REAL PINS 2026-11-28 (contract B3): the bowling pins are the server's (Lib/Activity/BowlPins, made in :Start(),
	    given to the bowl judge as ctx.pins); the judge counts them itself: a client's "pins" report is not asked any more
	    and is ignored (the bowl judge has no report).
	Checks: tools/g2_check.luau runs this module and the judges on a fake world.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))
local Lib = ServerScriptService:WaitForChild("Lib")
local Notices = require(Lib:WaitForChild("Notices"))
local Board = require(Lib:WaitForChild("RaceBoard"))
local Referee = require(Lib:WaitForChild("RaceReferee"))
local ActLib = Lib:WaitForChild("Activity")

local CashBoost = (function(): any
	local m = Shared:FindFirstChild("CashBoost")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" and mod.multi then mod else nil
end)()

local ActivityService = {}

local judges: { [string]: any } = {}
for _, k in { "Trial", "Pad", "Updraft", "Orbs", "Bowl" } do -- (J3: no "Golf": golf is no run)
	judges[string.lower(k)] = require(ActLib:WaitForChild(k) :: any)
end
-- J3 2026-11-28: CAR GOLF's balls, the server's (nil if the module is missing or fails: no balls then, nothing else changes)
local GolfBalls = (function(): any
	local m = ActLib:FindFirstChild("Golf")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	if not ok then
		warn("[ActivityService] Golf balls: " .. tostring(mod))
		return nil
	end
	return if type(mod) == "table" and mod.init then mod else nil
end)()
-- REAL PINS 2026-11-28 (contract B3): the server's bowling pins (nil if the module is missing or fails: no bowling then)
local BowlPins = (function(): any
	local m = ActLib:FindFirstChild("BowlPins")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	if not ok then
		warn("[ActivityService] BowlPins: " .. tostring(mod))
		return nil
	end
	return if type(mod) == "table" and mod.init then mod else nil
end)()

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
	local ok, mod = pcall(require, m :: any)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end
ActivityService._svc = svc

local K = Activities.Kinds
local ARM = Activities.Arm
local HZ = K.trial.Hz
local CELL = 512
local RING_REFILL = 2 -- s between two refills at one boost ring (ChaseConfig.Rewards.Ring.RefillCooldown)

local runs: { [Player]: any } = {}
local last: { [Player]: any } = {} -- the last sample: { pos, t }
local again: { [Player]: { [string]: number } } = {} -- [row id] = server time a new run may start there
local told: { [Player]: { [string]: number } } = {} -- [row id] = os.clock() of the last refusal notice
-- ACTIVITIES 2 2026-11-23 (contract G2b): arming
local armed: { [Player]: any } = {} -- { row, onPad, untilT? }: the place this player's next run may start at
local dwell: { [Player]: any } = {} -- { row, t0, shown }: stopped on that pad since t0
local latch: { [Player]: string } = {} -- the pad (row id) that has acted and has not been left since
local refilled: { [Player]: { [string]: number } } = {} -- [ring key] = server time of the last refill there
local padCells: { [string]: { any } } = {}
local ringCells: { [string]: { any } } = {}

-- the rows by the cell of their START pad, the boost rings by theirs (and the eight around)
local function cellsAdd(set: { [string]: { any } }, p: Vector3, item: any)
	local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local key = (cx + dx) .. "," .. (cz + dz)
			set[key] = set[key] or {}
			table.insert(set[key], item)
		end
	end
end
for _, row in Activities.Places do
	if row.pad then
		cellsAdd(padCells, Rules.v3(row.pad.p), row)
	end
	for i, ring in row.rings or {} do
		cellsAdd(ringCells, Rules.v3(ring.c), { ring = ring, key = row.id .. "#" .. i })
	end
	if row.hoop then
		cellsAdd(ringCells, Rules.v3(row.hoop.c), { ring = row.hoop, key = row.id .. "#hoop" })
	end
end

-- the car (its chassis' middle at pos) is on that row's START pad (extra: studs more, for "has it left?")
local function onPad(row: any, pos: Vector3, extra: number?): boolean
	local pad = row.pad
	if not pad then
		return false
	end
	local c = Rules.v3(pad.p)
	local dx, dz = pos.X - c.X, pos.Z - c.Z
	local r = (pad.r or ARM.Radius) + (extra or 0)
	return dx * dx + dz * dz <= r * r and math.abs(pos.Y - c.Y) <= ARM.Up + (extra or 0)
end
ActivityService._onPad = onPad

local function padAt(pos: Vector3): any?
	local list = padCells[math.floor(pos.X / CELL) .. "," .. math.floor(pos.Z / CELL)]
	for _, row in list or {} do
		if onPad(row, pos) then
			return row
		end
	end
	return nil
end

-- what keeps a player from a run now (nil = nothing): the notice key ("" = refused without a notice)
local function busy(p: Player): string?
	if (tonumber(p:GetAttribute("Heat")) or 0) > 0 then
		return "chase"
	end
	local RS = svc("RaceService")
	if RS and RS.isRacing and RS:isRacing(p) then
		return "racing"
	end
	if p:GetAttribute("TutorialActive") then
		return "tutorial"
	end
	if p:GetAttribute("Cuffed") then
		return "arrest"
	end
	if p:GetAttribute("MissionId") or p:GetAttribute("Skydive") or p:GetAttribute("SkyRide") or p:GetAttribute("SkyIntro") then -- (SKYDIVE 3 2026-11-26: nor in the skydive's intro) (SKYDIVE 2 2026-11-23: nor on the skydive's ascent)
		return ""
	end
	return nil
end
ActivityService._busy = busy

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local rayAt = -math.huge
local function below(pos: Vector3): number
	local now = os.clock()
	if now - rayAt > 1 then
		rayAt = now
		local ex: { Instance } = {}
		local cars = workspace:FindFirstChild("Cars")
		if cars then
			table.insert(ex, cars)
		end
		for _, pl in Players:GetPlayers() do
			if pl.Character then
				table.insert(ex, pl.Character)
			end
		end
		rayParams.FilterDescendantsInstances = ex
	end
	local r = workspace:Raycast(pos, Vector3.new(0, -40, 0), rayParams)
	return if r then pos.Y - r.Position.Y else 99
end

local ctx: any = {
	Rules = Rules,
	K = K,
	Referee = Referee,
	now = function(): number
		return workspace:GetServerTimeNow()
	end,
	below = below,
}
function ctx.event(run: any, kind: string, data: any)
	data.id = run.row.id
	if kind == "cp" then
		run.kept = true -- (G2b: a chained lap is on trial until its first checkpoint)
	end
	local p = run.player
	if p and p.Parent then
		Net.fire(p, "Activity", kind, data)
	end
end
-- where the run's car was at server time t (its sample history, the nearest sample)
function ctx.carAt(run: any, t: number): Vector3?
	local best, bd = nil, math.huge
	for _, h in run.hist or {} do
		local d = math.abs(h.t - t)
		if d < bd then
			best, bd = h.pos, d
		end
	end
	return if bd <= 0.6 then best else nil
end
-- REAL PINS 2026-11-28 (contract B3): a player's run now (BowlPins drops a claim its run outlived); the pins (set in :Start())
function ctx.runOf(p: Player): any?
	return runs[p]
end
ctx.pins = nil
ActivityService._ctx = ctx

-- profile.activities, rebuilt from what was stored (every id a short string, every number finite, the lists bounded)
local MAX_IDS = 64
local function sanitize(raw: any): any
	local out = { v = 1, best = {}, runs = {}, first = {}, farm = {}, hour = { t = 0, paid = 0 } }
	if type(raw) ~= "table" then
		return out
	end
	local function okId(k: any): boolean
		return type(k) == "string" and #k > 0 and #k <= 40
	end
	local function fin(n: any): boolean
		return type(n) == "number" and n == n and n > -1e12 and n < 1e12
	end
	local count = 0
	for k, n in (if type(raw.best) == "table" then raw.best else {}) do
		if okId(k) and fin(n) and count < MAX_IDS then
			out.best[k] = n
			count += 1
		end
	end
	count = 0
	for k, n in (if type(raw.runs) == "table" then raw.runs else {}) do
		if okId(k) and fin(n) and count < MAX_IDS then
			out.runs[k] = math.clamp(math.floor(n), 0, 1e7)
			count += 1
		end
	end
	count = 0
	for k, f in (if type(raw.first) == "table" then raw.first else {}) do
		if okId(k) and f == true and count < MAX_IDS then
			out.first[k] = true
			count += 1
		end
	end
	count = 0
	for k, f in (if type(raw.farm) == "table" then raw.farm else {}) do
		if okId(k) and type(f) == "table" and fin(f.n) and fin(f.t) and count < MAX_IDS then
			out.farm[k] = { n = math.clamp(f.n, 0, 1000), t = f.t }
			count += 1
		end
	end
	if type(raw.hour) == "table" and fin(raw.hour.t) and fin(raw.hour.paid) then
		out.hour = { t = raw.hour.t, paid = math.clamp(raw.hour.paid, 0, 1e7) }
	end
	return out
end
ActivityService.sanitize = sanitize

local function record(p: Player): any?
	local DS = svc("DataService")
	local profile = DS and DS:get(p)
	if type(profile) ~= "table" then
		return nil
	end
	if type(profile.activities) ~= "table" then
		profile.activities = sanitize(nil)
	end
	return profile.activities
end

-- lower is better (times, strokes) or higher (points, pins, rings)?
local function lowerBetter(row: any): boolean
	return row.kind == "trial" or row.kind == "orbs"
end
local function scoreOf(row: any, result: any): number?
	if row.kind == "trial" or row.kind == "orbs" then
		return if result.time and (row.kind ~= "orbs" or result.got == #row.orbs) then result.time else nil
	elseif row.kind == "bowl" then
		return result.pins
	elseif row.kind == "pad" then
		return if row.target then result.points else (if result.ok then 1 + (if result.hoop then 1 else 0) else nil)
	elseif row.kind == "updraft" then
		return (result.rings or 0) + (if result.landed then 1 else 0)
	end
	return nil
end

local function finish(p: Player, run: any, result: any, s: any)
	runs[p] = nil
	if p.Parent then
		p:SetAttribute("Activity", nil)
	end
	local row = run.row
	local now = ctx.now()
	again[p] = again[p] or {}
	again[p][row.id] = now + K.trial.Again
	local data: any = { ok = result.ok == true, why = result.why, time = result.time, points = result.points, strokes = result.strokes,
		pins = result.pins, strikes = result.strikes, rings = result.rings, landed = result.landed, got = result.got, hoop = result.hoop, cash = 0 }
	-- (ACTIVITIES 2 2026-11-23, contract G2b) ended without a word: dropped on the START pad, or a chained lap nobody took up
	if not result.ok and (result.quiet == true or (run.chained == true and not run.kept)) then
		data.quiet = true
	end
	local rec = record(p)
	if result.ok and rec then
		local runCash, _, firstBonus = Rules.pay(row, result, rec, now)
		rec.runs[row.id] = (rec.runs[row.id] or 0) + 1
		local okM, m = pcall(function()
			return if CashBoost then CashBoost.multi(p) else 1
		end)
		local mult = if okM and type(m) == "number" and m == m and m >= 1 then m else 1
		-- the run's pay x the multipliers (as races and stunts); a first clear's bonus flat on top
		local cash = math.floor(runCash * mult + 0.5) + firstBonus
		local DS = svc("DataService")
		if cash > 0 and DS then
			pcall(DS.addCash, DS, p, cash, "Activity")
		end
		data.cash = cash
		data.first = firstBonus > 0
		-- the best: the races' boards for times, the profile for every kind
		local sc = scoreOf(row, result)
		if sc then
			local old = rec.best[row.id]
			local better = old == nil or (if lowerBetter(row) then sc < old else sc > old)
			if better then
				rec.best[row.id] = sc
			end
			data.best = better
			data.prev = old
			if (row.kind == "trial" or row.kind == "orbs") and result.time then
				-- (the boards refuse a time under length / MaxAvgSpeed: ZERO-G has no length, the dome's 300 stands in)
				local okB, b = pcall(Board.submit, { svc = svc }, p, row.id, result.time, row.length or 300)
				if okB and type(b) == "table" then
					data.ms, data.rank, data.record = b.ms, b.rank, b.record == true
				end
			end
		end
	end
	ctx.event(run, "finish", data)
	-- a circuit's finish line is its start line: the next lap is already under way
	if result.ok and row.kind == "trial" and row.closed ~= false and result.time and s and not busy(p) then
		local nr = { row = row, t0 = run.t0 + result.time, r = { lap = 1, next = 1, lastCp = 0 }, rolled = false, player = p, hist = run.hist,
			chained = true, kept = false } -- (G2b: on trial until its first checkpoint)
		runs[p] = nr
		p:SetAttribute("Activity", row.id)
		ctx.event(nr, "start", { t0 = nr.t0, kind = row.kind, chained = true })
	end
end
ActivityService._finish = finish

local function drop(p: Player, why: string)
	local run = runs[p]
	if run then
		finish(p, run, { ok = false, why = why }, nil)
	end
end

---------------------------------------------------------------------------------------------
-- ACTIVITIES 2 2026-11-23 (contract G2b): ARMING (the START pads)
---------------------------------------------------------------------------------------------
local function clearDwell(p: Player)
	local d = dwell[p]
	dwell[p] = nil
	if d and d.shown and p.Parent then
		p:SetAttribute("ActivityArm", nil)
		p:SetAttribute("ActivityArmT0", nil)
	end
end

local function disarm(p: Player)
	if armed[p] then
		armed[p] = nil
		if p.Parent then
			p:SetAttribute("ActivityArmed", nil)
			p:SetAttribute("ActivityArmedUntil", nil)
		end
	end
end

-- the pad of `row` acts for p (stopped on it Arm.Dwell s)
local function padActs(p: Player, row: any, s: any)
	local run = runs[p]
	if run and run.row == row then
		finish(p, run, { ok = false, why = "quit", quiet = true }, nil)
		disarm(p)
		return
	end
	local a = armed[p]
	if a and a.row == row then
		disarm(p)
		return
	end
	local why = busy(p)
	if why then
		told[p] = told[p] or {}
		if why ~= "" and os.clock() - (told[p][row.id] or -math.huge) > 10 then
			told[p][row.id] = os.clock()
			Notices.tell(p, why)
		end
		return
	end
	if run then
		finish(p, run, { ok = false, why = "quit", quiet = true }, nil) -- (left for this place)
	end
	armed[p] = { row = row, onPad = true, untilT = nil }
	p:SetAttribute("ActivityArmedUntil", 0)
	p:SetAttribute("ActivityArmed", row.id)
end

-- one sample against the START pads: the dwell, the pad's act, the armed clock
local function stepPads(p: Player, s: any)
	local row = padAt(s.pos)
	local l = latch[p]
	if l then
		local lr = Activities.byId[l]
		if not lr or not onPad(lr, s.pos, ARM.Leave) then
			latch[p] = nil
			l = nil
		end
	end
	local d = dwell[p]
	if row and s.speed < ARM.Speed and l ~= row.id then
		if not d or d.row ~= row then
			clearDwell(p)
			d = { row = row, t0 = s.t, shown = false }
			dwell[p] = d
			-- the ring shows only where the pad will act (not for a player a chase, a quest ... keeps out)
			local run = runs[p]
			if (run and run.row == row) or (armed[p] and armed[p].row == row) or busy(p) == nil then
				d.shown = true
				p:SetAttribute("ActivityArmT0", s.t)
				p:SetAttribute("ActivityArm", row.id)
			end
		elseif s.t - d.t0 >= ARM.Dwell then
			clearDwell(p)
			latch[p] = row.id
			padActs(p, row, s)
		end
	elseif d then
		clearDwell(p)
	end
	local a = armed[p]
	if a then
		local on = onPad(a.row, s.pos, ARM.Leave)
		if a.onPad and not on then
			a.onPad = false
			a.untilT = s.t + ARM.Time
			p:SetAttribute("ActivityArmedUntil", a.untilT)
		elseif not a.onPad and on then
			a.onPad = true -- (back on its pad: the clock holds again)
			a.untilT = nil
			p:SetAttribute("ActivityArmedUntil", 0)
		elseif not a.onPad and s.t > a.untilT then
			disarm(p)
		end
	end
end

-- a pass through a BOOST ring: BOOST and FLY full (any driver, run or not)
local function stepRings(p: Player, s: any)
	if not s.prev then
		return
	end
	local list = ringCells[math.floor(s.pos.X / CELL) .. "," .. math.floor(s.pos.Z / CELL)]
	if not list then
		return
	end
	for _, it in list do
		if Rules.ringCross(it.ring, s.prev, s.pos, 2) then
			refilled[p] = refilled[p] or {}
			if s.t - (refilled[p][it.key] or -math.huge) >= RING_REFILL then
				refilled[p][it.key] = s.t
				local VS = svc("VehicleService")
				if VS and VS.refillJets then
					local ok, err = pcall(VS.refillJets, VS, p)
					if not ok then
						warn("[ActivityService] refillJets: " .. tostring(err))
					end
				end
			end
		end
	end
end

-- (G2b: only the place the player is armed for is asked; the start uses the arming up)
local function tryStart(p: Player, s: any, row: any)
	local judge = judges[row.kind]
	if not judge then
		return
	end
	local wait = again[p] and again[p][row.id]
	if wait and s.t < wait then
		return
	end
	local run = judge.start(ctx, p, row, s)
	if run then
		disarm(p)
		clearDwell(p)
		run.player = p
		run.hist = {}
		runs[p] = run
		p:SetAttribute("Activity", row.id)
		ctx.event(run, "start", { t0 = run.t0, kind = row.kind, lane = run.lane })
	end
end

-- one sample of one player's car
function ActivityService.step(p: Player, car: Model?, now: number)
	local ch = car and car.PrimaryPart
	local CS = svc("CharacterService")
	local driving = ch ~= nil and (CS == nil or not CS.isDriving or CS:isDriving(p))
	if not driving or not ch then
		last[p] = nil
		clearDwell(p)
		disarm(p)
		latch[p] = nil
		if runs[p] then
			drop(p, "car")
		end
		return
	end
	local pos = ch.Position
	local prev = last[p]
	local dt = if prev then math.max(1e-3, now - prev.t) else 1 / HZ
	local vel = if prev then (pos - prev.pos) / dt else Vector3.zero
	local s = { pos = pos, prev = prev and prev.pos, t = now, tPrev = prev and prev.t or now, up = ch.CFrame.UpVector, vel = vel, speed = vel.Magnitude }
	last[p] = { pos = pos, t = now }
	stepPads(p, s) -- (G2b: the START pads first: a stop on one may arm, disarm or end the run)
	stepRings(p, s)
	local run = runs[p]
	if run then
		if busy(p) then
			drop(p, "busy")
			return
		end
		table.insert(run.hist, { t = now, pos = pos })
		if #run.hist > 4 * HZ then
			table.remove(run.hist, 1)
		end
		local judge = judges[run.row.kind]
		local ok, result = pcall(judge.sample, ctx, run, s)
		if not ok then
			warn("[ActivityService] " .. run.row.id .. ": " .. tostring(result))
			drop(p, "error")
		elseif result then
			finish(p, run, result, s)
		end
	else
		local a = armed[p]
		if a then
			if busy(p) then
				disarm(p) -- (a chase, a quest ... began: the arming is lost, without a word)
			else
				tryStart(p, s, a.row)
			end
		end
	end
end

function ActivityService:runOf(p: Player): any?
	return runs[p]
end

-- (G2b) the place p is armed for (its row's id), nil when not armed
function ActivityService:armedFor(p: Player): string?
	local a = armed[p]
	return a and a.row.id
end

function ActivityService:Init()
	Net.on("ActivityReport", function(p: Player, what: string, data: any)
		local run = runs[p]
		if not run then
			return
		end
		local judge = judges[run.row.kind]
		if not judge or not judge.report then
			return
		end
		local prev = last[p]
		local s = { pos = prev and prev.pos or Vector3.zero, t = ctx.now() }
		local ok, result = pcall(judge.report, ctx, run, what, data, s)
		if not ok then
			warn("[ActivityService] report " .. run.row.id .. ": " .. tostring(result))
		elseif result then
			finish(p, run, result, s)
		end
	end)
	Net.handle("ActivityBoard", function(p: Player, id: string): any
		local row = Activities.byId[id]
		if not row then
			return { ok = false }
		end
		local rec = record(p)
		local mine = rec and rec.best[id]
		if row.kind == "trial" or row.kind == "orbs" then
			local DS = svc("DataService")
			local profile = DS and DS:get(p)
			local ms = if type(profile) == "table" and type(profile.raceBest) == "table" then Board.validMs(profile.raceBest[id]) else nil
			local q = Board.query(id, p, ms, 2)
			q.kind = "time"
			return q
		end
		-- scores: the players in this server (their own bests) and the asker's
		local list = {}
		for _, other in Players:GetPlayers() do
			local r2 = record(other)
			local b = r2 and r2.best[id]
			if b then
				table.insert(list, { userId = other.UserId, name = other.DisplayName, score = b })
			end
		end
		local low = lowerBetter(row)
		table.sort(list, function(a, b)
			if a.score ~= b.score then
				return if low then a.score < b.score else a.score > b.score
			end
			return a.userId < b.userId
		end)
		local rows = {}
		for i = 1, math.min(5, #list) do
			table.insert(rows, { rank = i, name = list[i].name, score = list[i].score, userId = list[i].userId })
		end
		return { ok = true, kind = "score", rows = rows, me = { score = mine } }
	end)
	local DS = svc("DataService")
	if DS and DS.addSanitizer then
		DS:addSanitizer(function(profile: any, raw: any)
			profile.activities = sanitize(type(raw) == "table" and raw.activities or nil)
		end, "ActivityService")
	end
	Players.PlayerRemoving:Connect(function(p)
		runs[p] = nil
		last[p] = nil
		again[p] = nil
		told[p] = nil
		armed[p] = nil
		dwell[p] = nil
		latch[p] = nil
		refilled[p] = nil
	end)
end

function ActivityService:Start()
	-- REAL PINS 2026-11-28 (contract B3): the pins made; a failure here leaves every other place as it is (no bowling)
	if BowlPins then
		local ok, err = pcall(BowlPins.init, ctx)
		if ok then
			ctx.pins = BowlPins
		else
			warn("[ActivityService] BowlPins.init: " .. tostring(err))
		end
	end
	-- J3 2026-11-28: the golf balls made (their own loop); a failure leaves every other place as it is (no balls)
	if GolfBalls then
		local ok, err = pcall(GolfBalls.init, ctx)
		if not ok then
			warn("[ActivityService] Golf.init: " .. tostring(err))
		end
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 1 / HZ then
			return
		end
		acc = 0
		local VS = svc("VehicleService")
		if not VS or not VS.getCar then
			return
		end
		local now = ctx.now()
		for _, p in Players:GetPlayers() do
			local ok, err = pcall(ActivityService.step, p, VS:getCar(p), now)
			if not ok then
				warn("[ActivityService] " .. p.Name .. ": " .. tostring(err))
			end
		end
	end)
end

return ActivityService
