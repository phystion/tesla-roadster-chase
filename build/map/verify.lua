-- build/map/verify.lua: checks the built map against RoadNetwork and the house rules.
--   * every edge: raycasts at every lane centre every 10 studs must hit collidable road
--     surface in workspace.Map within 1.2 studs of the expected lane height, and no
--     terrain may rise above that surface (+0.05; user 2026-10-21: grass over the highway)
--   * no studded surfaces, no studded material variants (PBR snow/asphalt variants are
--     fine), no decals/textures, no scripts; MaterialVariant names must exist in
--     MaterialService; light counts (PointLight/SpotLight, shadows on)
--   * every BasePart anchored; part counts per area
-- Returns a short text report.

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local map = workspace.Map
local out = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { map }
params.RespectCanCollide = true
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = true
local terrainOver = 0

local samples, fails = 0, {}
local byRoad = {}
for _, e in RN.Edges do
	local len = e.length
	local n = math.max(2, math.ceil(len / 10))
	local bad = 0
	for lane = 1, e.lanes do
		for k = 0, n do
			local cf = RN.edgeFrame(e, k / n, lane)
			local p = cf.Position
			local hit = workspace:Raycast(p + Vector3.yAxis * 4, Vector3.yAxis * -9, params)
			samples += 1
			local covered = nil
			if hit then
				local tr = workspace:Raycast(Vector3.new(p.X, hit.Position.Y + 40, p.Z), Vector3.yAxis * -41, terrainParams)
				if tr and tr.Position.Y > hit.Position.Y + 0.05 then
					covered = tr.Position.Y - hit.Position.Y
					terrainOver += 1
				end
			end
			if covered then
				bad += 1
				if #fails < 25 then
					table.insert(fails, string.format("%s %s-%s lane %d t=%.2f at (%.0f,%.1f,%.0f): terrain %.2f over the deck", e.road, e.a, e.b, lane, k / n, p.X, p.Y, p.Z, covered))
				end
			elseif not hit or math.abs(hit.Position.Y - p.Y) > 1.2 then
				bad += 1
				if #fails < 25 then
					table.insert(fails, string.format("%s %s-%s lane %d t=%.2f at (%.0f,%.1f,%.0f): %s", e.road, e.a, e.b, lane, k / n, p.X, p.Y, p.Z, if hit then hit.Instance:GetFullName() .. string.format(" y=%.1f", hit.Position.Y) else "no hit"))
				end
			end
		end
	end
	byRoad[e.road] = byRoad[e.road] or { 0, 0 }
	byRoad[e.road][1] += 1
	if bad > 0 then
		byRoad[e.road][2] += 1
	end
end
local s = RN.stats()
table.insert(out, string.format("RoadNetwork: %d nodes, %d edges, %.0f studs (highway %.0f, road %.0f, dirt %.0f)", s.nodes, s.edges, s.length, s.highway, s.road, s.dirt))
table.insert(out, string.format("raycast samples %d, failing samples listed below: %d (terrain over a deck: %d)", samples, #fails, terrainOver))
for road, v in byRoad do
	table.insert(out, string.format("  %s: %d edges, %d with misses", road, v[1], v[2]))
end
for _, f in fails do
	table.insert(out, "  MISS " .. f)
end

-- house rules
local studs, variants, decals, scripts, unanchored, parts = 0, 0, 0, 0, 0, 0
local missingMV, lights, shadowLights = {}, 0, 0
local known = {}
for _, v in game:GetService("MaterialService"):GetDescendants() do
	if v:IsA("MaterialVariant") then
		known[v.Name] = true
	end
end
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
		for _, f in FACES do
			if (d :: any)[f] ~= Enum.SurfaceType.Smooth then
				studs += 1
			end
		end
		if d.MaterialVariant ~= "" then
			if string.find(string.lower(d.MaterialVariant), "stud") then
				variants += 1
			end
			if not known[d.MaterialVariant] then
				missingMV[d.MaterialVariant] = true
			end
		end
		if not d.Anchored then
			unanchored += 1
		end
	elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
		lights += 1
		if (d :: any).Shadows then
			shadowLights += 1
		end
	elseif d:IsA("Decal") or d:IsA("Texture") then
		decals += 1
	elseif d:IsA("LuaSourceContainer") or d:IsA("PackageLink") then
		scripts += 1
	end
end
table.insert(out, string.format("rules: non-smooth faces %d, studded variants %d, decals/textures %d, scripts %d, unanchored %d", studs, variants, decals, scripts, unanchored))
local mm = {}
for n in missingMV do
	table.insert(mm, n)
end
table.insert(out, string.format("lights %d (with shadows %d); unknown MaterialVariants: %s", lights, shadowLights, if #mm > 0 then table.concat(mm, ", ") else "none"))
local counts = {}
for _, c in map:GetChildren() do
	table.insert(counts, c.Name .. " " .. L.count(c))
end
table.insert(out, "parts " .. parts .. ": " .. table.concat(counts, ", "))
local tags = {}
for _, t in { "Stick", "Ramp", "Hideout", "StuntGate", "PlayerSpawn", "PoliceSpawn", "Breakable", "GarageZone" } do
	table.insert(tags, t .. " " .. #CollectionService:GetTagged(t))
end
table.insert(out, "tags: " .. table.concat(tags, ", "))
local home = 0
for _, p in CollectionService:GetTagged("PlayerSpawn") do
	if p:GetAttribute("Area") == "Home" then
		home += 1
	end
end
local zone = CollectionService:GetTagged("GarageZone")[1]
table.insert(out, string.format("Home spawns %d; GarageZone %s", home, if zone then tostring(zone.Position) else "missing"))
return table.concat(out, "\n")
