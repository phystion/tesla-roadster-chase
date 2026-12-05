-- m2_map_dump.luau (contract M2; after m1_map_dump.luau): what m2_picture.py needs for the big map's outline with every badge placed, as JSON:
-- the world's bounds and ground (UI/MapData: water, sand, forest, parks, paving), the roads (Shared/RoadNetwork), the
-- district names and their anchors, and EVERY PLACE THE STAGED UI/MinimapPOI DRAWS (the real module run on the stand-ins
-- of m2_env.luau with every store's and place's folder standing): id, kind, icon, minor, colour, spot, lit, name.
-- Run: lune run m2_map_dump.luau <project root> <stage root> <out.json>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")

local ROOT, STAGE, OUT = process.args[1], process.args[2], process.args[3]

local E = Env.new({
	root = ROOT,
	ui = {
		UIKit = "src/Client/UI/UIKit.lua",
		MapIcons = STAGE .. "/src/Client/UI/MapIcons.lua",
		MapMarkers = "src/Client/UI/MapMarkers.lua",
		MinimapPOI = STAGE .. "/src/Client/UI/MinimapPOI.lua",
		MapData = "src/Client/UI/MapData.lua",
	},
	shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua" },
})
local BH, AC = E.shared("BankHeist"), E.shared("Activities")
for _, row in BH.Places do
	if row.kind == "store" then
		E.folder("Map", "Stores", row.id)
	end
end
for _, row in AC.Places do
	E.folder("Map", "MXLand", "Activities", row.id)
end
local POI = E.ui("MinimapPOI")
local MapData = E.ui("MapData")

local places = {}
for _, p in POI.places() do
	local at = POI.placePos(p)
	local lit = POI.placeLit(p)
	local c = POI.placeColor(p, lit)
	table.insert(places, { id = p.id, kind = p.kind, icon = p.icon, minor = p.minor == true, x = at.X, z = at.Z, y = at.Y, lit = lit, color = { c.R, c.G, c.B }, name = p.name })
end
-- The district names as the REAL staged UI/WorldMap places them at its whole-world zoom (placeNames: a name gives way to
-- a badge; some do not show at that zoom, as before the badges): which show, and how many units over / under their
-- anchor. Stand-ins as in m2_check.luau (no ground, no road names, nothing open).
local Color3, Vector2, Vector3 = roblox.Color3, roblox.Vector2, roblox.Vector3
E.module(E.uiFolder, "Minimap", "src/Client/UI/Minimap.lua")
E.module(E.uiFolder, "WorldMap", STAGE .. "/src/Client/UI/WorldMap.lua")
E.module(E.sharedFolder, "CopView", { value = { shows = function()
	return true
end } })
E.module(E.uiFolder, "PanelHost", { value = {
	current = function()
		return nil
	end,
	cursorAt = function() end,
	cursorOff = function() end,
} })
local mb = MapData.bounds
E.module(E.uiFolder, "MapLayers", { value = {
	C = { land = Color3.fromRGB(34, 47, 39) },
	world = function()
		return mb[1], mb[2], mb[3], mb[4]
	end,
	new = function()
		return {
			show = function()
				return false
			end,
			zoom = function() end,
			destroy = function() end,
		}
	end,
} })
E.module(E.uiFolder, "MapRoadNames", { value = {
	new = function()
		return { shown = 0, pool = {}, show = function() end, destroy = function() end }
	end,
} })
local WM = E.ui("WorldMap")
WM.debugParent = E.coreGui
WM.debugScreen = Vector2.new(1280, 720)
WM.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
local S = WM.preview(Env.fakeUI(false), { cx = (mb[1] + mb[3]) / 2, cz = (mb[2] + mb[4]) / 2, k = 0.0001 })
local districts = {}
local shownNames = 0
for _, nm in S.names do
	local label = nm.word.Text
	local vis = nm.word.Visible
	if vis then
		shownNames += 1
	end
	table.insert(districts, { id = nm.id, label = label, x = nm.pos.X, z = nm.pos.Z, shown = vis, dz = nm.dz or 0 })
end
local world = { k = S.view.k, kMin = S.kMin, winW = S.winW, winH = S.winH, dM = S.dM, dQ = S.dQ, names = shownNames, sizes = {} }
for _, it in S.places do
	world.sizes[it.id] = it.d
end
WM.debugDestroy()

-- the roads: Shared/RoadNetwork is pure data built with Vector3
local src = fs.readFile(ROOT .. "/src/Shared/RoadNetwork.lua")
local RN = luau.load(src, { debugName = "RoadNetwork", environment = { Vector3 = roblox.Vector3, CFrame = roblox.CFrame, typeof = E.typeof, warn = function() end } })()
local roads = {}
for _, e in RN.Edges do
	local A, B = RN.Nodes[e.a or e[1]], RN.Nodes[e.b or e[2]]
	if A and B then
		local kind = e.kind or "road"
		local width = tonumber(e.width) or (if kind == "highway" then 66 elseif kind == "dirt" then 28 else 36)
		table.insert(roads, { A.X, A.Z, B.X, B.Z, kind, width, e.under == true })
	end
end

local function rects(list: any): { any }
	local out = {}
	if type(list) == "table" then
		for _, r in list do
			if type(r) == "table" and type(r[1]) == "number" and type(r[4]) == "number" then
				table.insert(out, { r[1], r[2], r[3], r[4], r[5] or 0 })
			end
		end
	end
	return out
end

local data = {
	bounds = MapData.bounds,
	water = rects(MapData.water), sand = rects(MapData.sand), forest = rects(MapData.forest), park = rects(MapData.park), urban = rects(MapData.urban),
	roads = roads, places = places, districts = districts,
	sizes = { quiet = POI.QUIET }, world = world,
	warnings = E.warnings,
}
print(string.format("  the world map at its whole-world zoom: k %.5f units a stud, window %d x %d units, badges %d / %d, %d of %d district names shown",
	world.k, world.winW, world.winH, world.dM, world.dQ, world.names, #districts))
fs.writeFile(OUT, serde.encode("json", data))
print(string.format("m2_map_dump: %d places, %d district names, %d road edges, water %d, sand %d, urban %d -> %s (%d warnings)", #places, #districts, #roads,
	#data.water, #data.sand, #data.urban, OUT, #E.warnings))
