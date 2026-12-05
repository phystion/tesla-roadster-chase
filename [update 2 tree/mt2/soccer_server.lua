-- Soccer field, server side, v3 (local copy maptest2).
--   * a hit by a car: the kick sound; the first hit starts the 5:00 clock (shown on both scoreboards)
--   * a goal: that goal's count goes up on both boards, confetti, the goal sound, the ball EXPLODES at once and
--     comes back on the centre spot
--   * time up: the clock shows 0:00, then counts and clock start over and the ball goes back to the middle
--   * the ball never leaves the field: where nobody's game is simulating it, this script bounces it off the edge
--     and the lid (each player's own script does the same for the ball it simulates)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local model = script.Parent
local ball = model:WaitForChild("Ball")
local home = model:GetAttribute("Home")
local lo, hi = model:GetAttribute("Min"), model:GetAttribute("Max")
local goalHalf, goalDepth, cx = model:GetAttribute("GoalHalf"), model:GetAttribute("GoalDepth"), model:GetAttribute("CentreX")
local goalSound, hitSound = ball:WaitForChild("GoalSound"), ball:WaitForChild("HitSound")
local MATCH = 300
-- v4: ReplicatedStorage.SoccerField.TimeUp = true from 0:00 until the ball is hit again (every player's walls stay
-- down meanwhile); SoccerField.Kick (RemoteEvent): a player's own game reports its hit, with the ball's new velocity
-- when that game does not simulate the ball itself.
local field = game:GetService("ReplicatedStorage"):WaitForChild("SoccerField")
local kickEvent = field:WaitForChild("Kick")
field:SetAttribute("TimeUp", false)
local KICK_MAX, KICK_REACH = 950, 45 -- (the client's KICK.Max is 900: a pinch at top speed)

-- the crossbar's height (the goals' light strip runs along it; the frame is the same on both goals): a ball over it is over the goal
local barPart = model:FindFirstChild("GoalLight", true)
local BAR_Y = if barPart and barPart:IsA("BasePart") then barPart.Position.Y else 31.7
local goals = {}
for _, name in { "North", "South" } do
	goals[name] = { zone = model:WaitForChild("Goal" .. name), confetti = model:WaitForChild("Confetti" .. name), labels = {}, n = 0 }
end
local timers = {}
for _, d in model:GetDescendants() do
	if d:IsA("TextLabel") then
		local name = string.match(d.Name, "^Count(%a+)$")
		if name and goals[name] then table.insert(goals[name].labels, d) end
		if d.Name == "Timer" then table.insert(timers, d) end
	end
end
local function showCount(g)
	for _, lbl in g.labels do lbl.Text = tostring(g.n) end
end
local shownClock = nil
local function showClock(seconds: number)
	local s = math.max(0, math.ceil(seconds))
	if s ~= shownClock then
		shownClock = s
		local text = string.format("%d:%02d", s // 60, s % 60)
		for _, lbl in timers do lbl.Text = text end
	end
end

local busy = false
local endsAt: number? = nil
local function visible(on: boolean)
	ball.Transparency = if on then 0 else 1
	for _, d in ball:GetDescendants() do
		if d:IsA("BasePart") then d.Transparency = if on then 0 else 1 end
		if d:IsA("Trail") then d.Enabled = on end
	end
end
-- THE BALL AT ITS SPOT IS COMPLETELY STILL (user, 2026-11-14: "make ball completely still when it spawns back"): it is
-- anchored there (no drop, no roll, no drift) and set free only when a car comes within PARK_REACH studs, well before
-- anything can touch it.
local PARK_REACH = 60
local parked = false
local function back()
	if not ball.Anchored then
		pcall(function() ball:SetNetworkOwner(nil) end)
	end
	ball.Anchored = true
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(home)
	parked = true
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

-- (2026-11-14, user: "someone thats in a chase shouldnt be able to hit or see the soccer ball") a player in a police chase (their
-- attribute Heat, set by ChaseService): never the one who simulates the ball, their hits and kicks don't count, and their car goes
-- through it: a NoCollisionConstraint between the ball and each solid part of their car (Workspace.Cars.Roadster_<UserId>), made
-- here so every game that simulates the ball or the car has it, kept while the chase is on and they are within NOHIT_WITHIN.
local NOHIT_WITHIN = 600
local function chased(plr: Player): boolean
	return (tonumber(plr:GetAttribute("Heat")) or 0) > 0
end
local function carOwner(hit: BasePart): Player?
	local cars = workspace:FindFirstChild("Cars")
	local m: Instance? = hit
	while m and m.Parent ~= cars do
		m = m.Parent
	end
	local id = m and m:GetAttribute("Owner")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end
local noHit: { [Player]: { car: Instance, list: { Instance } } } = {}
local function clearNoHit(plr: Player)
	local e = noHit[plr]
	if e then
		noHit[plr] = nil
		for _, c in e.list do
			c:Destroy()
		end
	end
end
local function updateNoHit()
	local cars = workspace:FindFirstChild("Cars")
	for _, plr in Players:GetPlayers() do
		local car = cars and cars:FindFirstChild("Roadster_" .. plr.UserId)
		local root = car and car:IsA("Model") and car.PrimaryPart
		local want = car ~= nil and root ~= nil and chased(plr) and (root.Position - ball.Position).Magnitude < NOHIT_WITHIN
		local e = noHit[plr]
		if e and (not want or e.car ~= car) then
			clearNoHit(plr)
			e = nil
		end
		if want and not e then
			local list = {}
			for _, p in (car :: Instance):GetDescendants() do
				if p:IsA("BasePart") and p.CanCollide then
					local c = Instance.new("NoCollisionConstraint")
					c.Name = "SoccerNoHit"
					c.Part0 = ball
					c.Part1 = p
					c.Parent = ball
					table.insert(list, c)
				end
			end
			noHit[plr] = { car = car :: Instance, list = list }
		end
	end
end

-- who simulates the ball: the nearest player within 260 studs, else the server
local owner = nil
local function giveToNearest()
	if ball.Anchored then return end -- (at its spot: nobody simulates it)
	local best, bd = nil, 260
	for _, plr in Players:GetPlayers() do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if root and not chased(plr) then
			local d = (root.Position - ball.Position).Magnitude
			if d < bd then best, bd = plr, d end
		end
	end
	if best ~= owner then
		owner = best
		pcall(function() ball:SetNetworkOwner(best) end)
	end
end

-- a hit: the kick sound, the clock starts, and the walls may come up again
local lastHit = 0
local function countHit()
	if busy or os.clock() - lastHit < 0.18 then return end
	lastHit = os.clock()
	hitSound.TimePosition = 0.26
	hitSound:Play()
	if not endsAt then endsAt = os.clock() + MATCH end
	if field:GetAttribute("TimeUp") then field:SetAttribute("TimeUp", false) end
end
ball.Touched:Connect(function(hit)
	if busy or hit:IsDescendantOf(ball) then return end
	local root = hit.AssemblyRootPart
	if not root or root.Anchored or root.AssemblyMass < 30 then return end
	if root.AssemblyLinearVelocity.Magnitude < 8 then return end
	local who = carOwner(hit)
	if who and chased(who) then return end -- (a player the police are after: no hit)
	countHit()
end)
-- a player's game says "my car hit the ball" (+ the velocity the ball should leave with, when another game simulates it)
local lastKick: { [Player]: number } = {}
kickEvent.OnServerEvent:Connect(function(plr: Player, vel: any)
	local now = os.clock()
	if busy or now - (lastKick[plr] or 0) < 0.2 then return end
	if chased(plr) then return end -- (in a police chase: no kick)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp or (hrp.Position - ball.Position).Magnitude > KICK_REACH then return end
	lastKick[plr] = now
	if parked then -- (a hit before the 0.1 s loop set it free)
		ball.Anchored = false
		parked = false
		owner = nil
	end
	countHit()
	if typeof(vel) == "Vector3" and vel == vel and owner ~= plr then
		if vel.Magnitude > KICK_MAX then vel = vel.Unit * KICK_MAX end
		-- take the ball, set it going, hand it to the player who hit it
		pcall(function() ball:SetNetworkOwner(nil) end)
		ball.AssemblyLinearVelocity = vel
		owner = plr
		pcall(function() ball:SetNetworkOwner(plr) end)
	end
end)
Players.PlayerRemoving:Connect(function(plr)
	lastKick[plr] = nil
	clearNoHit(plr)
end)

-- keep it in while the server simulates it
RunService.Heartbeat:Connect(function()
	if busy or ball.Anchored or owner ~= nil then return end
	local p, v = ball.Position, ball.AssemblyLinearVelocity
	local zLo, zHi = lo.Z, hi.Z
	if math.abs(p.X - cx) < goalHalf then zLo -= goalDepth; zHi += goalDepth end
	local np, nv = p, v
	if p.X < lo.X then np = Vector3.new(lo.X, np.Y, np.Z); nv = Vector3.new(math.abs(nv.X) * 0.8, nv.Y, nv.Z) end
	if p.X > hi.X then np = Vector3.new(hi.X, np.Y, np.Z); nv = Vector3.new(-math.abs(nv.X) * 0.8, nv.Y, nv.Z) end
	if p.Z < zLo then np = Vector3.new(np.X, np.Y, zLo); nv = Vector3.new(nv.X, nv.Y, math.abs(nv.Z) * 0.8) end
	if p.Z > zHi then np = Vector3.new(np.X, np.Y, zHi); nv = Vector3.new(nv.X, nv.Y, -math.abs(nv.Z) * 0.8) end
	if p.Y > hi.Y then np = Vector3.new(np.X, hi.Y, np.Z); nv = Vector3.new(nv.X, -math.abs(nv.Y) * 0.8, nv.Z) end
	if np ~= p then
		ball.CFrame = ball.CFrame.Rotation + np
		ball.AssemblyLinearVelocity = nv
	end
end)

showClock(MATCH)
back()
while true do
	task.wait(0.1)
	if busy or not ball.Parent then continue end
	if parked then
		for _, plr in Players:GetPlayers() do
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - ball.Position).Magnitude < PARK_REACH then
				ball.Anchored = false
				ball.AssemblyLinearVelocity = Vector3.zero
				ball.AssemblyAngularVelocity = Vector3.zero
				parked = false
				owner = nil
				break
			end
		end
	end
	updateNoHit()
	giveToNearest()
	if endsAt then
		local left = endsAt - os.clock()
		showClock(left)
		if left <= 0 then
			-- time: every player's walls go down (until the ball is hit again); hold 0:00, then a new match
			field:SetAttribute("TimeUp", true)
			busy = true
			task.wait(2.5)
			for _, g in goals do
				g.n = 0
				showCount(g)
			end
			endsAt = nil
			showClock(MATCH)
			owner = nil
			back()
			busy = false
			continue
		end
	end
	local p = ball.Position
	local scored
	local over = false
	for _, g in goals do
		local rel = g.zone.CFrame:PointToObjectSpace(p)
		local s = g.zone.Size / 2
		if math.abs(rel.X) < s.X and rel.Y > -s.Y and math.abs(rel.Z) < s.Z then
			-- (any height over the zone's floor: a ball flying high over the goal is over it too)
			-- (2026-11-14, user: "hitting ball over goal shouldnt be a goal it should reset the ball") the zone stands 50 high and the
			-- crossbar is at BAR_Y: the ball's middle under the bar = in the net, a goal; at or over it = over the goal
			if p.Y < BAR_Y then scored = g else over = true end
		end
	end
	if over and not scored then
		-- over the goal: no goal, no count; the ball goes back to its spot at once
		owner = nil
		back()
	elseif scored then
		busy = true
		scored.n += 1
		showCount(scored)
		emit(scored.confetti, 0.9)
		goalSound:Play()
		-- the ball explodes where it is (the blast pushes nothing), then comes back in the middle
		local boom = Instance.new("Explosion")
		boom.BlastPressure = 0
		boom.BlastRadius = 14
		boom.DestroyJointRadiusPercent = 0
		boom.ExplosionType = Enum.ExplosionType.NoCraters
		boom.Position = p
		boom.Parent = workspace
		owner = nil
		pcall(function() ball:SetNetworkOwner(nil) end)
		ball.Anchored = true
		visible(false)
		task.wait(1.5)
		back() -- (still at its spot until a car comes near)
		visible(true)
		busy = false
	elseif p.X < lo.X - 80 or p.X > hi.X + 80 or p.Y < -30 or p.Y > hi.Y + 80 or p.Z < lo.Z - 80 or p.Z > hi.Z + 80 then
		owner = nil
		back()
	end
end
