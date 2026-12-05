--!nonstrict
-- AChassis/Tires (every client, every A-Chassis car nearby): tyre effects, first ported from
-- DP VEXA Chassis' A-Chassis Tires plugin (per-wheel slip "stress" -> marks, smoke, screech)
-- and rebuilt in the 2026-10-20 "feel" pass (numbers in Shared/CarFeelConfig: Skids and
-- Surfaces):
--   * skid marks are flat segments laid on the hit surface along its normal (they follow
--     slopes and ramps, sit CarFeelConfig.Skids.Lift above it so they never z-fight), dark
--     rubber on hard surfaces and darker ruts on grass / dirt / sand / snow, fading out over
--     Skids.Lifetime; one pool for the whole client, capped (fewer on phones), oldest reused;
--   * marks for drifts and handbrake slides (lateral slip), burnouts and hard launches
--     (wheelspin), hard braking (the car's deceleration, since ABS keeps the wheels turning)
--     and landings (a short stamp + a small puff);
--   * tyre smoke only where it belongs (2026-10-20 late, user: "smoke for car needs to only happen
--     when doing donuts ... not as extreme initially"; CarFeelConfig.Skids.Smoke): none for normal
--     driving, cornering or braking; a light wisp that builds with sustained heavy slip (hard
--     launch, long drift, handbrake slide); full thick smoke only for donuts / burnouts (heavy
--     wheelspin or spinning in place at low ground speed for more than DonutAfter s), building
--     up the longer it lasts; every rate ramps in and is capped;
--   * per surface: tyre smoke colour, dust clouds (dirt / sand), grass and dirt clods, water
--     splashes, the slide sound (asphalt screech only on hard surfaces; grass / gravel scrub
--     elsewhere) and the rolling sound per car (tyre hum, gravel crunch, plank rumble);
--   * t.rumble: the surface's camera rumble at the current speed (TireFxController passes the
--     own car's to CarShakeController).
-- It runs locally on every client from the replicated wheel physics (no remotes, nothing for
-- the server to trust); grip itself is AChassis/Drive's job on the owning client.
--
-- API: Tires.new(model, own?) -> t? ; Tires.step(t, dt) ; Tires.destroy(t) ; Tires.stats()

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarFeelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarFeelConfig"))
local VfxTextures = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VfxTextures"))
local WheelRay = require(script.Parent:WaitForChild("WheelRay"))
local SK = CarFeelConfig.Skids
local SURF = CarFeelConfig.Surfaces

local Tires = {}

-- textures: the Codex set (Shared/VfxTextures) once uploaded, the built-in / DP VEXA ones until then
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local MARK_TEXTURE = VfxTextures.get("SkidMark", "rbxassetid://14987871952") -- DP VEXA's skid texture: grainy rubber, soft edges across its width
local MARK_LAYERS = 2
local SPARK_TEXTURE = VfxTextures.get("Spark", "rbxasset://textures/particles/sparkles_main.dds")
local CLOD_TEXTURE = VfxTextures.get("DirtClod", SMOKE_TEXTURE)
local GRASS_TEXTURE = VfxTextures.get("GrassBits", CLOD_TEXTURE)
local SCRAPE_DIST = 1.08 -- chassis centre this close to a hard surface (the floor is 0.95 below it) at speed = sparks -- stacked decals give the density (the texture alone is faint)
local ROLL_RANGE = 110 -- other cars' rolling sound beyond this is skipped

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
params.RespectCanCollide = true
local filterA, filterB, filterC -- what params' filter holds now (rebuilt only when one changes)

-- Particle rates are written only when they move (2026-10-25 perf pass: 12 writes a frame per
-- car were ~2.3 ms per second in Studio); a rate under 0.05 a second is off.
local function setRate(rec, key: string, e: ParticleEmitter, v: number)
	if v < 0.05 then
		v = 0
	end
	local last = rec[key]
	if last == nil or math.abs(v - last) > 0.02 then
		e.Rate = v
		rec[key] = v
	end
end

---------------------------------------------------------------------------------------------
-- Mark pool (shared by every car on this client)
---------------------------------------------------------------------------------------------
local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local CAP = if phone then SK.MaxMarksPhone else SK.MaxMarks
local pool: { { part: BasePart, decals: { Decal }, born: number, base: number, live: boolean, faded: number } } = {}
local nextIndex = 1
local folder: Folder? = nil
local lastFade = 0
local PARK = CFrame.new(0, -5e4, 0)
local stats = { placed = 0, live = 0 }

local function markFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "_TyreMarks"
	f.Parent = workspace
	folder = f
	return f
end

local function newMarkPart(): BasePart
	local p = Instance.new("Part")
	p.Name = "TyreMark"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Reflectance = 0
	p.Size = Vector3.new(0.8, 0.02, 1)
	p.Transparency = 1 -- the decals are the mark: grain + soft edges, no hard part outline
	p.CFrame = PARK
	p.Parent = markFolder()
	return p
end

local function markDecals(p: BasePart): { Decal }
	local list = {}
	for i = 1, MARK_LAYERS do
		local d = Instance.new("Decal")
		d.Name = "Rubber" .. i
		d.Face = Enum.NormalId.Top
		d.Texture = MARK_TEXTURE
		d.Transparency = 1
		d.ZIndex = 1
		d.Parent = p
		table.insert(list, d)
	end
	return list
end

local function setMarkLook(e, color: Color3?, transparency: number)
	for _, d in e.decals do
		if color then
			d.Color3 = color
		end
		d.Transparency = transparency
	end
end

-- Lay one segment from p0 to p1 on a surface with normal n.
local function placeMark(p0: Vector3, p1: Vector3, n: Vector3, width: number, color: Color3, transparency: number)
	local along = p1 - p0
	along -= n * along:Dot(n)
	local len = along.Magnitude
	if len < 0.05 then
		return
	end
	local entry = pool[nextIndex]
	if not entry then
		local part = newMarkPart()
		entry = { part = part, decals = markDecals(part), born = 0, base = 1, live = false, faded = 0 }
		pool[nextIndex] = entry
	end
	nextIndex = nextIndex % CAP + 1
	local part = entry.part
	if not part.Parent then
		part.Parent = markFolder()
	end
	local mid = (p0 + p1) / 2 + n * SK.Lift
	part.Size = Vector3.new(width, 0.02, len + 0.12)
	part.CFrame = CFrame.lookAt(mid, mid + along, n)
	setMarkLook(entry, color, transparency)
	entry.born = os.clock()
	entry.base = transparency
	entry.live = true
	entry.faded = transparency
	stats.placed += 1
end

-- Fade pass: only marks in their last FadeShare of life are touched.
local function fadeMarks(now: number)
	if now - lastFade < 1 / SK.UpdateRate then
		return
	end
	lastFade = now
	local life = SK.Lifetime
	local fadeFrom = life * (1 - SK.FadeShare)
	local live = 0
	for _, e in pool do
		if e.live then
			local age = now - e.born
			if age >= life then
				e.live = false
				setMarkLook(e, nil, 1)
				e.part.CFrame = PARK
			else
				live += 1
				if age > fadeFrom then
					local k = (age - fadeFrom) / (life - fadeFrom)
					local t = e.base + (1 - e.base) * k
					if t - e.faded > 0.02 then
						e.faded = t
						setMarkLook(e, nil, t)
					end
				end
			end
		end
	end
	stats.live = live
end

---------------------------------------------------------------------------------------------
-- Per car
---------------------------------------------------------------------------------------------
local function emitter(parent: Instance, name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = SMOKE_TEXTURE
	e.Rate = 0
	e.Enabled = true
	e.LightInfluence = 0.85
	e.Parent = parent
	return e
end

local function makeWheel(wheel: BasePart)
	local arm = wheel:FindFirstChild("Arm")
	if not arm then
		return nil
	end
	local r = wheel.Size.Y / 2
	local w = wheel.Size.X
	local made = {}
	local contact = Instance.new("Attachment")
	contact.Name = "#TireContact"
	contact.Position = Vector3.new(0, -r + 0.1, 0)
	contact.Parent = arm
	table.insert(made, contact)
	-- tyre smoke (drifts, burnouts) and dust (dirt / sand)
	local smoke = emitter(contact, "#TireSmoke")
	smoke.Texture = VfxTextures.get("TyreSmoke", SMOKE_TEXTURE)
	smoke.Lifetime = NumberRange.new(1.2, 2.2)
	smoke.Speed = NumberRange.new(1.5, 4)
	smoke.SpreadAngle = Vector2.new(35, 35)
	-- (was 1.3 → 7.5; user: "smokes not bad but a little too big")
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 4.6) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.3, 0.68), NumberSequenceKeypoint.new(1, 1) })
	smoke.Acceleration = Vector3.new(0, 3, 0)
	smoke.Drag = 1.6
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.VelocityInheritance = 0.15
	-- clods: grass / dirt bits thrown up behind the tyre
	local clods = emitter(contact, "#TireClods")
	clods.Texture = CLOD_TEXTURE
	clods.Lifetime = NumberRange.new(0.35, 0.7)
	clods.Speed = NumberRange.new(7, 14)
	clods.SpreadAngle = Vector2.new(28, 28)
	clods.EmissionDirection = Enum.NormalId.Top
	clods.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(1, 0.12) })
	clods.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
	clods.Acceleration = Vector3.new(0, -55, 0)
	clods.Drag = 0.6
	clods.Rotation = NumberRange.new(0, 360)
	clods.VelocityInheritance = 0.25
	-- splash: a white spray in shallow water
	local splash = emitter(contact, "#TireSplash")
	splash.Texture = VfxTextures.get("WaterSpray", SMOKE_TEXTURE)
	splash.Lifetime = NumberRange.new(0.4, 0.8)
	splash.Speed = NumberRange.new(6, 12)
	splash.SpreadAngle = Vector2.new(40, 40)
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.6) })
	splash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	splash.Color = ColorSequence.new(Color3.fromRGB(225, 238, 245))
	splash.Acceleration = Vector3.new(0, -40, 0)
	splash.VelocityInheritance = 0.3
	for _, e in { smoke, clods, splash } do
		table.insert(made, e)
	end
	local slide = Instance.new("Sound")
	slide.Name = "#Screech"
	slide.Looped = true
	slide.Volume = 0
	slide.RollOffMode = Enum.RollOffMode.InverseTapered
	slide.RollOffMinDistance = 12
	slide.RollOffMaxDistance = 260
	slide.Parent = arm
	table.insert(made, slide)
	return {
		wheel = wheel,
		arm = arm,
		r = r,
		width = w * SK.Width,
		smoke = smoke,
		clods = clods,
		splash = splash,
		slide = slide,
		slideId = "",
		surface = "road",
		stress = 0,
		hold = 0, -- seconds of forced marking left (landings)
		last = nil :: Vector3?,
		air = false,
		vy = 0,
		made = made,
	}
