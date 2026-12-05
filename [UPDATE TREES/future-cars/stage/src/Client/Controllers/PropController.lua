--!strict
--[[
	PropController (props agent): breakable roadside props on this client. Numbers in
	Shared/PropConfig, the grid and hit test in Shared/PropIndex, the server side in
	PropService.

	Own car (DriveController.getCar(), the client-owned A-Chassis rig): every Heartbeat the
	car box, swept PropConfig.Lookahead seconds along its velocity, is tested against the
	streamed-in props near it (a tree anywhere on its trunk and branches, and its leaves while
	the car is off the ground: PropIndex crown, 2026-11-07). A prop it is about to touch at MinSpeed+ (FlingMinSpeed for
	fences/crates/barrels) is dropped at once on this client, before the physics contact,
	so the car never stops dead: it gets a small jolt instead (bump: the kind's SpeedLoss, a
	hop, a nudge away from the prop, a little nose-up pitch and a short camera shake, all
	under PropConfig.Bump.MaxFrameDv per frame, below the chassis' crash-sound threshold);
	then BreakProp(prop, velocity) tells the server. PropDenied puts it back.
	Slower hits are ordinary collisions (a bump), unless BOOST is on: then any speed breaks
	the prop, and the test reaches PropConfig.Boost.Reach studs past the nose (2026-10-31).

	PropFall(prop, velocity) from the server (someone else's car, or the police): the same
	fall here (no jolt: that is only for the car we drive). A falling prop is a local copy in workspace.LocalProps (tags stripped, so
	DayNightController never relights it; anchored, no collision or queries); the original
	is hidden locally until the server removes it.
	  Fall kinds (trees, lamps, poles, benches) snap at the base and topple about it in the
	  hit direction (a falling rod: d2theta = 1.5 g / height x sin theta), crowns and lamp
	  heads attached, the base skidding a little; they land with a rebound and a thud.
	  Fling kinds (fences, crates, barrels, gate arms) fly off spinning and bounce.
	  Lamps flicker and go dark. The kind's hit sound (PropConfig.Sounds Big or Small), a dust puff and a few
	  chips on the snap; dust and leaves where a tree lands. After FallenLife they fade out.
	The respawned prop arrives from the server as a new Breakable (and NightLight lamps are
	lit by DayNightController).

	API (tests): PropController.stats() -> { indexed, active, hidden, breaks }
	             PropController.nearest(pos) -> Instance?   (closest standing prop)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PropConfig = require(Shared:WaitForChild("PropConfig"))
local PropIndex = require(Shared:WaitForChild("PropIndex"))

local PropController = {}

type Entry = PropIndex.Entry
type Anim = {
	src: Instance,
	copy: Instance,
	e: Entry,
	parts: { BasePart },
	trans: { number },
	born: number,
	fadeAt: number,
	still: boolean,
	-- Fall
	rel: CFrame?,
	rot0: CFrame?,
	dir: Vector3,
	axis: Vector3,
	theta: number,
	omega: number,
	gain: number,
	rest: number,
	bounce: number,
	slideTotal: number,
	landed: boolean,
	-- Fling
	cf: CFrame?,
	vel: Vector3,
	spin: Vector3,
	half: number,
	bounces: number,
}
type Chip = { p: BasePart, vel: Vector3, spin: Vector3, floor: number, die: number }

local player = Players.LocalPlayer
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local index = PropIndex.new()
local hidden: { [Instance]: { parent: Instance, at: number } } = {}
local anims: { Anim } = {}
local chips: { Chip } = {}
local folder: Folder
local DriveController: any = nil
local footCar: Model? = nil
local foot = { PropConfig.CarHalfWidth, PropConfig.CarHalfLength }
local breaks = 0
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function myCar(): Model?
	local car = DriveController and DriveController.getCar and DriveController.getCar()
	if car and car.Parent then
		return car
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and m.PrimaryPart then
				return m
			end
		end
	end
	return nil
end

local function camNear(pos: Vector3, dist: number): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude <= dist
end

-- Effects --------------------------------------------------------------------------------

local function holder(pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name = "PropFx"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function sound(name: string, pos: Vector3)
	local spec = PropConfig.Sounds[name]
	if not spec or not camNear(pos, PropConfig.Sounds.MaxDistance) then
		return
	end
	local h = holder(pos)
	local s = Instance.new("Sound")
	s.SoundId = spec.id
	s.Volume = spec.volume
	s.PlaybackSpeed = rng:NextNumber(spec.pitch[1], spec.pitch[2])
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = PropConfig.Sounds.MaxDistance
	s.Parent = h
	s:Play()
	Debris:AddItem(h, 4)
end

local function dust(pos: Vector3, color: Color3, count: number, size: number, speed: number)
	if not camNear(pos, 500) then
		return
	end
	local h = holder(pos)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 2.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.9, 1.6)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(70, 70)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Drag = 2.5
	e.RotSpeed = NumberRange.new(-40, 40)
	e.Rate = 0
	e.Parent = h
	e:Emit(if PHONE then math.ceil(count / 2) else count)
	Debris:AddItem(h, 2.2)
end

local function spawnChips(pos: Vector3, dir: Vector3, speed: number, color: Color3, material: Enum.Material, floor: number)
	if not camNear(pos, 300) then
		return
	end
	local n = if PHONE then math.ceil(PropConfig.Fx.Chips / 2) else PropConfig.Fx.Chips
	for _ = 1, n do
		local s = rng:NextNumber(0.25, 0.7)
		local p = Instance.new("Part")
		p.Name = "PropChip"
		p.Size = Vector3.new(s, s * rng:NextNumber(0.4, 1), s * rng:NextNumber(0.6, 1.6))
		p.CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-0.6, 0.6), rng:NextNumber(0.5, 2.5), rng:NextNumber(-0.6, 0.6)))
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		local side = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * 10
		table.insert(chips, {
			p = p,
			vel = dir * speed * rng:NextNumber(0.25, 0.55) + side + Vector3.new(0, rng:NextNumber(10, 22), 0),
			spin = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12)),
			floor = floor + s / 2,
			die = os.clock() + PropConfig.Fx.ChipLife,
		})
	end
