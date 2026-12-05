-- city2/10_clear.lua: clears the Bayline's bed on the OLD land (the junction at CO_HS, the east edge wall, the woods up
-- to the mountain). Nothing is destroyed: what stands in the bed goes to ServerStorage.City2Removed.Beds (attribute
-- C2Parent = where it was). A LONG piece that crosses the bed (a jersey barrier, an edge wall panel, the invisible edge
-- block) is taken out whole and what lay outside the bed is laid again as marked copies (attribute City2Stub) beside it,
-- so the opening is exactly the road's width.
--   mode "dry": only lists; "apply": moves; "undo": removes the copies and puts everything back.
local C, mode = ...
local W = C.world()
local map = C.map
local V3 = Vector3.new
local out = {}
local ServerStorage = game:GetService("ServerStorage")

if mode == "undo" then
	local n, s = 0, 0
	for _, d in map:GetDescendants() do
		if d:GetAttribute("City2Stub") then d:Destroy() s += 1 end
	end
	local r = ServerStorage:FindFirstChild("City2Removed")
	if r then
		for _, f in r:GetChildren() do
			for _, c in f:GetChildren() do
				local parent: Instance = game
				for _, seg in string.split(c:GetAttribute("C2Parent"), "/") do
					parent = parent:FindFirstChild(seg) or parent
				end
				c.Parent = parent
				n += 1
			end
		end
	end
	return ("undo: %d put back, %d copies removed"):format(n, s)
end

local function pathOf(inst: Instance): string
	local t = {}
	local p = inst
	while p and p ~= game do
		table.insert(t, 1, p.Name)
		p = p.Parent
	end
	return table.concat(t, "/")
end
local picked: { [Instance]: string } = {}
local cuts: { [BasePart]: { { number } } } = {} -- long pieces: the stretches (0..1 along the piece) inside the bed
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Include
op.FilterDescendantsInstances = { map }
-- never touched here: this plan's own pieces, and the invisible world bounds (60_world.lua moves those east)
local own = { map.Roads:FindFirstChild("Bayline"), map.CityStunts:FindFirstChild("BaylineTunnel"), map:FindFirstChild("City2Land"), map:FindFirstChild("Bounds") }
local function mine(p: Instance): boolean
	if p:GetAttribute("City2Stub") then return true end
	for _, o in own do
		if o and p:IsDescendantOf(o) then return true end
	end
	return false
end
local function unit(part: BasePart): Instance
	local p: Instance = part
	local best: Instance = part
	while p.Parent and p.Parent ~= map do
		if p:IsA("Model") then best = p end
		p = p.Parent
	end
	return best
end
local function longAxis(p: BasePart): (Vector3, number)
	local s = p.Size
	if s.Z >= s.X and s.Z >= s.Y then return p.CFrame.LookVector, s.Z end
	if s.X >= s.Y then return p.CFrame.RightVector, s.X end
	return p.CFrame.UpVector, s.Y
