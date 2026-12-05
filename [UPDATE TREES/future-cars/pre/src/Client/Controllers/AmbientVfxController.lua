--!strict
--[[
	AmbientVfxController (map agent): runs the map's ambient effects (build/map/ambient.lua).

	Every ParticleEmitter tagged "AmbientVfx" is built disabled with attributes Kind, Range
	(camera distance that enables it), Rate (its base rate) and Night ("night" = night only).
	Four times a second this enables only the emitters within Range of the camera (phones
	never simulate the whole map's leaves, mist and spray), and:
	  * night-only kinds (Motes, Fireflies) run while DayNightController.nightWeight() >= 0.5
	  * Mist thickens towards dusk/night: rate x (0.35 + 0.65 * nightWeight)
	  * Spray pulses like breaking waves (each emitter on its own phase)
	  * Sparks come in short welding bursts with their ArcLight flickering
	Emitters stream in and out with the map (tag added/removed signals).
	Textures (2026-10-20, feel agent): once Shared/VfxTextures has an uploaded Codex texture for
	an emitter's Kind (VfxTextures.Ambient: Leaves -> maple / oak / birch picked per emitter,
	Mist, Steam, Fireflies, Motes), add() swaps it in at runtime (the built map is untouched);
	coloured leaf textures get a white Color so their own colours show.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local AmbientVfxController = {}

local okTex, VfxTextures = pcall(function()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("VfxTextures") :: ModuleScript) :: any
end)

local TICK = 0.25
-- What never changes about a map emitter, read once when it streams in (2026-10-24 perf pass: the
-- tick used to make ~8 engine calls per emitter, 4x a second, for every emitter streamed in).
-- on = the Enabled this controller last wrote (only a change is written).
type Rec = { pos: Vector3, range: number, nightOnly: boolean, kind: any, base: number, phase: number, arc: PointLight?, on: boolean }
local tracked: { [ParticleEmitter]: Rec } = {}
local DayNight: any = nil

local function retexture(e: ParticleEmitter)
	if not okTex or not VfxTextures then
		return
	end
	local keys = VfxTextures.Ambient[e:GetAttribute("Kind")]
	if not keys then
		return
	end
	local p = e.Parent
	local pos = if p and p:IsA("BasePart") then p.Position else Vector3.zero
	local key = keys[(math.floor(math.abs(pos.X * 0.37 + pos.Z * 0.61)) % #keys) + 1]
	if VfxTextures.has(key) then
		e.Texture = VfxTextures.get(key, e.Texture)
		if e:GetAttribute("Kind") == "Leaves" then
			e.Color = ColorSequence.new(Color3.new(1, 1, 1))
		end
	end
end

local function add(inst: Instance)
	if inst:IsA("ParticleEmitter") then
		inst.Enabled = false
		retexture(inst)
		local parent = inst.Parent
		if not parent or not parent:IsA("BasePart") then
			return
		end
		local pos = parent.Position
		local arc = if inst:GetAttribute("Kind") == "Sparks" then parent:FindFirstChild("ArcLight") else nil
		tracked[inst] = {
			pos = pos,
			range = (inst:GetAttribute("Range") :: number?) or 150,
			nightOnly = inst:GetAttribute("Night") == "night",
			kind = inst:GetAttribute("Kind"),
			base = (inst:GetAttribute("Rate") :: number?) or inst.Rate,
			phase = (pos.X * 0.013 + pos.Z * 0.007) % (math.pi * 2),
			arc = if arc and arc:IsA("PointLight") then arc else nil,
			on = false,
		}
	end
end

local function remove(inst: Instance)
	if inst:IsA("ParticleEmitter") then
		tracked[inst] = nil
	end
end

local function step(now: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local night = if DayNight and DayNight.nightWeight then DayNight.nightWeight() else 0
	for e, r in tracked do
		local d = r.pos - camPos
		local on = d:Dot(d) < r.range * r.range
		if on and r.nightOnly and night < 0.5 then
			on = false
		end
		local kind, base = r.kind, r.base
		if on then
			if kind == "Mist" then
				e.Rate = base * (0.35 + 0.65 * night)
			elseif kind == "Spray" then
				-- a wave breaks every ~5 s: a short burst, then quiet
				local w = math.sin(now * 1.25 + r.phase)
				e.Rate = if w > 0.55 then base * (w - 0.55) / 0.45 else 0
			elseif kind == "Sparks" then
				local burst = (math.floor(now / 0.5) + math.floor(r.phase * 10)) % 9 < 2
				e.Rate = if burst then base else 0
				if r.arc then
					r.arc.Brightness = if burst then 1.5 + math.random() * 1.5 else 0
				end
			end
		end
		if r.on ~= on then
			r.on = on
			e.Enabled = on
		end
	end
end

function AmbientVfxController:Init()
	local ok, mod = pcall(function()
		return require(script.Parent:WaitForChild("DayNightController", 10) :: ModuleScript)
	end)
	if ok then
		DayNight = mod
	end
end

function AmbientVfxController:Start()
	for _, inst in CollectionService:GetTagged("AmbientVfx") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("AmbientVfx"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("AmbientVfx"):Connect(remove)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= TICK then
			acc = 0
			step(os.clock())
		end
	end)
end

return AmbientVfxController
