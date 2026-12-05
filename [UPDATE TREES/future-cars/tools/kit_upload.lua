-- Future cars: uploads ONE reduced mesh per call to North & Co. Games (427251353), in the LOCAL COPY (edit mode, no play test
-- running), and reads uploads back. The method is [UPDATE TREES\car\tools\car_upload.lua's OBJ path (the Roadster V2's meshes went up
-- through it): an EditableMesh built from upload\<Car>\<Role>.obj (tools\upload_obj.py), AssetService:CreateAssetAsync to the group.
-- Any "STOP": report it, the user checks roblox.com, NEVER retry (the game's upload rule).
--   local U = loadstring(HS:GetAsync(".../tools/kit_upload.lua", true))()
--   U.plan("Devlo", "Paint")    the mesh's numbers and the asset name it would get; no upload
--   U.send("Devlo", "Paint")    uploads it, once: a key already in the records is refused. Returns its record
--   U.check("Devlo", "Paint")   reads the upload back: type, owner, name, triangles, size, colours (+ UVs when the file has them);
--                               verdict "ok" or "STOP: ..."
--   U.planImage / U.sendImage / U.checkImage("Pod", "Texture")   the same for ONE colour texture as an Image, from
--                               upload\<Car>\<Role>.b64 + .json (tools\pack_image.py); read back: type, owner, name, pixel size, checksum
-- Records: workspace attribute FutureCarUploads (JSON; lost if the copy is not saved) AND the caller writes each returned record to
-- upload\records.json on disk at once. U.seed(json) puts the disk's records back into a fresh Studio session.
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local MPS = game:GetService("MarketplaceService")
local ES = game:GetService("EncodingService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/upload/"
local GROUP_ID = 427251353
local ATTR = "FutureCarUploads"
assert(game.PlaceId == 0, "local copy only")
local U = {}

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do t[#t + 1] = tonumber(n) end
	return t
end

local function parseObj(car, role)
	local src = HS:GetAsync(BASE .. car .. "/" .. role .. ".obj?x=" .. os.clock(), true)
	local d = { pos = {}, nrm = {}, col = {}, uv = {}, tris = {} }
	for line in string.gmatch(src, "[^\n]+") do
		local tag = string.sub(line, 1, 2)
		if tag == "v " then
			local n = nums(string.sub(line, 3))
			d.pos[#d.pos + 1] = Vector3.new(n[1], n[2], n[3])
			d.col[#d.col + 1] = Color3.new(n[4], n[5], n[6])
		elseif tag == "vn" then
			local n = nums(string.sub(line, 4))
			d.nrm[#d.nrm + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "vt" then
			-- OBJ's v runs up from the image's bottom, an EditableMesh's down from its top (measured 11-21: the R15 UpperTorso's
			-- top has the smaller v; the pod's up-facing faces sample its texture's light canopy only with 1 - v)
			local n = nums(string.sub(line, 4))
			d.uv[#d.uv + 1] = Vector2.new(n[1], 1 - n[2])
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
	assert(#d.pos == #d.nrm and (#d.uv == 0 or #d.uv == #d.pos) and #d.pos > 0 and #d.tris > 0 and d.center and d.size, "bad OBJ " .. car .. "/" .. role)
	return d
end

local function colours(list, get)
	local seen, n = {}, 0
	for _, c in list do
		local col = if get then get(c) else c
		local key = string.format("%d,%d,%d", math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255))
		if not seen[key] then
			seen[key] = true
			n += 1
		end
	end
	return seen, n
end

local function editable(d)
	local em = AS:CreateEditableMesh()
	assert(em, "CreateEditableMesh returned nil")
	local vid, nid, cid, uid = {}, {}, {}, {}
	for i, p in d.pos do
		vid[i] = em:AddVertex(p)
		nid[i] = em:AddNormal(if d.nrm[i].Magnitude > 1e-9 then d.nrm[i].Unit else Vector3.yAxis)
		cid[i] = em:AddColor(d.col[i], 1)
		if d.uv[i] then uid[i] = em:AddUV(d.uv[i]) end
	end
	for _, t in d.tris do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
		em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
		if d.uv[1] then em:SetFaceUVs(f, { uid[t[1]], uid[t[2]], uid[t[3]] }) end
	end
	return em
end

-- How many of the file's UVs a mesh carries, within 0.001 (the asset's storage may round them). AddTriangle gives every vertex a
-- UV of (0, 0), so a mesh sent without its UVs finds none.
local function uvsFound(em, d)
	local grid = {}
	for _, u in em:GetUVs() do
		local p = em:GetUV(u)
		local k = math.floor(p.X * 1000) .. "," .. math.floor(p.Y * 1000)
		grid[k] = grid[k] or {}
		table.insert(grid[k], p)
	end
	local found = 0
	for _, p in d.uv do
		local x, y, hit = math.floor(p.X * 1000), math.floor(p.Y * 1000), false
		for dx = -1, 1 do
			for dy = -1, 1 do
				for _, q in grid[(x + dx) .. "," .. (y + dy)] or {} do
					hit = hit or (q - p).Magnitude <= 0.001
				end
			end
		end
		if hit then found += 1 end
	end
	return found
end

local function records()
	local raw = workspace:GetAttribute(ATTR)
	return if raw then HS:JSONDecode(raw) else {}
end

function U.seed(json)
	workspace:SetAttribute(ATTR, json)
	return records()
end

local function assetName(car, role)
	return "NC_TRC_Car_" .. car .. "_" .. role -- (names are moderated: a car's working name and a plain role word only)
end

function U.plan(car, role)
	local d = parseObj(car, role)
	local _, n = colours(d.col)
	return { key = car .. "/" .. role, asset = assetName(car, role), tris = #d.tris, verts = #d.pos, colours = n, uv = #d.uv > 0,
		center = { d.center.X, d.center.Y, d.center.Z }, size = { d.size.X, d.size.Y, d.size.Z }, already = records()[car .. "/" .. role] ~= nil }
end

-- ONE CreateAssetAsync of `object` (destroyed after) to the group; the asset id, or "STOP: ...".
local function create(object, assetType, name, description)
	local ok, result, id = pcall(function()
		return AS:CreateAssetAsync(object, assetType, {
			Name = name,
			Description = description,
			CreatorType = Enum.AssetCreatorType.Group,
			CreatorId = GROUP_ID,
		})
	end)
	object:Destroy()
	if not ok then return "STOP: CreateAssetAsync error for " .. name .. ": " .. tostring(result) end
	if result ~= Enum.CreateAssetResult.Success then return "STOP: upload result " .. tostring(result) .. " for " .. name .. ": " .. tostring(id) end
	if type(id) ~= "number" or id <= 0 then return "STOP: odd asset id for " .. name .. ": " .. tostring(id) end
	return id
end

local function save(rec, key, entry)
	rec[key] = entry
	workspace:SetAttribute(ATTR, HS:JSONEncode(rec))
	return { key = key, entry = entry }
end

-- The uploaded asset's type (4 Mesh, 1 Image), owner and name against its record, into out / bad.
local function assetInfo(e, typeId, out, bad)
	local okI, info = pcall(function() return MPS:GetProductInfo(e.id, Enum.InfoType.Asset) end)
	if okI and info then
		out.assetType, out.assetName = info.AssetTypeId, info.Name
		out.creatorType = info.Creator and info.Creator.CreatorType
		out.creatorId = info.Creator and (info.Creator.CreatorTargetId or info.Creator.Id)
		if info.AssetTypeId ~= typeId then bad[#bad + 1] = "type " .. tostring(info.AssetTypeId) end
		if out.creatorType ~= "Group" or out.creatorId ~= GROUP_ID then bad[#bad + 1] = "owner " .. tostring(out.creatorType) .. " " .. tostring(out.creatorId) end
		if info.Name ~= e.asset then bad[#bad + 1] = "name " .. tostring(info.Name) end
	else
		bad[#bad + 1] = "info: " .. tostring(info)
	end
end

function U.send(car, role)
	local key = car .. "/" .. role
	local rec = records()
	if rec[key] then return "STOP: already uploaded " .. key .. " = " .. tostring(rec[key].id) end
	local d = parseObj(car, role)
	local name = assetName(car, role)
	local id = create(editable(d), Enum.AssetType.Mesh, name, "Tesla Roadster Chase: car mesh (" .. role .. ")")
	if type(id) == "string" then return id end
	local _, n = colours(d.col)
	return save(rec, key, { id = id, asset = name, tris = #d.tris, verts = #d.pos, colours = n,
		center = { d.center.X, d.center.Y, d.center.Z }, size = { d.size.X, d.size.Y, d.size.Z }, uv = if d.uv[1] then true else nil })
end

function U.check(car, role)
	local key = car .. "/" .. role
	local e = records()[key]
	if not e then return { verdict = "STOP: no record of " .. key } end
	local out, bad = { key = key, id = e.id }, {}
	assetInfo(e, 4, out, bad)
	local okE, em = pcall(function()
		return AS:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. tostring(e.id)), { FixedSize = true })
	end)
	if not okE or not em then
		bad[#bad + 1] = "read: " .. tostring(em)
	else
		out.tris = #em:GetFaces()
		if out.tris ~= e.tris then bad[#bad + 1] = "tris " .. out.tris .. " of " .. e.tris end
		local mn, mx = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, v in em:GetVertices() do
			local p = em:GetPosition(v)
			mn, mx = mn:Min(p), mx:Max(p)
		end
		local s = mx - mn
		out.size = string.format("%.3f, %.3f, %.3f", s.X, s.Y, s.Z)
		if (s - Vector3.new(e.size[1], e.size[2], e.size[3])).Magnitude > 0.02 then bad[#bad + 1] = "size " .. out.size end
		-- every colour of the file is on the upload
		local seen = colours(em:GetColors(), function(c) return em:GetColor(c) end)
		local d = parseObj(car, role)
		local want, total = colours(d.col)
		local found = 0
		for k in want do
			if seen[k] then found += 1 end
		end
		out.colours = found .. " of " .. total
		if found ~= total then bad[#bad + 1] = "colours " .. out.colours end
		-- every UV of the file is on the upload
		if d.uv[1] then
			local n = uvsFound(em, d)
			out.uvs = n .. " of " .. #d.uv
			if n ~= #d.uv then bad[#bad + 1] = "uvs " .. out.uvs end
		end
		em:Destroy()
	end
	out.verdict = if #bad == 0 then "ok" else "STOP: " .. table.concat(bad, "; ")
	return out
end

-- Images: tools\pack_image.py's packed RGBA and its { w, h, checksum }.
local function checksum(buf)
	local s = 0
	for i = 0, buffer.len(buf) - 1 do
		s += buffer.readu8(buf, i) * (i % 65521 + 1)
	end
	return s
end

local function imageMeta(car, role)
	return HS:JSONDecode(HS:GetAsync(BASE .. car .. "/" .. role .. ".json?x=" .. os.clock(), true))
end

local function packedImage(car, role)
	local meta = imageMeta(car, role)
	local b64 = HS:GetAsync(BASE .. car .. "/" .. role .. ".b64?x=" .. os.clock(), true)
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(b64)), Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(raw) == meta.w * meta.h * 4, "bad packed image " .. car .. "/" .. role)
	return raw, meta
end

function U.planImage(car, role)
	local raw, meta = packedImage(car, role)
	local sum = checksum(raw)
	return { key = car .. "/" .. role, asset = assetName(car, role), size = { meta.w, meta.h }, checksum = sum,
		transfer = if sum == meta.checksum then "ok" else "STOP: differs from the packed file", already = records()[car .. "/" .. role] ~= nil }
end

function U.sendImage(car, role)
	local key = car .. "/" .. role
	local rec = records()
	if rec[key] then return "STOP: already uploaded " .. key .. " = " .. tostring(rec[key].id) end
	local raw, meta = packedImage(car, role)
	if checksum(raw) ~= meta.checksum then return "STOP: " .. key .. " transfer differs from the packed file" end
	local name = assetName(car, role)
	local size = Vector2.new(meta.w, meta.h)
	local img = AS:CreateEditableImage({ Size = size })
	img:WritePixelsBuffer(Vector2.zero, size, raw)
	local id = create(img, Enum.AssetType.Image, name, "Tesla Roadster Chase: car texture (" .. role .. ")")
	if type(id) == "string" then return id end
	return save(rec, key, { id = id, asset = name, size = { meta.w, meta.h }, checksum = meta.checksum })
end

function U.checkImage(car, role)
	local key = car .. "/" .. role
	local e = records()[key]
	if not e then return { verdict = "STOP: no record of " .. key } end
	local out, bad = { key = key, id = e.id }, {}
	assetInfo(e, 1, out, bad)
	local okE, img = pcall(function() return AS:CreateEditableImageAsync(Content.fromUri("rbxassetid://" .. tostring(e.id))) end)
	if not okE or not img then
		bad[#bad + 1] = "read: " .. tostring(img)
	else
		local meta = imageMeta(car, role)
		out.size = img.Size.X .. " x " .. img.Size.Y
		if img.Size ~= Vector2.new(meta.w, meta.h) then
			bad[#bad + 1] = "size " .. out.size
		else
			out.checksum = checksum(img:ReadPixelsBuffer(Vector2.zero, img.Size))
			if out.checksum ~= meta.checksum then bad[#bad + 1] = "pixels: checksum " .. out.checksum .. " of the packed file's " .. meta.checksum end
		end
		img:Destroy()
	end
	out.verdict = if #bad == 0 then "ok" else "STOP: " .. table.concat(bad, "; ")
	return out
end

return U
