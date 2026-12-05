-- Soccer field, server side (local copy maptest2). A goal: that goal's board counts up, confetti over the goal, the goal
-- sound, a burst on the ball, then the ball goes back to the centre spot. A ball that gets out of the cage goes back too.
-- The ball is simulated by the nearest player's game (so their hits feel instant); nobody near: the server's.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local model = script.Parent
local ball = model:WaitForChild("Ball")
local home = model:GetAttribute("Home")
local lo, hi = model:GetAttribute("CageMin"), model:GetAttribute("CageMax")
local sound = ball:WaitForChild("GoalSound")
local burst = ball:WaitForChild("GoalBurst")
local goals = {}
for _, name in { "North", "South" } do
	goals[name] = {
		zone = model:WaitForChild("Goal" .. name),
		labels = {}, -- this goal's count, on BOTH scoreboards
		confetti = model:WaitForChild("Confetti" .. name),
		n = 0,
	}
end
for _, d in model:GetDescendants() do
	if d:IsA("TextLabel") then
		local name = string.match(d.Name, "^Count(%a+)$")
		if name and goals[name] then table.insert(goals[name].labels, d) end
	end
end

-- only the ball touches the cage, whatever collision groups the cars register later
local function cageRules()
	for _, g in { "SoccerBall", "SoccerCage" } do
		pcall(function() PhysicsService:RegisterCollisionGroup(g) end)
	end
	for _, g in PhysicsService:GetRegisteredCollisionGroups() do
		if g.name ~= "SoccerBall" then
			pcall(function() PhysicsService:CollisionGroupSetCollidable(g.name, "SoccerCage", false) end)
		end
	end
	pcall(function() PhysicsService:CollisionGroupSetCollidable("SoccerBall", "SoccerCage", true) end)
end
cageRules()
task.spawn(function()
	while true do
		task.wait(3)
		cageRules()
	end
end)

local function back()
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(home)
end
local function emit(holder: Instance, seconds: number)
	for _, e in holder:GetChildren() do
		if e:IsA("ParticleEmitter") then e.Enabled = true end
	end
	task.delay(seconds, function()
		for _, e in holder:GetChildren() do
			if e:IsA("ParticleEmitter") then e.Enabled = false end
		end
	end)
end

local owner = nil
local function giveToNearest()
	local best, bd = nil, 260
	for _, plr in Players:GetPlayers() do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local d = (root.Position - ball.Position).Magnitude
			if d < bd then best, bd = plr, d end
		end
	end
	if best ~= owner then
		owner = best
		pcall(function()
			if best then ball:SetNetworkOwner(best) else ball:SetNetworkOwnershipAuto() end
		end)
	end
end

local busy = false
while true do
	task.wait(0.15)
	if not busy and ball.Parent then
		giveToNearest()
		local p = ball.Position
		local scored
		for _, g in goals do
			local rel = g.zone.CFrame:PointToObjectSpace(p)
			local s = g.zone.Size / 2
			if math.abs(rel.X) < s.X and math.abs(rel.Y) < s.Y + 6 and math.abs(rel.Z) < s.Z then scored = g end
		end
		if scored then
			busy = true
			scored.n += 1
			for _, lbl in scored.labels do
				lbl.Text = tostring(scored.n)
			end
			emit(scored.confetti, 0.9)
			burst.Enabled = true
			sound:Play()
			task.wait(0.45)
			burst.Enabled = false
			task.wait(1.05)
			owner = nil
			pcall(function() ball:SetNetworkOwner(nil) end)
			back()
			busy = false
		elseif p.X < lo.X or p.X > hi.X or p.Y < lo.Y or p.Y > hi.Y or p.Z < lo.Z or p.Z > hi.Z then
			owner = nil
			pcall(function() ball:SetNetworkOwner(nil) end)
			back()
		end
	end
end
