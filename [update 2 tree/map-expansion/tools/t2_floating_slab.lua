-- tools/t2_floating_slab.lua (2026-11-28): the floating sheet of snow terrain off Summit City's east shore.
-- The user, from the live game: "in this location the terrain is randomly above". Measured: a slab whose underside is
-- flat at y 56 and whose top is 60 .. 88, x 22,872 .. 24,128, z -5,560 .. 1,572 (6.1 million studs2), hanging over the
-- shore and the sea with 56 studs of air under it; nothing stands on it; no builder's record holds it.
--   _G.T2_MODE = "dry" | "apply" | "undo" | "check"      (run by execute_luau: loadstring(source)())
--   dry    counts the slab's cells, changes nothing
--   apply  keeps every tile's cells first (Terrain:CopyRegion -> ServerStorage.MXRemoved.FloatingSlabEast, attribute
--          Corner = the min cell, as the other builders' records), then sets the slab's box to Air
--   undo   pastes the kept tiles back and deletes the record
--   check  the box holds no solid cell; the ground and the sea under it are as they were (the box starts at y 56)
-- The box is the slab's own: y 56 .. 96 only, so the land (top at most 4 there) and the sea are never touched; before
-- anything is cleared, the layer under the box (y 44 .. 56) must be all Air (else REFUSED: not the slab alone).
local T = workspace.Terrain
local ServerStorage = game:GetService("ServerStorage")
local CHS = game:GetService("ChangeHistoryService")
local Air = Enum.Material.Air

local MODE = _G.T2_MODE or "dry"
local BOX = { x0 = 22848, x1 = 24192, z0 = -5632, z1 = 1600, y0 = 56, y1 = 96 } -- multiples of 4; a margin round the slab
local TILE = 512
local REC = "FloatingSlabEast"

local function removed(): Instance
	local r = ServerStorage:FindFirstChild("MXRemoved")
	if not r then
		r = Instance.new("Folder")
		r.Name = "MXRemoved"
		r.Parent = ServerStorage
	end
	return r
end

local function tiles(): { { number } }
	local out = {}
	for x = BOX.x0, BOX.x1 - 1, TILE do
		for z = BOX.z0, BOX.z1 - 1, TILE do
			table.insert(out, { x, z, math.min(x + TILE, BOX.x1), math.min(z + TILE, BOX.z1) })
		end
	end
	return out
end

-- solid cells of a tile between ya and yb
local function solid(t: { number }, ya: number, yb: number): number
	local m = T:ReadVoxels(Region3.new(Vector3.new(t[1], ya, t[2]), Vector3.new(t[3], yb, t[4])), 4)
	local n = 0
	for i = 1, m.Size.X do
		local mi = m[i]
		for j = 1, m.Size.Y do
			local mj = mi[j]
			for k = 1, m.Size.Z do
				if mj[k] ~= Air then
					n += 1
				end
			end
		end
	end
	return n
end

if MODE == "undo" then
	local rec = removed():FindFirstChild(REC)
	if not rec then
		return "undo: no record " .. REC
	end
	CHS:SetWaypoint("Before floating slab undo (t2)")
	local n = 0
	for _, tr in rec:GetChildren() do
		if tr:IsA("TerrainRegion") then
			local c = tr:GetAttribute("Corner")
			T:PasteRegion(tr, Vector3int16.new(c.X, c.Y, c.Z), true)
			n += 1
		end
	end
	rec:Destroy()
	CHS:SetWaypoint("Floating slab undo (t2)")
	return string.format("undo: %d tiles pasted back, record deleted", n)
end

local inBox, under, above, edge = 0, 0, 0, 0
local live = {}
for _, t in tiles() do
	local n = solid(t, BOX.y0, BOX.y1)
	if n > 0 then
		inBox += n
		table.insert(live, t)
		under += solid(t, BOX.y0 - 12, BOX.y0)
		above += solid(t, BOX.y1, BOX.y1 + 8)
	end
end
-- nothing of it may reach the box's sides (else the box is too small)
for _, s in {
	{ BOX.x0 - 4, BOX.z0 - 4, BOX.x0, BOX.z1 + 4 },
	{ BOX.x1, BOX.z0 - 4, BOX.x1 + 4, BOX.z1 + 4 },
	{ BOX.x0, BOX.z0 - 4, BOX.x1, BOX.z0 },
	{ BOX.x0, BOX.z1, BOX.x1, BOX.z1 + 4 },
} do
	edge += solid(s, BOX.y0 - 12, BOX.y1 + 8)
end
local head = string.format("%s: %d solid cells in the box (%d tiles of %d), under it %d, over it %d, round it %d", MODE, inBox, #live, #tiles(), under, above, edge)

if MODE == "check" then
	return head .. (if inBox == 0 then " | OK: the box is empty" else " | the slab is there")
end
if MODE == "dry" then
	return head
end
if MODE ~= "apply" then
	return "unknown mode " .. tostring(MODE)
end
if inBox == 0 then
	return head .. " | nothing to do"
end
if under > 0 or above > 0 or edge > 0 then
	return "REFUSED: " .. head .. " (the box does not hold the slab alone)"
end
if removed():FindFirstChild(REC) then
	return "REFUSED: a record " .. REC .. " exists already (undo first)"
end

CHS:SetWaypoint("Before floating slab removal (t2)")
local rec = Instance.new("Folder")
rec.Name = REC
rec:SetAttribute("Note", "Terrain cells of the floating slab off Summit City's east shore before tools/t2_floating_slab.lua cleared them (mode \"undo\" pastes them back)")
local kept = 0
for i, t in live do
	local c0 = Vector3int16.new(t[1] // 4, BOX.y0 // 4, t[2] // 4)
	local c1 = Vector3int16.new(t[3] // 4 - 1, BOX.y1 // 4 - 1, t[4] // 4 - 1)
	local copy = T:CopyRegion(Region3int16.new(c0, c1))
	copy.Name = string.format("tile_%03d", i)
	copy:SetAttribute("Corner", Vector3.new(c0.X, c0.Y, c0.Z))
	copy:SetAttribute("Order", i)
	copy.Parent = rec
	kept += 1
end
rec.Parent = removed()
for _, t in live do
	T:FillBlock(CFrame.new((t[1] + t[3]) / 2, (BOX.y0 + BOX.y1) / 2, (t[2] + t[4]) / 2), Vector3.new(t[3] - t[1], BOX.y1 - BOX.y0, t[4] - t[2]), Air)
end
local left = 0
for _, t in live do
	left += solid(t, BOX.y0 - 12, BOX.y1 + 8)
end
CHS:SetWaypoint("Floating slab removed (t2)")
return string.format("%s | kept %d tiles in ServerStorage.MXRemoved.%s, cleared; solid cells left in the box: %d", head, kept, REC, left)
