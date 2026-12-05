-- round 14: a PREVIEW of Solara's redone front (the WEDGE prow, the modeller's round 10; round 13a's tool with the labels changed) in the LOCAL COPY cars2.
-- ReplicatedStorage.RoadsterAssets.BodiesPreview.Solara = a clone of the real Bodies.Solara with ONLY its Paint, Trim, Accent and HeadLamp
-- MeshParts replaced by EditableMesh parts from improve\Solara\export\<Role>.obj (AssetService:CreateMeshPartAsync(Content.fromObject(mesh))).
-- (improve\round8\tools\orbit_bonnet_preview.lua's way, with one difference: a new part is PLACED BY ITS OWN OBJ HEADER ("# center" in the car
-- frame, size "# size"), not at the old part's CFrame: the prow moves some parts' boxes (HeadLamp's centre and size differ from the upload's).
-- Each new part takes the old one's name, material, colour, transparency, reflectance, shadow, collision / touch / query, massless, anchored,
-- attributes and weld (its C0 set again for the new place). TailLamp, Glass and Interior keep their Solara3 asset ids (byte-identical OBJs).
-- NOTHING IS UPLOADED. The four EditableMesh parts live only in this Studio session's edit mode and are NOT SAVE-SAFE: delete
-- RoadsterAssets.BodiesPreview (and every car stood from it) before the place is saved. The real Bodies.Solara is never touched.
-- _G.R2_MESHES.Solara = all seven roles' geometry for round2\tools\preview_check.lua. Starts a thread; poll _G.R13_TPL (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local CH = game:GetService("ChangeHistoryService")
local CAR = "Solara"
local DIR = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/Solara/export/"
local SWAP = { "Paint", "Trim", "Accent", "HeadLamp" }

local function nums(s)
	local t = {}
	for n in string.gmatch(s, "[-%d%.eE+]+") do t[#t + 1] = tonumber(n) end
	return t
end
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
			local a, b, c = string.match(line, "^f (%d+)/%d*/%d+ (%d+)/%d*/%d+ (%d+)/%d*/%d+")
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

_G.R13_TPL = nil
_G.R2_MESHES = _G.R2_MESHES or {}
_G.R6_MESHES = _G.R6_MESHES or {}
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local real = RS.RoadsterAssets.Bodies[CAR]
		local out = real:Clone()
		out:SetAttribute("PreviewOnly", "round 14: Paint, Trim, Accent, HeadLamp are EditableMesh parts from improve\\Solara\\export (round 10, wedge prow); NOT SAVE-SAFE, delete before a save")
		local root = out.PrimaryPart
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
			assert(offObj <= 0.02, role .. " size " .. tostring(p.Size) .. " is not the OBJ's " .. tostring(d.size))
			local oldRel = root.CFrame:PointToObjectSpace(old.Position)
			p.Name = old.Name
			for _, prop in { "Material", "Color", "Transparency", "Reflectance", "CastShadow", "Anchored", "Massless", "CanCollide", "CanTouch",
				"CanQuery", "DoubleSided" } do
				pcall(function() p[prop] = old[prop] end)
			end
			for k, v in old:GetAttributes() do p:SetAttribute(k, v) end
			p.CFrame = root.CFrame * CFrame.new(d.center)
			for _, c in old:GetChildren() do c.Parent = p end
			p.Parent = out
			for _, j in out:GetDescendants() do
				if j:IsA("JointInstance") then
					if j.Part0 == old then j.Part0 = p end
					if j.Part1 == old then j.Part1 = p end
					if j:IsA("Weld") and j.Part1 == p and j.Part0 == root then j.C0 = root.CFrame:ToObjectSpace(p.CFrame); j.C1 = CFrame.identity end
				end
			end
			old:Destroy()
			meshes[role] = em
			table.insert(lines, string.format("  %s: %d v, %d tris, size %.4f x %.4f x %.4f (OBJ # size within %.4f); centre (%.4f, %.4f, %.4f), the uploaded part's (%.4f, %.4f, %.4f): moved %.4f; size vs the uploaded part %.4f",
				role, #d.pos, #d.tris, p.Size.X, p.Size.Y, p.Size.Z, offObj, d.center.X, d.center.Y, d.center.Z, oldRel.X, oldRel.Y, oldRel.Z,
				(d.center - oldRel).Magnitude, maxAbs(p.Size - old.Size)))
			task.wait()
		end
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
		_G.R2_MESHES[CAR] = meshes
		local welded, noId = 0, {}
		for _, w in out:GetDescendants() do
			if w:IsA("Weld") and w.Part0 == root and w.Part1 and w.Part1.Parent == out
				and (root.CFrame * w.C0 * w.C1:Inverse()):FuzzyEq(w.Part1.CFrame, 1e-4) then
				welded += 1
			end
			if w:IsA("MeshPart") and w.MeshId == "" then table.insert(noId, w.Name) end
		end
		local preview = RS.RoadsterAssets:FindFirstChild("BodiesPreview")
		CH:SetWaypoint("Before round14 Solara wedge preview template")
		if not preview then
			preview = Instance.new("Folder")
			preview.Name = "BodiesPreview"
			preview:SetAttribute("PreviewOnly", "EditableMesh preview templates: NOT SAVE-SAFE, delete before a save")
			preview.Parent = RS.RoadsterAssets
		end
		local prev = preview:FindFirstChild(CAR)
		if prev then prev:Destroy() end
		out.Parent = preview
		CH:SetWaypoint("round14 Solara wedge preview template")
		table.insert(lines, string.format("%s: welds root -> part that hold the part where it stands %d; parts without an asset id: %s",
			out:GetFullName(), welded, table.concat(noId, ", ")))
	end)
	_G.R13_TPL = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
