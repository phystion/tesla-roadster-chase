--!strict
--[[
	TrafficController (chase agent): renders the deterministic traffic (Shared/Traffic) near
	the camera from a pool of CarPack cars.

	Look: every car is the CarPack mesh set (Shared/TrafficCars, generated from CarPack.rbxl)
	built from FileMesh SpecialMeshes, wearing the stud-free copy of its original-colour
	atlas (Shared/TrafficAtlases), tinted by ChaseConfig.Traffic.Paints (just "Original" =
	white = no tint). The pack's own textures all have lego studs baked in and are never used. SurfaceAppearance and MeshPart.MeshId can't be set from scripts at runtime,
	which is why SpecialMesh carries the meshes. No studs anywhere (SmoothPlastic).

	Budget: at most MaxRendered cars within RenderRadius, picked 4x a second, moved every
	frame with one BulkMoveTo. Parts are anchored, non-colliding and non-queryable, in
	workspace.LocalTraffic (CarPhysics probes ignore that folder).
	Out of view (2026-10-24 perf pass): every car's pose is still worked out each frame (inst.cf,
	which the cockpit screen reads), but its parts only move while it could show in the camera
	(Shared/ViewCull: where it is or where its parts were left). Cars behind / beside the camera
	cost nothing, and a car always moves on the frame it comes back into view.

	Crashes: the player's car overlapping a traffic car calls DriveController.crash(impulse,
	closing speed) (pcall: a bump, or a wreck when fast) and the hit car becomes a solid local physics wreck
	(knock / stepKnock: it tumbles, usually ends on its side or roof, can be bumped and pushed),
	stays where it came to rest until it is off screen or HiddenUntilFar away, then stays hidden until the player is HiddenUntilFar away. Police cars hitting traffic knock it aside the same way (the
	server slows or spins the cop).
	Pile-up guard (2026-10-24): a cop knocks traffic only while moving (PoliceKnockSpeed+, one car
	per PoliceKnockCooldown); a wreck lying still WreckRestSeconds fades out even on screen,
	none lasts past WreckMaxSeconds, at most MaxWrecks (ChaseConfig.Traffic).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))

local TC = ChaseConfig.Traffic
local S = TC.Scale
local player = Players.LocalPlayer

local TrafficController = {}

