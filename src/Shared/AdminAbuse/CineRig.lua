--!strict
-- CineRig: an R15 model posed by keyframes, Moon Animator style, with no uploaded animation: tracks of joint angles in Luau
-- tables (Shared/AdminAbuse/CineClips) driven through joint Transforms.
-- Avatars made by Players:CreateHumanoidModel* have AnimationConstraint + BallSocket joints: physics joints, which would lag
-- behind a root moved at 120 studs/s. Rig.new turns each into a Motor6D from its two attachments, so the whole body follows
-- its anchored root exactly (and nothing here is simulated: Massless, no collisions, no Animator, no state machine).
--   local model = Rig.fromUser(userId) / Rig.fromColors({ head, torso, arms, legs }) / Rig.fromCharacter(player)
--   local rig = Rig.new(model, parent)
--   rig:setBase({ [joint] = CFrame })     the pose the clips are relative to (DriverPose's seat; {} = standing)
--   rig:play(clip, t)                     writes every joint: base x the clip's angles at t (t wraps if clip.loop)
--   rig:place(cf)                         where the root goes this frame; rig.offset = the clip's own Root track
--   rig:setFace(name, v), rig:blink(t)    FaceControls (a dynamic head's real face): change-only; a clip's own `face` keys play in rig:play
--   rig:show(bool) rig:destroy()
--   rig.standY                            the root's height over the ground when standing

local Players = game:GetService("Players")

local Rig = {}
Rig.__index = Rig

function Rig.fromUser(userId: number): Model?
	local ok, model = pcall(function()
		local desc = Players:GetHumanoidDescriptionFromUserId(userId)
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		return model
	end
	warn("[CineRig] no avatar for", userId, model)
	return nil
end

-- A plain R15 in colours (officers, the chief, the stand-in passenger).
function Rig.fromColors(c: any): Model?
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = c.head
		desc.TorsoColor = c.torso
		desc.LeftArmColor = c.arms
		desc.RightArmColor = c.arms
		desc.LeftLegColor = c.legs
		desc.RightLegColor = c.legs
		if c.face then
			desc.Face = c.face
		end
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		return model
	end
	warn("[CineRig] no stock rig:", model)
	return nil
end

-- A dressed R15 from Config.CastLooks: { head, shirt, pants, hair, hat, skin, suit, legs }; body: body parts by HumanoidDescription name.
function Rig.fromLook(l: any, body: { [string]: number }?): Model?
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		for part, id in body or {} do
			(desc :: any)[part] = id
		end
		desc.HeadColor = l.skin
		desc.TorsoColor = l.suit
		desc.LeftArmColor = l.suit
		desc.RightArmColor = l.suit
		desc.LeftLegColor = l.legs
		desc.RightLegColor = l.legs
		desc.Head = l.head or 0
		desc.Shirt = l.shirt or 0
		desc.Pants = l.pants or 0
		desc.HairAccessory = if l.hair then tostring(l.hair) else ""
		desc.HatAccessory = if l.hat then tostring(l.hat) else ""
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		return model
	end
	warn("[CineRig] no dressed rig:", model)
	return Rig.fromColors({ head = l.skin, torso = l.suit, arms = l.suit, legs = l.legs })
end

-- Last resort for the player: a copy of the character they stand in.
function Rig.fromCharacter(player: Player): Model?
	local char = player.Character
	if not char or not char:FindFirstChild("UpperTorso") then
		return nil
	end
	local was = char.Archivable
	char.Archivable = true
	local ok, clone = pcall(function()
		return char:Clone()
	end)
	char.Archivable = was
	return if ok then clone else nil
end

local JOINT_CLASSES = { Motor6D = true, AnimationConstraint = true }

function Rig.new(model: Model, parent: Instance?): any
	local self = setmetatable({}, Rig) :: any
	self.model = model
	self.joints = {} :: { [string]: Motor6D }
	self.base = {} :: { [string]: CFrame }
	self.offset = CFrame.identity
	self.shown = true
	self.parts = {} :: { BasePart }
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Tool") or d:IsA("ForceField") or d:IsA("BallSocketConstraint") then
			d:Destroy()
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
		hum.AutoRotate = false
		hum.BreakJointsOnDeath = false
		pcall(function()
			hum.EvaluateStateMachine = false
		end)
		pcall(function()
			hum.RequiresNeck = false
		end)
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			animator:Destroy()
		end
	end
	self.hum = hum
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			d.Anchored = d.Name == "HumanoidRootPart"
			d.LocalTransparencyModifier = 0
			table.insert(self.parts, d)
		end
	end
	-- every joint a rigid Motor6D (see the header)
	for _, d in model:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 then
				local m = Instance.new("Motor6D")
				m.Name = d.Name
				m.Part0 = a0.Parent :: BasePart
				m.Part1 = a1.Parent :: BasePart
				m.C0 = a0.CFrame
				m.C1 = a1.CFrame
				m.Parent = a1.Parent
			end
			d:Destroy()
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			self.joints[d.Name] = d
		end
	end
	self.root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = model:FindFirstChild("Head")
	self.fc = head and head:FindFirstChildOfClass("FaceControls")
	self.faceNow = {} :: { [string]: number }
	self.faceSeen = {} :: { [string]: boolean }
	-- names a clip doesn't own: the blink, and whatever else CineCast drives by hand (the chief's mouth)
	self.faceSkip = { LeftEyeClosed = true, RightEyeClosed = true } :: { [string]: boolean }
	-- each person blinks in their own time
	self.blinkEvery = 2.6 + (#model.Name % 7) * 0.17 + math.random() * 0.9
	self.blinkOff = math.random() * 3
	if parent then
		model.Parent = parent
	end
	self:measure()
	return self
end

-- Standing height: root centre over the soles. And where the head is at rest, in the root's frame (a lens set from someone's face: Director camFace).
function Rig:measure()
	local root = self.root
	local lowest = math.huge
	for _, name in { "LeftFoot", "RightFoot" } do
		local f = self.model:FindFirstChild(name)
		if f and f:IsA("BasePart") then
			lowest = math.min(lowest, f.Position.Y - f.Size.Y / 2)
		end
	end
	self.standY = if lowest < math.huge and root then root.Position.Y - lowest else 3
	local head = self.model:FindFirstChild("Head")
	if root and head and head:IsA("BasePart") then
		self.headRest = root.CFrame:PointToObjectSpace(head.Position)
	end
end

function Rig:setBase(map: { [string]: CFrame })
	self.base = map
end

local function ease(kind: any, x: number): number
	if kind == nil then
		return x * x * (3 - 2 * x) -- soft in and out, as a keyframe tool's default
	elseif kind == "lin" then
		return x
	elseif kind == "out" then
		return 1 - (1 - x) * (1 - x)
	elseif kind == "in" then
		return x * x
	elseif kind == "snap" then
		return 1 - (1 - x) ^ 4
	elseif kind == "back" then
		local c = 1.70158
		local y = x - 1
		return 1 + (c + 1) * y * y * y + c * y * y
	end
	return x
end

-- The pose of one track at t: keys are { time, rx, ry, rz, ease } (degrees), each key's ease leads INTO it.
local function sample(track: { any }, t: number): (number, number, number)
	local n = #track
	if t <= track[1][1] then
		local k = track[1]
		return k[2], k[3], k[4]
	end
	for i = 2, n do
		local b = track[i]
		if t <= b[1] then
			local a = track[i - 1]
			local u = ease(b[5], (t - a[1]) / math.max(1e-4, b[1] - a[1]))
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
		end
	end
	local k = track[n]
	return k[2], k[3], k[4]
end
Rig.sample = sample

local RAD = math.rad

local faceNames: { [string]: boolean } = {} -- is it a real FaceControls property? (asked once per name)

function Rig:setFace(name: string, v: number)
	local fc = self.fc
	if not fc or self.faceNow[name] == v then
		return
	end
	local known = faceNames[name]
	if known == nil then
		known = pcall(function()
			return (fc :: any)[name]
		end)
		faceNames[name] = known
		if not known then
			warn("[CineRig] no such face control:", name)
		end
	end
	if known then
		self.faceNow[name] = v;
		(fc :: any)[name] = v
	end
end

-- A clip's `face` keys: { { time, { JawDrop = 0.6, ... } }, ... }; anything it doesn't name eases back to nothing at once.
function Rig:_playFace(clip: any, t: number)
	if not self.fc then
		return
	end
	local keys = clip and clip.face
	local seen = self.faceSeen
	if keys then
		local a, b = keys[1], keys[#keys]
		if t <= a[1] then
			b = a
		elseif t >= b[1] then
			a = b
		else
			for i = 2, #keys do
				if t <= keys[i][1] then
					a, b = keys[i - 1], keys[i]
					break
				end
			end
		end
		local x = if a == b then 0 else ease(nil, (t - a[1]) / math.max(1e-4, b[1] - a[1]))
		for name, v0 in a[2] do
			if not self.faceSkip[name] then
				local v1 = b[2][name] or 0
				self:setFace(name, v0 + (v1 - v0) * x)
				seen[name] = true
			end
		end
		for name, v1 in b[2] do
			if a[2][name] == nil and not self.faceSkip[name] then
				self:setFace(name, v1 * x)
				seen[name] = true
			end
		end
	end
	for name, v in self.faceNow do
		if v ~= 0 and not seen[name] and not self.faceSkip[name] then
			self:setFace(name, 0)
		end
	end
	table.clear(seen)
end

-- A blink now and then: t is the film's time, so any frame is the same frame.
function Rig:blink(t: number)
	if self.fc then
		local x = (t + self.blinkOff) % self.blinkEvery
		local v = if x < 0.15 then math.sin(x / 0.15 * math.pi) else 0
		self:setFace("LeftEyeClosed", v)
		self:setFace("RightEyeClosed", v)
	end
end

function Rig:play(clip: any, t: number)
	local base, joints = self.base, self.joints
	local tracks = clip and clip.tracks
	if clip and clip.loop and clip.len then
		t = t % clip.len
	end
	for name, joint in joints do
		local b = base[name] or CFrame.identity
		local track = tracks and tracks[name]
		if track then
			local rx, ry, rz = sample(track, t)
			joint.Transform = b * CFrame.Angles(RAD(rx), RAD(ry), RAD(rz))
		else
			joint.Transform = b
		end
	end
	-- Root track: { time, x, y, z, ease } studs in the rig's own frame
	local rootTrack = tracks and tracks.Offset
	if rootTrack then
		local x, y, z = sample(rootTrack, t)
		self.offset = CFrame.new(x, y, z)
	else
		self.offset = CFrame.identity
	end
	self:_playFace(clip, t)
end

function Rig:place(cf: CFrame)
	self.root.CFrame = cf * self.offset
end

function Rig:show(on: boolean)
	if self.shown == on then
		return
	end
	self.shown = on
	local k = if on then 0 else 1
	for _, p in self.parts do
		p.LocalTransparencyModifier = k
	end
end

-- Any part or accessory added after Rig.new (a chief's tie, a phone)
function Rig:adopt(p: BasePart)
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	table.insert(self.parts, p)
end

function Rig:destroy()
	self.model:Destroy()
end

Rig.JOINT_CLASSES = JOINT_CLASSES

return Rig
