--!strict
-- FriendNpcService: the AI friends — your tutorial partner, and the AI crews
-- that ride along when the server is quiet. Each is a real R15 character built
-- from a HumanoidDescription (catalog hair + outfit), kept in Workspace.NPCs.
-- NPCs have no client, so their animations (sitting, waving) are played from
-- the server through the Animator, which replicates to everyone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local FriendNpcService = {}

local folder: Folder
local descriptions: { [string]: HumanoidDescription } = {}
local npcs: { [Model]: { tracks: { [string]: AnimationTrack } } } = {}

local ANIMS = {
	Sit = "rbxassetid://2506281703",
	Idle = "rbxassetid://507766388",
	Wave = "rbxassetid://507770239",
	Cheer = "rbxassetid://507770677",
	Dance = "rbxassetid://507771019",
}

local function lookByName(name: string)
	for _, l in Config.Friends do
		if l.name == name then
			return l
		end
	end
	return Config.Friends[1]
end

local function describe(look): HumanoidDescription
	local cached = descriptions[look.name]
	if cached then
		return cached
	end
	local d = Instance.new("HumanoidDescription")
	d.HairAccessory = tostring(look.hair)
	d.Shirt = look.shirt
	d.Pants = look.pants
	for _, k in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(d :: any)[k] = look.skin
	end
	descriptions[look.name] = d
	return d
end

-- Builds the named friend at `cframe`. Returns the model (Humanoid inside).
function FriendNpcService:Create(name: string, cframe: CFrame, displayName: string?): Model
	local look = lookByName(name)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(describe(look), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[FriendNpcService] avatar load failed, using a plain rig:", model)
		model = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end
	local m = model :: Model
	m.Name = displayName or look.name
	local animate = m:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayName = displayName or look.name
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.NameDisplayDistance = 60
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	m:SetAttribute("Friend", look.name)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	m:PivotTo(cframe)
	m.Parent = folder
	npcs[m] = { tracks = {} }
	m.Destroying:Connect(function()
		npcs[m] = nil
	end)
	return m
end

-- Plays (or stops, with nil) one of the looping/one-shot friend animations.
function FriendNpcService:Play(model: Model, anim: string?, looped: boolean?)
	local st = npcs[model]
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not st or not hum then
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	for name, track in st.tracks do
		if name ~= anim and track.Looped then
			track:Stop(0.2)
		end
	end
	if not anim then
		return
	end
	local track = st.tracks[anim]
	if not track then
		local a = Instance.new("Animation")
		a.AnimationId = ANIMS[anim]
		track = (animator :: Animator):LoadAnimation(a)
		st.tracks[anim] = track
	end
	assert(track)
	track.Looped = looped == true
	track:Play(0.2)
end

function FriendNpcService:Init()
	folder = workspace:FindFirstChild("NPCs") :: Folder
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "NPCs"
		folder.Parent = workspace
	end
end

function FriendNpcService:Start() end

return FriendNpcService
