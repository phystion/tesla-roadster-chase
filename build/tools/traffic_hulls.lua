-- traffic_hulls.lua (2026-11-12, user: "make the cars on road have more accurate collision systems, some cars have hitboxes
-- bigger than their models"): measures each CarPack traffic car's real outline seen from above, for src/Shared/TrafficHulls.lua.
-- Edit mode only, nothing made in the place: each car's meshes are built as MeshParts (PreciseConvexDecomposition) in a
-- WorldModel under CoreGui (never saved) at their TrafficCars sizes and offsets (catalog units, the car facing -Z), and rays
-- from the sides, the front and the back find the outline of everything from the ground up to Cut of the car's height (the
-- body and the wheels: wing mirrors, roof aerials and high wings are above it). The outline is mirrored left / right, its
-- convex hull taken and thinned to at most MaxPoints corners.
-- Run with execute_luau (edit):
--   local run = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/traffic_hulls.lua", true))()
--   run({ start = true })   starts it in the background (the meshes download one by one); results in _G.TrafficHulls
--   run({})                 the state: done / total, errors, and when finished the JSON of every hull
local AS = game:GetService("AssetService")
local CoreGui = game:GetService("CoreGui")
local HS = game:GetService("HttpService")

local CUT = 0.55 -- share of the car's height, from the ground
local ROW = 0.3 -- catalog units between ray rows (0.17 game studs)
local SLICES = 72 -- along the car
local COLUMNS = 28 -- across it
local MAX_POINTS = 12
local MIN_POINTS = 8
local LOSS = 0.0015 -- thinning below MaxPoints goes on while a corner costs less than this share of the area

local function cross(o, a, b)
	return (a.X - o.X) * (b.Y - o.Y) - (a.Y - o.Y) * (b.X - o.X)
end

local function hull(points: { Vector2 }): { Vector2 }
	table.sort(points, function(a, b)
		return if a.X == b.X then a.Y < b.Y else a.X < b.X
	end)
	local lower, upper = {}, {}
	for _, p in points do
		while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p) <= 0 do
			table.remove(lower)
		end
		table.insert(lower, p)
	end
	for i = #points, 1, -1 do
		local p = points[i]
		while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p) <= 0 do
			table.remove(upper)
		end
		table.insert(upper, p)
	end
	table.remove(lower)
	table.remove(upper)
	for _, p in upper do
		table.insert(lower, p)
	end
	return lower
end

