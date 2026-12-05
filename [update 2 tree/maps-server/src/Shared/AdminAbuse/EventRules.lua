--!strict
-- AdminAbuse/EventRules: the MONEY RUN's rules as plain functions (Shared/AdminAbuse/EventConfig; 2026-11-13). The server's
-- Lib/AdminEvent, the bar and the checks in tools/ use the same.
--   Rules.goal() -> bags                          the whole game's goal
--   Rules.sharedNeed(i) -> bags                   the count shared mark i is reached at
--   Rules.sharedPassed(total) -> n                shared marks the count has reached
--   Rules.ownPassed(seconds) -> n                 own marks a go of this many seconds has reached
--   Rules.stageAt(seconds) -> 0..9                the police stage of a go that old (a stage every StageEvery s)
--   Rules.difficulty(CC, stage, power, seconds) -> (d, name)
--       the chase table the cops play by: the LAST EVENT'S for that stage and car (RunRules.difficulty: user, "Police difficulty should
--       increase the same"), copied once per such table, with the event's own money rules: Fine = the fine of the game's own mode the
--       stage is taken from (x FineScale), no chase pot (Earn 0 already; StuntMult 0, so tricks and driving income add nothing to it:
--       bags are the money), Restart (the wait after a catch), NoLeaveFine, and AdminEvent = stage + 1 in place of AdminRun (marks
--       the table as the event's). ChaseService compares tables, so the same stage and car give the same table every time.
--   Rules.free(d) -> d'                           that table with no fine (a chase the event's end couldn't end: an arrest locked in)
--   Rules.fineAt(CC, stage) -> $                  what a catch costs at that stage
--   Rules.record(profile, id, from) -> rec?       the player's saved record of this event (profile.adminEvent), cleaned; a fresh one
--                                                 when theirs is another event's; nil when theirs is a NEWER event's (this server is
--                                                 behind: it leaves the record alone)
--   Rules.bag(rng) -> kind id, $                  a bag of the event: its kind by share, its cash from that kind's range
--   Rules.bagMean() -> $                          the mean bag

local AA = script.Parent
local Config = require(AA:WaitForChild("Config"))
local RunRules = require(AA:WaitForChild("RunRules"))
local E = require(AA:WaitForChild("EventConfig"))

local Rules = {}

function Rules.goal(): number
	return E.goal()
end

function Rules.sharedNeed(i: number): number
	local m = E.Shared.Marks[i]
	return if m then math.max(1, math.ceil(m.at * E.goal() - 1e-6)) else math.huge
end

function Rules.sharedPassed(total: number): number
	local n = 0
	for i in E.Shared.Marks do
		if total >= Rules.sharedNeed(i) then
			n = i
		else
			break
		end
	end
	return n
end

function Rules.ownPassed(seconds: number): number
	local n = 0
	for i, m in E.Own.Marks do
		if seconds >= m.at then
			n = i
		else
			break
		end
	end
	return n
end

function Rules.stageAt(seconds: number): number
	return math.clamp(math.floor(math.max(0, seconds) / E.StageEvery), 0, #Config.Run.Stages - 1)
end

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

local made: { [any]: any } = {} -- the run's table -> the event's
local freed: { [any]: any } = {} -- the event's table -> the same with no fine

function Rules.difficulty(CC: any, stage: number, power: number, seconds: number?): (any, string)
	local base, name = RunRules.difficulty(CC, stage, power, seconds)
	local d = made[base]
	if not d then
		d = copy(base)
		d.AdminRun = nil
		d.AdminEvent = tonumber(base.AdminRun) or 1
		local mode = CC.Difficulty[name]
		d.Fine = math.max(0, math.floor((tonumber(mode and mode.Fine) or 0) * (E.FineScale or 1) + 0.5))
		d.StuntMult = 0
		d.Restart = E.Restart
		d.NoLeaveFine = if E.LeaveFine then nil else true
		made[base] = d
	end
	return d, name
end

function Rules.free(d: any): any
	if type(d) ~= "table" or d.Fine == 0 then
		return d
	end
	local f = freed[d]
	if not f then
		f = copy(d)
		f.Fine = 0
		freed[d] = f
	end
	return f
end

function Rules.fineAt(CC: any, stage: number): number
	local d = Rules.difficulty(CC, stage, 1, stage * E.StageEvery + 61)
	return d.Fine
end

local function whole(v: any, low: number, high: number): number
	local n = tonumber(v)
	if not n or n ~= n then
		return low
	end
	return math.clamp(math.floor(n), low, high)
end

function Rules.record(profile: any, id: string, from: number): any
	if type(profile) ~= "table" then
		return nil
	end
	local r = profile.adminEvent
	if type(r) == "table" and r.id ~= id and (tonumber(r.from) or 0) > from then
		return nil
	end
	if type(r) ~= "table" or r.id ~= id then
		r = { id = id, from = from }
		profile.adminEvent = r
	end
	r.from = from
	r.own = whole(r.own, 0, #E.Own.Marks)
	r.shared = whole(r.shared, 0, #E.Shared.Marks)
	r.bags = whole(r.bags, 0, 1e9)
	r.cash = whole(r.cash, 0, 1e12)
	r.best = whole(r.best, 0, 1e6)
	r.film = if r.film == true then true else nil
	return r
end

function Rules.bag(rng: Random): (string, number)
	local kinds = E.Bags.Kinds
	local x = rng:NextNumber()
	local pick = kinds[1]
	local acc = 0
	for _, k in kinds do
		acc += k.share
		pick = k
		if x < acc then
			break
		end
	end
	local step = math.max(1, pick.step or 1)
	local steps = math.max(0, (pick.cash[2] - pick.cash[1]) // step)
	return pick.id, pick.cash[1] + step * rng:NextInteger(0, steps)
end

function Rules.bagMean(): number
	local sum, shares = 0, 0
	for _, k in E.Bags.Kinds do
		sum += k.share * (k.cash[1] + k.cash[2]) / 2
		shares += k.share
	end
	return sum / math.max(1e-9, shares)
end

return Rules
