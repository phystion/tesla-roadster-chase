--!strict
-- MapLayers (heist, MAP): draws the map itself into a canvas frame: the ground from UI/MapData (forest, parks,
-- sand, water, plazas, structures, buildings, the boardwalk) and the roads from Shared/RoadNetwork (a dark casing
-- under every road, then the fills, highways on top, flyovers above everything). The stunt starts (small white
-- diamonds) are off since 2026-11-06 (MapLayers.STUNTS; user: "lets keep map more simple": unlabelled dots that
-- said nothing); the road names are UI/MapRoadNames'.
-- Used by UI/Minimap (a small window that follows the player) and UI/WorldMap (pan + zoom).
--   local layers = MapLayers.new(canvas)      canvas: a Frame the caller sizes to the world (MapLayers.world())
--                                             at its own px per stud; everything inside is placed in Scale of it,
--                                             so a resize (zoom) needs no work here
--   layers:show(x0, z0, x1, z1, budget?)      the world rect in view (studs): shows the tiles that reach into it,
--                                             hides the rest, builds tiles not built yet (at most `budget` per
--                                             call; nil = all)
--   layers:zoom(px)                           (UI/WorldMap only) the canvas's screen px per stud: from then on no road
--                                             is drawn under MapLayers.LEAST's width in px (below)
--   layers:count() -> frames built, tiles shown, tiles
--   layers:destroy()
--   MapLayers.world() -> x0, z0, x1, z1        the world's bounds (MapData.bounds, else RoadNetwork.WorldBounds)
--   MapLayers.C                                 the map colours
-- Layers are frames stacked in draw order; each layer holds one frame per tile (TILE studs square) so the minimap
-- shows only the few tiles near the player (a hidden subtree costs nothing). Built once, the canvas moves as one.
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local frame, corner = UIKit.frame, UIKit.corner

local MapLayers = {}
MapLayers.__index = MapLayers

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

MapLayers.C = {
	land = rgb(34, 47, 39), -- grass: the window's own fill
	forest = rgb(27, 39, 32),
	park = rgb(45, 68, 49),
	sand = rgb(98, 89, 66),
	water = rgb(24, 55, 78),
	shore = rgb(52, 98, 126),
	urban = rgb(46, 50, 57),
	structures = rgb(74, 64, 104),
	buildings = rgb(72, 79, 90),
	boardwalk = rgb(118, 94, 66),
	casing = rgb(13, 15, 19),
	road = rgb(150, 156, 166),
	highway = rgb(206, 210, 217),
	dirt = rgb(138, 118, 88),
	stunt = rgb(230, 233, 237),
	under = rgb(170, 118, 178), -- TUNNELS 2026-11-23: a road under the ground, dashed under every other road
}
local C = MapLayers.C

local TILE = 768 -- studs per tile side
local ROAD_K = 0.62 -- drawn road width / real road width
local CASING = 9 -- studs of casing on each road (both sides together)
local SIMPLIFY = 1.5 -- studs: road polylines are simplified this far
local STUNT_PX = 6
MapLayers.STUNTS = false -- the stunt starts' diamonds (off: "keep map more simple"; MapData still has them)

-- The least drawn road width on the world map (2026-11-21, the map expansion: at the whole-world zoom of a 60,000 x
-- 24,000 world a phone drew a highway ~0.5 px and a street ~0.25 px, so the road net vanished exactly when the player
-- looks for a far city). Only a canvas told its zoom (layers:zoom, UI/WorldMap) uses it; the minimap never calls it
-- and draws as before. A road whose real width is over its least width is drawn at its real width, as before.
-- The road frames are sized in Scale of the canvas, so a zoom resizes them for free; a least width in px is a width
-- in studs that changes with the zoom. Writing it every frame of a pinch would touch every road frame on screen, so
-- the zoom is read in steps of `step` (a factor): the least widths in studs change only when the zoom crosses a
-- step, then only the shown tiles' road frames whose width changes are written (a hidden tile catches up when it
-- is shown again). Each step's widths are worked out for the step's lowest zoom, so on screen a road is never
-- under its least width and at most `step` times it.
MapLayers.LEAST = {
	highway = 2.0, -- px; above `road`'s, so a highway always reads wider than a street
	road = 1.0, -- px; every other kind (streets, boulevards, dirt, exits)
	step = 1.15, -- the zoom factor between two sets of least widths
}
local LEAST = MapLayers.LEAST

local okData, MapData = pcall(function()
	return require(script.Parent:WaitForChild("MapData", 5) :: any)
end)
if not okData or type(MapData) ~= "table" then
	MapData = {}
