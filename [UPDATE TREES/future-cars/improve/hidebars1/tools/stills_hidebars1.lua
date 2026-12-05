-- hidebars1 (HIDEBARS 2026-11-24): points cars2's edit camera for the Lambro Solo stills (the caller takes capture_screenshot, crops and
-- saves). A copy of cabins2\tools\stills_cabins2.lua. Needs restand_solo.lua's cars (_G.HB1_STAND). _G.HB1_SHOT = { view = ... }:
--   "fp" / "fp_right"  Solo_Cabin2 from the row's `eye`, first person as the game draws it (Visuals.setInteriorView: the glass AND the
--                      CanopyFrame hidden), the viewport's width = 100 degrees (FP_HFOV), pitch -5, yaw 0 / 20 degrees right; the caller
--                      crops the middle 16:9 band (the game's 16:9 picture, 67.7 high)
--   "out"              Solo_Cabin2_Dummy from the front left, a little above (front three-quarter), nothing hidden (the frame shown)
--   "cabin"            Solo_Cabin2_Dummy from above with ONLY its Glass part hidden (Transparency 1 for the shot), the frame SHOWN, the
--                      tinted dummy inside
--   "restore"          the camera back as the user left it, every glass / frame transparency back
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local cam = workspace.CurrentCamera
if not _G.HB1_CAM then
	_G.HB1_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local S = assert(_G.HB1_STAND, "run restand_solo.lua first")
local V = S.Visuals
local main, dummy = S.cars.Solo_Cabin2, S.cars.Solo_Cabin2_Dummy
pcall(V.setInteriorView, main.model, false)
pcall(V.setInteriorView, dummy.model, false)
_G.HB1_GLASS = _G.HB1_GLASS or {}
for p, t in _G.HB1_GLASS do p.Transparency = t end
_G.HB1_GLASS = {}
local shot = _G.HB1_SHOT
if shot.view == "restore" then
	local c = _G.HB1_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.HB1_CAM = nil
	return "camera restored"
end
local row = require(game:GetService("ServerStorage")._HideBars1Stand.BodyKits).Rows.Solo
cam.CameraType = Enum.CameraType.Fixed
local vs = cam.ViewportSize
local extra = ""
local function look(base, fromLocal, atLocal, fov)
	local from, at = base * fromLocal, base * atLocal
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(from, at)
	cam.Focus = CFrame.new(at)
end
if shot.view == "fp" or shot.view == "fp_right" then
	pcall(V.setInteriorView, main.model, true)
	cam.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(50)) / (vs.X / vs.Y)))
	local yaw = if shot.view == "fp_right" then math.rad(-20) else 0
	cam.CFrame = main.cf * CFrame.new(row.eye) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-5), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
	local h = vs.X * 9 / 16
	extra = string.format("; crop y %.0f .. %.0f", (vs.Y - h) / 2, (vs.Y + h) / 2)
elseif shot.view == "out" then
	look(dummy.cf, Vector3.new(-8.5, 4.6, -12.5), Vector3.new(0, 2.2, -0.8), 42)
elseif shot.view == "cabin" then
	local g = dummy.model:FindFirstChild("Glass", true)
	if g then
		_G.HB1_GLASS[g] = g.Transparency
		g.Transparency = 1
	end
	look(dummy.cf, Vector3.new(0.8, 10.5, 1.2), Vector3.new(0, 2.6, -1.3), 40)
else
	error("unknown view " .. tostring(shot.view))
end
local fr = main.model:FindFirstChild("CanopyFrame", true)
return string.format("%s: camera at %s, field %.2f, viewport %d x %d, Solo_Cabin2 CanopyFrame t %.2f%s", shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, vs.X, vs.Y,
	fr and fr.Transparency or -1, extra)
