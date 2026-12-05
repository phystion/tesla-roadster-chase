-- m2_measure.luau (contract M2, "Size and clutter"): how 31 more badges sit on the big map at its far zooms, measured on
-- the REAL staged UI/WorldMap + UI/MinimapPOI on the stand-ins of m2_env.luau. For each size step tried (MinimapPOI.STEP
-- set before the map opens) and each zoom (x the whole-world zoom kMin):
--   pairs    pairs of place badges that touch (their discs overlap)
--   deep     pairs where one badge's middle lies under the other badge (most of it hidden)
--   under    data-made badges whose middle lies under a STANDING badge (a bank's, Home's, the garage's: those draw on top)
--   names    district names shown, and how many of them have a data-made badge on their letters
-- and, for the names, what counting the 31 as badges a name gives way to would cost (names shown then).
-- Run: lune run m2_measure.luau <project root> <stage root> [<out.json>]
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox") :: any
local Env = require("./m2_env")

local ROOT, STAGE, OUT = process.args[1], process.args[2], process.args[3]
local Vector2, Vector3, Color3 = roblox.Vector2, roblox.Vector3, roblox.Color3

local function makeEnv(folders: boolean): any
	local E = Env.new({
		root = ROOT,
		ui = {
			UIKit = "src/Client/UI/UIKit.lua",
			MapIcons = STAGE .. "/src/Client/UI/MapIcons.lua",
			MapMarkers = "src/Client/UI/MapMarkers.lua",
			MinimapPOI = STAGE .. "/src/Client/UI/MinimapPOI.lua",
			Minimap = "src/Client/UI/Minimap.lua",
			WorldMap = STAGE .. "/src/Client/UI/WorldMap.lua",
			MapData = "src/Client/UI/MapData.lua",
			PanelHost = { value = {
				current = function()
					return nil
				end,
				cursorAt = function() end,
				cursorOff = function() end,
			} },
		},
		shared = {
			BankHeist = "src/Shared/BankHeist.lua", Activities = "src/Shared/Activities.lua",
			CopView = { value = { shows = function()
				return true
			end } },
		},
		controllers = { MissionController = { value = {
			offers = function()
				return {}
			end,
			state = function()
				return { done = {} }
			end,
		} } },
	})
	local b = E.ui("MapData").bounds
	E.module(E.uiFolder, "MapLayers", { value = {
		C = { land = Color3.fromRGB(34, 47, 39) },
		world = function()
			return b[1], b[2], b[3], b[4]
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
	if folders then
		for _, row in E.shared("BankHeist").Places do
			if row.kind == "store" then
				E.folder("Map", "Stores", row.id)
			end
		end
		for _, row in E.shared("Activities").Places do
			E.folder("Map", "MXLand", "Activities", row.id)
		end
	end
	E.POI = E.ui("MinimapPOI")
	return E
end

local ZOOMS = { 1, 1.5, 2, 3, 4, 6, 8 }
local out: any = { steps = {} }

local function run(step: number, phone: boolean, count: boolean): any
	local E = makeEnv(true)
	E.POI.STEP = step
	if count then
		for _, p in E.POI.PLACES do
			p.minor = nil -- (as if a name gave way to them too; their size by STEP is kept below)
			p.wasMinor = p.stands ~= nil
		end
		local sizeOf = E.POI.sizeOf
		E.POI.sizeOf = function(p: any, lit: boolean, dM: number, dQ: number): number
			if p.wasMinor then
				return sizeOf({ minor = true }, lit, dM, dQ)
			end
			return sizeOf(p, lit, dM, dQ)
		end
	end
	local WM = E.ui("WorldMap")
	WM.debugParent = E.coreGui
	WM.debugScreen = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	WM.debugPose = { Vector3.new(0, 0, 0), Vector3.new(0, 0, -1) }
	local S = WM.preview(Env.fakeUI(phone), { cx = 0, cz = 0, k = 0.0001 })
	local D = WM.debug
	local res: any = { step = step, phone = phone, dM = S.dM, dQ = S.dQ, kMin = S.kMin, winW = S.winW, winH = S.winH, zooms = {} }
	for _, f in ZOOMS do
		S.view.k = S.kMin * f
		S.wordsK = nil
		D.apply()
		local k = S.view.k
		local pairs_, deep, under = 0, 0, 0
		local list = S.places
		for i = 1, #list do
			for j = i + 1, #list do
				local a, b = list[i], list[j]
				local dd = math.sqrt((a.pos.X - b.pos.X) ^ 2 + (a.pos.Z - b.pos.Z) ^ 2) * k
				if dd < (a.d + b.d) / 2 then
					pairs_ += 1
					if dd < math.max(a.d, b.d) / 2 then
						deep += 1
					end
					local am, bm = a.minor or a.wasMinor, b.minor or b.wasMinor
					if (am and not bm and dd < b.d / 2) or (bm and not am and dd < a.d / 2) then
						under += 1
					end
				end
			end
		end
		local shown, onName = 0, 0
		local names = {}
		for _, nm in S.names do
			if nm.word.Visible then
				shown += 1
				local cx, cz = nm.pos.X * k, nm.pos.Z * k + (nm.dz or 0)
				local hit = false
				for _, it in S.places do
					local st = E.POI.PLACES
					if it.minor or (count and string.find(it.id, "_", 1, true) ~= nil and (string.sub(it.id, 1, 6) == "Store_" or string.sub(it.id, 1, 4) == "Act_")) then
						local bx, bz = it.pos.X * k, it.pos.Z * k
						local nx, nz = math.clamp(bx, cx - nm.half, cx + nm.half), math.clamp(bz, cz - nm.hh, cz + nm.hh)
						if (bx - nx) ^ 2 + (bz - nz) ^ 2 < (it.d / 2) ^ 2 then
							hit = true
						end
					end
				end
				if hit then
					onName += 1
					table.insert(names, nm.word.Text)
				end
			end
		end
		table.insert(res.zooms, { f = f, pairs = pairs_, deep = deep, under = under, names = shown, onName = onName, which = names })
	end
	res.dS = E.POI.sizeOf({ minor = true }, true, S.dM, S.dQ)
	res.total = #S.names
	WM.debugDestroy()
	assert(#E.warnings == 0, table.concat(E.warnings, " | "))
	return res
end

for _, phone in { false, true } do
	print(if phone then "PHONE (844 x 390)" else "PC (1280 x 720)")
	for _, step in { 0.5, 0.82, 0.9, 1 } do
		local r = run(step, phone, false)
		local c = run(step, phone, true)
		table.insert(out.steps, { plain = r, counted = c })
		print(string.format("  STEP %.2f: a data badge %d across (a lit bank badge %d); window %d x %d units; kMin %.5f", step, r.dS, r.dM, r.winW, r.winH, r.kMin))
		for i, z in r.zooms do
			local zc = c.zooms[i]
			print(string.format("    zoom x%-3s  badges touching %2d pairs, %2d deep, %d under a standing badge;  names %2d of %d shown, %d with a data badge on its letters%s;  if names gave way to them: %2d shown",
				tostring(z.f), z.pairs, z.deep, z.under, z.names, r.total, z.onName, if #z.which > 0 then " (" .. table.concat(z.which, ", ") .. ")" else "", zc.names))
		end
	end
end
if OUT then
	fs.writeFile(OUT, serde.encode("json", out))
end