end

-- The look of what broke (chip colour, leaf colour).
local function coreLook(copy: Instance): (Color3, Enum.Material, Color3?)
	local core: BasePart? = nil
	local leaf: Color3? = nil
	local list = if copy:IsA("BasePart") then { copy } else copy:GetDescendants()
	for _, d in list do
		if d:IsA("BasePart") then
			if d.Name == "Foliage" then
				leaf = leaf or d.Color
			elseif not core and (d.Name == "Trunk" or d.Name == "Pole" or d.Name == "Seat" or copy:IsA("BasePart")) then
				core = d
			end
		end
	end
	if core then
		return core.Color, core.Material, leaf
	end
	return Color3.fromRGB(120, 100, 80), Enum.Material.Wood, leaf
end

-- Lamps flicker and go dark (lights off, glow parts in their day look).
local function darken(copy: Instance)
	local lights: { Light } = {}
	local glows: { BasePart } = {}
	for _, d in copy:GetDescendants() do
		if d:IsA("Light") then
			table.insert(lights, d)
		elseif d:IsA("BasePart") and (d:GetAttribute("NightColor") ~= nil or d.Material == Enum.Material.Neon) then
			-- lamp lenses (SmoothPlastic since 2026-10-20, no Neon; finish.lua's NightColor)
			table.insert(glows, d)
		end
	end
	if #lights == 0 and #glows == 0 then
		return
	end
	local function set(on: boolean)
		for _, l in lights do
			l.Enabled = on
		end
		for _, g in glows do
			if on then
				g.Material = Enum.Material.SmoothPlastic -- the lit lens look; never Neon (user)
				local nc = g:GetAttribute("NightColor")
				if typeof(nc) == "Color3" then
					g.Color = nc
				end
			else
				g.Material = Enum.Material.SmoothPlastic
				local c = g:GetAttribute("DayColor")
				g.Color = if typeof(c) == "Color3" then c else Color3.fromRGB(150, 150, 146)
			end
		end
	end
	local seq = { { 0.1, false }, { 0.18, true }, { 0.3, false }, { 0.36, true }, { 0.5, false } }
	for _, step in seq do
		task.delay(step[1], function()
			if copy.Parent then
				set(step[2])
			end
		end)
	end
end

-- Falls ----------------------------------------------------------------------------------

local function strip(copy: Instance): ({ BasePart }, { number })
	local parts, trans = {}, {}
	local list = copy:GetDescendants()
	table.insert(list, copy)
	for _, d in list do
		for _, tag in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, tag)
		end
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			table.insert(parts, d)
			table.insert(trans, d.Transparency)
		elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
	return parts, trans
