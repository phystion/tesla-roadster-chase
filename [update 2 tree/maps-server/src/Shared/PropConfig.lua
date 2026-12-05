--!strict
--[[
	PropConfig (props agent): breakable roadside props, shared by PropService (server) and
	PropController (client). The map pass build/map/breakables.lua tags each prop
	"Breakable" with Kind, Base, HitRadius, CoreTop and Height attributes.

	A car at MinSpeed or faster (studs/s, horizontal) that is about to touch a prop's core
	(a tree: anywhere on its trunk and branches, or its leaves from the air: Crown below)
	snaps it at its base: the prop topples in the car's direction (or, for Fling kinds,
	flies off), the car loses SpeedLoss of its speed (at most MaxLoss studs/s, far below the
	A-Chassis crash threshold, so no crash sound and no wreck), and every player sees it
	fall. Slower hits are ordinary collisions (a bump). Fallen props fade after FallenLife;
	the original stands again RespawnAfter seconds after the hit, once no car or character
	is within RespawnClear studs of it.

	Kinds:
	  Fall    topples about its base: Push = initial tip speed as a share of the car's
	          speed, Rest = angle it ends at (degrees from upright), Slide = how far the snapped
	          base skids (studs per 100 studs/s), Bounce = rebound share when it lands
	  Fling   light props (fences, crates, barrels, gate arms) thrown ahead of the car with
	          Lift (studs/s up) and Throw (share of the car's speed), spinning
	  Size    "Big" | "Small": which hit sound in Sounds it plays; Thud = play the landing
	          thud; Bump = how hard the driver's car is jolted (PropConfig.Bump)
]]

local PropConfig = {}

PropConfig.Tag = "Breakable"
PropConfig.MinSpeed = 25 -- studs/s; slower hits just bump
-- BOOST breaks a prop at any speed (2026-10-31, user: "boosting while against a breakable object should
-- break and let car go through"): with BOOST on, the hit test also reaches Reach studs past the nose (a car
-- pushing against a prop barely moves), and the prop is thrown as if hit at Speed or faster
PropConfig.Boost = { Reach = 3, Speed = 40 }
PropConfig.Lookahead = 0.12 -- seconds of travel checked ahead (the prop goes before the car touches it)
PropConfig.CarHalfWidth = 3.4 -- fallback footprint when the car model has no size yet
PropConfig.CarHalfLength = 7.5
-- Tree tops (2026-11-07, user: "make it so if you hit the top of the tree when fast enough its like hitting the
-- bottom . since right now hitting top of tree it may fall sometimes not, but it hits the players car"): the trunk
-- test above only knew the trunk at bumper height, but a Tree1's trunk mesh carries solid branches up to 17 studs
-- out (a big pine's: 5-11 out, 18-30 up) and a Tree3's trunk thickens to 3 near the top, so a car flying into a top
-- struck them before the trunk test saw the tree (or it never did), and the server refused a report from higher
-- than CoreTop + 8. Now a tree is also hit in its crown, from the foot its Crown attribute gives (6 over Base) up:
-- the part of the car box (CarHalfHeight up and down, its climb / fall over the look-ahead too) above that meeting
-- the trunk / branches' own collision geometry, or, while the car is off the ground (DriveController's height
-- >= Crown.AirMin: a jump, FLY), the leaves' outline (build/map/breakables.lua measures it, ring by ring); it breaks
-- exactly as a trunk hit does. A car on the ground brushing low leaves, and every slower hit: as before.
PropConfig.CarHalfHeight = 2.4 -- the Roadster's colliding parts reach 2.43 below the chassis' centre, 2.15 above
PropConfig.Crown = { AirMin = 3 } -- studs over the ground under the car: from here the leaves count
PropConfig.CellSize = 64 -- spatial grid cell (studs)

PropConfig.FallenLife = 20 -- seconds a fallen prop lies there
PropConfig.FadeTime = 1.5
PropConfig.RespawnAfter = 60 -- seconds after the hit
PropConfig.RespawnClear = 60 -- studs: no car or character this close when it stands up again
PropConfig.MaxActive = 40 -- fallen props animated at once per client (oldest fade early)

-- Server checks on a client's BreakProp report (lag-tolerant)
PropConfig.Server = {
	SpeedFactor = 0.5, -- server-seen speed must be >= MinSpeed x this
	Reach = 14, -- studs: car within core radius + half length + this ...
	ReachPerSpeed = 0.35, -- ... + speed x this (latency)
	Budget = 10, -- breaks per player ...
	BudgetWindow = 3, -- ... per this many seconds
	PoliceTick = 0, -- 0 = every Heartbeat for server-owned cars (AI police)
}

PropConfig.Kinds = {
	Tree = { Mode = "Fall", SpeedLoss = 0.15, MaxLoss = 15, Bump = 1, Push = 0.45, Rest = 84, Slide = 2.5, Bounce = 0.18, Size = "Big", Thud = true, Leaves = true },
	Lamp = { Mode = "Fall", SpeedLoss = 0.1, MaxLoss = 11, Bump = 0.75, Push = 0.6, Rest = 88, Slide = 4, Bounce = 0.25, Size = "Big", Thud = true },
	Pole = { Mode = "Fall", SpeedLoss = 0.12, MaxLoss = 13, Bump = 0.85, Push = 0.5, Rest = 87, Slide = 3, Bounce = 0.2, Size = "Big", Thud = true },
	Bench = { Mode = "Fall", SpeedLoss = 0.07, MaxLoss = 8, Bump = 0.6, Push = 1.4, Rest = 90, Slide = 14, Bounce = 0.3, Size = "Small", Thud = false },
	-- beach umbrellas: light, they tip over fast and skid a long way, barely slow the car
	Umbrella = { Mode = "Fall", SpeedLoss = 0.02, MaxLoss = 2, Bump = 0.2, Push = 2.2, Rest = 100, Slide = 24, Bounce = 0.35, Size = "Small", Thud = false },
	Fence = { Mode = "Fling", SpeedLoss = 0.04, MaxLoss = 4, Bump = 0.35, Lift = 18, Throw = 0.9, Size = "Small" },
	Crate = { Mode = "Fling", SpeedLoss = 0.04, MaxLoss = 4, Bump = 0.35, Lift = 22, Throw = 1.0, Size = "Small" },
	Cone = { Mode = "Fling", SpeedLoss = 0.02, MaxLoss = 2, Bump = 0.2, Lift = 26, Throw = 1.1, Size = "Small" },
	GateArm = { Mode = "Fling", SpeedLoss = 0.02, MaxLoss = 2, Bump = 0.2, Lift = 14, Throw = 0.8, Size = "Small" },
	-- street furniture (build/map/streetfurniture.lua; user: "add signs to streets too and
	-- traffic lights"): mast-arm traffic lights, stop / speed-limit signs, green guide signs.
	-- Size "Big" = the lamp posts' crash sound (user: "use for stop signs , signs and traffic
	-- lights same sfx as lights crash since they are similar material")
	Signal = { Mode = "Fall", SpeedLoss = 0.1, MaxLoss = 11, Bump = 0.75, Push = 0.55, Rest = 88, Slide = 3, Bounce = 0.2, Size = "Big", Thud = true },
	Sign = { Mode = "Fall", SpeedLoss = 0.05, MaxLoss = 5, Bump = 0.4, Push = 1.1, Rest = 89, Slide = 6, Bounce = 0.25, Size = "Big", Thud = false },
	GuideSign = { Mode = "Fall", SpeedLoss = 0.1, MaxLoss = 11, Bump = 0.75, Push = 0.5, Rest = 88, Slide = 2, Bounce = 0.15, Size = "Big", Thud = true },
}
PropConfig.DefaultKind = "Crate"
-- Fling kinds are non-colliding props: they fly at a lower speed too
PropConfig.FlingMinSpeed = 10

-- The jolt a breaking hit gives the driver's car (scaled by the kind's Bump), on top of
-- SpeedLoss: a hop, a nudge away from the prop's side, a little nose-up pitch, and a short
-- camera shake. The whole change in one frame stays under MaxFrameDv, below the chassis'
-- crash threshold (DriveConfig Crash.ImpactMin 22), so only the prop sound plays.
PropConfig.Bump = {
	Up = 5, -- studs/s added upward on the chassis
	Side = 2, -- studs/s away from the side the prop stood on
	Pitch = 0.6, -- rad/s nose-up
	MaxFrameDv = 18, -- studs/s: total speed change from props in one frame
	Shake = 0.32, -- studs of camera shake at Bump 1
	ShakeTime = 0.3,
}

-- Hit sounds, picked by the user (2026-10-20): one for big props, one for small ones (each
-- Kind's Size above). Plain public SoundEffect audio (diman's group, "My summer car car
-- smash/hit 4" and "hit 3"); both checked to load in a Studio play test. Played at the prop
-- on every client that sees it fall, so other players hear it too.
PropConfig.Sounds = {
	Big = { id = "rbxassetid://129851957455210", volume = 0.9, pitch = { 0.92, 1.06 } },
	Small = { id = "rbxassetid://133560402752369", volume = 0.75, pitch = { 0.94, 1.1 } },
	Thud = { id = "rbxassetid://9113524242", volume = 0.6, pitch = { 0.55, 0.7 } }, -- where a big prop lands (Pro Sound Effects "Body Impact 3", pitched down)
	MaxDistance = 260,
}

-- Dust (built-in particle texture) and wood/metal chips
PropConfig.Fx = {
	Dust = Color3.fromRGB(150, 138, 120),
	DustCount = 14,
	Chips = 5, -- small debris pieces per break (phones: halved)
	ChipLife = 1.6,
}

return PropConfig
