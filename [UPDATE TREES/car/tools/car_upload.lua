-- [UPDATE TREES/car/tools/car_upload.lua: uploads the new car's meshes to North & Co. Games (427251353). Edit mode, through execute_luau, in the LOCAL copy only.
-- ONE asset per call, read back before the next. Any "STOP": report it, ask the user to check roblox.com, never retry.
--   local U = assert(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/car/tools/car_upload.lua?x="..os.clock(), true)))()
--   U.plan()            the body groups: triangles, vertices, centre, size. No upload
--   U.body("Paint")     uploads a body group as PREFIX .. <group>, only those in CHANGED (below)
--   U.obj("RearPanel")  uploads an OBJ out of tools\rear_model.py (ASSET_NAMES below; the eleventh: the tail and its panel, OBJ_CHANGED; the nose keeps Nose4)
--   U.check("Paint")    reads an upload back: type, group, name, triangles, bounds (colours too for an OBJ); "ok" or "STOP: ..."
--   U.rows()            the rows for Visuals: BODY_MESHES, ROW, PANEL, MOUTH
-- Ids are kept in workspace attribute ATTR (JSON, Studio only until the user saves) and in _G for the session. A new version of the car: new ATTR, new names.
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/car/"
local GROUP_ID = 427251353
local ATTR = "NewCarUploads14"
local ASSET_NAMES = { RearDiffuser = "NC_TRC_Car_Diffuser15", RearPanel = "NC_TRC_Car_Panel12", FrontMouth = "NC_TRC_Car_Nose4" }
local OBJ_CHANGED = { "RearDiffuser" } -- (the fourteenth: the back with depth, RearPanel.obj and FrontMouth.obj byte for byte the thirteenth's, Panel12 and Nose4 stay. The thirteenth: the back's corners one thin piece each and the gaps open, the light panel out to the corners, grey rings; FrontMouth.obj byte for byte the same. The twelfth: the plate's frame; RearPanel.obj byte for byte the eleventh's, Panel11 stays. The eleventh: the upright panel, its black ends, the upright plate, brass rings; FrontMouth.obj is byte for byte the seventh's: Nose4 stays)
-- the eighth version changed these body groups (Studio check against pre_v7: positions, normals, colours); the rest keep their rows (GlassDeck, Trim, WingBlade, WingHole, WingUnder, WingWell)
-- the ninth version changed no body group (RoadsterGeometry untouched): every body row stays the eighth's
-- the eleventh version (the tenth was previewed, never uploaded, so this carries both): positions and normals differ from the uploaded eighth's for these nine
-- (fit/dump v9.json against v11.json); the rest keep their rows (the doors' groups, WingHole)
-- the twelfth round (2026-11-06: the whole glass, the glass-look strips under every seam and edge, the side set in, the door's underside dark): these ten differ from
-- the eleventh's uploads (fit/dump v11.json against v12.json, positions and normals); GlassShut is new
-- the thirteenth round (2026-11-06: the long lines straight or smooth, the A-pillar straight, the rear glass's sides and the crests straight, eight more sections over
-- the roof): these eighteen differ from the twelfth's uploads (fit/dump v12.json against v13.json); Trim, WingHole and WingWell are identical, WingBlade and WingUnder
-- within 0.0002 (the lines behind the wing's cut were kept as they were): those five keep their rows
-- the fourteenth round (2026-11-06: the wing's cut on the mesh's own edges, a flange under it, the door's front and underside, the fender's rear edge straight, rounder
-- arches and more sections behind the arch): these fifteen differ from the thirteenth's uploads (fit/dump v13.json against v14c.json, positions and normals); the roof
-- door's frame and glass pieces, Trim and WingHole are identical: those eight keep their rows
local CHANGED = { "Cabin", "DoorCardL", "DoorCardR", "DoorGlassL", "DoorGlassR", "DoorPaintL", "DoorPaintR", "Glass", "GlassDeck", "GlassShut", "Liner", "Paint",
	"WingBlade", "WingUnder", "WingWell" }
local PREFIX = "NC_TRC_Car14_"
local BODY_WORDS = { WingHole = "WingDark" }
local OBJ_WORDS = { RearDiffuser = "tail", RearPanel = "tail panel", FrontMouth = "nose" }
local U = {}

local function geometry()
	local G = assert(loadstring(HS:GetAsync(BASE .. "src/Shared/RoadsterGeometry.lua?x=" .. os.clock(), true), "=RoadsterGeometry"))()
	return G.build("hi")
end

-- the group's used vertices in first-use order, their bounds centre: exactly as Visuals.makeMeshTemplates
local function layout(g)
	local used, order = {}, {}
	for _, t in ipairs(g.tris) do
		for k = 1, 3 do
			local i = t[k]
			if not used[i] then
				used[i] = true
				order[#order + 1] = i
			end
		end
	end
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, i in ipairs(order) do
		mn = mn:Min(g.verts[i])
		mx = mx:Max(g.verts[i])
	end
	return order, (mn + mx) / 2, mx - mn
end

local function editableBody(g, order, center)
	local em = AS:CreateEditableMesh()
	if not em then error("CreateEditableMesh returned nil") end
	local ids, nids = {}, {}
	for _, i in ipairs(order) do
		ids[i] = em:AddVertex(g.verts[i] - center)
		local n = g.normals and g.normals[i]
		nids[i] = em:AddNormal(n and n.Magnitude > 1e-9 and n.Unit or Vector3.yAxis)
	end
	local cids = {}
	if g.colors then
		for _, i in ipairs(order) do cids[i] = em:AddColor(g.colors[i], 1) end
	end
	for _, t in ipairs(g.tris) do
		local f = em:AddTriangle(ids[t[1]], ids[t[2]], ids[t[3]])
		em:SetFaceNormals(f, { nids[t[1]], nids[t[2]], nids[t[3]] })
		if g.colors then em:SetFaceColors(f, { cids[t[1]], cids[t[2]], cids[t[3]] }) end
	end
	return em
end

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do t[#t + 1] = tonumber(n) end
	return t
end

local function parseObj(name)
	local src = HS:GetAsync(BASE .. "assets/" .. name .. ".obj?x=" .. os.clock(), true)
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
	assert(#d.pos == #d.nrm and #d.pos > 0 and #d.tris > 0 and d.center and d.size, "bad OBJ " .. name)
	return d
end

local function editableObj(d)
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
	return em
end

local function records()
	local raw = workspace:GetAttribute(ATTR)
	local rec = raw and HS:JSONDecode(raw) or {}
	for k, v in pairs(_G["__" .. ATTR] or {}) do
		rec[k] = rec[k] or v
	end
	return rec
end

local function remember(key, entry)
	_G["__" .. ATTR] = _G["__" .. ATTR] or {}
	_G["__" .. ATTR][key] = entry
	local rec = records()
	rec[key] = entry
	CHS:SetWaypoint("Before new car upload record")
	workspace:SetAttribute(ATTR, HS:JSONEncode(rec))
	CHS:SetWaypoint("New car upload record")
end

local function send(em, assetName, description)
	local ok, result, idOrErr = pcall(function()
		return AS:CreateAssetAsync(em, Enum.AssetType.Mesh, {
			Name = assetName,
			Description = description,
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	em:Destroy()
	if not ok then return nil, "STOP: CreateAssetAsync error for " .. assetName .. ": " .. tostring(result) end
	if result ~= Enum.CreateAssetResult.Success then return nil, "STOP: upload result " .. tostring(result) .. " for " .. assetName .. ": " .. tostring(idOrErr) end
	if type(idOrErr) ~= "number" or idOrErr <= 0 then return nil, "STOP: odd asset id for " .. assetName .. ": " .. tostring(idOrErr) end
	return idOrErr
end

function U.plan()
	local geo = geometry()
	local names = {}
	for name, g in pairs(geo.groups) do
		if #g.tris > 0 then names[#names + 1] = name end
	end
	table.sort(names)
	local out = {}
	for _, name in ipairs(names) do
		local g = geo.groups[name]
		local order, center, size = layout(g)
		out[#out + 1] = string.format("%s tris %d verts %d center (%.4f, %.4f, %.4f) size (%.3f, %.3f, %.3f)", name, #g.tris, #order, center.X, center.Y, center.Z, size.X, size.Y, size.Z)
	end
	return table.concat(out, "\n")
end

function U.body(name)
	local rec = records()
	if rec[name] then return "already uploaded: " .. name .. " = " .. tostring(rec[name].id) end
	local geo = geometry()
	local g = geo.groups[name]
	if not g or #g.tris == 0 then return "no group " .. tostring(name) end
	local order, center, size = layout(g)
	if not table.find(CHANGED, name) then return "not changed in this version, keeps its row: " .. name end
	local word = BODY_WORDS[name] or name -- (names are moderated: nothing with a second meaning)
	local assetName = PREFIX .. word
	local id, err = send(editableBody(g, order, center), assetName, "Tesla Roadster Chase: Roadster body mesh (" .. word .. "), generated by RoadsterGeometry")
	if not id then return err end
	remember(name, { id = id, asset = assetName, tris = #g.tris, verts = #order, center = { center.X, center.Y, center.Z }, size = { size.X, size.Y, size.Z }, colored = g.colors ~= nil })
	return string.format("%s = { id = %d, center = V3(%.6f, %.6f, %.6f), tris = %d },", name, id, center.X, center.Y, center.Z, #g.tris)
end

function U.obj(name)
	local rec = records()
	if rec[name] then return "already uploaded: " .. name .. " = " .. tostring(rec[name].id) end
	local assetName = ASSET_NAMES[name]
	if not assetName then return "no such OBJ " .. tostring(name) end
	if not table.find(OBJ_CHANGED, name) then return "not changed in this version, keeps its row: " .. name end
	local d = parseObj(name)
	local id, err = send(editableObj(d), assetName, "Tesla Roadster Chase: Roadster " .. OBJ_WORDS[name] .. " mesh, made in Blender")
	if not id then return err end
	remember(name, { id = id, asset = assetName, tris = #d.tris, verts = #d.pos, center = { d.center.X, d.center.Y, d.center.Z }, size = { d.size.X, d.size.Y, d.size.Z }, obj = true })
	return string.format("%s { id = %d, tris = %d, center = V3(%.6f, %.6f, %.6f), size = V3(%.6f, %.6f, %.6f) }", name, id, #d.tris, d.center.X, d.center.Y, d.center.Z, d.size.X, d.size.Y, d.size.Z)
end

function U.check(name)
	local e = records()[name]
	if not e then return "STOP: no record of " .. tostring(name) end
	local out, bad = { id = e.id }, {}
	local okI, info = pcall(function() return MPS:GetProductInfo(e.id, Enum.InfoType.Asset) end)
	if okI and info then
		out.assetType, out.assetName = info.AssetTypeId, info.Name
		out.creatorType = info.Creator and info.Creator.CreatorType
		out.creatorId = info.Creator and (info.Creator.CreatorTargetId or info.Creator.Id)
		if info.AssetTypeId ~= 4 then bad[#bad + 1] = "type " .. tostring(info.AssetTypeId) end
		if out.creatorType ~= "Group" or out.creatorId ~= GROUP_ID then bad[#bad + 1] = "owner " .. tostring(out.creatorType) .. " " .. tostring(out.creatorId) end
		if info.Name ~= e.asset then bad[#bad + 1] = "name " .. tostring(info.Name) end
	else
		bad[#bad + 1] = "info: " .. tostring(info)
	end
	local okE, em = pcall(function()
		return AS:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. tostring(e.id)), { FixedSize = true })
	end)
	if not okE or not em then
		bad[#bad + 1] = "read: " .. tostring(em)
	else
		out.tris = #em:GetFaces()
		if out.tris ~= e.tris then bad[#bad + 1] = "tris " .. out.tris .. " of " .. e.tris end
		local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, v in ipairs(em:GetVertices()) do
			local p = em:GetPosition(v)
			mn, mx = mn:Min(p), mx:Max(p)
		end
		local s = mx - mn
		out.size = string.format("%.3f, %.3f, %.3f", s.X, s.Y, s.Z)
		local want = Vector3.new(e.size[1], e.size[2], e.size[3])
		if (s - want).Magnitude > 0.02 then bad[#bad + 1] = string.format("size %s, wanted %.3f, %.3f, %.3f", out.size, want.X, want.Y, want.Z) end
		if e.colored then
			out.colours = #em:GetColors()
			if out.colours == 0 then bad[#bad + 1] = "no vertex colours" end
		end
		if e.obj then
			local d = parseObj(name)
			local function key(c) return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5)) end
			local seen, objSeen = {}, {}
			for _, cidv in ipairs(em:GetColors()) do seen[key(em:GetColor(cidv))] = true end
			for _, c in ipairs(d.col) do objSeen[key(c)] = true end
			local n, m = 0, 0
			for k in objSeen do
				m += 1
				if seen[k] then n += 1 end
			end
			out.colours = n .. " of " .. m
		end
		em:Destroy()
	end
	out.verdict = #bad == 0 and "ok" or ("STOP: " .. table.concat(bad, "; "))
	return out
end

function U.rows()
	local rec = records()
	local names = {}
	for name, e in pairs(rec) do
		if not e.obj then names[#names + 1] = name end
	end
	table.sort(names)
	local lines = {}
	for _, name in ipairs(names) do
		local e = rec[name]
		lines[#lines + 1] = string.format("\t%s = { id = %d, center = V3(%.6f, %.6f, %.6f), tris = %d },", name, e.id, e.center[1], e.center[2], e.center[3], e.tris)
	end
	for _, name in ipairs({ "RearDiffuser", "RearPanel", "FrontMouth" }) do
		local e = rec[name]
		if e then
			lines[#lines + 1] = string.format("%s { id = %d, tris = %d, center = V3(%.6f, %.6f, %.6f), size = V3(%.6f, %.6f, %.6f) }", name, e.id, e.tris, e.center[1], e.center[2], e.center[3], e.size[1], e.size[2], e.size[3])
		end
	end
	return table.concat(lines, "\n")
end

return U
