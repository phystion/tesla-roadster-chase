-- map-expansion/10_clear.lua: clears the region's new decks' beds on today's land (W.Beds: south's two bridges, the
-- mainland's every chain). Moves, never destroys: what it takes goes to ServerStorage.MXRemoved.<W.Records.beds> with
-- attribute MXParent (its old parent's full name).
--   * trees (a Model with a part "Trunk") and lamps (a Model "StreetLamp" / "HighwayLamp" with its "Pole") standing
--     within the deck + 12 of a bed's line where that line is still on land (today's shore, W.OldShore);
--   * the barrier a bed breaks through where it leaves an existing road (`leaves`), within the bed's `across` of its
--     line along its first straight (its first `open` studs where the layout gives that): the Coast highway's outer
--     barrier in its bend (farther from the bend's centre than its centre line) from the fork's start to where it crosses
--     the fork's own barrier: south's Coast Bridge at C150, the mainland's Westway at C003; the mainland's: the Ring's
--     outer barrier and its sound wall at RN_N, the moved beltway's south barrier at C2BS_33. A piece wholly in that
--     opening goes; one that reaches out of it goes too, and its stretch outside is laid again as a copy (attribute MX =
--     the region's tag);
--   * (W.OldWalls) whatever of the old edge walls stands in a bed: every part of those folders whose box meets the deck.
--   * (W.PaintOut) the old roads' paint a new road makes wrong (the mainland: the Midway's stop line where the Eastway
--     carries on): each painted stroke lying along the layout's line (a Frame "Line" in a SurfaceGui "Paint" on the road
--     part under it: build/map/lib.lua's paintSeg), across it. Its part's name is not unique among its neighbours', so
--     the record keeps the very SurfaceGui it came from (an ObjectValue "PaintOut" holding the frames).
--   * (W.EndWalls) the end wall of an older region's highway that a road of this region carries on (the west's sea
--     bridge from the mainland's Westway, the east's from its Eastway): the part "EndWall" with attribute MXEnd that
--     city2/40_roads.lua laid across the deck's end (chain option endWall), in each road folder the layout names by its
--     path under Map, as a bed's `leaves`: W.EndWalls = { { "Roads", "MXMain", "WestwayStub1" } }.
--   * (W.BedProps; 2026-11-22, contract U1) the old map's own props in a bed that are none of the above (the sky's road
--     up crosses the beach: Map.Coast.Boardwalk's Deck / Post / Rail pieces and benches, Map.Coast.Beach's umbrellas,
--     hut and palm): per row { path = the folder under Map, box = { x0, x1, z0, z1 } }, every child of that folder (a
--     part, or a model taken whole) any of whose parts reaches into the box, at any height. Moved as everything else.
-- (So city2/40_roads.lua's lamp culling under raised decks finds nothing on today's land: it takes lamps within 53 of a
-- raised deck's line.)
--   mode "dry" (lists each thing with its path and place; with W.TallestInBeds, per bed the tallest terrain and the
--   tallest thing over its deck's line) | "apply" | "paint" (only the paint strokes: where "apply" ran before they were
--   named) | "undo" (the copies out, everything put back)
local C, mode = ...
local W = C.world()
local map = C.map
local V3 = Vector3.new
local TAG, RECORD = C.tag, W.Records.beds
-- a deck's half width where the bed gives none (south's bridges; a bridge's own halfAt where it is narrower); beside it a
-- tree goes within TREE (its crown), a lamp only where it would stand on the deck's edge (the road's own lamps behind
-- its barriers stay)
local HALF, TREE, LAMP = 96 / 2, 12, 2
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local function place(v: Vector3): string
	return ("(%.0f, %.0f, %.0f)"):format(v.X, v.Y, v.Z)
end

if mode == "undo" then
	C.waypoint("Before " .. C.label .. " clear (undo)")
	local copies, back = 0, 0
	for _, d in map.Roads:GetDescendants() do
		if d:GetAttribute("MX") == TAG then
			d:Destroy()
			copies += 1
		end
	end
	for _, c in C.removed(RECORD):GetChildren() do
		if c:IsA("ObjectValue") and c.Name == "PaintOut" then
			assert(c.Value, "the SurfaceGui a paint stroke came from is gone")
			for _, f in c:GetChildren() do f.Parent = c.Value end
			c:Destroy()
		else
			C.putBack(c)
		end
		back += 1
	end
	C.waypoint(C.label .. " clear (undo)")
	return ("undo: %d put back, %d copies removed"):format(back, copies)
end
assert(mode == "dry" or mode == "apply" or mode == "paint", "mode: dry | apply | paint | undo")

