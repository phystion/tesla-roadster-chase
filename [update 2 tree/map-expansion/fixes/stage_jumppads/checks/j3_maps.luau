--!nocheck
-- fixes/stage_jumppads/checks/j3_maps.luau (J3 2026-11-28; Lune 0.10.5): THE MAPS WITHOUT THE TEN. The REAL UI/MinimapPOI,
-- UI/WorldMap (+ MapData, MapRoadNames, MapMarkers, Minimap, UIKit, Shared/RoadNetwork, BankHeist) on M2's stand-ins
-- (tools/m2_env.luau), twice: TODAY = today's src (Shared/Activities with 25 rows, UI/MapIcons with act_pad) and STAGED = the
-- staged Shared/Activities and UI/MapIcons. Every place's folder stands in both.
--   1 badges   MinimapPOI.PLACES: staged = today's less exactly the ten Act_PAD_* rows; every other row the same (id, kind,
--              icon, colour, spot, name, minor, quiet, stands); CAR GOLF's badge still there (icon act_golf, at its start)
--   2 names    MinimapPOI.DISTRICTS: staged = today's less exactly the ten pads' names (rank "activity"); every other row the
--              same (label, rank, anchor); no label of the ten anywhere
--   3 icons    MapIcons: act_pad gone, nothing that a badge asks for is missing (every PLACES icon is drawn), every other
--              icon draws exactly the same frames as today's
--   4 big map  WorldMap.preview at three zooms on PC: the places and words it shows = today's less the ten (and words that
--              the ten's badges pushed aside may now stand at their own spot: listed, not failed)
-- Run: lune run j3_maps.luau        (exit 1 on a failure)
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local Env = require("../../../tools/m2_env")
local Color3, Vector2, Vector3 = roblox.Color3, roblox.Vector2, roblox.Vector3

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape"
local STAGE = "[update 2 tree/map-expansion/fixes/stage_jumppads/src"
local TEN = { "PAD_ROADJUMP", "PAD_MESA", "PAD_FARMDARTS", "PAD_SEADARTS", "PAD_RINGTOSS", "PAD_SALTHOP", "PAD_FROSTDARTS", "PAD_RIDGEHOP", "PAD_DUNEHOP", "PAD_LAGOON" }
local NAMES = { "ROAD JUMP", "MESA HOP", "FARM DARTS", "SEA DARTS", "RING TOSS", "SALT HOP", "FROST DARTS", "RIDGE HOP", "DUNE HOP", "LAGOON DARTS" }
local tenSet, nameSet = {}, {}
for _, id in TEN do
	tenSet["Act_" .. id] = true
end
for _, n in NAMES do
	nameSet[n] = true
end

local passed, failed = 0, 0
local fails = {}
local function ok(cond: boolean, what: string)
	if cond then
		passed += 1
	else
		failed += 1
		table.insert(fails, what)
	end
end
local function s(v: any): string
	local t = typeof(v)
	if t == "Vector3" then
		return ("V(%.3f,%.3f,%.3f)"):format(v.X, v.Y, v.Z)
	elseif t == "Color3" then
		return ("C(%d,%d,%d)"):format(math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5))
	elseif t == "table" then
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local out = {}
		for _, k in keys do
			if k ~= "place" then
				table.insert(out, tostring(k) .. "=" .. s(v[k]))
			end
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

