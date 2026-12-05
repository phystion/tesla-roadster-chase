--!strict
-- MapData ([MAPS] Testing Server: in place of the main game's generated UI/MapData, which is the MAIN map's ground). The ground
-- layer of UI/Minimap and UI/WorldMap for whichever map this place holds (user: "Minimap per map"):
--   * ReplicatedStorage.MapsMap (made per map by maps-server/tools/mapscan.lua: the ground a car can reach from the spawns, as
--     rectangles of grid cells) -> `mapsGround`, rects { cx, cz, w, h, 0 } in studs, which UI/MapLayers draws in the road colour
--     (its "mapsGround" layer: maps-server/tools/patches.py), and `bounds` = their extent + Margin.
--   * no scan in this place: no ground, and `bounds` = Workspace.Map's WorldMin / WorldMax (the car still shows on an empty map).
-- No districts, no buildings, no water: nothing here knows them for a foreign map. Pure data once required.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MARGIN = 300 -- studs of empty map round the ground
local OVERLAP = 0.08 -- each rectangle this share of a cell larger, so no hairline shows between neighbours

local MapData: any = { districts = {}, mapsGround = {} }

local src = ReplicatedStorage:FindFirstChild("MapsMap") or ReplicatedStorage:WaitForChild("MapsMap", 3)
local ok, scan = pcall(function(): any
	return if src and src:IsA("ModuleScript") then require(src) else nil
end)
if ok and type(scan) == "table" and type(scan.rects) == "string" and type(scan.cell) == "number" then
	local S, ox, oz = scan.cell, tonumber(scan.ox) or 0, tonumber(scan.oz) or 0
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for a, b, c, d in string.gmatch(scan.rects, "(-?%d+),(-?%d+),(-?%d+),(-?%d+)") do
		local ix0, iz0, ix1, iz1 = tonumber(a) :: number, tonumber(b) :: number, tonumber(c) :: number, tonumber(d) :: number
		local wx0, wz0, wx1, wz1 = ox + ix0 * S, oz + iz0 * S, ox + (ix1 + 1) * S, oz + (iz1 + 1) * S
		table.insert(MapData.mapsGround, { (wx0 + wx1) / 2, (wz0 + wz1) / 2, wx1 - wx0 + S * OVERLAP, wz1 - wz0 + S * OVERLAP, 0 })
		x0, z0, x1, z1 = math.min(x0, wx0), math.min(z0, wz0), math.max(x1, wx1), math.max(z1, wz1)
	end
	if #MapData.mapsGround > 0 then
		MapData.bounds = { x0 - MARGIN, z0 - MARGIN, x1 + MARGIN, z1 + MARGIN }
	end
	MapData.cell = S
end
if not MapData.bounds then
	local map = workspace:FindFirstChild("Map")
	local mn, mx = map and map:GetAttribute("WorldMin"), map and map:GetAttribute("WorldMax")
	if typeof(mn) == "Vector3" and typeof(mx) == "Vector3" then
		MapData.bounds = { mn.X, mn.Z, mx.X, mx.Z }
	end
end

return MapData
