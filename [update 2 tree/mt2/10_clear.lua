-- mt2/10_clear.lua: opens the old map's north edge and clears the new roads' beds on the OLD land.
-- Nothing is destroyed: everything goes to ServerStorage.MT2Removed (attribute MT2Parent = where it was).
--   mode "dry": only lists; "apply": moves; "undo": puts everything back.
local C, mode = ...
local W = C.world()
local map = C.map
local CollectionService = game:GetService("CollectionService")
local V3 = Vector3.new
local out = {}

if mode == "undo" then
	local n = 0
	local r = game:GetService("ServerStorage"):FindFirstChild("MT2Removed")
	if r then
		for _, f in r:GetChildren() do
			for _, c in f:GetChildren() do
				local path = c:GetAttribute("MT2Parent")
				local parent: Instance = game
				for _, seg in string.split(path, "/") do
					parent = parent:FindFirstChild(seg) or parent
				end
				c.Parent = parent
				n += 1
			end
		end
	end
	return "undo: " .. n .. " put back"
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
local function pick(inst: Instance, why: string)
	picked[inst] = why
end

-- 1. the old north edge (Loop 1 only: W.KeepEdge leaves it)
if not W.KeepEdge then
	if map:FindFirstChild("EdgeWallNorth") then pick(map.EdgeWallNorth, "edge") end
	for _, name in { "EdgeBlock", "Bounds" } do
		for _, p in map[name]:GetChildren() do
			if p:IsA("BasePart") and p.Position.Z < -1500 then pick(p, "edge") end
		end
	end
end

-- 2. what stands in the new roads' beds on the old land
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Include
op.FilterDescendantsInstances = { map }
local function unit(part: BasePart): Instance
	local p: Instance = part
	local best: Instance = part
	while p.Parent and p.Parent ~= map do
		if p:IsA("Model") then best = p end
		p = p.Parent
	end
	return best
end
for _, ch in W.Chains do
	local half = ch.width / 2
	for i = 1, #ch.pts - 1 do
		local a, b = ch.pts[i], ch.pts[i + 1]
		if math.max(a.Z, b.Z) > -2420 then
			local mid = (a + b) / 2
			local dir = V3(b.X - a.X, 0, b.Z - a.Z).Unit
			local right = dir:Cross(Vector3.yAxis)
			local len = V3(b.X - a.X, 0, b.Z - a.Z).Magnitude
			local my = mid.Y + 36 -- (an elevated chain clears its own level, not the ground under it)
			local cf = CFrame.lookAt(V3(mid.X, my, mid.Z), V3(mid.X, my, mid.Z) + V3(dir.X, 0, dir.Z).Unit)
			for _, part in workspace:GetPartBoundsInBox(cf, V3(half * 2 + 14, 70, len), op) do
				if part:IsDescendantOf(map.Roads:FindFirstChild("Loop1") or game.CoreGui) then continue end
				local u = unit(part)
				if picked[u] or (u:IsA("BasePart") and u.Position.Y + u.Size.Y / 2 < mid.Y + 0.9) then continue end
				-- how far the thing's middle and (for long pieces) its ends are from the new centre line
				local function off(p: Vector3): number
					local rel = V3(p.X - mid.X, 0, p.Z - mid.Z)
					return if math.abs(rel:Dot(dir)) > len / 2 + 2 then 1e9 else math.abs(rel:Dot(right))
				end
				local centre, d
				if u:IsA("BasePart") then
					centre = u.Position
					local e = u.CFrame.LookVector * (u.Size.Z / 2)
					d = math.min(off(centre), off(centre + e), off(centre - e))
				else
					centre = (u :: Model):GetPivot().Position
					d = off(centre)
				end
				-- (the old roads' jersey barriers are plain "Part"s in the DP Barrier variant)
				local isBarrier = string.find(string.lower(u.Name), "barrier") ~= nil or string.find(string.lower(u.Name), "wall") ~= nil
					or (u:IsA("BasePart") and (u :: BasePart).MaterialVariant == "DP Barrier")
				if d < (if isBarrier then half - 2 else half + 6) then
					pick(u, ch.name)
				end
			end
		end
	end
end

local counts = {}
for inst, why in picked do
	local top = inst
	while top.Parent and top.Parent ~= map do top = top.Parent end
	local key = why .. " | " .. top.Name .. " / " .. inst.Name .. " [" .. inst.ClassName .. "]"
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

if mode == "apply" then
	C.waypoint("Before Loop 1: old north edge opened, road beds cleared")
	local n = 0
	for inst, why in picked do
		inst:SetAttribute("MT2Parent", pathOf(inst.Parent :: Instance))
		inst.Parent = C.removed(if why == "edge" then "OldEdge" else "Beds")
		n += 1
	end
	C.waypoint("Loop 1: old north edge opened, road beds cleared")
	table.insert(out, 1, "APPLIED: " .. n .. " moved to ServerStorage.MT2Removed")
else
	table.insert(out, 1, "DRY RUN (nothing moved)")
end
return table.concat(out, "\n")
