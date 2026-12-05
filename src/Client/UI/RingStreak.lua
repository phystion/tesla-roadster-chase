--!strict
-- RingStreak (2026-11-07, the climbs agent): the pitch of the ring sound (ProgressConfig.UISounds.ring) for every ring that
-- doesn't push the car: the Sky Park's air rings (Controllers/RingSoundController; OPENING NIGHT's rings are those) and
-- CLOUD RINGS' (Controllers/MissionController). The race's boost hoops keep their own sounds. User: "make non speed boost ring
-- "125811601210646" and make it pitch up if you get more in a row up to a certain amount it stays at that pitch if going
-- through rings fast enough".
-- One streak on this client, shared by both controllers (one ModuleScript, one table): a pass within Window s of the last
-- one plays one Step higher than it, up to Cap steps over the base, and stays at the cap while the passes keep coming
-- within Window; a pass after a longer gap starts at the base pitch (x1) again. Every pass that sounds is one call to pass().
-- My numbers, from the courses' ring-to-ring times (a clean line straight from ring to ring, the Sky Park's two U-turns as
-- arcs): CLOUD RINGS' rings are 86-99 studs apart, 1.4-1.65 s at 60 studs/s (half a stock car's top speed); round the Sky
-- Park 95-229 (Ring02 -> Ring03 the longest), 1.6-3.8 s at 60. Window 4 s keeps a clean line at 60 studs/s or more on every
-- leg of both; a fall in CLOUD RINGS (the drop, Rules.Fall's Grace 1.75 s and the fade, then up from the pad: 5+ s from the
-- ring before), a stop or a long detour breaks it. Step: a semitone. Cap: +7 semitones (a fifth, x1.498): the 8th ring of a
-- streak reaches it.
-- A plain module (no Init / Start): the client Bootstrap requires it like the other UI modules.
local RingStreak = {}

RingStreak.Step = 2 ^ (1 / 12) -- one semitone (x1.0595)
RingStreak.Cap = 7 -- steps over the base: +7 semitones (x1.498)
RingStreak.Window = 4 -- s from one pass to the next that keeps the streak

local steps = 0 -- the last pass's steps over the base (0 .. Cap)
local lastAt = -math.huge -- when it was (os.clock, or the caller's clock)

-- A ring passed at `now` (default os.clock()): the pitch to play its sound at (1 .. Step ^ Cap).
function RingStreak.pass(now: number?): number
	local t = now or os.clock()
	if t - lastAt <= RingStreak.Window then
		steps = math.min(steps + 1, RingStreak.Cap)
	else
		steps = 0
	end
	lastAt = t
	return RingStreak.Step ^ steps
end

-- (tests) the streak now: steps over the base and the last pass's time; reset(): no streak
function RingStreak.state(): (number, number)
	return steps, lastAt
end

function RingStreak.reset()
	steps, lastAt = 0, -math.huge
end

return RingStreak
