--!strict
-- CameraController: the scripted shots — the title screen's slow drift over the
-- Glam Station, and the show's runway / podium shots (ShowController picks the
-- shot through Store "showShot") — plus the driver's first-person view: your eyes
-- in the driver's seat, the wheel and dash below, the road through the windshield.
-- Walking uses Roblox's own camera; the makeup close-up is MakeupController's.
-- Never turns the camera for you: in the car, where you look is up to you
-- (right mouse drag, a finger on the open screen, or the right stick).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Store = require(script.Parent.Parent.UI.Store)

local player = Players.LocalPlayer

local CameraController = {}

local owned = false
local current: CFrame? = nil

-- first person ------------------------------------------------------------------------

local FP_HFOV = 100 -- degrees across, whatever the screen shape (wide phones would go fisheye)
local FP_EYE = Vector3.new(0, 2.85, 0.5) -- from the driver's seat: head height, sat back
local FP_REST_PITCH = math.rad(-8) -- eyes a touch down: wheel, dash and road in one view
local YAW_LIMIT = math.rad(150)
local PITCH_UP, PITCH_DOWN = math.rad(35), math.rad(-50)
local MOUSE_SENS = math.rad(0.3) -- per pixel
local TOUCH_SENS = math.rad(0.32)
local STICK_SPEED = math.rad(140) -- per second at full tilt

local fp = {
	on = false,
	car = nil :: Model?,
	cluster = nil :: { part: BasePart, speed: Frame, rev: Frame, number: TextLabel, wheel: BasePart, hub: BasePart?, ring: { BasePart }, ringAt: { CFrame }, hidden: { Instance } }?,
	rot = nil :: CFrame?,
	yaw = 0,
	pitch = 0,
	parts = {} :: { Instance },
	partsAt = 0,
	wrapped = {} :: { [BasePart]: number },
	glass = {} :: { [BasePart]: number },
}
local look = { mouse = false, touch = nil :: InputObject?, stick = Vector2.zero }

local function turn(dYaw: number, dPitch: number)
	fp.yaw = math.clamp(fp.yaw - dYaw, -YAW_LIMIT, YAW_LIMIT)
	fp.pitch = math.clamp(fp.pitch - dPitch, PITCH_DOWN, PITCH_UP)
end

-- your own avatar would sit right on the lens: hide it (only for you). Layered
-- clothing can ignore LocalTransparencyModifier, so those pieces go fully clear.
local function hideSelf()
	local char = player.Character
	if not char then
		return
	end
	local now = os.clock()
	if now - fp.partsAt > 1 then
		fp.partsAt = now
		table.clear(fp.parts)
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(fp.parts, d)
				if d:IsA("BasePart") and d:FindFirstChildOfClass("WrapLayer") and fp.wrapped[d] == nil then
					fp.wrapped[d] = d.Transparency
					d.Transparency = 1
				end
			end
		end
	end
	for _, d in fp.parts do
		(d :: any).LocalTransparencyModifier = 1
	end
end

local function showSelf()
	for d, t in fp.wrapped do
		if d.Parent then
			d.Transparency = t
		end
	end
	table.clear(fp.wrapped)
	for _, d in fp.parts do
		if d.Parent then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	table.clear(fp.parts)
	fp.partsAt = 0
end

-- the windshield and windows: clear from the inside (tinted, mirror-like glass is
-- for people looking at the car)
local function isGlass(d: BasePart): boolean
	return d.Transparency > 0 and d.Transparency < 1 and (d.Material == Enum.Material.Glass or string.find(d.Name, "Window") ~= nil or string.find(d.Name, "Windshield") ~= nil)
end

local function clearGlass(car: Model)
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and isGlass(d) then
			fp.glass[d] = d.Reflectance
			d.Reflectance = 0
			d.LocalTransparencyModifier = 0.75
		end
	end
end

local function restoreGlass()
	for d, r in fp.glass do
		if d.Parent then
			d.Reflectance = r
			d.LocalTransparencyModifier = 0
		end
	end
	table.clear(fp.glass)
end

-- gauges behind the wheel (only you see them): speed on the left, revs on the
-- right, the number in the middle
local PINK = Color3.fromRGB(255, 79, 163)

