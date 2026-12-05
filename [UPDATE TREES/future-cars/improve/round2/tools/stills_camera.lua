-- round 2 (part B.4): points cars2's edit camera at a preview car stood by stand_cars.lua, for a still (the caller then takes
-- capture_screenshot and saves it as improve\round2\stills\<car>_<view>.jpg). LOCAL COPY only.
-- ARGUMENTS: _G.R2_SHOT = { car = "<name as in stand_cars.lua>", view = "front3q" | "rear3q" | "side" | "wing" | "fp" | "lowside" |
--   "below" (needs the `lifted` copy) | "pair" (needs `pair`: the new car beside a Roadster) | "lineup" | "all_three" | "restore",
--   target = a stood copy's label to frame instead of "<car>_New_Wing" (round 7b), only = { labels } = hide every other stood car (round 7b) }
-- The first call keeps the camera as the user left it (_G.R2_CAM); view "restore" puts it back and shows every car's glass again.
-- "fp": the row's `eye`, straight ahead 8 degrees down, the glass hidden as the game does in first person (Visuals.setInteriorView),
-- vertical field 70; on the copy with the wing (no dummy in it). "wing": a close view of the deck wing on its mount, framed to its span.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local S = _G.R2_STAND
assert(S and S.cars, "run stand_cars.lua first")
local cam = workspace.CurrentCamera
if not _G.R2_CAM then
	_G.R2_CAM = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
end
local shot = _G.R2_SHOT
local function interior(on)
	for _, c in S.cars do
		for _, b in c.built do
			if b.body == c.id and b.model.Parent then
				pcall(c.Visuals.setInteriorView, b.model, on)
			end
		end
	end
end
interior(false)
-- the old cars and the extra copies stand in the lineup's view: "lineup" takes them out of the world for the shot (back on any other view)
_G.R2_HIDDEN = _G.R2_HIDDEN or {}
for m, parent in _G.R2_HIDDEN do
	m.Parent = parent
end
_G.R2_HIDDEN = {}
if shot.view == "restore" then
	local c = _G.R2_CAM
	cam.CameraType = c.type
	cam.FieldOfView = c.fov
	cam.CFrame = c.cf
	cam.Focus = c.focus
	_G.R2_CAM = nil
	return "camera restored"
end
cam.CameraType = Enum.CameraType.Fixed
local function look(eye, target, fov)
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(eye, target)
	cam.Focus = CFrame.new(target)
end
-- a car's `lifted` copy floats 10 studs up: out of the world for every view but "below"
if shot.view ~= "below" and shot.view ~= "restore" then
	for _, c in S.cars do
		for label, b in c.built do
			if string.find(label, "_Lifted$") and b.model.Parent then
				_G.R2_HIDDEN[b.model] = b.model.Parent
				b.model.Parent = nil
			end
		end
	end
end
-- (round 7b) `only` = a list of built labels: every other stood car is out of the world for this shot (back on the next call)
if type(shot.only) == "table" then
	-- (round 9a) kept by model: one car may be registered under two labels
	local keepLabel, keep = {}, {}
	for _, l in shot.only do keepLabel[l] = true end
	for _, c in S.cars do
		for label, b in c.built do
			if keepLabel[label] then keep[b.model] = true end
		end
	end
	for _, c in S.cars do
		for label, b in c.built do
			if not keep[b.model] and b.model.Parent then
				_G.R2_HIDDEN[b.model] = b.model.Parent
				b.model.Parent = nil
			end
		end
	end
end
if shot.view == "all_three" then
	-- (round 7b) the three remodels' wing copies (lanes z -36 / 0 / 36, slot 0) from the front left, the cars in echelon, 30 degrees off
	-- their left sides (45 degrees: each lane 25.5 across the view and 25.5 deeper); pass `only` to take the rest of the rows out
	local o = S.origin
	look(o + Vector3.new(-70.7, 16, -70.7), o + Vector3.new(0, 1.9, -5), 28)
	return "all_three"
end
if shot.view == "lineup" then
	for _, c in S.cars do
		for label, b in c.built do
			if (string.find(label, "_Old$") or string.find(label, "_Pair")) and b.model.Parent then
				_G.R2_HIDDEN[b.model] = b.model.Parent
				b.model.Parent = nil
			end
		end
	end
	local o = S.origin
	look(o + Vector3.new(-34, 30, -100), o + Vector3.new(26, 0, 0), 42)
	return "lineup (old cars and extra copies out of view)"
end
local C = S.cars[shot.car]
assert(C, "no stood car " .. tostring(shot.car))
local row = C.BodyKits.Rows[C.id]
-- (round 7b) `target` = another stood copy's label to frame (e.g. "Solara_Champagne"); nil = the copy with the wing
local W = C.built[shot.target or (shot.car .. "_New_Wing")]
assert(W, "no stood copy " .. tostring(shot.target))
local cf = W.cf
local mid = cf * Vector3.new(0, 1.9, 0)
if shot.view == "front3q" then
	look(cf * Vector3.new(-11, 5, -15), mid, 40)
elseif shot.view == "rear3q" then
	look(cf * Vector3.new(-11, 5.5, 15), mid, 40)
elseif shot.view == "side" then
	look(cf * Vector3.new(-21, 2.6, 0), mid, 40)
elseif shot.view == "wing" then
	assert(row.wing, shot.car .. "'s row has no wing")
	local at, half = row.wing.at, (row.wing.width or 6.9) / 2
	look(cf * Vector3.new(-(half + 2.1), at.Y + 2.3, at.Z + 3.6 + half * 0.75), cf * Vector3.new(0, at.Y + 0.35, at.Z), 40)
elseif shot.view == "fp" then
	interior(true)
	cam.FieldOfView = 70
	cam.CFrame = cf * CFrame.new(row.eye) * CFrame.Angles(math.rad(-8), 0, 0)
	cam.Focus = cam.CFrame * CFrame.new(0, 0, -10)
elseif shot.view == "rel" then
	-- (round 8a) any view: shot.eye / shot.at in the framed car's own frame, shot.fov (nil = 40)
	look(cf * shot.eye, cf * shot.at, shot.fov or 40)
elseif shot.view == "closeup_bonnet" then
	-- (round 7) the front fenders / bonnet shut-line ends, from front-above, a little to the left
	look(cf * Vector3.new(-2.6, 6.6, -10.5), cf * Vector3.new(0, 2.7, -3.4), 40)
elseif shot.view == "closeup_sails" then
	-- (round 7) the rear pillars' feet on the deck, from rear-above, a little to the left
	look(cf * Vector3.new(-3.2, 6.8, 11.5), cf * Vector3.new(0, 2.8, 3.8), 40)
elseif shot.view == "closeup_door" then
	-- (round 7) the side at door height, looking a little up so the sky stands behind the shoulder and its shut lines
	look(cf * Vector3.new(-8, 1.2, -0.4), cf * Vector3.new(-3, 2.8, -0.4), 50)
elseif shot.view == "lowside" then
	-- low at the side, at the wheels' height (a hover car's flat wheels)
	look(cf * Vector3.new(-18, 1.2, -0.2), cf * Vector3.new(0, 1.4, -0.2), 40)
elseif shot.view == "below" then
	-- from under the copy stood `lifted` studs up (stand_cars.lua), looking up at its underside
	local L = C.built[shot.car .. "_Lifted"]
	assert(L, shot.car .. " has no lifted copy (stand_cars.lua `lifted`)")
	look(L.cf * Vector3.new(-5, -6.5, -8), L.cf * Vector3.new(0, 1, 0.5), 50)
elseif shot.view == "pair" then
	-- the new car parked right beside a Roadster (stand_cars.lua `pair`), both seen from the same front three-quarter
	local P = C.built[shot.car .. "_Pair"]
	assert(P, shot.car .. " has no pair (stand_cars.lua `pair`)")
	local m = P.cf * CFrame.new(4.5, 0, 0)
	look(m * Vector3.new(-14, 5.5, -19), m * Vector3.new(0, 1.8, 0), 40)
else
	error("unknown view " .. tostring(shot.view))
end
return shot.car .. " " .. shot.view .. " " .. tostring(cam.CFrame.Position)
