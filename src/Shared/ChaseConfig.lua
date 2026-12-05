--!strict
-- ChaseConfig: every number of the police chase, traffic, stunts and rewards, in one
-- place so the server, the clients and the chase simulation (tests/chase_sim.lua) agree.
-- Times are seconds, distances studs, speeds studs/s, cash whole dollars.

local Config = require(script.Parent:WaitForChild("Config"))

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
-- Unlock = how the mode unlocks (2026-10-30; MinKW, the car's power as equipped, until then): owning
-- one of Unlock.Engines, every upgrade bought but Unlock.Short levels, or (2026-10-31) every upgrade
-- track bought to level Unlock.AllTracks plus either an owned engine other than the stock one or one
-- track a level above that. Locked: ChaseService refuses the pick, the picker darkens the card with a padlock and
-- UPGRADE CAR (2026-10-28).
-- ChaseConfig.locked(d, levels, owned) is the one test both use.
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
-- Oncoming.Teleport (2026-10-30, HARD too; user: "sometimes the police occasionally drives in other
-- direction so you have to avoid it which you do but sometimes make it teleport rather than drive
-- based. Since sometimes people run outside of roads too typically they do actually and obviously
-- make this scale up with difficulty. 4 and 5 stars are already really hard so dont make that much
-- harder"): Share of them are teleported straight into your path instead (no road needed: off the
-- road, where the road kind finds no spot, every one is), the distance you cover in Seconds within
-- Ahead studs, already driving at you at Speed x their top speed (~2 s to swerve).
-- Ramp (2026-10-29, user: "make it so as time goes on difficulty increases for all difficulties - but
-- obviously a lot more so for 5 star, more so for 4 , more for 3 and somewhat for 2"): on top of the
-- escalation levels, r = min(Max, PerMinute x minutes of chase) grows from the start: the cops' top
-- speed and acceleration x (1 + r), the officer's run x (1 + r), the pull-over hold x (1 - r / 2)
-- (ChaseService:ramp; PoliceService, ArrestService). NORMAL +2.5 %/min to +15 %, HARD +5 % to +30 %,
-- EXTREME +8 % to +45 %, INSANE +12 % to +60 % (at 5 min: INSANE's level-5 cops 178 -> 285 studs/s).
-- PullOver.AbortSpeed (optional): this difficulty's Chase.AbortSpeed. PullOver.OfficerSpeed: the officer's one set run speed
-- (2026-11-04, user: "for police it needs to have a set speed it can run at -> running animation too").
-- Recycle / SearchSpeed (2026-10-28, user: "when you run away and they already spawned, they take a
-- long time to get to you, it shouldnt be like that"; PoliceService): a pursuing cop that has been
-- Recycle.Far+ studs from you for Recycle.After s is replaced by a fresh one near you (Ahead: spawned in
-- front of you while you move); a cop that reaches where you were last seen heads for you at
-- SearchSpeed x its top speed instead of crawling at patrol speed (46). nil = the old behaviour.
-- Recycle.Land (2026-10-30, user: "if the player goes too far from the police then the police
-- teleport a little closer rather than having to catch up by driving all the way", "normal is easy
-- but at least make it so the police chase the player more"): instead of being replaced, the cop
-- TELEPORTS to Land[1]..Land[2] studs from you where you can't see it appear (behind or beside you;
-- with Ahead also round a corner in front of you), on a road at your level or, off-road, on open
-- ground, already driving at about your speed; one per Every s per chase (PoliceService landPoint /
-- warp). No spot for it: replaced as before. Far / After came in closer with it (they were NORMAL 650
-- / 5, HARD 650 / 4, EXTREME 550 / 2.5, INSANE 500 / 2, the first chase 700 / 6).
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
		-- x2 with driving (2026-10-29, user: "lets actually just 2x regular cash not 3x. and adjust rest
		-- of police amounts proportional"): PerSecond 4 -> 8; every mode's pot the same (HARD's note).
		-- The fines are the user's own: 250 / 1,000 / 2,000 / 4,000 (x2 for ~2 h, then user: "you seemed to
		-- double the bounty, i never said anything about changing bounty amounts"), then halved on 2026-11-01
		-- (user: "cut all police fines in half"): 125 / 500 / 1,000 / 2,000.
		-- (Earn.Range 200 -> 1300 on all four, 2026-11-05: the pot pays while any cop is after you, user: "if you run from the cops for too long they
		-- stop chasing you and you dont get rewards"; kept when the cops went back to 11-05's on 11-06)
		-- Money, 2026-11-06 (user: "normal should be like 1k a minute, hard 2.25k a minute extreme 5k a minute, insane 10k a minute", "the amount
		-- it scales right now is the reason not mainly the $/s but that counts too"; NORMAL made ~$4k a minute, HARD ~$5.8k in the first): the pot
		-- grows +2.5 % a minute to +50 % at 20 minutes (was +25 % a minute to x2.25 at 5), StuntMult 1 on every mode (driving income and tricks
		-- were x1.5 / 2 / 2.5 / 3 into the pot) and driving income cut (DriveIncome, Rewards). A strong player (full car, multipliers at the
		-- cap, every trick the bucket allows) about 1.2k / 2.5k / 5.3k / 10.3k a minute at the start, 1.3k / 3.3k / 7.3k / 14.7k at 20 minutes;
		-- a stock-ish car about 0.8k / 2.1k / 4.9k / 9.9k. A cash pass multiplies it.
		-- (2026-11-06, later: every pot's PerSecond halved, user: "make hard + all of the $/s in half": NORMAL 8 -> 4, HARD 30 -> 15, EXTREME 75 ->
		-- 37.5, INSANE 158 -> 79; the per-minute figures above were before that)
		Earn = { PerSecond = 4 * Config.MoneyScale, Growth = 0.025, GrowthCap = 1200, MinSpeed = 20, Range = 1300 },
		StuntMult = 1, -- tricks and driving income (incl. its air / near-miss multiplier) x this during the chase (1.5 until 2026-11-06)
		Fine = 125, -- (250 until 2026-11-01, halved; 400 until 2026-10-29, user: "normal make bail 250, hard 1000, and same for others")
		-- Escalation (2026-11-06, user: "at 30s a little harder, 30s afer that a little harder -> 1 min after a little harder then 1 min every min
		-- gets harder by more police, better targeting/coming in other direction at car, and also faster timing", "faster timing in terms of
		-- arrest bar", "but base times seem good for now"): the levels at 0:30, 1:00, 2:00 and 3:00 on every mode (2 / 5 / 9 / 14 minutes here for
		-- a few hours that day, 0:45 / 1:30 / 2:30 / 3:40 before), then every minute Overtime (one more cop, every second minute one more coming
		-- at you) and all along the time Ramp (faster cops, a quicker caught bar: Hold, RunTime, DoorWait; ChaseService / ArrestService).
		-- NORMAL's cops also aim better level by level (Sharpen) and come at you head-on from level 3 (Oncoming)
		Levels = { 0, 30, 60, 120, 180 },
		Overtime = { Every = 60, Units = 1, MaxUnits = 2, OncomingEvery = 2, MaxOncoming = 0 },
		-- A stock car's steps (2026-11-06, user: "on normal right now the scaling + timing should be the way it is for maxed cars only, for default cars,
		-- make it so at 3 minutes the chase gets harder -> at 4 minuts for default cars the bar fills up faster and the pull is closer to instant",
		-- "with the current layout being for maxed cars -> obviously incrementally adjust based on the 3 upgrade metrics"): everything above is a maxed
		-- car's chase; a stock car also gets each step at At s of chase, a car part upgraded at At / its weakness (the share of the 15 upgrade levels
		-- not bought: ChaseConfig.carWeakness; half of them bought = twice the time), a maxed car never. Units / Oncoming = more cops, Sharpen = more
		-- aim (Sharpen above), Hold / RunTime / DoorWait = x the caught bar's three times (ChaseService:pullTimes). The every-minute escalation
		-- (Overtime, Ramp) runs on top for every car. NORMAL: at 3:00 one more cop, one more coming at you, a HARD cop's aim, and the bar fills in 0.6
		-- of the time with the officer's wait at your door halved (a stock car's whole bar 4.4 -> 2.3 s at 3:00); at 4:00 the fill x0.85 again and the
		-- wait halved again (1.5 s at 4:00, the wait 0.7 s). Before 3:00 a stock car's chase is a maxed car's. (Later that day, user: "at 3-4 minutes
		-- on normal make it a little faster for default cars to get snantched -> like make the bar fill up much faster and end too -> just default cars
		-- though overall this was a little slow still for normal mode 3-4muinutes so normal and hard still need to match more of what i said"; for a
		-- few hours the bar changed only at 4:00, x0.75 / 0.75 / 0.45: 4.4 s until then, 2.4 s after)
		StockSteps = {
			{ At = 180, Units = 1, Oncoming = 1, Sharpen = 0.2, Hold = 0.6, RunTime = 0.6, DoorWait = 0.5 },
			{ At = 240, Hold = 0.85, RunTime = 0.85, DoorWait = 0.5 },
		},
		-- easier, 2026-10-29 (user: "the normal mode is too hard for player on ground and driving",
		-- "cops in normal mode chase too well"): fewer and slower cops that catch up less (the stock
		-- Roadster's 120 studs/s outruns them on a straight even with CatchUpBoost: 106 x 1.05 = 111),
		-- crash into traffic more, ram less, re-aim more slowly (ThinkInterval / LeadScale / BlockScale),
		-- no recycling near you, a smaller time ramp, roadblocks only from level 4, a slower pull-over and
		-- an officer you can outrun on foot. Was: Units 3 / 3 / 4 / 5 / 5, SpawnInterval 2.2, TopSpeed
		-- 98 .. 114, Accel 32 .. 40, TrafficAwareness 0.35 .. 0.6, RadioPing 22 / 18 / 15, DirectRange
		-- 240, RamRange 34, CatchUpBoost 1.15, Recycle 800 / 6, Ramp 0.025 / 0.15, Roadblocks from level 3
		-- (30 / 26 / 22), PullOver 12 / 1.5 / 22 / 20 / 40, 2 within 28 under 24, drain 2.
		-- (2026-11-06, user: "on normal i had so many cops after 2 minutes it was like 10": Units 2 / 3 / 3 / 4 / 4 -> 2 / 2 / 3 / 3 / 3, oncoming
		-- from level 4 not 3, Overtime at most 2 more and no extra oncoming, roadblocks from level 5; and a cop catching you up no longer counts as
		-- your ram, which had pushed the chase clock minutes ahead: PoliceService)
		Units = { 2, 2, 3, 3, 3 },
		-- one cop for the first 1:30 of every NORMAL chase, whatever the car (2026-11-06, user: "for normal make it so first minute thirty thers 1 cop"):
		-- Units (and the overtime / stock extras) at most Units until Until s of chase; patrols near the start only join while the pack has room
		-- (PoliceService). There are no oncoming cops on NORMAL that early
		EarlyUnits = { Until = 90, Units = 1 },
		-- (2026-11-06, escalation note: none before; HARD's kind, one at a time from level 4, every 18 s)
		Oncoming = { Count = { 0, 0, 0, 1, 1 }, Every = 18, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70, Teleport = { Share = 0.5, Seconds = 3.4, Ahead = { 380, 580 }, Speed = 0.5 } },
		-- the lazy aim below (ThinkInterval, LeadScale, BlockScale) this far toward a HARD cop's by level (PoliceService sharpen; escalation note)
		Sharpen = { 0, 0.2, 0.4, 0.6, 0.8 },
		SpawnInterval = 2.8,
		TopSpeed = { 90, 94, 98, 102, 106 },
		Accel = { 28, 30, 32, 34, 36 },
		TrafficAwareness = { 0.25, 0.3, 0.38, 0.43, 0.48 },
		-- ... but they keep chasing you (2026-10-29, user, after trying that: "for normal it has to be maybe
		-- stil this easy but at least make it so the cops chase you"): the radio finds you from level 1
		-- (was 0 / 0 / 30 / 25 / 20), a cop that lost you heads for you at SearchSpeed x its top speed
		-- instead of crawling at patrol speed, catch-up 1.05 -> 1.12 when far (106 x 1.12 = 119, still
		-- under a stock car's 120), DirectRange 200 -> 260, and gentle Recycle (below). Arrests as easy.
		RadioPing = { 18, 16, 14, 12, 10 },
		DirectRange = 260,
		RamRange = 24,
		CatchUpBoost = 1.12,
		SearchSpeed = 0.8,
		ThinkInterval = 0.15, -- a cop re-aims only this often (slower reactions; PoliceService)
		LeadScale = 0.85, -- x the lead they aim ahead of you
		BlockScale = 0.6, -- the cutting in ahead / flanking
		-- NORMAL cops never fly after a flying target (2026-10-29, user: "make cops in normal mode not fly"):
		-- they follow on the road below (PoliceService). A target sitting on a roof is flown to after
		-- PoliceFlightConfig's Grace (NORMAL waits longer than HARD; user, later that evening: "for both if
		-- someone sits on top of a building, the police will fly to it after some time").
		Fly = false,
		FlySpeed = 0.9, -- x their top speed in the air (unused while Fly is off)
		-- stopped (StopSpeed), flipped, or boxed in (BoxCops+ cops within BoxRadius while under
		-- BoxSpeed) with a cop within CopRadius for Hold s -> an officer comes to your door
		-- (drive off faster than Chase.AbortSpeed before they get there to escape)
		-- (OfficerSpeed 15: a running player, 16 studs/s, stays ahead of him; FootRange 24: a cop must be
		-- that close before an officer comes for someone on foot)
		-- DoorWait (2026-11-06, user: "it just came up and the bar filled it should almost fill the bar but not. fully do it have a delay before it
		-- fully fills up thats bigger in easier modes and shorter like it is now in hardest mode"): at your door the bar stops near full and the
		-- officer waits this many seconds before he opens it, the bar creeping to full; drive or run off in that time and he gives up (ArrestService).
		-- First chase 3.5, NORMAL 3, HARD 1.5, EXTREME 0.75, INSANE 0 (as before)
		-- RunTime + a shorter Hold (2026-11-06, user: "make the bar fill up faster -> consistent among all levels and scales up slightly more ... the
		-- end is good the bar fill on normal is not"): the officer gets out RunTime x OfficerSpeed studs from you on his cop's side (at most at
		-- its door), not at the nearest cop's door up to 80 studs away, so his run takes about RunTime s every time. The fill from a cop at you
		-- to the bar near full: first chase 1.3 + 0.6, NORMAL 1.1 + 0.5, HARD 1.0 + 0.45 (a weak car 0.8 + 0.45), EXTREME / INSANE 0.9 + 0.4
		-- (Hold was 2.3 / 2.0 / 1.1 / 0.9, Weak 0.3, and the run up to 5 s on NORMAL). The wait at the door after it unchanged
		PullOver = { StopSpeed = 10, Hold = 1.1, CopRadius = 20, OfficerSpeed = 15, FootRange = 24, BoxCops = 2, BoxRadius = 24, BoxSpeed = 20, Decay = 2.5, DoorWait = 3, RunTime = 0.5 },
		Roadblocks = { FromLevel = 5, Interval = { 0, 0, 0, 0, 40 } }, -- (from level 4, 30 / 26 until 2026-11-06: the Units note)
		Ease = { From = 0.1, Full = 0.45, Max = 0.08 }, -- a little, early (first upgrades)
		-- a left-behind cop teleports closer, behind or beside you only (no Ahead), so they keep up with you
		-- (2026-10-30, Recycle.Land at the top: "normal is easy but at least make it so the police chase the
		-- player more"); was replaced near you from 650 studs after 5 s (off for an hour 2026-10-29, 800 / 6
		-- before)
		-- Ahead (2026-11-06, user: "normal mode tested only - so far 1 minute in and i dont see a police car - only when i stood still i saw one"):
		-- NORMAL's cops are slower than your car and landed only behind or beside you, so you never saw one while driving; now, as on HARD,
		-- one can also land round a corner in front of you (from a standstill, never head-on), and new ones spawn ahead of a moving car
		-- On your tail (2026-11-06, user: "just driving straight for a mnute dont see cops it should be on my tail even if its not going to catch
		-- me and be easier i should still see it somehow if its too far cops should teleport to be within distance"): a cop over Far 200 behind
		-- for 1.5 s lands 80 .. 140 from you (was 420 / 3 / 230 .. 330 / 2.5: they sat at 300-460, off a phone's minimap, 380). Still slower
		-- than your car, so it falls back and lands again: always one close behind, on the minimap, its siren heard
		Recycle = { Far = 200, After = 1.5, Ahead = true, Land = { 80, 140 }, Every = 1.5 },
		Ramp = { PerMinute = 0.02, Max = 0.2 }, -- (escalation note: +2 % a minute to +20 % at 10 minutes; 0.005 / 0.08 for a few hours on 2026-11-06, 0.015 / 0.08 before)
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
		-- Then (2026-10-29, user: "make hard 2x medium. 4 star 2x hard, and 5 star 2x 4 star"): each mode
		-- pays twice the one below, from NORMAL's 4: HARD 6 -> 8, EXTREME 12 -> 16, INSANE 25 -> 32. Then x2
		-- with driving's x2 (NORMAL's note): pots 8 / 16 / 32 / 64; the fines stay (NORMAL's note).
		Earn = { PerSecond = 15 * Config.MoneyScale, Growth = 0.025, GrowthCap = 1200, MinSpeed = 20, Range = 1300 }, -- (16, +35 %/min to 5 min until 2026-11-06: NORMAL's note)
		StuntMult = 1, -- (2 until 2026-11-06)
		Fine = 1000, -- (2026-11-06, user: "make hard fine 1k"; 500 since 11-01, 1,000 before, 1,200 until 10-29)
		Levels = { 0, 30, 60, 120, 180 }, -- (NORMAL's escalation note; 0 / 35 / 75 / 125 / 185 until 2026-11-06)
		Overtime = { Every = 60, Units = 1, MaxUnits = 4, OncomingEvery = 2, MaxOncoming = 2 },
		-- A stock car's steps (NORMAL's StockSteps note; user: "hard mode 1 minute good for all cars -> maxed car should scale like it does now with all
		-- cars -> default car at 1m + hard mode should have more cars coming from other direction", "3m+ hard mode default car the cops should start
		-- flying and the bar fill + end delay should be a little faster than it is now. So faster then normal 3m+ default car ofc"): the first minute as
		-- it is for every car; at 1:00 one more coming at you, and they come 0.7 of the time apart (14 s -> 9.8 s); at 3:00 the cops fly after a flying
		-- car (Fly, as on 4 and 5 stars; PoliceService fliesAfter) and the bar's hold, run and wait take 0.65, 0.55 and 0.4 of their time (a stock
		-- car's whole bar 2.5 -> 1.3 s at 3:00), each quicker than NORMAL's stock car's at any time (its 1.5 s at 4:00). (0.85 / 0.85 / 0.8, 2.1 s, for a
		-- few hours that day, until NORMAL's stock car got its quicker bar: NORMAL's note)
		StockSteps = {
			{ At = 60, Oncoming = 1, OncomingEvery = 0.7 },
			{ At = 180, Fly = true, Hold = 0.65, RunTime = 0.55, DoorWait = 0.4 },
		},
		-- NoPass (2026-11-06, user: "for those cars if car has less than 3 upgreads on each selection unlocked, then theres a 25% chance the cop cars that
		-- come from different directions and hit your car you dont hit and go through -> boosting ignores this boosting while hitting a cop will allow
		-- you to go through"): from From s of chase, with any upgrade track under BelowLevel, Share of the oncoming cops are NoPass (model attribute):
		-- one stops your car (as a cop in front blocking you does) at any speed, not only under Police.BlockBelow; with BOOST on you go through it like
		-- any other (PoliceController blockAhead, PoliceService ramCop). Once past you it is an ordinary cop again
		NoPass = { From = 60, Share = 0.25, BelowLevel = 3 },
		-- a little easier, 2026-10-29 (user: "make normal easier like you are now, and hard a little
		-- easier"): about a step back toward the 2026-10-28 morning HARD. Was: Units 6 / 7 / 8 / 10 / 11,
		-- SpawnInterval 1.0, TopSpeed 122 .. 138, Accel 44 .. 52, RadioPing 14 .. 7, CatchUpBoost 1.45,
		-- Recycle 550 / 3, SearchSpeed 0.85, PullOver Hold 0.9 / officer 30, the weak-car arrest's Hold 0.15
		-- / officer 70 / StopSpeed 30 / drive-off 60 / Reach 1.2, Ramp 0.05 / 0.3.
		Units = { 5, 6, 7, 8, 9 },
		SpawnInterval = 1.2,
		TopSpeed = { 118, 122, 126, 130, 134 },
		Accel = { 42, 44, 46, 48, 50 },
		TrafficAwareness = { 0.6, 0.65, 0.7, 0.8, 0.85 },
		RadioPing = { 16, 14, 12, 10, 8 },
		DirectRange = 320,
		RamRange = 45,
		CatchUpBoost = 1.35, -- 1.45 until 2026-10-29, 1.3 until 2026-10-28 (2026-10-21: 1.25 -> 1.3; 1.4 + Decay 0.8 then caught the test bot in ~15 s)
		Recycle = { Far = 400, After = 2.5, Ahead = true, Land = { 210, 310 }, Every = 2 }, -- teleported closer (2026-10-30; replaced from 650 after 4 s before)
		SearchSpeed = 0.8,
		-- oncoming cops from level 2 (2026-10-30, the Teleport note at the top: "scale up with difficulty";
		-- HARD had none): one at a time every 14 s, fewer than EXTREME's, half of them teleported
		Oncoming = { Count = { 0, 1, 1, 1, 1 }, Every = 14, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70, Teleport = { Share = 0.5, Seconds = 3.4, Ahead = { 380, 580 }, Speed = 0.55 } },
		-- HARD cops don't fly after a flying target either (2026-10-29, user: "make hard police not fly
		-- either"): they follow on the road below; a target sitting on a roof is still flown to, after
		-- PoliceFlightConfig's Grace (longer on NORMAL: "for both if someone sits on top of a building,
		-- the police will fly to it after some time, that time being a longer wait for normal than hard").
		-- EXTREME / INSANE fly as before.
		Fly = false,
		FlySpeed = 1.1, -- (unused while Fly is off)
		-- user: "the hard poliece ... needs to be a little bit harder in terms of timing to get
		-- caught and it needs to be more accurate too": shorter hold, faster officer, a more
		-- forgiving "stopped" speed (drive-off still escapes: Chase.AbortSpeed)
		PullOver = { StopSpeed = 18, Hold = 1.0, CopRadius = 28, OfficerSpeed = 26, FootRange = 50, BoxCops = 2, BoxRadius = 34, BoxSpeed = 32, Decay = 1.4, DoorWait = 1.5, RunTime = 0.45 }, -- (Hold 1.1 until 2026-11-06: NORMAL's RunTime note)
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
		-- (2026-11-04: no OfficerSpeed 55 and Reach 2 any more: the officer has one set run speed, HARD's 26)
		Weak = { Share = 0.45, StartGrace = 3, PullOver = { Hold = 0.8, StopSpeed = 26, CopRadius = 34, BoxRadius = 38, BoxSpeed = 44, Decay = 0.6, AbortSpeed = 45 } }, -- (Hold 0.3 until 2026-11-06: a stock car on HARD filled faster than INSANE)
		Ramp = { PerMinute = 0.03, Max = 0.3 }, -- (NORMAL's escalation note; 0.04 / 0.24 until 2026-11-06)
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
		-- unlocked by owning the Hyper or the Aurora engine (2026-10-30, user: "If you have hyper engine 4
		-- stars is auto unlocked, same with aurora"), or (2026-10-31, AllTracks) with JETS, Speed and
		-- Handling all bought to level 4 plus an owned engine other than stock or one of them maxed (user:
		-- "4 stars should keep the engine rule, but also add if player has any engine other than stock and
		-- all 3 80k upgrades purchased then they get the 4 star. If player has stock engine but 2 80k
		-- upgrades and 1 maxed section, then 4 star is also unlocked", "80k upgrades as in 1 before final
		-- upgrade"); that also covers INSANE's 14 of 15. Was locked under 800 kW of the car as equipped
		-- (about Speed 3 + Race) until 2026-10-30. 2026-11-03, user: "not sure if its 4 upgrades for the 4 star, make
		-- it 3 upgrades": AllTracks 4 -> 3 ($85,500 for those levels), the rest of the rule as it was.
		Unlock = { Engines = { "Hyper", "Aurora" }, AllTracks = 3 },
		-- 1.5 x HARD (2026-11-03, user: "make it so 4 star is 1.5x Hard, and 5 star is 2x 4 star"; x2 HARD from 10-29; 30 after the cut, 50 again, 12, 16, then 32)
		Earn = { PerSecond = 37.5 * Config.MoneyScale, Growth = 0.025, GrowthCap = 1200, MinSpeed = 20, Range = 1300 }, -- (24, +50 %/min to 5 min until 2026-11-06)
		StuntMult = 1, -- (2.5 until 2026-11-06)
		Fine = 2500, -- (2026-11-06, user: "extreme fine 2.5k"; 1,000 since 11-01, 2,000 before, 2,500 until 10-29)
		Levels = { 0, 30, 60, 120, 180 }, -- (NORMAL's escalation note; 0 / 30 / 65 / 110 / 160 until 2026-11-06)
		Overtime = { Every = 60, Units = 1, MaxUnits = 4, OncomingEvery = 2, MaxOncoming = 2 },
		Units = { 7, 8, 10, 11, 12 },
		SpawnInterval = 1.0,
		TopSpeed = { 138, 144, 150, 155, 160 },
		Accel = { 50, 52, 54, 56, 58 },
		TrafficAwareness = { 0.75, 0.8, 0.85, 0.9, 0.92 },
		RadioPing = { 15, 12, 10, 9, 8 },
		DirectRange = 360,
		RamRange = 50,
		CatchUpBoost = 1.5, -- 1.35 until HARD's 1.45 (2026-10-28)
		Recycle = { Far = 500, After = 2.5, Ahead = true, Land = { 260, 380 }, Every = 2 }, -- teleported closer (2026-10-30; replaced from 550 before: about as hard)
		SearchSpeed = 0.9,
		Ramp = { PerMinute = 0.045, Max = 0.45 }, -- (NORMAL's escalation note; 0.08 / min until 2026-11-06)
		Fly = true,
		FlySpeed = 1.15,
		-- 2026-11-04 (user: "make it so on extreme the cars can fill up bar better and in air too. also make it so cop cars in air can hit you
		-- down . for the 5 star, make it so it has these mechanics"): the bar fills under 30 studs/s instead of 18, two cops within 40 under
		-- 70 box you in (was three within 34 under 32), it drains slower; AirFill: in the air a cop within CopRadius at your level fills it at
		-- any speed, and no officer comes until you are on the ground (Chase.ArrestAirGap: only the cars fly). AirHit: a flying cop that touches
		-- your car in the air knocks it down (Police.AirHit).
		PullOver = { StopSpeed = 30, Hold = 0.9, CopRadius = 36, OfficerSpeed = 30, FootRange = 50, BoxCops = 2, BoxRadius = 40, BoxSpeed = 70, Decay = 0.9, AirFill = true, DoorWait = 0.75, RunTime = 0.4 },
		AirHit = true,
		-- (2026-11-06, user: "make it so last 2 hardest police you cant hit and go through police"): a cop chasing you in front blocks your car
		-- at any speed, no crash-through from Police.BlockBelow and no full-speed BOOST ram through it (PoliceController, PoliceService ramCop)
		NoRamThrough = true,
		-- AirPass (2026-11-06, user: "extreme is good the way it is, make it though if your car is maxed then when flying up you can have ability like %50,
		-- and at 3 of all upgrades it starts at %5 chance when flying up to hit and go through the police car on top of you. Dont adjust extreme at all
		-- though"): a flying cop that would knock your car down in the air (AirHit) is flung instead, your car flying on through it, with this chance:
		-- Low with every upgrade track at FromLevel, up to High with all of them maxed, by the levels bought in between (ChaseConfig.airPass); none with
		-- any track under FromLevel. One roll per cop every Police.AirHit.Every s (ChaseConfig.passRoll), the same on the server and your client
		-- (PoliceController airHit, PoliceService airPassCop). Nothing else on EXTREME changed; INSANE has none (user: "dont adjust yet")
		AirPass = { FromLevel = 3, Low = 0.05, High = 0.5 },
		Precise = { ApproachMargin = 20, ApproachRange = 80, PitOffset = 3.5, BlockAhead = 1.9, Overshoot = 60, Flank = 165, CutIn = 115 },
		Roadblocks = { FromLevel = 1, Interval = { 26, 22, 18, 16, 14 } },
		-- (Teleport since 2026-10-30: same count and pace, 40 % of them teleported; "4 and 5 stars are
		-- already really hard so dont make that much harder")
		Oncoming = { Count = { 1, 1, 1, 2, 2 }, Every = 9, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70, Teleport = { Share = 0.4, Seconds = 3.4, Ahead = { 400, 600 }, Speed = 0.55 } },
		Ease = { From = 0.55, Full = 0.95, Max = 0.12 },
	},
	Insane = {
		Stars = 5,
		Word = "INSANE",
		Color = { 190, 70, 255 }, -- purple
		-- unlocked with every upgrade bought but at most one level (14 of the 15 JETS / Speed / Handling levels;
		-- Unlock; 2026-10-30, user: "lets say you are 1 off all ... then all 5 stars are unlocked"); was locked
		-- under 1,000 kW of the car as equipped (about Speed 4 + Hyper)
		Unlock = { Short = 1 },
		-- 2 x EXTREME (2026-11-03: EXTREME's note; 60 after the cut, 100 again, 25, 32, then 64 since 10-29)
		Earn = { PerSecond = 79 * Config.MoneyScale, Growth = 0.025, GrowthCap = 1200, MinSpeed = 20, Range = 1300 }, -- (48, +60 %/min to 5 min until 2026-11-06)
		StuntMult = 1, -- (3 until 2026-11-06)
		Fine = 10000, -- (2026-11-06, user: "insane fine 10k"; 2,000 since 11-01, 4,000 before, 5,000 until 10-29)
		Levels = { 0, 30, 60, 120, 180 }, -- (NORMAL's escalation note; 0 / 25 / 55 / 95 / 140 until 2026-11-06)
		Overtime = { Every = 60, Units = 1, MaxUnits = 4, OncomingEvery = 2, MaxOncoming = 2 },
		Units = { 8, 10, 12, 14, 16 },
		SpawnInterval = 0.8,
		TopSpeed = { 158, 164, 169, 174, 178 },
		Accel = { 58, 60, 62, 64, 66 },
		TrafficAwareness = { 0.85, 0.9, 0.94, 0.97, 1 },
		RadioPing = { 12, 10, 8, 7, 6 },
		DirectRange = 400,
		RamRange = 55,
		CatchUpBoost = 1.55, -- 1.4 until HARD's 1.45 (2026-10-28)
		Recycle = { Far = 480, After = 2, Ahead = true, Land = { 250, 360 }, Every = 1.5 }, -- teleported closer (2026-10-30; replaced from 500 before)
		SearchSpeed = 0.95,
		Ramp = { PerMinute = 0.06, Max = 0.6 }, -- (NORMAL's escalation note; 0.12 / min until 2026-11-06)
		Fly = true,
		FlySpeed = 1.2,
		-- (the same as EXTREME's: its note)
		PullOver = { StopSpeed = 30, Hold = 0.9, CopRadius = 36, OfficerSpeed = 30, FootRange = 50, BoxCops = 2, BoxRadius = 40, BoxSpeed = 70, Decay = 0.9, AirFill = true, DoorWait = 0, RunTime = 0.4 },
		AirHit = true,
		-- (2026-11-06, user: "make it so last 2 hardest police you cant hit and go through police"): a cop chasing you in front blocks your car
		-- at any speed, no crash-through from Police.BlockBelow and no full-speed BOOST ram through it (PoliceController, PoliceService ramCop)
		NoRamThrough = true,
		Precise = { ApproachMargin = 24, ApproachRange = 90, PitOffset = 3.5, BlockAhead = 2.2, Overshoot = 65, Flank = 180, CutIn = 130 },
		Roadblocks = { FromLevel = 1, Interval = { 20, 17, 14, 12, 10 } },
		-- (Teleport since 2026-10-30: same count and pace, half of them teleported)
		Oncoming = { Count = { 2, 2, 3, 3, 4 }, Every = 5, Ahead = { 650, 850 }, MinSpeed = 60, Commit = 70, Teleport = { Share = 0.5, Seconds = 3.4, Ahead = { 400, 600 }, Speed = 0.6 } },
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
	-- (AbortSpeed defaults to the Chase table's)
	local defaults = { AbortSpeed = ChaseConfig.Chase.AbortSpeed }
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

-- The car's upgrades for the stock-car rules (2026-11-06: Difficulty.StockSteps, NoPass, AirPass): the three upgrade tracks bought (Boost,
-- Speed, Handling: Config.UpgradePrices; profile.levels, never what is equipped) -> their levels summed, the most there are (15), the lowest one.
function ChaseConfig.carLevels(levels: any): (number, number, number)
	local sum, most, low = 0, 0, math.huge
	for track, prices in Config.UpgradePrices do
		local lv = math.clamp(math.floor(tonumber(type(levels) == "table" and levels[track]) or 0), 0, #prices)
		sum += lv
		most += #prices
		low = math.min(low, lv)
	end
	return sum, most, if low == math.huge then 0 else low
end

-- How far from maxed a car is: 1 stock .. 0 maxed (the share of the upgrade levels not bought).
function ChaseConfig.carWeakness(sum: number, most: number): number
	return if most > 0 then math.clamp(1 - sum / most, 0, 1) else 1
end

-- Steps (Difficulty.StockSteps, TutorialChase.Steps) reached after `seconds` of chase, added into `out` (stockNow's table): each from At / weakness s
-- (none with weakness 0), counts added, the times multiplied, Fly either.
function ChaseConfig.addSteps(out: any, steps: any, seconds: number, weakness: number)
	if type(steps) ~= "table" or weakness <= 0 then
		return
	end
	for _, s in steps do
		if seconds >= s.At / weakness then
			out.Units += s.Units or 0
			out.Oncoming += s.Oncoming or 0
			out.OncomingEvery *= s.OncomingEvery or 1
			out.Sharpen += s.Sharpen or 0
			out.Fly = out.Fly or s.Fly == true
			out.Hold *= s.Hold or 1
			out.RunTime *= s.RunTime or 1
			out.DoorWait *= s.DoorWait or 1
		end
	end
end

-- What a car this weak gets on top of difficulty d after `seconds` of chase: Difficulty.StockSteps (addSteps: never for a maxed car); NoPass = the
-- share of oncoming cops it can't crash through now (lowest track `low`).
function ChaseConfig.stockNow(d: any, seconds: number, weakness: number, low: number): any
	-- (UnitsCap, Gentle: Difficulty.EarlyUnits and ChaseConfig.FirstChase, set by ChaseService:stock)
	local out = { Units = 0, Oncoming = 0, OncomingEvery = 1, Sharpen = 0, Fly = false, Hold = 1, RunTime = 1, DoorWait = 1, NoPass = 0, UnitsCap = math.huge, Gentle = false }
	if type(d) ~= "table" then
		return out
	end
	ChaseConfig.addSteps(out, d.StockSteps, seconds, weakness)
	local NP = d.NoPass
	if type(NP) == "table" and seconds >= (NP.From or 0) and low < (NP.BelowLevel or 0) then
		out.NoPass = NP.Share or 0
	end
	return out
end

-- EXTREME's air pass chance for a car with these levels (Difficulty.AirPass): 0 with any track under FromLevel; Low with every one at it, up to
-- High with all of them maxed, by the levels summed in between.
function ChaseConfig.airPass(d: any, sum: number, most: number, low: number): number
	local A = type(d) == "table" and d.AirPass
	if type(A) ~= "table" or low < A.FromLevel then
		return 0
	end
	local tracks = 0
	for _ in Config.UpgradePrices do
		tracks += 1
	end
	local from = A.FromLevel * tracks
	local k = if most > from then math.clamp((sum - from) / (most - from), 0, 1) else 1
	return A.Low + (A.High - A.Low) * k
end

-- The air pass's roll, 0..1, for the cop with this id (its model is Police_<id>) at this server time: a new one every Police.AirHit.Every s, the
-- same on the server and every client; back = that many slots before (the server takes the one before too: a report comes a moment later).
function ChaseConfig.passRoll(copId: number, serverTime: number, back: number?): number
	local slot = math.floor(serverTime / ChaseConfig.Police.AirHit.Every) - (back or 0)
	return Random.new(copId * 7919 + slot * 104729):NextNumber()
end

-- Is difficulty d locked for a player who has bought these upgrade levels (profile.levels) and owns these
-- items (profile.owned)? Difficulty.Unlock: owning any of its Engines, being at most Short levels short
-- of every upgrade track maxed (Config.UpgradePrices), or every track bought to level AllTracks with an
-- owned engine other than the stock one or one track above that level, unlocks it. Only what was bought counts,
-- never what is equipped (2026-10-30, user: "make it so that it doesnt take what you equip it takes car
-- upgrade based on your unlock"; until then MinKW, the car's power as equipped).
function ChaseConfig.locked(d: any, levels: any, owned: any): boolean
	local U = type(d) == "table" and d.Unlock
	if type(U) ~= "table" then
		return false
	end
	local engines = type(owned) == "table" and owned.Engine
	for _, id in U.Engines or {} do
		if type(engines) == "table" and engines[id] == true then
			return false
		end
	end
	if type(U.Short) == "number" then
		local have, max = 0, 0
		for track, prices in Config.UpgradePrices do
			max += #prices
			have += math.clamp(tonumber(type(levels) == "table" and levels[track]) or 0, 0, #prices)
		end
		if have >= max - U.Short then
			return false
		end
	end
	if type(U.AllTracks) == "number" then
		-- every track at AllTracks or more, plus an owned engine other than the stock one or a track above that
		-- (the user's "2 80k upgrades and 1 maxed section", when AllTracks was 4 of 5)
		local all, above = true, false
		for track, prices in Config.UpgradePrices do
			local lv = math.clamp(tonumber(type(levels) == "table" and levels[track]) or 0, 0, #prices)
			all = all and lv >= U.AllTracks
			above = above or lv > U.AllTracks
		end
		if all then
			if above then
				return false
			end
			for _, e in Config.Cosmetics.Engine do
				if not e.default and type(engines) == "table" and engines[e.id] == true then
					return false
				end
			end
		end
	end
	return true
end

-- How many more upgrade levels unlock difficulty d by its shortest upgrade route (2026-11-11, user: "for cop upgrades make it
-- say x more upgrades instead of just upgrade car"; the picker's lock line, Hud): Short = the levels still missing from "all but
-- Short"; AllTracks = every track up to that level, plus one more level on any track unless a track is already above it or an
-- engine other than the stock one is owned. The smaller of the two; nil when d has neither rule or isn't locked.
function ChaseConfig.upgradesShort(d: any, levels: any, owned: any): number?
	local U = type(d) == "table" and d.Unlock
	if type(U) ~= "table" or not ChaseConfig.locked(d, levels, owned) then
		return nil
	end
	local function level(track: string, prices: any): number
		return math.clamp(tonumber(type(levels) == "table" and levels[track]) or 0, 0, #prices)
	end
	local best: number? = nil
	if type(U.Short) == "number" then
		local have, max = 0, 0
		for track, prices in Config.UpgradePrices do
			max += #prices
			have += level(track, prices)
		end
		best = math.max(1, max - U.Short - have)
	end
	if type(U.AllTracks) == "number" then
		local need, above = 0, false
		for track, prices in Config.UpgradePrices do
			local lv = level(track, prices)
			need += math.max(0, U.AllTracks - lv)
			above = above or lv > U.AllTracks
		end
		local engines = type(owned) == "table" and owned.Engine
		local engine = false
		for _, e in Config.Cosmetics.Engine do
			if not e.default and type(engines) == "table" and engines[e.id] == true then
				engine = true
			end
		end
		if not above and not engine then
			need += 1
		end
		need = math.max(1, need)
		best = if best then math.min(best, need) else need
	end
	return best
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
-- including Earn and StuntMult, stays NORMAL's, so the pot pays exactly as usual (the Fine is its own
-- since 2026-10-29: $10, below).
-- There is no escape in this game (a chase runs until caught), so "easier" = cops a bit slower,
-- one fewer early on, escalating later, and the pull-over slower to build.
-- A player's first ever chase (never caught yet: profile.chases 0; any mode; 2026-11-06, user: "for first ever chase the first minute the cop car will
-- not hit you it will chase you and get close but also cant capture you either but it if close enough the red bar will fill slowly"): for its first
-- Gentle s the cops come close behind but never onto the car (KeepGap studs behind it, at its speed, no ramming, no PIT, no cutting in; PoliceService
-- think), no oncoming cops, roadblocks or spawns and landings in front of it; nobody is caught (no officer, on foot either), and a cop within
-- BarRadius at their level fills the caught bar at BarRate x its pace at any speed, never past BarCap of full (ChaseService). Then the chase as usual.
-- Studio only: the Workspace attribute TestFirstChase = true makes any chase a first ever one (ChaseService:startChase)
ChaseConfig.FirstChase = { Gentle = 60, KeepGap = 22, BarRadius = 36, BarRate = 0.3, BarCap = 0.9 }

-- The tutorial's chase (2026-11-06, user: "make it so initial chase on tutorial gets harder fast at 2m+ so more police and then by 3m it should be an
-- instant capture", "for tutorial chase only"): a chase started at the tutorial's POLICE step (the profile's tutorial not done and on step "police";
-- ChaseService:startChase) gets Steps on top of its difficulty whatever the car (StockSteps' kind, each at its At s): at 2:00 two more cops, one more
-- coming at you, a sharper aim and a quicker bar; at 2:30 two more cops and one more coming at you; at 3:00 no wait at the door. From Capture.At the
-- first cop of theirs within Capture.Radius at their level catches them at any speed (not on a stunt piece): the car stops dead and the officer is at
-- the door at once (ArrestService:begin with force); in the air it waits for them to land, and on foot they can't run off. Any other chase: none of it
-- 2026-11-23 (user: "make police in tutorial get harder after 1min, harder after 2 min and much harder after 5 min using same framework of
-- rules we havfe now for police so its not unrealistic", then "but definitely at the end of 1 min dont make it so that the police end baar has
-- any delay at all like right before it fills"): the steps are at 1:00, 2:00 and 5:00 now (were 2:00, 2:30, 3:00), each made of the ordinary
-- police rules only (addSteps: more cops, more coming at you, a sharper aim, a quicker caught bar), and THE INSTANT CAPTURE IS OFF (`Capture`
-- gone: a car stopped dead with the officer at the door at once is not how the police work anywhere else; the coordinator's reading of "not
-- unrealistic"; ChaseService and ArrestService still know how, a `Capture = { At = s, Radius = studs }` row brings it back).
--   1:00  one more cop (NORMAL's first 1:30 still caps it at one, Difficulty.EarlyUnits, so it arrives at 1:30), aim +0.2, the stop needed
--         x0.8, and NO WAIT AT THE DOOR for the rest of the chase (DoorWait x0: the caught bar's pause just before it is full; the user's)
--   2:00  one more cop (+2), one coming at you, aim +0.4 in all, the stop x0.6, the officer's run x0.7
--   5:00  three more cops (+5), two more coming at you (+3), aim +0.8, the stop x0.36, the run x0.42: much harder
-- (NORMAL's own steps for a car not upgraded, at 3:00 and 4:00, come on top as in any chase.) The numbers are the coordinator's.
ChaseConfig.TutorialChase = {
	Steps = {
		{ At = 60, Units = 1, Sharpen = 0.2, Hold = 0.8, DoorWait = 0 },
		{ At = 120, Units = 1, Oncoming = 1, Sharpen = 0.2, Hold = 0.75, RunTime = 0.7 },
		{ At = 300, Units = 3, Oncoming = 2, Sharpen = 0.4, Hold = 0.6, RunTime = 0.6 },
	},
}

-- OFF since 2026-11-06 (user: "dont make it easier 1st time chase -> make it always same for normal"): a player's first NORMAL chase is an ordinary
-- NORMAL chase, with no easier rows and no turning HARD at 1:30 (FirstNormalHard); true brings both back (ChaseService:startChase)
ChaseConfig.FirstNormalOn = false
ChaseConfig.FirstNormal = {
	-- 2026-10-27 (user: "make initial poliece car more like normal mode but a little easier. its too
	-- easy now"): every row about 80 % of the way from the 2026-10-25 values to NORMAL's, the
	-- lazier-pursuit knobs nearly off. 2026-10-29 NORMAL itself got much easier (its note: "the normal
	-- mode is too hard for player on ground and driving"), so these follow it, a step easier still:
	-- speeds x0.96 of the new NORMAL, the rest about one notch under it. Brackets: (the new NORMAL;
	-- this row until 2026-10-29).
	StartGrace = 9, -- (6; 8) no pull-over in the first seconds
	Levels = { 0, 32, 63, 126, 189 }, -- (NORMAL's x 1.05, as before)
	Units = { 2, 2, 3, 3, 4 }, -- (2 / 3 / 3 / 4 / 4; 2 / 3 / 4 / 5 / 5)
	SpawnInterval = 3.0, -- (2.8; 2.4) a second cop arrives a little later
	TopSpeed = { 86, 90, 94, 98, 102 }, -- x0.96 (90 / 94 / 98 / 102 / 106; 94 .. 109)
	Accel = { 27, 29, 31, 33, 35 }, -- (28 .. 36; 31 .. 38)
	CatchUpBoost = 1.1, -- (1.12; 1.13)
	TrafficAwareness = { 0.22, 0.27, 0.34, 0.39, 0.43 }, -- (0.25 .. 0.48; 0.33 .. 0.57)
	-- they keep chasing you here too (user: "at least make it so the cops chase you"): radio from level
	-- 1, a fast search, a little catch-up when far, gentle recycling (below)
	RadioPing = { 20, 18, 16, 14, 12 }, -- (18 / 16 / 14 / 12 / 10; 0 / 0 / 24 / 20 / 16)
	DirectRange = 240, -- (260; 233) only this close do they drive straight at you, else by road
	RamRange = 22, -- (24; 32) they aim at the car itself only this close
	SearchSpeed = 0.75, -- (0.8; none: patrol speed)
	FlySpeed = 0.88, -- x their top speed in the air (unused: NORMAL's Fly is off since 2026-10-29)
	-- lazier pursuit (PoliceService knobs): (0.15 / 0.85 / 0.6; 0.05 / 0.96 / 0.9)
	ThinkInterval = 0.18, -- a cop re-aims only this often (slower reactions)
	LeadScale = 0.8, -- x the lead they aim ahead of you
	BlockScale = 0.5, -- the cutting in ahead / flanking
	-- (FollowGap / FollowMargin, the hang-back, are gone: NORMAL has none; 2026-10-25: 24 / 10)
	-- a more forgiving pull-over than NORMAL's (StopSpeed / Hold / CopRadius / OfficerSpeed / FootRange,
	-- box cops within BoxRadius under BoxSpeed, drain per s): (10 / 2.0 / 20 / 15 / 24, 2 within 24 under
	-- 20, 2.5; 11.5 / 1.9 / 21 / 19 / 38, 2 within 27 under 23, 2.1)
	PullOver = { StopSpeed = 9.5, Hold = 1.3, CopRadius = 19, OfficerSpeed = 14, FootRange = 22, BoxCops = 2, BoxRadius = 23, BoxSpeed = 19, Decay = 2.6, DoorWait = 3.5, RunTime = 0.6 }, -- (Hold 2.3 until 2026-11-06: NORMAL's RunTime note)
	Roadblocks = { FromLevel = 4, Interval = { 0, 0, 0, 32, 28 } }, -- (from level 4: 30 / 26; from level 3: 32 / 28 / 24)
	-- 2026-10-29 (user: "before police turns to hard initially keep police chase easier"): until the
	-- switch to HARD no time ramp, and only gentle recycling (a left-behind cop replaced near you after
	-- After s; none for an hour that evening). HARD's own Recycle / Ramp come in with the blend
	-- (firstToHard, k >= 0.5).
	-- (teleported closer since 2026-10-30, a notch gentler than NORMAL's 420 / 3 / 230 .. 330; was replaced
	-- from 700 after 6 s)
	-- (2026-11-06: on your tail like NORMAL, a notch gentler: was 480 / 4 / 260 .. 360 / 3)
	Recycle = { Far = 240, After = 2, Ahead = true, Land = { 90, 160 }, Every = 2 },
	Ramp = false,
	-- (the regular NORMAL fine: $10 for an hour that evening, then user: "make tutorial regular since it
	-- will be consistent")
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

-- Hit-and-run (2026-11-20, user: "if you hit an npc or npc cars. After 1+ hits a normal police chase starts. More cars hit the higher the
-- star rating, but it can only go up tho the players max difficulty they have unlocked"; Services/WantedService, ChaseService:escalate).
-- A hit = my car knocking down a pedestrian, or hitting AND FLIPPING a traffic car (2026-11-21, user: "for the hitting cars to start
-- police, lets make it how many cars you hit and flip": a throw at Traffic.Hits.Fly+, not the medium-speed jolt that drives on; never
-- one that ran into me). With no chase the pick becomes the mode a hit count
-- reaches (the chase starts as from the POLICE picker); in a running plain chase the mode goes up in place (pot and chase clock kept);
-- never to a mode that is locked for the player.
ChaseConfig.Wanted = {
	Enabled = true, -- false = hits start nothing
	-- hits that reach each mode. NORMAL 5 is the user's (2026-11-21: "so i think its 5 cars to hit and flip to start the chase"); the
	-- rest are the user's 11-20 steps (3, 6, 6 + 10, 16 + 20: "6+ for an upgrade", "another 10 for 4 star, and another 20 for max")
	-- scaled by 5 / 3 to go with it (the wanted-stars session's, 2026-11-21): 5, 10, 27, 60.
	Hits = { Normal = 5, Hard = 10, Extreme = 27, Insane = 60 },
	-- s each hit counts while no chase runs (so 5 within a minute start one); hits counted when a chase starts stay until it ends, and
	-- a chase's end drops them all. The wanted-stars session's (2026-11-21, not the user's; until then the whole count dropped 60 s
	-- after the LAST hit, which chained hits a little under a minute apart without end): a driver who never steers meets about 4
	-- traffic cars a minute in the city and 8 on a highway at a stock car's top speed (backups/2026-11-21-flip-count); ramming on
	-- purpose at 6 a minute starts a chase in ~47 s, an accidental flip a minute in ~11 % of 10-minute drives
	Forget = 60,
	Again = 10, -- s before the same pedestrian / traffic car counts again (a flipped car is a wreck, hidden until I'm 260 studs away)
	Late = 3, -- s a report's server time may be off from now (as TrafficService's BUMP)
	Reach = 40, -- studs (+ ReachPerSpeed x my car's speed) a traffic car's timetable pose may be from my car at the report's time
	ReachPerSpeed = 0.5,
}

ChaseConfig.Chase = {
	-- AI police physics cars, server-wide (patrols included); 14 until INSANE's 16 units + 4 oncoming (2026-10-28). Shared out evenly
	-- when more is wanted than this (PoliceService fairShares; 2026-11-04, user: "the cops just stopped chasing someone")
	GlobalPoliceCap = 22,
	StartGrace = 6, -- no pull-over in the first seconds (the cops need to arrive anyway)
	Cooldown = 10, -- after being caught, before the next chase can start
	Restart = 15, -- NORMAL / HARD stay on: a new chase starts this long after being caught
	DefaultMode = "None", -- new players start with NO POLICE (learn to drive and fly first)
	ReleaseDelay = 3.4, -- caught -> CAUGHT screen -> uncuffed by your car, the cops drive off
	-- 2026-11-03, user: "make it so they pull out the player more realistic and not just by randomly stripping them out of thin air or
	-- if the player is way higher up and it takes it", "on medium and hard they cant pull player and arrest them out of sky", "they
	-- cant arrest the player below them lets say if they are on a bridge":
	ArrestLevel = 9, -- a cop or officer more than this many studs above or below you can't pull you over or arrest you (every difficulty)
	ArrestLevelGrace = 1.5, -- an officer this long on another level gives up
	-- this much air under you: no officer and no arrest, on any difficulty (2026-11-04, user: "the cop itself can not fly only cars";
	-- EXTREME and INSANE let an officer float up to a car in the air until then), and the bar only fills with PullOver.AirFill
	ArrestAirGap = 7,
	OfficerMaxRun = 12, -- an officer who hasn't got there after this many seconds gives up (a car rolling along, someone running)
	-- during an arrest the cops within this of the player wait, lights and sirens on; the rest keep coming, and one the player gets
	-- away from comes on again (until 2026-11-04 every cop stopped where it was while the officer ran)
	HoldNear = 40,
	DoorSlow = 14, -- the car must be slower than this for the officer to open the door; he keeps alongside until then
	DoorSeconds = 0.45, -- at the door: it opens, he reaches in
	PullSeconds = 0.7, -- the driver comes out over the sill and lands in front of him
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
-- 2026-10-29 (user: "make regular driving 3x what it is now, make it scale up to 4x with mph upgrades
-- and extra speed from engine", then "lets actually just 2x regular cash not 3x. and adjust rest of
-- police amounts proportional"): MaxPerSecond 3 -> 6 (x2; 9 for a few minutes) for a stock car at its
-- top speed, rising with the car's top speed (the Speed upgrade and the engine: driveRate) to
-- TopPerSecond 8 (the same +33 % as 9 -> 12) with every Speed level and the Hyper engine (the Aurora
-- engine too). Speed-shaped and fatigue as before. The chase pots went x2 with it (the fines did too
-- for ~2 h, then back: Difficulty.Normal's note).
ChaseConfig.DriveIncome = {
	-- (2026-11-06: 6 / 8, a share up to 1.3 with BOOST and multipliers up to x3 until then: a strong player made ~$1.9k a minute driving,
	-- more than NORMAL's new pot; now ~$450 at most, a stock car at 80 % of its top speed ~$190: Difficulty.Normal's money note)
	MaxPerSecond = 4 * Config.MoneyScale,
	TopPerSecond = 5 * Config.MoneyScale,
	MaxShare = 1, -- the car's speed / top speed counts up to this (BOOST past the top speed pays no more; 1.3 until 2026-11-06)
	MinShare = 0.3,
	Exponent = 1,
	FatigueHalfLife = 120,
	RecoverRate = 1,
	TrickRelief = 20,
	PayEvery = 0.5, -- credits merge into one "+$x" pop per payment (Hud)
}

-- the top speeds the driving pay scales between (DriveIncome MaxPerSecond .. TopPerSecond): a stock
-- car, and every Speed level with the Hyper engine (Config.stats: 120 / 180 studs/s, 108 / 162 MPH)
local STOCK_TOP = Config.stats({}).topSpeed
local FULL_TOP = Config.stats({ Speed = #Config.UpgradePrices.Speed }, { Engine = "Hyper" }).topSpeed

function ChaseConfig.driveRate(speed: number, top: number, fatigue: number): number
	local D = ChaseConfig.DriveIncome
	local share = math.clamp(speed / math.max(1, top), 0, D.MaxShare or 1.3)
	if share < D.MinShare then
		return 0
	end
	local k = math.clamp((top - STOCK_TOP) / math.max(1, FULL_TOP - STOCK_TOP), 0, 1)
	local max = D.MaxPerSecond + (D.TopPerSecond - D.MaxPerSecond) * k
	return max * share ^ D.Exponent * 0.5 ^ (fatigue / D.FatigueHalfLife)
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
	-- RoadFirst (2026-11-14, user: "make sure cop ai properly goes in roads and turns too as it should"; measured in a real server: cops that
	-- saw the player from up to DirectRange drove straight at them across the forest's grass and the Downtown park's pond): a cop on a road
	-- more than Beyond studs from a player who is on a road too (within Low of it) follows the road route to them (the autopilot takes the
	-- turns) while any of the Samples points along the straight line between them is not road. Looked at once per Every s per cop. Closer
	-- than Beyond, with road all the way, or with the player off the roads: straight at them as before.
	RoadFirst = { Beyond = 110, Low = 12, Samples = { 0.3, 0.55, 0.8 }, Every = 0.6 },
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
	KnockSpeed = 25, -- closing speed (studs/s) of a ram; slower is a plain bump (pull-overs / box-ins)
	-- a cop that isn't chasing you (a patrol, one driving off after its chase) flies only from a
	-- full-speed BOOST ram (2026-10-29, user: "soften but make it when hit at max speed only while
	-- boosting cop flies otherwise no", then "for police cars in chase, we can make interaction and
	-- hits the way they were before. The current one is good though for police just like roadming
	-- street not chasing you"): BOOST on (the car's BoostActive) and the car's own speed at least
	-- KnockTopShare x its TopSpeed (BOOST takes it past that). Any other ram on it is a bump: it jolts
	-- and carries on, my car passing through it (PoliceController ramCheck; on the server too,
	-- PoliceService passCop). A cop chasing you flies from any ram, as before. My car is slowed either
	-- way (Arcade.crash "ramcop": never a wreck or a spin)
	KnockTopShare = 0.95,
	-- ...except one in front of you: it blocks you (2026-10-29, user: "cops - especially 4-5 star when
	-- they drive in front of you should be able to block you without knockblack really causing a reset
	-- in the handcuffing or letting you go through the cop car"). A cop chasing you within BlockAngle
	-- degrees of your car's nose stays solid (no passing through it, even at speed) and isn't flung: a
	-- ram loses your car its speed into the cop (down to the cop's own speed away from you) and eases it
	-- back BlockPush studs/s, never a wreck or a spin (Arcade.crash "block"), and the arrest timers
	-- don't run down for it (ChaseService copBump); pressing on against it gets your car nowhere, even
	-- with BOOST (PoliceController blockHold). One coming at you head-on at BlockOncoming+ studs/s of its
	-- own still stops your car the same way but is flung (it would plough into your stopped car). A
	-- full-speed BOOST ram (KnockTopShare) goes through any of them, flinging it (user: "make it if its
	-- full speed and boosted it can hit a cop car")
	BlockAngle = 40,
	BlockOncoming = 20,
	BlockPush = 3,
	-- ...but only under this speed of your car's own: from it you crash through a cop in front of you, as through any other one (it is flung,
	-- your car slowed by Crash.RamCopKeep, never a wreck or a spin), and it doesn't block you (2026-11-06, user: "make it so you can crash into
	-- cop cars at fast speeds and go past them"; 80 = Crash.SoftFrom, where hits start being softened)
	BlockBelow = 80,
	-- no humping (2026-10-29, user: "when it hits me stop making it hump me. like make it continuously
	-- drive straight", "it looks like the cop car is humping me from behind not sure how appropriate that
	-- is for kids"; PoliceService drive): a cop pulls up to a car going under CalmBelow studs/s instead of
	-- ramming it, and for TouchCalm s after touching the car it chases it doesn't ram it again (at most a
	-- little faster than the car, braking rather than pushing it along while they touch); a cop pressed
	-- against that car never backs off to ram it again (the stuck rule)
	CalmBelow = 12,
	TouchCalm = 2,
	KnockRange = 50, -- the server takes the hitting client's report with its car this close to the cop
	-- (the server sees a client's car a little behind: 29 studs at a 70 studs/s hit in Studio)
	KnockCooldown = 1.5, -- seconds, per cop
	-- (DirectRange, RamRange, CatchUpBoost above are defaults; the difficulty tables override them)
	-- on a difficulty with AirHit (EXTREME, INSANE) a flying cop of yours that touches your car in the air knocks it down (2026-11-04, user: "make it
	-- so cop cars in air can hit you down"; PoliceController airHit, PoliceService think): most of its climb and part of its speed gone, FLY out
	-- and not lighting again for NoFly s or until the wheels are down, never a wreck or a spin
	AirHit = {
		Close = 25, -- studs/s a flying cop closes on them at, at least (more from further off)
		Reach = 7, -- studs above or below the car that a touch counts
		Keep = 0.6, -- of the car's flat speed kept
		Down = 55, -- studs/s it is knocked down
		Side = 12, -- studs/s away from the cop
		NoFly = 1.6,
		Every = 1.5, -- at most one knock in this many seconds
	},
	-- off the road the cops come across open ground (2026-11-02, user: "when a player goes off the road, the
	-- police just drive back to the roads for some reason. This doesnt make sense since this is an open world
	-- and the players can drive anywhere to run"; Server/Lib/PoliceOffroad)
	OffRoad = {
		Sample = 0.25, -- s between looks at the ground under the player / a cop...
		OffLooks = 1, -- ...how many in a row put the player off the road (2 until 2026-11-06: half a second of cops heading for the road)...
		OnLooks = 3, -- ...and back on it
		CopOffLooks = 3, -- (a cop cutting a corner of its road isn't off it)
		CopOnLooks = 2,
		Flyover = 10, -- a road this high (studs)...
		Level = 15, -- ...with the other one further than this above / below it: by road
		Every = 0.2, -- s between looks at the way ahead, per cop
		LooksPerTick = 40, -- looks per think tick (10 Hz), server-wide
		Reach = { 40, 110 }, -- studs looked ahead...
		ReachPerSpeed = 0.9, -- ...from its speed x this many seconds
		SideReach = 0.6, -- x that for a way round (shorter: it gets past a corner at a sensible distance)
		Angles = { 25, 50, 75, 100, 130, 160 }, -- degrees off the straight line, tried in turn
		AimAhead = 40, -- studs ahead along the way round that it steers at
		Box = Vector3.new(6.5, 2.6, 2), -- the car-sized box swept along a look...
		BoxUp = 0.8, -- ...this far above the chassis' centre (1.7 .. 4.3 above the ground: over curbs)
		DriveNormalY = 0.72, -- a surface facing up at least this much is driven up, steeper is a wall or a ledge
		GroundStep = 30, -- studs between looks at the ground ahead
		LookUp = 30, -- a look at the ground starts this far over the last one
		MaxDrop = 30, -- deeper than this per GroundStep is a hole (ravines), not a way down
		-- a ledge is jumped (hopLedge)
		HopTerrain = 25, -- studs: terrain this much higher (the hills' cliff edges are ~19)
		HopPart = 4, -- ...a slab of parts this much higher (a roof isn't a ledge)
		HopMin = 0.5,
		HopIn = 6, -- its top is read this far past the face
		HopRoom = 20, -- room to drive on behind the edge
		HopClear = 3, -- jumps this much higher than the ledge
		HopSpeed = 28, -- at this speed along the way at least (it has to get over the edge)
		HopLead = 0.6, -- starts this share of the rise's time ahead of the face
		HopHalfLength = 8, -- (its nose reaches this far ahead of the chassis' centre)
		HopFacing = 0.7, -- only pointing at it (cos of the angle)
		HopEvery = 1.5, -- s between jumps
		Brake = 84, -- studs/s^2: speed for the room there is
		MinSpeed = 12,
		Near = 100, -- blocked this close to the target it can't get to...
		NearSpeed = 35, -- ...it isn't in a hurry, and it is not "trapped"
		TrapAfter = 5, -- s blocked with no ground gained...
		TrapGain = 15, -- ...(this many studs): teleported closer (Recycle.Land)...
		ByRoad = 8, -- ...or by road for this many s
		FeatureRoad = 150, -- a stunt piece within this of a road: they regroup on the road, as ever
		-- a player in the air coming down further than this from the nearest road is driven to across the ground, not regrouped on the road
		-- (2026-11-06, user: "make it so that they dont auto go back to road when the player veers off the road"; unless that ground is more
		-- than Level below or above the cop: a cop up on a bridge takes the road)
		LandingRoad = 30,
		FilterEvery = 5, -- s between refreshing the box sweep's filter (respawned props)
		PropAfter = 1, -- s without getting anywhere: it knocks over the props it stands against...
		PropEvery = 0.5, -- ...looking this often...
		PropBox = Vector3.new(11, 6, 22), -- ...in this box round the chassis...
		PropThrow = 40, -- ...which fall as if hit at this speed
	},
}

-- Police radio (2026-11-21, user: "when police starts add a police call sfx that plays constantly - think the helicoper has it"):
-- Controllers/PoliceRadioController plays the police helicopter's two radio calls (HeliConfig.Sounds.Radio, the same ids repeated
-- here) one after another for as long as MY police chase is on (LocalPlayer attribute Heat > 0: every kind of chase), as a 2D sound
-- (my police scanner, not a place in the world) in the SFX group. Silent while cuffed, in an Admin Abuse film and outside the world
-- (menu / garage / intro). When the chase ends the call playing fades out over FadeOut s. The numbers are the coordinator's
-- (Volume, Gap, FadeOut, HeliCalls); MaxCall and Modes are mine. Enabled = false: nothing is made or played, and the helicopter
-- plays its own calls as before.
ChaseConfig.PoliceRadio = {
	Enabled = true,
	Sounds = { "rbxassetid://9117797837", "rbxassetid://9117799088" }, -- "Police Radio Dispatcher Many Officers 21 / 32" (6.1 s / 7.8 s)
	Volume = 0.35, -- under the engine and the chase music
	Gap = { min = 0.4, max = 1.5 }, -- s of quiet between two calls (random)
	FadeOut = 0.6, -- s: the call playing fades out when the chase ends
	MaxCall = 12, -- s: a call is cut after this (one that never loads or never ends); a loaded one after its own length + 0.3
	Modes = { Driving = true, OnFoot = true }, -- ClientMode values it plays in (not Menu, Garage, Intro, AdminCine)
	-- the helicopter's own random radio calls (HeliController) while this radio is on: false = none (they would play over it)
	HeliCalls = false,
}

ChaseConfig.Roadblock = {
	FromHeat = 3,
	Interval = { 0, 0, 30, 24, 20 },
	Ahead = 360, -- placed this far ahead on the road you are driving
	MinAhead = 220,
	Lifetime = 35,
	PassedDistance = 160,
	CoverFraction = 0.58, -- share of the road width the cruisers cover
	-- no spike strip (2026-10-30, user: "for cop cars dont do spiked thats too over powered"): the cruisers
	-- alone block their share of the road; true puts the strip back (the Spike* numbers below)
	Spikes = false,
	SpikeGap = 9, -- open studs left at the curb past the spike strip
	SpikeDepth = 3.2,
	SpikeSeconds = 4,
	MinNodeClearance = 45, -- keep out of intersections
}

-- Traffic --------------------------------------------------------------------------
-- Deterministic plan (Shared/Traffic). Cars are CarPack meshes (Shared/TrafficCars, generated
-- from CarPack.rbxl) with their real textures, at one shared scale.
ChaseConfig.Traffic = {
	Seed = 20261028, -- (2026-11-23, was 20261019: on the network with the three city districts the old seed needed 5 pairing attempts and 20 s of CPU before AI cars appeared; this one schedules every route on attempt 1 in 5.8 s (tools/g1_traffic.lua { seed = n }). Search again after any road change: the right seed belongs to the network.)
	MaxCars = 3000, -- MX EAST: was 2600; MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700; safety cap on the whole plan (the slot fill and the highway clusters set the real number)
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
	-- 2026-10-29 (user: "add a little less cars on highway , like barely less keep them more evenly
	-- spaced out too a little more evenly spaced"): Gap Min 0.9 -> 1.15, Mean 1.45 -> 1.4, GapCap 4 ->
	-- 2.5 (a narrower random share: no tight bunches, no long holes), Fill Over 2.1 -> 1.85, Jitter
	-- 0.15 -> 0.1. Edit-mode build, same seed (wip\traffic-2026-10-29-even\, test_fill.lua): highway
	-- cars 498 -> 475 (-4.6 %); between clusters (centre to centre) median 88 -> 94, p90 128 -> 126,
	-- p95 137 -> 127, max 164 -> 146 studs, spread (sd) ~23 -> ~15; 60-80 studs apart 155 -> 3;
	-- same-lane minimum 111 -> 112; 0 overlaps, 0 single cars in a row in one lane.
	-- Street cars no longer drive onto these roads (no lane is left to merge into): they turn
	-- round before the junction, the U-turn's far point TurnBack studs out past the stop line.
	-- (2026-10-30, user: "reduce cars on highway slightly more and make them evenly spread apart": Cluster
	-- 0.86 / 0.1 / 0.04 -> 0.95 / 0.04 / 0.01, Gap 1.15 / 1.4 -> 1.3 / 1.42, GapCap 2.5 -> 2, picked from 3
	-- variants with wip\traffic-2026-10-30-thin\test_fill.lua: highway cars 475 -> 438, clusters of 2 / 3
	-- 31 / 16 -> 12 / 5, between clusters p90 126 -> 109, max 146 -> 135 studs, 98 % within 80-120)
	Express = {
		Kind = "highway",
		LeftTurnCost = 50,
		Cluster = { 0.95, 0.04, 0.01 },
		Stagger = { 8, 30 },
		Gap = { Min = 1.3, Mean = 1.42 },
		GapCap = 2,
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
	-- Which cars: "CarPack" = the street cars as they have always been. "LowPoly" = the High Quality LowPoly Car pack,
	-- tried on 2026-11-03 (user: "we may change this back but change street cars to the cars in High quality lopoly car
	-- pack", then "change cars back to what they were before"). Its models wait in ServerStorage.TrafficLowPoly so players
	-- don't load them: to use it, move that folder into ReplicatedStorage.RoadsterAssets and set this word.
	Pack = "CarPack",
	DetailRange = 220, -- LowPoly: further than this a car draws only its big parts (no tyres, rims, trim, lights)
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
	-- Since 2026-10-29 nothing flies over or aside (user: "when slow/stopping you can still hit cars and
	-- they go flying they shouldnt. also hitting a car head on shouldnt either. and cops shouldnt be able
	-- to hit cars and they go flying"): every hit, a cop's too, is HitJolt's jolt; only MinSpeed /
	-- HeadOnCos are still read (struck / head-on for Arcade.crash). Since 2026-10-30 it flies again
	-- while I'm doing Hits.Fly+ (Hits below), and so does a car a cop hits at Hits.Fly+.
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
	-- (MyHit threw nothing 2026-10-29 .. 30: HitJolt; it throws again from Hits.Fly.)
	-- Me running into a traffic car, 2026-10-29 (user: "instead of hitting a car and it flying away,
	-- make it slow you down like it does now, and then make it have similar movement to clients car
	-- where it doesnt really get kocked back, and continues on its path", "same should not apply to
	-- cops that are chasing you"): my car takes the crash as before (Arcade.crash), the traffic car
	-- stays on its lane with a short jolt (Shove studs aside, Roll / Pitch radians, x k = the closing
	-- speed / Full, at least 0.25, over Time s), no physics wreck, and passes through my car for Pass
	-- s. Cops still fly when rammed (PoliceService knockCop / PoliceController ramCheck).
	HitJolt = { Time = 0.5, Shove = 1.4, Roll = 0.09, Pitch = 0.07, Full = 110, Pass = 1.5 },
	-- My car meeting a traffic car, by MY speed (2026-10-30, user: "Make it so when you hit a car they fly
	-- again instead of being static. But make it so that if you are moving slow you go through cars and no
	-- sfx plays. Like if moving slow + not pressing gas. When you hit a car, it should not be collidible
	-- and should be able to go thorugh to prevent cluttering. Current hitting cars should stay static at
	-- medium speed"; TrafficController checkContacts):
	--   under Ghost studs/s with no gas: no hit at all, whoever hit whom (no crash, no sound, no jolt):
	--     it drives through my car (HitJolt.Pass)
	--   under Fly studs/s: HitJolt's static jolt, as since 2026-10-29
	--   Fly+: it is thrown as before 2026-10-29 (I ran into it: MyHit; head-on / it ran into me:
	--     FlyOver, up and over me from MinClosing, else aside), and the wreck never touches my car again
	--     (no WreckBlock report either, so cops drive through it too): no clutter
	-- My car's crash (Arcade.crash: slowed, never wrecked) is unchanged in the last two.
	-- Fly is 95 MPH on the speedometer (user, same day: "going 95+ should cause the car to fly. same for
	-- cops too"; 80 studs/s = 72 MPH for an hour): a cop doing Fly+ throws the traffic car it hits too
	-- (PoliceKnockSpeed .. Fly: the jolt), and every wreck, a cop's too, is a ghost to my car.
	Hits = { Ghost = 30, Fly = 95 / Config.MphPerStud }, -- (Ghost 30 studs/s = 27 MPH; Fly 105.6 studs/s)
	-- Sitting in the road (2026-10-29, user: "when a player is sitting in road, cars pile up and hit it
	-- from behind ... after first car, the ones after should pass though"): once a traffic car has hit
	-- my car while it stands still (under Speed studs/s), every later one passes straight through it
	-- (no crash, no wreck) until it moves off: Leave studs from that spot, or Speed+ again.
	Parked = { Speed = 6, Leave = 15 },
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
	-- Ground races (2026-11-07, user: "for ground street races remove the cars on the street in the clients view during a race";
	-- Traffic.raceOff): while a player's RaceState is one of States on a track whose id matches Track (the ground tracks "City*",
	-- Race/RaceTracks; the sky tracks "Sky*" keep their traffic), their client draws and meets no traffic (TrafficController: no contact
	-- from the first frame, the cars fade out over Out s, a wreck fades as its own fade does, no car is taken) and the server counts no
	-- near miss, FLIP OVER or BUMP over traffic for them (TrafficService). Everyone else's traffic, the police and players' cars are
	-- untouched. Out of it traffic is taken again as always, and every car taken in the next Back s (the trip home too) fades in over
	-- In s, so none pops into view.
	RaceOff = { States = { Count = true, Grid = true, Racing = true, Finished = true }, Track = "^City", Out = 0.6, In = 0.8, Back = 3 },
}

-- Rewards (server only) ----------------------------------------------------------
ChaseConfig.MoneyScale = Config.MoneyScale -- ChaseService:reward (stunts); the Earn and DriveIncome rates here have it in them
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
	-- A WALL RIDE ON ANY SURFACE (2026-11-14, user: "for wall rides make it a wall ride on any surface so any wall ride no matter
	-- how short counts as long as you stick to a new surface, only thing you cant do is farm the same wall/building"). Server/Lib/
	-- AnyWall, run by StuntService: the car leaning Tilt or more (its roof axis' Y at most Tilt: 60 degrees+), MinSpeed+ studs/s,
	-- turning over slower than MaxSpin rad/s, FLY off, a solid piece of the map within ride height + Reach along its own down
	-- (the server never sees the client's helper wall: the real wall stands up to ~7.5 behind it) facing its floor (Facing = the
	-- cosine), no ground within Clear straight down; on it for Hold s = a WALL RIDE (Stunts.WallRide through the stunt bucket; with
	-- the bucket empty it still counts for quests, with no cash). The same wall / building counts again only after Again s, and a
	-- ride must be Near+ studs from every spot counted in that time; Terrain banks by Grid squares. GateGap: a gated wall-ride
	-- feature doesn't pay again within this of a ride already counted. Enabled = false: only the gated features, as before.
	AnyWall = { Enabled = true, Tilt = 0.5, MinSpeed = 10, MaxSpin = 4, Reach = 10, Facing = 0.5, Clear = 5, Hold = 0.2, Again = 300, Near = 30, Grid = 150, GateGap = 10 },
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
	AirMulti = { Delay = 0, Max = 1.5, Tau = 2, Step = 0.1, FlyGain = 0.6, MinAir = 1, Repeat = 30, RepeatFactor = 0.75, MinFactor = 0.25, TurnOver = 4 },
	-- Near-miss multiplier (2026-10-23, user: "make near misses a x multiplier"; replaces the flat
	-- $15 near-miss payout): every near miss (TrafficService rule, ChaseConfig.Traffic.NearMiss*)
	-- lifts player attribute NearMulti by Gain x the headroom to Max (x1.6, x1.84, x1.94 ... -> x2),
	-- it holds Hold s after the last one, then falls Fall per second back to x1. A near miss also
	-- takes DriveIncome.TrickRelief off the fatigue (as before). Driving income is multiplied by
	-- IncomeMulti = min(AirMulti x NearMulti, IncomeCap) (x StuntMult into a chase pot on top).
	-- Model (ProgressConfig header): a casual's ~3.5 near misses/min average x1.23; the ring
	-- inner-lane farm (20/min) sits at the x2 cap = ~$329/min (was ~$437 with the $15 payouts).
	NearMulti = { Max = 1.25, Gain = 0.6, Hold = 6, Fall = 0.3, Step = 0.1 },
	IncomeCap = 1.5, -- (2026-11-06: air x1.5, near misses x1.25, capped x1.5; were x3, x2, x3: Difficulty.Normal's money note)
	AirRoll = { Cash = 3, MaxPerJump = 3, MinGap = 0.8 },
	-- Air rings (2026-11-07, the SKY PARK north of Uptown, build/map/skypark.lua; user: "add rings in the air players can fly
	-- though for a bonus", then "Same with when going through rings": BOOST and FLY refill to full). RingService: the player's own
	-- car, them in its driver's seat, crossing a StuntRing's plane within its Radius + Margin. Cash (base: x CashMulti x
	-- MoneyScale like every stunt, "RING" on the stunt popup, out of the stunt bucket below, no stunt quest count) once per Cooldown
	-- s per ring; one ring's repeats within Repeat s x RepeatFactor^n (floor MinFactor), StuntService's numbers. The park's lap of
	-- 10 rings: $80 base the first time ($120 at MoneyScale 1.5), then the cooldowns, the decay and the bucket. The refill on every
	-- pass, at most once per RefillCooldown s per ring. A step faster than MaxSpeed studs/s (a teleport) counts nothing.
	Ring = { Cash = 8, Margin = 2, Cooldown = 20, Repeat = 60, RepeatFactor = 0.5, MinFactor = 0.125, RefillCooldown = 2, MaxSpeed = 450 },
	-- Gate stunts repeated within Repeat seconds pay RepeatFactor^n (floor MinFactor).
	StuntRepeat = 60,
	StuntRepeatFactor = 0.5,
	StuntMinFactor = 0.125,
	StuntCooldown = 6, -- same stunt can't pay twice within this
	-- Ceiling on stunt cash: a bucket of CashBucket refilled at CashRefill/s (cut with the stunts,
	-- 2026-10-28, Difficulty.Normal's note: 900 / 12 -> 300 / 4, so trick farming keeps the new pace).
	CashBucket = 120, -- (300 / 4 until 2026-11-06: tricks at most ~$120 a minute after the first)
	CashRefill = 2,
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