local picked: { [Instance]: string } = {} -- tree / lamp model / old wall part -> what it is
local cuts = {} -- { part, lo, hi }: a barrier piece and the stretch of it (0..1 along it) in the opening
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Include
op.FilterDescendantsInstances = { map }
local mine = { map.Roads:FindFirstChild(C.rootName), map:FindFirstChild("Bounds") }
local function ours(p: Instance): boolean
	if p:GetAttribute("MX") then return true end
	for _, o in mine do
		if o and p:IsDescendantOf(o) then return true end
	end
	return false
end

-- THE PAINT STROKES (W.PaintOut): each frame painted on an old road part near a stroke's line whose centre lies on that
-- line (to half its width), within its length, and whose long axis runs along it. A frame's place on its face is the
-- inverse of lib's paintSeg: Scale of the face's canvas from the face's corner, along its ex / ey axes (L.PAINT_FACE).
local L = C.lib()
local function absDot(a: Vector3, b: Vector3): number
	return math.abs(a.X * b.X) + math.abs(a.Y * b.Y) + math.abs(a.Z * b.Z)
end
local strokes = {} -- { frame, gui, what, at }
do
	local rop = OverlapParams.new()
	rop.FilterType = Enum.RaycastFilterType.Include
	rop.FilterDescendantsInstances = { map.Roads }
	for _, s in W.PaintOut or {} do
		local a, b = flat(s.a), flat(s.b)
		local len = (b - a).Magnitude
		local d = (b - a).Unit
		local n = V3(-d.Z, 0, d.X)
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt((a + b) / 2, b), V3(4, 20, len + 4), rop) do
			if ours(part) then continue end
			for _, g in part:GetChildren() do
				local f = g:IsA("SurfaceGui") and g.Name == "Paint" and L.PAINT_FACE[g.Face]
				if not f then continue end
				local fw, fh = absDot(part.Size, f.ex), absDot(part.Size, f.ey)
				local origin = f.n * (absDot(part.Size, f.n) / 2) - f.ex * (fw / 2) - f.ey * (fh / 2)
				for _, fr in g:GetChildren() do
					if not (fr:IsA("Frame") and fr.Name == "Line") then continue end
					local c = flat(part.CFrame:PointToWorldSpace(origin + f.ex * (fr.Position.X.Scale * fw) + f.ey * (fr.Position.Y.Scale * fh)))
					local th = math.rad(fr.Rotation)
					local axis = flat(part.CFrame:VectorToWorldSpace(f.ex * math.cos(th) + f.ey * math.sin(th)))
					local along = (c - a):Dot(d)
					if math.abs((c - a):Dot(n)) <= s.width / 2 and along >= -0.5 and along <= len + 0.5 and axis.Magnitude > 0.5
						and math.abs(axis.Unit:Dot(d)) > 0.99 then
						table.insert(strokes, { frame = fr, gui = g, what = s.what, at = c })
					end
				end
			end
		end
	end
end
-- out into the record, per SurfaceGui one ObjectValue "PaintOut" (its Value the gui) holding its frames
local function takeStrokes()
	local holders = {}
	for _, s in strokes do
		local h = holders[s.gui]
		if not h then
			h = Instance.new("ObjectValue")
			h.Name = "PaintOut"
			h.Value = s.gui
			h:SetAttribute("What", s.what)
			h.Parent = C.removed(RECORD)
			holders[s.gui] = h
		end
		s.frame.Parent = h
	end
end
local function strokeLines()
	for _, s in strokes do
		say("paint (%s) a stroke on %s at %s", s.what, (s.gui.Parent :: Instance):GetFullName(), place(s.at))
	end