end

local function pivotOf(inst: Instance): CFrame
	if inst:IsA("BasePart") then
		return inst.CFrame
	end
	return (inst :: Model):GetPivot()
end

local function moveTo(a: Anim, cf: CFrame)
	if a.copy:IsA("BasePart") then
		(a.copy :: BasePart).CFrame = cf
	else
		(a.copy :: Model):PivotTo(cf)
	end
end

local function fall(e: Entry, vel: Vector3)
	local src = e.inst
	if hidden[src] or not src.Parent then
		return
	end
	local okClone, copy = pcall(function()
		return src:Clone()
	end)
	e.down = true
	hidden[src] = { parent = src.Parent :: Instance, at = os.clock() }
	src.Parent = nil
	if not okClone or not copy then
		return
	end
	local parts, trans = strip(copy)
	copy.Parent = folder
	breaks += 1
	local v = flat(vel)
	local speed = v.Magnitude
	local dir = if speed > 0.1 then v.Unit else Vector3.xAxis
	local spec = e.spec
	local now = os.clock()
	local a: Anim = {
		src = src, copy = copy, e = e, parts = parts, trans = trans, born = now,
		fadeAt = now + PropConfig.FallenLife, still = false,
		dir = dir, axis = Vector3.yAxis:Cross(dir).Unit, theta = 0.02, omega = 0, gain = 0,
		rest = math.rad(spec.Rest or 88), bounce = spec.Bounce or 0.2,
		slideTotal = (spec.Slide or 0) * speed / 100, landed = false,
		vel = Vector3.zero, spin = Vector3.zero, half = 0.5, bounces = 0,
	}
	if e.fling then
		a.cf = pivotOf(copy)
		local side = dir:Cross(Vector3.yAxis) * rng:NextNumber(-4, 4)
		a.vel = dir * speed * (spec.Throw or 1) + side + Vector3.new(0, spec.Lift or 18, 0)
		a.spin = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit * rng:NextNumber(5, 11)
		local size = if copy:IsA("BasePart") then copy.Size else (copy :: Model):GetExtentsSize()
		a.half = math.min(size.X, size.Y, size.Z) / 2
	else
		local cf0 = pivotOf(copy)
		local rot0 = cf0 - cf0.Position
		local pivot0 = CFrame.new(e.base) * rot0
		a.rot0 = rot0
		a.rel = pivot0:ToObjectSpace(cf0)
		local L = math.max(e.height, 2)
		a.gain = 1.5 * workspace.Gravity / L
		a.omega = math.clamp((spec.Push or 0.5) * speed / L, 0.6, 9)
	end
	table.insert(anims, a)
	-- snap: crack, dust and chips at the base; lamps go dark
	local color, material, _ = coreLook(copy)
	local at = e.base + Vector3.new(0, 1, 0)
	sound(if spec.Size == "Big" then "Big" else "Small", at)
	dust(at, PropConfig.Fx.Dust, PropConfig.Fx.DustCount, 2.2, 10)
	spawnChips(at, dir, speed, color, material, e.base.Y)
	darken(copy)
	-- too many lying around: the oldest fade early
	local live = 0
	for i = #anims, 1, -1 do
		live += 1
		if live > PropConfig.MaxActive and anims[i].fadeAt > now then
			anims[i].fadeAt = now
		end
	end
end

