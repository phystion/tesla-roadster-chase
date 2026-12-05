-- build/map/fallprops.lua: the fall prop library ServerStorage.MapProps.Fall, built from the
-- Beach City template's vegetation (untextured low-poly meshes, so they recolour cleanly).
-- Source: ServerStorage.MapSource.BeachCityRaw = build/extract/BeachCityRaw-trimmed.rbxm
-- (one each of Tree 1, Tree 2, Tree 3, Bush 2 and the four grass clump meshes), exported
-- read-only from D:/[Roblox Dev/Maps/Beach City Map Coastal Roleplay Environment.rbxl
-- (0 scripts). Import that rbxm into ServerStorage.MapSource if the folder is missing.
--   Tree1   tall cone-shaped deciduous tree (~42 tall)  foliage recoloured per tree (L.fallTree)
--   Tree3   two-clump round tree (~28 tall)
--   Palm    the template's palm (~40 tall; beach only)
--   Bush    low shrub; Grass1..Grass4 ground clumps
-- Every prop: pivot at the bottom centre, foliage parts named "Foliage" (no collision,
-- no queries), trunks named "Trunk" (collide).

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local V3, CF = L.V3, L.CF
local MAT = Enum.Material

local raw = ServerStorage:FindFirstChild("MapSource") and ServerStorage.MapSource:FindFirstChild("BeachCityRaw")
assert(raw, "import build/extract/BeachCityRaw-trimmed.rbxm into ServerStorage.MapSource first")
local props = L.folder(ServerStorage, "MapProps")
local lib = L.folder(props, "Fall", true)
local report = {}

local function prep(m: Model, name: string, foliageCollide: boolean?)
	m.Name = name
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("PackageLink") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	L.sanitize(m)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			local trunk = d.Material == MAT.Wood
			d.Name = if trunk then "Trunk" else "Foliage"
			if not trunk then
				-- not Grass: materials.lua overrides Grass with DP VEXA's green PBR grass, which
				-- would tint every autumn crown green
				d.Material = Enum.Material.SmoothPlastic -- LeafyGrass on a mesh smeared its texture
			end
			d.CanCollide = trunk or foliageCollide == true
			d.CanQuery = trunk
			d.CastShadow = true
		end
	end
	local cf, size = m:GetBoundingBox()
	local trunk = m:FindFirstChild("Trunk", true)
	local foot = V3(if trunk then trunk.Position.X else cf.X, cf.Y - size.Y / 2, if trunk then trunk.Position.Z else cf.Z)
	m.WorldPivot = CFrame.lookAt(foot, foot + V3(0, 0, -1))
	m:PivotTo(CF(0, 0, 0))
	m.Parent = lib
	table.insert(report, string.format("%s: %d parts, %.0fx%.0fx%.0f", name, L.count(m), size.X, size.Y, size.Z))
end

local tb = raw["Tree,Bush"]
prep(tb["Tree 2"]:Clone(), "Tree1") -- Beach City's "Tree 2": a tall cone of foliage
prep(tb["Tree 3"]:Clone(), "Tree3") -- two round clumps
prep(tb["Tree 1"]:Clone(), "Palm") -- Beach City's "Tree 1" is its beach palm (316 of them)
do
	-- Bush 2 is a leafy 2016 shrub mesh (430327350) sitting on a smooth faceted
	-- PolygonNature blob (6436439962, "Plant_Bush_03"); in plain olive the blob read as a
	-- lump covering the bush's foot (user, 2026-10-20: "bush models also have a weird part
	-- on the bottom covering the model"). Leaves only.
	local b = tb["Bush 2"]:Clone()
	for _, d in b:GetDescendants() do
		if d:IsA("MeshPart") and string.match(d.MeshId, "%d+$") == "6436439962" then
			d:Destroy()
		end
	end
	prep(b, "Bush")
end
for i, g in raw.Grass:GetChildren() do
	local m = Instance.new("Model")
	g:Clone().Parent = m
	prep(m, "Grass" .. i)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
end

local ids = {}
for _, d in lib:GetDescendants() do
	if d:IsA("MeshPart") then
		ids[string.match(d.MeshId, "%d+$") or "?"] = true
	end
end
local list = {}
for n in ids do
	table.insert(list, n)
end
table.sort(list)
lib:SetAttribute("AssetIds", table.concat(list, ","))
table.insert(report, "mesh ids: " .. table.concat(list, ","))
return table.concat(report, "\n")
