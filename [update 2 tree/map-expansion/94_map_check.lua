-- map-expansion/94_map_check.lua: numbers on the two maps (the HUD minimap and the world map) for the place's CURRENT
-- scripts, to run before and after 75_map.lua "apply" for the region set (contracts/C_map_data.md, H_maps_kit_main.md;
-- the places and roads it looks at: the layout's W.Map.check). Read only, edit mode, nothing made in the place: the
-- place's own UI modules (their editor source, loaded the way
-- backups/2026-11-21-getup-radio-admin/tools/map_marks_check.lua loads them from disk) run on fakes: the LocalPlayer an
-- unparented Configuration, UIKit with no sounds and with RoadNetwork read from its source (a plain require can hand back
-- a copy cached before a push), no panel open; every gui they make sits in one ScreenGui that is never parented and is
-- destroyed at the end.
-- Each number is for MapData as it stands and, in [brackets], for that MapData without the region's 75_map.lua pieces
-- (its W.Map.marks blocks out, the bounds W.OldBounds): before "apply" the two agree.
-- A line starting WRONG for what is plainly wrong: tiles shown or frames built (the whole map; the minimap where the old
-- map was) MANY times the bracketed number or more; a whole-world zoom at which the region's highway's fill draws under
-- 1 px; a place the canvas has to hold (W.Map.check.need) off it; the region's name's anchor outside the bounds or off
-- the land; a road of W.Map.roads without its name.
-- (Those widths are the road data's: a row's width x the zoom. The LEAST ROAD WIDTHS section at the end reads the built
-- frames.)
-- 2026-11-21, contracts/F_maps_min_width.md: the world map draws no road under a least width in px (UI/MapLayers.LEAST).
-- Mode "stage" loads the scripts F changed (STAGED) from stage_maps/src/ through the relay instead of Studio's, so they
-- can be measured before anything is pushed: every section above then measures the staged copies, and LEAST ROAD
-- WIDTHS puts Studio's (before) and the staged (after) side by side, on this MapData and on a pretend world of BIG.
--   return C.run("94_map_check.lua")            Studio's scripts
--   return C.run("94_map_check.lua", "stage")   the staged copies (+ before / after)
local C, opt = ...
assert(opt == nil or opt == "stage", "mode: nil (Studio's scripts) | \"stage\" (stage_maps/src/ through the relay)")
local SES = game:GetService("ScriptEditorService")
local W = C.world()
local OB = W.OldBounds
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local G0 = getfenv()
local MANY = 3 -- "several times"
-- the screens (px); the HUD's scale and touch floor on each as UIController:_resize sets them (a phone: short side under
-- 520, laid out for 844 x 390, touch; else 1280 x 720)
local SCREENS = { { "PC 1920 x 1080", Vector2.new(1920, 1080) }, { "PC 1366 x 768", Vector2.new(1366, 768) }, { "phone 852 x 393", Vector2.new(852, 393) } }
local MAP = W.Map
-- the region's name's anchor: the views of the world map are centred on it
local KEY = Vector3.new(MAP.name.x, 0, MAP.name.z)
-- where the minimap is looked at; true = a place of the old map (its bracketed numbers are a fair yardstick)
local AT = {}
for _, a in MAP.check.at do table.insert(AT, { a[1], Vector3.new(a[2], 0, a[3]), a[4] }) end
-- what the map's canvas has to hold
local NEED = MAP.check.need
-- the chains named on the maps; the highway and the street whose drawn widths are read
local CHAINS = {}
for _, r in MAP.roads do table.insert(CHAINS, r[1]) end
local HIGHWAY, STREET = MAP.check.highway, MAP.check.street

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

-- the scripts contract F changed, fetched once from stage_maps/src/ (mode "stage")
local STAGED = { "MapLayers", "WorldMap" }
local staged: { [string]: string } = {}
if opt == "stage" then
	for _, name in STAGED do
		staged[name] = C.fetch(C.BASE .. "stage_maps/src/Client/UI/" .. name .. ".lua")
	end
end

