-- KitCar: the bodies built from a template model (future cars, 2026-11-21, user: "for the futuristic car, we need to do a combination of
-- making new ones in roblox referencing images, using toolbox ones i give you ... and then also i have 1 meshy one that I want you to
-- setup"). Every Shared/BodyKits row with module = "KitCar" is drawn here: a clone of ReplicatedStorage.RoadsterAssets.Bodies.<template>
-- (made by tools\kit_template.lua: the root, welds and KitRole / KitWheel attributes of CONTRACT 1.6) given what the game reads on a car
-- visual (CONTRACT 1): WheelKnuckle + Tyre wheels, lamps, the BOOST anchors, the player's paint. Visuals' dispatcher hands
-- this module every call about a car it built (owns), as it does the V2's; the helpers are Visuals' own (Visuals.Kit).
-- A kit car has no doors, wing, cockpit, yoke, licence plate or paint stars, and its FLY jets are ExhaustFx's (from nozzleOffsets): those
-- functions are the no-ops at the end (CONTRACT 8.6).

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Visuals = require(script.Parent:WaitForChild("Visuals"))
local BodyKits = require(script.Parent:WaitForChild("BodyKits"))
-- the physics wheels every body drives on: a kit wheel's WheelOffset and SpinScale are measured from them
local Rig = require(script.Parent:WaitForChild("AChassis"):WaitForChild("Tune")).Rig
local K = Visuals.Kit

local KitCar = {}

local STEER_MAX = 0.3 -- the front wheels' turn at full lock on displays (Visuals' own)
local HEAD_SPOT = { light = K.HEADLIGHT.color, range = K.HEADLIGHT.range, angle = K.HEADLIGHT.angle, brightness = K.HEADLIGHT.brightness }

-- Registry: per model, so per-frame calls never scan descendants.
local registry = {}

-- The template replicates with ReplicatedStorage at join, so the first build may have to wait for it.
local function template(name)
	local assets = ReplicatedStorage:WaitForChild("RoadsterAssets", 10)
	local bodies = assets and assets:WaitForChild("Bodies", 10)
	return bodies and bodies:WaitForChild(name, 10)
end

local function part(name, size, cf, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function paintAll(parts, rgb)
	if rgb then
		local c = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		for _, p in parts do p.Color = c end
	end
end

-- A light thrown along the car's own axes from a lens part (a template's lens may be turned any way), from a point on the root.
local function lampLight(st, part, face, spec)
	local at = Instance.new("Attachment")
	at.Name = "LampLight"
	at.Position = st.root.CFrame:PointToObjectSpace(part.Position)
	at.Parent = st.root
	return K.lampSpot(at, face, spec)
end

function KitCar.owns(model)
	return model ~= nil and registry[model] ~= nil
end

