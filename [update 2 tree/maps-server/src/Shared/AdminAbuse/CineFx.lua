--!strict
-- CineFx: the BOOST flames on the film's own car. The game's afterburner (Controllers/ExhaustFxController, buildBoost) only burns on cars in
-- workspace.Cars, so these are its emitters with its numbers, on the rear ports of a Visuals car: flame tongues in the jet colour round a
-- white-hot core, a glow in each outlet, the straight smoke growing out of the flame, a burst as it lights, a cool light on the road.
--   local b = Fx.boost(car, tint); b:set(on); b.list (for preloading)
-- And the star that twinkles on the car as it goes, at the end of the bye (Fx.twinkle, below).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxTextures = require(Shared:WaitForChild("VfxTextures")) :: any

local Fx = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = VfxTextures.get("ExhaustFlame", "rbxasset://textures/particles/fire_main.dds")
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"

-- Particles a second per outlet (ExhaustFxController BOOST_RATE; the smoke its Vapor rate x 0.5)
local RATE = { jet = 110, body = 60, core = 60, mouth = 40, vapor = 39, trail = 12 }
local REACH, SMOKE_FROM = 3.4, 1.4 -- studs along the flame

local function kp(t: number, v: number)
	return NumberSequenceKeypoint.new(t, v)
end
local function ck(t: number, c: Color3)
	return ColorSequenceKeypoint.new(t, c)
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local Boost = {}
Boost.__index = Boost

function Fx.boost(car: Model, tint: Color3): any
	local self = setmetatable({}, Boost) :: any
	self.jets = {}
	self.list = {} :: { ParticleEmitter }
	self.on = false
	local root = car.PrimaryPart :: BasePart
	local hot = Color3.fromRGB(235, 245, 255)
	for i = 1, 4 do
		local port = car:FindFirstChild("RearPort" .. i, true)
		if port and port:IsA("BasePart") then
			-- straight back along the car, level with it, from the outlet's mouth
			local world = port.CFrame * CFrame.new(port.Size.X / 2 + 0.03, 0, 0)
			world = CFrame.fromMatrix(world.Position, -root.CFrame.LookVector, root.CFrame.UpVector)
			local at = Instance.new("Attachment")
			at.Name = "CineBoost"
			at.CFrame = port.CFrame:ToObjectSpace(world)
			at.Parent = port
			local tip = Instance.new("Attachment")
			tip.CFrame = at.CFrame * CFrame.new(REACH, 0, 0)
			tip.Parent = port
			local smokeAt = Instance.new("Attachment")
			smokeAt.CFrame = at.CFrame * CFrame.new(SMOKE_FROM, 0, 0)
			smokeAt.Parent = port
			local rec = {
				jet = emitter(at, {
					Name = "BoostJet", Texture = FIRE, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Squash = NumberSequence.new({ kp(0, -0.8), kp(1, -0.6) }), Size = NumberSequence.new({ kp(0, 0.55), kp(0.35, 0.85), kp(1, 0.55) }),
					Lifetime = NumberRange.new(0.08, 0.12), Speed = NumberRange.new(30, 42), Drag = 2, SpreadAngle = Vector2.new(2, 2),
					Color = ColorSequence.new({ ck(0, hot), ck(0.3, tint), ck(1, tint) }),
					Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.6, 0.25), kp(1, 1) }), LightEmission = 0.9, ZOffset = 0.3,
				}),
				body = emitter(at, {
					Name = "BoostBody", Texture = FIRE, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
					Size = NumberSequence.new({ kp(0, 0.45), kp(0.4, 0.85), kp(1, 0.65) }), Lifetime = NumberRange.new(0.09, 0.13), Speed = NumberRange.new(24, 34), Drag = 2,
					SpreadAngle = Vector2.new(4, 4), Color = ColorSequence.new({ ck(0, tint:Lerp(hot, 0.35)), ck(0.5, tint), ck(1, tint) }),
					Transparency = NumberSequence.new({ kp(0, 0.3), kp(0.5, 0.45), kp(1, 1) }), LightEmission = 1, ZOffset = 0.25,
					Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300),
				}),
				core = emitter(at, {
					Name = "BoostCore", Texture = GLOW, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
					Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-1.2),
					Size = NumberSequence.new({ kp(0, 0.42), kp(1, 0.24) }),
					Lifetime = NumberRange.new(0.05, 0.07), Speed = NumberRange.new(20, 26), Drag = 1, SpreadAngle = Vector2.new(1, 1),
					Color = ColorSequence.new({ ck(0, hot), ck(0.55, hot:Lerp(tint, 0.35)), ck(1, tint) }),
					Transparency = NumberSequence.new({ kp(0, 0), kp(0.7, 0.2), kp(1, 1) }), LightEmission = 1, ZOffset = 0.4,
				}),
				mouth = emitter(at, {
					Name = "BoostMouth", Texture = GLOW, LockedToPart = true, Speed = NumberRange.new(0),
					Lifetime = NumberRange.new(0.06, 0.09), Size = NumberSequence.new({ kp(0, 0.75), kp(1, 0.95) }),
					Color = ColorSequence.new(hot, tint), Transparency = NumberSequence.new({ kp(0, 0.25), kp(1, 1) }),
					LightEmission = 1, ZOffset = 0.5,
				}),
				vapor = emitter(smokeAt, {
					Name = "BoostVapor", Texture = SMOKE, EmissionDirection = Enum.NormalId.Right,
					Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = true, VelocityInheritance = 0,
					Lifetime = NumberRange.new(0.17, 0.22), Speed = NumberRange.new(30, 34), Drag = 1.2, SpreadAngle = Vector2.new(0, 0),
					Size = NumberSequence.new({ kp(0, 0.35), kp(0.4, 0.75), kp(1, 1.2) }),
					Transparency = NumberSequence.new({ kp(0, 0.75), kp(0.15, 0.12), kp(0.55, 0.35), kp(1, 1) }),
					Color = ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(200, 220, 245)), LightEmission = 0.55, LightInfluence = 0.35,
					Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
				}),
				trail = emitter(tip, {
					Name = "BoostTrail", Texture = SMOKE, EmissionDirection = Enum.NormalId.Right,
					Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(16, 22), SpreadAngle = Vector2.new(0, 0),
					Size = NumberSequence.new({ kp(0, 0.4), kp(0.5, 1), kp(1, 1.8) }),
					Transparency = NumberSequence.new({ kp(0, 0.25), kp(0.5, 0.55), kp(1, 1) }),
					Color = ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(200, 220, 245)), LightEmission = 0.3, LightInfluence = 0.5,
					Drag = 1.6, VelocityInheritance = 0.1, Rotation = NumberRange.new(0, 360),
				}),
			}
			table.insert(self.jets, rec)
			for _, e in rec do
				table.insert(self.list, e)
			end
		end
	end
	-- the cool light it throws on the road and the tail
	local holder = Instance.new("Attachment")
	holder.Name = "CineBoostLight"
	holder.Position = Vector3.new(0, 1.2, 8)
	holder.Parent = root
	local l = Instance.new("PointLight")
	l.Range = 16
	l.Brightness = 0
	l.Color = tint
	l.Shadows = false
	l.Parent = holder
	self.light = l
	return self
