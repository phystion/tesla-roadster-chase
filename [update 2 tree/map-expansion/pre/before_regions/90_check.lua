-- map-expansion/90_check.lua: read-only checks of stage 1 (creates nothing in the place).
--   "road", "net" (and "traffic"): City 2's (city2/90_check.lua) on this layout: every chain sampled along its node
--            line, the deck within 0.3 of it and a car's box 8 x 5 x 16 free over it (0 of either expected); every
--            chain end reached from Downtown (D1) and back, the farthest with its length (and Traffic.build on the
--            place's own modules).
--   "border": W.Border walked stud by stud: the widest stretch with no unseen wall of Map.Bounds on it (2 at most), and
--            this plan's unseen walls that are not 1,020 tall from y -60 (0 expected).
--   "count":  parts / lights / SurfaceGuis of this plan's folders and of its pieces in shared folders, and of everything
--            within 1,024 studs (flat) of City C's middle and of the middle of each of its ring's corners.
local C, mode, only = ...
local W = C.world()
local V3 = Vector3.new
local map = C.map
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end

if mode == "border" then
	local walls, short = {}, 0
	for _, p in map.Bounds:GetChildren() do
		if p:IsA("BasePart") and p.CanCollide and p.Transparency >= 1 then
			table.insert(walls, p)
			if p:GetAttribute("MX") == "south" and (p.Size.Y < 1020 or p.Position.Y - p.Size.Y / 2 > -60) then short += 1 end
		end
	end
	local function covered(q: Vector3): boolean
		for _, p in walls do
			local l = p.CFrame:PointToObjectSpace(V3(q.X, p.Position.Y, q.Z))
			if math.abs(l.X) <= p.Size.X / 2 and math.abs(l.Z) <= p.Size.Z / 2 then return true end
		end
		return false
	end
	local gap, widest, where, length = 0, 0, W.Border[1], 0
	for i = 2, #W.Border do
		local a, b = W.Border[i - 1], W.Border[i]
		local n = math.ceil((b - a).Magnitude)
		local first = if i == 2 then 0 else 1
		length += (b - a).Magnitude
		for k = first, n do
			local q = a:Lerp(b, k / n)
			if covered(q) then
				gap = 0
			else
				gap += (b - a).Magnitude / n
				if gap > widest then widest, where = gap, q end
			end
		end
	end
	say("border walked: %.0f studs past %d unseen walls; the widest stretch with none: %.1f studs%s; this plan's walls not 1,020 tall from y -60: %d",
		length, #walls, widest, if widest > 0 then (" (ending at %.0f, %.0f)"):format(where.X, where.Z) else "", short)
elseif mode == "count" then
	for _, path in { { "Roads", C.rootName }, { "MXLand" }, { "MXBuildings" } } do
		local f: Instance? = map
		for _, seg in path do f = f and f:FindFirstChild(seg) end
		if f then
			local parts, lights, guis = C.count(f)
			say("Map.%s: %d parts, %d lights, %d SurfaceGuis", table.concat(path, "."), parts, lights, guis)
		end
	end
	local shared = {}
	for _, d in map:GetDescendants() do
		if d:GetAttribute("MX") == "south" then
			local key = (d.Parent :: Instance):GetFullName()
			shared[key] = (shared[key] or 0) + 1
		end
	end
	for name, n in shared do say("%s: %d pieces with attribute MX", name, n) end
	-- where a player stands in City C: its middle and its ring's corners (the middle of each arc)
	local R = W.CityC.ring
	local k = R.r * (1 - math.sqrt(0.5))
	local spots = {
		{ "the middle", V3((R.x0 + R.x1) / 2, 0, (R.z0 + R.z1) / 2) },
		{ "the ring's NW corner", V3(R.x0 + k, 0, R.z0 + k) }, { "the ring's NE corner", V3(R.x1 - k, 0, R.z0 + k) },
		{ "the ring's SE corner", V3(R.x1 - k, 0, R.z1 - k) }, { "the ring's SW corner", V3(R.x0 + k, 0, R.z1 - k) },
	}
	local n = {}
	for i in spots do n[i] = { 0, 0, 0 } end
	for _, d in workspace:GetDescendants() do
		local kind = if d:IsA("BasePart") then 1 elseif d:IsA("Light") then 2 elseif d:IsA("SurfaceGui") then 3 else nil
		local host = if kind == 1 then d elseif kind then d.Parent else nil
		local pos = if host and host:IsA("BasePart") then host.Position elseif host and host:IsA("Attachment") then host.WorldPosition else nil
		if pos then
			for i, s in spots do
				local dx, dz = pos.X - s[2].X, pos.Z - s[2].Z
				if dx * dx + dz * dz <= 1024 * 1024 then n[i][kind] += 1 end
			end
		end
	end
	for i, s in spots do
		say("within 1,024 of %s (%.0f, %.0f): %d parts, %d lights, %d SurfaceGuis", s[1], s[2].X, s[2].Z, n[i][1], n[i][2], n[i][3])
	end
else
	C.roadTol, C.carBox = 0.3, V3(8, 5, 16)
	return C.city2("90_check.lua", mode, only)
end
return table.concat(out, "\n")