local function gauge(parent: Instance, x: number): Frame
	local d = 100
	local g = Instance.new("Frame")
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromOffset(x, 62)
	g.Size = UDim2.fromOffset(d, d)
	g.BackgroundColor3 = Color3.fromRGB(26, 16, 32)
	g.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = g
	local ring = Instance.new("UIStroke")
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness = 3
	ring.Parent = g
	for i = 0, 8 do
		local a = math.rad(-120 + i * 30)
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = UDim2.new(0.5, math.sin(a) * (d / 2 - 11), 0.5, -math.cos(a) * (d / 2 - 11))
		tick.Size = UDim2.fromOffset(3, 11)
		tick.Rotation = math.deg(a)
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = if i >= 7 then PINK else Color3.new(1, 1, 1)
		tick.Parent = g
	end
	local pivot = Instance.new("Frame") -- turning this full-size frame swings the needle round the centre
	pivot.AnchorPoint = Vector2.new(0.5, 0.5)
	pivot.Position = UDim2.fromScale(0.5, 0.5)
	pivot.Size = UDim2.fromScale(1, 1)
	pivot.BackgroundTransparency = 1
	pivot.Rotation = -120
	pivot.Parent = g
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 1)
	needle.Position = UDim2.fromScale(0.5, 0.5)
	needle.Size = UDim2.fromOffset(4, d / 2 - 14)
	needle.BorderSizePixel = 0
	needle.BackgroundColor3 = PINK
	needle.Parent = pivot
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromOffset(14, 14)
	hub.BackgroundColor3 = Color3.new(1, 1, 1)
	hub.Parent = g
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(1, 0)
	hc.Parent = hub
	return pivot
end

local RIM = Color3.fromRGB(40, 36, 46)

local function ringPiece(list: { BasePart }, at: { CFrame }, size: Vector3, cf: CFrame, color: Color3)
	local p = Instance.new("Part")
	p.Name = "WheelRim"
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace.CurrentCamera
	table.insert(list, p)
	table.insert(at, cf)
end

-- the cars share a solid disc for a wheel; from the driver's seat that hides the
-- dash, so you see a rim with three spokes and a pink top mark instead
local function buildRing(wheel: BasePart): ({ BasePart }, { CFrame })
	local list, at = {}, {}
	local r = math.min(wheel.Size.Y, wheel.Size.Z) * 0.45
	local n = 22
	for i = 0, n - 1 do
		local phi = (i + 0.5) / n * 2 * math.pi
		local pos = Vector3.new(0, r * math.cos(phi), r * math.sin(phi))
		local tangent = Vector3.new(0, -math.sin(phi), math.cos(phi))
		ringPiece(list, at, Vector3.new(2 * math.pi * r / n + 0.03, 0.17, 0.15), CFrame.fromMatrix(pos, tangent, Vector3.xAxis), RIM)
	end
	-- a thin pink stripe at twelve o'clock, so you can see how far the wheel is turned
	ringPiece(list, at, Vector3.new(0.07, 0.18, 0.165), CFrame.fromMatrix(Vector3.new(0, 0, r), -Vector3.yAxis, Vector3.xAxis), PINK)
	for _, phi in { 0, math.pi, -math.pi / 2 } do
		local dir = Vector3.new(0, math.cos(phi), math.sin(phi))
		ringPiece(list, at, Vector3.new(r * 0.78, 0.1, 0.07), CFrame.fromMatrix(dir * (r * 0.52), dir, Vector3.xAxis), RIM)
	end
	-- a small, flat pink hub (the shared one is a big pink drum)
	ringPiece(list, at, Vector3.new(0.08, r * 0.42, r * 0.42), CFrame.new(), PINK)
	list[#list].Shape = Enum.PartType.Cylinder
	wheel.LocalTransparencyModifier = 1
	return list, at
end

local function buildCluster(car: Model)
	local wheel: BasePart? = nil
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Steering") then
			wheel = d
			break
		end
	end
	if not wheel then
		return
	end
	local part = Instance.new("Part")
	part.Name = "GaugeCluster"
	part.Size = Vector3.new(1.7, 0.62, 0.08)
	part.Color = Color3.fromRGB(34, 24, 42)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = workspace.CurrentCamera
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(340, 124)
	gui.LightInfluence = 0.5
	gui.Brightness = 1.3
	gui.Parent = part
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(40, 26, 50)
	bg.Parent = gui
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 36)
	bc.Parent = bg
	local speed = gauge(bg, 64)
	local rev = gauge(bg, 276)
	local number = Instance.new("TextLabel")
	number.AnchorPoint = Vector2.new(0.5, 0.5)
	number.Position = UDim2.fromOffset(170, 54)
	number.Size = UDim2.fromOffset(100, 46)
	number.BackgroundTransparency = 1
	number.Font = Enum.Font.FredokaOne
	number.TextSize = 44
	number.TextColor3 = Color3.new(1, 1, 1)
	number.Text = "0"
	number.Parent = bg
	local unit = Instance.new("TextLabel")
	unit.AnchorPoint = Vector2.new(0.5, 0.5)
	unit.Position = UDim2.fromOffset(170, 92)
	unit.Size = UDim2.fromOffset(100, 20)
	unit.BackgroundTransparency = 1
	unit.Font = Enum.Font.FredokaOne
	unit.TextSize = 18
	unit.TextColor3 = PINK
	unit.Text = "MPH"
	unit.Parent = bg
	local ring, ringAt = buildRing(wheel)
	local hub = car:FindFirstChild("SteeringHub", true) :: BasePart?
	if hub then
		hub.LocalTransparencyModifier = 1
	end
	-- from the driver's seat the fuzzy dice and the dash radio's big lettering sit right
	-- in the view (the HUD shows the radio anyway); your passenger still sees them
	local hidden = {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "FuzzyDie" or d.Name == "DiceString") then
			d.LocalTransparencyModifier = 1
			table.insert(hidden, d)
		elseif d:IsA("SurfaceGui") and d.Name == "RadioScreen" and d.Enabled then
			d.Enabled = false
			table.insert(hidden, d)
		end
	end
	fp.cluster = { part = part, speed = speed, rev = rev, number = number, wheel = wheel, hub = hub, ring = ring, ringAt = ringAt, hidden = hidden }
