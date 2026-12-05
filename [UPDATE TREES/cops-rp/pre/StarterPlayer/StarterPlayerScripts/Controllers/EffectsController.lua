--!strict
--[[
	EffectsController (chase agent): client-only chase effects in workspace.LocalEffects,
	using built-in particle textures only (rbxasset://textures/particles/...).
	  Event { type = "Fx", kind = "CopCrash" | "Spike", pos }
	    CopCrash  sparks + smoke puff; Spike sparks
	  workspace.ChaseFx children (server parts, invisible):
	    Roadblock.SpikeStrip -> dark strip with rows of steel spikes
	API: EffectsController.smoke(part, on)  (PoliceController: spinning cops)
	All surfaces SmoothPlastic / Neon, no studs.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CopView = require(Shared:WaitForChild("CopView"))

local EffectsController = {}

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local folder: Folder
local decorated: { [Instance]: Instance } = {}

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function burst(pos: Vector3, texture: string, color: Color3, count: number, speed: number, life: number, size: number)
	local holder = part("FxBurst", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), color)
	holder.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.LightEmission = if texture == SPARK then 1 else 0
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, life + 0.5)
end

-- Server fx parts -------------------------------------------------------------------------------

local function decorateSpikes(src: BasePart)
	local m = Instance.new("Model")
	m.Name = "SpikeStripFx"
	local cf = src.CFrame
	local len, depth = src.Size.X, src.Size.Z
	local base = part("SpikeBase", Vector3.new(len, 0.18, depth), cf * CFrame.new(0, -0.1, 0), Color3.fromRGB(28, 29, 32))
	base.Parent = m
	local n = math.max(2, math.floor(len / 0.9))
	for i = 0, n - 1 do
		local x = -len / 2 + (i + 0.5) * len / n
		for _, z in { -depth / 4, depth / 4 } do
			local w = Instance.new("WedgePart")
			w.Name = "Spike"
			w.Size = Vector3.new(0.18, 0.55, 0.35)
			w.CFrame = cf * CFrame.new(x, 0.25, z)
			w.Color = Color3.fromRGB(176, 182, 190)
			w.Material = Enum.Material.Metal
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.TopSurface = Enum.SurfaceType.Smooth
			w.BottomSurface = Enum.SurfaceType.Smooth
			w.Parent = m
		end
	end
	m.Parent = folder
	decorated[src] = m
end

local function onFx(inst: Instance)
	if decorated[inst] then
		return
	end
	if inst:IsA("BasePart") then
		-- (only my own roadblock's spikes: another player's police are not shown, Shared/CopView)
		if inst.Name == "SpikeStrip" and CopView.shows(inst) then
			decorateSpikes(inst)
		end
	end
end

local function onFxRemoved(inst: Instance)
	local d = decorated[inst]
	if d then
		decorated[inst] = nil
		d:Destroy()
	end
end

function EffectsController.smoke(target: BasePart, on: boolean)
	local e = target:FindFirstChild("SpinSmoke") :: ParticleEmitter?
	if on and not e then
		local p = Instance.new("ParticleEmitter")
		p.Name = "SpinSmoke"
		p.Texture = SMOKE
		p.Color = ColorSequence.new(Color3.fromRGB(205, 208, 214))
		p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		p.Lifetime = NumberRange.new(0.8, 1.4)
		p.Speed = NumberRange.new(3, 8)
		p.SpreadAngle = Vector2.new(60, 60)
		p.Rate = 28
		p.Parent = target
	elseif e then
		e.Enabled = on
	end
end

function EffectsController:Init()
	local f = workspace:FindFirstChild("LocalEffects")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalEffects"
		f.Parent = workspace
	end
	folder = f :: Folder
	Net.listen("Event", function(evt)
		if type(evt) ~= "table" or evt.type ~= "Fx" or typeof(evt.pos) ~= "Vector3" then
			return
		end
		local pos = evt.pos :: Vector3
		if evt.kind == "CopCrash" then
			burst(pos, SPARK, Color3.fromRGB(255, 196, 92), 30, 45, 0.5, 0.8)
			burst(pos, SMOKE, Color3.fromRGB(200, 202, 206), 10, 10, 1.4, 3)
		elseif evt.kind == "Spike" then
			burst(pos, SPARK, Color3.fromRGB(255, 220, 140), 24, 35, 0.4, 0.6)
		end
	end)
end

function EffectsController:Start()
	local fx = workspace:WaitForChild("ChaseFx", 60)
	if fx then
		for _, d in fx:GetDescendants() do
			onFx(d)
		end
		fx.DescendantAdded:Connect(onFx)
		fx.DescendantRemoving:Connect(onFxRemoved)
	end
end

return EffectsController
