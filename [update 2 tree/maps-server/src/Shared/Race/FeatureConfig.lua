--!strict
-- Race/FeatureConfig (sky agent, races local copy 2026-11-06; tracks2 the same day: pushes, boost effects, gate
-- height, no catch pads): the numbers of the race track features and the functions derived from them. Read by
-- TrackKit (geometry defaults, gate boxes) and by Controllers/RaceFeatureController (the effects on the local
-- player's own car).
--
-- Feature effects (each client, its OWN car only, for anyone who drives in; tags RaceHoop / RaceFloat / RaceBoost):
--   HOOP   a ring standing over the road / a gap (on ground tracks a road ring spans the whole road): passing
--          through it (the chassis crosses the ring's plane inside the inner radius + Margin) speeds the car up by
--          Add studs/s along its own travel, spread over Time seconds (a one-frame velocity kick reads as a crash:
--          AChassis/Arcade compares every frame's velocity with the last and plays a crash sound past
--          DriveConfig.AChassis.Crash.ImpactMin 22 studs/s, a wreck past Crash.WreckSpeed 60). At 60 fps that is
--          Add / Time / 60 = 2 studs/s a frame. Every boost plays FeatureConfig.Effects (two layered sounds, a
--          kick of the view's field of view, speed lines, a trail from the car, the ring / pad flashing).
--   BOOST  a pad on the road: the same kind of push along the pad, the way the car drives over it: moving within
--          Boost.MaxAngle of its arrow = along the arrow, within it of the reverse = along the reverse (2026-11-07, user:
--          "boosts shoud work driving either direction on them"); crossing it more sideways, or standing still = nothing.
--   FLOAT  an anti-gravity box ("floating"): inside it the car's gravity drops to Float.Gravity of normal,
--          plus the zone's own lift (studs/s^2 upward, attribute Lift), never rising faster than MaxRise.
-- Every push stops at the car's TopSpeed attribute x (1 + CapBonus), so it always stays inside the server's
-- movement sanity limit (VehicleService "moved implausibly": TopSpeed x (1 + Boost.TopSpeedBonus 0.35) x
-- Sanity.SpeedSlack 1.45 + Sanity.SpeedExtra 70 studs/s, averaged over 1 s). FeatureConfig.sanityLimit
-- mirrors that formula for the checks; FeatureConfig.cap is the push ceiling.

local Shared = script.Parent.Parent
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local Tune = require(Shared:WaitForChild("AChassis"):WaitForChild("Tune"))

local FeatureConfig = {}

-- the gravity the car feels (AChassis Tune.GravComp 90; workspace.Gravity is compensated per part)
FeatureConfig.Gravity = if Tune.GravComp > 0 then Tune.GravComp else workspace.Gravity

-- Pushes (2026-11-06 tracks2, user: "rings should give a boost"): 60 studs/s over 0.5 s = 120 studs/s^2, 2 studs/s a
-- frame at 60 fps (8 at 15 fps: still far under Arcade's ImpactMin 22). The cap went from TopSpeed x 1.5 to x 1.85: with
-- BOOST on (TopSpeed x 1.35) the old cap left a ring only +0.15 x TopSpeed (+18 studs/s on a stock car), now +0.5 x. The
-- cap stays under VehicleService's 1 s average limit (TopSpeed x 1.35 x 1.45 + 70): stock 222 vs 305, maxed (180) 333 vs
-- 422, the Aurora engine (191) 353 vs 444.
FeatureConfig.Hoop = {
	Add = 60, -- studs/s added along the car's travel
	Time = 0.5, -- s the push is spread over
	CapBonus = 0.85, -- never pushed past TopSpeed x (1 + this)
	Margin = 2, -- studs outside the inner radius that still count as through
	Cooldown = 1.2, -- s before the same ring kicks the same car again
	Radius = 14, -- default inner radius (SPEC: >= 10)
	Tube = 1.6, -- ring thickness (studs)
	Segments = 12, -- at least this many segments (a big ring gets one per SegmentLen studs of its circle)
	SegmentLen = 7,
}

FeatureConfig.Boost = {
	Add = 60,
	Time = 0.5,
	CapBonus = 0.85,
	Cooldown = 0.7,
	Height = 7, -- the pad counts this far above its surface (the chassis rides ~2 over the road)
	Length = 26, -- default pad size (studs)
	Width = 12,
	-- degrees off the pad's axis, either way: a car moving (1+ studs/s) within this of the arrow is pushed along it, within
	-- this of the reverse arrow along the reverse; more sideways, or standing still, nothing (a plate's attribute MaxAngle
	-- overrides it)
	MaxAngle = 60,
}

-- What a ring or pad boost looks and sounds like on the car that took it (Controllers/RaceFeatureController, own car only,
-- 2026-11-06 tracks2, user: "boost vfx in general needs to be imrpvoed same with sfx. use sfx "123796710194563" use sfx
-- "138976303209671" layered too for each boost"). Both sounds play together on every boost, through the SFX group.
-- Levels by measurement (tools/tracks2_audio.lua, A-weighted, 170 ms windows): "Whoosh Swinging Sound" 123796710194563
-- 0.59 s, loudest -19.1 dBA at 0.2 s (mostly under 300 Hz); "petal_get" 138976303209671 0.96 s, loudest -23.9 dBA at the
-- start (a mid / high chime). At 1.9 and 2.6 the pair's loudest window is -13.5 dBA (body -16.4 over 0.3 s): between the
-- whoosh it replaces (9126229255 at 0.9: -12.3 / -15.3) and the car's own FLY ignition (112954561712691 at 0.9, x0.75:
-- -15.2 / -18.0).
FeatureConfig.Effects = {
	Sounds = {
		{ id = "rbxassetid://123796710194563", volume = 1.9 }, -- Whoosh Swinging Sound (CuteKiwi_onRoblox)
		{ id = "rbxassetid://138976303209671", volume = 2.6 }, -- petal_get (Heroes of Avalice)
	},
	Pitch = { Hoop = 1.0, Boost = 0.94 }, -- a pad a touch lower than a ring
	Fov = 7, -- degrees added to the view at the kick's peak (eased in over FovIn, out over FovOut)
	FovIn = 0.07,
	FovOut = 0.55,
	FovMax = 112, -- never past this field of view
	Streaks = 18, -- speed lines on screen (pooled frames)
	StreakTime = 0.5, -- s a burst of lines lasts
	FlashTime = 0.35, -- s the screen edges glow
	TrailTime = 0.65, -- s the car's boost trail runs (the push's length + a little)
	RingFlash = 0.45, -- s the ring / pad flashes bright after a car went through
	Color = Color3.fromRGB(95, 227, 255), -- the tracks' cyan (Geo.Cyan)
	Hot = Color3.fromRGB(235, 250, 255),
}

FeatureConfig.Float = {
	Gravity = 0.3, -- share of the car's gravity left inside a float zone
	MaxRise = 30, -- studs/s: the zone's lift never pushes a car up faster than this
	Ease = 0.2, -- s: the anti-gravity eases in / out (no step in the car's acceleration)
	Height = 50, -- default zone height over the road
}

-- Checkpoint boxes (the server checks them by maths). Every race allows FLY now (2026-11-06), so a car flying low over a
-- city road must still pass a ground gate: ground boxes reach Height 60 over the road (the drawn arch stays ArchHeight
-- 24: the box is counting only). Sky gates SkyHeight 46. A checkpoint's optional `arch` = { w, x, h, base, yl, yr, none }
-- is what is DRAWN (TrackKit/Pieces): its width (pylon to pylon), its centre off cf along cf's RightVector, the beam's
-- height, how far under cf the pylons start, where the left / right pylon's foot stands (height off cf: on a banked
-- corner, a kerb, a barrier top or a lower verge) and none = draw nothing (a jump whose own big ring marks it); on a
-- Hoop-style gate { r, cy } = the ring's radius and centre height. Without it the arch spans the box.
FeatureConfig.Gate = {
	Extra = 6, -- road width + this = the gate's width
	Height = 60,
	SkyHeight = 46,
	Depth = 10,
	Respawn = 14, -- studs past the gate where a respawn puts the car (on the road surface)
	ArchHeight = 24, -- the drawn arch (visual only)
}

-- Sky tracks without catch pads (2026-11-06, user: "under the race why is there a random floor thats so weird", then
-- "Remove them"): a sky track's killY = its lowest road minus this (the backstop; RaceReferee's off-route rule already
-- sends a car that drops 8 studs under the road back at once).
FeatureConfig.SkyKillBelow = 100

-- Sky catch pads: big flat platforms under the track. NOT BUILT since 2026-11-06 (see SkyKillBelow); TrackKit/Catch and
-- TrackKit.padsFor still compute them for tools.
FeatureConfig.Catch = {
	Drop = 60, -- pad top this far below the lowest road within Reach (deep enough to read as a separate layer)
	Cell = 40, -- pad grid (studs)
	Level = 20, -- pad heights are multiples of this (fewer levels = fewer, bigger pads)
	Reach = 380, -- studs: road this far away still sets a pad's level
	Above = 22, -- the catch box reaches this high over the pad top...
	Below = 6, -- ...and this far under it (a car hitting a pad's edge is still inside)
	Thickness = 2,
	KillBelow = 40, -- killY = the lowest pad top minus this
	-- the falls the pads must catch (TrackKit/Catch): speeds (studs/s) x headings off the road (deg). Faster or
	-- wider flights (a maxed car at full BOOST launching itself off a corner) fall past the pads to killY, which
	-- puts them back the same way a second later; padding those too joined the pads into one slab under the
	-- whole circuit (2026-11-06 preview), and the roads must read as floating.
	Speeds = { 30, 70, 110, 150, 190 },
	Angles = { 0, 10, 20 },
	PopSpeed = 30, -- a FLY press on the edge (DriveConfig.AChassis.Jump.Speed) ...
	PopMaxSpeed = 110, -- ... modelled up to this speed
}

-- the push ceiling for a car with this top speed (studs/s)
function FeatureConfig.cap(topSpeed: number, bonus: number): number
	return topSpeed * (1 + bonus)
end

-- VehicleService's horizontal speed limit for a car with this top speed (DriveConfig.Sanity), for checks
function FeatureConfig.sanityLimit(topSpeed: number): number
	local S = DriveConfig.Sanity
	return topSpeed * (1 + DriveConfig.AChassis.Boost.TopSpeedBonus) * S.SpeedSlack + S.SpeedExtra
end

return FeatureConfig
