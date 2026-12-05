--!strict
-- ShowController: the show on this client. A giant glam head stands on the
-- stage and wears each crew's look while they walk the runway; the camera opens
-- on the runway, then glides in close on the head so everyone can see the look
-- they are rating, and ends on the podium. If it is your crew you strike a pose.
-- The head, its paint and its accessories are client-only.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FaceCanvas = require(Shared.FaceCanvas)
local LookCodec = require(Shared.LookCodec)
local HeadData = require(Shared.HeadData)
local AccessoryKit = require(Shared.AccessoryKit)

local Store = require(script.Parent.Parent.UI.Store)

local player = Players.LocalPlayer

local ShowController = {}

local bigHead: Model? = nil
local headPart: MeshPart? = nil
local canvas: any = nil
local accModel: Model? = nil
local spin = 0
local poseTrack: AnimationTrack? = nil
local baseCF = CFrame.new()

local HEAD_SCALE = 7

local function marker(name: string): BasePart?
	local town = workspace:FindFirstChild("Town")
	local markers = town and town:FindFirstChild("Markers")
	return markers and markers:FindFirstChild(name) :: BasePart?
end

local function cleanup()
	if accModel then
		accModel:Destroy()
		accModel = nil
	end
	if canvas then
		canvas:Destroy()
		canvas = nil
	end
	if bigHead then
		bigHead:Destroy()
		bigHead = nil
	end
	headPart = nil
	Store.set("showShot", nil)
end

local function buildHead()
	if bigHead then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("GlamHead") :: Model?
	local spot = marker("HeadSpot")
	if not template or not spot then
		return
	end
	local m = template:Clone()
	m:ScaleTo(HEAD_SCALE)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	local cam = marker("ShowCam")
	-- the face (about 60% up the model) sits on the HeadSpot marker
	local base = spot.Position - Vector3.new(0, m:GetExtentsSize().Y * 0.6, 0)
	local facing = if cam then Vector3.new(cam.Position.X, base.Y, cam.Position.Z) else base + Vector3.new(0, 0, 1)
	baseCF = CFrame.lookAt(base, facing)
	m:PivotTo(baseCF)
	m.Parent = workspace.CurrentCamera
	bigHead = m
	headPart = m:FindFirstChild("Head") :: MeshPart?
end

local function wearLook(buf: any)
	local hp = headPart
	if not hp then
		return
	end
	local look = LookCodec.decode(buf)
	if accModel then
		accModel:Destroy()
		accModel = nil
	end
	if not look then
		hp.TextureContent = Content.none
		return
	end
	if not canvas then
		canvas = FaceCanvas.new(HeadData.paintBase(hp), HeadData.get(hp:GetAttribute("HeadId")))
	end
	if not canvas then
		return
	end
	canvas:setLook(look)
	task.spawn(function()
		canvas:redraw(800)
		if headPart == hp then
			hp.TextureContent = canvas:content()
		end
	end)
	if #look.accessories > 0 then
		local m = AccessoryKit.build(look.accessories, hp, HeadData.get(hp:GetAttribute("HeadId")))
		m.Parent = workspace.CurrentCamera
		accModel = m
	end
end

local function runwayShot()
	local cam = marker("ShowCam")
	local a = marker("RunwayStart")
	local b = marker("RunwayEnd")
	local head = marker("HeadSpot")
	if not cam or not a or not b then
		return
	end
	local mid = a.Position:Lerp(b.Position, 0.45)
	local focus = if head then mid:Lerp(head.Position, 0.35) else mid
	Store.set("showShot", { cf = CFrame.lookAt(cam.Position, focus + Vector3.new(0, 4, 0)), fov = 62 })
end

-- close on the big head: the face sits a little above the middle of the screen,
-- under the show title and clear of the rating panel along the bottom
local function headShot()
	local spot = marker("HeadSpot")
	if not spot or not bigHead then
		return
	end
	local facing = baseCF.LookVector
	local from = spot.Position + facing * 30 + Vector3.new(0, 1, 0)
	Store.set("showShot", { cf = CFrame.lookAt(from, spot.Position - Vector3.new(0, 1.8, 0)), fov = 42 })
end

local shotToken = 0
local function cutTo(delay: number, shot: () -> ())
	shotToken += 1
	local mine = shotToken
	task.delay(delay, function()
		if shotToken == mine and Store.get("showActive") then
			shot()
		end
	end)
end

local function podiumShot()
	local cam = marker("PodiumCam")
	local p1 = marker("PodiumSpot1")
	if not cam or not p1 then
		return
	end
	local from = Vector3.new(p1.Position.X, p1.Position.Y + 4, p1.Position.Z + 34)
	Store.set("showShot", { cf = CFrame.lookAt(from, p1.Position + Vector3.new(0, 2, 0)), fov = 55 })
end

local function pose()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://507770677" -- cheer
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(a)
	end)
	if ok and track then
		poseTrack = track
		track:Play(0.2)
	end
end

function ShowController:Init() end

function ShowController:Start()
	Store.observe("show", function(ev)
		if not ev then
			return
		end
		local kind, data = ev.kind, ev.data
		if kind == "Begin" then
			buildHead()
			shotToken += 1
			runwayShot()
		elseif kind == "Present" then
			buildHead()
			wearLook(data.look)
			runwayShot()
			cutTo(2.5, headShot)
		elseif kind == "Pose" then
			local crewId = data.id
			local show = Store.get("showPresenting")
			if show and show.id == crewId and table.find(show.memberIds or {}, player.UserId) then
				pose()
			end
			runwayShot()
			cutTo(2.2, headShot)
		elseif kind == "Results" then
			shotToken += 1
			podiumShot()
		elseif kind == "End" then
			if poseTrack then
				poseTrack:Stop()
				poseTrack = nil
			end
			cleanup()
		end
		if kind == "Present" then
			Store.set("showPresenting", data)
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		if bigHead and headPart then
			-- a slow sway so the look reads from every side
			spin += dt
			local base = baseCF
			local sway = CFrame.Angles(0, math.sin(spin * 0.6) * math.rad(18), 0)
			headPart.CFrame = base * sway * CFrame.new(0, headPart.Size.Y / 2, 0)
			if accModel then
				AccessoryKit.follow(accModel, headPart)
			end
		end
	end)
end

return ShowController
