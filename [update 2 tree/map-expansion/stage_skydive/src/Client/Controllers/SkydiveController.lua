--!strict
-- SkydiveController (SKYDIVE 2026-11-22, contract V: [update 2 tree/map-expansion/contracts/V_parachute_skydive.md): CLOUD
-- NINE's skydive on this client. Numbers: Shared/SkydiveConfig; the flight: Shared/Skydive (the same step the server's
-- checks and the sim use).
--   * MY DIVE (client-predicted, server-checked): the server's Net "Skydive" "start" (SkydiveService took my EXIT in the jump
--     zone as a bail-out) starts the rig on my character: Humanoid.PlatformStand (no walking forces, no fall state, no
--     ragdoll), one LinearVelocity holding the velocity Skydive.step gives each frame, one AlignOrientation turning the body
--     (free fall: belly down, head along the way; canopy: upright, leaning into turns). The character is my own physics, so
--     the server and every other client see where it goes. Controls, the game's own: the move control (camera-relative, as
--     on foot) steers the free fall; under the canopy its left / right turns and pulling back brakes; JUMP (key, button,
--     pad: UserInputService.JumpRequest) opens the canopy (Net "Skydive" "open"); below SkydiveConfig.Canopy.AutoOpenY it
--     opens by itself. Touching anything (a ray under the feet: ground, sand, water), or stuck against something, ends the
--     rig (Net "Skydive" "land"): the server says what it came down on. The camera is Roblox's own, as on foot: never moved.
--   * EVERY DIVER NEAR ME (me too): their pose (Motor6D / AnimationConstraint .Transform in PreSimulation, after the
--     animations: spread-eagled while falling, arms up holding the canopy) and, under the canopy, a canopy of a few parts
--     over them (built here, never replicated; colour = their car's paint, attribute SkyPaint, in turn with white; a galaxy
--     paint or none = red). From the player attribute Skydive ("Fall" | "Canopy"); within Look.DrawWithin of the camera.
--   * Ring sounds outside the quest (in it MissionController sounds them): a pass on my own path, the game's ring sound at
--     the ring streak's pitch; the server's "ring" confirms.
-- API (UI/SkydiveHud reads it): SkydiveController.state() -> { diving, phase, height (m), rings, total, quest, last, lastAt }
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))
local Skydive = require(Shared:WaitForChild("Skydive"))
local Config = require(Shared:WaitForChild("Config"))

local K = SkydiveConfig
local SkydiveController = {}

local player = Players.LocalPlayer
local V3 = Vector3.new

type Rig = {
	char: Model,
	hum: Humanoid,
	root: BasePart,
	att: Attachment,
	lv: LinearVelocity,
	ao: AlignOrientation,
	d: any, -- Skydive.Dive
	prev: Vector3,
	slowFor: number,
	heard: { [number]: boolean },
	count: number,
	over: boolean,
}
local rig: Rig? = nil
local view = { diving = false, phase = nil :: string?, height = 0, rings = 0, total = #Skydive.rings(), quest = false, last = nil :: any, lastAt = -math.huge }
local controls: any = nil

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function getControls(): any
	if controls then
		return controls
	end
	local ps = player:FindFirstChild("PlayerScripts")
	local pm = ps and ps:FindFirstChild("PlayerModule")
	if pm then
		local ok, mod = pcall(require, pm)
		if ok and mod and mod.GetControls then
			controls = mod:GetControls()
		end
	end
	return controls
end

local function inQuest(): boolean
	return player:GetAttribute("MissionId") == K.Mission.Id
end

-- the ring sound at the streak's pitch (MissionController's way)
local function ringSound()
	local UISounds = lazy("UI", "UISounds")
	local streak = lazy("UI", "RingStreak")
	local pitch = 1
	if streak and streak.pass then
		local ok, p = pcall(streak.pass, os.clock())
		if ok and type(p) == "number" then
			pitch = p
		end
	end
	if UISounds and UISounds.play then
		pcall(UISounds.play, "ring", pitch)
	end
end

local function folder(): Folder
	local f = workspace:FindFirstChild("LocalSkydive")
	if not f then
		f = Instance.new("Folder")
		f.Name = "LocalSkydive"
		f.Parent = workspace
	end
	return f :: Folder
end

