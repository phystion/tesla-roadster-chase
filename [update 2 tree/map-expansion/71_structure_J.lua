-- map-expansion/71_structure_J.lua: JACKPOT CITY'S STRUCTURE (contract Z2, 2026-11-22: contracts/Z_city_structure.md;
-- the user: "cities seem strcturally basic", "roads of cities can be more complex", "moreunique buildings layouts",
-- "open space should not be open space", "cities need more diversity"; the references Night City and Big USA City in
-- refs/). The roads are layouts/main.lua's (its block "JACKPOT CITY'S STRUCTURE": W.Z2), laid by the standing builders;
-- this lays everything else, ADDED to what stands (nothing of today's is deleted: what a new road or place covers is
-- MOVED to ServerStorage.MXRemoved.StructJ, and "undo" puts it back):
--   the junction plates (a skew street's mouth, 0.05 under the roads' top), the cut sidewalks' corners (W.Z2.fills), the
--   new streets' sidewalks, and FOUR DISTRICTS, each its own block recipes, heights, colours and landmark:
--   OLD TOWN (the north-west blocks): small fronts along a street at a second angle under a lit CANOPY, a MARKET LANE of
--     stalls, courts at its side streets' ends, LUCKY STAR SQUARE on the Strip; THE CRESCENT's curved row and a COURTYARD
--     BLOCK a car drives into. Landmark: THE NEEDLE, the observation tower on Tower Circle at the Strip's north end (seen
--     down the whole Strip); the Lucky Star pylon ends Old Town Main's view.
--   RESORT ROW (along the Strip): a PODIUM RESORT (two towers on a podium whose pool deck a car drives up to by a ramp),
--     the FOUNTAIN COURT (a basin with jets and two bridges, its plaza open onto the Strip), a U-HOTEL round its car court,
--     SKYWAY PARK under the elevated road. Landmark: THE CHIP STACK in the Fountain Court's basin (a gold column with a
--     casino chip at 46, its jets round it), seen from the Strip down its plaza.
--   DESERT EDGE (the east blocks behind the Skyway): two MOTEL COURTS (low wings round a car court at a street's end), a
--     PARKING DECK with ramps to its roof, the car park under the Skyway. Landmark: THE ARROW, a giant neon motel sign.
--   SOUTH GATE (the south blocks): the CONVENTION HALL (one building over most of a block, its forecourt on the Strip, a
--     service alley through the block), PALM PARK (a framed open block). Landmark: THE WELCOME SIGN on Welcome Circle at
--     the Strip's south end (seen down the whole Strip).
-- Every building a solid body (RideWall: 80_ridewalls.lua must list Map.MXBuildings.StructJ); every prop a car can reach
-- breakable (BeachUmbrella / Bench / Palm models and single-part Crate / Fence units, as build/map/breakables.lua knows
-- them); parts anchored, CanTouch off, small parts no shadow. Buildings: Downtown's catalogue (ServerStorage.MapProps.
-- Buildings Pack / Prefab, as 57_fill.lua takes it, by the game's own L.realBuilding) dressed per district, and shapes
-- made from parts here (podium, decks, wings, hall, landmarks).
--   C.run("71_structure_J.lua", mode)   (_G.MX_REGION = "main")
--   "plan"  the plan as data (the offline tools; no Studio call)       "dry"   what prep and apply would do; nothing written
--   "prep"  BEFORE the new roads are laid: moves what every new road, plate and place covers (fill buildings, kerb palms,
--           the old streets' lamps under the Skyway or on a new road, roadside trees) to ServerStorage.MXRemoved.StructJ,
--           and opens the North Spur's east barrier at the Skyway's mouth (MXNS_32), its kept ends laid again as copies
--   "apply" AFTER 40_roads (the new chains), 60_world net / slip, sliproads, 45_signals and 50_sidewalks: lays it all
--           (again = the same), then what "signs" does
--   "signs" each stop sign / signal pole 45_signals.lua stood ON A DECK OR A PLATE at one of this block's legs, moved along
--           its own street, away from its junction, until it stands 1.5 off every deck and plate (45_signals.lua does
--           that for the sky city); run it again after every 45_signals.lua run
--   "undo"  everything this laid gone, the barrier's copies gone, everything moved put back (see reports/Z2.md: the
--           slip road's nose first)
--   "check" in Studio: overlaps, terrain over the new roads, signs, breakables and ride walls, the counts within 1,024
local C, mode = ...
local MODES = { plan = true, dry = true, prep = true, apply = true, signs = true, undo = true, check = true }
assert(MODES[mode], "mode: plan | dry | prep | apply | signs | undo | check")
local W = C.world()
assert(W.region == "main" and W.Z2, "71_structure_J.lua is the mainland's (_G.MX_REGION = \"main\") and needs layouts/main.lua's Z2 block")
local Z = W.Z2
local L = C.lib()
local V3 = Vector3.new
local CF = CFrame.new
local RGB = Color3.fromRGB
local UP = Vector3.yAxis
local TOP = W.TOP -- (0.4: the roads' top over their node's y)
local ROADTOP = TOP - Z.SEP -- plates, courts and lanes: level with the roads, 0.05 under
local WALKTOP = TOP + 0.4 -- the sidewalks' top (50_sidewalks.lua's RISE)
local GROUND = W.SURF -- the city's paved ground (-0.2)
local hull, clipHalf, area = Z.hull, Z.clipHalf, Z.area
local NAME = "StructJ"
-- a convex polygon less convex obstacles (the layout's Z.minus), each obstacle only where it really overlaps the piece:
-- one that only touches it, or lies beside it, leaves the piece whole (no needless cuts into wedges)
local function bbox(q: { Vector3 }): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in q do
		x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
	end
	return x0, x1, z0, z1
end
local function overlapArea(p: { Vector3 }, q: { Vector3 }): number
	local part = p
	for i, a in q do
		local d = (q[i % #q + 1] - a).Unit
		part = clipHalf(part, a, V3(-d.Z, 0, d.X))
		if #part < 3 then return 0 end
	end
	return area(part)
end
local function minusAll(pieces: { { Vector3 } }, obstacles: { { Vector3 } }): { { Vector3 } }
	for _, obs in obstacles do
		local ox0, ox1, oz0, oz1 = bbox(obs)
		local nxt = {}
		for _, p in pieces do
			local px0, px1, pz0, pz1 = bbox(p)
			if px1 <= ox0 + 0.01 or ox1 <= px0 + 0.01 or pz1 <= oz0 + 0.01 or oz1 <= pz0 + 0.01 or overlapArea(p, obs) < 0.05 then
				table.insert(nxt, p)
			else
				for _, q in Z.minus(p, obs) do table.insert(nxt, q) end
			end
		end
		pieces = nxt
	end
	return pieces
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local function perp(u: Vector3): Vector3
	return V3(u.Z, 0, -u.X)
end

----------------------------------------------------------------------------------------
-- LOOKS
----------------------------------------------------------------------------------------
local MAT = Enum.Material
local LOOK = {
	road = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = RGB(82, 82, 84) },
	walk = { Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk },
	plaza = { Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = RGB(176, 166, 146) },
	lawn = { Material = MAT.Grass, Color = RGB(92, 132, 64) },
	water = { Material = MAT.SmoothPlastic, Color = RGB(52, 128, 170), Reflectance = 0.25 },
	stone = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = RGB(196, 188, 170) },
	dark = { Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = RGB(52, 54, 60) },
	deck = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = RGB(128, 126, 122) },
	metal = { Material = MAT.Metal, Color = L.C.DarkMetal },
	glass = { Material = MAT.Glass, Color = RGB(30, 44, 60), Reflectance = 0.2 },
	gold = { Material = MAT.Metal, Color = RGB(214, 170, 72) },
	white = { Material = MAT.SmoothPlastic, Color = RGB(236, 234, 228) },
}
-- each district's palette: its buildings' walls and trim, its neon (by material: no light)
local DISTRICT = {
	OldTown = { walls = { RGB(176, 96, 72), RGB(198, 150, 108), RGB(226, 206, 170), RGB(150, 88, 70), RGB(210, 170, 120), RGB(132, 78, 62) },
		trim = RGB(62, 42, 32), neon = { RGB(255, 196, 80), RGB(255, 74, 60), RGB(70, 225, 205), RGB(255, 96, 170) } },
	ResortRow = { walls = { RGB(38, 34, 58), RGB(24, 30, 52), RGB(52, 28, 48), RGB(30, 30, 36), RGB(64, 44, 30), RGB(20, 40, 46) },
		trim = RGB(22, 22, 28), neon = { RGB(255, 60, 170), RGB(60, 220, 255), RGB(255, 196, 60), RGB(150, 100, 255) } },
	DesertEdge = { walls = { RGB(238, 214, 170), RGB(214, 146, 112), RGB(150, 204, 192), RGB(242, 184, 150), RGB(204, 192, 150), RGB(230, 226, 204) },
		trim = RGB(246, 244, 236), neon = { RGB(70, 230, 210), RGB(255, 100, 160), RGB(255, 150, 60) } },
	SouthGate = { walls = { RGB(230, 226, 214), RGB(200, 196, 186), RGB(172, 182, 192), RGB(214, 206, 190) }, trim = RGB(88, 90, 98),
		neon = { RGB(200, 235, 255), RGB(80, 220, 255) } },
}
local function soft(c: Color3): Color3
	return c:Lerp(Color3.new(1, 1, 1), 0.22):Lerp(Color3.new(0, 0, 0), 0.18)
end

----------------------------------------------------------------------------------------
-- THE PLAN (pure data). Items:
--   { k = "slab", poly (flat, convex), top, depth, look, group }        a flat slab (a box if a rectangle, else wedges)
--   { k = "box" | "cyl", cf, size, look, group, model? ... }            a part (a cylinder along cf's x axis)
--   { k = "bldg", c, f (front), w, d, hmax, class, base, district }     a catalogue building on its lot (chosen in Studio)
--   { k = "palm" | "umbrella" | "bench" | "crate" | "fence" ... }       breakable props
--   { k = "light", model, at, ... }  { k = "text", model, part, ... }  a light in a part / a sign's words
-- plan.claims: the footprints prep clears (what stands on one is moved)
----------------------------------------------------------------------------------------
local plan = { items = {}, models = {}, claims = {}, notes = {} }
local function add(it: any): any
	table.insert(plan.items, it)
	return it
end
-- a rect centred at c, w along u, d across it
local function rectPoly(c: Vector3, u: Vector3, w: number, d: number): { Vector3 }
	local n = perp(u)
	return hull({ c + u * (w / 2) + n * (d / 2), c - u * (w / 2) + n * (d / 2), c - u * (w / 2) - n * (d / 2), c + u * (w / 2) - n * (d / 2) })
end
local function box2(x0: number, z0: number, x1: number, z1: number): { Vector3 }
	return hull({ V3(x0, 0, z0), V3(x1, 0, z0), V3(x1, 0, z1), V3(x0, 0, z1) })
end
-- a convex polygon pushed out by `by` (each corner along its bisector: enough for the margins here)
local function grow(poly: { Vector3 }, by: number): { Vector3 }
	local cx, cz = 0, 0
	for _, p in poly do
		cx += p.X
		cz += p.Z
	end
	local c = V3(cx / #poly, 0, cz / #poly)
	local out = {}
	for i, p in poly do
		local d = p - c
		out[i] = p + (if d.Magnitude > 1e-6 then d.Unit * by * 1.42 else Vector3.zero)
	end
	return out
end
local function claim(poly: { Vector3 }, why: string, margin: number?)
	table.insert(plan.claims, { poly = if margin and margin > 0 then grow(poly, margin) else poly, why = why })
end
local function model(name: string, group: string, opts: any?): string
	local key = group .. "/" .. name
	assert(not plan.models[key], "two models named " .. key)
	plan.models[key] = { name = name, group = group, ride = opts and opts.ride, doors = opts and opts.doors }
	return key
end
local function slab(poly: { Vector3 }, top: number, depth: number, look: string, group: string, mdl: string?)
	add({ k = "slab", poly = poly, top = top, depth = depth, look = look, group = group, model = mdl })
end
local function box(cf: CFrame, size: Vector3, look: string, group: string, opts: any?)
	local o = opts or {}
	add({ k = if o.cyl then "cyl" else "box", cf = cf, size = size, look = look, group = group, model = o.model, deco = o.deco, neon = o.neon,
		name = o.name, color = o.color, transparency = o.transparency })
end
local function neonBar(a: Vector3, b: Vector3, thick: number, color: Color3, group: string, mdl: string?)
	if (b - a).Magnitude < 0.2 then return end
	box(CFrame.lookAt((a + b) / 2, b), V3(thick, thick, (b - a).Magnitude), "white", group, { model = mdl, neon = true, color = soft(color), deco = true, name = "Neon" })
end
local function light(mdl: string, at: string, range: number, brightness: number, color: Color3)
	add({ k = "light", model = mdl, at = at, range = range, brightness = brightness, color = color })
end
local function chainOf(name: string): any
	local ch = Z.chains[name]
	assert(ch, "no chain " .. name)
	return ch
end
-- the point and the direction `s` studs along a chain's line (flat, from its first point)
local function along(name: string, s: number): (Vector3, Vector3)
	local pts = chainOf(name).pts
	local acc = 0
	for i = 2, #pts do
		local a, b = flat(pts[i - 1]), flat(pts[i])
		local len = (b - a).Magnitude
		if acc + len >= s or i == #pts then return a + (b - a).Unit * math.clamp(s - acc, 0, len), (b - a).Unit end
		acc += len
	end
	error("along: an empty chain")
end
-- a street's turning court's radius (the layout's Z.pads)
local function padR(name: string): number
	for _, p in Z.pads do
		if p.name == name then return p.r end
	end
	error("no court at the end of " .. name)
end
local function lengthOf(name: string): number
	local pts, len = chainOf(name).pts, 0
	for i = 2, #pts do len += (flat(pts[i]) - flat(pts[i - 1])).Magnitude end
	return len
end

----------------------------------------------------------------------------------------
-- THE ROADS' FOOTPRINTS: this block's decks (trims applied) and pads, its plates and fills (claimed: prep clears them);
-- and the old streets near the city with their sidewalks (no lot of this plan comes on one)
----------------------------------------------------------------------------------------
local roadPolys = {} -- this block's: { poly, chain, raised }
local function deckPieces(ch: any, extra: number): { { Vector3 } }
	local pts = {}
	for i, p in ch.pts do pts[i] = p end
	local n = #pts
	if ch.trim0 then pts[1] = pts[1] + (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] = pts[n] + (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local out = {}
	for i = 2, n do
		local u = flat(pts[i] - pts[i - 1])
		if u.Magnitude > 0.05 then table.insert(out, rectPoly((flat(pts[i - 1]) + flat(pts[i])) / 2, u.Unit, u.Magnitude + 1, ch.width + 2 * extra)) end
	end
	return out
end
for _, name in Z.order do
	local ch = Z.chains[name]
	for _, poly in deckPieces(ch, 0) do
		table.insert(roadPolys, { poly = poly, chain = name, raised = ch.raised })
		claim(poly, "road " .. name, if ch.raised then 12 else 4)
	end
end
-- every deck near the city exactly as 40_roads.lua lays it (the layout's Z.quadsOf: trims, mitres), and the plates:
-- what this builder's pavings and sidewalks stop at, edge to edge
local exact = {}
for _, ch in W.Chains do
	local near = false
	for _, p in ch.pts do
		if p.X > -1200 and p.X < 2300 and p.Z > -8200 and p.Z < -3400 then
			near = true
			break
		end
	end
	if near then
		for _, q in Z.quadsOf(ch) do table.insert(exact, q) end
	end
end
-- THE TURNING COURTS at the side and court streets' ends (the layout's Z.pads): a square twice the pad's radius across,
-- square to the street and centred on its end, level with the plates (0.05 under the roads' top), less the street's own
-- deck (three slabs); laid here, not by 40_roads.lua (no EndPad: its cylinder against these pavings would leave slivers
-- of ground or of overlap round its rim)
local courts = {}
for _, p in Z.pads do
	local pts = chainOf(p.name).pts
	local u = flat(pts[#pts] - pts[#pts - 1]).Unit
	local poly = rectPoly(flat(p.at), u, 2 * p.r, 2 * p.r)
	for _, piece in minusAll({ poly }, exact) do
		if area(piece) > 0.5 then slab(piece, ROADTOP, 1.2, "road", "Courts") end
	end
	table.insert(courts, poly)
	table.insert(roadPolys, { poly = poly, chain = p.name })
	claim(poly, "court " .. p.name, 4)
end
for _, p in Z.plates do
	slab(p.poly, ROADTOP, 1.2, "road", "Plates")
	claim(p.poly, "plate " .. p.at, 3)
	table.insert(exact, p.poly)
end
for _, c in courts do table.insert(exact, c) end
for _, f in Z.fills do
	slab(f.poly, WALKTOP, WALKTOP - GROUND + 1, "walk", "Walks")
	claim(f.poly, "fill " .. f.at, 0)
end
local roadOnly = {}
for _, r in roadPolys do table.insert(roadOnly, r.poly) end
for _, p in Z.plates do table.insert(roadOnly, p.poly) end
-- the old streets: the Jackpot grid's decks with both sidewalks, the links', the trunks' decks with their barriers
local oldPolys = {}
do
	local mine = {}
	for _, name in Z.order do mine[name] = true end
	local walk = {}
	for _, l in Z.lines do walk[l.at] = l.w end
	for _, ch in W.Chains do
		if mine[ch.name] then continue end
		local near = false
		for _, p in ch.pts do
			if p.X > -1100 and p.X < 2200 and p.Z > -8100 and p.Z < -3500 then near = true end
		end
		if not near then continue end
		local extra = if ch.kind == "highway" then 4 elseif ch.district == "Jackpot" and string.find(ch.name, "^JLink") == nil then 14 else 2
		for _, poly in deckPieces(ch, extra) do table.insert(oldPolys, poly) end
	end
end
plan.oldPolys = oldPolys
-- the piers 40_roads.lua stands under the Skyway (its own rule: every pierStep along the deck's 3D arc where the deck's
-- underside is over 4 above the ground; none where a road lies under it): every place keeps off them
local skyPier = {}
do
	local ch = Z.chains.JSkyway
	local pts = ch.pts
	local step = ch.pierStep or 72
	local arc = { 0 }
	for i = 2, #pts do arc[i] = arc[i - 1] + (pts[i] - pts[i - 1]).Magnitude end
	local k = 1
	while k * step < arc[#arc] do
		local s = k * step
		for i = 2, #pts do
			if s <= arc[i] then
				local p = pts[i - 1]:Lerp(pts[i], (s - arc[i - 1]) / (arc[i] - arc[i - 1]))
				local under = p.Y + TOP - 2
				if under - GROUND > 4 then table.insert(skyPier, { p = flat(p), dir = flat(pts[i] - pts[i - 1]).Unit, under = under, s = s }) end
				break
			end
		end
		k += 1
	end
end
plan.piers = skyPier
local function pierPolys(margin: number): { { Vector3 } }
	local out = {}
	for _, pr in skyPier do table.insert(out, rectPoly(pr.p, pr.dir, 6 + 2 * margin, 6 + 2 * margin)) end
	return out
end

----------------------------------------------------------------------------------------
-- WHAT STANDS AND MUST STAY FREE (never claimed, never built on): the bank, the two store lots kept for the robbery job,
-- the two quest people's spots
----------------------------------------------------------------------------------------
plan.keep = {
	{ name = "the Jackpot bank (TAKEN)", poly = box2(282, -5649, 359, -5603) },
	{ name = "store lot J_100 (TAKEN)", poly = box2(690, -6084, 769, -6030) },
	{ name = "store lot J_069 (TAKEN)", poly = box2(908, -6885, 997, -6796) },
	{ name = "ACE's spot", poly = rectPoly(V3(433, 0, -5923), V3(0, 0, 1), 16, 16) },
	{ name = "DICE's spot", poly = rectPoly(V3(1021, 0, -5513), V3(1, 0, 0), 16, 16) },
}
local keepPolys = {}
for _, k in plan.keep do table.insert(keepPolys, k.poly) end

----------------------------------------------------------------------------------------
-- LOTS: checked against this block's roads, the old streets, the piers, what stays free and the places before it; a lot
-- that meets any is not used (counted in plan.rejected)
----------------------------------------------------------------------------------------
local taken = {}
local function hits(poly: { Vector3 }, list: { { Vector3 } }): boolean
	local px0, px1, pz0, pz1 = bbox(poly)
	for _, q in list do
		local qx0, qx1, qz0, qz1 = bbox(q)
		if px1 > qx0 and qx1 > px0 and pz1 > qz0 and qz1 > pz0 and overlapArea(poly, q) > 0.5 then return true end
	end
	return false
end
local rejected = {}
plan.rejected = rejected
local function free(poly: { Vector3 }, margin: number, why: string): boolean
	local g = if margin > 0 then grow(poly, margin) else poly
	if hits(g, roadOnly) or hits(g, oldPolys) or hits(g, keepPolys) or hits(g, taken) or hits(g, pierPolys(1)) then
		rejected[why] = (rejected[why] or 0) + 1
		return false
	end
	return true
end
-- a place's footprint: taken (no later lot on it) and claimed (prep moves what stands on it)
local function place(poly: { Vector3 }, why: string)
	table.insert(taken, poly)
	claim(poly, why, 3)
end
-- a catalogue building: c its foot's centre, f the way its front faces, w along its front, d deep
local nBldg = 0
local function building(district: string, c: Vector3, f: Vector3, w: number, d: number, class: string, hmax: number, base: number?, why: string?): boolean
	local poly = rectPoly(c, perp(f), w, d)
	if not base and not free(poly, 2, why or (district .. " building")) then return false end
	nBldg += 1
	local name = ("Z2_%s_%03d"):format(district, nBldg)
	model(name, "Buildings", { ride = true })
	add({ k = "bldg", c = flat(c), f = f, w = w, d = d, class = class, hmax = hmax, base = base or GROUND, district = district, model = "Buildings/" .. name })
	if not base then place(poly, name) end
	return true
end
-- buildings side by side along a line (a .. a + u * len), their fronts to it, set back `back`, `wmin .. wmax` wide,
-- `dmin .. dmax` deep, `gap` apart, on side `side` (+1: the side perp(u) points to)
-- (the lots' sizes from a small generator of this file's own, Park-Miller, exact in doubles: the same numbers offline and
-- in Studio, so the plan the offline checks measured is the plan Studio lays; Random's stream is the engine's own)
local lotSeed = 7102
local lotRng = {}
function lotRng:NextNumber(a: number, b: number): number
	lotSeed = (lotSeed * 16807) % 2147483647
	return a + (b - a) * (lotSeed / 2147483647)
end
local function row(district: string, a: Vector3, u: Vector3, len: number, side: number, back: number, wmin: number, wmax: number, dmin: number, dmax: number, gap: number, class: string, hmax: number)
	local n = perp(u) * side
	local s = 0
	while s < len - wmin do
		local w = math.min(lotRng:NextNumber(wmin, wmax), len - s)
		local d = lotRng:NextNumber(dmin, dmax)
		if building(district, a + u * (s + w / 2) + n * (back + d / 2), -n, w, d, class, hmax) then s += w + gap else s += 10 end
	end
end

----------------------------------------------------------------------------------------
-- PROPS (breakable): a palm (the game's own Palm, as 57_fill.lua stands its kerb palms), a parasol (coast.lua's
-- BeachUmbrella), a bench (uptown.lua's), a crate or a fence panel / bollard (escapes.lua's single-part units)
----------------------------------------------------------------------------------------
local function palm(p: Vector3, top: number, scale: number?, checked: boolean?)
	if checked ~= false and not free(rectPoly(p, V3(1, 0, 0), 3, 3), 1, "palm") then return end
	add({ k = "palm", p = V3(p.X, top, p.Z), scale = scale })
end
local function umbrella(p: Vector3, top: number, color: Color3)
	add({ k = "umbrella", p = V3(p.X, top, p.Z), color = color })
end
local function bench(p: Vector3, face: Vector3, top: number)
	add({ k = "bench", p = V3(p.X, top, p.Z), face = face })
end
local function crate(p: Vector3, top: number, s: number, yaw: number?, kind: string?)
	add({ k = "crate", p = V3(p.X, top, p.Z), s = s, yaw = yaw or 0, kind = kind })
end

----------------------------------------------------------------------------------------
-- THE NEW STREETS' SIDEWALKS (10 wide, the grid's paving) along a chain, from where its deck starts to where it ends,
-- never over a cut's corner (its fill), a deck, a plate, a pad or `more`
----------------------------------------------------------------------------------------
local cutRects = {}
for _, c in Z.cuts do
	for _, l in Z.lines do
		if l.ew == c.ew and math.abs(l.at - c.at) < 0.01 then table.insert(cutRects, Z.stripRect(l, c.side, c.lo, c.hi)) end
	end
end
local function walkAlong(name: string, w: number, more: { { Vector3 } }?)
	local ch = chainOf(name)
	local pts = {}
	for i, p in ch.pts do pts[i] = flat(p) end
	local n = #pts
	if ch.trim0 then pts[1] = pts[1] + (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] = pts[n] + (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local secs = L.sections(pts, nil, false)
	local h = ch.width / 2
	local obstacles = table.clone(exact)
	for _, r in cutRects do table.insert(obstacles, r) end
	for _, q in more or {} do table.insert(obstacles, q) end
	for i = 1, n - 1 do
		for _, side in { 1, -1 } do
			local q = { L.secPoint(secs[i], side * h), L.secPoint(secs[i], side * (h + w)), L.secPoint(secs[i + 1], side * (h + w)), L.secPoint(secs[i + 1], side * h) }
			for k, p in q do q[k] = flat(p) end
			for _, piece in minusAll({ hull(q) }, obstacles) do
				if area(piece) > 1 then
					slab(piece, WALKTOP, WALKTOP - GROUND + 1, "walk", "Walks")
					place(piece, "sidewalk of " .. name)
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------
-- THE CIRCUSES: an island (a stone drum 1.6 over the ground, its lawn), a sidewalk band round the ring (12 wide, mitred
-- as the ring's deck is), the spokes' sidewalks (14 wide, the Strip's); palms round each island
----------------------------------------------------------------------------------------
for _, cir in Z.circles do
	local c = flat(cir.centre)
	local isl = cir.island
	box(CF(c.X, GROUND + 0.6, c.Z) * CFrame.Angles(0, 0, math.pi / 2), V3(2.4, isl * 2, isl * 2), "stone", "Circus", { cyl = true, name = "Island" })
	box(CF(c.X, GROUND + 1.9, c.Z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.4, isl * 2 - 3, isl * 2 - 3), "lawn", "Circus", { cyl = true, name = "IslandLawn", deco = true })
	place(rectPoly(c, V3(1, 0, 0), isl * 2, isl * 2), "island")
	local ring = chainOf(cir.ring)
	local pts = {}
	for i, p in ring.pts do pts[i] = flat(p) end
	local n = #pts
	local secs = L.sections(pts, nil, false)
	local joint = L.sections({ pts[n - 1], pts[1], pts[2] }, nil, false)[2]
	secs[1], secs[n] = joint, joint
	local h = cir.w / 2
	local spokeBand = rectPoly(c + cir.toCity * (cir.R + 45), cir.toCity, 100, 52 + 2 * 14)
	-- (the band's side: away from the centre)
	for i = 1, n - 1 do
		local m = (L.secPoint(secs[i], 1) - L.secPoint(secs[i], -1))
		local out = if (L.secPoint(secs[i], 1) - c).Magnitude > (L.secPoint(secs[i], -1) - c).Magnitude then 1 else -1
		local q = { L.secPoint(secs[i], out * h), L.secPoint(secs[i], out * (h + 12)), L.secPoint(secs[i + 1], out * (h + 12)), L.secPoint(secs[i + 1], out * h) }
		for k, p in q do q[k] = flat(p) end
		local _ = m
		for _, piece in minusAll({ hull(q) }, { spokeBand }) do
			if area(piece) > 1 then
				slab(piece, WALKTOP, WALKTOP - GROUND + 1, "walk", "Walks")
				place(piece, "circus sidewalk")
			end
		end
	end
	-- the ring's outer edge as one polygon (its deck's outer corners), and the spoke's two sidewalks from the grid's outer
	-- strip (the cross street's far sidewalk edge: its half 18 + 12) to it
	local outer = {}
	for i = 1, n - 1 do
		local a, b = L.secPoint(secs[i], h), L.secPoint(secs[i], -h)
		table.insert(outer, flat(if (a - c).Magnitude > (b - c).Magnitude then a else b))
	end
	outer = hull(outer)
	local s = flat(cir.start)
	local u = cir.toCity
	local edge = (s - c).Magnitude - 30
	for _, side in { 1, -1 } do
		local nn = perp(u) * side
		for _, piece in minusAll({ hull({ c + nn * 26, c + u * edge + nn * 26, c + u * edge + nn * 40, c + nn * 40 }) }, { outer }) do
			if area(piece) > 1 then
				slab(piece, WALKTOP, WALKTOP - GROUND + 1, "walk", "Walks")
				place(piece, "spoke sidewalk")
			end
		end
	end
	local th0 = math.atan2(cir.toCity.Z, cir.toCity.X)
	for k = 0, 5 do
		local th = th0 + math.pi / 6 + k * math.pi / 3
		add({ k = "palm", p = V3(c.X + math.cos(th) * (isl - 7), GROUND + 2.1, c.Z + math.sin(th) * (isl - 7)), scale = 1.05 })
	end
end

----------------------------------------------------------------------------------------
-- LANDMARKS: THE NEEDLE (Tower Circle) and THE WELCOME SIGN (Welcome Circle)
----------------------------------------------------------------------------------------
local function circus(key: string): any
	for _, x in Z.circles do
		if x.key == key then return x end
	end
	error("no circus " .. key)
end
-- THE NEEDLE: a drum, a shaft to 300, a two-tier pod with a neon ring, a cap and a spire to 400 with a red beacon; solid;
-- two lights (the beacon and the pod)
do
	local c = flat(circus("Tower").centre)
	local m = model("TheNeedle", "Landmarks", { ride = true })
	local function cyl(y0: number, y1: number, r: number, look: string, o: any?)
		local opts = o or {}
		opts.cyl, opts.model = true, m
		box(CF(c.X, (y0 + y1) / 2, c.Z) * CFrame.Angles(0, 0, math.pi / 2), V3(y1 - y0, r * 2, r * 2), look, "Landmarks", opts)
	end
	cyl(GROUND + 1.8, 14, 22, "stone", { name = "Drum" }) -- (on the island's stone top, GROUND + 1.8)
	cyl(14, 296, 8, "white", { name = "Shaft" })
	cyl(296, 310, 30, "dark", { name = "PodLow" })
	cyl(310, 324, 26, "glass", { name = "PodGlass" })
	cyl(324, 330, 28, "dark", { name = "PodRoof" })
	cyl(309.4, 310.6, 30.8, "white", { name = "PodRing", neon = true, color = soft(RGB(255, 196, 80)), deco = true })
	cyl(330, 348, 6, "white", { name = "Cap" })
	cyl(348, 400, 1.4, "metal", { name = "Spire" })
	box(CF(c.X, 401.4, c.Z), V3(3, 3, 3), "white", "Landmarks", { model = m, neon = true, color = RGB(255, 40, 40), deco = true, name = "Beacon" })
	light(m, "Beacon", 40, 2, RGB(255, 60, 60))
	light(m, "PodRing", 60, 1.2, RGB(255, 200, 120))
end
-- THE WELCOME SIGN: two pylons and a board facing the Strip, neon round it, a star, its words; one light
do
	local cir = circus("Welcome")
	local c = flat(cir.centre)
	local u = cir.toCity
	local n = perp(u)
	local m = model("WelcomeSign", "Landmarks", { ride = true })
	-- (the pylons from the island's stone top to the board's bottom, 20)
	for _, side in { 1, -1 } do
		local p = c + n * (side * 16)
		box(CF(p.X, (GROUND + 1.8 + 20) / 2, p.Z), V3(3, 20 - GROUND - 1.8, 3), "metal", "Landmarks", { model = m, name = "Pylon" })
	end
	local bc = CFrame.lookAt(V3(c.X, 32, c.Z), V3(c.X, 32, c.Z) + u)
	box(bc, V3(46, 24, 1.6), "white", "Landmarks", { model = m, name = "Board", color = RGB(242, 238, 226) })
	for _, x in { -23.4, 23.4 } do
		box(bc * CF(x, 0, -0.4), V3(0.5, 24.8, 0.5), "white", "Landmarks", { model = m, neon = true, color = soft(RGB(255, 196, 80)), deco = true, name = "Neon" })
	end
	for _, y in { -12.4, 12.4 } do
		box(bc * CF(0, y, -0.4), V3(47.3, 0.5, 0.5), "white", "Landmarks", { model = m, neon = true, color = soft(RGB(255, 74, 60)), deco = true, name = "Neon" })
	end
	box(bc * CF(0, 16, 0) * CFrame.Angles(0, 0, math.rad(45)), V3(6, 6, 0.8), "white", "Landmarks", { model = m, neon = true, color = soft(RGB(255, 74, 60)), deco = true, name = "Star" })
	add({ k = "text", model = m, part = "Board", face = "Front", lines = { "WELCOME TO", "JACKPOT CITY" }, color = RGB(196, 30, 40) })
	light(m, "Star", 50, 1.4, RGB(255, 210, 150))
end

----------------------------------------------------------------------------------------
-- THE SKYWAY'S NEON: a line along the top of each of its barriers (40_roads.lua's beams: their top face 3.2 over the
-- deck's top, centred 1 outside its edge), piece by piece, 0.3 short of each joint (no two lines meet in one plane); by
-- material, no light (the Skyway has no lamps: the city's light budget)
----------------------------------------------------------------------------------------
do
	local ch = chainOf("JSkyway")
	local pts = {}
	for i, p in ch.pts do pts[i] = V3(p.X, p.Y + TOP, p.Z) end
	local secs = L.sections(pts, nil, false)
	local m = model("SkywayNeon", "Skyway", { ride = false })
	local col = DISTRICT.ResortRow.neon[2]
	for i = 1, #pts - 1 do
		local up = L.secUp(secs[i])
		for _, side in { 1, -1 } do
			local a = L.secPoint(secs[i], side * (ch.width / 2 + 1)) + up * 3.4
			local b = L.secPoint(secs[i + 1], side * (ch.width / 2 + 1)) + up * 3.4
			if (b - a).Magnitude > 1 then
				local d = (b - a).Unit
				neonBar(a + d * 0.3, b - d * 0.3, 0.4, col, "Skyway", m)
			end
		end
	end
end

----------------------------------------------------------------------------------------
-- OLD TOWN (the north-west block): Main's sidewalks, the CANOPY over Main (170 .. 480 along it), small fronts along Main
-- and its side streets, rings of small fronts round the courts, the MARKET LANE's stalls, LUCKY STAR SQUARE and its pylon
----------------------------------------------------------------------------------------
do
	local OT = Z.oldTown
	local u, n = OT.u, perp(OT.u)
	local j1, j2, mainLen = 260, 440, 620
	-- LUCKY STAR SQUARE first (Main's sidewalks keep off it): from Main's end to the Strip's deck over the cut of its
	-- west sidewalk, level with the road
	local E = OT.E
	-- (edge to edge: Main's end face, the Strip's deck edge x 374, the west sidewalk's cut z -7,088 .. -7,256)
	local sq = hull({ E + n * 18, E - n * 18, V3(360, 0, -7088), V3(374, 0, -7088), V3(374, 0, -7256), V3(236, 0, -7256) })
	walkAlong("JOldMain", 10, { sq })
	slab(sq, ROADTOP, 1.2, "plaza", "OldTown")
	place(sq, "Lucky Star Square")
	do
		local pc = V3(292, 0, -7172)
		local m2 = model("LuckyStar", "Landmarks", { ride = true })
		box(CF(pc.X, ROADTOP + 0.6, pc.Z), V3(16, 1.2, 16), "stone", "Landmarks", { model = m2, name = "Base" })
		box(CF(pc.X, (ROADTOP + 1.2 + 118) / 2, pc.Z), V3(4, 118 - ROADTOP - 1.2, 4), "metal", "Landmarks", { model = m2, name = "Mast" })
		local sc = CFrame.lookAt(V3(pc.X, 92, pc.Z), V3(pc.X, 92, pc.Z) + V3(1, 0, 0))
		box(sc * CF(0, 0, -2.8), V3(22, 36, 1.6), "white", "Landmarks", { model = m2, name = "Sign", color = RGB(40, 30, 60) })
		add({ k = "text", model = m2, part = "Sign", face = "Front", lines = { "LUCKY", "STAR" }, color = RGB(255, 200, 80) })
		for _, x in { -11.3, 11.3 } do
			box(sc * CF(x, 0, -2.8), V3(0.5, 36.6, 2.2), "white", "Landmarks", { model = m2, neon = true, color = soft(RGB(255, 74, 60)), deco = true, name = "Neon" })
		end
		box(CF(pc.X, 121, pc.Z) * CFrame.Angles(0, 0, math.rad(45)), V3(9, 9, 1.2), "white", "Landmarks", { model = m2, neon = true, color = soft(RGB(255, 200, 80)), deco = true, name = "Star" })
		light(m2, "Star", 50, 1.4, RGB(255, 210, 140))
		for _, d in { V3(1, 0, 0), V3(-1, 0, 0), V3(0, 0, 1), V3(0, 0, -1) } do crate(pc + d * 12, ROADTOP, 3, 0, "Fence") end
		for _, p in { V3(250, 0, -7114), V3(352, 0, -7110), V3(352, 0, -7238), V3(256, 0, -7238) } do palm(p, ROADTOP, 1.1, false) end
		bench(V3(300, 0, -7122), V3(0, 0, -1), ROADTOP)
		bench(V3(300, 0, -7222), V3(0, 0, 1), ROADTOP)
	end
	-- the canopy: two rows of columns 29.5 off Main's line every 40 (none at the side streets), a roof 61 wide at 34 ..
	-- 35.4 (short of the fronts at 31), neon under it across every 20 and along its two edges; one light
	local m = model("Canopy", "OldTown", { ride = true })
	local c0, c1 = 170, 480
	for s = c0, c1, 40 do
		if math.abs(s - j1) > 26 and math.abs(s - j2) > 26 then
			for _, side in { 1, -1 } do
				local p = OT.corner + u * s + n * (side * 29.5)
				box(CF(p.X, (GROUND + 34) / 2, p.Z), V3(2.4, 34 - GROUND, 2.4), "metal", "OldTown", { model = m, name = "Column" })
			end
		end
	end
	local mid = OT.corner + u * ((c0 + c1) / 2)
	box(CFrame.lookAt(V3(mid.X, 34.7, mid.Z), V3(mid.X, 34.7, mid.Z) + u), V3(61, 1.4, c1 - c0 + 6), "dark", "OldTown", { model = m, name = "Roof" })
	for s = c0 + 5, c1 - 5, 20 do
		local p = OT.corner + u * s
		neonBar(V3(p.X, 33.7, p.Z) - n * 29, V3(p.X, 33.7, p.Z) + n * 29, 0.5, DISTRICT.OldTown.neon[(math.floor(s / 20) % 4) + 1], "OldTown", m)
	end
	for _, side in { 1, -1 } do
		local a, b = OT.corner + u * c0 + n * (side * 30.2), OT.corner + u * c1 + n * (side * 30.2)
		neonBar(V3(a.X, 33.6, a.Z), V3(b.X, 33.6, b.Z), 0.6, RGB(255, 196, 80), "OldTown", m)
	end
	light(m, "Roof", 60, 1.1, RGB(255, 205, 140))
	-- (the side streets and the market lane first: Main's fronts then fill what they leave)
	-- (OLD TOWN'S LOTS, from the real catalogue (ServerStorage.MapProps.Buildings as the place file holds it on 2026-11-22;
	-- tools/z2_check.py lists each lot's fits): a lot 50 .. 62 across and deep, 80 tall, takes Pack 01 / 02 / 07 at 0.3 ..
	-- 0.48 and Prefab A / B / F / M at 0.8 .. 1 (C and E from 56): small fronts, 25 .. 80 tall)
	-- the side streets' fronts, and a ring of small fronts round each court
	for _, name in { "JOldNW1", "JOldSE1", "JOldSE2" } do
		local ch = chainOf(name)
		local a, b = flat(ch.pts[1]), flat(ch.pts[#ch.pts])
		local du, len = (b - a).Unit, (b - a).Magnitude
		for _, side in { 1, -1 } do row("OldTown", a + du * 34, du, len - 34 - 30, side, ch.width / 2 + 4, 50, 60, 50, 60, 4, "small", 80) end
		for _, k in { -1, 0, 1 } do
			local dir = (du * math.cos(k * 1.1) + perp(du) * math.sin(k * 1.1)).Unit
			building("OldTown", b + dir * (padR(name) + 32), -dir, 52, 52, "small", 80)
		end
	end
	-- THE MARKET LANE (24 wide): a paved strip each side 12 wide (a kerb over the lane) with stalls every 26 (a parasol, a
	-- counter, crates), small fronts behind
	do
		local ch = chainOf("JOldMarket")
		local a, b = flat(ch.pts[1]), flat(ch.pts[#ch.pts])
		local du, len = (b - a).Unit, (b - a).Magnitude
		local nn = perp(du)
		local cols = DISTRICT.OldTown.neon
		for _, side in { 1, -1 } do
			local strip = hull({ a + du * 30 + nn * (side * 12), a + du * (len - 26) + nn * (side * 12), a + du * (len - 26) + nn * (side * 24), a + du * 30 + nn * (side * 24) })
			if free(strip, 0, "market strip") then
				slab(strip, WALKTOP, WALKTOP - GROUND + 1, "plaza", "OldTown")
				place(strip, "market strip")
				local k = 0
				for s = 40, len - 40, 26 do
					k += 1
					local p = a + du * s + nn * (side * 18)
					umbrella(p, WALKTOP, cols[(k % #cols) + 1])
					crate(p + nn * (side * 3.5), WALKTOP, 2.6, 0)
					crate(p + du * 4 + nn * (side * 3.5), WALKTOP, 2.0, 0.4)
				end
			end
			row("OldTown", a + du * 34, du, len - 34 - 30, side, 24 + 3, 50, 58, 50, 56, 3, "small", 80)
		end
		for _, k in { -1, 1 } do
			local dir = (du * math.cos(k * 0.9) + perp(du) * math.sin(k * 0.9)).Unit
			building("OldTown", b + dir * (padR("JOldMarket") + 30), -dir, 52, 52, "small", 80)
		end
	end
	-- small fronts along Main, behind its sidewalk and the colonnade (from 31 off its line), not across the side streets
	for _, side in { 1, -1 } do
		for _, span in { { OT.t0 + 6, j1 - 20 }, { j1 + 20, j2 - 20 }, { j2 + 20, mainLen - 66 } } do
			row("OldTown", OT.corner + u * span[1], u, span[2] - span[1], side, 31, 50, 62, 50, 62, 4, "small", 80)
		end
	end
end

----------------------------------------------------------------------------------------
-- THE CRESCENT (the block south of Old Town): its sidewalks (none across the courtyard's mouth), a curved row facing it
-- on its inside (toward AvWest), and a COURTYARD BLOCK on its outside: three buildings in a U round a paved court with a
-- fountain, its mouth from the Crescent
----------------------------------------------------------------------------------------
do
	local cc = V3(82, 0, -6440)
	local mouth = box2(-52, -6470, 27, -6410)
	walkAlong("JCrescent", 10, { mouth })
	local len = lengthOf("JCrescent")
	local ch = chainOf("JCrescent")
	-- (a lot 56 x 60, 90 tall, takes twelve of the catalogue's small set)
	for s = ch.trim0 + 20, len - ch.trim1 - 50, 64 do
		local p, u = along("JCrescent", s + 28)
		local n = perp(u)
		if n.X > 0 then n = -n end
		building("OldTown", p + n * 60, -n, 56, 60, "small", 90)
	end
	local court = rectPoly(cc, V3(1, 0, 0), 110, 96)
	if free(court, 0, "courtyard court") then
		slab(court, ROADTOP, 1.2, "plaza", "Courtyard")
		place(court, "courtyard court")
		for _, piece in minusAll({ mouth }, exact) do slab(piece, ROADTOP, 1.2, "road", "Courtyard") end
		place(mouth, "courtyard mouth")
		building("OldTown", V3(82, 0, -6538), V3(0, 0, 1), 120, 70, "mid", 90)
		building("OldTown", V3(82, 0, -6342), V3(0, 0, -1), 120, 70, "mid", 90)
		building("OldTown", V3(173, 0, -6440), V3(-1, 0, 0), 96, 50, "small", 80)
		local fm = model("CourtFountain", "Courtyard", { ride = false })
		box(CF(cc.X, ROADTOP + 0.8, cc.Z) * CFrame.Angles(0, 0, math.pi / 2), V3(1.6, 18, 18), "stone", "Courtyard", { cyl = true, model = fm, name = "Basin" })
		box(CF(cc.X, ROADTOP + 1.7, cc.Z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.3, 15, 15), "water", "Courtyard", { cyl = true, model = fm, deco = true, name = "Water" })
		box(CF(cc.X, ROADTOP + 5.6, cc.Z), V3(1.6, 8, 1.6), "white", "Courtyard", { model = fm, neon = true, color = soft(RGB(70, 225, 205)), deco = true, name = "Jet", transparency = 0.4 })
		for _, p in { V3(42, 0, -6478), V3(122, 0, -6478), V3(42, 0, -6402), V3(122, 0, -6402) } do palm(p, ROADTOP, 0.95, false) end
	end
end

----------------------------------------------------------------------------------------
-- RESORT ROW
----------------------------------------------------------------------------------------
-- THE PODIUM RESORT (the second block west of the Strip): a podium 250 x 190, its deck at 18; from the drive's turning
-- pad a forecourt to a ramp (13 %) up the podium's west side to a landing on the deck; two catalogue towers on the deck,
-- a pool and parasols, a parapet round it but at the landing
do
	local x0, x1, z0, z1 = -78, 172, -5252, -5062
	local H = 18
	local body, landing = box2(x0, z0, x1, z1), box2(x0 - 32, z0, x0, -5176)
	local ramp, fore = box2(x0 - 32, -5176, x0 - 6, -5040), box2(x0 - 34, -5040, x0 - 4, -5020)
	if free(body, 2, "podium") and free(landing, 1, "podium landing") and free(ramp, 1, "podium ramp") then
		local m = model("Podium", "ResortRow", { ride = true, doors = true })
		place(body, "podium")
		place(landing, "podium landing")
		place(ramp, "podium ramp")
		for _, piece in minusAll({ fore }, exact) do slab(piece, ROADTOP, 1.2, "road", "ResortRow") end
		place(fore, "podium forecourt")
		local look = DISTRICT.ResortRow
		-- (the walls stand to the decks' undersides, H - 0.9)
		box(CF((x0 + x1) / 2, (GROUND + H - 0.9) / 2, (z0 + z1) / 2), V3(x1 - x0, H - 0.9 - GROUND, z1 - z0), "dark", "ResortRow", { model = m, name = "PodiumWall", color = look.walls[1] })
		box(CF((x0 + x1) / 2, H - 0.3, (z0 + z1) / 2), V3(x1 - x0 + 1, 1.2, z1 - z0 + 1), "deck", "ResortRow", { model = m, name = "Deck" })
		box(CF(x0 - 16, (GROUND + H - 0.9) / 2, (z0 - 5176) / 2), V3(31, H - 0.9 - GROUND, -5176 - z0), "dark", "ResortRow", { model = m, name = "LandingWall", color = look.walls[1] })
		box(CF(x0 - 16.25, H - 0.3, (z0 - 5176) / 2), V3(31.5, 1.2, -5176 - z0 + 1), "deck", "ResortRow", { model = m, name = "Landing" })
		local ra, rb = V3(x0 - 19, ROADTOP, -5040), V3(x0 - 19, H + 0.3, -5175.5)
		box(CFrame.lookAt((ra + rb) / 2, rb) * CF(0, -0.6, 0), V3(26, 1.2, (rb - ra).Magnitude), "deck", "ResortRow", { model = m, name = "Ramp" })
		-- (its kerbs 0.4 off the ramp's edges, from the forecourt to the landing's edge)
		for _, xx in { x0 - 32.6, x0 - 5.4 } do
			local wa, wb = V3(xx, ROADTOP + 1.4, -5040), V3(xx, H + 1.7, -5175.5)
			box(CFrame.lookAt((wa + wb) / 2, wb), V3(1.2, 2.8, (wb - wa).Magnitude), "stone", "ResortRow", { model = m, name = "RampWall" })
		end
		local edges = { { x0 - 32, z0, x1, z0 }, { x1, z0, x1, z1 }, { x0, z1, x1, z1 }, { x0 - 32, z0, x0 - 32, -5176 }, { x0 - 6, -5176.1, x0, -5176.1 }, { x0, -5176, x0, z1 } }
		for _, e in edges do
			local a, b = V3(e[1], H + 1.2, e[2]), V3(e[3], H + 1.2, e[4])
			-- (along x it reaches over the corners, along z it stops short of them: no two tops in one plane)
			box(CFrame.lookAt((a + b) / 2, b), V3(1.2, 1.8, (b - a).Magnitude + (if math.abs(b.X - a.X) > 0.01 then 1.2 else -1.2)), "stone", "ResortRow", { model = m, name = "Parapet" })
		end
		neonBar(V3(x0, H - 3, z1 + 0.6), V3(x1, H - 3, z1 + 0.6), 0.7, look.neon[1], "ResortRow", m)
		neonBar(V3(x1 + 0.6, H - 3, z0), V3(x1 + 0.6, H - 3, z1), 0.7, look.neon[2], "ResortRow", m)
		box(CF(-20, H + 0.45, -5110), V3(70, 0.3, 36), "water", "ResortRow", { model = m, name = "Pool", deco = true })
		for k = 0, 4 do umbrella(V3(-50 + k * 15, 0, -5084), H + 0.3, look.neon[(k % #look.neon) + 1]) end
		building("ResortRow", V3(60, 0, -5205), V3(0, 0, 1), 74, 70, "tall", 240, H + 0.3)
		building("ResortRow", V3(140, 0, -5160), V3(-1, 0, 0), 90, 50, "tall", 200, H + 0.3)
	end
	for _, p in { V3(-150, 0, -5050), V3(-60, 0, -4975), V3(-150, 0, -4960) } do palm(p, GROUND, 1.0) end
end
-- THE FOUNTAIN COURT (the second block east of the Strip): a plaza from the Strip's east sidewalk to a basin (260 x 144)
-- with two bridges and jets; palms, benches
do
	local bx0, bx1, bz0, bz1 = 640, 900, -5232, -5088
	local basin = box2(bx0 - 2, bz0 - 2, bx1 + 2, bz1 + 2)
	local plazaP = box2(440, bz0 - 14, bx0 - 2, bz1 + 14)
	if free(basin, 2, "basin") and free(plazaP, 0, "fountain plaza") then
		local m = model("FountainCourt", "ResortRow", { ride = false })
		place(basin, "fountain basin")
		place(plazaP, "fountain plaza")
		slab(plazaP, WALKTOP, WALKTOP - GROUND + 1, "plaza", "ResortRow")
		box(CF((bx0 + bx1) / 2, -2.2, (bz0 + bz1) / 2), V3(bx1 - bx0, 1.2, bz1 - bz0), "stone", "ResortRow", { model = m, name = "Floor", color = RGB(70, 120, 140) })
		for _, e in { { bx0 - 2, bz0 - 2, bx1 + 2, bz0 }, { bx0 - 2, bz1, bx1 + 2, bz1 + 2 }, { bx0 - 2, bz0, bx0, bz1 }, { bx1, bz0, bx1 + 2, bz1 } } do
			box(CF((e[1] + e[3]) / 2, -0.1, (e[2] + e[4]) / 2), V3(e[3] - e[1], 3.0, e[4] - e[2]), "stone", "ResortRow", { model = m, name = "Coping" })
		end
		box(CF((bx0 + bx1) / 2, 0.25, (bz0 + bz1) / 2), V3(bx1 - bx0, 0.3, bz1 - bz0), "water", "ResortRow", { model = m, name = "Water", deco = true, transparency = 0.15 })
		for _, bx in { 720, 830 } do
			box(CF(bx, 1.0, (bz0 + bz1) / 2), V3(22, 0.8, bz1 - bz0), "stone", "ResortRow", { model = m, name = "Bridge" })
			for _, side in { -1, 1 } do box(CF(bx + side * 10.6, 2.2, (bz0 + bz1) / 2), V3(0.8, 1.6, bz1 - bz0), "gold", "ResortRow", { model = m, name = "Rail" }) end
		end
		local k = 0
		for _, jz in { -5196, -5124 } do
			for jx = 660, 880, 44 do
				if math.abs(jx - 720) > 16 and math.abs(jx - 830) > 16 then
					k += 1
					local hgt = 18 + (k % 3) * 10
					box(CF(jx, 0.4 + hgt / 2, jz), V3(1.4, hgt, 1.4), "white", "ResortRow", { model = m, neon = true, color = RGB(220, 240, 255), deco = true, name = "Jet", transparency = 0.35 })
				end
			end
		end
		-- THE CHIP STACK, Resort Row's landmark, seen from the Strip down the plaza: a gold column on a stone plinth in the
		-- basin's middle between the bridges, a casino chip at its top; solid (the jets round it are neon light only)
		local cx, cz = (bx0 + bx1) / 2, (bz0 + bz1) / 2
		local up = CFrame.Angles(0, 0, math.pi / 2)
		box(CF(cx, (-1.6 + 2) / 2, cz) * up, V3(3.6, 24, 24), "stone", "ResortRow", { model = m, cyl = true, name = "Plinth" })
		box(CF(cx, (2 + 46) / 2, cz) * up, V3(44, 6, 6), "gold", "ResortRow", { model = m, cyl = true, name = "Column" })
		box(CF(cx, 47, cz) * up, V3(2, 16, 16), "gold", "ResortRow", { model = m, cyl = true, name = "Chip", color = RGB(196, 40, 60) })
		box(CF(cx, 47, cz) * up, V3(2.2, 16.6, 16.6), "white", "ResortRow", { model = m, cyl = true, neon = true, deco = true, color = soft(RGB(255, 210, 90)), name = "ChipRim", transparency = 0.5 })
		-- (no light: its jets are neon by material; it stands in the city's densest circle of lights)
		for _, p in { V3(470, 0, bz0 - 6), V3(560, 0, bz0 - 6), V3(470, 0, bz1 + 6), V3(560, 0, bz1 + 6) } do palm(p, WALKTOP, 1.1, false) end
		bench(V3(520, 0, (bz0 + bz1) / 2 - 20), V3(1, 0, 0), WALKTOP)
		bench(V3(520, 0, (bz0 + bz1) / 2 + 20), V3(1, 0, 0), WALKTOP)
	end
	-- THE U-HOTEL: three catalogue buildings round JCourtE2's pad (it ends at (1060, -5020)), open toward AvEast (the
	-- tower takes Prefab H or K; each wing five or six of the Pack at 0.45 .. 0.75)
	building("ResortRow", V3(1056, 0, -5112), V3(0, 0, 1), 150, 56, "tall", 210)
	building("ResortRow", V3(958, 0, -4985), V3(1, 0, 0), 116, 70, "mid", 150)
	building("ResortRow", V3(1056, 0, -4912), V3(0, 0, -1), 120, 70, "mid", 120)
end
-- SKYWAY PARK (the third block west of the Strip, under the Skyway): lawns in strips round the piers and off the deck's
-- line, palms clear of it, benches
do
	local obstacles = table.clone(roadOnly)
	for _, p in pierPolys(3) do table.insert(obstacles, p) end
	for _, k in keepPolys do table.insert(obstacles, k) end
	for _, q in oldPolys do table.insert(obstacles, q) end
	-- (lawn tiles 30 x 34, a path 8 wide between; a tile that meets the deck's line, a pier or a kept lot is left out)
	for x = -90, 150, 38 do
		for z = -5910, -5736, 42 do
			local tile = box2(x, z, x + 30, z + 34)
			if not hits(tile, obstacles) and not hits(tile, taken) then
				slab(tile, GROUND + 0.7, 1.2, "lawn", "SkywayPark")
				place(tile, "Skyway Park lawn")
			end
		end
	end
	-- (each 20+ from the Skyway's deck edge: a palm's crown stands over the deck's level)
	for _, p in { V3(-70, 0, -5720), V3(44, 0, -5716), V3(150, 0, -5730), V3(-60, 0, -5860), V3(185, 0, -5900) } do palm(p, GROUND, 1.0) end
	-- (on the path between the last two rows of lawns, z -5,750 .. -5,742)
	bench(V3(10, 0, -5746), V3(0, 0, 1), GROUND)
	bench(V3(90, 0, -5746), V3(0, 0, 1), GROUND)
end

----------------------------------------------------------------------------------------
-- DESERT EDGE
----------------------------------------------------------------------------------------
-- a motel wing: a body two storeys high, glass along its court side at each storey, a walkway, a roof with a lip, neon
-- along the roof's court side
local function wing(mdl: string, c: Vector3, f: Vector3, w: number, d: number, h: number, wall: Color3, neon: Color3, group: string)
	local u = perp(f)
	local cf = CFrame.lookAt(V3(c.X, 0, c.Z), V3(c.X, 0, c.Z) + f)
	box(cf * CF(0, (GROUND + h) / 2, 0), V3(w, h - GROUND, d), "white", group, { model = mdl, name = "Wall", color = wall })
	box(cf * CF(0, h + 0.5, 0), V3(w + 2, 1, d + 2), "white", group, { model = mdl, name = "Roof", color = RGB(246, 244, 236) })
	-- (the walkway stops 6 short of each end: the next wing's walkway runs past the corner)
	box(cf * CF(0, 9.4, -(d / 2 + 2)), V3(w - 12, 0.8, 4), "white", group, { model = mdl, name = "Walkway", color = RGB(246, 244, 236) })
	box(cf * CF(0, 4.5, -(d / 2 + 0.1)), V3(w - 6, 6, 0.2), "glass", group, { model = mdl, name = "Glass", deco = true })
	box(cf * CF(0, 13.5, -(d / 2 + 0.1)), V3(w - 6, 6, 0.2), "glass", group, { model = mdl, name = "Glass", deco = true })
	local a, b = c + u * (w / 2) + f * (d / 2 + 1.2), c - u * (w / 2) + f * (d / 2 + 1.2)
	neonBar(V3(a.X, h - 0.6, a.Z), V3(b.X, h - 0.6, b.Z), 0.6, neon, group, mdl)
end
-- THE DESERT STAR MOTEL (the third block east, round JCourtE4's pad (916, -6408)) and THE ARROW
do
	local look = DISTRICT.DesertEdge
	local fps = { rectPoly(V3(900, 0, -6488), V3(1, 0, 0), 152, 36), rectPoly(V3(812, 0, -6403), V3(0, 0, 1), 138, 36), rectPoly(V3(900, 0, -6316), V3(1, 0, 0), 152, 36) }
	local ok = true
	for _, p in fps do ok = ok and free(p, 1, "motel wing") end
	if ok then
		local m = model("DesertStarMotel", "DesertEdge", { ride = true })
		for _, p in fps do place(p, "Desert Star Motel") end
		wing(m, V3(900, 0, -6488), V3(0, 0, 1), 150, 30, 19, look.walls[1], look.neon[1], "DesertEdge")
		wing(m, V3(812, 0, -6403), V3(1, 0, 0), 136, 30, 19, look.walls[2], look.neon[2], "DesertEdge")
		wing(m, V3(900, 0, -6316), V3(0, 0, -1), 150, 30, 19, look.walls[3], look.neon[3], "DesertEdge")
		for _, piece in minusAll({ box2(832, -6468, 975, -6336) }, exact) do
			if area(piece) > 4 then
				slab(piece, ROADTOP, 1.2, "road", "DesertEdge")
				place(piece, "motel court")
			end
		end
		local ma = model("TheArrow", "Landmarks", { ride = true })
		local pa = V3(985, 0, -6522)
		box(CF(pa.X, (GROUND + 72) / 2, pa.Z), V3(3, 72 - GROUND, 3), "metal", "Landmarks", { model = ma, name = "Mast" })
		-- (the board 2.9 off the mast's middle: clear of its corners, 2.12 out; the arrowhead a little thinner than the
		-- board it is set into, so no two faces share a plane)
		local ac = CFrame.lookAt(V3(pa.X, 60, pa.Z), V3(pa.X, 60, pa.Z) + V3(0.8, 0, 0.6)) * CFrame.Angles(0, 0, math.rad(-20))
		box(ac * CF(0, 0, -2.9), V3(40, 10, 1.4), "white", "Landmarks", { model = ma, name = "Board", color = RGB(40, 120, 130) })
		add({ k = "text", model = ma, part = "Board", face = "Front", lines = { "MOTEL" }, color = RGB(255, 240, 200) })
		box(ac * CF(22.5, 0, -2.9) * CFrame.Angles(0, 0, math.rad(45)), V3(9, 9, 1.2), "white", "Landmarks", { model = ma, name = "Tip", color = RGB(40, 120, 130) })
		for _, y in { 5.3, -5.3 } do
			box(ac * CF(0, y, -2.9), V3(41, 0.5, 1.8), "white", "Landmarks", { model = ma, neon = true, color = soft(look.neon[2]), deco = true, name = "Neon" })
		end
		box(CF(pa.X, 73.5, pa.Z), V3(7, 7, 1), "white", "Landmarks", { model = ma, neon = true, color = soft(RGB(255, 200, 80)), deco = true, name = "Star" })
		light(ma, "Board", 50, 1.3, RGB(120, 240, 230))
		place(rectPoly(pa, V3(1, 0, 0), 8, 8), "the Arrow")
	end
end
-- THE PARKING DECK (the third block east, west part): 172 x 216, level 1 at 12 and the roof at 24 over its east 120; up
-- its west lane two ramps one after the other (12 %), a platform at each end; columns round its edge, parapets; its way
-- in by a lane from the cross street z -6,760 (its south sidewalk is cut there: the layout's cut)
do
	local x0, x1, z0, z1 = 612, 784, -6552, -6336
	local fp = box2(x0, z0, x1, z1)
	local lane = box2(625, -6742, 651, z0 + 2) -- (from the cross street's deck edge, z -6,742, over its cut sidewalk, to the ramp's foot)
	if free(fp, 2, "parking deck") then
		local m = model("ParkingDeck", "DesertEdge", { ride = true, doors = true })
		place(fp, "parking deck")
		slab(lane, ROADTOP, 1.2, "road", "DesertEdge")
		place(lane, "parking deck's lane")
		box(CF((x0 + 52 + x1) / 2, 11.4, (z0 + z1) / 2), V3(x1 - x0 - 52, 1.2, z1 - z0), "deck", "DesertEdge", { model = m, name = "Level1" })
		box(CF((x0 + 52 + x1) / 2, 23.4, (z0 + z1) / 2), V3(x1 - x0 - 52, 1.2, z1 - z0), "deck", "DesertEdge", { model = m, name = "Roof" })
		local r1a, r1b = V3(x0 + 26, ROADTOP, z0 + 2), V3(x0 + 26, 12, z0 + 98)
		box(CFrame.lookAt((r1a + r1b) / 2, r1b) * CF(0, -0.6, 0), V3(26, 1.2, (r1b - r1a).Magnitude), "deck", "DesertEdge", { model = m, name = "Ramp1" })
		box(CF(x0 + 26, 11.4, z0 + 107), V3(52, 1.2, 18), "deck", "DesertEdge", { model = m, name = "Turn1" })
		local r2a, r2b = V3(x0 + 26, 12, z0 + 116), V3(x0 + 26, 24, z0 + 206)
		box(CFrame.lookAt((r2a + r2b) / 2, r2b) * CF(0, -0.6, 0), V3(26, 1.2, (r2b - r2a).Magnitude), "deck", "DesertEdge", { model = m, name = "Ramp2" })
		box(CF(x0 + 26, 23.4, z1 - 5), V3(52, 1.2, 10), "deck", "DesertEdge", { model = m, name = "Turn2" })
		-- (the columns inside the parapets, in two lengths: the ground to level 1's underside, level 1 to the roof's)
		for _, x in { x0 + 54, x0 + 97, x0 + 140, x1 - 3 } do
			for _, z in { z0 + 3, z1 - 3 } do
				box(CF(x, (GROUND + 10.8) / 2, z), V3(2.4, 10.8 - GROUND, 2.4), "stone", "DesertEdge", { model = m, name = "Column" })
				box(CF(x, (12 + 22.8) / 2, z), V3(2.4, 22.8 - 12, 2.4), "stone", "DesertEdge", { model = m, name = "Column" })
			end
		end
		-- (the east parapet between the two others: no corner where two meet in one plane)
		for _, y in { 12, 24 } do
			for _, e in { { x0 + 52, z0 + 0.6, x1, z0 + 0.6 }, { x0 + 52, z1 - 0.6, x1, z1 - 0.6 }, { x1 - 0.6, z0 + 1.2, x1 - 0.6, z1 - 1.2 } } do
				local a, b = V3(e[1], y + 1.1, e[2]), V3(e[3], y + 1.1, e[4])
				box(CFrame.lookAt((a + b) / 2, b), V3(1.2, 2.2, (b - a).Magnitude), "stone", "DesertEdge", { model = m, name = "Parapet" })
			end
		end
		box(CF(x1 - 30, 29.2, z1 - 0.6), V3(26, 6, 1.2), "white", "DesertEdge", { model = m, name = "Sign", color = RGB(30, 90, 170) })
		add({ k = "text", model = m, part = "Sign", face = "Back", lines = { "PARK" }, color = RGB(255, 255, 255) })
	end
end
-- THE DESERT INN (the north-east block): three wings round JSkyFoot's pad (1060, -7270), open toward the Skyway's foot,
-- its court paved
do
	local look = DISTRICT.DesertEdge
	local fps = { rectPoly(V3(1060, 0, -7348), V3(1, 0, 0), 152, 32), rectPoly(V3(976, 0, -7262), V3(0, 0, 1), 112, 32), rectPoly(V3(1144, 0, -7262), V3(0, 0, 1), 112, 32) }
	local ok = true
	for _, p in fps do ok = ok and free(p, 1, "inn wing") end
	if ok then
		local m = model("DesertInn", "DesertEdge", { ride = true })
		for _, p in fps do place(p, "Desert Inn") end
		wing(m, V3(1060, 0, -7348), V3(0, 0, 1), 150, 26, 19, look.walls[4], look.neon[3], "DesertEdge")
		wing(m, V3(976, 0, -7262), V3(1, 0, 0), 110, 26, 19, look.walls[5], look.neon[1], "DesertEdge")
		wing(m, V3(1144, 0, -7262), V3(-1, 0, 0), 110, 26, 19, look.walls[6], look.neon[2], "DesertEdge")
		for _, piece in minusAll({ box2(996, -7328, 1124, -7206) }, exact) do
			if area(piece) > 4 then
				slab(piece, ROADTOP, 1.2, "road", "DesertEdge")
				place(piece, "inn court")
			end
		end
	end
end
-- THE CAR PARK UNDER THE SKYWAY (the third block east): paved round the Skyway's piers, its way in by a lane from the
-- wide street (its north sidewalk is cut there: the layout's cut); bays painted in Studio
do
	local obstacles = table.clone(roadOnly)
	for _, p in pierPolys(2) do table.insert(obstacles, p) end
	for _, k in keepPolys do table.insert(obstacles, k) end
	for _, q in oldPolys do table.insert(obstacles, q) end
	-- (paved in tiles 48 x 40 butted together; a tile that meets the deck's line, a pier or a kept lot is left out)
	local pieces = {}
	for x = 616, 952, 48 do
		for z = -5912, -5732, 40 do
			local tile = box2(x, z, x + 48, z + 40)
			if not hits(tile, obstacles) and not hits(tile, taken) then
				slab(tile, ROADTOP, 1.2, "road", "CarPark")
				place(tile, "Skyway car park")
				table.insert(pieces, tile)
			end
		end
	end
	local lane = box2(700, -5712, 726, -5506) -- (to the wide street's deck edge, z -5,506, over its cut sidewalk)
	slab(lane, ROADTOP, 1.2, "road", "CarPark")
	place(lane, "car park's lane")
	plan.carPark = pieces
end

----------------------------------------------------------------------------------------
-- SOUTH GATE
----------------------------------------------------------------------------------------
-- THE CONVENTION HALL (the first block east of the Strip): 420 x 270 x 44, a roof with a lip and a skylight, a glass
-- front and a canopy to the Strip, neon, its name; its forecourt from the Strip's east sidewalk; one light
do
	local look = DISTRICT.SouthGate
	local x0, x1, z0, z1 = 640, 1060, -4676, -4406
	local hall, fore = box2(x0, z0, x1, z1), box2(440, z0 + 40, x0 - 2, z1 - 40)
	if free(hall, 2, "convention hall") and free(fore, 0, "convention forecourt") then
		local m = model("ConventionHall", "SouthGate", { ride = true })
		place(hall, "convention hall")
		place(fore, "convention forecourt")
		box(CF((x0 + x1) / 2, (GROUND + 44) / 2, (z0 + z1) / 2), V3(x1 - x0, 44 - GROUND, z1 - z0), "white", "SouthGate", { model = m, name = "HallWall", color = look.walls[1] })
		box(CF((x0 + x1) / 2, 45.2, (z0 + z1) / 2), V3(x1 - x0 + 6, 2.4, z1 - z0 + 6), "white", "SouthGate", { model = m, name = "Roof", color = look.walls[3] })
		box(CF((x0 + x1) / 2 + 40, 48.4, (z0 + z1) / 2), V3(220, 4, 60), "glass", "SouthGate", { model = m, name = "Skylight" })
		box(CF(x0 - 0.15, 20, (z0 + z1) / 2), V3(0.3, 36, 200), "glass", "SouthGate", { model = m, name = "Front", deco = true })
		box(CF(x0 - 14, 26, (z0 + z1) / 2), V3(28, 1.6, 120), "white", "SouthGate", { model = m, name = "Canopy", color = look.walls[2] })
		for _, z in { (z0 + z1) / 2 - 56, (z0 + z1) / 2 + 56 } do
			box(CF(x0 - 26, (WALKTOP + 25.2) / 2, z), V3(2, 25.2 - WALKTOP, 2), "metal", "SouthGate", { model = m, name = "Post" })
		end
		neonBar(V3(x0 - 0.8, 40, z0), V3(x0 - 0.8, 40, z1), 0.8, look.neon[2], "SouthGate", m)
		neonBar(V3(x0, 40, z1 + 0.8), V3(x1, 40, z1 + 0.8), 0.8, look.neon[1], "SouthGate", m)
		box(CF(x0 - 0.9, 33, (z0 + z1) / 2), V3(0.4, 10, 120), "white", "SouthGate", { model = m, name = "NameBoard", color = RGB(24, 30, 40) })
		add({ k = "text", model = m, part = "NameBoard", face = "Left", lines = { "CONVENTION HALL" }, color = RGB(200, 235, 255) })
		-- (no light: neon by material; the hall stands in the city's densest circle of lights)
		slab(fore, WALKTOP, WALKTOP - GROUND + 1, "plaza", "SouthGate")
		for _, p in { V3(480, 0, z0 + 52), V3(600, 0, z0 + 52), V3(480, 0, z1 - 52), V3(600, 0, z1 - 52) } do palm(p, WALKTOP, 1.1, false) end
		for k = 0, 5 do crate(V3(450 + k * 34, 0, (z0 + z1) / 2 - 30), WALKTOP, 2.4, 0, "Fence") end
	end
	-- THE SERVICE ALLEY (24 wide) through the block east of the hall, over both cross streets' sidewalks (cut: the layout)
	local alley = box2(1150, -4822, 1174, -4218)
	slab(alley, ROADTOP, 1.2, "road", "SouthGate")
	place(alley, "service alley")
	for z = -4760, -4300, 115 do crate(V3(1182, 0, z), GROUND, 3, 0.3) end
end
-- PALM PARK (the first block west of the Strip): lawns framed by the fill round it, palms in rows, a pavilion, benches,
-- paths
do
	local park = box2(-88, -4600, 178, -4440)
	if free(park, 0, "Palm Park") then
		place(park, "Palm Park")
		for _, q in { { -88, -4600, 38, -4526 }, { 52, -4600, 178, -4526 }, { -88, -4514, 38, -4440 }, { 52, -4514, 178, -4440 } } do
			slab(box2(q[1], q[2], q[3], q[4]), GROUND + 0.7, 1.2, "lawn", "SouthGate")
		end
		slab(box2(38, -4600, 52, -4440), GROUND + 0.5, 1.0, "plaza", "SouthGate")
		slab(box2(-88, -4526, 38, -4514), GROUND + 0.5, 1.0, "plaza", "SouthGate")
		slab(box2(52, -4526, 178, -4514), GROUND + 0.5, 1.0, "plaza", "SouthGate")
		for _, x in { -70, -30, 10, 80, 120, 160 } do
			for _, z in { -4585, -4455 } do palm(V3(x, 0, z), GROUND + 0.7, 1.0, false) end
		end
		-- (the pavilion's four columns stand on the lawns' corners at the paths' crossing, from the lawns' top; the benches
		-- on the cross path)
		local m = model("Pavilion", "SouthGate", { ride = false })
		for _, d in { V3(1, 0, 1), V3(-1, 0, 1), V3(1, 0, -1), V3(-1, 0, -1) } do
			box(CF(45 + d.X * 9, (GROUND + 0.7 + 14) / 2, -4520 + d.Z * 9), V3(1.4, 14 - GROUND - 0.7, 1.4), "white", "SouthGate", { model = m, name = "Column" })
		end
		box(CF(45, 14.6, -4520), V3(24, 1.2, 24), "white", "SouthGate", { model = m, name = "Roof", color = RGB(214, 206, 190) })
		bench(V3(10, 0, -4520), V3(0, 0, -1), GROUND + 0.5)
		bench(V3(80, 0, -4520), V3(0, 0, 1), GROUND + 0.5)
	end
end
-- the court streets' turning pads: a palm beside each
for _, p in Z.pads do palm(p.at + V3(p.r + 8, 0, 0), GROUND, 0.9) end

----------------------------------------------------------------------------------------
-- THE PLAN'S NUMBERS
----------------------------------------------------------------------------------------
local function isRect(q: { Vector3 }): boolean
	return #q == 4 and math.abs((q[2] - q[1]):Dot(q[3] - q[2])) < 1e-3 * (q[2] - q[1]).Magnitude * (q[3] - q[2]).Magnitude
end
-- (a catalogue building counted at 130 parts: the mean over the lots of the prototypes each lot fits, in the real
-- catalogue as tools/z2_check.py reads it from the place file; 15 .. 460 by the prototype taken, + its neon bands)
local PARTS = { box = 1, cyl = 1, crate = 1, fence = 1, palm = 2, umbrella = 2, bench = 4, bldg = 130 }
function plan.partsOf(it: any): number
	if it.k == "slab" then return if isRect(it.poly) then 1 else 2 * (#it.poly - 2) end
	return PARTS[it.k] or 0
end
function plan.count(): (number, number, any)
	local parts, lights, byGroup = 0, 0, {}
	for _, it in plan.items do
		local n = plan.partsOf(it)
		if it.k == "light" then lights += 1 end
		parts += n
		local g = it.group or it.k
		byGroup[g] = (byGroup[g] or 0) + n
	end
	return parts, lights, byGroup
end
if mode == "plan" then
	return plan
end

----------------------------------------------------------------------------------------
-- STUDIO
----------------------------------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local map = C.map
local function polyHasPoint(poly: { Vector3 }, x: number, z: number): boolean
	for i, a in poly do
		local b = poly[i % #poly + 1]
		if (b.X - a.X) * (z - a.Z) - (b.Z - a.Z) * (x - a.X) < -1e-6 then return false end
	end
	return true
end
local function rectOfC2(s: string): { Vector3 }?
	local t = string.split(s, ",")
	local cx, cz, ux, uz, hw, hd = tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]), tonumber(t[5]), tonumber(t[6])
	if not (cx and cz and ux and uz and hw and hd) then return nil end
	return rectPoly(V3(cx, 0, cz), V3(ux, 0, uz), hw * 2, hd * 2)
end
local claimPolys = {}
for _, c in plan.claims do table.insert(claimPolys, c.poly) end
local function pointOnClaim(p: Vector3, r: number): boolean
	return hits(rectPoly(flat(p), V3(1, 0, 0), 2 * r, 2 * r), claimPolys)
end
-- (40_roads.lua culls every StreetLamp / HighwayLamp with a part in a box 10 wider than a raised deck and 38 tall under
-- it: prep moves them first, so nothing is destroyed; its band for lamps reaches 25 off the Skyway's line, for trees 22)
local skyBand, lampBand = {}, {}
for _, r in roadPolys do
	if r.raised then
		table.insert(skyBand, grow(r.poly, 6))
		table.insert(lampBand, grow(r.poly, 9))
	end
end
local function underSkyway(p: Vector3, band: { { Vector3 } }?): boolean
	for _, q in band or skyBand do
		if polyHasPoint(q, p.X, p.Z) then return true end
	end
	return false
end
local function findMoves(): { any }
	local out, seen = {}, {}
	local function take(inst: Instance, why: string)
		if not seen[inst] then
			seen[inst] = true
			table.insert(out, { inst = inst, why = why })
		end
	end
	local mb = map:FindFirstChild("MXBuildings")
	local fill = mb and mb:FindFirstChild("FillJ")
	for _, m in (if fill then fill:GetChildren() else {}) do
		local r = m:IsA("Model") and m:GetAttribute("C2Rect")
		local poly = if typeof(r) == "string" then rectOfC2(r) else nil
		if poly and hits(poly, claimPolys) then take(m, "fill building") end
	end
	local land = map:FindFirstChild("MXLand")
	for _, fname in { "PalmsJ", "Roadsidemain" } do
		local f = land and land:FindFirstChild(fname)
		for _, m in (if f then f:GetChildren() else {}) do
			if m:IsA("Model") then
				local p = m:GetPivot().Position
				if pointOnClaim(p, 4) or underSkyway(p) then take(m, if fname == "PalmsJ" then "kerb palm" else "roadside tree") end
			end
		end
	end
	local roads = map.Roads:FindFirstChild(C.rootName)
	for _, ch in (if roads then roads:GetChildren() else {}) do
		if Z.chains[ch.Name] then continue end
		for _, m in ch:GetChildren() do
			if m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp") then
				local pole = m:FindFirstChild("Pole")
				local p = if pole and pole:IsA("BasePart") then pole.Position else m:GetPivot().Position
				if underSkyway(p, lampBand) or pointOnClaim(p, 2) then take(m, "street lamp") end
			end
		end
	end
	return out
end
-- THE NORTH SPUR'S EAST BARRIER AT MXNS_32 (the Skyway's mouth): its pieces within the link's half width + 10 of the
-- link's line go, as 40_roads.lua leaves a junction's mouth (the slip roads' nose then closes the mouth); a piece's
-- stretch outside is laid again as a copy (attribute MXZ2)
local MOUTH_HALF = 16 + 10
local spurZ = Z.chains.JSkyLink.pts[1].Z
local spurX = Z.chains.JSkyLink.pts[1].X
local function barrierCuts(): { BasePart }
	local roads = map.Roads:FindFirstChild(C.rootName)
	local spur = roads and roads:FindFirstChild("NorthSpur")
	local out = {}
	for _, p in (if spur then spur:GetChildren() else {}) do
		if p:IsA("BasePart") and p.Name == "Barrier" and math.abs(p.Position.X - (spurX + 34)) < 3 then
			local look = p.CFrame.LookVector
			local za, zb = p.Position.Z - look.Z * p.Size.Z / 2, p.Position.Z + look.Z * p.Size.Z / 2
			if math.max(za, zb) > spurZ - MOUTH_HALF and math.min(za, zb) < spurZ + MOUTH_HALF then table.insert(out, p) end
		end
	end
	return out
end
-- PLACING ONE ITEM
local GREENS = { RGB(58, 132, 62), RGB(72, 150, 70), RGB(48, 118, 66), RGB(86, 158, 78) }
local function propsOf(it: any): { [string]: any }
	local props = table.clone(LOOK[it.look] or LOOK.stone)
	if it.color then props.Color = it.color end
	if it.neon then
		props.Material = MAT.Neon
		props.MaterialVariant = ""
		props.CastShadow = false
	end
	if it.transparency then props.Transparency = it.transparency end
	props.Name = it.name or it.k
	return props
end
local folders = {}
local function folderFor(group: string, buildings: boolean): Instance
	local key = (if buildings then "B/" else "L/") .. group
	if not folders[key] then
		local root = if buildings then L.folder(L.folder(map, "MXBuildings"), NAME) else L.folder(L.folder(map, "MXLand"), NAME)
		folders[key] = L.folder(root, group)
	end
	return folders[key]
end
local models = {}
local function modelFor(key: string): Model
	if models[key] then return models[key] end
	local spec = plan.models[key]
	local m = Instance.new("Model")
	m.Name = spec.name
	m:SetAttribute("MX", true)
	m:SetAttribute("Z2", true)
	if spec.doors then m:SetAttribute("RideDoors", true) end
	if spec.ride then CollectionService:AddTag(m, "RideWall") end
	m.Parent = folderFor(spec.group, spec.ride == true)
	models[key] = m
	return m
end
local catalogue
local function chooseBuilding(it: any, rng: Random): (Model?, number)
	if not catalogue then
		catalogue = {}
		local BL = ServerStorage.MapProps.Buildings
		local function addSet(folder: Instance, names: { string }, s0: number, s1: number, class: string)
			for _, nm in names do
				local p = folder:FindFirstChild(nm)
				if p and p:IsA("Model") then
					local _, size = p:GetBoundingBox()
					table.insert(catalogue, { proto = p, w = p:GetAttribute("Width") or size.X, d = p:GetAttribute("Depth") or size.Z, h = p:GetAttribute("Height") or size.Y,
						s0 = s0, s1 = s1, class = class })
				end
			end
		end
		local PACK9 = { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" }
		addSet(BL.Pack, PACK9, 0.3, 0.48, "small")
		addSet(BL.Prefab, { "A", "B", "C", "E", "F", "G", "M" }, 0.8, 1.0, "small")
		addSet(BL.Pack, PACK9, 0.45, 0.75, "mid")
		addSet(BL.Pack, PACK9, 0.6, 0.95, "tall")
		addSet(BL.Prefab, { "H", "I", "J", "K" }, 0.8, 0.95, "tall")
	end
	local options = {}
	for _, c in catalogue do
		if c.class == it.class then
			local s = math.min(c.s1, it.w / c.w, it.d / c.d, it.hmax / c.h)
			if s >= c.s0 then table.insert(options, { c = c, s = s }) end
		end
	end
	if #options == 0 then return nil, 0 end
	local o = options[rng:NextInteger(1, #options)]
	return o.c.proto, o.s
end
local function dress(m: Model, it: any, rng: Random)
	local look = DISTRICT[it.district] or DISTRICT.ResortRow
	local wall = look.walls[rng:NextInteger(1, #look.walls)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= MAT.Glass and d.Material ~= MAT.Neon then
			local nm = string.lower(d.Name)
			if string.find(nm, "wall", 1, true) then
				local k = rng:NextNumber(-0.03, 0.03)
				d.Color = Color3.new(math.clamp(wall.R + k, 0, 1), math.clamp(wall.G + k, 0, 1), math.clamp(wall.B + k, 0, 1))
			elseif string.find(nm, "trim", 1, true) or string.find(nm, "divider", 1, true) or string.find(nm, "cap", 1, true) then
				d.Color = look.trim
			end
		end
	end
	-- the soft neon band round the roof (57_fill.lua's: four thin strips) and, on Old Town's, a sign blade on the front
	local cf, size = m:GetBoundingBox()
	local top = cf.Position.Y + size.Y / 2
	local u = perp(it.f)
	local base = { Material = MAT.Neon, Color = soft(look.neon[rng:NextInteger(1, #look.neon)]), Transparency = 0.3, Anchored = true, CanCollide = false, CanTouch = false,
		CanQuery = false, CastShadow = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
	local frame = CFrame.fromMatrix(V3(it.c.X, 0, it.c.Z), u, UP)
	local hw, hd = size.X / 2, size.Z / 2
	for _, e in { { 0, hd + 0.3, hw * 2 + 1.2, 0.6 }, { 0, -hd - 0.3, hw * 2 + 1.2, 0.6 }, { hw + 0.3, 0, 0.6, hd * 2 + 1.2 }, { -hw - 0.3, 0, 0.6, hd * 2 + 1.2 } } do
		local band = Instance.new("Part")
		for k, v in base do (band :: any)[k] = v end
		band.Name = "NeonBand"
		band.Size = V3(e[3], 0.8, e[4])
		band.CFrame = frame * CF(e[1], top - 2.5, e[2])
		band.Parent = m
	end
	if it.district == "OldTown" then
		local blade = Instance.new("Part")
		for k, v in base do (blade :: any)[k] = v end
		blade.Name = "NeonSign"
		blade.Color = soft(look.neon[rng:NextInteger(1, #look.neon)])
		local hgt = math.min(size.Y * 0.45, 26)
		blade.Size = V3(0.6, hgt, 5)
		local p = V3(it.c.X, 0, it.c.Z) + it.f * (hd + 2.6) + u * (hw * 0.6)
		blade.CFrame = CFrame.lookAt(V3(p.X, top - 4 - hgt / 2, p.Z), V3(p.X, top - 4 - hgt / 2, p.Z) + it.f)
		blade.Parent = m
	end
end
local function placeItem(it: any, rng: Random): number
	local FALL = ServerStorage.MapProps.Fall
	if it.k == "slab" then
		local parent = if it.model then modelFor(it.model) else folderFor(it.group, false)
		local props = propsOf({ look = it.look, name = if it.look == "walk" then "Sidewalk" else "Paving" })
		props.Parent = parent
		props.CastShadow = false
		if it.look == "walk" then props.Tags = { "PerfNoRoadShadow" } end
		local q = it.poly
		if isRect(q) then
			local u = (q[2] - q[1]).Unit
			local c = (q[1] + q[3]) / 2
			props.Size = V3((q[3] - q[2]).Magnitude, it.depth, (q[2] - q[1]).Magnitude)
			props.CFrame = CFrame.lookAt(V3(c.X, it.top - it.depth / 2, c.Z), V3(c.X, it.top - it.depth / 2, c.Z) + u)
			L.part(props)
			return 1
		end
		local n = 0
		for i = 2, #q - 1 do
			n += #L.triangle(V3(q[1].X, it.top, q[1].Z), V3(q[i].X, it.top, q[i].Z), V3(q[i + 1].X, it.top, q[i + 1].Z), it.depth, props)
		end
		return n
	elseif it.k == "box" or it.k == "cyl" then
		local props = propsOf(it)
		props.Parent = if it.model then modelFor(it.model) else folderFor(it.group, false)
		props.Size = it.size
		props.CFrame = it.cf
		if it.k == "cyl" then props.Shape = Enum.PartType.Cylinder end
		if it.deco then
			L.deco(props)
		else
			if math.min(it.size.X, it.size.Y, it.size.Z) < 3 and math.max(it.size.X, it.size.Y, it.size.Z) < 30 then props.CastShadow = false end
			L.part(props)
		end
		return 1
	elseif it.k == "bldg" then
		local proto, s = chooseBuilding(it, rng)
		if not proto then return 0 end
		local m = L.realBuilding(proto, V3(it.c.X, it.base, it.c.Z), it.f, s, folderFor("Buildings", true), rng, 0.2)
		m.Name = plan.models[it.model].name
		m:SetAttribute("MX", true)
		m:SetAttribute("Z2", true)
		m:SetAttribute("District", it.district)
		local u = perp(it.f)
		m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(it.c.X, it.c.Z, u.X, u.Z, it.w / 2, it.d / 2))
		dress(m, it, rng)
		-- (the catalogue's own lights out of the clone: Prefab I carries 6, K 17; lights only where a street lamp or a
		-- landmark needs one, the contract's rule)
		for _, d in m:GetDescendants() do
			if d:IsA("Light") then d:Destroy() end
		end
		models[it.model] = m
		local n = 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then n += 1 end
		end
		return n
	elseif it.k == "palm" then
		local proto = FALL:FindFirstChild("Palm")
		if not proto then return 0 end
		local sc = it.scale or 1
		local m = L.place(proto, V3(it.p.X, it.p.Y - (L.EMBED.Palm or 0.8) * sc, it.p.Z), rng:NextNumber(0, math.pi * 2), sc, folderFor("Palms", false))
		local col = GREENS[rng:NextInteger(1, #GREENS)]
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				if d.Name == "Foliage" then d.Color = col end
			end
		end
		m:SetAttribute("MX", true)
		return 2
	elseif it.k == "umbrella" then
		local m = L.model(folderFor("Props", false), "BeachUmbrella")
		L.part({ Name = "UmbrellaPole", Size = V3(0.4, 9, 0.4), CFrame = CF(it.p + V3(0, 4.5, 0)), Material = MAT.Metal, Color = L.C.LineWhite, CastShadow = false, Parent = m })
		L.deco({ Name = "Umbrella", Shape = Enum.PartType.Cylinder, Size = V3(0.6, 11, 11), CFrame = CF(it.p + V3(0, 8.6, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Fabric, Color = it.color, Parent = m })
		return 2
	elseif it.k == "bench" then
		local m = L.model(folderFor("Props", false), "Bench")
		local cf = CFrame.lookAt(it.p, it.p + it.face)
		local wood = RGB(110, 80, 56)
		L.part({ Name = "Seat", Size = V3(6, 0.4, 1.8), CFrame = cf * CF(0, 1.6, 0), Material = MAT.Wood, Color = wood, CastShadow = false, Parent = m })
		L.part({ Name = "Back", Size = V3(6, 1.6, 0.3), CFrame = cf * CF(0, 2.6, 0.8), Material = MAT.Wood, Color = wood, CastShadow = false, Parent = m })
		for _, s in { -1, 1 } do
			L.part({ Name = "Legs", Size = V3(0.4, 1.4, 1.6), CFrame = cf * CF(s * 2.6, 0.7, 0.1), Material = MAT.Metal, Color = L.C.DarkMetal, CastShadow = false, Parent = m })
		end
		return 4
	elseif it.k == "crate" then
		local isFence = it.kind == "Fence"
		local p = L.part({ Name = if isFence then "Bollard" else "Crate", Size = if isFence then V3(1.2, 3, 1.2) else V3(it.s, it.s, it.s),
			CFrame = CF(it.p + V3(0, (if isFence then 3 else it.s) / 2, 0)) * CFrame.Angles(0, it.yaw or 0, 0), Material = if isFence then MAT.Metal else MAT.WoodPlanks,
			Color = if isFence then RGB(214, 170, 72) else RGB(150, 108, 74), CanCollide = false, CanQuery = true, CastShadow = false, Parent = folderFor("Props", false),
			Tags = { "Breakable" } })
		p:SetAttribute("Kind", if isFence then "Fence" else "Crate")
		return 1
	elseif it.k == "light" then
		local m = models[it.model] or modelFor(it.model)
		local at = m:FindFirstChild(it.at, true)
		if not at then return 0 end
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows = it.range, it.brightness, it.color, false
		l.Parent = at
		CollectionService:AddTag(l, "NightLight")
		return 0
	elseif it.k == "text" then
		local m = models[it.model] or modelFor(it.model)
		local part = m:FindFirstChild(it.part, true)
		if not part then return 0 end
		local g = Instance.new("SurfaceGui")
		g.Name = "Words"
		g.Face = Enum.NormalId[it.face]
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 20
		g.LightInfluence = 0
		g.MaxDistance = 1500
		for i, line in it.lines do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.GothamBlack
			t.Text = line
			t.TextScaled = true
			t.TextColor3 = it.color
			t.Size = UDim2.fromScale(0.92, 0.86 / #it.lines)
			t.Position = UDim2.fromScale(0.04, 0.07 + (i - 1) * 0.86 / #it.lines)
			t.Parent = g
		end
		g.Parent = part
		return 0
	end
	return 0
end
-- THE CAR PARK'S BAYS: white lines painted on its pieces (lib's paintSeg), 12 apart across the deck's line, 18 long
local function paintBays(): number
	local f = folders["L/CarPark"]
	if not f then return 0 end
	local n = 0
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and p.Size.X > 30 and p.Size.Z > 30 then
			local cf, s = p.CFrame, p.Size
			for x = -s.X / 2 + 8, s.X / 2 - 8, 12 do
				for _, z in { -s.Z / 2 + 14, s.Z / 2 - 14 } do
					local a = cf * V3(x, s.Y / 2, z - 9)
					local b = cf * V3(x, s.Y / 2, z + 9)
					if L.paintSeg(p, Enum.NormalId.Top, a, b, 0.5, L.C.LineWhite) then n += 1 end
				end
			end
		end
	end
	return n
end

-- THE SIGNS 45_signals.lua stood at this block's legs: each standing on a deck or a plate, moved along its own street,
-- away from its junction, until it stands 1.5 off every deck and plate. Only a sign whose street is one of this block's
-- legs is looked at (its facing along the leg's line, its junction the leg's node): the old ones stand as they stood.
local function fixSigns(dry: boolean): (number, number, { string })
	local land = map:FindFirstChild("MXLand")
	local moved, worst, notes = 0, 0, {}
	local plates = {}
	for _, p in Z.plates do table.insert(plates, grow(p.poly, 1.5)) end
	local function blocked(x: number, z: number): boolean
		if W.roadGap(x, z) < 1.5 then return true end
		for _, q in plates do
			if polyHasPoint(q, x, z) then return true end
		end
		return false
	end
	for _, fname in { "StopSignsJ", "SignalsJ" } do
		local f = land and land:FindFirstChild(fname)
		for _, m in (if f then f:GetChildren() else {}) do
			local base = m:GetAttribute("Base")
			if not (m:IsA("Model") and typeof(base) == "Vector3") then continue end
			local look = m:GetPivot().LookVector
			local d = V3(look.X, 0, look.Z).Unit
			local mineLeg = false
			for _, lg in Z.legs do
				if (flat(base) - lg.c).Magnitude < 70 and d:Dot(lg.u) > 0.98 then mineLeg = true end
			end
			if not mineLeg then continue end
			local step = 0
			while blocked(base.X + d.X * step, base.Z + d.Z * step) and step < 80 do step += 0.5 end
			if step > 0 then
				if step >= 80 then
					table.insert(notes, "NO ROOM for " .. m:GetFullName())
				else
					if not dry then
						m:PivotTo(m:GetPivot() + d * step)
						m:SetAttribute("Base", base + d * step)
					end
					moved += 1
					worst = math.max(worst, step)
				end
			end
		end
	end
	return moved, worst, notes
end

if mode == "signs" then
	C.waypoint("Before Z2 signs")
	local n, w, notes = fixSigns(false)
	C.waypoint("Z2 signs")
	return ("%d stop signs / poles moved off a deck or plate (at most %.1f along their street)%s"):format(n, w, if #notes > 0 then "; " .. table.concat(notes, "; ") else "")
end

if mode == "undo" then
	C.waypoint("Before Z2 structure (undo)")
	local gone = 0
	for _, root in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
		local f = root and root:FindFirstChild(NAME)
		if f then
			f:Destroy()
			gone += 1
		end
	end
	local copies = 0
	local roads = map.Roads:FindFirstChild(C.rootName)
	for _, d in (if roads then roads:GetDescendants() else {}) do
		if d:GetAttribute("MXZ2") then
			d:Destroy()
			copies += 1
		end
	end
	local back = 0
	for _, c in C.removed(NAME):GetChildren() do
		C.putBack(c)
		back += 1
	end
	C.waypoint("Z2 structure (undo)")
	return ("undo: %d folders removed, %d barrier copies removed, %d things put back"):format(gone, copies, back)
end

if mode == "dry" or mode == "prep" then
	local moves = findMoves()
	local cuts = barrierCuts()
	local kinds = {}
	for _, m in moves do kinds[m.why] = (kinds[m.why] or 0) + 1 end
	local parts, lights = plan.count()
	local list = {}
	for k, v in kinds do table.insert(list, v .. " " .. k) end
	table.sort(list)
	local head = ("Z2 plan: %d items, about %d parts (catalogue buildings counted at 130), %d lights; to move off the new roads and places: %s; the North Spur's barrier pieces at the Skyway's mouth: %d")
		:format(#plan.items, parts, lights, if #list > 0 then table.concat(list, ", ") else "nothing", #cuts)
	if mode == "dry" then
		local r = {}
		for k, v in rejected do table.insert(r, v .. " " .. k) end
		table.sort(r)
		local sn, sw = fixSigns(true)
		return ("DRY RUN (nothing written)\n%s\nlots not used (they met a road, a pier, a kept lot or a place): %s\nsigns that would move (as 45_signals stands them now): %d (at most %.1f)")
			:format(head, if #r > 0 then table.concat(r, ", ") else "none", sn, sw)
	end
	C.waypoint("Before Z2 prep")
	for _, m in moves do C.takeOut(m.inst, NAME) end
	local laid = 0
	for _, p in cuts do
		local look = p.CFrame.LookVector
		local len = p.Size.Z
		-- the piece's points along its LookVector from its centre: t in [-len/2, len/2]; z = Position.Z + look.Z * t
		local function tAt(z: number): number
			return (z - p.Position.Z) / (if math.abs(look.Z) > 1e-6 then look.Z else 1e-6)
		end
		local ta, tb = tAt(spurZ - MOUTH_HALF), tAt(spurZ + MOUTH_HALF)
		local lo, hi = math.max(math.min(ta, tb), -len / 2), math.min(math.max(ta, tb), len / 2)
		for _, keep in { { -len / 2, lo }, { hi, len / 2 } } do
			if keep[2] - keep[1] >= 3 then
				local copy = p:Clone()
				for _, ch in copy:GetChildren() do ch:Destroy() end
				copy.Size = V3(p.Size.X, p.Size.Y, keep[2] - keep[1])
				copy.CFrame = p.CFrame * CF(0, 0, -(keep[1] + keep[2]) / 2)
				copy:SetAttribute("MXZ2", true)
				copy.Parent = p.Parent
				laid += 1
			end
		end
		C.takeOut(p, NAME)
	end
	C.waypoint("Z2 prep")
	return ("APPLIED (prep): %d moved to ServerStorage.MXRemoved.%s, %d barrier pieces opened (%d copies laid)\n%s"):format(#moves, NAME, #cuts, laid, head)
end

-- "apply" and "check" run in the background (the MCP's waiter gives up after ~30 s): poll _G.MX_Z2 = { done, total,
-- finished, err, report }
local state = { done = 0, total = #plan.items, finished = false, err = nil, report = nil }
_G.MX_Z2 = state
if mode == "apply" then
	task.spawn(function()
		local ok, err = pcall(function()
			C.waypoint("Before Z2 structure")
			for _, root in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
				local f = root and root:FindFirstChild(NAME)
				if f then f:Destroy() end
			end
			-- (anything a place covers that prep did not move: moved now)
			local late = findMoves()
			for _, m in late do C.takeOut(m.inst, NAME) end
			local rng = Random.new(7101)
			local parts, built, missing = 0, 0, 0
			local t0 = os.clock()
			for i, it in plan.items do
				if it.k ~= "light" and it.k ~= "text" then
					local n = placeItem(it, rng)
					parts += n
					if it.k == "bldg" then
						if n > 0 then built += 1 else missing += 1 end
					end
				end
				state.done = i
				if os.clock() - t0 > 0.02 then
					task.wait()
					t0 = os.clock()
				end
			end
			local lights = 0
			for _, it in plan.items do
				if it.k == "light" or it.k == "text" then
					placeItem(it, rng)
					if it.k == "light" then lights += 1 end
				end
			end
			local bays = paintBays()
			local sn, sw, notes = fixSigns(false)
			C.waypoint("Z2 structure")
			state.report = ("APPLIED: %d parts, %d lights; %d catalogue buildings (%d lots no building of the catalogue fits); %d bay lines; %d more moved now; %d signs moved off a deck (at most %.1f)%s")
				:format(parts, lights, built, missing, bays, #late, sn, sw, if #notes > 0 then "; " .. table.concat(notes, "; ") else "")
		end)
		if not ok then state.err = tostring(err) end
		state.finished = true
	end)
	return ("apply started: %d items; poll _G.MX_Z2"):format(#plan.items)
end

-- CHECK (Studio): what stands of this block against the rules (in the background: _G.MX_Z2)
task.spawn(function()
local ok, err = pcall(function()
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local mine = {}
for _, root in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = root and root:FindFirstChild(NAME)
	if f then table.insert(mine, f) end
end
local nParts, nLights = 0, 0
for _, f in mine do
	local p, l = C.count(f)
	nParts += p
	nLights += l
end
say("Z2 stands: %d parts, %d lights in Map.MXBuildings.%s and Map.MXLand.%s", nParts, nLights, NAME, NAME)
-- 1. this block's solid parts against everyone else's (a box query 0.2 inside each: sidewalks and terrain aside)
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude
op.FilterDescendantsInstances = mine
op.RespectCanCollide = true
local bad, seenN = 0, 0
for _, f in mine do
	for _, p in f:GetDescendants() do
		seenN += 1
		if seenN % 200 == 0 then task.wait() end
		if p:IsA("Part") and p.CanCollide and p.Shape == Enum.PartType.Block and math.min(p.Size.X, p.Size.Y, p.Size.Z) > 0.5 then
			for _, q in workspace:GetPartBoundsInBox(p.CFrame, p.Size - V3(0.4, 0.4, 0.4), op) do
				if q.CanCollide and q.Name ~= "Sidewalk" and q.Name ~= "Deck" then
					bad += 1
					if bad <= 12 then say("  OVERLAP %s with %s", p:GetFullName(), q:GetFullName()) end
				end
			end
		end
	end
end
say("this block's parts inside another's (not a sidewalk or a deck): %d", bad)
-- 2. terrain at or over the new streets' top (a ray down every 8 along each new ground chain, at its middle and edges)
local tp = RaycastParams.new()
tp.FilterType = Enum.RaycastFilterType.Include
tp.FilterDescendantsInstances = { workspace.Terrain }
local over, worst = 0, -math.huge
for _, name in Z.order do
	local ch = Z.chains[name]
	if ch.raised then continue end
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		local len = (b - a).Magnitude
		local nn = perp(flat(b - a).Unit)
		for s = 0, len, 8 do
			local p = a:Lerp(b, s / math.max(len, 1e-6))
			for _, off in { -ch.width / 2 + 2, 0, ch.width / 2 - 2 } do
				local q = p + nn * off
				local r = workspace:Raycast(V3(q.X, q.Y + 40, q.Z), V3(0, -80, 0), tp)
				if r then
					local d = r.Position.Y - (q.Y + TOP)
					worst = math.max(worst, d)
					if d > -0.02 then over += 1 end
				end
			end
		end
	end
end
say("terrain at or over the new streets' top: %d points (the highest %.2f against the top)", over, worst)
local sn = fixSigns(true)
say("stop signs / poles at this block's legs still on a deck or plate: %d (\"signs\" moves them)", sn)
local props, tagged = 0, 0
for _, f in mine do
	for _, d in f:GetDescendants() do
		if (d:IsA("Model") and (d.Name == "BeachUmbrella" or d.Name == "Bench" or d.Name == "Palm")) or (d:IsA("BasePart") and (d.Name == "Crate" or d.Name == "Bollard")) then
			props += 1
			if CollectionService:HasTag(d, "Breakable") then tagged += 1 end
		end
	end
end
say("props %d, tagged Breakable %d (build/map/breakables.lua tags the models when it runs)", props, tagged)
local rides, faced = 0, 0
local bf = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME)
for _, d in (if bf then bf:GetDescendants() else {}) do
	if d:IsA("Model") and CollectionService:HasTag(d, "RideWall") then
		rides += 1
		if d:GetAttribute("RideFaces") then faced += 1 end
	end
end
say("ride walls %d, with faces %d (80_ridewalls.lua with Map.MXBuildings.StructJ in its list measures them)", rides, faced)
-- 3. parts and lights of Workspace.Map within 1,024 of every point of a 64 grid over the city and its circuses: binned
-- in cells of 64, each cell counted whole when its middle is within reach
local CELL = 64
local cells = {}
for i, d in map:GetDescendants() do
	if i % 20000 == 0 then task.wait() end
	local p
	if d:IsA("BasePart") then
		p = d.Position
	elseif d:IsA("Light") and d.Parent and d.Parent:IsA("BasePart") then
		p = (d.Parent :: BasePart).Position
	end
	if p and p.X > -1400 and p.X < 2400 and p.Z > -8700 and p.Z < -2900 then
		local key = math.floor(p.X / CELL) .. "," .. math.floor(p.Z / CELL)
		local c = cells[key]
		if not c then
			c = { x = (math.floor(p.X / CELL) + 0.5) * CELL, z = (math.floor(p.Z / CELL) + 0.5) * CELL, parts = 0, lights = 0 }
			cells[key] = c
		end
		if d:IsA("Light") then c.lights += 1 else c.parts += 1 end
	end
end
local list = {}
for _, c in cells do table.insert(list, c) end
local bestP, bestL, atP, atL = 0, 0, V3(), V3()
for gx = -320, 1320, 64 do
	for gz = -7620, -3980, 64 do
		local np, nl = 0, 0
		for _, c in list do
			if (c.x - gx) ^ 2 + (c.z - gz) ^ 2 <= 1024 * 1024 then
				np += c.parts
				nl += c.lights
			end
		end
		if np > bestP then bestP, atP = np, V3(gx, 0, gz) end
		if nl > bestL then bestL, atL = nl, V3(gx, 0, gz) end
	end
	task.wait()
end
say("within 1,024 (Workspace.Map, cells of 64, a 64 grid over the city): the most parts %d at (%.0f, %.0f), the most lights %d at (%.0f, %.0f) (the limits: 12,500 / 165)",
	bestP, atP.X, atP.Z, bestL, atL.X, atL.Z)
state.report = table.concat(out, "\n")
end)
if not ok then state.err = tostring(err) end
state.finished = true
end)
return "check started; poll _G.MX_Z2"
