--!strict
-- ChaseConfig: every number of the police chase, traffic, stunts and rewards, in one
-- place so the server, the clients and the chase simulation (tests/chase_sim.lua) agree.
-- Times are seconds, distances studs, speeds studs/s, cash whole dollars.

local ChaseConfig = {}

ChaseConfig.MaxHeat = 5 -- escalation levels within a chase (attribute Heat, internal)

-- Police modes (2026-10-20 redesign, user: "players can choose to start a chase ... just ai
-- cops. and have certain difficulty ... if caught depending on difficulty the player will
-- lose money"; "instead of easy make it no poliece, normal and hard"). The POLICE button
-- picks NO POLICE / NORMAL / HARD / EXTREME / INSANE (the last two since 2026-10-28) and the
-- choice persists (profile settings.police). With a police mode the AI police chase you, and a
-- new chase starts Chase.Restart seconds after each arrest. There is no escaping: a chase ends when you are caught (or when you switch
-- to NO POLICE, which drops that chase's earnings but costs no fine).
-- While actually chased (moving at Earn.MinSpeed+ with a cop within Earn.Range) you earn
-- Earn.PerSecond, growing by Earn.Growth per minute of chase (capped at GrowthCap s); tricks
-- and driving income (x its air / near-miss multiplier) pay x StuntMult (the chase badge on the
-- popups). All of it
-- is settled when caught: earned - Fine (cash never below $0); leaving mid-chase still costs
-- the fine. The police escalate through levels 1..5 at Levels (seconds of chase): Units,
-- TopSpeed, Accel, TrafficAwareness, RadioPing (reveal your position every N s, 0 = never)
-- and Roadblocks.Interval are indexed by level.
--
-- Adversarial model (why these numbers):
--   * AFK / standing still: no earnings (speed gate), cops arrive in 10-25 s and the pull-over
--     takes PullOver.Hold + the officer's run: always a loss of the fine.
--   * hiding far from the cops: no earnings (range gate); radio pings find you.
--   * hovering on FLY: the speed gate is horizontal speed, and the cops fly after you.
--   * many short chases: break-even is ~32 s (NORMAL) / ~43 s (HARD) of pressured driving;
--     quitting the game just before an arrest still costs the fine, switching to NO POLICE
--     drops the earnings.
--   * trick farming in a chase: StuntService's repeat decay and Rewards.CashBucket (12 $/s
--     refill) cap it before the multiplier.
--   * HARD pays more per second and grows faster (5 minutes of pressured driving ~ +$12.9k
--     net, ~$8.6k at 70% pressure) but its cops start as fast as a stock Roadster (faster from
--     level 2 since 2026-10-28), fly, ram, set roadblocks and pull you over in 0.9 s: careless
--     drivers lose $1,200 a time.
--   * EXTREME / INSANE (4 / 5 stars, 2026-10-28) pay 2x / 4x HARD per second but their cops
--     are faster than the car you can afford early (TopSpeed below), so an under-upgraded car
--     is caught before the pot covers the fine (break-even ~45 s of pressured driving): the
--     cops and the fine, not a lock, keep weak cars out (no gates: numbers only).
-- Word = the picker's word (Hud), Stars = the lit stars (picker, chase panel, banner, cockpit).
-- Color = the mode's own colour on its picker card (stars, word, a faint wash; red stars without).
-- MinKW = the mode is locked until the car's power (Config.stats kw) reaches this: ChaseService
-- refuses the pick, the picker darkens the card with a padlock and UPGRADE CAR (2026-10-28).
-- ChaseConfig.locked(d, kw) is the one test both use.
-- Ease = the upgrade easing (2026-10-28, user: "based on the cars upgrade speed and handling and
-- engine it should make it so difficulty of 2,3,4,5 ai gets a little easier especially for 3, for
-- mid upgrades and 4,5 for max ones"): ChaseService eases a chase by ChaseConfig.ease(d,
-- carShare) = Max x the car's share between From and Full (carShare: 0 stock .. 1 Speed 5 /
-- Handling 5 / Hyper), applied by ChaseConfig.eased (slower, slower-reacting, softer-blocking
-- cops; same count, same pay, same pull-over).
-- Oncoming = cops spawned AHEAD of a driving target that come the other way at them (PoliceService;
-- user: "especially for 5 stars have like more cop cars come the other direction from you to stop
-- you where the player should be able to avoid them but it be harder"): Count per level (extra
-- to Units), one every Every s, Ahead studs along your road, only while you drive MinSpeed+ on
-- the ground; inside Commit studs they stop re-aiming, so a late swerve gets past.
-- Ramp (2026-10-29, user: "make it so as time goes on difficulty increases for all difficulties - but
-- obviously a lot more so for 5 star, more so for 4 , more for 3 and somewhat for 2"): on top of the
-- escalation levels, r = min(Max, PerMinute x minutes of chase) grows from the start: the cops' top
-- speed and acceleration x (1 + r), the officer's run x (1 + r), the pull-over hold x (1 - r / 2)
-- (ChaseService:ramp; PoliceService, ArrestService). NORMAL +2.5 %/min to +15 %, HARD +5 % to +30 %,
-- EXTREME +8 % to +45 %, INSANE +12 % to +60 % (at 5 min: INSANE's level-5 cops 178 -> 285 studs/s).
-- PullOver.AbortSpeed / Reach (optional): this difficulty's Chase.AbortSpeed / OfficerReach.
-- Recycle / SearchSpeed (2026-10-28, user: "when you run away and they already spawned, they take a
-- long time to get to you, it shouldnt be like that"; PoliceService): a pursuing cop that has been
-- Recycle.Far+ studs from you for Recycle.After s is replaced by a fresh one near you (Ahead: spawned in
-- front of you while you move); a cop that reaches where you were last seen heads for you at
-- SearchSpeed x its top speed instead of crawling at patrol speed (46). nil = the old behaviour.
ChaseConfig.Difficulties = { "None", "Normal", "Hard", "Extreme", "Insane" }
ChaseConfig.Difficulty = {
	-- NO POLICE: free roam, nobody chases you (picking it ends a chase: no fine, and the
	-- chase's unsettled earnings are dropped, so it is never a way to cash out early)
	None = { Stars = 0, Word = "NO POLICE", NoPolice = true, StuntMult = 1 },
	Normal = {
		Stars = 2,
		Word = "NORMAL",
		-- income cut 2026-10-28 (approved by the user in the upgrades session: "Apply it"; Kukirin Life
		-- pace for a beginner, ~2.4 h to the first $20k): PerSecond 12 -> 4 (HARD 25 -> 12,
		-- DriveIncome.MaxPerSecond 6 -> 3, takedown halved, stunts / air roll cut to about a third:
		-- Rewards). Fines kept at 400 / 1,200 (user: "make stunts even less than half by the way, keep
		-- fine the same"; 150 / 600 for a few minutes before that).
		Earn = { PerSecond = 4, Growth = 0.25, GrowthCap = 300, MinSpeed = 20, Range = 200 },
		StuntMult = 1.5, -- tricks and driving income (incl. its air / near-miss multiplier) x this during the chase
		Fine = 400,
		Levels = { 0, 45, 90, 150, 220 },
		Units = { 3, 3, 4, 5, 5 },
		SpawnInterval = 2.2,
		TopSpeed = { 98, 102, 106, 110, 114 },
		Accel = { 32, 34, 36, 38, 40 },
		TrafficAwareness = { 0.35, 0.4, 0.5, 0.55, 0.6 },
		RadioPing = { 0, 0, 22, 18, 15 },
		DirectRange = 240,
		RamRange = 34,
		CatchUpBoost = 1.15,
		Fly = true,
		FlySpeed = 0.9, -- x their top speed in the air
		-- stopped (StopSpeed), flipped, or boxed in (BoxCops+ cops within BoxRadius while under
		-- BoxSpeed) with a cop within CopRadius for Hold s -> an officer comes to your door
		-- (drive off faster than Chase.AbortSpeed before they get there to escape)
		PullOver = { StopSpeed = 12, Hold = 1.5, CopRadius = 22, OfficerSpeed = 20, FootRange = 40, BoxCops = 2, BoxRadius = 28, BoxSpeed = 24 },
		Roadblocks = { FromLevel = 3, Interval = { 0, 0, 30, 26, 22 } },
		Ease = { From = 0.1, Full = 0.45, Max = 0.08 }, -- a little, early (first upgrades)
		Recycle = { Far = 800, After = 6 }, -- gentler than HARD's: no spawning ahead, no fast search
		Ramp = { PerMinute = 0.025, Max = 0.15 }, -- (see Ramp at the top: "somewhat for 2")
	},
	-- HARD, 2026-10-28 (user: "for 3,4,5 stars, theres a lot more police especially for 4 and 5, and
	-- dont make it harder like they do op things like pull you out of car, but make their cop cars
	-- faster, and ai better at blocking"): Units 4 / 5 / 6 / 7 / 8 -> 5 / 6 / 8 / 9 / 10, TopSpeed
	-- 112 .. 128 -> 118 .. 134 (level 5 = a Speed 2 car), Accel 40 .. 48 -> 42 .. 50, SpawnInterval
	-- 1.4 -> 1.2, cut-ins further ahead and from further out (Precise BlockAhead 1.4 -> 1.6, CutIn,
	-- Flank); the pull-over is unchanged. Mid upgrades ease it most (Ease). Then (user, after playing
	-- it on a stock car: "its better but needs to be even harder since car isnt upgraded, like police
	-- are pretty good and its good that they dont unfairly snatch you out of car"): TopSpeed 118 .. 134
	-- -> 122 .. 138, Accel 42 .. 50 -> 44 .. 52, Units 5 / 6 / 8 / 9 / 10 -> 6 / 7 / 8 / 10 / 11,
	-- SpawnInterval 1.2 -> 1.0, CatchUpBoost 1.3 -> 1.45, RadioPing 20 .. 9 -> 14 .. 7, plus Recycle
	-- (550 studs, 3 s, ahead) and SearchSpeed 0.85: the pack stays on you. Pull-over still unchanged.
	Hard = {
		Stars = 3,
		Word = "HARD",
		-- income cut 2026-10-28 (NORMAL's note): PerSecond 25 -> 12 for a while, then back to 25 with
		-- EXTREME / INSANE's 50 / 100 (user: "Yes, restore them": the cut stays on the beginning only,
		-- NORMAL / driving / stunts; a new player then maxes the car in ~7 h, the level 5s ~2 h). Fine 1,200.
		-- Then 2026-10-29 (user, after INSANE with a maxed car in the live game: "I made 100k super fast,
		-- this is a little too fast for how much time i spent make it 4/s, 6/s 12/s, 25/s"): HARD 25 -> 6,
		-- EXTREME 50 -> 12, INSANE 100 -> 25, NORMAL stays 4; growth, StuntMult and the fines unchanged, so
		-- the pot alone covers the fine after ~2-2.4 min of pressured driving (was ~40 s; NORMAL ~85 s).
		Earn = { PerSecond = 6, Growth = 0.35, GrowthCap = 300, MinSpeed = 20, Range = 200 },
		StuntMult = 2.0,
		Fine = 1200,
		Levels = { 0, 35, 75, 125, 185 },
		Units = { 6, 7, 8, 10, 11 },
		SpawnInterval = 1.0,
		TopSpeed = { 122, 126, 130, 134, 138 },
		Accel = { 44, 46, 48, 50, 52 },
		TrafficAwareness = { 0.6, 0.65, 0.7, 0.8, 0.85 },
		RadioPing = { 14, 12, 10, 8, 7 },
		DirectRange = 320,
		RamRange = 45,
		CatchUpBoost = 1.45, -- 1.3 until 2026-10-28 (2026-10-21: 1.25 -> 1.3; 1.4 + Decay 0.8 then caught the test bot in ~15 s)
		Recycle = { Far = 550, After = 3, Ahead = true },
		SearchSpeed = 0.85,
		Fly = true,
		FlySpeed = 1.1,
		-- user: "the hard poliece ... needs to be a little bit harder in terms of timing to get
		-- caught and it needs to be more accurate too": shorter hold, faster officer, a more
		-- forgiving "stopped" speed (drive-off still escapes: Chase.AbortSpeed)
		PullOver = { StopSpeed = 18, Hold = 0.9, CopRadius = 28, OfficerSpeed = 30, FootRange = 50, BoxCops = 2, BoxRadius = 34, BoxSpeed = 32, Decay = 1.4 },
		-- precise driving (PoliceService): intercept lead from their own top speed, match the
		-- target's speed when closing in (no sliding past), PIT aim at the rear quarter,
		-- cut-ins further ahead, brake-and-turn after overshooting; Flank / CutIn = the ranges (studs)
		-- inside which they flank you / cut in ahead of you (140 / 90 when absent)
		Precise = { ApproachMargin = 16, ApproachRange = 70, PitOffset = 3.5, BlockAhead = 1.6, Overshoot = 55, Flank = 150, CutIn = 100 },
		Roadblocks = { FromLevel = 2, Interval = { 0, 28, 24, 20, 16 } },
		Ease = { From = 0.25, Full = 0.6, Max = 0.15 }, -- the most, by mid upgrades (Speed 3 / Handling 3 / Race = 0.6)
		-- a quicker arrest for a weak car (2026-10-29, user: "i think hard just make it so the arrest is much
		-- faster if car is slower and weaker especially at first"; ChaseConfig.weakened): StartGrace and the
		-- PullOver rows move toward these by k = 1 - carShare / Share: a stock car all the way (pulled over
		-- after 0.35 s stopped instead of 0.9, the officer at 44 studs/s instead of 30, arrests from 3 s
		-- into the chase instead of 6), Speed 1 / Handling 1 ~2/3, Speed 2 / Handling 2 / Sport (0.37) a
		-- little, none from carShare 0.45 up
		-- Then (user: "for police when it gets to hard mode especially having no upgrades you can make the
		-- arrest faster. still too slow and you can get out of it fairly easy"): Hold 0.35 -> 0.15, officer
		-- 44 -> 70, stop timer drain 0.7 -> 0.4, StopSpeed 21 -> 30, boxed in under 50, and the escape harder:
		-- AbortSpeed 60 (you must be doing 60+ studs/s to drive off before the officer reaches the door;
		-- Chase.AbortSpeed 22 otherwise) and Reach 1.2 (an officer not at the door yet steps up to it after
		-- 1.2 s; Chase.OfficerReach 4). Also in the first chase once it has turned HARD (ChaseService).
		Weak = { Share = 0.45, StartGrace = 3, PullOver = { Hold = 0.15, StopSpeed = 30, CopRadius = 36, OfficerSpeed = 70, BoxRadius = 40, BoxSpeed = 50, Decay = 0.4, AbortSpeed = 60, Reach = 1.2 } },
		Ramp = { PerMinute = 0.05, Max = 0.3 }, -- (see Ramp at the top: "more for 3")
	},
	-- EXTREME (4 stars) and INSANE (5 stars), 2026-10-28 (user: "add 5 star modes, so 2 harder ones
	-- both with more poliece. You also need to make them really hard especially 5 starts needs to
	-- pretty much only be possible with close/almost max upgrades. Adjust economy too based on this
	-- addional bonus", then "a lot more police especially for 4 and 5 ... dont make it harder like
	-- they do op things like pull you out of car, but make their cop cars faster, and ai better at
	-- blocking"). Your top speed (Config.stats) is 120 studs/s stock + 8 per Speed level + the
	-- engine (Sport 6 / Race 12 / Hyper 20): 136 at Speed 2, 156 at Speed 3 + Race, 172 at Speed 4 +
	-- Hyper (or Speed 5 + Race), 180 maxed (the Aurora engine 191). The cops' TopSpeed rows are set
	-- against that ladder: EXTREME's level-1 cops (138) are a Speed 2 car and its level 5 (160) a
	-- Speed 5 one on the stock engine; INSANE's start (158) faster than Speed 3 + Race and end (178)
	-- just under a maxed car, so only a nearly maxed car stays ahead of them on the straights.
	-- Many more cops (up to 12 / 16 + the oncoming ones; Chase.
	-- GlobalPoliceCap), sooner, blocking harder (Precise), roadblocks from level 1. The pull-over is
	-- HARD's, except that boxing you in takes 3 cops (BoxCops), so the bigger packs don't turn every
	-- slow corner into an arrest. Pay (CLAUDE.md "4 and 5 star modes"): 50 / 100 per second (x2 / x4
	-- HARD's 25; 30 / 60 while the income cut covered every mode, until the user restored the pre-cut
	-- pay of HARD and up: "Yes, restore them"; 12 / 25 since 2026-10-29, HARD's note), faster growth,
	-- a bigger stunt multiplier, fines 2,500 /
	-- 5,000: the fines were never cut (user, in the upgrades session: "keep fine the same", so NORMAL /
	-- HARD stay 400 / 1,200), and these continue that ladder (1,250 / 2,500 for the first push). HARD,
	-- EXTREME and INSANE then break even after ~45 s of pressured driving, so it is survival that sorts
	-- the cars: a stock car was caught in ~8 s on INSANE in play (a loss); modeled, EXTREME pays best for
	-- a Speed 4 + Hyper car and INSANE for maxed ones, more the longer you last. Easing (Ease) only for
	-- nearly maxed cars.
	Extreme = {
		Stars = 4,
		Word = "EXTREME",
		Color = { 255, 140, 30 }, -- orange: its picker card's stars, word and wash (user: "adjust extreme and insane colors to be different")
		-- locked under this car power (Config.stats kw; user: "maybe we have 4 and 5 star locked, 4 star
		-- until x kW, and 5 star at y kW"): 800 = about Speed 3 + Race (827) or Speed 2 + Hyper (842)
		MinKW = 800,
		Earn = { PerSecond = 12, Growth = 0.5, GrowthCap = 300, MinSpeed = 20, Range = 200 }, -- 30 after the cut, 50 again, 12 since 2026-10-29 (HARD's note)
		StuntMult = 2.5,
		Fine = 2500,
		Levels = { 0, 30, 65, 110, 160 },
		Units = { 7, 8, 10, 11, 12 },
		SpawnInterval = 1.0,
		TopSpeed = { 138, 144, 150, 155, 160 },
		Accel = { 50, 52, 54, 56, 58 },
		TrafficAwareness = { 0.75, 0.8, 0.85, 0.9, 0.92 },
		RadioPing = { 15, 12, 10, 9, 8 },
		DirectRange = 360,
		RamRange = 50,
		CatchUpBoost = 1.5, -- 1.35 until HARD's 1.45 (2026-10-28)
		Recycle = { Far = 550, After = 2.5, Ahead = true },
		SearchSpeed = 0.9,
		Ramp = { PerMinute = 0.08, Max = 0.45 }, -- ("more so for 4")
		Fly = true,
		FlySpeed = 1.15,
		PullOver = { StopSpeed = 18, Hold = 0.9, CopRadius = 28, OfficerSpeed = 30, FootRange = 50, BoxCops = 3, BoxRadius = 34, BoxSpeed = 32, Decay = 1.4 },
		Precise = { ApproachMargin = 20, ApproachRange = 80, PitOffset = 3.5, BlockAhead = 1.9, Overshoot = 60, Flank = 165, CutIn = 115 },
		Roadblocks = { FromLevel = 1, Interval = { 26, 22, 18, 16, 14 } },
		Oncoming = { Count = { 1, 1, 1, 2, 2 }, Every = 9, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70 },
		Ease = { From = 0.55, Full = 0.95, Max = 0.12 },
	},
	Insane = {
		Stars = 5,
		Word = "INSANE",
		Color = { 190, 70, 255 }, -- purple
		MinKW = 1000, -- about Speed 4 + Hyper (1,032) or Speed 5 + Race (1,015); maxed 1,134
		Earn = { PerSecond = 25, Growth = 0.6, GrowthCap = 300, MinSpeed = 20, Range = 200 }, -- 60 after the cut, 100 again, 25 since 2026-10-29 (HARD's note)
		StuntMult = 3,
		Fine = 5000,
		Levels = { 0, 25, 55, 95, 140 },
		Units = { 8, 10, 12, 14, 16 },
		SpawnInterval = 0.8,
		TopSpeed = { 158, 164, 169, 174, 178 },
		Accel = { 58, 60, 62, 64, 66 },
		TrafficAwareness = { 0.85, 0.9, 0.94, 0.97, 1 },
		RadioPing = { 12, 10, 8, 7, 6 },
		DirectRange = 400,
		RamRange = 55,
		CatchUpBoost = 1.55, -- 1.4 until HARD's 1.45 (2026-10-28)
		Recycle = { Far = 500, After = 2, Ahead = true },
		SearchSpeed = 0.95,
		Ramp = { PerMinute = 0.12, Max = 0.6 }, -- ("a lot more so for 5 star")
		Fly = true,
		FlySpeed = 1.2,
		PullOver = { StopSpeed = 18, Hold = 0.9, CopRadius = 28, OfficerSpeed = 30, FootRange = 50, BoxCops = 3, BoxRadius = 34, BoxSpeed = 32, Decay = 1.4 },
		Precise = { ApproachMargin = 24, ApproachRange = 90, PitOffset = 3.5, BlockAhead = 2.2, Overshoot = 65, Flank = 180, CutIn = 130 },
		Roadblocks = { FromLevel = 1, Interval = { 20, 17, 14, 12, 10 } },
		Oncoming = { Count = { 2, 2, 3, 3, 4 }, Every = 5, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70 },
		Ease = { From = 0.65, Full = 1, Max = 0.12 },
	},
}

-- d with the quicker arrest of Difficulty.Weak for a car with this carShare (0.1 steps, built once):
-- StartGrace and the PullOver numbers moved toward Weak's by k = 1 - share / Weak.Share; Weakened = k.
-- d itself when it has no Weak or the car is strong enough.
local weakCache: { [any]: { [number]: any } } = {}
function ChaseConfig.weakened(d: any, share: number): any
	local W = type(d) == "table" and d.Weak
	if not W or share >= W.Share then
		return d
	end
	local k = math.floor(math.clamp(1 - share / W.Share, 0, 1) * 10 + 0.5) / 10
	if k <= 0 then
		return d
	end
	local byK = weakCache[d]
	if not byK then
		byK = {}
		weakCache[d] = byK
	end
	if byK[k] then
		return byK[k]
	end
	local t = table.clone(d)
	local grace = d.StartGrace or ChaseConfig.Chase.StartGrace
	if W.StartGrace then
		t.StartGrace = grace + (W.StartGrace - grace) * k
	end
	local po = table.clone(d.PullOver)
	-- (AbortSpeed / Reach default to the Chase table's AbortSpeed / OfficerReach)
	local defaults = { AbortSpeed = ChaseConfig.Chase.AbortSpeed, Reach = ChaseConfig.Chase.OfficerReach }
	for key, v in W.PullOver or {} do
		local base = d.PullOver[key]
		if base == nil then
			base = defaults[key]
		end
		if type(base) == "number" and type(v) == "number" then
			po[key] = base + (v - base) * k
		end
	end
	t.PullOver = po
	t.Weakened = k
	byK[k] = t
	return t
end

-- The time ramp of difficulty d after `seconds` of chase: 0 .. d.Ramp.Max.
function ChaseConfig.ramp(d: any, seconds: number): number
	local R = type(d) == "table" and d.Ramp
	if not R then
		return 0
	end
	return math.clamp(R.PerMinute * math.max(0, seconds) / 60, 0, R.Max)
end

-- Is difficulty d locked for a car with this power (Config.stats kw)?
function ChaseConfig.locked(d: any, kw: number?): boolean
	return type(d) == "table" and type(d.MinKW) == "number" and (tonumber(kw) or 0) < d.MinKW
end

-- Upgrade easing (Difficulty.Ease). carShare = how far a car is upgraded, 0 (stock) .. 1 (Speed 5,
-- Handling 5, the Hyper engine or better): Speed / Handling levels 0..5 and the engine's top-speed
-- stat (Config.Cosmetics: Sport 6, Race 12, Hyper 20, Aurora 31) over EngineTop.
ChaseConfig.CarShare = { Speed = 0.4, Handling = 0.3, Engine = 0.3, EngineTop = 20 }
function ChaseConfig.carShare(speedLevel: number, handlingLevel: number, engineTop: number): number
	local W = ChaseConfig.CarShare
	local s = W.Speed * math.clamp(speedLevel, 0, 5) / 5 + W.Handling * math.clamp(handlingLevel, 0, 5) / 5
	return math.clamp(s + W.Engine * math.clamp(engineTop / W.EngineTop, 0, 1), 0, 1)
end

-- How much easier difficulty d is for a car with this share: 0 .. d.Ease.Max.
function ChaseConfig.ease(d: any, share: number): number
	local E = type(d) == "table" and d.Ease
	if not E then
		return 0
	end
	return E.Max * math.clamp((share - E.From) / math.max(0.01, E.Full - E.From), 0, 1)
end

-- d made e easier (0.01 steps, built once): cop top speed x (1 - 0.4e), acceleration x (1 - 0.5e),
-- catch-up boost and the cutting in / flanking (BlockScale) x (1 - e) toward none, the lead they aim
-- ahead of you x (1 - 0.5e), new cops e x 100 % slower to arrive, a re-aim only every e s
-- (ThinkInterval). Units, pay, fine, pull-over and the oncoming cops are unchanged. Eased = e.
local easedCache: { [any]: { [number]: any } } = {}
function ChaseConfig.eased(d: any, e: number): any
	e = math.floor(e * 100 + 0.5) / 100
	if e <= 0 or type(d) ~= "table" or not d.TopSpeed then
		return d
	end
	local byE = easedCache[d]
	if not byE then
		byE = {}
		easedCache[d] = byE
	end
	local cached = byE[e]
	if cached then
		return cached
	end
	local function scaled(list: { number }, k: number): { number }
		local out = {}
		for i, v in list do
			out[i] = v * k
		end
		return out
	end
	local t = table.clone(d)
	t.TopSpeed = scaled(d.TopSpeed, 1 - 0.4 * e)
	t.Accel = scaled(d.Accel, 1 - 0.5 * e)
	t.CatchUpBoost = 1 + ((d.CatchUpBoost or 1) - 1) * (1 - e)
	t.BlockScale = (d.BlockScale or 1) * (1 - e)
	t.LeadScale = (d.LeadScale or 1) * (1 - 0.5 * e)
	t.SpawnInterval = d.SpawnInterval * (1 + e)
	t.ThinkInterval = math.max(d.ThinkInterval or 0, e)
	t.Eased = e
	byE[e] = t
	return t
end
-- A player's FIRST EVER NORMAL chase (profile.chases == 0, i.e. never caught yet; the tutorial's
-- POLICE step is usually this one) is easier to survive (user 2026-10-23: "make escaping
-- poliece a little easier initial normal mode, like first normal poliece chase"). These rows
-- override Difficulty.Normal (ChaseConfig.firstNormal() merges them); everything not listed,
-- including Earn, StuntMult and Fine, stays NORMAL's, so the pot pays exactly as usual.
-- There is no escape in this game (a chase runs until caught), so "easier" = cops a bit slower,
-- one fewer early on, escalating later, and the pull-over slower to build.
ChaseConfig.FirstNormal = {
	-- 2026-10-27 (user: "make initial poliece car more like normal mode but a little easier. its too
	-- easy now"): every row about 80 % of the way from the 2026-10-25 values to NORMAL's, the
	-- lazier-pursuit knobs nearly off. Brackets: (NORMAL; 2026-10-25 value).
	StartGrace = 8, -- (6; 9) no pull-over in the first seconds (7 until 2026-10-29)
	Levels = { 0, 48, 95, 158, 231 }, -- (0 / 45 / 90 / 150 / 220; 0 / 58 / 115 / 190 / 275)
	Units = { 2, 3, 4, 5, 5 }, -- (3 / 3 / 4 / 5 / 5; 2 / 3 / 3 / 4 / 4)
	SpawnInterval = 2.4, -- (2.2; 3.1) a second cop arrives a little later
	TopSpeed = { 94, 98, 102, 106, 109 }, -- x0.96 (98 / 102 / 106 / 110 / 114; x0.90; x0.98 until 2026-10-29)
	Accel = { 31, 33, 35, 36, 38 }, -- x0.96 (32 / 34 / 36 / 38 / 40; x0.90; x0.98 until 2026-10-29)
	CatchUpBoost = 1.13, -- (1.15; 1.07)
	TrafficAwareness = { 0.33, 0.38, 0.48, 0.53, 0.57 }, -- (0.35 / 0.4 / 0.5 / 0.55 / 0.6; 0.25 / 0.3 / 0.38 / 0.43 / 0.45)
	RadioPing = { 0, 0, 24, 20, 16 }, -- (0 / 0 / 22 / 18 / 15; 0 / 0 / 30 / 26 / 22)
	DirectRange = 233, -- (240; 205) only this close do they drive straight at you, else by road
	RamRange = 32, -- (34; 25) they aim at the car itself only this close
	FlySpeed = 0.88, -- (0.9; 0.82) x their top speed in the air
	-- lazier pursuit (PoliceService knobs, default off for every other difficulty), nearly off:
	ThinkInterval = 0.05, -- (off; 0.22) a cop re-aims only this often (slower reactions)
	LeadScale = 0.96, -- (1; 0.8) x the lead they aim ahead of you
	BlockScale = 0.9, -- (1; 0.5) the cutting in ahead / flanking
	-- (FollowGap / FollowMargin, the hang-back, are gone: NORMAL has none; 2026-10-25: 24 / 10)
	-- a slightly more forgiving pull-over than NORMAL's (StopSpeed / Hold / CopRadius / OfficerSpeed /
	-- FootRange, box cops within BoxRadius under BoxSpeed, drain per s):
	-- (12 / 1.5 / 22 / 20 / 40, 2 within 28 under 24, 2; 10 / 2.2 / 19 / 17 / 33, 2 within 23 under 19, 2.5)
	-- (Hold 1.65 until 2026-10-29)
	PullOver = { StopSpeed = 11.5, Hold = 1.9, CopRadius = 21, OfficerSpeed = 19, FootRange = 38, BoxCops = 2, BoxRadius = 27, BoxSpeed = 23, Decay = 2.1 },
	Roadblocks = { FromLevel = 3, Interval = { 0, 0, 32, 28, 24 } }, -- from level 3 like NORMAL, a little rarer (0 / 0 / 30 / 26 / 22; from level 4)
	-- 2026-10-29 (user: "before police turns to hard initially keep police chase easier"): until the
	-- switch to HARD none of the newer NORMAL pressure (cops recycled near you when left behind,
	-- 2026-10-28; the time ramp, 2026-10-29), a pull-over a little slower to start and build
	-- (StartGrace 7 -> 8, Hold 1.65 -> 1.9) and cops x0.98 -> x0.96 of NORMAL's speed / acceleration
	-- (rows above). HARD's own Recycle / Ramp come in with the blend (firstToHard, k >= 0.5).
	Recycle = false,
	Ramp = false,
}

local firstNormal: any = nil
-- Difficulty.Normal with the FirstNormal rows on top (built once; First = true marks it).
function ChaseConfig.firstNormal(): any
	if not firstNormal then
		local t = table.clone(ChaseConfig.Difficulty.Normal)
		for k, v in ChaseConfig.FirstNormal do
			t[k] = v
		end
		t.First = true
		firstNormal = t
	end
	return firstNormal
end

-- The first NORMAL chase's two extra rules (user 2026-10-23: "for the poliece chase initially if
-- you 1, if you go back to spawn it resets, it should not reset for first poliece chase only.
-- 2, if player goes past 4:00 on poliece chase initially turn the easy medium cops for the first
-- time into hard"):
--   1. the Home safe zone does not end / pause it (ChaseService, ArrestService)
--   2. past After seconds the eased cops turn HARD for the rest of that chase, blended over
--      Ramp seconds (ChaseConfig.firstToHard), the police level restarting at HARD's
--      StartLevel; pot, fine and the stunt multiplier stay NORMAL's.
ChaseConfig.FirstNormalHard = {
	After = 90, -- seconds of chase (the chase timer); 2026-10-28 was 240 (user: "after 1:30 being chased by poliece then make it so it turns to hard mode chase")
	Ramp = 6, -- seconds from the eased numbers to HARD's
	StartLevel = 2, -- HARD escalation level the police start the switch at (1..5)
}

-- what the eased-only knobs mean when they are "off" (HARD has none of them)
local EASED_OFF = { ThinkInterval = 0, LeadScale = 1, BlockScale = 1 }
-- kept from the first chase whatever k is (pay / fine rules stay NORMAL's)
local KEEP = { Earn = true, StuntMult = true, Fine = true }
local blends: { [number]: any } = {}

local function mix(a: any, b: any, k: number): any
	if type(a) == "number" and type(b) == "number" then
		return a + (b - a) * k
	end
	if type(a) == "table" and type(b) == "table" then
		local t = {}
		for key, v in a do
			t[key] = mix(v, b[key], k)
		end
		for key, v in b do
			if t[key] == nil then
				t[key] = mix(nil, v, k)
			end
		end
		return t
	end
	if a == nil then
		return if k >= 0.5 then b else nil
	end
	if b == nil then
		return if k >= 0.5 then nil else a
	end
	return if k >= 0.5 then b else a
end

-- The first NORMAL chase's table k of the way (0..1, in 0.1 steps) to HARD.
function ChaseConfig.firstToHard(k: number): any
	k = math.clamp(math.floor(k * 10 + 0.5) / 10, 0, 1)
	local cached = blends[k]
	if cached then
		return cached
	end
	local a, b = ChaseConfig.firstNormal(), ChaseConfig.Difficulty.Hard
	local t = {}
	for key, v in a do
		if KEEP[key] then
			t[key] = v
		elseif EASED_OFF[key] ~= nil and b[key] == nil then
			t[key] = v + (EASED_OFF[key] - v) * k
		else
			t[key] = mix(v, b[key], k)
		end
	end
	for key, v in b do
		if t[key] == nil and not KEEP[key] then
			t[key] = mix(nil, v, k)
		end
	end
	t.Levels = b.Levels -- the level clock restarts at the switch (ChaseService)
	t.Units = {}
	for i, u in b.Units do
		t.Units[i] = math.floor(a.Units[i] + (u - a.Units[i]) * k + 0.5)
	end
	t.First = if k < 0.5 then true else nil
	t.Stars = if k >= 1 then b.Stars else a.Stars
	t.HardBlend = k
	blends[k] = t
	return t
end

ChaseConfig.Chase = {
	GlobalPoliceCap = 22, -- AI police physics cars, server-wide (patrols included); 14 until INSANE's 16 units + 4 oncoming (2026-10-28)
	StartGrace = 6, -- no pull-over in the first seconds (the cops need to arrive anyway)
	Cooldown = 10, -- after being caught, before the next chase can start
	Restart = 15, -- NORMAL / HARD stay on: a new chase starts this long after being caught
	DefaultMode = "None", -- new players start with NO POLICE (learn to drive and fly first)
	ReleaseDelay = 3.4, -- caught -> CAUGHT screen -> uncuffed by your car, the cops drive off
	OfficerReach = 4, -- an officer still not at the door after this many seconds steps up to it
	PoseSeconds = 1.9, -- hands up, then hands behind the back, then cuffed
	AbortSpeed = 22, -- driving off faster than this while the officer is still running = no arrest
	-- a police car's shove is not driving off (2026-10-29, user: "i also kept getting bumped by the
	-- police and getting bumped so hard it was resetting the arrest bar"): for this long after a cop
	-- hits your car (PoliceService contacts, Police.Bump*) the pull-over bar doesn't drain and a
	-- running officer is not called off by your car's speed (ChaseService:shoved)
	BumpGrace = 1.2,
	AbortDistance = 70, -- officer this far from you = gives up
	FlipUpY = 0.25, -- a car this far over (UpVector.Y) counts as stopped (wrecked / flipped)
	OfficerColor = { 26, 44, 96 }, -- navy uniform
}

-- Driving income (user: "player gets marchinal cash for riding and going faster speed"), in
-- every mode: MaxPerSecond x share^Exponent, share = speed / your top speed (from MinShare,
-- capped at 1.3), x StuntMult into the chase pot during a NORMAL / HARD chase, else paid every
-- PayEvery seconds once a whole dollar has built up (so faster = more frequent pops). Farm model: holding W round the ring road or circling on FLY builds
-- "fatigue" (seconds of uninterrupted earning) and the rate halves every FatigueHalfLife s;
-- fatigue recovers at RecoverRate per second while not earning and drops by TrickRelief per
-- trick / near miss. The income is multiplied by the player's IncomeMulti (air x near misses,
-- capped: Rewards.IncomeCap). A stock Roadster at top speed: $3/s fresh, decaying over an endless
-- uninterrupted drive (~$520 in total), ~$65/min if you alternate 2 min driving / 2 min stopped.
-- 2026-10-23 economy pass (user: "make near misses a x multiplier"): MaxPerSecond 2.5 -> 3 replaces
-- the flat $15 near-miss payouts (casual "quests + driving" income -4 %, chaser -3 % vs the
-- approved model; the ring inner-lane near-miss farm $437 -> $329/min).
-- v3 (2026-10-24, user: "that $3 is only at max speed. slower speeds its $1 and mid speed is $2"):
-- Exponent 2 -> 1, so the rate is linear in speed ($0.90/s at 30 % of top, $2/s at 2/3, $3/s at
-- top) and boosting past top pays less ($3.90 at 1.3x, was $5.07); casual free roam ~+19 %.
-- v3.1 (2026-10-24) MaxPerSecond 3 -> 6; income cut 2026-10-28 (Difficulty.Normal's note) 6 -> 3:
-- Kukirin Life's $3/s at top speed.
ChaseConfig.DriveIncome = {
	MaxPerSecond = 3,
	MinShare = 0.3,
	Exponent = 1,
	FatigueHalfLife = 120,
	RecoverRate = 1,
	TrickRelief = 20,
	PayEvery = 0.5, -- credits merge into one "+$x" pop per payment (Hud)
}

function ChaseConfig.driveRate(speed: number, top: number, fatigue: number): number
	local D = ChaseConfig.DriveIncome
	local share = math.clamp(speed / math.max(1, top), 0, 1.3)
	if share < D.MinShare then
		return 0
	end
	return D.MaxPerSecond * share ^ D.Exponent * 0.5 ^ (fatigue / D.FatigueHalfLife)
end

-- The difficulty table for a name (Normal when unknown).
function ChaseConfig.difficulty(name: string?): any
	return ChaseConfig.Difficulty[name or ""] or ChaseConfig.Difficulty.Normal
end

-- Escalation level 1..5 after `seconds` of chase.
function ChaseConfig.level(d: any, seconds: number): number
	local level = 1
	for i, start in d.Levels do
		if seconds >= start then
			level = i
		end
	end
	return math.clamp(level, 1, ChaseConfig.MaxHeat)
end

-- Earnings per second after `seconds` of chase (before the speed / range gates).
function ChaseConfig.earnRate(d: any, seconds: number): number
	local e = d.Earn
	return e.PerSecond * (1 + e.Growth * math.min(seconds, e.GrowthCap) / 60)
end

-- Police AI ------------------------------------------------------------------------
ChaseConfig.Police = {
	PatrolCount = 3, -- roaming patrol cars at heat 0 (part of the global cap)
	PatrolSpeed = 46,
	LeaveSpeed = 105, -- cops speed off after a catch (or when the chase ends)
	LeaveFade = 7, -- ...and fade out if they're still around players after this many seconds
	SpawnMin = 260, -- spawn this far from the chased player...
	SpawnMax = 750, -- ...but no farther
	SpawnInterval = 1.6, -- per chased player
	DirectRange = 240, -- with line of sight inside this range cops drive straight at you
	RamRange = 34, -- inside this they aim at the car itself
	FlankOffset = 15,
	BlockAhead = 32,
	CatchUpRange = 450, -- farther than this from their target...
	CatchUpBoost = 1.15, -- ...cops drive this much faster (out of sight anyway)
	RouteReplan = 1.5,
	StuckSeconds = 2.0,
	ReverseSeconds = 1.2,
	DespawnFar = 1300, -- from their target
	DespawnIdle = 25, -- seconds without a target, when no player is within 500
	RespawnStuck = 9,
	-- Stunts shake them: while you are airborne or on a Stick surface they regroup on
	-- the road network at this speed factor.
	RegroupSpeed = 0.8,
	SpinOutTraffic = 2.2,
	SpinRate = 7.5, -- rad/s of yaw while spinning out
	TrafficCrashSpeed = 40, -- a cop overlapping traffic faster than this crashes
	TrafficSlowSpeed = 20,
	TakedownCreditRange = 300, -- the chased player must be this close to a cop's crash
	TakedownCooldownPerCop = 15, -- one takedown reward per cop per this many seconds
	SightRange = 260, -- a cop sees you within this range with line of sight
	RamRadius = 12, -- touching a cop (centre distance) at...
	RamSpeed = 18, -- ...this closing speed while chased escalates the chase by...
	RamCopProgress = 4, -- ...this many seconds
	-- a cop hitting YOUR car (2026-10-29; Chase.BumpGrace): within BumpRadius (centre distance) and
	-- touching by the next 0.1 s check (box overlap) while it closes at BumpSpeed+ of its own, or your
	-- car's velocity jumping BumpKick+ studs/s between two checks with a cop that close (the shove as
	-- the server sees it a moment later; a maxed launch with BOOST is ~19 per check)
	BumpRadius = 20,
	BumpSpeed = 6,
	BumpKick = 24,
	-- ramming a cop flings it like a knocked traffic car; it gets back up and carries on (2026-10-25,
	-- user: "make it so cop cars fly like regular cars when hit. They just eventually get up and keep
	-- chasing you if hit"; PoliceService knockCop, PoliceController ramCheck)
	KnockSpeed = 25, -- closing speed (studs/s) that flings it; slower is a plain bump (pull-overs / box-ins)
	KnockRange = 50, -- the server takes the hitting client's report with its car this close to the cop
	-- (the server sees a client's car a little behind: 29 studs at a 70 studs/s hit in Studio)
	KnockCooldown = 1.5, -- seconds, per cop
	-- (DirectRange, RamRange, CatchUpBoost above are defaults; the difficulty tables override them)
}

ChaseConfig.Roadblock = {
	FromHeat = 3,
	Interval = { 0, 0, 30, 24, 20 },
	Ahead = 360, -- placed this far ahead on the road you are driving
	MinAhead = 220,
	Lifetime = 35,
	PassedDistance = 160,
	CoverFraction = 0.58, -- share of the road width the cruisers cover
	SpikeGap = 9, -- open studs left at the curb past the spike strip
	SpikeDepth = 3.2,
	SpikeSeconds = 4,
	MinNodeClearance = 45, -- keep out of intersections
}

-- Traffic --------------------------------------------------------------------------
-- Deterministic plan (Shared/Traffic). Cars are CarPack meshes (Shared/TrafficCars, generated
-- from CarPack.rbxl) with their real textures, at one shared scale.
ChaseConfig.Traffic = {
	Seed = 20261019,
	MaxCars = 700, -- safety cap on the whole plan (the slot fill and the highway clusters set the real number)
	-- Lights (2026-10-27): TrafficSignalController shows these, and AI traffic stops at the
	-- line in red and pulls away in green with exactly this timing (cycle = 2 x (Green + Amber
	-- + AllRed) = 33 s; each junction's offset and each approach's phase come from the poles
	-- via RoadNetwork.signalOffset / signalPhase).
	Signal = { Green = 12, Amber = 3, AllRed = 1.5 },
	-- Stops at lights and stop signs (user 2026-10-27: "stop at red lights and go on green,
	-- and also stop and slowly turn on stop signs").
	Stop = {
		Back = 5, -- studs: a stopped car's centre stands this far before its lane's end
		Decel = 12, -- studs/s^2 braking for a line
		Accel = 8, -- studs/s^2 pulling away from a light
		SignAccel = 5, -- studs/s^2 pulling away from a stop sign, through the turn
		SignTurnSpeed = 14, -- studs/s at most through the turn after a stop sign
		SignWait = 1.2, -- s: the full stop at a stop sign
		SignMaxWait = 12, -- s: the longest extra wait for a gap at a stop sign
		React = 0.8, -- s after the light turns green before the first car moves
		AmberGrace = 1, -- s of amber the last car of a group may still cross the line in
	},
	-- Groups (user 2026-10-27: spaced out "except sometimes there can be 2 cars kind of close,
	-- or sometimes 3"): every slot of a tour holds Empty / 1 / 2 / 3 cars (Sizes = weights);
	-- a follower repeats the car ahead's drive Lag s later and Gap studs back (Newell's car
	-- following: it queues behind it at a light and pulls away after it). Main slots are one
	-- light cycle apart (every car of a tour meets a light at the same moment of its cycle),
	-- express slots cycle / ExpressDiv apart.
	-- 2026-10-27 later (user: "its only grouped cars. We need way more cars but spaced apart in
	-- distance especially on highways", "dont make cars in traffic either one behind the other,
	-- there should be gaps"): single cars only (Sizes = { 1 }; groups were 0.6 / 0.28 / 0.12 main,
	-- 0.65 / 0.25 / 0.1 express), the highway express lane 3x as often (ExpressDiv 5 -> 15: a slot
	-- every 2.2 s, ~150 studs apart at highway speed) and fuller (Empty 0.45 -> 0.25); streets stay
	-- occasional (one slot per light cycle, Empty 0.15; tours without lights or signs: FreeDiv).
	-- The highways no longer use slots for their cars: see Express below.
	Platoon = {
		Lag = 0.8,
		Gap = 22, -- the longest traffic car is 16.8 studs
		Main = { Empty = 0.15, Sizes = { 1 } },
	},
	ExpressDiv = 15, -- express tours close to whole slots of 33 / 15 = 2.2 s (the cars themselves sit anywhere)
	FreeDiv = 5, -- main tours with no light or stop sign: slots 33 / 5 = 6.6 s apart
	-- Express layer (2026-10-24, user: "make the highways of the map have more cars on them"):
	-- every Kind road's traffic lanes per direction are one band, and the band's tours never
	-- leave such roads (straight on or right only). nil = no express layer.
	-- 2026-10-27 later (user: "put highway cars in all 3 lanes at random spots, spaced like now,
	-- mostly single cars with sometimes 2 or 3 near each other in different lanes", "maybe space
	-- a little closer than now but barely"; until then all express cars drove lane 2, a slot every
	-- 2.2 s with a quarter of them empty: 2.93 s apart on average, at least 2.2 s): a band tour
	-- carries clusters at random spots. Cluster = weights of 1 / 2 / 3 cars, each car in its own
	-- lane (lanes picked at random), Stagger studs between neighbours along the road; Gap = seconds
	-- from one cluster's front car to the next cluster's last car: Min plus a random share
	-- (exponential, capped at GapCap x its mean), Mean on average.
	-- Then (user: "then close the gaps and add more cars between gaps. we have enough 2/3 cars so
	-- just do singular"): about twice the clusters, the extra ones single cars (Cluster 0.72 / 0.2 /
	-- 0.08 -> 0.86 / 0.1 / 0.04 keeps the number of 2 / 3 car clusters; Gap Min 1.95 -> 0.9 s, Mean
	-- 2.75 -> 1.45 s, any lane), and LaneGap = seconds at least between two cars of one lane (a
	-- cluster takes lanes free that far back). And (user: "when placing cars. dont put 2 cars behind
	-- each other. Like lets say 1 car is on lane 3, and then car in front is lane 3, we cant do that
	-- unless its a 2+ car line"): two single cars in a row never share a lane.
	-- 2026-10-28 (user: "on highways add more single cars between gaps. not too much more than now,
	-- but just make the places typically with bigger gaps have singular cars"): Fill = after the
	-- clusters are placed (they stay where they were), every gap of Over seconds or more (one
	-- cluster's front car to the next one's last car; ~150 studs at highway speed: about the
	-- longest 1 in 8) gets one single car at its middle +- Jitter x the gap, keeping Gap Min,
	-- LaneGap and the single-car lane rule. Highway cars 446 -> 498. nil = no fill.
	-- Street cars no longer drive onto these roads (no lane is left to merge into): they turn
	-- round before the junction, the U-turn's far point TurnBack studs out past the stop line.
	Express = {
		Kind = "highway",
		LeftTurnCost = 50,
		Cluster = { 0.86, 0.1, 0.04 },
		Stagger = { 8, 30 },
		Gap = { Min = 1.15, Mean = 1.4 },
		GapCap = 2.5,
		LaneGap = 1.8,
		Fill = { Over = 1.85, Jitter = 0.1 },
		TurnBack = 6,
	},
	-- Roads (RoadNetwork chain names) with no AI traffic (2026-10-27, with the highway bands): the
	-- flyovers join a highway at their ends (both ends: the East Viaduct), so their cars could only
	-- turn round on the ramps, right beside the highway's lanes.
	NoTrafficRoads = { "Skyway", "EastViaduct" },
	-- Cruise speed when an edge has no speed of its own.
	Speed = { road = 46, highway = 78, dirt = 34 },
	SpeedFactor = 0.75, -- traffic cruises at this share of an edge's speed (0.85 until 2026-10-24, user: "slow down the cars in the road slightly")
	MinSpeed = 18,
	TurnAccel = 55, -- studs/s^2 sideways in turns (sets the turn speed)
	Scale = 0.58, -- CarPack studs -> game studs (the Korolla becomes 16 long, 7.2 wide)
	-- Plan solver
	PairingAttempts = 8, -- lane pairings tried until one schedules with no empty tour (~0.4 s each)
	ConflictGap = 7.8, -- paths closer than this (centre to centre) conflict
	ConflictExtend = 16, -- studs of lane before/after each turn included in the check
	ConflictMargin = 2.5, -- studs added to half a car length
	ConflictTimeMargin = 0.08, -- seconds of extra separation
	SelfArcGap = 45, -- a tour meeting its own path closer than this along it is not a conflict
	StopLineClear = 9.5, -- lanes end this far outside the widest crossing road's edge
	PhaseTries = 16, -- start phases tried per tour
	SlowFactor = 0.45, -- the scheduler may slow a lane's middle stretch to this share of cruise
	FastFactor = 1.1, -- ...or speed it up to this share (closing a tour to whole slots)
	-- Look: "just base cars" (user) - every car wears its own original colours, i.e. the stud-
	-- free copy of the pack's MainColors atlas (Shared/TrafficAtlases), untinted. The pack's
	-- other sets are one-colour "mutation" reskins for simulator games and are never used.
	-- A car's plan "set" indexes this list; White = no tint.
	Paints = {
		{ "Original", 255, 255, 255, 1 },
	},
	ModelWeights = {
		Korolla = 3, KIVIK = 3, Tesla = 3, Bettle = 3, Kooper = 3, Boaty = 3, ["BKM M4"] = 3,
		Supwa = 2, Cully = 2, ["GT-S"] = 2, ["SKT R10"] = 2, Kamar = 2, ["R-3"] = 2, ["Horse GT"] = 2, ["Off-Roader"] = 2,
		["917"] = 1, Huraya = 1, Mc740S = 1, ["ARMG GT-L"] = 1, Laventador = 1, Sterlatto = 1, ["Rarri 444"] = 1, ["Rarri S100"] = 1,
		["Gatti Vekron"] = 0.5, ["Gatti Chiroko"] = 0.5,
	},
	RenderRadius = 700,
	MaxRendered = 56,
	-- Player crashes into traffic (client): impulse scale and how long the hit car tumbles.
	CrashImpulse = 0.6,
	TumbleSeconds = 3.5,
	-- Traffic running into the player (TrafficController; user 2026-10-27: "if someone crashes into
	-- you, you dont get knocked back ... even if you get knocked back by the cars coming in other
	-- direction, they fly over you but you dont go back too far. the cops should be like they are
	-- now and not apply to these cars"). A traffic car coming at me faster than I go at it, or
	-- head-on (both at MinSpeed+ toward each other, headings at least HeadOnCos opposed), doesn't
	-- throw my car (AChassis/Arcade.crash "struck" / "headon"). At MinClosing+ studs/s of closing
	-- speed it flies over my car: launched Lead s before the boxes touch, upward fast enough to stay
	-- in the air while it passes PassLength studs (UpMin .. UpMax studs/s), carrying Carry of its
	-- speed, flipping end over end at Spin rad/s, Lift studs up at once; slower it is shoved aside
	-- (AsideShove). Me running into traffic and every cop are unchanged.
	-- (+ Boost studs/s along its own way; user 2026-10-27: "same with head on": more velocity)
	FlyOver = { MinSpeed = 6, HeadOnCos = 0.5, MinClosing = 40, Lead = 0.1, PassLength = 31, UpMin = 60, UpMax = 95, Carry = 1, Boost = 20, Spin = 6, Lift = 1, AsideShove = 14 },
	-- Me running into a traffic car (user 2026-10-27: "make hitting cars from behind fly more",
	-- "more velocity", "same with head on but especially you hitting other cars", then "if you
	-- are going slow it shouldnt [throw] cars that far thats only at fast/max speed it should
	-- scale"): at my top speed it is thrown with its speed + Push x our velocity difference +
	-- Shove away from me, and up at Up + UpPerClosing x the closing speed (at most + UpMax),
	-- tumbling; at SlowSpeed studs/s and under it gets the plain knock (0.55 x the difference, a
	-- 6 shove, up 32 + at most 22); in between ((my speed - SlowSpeed) / (top - SlowSpeed))^Curve
	-- of the way (Curve > 1: the big throws come near top speed). FlyOver.Boost scales the same.
	MyHit = { Push = 1.0, Shove = 12, Up = 36, UpPerClosing = 0.5, UpMax = 30, SlowSpeed = 30, Curve = 1.6 }, -- (was Push 1.4, Shove 20, Up 40, UpPerClosing 1, UpMax 60: ~190 studs of flight at top speed; user: "fix the car hit distance")
	HiddenUntilFar = 260, -- a knocked car reappears once the player is this far from it
	-- Pile-up guard (2026-10-24: a cop stuck or stopped on a lane flipped every passing car of
	-- that lane into a heap of solid wrecks, and the server spun the cop out on every hit, so it
	-- never got away). A cop knocks traffic only at PoliceKnockSpeed+ of its own (slower: the
	-- traffic passes through it, and the server ignores the overlap), at most one car per
	-- PoliceKnockCooldown s; a wreck lying still WreckRestSeconds fades out over
	-- WreckFadeSeconds even on screen, none lasts past WreckMaxSeconds, at most MaxWrecks (the
	-- oldest fades first).
	PoliceKnockSpeed = 20,
	PoliceKnockCooldown = 0.8,
	WreckRestSeconds = 6,
	WreckFadeSeconds = 0.8,
	WreckMaxSeconds = 16,
	MaxWrecks = 6,
	-- Near misses: passing a traffic car with this much side gap, at this speed.
	NearMissMin = 1.5,
	NearMissMax = 5,
	NearMissSpeed = 70,
	NearMissPerCarCooldown = 5,
	NearMissBurst = 4, -- token bucket: burst...
	NearMissRate = 3, -- ...and refill per second
	-- FLIP OVER (2026-10-26, user: "flipping over a car should also be like a near miss to the x
	-- multi"): my car turning over (spin about its pitch / roll axes above FlipOverSpin rad/s, a
	-- flip) with its centre over a car's footprint (+ FlipOverMargin) and FlipOverMinY..MaxY studs
	-- above that car's ground counts as a near miss (same per-car cooldown and token bucket).
	-- Traffic, cops and other players' cars; hovering over them with FLY doesn't spin, so it doesn't.
	FlipOverSpin = 4,
	FlipOverHold = 0.8, -- s it still counts as turning over after that spin was last seen
	FlipOverMinY = 8, -- my car's centre this high: its underside over their roof (they are ~5 tall; 6 counted landing on the next car)
	FlipOverMaxY = 30,
	FlipOverMargin = 1,
	-- the server sees my car a moment after my client had it there, so the other car also counts
	-- where it was this many s back (+ ping, at most FlipOverPingMax): traffic by my car's delay
	-- alone; cops / other players' cars by that plus the delay my client drew them with. Measured in
	-- Studio 2026-10-26 (ping 0): my car on the server 0.141-0.153 s late, a cop on my client
	-- 0.139-0.166 s late
	FlipOverLag = { 0.1, 0.25 },
	FlipOverLagRemote = { 0.2, 0.45 },
	FlipOverPingMax = 0.4,
	FlipOverQuery = 96, -- studs: the traffic looked at while flipping (32 otherwise)
	PlayerHalfWidth = 3.5,
	PlayerHalfLength = 7.3,
}

-- Rewards (server only) ----------------------------------------------------------
ChaseConfig.Rewards = {
	ChasePerSecond = 4, -- x heat, into cash at risk
	-- income cut 2026-10-28 (Difficulty.Normal's note): takedown 60 -> 30; stunts 150 / 120 / 80 ->
	-- 50 / 40 / 25 and air roll 10 -> 3, about a third (user: "make stunts even less than half";
	-- 75 / 60 / 40 and 5 for a few minutes before that)
	-- 0 since 2026-10-29 (user: "Lets make it so takedowns dont give money"; 30 after the income cut, 60
	-- before): a takedown counts for quests (ChaseService:takedown), no cash and no popup (user: "stop
	-- putting any text for takedowns")
	Takedown = 0,
	-- The map's stunt gates carry their own Reward attribute (loops 150, wall rides 70-120, jumps 100,
	-- roof gap 80), which StuntService used instead of Stunts below, so the income cut never reached
	-- them; since 2026-10-29 a gate's Reward is x GateScale (a third, like Stunts: loops 50, wall rides
	-- 23-40, jumps 33, roof gap 27).
	GateScale = 1 / 3,
	-- Gate stunts (the Stunt name without its trailing digits) that pay nothing and show no popup
	-- (2026-10-29, user: "no text for bridge jump and no cash reward for it either"): the canyon jump
	-- beside the drawbridge (CanyonJump / CanyonJump2) and the old bridge-gap gates (BridgeJump, in
	-- ServerStorage since the bridge was decked on 2026-10-27).
	NoPayStunts = { CanyonJump = true, BridgeJump = true },
	FreeRoamRate = 1, -- no chase: tricks pay their base amount straight to cash
	Stunts = {
		Loop = 50,
		WallRide = 40,
		HalfPipe = 25,
	},
	-- Airtime cash multiplier (replaces the BIG AIR payout; user: "instead of big air and $ value
	-- add a x$ multi when player is in air"): player attribute AirMulti while airborne =
	-- 1 + (Max - 1) x (1 - e^(-(t - Delay) / Tau)) x repeat factor, in Step steps; t = unpowered
	-- airtime (powered FLY, and everything after it in the same jump, counts x FlyGain: flying
	-- builds it too, slower, bounded by the FLY meter; user: "when player flies in air ... their
	-- multiplier count up"). It
	-- multiplies the driving income earned in the air (x StuntMult in a chase on top). Jumps of
	-- MinAir+ within Repeat seconds of each other start at RepeatFactor^n of the climb (floor
	-- MinFactor). 2026-10-23 (user: "make the x multiplier on flying start earlier too"): Delay 0.3
	-- -> 0, Tau 2.5 -> 2, FlyGain 0.35 -> 0.6: x1.1 shows ~0.1 s into a jump (was 0.43 s) and
	-- ~0.2 s into a FLY take-off (was ~1.2 s); a 1 s jump reaches x1.7 (was x1.4), a 4 s flight
	-- x2.4 (was x1.8); cap x3. Hops under MinAir add < ~8 % of driving income; flights keep the
	-- repeat decay.
	-- TurnOver (2026-10-26, with the FLIP): rad/s of spin about the car's pitch / roll axes above which
	-- air time doesn't grow AirMulti (a flip, a crash tumble). Air tilt turns at most ~2.6 rad/s.
	AirMulti = { Delay = 0, Max = 3, Tau = 2, Step = 0.1, FlyGain = 0.6, MinAir = 1, Repeat = 30, RepeatFactor = 0.75, MinFactor = 0.25, TurnOver = 4 },
	-- Near-miss multiplier (2026-10-23, user: "make near misses a x multiplier"; replaces the flat
	-- $15 near-miss payout): every near miss (TrafficService rule, ChaseConfig.Traffic.NearMiss*)
	-- lifts player attribute NearMulti by Gain x the headroom to Max (x1.6, x1.84, x1.94 ... -> x2),
	-- it holds Hold s after the last one, then falls Fall per second back to x1. A near miss also
	-- takes DriveIncome.TrickRelief off the fatigue (as before). Driving income is multiplied by
	-- IncomeMulti = min(AirMulti x NearMulti, IncomeCap) (x StuntMult into a chase pot on top).
	-- Model (ProgressConfig header): a casual's ~3.5 near misses/min average x1.23; the ring
	-- inner-lane farm (20/min) sits at the x2 cap = ~$329/min (was ~$437 with the $15 payouts).
	NearMulti = { Max = 2, Gain = 0.6, Hold = 6, Fall = 0.3, Step = 0.1 },
	IncomeCap = 3,
	AirRoll = { Cash = 3, MaxPerJump = 3, MinGap = 0.8 },
	-- Gate stunts repeated within Repeat seconds pay RepeatFactor^n (floor MinFactor).
	StuntRepeat = 60,
	StuntRepeatFactor = 0.5,
	StuntMinFactor = 0.125,
	StuntCooldown = 6, -- same stunt can't pay twice within this
	-- Ceiling on stunt cash: a bucket of CashBucket refilled at CashRefill/s (cut with the stunts,
	-- 2026-10-28, Difficulty.Normal's note: 900 / 12 -> 300 / 4, so trick farming keeps the new pace).
	CashBucket = 300,
	CashRefill = 4,
}

-- Stunt aliases: map gate `Stunt` names onto the reward table.
ChaseConfig.StuntAliases = {
	loop = "Loop",
	["360"] = "Loop",
	loop360 = "Loop",
	wallride = "WallRide",
	tunnel = "WallRide",
	walltunnel = "WallRide",
	halfpipe = "HalfPipe",
	pipe = "HalfPipe",
}

function ChaseConfig.stuntName(raw: string?): string?
	if type(raw) ~= "string" then
		return nil
	end
	if ChaseConfig.Rewards.Stunts[raw] then
		return raw
	end
	local key = string.lower((string.gsub(string.gsub(raw, "%d+$", ""), "[%s_%-]", "")))
	for name in ChaseConfig.Rewards.Stunts do
		if string.lower(name) == key then
			return name
		end
	end
	return ChaseConfig.StuntAliases[key]
end

return ChaseConfig