end

local function clearCluster()
	local c = fp.cluster
	if c then
		c.part:Destroy()
		for _, p in c.ring do
			p:Destroy()
		end
		if c.wheel.Parent then
			c.wheel.LocalTransparencyModifier = 0
		end
		if c.hub and c.hub.Parent then
			c.hub.LocalTransparencyModifier = 0
		end
		for _, d in c.hidden do
			if d:IsA("SurfaceGui") then
				d.Enabled = true
			elseif d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		fp.cluster = nil
	end
end

local function updateCluster(car: Model)
	local c = fp.cluster
	local ch = car.PrimaryPart
	if not c or not ch or not c.wheel.Parent then
		return
	end
	-- just behind the wheel, leaning back toward your eyes
	local rot = ch.CFrame.Rotation
	local pos = c.wheel.Position + rot:VectorToWorldSpace(Vector3.new(0, 0.17, -0.5))
	local facing = rot:VectorToWorldSpace(Vector3.new(0, math.sin(math.rad(22)), math.cos(math.rad(22))))
	c.part.CFrame = CFrame.lookAt(pos, pos + facing, rot.UpVector)
	local wcf = c.wheel.CFrame
	for i, p in c.ring do
		p.CFrame = wcf * c.ringAt[i]
	end
	local mph = ch.AssemblyLinearVelocity.Magnitude * Config.Drive.MphPerStud
	local frac = math.clamp(mph / (Config.Drive.MaxSpeed * Config.Drive.MphPerStud), 0, 1)
	c.number.Text = tostring(math.floor(mph + 0.5))
	c.speed.Rotation = -120 + 240 * frac
	-- revs climb through each "gear" and drop back
	local revs = 0.18 + 0.7 * ((frac * 3.2) % 1) * math.min(1, frac * 6) + 0.03 * math.sin(os.clock() * 31)
	c.rev.Rotation = -120 + 240 * math.clamp(revs, 0, 1)
end

local function stopFirstPerson(phase: string?)
	if not fp.on then
		return
	end
	fp.on = false
	fp.car = nil
	fp.rot = nil
	clearCluster()
	showSelf()
	restoreGlass()
	if look.mouse then
		look.mouse = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	look.touch = nil
	look.stick = Vector2.zero
	-- makeup, the show and the title screen run their own camera; walking gets
	-- Roblox's camera back
	if phase ~= "makeup" and phase ~= "show" and phase ~= "title" then
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
end

