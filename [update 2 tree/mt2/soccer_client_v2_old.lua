-- Soccer field, each player's own side (local copy maptest2).
-- 1. The curved walls: down while you are away (drive straight onto the pitch from any side); once you are on the
--    pitch they rise round it on YOUR screen only, and go down again when you have left.
-- 2. Your hits on the ball: a push on top of the bounce that grows with how fast you drive into it, more in a flip.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local field = ReplicatedStorage:WaitForChild("SoccerField")
local template = field:WaitForChild("Walls")
local centre = field:GetAttribute("Centre")
local hx, z0, z1 = field:GetAttribute("HalfX"), field:GetAttribute("Z0"), field:GetAttribute("Z1")
local DROP = field:GetAttribute("Drop") or 64
local RISE = 1.0 -- seconds up / down

local walls = nil
local basePivot = nil
local up, target, shown = 0, 0, -1

local function where(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return root and root.Position
end

-- the ball: found when it streams in; one Touched connection
local ball: BasePart? = nil
local lastHit = 0
local function myRoot(hit: BasePart): BasePart?
	local root = hit.AssemblyRootPart
	if not root or root.Anchored or root.AssemblyMass < 30 then return nil end
	local pos = where()
	if not pos or (root.Position - pos).Magnitude > 16 then return nil end -- my own car (I sit in it) or me
	return root
end
local function hookBall(b: BasePart)
	ball = b
	b.Touched:Connect(function(hit)
		if os.clock() - lastHit < 0.25 or hit:IsDescendantOf(b) then return end
		local root = myRoot(hit)
		if not root then return end
		local mine = true
		pcall(function() mine = b:IsNetworkOwner() end)
		if not mine then return end
		local dir = b.Position - root.Position
		dir = Vector3.new(dir.X, 0, dir.Z)
		if dir.Magnitude < 0.1 then return end
		dir = dir.Unit
		local speed = (root.AssemblyLinearVelocity - b.AssemblyLinearVelocity):Dot(dir)
		if speed < 12 then return end
		local flip = root.AssemblyAngularVelocity.Magnitude > 4.5
		lastHit = os.clock()
		local lift = if flip then 0.5 else 0.22
		local gain = if flip then 1.0 else 0.55
		b:ApplyImpulse((dir + Vector3.new(0, lift, 0)).Unit * b.AssemblyMass * math.min(speed, 260) * gain)
	end)
end
local function findBall()
	local map = workspace:FindFirstChild("Map")
	local mid = map and map:FindFirstChild("MidPark")
	local soccer = mid and mid:FindFirstChild("Soccer")
	local b = soccer and soccer:FindFirstChild("Ball")
	if b and b ~= ball and b:IsA("BasePart") then hookBall(b) end
end

local tick = 0
RunService.RenderStepped:Connect(function(dt)
	tick += dt
	if tick > 0.5 then
		tick = 0
		if not ball or not ball.Parent then
			ball = nil
			findBall()
		end
	end
	local pos = where()
	if pos then
		local dx, z = math.abs(pos.X - centre.X), pos.Z
		if dx < hx - 20 and z > z0 + 20 and z < z1 - 20 and pos.Y < 80 then
			target = 1
		elseif dx > hx + 150 or z < z0 - 150 or z > z1 + 150 then
			target = 0
		end
	end
	if target == 1 and not walls then
		walls = template:Clone()
		basePivot = walls:GetPivot()
		walls:PivotTo(basePivot + Vector3.new(0, -DROP, 0))
		walls.Parent = workspace
		shown = -1
	end
	if not walls then return end
	if up ~= target then
		up = math.clamp(up + (if target > up then dt else -dt) / RISE, 0, 1)
	end
	if up ~= shown then
		shown = up
		local e = up * up * (3 - 2 * up)
		walls:PivotTo(basePivot + Vector3.new(0, -DROP * (1 - e), 0))
	end
	if up == 0 and target == 0 then
		walls:Destroy()
		walls = nil
	end
end)
