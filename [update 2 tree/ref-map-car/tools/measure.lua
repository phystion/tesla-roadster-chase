-- ref-map-car/tools/measure.lua (READ ONLY: rays and reads): find a spawn for the car.
--   local out = G.load("tools/measure.lua", G, { mode = "straights", centres = { Vector3, ... }, radius = 500, step = 32, half = 10, maxLen = 900, only = "Road"? })
--     a grid of ground points round each centre; from each, in 16 headings, how far a `2 x half` wide flat lane runs
--     straight with nothing in the way; the longest ones, with the flat width at the start, the slope, what is overhead
--   mode = "probe", at = Vector3, look = Vector3: one spot in detail (ground, width, slope, cover, the straight both ways,
--     the parts under and round it)
--   mode = "extent": the colliders' bounding box and floor heights (a sample)
local G, opts = ...
G.check("measure", true)
opts = opts or {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
local excl = {}
for _, n in { "Cars", "Map", "RideAssist" } do
	local f = workspace:FindFirstChild(n)
	if f then
		table.insert(excl, f)
	end
end
params.FilterDescendantsInstances = excl

local function down(p, reach)
	return workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -(reach or 14), 0), params)
end

local function classOf(inst)
	-- the collider's kind: the name of its model under a hitbox folder (Big USA sorts them), else its parent's name
	local cur = inst
	local name = inst.Parent and inst.Parent.Name or "?"
	while cur and cur.Parent and cur.Parent ~= workspace do
		name = cur.Name
		if cur.Parent.Name == "Hitbox_Folder" then
			break
		end
		cur = cur.Parent
	end
	return name
end

-- how far a flat lane runs from p along d (unit, flat): centre + both edges on ground, slope <= 12 %, no step over
-- 0.25, nothing solid 2 above the road between the samples
local STEP = 12
local function run(p, d, half, maxLen, only)
	local r = Vector3.new(-d.Z, 0, d.X)
	local c0 = down(p)
	if not c0 then
		return 0, nil
	end
	local prev = c0.Position
	local len, rise = 0, 0
	local minY, maxY = prev.Y, prev.Y
	for s = STEP, maxLen, STEP do
		local q = Vector3.new(p.X, prev.Y, p.Z) + d * s
		local c = down(q, 18)
		if not c or c.Normal.Y < 0.95 or math.abs(c.Position.Y - prev.Y) > STEP * 0.12 then
			break
		end
		if only and classOf(c.Instance) ~= only then
			break
		end
		local ok = true
		for _, o in { -half, half } do
			local e = down(c.Position + r * o, 10)
			if not e or e.Normal.Y < 0.93 or math.abs(e.Position.Y - c.Position.Y) > 0.9 then
				ok = false
				break
			end
		end
		if not ok then
			break
		end
		-- nothing in the way at bumper height, on the centre line and both edges
		for _, o in { -half * 0.8, 0, half * 0.8 } do
			local a = prev + r * o + Vector3.new(0, 2, 0)
			local b = c.Position + r * o + Vector3.new(0, 2, 0)
			if workspace:Raycast(a, b - a, params) then
				ok = false
				break
			end
		end
		if not ok then
			break
		end
		rise += math.abs(c.Position.Y - prev.Y)
		prev = c.Position
		minY, maxY = math.min(minY, prev.Y), math.max(maxY, prev.Y)
		len = s
	end
	return len, { rise = rise, minY = minY, maxY = maxY, endAt = prev }
end

-- flat width at p across d: out to each side until a step over 0.3, a wall or no floor
local function width(p, d)
	local r = Vector3.new(-d.Z, 0, d.X)
	local c0 = down(p)
	if not c0 then
		return 0, 0
	end
	local res = {}
	for _, sign in { -1, 1 } do
		local w = 0
		local prevY = c0.Position.Y
		for o = 2, 120, 2 do
			local e = down(Vector3.new(p.X, prevY, p.Z) + r * (o * sign), 10)
			if not e or e.Normal.Y < 0.9 or math.abs(e.Position.Y - prevY) > 0.3 then
				break
			end
			local a = Vector3.new(p.X, prevY + 1.5, p.Z) + r * ((o - 2) * sign)
			if workspace:Raycast(a, r * (2 * sign), params) then
				break
			end
			prevY = e.Position.Y
			w = o
		end
		res[#res + 1] = w
	end
	return res[1], res[2]
end

local function cover(p)
	local res = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, 300, 0), params)
	return res and (res.Position.Y - p.Y) or nil
end

local function v3(v)
	return string.format("(%.1f, %.2f, %.1f)", v.X, v.Y, v.Z)
end

