--!strict
-- Gliders (V5 2026-11-28, contract V5b / design reports/V5_design.md G1, G3, G4, section 9 job D): THE ONE MODULE THAT BUILDS
-- EVERY GLIDER STYLE, for the dive (Controllers/SkydiveController: every diver near the camera) and the shop (UI/ItemVisual,
-- UI/ItemPreview "Glider", Shared/Showroom:setGlider: a static open copy from Gliders.model).
--   * The rows are Config.Cosmetics.Glider's (S's: id, name, color, accent, third?, rarity, cost, style, anim?, card, event?).
--     A row (or a field) not there yet: the design's own row below (FALLBACK), so nothing here ever errors on a missing row.
--   * A style (`row.style`, a key of Gliders.Styles) is the SHAPE: a list of parts, each with its frame in the glider's own
--     space (the body's root at the origin, -Z forward, +Y up) when fully open. Colours come from the row.
--   * Every part: Anchored, Massless, CanCollide / CanQuery / CanTouch false, CastShadow false, Fabric or SmoothPlastic,
--     NEVER Neon, no Light, no SurfaceGui (real parts show in a ViewportFrame too).
--   * No clock of its own, no players. `place` writes into the caller's BulkMoveTo lists: no table, no Instance, no Color3
--     made per call (a palette anim's colours are made once per anim, kept here).
-- API (section 9):
--   Gliders.Styles                                    { [style] = shape numbers }
--   Gliders.row(id) -> row?                           the Config.Cosmetics.Glider row
--   Gliders.colors(id, paint?) -> (main, accent, third?)   (Classic: the paint or Red, White)
--   Gliders.swatch(id) -> { main, accent, kind = "band" | "checker" | "gradient", seq? }
--   Gliders.model(id, paint?) -> Model                a static OPEN copy: pivot = where the body's root hangs; attribute
--                                                      GliderUp = the canopy's height over the pivot; the caller parents it
--   Gliders.build(id, paint?, parent) -> Rig          the dive's live canopy (+ its two tip ribbons)
--   Gliders.place(rig, base, open, sway, t, parts, cfs)   appends the rig's parts and frames; open = 0 .. 1 the opening's
--                                                      share (the canopy grows from 0.25 to full); sway = -1 .. 1 (rolled
--                                                      Look.Canopy.Sway deg); base = the level frame at the body's root along
--                                                      its facing; t = a clock (the neon wave)
--   Gliders.lines(rig, body) -> { Instance }          the lines: beams from the canopy to the body's shoulders (the returned
--                                                      attachments sit on `body`; Gliders.destroy takes them away too)
--   Gliders.destroy(rig)
--   Gliders.parts(id) -> number                       (checks)
--   Gliders.hold(id) -> { style, lines = { { at, side } }, bar? }   G6 2026-11-28: what a body under the style holds (its lines'
--                                                      canopy ends in glider space with their shoulder side; the delta's
--                                                      control bar ends): Shared/GliderHold poses the shop's copy by it
--   Gliders.shoulder(body?, side) -> Vector3           G6: where a line meets the body (the upper torso's frame; the root's)
-- G6 2026-11-28 (the user: "gloder colors more vibrant", "make it like almost like a hex for the glider"): every cloth part is
-- Gliders.Look.Cloth (SmoothPlastic: Fabric's own grey weave dulled every colour by about a third), the rows' colours are
-- brighter (Config.Cosmetics.Glider; the design's rows below follow them), a Classic built with no paint (the shop) wears its
-- row's red; the "admin" style is a honeycomb of gold cells (rows offset by half a cell, open seams, a few carbon cells).
local Shared = script.Parent
local Config: any = require(Shared:WaitForChild("Config") :: any)
local okSky, SkyCfg = pcall(function()
	return require(Shared:WaitForChild("SkydiveConfig") :: any)
end)
local SkydiveConfig: any = if okSky then SkyCfg else nil

local Gliders = {}

local V3 = Vector3.new
local rad = math.rad
local sin, cos = math.sin, math.cos

local function rgb(t: any, r: number, g: number, b: number): Color3
	if type(t) == "table" then
		return Color3.fromRGB(tonumber(t[1]) or r, tonumber(t[2]) or g, tonumber(t[3]) or b)
	end
	return Color3.fromRGB(r, g, b)
end

local RED = Color3.fromRGB(214, 52, 48)
local WHITE = Color3.fromRGB(240, 240, 236)
local LINE = Color3.fromRGB(40, 40, 44)
do
	local L = SkydiveConfig and SkydiveConfig.Look
	if type(L) == "table" then
		RED = if typeof(L.Red) == "Color3" then L.Red else RED
		WHITE = if typeof(L.White) == "Color3" then L.White else WHITE
		LINE = if typeof(L.Line) == "Color3" then L.Line else LINE
	end
end

---------------------------------------------------------------------------------------------------------------------
-- THE DESIGN'S ROWS (used only where Config.Cosmetics.Glider has no row / no field: S writes the real ones)
---------------------------------------------------------------------------------------------------------------------
-- (G6 2026-11-28: the brighter colours of Config.Cosmetics.Glider)
local FALLBACK: { [string]: any } = {
	Classic = { style = "ram", paint = true, color = { 238, 30, 38 }, accent = { 252, 252, 250 } },
	Dome = { style = "dome", color = { 255, 112, 0 }, accent = { 252, 252, 250 } },
	Para = { style = "para", color = { 110, 240, 20 }, accent = { 0, 160, 140 } },
	Kite = { style = "kite", color = { 238, 24, 36 }, accent = { 255, 212, 0 } },
	Delta = { style = "delta", color = { 18, 92, 255 }, accent = { 252, 252, 255 }, third = { 60, 64, 72 } },
	Twin = { style = "twin", color = { 228, 18, 48 }, accent = { 252, 252, 255 } },
	Checker = { style = "checker", color = { 16, 18, 24 }, accent = { 252, 252, 250 } },
	Neon = { style = "ram", anim = "gliderNeon", color = { 255, 30, 190 }, accent = { 20, 220, 255 } },
	Admin = { style = "admin", color = { 255, 184, 20 }, accent = { 40, 43, 50 }, third = { 14, 15, 18 } },
}
-- the neon palette when Config.AnimPalettes has none yet (S adds gliderNeon)
local FALLBACK_PALETTES: { [string]: any } = {
	gliderNeon = { period = 3.0, colors = { { 255, 30, 190 }, { 140, 50, 255 }, { 20, 220, 255 } } },
}

-- G6 2026-11-28: the cloth's material (every style's canopy parts; the delta's bars and the admin cells are SmoothPlastic too)
Gliders.Look = { Cloth = Enum.Material.SmoothPlastic }

---------------------------------------------------------------------------------------------------------------------
-- THE SHAPES (studs; the body's root at the origin; -Z forward, +Y up)
---------------------------------------------------------------------------------------------------------------------
Gliders.Styles = {
	-- today's canopy exactly (SkydiveConfig.Look.Canopy): cells on an arc of radius r over the root
	ram = { cells = 9, r = 10, up = 11, span = 120, chord = 2.6, thick = 0.35, depth = 8 },
	-- a round chute: gores from an apex disc, tilted down
	dome = { gores = 8, up = 12, disc = 1.6, gore = { w = 3.2, l = 7.2, thick = 0.30, thick2 = 0.34 }, tilt = 35, inner = 1.2 },
	-- a paraglider: a wider, flatter arc
	para = { cells = 11, r = 15, up = 12.5, span = 100, chord = 2.4, thick = 0.3, depth = 6 },
	-- a flat diamond (four wedges), nose tipped up; `front` / `back` = the cross bar's distance from the nose / tail
	kite = { up = 9, half = 6, front = 6, back = 9, tip = 25, thick = 0.3, tail = { life = 1.1, width = 0.7 } },
	-- a hang-glider: two sail wedges, two leading-edge bars, a keel, an A-frame (two down-tubes + the base bar)
	delta = { up = 5.5, span = 17, depth = 9, dihedral = 5, thick = 0.2, bar = 0.22, frame = { half = 2.0, drop = 3.2, ahead = 1.0 } },
	-- two arcs of 6, the upper higher and further back
	twin = { cells = 6, r = 8, span = 110, up = 11, up2 = 14, back2 = 1.5, chord = 2.6, thick = 0.35, depth = 6 },
	-- the ram arc with each cell split front / back
	checker = { cells = 9, r = 10, up = 11, span = 120, chord = 2.6, thick = 0.35, depth = 8 },
	-- G6 2026-11-28: a honeycomb on the ram's arc: `rows` rows of cells along the depth, the middle row `slots` whole cells, the
	-- rows beside it offset by half a cell (ending in half cells), `seam` studs open between cells; carbon cells (the accent) at
	-- the middle row's slots +-dark.mid and the offset rows' +-dark.off (slot 0 = the middle; no two carbon cells touch);
	-- the admin mark (a black shield with a gold bolt) on the middle cell's top. 23 cells + 5 = 28 parts
	admin = { cells = 9, r = 10, up = 11, span = 120, chord = 2.6, thick = 0.35, depth = 8, rows = 3, slots = 7, seam = 0.22,
		dark = { mid = { 3 }, off = { 1.5 } } },
}

-- one part of a style: kind 1 = an arc cell (its frame follows the arc's angle as it opens: today's canopy), kind 2 = on
-- another part (`parent`, `off`), kind 3 = a fixed frame pulled toward the style's hub while it opens
type Spec = {
	kind: number, cls: string, size: Vector3, col: string, mat: Enum.Material,
	a: number, r: number, up: number, z: number, -- kind 1
	parent: number, off: CFrame, -- kind 2
	cf: CFrame, pull: Vector3, -- kind 3 (pull = hub - cf.Position)
	open: CFrame, -- the fully open frame (every kind)
	phase: number, -- 0 .. 1 along the span (the neon wave)
}
type Shape = {
	specs: { Spec }, up: number,
	-- the lines: { part index, glider-space point on the canopy, shoulder side (-1 .. 1) }
	lines: { { any } },
	-- the tip ribbons in the dive: { part index, glider-space point a, point b }
	tips: { { any } },
	-- the kite's tail ribbon: { part index, point a, point b }?
	tail: { any }?,
	-- G6 2026-11-28: the delta's control bar, its two ends on the bar's centre line (glider space)?
	bar: { Vector3 }?,
}

local function arcFrame(a: number, r: number, up: number, z: number): CFrame
	return CFrame.new(r * sin(a), up - r + r * cos(a), z) * CFrame.Angles(0, 0, -a)
end

-- a WedgePart over the right triangle C (the right angle), A, B (C -> A and C -> B perpendicular): its frame and size
local function wedgeTri(C: Vector3, A: Vector3, B: Vector3, thick: number): (CFrame, Vector3)
	local la, lb = A - C, B - C
	local vz = -la.Unit
	local vy = lb.Unit
	local vx = vy:Cross(vz)
	return CFrame.fromMatrix(C + la / 2 + lb / 2, vx, vy, vz), V3(thick, lb.Magnitude, la.Magnitude)
end

local function boxBetween(p0: Vector3, p1: Vector3, w: number, h: number, up: Vector3?): (CFrame, Vector3)
	local mid = (p0 + p1) / 2
	return CFrame.lookAt(mid, p1, up or Vector3.yAxis), V3(w, h, (p1 - p0).Magnitude)
end

local function arcCell(a: number, r: number, up: number, z: number, size: Vector3, col: string, mat: Enum.Material, phase: number): Spec
	local o = arcFrame(a, r, up, z)
	return {
		kind = 1, cls = "Part", size = size, col = col, mat = mat, a = a, r = r, up = up, z = z,
		parent = 0, off = CFrame.identity, cf = o, pull = Vector3.zero, open = o, phase = phase,
	}
end

local function fixedPart(cls: string, cf: CFrame, size: Vector3, col: string, mat: Enum.Material, hub: Vector3, phase: number): Spec
	return {
		kind = 3, cls = cls, size = size, col = col, mat = mat, a = 0, r = 0, up = 0, z = 0,
		parent = 0, off = CFrame.identity, cf = cf, pull = hub - cf.Position, open = cf, phase = phase,
	}
end

local function onPart(cls: string, parent: number, parentOpen: CFrame, off: CFrame, size: Vector3, col: string, mat: Enum.Material): Spec
	return {
		kind = 2, cls = cls, size = size, col = col, mat = mat, a = 0, r = 0, up = 0, z = 0,
		parent = parent, off = off, cf = parentOpen * off, pull = Vector3.zero, open = parentOpen * off, phase = 0.5,
	}
end

-- (G6 2026-11-28: FABRIC = the cloth's material, Gliders.Look.Cloth; was Enum.Material.Fabric)
local FABRIC, PLASTIC = Gliders.Look.Cloth, Enum.Material.SmoothPlastic

-- an arc of cells: returns the specs (appended to `out`) with today's colours in turn (odd = main)
local function arc(out: { Spec }, S: any, up: number, z: number, depth: number, colOdd: string, colEven: string, mat: Enum.Material)
	local span = rad(S.span)
	for k = 1, S.cells do
		local a = -span / 2 + span * (k - 0.5) / S.cells
		table.insert(out, arcCell(a, S.r, up, z, V3(S.chord, S.thick, depth), if k % 2 == 1 then colOdd else colEven, mat, (k - 0.5) / S.cells))
	end
end

local function ramLines(S: any, cellsFrom: number, n: number, specs: { Spec }): { { any } }
	-- today's four lines: outer left, outer right, the middle cell twice (shoulders -1, 1, -0.45, 0.45)
	local function under(k: number): Vector3
		return (specs[k].open * CFrame.new(0, -S.thick / 2, 0)).Position
	end
	local mid = cellsFrom + math.ceil(n / 2) - 1
	return {
		{ cellsFrom, under(cellsFrom), -1 },
		{ cellsFrom + n - 1, under(cellsFrom + n - 1), 1 },
		{ mid, under(mid), -0.45 },
		{ mid, under(mid), 0.45 },
	}
end

local function ramTips(S: any, specs: { Spec }, first: number, last: number, width: number): { { any } }
	local out = {}
	for _, k in { first, last } do
		local o = specs[k].open
		table.insert(out, { k, (o * CFrame.new(0, 0, S.depth / 2 - width)).Position, (o * CFrame.new(0, 0, S.depth / 2)).Position })
	end
	return out
end

local RIBBON_W = 0.9
do
	local R = SkydiveConfig and SkydiveConfig.Look and SkydiveConfig.Look.Trails and SkydiveConfig.Look.Trails.Ribbon
	if type(R) == "table" and type(R.Width) == "number" then
		RIBBON_W = R.Width
	end
end

local shapeCache: { [string]: Shape } = {}

local function makeShape(style: string): Shape
	local specs: { Spec } = {}
	local S: any = (Gliders.Styles :: any)[style] or Gliders.Styles.ram
	if style == "dome" then
		local apex = V3(0, S.up, 0)
		local discCf = CFrame.new(apex) * CFrame.Angles(0, 0, rad(90)) -- (a cylinder's axis is X: turned up)
		table.insert(specs, fixedPart("Cylinder", discCf, V3(S.gore.thick2 + 0.04, 2 * S.disc, 2 * S.disc), "accent", FABRIC, apex, 0.5))
		local tilt = rad(S.tilt)
		local G = S.gore
		for i = 0, S.gores - 1 do
			local th = rad(360 * i / S.gores)
			local radial = V3(sin(th), 0, -cos(th))
			local dir = radial * cos(tilt) - Vector3.yAxis * sin(tilt)
			local centre = apex + radial * S.inner + dir * (G.l / 2)
			local cf = CFrame.lookAt(centre, centre + dir)
			-- alternate thicknesses: neighbours overlap near the apex, never in one plane (no z-fighting)
			local thick = if i % 2 == 0 then G.thick else G.thick2
			table.insert(specs, fixedPart("Part", cf, V3(G.w, thick, G.l), if i % 2 == 0 then "main" else "accent", FABRIC, apex, i / S.gores))
		end
		-- lines: from the rim of the right (i = 2), left (6), front (0) and back (4) gores
		local function rim(i: number): Vector3
			return (specs[i + 2].open * CFrame.new(0, -G.thick / 2, G.l / 2)).Position
		end
		local tips = {
			{ 4, (specs[4].open * CFrame.new(0, 0, G.l / 2 - RIBBON_W)).Position, (specs[4].open * CFrame.new(0, 0, G.l / 2)).Position },
			{ 8, (specs[8].open * CFrame.new(0, 0, G.l / 2 - RIBBON_W)).Position, (specs[8].open * CFrame.new(0, 0, G.l / 2)).Position },
		}
		return { specs = specs, up = S.up, lines = { { 8, rim(6), -1 }, { 4, rim(2), 1 }, { 2, rim(0), -0.45 }, { 6, rim(4), 0.45 } }, tips = tips }
	elseif style == "kite" then
		local K = CFrame.new(0, S.up, 0) * CFrame.Angles(rad(S.tip), 0, 0)
		local O = Vector3.zero
		local N, T = V3(0, 0, -S.front), V3(0, 0, S.back)
		local L, R = V3(-S.half, 0, 0), V3(S.half, 0, 0)
		local hub = K.Position
		-- quarters: front-left main, front-right accent, back-left accent, back-right main
		for _, q in { { N, L, "main" }, { N, R, "accent" }, { T, L, "accent" }, { T, R, "main" } } do
			local cf, size = wedgeTri(O, q[1], q[2], S.thick)
			table.insert(specs, fixedPart("WedgePart", K * cf, size, q[3], FABRIC, hub, if q[2].X < 0 then 0.25 else 0.75))
		end
		local wl, wr = (K * CFrame.new(L * 0.55)).Position, (K * CFrame.new(R * 0.55)).Position
		local tailA, tailB = (K * CFrame.new(T + V3(-S.tail.width / 2, 0, 0))).Position, (K * CFrame.new(T + V3(S.tail.width / 2, 0, 0))).Position
		return {
			specs = specs, up = S.up, lines = { { 3, wl, -1 }, { 4, wr, 1 } },
			tips = { { 1, (K * CFrame.new(L)).Position, (K * CFrame.new(L + V3(0, 0, RIBBON_W))).Position }, { 2, (K * CFrame.new(R)).Position, (K * CFrame.new(R + V3(0, 0, RIBBON_W))).Position } },
			tail = { 3, tailA, tailB },
		}
	elseif style == "delta" then
		local D = CFrame.new(0, S.up, 0)
		local hub = D.Position
		local half, depth = S.span / 2, S.depth
		local lift = half * math.tan(rad(S.dihedral))
		local nose = V3(0, 0, -depth / 2)
		local keelEnd = V3(0, 0, depth / 2)
		local tipL, tipR = V3(-half, lift, depth / 2), V3(half, lift, depth / 2)
		for _, tip in { tipL, tipR } do
			local cf, size = wedgeTri(keelEnd, nose, tip, S.thick)
			table.insert(specs, fixedPart("WedgePart", D * cf, size, "main", FABRIC, hub, if tip.X < 0 then 0.25 else 0.75))
		end
		for _, tip in { tipL, tipR } do
			local cf, size = boxBetween(nose + V3(0, 0.05, 0), tip + V3(0, 0.05, 0), S.bar, S.bar)
			table.insert(specs, fixedPart("Part", D * cf, size, "accent", PLASTIC, hub, if tip.X < 0 then 0.1 else 0.9))
		end
		do
			local cf, size = boxBetween(nose + V3(0, -0.16, -0.2), keelEnd + V3(0, -0.16, 0.6), S.bar, S.bar)
			table.insert(specs, fixedPart("Part", D * cf, size, "third", PLASTIC, hub, 0.5))
		end
		local F = S.frame
		local top = V3(0, -0.3, 0.3)
		local footL, footR = V3(-F.half, -F.drop, -F.ahead), V3(F.half, -F.drop, -F.ahead)
		for _, foot in { footL, footR } do
			local cf, size = boxBetween(top, foot, S.bar * 0.8, S.bar * 0.8)
			table.insert(specs, fixedPart("Part", D * cf, size, "third", PLASTIC, hub, if foot.X < 0 then 0.4 else 0.6))
		end
		do
			local cf, size = boxBetween(footL + V3(-0.15, 0, 0), footR + V3(0.15, 0, 0), S.bar, S.bar)
			table.insert(specs, fixedPart("Part", D * cf, size, "third", PLASTIC, hub, 0.5))
		end
		local strap = (D * CFrame.new(0, -0.3, 0.3)).Position
		return {
			specs = specs, up = S.up, lines = { { 5, strap, -1 }, { 5, strap, 1 } },
			tips = { { 1, (D * CFrame.new(tipL)).Position, (D * CFrame.new(tipL + V3(0, 0, RIBBON_W))).Position }, { 2, (D * CFrame.new(tipR)).Position, (D * CFrame.new(tipR + V3(0, 0, RIBBON_W))).Position } },
			bar = { (D * CFrame.new(footL)).Position, (D * CFrame.new(footR)).Position }, -- G6 2026-11-28 (the base bar's centre line)
		}
	elseif style == "twin" then
		-- lower arc first (pearl = accent), then the upper (crimson = main), each one colour
		arc(specs, S, S.up, 0, S.depth, "accent", "accent", FABRIC)
		arc(specs, S, S.up2, S.back2, S.depth, "main", "main", FABRIC)
		return {
			specs = specs, up = S.up2, lines = ramLines(S, 1, S.cells, specs),
			tips = ramTips(S, specs, S.cells + 1, 2 * S.cells, RIBBON_W),
		}
	elseif style == "checker" then
		local span = rad(S.span)
		local hd = S.depth / 2
		for k = 1, S.cells do
			local a = -span / 2 + span * (k - 0.5) / S.cells
			for h = 0, 1 do
				local z = if h == 0 then -hd / 2 else hd / 2
				table.insert(specs, arcCell(a, S.r, S.up, z, V3(S.chord, S.thick, hd), if (k + h) % 2 == 1 then "main" else "accent", FABRIC, (k - 0.5) / S.cells))
			end
		end
		local function under(k: number): Vector3
			return (specs[k].open * CFrame.new(0, -S.thick / 2, hd / 2)).Position -- (the front half's back edge = the cell's middle)
		end
		local n = 2 * S.cells
		local mid = 2 * math.ceil(S.cells / 2) - 1
		local tips = {}
		for _, k in { 2, n } do
			local o = specs[k].open
			table.insert(tips, { k, (o * CFrame.new(0, 0, hd / 2 - RIBBON_W)).Position, (o * CFrame.new(0, 0, hd / 2)).Position })
		end
		return { specs = specs, up = S.up, lines = { { 1, under(1), -1 }, { n - 1, under(n - 1), 1 }, { mid, under(mid), -0.45 }, { mid, under(mid), 0.45 } }, tips = tips }
	elseif style == "admin" then
		-- G6 2026-11-28: the honeycomb (Styles.admin's numbers): the middle row's whole cells, then the two offset rows (half
		-- cells at their ends); a cell's slot s counts from the middle (the middle row -3 .. 3, an offset row -3.5 .. 3.5)
		local span = rad(S.span)
		local n = S.slots
		local slot = span / n
		local rowD = S.depth / S.rows
		local whole, half = 2 * S.r * sin(slot / 2), 2 * S.r * sin(slot / 4)
		local midRow = (S.rows + 1) / 2
		local function dark(list: { number }, s: number): boolean
			for _, v in list do
				if math.abs(math.abs(s) - v) < 1e-6 then
					return true
				end
			end
			return false
		end
		local function cell(a: number, z: number, w: number, s: number, offset: boolean): number
			local col = if dark(if offset then S.dark.off else S.dark.mid, s) then "accent" else "main"
			table.insert(specs, arcCell(a, S.r, S.up, z, V3(w - S.seam, S.thick, rowD - S.seam), col, PLASTIC, (a + span / 2) / span))
			return #specs
		end
		local midK, firstK, lastK = 0, 0, 0
		for row = 1, S.rows do
			local z = (row - midRow) * rowD
			local offset = math.abs(row - midRow) % 2 > 0.5
			if not offset then
				for i = 1, n do
					local s = i - (n + 1) / 2
					local k = cell(-span / 2 + slot * (i - 0.5), z, whole, s, false)
					if row == midRow then
						if s == 0 then
							midK = k
						elseif i == 1 then
							firstK = k
						elseif i == n then
							lastK = k
						end
					end
				end
			else
				cell(-span / 2 + slot / 4, z, half, -n / 2, true)
				for i = 1, n - 1 do
					cell(-span / 2 + slot * i, z, whole, i - n / 2, true)
				end
				cell(span / 2 - slot / 4, z, half, n / 2, true)
			end
		end
		local po = specs[midK].open
		-- the mark lies on the middle cell's top: across = X, its "up" = forward (-Z), its face = +Y (seen from behind, above)
		local h = S.thick / 2 + 0.03
		local body = CFrame.new(0, h, -0.35)
		table.insert(specs, onPart("Part", midK, po, body, V3(1.8, 0.06, 1.1), "third", PLASTIC))
		for _, side in { -1, 1 } do
			local cf, size = wedgeTri(V3(0, h, 0.2), V3(0.9 * side, h, 0.2), V3(0, h, 1.2), 0.06)
			table.insert(specs, onPart("WedgePart", midK, po, cf, size, "third", PLASTIC))
		end
		local hb = h + 0.05
		for _, seg in { { V3(0.25, hb, -0.75), V3(-0.15, hb, -0.05) }, { V3(0.15, hb, -0.15), V3(-0.25, hb, 0.7) } } do
			local cf, size = boxBetween(seg[1], seg[2], 0.22, 0.05)
			table.insert(specs, onPart("Part", midK, po, cf, size, "main", PLASTIC))
		end
		-- (G6: today's four lines: the middle row's end cells and its middle cell twice; the tip ribbons from its end cells, at
		-- the canopy's back edge as before)
		local function under(k: number): Vector3
			return (specs[k].open * CFrame.new(0, -S.thick / 2, 0)).Position
		end
		return {
			specs = specs, up = S.up,
			lines = { { firstK, under(firstK), -1 }, { lastK, under(lastK), 1 }, { midK, under(midK), -0.45 }, { midK, under(midK), 0.45 } },
			tips = ramTips(S, specs, firstK, lastK, RIBBON_W),
		}
	end
	-- "ram" and "para" (and any unknown style: ram)
	local SS: any = if style == "para" then Gliders.Styles.para else Gliders.Styles.ram
	arc(specs, SS, SS.up, 0, SS.depth, "main", "accent", FABRIC)
	return { specs = specs, up = SS.up, lines = ramLines(SS, 1, SS.cells, specs), tips = ramTips(SS, specs, 1, SS.cells, RIBBON_W) }
end

local function shapeOf(style: string): Shape
	local s = shapeCache[style]
	if not s then
		s = makeShape(style)
		shapeCache[style] = s
	end
	return s
end

---------------------------------------------------------------------------------------------------------------------
-- ROWS AND COLOURS
---------------------------------------------------------------------------------------------------------------------
function Gliders.row(id: string): any?
	local list = Config.Cosmetics and Config.Cosmetics.Glider
	if type(list) == "table" then
		for _, row in list do
			if type(row) == "table" and row.id == id then
				return row
			end
		end
	end
	return nil
end

-- the row's fields with the design's row under them
local function info(id: string): any
	local row = Gliders.row(id)
	local fb = FALLBACK[id] or FALLBACK.Classic
	local function f(key: string): any
		if row and row[key] ~= nil then
			return row[key]
		end
		return fb[key]
	end
	local style = f("style")
	if type(style) ~= "string" or (Gliders.Styles :: any)[style] == nil then
		style = "ram"
	end
	return {
		style = style, color = f("color"), accent = f("accent"), third = f("third"), anim = f("anim"),
		paint = id == "Classic" or (row and row.paint == true) or (row == nil and fb.paint == true),
	}
end

function Gliders.colors(id: string, paint: Color3?): (Color3, Color3, Color3?)
	local i = info(id)
	local main = rgb(i.color, 214, 52, 48)
	if i.paint then
		-- (G6 2026-11-28: no paint (the shop) = the row's own colour; RED only when the row has none)
		main = paint or (if type(i.color) == "table" then main else RED)
	end
	local accent = rgb(i.accent, 240, 240, 236)
	if i.paint and i.accent == nil then
		accent = WHITE
	end
	local third: Color3? = if type(i.third) == "table" then rgb(i.third, 60, 64, 72) else nil
	return main, accent, third
end

local function paletteOf(anim: any): any?
	if type(anim) ~= "string" then
		return nil
	end
	local p = Config.AnimPalettes and Config.AnimPalettes[anim]
	if type(p) ~= "table" or type(p.colors) ~= "table" or #p.colors == 0 then
		p = FALLBACK_PALETTES[anim]
	end
	return p
end

function Gliders.swatch(id: string): any
	local i = info(id)
	local main, accent = Gliders.colors(id, nil)
	local pal = paletteOf(i.anim)
	if pal then
		local keys = {}
		local n = #pal.colors
		for k, c in pal.colors do
			table.insert(keys, ColorSequenceKeypoint.new((k - 1) / n, rgb(c, 255, 255, 255)))
		end
		table.insert(keys, ColorSequenceKeypoint.new(1, rgb(pal.colors[1], 255, 255, 255)))
		return { main = main, accent = accent, kind = "gradient", seq = ColorSequence.new(keys) }
	end
	return { main = main, accent = accent, kind = if i.style == "checker" then "checker" else "band", seq = nil }
end

-- a palette anim's colours, made ONCE per anim: STEPS colours over one period (the wave reads one of them per cell)
local STEPS = 48
local paletteCache: { [string]: { Color3 } } = {}
local function stepsOf(anim: string, pal: any): { Color3 }
	local c = paletteCache[anim]
	if c then
		return c
	end
	c = {}
	local n = #pal.colors
	for s = 0, STEPS - 1 do
		local x = (s / STEPS) * n
		local i = math.floor(x)
		local f = x - i
		f = f * f * (3 - 2 * f)
		local a, b = pal.colors[i + 1], pal.colors[((i + 1) % n) + 1]
		table.insert(c, Color3.fromRGB(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f))
	end
	paletteCache[anim] = c
	return c
end

---------------------------------------------------------------------------------------------------------------------
-- BUILDING
---------------------------------------------------------------------------------------------------------------------
export type Rig = {
	id: string, style: string, model: Model, parts: { BasePart }, specs: { Spec }, loc: { CFrame }, up: number,
	lines: { Instance }, ribbons: { Trail }, shape: Shape,
	steps: { Color3 }?, period: number, cidx: { number },
}

local SWAY_DEG = 14
do
	local C = SkydiveConfig and SkydiveConfig.Look and SkydiveConfig.Look.Canopy
	if type(C) == "table" and type(C.Sway) == "number" then
		SWAY_DEG = C.Sway
	end
end

local function colourFor(col: string, main: Color3, accent: Color3, third: Color3?): Color3
	if col == "main" then
		return main
	elseif col == "accent" then
		return accent
	end
	return third or accent
end

local function makePart(sp: Spec, colour: Color3, at: CFrame, parent: Instance): BasePart
	local p: BasePart
	if sp.cls == "WedgePart" then
		p = Instance.new("WedgePart")
	else
		local part = Instance.new("Part")
		if sp.cls == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
		p = part
	end
	p.Name = "GliderPart"
	p.Anchored = true
	p.Massless = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Material = sp.mat
	p.Color = colour
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = sp.size
	p.CFrame = at -- (before it is parented: never at the origin for a frame)
	p.Parent = parent
	return p
end

local function ribbonOn(part: BasePart, pa: Vector3, pb: Vector3, open: CFrame, life: number, colour: Color3, alpha: number): Trail
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "GliderTrailA", "GliderTrailB"
	a0.Position, a1.Position = open:PointToObjectSpace(pa), open:PointToObjectSpace(pb)
	a0.Parent, a1.Parent = part, part
	local t = Instance.new("Trail")
	t.Name = "GliderTrail"
	t.Attachment0, t.Attachment1 = a0, a1
	t.Lifetime = life
	t.MinLength = 0.2
	t.FaceCamera = true
	t.LightEmission = 0.5
	t.Color = ColorSequence.new(colour)
	t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, alpha), NumberSequenceKeypoint.new(1, 1) })
	t.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) })
	t.Enabled = true
	t.Parent = part
	return t
end

local function idOf(id: any): string
	if type(id) == "string" and (Gliders.row(id) ~= nil or FALLBACK[id] ~= nil) then
		return id
	end
	return "Classic"
end

-- the parts of a style at their open frames (the model's / the rig's first frame), coloured
local function makeParts(id: string, paint: Color3?, model: Model, at: CFrame): ({ BasePart }, Shape, any, { Color3 }?, number)
	local i = info(id)
	local shape = shapeOf(i.style)
	local main, accent, third = Gliders.colors(id, paint)
	local pal = paletteOf(i.anim)
	local steps: { Color3 }? = if pal then stepsOf(i.anim, pal) else nil
	local parts = {}
	for k, sp in shape.specs do
		local colour = colourFor(sp.col, main, accent, third)
		if steps and sp.col ~= "third" then
			colour = steps[math.floor((sp.phase % 1) * STEPS) + 1]
		end
		parts[k] = makePart(sp, colour, at * sp.open, model)
	end
	return parts, shape, i, steps, if pal then (tonumber(pal.period) or 3) else 3
end

function Gliders.build(id: string, paint: Color3?, parent: Instance): Rig
	id = idOf(id)
	local m = Instance.new("Model")
	m.Name = "Glider_" .. id
	local parts, shape, i, steps, period = makeParts(id, paint, m, CFrame.identity)
	local rig: Rig = {
		id = id, style = i.style, model = m, parts = parts, specs = shape.specs, loc = table.create(#parts, CFrame.identity),
		up = shape.up, lines = {}, ribbons = {}, shape = shape, steps = steps, period = period, cidx = table.create(#parts, 0),
	}
	-- the two tip ribbons (today's canopy's), from SkydiveConfig.Look.Trails
	local T = SkydiveConfig and SkydiveConfig.Look and SkydiveConfig.Look.Trails
	local R = type(T) == "table" and T.Ribbon
	local tcol = if type(T) == "table" and typeof(T.Color) == "Color3" then T.Color else Color3.fromRGB(235, 245, 255)
	local life = if type(R) == "table" and type(R.Life) == "number" then R.Life else 1.6
	local alpha = if type(R) == "table" and type(R.Transparency) == "number" then R.Transparency else 0.55
	for _, tip in shape.tips do
		local k = tip[1]
		table.insert(rig.ribbons, ribbonOn(parts[k], tip[2], tip[3], shape.specs[k].open, life, tcol, alpha))
	end
	if shape.tail then
		local tl = shape.tail :: any
		local _, accent = Gliders.colors(id, paint)
		table.insert(rig.ribbons, ribbonOn(parts[tl[1]], tl[2], tl[3], shape.specs[tl[1]].open, (Gliders.Styles.kite :: any).tail.life, accent, 0.1))
	end
	m.Parent = parent
	return rig
end

-- the shoulders on `body` (the upper torso, or the root when there is none): today's numbers
local function shoulder(body: BasePart?, side: number): Vector3
	local isRoot = body == nil or (body :: BasePart).Name == "HumanoidRootPart"
	local sx = if isRoot then 0.9 else (body :: BasePart).Size.X * 0.42
	local sy = if isRoot then 1.2 else (body :: BasePart).Size.Y * 0.48
	return V3(side * sx, sy, 0)
end
Gliders.shoulder = shoulder -- G6 2026-11-28 (Shared/GliderHold: the shop's copy's lines start where the dive's do)

local function beam(a0: Attachment, a1: Attachment, parent: Instance): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = a0, a1
	b.Width0, b.Width1 = 0.08, 0.08
	b.Color = ColorSequence.new(LINE)
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = parent
	return b
end

function Gliders.lines(rig: Rig, body: BasePart): { Instance }
	local out: { Instance } = {}
	for _, ln in rig.shape.lines do
		local k = ln[1]
		local part = rig.parts[k]
		local a0 = Instance.new("Attachment")
		a0.Name = "SkydiveLine"
		a0.Position = shoulder(body, ln[3])
		a0.Parent = body
		table.insert(out, a0)
		table.insert(rig.lines, a0)
		local a1 = Instance.new("Attachment")
		a1.Name = "GliderLine"
		a1.Position = rig.specs[k].open:PointToObjectSpace(ln[2])
		a1.Parent = part
		beam(a0, a1, part)
	end
	return out
end

function Gliders.place(rig: Rig, base: CFrame, open: number, sway: number, t: number, parts: { BasePart }, cfs: { CFrame })
	local g = 0.25 + 0.75 * math.clamp(open, 0, 1)
	local frame = base * CFrame.Angles(0, 0, -rad(SWAY_DEG) * math.clamp(sway, -1, 1))
	local loc = rig.loc
	local n = #parts
	for k, sp in rig.specs do
		local l: CFrame
		if sp.kind == 1 then
			l = arcFrame(sp.a * g, sp.r, sp.up, sp.z)
		elseif sp.kind == 2 then
			l = loc[sp.parent] * sp.off
		else
			l = sp.cf + sp.pull * (1 - g)
		end
		loc[k] = l
		n += 1
		parts[n] = rig.parts[k]
		cfs[n] = frame * l
	end
	-- the neon wave: each cell's colour from the precomputed palette, its phase along the span; written only on a change
	local steps = rig.steps
	if steps then
		local base01 = t / rig.period
		for k, sp in rig.specs do
			if sp.col ~= "third" then
				local idx = math.floor(((base01 + sp.phase) % 1) * STEPS) + 1
				if rig.cidx[k] ~= idx then
					rig.cidx[k] = idx
					rig.parts[k].Color = steps[idx]
				end
			end
		end
	end
end

function Gliders.destroy(rig: Rig)
	for _, a in rig.lines do
		a:Destroy()
	end
	table.clear(rig.lines)
	table.clear(rig.ribbons)
	rig.model:Destroy()
end

function Gliders.model(id: string, paint: Color3?): Model
	id = idOf(id)
	local m = Instance.new("Model")
	m.Name = "Glider_" .. id
	local parts, shape = makeParts(id, paint, m, CFrame.identity)
	-- the lines to where the shoulders hang (both ends on the canopy's own parts: no extra part)
	for _, ln in shape.lines do
		local k = ln[1]
		local open = shape.specs[k].open
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "GliderShoulder", "GliderLine"
		a0.Position = open:PointToObjectSpace(shoulder(nil, ln[3]))
		a1.Position = open:PointToObjectSpace(ln[2])
		a0.Parent, a1.Parent = parts[k], parts[k]
		beam(a0, a1, parts[k])
	end
	if shape.tail then
		local tl = shape.tail :: any
		local _, accent = Gliders.colors(id, paint)
		ribbonOn(parts[tl[1]], tl[2], tl[3], shape.specs[tl[1]].open, (Gliders.Styles.kite :: any).tail.life, accent, 0.1)
	end
	m.WorldPivot = CFrame.identity
	m:SetAttribute("GliderUp", shape.up)
	m:SetAttribute("GliderId", id)
	return m
end

function Gliders.parts(id: string): number
	return #shapeOf(info(idOf(id)).style).specs
end

-- G6 2026-11-28: what a body hanging under the style holds (Shared/GliderHold): its lines' canopy ends (glider space, the
-- body's root at the origin) with the shoulder side each runs to (-1 / 1 the outer pair, -0.45 / 0.45 the middle pair), and the
-- delta's control bar (its two ends on the bar's centre line). Fresh tables: the caller may keep them.
function Gliders.hold(id: string): any
	local i = info(idOf(id))
	local shape = shapeOf(i.style)
	local lines = {}
	for _, ln in shape.lines do
		table.insert(lines, { at = ln[2], side = ln[3] })
	end
	local bar = shape.bar
	return { style = i.style, lines = lines, bar = if bar then { bar[1], bar[2] } else nil }
end

return Gliders
