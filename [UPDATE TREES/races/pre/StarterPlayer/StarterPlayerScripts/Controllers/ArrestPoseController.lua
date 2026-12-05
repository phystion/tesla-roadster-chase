--!nonstrict
-- ArrestPoseController: the arrest animation, drawn procedurally on every client (no
-- animation assets: third-party ids don't load in a group game). A cuffed player
-- (attribute Cuffed, CuffedAt = server time) first raises both hands (HANDS_UP seconds),
-- then brings them down behind the back, and keeps them there while being cuffed and
-- while the BUSTED result shows. The pose overrides the shoulder and elbow Motor6D.Transform
-- after the Animator has run (PreSimulation), so walking legs keep animating. R15 and R6.
-- AI police officers (tag AIOfficer, ArrestService) have no Animate script: they run procedurally here
-- (2026-11-03, user: "police make them have like a running animation": a forward lean, high knees, bent arms pumping,
-- a bob, by their speed) and their model attribute Pose ("reach" at the door, "pull", "hold") takes over the arms. Another player's officer (2026-10-29,
-- Shared/CopView: only your own police are shown) is hidden on this client, not animated, and
-- my car and I pass through it.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local CopView = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CopView"))

local ArrestPoseController = {}

local HANDS_UP = 0.85 -- seconds with both hands up
local TO_BACK = 0.6 -- seconds to swing them behind the back
local rad = math.rad

-- R15 joint poses (joint-space rotations): {shoulder, elbow}
local R15 = {
	up = {
		right = { CFrame.Angles(rad(172), 0, rad(-12)), CFrame.Angles(rad(12), 0, 0) },
		left = { CFrame.Angles(rad(172), 0, rad(12)), CFrame.Angles(rad(12), 0, 0) },
	},
	back = {
		right = { CFrame.Angles(rad(-28), rad(-10), rad(-24)), CFrame.Angles(rad(62), 0, 0) },
		left = { CFrame.Angles(rad(-28), rad(10), rad(24)), CFrame.Angles(rad(62), 0, 0) },
	},
}
-- R6 shoulders turn about their joint Z axis (the old Animate script's DesiredAngle)
local R6 = {
	up = { right = CFrame.Angles(0, 0, rad(170)), left = CFrame.Angles(0, 0, rad(-170)) },
	back = { right = CFrame.Angles(0, 0, rad(-32)), left = CFrame.Angles(0, 0, rad(32)) },
}

-- A joint: a Motor6D or, on Roblox's newer R15 rigs, an AnimationConstraint of the same name (2026-11-03: found with the
-- officers, whose limbs had never moved here, and the hands-up pose, since only Motor6Ds were looked for). Both have .Transform.
local function isJoint(x: Instance?): boolean
	return x ~= nil and (x:IsA("Motor6D") or x:IsA("AnimationConstraint"))
end

type Joints = { rs: any?, ls: any?, re: any?, le: any?, r6: boolean }
local cache: { [Model]: Joints } = {}

local function joints(char: Model): Joints
	local j = cache[char]
	if j then
		return j
	end
	local function m(parent: string, name: string): any?
		local p = char:FindFirstChild(parent)
		local x = p and p:FindFirstChild(name)
		return if isJoint(x) then x else nil
	end
	local torso = char:FindFirstChild("Torso")
	if torso then
		j = { rs = m("Torso", "Right Shoulder"), ls = m("Torso", "Left Shoulder"), r6 = true }
	else
		j = {
			rs = m("RightUpperArm", "RightShoulder"),
			ls = m("LeftUpperArm", "LeftShoulder"),
			re = m("RightLowerArm", "RightElbow"),
			le = m("LeftLowerArm", "LeftElbow"),
			r6 = false,
		}
	end
	cache[char] = j
	char.Destroying:Connect(function()
		cache[char] = nil
	end)
	return j
end

local function ease(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function pose(char: Model, t: number)
	local j = joints(char)
	-- 0 = hands up, 1 = hands behind the back; the first few frames ease up from the idle
	local k = if t < HANDS_UP then 0 else ease((t - HANDS_UP) / TO_BACK)
	local rise = ease(t / 0.25)
	if j.r6 then
		local function set(m: any?, up: CFrame, back: CFrame)
			if m then
				local target = up:Lerp(back, k)
				m.Transform = m.Transform:Lerp(target, if k > 0 then 1 else rise)
			end
		end
		set(j.rs, R6.up.right, R6.back.right)
		set(j.ls, R6.up.left, R6.back.left)
	else
		local function set(m: any?, up: CFrame, back: CFrame)
			if m then
				local target = up:Lerp(back, k)
				m.Transform = m.Transform:Lerp(target, if k > 0 then 1 else rise)
			end
		end
		set(j.rs, R15.up.right[1], R15.back.right[1])
		set(j.ls, R15.up.left[1], R15.back.left[1])
		set(j.re, R15.up.right[2], R15.back.right[2])
		set(j.le, R15.up.left[2], R15.back.left[2])
	end
end

-- the cuffs click shut as the hands go behind the back (Pro Sound Effects "Locking Wrench 33",
-- a short ratcheting snap), positional at the cuffed character
local CUFF_SOUND = "rbxassetid://9116323119"
local cuffPlayed: { [Player]: number } = {}
local function cuffSound(char: Model)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Cuffs"
	s.SoundId = CUFF_SOUND
	s.Volume = 1.3
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 160
	local sfx = game:GetService("SoundService"):FindFirstChild("RoadsterSfx")
	if sfx and sfx:IsA("SoundGroup") then
		s.SoundGroup = sfx
	end
	s.Parent = root
	s:Play()
	game:GetService("Debris"):AddItem(s, 3)
end

local function step()
	local now = workspace:GetServerTimeNow()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char then
			continue
		end
		local at = p:GetAttribute("CuffedAt")
		if type(at) == "number" then
			pose(char, now - at)
			if cuffPlayed[p] ~= at and now - at >= HANDS_UP and now - at < HANDS_UP + 1 then
				cuffPlayed[p] = at
				cuffSound(char)
			end
		elseif cuffPlayed[p] then
			cuffPlayed[p] = nil
		end
	end
end

-- Officer run cycle (stepOfficers) and his arms at the door: shoulder and elbow (radians), a turn out, the body's lean.
local OFFICER_POSE = {
	reach = { shoulder = 1.45, elbow = 0.25, spread = 0.1, lean = -0.3 }, -- leaning in, both arms out to the driver
	pull = { shoulder = 1.0, elbow = 1.1, spread = 0.1, lean = 0.28 }, -- leaning back, arms bent, hauling
	hold = { shoulder = 0.8, elbow = 0.9, spread = 0.05, lean = -0.08 }, -- hands on the suspect
}
local walk: { [Model]: any } = {}
-- the AIOfficer-tagged models, kept current by the tag's signals (2026-10-25 perf pass: GetTagged
-- every frame was ~1 ms per second in Studio, nearly always with no officer around)
local officers: { [Instance]: boolean } = {}
local hiddenOfficers: { [Instance]: boolean } = {}
local function hideOfficer(m: Instance, hide: boolean)
	if (hiddenOfficers[m] == true) == hide then
		return
	end
	hiddenOfficers[m] = if hide then true else nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
			if hide then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false -- (it only lives a few seconds)
			end
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		end
	end
end
local function stepOfficers(dt: number)
	for m in officers do
		if not m:IsA("Model") or not m.Parent then
			continue
		end
		if not CopView.shows(m) then
			hideOfficer(m, true) -- another player's arrest
			continue
		elseif hiddenOfficers[m] then
			hideOfficer(m, false)
		end
		local root = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		local w = walk[m]
		if not w then
			local j = {}
			for _, d in m:GetDescendants() do
				if isJoint(d) then
					j[d.Name] = d
				end
			end
			w = { phase = 0, j = j }
			walk[m] = w
			-- (a joint can arrive after the model does: one look would leave that limb still)
			m.DescendantAdded:Connect(function(d)
				if isJoint(d) then
					j[d.Name] = d
				end
			end)
			m.Destroying:Connect(function()
				walk[m] = nil
			end)
		end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		-- 0 standing .. 1 a full run (a jog at 8 studs/s reads as a smaller run); one stride about 7 studs, capped so a
		-- sprinting officer's legs don't blur
		local run = math.clamp(speed / 14, 0, 1)
		w.phase += dt * math.min(2 * math.pi * speed / 7, 20)
		local s, c = math.sin(w.phase), math.cos(w.phase)
		-- the attribute Pose eases in over the arms and the lean
		local action = m:GetAttribute("Pose")
		w.poseK = (w.poseK or 0) + ((if action then 1 else 0) - (w.poseK or 0)) * math.min(1, dt * 12)
		local k = w.poseK
		local arms = OFFICER_POSE[action or w.lastPose or "hold"] or OFFICER_POSE.hold
		if action then
			w.lastPose = action
		end
		local j = w.j
		local function set(name: string, cf: CFrame)
			local mo = j[name]
			if mo then
				mo.Transform = cf
			end
		end
		local a1 = 1 - k
		-- body: leans into the run, bobs twice a stride, the hips and the chest counter-turn
		set("Root", CFrame.new(0, (-0.18 * run + math.abs(s) * 0.22 * run) * a1, 0) * CFrame.Angles(-0.3 * run * a1 + arms.lean * k, 0.12 * s * run * a1, 0))
		set("Waist", CFrame.Angles(-0.1 * run * a1, -0.26 * s * run * a1, 0))
		set("Neck", CFrame.Angles(0.26 * run * a1, 0.12 * s * run * a1, 0))
		-- legs: a long swing; the knee folds high on the way forward and stays a little bent on the way back
		-- (at the door he plants his feet)
		local legs = run * a1
		set("RightHip", CFrame.Angles((0.25 + s * 1.0) * legs, 0, 0))
		set("LeftHip", CFrame.Angles((0.25 - s * 1.0) * legs, 0, 0))
		set("RightKnee", CFrame.Angles(-(0.3 + 1.35 * math.max(0, c)) * legs, 0, 0))
		set("LeftKnee", CFrame.Angles(-(0.3 + 1.35 * math.max(0, -c)) * legs, 0, 0))
		-- arms: elbows bent about 90 degrees, pumping against the legs
		set("RightShoulder", CFrame.Angles((-s * 0.95 + 0.1) * run * a1 + arms.shoulder * k, 0, -arms.spread * k))
		set("LeftShoulder", CFrame.Angles((s * 0.95 + 0.1) * run * a1 + arms.shoulder * k, 0, arms.spread * k))
		set("RightElbow", CFrame.Angles((0.15 + 1.35 * run) * a1 + arms.elbow * k, 0, 0))
		set("LeftElbow", CFrame.Angles((0.15 + 1.35 * run) * a1 + arms.elbow * k, 0, 0))
	end
end

function ArrestPoseController:Init() end

function ArrestPoseController:Start()
	for _, m in CollectionService:GetTagged("AIOfficer") do
		officers[m] = true
	end
	CollectionService:GetInstanceAddedSignal("AIOfficer"):Connect(function(m)
		officers[m] = true
	end)
	CollectionService:GetInstanceRemovedSignal("AIOfficer"):Connect(function(m)
		officers[m] = nil
		hiddenOfficers[m] = nil
	end)
	RunService.PreSimulation:Connect(function(dt)
		pcall(stepOfficers, dt)
		local ok, err = pcall(step)
		if not ok then
			warn("[ArrestPoseController]", err)
		end
	end)
end

return ArrestPoseController
