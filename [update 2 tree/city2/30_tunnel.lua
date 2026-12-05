-- city2/30_tunnel.lua: SUMMIT TUNNEL, the Bayline's bore through the middle east mountain (centre 3850, 450), built as a
-- COPY OF THE GAME'S OWN Coast tunnel (Map.CityStunts.CoastTunnel at x 3300, z 600..1100: its curled wall-ride walls,
-- the lips at both mouths, shoulders, roof, lights, portals), turned onto the Bayline's axis and stretched from 500 to
-- this tunnel's length. Every Vector3 attribute on a copied piece (RideOnly = a wall's rideable normal) is turned with
-- it. Bores the tube in 64-stud pieces (one huge Air box has silently done nothing before), re-reads it, cuts both
-- approaches the portal's whole width and stands a retaining wall on each side of each approach.
-- Owns Map.CityStunts.BaylineTunnel (beside the original, so its walls stay rideable; Map.Roads is never climbed).
--   mode "apply" | "undo" (the shell only; the bore stays)
local C, mode = ...
local W = C.world()
local L = C.lib()
local T = workspace.Terrain
local V3 = Vector3.new
local MAT = Enum.Material
local A, U, R = W.A, W.U, W.R
local t0, t1, HALFW = W.Tunnel.t0, W.Tunnel.t1, W.Tunnel.half
local len = t1 - t0
local NAME = "BaylineTunnel"
local old = C.map.CityStunts:FindFirstChild(NAME)
if mode == "undo" then
	if old then old:Destroy() end
	return "tunnel shell removed"
end
local src = C.map.CityStunts.CoastTunnel
local OLD_X, OLD_N, OLD_S = 3300, 600, 1100
local OLD_MID = (OLD_N + OLD_S) / 2
local add = len - (OLD_S - OLD_N)
local tMid = (t0 + t1) / 2
local function at(t: number, s: number?, y: number?): Vector3
	return A + U * t + R * (s or 0) + V3(0, y or 0, 0)
end
local function box(t: number, y: number): CFrame -- local Z along the axis, X across
	local p = at(t, 0, y)
	return CFrame.lookAt(p, p + U)
end
local function ground(t: number, s: number): number
	local p = at(t, s)
	return C.groundY(p.X, p.Z) or W.SURF
end
C.waypoint("Before Summit Tunnel")

-- how high the hillside stands beside each approach at the portal, and how far out it reaches (before the cut)
local APP = 80
local wings, cutLen = {}, {}
for _, m in { { t = t0, out = -1 }, { t = t1, out = 1 } } do
	local far = 12
	for _, side in { -1, 1 } do
		local s = side * (HALFW + 5)
		local h0 = math.clamp(ground(m.t + m.out * 2, s) + 4, 12, 64)
		local reach = 4
		while reach < APP and ground(m.t + m.out * reach, s) > 1.5 do reach += 2 end
		table.insert(wings, { t = m.t, out = m.out, side = side, h = h0, len = reach + 4 })
		far = math.max(far, reach + 4)
	end
	cutLen[m.out] = far
end

-- terrain: the tube in pieces, then both approaches, then the floor under the road
local PIECE = 64
local pieces = 0
for a = t0 + 2, t1 - 2 - 0.01, PIECE do
	local b = math.min(a + PIECE, t1 - 2)
	T:FillBlock(box((a + b) / 2, 24.7), V3(HALFW * 2, 52.6, b - a), MAT.Air)
	T:FillBlock(box((a + b) / 2, -3.2), V3(84, 2, b - a), MAT.Ground)
	pieces += 1
end
for _, m in { { t = t0, out = -1 }, { t = t1, out = 1 } } do
	local n = cutLen[m.out]
	local tc = m.t + m.out * n / 2
	for y = 0, 239, 60 do
		T:FillBlock(box(tc, y + 30 - 1.6), V3(HALFW * 2, 60, n), MAT.Air)
	end
	T:FillBlock(box(tc, -11.1), V3(HALFW * 2, 17.8, n), MAT.Ground)
