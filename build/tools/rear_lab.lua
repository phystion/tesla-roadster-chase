-- build/tools/rear_lab.lua: edit-mode lab for the Blender back end (build/tools/rear_model.py), before anything is uploaded,
-- and the upload itself. Through execute_luau (edit mode only; clean up in the same stretch):
--   local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/rear_lab.lua", true))()
--   L.setup(attrs)     a whole car under the edit camera (Archivable off: never saved, not in Team Create), the rear mesh
--                      from an EditableMesh of assets/rear/RearDiffuser.obj; attrs = paint etc. Also puts the Day look on
--                      Lighting (the running game's numbers; L.cleanup restores what was there)
--   L.view(name)       camera presets: straight, three, chase, low, side
--   L.paint(o)         the car's paint: o.Material, o.Variant, o.Refl, o.Color
--   L.cleanup()        removes the lab, puts camera and Lighting back
--   L.upload()         uploads ONE mesh to North & Co. Games (427251353) as NC_TRC_Car_Diffuser; "STOP: ..." on any anomaly
--                      (never retry: report it and ask the user to check roblox.com). The id goes in workspace attribute
--                      RearMeshUpload (JSON) and REAR_MESH in Visuals.
--   L.verify()         reads the uploaded mesh back: type, group, triangles, bounds, colours
-- Visuals is loaded from src/ over the local file server.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local Lighting = game:GetService("Lighting")
local BASE = "http://127.0.0.1:58761/"
local GROUP_ID = 427251353
local RECORD = "RearMeshUpload"
local L = {}
local SPOT = CFrame.new(-36, 0.39, 560) * CFrame.Angles(0, math.rad(90), 0)

local function fresh(file, scriptParent, swaps, edit)
	local text = string.gsub(HS:GetAsync(BASE .. file .. "?x=" .. os.clock(), true), "\r", "")
	if edit then text = edit(text) end
	local fn = assert(loadstring(text, "=" .. file))
	setfenv(fn, setmetatable({ script = { Parent = scriptParent }, require = function(m)
		return (swaps and swaps[m.Name]) or require(m)
	end }, { __index = getfenv(0) }))
	return fn()
end

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do
		t[#t + 1] = tonumber(n)
	end
	return t
end

function L.parse(name)
	local src = HS:GetAsync(BASE .. "assets/rear/" .. (name or "RearDiffuser") .. ".obj?x=" .. os.clock(), true)
	local d = { pos = {}, nrm = {}, col = {}, tris = {} }
	for line in string.gmatch(src, "[^\n]+") do
		local tag = string.sub(line, 1, 2)
		if tag == "v " then
			local n = nums(string.sub(line, 3))
			d.pos[#d.pos + 1] = Vector3.new(n[1], n[2], n[3])
			d.col[#d.col + 1] = Color3.new(n[4] or 1, n[5] or 1, n[6] or 1)
		elseif tag == "vn" then
			local n = nums(string.sub(line, 4))
			d.nrm[#d.nrm + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "f " then
			local a, b, c = string.match(line, "^f (%d+)/%d+/%d+ (%d+)/%d+/%d+ (%d+)/%d+/%d+")
			d.tris[#d.tris + 1] = { tonumber(a), tonumber(b), tonumber(c) }
		elseif string.sub(line, 1, 8) == "# center" then
			local n = nums(string.sub(line, 9))
			d.center = Vector3.new(n[1], n[2], n[3])
		elseif string.sub(line, 1, 6) == "# size" then
			local n = nums(string.sub(line, 7))
			d.size = Vector3.new(n[1], n[2], n[3])
		end
	end
	assert(#d.pos == #d.nrm and #d.pos > 0 and #d.tris > 0 and d.center, "bad OBJ")
	return d
end

function L.editable(name)
	local d = L.parse(name)
	local em = AS:CreateEditableMesh()
	if not em then error("CreateEditableMesh returned nil") end
	local vid, nid, cid = {}, {}, {}
	for i, p in ipairs(d.pos) do
		vid[i] = em:AddVertex(p)
		nid[i] = em:AddNormal(d.nrm[i].Magnitude > 1e-9 and d.nrm[i].Unit or Vector3.yAxis)
		cid[i] = em:AddColor(d.col[i], 1)
	end
	for _, t in ipairs(d.tris) do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
		em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
	end
	return em, d
end

function L.light()
	if _G.__rearLabLight then
		return "already"
	end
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
		if fx then
			local was = {}
			for k, v in pairs(block) do
				was[k] = fx[k]
				fx[k] = v
			end
			snap.fx[class] = was
		end
	end
	_G.__rearLabLight = snap
	return "day look on"
end

function L.setup(attrs)
	L.remove()
	L.light()
	-- the body from disk too: until the new Trim is uploaded Visuals falls back to an EditableMesh body here (edit mode only)
	local Geo = fresh("src/Shared/RoadsterGeometry.lua", RS.Shared)
	-- the open tail keeps Paint's and Trim's triangle counts, so the uploaded rows would pass for the disk's: force the disk's body until the new rows are pasted
	local V = fresh("src/Shared/Visuals.lua", RS.Shared, { RoadsterGeometry = Geo }, function(text)
		if L.forceBody == false then return text end
		text = string.gsub(text, "(Paint = { id = %d+, center = V3%(0, 2%.159665, %-0%.075%), tris = )%d+", "%1-1")
		return text
	end)
	_G.__rearLabV = V
	local Config = require(RS.Shared.Config)
	local tpl = {}
	_G.__rearLabEm = {}
	local d
	for key, name in pairs({ Diffuser = "RearDiffuser", Panel = "RearPanel" }) do
		local em, data = L.editable(name)
		d = data
		table.insert(_G.__rearLabEm, em)
		tpl[key] = AS:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		tpl[key .. "Size"] = data.size
		tpl[key .. "Center"] = data.center
	end
	V.debugRearTemplate(tpl)
	local lab = Instance.new("Model")
	lab.Name = "_RearLab"
	lab.Archivable = false
	lab.Parent = workspace.CurrentCamera
	local car = V.createRoadster(nil, Config.lookAttributes(attrs or {}), Config)
	car:PivotTo(SPOT)
	car.Parent = lab
	local paint = {}
	for _, p in ipairs(car:GetDescendants()) do
		if p:IsA("MeshPart") and (p.Name == "BodyPaint" or p.Name == "DoorPaintL" or p.Name == "DoorPaintR" or p.Name == "DoorRoofFrameL" or p.Name == "DoorRoofFrameR") then
			table.insert(paint, p)
		end
	end
	_G.__rearLab = { lab = lab, car = car, paint = paint }
	return { rear = car:GetAttribute("RearMode"), wheels = car:GetAttribute("WheelMode"), parts = #car:GetDescendants(), paint = #paint, tris = #d.tris }
end

function L.paint(o)
	for _, p in ipairs(_G.__rearLab.paint) do
		if o.Material then p.Material = o.Material end
		if o.Variant ~= nil then p.MaterialVariant = o.Variant end
		if o.Refl then p.Reflectance = o.Refl end
		if o.Color then p.Color = o.Color end
	end
	return "ok"
end

local VIEWS = {
	-- camera position, in the car's frame (nose = -Z); looks at `at`
	straight = { from = Vector3.new(0, 1.7, 26), at = Vector3.new(0, 1.55, 7), fov = 24 },
	three = { from = Vector3.new(-8.5, 2.6, 19), at = Vector3.new(0.2, 1.5, 6.6), fov = 30 },
	chase = { from = Vector3.new(0, 6.6, 22), at = Vector3.new(0, 2.0, 5), fov = 40 },
	low = { from = Vector3.new(3.2, 1.3, 11), at = Vector3.new(0.5, 1.25, 7.4), fov = 40 },
	side = { from = Vector3.new(-24, 2.2, 5), at = Vector3.new(0, 1.8, 3), fov = 30 },
	close = { from = Vector3.new(-3, 1.6, 15), at = Vector3.new(0, 1.3, 7.4), fov = 24 },
}

function L.view(name)
	local s = _G.__rearLab
	local v = VIEWS[name]
	local root = s.car.PrimaryPart.CFrame
	local cam = workspace.CurrentCamera
	if not _G.__rearLabCam then
		_G.__rearLabCam = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, type = cam.CameraType }
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = v.fov
	local at = root:PointToWorldSpace(v.at)
	cam.CFrame = CFrame.lookAt(root:PointToWorldSpace(v.from), at)
	cam.Focus = CFrame.new(at)
	return name
end

function L.remove()
	local s = _G.__rearLab
	if s then
		s.lab:Destroy()
		_G.__rearLab = nil
	end
	local old = workspace.CurrentCamera:FindFirstChild("_RearLab")
	if old then
		old:Destroy()
	end
end

function L.cleanup()
	L.remove()
	if _G.__rearLabV then
		_G.__rearLabV.debugRearTemplate(nil)
		_G.__rearLabV = nil
	end
	for _, em in ipairs(_G.__rearLabEm or {}) do
		pcall(function() em:Destroy() end)
	end
	_G.__rearLabEm = nil
	local snap = _G.__rearLabLight
	if snap then
		for k, v in pairs(snap.props) do
			Lighting[k] = v
		end
		for class, was in pairs(snap.fx) do
			local fx = Lighting:FindFirstChildOfClass(class)
			if fx then
				for k, v in pairs(was) do
					fx[k] = v
				end
			end
		end
		_G.__rearLabLight = nil
	end
	local c = _G.__rearLabCam
	if c then
		local cam = workspace.CurrentCamera
		cam.CameraType = c.type
		cam.FieldOfView = c.fov
		cam.CFrame = c.cf
		cam.Focus = c.focus
		_G.__rearLabCam = nil
	end
	return "clean"
end

function L.uploadPanel()
	if workspace:GetAttribute("RearPanelUpload") then
		return "already uploaded: " .. tostring(workspace:GetAttribute("RearPanelUpload"))
	end
	local em, d = L.editable("RearPanel")
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = "NC_TRC_Car_Panel",
			Description = "Tesla Roadster Chase: Roadster tail panel mesh, build/tools/rear_model.py",
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	em:Destroy()
	if not ok then
		return "STOP: CreateAssetAsync error: " .. tostring(result)
	end
	if result ~= Enum.CreateAssetResult.Success then
		return "STOP: upload result " .. tostring(result) .. ": " .. tostring(idOrErr)
	end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then
		return "STOP: odd asset id: " .. tostring(idOrErr)
	end
	workspace:SetAttribute("RearPanelUpload", idOrErr)
	return string.format("uploaded panel -> %d (tris %d, verts %d) center %.6f,%.6f,%.6f size %.6f,%.6f,%.6f", idOrErr, #d.tris, #d.pos, d.center.X, d.center.Y, d.center.Z, d.size.X, d.size.Y, d.size.Z)
end

function L.upload()
	if workspace:GetAttribute(RECORD) then
		return "already uploaded: " .. tostring(workspace:GetAttribute(RECORD))
	end
	local em, d = L.editable()
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = "NC_TRC_Car_Diffuser",
			Description = "Tesla Roadster Chase: Roadster diffuser and tips mesh, build/tools/rear_model.py",
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	em:Destroy()
	if not ok then
		return "STOP: CreateAssetAsync error: " .. tostring(result)
	end
	if result ~= Enum.CreateAssetResult.Success then
		return "STOP: upload result " .. tostring(result) .. ": " .. tostring(idOrErr)
	end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then
		return "STOP: odd asset id: " .. tostring(idOrErr)
	end
	local CHS = game:GetService("ChangeHistoryService")
	CHS:SetWaypoint("Before " .. RECORD)
	workspace:SetAttribute(RECORD, HS:JSONEncode({ id = idOrErr, tris = #d.tris, verts = #d.pos, center = { d.center.X, d.center.Y, d.center.Z }, size = { d.size.X, d.size.Y, d.size.Z } }))
	CHS:SetWaypoint(RECORD)
	return string.format("uploaded -> %d (tris %d, verts %d)", idOrErr, #d.tris, #d.pos)
end

function L.verify()
	local raw = workspace:GetAttribute(RECORD)
	if not raw then return "not uploaded" end
	local rec = HS:JSONDecode(raw)
	local out = { id = rec.id }
	local okI, info = pcall(function() return MPS:GetProductInfo(rec.id, Enum.InfoType.Asset) end)
	if okI and info then
		out.assetType = info.AssetTypeId
		out.creatorType = info.Creator and info.Creator.CreatorType
		out.creatorId = info.Creator and (info.Creator.CreatorTargetId or info.Creator.Id)
		out.assetName = info.Name
	else
		out.infoError = tostring(info)
	end
	local d = L.parse()
	local okE, em = pcall(function()
		return AS:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. tostring(rec.id)), { FixedSize = true })
	end)
	if not okE or not em then
		out.readError = tostring(em)
		return out
	end
	out.tris, out.objTris = #em:GetFaces(), #d.tris
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, v in ipairs(em:GetVertices()) do
		local p = em:GetPosition(v)
		mn, mx = mn:Min(p), mx:Max(p)
	end
	out.size = { mx.X - mn.X, mx.Y - mn.Y, mx.Z - mn.Z }
	out.objSize = { d.size.X, d.size.Y, d.size.Z }
	local function key(c) return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
	local seen, objSeen = {}, {}
	for _, cidv in ipairs(em:GetColors()) do seen[key(em:GetColor(cidv))] = true end
	for _, c in ipairs(d.col) do objSeen[key(c)] = true end
	local n, m = 0, 0
	for k in objSeen do
		m += 1
		if seen[k] then n += 1 end
	end
	out.colours = string.format("%d of %d OBJ colours present", n, m)
	em:Destroy()
	return out
end

-- One mesh at a time: objName "RearDiffuser" | "RearPanel", a new assetName and record attribute per version. Any "STOP": report it and ask
-- the user to check roblox.com, never retry. Returns the row for Visuals.
function L.uploadNamed(objName, assetName, recordAttr)
	if workspace:GetAttribute(recordAttr) then
		return "already uploaded: " .. tostring(workspace:GetAttribute(recordAttr))
	end
	local em, d = L.editable(objName)
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = assetName,
			Description = "Tesla Roadster Chase: Roadster tail mesh (" .. objName .. "), build/tools/rear_model.py",
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	em:Destroy()
	if not ok then
		return "STOP: CreateAssetAsync error: " .. tostring(result)
	end
	if result ~= Enum.CreateAssetResult.Success then
		return "STOP: upload result " .. tostring(result) .. ": " .. tostring(idOrErr)
	end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then
		return "STOP: odd asset id: " .. tostring(idOrErr)
	end
	workspace:SetAttribute(recordAttr, idOrErr)
	return string.format("{ id = %d, tris = %d, center = V3(%.6f, %.6f, %.6f), size = V3(%.6f, %.6f, %.6f) } -- %s (verts %d)", idOrErr, #d.tris,
		d.center.X, d.center.Y, d.center.Z, d.size.X, d.size.Y, d.size.Z, assetName, #d.pos)
end

function L.verifyNamed(objName, id)
	local out = { id = id }
	local okI, info = pcall(function() return MPS:GetProductInfo(id, Enum.InfoType.Asset) end)
	if okI and info then
		out.assetType = info.AssetTypeId
		out.creatorType = info.Creator and info.Creator.CreatorType
		out.creatorId = info.Creator and (info.Creator.CreatorTargetId or info.Creator.Id)
		out.assetName = info.Name
	else
		out.infoError = tostring(info)
	end
	local d = L.parse(objName)
	local okE, em = pcall(function()
		return AS:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. tostring(id)), { FixedSize = true })
	end)
	if not okE or not em then
		out.readError = tostring(em)
		return out
	end
	out.tris, out.objTris = #em:GetFaces(), #d.tris
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, v in ipairs(em:GetVertices()) do
		local p = em:GetPosition(v)
		mn, mx = mn:Min(p), mx:Max(p)
	end
	out.size = { mx.X - mn.X, mx.Y - mn.Y, mx.Z - mn.Z }
	out.objSize = { d.size.X, d.size.Y, d.size.Z }
	local function key(c) return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
	local seen, objSeen = {}, {}
	for _, cidv in ipairs(em:GetColors()) do seen[key(em:GetColor(cidv))] = true end
	for _, c in ipairs(d.col) do objSeen[key(c)] = true end
	local n, m = 0, 0
	for k in objSeen do
		m += 1
		if seen[k] then n += 1 end
	end
	out.colours = string.format("%d of %d OBJ colours present", n, m)
	em:Destroy()
	return out
end

return L
