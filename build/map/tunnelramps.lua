-- tunnelramps.lua: a little lip at each end of the Coast tunnel's side walls (2026-11-03, user: "in this tunnel make it so
-- that the sides have a ramp coming out so people driving on it can fly out", "make it so you can still drive up the ramp
-- too", "this ramp right here i cant climb it with car", then, of the ramps that ran on past the mouth: "this sticking out on
-- sides looks weird just add a little lip that goes toward the street"). Run after citystunts.lua and overlaps.lua on any map
-- rebuild (Map.CityStunts.CoastTunnel), in execute_luau, edit mode.
--   _G.TunnelRampMode = "dry" (default) | "apply" | "undo"
--
-- What it fixes: the tube's walls stop 40 short of the mouth, and a car riding one (x 44-52, y 5-28) went on straight into
-- the back of the portal's cheek at z 608: 110 studs/s to about 20, then a fall.
-- The lip: over those last 40 studs the wall's whole curve narrows toward the road and rises a little (LEN, SQUEEZE, KICK;
-- both go with the square of the way along, so it starts flush with the tube and is steepest at its end). A car on the wall
-- is turned toward the street and lifted, and leaves through the portal's opening heading for the road. Nothing goes past
-- the portal: no hillside, barrier, lamp or cheek changes.
-- The faces touch only the tyres of a player's car, group RampFace (AChassis/Build sets the pairs on each car build): the
-- chassis box's nose sticks out 2.7 past the front tyres at 0.98 off the road, and on this tight a curve it dug in: a car
-- crawling up to it with the gas held jammed, nose up 21-50 degrees, speed 0, what the user drove into.
-- All of it is triangles (wedge pairs, as EntryRamp was), because every band twists.
-- Replaces EntryRamp (kept in ServerStorage.TunnelEntryRampsOld for "undo").

local ChangeHistory = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local MODE = _G.TunnelRampMode or "dry"
local tunnel = workspace.Map.CityStunts.CoastTunnel

local X, TOP = 3300, 0.4
local O0, R = 33.15, 18 -- as citystunts.lua's tube
local MOUTHS = { { z = 600, out = -1 }, { z = 1100, out = 1 } } -- the lip's end: the portal's inner face
local LEN = 40 -- from the tube's end to the lip's end
local PIECES = 4 -- along the road
local SQUEEZE = 0.4 -- at its end the curve is this much of its width (18 -> 7.2 studs)
local KICK = 8 -- at its end the upright part stands this much higher...
local KICK_FROM = 5 -- ...and nothing lower than this far off the road's edge rises at all (a step a tyre would hit coming in)
local UPRIGHT = 34 -- how high the upright part above the curve goes
local POINTS = { 1, 2, 3, 4, 5, 6, 7, 8, 11 } -- of the tube's quarter circle (the last few are nearly upright: one band)
local CHEEK_INNER = 47.15 -- the portal cheek's inner face
local RAMP_GROUP = "RampFace"
local OLD = "TunnelEntryRampsOld"

local function report(): { [string]: any }
	local n, entry = 0, 0
	for _, d in tunnel:GetChildren() do
		if d:GetAttribute("TunnelRamp") then
			n += 1
		elseif d.Name == "EntryRamp" then
			entry += 1
		end
	end
	return { ramps = n, entryRamps = entry }
end

if MODE == "undo" then
	ChangeHistory:SetWaypoint("Before tunnel lips undone")
	for _, d in tunnel:GetChildren() do
		if d:GetAttribute("TunnelRamp") then
			d:Destroy()
		end
	end
	local old = game.ServerStorage:FindFirstChild(OLD)
	if old then
		for _, c in old:GetChildren() do
			c.Parent = tunnel
		end
		old:Destroy()
	end
	ChangeHistory:SetWaypoint("Tunnel lips undone")
	return report()
end

-- the tube's cross-section: d off the road's edge, h above the road
local full = {}
for k = 0, 10 do
	local th = (math.pi / 2) * k / 10
	table.insert(full, { R * math.sin(th), R * (1 - math.cos(th)) })
end
local profile = {}
for _, k in POINTS do
	table.insert(profile, full[k])
end
table.insert(profile, { R, UPRIGHT })

-- point k of the section, u (0..1) of the way along: its distance off the road's edge and its height
local function section(k: number, u: number): (number, number)
	local d, h = profile[k][1], profile[k][2]
	local way = u * u
	local rise = math.clamp((d - KICK_FROM) / (R - KICK_FROM), 0, 1) ^ 1.2
	return d * (1 - (1 - SQUEEZE) * way), h + KICK * way * rise
end

local template = tunnel:FindFirstChild("WestWall"):FindFirstChild("WallRide") :: BasePart
local function part(props: { [string]: any }, class: string?): BasePart
	local p = Instance.new(class or "Part")
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = template.Material
	p.MaterialVariant = template.MaterialVariant
	p.Color = template.Color
	for k, v in props do
		if k ~= "Stick" then
			(p :: any)[k] = v
		end
	end
	if props.Stick then
		CollectionService:AddTag(p, "Stick")
	end
	p:SetAttribute("TunnelRamp", true)
	p.Parent = tunnel
	return p
end

local wedges, others = 0, 0

