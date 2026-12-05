-- map-expansion/10_clear.lua: clears the two bridges' beds on today's land. Moves, never destroys: what it takes goes to
-- ServerStorage.MXRemoved.Beds with attribute MXParent (its old parent's full name).
--   * trees (a Model with a part "Trunk") and lamps (a Model "StreetLamp" / "HighwayLamp" with its "Pole") standing
--     within the deck + 12 of the bridge's line where that line is still on land (today's shore, W.OldShore);
--   * the barrier the bridge breaks through where it leaves its road, within the bridge's `across` of its line along its
--     first straight (its first `open` studs where the layout gives that): the Coast highway's outer barrier in its bend
--     from C150 to where it crosses the bridge's own (farther from the bend's centre than its centre line), and the
--     beltway's south barrier at C2BS_33. A piece wholly in that opening goes; one that reaches out of it goes too, and
--     its stretch outside is laid again as a copy (attribute MX = "south").
-- (So city2/40_roads.lua's lamp culling under the raised bridges finds nothing on today's land: it takes lamps within 53
-- of a raised deck's line.)
--   mode "dry" (lists each thing with its path and place) | "apply" | "undo" (the copies out, everything put back)
local C, mode = ...
local W = C.world()
local map = C.map
local V3 = Vector3.new
-- the deck's half width (a bridge's own halfAt where it is narrower); beside it a tree goes within TREE (its crown), a
-- lamp only where it would stand on the deck's edge (the road's own lamps behind its barriers stay)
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
		if d:GetAttribute("MX") == "south" then
			d:Destroy()
			copies += 1
		end
	end
	for _, c in C.removed("Beds"):GetChildren() do
		C.putBack(c)
		back += 1
	end
	C.waypoint(C.label .. " clear (undo)")
	return ("undo: %d put back, %d copies removed"):format(back, copies)
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")

local picked: { [Instance]: string } = {} -- tree / lamp model -> what it is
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
for _, b in W.Bridges do
	-- trees and lamps, segment by segment while the line is on land
	local along = 0 -- studs along the bridge to the segment's end
	for i = 2, #b.pts do
		local a, e = flat(b.pts[i - 1]), flat(b.pts[i])
		if math.min(a.Z, e.Z) >= W.OldShore + HALF + TREE then break end
		local u, len = (e - a).Unit, (e - a).Magnitude
		local r = V3(-u.Z, 0, u.X)
		local from = along
		along += len
		local function inBed(p: Vector3, clear: number): boolean
			local d = flat(p) - a
			local half = if b.halfAt then b.halfAt(from + d:Dot(u)) else HALF
			return math.abs(d:Dot(r)) <= half + clear and d:Dot(u) >= 0 and d:Dot(u) <= len
		end
		local mid = (a + e) / 2
		for _, part in workspace:GetPartBoundsInBox(CFrame.lookAt(mid + V3(0, 45, 0), e + V3(0, 45, 0)), V3(2 * (HALF + TREE) + 4, 100, len + 4), op) do
			if ours(part) then continue end
			local m = part.Parent
			if part.Name == "Trunk" then
				local tree = part:FindFirstAncestorOfClass("Model")
				if tree and inBed(part.Position, TREE) then picked[tree] = "tree" end
			elseif part.Name == "Pole" and m and m:IsA("Model") and (m.Name == "StreetLamp" or m.Name == "HighwayLamp") and inBed(part.Position, LAMP) then
				picked[m] = "lamp"
			end
		end
	end
	-- the barrier it breaks through: the opening along its first straight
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
		local barrier = p:IsA("Part") and p.MaterialVariant == "DP Barrier" and math.abs(p.Size.X - 2) < 0.01 and math.abs(p.Size.Y - 4.2) < 0.25
		if not barrier or ours(p) then continue end
		if b.bend and (flat(p.Position) - V3(b.bend.x, 0, b.bend.z)).Magnitude <= b.bend.r then continue end
		-- the piece's middle line, clipped to the opening: 0 <= along <= len, |across| <= the bridge's `across`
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

-- what is laid again: each cut piece's stretches outside the opening, 3 studs or more
local copies = {}
for _, c in cuts do
	local p, lo, hi = c[1], c[2], c[3]
	for _, k in { { 0, lo }, { hi, 1 } } do
		local n = (k[2] - k[1]) * p.Size.Z
		if n >= 3 then table.insert(copies, { part = p, len = n, centre = p.Position + p.CFrame.LookVector * ((k[1] + k[2]) / 2 - 0.5) * p.Size.Z }) end
	end
end
local names = {}
for inst in picked do table.insert(names, inst) end
table.sort(names, function(x, y) return x:GetFullName() < y:GetFullName() end)
for _, inst in names do say("%s %s at %s", picked[inst], inst:GetFullName(), place(inst:GetPivot().Position)) end
for _, c in cuts do
	say("barrier %s at %s, %.0f long: %.0f of it in the opening", c[1]:GetFullName(), place(c[1].Position), c[1].Size.Z, (c[3] - c[2]) * c[1].Size.Z)
end
say("%d trees and lamps and %d barrier pieces to move, %d copies to lay", #names, #cuts, #copies)
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing moved)")
	return table.concat(out, "\n")
end

C.waypoint("Before " .. C.label .. " clear")
for _, k in copies do
	local c = k.part:Clone()
	c.Size = V3(c.Size.X, c.Size.Y, k.len)
	c.CFrame = k.part.CFrame.Rotation + k.centre
	c:SetAttribute("MX", "south")
	c.Parent = k.part.Parent
end
for _, inst in names do C.takeOut(inst, "Beds") end
for _, c in cuts do C.takeOut(c[1], "Beds") end
C.waypoint(C.label .. " clear")
table.insert(out, 1, ("APPLIED: %d moved to ServerStorage.MXRemoved.Beds, %d copies laid"):format(#names + #cuts, #copies))
return table.concat(out, "\n")
