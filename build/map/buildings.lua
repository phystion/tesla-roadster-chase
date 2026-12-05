-- build/map/buildings.lua: the building library ServerStorage.MapProps.Buildings, from two
-- free Roblox-made Creator Store kits (creator Roblox, verified; inserted with insert_asset,
-- which sanitised them; this step strips anything executable or interactive again):
--   Modular Building Kit - Modern City  13168370735 (2023-04-18): its 11 PrefabBuildings
--     (A..K, "Model"): brick/glass/metal-panel facades with window frames, cornices,
--     awnings, balconies, fire escapes, AC units, storefronts. -> Buildings.Prefab.<name>
--   City Building Pack                   6418277837 (2021-02-19): 12 complete MeshPart
--     buildings (offices, brick towers, glass towers). -> Buildings.Pack.<name>
-- Sources are ServerStorage.MapSource["Modular Building Kit - Modern City"] and
-- ["City Building Pack"]; if missing, insert those ids into ServerStorage.MapSource again
-- (insert_asset) and rerun. Every building gets its pivot at the bottom centre with
-- LookVector = its front (-Z of the source model) and attributes Width/Depth/Height.
-- Executable or interactive bits removed: scripts, sounds, click/proximity triggers, seats
-- (destroyed), invisible trigger parts. Decals (the kit's grime overlays) are kept; they
-- are not studs. Every Part face is set Smooth.

local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local V3, CF = L.V3, L.CF

local src = ServerStorage.MapSource
local kit = src:FindFirstChild("Modular Building Kit - Modern City")
local pack = src:FindFirstChild("City Building Pack")
assert(kit and pack, "insert Creator Store 13168370735 and 6418277837 into ServerStorage.MapSource first")
local props = L.folder(ServerStorage, "MapProps")
local lib = L.folder(props, "Buildings", true)
local fPrefab = L.folder(lib, "Prefab")
local fPack = L.folder(lib, "Pack")
local report = {}

local DROP = {
	Script = true, LocalScript = true, ModuleScript = true, PackageLink = true, Sound = true, ClickDetector = true,
	ProximityPrompt = true, Seat = true, VehicleSeat = true, Camera = true, Animation = true, Fire = true, Smoke = true,
}
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

local function prep(m: Model, name: string, folder: Instance)
	m.Name = name
	-- heavy loose set dressing (plants, crates, bikes) only where it is a lot of parts
	for _, d in m:GetDescendants() do
		if d:IsA("Folder") and d.Name == "Set_Dressing" then
			local n = 0
			for _, x in d:GetDescendants() do
				if x:IsA("BasePart") then
					n += 1
				end
			end
			if n > 30 then
				d:Destroy()
			end
		end
	end
	for _, d in m:GetDescendants() do
		if DROP[d.ClassName] or d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Transparency >= 0.99 and #d:GetChildren() == 0 then
				d:Destroy() -- invisible triggers
			else
				d.Anchored = true
				d.CanTouch = false
				if d.Material == Enum.Material.Neon then
					d.Material = Enum.Material.SmoothPlastic -- the packs' Neon light meshes (user: no Neon lights)
				end
				-- the kit's fire-escape planters: soil in CrackedLava glowed like lava, and the
				-- fibre baskets in Grass took DP VEXA's green PBR grass (materials.lua override)
				if d.Material == Enum.Material.CrackedLava then
					d.Material = Enum.Material.Ground
					d.Color = Color3.fromRGB(78, 60, 46)
				elseif d.Material == Enum.Material.Grass then
					d.Material = Enum.Material.Wood
					d.Color = Color3.fromRGB(116, 86, 56)
				end
				for _, f in FACES do
					(d :: any)[f] = Enum.SurfaceType.Smooth
				end
				local big = d.Size.Magnitude > 6
				d.CanCollide = big
				d.CanQuery = big
				if d.Size.Magnitude < 3 then
					d.CastShadow = false
				end
			end
		end
	end
	-- a darker, more uniform grade on the kit's painted facades (keeps downtown dark and modern)
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			pcall(function()
				(d :: any).Color = Color3.fromRGB(136, 136, 140)
			end)
		end
	end
	local cf, size = m:GetBoundingBox()
	local rot = cf - cf.Position
	local bottom = V3(cf.X, cf.Y - size.Y / 2, cf.Z)
	m.WorldPivot = CFrame.new(bottom) * rot
	m:PivotTo(CF(0, 0, 0))
	m:SetAttribute("Width", size.X)
	m:SetAttribute("Height", size.Y)
	m:SetAttribute("Depth", size.Z)
	m:SetAttribute("Kind", folder.Name)
	m.Parent = folder
	local n = L.count(m)
	table.insert(report, string.format("%s/%s: %d parts, %.0fx%.0fx%.0f", folder.Name, name, n, size.X, size.Y, size.Z))
end

for _, b in kit.PrefabBuildings:GetChildren() do
	prep(b:Clone(), if b.Name == "Model" then "M" else b.Name, fPrefab)
	task.wait()
end
for _, b in pack:GetChildren() do
	if b:IsA("Model") and string.match(b.Name, "^building_%d+$") then
		prep(b:Clone(), b.Name, fPack)
	end
end
lib:SetAttribute("Sources", "Roblox Modular Building Kit 13168370735 (2023-04-18); Roblox City Building Pack 6418277837 (2021-02-19)")
return table.concat(report, "\n")
