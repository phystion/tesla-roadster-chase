--!strict
-- Shared/ActivityKinds/Golf (contract G2 2026-11-23; REWRITTEN J3 2026-11-28, reports\J3.md "GOLF"): CAR GOLF'S BALLS AND
-- ITS GOAL. The user: "for golf instead of making it this official thing, and remove the arrow platform too, just keep it
-- balls and players can hit it into the hole, when they do its like a goal it does the vfx + sfx then teleports back".
-- Golf is no run any more (no START pad, strokes, score or pay). The SERVER makes the balls (Lib/Activity/Golf): real,
-- loose, solid parts any car knocks about at any time; it sees a goal and puts the ball back. Each nearby CLIENT plays the
-- goal's effect (Controllers/ActivityController, on the server's "Activity" ("goal", { id, hole, at })).
--   Golf.makeBall(parent, name, spot, d) -> ball   one ball on its tee (anchored): a Model (PrimaryPart = the ball,
--                                                  ModelStreamingMode Atomic) of a white sphere (collides) + a red band
--                                                  welded round it (massless, no collision) + its brake (an
--                                                  AngularVelocity at 0 with MaxTorque Ball.Brake: a roll slows down)
--   Golf.gone(ball) -> boolean                     the ball is no longer in the world (destroyed: fell under the map ...)
--   Golf.fx(parent) -> fx                          (client) the goal's effect, made once and reused: an invisible part
--                                                  with five confetti emitters (never Enabled: bursts only) and the sound
--   Golf.play(fx, at)                              (client) the burst at `at`, the sound, an explosion that pushes nothing
-- The numbers: Shared/Activities.Kinds.golf (Ball, Fx). The effect is the soccer field's goal ([update 2 tree\mt2\
-- soccer2.lua: its confetti's numbers and colours, its "GoalSound"; mt2\soccer_server.lua: its explosion).
local Shared = script.Parent.Parent
local Activities = require(Shared:WaitForChild("Activities"))

local K = Activities.Kinds.golf

local Golf = {}

export type Ball = { model: Model, body: Part, band: Part, spot: Vector3, d: number }

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

function Golf.makeBall(parent: Instance, name: string, spot: Vector3, d: number): Ball
	local B = K.Ball
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Part")
	body.Name = "Ball"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(d, d, d)
	body.Material = Enum.Material.SmoothPlastic
	body.Color = rgb(B.Color)
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.CustomPhysicalProperties = PhysicalProperties.new(B.Density, B.Friction, B.Elasticity, 1, 1)
	body.CastShadow = true
	body.Anchored = true
	body.CanCollide = true
	body.CanQuery = false
	body.CanTouch = false
	body.CFrame = CFrame.new(spot)
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(0.6, d + 0.1, d + 0.1)
	band.Material = Enum.Material.SmoothPlastic
	band.Color = rgb(B.Band)
	band.Massless = true
	band.CastShadow = false
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.CFrame = body.CFrame
	local weld = Instance.new("Weld")
	weld.Part0 = body
	weld.Part1 = band
	weld.Parent = body
	-- the brake: no rolling on for ever (Roblox balls keep their spin on a flat floor)
	local at = Instance.new("Attachment")
	at.Name = "Brake"
	at.Parent = body
	local brake = Instance.new("AngularVelocity")
	brake.Name = "Brake"
	brake.Attachment0 = at
	brake.AngularVelocity = Vector3.zero
	brake.MaxTorque = B.Brake
	brake.RelativeTo = Enum.ActuatorRelativeTo.World
	brake.ReactionTorqueEnabled = false
	brake.Parent = body
	body.Parent = model
	band.Parent = model
	model.PrimaryPart = body
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = parent
	return { model = model, body = body, band = band, spot = spot, d = d }
end

function Golf.gone(ball: Ball): boolean
	return ball.body.Parent ~= ball.model or ball.model.Parent == nil
end

-- the soccer field's confetti colours ([update 2 tree\mt2\soccer2.lua CONFETTI)
local CONFETTI = { { 255, 70, 70 }, { 255, 214, 60 }, { 70, 200, 255 }, { 255, 255, 255 }, { 120, 235, 120 } }

function Golf.fx(parent: Instance): BasePart
	local F = K.Fx
	local p = Instance.new("Part")
	p.Name = "GolfGoalFx"
	p.Size = Vector3.new(8, 1, 8)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for i, col in CONFETTI do
		-- (soccer2.lua's confetti, the numbers as they are; shot up out of the cup instead of off the crossbar)
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Confetti" .. i
		pe.Enabled = false
		pe.Color = ColorSequence.new(rgb(col))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.7), NumberSequenceKeypoint.new(1, 1.2) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(1.8, 2.8)
		pe.Rate = 90
		pe.Speed = NumberRange.new(70, 120)
		pe.SpreadAngle = Vector2.new(50, 50)
		pe.Acceleration = Vector3.new(0, -75, 0)
		pe.Drag = 1.2
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-260, 260)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.LightEmission = 0.3
		pe.Squash = NumberSequence.new(0.6)
		pe.Parent = p
	end
	local s = Instance.new("Sound")
	s.Name = "GoalSound"
	s.SoundId = F.Sound.Id
	s.Volume = F.Sound.Volume
	s.PlaybackSpeed = F.Sound.Speed
	s.RollOffMinDistance = F.Sound.Min
	s.RollOffMaxDistance = F.Sound.Max
	s.Parent = p
	p.Parent = parent
	return p
end

function Golf.play(fx: BasePart, at: Vector3)
	local F = K.Fx
	fx.CFrame = CFrame.new(at + Vector3.new(0, F.Up, 0))
	for _, e in fx:GetChildren() do
		if e:IsA("ParticleEmitter") then
			e:Emit(F.Burst)
		end
	end
	local s = fx:FindFirstChild("GoalSound")
	if s and s:IsA("Sound") then
		s.TimePosition = 0
		s:Play()
	end
	-- (soccer_server.lua's goal: an explosion that pushes nothing and breaks nothing; this client's own, gone by itself)
	local boom = Instance.new("Explosion")
	boom.BlastPressure = 0
	boom.BlastRadius = F.Boom.Radius
	boom.DestroyJointRadiusPercent = 0
	boom.ExplosionType = Enum.ExplosionType.NoCraters
	boom.Position = at + Vector3.new(0, F.Up, 0)
	boom.Parent = workspace
end

return Golf
