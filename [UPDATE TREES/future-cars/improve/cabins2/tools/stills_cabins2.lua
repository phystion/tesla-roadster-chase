-- cabins2 (CABIN2 2026-11-24): points cars2's edit camera for the Devlo X / Lambro Solo cabin stills (the caller then takes
-- capture_screenshot, crops and saves the file). A copy of cyclone1\tools\cyclone_stills.lua. LOCAL COPY only. Needs stand_cabins2.lua's
-- cars (_G.CAB2_STAND). _G.CAB2_SHOT = { car = "Devlo" | "Solo", view = ... }:
--   "fp"        <Car>_Cabin2 from the row's `eye`, the game's first-person rest camera (CameraController: pitch -5, FP_HFOV 100 degrees
--               across a 16:9 picture = 67.7 vertical): the viewport's vertical field is set so its WIDTH spans 100 degrees, and the caller
--               crops the middle 16:9 band (exactly the game's 16:9 picture); the glass hidden as in first person (Visuals.setInteriorView,
--               the game's call: KitCar.setInteriorView), the yoke and the centre screen where the car built them
--   "fp_right"  the same eye turned 20 degrees right
--   "out"       <Car>_Cabin2_Dummy (the seated dummies) from the front left, a little above (front three-quarter), glass shown
--   "cabin"     the Solo: <Car>_Cabin2_Dummy from above through the canopy; the Devlo: from its left side through the glass
--   "restore"   the camera back as the user left it, the glass shown again
-- The first call keeps the user's camera in _G.CAB2_CAM. The edit view shows the screen's static picture (the live display mounts only for
-- the driver in a running game). Returns the camera numbers and the 16:9 crop band for "fp" views.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local cam = workspace.CurrentCamera
if not _G.CAB2_CAM then
	_G.CAB2_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.CAB2_SHOT
local function allGlass(on)
	for _, C in (_G.CAB2_STAND and _G.CAB2_STAND.cars) or {} do
		for _, b in C.built do
			pcall(C.Visuals.setInteriorView, b.model, on)
		end
	end
end
allGlass(false)
if shot.view == "restore" then
	local c = _G.CAB2_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.CAB2_CAM = nil
	return "camera restored"
end
local C = _G.CAB2_STAND and _G.CAB2_STAND.cars[shot.car]
assert(C, "run stand_cabins2.lua first (car " .. tostring(shot.car) .. ")")
local V, row = C.Visuals, C.BodyKits.Rows[C.id]
local main, dummy = C.built[C.labels.wing], C.built[C.labels.new]
cam.CameraType = Enum.CameraType.Fixed
local vs = cam.ViewportSize
local function look(base, fromLocal, atLocal, fov)
	local from, at = base * fromLocal, base * atLocal
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
local extra = ""
if shot.view == "fp" or shot.view == "fp_right" then
	pcall(V.setInteriorView, main.model, true)
	-- the viewport's width = 100 degrees (FP_HFOV); its 16:9 middle band = the game's 16:9 picture (vertical 67.7)
	cam.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(50)) / (vs.X / vs.Y)))
	local yaw = if shot.view == "fp_right" then math.rad(-20) else 0
	cam.CFrame = main.cf * CFrame.new(row.eye) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-5), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
	local h = vs.X * 9 / 16
	extra = string.format("; crop the 16:9 band: y %.1f .. %.1f of %d (the game's vertical field %.1f)", (vs.Y - h) / 2, (vs.Y + h) / 2, vs.Y,
		math.deg(2 * math.atan(math.tan(math.rad(50)) / (16 / 9))))
elseif shot.view == "out" then
	look(dummy.cf, Vector3.new(-8.5, 4.6, -12.5), Vector3.new(0, 2.2, -0.8), 42)
elseif shot.view == "cabin" then
	if C.id == "Solo" then
		look(dummy.cf, Vector3.new(0.8, 10.5, 1.2), Vector3.new(0, 2.6, -1.3), 40)
	else
		look(dummy.cf, Vector3.new(-6.2, 3.9, -1.0), Vector3.new(0, 2.6, -1.4), 70)
	end
else
	error("unknown view " .. tostring(shot.view))
end
return string.format("%s %s: camera at %s, vertical field %.2f, viewport %d x %d%s", shot.car, shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, vs.X, vs.Y, extra)
