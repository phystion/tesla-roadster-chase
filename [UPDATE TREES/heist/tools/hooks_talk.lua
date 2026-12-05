-- TALK's hooks into existing game scripts (heist copy only; applied by tools/hook.lua; see port/TALK.md).
-- Each makes one existing controller step aside while LocalPlayer.TalkActive is set (TalkController sets it on this
-- client only, for the whole conversation, zoom in to zoom out).
return {
	-- 1. CameraController: no free look / zoom input during a talk (the talk camera owns the view at Camera + 20; this
	--    keeps a click, tap, right-drag or wheel meant for the dialog from turning or zooming the chase view under it,
	--    which keeps computing so the zoom back out lands on it with no pop)
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.CameraController",
		find = "if not active or processed then",
		mode = "replace",
		text = "if not active or processed or player:GetAttribute(\"TalkActive\") then",
		marker = "processed or player:GetAttribute(\"TalkActive\")",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.CameraController",
		find = "if not active then\n\t\t\treturn\n\t\tend\n\t\tif input.UserInputType == Enum.UserInputType.MouseWheel then",
		mode = "replace",
		text = "if not active or player:GetAttribute(\"TalkActive\") then\n\t\t\treturn\n\t\tend\n\t\tif input.UserInputType == Enum.UserInputType.MouseWheel then",
		marker = "if not active or player:GetAttribute(\"TalkActive\") then",
	},
	-- 2. DriveController: the car is held during a talk (no throttle / steer / BOOST / FLY; the handbrake goes on, as for
	--    a parked car)
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.DriveController",
		find = "local live = driving()",
		mode = "replace",
		text = "local live = driving() and player:GetAttribute(\"TalkActive\") ~= true",
		marker = "driving() and player:GetAttribute(\"TalkActive\")",
	},
	-- 3. OnFootController: character controls off during a talk, and the camera left to the talk (no CameraType Custom
	--    reset every frame)
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.OnFootController",
		find = "local want = m == \"OnFoot\" and not restrained() and not seated()",
		mode = "replace",
		text = "local want = m == \"OnFoot\" and not restrained() and not seated() and player:GetAttribute(\"TalkActive\") ~= true",
		marker = "not seated() and player:GetAttribute(\"TalkActive\")",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.OnFootController",
		find = "if m == \"OnFoot\" and cam and hum and not riding() then",
		mode = "replace",
		text = "if m == \"OnFoot\" and cam and hum and not riding() and player:GetAttribute(\"TalkActive\") ~= true then",
		marker = "not riding() and player:GetAttribute(\"TalkActive\")",
	},
	-- 4. Hud: hidden during a talk (its visibility loop; the touch pedals are released like any hidden HUD)
	{
		path = "StarterPlayer.StarterPlayerScripts.UI.Hud",
		find = "local visible = cm == nil or cm == \"Driving\" or cm == \"OnFoot\"",
		mode = "replace",
		text = "local visible = (cm == nil or cm == \"Driving\" or cm == \"OnFoot\") and not (player and player:GetAttribute(\"TalkActive\"))",
		marker = "and not (player and player:GetAttribute(\"TalkActive\"))",
	},
	-- 5. DriverPoseController: in a talk, your own car's driver and passenger show in its shots (user: "when looking at
	--    players viewport in a conversation have character in car actually"). Its visibility pass (RenderStep Camera + 11)
	--    hides every seated body on this client unless the camera is in that car's cabin, and your own always; while
	--    TalkActive the bodies in the car YOU sit in stay shown (TalkController turns that car's glass see-through).
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.DriverPoseController",
		find = "\tlocal me = localPlayer.Character\n",
		mode = "after",
		text = "\t-- (heist, TALK) in a talk, the car you sit in shows its driver and passenger in the talk's shots\n\tlocal talkCar = if localPlayer:GetAttribute(\"TalkActive\") == true and me and recs[me] then recs[me].car else nil\n",
		marker = "local talkCar = if localPlayer:GetAttribute(\"TalkActive\")",
	},
	{
		path = "StarterPlayer.StarterPlayerScripts.Controllers.DriverPoseController",
		find = "\t\t\t\tand (char == me or not cameraInCabin(car))\n",
		mode = "replace",
		text = "\t\t\t\tand (char == me or not cameraInCabin(car))\n\t\t\t\tand not (talkCar ~= nil and car == talkCar)\n",
		marker = "and not (talkCar ~= nil and car == talkCar)",
	},
}
