--!strict
-- ContentConfig (CONTENT PLACE ONLY: Content_place.rbxl, never src/ or the live game): the numbers
-- of the content bot, shared by ContentBotServer and the ContentBot client.
-- User (2026-10-29): "put me in the passenger, and then have a bot that plays the game extremely
-- well weaving through ... jump over cars when needed, backflips are the coolest for a car in front
-- ... and side flipps too for cards on side. Also add option to add another car in front that we can
-- follow. And adjust the car looks, but default color with wing is best option. And no trail,
-- underglow etc".
-- Lives in ReplicatedStorage.ContentBot (folder) of the content place; source in content\ on disk.
local ContentConfig = {}

-- The bot car's look: every slot at its default (Liquid Silver paint, no glow, no trail, stock rims /
-- tint / doors / cabin, the Stock engine's sound) except the wing. Applied as car attributes only:
-- the profile's equipped loadout is never touched.
-- Track = the wing in the car's own body paint (CosmeticFxController), so white / silver like the car
-- (user: "the wing should be white/same color as roadster"); Carbon / Gold / Sport have their own finish.
ContentConfig.Look = { Wing = "Track" }

-- Performance while the bot drives (Config.stats with these levels; the engine here only counts for
-- its top speed / accel, the sound stays the look's Stock): every upgrade = 180 studs/s (162 MPH),
-- 243 with BOOST. The panel's speed button switches back to the profile's own stats.
ContentConfig.MaxLevels = { Speed = 5, Handling = 5, Boost = 5 }
ContentConfig.MaxEngine = "Hyper"
-- ... nil = the upgrades' own top speed (every upgrade: 180 studs/s, 243 with BOOST). (200 for a while,
-- user: "make car go much faster", then with the car pulled along its line: "the car is moving way
-- too fast now".)
ContentConfig.TopSpeed = nil :: number?
-- The bot's own pace (studs/s): cruising, and BOOST bursts. Traffic does ~70-95.
ContentConfig.CruiseSpeed = 165
ContentConfig.BoostSpeed = 205

-- The visible driver (posed at the yoke by DriverPoseController, seen from the passenger seat in first
-- person; every seated body is hidden from outside the car). Colours only, no catalog assets.
ContentConfig.Driver = {
	Skin = Color3.fromRGB(198, 140, 104),
	Top = Color3.fromRGB(30, 32, 37), -- black jacket
	Legs = Color3.fromRGB(44, 54, 74), -- dark denim
	UserId = nil :: number?, -- a real avatar instead (Players:GetHumanoidDescriptionFromUserId)
}

-- The lead car (a second Roadster rig that exists only on the recording client): owner id on its
-- Owner attribute (no such player: CarVisualController draws it without a name plate).
ContentConfig.LeadOwner = -4242
-- studs between the lead car's tail and your car's nose (user: "car in front needs to be much closer to
-- my car"; was 42): the bot's lead and LEAD's
ContentConfig.LeadGap = 14
ContentConfig.LeadSpeedShare = 0.85 -- the lead never plans past this share of BOOST's top speed

-- The car in front (LEAD: LeadDrive while you record, Takes in PLAY): right in front of you on your own
-- route (user: "for the lead the car needs to pretty much always be directly in front of your car, and do
-- the same route. maybe not same exact 1;1 movement but same route and he does turns first too"): LeadGap
-- studs ahead of you bumper to bumper along your path (live: the path you're on now; PLAY: the path you
-- drove, so it takes every turn first). (Until 2026-10-29 evening it was a car of its own on the Ring, in
-- a clear lane, weaving its own way: ContentConfig.LeadDrive.)
ContentConfig.LeadPath = {
	-- its own pace and line, not yours 1:1: the gap swells and shrinks by GapVar studs, and it drives up to
	-- SideVar studs to either side of your line (two slow waves each, these periods in s)
	GapVar = 5,
	GapPeriod = 7,
	SideVar = 1,
	SidePeriod = 5.5,
	-- where a traffic car would be in its way it closes up on you, down to MinGap studs bumper to bumper
	-- (Margin studs of room round its box)
	MinGap = 3,
	Margin = 1,
	-- live only: your turn rate smoothed at TurnEase /s, its path's sharpest bend (1/studs), how fast its
	-- gap may change (studs/s)
	TurnEase = 8,
	MaxCurve = 1 / 20,
	GapRate = 60,
}

-- AUTO (AutoWeave): your car drives itself through traffic on the Ring while you sit at the wheel (user:
-- "could you add an auto weave where like you try to stay in the middle and then just small adjustments
-- 1 lane over depending on where the car is in front. and then 2 if theres 2 cars over").
-- PLANNED, not reactive (WeavePlan, its own numbers in WeavePlan.P; user: "can you like hack the game so
-- you have more context too like have full context of the road ... rather than being reactive"): traffic
-- is deterministic, so every PlanEvery s it knows where every car near you will be over the next 4 s and
-- picks the lane timeline + speed through them: the fastest speed with a clear path (user: "typically
-- dont break go faster"), one lane over in ~0.6 s, two in ~0.9 (user: "car needs to turn faster"), early
-- and with room (user: "you are turning so late that you are hitting a different car"). (The reactive
-- version before it, 59 s on the Ring: 11 hits, braking 42 % of the time, median 75 studs/s: stuck 25 s
-- behind one car with the next lanes never quite free.)
ContentConfig.AutoWeave = {
	Home = 2, -- the lane it keeps to (1 by the yellow line, 2 the middle, 3 by the wall)
	Speed = nil :: number?, -- studs/s it lifts off the gas over (nil: the car's own top speed)
	-- where in each lane it drives (d, studs right of the yellow line); traffic's lanes are at 5.5 / 16.5 /
	-- 27.5, the sound walls at 32-33 (at 25 a car passing one in the middle lane came within its margin)
	LaneD = { 6, 16.5, 26 },
	PlanEvery = 0.1, -- s between plans (and traffic samples)
	-- other cars (police patrols, other players: workspace.Cars, not in Traffic's plan; it ran into
	-- patrolling cops it never saw): straight on at their speed, their box this big (half width / length)
	OtherHW = 4.2,
	OtherHL = 9.5,
	-- off its planned line by this much (studs, studs/s sideways): plan again from where the car is
	Track = 3,
	TrackV = 40, -- (12 dropped the line at the start of every move: the car always lags its sideways speed a little)
	-- Steering along the planned line (user: "you can even adjust the movement keep it somewhat same but
	-- like obviously you can adjust it so you have better more accurate movement then regular person"):
	-- where the line will be Lag s on, the sideways speed that gets there (SideGain per stud off it, at most
	-- SideSpeedMax or SideShare of its speed), the heading for that speed (HeadGain per radian), the line's
	-- own turn fed forward (TurnFeed, read FeedLead s ahead: the wheels take a moment to bite), damped by
	-- the turn it already has beyond the road's bend (YawDamp per rad/s)
	Lag = 0.2,
	FeedLead = 0.12,
	SideGain = 3.5,
	SideSpeedMax = 55,
	SideShare = 0.32,
	HeadGain = 4.5,
	TurnFeed = 1,
	YawDamp = 0.45,
	SteerMax = 1,
	-- ... and hands more accurate than a player's (same quote): on top of the steering, the car's sideways
	-- speed and heading are nudged toward the line's (AssistGain per stud off it), at most AssistLat
	-- studs/s^2 sideways and AssistYaw rad/s^2 of turn (AssistHead per radian of heading off it). Steering
	-- alone lagged the line ~0.15 s; at the end of a quick move its counter-steer saturated and the car slid
	-- 3-4 studs past the lane into the next one's car.
	Assist = true,
	AssistGain = 3,
	AssistLat = 120,
	AssistHead = 6,
	AssistYaw = 6,
	-- Both sides (user: "dont always go to the right lane sometimes go to left if theres 2 options"): each
	-- pass it would rather go one way, at random; a move the other way costs this much more (a lane change
	-- costs WeavePlan.P.W_CHANGE 2), so a close call goes either way and a clearly better side still wins
	SideBias = 0.8,
	-- Flips (user: "if there are 3 cars do a back flip over you can even adjust jump height if its
	-- easier"; Planner.backFlip: the push that puts the car over the other at the top of the hop, flight
	-- and landing in a lane checked; Arcade.flip): three cars side by side (within WallSpread studs along
	-- the road, the nearest in each lane within WallReach) = a back flip over the one in its lane; while it
	-- will fit when it gets there (pushed FlipPushAim studs/s forward at the top) it holds its lane and
	-- speed, no braking for the wall. Space = a flip now (user: "make it so i can jump over cars when i
	-- want too and the auto doesnt turn off and it properly stays within lines still too"): back over the
	-- car ahead or side over one beside, kept JumpWait s until a car is in reach (it keeps its lane
	-- meanwhile). Not FLY's own over-flip: it picks the car needing the least push, once an oncoming one,
	-- and landed across the road. (A flip for variety every 7-14 s was tried for a few minutes; user: "i
	-- meant dont always go to the right lane".)
	Flip = true,
	FlipHop = 68, -- studs/s up (~26 studs high, 1.5 s in the air; FLY's over-flip: 55, ~17 studs)
	FlipMinSpeed = 45,
	-- s of clear road it needs after touching down (Planner's 1.1: in a slow pack never true; the plan
	-- steers / brakes from the moment it lands)
	FlipAfter = 0.6,
	FlipCooldown = 2.5, -- s between wall flips
	SideFlipShare = 0.4, -- Space: a side flip when both kinds fit
	WallReach = 450,
	WallSpread = 45,
	FlipPushAim = 10,
	WallApproach = 40, -- studs/s faster than the wall it drives up to it (it can still stop short of it)
	JumpWait = 2.5,
	-- Bends (user: "need to get better at big turns ... and accelarate more"): full throttle through them;
	-- BOOST only where the road ahead (BoostLook s) is straight enough for BOOST's speed at CornerAccel
	-- (BOOSTing into a bend at 236 studs/s it slid wide into the next lane); only far past what the car's
	-- grip holds (LiftAccel) less gas, and past that + BendBrakeOver a light brake
	CornerAccel = 260, -- studs/s^2 sideways: BOOST's limit (the plan also holds every speed to the bend's)
	LiftAccel = 260, -- studs/s^2 sideways: past sqrt(this / curvature) it eases off the gas
	BendThrottle = 0.4,
	BendBrakeOver = 15,
	BendBrake = -0.35,
	BoostLook = 2.5,
	-- BOOST when the plan has it: whenever its path through traffic stays clear (user: "make player boost
	-- now and drive faster"; the user's own weave: BOOST on open road between swerves, ~9 % of the time)
	Boost = true,
}
-- (The user's own weave, logged 2026-10-29 at 180-240 studs/s, ~45 lane changes: one lane in ~0.6 s at
-- 20-33 studs/s sideways, two lanes in 0.7-0.9 s at 37-47, full lock in and back, starting ~0.6 s before
-- the car ahead; full gas throughout. WeavePlan's A_LAT gives the same lane-change times.)

-- Panel key (shows / hides the panel; it also hides with HIDE HUD and comes back with the HUD).
ContentConfig.PanelKey = Enum.KeyCode.J

return ContentConfig
