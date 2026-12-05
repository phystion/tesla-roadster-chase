-- systems3 (SCREEN 2026-11-24): points cars2's edit camera at a stood car's cabin for a still (the caller then takes capture_screenshot).
-- LOCAL COPY only. _G.S3_SHOT = { car = "<row id>", view = "fp" | "cabin" | "look" | "restore", label = a stood copy's label (the three
-- rows: nil = "<car>_New_Wing"; the Screens folder's cars need none) }.
--   "fp"     the row's `eye`, the game's first-person camera at rest (CameraController: pitch -5 degrees, 100 degrees across: the vertical
--            field worked out from the viewport's shape as the game does), the glass hidden as the game hides it (Visuals.setInteriorView)
--   "look"   the same eye, turned to look straight at the screen's centre, vertical field 50 (the player looking at the screen)
--   "cabin"  a wider view of the dash from above and behind the seats (the glass hidden)
--   "restore" the camera back as the user left it, every car's glass shown again
-- The first call keeps the camera as the user left it in _G.R2_CAM (round2\tools\stills_camera.lua's own slot: either tool's "restore"
-- puts it back). The edit view shows the STATIC picture (the live display is mounted only for the driver in a running game).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local cam = workspace.CurrentCamera
if not _G.R2_CAM then
	_G.R2_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.S3_SHOT
local function everyCar(fn)
	local S = _G.R2_STAND
	if S and S.cars then
		for _, c in S.cars do
			for _, b in c.built do
				if b.body == c.id and b.model.Parent then pcall(fn, c.Visuals, b.model) end
			end
		end
	end
	local X = _G.S3_STAND
	if X and X.cars then
		for _, c in X.cars do
			if c.model.Parent then pcall(fn, c.Visuals, c.model) end
		end
	end
end
everyCar(function(V, m) V.setInteriorView(m, false) end)
if shot.view == "restore" then
	local c = _G.R2_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.R2_CAM = nil
	return "camera restored"
end
local model, cf, row, V
local X = _G.S3_STAND and _G.S3_STAND.cars[shot.car]
if X and not shot.label then
	model, cf, row, V = X.model, X.cf, X.BodyKits.Rows[X.id], X.Visuals
else
	local C = _G.R2_STAND.cars[shot.car]
	assert(C, "no stood car " .. tostring(shot.car))
	local W = C.built[shot.label or (shot.car .. "_New_Wing")]
	assert(W, "no stood copy " .. tostring(shot.label))
	model, cf, row, V = W.model, W.cf, C.BodyKits.Rows[C.id], C.Visuals
end
pcall(V.setInteriorView, model, true)
cam.CameraType = Enum.CameraType.Fixed
local vs = cam.ViewportSize
local screen = model:FindFirstChild("CenterScreen", true)
if shot.view == "fp" then
	-- (the game clamps to 56 .. 74, + up to 10 on a narrow screen; Studio's viewport is narrower than 16:9, so up to 84 here: the
	-- picture then spans the game's 100 degrees across, with more above and below than a 16:9 screen shows)
	cam.FieldOfView = math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / (vs.X / vs.Y))), 56, 84)
	cam.CFrame = cf * CFrame.new(row.eye) * CFrame.Angles(math.rad(-5), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
elseif shot.view == "look" then
	assert(screen, shot.car .. " has no CenterScreen")
	cam.FieldOfView = 50
	cam.CFrame = CFrame.lookAt(cf * row.eye, screen.Position)
	cam.Focus = CFrame.new(screen.Position)
elseif shot.view == "cabin" then
	-- from over the passenger's shoulder: the screen (or, without one, the dash ahead of the eye), the yoke and the dash in one picture
	local at = if screen then screen.Position else cf * (row.eye + Vector3.new(0, -0.8, -2))
	local eye = at + cf:VectorToWorldSpace(shot.from or Vector3.new(0.9, 1.25, 2.3))
	cam.FieldOfView = 60
	cam.CFrame = CFrame.lookAt(eye, at)
	cam.Focus = CFrame.new(at)
else
	error("unknown view " .. tostring(shot.view))
end
return string.format("%s %s: camera at %s, vertical field %.1f, viewport %d x %d", shot.car, shot.view, tostring(cam.CFrame.Position), cam.FieldOfView, vs.X, vs.Y)
