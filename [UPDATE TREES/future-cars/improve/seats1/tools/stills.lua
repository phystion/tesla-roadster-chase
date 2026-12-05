-- seats1 (SEATS 2026-11-24): points cars2's edit camera for the stills (the caller takes capture_screenshot and writes the file). LOCAL COPY
-- only. Needs cyclone1's stood cars (_G.CYC1_STAND) with seats1's dummies (restand_dummies.lua). _G.SEATS1_SHOT = { view = ... }:
--   "above_behind"  Cyclone_Screens_Dummy from behind and above: both crowns under the glass roof, the shoulders and arms in the cabin
--   "side_right"    the same car from its right (the passenger's side; the driver's side has the Solo 13 studs away)
--   "side_left"     the driver's side from the gap to the Solo, close and wide: the driver's head, shoulder and arms on the yoke
--   "fp"            Cyclone_Screens from the row's eye, the game's first-person rest camera (as cyclone1\tools\cyclone_stills.lua "fp")
--   glass = false   (any outside view) the dummy car's glass hidden as first person hides it, to show the bodies inside
--   "restore"       the camera back as the user left it, the glass shown again
-- The first call keeps the user's camera in _G.SEATS1_CAM. Glass is shown for every outside view (Transparency as the template's).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local cam = workspace.CurrentCamera
if not _G.SEATS1_CAM then
	_G.SEATS1_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.SEATS1_SHOT or {}
local C = _G.CYC1_STAND and _G.CYC1_STAND.cars.Cyclone
assert(C, "run cyclone1\\tools\\stand_cyclone.lua first")
local V, row = C.Visuals, C.BodyKits.Rows.Cyclone
local main, dummy = C.built.Cyclone_Screens, C.built.Cyclone_Screens_Dummy
pcall(V.setInteriorView, main.model, false)
pcall(V.setInteriorView, dummy.model, false)
if shot.view == "restore" then
	local c = _G.SEATS1_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.SEATS1_CAM = nil
	return "camera restored"
end
cam.CameraType = Enum.CameraType.Fixed
local vs = cam.ViewportSize
local function look(base, fromLocal, atLocal, fov)
	local from, at = base * fromLocal, base * atLocal
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
if shot.view == "fp" then
	pcall(V.setInteriorView, main.model, true)
	cam.FieldOfView = math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / (vs.X / vs.Y))), 56, 84)
	cam.CFrame = main.cf * CFrame.new(row.eye) * CFrame.Angles(math.rad(-5), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
elseif shot.view == "above_behind" then
	look(dummy.cf, Vector3.new(2.5, 11.5, 6.5), Vector3.new(0, 3.0, 0.5), 36)
elseif shot.view == "side_right" then
	look(dummy.cf, Vector3.new(15, 3.4, 0.6), Vector3.new(0, 2.7, 0.4), 34)
elseif shot.view == "side_left" then
	look(dummy.cf, Vector3.new(-6.4, 3.5, 1.6), Vector3.new(-1.4, 2.9, 0.2), 62)
else
	error("unknown view " .. tostring(shot.view))
end
-- shot.glass == false: the dummy car's glass hidden as first person hides it (KitCar.setInteriorView: both glass parts only), to show
-- the bodies inside
if shot.glass == false and shot.view ~= "fp" then
	pcall(V.setInteriorView, dummy.model, true)
end
return string.format("%s: camera at %s, vertical field %.1f, viewport %d x %d", shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, vs.X, vs.Y)
