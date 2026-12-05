-- map-expansion/58_roadside.lua: TREES BESIDE A REGION'S HIGHWAYS (the user, 2026-11-21, driving the new land: "just
-- add more things to the sides and around the map when driving to each of these areas"; then, asked: "Add trees
-- now"). The game's own fall trees (ServerStorage.MapProps.Fall, L.fallTree: breakable once build/map/breakables.lua
-- has run), in groves along every ground-level highway of the region's layout, both sides, 34 .. 125 studs off the
-- deck's edge: clear of every deck and exit lane (W.roadGap 30+), off the shore, out of the cities' and towns' boxes,
-- off the rail line, not on a building. No shadows (City 2's woods' rule). Palms on sand.
-- Written directly by the planning session under the user's one-hour deadline.
--   C.run("58_roadside.lua", mode)   mode "dry" | "apply" | "undo"; owns Map.MXLand.Roadside<tag>. Progress: _G.MX_Roadside.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local NAME = "Roadside" .. tostring(W.tag)
local land = L.folder(map, "MXLand")
if mode == "undo" or (mode == "apply" and land:FindFirstChild(NAME)) then
	C.waypoint("Before MX roadside trees (" .. mode .. ")")
	local f = land:FindFirstChild(NAME)
	if f then f:Destroy() end
	if mode == "undo" then
		C.waypoint("MX roadside trees (undo)")
		return if f then "Map.MXLand." .. NAME .. " removed" else "nothing to remove"
	end
end
local FALL = game:GetService("ServerStorage").MapProps.Fall
local STEP, NEAR, FAR, WANT, APART = 46, 34, 125, 1600, 20
local rng = Random.new(58021)
local boxes = {}
for _, g in W.Grids or {} do
	if g.box then
		table.insert(boxes, { math.min(g.box[1], g.box[3]) - 70, math.max(g.box[1], g.box[3]) + 70, math.min(g.box[2], g.box[4]) - 70, math.max(g.box[2], g.box[4]) + 70 })
	end
end
local function inBox(x: number, z: number): boolean
	for _, b in boxes do
		if x > b[1] and x < b[2] and z > b[3] and z < b[4] then return true end
	end
	return false
end
-- the plan: where a tree would stand
local plan, cell, tries = {}, {}, 0
local function tryAt(x: number, z: number)
	tries += 1
	if W.sdf(x, z) > -55 or W.roadGap(x, z) < 30 or inBox(x, z) then return end
	if math.abs(x + 560) < 40 and z > -1700 and z < 1100 then return end -- the rail line
	local key = math.floor(x / 32) * 4096 + math.floor(z / 32)
	for gx = -1, 1 do
		for gz = -1, 1 do
			for _, q in cell[key + gx * 4096 + gz] or {} do
				if (q.X - x) ^ 2 + (q.Y - z) ^ 2 < APART * APART then return end
			end
		end
	end
	local h, mat = W.height(x, z)
	cell[key] = cell[key] or {}
	table.insert(cell[key], Vector2.new(x, z))
	table.insert(plan, { x = x, z = z, h = h, sand = mat == "Sand" })
end
local roads = {}
for _, ch in W.Chains do
	if ch.kind == "highway" and not ch.raised and not ch.district then
		local n = 0
		for i = 2, #ch.pts do
			local a, b = ch.pts[i - 1], ch.pts[i]
			local d = V3(b.X - a.X, 0, b.Z - a.Z)
			local len = d.Magnitude
			if len > 1 then
				local u = d / len
				local r = V3(-u.Z, 0, u.X)
				for s = 0, len, STEP do
					local c = V3(a.X, 0, a.Z) + u * s
					-- groves: a slow pattern along the land decides where trees stand at all, and how thick
					local grove = math.sin(c.X / 260 + 0.6) * math.cos(c.Z / 230 - 1.1) + 0.5 * math.sin((c.X - c.Z) / 120)
					if grove > -0.35 then
						for _, side in { -1, 1 } do
							for _ = 1, (if grove > 0.45 then 3 elseif grove > 0 then 2 else 1) do
								local off = ch.width / 2 + rng:NextNumber(NEAR, FAR)
								local p = c + r * (side * off) + u * rng:NextNumber(-STEP / 2, STEP / 2)
								local before = #plan
								tryAt(p.X, p.Z)
								n += #plan - before
							end
						end
					end
				end
			end
		end
		if n > 0 then table.insert(roads, ("%s %d"):format(ch.name, n)) end
	end
end
-- (never more than WANT: the far ones dropped evenly)
if #plan > WANT then
	local keep, step = {}, #plan / WANT
	for k = 1, WANT do keep[k] = plan[math.floor((k - 1) * step) + 1] end
	plan = keep
end
local head = ("%s: %d trees in %d tries (%s)"):format(NAME, #plan, tries, table.concat(roads, ", "))
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end
local state = { done = 0, total = #plan, finished = false, err = nil, report = nil }
_G.MX_Roadside = state
task.spawn(function()
	local ok, err = pcall(function()
		local f = L.folder(land, NAME)
		local builds = OverlapParams.new()
		builds.FilterType = Enum.RaycastFilterType.Include
		local list = {}
		for _, n in { "MXBuildings", "City2Buildings", "GarageBank" } do
			local b = map:FindFirstChild(n)
			if b then table.insert(list, b) end
		end
		builds.FilterDescendantsInstances = list
		local t0, built, parts, skipped = os.clock(), 0, 0, 0
		for n, p in plan do
			state.done = n
			if #list > 0 and #workspace:GetPartBoundsInBox(CFrame.new(p.x, p.h + 30, p.z), V3(44, 80, 44), builds) > 0 then
				skipped += 1
				continue
			end
			local proto = if p.sand and FALL:FindFirstChild("Palm") then FALL.Palm elseif rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
			local m = L.fallTree(proto, V3(p.x, p.h, p.z), rng, rng:NextNumber(0.9, 1.6), f)
			m:SetAttribute("MX", true)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false
					parts += 1
				end
			end
			built += 1
			if os.clock() - t0 > 0.02 then
				task.wait()
				t0 = os.clock()
			end
		end
		C.waypoint("MX roadside trees " .. NAME)
		state.report = ("%s\nplanted %d (%d parts), %d left out (a building there)"):format(head, built, parts, skipped)
	end)
	if not ok then state.err = tostring(err) end
	state.finished = true
end)
return "roadside trees started: " .. #plan .. "; poll _G.MX_Roadside"
