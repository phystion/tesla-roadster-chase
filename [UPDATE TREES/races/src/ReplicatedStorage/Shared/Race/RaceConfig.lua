--!strict
-- RaceConfig (server agent, races local copy 2026-11-06): every number of the race system and the functions derived from
-- them. RaceService (server) computes with these; the client (RacesPanel / RaceHud) reads the same values for display only.
-- Public (ReplicatedStorage): nothing secret in here.
--
-- User, 2026-11-06: "add a way for races to occur every 15 minutes, races can also be custom races with friends or inviting
-- random people in the lobby. Players can turn this off in settings ... players when races starts gets a Race in: 3, etc
-- timer with sfx. It takes them to the game." Design and contracts: [UPDATE TREES\races\SPEC.md sections 2 and 4.
--
-- Money model (notes\server.md, "Rewards"): a scheduled race pays by finishing position, scaled by the track's length (what
-- a lap or a sprint takes at Pay.AvgSpeed); custom races pay only with 2+ racers at GO, Pay.CustomShare of that, and less for
-- every custom race paid recently (Pay.Decay per race, the count halving every Pay.DecayHalfLife s, never under Pay.DecayFloor).
-- Two friends farming custom races back to back for an hour make far less than a NORMAL chase (~1.2k a minute): races are
-- fun money, never the best farm.
-- More racers, more pay (2026-11-07, user: "races should give more cash like 10k for first at least", then "or at least
-- actually make it so races give more depending on amount of people in it so keep it same it is but scale up to 15k for 16
-- people, and adjust slightly down for less"): 1st place's pay rises in a straight line from the length pay above (at
-- Pay.Crowd.From racers or fewer: as before) to Pay.Crowd.Top at Pay.Crowd.Full racers at GO, on every track; every place
-- gets its Shares of that, custom races their CustomShare and repeat decay on top. Top $10,000 x Config.MoneyScale 1.5 =
-- $15,000 for a player without a cash pass. (A race holds at most MaxRacers: 8 grid slots a track, so 8 is the most paid
-- today; 9..16 pay as written once races take more.)

local RaceConfig = {}

-- Scheduled races: slot k starts (teleport onto the grid) at server time k * Every + Offset, the same moments on every server.
RaceConfig.Schedule = {
	Every = 900, -- s (15 minutes)
	Offset = 0, -- s
	Warn = 30, -- s before the slot: the "soon" heads-up (track, SKY / GROUND, countdown, SKIP)
	CountIn = 3, -- s: "RACE IN 3, 2, 1"; the track is built and streaming starts at T - CountIn
	SecondMin = 2, -- a second race on the next track for the players over MaxRacers, if at least this many are left
}

RaceConfig.MaxRacers = 8
RaceConfig.GridHold = 2.5 -- s on the grid, held still (start lights; the time streaming needs), then GO
RaceConfig.FinishWindow = 30 -- s after the first finisher; then everyone still racing is DNF
RaceConfig.ReturnDelay = 6 -- s from the results to everyone back in the city
RaceConfig.StreamTimeout = 4 -- s: Player:RequestStreamAroundAsync around the grid slot

-- Custom races (RACES panel)
RaceConfig.Lobby = {
	InviteExpiry = 20, -- s an invite waits for accept / decline
	Idle = 180, -- s without a START, a join or an invite: the lobby closes
	InviteAllMax = 12, -- INVITE ALL (UserId 0) reaches at most this many free players
}

-- The referee (server): samples each racer's chassis this often; a checkpoint counts when the segment between two samples
-- crosses its box going forward (LookVector), in order only. Passing one of the next SkipAhead checkpoints after the one
-- due (2026-11-06, user: "if someone goes past a checkpoint and then the next one too teleport them back") sends the
-- racer back to the last checkpoint passed (fade, "MISSED CHECKPOINT"). Going forward through the due checkpoint's own
-- plane OUTSIDE its box (round it, over it, under it), within Miss of the box, does the same at once (2026-11-06, user: "if
-- lets say you miss a checkpoint instantly teleport back too"). Finish times are cut where the segment crosses the finish
-- plane, not at the sample (15 Hz would step them by ~67 ms).
RaceConfig.Referee = {
	Hz = 15,
	JumpSkip = 260, -- studs between two samples = a teleport (respawn, sanity put-back): that segment counts nothing
	SkipAhead = 2, -- passing the 1st or 2nd checkpoint after the one due (race order, never past the finish) = missed it
	BoxBelow = 4, -- studs a checkpoint box reaches under its cf (cf = road surface centre)
	-- the due checkpoint missed: where the car went through its plane against its box (local X within +-size.X/2, local
	-- Y within -BoxBelow .. size.Y). Margin = studs outside the box before it counts (on the box's edge = TrackKit.
	-- crossedGate's call); Side / Above / Below = how far beside / over / under the box it still counts (farther away
	-- the plane is some other part of the track: the SkipAhead rule above still catches a racer who cut across there)
	Miss = { Margin = 1.5, Side = 30, Above = 60, Below = 8 },
	DefaultSize = Vector3.new(46, 26, 10), -- (width, height, depth) when a checkpoint has no size (TrackKit fills it)
	SeatCheck = 1, -- s: a racer alive but not in their car is put back in it
	BoundsMargin = 400, -- studs round the track's bounds that still count as on the track (VehicleService's world bounds)
}

