-- map-expansion/94_map_check.lua: numbers on the two maps (the HUD minimap and the world map) for the place's CURRENT
-- scripts, to run before and after 75_map.lua "apply" (contracts/C_map_data.md). Read only, edit mode, nothing made in the
-- place: the place's own UI modules (their editor source, loaded the way
-- backups/2026-11-21-getup-radio-admin/tools/map_marks_check.lua loads them from disk) run on fakes: the LocalPlayer an
-- unparented Configuration, UIKit with no sounds and with RoadNetwork read from its source (a plain require can hand back
-- a copy cached before a push), no panel open; every gui they make sits in one ScreenGui that is never parented and is
-- destroyed at the end.
-- Each number is for MapData as it stands and, in [brackets], for that MapData without 75_map.lua's pieces (its
-- --[[MXB]] .. --[[MXE]] blocks out, the bounds W.OldBounds): before "apply" the two agree.
-- A line starting WRONG for what is plainly wrong: tiles shown or frames built (the whole map; the minimap where the old
-- map was) MANY times the bracketed number or more; a whole-world zoom at which the ring road's fill draws under 1 px; the
-- island's middle or a bridge's far end off the map's canvas; Coral Key's anchor outside the bounds or off the island.
--   return C.run("94_map_check.lua")
local C = ...
local SES = game:GetService("ScriptEditorService")
local W = C.world()
local OB = W.OldBounds
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local G0 = getfenv()
local MANY = 3 -- "several times"
-- the screens (px); the HUD's scale and touch floor on each as UIController:_resize sets them (a phone: short side under
-- 520, laid out for 844 x 390, touch; else 1280 x 720)
local SCREENS = { { "PC 1920 x 1080", Vector2.new(1920, 1080) }, { "PC 1366 x 768", Vector2.new(1366, 768) }, { "phone 852 x 393", Vector2.new(852, 393) } }
local RING = W.CityC.ring
local CORAL = Vector3.new((RING.x0 + RING.x1) / 2, 0, (RING.z0 + RING.z1) / 2)
-- where the minimap is looked at; true = a place of the old map (its bracketed numbers are a fair yardstick)
local AT = { { "Downtown", Vector3.new(0, 0, 0), true }, { "Halo City", Vector3.new(8900, 0, 576), true }, { "Coral Key's middle", CORAL, false } }
-- what the map's canvas has to hold: the island's middle (of its corners' box) and each bridge's far end
local NEED = {}
do
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in W.Island.corners do
		x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
	end
	table.insert(NEED, { "the island's middle", (x0 + x1) / 2, (z0 + z1) / 2 })
	for _, b in W.Bridges do
		local e = b.pts[#b.pts]
		table.insert(NEED, { b.name .. "'s far end", e.X, e.Z })
	end
end
local CHAINS = { "CoastBridge", "CoastBridgeStub0", "CoastBridgeStub1", "HaloBridge", "HaloBridgeStub0", "HaloBridgeStub1", "CRing" }

local function run(src: string, name: string, env: any?): any
	local fn, err = loadstring(src, "=" .. name)
	assert(fn, name .. " does not compile: " .. tostring(err))
	if env then setfenv(fn, env) end
	return fn()
end
local RN = run(SES:GetEditorSource(game:GetService("ReplicatedStorage").Shared.RoadNetwork), "RoadNetwork")
local realKit = require(UI.UIKit)
local UIKit = setmetatable({
	sound = function() end,
	optional = function(name: string): any
		return if name == "RoadNetwork" then RN else realKit.optional(name)
	end,
}, { __index = realKit })
local holder = Instance.new("ScreenGui") -- (never parented: nothing in it is drawn or kept)
local player = Instance.new("Configuration")
local Players = { LocalPlayer = player, GetPlayers = function() return {} end }
local fakeGame = { GetService = function(_, n: string): any return if n == "Players" then Players else game:GetService(n) end }

-- the map modules afresh on one MapData (each keeps the MapData of its first lines): a sibling's require loads it from
-- the place's source, any other the real module
local function modules(data: any): (string) -> any
	local cache: { [string]: any } = { MapData = data, UIKit = UIKit, PanelHost = { current = function() return nil end } }
	local folder: any = {}
	local function sibling(_, name: string): any
		return { sibling = name }
	end
	folder.WaitForChild, folder.FindFirstChild = sibling, sibling
	local function load(name: string): any
		if cache[name] == nil then
			cache[name] = run(SES:GetEditorSource(UI[name]), name, setmetatable({
				script = { Name = name, Parent = folder }, game = fakeGame,
				require = function(m: any): any return if type(m) == "table" then load(m.sibling) else require(m) end,
			}, { __index = G0 }))
		end
		return cache[name]
	end
	return load
end
-- the HUD on a screen
local function hud(size: Vector2): any
	local phone = math.min(size.X, size.Y) < 520
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local scale = math.clamp(math.min(size.X / design.X, size.Y / design.Y), 0.5, 3.2)
	local minT = if phone then math.ceil(44 / scale) else 0
	return {
		phone = phone, scale = scale, minT = minT, input = if phone then "Touch" else "Keyboard", mode = "HUD",
		_cars = function() return nil end,
		_put = function(_, obj: any, prop: string, v: any) if obj[prop] ~= v then obj[prop] = v end end,
		_t = function(_, h: number): number return math.max(h, minT) end,
	}
end
-- the widths (studs) MapLayers draws a RoadNetwork chain with, fill and casing, read off its items: MapLayers joins and
-- simplifies the edges, but every piece it draws still ends on two of the chain's nodes
local FILL = { road = true, highway = true, dirt = true, elevFill = true }
local CASING = { casing = true, elevCasing = true }
local function drawn(layers: any, chain: string): (number?, number?)
	local ends = {}
	for _, e in RN.Edges do
		if e.road == chain then
			for _, n in { e.a, e.b } do
				ends[RN.Nodes[n].X .. "," .. RN.Nodes[n].Z] = true
			end
		end
	end
	local fill, casing
	for _, cell in layers.order do
		for _, it in cell.items do
			local r = it[2]
			if (FILL[it[1]] or CASING[it[1]]) and ends[r[1] .. "," .. r[2]] and ends[r[3] .. "," .. r[4]] then
				if FILL[it[1]] then fill = r[5] else casing = r[5] end
			end
		end
	end
	return fill, casing
end

-- the map drawn three ways on one set of modules: the whole map with every tile; the minimap at AT on a PC's and a phone's
-- HUD; the world map on each of SCREENS
local function measure(load: (string) -> any): any
	local MapLayers, Minimap, WorldMap = load("MapLayers"), load("Minimap"), load("WorldMap")
	local m = { items = {}, mini = {}, world = {}, bounds = { MapLayers.world() } }
	local canvas = Instance.new("Frame")
	canvas.Parent = holder
	local layers = MapLayers.new(canvas)
	for _, cell in layers.order do
		for _, it in cell.items do
			m.items[it[1]] = (m.items[it[1]] or 0) + 1
		end
	end
	local t0 = os.clock()
	layers:show(-math.huge, -math.huge, math.huge, math.huge)
	m.time = os.clock() - t0
	local frames, _, tiles = layers:count()
	m.frames, m.tiles = frames, tiles
	m.ring, m.ringCasing = drawn(layers, "CRing")
	m.street, m.streetCasing = drawn(layers, "CSt0_0")
	layers:destroy()
	canvas:Destroy()
	for _, s in { SCREENS[1], SCREENS[3] } do
		local ui = hud(s[2])
		local row = { at = {}, scale = ui.scale }
		for _, p in AT do
			local mm = Minimap.new(ui, holder, if ui.phone then 124 else 190, UDim2.new(), Vector2.zero) -- (Hud.lua's sizes)
			mm.debugPose = { p[2], Vector3.new(0, 0, -1) }
			for _ = 0, #mm.layers.order do -- (a minimap update builds one tile)
				mm:update(0)
				if not mm.tilesPending then break end
			end
			local built, shown = mm.layers:count()
			row.at[p[1]] = { shown, built }
			row.w, row.h, row.k = mm.canvas.Size.X.Offset, mm.canvas.Size.Y.Offset, mm.k -- (the same at every place)
			mm:destroy()
		end
		m.mini[s[1]] = row
	end
	WorldMap.debugParent, WorldMap.debugPose = holder, { CORAL, Vector3.new(0, 0, -1) }
	for _, s in SCREENS do
		WorldMap.debugScreen = s[2]
		local S = WorldMap.preview(hud(s[2]))
		local row = { winW = S.winW, winH = S.winH, scale = S.scale, kMin = S.kMin, kMax = S.kMax, k0 = S.view.k, fit = math.min(S.winW / S.W, S.winH / S.H), corners = true }
		for _, c in { { S.X0, S.Z0 }, { S.X0 + S.W, S.Z0 }, { S.X0, S.Z0 + S.H }, { S.X0 + S.W, S.Z0 + S.H } } do
			S.view.cx, S.view.cz = c[1], c[2]
			WorldMap.debug.apply()
			local v = S.view
			row.corners = row.corners and math.abs(v.cx - c[1]) <= S.winW / 2 / v.k and math.abs(v.cz - c[2]) <= S.winH / 2 / v.k
		end
		m.world[s[1]] = row
	end
	WorldMap.debugDestroy()
	return m
end

local text = SES:GetEditorSource(UI.MapData)
local old = run((string.gsub(text, "%-%-%[%[MXB%]%].-%-%-%[%[MXE%]%]", "")), "MapData")
old.bounds = { OB.x0, OB.z0, OB.x1, OB.z1 }
local load = modules(run(text, "MapData"))
local A, Z = measure(load), measure(modules(old))

local out = { ("94_map_check: MapData %s 75_map.lua's pieces"):format(if string.find(text, "--[[MXB]]", 1, true) then "holds" else "has none of") }
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function many(a: number, b: number): boolean
	return b > 0 and a >= MANY * b
end
local function yes(v: any): string
	return if v then "yes" else "no"
end
-- in the bounds { x0, z0, x1, z1 } (the rect both maps' canvases cover: MapLayers.world())
local function inside(b: { number }, x: number, z: number): boolean
	return x >= b[1] and x <= b[3] and z >= b[2] and z <= b[4]
end

-- MapData and the whole map
say("MapData bounds x %s .. %s, z %s .. %s [x %s .. %s, z %s .. %s]", A.bounds[1], A.bounds[3], A.bounds[2], A.bounds[4], Z.bounds[1], Z.bounds[3], Z.bounds[2], Z.bounds[4])
local layerNames, items = {}, {}
for name in A.items do table.insert(layerNames, name) end
for name in Z.items do
	if not A.items[name] then table.insert(layerNames, name) end
end
table.sort(layerNames)
for _, name in layerNames do table.insert(items, ("%s %d [%d]"):format(name, A.items[name] or 0, Z.items[name] or 0)) end
say("items per layer: %s", table.concat(items, ", "))
say("the whole map: %d tiles hold items [%d]; every tile shown: %d frames built [%d] in %.3f s [%.3f]", A.tiles, Z.tiles, A.frames, Z.frames, A.time, Z.time)
if many(A.tiles, Z.tiles) or many(A.frames, Z.frames) then
	say("WRONG: the whole map has %.1f times the tiles and %.1f times the frames", A.tiles / Z.tiles, A.frames / Z.frames)
end

-- the minimap
for _, s in { SCREENS[1], SCREENS[3] } do
	local a, z = A.mini[s[1]], Z.mini[s[1]]
	say("minimap on the %s HUD (x%.3f): canvas %d x %d units = %.0f x %.0f px [%.0f x %.0f px], %.4f px a stud [%.4f]", s[1], a.scale, a.w, a.h,
		a.w * a.scale, a.h * a.scale, z.w * z.scale, z.h * z.scale, a.k * a.scale, z.k * z.scale)
	for _, p in AT do
		local x, y = a.at[p[1]], z.at[p[1]]
		say("  at %s: %d tiles shown [%d], %d frames built [%d]", p[1], x[1], y[1], x[2], y[2])
		if p[3] and (many(x[1], y[1]) or many(x[2], y[2])) then
			say("WRONG: the minimap on the %s HUD at %s shows %.1f times the tiles and builds %.1f times the frames", s[1], p[1], x[1] / y[1], x[2] / y[2])
		end
	end
end
do
	local list = {}
	for _, n in NEED do
		table.insert(list, ("%s (%.0f, %.0f) %s [%s]"):format(n[1], n[2], n[3], yes(inside(A.bounds, n[2], n[3])), yes(inside(Z.bounds, n[2], n[3]))))
	end
	say("on the canvas: %s", table.concat(list, "; "))
	for _, n in NEED do
		if not inside(A.bounds, n[2], n[3]) then say("WRONG: %s is off the map's canvas", n[1]) end
	end
end

-- the world map
local ringWidth = 0
for _, e in RN.Edges do
	if e.road == "CRing" then
		ringWidth = e.width
		break
	end
end
local function px(fill: number?, casing: number?, k: number): string
	return if fill then ("%.2f px (casing %.2f)"):format(fill * k, casing * k) else "none"
end
for _, s in SCREENS do
	local a, z = A.world[s[1]], Z.world[s[1]]
	local ka, kz = a.fit * a.scale, z.fit * z.scale
	say("world map on a %s (x%.3f): window %.0f x %.0f units; kMin %.4f [%.4f], kMax %.3f [%.3f]; opens at %.3f [%.3f], %.0f studs across",
		s[1], a.scale, a.winW, a.winH, a.kMin, z.kMin, a.kMax, z.kMax, a.k0, z.k0, a.winW / a.k0)
	say("  the whole world fits at %.4f [%.4f] = %.4f px a stud [%.4f]: the ring road (%s wide in the road data) %s [%s], the 36 street CSt0_0 %s [%s]; pans to every corner: %s [%s]",
		a.fit, z.fit, ka, kz, tostring(ringWidth), px(A.ring, A.ringCasing, ka), px(Z.ring, Z.ringCasing, kz), px(A.street, A.streetCasing, ka),
		px(Z.street, Z.streetCasing, kz), yes(a.corners), yes(z.corners))
	if A.ring and A.ring * ka < 1 then
		say("WRONG: on a %s the whole world fits at a zoom where the ring road's fill is %.2f px", s[1], A.ring * ka)
	end
end

-- the names
do
	local POI, Roads = load("MinimapPOI"), load("MapRoadNames")
	local row = false
	for _, d in POI.DISTRICTS do
		row = row or d.id == "CoralKey"
	end
	local key = POI.anchor("CoralKey")
	if key then
		local inB = inside(A.bounds, key.X, key.Z)
		local d = W.sdf(key.X, key.Z)
		say("CORAL KEY: a row in MinimapPOI.DISTRICTS %s; anchor (%.0f, %.0f): inside the bounds %s, W.sdf %.0f", yes(row), key.X, key.Z, yes(inB), d)
		if not inB or d >= 0 then
			say("WRONG: Coral Key's anchor is %s", if inB then "off the island" else "outside the bounds")
		end
	else
		say("CORAL KEY: a row in MinimapPOI.DISTRICTS %s; no anchor in MapData.districts", yes(row))
	end
	local list = {}
	for _, chain in CHAINS do
		local name = "not in RoadNetwork"
		for _, e in RN.Edges do
			if e.road == chain then
				local n = Roads.nameOf(e)
				name = if n then '"' .. n .. '"' else "no name"
				break
			end
		end
		table.insert(list, chain .. " " .. name)
	end
	say("road names (MapRoadNames.nameOf): %s", table.concat(list, ", "))
end
holder:Destroy()
player:Destroy()
return table.concat(out, "\n")