end

local function bounds(): (number, number, number, number)
	local b = MapData.bounds
	if type(b) == "table" and #b == 4 then
		return b[1], b[2], b[3], b[4]
	end
	local RN = UIKit.optional("RoadNetwork")
	local wb = RN and RN.WorldBounds
	if wb and typeof(wb.min) == "Vector3" then
		return wb.min.X, wb.min.Z, wb.max.X, wb.max.Z
	end
	return -2300, -1550, 3600, 2950
end
MapLayers.world = bounds

---------------------------------------------------------------------------------------------------------------------
-- Roads: RoadNetwork edges joined into polylines through plain 2-way nodes (same kind / width / height), then
-- simplified; worked out once per client.
---------------------------------------------------------------------------------------------------------------------
local roadCache: { any }? = nil

local function simplify(pts: { Vector3 }, tol: number): { Vector3 }
	if #pts <= 2 then
		return pts
	end
	local keep = table.create(#pts, false)
	keep[1], keep[#pts] = true, true
	local stack = { { 1, #pts } }
	while #stack > 0 do
		local seg = table.remove(stack) :: { number }
		local a, b = seg[1], seg[2]
		local A, B = pts[a], pts[b]
		local dx, dz = B.X - A.X, B.Z - A.Z
		local len = math.sqrt(dx * dx + dz * dz)
		local worst, wi = -1, -1
		for i = a + 1, b - 1 do
			local px, pz = pts[i].X - A.X, pts[i].Z - A.Z
			local d = if len > 1e-6 then math.abs(px * dz - pz * dx) / len else math.sqrt(px * px + pz * pz)
			if d > worst then
				worst, wi = d, i
			end
		end
		if worst > tol then
			keep[wi] = true
			table.insert(stack, { a, wi })
			table.insert(stack, { wi, b })
		end
	end
	local out = {}
	for i, p in pts do
		if keep[i] then
			table.insert(out, p)
		end
	end
	return out
end

-- TUNNELS 2026-11-23 (contract T1b, [update 2 tree/map-expansion/79_tunnels.lua): RoadNetwork's `under` edges (its TUNNELS
-- block) draw as dashes in their own layer under every other road, while the tunnels stand (Map.MXLand.Tunnels; a place
-- without it draws every road as before). DASH / GAP: studs of a dash and of the gap after it.
local UNDER = { DASH = 34, GAP = 26, K = 0.7 }
local function tunnelsStand(): boolean
	local map = workspace:FindFirstChild("Map")
	local land = map and map:FindFirstChild("MXLand")
	return land ~= nil and land:FindFirstChild("Tunnels") ~= nil
end

-- { x0, z0, x1, z1, kind, width (studs), elevated, under }
local function roadSegments(): { any }?
	if roadCache then
		return roadCache
	end
	local RN = UIKit.optional("RoadNetwork")
	if type(RN) ~= "table" or type(RN.Nodes) ~= "table" or type(RN.Edges) ~= "table" then
		return nil
	end
	local nodes = RN.Nodes
	local edges = {}
	local at: { [string]: { number } } = {}
	local tun = tunnelsStand() -- TUNNELS 2026-11-23
	for _, e in RN.Edges do
		local a, b = e.a or e[1], e.b or e[2]
		local A, B = nodes[a], nodes[b]
		if typeof(A) == "Vector3" and typeof(B) == "Vector3" then
			local kind = e.kind or "road"
			local width = tonumber(e.width) or (if kind == "highway" then 66 elseif kind == "dirt" then 28 else 36)
			local under = tun and e.under == true -- TUNNELS 2026-11-23
			local elevated = (A.Y + B.Y) / 2 > 8 and not under
			table.insert(edges, { a = a, b = b, kind = kind, width = width, elevated = elevated, under = under,
				key = kind .. "|" .. width .. "|" .. tostring(elevated) .. (if under then "|under" else "") })
			local i = #edges
			at[a] = at[a] or {}
			at[b] = at[b] or {}
			table.insert(at[a], i)
			table.insert(at[b], i)
		end
	end
	local used: { [number]: boolean } = {}
	local out = {}
	local function other(i: number, n: string): string
		local e = edges[i]
		return if e.a == n then e.b else e.a
	end
	-- the next edge through node n (coming along edge i), if n is a plain 2-way node of the same class
	local function through(i: number, n: string): number?
		local list = at[n]
		if not list or #list ~= 2 then
			return nil
		end
		local j = if list[1] == i then list[2] else list[1]
		if used[j] or edges[j].key ~= edges[i].key then
			return nil
		end
		return j
	end
	for i, e in edges do
		if not used[i] then
			used[i] = true
			local chain = { e.a, e.b }
			-- forward from b
			local cur, n = i, e.b
			while true do
				local j = through(cur, n)
				if not j then
					break
				end
				used[j] = true
				n = other(j, n)
				table.insert(chain, n)
				cur = j
			end
			-- backward from a
			cur, n = i, e.a
			while true do
				local j = through(cur, n)
				if not j then
					break
				end
				used[j] = true
				n = other(j, n)
				table.insert(chain, 1, n)
				cur = j
			end
			local pts = {}
			for _, name in chain do
				table.insert(pts, nodes[name])
			end
			pts = simplify(pts, SIMPLIFY)
			for k = 1, #pts - 1 do
				local A, B = pts[k], pts[k + 1]
				table.insert(out, { A.X, A.Z, B.X, B.Z, e.kind, e.width, e.elevated, e.under })
			end
		end
	end
	roadCache = out
	return out
end
MapLayers.roadSegments = roadSegments

---------------------------------------------------------------------------------------------------------------------
-- Items: everything to draw, as plain rows sorted into tiles (instances only when a tile is first shown)
---------------------------------------------------------------------------------------------------------------------
-- layer order, bottom to top
local LAYERS = {
	"forest", "park", "sand", "water", "urban", "structures", "buildings", "paths",
	"under", -- TUNNELS 2026-11-23: under every road's casing
	"casing", "dirt", "road", "highway", "elevCasing", "elevFill", "stunts",
}
local LAYER_COLOR = {
	forest = C.forest, park = C.park, sand = C.sand, water = C.water, urban = C.urban, structures = C.structures,
	buildings = C.buildings, paths = C.boardwalk, casing = C.casing, dirt = C.dirt, road = C.road, highway = C.highway,
	elevCasing = C.casing, stunts = C.stunt, under = C.under,
}
local ROUND = { forest = true, paths = true, casing = true, dirt = true, road = true, highway = true, elevCasing = true, elevFill = true, under = true }

local function fillLayer(kind: string): string
	return if kind == "highway" then "highway" elseif kind == "dirt" then "dirt" else "road"
end

-- the road layers (a frame per segment, sized by the row's width; the boardwalk's "paths" are not roads)
local ROAD_LAYER = { casing = true, elevCasing = true, dirt = true, road = true, highway = true, elevFill = true, under = true }
local CASING_LAYER = { casing = true, elevCasing = true }

-- a road kind's entry in LEAST
local function leastClass(kind: string): string
	return if kind == "highway" then "highway" else "road"
end

-- A road row's drawn width (studs) under the least widths `least` (studs by class; nil = none: the row's own width,
-- so a canvas never told its zoom draws exactly as before). A casing stays CASING wider than its fill: as thin an
-- outline as before, never thinner than the fill.
local function drawnWidth(layer: string, r: any, least: { [string]: number }?): number
	if not least then
		return r[5]
	end
	local w = least[leastClass(r[6])]
	return if CASING_LAYER[layer] then math.max(r[5], w + CASING) else math.max(r[5], w)
end

function MapLayers.new(canvas: GuiObject, opts: any?): any
	local self = setmetatable({}, MapLayers) :: any
	local o = opts or {}
	self.canvas = canvas
	self.tile = o.tile or TILE
	local X0, Z0, X1, Z1 = bounds()
	self.X0, self.Z0, self.W, self.H = X0, Z0, X1 - X0, Z1 - Z0
	self.layers = {}
	for i, name in LAYERS do
		self.layers[name] = frame(canvas, { Name = "L_" .. name, Size = UDim2.fromScale(1, 1), ZIndex = (o.zBase or 1) + i })
	end
	self.cells = {}
	self.order = {}
	self.built = 0
	self.items = 0
	self.roadsReady = false
	self.least = nil -- the least road widths in studs now (layers:zoom); nil = none
	self.narrowest = {} -- the narrowest real fill width of each LEAST class (studs), from the roads
	self.resized = 0 -- road frames written by layers:zoom so far (the code checks read it)
	local function add(layer: string, cx: number, cz: number, r: number, row: any)
		local ix, iz = math.floor((cx - X0) / self.tile), math.floor((cz - Z0) / self.tile)
		local key = ix * 1000 + iz
		local cell = self.cells[key]
		if not cell then
			cell = { key = key, items = {}, x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge, built = false, shown = false, frames = {} }
			self.cells[key] = cell
			table.insert(self.order, cell)
		end
		table.insert(cell.items, { layer, row })
		cell.x0, cell.z0 = math.min(cell.x0, cx - r), math.min(cell.z0, cz - r)
		cell.x1, cell.z1 = math.max(cell.x1, cx + r), math.max(cell.z1, cz + r)
		self.items += 1
	end
	self.add = add
	for _, layer in { "forest", "park", "sand", "water", "urban", "structures", "buildings" } do
		local list = MapData[layer]
		if type(list) == "table" then
			for _, r in list do
				add(layer, r[1], r[2], math.sqrt(r[3] * r[3] + r[4] * r[4]) / 2, r)
			end
		end
	end
	if type(MapData.paths) == "table" then
		for _, p in MapData.paths do
			local pts = p.pts
			for i = 1, #pts - 3, 2 do
				local x0, z0, x1, z1 = pts[i], pts[i + 1], pts[i + 2], pts[i + 3]
				local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
				add("paths", (x0 + x1) / 2, (z0 + z1) / 2, len / 2 + p.w, { x0, z0, x1, z1, p.w })
			end
		end
	end
	if MapLayers.STUNTS and type(MapData.stunts) == "table" then
		for _, s in MapData.stunts do
			add("stunts", s[1], s[2], 10, s)
		end
	end
	self:addRoads()
	return self
end

-- Roads go in when RoadNetwork is there (retried by show until it is).
function MapLayers:addRoads()
	if self.roadsReady then
		return
	end
	local segs = roadSegments()
	if not segs then
		return
	end
	self.roadsReady = true
	for _, s in segs do
		local x0, z0, x1, z1, kind, width, elevated = s[1], s[2], s[3], s[4], s[5], s[6], s[7]
		local len = math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
		local w = width * ROAD_K
		local r = len / 2 + w
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		if s[8] then
			-- TUNNELS 2026-11-23: a road under the ground: dashes, thinner, no casing
			local wu = w * UNDER.K
			local d = 0
			while d < len - 1 do
				local d1 = math.min(d + UNDER.DASH, len)
				local ax, az = x0 + (x1 - x0) * d / len, z0 + (z1 - z0) * d / len
				local bx, bz = x0 + (x1 - x0) * d1 / len, z0 + (z1 - z0) * d1 / len
				self.add("under", (ax + bx) / 2, (az + bz) / 2, (d1 - d) / 2 + wu, { ax, az, bx, bz, wu, kind })
				d = d1 + UNDER.GAP
			end
			continue
		end
		self.add(if elevated then "elevCasing" else "casing", cx, cz, r, { x0, z0, x1, z1, w + CASING, kind })
		self.add(if elevated then "elevFill" else fillLayer(kind), cx, cz, r, { x0, z0, x1, z1, w, kind })
		local class = leastClass(kind)
		self.narrowest[class] = math.min(self.narrowest[class] or math.huge, w)
	end
	-- cells built before the roads came: rebuilt (with their roads) the next time they are in view
	for _, cell in self.order do
		if cell.built then
			cell.rebuild = true
		end
	end
	-- a zoom given before the roads came: its least widths again, now that the narrowest roads are known
	if self.px then
		local px = self.px
		self.px, self.zoomStep = nil, nil
		self:zoom(px)
	end
end

-- The world map's zoom (screen px per stud of the canvas). Sets the least road widths (studs) for the zoom's step of
-- LEAST.step; when they change, the next layers:show writes them into the road frames of the tiles it shows. Cheap
-- to call every frame: between two steps it is one log and a compare.
function MapLayers:zoom(px: number)
	if not (px > 0) then
		return
	end
	self.px = px
	local s = math.floor(math.log(px) / math.log(LEAST.step))
	if s == self.zoomStep then
		return
	end
	self.zoomStep = s
	local low = LEAST.step ^ s -- the step's lowest zoom (px per stud)
	if low > px then
		low = LEAST.step ^ (s - 1) -- (the log rounded across the step: never work the widths out for more than px)
	end
	local least = { highway = LEAST.highway / low, road = LEAST.road / low }
	-- none while every road is wider than its least width: the frames as before, and no work at the near zooms
	local n = self.narrowest
	if least.highway <= (n.highway or 0) and least.road <= (n.road or 0) then
		self.least = nil
	else
		self.least = least
	end
end

-- A built tile's road frames at the least widths now (only the frames whose width changes are written).
function MapLayers:fit(cell: any)
	local least = self.least
	cell.least = least
	local W, H = self.W, self.H
	for _, rf in cell.roads do
		local w = drawnWidth(rf.layer, rf.r, least)
		if w ~= rf.w then
			rf.w = w
			rf.f.Size = UDim2.fromScale((rf.len + w) / W, w / H)
			self.resized += 1
		end
	end
end

-- One tile's frames: a frame per layer that has items here, the items inside.
function MapLayers:build(cell: any)
	if cell.rebuild then
		for _, f in cell.frames do
			f:Destroy()
		end
		cell.frames = {}
		cell.rebuild = nil
		self.built -= cell.count or 0
	end
	local X0, Z0, W, H = self.X0, self.Z0, self.W, self.H
	local least = self.least
	cell.least = least
	cell.roads = {} -- { f, layer, r, len, w }: the road frames, for layers:fit
	local holders = {}
	local count = 0
	for _, it in cell.items do
		local layer, r = it[1], it[2]
		local h = holders[layer]
		if not h then
			h = frame(self.layers[layer], { Name = "T" .. cell.key, Size = UDim2.fromScale(1, 1) })
			holders[layer] = h
			table.insert(cell.frames, h)
		end
		local f
		if layer == "stunts" then
			f = frame(h, {
				BackgroundTransparency = 0, BackgroundColor3 = C.stunt, Size = UDim2.fromOffset(STUNT_PX, STUNT_PX),
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale((r[1] - X0) / W, (r[2] - Z0) / H), Rotation = 45,
			})
			local st = Instance.new("UIStroke")
			st.Color = C.casing
			st.Thickness = 1
			st.Parent = f
		elseif layer == "paths" or ROAD_LAYER[layer] then
			local x0, z0, x1, z1, w = r[1], r[2], r[3], r[4], r[5]
			if ROAD_LAYER[layer] then
				w = drawnWidth(layer, r, least)
			end
			local dx, dz = x1 - x0, z1 - z0
			local len = math.sqrt(dx * dx + dz * dz)
			local color = LAYER_COLOR[layer]
			if layer == "elevFill" then
				color = if r[6] == "highway" then C.highway elseif r[6] == "dirt" then C.dirt else C.road
			end
			f = frame(h, {
				BackgroundTransparency = 0, BackgroundColor3 = color,
				Size = UDim2.fromScale((len + w) / W, w / H), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(((x0 + x1) / 2 - X0) / W, ((z0 + z1) / 2 - Z0) / H),
				Rotation = math.deg(math.atan2(dz, dx)),
			})
			corner(f, "full")
			if ROAD_LAYER[layer] then
				table.insert(cell.roads, { f = f, layer = layer, r = r, len = len, w = w })
			end
		else
			f = frame(h, {
				BackgroundTransparency = 0, BackgroundColor3 = LAYER_COLOR[layer],
				Size = UDim2.fromScale(r[3] / W, r[4] / H), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((r[1] - X0) / W, (r[2] - Z0) / H), Rotation = r[5],
			})
			if ROUND[layer] then
				corner(f, "full")
			end
		end
		count += 1
	end
	cell.count = count
	self.built += count
	cell.built = true
	cell.shown = true
end

local function setShown(cell: any, on: boolean)
	if cell.shown ~= on then
		cell.shown = on
		for _, f in cell.frames do
			f.Visible = on
		end
	end
end

function MapLayers:show(x0: number, z0: number, x1: number, z1: number, budget: number?): boolean
	if not self.roadsReady then
		self:addRoads()
	end
	local left = budget or math.huge
	local pending = false
	for _, cell in self.order do
		local want = cell.x1 >= x0 and cell.x0 <= x1 and cell.z1 >= z0 and cell.z0 <= z1
		if want and (not cell.built or cell.rebuild) then
			if left > 0 then
				self:build(cell)
				left -= 1
			else
				pending = true
			end
		elseif cell.built then
			if want and cell.least ~= self.least then
				self:fit(cell) -- (shown again after the least widths changed, or in view at a new zoom step)
			end
			setShown(cell, want)
		end
	end
	return pending
end

function MapLayers:count(): (number, number, number)
	local shown = 0
	for _, cell in self.order do
		if cell.built and cell.shown then
			shown += 1
		end
	end
	return self.built, shown, #self.order
end

function MapLayers:destroy()
	for _, f in self.layers do
		f:Destroy()
	end
	self.layers = {}
	self.cells = {}
	self.order = {}
end

return MapLayers