end

function Tires.new(model: Model, own: boolean?)
	local wf = model:FindFirstChild("Wheels")
	if not wf then
		return nil
	end
	local t = { model = model, own = own == true, wheels = {}, prevVel = nil, decel = 0, rumble = 0, surface = "road" }
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = wf:FindFirstChild(n)
		if w and w:IsA("BasePart") then
			local rec = makeWheel(w)
			if rec then
				table.insert(t.wheels, rec)
			end
		end
	end
	local ch = model.PrimaryPart
	if ch then
		local roll = Instance.new("Sound")
		roll.Name = "#TyreRoll"
		roll.Looped = true
		roll.Volume = 0
		roll.RollOffMode = Enum.RollOffMode.InverseTapered
		roll.RollOffMinDistance = 10
		roll.RollOffMaxDistance = if own then 80 else ROLL_RANGE
		roll.Parent = ch
		t.roll = roll
		t.rollId = ""
		-- sparks: the floor scraping the ground, hard landings
		local under = Instance.new("Attachment")
		under.Name = "#UnderSparks"
		under.Position = Vector3.new(0, -0.8, 0)
		under.Parent = ch
		local sp = Instance.new("ParticleEmitter")
		sp.Name = "#Sparks"
		sp.Texture = SPARK_TEXTURE
		sp.Rate = 0
		sp.Lifetime = NumberRange.new(0.15, 0.4)
		sp.Speed = NumberRange.new(14, 26)
		sp.SpreadAngle = Vector2.new(55, 20)
		sp.EmissionDirection = Enum.NormalId.Back
		sp.Size = NumberSequence.new(0.22, 0.04)
		sp.Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), Color3.fromRGB(255, 140, 50))
		sp.LightEmission = 1
		sp.LightInfluence = 0
		sp.Acceleration = Vector3.new(0, -60, 0)
		sp.Shape = Enum.ParticleEmitterShape.Box
		sp.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		sp.Parent = under
		t.sparks = sp
		t.under = under
	end
	return t