end

function Boost:set(on: boolean)
	if self.on == on then
		return
	end
	self.on = on
	for _, rec in self.jets do
		for name, e in rec do
			e.Rate = if on then RATE[name] else 0
		end
		if on then
			-- it lights: a burst of tongues
			rec.jet:Emit(8)
			rec.body:Emit(4)
		end
	end
	self.light.Brightness = if on then 2.4 else 0
end

-- A star twinkling on something far off: the bye's last beat, the Roadster a speck up Grand (user 11-06: "add a star twinkle too on the car in that
-- scene and then when the twinkle ends the car should be gone"). The lamps' sparkle (an eight-point star), out of nothing to full in a blink, turning a
-- little as it shrinks back to nothing; a smaller one turning the other way for its first moments (the glint); a soft glow under both. One of each,
-- fired once. Its part goes on the line from the lens to the car, a set way out, so it covers the speck on screen whatever the car's distance.
--   local w = Fx.twinkle(folder); w:place(pos); w:fire(size, len); w:clear()      size: studs across at its biggest
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- each layer: texture, colour, rotation and turn (deg, deg/s), draw order, brightness, and its size (a share of the twinkle's) and see-through over
-- its life (shares of it: at the bye's 1.0 s, full in 0.1 s with the chime's strike, the glint gone by 0.3, the star shrinking away from 0.55)
local TWINKLE_LAYERS = {
	{
		name = "Glow", texture = GLOW, color = Color3.fromRGB(255, 236, 190), rot = 0, turn = 0, z = 5, bright = 1,
		size = { { 0, 0 }, { 0.12, 0.7 }, { 1, 0 } }, see = { { 0, 0.55 }, { 1, 1 } },
	},
	{
		name = "Star", texture = SPARKLE, color = Color3.fromRGB(255, 248, 222), rot = 0, turn = 60, z = 7, bright = 2,
		size = { { 0, 0 }, { 0.1, 1 }, { 0.55, 0.85 }, { 1, 0 } }, see = { { 0, 0 }, { 1, 0 } },
	},
	{
		name = "Glint", texture = SPARKLE, color = Color3.fromRGB(226, 238, 255), rot = 22.5, turn = -120, z = 6, bright = 2,
		size = { { 0, 0 }, { 0.07, 0.62 }, { 0.3, 0 }, { 1, 0 } }, see = { { 0, 0 }, { 1, 0 } },
	},
}

local Twinkle = {}
Twinkle.__index = Twinkle

function Fx.twinkle(parent: Instance): any
	local self = setmetatable({}, Twinkle) :: any
	local p = Instance.new("Part")
	p.Name = "Twinkle"
	p.Anchored = true
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Parent = parent
	local a = Instance.new("Attachment")
	a.Parent = p
	self.part = p
	self.list = {} :: { ParticleEmitter }
	for i, layer in TWINKLE_LAYERS do
		local seq = {}
		for _, k in layer.see do
			table.insert(seq, kp(k[1], k[2]))
		end
		local e = emitter(a, {
			Name = layer.name, Texture = layer.texture, Color = ColorSequence.new(layer.color), LightEmission = 1, ZOffset = layer.z,
			Rotation = NumberRange.new(layer.rot), RotSpeed = NumberRange.new(layer.turn), Speed = NumberRange.new(0), LockedToPart = true,
			Transparency = NumberSequence.new(seq), Size = NumberSequence.new(0),
		})
		pcall(function()
			(e :: any).Brightness = layer.bright
		end)
		self.list[i] = e
	end
	return self
end

-- Where it is (moved every frame while it's out, so it stays on the car)
function Twinkle:place(pos: Vector3)
	if self.part.Position ~= pos then
		self.part.CFrame = CFrame.new(pos)
	end
end

-- Out once: `size` studs across at its biggest, over `len` s
function Twinkle:fire(size: number, len: number)
	for i, layer in TWINKLE_LAYERS do
		local e = self.list[i]
		local seq = {}
		for _, k in layer.size do
			table.insert(seq, kp(k[1], k[2] * size))
		end
		e.Size = NumberSequence.new(seq)
		e.Lifetime = NumberRange.new(len)
		e:Emit(1)
	end
end

-- Gone at once (a cut)
function Twinkle:clear()
	for _, e in self.list do
		e:Clear()
	end
end

return Fx
