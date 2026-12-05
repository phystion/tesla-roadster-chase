-- map-expansion/76_scale_fix.lua (contract F4, 2026-11-23: contracts/F4_building_scale.md; the common rules
-- contracts/_COMMON_2026-11-22.md): EVERY BUILDING AT THE GAME'S OWN SCALE. The user, twice, with testers' screenshots:
-- "irregular building size too", then "the houses you added are so small make sure all models and buildings are
-- properly scaled". The fill builders shrank Downtown's catalogue to fit small lots (the City Building Pack down to x0.3:
-- doors 3 studs tall, shorter than a player): toys beside the cars.
-- THE RULE: no catalogue building stands smaller than Downtown stands it: the Pack at x0.62 or more, the Modular Kit's
-- prefabs at x0.9 or more, the towns' house (ServerStorage.MXKit.House) at x1; a door never under 6.2 (a building's door
-- = its shortest part named *door* of 2+ studs; its least scale = the most of its kind's and 6.2 over its door at x1).
-- Larger is fine (up to the prototype's own size: nothing here grows a building past its least scale).
-- Each building under the rule, in this order (contract F4):
--   1 SCALED WHERE IT STANDS: up to its least scale about its foot's middle (its pivot), its foot kept on its ground, when
--     its new footprint meets nothing (but for roads: from 0.3 over its foot up to 30): anything under Map.Roads (a deck, a
--     barrier, a slip lane: at any height up to its roof), a sidewalk, another building (4 clear; a bank or a store is
--     one), a quest person's spot (60 clear, or no closer than it stood), a lot of 57_fill.lua's TAKEN (+ Cloud Nine's
--     store), a stunt piece, a prop, a sign, a tree it may not take; kerb trees and roadside trees in its way go to
--     ServerStorage.MXRemoved.ScaleFix. It may slide up to 12 back from its street and (this file's own choice, the
--     report's list) up to 12 along it: 97 places tried, nearest first.
--   2 REPLACED by right-scale buildings that fit its lot (its old footprint): one to three side by side, fronts on the old
--     front line, 6 apart: CITY-KIT BUILDINGS (78_citykit.lua, contract H1: the Prefab kit's own modules round a footprint
--     on its 7.5 grid, each side 15 .. 60, x0.9 .. 1.1, storeys of 15, the place's look: town (the towns, the stops),
--     coast (Coral Key, Cloud Nine), harbor (Neon Harbor), alpine (Summit City), casino (Jackpot City); Kit.estimate their
--     parts), the kit's small prefabs (M, G, A, B, C, E, F at x0.9 .. 1) in a city where the part budget allows, the towns'
--     house at x1, the suburbs' own house (a clone of a Map.Suburbs.Houses House, its porch light out); fewer, bigger when
--     the budget is short (then one building alone); the lot paved as a YARD flush with the sidewalk (its top 0.03 under
--     it), reaching the sidewalk when the strip before it is clear; on a lot already paved (a stop's apron, the sky city's
--     slab) none.
--   3 TAKEN OUT: the lot paved as a small SQUARE (two benches, planters) or a CAR PARK (painted bays, bollards), a lamp
--     where the light budget allows ("no new lights except a lamp at a paved court").
-- Nothing is deleted: a building replaced or taken out goes to ServerStorage.MXRemoved.ScaleFix (attribute MXParent: where
-- it stood; ScaleFixOf: its id; ScaleFixFolder: its folder), with the trees taken and the things that stood on its roof;
-- a scaled one keeps ScaleFixWas (its scale), ScaleFixPivot, ScaleFixRect (its old C2Rect), ScaleFixHeight and
-- ScaleFixFaces (its old RideFaces: cleared, 80_ridewalls.lua measures it again); its old Foundation waits in
-- MXRemoved.ScaleFix. Everything made carries ScaleFix = true and ScaleFixOf; new buildings stand in the SAME folder as the
-- one they replace (80_ridewalls.lua's lists cover them; RideWall as the one replaced had it), yards and props in
-- Map.MXLand.ScaleFix.<folder>.
-- THE FOLDERS (one region each: set _G.MX_REGION to it): main: FillJ, FillTW, FillTE, FillTN, StructJ (its buildings stand
-- one folder down), Stopsmain (Map.MXLand.Stopsmain, a folder per stop); south: FillC; west: FillNH, StructNH, DistrictNH;
-- east: FillEW, FillEE; sky: FillSK. Left alone: Downtown (the reference), Map.MXBuildings.Rural (right: the contract),
-- every part-built body (StructNH's podium, warehouses, landmarks; StructJ's): only the catalogue and the house are judged.
--   C.run("76_scale_fix.lua", mode, folder)   mode "dry" | "apply" | "undo" | "check"; folder one of the above, nil = every
--   folder of _G.MX_REGION. In the background: poll _G.MX_ScaleFix (done, total, finished, err, report).
--   "dry"   the plan, nothing written: per folder how many are right, scaled (in place / slid), replaced (by what), taken
--           out, and why rule 1 failed; parts and lights before and after; the most within 1,024 before and after
--   "apply" the same plan, then done (yielding every 10 buildings; waypoints "Before F4 ..." / "F4 ..."); again on a
--           folder already fixed: only what is still under the rule
--   "undo"  everything made gone, everything scaled back, everything taken put back (a building whose folder was laid
--           again since, by its own builder, stays away: it is listed)
--   "check" read only: every building's scale by the rule and its door, overlaps by rays down over each footprint and yard
--           (roads, sidewalks, other buildings), feet floating over 0.3 or sunk over 0.6, the counts
--   "lib"   (offline: tools/f4_proof.luau) only the pure part below is returned; nothing of Roblox is touched
-- After "apply" or "undo": 80_ridewalls.lua "apply" (ride faces), build/map/breakables.lua (the new benches, lamps,
-- planters and the trees put back), 75_map.lua "apply" for the region (the maps draw every C2Rect; then the east's again),
-- this file's "check". Never re-run 57_fill / 63_stops / 71_structure_* / 72_district_NH "apply" or "undo" over a fixed
-- folder without this file's "undo" for it first (then "apply" again). Map.MXBuildings.DistrictE (Highstep) is the city
-- kit agent's: not a folder of this file.
local C, mode, arg = ...

----------------------------------------------------------------------------------------------------------------------------
-- THE PURE PART (no Roblox API: plain numbers and tables; tools/f4_proof.luau runs it offline on the place's dump)
----------------------------------------------------------------------------------------------------------------------------
local F = {}
F.LEAST = { Pack = 0.62, Prefab = 0.9, House = 1.0 }
F.DOOR_MIN = 6.2
F.SLIDE, F.SIDE = 12, 12 -- back from the street (the contract), along it (this file's own)
F.GAP = { building = 4, road = 2, walk = 1, thing = 0.5, tree = 0 }
F.SPOT_CLEAR = 60
F.VOL_TOP = 30
-- (the second pass, rule 2's whole plans and the kit's prefabs, stops at `upgrade` parts within 1,024: this file's choice,
-- 1,000 left for the districts the other agents are building in the same cities)
F.BUDGET = { parts = 12500, lights = 165, radius = 1024, cell = 64, upgrade = 11500 }
F.MGAP = 6 -- between the buildings of one lot
F.EDGE = 1.5 -- a lot's buildings from its sides
F.FRONT = 0.5 -- their fronts behind the lot's front line
F.BACK = 0.5 -- their backs inside the lot's back line
-- (this file's choice: the houses the coordinator rescaled on 2026-11-23 03:19Z, attribute HouseScaleWas, stand as they
-- were left: the towns' at x1, the roadside stops' at x0.92, door 7.4, where full size meets the stop's back barrier; the
-- contract counts them as done. false: they are judged by the rule's x1 like any house)
F.KEEP_COORD_HOUSES = true
-- (this file's choice: in a town or a stop rule 1 never raises a building past the street's own height, 57_fill.lua's
-- town style 70, by more than this share: such a building is replaced by the town's own low ones)
F.TOWN_TALL = 1.1

-- a footprint on the ground: its middle, the unit vector of its width (u: along its street), half sizes; its depth runs
-- along v = (-uz, ux), away from its front (a Roblox frame's +Z: the LookVector is -v)
function F.rect(cx: number, cz: number, ux: number, uz: number, hw: number, hd: number): any
	return { cx = cx, cz = cz, ux = ux, uz = uz, hw = hw, hd = hd }
end
-- the world point a along its width and b along its depth (b > 0: toward its back)
function F.at(r: any, a: number, b: number): (number, number)
	return r.cx + r.ux * a - r.uz * b, r.cz + r.uz * a + r.ux * b
end
function F.toLocal(r: any, x: number, z: number): (number, number)
	local dx, dz = x - r.cx, z - r.cz
	return dx * r.ux + dz * r.uz, -dx * r.uz + dz * r.ux
end
function F.moved(r: any, a: number, b: number): any
	local x, z = F.at(r, a, b)
	return F.rect(x, z, r.ux, r.uz, r.hw, r.hd)
end
function F.poly(r: any, grow: number?): { { number } }
	local g = grow or 0
	local out = {}
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local x, z = F.at(r, s[1] * (r.hw + g), s[2] * (r.hd + g))
		table.insert(out, { x, z })
	end
	return out
end
function F.pointDist(r: any, x: number, z: number): number
	local a, b = F.toLocal(r, x, z)
	local ea, eb = math.max(0, math.abs(a) - r.hw), math.max(0, math.abs(b) - r.hd)
	return math.sqrt(ea * ea + eb * eb)
end
-- two convex polygons ({ x, z } lists, either winding) closer than `gap` by the separating-axis test (conservative: true
-- whenever no edge normal of either separates them by gap)
function F.meet(A: { { number } }, B: { { number } }, gap: number): boolean
	for _, P in { A, B } do
		local n = #P
		for i = 1, n do
			local p, q = P[i], P[i % n + 1]
			local nx, nz = -(q[2] - p[2]), q[1] - p[1]
			local l = math.sqrt(nx * nx + nz * nz)
			if l > 1e-9 then
				nx, nz = nx / l, nz / l
				local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
				for _, v in A do
					local s = v[1] * nx + v[2] * nz
					if s < a0 then a0 = s end
					if s > a1 then a1 = s end
				end
				for _, v in B do
					local s = v[1] * nx + v[2] * nz
					if s < b0 then b0 = s end
					if s > b1 then b1 = s end
				end
				if a1 + gap <= b0 or b1 + gap <= a0 then return false end
			end
		end
	end
	return true
end
-- the convex hull of points on the ground (monotone chain)
function F.hull(pts: { { number } }): { { number } }
	table.sort(pts, function(a, b)
		return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
	end)
	if #pts < 3 then return pts end
	local function cross(o: { number }, a: { number }, b: { number }): number
		return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1])
	end
	local lower, upper = {}, {}
	for _, p in pts do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 1e-9 do table.remove(lower) end
		table.insert(lower, p)
	end
	for i = #pts, 1, -1 do
		local p = pts[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 1e-9 do table.remove(upper) end
		table.insert(upper, p)
	end
	table.remove(lower)
	table.remove(upper)
	for _, p in upper do table.insert(lower, p) end
	return lower
end
-- a polygon's points all within a rect grown by g
function F.inside(poly: { { number } }, r: any, g: number): boolean
	for _, p in poly do
		local a, b = F.toLocal(r, p[1], p[2])
		if math.abs(a) > r.hw + g or math.abs(b) > r.hd + g then return false end
	end
	return true
end
-- deterministic randomness (the same in Studio and offline): a seed from a name, numbers in [0, 1)
function F.seedOf(s: string): number
	local h = 7607
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 2147483647 end
	return h
end
function F.rng(seed: number): () -> number
	-- (MINSTD, its seed stirred by eight steps first: names a digit apart give seeds a few apart, whose first draws agree
	-- to three places without it: tools/f4_rng_check.luau)
	local s = math.floor(seed) % 2147483646 + 1
	for _ = 1, 8 do s = (s * 48271) % 2147483647 end
	return function(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
end
-- the places rule 1 tries, nearest first: as it stands, slid back 1 .. 12, then along its street by 2 .. 12 either way
-- at each 2 back
function F.tries(): { { number } }
	local t = { { 0, 0 } }
	for b = 1, F.SLIDE do table.insert(t, { 0, b }) end
	for b = 0, F.SLIDE, 2 do
		for a = 2, F.SIDE, 2 do
			table.insert(t, { a, b })
			table.insert(t, { -a, b })
		end
	end
	return t
end
-- a footprint (poly) at foot `base`, `h` tall, against obstacles { poly, cls, ylo, yhi, name, unit, mine, refine }:
-- (cls road / walk: from 3 under the foot to the roof; the rest: from 0.3 over the foot to 30 over it); trees in the way
-- are listed, anything else stops it
-- (`gapAll`: one gap for every class: rule 2's buildings stand inside the old footprint, so they need only not meet
-- anything: 0)
-- a polygon's bounding circle { x, z, r } (the separating-axis test only where two circles come within the gap)
function F.circle(poly: { { number } }): { number }
	local x, z = 0, 0
	for _, p in poly do
		x += p[1]
		z += p[2]
	end
	x, z = x / #poly, z / #poly
	local r = 0
	for _, p in poly do r = math.max(r, math.sqrt((p[1] - x) ^ 2 + (p[2] - z) ^ 2)) end
	return { x, z, r }
end
function F.test(poly: { { number } }, base: number, h: number, obs: { any }, gapAll: number?): (boolean, string?, { any }?)
	local trees = {}
	local top30 = base + math.min(h, F.VOL_TOP)
	local pc = F.circle(poly)
	for _, o in obs do
		if not o.mine then
			local lo, hi
			if o.cls == "road" or o.cls == "walk" then
				lo, hi = base - 3, base + h
			else
				lo, hi = base + 0.3, top30
			end
			if o.yhi > lo and o.ylo < hi then
				local gap = gapAll or F.GAP[o.cls] or 0.5
				local oc = o.bc
				if not oc then
					oc = F.circle(o.poly)
					o.bc = oc
				end
				local far = (oc[1] - pc[1]) ^ 2 + (oc[2] - pc[2]) ^ 2 > (pc[3] + oc[3] + gap) ^ 2
				if not far and F.meet(poly, o.poly, gap) and (o.refine == nil or o.refine(poly, gap, lo, hi)) then
					if o.cls == "tree" then
						table.insert(trees, o.unit)
					else
						return false, o.cls .. " " .. tostring(o.name), nil
					end
				end
			end
		end
	end
	return true, nil, trees
end

-- THE STYLES (a building's Style attribute, StructJ's District, "stop" for the roadside stops): town or city; the city
-- kit's LOOK for its replacements (the coordinator's: town = the three towns and the stops, coast = Coral Key, harbor = Neon
-- Harbor, alpine = Summit City, casino = Jackpot City; Cloud Nine coast unless the kit has a look "sky": this file's
-- choice) and their storeys in a city; the height rule 1 keeps a town building under (57_fill.lua's maxH); the yard's
-- paving; whether the kit's small prefabs suit it; the walls and trim (57_fill.lua's and the districts' own colours: a
-- prefab clone's dressing when the old building has no wall colour to give)
F.STYLE = {
	beach = { kind = "city", look = "coast", kitFloors = { 2, 5 }, maxH = 125, yard = { "Concrete", { 226, 218, 198 } }, prefab = true,
		walls = { { 255, 170, 150 }, { 165, 228, 205 }, { 165, 208, 242 }, { 246, 226, 172 }, { 246, 243, 236 }, { 255, 204, 164 }, { 208, 190, 236 }, { 255, 190, 205 } },
		trim = { 248, 246, 240 } },
	strip = { kind = "city", look = "casino", kitFloors = { 3, 6 }, maxH = 400, yard = { "Concrete", { 92, 90, 96 } }, prefab = true,
		walls = { { 38, 34, 58 }, { 24, 30, 52 }, { 52, 28, 48 }, { 30, 30, 36 }, { 64, 44, 30 }, { 20, 40, 46 } }, trim = { 22, 22, 28 } },
	harbor = { kind = "city", look = "harbor", kitFloors = { 3, 6 }, maxH = 520, yard = { "Concrete", { 84, 88, 96 } }, prefab = true,
		walls = { { 22, 34, 56 }, { 28, 46, 62 }, { 40, 48, 60 }, { 18, 26, 40 }, { 34, 58, 70 }, { 48, 52, 72 } }, trim = { 16, 22, 32 } },
	summit = { kind = "city", look = "alpine", kitFloors = { 2, 4 }, maxH = 140, yard = { "Cobblestone", { 150, 150, 154 } }, prefab = true,
		walls = { { 232, 236, 240 }, { 176, 184, 196 }, { 120, 96, 80 }, { 92, 70, 58 }, { 200, 206, 212 }, { 150, 120, 98 } }, trim = { 60, 48, 42 } },
	sky = { kind = "city", look = "coast", lookFirst = "sky", kitFloors = { 2, 4 }, maxH = 120, yard = { "Limestone", { 232, 226, 212 } }, prefab = true,
		walls = { { 236, 230, 216 }, { 226, 218, 200 }, { 246, 240, 228 }, { 214, 206, 188 }, { 250, 245, 234 }, { 232, 222, 204 } }, trim = { 196, 152, 66 } },
	town = { kind = "town", look = "town", maxH = 75, yard = { "Cobblestone", { 188, 172, 146 } },
		walls = { { 196, 120, 96 }, { 214, 190, 150 }, { 160, 128, 104 }, { 226, 214, 196 }, { 150, 160, 150 }, { 190, 150, 110 } }, trim = { 236, 230, 220 } },
	stop = { kind = "town", look = "town", maxH = 75, yard = { "Concrete", { 120, 120, 122 } },
		walls = { { 196, 120, 96 }, { 214, 190, 150 }, { 160, 128, 104 }, { 226, 214, 196 }, { 150, 160, 150 }, { 120, 150, 170 } }, trim = { 236, 230, 220 } },
	Bowline = { kind = "city", look = "harbor", kitFloors = { 2, 4 }, maxH = 80, yard = { "Brick", { 150, 98, 78 } }, prefab = true,
		walls = { { 178, 92, 64 }, { 196, 128, 88 }, { 160, 74, 58 }, { 214, 176, 128 }, { 140, 96, 76 }, { 226, 204, 168 } }, trim = { 70, 46, 38 } },
	Midtown = { kind = "city", look = "harbor", kitFloors = { 3, 6 }, maxH = 230, yard = { "Concrete", { 84, 88, 96 } }, prefab = true,
		walls = { { 22, 34, 56 }, { 28, 46, 62 }, { 40, 48, 60 }, { 18, 26, 40 }, { 34, 58, 70 } }, trim = { 16, 22, 32 } },
	Village = { kind = "city", look = "harbor", kitFloors = { 2, 3 }, maxH = 60, yard = { "Brick", { 150, 98, 78 } },
		walls = { { 150, 70, 52 }, { 130, 60, 48 }, { 172, 96, 70 }, { 110, 62, 50 }, { 190, 160, 120 }, { 140, 84, 62 } }, trim = { 230, 220, 200 } },
	Uptown = { kind = "city", look = "harbor", kitFloors = { 3, 5 }, maxH = 140, yard = { "Concrete", { 196, 190, 176 } }, prefab = true,
		walls = { { 214, 206, 188 }, { 196, 190, 176 }, { 176, 170, 160 }, { 226, 220, 206 }, { 160, 156, 150 } }, trim = { 120, 112, 100 } },
	Docks = { kind = "city", look = "harbor", kitFloors = { 2, 3 }, maxH = 60, yard = { "Concrete", { 110, 112, 116 } },
		walls = { { 150, 78, 52 }, { 40, 110, 110 }, { 110, 116, 120 }, { 40, 56, 80 } }, trim = { 30, 30, 34 } },
	OldTown = { kind = "city", look = "casino", kitFloors = { 2, 3 }, maxH = 70, yard = { "Concrete", { 176, 166, 146 } },
		walls = { { 176, 96, 72 }, { 198, 150, 108 }, { 226, 206, 170 }, { 150, 88, 70 }, { 210, 170, 120 }, { 132, 78, 62 } }, trim = { 62, 42, 32 } },
	ResortRow = { kind = "city", look = "casino", kitFloors = { 3, 6 }, maxH = 400, yard = { "Concrete", { 176, 166, 146 } }, prefab = true,
		walls = { { 38, 34, 58 }, { 24, 30, 52 }, { 52, 28, 48 }, { 30, 30, 36 }, { 64, 44, 30 }, { 20, 40, 46 } }, trim = { 22, 22, 28 } },
	DesertEdge = { kind = "city", look = "casino", kitFloors = { 1, 3 }, maxH = 70, yard = { "Concrete", { 214, 200, 170 } },
		walls = { { 238, 214, 170 }, { 214, 146, 112 }, { 150, 204, 192 }, { 242, 184, 150 }, { 204, 192, 150 }, { 230, 226, 204 } }, trim = { 246, 244, 236 } },
	SouthGate = { kind = "city", look = "casino", kitFloors = { 2, 4 }, maxH = 140, yard = { "Concrete", { 196, 190, 176 } }, prefab = true,
		walls = { { 230, 226, 214 }, { 200, 196, 186 }, { 172, 182, 192 }, { 214, 206, 190 } }, trim = { 88, 90, 98 } },
	-- HALO CITY (City 2's own folders, 2026-11-24, the coordinator after the Z5 report's section 10): the kit's "halo" look
	halo = { kind = "city", look = "halo", kitFloors = { 3, 6 }, maxH = 400, yard = { "Concrete", { 92, 96, 104 } }, prefab = true,
		walls = { { 44, 50, 60 }, { 70, 76, 86 }, { 196, 200, 208 }, { 30, 34, 42 }, { 150, 158, 170 } }, trim = { 36, 40, 48 } },
}

-- THE CITY KIT (78_citykit.lua, contract H1; the coordinator's word of 2026-11-23: rule 2's own buildings come from it,
-- after the user's verdict on Summit City's 10-part chalets: "these building models are way too basic referenece the models
-- in the city and make them more like that"): a building of the Prefab kit's own modules round a footprint on its 7.5 grid
-- (each side 2 .. 8 cells: 15 .. 60; the kit's own sheet runs 15 x 22.5 .. 45 x 60), one scale x0.9 .. 1.1 (the rule's),
-- storeys of 15 (times its scale), 1 .. 6; its pivot its foot's middle, its front -Z. In the place `Kit.build(spec)` builds
-- it and `Kit.estimate(spec)` counts its parts; F4 only plans where each stands and how big.
F.KIT = { cell = 7.5, min = 2, max = 8, s0 = 0.9, s1 = 1.1, storey = 15, styles = { "A", "B", "C", "D" }, roof = 4 }
-- a kit building's width as near `want` as it comes without passing it: k cells at scale s (as wide as wanted first, then
-- as near x1); nil when even the smallest (15 at x0.9) is wider
function F.kitFit(want: number): (number?, number?, number?)
	local best = nil
	for k = F.KIT.min, F.KIT.max do
		local s = math.clamp(want / (F.KIT.cell * k), F.KIT.s0, F.KIT.s1)
		local w = F.KIT.cell * k * s
		if w <= want + 1e-6 then
			local score = (want - w) * 10 + math.abs(s - 1)
			if not best or score < best[4] then best = { k, s, w, score } end
		end
	end
	if not best then return nil, nil, nil end
	return best[1], best[2], best[3]
end

-- THE LOT PLANS (rule 2): a lot W wide along its street, D deep: one to three buildings side by side, fronts on its front
-- line, 6 apart: city-kit buildings (any width the kit makes, 13.5 .. 66) and the fixed ones where they fit (`fixed`: the
-- suburbs' houses, the towns' house, the kit's small prefabs at x s0 .. s1: each { kind, name, w, d, h, parts, s0?, s1? }).
-- Returns { modules = { { kind, name?, w, d, x, z (from the lot's middle; the front at -D/2), scale?, spec? (a kit
-- building's Kit.build spec but its name and seed), h, parts? } }, cover } or nil (nothing fits: rule 3). `maxN` caps how
-- many (the budget's answer: fewer, bigger).
F.PREF = { kit = 0.04, suburb = 0.07, house = 0.12, prefab = 0.05 }
function F.planLot(W: number, D: number, kind: string, fixed: { any }, allowPrefab: boolean, seed: number, oldH: number, st: any, maxN: number?): any?
	local K = F.KIT
	local Wu, Du = W - 2 * F.EDGE, D - F.FRONT - F.BACK
	local kmin = K.cell * K.min * K.s0
	if Wu < kmin or Du < kmin then return nil end
	local types = { { kind = "kit", wlo = kmin, whi = math.min(K.cell * K.max * K.s1, Wu) } }
	for _, fx in fixed do
		if fx.kind == "prefab" then
			if allowPrefab then
				local s1 = math.min(fx.s1, Du / fx.d, (st.maxH or 1e9) / fx.h)
				if s1 >= fx.s0 and fx.w * fx.s0 <= Wu then
					table.insert(types, { kind = "prefab", name = fx.name, wlo = fx.w * fx.s0, whi = math.min(fx.w * s1, Wu), dOf = fx.d / fx.w, w1 = fx.w, h1 = fx.h,
						parts = fx.parts })
				end
			end
		elseif fx.w <= Wu and fx.d <= Du then
			table.insert(types, { kind = fx.kind, name = fx.name, wlo = fx.w, whi = fx.w, d = fx.d, parts = fx.parts, h = fx.h })
		end
	end
	local nMax = math.min(maxN or 3, if kind == "town" then 3 elseif Wu >= 130 then 3 else 2)
	local rnd = F.rng(seed)
	local best, bestScore = nil, -math.huge
	local function score(combo: { any })
		local n = #combo
		local gaps = (n - 1) * F.MGAP
		local wsum = 0
		for _, t in combo do wsum += t.wlo end
		if wsum + gaps > Wu + 1e-6 then return end
		local widths = {}
		for i, t in combo do widths[i] = t.wlo end
		local room = Wu - gaps - wsum
		for _ = 1, 6 do
			local open = 0
			for i, t in combo do
				if widths[i] < t.whi - 1e-6 then open += 1 end
			end
			if open == 0 or room <= 1e-6 then break end
			local share = room / open
			for i, t in combo do
				if widths[i] < t.whi - 1e-6 then
					local add = math.min(share, t.whi - widths[i])
					widths[i] += add
					room -= add
				end
			end
		end
		local used, depth, pref = 0, 0, 0
		local order = { 1, 2, 3 }
		if n == 3 and combo[1] == combo[2] and combo[2] ~= combo[3] then order = { 1, 3, 2 } end
		local mods = {}
		for q = 1, n do
			local i = order[q]
			local t = combo[i]
			local w, d = widths[i], 0
			local m = { kind = t.kind, name = t.name, parts = t.parts }
			if t.kind == "kit" then
				-- (the kit's grid: its width as near the share as it comes, its depth as deep as the lot allows, at most 4
				-- cells deeper than wide)
				local k, s, wk = F.kitFit(w)
				if not k then return end
				local j = math.min(math.floor(Du / (K.cell * s) + 1e-9), K.max, (k :: number) + 4)
				if j < K.min then return end
				w, d = wk :: number, K.cell * j * (s :: number)
				m.scale, m.cells = s, { k, j }
			elseif t.dOf then
				d = w * t.dOf
				m.scale = w / t.w1
				m.h = t.h1 * w / t.w1
			else
				d = t.d
				m.h = t.h
			end
			m.w, m.d = w, d
			used += w
			depth += math.min(1, d / Du)
			pref += F.PREF[t.kind] or 0
			table.insert(mods, m)
		end
		local same = 0
		for q = 2, n do
			if mods[q].kind ~= "kit" and mods[q].kind == mods[q - 1].kind and mods[q].name == mods[q - 1].name then same += 1 end
		end
		-- (the frontage the row fills, its gaps counted as filled; how much of the depth; the kind's own weight; FEWER
		-- buildings better (a kit building is 40 .. 100 parts: "fewer, bigger, better"); no two fixed ones alike side by
		-- side; the lot's own chance, so a street is not one design repeated)
		local s = (used + gaps) / Wu + 0.15 * depth / n + pref / n - 0.06 * (n - 1) - 0.12 * same + 0.2 * rnd()
		if s > bestScore then
			bestScore = s
			best = { mods = mods, used = used, gaps = (n - 1) * F.MGAP }
		end
	end
	local nt = #types
	for a = 1, nt do
		score({ types[a] })
		if nMax >= 2 then
			for b = a, nt do
				score({ types[a], types[b] })
				if nMax >= 3 then
					for c = b, nt do score({ types[a], types[b], types[c] }) end
				end
			end
		end
	end
	if not best then return nil end
	-- side by side, the whole row in the middle of the lot's width; fronts on the front line; a kit building's spec: its
	-- storeys (a town's one or two, a city's from the old building's height within the style's range, one more or less by
	-- its place in the row), the kit's style letter, the place's look, a garage door on some one-storey town buildings
	local x = -(best.used + best.gaps) / 2
	for i, m in best.mods do
		m.x = x + m.w / 2
		x += m.w + F.MGAP
		m.z = -D / 2 + F.FRONT + m.d / 2
		if m.kind == "kit" then
			local storeys, garage
			if kind == "town" then
				storeys = if rnd() < 0.65 then 2 else 1
				garage = storeys == 1 and rnd() < 0.5
			else
				local f = st.kitFloors or { 2, 4 }
				local n = math.floor(oldH / (K.storey * m.scale) + 0.5) + ({ 0, -1, 1 })[(i - 1) % 3 + 1]
				storeys = math.clamp(n, f[1], f[2])
				garage = false
			end
			m.spec = { w = K.cell * m.cells[1], d = K.cell * m.cells[2], storeys = storeys, style = K.styles[math.floor(rnd() * #K.styles) + 1], look = st.look or "town",
				lookFirst = st.lookFirst, doors = 1, garage = garage, scale = m.scale }
			m.h = storeys * K.storey * m.scale + K.roof
		end
	end
	return { modules = best.mods, cover = best.used / Wu }
end

-- RULE 3's square or car park: its props in the lot's frame (x along, z in depth from the lot's middle): benches along
-- its back facing the street, planters, bollards along its front (a car park), a lamp at a front corner; a car park's
-- bays as painted lines { x0, z0, x1, z1 }
function F.squarePlan(W: number, D: number, seed: number, lamp: boolean): any
	local rnd = F.rng(seed)
	local car = W >= 40 and D >= 30 and rnd() < 0.6
	local props, bays = {}, {}
	if car then
		local nb = math.floor((W - 6) / 10)
		local x0 = -(nb * 10) / 2
		for i = 0, nb do
			table.insert(bays, { x0 + i * 10, D / 2 - 18 - 1, x0 + i * 10, D / 2 - 1 })
		end
		-- (a bollard at each front corner, a planter beside the left one: the way in between them stays open)
		table.insert(props, { kind = "bollard", x = -W / 2 + 3, z = -D / 2 + 2 })
		table.insert(props, { kind = "bollard", x = W / 2 - 3, z = -D / 2 + 2 })
		table.insert(props, { kind = "planter", x = -W / 2 + 8.5, z = -D / 2 + 2.5 })
	else
		table.insert(props, { kind = "bench", x = -math.min(8, W / 4), z = D / 2 - 4, face = "front" })
		table.insert(props, { kind = "bench", x = math.min(8, W / 4), z = D / 2 - 4, face = "front" })
		table.insert(props, { kind = "planter", x = 0, z = 0 })
	end
	if lamp then table.insert(props, { kind = "lamp", x = -W / 2 + 2.5, z = -D / 2 + 2.5 }) end
	return { car = car, props = props, bays = bays }
end

-- THE PLAN OF ONE FOLDER (the same code in "dry", "apply" and offline). items: { name, kind (Pack | Prefab | House),
-- scale, target (its least scale), rect (its footprint now: the box round its parts), pivot = { x, z }, base (its foot),
-- h, parts, lights, style }. world: obstacles(item, env, y0, y1) -> { obstacle }; extraOk(item, poly, rect, inside?) ->
-- (ok, why); fixed(item, st) -> rule 2's fixed kinds; kitParts(spec) -> a city-kit building's parts (the place:
-- Kit.estimate); density (or nil: no budget, no prefab): canAdd(x, z, dp, dl), add(x, z, dp, dl); yard(item) -> { top,
-- strip, paved } or nil; pause(i) (a yield). Each item gets .act:
--   { what = "right" } | { what = "scaled", k, a, b, rect, h, trees } | { what = "replaced", modules, yard, trees, dp, dl }
--   | { what = "out", square, yard, dp, dl }, and .why (rule 1's first refusal, when it was refused)
function F.testVirtual(poly: { { number } }, base: number, h: number, virtual: { any }): (boolean, string?)
	local pc = F.circle(poly)
	for _, v in virtual do
		v.bc = v.bc or F.circle(v.poly)
		local g = F.GAP.building
		if (v.bc[1] - pc[1]) ^ 2 + (v.bc[2] - pc[2]) ^ 2 <= (pc[3] + v.bc[3] + g) ^ 2 and v.yhi > base + 0.3 and v.ylo < base + math.max(h, 1)
			and F.meet(poly, v.poly, g) then
			return false, "building " .. tostring(v.name) .. " (as planned)"
		end
	end
	return true, nil
end
-- a lot plan's buildings each where it stands in the world (its rect), with its parts (a kit building's from
-- world.kitParts), checked: meeting nothing (gap 0: inside the old footprint) and no TAKEN lot. Returns ok, dp (the parts
-- the lot gains: its buildings and yard less the old building), dl, the trees in the way, why not
function F.tryPlan(it: any, plan: any?, obs: { any }, foot: number, yard: any?, world: any): (boolean, number, number, { any }, string?)
	if not plan then return false, 0, 0, {}, "nothing fits the lot" end
	local dp, lotTrees = 0, {}
	for j, m in plan.modules do
		local wx, wz = F.at(it.rect, m.x, m.z)
		m.rect = F.rect(wx, wz, it.rect.ux, it.rect.uz, m.w / 2, m.d / 2)
		if m.kind == "kit" then
			m.spec.seed = F.seedOf(it.name) + j
			m.parts = world.kitParts(m.spec)
		end
		m.h = m.h or 20
		dp += m.parts or 0
		local okm, why, trs = F.test(F.poly(m.rect), foot, m.h, obs, 0)
		if okm then okm, why = world.extraOk(it, F.poly(m.rect), m.rect, true) end
		if not okm then return false, 0, 0, {}, "building " .. j .. ": " .. tostring(why) end
		for _, t in trs or {} do table.insert(lotTrees, t) end
	end
	dp += (if yard and not yard.paved then 1 else 0) - it.parts
	return true, dp, -(it.lights or 0), lotTrees, nil
end
-- a plan's signature (its buildings' kinds, names and sizes): the second pass skips a plan the lot already has
function F.planSig(plan: any): string
	local s = {}
	for _, m in plan.modules do table.insert(s, ("%s:%s:%.1f:%.1f"):format(m.kind, tostring(m.name), m.w, m.d)) end
	return table.concat(s, "|")
end
function F.planFolder(items: { any }, world: any): { any }
	table.sort(items, function(p: any, q: any)
		local a, b = p.target / p.scale, q.target / q.scale
		if math.abs(a - b) > 1e-9 then return a < b end
		return p.name < q.name
	end)
	local virtual = {}
	local tries = F.tries()
	for i, it in items do
		if world.pause then world.pause(i) end
		if it.scale >= it.target - 1e-3 then
			it.act = { what = "right" }
			continue
		end
		local k = it.target / it.scale
		local cx = it.pivot.x + (it.rect.cx - it.pivot.x) * k
		local cz = it.pivot.z + (it.rect.cz - it.pivot.z) * k
		local grown = F.rect(cx, cz, it.rect.ux, it.rect.uz, it.rect.hw * k, it.rect.hd * k)
		local h = it.h * k
		local ex, ez = F.at(grown, 0, F.SLIDE / 2)
		local env = F.rect(ex, ez, grown.ux, grown.uz, grown.hw + F.SIDE + 6, grown.hd + F.SLIDE / 2 + 6)
		local obs = world.obstacles(it, env, it.base - 3, it.base + h + 2)
		local first, counts = nil, {}
		local st1 = F.STYLE[it.style] or F.STYLE.town
		local tooTall = st1.kind == "town" and h > (st1.maxH or math.huge) * F.TOWN_TALL
		if tooTall then
			first = ("too tall for its street (%.0f over the style's %.0f)"):format(h, st1.maxH)
			counts["too"] = 1
		end
		for _, tr in (if tooTall then {} else tries) do
			local r = F.moved(grown, tr[1], tr[2])
			local poly = F.poly(r)
			local ok, why, trees = F.test(poly, it.base, h, obs)
			if ok then ok, why = F.testVirtual(poly, it.base, h, virtual) end
			if ok then ok, why = world.extraOk(it, poly, r) end
			if ok then
				it.act = { what = "scaled", k = k, a = tr[1], b = tr[2], rect = r, h = h, trees = trees }
				break
			end
			first = first or why
			local cls = string.match(why or "?", "^(%S+)") or "?"
			counts[cls] = (counts[cls] or 0) + 1
		end
		if it.act then
			table.insert(virtual, { poly = F.poly(it.act.rect), ylo = it.base, yhi = it.base + h, name = it.name })
			continue
		end
		it.why, it.whyCounts = first, counts
		-- rule 2, FIRST PASS: the lot's one best building (no prefab), so every lot gets one before any gets more (the part
		-- budget's answer, contract H1: "fewer, bigger, better buildings", never the plain boxes); two or three where one
		-- does not fit; then rule 3. The second pass, below, gives each lot its whole plan where the budget allows.
		local st = F.STYLE[it.style] or F.STYLE.town
		local fixed = world.fixed(it, st)
		local yard = world.yard and world.yard(it) or nil
		local foot = if yard and yard.top then yard.top else it.base
		local W, D = it.rect.hw * 2, it.rect.hd * 2
		it.r2 = { st = st, fixed = fixed, yard = yard, foot = foot }
		-- (the one building; where something in the lot stops it, the whole plan; where the budget stops it, the one
		-- building at the style's least storeys)
		local budgetHit = false
		for _, ps in { { maxN = 1 }, { maxN = nil }, { maxN = 1, low = true } } do
			if (ps.maxN == nil and budgetHit) or (ps.low and not budgetHit) then continue end
			local plan = F.planLot(W, D, st.kind, fixed, false, F.seedOf(it.name), if ps.low then 0 else it.h, st, ps.maxN)
			local ok, dp, dl, lotTrees, why = F.tryPlan(it, plan, obs, foot, yard, world)
			if ok then
				if world.density and dp > 0 and not world.density.canAdd(it.rect.cx, it.rect.cz, dp, 0) then
					it.why2 = "the part budget (+" .. math.floor(dp) .. " parts)"
					budgetHit = true
				else
					it.act = { what = "replaced", modules = plan.modules, cover = plan.cover, yard = yard, trees = lotTrees, dp = dp, dl = dl, sig = F.planSig(plan :: any),
						low = ps.low }
					if world.density then world.density.add(it.rect.cx, it.rect.cz, dp, dl) end
					break
				end
			else
				it.why2 = why
			end
		end
		if it.act then continue end
		-- rule 3
		local lampOk = world.density ~= nil and world.density.canAdd(it.rect.cx, it.rect.cz, 0, 1)
		local sq = F.squarePlan(W, D, F.seedOf(it.name), lampOk)
		local pp = 0
		for _, p in sq.props do pp += ({ bench = 3, planter = 1, bollard = 1, lamp = 3 })[p.kind] or 1 end
		local dp = pp + (if yard and not yard.paved then 1 else 0) - it.parts
		local dl = (if lampOk then 1 else 0) - (it.lights or 0)
		it.act = { what = "out", square = sq, yard = yard, dp = dp, dl = dl }
		if world.density then world.density.add(it.rect.cx, it.rect.cz, dp, dl) end
	end
	-- rule 2, SECOND PASS: each lot replaced by one building gets its whole plan (two or three buildings, a city's small
	-- prefabs) where the budget still allows the difference, lot by lot in the same order
	for i, it in items do
		if it.act.what == "replaced" and it.r2 then
			if world.pause then world.pause(i) end
			local r2 = it.r2
			local W, D = it.rect.hw * 2, it.rect.hd * 2
			local obs = nil
			for _, prefab in (if r2.st.prefab == true and world.density ~= nil then { true, false } else { false }) do
				local plan = F.planLot(W, D, r2.st.kind, r2.fixed, prefab, F.seedOf(it.name), it.h, r2.st, nil)
				if plan and F.planSig(plan) ~= it.act.sig then
					if not obs then
						local env = F.rect(it.rect.cx, it.rect.cz, it.rect.ux, it.rect.uz, it.rect.hw + 2, it.rect.hd + 2)
						obs = world.obstacles(it, env, r2.foot - 3, r2.foot + 120)
					end
					local ok, dp, dl, lotTrees = F.tryPlan(it, plan, obs, r2.foot, r2.yard, world)
					if ok then
						local delta = dp - it.act.dp
						if not world.density or delta <= 0 or world.density.canAdd(it.rect.cx, it.rect.cz, delta, 0, F.BUDGET.upgrade) then
							if world.density then world.density.add(it.rect.cx, it.rect.cz, delta, 0) end
							it.act = { what = "replaced", modules = plan.modules, cover = plan.cover, yard = r2.yard, trees = lotTrees, dp = dp, dl = dl, sig = F.planSig(plan),
								whole = true }
							break
						end
					end
				end
			end
		end
		it.r2 = nil
	end
	return items
end

if mode == "lib" then return F end

----------------------------------------------------------------------------------------------------------------------------
-- IN THE PLACE
----------------------------------------------------------------------------------------------------------------------------
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local W = C.world()
local L = C.lib()
local map = C.map
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local UP = Vector3.yAxis

local FOLDERS = {
	FillJ = { region = "main", path = { "MXBuildings", "FillJ" } },
	FillTW = { region = "main", path = { "MXBuildings", "FillTW" } },
	FillTE = { region = "main", path = { "MXBuildings", "FillTE" } },
	FillTN = { region = "main", path = { "MXBuildings", "FillTN" } },
	StructJ = { region = "main", path = { "MXBuildings", "StructJ" } },
	Stopsmain = { region = "main", path = { "MXLand", "Stopsmain" }, style = "stop" },
	FillC = { region = "south", path = { "MXBuildings", "FillC" } },
	FillNH = { region = "west", path = { "MXBuildings", "FillNH" } },
	StructNH = { region = "west", path = { "MXBuildings", "StructNH" } },
	DistrictNH = { region = "west", path = { "MXBuildings", "DistrictNH" } },
	FillEW = { region = "east", path = { "MXBuildings", "FillEW" } },
	FillEE = { region = "east", path = { "MXBuildings", "FillEE" } },
	FillSK = { region = "sky", path = { "MXBuildings", "FillSK" } },
	-- HALO CITY (2026-11-24): City 2's own building folders; asked for by name only (not in ORDER: a bare region run leaves them)
	HaloLower = { region = "main", path = { "City2Buildings", "Lower" }, style = "halo" },
	HaloShore = { region = "main", path = { "City2Buildings", "Shore" }, style = "halo" },
	HaloOuter = { region = "main", path = { "City2Buildings", "Outer" }, style = "halo" },
}
local ORDER = { "FillJ", "FillTW", "FillTE", "FillTN", "StructJ", "Stopsmain", "FillC", "FillNH", "StructNH", "DistrictNH", "FillEW", "FillEE", "FillSK" }
local keys = {}
if arg ~= nil then
	local f = FOLDERS[arg]
	assert(f, "folder: one of " .. table.concat(ORDER, ", ") .. " (or nil: every folder of the region)")
	assert(f.region == C.region, ("%s is region %s's: set _G.MX_REGION = \"%s\" first (it is \"%s\")"):format(arg, f.region, f.region, tostring(C.region)))
	keys = { arg }
else
	for _, k in ORDER do
		if FOLDERS[k].region == C.region then table.insert(keys, k) end
	end
end
local function folderOf(key: string): Instance?
	local f: Instance? = map
	for _, n in FOLDERS[key].path do f = f and f:FindFirstChild(n) end
	return f
end
-- (a region with no terrain under its streets, the sky city: its ground is the layout's own, as 57_fill.lua takes it)
if W.noTerrain then
	C.groundY = function(x: number, z: number): number?
		return (W.height(x, z))
	end
end
local kit = C.city2("55_buildings.lua", "kit")
local REM = "ScaleFix"
local function removedRoot(): Folder
	return C.removed(REM)
end
local function landFor(key: string): Instance
	return L.folder(L.folder(L.folder(map, "MXLand"), "ScaleFix"), key)
end
local state = { done = 0, total = 0, finished = false, err = nil, report = nil, stage = "starting", lines = {} }
_G.MX_ScaleFix = state
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function n0(v: number): string
	return string.format("%.0f", v)
end
local function n1(v: number): string
	return string.format("%.1f", v)
end

-- THE CATALOGUE AND THE HOUSES
local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
assert(BL, "ServerStorage.MapProps.Buildings is missing (the catalogue)")
local MXKIT = SS:FindFirstChild("MXKit")
local HOUSE = MXKIT and MXKIT:FindFirstChild("House")
local function partsOf(m: Instance): (number, number)
	local p, l = 0, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then p += 1 elseif d:IsA("Light") then l += 1 end
	end
	return p, l
end
-- (the house's full size is the prototype as it stands: a house's scale is its own GetScale over the prototype's)
local HOUSE_SIZE: Vector3? = nil
local HOUSE_SCALE = 1
local HOUSE_KIDS: { [string]: boolean } = {}
local HOUSE_OFF = Vector3.zero -- (its box's middle on the ground in its pivot's frame: a clone is stood by its box's middle)
if HOUSE then
	local hcf, s = HOUSE:GetBoundingBox()
	HOUSE_SCALE = HOUSE:GetScale()
	HOUSE_SIZE = s
	local o = HOUSE:GetPivot():PointToObjectSpace(hcf.Position)
	HOUSE_OFF = Vector3.new(o.X, 0, o.Z)
	for _, c in HOUSE:GetChildren() do HOUSE_KIDS[c.Name] = true end
end
local function matOf(name: string): Enum.Material
	local ok, m = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	return if ok and m then m else Enum.Material.Concrete
end
local PREFABS = {}
for _, n in { "M", "G", "A", "B", "C", "E", "F" } do
	local p = BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(n)
	if p and p:IsA("Model") then
		local _, s = p:GetBoundingBox()
		local parts, lights = partsOf(p)
		table.insert(PREFABS, { kind = "prefab", name = n, proto = p, w = p:GetAttribute("Width") or s.X, d = p:GetAttribute("Depth") or s.Z,
			h = p:GetAttribute("Height") or s.Y, parts = parts, lights = lights, s0 = 0.9, s1 = 1.0 })
	end
end
-- the suburbs' own houses (build/map/suburbs.lua's L.house: Lower 10 high, Upper to 19, two panes, side glass, a garage
-- door, a porch light with a PointLight): each with its frame (its Lower's foot, looking out of its front) and size
local SUBURB = {}
do
	local hf = map:FindFirstChild("Suburbs") and map.Suburbs:FindFirstChild("Houses")
	for _, m in (if hf then hf:GetChildren() else {}) do
		local lower = m:IsA("Model") and m.Name == "House" and m:FindFirstChild("Lower")
		if lower and lower:IsA("BasePart") then
			local frame = lower.CFrame * CFrame.new(0, -lower.Size.Y / 2, 0)
			local x0, x1, z0, z1, top = math.huge, -math.huge, math.huge, -math.huge, 0
			for _, q in m:GetDescendants() do
				if q:IsA("BasePart") then
					local h = q.Size / 2
					for _, c in { V3(1, 1, 1), V3(-1, 1, 1), V3(1, -1, 1), V3(1, 1, -1), V3(-1, -1, 1), V3(-1, 1, -1), V3(1, -1, -1), V3(-1, -1, -1) } do
						local p = frame:PointToObjectSpace(q.CFrame:PointToWorldSpace(h * c))
						x0, x1, z0, z1, top = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z), math.max(top, p.Y)
					end
				end
			end
			local parts = partsOf(m)
			-- (its frame moved to the middle of its box on the ground: the module stands centred on its slot)
			local mid = frame * CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
			table.insert(SUBURB, { kind = "suburb", name = "Suburb" .. #SUBURB + 1, model = m, frame = mid, w = x1 - x0, d = z1 - z0, h = top, parts = parts })
		end
		if #SUBURB >= 12 then break end
	end
	table.sort(SUBURB, function(a, b) return a.w * a.d < b.w * b.d end)
end

-- TAKEN: 57_fill.lua's lots (read from the file, so a lot added there counts here) and Cloud Nine's store (x 1927.3 ..
-- 1960, z 4674.4 .. 4705.6: not in TAKEN yet, the HANDOVER's note)
local TAKEN = {}
do
	local ok, src = pcall(C.fetch, C.BASE .. "57_fill.lua")
	local body = ok and string.match(src, "local TAKEN = {(.-)\n}")
	for q in string.gmatch(body or "", "{%s*(%-?[%d%.]+%s*,%s*%-?[%d%.]+%s*,%s*%-?[%d%.]+%s*,%s*%-?[%d%.]+)%s*}") do
		local t = string.split(q, ",")
		table.insert(TAKEN, { tonumber(t[1]), tonumber(t[2]), tonumber(t[3]), tonumber(t[4]) })
	end
	table.insert(TAKEN, { 1927.3, 1960, 4674.4, 4705.6 })
end
-- THE QUEST PEOPLE (ReplicatedStorage.Shared.Missions.Places: its Spots, read from its source)
local SPOTS = {}
do
	local mod = RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("Missions") and RS.Shared.Missions:FindFirstChild("Places")
	if mod and mod:IsA("ModuleScript") then
		local fn = loadstring(mod.Source)
		local ok, P = pcall(fn :: any)
		if ok and type(P) == "table" and type(P.Spots) == "table" then
			for name, s in P.Spots do
				if typeof(s.cf) == "CFrame" then table.insert(SPOTS, { name = name, x = s.cf.Position.X, y = s.cf.Position.Y, z = s.cf.Position.Z }) end
			end
		end
	end
end

-- A BUILDING OF THE CATALOGUE (Kind Pack / Prefab, from build/map/buildings.lua) or THE HOUSE (MXKit.House's children)
local function houseLike(m: Model): boolean
	if not HOUSE or not m:FindFirstChild("Color") then return false end
	for name in HOUSE_KIDS do
		if not m:FindFirstChild(name) then return false end
	end
	return true
end
local function kindOf(m: Model): string?
	local k = m:GetAttribute("Kind")
	if k == "Pack" or k == "Prefab" then return k end
	if houseLike(m) then return "House" end
	return nil
end
-- its door AT FULL SIZE (x1): the shortest part named *door* that would stand 7 .. 16 tall at x1 (the Pack's doors are
-- 10 .. 10.7 with 15- and 28-tall entrance pieces also named so, the kit's 11.3 .. 12.5, the house's 7.6 .. 8: the dump's
-- measure, fixes/dump_building_scale.json), nil when it has none; its height now is this times its scale
local function doorOf(m: Model, scale: number): number?
	if scale <= 0 then return nil end
	local best = nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and string.find(string.lower(d.Name), "door", 1, true) then
			local h = (math.abs(d.CFrame.UpVector.Y) * d.Size.Y + math.abs(d.CFrame.RightVector.Y) * d.Size.X + math.abs(d.CFrame.LookVector.Y) * d.Size.Z) / scale
			if h >= 7 and h <= 16 and (best == nil or h < best) then best = h end
		end
	end
	return best
end
local function flatUnit(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else V3(1, 0, 0)
end
-- the building as the planner sees it
local function itemOf(m: Model, key: string): any?
	local kind = kindOf(m)
	if not kind then return nil end
	local scale = m:GetScale()
	if kind == "House" then scale = scale / HOUSE_SCALE end
	local door = doorOf(m, scale)
	local target = F.LEAST[kind]
	if door then target = math.max(target, F.DOOR_MIN / door) end
	target = math.min(target, 1)
	local note = nil
	if kind == "House" and F.KEEP_COORD_HOUSES and m:GetAttribute("HouseScaleWas") ~= nil then
		target = math.min(target, scale)
		note = "the coordinator's house, left at x" .. string.format("%.2f", scale)
	end
	local pv = m:GetPivot()
	local cf, size = m:GetBoundingBox()
	local u = flatUnit(cf.RightVector)
	local parts, lights = partsOf(m)
	local style = m:GetAttribute("Style") or m:GetAttribute("District") or FOLDERS[key].style or "town"
	if not F.STYLE[style] then style = "town" end
	return { name = m:GetFullName(), short = m.Name, model = m, key = key, kind = kind, scale = scale, target = target, door = door,
		rect = F.rect(cf.Position.X, cf.Position.Z, u.X, u.Z, size.X / 2, size.Z / 2), pivot = { x = pv.Position.X, z = pv.Position.Z }, pivotCF = pv,
		base = pv.Position.Y, foot = cf.Position.Y - size.Y / 2, h = size.Y, parts = parts, lights = lights, style = style, note = note }
end
-- every building model of a folder (any depth: StructJ's stand in its group folders, the stops' in a folder each), not
-- this file's own
local function buildingsIn(key: string): { Model }
	local f = folderOf(key)
	local list = {}
	local function walk(x: Instance)
		for _, c in x:GetChildren() do
			if c:IsA("Model") then
				if not c:GetAttribute("ScaleFix") and kindOf(c) then table.insert(list, c) end
			elseif c:IsA("Folder") then
				walk(c)
			end
		end
	end
	if f then walk(f) end
	return list
end

-- WHAT STANDS AROUND: parts in a box, each turned into an obstacle (its outline on the ground: the hull of its corners;
-- a wedge's six; its height range; its class): road (under Map.Roads), walk (a Sidewalk), building (a part of a Model
-- with RideWall, C2Rect or Kind, or of Map.Banks / Map.Stores), tree (a kerb or roadside tree: Map.MXLand.Palms* /
-- Roadside*; one in a garden or a square is a thing), thing (the rest). Mesh parts are tested again by rays (a tree's
-- trunk mesh carries its branches: its box is far bigger than it).
local roadsF = map:FindFirstChild("Roads")
local TREE_NAMES = { Tree1 = true, Tree3 = true, Palm = true, Pine1 = true, Pine2 = true }
local memo: { [Instance]: any } = {}
local function treeOf(p: BasePart): Model?
	local m = p.Parent
	for _ = 1, 3 do
		if not m or m == map then return nil end
		if m:IsA("Model") and (TREE_NAMES[m.Name] or string.match(m.Name, "^Pine%d*$")) and m:FindFirstChild("Trunk") then return m end
		m = m.Parent
	end
	return nil
end
local function removableTree(t: Model): boolean
	local f = t.Parent
	return f ~= nil and f.Parent ~= nil and f.Parent.Name == "MXLand" and (string.match(f.Name, "^Palms") ~= nil or string.match(f.Name, "^Roadside") ~= nil)
end
local function buildingOf(p: BasePart): Instance?
	local x = p.Parent
	local found = nil
	while x and x ~= map and x ~= workspace do
		if x:IsA("Model") and (CS:HasTag(x, "RideWall") or x:GetAttribute("C2Rect") ~= nil or x:GetAttribute("Kind") == "Pack" or x:GetAttribute("Kind") == "Prefab") then found = x end
		if x.Parent and (x.Parent.Name == "Banks" or x.Parent.Name == "Stores") and x.Parent.Parent == map then return x end
		x = x.Parent
	end
	return found
end
local function unitOf(p: BasePart): Instance
	local u: Instance = p
	while u.Parent and u.Parent:IsA("Model") and u.Parent ~= workspace do u = u.Parent end
	return u
end
local CORNERS = { V3(1, 1, 1), V3(-1, 1, 1), V3(1, -1, 1), V3(1, 1, -1), V3(-1, -1, 1), V3(-1, 1, -1), V3(1, -1, -1), V3(-1, -1, -1) }
local WEDGE = { V3(1, -1, 1), V3(-1, -1, 1), V3(1, -1, -1), V3(-1, -1, -1), V3(1, 1, 1), V3(-1, 1, 1) }
local function rayRefine(part: BasePart): (any, number, number, number) -> boolean
	return function(poly: any, gap: number, lo: number, hi: number): boolean
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { part }
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in poly do
			x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
		end
		local cf, h = part.CFrame, part.Size / 2
		local px0, px1, pz0, pz1 = math.huge, -math.huge, math.huge, -math.huge
		for _, c in CORNERS do
			local w = cf:PointToWorldSpace(h * c)
			px0, px1, pz0, pz1 = math.min(px0, w.X), math.max(px1, w.X), math.min(pz0, w.Z), math.max(pz1, w.Z)
		end
		x0, x1, z0, z1 = math.max(x0 - gap, px0), math.min(x1 + gap, px1), math.max(z0 - gap, pz0), math.min(z1 + gap, pz1)
		if x0 > x1 or z0 > z1 then return false end
		-- (the poly is a rect: a point is in it grown by gap when its local coordinates are)
		local a, b, c4 = poly[1], poly[2], poly[4]
		local ux, uz = b[1] - a[1], b[2] - a[2]
		local vx, vz = c4[1] - a[1], c4[2] - a[2]
		local lu, lv = math.sqrt(ux * ux + uz * uz), math.sqrt(vx * vx + vz * vz)
		if lu < 1e-6 or lv < 1e-6 then return true end
		ux, uz, vx, vz = ux / lu, uz / lu, vx / lv, vz / lv
		local step = 2
		for x = x0, x1 + 1e-6, step do
			for z = z0, z1 + 1e-6, step do
				local s = (x - a[1]) * ux + (z - a[2]) * uz
				local t = (x - a[1]) * vx + (z - a[2]) * vz
				if s >= -gap and s <= lu + gap and t >= -gap and t <= lv + gap then
					if workspace:Raycast(V3(x, hi, z), V3(0, lo - hi, 0), rp) then return true end
				end
			end
		end
		return false
	end
end
-- (`fresh`: not from the memo, which the planning filled: in "apply" a building done before has moved its parts)
local function obstacleOf(p: BasePart, fresh: boolean?): any
	local o = if fresh then nil else memo[p]
	if o then return o end
	local cf, h = p.CFrame, p.Size / 2
	local pts, ylo, yhi = {}, math.huge, -math.huge
	for _, c in (if p:IsA("WedgePart") then WEDGE else CORNERS) do
		local w = cf:PointToWorldSpace(h * c)
		table.insert(pts, { w.X, w.Z })
		ylo, yhi = math.min(ylo, w.Y), math.max(yhi, w.Y)
	end
	local cls, unit, name = "thing", p, p.Name
	if roadsF and p:IsDescendantOf(roadsF) then
		cls = "road"
	else
		local t = treeOf(p)
		if t then
			cls = if removableTree(t) then "tree" else "thing"
			unit, name = t, t.Name
		elseif p.Name == "Sidewalk" then
			cls = "walk"
		else
			local b = buildingOf(p)
			if b then
				cls, unit, name = "building", b, b.Name
			else
				unit = unitOf(p)
				name = unit.Name
			end
		end
	end
	-- (rays only for a tree's or a loose thing's mesh: a tree trunk's box holds its branches; a building's meshes are boxes
	-- round its walls, and testing them by rays at every place tried would take minutes a building)
	o = { poly = F.hull(pts), cls = cls, ylo = ylo, yhi = yhi, name = name, unit = unit, part = p,
		refine = if (cls == "tree" or cls == "thing") and (p:IsA("MeshPart") or p:IsA("UnionOperation")) then rayRefine(p) else nil }
	if not fresh then memo[p] = o end
	return o
end
local function gather(env: any, y0: number, y1: number, exclude: { Instance }, fresh: boolean?): { any }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = exclude
	op.MaxParts = 20000
	local cf = CFrame.fromMatrix(V3(env.cx, (y0 + y1) / 2, env.cz), V3(env.ux, 0, env.uz), UP)
	local list = {}
	for _, p in workspace:GetPartBoundsInBox(cf, V3(env.hw * 2, math.max(0.5, y1 - y0), env.hd * 2), op) do
		if p ~= workspace.Terrain then table.insert(list, table.clone(obstacleOf(p, fresh))) end
	end
	return list
end

-- THE PART BUDGET: parts and lights per 64-stud cell over the whole Workspace, and the count within 1,024 of each cell's
-- middle over the folder's area (the contract's 12,500 parts and 165 lights)
local function densityFor(area: any): any
	local CELL, R = F.BUDGET.cell, F.BUDGET.radius
	local cnt, lit = {}, {}
	local function key(ix: number, iz: number): number
		return (ix + 2000) * 4096 + (iz + 2000)
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			local p = d.Position
			local k = key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
			cnt[k] = (cnt[k] or 0) + 1
		elseif d:IsA("Light") then
			local par = d.Parent
			if par and par:IsA("BasePart") then
				local p = par.Position
				local k = key(math.floor(p.X / CELL), math.floor(p.Z / CELL))
				lit[k] = (lit[k] or 0) + 1
			end
		end
	end
	local rc = math.ceil(R / CELL)
	local disc = {}
	for i = -rc, rc do
		for k = -rc, rc do
			if (i * CELL) ^ 2 + (k * CELL) ^ 2 <= R * R then table.insert(disc, { i, k }) end
		end
	end
	local ix0, ix1 = math.floor((area.x0 - R) / CELL), math.floor((area.x1 + R) / CELL)
	local iz0, iz1 = math.floor((area.z0 - R) / CELL), math.floor((area.z1 + R) / CELL)
	local sumP, sumL = {}, {}
	for ix = ix0, ix1 do
		for iz = iz0, iz1 do
			local sp_, sl = 0, 0
			for _, o in disc do
				local k = key(ix + o[1], iz + o[2])
				sp_ += cnt[k] or 0
				sl += lit[k] or 0
			end
			sumP[key(ix, iz)], sumL[key(ix, iz)] = sp_, sl
		end
		task.wait()
	end
	local D = {}
	local function around(x: number, z: number, f: (number) -> boolean?): boolean
		local cx, cz = math.floor(x / CELL), math.floor(z / CELL)
		for _, o in disc do
			local k = key(cx + o[1], cz + o[2])
			if sumP[k] ~= nil and f(k) == false then return false end
		end
		return true
	end
	function D.canAdd(x: number, z: number, dp: number, dl: number, cap: number?): boolean
		local limit = cap or F.BUDGET.parts
		return around(x, z, function(k: number): boolean?
			if dp > 0 and sumP[k] + dp > limit then return false end
			if dl > 0 and sumL[k] + dl > F.BUDGET.lights then return false end
			return nil
		end)
	end
	function D.add(x: number, z: number, dp: number, dl: number)
		around(x, z, function(k: number): boolean?
			sumP[k] += dp
			sumL[k] += dl
			return nil
		end)
	end
	function D.most(): (number, number)
		local mp, ml = 0, 0
		for ix = math.floor(area.x0 / CELL), math.floor(area.x1 / CELL) do
			for iz = math.floor(area.z0 / CELL), math.floor(area.z1 / CELL) do
				local k = key(ix, iz)
				if sumP[k] then
					mp, ml = math.max(mp, sumP[k]), math.max(ml, sumL[k])
				end
			end
		end
		return mp, ml
	end
	return D
end

-- THE YARD (rule 2 and 3): is the lot's ground already a part (a stop's apron, the sky city's slab, a podium's roof)?
-- Else the sidewalk before its front (rays down, every half stud out to 20, at three places along the front): its top and
-- how far; the strip between free of anything but terrain
local function yardOf(it: any): any
	local r = it.rect
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { it.model }
	rp.IgnoreWater = true
	local hit = workspace:Raycast(V3(r.cx, it.base + 3, r.cz), V3(0, -9, 0), rp)
	if hit and hit.Instance ~= workspace.Terrain and math.abs(hit.Position.Y - it.base) <= 0.6 then
		return { paved = true, top = it.base }
	end
	local function walkAt(a: number, e: number): RaycastResult?
		local x, z = F.at(r, a, -r.hd - e)
		local h2 = workspace:Raycast(V3(x, it.base + 6, z), V3(0, -10, 0), rp)
		return if h2 and h2.Instance.Name == "Sidewalk" then h2 else nil
	end
	local found = {}
	for _, a in { -r.hw + 3, 0, r.hw - 3 } do
		for e = 0.5, 20, 0.5 do
			local h2 = walkAt(a, e)
			if h2 then
				-- (its back edge to a hundredth: halved between the last miss and this hit)
				local lo, hi = e - 0.5, e
				for _ = 1, 6 do
					local mid = (lo + hi) / 2
					if walkAt(a, mid) then hi = mid else lo = mid end
				end
				table.insert(found, { e = hi, y = h2.Position.Y })
				break
			end
		end
	end
	local top, strip = it.base + 0.15, 0
	if #found == 3 then
		local e0, e1, y = math.huge, -math.huge, -math.huge
		for _, f in found do e0, e1, y = math.min(e0, f.e), math.max(e1, f.e), math.max(y, f.y) end
		top = math.max(y - 0.03, it.base + 0.1)
		-- the strip before the front, when the sidewalk's edge runs along the lot's front (within 0.3) and nothing but
		-- terrain, a sidewalk or a kerb tree's branches is in it (a lamp, a sign, a paving, a building: the yard stops at the
		-- lot's front): the yard reaches 0.2 under the sidewalk
		if e1 - e0 <= 0.3 then
			local sx, sz = F.at(r, 0, -r.hd - e0 / 2)
			local env = F.rect(sx, sz, r.ux, r.uz, r.hw, e0 / 2)
			local clear = true
			for _, o in gather(env, it.base - 1, it.base + 12, { it.model, workspace.Terrain }) do
				if o.cls ~= "walk" and o.cls ~= "tree" and o.yhi > it.base + 0.2 then
					clear = false
					break
				end
			end
			if clear then strip = e0 + 0.2 end
		end
	end
	return { paved = false, top = top, strip = strip }
end

-- THE CHECKS NOT IN THE OBSTACLES: the quest spots (60 clear, or no closer than now), the TAKEN lots, the shore (the
-- layout's W.sdf: 46 inside the waterline, as 55_buildings' kit keeps buildings, or no closer to it than it stood).
-- `inside`: a rule 2 building inside the old footprint (it can stand no closer to a spot or the water than the old one
-- did: the TAKEN lots alone)
local function extraOk(it: any, poly: any, r: any, inside: boolean?): (boolean, string?)
	for _, t in TAKEN do
		local box = { { t[1] - 2, t[3] - 2 }, { t[2] + 2, t[3] - 2 }, { t[2] + 2, t[4] + 2 }, { t[1] - 2, t[4] + 2 } }
		if F.meet(poly, box, 0) then return false, "taken lot" end
	end
	if inside then return true, nil end
	for _, s in SPOTS do
		local d1 = F.pointDist(r, s.x, s.z)
		if d1 < F.SPOT_CLEAR then
			local d0 = F.pointDist(it.rect, s.x, s.z)
			if d1 < math.min(d0, F.SPOT_CLEAR) - 0.01 then return false, "spot " .. s.name end
		end
	end
	if W.sdf then
		for i = -2, 2 do
			for j = -2, 2 do
				local x, z = F.at(r, r.hw * i / 2, r.hd * j / 2)
				if W.sdf(x, z) > -46 then
					-- (no closer to the water than it stood)
					local ox, oz = F.at(it.rect, it.rect.hw * i / 2, it.rect.hd * j / 2)
					if W.sdf(x, z) > W.sdf(ox, oz) + 0.01 then return false, "shore" end
				end
			end
		end
	end
	return true, nil
end

-- the things standing on a building (a water tank on its roof): over its footprint (less 0.5), from half its height up
local function roofThings(it: any): { Instance }
	local env = F.rect(it.rect.cx, it.rect.cz, it.rect.ux, it.rect.uz, math.max(1, it.rect.hw - 0.5), math.max(1, it.rect.hd - 0.5))
	local units, seen = {}, {}
	for _, o in gather(env, it.base + it.h * 0.5, it.base + it.h + 25, { it.model, workspace.Terrain }, true) do
		if o.cls ~= "road" and o.cls ~= "walk" and o.cls ~= "tree" and o.ylo > it.base + 1 and F.inside(o.poly, it.rect, 0.5) and not seen[o.unit] then
			seen[o.unit] = true
			table.insert(units, o.unit)
		end
	end
	return units
end

-- THE LOOKS of the part-built ones: the old building's own wall and trim colours first (what stood keeps its street's
-- look), the style's palette for the rest
local function colourOf(m: Model, pat: { string }): Color3?
	local tally, best, bn = {}, nil, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= MAT.Glass and d.Material ~= MAT.Neon then
			local nm = string.lower(d.Name)
			for _, p in pat do
				if string.find(nm, p, 1, true) then
					local k = d.Color:ToHex()
					tally[k] = (tally[k] or 0) + d.Size.X * d.Size.Y * d.Size.Z
					if tally[k] > bn then best, bn = d.Color, tally[k] end
					break
				end
			end
		end
	end
	return best
end
local function C3(t: { number }): Color3
	return RGB(t[1], t[2], t[3])
end
-- the colours a replacement keeps from the building it replaces (a kit prefab clone's walls and trim; the city kit's
-- buildings take their look's own), and the yard's paving
local function paletteFor(it: any, seed: number): any
	local st = F.STYLE[it.style] or F.STYLE.town
	local rnd = F.rng(seed)
	local wall = colourOf(it.model, { "wall" }) or C3(st.walls[math.floor(rnd() * #st.walls) + 1])
	local trim = colourOf(it.model, { "trim", "cap", "divider" }) or C3(st.trim)
	return { yard = { Material = matOf(st.yard[1]), Color = C3(st.yard[2]) }, wallColour = wall, trimColour = trim }
end
local function frameOf(r: any, y: number): CFrame
	-- x along u, y up, z = v (back): its LookVector -v, its front
	return CFrame.fromMatrix(V3(r.cx, y, r.cz), V3(r.ux, 0, r.uz), UP, V3(-r.uz, 0, r.ux))
end
-- THE CITY KIT (78_citykit.lua, contract H1: written by another agent; F4 has no fallback): loaded on the first need, its
-- look for a style checked against Kit.Looks
local CK: any = nil
local function cityKit(): any
	if CK then return CK end
	local ok, res = pcall(C.run, "78_citykit.lua", "lib")
	assert(ok and type(res) == "table" and type(res.build) == "function" and type(res.estimate) == "function",
		"rule 2 builds with the city kit: 78_citykit.lua (contract H1) must stand in the map-expansion folder (" .. tostring(res) .. ")")
	CK = res
	return CK
end
-- a kit building's spec as Kit.build / Kit.estimate take it: the plan's numbers, its name, its look (`lookFirst` when the
-- kit has that look)
local function kitSpec(spec: any, name: string?): any
	local looks = cityKit().Looks or {}
	local look = if spec.lookFirst and looks[spec.lookFirst] then spec.lookFirst else spec.look
	assert(looks[look], ("the city kit has no look %q (Kit.Looks)"):format(tostring(look)))
	return { name = name or "F4", w = spec.w, d = spec.d, storeys = spec.storeys, style = spec.style, look = look, doors = spec.doors,
		garage = spec.garage, seed = spec.seed, scale = spec.scale }
end
-- a crashable prop, the way build/map/breakables.lua knows it: a single part tagged Breakable with its Kind (Crate, Cone),
-- or a Model "Bench" (Seat, Back, Legs), or a lamp (C.lamp: Pole, Head, Glow)
local function prop(kind: string, cf: CFrame, parent: Instance, look: any)
	if kind == "bench" then
		local m = Instance.new("Model")
		m.Name = "Bench"
		L.part({ Name = "Seat", Size = V3(5, 0.4, 1.6), CFrame = cf * CFrame.new(0, 1.6, 0), Material = MAT.WoodPlanks, Color = RGB(126, 92, 60), CastShadow = false, Parent = m })
		L.part({ Name = "Back", Size = V3(5, 1.4, 0.3), CFrame = cf * CFrame.new(0, 2.7, 0.75), Material = MAT.WoodPlanks, Color = RGB(126, 92, 60), CastShadow = false, Parent = m })
		L.part({ Name = "Legs", Size = V3(4.4, 1.5, 1.2), CFrame = cf * CFrame.new(0, 0.65, 0), Material = MAT.Metal, Color = RGB(52, 54, 58), CanCollide = false, CastShadow = false, Parent = m })
		m.WorldPivot = cf
		m:SetAttribute("ScaleFix", true)
		m.Parent = parent
		return m
	elseif kind == "lamp" then
		local m = C.lamp(parent, cf.Position, cf.LookVector, { height = 16, arm = 4, name = "StreetLamp", brightness = 3, sink = 0.4 })
		m:SetAttribute("ScaleFix", true)
		return m
	end
	local p = L.part({ Name = if kind == "planter" then "Planter" else "Bollard", Shape = if kind == "bollard" then Enum.PartType.Cylinder else Enum.PartType.Block,
		Size = if kind == "bollard" then V3(3.2, 1.2, 1.2) else V3(5, 2.2, 3),
		CFrame = if kind == "bollard" then cf * CFrame.new(0, 1.6 - 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2) else cf * CFrame.new(0, 1.1 - 0.1, 0),
		Material = if kind == "bollard" then MAT.Metal else MAT.Concrete, Color = if kind == "bollard" then RGB(60, 62, 66) else look.Color,
		CanCollide = false, CanQuery = true, CanTouch = true, CastShadow = false, Tags = { "Breakable" }, Parent = parent })
	p:SetAttribute("Kind", if kind == "bollard" then "Cone" else "Crate")
	p:SetAttribute("ScaleFix", true)
	return p
end

-- the items of a folder, planned (read only)
local function planOf(key: string, dens: any): { any }
	local items = {}
	for _, m in buildingsIn(key) do
		local it = itemOf(m, key)
		if it then table.insert(items, it) end
	end
	local excludeBase = { workspace.Terrain }
	local world = {}
	function world.obstacles(it: any, env: any, y0: number, y1: number): { any }
		local list = gather(env, y0, y1, { it.model, excludeBase[1] })
		-- (what stands on or in the old building itself is its own: a roof's water tank goes with it)
		for _, o in list do
			if o.cls ~= "road" and o.cls ~= "walk" and o.cls ~= "tree" and o.ylo > it.base + 1 and F.inside(o.poly, it.rect, 0.5) then o.mine = true end
		end
		return list
	end
	world.extraOk = extraOk
	function world.fixed(it: any, st: any): { any }
		local list = {}
		if st.kind == "town" then
			if HOUSE_SIZE then
				local hp = partsOf(HOUSE)
				table.insert(list, { kind = "house", name = "House", w = (HOUSE_SIZE :: Vector3).X, d = (HOUSE_SIZE :: Vector3).Z, h = (HOUSE_SIZE :: Vector3).Y, parts = hp })
			end
			for _, s in SUBURB do table.insert(list, s) end
		else
			for _, p in PREFABS do table.insert(list, p) end
		end
		return list
	end
	world.density = dens
	world.yard = yardOf
	-- (a kit building's parts, exactly, from the kit itself: the budget)
	function world.kitParts(spec: any): number
		return cityKit().estimate(kitSpec(spec))
	end
	function world.pause(i: number)
		state.done = i
		-- (planning yields every other building: Studio's bridge answers between them)
		if i % 2 == 0 then task.wait() end
	end
	state.total = #items
	return F.planFolder(items, world)
end

-- DOING IT
local runStamp = os.time()
local nextId = 0
local function newId(key: string): string
	nextId += 1
	return ("%s_%d_%d"):format(key, runStamp, nextId)
end
local function takeOut(inst: Instance, key: string, id: string)
	inst:SetAttribute("ScaleFixOf", id)
	inst:SetAttribute("ScaleFixFolder", key)
	C.takeOut(inst, REM)
end
local function moveRoofThings(it: any, oldPivot: CFrame, newPivot: CFrame, k: number, key: string, id: string): number
	local n = 0
	for _, u in roofThings(it) do
		local cf = if u:IsA("Model") then u:GetPivot() elseif u:IsA("BasePart") then u.CFrame else nil
		if cf then
			local rel = oldPivot:PointToObjectSpace(cf.Position)
			local np = newPivot:PointToWorldSpace(rel * k)
			u:SetAttribute("ScaleFixMoved", cf)
			u:SetAttribute("ScaleFixOf", id)
			u:SetAttribute("ScaleFixFolder", key)
			local ncf = CFrame.new(np) * (cf - cf.Position)
			if u:IsA("Model") then u:PivotTo(ncf) else (u :: BasePart).CFrame = ncf end
			n += 1
		end
	end
	return n
end
local function doScaled(it: any, key: string, stats: any)
	local m: Model = it.model
	local act = it.act
	local id = newId(key)
	local oldPivot = it.pivotCF
	m:SetAttribute("ScaleFixId", id)
	m:SetAttribute("ScaleFixFolder", key)
	m:SetAttribute("ScaleFixWas", m:GetScale())
	m:SetAttribute("ScaleFixPivot", oldPivot)
	m:SetAttribute("ScaleFixRect", m:GetAttribute("C2Rect") or "")
	m:SetAttribute("ScaleFixHeight", m:GetAttribute("Height") or 0)
	local faces = m:GetAttribute("RideFaces")
	if typeof(faces) == "string" then m:SetAttribute("ScaleFixFaces", faces) end
	m:SetAttribute("RideFaces", nil)
	-- (the trees in its way and what stands on its roof first, while the roof is where it was)
	for _, t in act.trees or {} do
		if t.Parent and t.Parent ~= removedRoot() then
			takeOut(t, key, id)
			stats.trees += 1
		end
	end
	local fnd = m:FindFirstChild("Foundation")
	if fnd then
		fnd:SetAttribute("ScaleFixOf", id)
		fnd:SetAttribute("ScaleFixFolder", key)
		fnd:SetAttribute("ScaleFixFoundation", true)
		fnd.Parent = removedRoot()
	end
	local newScale = m:GetScale() * act.k
	-- the new pivot: the old one carried with the footprint's middle (scaled about the pivot), then slid
	local ox, oz = F.at(F.rect(oldPivot.Position.X, oldPivot.Position.Z, act.rect.ux, act.rect.uz, 0, 0), act.a, act.b)
	local newPos = V3(ox, oldPivot.Position.Y, oz)
	local onTerrain = false
	local lo, hi = 0, 0
	local rNew = F.rect(act.rect.cx, act.rect.cz, act.rect.ux, act.rect.uz, act.rect.hw, act.rect.hd)
	do
		local lo0, hi0 = kit.span(F.rect(it.rect.cx, it.rect.cz, it.rect.ux, it.rect.uz, it.rect.hw, it.rect.hd))
		if math.abs(hi0 - kit.SINK - it.base) < 0.5 then
			onTerrain = true
			lo, hi = kit.span(rNew)
			newPos = V3(newPos.X, hi - kit.SINK, newPos.Z)
		end
		local _ = lo0
	end
	local newPivot = CFrame.new(newPos) * (oldPivot - oldPivot.Position)
	stats.roof += moveRoofThings(it, oldPivot, newPivot, act.k, key, id)
	m:ScaleTo(newScale)
	m:PivotTo(newPivot)
	if onTerrain then kit.foundation(m, rNew, lo, hi) end
	local c2 = m:GetAttribute("C2Rect")
	if typeof(c2) == "string" then
		local t = string.split(c2, ",")
		local cx, cz = F.at(F.rect(oldPivot.Position.X, oldPivot.Position.Z, tonumber(t[3]) or act.rect.ux, tonumber(t[4]) or act.rect.uz, 0, 0), act.a, act.b)
		m:SetAttribute("C2Rect", ("%.1f,%.1f,%s,%s,%.1f,%.1f"):format(cx, cz, t[3], t[4], (tonumber(t[5]) or 0) * act.k, (tonumber(t[6]) or 0) * act.k))
	end
	local hgt = m:GetAttribute("Height")
	if typeof(hgt) == "number" then m:SetAttribute("Height", hgt * act.k) end
	m:SetAttribute("ScaleFixRule", "scaled")
	stats.scaled += 1
end
local function yardPart(it: any, key: string, id: string, pal: any, yard: any, stats: any): BasePart?
	if not yard or yard.paved then return nil end
	local r = it.rect
	local strip = yard.strip or 0
	local hd = r.hd + strip / 2
	local cx, cz = F.at(r, 0, -strip / 2)
	-- its bottom under the lowest ground over it (the old building's foot at the least)
	local low = it.base
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { 0, 0 } } do
		local x, z = F.at(F.rect(cx, cz, r.ux, r.uz, r.hw, hd), s[1] * r.hw, s[2] * hd)
		local g = C.groundY(x, z)
		if g then low = math.min(low, g) end
	end
	local bottom = low - 0.5
	local p = L.part({ Name = "Yard", Size = V3(r.hw * 2, yard.top - bottom, hd * 2), CFrame = frameOf(F.rect(cx, cz, r.ux, r.uz, 0, 0), (yard.top + bottom) / 2),
		Material = pal.yard.Material, Color = pal.yard.Color, CastShadow = false, Tags = { "PerfNoRoadShadow" }, Parent = landFor(key) })
	p:SetAttribute("ScaleFix", true)
	p:SetAttribute("ScaleFixOf", id)
	p:SetAttribute("MX", true)
	stats.yards += 1
	return p
end
local function dressClone(m: Model, pal: any)
	for _, d in m:GetDescendants() do
		if d:IsA("Light") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.Material ~= MAT.Glass and d.Material ~= MAT.Neon then
			local nm = string.lower(d.Name)
			if string.find(nm, "wall", 1, true) then
				d.Color = pal.wallColour
			elseif string.find(nm, "trim", 1, true) or string.find(nm, "divider", 1, true) or string.find(nm, "cap", 1, true) then
				d.Color = pal.trimColour
			end
		end
	end
end
local function doReplaced(it: any, key: string, stats: any)
	local act = it.act
	local id = newId(key)
	local parent = it.model.Parent :: Instance
	local ride = CS:HasTag(it.model, "RideWall")
	local pal = paletteFor(it, F.seedOf(it.name))
	for _, u in roofThings(it) do
		takeOut(u, key, id)
		stats.roof += 1
	end
	for _, t in act.trees or {} do
		if t.Parent and t.Parent ~= removedRoot() then
			takeOut(t, key, id)
			stats.trees += 1
		end
	end
	takeOut(it.model, key, id)
	local yard = act.yard
	yardPart(it, key, id, pal, yard, stats)
	local foot = if yard and yard.top then yard.top else it.base
	for j, md in act.modules do
		local r = md.rect
		local frame = frameOf(r, foot)
		local name = ("%s_F4%s"):format(it.short, string.char(96 + j))
		do
			local m: Model
			if md.kind == "kit" then
				-- (the city kit's own building: its pivot its foot's middle, its front -Z; scaled by the kit itself)
				local built, info = cityKit().build(kitSpec(md.spec, name))
				m = built
				m.Parent = parent
				m:PivotTo(frame)
				for _, q in m:GetDescendants() do
					if q:IsA("Light") then q:Destroy() end
				end
				if type(info) == "table" and typeof(info.size) == "Vector3" then md.h = info.size.Y end
			elseif md.kind == "prefab" then
				local proto = nil
				for _, p in PREFABS do
					if p.name == md.name then proto = p.proto end
				end
				m = L.realBuilding(proto, frame.Position, frame.LookVector, md.scale or 1, parent, Random.new(F.seedOf(name)), 0.1)
				dressClone(m, pal)
			elseif md.kind == "house" then
				-- (the prototype as it stands is the house at x1)
				m = (HOUSE :: Model):Clone()
				m:PivotTo(CFrame.lookAt(frame.Position, frame.Position + frame.LookVector) * CFrame.new(-HOUSE_OFF))
				local siding = m:FindFirstChild("Color")
				for _, q in (if siding then siding:GetDescendants() else {}) do
					if q:IsA("BasePart") then q.Color = pal.wallColour end
				end
				for _, q in m:GetDescendants() do
					if q:IsA("Light") then q:Destroy() end
				end
				m.Parent = parent
			else
				local s = nil
				for _, x in SUBURB do
					if x.name == md.name then s = x end
				end
				m = s.model:Clone()
				m.WorldPivot = s.frame
				m:PivotTo(frame)
				for _, q in m:GetDescendants() do
					if q:IsA("Light") then q:Destroy() end
				end
				m.Parent = parent
			end
			m.Name = name
			m:SetAttribute("MX", true)
			m:SetAttribute("ScaleFix", true)
			m:SetAttribute("ScaleFixOf", id)
			m:SetAttribute("ScaleFixFor", it.short)
			m:SetAttribute("Style", it.model:GetAttribute("Style") or it.style)
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
			m:SetAttribute("Height", math.floor((md.h or 20) * 10 + 0.5) / 10)
			if it.model:GetAttribute("District") then m:SetAttribute("District", it.model:GetAttribute("District")) end
			if ride then CS:AddTag(m, "RideWall") else CS:RemoveTag(m, "RideWall") end
			stats.made[md.kind] = (stats.made[md.kind] or 0) + 1
		end
	end
	stats.replaced += 1
end
local function doOut(it: any, key: string, stats: any)
	local act = it.act
	local id = newId(key)
	local pal = paletteFor(it, F.seedOf(it.name))
	for _, u in roofThings(it) do
		takeOut(u, key, id)
		stats.roof += 1
	end
	takeOut(it.model, key, id)
	local yard = act.yard
	local paving = yardPart(it, key, id, pal, yard, stats)
	if paving and act.square.car then
		paving.Material = MAT.Asphalt
		paving.Color = RGB(58, 60, 64)
	end
	local top = if yard and yard.top then yard.top else it.base
	local land = landFor(key)
	for _, p in act.square.props do
		local x, z = F.at(it.rect, p.x, p.z)
		local face = flatUnit(V3(-it.rect.uz, 0, it.rect.ux)) -- (v: its back; a bench looks out of the square's front)
		local cf = CFrame.lookAt(V3(x, top, z), V3(x, top, z) - face)
		local made = prop(p.kind, cf, land, pal.yard)
		made:SetAttribute("ScaleFixOf", id)
		made:SetAttribute("MX", true)
		stats.props += 1
	end
	-- (bays only on this file's own paving: never painted on a stop's apron or the sky city's slab, which "undo" would
	-- leave painted)
	it.paintLater = if act.square.car and paving then { paving = paving, top = top } else nil
	stats.out += 1
end

----------------------------------------------------------------------------------------------------------------------------
-- UNDO and CHECK
----------------------------------------------------------------------------------------------------------------------------
local function undoFolder(key: string): string
	local root = folderOf(key)
	local made, scaled, back, away, moved = 0, 0, 0, {}, 0
	local rem = removedRoot()
	-- (the scaled ones first: their old foundations wait in MXRemoved.ScaleFix)
	local found = {}
	for _, f in rem:GetChildren() do
		if f:GetAttribute("ScaleFixFoundation") and f:GetAttribute("ScaleFixFolder") == key then found[f:GetAttribute("ScaleFixOf")] = f end
	end
	for _, d in (if root then root:GetDescendants() else {}) do
		if d:IsA("Model") and d:GetAttribute("ScaleFixWas") ~= nil and d:GetAttribute("ScaleFixFolder") == key then
			local f = d:FindFirstChild("Foundation")
			if f then f:Destroy() end
			d:ScaleTo(d:GetAttribute("ScaleFixWas"))
			d:PivotTo(d:GetAttribute("ScaleFixPivot"))
			local old = found[d:GetAttribute("ScaleFixId")]
			if old then
				old:SetAttribute("ScaleFixOf", nil)
				old:SetAttribute("ScaleFixFolder", nil)
				old:SetAttribute("ScaleFixFoundation", nil)
				old:SetAttribute("MXParent", nil)
				old.Parent = d
			end
			local rect = d:GetAttribute("ScaleFixRect")
			d:SetAttribute("C2Rect", if rect ~= "" then rect else nil)
			local hgt = d:GetAttribute("ScaleFixHeight")
			if typeof(hgt) == "number" and hgt > 0 then d:SetAttribute("Height", hgt) end
			d:SetAttribute("RideFaces", d:GetAttribute("ScaleFixFaces"))
			for _, a in { "ScaleFixWas", "ScaleFixPivot", "ScaleFixRect", "ScaleFixHeight", "ScaleFixFaces", "ScaleFixId", "ScaleFixFolder", "ScaleFixRule" } do d:SetAttribute(a, nil) end
			scaled += 1
		end
	end
	-- the things on roofs that moved with a scaled building
	for _, d in map:GetDescendants() do
		if d:GetAttribute("ScaleFixMoved") ~= nil and d:GetAttribute("ScaleFixFolder") == key then
			local cf = d:GetAttribute("ScaleFixMoved")
			if d:IsA("Model") then d:PivotTo(cf) elseif d:IsA("BasePart") then d.CFrame = cf end
			d:SetAttribute("ScaleFixMoved", nil)
			d:SetAttribute("ScaleFixOf", nil)
			d:SetAttribute("ScaleFixFolder", nil)
			moved += 1
		end
	end
	-- everything made
	local kill = {}
	for _, r in { root, map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("ScaleFix") and map.MXLand.ScaleFix:FindFirstChild(key) } do
		for _, d in (if r then r:GetDescendants() else {}) do
			if d:GetAttribute("ScaleFix") == true and not (d.Parent and d.Parent:GetAttribute("ScaleFix") == true) then table.insert(kill, d) end
		end
	end
	for _, d in kill do
		d:Destroy()
		made += 1
	end
	-- everything taken: put back where it stood (a building whose folder holds its namesake again, laid since by its own
	-- builder, stays away: listed)
	for _, d in rem:GetChildren() do
		if d:GetAttribute("ScaleFixFolder") == key and not d:GetAttribute("ScaleFixFoundation") then
			local path = d:GetAttribute("MXParent")
			local parent: Instance? = game
			for _, seg in string.split(tostring(path), ".") do parent = parent and parent:FindFirstChild(seg) end
			local twin = parent and parent:FindFirstChild(d.Name)
			if not parent or (twin and twin:IsA("Model") and d:IsA("Model") and not twin:GetAttribute("ScaleFix")
				and (twin:GetPivot().Position - (d :: Model):GetPivot().Position).Magnitude < 2) then
				table.insert(away, d.Name)
			else
				d:SetAttribute("ScaleFixOf", nil)
				d:SetAttribute("ScaleFixFolder", nil)
				C.putBack(d)
				back += 1
			end
		end
	end
	local lf = map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("ScaleFix")
	local kf = lf and lf:FindFirstChild(key)
	if kf and #kf:GetChildren() == 0 then kf:Destroy() end
	if lf and #lf:GetChildren() == 0 then lf:Destroy() end
	return ("%s: %s scaled back, %s made gone, %s put back, %s roof things back%s"):format(key, n0(scaled), n0(made), n0(back), n0(moved),
		if #away > 0 then ("; %s stay in MXRemoved.ScaleFix (their folder holds them again): %s"):format(n0(#away), table.concat(away, ", ")) else "")
end

local function checkFolder(key: string): string
	local root = folderOf(key)
	if not root then return key .. ": the folder is not there" end
	local lines = {}
	local n, under, doorLow, made, scaledN, overlaps, floats, sinks = 0, 0, 0, 0, 0, 0, 0, 0
	local kept = 0
	local worstFloat, worstSink = 0, 0
	local parts, lights = partsOf(root)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.IgnoreWater = true
	local function look(fmt: string, ...)
		if #lines < 40 then table.insert(lines, "  LOOK: " .. string.format(fmt, ...)) end
	end
	local all = {}
	local function walk(x: Instance)
		for _, c in x:GetChildren() do
			if c:IsA("Model") and (kindOf(c) or c:GetAttribute("ScaleFix")) then table.insert(all, c) elseif c:IsA("Folder") then walk(c) end
		end
	end
	walk(root)
	local yardsOf = {}
	local lf = map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("ScaleFix") and map.MXLand.ScaleFix:FindFirstChild(key)
	for _, y in (if lf then lf:GetChildren() else {}) do
		if y:IsA("BasePart") and y.Name == "Yard" then table.insert(yardsOf, y) end
	end
	for i, m in all do
		n += 1
		if m:GetAttribute("ScaleFix") then made += 1 end
		if m:GetAttribute("ScaleFixWas") then scaledN += 1 end
		local k = kindOf(m)
		local cf, size = m:GetBoundingBox()
		local base = m:GetPivot().Position.Y
		if k then
			local s = m:GetScale() / (if k == "House" then HOUSE_SCALE else 1)
			local door = doorOf(m, s)
			local least = F.LEAST[k]
			if door then least = math.max(least, F.DOOR_MIN / door) end
			if s < math.min(least, 1) - 1e-3 then
				if k == "House" and F.KEEP_COORD_HOUSES and m:GetAttribute("HouseScaleWas") ~= nil then
					kept += 1
				else
					under += 1
					look("%s %s at x%.3f (least x%.3f)", m.Name, k, s, least)
				end
			end
			if door and door * s < F.DOOR_MIN - 0.01 then doorLow += 1 end
		else
			-- (a city-kit building or a suburbs' house of F4's: its shortest door-named part of 2+ studs as it stands; the kit's
			-- door is 7.5 x its scale)
			local door = nil
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and string.find(string.lower(d.Name), "door", 1, true) then
					local h = math.abs(d.CFrame.UpVector.Y) * d.Size.Y + math.abs(d.CFrame.RightVector.Y) * d.Size.X + math.abs(d.CFrame.LookVector.Y) * d.Size.Z
					if h >= 2 and (door == nil or h < door) then door = h end
				end
			end
			if door and door < F.DOOR_MIN - 0.01 then
				doorLow += 1
				look("%s door %s", m.Name, n1(door))
			end
		end
		-- rays down over its footprint (less 1): what they meet first under 30 over its foot, but itself and its yard
		local u = flatUnit(cf.RightVector)
		local r = F.rect(cf.Position.X, cf.Position.Z, u.X, u.Z, math.max(0.5, size.X / 2 - 1), math.max(0.5, size.Z / 2 - 1))
		local ex = { m, workspace.Terrain }
		for _, y in yardsOf do table.insert(ex, y) end
		rp.FilterDescendantsInstances = ex
		local hitWhat = nil
		for a = -1, 1, 0.5 do
			for b = -1, 1, 0.5 do
				local x, z = F.at(r, a * r.hw, b * r.hd)
				local hit = workspace:Raycast(V3(x, base + math.min(size.Y, 30), z), V3(0, -(math.min(size.Y, 30) + 2.5), 0), rp)
				if hit then
					-- (a road or a sidewalk under it at any height; anything else only over its foot: what it stands on,
					-- an apron, a paving, a podium's roof, is its ground)
					local o = obstacleOf(hit.Instance :: BasePart)
					if o.cls == "road" or o.cls == "walk" or hit.Position.Y > base + 0.3 then
						hitWhat = o.cls .. " " .. o.name
					end
				end
				if hitWhat then break end
			end
			if hitWhat then break end
		end
		if hitWhat then
			overlaps += 1
			look("%s meets %s", m.Name, hitWhat)
		end
		-- its foot against the ground under it (rays from 3 over its lowest point, the building itself left out)
		local foot = cf.Position.Y - size.Y / 2
		rp.FilterDescendantsInstances = { m }
		local maxGap, maxSink = -math.huge, -math.huge
		for a = -1, 1 do
			for b = -1, 1 do
				local x, z = F.at(r, a * r.hw, b * r.hd)
				local hit = workspace:Raycast(V3(x, foot + 3, z), V3(0, -12, 0), rp)
				if hit then
					maxGap = math.max(maxGap, foot - hit.Position.Y)
					maxSink = math.max(maxSink, hit.Position.Y - base)
				end
			end
		end
		if maxGap > 0.3 then
			floats += 1
			worstFloat = math.max(worstFloat, maxGap)
			look("%s floats %s over the ground", m.Name, n1(maxGap))
		end
		if maxSink > 0.6 then
			sinks += 1
			worstSink = math.max(worstSink, maxSink)
			look("%s sunk %s", m.Name, n1(maxSink))
		end
		if i % 25 == 0 then task.wait() end
	end
	-- the yards and squares: rays over each yard meet no road or building
	local yardBad = 0
	for _, y in yardsOf do
		rp.FilterDescendantsInstances = { y, workspace.Terrain }
		local u = flatUnit(y.CFrame.RightVector)
		local r = F.rect(y.Position.X, y.Position.Z, u.X, u.Z, y.Size.X / 2 - 0.5, y.Size.Z / 2 - 0.5)
		for a = -1, 1, 0.5 do
			for b = -1, 1, 0.5 do
				local x, z = F.at(r, a * r.hw, b * r.hd)
				local hit = workspace:Raycast(V3(x, y.Position.Y + y.Size.Y / 2 + 0.25, z), V3(0, -(y.Size.Y + 1), 0), rp)
				if hit and (obstacleOf(hit.Instance :: BasePart).cls == "road") then yardBad += 1 end
			end
		end
	end
	local made2 = 0
	for _, x in (if lf then lf:GetChildren() else {}) do
		if x:GetAttribute("ScaleFix") then made2 += 1 end
	end
	table.insert(lines, 1, ("%s: %s buildings (%s made by F4, %s scaled by F4), %s under the rule (and %s of the coordinator's houses left as they stand), %s doors under 6.2 (or a part-built door not 7.5 .. 8.1); overlaps %s; floating over 0.3: %s (worst %s), sunk over 0.6: %s (worst %s); yards %s, yard points over a road %s, things in MXLand.ScaleFix.%s %s; folder %s parts, %s lights")
		:format(key, n0(n), n0(made), n0(scaledN), n0(under), n0(kept), n0(doorLow), n0(overlaps), n0(floats), n1(worstFloat), n0(sinks), n1(worstSink), n0(#yardsOf), n0(yardBad), key,
			n0(made2), n0(parts), n0(lights)))
	return table.concat(lines, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- THE RUN (in the background: poll _G.MX_ScaleFix)
----------------------------------------------------------------------------------------------------------------------------
local function areaOf(items: { any }): any
	local a = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	for _, it in items do
		a.x0, a.x1 = math.min(a.x0, it.rect.cx), math.max(a.x1, it.rect.cx)
		a.z0, a.z1 = math.min(a.z0, it.rect.cz), math.max(a.z1, it.rect.cz)
	end
	return a
end
local function runFolder(key: string)
	state.stage = key .. ": planning"
	local root = folderOf(key)
	if not root then
		say("%s: the folder is not there (Map.%s): nothing to do", key, table.concat(FOLDERS[key].path, "."))
		return
	end
	local p0, l0 = partsOf(root)
	-- the budget over the folder's area (from its buildings now)
	local pre = {}
	for _, m in buildingsIn(key) do
		local it = itemOf(m, key)
		if it then table.insert(pre, it) end
	end
	if #pre == 0 then
		say("%s: no catalogue building or house in it", key)
		return
	end
	local dens = densityFor(areaOf(pre))
	local mostP0, mostL0 = dens.most()
	local items = planOf(key, dens)
	local tally = { right = 0, scaled = 0, replaced = 0, out = 0 }
	local moves = { inPlace = 0, back = 0, along = 0 }
	local whyN, kinds, kindsOut = {}, {}, {}
	local dp, dl, treesN = 0, 0, 0
	local whole, single, low, budgetOut = 0, 0, 0, 0
	for _, it in items do
		local a = it.act
		tally[a.what] += 1
		if a.what == "scaled" then
			if a.a == 0 and a.b == 0 then moves.inPlace += 1 elseif a.a == 0 then moves.back += 1 else moves.along += 1 end
			treesN += #(a.trees or {})
		elseif a.what == "replaced" or a.what == "out" then
			local w = string.match(it.why or "?", "^(%S+)") or "?"
			whyN[w] = (whyN[w] or 0) + 1
			dp += a.dp
			dl += a.dl
			if a.what == "replaced" then
				if a.low then low += 1 elseif a.whole then whole += 1 else single += 1 end
			elseif string.find(tostring(it.why2), "budget", 1, true) then
				budgetOut += 1
			end
			if a.what == "replaced" then
				local names = {}
				for _, md in a.modules do table.insert(names, md.kind .. (if md.name then "(" .. md.name .. ")" else "")) end
				local k = table.concat(names, "+")
				kinds[k] = (kinds[k] or 0) + 1
			else
				local k = if a.square.car then "car park" else "square"
				kindsOut[k] = (kindsOut[k] or 0) + 1
			end
		end
	end
	local function list(t: { [string]: number }): string
		local o = {}
		for k, v in t do table.insert(o, k .. " " .. v) end
		table.sort(o)
		return if #o == 0 then "none" else table.concat(o, ", ")
	end
	local mostP1, mostL1 = dens.most()
	say("%s: %s buildings judged: %s right, %s scaled (%s in place, %s slid back, %s slid along too; %s kerb / roadside trees taken), %s replaced, %s taken out",
		key, n0(#items), n0(tally.right), n0(tally.scaled), n0(moves.inPlace), n0(moves.back), n0(moves.along), n0(treesN), n0(tally.replaced), n0(tally.out))
	say("  rule 1 refused by (first place tried): %s", list(whyN))
	say("  replaced by: %s", list(kinds))
	say("  the part budget: %s lots their whole plan, %s one building (their first), %s one building at the least storeys, %s taken out for it",
		n0(whole), n0(single), n0(low), n0(budgetOut))
	say("  taken out as: %s", list(kindsOut))
	say("  parts %s -> about %s (%+d), lights %s -> %s; the most within 1,024 over its area: %s parts / %s lights -> %s / %s", n0(p0), n0(p0 + dp), math.floor(dp), n0(l0), n0(l0 + dl),
		n0(mostP0), n0(mostL0), n0(mostP1), n0(mostL1))
	local kept = 0
	for _, it in items do
		if it.note then kept += 1 end
	end
	if kept > 0 then say("  left as they stand: %s of the coordinator's houses (F.KEEP_COORD_HOUSES)", n0(kept)) end
	if mode == "dry" then
		-- (every building's plan in _G.MX_ScaleFix.lines[folder]; the first 25 here)
		local lines = {}
		for _, it in items do
			if it.act.what ~= "right" then
				local a = it.act
				local what = a.what
				if a.what == "scaled" then
					what = ("scaled x%.3f -> x%.3f, slid %s along, %s back"):format(it.scale, it.target, n0(a.a), n0(a.b))
				elseif a.what == "replaced" then
					local names = {}
					for _, md in a.modules do
						if md.kind == "kit" then
							table.insert(names, ("kit %s %s storeys %sx%s x%.2f (%s parts)"):format(md.spec.look, n0(md.spec.storeys), n1(md.spec.w), n1(md.spec.d), md.spec.scale,
								n0(md.parts or 0)))
						else
							table.insert(names, ("%s %sx%s"):format(md.kind .. (if md.name then " " .. md.name else ""), n0(md.w), n0(md.d)))
						end
					end
					what = "replaced by " .. table.concat(names, " + ") .. ("; rule 1: %s"):format(tostring(it.why))
				else
					what = (if a.square.car then "taken out: a car park" else "taken out: a square") .. ("; rule 1: %s; rule 2: %s"):format(tostring(it.why), tostring(it.why2))
				end
				table.insert(lines, ("    %s (%s x%.3f): %s"):format(it.short, it.kind, it.scale, what))
			end
		end
		state.lines[key] = lines
		for i = 1, math.min(25, #lines) do table.insert(out, lines[i]) end
		if #lines > 25 then say("    ... %s more: _G.MX_ScaleFix.lines[\"%s\"]", n0(#lines - 25), key) end
		return
	end
	-- apply
	state.stage = key .. ": applying"
	C.waypoint("Before F4 scale fix " .. key)
	local stats = { scaled = 0, replaced = 0, out = 0, trees = 0, roof = 0, yards = 0, props = 0, made = {} }
	local paint = {}
	for i, it in items do
		state.done = i
		local ok, err = pcall(function()
			if it.act.what == "scaled" then
				doScaled(it, key, stats)
			elseif it.act.what == "replaced" then
				doReplaced(it, key, stats)
			elseif it.act.what == "out" then
				doOut(it, key, stats)
				if it.paintLater then table.insert(paint, { it = it, p = it.paintLater }) end
			end
		end)
		if not ok then say("  FAILED %s: %s", it.short, tostring(err)) end
		if i % 10 == 0 then task.wait() end
	end
	-- (a car park's bays painted on its paving: a ray sees a new part only a frame later)
	task.wait()
	for _, x in paint do
		for _, b in x.it.act.square.bays do
			local ax, az = F.at(x.it.rect, b[1], b[2])
			local bx, bz = F.at(x.it.rect, b[3], b[4])
			L.paintLine(V3(ax, x.p.top + 0.05, az), V3(bx, x.p.top + 0.05, bz), 0.5, L.C.LineWhite, { up = UP })
		end
	end
	C.waypoint("F4 scale fix " .. key)
	local p1, l1 = partsOf(root)
	local lf = landFor(key)
	local lp, ll = partsOf(lf)
	say("  APPLIED: %s scaled, %s replaced (%s), %s taken out; %s trees taken, %s roof things moved or taken; %s yards, %s props; folder parts %s -> %s, lights %s -> %s; Map.MXLand.ScaleFix.%s %s parts, %s lights",
		n0(stats.scaled), n0(stats.replaced), list(stats.made), n0(stats.out), n0(stats.trees), n0(stats.roof), n0(stats.yards), n0(stats.props), n0(p0), n0(p1), n0(l0), n0(l1), key, n0(lp), n0(ll))
end

task.spawn(function()
	local ok, err = pcall(function()
		for _, key in keys do
			if mode == "undo" then
				C.waypoint("Before F4 scale fix " .. key .. " (undo)")
				say("%s", undoFolder(key))
				C.waypoint("F4 scale fix " .. key .. " (undo)")
			elseif mode == "check" then
				state.stage = key .. ": checking"
				say("%s", checkFolder(key))
			else
				runFolder(key)
			end
			memo = {}
		end
	end)
	if not ok then state.err = tostring(err) end
	state.report = (if mode == "dry" then "DRY RUN (nothing written)\n" else "") .. table.concat(out, "\n")
	state.finished = true
	state.stage = "finished"
end)
return ("F4 %s started for %s; poll _G.MX_ScaleFix"):format(mode, table.concat(keys, ", "))