end

local function setSound(s: Sound, id: string?)
	if s.SoundId ~= (id or "") then
		s.SoundId = id or ""
		if s.IsPlaying then
			s:Stop()
		end
	end
end

function Tires.step(t, dt: number)
	local now = os.clock()
	fadeMarks(now)
	local model = t.model
	local ch = model.PrimaryPart
	if not ch or not ch.Parent then
		return
	end
	local fa, fb, fc = model.Parent or model, workspace.CurrentCamera, markFolder()
	if fa ~= filterA or fb ~= filterB or fc ~= filterC then
		filterA, filterB, filterC = fa, fb, fc
		params.FilterDescendantsInstances = { fa, fb, fc }
	end
	-- car-level: deceleration along the nose (hard braking marks the road even with ABS)
	local vel = ch.AssemblyLinearVelocity
	local fwd = ch.CFrame.LookVector
	local chUp = ch.CFrame.UpVector
	if t.prevVel and dt > 0 then
		local a = -((vel - t.prevVel):Dot(fwd)) / dt * math.sign(vel:Dot(fwd))
		t.decel += (a - t.decel) * math.clamp(dt * 8, 0, 1)
	end
	t.prevVel = vel
	local speed = vel.Magnitude
	-- donut / burnout: heavy wheelspin, or spinning round, at a low ground speed
	local SM = SK.Smoke
	local yawRate = math.abs(ch.AssemblyAngularVelocity:Dot(ch.CFrame.UpVector))
	local maxSlip, maxLat = 0, 0
	for _, w in t.wheels do
		maxSlip = math.max(maxSlip, w.lastSlip or 0)
		maxLat = math.max(maxLat, w.lastLat or 0)
	end
	local donut = (speed < SM.BurnoutSpeed and maxSlip > SM.DonutSlip) or (speed < SM.DonutSpeed and yawRate > SM.DonutYaw and maxLat > SM.YawLat)
	-- a hard launch from a stop: one short wisp from the rear tyres
	if speed < 2 then
		t.launchArmed = true
	elseif t.launchArmed and speed < 20 and -t.decel > SM.LaunchAccel then
		t.launchArmed = false
		t.launchPuff = true
	elseif speed >= 20 then
		t.launchArmed = false
	end
	t.donutTime = if donut then (t.donutTime or 0) + dt else math.max(0, (t.donutTime or 0) - dt)
	local donutK = math.clamp((t.donutTime - SM.DonutAfter) / SM.DonutBuild, 0, 1)
	-- cornering smoke: a faint wisp in a fast turn, more in a really sharp one
	local turnWant = 0
	if speed > SM.TurnMinSpeed then
		local load = speed * yawRate
		turnWant = math.clamp((load - SM.TurnAccel) / (SM.TurnFull - SM.TurnAccel), 0, 1) * SM.TurnRate
			+ math.clamp((load - SM.SharpAccel) / (SM.SharpFull - SM.SharpAccel), 0, 1) * (SM.SharpRate - SM.TurnRate)
	end
	local braking = t.decel > SK.BrakeDecel and speed > 12
	local counts = {}
	local grounded = 0
	for _, w in t.wheels do
		local wheel, arm = w.wheel, w.arm
		if not wheel.Parent then
			continue
		end
		local acf = arm.CFrame
		local axis = acf.RightVector
		local wv = wheel.AssemblyLinearVelocity
		local rot = math.abs(wheel.AssemblyAngularVelocity:Dot(axis))
		local along = math.abs(wv:Dot(acf.LookVector))
		local lat = math.abs(wv:Dot(axis))
		local slip = math.abs(rot * w.r - along)
		w.lastSlip = slip
		w.lastLat = lat
		if t.launchPuff and string.sub(wheel.Name, 1, 1) == "R" then
			w.smoke:Emit(SM.LaunchPuff)
		end
		-- sustained heavy slip (wheelspin or a slide) builds the light smoke
		local heavy = slip > SM.HeavySlip or lat > SM.HeavySlip
		w.heat = if heavy then (w.heat or 0) + dt else math.max(0, (w.heat or 0) - dt * 2)
		-- the ground ray along the chassis' up axis and as far as Drive's (Shared/AChassis/WheelRay:
		-- Drive reuses it before the next physics step); a hit past this tyre's own 0.6 is a miss
		local res = WheelRay.cast(wheel, chUp, w.r + WheelRay.Reach, params)
		if res and res.Distance > w.r + 0.6 then
			res = nil
		end
		local target = 0
		local surf = SURF[w.surface] or SURF.road
		if res then
			grounded += 1
			local key = CarFeelConfig.surfaceOf(res)
			if key ~= w.surface then
				w.surface = key
				surf = SURF[key] or SURF.road
				w.smoke.Color = ColorSequence.new(surf.Smoke or Color3.fromRGB(230, 230, 232))
				w.clods.Texture = if key == "grass" then GRASS_TEXTURE else CLOD_TEXTURE
				if surf.Debris then
					w.clods.Color = ColorSequence.new(surf.Debris[1], surf.Debris[2])
				elseif surf.MarkColor then
					w.clods.Color = ColorSequence.new(surf.MarkColor)
				end
			end
			counts[key] = (counts[key] or 0) + 1
			target = math.clamp(slip / 22 + math.max(0, lat - 5) / 26, 0, 1)
			if braking then
				target = math.max(target, math.clamp((t.decel - SK.BrakeDecel) / 60 + 0.3, 0.3, 0.7))
			end
			-- landing: was in the air, came down hard
			if w.air and w.vy < -SK.LandSpeed then
				w.hold = 0.18
				w.smoke:Emit(2)
				if w.vy < -SK.LandSpeed * 1.4 and t.sparks and surf.Marks == "rubber" then
					t.sparks:Emit(10)
				end
			end
			w.air = false
		else
			w.air = true
		end
		w.vy = wv.Y
		if w.hold > 0 then
			w.hold -= dt
			target = math.max(target, 0.75)
		end
		-- stress rises and falls at a fixed rate (the original's 0.05 per 1/60 s)
		local step = 3 * dt
		w.stress = if target > w.stress then math.min(target, w.stress + step * 2) else math.max(target, w.stress - step)
		local s = math.clamp(w.stress - 0.05, 0, 1)
		local moving = wv.Magnitude > 4 and res ~= nil
		-- marks
		if moving and s > 0.12 and surf.Marks and res then
			local p = res.Position
			local segLen = SK.SegmentMin + wv.Magnitude * SK.SegmentPerSpeed
			if not w.last then
				w.last = p
			elseif (p - w.last).Magnitude >= segLen then
				if (p - w.last).Magnitude < segLen * 4 then
					local color = if surf.Marks == "rubber" then (surf.MarkColor or SK.Color) else (surf.MarkColor or SK.Color)
					local tr = SK.Opacity[2] + (SK.Opacity[1] - SK.Opacity[2]) * math.clamp((s - 0.12) / 0.6, 0, 1)
					placeMark(w.last, p, res.Normal, w.width, color, tr)
				end
				w.last = p
			end
		else
			w.last = nil
		end
		-- particles (x the settings' particle level)
		local onSurf = res ~= nil
		local pk = tonumber(Players.LocalPlayer and Players.LocalPlayer:GetAttribute("SettingParticles")) or 1
		local want = 0
		if onSurf and surf.Smoke then
			if surf.Dust then
				-- dirt / sand: dust from slides, only a little when just cruising
				want = (s ^ 2.2) * 40 + math.clamp(speed / 120, 0, 1) * 5
			else
				local light = math.clamp((w.heat - SM.LightAfter) / SM.LightBuild, 0, 1) * SM.LightRate
				local turn = turnWant * (if string.sub(wheel.Name, 1, 1) == "R" then 1 else 0.5)
				want = math.max(light, turn, donutK * SM.DonutRate)
			end
		end
		want = math.min(want, SM.MaxRate)
		w.smokeRate = (w.smokeRate or 0) + (want - (w.smokeRate or 0)) * math.clamp(dt * SM.Ramp, 0, 1)
		setRate(w, "rateSmoke", w.smoke, pk * w.smokeRate)
		setRate(w, "rateClods", w.clods, pk * (if onSurf and (surf.Debris or surf.Dust) then (s * 50 + math.clamp(speed / 100, 0, 1) * 14) else 0))
		setRate(w, "rateSplash", w.splash, pk * (if onSurf and surf.Splash then math.clamp(speed / 40, 0, 1) * 40 else 0))
		-- slide sound: the surface's own (asphalt screech only on hard ground)
		local snd = w.slide
		setSound(snd, surf.Slide)
		local vol = if onSurf and surf.Slide then (s ^ 2) * (surf.SlideVolume or 1) else 0
		if vol > 0.02 then
			if not snd.IsPlaying then
				snd.TimePosition = math.random() * math.max(snd.TimeLength, 0.1)
				snd:Play()
			end
			snd.Volume = vol
			snd.PlaybackSpeed = (surf.RollPitchSlide or 1) * (1.6 - 0.5 * s) * (if surf.Slide == SURF.road.Slide then 1 else 0.7)
		elseif snd.IsPlaying then
			snd:Stop()
		end
	end
	t.launchPuff = false
	-- floor scraping: the chassis bottom almost on a hard surface at speed
	if t.sparks then
		local scrape = false
		if speed > 25 then -- (no sparks slower: no ray either)
			local res = workspace:Raycast(ch.Position, -chUp * 3, params)
			scrape = res ~= nil and res.Distance < SCRAPE_DIST and (SURF[CarFeelConfig.surfaceOf(res)] or SURF.road).Marks == "rubber"
		end
		setRate(t, "rateSparks", t.sparks, if scrape then 70 else 0)
	end
	-- the majority surface: rolling sound and camera rumble
	local best, bestN = t.surface, 0
	for k, n in counts do
		if n > bestN then
			best, bestN = k, n
		end
	end
	t.surface = best
	local surf = SURF[best] or SURF.road
	local k = math.clamp(speed / 120, 0, 1.2)
	t.rumble = if grounded > 0 then (surf.Rumble or 0) * math.clamp(speed / CarFeelConfig.Shake.RumbleSpeed, 0, 1) else 0
	local roll = t.roll
	if roll then
		setSound(roll, surf.Roll)
		local cam = workspace.CurrentCamera
		local near = t.own or (cam and (ch.Position - cam.CFrame.Position).Magnitude < ROLL_RANGE)
		local vol = if near and grounded > 0 and surf.Roll then (surf.RollVolume or 0.4) * math.min(k, 1.1) ^ 1.6 * (if t.own then 1 else 0.6) else 0
		if vol > 0.01 then
			if not roll.IsPlaying then
				roll.TimePosition = math.random() * math.max(roll.TimeLength, 0.1)
				roll:Play()
			end
			roll.Volume = vol
			roll.PlaybackSpeed = (surf.RollPitch or 1) * (0.8 + 0.45 * math.min(k, 1.2))
		elseif roll.IsPlaying then
			roll:Stop()
		end
	end
end

function Tires.destroy(t)
	for _, w in t.wheels do
		for _, i in w.made do
			i:Destroy()
		end
	end
	if t.roll then
		t.roll:Destroy()
		t.roll = nil
	end
	if t.under then
		t.under:Destroy()
		t.under, t.sparks = nil, nil
	end
	t.wheels = {}
end

-- Keeps marks fading while no car is near (TireFxController calls it every frame).
function Tires.tick()
	fadeMarks(os.clock())
end

function Tires.stats()
	return { placed = stats.placed, live = stats.live, pool = #pool, cap = CAP }
end

local _ = Players
return Tires