-- the map modules afresh on one MapData (each keeps the MapData of its first lines): a sibling's require loads it from
-- the place's source (the staged copy instead with `stage`, where there is one), any other the real module
local function modules(data: any, stage: boolean?): (string) -> any
	local cache: { [string]: any } = { MapData = data, UIKit = UIKit, PanelHost = { current = function() return nil end } }
	local folder: any = {}
	local function sibling(_, name: string): any
		return { sibling = name }
	end
	folder.WaitForChild, folder.FindFirstChild = sibling, sibling
	local function load(name: string): any
		if cache[name] == nil then
			local src = if stage and staged[name] then staged[name] else SES:GetEditorSource(UI[name])
			cache[name] = run(src, name, setmetatable({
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
local function chainEnds(chain: string): { [string]: boolean }
	local ends = {}
	for _, e in RN.Edges do
		if e.road == chain then
			for _, n in { e.a, e.b } do
				ends[RN.Nodes[n].X .. "," .. RN.Nodes[n].Z] = true
			end
		end
	end
	return ends
end
local function drawn(layers: any, chain: string): (number?, number?)
	local ends = chainEnds(chain)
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
	m.ring, m.ringCasing = drawn(layers, HIGHWAY)
	m.street, m.streetCasing = drawn(layers, STREET)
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
	WorldMap.debugParent, WorldMap.debugPose = holder, { KEY, Vector3.new(0, 0, -1) }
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
local old = run((string.gsub(text, "%-%-%[%[" .. MAP.marks .. "B%]%].-%-%-%[%[" .. MAP.marks .. "E%]%]", "")), "MapData")
old.bounds = { OB.x0, OB.z0, OB.x1, OB.z1 }
local load = modules(run(text, "MapData"), opt == "stage")
local A, Z = measure(load), measure(modules(old, opt == "stage"))

local out = { ("94_map_check (%s): MapData %s its 75_map.lua pieces; %s"):format(C.label,
	if string.find(text, "--[[" .. MAP.marks .. "B]]", 1, true) then "holds" else "has none of",
	if opt == "stage" then "the staged " .. table.concat(STAGED, " / ") .. " (stage_maps/src/)" else "Studio's scripts") }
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
local function widthOf(chain: string): number?
	for _, e in RN.Edges do
		if e.road == chain then
			return e.width
		end
	end
	return nil
end
local function px(fill: number?, casing: number?, k: number): string
	return if fill then ("%.2f px (casing %.2f)"):format(fill * k, casing * k) else "none"
end
for _, s in SCREENS do
	local a, z = A.world[s[1]], Z.world[s[1]]
	local ka, kz = a.fit * a.scale, z.fit * z.scale
	say("world map on a %s (x%.3f): window %.0f x %.0f units; kMin %.4f [%.4f], kMax %.3f [%.3f]; opens at %.3f [%.3f], %.0f studs across",
		s[1], a.scale, a.winW, a.winH, a.kMin, z.kMin, a.kMax, z.kMax, a.k0, z.k0, a.winW / a.k0)
	say("  the whole world fits at %.4f [%.4f] = %.4f px a stud [%.4f]: the highway %s (%s wide in the road data) %s [%s], the street %s (%s) %s [%s]; pans to every corner: %s [%s]",
		a.fit, z.fit, ka, kz, HIGHWAY, tostring(widthOf(HIGHWAY)), px(A.ring, A.ringCasing, ka), px(Z.ring, Z.ringCasing, kz), STREET,
		tostring(widthOf(STREET)), px(A.street, A.streetCasing, ka), px(Z.street, Z.streetCasing, kz), yes(a.corners), yes(z.corners))
	if A.ring and A.ring * ka < 1 then
		say("WRONG: on a %s the whole world fits at a zoom where the highway %s's fill is %.2f px", s[1], HIGHWAY, A.ring * ka)
	end
end

-- the names
do
	local POI, Roads = load("MinimapPOI"), load("MapRoadNames")
	local row = false
	for _, d in POI.DISTRICTS do
		row = row or d.id == MAP.name.id
	end
	local key = POI.anchor(MAP.name.id)
	if key then
		local inB = inside(A.bounds, key.X, key.Z)
		local d = W.sdf(key.X, key.Z)
		say("%s: a row in MinimapPOI.DISTRICTS %s; anchor (%.0f, %.0f): inside the bounds %s, W.sdf %.0f", MAP.name.label, yes(row), key.X, key.Z, yes(inB), d)
		if not inB or d >= 0 then
			say("WRONG: %s's anchor is %s", MAP.name.label, if inB then "off the land" else "outside the bounds")
		end
	else
		say("%s: a row in MinimapPOI.DISTRICTS %s; no anchor in MapData.districts", MAP.name.label, yes(row))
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
		if name == "no name" then say("WRONG: %s has no name on the maps", chain) end
	end
	say("road names (MapRoadNames.nameOf): %s", table.concat(list, ", "))
end

----------------------------------------------------------------------------------------------------------------------
-- LEAST ROAD WIDTHS (contracts/F_maps_min_width.md). The world map's roads as BUILT: a frame's height share of the
-- canvas x the canvas's height in units x the panel's UIScale = its px across on screen (the gui is never parented,
-- so there is no AbsoluteSize to read). Before = Studio's scripts, after = the staged ones (mode "stage"). Views: the
-- whole world (the zoom it fits at, on the world's middle) and two zooms between it and the opening zoom (a third and
-- two thirds of the way by ratio), those two on the region's name (KEY), near its highway HIGHWAY and street STREET.
-- On this MapData and on a pretend world of BIG (this MapData with its bounds set to BIG: the roads are today's).
-- WRONG (after only): a highway fill under LEAST.highway px or another road's under LEAST.road; a casing thinner than
-- its fill; the narrowest highway not wider than STREET; a fill so wide before (LEAST x step or more) that no least
-- width reaches it drawn at another width; an outline (casing minus fill) of another width than before; the
-- minimap's frames not the same as before.
----------------------------------------------------------------------------------------------------------------------
local BIG = { -30000, -12000, 30000, 12000 } -- the approved world box (HANDOVER.md, NEXT 2: Downtown at its centre)
local ROAD_LAYERS = { "casing", "dirt", "road", "highway", "elevCasing", "elevFill" }
local CASING_OF = { dirt = "casing", road = "casing", highway = "casing", elevFill = "elevCasing" } -- fill -> its casing's layer
local EPS = 1e-4 -- px

-- a frame's centre as a key (UDim2 keeps Scale as a 32-bit float: a key made the same way from the same numbers matches)
local function at(p: UDim2): string
	return ("%.9g|%.9g"):format(p.X.Scale, p.Y.Scale)
end

-- what the shown tiles of a world map draw: px[layer][centre], and hw[fill layer .. centre] = a highway's fill
local function shownRoads(S: any, colors: any): any
	local px, hw = {}, {}
	local ch = S.canvas.Size.Y.Offset
	for _, name in ROAD_LAYERS do
		px[name] = {}
		local layer = S.canvas:FindFirstChild("L_" .. name)
		for _, tile in (if layer then layer:GetChildren() else {}) do
			if tile:IsA("GuiObject") and tile.Visible then
				for _, f in tile:GetChildren() do
					if f:IsA("Frame") then
						local c = at(f.Position)
						px[name][c] = f.Size.Y.Scale * ch * S.scale
						if CASING_OF[name] then
							hw[name .. c] = name == "highway" or (name == "elevFill" and f.BackgroundColor3 == colors.highway)
						end
					end
				end
			end
		end
	end
	return { px = px, hw = hw }
end

-- the least px the shown frames of a RoadNetwork chain draw: fill, casing (nil: none of it shown). Its rows found as
-- drawn() finds them, their frames by the centre MapLayers:build gives them.
local function chainPx(S: any, R: any, chain: string): (number?, number?)
	local ends = chainEnds(chain)
	local L = S.layers
	local fill, casing
	for _, cell in L.order do
		for _, it in cell.items do
			local r = it[2]
			if (FILL[it[1]] or CASING[it[1]]) and ends[r[1] .. "," .. r[2]] and ends[r[3] .. "," .. r[4]] then
				local v = R.px[it[1]][at(UDim2.fromScale(((r[1] + r[3]) / 2 - L.X0) / L.W, ((r[2] + r[4]) / 2 - L.Z0) / L.H))]
				if v and FILL[it[1]] then
					fill = math.min(fill or math.huge, v)
				elseif v then
					casing = math.min(casing or math.huge, v)
				end
			end
		end
	end
	return fill, casing
end

local function summary(S: any, R: any): any
	local s: any = { fills = 0, thin = 0 }
	for name, casingName in CASING_OF do
		for c, v in R.px[name] do
			s.fills += 1
			if R.hw[name .. c] then
				s.hwMin = math.min(s.hwMin or math.huge, v)
			else
				s.rdMin = math.min(s.rdMin or math.huge, v)
			end
			local cv = R.px[casingName][c]
			if cv and cv < v - EPS then
				s.thin += 1
			end
		end
	end
	s.ring, s.ringC = chainPx(S, R, HIGHWAY)
	s.street, s.streetC = chainPx(S, R, STREET)
	return s
end

-- after against before on one view: fills so wide before that no least width reaches them (and of those, drawn at
-- another width), outlines (casing minus fill) of another width
local function compare(B: any, A: any, least: any): (number, number, number)
	local wide, moved, outline = 0, 0, 0
	for name, casingName in CASING_OF do
		for c, a in A.px[name] do
			local b = B.px[name][c]
			if b then
				if b >= (if A.hw[name .. c] then least.highway else least.road) * least.step + EPS then
					wide += 1
					if math.abs(a - b) > EPS then
						moved += 1
					end
				end
				local ac, bc = A.px[casingName][c], B.px[casingName][c]
				if ac and bc and math.abs((ac - a) - (bc - b)) > EPS then
					outline += 1
				end
			end
		end
	end
	return wide, moved, outline
end

-- a world map on a screen at the three views; with the staged MapLayers also the frames one zoom step writes
local function worldWidths(load: (string) -> any, size: Vector2): any
	local WM, ML = load("WorldMap"), load("MapLayers")
	WM.debugParent, WM.debugPose, WM.debugScreen = holder, { KEY, Vector3.new(0, 0, -1) }, size
	local S = WM.preview(hud(size))
	local fit, k0 = math.min(S.winW / S.W, S.winH / S.H), S.view.k
	local res: any = { fit = fit, k0 = k0, views = {} }
	local views = {
		{ "the whole world", S.X0 + S.W / 2, S.Z0 + S.H / 2, fit },
		{ "a third of the way in", KEY.X, KEY.Z, fit * (k0 / fit) ^ (1 / 3) },
		{ "two thirds of the way in", KEY.X, KEY.Z, fit * (k0 / fit) ^ (2 / 3) },
	}
	for i, v in views do
		S.view.cx, S.view.cz, S.view.k = v[2], v[3], v[4]
		WM.debug.apply()
		local hw, hh = S.winW / 2 / S.view.k, S.winH / 2 / S.view.k
		S.layers:show(S.view.cx - hw - 80, S.view.cz - hh - 80, S.view.cx + hw + 80, S.view.cz + hh + 80) -- (every tile in view, as WorldMap.preview)
		local R = shownRoads(S, ML.C)
		local row = summary(S, R)
		row.name, row.k, row.pxStud, row.R = v[1], S.view.k, S.kz * S.scale, R
		table.insert(res.views, row)
		if i == 1 and S.layers.zoom then
			-- one step in from the whole world (by LEAST.step, as a pinch or a held LB / RB crosses them): frames written
			local n0, s0 = S.layers.resized, S.layers.zoomStep
			WM.debug.zoomAt(ML.LEAST.step, S.winW / 2, S.winH / 2)
			res.written, res.crossed = S.layers.resized - n0, S.layers.zoomStep - s0
			-- the steps from the whole world to the first zoom at which no road is under its least width
			local n = S.layers.narrowest
			local free = math.max(ML.LEAST.highway / (n.highway or math.huge), ML.LEAST.road / (n.road or math.huge))
			res.steps = math.max(0, math.ceil(math.log(free / row.pxStud) / math.log(ML.LEAST.step)))
			res.free, res.least = free, ML.LEAST
		end
	end
	WM.debugDestroy()
	return res
end

-- every GuiObject on a minimap's canvas at a place, as text (class, name, Size, Position, Rotation, Visible), sorted
local function miniFrames(load: (string) -> any, ui: any, p: Vector3): { string }
	local mm = load("Minimap").new(ui, holder, if ui.phone then 124 else 190, UDim2.new(), Vector2.zero)
	mm.debugPose = { p, Vector3.new(0, 0, -1) }
	for _ = 0, #mm.layers.order do
		mm:update(0)
		if not mm.tilesPending then break end
	end
	local list = {}
	for _, d in mm.canvas:GetDescendants() do
		if d:IsA("GuiObject") then
			local s, q = d.Size, d.Position
			table.insert(list, ("%s %s %.9g %.9g %.9g %.9g %.9g %.9g %.9g %.9g %.9g %s"):format(d.ClassName, d.Name, s.X.Scale, s.X.Offset,
				s.Y.Scale, s.Y.Offset, q.X.Scale, q.X.Offset, q.Y.Scale, q.Y.Offset, d.Rotation, tostring(d.Visible)))
		end
	end
	mm:destroy()
	table.sort(list)
	return list
end

do
	local function n2(v: number?): string
		return if v then ("%.2f"):format(v) else "none"
	end
	local function ba(b: any, a: any?, f: string): string
		return if a then n2(b[f]) .. " -> " .. n2(a[f]) else n2(b[f])
	end
	say("LEAST ROAD WIDTHS (px across on screen, read off the built frames): %s", if opt == "stage" then "before -> after"
		else "Studio's scripts only (mode \"stage\" adds the staged copies)")
	local big = run(text, "MapData")
	big.bounds = BIG
	for _, world in { { "this MapData", run(text, "MapData") }, { ("a pretend world x %d .. %d, z %d .. %d"):format(BIG[1], BIG[3], BIG[2], BIG[4]), big } } do
		say(" on %s:", world[1])
		for _, s in SCREENS do
			local b = worldWidths(modules(world[2], false), s[2])
			local a = if opt == "stage" then worldWidths(modules(world[2], true), s[2]) else nil
			say("  world map on a %s: the whole world fits at k %.4f, opens at k %.3f", s[1], b.fit, b.k0)
			for i, bv in b.views do
				local av = a and a.views[i]
				say("    %s (k %.4f = %.4f px a stud): %s fill %s (casing %s), %s %s (%s); narrowest fill: highway %s, other road %s; %d fills, casings thinner than their fill %s",
					bv.name, bv.k, bv.pxStud, HIGHWAY, ba(bv, av, "ring"), ba(bv, av, "ringC"), STREET, ba(bv, av, "street"), ba(bv, av, "streetC"),
					ba(bv, av, "hwMin"), ba(bv, av, "rdMin"), bv.fills, if av then bv.thin .. " -> " .. av.thin else tostring(bv.thin))
				if av and a then
					local L = a.least
					local wide, moved, outline = compare(bv.R, av.R, L)
					say("      %d fills too wide before for a least width to reach (highways %.2f px, other roads %.2f), %d of them drawn otherwise; outlines of another width: %d",
						wide, L.highway * L.step, L.road * L.step, moved, outline)
					local why = {}
					if av.hwMin and av.hwMin < L.highway - EPS then table.insert(why, ("a highway fill %.2f px"):format(av.hwMin)) end
					if av.rdMin and av.rdMin < L.road - EPS then table.insert(why, ("a road fill %.2f px"):format(av.rdMin)) end
					if av.thin > 0 then table.insert(why, av.thin .. " casings thinner than their fill") end
					if av.hwMin and av.street and av.hwMin <= av.street + EPS then table.insert(why, "the narrowest highway not wider than " .. STREET) end
					if moved > 0 then table.insert(why, moved .. " wide fills drawn at another width") end
					if outline > 0 then table.insert(why, outline .. " outlines of another width") end
					if #why > 0 then
						say("WRONG: %s, %s on a %s: %s", world[1], av.name, s[1], table.concat(why, "; "))
					end
				end
			end
			if a and a.written then
				say("    one zoom step in from the whole world (x%.2f, %d step crossed): %d road frames written; %d steps from the whole world to %.4f px a stud, where no road is under its least width",
					a.least.step, a.crossed, a.written, a.steps, a.free)
			end
		end
	end
	-- the minimap: every frame on its canvas, before and after, at each place on a PC's and a phone's HUD (this MapData)
	if opt == "stage" then
		local data = run(text, "MapData")
		local before, after = modules(data, false), modules(data, true)
		for _, s in { SCREENS[1], SCREENS[3] } do
			local list = {}
			for _, p in AT do
				local fb, fa = miniFrames(before, hud(s[2]), p[2]), miniFrames(after, hud(s[2]), p[2])
				local differ = math.abs(#fb - #fa)
				for i = 1, math.min(#fb, #fa) do
					if fb[i] ~= fa[i] then differ += 1 end
				end
				table.insert(list, ("%s %d -> %d frames, %d differ"):format(p[1], #fb, #fa, differ))
				if differ > 0 then
					say("WRONG: the minimap on the %s HUD at %s: %d frames differ from before", s[1], p[1], differ)
				end
			end
			say("  minimap on the %s HUD (count, and size / position / rotation / shown of every frame): %s", s[1], table.concat(list, "; "))
		end
	end
end
holder:Destroy()
player:Destroy()
return table.concat(out, "\n")
