-- Soccer field, each player's own side, v6 (the map update; the copy maptest2 runs it as a LocalScript, the main game as
-- Controllers/SoccerController, made from this file by port/make_modules.py).
-- The user's asks, 2026-11-14, in their words: "when client leavs stadium the walls should go down, and going in it should
-- go up. after 5 minutes make walls go down, if player hits ball then walkls go up again. add exit button actually scaled
-- right on mobile/tablet bottom left not over hud of joystick or left side hud, also make sure it works on console too.
-- hitting ball after pressing exit should raise the walls again"; "for exit ui make it so theres no bottom drop shaddow in
-- the inner button"; "when boosting, max speed, flipping the pall launches significantly faster ... you can pitnch the ball
-- against the wall"; "add a "ball cam" which should make it so the camera follows the ball in the field and can be turned
-- on/off"; "still make the ball floatier , accelerate faster and lower gravity".
-- 1. WALLS (curved, rounded corners, on YOUR screen only): up when you drive onto the pitch; down the moment you are
--    outside the stadium; down for everyone when the 5:00 clock runs out (the server's TimeUp) until the ball is hit
--    again; down when you press EXIT, up again when you hit the ball (or come back in).
-- 2. BUTTONS, in one row. Touch: right of the steering pad, level with its bottom, sized from the pad itself (so they
--    scale with the game's own HUD on every phone and tablet); never over the pad or the left column.
--      EXIT      while your walls are up. Keys: L. Controller: left stick click (L3).
--      BALL CAM  while you are in the stadium. Keys: K. Controller: right stick click (R3). Green = on.
-- 3. BALL CAM (off until you turn it on; it stays as you set it): the camera keeps its own distance and height from your
--    car but swings round it so the ball is always ahead, and looks at the ball. Only while you sit in your car in the
--    stadium and the ball is there; a talk or the free cam takes the camera as always.
-- 4. YOUR KICK: the ball leaves at your car's own speed x a factor (the KICK table below: more with BOOST, in a flip, at top
--    speed, and most in a pinch against a wall), along where you were driving (a little toward where you struck it),
--    with some lift, and keeps gaining speed for a moment after (After / AfterGain). Where another player's game
--    simulates the ball, the server sets it.
-- 5. The ball stays in: while your game simulates it, it bounces off the field's edge and lid.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local player = Players.LocalPlayer
local field = ReplicatedStorage:WaitForChild("SoccerField")
local template = field:WaitForChild("Walls")
local kickEvent = field:WaitForChild("Kick")
local centre = field:GetAttribute("Centre")
local hx, z0, z1 = field:GetAttribute("HalfX"), field:GetAttribute("Z0"), field:GetAttribute("Z1")
local lo, hi = field:GetAttribute("Min"), field:GetAttribute("Max")
local goalHalf, goalDepth = field:GetAttribute("GoalHalf"), field:GetAttribute("GoalDepth")
local DROP = field:GetAttribute("Drop") or 64
local OUT_X = field:GetAttribute("WallOut") or 52 -- past the lines by this much = outside the stadium
local OUT_Z = goalDepth + 14
local wallFoot = field:GetAttribute("WallFoot") or 6 -- the walls' foot stands this far outside the lines
local RISE = 1.0
-- THE KICK. The ball leaves at car speed x a factor + Base:
--   driving x1.6; BOOST on x2.4; a flip x2.6 (with BOOST x3.0); at top speed (Fast studs/s or more) +0.5 on top.
--   A PINCH (the ball at a side or end wall and the car driving it into the wall): x3.4 (+ the same extras) + PinchBase,
--   and it shoots ALONG the wall. Then for After seconds it gains AfterGain of that speed on top ("accelerate faster").
--   Nothing leaves faster than Max.
local KICK = {
	Min = 8, Again = 0.3, Base = 25, Max = 900,
	Drive = 1.6, Boost = 2.4, Flip = 2.6, FlipBoost = 3.0, Fast = 140, FastExtra = 0.5,
	Lift = 0.22, FlipLift = 0.45,
	Pinch = 3.4, PinchBase = 60, PinchLift = 0.28, PinchReach = 4, PinchInto = 0.25, PinchOff = 0.35,
	After = 0.35, AfterGain = 0.3,
}
local BALL_R = 7
local EXIT_KEY, EXIT_PAD = Enum.KeyCode.L, Enum.KeyCode.ButtonL3
local CAM_KEY, CAM_PAD = Enum.KeyCode.K, Enum.KeyCode.ButtonR3
-- (2026-11-14, user: "in settings add a place to change the key bind for ball cam") the BALL CAM key is the player's setting where
-- the game has one: my attribute SettingBallCamKey = an Enum.KeyCode name (SettingsController); none (the local copy): K
local CAM_TEXT = { Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9" }
local function camKey(): Enum.KeyCode
	local name = player:GetAttribute("SettingBallCamKey")
	if type(name) == "string" then
		local ok, kc = pcall(function() return (Enum.KeyCode :: any)[name] end)
		if ok and typeof(kc) == "EnumItem" then return kc end
	end
	return Enum.KeyCode.K
end
CAM_KEY = camKey()
local CAM = { Turn = 9, MinDist = 7, MinHeight = 3, MaxHeight = 40 } -- ball cam: how fast it swings round (1/s), limits

local walls = nil
local basePivot = nil
local up, target, shown = 0, 0, -1
local armed = true -- EXIT disarms the walls; hitting the ball or coming back in arms them again
local inStadium = false
local ballCam = false

---------------------------------------------------------------------------------------------------------------------
-- the buttons
local gui = Instance.new("ScreenGui")
gui.Name = "SoccerExit"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Enabled = false
local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.Size = UDim2.fromScale(1, 1)
root.Parent = gui

type Btn = { button: TextButton, corner: UICorner, stroke: UIStroke, word: TextLabel, hint: TextLabel, glyph: ImageLabel, wide: number, key: string, pad: Enum.KeyCode }
-- one flat fill inside its darker outline (no darker foot: the user asked it gone)
local function makeButton(name: string, text: string, wide: number, key: string, pad: Enum.KeyCode): Btn
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = true
	button.Text = ""
	button.Selectable = false
	button.Visible = false
	button.Parent = root
	local corner = Instance.new("UICorner")
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.BackgroundTransparency = 1
	word.Font = Enum.Font.GothamBlack
	word.Text = text
	word.TextColor3 = Color3.new(1, 1, 1)
	word.ZIndex = 3
	word.Parent = button
	local hint = Instance.new("TextLabel") -- the key (keyboard)
	hint.Name = "Key"
	hint.Font = Enum.Font.GothamBold
	hint.Text = key
	hint.TextColor3 = Color3.new(1, 1, 1)
	hint.ZIndex = 3
	hint.Visible = false
	hint.Parent = button
	local hintCorner = Instance.new("UICorner")
	hintCorner.CornerRadius = UDim.new(0.25, 0)
	hintCorner.Parent = hint
	local glyph = Instance.new("ImageLabel") -- the controller's own picture of the button
	glyph.Name = "Glyph"
	glyph.BackgroundTransparency = 1
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.ZIndex = 3
	glyph.Visible = false
	glyph.Parent = button
	return { button = button, corner = corner, stroke = stroke, word = word, hint = hint, glyph = glyph, wide = wide, key = key, pad = pad }
end
local function paint(b: Btn, fill: Color3, edge: Color3)
	b.button.BackgroundColor3 = fill
	b.stroke.Color = edge -- (a darker shade of the fill)
	b.hint.BackgroundColor3 = edge
end
local exitBtn = makeButton("Exit", "EXIT", 2.1, "L", EXIT_PAD)
paint(exitBtn, Color3.fromRGB(206, 58, 58), Color3.fromRGB(112, 26, 26))
local camBtn = makeButton("BallCam", "BALL CAM", 3.3, CAM_TEXT[CAM_KEY.Name] or CAM_KEY.Name, CAM_PAD)
local function paintCam()
	if ballCam then
		paint(camBtn, Color3.fromRGB(52, 168, 96), Color3.fromRGB(24, 92, 50))
	else
		paint(camBtn, Color3.fromRGB(62, 68, 80), Color3.fromRGB(30, 33, 40))
	end
end
paintCam()
gui.Parent = player:WaitForChild("PlayerGui")

local function pressExit()
	armed = false
	target = 0
end
local function pressCam()
	ballCam = not ballCam
	paintCam()
end
exitBtn.button.Activated:Connect(pressExit)
camBtn.button.Activated:Connect(pressCam)

-- which device is in the player's hands now
local device = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "touch" else "keys"
local function setDevice(t: Enum.UserInputType)
	if t == Enum.UserInputType.Touch then
		device = "touch"
	elseif string.sub(t.Name, 1, 7) == "Gamepad" then
		device = "pad"
	elseif t == Enum.UserInputType.Keyboard or string.sub(t.Name, 1, 5) == "Mouse" then
		device = "keys"
	end
end
setDevice(UserInputService:GetLastInputType())
UserInputService.LastInputTypeChanged:Connect(setDevice)

-- the game's own steering pad (UI/TouchControls names it SteerPad), if it is on screen
local pad: GuiObject? = nil
local function steerPad(): GuiObject?
	if pad and pad.Parent and pad:IsDescendantOf(player) then return pad end
	pad = nil
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local found = pg and pg:FindFirstChild("SteerPad", true)
	if found and found:IsA("GuiObject") then pad = found end
	return pad
end
local function onScreen(g: GuiObject): boolean
	if g.AbsoluteSize.X < 2 then return false end
	local cur: Instance? = g
	while cur and cur ~= player do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		if cur:IsA("ScreenGui") and not cur.Enabled then return false end
		cur = cur.Parent
	end
	return true
end

-- size and place the shown buttons in one row, in screen pixels (every ScreenGui's Absolute* values are in one space)
local laid = ""
local function layout(showExitBtn: boolean, showCamBtn: boolean)
	local view = root.AbsoluteSize
	local origin = root.AbsolutePosition
	if view.X < 10 then return end
	local p = steerPad()
	local h, x, y
	if device == "touch" and p and onScreen(p) then
		-- right of the pad, level with its bottom; sized from the pad (it carries the HUD's own scale)
		local ps, pp = p.AbsoluteSize, p.AbsolutePosition
		h = math.max(44, math.floor(ps.Y * 0.44))
		x = pp.X + ps.X + math.floor(ps.Y * 0.3)
		y = pp.Y + ps.Y - h
	else
		-- no pad (keys / controller, or a touch screen whose pad is away): low on the left, right of the left column
		h = math.clamp(math.floor(view.Y * 0.075), 44, 86)
		x = origin.X + math.floor(view.X * 0.27)
		y = origin.Y + view.Y - h - math.floor(view.Y * 0.04)
	end
	local key = ("%d,%d,%d,%s,%s,%s"):format(x, y, h, device, tostring(showExitBtn), tostring(showCamBtn))
	if key == laid then return end
	laid = key
	local extra = if device == "touch" then 0 else h * 0.9 -- room for the key / the glyph
	local gap = math.floor(h * 0.28)
	for _, row in { { exitBtn, showExitBtn }, { camBtn, showCamBtn } } do
		local b, on = row[1] :: Btn, row[2]
		b.button.Visible = on
		if on then
			local label = math.floor(h * b.wide)
			local w = math.floor(label + extra)
			b.button.Position = UDim2.fromOffset(x - origin.X, y - origin.Y)
			b.button.Size = UDim2.fromOffset(w, h)
			b.corner.CornerRadius = UDim.new(0, math.floor(h * 0.26))
			b.stroke.Thickness = math.max(2, math.floor(h * 0.06))
			b.word.TextSize = math.floor(h * 0.44)
			b.word.Size = UDim2.fromOffset(label, h)
			b.word.Position = UDim2.fromOffset(0, 0)
			local box = math.floor(h * 0.56)
			for _, g in { b.hint, b.glyph } do
				g.Size = UDim2.fromOffset(box, box)
				g.Position = UDim2.fromOffset(math.floor(label - h * 0.08), math.floor((h - box) / 2))
			end
			b.hint.TextSize = math.floor(box * 0.62)
			b.hint.Visible = device == "keys"
			b.glyph.Visible = device == "pad"
			if device == "pad" then
				local ok, image = pcall(function() return UserInputService:GetImageForKeyCode(b.pad) end)
				b.glyph.Image = if ok then image else ""
			end
			x += w + gap
		end
	end
end

local boundExit, boundCam = false, false
local function bind(name: string, on: boolean, was: boolean, fn: () -> (), ...: Enum.KeyCode): boolean
	if on and not was then
		ContextActionService:BindActionAtPriority(name, function(_, state)
			if state == Enum.UserInputState.Begin then fn() end
			return Enum.ContextActionResult.Sink
		end, false, 3000, ...)
	elseif not on and was then
		ContextActionService:UnbindAction(name)
	end
	return on
end
-- the setting changed: the new key on the button, and the action bound again with it (showButtons binds it on its next turn)
player:GetAttributeChangedSignal("SettingBallCamKey"):Connect(function()
	local kc = camKey()
	if kc == CAM_KEY then return end
	CAM_KEY = kc
	camBtn.key = CAM_TEXT[kc.Name] or kc.Name
	camBtn.hint.Text = camBtn.key
	if boundCam then
		ContextActionService:UnbindAction("SoccerBallCam")
		boundCam = false
	end
end)
local function showButtons(showExitBtn: boolean, showCamBtn: boolean)
	local any = showExitBtn or showCamBtn
	if gui.Enabled ~= any then gui.Enabled = any end
	boundExit = bind("SoccerExit", showExitBtn, boundExit, pressExit, EXIT_KEY, EXIT_PAD)
	boundCam = bind("SoccerBallCam", showCamBtn, boundCam, pressCam, CAM_KEY, CAM_PAD)
	if any then layout(showExitBtn, showCamBtn) end
end

---------------------------------------------------------------------------------------------------------------------
local function where(): Vector3?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp and hrp.Position
end
-- the car I sit in: its model and the part I sit on
local function myCar(): (Model?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat then return nil, nil end
	local model = seat:FindFirstAncestorOfClass("Model")
	while model and model.Parent and model.Parent:IsA("Model") do
		model = model.Parent :: Model
	end
	return model, seat
end

local ball = nil
local lastHit = 0
local burnUntil, burnAccel = 0, 0 -- the moment after my kick in which the ball still gains speed
-- (2026-11-14, user: "someone thats in a chase shouldnt be able to hit or see the soccer ball") in a police chase (my attribute
-- Heat, ChaseService) the ball is unseen on my screen and my hits don't count; the server keeps my car from touching it
local function inChase(): boolean
	return (tonumber(player:GetAttribute("Heat")) or 0) > 0
end
local ballHidden = false
local hiddenFx: { [Instance]: boolean } = {}
local function hideBall(on: boolean)
	ballHidden = on
	local b = ball
	if not b then return end
	b.LocalTransparencyModifier = if on then 1 else 0
	for _, x in b:GetDescendants() do
		if x:IsA("BasePart") or x:IsA("Decal") then
			(x :: any).LocalTransparencyModifier = if on then 1 else 0
		elseif x:IsA("ParticleEmitter") or x:IsA("Trail") or x:IsA("Beam") or x:IsA("Light") or x:IsA("Highlight") or x:IsA("BillboardGui") or x:IsA("SurfaceGui") then
			if on then
				if hiddenFx[x] == nil then hiddenFx[x] = (x :: any).Enabled end
				(x :: any).Enabled = false
			elseif hiddenFx[x] ~= nil then
				(x :: any).Enabled = hiddenFx[x]
				hiddenFx[x] = nil
			end
		end
	end
end
local function hookBall(b: BasePart)
	ball = b
	ballHidden = false
	table.clear(hiddenFx)
	b.Touched:Connect(function(hit)
		local now = os.clock()
		if now - lastHit < KICK.Again then return end
		if inChase() then return end -- (no kick from a player the police are after)
		local car, seat = myCar()
		if not car or not seat or not hit:IsDescendantOf(car) then return end
		local body = seat.AssemblyRootPart or seat
		local v = body.AssemblyLinearVelocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local speed = flat.Magnitude
		if speed < KICK.Min then return end
		lastHit = now
		local dir = flat.Unit
		local to = b.Position - body.Position
		to = Vector3.new(to.X, 0, to.Z)
		if to.Magnitude > 0.1 then dir = (dir * 0.6 + to.Unit * 0.4).Unit end
		local flip = body.AssemblyAngularVelocity.Magnitude > 4.5
		local boost = car:GetAttribute("BoostActive") == true
		local factor = if flip then (if boost then KICK.FlipBoost else KICK.Flip) elseif boost then KICK.Boost else KICK.Drive
		if speed >= KICK.Fast then factor += KICK.FastExtra end
		local base, lift = KICK.Base, if flip then KICK.FlipLift else KICK.Lift
		-- a PINCH: the ball is at a wall (a side wall, or an end wall beside the goal) and I drive it into that wall
		local bp = b.Position
		local wallN: Vector3? = nil -- the wall's direction into the field
		local wx = hx + wallFoot - BALL_R - KICK.PinchReach
		if math.abs(bp.X - centre.X) > wx then
			wallN = Vector3.new(if bp.X > centre.X then -1 else 1, 0, 0)
		elseif math.abs(bp.X - centre.X) > goalHalf + 16 then
			if bp.Z < z0 - wallFoot + BALL_R + KICK.PinchReach then
				wallN = Vector3.new(0, 0, 1)
			elseif bp.Z > z1 + wallFoot - BALL_R - KICK.PinchReach then
				wallN = Vector3.new(0, 0, -1)
			end
		end
		if wallN and flat:Dot(-wallN) > speed * KICK.PinchInto then
			local along = flat - wallN * flat:Dot(wallN) -- my speed along the wall
			if along.Magnitude < speed * 0.2 then
				-- straight into the wall: it squirts out along the wall, away from where I struck it
				local side = to - wallN * to:Dot(wallN)
				along = if side.Magnitude > 0.5 then side else Vector3.new(wallN.Z, 0, -wallN.X)
			end
			dir = (along.Unit + wallN * KICK.PinchOff).Unit
			factor += KICK.Pinch - KICK.Drive
			base, lift = KICK.PinchBase, KICK.PinchLift
		end
		local out = math.min(speed * factor + base, KICK.Max)
		local vel = dir * out + Vector3.yAxis * out * lift
		armed = true -- a hit brings my walls back
		local mine = false
		pcall(function() mine = b:IsNetworkOwner() end)
		if mine then
			if b.AssemblyLinearVelocity:Dot(dir) < out then b.AssemblyLinearVelocity = vel end
			burnUntil, burnAccel = now + KICK.After, out * KICK.AfterGain / KICK.After
			kickEvent:FireServer() -- (the server counts the hit: the sound, the clock)
		else
			kickEvent:FireServer(vel)
		end
	end)
end
local function findBall()
	local map = workspace:FindFirstChild("Map")
	local mid = map and map:FindFirstChild("MidPark")
	local soccer = mid and mid:FindFirstChild("Soccer")
	local b = soccer and soccer:FindFirstChild("Ball")
	if b and b ~= ball and b:IsA("BasePart") then hookBall(b) end
end

-- the ball while this game simulates it: the gain after my kick, and it stays in the field
RunService.Heartbeat:Connect(function(dt)
	local b = ball
	if not b or not b.Parent or b.Anchored then return end
	local mine = false
	pcall(function() mine = b:IsNetworkOwner() end)
	if not mine then return end
	local p, v = b.Position, b.AssemblyLinearVelocity
	if os.clock() < burnUntil then
		local sp = v.Magnitude
		if sp > 1 and sp < KICK.Max then
			v += v.Unit * math.min(burnAccel * dt, KICK.Max - sp)
			b.AssemblyLinearVelocity = v
		end
	end
	local zLo, zHi = lo.Z, hi.Z
	if math.abs(p.X - centre.X) < goalHalf then zLo -= goalDepth; zHi += goalDepth end
	local np, nv = p, v
	if p.X < lo.X then np = Vector3.new(lo.X, np.Y, np.Z); nv = Vector3.new(math.abs(nv.X) * 0.8, nv.Y, nv.Z) end
	if p.X > hi.X then np = Vector3.new(hi.X, np.Y, np.Z); nv = Vector3.new(-math.abs(nv.X) * 0.8, nv.Y, nv.Z) end
	if p.Z < zLo then np = Vector3.new(np.X, np.Y, zLo); nv = Vector3.new(nv.X, nv.Y, math.abs(nv.Z) * 0.8) end
	if p.Z > zHi then np = Vector3.new(np.X, np.Y, zHi); nv = Vector3.new(nv.X, nv.Y, -math.abs(nv.Z) * 0.8) end
	if p.Y > hi.Y then np = Vector3.new(np.X, hi.Y, np.Z); nv = Vector3.new(nv.X, -math.abs(nv.Y) * 0.8, nv.Z) end
	if np ~= p then
		b.CFrame = b.CFrame.Rotation + np
		b.AssemblyLinearVelocity = nv
	end
end)

-- BALL CAM: after the game's own driving camera (Camera + 1) and before a talk's (+ 20) and the free cam's (+ 25)
local camDir: Vector3? = nil
RunService:BindToRenderStep("SoccerBallCam", Enum.RenderPriority.Camera.Value + 15, function(dt)
	local b = ball
	if not ballCam or not inStadium or not b or not b.Parent or b.Transparency >= 1
		or player:GetAttribute("TalkActive") == true or player:GetAttribute("FreeCam") == true then
		camDir = nil
		return
	end
	local _, seat = myCar()
	local cam = workspace.CurrentCamera
	if not seat or not cam then
		camDir = nil
		return
	end
	local carPos = seat.Position
	local off = cam.CFrame.Position - carPos
	local dist = Vector3.new(off.X, 0, off.Z).Magnitude
	if dist < CAM.MinDist then -- (first person: left alone)
		camDir = nil
		return
	end
	local to = b.Position - carPos
	to = Vector3.new(to.X, 0, to.Z)
	if to.Magnitude > 4 then
		local want = to.Unit
		if camDir then
			local blended = camDir + (want - camDir) * math.min(1, dt * CAM.Turn)
			camDir = if blended.Magnitude > 0.05 then blended.Unit else want
		else
			camDir = want
		end
	end
	if not camDir then return end
	local height = math.clamp(off.Y, CAM.MinHeight, CAM.MaxHeight)
	local from = carPos - camDir * dist + Vector3.yAxis * height
	cam.CFrame = CFrame.lookAt(from, b.Position)
	cam.Focus = CFrame.new(carPos)
end)

local tick = 0
RunService.RenderStepped:Connect(function(dt)
	tick += dt
	if tick > 0.5 then
		tick = 0
		if not ball or not ball.Parent then
			ball = nil
			findBall()
		end
	end
	if ball and inChase() ~= ballHidden then
		hideBall(not ballHidden)
	end
	local pos = where()
	if pos then
		local dx, z = math.abs(pos.X - centre.X), pos.Z
		local inField = dx < hx - 12 and z > z0 + 12 and z < z1 - 12 and pos.Y < 80
		local outside = dx > hx + OUT_X or z < z0 - OUT_Z or z > z1 + OUT_Z
		inStadium = not outside
		if outside then
			target = 0 -- left the stadium: down at once
			armed = true -- ...and up again the next time in
		elseif (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
			-- (2026-11-14, user: "make it so you cant activate soccer walls while in a chase") in a police chase (player attribute Heat,
			-- ChaseService): no walls, and walls that are up go down; out of the chase they come up as before
			target = 0
		elseif field:GetAttribute("TimeUp") == true or not armed then
			target = 0 -- the 5:00 ran out (until the ball is hit again), or EXIT was pressed (until I hit the ball)
		elseif inField then
			target = 1
		end
	else
		inStadium = false
	end
	showButtons(target == 1 and up > 0.4, inStadium and ball ~= nil and (myCar()) ~= nil and not ballHidden)
	if target == 1 and not walls then
		walls = template:Clone()
		-- (never the wall-ride tag on these: the car's wall-ride assist would build its unseen ramp in front of them)
		for _, d in walls:GetDescendants() do
			if d:HasTag("RideWall") then d:RemoveTag("RideWall") end
		end
		basePivot = walls:GetPivot()
		walls:PivotTo(basePivot + Vector3.new(0, -DROP, 0))
		walls.Parent = workspace
		shown = -1
	end
	if not walls then return end
	if up ~= target then
		up = math.clamp(up + (if target > up then dt else -dt) / RISE, 0, 1)
	end
	if up ~= shown then
		shown = up
		local e = up * up * (3 - 2 * up)
		walls:PivotTo(basePivot + Vector3.new(0, -DROP * (1 - e), 0))
	end
	if up == 0 and target == 0 then
		walls:Destroy()
		walls = nil
	end
end)
