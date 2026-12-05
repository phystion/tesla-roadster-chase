-- build/map/ground.lua: grounding audit for every vegetation prop in workspace.Map, whoever
-- built it (forest, city, home, suburbs, coast, stunts, citystunts): Tree1, Tree3, Palm,
-- Bush, Grass1..4, FallenTree. Each one is raycast down (lib L.groundAt: collidable,
-- queryable surfaces only, other vegetation skipped) and moved up or down so its base sits
-- on the ground with the trunk slightly embedded (lib L.EMBED). The builders themselves now
-- ground new props through L.fallTree, so this pass mostly catches props from builders that
-- place them some other way, and terrain that changed after placement.
-- Run after the district builders and citystunts.lua, before breakables.lua (which reads
-- each tree's base).

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

local KINDS = { Tree1 = true, Tree3 = true, Palm = true, Bush = true, Grass1 = true, Grass2 = true, Grass3 = true, Grass4 = true, FallenTree = true }

----------------------------------------------------------------------------------------
-- Road corridors stay clear (user, 2026-10-21: "theres a part on highway that has trees
-- covering it - remove those"): a tree whose crown reaches over any RoadNetwork lane (up to
-- 25 studs above the deck) goes, and so does any forest prop (pole, lamp, undergrowth,
-- fallen tree, grass) standing on a road or poking up into an elevated deck.
----------------------------------------------------------------------------------------
local RN = L.roads()
local CELL = 200
local grid = {}
for _, e in RN.Edges do
	local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
	local pad = e.width / 2 + 40
	for cx = math.floor((math.min(a.X, b.X) - pad) / CELL), math.floor((math.max(a.X, b.X) + pad) / CELL) do
		for cz = math.floor((math.min(a.Z, b.Z) - pad) / CELL), math.floor((math.max(a.Z, b.Z) + pad) / CELL) do
			local k = cx .. "," .. cz
			grid[k] = grid[k] or {}
			table.insert(grid[k], e)
		end
	end
end
-- the deck height under (x, z) if a lane is within `reach` studs of the edge line there
local function deckNear(x: number, z: number, reach: number): (number?, number?)
	local list = grid[math.floor(x / CELL) .. "," .. math.floor(z / CELL)]
	if not list then
		return nil
	end
	local bestY, bestD = nil, nil
	for _, e in list do
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local abx, abz = b.X - a.X, b.Z - a.Z
		local L2 = abx * abx + abz * abz
		local t = if L2 > 0 then math.clamp(((x - a.X) * abx + (z - a.Z) * abz) / L2, 0, 1) else 0
		local px, pz = a.X + abx * t, a.Z + abz * t
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2) - e.width / 2
		if d < reach and (bestD == nil or d < bestD) then
			bestD, bestY = d, a.Y + (b.Y - a.Y) * t + RN.ROAD_TOP
		end
	end
	return bestY, bestD
end
local cleared, clearedProps = 0, 0
do
	local victims = {}
	for _, m in map:GetDescendants() do
		if m:IsA("Model") and KINDS[m.Name] then
			local cf, size = m:GetBoundingBox()
			local radius = math.max(size.X, size.Z) / 2
			local isTree = m.Name == "Tree1" or m.Name == "Tree3" or m.Name == "Palm"
			local reach = if isTree then radius * 0.85 else radius * 0.6 + 1
			local y, d = deckNear(cf.X, cf.Z, reach)
			if y then
				local lo, hi = cf.Y - size.Y / 2, cf.Y + size.Y / 2
				if hi > y - 3 and lo < y + 25 then
					table.insert(victims, m)
				end
			end
		end
	end
	-- forest furniture: power poles, road lamps, undergrowth on a deck or into one
	local forest = map:FindFirstChild("Forest")
	if forest then
		for _, m in forest:GetDescendants() do
			if m:IsA("Model") and not KINDS[m.Name] and m.Parent and not m.Parent:IsA("Model") then
				-- the base (pole / post), not the whole box: lamp arms reach over the road on purpose
				local cf, size = m:GetBoundingBox()
				local base = m:GetPivot().Position
				local y = deckNear(base.X, base.Z, 2)
				if y then
					local lo, hi = cf.Y - size.Y / 2, cf.Y + size.Y / 2
					if hi > y - 3 and lo < y + 25 then
						table.insert(victims, m)
						clearedProps += 1
					end
				end
			end
		end
	end
	for _, m in victims do
		if m.Parent then
			m:Destroy()
			cleared += 1
		end
	end
end

local moved, checked, noGround = 0, 0, 0
local worst, worstAt = 0, ""
local up, down, removed = 0, 0, 0

for _, m in map:GetDescendants() do
	if m:IsA("Model") and KINDS[m.Name] then
		checked += 1
		local trunk = m:FindFirstChild("Trunk")
		local cf, size = m:GetBoundingBox()
		local bottom, probe
		if trunk and trunk:IsA("BasePart") then
			bottom = trunk.Position.Y - trunk.Size.Y / 2
			probe = trunk.Position
		else
			bottom = cf.Y - size.Y / 2
			probe = cf.Position
		end
		-- ground: the trunk centre for trees, the mean of five points for low props
		local g
		if trunk then
			local hitInst
			g, hitInst = L.groundAt(Vector3.new(probe.X, 0, probe.Z), 700)
			if g and hitInst ~= workspace.Terrain and g - bottom > 6 then
				-- standing inside a building or under a deck: remove it
				m:Destroy()
				removed += 1
				continue
			end
		else
			local sum, n = 0, 0
			for _, o in { Vector3.zero, Vector3.new(0.35, 0, 0.35), Vector3.new(-0.35, 0, 0.35), Vector3.new(0.35, 0, -0.35), Vector3.new(-0.35, 0, -0.35) } do
				local q = cf.Position + Vector3.new(o.X * size.X, 0, o.Z * size.Z)
				local y = L.groundAt(Vector3.new(q.X, 0, q.Z), 700)
				if y then
					sum += y
					n += 1
				end
			end
			g = if n > 0 then sum / n else nil
		end
		if g then
			local scale = m:GetScale()
			local want = g - (L.EMBED[m.Name] or 0.5) * scale
			local delta = want - bottom
			if math.abs(delta) > 0.15 then
				m:PivotTo(m:GetPivot() + Vector3.new(0, delta, 0))
				moved += 1
				if delta > 0 then
					up += 1
				else
					down += 1
				end
				if math.abs(delta) > worst then
					worst = math.abs(delta)
					worstAt = string.format("%s %s at (%.0f, %.0f) moved %+.1f", m:GetFullName(), m.Name, probe.X, probe.Z, delta)
				end
			end
		else
			noGround += 1
		end
		if checked % 300 == 0 then
			task.wait()
		end
	end
end
return string.format("road corridors: removed %d (%d forest props) | ", cleared, clearedProps) .. string.format("ground: checked %d, moved %d (raised %d, lowered %d), removed %d (inside buildings), no ground %d; worst %.1f studs: %s", checked, moved, up, down, removed, noGround, worst, worstAt)
