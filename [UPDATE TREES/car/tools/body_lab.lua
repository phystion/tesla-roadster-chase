-- [UPDATE TREES/car/tools/body_lab.lua: edit-mode lab for the new body, before anything is uploaded. Through execute_luau in the LOCAL copy only (car model.rbxl):
--   local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/car/tools/body_lab.lua", true))()
--   L.setup(attrs, opts)   the new car (from the car folder, body as EditableMesh) and the published car (this place's scripts) side by side under the
--                          edit camera (Archivable off: never saved). Puts the Day look on Lighting; L.cleanup restores it.
--                          opts.rearOff: no rear mesh (the old parts' fallback); opts.old = false: no published car
--   L.view(name, which)    camera presets as on the sheet: side, top, front, rear, front34, rear34, chase, low; which = "new" (default) | "old"
--   L.plan()               the new body's groups and triangles; no upload
--   L.cleanup()            removes the lab, puts camera and Lighting back
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
local CHS = game:GetService("ChangeHistoryService")
local Lighting = game:GetService("Lighting")
local BASE = "http://127.0.0.1:58761/"
local CAR = "%5BUPDATE%20TREES/car/"
local L = {}
local SPOT = CFrame.new(-36, 0.39, 560) * CFrame.Angles(0, math.rad(90), 0)
local OLD_AT = SPOT * CFrame.new(40, 0, 0)

local function fresh(file, scriptParent, swaps, edit)
	local text = string.gsub(HS:GetAsync(BASE .. file .. "?x=" .. os.clock(), true), "\r", "")
	if edit then text = edit(text) end
	local fn = assert(loadstring(text, "=" .. file))
	setfenv(fn, setmetatable({ script = { Parent = scriptParent }, require = function(m)
		return (swaps and swaps[m.Name]) or require(m)
	end }, { __index = getfenv(0) }))
	return fn()
end

function L.geometry()
	return fresh(CAR .. "src/Shared/RoadsterGeometry.lua", RS.Shared)
end

function L.plan(res)
	local G = L.geometry()
	local geo = G.build(res or "hi")
	local names = {}
	for name, g in pairs(geo.groups) do
		if #g.tris > 0 then names[#names + 1] = name .. " " .. #g.tris end
	end
	table.sort(names)
	return { total = geo.counts.total, tj = geo.counts.tjSplits, sections = geo.sections, groups = table.concat(names, ", ") }
end

function L.light()
	if _G.__bodyLabLight then return "already" end
	local DN = require(RS.Shared.DayNightConfig)
	local look = DN.Looks.Day
	local snap = { props = { ClockTime = Lighting.ClockTime, GeographicLatitude = Lighting.GeographicLatitude }, fx = {} }
	Lighting.ClockTime = DN.FixedClock or 12.16
	Lighting.GeographicLatitude = DN.DayLatitude or DN.GeographicLatitude
	for k, v in pairs(look.Lighting) do
		snap.props[k] = Lighting[k]
		Lighting[k] = v
	end
	for class, block in pairs({ Atmosphere = look.Atmosphere, BloomEffect = look.Bloom, SunRaysEffect = look.SunRays, ColorCorrectionEffect = look.ColorCorrection }) do
		local fx = Lighting:FindFirstChildOfClass(class)
		if fx and block then
			local was = {}
			for k, v in pairs(block) do
				was[k] = fx[k]
				fx[k] = v
			end
			snap.fx[class] = was
		end
	end
	_G.__bodyLabLight = snap
	return "day look on"
end

-- The meshes out of rear_model.py, not uploaded yet: from the OBJ files, as EditableMeshes (edit mode only).
local function nums(t)
	local out = {}
	for n in string.gmatch(t, "[-%d%.eE+]+") do out[#out + 1] = tonumber(n) end
	return out
end
function L.objTemplate(name)
	local src = HS:GetAsync(BASE .. CAR .. "assets/" .. name .. ".obj?x=" .. os.clock(), true)
	local pos, nrm, col, tris, center, size = {}, {}, {}, {}, nil, nil
	for line in string.gmatch(src, "[^\n]+") do
		local tag = string.sub(line, 1, 2)
		if tag == "v " then
			local n = nums(string.sub(line, 3))
			pos[#pos + 1] = Vector3.new(n[1], n[2], n[3])
			col[#col + 1] = Color3.new(n[4] or 1, n[5] or 1, n[6] or 1)
		elseif tag == "vn" then
			local n = nums(string.sub(line, 4))
			nrm[#nrm + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "f " then
			local a, b, c = string.match(line, "^f (%d+)/%d+/%d+ (%d+)/%d+/%d+ (%d+)/%d+/%d+")
			tris[#tris + 1] = { tonumber(a), tonumber(b), tonumber(c) }
		elseif string.sub(line, 1, 8) == "# center" then
			local n = nums(string.sub(line, 9))
			center = Vector3.new(n[1], n[2], n[3])
		elseif string.sub(line, 1, 6) == "# size" then
			local n = nums(string.sub(line, 7))
			size = Vector3.new(n[1], n[2], n[3])
		end
	end
	local em = AS:CreateEditableMesh()
	local vid, nid, cid = {}, {}, {}
	for i, p in ipairs(pos) do
		vid[i] = em:AddVertex(p)
		nid[i] = em:AddNormal(nrm[i].Magnitude > 1e-9 and nrm[i].Unit or Vector3.yAxis)
		cid[i] = em:AddColor(col[i], 1)
	end
	for _, t in ipairs(tris) do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
		em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
	end
	_G.__bodyLabEm = _G.__bodyLabEm or {}
	table.insert(_G.__bodyLabEm, em)
	local mp = AS:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	return mp, size, center, #tris
end

function L.setup(attrs, opts)
	opts = opts or {}
	L.remove()
	CHS:SetWaypoint("Before body lab")
	L.light()
	local Geo = L.geometry()
	local V = fresh(CAR .. "src/Shared/Visuals.lua", RS.Shared, { RoadsterGeometry = Geo }, function(text)
		-- the body from the car folder as an EditableMesh (edit mode only), not the uploaded rows
		if opts.keepRows ~= true then
			text = string.gsub(text, "local BODY_MESHES = {.-\n}\n", "local BODY_MESHES = {}\n", 1)
		end
		return text
	end)
	_G.__bodyLabV = V
	local tpl = {}
	for key, name in pairs({ Diffuser = "RearDiffuser", Panel = "RearPanel", Mouth = "FrontMouth" }) do
		local mp, size, center = L.objTemplate(name)
		tpl[key], tpl[key .. "Size"], tpl[key .. "Center"] = mp, size, center
	end
	V.debugRearTemplate(tpl)
	local Config = require(RS.Shared.Config)
	local lab = Instance.new("Model")
	lab.Name = "_BodyLab"
	lab.Archivable = false
	lab.Parent = workspace.CurrentCamera
	local car = V.createRoadster(nil, Config.lookAttributes(attrs or {}), Config)
	car:PivotTo(SPOT)
	car.Parent = lab
	local old
	if opts.old ~= false then
		local OldV = require(RS.Shared.Visuals)
		old = OldV.createRoadster(nil, Config.lookAttributes(attrs or {}), Config)
		old:PivotTo(OLD_AT)
		old.Parent = lab
	end
	_G.__bodyLab = { lab = lab, car = car, old = old }
	CHS:SetWaypoint("Body lab")
	return { body = car:GetAttribute("BodyMode"), rear = car:GetAttribute("RearMode"), wheels = car:GetAttribute("WheelMode"), parts = #car:GetDescendants(), oldBody = old and old:GetAttribute("BodyMode") }
end

local VIEWS = {
	-- camera position in the car's frame (nose = -Z), looks at `at`. Long lenses, as on the sheet. The sheet's cars have the nose on the left.
	side = { from = Vector3.new(-90, 2.0, 0), at = Vector3.new(0, 2.0, 0), fov = 11 },
	top = { from = Vector3.new(0, 90, 0), at = Vector3.new(0, 0, 0), fov = 11, up = Vector3.new(1, 0, 0) },
	front = { from = Vector3.new(0, 3.0, -60), at = Vector3.new(0, 2.0, -7), fov = 9 },
	rear = { from = Vector3.new(0, 2.6, 60), at = Vector3.new(0, 2.0, 7), fov = 9 },
	front34 = { from = Vector3.new(-13, 4.2, -21), at = Vector3.new(0, 1.8, -1), fov = 22 },
	rear34 = { from = Vector3.new(-12, 4.2, 21), at = Vector3.new(0, 1.8, 1), fov = 22 },
	chase = { from = Vector3.new(0, 6.6, 22), at = Vector3.new(0, 2.0, 5), fov = 40 },
	low = { from = Vector3.new(0, 1.7, 26), at = Vector3.new(0, 1.55, 7), fov = 24 },
	tail = { from = Vector3.new(-6, 2.2, 16), at = Vector3.new(0.3, 1.9, 7), fov = 26 },
	nose = { from = Vector3.new(-6, 2.2, -17), at = Vector3.new(0.3, 1.4, -7), fov = 26 },
}

function L.view(name, which)
	local s = _G.__bodyLab
	local v = VIEWS[name]
	local base = (which == "old") and OLD_AT or SPOT
	local cam = workspace.CurrentCamera
	if not _G.__bodyLabCam then
		_G.__bodyLabCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = v.fov
	local at = base:PointToWorldSpace(v.at)
	local up = v.up and base:VectorToWorldSpace(v.up) or Vector3.yAxis
	cam.CFrame = CFrame.lookAt(base:PointToWorldSpace(v.from), at, up)
	cam.Focus = CFrame.new(at)
	return name
end

function L.remove()
	local s = _G.__bodyLab
	if s then
		s.lab:Destroy()
		_G.__bodyLab = nil
	end
	local old = workspace.CurrentCamera:FindFirstChild("_BodyLab")
	if old then old:Destroy() end
end

function L.cleanup()
	L.remove()
	_G.__bodyLabV = nil
	for _, em in ipairs(_G.__bodyLabEm or {}) do
		pcall(function() em:Destroy() end)
	end
	_G.__bodyLabEm = nil
	local snap = _G.__bodyLabLight
	if snap then
		for k, v in pairs(snap.props) do Lighting[k] = v end
		for class, was in pairs(snap.fx) do
			local fx = Lighting:FindFirstChildOfClass(class)
			if fx then
				for k, v in pairs(was) do fx[k] = v end
			end
		end
		_G.__bodyLabLight = nil
	end
	local c = _G.__bodyLabCam
	if c then
		local cam = workspace.CurrentCamera
		cam.CameraType = c.type
		cam.FieldOfView = c.fov
		cam.CFrame = c.cf
		cam.Focus = c.focus
		_G.__bodyLabCam = nil
	end
	CHS:SetWaypoint("Body lab cleaned up")
	return "clean"
end

return L
