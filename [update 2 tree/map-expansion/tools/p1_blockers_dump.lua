-- p1_blockers_dump.lua (coordinator, 2026-11-24, for contract P1b round 5): two read-only dumps, edit mode.
-- (1) TRUE TRUNKS, second version: stage_readback\P1_trunks2.lua (+ _2 ..). The first scan measured each tree at 2.5 and
--     5 over its PART's base; trees are sunk into the ground by different amounts (Highstep's pines stand on terraces),
--     so that was not the height a walking body is at. Now: the ground beside the tree (the highest of four rays 4 out
--     from the part's middle, the tree itself left out), then the solid's extent at ground + 2, 2.5 .. 5.5 (8 heights,
--     parallel rays every 0.5 along X and along Z against that part only), their UNION: centre and half extents.
--     Columns: path, parent, x, z (the part's own), sx, sy, sz, ground, heights with a hit, cx, cz, hx, hz.
-- (2) EVERYTHING ELSE BESIDE A SIDEWALK: stage_readback\P1_near.lua (+ _2 ..): every visible part under Map.MXBuildings,
--     Map.MXLand, Map.Roads and Map.Stores / Banks whose box reaches within 3 studs (sideways) of a city sidewalk
--     part and into the heights 1.5 .. 6 over that sidewalk part's top; not the sidewalk parts themselves, not the
--     names the obstacle table already holds (Trunk, Pole, RetainingWall, Post, Mast). Same columns as P1_obstacles.lua
--     + the sidewalk part's top it was found over (last column).
-- State: _G.P1B. Done marker: stage_readback\P1_blockers_done.lua.
local HttpService = game:GetService("HttpService")
local state = { finished = false }
_G.P1B = state
local function post(name: string, text: string): number
	local i, k = 1, 0
	while i <= #text do
		local j = math.min(#text, i + 800000)
		if j < #text then
			local cut = string.find(string.sub(text, i, j), "\n[^\n]*$")
			if cut then
				j = i + cut - 1
			end
		end
		k += 1
		HttpService:PostAsync("http://127.0.0.1:58763/save/" .. name .. (k > 1 and ("_" .. k) or ""), string.sub(text, i, j), Enum.HttpContentType.TextPlain, false)
		i = j + 1
	end
	return k
end
local function oldMap(p: Vector3): boolean
	return p.X > -2600 and p.X < 3200 and p.Z > -1400 and p.Z < 3400
end
task.spawn(function()
	local sum = {}
	local ok, err = pcall(function()
		local Map = workspace.Map
		-- (1) trunks
		local rows = { "path\tparent\tx\tz\tsx\tsy\tsz\tground\theights\tcx\tcz\thx\thz" }
		local rpTree = RaycastParams.new()
		rpTree.FilterType = Enum.RaycastFilterType.Include
		local rpMap = RaycastParams.new()
		rpMap.FilterType = Enum.RaycastFilterType.Include
		rpMap.FilterDescendantsInstances = { Map, workspace.Terrain }
		local kinds: { [string]: any } = {}
		local n = 0
		local function groundBy(part: BasePart): number
			local tree = part.Parent
			local best = -math.huge
			local top = part.Position.Y + part.Size.Y / 2
			for _, o in { Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, 4), Vector3.new(0, 0, -4) } do
				local from = Vector3.new(part.Position.X + o.X, top, part.Position.Z + o.Z)
				local left = part.Size.Y + 30
				for _ = 1, 6 do
					local hit = workspace:Raycast(from, Vector3.new(0, -left, 0), rpMap)
					if not hit then
						break
					end
					if tree and hit.Instance:IsDescendantOf(tree) then
						left -= (from.Y - hit.Position.Y) + 0.05
						from = hit.Position - Vector3.new(0, 0.05, 0)
						if left <= 0 then
							break
						end
					else
						best = math.max(best, hit.Position.Y)
						break
					end
				end
			end
			return if best == -math.huge then part.Position.Y - part.Size.Y / 2 else best
		end
		for _, d in Map:GetDescendants() do
			n += 1
			if n % 3000 == 0 then
				task.wait()
			end
			if d:IsA("BasePart") and d.Name == "Trunk" and d.Transparency < 0.95 and not oldMap(d.Position) then
				rpTree.FilterDescendantsInstances = { d }
				local ground = groundBy(d)
				local half = math.max(d.Size.X, d.Size.Z) / 2 + 1
				local px, pz = d.Position.X, d.Position.Z
				local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
				local heights = 0
				for hi = 0, 7 do
					local y = ground + 2 + hi * 0.5
					local any = false
					local o = -half
					while o <= half do
						local a = workspace:Raycast(Vector3.new(px - half - 1, y, pz + o), Vector3.new(2 * half + 2, 0, 0), rpTree)
						if a then
							local b = workspace:Raycast(Vector3.new(px + half + 1, y, pz + o), Vector3.new(-2 * half - 2, 0, 0), rpTree)
							any = true
							x0 = math.min(x0, a.Position.X)
							x1 = math.max(x1, if b then b.Position.X else a.Position.X)
							z0, z1 = math.min(z0, pz + o), math.max(z1, pz + o)
						end
						local c = workspace:Raycast(Vector3.new(px + o, y, pz - half - 1), Vector3.new(0, 0, 2 * half + 2), rpTree)
						if c then
							local e = workspace:Raycast(Vector3.new(px + o, y, pz + half + 1), Vector3.new(0, 0, -2 * half - 2), rpTree)
							any = true
							z0 = math.min(z0, c.Position.Z)
							z1 = math.max(z1, if e then e.Position.Z else c.Position.Z)
							x0, x1 = math.min(x0, px + o), math.max(x1, px + o)
						end
						o += 0.5
					end
					if any then
						heights += 1
					end
				end
				local par = d.Parent and d.Parent.Name or "?"
				local cx, cz, hx, hz = 0, 0, 0, 0
				if heights > 0 then
					cx, cz, hx, hz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
				end
				table.insert(rows, string.format("%s\t%s\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.2f\t%d\t%.2f\t%.2f\t%.2f\t%.2f",
					(string.gsub(d.Parent:GetFullName(), "^Workspace%.Map%.", "")), par, px, pz, d.Size.X, d.Size.Y, d.Size.Z, ground, heights, cx, cz, hx, hz))
				local k = kinds[par]
				if not k then
					k = { n = 0, none = 0, sum = 0, max = 0 }
					kinds[par] = k
				end
				k.n += 1
				if heights == 0 then
					k.none += 1
				end
				local r = math.max(hx, hz)
				k.sum += r
				k.max = math.max(k.max, r)
				if #rows % 60 == 0 then
					task.wait()
				end
			end
		end
		local files = post("P1_trunks2", table.concat(rows, "\n"))
		table.insert(sum, (#rows - 1) .. " trunks in " .. files .. " file(s) (heights from the ground beside each tree). By kind: count, nothing solid at body height, mean and largest half extent:")
		for name, v in kinds do
			table.insert(sum, string.format("  %s: %d, %d, %.2f, %.2f", name, v.n, v.none, v.sum / math.max(1, v.n), v.max))
		end
		-- (2) what else stands beside a sidewalk
		local SKIP = { Trunk = true, Pole = true, RetainingWall = true, Post = true, Mast = true }
		local walks = {}
		for _, d in Map.MXLand:GetDescendants() do
			n += 1
			if n % 4000 == 0 then
				task.wait()
			end
			if d:IsA("BasePart") then
				local low = string.lower(d.Parent:GetFullName() .. "." .. d.Name)
				if string.find(low, "sidewalk") or string.find(low, "walk") then
					table.insert(walks, d)
				end
			end
		end
		local isWalk = {}
		for _, w in walks do
			isWalk[w] = true
		end
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Include
		local roots = { Map.MXBuildings, Map.MXLand, Map.Roads }
		for _, nm in { "Stores", "Banks" } do
			if Map:FindFirstChild(nm) then
				table.insert(roots, Map[nm])
			end
		end
		op.FilterDescendantsInstances = roots
		local seen = {}
		local near = { "path\tname\tclass\tshape\tx\ty\tz\tsx\tsy\tsz\tr00\tr01\tr02\tr10\tr11\tr12\tr20\tr21\tr22\twalktop" }
		local byName: { [string]: number } = {}
		for wi, w in walks do
			if wi % 40 == 0 then
				task.wait()
			end
			local top = w.Position.Y + w.Size.Y / 2
			-- (sloped walks: the part's own frame, lifted along its up; flat ones the same thing)
			local cf = w.CFrame * CFrame.new(0, w.Size.Y / 2 + 3.75, 0)
			local size = Vector3.new(w.Size.X + 6, 4.5, w.Size.Z + 6)
			for _, part in workspace:GetPartBoundsInBox(cf, size, op) do
				if not seen[part] and not isWalk[part] and not SKIP[part.Name] and part.Transparency < 0.95 and part.Size.Magnitude > 0.6 then
					seen[part] = true
					local c = { part.CFrame:GetComponents() }
					local t = { (string.gsub(part.Parent:GetFullName(), "^Workspace%.Map%.", "")), part.Name, part.ClassName, part:IsA("Part") and part.Shape.Name or "-" }
					for i = 1, 3 do
						table.insert(t, string.format("%.2f", c[i]))
					end
					table.insert(t, string.format("%.2f", part.Size.X))
					table.insert(t, string.format("%.2f", part.Size.Y))
					table.insert(t, string.format("%.2f", part.Size.Z))
					for i = 4, 12 do
						table.insert(t, string.format("%.3f", c[i]))
					end
					table.insert(t, string.format("%.2f", top))
					table.insert(near, table.concat(t, "\t"))
					byName[part.Name] = (byName[part.Name] or 0) + 1
				end
			end
		end
		local files2 = post("P1_near", table.concat(near, "\n"))
		table.insert(sum, (#near - 1) .. " other parts beside " .. #walks .. " sidewalk parts in " .. files2 .. " file(s). The most common names:")
		local list = {}
		for name, c in byName do
			table.insert(list, { name, c })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		for i = 1, math.min(#list, 40) do
			table.insert(sum, "  " .. list[i][1] .. " " .. list[i][2])
		end
	end)
	if not ok then
		table.insert(sum, "ERROR " .. tostring(err))
	end
	state.text = table.concat(sum, "\n")
	state.finished = true
	pcall(function()
		HttpService:PostAsync("http://127.0.0.1:58763/save/P1_blockers_done", state.text, Enum.HttpContentType.TextPlain, false)
	end)
end)
return "started"
