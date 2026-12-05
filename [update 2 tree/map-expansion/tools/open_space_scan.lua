-- open_space_scan.lua (2026-11-22, read-only, edit mode): where is the land empty, and how full is each city?
--   local run = loadstring(source)(); return run({ cell = 512 })
-- Returns text: (1) Map's children with part counts, (2) a character map of the world (one char per cell):
--   "~" sea, "." land with nothing but road parts, "-" road parts only, digits = log2 of non-road parts in the cell,
--   (3) per fill folder: buildings, footprint share of the folder's own box, heights, distinct designs.
return function(opts)
	opts = opts or {}
	local CELL = opts.cell or 512
	local map = workspace:FindFirstChild("Map")
	local out = {}
	local function say(s)
		out[#out + 1] = s
	end

	-- (1) children
	local roadCells, otherCells = {}, {}
	local function key(x, z)
		return math.floor(x / CELL) .. "," .. math.floor(z / CELL)
	end
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local kids = {}
	for _, child in ipairs(map:GetChildren()) do
		local n = 0
		local isRoad = child.Name == "Roads" or child.Name == "Bounds" or child.Name == "EdgeWall"
		local bucket = isRoad and roadCells or otherCells
		for _, d in ipairs(child:GetDescendants()) do
			if d:IsA("BasePart") then
				n += 1
				local p = d.Position
				local k = key(p.X, p.Z)
				bucket[k] = (bucket[k] or 0) + 1
				if not isRoad or child.Name == "Roads" then
					minX = math.min(minX, p.X)
					maxX = math.max(maxX, p.X)
					minZ = math.min(minZ, p.Z)
					maxZ = math.max(maxZ, p.Z)
				end
			end
		end
		kids[#kids + 1] = { child.Name, n }
	end
	table.sort(kids, function(a, b)
		return a[2] > b[2]
	end)
	local line = {}
	for _, k in ipairs(kids) do
		line[#line + 1] = k[1] .. "=" .. k[2]
	end
	say("MAP CHILDREN: " .. table.concat(line, "  "))
	for _, name in ipairs({ "MXBuildings", "MXLand" }) do
		local f = map:FindFirstChild(name)
		if f then
			local l = {}
			for _, c in ipairs(f:GetChildren()) do
				local n = 0
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") then
						n += 1
					end
				end
				l[#l + 1] = c.Name .. "=" .. #c:GetChildren() .. "/" .. n
			end
			say(name .. " (children/parts): " .. table.concat(l, "  "))
		end
	end

	-- (2) the character map
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = false
	local cx0, cx1 = math.floor(minX / CELL), math.floor(maxX / CELL)
	local cz0, cz1 = math.floor(minZ / CELL), math.floor(maxZ / CELL)
	say(string.format("CELL %d; x cells %d..%d (x %d..%d), z cells %d..%d (z %d..%d); rows run north (top) to south",
		CELL, cx0, cx1, cx0 * CELL, (cx1 + 1) * CELL, cz0, cz1, cz0 * CELL, (cz1 + 1) * CELL))
	local land, empty, roadOnly, filled = 0, 0, 0, 0
	for cz = cz0, cz1 do
		local row = {}
		for cx = cx0, cx1 do
			local k = cx .. "," .. cz
			local o = otherCells[k] or 0
			local r = roadCells[k] or 0
			-- land if any of five probes hits dry terrain
			local dry = 0
			for _, off in ipairs({ { 0.5, 0.5 }, { 0.2, 0.2 }, { 0.8, 0.2 }, { 0.2, 0.8 }, { 0.8, 0.8 } }) do
				local hit = workspace:Raycast(Vector3.new((cx + off[1]) * CELL, 1500, (cz + off[2]) * CELL), Vector3.new(0, -1700, 0), params)
				if hit and hit.Material ~= Enum.Material.Water then
					dry += 1
				end
			end
			local ch
			if o > 0 then
				ch = tostring(math.min(9, math.floor(math.log(o, 2) / 1.5)))
				filled += 1
				if dry >= 3 then
					land += 1
				end
			elseif dry >= 3 then
				land += 1
				if r > 0 then
					ch = "-"
					roadOnly += 1
				else
					ch = "."
					empty += 1
				end
			else
				ch = r > 0 and "=" or "~"
			end
			row[#row + 1] = ch
		end
		say(string.format("%6d %s", cz * CELL, table.concat(row)))
	end
	say(string.format("LAND CELLS %d: empty %d, road only %d; cells with any non-road part %d (digit = floor(log2(parts)/1.5); '=' a road over sea)",
		land, empty, roadOnly, filled))

	-- (3) the fills
	local function stats(folder)
		local n, area = 0, 0
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		local hs, designs = {}, {}
		for _, b in ipairs(folder:GetChildren()) do
			if b:IsA("Model") then
				local ok, cf, size = pcall(function()
					return b:GetBoundingBox()
				end)
				if ok and size.X > 1 then
					n += 1
					area += size.X * size.Z
					x0 = math.min(x0, cf.X - size.X / 2)
					x1 = math.max(x1, cf.X + size.X / 2)
					z0 = math.min(z0, cf.Z - size.Z / 2)
					z1 = math.max(z1, cf.Z + size.Z / 2)
					hs[#hs + 1] = size.Y
					local d = b:GetAttribute("Design") or b:GetAttribute("Kind") or b:GetAttribute("Prefab") or "?"
					designs[d] = (designs[d] or 0) + 1
				end
			end
		end
		if n == 0 then
			return folder.Name .. ": no models"
		end
		table.sort(hs)
		local nd = 0
		for _ in pairs(designs) do
			nd += 1
		end
		local box = (x1 - x0) * (z1 - z0)
		return string.format("%s: %d buildings, box %d x %d, footprints %.1f %% of the box, height min %d / median %d / p90 %d / max %d, designs %d",
			folder.Name, n, x1 - x0, z1 - z0, 100 * area / box, hs[1], hs[math.ceil(n / 2)], hs[math.ceil(n * 0.9)], hs[n], nd)
	end
	local mxb = map:FindFirstChild("MXBuildings")
	if mxb then
		for _, f in ipairs(mxb:GetChildren()) do
			say(stats(f))
		end
	end
	-- the old city for comparison: any folder named Buildings under Map's districts
	for _, child in ipairs(map:GetChildren()) do
		local b = child:FindFirstChild("Buildings")
		if b and #b:GetChildren() > 5 then
			say("OLD " .. child.Name .. "." .. stats(b))
		end
	end
	-- one building's attributes, to learn what a design is called
	local sample = mxb and mxb:FindFirstChild("FillJ") and mxb.FillJ:GetChildren()[1]
	if sample then
		local a = {}
		for k, v in pairs(sample:GetAttributes()) do
			a[#a + 1] = k .. "=" .. tostring(v)
		end
		say("SAMPLE " .. sample.Name .. " attrs: " .. table.concat(a, ", "))
	end
	return table.concat(out, "\n")
end