end
-- re-read the bore: nothing may be left inside it
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { T }
local blocked, floorLow, floorHigh, samples = 0, 0, 0, 0
for t = t0 + 6, t1 - 6, 10 do
	for _, s in { -56, -30, 0, 30, 56 } do
		samples += 1
		-- (the roof's voxels start at 48: a ray from inside them finds nothing, so start below)
		local r = workspace:Raycast(at(t, s, 40), V3(0, -60, 0), params)
		if not r then
			floorLow += 1
		elseif r.Position.Y > 2 then
			blocked += 1 -- (the floor's own surface reads up to ~1.2 until 40_roads.lua caps it under the deck)
		elseif r.Position.Y < -6 then
			floorLow += 1
		end
		if workspace:Raycast(at(t, s, 4), V3(0, 70, 0), params) then floorHigh += 1 end
	end
end

-- the shell: the Coast tunnel's own pieces, turned onto the axis
if old then old:Destroy() end
local ROT = CFrame.Angles(0, math.atan2(U.X, U.Z), 0) -- the source's +Z (north to south) -> U (west to east)
local TO = CFrame.new(at(tMid)) * ROT * CFrame.new(-OLD_X, 0, -OLD_MID)
local model = Instance.new("Model")
model.Name = NAME
local turned, stretched = 0, 0
local function copy(part: BasePart, parent: Instance)
	local z = part.Position.Z
	local c = part:Clone()
	local cf = part.CFrame
	if math.abs(z - OLD_MID) < 1 and math.max(part.Size.X, part.Size.Y, part.Size.Z) >= 400 then
		-- a full-length piece: longer along whichever of its own axes lies along the tunnel
		local s = part.Size
		if math.abs(cf.LookVector.Z) > 0.99 then
			c.Size = V3(s.X, s.Y, s.Z + add)
		elseif math.abs(cf.RightVector.Z) > 0.99 then
			c.Size = V3(s.X + add, s.Y, s.Z)
		else
			c.Size = V3(s.X, s.Y + add, s.Z)
		end
		stretched += 1
	else
		cf += V3(0, 0, if z < OLD_MID then -add / 2 else add / 2)
	end
	c.CFrame = TO * cf
	for k, v in c:GetAttributes() do
		if typeof(v) == "Vector3" then
			c:SetAttribute(k, ROT:VectorToWorldSpace(v))
			turned += 1
		elseif k == "OverlapWas" then
			c:SetAttribute(k, nil) -- (a record of the original's old place)
		end
	end
	c.Parent = parent
end
for _, d in src:GetChildren() do
	if d:IsA("BasePart") then
		copy(d, model)
	else
		local f = Instance.new(d.ClassName)
		f.Name = d.Name
		for k, v in d:GetAttributes() do f:SetAttribute(k, v) end
		for _, p in d:GetChildren() do
			if p:IsA("BasePart") then copy(p, f) end
		end
		f.Parent = model
	end
end
-- retaining walls beside both approaches (DP Wall): as high as the hillside at the portal, down to nothing at its foot
for _, w in wings do
	local dir = U * w.out
	local low = at(w.t + w.out * (w.len + 2), w.side * (HALFW + 1), -0.6)
	local centre = low - dir * (w.len / 2) + V3(0, w.h / 2, 0)
	L.part(C.with(C.WALL, { Name = "ApproachWall", Size = V3(2, w.h, w.len), CFrame = CFrame.lookAt(centre, centre + dir),
		CastShadow = true, Parent = model }), "WedgePart")
end
model:SetAttribute("City2", true)
model.Parent = C.map.CityStunts
C.waypoint("Summit Tunnel")
local parts, lights = C.count(model)
local wl = {}
for _, w in wings do table.insert(wl, ("%s%s %.0f high x %.0f"):format(if w.out > 0 then "E" else "W", if w.side > 0 then "s" else "n", w.h, w.len)) end
return ("tunnel t %d..%d (%d long), the Coast tunnel's shell turned %.1f deg and stretched by %d: %d parts, %d lights, %d full-length pieces, %d attributes turned; bore %d pieces, %d samples: blocked %d, no floor %d, roof terrain missing over %d; approach cuts W %d E %d; walls: %s")
	:format(t0, t1, len, math.deg(math.atan2(U.X, U.Z)), add, parts, lights, stretched, turned, pieces, samples, blocked, floorLow, samples - floorHigh, cutLen[-1], cutLen[1], table.concat(wl, ", "))
