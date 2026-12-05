--!strict
-- AdminAbuse/RunRules: the rules of Admin Abuse's run as plain functions (Config.Run). The server's Lib/AdminRun and the checks in tools/ use the same.
--   RunRules.marksPassed(seconds) -> n            marks whose time this go has reached
--   RunRules.power(stats) -> 0..1                 how much car it is: Config.stats(...) of the player's profile (topSpeed, handlingLevel, boostLevel)
--   RunRules.difficulty(CC, stage, power) -> (d, name)
--       the chase table the cops play by at this stage for this car: the game's own mode and level of Config.Run.Stages, every per-level list held at
--       that level (the chase never escalates by itself: the stage does), the stage's cops, speed and catch-up, the weak car's extras, no time ramp,
--       no upgrade easing, no pot, no fine. name = that mode (ChaseService's st.name: the HUD's stars and the quests read it). Built once per stage and
--       power step (0.1), so ChaseService can compare tables.

local Config = require(script.Parent:WaitForChild("Config"))

local RunRules = {}
local R = Config.Run

function RunRules.marksPassed(seconds: number): number
	local n = 0
	for i, m in R.Marks do
		if seconds >= m.at then
			n = i
		else
			break
		end
	end
	return n
end

function RunRules.power(stats: any): number
	if type(stats) ~= "table" then
		return 0
	end
	local P = R.Power
	local top = math.clamp(((tonumber(stats.topSpeed) or P.TopFrom) - P.TopFrom) / (P.TopTo - P.TopFrom), 0, 1)
	local handling = math.clamp((tonumber(stats.handlingLevel) or 0) / 5, 0, 1)
	local jets = math.clamp((tonumber(stats.boostLevel) or 0) / 5, 0, 1)
	return math.clamp(top * P.Top + handling * P.Handling + jets * P.Jets, 0, 1)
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

function RunRules.difficulty(CC: any, stage: number, power: number, seconds: number?): (any, string)
	stage = math.clamp(math.floor(stage), 0, #R.Stages - 1)
	local step = math.floor(math.clamp(power, 0, 1) * 10 + 0.5) / 10
	-- the first minute's part (Config.Run.Opening): which gap the cops hold, by the run's seconds
	local opening = nil
	if stage == 0 and R.Opening then
		local s = tonumber(seconds) or 0
		for i, o in R.Opening do
			opening = i
			if s < o.upTo then
				break
			end
		end
	end
	local key = stage .. ":" .. step .. (if opening then ":o" .. opening else "")
	local hit = cache[key]
	if hit then
		return hit.d, hit.name
	end
	local row = R.Stages[stage + 1]
	local name, level = row.from[1], row.from[2]
	local base = CC.Difficulty[name]
	local n = CC.MaxHeat
	local d = hold(base, level, n)
	local levels = table.create(n, 1e9)
	levels[1] = 0
	d.Levels = levels
	if not row.own then
		local weak = 1 - step
		d.Units = table.create(n, row.units + math.floor(weak * R.WeakUnits + 0.5))
		d.TopSpeed = table.create(n, row.top)
		d.Accel = table.create(n, row.accel)
		d.CatchUpBoost = row.catchUp
	end
	-- the time to pull you out x this stage's share for this car (Config.Run.Bar: slow at first, far quicker by the end, quickest for a stock car)
	if R.Bar then
		local a, b = R.Bar.stock[stage + 1] or 1, R.Bar.maxed[stage + 1] or 1
		local m = a + (b - a) * step
		d.PullOver.Hold = d.PullOver.Hold * m
		d.PullOver.RunTime = (d.PullOver.RunTime or 0.5) * m
		d.PullOver.DoorWait = (d.PullOver.DoorWait or 0) * m
	end
	-- the first minute: the game's first-ever-chase rules at this part's gap (ChaseService:stock reads RunGentle; PoliceService holds the cops there)
	if opening then
		d.RunGentle = { Gap = R.Opening[opening].gap }
	end
	-- (own: the game's mode at that level exactly as it plays outside the run, its cops, speeds, catch-up and pull-over; no extras for the car)
	-- The game's chase-time rules stay out: its stock-car steps, a cop more each minute past the last level, NORMAL's one cop for 1:30 (the run's
	-- stages and car rules do that)
	d.StockSteps = nil
	d.Overtime = nil
	d.EarlyUnits = nil
	if base.Roadblocks then
		-- (held at level 1 from here: on if the mode had them by that level)
		d.Roadblocks.FromLevel = if level >= (base.Roadblocks.FromLevel or 1) then 1 else 99
	end
	-- teleports late in the run, gentler (Config.Run.Teleports; 11-07, user: "less scale + tp at end"): the copies above, never the mode's own tables
	local T = R.Teleports
	if T and stage >= (T.from or math.huge) then
		local rc = d.Recycle
		if type(rc) == "table" then
			if type(rc.After) == "number" then
				rc.After *= T.after or 1
			end
			if type(rc.Far) == "number" then
				rc.Far *= T.far or 1
			end
			rc.Every = (tonumber(rc.Every) or 2) * (T.every or 1) -- (PoliceService's own default when a mode has none: 2)
			if type(rc.Land) == "table" and type(rc.Land[1]) == "number" and type(rc.Land[2]) == "number" then
				rc.Land = { rc.Land[1] * (T.land or 1), rc.Land[2] * (T.land or 1) }
			end
		end
		local on = d.Oncoming
		if type(on) == "table" then
			if type(on.Every) == "number" then
				on.Every *= T.oncoming or 1
			end
			if type(on.Teleport) == "table" and type(on.Teleport.Share) == "number" then
				on.Teleport.Share *= T.share or 1
			end
		end
	end
	-- boxed in late in the run, only slower (Config.Run.Box)
	local B = R.Box
	if B and stage >= (B.from or math.huge) and type(d.PullOver) == "table" and type(d.PullOver.BoxSpeed) == "number" then
		d.PullOver.BoxSpeed *= B.speed or 1
	end
	d.Earn = { PerSecond = 0, Growth = 0, GrowthCap = 0, MinSpeed = base.Earn.MinSpeed, Range = base.Earn.Range }
	d.Fine = 0
	d.StuntMult = 1
	d.Ramp = nil
	d.Ease = nil
	d.Weak = nil
	d.Unlock = nil
	d.AdminRun = stage + 1 -- (marks the table as the run's)
	cache[key] = { d = d, name = name }
	return d, name
end

return RunRules
