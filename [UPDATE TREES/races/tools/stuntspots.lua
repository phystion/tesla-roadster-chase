--!strict
-- STUNT SPOTS map pass (races local copy, main session, 2026-11-06). Three map spots that block city stunts, found by the
-- city race agent (notes\city.md "Map facts found"), fixed as the user approved ("Remove building A", "Move both pier
-- sets", "Move the yard pole"; the beach barrier openings were NOT approved: nothing here touches the coast):
--   1. BuildingA: Downtown building "A" (one of 8 models named A) stands on the warehouse up-ramp's run-up
--      (CityStunts.IndustrialStunts RunUp / RoofRamp, x -370..-330) -> moved into ServerStorage.StuntSpotsRemoved
--      (its RideWall tag taken off while it's there, so no server code finds it).
--   2. ViaductBents: two Western Viaduct bents (2 columns 6 x 28 x 6 + a 56-stud cap beam, Map.Roads.Coast.Coast)
--      stand on the ViaductRun causeway diagonals -> the z 852 bent moves to z 814, the z 1252 bent to z 1290, and their
--      columns reach down into the ground there.
--   3. YardPole: the power pole 9 studs inside the industrial yard's west gate (z -655.5..-624.5, gate lights at x -503)
--      -> moved 10 studs north (z -650 -> -660), behind the barrier's end; its wires (Beams to the poles at z -560 and
--      -740) follow its attachments; its Breakable "Base" attribute moves with it.
-- LOCAL COPY ONLY (user, 2026-11-06: "we are working in local game now then will port to live game"): it refuses any
-- place but races.rbxl. Porting it to the main game is a later step the user decides (see ..\PORT.md).
-- Run in edit mode through execute_luau (the project served on 127.0.0.1:58761):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/stuntspots.lua", true))()("dry")
-- modes: "dry" (default: what would change + checks), "apply", "undo", "check" (the route checks only).
-- Every changed instance carries attribute StuntSpots = its spot name, plus what undo needs (StuntSpotsWas = CFrame
-- before, StuntSpotsSize = size before, StuntSpotsParent / StuntSpotsTags for the building). apply / undo each sit
-- between two ChangeHistoryService waypoints.

local CHS = game:GetService("ChangeHistoryService")
local CS = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local V3 = Vector3.new
local REMOVED = "StuntSpotsRemoved"

local BUILDING_AT = V3(-360.7, 0, -414.4) -- building A's box centre (x, z)
local BENTS = { { z = 852, dz = -38 }, { z = 1252, dz = 38 } } -- north bent goes north, south bent south
local POLE_AT = V3(-494, 0, -650)
local POLE_MOVE = V3(0, 0, -10)
local SINK = 0.8 -- moved columns reach this far below the lowest ground under them

local out: { string } = {}
local function say(s: string)
	table.insert(out, s)
end

local function map(): Instance
	return workspace:FindFirstChild("Map") :: Instance
end

local function removedFolder(create: boolean): Instance?
	local f = ServerStorage:FindFirstChild(REMOVED)
	if not f and create then
		f = Instance.new("Folder")
		f.Name = REMOVED
		f:SetAttribute("Note", "Map pieces taken out by [UPDATE TREES/races/tools/stuntspots.lua (undo puts them back)")
		f.Parent = ServerStorage
	end
	return f
end

local function flatDist(a: Vector3, b: Vector3): number
	return V3(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

---------------------------------------------------------------------------------------------------------------------
-- finding the pieces (live or already moved)
---------------------------------------------------------------------------------------------------------------------
local function findBuilding(): (Model?, boolean)
	local rf = removedFolder(false)
	if rf then
		for _, c in rf:GetChildren() do
			if c:GetAttribute("StuntSpots") == "BuildingA" then
				return c :: Model, true
			end
		end
	end
	local b = map():FindFirstChild("Downtown") and map().Downtown:FindFirstChild("Buildings")
	if b then
		for _, c in b:GetChildren() do
			if c:IsA("Model") and c.Name == "A" then
				local cf = c:GetBoundingBox()
				if flatDist(cf.Position, BUILDING_AT) < 3 then
					return c, false
				end
			end
		end
	end
	return nil, false
end

local function isColumn(p: BasePart): boolean
	return math.abs(p.Size.X - 6) < 0.05 and math.abs(p.Size.Z - 6) < 0.05 and p.Size.Y > 20
end
local function isCap(p: BasePart): boolean
	return math.abs(p.Size.X - 7) < 0.05 and math.abs(p.Size.Y - 3) < 0.05 and math.abs(p.Size.Z - 56) < 0.05
end

-- the 3 parts of one bent: { part, moved }
local function findBent(z0: number, dz: number): { BasePart }
	local cc = map().Roads.Coast.Coast
	local list = {}
	for _, p in cc:GetChildren() do
		if p:IsA("BasePart") and (isColumn(p) or isCap(p)) and p.Position.X > -2031 and p.Position.X < -1969 then
			local was = p:GetAttribute("StuntSpotsWas")
			local z = if typeof(was) == "CFrame" then (was :: CFrame).Z else p.Position.Z
			if math.abs(z - z0) < 1 then
				table.insert(list, p)
			end
		end
	end
	return list
end

local function findPole(): Model?
	for _, m in map().Forest.PowerLines:GetChildren() do
		if m:IsA("Model") and m.Name == "PowerPole" then
			local was = m:GetAttribute("StuntSpotsWas")
			local pos = if typeof(was) == "CFrame" then (was :: CFrame).Position else m:GetPivot().Position
			if flatDist(pos, POLE_AT) < 1 then
				return m
			end
		end
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- ground under a footprint (terrain or map parts, not the viaduct itself)
---------------------------------------------------------------------------------------------------------------------
local function groundUnder(c: Vector3, half: number, ignore: { Instance }): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignore
	local low = math.huge
	for _, o in { V3(0, 0, 0), V3(half, 0, half), V3(-half, 0, half), V3(half, 0, -half), V3(-half, 0, -half) } do
		local h = workspace:Raycast(V3(c.X + o.X, 24, c.Z + o.Z), V3(0, -90, 0), rp)
		if h then
			low = math.min(low, h.Position.Y)
		end
	end
	return if low == math.huge then 0 else low
end

---------------------------------------------------------------------------------------------------------------------
-- checks: is the road clear where cars drive (collidable parts at car height), and how far are the moved pieces
---------------------------------------------------------------------------------------------------------------------
local function blockers(cf: CFrame, size: Vector3, allow: (BasePart) -> boolean): { string }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { map() }
	local seen, rows = {}, {}
	for _, p in workspace:GetPartBoundsInBox(cf, size, op) do
		if p.CanCollide and not allow(p) then
			local key = p:GetFullName()
			if not seen[key] then
				seen[key] = true
				table.insert(rows, string.format("%s (%.0f, %.0f, %.0f)", key, p.Position.X, p.Position.Y, p.Position.Z))
			end
		end
	end
	table.sort(rows)
	return rows
end

local function report(label: string, rows: { string })
	if #rows == 0 then
		say("  " .. label .. ": clear")
	else
		say("  " .. label .. ": " .. #rows .. " blocking: " .. table.concat(rows, "; ", 1, math.min(#rows, 6)))
	end
end

local function underIndustrial(p: Instance): boolean
	local cs = map():FindFirstChild("CityStunts")
	return cs ~= nil and cs:FindFirstChild("IndustrialStunts") ~= nil and p:IsDescendantOf(cs.IndustrialStunts)
end

local function checks()
	say("checks (collidable map parts at car height, the road surfaces themselves allowed):")
	-- 1. the run-up from the z -360 street to the ramp foot (z -418), 40 wide, 1.2..7 above the slab
	report("run-up z -380..-418", blockers(CFrame.new(-350, 4.1, -399), V3(39, 5.8, 38), underIndustrial))
	-- and up the ramp: a box tilted with the ramp, 2..7 above its surface (z -418 -> -514, y 0.37 -> 23.2)
	do
		local a, b = V3(-350, 0.37, -418), V3(-350, 23.2, -514)
		local look = (b - a).Unit
		local up = V3(1, 0, 0):Cross(look).Unit
		if up.Y < 0 then
			up = -up
		end
		local mid = (a + b) / 2 + up * 4.5
		local cf = CFrame.fromMatrix(mid, V3(1, 0, 0), up)
		report("up the RoofRamp", blockers(cf, V3(39, 5, (b - a).Magnitude - 2), underIndustrial))
	end
	-- 2. the two causeway diagonals (30 wide), 1.2..7 above the slab
	for _, d in { { V3(-2075, 0.37, 780), V3(-2000, 0.37, 880), "north" }, { V3(-2000, 0.37, 1225), V3(-2075, 0.37, 1325), "south" } } do
		local a, b = d[1] :: Vector3, d[2] :: Vector3
		local mid = (a + b) / 2 + V3(0, 4.1, 0)
		local cf = CFrame.lookAt(mid, mid + (b - a))
		report("causeway " .. (d[3] :: string) .. " diagonal", blockers(cf, V3(29, 5.8, (b - a).Magnitude - 10), function(p)
			return p.Name == "Causeway" or p.Name == "Kerb" or p.Name == "KerbStripe"
		end))
	end
	-- 3. through the yard's west gate (z -655.5..-624.5): from the service road (x -520) to 20 studs into the yard
	report("yard west gate", blockers(CFrame.new(-497, 4.1, -640), V3(46, 5.8, 29), function(p)
		return p.Name == "Yard"
	end))
	-- clearances of the moved pieces
	for _, bent in BENTS do
		for _, p in findBent(bent.z, bent.dz) do
			if isColumn(p) and p.Position.X < -2000 then
				-- distance from the column's corners to the diagonal's centre line, less the half width (15)
				local a, b
				if bent.z < 1000 then
					a, b = V3(-2075, 0, 780), V3(-2000, 0, 880)
				else
					a, b = V3(-2000, 0, 1225), V3(-2075, 0, 1325)
				end
				local dir = (b - a).Unit
				local nrm = V3(-dir.Z, 0, dir.X)
				local best = math.huge
				for _, o in { V3(3, 0, 3), V3(-3, 0, 3), V3(3, 0, -3), V3(-3, 0, -3) } do
					local q = V3(p.Position.X, 0, p.Position.Z) + o - a
					local along = q:Dot(dir)
					if along > -15 and along < (b - a).Magnitude + 15 then
						best = math.min(best, math.abs(q:Dot(nrm)) - 15)
					end
				end
				say(string.format("  bent column (%.0f, %.0f): %.1f studs from the causeway's edge (bottom %.2f, ground %.2f)", p.Position.X, p.Position.Z, best, p.Position.Y - p.Size.Y / 2, groundUnder(p.Position, 2.9, { map().Roads.Coast.Coast })))
			end
		end
	end
	local pole = findPole()
	if pole then
		local pos = pole:GetPivot().Position
		say(string.format("  yard pole at z %.1f: %.1f studs north of the gate's north end (z -655.5); base attr %s", pos.Z, -655.5 - pos.Z, tostring(pole:GetAttribute("Base"))))
		for _, d in map().Forest.PowerLines:GetDescendants() do
			if d:IsA("Beam") and d.Attachment0 and d.Attachment1 then
				local p0, p1 = d.Attachment0.WorldPosition, d.Attachment1.WorldPosition
				if flatDist(p0, pos) < 3 or flatDist(p1, pos) < 3 then
					say(string.format("    wire %.0f -> %.0f (z)", p0.Z, p1.Z))
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- apply / undo
---------------------------------------------------------------------------------------------------------------------
local function apply(dry: boolean)
	local bld, bMoved = findBuilding()
	if not bld then
		say("BuildingA: NOT FOUND (nothing changed)")
	elseif bMoved then
		say("BuildingA: already in ServerStorage." .. REMOVED)
	else
		local cf, s = bld:GetBoundingBox()
		say(string.format("BuildingA: %s, box (%.1f, %.1f) size (%.1f, %.1f, %.1f), %d parts -> ServerStorage.%s", bld:GetFullName(), cf.X, cf.Z, s.X, s.Y, s.Z, #bld:GetDescendants(), REMOVED))
		if not dry then
			local tags = CS:GetTags(bld)
			bld:SetAttribute("StuntSpots", "BuildingA")
			bld:SetAttribute("StuntSpotsParent", (bld.Parent :: Instance):GetFullName())
			bld:SetAttribute("StuntSpotsTags", table.concat(tags, ","))
			for _, t in tags do
				CS:RemoveTag(bld, t)
			end
			bld.Parent = removedFolder(true)
		end
	end
	for _, bent in BENTS do
		local parts = findBent(bent.z, bent.dz)
		if #parts ~= 3 then
			say(string.format("ViaductBents z %d: found %d parts, expected 3 (nothing changed)", bent.z, #parts))
			continue
		end
		for _, p in parts do
			if p:GetAttribute("StuntSpotsWas") ~= nil then
				say(string.format("ViaductBents z %d: %s already moved", bent.z, p.Name))
				continue
			end
			local target = p.CFrame + V3(0, 0, bent.dz)
			local size = p.Size
			if isColumn(p) then
				local top = p.Position.Y + p.Size.Y / 2
				local g = groundUnder(target.Position, 2.9, { map().Roads.Coast.Coast })
				local bottom = math.min(p.Position.Y - p.Size.Y / 2, g - SINK)
				size = V3(p.Size.X, top - bottom, p.Size.Z)
				target = CFrame.new(target.X, (top + bottom) / 2, target.Z) * (p.CFrame - p.CFrame.Position)
			end
			say(string.format("ViaductBents z %d: %s (%.0f, %.1f, %.0f) size (%.1f, %.1f, %.1f) -> (%.0f, %.1f, %.0f) size (%.1f, %.2f, %.1f)", bent.z, if isColumn(p) then "column" else "cap", p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z, target.X, target.Y, target.Z, size.X, size.Y, size.Z))
			if not dry then
				p:SetAttribute("StuntSpots", "ViaductBents")
				p:SetAttribute("StuntSpotsWas", p.CFrame)
				p:SetAttribute("StuntSpotsSize", p.Size)
				p.Size = size
				p.CFrame = target
			end
		end
	end
	local pole = findPole()
	if not pole then
		say("YardPole: NOT FOUND (nothing changed)")
	elseif pole:GetAttribute("StuntSpotsWas") ~= nil then
		say("YardPole: already moved")
	else
		local piv = pole:GetPivot()
		say(string.format("YardPole: %s at (%.1f, %.1f) -> z %.1f", pole:GetFullName(), piv.X, piv.Z, piv.Z + POLE_MOVE.Z))
		if not dry then
			pole:SetAttribute("StuntSpots", "YardPole")
			pole:SetAttribute("StuntSpotsWas", piv)
			local base = pole:GetAttribute("Base")
			pole:PivotTo(piv + POLE_MOVE) -- moves every part, the wire attachments and (no PrimaryPart) the pivot
			if typeof(base) == "Vector3" then
				pole:SetAttribute("StuntSpotsBase", base)
				pole:SetAttribute("Base", (base :: Vector3) + POLE_MOVE)
			end
		end
	end
end

local function undo()
	local bld, bMoved = findBuilding()
	if bld and bMoved then
		local path = bld:GetAttribute("StuntSpotsParent") :: string
		local parent: Instance? = game
		for _, name in string.split(path, ".") do
			if parent and name ~= "game" then
				parent = if name == "Workspace" and parent == game then workspace else (parent :: Instance):FindFirstChild(name)
			end
		end
		if parent then
			bld.Parent = parent
			for _, t in string.split((bld:GetAttribute("StuntSpotsTags") :: string?) or "", ",") do
				if t ~= "" then
					CS:AddTag(bld, t)
				end
			end
			for _, k in { "StuntSpots", "StuntSpotsParent", "StuntSpotsTags" } do
				bld:SetAttribute(k, nil)
			end
			say("BuildingA: back in " .. parent:GetFullName())
		else
			say("BuildingA: its old parent " .. path .. " is gone (left in ServerStorage)")
		end
	else
		say("BuildingA: not moved")
	end
	for _, bent in BENTS do
		for _, p in findBent(bent.z, bent.dz) do
			local was, size = p:GetAttribute("StuntSpotsWas"), p:GetAttribute("StuntSpotsSize")
			if typeof(was) == "CFrame" and typeof(size) == "Vector3" then
				p.Size = size :: Vector3
				p.CFrame = was :: CFrame
				for _, k in { "StuntSpots", "StuntSpotsWas", "StuntSpotsSize" } do
					p:SetAttribute(k, nil)
				end
				say(string.format("ViaductBents z %d: part back at z %.0f", bent.z, p.Position.Z))
			end
		end
	end
	local pole = findPole()
	local was = pole and pole:GetAttribute("StuntSpotsWas")
	if pole and typeof(was) == "CFrame" then
		pole:PivotTo(was :: CFrame)
		local base = pole:GetAttribute("StuntSpotsBase")
		if typeof(base) == "Vector3" then
			pole:SetAttribute("Base", base)
		end
		for _, k in { "StuntSpots", "StuntSpotsWas", "StuntSpotsBase" } do
			pole:SetAttribute(k, nil)
		end
		say("YardPole: back at z " .. string.format("%.1f", pole:GetPivot().Z))
	else
		say("YardPole: not moved")
	end
	local rf = removedFolder(false)
	if rf and #rf:GetChildren() == 0 then
		rf:Destroy()
	end
end

return function(mode: string?): string
	mode = mode or "dry"
	table.clear(out) -- one report per call
	if game.PlaceId ~= 0 or not string.find(string.lower(game.Name), "races", 1, true) then
		return "REFUSED: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not the races.rbxl local copy"
	end
	if not map() then
		return "REFUSED: no workspace.Map"
	end
	if mode == "apply" then
		CHS:SetWaypoint("Before stunt spots")
		apply(false)
		CHS:SetWaypoint("Stunt spots (building A, viaduct bents, yard pole)")
		checks()
	elseif mode == "undo" then
		CHS:SetWaypoint("Before stunt spots undo")
		undo()
		CHS:SetWaypoint("Stunt spots undone")
		checks()
	elseif mode == "check" then
		checks()
	else
		say("DRY RUN (nothing changed):")
		apply(true)
		checks()
	end
	return table.concat(out, "\n")
end
