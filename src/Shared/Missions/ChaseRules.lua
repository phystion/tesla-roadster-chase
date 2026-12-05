--!strict
-- Missions.ChaseRules (heist copy, MISSION agent): the police of a chase quest (ESCAPE / DELIVER, Missions.Config
-- `chase`), the heist's version of Admin Abuse's RunRules (user, 2026-11-06: "add chases like ones in admin abuse +
-- garage local game ... for cop timers dont use default ones use the ones in the local file i gave you and adjust
-- for that"). Plain data + pure functions; MissionService and tools/mission_sim.lua use the same.
--
-- Data copied from [UPDATE TREES\admin-abuse\src\ReplicatedStorage\Shared\AdminAbuse\Config.luau (Config.Run, 2026-11-06):
--   Stages: the ten stage rows, from plain NORMAL to INSANE 4: the game's own mode and level everything else comes
--     from (pull-over rules, flying cops, oncoming cops, roadblocks, blocking), and on top: units (cops after you),
--     top (their top speed, studs/s), accel, catchUp (how much faster they drive to close a gap). own = true: that
--     mode exactly as the game plays it (stage 0).
--   Bar (the cop timers): the time to pull you out x this, by stage, from a stock car's row to a maxed car's.
--   Power: how much car it is (0 stock .. 1 every upgrade with the Aurora engine).
-- "Adjust for that" (this game's police are older than Admin Abuse's): there, the time to pull you out is the
-- pull-over hold + the officer's run + his wait at the door (main's ChaseConfig of 2026-11-06: NORMAL 4.6 s in all,
-- HARD 2.95, EXTREME 2.05, INSANE 1.3 = Timers below); here a full pull-over bar IS the arrest (ArrestService), so
-- the whole time goes into the hold: PullOver.Hold = Timers[mode] x Bar. The heist's bar only fills under
-- ChaseConfig.Chase.CatchBelow (14 studs/s) as before.
-- Each quest gives its own stage range and pace: chase = { from, to, every, grace, roofs } (stage = from + one per `every` s
-- of the quest's clock, never past `to`; grace = no pull-over in the chase's first seconds: StartGrace; roofs = true: the
-- cops reach the sky platforms, d.HighRoofs = Shared/PoliceFlightConfig.HighRoofs, THE BOSS's GETAWAY). Unlike the
-- run: no WeakUnits (story quests are fair for a stock car); power only picks between the Bar's stock and maxed rows.
-- No money: Earn 0, Fine 0, StuntMult 0 (the pot stays empty, so a catch pays nothing either), no Ramp / Ease /
-- Weak / StockSteps / Overtime / EarlyUnits / Unlock. Every per-level list is held at the stage's level and Levels
-- never escalate (the stage does).
--   ChaseRules.power(stats) -> 0..1                         stats = Config.stats(...) of the player's profile
--   ChaseRules.stageAt(spec, seconds) -> stage              0-based, as Stages' rows (row = stage + 1)
--   ChaseRules.holdFor(stage, power) -> seconds             the time to pull you out at this stage for this car
--   ChaseRules.difficulty(CC, id, spec, stage, power) -> (d, name)
--       the chase table (cached per mission, stage, grace and power step 0.1, so ChaseService can compare tables);
--       d.MissionChase = the mission id (ChaseService's Busted event carries it: BustedScreen shows no money lines)
-- BANK CHASE 2026-11-24 (the user: "no matter the person bank chases should scale up to 4 stars at last 2 mins", "the timer
-- and end delay are too slow", "a non maxed car should have it harder", "like a maxed caar bank chase is impossible for me
-- to get caught"): chase.ownFrom = a stage number; from that stage on the stage's row plays as `own`: its mode's police
-- EXACTLY as a free chase of that mode has them at the row's level (units, top speed, accel, catch-up, oncoming cops,
-- roadblocks, flying cops, the helicopter by Stars) and the mode's own PullOver.Hold (no Timers x Bar, so no longer hold
-- for a maxed car), the same for every car. What a free chase gives weak cars or eases (Weak, StockSteps, Ease, First,
-- Ramp) stays off as on every quest chase. A spec without ownFrom gets the table it got before, bit for bit.

local ChaseRules = {}

ChaseRules.Stages = {
	{ from = { "Normal", 1 }, own = true },
	{ from = { "Normal", 3 }, units = 2, top = 100, accel = 32, catchUp = 1.1 },
	{ from = { "Normal", 5 }, units = 3, top = 112, accel = 36, catchUp = 1.12 },
	{ from = { "Hard", 2 }, units = 4, top = 124, accel = 40, catchUp = 1.15 },
	{ from = { "Hard", 4 }, units = 5, top = 134, accel = 44, catchUp = 1.18 },
	{ from = { "Extreme", 1 }, units = 6, top = 142, accel = 48, catchUp = 1.2 },
	{ from = { "Extreme", 3 }, units = 7, top = 150, accel = 52, catchUp = 1.22 },
	{ from = { "Extreme", 5 }, units = 8, top = 157, accel = 56, catchUp = 1.25 },
	{ from = { "Insane", 2 }, units = 9, top = 163, accel = 60, catchUp = 1.27 },
	{ from = { "Insane", 4 }, units = 10, top = 168, accel = 64, catchUp = 1.3 },
}

ChaseRules.Bar = {
	stock = { 1, 1.8, 1.4, 1.1, 0.85, 0.7, 0.55, 0.45, 0.4, 0.35 },
	maxed = { 1, 1.8, 1.6, 1.45, 1.3, 1.15, 1, 0.9, 0.8, 0.7 },
}

ChaseRules.Power = { TopFrom = 120, TopTo = 191, Top = 0.7, Handling = 0.15, Jets = 0.15 }

-- Admin Abuse's time to pull you out by mode (hold + run + door wait), what the Bar multiplies
ChaseRules.Timers = { Normal = 4.6, Hard = 2.95, Extreme = 2.05, Insane = 1.3 }

-- The ESCAPE bar counts like Admin Abuse's run (Lib/AdminRun): seconds chased, moving MinSpeed+ over the ground
-- (measured over Sample s, not the physics velocity a wedged car can shake up), through any slow moment shorter
-- than SlowGrace, no officer on his way to them, and by a stunt piece the cops don't follow onto (PoliceService.isStuntAt,
-- 7 studs: nobody is pulled over there) only for its first StuntGrace s (2026-11-07: driving past a loop or along a
-- wall-ride strip counts, circling one doesn't; it stood still there at once, 11 % of the Ring road, and the user: "the
-- bar filled so slow"). A quest fails "caught" only once the arrest is locked in (MissionService arrestOf).
ChaseRules.Count = { MinSpeed = 12, SlowGrace = 3, Sample = 0.5, StuntGrace = 4 }

local Stages = ChaseRules.Stages

function ChaseRules.power(stats: any): number
	if type(stats) ~= "table" then
		return 0
	end
	local P = ChaseRules.Power
	local top = math.clamp(((tonumber(stats.topSpeed) or P.TopFrom) - P.TopFrom) / (P.TopTo - P.TopFrom), 0, 1)
	local handling = math.clamp((tonumber(stats.handlingLevel) or 0) / 5, 0, 1)
	local jets = math.clamp((tonumber(stats.boostLevel) or 0) / 5, 0, 1)
	return math.clamp(top * P.Top + handling * P.Handling + jets * P.Jets, 0, 1)
end

local function powerStep(power: number): number
	return math.floor(math.clamp(power, 0, 1) * 10 + 0.5) / 10
end

function ChaseRules.stageAt(spec: any, seconds: number): number
	local from = math.clamp(math.floor(tonumber(spec and spec.from) or 0), 0, #Stages - 1)
	local to = math.clamp(math.floor(tonumber(spec and spec.to) or from), from, #Stages - 1)
	local every = tonumber(spec and spec.every) or 0
	if every <= 0 then
		return from
	end
	return math.min(to, from + math.floor(math.max(0, seconds) / every))
end

function ChaseRules.holdFor(stage: number, power: number): number
	stage = math.clamp(math.floor(stage), 0, #Stages - 1)
	local row = Stages[stage + 1]
	local step = powerStep(power)
	local a, b = ChaseRules.Bar.stock[stage + 1] or 1, ChaseRules.Bar.maxed[stage + 1] or 1
	return (ChaseRules.Timers[row.from[1]] or 2) * (a + (b - a) * step)
end

-- Every per-level list (one number per escalation level) held at one level's value; everything else copied.
local function hold(t: any, level: number, n: number): any
	local out = {}
	for k, v in t do
		if type(v) == "table" then
			local list = #v == n
			if list then
				for _, x in v do
					if type(x) ~= "number" then
						list = false
						break
					end
				end
			end
			out[k] = if list then table.create(n, v[math.clamp(level, 1, n)]) else hold(v, level, n)
		else
			out[k] = v
		end
	end
	return out
end

local cache: { [string]: { d: any, name: string } } = {}

function ChaseRules.difficulty(CC: any, id: string, spec: any, stage: number, power: number): (any, string)
	stage = math.clamp(math.floor(stage), 0, #Stages - 1)
	local step = powerStep(power)
	local grace = tonumber(spec and spec.grace)
	-- BANK CHASE 2026-11-24: from spec.ownFrom on, the row plays as its mode's own (the header's note); the key tells the two apart
	local ownFrom = tonumber(spec and spec.ownFrom)
	local ownNow = ownFrom ~= nil and stage >= ownFrom
	local key = id .. ":" .. stage .. ":" .. step .. ":" .. tostring(grace) .. (if ownFrom ~= nil then ":own" .. tostring(ownFrom) else "")
	local hit = cache[key]
	if hit then
		return hit.d, hit.name
	end
	local row = Stages[stage + 1]
	local name, level = row.from[1], row.from[2]
	local base = CC.Difficulty[name]
	local n = CC.MaxHeat
	local d = hold(base, level, n)
	local levels = table.create(n, 1e9)
	levels[1] = 0
	d.Levels = levels
	if not row.own and not ownNow then
		d.Units = table.create(n, row.units)
		d.TopSpeed = table.create(n, row.top)
		d.Accel = table.create(n, row.accel)
		d.CatchUpBoost = row.catchUp
	end
	if not ownNow then
		d.PullOver.Hold = ChaseRules.holdFor(stage, step)
	end -- (ownNow: the mode's own Hold, held at the row's level by `hold` above; RunTime and DoorWait are the mode's in both)
	if grace then
		d.StartGrace = grace
	end
	d.StockSteps = nil
	d.Overtime = nil
	d.EarlyUnits = nil
	if base.Roadblocks then
		-- (held at level 1 from here: on if the mode had them by that level)
		d.Roadblocks.FromLevel = if level >= (base.Roadblocks.FromLevel or 1) then 1 else 99
	end
	local earn = base.Earn or {}
	d.Earn = { PerSecond = 0, Growth = 0, GrowthCap = 0, MinSpeed = earn.MinSpeed or 20, Range = earn.Range or 200 }
	d.Fine = 0
	d.StuntMult = 0
	d.Ramp = nil
	d.Ease = nil
	d.Weak = nil
	d.Weakened = nil
	d.Unlock = nil
	d.First = nil
	d.MissionChase = id
	d.MissionStage = stage
	-- (2026-11-07) chase.roofs: its cops reach the sky platforms (PoliceFlightConfig.HighRoofs, Lib/PoliceRoof)
	d.HighRoofs = if spec and spec.roofs == true then true else nil
	cache[key] = { d = d, name = name }
	return d, name
end

-- (tests) the stage's cop numbers: { mode, level, units, top, accel, catchUp } (own rows: the mode's own at its level)
-- BANK CHASE 2026-11-24: spec (optional) = the quest's chase spec: from its ownFrom on, the mode's own as `difficulty` has them
function ChaseRules.cops(CC: any, stage: number, spec: any?): any
	stage = math.clamp(math.floor(stage), 0, #Stages - 1)
	local row = Stages[stage + 1]
	local name, level = row.from[1], row.from[2]
	local base = CC.Difficulty[name]
	local ownFrom = tonumber(spec and spec.ownFrom)
	if row.own or (ownFrom ~= nil and stage >= ownFrom) then
		local function at(list: any): number
			return if type(list) == "table" then list[math.clamp(level, 1, #list)] else list
		end
		return { mode = name, level = level, units = at(base.Units), top = at(base.TopSpeed), accel = at(base.Accel), catchUp = base.CatchUpBoost or 1 }
	end
	return { mode = name, level = level, units = row.units, top = row.top, accel = row.accel, catchUp = row.catchUp }
end

return ChaseRules
