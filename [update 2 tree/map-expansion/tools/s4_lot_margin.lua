-- s4_lot_margin.lua (coordinator, 2026-11-25): the Double Helix lots were plain paved squares ("Lot", top y 0.8). The
-- Halo bank / shop builders move a lot's paving away (ServerStorage.MXRemoved.HaloRobbery.<id>) and the building is
-- smaller than its lot, so a strip of bare ground 1 stud under the sidewalk was left round it. This lays that strip
-- again: up to four parts in the lot paving's own look, filling the lot's rectangle outside the building's ground
-- footprint (its parts that span the paving's top). They go in <place folder>.LotMargin (attribute HaloLotMargin), so
-- the builder's "undo" (which removes the folder and puts the lot back) takes them along.
-- RUN AGAIN AFTER ANY "apply" OF THAT PLACE. _G.S4_MARGIN = { id = "halo", folder = { "Banks", "halo" }, mode = "apply" | "undo" | "dry" }
local CH = game:GetService("ChangeHistoryService")
local SS = game:GetService("ServerStorage")
local arg = _G.S4_MARGIN
_G.S4_MARGIN = nil
assert(type(arg) == "table" and arg.id and arg.folder, "s4_lot_margin: set _G.S4_MARGIN")
local mode = arg.mode or "dry"
local place = workspace.Map
for _, k in arg.folder do
	place = place:FindFirstChild(k)
	assert(place, "s4_lot_margin: the place's folder is not in the map")
end
local old = place:FindFirstChild("LotMargin")
if mode == "undo" then
	if old then
		CH:SetWaypoint("before lot margin undo " .. arg.id)
		old:Destroy()
		CH:SetWaypoint("lot margin undo " .. arg.id .. " (coordinator)")
		return "lot margin " .. arg.id .. ": removed"
	end
	return "lot margin " .. arg.id .. ": none there"
end
local kept = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild("HaloRobbery") and SS.MXRemoved.HaloRobbery:FindFirstChild(arg.id)
local lot = kept and kept:FindFirstChild("Lot", true)
if not lot or not lot:IsA("BasePart") then
	return "lot margin " .. arg.id .. ": no Lot paving was moved for this place: nothing to do"
end
local top = lot.Position.Y + lot.Size.Y / 2
local x0, x1 = lot.Position.X - lot.Size.X / 2, lot.Position.X + lot.Size.X / 2
local z0, z1 = lot.Position.Z - lot.Size.Z / 2, lot.Position.Z + lot.Size.Z / 2
-- the building's footprint at the paving's top
local fx0, fx1, fz0, fz1 = math.huge, -math.huge, math.huge, -math.huge
local n = 0
for _, d in place:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 1 and not d:FindFirstAncestor("LotMargin") then
		local c, s = d.CFrame, d.Size / 2
		local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = c * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
					lo = lo:Min(w)
					hi = hi:Max(w)
				end
			end
		end
		if lo.Y <= top + 0.05 and hi.Y >= top - 0.05 then
			n += 1
			fx0, fx1, fz0, fz1 = math.min(fx0, lo.X), math.max(fx1, hi.X), math.min(fz0, lo.Z), math.max(fz1, hi.Z)
		end
	end
end
if n == 0 then
	return "lot margin " .. arg.id .. ": no part of the building spans y " .. top
end
fx0, fx1, fz0, fz1 = math.max(fx0, x0), math.min(fx1, x1), math.max(fz0, z0), math.min(fz1, z1)
local DEEP = 3.8 -- (the lot's own 1.8 + 2: one lot's corner dips 2.3 under the rest)
local rects = {
	{ "West", x0, fx0, z0, z1 },
	{ "East", fx1, x1, z0, z1 },
	{ "North", fx0, fx1, z0, fz0 },
	{ "South", fx0, fx1, fz1, z1 },
}
local out = { string.format("lot margin %s (%s): lot x %.2f..%.2f z %.2f..%.2f top %.2f; building at that level x %.2f..%.2f z %.2f..%.2f (%d parts)", arg.id, mode, x0, x1, z0, z1, top, fx0, fx1, fz0, fz1, n) }
local specs = {}
for _, r in rects do
	local w, dz = r[3] - r[2], r[5] - r[4]
	if w > 0.05 and dz > 0.05 then
		table.insert(specs, r)
		table.insert(out, string.format("  %s: %.2f x %.2f", r[1], w, dz))
	end
end
if mode ~= "apply" then
	return table.concat(out, "\n")
end
CH:SetWaypoint("before lot margin " .. arg.id)
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "LotMargin"
folder:SetAttribute("HaloLotMargin", true)
for _, r in specs do
	local p = Instance.new("Part")
	p.Name = "LotMargin" .. r[1]
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Material, p.Color = lot.Material, lot.Color
	p.CanTouch, p.CastShadow = false, false
	p.Size = Vector3.new(r[3] - r[2], DEEP, r[5] - r[4])
	p.CFrame = CFrame.new((r[2] + r[3]) / 2, top - DEEP / 2, (r[4] + r[5]) / 2)
	p:SetAttribute("HaloLotMargin", true)
	p.Parent = folder
end
folder.Parent = place
CH:SetWaypoint("lot margin " .. arg.id .. " (coordinator)")
table.insert(out, "  laid " .. #specs .. " parts in " .. folder:GetFullName())
return table.concat(out, "\n")