local function area(poly: { Vector2 }): number
	local a = 0
	for i = 1, #poly do
		local p, q = poly[i], poly[i % #poly + 1]
		a += p.X * q.Y - q.X * p.Y
	end
	return math.abs(a) / 2
end

local function thin(poly: { Vector2 }): { Vector2 }
	local total = area(poly)
	while #poly > MIN_POINTS do
		local best, bestLoss = nil, math.huge
		for i = 1, #poly do
			local a, b, c = poly[(i - 2) % #poly + 1], poly[i], poly[i % #poly + 1]
			local loss = math.abs(cross(a, b, c)) / 2
			if loss < bestLoss then
				best, bestLoss = i, loss
			end
		end
		if #poly <= MAX_POINTS and bestLoss > total * LOSS then
			break
		end
		table.remove(poly, best)
	end
	return poly
end

local function measure(name: string, d: any, wm: WorldModel): any
	local W, H, L = d.size[1], d.size[2], d.size[3]
	local made = {}
	for _, e in d.parts do
		local mp = AS:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(e[1])), {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
		})
		mp.Anchored = true
		mp.Size = Vector3.new(e[3], e[4], e[5])
		mp.CFrame = CFrame.new(e[6], e[7], e[8])
		mp.Parent = wm
		table.insert(made, mp)
	end
	task.wait(0.4)
	local yLo, yHi = -H / 2 + 0.25, -H / 2 + CUT * H
	local pts = {}
	local rays, hits = 0, 0
	local maxX, minZ, maxZ = 0, 0, 0
	-- the sides: per slice along the car, the furthest out anything reaches
	for i = 0, SLICES do
		local z = -L / 2 + L * i / SLICES
		local out = nil
		local y = yLo
		while y <= yHi do
			for _, sx in { 1, -1 } do
				rays += 1
				local r = wm:Raycast(Vector3.new(sx * W, y, z), Vector3.new(-sx * W, 0, 0))
				if r then
					hits += 1
					local x = math.abs(r.Position.X)
					out = if out then math.max(out, x) else x
				end
			end
			y += ROW
		end
		if out then
			maxX = math.max(maxX, out)
			table.insert(pts, Vector2.new(out, z))
			table.insert(pts, Vector2.new(-out, z))
		end
	end
	-- the nose and the tail: per column across the car
	for j = 0, COLUMNS do
		local x = W / 2 * j / COLUMNS
		local front, back = nil, nil
		local y = yLo
		while y <= yHi do
			for _, sx in { 1, -1 } do
				rays += 2
				local rf = wm:Raycast(Vector3.new(sx * x, y, -L), Vector3.new(0, 0, L))
				if rf then
					hits += 1
					front = if front then math.min(front, rf.Position.Z) else rf.Position.Z
				end
				local rb = wm:Raycast(Vector3.new(sx * x, y, L), Vector3.new(0, 0, -L))
				if rb then
					hits += 1
					back = if back then math.max(back, rb.Position.Z) else rb.Position.Z
				end
			end
			y += ROW
		end
		if front then
			minZ = math.min(minZ, front)
			table.insert(pts, Vector2.new(x, front))
			table.insert(pts, Vector2.new(-x, front))
		end
		if back then
			maxZ = math.max(maxZ, back)
			table.insert(pts, Vector2.new(x, back))
			table.insert(pts, Vector2.new(-x, back))
		end
	end
	for _, mp in made do
		mp:Destroy()
	end
	if #pts < 8 then
		return { err = "no outline (" .. hits .. " hits of " .. rays .. " rays)" }
	end
	local full = hull(pts)
	local fullArea = area(full)
	local poly = thin(table.clone(full))
	local flatList = {}
	for _, p in poly do
		table.insert(flatList, math.floor(p.X * 1000 + 0.5) / 1000)
		table.insert(flatList, math.floor(p.Y * 1000 + 0.5) / 1000)
	end
	return {
		hull = flatList, points = #poly, fullPoints = #full, area = area(poly), fullArea = fullArea, box = W * L,
		width = maxX * 2, length = maxZ - minZ, front = minZ, back = maxZ, boxW = W, boxL = L, rays = rays, hits = hits,
	}
end

return function(opts: any): string
	local G = _G.TrafficHulls
	if opts.start then
		local Cars = require(game:GetService("ReplicatedStorage").Shared.TrafficCars).Cars
		local names = {}
		for name in Cars do
			table.insert(names, name)
		end
		table.sort(names)
		G = { total = #names, done = 0, out = {}, errors = {}, finished = false }
		_G.TrafficHulls = G
		task.spawn(function()
			local wm = Instance.new("WorldModel")
			wm.Name = "TrafficHullProbe"
			wm.Parent = CoreGui
			for _, name in names do
				if opts.only and not opts.only[name] then
					G.done += 1
					continue
				end
				local ok, res = pcall(measure, name, Cars[name], wm)
				if ok and res.hull then
					G.out[name] = res
				else
					G.errors[name] = if ok then res.err else tostring(res)
				end
				G.done += 1
			end
			wm:Destroy()
			G.finished = true
		end)
		return "started " .. #names
	end
	if not G then
		return "not started"
	end
	if not G.finished then
		return "running " .. G.done .. " / " .. G.total
	end
	return HS:JSONEncode({ out = G.out, errors = G.errors })
end