end
if mode == "paint" then
	strokeLines()
	C.waypoint("Before " .. C.label .. " clear (paint)")
	takeStrokes()
	C.waypoint(C.label .. " clear (paint)")
	table.insert(out, 1, ("PAINT: %d strokes moved to ServerStorage.MXRemoved.%s"):format(#strokes, RECORD))
	return table.concat(out, "\n")
end

-- the old edge walls' folders, for the walls standing in a bed (their parts are the folders' own children)
local walls = {}
for _, name in (if W.OldWalls and W.OldWalls.inBeds then W.OldWalls.folders else {}) do
	local f = map:FindFirstChild(name)
	if f then table.insert(walls, f) end
end
local wop = OverlapParams.new()
wop.FilterType = Enum.RaycastFilterType.Include
wop.FilterDescendantsInstances = walls
local tall = {} -- (W.TallestInBeds) per bed: { terrain = { over, at }, thing = { over, path } }
for _, b in W.Beds do
	-- trees, lamps and old walls, segment by segment while the line is on land
	local half = b.half or HALF
	local along = 0 -- studs along the bed to the segment's end
	local top = { terrain = { -math.huge, nil }, thing = { -math.huge, nil } }
	for i = 2, #b.pts do
		local a, e = flat(b.pts[i - 1]), flat(b.pts[i])
		if math.min(a.Z, e.Z) >= W.OldShore + half + TREE then break end
		local u, len = (e - a).Unit, (e - a).Magnitude
		local r = V3(-u.Z, 0, u.X)
		local from = along
		along += len
		local function inBed(p: Vector3, clear: number): boolean
			local d = flat(p) - a
			local w = if b.halfAt then b.halfAt(from + d:Dot(u)) else half
			return math.abs(d:Dot(r)) <= w + clear and d:Dot(u) >= 0 and d:Dot(u) <= len
		end
		local mid = (a + e) / 2
		local deckY = (b.pts[i - 1].Y + b.pts[i].Y) / 2
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 45, 0), e + V3(0, 45, 0)), V3(2 * (half + TREE) + 4, 100, len + 4), op) do
			if ours(part) then continue end
			local m = part.Parent
			if part.Name == "Trunk" then
				local tree = part:FindFirstAncestorOfClass("Model")
				if tree and inBed(part.Position, TREE) then picked[tree] = "tree" end
			elseif part.Name == "Pole" and m and m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp") and inBed(part.Position, LAMP) then
				picked[m] = "lamp"
			elseif W.TallestInBeds and not part:IsDescendantOf(map.Roads) and inBed(part.Position, 0) then
				local over = part.Position.Y + part.Size.Y / 2 - deckY
				if over > top.thing[1] then top.thing = { over, part:GetFullName() } end
			end
		end
		if #walls > 0 then
			for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 450, 0), e + V3(0, 450, 0)), V3(2 * half + 4, 1100, len), wop) do
				if part.Parent and table.find(walls, part.Parent) and not part:GetAttribute("MX") then picked[part] = "old wall" end
			end
		end
		if W.TallestInBeds then
			for s = 0, len, 16 do
				local p = a + u * s
				local g = C.groundY(p.X, p.Z)
				local y = b.pts[i - 1].Y + (b.pts[i].Y - b.pts[i - 1].Y) * s / len
				if g and g - y > top.terrain[1] then top.terrain = { g - y, p } end
			end
		end
	end
	tall[b] = top
	-- the barrier it breaks through: the opening along its first straight
	if b.leaves then
		local o = flat(b.pts[1])
		local u = (flat(b.pts[2]) - o).Unit
		local r = V3(-u.Z, 0, u.X)
		local len = 0
		for i = 2, #b.pts do
			if math.abs((flat(b.pts[i]) - o):Dot(r)) > 0.5 then break end
			len = (flat(b.pts[i]) - o):Dot(u)
		end
		len = math.min(len, b.open or len)
		local road: Instance? = map
		for _, seg in b.leaves do road = road and road:FindFirstChild(seg) end
		assert(road, b.name .. ": the road it leaves is not in the map")
		local rop = OverlapParams.new()
		rop.FilterType = Enum.RaycastFilterType.Include
		rop.FilterDescendantsInstances = { road }
		for _, p in workspace:GetPartBoundsInBox(CFrame.lookAt(o + u * len / 2, o + u * len), V3(2 * b.across + 8, 40, len + 8), rop) do
			-- the game's highway barrier (2 x 4.2) and the Ring's sound wall over it (0.4 x 5.4)
			local barrier = p:IsA("Part") and ((p.MaterialVariant == "DP Barrier" and math.abs(p.Size.X - 2) < 0.01 and math.abs(p.Size.Y - 4.2) < 0.25)
				or (p.Name == "SoundWall" and math.abs(p.Size.X - 0.4) < 0.01))
			if not barrier or ours(p) then continue end
			if b.bend and (flat(p.Position) - V3(b.bend.x, 0, b.bend.z)).Magnitude <= b.bend.r then continue end
			-- the piece's middle line, clipped to the opening: 0 <= along <= len, |across| <= the bed's `across`
			local e0, e1 = flat(p.Position - p.CFrame.LookVector * p.Size.Z / 2), flat(p.Position + p.CFrame.LookVector * p.Size.Z / 2)
			local lo, hi = 0, 1
			local function keep(v0: number, v1: number, min: number, max: number)
				if math.abs(v1 - v0) < 1e-6 then
					if v0 < min or v0 > max then lo, hi = 1, 0 end
					return
				end
				local sa, sb = (min - v0) / (v1 - v0), (max - v0) / (v1 - v0)
				lo, hi = math.max(lo, math.min(sa, sb)), math.min(hi, math.max(sa, sb))
			end
			keep((e0 - o):Dot(u), (e1 - o):Dot(u), 0, len)
			keep((e0 - o):Dot(r), (e1 - o):Dot(r), -b.across, b.across)
			-- (a piece reaching in only by its joint, as the Coast's last beach piece does by 2 at C150, stays)
			if (hi - lo) * p.Size.Z > 4 then table.insert(cuts, { p, lo, hi }) end
		end
	end
end
-- (W.EndWalls) the end wall across an older highway's deck where a road of this region carries it on
for _, path in W.EndWalls or {} do
	local f: Instance? = map
	for _, seg in path do f = f and f:FindFirstChild(seg) end
	assert(f, "an end wall's road is not in the map: Map." .. table.concat(path, "."))
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and p.Name == "EndWall" and p:GetAttribute("MXEnd") then picked[p] = "end wall" end
	end
end
-- (2026-11-22, contract U1) (W.BedProps) the old map's props in a bed's boxes: the folder's child each part found is in
for _, b in W.BedProps or {} do
	local f: Instance? = map
	for _, seg in b.path do f = f and f:FindFirstChild(seg) end
	assert(f, "a bed's props folder is not in the map: Map." .. table.concat(b.path, "."))
	local bx = b.box
	local pop = OverlapParams.new()
	pop.FilterType = Enum.RaycastFilterType.Include
	pop.FilterDescendantsInstances = { f }
	for _, part in workspace:GetPartBoundsInBox(CFrame.new((bx.x0 + bx.x1) / 2, 0, (bx.z0 + bx.z1) / 2), V3(bx.x1 - bx.x0, 2000, bx.z1 - bx.z0), pop) do
		local unit: Instance = part
		while unit.Parent ~= f do unit = unit.Parent :: Instance end
		if not picked[unit] and not unit:GetAttribute("MX") then picked[unit] = "beach prop" end
	end
end

-- what is laid again: each cut piece's stretches outside the opening, 3 studs or more
local copies = {}
for _, c in cuts do
	local p, lo, hi = c[1], c[2], c[3]
	for _, k in { { 0, lo }, { hi, 1 } } do
		local n = (k[2] - k[1]) * p.Size.Z
		if n >= 3 then table.insert(copies, { part = p, len = n, centre = p.Position + p.CFrame.LookVector * ((k[1] + k[2]) / 2 - 0.5) * p.Size.Z }) end
	end
end
local names, oldWalls, endWalls, beach = {}, 0, 0, 0
for inst, what in picked do
	table.insert(names, inst)
	if what == "old wall" then oldWalls += 1 elseif what == "end wall" then endWalls += 1 elseif what == "beach prop" then beach += 1 end -- (beach: contract U1)
end
table.sort(names, function(x, y) return x:GetFullName() < y:GetFullName() end)
for _, inst in names do
	local at = if inst:IsA("Model") then inst:GetPivot().Position else (inst :: BasePart).Position
	say("%s %s at %s", picked[inst], inst:GetFullName(), place(at))
end
for _, c in cuts do
	say("barrier %s at %s, %.0f long: %.0f of it in the opening", c[1]:GetFullName(), place(c[1].Position), c[1].Size.Z, (c[3] - c[2]) * c[1].Size.Z)
end
if W.TallestInBeds then
	for _, b in W.Beds do
		local t = tall[b]
		say("bed %s: terrain at most %s over its deck's line%s; the tallest other thing in it %s", b.name,
			if t.terrain[2] then ("%.1f"):format(t.terrain[1]) else "(none found)", if t.terrain[2] then " at " .. place(t.terrain[2]) else "",
			if t.thing[2] then ("%.1f over the deck: %s"):format(t.thing[1], t.thing[2]) else "(none)")
	end
end
strokeLines()
say("%d trees and lamps%s%s%s and %d barrier pieces to move, %d copies to lay%s", #names - oldWalls - endWalls - beach,
	if #walls > 0 then (", %d old wall parts"):format(oldWalls) else "",
	if W.EndWalls then (", %d end walls"):format(endWalls) else "",
	if W.BedProps then (", %d props of the old beach"):format(beach) else "", #cuts, #copies, -- (2026-11-22, contract U1)
	if W.PaintOut then (", %d paint strokes"):format(#strokes) else "")
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing moved)")
	return table.concat(out, "\n")
end

C.waypoint("Before " .. C.label .. " clear")
for _, k in copies do
	local c = k.part:Clone()
	c.Size = V3(c.Size.X, c.Size.Y, k.len)
	c.CFrame = k.part.CFrame.Rotation + k.centre
	c:SetAttribute("MX", TAG)
	c.Parent = k.part.Parent
end
for _, inst in names do C.takeOut(inst, RECORD) end
for _, c in cuts do C.takeOut(c[1], RECORD) end
takeStrokes()
C.waypoint(C.label .. " clear")
table.insert(out, 1, ("APPLIED: %d moved to ServerStorage.MXRemoved.%s, %d copies laid"):format(#names + #cuts + #strokes, RECORD, #copies))
return table.concat(out, "\n")
