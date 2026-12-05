--!strict
--[[
	ChaseService: the chase loop (2026-10-20 redesign). Each player picks a police mode with
	the POLICE button (PoliceMode remote: "None" | "Normal" | "Hard" | "Extreme" | "Insane" =
	ChaseConfig.Difficulties, saved in the profile's settings.police; new players get
	ChaseConfig.Chase.DefaultMode). With a police mode only AI police chase them. A chase's
	difficulty table is eased a little for upgraded cars (ChaseConfig Difficulty.Ease: carShare
	-> ease -> eased; player attribute ChaseEase while > 0). One chase per pick (user 2026-10-21: "eventually it re-activates hard
	it shouldnt do this for hard or normal"): when a chase ends (caught, or the mode switched)
	the mode goes back to NO POLICE, and a rejoin always starts at NO POLICE. There is
	no escaping: a chase runs until they are caught (ArrestService) or switch the mode
	(no fine, the chase's earnings are dropped). Every number is in Shared/ChaseConfig.
	POLICE SWITCH 2026-11-24 (a player: "I reset the police level and all the money I earned via the harder level just vanished.."; user:
	"make sure that it doesnt do that"): the player's own POLICE pick during an ordinary chase SETTLES the pot (switchEnd): earned - Fine
	paid when the pot is over the fine, else nothing paid and nothing taken. A chase quest's, Admin Abuse's run / event, the tutorial's
	chase, a pick from the profile (fromProfile: SkydiveService's safety net) and the safe zone still drop it, as before.

	While chased the player earns ChaseConfig.earnRate(d, seconds) per second, but only while
	actually pressed (horizontal speed >= Earn.MinSpeed with an AI cop within Earn.Range);
	stunts / near misses / takedowns pay x StuntMult into the same pot. Nothing is paid until
	the end: caught = earned - Fine (cash never below $0); leaving mid-chase costs the fine
	and forfeits the earnings (so quitting never beats being caught).
	The police escalate with chase time (level 1..5 = attribute Heat, ChaseConfig.level).
	Pull-over: car slower than PullOver.StopSpeed (or flipped, or boxed in: BoxCops+ cops within
	BoxRadius while slower than BoxSpeed) with a cop within CopRadius for
	PullOver.Hold seconds, or the player on foot within FootRange of a cop -> ArrestService
	sends an officer. The timer drains (Decay) once they get going again, but not for Chase.BumpGrace
	after a police car hits their car (PoliceService reports it: copBump), and a full timer stays
	full until the officer is on his way (2026-10-29: a shove used to empty it).
	Driving income (every mode, ChaseConfig.DriveIncome): a small trickle growing with speed
	while driving your own car, halving every FatigueHalfLife s of uninterrupted earning;
	paid every PayEvery s (Event Income), or x StuntMult into the chase pot in a chase.
	It is multiplied by IncomeMulti = min(AirMulti x NearMulti, Rewards.IncomeCap): AirMulti from
	StuntService while airborne, NearMulti from near misses (2026-10-23, user: "make near misses a
	x multiplier"; ChaseConfig.Rewards.NearMulti; near misses pay no cash any more): TrafficService
	calls nearMiss(player), which lifts it, takes TrickRelief off the fatigue, fires Event
	{ type = "NearMulti", near } and counts the quest metric; it holds, then falls back to x1.
	Player attributes (only on change, floored to 0.1, nil at x1): NearMulti, IncomeMulti (the
	multiplier actually applied; the HUD shows it).
	Cash passes (economy v2, 2026-10-23: ProgressConfig.Passes Cash2x x2 / VIP x1.25): every
	dollar EARNED here (driving income, the chase pot's per-second earn, stunts, takedowns) is
	x the player attribute CashMulti that ShopService sets from the passes owned (nil = x1). It
	is not part of IncomeMulti (the HUD multiplier stays the air / near-miss one).
	Safe zones (Shared/SafeZone, the Home spawn lot; player attribute SafeZone = name while
	inside): the police work there like anywhere else since 2026-11-01 (user: "make the safe zone
	not disable police"). With SafeZone.Config.StopsPolice (as until then): no chase starts there;
	entering one mid-chase ends it with no reward and no fine (ChaseOff, reason "SafeZone"; the cops
	drive off; back to NO POLICE), or with SafeZone.Config.ChaseInZone = "Wait" pauses it while the
	cops wait outside.
	First NORMAL chase (profile.chases == 0: never caught yet; isFirstChase): the safe zone neither
	ends nor pauses it, and past ChaseConfig.FirstNormalHard.After its cops turn HARD (blended,
	the level clock restarting at StartLevel; pay and fine stay NORMAL's).
	First NORMAL chase (profile.chases == 0: never caught yet): st.d = ChaseConfig.firstNormal()
	(slower cops, later escalation, slower pull-over; same pot and fine). difficultyOf returns it,
	so PoliceService / ArrestService use the eased numbers too; d.First marks it.

	API
	  ChaseService:setMode(player, mode) ; ChaseService:modeOf(player) -> a ChaseConfig.Difficulties name
	  ChaseService:carShare(player) -> 0..1           how far their car is upgraded (the easing)
	  ChaseService:carLevels(player) -> sum, most, lowest   the upgrade levels bought (the stock-car rules, 2026-11-06)
	  ChaseService:stock(player) -> table             what a stock car's chase adds now (ChaseConfig.stockNow: Difficulty.StockSteps, NoPass; and
													  the tutorial's chase its ChaseConfig.TutorialChase.Steps)
	  ChaseService:pullTimes(player) -> hold, run, wait   the caught bar's three times now, in s
	  ChaseService:startChase(player, difficulty?) -> boolean
	  ChaseService:escalate(player, mode) -> boolean  a running plain chase up to a mode with more stars (hit-and-run, WantedService)
	  ChaseService:isChased(player) -> boolean        (false while being arrested)
	  ChaseService:heatOf(player) -> number           escalation level, 0 = free roam
	  ChaseService:difficultyOf(player) -> table?     ChaseConfig.Difficulty entry
	  ChaseService:chased() -> { [Player]: number }   (player -> level)
	  ChaseService:lastSeen(player) / setSeen(player, pos)
	  ChaseService:reward(player, kind, cash, extra?) kind "Stunt"
	  ChaseService:nearMiss(player)                   a near miss: lifts NearMulti (no cash)
	  ChaseService:incomeMulti(player) -> number      the multiplier on driving income now
	  ChaseService:takedown(player, cop) ; ChaseService:addProgress(player, seconds)
	  ChaseService:carOf(player) / bodyOf(player)     car / where the player is
	  ChaseService:hold(player, on)                    an arrest is under way: meters pause
	  ChaseService:copBump(player) ; ChaseService:shoved(player) -> boolean   a cop hit their car (BumpGrace)
	  ChaseService:caught(player) -> { earned, fined, net }   settles and ends the chase
	  ChaseService:raceHold(player, on) -> boolean    races (RaceService, races local copy 2026-11-06): on = police off for
	                                                the race (the mode is remembered, PoliceMode reads NO POLICE, no chase
	                                                starts; false for a player in a chase or an arrest), off = the mode
	                                                back, a chase may start RaceConfig.PoliceGrace s later. A POLICE pick
	                                                during the race becomes the mode that comes back.
	Player attributes: Heat (level), ChaseDifficulty, ChaseTime, ChaseEarned, ChaseFine,
	PullOver (0-1 while the stop condition builds up).
	Events: HeatUp { heat, difficulty }, Busted { earned, fined, net, difficulty }, Stunt,
	NearMulti { near }, Wrecked.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Config = require(Shared:WaitForChild("Config"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))
local AdminAbuseState = (function() -- (Admin Abuse's $ multiplier; a plain x1 where the module isn't there, as on a check's stand-in Shared)
	local ok, m = pcall(function()
		return require(Shared:WaitForChild("AdminAbuse"):WaitForChild("State"))
	end)
	return if ok and type(m) == "table" then m else { cashMulti = function() return 1 end }
end)()
-- The whole multiplier on cash earned in play (2026-11-07): the passes x a reward code's timed boost x Admin Abuse's, worked out in
-- one place, Shared/CashBoost; nil on a check's stand-in Shared, where passMulti keeps its own product below.
local CashBoost = (function()
	local m = Shared:FindFirstChild("CashBoost")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" and mod.multi then mod else nil
end)()

local CC = ChaseConfig
local ChaseService = {}

-- Why a POLICE pick did nothing, to the player (Lib/Notices -> UI/Notice; 2026-11-07). Nothing when this runs alone (checks).
local function notice(player: Player, key: string)
	pcall(function()
		require((script.Parent.Parent :: any).Lib.Notices).tell(player, key)
	end)
end

type State = {
	heat: number,
	name: string?,
	d: any?,
	start: number,
	earned: number,
	stopT: number,
	held: boolean,
	ending: boolean,
	cooldownUntil: number,
	lastSeenPos: Vector3?,
	lastSeenAt: number,
	written: { [string]: any },
	stuntBucket: number,
	stuntBucketAt: number,
	mode: string,
	fatigue: number,
	incomeBank: number,
	incomeAt: number,
	chaseIncome: number?,
	trackPos: Vector3?,
	trackAt: number,
	moveSpeed: number, -- horizontal ground covered per second (over >= 0.5 s): wedged / shaking cars earn nothing
	near: number, -- near-miss multiplier (Rewards.NearMulti), 1 = none
	nearAt: number, -- os.clock() of the last near miss
	firstChase: boolean?, -- the eased first NORMAL chase (ChaseConfig.FirstNormal / FirstNormalHard)
	hardAt: number?, -- os.clock() its cops started turning HARD
	levelBase: number?, -- chase seconds the HARD level clock counts from
	ease: number?, -- this chase's upgrade easing (ChaseConfig.ease), 0 = none
	share: number?, -- the car's carShare when the chase started (the weak-car arrest in the first chase's HARD phase)
	bumpAt: number, -- os.clock() a police car last hit their car (copBump)
	-- the car's upgrades when the chase started (2026-11-06, the stock-car rules: ChaseConfig.carLevels / carWeakness) and its steps now (stock)
	levelSum: number?,
	levelMost: number?,
	levelLow: number?,
	weak: number?,
	stockVal: any?,
	stockAt: number?,
	tutorial: boolean?, -- started at the tutorial's POLICE step (ChaseConfig.TutorialChase, 2026-11-06)
	firstEver: boolean?, -- their first ever chase: never caught yet (ChaseConfig.FirstChase, 2026-11-06)
}

local states: { [Player]: State } = {}
local services: { [string]: any } = {}
local raceHeld: { [Player]: string } = {} -- racing (raceHold): the police mode to put back after the race

local function svc(name: string): any
	local s = services[name]
	if s then
		return s
	end
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	if ok and type(mod) == "table" then
		services[name] = mod
		return mod
	end
	return nil
end

local function stateOf(player: Player): State
	local st = states[player]
	if not st then
		st = {
			heat = 0,
			name = nil,
			d = nil,
			start = 0,
			earned = 0,
			stopT = 0,
			held = false,
			ending = false,
			cooldownUntil = 0,
			lastSeenPos = nil,
			lastSeenAt = 0,
			written = {},
			stuntBucket = CC.Rewards.CashBucket,
			stuntBucketAt = os.clock(),
			mode = CC.Chase.DefaultMode,
			fatigue = 0,
			incomeBank = 0,
			incomeAt = os.clock(),
			trackPos = nil,
			trackAt = 0,
			moveSpeed = 0,
			near = 1,
			nearAt = -math.huge,
			bumpAt = -math.huge,
		}
		states[player] = st
	end
	return st
end

local function put(player: Player, st: State, name: string, value: any)
	if st.written[name] ~= value then
		st.written[name] = value
		player:SetAttribute(name, value)
	end
end

local function writeAttrs(player: Player, st: State)
	local on = st.heat > 0
	put(player, st, "PoliceMode", st.mode)
	put(player, st, "Heat", st.heat)
	put(player, st, "ChaseDifficulty", if on then st.name else nil)
	put(player, st, "ChaseTime", if on then math.floor(os.clock() - st.start) else 0)
	put(player, st, "ChaseEarned", if on then math.floor(st.earned) else 0)
	put(player, st, "ChaseFine", if on and st.d then st.d.Fine else 0)
	put(player, st, "ChaseEase", if on and st.ease and st.ease > 0 then st.ease else nil)
	put(player, st, "ChaseWeak", if on and st.d and st.d.Weakened then st.d.Weakened else nil) -- (tests)
	-- the caught bar's three parts now, in s (Hud splits the bar by them and fills it evenly, 2026-11-06): the pull-over hold, the officer's run and
	-- his wait at the door (ChaseService:pullTimes: the Ramp makes all three quicker as the chase goes on, and so do a stock car's steps)
	local hold, run, doorWait = ChaseService:pullTimes(player)
	put(player, st, "PullOver", if on and st.stopT > 0 and not st.held then math.floor(math.clamp(st.stopT / hold, 0, 1) * 20) / 20 else nil)
	local function q(x: number): number
		return math.floor(x * 20 + 0.5) / 20
	end
	put(player, st, "PullTimes", if on and st.d then Vector3.new(q(hold), q(run), q(doorWait)) else nil)
	-- EXTREME's air pass chance for this car (Difficulty.AirPass, 2026-11-06; PoliceController airHit rolls it, PoliceService airPassCop checks it)
	local pass = if on and st.d then CC.airPass(st.d, st.levelSum or 0, st.levelMost or 0, st.levelLow or 0) else 0
	put(player, st, "AirPass", if pass > 0 then math.floor(pass * 1000 + 0.5) / 1000 else nil)
end

function ChaseService:carOf(player: Player): Model?
	local VS = svc("VehicleService")
	if VS and VS.getCar then
		local ok, car = pcall(VS.getCar, VS, player)
		if ok and car and car.Parent and car.PrimaryPart then
			return car
		end
	end
	return nil
end

function ChaseService:bodyOf(player: Player): BasePart?
	local CS = svc("CharacterService")
	if CS and CS.bodyOf then
		local ok, b = pcall(CS.bodyOf, CS, player)
		if ok and b then
			return b
		end
	end
	local car = self:carOf(player)
	return car and car.PrimaryPart
end

-- The eased first NORMAL chase (it ignores the safe zone and turns HARD after 1:30, was 4:00).
function ChaseService:isFirstChase(player: Player): boolean
	local st = states[player]
	return st ~= nil and st.heat > 0 and st.firstChase == true
end

function ChaseService:isChased(player: Player): boolean
	local st = states[player]
	return st ~= nil and st.heat > 0 and not st.ending and not st.held
end

function ChaseService:heatOf(player: Player): number
	local st = states[player]
	return if st and not st.ending then st.heat else 0
end

function ChaseService:difficultyOf(player: Player): any
	local st = states[player]
	return if st and st.heat > 0 then st.d else nil
end

-- The chase's time ramp now (ChaseConfig Difficulty.Ramp; 0 without a chase): PoliceService scales
-- the cops' speed / acceleration by 1 + r, ArrestService the officer's run, the pull-over hold here.
function ChaseService:ramp(player: Player): number
	local st = states[player]
	if not st or st.heat <= 0 or not st.d then
		return 0
	end
	return CC.ramp(st.d, os.clock() - st.start)
end

-- Seconds into the chase (0 without one). HeliService: when a difficulty's helicopter comes (HeliConfig.ByStars).
function ChaseService:elapsed(player: Player): number
	local st = states[player]
	return if st and st.heat > 0 and st.start then os.clock() - st.start else 0
end

-- Overtime (ChaseConfig Difficulty.Overtime, 2026-11-06: "then 1 min every min gets harder by more police ... coming in other direction"):
-- every Every s after the last level, Units more cops (at most MaxUnits) and every OncomingEvery of those steps one more oncoming cop (at most
-- MaxOncoming). -> extra cops, extra oncoming cops (PoliceService)
function ChaseService:overtime(player: Player): (number, number)
	local st = states[player]
	if not st or st.heat <= 0 or not st.d or type(st.d.Overtime) ~= "table" then
		return 0, 0
	end
	local O = st.d.Overtime
	local levels = st.d.Levels
	local past = os.clock() - st.start - (st.levelBase or 0) - (levels[#levels] or 0)
	if past < 0 then
		return 0, 0
	end
	local n = math.floor(past / math.max(1, O.Every or 60)) -- (the last level at 3:00, then 4:00 = 1, 5:00 = 2 ...)
	return math.min(O.MaxUnits or 0, n * (O.Units or 1)), math.min(O.MaxOncoming or 0, math.floor(n / math.max(1, O.OncomingEvery or 2)))
end

-- The car's three upgrade tracks as bought (ChaseConfig.carLevels; the stock-car rules) -> levels summed, the most there are, the lowest. In Studio
-- a number in the Workspace attribute TestCarLevels stands for every track (0 = a stock car, 5 = maxed), so both can be tried on one account; live
-- it is never read.
function ChaseService:carLevels(player: Player): (number, number, number)
	if RunService:IsStudio() then
		local ok, v = pcall(function()
			return workspace:GetAttribute("TestCarLevels")
		end)
		if ok and type(v) == "number" then
			local t = {}
			for track in Config.UpgradePrices do
				t[track] = v
			end
			return CC.carLevels(t)
		end
	end
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	return CC.carLevels(if type(profile) == "table" then profile.levels else nil)
end

-- What this chase's car gets on top of its difficulty now (ChaseConfig.stockNow: Difficulty.StockSteps and NoPass, by the car's upgrades at the
-- chase's start), worked out at most every 0.1 s. Neutral (nothing more, every time x1) without a chase.
local NO_STOCK = CC.stockNow(nil, 0, 0, 0)
function ChaseService:stock(player: Player): any
	local st = states[player]
	if not st or st.heat <= 0 or not st.d then
		return NO_STOCK
	end
	local now = os.clock()
	if not st.stockVal or now - (st.stockAt or 0) >= 0.1 then
		local t = now - st.start
		local v = CC.stockNow(st.d, t, st.weak or 0, st.levelLow or 0)
		-- the tutorial's chase: its own steps on top, whatever the car (ChaseConfig.TutorialChase)
		if st.tutorial and CC.TutorialChase then
			CC.addSteps(v, CC.TutorialChase.Steps, t, 1)
		end
		-- NORMAL's first 1:30 one cop (Difficulty.EarlyUnits) and the first ever chase's gentle first minute (ChaseConfig.FirstChase), 2026-11-06
		local E = st.d.EarlyUnits
		if type(E) == "table" and t < E.Until then
			v.UnitsCap = E.Units
		end
		local FC = CC.FirstChase
		if st.firstEver and FC and t < FC.Gentle then
			v.Gentle = true
		end
		-- (Admin Abuse's run, its first minute: the cops hold back like a first ever chase, at the run table's own gap; Lib/AdminRun, RunRules)
		local RG = st.d.RunGentle
		if type(RG) == "table" then
			v.Gentle = true
			v.GentleGap = RG.Gap
		end
		st.stockVal = v
		st.stockAt = now
	end
	return st.stockVal
end

-- The caught bar's three times now, in s: the pull-over hold (PullOver.Hold x (1 - ramp / 2)), the officer's run (RunTime / (1 + ramp)) and his
-- wait at the door (DoorWait x (1 - ramp)), each x a stock car's steps (Hold, RunTime, DoorWait). The pull-over fills by the first (tick), the
-- officer runs and waits by the other two (ArrestService), the HUD shows all three (PullTimes).
function ChaseService:pullTimes(player: Player): (number, number, number)
	local st = states[player]
	if not st or st.heat <= 0 or not st.d then
		return 1, 0.5, 0
	end
	local P = st.d.PullOver
	local r = CC.ramp(st.d, os.clock() - st.start)
	local S = self:stock(player)
	return P.Hold * (1 - 0.5 * r) * S.Hold, (P.RunTime or 0.5) / (1 + r) * S.RunTime, (P.DoorWait or 0) * (1 - r) * S.DoorWait
end

-- How far this player's car is upgraded (ChaseConfig.carShare: the Speed / Handling levels and the
-- equipped engine), from the saved profile: 0 (stock) .. 1; 0 without a profile.
function ChaseService:carShare(player: Player): number
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if type(profile) ~= "table" then
		return 0
	end
	local levels = if type(profile.levels) == "table" then profile.levels else {}
	local engine = if type(profile.equipped) == "table" then Config.findCosmetic("Engine", profile.equipped.Engine) else nil
	local top = if engine and type(engine.stat) == "table" then tonumber(engine.stat.top) or 0 else 0
	return CC.carShare(tonumber(levels.Speed) or 0, tonumber(levels.Handling) or 0, top)
end

-- The equipped body's own easing, added to the upgrade easing (its Config Body row's stat.ease: the Neon Rider bike, 2026-11-21, user: "the
-- police chases should be easier than the aurora"); 0 for a body without one or without a profile.
function ChaseService:bodyEase(player: Player): number
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	local body = if type(profile) == "table" and type(profile.equipped) == "table" then Config.findCosmetic("Body", profile.equipped.Body) else nil
	return if body and type(body.stat) == "table" then tonumber(body.stat.ease) or 0 else 0
end

-- Players the police are after, including one being arrested right now (the cops stay, lights
-- and sirens on, held in place by ArrestService, and leave only once the player is caught).
function ChaseService:chased(): { [Player]: number }
	local out = {}
	for p, st in states do
		if st.heat > 0 and not st.ending and p.Parent then
			out[p] = st.heat
		end
	end
	return out
end

function ChaseService:lastSeen(player: Player): (Vector3?, number)
	local st = states[player]
	if not st then
		return nil, 0
	end
	return st.lastSeenPos, st.lastSeenAt
end

function ChaseService:setSeen(player: Player, pos: Vector3)
	local st = states[player]
	if st then
		st.lastSeenPos = pos
		st.lastSeenAt = os.clock()
	end
end

function ChaseService:hold(player: Player, on: boolean)
	local st = states[player]
	if st then
		st.held = on
		if not on then
			st.stopT = 0
		end
	end
end

-- PoliceService (contacts): a police car just hit this player's car. For Chase.BumpGrace the shove
-- is not driving off: the pull-over timer doesn't drain and a running officer stays on (shoved).
function ChaseService:copBump(player: Player)
	local st = states[player]
	if st then
		st.bumpAt = os.clock()
	end
end

function ChaseService:shoved(player: Player): boolean
	local st = states[player]
	return st ~= nil and os.clock() - st.bumpAt <= CC.Chase.BumpGrace
end

function ChaseService:startChase(player: Player, difficulty: string?): boolean
	if not player.Parent or not self:bodyOf(player) or raceHeld[player] ~= nil then
		return false
	end
	if player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil then -- (SKYDIVE 3 2026-11-26: nor in the intro, SkyIntro) (SKYDIVE 2 2026-11-23: nor on the ascent, SkyRide) SKYDIVE chase-hole 2026-11-22: no chase starts mid-dive (SkydiveService's attribute, bail to put-back);
		return false -- SKYDIVE chase-hole 2026-11-22: a remembered pick, a quest or Admin Abuse's run starts it once the dive is over
	end -- SKYDIVE chase-hole 2026-11-22
	if player:GetAttribute("SkyEvent") ~= nil then -- RING RUN 2026-11-27: no police for a player in Admin Abuse's RING RUN (Lib/AdminSky);
		-- RING RUN 2026-11-27: a remembered pick starts as usual once the event is over for them. A quest's own chase (a bank
		-- getaway, a chase quest: the override's MissionChase table) still starts: the player chose it (else the quest fails)
		local skyOd = nil -- RING RUN 2026-11-27
		if ChaseService.override then -- RING RUN 2026-11-27
			local okO, d = pcall(ChaseService.override, player) -- RING RUN 2026-11-27
			skyOd = if okO then d else nil -- RING RUN 2026-11-27
		end -- RING RUN 2026-11-27
		if not (type(skyOd) == "table" and skyOd.MissionChase) then -- RING RUN 2026-11-27
			return false -- RING RUN 2026-11-27
		end -- RING RUN 2026-11-27
	end -- RING RUN 2026-11-27
	local name = if difficulty and CC.Difficulty[difficulty] and not CC.Difficulty[difficulty].NoPolice then difficulty else "Normal"
	local st = stateOf(player)
	if st.heat > 0 or st.ending or os.clock() < st.cooldownUntil then
		return false
	end
	if player:GetAttribute("Cuffed") ~= nil then
		return false
	end
	local at = self:bodyOf(player)
	if at and SafeZone.stopsPolice(at.Position) then
		return false -- a safe zone that stops the police: the chase starts once they leave it
	end
	st.name = name
	st.d = CC.Difficulty[name]
	if name == "Normal" and CC.FirstNormal and CC.FirstNormalOn then -- (off since 2026-11-06: ChaseConfig.FirstNormalOn)
		-- never caught yet (profile.chases counts catches): the first NORMAL chase is a little
		-- easier (ChaseConfig.FirstNormal; same pot rules and fine)
		local DS = svc("DataService")
		local profile = DS and DS.get and DS:get(player)
		if profile and (tonumber(profile.chases) or 0) == 0 then
			st.d = CC.firstNormal()
		end
	end
	st.firstChase = st.d ~= nil and st.d.First == true
	-- the upgrade easing (Difficulty.Ease; user 2026-10-28: "based on the cars upgrade speed and
	-- handling and engine ... ai gets a little easier"): set for the whole chase (the first
	-- chase's switch to HARD blends to the plain HARD table)
	local share = ChaseService:carShare(player)
	st.share = share
	st.ease = CC.ease(st.d, share) + ChaseService:bodyEase(player)
	st.d = CC.eased(st.d, st.ease or 0)
	-- and HARD's quicker arrest for a weak car (Difficulty.Weak; user 2026-10-29: "make it so the
	-- arrest is much faster if car is slower and weaker")
	st.d = CC.weakened(st.d, share)
	if ChaseService.override then -- (heist MISSION: a chase quest's own cops, MissionService.chaseOverride / Missions.ChaseRules)
		local od, oname = ChaseService.override(player)
		if od and od.MissionChase then -- (a chase quest's table only: Admin Abuse's run has its own block below)
			st.d = od
			st.name = oname or st.name
			name = st.name
			st.firstChase = od.First == true
			st.ease = nil
		end
	end
	if ChaseService.override then -- (Admin Abuse's run: its cops by its stage and the car, Lib/AdminRun)
		local od, oname = ChaseService.override(player)
		if od then
			st.d = od
			st.name = oname or st.name
		end
	end
	-- the car's upgrades for the stock-car rules (2026-11-06: Difficulty.StockSteps, NoPass, AirPass), as they are when the chase starts
	local sum, most, low = ChaseService:carLevels(player)
	st.levelSum, st.levelMost, st.levelLow = sum, most, low
	st.weak = CC.carWeakness(sum, most)
	st.stockVal = nil
	-- the tutorial's chase (ChaseConfig.TutorialChase, 2026-11-06): started at the tutorial's POLICE step, not done
	local DSt = svc("DataService")
	local prof = DSt and DSt.get and DSt:get(player)
	local tut = if type(prof) == "table" then prof.tutorial else nil
	st.tutorial = type(tut) == "table" and tut.done ~= true and tut.step == "police"
	-- their first ever chase: never caught yet (ChaseConfig.FirstChase, 2026-11-06); in Studio the Workspace attribute TestFirstChase = true makes it one
	st.firstEver = type(prof) == "table" and (tonumber(prof.chases) or 0) == 0
	if RunService:IsStudio() then
		local ok, v = pcall(function()
			return workspace:GetAttribute("TestFirstChase")
		end)
		if ok and v == true then
			st.firstEver = true
		end
	end
	st.hardAt = nil
	st.levelBase = 0
	st.heat = 1
	st.start = os.clock()
	st.earned = 0
	st.stopT = 0
	st.held = false
	local body = self:bodyOf(player)
	st.lastSeenPos = body and body.Position
	st.lastSeenAt = os.clock()
	writeAttrs(player, st)
	Net.fire(player, "Event", { type = "HeatUp", heat = 1, difficulty = name, start = true })
	return true
end

-- Hit-and-run (WantedService, ChaseConfig.Wanted; 2026-11-20): a running plain chase goes up to a mode with more stars in place. The rules
-- swap as startChase builds them (this chase's upgrade easing and weak-car arrest), the new mode's level clock counts from now, the pot,
-- the chase clock and the heat stay; the pick is saved as setMode does; the client shows the POLICE banner with the new stars (HeatUp
-- start: Hud only shows the banner, so the chase panel, music and pot carry on). Refused for a chase quest's, Admin Abuse's run or event
-- table, the tutorial's chase, an arrest under way and a mode with no more stars. -> true when raised
function ChaseService:escalate(player: Player, name: string): boolean
	local st = states[player]
	local nd = CC.Difficulty[name]
	local cur = st and CC.Difficulty[st.name or ""]
	if not st or st.heat <= 0 or st.ending or st.held or not st.d or st.tutorial or not nd or nd.NoPolice or not cur or nd.Stars <= cur.Stars then
		return false
	end
	if st.d.MissionChase or st.d.AdminRun or st.d.AdminEvent then
		return false
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return false
	end
	st.name, st.mode = name, name
	st.ease = CC.ease(nd, st.share or 0) + self:bodyEase(player)
	st.d = CC.weakened(CC.eased(nd, st.ease or 0), st.share or 0)
	st.firstChase = false
	st.hardAt = nil
	st.levelBase = os.clock() - st.start
	st.stockVal = nil
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if profile and type(profile.settings) == "table" then
		profile.settings.police = name
		pcall(DS.push, DS, player)
	end
	writeAttrs(player, st)
	Net.fire(player, "Event", { type = "HeatUp", heat = st.heat, difficulty = name, start = true })
	return true
end

function ChaseService:addProgress(player: Player, seconds: number, _why: string?)
	local st = states[player]
	if st and st.heat > 0 and not st.ending then
		st.start -= seconds -- escalate sooner (rams, takedowns)
	end
end

-- Rewards ------------------------------------------------------------------------------

-- x the cash passes (ShopService's player attribute CashMulti: 2x Cash / VIP), a reward code's timed boost and Admin Abuse's $
-- multiplier: Shared/CashBoost.multi, the one place it is worked out (1 without any).
local function passMulti(player: Player): number
	if CashBoost then
		return CashBoost.multi(player)
	end
	local m = player:GetAttribute("CashMulti")
	return (if type(m) == "number" and m == m and m >= 1 and m <= 10 then m else 1) * AdminAbuseState.cashMulti() -- (x the Admin Abuse $ multiplier)
end

-- Cash per minute ceiling on stunts and near misses (cheated positions can't farm).
local function bucketAllow(st: State, cash: number): boolean
	local t = os.clock()
	st.stuntBucket = math.min(CC.Rewards.CashBucket, st.stuntBucket + (t - st.stuntBucketAt) * CC.Rewards.CashRefill)
	st.stuntBucketAt = t
	if st.stuntBucket < cash then
		return false
	end
	st.stuntBucket -= cash
	return true
end

function ChaseService:reward(player: Player, kind: string, cash: number, extra: any?)
	if not player.Parent or type(cash) ~= "number" or cash ~= cash or cash <= 0 then
		return 0
	end
	local st = stateOf(player)
	if not bucketAllow(st, cash) then
		return 0
	end
	-- doing something other than holding W: the driving income recovers
	st.fatigue = math.max(0, st.fatigue - CC.DriveIncome.TrickRelief)
	local chased = st.heat > 0 and not st.ending and st.d ~= nil
	local paid
	local mult = 1
	if chased then
		-- into this chase's pot, x the difficulty's multiplier; settled when caught
		mult = (st.d :: any).StuntMult
		paid = math.floor(cash * mult * passMulti(player) * CC.MoneyScale + 0.5)
		st.earned += paid
	else
		paid = math.floor(cash * CC.Rewards.FreeRoamRate * passMulti(player) * CC.MoneyScale + 0.5)
		if paid <= 0 then
			return 0
		end
		local DS = svc("DataService")
		if DS and DS.addCash then
			pcall(DS.addCash, DS, player, paid, kind)
		end
	end
	local evt: { [string]: any } = { type = kind, cash = paid, base = cash, mult = mult, atRisk = chased }
	if type(extra) == "table" then
		for k, v in extra do
			evt[k] = v
		end
	end
	Net.fire(player, "Event", evt)
	local PG = svc("ProgressionService") -- quests count paid tricks / near misses
	if PG and PG.onReward then
		pcall(PG.onReward, PG, player, kind, extra)
	end
	return paid
end

-- A near miss (TrafficService, after its own rule and token bucket): no cash, it lifts the
-- near-miss multiplier on driving income (Rewards.NearMulti) and relieves fatigue like a trick.
-- word = the popup's word ("FLIP OVER": a flip right over a car counts too, 2026-10-26).
function ChaseService:nearMiss(player: Player, word: string?)
	if not player.Parent then
		return
	end
	local st = stateOf(player)
	local N = CC.Rewards.NearMulti
	st.near = math.min(N.Max, st.near + N.Gain * (N.Max - st.near))
	st.nearAt = os.clock()
	st.fatigue = math.max(0, st.fatigue - CC.DriveIncome.TrickRelief)
	local shown = math.floor(st.near / N.Step + 1e-6) * N.Step
	Net.fire(player, "Event", { type = "NearMulti", near = shown, word = word })
	local PG = svc("ProgressionService") -- quests count near misses
	if PG and PG.onReward then
		pcall(PG.onReward, PG, player, "NearMiss")
	end
end

-- The multiplier on this player's driving income right now: min(AirMulti x NearMulti, cap).
function ChaseService:incomeMulti(player: Player): number
	local st = states[player]
	local m = st and st.near or 1
	local air = player:GetAttribute("AirMulti")
	if type(air) == "number" and air > 1 then
		m *= math.min(air, CC.Rewards.AirMulti.Max)
	end
	return math.min(m, CC.Rewards.IncomeCap)
end

function ChaseService:takedown(player: Player, _cop: Model?)
	local st = states[player]
	if not st or st.heat <= 0 or st.ending or not player.Parent or not st.d then
		return
	end
	-- (Rewards.Takedown is 0 since 2026-10-29: the quest count stays; the HUD shows nothing for it)
	local cash = math.floor((CC.Rewards.Takedown or 0) * st.d.StuntMult * passMulti(player))
	st.earned += cash
	Net.fire(player, "Event", { type = "Wrecked", cash = cash })
	local PG = svc("ProgressionService") -- quests count takedowns
	if PG and PG.onReward then
		pcall(PG.onReward, PG, player, "Takedown")
	end
end

-- Chase end --------------------------------------------------------------------------

local function release(player: Player)
	local PS = svc("PoliceService")
	if PS and PS.release then
		pcall(PS.release, PS, player)
	end
end

local function reset(st: State)
	st.heat = 0
	st.stockVal = nil
	st.earned = 0
	st.chaseIncome = 0
	st.stopT = 0
	st.held = false
	st.name = nil
	st.d = nil
	st.ease = nil
end

-- One chase per pick: back to NO POLICE (saved), so nothing starts again by itself.
local function backToNoPolice(player: Player, st: State)
	st.mode = "None"
	local DS = svc("DataService")
	local profile = DS and DS.get and DS:get(player)
	if profile and type(profile.settings) == "table" and profile.settings.police ~= "None" then
		profile.settings.police = "None"
		pcall(DS.push, DS, player)
	end
end

-- Caught: pay the earnings, take the fine (never below $0), end the chase.
function ChaseService:caught(player: Player): { earned: number, fined: number, net: number }?
	local st = states[player]
	if not st or st.heat <= 0 or not st.d then
		return nil
	end
	local d = st.d
	local earned = math.floor(st.earned)
	local seconds = os.clock() - st.start
	local name = st.name
	local DS = svc("DataService")
	local fined = 0
	if DS then
		if earned > 0 and DS.addCash then
			pcall(DS.addCash, DS, player, earned, "Chase")
		end
		if DS.fine then
			local ok, taken = pcall(DS.fine, DS, player, d.Fine)
			fined = if ok and type(taken) == "number" then taken else 0
		end
		local PG = svc("ProgressionService") -- quests: a police chase played to the end (the tutorial's starter mission)
		if PG and PG.record then
			pcall(PG.record, PG, player, "chases", 1)
			pcall(PG.record, PG, player, "fines", 1) -- (Pay x fines: every catch fines you)
		end
		if DS.recordChase then
			pcall(DS.recordChase, DS, player, earned, seconds) -- (pushes the profile, with the quest's count)
		end
	end
	reset(st)
	-- (2026-11-13, Admin Abuse's MONEY RUN: its table's own wait before the next chase, d.Restart; every other chase the game's)
	st.cooldownUntil = os.clock() + (if type(d.Restart) == "number" then d.Restart else CC.Chase.Restart)
	backToNoPolice(player, st)
	writeAttrs(player, st)
	release(player)
	local result = { earned = earned, fined = fined, net = earned - fined }
	Net.fire(player, "Event", { type = "Busted", earned = earned, fined = fined, net = earned - fined, difficulty = name, time = math.floor(seconds), mission = d.MissionChase }) -- (heist MISSION: mission = a chase quest's)
	return result
end

-- Switching the mode mid-chase ends it: no fine, and the unsettled earnings are dropped.
-- (POLICE SWITCH 2026-11-24: since then only for a chase quest's quit, Admin Abuse's run, the tutorial's chase and a pick from the profile;
-- the player's own pick in an ordinary chase settles the pot: switchEnd, below)
local function endChase(player: Player, st: State)
	if st.heat <= 0 then
		return
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return -- too late: the officer is already there
	end
	local name = st.name
	reset(st)
	st.cooldownUntil = os.clock() + 2
	writeAttrs(player, st)
	release(player)
	Net.fire(player, "Event", { type = "ChaseOff", difficulty = name })
end

-- POLICE SWITCH 2026-11-24: the player's own POLICE pick during an ordinary chase settles the pot instead of dropping it. fine = this
-- chase's d.Fine (the number caught would take), earned = the pot floored as caught does. Over the fine: ONE addCash of earned - fine
-- (no DataService:fine call, so cash held before the chase is never touched; so a switch pays exactly caught's net and never more);
-- at or under it: nothing paid, nothing taken (as before). A paid switch saves Best Chase / longest chase as DataService:recordChase
-- writes them, but NOT its catch count (profile.chases = "never caught yet": the first ever chase's rules, the tutorial's caught
-- step) and no quest count (PG.record "chases" / "fines" stay caught only). Everything else is endChase's: the arrest guard, reset,
-- the 2 s cooldown, writeAttrs, release, ChaseOff (+ earned, fined, net: 0 when nothing was paid). A chase quest's, Admin Abuse's
-- run / event table and the tutorial's chase go to endChase exactly as before.
local function switchEnd(player: Player, st: State)
	local d = st.d
	if st.heat <= 0 or type(d) ~= "table" or d.MissionChase or d.AdminRun or d.AdminEvent or st.tutorial then
		endChase(player, st)
		return
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return -- too late: the officer is already there
	end
	local name = st.name
	local fine = math.max(0, math.floor(tonumber(d.Fine) or 0))
	local earned = math.floor(st.earned)
	local seconds = os.clock() - st.start
	local paid, fined = 0, 0
	local DS = svc("DataService")
	if earned > fine and DS and DS.addCash then
		pcall(DS.addCash, DS, player, earned - fine, "Chase")
		paid, fined = earned, fine
		local profile = DS.get and DS:get(player)
		if type(profile) == "table" then
			profile.bestChase = math.max(tonumber(profile.bestChase) or 0, earned)
			profile.longestChase = math.max(tonumber(profile.longestChase) or 0, math.floor(seconds))
			if DS.push then
				pcall(DS.push, DS, player) -- (BestChase attribute, leaderstats, the board: DataService:push)
			end
		end
	end
	reset(st)
	st.cooldownUntil = os.clock() + 2
	writeAttrs(player, st)
	release(player)
	Net.fire(player, "Event", { type = "ChaseOff", difficulty = name, earned = paid, fined = fined, net = paid - fined })
end

-- Reached a safe zone mid-chase (SafeZone.Config.ChaseInZone = "End"): the chase is over with
-- no reward (the pot is dropped) and no fine, the cops drive off, and it's back to NO POLICE
-- (one chase per pick, so the zone can't be used to farm restarts).
local function safeEnd(player: Player, st: State)
	if st.heat <= 0 then
		return
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		return
	end
	local name = st.name
	reset(st)
	st.cooldownUntil = os.clock() + CC.Chase.Restart
	backToNoPolice(player, st)
	writeAttrs(player, st)
	release(player)
	Net.fire(player, "Event", { type = "ChaseOff", difficulty = name, reason = "SafeZone" })
end

function ChaseService:modeOf(player: Player): string
	local st = states[player]
	return if st then st.mode else CC.Chase.DefaultMode
end

-- The POLICE picker: NO POLICE / NORMAL / HARD. Persists in the profile.
function ChaseService:setMode(player: Player, mode: string, fromProfile: boolean?)
	if not CC.Difficulty[mode] then
		return
	end
	if not fromProfile and mode ~= "None" and (player:GetAttribute("Skydive") ~= nil or player:GetAttribute("SkyRide") ~= nil or player:GetAttribute("SkyIntro") ~= nil) then -- (SKYDIVE 3 2026-11-26: nor in the intro) (SKYDIVE 2 2026-11-23: nor on the ascent) SKYDIVE chase-hole 2026-11-22: no pick mid-dive
		notice(player, "busy") -- SKYDIVE chase-hole 2026-11-22: NOT RIGHT NOW; the mode stays as it was (NO POLICE is still taken)
		return -- SKYDIVE chase-hole 2026-11-22
	end -- SKYDIVE chase-hole 2026-11-22
	-- EXTREME / INSANE stay locked until their Difficulty.Unlock is met by what the player has bought (the
	-- upgrade levels and engines they own, never what is equipped; the picker shows the lock)
	if CC.Difficulty[mode].Unlock then
		local DS0 = svc("DataService")
		local profile = DS0 and DS0.get and DS0:get(player)
		if type(profile) ~= "table" or CC.locked(CC.Difficulty[mode], profile.levels, profile.owned) then
			if not fromProfile then
				notice(player, "upgrade")
			end
			return
		end
	end
	if ChaseService.override and not fromProfile then -- (heist MISSION: a chase quest's chase holds its own rules)
		local od = ChaseService.override(player)
		if od and od.MissionChase then -- (a chase quest's table only: an Admin Abuse run leaves mode picks as they were)
			local st0 = states[player]
			if mode == "None" and st0 and st0.heat > 0 then
				endChase(player, st0) -- (no fine; MissionService sees it end and quits the quest)
			elseif mode ~= "None" then
				notice(player, "quest") -- (the quest's chase keeps its own cops)
			end
			return
		end
	end
	if not fromProfile then -- (2026-11-13, Admin Abuse's MONEY RUN: a POLICE pick never ends or changes the event's chase; Lib/AdminEvent ends it itself)
		local stE = states[player]
		if stE and stE.heat > 0 and stE.d and stE.d.AdminEvent then
			notice(player, "eventChase")
			return
		end
		if mode ~= "None" and player:GetAttribute("SkyEvent") ~= nil then -- RING RUN 2026-11-27: no police pick in the RING RUN
			notice(player, "eventChase") -- RING RUN 2026-11-27: NOT DURING THE EVENT; nothing changes (NO POLICE is still taken)
			return -- RING RUN 2026-11-27
		end -- RING RUN 2026-11-27
	end
	if raceHeld[player] ~= nil then
		-- racing: the pick is what comes back after the race (saved as usual); no chase now
		if not fromProfile then
			if mode ~= "None" then
				notice(player, "policeLater")
			end
			raceHeld[player] = mode
			local DS = svc("DataService")
			local profile = DS and DS.get and DS:get(player)
			if profile and type(profile.settings) == "table" then
				profile.settings.police = mode
				pcall(DS.push, DS, player)
			end
		end
		return
	end
	local st = stateOf(player)
	if st.mode == mode and not fromProfile then
		return
	end
	local AS = svc("ArrestService")
	if AS and AS.isArresting and AS:isArresting(player) then
		if not fromProfile then
			notice(player, "arrest")
		end
		return
	end
	if st.heat > 0 and st.name ~= mode then
		if fromProfile then -- POLICE SWITCH 2026-11-24: a pick from the profile (SkydiveService's safety net) drops the pot as before
			endChase(player, st)
		else
			switchEnd(player, st) -- POLICE SWITCH 2026-11-24: the player's own pick settles the pot
		end
	end
	st.mode = mode
	if not fromProfile then
		st.cooldownUntil = math.min(st.cooldownUntil, os.clock() + 1.5)
		local DS = svc("DataService")
		local profile = DS and DS.get and DS:get(player)
		if profile and type(profile.settings) == "table" then
			profile.settings.police = mode
			pcall(DS.push, DS, player)
		end
	end
	writeAttrs(player, st)
end

-- Races (RaceService): police off while racing, the mode back after. Never takes a player in a chase or an arrest.
function ChaseService:raceHold(player: Player, on: boolean): boolean
	local st = stateOf(player)
	if on then
		if raceHeld[player] ~= nil then
			return true
		end
		if st.heat > 0 or st.ending or st.held or player:GetAttribute("Cuffed") ~= nil then
			return false
		end
		local AS = svc("ArrestService")
		if AS and AS.isArresting and AS:isArresting(player) then
			return false
		end
		raceHeld[player] = st.mode
		st.mode = "None"
		writeAttrs(player, st)
		return true
	end
	local mode = raceHeld[player]
	if mode == nil then
		return true
	end
	raceHeld[player] = nil
	st.mode = mode
	local grace = 8
	local race = Shared:FindFirstChild("Race")
	local rc = race and race:FindFirstChild("RaceConfig")
	if rc then
		local ok, m = pcall(require, rc)
		if ok and type(m) == "table" and type(m.PoliceGrace) == "number" then
			grace = m.PoliceGrace
		end
	end
	st.cooldownUntil = math.max(st.cooldownUntil, os.clock() + grace)
	writeAttrs(player, st)
	return true
end

-- Driving income: speed-shaped, fatigue-limited (ChaseConfig.DriveIncome).
local function stepIncome(player: Player, st: State, dt: number)
	local CS = svc("CharacterService")
	local car = if CS and CS:isDriving(player) then ChaseService:carOf(player) else nil
	local rate = 0
	if car and not st.held then
		local top = (car:GetAttribute("TopSpeed") :: number?) or 120
		rate = CC.driveRate(st.moveSpeed, top, st.fatigue)
		-- air (StuntService's AirMulti) x near misses (NearMulti), capped (Rewards.IncomeCap)
		if rate > 0 then
			rate *= ChaseService:incomeMulti(player) * passMulti(player)
		end
	end
	if rate > 0 then
		st.fatigue += dt
		if st.heat > 0 and st.d and not st.ending then
			local add = rate * st.d.StuntMult * dt
			st.earned += add
			st.chaseIncome = (st.chaseIncome or 0) + add
		else
			st.incomeBank += rate * dt
		end
	else
		st.fatigue = math.max(0, st.fatigue - CC.DriveIncome.RecoverRate * dt)
	end
	local now = os.clock()
	if now - st.incomeAt >= CC.DriveIncome.PayEvery then
		st.incomeAt = now
		local pot = math.floor(st.chaseIncome or 0)
		if pot >= 1 then
			st.chaseIncome -= pot
			Net.fire(player, "Event", { type = "Income", cash = pot, chase = true })
		end
		local cash = math.floor(st.incomeBank)
		if cash >= 1 then
			st.incomeBank -= cash
			local DS = svc("DataService")
			if DS and DS.addCash then
				pcall(DS.addCash, DS, player, cash, "Driving")
			end
		end
	end
end

-- Loop ---------------------------------------------------------------------------------

local function tick(dt: number)
	local PS = svc("PoliceService")
	local AS = svc("ArrestService")
	for player, st in states do
		if not player.Parent then
			states[player] = nil
			continue
		end
		-- real ground covered (not the physics velocity, which a wedged car can shake up)
		local here = ChaseService:bodyOf(player)
		if here then
			local now = os.clock()
			if not st.trackPos then
				st.trackPos, st.trackAt = here.Position, now
			elseif now - st.trackAt >= 0.5 then
				local d = here.Position - (st.trackPos :: Vector3)
				st.moveSpeed = Vector3.new(d.X, 0, d.Z).Magnitude / (now - st.trackAt)
				st.trackPos, st.trackAt = here.Position, now
			end
		else
			st.trackPos, st.moveSpeed = nil, 0
		end
		local zone = if here then SafeZone.at(here.Position) else nil
		put(player, st, "SafeZone", zone)
		-- (only while the zones stop the police, SafeZone.Config.StopsPolice: off since 2026-11-01)
		local copZone = if zone and here then SafeZone.stopsPolice(here.Position) else nil
		-- the near-miss multiplier holds after the last near miss, then falls back to x1
		local N = CC.Rewards.NearMulti
		if st.near > 1 and os.clock() - st.nearAt > N.Hold then
			st.near = math.max(1, st.near - N.Fall * dt)
		end
		-- (a chase paused in a safe zone, "Wait": nothing goes into the pot)
		stepIncome(player, st, if copZone and st.heat > 0 and not st.firstChase then 0 else dt)
		-- HUD: the near-miss part and the multiplier actually applied (0.1 steps, nil at x1)
		local inv = 1 / N.Step
		local nearShown = math.floor(st.near * inv + 1e-6) / inv
		put(player, st, "NearMulti", if nearShown > 1 then nearShown else nil)
		local incomeShown = math.floor(ChaseService:incomeMulti(player) * inv + 1e-6) / inv
		put(player, st, "IncomeMulti", if incomeShown > 1 then incomeShown else nil)
		if st.heat <= 0 and not st.ending then
			-- NORMAL / HARD stay on: (re)start a chase once the cooldown is over
			local md = CC.Difficulty[st.mode]
			if md and not md.NoPolice and os.clock() >= st.cooldownUntil and player:GetAttribute("Cuffed") == nil then
				ChaseService:startChase(player, st.mode)
			end
			continue
		end
		if st.ending or not st.d then
			continue
		end
		local d = st.d
		local body = ChaseService:bodyOf(player)
		if not body then
			continue -- respawning: the chase waits
		end
		-- (the first NORMAL chase ignores the safe zone: driving back to the spawn lot neither
		-- ends nor pauses it; user 2026-10-23)
		if copZone and not st.firstChase then
			-- safe zone (the spawn lot) that stops the police: no pull-over, no arrest, no chase pot in here
			st.stopT = 0
			if SafeZone.Config.ChaseInZone ~= "Wait" then
				if not st.held then
					safeEnd(player, st) -- (an officer still running is called off by ArrestService first)
				end
			else
				st.start += dt -- "Wait": the chase pauses (timer and escalation) while the cops wait outside
			end
			continue
		end
		local seconds = os.clock() - st.start
		-- the first NORMAL chase turns HARD past FirstNormalHard.After (blended over Ramp s)
		local FH = CC.FirstNormalHard
		if st.firstChase and FH then
			if not st.hardAt and seconds >= FH.After then
				st.hardAt = os.clock()
				local lv = math.clamp(FH.StartLevel or 1, 1, CC.MaxHeat)
				st.levelBase = seconds - (CC.Difficulty.Hard.Levels[lv] or 0)
				st.heat = lv
				-- silently (2026-10-29, user: "for tutorial, dont make it so they upgrade to 3 stars after some
				-- time. like do it but dont add hud indication for that"): no HeatUp event any more (it popped
				-- the "POLICE" banner with HARD's 3 stars and a red flash); the HUD keeps NORMAL's 2 stars
				-- (ChaseDifficulty stays "Normal")
			end
			if st.hardAt then
				local k = math.clamp((os.clock() - st.hardAt) / math.max(0.1, FH.Ramp), 0, 1)
				if not st.d.HardBlend or st.d.HardBlend < 1 then
					-- (+ HARD's weak-car arrest once the blend carries HARD's Weak, k >= 0.5; user 2026-10-29:
					-- "when it gets to hard mode especially having no upgrades you can make the arrest faster")
					st.d = CC.weakened(CC.firstToHard(k), st.share or 0)
					d = st.d
				end
			end
		end
		if ChaseService.override then -- (Admin Abuse's run: the stage moves on as the run does, Lib/AdminRun)
			local od, oname = ChaseService.override(player)
			if od and od ~= st.d then
				st.d, d = od, od
				st.name = oname or st.name
			end
		end
		local level = CC.level(d, seconds - (st.levelBase or 0))
		if level > st.heat then
			st.heat = level
			Net.fire(player, "Event", { type = "HeatUp", heat = level, difficulty = st.name })
		end
		if st.held then
			continue -- an officer is arresting them
		end
		local pos = body.Position
		local speed = st.moveSpeed
		local seen, nearest, nearLevel = false, math.huge, math.huge
		if PS and PS.observe then
			local ok, s, n, nl = pcall(PS.observe, PS, player, pos)
			if ok then
				seen, nearest, nearLevel = s == true, tonumber(n) or math.huge, tonumber(nl) or math.huge
			end
		end
		if seen then
			st.lastSeenPos = pos
			st.lastSeenAt = os.clock()
		end
		-- earnings: only while really chased (moving, a cop close by) and not on a stunt feature
		-- the cops won't follow onto (circling a bowl or a wall ride must not be a safe farm;
		-- the tricks themselves still pay through StuntService)
		-- (never while they are parked: PoliceService parkedAt, 2026-11-05)
		local stuntHere = PS ~= nil and PS.isStuntAt ~= nil and PS:isStuntAt(pos, body)
		if speed >= d.Earn.MinSpeed and nearest <= d.Earn.Range and not stuntHere then
			local add = CC.earnRate(d, seconds) * dt * passMulti(player)
			st.earned += add
			st.chaseIncome = (st.chaseIncome or 0) + add -- red "+$x" pops over EARNED
		end
		-- pull-over: stopped (or flipped / wrecked) next to a cop, or caught on foot
		local CS = svc("CharacterService")
		local onFoot = CS ~= nil and CS:rideOf(player) == nil
		local P = d.PullOver
		if seconds >= (d.StartGrace or CC.Chase.StartGrace) and AS and AS.begin then
			-- the tutorial's chase from TutorialChase.Capture.At (2026-11-06): the first cop of theirs within its Radius at their level catches them
			-- at once, at any speed, not on a stunt piece (ArrestService:begin with force stops the car dead; in the air it waits for the landing)
			local TC = if st.tutorial and CC.TutorialChase then CC.TutorialChase.Capture else nil
			local capture = if TC then seconds >= TC.At and nearLevel <= TC.Radius and not stuntHere else false
			-- the first ever chase's first minute (ChaseConfig.FirstChase, 2026-11-06): nobody is caught; a cop close enough fills the bar slowly
			local FC = CC.FirstChase
			local gentle = ChaseService:stock(player).Gentle == true
			-- only cops on your own level count (Chase.ArrestLevel: not a cop on the road under your bridge, or on the bridge
			-- over you). In the air (Chase.ArrestAirGap) the bar only fills with PullOver.AirFill (EXTREME, INSANE), at any speed, and stays
			-- full; the officer comes once they are on the ground (ArrestService:begin: only the cars fly)
			if onFoot then
				if (nearLevel <= P.FootRange or capture) and not gentle then
					st.stopT = 0
					AS:begin(player, capture)
				end
			else
				local flipped = body.CFrame.UpVector.Y < CC.Chase.FlipUpY
				-- boxed in: slowed down with two or more cops right around you
				local boxed = false
				if P.BoxCops and speed < (P.BoxSpeed or 0) and nearest <= P.BoxRadius then
					local n = 0
					local cars = workspace:FindFirstChild("Cars")
					for _, m in if cars then cars:GetChildren() else {} do
						-- (their own cops only, 2026-10-29: others' pass through their car, Shared/CopView)
						local mp = m:IsA("Model") and m:GetAttribute("Police") == true and m:GetAttribute("TargetId") == player.UserId and m.PrimaryPart
						if mp and (mp.Position - pos).Magnitude <= P.BoxRadius and math.abs(mp.Position.Y - pos.Y) <= CC.Chase.ArrestLevel then
							n += 1
						end
					end
					boxed = n >= P.BoxCops
				end
				-- never pulled over on a stunt feature (wall rides, loops, ramps): the cops keep off them
				local filling = false
				if nearLevel <= P.CopRadius and not stuntHere then
					if AS:airGap(pos) > CC.Chase.ArrestAirGap then
						filling = P.AirFill == true
					else
						filling = speed < P.StopSpeed or flipped or boxed
					end
				end
				if gentle then
					-- (a cop close enough at their level, at any speed, on the ground, not on a stunt piece)
					filling = nearLevel <= FC.BarRadius and not stuntHere and AS:airGap(pos) <= CC.Chase.ArrestAirGap
				end
				if filling then
					st.stopT += dt * (if gentle then FC.BarRate else 1)
				elseif os.clock() - st.bumpAt > CC.Chase.BumpGrace then
					-- the stop timer drains when you get going again (HARD: slower, so stop-and-go
					-- near the cops still adds up); a police car's shove is not getting going (it holds)
					st.stopT = math.max(0, st.stopT - dt * (P.Decay or 2))
				end
				-- (the hold shortens as the chase goes on, Difficulty.Ramp x (1 - r / 2), and with a stock car's steps: pullTimes)
				local need = (ChaseService:pullTimes(player))
				if gentle then
					st.stopT = math.min(st.stopT, need * FC.BarCap) -- (never full in the first ever chase's first minute: nobody is caught)
				elseif capture then
					st.stopT = need -- (the tutorial's capture: the bar full at once, the car stopped by ArrestService)
					AS:begin(player, true)
				elseif st.stopT >= need then
					-- full: ArrestService sends the officer. It waits while the car still rolls faster than
					-- the drive-off speed (a shove) or just after a called-off arrest, and the timer stays
					-- full meanwhile (2026-10-29: it went back to 0 here, so a shove emptied a full bar)
					st.stopT = need
					AS:begin(player)
				end
			end
		end
	end
end

function ChaseService:Init()
	Net.on("PoliceMode", function(player, mode)
		self:setMode(player, mode)
	end)
	Players.PlayerAdded:Connect(function(p)
		writeAttrs(p, stateOf(p))
	end)
	for _, p in Players:GetPlayers() do
		writeAttrs(p, stateOf(p))
	end
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
		raceHeld[p] = nil
	end)
end

function ChaseService:Start()
	-- leaving mid-chase still costs the fine (quitting must never beat being caught)
	local DS = svc("DataService")
	if DS and DS.OnProfileReady then
		-- a (re)join always starts at NO POLICE: a chase only ever starts from the picker
		DS:OnProfileReady(function(player: Player, profile: any)
			local st = stateOf(player)
			st.cooldownUntil = os.clock() + 8 -- a moment to look around first
			self:setMode(player, "None", true)
			backToNoPolice(player, st)
		end)
	end
	if DS and DS.beforeRelease then
		DS:beforeRelease(function(player: Player)
			local st = states[player]
			-- (2026-11-13: not for Admin Abuse's MONEY RUN, whose table says NoLeaveFine: the event chases everyone, and only a catch fines)
			if st and st.heat > 0 and st.d and DS.fine and not st.d.NoLeaveFine then
				pcall(DS.fine, DS, player, st.d.Fine)
			end
		end)
	end
	local acc, attrAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		attrAcc += dt
		if acc >= 0.1 then
			local step = math.min(acc, 0.5)
			acc = 0
			local ok, err = pcall(tick, step)
			if not ok then
				warn("[ChaseService] tick:", err)
			end
		end
		if attrAcc >= 0.2 then
			attrAcc = 0
			for p, st in states do
				if p.Parent then
					writeAttrs(p, st)
				end
			end
		end
	end)
end

return ChaseService
