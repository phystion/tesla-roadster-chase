-- build/tools/test_track.lua: rebuilds workspace._TestTrack, the driving test track
-- (drive agent; shared with the chase agent). Far from the map, at x = -4000, z = 4000.
-- Run in Edit via execute_luau:
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/test_track.lua", true))()
-- Pieces (cars spawn facing -Z):
--   Ground   700 x 1600 slab, top at y = 0
--   Spawns   PlayerSpawn x2 (tag), PoliceSpawn (tag), IntroExit (tag + name)
--   Ramp     wedge 30 wide, 12 high, 50 long (tag Ramp), left lane
--   Loop     Stick loop radius 45, 26 wide, exits 30 studs to the right of its entry
--   Wall     Stick quarter-pipe (r = 14) into a 70-high vertical wall on the far left, 300 long
--   Curve    a 180-degree road ribbon with an outer barrier, far right
-- All surfaces Smooth, SmoothPlastic, no studs.

local CS = game:GetService("CollectionService")
local O = Vector3.new(-4000, 0, 4000)
local old = workspace:FindFirstChild("_TestTrack")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "_TestTrack"

local function part(name, size, cf, color, parent, opts)
	local p = Instance.new(opts and opts.class or "Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts and opts.ghost then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = opts.ghost
	end
	p.Parent = parent or root
	if opts and opts.tag then
		CS:AddTag(p, opts.tag)
	end
	return p
end

local ASPHALT = Color3.fromRGB(58, 60, 66)
local ROAD = Color3.fromRGB(40, 42, 47)
local STICK = Color3.fromRGB(70, 160, 190)
local WALL = Color3.fromRGB(150, 156, 166)
local MARK = Color3.fromRGB(95, 227, 255)

part("Ground", Vector3.new(700, 2, 1600), CFrame.new(O + Vector3.new(0, -1, -600)), ASPHALT)
-- see-through fence round the slab so nobody drives off the edge
for _, w in { { Vector3.new(700, 8, 2), Vector3.new(0, 4, 200) }, { Vector3.new(700, 8, 2), Vector3.new(0, 4, -1400) }, { Vector3.new(2, 8, 1600), Vector3.new(350, 4, -600) }, { Vector3.new(2, 8, 1600), Vector3.new(-350, 4, -600) } } do
	local f = part("Fence", w[1], CFrame.new(O + w[2]), WALL)
	f.Transparency = 0.7
end

-- spawns
local spawns = Instance.new("Folder")
spawns.Name = "Spawns"
spawns.Parent = root
local facing = CFrame.Angles(0, 0, 0) -- LookVector -Z
part("PlayerSpawnA", Vector3.new(6, 0.2, 10), CFrame.new(O + Vector3.new(-12, 0.1, 150)) * facing, MARK, spawns, { ghost = 0.6, tag = "PlayerSpawn" })
part("PlayerSpawnB", Vector3.new(6, 0.2, 10), CFrame.new(O + Vector3.new(12, 0.1, 150)) * facing, MARK, spawns, { ghost = 0.6, tag = "PlayerSpawn" })
part("PoliceSpawn", Vector3.new(6, 0.2, 10), CFrame.new(O + Vector3.new(60, 0.1, 190)) * facing, Color3.fromRGB(224, 49, 59), spawns, { ghost = 0.6, tag = "PoliceSpawn" })
part("IntroExit", Vector3.new(6, 0.2, 10), CFrame.new(O + Vector3.new(-60, 0.1, 150)) * facing, Color3.new(1, 1, 1), spawns, { ghost = 0.6, tag = "IntroExit" })

-- ramp: low edge toward +Z (approach), rising toward -Z
local ramp = part("Ramp", Vector3.new(30, 12, 50), CFrame.new(O + Vector3.new(-110, 6, -150)) * CFrame.Angles(0, math.pi, 0), WALL, root, { class = "WedgePart", tag = "Ramp" })
ramp.Name = "Ramp"

-- loop
local loop = Instance.new("Folder")
loop.Name = "Loop"
loop.Parent = root
do
	local R, W, SHIFT, N = 45, 26, 30, 64
	local x0, z0 = O.X + 110, O.Z - 300
	local segLen = 2 * math.pi * R / N + 0.6
	for i = 0, N - 1 do
		local th = (i + 0.5) / N * 2 * math.pi
		local P = Vector3.new(x0 + SHIFT * th / (2 * math.pi), R - R * math.cos(th), z0 - R * math.sin(th))
		local n = Vector3.new(0, math.cos(th), math.sin(th))
		local t = Vector3.new(SHIFT / (2 * math.pi), R * math.sin(th), -R * math.cos(th)).Unit
		local cf = CFrame.lookAt(P - n * 0.5, P - n * 0.5 + t, n)
		part("LoopSeg", Vector3.new(W, 1, segLen), cf, STICK, loop, { tag = "Stick" })
	end
	-- run-in and run-out pads flush with the ground so the entry/exit are seamless
	part("LoopEntry", Vector3.new(W, 1, 30), CFrame.new(x0, -0.5, z0 + 15), STICK, loop, { tag = "Stick" })
	part("LoopExit", Vector3.new(W, 1, 30), CFrame.new(x0 + SHIFT, -0.5, z0 - 15), STICK, loop, { tag = "Stick" })
end

-- wall ride: quarter-pipe on the left into a vertical wall
local wall = Instance.new("Folder")
wall.Name = "WallRide"
wall.Parent = root
do
	local r, K, LEN, H = 14, 10, 300, 70
	local xw = O.X - 300
	local zc = O.Z - 650
	local seg = r * math.pi / 2 / K + 0.25
	for k = 0, K - 1 do
		local phi = (k + 0.5) / K * math.pi / 2
		local P = Vector3.new(xw + r - r * math.sin(phi), r - r * math.cos(phi), zc)
		local n = Vector3.new(math.sin(phi), math.cos(phi), 0)
		local across = Vector3.new(-math.cos(phi), math.sin(phi), 0) -- up the pipe
		local cf = CFrame.fromMatrix(P - n * 0.5, across, n) -- X = across, Y = normal, Z = along the track
		part("PipeSeg", Vector3.new(seg, 1, LEN), cf, STICK, wall, { tag = "Stick" })
	end
	part("Wall", Vector3.new(1, H, LEN), CFrame.new(xw - 0.5, r + H / 2, zc), STICK, wall, { tag = "Stick" })
end

-- curve: 180-degree ribbon with an outer barrier
local curve = Instance.new("Folder")
curve.Name = "Curve"
curve.Parent = root
do
	local Rr, M = 110, 36
	local c = Vector3.new(O.X + 200, 0, O.Z - 1050)
	for i = 0, M - 1 do
		local a0 = i / M * math.pi
		local a = (i + 0.5) / M * math.pi
		local dir = Vector3.new(math.cos(a), 0, -math.sin(a))
		local len = Rr * math.pi / M + 0.5
		local tangentDir = Vector3.new(-math.sin(a), 0, -math.cos(a))
		local p = c + dir * Rr
		part("CurveRoad", Vector3.new(36, 0.2, len), CFrame.lookAt(p + Vector3.new(0, 0.1, 0), p + Vector3.new(0, 0.1, 0) + tangentDir), ROAD, curve)
		local b = c + dir * (Rr + 21)
		part("Barrier", Vector3.new(1.5, 4, len + 1.5), CFrame.lookAt(b + Vector3.new(0, 2, 0), b + Vector3.new(0, 2, 0) + tangentDir), WALL, curve)
		local _ = a0
	end
end

root.Parent = workspace
local n = 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "built _TestTrack parts " .. n
