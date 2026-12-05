-- [UPDATE TREES/car/tools/v11_lab.lua: the eleventh version (a copy of v10_lab.lua with the "high8" camera, off-centre principal points, C.studio) in the edit-mode lab (old = what the car model Studio's own scripts build now), high in the sky so the photos' own cameras work (the rear shot's camera is 8 studs under the road), from the cameras fitted to the photos. LOCAL copy only.
--   local C = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/car/tools/v11_lab.lua?x="..os.clock(), true))()
--   C.setup(wingId, opts)  a car from the car folder's scripts and OBJs, nothing uploaded. wingId "Track" etc raises the lid; nil: lid shut
--   C.photo(name)          the camera of photo "img3", "day", "img4", "t29.0".."t30.6"
--   C.view(name)           L.view's presets, moved with the car
--   C.cleanup()            back as it was
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/car/tools/"
local L = assert(loadstring(HS:GetAsync(BASE .. "body_lab.lua?x=" .. os.clock(), true)))()
local C = {}
local SKY = CFrame.new(-36, 500, 560) * CFrame.Angles(0, math.rad(90), 0)
local CAMS = {
	["t29.0"] = { eye = Vector3.new(-87.4111,162.8817,44.9430), right = Vector3.new(0.787359,0.279011,0.549744), down = Vector3.new(-0.415374,-0.418843,0.807487), fw = Vector3.new(0.455554,-0.864132,-0.213886), f = 2335.214, w = 1280, h = 720 },
	["t29.4"] = { eye = Vector3.new(-99.8676,177.1944,40.8092), right = Vector3.new(0.786359,0.321938,0.527253), down = Vector3.new(-0.402693,-0.380110,0.832679), fw = Vector3.new(0.468486,-0.867106,-0.169261), f = 2335.214, w = 1280, h = 720 },
	["t29.8"] = { eye = Vector3.new(-86.6965,194.9027,42.8725), right = Vector3.new(0.883812,0.297189,0.361324), down = Vector3.new(-0.281126,-0.279974,0.917923), fw = Vector3.new(0.373958,-0.912849,-0.163897), f = 2335.214, w = 1280, h = 720 },
	["t30.2"] = { eye = Vector3.new(-79.8979,182.8319,45.7990), right = Vector3.new(0.911826,0.308454,0.270979), down = Vector3.new(-0.190420,-0.267014,0.944692), fw = Vector3.new(0.363749,-0.912995,-0.184735), f = 2335.214, w = 1280, h = 720 },
	["t30.6"] = { eye = Vector3.new(-63.0755,140.7763,71.9213), right = Vector3.new(0.932362,0.267613,0.243071), down = Vector3.new(-0.105197,-0.442430,0.890612), fw = Vector3.new(0.345881,-0.855943,-0.384353), f = 2335.214, w = 1280, h = 720 },
	["img4"] = { eye = Vector3.new(-51.9612,111.1319,47.5770), right = Vector3.new(0.904450,0.333864,0.265527), down = Vector3.new(-0.107188,-0.424616,0.899006), fw = Vector3.new(0.412893,-0.841567,-0.348258), f = 1716.315, w = 251, h = 245 },
	["img3"] = { eye = Vector3.new(-0.0253,-7.9716,22.4417), right = Vector3.new(0.999991,-0.003061,0.002802), down = Vector3.new(-0.001165,-0.855052,-0.518542), fw = Vector3.new(0.003983,0.518534,-0.855048), f = 791.752, w = 547, h = 365 },
	["day"] = { eye = Vector3.new(0.05,0.83,56.87), right = Vector3.new(1,0,0), down = Vector3.new(0,-0.999251,-0.038692), fw = Vector3.new(0,0.038692,-0.999251), f = 5475.0, w = 1450, h = 966 },
	["img2"] = { eye = Vector3.new(10.5911,5.2823,-3.8737), right = Vector3.new(-0.266940,-0.024117,-0.963411), down = Vector3.new(0.349031,-0.934238,-0.073322), fw = Vector3.new(-0.898288,-0.355833,0.257803), f = 973.759, w = 2000, h = 1125 },
	["img1"] = { eye = Vector3.new(-7.1385,2.9317,-9.2773), right = Vector3.new(-0.761539,-0.032960,0.647280), down = Vector3.new(-0.005935,-0.998310,-0.057818), fw = Vector3.new(0.648092,-0.047872,0.760056), f = 789.450, w = 1200, h = 675 },
	["high"] = { eye = Vector3.new(0.2798,8.2226,16.5864), right = Vector3.new(0.999763,-0.013831,-0.016788), down = Vector3.new(-0.005895,-0.915216,0.402920), fw = Vector3.new(-0.020937,-0.402726,-0.915081), f = 2617.982, w = 1808, h = 1808 }, -- the user's high rear view (fit/fit_high2.py, the top's points, 6.6 px)
	["high8"] = { eye = Vector3.new(0.121912,10.451989,15.957721), right = Vector3.new(0.999835,-0.014772,-0.010550), down = Vector3.new(-0.007905,-0.877528,0.479461), fw = Vector3.new(-0.016341,-0.479299,-0.877500), f = 2716.745, w = 1808, h = 1808, cx = 875.5, cy = 604.8 }, -- the high rear view from the top and the roof's silhouette, square pixels (fit/fit_high8.py, 16.6 px; its rear face won't line up with ours on any camera)
	["stage"] = { eye = Vector3.new(6.9907,4.2582,19.6986), right = Vector3.new(0.882813,-0.000314,-0.469724), down = Vector3.new(0.031490,-0.997710,0.059851), fw = Vector3.new(-0.468668,-0.067629,-0.880782), f = 1247.234, w = 1280, h = 640 },
}
local PRESETS = {
	side = { from = Vector3.new(-60, 2.4, 0), at = Vector3.new(0, 2.2, 0), fov = 16 },
	sideR = { from = Vector3.new(60, 2.4, 0), at = Vector3.new(0, 2.2, 0), fov = 16 },
	top = { from = Vector3.new(0, 90, 0.01), at = Vector3.new(0, 0, 0), fov = 11, up = Vector3.new(1, 0, 0) },
	rear = { from = Vector3.new(0, 1.7, 60), at = Vector3.new(0, 2.2, 6), fov = 8.5 },
	rear34 = { from = Vector3.new(-12, 4.2, 21), at = Vector3.new(0, 2.2, 2), fov = 22 },
	rear34R = { from = Vector3.new(11, 3.2, 17), at = Vector3.new(0.4, 2.3, 4), fov = 26 },
	front34 = { from = Vector3.new(-13, 4.2, -21), at = Vector3.new(0, 1.8, -1), fov = 22 },
	front34low = { from = Vector3.new(-11, 2.6, -24), at = Vector3.new(0, 1.8, -1), fov = 22 },
	frontTop = { from = Vector3.new(-5, 10, -22), at = Vector3.new(0, 2.2, -4), fov = 22 },
	chase = { from = Vector3.new(0, 6.6, 22), at = Vector3.new(0, 2.0, 5), fov = 40 },
	chaseL = { from = Vector3.new(-5, 6.6, 21), at = Vector3.new(0, 2.0, 4), fov = 40 },
	flap = { from = Vector3.new(9, 4.8, 13), at = Vector3.new(2.2, 2.9, 6.6), fov = 26 },
	deck = { from = Vector3.new(-7, 9, 15), at = Vector3.new(0, 3, 4), fov = 28 },
}
local function aim(eye, at, up, fov)
	local cam = workspace.CurrentCamera
	if not _G.__bodyLabCam then
		_G.__bodyLabCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = fov
	local pe, pa = SKY:PointToWorldSpace(eye), SKY:PointToWorldSpace(at)
	cam.CFrame = CFrame.lookAt(pe, pa, SKY:VectorToWorldSpace(up))
	cam.Focus = CFrame.new(pa)
end
local function fresh(file, swaps)
	local text = string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/car/" .. file .. "?x=" .. os.clock(), true), "\r", "")
	local fn = assert(loadstring(text, "=" .. file))
	setfenv(fn, setmetatable({ script = { Parent = RS.Shared }, require = function(m)
		return (swaps and swaps[m.Name]) or require(m)
	end }, { __index = getfenv(0) }))
	return fn()
end
function C.setup(wingId, opts)
	opts = opts or {}
	local attrs = { Wing = wingId, Paint = opts.paint, DoorStyle = opts.doors }
	local r = L.setup(attrs, { old = false, keepRows = false })
	local s = _G.__bodyLab
	local V = _G.__bodyLabV
	local function dress(car, Vis)
		car:PivotTo(SKY)
		if wingId then
			Vis.setWing(car, true, true)
			-- the Track finish, as CosmeticFxController lays it in a game
			for _, p in ipairs(car:GetDescendants()) do
				if p:IsA("BasePart") and p.Name == "WingBlade" then
					p.Color, p.Material, p.MaterialVariant, p.Reflectance = Color3.fromRGB(225, 229, 236), Enum.Material.SmoothPlastic, "RE_Paint", 0.18
				end
			end
		end
		Vis.setPlate(car, "ROADSTER", false)
	end
	dress(s.car, V)
	if opts.old then
		-- the last version as uploaded: its own files and its meshes' rows (a plain require here would hand back whatever this Studio run first loaded)
		-- what the car model Studio's own scripts build (the uploaded meshes): loadstring of their Source (a plain require hands back whatever this Studio run first loaded)
		local function fromSource(ms, swaps)
			local fn = assert(loadstring(string.gsub(ms.Source, "\r", ""), "=" .. ms.Name))
			setfenv(fn, setmetatable({ script = ms, require = function(m) return (swaps and swaps[m.Name]) or require(m) end }, { __index = getfenv(0) }))
			return fn()
		end
		local OG = fromSource(RS.Shared.RoadsterGeometry)
		local OV = fromSource(RS.Shared.Visuals, { RoadsterGeometry = OG })
		local Config = require(RS.Shared.Config)
		local old = OV.createRoadster(nil, Config.lookAttributes(attrs), Config)
		old.Parent = s.lab
		dress(old, OV)
		old.Parent = nil
		s.old = old
		r.oldBody = old:GetAttribute("BodyMode")
		r.oldRear = old:GetAttribute("RearMode")
	end
	r.parts = #s.car:GetDescendants()
	r.wing = s.car:GetAttribute("Wing")
	return r
end
-- which car shows: "new" (this version), "old" (the last upload)
function C.show(which)
	local s = _G.__bodyLab
	if which == "old" then
		s.car.Parent = nil
		s.old.Parent = s.lab
	else
		if s.old then s.old.Parent = nil end
		s.car.Parent = s.lab
	end
	return which
end
-- the camera of a photo; box {x0, y0, x1, y1} in the photo's pixels: the camera turned about its eye and narrowed to it (for more pixels). Returns the crop of the viewport the box fills.
function C.photo(name, box)
	local v = CAMS[name]
	local cam = workspace.CurrentCamera
	if not _G.__bodyLabCam then
		_G.__bodyLabCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
	end
	box = box or { 0, 0, v.w, v.h }
	local uc, vc = (box[1] + box[3]) / 2, (box[2] + box[4]) / 2
	local dir = (v.fw + v.right * ((uc - (v.cx or v.w / 2)) / v.f) + v.down * ((vc - (v.cy or v.h / 2)) / v.f)).Unit
	cam.CameraType = Enum.CameraType.Scriptable
	local vs = cam.ViewportSize
	-- the crop fills the pane's height, or its width when the pane is narrower than the crop (Studio's pane went 634 x 752 on 2026-11-05)
	local bw, bh = box[3] - box[1], box[4] - box[2]
	local fitWidth = bw / bh > vs.X / vs.Y
	local halfV = if fitWidth then (bw / 2 / v.f) * vs.Y / vs.X else bh / 2 / v.f
	cam.FieldOfView = 2 * math.deg(math.atan(halfV))
	local pe = SKY:PointToWorldSpace(v.eye)
	local pd = SKY:VectorToWorldSpace(dir)
	local pu = SKY:VectorToWorldSpace(-v.down)
	cam.CFrame = CFrame.lookAt(pe, pe + pd, pu)
	cam.Focus = CFrame.new(pe + pd * 40)
	local crop
	if fitWidth then
		local hgt = vs.X * bh / bw
		crop = { 0, (vs.Y - hgt) / 2, vs.X, (vs.Y + hgt) / 2 }
	else
		local wide = bw / bh * vs.Y
		crop = { (vs.X - wide) / 2, 0, (vs.X + wide) / 2, vs.Y }
	end
	return { name = name, crop = crop, fov = cam.FieldOfView, viewport = { vs.X, vs.Y } }
end
function C.view(name)
	local v = PRESETS[name]
	aim(v.from, v.at, v.up or Vector3.yAxis, v.fov)
	return name
end
-- a studio light from the left like the photos' (on top of L.light's day look; every property saved, so C.cleanup puts it back)
local STUDIO = { ClockTime = 10.75, GeographicLatitude = 60, Brightness = 3, EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.4, Ambient = Color3.fromRGB(40, 40, 44), OutdoorAmbient = Color3.fromRGB(60, 60, 66), ExposureCompensation = 0 }
function C.studio(on)
	local snap = _G.__bodyLabLight
	if not snap then return "no lab light" end
	local Lighting = game:GetService("Lighting")
	snap.studio = snap.studio or {}
	if on then
		for k, v in pairs(STUDIO) do
			if snap.props[k] == nil then snap.props[k] = Lighting[k] end
			if snap.studio[k] == nil then snap.studio[k] = Lighting[k] end
			Lighting[k] = v
		end
		return "studio"
	end
	for k, v in pairs(snap.studio) do Lighting[k] = v end
	snap.studio = nil
	return "day"
end
function C.cleanup()
	return L.cleanup()
end
C.L = L
return C
