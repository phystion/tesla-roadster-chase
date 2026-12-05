--!strict
--[[
	WeatherController (map agent): local snowfall around the camera.

	One invisible emitter slab (workspace.LocalEffects.Snowfall) floats above the camera
	and a little ahead of it (along the camera's own velocity), so the flakes are already
	falling where a car doing 95-150 studs/s is about to be. Flakes live in world space,
	so driving through them streaks them past the windscreen. Built-in particle texture
	only (rbxasset://textures/particles/sparkles_main.dds), no uploaded assets.

	Density follows the device: phones/tablets (touch, no keyboard) and low graphics
	quality get fewer flakes. Snow stops in the Title/Garage screens and whenever the
	camera is far above the map (the garage showroom sits at Y = 3000).

	API: WeatherController.setEnabled(on: boolean)   -- e.g. inside a tunnel or interior
	     WeatherController.setIntensity(scale: number) -- 0..2, multiplies the rate
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local WeatherController = {}

local TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SLAB = Vector3.new(240, 1, 240) -- emitter area
local HEIGHT = 55 -- studs above the camera
local LEAD = 0.9 -- seconds of camera motion to lead by
local RATE_DESKTOP = 700
local RATE_MOBILE = 260
local HIDE_MODES = { Title = true, Garage = true }
local MAX_Y = 1500 -- above this the camera is in the showroom, not the map

local player = Players.LocalPlayer
local slab: Part
local flakes: ParticleEmitter
local drift: ParticleEmitter
local enabled = true
local intensity = 1
local baseRate = RATE_DESKTOP
local lastPos: Vector3? = nil
local vel = Vector3.zero

local function isMobile(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function qualityScale(): number
	local ok, level = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	if not ok or type(level) ~= "number" or level == 0 then
		return 1 -- automatic
	end
	return math.clamp(level / 7, 0.35, 1)
end

local function emitter(name: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = TEXTURE
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.LockedToPart = false
	e.LightInfluence = 0.6
	e.LightEmission = 0.15
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	e.Color = ColorSequence.new(Color3.fromRGB(240, 246, 255))
	e.Parent = slab
	return e
end

function WeatherController.setEnabled(on: boolean)
	enabled = on
end

function WeatherController.setIntensity(scale: number)
	intensity = math.clamp(scale, 0, 2)
end

function WeatherController:Init()
	local folder = workspace:FindFirstChild("LocalEffects")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "LocalEffects"
		folder.Parent = workspace
	end
	slab = Instance.new("Part")
	slab.Name = "Snowfall"
	slab.Anchored = true
	slab.CanCollide = false
	slab.CanQuery = false
	slab.CanTouch = false
	slab.CastShadow = false
	slab.Transparency = 1
	slab.Size = SLAB
	slab.TopSurface = Enum.SurfaceType.Smooth
	slab.BottomSurface = Enum.SurfaceType.Smooth
	slab.Parent = folder

	-- small sharp flakes
	flakes = emitter("Flakes")
	flakes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0.16) })
	flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.15), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
	flakes.Lifetime = NumberRange.new(3.5, 5)
	flakes.Speed = NumberRange.new(14, 20)
	flakes.SpreadAngle = Vector2.new(18, 18)
	flakes.Acceleration = Vector3.new(3, -2, 1.5) -- a light wind
	flakes.Drag = 0.4
	flakes.RotSpeed = NumberRange.new(-90, 90)
	flakes.Rotation = NumberRange.new(0, 360)

	-- fewer, bigger, softer flakes for depth
	drift = emitter("Drift")
	drift.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.35) })
	drift.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.45), NumberSequenceKeypoint.new(0.85, 0.5), NumberSequenceKeypoint.new(1, 1) })
	drift.Lifetime = NumberRange.new(4, 6)
	drift.Speed = NumberRange.new(9, 13)
	drift.SpreadAngle = Vector2.new(25, 25)
	drift.Acceleration = Vector3.new(4, -1, 2)
	drift.Drag = 0.6

	baseRate = if isMobile() then RATE_MOBILE else RATE_DESKTOP
end

function WeatherController:Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		if lastPos and dt > 0 then
			local v = (pos - lastPos) / dt
			if v.Magnitude > 400 then
				v = Vector3.zero -- a teleport or a cut, not motion
			end
			vel = vel:Lerp(Vector3.new(v.X, 0, v.Z), math.clamp(dt * 4, 0, 1))
		end
		lastPos = pos
		local mode = player:GetAttribute("ClientMode")
		local on = enabled and not (type(mode) == "string" and HIDE_MODES[mode]) and pos.Y < MAX_Y
		local rate = if on then baseRate * intensity * qualityScale() else 0
		flakes.Rate = rate
		drift.Rate = rate * 0.25
		if on then
			slab.CFrame = CFrame.new(pos + vel * LEAD + Vector3.new(0, HEIGHT, 0))
		end
	end)
end

return WeatherController