local function firstPerson(dt: number): boolean
	local car: Model? = Store.get("car")
	if Store.get("role") ~= "Driver" or not car or not car.Parent then
		return false
	end
	local seat = car:FindFirstChild("DriverSeat", true) :: BasePart?
	if not seat then
		return false
	end
	if fp.car ~= car then
		if fp.on then
			restoreGlass()
		end
		clearCluster()
		fp.car = car
		fp.yaw, fp.pitch = 0, 0
		fp.rot = nil
		clearGlass(car)
		buildCluster(car)
	end
	fp.on = true
	if look.stick.Magnitude > 0.15 then
		turn(look.stick.X * STICK_SPEED * dt, -look.stick.Y * STICK_SPEED * 0.7 * dt)
	end
	-- the car's own bumps and turns come through, minus the frame-to-frame jitter
	local target = seat.CFrame.Rotation
	fp.rot = if fp.rot then fp.rot:Lerp(target, 1 - math.exp(-dt * 22)) else target
	local eye = seat.CFrame:PointToWorldSpace(FP_EYE)
	local cf = CFrame.new(eye) * (fp.rot :: CFrame) * CFrame.Angles(0, fp.yaw, 0) * CFrame.Angles(FP_REST_PITCH + fp.pitch, 0, 0)
	local cam = workspace.CurrentCamera
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	cam.CFrame = cf
	cam.Focus = cf
	local vp = cam.ViewportSize
	local aspect = vp.X / math.max(1, vp.Y)
	cam.FieldOfView = math.clamp(math.deg(2 * math.atan(math.tan(math.rad(FP_HFOV / 2)) / aspect)), 56, 74)
	hideSelf()
	updateCluster(car)
	return true
end

-- scripted shots ------------------------------------------------------------------------

local function marker(folderName: string, name: string): BasePart?
	local root = workspace:FindFirstChild(folderName)
	local markers = root and root:FindFirstChild("Markers")
	return markers and markers:FindFirstChild(name) :: BasePart?
end

local function titleShot(t: number): CFrame
	local cam = marker("Lobby", "TitleCam")
	local center = marker("Lobby", "LobbyCenter")
	local from = if cam then cam.Position else Vector3.new(-70, 66, 750)
	local to = if center then center.Position else Vector3.new(0, 53, 740)
	local drift = Vector3.new(math.sin(t * 0.07) * 6, math.sin(t * 0.11) * 1.5, math.cos(t * 0.05) * 4)
	-- look a little to the right so the title menu (left side) frames the lobby
	local lookDir = (to - from).Unit
	local right = lookDir:Cross(Vector3.yAxis).Unit
	return CFrame.lookAt(from + drift, to - right * 18 + Vector3.new(0, 2, 0))
end

local function release()
	if not owned then
		return
	end
	owned = false
	current = nil
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 70
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		cam.CameraSubject = hum
	end
end

function CameraController:Init() end

function CameraController:Start()
	-- looking around in the car
	UserInputService.InputBegan:Connect(function(input, processed)
		if not fp.on or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			look.mouse = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch and not look.touch then
			look.touch = input -- a finger on the open screen (not on a button) looks around
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not fp.on then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and look.mouse then
			turn(input.Delta.X * MOUSE_SENS, input.Delta.Y * MOUSE_SENS)
		elseif input == look.touch then
			turn(input.Delta.X * TOUCH_SENS, input.Delta.Y * TOUCH_SENS)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			look.stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and look.mouse then
			look.mouse = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input == look.touch then
			look.touch = nil
		end
	end)

	local t0 = os.clock()
	RunService:BindToRenderStep("GlamCameraShots", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local phase = Store.get("phase")
		if phase == "drive" and firstPerson(dt) then
			return
		end
		stopFirstPerson(phase)
		local want: CFrame? = nil
		local fov = 70
		if phase == "title" then
			want = titleShot(os.clock() - t0)
			fov = 60
		elseif phase == "show" then
			local shot = Store.get("showShot")
			if shot then
				want = shot.cf
				fov = shot.fov or 60
			end
		end
		if not want then
			release()
			return
		end
		local cam = workspace.CurrentCamera
		if not owned then
			owned = true
			cam.CameraType = Enum.CameraType.Scriptable
			current = cam.CFrame
		end
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local cur = current or want
		local alpha = math.clamp(dt * 3, 0, 1)
		cur = cur:Lerp(want, alpha)
		current = cur
		cam.CFrame = cur
		cam.FieldOfView += (fov - cam.FieldOfView) * alpha
	end)
end

return CameraController