---------------------------------------------------------------------------------------------------------------------
-- MY RIG
---------------------------------------------------------------------------------------------------------------------
local function teardown(sendLand: boolean)
	local r = rig
	if not r then
		return
	end
	rig = nil
	r.over = true
	pcall(function()
		r.lv:Destroy()
		r.ao:Destroy()
		r.att:Destroy()
	end)
	if r.hum.Parent then
		r.hum.PlatformStand = false
		-- SKYDIVE review: never GettingUp while seated (another system put me in a car): it would stand me out of the seat
		if r.hum.SeatPart == nil then
			pcall(function()
				r.hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
		end
	end
	view.diving = false
	view.phase = nil
	if sendLand then
		Net.send("Skydive", "land")
	end
end

local function begin(data: any)
	if type(data) ~= "table" or typeof(data.vel) ~= "Vector3" then
		return
	end
	teardown(false)
	-- the server has just taken me out of the seat: wait (a moment at most) until this client has too
	local t0 = os.clock()
	local char, hum, root
	while os.clock() - t0 < 1.5 do
		char = player.Character
		hum = char and char:FindFirstChildOfClass("Humanoid")
		root = char and char:FindFirstChild("HumanoidRootPart")
		-- (SKYDIVE review: the attribute is waited for too: it may land a moment after the remote)
		if hum and root and root:IsA("BasePart") and hum.SeatPart == nil and hum.Health > 0 and player:GetAttribute("Skydive") ~= nil then
			break
		end
		RunService.Heartbeat:Wait()
	end
	if not (char and hum and root and root:IsA("BasePart")) or hum.SeatPart ~= nil or player:GetAttribute("Skydive") == nil then
		return
	end
	local rootPart = root :: BasePart
	local humanoid = hum :: Humanoid
	humanoid.PlatformStand = true
	local att = Instance.new("Attachment")
	att.Name = "SkydiveAtt"
	att.Parent = rootPart
	local lv = Instance.new("LinearVelocity")
	lv.Name = "SkydiveVelocity"
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	lv.VectorVelocity = data.vel
	lv.Parent = rootPart
	local ao = Instance.new("AlignOrientation")
	ao.Name = "SkydiveTurn"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = false
	ao.Responsiveness = 18
	ao.MaxTorque = math.huge
	ao.Parent = rootPart
	pcall(function()
		rootPart.AssemblyLinearVelocity = data.vel
	end)
	local d = Skydive.newDive(rootPart.Position, data.vel, if typeof(data.look) == "Vector3" then data.look else nil)
	ao.CFrame = Skydive.orient(d, rootPart.Position).Rotation
	rig = {
		char = char :: Model, hum = humanoid, root = rootPart, att = att, lv = lv, ao = ao, d = d, prev = rootPart.Position,
		slowFor = 0, heard = {}, count = 0, over = false,
	}
	view.diving = true
	view.phase = "fall"
	view.rings = 0
	view.total = tonumber(data.total) or #Skydive.rings()
	view.quest = inQuest()
	if data.hint == true then
		local Notice = lazy("UI", "Notice")
		if Notice and Notice.show then
			pcall(Notice.show, "skyOpen")
		end
	end
end

local function openCanopy()
	local r = rig
	if r and r.d.phase == "fall" then
		Skydive.open(r.d)
		view.phase = "canopy"
		Net.send("Skydive", "open")
	end
end

-- the move control as this step's input: free fall = the stick turned into the world by the camera (flat), canopy = its
-- left / right share and how far it is pulled back
local function readInput(): any
	local c = getControls()
	local mv = Vector3.zero
	if c and c.GetMoveVector then
		local ok, v = pcall(c.GetMoveVector, c)
		if ok and typeof(v) == "Vector3" then
			mv = v
		end
	end
	local cam = workspace.CurrentCamera
	local look = cam and Skydive.flat(cam.CFrame.LookVector) or V3(0, 0, -1)
	local right = V3(-look.Z, 0, look.X)
	local world = right * mv.X + look * (-mv.Z)
	if world.Magnitude > 1 then
		world = world.Unit
	end
	return { move = world, turn = mv.X, brake = math.max(0, mv.Z) }
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false
-- SKYDIVE review: only what a body can stand on ends the dive, as the server's judge reads it (RespectCanCollide there too):
-- a queryable non-solid part (a zone, a marker) under the feet would end the rig in mid-air and the server would put the
-- diver back as "stuck"
groundParams.RespectCanCollide = true

local function stepRig(dt: number)
	local r = rig
	if not r then
		return
	end
	if not r.root.Parent or r.hum.Health <= 0 or player.Character ~= r.char then
		teardown(false)
		return
	end
	-- SKYDIVE review: seated again (another system put me in a car): the rig goes at once, or its LinearVelocity drags the car
	if r.hum.SeatPart ~= nil then
		teardown(false)
		return
	end
	local d = r.d
	local pos = r.root.Position
	d.p = pos
	local wasFall = d.phase == "fall"
	Skydive.step(d, readInput(), dt)
	if wasFall and d.phase == "canopy" then
		view.phase = "canopy"
		Net.send("Skydive", "open") -- (opened by itself at the floor)
	end
	r.lv.VectorVelocity = d.v
	r.ao.CFrame = Skydive.orient(d, pos).Rotation
	-- the rings on my own path (outside the quest: MissionController sounds the quest's)
	if not inQuest() then
		for _, i in Skydive.crossed(r.prev, pos, r.heard) do
			r.heard[i] = true
			r.count += 1
			view.rings = r.count
			ringSound()
		end
	end
	r.prev = pos
	view.height = Skydive.heightMetres(pos.Y)
	view.quest = inQuest()
	-- touched something under the feet (ground, sand, water)?
	local list: { Instance } = { r.char, folder() }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "MissionLocal" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	groundParams.FilterDescendantsInstances = list
	local reach = r.hum.HipHeight + r.root.Size.Y / 2 + 0.6 + math.max(0, -r.root.AssemblyLinearVelocity.Y) * dt * 2
	local hit = workspace:Raycast(pos, V3(0, -reach, 0), groundParams)
	-- or held up by something (a cliff face, a wall): much slower than the flight wants for a while
	local actual = r.root.AssemblyLinearVelocity.Magnitude
	if d.t > 1.5 and actual < d.v.Magnitude * 0.35 then
		r.slowFor += dt
	else
		r.slowFor = 0
	end
	if hit or r.slowFor > 0.6 then
		teardown(true)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- EVERY DIVER: pose and canopy
---------------------------------------------------------------------------------------------------------------------
type Look = { canopy: Model?, cells: { BasePart }, openT: number, joints: { [string]: any }, char: Model?, phase: string? }
local looks: { [Player]: Look } = {}
local paintCache: { [string]: Color3 } = {}

local function paintColor(id: any): Color3
	if type(id) ~= "string" then
		return K.Look.Red
	end
	local c = paintCache[id]
	if c then
		return c
	end
	c = K.Look.Red
	for _, row in (Config.Cosmetics and Config.Cosmetics.Paint) or {} do
		if row.id == id and type(row.color) == "table" and not row.galaxy then
			c = Color3.fromRGB(row.color[1] or 214, row.color[2] or 52, row.color[3] or 48)
			break
		end
	end
	paintCache[id] = c
	return c
end

local function jointsOf(char: Model): { [string]: any }
	local out = {}
	for name in K.Look.Pose.Fall do
		local j = char:FindFirstChild(name, true)
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			out[name] = j
		end
	end
	return out
end

local function buildCanopy(p: Player, look: Look, root: BasePart)
	local L = K.Look.Canopy
	local m = Instance.new("Model")
	m.Name = "Canopy_" .. p.UserId
	local main = paintColor(p:GetAttribute("SkyPaint"))
	local cells = {}
	for k = 1, L.Cells do
		local c = Instance.new("Part")
		c.Name = "Cell"
		c.Size = V3(L.Chord, L.Thick, L.Depth)
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Material = Enum.Material.Fabric
		c.Color = if k % 2 == 1 then main else K.Look.White
		c.TopSurface, c.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		c.CFrame = root.CFrame
		c.Parent = m
		table.insert(cells, c)
	end
	-- two lines from the outer cells to the shoulders (beams: no parts)
	for _, side in { 1, -1 } do
		local cell = if side == 1 then cells[#cells] else cells[1]
		local a0 = Instance.new("Attachment")
		a0.Name = "SkydiveLine"
		a0.Position = V3(side * 0.9, 1.2, 0)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Position = V3(0, -L.Thick / 2, 0)
		a1.Parent = cell
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Width0, b.Width1 = 0.08, 0.08
		b.Color = ColorSequence.new(K.Look.Line)
		b.FaceCamera = true
		b.Segments = 1
		b.Parent = cell
	end
	m.Parent = folder()
	look.canopy = m
	look.cells = cells
	look.openT = 0
end

local function dropCanopy(look: Look)
	if look.canopy then
		look.canopy:Destroy()
		look.canopy = nil
	end
	table.clear(look.cells)
	local char = look.char
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		for _, a in root:GetChildren() do
			if a.Name == "SkydiveLine" then
				a:Destroy()
			end
		end
	end
end

local function dropLook(p: Player)
	local look = looks[p]
	if not look then
		return
	end
	looks[p] = nil
	dropCanopy(look)
	for _, j in look.joints do
		pcall(function()
			j.Transform = CFrame.identity
		end)
	end
end

local function poseAll(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local parts, cfs = {}, {}
	for _, p in Players:GetPlayers() do
		local phase = p:GetAttribute("Skydive")
		-- SKYDIVE review: nobody diving and nothing drawn for them = one attribute read a player a frame, nothing more
		if phase ~= "Fall" and phase ~= "Canopy" and not looks[p] then
			continue
		end
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local diving = (phase == "Fall" or phase == "Canopy") and root ~= nil and root:IsA("BasePart")
			and (p == player or ((root :: BasePart).Position - camPos).Magnitude <= K.Look.DrawWithin)
		if not diving then
			if looks[p] then
				dropLook(p)
			end
			continue
		end
		local rootPart = root :: BasePart
		local look = looks[p]
		if not look or look.char ~= char then
			if look then
				dropLook(p)
			end
			look = { canopy = nil, cells = {}, openT = 0, joints = jointsOf(char :: Model), char = char, phase = nil }
			looks[p] = look
		end
		local lk = look :: Look
		local key = if phase == "Canopy" then "Canopy" else "Fall"
		for name, j in lk.joints do
			local a = K.Look.Pose[key][name]
			if a and j.Parent then
				j.Transform = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			end
		end
		if key == "Canopy" then
			if not lk.canopy then
				buildCanopy(p, lk, rootPart)
			end
			local L = K.Look.Canopy
			lk.openT = math.min(L.Open, lk.openT + dt)
			local grow = 0.25 + 0.75 * (lk.openT / L.Open)
			local base = rootPart.CFrame
			local span = math.rad(L.Span) * grow
			for k, c in lk.cells do
				local a = -span / 2 + span * (k - 0.5) / #lk.cells
				local local_ = CFrame.new(L.ArcR * math.sin(a), L.Up - L.ArcR + L.ArcR * math.cos(a), 0) * CFrame.Angles(0, 0, -a)
				table.insert(parts, c)
				table.insert(cfs, base * local_)
			end
		elseif lk.canopy then
			dropCanopy(lk)
		end
		lk.phase = key
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The server's words
---------------------------------------------------------------------------------------------------------------------
local function onSkydive(kind: string, data: any)
	if kind == "start" then
		task.spawn(begin, data)
	elseif kind == "ring" then
		local r = rig
		local i = type(data) == "table" and tonumber(data.index) or nil
		if r and i and not r.heard[i] then
			r.heard[i] = true
			if not inQuest() then
				ringSound() -- (the server saw it first)
			end
		end
		if type(data) == "table" and type(data.got) == "number" then
			view.rings = data.got
		end
	elseif kind == "end" then
		teardown(false)
		view.last = data
		view.lastAt = os.clock()
	end
end

function SkydiveController.state(): any
	return view
end

function SkydiveController:Init() end

function SkydiveController:Start()
	Net.listen("Skydive", onSkydive)
	UserInputService.JumpRequest:Connect(openCanopy)
	-- the put-back (attribute "Back") or anything else ending the dive on the server: the rig goes
	player:GetAttributeChangedSignal("Skydive"):Connect(function()
		local v = player:GetAttribute("Skydive")
		if rig and v ~= "Fall" and v ~= "Canopy" then
			teardown(false)
		end
	end)
	player.CharacterRemoving:Connect(function()
		teardown(false)
	end)
	Players.PlayerRemoving:Connect(function(p)
		dropLook(p)
	end)
	RunService.PreSimulation:Connect(function(dt: number)
		local ok, err = pcall(stepRig, dt)
		if not ok then
			warn("[SkydiveController]", err)
		end
		local ok2, err2 = pcall(poseAll, dt)
		if not ok2 then
			warn("[SkydiveController] pose", err2)
		end
	end)
end

return SkydiveController