local function landFx(a: Anim)
	local e = a.e
	local tip = e.base + a.dir * (a.slideTotal + e.height * 0.65)
	if e.spec.Thud then
		sound("Thud", tip)
	end
	local _, _, leaf = coreLook(a.copy)
	dust(tip, PropConfig.Fx.Dust, math.floor(PropConfig.Fx.DustCount * 1.4), 3, 14)
	if e.spec.Leaves and leaf then
		dust(tip + Vector3.new(0, 2, 0), leaf, PropConfig.Fx.DustCount, 1.2, 18)
	end
end

local function stepFall(a: Anim, t: number, dt: number)
	if not a.still then
		a.omega += a.gain * math.sin(a.theta) * dt
		a.theta += a.omega * dt
		if a.theta >= a.rest then
			a.theta = a.rest
			if not a.landed then
				a.landed = true
				a.omega = -math.abs(a.omega) * a.bounce
				landFx(a)
			else
				a.omega = 0
				a.still = t > 0.4
			end
		end
	end
	local slid = a.slideTotal * (1 - math.exp(-4 * t))
	local hinge = CFrame.new(a.e.base + a.dir * slid) * CFrame.fromAxisAngle(a.axis, a.theta) * (a.rot0 :: CFrame)
	moveTo(a, hinge * (a.rel :: CFrame))
end

local function stepFling(a: Anim, t: number, dt: number)
	if a.still then
		return
	end
	local cf = a.cf :: CFrame
	a.vel += Vector3.new(0, -workspace.Gravity, 0) * dt
	local pos = cf.Position + a.vel * dt
	local w = a.spin.Magnitude
	local rot = cf - cf.Position
	if w > 0.01 then
		rot = CFrame.fromAxisAngle(a.spin.Unit, w * dt) * rot
	end
	if a.vel.Y < 0 then
		local hit = workspace:Raycast(pos + Vector3.new(0, a.half + 2, 0), Vector3.new(0, -(a.half * 2 + 4), 0), groundParams)
		if hit and pos.Y - a.half <= hit.Position.Y then
			pos = Vector3.new(pos.X, hit.Position.Y + a.half, pos.Z)
			a.vel = Vector3.new(a.vel.X * 0.55, -a.vel.Y * 0.3, a.vel.Z * 0.55)
			a.spin *= 0.55
			a.bounces += 1
			if a.bounces >= 3 or a.vel.Magnitude < 4 then
				a.still = true
			end
		end
	end
	if t > 6 then
		a.still = true
	end
	a.cf = CFrame.new(pos) * rot
	moveTo(a, a.cf :: CFrame)
end

local function step(dt: number)
	dt = math.min(dt, 1 / 20)
	local now = os.clock()
	for i = #anims, 1, -1 do
		local a = anims[i]
		if not a.copy.Parent then
			table.remove(anims, i)
			continue
		end
		local t = now - a.born
		if a.e.fling then
			stepFling(a, t, dt)
		else
			stepFall(a, t, dt)
		end
		if now >= a.fadeAt then
			local k = math.clamp((now - a.fadeAt) / PropConfig.FadeTime, 0, 1)
			for j, p in a.parts do
				p.Transparency = a.trans[j] + (1 - a.trans[j]) * k
			end
			if k >= 1 then
				a.copy:Destroy()
				table.remove(anims, i)
			end
		end
	end
	for i = #chips, 1, -1 do
		local c = chips[i]
		if now >= c.die or not c.p.Parent then
			c.p:Destroy()
			table.remove(chips, i)
			continue
		end
		c.vel += Vector3.new(0, -workspace.Gravity * 0.6, 0) * dt
		local pos = c.p.Position + c.vel * dt
		if pos.Y < c.floor then
			pos = Vector3.new(pos.X, c.floor, pos.Z)
			c.vel = Vector3.new(c.vel.X * 0.5, math.abs(c.vel.Y) * 0.25, c.vel.Z * 0.5)
			c.spin *= 0.5
		end
		c.p.CFrame = CFrame.new(pos) * CFrame.Angles(c.spin.X * dt, c.spin.Y * dt, c.spin.Z * dt) * (c.p.CFrame - c.p.Position)
		c.p.Transparency = math.clamp((now - (c.die - 0.4)) / 0.4, 0, 1)
	end
end

-- Own car hits ----------------------------------------------------------------------------