-- Respawns: back to the last checkpoint passed (the grid slot before the first)
RaceConfig.Respawn = {
	Cooldown = 2.5, -- s between asked respawns (RaceRespawn, RESET CAR, TELEPORT TO ROAD during a race)
	AutoGap = 1.2, -- s between automatic ones (catch pad, killY, water, out of bounds)
	CatchDelay = 0.35, -- s on the catch pad before going back (the landing shows)
	KillYBelow = 120, -- sky tracks without a killY: this far under the track's bounds
	-- every respawn fades the racer's screen to black, moves the car, fades back (2026-11-06, user: "have the players
	-- screen fade black and fade back to correct position"): the server sends "fade", waits FadeOut, places the car,
	-- sends "respawn"; the client (Controllers/RaceFadeController) holds black Settle s after "respawn", then FadeIn
	FadeOut = 0.25, -- s from the off-route moment to black (the car moves once the screen is black)
	FadeIn = 0.45, -- s from black back to the race
	Settle = 0.12, -- s of black after the car is placed (it lands, the track streams in)
	MaxBlack = 2.5, -- s: the screen never stays black longer than this (a lost message, a race that ended)
}

-- Stuck (2026-11-06, user: "i just got stuck in the map on one of the courses fix that"): a racer still racing whose car
-- hasn't got Move studs from where it was for Time s goes back to the last checkpoint passed (fade, as every respawn). Not
-- in the first Grace s after GO, and not when the car is within Near studs of the spot it would go back to (waiting on the
-- grid, or sitting where it was just put back: going there again wouldn't help).
RaceConfig.Stuck = {
	Time = 5,
	Move = 15,
	Grace = 3,
	Near = 25,
}

-- Off the route (2026-11-06, user: "for races as soon as someone veers off of path either by falling or driving somewhere
-- else have the players screen fade black and fade back to correct position"): RaceReferee.offPath on every referee sample
-- of a racer still racing. Sky tracks: the road spine (stations with right / up / width); ground tracks: the route line in
-- Race/RoutePaths. A fall goes at once; wandering off the corridor goes after Grace. Then Flow.respawn (fade, last checkpoint).
RaceConfig.OffRoute = {
	Grace = 0.3, -- s outside the corridor before going back (falls don't wait)
	SkyBelow = 8, -- sky: chassis this far under the road surface = fell off (a car rides ~2.3 over it)
	SkyAirBelow = 16, -- sky, over a jump's gap (the spine runs straight from the kicker to the landing)
	SkySide = 45, -- sky: studs past the road's edge sideways = flew / drove away (a wall ride stays inside ~25)
	GroundSide = 75, -- ground: flat studs from the route line (streets 36-66 wide, wall rides reach ~55 off it)
	GroundBelow = 18, -- ground: under the lower end of the route segment (off an overpass, into the creek / ravine)
	Window = 40, -- sky: spine stations searched either side of the racer's last one
	Lost = 160, -- sky: the windowed best farther than this = search the whole spine
}

-- Time limits (s). MaxTime for a whole race = the formula below, or ById[trackId].
RaceConfig.MaxTime = {
	SlowSpeed = 35, -- studs/s: the whole race at this average still finishes
	Extra = 45,
	Min = 120,
	Max = 600,
	ById = {} :: { [string]: number },
}

-- Money (cash through DataService:addCash; x the cash passes' CashMulti, like every other earning)
RaceConfig.Pay = {
	PerMinute = 1000, -- $ for 1st place in a scheduled race per minute the race takes at AvgSpeed
	AvgSpeed = 100, -- studs/s: how long a race "takes" for the pay
	MinMinutes = 0.5,
	MaxMinutes = 5,
	Shares = { 1, 0.75, 0.6, 0.5, 0.42, 0.36, 0.31, 0.27 }, -- by finishing position; DNF = 0
	SoloShare = 0.6, -- a scheduled race with one racer (against the clock): 1st x this
	CustomShare = 0.5, -- custom races pay this much of a scheduled one ...
	CustomMinRacers = 2, -- ... and only with this many racers at GO (a race alone pays nothing)
	Decay = 0.85, -- x per custom race paid recently ...
	DecayHalfLife = 900, -- s: ... the count halves every this many seconds ...
	DecayFloor = 0.15, -- ... never under this
	MinTimeSpeed = 400, -- studs/s: finishing faster than the whole race at this pays nothing (a cheat)
	Round = 10, -- $ steps
	-- 1st place with more racers at GO (above): the length pay up to From racers, Top at Full, a straight line between
	Crowd = { From = 2, Full = 16, Top = 10000 },
}

-- Best times per map (2026-11-06, user: "add leaderboards for fastest time for each map"): every finish of any race kind
-- counts (scheduled, custom, solo, Studio debug), laps are fixed per track so times compare. Lib/RaceBoard keeps the store
-- (OrderedDataStore "RoadsterRaceBest_v1", scope = track id, value = ms, lower is better) and a cached top list per map.
RaceConfig.Board = {
	MaxAvgSpeed = 300, -- studs/s: a finish faster than the whole race at this average doesn't go on the board
	CacheTtl = 60, -- s a map's top list is used before it is read again (when asked)
	Show = 10, -- rows sent to the client (RaceBoard function)
	Top = 50, -- rows read from the store and kept (me.rank / the finish rank come from these)
	ReadReserve = 2, -- GetSortedAsync budget always left for the rest of the game (5 + 2 x players per minute)
	MinMs = 1000, -- a stored time outside MinMs .. MaxMs is ignored (profile and store)
	MaxMs = 3600000,
	MaxProfile = 64, -- maps kept in profile.raceBest
}

-- Police: after the race the mode the player had comes back; a chase may start this many seconds after the return.
RaceConfig.PoliceGrace = 8

-- Rotation ---------------------------------------------------------------------------------------------------------

-- Server time of scheduled slot k.
function RaceConfig.slotAt(k: number): number
	return k * RaceConfig.Schedule.Every + RaceConfig.Schedule.Offset
end

-- The next slot at or after server time `now` (k, its time).
function RaceConfig.nextSlot(now: number): (number, number)
	local S = RaceConfig.Schedule
	local k = math.ceil((now - S.Offset) / S.Every)
	return k, RaceConfig.slotAt(k)
end

-- Rotation index (1..n) of slot k through n tracks sorted by `order`.
function RaceConfig.rotation(k: number, n: number): number
	if n <= 0 then
		return 0
	end
	return (k % n) + 1
end

-- Time limits -----------------------------------------------------------------------------------------------------

-- Studs of the whole race (one lap x laps; a sprint is one "lap").
function RaceConfig.raceLength(lapLength: number, laps: number): number
	return math.max(0, lapLength) * math.max(1, laps)
end

function RaceConfig.maxTime(trackId: string, raceLength: number): number
	local M = RaceConfig.MaxTime
	local fixed = M.ById[trackId]
	if fixed then
		return fixed
	end
	return math.clamp(raceLength / M.SlowSpeed + M.Extra, M.Min, M.Max)
end

-- Finishing faster than this is not believable (no pay).
function RaceConfig.minTime(raceLength: number): number
	return raceLength / RaceConfig.Pay.MinTimeSpeed
end

-- Money -----------------------------------------------------------------------------------------------------------

-- Minutes a race "takes" for the pay.
function RaceConfig.payMinutes(raceLength: number): number
	local P = RaceConfig.Pay
	return math.clamp(raceLength / P.AvgSpeed / 60, P.MinMinutes, P.MaxMinutes)
end

-- The repeat count now (it halves every DecayHalfLife s): n counted at time t, read at `now`.
function RaceConfig.decayCount(n: number, t: number, now: number): number
	if type(n) ~= "number" or n ~= n or n <= 0 then
		return 0
	end
	local dt = math.max(0, now - (if type(t) == "number" then t else now))
	return n * 0.5 ^ (dt / RaceConfig.Pay.DecayHalfLife)
end

-- The custom-race multiplier for a repeat count.
function RaceConfig.decayMult(count: number): number
	local P = RaceConfig.Pay
	return math.max(P.DecayFloor, P.Decay ^ math.max(0, count))
end

-- 1st place's pay for a race of this length with this many racers at GO (before the shares, the passes, MoneyScale): the
-- length pay (PerMinute x payMinutes) up to Crowd.From racers, rising in a straight line to Crowd.Top at Crowd.Full.
function RaceConfig.firstPay(racers: number, raceLength: number): number
	local P = RaceConfig.Pay
	local base = P.PerMinute * RaceConfig.payMinutes(raceLength)
	local C = P.Crowd
	local k = math.clamp(((tonumber(racers) or 1) - C.From) / math.max(C.Full - C.From, 1), 0, 1)
	return base + (math.max(C.Top, base) - base) * k
end

-- Cash for one finisher (before the cash passes). kind = "Scheduled" | "Custom" | "Debug"; pos 1-based; racers = racers at
-- GO; mult = decayMult for custom races (1 otherwise). 0 for a DNF (pos nil) or a custom race with too few racers.
function RaceConfig.reward(kind: string, pos: number?, racers: number, raceLength: number, mult: number?): number
	local P = RaceConfig.Pay
	if not pos or pos < 1 then
		return 0
	end
	local share = P.Shares[pos] or P.Shares[#P.Shares]
	if kind == "Scheduled" then
		if racers <= 1 then
			share *= P.SoloShare
		end
	else
		if racers < P.CustomMinRacers then
			return 0
		end
		share *= P.CustomShare * (mult or 1)
	end
	local cash = RaceConfig.firstPay(racers, raceLength) * share
	return math.floor(cash / P.Round + 0.5) * P.Round
end

return RaceConfig
