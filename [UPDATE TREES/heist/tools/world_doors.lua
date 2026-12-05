-- world_doors.lua (heist copy, WORLD agent; edit mode, READ-ONLY): the doors of the buildings people stand in, from both
-- sides. Every part counts (CanQuery off too: a manual walk over workspace with an exact box test, spatial queries skip
-- no-query parts), invisible ones only when they collide or are a GarageZone pad (a car on it opens the garage).
-- Per door (door frame: d = studs out of the face along its normal, x = across, y = over the floor outside):
--   doorway       inside the opening (the wall's thickness)
--   outside       d 0 .. 6, the door's width + 2 each side, floor + 0.25 .. the door's top: anything a player walks into
--   inside        the same, 6 studs in from the inner face
--   over the door the lowest part over the opening out to 4 studs (a canopy): must not hang under the door's top
--   steps         the floor just outside, in the doorway and just inside
--   walk          PathfindingService (agent 2 x 5, no jumping) from 12 out to 6 in
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/world_doors.lua", true))()()
local DOORS = {
	-- name, the building's model (its own parts are listed apart: never ours to move), the face's floor point on the
	-- door's centre line, the outward normal, width, height, wall thickness
	{ name = "PierCafe (THEO)", building = "Map.Coast.Pier.PierCafe", face = Vector3.new(612.312, 6.0, 2737.242),
		n = Vector3.new(-0.9999, 0, 0.0142), w = 6, h = 7, t = 1 },
	{ name = "FishMarket (MARV's old room)", building = "Map.Coast.Harbour.FishMarket", face = Vector3.new(2900, 0.35, 2216.4211),
		n = Vector3.new(0, 0, 1), w = 6, h = 8, t = 1 },
	{ name = "CornerShop (SAL)", building = "Map.Suburbs.CornerShop", face = Vector3.new(-206, 0, 1523),
		n = Vector3.new(0, 0, 1), w = 6, h = 7, t = 1 },
	{ name = "Showroom (MARGO's old room)", building = "Map.Venue.Showroom", face = Vector3.new(-40, 0, -722),
		n = Vector3.new(0, 0, 1), w = 8, h = 7, t = 1 },
	-- the drive-in bay: 34 wide, up to the header's underside (y 15.0 = 14.58 over the apron)
	{ name = "TuningShop bay (the garage; ROSA stands outside since v4)", building = "Map.Upgrade", face = Vector3.new(-232, 0.42, 535),
		n = Vector3.new(1, 0, 0), w = 34, h = 14.58, t = 2 },
	-- the garage's ground-floor entrance off the driveway (x 196 .. 262), up to Level 1's underside
	{ name = "ParkingGarage entrance (KENJI is on its open top deck)", building = "Map.Downtown.ParkingGarage", face = Vector3.new(229, 0.4, -150),
		n = Vector3.new(0, 0, 1), w = 66, h = 12.8, t = 1 },
}

return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local CS = game:GetService("CollectionService")
	local PFS = game:GetService("PathfindingService")
	local Y = Vector3.yAxis
	local all = {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and not p:IsA("Terrain") then
			if p.Transparency < 0.95 or p.CanCollide or CS:HasTag(p, "GarageZone") then
				table.insert(all, p)
			end
		end
	end
	local function obbOverlap(cfA: CFrame, hA: Vector3, cfB: CFrame, hB: Vector3): boolean
		local A = { cfA.RightVector, cfA.UpVector, cfA.LookVector }
		local B = { cfB.RightVector, cfB.UpVector, cfB.LookVector }
		local T = cfB.Position - cfA.Position
		local axes = { A[1], A[2], A[3], B[1], B[2], B[3] }
		for _, a in A do
			for _, b in B do
				local c = a:Cross(b)
				if c.Magnitude > 1e-4 then
					table.insert(axes, c.Unit)
				end
			end
		end
		local ha, hb = { hA.X, hA.Y, hA.Z }, { hB.X, hB.Y, hB.Z }
		for _, L in axes do
			local ra = ha[1] * math.abs(A[1]:Dot(L)) + ha[2] * math.abs(A[2]:Dot(L)) + ha[3] * math.abs(A[3]:Dot(L))
			local rb = hb[1] * math.abs(B[1]:Dot(L)) + hb[2] * math.abs(B[2]:Dot(L)) + hb[3] * math.abs(B[3]:Dot(L))
			if math.abs(T:Dot(L)) > ra + rb - 0.02 then
				return false
			end
		end
		return true
	end
	local function scan(cf: CFrame, size: Vector3): { BasePart }
		local h = size / 2
		local r = h.Magnitude
		local hits = {}
		for _, p in all do
			if (p.Position - cf.Position).Magnitude <= r + p.Size.Magnitude / 2 and obbOverlap(cf, h, p.CFrame, p.Size / 2) then
				table.insert(hits, p)
			end
		end
		return hits
	end
	local rayP = RaycastParams.new()
	rayP.RespectCanCollide = true
	local function floorAt(p: Vector3, from: number): string
		local r = workspace:Raycast(Vector3.new(p.X, from, p.Z), Vector3.new(0, -12, 0), rayP)
		return if r then string.format("%.2f", r.Position.Y) else "none"
	end
	local function short(p: Instance): string
		return (string.gsub(p:GetFullName(), "^Workspace%.Map%.", ""))
	end
	local function resolve(path: string): Instance?
		local cur: Instance? = workspace
		for name in string.gmatch(path, "[^%.]+") do
			cur = cur and cur:FindFirstChild(name)
		end
		return cur
	end
	-- "ours" (the WORLD build: WorldId on it or a parent), "building" (the door's own building), "other"
	local function kindOf(p: Instance, building: Instance?): string
		local cur: Instance? = p
		while cur and cur ~= workspace do
			if cur:GetAttribute("WorldId") and not cur:GetAttribute("WorldGroup") then
				return "ours"
			end
			cur = cur.Parent
		end
		if building and p:IsDescendantOf(building) then
			return "building"
		end
		return "other"
	end

	local out = {}
	local problems = 0
	for _, d in DOORS do
		local n = d.n.Unit
		local right = Y:Cross(n)
		local rot = CFrame.lookAt(Vector3.zero, n).Rotation
		local function region(dc: number, depth: number, width: number, y0: number, y1: number): CFrame
			return CFrame.new(d.face + n * dc + Y * ((y0 + y1) / 2)) * rot
		end
		table.insert(out, "== " .. d.name)
		local building = resolve(d.building)
		local found = 0
		local function report(label: string, dc: number, depth: number, width: number, y0: number, y1: number, skipOwnWalls: boolean)
			local hits = scan(region(dc, depth, width, y0, y1), Vector3.new(width, y1 - y0, depth))
			local rows = {}
			for _, p in hits do
				local along = (p.Position - d.face):Dot(n)
				-- the jambs: our own wall pieces beside the opening touch the boxes at their faces; skip the walls / body
				-- pieces of the building that only touch an edge (their centre outside the box's width)
				local across = (p.Position - d.face):Dot(right)
				if skipOwnWalls and (p.Name == "Wall" or p.Name == "Body" or p.Name:match("^Front") or p.Name == "Header")
					and math.abs(across) + 0.01 >= width / 2 then
					continue
				end
				if skipOwnWalls and (p.Name == "Wall" or p.Name == "Body" or p.Name == "Header") and along < -0.02 and along > -d.t - 0.6
					and p.Position.Y - p.Size.Y / 2 >= d.face.Y + d.h - 0.05 then
					continue -- the lintel / header over the opening
				end
				local kind = kindOf(p, building)
				if kind ~= "building" then
					found += 1
				end
				table.insert(rows, string.format("      %s%s [%s] d%+.1f x%+.1f y%+.1f size (%.1f, %.1f, %.1f)%s%s",
					if kind == "building" then "(the building's own) " elseif kind == "ours" then "(ours) " else "", short(p), p.ClassName, along, across,
					p.Position.Y - d.face.Y, p.Size.X, p.Size.Y, p.Size.Z, if p.CanCollide then "" else " no-collide",
					if CS:HasTag(p, "GarageZone") then " GARAGE PAD (a car on it opens the garage)" else ""))
			end
			table.insert(out, string.format("  %s: %s", label, if #rows == 0 then "clear" else (#rows .. " parts")))
			for _, r in rows do
				table.insert(out, r)
			end
		end
		report("doorway", -d.t / 2, d.t + 0.4, d.w - 0.1, 0.25, d.h - 0.05, true)
		report("outside (6 out)", 3.1, 5.8, d.w + 4, 0.25, d.h, true)
		report("inside (6 in)", -d.t - 3.2, 5.8, d.w + 4, 0.25, d.h, true)
		-- over the door: the lowest bottom of anything over the opening's footprint, 0 .. 4 out
		local over = scan(region(2, 4, d.w, d.h - 3, d.h + 3), Vector3.new(d.w, 6, 4))
		local lowest, what, whatKind = math.huge, nil, nil
		for _, p in over do
			local along = (p.Position - d.face):Dot(n)
			if along < 0 then
				continue
			end
			local cf, h = p.CFrame, p.Size / 2
			local ey = math.abs(cf.RightVector.Y) * h.X + math.abs(cf.UpVector.Y) * h.Y + math.abs(cf.LookVector.Y) * h.Z
			local bottom = p.Position.Y - ey - d.face.Y
			if bottom < lowest then
				lowest, what, whatKind = bottom, short(p), kindOf(p, building)
			end
		end
		if what then
			local ok = lowest >= d.h - 0.02
			if not ok and whatKind ~= "building" then
				found += 1
			end
			table.insert(out, string.format("  over the door: %s%s, its bottom %.2f over the floor, the door's top %.2f: %s",
				if whatKind == "building" then "(the building's own) " else "", what, lowest, d.h,
				if ok then "above it" else (string.format("hangs %.2f into the opening", d.h - lowest))))
		else
			table.insert(out, "  over the door: nothing within 3 over the top")
		end
		table.insert(out, string.format("  steps: floor outside %s, in the doorway %s, inside %s",
			floorAt(d.face + n * 1.5, d.face.Y + 3), floorAt(d.face - n * (d.t / 2), d.face.Y + 3), floorAt(d.face - n * (d.t + 1.5), d.face.Y + 3)))
		local path = PFS:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, WaypointSpacing = 4 })
		local a, b = d.face + n * 12 + Y * 0.5, d.face - n * (d.t + 6) + Y * 0.5
		local okP = pcall(function()
			path:ComputeAsync(a, b)
		end)
		local status = if okP then path.Status.Name else "error"
		table.insert(out, string.format("  walk 12 out -> 6 in: %s%s", status,
			if okP and path.Status == Enum.PathStatus.Success then string.format(" (%d waypoints)", #path:GetWaypoints()) else ""))
		if status ~= "Success" then
			found += 1
		end
		problems += found
		table.insert(out, string.format("  -> %s", if found == 0 then "nothing of ours or anyone else's in the way" else (found .. " things to look at")))
	end
	table.insert(out, string.format("TOTAL %d doors, %d things to look at", #DOORS, problems))
	return table.concat(out, "\n")
end
