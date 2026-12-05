-- m4_view_dump.luau (contract M4, MAP NAMES 2026-11-24): the REAL UI/WorldMap (with the REAL UI/MapRoadNames,
-- UI/MinimapPOI, UI/MapData, UI/MapIcons, UI/UIKit, Shared/RoadNetwork, Shared/BankHeist, Shared/Activities) run on
-- M2's stand-ins (m2_env.luau) at each view asked, and what it put on the map, as JSON for m4_picture.py:
--   the road labels MapRoadNames placed (text, spot, turn, size, kind), the words placeNames showed (text, spot, row,
--   size, rank), every place badge / mark (spot, size, icon, colour, quiet), the window, the zoom.
-- And the names the minimap's build makes (UI/MinimapPOI's own rule) with their spots.
-- Only the ground (UI/MapLayers) is a stand-in: the picture draws it from UI/MapData itself.
-- Run: lune run m4_view_dump.luau <project root> <UI dir (from the root)> <views.json> <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")

local ROOT, UIDIR, VIEWS, OUT = process.args[1], process.args[2], process.args[3], process.args[4]
local views = serde.decode("json", fs.readFile(VIEWS))
local Color3, Vector2, Vector3 = roblox.Color3, roblox.Vector2, roblox.Vector3

local function run(phone: boolean, list: { any }): { any }
	local E = Env.new({
		root = ROOT,
		ui = {
			UIKit = "src/Client/UI/UIKit.lua",
			MapIcons = "src/Client/UI/MapIcons.lua",
			MapMarkers = "src/Client/UI/MapMarkers.lua",
			MinimapPOI = UIDIR .. "/MinimapPOI.lua",
			MapData = UIDIR .. "/MapData.lua",
			MapRoadNames = UIDIR .. "/MapRoadNames.lua",
			Minimap = "src/Client/UI/Minimap.lua",
			WorldMap = UIDIR .. "/WorldMap.lua",
		},
		shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua", RoadNetwork = "src/Shared/RoadNetwork.lua" },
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
	local MapData = E.ui("MapData")
	local mb = MapData.bounds
	E.module(E.sharedFolder, "CopView", { value = { shows = function()
		return true
	end } })
	E.module(E.uiFolder, "PanelHost", { value = { current = function()
		return nil
	end, cursorAt = function() end, cursorOff = function() end } })
	E.module(E.uiFolder, "MapLayers", { value = {
		C = { land = Color3.fromRGB(34, 47, 39) },
		world = function()
			return mb[1], mb[2], mb[3], mb[4]
		end,
		new = function()
			return { show = function()
				return false
			end, zoom = function() end, destroy = function() end }
		end,
	} })
	local POI = E.ui("MinimapPOI")
	local WM = E.ui("WorldMap")
	WM.debugParent = E.coreGui
	WM.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local out = {}
	for _, v in list do
		WM.debugScreen = Vector2.new(v.screen[1], v.screen[2])
		local S = WM.preview(Env.fakeUI(phone), { cx = v.cx, cz = v.cz, k = v.k or 0.0001 })
		local res: any = { name = v.name, phone = phone, k = S.view.k, cx = S.view.cx, cz = S.view.cz, winW = S.winW, winH = S.winH, kMin = S.kMin,
			roads = {}, words = {}, places = {} }
		for _, lb in (S.roads.last or {}) :: { any } do
			table.insert(res.roads, { t = lb.text, x = lb.x, z = lb.z, rot = lb.rot, w = lb.w, h = lb.h, size = lb.size, kind = lb.kind })
		end
		local rankOf = POI.rankOf
		local byId = {}
		for _, d in POI.DISTRICTS do
			byId[d.id] = d
		end
		for _, nm in S.names do
			if nm.word.Visible then
				local d = byId[nm.id]
				table.insert(res.words, { t = nm.word.Text, x = nm.pos.X, z = nm.pos.Z, dz = nm.dz or 0, size = nm.word.TextSize, half = nm.half, hh = nm.hh,
					rank = d and d.rank or "legacy" })
			end
		end
		res.wordsAll = #S.names
		for _, it in S.places do
			local p = it.p or {}
			table.insert(res.places, { id = it.id, x = it.pos.X, z = it.pos.Z, d = it.d, minor = it.minor == true })
		end
		table.insert(out, res)
		WM.debugDestroy()
		print(("  %s%s: k %.4f, window %d x %d, %d road labels, %d of %d words"):format(v.name, if phone then " (phone)" else "", res.k, res.winW, res.winH,
			#res.roads, #res.words, res.wordsAll))
	end
	-- the minimap's names (its build: a ranked row only when its rank has `mini`)
	local mini = {}
	for _, d in POI.DISTRICTS do
		local rk = if POI.rankOf then POI.rankOf(d) else nil
		local at = if rk and not rk.mini then nil elseif POI.anchorOf then POI.anchorOf(d) else POI.anchor(d.id)
		if at and not d.icon then
			table.insert(mini, { t = d.label, x = at.X, z = at.Z, rank = d.rank or "legacy" })
		end
	end
	local places = {}
	for _, p in POI.places() do
		local at = POI.placePos(p)
		if at then
			local lit = POI.placeLit(p)
			local c = POI.placeColor(p, lit)
			table.insert(places, { id = p.id, kind = p.kind, icon = p.icon, x = at.X, z = at.Z, quiet = p.quiet == true, minor = p.minor == true, lit = lit,
				color = { c.R, c.G, c.B }, name = p.name })
		end
	end
	-- the ground (UI/MapData's rects, as UI/MapLayers draws them) and the roads (Shared/RoadNetwork's edges), for drawing
	local function rects(list: any): { any }
		local o = {}
		for _, r in (if type(list) == "table" then list else {}) :: { any } do
			if type(r) == "table" and type(r[1]) == "number" and type(r[4]) == "number" then
				table.insert(o, { r[1], r[2], r[3], r[4], r[5] or 0 })
			end
		end
		return o
	end
	local ground = { bounds = mb }
	for _, key in { "forest", "park", "sand", "water", "urban", "structures", "buildings" } do
		ground[key] = rects(MapData[key])
	end
	local RN = E.shared("RoadNetwork")
	local edges = {}
	for _, e in RN.Edges do
		local A, B = RN.Nodes[e.a or e[1]], RN.Nodes[e.b or e[2]]
		if A and B then
			local kind = e.kind or "road"
			table.insert(edges, { A.X, A.Z, B.X, B.Z, kind, tonumber(e.width) or RN.Width[kind] or 36, e.under == true, (A.Y + B.Y) / 2 })
		end
	end
	return { views = out, mini = mini, places = places, warnings = E.warnings, ground = ground, edges = edges }
end

local pcList, phoneList = {}, {}
for _, v in views do
	table.insert(if v.phone then phoneList else pcList, v)
end
local res = { pc = run(false, pcList), phone = run(true, phoneList) }
fs.writeFile(OUT, serde.encode("json", res))
print(("m4_view_dump: %d PC views, %d phone views -> %s (%d warnings)"):format(#pcList, #phoneList, OUT, #res.pc.warnings + #res.phone.warnings))
