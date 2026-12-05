-- mounts1 (MOUNTS 2026-11-24): points cars2's edit camera at the stood mount cars (stand_mounts1.lua) for a still; the caller takes
-- capture_screenshot and saves it. LOCAL COPY only. _G.MNT1_SHOT = { car = "Devlo" | "Solo" | "Cyclone" | "Rejected", view = "rear" | "side"
-- | "restore" }: "rear" = rear three-quarter from behind right, a little above (the wing and the plate); "side" = side on from the car's left
-- at the wing's height (13 studs out: the next car stands 20 away). The wing's pose is the stand tool's ("pose" mode). The first call
-- keeps the user's camera in _G.MNT1_CAM; "restore" puts it back.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local cam = workspace.CurrentCamera
if not _G.MNT1_CAM then
	_G.MNT1_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.MNT1_SHOT
if shot.view == "restore" then
	local c = _G.MNT1_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.MNT1_CAM = nil
	return "camera restored"
end
local C = _G.MNT1_STAND and _G.MNT1_STAND.cars[shot.car]
assert(C and C.model and C.model.Parent, "stand first: " .. tostring(shot.car))
cam.CameraType = Enum.CameraType.Fixed
local function look(fromLocal, atLocal, fov)
	local from, at = C.cf * fromLocal, C.cf * atLocal
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
if shot.view == "rear" then
	-- (low, about the car's own height: from higher up the Solo's plate hides behind its exhaust boxes' lower edge)
	look(Vector3.new(4.5, 2.6, 15.5), Vector3.new(0, 2.0, 5.5), 34)
elseif shot.view == "side" then
	look(Vector3.new(-13, 3.3, 0.5), Vector3.new(0, 2.4, 0.5), 56)
else
	error("unknown view " .. tostring(shot.view))
end
return string.format("%s %s: camera at %s, field %.0f, viewport %s", shot.car, shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, tostring(cam.ViewportSize))
