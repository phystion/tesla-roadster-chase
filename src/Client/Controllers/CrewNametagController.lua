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
-- The crew's colour (11-07; user: "for crews can you make it so people can set a color -> for their crew it should show
-- [crew index] name"): the whole tag, brackets and letters, in the crew's colour (player attribute CrewColor, set by
-- CrewService; CrewConfig.tagRich), the name white; it changes as the attribute does.
-- Testers (2026-11-09; user: "a gradient moving green [TESTER] Role above a players name for players assigned to this"):
-- a player the server marks Tester (attribute, Shared/Roles + Services/RoleService) gets a "[TESTER]" line in flowing
-- greens ABOVE the name (crew or not: a tester with no crew gets this plate too, "Name" alone under the line). The
-- canvas grows upward by TESTER_H (the name stays where it was, the line over it), the part grows with it, so its
-- studs per pixel and its distance rule are the name's. Non-testers: exactly as before.
-- Studio checks: tools\crew_sim.lua part "nametag" (CrewNametagController.update, .state());
-- backups\2026-11-09-tester\tools\tester_check.lua.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrewConfig = require(Shared:WaitForChild("CrewConfig"))
local Roles = require(Shared:WaitForChild("Roles"))

local CrewNametagController = {}

local SIZE = 0.75 -- of the car nameplate's 10 x 1.6 studs
local TEXT = Color3.fromRGB(230, 233, 237) -- (the car nameplate's colours)
local EDGE = Color3.fromRGB(14, 15, 18)
local NONE = Enum.HumanoidDisplayDistanceType.None
local VIEWER = Enum.HumanoidDisplayDistanceType.Viewer
local AWAY = CFrame.new(0, -1e5, 0)
local NAME_H = 80 -- canvas px of the name's line (the car nameplate's canvas height)
local TESTER_H = 56 -- canvas px of the [TESTER] line over it
local TESTER_K = 0.72 -- the [TESTER] words' size against the name's (at most TESTER_MAX)
local TESTER_MAX = 44

