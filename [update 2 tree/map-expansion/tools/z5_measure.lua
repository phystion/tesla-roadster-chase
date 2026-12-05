-- z5_measure.lua (coordinator, 2026-11-24): the Z5 designer's measuring list (reports\Z5_design.md section 9).
-- READ ONLY, edit mode: nothing is made, changed or selected. Sliced (a wait every SLICE steps) so a play test in the
-- same Studio does not hitch. Results are POSTed as text to the read-back receiver: stage_readback\Z5_<name>.lua.
--   _G.Z5M = { pass = "units" | "near" | "buildings" | "catalogue" | "ground" | "all" }   state: _G.Z5M_STATE
local HttpService = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local OPT = _G.Z5M or { pass = "all" }
_G.Z5M = nil
local SLICE = 1200
local steps = 0
local function tick1()
	steps += 1
	if steps % SLICE == 0 then
		task.wait()
	end
end
local function post(name: string, text: string)
	local MAX = 850000
	local n, i = 0, 1
	while i <= #text do
		local j = math.min(#text, i + MAX - 1)
		if j < #text then
			local k = string.find(string.sub(text, i, j), "\n[^\n]*$")
			if k then
				j = i + k - 1
			end
		end
		n += 1
		HttpService:PostAsync("http://127.0.0.1:58763/save/Z5_" .. name .. (n > 1 and ("_" .. n) or ""), string.sub(text, i, j), Enum.HttpContentType.TextPlain, false)
		i = j + 1
	end
	return n
end

-- the district's edge (reports\Z5_design.md section 9 item 1; the beltway's centre line from tools\z5_data\net.json)
local POLY = {
	{ 11628, -6170 }, { 11762, -6170 }, { 11904, -6170 }, { 12045, -6170 }, { 12095, -6168 }, { 12144, -6160 }, { 12192, -6148 },
	{ 12238, -6131 }, { 12283, -6110 }, { 12325, -6084 }, { 12365, -6055 }, { 12401, -6021 }, { 12434, -5985 }, { 12463, -5945 },
	{ 12488, -5902 }, { 12548, -5788 }, { 12608, -5674 }, { 12668, -5560 }, { 12727, -5446 }, { 12787, -5332 }, { 12847, -5218 },
	{ 12865, -5179 }, { 12879, -5138 }, { 12890, -5096 }, { 12896, -5053 }, { 12898, -5009 }, { 12898, -4544 }, { 12898, -3892 },
	{ 12895, -3843 }, { 12887, -3795 }, { 12874, -3748 }, { 12856, -3703 }, { 12833, -3659 }, { 12805, -3619 }, { 12774, -3582 },
	{ 12738, -3548 }, { 12699, -3519 }, { 12657, -3494 }, { 12540, -3433 }, { 12424, -3371 }, { 12307, -3310 }, { 12190, -3249 },
	{ 12074, -3188 }, { 11957, -3127 }, { 11913, -3107 }, { 11868, -3091 }, { 11821, -3079 }, { 11773, -3072 }, { 11725, -3070 },
	{ 11628, -3070 }, { 11628, -3666 }, { 11463, -3952 }, { 11718, -4099 }, { 11718, -4989 }, { 11463, -5136 }, { 11628, -5422 },
}
local function inside(x: number, z: number): boolean
	local c = false
	local j = #POLY
	for i = 1, #POLY do
		local xi, zi, xj, zj = POLY[i][1], POLY[i][2], POLY[j][1], POLY[j][2]
		if (zi > z) ~= (zj > z) and x < (xj - xi) * (z - zi) / (zj - zi) + xi then
			c = not c
		end
		j = i
	end
	return c
end
local BX0, BX1, BZ0, BZ1 = 11380, 12960, -6230, -3010 -- the box the unit dump covers (the edge + the seam rows)

local function r1(v: number): string
	return string.format("%.1f", v)
end
local function attrs(inst: Instance): string
	local t = {}
	for k, v in inst:GetAttributes() do
		local s = tostring(v)
		if #s > 60 then
			s = string.sub(s, 1, 60) .. "~"
		end
		table.insert(t, k .. "=" .. s)
	end
	table.sort(t)
	return table.concat(t, ";")
end
local function countIn(inst: Instance): (number, number, number)
	local parts, lights, scripts = 0, 0, 0
	if inst:IsA("BasePart") then
		parts = 1
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("LuaSourceContainer") then
			scripts += 1
		end
	end
	return parts, lights, scripts
end

local done = {}
_G.Z5M_STATE = { running = true, done = done }

local function passUnits()
	local rows = { "path\tname\tclass\tcx\tcy\tcz\tsx\tsy\tsz\tyaw\tparts\tlights\tinside\tattrs" }
	local agg: { [string]: any } = {}
	local function unitRow(path: string, inst: Instance, cf: CFrame, size: Vector3, parts: number, lights: number)
		local _, yaw = cf:ToOrientation()
		table.insert(rows, table.concat({
			path, inst.Name, inst.ClassName, r1(cf.X), r1(cf.Y), r1(cf.Z), r1(size.X), r1(size.Y), r1(size.Z),
			string.format("%.0f", math.deg(yaw)), tostring(parts), tostring(lights), inside(cf.X, cf.Z) and "1" or "0", attrs(inst),
		}, "\t"))
	end
	local function walk(folder: Instance, path: string)
		for _, c in folder:GetChildren() do
			tick1()
			if c:IsA("Model") then
				local p = c:GetPivot().Position
				if p.X > BX0 - 400 and p.X < BX1 + 400 and p.Z > BZ0 - 400 and p.Z < BZ1 + 400 then
					local cf, size = c:GetBoundingBox()
					if cf.X + size.X / 2 > BX0 and cf.X - size.X / 2 < BX1 and cf.Z + size.Z / 2 > BZ0 and cf.Z - size.Z / 2 < BZ1 then
						if size.X > 1500 or size.Z > 1500 then
							-- (a Model used as a folder: look inside it)
							walk(c, path .. "/" .. c.Name)
						else
							local parts, lights = countIn(c)
							unitRow(path, c, cf, size, parts, lights)
						end
					end
				end
			elseif c:IsA("BasePart") then
				local p = c.Position
				if p.X > BX0 and p.X < BX1 and p.Z > BZ0 and p.Z < BZ1 then
					local key = path .. "\t" .. c.Name
					local a = agg[key]
					if not a then
						a = { n = 0, inN = 0, list = {}, x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge, y0 = math.huge, y1 = -math.huge, lights = 0 }
						agg[key] = a
					end
					a.n += 1
					local isIn = inside(p.X, p.Z)
					if isIn then
						a.inN += 1
					end
					local _, lights = countIn(c)
					a.lights += lights
					a.x0, a.x1 = math.min(a.x0, p.X), math.max(a.x1, p.X)
					a.z0, a.z1 = math.min(a.z0, p.Z), math.max(a.z1, p.Z)
					a.y0, a.y1 = math.min(a.y0, p.Y - c.Size.Y / 2), math.max(a.y1, p.Y + c.Size.Y / 2)
					if a.n <= 40 then
						table.insert(a.list, { c, lights })
					end
				end
			elseif c:IsA("Folder") then
				walk(c, path .. "/" .. c.Name)
			end
		end
	end
	for _, top in workspace:GetChildren() do
		if top:IsA("Folder") or (top:IsA("Model") and top.Name ~= "Camera") then
			walk(top, top.Name)
		end
	end
	local aggRows = { "path\tname\tcount\tinside\tlights\tx0\tx1\tz0\tz1\ty0\ty1" }
	for key, a in agg do
		tick1()
		if a.n <= 40 then
			local path = string.match(key, "^(.-)\t")
			for _, e in a.list do
				unitRow(path, e[1], e[1].CFrame, e[1].Size, 1, e[2])
			end
		else
			table.insert(aggRows, table.concat({ key, tostring(a.n), tostring(a.inN), tostring(a.lights), r1(a.x0), r1(a.x1), r1(a.z0), r1(a.z1), r1(a.y0), r1(a.y1) }, "\t"))
		end
	end
	post("units", table.concat(rows, "\n"))
	post("units_agg", table.concat(aggRows, "\n"))
	done.units = #rows .. " rows, " .. #aggRows .. " agg"
end

local POINTS = {
	{ "RING", 12288, -4544 }, { "DOCK", 12027, -5338 }, { "LAB", 12252, -4851 }, { "CAPE", 12248, -4217 }, { "GARDEN", 12012, -3730 },
	{ "FORK_N", 11674, -5670 }, { "FORK_S", 11674, -3418 }, { "SPIRE", 10948, -4544 },
}
local function passNear()
	local R2 = 1024 * 1024
	local cnt = {}
	for i = 1, #POINTS do
		cnt[i] = { parts = 0, lights = 0, partsOut = 0, lightsOut = 0, top = {} }
	end
	local function add(i: number, pos: Vector3, isLight: boolean, inst: Instance)
		local c = cnt[i]
		local isIn = inside(pos.X, pos.Z)
		if isLight then
			c.lights += 1
			if not isIn then
				c.lightsOut += 1
			end
		else
			c.parts += 1
			if not isIn then
				c.partsOut += 1
			end
		end
		-- by the top folder under Map (or workspace)
		local a = inst
		local name = "?"
		while a and a.Parent do
			if a.Parent == workspace.Map or (a.Parent == workspace and a ~= workspace.Map) then
				name = a.Name
				if a.Parent == workspace.Map and (a.Name == "Roads" or a.Name == "MXLand" or a.Name == "MXBuildings" or a.Name == "City2Buildings" or a.Name == "City2Land") then
					-- one level deeper for the big folders
					local b = inst
					while b.Parent ~= a do
						b = b.Parent
					end
					name = a.Name .. "/" .. b.Name
				end
				break
			end
			a = a.Parent
		end
		local key = name .. (isLight and " [L]" or "")
		c.top[key] = (c.top[key] or 0) + 1
	end
	local all = workspace:GetDescendants()
	for _, d in all do
		tick1()
		local pos: Vector3? = nil
		local isLight = false
		if d:IsA("BasePart") then
			pos = d.Position
		elseif d:IsA("Light") then
			isLight = true
			local p = d.Parent
			if p and p:IsA("BasePart") then
				pos = p.Position
			elseif p and p:IsA("Attachment") then
				pos = p.WorldPosition
			end
		end
		if pos and pos.X > 9900 and pos.X < 13340 and pos.Z > -6720 and pos.Z < -2370 then
			for i, P in POINTS do
				local dx, dz = pos.X - P[2], pos.Z - P[3]
				if dx * dx + dz * dz <= R2 then
					add(i, pos, isLight, d)
				end
			end
		end
	end
	local out = { "within 1,024 (horizontal distance) of each point: parts, lights; then the same with everything whose own position lies inside the district's edge left out" }
	for i, P in POINTS do
		local c = cnt[i]
		table.insert(out, string.format("%s (%d, %d): parts %d, lights %d; without the district's inside: parts %d, lights %d", P[1], P[2], P[3], c.parts, c.lights, c.partsOut, c.lightsOut))
		local t = {}
		for k, v in c.top do
			table.insert(t, { k, v })
		end
		table.sort(t, function(a, b)
			return a[2] > b[2]
		end)
		local s = {}
		for j = 1, math.min(#t, 40) do
			table.insert(s, t[j][1] .. " " .. t[j][2])
		end
		table.insert(out, "   by folder: " .. table.concat(s, ", "))
	end
	post("near", table.concat(out, "\n"))
	done.near = "ok"
end

local function passBuildings()
	local rows = { "folder\tname\tfirstChild\tscale\tpx\tpy\tpz\tsx\tsy\tsz\tyaw\tparts\tlights\tinside\tdoors\tattrs" }
	local B = workspace.Map.City2Buildings
	for _, fname in { "Lower", "Shore", "Outer", "Core", "Market", "Landmarks" } do
		local f = B:FindFirstChild(fname)
		if f then
			for _, m in f:GetChildren() do
				tick1()
				local cf, size
				local scale = "-"
				local first = m:GetChildren()[1]
				if m:IsA("Model") then
					cf, size = m:GetBoundingBox()
					scale = string.format("%.3f", m:GetScale())
				elseif m:IsA("BasePart") then
					cf, size = m.CFrame, m.Size
				else
					continue
				end
				local doors = {}
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and string.find(string.lower(d.Name), "door") then
						table.insert(doors, d.Name .. ":" .. r1(d.Size.Y) .. "@" .. r1(d.Position.Y - d.Size.Y / 2))
						if #doors >= 6 then
							break
						end
					end
				end
				local parts, lights = countIn(m)
				local _, yaw = cf:ToOrientation()
				table.insert(rows, table.concat({
					fname, m.Name, first and first.Name or "-", scale, r1(cf.X), r1(cf.Y - size.Y / 2), r1(cf.Z), r1(size.X), r1(size.Y), r1(size.Z),
					string.format("%.0f", math.deg(yaw)), tostring(parts), tostring(lights), inside(cf.X, cf.Z) and "1" or "0", table.concat(doors, ","), attrs(m),
				}, "\t"))
			end
		end
	end
	post("buildings", table.concat(rows, "\n"))
	done.buildings = #rows .. " rows"
end

local function passCatalogue()
	local rows = { "where\tname\tclass\tsx\tsy\tsz\tparts\tlights\tscripts\tdoors\tattrs" }
	local function one(where: string, m: Instance)
		tick1()
		local size
		if m:IsA("Model") then
			local _, s = m:GetBoundingBox()
			size = s
		elseif m:IsA("BasePart") then
			size = m.Size
		else
			return
		end
		local parts, lights, scripts = countIn(m)
		local doors = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and string.find(string.lower(d.Name), "door") then
				table.insert(doors, d.Name .. ":" .. r1(d.Size.Y))
				if #doors >= 4 then
					break
				end
			end
		end
		table.insert(rows, table.concat({ where, m.Name, m.ClassName, r1(size.X), r1(size.Y), r1(size.Z), tostring(parts), tostring(lights), tostring(scripts), table.concat(doors, ","), attrs(m) }, "\t"))
	end
	local function folder(where: string, f: Instance?)
		if not f then
			table.insert(rows, where .. "\t(missing)")
			return
		end
		for _, m in f:GetChildren() do
			if m:IsA("Folder") then
				folder(where .. "/" .. m.Name, m)
			else
				one(where, m)
			end
		end
	end
	local MP = SS:FindFirstChild("MapProps")
	folder("MapProps/Buildings", MP and MP:FindFirstChild("Buildings"))
	folder("MapProps/Fall", MP and MP:FindFirstChild("Fall"))
	folder("MapProps/NorthPole", MP and MP:FindFirstChild("NorthPole"))
	folder("ToolboxProps", SS:FindFirstChild("ToolboxProps"))
	folder("MXKit", SS:FindFirstChild("MXKit"))
	folder("MXKitIntake", SS:FindFirstChild("MXKitIntake"))
	folder("MapSource", SS:FindFirstChild("MapSource"))
	post("catalogue", table.concat(rows, "\n"))
	done.catalogue = #rows .. " rows"
end

local function passGround()
	local T = workspace.Terrain
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { T }
	params.IgnoreWater = false
	local out = { "x\tz\ty\tmaterial\tinside" }
	local hist = {}
	local lo, hi = math.huge, -math.huge
	for x = 11400, 12960, 64 do
		for z = -6208, -3008, 64 do
			tick1()
			local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -900, 0), params)
			local y, mat = -999, "none"
			if hit then
				y, mat = hit.Position.Y, hit.Material.Name
			end
			local isIn = inside(x, z)
			if isIn then
				hist[mat] = (hist[mat] or 0) + 1
				lo, hi = math.min(lo, y), math.max(hi, y)
			end
			table.insert(out, string.format("%d\t%d\t%.2f\t%s\t%s", x, z, y, mat, isIn and "1" or "0"))
		end
	end
	local sum = { string.format("lattice 64: inside the edge the ground runs %.2f .. %.2f", lo, hi) }
	for k, v in hist do
		table.insert(sum, "  " .. k .. " " .. v)
	end
	-- the deepest solid cell at five points
	for _, P in { { 12288, -4544 }, { 12027, -5338 }, { 12252, -4851 }, { 12248, -4217 }, { 12012, -3730 } } do
		local reg = Region3.new(Vector3.new(P[1] - 2, -96, P[2] - 2), Vector3.new(P[1] + 2, 16, P[2] + 2)):ExpandToGrid(4)
		local mats, occ = T:ReadVoxels(reg, 4)
		local s = occ.Size
		local lowest, topSolid = nil, nil
		for y = 1, s.Y do
			if occ[1][y][1] > 0 and mats[1][y][1] ~= Enum.Material.Air and mats[1][y][1] ~= Enum.Material.Water then
				local wy = reg.CFrame.Y - reg.Size.Y / 2 + (y - 1) * 4
				lowest = lowest or wy
				topSolid = wy
			end
		end
		table.insert(sum, string.format("  column (%d, %d): solid cells from y %s (the read began at %.0f) up to %s", P[1], P[2], tostring(lowest), reg.CFrame.Y - reg.Size.Y / 2, tostring(topSolid)))
	end
	-- water cells anywhere in the edge's box, y -16 .. 16
	local water, cells = 0, 0
	local wx0, wx1, wz0, wz1 = math.huge, -math.huge, math.huge, -math.huge
	for x = 11400, 12956, 256 do
		for z = -6208, -3012, 256 do
			task.wait()
			local reg = Region3.new(Vector3.new(x, -16, z), Vector3.new(math.min(x + 256, 12960), 16, math.min(z + 256, -3008))):ExpandToGrid(4)
			local mats = T:ReadVoxels(reg, 4)
			local s = mats.Size
			for i = 1, s.X do
				for j = 1, s.Y do
					for k = 1, s.Z do
						cells += 1
						if mats[i][j][k] == Enum.Material.Water then
							water += 1
							local wx, wz = x + (i - 1) * 4, z + (k - 1) * 4
							wx0, wx1, wz0, wz1 = math.min(wx0, wx), math.max(wx1, wx), math.min(wz0, wz), math.max(wz1, wz)
						end
					end
				end
			end
		end
	end
	table.insert(sum, string.format("  water cells in the box x 11400 .. 12960, z -6208 .. -3008, y -16 .. 16: %d of %d%s", water, cells, water > 0 and string.format(" (x %d .. %d, z %d .. %d)", wx0, wx1, wz0, wz1) or ""))
	post("ground", table.concat(sum, "\n") .. "\n\n" .. table.concat(out, "\n"))
	done.ground = "ok"
end

task.spawn(function()
	local order = { units = passUnits, near = passNear, buildings = passBuildings, catalogue = passCatalogue, ground = passGround }
	local list = OPT.pass == "all" and { "buildings", "catalogue", "ground", "units", "near" } or { OPT.pass }
	for _, name in list do
		local ok, err = pcall(order[name])
		if not ok then
			done[name] = "ERROR " .. tostring(err)
		end
	end
	_G.Z5M_STATE.running = false
	local t = {}
	for k, v in done do
		table.insert(t, k .. ": " .. tostring(v))
	end
	pcall(post, "measure_done", table.concat(t, "\n"))
end)
return "started"