-- a solid triangle face (citystunts.lua's loftTri): a pair of wedges, 2 studs thick behind the face
local function tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 1e-6 then
		return
	end
	right = right.Unit
	local upv = bc:Cross(right).Unit
	local back = bc.Unit
	local h = math.abs(ab:Dot(upv))
	local hang = if right:Dot(outward) > 0 then right else -right
	local shift = hang * 1.0
	for _, w in { { Vector3.new(2, h, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, upv, back) }, { Vector3.new(2, h, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, upv, -back) } } do
		if w[1].Y > 0.05 and w[1].Z > 0.05 then
			part({ Name = "WallRamp", Stick = true, Size = w[1], CFrame = w[2] + shift, CollisionGroup = RAMP_GROUP }, "WedgePart")
			wedges += 1
		end
	end
end

local function build()
	local cheek = nil
	for _, d in tunnel:GetChildren() do
		if d.Name == "Portal" and d.Size.X < 20 then
			cheek = d
			break
		end
	end
	for _, m in MOUTHS do
		local zStart = m.z - m.out * LEN
		for _, side in { 1, -1 } do
			local function P(k: number, j: number, sink: number?): Vector3
				local u = (j - 1) / PIECES
				local d, h = section(k, u)
				return Vector3.new(X + side * (O0 + d), TOP + h - (sink or 0), zStart + m.out * LEN * u)
			end
			local inward = Vector3.new(-side, 0, 0)
			local away = -(inward + Vector3.yAxis).Unit
			for j = 1, PIECES do
				-- (the first piece starts a hair under the tube's face, so it comes out of it without a step)
				local sink = if j == 1 then 0.02 else 0
				for k = 1, #profile - 1 do
					local A, B = P(k, j, sink), P(k + 1, j, sink)
					local C, D = P(k, j + 1), P(k + 1, j + 1)
					-- split along the diagonal that lies lower: a shallow valley, never a ridge
					if (A.Y + D.Y) <= (B.Y + C.Y) then
						tri(A, B, D, away)
						tri(A, D, C, away)
					else
						tri(A, B, C, away)
						tri(B, D, C, away)
					end
				end
			end
			-- under the lip's end: a column per band with a wedge on top, so its hollow can't be seen into from outside
			local J = PIECES + 1
			local zLip = m.z
			for k = 1, #profile - 1 do
				local a, b = P(k, J), P(k + 1, J)
				local xMid = (a.X + b.X) / 2
				local wide = math.abs(a.X - b.X) + 0.1
				local z = zLip - m.out * 0.5
				local low = a.Y - TOP - 0.1
				if low > 0 then
					part({ Name = "RampCap", Size = Vector3.new(wide, low + 1, 1), CFrame = CFrame.new(xMid, TOP - 1 + (low + 1) / 2, z), CollisionGroup = RAMP_GROUP })
					others += 1
				end
				local h = b.Y - a.Y
				if h > 0.05 and wide > 0.2 then
					local centre = Vector3.new(xMid, a.Y - 0.1 + h / 2, z)
					part({ Name = "RampCap", Size = Vector3.new(1, h, wide), CFrame = CFrame.lookAt(centre, centre + inward), CollisionGroup = RAMP_GROUP }, "WedgePart")
					others += 1
				end
			end
			-- from its top edge across to the portal's cheek: a plain wall, as the cheek
			local topPoint = P(#profile, J)
			local outer = math.abs(topPoint.X - X)
			local width = CHEEK_INNER - outer
			if width > 0.1 then
				local wall = part({
					Name = "RampWing",
					Size = Vector3.new(width + 0.2, topPoint.Y + 0.6, 2),
					CFrame = CFrame.new(X + side * (outer + width / 2), (topPoint.Y + 0.6) / 2 - 0.3, m.z + m.out * 1),
				})
				if cheek then
					wall.Material = cheek.Material
					wall.MaterialVariant = cheek.MaterialVariant
					wall.Color = cheek.Color
				end
				others += 1
			end
		end
	end
end

if MODE == "apply" then
	if report().ramps > 0 then
		return "already applied: undo first"
	end
	ChangeHistory:SetWaypoint("Before tunnel lips")
	if not PhysicsService:IsCollisionGroupRegistered(RAMP_GROUP) then
		PhysicsService:RegisterCollisionGroup(RAMP_GROUP)
	end
	-- (its pairs with PlayerCars and CarWheels are set when a car is built: those groups only exist in a running game)
	-- the old run-down to the shoulder is under the lip now
	local old = Instance.new("Folder")
	old.Name = OLD
	for _, d in tunnel:GetChildren() do
		if d.Name == "EntryRamp" then
			d.Parent = old
		end
	end
	old.Parent = game.ServerStorage
	build()
	ChangeHistory:SetWaypoint("Tunnel lips")
	local r = report()
	r.wedges, r.others = wedges, others
	return r
end

local r = report()
local rows = {}
for _, u in { 0, 0.5, 1 } do
	local line = {}
	for k = 1, #profile do
		local d, h = section(k, u)
		table.insert(line, string.format("%.1f,%.1f", d, h))
	end
	rows["u " .. u] = table.concat(line, " ")
end
r.sections = rows
return r
