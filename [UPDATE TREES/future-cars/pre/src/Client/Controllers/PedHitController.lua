--!strict
-- PedHitController (feel agent, 2026-10-21; user: "make it so player if gets hit by a car flys and
-- ragdolls and the other car gets hit too"). Numbers: CarFeelConfig.PedHit.
--
-- On foot: every frame my character is checked against every car near it (other players' and
-- police cars in workspace.Cars, and the client-side traffic from TrafficController). A car
-- moving at me faster than MinSpeed whose box (+Pad) contains me hits me: I tell the server
-- (PedHit; RagdollService swaps my joints for ball sockets so everyone sees the limp body),
-- go into the Physics state and get launched along the car's travel + away from its centre
-- line + up, tumbling. When the server ends the ragdoll (character attribute "Ragdoll"
-- cleared) I stand back up where I lie (or at my last safe spot if I fell out of the world).
-- Never right after getting out of a car (ExitGrace), never from my own car, never seated,
-- never while cuffed, never inside a safe zone (Shared/SafeZone: the Home spawn lot). No damage,
-- no death. The hit sounds like a car crash (EngineSoundController.impact, the crash set) plus a
-- body thump, both x PH.HitVolume; everyone else nearby hears both through PedHitFx.
--
-- Driving: my car hitting someone on foot reacts at once on my client: speed loss scaled by
-- the impact, a small hop, a crash-set thud, a camera kick. PedHitFx (from the server) thuds
-- for everyone else and makes the driver react if their own check missed it.
--
-- Test hooks: PedHitController.debugHit(speed) launches me as if a car hit me from behind;
-- PedHitController.state() -> { ragdoll, rigSeen, hits, reacts }.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local SafeZone = require(Shared:WaitForChild("SafeZone"))
local CopView = require(Shared:WaitForChild("CopView"))

local PH = CarFeelConfig.PedHit
local player = Players.LocalPlayer

local PedHitController = {}

local TC: any = nil -- TrafficController
local DC: any = nil -- DriveController
local ES: any = nil -- EngineSoundController
local Shake: any = nil -- CarShakeController

local TRAFFIC_HALF_Y = 2.6 -- traffic poses are on the road; CarPack cars are ~5 tall in game

type Box = { half: Vector3, off: CFrame }
local boxes: { [Model]: Box } = {} -- strong keys (Instance keys must never be weak), pruned below
local reacted: { [Player]: number } = {} -- when my car last reacted to hitting this player

local st = {
	ragdoll = false,
	rigSeen = false,
	hitAt = -math.huge,
	coolUntil = 0,
	footSince = -math.huge,
	safe = nil :: CFrame?,
	safeAt = -math.huge,
	hits = 0,
	reacts = 0,
}

local function boxOf(m: Model): Box?
	local b = boxes[m]
	if b then
		return b
	end
	local pp = m.PrimaryPart
	if not pp then
		return nil
	end
	local cf, size = m:GetBoundingBox()
	b = { half = size / 2, off = pp.CFrame:ToObjectSpace(cf) }
	boxes[m] = b
	return b
end

-- is point p inside the box (+Pad around, from a bit under the floor to just over the roof)?
local function inBox(cf: CFrame, half: Vector3, p: Vector3): (boolean, Vector3)
	local q = cf:PointToObjectSpace(p)
	local pad = PH.Pad
	return math.abs(q.X) < half.X + pad and math.abs(q.Z) < half.Z + pad and q.Y < half.Y + 0.5 and q.Y > -half.Y - 3.5, q
end

local function parts(model: Model): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- A body-impact thump where someone is hit (2026-10-24, user: "add a hit sfx effect when player hit
-- by car"): the crash set is a car sound, so the person gets a hit of their own on top (Pro Sound
-- Effects "Body Impact 3", the same id as PropConfig.Thud), louder the faster the car.
local BODY_HIT = "rbxassetid://9113524242"
local function bodyHit(at: Vector3, speed: number, gain: number?)
	local a = Instance.new("Attachment")
	a.Position = at -- Terrain sits at the origin
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = BODY_HIT
	s.Volume = math.clamp(0.6 + speed / 120, 0.6, 1.2) * (gain or 1)
	s.PlaybackSpeed = 0.9 + math.random() * 0.2
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 220
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 3)
end

-- the car that ran someone over: loses speed, hops, thuds, shakes its driver's camera
local function carReact(car: Model, speed: number, at: Vector3)
	st.reacts += 1
	local loss = math.clamp(PH.CarLossBase + speed * PH.CarLossPerSpeed, 0, PH.CarLossMax)
	for _, p in parts(car) do
		if not p.Anchored and p.AssemblyRootPart == p then
			local v = p.AssemblyLinearVelocity
			p:ApplyImpulse(Vector3.new(-v.X * loss, PH.CarHop, -v.Z * loss) * p.AssemblyMass)
		end
	end
	if Shake and Shake.kick then
		pcall(Shake.kick, PH.CarShake * math.clamp(speed / 100, 0.4, 1.5))
	end
	if ES and ES.impact then
		pcall(ES.impact, car, speed * PH.Severity + 10, at, true)
	end
	bodyHit(at, speed)
end

-- (2026-11-20: PedController's pedestrians use the same two: a car that ran one over, the thump at the body)
PedHitController.carReact = carReact
PedHitController.bodyHit = bodyHit

-- On foot ---------------------------------------------------------------------------------

local function charParts(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return char, hum, root
end

local function recover()
	st.ragdoll = false
	st.rigSeen = false
	st.coolUntil = os.clock() + PH.Cooldown
	local char, hum, root = charParts()
	if not char or not hum or not root then
		return
	end
	-- stand up where the body lies (or back at the last safe spot if it fell out of the world)
	local pos = root.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, workspace.CurrentCamera }
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -80, 0), params)
	local target: Vector3
	if hit and pos.Y > workspace.FallenPartsDestroyHeight + 80 then
		target = hit.Position + Vector3.new(0, hum.HipHeight + root.Size.Y / 2 + 0.25, 0)
	elseif st.safe then
		target = (st.safe :: CFrame).Position
	else
		target = pos + Vector3.new(0, 4, 0)
	end
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(0, 0, -1)
	end
	for _, p in parts(char) do
		p.AssemblyLinearVelocity = Vector3.zero
		p.AssemblyAngularVelocity = Vector3.zero
	end
	root.CFrame = CFrame.lookAt(target, target + flat.Unit)
	hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
	hum.AutoRotate = true
	hum:ChangeState(Enum.HumanoidStateType.GettingUp)
