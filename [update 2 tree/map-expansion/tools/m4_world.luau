-- m4_world.luau (contract M4, MAP NAMES 2026-11-24): the REAL UI/WorldMap (with the real UI/MapRoadNames, MinimapPOI,
-- MapData, MapIcons, UIKit, Minimap, Shared/RoadNetwork, BankHeist, Activities) on M2's stand-ins (m2_env.luau), every
-- store's and thing-to-do's folder standing; only UI/MapLayers (the ground) is a stand-in. One per UI dir and device.
--   local Wm = require("./m4_world")
--   local M = Wm.open(root, uiDir, phone)      -- uiDir from the root: "src/Client/UI" or the stage's
--   local v = M.at(k, cx, cz, screen)          -- what the map placed: roads, words, places, window, k
--   M.POI, M.MRN, M.E, M.MapData
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")
local Color3, Vector2, Vector3 = roblox.Color3, roblox.Vector2, roblox.Vector3

local Wm = {}

function Wm.open(root: string, uiDir: string, phone: boolean): any
	local E = Env.new({
		root = root,
		ui = {
			UIKit = "src/Client/UI/UIKit.lua",
			MapIcons = "src/Client/UI/MapIcons.lua",
			MapMarkers = "src/Client/UI/MapMarkers.lua",
			MinimapPOI = uiDir .. "/MinimapPOI.lua",
			MapData = uiDir .. "/MapData.lua",
			MapRoadNames = uiDir .. "/MapRoadNames.lua",
			Minimap = "src/Client/UI/Minimap.lua",
			WorldMap = uiDir .. "/WorldMap.lua",
		},
		shared = { BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua", RoadNetwork = "src/Shared/RoadNetwork.lua" },
	})
	for _, row in E.shared("BankHeist").Places do
		if row.kind == "store" then
			E.folder("Map", "Stores", row.id)
		end
	end
	for _, row in E.shared("Activities").Places do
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
	local MRN = E.ui("MapRoadNames")
	local WM = E.ui("WorldMap")
	WM.debugParent = E.coreGui
	WM.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local M = { E = E, POI = POI, MRN = MRN, WM = WM, MapData = MapData, phone = phone }
	local byId = {}
	for _, d in POI.DISTRICTS do
		byId[d.id] = d
	end
	function M.at(k: number, cx: number, cz: number, screen: { number }): any
		WM.debugScreen = Vector2.new(screen[1], screen[2])
		local S = WM.preview(Env.fakeUI(phone), { cx = cx, cz = cz, k = k })
		local res: any = { k = S.view.k, cx = S.view.cx, cz = S.view.cz, winW = S.winW, winH = S.winH, kMin = S.kMin, kMax = S.kMax,
			roads = {}, words = {}, places = {}, pool = #S.roads.pool }
		for _, lb in (S.roads.last or {}) :: { any } do
			table.insert(res.roads, { t = lb.text, x = lb.x, z = lb.z, rot = lb.rot, w = lb.w, h = lb.h, size = lb.size, kind = lb.kind, new = lb.new == true })
		end
		for _, nm in S.names do
			if nm.word.Visible then
				local d = byId[nm.id]
				table.insert(res.words, { id = nm.id, t = nm.word.Text, x = nm.pos.X, z = nm.pos.Z, dz = nm.dz or 0, size = nm.word.TextSize,
					half = nm.half, hh = nm.hh, rank = d and d.rank or "legacy" })
			end
		end
		res.wordsAll = #S.names
		for _, it in S.places do
			table.insert(res.places, { id = it.id, x = it.pos.X, z = it.pos.Z, d = it.d, minor = it.minor == true })
		end
		WM.debugDestroy()
		return res
	end
	return M
end

-- (shared by m4_caps.luau and m4_check.luau)
Wm.CITY = { -1250, -1150, 1550, 1050 } -- RoadNetwork.RingBounds: W, N, E, S (the main city)
Wm.DEVICES = { { "pc", false, { 1280, 720 } }, { "phone", true, { 844, 390 } } }

-- the most labels in one window (w x h units at zoom k) whose middle lies in box (studs; nil = anywhere): windows slid by
-- 1/16 of their size (cells of that size; a window = 16 x 16 cells; prefix sums), returns n and the window's middle
function Wm.worst(labels: { any }, k: number, w: number, h: number, box: { number }?, mustHold: ((any) -> boolean)?): (number, number, number)
	if #labels == 0 then
		return 0, 0, 0
	end
	local cw, ch = w / 16 / k, h / 16 / k
	local x0, z0 = math.huge, math.huge
	for _, lb in labels do
		x0, z0 = math.min(x0, lb.x), math.min(z0, lb.z)
	end
	x0 -= w / k
	z0 -= h / k
	local cells: { [number]: number } = {}
	local marks: { [number]: number } = {} -- (mustHold: only windows holding at least one such label count)
	local nx, nz = 0, 0
	for _, lb in labels do
		local i, j = math.floor((lb.x - x0) / cw), math.floor((lb.z - z0) / ch)
		nx, nz = math.max(nx, i + 17), math.max(nz, j + 17)
		local key = i * 100000 + j
		cells[key] = (cells[key] or 0) + 1
		if mustHold and mustHold(lb) then
			marks[key] = (marks[key] or 0) + 1
		end
	end
	-- prefix sums P[i][j] = labels in cells < i, < j
	local function prefix(src: { [number]: number }): (number, number) -> number
		local P: { [number]: number } = {}
		local function at(i: number, j: number): number
			return P[i * 100000 + j] or 0
		end
		for i = 0, nx do
			for j = 0, nz do
				local v = 0
				if i > 0 and j > 0 then
					v = (src[(i - 1) * 100000 + (j - 1)] or 0) + at(i - 1, j) + at(i, j - 1) - at(i - 1, j - 1)
				end
				P[i * 100000 + j] = v
			end
		end
		return at
	end
	local at = prefix(cells)
	local atM = if mustHold then prefix(marks) else nil
	local best, bx, bz = 0, 0, 0
	for i = 0, nx - 16 do
		for j = 0, nz - 16 do
			local cx, cz = x0 + (i + 8) * cw, z0 + (j + 8) * ch
			if not box or (cx >= box[1] and cx <= box[3] and cz >= box[2] and cz <= box[4]) then
				local n = at(i + 16, j + 16) - at(i, j + 16) - at(i + 16, j) + at(i, j)
				local held = not atM or (atM(i + 16, j + 16) - atM(i, j + 16) - atM(i + 16, j) + atM(i, j)) > 0
				if held and n > best then
					best, bx, bz = n, cx, cz
				end
			end
		end
	end
	return best, bx, bz
end

-- the zoom steps of a device's world map
function Wm.steps(M: any, screen: { number }): ({ number }, any)
	local v0 = M.at(0.0001, 0, 0, screen)
	-- (x1.1 a step, finer than the buttons' x1.25, and both sides of the zooms where a road kind's names start:
	-- UI/MapRoadNames MIN_K road 0.17, dirt 0.24)
	local ks = {}
	local k = v0.kMin
	while k < v0.kMax - 1e-9 do
		table.insert(ks, k)
		k *= 1.1
	end
	table.insert(ks, v0.kMax)
	for _, e in { 0.1699, 0.17, 0.2399, 0.24 } do
		if e > v0.kMin and e < v0.kMax then
			table.insert(ks, e)
		end
	end
	table.sort(ks)
	return ks, v0
end


return Wm
