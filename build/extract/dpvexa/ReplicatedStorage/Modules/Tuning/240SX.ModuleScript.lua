local editor = 
	{
		
		CameraOffsets = 
		{
			Resting = CFrame.new(8, 4, 15) * CFrame.Angles(math.rad(-20), math.rad(32.5), math.rad(0)),
			FrontBumper = CFrame.new(6, 1, 12.5) * CFrame.Angles(math.rad(-15), math.rad(40), math.rad(0)),
			FrontFender = CFrame.new(4, 2.5, 12.5) * CFrame.Angles(math.rad(-15), math.rad(15), math.rad(0)),
			Hood = CFrame.new(0, 3.75, 12.5) * CFrame.Angles(math.rad(-20), math.rad(0), math.rad(0)),
			Skirts = CFrame.new(6, -0.5, 5.5) * CFrame.Angles(math.rad(-15), math.rad(35), math.rad(0)),
			RearFender = CFrame.new(6, 2.5, -12.5) * CFrame.Angles(math.rad(15), math.rad(165), math.rad(0)),
			RoofSpoiler = CFrame.new(4, 2.5, -8.5) * CFrame.Angles(math.rad(15), math.rad(150), math.rad(0)),
			Spoiler = CFrame.new(3, 2.5, -10.5) * CFrame.Angles(math.rad(15), math.rad(150), math.rad(0)),
			RearBumper = CFrame.new(4, 1, -12.5) * CFrame.Angles(math.rad(15), math.rad(150), math.rad(0)),
			Exhaust = CFrame.new(3, -0.25, -10.5) * CFrame.Angles(math.rad(15), math.rad(150), math.rad(0)),
		},
		
		CameraStates = 
		{
			Resting = "VIEWING",
			FrontBumper = "Front Bumper",
			FrontFender = "Front Fender",
			Hood = "Hood",
			Skirts = "Skirts",
			RearFender = "Rear Fender",
			RoofSpoiler = "Roof Spoiler",
			Spoiler = "Spoiler",
			RearBumper = "Rear Bumper",
			Exhaust = "Exhaust",
		},
		
		ExhaustOffsets = 
		{
			["Default"] = CFrame.new(0, 0, 0),
			["1"] = CFrame.new(0, 0.1, -0.11),
			["2"] = CFrame.new(0, 0.05, 0),
			["3"] = CFrame.new(0, 0.1, -0.025),
			["4"] = CFrame.new(0, -0.05, -0.1),
			["5"] = CFrame.new(0.15, 0.05, 0.1),
			["6"] = CFrame.new(0, 0, 0),
		}
		
	}
return editor