end
for _, ch in W.Chains do
	if ch.newLand then continue end -- (nothing stood on the new land)
	for i = 1, #ch.pts - 1 do
		if ch.tunnel and i >= ch.tunnel.i0 and i < ch.tunnel.i1 then continue end
		local a, b = ch.pts[i], ch.pts[i + 1]
		local half = (if ch.widths then math.max(ch.widths[i], ch.widths[i + 1]) else ch.width) / 2
		local mid = (a + b) / 2
		local dir = V3(b.X - a.X, 0, b.Z - a.Z).Unit
		local right = dir:Cross(Vector3.yAxis)
		local len = V3(b.X - a.X, 0, b.Z - a.Z).Magnitude
		local my = mid.Y + 36
		local cf = CFrame.lookAt(V3(mid.X, my, mid.Z), V3(mid.X, my, mid.Z) + dir)
		for _, part in workspace:GetPartBoundsInBox(cf, V3(half * 2 + 14, 70, len + 4), op) do
			if mine(part) then continue end
			local u = unit(part)
			if picked[u] and not cuts[u :: BasePart] then continue end
			if u:IsA("BasePart") and u.Position.Y + u.Size.Y / 2 < mid.Y + 0.9 then continue end
			local function rel(p: Vector3): (number, number)
				local d = V3(p.X - mid.X, 0, p.Z - mid.Z)
				return d:Dot(right), d:Dot(dir)
			end
			if u:IsA("BasePart") then
				local axis, L = longAxis(u)
				if L >= 16 and math.abs(axis.Y) < 0.5 then
					-- the stretch of the piece inside the bed (|across| < half + 3, within this segment's length)
					local e0, e1 = u.Position - axis * (L / 2), u.Position + axis * (L / 2)
					local o0, l0 = rel(e0)
					local o1, l1 = rel(e1)
					local lo, hi = 0, 1
					local function clip(v0: number, v1: number, limit: number)
						-- keep s where v0 + (v1 - v0) s is within [-limit, limit]
						if math.abs(v1 - v0) < 1e-6 then
							if math.abs(v0) > limit then lo, hi = 1, 0 end
							return
						end
						local sa, sb = (-limit - v0) / (v1 - v0), (limit - v0) / (v1 - v0)
						lo, hi = math.max(lo, math.min(sa, sb)), math.min(hi, math.max(sa, sb))
					end
					clip(o0, o1, half + 3)
					clip(l0, l1, len / 2 + 2)
					if hi - lo > 1e-3 then
						picked[u] = ch.name
						cuts[u] = cuts[u] or {}
						table.insert(cuts[u], { lo, hi })
					end
					continue
				end
			end
			local centre = if u:IsA("BasePart") then u.Position else (u :: Model):GetPivot().Position
			local o, l = rel(centre)
			if math.abs(l) <= len / 2 + 2 and math.abs(o) < half + 6 then
				picked[u] = ch.name
			end
		end
	end
end

-- what is left of each long piece outside the bed
local stubs = {}
for part, list in cuts do
	table.sort(list, function(x, y) return x[1] < y[1] end)
	local axis, L = longAxis(part)
	local keep, s = {}, 0
	for _, c in list do
		if c[1] > s then table.insert(keep, { s, c[1] }) end
		s = math.max(s, c[2])
	end
	if s < 1 then table.insert(keep, { s, 1 }) end
	for _, k in keep do
		local n = (k[2] - k[1]) * L
		if n >= 3 then
			table.insert(stubs, { part = part, axis = axis, L = L, centre = part.Position + axis * ((k[1] + k[2]) / 2 - 0.5) * L, len = n })
		end
	end
end

local counts = {}
for inst, why in picked do
	local top = inst
	while top.Parent and top.Parent ~= map do top = top.Parent end
	local key = why .. " | " .. top.Name .. " / " .. inst.Name .. " [" .. inst.ClassName .. "]" .. (if cuts[inst :: BasePart] then " (long: cut)" else "")
	local c = counts[key]
	if not c then c = { 0, inst }; counts[key] = c end
	c[1] += 1
end
local keys = {}
for k in counts do table.insert(keys, k) end
table.sort(keys)
for _, k in keys do
	local inst = counts[k][2]
	local pos = if inst:IsA("BasePart") then inst.Position elseif inst:IsA("Model") then inst:GetPivot().Position else V3()
	table.insert(out, ("%d x %s  e.g. at %d, %d, %d"):format(counts[k][1], k, pos.X, pos.Y, pos.Z))
end
table.insert(out, ("%d pieces to lay again beside the opening"):format(#stubs))

if mode == "apply" then
	C.waypoint("Before Bayline: bed cleared, east edge opened")
	local n = 0
	for _, s in stubs do
		local c = s.part:Clone()
		local size = s.part.Size
		local cf = s.part.CFrame
		if math.abs(s.axis:Dot(cf.LookVector)) > 0.99 then
			c.Size = V3(size.X, size.Y, s.len)
		elseif math.abs(s.axis:Dot(cf.RightVector)) > 0.99 then
			c.Size = V3(s.len, size.Y, size.Z)
		else
			c.Size = V3(size.X, s.len, size.Z)
		end
		c.CFrame = cf.Rotation + s.centre
		c:SetAttribute("City2Stub", true)
		c.Parent = s.part.Parent
	end
	for inst in picked do
		inst:SetAttribute("C2Parent", pathOf(inst.Parent :: Instance))
		inst.Parent = C.removed("Beds")
		n += 1
	end
	C.waypoint("Bayline: bed cleared, east edge opened")
	table.insert(out, 1, ("APPLIED: %d moved to ServerStorage.City2Removed.Beds, %d copies laid"):format(n, #stubs))
else
	table.insert(out, 1, "DRY RUN (nothing moved)")
end
return table.concat(out, "\n")
