--!strict
-- FreeCamController: the FREE CAM (2026-11-13, user: "in settings also let players go in free cam ... look move, zoom in,
-- move faster, speed. normal zoom, hide controls and exit ... adjust for each device so pc/touch/controller").
-- SETTINGS > FREE CAM calls FreeCamController.enter(): the settings close and the camera flies free from where it was;
-- the player's car / character stays where it is. Numbers, keys and rules: Shared/FreeCamConfig. The controls on screen:
-- UI/FreeCamHud.
--
-- While it is on (LocalPlayer attribute FreeCam = true, this client only):
--   * The camera is ours, in our own RenderStep at Camera + 25 (after CameraController + 1, OnFootController + 10 and a
--     talk's + 20): position, look (yaw / pitch, no roll) and zoom (the field of view).
--   * The game's own "something else owns the screen and the camera" switch is on, the LocalPlayer attribute TalkActive
--     (Controllers/TalkController's, every hook it has): CameraController takes no free look / zoom input,
--     DriveController takes no input and eases a rolling car to a stop, OnFootController turns the character's controls
--     off and leaves the camera alone, the HUD, the minimap, MissionHud, the ping and TELEPORT TO ROAD hide, nobody can be
--     talked to, the world map stays shut. We set it on entering and clear it on leaving, on every path; we never enter
--     while a talk has it. UI.modal is on too (the HUD's own keys rest, no panel pops up over it).
--   * DriveController.state().camera reads "Third" (a hook there): in first person your driver is hidden and the glass
--     cleared, so the free cam would show an empty car. CarVisualController.setFirstPerson(false) for the same reason;
--     both are put back on leaving.
--   * Every key and controller button the free cam uses, and the game's other ones (FreeCamConfig.Sink), are held by
--     one ContextAction at High + 80: nothing else reacts (E / F / X never enter or exit the car, V never switches view).
-- Leaving (EXIT, F, controller B, or by itself): driving or riding along, CameraController carries on from the state it
-- kept (it ran underneath all along); on foot Roblox's camera gets back the exact CFrame, focus, field of view and type
-- it had (moved by as much as the character moved meanwhile).
-- It never starts, and ends by itself at once, where it would break something (FreeCamConfig.Rules): an arrest, a police
-- chase, Admin Abuse's film and run, a race or a race lobby, the tutorial, a story quest; also outside the world (menu,
-- garage, intro), when the car / the seat changes (in or out of the car), and when the character dies. A refused press
-- says why (UI/Notice).
-- HIDE CONTROLS (H, controller Y, the button): everything on screen goes; the same key / button brings it back, on touch
-- a tap anywhere (a drag still looks round). Hidden, keys / sticks / the mouse work as before.
-- API: FreeCamController.enter() -> boolean, why?    FreeCamController.exit(why?)    FreeCamController.active()
--      FreeCamController.blocked() -> why?           FreeCamController.state()
--      (UI/FreeCamHud's buttons) .speedStep(dir) .zoomStep(dir) .zoomReset() .setHidden(on) .setTouch(x, z, lift, fast)
-- Studio checks: FreeCamController.deps (stand-ins for the modules it uses), .debugPlayer, .debugCamera, .debugInput
-- ({ move = Vector3, look = Vector2 (degrees/s), fast = boolean, slow = boolean }), .step(dt) = one frame.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cfg = require(Shared:WaitForChild("FreeCamConfig")) :: any

local FreeCamController = {}
FreeCamController.deps = nil :: { [string]: any }?
FreeCamController.debugPlayer = nil :: any
FreeCamController.debugCamera = nil :: any
FreeCamController.debugInput = nil :: any
FreeCamController.lastExit = nil :: string? -- why the last free cam ended ("exit" = the player)

local ACTION = "RoadsterFreeCam"
local STEP = "RoadsterFreeCam"

local st = {
	on = false, hidden = false,
	pos = Vector3.zero, yaw = 0, pitch = 0,
	zoom = 1, zoomShown = 1, speed = Cfg.Speed.Default, vel = Vector3.zero,
	mode = nil :: string?, seat = nil :: any, saved = nil :: any,
	rmb = false, look = nil :: InputObject?, lookFrom = nil :: Vector2?, lookAt = 0, lookMoved = 0,
	fingers = {} :: { InputObject }, pinch = nil :: any,
	touch = { x = 0, z = 0, lift = 0, fast = false },
	held = {} :: { [string]: boolean },
	conns = {} :: { RBXScriptConnection },
	firstPerson = false, setTalk = false,
	hudKind = nil :: string?,
}

local function me(): any
	return FreeCamController.debugPlayer or Players.LocalPlayer
end

local function camera(): any
	return FreeCamController.debugCamera or workspace.CurrentCamera
end

-- The modules it works with, required lazily (they may load after us); a check puts stand-ins in FreeCamController.deps.
local cache: { [string]: any } = {}
local WHERE = {
	ui = { "UI", "UIController" }, hud = { "UI", "FreeCamHud" }, panels = { "UI", "PanelHost" }, notice = { "UI", "Notice" },
	drive = { "Controllers", "DriveController" }, carVisual = { "Controllers", "CarVisualController" },
}
local function dep(name: string): any
	local d = FreeCamController.deps
	if d then
		return d[name]
	end
	if cache[name] ~= nil then
		return cache[name] or nil
	end
	local w = WHERE[name]
	local ok, mod = pcall(function(): any
		local folder = script.Parent.Parent:FindFirstChild(w[1])
		local m = folder and folder:FindFirstChild(w[2])
		return if m then require(m :: ModuleScript) else nil
	end)
	cache[name] = if ok and type(mod) == "table" then mod else false
	return cache[name] or nil
end

local function attr(name: string): any
	local p = me()
	return if p then p:GetAttribute(name) else nil
end

local function character(): (Model?, Humanoid?, BasePart?)
	local p = me()
	local ok, char = pcall(function(): any
		return p.Character
	end)
	if not ok or typeof(char) ~= "Instance" then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	return char, hum, if root and root:IsA("BasePart") then root else nil
end

-- Where the player's body is: the car driven, else the character (the range is measured from it).
local function bodyPos(): Vector3?
	if attr("ClientMode") == "Driving" then
		local D = dep("drive")
		local car = D and D.getCar and D.getCar()
		local ch = car and car.PrimaryPart
		if ch then
			return ch.Position
		end
	end
	local _, _, root = character()
	return if root then root.Position else nil
end

-- TUNNELS 2026-11-23 (contract T1b, [update 2 tree/map-expansion/79_tunnels.lua): with the roads under the ground built
-- (Map.MXLand.Tunnels) the floor follows the player down, never more than -Range.Floor under them (in a tunnel at -36 the
-- camera still reaches the car); a place without the folder: the fixed floor, as before.
local function tunnelsStand(): boolean
	local map = workspace:FindFirstChild("Map")
	local land = map and map:FindFirstChild("MXLand")
	return land ~= nil and land:FindFirstChild("Tunnels") ~= nil
end

local function seatOf(): any
	local _, hum = character()
	return if hum then hum.SeatPart else nil
end

local function typing(): boolean
	if UserInputService:GetFocusedTextBox() ~= nil then
		return true
	end
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return bar ~= nil and bar.IsFocused
end

-- Why the free cam can't run now (a NoticeConfig key), or nil. entering = the press (our own TalkActive doesn't count
-- once it is on).
function FreeCamController.blocked(entering: boolean?): string?
	local mode = attr("ClientMode")
	if not Cfg.Modes[mode or ""] then
		return "busy"
	end
	for _, rule in Cfg.Rules do
		local v = attr(rule.attr)
		if Cfg.hit(rule, v) then
			if rule.lobbyWhy and not Cfg.RaceStates[tostring(v)] then
				return rule.lobbyWhy
			end
			return rule.why
		end
	end
	if entering and attr("TalkActive") == true then
		return "busy" -- (a talk owns the screen)
	end
	local _, hum = character()
	if hum and hum.Health <= 0 then
		return "busy"
	end
	return nil
end

function FreeCamController.active(): boolean
	return st.on
end

function FreeCamController.state(): any
	return {
		on = st.on, hidden = st.hidden, pos = st.pos, yaw = st.yaw, pitch = st.pitch, zoom = st.zoom, zoomShown = st.zoomShown,
		speed = st.speed, speedText = Cfg.speedText(st.speed), zoomText = Cfg.zoomText(st.zoom), fov = Cfg.fov(st.zoomShown),
		touch = table.clone(st.touch), mode = st.mode,
	}
end

local function refreshHud()
	local H = dep("hud")
	if H and H.update then
		pcall(H.update, FreeCamController.state())
	end
end

function FreeCamController.speedStep(dir: number)
	if not st.on then
		return
	end
	local n = math.clamp(st.speed + (if dir > 0 then 1 else -1), 1, #Cfg.Speed.Steps)
	if n ~= st.speed then
		st.speed = n
		refreshHud()
	end
end

local function setZoom(z: number)
	z = math.clamp(z, Cfg.Zoom.Min, Cfg.Zoom.Max)
	if math.abs(z - 1) < 0.04 then
		z = 1 -- (NORMAL ZOOM is a notch on the way past)
	end
	if z ~= st.zoom then
		st.zoom = z
		refreshHud()
	end
end

function FreeCamController.zoomStep(dir: number, ratio: number?)
	if not st.on then
		return
	end
	local k = ratio or Cfg.Zoom.Button
	setZoom(if dir > 0 then st.zoom * k else st.zoom / k)
end

function FreeCamController.zoomReset()
	if st.on then
		setZoom(1)
	end
end

function FreeCamController.setHidden(on: boolean)
	on = on == true
	if not st.on or on == st.hidden then
		return
	end
	st.hidden = on
	local H = dep("hud")
	if H and H.setHidden then
		pcall(H.setHidden, on)
	end
end

-- The touch stick and round buttons (UI/FreeCamHud): x right, z forward (-1..1), lift up / down (-1..1), FAST held.
function FreeCamController.setTouch(x: number, z: number, lift: number, fast: boolean)
	st.touch.x = math.clamp(tonumber(x) or 0, -1, 1)
	st.touch.z = math.clamp(tonumber(z) or 0, -1, 1)
	st.touch.lift = math.clamp(tonumber(lift) or 0, -1, 1)
	st.touch.fast = fast == true
end

local function turn(dYawDeg: number, dPitchDeg: number)
	local k = 1 / math.max(1, st.zoomShown)
	st.yaw = (st.yaw - math.rad(dYawDeg) * k) % (2 * math.pi)
	local lim = math.rad(Cfg.Look.Pitch)
	st.pitch = math.clamp(st.pitch - math.rad(dPitchDeg) * k, -lim, lim)
end

local function keyDown(list: { Enum.KeyCode }): boolean
	for _, k in list do
		if UserInputService:IsKeyDown(k) then
			return true
		end
	end
	return false
end

local function dead(v: number): number
	local d = Cfg.Look.StickDead
	if math.abs(v) < d then
		return 0
	end
	return (v - (if v > 0 then d else -d)) / (1 - d)
end

-- This frame's input: move (x right, y up, z forward, each -1..1), look from the stick (degrees/s), FAST held, SLOW
-- held (Ctrl / the controller's LB; user, 2026-11-14: "cntrl should slow down").
local function readInput(): (Vector3, Vector2, boolean, boolean)
	local dbg = FreeCamController.debugInput
	if dbg then
		return dbg.move or Vector3.zero, dbg.look or Vector2.zero, dbg.fast == true, dbg.slow == true
	end
	local x, y, z = st.touch.x, st.touch.lift, st.touch.z
	local fast = st.touch.fast
	local slow = false
	local look = Vector2.zero
	if not typing() and not GuiService.MenuIsOpen then
		local K = Cfg.Keys
		x += (if keyDown(K.right) then 1 else 0) - (if keyDown(K.left) then 1 else 0)
		z += (if keyDown(K.forward) then 1 else 0) - (if keyDown(K.back) then 1 else 0)
		y += (if keyDown(K.up) then 1 else 0) - (if keyDown(K.down) then 1 else 0)
		fast = fast or keyDown(K.fast)
		slow = keyDown(K.slow)
		if UserInputService.GamepadEnabled then
			local ok, list = pcall(UserInputService.GetGamepadState, UserInputService, Enum.UserInputType.Gamepad1)
			if ok and type(list) == "table" then
				local P = Cfg.Pad
				for _, input in list do
					local kc = input.KeyCode
					if kc == Enum.KeyCode.Thumbstick1 then
						x += dead(input.Position.X)
						z += dead(input.Position.Y)
					elseif kc == Enum.KeyCode.Thumbstick2 then
						look = Vector2.new(dead(input.Position.X), dead(input.Position.Y)) * Cfg.Look.Stick
					elseif kc == P.up then
						y += input.Position.Z
					elseif kc == P.down then
						y -= input.Position.Z
					elseif kc == P.fast and input.UserInputState == Enum.UserInputState.Begin then
						fast = true
					elseif kc == P.slow and input.UserInputState == Enum.UserInputState.Begin then
						slow = true
					end
				end
			end
		end
	end
	if st.held.fast then
		fast = true
	end
	if st.held.slow then
		slow = true
	end
	return Vector3.new(math.clamp(x, -1, 1), math.clamp(y, -1, 1), math.clamp(z, -1, 1)), look, fast, slow
end

local function rotation(): CFrame
	return CFrame.fromOrientation(st.pitch, st.yaw, 0)
end

-- One frame: ends it where it may not run, else moves the camera.
function FreeCamController.step(dt: number)
	if not st.on then
		return
	end
	local why = FreeCamController.blocked(false)
	if why or attr("ClientMode") ~= st.mode or seatOf() ~= st.seat or attr(Cfg.Attr) ~= true then
		FreeCamController.exit(why or "changed")
		return
	end
	dt = math.clamp(dt, 0, 0.1)
	local move, look, fast, slow = readInput()
	if look.Magnitude > 0 then
		turn(look.X * dt, -look.Y * dt)
	end
	-- zoom: the picture eases to the wanted zoom
	st.zoomShown += (st.zoom - st.zoomShown) * (1 - math.exp(-dt * Cfg.Zoom.Ease))
	-- move: along the view (forward / right) and straight up / down, the speed easing to the input's
	local S = Cfg.Speed
	local speed = S.Steps[st.speed] * (if slow then S.Slow elseif fast then S.Fast else 1)
	local rot = rotation()
	local want = (rot.RightVector * move.X + rot.LookVector * move.Z + Vector3.yAxis * move.Y) * speed
	st.vel += (want - st.vel) * (1 - math.exp(-dt * S.Ease))
	if st.vel.Magnitude < 0.01 and want.Magnitude == 0 then
		st.vel = Vector3.zero
	end
	local pos = st.pos + st.vel * dt
	-- inside the range round the player's body, never under the floor
	local centre = bodyPos()
	if centre then
		local off = pos - centre
		if off.Magnitude > Cfg.Range.Max then
			-- (at the edge it slides along it: only the speed going outward is lost)
			local out = off.Unit
			pos = centre + out * Cfg.Range.Max
			st.vel -= out * math.max(0, st.vel:Dot(out))
		end
	end
	local floor = Cfg.Range.Floor
	if centre and tunnelsStand() then -- TUNNELS 2026-11-23
		floor = math.min(floor, centre.Y + Cfg.Range.Floor)
	end
	if pos.Y < floor then
		pos = Vector3.new(pos.X, floor, pos.Z)
		st.vel = Vector3.new(st.vel.X, math.max(0, st.vel.Y), st.vel.Z)
	end
	st.pos = pos
	local cam = camera()
	if cam then
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local cf = CFrame.new(pos) * rot
		cam.CFrame = cf
		cam.Focus = cf * CFrame.new(0, 0, -16)
		cam.FieldOfView = Cfg.fov(st.zoomShown)
	end
	-- the controls follow the device in hand (keys, controller, touch)
	local ui = dep("ui")
	local kind = ui and ui.input
	if kind ~= st.hudKind then
		st.hudKind = kind
		local H = dep("hud")
		if H and H.rebuild then
			pcall(H.rebuild)
		end
		refreshHud()
	end
end

local function stopLook()
	if st.rmb then
		st.rmb = false
		pcall(function()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end)
	end
	st.look = nil
	table.clear(st.fingers)
	st.pinch = nil
end

local function touchPos(t: InputObject): Vector2
	return Vector2.new(t.Position.X, t.Position.Y)
end

-- The keys and buttons that do one thing per press.
local PRESS = { "speedDown", "speedUp", "zoomOut", "zoomIn", "zoomReset", "hide", "exit" }
local function onPress(name: string)
	if name == "exit" then
		FreeCamController.exit("exit")
	elseif name == "hide" then
		FreeCamController.setHidden(not st.hidden)
	elseif name == "speedDown" then
		FreeCamController.speedStep(-1)
	elseif name == "speedUp" then
		FreeCamController.speedStep(1)
	elseif name == "zoomOut" then
		FreeCamController.zoomStep(-1)
	elseif name == "zoomIn" then
		FreeCamController.zoomStep(1)
	elseif name == "zoomReset" then
		FreeCamController.zoomReset()
	end
end

local function bind()
	local byKey: { [Enum.KeyCode]: string } = {}
	local keys: { Enum.KeyCode } = {}
	local function add(kc: Enum.KeyCode, name: string)
		if byKey[kc] == nil then
			byKey[kc] = name
			table.insert(keys, kc)
		end
	end
	for name, list in Cfg.Keys do
		for _, kc in list do
			add(kc, name)
		end
	end
	for name, kc in Cfg.Pad do
		add(kc, name)
	end
	for _, kc in Cfg.Sink do
		add(kc, "sink")
	end
	ContextActionService:BindActionAtPriority(ACTION, function(_, state: Enum.UserInputState, input: InputObject)
		local name = byKey[input.KeyCode]
		if not name then
			return Enum.ContextActionResult.Pass
		end
		if (name == "fast" or name == "slow") and input.KeyCode == Cfg.Pad[name] then
			st.held[name] = state == Enum.UserInputState.Begin -- (the controller's FAST / SLOW: held)
		elseif state == Enum.UserInputState.Begin and table.find(PRESS, name) then
			onPress(name)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 80, table.unpack(keys))

	local function on(signal: RBXScriptSignal, fn: (...any) -> ())
		table.insert(st.conns, signal:Connect(fn))
	end
	on(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			st.rmb = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- fingers on the open screen (never on a button): one looks round, two pinch the zoom
			table.insert(st.fingers, input)
			if #st.fingers == 2 and not st.pinch then
				local a, b = st.fingers[1], st.fingers[2]
				st.pinch = { a = a, b = b, d0 = (touchPos(a) - touchPos(b)).Magnitude, z0 = st.zoom }
				st.look = nil
			elseif not st.look and not st.pinch then
				st.look, st.lookFrom, st.lookAt, st.lookMoved = input, touchPos(input), os.clock(), 0
			end
		end
	end)
	on(UserInputService.InputChanged, function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if not processed then
				FreeCamController.zoomStep(input.Position.Z, Cfg.Zoom.Wheel) -- wheel up = in
			end
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and st.rmb then
			turn(input.Delta.X * Cfg.Look.Mouse, input.Delta.Y * Cfg.Look.Mouse)
		elseif st.pinch and (input == st.pinch.a or input == st.pinch.b) then
			local d = (touchPos(st.pinch.a) - touchPos(st.pinch.b)).Magnitude - st.pinch.d0
			setZoom(st.pinch.z0 * Cfg.Zoom.Pinch ^ (d / 100)) -- fingers apart = in
		elseif input == st.look then
			turn(input.Delta.X * Cfg.Look.Touch, input.Delta.Y * Cfg.Look.Touch)
			if st.lookFrom then
				st.lookMoved = math.max(st.lookMoved, (touchPos(input) - st.lookFrom).Magnitude)
			end
		end
	end)
	on(UserInputService.InputEnded, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and st.rmb then
			st.rmb = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local i = table.find(st.fingers, input)
			if i then
				table.remove(st.fingers, i)
			end
			if st.pinch and (input == st.pinch.a or input == st.pinch.b) then
				st.pinch = nil
			end
			if input == st.look then
				st.look = nil
				-- hidden controls: a tap (not a drag) brings them back
				local T = Cfg.Look.Tap
				if st.hidden and os.clock() - st.lookAt <= T.Seconds and st.lookMoved <= T.Pixels then
					FreeCamController.setHidden(false)
				end
			end
		end
	end)
	on(UserInputService.WindowFocusReleased, function()
		stopLook()
		table.clear(st.held)
	end)
end

local function unbind()
	pcall(function()
		ContextActionService:UnbindAction(ACTION)
	end)
	for _, c in st.conns do
		c:Disconnect()
	end
	table.clear(st.conns)
	stopLook()
	table.clear(st.held)
end

-- SETTINGS > FREE CAM. true = it is on; false + why (a NoticeConfig key, shown as a notice).
function FreeCamController.enter(): (boolean, string?)
	if st.on then
		return true, nil
	end
	local why = FreeCamController.blocked(true)
	local cam = camera()
	if not why and not cam then
		why = "busy"
	end
	if why then
		local N = dep("notice")
		if N and N.show then
			pcall(N.show, why)
		end
		return false, why
	end
	local P = dep("panels")
	if P and P.close then
		pcall(P.close)
	end
	local p = me()
	local _, _, root = character()
	local ui = dep("ui")
	st.saved = {
		cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, kind = cam.CameraType, subject = cam.CameraSubject,
		rootPos = if root then root.Position else nil,
		modal = if ui then ui.modal == true else nil,
	}
	st.mode, st.seat = attr("ClientMode"), seatOf()
	-- from where the camera is, looking where it looks (level: no roll)
	local cf = cam.CFrame
	local lv = cf.LookVector
	st.pos = cf.Position
	st.yaw = math.atan2(-lv.X, -lv.Z)
	st.pitch = math.clamp(math.asin(math.clamp(lv.Y, -1, 1)), -math.rad(Cfg.Look.Pitch), math.rad(Cfg.Look.Pitch))
	-- the picture starts at the zoom it has and eases to NORMAL ZOOM
	local Z = Cfg.Zoom
	st.zoomShown = math.clamp(math.tan(math.rad(Z.Normal / 2)) / math.tan(math.rad(math.clamp(cam.FieldOfView, 1, 120) / 2)), Z.Min, Z.Max)
	st.zoom = 1
	st.speed = Cfg.Speed.Default
	st.vel = Vector3.zero
	st.hidden = false
	st.touch = { x = 0, z = 0, lift = 0, fast = false }
	st.hudKind = ui and ui.input
	-- first person (read before the attribute goes on: DriveController.state().camera says "Third" from then): the
	-- driver hidden and the glass cleared would show an empty car
	local D = dep("drive")
	st.firstPerson = false
	if st.mode == "Driving" and D and D.state then
		local ok, s = pcall(D.state)
		st.firstPerson = ok and type(s) == "table" and s.camera == "First"
	end
	st.on = true
	p:SetAttribute(Cfg.Attr, true)
	st.setTalk = p:GetAttribute("TalkActive") ~= true
	if st.setTalk then
		p:SetAttribute("TalkActive", true)
	end
	if ui then
		ui.modal = true
	end
	local V = dep("carVisual")
	if st.firstPerson and V and V.setFirstPerson then
		pcall(V.setFirstPerson, false)
	end
	pcall(function()
		GuiService.SelectedObject = nil
		-- (shift lock on foot leaves the mouse locked to the middle: free, so the buttons can be clicked; Roblox's
		-- camera sets it again once it is back)
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end)
	if not FreeCamController.deps then
		bind()
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 25, function(dt: number)
			local ok, err = pcall(FreeCamController.step, dt)
			if not ok then
				warn("[FreeCam]", err)
				pcall(FreeCamController.exit, "error")
			end
		end)
	end
	local H = dep("hud")
	if H and H.show then
		local ok, err = pcall(H.show, FreeCamController)
		if not ok then
			warn("[FreeCam] controls:", err)
		end
	end
	refreshHud()
	return true, nil
end

-- EXIT, or by itself (why = the rule that ended it, "changed", "error"). Safe to call at any time.
function FreeCamController.exit(why: string?)
	if not st.on then
		return
	end
	st.on = false
	if not FreeCamController.deps then
		pcall(function()
			RunService:UnbindFromRenderStep(STEP)
		end)
	end
	unbind()
	local H = dep("hud")
	if H and H.hide then
		pcall(H.hide)
	end
	local p = me()
	local saved = st.saved
	st.saved = nil
	local V = dep("carVisual")
	local mode = attr("ClientMode")
	if st.firstPerson and V and V.setFirstPerson and mode == "Driving" then
		pcall(V.setFirstPerson, true)
	end
	st.firstPerson = false
	-- the camera: on foot (not riding along) Roblox's gets back exactly what it had; in a car CameraController's next
	-- frame is the view it kept; anywhere else (a menu, a film) the new owner sets it
	local cam = camera()
	local seat = seatOf()
	if cam and saved and mode == "OnFoot" and st.mode == "OnFoot" and seat == nil and st.seat == nil then
		local _, hum, root = character()
		local shift = if root and saved.rootPos then root.Position - saved.rootPos else Vector3.zero
		cam.CFrame = saved.cf + shift
		cam.Focus = saved.focus + shift
		cam.FieldOfView = saved.fov
		cam.CameraType = if saved.kind == Enum.CameraType.Scriptable then Enum.CameraType.Custom else saved.kind
		if hum then
			cam.CameraSubject = hum
		elseif saved.subject then
			cam.CameraSubject = saved.subject
		end
	end
	local ui = dep("ui")
	if ui and saved and saved.modal ~= nil then
		ui.modal = saved.modal
	end
	if p then
		if st.setTalk and p:GetAttribute("TalkActive") == true then
			p:SetAttribute("TalkActive", nil)
		end
		st.setTalk = false
		p:SetAttribute(Cfg.Attr, nil)
	end
	FreeCamController.lastExit = why
end

function FreeCamController:Init() end

function FreeCamController:Start()
	-- an attribute left over (a reload) would keep the controls locked
	local p = me()
	if p and p:GetAttribute(Cfg.Attr) ~= nil then
		p:SetAttribute(Cfg.Attr, nil)
	end
end

return FreeCamController
