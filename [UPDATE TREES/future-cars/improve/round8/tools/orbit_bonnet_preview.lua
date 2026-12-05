-- round 8a: a PREVIEW of Orbit's round-5 bonnet (one dark cowl vent panel instead of the twin louvred vents) in the LOCAL COPY cars2.
-- ReplicatedStorage.RoadsterAssets.BodiesPreview.Orbit = a clone of the real Bodies.Orbit with ONLY its Paint and Trim MeshParts replaced by
-- EditableMesh parts from improve\Orbit\export\Paint.obj / Trim.obj (AssetService:CreateMeshPartAsync(Content.fromObject(mesh))). Each new
-- part takes the old one's name, CFrame, material, colour, transparency, reflectance, shadow, collision / touch / query, massless, anchored,
-- attributes and weld; its size is checked against the OBJ's "# size" and the old part's. The other five keep their asset ids.
-- NOTHING IS UPLOADED. The two EditableMesh parts live only in this Studio session's edit mode and are NOT SAVE-SAFE: delete
-- RoadsterAssets.BodiesPreview (and every car stood from it) before the place is saved. The real Bodies.Orbit is never touched.
-- _G.R2_MESHES.Orbit = all seven roles' geometry (the two new EditableMeshes; the five others read back from their asset ids) for
-- round2\tools\preview_check.lua. Starts a thread; poll _G.R8_TPL (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local CH = game:GetService("ChangeHistoryService")
local DIR = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/Orbit/export/"
local SWAP = { "Paint", "Trim" }

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do t[#t + 1] = tonumber(n) end
	return t
end
-- (the kit_upload.lua form: "# center", "# size", "v x y z r g b" relative to the centre, one "vn" per v, "f a/a/a b/b/b c/c/c")
local function parseObj(url)
	local src = HS:GetAsync(url .. "?x=" .. os.clock(), true)
	local d = { pos = {}, nrm = {}, tris = {} }
	for line in string.gmatch(src, "[^\n]+") do
		local tag = string.sub(line, 1, 2)
		if tag == "v " then
			local n = nums(string.sub(line, 3))
			d.pos[#d.pos + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "vn" then
			local n = nums(string.sub(line, 4))
			d.nrm[#d.nrm + 1] = Vector3.new(n[1], n[2], n[3])
		elseif tag == "f " then
			local a, b, c = string.match(line, "^f (%d+)/%d+/%d+ (%d+)/%d+/%d+ (%d+)/%d+/%d+")
			assert(a, "face not in the a/a/a form: " .. line)
			d.tris[#d.tris + 1] = { tonumber(a), tonumber(b), tonumber(c) }
		elseif string.sub(line, 1, 8) == "# center" then
			local n = nums(string.sub(line, 9))
			d.center = Vector3.new(n[1], n[2], n[3])
		elseif string.sub(line, 1, 6) == "# size" then
			local n = nums(string.sub(line, 7))
			d.size = Vector3.new(n[1], n[2], n[3])
		end
	end
	assert(#d.pos == #d.nrm and #d.pos > 0 and #d.tris > 0 and d.center and d.size, "bad OBJ " .. url)
	return d
end
local function editable(d)
	local em = AS:CreateEditableMesh()
	assert(em, "CreateEditableMesh returned nil")
	local vid, nid = {}, {}
	for i, p in d.pos do
		vid[i] = em:AddVertex(p)
		nid[i] = em:AddNormal(if d.nrm[i].Magnitude > 1e-9 then d.nrm[i].Unit else Vector3.yAxis)
	end
	for _, t in d.tris do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
	end
	return em
end
local function maxAbs(v)
	return math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
end

_G.R8_TPL = nil
_G.R2_MESHES = _G.R2_MESHES or {}
_G.R6_MESHES = _G.R6_MESHES or {}
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local real = RS.RoadsterAssets.Bodies.Orbit
		local out = real:Clone()
		out:SetAttribute("PreviewOnly", "round 8a: Paint + Trim are EditableMesh parts from improve\\Orbit\\export (round 5 bonnet); NOT SAVE-SAFE, delete before a save")
		local meshes = {}
		for _, role in SWAP do
			local old = out:FindFirstChild(role)
			assert(old and old:IsA("MeshPart"), "no " .. role .. " MeshPart in the clone")
			local d = parseObj(DIR .. role .. ".obj")
			local em = editable(d)
			local p = AS:CreateMeshPartAsync(Content.fromObject(em), {
				CollisionFidelity = old.CollisionFidelity,
				RenderFidelity = old.RenderFidelity,
			})
			local offObj = maxAbs(p.Size - d.size)
			local offOld = maxAbs(p.Size - old.Size)
			local offCentre = maxAbs(d.center - old.Position)
			assert(offObj <= 0.02, role .. " size " .. tostring(p.Size) .. " is not the OBJ's " .. tostring(d.size))
			p.Name = old.Name
			for _, prop in { "Material", "Color", "Transparency", "Reflectance", "CastShadow", "Anchored", "Massless", "CanCollide", "CanTouch",
				"CanQuery", "DoubleSided" } do
				pcall(function() p[prop] = old[prop] end)
			end
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			p.CFrame = old.CFrame
			-- the old part's children (its Weld from ChassisRoot) move to the new part; every joint naming the old part names the new one
			for _, c in old:GetChildren() do c.Parent = p end
			p.Parent = out
			for _, j in out:GetDescendants() do
				if j:IsA("JointInstance") then
					if j.Part0 == old then j.Part0 = p end
					if j.Part1 == old then j.Part1 = p end
				end
			end
			old:Destroy()
			meshes[role] = em
			table.insert(lines, string.format("  %s: %d v, %d tris, size %.4f x %.4f x %.4f; vs the OBJ's # size %.4f, vs the uploaded part %.4f; OBJ centre vs the part %.4f",
				role, #d.pos, #d.tris, p.Size.X, p.Size.Y, p.Size.Z, offObj, offOld, offCentre))
			task.wait()
		end
		-- the other five roles' geometry from their asset ids (read-only), as preview_check.lua reads a real template's
		for _, part in out:GetChildren() do
			if part:IsA("MeshPart") and not meshes[part.Name] then
				local key = part.MeshId
				assert(key ~= "", part.Name .. " lost its asset id")
				local em = _G.R6_MESHES[key]
				if not em then
					em = AS:CreateEditableMeshAsync(Content.fromUri(key), { FixedSize = true })
					_G.R6_MESHES[key] = em
				end
				meshes[part.Name] = em
			end
		end
		_G.R2_MESHES.Orbit = meshes
		-- the result against the real template, part by part
		local worst, n, noId = 0, 0, {}
		for _, rp in real:GetChildren() do
			local np = out:FindFirstChild(rp.Name)
			assert(np, "missing " .. rp.Name)
			if rp:IsA("BasePart") then
				n += 1
				worst = math.max(worst, (np.Position - rp.Position).Magnitude, maxAbs(np.Size - rp.Size))
			end
			if np:IsA("MeshPart") and np.MeshId == "" then table.insert(noId, np.Name) end
		end
		local welded = 0
		for _, w in out:GetDescendants() do
			if w:IsA("Weld") and w.Part0 == out.PrimaryPart and w.Part1 and w.Part1.Parent == out then welded += 1 end
		end
		local preview = RS.RoadsterAssets:FindFirstChild("BodiesPreview")
		CH:SetWaypoint("Before round8 Orbit bonnet preview template")
		if not preview then
			preview = Instance.new("Folder")
			preview.Name = "BodiesPreview"
			preview:SetAttribute("PreviewOnly", "EditableMesh preview templates: NOT SAVE-SAFE, delete before a save")
			preview.Parent = RS.RoadsterAssets
		end
		local prev = preview:FindFirstChild("Orbit")
		if prev then prev:Destroy() end
		out.Parent = preview
		CH:SetWaypoint("round8 Orbit bonnet preview template")
		table.insert(lines, string.format("%s: %d parts vs the real template's, worst position / size difference %.4f; welds root -> part %d; parts without an asset id: %s",
			out:GetFullName(), n, worst, welded, table.concat(noId, ", ")))
	end)
	_G.R8_TPL = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
