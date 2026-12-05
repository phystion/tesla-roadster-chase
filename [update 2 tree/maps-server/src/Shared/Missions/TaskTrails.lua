--!strict
-- TaskTrails (2026-11-07, the arcs agent): the task arrows' data; Controllers/TaskTrailController draws them. The user, play
-- testing: "i dont see ground arrows from car to the 1st spot in parkour", "for skyline too add arrows on ground up building
-- too to the 1st jump location", then "the arrows you put are not what im talking about not random decals on ground for
-- everyone to see. Arrows you get only when you get the task -> moving constantly and it should be on surfaces only starting
-- from your car ending to that location".
--   Parkours[id]: what arms its trail: `missions` (that quest running) and / or `people` (a ping on one of them: THE BOSS /
--   SKYE, whose quests start on the Sky Deck at the top of SKYLINE's climb); `lead`: the way onto it from a road, key
--   points on the surfaces in order: the first a car reaches from the road network (or straight), each next one reached
--   along a straight stretch of the kind it names: "ground" (on the ground or a road: the surface under it is found),
--   "ramp" (up a ramp's slope), "wall" (up or down a wall face; `n` = the face's normal, out of the wall) or "top" (across a
--   roof, a deck, a wall's top). Measured in the main place on 2026-11-07 (rays at the real faces;
--   backups/2026-11-07-task-trails/tools/trail_check.lua checks every point lies on its surface and nothing a car hits
--   stands on a ground stretch): a start that moves needs its points measured again. Its course (no trail on it) is
--   Places.Courses[id] / Places.Climbs[id]'s pads (the same id).
--   Look (2026-11-07 "make the ground arrow not stutter when i move make it more smmooth and make it come from my car to
--   ground", then "its having 2 pathways which is weird that also dont align well": ONE line): Size studs a chevron, Spacing
--   between them, gliding Speed studs/s toward the target, Ahead studs of them from the car, Lift over the surface; fading
--   in over FadeIn at the car, out over FadeOut at the far end and FadeEnd at the first spot; Grid: studs between the way's
--   surface points (found once each, an arrow between two of them on their line; at a corner or over a Step it is found
--   exactly); FadeRate: the most an arrow's own visibility changes a second (no car speed makes one pop); Relay s between
--   lays of the way (a new one taken only where it differs: its old own part out in at most CrossOut s, then the new in over
--   Cross s, also the trail's own fade in; at once when the body is OffTail flat off it); Track: studs/s the body's place on
--   the way may run on beyond its own move (round a corner's inside); Direct: a lead point this close (flat) is driven to
--   straight when nothing stands between, OnLead: the body this close to the lead (flat, Up in height) is on it already (up
--   a ramp or a wall), Reach: at its first spot (none), Near: a ping this close to a person counts as on them. The near
--   part (from the car onto the way, the same lattice): HeadLen long or MergeK x how far off the way the car is, at most
--   MergeMax (eased by MergeRate studs/s); in the air over DropMin a drop from the car (faded in over DropFade more, its
--   length eased by DropRate studs/s). On the course: PadGrow round a pad's top, up to PadUp over it; in the air = AirUp
--   over the surface under the body, over the pads' area (+ CourseMargin) at their height (the lowest pad's top - 2).
local V3 = Vector3.new

local TaskTrails = {}

TaskTrails.Look = {
	Size = 9, Spacing = 11, Speed = 22, Ahead = 420, Lift = 0.25, -- (Lift: 0.15 over the platform arrows' decals, 0.1 off their surfaces: no z-fighting where they meet)
	FadeIn = 1, FadeOut = 50, FadeEnd = 6, Grid = 1.5, Step = 3, Relay = 0.8, Cross = 0.45, CrossOut = 0.3, OffTail = 20, Track = 30,
	Direct = 220, OnLead = 16, Up = 8, Reach = 14, Near = 30,
	HeadLen = 13, MergeK = 1.5, MergeMax = 24, MergeRate = 40, DropMin = 5, DropFade = 3, DropRate = 40,
	PadGrow = 4, PadUp = 8, AirUp = 4.5, CourseMargin = 20,
	FadeRate = 16, Pool = 56, Image = "rbxassetid://137390522097209", -- (NC_TRC_Decal_Arrow: the platforms' cyan chevron)
}

TaskTrails.Parkours = {
	-- FIRST FLIGHT (ROSA): the field south of the Home lot on the ramp's line (x -38), up the ramp onto P1
	course_firstflight = {
		missions = { "firstflight" },
		lead = {
			{ p = V3(-38, 0.11, 612), k = "ground" },
			{ p = V3(-38, -0.19, 652.17), k = "ground" }, -- (where the ramp comes out of the field)
			{ p = V3(-38, 7, 686), k = "ramp" }, -- (P1's back edge)
			{ p = V3(-38, 7, 700), k = "top" }, -- (P1's middle: the first platform)
		},
	},
	-- THE ENGINEER (VIX -> NOVA): the StuntPark plaza on the ground ramp's line, up it onto P1
	climb_nova = {
		missions = { "meetnova" },
		lead = {
			{ p = V3(685.61, 0.2, 594.15), k = "ground" },
			{ p = V3(692.3, 0.2, 670.73), k = "ground" }, -- (where the ramp comes out of the plaza)
			{ p = V3(697.88, 13.8, 734.47), k = "ramp" }, -- (P1's back edge)
			{ p = V3(699.45, 13.8, 752.41), k = "top" }, -- (P1's middle)
		},
	},
	-- SKYLINE (JUNO), and the way up to THE BOSS / SKYE: Grand Avenue, its sidewalk, up Uptown K's flat east wall (x 857.312;
	-- its top band from 233.4 is 0.7 proud, x 858.0), across the cap (240.09) to its west edge, toward the first jump (S1)
	course_skyline = {
		missions = { "skyline" }, people = { "boss", "skye" },
		lead = {
			{ p = V3(905, 0.4, -505), k = "ground" },
			{ p = V3(866, 0.9, -505), k = "ground" },
			{ p = V3(859, 0.85, -505), k = "ground" },
			{ p = V3(857.43, 0.85, -505), k = "ground" }, -- (the wall's foot, just off its face)
			{ p = V3(857.312, 233.2, -505), k = "wall", n = V3(1, 0, 0) },
			{ p = V3(858, 233.6, -505), k = "wall", n = V3(1, 0, 0) },
			{ p = V3(858, 239.9, -505), k = "wall", n = V3(1, 0, 0) },
			{ p = V3(857.6, 240.09, -505), k = "top" },
			{ p = V3(814, 240.09, -511.3), k = "top" }, -- (the cap's west edge, x 812.72: the jump to S1)
		},
	},
	-- CRUSHER (BIG RAY): the dirt road outside the yard's west gate, through it, east of the power pole (x -494, z -920) and of
	-- BIG RAY's bench (the gap between the pole and the yard's barrier, x -502, is narrower than a car), to z -980, east along
	-- it to W3's west wall (x -390.0 up to 22.0, then the roof's lip, x -391.0, to its top 23.2), onto W3's roof
	course_yard = {
		missions = { "yard" },
		lead = {
			{ p = V3(-520, 0.4, -900), k = "ground" },
			{ p = V3(-503, 0.36, -900), k = "ground" }, -- (the gate)
			{ p = V3(-486, 0.36, -908), k = "ground" },
			{ p = V3(-480, 0.36, -930), k = "ground" },
			{ p = V3(-472, 0.36, -960), k = "ground" },
			{ p = V3(-468, 0.36, -980), k = "ground" },
			{ p = V3(-390.12, 0.36, -980), k = "ground" }, -- (the wall's foot, just off its face)
			{ p = V3(-390, 21.9, -980), k = "wall", n = V3(-1, 0, 0) },
			{ p = V3(-391, 22.1, -980), k = "wall", n = V3(-1, 0, 0) },
			{ p = V3(-391, 23, -980), k = "wall", n = V3(-1, 0, 0) },
			{ p = V3(-390.7, 23.2, -980), k = "top" },
			{ p = V3(-371, 23.2, -980), k = "top" }, -- (W3's roof: the first pad)
		},
	},
	-- FRESH CATCH (MARV -> IRIS): the coast road, over its barrier (3.64 high: there is no drivable way onto this beach; the
	-- quest is a flight anyway), the beach on the jetty's line (x 2991), the dip in front of the jetty, up its face (3.9) onto
	-- it, along it to the Jetty pad
	climb_iris = {
		missions = { "freshcatch" },
		lead = {
			{ p = V3(2991, 0.4, 2172), k = "ground" },
			{ p = V3(2991, 0.4, 2182.8), k = "ground" },
			{ p = V3(2991, 3.44, 2183.026), k = "wall", n = V3(0, 0, -1) },
			{ p = V3(2991, 3.64, 2183.3), k = "top" },
			{ p = V3(2991, 3.64, 2184.75), k = "top" },
			{ p = V3(2991, 3.44, 2185.026), k = "top" },
			{ p = V3(2991, -0.05, 2185.026), k = "wall", n = V3(0, 0, 1) }, -- (down the barrier's beach side)
			{ p = V3(2991, -0.26, 2186.5), k = "ground" },
			{ p = V3(2991, -0.19, 2288), k = "ground" },
			{ p = V3(2991, -3.2, 2297), k = "ground" }, -- (down into the dip in front of the jetty)
			{ p = V3(2991, -3.2, 2322.7), k = "ground" },
			{ p = V3(2991, 0.5, 2323.014), k = "wall", n = V3(0, 0, -1) }, -- (the jetty's face)
			{ p = V3(2991, 0.7, 2323.4), k = "top" },
			{ p = V3(2990, 0.7, 2470), k = "top" }, -- (the Jetty pad: the first pad)
		},
	},
}

return TaskTrails