-- Camera shake: a few frames of jitter layered on the driving camera after it has been
-- placed (CameraController renders at Camera+1 and only writes the CFrame, so the offset
-- never accumulates). Bound only while shaking.
local shakeUntil, shakeAmp, shaking = 0, 0, false
local function shakeStep()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	if now >= shakeUntil or not cam then
		RunService:UnbindFromRenderStep("RoadsterPropShake")
		shaking = false
		return
	end
	local a = shakeAmp * (shakeUntil - now) / PropConfig.Bump.ShakeTime
	cam.CFrame = cam.CFrame
		* CFrame.new(rng:NextNumber(-a, a), rng:NextNumber(-a, a) * 0.7, 0)
		* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-2, 2) * a))
end

local function shake(amp: number)
	local now = os.clock()
	local left = math.max(0, shakeUntil - now) / PropConfig.Bump.ShakeTime
	shakeAmp = math.max(shakeAmp * left, amp)
	shakeUntil = now + PropConfig.Bump.ShakeTime
	if not shaking then
		shaking = true
		RunService:BindToRenderStep("RoadsterPropShake", Enum.RenderPriority.Camera.Value + 2, shakeStep)
	end
end

-- The jolt of a breaking hit on the car we drive: SpeedLoss on every assembly of the rig,
-- plus (chassis only, so the suspension takes it) a hop, a nudge away from the prop and a
-- little nose-up pitch; all scaled down to fit `room` (studs/s left this frame). Returns
-- the size of the velocity change.
local function bump(car: Model, ch: BasePart, fwd: Vector3, speed: number, e: Entry, lateral: Vector3, room: number): number
	local B = PropConfig.Bump
	local spec = e.spec
	local k = spec.Bump or 0.5
	local loss = math.min(speed * (spec.SpeedLoss or 0), spec.MaxLoss or 0)
	local up = B.Up * k
	local side = B.Side * k
	local total = math.sqrt(loss * loss + up * up + side * side)
	local f = if total > room then math.max(room, 0) / total else 1
	loss, up, side = loss * f, up * f, side * f
	local cut = fwd * loss
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.AssemblyRootPart == d and not d.Anchored then
			d.AssemblyLinearVelocity -= cut
		end
	end
	local away = if lateral.Magnitude > 0.05 then -lateral.Unit else Vector3.zero
	ch.AssemblyLinearVelocity += Vector3.new(0, up, 0) + away * side
	ch.AssemblyAngularVelocity += ch.CFrame.RightVector * (B.Pitch * k * f)
	shake(B.Shake * k)
	return total * f
end

local function detect()
	local car = myCar()
	local ch = car and car.PrimaryPart
	if not car or not ch then
		return
	end
	if car ~= footCar then
		footCar = car
		local hw, hl = PropIndex.footprint(car)
		foot = { hw, hl }
	end
	local vel = ch.AssemblyLinearVelocity
	local probe = vel
	-- off the ground (a jump, FLY): a tree's leaves count too, not only its trunk and branches (PropIndex crown)
	local sim = DriveController and DriveController.sim and DriveController.sim()
	local air = sim ~= nil and (tonumber(sim.height) or 0) >= PropConfig.Crown.AirMin
	local hits = index:query(ch.CFrame, vel, foot[1], foot[2], PropConfig.Lookahead, PropConfig.MinSpeed, PropConfig.FlingMinSpeed, air)
	local boosting = false
	if #hits == 0 and flat(vel).Magnitude < PropConfig.MinSpeed then
		-- BOOST breaks a prop at any speed (PropConfig.Boost); a car pushing against one barely moves,
		-- so the test is swept Boost.Reach studs along the nose instead
		local st = DriveController and DriveController.state and DriveController.state()
		boosting = st ~= nil and st.boostActive == true
		local nose = flat(ch.CFrame.LookVector)
		if boosting and nose.Magnitude > 0.1 then
			probe = nose.Unit * (PropConfig.Boost.Reach / PropConfig.Lookahead)
			hits = index:query(ch.CFrame, probe, foot[1], foot[2], PropConfig.Lookahead, 0, 0, air)
		end
	end
	if #hits == 0 then
		return
	end
	local v = flat(vel)
	local speed = v.Magnitude
	local fwd = if boosting then probe.Unit else v.Unit
	local throw = if boosting then math.max(speed, PropConfig.Boost.Speed) else speed
	local used = 0
	for _, e in hits do
		-- fall along the car's path, leaning toward the side of the car it stood on
		local off = flat(e.base - ch.Position)
		local lateral = off - fwd * off:Dot(fwd)
		local dir = fwd
		if lateral.Magnitude > 0.05 then
			local lean = math.clamp(lateral.Magnitude / (foot[1] + e.radius), 0, 1) * 0.35
			dir = (fwd + lateral.Unit * lean).Unit
		end
		local fallVel = dir * throw
		local inst = e.inst
		fall(e, fallVel)
		used += bump(car, ch, fwd, speed, e, lateral, PropConfig.Bump.MaxFrameDv - used)
		Net.send("BreakProp", inst, fallVel)
	end