-- Errors without a kit row or its template: the dispatcher then builds the Roadster.
function KitCar.createRoadster(parent, equipped, Config)
	local body = equipped.Body
	local row = BodyKits.get(body)
	local t = row.template and template(row.template)
	assert(t, "no kit template for body " .. tostring(body))
	local m = t:Clone()
	local root = m.PrimaryPart
	m:SetAttribute("Body", body)
	m:SetAttribute("BodyMode", "Kit")
	m:SetAttribute("WheelMode", "Mesh")
	m:SetAttribute("Width", row.size.X)
	m:SetAttribute("Height", row.size.Y)
	m:SetAttribute("Length", row.size.Z)
	m:SetAttribute("Wing", "None")
	local st = {
		root = root, steer = 0, wheels = {}, nozzles = {},
		parts = { Paint = {}, Trim = {}, Accent = {}, Interior = {}, HeadLamp = {}, TailLamp = {}, ReverseLamp = {} },
		lamps = { head = {}, spots = {}, tail = {}, tailGlow = {}, reverse = {}, reverseGlow = {} },
	}
	local hubs = {}
	st.glass = {} -- [part] = its own Transparency (setInteriorView)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local list = st.parts[d:GetAttribute("KitRole")]
			if list then table.insert(list, d) end
			local corner = d:GetAttribute("KitWheel")
			if corner then hubs[corner] = d end
			if d.Material == Enum.Material.Glass then st.glass[d] = d.Transparency end
		end
	end
	st.galaxyParts = st.parts.Paint
	paintAll(st.parts.Accent, row.accent)
	paintAll(st.parts.Trim, row.trim)

	-- Wheels (CONTRACT 1.5): a knuckle on the root at the axle, the template's hub (its "Tyre") welded to it. CarVisualController moves
	-- the knuckle to the physics wheel + WheelOffset, holds it under ArchMax and turns the tyre SpinScale times the physics wheel's rate.
	-- A corner with no hub in the template wears the Roadster's wheel (Visuals.Kit.wheel: its part names, so the RIMS items repaint it),
	-- scaled about its axle to the row's radius and moved to `at` (user: "make them use the wheels we already have for the roadster").
	for _, w in row.wheels or {} do
		local front = string.sub(w.corner, 1, 1) == "F"
		local side = if string.sub(w.corner, 2, 2) == "L" then -1 else 1
		local hub = hubs[w.corner]
		local knuckle, kWeld, tWeld
		if hub then
			knuckle = part("WheelKnuckle", Vector3.new(0.2, 0.2, 0.2), CFrame.new(w.at), 1)
			knuckle.Parent = m
			kWeld = K.weld(root, knuckle)
			tWeld = hub:FindFirstChildOfClass("Weld")
			tWeld.Part0 = knuckle
			tWeld.C0 = CFrame.identity
			tWeld.C1 = hub.CFrame:ToObjectSpace(knuckle.CFrame)
		else
			local built = Instance.new("Model")
			local e = K.wheel(built, root, w.at.X, w.at.Z, front)
			local axle, s = e.base.Position, w.radius / e.base.Y
			for _, p in built:GetChildren() do
				p.Size *= s
				p.CFrame = p.CFrame.Rotation + w.at + (p.Position - axle) * s
				local wd = p:FindFirstChildOfClass("Weld")
				if wd.Part0 ~= root then
					wd.C0 = wd.C0.Rotation + wd.C0.Position * s
					wd.C1 = wd.C1.Rotation + wd.C1.Position * s
				end
				p.Parent = m
			end
			m:SetAttribute("WheelMode", built:GetAttribute("WheelMode"))
			built:Destroy()
			kWeld, tWeld = e.kWeld, e.tWeld
			kWeld.C0 = CFrame.new(w.at)
			knuckle = kWeld.Part1
		end
		knuckle:SetAttribute("WheelOffset", w.at - Vector3.new(side * Rig.WheelX, Rig.WheelRadius, if front then Rig.FrontZ else Rig.RearZ))
		knuckle:SetAttribute("SpinScale", Rig.WheelRadius / w.radius)
		if row.arch ~= nil then
			knuckle:SetAttribute("ArchMax", row.arch or -1)
		end
		table.insert(st.wheels, { kWeld = kWeld, tWeld = tWeld, base = kWeld.C0, steer = w.steer, radius = w.radius, spin = 0 })
	end

	-- Lamps: the template's own lenses in the game's lamp colours, with the Roadster's lights (Visuals.Kit.updateLamps switches them)
	local L = st.lamps
	for _, p in st.parts.HeadLamp do
		p.Color = K.LAMP.Head.face
		table.insert(L.head, p)
		local s = lampLight(st, p, Enum.NormalId.Front, HEAD_SPOT)
		s.Enabled = false
		table.insert(L.spots, s)
	end
	for _, p in st.parts.TailLamp do
		p.Color = K.LAMP.Tail.bar
		table.insert(L.tailGlow, lampLight(st, p, Enum.NormalId.Back, K.LAMP.Tail))
	end
	for _, p in st.parts.ReverseLamp do
		p.Color = K.LAMP.Reverse.face
		local s = lampLight(st, p, Enum.NormalId.Back, K.LAMP.Reverse)
		s.Enabled = false
		table.insert(L.reverseGlow, s)
	end
	-- BOOST / exhaust anchors (ExhaustFxController: X out of the back) and the FLY nozzle exits (looking down)
	for i, p in row.thrusters or {} do
		for _, name in { "Exhaust" .. i, "Thruster" .. i } do
			local a = Instance.new("Attachment")
			a.Name = name
			a.CFrame = CFrame.fromMatrix(p, Vector3.zAxis, Vector3.yAxis)
			a.Parent = root
		end
	end
	for i, p in row.jets or {} do
		st.nozzles[i] = CFrame.fromMatrix(p, Vector3.xAxis, Vector3.new(0, 0, -1), Vector3.yAxis)
	end

	registry[m] = st
	m.Destroying:Connect(function()
		registry[m] = nil
	end)
	KitCar.applyCustomization(m, equipped, Config)
	m.Parent = parent
	return m
