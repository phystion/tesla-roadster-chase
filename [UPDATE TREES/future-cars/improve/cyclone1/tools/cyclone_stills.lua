-- cyclone1 (CABIN 2026-11-24): points cars2's edit camera for the Lambro Cyclone's stills (the caller then takes capture_screenshot and
-- copies the file). LOCAL COPY only. Needs stand_cyclone.lua's cars (_G.CYC1_STAND). _G.CYC1_SHOT = { view = ... }:
--   "fp"          Cyclone_Screens from the row's eye, the game's first-person rest camera (pitch -5, 100 deg across: the vertical field
--                 from the viewport's shape as systems3\tools\stills.lua does), the glass hidden as in first person (Visuals.setInteriorView)
--   "fp_right"    the same eye turned 35 degrees right
--   "front3q"     Cyclone_Screens from the front left, a little above
--   "rear3q_high" Cyclone_Screens from behind right and above: the glass roof
--   "side"        Cyclone_Screens from its left side
--   "dummy_roof"  Cyclone_Screens_Dummy from the left, a little behind and above: the seated driver's head against the glass roof and rail
--   "restore"     the camera back as the user left it, the glass shown again
-- The first call keeps the user's camera in _G.CYC1_CAM. Glass is shown again for every outside view. The edit view shows the static
-- picture on the screen (the live display mounts only for the driver in a running game).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local cam = workspace.CurrentCamera
if not _G.CYC1_CAM then
	_G.CYC1_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.CYC1_SHOT
local C = _G.CYC1_STAND and _G.CYC1_STAND.cars.Cyclone
assert(C, "run stand_cyclone.lua first")
local V, row = C.Visuals, C.BodyKits.Rows.Cyclone
local main, dummy = C.built.Cyclone_Screens, C.built.Cyclone_Screens_Dummy
pcall(V.setInteriorView, main.model, false)
pcall(V.setInteriorView, dummy.model, false)
if shot.view == "restore" then
	local c = _G.CYC1_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.CYC1_CAM = nil
	return "camera restored"
end
cam.CameraType = Enum.CameraType.Fixed
local vs = cam.ViewportSize
local cf = main.cf
local function look(fromLocal, atLocal, fov, base)
	local b = base or cf
	local from, at = b * fromLocal, b * atLocal
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
if shot.view == "fp" or shot.view == "fp_right" then
	pcall(V.setInteriorView, main.model, true)
	cam.FieldOfView = math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / (vs.X / vs.Y))), 56, 84)
	local yaw = if shot.view == "fp_right" then math.rad(-35) else 0
	cam.CFrame = cf * CFrame.new(row.eye) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-5), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
elseif shot.view == "front3q" then
	look(Vector3.new(-9.5, 4.2, -13), Vector3.new(0, 1.7, -0.5), 45)
elseif shot.view == "rear3q_high" then
	look(Vector3.new(7.5, 10.5, 12), Vector3.new(0, 2.8, 0.2), 45)
elseif shot.view == "side" then
	look(Vector3.new(-17, 2.6, 0), Vector3.new(0, 1.9, -0.4), 45)
elseif shot.view == "dummy_roof" then
	look(Vector3.new(-5.2, 5.6, 4.6), Vector3.new(-1.1, 3.5, 0.9), 40, dummy.cf)
else
	error("unknown view " .. tostring(shot.view))
end
return string.format("%s: camera at %s, vertical field %.1f, viewport %d x %d", shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, vs.X, vs.Y)
