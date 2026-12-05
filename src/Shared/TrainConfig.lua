--!strict
--[[
	TrainConfig: every number of the freight train on the rail line (2026-11-21, user: "also add a train on the
	traintracks -> train cant be device intensiuve or be hit off tracks either"; their picks: an electric-freight feel,
	the Creator Store set A, medium pace, a car that hits it "Crash and shoved aside", working gates with flashing lamps
	and a bell, the train blocks police too, horn + rumble + bell, no extras).

	Shared/Train                     the timetable (one shuttle, worked out from server time) and the contact maths: pure,
	                                 the same answers on the server and every client. Nothing is replicated.
	Controllers/TrainController      draws it, my car / my character against it, the gates' arms and lamps, the sounds.
	Services/TrainService            police cars against it (the only server part).

	The design contract (what each number means and the rules behind it): backups\2026-11-21-train\SPEC.md.
	Keys marked "(added)" are not in the contract's table: they hold numbers the code needs that it did not name.
]]

local TrainConfig = {
	Enabled = true, -- the one switch: false = no train, no gates moving, no sound, no police check
	Track = { X = -560, RailY = 1.2, NorthStop = -1488, SouthStop = 776 }, -- NorthStop: where the train's north end stands; SouthStop: where its south end stands (just north of the Desert road crossing, so it never parks across a road)
	Length = 356.31, HalfWidth = 5.25, Height = 15.08, -- the stored model's (TrainController warns if the model disagrees)
	Cruise = 61, -- studs/s (55 MPH on the speedometer: Config.MphPerStud 0.9)
	Accel = 5, -- studs/s^2, pulling away and braking
	Period = 74, -- s from one trip's earliest start to the next one's (trips alternate south / north)
	Phase = 0, -- s added to every trip's start
	Delay = { Max = 12, Step = 0.25 }, -- a trip may leave up to Max s late (in Steps) so no traffic car is on a crossing as it passes
	Crossings = { -- on the stretch the train runs; z = centre, w = road width
		{ z = -110, w = 36, traffic = true },
		{ z = 140, w = 36, traffic = false },
	},
	Gates = { -- every crossing that has posts (the Desert road's arms simply never come down)
		Sites = { { z = -110, w = 36 }, { z = 140, w = 36 }, { z = 800, w = 28 } },
		PostOut = 12, PostBack = 3, -- post at (X + s*PostOut, ., z + s*(w/2 + PostBack))
		ArmY = 4.5, ArmSize = { 0.6, 0.8 }, ArmOver = 1, -- arm cross-section; its length = w/2 + ArmOver, reaching from the post over its half of the road
		ArmColor = { 224, 49, 59 }, UpAngle = 82, -- the map's signal red (build/map/lib.lua C.Red, what the old arm props wore); degrees it stands up when open
		Edge = 4, -- studs outside the road edge that count as the crossing for timing
		Warn = 6, -- s before the train's leading end reaches the crossing: lamps and bell start
		ArmDelay = 1.5, ArmTime = 2.5, -- s after the warning the arms start down; s to come down / go up
		ClearAfter = 0.8, -- s after the trailing end has left before the lamps stop and the arms go up
		Flash = 0.5, -- s each lamp of a pair is lit
		LampY = 9, LampLit = { 255, 40, 30 }, LampDark = { 90, 16, 14 },
		Range = 750, -- studs from the camera: further crossings are not animated (their arms are set once when they come near)
		SmashSpeed = 15, SmashGone = true, -- my car through a lowered arm at this speed+: the arm is gone until the gate has opened again
	},
	-- a traffic car's centre within ZoneX of the track and w/2 + ZonePast of the crossing's z blocks it; Margin s either side;
	-- Sample = the one-time scan step; Refine (added) = s to which each edge of a blocked stretch is bisected
	Traffic = { ZoneX = 17, ZonePast = 6, Margin = 0.4, Sample = 0.05, Refine = 0.001 },
	Render = { Radius = 700, Folder = "LocalTrain" }, -- drawn only while the nearest point of the train is this close to the camera
	Lights = { Front = { 255, 244, 214 }, Rear = { 200, 30, 24 } }, -- parts named "Headlight" (attribute End "S" / "N"), if the model has any: leading end Front, trailing end Rear
	Contact = { -- my car against the train (client), cops (server)
		CarHalfWidth = 3.5, CarHalfLength = 7.3, -- ChaseConfig.Traffic.PlayerHalfWidth / PlayerHalfLength
		TopClear = 1.5, -- a car whose centre is higher than RailY + Height + TopClear flies over it
		OutMin = 12, OutPerStud = 10, OutMax = 40, -- studs/s away from the train: OutMin + OutPerStud x how deep the car is in, at most OutMax
		SideCarry = 0.3, -- a car rubbing the side is dragged to this share of the train's speed along it
		FrontShove = 28, FrontCarry = 0.6, -- a car in the train's path: studs/s to the nearer side, and this share of the train's speed along it
		CrashMin = 8, CrashCooldown = 0.6, -- closing speed from which first contact is the game's crash (Arcade.crash "block"); s before the next one
		OnFoot = { Out = 22, Carry = 0.5, Pad = 2 }, -- my character inside the train: studs/s to the nearer side, share of the train's speed
	},
	-- Rate = s between police passes; 0 = every Heartbeat (a pass is two subtractions per cop). It was 0.1 in the contract: a cop
	-- crossing the track at 90+ studs/s could then be first seen past the centre line, or not at all at 177+.
	Police = { Enabled = true, Rate = 0, HalfWidth = 3.6, HalfLength = 7.6, Out = 26, Carry = 0.5, HitCooldown = 2, MinHitSpeed = 15 },
	-- Sound table, final (2026-11-21, measured by the session): Roblox's own licensed library audio ("Courtesy of Pro Sound
	-- Effects"), so it loads in any experience. region = { from, to } s of the file: TrainController sets
	-- PlaybackRegionsEnabled; the loops get LoopRegion (and start at `from`), the one-shot horn PlaybackRegion. No region = the whole file.
	Sound = {
		Group = "RoadsterSfx", -- SoundService group the settings' SFX volume drives (fall back to SoundService)
		Rumble = { id = "rbxassetid://9114075226", region = { 8.5, 18.5 }, volume = 2.5, idle = 0.3, pitch = { 0.8, 1.05 }, max = 420, min = 40 }, -- "Diesel Train 1 (SFX)": idle, slow pass by, locomotive and car rattle, wheel and track clatter; its steady middle. Loop; volume and pitch follow speed / Cruise
		Horn = { id = "rbxassetid://9114075087", region = { 27.1, 32.5 }, volume = 1, lead = 5, max = 900, min = 80 }, -- "Diesel Train 1 (SFX)": in and stop with multiple horn blasts; its short + long + long blasts (measured: 27.2-27.9, 28.7-30.0, 31.1-32.3 s). Once, lead s before the leading end reaches each crossing
		Bell = { id = "rbxassetid://9113583960", region = { 0.3, 2.9 }, volume = 0.5, max = 260, min = 30 }, -- "Brass Hand Bell 2 (SFX)": rapid tapping (0-3 s of the file), looped while a crossing near the camera is warning
	},
	-- (added) Train.new's one-time scan hands the frame back every Slice s when its thread can yield; TripCache = how many
	-- trips' departure times Train keeps (Train.gate looks at a trip and both neighbours, so at least 3)
	Build = { Slice = 0.004, TripCache = 4 },
}

return TrainConfig
