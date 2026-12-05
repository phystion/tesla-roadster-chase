--!strict
-- HeliController (2026-11-14): draws MY chase's police helicopters (Shared/HeliConfig: the user's words and every number;
-- Services/HeliService flies them as numbers and reports every HeliConfig.Sync s over Net "Heli", to the chased player only,
-- like their police cars: Shared/CopView).
--
--   * One clone of ReplicatedStorage.RoadsterAssets.PoliceHeli per helicopter, in Workspace.LocalEffects: every part is welded
--     to its anchored Root, so a frame is ONE CFrame write (+ the two rotors' weld turns). Nothing of it collides, is hit by a
--     ray or casts a shadow. No template in the place: nothing is drawn, no error.
--   * Between reports this runs the server's own flight rule (HeliConfig.step) toward the same place round my car and eases
--     out the difference to each report, so it flies smoothly at any report rate. It is never snapped unless it is 250+ off.
--   * Sound: the rotor loop on the helicopter (3D), the two radio calls at random intervals (not while the constant police radio,
--     ChaseConfig.PoliceRadio, plays them: ownCalls). Lights: the three strobes blink,
--     a searchlight cone from under the nose to a pool of light that follows me (the rappel: where the officer lands), blinking
--     off for a moment now and then. The rope: a dark line from the door's sill to the ground while the server says it is out.
-- Tests: HeliController.deps = { drive }, .debugPlayer, .debugFolder, .onReport(t, count, rows), .step(dt), .state().
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local H = require(Shared:WaitForChild("HeliConfig"))
local Net = require(Shared:WaitForChild("Net"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))

local HeliController = {}
local C: any = HeliController

local helis: { [number]: any } = {}
local count = 0
local stars: number? = nil -- the chase's stars from the last report: how well they follow (HeliConfig.ByStars[stars].Fly)
local lastReport = -math.huge
local rng = Random.new()
local STALE = 4 -- s without a report: they are gone
local SNAP = 250 -- studs off the report: put there
local MAIN_SPIN, TAIL_SPIN = 24, 44 -- radians a second

local function me(): any
	return C.debugPlayer or Players.LocalPlayer
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function template(): Model?
	local folder = ReplicatedStorage:FindFirstChild("RoadsterAssets")
	local t = folder and folder:FindFirstChild("PoliceHeli")
	return if t and t:IsA("Model") and t.PrimaryPart then t else nil
end

local function effects(): Instance
	if C.debugFolder then
		return C.debugFolder
	end
	local f = workspace:FindFirstChild("LocalEffects")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalEffects"
		f.Parent = workspace
	end
	return f
end

-- Its own radio calls (2026-11-21): none while the constant police radio plays them (ChaseConfig.PoliceRadio, Controllers/
-- PoliceRadioController) unless its HeliCalls = true; with that radio off, as before.
local function ownCalls(): boolean
	local PR = (ChaseConfig :: any).PoliceRadio
	return not (PR and PR.Enabled and not PR.HeliCalls)
end

local function sfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx", true)
	return if g and g:IsA("SoundGroup") then g else nil
end

-- My body: the car I drive, else my character. -> position, velocity
local driveMod: any = nil
local function target(): (Vector3?, Vector3)
	local p = me()
	if p and p:GetAttribute("ClientMode") == "Driving" then
		local D = C.deps and C.deps.drive
		if not D and not C.deps then
			if driveMod == nil then
				local m = script.Parent:FindFirstChild("DriveController")
				local ok, mod = pcall(function(): any
					return if m then require(m :: ModuleScript) else nil
				end)
				driveMod = if ok and type(mod) == "table" then mod else false
			end
			D = driveMod or nil
		end
		local car = D and D.getCar and D.getCar()
		local ch = car and car.PrimaryPart
		if ch then
			return ch.Position, ch.AssemblyLinearVelocity
		end
	end
	local char = p and p.Character
	local root = typeof(char) == "Instance" and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position, root.AssemblyLinearVelocity
	end
	return nil, Vector3.zero
end

---------------------------------------------------------------------------------------------------------------------
-- One helicopter's body, sound and lights
---------------------------------------------------------------------------------------------------------------------
local function build(h: any)
	local t = template()
	if not t then
		return
	end
	local L, S = H.Light, H.Sounds
	local model = t:Clone()
	model.Name = "PoliceHeli" .. h.slot
	local root = model.PrimaryPart :: BasePart
	root.Anchored = true
	h.model, h.root = model, root
	local main = model:FindFirstChild("MainRotor")
	local tail = model:FindFirstChild("TailRotor")
	h.mainSpin = main and main:FindFirstChild("Spin")
	h.tailSpin = tail and tail:FindFirstChild("Spin")
	h.mainC0 = h.mainSpin and h.mainSpin.C0
	h.tailC0 = h.tailSpin and h.tailSpin.C0
	h.strobes = {}
	for _, d in model:GetChildren() do
		if d.Name == "Strobe" and d:IsA("BasePart") then
			table.insert(h.strobes, d)
			d.Color = rgb(L.Strobe.Colors[(#h.strobes - 1) % #L.Strobe.Colors + 1])
			d.Transparency = 1
		end
	end
	-- the searchlight's pool: an unseen part on the ground under the light, with the pool's light over it
	-- (HeliConfig.Light.Searchlight; off since 2026-11-14: nothing of it is built)
	local pool = if L.Searchlight then Instance.new("Part") else nil
	if pool then
	pool.Name = "Pool"
	pool.Size = Vector3.new(1, 1, 1)
	pool.Transparency = 1
	pool.Anchored = true
	pool.CanCollide, pool.CanQuery, pool.CanTouch = false, false, false
	pool.CastShadow = false
	pool.TopSurface, pool.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	pool.CFrame = root.CFrame
	pool.Parent = model
	h.pool = pool
	local a1 = Instance.new("Attachment")
	a1.Parent = pool
	local glow = Instance.new("PointLight")
	glow.Color = rgb(L.Color)
	glow.Brightness = L.PoolBrightness
	glow.Range = L.PoolRange
	glow.Shadows = false
	glow.Parent = a1
	a1.CFrame = CFrame.new(0, 12, 0)
	h.glow = glow
	end
	local a0 = if pool then root:FindFirstChild("Light") else nil
	if pool and a0 and a0:IsA("Attachment") then
		local floor = Instance.new("Attachment")
		floor.Parent = pool
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a0, floor
		beam.Width0, beam.Width1 = L.BeamWidth[1], L.BeamWidth[2]
		beam.Color = ColorSequence.new(rgb(L.Color))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, L.BeamAlpha), NumberSequenceKeypoint.new(1, math.min(1, L.BeamAlpha + 0.2)) })
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Parent = pool
		h.beam = beam
	end
	-- the rope (off until the server says it is out)
	local r0 = root:FindFirstChild("Rope")
	if r0 and r0:IsA("Attachment") then
		local foot = Instance.new("Part")
		foot.Name = "RopeFoot"
		foot.Size = Vector3.new(1, 1, 1)
		foot.Transparency = 1
		foot.Anchored = true
		foot.CanCollide, foot.CanQuery, foot.CanTouch = false, false, false
		foot.CastShadow = false
		foot.CFrame = root.CFrame
		foot.Parent = model
		local r1 = Instance.new("Attachment")
		r1.Parent = foot
		local rope = Instance.new("Beam")
		rope.Attachment0, rope.Attachment1 = r0, r1
		rope.Width0, rope.Width1 = 0.4, 0.4
		rope.Color = ColorSequence.new(Color3.fromRGB(34, 32, 30))
		rope.Transparency = NumberSequence.new(0)
		rope.LightEmission = 0
		rope.LightInfluence = 1
		rope.FaceCamera = true
		rope.Segments = 1
		rope.Enabled = false
		rope.Parent = foot
		h.rope, h.ropeFoot = rope, foot
	end
	-- the sounds (a running game only: an edit-mode check leaves no Sounds behind)
	if RunService:IsRunning() then
		local at: Instance = root:FindFirstChild("Sound") or root
		local group = sfxGroup()
		local rotor = Instance.new("Sound")
		rotor.Name = "Rotor"
		rotor.SoundId = S.Rotor
		rotor.Looped = true
		rotor.Volume = S.RotorVolume
		rotor.RollOffMode = Enum.RollOffMode.InverseTapered
		rotor.RollOffMinDistance = S.RotorNear
		rotor.RollOffMaxDistance = S.RotorFar
		rotor.SoundGroup = group
		rotor.Parent = at
		rotor:Play()
		if ownCalls() then
			h.radio = {}
			for i, id in S.Radio do
				local s = Instance.new("Sound")
				s.Name = "Radio" .. i
				s.SoundId = id
				s.Volume = S.RadioVolume
				s.RollOffMode = Enum.RollOffMode.InverseTapered
				s.RollOffMinDistance = S.RotorNear * 2
				s.RollOffMaxDistance = S.RadioFar
				s.SoundGroup = group
				s.Parent = at
				table.insert(h.radio, s)
			end
		end
	end
	local now = os.clock()
	if ownCalls() then
		h.radioAt = now + rng:NextNumber(S.RadioEvery[1], S.RadioEvery[2]) * 0.5
	end
	h.flashAt = now + rng:NextNumber(L.Flash.Every[1], L.Flash.Every[2])
	h.spin = rng:NextNumber(0, 6)
	model.Parent = effects()
end

local function remove(h: any)
	if h.model then
		h.model:Destroy()
		h.model = nil
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Reports and frames
---------------------------------------------------------------------------------------------------------------------
-- (serverTime, how many are after me, rows { slot, mode, pos, vel, floor | false, hover | false, rope | false, leaveTo | false })
function C.onReport(t: number, n: number, rows: { any }, s: number?)
	if type(rows) ~= "table" then
		return
	end
	lastReport = os.clock()
	count = tonumber(n) or 0
	stars = tonumber(s)
	local age = math.clamp(workspace:GetServerTimeNow() - (tonumber(t) or 0), 0, 1)
	local seen = {}
	for _, row in rows do
		local slot, mode, pos, vel = row[1], row[2], row[3], row[4]
		if type(slot) == "number" and typeof(pos) == "Vector3" and typeof(vel) == "Vector3" then
			-- (a leaving one keeps its own row: the same slot may be taken again by a new one)
			local key = if mode == "leave" then -slot else slot
			seen[key] = true
			local h = helis[key]
			if not h and mode == "leave" and helis[slot] then
				h = helis[slot] -- it has just turned away
				helis[slot] = nil
				helis[key] = h
			end
			local at = pos + vel * age
			if not h then
				h = { slot = slot, pos = at, vel = vel, err = Vector3.zero, yaw = math.atan2(-vel.X, -vel.Z), pitch = 0 }
				helis[key] = h
			else
				local off = at - h.pos
				if off.Magnitude > SNAP then
					h.pos, h.err = at, Vector3.zero
				else
					h.err = off
				end
				h.vel = h.vel:Lerp(vel, 0.5)
			end
			h.mode = mode
			h.floor = if type(row[5]) == "number" then row[5] else nil
			h.hover = if typeof(row[6]) == "Vector3" then row[6] else nil
			h.ropeTo = if typeof(row[7]) == "Vector3" then row[7] else nil
			h.leaveTo = if typeof(row[8]) == "Vector3" then row[8] else nil
		end
	end
	for key, h in helis do
		if not seen[key] then
			remove(h)
			helis[key] = nil
		end
	end
end

local function approach(a: number, b: number, k: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * math.clamp(k, 0, 1)
end

function C.step(dt: number)
	if next(helis) == nil then
		return
	end
	local now = os.clock()
	if now - lastReport > STALE then
		for key, h in helis do
			remove(h)
			helis[key] = nil
		end
		return
	end
	local F, L, S = H.Fly, H.Light, H.Sounds
	local t = workspace:GetServerTimeNow()
	local flyDt = math.min(dt, 0.1) -- (a hitch: no long leap; the report's difference is eased out after)
	local tpos, tvel = target()
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else (tpos or Vector3.zero)
	for _, h in helis do
		-- the flight, as the server flies it, and the last report's difference eased out
		if h.mode == "leave" then
			H.step(h, h.leaveTo or h.pos, Vector3.zero, nil, flyDt, stars)
		elseif h.mode == "rappel" and h.hover then
			H.step(h, h.hover, Vector3.zero, nil, flyDt, H.Rappel.Fly)
		elseif tpos then
			H.step(h, H.goal(tpos, h.slot, math.max(1, count), t), tvel, h.floor, flyDt, stars)
		end
		local fix = h.err * math.min(1, dt * 3)
		h.pos += fix
		h.err -= fix
		if not h.model and not h.tried then
			h.tried = true
			local ok, err = pcall(build, h)
			if not ok then
				warn("[Heli] build:", err)
			end
		end
		local root: BasePart? = h.root
		if not (h.model and root) then
			continue
		end
		if (h.pos - eye).Magnitude > L.Within then
			if h.model.Parent then
				h.model.Parent = nil
			end
			continue
		elseif not h.model.Parent then
			h.model.Parent = effects()
		end
		-- its nose: the way it flies; hovering, toward me
		local hv = Vector3.new(h.vel.X, 0, h.vel.Z)
		local speed = hv.Magnitude
		local face = if speed > 14 then hv elseif tpos then Vector3.new(tpos.X - h.pos.X, 0, tpos.Z - h.pos.Z) else hv
		if face.Magnitude > 1 then
			h.yaw = approach(h.yaw, math.atan2(-face.X, -face.Z), dt * 2.5)
		end
		h.pitch += (math.min(F.TiltMax, speed * F.Tilt) - h.pitch) * math.min(1, dt * 2)
		root.CFrame = CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0) * CFrame.Angles(-h.pitch, 0, 0)
		h.spin += dt
		if h.mainSpin then
			h.mainSpin.C0 = h.mainC0 * CFrame.Angles(0, h.spin * MAIN_SPIN, 0)
		end
		if h.tailSpin then
			h.tailSpin.C0 = h.tailC0 * CFrame.Angles(h.spin * TAIL_SPIN, 0, 0)
		end
		-- strobes
		local ph = (now + h.slot * 0.37) % L.Strobe.Period
		for i, s in h.strobes do
			local on = ((ph + i * 0.19) % L.Strobe.Period) < L.Strobe.On
			local want = if on then 0 else 1
			if s.Transparency ~= want then
				s.Transparency = want
			end
		end
		-- the searchlight: on me (the rappel: where he lands), blinking off now and then
		local aim = if h.mode == "rappel" and h.hover then h.hover - Vector3.new(0, H.Rappel.Height, 0) else tpos
		local lit = h.mode ~= "leave" and aim ~= nil
		if lit and now >= h.flashAt then
			local k = (now - h.flashAt) / L.Flash.Off
			if k >= L.Flash.Times * 2 - 1 then
				h.flashAt = now + rng:NextNumber(L.Flash.Every[1], L.Flash.Every[2])
			elseif math.floor(k) % 2 == 0 then
				lit = false
			end
		end
		if h.pool then
			if aim then
				h.poolAt = if h.poolAt then h.poolAt:Lerp(aim, math.min(1, dt * L.Lag)) else aim
				h.pool.CFrame = CFrame.new(h.poolAt)
			end
			if h.beam and h.beam.Enabled ~= lit then
				h.beam.Enabled = lit
			end
			if h.glow and h.glow.Enabled ~= lit then
				h.glow.Enabled = lit
			end
		end
		-- the rope
		if h.rope then
			local out = h.ropeTo ~= nil
			if out then
				h.ropeFoot.CFrame = CFrame.new(h.ropeTo)
			end
			if h.rope.Enabled ~= out then
				h.rope.Enabled = out
			end
		end
		-- the radio
		if h.radio and now >= h.radioAt and h.mode ~= "leave" then
			h.radioAt = now + rng:NextNumber(S.RadioEvery[1], S.RadioEvery[2])
			local s = h.radio[rng:NextInteger(1, #h.radio)]
			if s then
				s:Play()
			end
		end
	end
end

function C.state(): any
	return { helis = helis, count = count }
end

function HeliController:Init() end

function HeliController:Start()
	Net.listen("Heli", function(t: number, n: number, rows: any, s: any)
		local ok, err = pcall(C.onReport, t, n, rows, s)
		if not ok then
			warn("[Heli]", err)
		end
	end)
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, err = pcall(C.step, dt)
		if not ok then
			warn("[Heli]", err)
		end
	end)
end

return HeliController
