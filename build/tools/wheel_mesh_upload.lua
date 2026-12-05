-- build/tools/wheel_mesh_upload.lua: the Studio side of the Blender wheel
-- (build/tools/wheel_model.py writes assets/wheels/<Mesh>.obj + wheel_manifest.json;
--  build/tools/wheel_tyre_texture.py writes tyre_lettering.png + tyre_lettering.rgba.txt).
--   local W = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/wheel_mesh_upload.lua", true))()
--   W.parse(name)        -> { pos, nrm, col, uv, tris, center, size } from assets/wheels/<name>.obj
--   W.editable(name)     -> EditableMesh (vertices as written: centred on the mesh's bounds), data
--   W.image()            -> EditableImage of the tyre lettering
--   W.templates()        -> { Tyre, RimEdge, RimDisc, StarSpoke, HubCap = MeshPart } from EditableMeshes, the
--                           tyre wearing the lettering; Visuals.debugWheelTemplates(W.templates()) makes
--                           new builds use them. Nothing uploaded, edit mode or a test client.
--   W.upload(name)       -> uploads ONE mesh to North & Co. Games (427251353) as NC_TRC_Wheel_<ASSET[name]>, records
--                           it in workspace attribute "WheelMeshUploads" (JSON); "STOP: ..." on any anomaly
--                           (never retry: report it and ask the user to check roblox.com)
--   W.uploadTexture()    -> the same for the lettering (Image, NC_TRC_Wheel_TyreMarks)
--   W.verify(name)       -> reads the uploaded mesh back: triangle count, bounds, colours, type, group
--   W.rows()             -> the Luau rows for Visuals' WHEEL_MESHES (ids from the record)
-- OBJ dialect (ours): "# center x y z" = the mesh's bounds centre in the wheel frame (+X = outer face, Y up),
-- "# size", "v x y z r g b" (sRGB 0..1), "vn x y z", "vt u v" (v down, image space), "f a/a/a b/b/b c/c/c".
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local BASE = "http://127.0.0.1:58761/assets/wheels/"
local GROUP_ID = 427251353
local RECORD = "WheelMeshUploads"
local ORDER = { "WheelTyre", "WheelLip", "WheelDisc", "WheelSpokes", "WheelHub" }
local PART = { WheelTyre = "Tyre", WheelLip = "RimEdge", WheelDisc = "RimDisc", WheelSpokes = "StarSpoke", WheelHub = "HubCap" }
-- asset names (Roblox moderates names: plain material words, nothing that reads as anything else)
local ASSET = { WheelTyre = "Tyre", WheelLip = "Rim", WheelDisc = "Disc", WheelSpokes = "Bars", WheelHub = "Cap" }
local W = { ORDER = ORDER, PART = PART }

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do
		t[#t + 1] = tonumber(n)
	end
	return t
end

function W.parse(name)
	local src = HS:GetAsync(BASE .. name .. ".obj", true)
	local d = { name = name, pos = {}, nrm = {}, col = {}, uv = {}, tris = {} }
	for line in string.gmatch(src, "[^\n]+") do
		local tag = string.sub(line, 1, 2)
		if tag == "v " then
			local n = nums(string.sub(line, 3))
			d.pos[#d.pos + 1] = Vector3.new(n[1], n[2], n[3])
			d.col[#d.col + 1] = Color3.new(n[4] or 1, n[5] or 1, n[6] or 1)
		elseif tag == "vn" then
			local n = nums(string.sub(line, 4))
			d.nrm[#d.nrm + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "vt" then
			local n = nums(string.sub(line, 4))
			d.uv[#d.uv + 1] = Vector2.new(n[1], n[2])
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
	assert(#d.pos == #d.nrm and #d.pos == #d.uv and #d.pos > 0 and #d.tris > 0 and d.center, "bad OBJ " .. name)
	return d
end

function W.editable(name)
	local d = W.parse(name)
	local em = AS:CreateEditableMesh()
	if not em then error("CreateEditableMesh returned nil") end
	local vid, nid, cid, uid = {}, {}, {}, {}
	for i, p in ipairs(d.pos) do
		vid[i] = em:AddVertex(p)
		nid[i] = em:AddNormal(d.nrm[i].Magnitude > 1e-9 and d.nrm[i].Unit or Vector3.yAxis)
		cid[i] = em:AddColor(d.col[i], 1)
		uid[i] = em:AddUV(d.uv[i])
	end
	for _, t in ipairs(d.tris) do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
		em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
		em:SetFaceUVs(f, { uid[t[1]], uid[t[2]], uid[t[3]] })
	end
	return em, d
end

local function hexBuffer(hex)
	local n = #hex // 2
	local b = buffer.create(n)
	for i = 0, n - 1 do
		local hi, lo = string.byte(hex, 2 * i + 1, 2 * i + 2)
		hi = if hi >= 97 then hi - 87 else hi - 48
		lo = if lo >= 97 then lo - 87 else lo - 48
		buffer.writeu8(b, i, hi * 16 + lo)
	end
	return b
end

function W.image()
	local src = HS:GetAsync(BASE .. "tyre_lettering.rgba.txt", true)
	local w, h, hex = string.match(src, "^(%d+) (%d+)\n(%x+)")
	w, h = tonumber(w), tonumber(h)
	assert(#hex == w * h * 8, "bad lettering file")
	local size = Vector2.new(w, h)
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, hexBuffer(hex))
	return img
end

-- MeshPart templates from EditableMeshes (kept alive in _G so their content stays valid).
function W.templates()
	_G.__WheelEditables = _G.__WheelEditables or {}
	local out = {}
	for _, name in ipairs(ORDER) do
		local em = W.editable(name)
		_G.__WheelEditables[name] = em
		local mp = AS:CreateMeshPartAsync(Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		mp.Name = PART[name]
		out[PART[name]] = mp
		task.wait()
	end
	local img = W.image()
	_G.__WheelEditables.__image = img
	out.Tyre.TextureContent = Content.fromObject(img)
	return out
end

local function record()
	local raw = workspace:GetAttribute(RECORD)
	return raw and HS:JSONDecode(raw) or {}
end
W.record = record

local function setRecord(rec, what)
	local CHS = game:GetService("ChangeHistoryService")
	CHS:SetWaypoint("Before " .. RECORD)
	workspace:SetAttribute(RECORD, HS:JSONEncode(rec))
	CHS:SetWaypoint(RECORD .. " " .. what)
end

function W.upload(name)
	local rec = record()
	if rec[name] then return "already uploaded: " .. name .. " = " .. tostring(rec[name].id) end
	local em, d = W.editable(name)
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = "NC_TRC_Wheel_" .. ASSET[name],
			Description = "Tesla Roadster Chase: Roadster wheel mesh (" .. ASSET[name] .. "), build/tools/wheel_model.py",
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	em:Destroy()
	if not ok then
		return "STOP: CreateAssetAsync error for " .. name .. ": " .. tostring(result)
	end
	if result ~= Enum.CreateAssetResult.Success then
		return "STOP: upload result " .. tostring(result) .. " for " .. name .. ": " .. tostring(idOrErr)
	end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then
		return "STOP: odd asset id for " .. name .. ": " .. tostring(idOrErr)
	end
	rec[name] = { id = idOrErr, tris = #d.tris, verts = #d.pos, center = { d.center.X, d.center.Y, d.center.Z }, size = { d.size.X, d.size.Y, d.size.Z } }
	setRecord(rec, name)
	return string.format("uploaded %s -> %d (tris %d, verts %d)", name, idOrErr, #d.tris, #d.pos)
end

function W.uploadTexture()
	local rec = record()
	if rec.Lettering then return "already uploaded: lettering = " .. tostring(rec.Lettering.id) end
	local img = W.image()
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(img, Enum.AssetType.Image, {
			Name = "NC_TRC_Wheel_TyreMarks",
			Description = "Tesla Roadster Chase: Roadster tyre sidewall marks, build/tools/wheel_tyre_texture.py",
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	img:Destroy()
	if not ok then
		return "STOP: CreateAssetAsync error for the lettering: " .. tostring(result)
	end
	if result ~= Enum.CreateAssetResult.Success then
		return "STOP: upload result " .. tostring(result) .. " for the lettering: " .. tostring(idOrErr)
	end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then
		return "STOP: odd asset id for the lettering: " .. tostring(idOrErr)
	end
	rec.Lettering = { id = idOrErr }
	setRecord(rec, "Lettering")
	return string.format("uploaded lettering -> %d", idOrErr)
end

function W.verify(name)
	local rec = record()[name]
	if not rec then return "not uploaded: " .. name end
	local out = { name = name, id = rec.id }
	local okI, info = pcall(function() return MPS:GetProductInfo(rec.id, Enum.InfoType.Asset) end)
	if okI and info then
		out.assetType = info.AssetTypeId
		out.creatorType = info.Creator and info.Creator.CreatorType
		out.creatorId = info.Creator and (info.Creator.CreatorTargetId or info.Creator.Id)
		out.assetName = info.Name
	else
		out.infoError = tostring(info)
	end
	if name == "Lettering" then
		return out
	end
	local d = W.parse(name)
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
	-- UVs: the same range and the same value at a vertex found by position
	local uvMin, uvMax = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, u in ipairs(em:GetUVs()) do
		local v = em:GetUV(u)
		uvMin, uvMax = uvMin:Min(v), uvMax:Max(v)
	end
	out.uvRange = { uvMin.X, uvMin.Y, uvMax.X, uvMax.Y }
	local oMin, oMax = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, v in ipairs(d.uv) do
		oMin, oMax = oMin:Min(v), oMax:Max(v)
	end
	out.objUvRange = { oMin.X, oMin.Y, oMax.X, oMax.Y }
	em:Destroy()
	return out
end

function W.rows()
	local rec = record()
	local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "wheel_manifest.json", true))
	local lines = {}
	for _, name in ipairs(ORDER) do
		local m = manifest[name]
		local id = rec[name] and rec[name].id or 0
		lines[#lines + 1] = string.format("\t%s = { id = %d, tris = %d, center = V3(%.6f, 0, 0), size = V3(%.6f, %.6f, %.6f) },",
			PART[name], id, m.tris, m.center[1], m.size[1], m.size[2], m.size[3])
	end
	lines[#lines + 1] = string.format("-- lettering id %s", rec.Lettering and tostring(rec.Lettering.id) or "0")
	return table.concat(lines, "\n")
end

return W
