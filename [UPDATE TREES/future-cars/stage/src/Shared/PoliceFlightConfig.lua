--!strict
-- PoliceFlightConfig: every number of the roof-chasing police (2026-10-23, user: "Make the cops
-- fly up onto roofs after you, like the flying cops in the intro"). Logic: ServerScriptService
-- Lib/PoliceRoof (called from PoliceService). Times are seconds, distances studs, speeds
-- studs/s. Clear (every flying cop keeps off cars and people) and HighRoofs (THE BOSS's
-- GETAWAY reaches the sky platforms): at the end.
--
-- A chased player whose car (or character) sits on a ROOF (on top of a RideWall building, or
-- any surface MinHeight+ above the nearest road) for Grace seconds is "on a roof". Then up to
-- Flyers of the cops after them take off one by one (StartGap apart): straight up beside where
-- they are on the jets to Clearance over the roof (and over anything between), glide over at
-- GlideSpeed, sink onto a clear spot LandRadius from the player, and chase on the roof
-- (RoofSpeed, braking at the edges), so pull-over / boxed-in / arrest work up there. The other
-- cops wait on the road below. When the player has been off the roof for OffGrace, the roof
-- cops fly back down the same way to the road near them. No income gates: this is risk only.
-- Per difficulty key: "First" = the eased first NORMAL chase (ChaseConfig.FirstNormal),
-- "Normal", "Hard", "Extreme", "Insane" (picked by the difficulty's Stars: forDifficulty).

local PoliceFlightConfig = {}

PoliceFlightConfig.Detect = {
	MinHeight = 14, -- a surface this far above the nearest road surface counts as a roof
	BuildingHeight = 6, -- ...on a RideWall building this far already (a house's lower storey; not its car park)
	Probe = 12, -- ray length below the player's body / a cop's chassis
	Rate = 0.2, -- seconds between roof checks per chased player
	OffGrace = 0.8, -- off the roof this long (jumping, driving off) before the cops come down
}

-- NORMAL and HARD cops don't fly after a flying target any more (ChaseConfig Fly off), but someone
-- sitting on a roof is still flown to, after a longer wait than before, longest on NORMAL (2026-10-29,
-- user: "for both if someone sits on top of a building, the police will fly to it after some time, that
-- time being a longer wait for normal than hard"; Grace was First 3 / Normal 2 / Hard 1.2; First /
-- Normal had Flyers 0 for an hour that evening, user: "make cops in normal mode not fly").
PoliceFlightConfig.Difficulty = {
	First = { Grace = 15, Flyers = 1, StartGap = 2.0, ClimbSpeed = 30, GlideSpeed = 55, RoofSpeed = 45, Reach = true },
	Normal = { Grace = 12, Flyers = 2, StartGap = 1.2, ClimbSpeed = 38, GlideSpeed = 70, RoofSpeed = 55, Reach = true },
	Hard = { Grace = 10, Flyers = 3, StartGap = 0.8, ClimbSpeed = 45, GlideSpeed = 90, RoofSpeed = 70, Reach = true }, -- (6 for a few minutes; user: "do 10s hard.")
	-- 4 / 5 stars (2026-10-28): sooner, more of them, faster up and over
	-- (ReachGrace: Grace is the roof's; about 1 s is no wait for "no cop can get to them", they need time to arrive)
	Extreme = { Grace = 1.0, Flyers = 3, StartGap = 0.7, ClimbSpeed = 50, GlideSpeed = 100, RoofSpeed = 75, Reach = true, ReachGrace = 8 },
	Insane = { Grace = 0.8, Flyers = 4, StartGap = 0.6, ClimbSpeed = 55, GlideSpeed = 110, RoofSpeed = 80, Reach = true, ReachGrace = 6 },
}

-- OUT OF REACH: one rule for anywhere the cops can't get to (2026-11-02, user, on a hill with the cops on the
-- road below: "right now on normal and hard we have it so the police dont chase you up the hill. Since we have
-- the rule set for top of buildings but we dont for high up places on map like this here", "set a standardized
-- rule that fixes such an issue for a chase normal and hard not just rooftops"; then 4 and 5 stars too, whose cops
-- only fly after someone in the air or on a roof: "Yes, add them"). On a difficulty with Reach = true: a chased
-- player who stays around one place (within Stay of where the wait began) for its ReachGrace or Grace with no cop
-- getting to them (within Near, at their Level, nothing between) is out of reach, whatever is there: a hill, a
-- ledge, an island, behind a wall.
-- Up to its Flyers of the cops that have stopped getting closer (Gain studs within Coming s) fly over, land
-- beside them and carry on as ordinary cops; the others keep driving at them. Running (past Stay) starts it over.
PoliceFlightConfig.Reach = {
	Near = 40,
	Level = 12,
	Stay = 250,
	Coming = 3,
	Gain = 15,
	Again = 15, -- a cop that flew in counts among the Flyers this long, and doesn't fly again before it
	LandLook = 30, -- the ground for a landing is looked for from this far over them
	LandSlack = 5, -- rough ground: the landing footprint within this of the spot's height...
	LandNormalY = 0.8, -- ...and no steeper than this
	LandGap = 16, -- ...and this far from where another of their cops is, or is about to land
}

PoliceFlightConfig.Flight = {
	StartRange = 450, -- a cop farther than this (horizontally) does not take off; it drives closer
	Clearance = 12, -- cruise this far over the roof / the take-off point, whichever is higher
	ClearanceStep = 20, -- ...raised by this while the glide path is blocked (up to ~230 over: tall
	ClearanceTries = 12, -- blocks between the take-off and a low roof)
	DescendSpeed = 28, -- sink speed near the spot...
	DescendMax = 70, -- ...faster while still high (0.6 x the height left, clamped)
	LandRadius = { 22, 15, 11, 30 }, -- landing spots tried around the player, the cop's side first
	HoverOut = 5, -- a hovering cop's centre this far past the roof edge (close enough to pull you over)
	HoverGap = 14, -- two hovering cops after one player keep their spots this far apart
	LandSlack = 2.5, -- landing surface within this of the roof height, flat, nothing taller on it
	LandBox = Vector3.new(9, 2, 16.5), -- footprint checked for a landing, along the glide heading (chassis 7 x 14.6)
	CruiseBox = Vector3.new(12, 4, 12), -- swept along the glide
	ClimbBox = Vector3.new(10, 3, 16), -- swept up the climb column
	Touchdown = 2.5, -- flight ends this far above the ride height over the landing spot
	Retarget = 30, -- player moved this far from the landing spot during the glide: pick again
	Timeout = 16, -- a flight that takes longer is given up (the cop drops where it is)
	RetryAfter = 1.5, -- a flight that could not be planned is retried after this
	DownTimeout = 10, -- a roof cop that cannot plan its way down this long fades out
	BrakeDecel = 90, -- (CarPhysics.fly) studs/s^2 the take-off sheds speed with
}

PoliceFlightConfig.Roof = {
	EdgeLook = { 9, 15 }, -- studs ahead checked for roof under the nose
	EdgeDrop = 3, -- surface this far below the roof height = the edge
	CloseSpeed = 15, -- within 30 studs a roof cop matches the player's speed + this
	TurnSpeed = 10, -- at an edge with the player behind: turn at this speed
	StopShort = 14, -- this close to a (nearly) stopped player a roof cop stops (no shoving off the roof)
}

-- After the chase (caught / ended), a cop on a roof or in the air does not drive off the edge:
-- it lifts off and flies away (LeaveFade removes it as usual).
PoliceFlightConfig.Leave = { Up = 50, Away = 300, Speed = 90 }

-- CLEAR OF CARS (2026-11-07, every chase; user: "fix it so cops dont hover just slightly above the ground and sit on you so you get
-- caught"). A flying cop never comes down on, or hangs over, a car (players', cops') or anyone (players, officers, the people's talk
-- spots): every landing spot (roof, out of reach, back down, a flying chase's landing) has nothing of theirs within Gap of its footprint
-- up to Height over the surface, and is looked at again all the way down: a car or someone there now, or the cop no lower for Stall s
-- (something under it), and it goes up again for another spot; with none it stays up (Low over the ground at least) and tries again,
-- fading after Flight.DownTimeout. A hover point beside a roof is HoverDrop over the ground below it and clear the same way. A flying
-- chase (ChaseConfig Fly) never aims at a target that is down (within Down of the ground under it): the cop comes down on clear ground
-- beside them (LandRadius, the cop's side first) and drops only with nothing under it, so the arrest comes from the usual bar, from a car
-- on the ground beside them. (Before: landing spots were checked against the map only, so 11-15 studs from a parked car one landed on
-- its roof and sat there, the bar filling; a flying chase came down at the car itself.)
PoliceFlightConfig.Clear = {
	Gap = 5, -- studs between a landing / hover footprint (Flight.LandBox) and any car or character
	Height = 12, -- ...up to this over the landing surface
	Stall = 0.6, -- coming down but no lower for this long: something is under it
	Low = 12, -- a cop held in the air: at least this over the ground under it (plus its ride height)
	HoverDrop = 10, -- a hover point: at least this over the ground below it
	Down = 7, -- a target within this of the ground under it is down for a flying chase (= ChaseConfig Chase.ArrestAirGap)
	DropWait = 4, -- a flying chase's cop over a car when it would come down keeps flying (beside them) up to this long, then lands by a flight
}

-- HIGH ROOFS (2026-11-07, THE BOSS's GETAWAY only so far: Missions.ChaseRules sets HighRoofs on a chase table whose quest's chase has
-- `roofs = true`; user: "make it so for boss quest make it so that so the cops can fly since you can sit on top of hte platform and they
-- dont chase you up there"). On a platform 200-300 up (the Sky Deck, SKYLINE's decks) no cop ever got to them: every cop was 300+ studs
-- away in 3D, so ChaseConfig Recycle (NORMAL's Far 200: GETAWAY's first 2:00) took each one for left behind, teleported or replaced it
-- every few seconds and removed a roof flight as it took off; the cops waited under a deck that blocked their climb (SKYLINE's S2, S3);
-- a flight from 300+ studs off took longer than Flight.Timeout. In such a chase, while the player is on a roof:
PoliceFlightConfig.HighRoofs = {
	FlatRecycle = true, -- left behind (Recycle.Far) is measured flat: the height is no lead
	TimeoutSlack = 6, -- a flight may take its own climb + glide + sink at its speeds plus this (never less than Flight.Timeout)
	WaitOpen = { 0, 25, 50, 80, 120, 160 }, -- the cops wait below at the road spot nearest them, these rings out, with open sky up to them
	WaitEvery = 3, -- s between looks for that spot (and whenever they move 20+)
	WaitNear = 8, -- ...and drive right to it (2026-11-09: a cop within 40 of it stopped where it was, so under SKYLINE's S3, 35 from its open spot, none ever took off)
}

function PoliceFlightConfig.forDifficulty(d: any): any
	local D = PoliceFlightConfig.Difficulty
	if type(d) ~= "table" then
		return D.Normal
	end
	if d.First then
		return D.First
	end
	local stars = d.Stars or 0
	if stars >= 5 then
		return D.Insane
	elseif stars >= 4 then
		return D.Extreme
	elseif stars >= 3 then
		return D.Hard
	end
	return D.Normal
end

return PoliceFlightConfig
