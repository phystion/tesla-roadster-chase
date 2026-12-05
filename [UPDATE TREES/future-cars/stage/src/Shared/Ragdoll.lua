--!strict
-- Ragdoll (feel agent, 2026-10-21): turns a character's joints into limited ball sockets and
-- back. Run on the SERVER so every client sees it (the owner's client keeps simulating the
-- body: it owns its character's physics). Handles both joint kinds avatars use: Motor6D and
-- the avatar joint upgrade's AnimationConstraint (same names, see DriverPose.isJoint).
--   Ragdoll.rig(character) -> bool     joints off, BallSocketConstraints on, limbs collide
--   Ragdoll.unrig(character)           everything back as it was
--   Ragdoll.isRigged(character) -> bool
-- The root joint (anything touching HumanoidRootPart) stays, so the root rides the torso and
-- the camera follows. Limbs go into collision group "Ragdoll" (only the world, never each
-- other, cars or characters), so they tumble on the ground without jittering against
-- themselves. Humanoid.RequiresNeck is turned off while rigged (a disabled Neck kills).

local PhysicsService = game:GetService("PhysicsService")

local Ragdoll = {}

local GROUP = "Ragdoll"
local FOLDER = "RE_Ragdoll"

-- cone (degrees) and twist (+-degrees) per joint name; R15 and R6 names
local LIMITS: { [string]: { number } } = {
	Neck = { 35, 30 },
	Waist = { 25, 15 },
	LeftShoulder = { 85, 40 },
	RightShoulder = { 85, 40 },
	["Left Shoulder"] = { 85, 40 },
	["Right Shoulder"] = { 85, 40 },
	LeftElbow = { 70, 10 },
	RightElbow = { 70, 10 },
	LeftWrist = { 35, 10 },
	RightWrist = { 35, 10 },
	LeftHip = { 55, 25 },
	RightHip = { 55, 25 },
	["Left Hip"] = { 55, 25 },
	["Right Hip"] = { 55, 25 },
	LeftKnee = { 65, 8 },
	RightKnee = { 65, 8 },
	LeftAnkle = { 30, 10 },
	RightAnkle = { 30, 10 },
}
local DEFAULT_LIMIT = { 45, 20 }

local function isJoint(d: Instance): boolean
	return d:IsA("Motor6D") or d:IsA("AnimationConstraint")
end

-- the joint's two parts and its frame in each (Part0 * c0 == Part1 * c1 at rest)
local function frames(j: Instance): (BasePart?, BasePart?, CFrame?, CFrame?)
	if j:IsA("Motor6D") then
		return j.Part0, j.Part1, j.C0, j.C1
	elseif j:IsA("AnimationConstraint") then
		local a0, a1 = j.Attachment0, j.Attachment1
		if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
			return a0.Parent :: BasePart, a1.Parent :: BasePart, a0.CFrame, a1.CFrame
		end
	end
	return nil, nil, nil, nil
end

local groupReady = false
local function ensureGroup()
	if groupReady then
		return
	end
	groupReady = true
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(GROUP) then
			PhysicsService:RegisterCollisionGroup(GROUP)
		end
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable(GROUP, g.name, g.name == "Default")
		end
	end)
end

-- The server registers the group as it starts (RagdollService, 2026-11-20): a client can't register one, and since the
-- pedestrians (PedController) a client rigs bodies of its own before the server has ever rigged a player.
Ragdoll.ensureGroup = ensureGroup

function Ragdoll.isRigged(char: Model): boolean
	return char:FindFirstChild(FOLDER) ~= nil
end

function Ragdoll.rig(char: Model): boolean
	if Ragdoll.isRigged(char) then
		return true
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then
		return false
	end
	ensureGroup()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	hum:SetAttribute("RE_RequiresNeck", hum.RequiresNeck)
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	local limbs: { [BasePart]: boolean } = {}
	for _, j in char:GetDescendants() do
		if not isJoint(j) or (j :: any).Enabled == false then
			continue
		end
		local p0, p1, c0, c1 = frames(j)
		if not p0 or not p1 or not c0 or not c1 or p0 == root or p1 == root then
			continue
		end
		-- the cone points along the limb: from the joint to Part1's centre (in the joint frame)
		local toCentre = (c1 :: CFrame):VectorToObjectSpace(-(c1 :: CFrame).Position)
		local axis = if toCentre.Magnitude > 0.05 then toCentre.Unit else Vector3.new(0, -1, 0)
		local perp = if math.abs(axis.Y) < 0.9 then axis:Cross(Vector3.yAxis).Unit else axis:Cross(Vector3.xAxis).Unit
		local R = CFrame.fromMatrix(Vector3.zero, axis, perp)
		local a0 = Instance.new("Attachment")
		a0.Name = "RE_RagA0"
		a0.CFrame = c0 * R
		a0.Parent = p0
		local a1 = Instance.new("Attachment")
		a1.Name = "RE_RagA1"
		a1.CFrame = c1 * R
		a1.Parent = p1
		local lim = LIMITS[j.Name] or DEFAULT_LIMIT
		local bs = Instance.new("BallSocketConstraint")
		bs.Name = "RE_Rag_" .. j.Name
		bs.Attachment0 = a0
		bs.Attachment1 = a1
		bs.LimitsEnabled = true
		bs.UpperAngle = lim[1]
		bs.TwistLimitsEnabled = true
		bs.TwistLowerAngle = -lim[2]
		bs.TwistUpperAngle = lim[2]
		bs.Restitution = 0
		bs.Parent = folder
		-- keep what to clean up together
		local tagA0 = Instance.new("ObjectValue")
		tagA0.Name = "Att"
		tagA0.Value = a0
		tagA0.Parent = bs
		local tagA1 = Instance.new("ObjectValue")
		tagA1.Name = "Att"
		tagA1.Value = a1
		tagA1.Parent = bs
		local tagJ = Instance.new("ObjectValue")
		tagJ.Name = "Joint"
		tagJ.Value = j
		tagJ.Parent = bs;
		(j :: any).Enabled = false
		limbs[p0] = true
		limbs[p1] = true
	end
	for part in limbs do
		if part ~= root then
			part:SetAttribute("RE_RagCollide", part.CanCollide)
			part:SetAttribute("RE_RagGroup", part.CollisionGroup)
			part.CanCollide = true
			part.CollisionGroup = GROUP
		end
	end
	folder.Parent = char
	return true
end

function Ragdoll.unrig(char: Model)
	local folder = char:FindFirstChild(FOLDER)
	if not folder then
		return
	end
	for _, bs in folder:GetChildren() do
		for _, v in bs:GetChildren() do
			if v:IsA("ObjectValue") and v.Value then
				if v.Name == "Joint" then
					(v.Value :: any).Enabled = true
				elseif v.Name == "Att" then
					v.Value:Destroy()
				end
			end
		end
	end
	folder:Destroy()
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("RE_RagGroup") ~= nil then
			d.CanCollide = d:GetAttribute("RE_RagCollide") == true
			d.CollisionGroup = d:GetAttribute("RE_RagGroup") :: string
			d:SetAttribute("RE_RagCollide", nil)
			d:SetAttribute("RE_RagGroup", nil)
		end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local rn = hum:GetAttribute("RE_RequiresNeck")
		if rn ~= nil then
			hum.RequiresNeck = rn == true
			hum:SetAttribute("RE_RequiresNeck", nil)
		end
	end
end

return Ragdoll