end

local function hitBy(kind: string, ref: any, carVel: Vector3, speed: number, box: CFrame, q: Vector3, car: Model?)
	local char, hum, root = charParts()
	if not char or not hum or not root then
		return
	end
	st.ragdoll = true
	st.rigSeen = false
	st.hitAt = os.clock()
	st.hits += 1
	Net.send("PedHit", kind, ref, speed)
	-- launch: along the car's travel, away from its centre line, up; plus a tumble
	local flat = Vector3.new(carVel.X, 0, carVel.Z)
	local fwd = if flat.Magnitude > 1 then flat.Unit else -box.LookVector
	local rv = box.RightVector * (if q.X >= 0 then 1 else -1)
	local side = Vector3.new(rv.X, 0, rv.Z)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.zero
	local launch = fwd * (speed * PH.Forward) + side * (speed * PH.Side) + Vector3.new(0, PH.Up + speed * PH.UpPerSpeed, 0)
	if launch.Magnitude > PH.LaunchMax then
		launch = launch.Unit * PH.LaunchMax
	end
	hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in animator:GetPlayingAnimationTracks() do
			t:Stop(0.1)
		end
	end
	local spinAxis = (fwd:Cross(Vector3.yAxis) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.6)
	spinAxis = if spinAxis.Magnitude > 0.1 then spinAxis.Unit else Vector3.xAxis
	for _, p in parts(char) do
		if not p.Anchored then
			p.AssemblyLinearVelocity = launch
			p.AssemblyAngularVelocity = spinAxis * PH.Spin
		end
	end
	-- the car-crash set too (user: "add same hit sound for cars on cars when you get hit by a car
	-- when you are running"); traffic passes no car, only the point
	if ES and ES.impact then
		pcall(ES.impact, car, speed * PH.Severity + 10, root.Position, true, PH.HitVolume)
	end
	bodyHit(root.Position, speed, PH.HitVolume)
	if kind == "Traffic" and TC and type(TC.pedestrianHit) == "function" then
		pcall(TC.pedestrianHit, ref, root.Position, speed)
	end
end

local function ragdollStep()
	local char, hum, root = charParts()
	if not char or not hum or not root then
		st.ragdoll = false
		return
	end
	local now = os.clock()
	if root.Position.Y < workspace.FallenPartsDestroyHeight + 60 and st.safe then
		-- fell out of the world: back to the last safe spot at once
		for _, p in parts(char) do
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
		end
		root.CFrame = st.safe :: CFrame
	end
	local tag = char:GetAttribute("Ragdoll")
	if not st.rigSeen then
		if tag ~= nil then
			st.rigSeen = true
		elseif now - st.hitAt > 1.0 then
			recover() -- the server said no (or never answered): just get up
			return
		end
	elseif tag == nil then
		recover()
		return
	end
	if now - st.hitAt > PH.TimeMax + 2.5 then
		recover()
		return
	end
	if hum:GetState() ~= Enum.HumanoidStateType.Physics then
		hum:ChangeState(Enum.HumanoidStateType.Physics)
	end
end

local function footStep()
	local now = os.clock()
	if player:GetAttribute("ClientMode") ~= "OnFoot" or now - st.footSince < PH.ExitGrace or now < st.coolUntil then
		return
	end
	if player:GetAttribute("Cuffed") ~= nil then
		return
	end
	local char, hum, root = charParts()
	if not char or not hum or not root or hum.Health <= 0 or hum.SeatPart then
		return
	end
	local p = root.Position
	local myV = root.AssemblyLinearVelocity
	if hum.FloorMaterial ~= Enum.Material.Air and now - st.safeAt > 0.5 then
		st.safe = root.CFrame
		st.safeAt = now
	end
	if SafeZone.at(p) then
		return -- the spawn lot is a safe zone: no car hits you there
	end
	-- players' and police cars
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if not m:IsA("Model") or (m:GetAttribute("Owner") == player.UserId and m:GetAttribute("Police") ~= true) then
				continue
			end
			if m:GetAttribute("Police") == true and not CopView.shows(m) then
				continue -- another player's cop passes through me (Shared/CopView)
			end
			local pp = m.PrimaryPart
			if not pp or (pp.Position - p).Magnitude > 30 then
				continue
			end
			local v = pp.AssemblyLinearVelocity
			local rel = v - myV
			if rel.Magnitude < PH.MinSpeed then
				continue
			end
			local b = boxOf(m)
			if b then
				local box = pp.CFrame * b.off
				local hit, q = inBox(box, b.half, p)
				if hit then
					hitBy("Car", m, v, rel.Magnitude, box, q, m)
					return
				end
			end
		end
	end
	-- traffic (client-side, from the shared timetable)
	if TC then
		local okA, active, knocked = pcall(TC.debugActive)
		local okP, plan = pcall(TC.plan)
		if okA and okP and active and plan and plan.cars then
			local t = workspace:GetServerTimeNow()
			for id in active do
				if knocked and knocked[id] then
					continue
				end
				local c = plan.cars[id]
				if not c then
					continue
				end
				local cf, spd = Traffic.state(c, t)
				if (cf.Position - p).Magnitude > 26 then
					continue
				end
				local v = cf.LookVector * (spd or 0)
				local rel = v - myV
				if rel.Magnitude < PH.MinSpeed then
					continue
				end
				local half = Vector3.new(c.width / 2, TRAFFIC_HALF_Y, c.length / 2)
				local box = cf * CFrame.new(0, TRAFFIC_HALF_Y, 0)
				local hit, q = inBox(box, half, p)
				if hit then
					hitBy("Traffic", id, v, rel.Magnitude, box, q, nil)
					return
				end
			end
		end
	end
end

-- Driving ---------------------------------------------------------------------------------

local function driveStep()
	if player:GetAttribute("ClientMode") ~= "Driving" or not DC then
		return
	end
	local car = DC.getCar()
	local pp = car and car.PrimaryPart
	if not car or not pp then
		return
	end
	local v = pp.AssemblyLinearVelocity
	if v.Magnitude < PH.MinSpeed then
		return
	end
	local b = boxOf(car)
	if not b then
		return
	end
	local box = pp.CFrame * b.off
	local now = os.clock()
	for _, other in Players:GetPlayers() do
		if other == player then
			continue
		end
		local ch = other.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not ch or not hum or not root or hum.SeatPart or hum.Health <= 0 or ch:GetAttribute("Ragdoll") ~= nil then
			continue
		end
		if (root.Position - pp.Position).Magnitude > 30 or now - (reacted[other] or -math.huge) < 1.5 then
			continue
		end
		if SafeZone.at(root.Position) then
			continue -- safe zone: they don't get hit, so my car doesn't react either
		end
		local rel = v - root.AssemblyLinearVelocity
		if rel.Magnitude >= PH.MinSpeed and inBox(box, b.half, root.Position) then
			reacted[other] = now
			carReact(car, rel.Magnitude, root.Position)
		end
	end
end

local function onFx(info: any)
	if type(info) ~= "table" or typeof(info.pos) ~= "Vector3" or type(info.speed) ~= "number" then
		return
	end
	if info.victim == player then
		return -- I already thudded and flew
	end
	local car = if typeof(info.car) == "Instance" and info.car:IsA("Model") then info.car :: Model else nil
	if car and DC and DC.getCar() == car then
		local victim = info.victim
		local last = victim and reacted[victim]
		if not last or os.clock() - last > 1.5 then
			if victim then
				reacted[victim] = os.clock()
			end
			carReact(car, info.speed, info.pos)
		end
		return
	end
	local cam = workspace.CurrentCamera
	if ES and ES.impact and cam and (cam.CFrame.Position - info.pos).Magnitude < 400 then
		pcall(ES.impact, car, info.speed * PH.Severity + 10, info.pos, false, PH.HitVolume)
	end
	if cam and (cam.CFrame.Position - info.pos).Magnitude < 220 then
		bodyHit(info.pos, info.speed, PH.HitVolume)
	end
end

-- API -------------------------------------------------------------------------------------

function PedHitController.state()
	return { ragdoll = st.ragdoll, rigSeen = st.rigSeen, hits = st.hits, reacts = st.reacts }
end

-- Studio: launch me as if a car going `speed` hit me from behind
function PedHitController.debugHit(speed: number?)
	local _, _, root = charParts()
	if not root or st.ragdoll or not RunService:IsStudio() then
		return false
	end
	local s = speed or 60
	local back = root.CFrame
	hitBy("Traffic", 0, back.LookVector * s, s, back, Vector3.new(0.5, 0, 0), nil)
	return true
end

function PedHitController:Init() end

function PedHitController:Start()
	local folder = script.Parent
	local function lazy(name: string): any
		local m = folder:FindFirstChild(name)
		if not m then
			return nil
		end
		local ok, r = pcall(require, m)
		return if ok then r else nil
	end
	TC = lazy("TrafficController")
	DC = lazy("DriveController")
	ES = lazy("EngineSoundController")
	Shake = lazy("CarShakeController")
	player:GetAttributeChangedSignal("ClientMode"):Connect(function()
		if player:GetAttribute("ClientMode") == "OnFoot" then
			st.footSince = os.clock()
		end
	end)
	if player:GetAttribute("ClientMode") == "OnFoot" then
		st.footSince = os.clock()
	end
	player.CharacterAdded:Connect(function()
		st.ragdoll = false
		st.rigSeen = false
		st.safe = nil
		st.footSince = os.clock()
	end)
	Net.listen("PedHitFx", onFx)
	local pruneAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		local ok, err = pcall(function()
			if st.ragdoll then
				ragdollStep()
			else
				footStep()
			end
			driveStep()
		end)
		if not ok then
			warn("[PedHitController]", err)
		end
		pruneAcc += dt
		if pruneAcc > 5 then
			pruneAcc = 0
			for m in boxes do
				if not m.Parent then
					boxes[m] = nil
				end
			end
			for p in reacted do
				if not p.Parent then
					reacted[p] = nil
				end
			end
		end
	end)
end

return PedHitController