type Rec = {
	player: Player,
	char: any,
	hum: any,
	head: any,
	part: BasePart?,
	label: TextLabel?,
	tester: TextLabel?, -- the [TESTER] line (shown only for a tester)
	rows: number, -- the canvas's height in name lines (1, or (NAME_H + TESTER_H) / NAME_H for a tester)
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
	rec.part, rec.label, rec.tester, rec.rows = nil, nil, nil, 1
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
	label.AnchorPoint = Vector2.new(0, 1) -- the bottom NAME_H px of the canvas (the [TESTER] line goes over it)
	label.Position = UDim2.fromScale(0, 1)
	label.Size = UDim2.new(1, 0, 0, NAME_H)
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
	local tester = Roles.testerLabel(gui, {
		Size = UDim2.new(1, 0, 0, TESTER_H), Font = Enum.Font.GothamBold, TextSize = TESTER_MAX, Visible = false,
	})
	part.Parent = CrewNametagController.folder
	rec.part, rec.label, rec.tester, rec.scale, rec.rows = part, label, tester, 1, 1
end

-- The name's text size as TextScaled draws it (62 down to 20 to fit 500 px): the [TESTER] line follows it.
local function nameSize(plain: string): number
	local ok, w = pcall(function()
		return TextService:GetTextSize(plain, 62, Enum.Font.GothamBold, Vector2.new(4000, 100)).X
	end)
	if not ok or w <= 0 then
		return 62
	end
	return math.clamp(62 * 492 / w, 20, 62)
end

-- The plate and Roblox's own name for this player's tag as it is now.
local function apply(rec: Rec)
	local tag = tagOf(rec.player)
	local isTester = Roles.isTester(rec.player)
	local hum = rec.hum
	if (tag or isTester) and hum then
		if not rec.part then
			makePlate(rec)
		end
		local label = rec.label :: TextLabel
		label.Text = (if tag then CrewConfig.tagRich(tag, nil, rec.player:GetAttribute("CrewColor")) .. " " else "")
			.. CrewConfig.richEscape(rec.player.DisplayName)
		-- the [TESTER] line over the name: the canvas and the part grow upward by TESTER_H
		local tester = rec.tester :: TextLabel
		tester.Visible = isTester
		local rows = if isTester then (NAME_H + TESTER_H) / NAME_H else 1
		if isTester then
			tester.TextSize = math.min(TESTER_MAX, math.floor(nameSize(CrewConfig.tagPlain(tag) .. (if tag then " " else "") .. rec.player.DisplayName) * TESTER_K))
		end
		if rows ~= rec.rows then
			rec.rows = rows
			local part = rec.part :: BasePart
			local gui = part:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
			gui.CanvasSize = Vector2.new(500, NAME_H * rows)
			part.Size = Vector3.new(10 * SIZE * rec.scale, 1.6 * SIZE * rec.scale * rows, 0.05)
		end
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
	local rec: Rec = { player = p, scale = 1, rows = 1, hid = false, giveBack = false, conns = {}, charConns = {} }
	recs[p] = rec
	table.insert(rec.conns, p:GetAttributeChangedSignal("CrewTag"):Connect(function()
		apply(rec)
	end))
	table.insert(rec.conns, p:GetAttributeChangedSignal("CrewColor"):Connect(function()
		apply(rec)
	end))
	table.insert(rec.conns, p:GetAttributeChangedSignal(Roles.Tester.Attr):Connect(function()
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
	-- (a tester's own plate shows only in play: not in the menu, the garage, the intro, a talk or a film)
	local me = Players.LocalPlayer
	local cm = me and me:GetAttribute("ClientMode")
	local ownShown = me ~= nil and (cm == nil or cm == "Driving" or cm == "OnFoot") and me:GetAttribute("TalkActive") ~= true and me:GetAttribute("AdminCine") ~= true
	for _, rec in recs do
		local hum, head, part = rec.hum, rec.head, rec.part
		if rec.giveBack and hum and not hum.SeatPart then
			rec.giveBack = false
			hum.DisplayDistanceType = VIEWER
		end
		if part then
			local show = hum ~= nil and head ~= nil and head.Parent ~= nil and hum.Health > 0 and hum.SeatPart == nil and (rec.player ~= me or ownShown)
			local far = if hum and hum.NameDisplayDistance > 0 then hum.NameDisplayDistance else 100
			local d = if show then (head.Position - camPos).Magnitude else math.huge
			if d < far then
				local scale = math.clamp(d / 45, 1, 8)
				if math.abs(scale - rec.scale) > rec.scale * 0.002 then
					rec.scale = scale
					part.Size = Vector3.new(10 * SIZE * scale, 1.6 * SIZE * scale * rec.rows, 0.05)
				end
				-- (its bottom edge 0.35 over the head as before; a [TESTER] line makes it taller upward)
				part.CFrame = CFrame.new(head.Position + Vector3.yAxis * (head.Size.Y * 0.5 + 0.35 + 0.8 * SIZE * scale * rec.rows)) * faceCam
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
			tester = rec.tester ~= nil and rec.tester.Visible,
			testerSize = rec.tester and rec.tester.TextSize,
			size = part and part.Size,
			shown = part ~= nil and part.CFrame.Position.Y > -1e4,
			at = part and part.CFrame.Position,
		}
	end
	return out
end

-- (Studio only, for looking at it in a solo test) draw this client's own player's plate too, as others see it
-- (Roblox never shows you your own name; nor does this controller outside this call). on = false takes it away.
-- (2026-11-22, user: "you never gave \"473200172\" tester role": they had it, but nobody saw their own name here, so a tester
-- never saw their own tag; asked "Should testers also see their own [TESTER] tag over their own car and character?": "Yes,
-- show own tag") A TESTER'S OWN PLATE IS DRAWN TOO, as others see it (the name with the [TESTER] line over it; on foot only,
-- as every plate: seated, the car's plate shows it: CarVisualController). Everyone else's own name stays unseen.
local studioOwn = false
local function ownPlate()
	local me = Players.LocalPlayer
	if not me then
		return
	end
	local want = studioOwn or Roles.isTester(me)
	if want and not recs[me] then
		local rec: Rec = { player = me, scale = 1, rows = 1, hid = false, giveBack = false, conns = {}, charConns = {} }
		recs[me] = rec
		for _, k in { "CrewTag", "CrewColor", Roles.Tester.Attr } do
			table.insert(rec.conns, me:GetAttributeChangedSignal(k):Connect(function()
				apply(rec)
			end))
		end
		table.insert(rec.conns, me.CharacterAdded:Connect(function(c)
			setChar(rec, c)
		end))
		setChar(rec, me.Character)
	elseif not want and recs[me] then
		local hum = recs[me].hum
		removePlayer(me)
		if hum then
			hum.DisplayDistanceType = VIEWER
		end
	end
end
function CrewNametagController.studioSelf(on: boolean): boolean
	local me = Players.LocalPlayer
	if not RunService:IsStudio() or not me then
		return false
	end
	studioOwn = on == true
	ownPlate()
	return true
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
	-- (a tester's own plate follows the role: the server sets the attribute as they join)
	local me = Players.LocalPlayer
	if me then
		me:GetAttributeChangedSignal(Roles.Tester.Attr):Connect(ownPlate)
		ownPlate()
	end
	RunService:BindToRenderStep("RoadsterCrewNametags", Enum.RenderPriority.Camera.Value + 6, CrewNametagController.update)
end

return CrewNametagController