end

local function restore(inst: Instance)
	local h = hidden[inst]
	if not h then
		return
	end
	hidden[inst] = nil
	for i = #anims, 1, -1 do
		if anims[i].src == inst then
			anims[i].copy:Destroy()
			table.remove(anims, i)
		end
	end
	if h.parent.Parent then
		inst.Parent = h.parent
	end
	local e = index:get(inst)
	if e then
		e.down = false
	end
end

function PropController.stats()
	local n = 0
	for _ in hidden do
		n += 1
	end
	return { indexed = index.count, active = #anims, hidden = n, breaks = breaks }
end

function PropController.nearest(pos: Vector3): Instance?
	local best, bestD = nil, math.huge
	for inst, e in index.byInst do
		if not e.down and inst.Parent then
			local d = flat(e.base - pos).Magnitude
			if d < bestD then
				best, bestD = inst, d
			end
		end
	end
	return best
end

function PropController:Init()
	local f = workspace:FindFirstChild("LocalProps")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalProps"
		f.Parent = workspace
	end
	folder = f :: Folder
	local exclude = { folder }
	for _, n in { "Cars", "LocalTraffic", "LocalEffects" } do
		local x = workspace:FindFirstChild(n)
		if x then
			table.insert(exclude, x)
		end
	end
	groundParams.FilterDescendantsInstances = exclude
end

function PropController:Start()
	local ok, dc = pcall(function()
		return require(script.Parent:WaitForChild("DriveController", 10) :: ModuleScript)
	end)
	DriveController = if ok then dc else nil

	-- fetch the hit sounds now so the first crash is not silent while it loads
	task.spawn(function()
		local list = {}
		for _, spec in PropConfig.Sounds do
			if type(spec) == "table" then
				local s = Instance.new("Sound")
				s.SoundId = spec.id
				table.insert(list, s)
			end
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)

	for _, inst in CollectionService:GetTagged(PropConfig.Tag) do
		index:add(inst)
	end
	CollectionService:GetInstanceAddedSignal(PropConfig.Tag):Connect(function(inst)
		index:add(inst)
	end)
	CollectionService:GetInstanceRemovedSignal(PropConfig.Tag):Connect(function(inst)
		if not hidden[inst] then
			index:remove(inst) -- streamed out or removed by the server
		end
	end)

	Net.listen("PropFall", function(inst: Instance?, vel: Vector3)
		if not inst or typeof(vel) ~= "Vector3" or hidden[inst] then
			return
		end
		local e = index:get(inst) or index:add(inst)
		if e and not e.down then
			fall(e, vel)
		end
	end)
	Net.listen("PropDenied", function(inst: Instance?)
		if inst then
			restore(inst)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local okDetect, err = pcall(detect)
		if not okDetect then
			warn("[PropController]", err)
		end
		local okStep, err2 = pcall(step, dt)
		if not okStep then
			warn("[PropController] fall", err2)
		end
	end)

	-- the server did not deny within a few seconds: the hidden original is gone for good
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for inst, h in hidden do
				if now - h.at > 6 then
					hidden[inst] = nil
					index:remove(inst)
				end
			end
		end
	end)
end

return PropController