-- wheels: indexes of the wheel parts (CarPack wheels are one mesh per axle, both tyres), their
-- radius and whether they are the front axle; spin = rolled angle, yaw = last heading
type WheelInfo = { index: number, radius: number, front: boolean }
-- jolt: a short visual kick after hitting a pedestrian (pedestrianHit)
-- cf = this frame's pose (moved or not); shown = where its parts were last put (nil = not yet)
type Inst = { model: Model, parts: { BasePart }, offsets: { CFrame }, key: string, wheels: { WheelInfo }, spin: number, steer: number, yaw: number?, jolt: { t: number, pitch: number, roll: number, shove: number }?, cf: CFrame?, shown: CFrame? }
-- A knocked car is a wreck: an invisible, solid, unanchored box ("Wreck", the car's bounding
-- box, ~60 % of the Roadster's mass) simulated by this client's physics, with the car's parts
-- following it. The hit flings it with roll/pitch spin about the impact side, so it tumbles
-- like a ragdoll and usually ends on its side or roof (only sometimes on its wheels); the
-- physics keeps it on the road (never into it, never hovering). It stays solid: the Roadster,
-- cops and characters bump into it and push it (user 2026-10-21: "they should ragdoll almost
-- and flip. and they shouldnt be able to drive through and not be colidible in this state").
-- The car that hit it ignores it (NoCollisionConstraints) until they no longer overlap.
-- cf = the box's CFrame (centre) last frame; rest = lying still; landed = how it came to rest
type Knock = {
	proxy: BasePart,
	cf: CFrame,
	half: Vector3,
	t0: number,
	rest: boolean,
	landed: string?,
	ncc: { Instance }?,
	hitter: Model?,
	checkAt: number,
	groundAt: number,
	tServer: number, -- knock time (server clock), for the server's check
	reported: CFrame?, -- where the server was last told it lies (cops avoid it)
	reportAt: number,
	steered: boolean, -- the land-on-its-wheels check ran
	align: AlignOrientation?,
	restAt: number?, -- os.clock() it came to rest (nil while moving)
	fadeAt: number?, -- os.clock() it started fading out
}

local plan: any = nil
local folder: Folder
local pools: { [string]: { Inst } } = {}
local active: { [number]: Inst } = {} -- car id -> instance
local knocked: { [number]: Knock } = {}
local hidden: { [number]: boolean } = {}
local templates: { [string]: Model } = {}
local templateWheels: { [string]: { WheelInfo } } = {}
local WHEEL_RANGE = 320 -- wheels roll and steer only this close to the camera
local pickAcc = 0
local driveController: any = nil
local lastCrash = 0
local copKnockAt: { [Model]: number } = {} -- (strong keys; pruned in pick)
local faded: { [Inst]: boolean } = {} -- instances whose parts a fade left see-through

local function setTint(name: string): Color3?
	return Traffic.Tints[name]
end

-- Template per (model, set) -------------------------------------------------------------------

local function buildTemplate(modelName: string, setIdx: number): (Model, { CFrame })
	local key = modelName .. "|" .. setIdx
	local m = Traffic.Models[modelName]
	local raw = m.raw
	local tint = setTint(Traffic.SetNames[setIdx] or Traffic.SetNames[1])
	local model = Instance.new("Model")
	model.Name = "Traffic_" .. modelName
	local offsets = {}
	local wheelInfo = {}
	local lift = raw.size[2] * S / 2 -- bounding-box centre above the road
	for i, e in raw.parts do
		-- { meshId, mainTex, sx, sy, sz, px, py, pz, mx, my, mz }
		local size = Vector3.new(e[3], e[4], e[5]) * S
		local p = Instance.new("Part")
		p.Name = "Body" .. i
		p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = size.Magnitude > 3
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Color = tint or Color3.fromRGB(163, 162, 165)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://" .. tostring(e[1])
		if m.atlas then
			mesh.TextureId = "rbxassetid://" .. tostring(m.atlas)
		end
		mesh.Scale = Vector3.new(e[3] / e[9], e[4] / e[10], e[5] / e[11]) * S
		-- Wheels (round: height = length, below the centre) keep the atlas's own greys.
		local wheel = math.abs(e[4] - e[5]) < 0.3 and e[4] > 2.5 and e[7] < 0
		if tint and not wheel then
			mesh.VertexColor = Vector3.new(tint.R, tint.G, tint.B)
		end
		mesh.Parent = p
		p.Parent = model
		offsets[i] = CFrame.new(e[6] * S, e[7] * S + lift, e[8] * S)
		if wheel then
			table.insert(wheelInfo, { index = i, radius = math.max(0.3, e[4] * S / 2), front = e[8] < 0 })
		end
	end
	model:SetAttribute("Key", key)
	templateWheels[key] = wheelInfo
	return model, offsets
end

local templateOffsets: { [string]: { CFrame } } = {}

local function acquire(car: any): Inst
	local key = car.model .. "|" .. car.set
	local pool = pools[key]
	if pool and #pool > 0 then
		local inst = table.remove(pool) :: Inst
		inst.shown = nil -- its parts still stand where it was released: move it on its first frame
		inst.model.Parent = folder
		return inst
	end
	local tpl = templates[key]
	if not tpl then
		local model, offsets = buildTemplate(car.model, car.set)
		templates[key] = model
		templateOffsets[key] = offsets
		tpl = model
	end
	local model = (tpl :: Model):Clone()
	local parts = {}
	for i = 1, #templateOffsets[key] do
		parts[i] = model:FindFirstChild("Body" .. i) :: BasePart
	end
	model.Parent = folder
	return { model = model, parts = parts, offsets = templateOffsets[key], key = key, wheels = templateWheels[key] or {}, spin = 0, steer = 0, yaw = nil }
end

local function release(inst: Inst)
	inst.model.Parent = nil
	if faded[inst] then
		faded[inst] = nil
		for _, p in inst.parts do
			p.Transparency = 0
		end
	end
	local pool = pools[inst.key]
	if not pool then
		pool = {}
		pools[inst.key] = pool
	end
	table.insert(pool, inst)
end

-- Focus: the player's car, else the camera.
local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") and car.PrimaryPart then car else nil
end

local function focus(): Vector3
	local car = myCar()
	if car then
		return (car.PrimaryPart :: BasePart).Position
	end
	local cam = workspace.CurrentCamera
	return if cam then cam.Focus.Position else Vector3.zero
end

local function drive(): any
	if driveController then
		return driveController
	end
	local m = script.Parent:FindFirstChild("DriveController")
	if m then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" then
			driveController = mod
		end
	end
	return driveController
end

-- Selection (4 Hz) ------------------------------------------------------------------------------

local function pick(t: number)
	local f = focus()
	local list = Traffic.query(plan, f, TC.RenderRadius, t)
	table.sort(list, function(a, b)
		return a.dist < b.dist
	end)
	local want: { [number]: boolean } = {}
	for i = 1, math.min(#list, TC.MaxRendered) do
		local id = list[i].car.id
		if hidden[id] and list[i].dist > TC.HiddenUntilFar and not knocked[id] then
			hidden[id] = nil
		end
		if not hidden[id] or knocked[id] then
			want[id] = true
		end
	end
	for id in knocked do
		want[id] = true
	end
	for m in copKnockAt do
		if not m.Parent then
			copKnockAt[m] = nil
		end
	end
	-- knocked cars that are out of range come back
	local inList: { [number]: boolean } = {}
	for _, hit in list do
		inList[hit.car.id] = true
	end
	for id in hidden do
		if not knocked[id] and not inList[id] then
			hidden[id] = nil
		end
	end
	for id, inst in active do
		if not want[id] then
			release(inst)
			active[id] = nil
		end
	end
	for id in want do
		if not active[id] then
			active[id] = acquire(plan.cars[id])
		end
	end
end

-- Crashes ----------------------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local groundFilterAt = 0
local function refreshGroundFilter()
	local list: { Instance } = { folder }
	for _, name in { "Cars", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	if workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	groundParams.FilterDescendantsInstances = list
	groundFilterAt = os.clock()
end

-- Road / terrain height under a point (nil over nothing). The ray starts just above the
-- car (not high above it): starting high would land a car under an overpass or a sign
-- gantry on top of it and leave it floating there.
local function groundUnder(pos: Vector3, above: number): (number?, Vector3?)
	if os.clock() - groundFilterAt > 2 then
		refreshGroundFilter()
	end
	local res = workspace:Raycast(pos + Vector3.new(0, above, 0), Vector3.new(0, -(above + 80), 0), groundParams)
	if not res then
		return nil, nil
	end
	-- a kerb side or wall face is not a floor: clamp against level ground at that height
	return res.Position.Y, if res.Normal.Y > 0.6 then res.Normal else Vector3.yAxis
end

local function dropWreck(k: Knock)
	if k.ncc then
		for _, c in k.ncc do
			c:Destroy()
		end
		k.ncc = nil
	end
	k.proxy:Destroy()
end

local WRECK_SIDE_SHARE = 0.65 -- of the wrecks coming down on their wheels, roll this share onto a side

local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Include
overlapParams.RespectCanCollide = true

local function knock(car: any, cf: CFrame, push: Vector3, hitter: Model?)
	local id = car.id
	if knocked[id] then
		return
	end
	-- at most MaxWrecks: the oldest one not yet fading starts fading
	local n, oldest = 0, nil
	for _, k in knocked do
		if not k.fadeAt then
			n += 1
			if not oldest or k.t0 < oldest.t0 then
				oldest = k
			end
		end
	end
	if oldest and n >= (TC.MaxWrecks or math.huge) then
		oldest.fadeAt = os.clock()
	end
	local m = Traffic.Models[car.model]
	local size = if m and m.raw
		then Vector3.new(m.raw.size[1], m.raw.size[2], m.raw.size[3]) * S
		else Vector3.new(car.width or 7, 5, car.length or 15)
	local half = size / 2
	local proxy = Instance.new("Part")
	proxy.Name = "Wreck"
	proxy.Size = size
	proxy.Transparency = 1
	proxy.CanCollide = true
	proxy.CanQuery = false
	proxy.CanTouch = false
	proxy.CastShadow = false
	proxy.TopSurface = Enum.SurfaceType.Smooth
	proxy.BottomSurface = Enum.SurfaceType.Smooth
	proxy.CFrame = cf * CFrame.new(0, half.Y + 0.05, 0)
	local mine = myCar()
	local mass = if mine and mine.PrimaryPart then (mine.PrimaryPart :: BasePart).AssemblyMass * 0.6 else 400
	proxy.CustomPhysicalProperties =
		PhysicalProperties.new(math.clamp(mass / (size.X * size.Y * size.Z), 0.02, 50), 0.45, 0.15, 1, 1)
	-- the hitter passes through it until they separate (they overlap at the moment of the hit)
	local ncc: { Instance }? = nil
	if hitter then
		local list = {}
		for _, part in hitter:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local c = Instance.new("NoCollisionConstraint")
				c.Part0 = proxy
				c.Part1 = part
				c.Parent = proxy
				table.insert(list, c)
			end
		end
		ncc = list
	end
	proxy.Parent = folder
	-- fling: a hop, the push, and a roll / pitch that tips the top away from the hit (a low
	-- bumper trips it), plus some yaw: it tumbles and often ends on its side or roof
	local flat = Vector3.new(push.X, 0, push.Z)
	local dir = if flat.Magnitude > 1 then flat.Unit else cf.RightVector
	local sp = push.Magnitude
	local roll = Vector3.yAxis:Cross(dir) * math.clamp(2 + sp * 0.09, 3, 11) * (0.75 + 0.5 * math.random())
	-- a barrel roll about the long axis too (a car flips over sideways far more easily than end
	-- over end), strongest for head-on / rear hits, which the push alone only pitches
	local across = math.abs(dir:Dot(cf.RightVector))
	local side = if dir:Dot(cf.RightVector) > 0.2 then 1 elseif dir:Dot(cf.RightVector) < -0.2 then -1 elseif math.random() < 0.5 then -1 else 1
	local barrel = cf.LookVector * side * math.clamp(5 + sp * 0.06, 6, 11) * (0.35 + 0.65 * (1 - across)) * (0.75 + 0.5 * math.random())
	local wobble = Vector3.new(0, (math.random() - 0.5) * 5, 0)
	proxy.AssemblyLinearVelocity = push + Vector3.new(0, 32 + math.min(22, sp * 0.22), 0) -- ~0.35-0.55 s in the air at gravity 196
	proxy.AssemblyAngularVelocity = roll + barrel + wobble
	knocked[id] = {
		proxy = proxy,
		cf = proxy.CFrame,
		half = half,
		t0 = os.clock(),
		rest = false,
		landed = nil,
		ncc = ncc,
		hitter = hitter,
		checkAt = os.clock() + 0.1,
		groundAt = 0,
		tServer = workspace:GetServerTimeNow(),
		reported = nil,
		reportAt = 0,
		steered = false,
		align = nil,
	}
	hidden[id] = true
end

-- A resting wreck near a cop is reported to the server (TrafficService keeps a box only cops
-- collide with, and pursuing cops steer around it); again when it has been pushed 4+ studs.
local lastReport = 0
local function reportWreck(id: number, k: Knock, now: number)
	if not k.rest or now < k.reportAt or now - lastReport < 0.3 then
		return
	end
	k.reportAt = now + 0.5
	if k.reported and ((k.reported :: CFrame).Position - k.cf.Position).Magnitude < 4 then
		return
	end
	local cars = workspace:FindFirstChild("Cars")
	local near = false
	if cars then
		for _, m in cars:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Police") == true and m.PrimaryPart and ((m.PrimaryPart :: BasePart).Position - k.cf.Position).Magnitude < 300 then
				near = true
				break
			end
		end
	end
	if near then
		lastReport = now
		k.reported = k.cf
		Net.send("Wreck", id, k.tServer, k.cf, k.proxy.Size)
	end
end

-- Follow the wreck's physics box; returns the road-level pivot the car's parts hang from.
local function stepKnock(k: Knock, now: number): CFrame
	local proxy = k.proxy
	-- the hitter collides with it again once they no longer overlap
	if k.ncc and now >= k.checkAt then
		k.checkAt = now + 0.1
		local hitter = k.hitter
		local apart = true
		if hitter and hitter.Parent and now - k.t0 < 3 then
			overlapParams.FilterDescendantsInstances = { hitter }
			apart = #workspace:GetPartBoundsInBox(proxy.CFrame, proxy.Size + Vector3.new(0.6, 0.6, 0.6), overlapParams) == 0
		end
		if apart then
			for _, c in k.ncc :: { Instance } do
				c:Destroy()
			end
			k.ncc = nil
		end
	end
	local cf = proxy.CFrame
	-- user: wrecks "typically not" land on their wheels. A box this flat settles on its wheels
	-- about 40 % of the time, so once it is coming down the right way up, about two in three
	-- are rolled on over onto the side that is already lower (a soft AlignOrientation keeping
	-- the yaw, so it still tumbles under physics), then let go.
	if not k.steered and now - k.t0 > 0.6 then
		k.steered = true
		if cf.UpVector.Y > 0.5 and math.random() < WRECK_SIDE_SHARE then
			local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
			local roll = if cf.RightVector.Y < 0 then -math.pi / 2 else math.pi / 2
			local att = Instance.new("Attachment")
			att.Parent = proxy
			local al = Instance.new("AlignOrientation")
			al.Mode = Enum.OrientationAlignmentMode.OneAttachment
			al.Attachment0 = att
			al.CFrame = CFrame.lookAt(Vector3.zero, look) * CFrame.Angles(0, 0, roll)
			al.Responsiveness = 14
			al.MaxAngularVelocity = 7
			al.MaxTorque = proxy.AssemblyMass * workspace.Gravity * 12
			al.Parent = proxy
			k.align = al
		end
	end
	if k.align and (now - k.t0 > 3 or math.abs(cf.UpVector.Y) < 0.05) then
		k.align:Destroy()
		k.align = nil
	end
	-- safety net: a box tunnelled into the road (a very fast hit) is put back on top of it
	if now - k.groundAt > 0.2 then
		k.groundAt = now
		local reach = math.abs(cf.RightVector.Y) * k.half.X + math.abs(cf.UpVector.Y) * k.half.Y + math.abs(cf.LookVector.Y) * k.half.Z
		local g = groundUnder(cf.Position, reach + 0.5)
		if g and cf.Position.Y - reach < g - 0.3 then
			cf += Vector3.new(0, g - (cf.Position.Y - reach) + 0.05, 0)
			proxy.CFrame = cf
		end
	end
	k.cf = cf
	local still = proxy.AssemblyLinearVelocity.Magnitude < 0.8 and proxy.AssemblyAngularVelocity.Magnitude < 0.5
	k.rest = still and now - k.t0 > 0.8
	if k.rest and not k.landed then
		local up = cf.UpVector.Y
		k.landed = if up > 0.7 then "wheels" elseif up < -0.7 then "roof" elseif math.abs(cf.LookVector.Y) > 0.7 then "nose" else "side"
	end
	return cf * CFrame.new(0, -k.half.Y, 0)
end

-- Studio test hooks (clip tests): knock a rendered car, list the knocked ones.
function TrafficController.debugKnock(id: number, push: Vector3): boolean
	local car = plan and plan.cars[id]
	if not car or not active[id] or not RunService:IsStudio() then
		return false
	end
	local cf = Traffic.state(car, workspace:GetServerTimeNow())
	knock(car, cf, push, myCar())
	return true
end

-- A traffic car hit a player on foot (called by the feel agent's PedHitController on the victim's
-- client): a short nose dip, a little roll and a sideways shove that fade over JOLT_TIME; the car
-- stays on its lane (no wreck: a person is light). Returns whether the car was found.
local JOLT_TIME = 0.45
function TrafficController.pedestrianHit(id: number, at: Vector3, speed: number): boolean
	local inst = active[id]
	if not inst or knocked[id] then
		return false
	end
	local cf = inst.cf or inst.parts[1].CFrame -- (the pose: an out-of-view car's parts aren't moved)
	local side = if (at - cf.Position):Dot(cf.RightVector) >= 0 then 1 else -1
	local k = math.clamp((speed or 30) / 120, 0.2, 1)
	inst.jolt = { t = os.clock(), pitch = 0.09 * k, roll = 0.05 * k * side, shove = -0.35 * k * side }
	return true
end

function TrafficController.debugActive(): ({ [number]: any }, { [number]: any })
	return active, knocked
end

local function checkContacts(t: number, poses: { [number]: CFrame }, speeds: { [number]: number })
	-- the player's car
	-- only while I drive it: a parked car (I'm on foot) is left alone
	local car = if player:GetAttribute("ClientMode") == "Driving" then myCar() else nil
	if car then
		-- an over-flip (FLY pressed next to a car, AChassis/Arcade.flip) goes over traffic: no
		-- hits on the way (it starts low beside the car it clears)
		local dcs = drive()
		local sim = dcs and dcs.sim and dcs.sim()
		local fl = sim and sim.arcade and sim.arcade.flipping
		if fl and fl.over then
			car = nil
		end
	end
	if car and os.clock() - lastCrash > 0.35 then
		local ch = car.PrimaryPart :: BasePart
		local cf = ch.CFrame
		local half = Vector2.new(TC.PlayerHalfWidth, TC.PlayerHalfLength)
		for id, pose in poses do
			if not knocked[id] and (pose.Position - cf.Position).Magnitude < 22 then
				local c = plan.cars[id]
				if Traffic.overlap(cf, half, pose, Vector2.new(c.width / 2, c.length / 2)) then
					local tv = pose.LookVector * (speeds[id] or 0)
					local pv = ch.AssemblyLinearVelocity
					local rel = pv - tv
					local away = Vector3.new(cf.Position.X - pose.Position.X, 0, cf.Position.Z - pose.Position.Z)
					away = if away.Magnitude > 1e-3 then away.Unit else -pose.LookVector
					local severity = math.max(0, -rel:Dot(away))
					local impulse = away * (severity * TC.CrashImpulse + 8) - Vector3.new(rel.X, 0, rel.Z) * 0.35
					lastCrash = os.clock()
					local dc = drive()
					if dc and dc.crash then
						pcall(dc.crash, impulse, severity)
					end
					knock(c, pose, tv + Vector3.new(rel.X, 0, rel.Z) * 0.55 - away * 6, car)
					break
				end
			end
		end
	end
	-- police cars plough traffic aside too (visual; the server slows or spins the cop), only
	-- while moving and one car per cooldown: a stopped / stuck cop on a lane is passed through
	-- (it used to flip every car of that lane into a pile-up)
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		local clock = os.clock()
		for _, m in cars:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Police") == true and m.PrimaryPart then
				local ch = m.PrimaryPart :: BasePart
				local cf = ch.CFrame
				local cv = ch.AssemblyLinearVelocity
				if Vector3.new(cv.X, 0, cv.Z).Magnitude < (TC.PoliceKnockSpeed or 0) or clock - (copKnockAt[m] or -math.huge) < (TC.PoliceKnockCooldown or 0) then
					continue
				end
				for id, pose in poses do
					if not knocked[id] and (pose.Position - cf.Position).Magnitude < 20 then
						local c = plan.cars[id]
						if Traffic.overlap(cf, Vector2.new(3.5, 7.3), pose, Vector2.new(c.width / 2, c.length / 2)) then
							local v = ch.AssemblyLinearVelocity
							knock(c, pose, pose.LookVector * (speeds[id] or 0) + Vector3.new(v.X, 0, v.Z) * 0.5, m)
							copKnockAt[m] = clock
							break
						end
					end
				end
			end
		end
	end
end

-- Frame -------------------------------------------------------------------------------------------

local partsBuf: { BasePart } = {}
local cfBuf: { CFrame } = {}
-- this frame's poses / speeds for checkContacts (reused, not new tables every frame)
local posesBuf: { [number]: CFrame } = {}
local speedsBuf: { [number]: number } = {}

local function frame(dt: number)
	if not plan then
		return
	end
	local t = workspace:GetServerTimeNow()
	pickAcc += dt
	if pickAcc >= 0.25 then
		pickAcc = 0
		pick(t)
	end
	table.clear(partsBuf)
	table.clear(cfBuf)
	table.clear(posesBuf)
	table.clear(speedsBuf)
	local poses, speeds = posesBuf, speedsBuf
	local n = 0 -- entries in partsBuf / cfBuf
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local view = ViewCull.frame()
	for id, inst in active do
		local cf
		local rolling = false
		local k = knocked[id]
		if k then
			cf = stepKnock(k, now)
			reportWreck(id, k, now)
			-- cleared out of sight (off screen or far), or faded out in view once it has lain
			-- still WreckRestSeconds / lived WreckMaxSeconds / is past MaxWrecks
			local clear = false
			if k.rest then
				k.restAt = k.restAt or now
			else
				k.restAt = nil
			end
			if not k.fadeAt and ((k.restAt and now - k.restAt > (TC.WreckRestSeconds or math.huge)) or now - k.t0 > (TC.WreckMaxSeconds or math.huge)) then
				k.fadeAt = now
			end
			if k.fadeAt then
				if k.proxy.CanCollide then
					-- nothing bumps into a fading wreck (anchored: it would fall through the road)
					k.proxy.Anchored = true
					k.proxy.CanCollide = false
				end
				local a = math.clamp((now - k.fadeAt) / math.max(0.05, TC.WreckFadeSeconds or 0.8), 0, 1)
				faded[inst] = true
				for _, p in inst.parts do
					p.Transparency = a
				end
				if a >= 1 then
					clear = true
				end
			end
			if not clear and now - k.t0 > TC.TumbleSeconds then
				local centre = k.cf.Position
				local onScreen = false
				if cam then
					local _, vis = cam:WorldToViewportPoint(centre)
					onScreen = vis
				end
				clear = not onScreen or (centre - camPos).Magnitude > TC.HiddenUntilFar or now - k.t0 > 45
			end
			if clear or k.cf.Position.Y < -200 then
				if k.reported then
					Net.send("WreckGone", id)
				end
				dropWreck(k)
				knocked[id] = nil
				release(inst)
				active[id] = nil
				continue
			end
		else
			local speed
			cf, speed = Traffic.state(plan.cars[id], t)
			poses[id] = cf
			speeds[id] = speed
			local j = inst.jolt
			if j then
				local age = now - j.t
				if age >= JOLT_TIME then
					inst.jolt = nil
				else
					local f = math.sin(math.pi * age / JOLT_TIME) -- up and back down
					cf = cf * CFrame.new(j.shove * f, 0, 0) * CFrame.Angles(-j.pitch * f, 0, j.roll * f)
				end
			end
			-- wheels roll by the distance driven and the front axle steers with the turn
			-- (user: "realised other cars dont have their wheels rolling")
			if #inst.wheels > 0 and (cf.Position - camPos).Magnitude < WHEEL_RANGE then
				rolling = true
				inst.spin = (inst.spin + (speed or 0) * dt) % 4096
				local look = cf.LookVector
				local yaw = math.atan2(-look.X, -look.Z)
				local target = 0
				if inst.yaw and dt > 0 and (speed or 0) > 2 then
					local d = (yaw - inst.yaw + math.pi) % (2 * math.pi) - math.pi
					-- bicycle model: steer angle ~ wheelbase x yaw rate / speed
					target = math.clamp(math.atan(9 * (d / dt) / speed), -0.45, 0.45)
				end
				inst.yaw = yaw
				inst.steer += (target - inst.steer) * math.min(1, dt * 8)
			else
				inst.yaw = nil
			end
		end
		inst.cf = cf
		-- out of view (where it is and where its parts stand): leave the parts, move nothing
		local shown = inst.shown
		if not k and shown then
			local c = plan.cars[id]
			local r = math.max(c.length or 16, c.width or 7) * 0.5 + 2 + ViewCull.MARGIN
			if not ViewCull.visible(view, cf.Position, r) and not ViewCull.visible(view, shown.Position, r) then
				continue
			end
		end
		inst.shown = cf
		local offsets, first = inst.offsets, n
		for i, p in inst.parts do
			n += 1
			partsBuf[n] = p
			cfBuf[n] = cf * offsets[i]
		end
		if rolling then
			-- turn the wheel entries just added into their rolled / steered poses (from the
			-- cf * offset already there: the same products in the same order as before)
			local steerCF = CFrame.Angles(0, inst.steer, 0)
			for _, w in inst.wheels do
				local slot = first + w.index
				local spinCF = CFrame.Angles(-inst.spin / w.radius, 0, 0)
				cfBuf[slot] = if w.front then cfBuf[slot] * steerCF * spinCF else cfBuf[slot] * spinCF
			end
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(partsBuf, cfBuf, Enum.BulkMoveMode.FireCFrameChanged)
	end
	checkContacts(t, poses, speeds)
end

function TrafficController.plan(): any
	return plan
end

function TrafficController.renderedCount(): number
	local n = 0
	for _ in active do
		n += 1
	end
	return n
end

function TrafficController:Init()
	local f = workspace:FindFirstChild("LocalTraffic")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalTraffic"
		f.Parent = workspace
	end
	folder = f :: Folder
	Net.listen("TrafficPlan", function(wire)
		if type(wire) ~= "table" then
			return
		end
		local m = Shared:WaitForChild("RoadNetwork", 20)
		if not m then
			return
		end
		local RN = require(m :: ModuleScript) :: any
		local ok, result = pcall(Traffic.inflate, RN, wire)
		if ok then
			for id, inst in active do
				release(inst)
				active[id] = nil
			end
			for _, k in knocked do
				dropWreck(k)
			end
			table.clear(knocked)
			table.clear(hidden)
			plan = result
		else
			warn("[TrafficController] plan:", result)
		end
	end)
end

function TrafficController:Start()
	RunService:BindToRenderStep("RoadsterTraffic", Enum.RenderPriority.Last.Value - 2, function(dt)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[TrafficController]", err)
		end
	end)
end

return TrafficController