end

-- Nozzle exits relative to the root (FL, FR, RL, RR), LookVector down.
function KitCar.nozzleOffsets(model)
	local st = registry[model]
	return if st then table.clone(st.nozzles) else {}
end

-- The player's paint (galaxy paints too) on the KitRole Paint parts, the cabin colour on Interior; Wing / Doors / BoostColor have no
-- part here (ExhaustFx tints its own jets).
function KitCar.applyCustomization(model, equipped, Config)
	local st = registry[model]
	if not st then return end
	local paint = K.resolveColor(equipped, Config, "Paint", K.COLORS.Paint)
	for _, p in st.parts.Paint do p.Color = paint end
	K.setGalaxy(st, K.paintGalaxy(equipped, Config))
	local interior = K.resolveColor(equipped, Config, "Interior", K.COLORS.Ivory)
	for _, p in st.parts.Interior do p.Color = interior end
end

function KitCar.driftGalaxy(model)
	local st = registry[model]
	if st and st.galaxy then K.advanceGalaxy(st.galaxy, st.root) end
end

-- info as Visuals.animate's (speed, steer, brake, reverse, skipWheels; the rest has nothing to move here)
function KitCar.animate(model, dt, info)
	local st = registry[model]
	if not st then return end
	info = info or {}
	dt = math.clamp(dt or 0, 0, 0.1)
	if st.galaxy then K.advanceGalaxy(st.galaxy, st.root) end
	K.updateLamps(st, info)
	-- the lenses themselves: updateLamps lights SurfaceGui faces, a template's lens lights by its own colour
	if st.braking ~= st.lensBrake then
		st.lensBrake = st.braking
		for _, p in st.parts.TailLamp do p.Color = if st.braking then K.LAMP.Tail.barBrake else K.LAMP.Tail.bar end
	end
	if st.reversing ~= st.lensReverse then
		st.lensReverse = st.reversing
		for _, p in st.parts.ReverseLamp do p.Color = if st.reversing then K.LAMP.Reverse.on else K.LAMP.Reverse.face end
	end
	st.steer += (math.clamp(info.steer or 0, -1, 1) - st.steer) * math.min(1, dt * 10)
	-- info.skipWheels: CarVisualController poses these welds from the physics wheels this frame
	if not info.skipWheels then
		local steerCF = CFrame.Angles(0, -st.steer * STEER_MAX, 0)
		local move = (info.speed or 0) * dt
		for _, w in st.wheels do
			w.spin = (w.spin + move / w.radius) % (2 * math.pi)
			w.kWeld.C0 = if w.steer then w.base * steerCF else w.base
			w.tWeld.C0 = CFrame.Angles(-w.spin, 0, 0)
		end
	end
end

-- What a kit car doesn't have (CONTRACT 8.6).
function KitCar.setPlate() end -- (no kit car has a licence plate yet)
function KitCar.setFlight() end
function KitCar.animateJets() end
function KitCar.setDoors() end
function KitCar.setWing() end
function KitCar.poseWingAt() end
function KitCar.setYokeShake() end -- (no yoke: KitCar.yoke)
-- First person (the local driver, CarVisualController) and a talk's look: the body's glass goes, so no window sits over the eye
-- (BodyKits eye; user: "first person in monster truck dont have the glass above in view"); back as it was after.
function KitCar.setInteriorView(model, on)
	local st = registry[model]
	if not st then return end
	for p, t in st.glass do
		p.Transparency = if on then 1 else t
	end
end
function KitCar.wingOn()
	return false
end
function KitCar.cameraInside()
	return false
end
function KitCar.yoke()
	return nil, 0
end

-- Nothing is fetched at build time but the template's own meshes, so a build never waits for a download.
function KitCar.ensureMesh()
	return true
end
function KitCar.ensureCabin()
	return true
end
function KitCar.ensureWheels()
	return true
end
function KitCar.ready()
	return true
end
-- The template's meshes and textures fetched early (the shop opening), so its first build doesn't show them popping in.
function KitCar.prefetch(body)
	task.spawn(function()
		local t = template(BodyKits.get(body).template)
		if t then ContentProvider:PreloadAsync({ t }) end
	end)
end

return KitCar