local function open(activities: string, mapIcons: string): any
	local E = Env.new({
		root = ROOT,
		ui = {
			UIKit = "src/Client/UI/UIKit.lua",
			MapIcons = mapIcons,
			MapMarkers = "src/Client/UI/MapMarkers.lua",
			MinimapPOI = "src/Client/UI/MinimapPOI.lua",
			MapData = "src/Client/UI/MapData.lua",
			MapRoadNames = "src/Client/UI/MapRoadNames.lua",
			Minimap = "src/Client/UI/Minimap.lua",
			WorldMap = "src/Client/UI/WorldMap.lua",
		},
		shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = activities, RoadNetwork = "src/Shared/RoadNetwork.lua" },
	})
	for _, row in E.shared("BankHeist").Places do
		if row.kind == "store" then
			E.folder("Map", "Stores", row.id)
		end
	end
	-- every place's folder of TODAY's rows (the staged world has the ten's folders too: the badges must go by the rows)
	for _, id in { "LABS_MAGROLL", "LABS_ZEROG", "LABS_CANNON", "LABS_HOLO", "TT_MUDLARK", "TT_DOCKSIDE", "TT_FROSTBITE", "TT_SKYCLIMB", "GOLF_UPLAND", "BOWL_ICE",
		"UP_DUSTDEVIL", "UP_WINDFALL", "UP_GULLLIFT", "UP_SNOWSPOUT", "UP_WATERSPOUT", table.unpack(TEN) } do
		E.folder("Map", "MXLand", "Activities", id)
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
	local Icons = E.ui("MapIcons")
	local WM = E.ui("WorldMap")
	WM.debugParent = E.coreGui
	WM.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	return { E = E, POI = POI, Icons = Icons, WM = WM }
end

local T = open("src/Shared/Activities.lua", "src/Client/UI/MapIcons.lua")
local S = open(STAGE .. "/Shared/Activities.lua", STAGE .. "/Client/UI/MapIcons.lua")

-- 1 badges
do
	local tp, sp = {}, {}
	for _, p in T.POI.PLACES do
		tp[p.id] = s(p)
	end
	for _, p in S.POI.PLACES do
		sp[p.id] = s(p)
	end
	local tn, sn, gone, same, diff, extra = 0, 0, 0, 0, 0, 0
	for id in tp do
		tn += 1
		if tenSet[id] then
			gone += if sp[id] == nil then 1 else 0
		elseif sp[id] == tp[id] then
			same += 1
		else
			diff += 1
			table.insert(fails, "badge changed: " .. id)
		end
	end
	for id in sp do
		sn += 1
		if not tp[id] then
			extra += 1
		end
	end
	ok(gone == 10, ("1 badges: the ten Act_PAD_* gone (%d)"):format(gone))
	ok(diff == 0 and extra == 0, ("1 badges: every other badge the same (%d same, %d changed, %d new)"):format(same, diff, extra))
	ok(sn == tn - 10, ("1 badges: %d today, %d staged"):format(tn, sn))
	local g = nil
	for _, p in S.POI.PLACES do
		if p.id == "Act_GOLF_UPLAND" then
			g = p
		end
	end
	ok(g ~= nil and g.icon == "act_golf" and g.name == "CAR GOLF", "1 badges: CAR GOLF's badge stays (act_golf, its name)")
	local labs = nil
	for _, p in S.POI.PLACES do
		if p.id == "Act_LABS" then
			labs = p
		end
	end
	ok(labs ~= nil and table.find(labs.standsAny, "LABS_CANNON") ~= nil, "1 badges: ROADSTER LABS' one badge still counts the rail cannon")
	print(("1 badges: today %d, staged %d (the ten gone, %d the same)"):format(tn, sn, same))
end

-- 2 names
do
	local function rows(P)
		local out, order = {}, {}
		for _, d in P.POI.DISTRICTS do
			out[d.id] = s({ label = d.label, rank = d.rank, at = d.at })
			table.insert(order, d.id)
		end
		return out, order
	end
	local tr, to = rows(T)
	local sr, so = rows(S)
	local gone, same, diff = 0, 0, 0
	for id, v in tr do
		if tenSet[string.gsub(id, "^Name_", "")] then
			gone += if sr[id] == nil then 1 else 0
		elseif sr[id] == v then
			same += 1
		else
			diff += 1
			table.insert(fails, "name changed: " .. id)
		end
	end
	local leftNames = 0
	for _, d in S.POI.DISTRICTS do
		if nameSet[d.label] then
			leftNames += 1
		end
	end
	local order = {}
	for _, id in to do
		if sr[id] then
			table.insert(order, id)
		end
	end
	ok(gone == 10, ("2 names: the ten names gone (%d)"):format(gone))
	ok(diff == 0, ("2 names: every other name the same (%d same, %d changed)"):format(same, diff))
	ok(#so == #to - 10 and table.concat(order, ",") == table.concat(so, ","), "2 names: the others in today's order, none new")
	ok(leftNames == 0, "2 names: no label of the ten anywhere")
	print(("2 names: today %d rows, staged %d"):format(#to, #so))
end

-- 3 icons
do
	ok(T.Icons.has("act_pad") and not S.Icons.has("act_pad"), "3 icons: act_pad gone (today it was there)")
	ok(table.find(S.Icons.NAMES, "act_pad") == nil and #S.Icons.NAMES == #T.Icons.NAMES - 1, "3 icons: the sheet's list less act_pad")
	local missing = 0
	for _, p in S.POI.PLACES do
		if p.icon and not S.Icons.has(p.icon) then
			missing += 1
			table.insert(fails, "a badge asks for an icon that is not drawn: " .. tostring(p.icon))
		end
	end
	ok(missing == 0, "3 icons: every badge's icon is drawn")
	-- each other icon: the same frames (sizes, positions, colours, rotations) as today's
	local function draw(M, name)
		local h = M.Icons.draw(name, nil, 24, Color3.fromRGB(255, 255, 255))
		local out = {}
		local function walk(x, depth)
			for _, c in x:GetChildren() do
				table.insert(out, ("%d %s %s %s %s %s"):format(depth, c.ClassName, s(c.Size), s(c.Position), tostring(c.Rotation), s(c.BackgroundColor3)))
				walk(c, depth + 1)
			end
		end
		walk(h, 0)
		return table.concat(out, "\n")
	end
	local same = 0
	for _, name in S.Icons.NAMES do
		if draw(T, name) == draw(S, name) then
			same += 1
		else
			table.insert(fails, "icon draws differently: " .. name)
		end
	end
	ok(same == #S.Icons.NAMES, ("3 icons: %d of %d icons draw the same frames as today's"):format(same, #S.Icons.NAMES))
end

-- 4 the big map
do
	local function view(M, k, cx, cz)
		M.WM.debugScreen = Vector2.new(1280, 720)
		local St = M.WM.preview(Env.fakeUI(false), { cx = cx, cz = cz, k = k })
		local places, words = {}, {}
		for _, it in St.places do
			places[it.id] = true
		end
		for _, nm in St.names do
			if nm.word.Visible then
				words[nm.id] = ("%s@%.0f,%.0f"):format(nm.word.Text, nm.pos.X, nm.pos.Z)
			end
		end
		M.WM.debugDestroy()
		return places, words
	end
	for _, v in { { 0.03, 3000, -500 }, { 0.12, -3000, -3400 }, { 0.3, 13350, -6800 } } do
		local tp, tw = view(T, v[1], v[2], v[3])
		local sp, sw = view(S, v[1], v[2], v[3])
		local badPlace, moved = 0, {}
		for id in tp do
			if not tenSet[id] and not sp[id] then
				badPlace += 1
			end
		end
		for id in sp do
			if tenSet[id] or not tp[id] then
				badPlace += 1
			end
		end
		local badWord = 0
		for id, w in sw do
			if nameSet[string.match(w, "^(.-)@")] then -- (JUMP LANE, the old map's stunt lane, is another place: it stays)
				badWord += 1
			end
			if tw[id] and tw[id] ~= w then
				table.insert(moved, w)
			end
		end
		for id, w in tw do
			local nm = string.match(w, "^(.-)@")
			if not nameSet[nm] and not sw[id] then
				table.insert(moved, w .. " (gone)")
			end
		end
		ok(badPlace == 0, ("4 big map at k %.2f: the places shown = today's less the ten"):format(v[1]))
		ok(badWord == 0, ("4 big map at k %.2f: no word of the ten"):format(v[1]))
		print(("4 big map at k %.2f round (%d, %d): %d places, %d words; words placed differently from today: %d%s"):format(v[1], v[2], v[3], (function()
			local n = 0
			for _ in sp do
				n += 1
			end
			return n
		end)(), (function()
			local n = 0
			for _ in sw do
				n += 1
			end
			return n
		end)(), #moved, if #moved > 0 then " (" .. table.concat(moved, "; ") .. ")" else ""))
	end
end

print(("j3_maps: %d passed, %d failed"):format(passed, failed))
for _, f in fails do
	print("FAIL " .. f)
end
process.exit(if failed > 0 then 1 else 0)
