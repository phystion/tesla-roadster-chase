-- build/map/homelotedge.lua (main place, 2026-11-07, the loop-boosts agent): no grass through the Home lot's asphalt.
-- The user: "the ground just flashes its texture". The terrain's berm east of the lot (up to 1.02 at x -16, its curb at
-- x -20 .. -18 half buried in it) rose through the asphalt's plane (top 0.36, home.lua's LotSurface x -142 .. -20) at
-- x -21.1: a 1-stud strip along the whole east edge (z 445 .. 595) where the grass stood up to 0.58 over the asphalt
-- and, where the two crossed, z-fought with it. The voxel column whose cells span x -24 .. -20 (y -4 .. 0) held 0.55
-- where every column under the lot holds 0.13; this pass caps that edge column at the lot's own CAP, which drops the
-- slope east of the lot's edge (under the curb); the berm's columns (x -20 and on) aren't touched.
-- Run after terrain.lua / home.lua / roadterrain.lua (anything that writes terrain there):
--   ... roadterrain -> homelotedge -> loopboosts -> ridewalls -> bounds -> verify.
-- Modes (the chunk's argument): "dry" (default: what it would change), "apply", "undo", "check" (measure only).
-- Undo: before the write, Terrain:CopyRegion of exactly the cells written -> ServerStorage.HomeLotEdgeUndo2026_11_07
-- (a TerrainRegion; attribute Corner = its min cell, in cells, as a Vector3); "undo" pastes it back and deletes it.
-- apply / undo sit between ChangeHistoryService waypoints. Edit mode, main place only.

local MODE, CAP_OVERRIDE = ...
MODE = MODE or "dry"
local CHS = game:GetService("ChangeHistoryService")
local ServerStorage = game:GetService("ServerStorage")
local T = workspace.Terrain

assert(game.PlaceId == 122379697375766, "main place only")
assert(not game:GetService("RunService"):IsRunning(), "edit mode only")

local STORE = "HomeLotEdgeUndo2026_11_07"
local CAP = tonumber(CAP_OVERRIDE) or 0.13 -- (the occupancy of every voxel just under the lot, y -4 .. 0, away from its east edge)
-- the cells: the column x -24 .. -20, the layer y -4 .. 0, z over the lot (its 4-stud cells 444 .. 596)
local REGION = Region3.new(Vector3.new(-24, -4, 444), Vector3.new(-20, 0, 596))

local function lot(): BasePart
	local p = workspace.Map.Home.HomeLot.LotSurface :: BasePart
	return p
end

-- the asphalt against the terrain: rays every 0.5 x 2 studs; terrain over it, or within 0.15 under it
local function measure(): (number, number, number, number)
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { T }
	tp.IgnoreWater = true
	local p = lot()
	local cf, h = p.CFrame, p.Size / 2
	local top = cf.Position + cf.UpVector * h.Y
	local above, near, n, worst = 0, 0, 0, -math.huge
	for a = -h.X + 0.25, h.X - 0.25, 0.5 do
		for b = -h.Z + 1, h.Z - 1, 2 do
			local at = top + cf.RightVector * a + cf.LookVector * b
			local r = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), tp)
			n += 1
			if r then
				local gap = r.Position.Y - at.Y
				worst = math.max(worst, gap)
				if gap > 0.05 then
					above += 1
				elseif gap > -0.15 then
					near += 1
				end
			end
		end
	end
	return above, near, n, worst
end

-- the open ground east of the curb (x -18 .. -6), every 2 studs across, every 4 along the lot
local function eastProfile(): { number }
	local tp = RaycastParams.new()
	tp.FilterType = Enum.RaycastFilterType.Include
	tp.FilterDescendantsInstances = { T }
	local out = {}
	for z = 446, 594, 4 do
		for x = -18, -6, 2 do
			local r = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), tp)
			table.insert(out, if r then r.Position.Y else -99)
		end
	end
	return out
end

local function plan()
	local region = REGION:ExpandToGrid(4)
	local mats, occ = T:ReadVoxels(region, 4)
	local changes, cells = 0, 0
	local s = mats.Size
	for x = 1, s.X do
		for y = 1, s.Y do
			for z = 1, s.Z do
				cells += 1
				if mats[x][y][z] ~= Enum.Material.Air and occ[x][y][z] > CAP + 1e-3 then
					changes += 1
					occ[x][y][z] = CAP
				end
			end
		end
	end
	return region, mats, occ, changes, cells
end

local above0, near0, n0, worst0 = measure()
local before = string.format("asphalt vs terrain: over it at %d, within 0.15 under at %d of %d points, highest %.2f from its top", above0, near0, n0, worst0)

if MODE == "check" then
	return "homelotedge check: " .. before
end

if MODE == "undo" then
	local st = ServerStorage:FindFirstChild(STORE)
	if not st then
		return "homelotedge undo: nothing stored"
	end
	CHS:SetWaypoint("Before Home lot edge terrain (undo)")
	local c = st:GetAttribute("Corner") :: Vector3
	T:PasteRegion(st :: TerrainRegion, Vector3int16.new(c.X, c.Y, c.Z), true)
	st:Destroy()
	CHS:SetWaypoint("Home lot edge terrain (undo)")
	local a, nr, n, w = measure()
	return string.format("homelotedge undo: pasted back; now over it at %d, within 0.15 at %d of %d, highest %.2f", a, nr, n, w)
end

local region, mats, occ, changes, cells = plan()
if MODE == "dry" then
	return string.format("homelotedge dry: %d of %d cells (x -24 .. -20, y -4 .. 0, z 444 .. 596) over %.2f would drop to it; %s", changes, cells, CAP, before)
end

assert(MODE == "apply", "mode " .. tostring(MODE))
if changes == 0 then
	return "homelotedge apply: nothing to change; " .. before
end
assert(not ServerStorage:FindFirstChild(STORE), "an undo store is already there: undo it first")
local east0 = eastProfile()
CHS:SetWaypoint("Before Home lot edge terrain")
local corner = Vector3int16.new(math.floor(region.CFrame.Position.X - region.Size.X / 2) // 4, math.floor(region.CFrame.Position.Y - region.Size.Y / 2) // 4, math.floor(region.CFrame.Position.Z - region.Size.Z / 2) // 4)
local copy = T:CopyRegion(Region3int16.new(corner, Vector3int16.new(corner.X + mats.Size.X - 1, corner.Y + mats.Size.Y - 1, corner.Z + mats.Size.Z - 1)))
copy.Name = STORE
copy:SetAttribute("Corner", Vector3.new(corner.X, corner.Y, corner.Z)) -- (attributes take no Vector3int16)
copy.Parent = ServerStorage
T:WriteVoxels(region, 4, mats, occ)
CHS:SetWaypoint("Home lot edge terrain")
task.wait(0.2) -- (the terrain's collision catches up a frame or two after a write)
local a, nr, n, w = measure()
local east1 = eastProfile()
local moved = 0
for i, y in east0 do
	moved = math.max(moved, math.abs(y - east1[i]))
end
return string.format("homelotedge apply: %d cells capped at %.2f; before: %s; after: over it at %d, within 0.15 at %d of %d, highest %.2f; the open ground east of the curb moved at most %.3f (%d points)", changes, CAP, before, a, nr, n, w, moved, #east0)
