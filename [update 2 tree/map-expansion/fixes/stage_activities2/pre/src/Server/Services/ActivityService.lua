--!strict
--[[
	ActivityService (contract G2, 2026-11-23: [update 2 tree\map-expansion\contracts\G2_things_to_do.md, reports\G2.md):
	THINGS TO DO WITH THE CAR, judged here. Every place is a row of Shared/Activities; its kind's judge is a small module
	of Lib/Activity (Trial, Pad, Updraft, Orbs, Golf, Bowl), all with one shape: start(ctx, player, row, sample) -> run?,
	sample(ctx, run, sample) -> result?, report(ctx, run, what, data, sample) -> result? (a client's report).
	  * Every Hz times a second each driver's car is sampled (its chassis: position, the step since the last sample, its
	    roof axis). With no run, the rows whose start lies near are asked whether this sample starts one; with a run, its
	    judge advances it. One run at a time per player.
	  * Never in a police chase (Heat), a race, a story quest (MissionId), the tutorial, cuffed or skydiving: a start is
	    refused (a notice for the chase / race / tutorial / cuffs, at most every 10 s a place), and a run going on is dropped
	    when one of them begins. Out of the driver's seat: dropped.
	  * The end: Shared/ActivityRules.pay (the kind's pay x its result's share x the place's repeat decay, under the rolling
	    hour's cap; a place's first clear on top) x Shared/CashBoost.multi (the passes, a timed boost, Admin Abuse's x: as
	    races and stunts), DataService:addCash. PAY NUMBERS ARE PROPOSALS (Shared/Activities.Pay).
	  * Records: profile.activities (owned here: { best, runs, first, farm, hour }); the time trials and ZERO-G's full
	    clears also go on the races' own best-time boards (Lib/RaceBoard: its OrderedDataStore, scope = the row's id;
	    profile.raceBest[id]), so a place's board shows the fastest anywhere.
	  * Net: "Activity" (kind, data) to the player: start / cp / ring / orb / hoop / touch / stroke / holed / hole / roll /
	    deck / pins / finish; ActivityReport (what, data) from the client (golf: stroke / out / holed; bowling: pins);
	    ActivityBoard (id) -> the place's board (the best times / scores, the asker's own best).
	  * Player attribute Activity = the running place's id (the client's HUD; nil between runs).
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
for _, k in { "Trial", "Pad", "Updraft", "Orbs", "Golf", "Bowl" } do
	judges[string.lower(k)] = require(ActLib:WaitForChild(k) :: any)
end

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
local HZ = K.trial.Hz
local CELL = 512
local NEAR = 420 -- a row is asked to start a run when its start lies within this of the car

local runs: { [Player]: any } = {}
local last: { [Player]: any } = {} -- the last sample: { pos, t }
local again: { [Player]: { [string]: number } } = {} -- [row id] = server time a new run may start there
local told: { [Player]: { [string]: number } } = {} -- [row id] = os.clock() of the last refusal notice
local cells: { [string]: { any } } = {}

-- the rows by the cell of their start (and the eight around it)
local function startOf(row: any): Vector3
	return Rules.v3(row.start.p)
end
for _, row in Activities.Places do
	local p = startOf(row)
	local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local key = (cx + dx) .. "," .. (cz + dz)
			cells[key] = cells[key] or {}
			table.insert(cells[key], row)
		end
	end
end

local function rowsNear(pos: Vector3): { any }
	local list = cells[math.floor(pos.X / CELL) .. "," .. math.floor(pos.Z / CELL)]
	if not list then
		return {}
	end
	local out = {}
	for _, row in list do
		if (startOf(row) - pos).Magnitude <= NEAR then
			table.insert(out, row)
		end
	end
	return out
end
ActivityService._rowsNear = rowsNear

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
	if p:GetAttribute("MissionId") or p:GetAttribute("Skydive") then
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
	return row.kind == "trial" or row.kind == "golf" or row.kind == "orbs"
end
local function scoreOf(row: any, result: any): number?
	if row.kind == "trial" or row.kind == "orbs" then
		return if result.time and (row.kind ~= "orbs" or result.got == #row.orbs) then result.time else nil
	elseif row.kind == "golf" then
		return result.strokes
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
		local nr = { row = row, t0 = run.t0 + result.time, r = { lap = 1, next = 1, lastCp = 0 }, rolled = false, player = p, hist = run.hist }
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

local function tryStart(p: Player, s: any)
	for _, row in rowsNear(s.pos) do
		local judge = judges[row.kind]
		if not judge then
			continue
		end
		local wait = again[p] and again[p][row.id]
		if wait and s.t < wait then
			continue
		end
		local run = judge.start(ctx, p, row, s)
		if run then
			local why = busy(p)
			if why then
				told[p] = told[p] or {}
				if why ~= "" and os.clock() - (told[p][row.id] or -math.huge) > 10 then
					told[p][row.id] = os.clock()
					Notices.tell(p, why)
				end
				again[p] = again[p] or {}
				again[p][row.id] = s.t + 2
				continue
			end
			run.player = p
			run.hist = {}
			runs[p] = run
			p:SetAttribute("Activity", row.id)
			ctx.event(run, "start", { t0 = run.t0, kind = row.kind, lane = run.lane })
			return
		end
	end
end

-- one sample of one player's car
function ActivityService.step(p: Player, car: Model?, now: number)
	local ch = car and car.PrimaryPart
	local CS = svc("CharacterService")
	local driving = ch ~= nil and (CS == nil or not CS.isDriving or CS:isDriving(p))
	if not driving or not ch then
		last[p] = nil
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
		tryStart(p, s)
	end
end

function ActivityService:runOf(p: Player): any?
	return runs[p]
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
	end)
end

function ActivityService:Start()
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