local out = {}
local function add(s)
	out[#out + 1] = s
end

if opts.mode == "extent" then
	local folders = {}
	for _, d in workspace:GetChildren() do
		if d.Name == "Hitbox_Folder" or d.Name == "Underground 2" or d.Name == "RegularMesh" or d:IsA("Folder") or d:IsA("Model") then
			folders[#folders + 1] = d
		end
	end
	for _, f in folders do
		local n, col = 0, 0
		local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		local groups = {}
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
				if d.CanCollide then
					col += 1
					local p = d.Position
					mn = Vector3.new(math.min(mn.X, p.X), math.min(mn.Y, p.Y), math.min(mn.Z, p.Z))
					mx = Vector3.new(math.max(mx.X, p.X), math.max(mx.Y, p.Y), math.max(mx.Z, p.Z))
					groups[d.CollisionGroup] = (groups[d.CollisionGroup] or 0) + 1
				end
			end
		end
		local g = {}
		for k, v in groups do
			g[#g + 1] = k .. "=" .. v
		end
		add(("%s [%s]: parts %d, CanCollide %d, centres %s .. %s, groups %s"):format(f.Name, f.ClassName, n, col, col > 0 and v3(mn) or "-", col > 0 and v3(mx) or "-", table.concat(g, ",")))
		if f.Name == "Hitbox_Folder" then
			for _, c in f:GetChildren() do
				add("    " .. c.Name .. " [" .. c.ClassName .. "] children " .. #c:GetChildren())
			end
		end
	end
	-- loose collidable parts directly in workspace (portals, blockers ...)
	local loose = {}
	for _, d in workspace:GetChildren() do
		if d:IsA("BasePart") then
			local k = d.Name .. " cc=" .. tostring(d.CanCollide) .. " ct=" .. tostring(d.CanTouch) .. " t=" .. d.Transparency
			loose[k] = (loose[k] or 0) + 1
		end
	end
	for k, v in loose do
		add("  workspace part x" .. v .. ": " .. k)
	end
	return table.concat(out, "\n")
end

if opts.mode == "bounds" then
	-- every collidable part's centre: the box, without broken ones (a centre beyond 1e6), and the floor heights
	local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	local n, broken = 0, 0
	local ys = {}
	local t0 = os.clock()
	for i, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and not d:IsA("Terrain") then
			local p = d.Position
			if math.abs(p.X) > 1e6 or math.abs(p.Y) > 1e6 or math.abs(p.Z) > 1e6 or p.X ~= p.X then
				broken += 1
			else
				n += 1
				mn = Vector3.new(math.min(mn.X, p.X), math.min(mn.Y, p.Y), math.min(mn.Z, p.Z))
				mx = Vector3.new(math.max(mx.X, p.X), math.max(mx.Y, p.Y), math.max(mx.Z, p.Z))
				if n % 16 == 0 then
					ys[#ys + 1] = p.Y
				end
			end
		end
		if i % 20000 == 0 and os.clock() - t0 > 0.05 then
			task.wait()
			t0 = os.clock()
		end
	end
	table.sort(ys)
	local function q(f)
		return ys[math.clamp(math.floor(f * #ys + 0.5), 1, #ys)]
	end
	add(("collidable parts %d (broken centres %d): %s .. %s"):format(n, broken, v3(mn), v3(mx)))
	add(("centre Y: p0.1 %.1f p1 %.1f p50 %.1f p99 %.1f p99.9 %.1f"):format(q(0.001), q(0.01), q(0.5), q(0.99), q(0.999)))
	return table.concat(out, "\n")
end

if opts.mode == "refine" then
	-- each spot { at, look }: the heading within +-12 degrees (0.5 steps) with the longest straight ahead, then its details
	for i, s in opts.spots do
		local d0 = Vector3.new(s.look.X, 0, s.look.Z).Unit
		local a0 = math.atan2(d0.X, -d0.Z)
		local c = down(s.at, 60)
		if not c then
			add("#" .. i .. " no ground")
			continue
		end
		local best, bestA, bestI = -1, a0, nil
		for k = -24, 24 do
			local a = a0 + math.rad(k * 0.5)
			local d = Vector3.new(math.sin(a), 0, -math.cos(a))
			local len, info = run(c.Position, d, opts.half or 10, opts.maxLen or 3000, opts.only)
			if len > best or (len == best and math.abs(a - a0) < math.abs(bestA - a0)) then
				best, bestA, bestI = len, a, info
			end
		end
		local d = Vector3.new(math.sin(bestA), 0, -math.cos(bestA))
		local wl, wr = width(c.Position, d)
		local back = run(c.Position, -d, opts.half or 10, opts.maxLen or 3000, opts.only)
		add(("#%d at %s look (%.4f, 0, %.4f) [%.1f deg from the guess] ahead %d (rise %.1f, Y %.1f..%.1f, ends %s) behind %d width L%d R%d overhead %s on %s size %s"):format(
			i, v3(c.Position), d.X, d.Z, math.deg(bestA - a0), best, bestI and bestI.rise or 0, bestI and bestI.minY or 0, bestI and bestI.maxY or 0,
			bestI and v3(bestI.endAt) or "-", back, wl, wr, tostring(cover(c.Position)), classOf(c.Instance), tostring(c.Instance.Size)))
	end
	return table.concat(out, "\n")
end

if opts.mode == "probe" then
	local p, d = opts.at, Vector3.new(opts.look.X, 0, opts.look.Z).Unit
	local c = down(p, 60)
	if not c then
		return "no ground under " .. v3(p)
	end
	local g = c.Position
	local wl, wr = width(g, d)
	local f, fi = run(g, d, opts.half or 10, opts.maxLen or 1500, opts.only)
	local b, bi = run(g, -d, opts.half or 10, opts.maxLen or 1500, opts.only)
	add(("ground %s on %s (%s, size %s, class %s, transparency %.2f) normal.Y %.3f"):format(v3(g), c.Instance:GetFullName(), c.Instance.ClassName, tostring(c.Instance.Size), classOf(c.Instance), c.Instance.Transparency, c.Normal.Y))
	add(("flat width left %d right %d; straight ahead %d (rise %.1f, Y %.1f..%.1f), behind %d; overhead %s"):format(wl, wr, f, fi and fi.rise or 0, fi and fi.minY or 0, fi and fi.maxY or 0, b, tostring(cover(g))))
	-- what is below this road (another layer?)
	local p2 = RaycastParams.new()
	p2.FilterType = Enum.RaycastFilterType.Exclude
	p2.RespectCanCollide = true
	p2.FilterDescendantsInstances = { c.Instance }
	local below = workspace:Raycast(g - Vector3.new(0, 0.5, 0), Vector3.new(0, -2000, 0), p2)
	add("below: " .. (below and (v3(below.Position) .. " " .. below.Instance.Name) or "nothing within 2000"))
	-- nearest visible named things
	local near = {}
	for _, part in workspace:GetPartBoundsInRadius(g, opts.nearRadius or 90) do
		if part.Transparency < 1 and not part.CanCollide then
			near[part.Name] = math.min(near[part.Name] or math.huge, (part.Position - g).Magnitude)
		end
	end
	local arr = {}
	for k, v in near do
		arr[#arr + 1] = { k, v }
	end
	table.sort(arr, function(a, b2)
		return a[2] < b2[2]
	end)
	for i = 1, math.min(14, #arr) do
		add(("  near %.0f: %s"):format(arr[i][2], arr[i][1]))
	end
	return table.concat(out, "\n")
end

-- "straights"
local half, maxLen, stepG, radius = opts.half or 10, opts.maxLen or 900, opts.step or 32, opts.radius or 500
local found = {}
local rays0 = os.clock()
local pts = 0
for ci, centre in opts.centres do
	for gx = -radius, radius, stepG do
		for gz = -radius, radius, stepG do
			local p = centre + Vector3.new(gx, 0, gz)
			local c = workspace:Raycast(p + Vector3.new(0, opts.above or 60, 0), Vector3.new(0, -(opts.reach or 200), 0), params)
			if c and c.Normal.Y > 0.97 and (not opts.only or classOf(c.Instance) == opts.only) then
				pts += 1
				local best, bestD, bestI = 0, nil, nil
				for k = 0, 15 do
					local a = k * math.pi / 8
					local d = Vector3.new(math.sin(a), 0, -math.cos(a))
					local len, info = run(c.Position, d, half, maxLen, opts.only)
					if len > best then
						best, bestD, bestI = len, d, info
					end
				end
				if best >= (opts.minLen or 300) and bestD then
					found[#found + 1] = { p = c.Position, d = bestD, len = best, info = bestI, ci = ci, dist = Vector3.new(gx, 0, gz).Magnitude, cls = classOf(c.Instance) }
				end
			end
		end
		if os.clock() - rays0 > 0.05 then
			task.wait()
			rays0 = os.clock()
		end
	end
end
table.sort(found, function(a, b)
	return a.len > b.len
end)
add(("ground points %d, straights of %d+: %d"):format(pts, opts.minLen or 300, #found))
for i = 1, math.min(opts.top or 16, #found) do
	local f = found[i]
	local wl, wr = width(f.p, f.d)
	local back = run(f.p, -f.d, half, maxLen, opts.only)
	add(("#%d centre %d dist %.0f: at %s look (%.3f, 0, %.3f) ahead %d behind %d rise %.1f Y %.1f..%.1f width L%d R%d overhead %s class %s"):format(
		i, f.ci, f.dist, v3(f.p), f.d.X, f.d.Z, f.len, back, f.info.rise, f.info.minY, f.info.maxY, wl, wr, tostring(cover(f.p)), f.cls))
end
return table.concat(out, "\n")
