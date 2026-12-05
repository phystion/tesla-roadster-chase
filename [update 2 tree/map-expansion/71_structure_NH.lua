-- map-expansion/71_structure_NH.lua (contract Z1, 2026-11-22: contracts/Z_city_structure.md, Z1 = NEON HARBOR): everything of
-- Neon Harbor's new structure that is not a road. The roads are chains of layouts/west.lua (its block "CONTRACT Z1"), laid by
-- the standing builders; this builds round them, from the same layout's W.Z1 (one source: tools/z1_check.py checks it
-- offline). Region "west" only (_G.MX_REGION = "west"). The run order and the undo order: reports/Z1.md.
--   "dry"        what "clear" and "apply" would do: the fill buildings, trees and lamps in the way, the sidewalk pieces and
--                ring barrier pieces to cut, anything else in the way (never moved: listed), the catalogue building each
--                lot gets (the same pick "apply" makes); parts and lights within 1,024 of each Z1 spot now. Nothing written.
--   "clear"      BEFORE 40_roads lays the new chains and before build/map/sliproads.lua runs: the fill buildings, kerb palms,
--                roadside trees and road lamps the new roads and places need gone are MOVED to ServerStorage.MXRemoved.
--                StructNH (attribute MXParent: where each stood); every Sidewalk piece a new deck or a cut paving crosses
--                is cut (the piece moved there too, its kept lengths laid again beside it as copies with attribute Z1Cut);
--                the ring road's inner barrier is opened at the Harbor Line's two junctions (Z1.mouths: the piece moved,
--                its kept lengths laid again) so the slip-road builder's nose fills the opening as at every link; the lit
--                fill buildings of Z1.swaps put away. Running it again moves only what is still in the way.
--   "apply"      AFTER 40_roads ("apply", "MXWestZ"), 60_world "net" / "slip", the slip roads and 45_signals: the Harbor
--                Line's bents and its decks' shadows; sidewalks along the crescents and courts (Z1.walks); the pavings
--                (Z1.pavings); the buildings (Z1.lots "building": the game's own catalogue, the City Building Pack and the
--                Modular Kit, by L.realBuilding, each with no light, dressed in its district's colours); the podium, the
--                parking deck, the warehouses, the reservoir (made of parts); the landmarks (the clock tower, the market
--                arch, the mast, the crane, the harbor light); the props (trees, benches, market and fish stalls, crates,
--                water tanks: each a breakable unit); an unlit building in each swapped one's footprint; the stop signs at
--                the circus (city2/45_signals.lua on the new chains). In the background: poll _G.MX_Struct.
--                Owns Map.MXBuildings.StructNH (every solid building: 80_ridewalls.lua's MORE list needs it) and
--                Map.MXLand.StructNH, SignalsNHZ, StopSignsNHZ. Re-running "apply" replaces them.
--   "check"      read only, after "apply": nothing of this builder in a lane or on a sidewalk, no terrain at or over a new
--                deck, 16+ clear under the Harbor Line over the links, the quest people under the open sky on their
--                sidewalk, the props tagged, parts and lights within 1,024 of a grid of points over the city (the most).
--   "undo"       this builder's folders gone, the cut copies gone, everything in ServerStorage.MXRemoved.StructNH put back
--                where it stood, the Harbor Line's decks back to no shadow. The roads stay: "roads-undo" after it.
--   "roads-undo" Map.Roads.MXWestZ (the new chains, one folder) gone; then 60_world "net" and "slip" with the layout as it
--                stood (pre/Z1/layouts/west.lua), build/map/sliproads.lua, 45_signals "apply".
-- Nothing here touches 57_fill.lua's folders but by moving their children (undo puts them back); never re-run 57_fill
-- "apply" / "trees" for NH or 50_sidewalks for the west after "clear" without "undo" first.
local C, mode = ...
assert(C.region == "west", "71_structure_NH.lua builds Neon Harbor: _G.MX_REGION = \"west\" first")
local MODES = { dry = true, clear = true, apply = true, check = true, undo = true, ["roads-undo"] = true }
assert(MODES[mode], "mode: dry | clear | apply | check | undo | roads-undo")
local W = C.world()
local Z = assert(W.Z1, "this west layout has no contract Z1 block")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "StructNH"
local CUT = "Z1Cut"
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function n0(v: number): string
	return string.format("%.0f", v)
end

----------------------------------------------------------------------------------------------------------------------------
-- FLAT GEOMETRY (Vector3 with Y 0): convex polygons, distances, the separating-axis test
----------------------------------------------------------------------------------------------------------------------------
local function rectPoly(cx: number, cz: number, ux: number, uz: number, hw: number, hd: number): { Vector3 }
	local o = {}
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		table.insert(o, V3(cx + ux * hw * s[1] - uz * hd * s[2], 0, cz + uz * hw * s[1] + ux * hd * s[2]))
	end
	return o
end
local function circlePoly(cx: number, cz: number, r: number, n: number): { Vector3 }
	local o = {}
	for k = 0, n - 1 do
		local a = 2 * math.pi * k / n
		table.insert(o, V3(cx + r * math.cos(a), 0, cz + r * math.sin(a)))
	end
	return o
end
local function sat(a: { Vector3 }, b: { Vector3 }, gap: number): boolean
	for _, poly in { a, b } do
		for i = 1, #poly do
			local p, q = poly[i], poly[i % #poly + 1]
			local nx, nz = -(q.Z - p.Z), q.X - p.X
			local l = math.sqrt(nx * nx + nz * nz)
			if l > 1e-9 then
				nx, nz = nx / l, nz / l
				local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
				for _, v in a do
					local s = v.X * nx + v.Z * nz
					amin, amax = math.min(amin, s), math.max(amax, s)
				end
				for _, v in b do
					local s = v.X * nx + v.Z * nz
					bmin, bmax = math.min(bmin, s), math.max(bmax, s)
				end
				if amax + gap <= bmin or bmax + gap <= amin then return false end
			end
		end
	end
	return true
end
local function segDist(p: Vector3, a: Vector3, b: Vector3): number
	local d = b - a
	local l2 = d.X * d.X + d.Z * d.Z
	local u = if l2 > 0 then math.clamp(((p.X - a.X) * d.X + (p.Z - a.Z) * d.Z) / l2, 0, 1) else 0
	return math.sqrt((a.X + d.X * u - p.X) ^ 2 + (a.Z + d.Z * u - p.Z) ^ 2)
end
local function polyDist(p: Vector3, poly: { Vector3 }): number
	local area = 0
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		area += a.X * b.Z - b.X * a.Z
	end
	local o = if area >= 0 then 1 else -1
	local inside, best = true, math.huge
	for i = 1, #poly do
		local a, b = poly[i], poly[i % #poly + 1]
		if o * ((b.X - a.X) * (p.Z - a.Z) - (b.Z - a.Z) * (p.X - a.X)) < 0 then inside = false end
		best = math.min(best, segDist(p, a, b))
	end
	return if inside then 0 else best
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
-- a part's footprint: the hull of its box's eight corners, flat
local function partPoly(p: BasePart): { Vector3 }
	local s = p.Size / 2
	local pts = {}
	for _, a in { -1, 1 } do
		for _, b in { -1, 1 } do
			for _, c in { -1, 1 } do
				table.insert(pts, flat(p.CFrame:PointToWorldSpace(V3(s.X * a, s.Y * b, s.Z * c))))
			end
		end
	end
	table.sort(pts, function(u, v) return if u.X ~= v.X then u.X < v.X else u.Z < v.Z end)
	local function cross(o: Vector3, a: Vector3, b: Vector3): number
		return (a.X - o.X) * (b.Z - o.Z) - (a.Z - o.Z) * (b.X - o.X)
	end
	local lo, hi = {}, {}
	for _, q in pts do
		while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], q) <= 0 do table.remove(lo) end
		table.insert(lo, q)
	end
	for i = #pts, 1, -1 do
		local q = pts[i]
		while #hi >= 2 and cross(hi[#hi - 1], hi[#hi], q) <= 0 do table.remove(hi) end
		table.insert(hi, q)
	end
	table.remove(lo)
	table.remove(hi)
	for _, q in hi do table.insert(lo, q) end
	return lo
end
-- polygons with their flat boxes, to pick the near ones fast
local function boxed(poly: { Vector3 }): any
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, v in poly do x0, x1, z0, z1 = math.min(x0, v.X), math.max(x1, v.X), math.min(z0, v.Z), math.max(z1, v.Z) end
	return { poly = poly, x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end
local function near(list: { any }, x0: number, x1: number, z0: number, z1: number, pad: number): { { Vector3 } }
	local o = {}
	for _, b in list do
		if b.x1 >= x0 - pad and b.x0 <= x1 + pad and b.z1 >= z0 - pad and b.z0 <= z1 + pad then table.insert(o, b.poly) end
	end
	return o
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT THE LAYOUT SAYS: the new decks (each segment's quad, the courts' and piers' end pads), the standing decks, and every
-- place's footprint
----------------------------------------------------------------------------------------------------------------------------
local chainBy = {}
for _, ch in W.Chains do chainBy[ch.name] = ch end
local DECKS = {} -- { name, poly }
local DECK_OF = {} -- name -> { pts, secs, quads }
for _, n in Z.chains do
	local ch = chainBy[n]
	local pts, secs, quads = Z.deckOf(ch)
	DECK_OF[n] = { pts = pts, secs = secs, quads = quads }
	for _, q in quads do table.insert(DECKS, { name = n, poly = q }) end
	if ch.endPad then
		local e = pts[#pts]
		table.insert(DECKS, { name = n, poly = circlePoly(e.X, e.Z, ch.endPad, 16) })
	end
end
local STANDING = {} -- the standing decks' quads, boxed
for c = 1, Z.standing do
	local _, _, quads = Z.deckOf(W.Chains[c])
	for _, q in quads do table.insert(STANDING, boxed(q)) end
end
local ALLDECKS = table.clone(STANDING) -- the standing and the new, boxed
for _, d in DECKS do table.insert(ALLDECKS, boxed(d.poly)) end
-- the top of a new deck at (x, z) (its segment's centre line height there), nil off it
local function deckTop(name: string, x: number, z: number): number?
	local d = DECK_OF[name]
	local p = V3(x, 0, z)
	for i, q in d.quads do
		if Z.inQuad(q, p, -0.05) then
			local a, b = d.secs[i], d.secs[i + 1]
			local ab = b.c - a.c
			local u = math.clamp((p - a.c):Dot(ab) / math.max(1e-9, ab:Dot(ab)), 0, 1)
			return a.y + (b.y - a.y) * u
		end
	end
	return nil
end
local PLACES = {} -- { id, kind, poly }
for _, lot in Z.lots do
	local r = if lot.recipe == "reservoir" then { lot.cx, lot.cz, 1, 0, lot.hw, lot.hd } else { lot.cx, lot.cz, lot.ux, lot.uz, lot.hw, lot.hd }
	table.insert(PLACES, { id = lot.id, kind = lot.recipe, poly = rectPoly(r[1], r[2], r[3], r[4], r[5], r[6]) })
	local rp = lot.ramp
	if rp then
		local x0, x1 = math.min(rp.x0, rp.x1), math.max(rp.x0, rp.x1)
		table.insert(PLACES, { id = lot.id .. "Ramp", kind = "ramp", poly = rectPoly((x0 + x1) / 2, rp.z, 1, 0, (x1 - x0) / 2, rp.width / 2) })
	end
end
for _, p in Z.pavings do
	table.insert(PLACES, { id = p.id, kind = if p.cut then "paving-cut" else "paving", poly = rectPoly(p.cx, p.cz, p.ux, p.uz, p.hw, p.hd), paving = p })
end
for _, lm in Z.landmarks do
	if lm.kind == "arch" then
		for _, e in { -1, 1 } do
			table.insert(PLACES, { id = lm.id, kind = "landmark", poly = rectPoly(lm.x, lm.z + e * lm.span / 2, 1, 0, 2, 2) })
		end
	elseif lm.kind == "lighthouse" then
		table.insert(PLACES, { id = lm.id, kind = "landmark", poly = circlePoly(lm.x, lm.z, 10, 12) })
	else
		local h = ({ clocktower = { 13, 13 }, mast = { 6, 6 }, crane = { 12, 16 } })[lm.kind]
		table.insert(PLACES, { id = lm.id, kind = "landmark", poly = rectPoly(lm.x, lm.z, 1, 0, h[1], h[2]) })
	end
end
for _, b in Z.bents do table.insert(PLACES, { id = "Bent", kind = "bent", poly = rectPoly(b.x, b.z, 1, 0, 4, 4) }) end
for _, pr in Z.props do
	if pr.kind == "trees" or pr.kind == "benches" or pr.kind == "stalls" or pr.kind == "crates" then
		local r = ({ trees = 3, benches = 3, stalls = 5, crates = 4 })[pr.kind]
		for _, q in pr.list do table.insert(PLACES, { id = pr.id, kind = pr.kind, poly = circlePoly(q.x, q.z, r, 8) }) end
	end
end
local function nearDeck(p: Vector3): (number, string?)
	local best, who = math.huge, nil
	for _, d in DECKS do
		local v = polyDist(p, d.poly)
		if v < best then best, who = v, d.name end
	end
	return best, who
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT STANDS IN THE WAY (planned; "clear" acts on it). The same rules as tools/z1_check.py's section E.
----------------------------------------------------------------------------------------------------------------------------
local function rectOfModel(m: Instance): { Vector3 }?
	local s = m:GetAttribute("C2Rect")
	if typeof(s) ~= "string" then return nil end
	local t = string.split(s, ",")
	return rectPoly(tonumber(t[1]) :: number, tonumber(t[2]) :: number, tonumber(t[3]) :: number, tonumber(t[4]) :: number, tonumber(t[5]) :: number, tonumber(t[6]) :: number)
end
local function basePos(m: Instance): Vector3?
	local b = m:GetAttribute("Base")
	if typeof(b) == "Vector3" then return b end
	if m:IsA("Model") then
		local trunk = m:FindFirstChild("Trunk")
		if trunk and trunk:IsA("BasePart") then return trunk.Position end
		return m:GetPivot().Position
	end
	if m:IsA("BasePart") then return m.Position end
	return nil
end
local SWAP = {}
for _, n in Z.swaps or {} do SWAP[n] = true end
local function plan(): any
	local P = { fill = {}, swaps = {}, trees = {}, lamps = {}, sidewalks = {}, barriers = {}, flags = {} }
	local fill = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild("FillNH")
	for _, m in (if fill then fill:GetChildren() else {}) do
		local poly = rectOfModel(m)
		if not poly then continue end
		if SWAP[m.Name] then
			table.insert(P.swaps, m)
			continue
		end
		local why
		for _, d in DECKS do
			if sat(poly, d.poly, 8) then
				why = "road " .. d.name
				break
			end
		end
		if not why then
			for _, pl in PLACES do
				if pl.kind ~= "bent" and sat(poly, pl.poly, if pl.kind == "landmark" then 4 else 6) then
					why = pl.kind .. " " .. pl.id
					break
				end
			end
		end
		if why then table.insert(P.fill, { inst = m, why = why }) end
	end
	local land = map:FindFirstChild("MXLand")
	for _, fname in { "PalmsNH", "Roadsidewest" } do
		local f = land and land:FindFirstChild(fname)
		for _, t in (if f then f:GetChildren() else {}) do
			local b = basePos(t)
			if not b then continue end
			local p = flat(b)
			local d = nearDeck(p)
			local why = if d < 6 then "road" else nil
			if not why then
				for _, pl in PLACES do
					if polyDist(p, pl.poly) < (if pl.kind == "trees" then 6 else 4) then
						why = pl.kind .. " " .. pl.id
						break
					end
				end
			end
			if why then table.insert(P.trees, { inst = t, why = why }) end
		end
	end
	local roads = map.Roads:FindFirstChild("MXWest")
	for _, m in (if roads then roads:GetDescendants() else {}) do
		if m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp" or m.Name == "DeckLamp") then
			local pole = m:FindFirstChild("Pole")
			if not (pole and pole:IsA("BasePart")) then continue end
			local p = flat(pole.Position)
			local top = pole.Position.Y + pole.Size.X / 2
			local d, who = nearDeck(p)
			local why
			if d < 3 then
				local y = if who then deckTop(who, p.X, p.Z) else nil
				-- under the Harbor Line: it stays when the deck's underside clears its head by 1
				if not (who == "ZHarborLine" and y and y - 2 >= top + 1) then why = "road " .. tostring(who) end
			else
				for _, pl in PLACES do
					if polyDist(p, pl.poly) < 2 then
						why = pl.kind .. " " .. pl.id
						break
					end
				end
			end
			if why then table.insert(P.lamps, { inst = m, why = why }) end
		end
	end
	-- sidewalk pieces a new deck or a cut paving crosses
	local cutters = {}
	for _, d in DECKS do table.insert(cutters, d.poly) end
	for _, pl in PLACES do
		if pl.kind == "paving-cut" then table.insert(cutters, pl.poly) end
	end
	local walks = land and land:FindFirstChild("SidewalksNH")
	for _, s in (if walks then walks:GetChildren() else {}) do
		if s:IsA("BasePart") and s.Name == "Sidewalk" and not s:GetAttribute(CUT) then
			local poly = partPoly(s)
			for _, c in cutters do
				if sat(poly, c, 0.25) then
					table.insert(P.sidewalks, s)
					break
				end
			end
		end
	end
	P.cutters = cutters
	-- the ring's inner barrier at the Harbor Line's junctions: every piece the opening (the mouth's half either way along
	-- the ring) reaches
	local ringF = roads and roads:FindFirstChild("WRing")
	local ring = chainBy.WRing
	for _, mo in Z.mouths do
		local J = ring.pts[mo.i]
		local prev, nxt = ring.pts[mo.i - 1] or ring.pts[#ring.pts - 1], ring.pts[mo.i + 1]
		local t = flat(nxt - prev).Unit
		local r = V3(-t.Z, 0, t.X)
		for _, p in (if ringF then ringF:GetChildren() else {}) do
			if p:IsA("BasePart") and p.Name == "Barrier" and not p:GetAttribute(CUT) then
				local rel = flat(p.Position) - flat(J)
				local lateral = rel:Dot(r) * mo.side
				if lateral > 0 and lateral < ring.width / 2 + 4 and math.abs(rel:Dot(t)) < p.Size.Z / 2 + mo.half then
					table.insert(P.barriers, { inst = p, J = flat(J), t = t, half = mo.half })
				end
			end
		end
	end
	-- anything else under Map in a new deck's footprint (listed, never moved)
	local skip = { map:FindFirstChild("Roads"), walks, fill, land and land:FindFirstChild("PalmsNH"), land and land:FindFirstChild("Roadsidewest"),
		land and land:FindFirstChild(NAME), map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME),
		land and land:FindFirstChild("SignalsNH"), land and land:FindFirstChild("StopSignsNH"), land and land:FindFirstChild("SignalsNHZ"),
		land and land:FindFirstChild("StopSignsNHZ") }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local ex = {}
	for _, s in skip do
		if s then table.insert(ex, s) end
	end
	op.FilterDescendantsInstances = ex
	local seen = {}
	for _, d in DECKS do
		local b = boxed(d.poly)
		local box = V3(b.x1 - b.x0, 40, b.z1 - b.z0)
		for _, p in workspace:GetPartBoundsInBox(CFrame.new((b.x0 + b.x1) / 2, 18, (b.z0 + b.z1) / 2), box, op) do
			if not seen[p] and p:IsDescendantOf(map) and not p:IsA("Terrain") then
				seen[p] = true
				if polyDist(flat(p.Position), d.poly) < 1 then table.insert(P.flags, p:GetFullName() .. " (" .. d.name .. ")") end
			end
		end
	end
	-- the signals and stop signs: never moved by this builder (45_signals' own); any in a deck or a place is a FLAG
	for _, fname in { "SignalsNH", "StopSignsNH" } do
		local f = land and land:FindFirstChild(fname)
		for _, m in (if f then f:GetChildren() else {}) do
			local b = basePos(m)
			if b then
				local p = flat(b)
				if nearDeck(p) < 1.5 then table.insert(P.flags, m:GetFullName() .. " (a new deck)") end
				for _, pl in PLACES do
					if pl.kind ~= "bent" and polyDist(p, pl.poly) < 1.5 then table.insert(P.flags, m:GetFullName() .. " (" .. pl.id .. ")") end
				end
			end
		end
	end
	return P
end

----------------------------------------------------------------------------------------------------------------------------
-- CUTTING a box part along a local axis: its kept lengths (1+ long, each ending 0.25+ short of what it must clear) laid
-- again as copies beside it (attribute Z1Cut), the part itself taken out (the slip-road builder's way with a barrier)
----------------------------------------------------------------------------------------------------------------------------
local function cutPart(part: BasePart, axis: string, inside: (Vector3) -> boolean): number
	local len = if axis == "X" then part.Size.X else part.Size.Z
	local n = math.max(2, math.ceil(len / 0.5))
	local runs, start, last = {}, nil, nil
	for i = 0, n do
		local t = -len / 2 + len * i / n
		local w = (part.CFrame * CFrame.new(if axis == "X" then t else 0, 0, if axis == "Z" then t else 0)).Position
		if inside(w) then
			if start and last then table.insert(runs, { start, last }) end
			start = nil
		else
			if not start then start = t end
			last = t
		end
	end
	if start and last then table.insert(runs, { start, last }) end
	local laid = 0
	for _, r in runs do
		local l = r[2] - r[1]
		if l >= 1 then
			local c = part:Clone()
			for _, ch in c:GetChildren() do ch:Destroy() end
			c.Size = if axis == "X" then V3(l, part.Size.Y, part.Size.Z) else V3(part.Size.X, part.Size.Y, l)
			local mid = (r[1] + r[2]) / 2
			c.CFrame = part.CFrame * CFrame.new(if axis == "X" then mid else 0, 0, if axis == "Z" then mid else 0)
			c:SetAttribute(CUT, true)
			c.Parent = part.Parent
			laid += 1
		end
	end
	C.takeOut(part, NAME)
	return laid
end

----------------------------------------------------------------------------------------------------------------------------
-- PARTS AND LIGHTS WITHIN 1,024 (flat) of points: the west's part of the workspace binned in cells of 64 once
----------------------------------------------------------------------------------------------------------------------------
local REGION = { -17000, -8000, -5600, 2000 } -- x0, x1, z0, z1: every circle round a point of the city stays inside
local function densityAt(points: { { any } }): { any }
	local CELL = 64
	local bins = {} -- key -> { parts, lights, gx, gz }
	local function add(pos: Vector3, light: boolean)
		if pos.X < REGION[1] or pos.X > REGION[2] or pos.Z < REGION[3] or pos.Z > REGION[4] then return end
		local gx, gz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
		local key = (gx + 1000) * 4000 + (gz + 1000)
		local e = bins[key]
		if not e then
			e = { 0, 0, gx, gz }
			bins[key] = e
		end
		if light then e[2] += 1 else e[1] += 1 end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			if d ~= workspace.Terrain then add(d.Position, false) end
		elseif d:IsA("Light") then
			local h = d.Parent
			local pos = if h and h:IsA("BasePart") then h.Position elseif h and h:IsA("Attachment") then h.WorldPosition else nil
			if pos then add(pos, true) end
		end
	end
	local res = {}
	for _, pt in points do
		local x, z = pt[2].X, pt[2].Z
		local np, nl = 0, 0
		for _, e in bins do
			local cx, cz = (e[3] + 0.5) * CELL, (e[4] + 0.5) * CELL
			if (cx - x) ^ 2 + (cz - z) ^ 2 <= 1024 * 1024 then
				np += e[1]
				nl += e[2]
			end
		end
		table.insert(res, { label = pt[1], x = x, z = z, parts = np, lights = nl })
	end
	return res
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CATALOGUE (57_fill.lua's: the pack's nine and the kit's prefabs), each with its size and parts, and the building a
-- lot gets: the one that fills it best at a scale in the catalogue's own range (the same pick every run: a lot's own seed)
----------------------------------------------------------------------------------------------------------------------------
local CAT = {}
do
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	assert(BL, "ServerStorage.MapProps.Buildings is missing: the catalogue 57_fill.lua uses")
	local function addProto(p: Instance?, isPack: boolean)
		if not (p and p:IsA("Model")) then return end
		local _, size = p:GetBoundingBox()
		local parts, lights = C.count(p)
		table.insert(CAT, { proto = p, w = p:GetAttribute("Width") or size.X, d = p:GetAttribute("Depth") or size.Z, h = p:GetAttribute("Height") or size.Y,
			parts = parts, lights = lights, isPack = isPack })
	end
	for _, n in { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" } do
		addProto(BL.Pack:FindFirstChild(n), true)
	end
	for _, n in { "A", "B", "C", "E", "F", "G", "M", "H", "I", "J", "K" } do addProto(BL.Prefab:FindFirstChild(n), false) end
end
-- (57_fill.lua's styles use the pack at 0.3 .. 0.8 (the towns 0.3 .. 0.4: a court's lot, 56 square, takes nothing bigger),
-- the kit at 0.75 .. 1.15)
local SCALE = { pack = { 0.3, 0.8 }, kit = { 0.8, 1.15 } }
local function seedOf(s: string): number
	local h = 7101
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 2147483647 end
	return h
end
local function extentAlong(r: any, vx: number, vz: number): number
	return 2 * (r.hw * math.abs(r.ux * vx + r.uz * vz) + r.hd * math.abs(-r.uz * vx + r.ux * vz))
end
-- the score: how much of the lot it fills, a little chance, a bonus for a tall one on a tall lot, less for each time the
-- same building was picked before (no rows of one building: "dry" and "apply" pick the lots in the same order, so the same)
local used = {}
local function choose(lot: any): any?
	local rr = Random.new(seedOf(lot.id))
	local fac = extentAlong(lot, -lot.fz, lot.fx) - 2 -- along its face
	local dep = extentAlong(lot, lot.fx, lot.fz) - 2 -- its depth
	local cap = if lot.tall then 320 elseif lot.small then 90 else 130 -- (parts: the kit's prefabs, 108 .. 456 each, only on the tall lots)
	local best, bestScore = nil, -math.huge
	for _, c in CAT do
		local range = if c.isPack then SCALE.pack else SCALE.kit
		local s = math.min(fac / c.w, dep / c.d, lot.maxH / c.h, range[2])
		local jitter = rr:NextNumber(0, 0.2)
		if s >= range[1] and c.parts <= cap then
			local score = (c.w * s) * (c.d * s) / math.max(1, fac * dep) + jitter + (if lot.tall and c.h * s > 120 then 0.3 else 0)
				- 0.12 * (used[c.proto.Name] or 0)
			if score > bestScore then best, bestScore = { c = c, s = s }, score end
		end
	end
	if best then used[best.c.proto.Name] = (used[best.c.proto.Name] or 0) + 1 end
	return best
end

----------------------------------------------------------------------------------------------------------------------------
-- "dry" (changes nothing)
----------------------------------------------------------------------------------------------------------------------------
if mode == "dry" then
	local P = plan()
	say("DRY RUN (nothing written): Neon Harbor's structure, contract Z1")
	say("new chains in the layout: %s (Map.Roads.MXWestZ laid: %s)", n0(#Z.chains), tostring(map.Roads:FindFirstChild("MXWestZ") ~= nil))
	local parts, lights = 0, 0
	for _, f in P.fill do
		local p, l = C.count(f.inst)
		parts += p
		lights += l
	end
	say("fill buildings to move: %s (%s parts, %s lights)", n0(#P.fill), n0(parts), n0(lights))
	for _, f in P.fill do say("  %s: %s", f.inst.Name, f.why) end
	say("lit fill buildings to swap for unlit ones: %s", n0(#P.swaps))
	for _, m in P.swaps do
		local p, l = C.count(m)
		say("  %s (%s parts, %s lights)", m.Name, n0(p), n0(l))
	end
	say("trees to move: %s", n0(#P.trees))
	say("road lamps to move: %s", n0(#P.lamps))
	for _, l in P.lamps do say("  %s: %s", l.inst:GetFullName(), l.why) end
	say("sidewalk pieces to cut: %s; ring barrier pieces to cut at the Harbor Line's junctions: %s", n0(#P.sidewalks), n0(#P.barriers))
	say("in the way and NOT moved (look): %s", n0(#P.flags))
	for _, f in P.flags do say("  %s", f) end
	local nb, cp, none = 0, 0, 0
	for _, lot in Z.lots do
		if lot.recipe == "building" then
			nb += 1
			local pick = choose(lot)
			if pick then
				cp += pick.c.parts
				say("  lot %s (%s): %s x%.2f, %.0f x %.0f, %.0f tall, %s parts (%s lights taken out)", lot.id, lot.district, pick.c.proto.Name, pick.s, pick.c.w * pick.s,
					pick.c.d * pick.s, pick.c.h * pick.s, n0(pick.c.parts), n0(pick.c.lights))
			else
				none += 1
				say("  lot %s (%s): NO CATALOGUE BUILDING FITS", lot.id, lot.district)
			end
		end
	end
	say("places: %s lots (%s catalogue buildings, %s parts; %s with none), %s pavings, %s landmarks, %s bents, %s prop groups", n0(#Z.lots), n0(nb), n0(cp), n0(none),
		n0(#Z.pavings), n0(#Z.landmarks), n0(#Z.bents), n0(#Z.props))
	for _, r in densityAt(Z.spots) do say("  now within 1,024 of %s (%s, %s): %s parts, %s lights", r.label, n0(r.x), n0(r.z), n0(r.parts), n0(r.lights)) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "undo" / "roads-undo"
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads-undo" then
	local f = map.Roads:FindFirstChild("MXWestZ")
	C.waypoint("Before Z1 roads (undo)")
	if f then f:Destroy() end
	C.waypoint("Z1 roads (undo)")
	return if f then "Map.Roads.MXWestZ removed: now 60_world \"net\" and \"slip\" with pre/Z1/layouts/west.lua, the slip roads, 45_signals" else "nothing to remove"
end
if mode == "undo" then
	C.waypoint("Before Neon Harbor structure (undo)")
	local gone = 0
	for _, f in { map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild(NAME),
		map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("SignalsNHZ"), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("StopSignsNHZ") } do
		if f then
			f:Destroy()
			gone += 1
		end
	end
	local copies = 0
	for _, d in map:GetDescendants() do
		if d:GetAttribute(CUT) then
			d:Destroy()
			copies += 1
		end
	end
	local back = 0
	local rem = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(NAME)
	for _, inst in (if rem then rem:GetChildren() else {}) do
		inst:SetAttribute("Z1Swap", nil)
		inst:SetAttribute("Z1Front", nil)
		C.putBack(inst)
		back += 1
	end
	if rem then rem:Destroy() end
	local hl = map.Roads:FindFirstChild("MXWestZ") and map.Roads.MXWestZ:FindFirstChild("ZHarborLine")
	for _, p in (if hl then hl:GetChildren() else {}) do
		if p:IsA("BasePart") and p.Name == "Deck" then p.CastShadow = false end
	end
	C.waypoint("Neon Harbor structure (undo)")
	return ("%s folders removed, %s cut copies removed, %s things put back where they stood"):format(n0(gone), n0(copies), n0(back))
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	C.waypoint("Before Neon Harbor structure (clear)")
	local moved = { fill = 0, swaps = 0, trees = 0, lamps = 0 }
	for _, f in P.fill do
		C.takeOut(f.inst, NAME)
		moved.fill += 1
	end
	for _, m in P.swaps do
		-- (its face kept on it for "apply": the unlit building faces as it faced)
		m:SetAttribute("Z1Front", m:GetPivot().LookVector)
		m:SetAttribute("Z1Swap", true)
		C.takeOut(m, NAME)
		moved.swaps += 1
	end
	for _, t in P.trees do
		C.takeOut(t.inst, NAME)
		moved.trees += 1
	end
	for _, l in P.lamps do
		C.takeOut(l.inst, NAME)
		moved.lamps += 1
	end
	local laid, cutN = 0, 0
	for _, s in P.sidewalks do
		local axis = if s.Size.X >= s.Size.Z then "X" else "Z"
		local acrossV = if axis == "X" then s.CFrame.LookVector else s.CFrame.RightVector
		local half = (if axis == "X" then s.Size.Z else s.Size.X) / 2
		local function inside(w: Vector3): boolean
			for k = -4, 4 do
				local p = flat(w + acrossV * (half * k / 4))
				for _, c in P.cutters do
					if polyDist(p, c) < 0.25 then return true end
				end
			end
			return false
		end
		laid += cutPart(s, axis, inside)
		cutN += 1
		-- (contract Z1b: a yield between pieces: the first build's "clear" cut all 28 without one and Studio's bridge
		-- answered nothing for about ten minutes)
		task.wait()
	end
	local bLaid = 0
	for _, b in P.barriers do
		local function inside(w: Vector3): boolean
			return math.abs((flat(w) - b.J):Dot(b.t)) < b.half
		end
		bLaid += cutPart(b.inst, "Z", inside)
		task.wait()
	end
	C.waypoint("Neon Harbor structure (clear)")
	say("moved to ServerStorage.MXRemoved.%s: %s fill buildings, %s lit ones to be swapped, %s trees, %s road lamps", NAME, n0(moved.fill), n0(moved.swaps),
		n0(moved.trees), n0(moved.lamps))
	say("sidewalk pieces cut: %s (%s kept lengths laid again); ring barrier pieces cut at the Harbor Line's junctions: %s (%s kept lengths)", n0(cutN), n0(laid),
		n0(#P.barriers), n0(bLaid))
	say("in the way and NOT moved (look before 40_roads): %s", n0(#P.flags))
	for _, f in P.flags do say("  %s", f) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply": the pieces
----------------------------------------------------------------------------------------------------------------------------
local kit = C.city2("55_buildings.lua", "kit") -- (its span and foundation: buildings stand as 57_fill.lua's do)
local rng = Random.new(71071)
local CONC = { Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = L.C.Concrete }
local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false, Tags = { "PerfNoRoadShadow" } }
local DOWN = 1.5 -- a solid's foot this far under the ground (never level with a paving's or a sidewalk's foot at -1.2)
local function with(base: any, more: any): any
	local t = table.clone(base)
	for k, v in more do t[k] = v end
	return t
end
local function groundAt(x: number, z: number): number
	return C.groundY(x, z, 200) or W.SURF
end
-- the surface a prop stands on (terrain, a paving, a sidewalk): a ray from 14 up, the props themselves left out
local surfParams = RaycastParams.new()
surfParams.FilterType = Enum.RaycastFilterType.Exclude
local function surfaceAt(x: number, z: number, ignore: { Instance }): number
	surfParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(V3(x, 14, z), V3(0, -30, 0), surfParams)
	return if hit then hit.Position.Y else groundAt(x, z)
end
-- a breakable unit of this builder's (45_signals' way: OwnBreakable, so build/map/breakables.lua leaves its tag and attributes)
local function breakable(m: Model, kind: string, base: Vector3, facing: Vector3, radius: number, coreTop: number, height: number)
	local f = V3(facing.X, 0, facing.Z)
	if f.Magnitude < 1e-3 then f = V3(0, 0, -1) end
	m.WorldPivot = CFrame.lookAt(base, base + f.Unit)
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Base", base)
	m:SetAttribute("HitRadius", radius)
	m:SetAttribute("CoreTop", math.floor(coreTop * 10 + 0.5) / 10)
	m:SetAttribute("Height", math.floor(height * 10 + 0.5) / 10)
	m:SetAttribute("OwnBreakable", true)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CS:AddTag(m, "Breakable")
end
-- a solid body the car may ride: tagged as the catalogue's are (80_ridewalls.lua measures its faces)
local function body(m: Model)
	CS:AddTag(m, "RideWall")
	m:SetAttribute("MX", true)
	m:SetAttribute("Z1", true)
end

-- THE DISTRICTS' LOOKS (walls, trim, neon) for the catalogue buildings they dress
local LOOK = {
	Midtown = { walls = { RGB(22, 34, 56), RGB(28, 46, 62), RGB(40, 48, 60), RGB(18, 26, 40), RGB(34, 58, 70) }, trim = RGB(16, 22, 32),
		neon = { RGB(60, 220, 255), RGB(70, 130, 255), RGB(150, 100, 255) } },
	Village = { walls = { RGB(150, 70, 52), RGB(130, 60, 48), RGB(172, 96, 70), RGB(110, 62, 50), RGB(190, 160, 120), RGB(140, 84, 62) }, trim = RGB(230, 220, 200) },
	Uptown = { walls = { RGB(214, 206, 188), RGB(196, 190, 176), RGB(176, 170, 160), RGB(226, 220, 206), RGB(160, 156, 150) }, trim = RGB(120, 112, 100) },
	Docks = { walls = { RGB(150, 78, 52), RGB(40, 110, 110), RGB(110, 116, 120), RGB(40, 56, 80) }, trim = RGB(30, 30, 34) },
}
local function soft(c: Color3): Color3
	return c:Lerp(Color3.new(1, 1, 1), 0.22):Lerp(Color3.new(0, 0, 0), 0.18)
end
local function dress(m: Model, district: string, rr: Random)
	local look = LOOK[district] or LOOK.Midtown
	local wall = look.walls[rr:NextInteger(1, #look.walls)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= MAT.Glass and d.Material ~= MAT.Neon then
			local nm = string.lower(d.Name)
			if string.find(nm, "wall", 1, true) then
				local k = rr:NextNumber(-0.03, 0.03)
				d.Color = Color3.new(math.clamp(wall.R + k, 0, 1), math.clamp(wall.G + k, 0, 1), math.clamp(wall.B + k, 0, 1))
			elseif string.find(nm, "trim", 1, true) or string.find(nm, "divider", 1, true) or string.find(nm, "cap", 1, true) then
				d.Color = look.trim
			end
		end
	end
	if look.neon then
		-- a thin soft neon band round the roof (57_fill's harbor look, its corners not doubled; no light)
		local cf, size = m:GetBoundingBox()
		local col = soft(look.neon[rr:NextInteger(1, #look.neon)])
		for _, e in { { 0, size.Z / 2 + 0.3, size.X + 1.2, 0.6 }, { 0, -size.Z / 2 - 0.3, size.X + 1.2, 0.6 }, { size.X / 2 + 0.3, 0, 0.6, size.Z }, { -size.X / 2 - 0.3, 0, 0.6, size.Z } } do
			L.deco({ Name = "NeonBand", Size = V3(e[3], 0.8, e[4]), CFrame = cf * CFrame.new(e[1], size.Y / 2 - 2.5, e[2]), Material = MAT.Neon, Color = col,
				Transparency = 0.3, Parent = m })
		end
	end
end
local function standBuilding(lot: any, parent: Instance): (Model?, string)
	local pick = choose(lot)
	if not pick then return nil, "no catalogue building fits" end
	local fw, fd = pick.c.w * pick.s, pick.c.d * pick.s
	local f = V3(lot.fx, 0, lot.fz).Unit
	local r = { cx = lot.cx, cz = lot.cz, ux = -f.Z, uz = f.X, hw = fw / 2, hd = fd / 2 }
	local lo, hi, y
	if lot.y then
		y = lot.y -- (on the podium's roof)
	else
		lo, hi = kit.span(r)
		y = hi - kit.SINK
	end
	local rr = Random.new(seedOf(lot.id) + 1)
	local m = L.realBuilding(pick.c.proto, V3(lot.cx, y, lot.cz), f, pick.s, parent, rr, 0.1)
	-- no light of its own (the contract's budget: neon by material, not by light)
	local lightsOut = 0
	for _, d in m:GetDescendants() do
		if d:IsA("Light") then
			d:Destroy()
			lightsOut += 1
		end
	end
	m.Name = lot.id
	if lo then kit.foundation(m, r, lo, hi) end
	dress(m, lot.district, rr)
	m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
	m:SetAttribute("Height", pick.c.h * pick.s)
	m:SetAttribute("Style", lot.district)
	m:SetAttribute("MX", true)
	m:SetAttribute("Z1", lot.id)
	return m, ("%s x%.2f (%.0f x %.0f, %.0f tall, %s lights taken out)"):format(pick.c.proto.Name, pick.s, fw, fd, pick.c.h * pick.s, n0(lightsOut))
end

-- a box from y0 to y1 over a rect (centre, the way its width runs, half sizes)
local function slab(name: string, cx: number, cz: number, ux: number, uz: number, hw: number, hd: number, y0: number, y1: number, props: any, parent: Instance): BasePart
	local p = table.clone(props)
	p.Name = name
	p.Size = V3(hw * 2, y1 - y0, hd * 2)
	p.CFrame = CFrame.fromMatrix(V3(cx, (y0 + y1) / 2, cz), V3(ux, 0, uz), Vector3.yAxis)
	p.Parent = parent
	return L.part(p)
end
-- a ramp: one solid wedge whose slope runs from `low` (its top edge's middle at the low end) to `high`, `width` across, its
-- foot at `bottom` (the slope carried on past `low` down to the foot, under whatever paving is there)
local function ramp(name: string, low: Vector3, high: Vector3, width: number, bottom: number, props: any, parent: Instance): BasePart
	local run = flat(high - low)
	local dir = run.Unit
	local len = run.Magnitude
	local rise = high.Y - bottom
	local lowY = low.Y - bottom
	local ext = lowY * len / (rise - lowY)
	local total = len + ext
	local mid = flat(high) - dir * (total / 2)
	local p = table.clone(props)
	p.Name = name
	p.Size = V3(width, rise, total)
	-- (a WedgePart is full height at its back, local +Z, and comes to its foot at its front: the back toward the high end)
	p.CFrame = CFrame.lookAt(V3(mid.X, bottom + rise / 2, mid.Z), V3(mid.X, bottom + rise / 2, mid.Z) - dir)
	p.Parent = parent
	return L.part(p, "WedgePart")
end

local function apply(): string
	local P = plan()
	-- (nothing left in the way: "clear" first; the ring's barrier near the mouths is the slip-road builder's by now)
	if #P.fill + #P.trees + #P.lamps + #P.sidewalks > 0 then
		return ("not applied: %s fill buildings, %s trees, %s lamps, %s sidewalk pieces still in the way: run \"clear\" first"):format(n0(#P.fill), n0(#P.trees),
			n0(#P.lamps), n0(#P.sidewalks))
	end
	assert(map.Roads:FindFirstChild("MXWestZ"), "the new roads are not laid: 40_roads.lua \"apply\" \"MXWestZ\" first")
	C.waypoint("Before Neon Harbor structure")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local function sub(name: string): Instance
		return L.folder(LAND, name)
	end
	local fails, notes = {}, {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end

	-- THE HARBOR LINE: its bents (a hammerhead each: a column on its middle line from the ground to a cap across under the
	-- deck, 0.05 under it), its decks' shadows (40_roads.lua lays a deck that is not "raised" with none)
	try("bents", function()
		local f = sub("Bents")
		for _, b in Z.bents do
			local g = groundAt(b.x, b.z)
			local capTop = b.bottom - 0.05
			local m = L.model(f, "Bent")
			local r = V3(-b.dz, 0, b.dx)
			slab("Column", b.x, b.z, r.X, r.Z, 3.5, 3.5, g - DOWN, capTop - 3, CONC, m)
			slab("Cap", b.x, b.z, r.X, r.Z, b.width / 2 - 4, 4, capTop - 3, capTop, CONC, m)
			m:SetAttribute("MX", true)
		end
		local hl = map.Roads.MXWestZ:FindFirstChild("ZHarborLine")
		for _, p in (if hl then hl:GetChildren() else {}) do
			if p:IsA("BasePart") and p.Name == "Deck" then p.CastShadow = true end
		end
	end)

	-- SIDEWALKS along the crescents and courts (Z1.walks): from where the strip is clear of every standing deck and
	-- sidewalk (the cut copies too) to its end (a court: 32 short of the end, the pad's edge), on the side asked or both,
	-- with the sidewalks' top (0.4 over the road) and foot, laid as the decks are (lib's sections: boxes on the straights,
	-- triangles at the bends)
	try("sidewalks", function()
		local f = sub("Sidewalks")
		local standWalks = {}
		local sw = map.MXLand:FindFirstChild("SidewalksNH")
		for _, s in (if sw then sw:GetChildren() else {}) do
			if s:IsA("BasePart") then table.insert(standWalks, boxed(partPoly(s))) end
		end
		local top = W.TOP + 0.4
		local props = with(PAVE, { Parent = f })
		for _, wk in Z.walks do
			local ch = chainBy[wk.chain]
			local d = DECK_OF[wk.chain]
			local hw = ch.width / 2
			local secs = d.secs
			local arc = { 0 }
			for i = 2, #secs do arc[i] = arc[i - 1] + (secs[i].c - secs[i - 1].c).Magnitude end
			local to = arc[#arc] - (wk.court or 0)
			-- the point `lat` across from the centre line at `a` along it
			local function at(a: number, lat: number): Vector3
				local i = 1
				while i < #secs - 1 and arc[i + 1] < a do i += 1 end
				local A, Bs = secs[i], secs[i + 1]
				local u = math.clamp((a - arc[i]) / math.max(1e-9, arc[i + 1] - arc[i]), 0, 1)
				return (A.c + A.r * (lat * A.m)):Lerp(Bs.c + Bs.r * (lat * Bs.m), u)
			end
			local sides = {}
			if wk.side == "both" then
				sides = { 1, -1 }
			else
				local mid = secs[math.max(1, math.floor(#secs / 2))]
				sides = { if (wk.side == "west") == (mid.r.X < 0) then 1 else -1 }
			end
			local bx0, bx1, bz0, bz1 = math.huge, -math.huge, math.huge, -math.huge
			for _, s in secs do bx0, bx1, bz0, bz1 = math.min(bx0, s.c.X), math.max(bx1, s.c.X), math.min(bz0, s.c.Z), math.max(bz1, s.c.Z) end
			local obst = near(STANDING, bx0, bx1, bz0, bz1, hw + wk.w + 20)
			for _, o in near(standWalks, bx0, bx1, bz0, bz1, hw + wk.w + 20) do table.insert(obst, o) end
			for _, s in sides do
				local function clear(a: number): boolean
					for k = 0, 4 do
						local p = at(a, s * (hw + wk.w * k / 4))
						for _, poly in obst do
							if polyDist(p, poly) < 0.3 then return false end
						end
					end
					return true
				end
				local from = 0
				while from < to and not (clear(from) and clear(from + 0.5)) do from += 0.5 end
				if to - from < 4 then
					table.insert(notes, ("%s side %s: no room for a sidewalk"):format(wk.chain, n0(s)))
					continue
				end
				-- the strip's centre line: the cut ends and the sections between
				local a0, a1 = at(from, 0), at(to, 0)
				local pts = { V3(a0.X, top, a0.Z) }
				for i = 2, #secs - 1 do
					if arc[i] > from + 0.5 and arc[i] < to - 0.5 then table.insert(pts, V3(secs[i].c.X, top, secs[i].c.Z)) end
				end
				table.insert(pts, V3(a1.X, top, a1.Z))
				local ws = L.sections(pts)
				local lo, hi = if s == 1 then hw else -(hw + wk.w), if s == 1 then hw + wk.w else -hw
				for i = 1, #ws - 1 do L.quad(ws[i], ws[i + 1], lo, hi, top + 1.2, props) end
			end
		end
	end)

	-- PAVINGS: flush with the roads (0.4: the decks' asphalt) or with the sidewalks (0.8: their paving)
	try("pavings", function()
		local f = sub("Pavings")
		for _, p in Z.pavings do
			local props = if p.top > 0.6 then with(PAVE, {}) else with(C.ROAD, { CastShadow = false, Tags = { "PerfNoRoadShadow" } })
			local part = slab(p.id, p.cx, p.cz, p.ux, p.uz, p.hw, p.hd, -1.2, p.top, props, f)
			part:SetAttribute("Z1", p.id)
		end
	end)

	-- THE CATALOGUE'S BUILDINGS on their lots
	local placed = {}
	try("buildings", function()
		for _, lot in Z.lots do
			if lot.recipe == "building" then
				local m, what = standBuilding(lot, B)
				table.insert(placed, ("%s: %s"):format(lot.id, if m then what else "NOT BUILT (" .. what .. ")"))
			end
		end
	end)

	-- THE PODIUM (Midtown): a plinth 18 high, its roof a plaza (the towers on it stand on 18), a parapet round it but where
	-- the ramp from avenue 7 lands, a band of glass and two neon lines round its faces, the ramp itself (10 %)
	try("podium", function()
		for _, lot in Z.lots do
			if lot.recipe ~= "podium" then continue end
			local m = L.model(B, lot.id)
			local glass = { Material = MAT.Glass, Color = RGB(30, 52, 70), Transparency = 0.15, Reflectance = 0.2 }
			local stone = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = RGB(52, 58, 70) }
			slab("Plinth", lot.cx, lot.cz, 1, 0, lot.hw, lot.hd, groundAt(lot.cx, lot.cz) - DOWN, lot.height, stone, m)
			-- (its front: the lobby glass 0.1 into the plinth's face, so no face lies in another's plane)
			slab("Lobby", lot.cx, lot.cz + lot.fz * (lot.hd + 0.1), 1, 0, lot.hw - 12, 0.2, 1, 9, glass, m)
			for _, z in { -1, 1 } do
				L.deco({ Name = "NeonLine", Size = V3(lot.hw * 2 + 0.4, 0.5, 0.4), CFrame = CFrame.new(lot.cx, 12, lot.cz + z * (lot.hd + 0.15)), Material = MAT.Neon,
					Color = soft(RGB(60, 220, 255)), Transparency = 0.3, Parent = m })
			end
			local rp = lot.ramp
			local x0, x1 = lot.cx - lot.hw, lot.cx + lot.hw
			-- parapets 2 high on the roof's edges (none across the ramp's landing on the east face)
			local par = with(stone, { Color = RGB(40, 46, 58) })
			slab("Parapet", lot.cx, lot.cz - lot.hd + 0.75, 1, 0, lot.hw, 0.75, lot.height, lot.height + 2, par, m)
			slab("Parapet", lot.cx, lot.cz + lot.hd - 0.75, 1, 0, lot.hw, 0.75, lot.height, lot.height + 2, par, m)
			slab("Parapet", x0 + 0.75, lot.cz, 1, 0, 0.75, lot.hd - 1.5, lot.height, lot.height + 2, par, m)
			local zA, zB = rp.z - rp.width / 2, rp.z + rp.width / 2
			slab("Parapet", x1 - 0.75, ((lot.cz - lot.hd + 1.5) + zA) / 2, 1, 0, 0.75, (zA - (lot.cz - lot.hd + 1.5)) / 2, lot.height, lot.height + 2, par, m)
			slab("Parapet", x1 - 0.75, (zB + (lot.cz + lot.hd - 1.5)) / 2, 1, 0, 0.75, ((lot.cz + lot.hd - 1.5) - zB) / 2, lot.height, lot.height + 2, par, m)
			-- (0.2 narrower than its opening and the drive's paving; its foot 1.0 under the road's top, so its tip ends inside
			-- the drive's paving)
			ramp("Ramp", V3(rp.x0, W.TOP, rp.z), V3(rp.x1, lot.height, rp.z), rp.width - 0.2, W.TOP - 1.0, stone, m)
			body(m)
		end
	end)

	-- THE PARKING DECK (Uptown): a paved ground floor, decks at 12, 24 and 36 on columns, parapets round them but where a
	-- bridge comes in, a ramp along its south side up to the roof's height (under 10 %) and a level landing at its top
	-- with a wall across its end; where the ramp passes a deck's height a bridge across the 6 between (two triangles: one
	-- edge on the ramp's slope, one level with the deck); the roof's bridge off the landing, level
	try("parking", function()
		for _, lot in Z.lots do
			if lot.recipe ~= "parking" then continue end
			local m = L.model(B, lot.id)
			local conc = with(CONC, { Color = RGB(150, 146, 138) })
			local par = with(conc, { Color = RGB(196, 190, 176) })
			local x0, x1, z0, z1 = lot.cx - lot.hw, lot.cx + lot.hw, lot.cz - lot.hd, lot.cz + lot.hd
			slab("Floor", lot.cx, lot.cz, 1, 0, lot.hw, lot.hd, -1.2, W.TOP, with(C.ROAD, { CastShadow = false }), m)
			for _, y in lot.levels do slab("Deck", lot.cx, lot.cz, 1, 0, lot.hw, lot.hd, y - 1.5, y, conc, m) end
			local top = lot.levels[#lot.levels]
			for _, fx in { 0.08, 0.5, 0.92 } do
				for _, fz in { 0.1, 0.9 } do
					slab("Column", x0 + (x1 - x0) * fx, z0 + (z1 - z0) * fz, 1, 0, 2, 2, W.TOP, top - 1.5, conc, m)
				end
			end
			local rp = lot.ramp
			local w = rp.width - 0.2
			local back = if rp.x1 < rp.x0 then 1 else -1 -- (along x from the ramp's top toward its foot)
			local xs = rp.x1 + back * (rp.landing or 0) -- (where the slope reaches the roof's height)
			ramp("Ramp", V3(rp.x0, W.TOP, rp.z), V3(xs, top, rp.z), w, -1.0, conc, m)
			if rp.landing then
				slab("Landing", (rp.x1 + xs) / 2, rp.z, 1, 0, rp.landing / 2, w / 2, -1.0, top, conc, m)
				-- (its end wall: 0.1 in from the landing's end and its sides, its foot 0.2 into the landing)
				slab("EndWall", rp.x1 + back * 0.85, rp.z, 1, 0, 0.75, w / 2 - 0.1, top - 0.2, top + 3, par, m)
			end
			local function slope(x: number): number
				return W.TOP + (top - W.TOP) * (x - rp.x0) / (xs - rp.x0)
			end
			local zR, zE = rp.z - w / 2, z1 -- (the ramp's edge toward the deck, the deck's edge)
			if rp.z < lot.cz then zR, zE = rp.z + w / 2, z0 end
			local rx0, rx1 = math.min(rp.x0, xs), math.max(rp.x0, xs)
			local spans = {} -- level -> { xa, xb } of its bridge
			for _, y in lot.levels do
				if y >= top - 0.01 and rp.landing then
					local xa, xb = math.min(rp.x1, xs), math.max(rp.x1, xs)
					-- (exactly from the landing's edge to the deck's: its faces against theirs, no top over another)
					slab("Bridge", (xa + xb) / 2, (zR + zE) / 2, 1, 0, (xb - xa) / 2, math.abs(zR - zE) / 2, y - 1.5, y, conc, m)
					spans[y] = { xa, xb }
					continue
				end
				local xc = rp.x0 + (xs - rp.x0) * (y - W.TOP) / (top - W.TOP)
				local xa, xb = math.max(rx0, xc - 12), math.min(rx1, xc + 12)
				if xb - xa < 4 then continue end
				local A, Bb = V3(xa, slope(xa), zR), V3(xb, slope(xb), zR)
				local Cc, D = V3(xa, y, zE), V3(xb, y, zE)
				for _, t in { { A, Bb, D }, { A, D, Cc } } do
					for _, p in L.triangle(t[1], t[2], t[3], 1.5, with(conc, { Parent = m })) do p.Name = "Bridge" end
				end
				spans[y] = { xa, xb }
			end
			-- parapets 3 high on every deck's edges: the far side whole, the ends between, the ramp's side but at its bridge
			local zFar = if zE == z1 then z0 else z1
			local sNear = if zE == z1 then -1 else 1 -- (from the near edge inward)
			for _, y in lot.levels do
				slab("Parapet", lot.cx, zFar - sNear * 0.75, 1, 0, lot.hw, 0.75, y, y + 3, par, m)
				slab("Parapet", x0 + 0.75, lot.cz, 1, 0, 0.75, lot.hd - 1.5, y, y + 3, par, m)
				slab("Parapet", x1 - 0.75, lot.cz, 1, 0, 0.75, lot.hd - 1.5, y, y + 3, par, m)
				local sp = spans[y]
				local cuts = if sp then { { x0, sp[1] - 0.5 }, { sp[2] + 0.5, x1 } } else { { x0, x1 } }
				for _, c in cuts do
					if c[2] - c[1] > 1 then slab("Parapet", (c[1] + c[2]) / 2, zE + sNear * 0.75, 1, 0, (c[2] - c[1]) / 2, 0.75, y, y + 3, par, m) end
				end
			end
			body(m)
		end
	end)

	-- THE WAREHOUSES (the docks): a long shed at 45 degrees, a gabled roof of two wedges, doors on its long faces
	try("warehouses", function()
		for _, lot in Z.lots do
			if lot.recipe ~= "warehouse" then continue end
			local m = L.model(B, lot.id)
			local look = LOOK.Docks.walls[Random.new(seedOf(lot.id)):NextInteger(1, #LOOK.Docks.walls)]
			local g = groundAt(lot.cx, lot.cz)
			local metal = { Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = look }
			slab("Wall", lot.cx, lot.cz, lot.ux, lot.uz, lot.hw, lot.hd, g - DOWN, g + lot.height, metal, m)
			-- the roof: two wedges along its length, meeting at the ridge 8 over the walls (each wedge's high back toward the
			-- ridge: its frame X = -s u, Y up, Z = X x Y = -s r)
			local u, r = V3(lot.ux, 0, lot.uz), V3(-lot.uz, 0, lot.ux)
			for _, s in { -1, 1 } do
				local c = V3(lot.cx, 0, lot.cz) + r * (s * lot.hd / 2)
				local p = L.part({ Name = "Roof", Size = V3(lot.hw * 2, 8, lot.hd), Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = RGB(70, 74, 80) }, "WedgePart")
				p.CFrame = CFrame.fromMatrix(V3(c.X, g + lot.height + 4, c.Z), -u * s, Vector3.yAxis)
				p.Parent = m
			end
			for _, s in { -1, 1 } do
				local c = V3(lot.cx, 0, lot.cz) + r * (s * (lot.hd + 0.15))
				L.deco({ Name = "Door", Size = V3(lot.hw * 0.5, lot.height * 0.6, 0.3), CFrame = CFrame.fromMatrix(V3(c.X, g + lot.height * 0.3, c.Z), u, Vector3.yAxis),
					Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = RGB(36, 38, 42), Parent = m })
			end
			body(m)
		end
	end)

	-- THE RESERVOIR (the Commons): a stadium-shaped pool on the lawn (no terrain is cut): its floor, the water (not solid:
	-- a car drives in onto the floor), a stone rim 2 high round it. (The round ends' floor and water 0.03 under the
	-- straight part's and their foot 0.05 over its foot, so no two faces share a plane.)
	try("reservoir", function()
		for _, lot in Z.lots do
			if lot.recipe ~= "reservoir" then continue end
			local m = L.model(LAND, lot.id)
			local g = groundAt(lot.cx, lot.cz)
			local stone = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = RGB(170, 168, 160), CastShadow = false }
			local floor = { Material = MAT.Concrete, Color = RGB(60, 70, 74), CastShadow = false }
			local water = { Material = MAT.SmoothPlastic, Color = RGB(36, 96, 128), Reflectance = 0.3, CanCollide = false, CanQuery = false, CastShadow = false }
			local hl = lot.len / 2
			slab("Floor", lot.cx, lot.cz, 1, 0, hl, lot.r, g - DOWN, g + 0.4, floor, m)
			slab("Water", lot.cx, lot.cz, 1, 0, hl, lot.r - 0.2, g + 0.8, g + 1.6, water, m)
			local disc = CFrame.Angles(0, 0, math.pi / 2)
			local c0, c1 = g - DOWN + 0.05, g + 0.37
			for _, e in { -1, 1 } do
				local x = lot.cx + e * hl
				L.part(with(floor, { Name = "Floor", Shape = Enum.PartType.Cylinder, Size = V3(c1 - c0, lot.r * 2, lot.r * 2), CFrame = CFrame.new(x, (c0 + c1) / 2, lot.cz) * disc,
					Parent = m }))
				L.part(with(water, { Name = "Water", Shape = Enum.PartType.Cylinder, Size = V3(0.8, lot.r * 2 - 0.4, lot.r * 2 - 0.4),
					CFrame = CFrame.new(x, g + 1.2 - 0.03, lot.cz) * disc, Parent = m }))
				-- the rim round each round end: 10 pieces of a half ring (their feet 0.5 in the ground)
				for k = 0, 9 do
					local am = -math.pi / 2 + math.pi * (k + 0.5) / 10
					local cxr, czr = x + e * math.cos(am) * (lot.r + 1), lot.cz + math.sin(am) * (lot.r + 1)
					local len = 2 * (lot.r + 2) * math.sin(math.pi / 20) + 0.6
					local p = L.part(with(stone, { Name = "Rim", Size = V3(2, 2.5, len), Parent = m }))
					p.CFrame = CFrame.lookAt(V3(cxr, g + 0.75, czr), V3(cxr, g + 0.75, czr) + V3(-math.sin(am) * e, 0, math.cos(am)))
				end
			end
			for _, s in { -1, 1 } do slab("Rim", lot.cx, lot.cz + s * (lot.r + 1), 1, 0, hl, 1, g - 0.5, g + 2, stone, m) end
		end
	end)

	-- THE LANDMARKS
	try("landmarks", function()
		for _, lm in Z.landmarks do
			local g = groundAt(lm.x, lm.z)
			if lm.kind == "clocktower" then
				-- (Midtown) the circus's island (with the sidewalks' top), the tower: a stone base, a shaft, four neon clock faces, a
				-- belfry and a needle with a neon tip; seen down street 6 and avenue 5
				local isl = L.part({ Name = "Island", Shape = Enum.PartType.Cylinder, Size = V3(2, lm.island * 2, lm.island * 2),
					CFrame = CFrame.new(lm.x, W.TOP + 0.4 - 1, lm.z) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Cobblestone, MaterialVariant = L.MV.Path,
					Color = L.C.Sidewalk, CastShadow = false, Parent = LAND })
				isl:SetAttribute("Z1", lm.id)
				local m = L.model(B, lm.id)
				local stone = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = RGB(196, 188, 170) }
				slab("Base", lm.x, lm.z, 1, 0, 13, 13, g - DOWN, 14, stone, m)
				slab("Shaft", lm.x, lm.z, 1, 0, 8, 8, 14, 104, with(stone, { Color = RGB(176, 168, 150) }), m)
				slab("Cornice", lm.x, lm.z, 1, 0, 9.5, 9.5, 104, 106, with(stone, { Color = RGB(120, 112, 100) }), m)
				slab("Belfry", lm.x, lm.z, 1, 0, 6, 6, 106, 118, with(stone, { Color = RGB(150, 142, 126) }), m)
				slab("Spire", lm.x, lm.z, 1, 0, 3, 3, 118, 132, with(stone, { Color = RGB(60, 64, 70) }), m)
				slab("Needle", lm.x, lm.z, 1, 0, 0.8, 0.8, 132, 150, with(stone, { Color = RGB(40, 42, 46) }), m)
				L.deco({ Name = "Tip", Shape = Enum.PartType.Ball, Size = V3(2.4, 2.4, 2.4), CFrame = CFrame.new(lm.x, 150.6, lm.z), Material = MAT.Neon,
					Color = soft(RGB(255, 80, 80)), Parent = m })
				for k = 0, 3 do
					local a = k * math.pi / 2
					local d = V3(math.sin(a), 0, math.cos(a))
					local c = V3(lm.x, 94, lm.z) + d * 8.15
					L.deco({ Name = "ClockFace", Shape = Enum.PartType.Cylinder, Size = V3(0.3, 11, 11), CFrame = CFrame.lookAt(c, c + d) * CFrame.Angles(0, math.pi / 2, 0),
						Material = MAT.Neon, Color = soft(RGB(240, 230, 190)), Transparency = 0.15, Parent = m })
				end
				body(m)
			elseif lm.kind == "arch" then
				-- (the Village) THE MARKET ARCH over the lane's mouth on avenue 4: two brick pillars up to a beam 18 over the lane
				-- (the beam 0.5 wider than them all round), a neon strip on its face toward the park; seen down the lane
				local m = L.model(B, lm.id)
				local brick = { Material = MAT.Brick, Color = RGB(140, 66, 50) }
				for _, e in { -1, 1 } do slab("Pillar", lm.x, lm.z + e * lm.span / 2, 1, 0, 2, 2, g - DOWN, lm.clear + 0.4, brick, m) end
				slab("Beam", lm.x, lm.z, 1, 0, 2.5, lm.span / 2 + 2.5, lm.clear + 0.4, lm.clear + 6, brick, m)
				L.deco({ Name = "NeonSign", Size = V3(0.4, 2.2, lm.span - 4), CFrame = CFrame.new(lm.x + 2.7, lm.clear + 3.2, lm.z), Material = MAT.Neon,
					Color = soft(RGB(255, 120, 60)), Transparency = 0.25, Parent = m })
				body(m)
			elseif lm.kind == "mast" then
				-- (Uptown) THE MAST on Tower Court: a stepped steel mast 160 high, red and white, neon beacons; seen up avenue 4
				local m = L.model(B, lm.id)
				local steel = { Material = MAT.Metal, Color = RGB(150, 40, 40) }
				slab("Base", lm.x, lm.z, 1, 0, 6, 6, g - DOWN, 4, CONC, m)
				slab("Mast", lm.x, lm.z, 1, 0, 3, 3, 4, 70, steel, m)
				slab("Mast", lm.x, lm.z, 1, 0, 2, 2, 70, 120, with(steel, { Color = RGB(230, 230, 230) }), m)
				slab("Mast", lm.x, lm.z, 1, 0, 1, 1, 120, 160, steel, m)
				for _, y in { 70, 120, 160.8 } do
					L.deco({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V3(2.2, 2.2, 2.2), CFrame = CFrame.new(lm.x, y, lm.z), Material = MAT.Neon,
						Color = soft(RGB(255, 60, 60)), Parent = m })
				end
				body(m)
			elseif lm.kind == "crane" then
				-- (the docks) a gantry crane on the wharf: four legs, a frame, a boom toward the water, a cab
				local m = L.model(B, lm.id)
				local steel = { Material = MAT.Metal, Color = RGB(214, 160, 40) }
				for _, a in { { -10, -14 }, { 10, -14 }, { -10, 14 }, { 10, 14 } } do slab("Leg", lm.x + a[1], lm.z + a[2], 1, 0, 1.5, 1.5, g - DOWN, 40, steel, m) end
				slab("Frame", lm.x, lm.z, 1, 0, 11.5, 15.5, 40, 44, steel, m)
				slab("Boom", lm.x + lm.fx * 40, lm.z, 1, 0, 44, 2, 44, 48, steel, m)
				slab("Cab", lm.x, lm.z - 10, 1, 0, 4, 3, 44, 50, with(steel, { Color = RGB(60, 64, 70) }), m)
				body(m)
			elseif lm.kind == "lighthouse" then
				-- (the docks) THE HARBOR LIGHT in pier 1's court: red and white rings, a gallery, a lit lantern (the one light of
				-- the docks' landmark); seen down dock road 1
				local m = L.model(B, lm.id)
				local top = W.TOP
				for k = 0, 5 do
					local r = 9 - k * 0.6
					L.part({ Name = "Tower", Shape = Enum.PartType.Cylinder, Size = V3(10, r * 2, r * 2), CFrame = CFrame.new(lm.x, top + 5 + k * 10 - 0.4, lm.z) * CFrame.Angles(0, 0, math.pi / 2),
						Material = MAT.SmoothPlastic, Color = if k % 2 == 0 then RGB(236, 236, 232) else RGB(190, 40, 40), Parent = m })
				end
				L.part({ Name = "Gallery", Shape = Enum.PartType.Cylinder, Size = V3(1.2, 16, 16), CFrame = CFrame.new(lm.x, top + 60.2, lm.z) * CFrame.Angles(0, 0, math.pi / 2),
					Material = MAT.Metal, Color = RGB(40, 42, 46), Parent = m })
				local lamp = L.deco({ Name = "Lantern", Shape = Enum.PartType.Cylinder, Size = V3(8, 8, 8), CFrame = CFrame.new(lm.x, top + 64.8, lm.z) * CFrame.Angles(0, 0, math.pi / 2),
					Material = MAT.Neon, Color = soft(RGB(255, 230, 150)), Transparency = 0.2, Parent = m })
				local pl = Instance.new("PointLight")
				pl.Range, pl.Brightness, pl.Color, pl.Shadows = 60, 2, RGB(255, 230, 150), false
				pl.Parent = lamp
				CS:AddTag(pl, "NightLight")
				L.part({ Name = "Roof", Shape = Enum.PartType.Cylinder, Size = V3(2, 10, 10), CFrame = CFrame.new(lm.x, top + 69.8, lm.z) * CFrame.Angles(0, 0, math.pi / 2),
					Material = MAT.Metal, Color = RGB(40, 42, 46), Parent = m })
				body(m)
			end
		end
	end)

	-- THE PROPS: each a breakable unit, each on the surface under it (terrain, a paving, a sidewalk)
	local dropped = 0
	try("props", function()
		local FALL = SS.MapProps:FindFirstChild("Fall")
		for _, pr in Z.props do
			local f = sub(pr.id)
			local skip = { f, B }
			if pr.kind == "trees" and FALL then
				for n, t in pr.list do
					local proto = if n % 3 == 0 then FALL:FindFirstChild("Tree3") else FALL:FindFirstChild("Tree1")
					if proto then
						local sc = rng:NextNumber(0.95, 1.2)
						local g = surfaceAt(t.x, t.z, skip)
						local tree = L.place(proto, V3(t.x, g - (L.EMBED[proto.Name] or 0.5) * sc, t.z), rng:NextNumber(0, math.pi * 2), sc, f)
						local base = L.C.Fall[rng:NextInteger(1, #L.C.Fall)]
						for _, d in tree:GetDescendants() do
							if d:IsA("BasePart") and d.Name == "Foliage" then d.Color = base end
						end
						tree:SetAttribute("MX", true)
						-- (none whose solid parts, trunk and branches, reach over a deck: their boxes against every deck near)
						local hit = false
						for _, d in tree:GetDescendants() do
							if d:IsA("BasePart") and d.CanCollide then
								local poly = partPoly(d)
								local b = boxed(poly)
								for _, q in near(ALLDECKS, b.x0, b.x1, b.z0, b.z1, 1) do
									if sat(poly, q, 0.5) then
										hit = true
										break
									end
								end
							end
							if hit then break end
						end
						if hit then
							tree:Destroy()
							dropped += 1
						end
					end
				end
			elseif pr.kind == "benches" then
				for _, b in pr.list do
					local g = surfaceAt(b.x, b.z, skip)
					local m = L.model(f, "Bench")
					local cf = CFrame.lookAt(V3(b.x, g, b.z), V3(b.x + b.fx, g, b.z + b.fz))
					local wood = { Material = MAT.Wood, Color = RGB(120, 84, 56), CastShadow = false }
					local iron = { Material = MAT.Metal, Color = RGB(30, 32, 36), CastShadow = false }
					L.part(with(wood, { Name = "Seat", Size = V3(6, 0.4, 2), CFrame = cf * CFrame.new(0, 1.8, 0), Parent = m }))
					L.part(with(wood, { Name = "Back", Size = V3(6, 1.6, 0.3), CFrame = cf * CFrame.new(0, 2.8, 1), Parent = m }))
					L.part(with(iron, { Name = "Legs", Size = V3(0.4, 1.6, 1.8), CFrame = cf * CFrame.new(-2.6, 0.8, 0), Parent = m }))
					L.part(with(iron, { Name = "Legs", Size = V3(0.4, 1.6, 1.8), CFrame = cf * CFrame.new(2.6, 0.8, 0), Parent = m }))
					m:SetAttribute("MX", true)
				end
			elseif pr.kind == "stalls" then
				local cols = { RGB(220, 60, 60), RGB(60, 140, 220), RGB(240, 190, 60), RGB(60, 180, 110), RGB(200, 90, 200) }
				for n, s in pr.list do
					local g = surfaceAt(s.x, s.z, skip)
					local m = L.model(f, "Stall")
					local cf = CFrame.lookAt(V3(s.x, g, s.z), V3(s.x + s.fx, g, s.z + s.fz))
					L.part({ Name = "Table", Size = V3(7, 3, 3.5), CFrame = cf * CFrame.new(0, 1.5, 0), Material = MAT.Wood, Color = RGB(120, 90, 60), CastShadow = false, Parent = m })
					for _, x in { -3.6, 3.6 } do
						L.part({ Name = "Pole", Size = V3(0.3, 7, 0.3), CFrame = cf * CFrame.new(x, 3.5, 2), Material = MAT.Metal, Color = RGB(40, 40, 44), CastShadow = false, Parent = m })
					end
					L.part({ Name = "Canopy", Size = V3(8, 0.3, 5), CFrame = cf * CFrame.new(0, 7.15, 0.4), Material = MAT.Fabric, Color = cols[(n - 1) % #cols + 1], CastShadow = false,
						Parent = m })
					breakable(m, "Umbrella", V3(s.x, g, s.z), V3(s.fx, 0, s.fz), 3.6, 3, 7.3)
				end
			elseif pr.kind == "crates" then
				for _, c in pr.list do
					local g = surfaceAt(c.x, c.z, skip)
					local p = L.part({ Name = "Crate", Size = V3(c.s, c.s, c.s), CFrame = CFrame.new(c.x, g + c.s / 2, c.z) * CFrame.Angles(0, math.rad((c.x * 7 + c.z) % 40), 0),
						Material = MAT.WoodPlanks, Color = RGB(150, 108, 74), CanCollide = false, CanQuery = true, CanTouch = true, CastShadow = false, Tags = { "Breakable" }, Parent = f })
					p:SetAttribute("Kind", "Crate")
				end
			elseif pr.kind == "watertanks" then
				local fill = map.MXBuildings:FindFirstChild("FillNH")
				for _, nm in pr.list do
					local b = fill and fill:FindFirstChild(nm)
					local rect = b and b:GetAttribute("C2Rect")
					if typeof(rect) ~= "string" then
						table.insert(notes, nm .. ": no such fill building, no water tank")
						continue
					end
					local t = string.split(rect, ",")
					local cx, cz, ux, uz, hw, hd = tonumber(t[1]) :: number, tonumber(t[2]) :: number, tonumber(t[3]) :: number, tonumber(t[4]) :: number,
						tonumber(t[5]) :: number, tonumber(t[6]) :: number
					local x = cx + ux * hw * 0.45 - uz * hd * 0.4
					local z = cz + uz * hw * 0.45 + ux * hd * 0.4
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Include
					params.FilterDescendantsInstances = { b }
					-- (its four legs' feet on the roof: the highest of five rays, and all five must find the roof within 1 of it)
					local hits = {}
					for _, o in { { -3.2, -3.2 }, { 3.2, -3.2 }, { -3.2, 3.2 }, { 3.2, 3.2 }, { 0, 0 } } do
						local hit = workspace:Raycast(V3(x + o[1], 1000, z + o[2]), V3(0, -1100, 0), params)
						if hit then table.insert(hits, hit.Position.Y) end
					end
					local top = -math.huge
					for _, y in hits do top = math.max(top, y) end
					local level = #hits == 5
					for _, y in hits do
						if top - y > 1 then level = false end
					end
					if not level or top < 4 then
						table.insert(notes, nm .. ": its roof is not level under the tank's place, no water tank")
						continue
					end
					local m = L.model(f, "WaterTank")
					local wood = { Material = MAT.WoodPlanks, Color = RGB(110, 78, 52), CastShadow = false }
					local iron = { Material = MAT.Metal, Color = RGB(36, 38, 42), CastShadow = false }
					for _, a in { { -3.2, -3.2 }, { 3.2, -3.2 }, { -3.2, 3.2 }, { 3.2, 3.2 } } do
						L.part(with(iron, { Name = "Leg", Size = V3(0.6, 7, 0.6), CFrame = CFrame.new(x + a[1], top + 2.5, z + a[2]), Parent = m }))
					end
					L.part(with(iron, { Name = "Platform", Shape = Enum.PartType.Cylinder, Size = V3(0.6, 10, 10), CFrame = CFrame.new(x, top + 6.3, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = m }))
					L.part(with(wood, { Name = "Tank", Shape = Enum.PartType.Cylinder, Size = V3(10, 9, 9), CFrame = CFrame.new(x, top + 11.6, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = m }))
					L.part(with(iron, { Name = "Lid", Shape = Enum.PartType.Cylinder, Size = V3(1.2, 7, 7), CFrame = CFrame.new(x, top + 17.2, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = m }))
					breakable(m, "Pole", V3(x, top, z), V3(0, 0, -1), 4.6, 6, 17.8)
				end
			end
		end
	end)

	-- THE SWAPS: an unlit catalogue building in each swapped one's footprint, facing as it faced (the Village's dress: NH_097
	-- stands west of avenue 3)
	try("swaps", function()
		local rem = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(NAME)
		for _, nm in Z.swaps or {} do
			local old = rem and rem:FindFirstChild(nm)
			if not (old and old:GetAttribute("Z1Swap")) then
				table.insert(placed, nm .. ": NOT SWAPPED (not put away by \"clear\")")
				continue
			end
			local t = string.split(old:GetAttribute("C2Rect"), ",")
			local front = flat(old:GetAttribute("Z1Front") :: Vector3).Unit
			local lot = { id = nm .. "Z1", cx = tonumber(t[1]), cz = tonumber(t[2]), ux = tonumber(t[3]), uz = tonumber(t[4]), hw = tonumber(t[5]), hd = tonumber(t[6]),
				fx = front.X, fz = front.Z, maxH = math.min(140, (old:GetAttribute("Height") or 140) :: number), district = "Village" }
			local m, what = standBuilding(lot, B)
			table.insert(placed, ("swap %s: %s"):format(nm, if m then what else "NOT BUILT (" .. what .. ")"))
		end
	end)

	-- STOP SIGNS at the new chains' own junctions (the circus's four entries): City 2's builder on the new chains (root
	-- MXWestZ, nodes MXWZ_; no lights); the grid's own junctions with new legs get theirs from 45_signals.lua "apply"
	local signs = ""
	try("stop signs", function()
		signs = C.city2("45_signals.lua", { root = Z.root, prefix = Z.prefix, lights = {}, signals = "SignalsNHZ", stops = "StopSignsNHZ" })
	end)

	C.waypoint("Neon Harbor structure")
	local bp, bl = C.count(B)
	local lp, ll = C.count(LAND)
	local nb = 0
	for _, m in B:GetChildren() do
		if m:IsA("Model") then nb += 1 end
	end
	say("Map.MXBuildings.%s: %s solid bodies (catalogue buildings and part-built ones), %s parts, %s lights", NAME, n0(nb), n0(bp), n0(bl))
	say("Map.MXLand.%s: %s parts, %s lights (bents, sidewalks, pavings, the reservoir, the island, props); trees dropped (branches over a deck): %s",
		NAME, n0(lp), n0(ll), n0(dropped))
	say("stop signs at the circus: %s", signs)
	for _, p in placed do say("  %s", p) end
	for _, n in notes do say("  note: %s", n) end
	for _, f in fails do say("FAILED %s", f) end
	say("then: 80_ridewalls.lua with { \"MXBuildings\", \"%s\" } in its MORE list, build/map/breakables.lua, \"check\"", NAME)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "check" (read only, after "apply")
----------------------------------------------------------------------------------------------------------------------------
local function check(): string
	local B = map.MXBuildings:FindFirstChild(NAME)
	local LAND = map.MXLand:FindFirstChild(NAME)
	assert(B and LAND, "nothing built: \"apply\" first")
	local roads = map.Roads
	local look = 0
	-- 1. no solid part of the buildings, landmarks or bents inside a road's deck, barrier, slip road or court pad, or a
	-- sidewalk (the harbor light stands in pier 1's court and over its deck's end by design)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	local inc = { roads }
	local sw = map.MXLand:FindFirstChild("SidewalksNH")
	if sw then table.insert(inc, sw) end
	op.FilterDescendantsInstances = inc
	local solids = {}
	for _, d in B:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then table.insert(solids, d) end
	end
	local bents = LAND:FindFirstChild("Bents")
	for _, d in (if bents then bents:GetDescendants() else {}) do
		if d:IsA("BasePart") then table.insert(solids, d) end
	end
	local light = B:FindFirstChild("HarborLight")
	local inLanes = {}
	for _, d in solids do
		local mine = light ~= nil and d:IsDescendantOf(light)
		for _, p in workspace:GetPartsInPart(d, op) do
			local k = p.Name
			if (k == "Deck" or k == "Barrier" or k == "Sidewalk" or k == "SlipRoad" or k == "EndPad") and not (mine and (k == "EndPad" or k == "Deck")) then
				table.insert(inLanes, d:GetFullName() .. " / " .. p:GetFullName())
				break
			end
		end
	end
	say("solid parts of this builder's (%s) inside a deck, barrier, slip road, court pad or sidewalk: %s", n0(#solids), n0(#inLanes))
	for i, s in inLanes do
		if i <= 20 then say("  LOOK %s", s) end
	end
	look += #inLanes
	-- 2. every new deck: no terrain at or over its top (rays down from 30 over it every 8 along its middle line, the terrain
	-- alone), and the car's box over it free of this builder's solid parts (the harbor light's left out)
	local terr = RaycastParams.new()
	terr.FilterType = Enum.RaycastFilterType.Include
	terr.FilterDescendantsInstances = { workspace.Terrain }
	terr.IgnoreWater = true
	local mineOnly = OverlapParams.new()
	mineOnly.FilterType = Enum.RaycastFilterType.Include
	mineOnly.FilterDescendantsInstances = { B, LAND }
	local over, boxedN, samples = 0, 0, 0
	for _, n in Z.chains do
		local d = DECK_OF[n]
		for i = 1, #d.secs - 1 do
			local a, b = d.secs[i], d.secs[i + 1]
			local len = (b.c - a.c).Magnitude
			for t = 0, len, 8 do
				local u = t / math.max(len, 1e-9)
				local c = a.c:Lerp(b.c, u)
				local y = a.y + (b.y - a.y) * u
				samples += 1
				local hit = workspace:Raycast(V3(c.X, y + 30, c.Z), V3(0, -60, 0), terr)
				if hit and hit.Position.Y > y - 0.05 then over += 1 end
				for _, p in workspace:GetPartBoundsInBox(CFrame.new(c.X, y + 3, c.Z), V3(8, 5, 8), mineOnly) do
					if p.CanCollide and not (light and p:IsDescendantOf(light)) then
						boxedN += 1
						break
					end
				end
			end
		end
	end
	say("new decks sampled every 8: %s points; terrain at or over the top: %s; this builder's solid parts in the car's box (8 x 5 x 8): %s", n0(samples), n0(over),
		n0(boxedN))
	look += over + boxedN
	-- 3. under the Harbor Line over the three links: rays up from each link's deck under it
	local up = RaycastParams.new()
	up.FilterType = Enum.RaycastFilterType.Include
	up.FilterDescendantsInstances = { roads:FindFirstChild("MXWestZ") }
	local least = math.huge
	for _, o in Z.overpasses do
		for dz = -o.half + 1, o.half - 1, 4 do
			for _, x in { -11130, -11110, -11090 } do
				local hit = workspace:Raycast(V3(x, W.TOP + 0.2, o.z + dz), V3(0, 60, 0), up)
				if hit then least = math.min(least, hit.Position.Y - W.TOP) end
			end
		end
	end
	say("the Harbor Line over E4, E6, E8: the least clear height over their decks %.2f (16 or more)", least)
	if least < 16 then look += 1 end
	-- 4. the quest people: open sky, a Sidewalk under the feet
	local any = RaycastParams.new()
	any.FilterType = Enum.RaycastFilterType.Exclude
	any.FilterDescendantsInstances = {}
	for _, q in { { "NIKO", -11196, -1060 }, { "OPAL", -13345, -1950 } } do
		local sky = workspace:Raycast(V3(q[2], 8, q[3]), V3(0, 400, 0), any)
		local feet = workspace:Raycast(V3(q[2], 5, q[3]), V3(0, -10, 0), any)
		say("%s: open sky %s; under the feet %s", q[1], tostring(sky == nil), if feet then feet.Instance.Name else "nothing")
		if sky or not (feet and feet.Instance.Name == "Sidewalk") then look += 1 end
	end
	-- 5. the props: every stall, water tank, crate, bench and tree of this builder's tagged (benches and trees: by
	-- build/map/breakables.lua, from their names)
	local units, untagged, benches, trees = 0, 0, 0, 0
	for _, d in LAND:GetDescendants() do
		if (d:IsA("Model") and (d.Name == "Stall" or d.Name == "WaterTank")) or (d:IsA("BasePart") and d.Name == "Crate") then
			units += 1
			if not CS:HasTag(d, "Breakable") then untagged += 1 end
		elseif d:IsA("Model") and d.Name == "Bench" then
			benches += 1
			if not CS:HasTag(d, "Breakable") then untagged += 1 end
		elseif d:IsA("Model") and (d.Name == "Tree1" or d.Name == "Tree3") then
			trees += 1
			if not CS:HasTag(d, "Breakable") then untagged += 1 end
		end
	end
	say("stalls, water tanks and crates: %s; benches %s; trees %s; untagged (run build/map/breakables.lua): %s", n0(units), n0(benches), n0(trees), n0(untagged))
	look += untagged
	-- 6. parts and lights within 1,024: the most over a grid every 200 over the city and the docks
	local pts = {}
	for x = -15400, -9600, 200 do
		for z = -3600, 0, 200 do table.insert(pts, { "", V3(x, 0, z) }) end
	end
	local maxP, maxL
	for _, r in densityAt(pts) do
		if not maxP or r.parts > maxP.parts then maxP = r end
		if not maxL or r.lights > maxL.lights then maxL = r end
	end
	say("the most parts within 1,024: %s at (%s, %s), %s lights there", n0(maxP.parts), n0(maxP.x), n0(maxP.z), n0(maxP.lights))
	say("the most lights within 1,024: %s at (%s, %s), %s parts there", n0(maxL.lights), n0(maxL.x), n0(maxL.z), n0(maxL.parts))
	if maxP.parts > 12500 or maxL.lights > 165 then look += 1 end
	say("RESULT: %s things to look at", n0(look))
	return table.concat(out, "\n")
end

if mode == "apply" then
	local state = { finished = false, err = nil, report = "" }
	_G.MX_Struct = state
	task.spawn(function()
		local ok, res = pcall(apply)
		state.err = if ok then nil else tostring(res)
		state.report = if ok then res else ""
		state.finished = true
	end)
	return "Neon Harbor structure started; poll _G.MX_Struct"
end
assert(mode == "check")
return check()
