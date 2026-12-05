-- build/map/overlaps.lua: no two visible surfaces of the map sit in one plane (2026-11-03, user: "within the map
-- especially visible on the ground and in barriers, make sure there arent overlapping parts in the map. Use judgement
-- when determining if an overlapping part is reasonable to make not overlap or not. But there are a lot of this").
-- Two faces in one plane flicker against each other (z-fighting). Run after every builder, before ridewalls.lua
-- (order: ... finish -> breakables -> overlaps -> ridewalls -> bounds -> verify). Re-running is safe: what was fixed is
-- no longer found. It looks at plain block parts only: not MeshParts (their box says nothing about their surface),
-- not wedges, cylinders or props (Breakable: they fall over anyway).
--
--   _G.OverlapMode = "dry" (default: changes nothing, says what it would do) | "apply" | "undo"
--                    | "holes" (says what a trim left unfilled) | "fill" (puts those back; "apply" ends with it)
--
-- What counts: faces looking the same way, under MinSep apart, overlapping by MinArea or more, that can be seen (a look
-- from in front of the overlap reaches it past everything else). Left alone, on purpose: what can't be seen (buried,
-- behind something, under the ground), plain faces of one colour (SmoothPlastic / Neon: nothing to see flicker),
-- surfaces already MinSep or more apart.
--
-- The fix, in this order, so as little as possible moves:
--   1. TRIM, no surface moves at all. Same direction, and the overlap can be cut off square: the joint of a chain (a
--      barrier panel and the next: they meet in the middle), or a piece running into another (a pier's deck into its
--      head: it stops at the edge).
--   2. NUDGE, by Sep. Exactly level: the smaller of the two stands Sep proud of the other, so what is on top stays on
--      top and nothing is hidden. Already a little apart: their order stays. A chain round a curve alternates.
--   3. FILL. What a trim cut off must stay filled: see fillHoles.
-- (Run by hand once after this pass on 2026-11-03, not in here: Map.Roads Corner parts stood a builder's 0.03 over the
-- sidewalks; raised to 0.05. Roads' builder should make them 0.05.)
-- Protected, never changed (the other one moves): stunt surfaces (Stick, Ramp; a step on one can stop a car), LoopSegment
-- (GuideAxis; its sides may move), a part with its own RideFaces (stored in its space). A rail is no surface: not
-- protected. Attribute OverlapWas on a changed part: its size and position before.

local CollectionService = game:GetService("CollectionService")
local Workspace = workspace

local MODE = _G.OverlapMode or "dry"
local MinSep = 0.03 -- closer than this flickers
local Sep = 0.04 -- what a nudge leaves (a tyre doesn't notice: kerb lips of 0.06-0.24 are driven at full speed)
local MinArea = 0.25 -- studs^2
local Touch = 0.002 -- a trim leaves this much overlap: no crack of sky at the joint, and too thin to see flicker
local Apart = 0.02 -- this far apart, the order of the two is meant (a rail drifting 0.006 a piece round a loop isn't)
local Parallel = 0.99999 -- trimmed only when the two are this square to each other (0.25 degrees)
local Facing = 0.9995 -- faces this parallel can flicker
local WAS = "OverlapWas"

local map = Workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

local function hasTag(inst: Instance, tags: { string }): boolean
	local cur: Instance? = inst
	while cur and cur ~= Workspace do
		for _, t in tags do
			if CollectionService:HasTag(cur, t) then
				return true
			end
		end
		cur = cur.Parent
	end
	return false
end

if MODE == "undo" then
	local n = 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(WAS)
			if type(was) == "string" then
				local v = string.split(was, ",")
				d.Size = Vector3.new(tonumber(v[1]), tonumber(v[2]), tonumber(v[3]))
				d.Position = Vector3.new(tonumber(v[4]), tonumber(v[5]), tonumber(v[6]))
				d:SetAttribute(WAS, nil)
				n += 1
			end
		end
	end
	return string.format("overlaps: undone on %d parts", n)
end

-- working copies: nothing is touched until the end
local shadows = {}
local skipped = { mesh = 0, shape = 0, invisible = 0, prop = 0, loose = 0 }
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		if d.Transparency >= 0.99 then
			skipped.invisible += 1
		elseif d:IsA("MeshPart") then
			skipped.mesh += 1
		elseif not d:IsA("Part") or d.Shape ~= Enum.PartType.Block or d:FindFirstChildWhichIsA("DataModelMesh") then
			skipped.shape += 1
		elseif not d.Anchored then
			skipped.loose += 1
		elseif hasTag(d, { "Breakable" }) then
			skipped.prop += 1
		else
			table.insert(shadows, {
				part = d,
				cf = d.CFrame,
				size = d.Size,
				protected = d.Name ~= "LoopRail" and (hasTag(d, { "Stick", "Ramp" }) or d.Name == "LoopSegment" or d:GetAttribute("GuideAxis") ~= nil or d:GetAttribute("RideFaces") ~= nil),
				changed = false,
				moved = {}, -- [axis * sign] = studs this face has moved, nudges only
			})
		end
	end
end

local function axes(s)
	return { s.cf.RightVector, s.cf.UpVector, s.cf.LookVector }
end
local function halves(s)
	return { s.size.X / 2, s.size.Y / 2, s.size.Z / 2 }
end

-- a face: its centre, normal and half sizes along two axes of its part
local function faceOf(s, axis: number, sign: number)
	local A, H = axes(s), halves(s)
	local u, v = axis % 3 + 1, (axis + 1) % 3 + 1
	local n = A[axis] * sign
	return { c = s.cf.Position + n * H[axis], n = n, u = A[u], v = A[v], hu = H[u], hv = H[v] }
end

local function clip(poly, ax, ay, bx, by)
	local out = {}
	local n = #poly
	for i = 1, n do
		local p, q = poly[i], poly[i % n + 1]
		local sp = (bx - ax) * (p.y - ay) - (by - ay) * (p.x - ax)
		local sq = (bx - ax) * (q.y - ay) - (by - ay) * (q.x - ax)
		if sp >= 0 then
			table.insert(out, p)
		end
		if (sp >= 0) ~= (sq >= 0) then
			local t = sp / (sp - sq)
			table.insert(out, { x = p.x + (q.x - p.x) * t, y = p.y + (q.y - p.y) * t })
		end
	end
	return out
end

-- the overlap of two faces: signed distance B - A along A's normal, area, points of it in A's plane coordinates
local function overlap(A, B)
	local function toA(q: Vector3)
		local r = q - A.c
		return { x = r:Dot(A.u), y = r:Dot(A.v) }
	end
	local rect = {
		toA(B.c + B.u * B.hu + B.v * B.hv),
		toA(B.c + B.u * B.hu - B.v * B.hv),
		toA(B.c - B.u * B.hu - B.v * B.hv),
		toA(B.c - B.u * B.hu + B.v * B.hv),
	}
	local turn = 0
	for i = 1, 4 do
		local p, q = rect[i], rect[i % 4 + 1]
		turn += p.x * q.y - q.x * p.y
	end
	if turn < 0 then
		rect = { rect[4], rect[3], rect[2], rect[1] }
	end
	local poly = rect
	local cu, cv = A.hu, A.hv
	for _, e in { { -cu, -cv, cu, -cv }, { cu, -cv, cu, cv }, { cu, cv, -cu, cv }, { -cu, cv, -cu, -cv } } do
		if #poly == 0 then
			break
		end
		poly = clip(poly, e[1], e[2], e[3], e[4])
	end
	local area = 0
	local n = #poly
	for i = 1, n do
		local p, q = poly[i], poly[i % n + 1]
		area += p.x * q.y - q.x * p.y
	end
	return (B.c - A.c):Dot(A.n), math.abs(area) / 2, poly
end

-- the pairs: a grid of world boxes
local CELL = 80
local grid = {}
local boxes = {}
for i, s in shadows do
	local A, H = axes(s), halves(s)
	local e = Vector3.new(
		math.abs(A[1].X) * H[1] + math.abs(A[2].X) * H[2] + math.abs(A[3].X) * H[3],
		math.abs(A[1].Y) * H[1] + math.abs(A[2].Y) * H[2] + math.abs(A[3].Y) * H[3],
		math.abs(A[1].Z) * H[1] + math.abs(A[2].Z) * H[2] + math.abs(A[3].Z) * H[3]
	)
	local c = s.cf.Position
	local b = { lo = c - e, hi = c + e }
	boxes[i] = b
	for gx = math.floor(b.lo.X / CELL), math.floor(b.hi.X / CELL) do
		for gz = math.floor(b.lo.Z / CELL), math.floor(b.hi.Z / CELL) do
			local k = gx .. "," .. gz
			local cell = grid[k]
			if not cell then
				cell = {}
				grid[k] = cell
			end
			table.insert(cell, i)
		end
	end
end

local PLAIN = { [Enum.Material.SmoothPlastic] = true, [Enum.Material.Neon] = true }
local function sameLook(a: BasePart, b: BasePart): boolean
	if a.Material ~= b.Material or not PLAIN[a.Material] then
		return false
	end
	return (Vector3.new(a.Color.R, a.Color.G, a.Color.B) - Vector3.new(b.Color.R, b.Color.G, b.Color.B)).Magnitude < 0.02
end

-- FILL. A trim is right only while what it cut off stays filled: both walls of a corner each stopping at the other left
-- the corner post out (the tuning shop stood on four notched corners until a before / after shot showed it, 2026-11-03).
-- What was cut off (OverlapWas against now, thicker than any nudge) is sampled; a face with a spot nothing fills goes back
-- where it was, smallest cut first, so the neighbour's cut is filled by it and stays. Its own grid of every part: a spatial
-- query skips CanQuery off parts (facade glass, road undersides) and calls those holes.
local Thick = 0.13 -- more than 3 levels of nudge: a trim's doing
local function pick(v: Vector3, k: number): number
	return if k == 1 then v.X elseif k == 2 then v.Y else v.Z
end
local function fillHoles(doFill: boolean): string
	local CELLS = 40
	local cells = {}
	local rested = os.clock()
	local function rest()
		if os.clock() - rested > 0.03 then
			task.wait()
			rested = os.clock()
		end
	end
	local function cellAt(x: number, z: number)
		return cells[math.floor(x / CELLS) * 100000 + math.floor(z / CELLS)]
	end
	local function file(o: BasePart)
		local cf, h = o.CFrame, o.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local ex = math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z
		local ey = math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z
		local ez = math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
		local c = cf.Position
		local it = {
			part = o,
			block = o:IsA("Part") and o.Shape == Enum.PartType.Block and not o:FindFirstChildWhichIsA("DataModelMesh") and o.Transparency < 0.3,
			x0 = c.X - ex - 0.01,
			x1 = c.X + ex + 0.01,
			y0 = c.Y - ey - 0.01,
			y1 = c.Y + ey + 0.01,
			z0 = c.Z - ez - 0.01,
			z1 = c.Z + ez + 0.01,
		}
		for gx = math.floor(it.x0 / CELLS), math.floor(it.x1 / CELLS) do
			for gz = math.floor(it.z0 / CELLS), math.floor(it.z1 / CELLS) do
				local key = gx * 100000 + gz
				local cell = cells[key]
				if not cell then
					cell = {}
					cells[key] = cell
				end
				table.insert(cell, it)
			end
		end
	end
	-- what fills this spot, apart from own: "block", "other" (a mesh's box, a wedge, something see-through: can't tell) or nil
	local function filled(p: Vector3, own: BasePart, solidOnly: boolean?): string?
		local cell = cellAt(p.X, p.Z)
		local other = nil
		if cell then
			for _, it in cell do
				if it.part ~= own and p.X >= it.x0 and p.X <= it.x1 and p.Y >= it.y0 and p.Y <= it.y1 and p.Z >= it.z0 and p.Z <= it.z1 and (not solidOnly or it.part.CanCollide) then
					local q = it.part.CFrame:PointToObjectSpace(p)
					local h = it.part.Size / 2
					if math.abs(q.X) <= h.X + 0.005 and math.abs(q.Y) <= h.Y + 0.005 and math.abs(q.Z) <= h.Z + 0.005 then
						if it.block then
							return "block"
						end
						other = "other"
					end
				end
			end
		end
		return other
	end
	local function buried(p: Vector3): boolean
		local a = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
		local mats, occ = Workspace.Terrain:ReadVoxels(Region3.new(a, a + Vector3.new(4, 4, 4)), 4)
		return mats[1][1][1] ~= Enum.Material.Air and occ[1][1][1] > 0.5
	end
	-- how far this face stands inside where it was
	local function cutOf(row): number
		local c = row.frame:PointToObjectSpace(row.part.Position)
		local now = pick(c, row.k) + row.s * pick(row.part.Size, row.k) / 2
		return (row.s * pick(row.was, row.k) / 2 - now) * row.s
	end
	-- across a cut: every 2 studs or so, at most 13, not at the very edge (a neighbour's nudge moves that)
	local function spots(len: number): { number }
		local margin = math.max(0.05, len * 0.05)
		if len <= margin * 2 then
			return { 0 }
		end
		local n = math.clamp(math.ceil((len - margin * 2) / 2), 1, 12)
		local out = {}
		for i = 0, n do
			table.insert(out, -len / 2 + margin + (len - margin * 2) * i / n)
		end
		return out
	end
	-- -> spots nothing fills, spots only a mesh's box or the like fills, spots no solid part fills on a solid part, how many, the first hole
	local function scan(row): (number, number, number, number, Vector3?)
		local cut = cutOf(row)
		if cut <= Thick then
			return 0, 0, 0, 0, nil
		end
		local k, s = row.k, row.s
		local u, w = k % 3 + 1, (k + 1) % 3 + 1
		local outer = s * pick(row.was, k) / 2
		local holes, others, loose, total = 0, 0, 0, 0
		local at = nil
		local solid = row.part.CanCollide
		for _, a in spots(pick(row.was, u)) do
			for _, b in spots(pick(row.was, w)) do
				for _, t in { 0.25, 0.75 } do
					local q = { 0, 0, 0 }
					q[k] = outer - s * cut * t
					q[u] = a
					q[w] = b
					local p = row.frame:PointToWorldSpace(Vector3.new(q[1], q[2], q[3]))
					total += 1
					local f = filled(p, row.part)
					if f == "other" then
						others += 1
					elseif not f and not buried(p) then
						holes += 1
						at = at or p
					end
					if f and solid and not filled(p, row.part, true) and not buried(p) then
						loose += 1
					end
				end
			end
			rest()
		end
		return holes, others, loose, total, at
	end
	-- a face put back may be back in the plane of another: it stands Sep proud, as a nudge would have left it
	local function clash(part: BasePart, k: number, s: number): boolean
		local me = { cf = part.CFrame, size = part.Size }
		local F = faceOf(me, k, if k == 3 then -s else s) -- (faceOf's third axis is LookVector: local -Z)
		local looked = {}
		for _, p in { F.c, F.c + F.u * F.hu + F.v * F.hv, F.c + F.u * F.hu - F.v * F.hv, F.c - F.u * F.hu + F.v * F.hv, F.c - F.u * F.hu - F.v * F.hv } do
			local cell = cellAt(p.X, p.Z)
			if cell then
				for _, it in cell do
					if it.part ~= part and it.block and not looked[it.part] then
						looked[it.part] = true
						local other = { cf = it.part.CFrame, size = it.part.Size }
						for ax = 1, 3 do
							for _, sg in { 1, -1 } do
								local G = faceOf(other, ax, sg)
								if F.n:Dot(G.n) > Facing then
									local off, area, poly = overlap(F, G)
									if math.abs(off) < MinSep and area >= MinArea and not sameLook(part, it.part) then
										local cx, cy = 0, 0
										for _, q in poly do
											cx += q.x
											cy += q.y
										end
										-- (something right in front of it hides it)
										if not filled(F.c + F.u * (cx / #poly) + F.v * (cy / #poly) + F.n * 0.06, part) then
											return true
										end
									end
								end
							end
						end
					end
				end
			end
		end
		return false
	end
	local function move(part: BasePart, k: number, s: number, delta: number)
		local kept = {}
		for _, c in part:GetChildren() do
			if c:IsA("Attachment") then
				kept[c] = c.WorldCFrame
			end
		end
		local v = Vector3.new(if k == 1 then 1 else 0, if k == 2 then 1 else 0, if k == 3 then 1 else 0)
		part.Size += v * delta
		part.CFrame += part.CFrame:VectorToWorldSpace(v * s) * (delta / 2)
		for c, w in kept do
			c.WorldCFrame = w
		end
	end

	local rows = {}
	local descendants = map:GetDescendants()
	for _, d in descendants do
		if d:IsA("BasePart") and d.Transparency < 0.9 then
			file(d)
			rest()
		end
	end
	for _, d in descendants do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(WAS)
			if type(was) == "string" then
				local v = string.split(was, ",")
				local size = Vector3.new(tonumber(v[1]), tonumber(v[2]), tonumber(v[3]))
				local frame = d.CFrame.Rotation + Vector3.new(tonumber(v[4]), tonumber(v[5]), tonumber(v[6]))
				for k = 1, 3 do
					for _, s in { 1, -1 } do
						local row = { part = d, frame = frame, was = size, k = k, s = s }
						if cutOf(row) > Thick then
							table.insert(rows, row)
						end
					end
				end
			end
		end
	end
	local function nameOf(part: BasePart): string
		local cur: Instance = part
		local last = cur
		while cur and cur ~= map do
			last = cur
			cur = cur.Parent
		end
		return last.Name .. "/" .. part.Name
	end
	local function tally(list, r, cut)
		local key = nameOf(r.part)
		local g = list[key]
		if not g then
			g = { key = key, n = 0, cut = 0, at = r.at }
			list[key] = g
		end
		g.n += 1
		g.cut = math.max(g.cut, cut)
	end
	local function lines(list): string
		local sorted = {}
		for _, g in list do
			table.insert(sorted, g)
		end
		table.sort(sorted, function(a, b)
			return a.n > b.n
		end)
		local out = {}
		for i = 1, math.min(40, #sorted) do
			local g = sorted[i]
			local at = g.at
			table.insert(out, string.format("  %s x%d, cut up to %.2f%s", g.key, g.n, g.cut, if at then string.format(" at (%.0f,%.0f,%.0f)", at.X, at.Y, at.Z) else ""))
		end
		return table.concat(out, "\n")
	end
	local found = {}
	local maybe, unsolid = {}, {}
	local nMaybe, nUnsolid = 0, 0
	for _, row in rows do
		local holes, others, loose, _, at = scan(row)
		row.at = at
		row.cut = cutOf(row)
		if holes > 0 then
			table.insert(found, row)
		elseif others > 0 then
			nMaybe += 1
			tally(maybe, row, row.cut)
		end
		if loose > 0 then
			nUnsolid += 1
			tally(unsolid, row, row.cut)
		end
	end
	table.sort(found, function(a, b)
		if math.abs(a.cut - b.cut) > 0.02 then
			return a.cut < b.cut
		end
		return a.part.Size.Magnitude > b.part.Size.Magnitude
	end)
	local foundList = {}
	for _, row in found do
		tally(foundList, row, row.cut)
	end
	local put, proud = {}, 0
	local nPut = 0
	if doFill then
		for _, row in found do
			if scan(row) > 0 then
				move(row.part, row.k, row.s, cutOf(row))
				if clash(row.part, row.k, row.s) then
					move(row.part, row.k, row.s, Sep)
					proud += 1
				end
				if (row.part.Size - row.was).Magnitude < 0.001 and (row.part.Position - row.frame.Position).Magnitude < 0.001 then
					row.part:SetAttribute(WAS, nil)
				end
				file(row.part)
				nPut += 1
				tally(put, row, row.cut)
			end
		end
	end
	local left = 0
	if doFill then
		for _, row in found do
			if scan(row) > 0 then
				left += 1
			end
		end
	else
		left = #found
	end
	return string.format(
		"holes: %d cut faces, %d with a spot nothing fills:\n%s\n%sput back %d (%d of them %.2f proud), %d left with a hole\nfilled only by a mesh's box or the like (%d):\n%s\nsolid part cut, a spot filled only by something not solid (%d):\n%s",
		#rows,
		#found,
		lines(foundList),
		if doFill then "" else "(not changed) ",
		nPut,
		proud,
		Sep,
		left,
		nMaybe,
		lines(maybe),
		nUnsolid,
		lines(unsolid)
	)
end
if MODE == "holes" or MODE == "fill" then
	return fillHoles(MODE == "fill")
end

local seeParams = RaycastParams.new()
seeParams.FilterType = Enum.RaycastFilterType.Exclude
seeParams.RespectCanCollide = false
seeParams.IgnoreWater = true
local seeBase = {}
for _, n in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
	local c = Workspace:FindFirstChild(n)
	if c then
		table.insert(seeBase, c)
	end
end

-- pressed against another part (a back against a wall): a look from in front would start inside that part and pass through it
local function against(p: Vector3, a: BasePart, b: BasePart): boolean
	local cell = grid[math.floor(p.X / CELL) .. "," .. math.floor(p.Z / CELL)]
	if cell then
		for _, i in cell do
			local s = shadows[i]
			if s.part ~= a and s.part ~= b and s.part.Transparency < 0.5 then
				local q = s.cf:PointToObjectSpace(p)
				if math.abs(q.X) <= s.size.X / 2 and math.abs(q.Y) <= s.size.Y / 2 and math.abs(q.Z) <= s.size.Z / 2 then
					return true
				end
			end
		end
	end
	return false
end

-- can any of the overlap be seen? A look from in front of it at a few points.
local function canSee(A, poly, a: BasePart, b: BasePart): boolean
	-- (the underside of the ground: a look from below starts inside the terrain and meets nothing)
	if A.n.Y < -0.9 and A.c.Y < 2 then
		return false
	end
	local ig = table.clone(seeBase)
	table.insert(ig, a)
	table.insert(ig, b)
	seeParams.FilterDescendantsInstances = ig
	local cx, cy = 0, 0
	for _, p in poly do
		cx += p.x
		cy += p.y
	end
	cx /= #poly
	cy /= #poly
	local pts = { { x = cx, y = cy } }
	for i, p in poly do
		if i <= 6 then
			table.insert(pts, { x = cx + (p.x - cx) * 0.85, y = cy + (p.y - cy) * 0.85 })
		end
	end
	for _, q in pts do
		local w = A.c + A.u * q.x + A.v * q.y
		if not against(w + A.n * 0.06, a, b) then
			local r = Workspace:Raycast(w + A.n * 8, -A.n * 7.95, seeParams)
			local hidden = r ~= nil and (r.Instance == Workspace.Terrain or (r.Instance:IsA("BasePart") and r.Instance.Transparency < 0.5))
			if not hidden then
				return true
			end
		end
	end
	return false
end

local stats = { pairsLooked = 0, found = 0, hidden = 0, plain = 0, farApart = 0 }
local pairsFound = {}
local seen = {}
local clock = os.clock()
local function breathe()
	if os.clock() - clock > 0.04 then
		task.wait()
		clock = os.clock()
	end
end
for _, cell in grid do
	for ia = 1, #cell do
		local i = cell[ia]
		local a = boxes[i]
		for ib = ia + 1, #cell do
			local j = cell[ib]
			local b = boxes[j]
			if a.lo.X <= b.hi.X + MinSep and b.lo.X <= a.hi.X + MinSep and a.lo.Y <= b.hi.Y + MinSep and b.lo.Y <= a.hi.Y + MinSep and a.lo.Z <= b.hi.Z + MinSep and b.lo.Z <= a.hi.Z + MinSep then
				local key = if i < j then i .. ":" .. j else j .. ":" .. i
				if not seen[key] then
					seen[key] = true
					stats.pairsLooked += 1
					local sa, sb = shadows[i], shadows[j]
					for axA = 1, 3 do
						for _, sgA in { 1, -1 } do
							local A = faceOf(sa, axA, sgA)
							for axB = 1, 3 do
								for _, sgB in { 1, -1 } do
									local B = faceOf(sb, axB, sgB)
									if A.n:Dot(B.n) > Facing then
										local off, area, poly = overlap(A, B)
										if math.abs(off) < MinSep and area >= MinArea then
											stats.found += 1
											if sameLook(sa.part, sb.part) then
												stats.plain += 1
											elseif not canSee(A, poly, sa.part, sb.part) then
												stats.hidden += 1
											else
												table.insert(pairsFound, { a = sa, b = sb, axA = axA, sgA = sgA, axB = axB, sgB = sgB, area = area })
											end
										end
									end
									breathe()
								end
							end
						end
					end
				end
			end
		end
	end
end
table.sort(pairsFound, function(x, y)
	return x.area > y.area
end)

local function mark(s)
	s.changed = true
end

-- move the face of s that looks along world direction n: + out of the part, - into it
local function moveFace(s, n: Vector3, delta: number)
	local A = axes(s)
	local best, sign, bestDot = 1, 1, -1
	for k = 1, 3 do
		local d = A[k]:Dot(n)
		if math.abs(d) > bestDot then
			best, sign, bestDot = k, if d >= 0 then 1 else -1, math.abs(d)
		end
	end
	local add = Vector3.new(if best == 1 then delta else 0, if best == 2 then delta else 0, if best == 3 then delta else 0)
	s.size += add
	s.cf += A[best] * sign * (delta / 2)
	mark(s)
end

local function parallel(sa, sb): boolean
	local A, B = axes(sa), axes(sb)
	for _, x in A do
		local d = 0
		for _, y in B do
			d = math.max(d, math.abs(x:Dot(y)))
		end
		if d < Parallel then
			return false
		end
	end
	return true
end

-- both boxes as intervals along sa's axes
local function intervals(sa, sb)
	local A, HA = axes(sa), halves(sa)
	local B, HB = axes(sb), halves(sb)
	local rel = sb.cf.Position - sa.cf.Position
	local ia, ib = {}, {}
	for k = 1, 3 do
		local c = rel:Dot(A[k])
		local e = 0
		for m = 1, 3 do
			e += math.abs(B[m]:Dot(A[k])) * HB[m]
		end
		ia[k] = { -HA[k], HA[k] }
		ib[k] = { c - e, c + e }
	end
	return A, ia, ib
end

local function near(x: number, y: number): boolean
	return math.abs(x - y) < 0.03
end

-- cut the overlap off square, if it can be. -> true when something was trimmed
local trims = { chain = 0, into = 0 }
local function tryTrim(p): boolean
	local sa, sb = p.a, p.b
	if not parallel(sa, sb) then
		return false
	end
	local A, ia, ib = intervals(sa, sb)
	local k0 = p.axA
	local others = {}
	for k = 1, 3 do
		if k ~= k0 then
			table.insert(others, k)
		end
	end
	for t = 1, 2 do
		local i, j = others[t], others[3 - t]
		local ov = math.min(ia[i][2], ib[i][2]) - math.max(ia[i][1], ib[i][1])
		if ov > Touch * 2 then
			-- a chain: the same section, end to end
			if near(ia[j][1], ib[j][1]) and near(ia[j][2], ib[j][2]) and near(ia[k0][1], ib[k0][1]) and near(ia[k0][2], ib[k0][2]) then
				local aFirst = ia[i][1] < ib[i][1]
				local bFirst = ib[i][1] < ia[i][1]
				if (aFirst and ib[i][2] > ia[i][2]) or (bFirst and ia[i][2] > ib[i][2]) then
					local dir = A[i] * (if aFirst then 1 else -1) -- from a to b
					local cut = ov - Touch
					if sa.protected and sb.protected then
						return false
					elseif sa.protected then
						moveFace(sb, -dir, -cut)
					elseif sb.protected then
						moveFace(sa, dir, -cut)
					else
						moveFace(sa, dir, -cut / 2)
						moveFace(sb, -dir, -cut / 2)
					end
					trims.chain += 1
					return true
				end
			end
		end
	end
	-- a piece running into another: within it across, poking into it at one end: it stops at the edge
	local function into(s, IS, IT, flipFromA): boolean
		if s.protected then
			return false
		end
		for t = 1, 2 do
			local i, j = others[t], others[3 - t]
			-- (what comes off must be inside the other part every way: a pilaster proud of a band mustn't lose its front)
			local inside = IS[j][1] >= IT[j][1] - 0.03 and IS[j][2] <= IT[j][2] + 0.03 and IS[k0][1] >= IT[k0][1] - 0.03 and IS[k0][2] <= IT[k0][2] + 0.03
			if inside then
				local len = IS[i][2] - IS[i][1]
				local cut, dir = nil, nil
				if IS[i][1] < IT[i][1] and IS[i][2] > IT[i][1] and IS[i][2] <= IT[i][2] + 0.03 then
					cut, dir = IS[i][2] - IT[i][1] - Touch, A[i]
				elseif IS[i][2] > IT[i][2] and IS[i][1] < IT[i][2] and IS[i][1] >= IT[i][1] - 0.03 then
					cut, dir = IT[i][2] - IS[i][1] - Touch, -A[i]
				end
				if cut and cut > 0 and len - cut >= math.max(0.1, len * 0.15) then
					moveFace(s, dir, -cut)
					trims.into += 1
					return true
				end
			end
		end
		return false
	end
	-- a piece running right through another, its end level with the far face (a sidewalk's end on a corner block): it stops
	-- at the near face
	local function through(s, IS, IT): boolean
		if s.protected then
			return false
		end
		local i, j = others[1], others[2]
		if IS[i][1] < IT[i][1] - 0.05 or IS[i][2] > IT[i][2] + 0.05 or IS[j][1] < IT[j][1] - 0.05 or IS[j][2] > IT[j][2] + 0.05 then
			return false
		end
		local len, thick = IS[k0][2] - IS[k0][1], IT[k0][2] - IT[k0][1]
		if len - thick < math.max(0.1, len * 0.15) then
			return false
		end
		if near(IS[k0][2], IT[k0][2]) then
			moveFace(s, A[k0], -(thick - Touch))
		elseif near(IS[k0][1], IT[k0][1]) then
			moveFace(s, -A[k0], -(thick - Touch))
		else
			return false
		end
		trims.into += 1
		return true
	end
	-- the one with less to lose first
	local volA, volB = sa.size.X * sa.size.Y * sa.size.Z, sb.size.X * sb.size.Y * sb.size.Z
	if volA <= volB then
		return into(sa, ia, ib) or into(sb, ib, ia) or through(sa, ia, ib) or through(sb, ib, ia)
	end
	return into(sb, ib, ia) or into(sa, ia, ib) or through(sb, ib, ia) or through(sa, ia, ib)
end

for _, p in pairsFound do
	local off, area = overlap(faceOf(p.a, p.axA, p.sgA), faceOf(p.b, p.axB, p.sgB))
	-- (still in one plane: a corner's first trim parted its second pair of faces, and cutting that too emptied the corner)
	if area >= MinArea and math.abs(off) < MinSep then
		tryTrim(p)
	end
	breathe()
end

-- what is left: a nudge. Levels, not one after the other: a chain of pieces round a curve alternates 0, 1, 0, 1 (done
-- pair by pair, each stood proud of the last: a road piece grew 0.48). Big faces first, so the smaller of two stands
-- proud of the other; two already apart keep their order (the lower one may go down). Each face moves once.
local nudges, stuck = 0, 0
local nodes = {}
local function faceProtected(s, axis: number): boolean
	if not s.protected then
		return false
	end
	-- (a loop's road is its local top: its sides can move)
	return not (s.part.Name == "LoopSegment" and axis ~= 2)
end
local function nodeOf(s, axis: number, sign: number)
	local key = s
	local byFace = nodes[key]
	if not byFace then
		byFace = {}
		nodes[key] = byFace
	end
	local k = axis * sign
	local nd = byFace[k]
	if not nd then
		local F = faceOf(s, axis, sign)
		-- (a part this pass has changed before stays as it is, or running it again would keep adding to the same pieces)
		-- (_G.OverlapTopsAgain: the ground's upward faces may move again, one more round on what is left there)
		local again = _G.OverlapTopsAgain == true and F.n.Y > 0.9
		nd = { s = s, axis = axis, sign = sign, area = F.hu * F.hv, fixed = faceProtected(s, axis) or (s.part:GetAttribute(WAS) ~= nil and not again), edges = {}, level = nil }
		byFace[k] = nd
	end
	return nd
end
for _, p in pairsFound do
	local A = faceOf(p.a, p.axA, p.sgA)
	local B = faceOf(p.b, p.axB, p.sgB)
	local off, area = overlap(A, B)
	if area >= MinArea and math.abs(off) < MinSep then
		local na, nb = nodeOf(p.a, p.axA, p.sgA), nodeOf(p.b, p.axB, p.sgB)
		if na.fixed and nb.fixed then
			stuck += 1
		else
			table.insert(na.edges, { to = nb, off = off }) -- off: nb is this far out of na
			table.insert(nb.edges, { to = na, off = -off })
		end
	end
end
local order = {}
for _, byFace in nodes do
	for _, nd in byFace do
		table.insert(order, nd)
	end
end
table.sort(order, function(x, y)
	if x.fixed ~= y.fixed then
		return x.fixed
	end
	return x.area > y.area
end)
local CANDIDATES = { 0, 1, -1, 2, -2, 3, -3 }
local maxLevel = 0
for _, nd in order do
	if nd.fixed then
		nd.level = 0
	else
		local H = halves(nd.s)
		for _, L in CANDIDATES do
			local good = H[nd.axis] * 2 + L * Sep > 0.02
			if good then
				for _, e in nd.edges do
					local m = e.to
					if m.level then
						if math.abs(e.off) >= Apart then
							-- keep the order: this one is out of m by -off now
							local myOut = -e.off
							local gap = myOut + (L - m.level) * Sep
							if math.abs(gap) < MinSep or (gap > 0) ~= (myOut > 0) then
								good = false
								break
							end
						elseif L == m.level then
							good = false
							break
						end
					end
				end
			end
			if good then
				nd.level = L
				break
			end
		end
		nd.level = nd.level or 0
	end
	maxLevel = math.max(maxLevel, math.abs(nd.level))
end
for _, nd in order do
	if nd.level ~= 0 then
		moveFace(nd.s, axes(nd.s)[nd.axis] * nd.sign, nd.level * Sep)
		nudges += 1
	end
end
local passes = maxLevel

-- how far the most-moved surface went, and what remains
local left = 0
local groups = {}
local leftGroups = {}
local function nameOf(s)
	local cur = s.part
	local last = cur
	while cur and cur ~= map do
		last = cur
		cur = cur.Parent
	end
	return last.Name .. "/" .. s.part.Name
end
for _, p in pairsFound do
	local off, area = overlap(faceOf(p.a, p.axA, p.sgA), faceOf(p.b, p.axB, p.sgB))
	if area >= MinArea and math.abs(off) < MinSep then
		left += 1
		local key = nameOf(p.a) .. " + " .. nameOf(p.b)
		local g = leftGroups[key]
		if not g then
			g = { n = 0, area = 0, at = faceOf(p.a, p.axA, p.sgA).c }
			leftGroups[key] = g
		end
		g.n += 1
		g.area += area
	end
end
local changedList = {}
local biggest = 0
for _, s in shadows do
	if s.changed then
		table.insert(changedList, s)
		local d = s.size - s.part.Size
		local key = nameOf(s)
		local g = groups[key]
		if not g then
			g = { n = 0, grew = 0, cut = 0 }
			groups[key] = g
		end
		g.n += 1
		local m = math.max(d.X, d.Y, d.Z)
		local c = math.min(d.X, d.Y, d.Z)
		g.grew = math.max(g.grew, m)
		g.cut = math.min(g.cut, c)
		biggest = math.max(biggest, m)
	end
end

if MODE == "apply" then
	for i, s in changedList do
		local part = s.part
		if part:GetAttribute(WAS) == nil then
			local z, q = part.Size, part.Position
			part:SetAttribute(WAS, string.format("%.5f,%.5f,%.5f,%.5f,%.5f,%.5f", z.X, z.Y, z.Z, q.X, q.Y, q.Z))
		end
		local kept = {}
		for _, c in part:GetChildren() do
			if c:IsA("Attachment") then
				kept[c] = c.WorldCFrame
			end
		end
		part.Size = s.size
		part.CFrame = s.cf
		for c, w in kept do
			c.WorldCFrame = w
		end
		if i % 200 == 0 then
			task.wait()
		end
	end
end
local holesSaid = if MODE == "apply" then "\n" .. fillHoles(true) else ""

local rows = {}
for k, g in groups do
	table.insert(rows, { k = k, n = g.n, grew = g.grew, cut = g.cut })
end
table.sort(rows, function(a, b)
	return a.n > b.n
end)
local lines = {}
for i = 1, math.min(45, #rows) do
	local r = rows[i]
	table.insert(lines, string.format("%s x%d (grew up to %.2f, cut up to %.2f)", r.k, r.n, r.grew, -r.cut))
end
return string.format(
	"overlaps (%s): %d block parts (not looked at: %d mesh, %d other shapes, %d invisible, %d props, %d loose), %d pairs looked at, %d overlapping faces: %d can't be seen, %d plain one colour, %d to fix -> trims %d joints + %d into another, %d nudges (levels up to %d), %d both protected, %d left; %d parts change, biggest growth %.2f\n%s",
	MODE,
	#shadows,
	skipped.mesh,
	skipped.shape,
	skipped.invisible,
	skipped.prop,
	skipped.loose,
	stats.pairsLooked,
	stats.found,
	stats.hidden,
	stats.plain,
	#pairsFound,
	trims.chain,
	trims.into,
	nudges,
	passes,
	stuck,
	left,
	#changedList,
	biggest,
	table.concat(lines, "\n") .. "\nLEFT:\n" .. (function()
		local out = {}
		for k, g in leftGroups do
			table.insert(out, { k = k, n = g.n, area = g.area, at = g.at })
		end
		table.sort(out, function(a, b)
			return a.area > b.area
		end)
		local txt = {}
		for k = 1, math.min(30, #out) do
			local r = out[k]
			table.insert(txt, string.format("%s x%d area %.0f at (%.0f,%.0f,%.0f)", r.k, r.n, r.area, r.at.X, r.at.Y, r.at.Z))
		end
		return table.concat(txt, "\n")
	end)() .. holesSaid
)
