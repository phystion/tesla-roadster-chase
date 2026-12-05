-- build/map/roofgaps.lua: a flat roof reaches its walls (2026-11-03, user: "fix the building roofs that have a gap. i found
-- at least 1 i dont know if there are more"). A kit building's roof is one slab (Bldg_Parts/Part) inside a rim of cap pieces,
-- and on some the kit's slab stops short of the rim: you look down into the hollow building, and a car drops to the street.
-- Run after every builder, before overlaps.lua and ridewalls.lua (order: ... finish -> breakables -> roofgaps -> overlaps ->
-- ridewalls -> bounds -> verify). Re-running is safe: what is fixed is no longer found. No new parts: the slab grows.
--
--   _G.RoofGapMode = "dry" (default: changes nothing, says what it would do) | "apply" | "undo"
--
-- A side of a slab counts when, along the side's middle: the spot just past its edge is inside nothing, nothing is under it
-- for Depth studs, and a look outward meets a wall within Reach. The slab must be what you see from above (a kit's floors
-- inside the building are slabs too). Not a gap: a lower roof between two wings (building I, the tall Beachfront: clean walls,
-- their own floor), the parking garage's ramp. Attribute RoofWas on a changed slab: its size and position before.

local CollectionService = game:GetService("CollectionService")
local Workspace = workspace

local MODE = _G.RoofGapMode or "dry"
local Depth = 6 -- a strip with a floor this close under it is a step, not a gap
local Reach = 8 -- a wall further off than this isn't this roof's rim
local MinGap = 0.05
local Into = 0.35 -- the slab goes this far under the rim: no line of light left
local WAS = "RoofWas"

local map = Workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

if MODE == "undo" then
	local n = 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local was = d:GetAttribute(WAS)
			if type(was) == "string" then
				local v = string.split(was, ",")
				d.Size = Vector3.new(tonumber(v[1]), tonumber(v[2]), tonumber(v[3]))
				d.Position = Vector3.new(tonumber(v[4]), tonumber(v[5]), tonumber(v[6]))
				d:SetAttribute(WAS, nil)
				n += 1
			end
		end
	end
	return string.format("roofgaps: undone on %d slabs", n)
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = false
params.IgnoreWater = true

-- is this spot inside a part of the building (other than the slab)? Boxes: a mesh's box counts, so a corner cap's corner is
-- left out, which the look along the side's middle doesn't need
local function insidePart(parts: { BasePart }, p: Vector3, slab: BasePart): boolean
	for _, o in parts do
		if o ~= slab and o.Transparency < 0.9 then
			local q = o.CFrame:PointToObjectSpace(p)
			local h = o.Size / 2
			if math.abs(q.X) <= h.X and math.abs(q.Y) <= h.Y and math.abs(q.Z) <= h.Z then
				return true
			end
		end
	end
	return false
end

local rows = {}
local changed = {}
local slabsLooked = 0
local clock = os.clock()
for _, m in CollectionService:GetTagged("RideWall") do
	if m:IsA("Model") and m:IsDescendantOf(map) then
		local parts = {}
		local top = -math.huge
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				top = math.max(top, d.Position.Y + d.Size.Magnitude / 2)
			end
		end
		params.FilterDescendantsInstances = { m }
		for _, p in parts do
			if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Name == "Part" and p.Parent.Name == "Bldg_Parts" and p.Transparency < 0.9 then
				local c = p.CFrame
				local axes = { c.RightVector, c.UpVector, c.LookVector }
				local sizes = { p.Size.X, p.Size.Y, p.Size.Z }
				local upK, best = 1, 0
				for k, a in axes do
					if math.abs(a.Y) > best then
						upK, best = k, math.abs(a.Y)
					end
				end
				local across = {}
				for k = 1, 3 do
					if k ~= upK then
						table.insert(across, k)
					end
				end
				local k1, k2 = across[1], across[2]
				local topY = p.Position.Y + sizes[upK] / 2
				if best > 0.999 and sizes[upK] <= 8 and sizes[k1] >= 6 and sizes[k2] >= 6 then
					-- what you see from above?
					local seen = 0
					-- (not near the slab's corners: a corner cap's collision is a box over them)
					for _, o in { { 0, 0 }, { 0.2, 0.2 }, { 0.2, -0.2 }, { -0.2, 0.2 }, { -0.2, -0.2 } } do
						local w = p.Position + axes[k1] * sizes[k1] * o[1] + axes[k2] * sizes[k2] * o[2]
						local r = Workspace:Raycast(Vector3.new(w.X, top + 5, w.Z), Vector3.new(0, -(top + 5 - topY + 1), 0), params)
						if r and r.Instance == p then
							seen += 1
						end
					end
					if seen >= 3 then
						slabsLooked += 1
						for _, side in { { k1, k2, 1 }, { k1, k2, -1 }, { k2, k1, 1 }, { k2, k1, -1 } } do
							local k, other, sign = side[1], side[2], side[3]
							local dir = axes[k] * sign
							local widths = {}
							for _, t in { -0.3, -0.15, 0, 0.15, 0.3 } do
								local start = p.Position + dir * (sizes[k] / 2 + 0.02) + axes[other] * (sizes[other] * t)
								start = Vector3.new(start.X, topY - 0.05, start.Z)
								if not insidePart(parts, start, p) and not Workspace:Raycast(start, Vector3.new(0, -Depth, 0), params) then
									local r = Workspace:Raycast(start, dir * Reach, params)
									if r and r.Distance >= MinGap then
										table.insert(widths, r.Distance + 0.02)
									end
								end
							end
							if #widths >= 3 then
								table.sort(widths)
								local width = widths[math.ceil(#widths / 2)]
								local path = {}
								local cur: Instance? = m
								while cur and cur ~= map do
									table.insert(path, 1, cur.Name)
									cur = cur.Parent
								end
								local grow = width + Into
								table.insert(rows, { name = table.concat(path, "/"), width = width, topY = topY, at = p.Position + dir * (sizes[k] / 2 + width / 2), primary = m.PrimaryPart == p })
								table.insert(changed, { part = p, k = k, sign = sign, grow = grow })
							end
						end
					end
				end
			end
		end
		if os.clock() - clock > 0.03 then
			task.wait()
			clock = os.clock()
		end
	end
end

if MODE == "apply" then
	for _, ch in changed do
		local p = ch.part
		if p:GetAttribute(WAS) == nil then
			local z, q = p.Size, p.Position
			p:SetAttribute(WAS, string.format("%.5f,%.5f,%.5f,%.5f,%.5f,%.5f", z.X, z.Y, z.Z, q.X, q.Y, q.Z))
		end
		local v = Vector3.new(if ch.k == 1 then 1 else 0, if ch.k == 2 then 1 else 0, if ch.k == 3 then 1 else 0)
		local world = (if ch.k == 1 then p.CFrame.RightVector elseif ch.k == 2 then p.CFrame.UpVector else p.CFrame.LookVector) * ch.sign
		p.Size += v * ch.grow
		p.CFrame += world * (ch.grow / 2)
	end
end

table.sort(rows, function(a, b)
	return a.name < b.name
end)
local lines = {}
for _, r in rows do
	table.insert(lines, string.format("%s gap %.2f at (%.1f, %.1f, %.1f)%s", r.name, r.width, r.at.X, r.topY, r.at.Z, if r.primary then " THE MODEL'S PRIMARY PART" else ""))
end
return string.format("roofgaps (%s): %d roof slabs looked at, %d sides with a gap\n%s", MODE, slabsLooked, #rows, table.concat(lines, "\n"))
