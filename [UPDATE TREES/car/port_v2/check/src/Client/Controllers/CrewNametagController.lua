--!strict
-- CrewNametagController (cops reward timer + community + crew local copy, 2026-11-06): the name over a crew member's
-- character reads "[TAG] Name" with the brackets in blue (user: "I dont like the nametag either should be [] brackets in
-- blue"). Roblox draws a character's name itself (Humanoid.DisplayName; CrewService puts a plain "[TAG] " in it) and
-- can't colour it, so for each OTHER player in a crew this client hides Roblox's name (Humanoid.DisplayDistanceType
-- None, on this client only) and draws its own in the car nameplate's look (CarVisualController: a camera-facing
-- SurfaceGui on an invisible part, GothamBold with a dark edge, its size following the distance), over the head, at
-- three quarters of the car nameplate's size.
--   Not over your own character (Roblox never shows you your own name either), not while seated (in a car the car's
--   nameplate carries the name and the tag; DriverPoseController hides names there too), not past the humanoid's
--   NameDisplayDistance. Leaving the crew gives Roblox's name back. The plates live in the camera's Nameplates folder
--   (CarVisualController's), so the lobby showcase hides them with the car nameplates (ShowcaseConfig.Hide).
-- Studio checks: tools\crew_sim.lua part "nametag" (CrewNametagController.update, .state()).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrewConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CrewConfig"))

local CrewNametagController = {}

local SIZE = 0.75 -- of the car nameplate's 10 x 1.6 studs
local TEXT = Color3.fromRGB(230, 233, 237) -- (the car nameplate's colours)
local EDGE = Color3.fromRGB(14, 15, 18)
local NONE = Enum.HumanoidDisplayDistanceType.None
local VIEWER = Enum.HumanoidDisplayDistanceType.Viewer
local AWAY = CFrame.new(0, -1e5, 0)

type Rec = {
	player: Player,
	char: any,
	hum: any,
	head: any,
	part: BasePart?,
	label: TextLabel?,
	scale: number,
	hid: boolean, -- Roblox's name hidden by this controller
	giveBack: boolean, -- left the crew while seated: Roblox's name back once up (update)
	conns: { RBXScriptConnection },
	charConns: { RBXScriptConnection },
}
local recs: { [Player]: Rec } = {}
CrewNametagController.folder = nil :: Instance? -- where the plates go (the camera's Nameplates folder)

local function tagOf(p: Player): string?
	local t = p:GetAttribute("CrewTag")
	return if type(t) == "string" and t ~= "" then t else nil
end

local function dropPlate(rec: Rec)
	if rec.part then
		rec.part:Destroy()
	end
	rec.part, rec.label = nil, nil
end

local function makePlate(rec: Rec)
	local part = Instance.new("Part")
	part.Name = "CrewNametag_" .. rec.player.Name
	part.Size = Vector3.new(10 * SIZE, 1.6 * SIZE, 0.05)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = AWAY
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(500, 80)
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Name"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT
	label.TextStrokeColor3 = EDGE
	label.TextStrokeTransparency = 0.35
	label.RichText = true
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 62
	fit.MinTextSize = 20
	fit.Parent = label
	label.Parent = gui
	part.Parent = CrewNametagController.folder
	rec.part, rec.label, rec.scale = part, label, 1
end

-- The plate and Roblox's own name for this player's tag as it is now.
local function apply(rec: Rec)
	local tag = tagOf(rec.player)
	local hum = rec.hum
	if tag and hum then
		if not rec.part then
			makePlate(rec)
		end
		(rec.label :: TextLabel).Text = CrewConfig.tagRich(tag) .. " " .. CrewConfig.richEscape(rec.player.DisplayName)
		rec.hid = true
		rec.giveBack = false
		if hum.DisplayDistanceType ~= NONE then
			hum.DisplayDistanceType = NONE
		end
		return
	end
	dropPlate(rec)
	if rec.hid then
		rec.hid = false
		if hum then
			if hum.SeatPart then
				rec.giveBack = true -- (DriverPoseController keeps names hidden while seated)
			else
				hum.DisplayDistanceType = VIEWER
			end
		end
	end
end

local function setChar(rec: Rec, char: any)
	for _, c in rec.charConns do
		c:Disconnect()
	end
	table.clear(rec.charConns)
	dropPlate(rec)
	rec.char, rec.hum, rec.head, rec.hid, rec.giveBack = char, nil, nil, false, false
	if not char then
		return
	end
	task.spawn(function()
		local hum = char:WaitForChild("Humanoid", 10)
		local head = char:WaitForChild("Head", 10)
		if rec.char ~= char or not hum then
			return
		end
		rec.hum, rec.head = hum, head
		table.insert(rec.charConns, hum:GetPropertyChangedSignal("DisplayDistanceType"):Connect(function()
			-- another script gave Roblox's name back (DriverPoseController after a seat, the lobby's LocalHide): ours shows
			if rec.hid and hum.DisplayDistanceType ~= NONE then
				hum.DisplayDistanceType = NONE
			end
		end))
		apply(rec)
	end)
end

local function addPlayer(p: Player)
	if p == Players.LocalPlayer or recs[p] then
		return
	end
	local rec: Rec = { player = p, scale = 1, hid = false, giveBack = false, conns = {}, charConns = {} }
	recs[p] = rec
	table.insert(rec.conns, p:GetAttributeChangedSignal("CrewTag"):Connect(function()
		apply(rec)
	end))
	table.insert(rec.conns, p.CharacterAdded:Connect(function(c)
		setChar(rec, c)
	end))
	table.insert(rec.conns, p.CharacterRemoving:Connect(function(c)
		if rec.char == c then
			setChar(rec, nil)
		end
	end))
	setChar(rec, p.Character)
end

local function removePlayer(p: Player)
	local rec = recs[p]
	if not rec then
		return
	end
	recs[p] = nil
	for _, c in rec.conns do
		c:Disconnect()
	end
	setChar(rec, nil)
end

-- Every frame, after the camera: each plate over its head, square to the screen, its size following the distance (the
-- car nameplate's rule), or out of sight.
function CrewNametagController.update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	local faceCam = cam.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	for _, rec in recs do
		local hum, head, part = rec.hum, rec.head, rec.part
		if rec.giveBack and hum and not hum.SeatPart then
			rec.giveBack = false
			hum.DisplayDistanceType = VIEWER
		end
		if part then
			local show = hum ~= nil and head ~= nil and head.Parent ~= nil and hum.Health > 0 and hum.SeatPart == nil
			local far = if hum and hum.NameDisplayDistance > 0 then hum.NameDisplayDistance else 100
			local d = if show then (head.Position - camPos).Magnitude else math.huge
			if d < far then
				local scale = math.clamp(d / 45, 1, 8)
				if math.abs(scale - rec.scale) > rec.scale * 0.002 then
					rec.scale = scale
					part.Size = Vector3.new(10 * SIZE * scale, 1.6 * SIZE * scale, 0.05)
				end
				part.CFrame = CFrame.new(head.Position + Vector3.yAxis * (head.Size.Y * 0.5 + 0.35 + 0.8 * SIZE * scale)) * faceCam
			elseif part.CFrame ~= AWAY then
				part.CFrame = AWAY
			end
		end
	end
end

-- (Studio checks) each other player's state: plate made, its words, Roblox's name hidden, the plate in sight
function CrewNametagController.state(): any
	local out = {}
	for p, rec in recs do
		local part = rec.part
		out[p.Name] = {
			plate = part ~= nil,
			text = rec.label and rec.label.ContentText,
			rich = rec.label and rec.label.Text,
			hid = rec.hid,
			shown = part ~= nil and part.CFrame.Position.Y > -1e4,
			at = part and part.CFrame.Position,
		}
	end
	return out
end

function CrewNametagController:Init() end

function CrewNametagController:Start()
	task.spawn(function()
		local cam = workspace.CurrentCamera
		local f = cam and cam:WaitForChild("Nameplates", 15)
		if not f then
			local own = Instance.new("Folder")
			own.Name = "CrewNametags"
			own.Parent = workspace.CurrentCamera
			f = own
		end
		CrewNametagController.folder = f
		for _, rec in recs do
			if rec.part then
				rec.part.Parent = f
			end
		end
	end)
	for _, p in Players:GetPlayers() do
		addPlayer(p)
	end
	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	RunService:BindToRenderStep("RoadsterCrewNametags", Enum.RenderPriority.Camera.Value + 6, CrewNametagController.update)
end

return CrewNametagController
