-- mt2/30_tunnel.lua: the east leg's tunnel through the old north-east mountain (x 3300), built as a COPY OF THE GAME'S
-- OWN Coast tunnel (Map.CityStunts.CoastTunnel, also at x 3300: its curved wall-ride walls, the lips at both mouths,
-- shoulders, roof, lights and portals), stretched from 500 to this tunnel's length. (User, 2026-11-14: "use the walls
-- with the lip used in the tunnel in this game already", "make sure the hole is poperly made on both sides", "see the
-- sides of the tunnels too".) Bores the tube, cuts both approaches the portal's whole width and stands a retaining
-- wall on each side of each approach. Owns Map.CityStunts.Loop1Tunnel (beside the original, so its walls stay
-- rideable; Map.Roads is never climbed) and the span attributes on Map.Roads.Loop1.Tunnel (40_roads.lua reads them).
local C = ...
local W = C.world()
local L = C.lib()
local T = workspace.Terrain
local V3 = Vector3.new
local MAT = Enum.Material
local X = W.Tunnel.x
C.waypoint("Before Loop 1 tunnel")
local src = C.map.CityStunts.CoastTunnel
local OLD_N, OLD_S = 600, 1100
local OLD_MID = (OLD_N + OLD_S) / 2
local spanF = L.folder(C.roadsRoot(), "Tunnel")
local zS, zN = spanF:GetAttribute("ZSouth"), spanF:GetAttribute("ZNorth")
assert(zS and zN, "the first run measured the mouths: Map.Roads.Loop1.Tunnel has no ZSouth / ZNorth")
spanF:ClearAllChildren() -- the first version's plain shell
local len = zS - zN
local zMid = (zS + zN) / 2
local add = len - (OLD_S - OLD_N)

-- terrain: the tube, then both approaches cut the portal's whole width and their floor laid again
local HALFW, APP = 62, 80
local function ground(x: number, z: number): number
	return C.groundY(x, z) or -0.2
end
local wings = {}
for _, m in { { z = zS, out = 1 }, { z = zN, out = -1 } } do
	for _, side in { -1, 1 } do
		-- how high the hillside stands beside the approach at the portal, and how far out it reaches
		local wx = X + side * (HALFW + 5)
		local h0 = math.clamp(ground(wx, m.z + m.out * 2) + 4, 12, 64)
		local reach = 12
		while reach < APP and ground(wx, m.z + m.out * reach) > 1.5 do reach += 2 end
		table.insert(wings, { z = m.z, out = m.out, side = side, h = h0, len = reach + 4 })
	end
end
T:FillBlock(CFrame.new(X, 24.7, zMid), V3(HALFW * 2, 52.6, len - 4), MAT.Air)
for _, m in { { z = zS, out = 1 }, { z = zN, out = -1 } } do
	local zc = m.z + m.out * APP / 2
	T:FillBlock(CFrame.new(X, 119, zc), V3(HALFW * 2, 241.2, APP), MAT.Air)
	T:FillBlock(CFrame.new(X, -11.1, zc), V3(HALFW * 2, 17.8, APP), MAT.Grass)
end

-- the shell: the Coast tunnel's own pieces
local old = C.map.CityStunts:FindFirstChild("Loop1Tunnel")
if old then old:Destroy() end
local model = Instance.new("Model")
model.Name = "Loop1Tunnel"
local lightRow = {}
local function copy(part: BasePart, parent: Instance)
	local z = part.Position.Z
	if part.Name == "TunnelLight" then
		if z < OLD_N + 40 then table.insert(lightRow, part) end
		return
	end
	local c = part:Clone()
	if math.abs(z - OLD_MID) < 1 and part.Size.Z >= 400 then
		c.Size = part.Size + V3(0, 0, add)
		c.CFrame = part.CFrame + V3(0, 0, zMid - OLD_MID)
	elseif z < OLD_MID then
		c.CFrame = part.CFrame + V3(0, 0, zN - OLD_N)
	else
		c.CFrame = part.CFrame + V3(0, 0, zS - OLD_S)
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
-- lights: the original's rows (every 40 studs), as many as fit
local rows = 0
local firstZ = lightRow[1] and lightRow[1].Position.Z or OLD_N + 30
for z = zN + 30, zS - 26, 40 do
	for _, p in lightRow do
		local c = p:Clone()
		c.CFrame = p.CFrame + V3(0, 0, z - firstZ)
		c.Parent = model
	end
	rows += 1
end
-- retaining walls beside both approaches (DP Wall): as high as the hillside at the portal, down to nothing at its foot
for _, w in wings do
	local dir = V3(0, 0, w.out)
	local low = V3(X + w.side * (HALFW + 1), -0.6, w.z + w.out * (w.len + 2))
	local centre = low - dir * (w.len / 2) + V3(0, w.h / 2, 0)
	L.part(C.with(C.WALL, { Name = "ApproachWall", Size = V3(2, w.h, w.len), CFrame = CFrame.lookAt(centre, centre + dir),
		CastShadow = true, Parent = model }), "WedgePart")
end
model.Parent = C.map.CityStunts
C.waypoint("Loop 1 tunnel")
local parts, lights = C.count(model)
local wl = {}
for _, w in wings do table.insert(wl, ("%s%s %.0f high x %.0f"):format(if w.out > 0 then "S" else "N", if w.side > 0 then "e" else "w", w.h, w.len)) end
return ("tunnel z %d..%d (%d long), the Coast tunnel's shell stretched by %d: %d parts, %d lights in %d rows; approach walls: %s"):format(zS, zN, len, add, parts, lights, rows, table.concat(wl, ", "))
