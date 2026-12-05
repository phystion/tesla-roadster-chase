-- round 2 (improve\BRIEF_Round2.md, part B.1): a remodelled car as a KitCar preview template in the LOCAL COPY cars2, built from its
-- modeller's OBJs (the kit_upload.lua form: "# center" / "# size", "v x y z r g b" relative to the centre, one "vn" per v, "f a/a/a",
-- one file per role: Paint, Trim, Accent, Interior, HeadLamp, TailLamp, Glass) as EditableMeshes, each made a MeshPart by
-- AssetService:CreateMeshPartAsync(Content.fromObject(mesh)). NOTHING IS UPLOADED. Such a MeshPart lives only in this Studio session's
-- edit mode: it is not saved with the place and does not survive a play test (run this again after reopening the place). The OBJ's own
-- normals are kept (hand-set normals survive).
-- Output: ReplicatedStorage.RoadsterAssets.BodiesPreview.<name> (an old one of that name there is replaced; RoadsterAssets.Bodies is
-- never touched), in the form tools\kit_from_meshes.lua makes (ChassisRoot, one MeshPart per role welded to it, unanchored, massless,
-- no collision / touch / query), with two differences, both because these OBJs are white everywhere:
--   Trim     KitRole "Trim" (KitCar paints it the row's `trim`; kit_from_meshes left it white for its vertex-coloured meshes)
--   Interior KitRole "Interior" (KitCar paints it the player's cabin colour; the row's `yoke` gives it Detail)
-- Glass: Material Glass, the kit templates' dark glass colour, no KitRole, at `glass` transparency.
-- ARGUMENTS (generic: one entry per car):
--   _G.R2_TPL_ARGS = { { name = "Nightfall", dir = "[UPDATE TREES/future-cars/improve/Nightfall/export/upload", glass = 0.2 }, ... }
--     name   the template's name under BodiesPreview (= the BodyKits row's `template`)
--     dir    the OBJ folder as a path under the project root (as on disk: brackets, spaces and \ are fine; it is URL-encoded here)
--     glass  the Glass role's Transparency (nil = 0.4), OR a table { <glass role> = transparency, ... } for a car with more than one
--            glass mesh (round 5: Nightfall's { Glass = 0.28, GlassRoof = 0.20 }): one MeshPart per key, each from <key>.obj
--     colors optional { Paint = {r,g,b}, Interior = {r,g,b} }: the template's own default colours (KitCar's applyCustomization
--            paints Paint / Interior from the equipped look when a car is built; stand_cars.lua `colors` shows the palette on a preview)
-- Then run this file; it starts a thread and returns at once; poll _G.R2_TPL (nil = running, else the report text).
-- _G.R2_MESHES[name][role] = the EditableMesh of that role (preview_check.lua reads the geometry from them).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local HS = game:GetService("HttpService")
local AS = game:GetService("AssetService")
local RS = game:GetService("ReplicatedStorage")
local CH = game:GetService("ChangeHistoryService")
local ROOT = "http://127.0.0.1:58761/"
local ARGS = _G.R2_TPL_ARGS
assert(type(ARGS) == "table" and #ARGS > 0, "set _G.R2_TPL_ARGS = { { name =, dir =, glass = }, ... }")
local function url(dir)
	local d = string.gsub(string.gsub(dir, "\\", "/"), "/+$", "")
	d = string.gsub(d, "%[", "%%5B")
	d = string.gsub(d, "%]", "%%5D")
	d = string.gsub(d, " ", "%%20")
	return ROOT .. d .. "/"
end
local WHITE = Color3.new(1, 1, 1)
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local GLASS = Color3.fromRGB(24, 26, 30) -- the kit templates' glass (what the TINT item tints from)
local SHADOW_MIN = 1.5
local ROLES = {
	{ role = "Paint", material = SMOOTH, color = Color3.fromRGB(160, 160, 160), kit = "Paint" },
	{ role = "Trim", material = SMOOTH, color = Color3.fromRGB(30, 31, 35), kit = "Trim" },
	{ role = "Accent", material = NEON, color = WHITE, kit = "Accent" },
	{ role = "Interior", material = SMOOTH, color = Color3.fromRGB(232, 226, 212), kit = "Interior" },
	{ role = "HeadLamp", material = NEON, color = WHITE, kit = "HeadLamp" },
	{ role = "TailLamp", material = NEON, color = WHITE, kit = "TailLamp" },
}
-- the car's roles: the six opaque ones, then one Glass-material part per glass mesh
local function rolesOf(car)
	local list = table.clone(ROLES)
	local glass = if type(car.glass) == "table" then car.glass else { Glass = car.glass or 0.4 }
	local keys = {}
	for k in glass do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in keys do
		list[#list + 1] = { role = k, material = Enum.Material.Glass, color = GLASS, transparency = glass[k] }
	end
	return list
end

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
			-- the forms "f a/a/a b/b/b c/c/c" (vertex, uv and normal share the index: kit_upload.lua reads the same way) and, since round 9a
			-- (Nightfall's round-5 OBJs), "f v//n v//n v//n" / "f v/t/n ...": each corner's own normal index
			local corners = {}
			for v, n in string.gmatch(string.sub(line, 3), "(%d+)/%d*/(%d+)") do
				corners[#corners + 1] = { tonumber(v), tonumber(n) }
			end
			assert(#corners == 3, "face not a triangle with normals: " .. line)
			d.tris[#d.tris + 1] = { corners[1][1], corners[2][1], corners[3][1], corners[1][2], corners[2][2], corners[3][2] }
		elseif string.sub(line, 1, 8) == "# center" then
			local n = nums(string.sub(line, 9))
			d.center = Vector3.new(n[1], n[2], n[3])
		elseif string.sub(line, 1, 6) == "# size" then
			local n = nums(string.sub(line, 7))
			d.size = Vector3.new(n[1], n[2], n[3])
		end
	end
	assert(#d.nrm > 0 and #d.pos > 0 and #d.tris > 0 and d.center and d.size, "bad OBJ " .. url)
	-- (round 9a) an OBJ written in the car's own frame (Nightfall's round 5: the vertex box's middle IS "# center", not 0) is moved to be
	-- relative to its centre: an EditableMesh part is drawn round its own origin, not re-centred, so such a mesh would stand off by
	-- its centre a second time
	local lo, hi = d.pos[1], d.pos[1]
	for _, p in d.pos do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	local mid = (lo + hi) / 2
	if d.center.Magnitude > 0.01 and (mid - d.center).Magnitude < 0.01 then
		for i, p in d.pos do
			d.pos[i] = p - d.center
		end
		d.shifted = true
	else
		assert(mid.Magnitude < 0.01, "OBJ vertices are neither centred nor in the car frame: " .. url)
	end
	return d
end

local function editable(d)
	local em = AS:CreateEditableMesh()
	assert(em, "CreateEditableMesh returned nil")
	local vid, nid = {}, {}
	for i, p in d.pos do
		vid[i] = em:AddVertex(p)
	end
	for i, n in d.nrm do
		nid[i] = em:AddNormal(if n.Magnitude > 1e-9 then n.Unit else Vector3.yAxis)
	end
	for _, t in d.tris do
		local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
		em:SetFaceNormals(f, { nid[t[4]], nid[t[5]], nid[t[6]] })
	end
	return em
end

local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

_G.R2_TPL = nil
_G.R2_MESHES = _G.R2_MESHES or {} -- the EditableMeshes, kept referenced for the session
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local preview = folder(folder(RS, "RoadsterAssets"), "BodiesPreview")
		for _, car in ARGS do
			local name = car.name
			assert(type(name) == "string" and type(car.dir) == "string", "each entry needs name and dir")
			car.base = url(car.dir)
			local out = Instance.new("Model")
			out.Name = name
			out:SetAttribute("PreviewOnly", "round2: EditableMesh parts from " .. car.dir .. "; not uploaded, not saved")
			local root = Instance.new("Part")
			root.Name = "ChassisRoot"
			root.Size = Vector3.new(0.4, 0.4, 0.4)
			root.CFrame = CFrame.identity
			root.Transparency = 1
			root.Anchored = true
			root.CanCollide = false
			root.CanTouch = false
			root.CanQuery = false
			root.CastShadow = false
			root.TopSurface = Enum.SurfaceType.Smooth
			root.BottomSurface = Enum.SurfaceType.Smooth
			root.Parent = out
			out.PrimaryPart = root
			local tris, worst = 0, 0
			local meshes = {}
			local colors = car.colors or {}
			for _, look in rolesOf(car) do
				local d = parseObj(car.base .. look.role .. ".obj")
				local em = editable(d)
				meshes[look.role] = em
				local p = AS:CreateMeshPartAsync(Content.fromObject(em), {
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
				local ds = p.Size - d.size
				local off = math.max(math.abs(ds.X), math.abs(ds.Y), math.abs(ds.Z))
				worst = math.max(worst, off)
				assert(off <= 0.02, name .. "/" .. look.role .. " size " .. tostring(p.Size) .. " is not the OBJ's " .. tostring(d.size))
				p.Name = look.role
				p.Material = look.material
				local rgb = colors[look.role]
				p.Color = if rgb then Color3.fromRGB(rgb[1], rgb[2], rgb[3]) else look.color
				p.Transparency = look.transparency or 0
				p.Anchored = false
				p.Massless = true
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.CastShadow = math.max(p.Size.X, p.Size.Y, p.Size.Z) >= SHADOW_MIN and look.material ~= Enum.Material.Glass
				if look.kit then p:SetAttribute("KitRole", look.kit) end
				p.CFrame = CFrame.new(d.center)
				p.Parent = out
				local w = Instance.new("Weld")
				w.Part0 = root
				w.Part1 = p
				w.C0 = root.CFrame:ToObjectSpace(p.CFrame)
				w.Parent = p
				tris += #d.tris
				table.insert(lines, string.format("  %s/%s: %d v, %d tris, size %.3f x %.3f x %.3f (OBJ's within %.4f)%s", name, look.role, #d.pos, #d.tris,
					p.Size.X, p.Size.Y, p.Size.Z, off, if d.shifted then ", car-frame OBJ moved to its centre" else ""))
				task.wait()
			end
			out.WorldPivot = CFrame.identity
			_G.R2_MESHES[name] = meshes
			local cf, size = out:GetBoundingBox()
			local old = preview:FindFirstChild(name)
			CH:SetWaypoint("Before round2 preview template " .. name)
			if old then old:Destroy() end
			out.Parent = preview
			CH:SetWaypoint("round2 preview template " .. name)
			table.insert(lines, string.format("%s: %d parts, %d tris, box centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f) -> %s", name, #out:GetChildren(), tris,
				cf.X, cf.Y, cf.Z, size.X, size.Y, size.Z, out:GetFullName()))
		end
	end)
	_G.R2_TPL = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
