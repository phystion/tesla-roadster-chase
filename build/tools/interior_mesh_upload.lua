-- build/tools/interior_mesh_upload.lua (interior agent, 2026-10-25)
-- Edit mode only, through execute_luau. The Studio side of the mesh cabin
-- (build/tools/interior_cabin.py writes assets/interior/<Mesh>.obj + cabin_manifest.json):
--   local I = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/interior_mesh_upload.lua", true))()
--   I.parse(name)        -> { pos, nrm, col, tris, cframe, size } from assets/interior/<name>.obj
--   I.editable(name)     -> EditableMesh (vertices as written: centred on the mesh's bounds), data
--   I.templates()        -> { [name] = MeshPart } made from EditableMeshes, for edit-mode previews:
--                           Visuals.debugCabinTemplates(I.templates()) makes new builds use them
--   I.upload(name)       -> uploads ONE mesh to North & Co. Games (427251353) as NC_TRC_Cabin_<name>,
--                           records it in workspace attribute "InteriorMeshUploads" (JSON); returns
--                           "STOP: ..." on any anomaly (never retry: report it)
--   I.verify(name)       -> reads the uploaded asset back (CreateEditableMeshAsync): triangle count,
--                           bounds and vertex colours against the OBJ, and GetProductInfo (type, group)
--   I.rows()             -> the CABIN_MESHES / CABIN_GLOW Luau rows for Visuals (ids from the record)
-- OBJ dialect (ours): "# cframe <12 numbers>" = the MeshPart's CFrame in the car frame, "# size",
-- "v x y z r g b" (sRGB 0..1), "vn x y z" (one per v), "f a//a b//b c//c".
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local BASE = "http://127.0.0.1:58761/assets/interior/"
local GROUP_ID = 427251353
local RECORD = "InteriorMeshUploads"
local ORDER = { "CabinShell", "CabinTrim", "CabinLeather", "DoorTrimL", "DoorTrimR", "YokeSoft", "YokeMetal", "MirrorMount" }
local I = { ORDER = ORDER }

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do
		t[#t + 1] = tonumber(n)
	end
	return t
end

function I.parse(name)
	local src = HS:GetAsync(BASE .. name .. ".obj", true)
	local d = { name = name, pos = {}, nrm = {}, col = {}, tris = {} }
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
			local a, b, c = string.match(line, "^f (%d+)//%d+ (%d+)//%d+ (%d+)//%d+")
			d.tris[#d.tris + 1] = { tonumber(a), tonumber(b), tonumber(c) }
		elseif string.sub(line, 1, 8) == "# cframe" then
			d.cframe = CFrame.new(table.unpack(nums(string.sub(line, 9))))
		elseif string.sub(line, 1, 6) == "# size" then
			local n = nums(string.sub(line, 7))
			d.size = Vector3.new(n[1], n[2], n[3])
		end
	end
	assert(#d.pos == #d.nrm and #d.pos > 0 and #d.tris > 0 and d.cframe, "bad OBJ " .. name)
	return d
end

function I.editable(name)
	local d = I.parse(name)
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

-- MeshPart templates from EditableMeshes (kept alive in _G so their content stays valid).
function I.templates(names)
	_G.__CabinEditables = _G.__CabinEditables or {}
	local out = {}
	for _, name in ipairs(names or ORDER) do
		local em, d = I.editable(name)
		_G.__CabinEditables[name] = em
		local mp = AS:CreateMeshPartAsync(Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		mp.Name = name
		out[name] = mp
		task.wait()
	end
	return out
end

local function record()
	local raw = workspace:GetAttribute(RECORD)
	return raw and HS:JSONDecode(raw) or {}
end
I.record = record

function I.upload(name)
	local rec = record()
	if rec[name] then return "already uploaded: " .. name .. " = " .. tostring(rec[name].id) end
	local em, d = I.editable(name)
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = "NC_TRC_Cabin_" .. name,
			Description = "Tesla Roadster Chase: Roadster cabin mesh (" .. name .. "), build/tools/interior_cabin.py",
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
	local c = { d.cframe:GetComponents() }
	rec[name] = { id = idOrErr, tris = #d.tris, verts = #d.pos, cframe = c, size = { d.size.X, d.size.Y, d.size.Z } }
	game:GetService("ChangeHistoryService"):SetWaypoint("Before InteriorMeshUploads")
	workspace:SetAttribute(RECORD, HS:JSONEncode(rec))
	game:GetService("ChangeHistoryService"):SetWaypoint("InteriorMeshUploads " .. name)
	return string.format("uploaded %s -> %d (tris %d, verts %d)", name, idOrErr, #d.tris, #d.pos)
end

function I.verify(name)
	local rec = record()[name]
	if not rec then return "not uploaded: " .. name end
	local d = I.parse(name)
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
	local okE, em = pcall(function()
		return AS:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. tostring(rec.id)), { FixedSize = true })
	end)
	if not okE or not em then
		out.readError = tostring(em)
		return out
	end
	local faces = em:GetFaces()
	out.tris, out.objTris = #faces, #d.tris
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, v in ipairs(em:GetVertices()) do
		local p = em:GetPosition(v)
		mn, mx = mn:Min(p), mx:Max(p)
	end
	out.size = { mx.X - mn.X, mx.Y - mn.Y, mx.Z - mn.Z }
	out.objSize = { d.size.X, d.size.Y, d.size.Z }
	-- vertex colours: distinct colours in the asset vs the OBJ
	local function key(c) return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
	local seen, objSeen = {}, {}
	for _, cidv in ipairs(em:GetColors()) do seen[key(em:GetColor(cidv))] = true end
	for _, c in ipairs(d.col) do objSeen[key(c)] = true end
	local n, m, missing = 0, 0, {}
	for k in objSeen do
		m += 1
		if seen[k] then n += 1 else missing[#missing + 1] = k end
	end
	out.colours = string.format("%d of %d OBJ colours present", n, m)
	out.missing = missing
	em:Destroy()
	return out
end

-- The Luau rows for Visuals' CABIN_MESHES (pasted by hand).
function I.rows()
	local rec = record()
	local manifest = HS:JSONDecode(HS:GetAsync(BASE .. "cabin_manifest.json", true))
	local lines = {}
	local function cf(c)
		local parts = {}
		for i, v in ipairs(c) do parts[i] = string.format("%.6f", v) end
		return "CFrame.new(" .. table.concat(parts, ", ") .. ")"
	end
	for _, name in ipairs(ORDER) do
		local m = manifest[name]
		local id = rec[name] and rec[name].id or 0
		lines[#lines + 1] = string.format("\t%s = { id = %d, tris = %d, cf = %s },", name, id, m.tris, cf(m.cframe))
	end
	for name, g in pairs(manifest._glow or {}) do
		lines[#lines + 1] = string.format("\t-- glow %s: cf = %s, size = V3(%.4f, %.4f, %.4f)", name, cf(g.cframe), g.size[1], g.size[2], g.size[3])
	end
	return table.concat(lines, "\n")
end

return I
