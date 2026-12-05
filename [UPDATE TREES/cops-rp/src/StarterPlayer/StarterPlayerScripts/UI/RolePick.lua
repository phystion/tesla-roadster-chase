--!strict
--[[
	RolePick (COPS RP, local copy `[UPDATE TREES\COPS RP.rbxl` only, 2026-11-06; never in the live game until the user says so): COP or
	THIEF, after PLAY (user: "after pressing play it gives you an option to be a cop or be a Theif. with the roadster").
	Second version (user, 2026-11-06: "after pressing play cop and thief need to be in a new background -> no music. improve ui to look more
	like the title screen and cop is not a tesla roadster its a cop car", then "also i think we need to make it so being a police officer you
	have to purchase for $"):
	  * the background is Shared/RoleScene: the police car cops drive (Shared/CopCarBody, light bar flashing) and your own Roadster parked
	    in front of the Police HQ at night; no music (MenuController stops the lobby song and its showcase before this opens), the world's
	    sounds faded out. The title screen's own GUI is hidden while it is up.
	  * the title screen's look (UI/MenuKit): smoked-glass buttons with the heavy italic type, the dark shading at the top and bottom, the
	    staggered slide in. CHOOSE YOUR SIDE at the top with a blue | red line; BACK and your cash at the top left; the COP button under the
	    police car, THIEF under the Roadster, each with its Astra icon and one line. Hovering / selecting a side eases the view toward its car.
	  * COP shows its price (padlock + cash, CopsConfig.Unlock) until bought: pressing it sends CopUpgrade("Role") and the server takes the
	    cash and makes you a cop in one go; short of cash it says how much more and offers the cash pack for it (PanelHost.offerCash).
	Third version (user, 2026-11-06: "improve the ui too when choosing on the screen"): each side is a card, not a button: dark glass with a
	  wash and an edge of its colour, the Astra icon, the word in its colour, one line, how many play it now (its team), and the action
	  across its foot (PLAY AS COP / THIEF, or COP's padlock + UNLOCK + price); the whole card is the button; hovering / selecting lifts it
	  and lights its edge. VS between them; under CHOOSE YOUR SIDE: SWITCH ANY TIME IN THE SHOP (the shop's ROLE tab).
	Fourth version (user, 2026-11-06: "make the ui choise centered also have some backdrop of something when choosing like either camera in
	  like a location or something or even a high view of the city"): CHOOSE YOUR SIDE, the reasons line and the two cards are one block in
	  the middle of the screen, the cards side by side with VS between them; behind it RoleScene's "City" mode, a high view of the city at
	  night circling slowly (CopsConfig.Scene.Mode; "Cars" brings back the cars at the HQ, and hovering then eases toward its car again).
	Fifth version (user, 2026-11-06: "maybe show the different cars like cop vs roadster in selection and make the cards taller too and
	  properly centered"): the cards are tall (h 0.8 wide), each with its car in 3D at the top (the police car on COP's, your Roadster in
	  your look on THIEF's; noses pointing at VS, swaying a little, the light bar flashing), then the icon and word, the line and ONLINE,
	  all centred, the action at the foot; the block is centred on the whole screen (its own ScreenGui with no insets).
	RolePick.ask(continue, back): from the menu's PLAY (MenuController, behind its black fade). A role picked: fade to black, the scene goes,
	continue() (PLAY as before: the premiere on the first PLAY, else into the world). BACK / B / Esc: the scene goes, back() (the menu).
	In the world with no role (the Direct arm, the Studio hook) it opens by itself, with no BACK. RolePick.prepare() builds the scene's cars
	in the background (the menu calls it), so PLAY opens quickly. Keys: 1 / 2, gamepad left / right + A, B. LocalPlayer attribute
	RolePickOpen while it is up (TutorialController waits for it). RolePick.state() / RolePick.pick(role) for tests.
]]
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))
local Shared = UIKit.Shared
local Net = require(Shared:WaitForChild("Net"))
local CopsConfig = require(Shared:WaitForChild("CopsConfig"))

local F = UIKit.F
local frame, label, corner, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.new
local MP = MenuKit.P

local RolePick = {}

local player = Players.LocalPlayer
local BLUE = CopsConfig.color("cop")
local RED = CopsConfig.color("thief")
local SIDES = {
	{ id = "Cop", word = "COP", icon = "copBadge", color = BLUE, line = "Answer calls. Arrest thieves.", side = -1, key = "1" },
	{ id = "Thief", word = "THIEF", icon = "thiefMask", color = RED, line = "Steal the Roadster. Run.", side = 1, key = "2" },
}
local WHY = { chase = "Not during a chase", cuffed = "Not while cuffed", cash = "Not enough cash", locked = "Unlock COP first", bad = "Try again" }

local shade: ScreenGui? = nil
local gui: ScreenGui? = nil
local centreGui: ScreenGui? = nil -- (the centred block: no insets)
local carViews: { any } = {} -- (the cars on the cards: each one's ViewportFrame, camera, car)
local carConn: RBXScriptConnection? = nil
local buttons: { [string]: any } = {}
local onPick: (() -> ())? = nil
local onBack: (() -> ())? = nil
local busy = false
local closable = true
local status: TextLabel? = nil
local statusRow: Frame? = nil
local cashLabel: TextLabel? = nil
local cards: { [string]: any } = {} -- per side: { card, play, price?, online } (refresh)
local scene: any = nil
local hiddenGuis: { [ScreenGui]: boolean } = {}
local worldMode: string? = nil -- the ClientMode the world had when the pick opened there
local token = 0

-- How many players are on a side now (their Roblox team: CopsService puts cops on Police, thieves on Thieves).
local function onlineCount(id: string): number
	local t = CopsConfig.Teams[id]
	local team = t and Teams:FindFirstChild(t.name)
	return if team and team:IsA("Team") then #team:GetPlayers() else 0
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local function require2(folder: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(folder)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" then mod else nil
end

local function uiController(): any
	return require2("UI", "UIController")
end

local function profile(): any
	local UIC = uiController()
	local p = UIC and UIC.profile
	return if type(p) == "table" then p else nil
end

local function cash(): number
	local p = profile()
	return math.floor(tonumber(p and p.cash) or 0)
end

local function owns(): boolean
	return CopsConfig.ownsCop(profile())
end

local function fade(alpha: number, t: number)
	local UIC = uiController()
	if UIC and UIC.fade then
		pcall(UIC.fade, alpha, t)
	end
end

-- The title screen's own GUI (and the HUD) off while the pick is up; put back exactly on close.
local function hideGame(on: boolean)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if on then
		for _, name in { "RoadsterUI", "RoadsterBack" } do
			local g = pg and pg:FindFirstChild(name)
			if g and g:IsA("ScreenGui") and hiddenGuis[g] == nil then
				hiddenGuis[g] = g.Enabled
				g.Enabled = false
			end
		end
	else
		for g, was in hiddenGuis do
			if g.Parent then
				g.Enabled = was
			end
		end
		hiddenGuis = {}
	end
end

-- The scene's look for the Roadster (your equipped items) and the effects both cars wear (CosmeticFxController draws only the police
-- car's glow / trail on it).
local function sceneOpts(): any
	local okV, Visuals = pcall(require, Shared:WaitForChild("Visuals", 5) :: any)
	local okC, Config = pcall(require, Shared:WaitForChild("Config", 5) :: any)
	local p = profile()
	local look = if okC and Config.lookAttributes then Config.lookAttributes(p and p.equipped or nil) else {}
	local fx = require2("Controllers", "CosmeticFxController")
	local dn = require2("Controllers", "DayNightController")
	return {
		visuals = if okV then Visuals else nil,
		config = if okC then Config else nil,
		camera = workspace.CurrentCamera,
		look = look,
		fx = if fx and fx.applyTo then fx.applyTo else nil,
		setLook = if dn and dn.setOverride then dn.setOverride else nil,
	}
end

local function getScene(): any
	if scene then
		return scene
	end
	local okR, RoleScene = pcall(require, Shared:WaitForChild("RoleScene", 5) :: any)
	if not okR or type(RoleScene) ~= "table" then
		return nil
	end
	local okN, s = pcall(RoleScene.new, sceneOpts())
	scene = if okN then s else nil
	return scene
end

-- The scene's cars, built in the background (the menu calls this; nothing shows until start).
function RolePick.prepare()
	task.spawn(function()
		local s = getScene()
		if s and not s.built and not s.running then
			pcall(s._build, s)
		end
	end)
end

local function sceneFocus(side: string?)
	if scene and scene.running then
		pcall(scene.focus, scene, side)
	end
end

local function close()
	token += 1
	ContextActionService:UnbindAction("RoadsterRolePick")
	if scene then
		pcall(scene.stop, scene)
	end
	if shade then
		shade:Destroy()
		shade = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	if centreGui then
		centreGui:Destroy()
		centreGui = nil
	end
	if carConn then
		carConn:Disconnect()
		carConn = nil
	end
	for _, v in carViews do
		v.car:Destroy()
	end
	carViews = {}
	buttons, cards, status, statusRow, cashLabel = {}, {}, nil, nil, nil
	busy = false
	hideGame(false)
	if worldMode then
		-- (opened in the world: the world's mode and Roblox's camera on the character again)
		player:SetAttribute("ClientMode", worldMode)
		worldMode = nil
		local cam = workspace.CurrentCamera
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			if hum then
				cam.CameraSubject = hum
			end
		end
	end
	if GuiService.SelectedObject and not GuiService.SelectedObject:IsDescendantOf(game) then
		GuiService.SelectedObject = nil
	end
	player:SetAttribute("RolePickOpen", nil)
end

local function shake(b: GuiObject)
	local x = b.Position
	for i, dx in { 10, -8, 6, -4, 0 } do
		task.delay((i - 1) * 0.05, function()
			if b.Parent then
				b.Position = x + UDim2.fromOffset(dx, 0)
			end
		end)
	end
end

-- The line above the buttons: a reason, or "NEED <cash> MORE".
local function say(text: string?, need: number?, color: Color3?)
	if not (status and statusRow) then
		return
	end
	for _, c in statusRow:GetChildren() do
		if c:IsA("GuiObject") and c ~= status then
			c:Destroy()
		end
	end
	status.Text = text or ""
	status.TextColor3 = color or MP.red
	status.Visible = text ~= nil and text ~= ""
	if need and need > 0 then
		local size = status.TextSize
		status.Text = "NEED"
		status.Visible = true
		local row = ShopIcons.money(statusRow, need, size, color or MP.red, nil, F.display, { LayoutOrder = 2 })
		row.Name = "Need"
		local more = label(statusRow, "MORE", size, F.display, color or MP.red, { AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		more:SetAttribute("Fixed", true)
	end
end

-- The cash shown at the top left, COP's price or PLAY AS COP, the price's colour, and who plays each side (refreshed while open).
local function refresh()
	if cashLabel then
		cashLabel.Text = UIKit.commas(cash())
	end
	local owned = owns()
	local short = cash() < CopsConfig.Unlock.Price
	for id, c in cards do
		if c.price then
			c.price.Visible = not owned
			c.play.Visible = owned
			if c.priceValue then
				c.priceValue.TextColor3 = if short then MP.red else MP.white -- (the price red while short of it; UNLOCK stays white)
			end
		end
		if c.online then
			c.online.Text = string.format("%d ONLINE", onlineCount(id))
		end
	end
end

-- Wait for the server's answer to a pick (Cops { type = "role" }, CopsController.RoleReply), at most 4 s.
local function waitReply(role: string): any
	local CopsCtl = require2("Controllers", "CopsController")
	local reply: any = nil
	local conn: RBXScriptConnection? = nil
	if CopsCtl and CopsCtl.RoleReply then
		conn = CopsCtl.RoleReply.Event:Connect(function(msg)
			reply = msg
		end)
	end
	return function(send: () -> ()): any
		send()
		local t0 = os.clock()
		while reply == nil and os.clock() - t0 < 4 do
			if player:GetAttribute("Role") == role and os.clock() - t0 > 0.3 then
				reply = { ok = true, role = role }
			end
			task.wait(0.05)
		end
		if conn then
			conn:Disconnect()
		end
		return reply
	end
end

local function done()
	-- a role: fade to black, the scene goes, then PLAY as before (MenuController) or back into the world
	local cont = onPick
	onPick, onBack = nil, nil
	local my = token
	fade(1, 0.25)
	task.wait(0.27)
	if my ~= token then
		return
	end
	local inWorld = worldMode ~= nil
	close()
	if cont then
		cont()
	end
	if inWorld or not cont then
		fade(0, 0.4)
	end
end

local function press(role: string)
	if busy or not gui then
		return
	end
	local b = buttons[role]
	say(nil)
	if role == "Cop" and not owns() then
		local price = CopsConfig.Unlock.Price
		local have = cash()
		if have < price then
			-- short: how much more, and the cash pack for it
			say(nil, price - have)
			if b then
				shake(b)
			end
			UIKit.sound("error")
			local PH = require2("UI", "PanelHost")
			if PH and PH.packFor and PH.packFor(price - have) and PH.offerCash then
				pcall(PH.offerCash, { need = price - have })
			end
			return
		end
	end
	busy = true
	local buy = role == "Cop" and not owns()
	local reply = waitReply(role)(function()
		if buy then
			pcall(Net.send, "CopUpgrade", "Role") -- the cash, then the role (CopsService)
		else
			pcall(Net.send, "PickRole", role)
		end
	end)
	if not gui then
		return
	end
	if reply and reply.ok and reply.role == role then
		done()
	else
		busy = false
		if b then
			shake(b)
		end
		say(WHY[reply and reply.why or "bad"] or WHY.bad)
		refresh()
	end
end

local LIFT = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SPRING = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- The cars on the cards (fifth version, user, 2026-11-06: "maybe show the different cars like cop vs roadster in selection and make the
-- cards taller too and properly centered"): the police car cops drive on COP's card, your Roadster in your look on THIEF's, each in its
-- own ViewportFrame at the top of the card, the two noses pointing at VS and swaying a little, the police car's light bar flashing. The
-- cars are built once a screen and never move (the camera does: moving a ViewportFrame's camera is nearly free). (carViews / carConn are
-- declared at the top, with the rest of the screen's state.)
local CAR_VIEW = {
	fov = 30, -- vertical, degrees
	elevation = 12, -- the camera this many degrees above the car's middle
	angle = 42, -- from straight in front toward VS, degrees (so the nose points at VS)
	sway = 12, period = 9, -- degrees either way, seconds a sway (the two cards mirror each other)
	fill = 0.9, -- the car's width on screen at its widest in the sway, of the view's width (and 0.8 of its height)
}

-- Poses held by welds written into the part CFrames, everything anchored (welds don't move parts in a ViewportFrame; UI/ItemVisual's way).
local function bake(m: Model)
	local placed: { [BasePart]: CFrame } = {}
	local function place(p: BasePart): CFrame
		local cf = placed[p]
		if cf then
			return cf
		end
		local wd = p:FindFirstChildOfClass("Weld")
		if wd and wd.Part1 == p and wd.Part0 and wd.Part0 ~= p then
			cf = place(wd.Part0) * wd.C0 * wd.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			place(d)
		end
	end
	for p, cf in placed do
		p.CFrame = cf
		p.Anchored = true
	end
end

-- The car a side shows: the police car (Shared/CopCarBody) or your Roadster in what you have equipped (wing up if you have one).
local function carModel(id: string): Model?
	local ok, model = pcall(function(): any
		if id == "Cop" then
			local CopCarBody = require(Shared:WaitForChild("CopCarBody", 5) :: any)
			return CopCarBody.create(nil)
		end
		local opts = sceneOpts()
		local V = opts.visuals
		if not (V and V.createRoadster) then
			return nil
		end
		local car = V.createRoadster(nil, opts.look, opts.config)
		local wing = opts.look and opts.look.Wing
		if car and wing ~= nil and wing ~= "None" and V.setWing then
			pcall(V.setWing, car, true, true)
		end
		return car
	end)
	if not ok then
		warn("[RolePick] car:", model)
		return nil
	end
	if typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			else
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
	end
	bake(model)
	return model
end

-- A card's view at time t: the camera on its circle round the car, aimed at its middle.
local function stepView(v: any, t: number)
	local c = CAR_VIEW
	local beta = math.rad(v.dir * (c.angle + c.sway * math.sin(t * 2 * math.pi / c.period)))
	local el = math.rad(c.elevation)
	local flatDir = v.nose * math.cos(beta) + v.right * math.sin(beta)
	local eye = v.centre + (flatDir * math.cos(el) + Vector3.yAxis * math.sin(el)) * v.dist
	v.cam.CFrame = CFrame.lookAt(eye, v.centre)
end

local function stepViews(dt: number)
	local t = os.clock()
	for _, v in carViews do
		if v.vp.Parent then
			stepView(v, t)
			if v.flash and not v.flashFailed then
				local ok = pcall(v.flash, v.car, dt, { speed = 0, steer = 0, chasing = true, near = false, time = t, height = 0 })
				if not ok then
					v.flashFailed = true
				end
			end
		end
	end
end

-- A side's car in a ViewportFrame on its card (rect in card pixels), on a dark disc rimmed in the side's colour. nil if it can't be built.
local function carView(card: GuiObject, s: any, rect: { x: number, y: number, w: number, h: number }): any
	local car = carModel(s.id)
	if not car then
		return nil
	end
	local vp = new("ViewportFrame", {
		Name = "Car", BackgroundTransparency = 1, Position = UDim2.fromOffset(rect.x, rect.y), Size = UDim2.fromOffset(rect.w, rect.h), ZIndex = 2,
		Ambient = Color3.fromRGB(150, 156, 170), LightColor = Color3.fromRGB(255, 250, 244), LightDirection = Vector3.new(-0.5, -1, -0.6),
	}, card)
	local wm = new("WorldModel", {}, vp)
	car.Parent = wm
	local box, size = car:GetBoundingBox()
	local piv = car:GetPivot()
	local nose = Vector3.new(piv.LookVector.X, 0, piv.LookVector.Z)
	nose = if nose.Magnitude > 1e-3 then nose.Unit else Vector3.new(0, 0, -1)
	local right = nose:Cross(Vector3.yAxis)
	-- a dark disc under it, rimmed in the side's colour
	local floorY = box.Y - size.Y / 2
	local across = math.max(size.X, size.Z) * 1.15
	for i, spec in { { d = across * 1.04, y = 0.3, color = s.color, refl = 0 }, { d = across, y = 0.2, color = Color3.fromRGB(7, 8, 11), refl = 0 } } do
		local disc = Instance.new("Part")
		disc.Name = "Disc" .. i
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, spec.d, spec.d)
		disc.CFrame = CFrame.new(box.X, floorY - spec.y, box.Z) * CFrame.Angles(0, 0, math.rad(90))
		disc.Color = spec.color
		disc.Material = Enum.Material.SmoothPlastic
		disc.Reflectance = spec.refl
		disc.Anchored = true
		disc.CanCollide, disc.CanTouch, disc.CanQuery, disc.CastShadow = false, false, false, false
		disc.TopSurface, disc.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		disc.Parent = wm
	end
	local cam = new("Camera", { FieldOfView = CAR_VIEW.fov }, vp)
	vp.CurrentCamera = cam
	-- how far: the car's width on screen at its widest over the sway fits `fill` of the view (and its height + top 0.8 of it)
	local c = CAR_VIEW
	local L, W, H = size.Z, size.X, size.Y
	local tv = math.tan(math.rad(c.fov) / 2)
	local th = tv * rect.w / math.max(rect.h, 1)
	local el = math.rad(c.elevation)
	local dist = 0
	for _, a in { c.angle - c.sway, c.angle, c.angle + c.sway } do
		local b = math.rad(a)
		local wide = L * math.abs(math.sin(b)) + W * math.abs(math.cos(b))
		local deep = L * math.abs(math.cos(b)) + W * math.abs(math.sin(b))
		local tall = H * math.cos(el) + deep * math.sin(el)
		dist = math.max(dist, (wide / 2) / (th * c.fill) + deep / 6, (tall / 2) / (tv * 0.8) + deep / 6)
	end
	local flash: any = nil
	if s.id == "Cop" then
		local okP, PoliceCar = pcall(require, Shared:WaitForChild("PoliceCar", 5) :: any)
		if okP and type(PoliceCar) == "table" and PoliceCar.animate then
			flash = PoliceCar.animate
		end
	end
	local v = { vp = vp, cam = cam, car = car, centre = box.Position, nose = nose, right = right, dist = dist, dir = -s.side, flash = flash }
	table.insert(carViews, v)
	stepView(v, os.clock())
	return v
end

-- A side's card (fifth version: taller, the car on top; the third had the icon and words side by side): dark glass with a wash and an edge
-- of the side's colour, its car turning a little at the top, then its icon and word, one line and how many play it now, all centred, and the
-- action across its foot: PLAY AS COP / THIEF, or COP's padlock + UNLOCK + price until bought (refresh swaps them). The whole card is the
-- button (click, tap, gamepad A); hovering / selecting it lifts it and lights its edge.
local function sideCard(holder: Frame, s: any, w: number, h: number): any
	local u = h / 420 -- (every size below is for a 420 px card, 336 wide)
	local function px(v: number): number
		return math.max(1, math.floor(v * u + 0.5))
	end
	local card = new("TextButton", {
		Name = "Side_" .. s.id, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Selectable = true,
		BackgroundColor3 = Color3.fromRGB(8, 10, 15), BackgroundTransparency = 0.16,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(w, h),
	}, holder)
	card.SelectionImageObject = UIKit.blank
	corner(card, px(22))
	local scale = new("UIScale", { Name = "Scale" }, card)
	local edge = new("UIStroke", {
		Name = "Edge", Color = s.color, Thickness = math.max(1, px(1.5)), Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, card)
	-- the side's colour washing down from the top (behind the car), and a bright line along the top edge
	local wash = frame(card, { Name = "Wash", BackgroundTransparency = 0, BackgroundColor3 = s.color, Size = UDim2.fromScale(1, 1) })
	corner(wash, px(22))
	local washGrad = new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ kp(0, 0.72), kp(0.55, 0.94), kp(1, 1) }) }, wash)
	local topLine = frame(card, {
		Name = "TopLine", BackgroundTransparency = 0, BackgroundColor3 = s.color, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, px(1)), Size = UDim2.new(1, -px(40), 0, math.max(2, px(3))),
	})
	corner(topLine, "full")
	new("UIGradient", { Transparency = NumberSequence.new({ kp(0, 1), kp(0.25, 0), kp(0.75, 0), kp(1, 1) }) }, topLine)

	-- the car (the side's big icon if it can't be built)
	local pad = px(12)
	local carH = px(206)
	if not carView(card, s, { x = pad, y = pad, w = w - 2 * pad, h = carH }) then
		local big = ShopIcons.draw(s.icon, card, px(150), s.color)
		big.AnchorPoint = Vector2.new(0.5, 0.5)
		big.Position = UDim2.new(0.5, 0, 0, pad + math.floor(carH / 2))
		big.ZIndex = 2
		for _, d in big:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 2
			end
		end
	end

	-- its icon and word, centred
	local wordRow = frame(card, { Name = "WordRow", Position = UDim2.fromOffset(0, px(222)), Size = UDim2.new(1, 0, 0, px(56)), ZIndex = 2 })
	UIKit.list(wordRow, "x", px(10), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ic = ShopIcons.draw(s.icon, wordRow, px(44), s.color)
	ic.LayoutOrder = 1
	ic.ZIndex = 2
	for _, d in ic:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 2
		end
	end
	local word = label(wordRow, s.word, px(50), F.display, s.color, {
		Name = "Word", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2,
		TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.7,
	})
	word.FontFace = MenuKit.Font
	word:SetAttribute("Fixed", true)
	-- one line and who plays it now, centred
	local lineSize = math.max(10, px(20))
	local line = label(card, s.line, lineSize, F.body, MP.white, {
		Name = "Line", Position = UDim2.fromOffset(px(18), px(280)), Size = UDim2.new(1, -px(36), 0, px(26)), ZIndex = 2,
		TextXAlignment = UIKit.CENTER, TextScaled = true, -- (shrinks to fit a narrow card rather than cut off)
	})
	new("UITextSizeConstraint", { MaxTextSize = lineSize, MinTextSize = 8 }, line)
	line:SetAttribute("Fixed", true)
	local who = frame(card, { Name = "Online", Position = UDim2.fromOffset(0, px(310)), Size = UDim2.new(1, 0, 0, px(20)), ZIndex = 2 })
	UIKit.list(who, "x", px(7), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local dot = frame(who, { Name = "Dot", BackgroundTransparency = 0, BackgroundColor3 = s.color, Size = UDim2.fromOffset(px(9), px(9)), LayoutOrder = 1, ZIndex = 2 })
	corner(dot, "full")
	local online = label(who, "", math.max(10, px(15)), F.display, MP.silver, {
		Name = "Count", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2,
	})
	online:SetAttribute("Fixed", true)

	-- the action across the card's foot
	local actH = px(62)
	local act = frame(card, {
		Name = "Action", BackgroundTransparency = 0.74, BackgroundColor3 = s.color, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -px(16)), Size = UDim2.new(1, -2 * px(16), 0, actH), ZIndex = 2,
	})
	corner(act, px(14))
	local actEdge = new("UIStroke", { Color = s.color, Thickness = 1, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, act)
	local playRow = frame(act, { Name = "Play", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	UIKit.list(playRow, "x", px(12), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local pl = label(playRow, "PLAY AS " .. s.word, px(25), F.display, MP.white, {
		Name = "Label", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 3,
	})
	pl.FontFace = MenuKit.Font
	pl:SetAttribute("Fixed", true)
	local chev = UIKit.chevron(playRow, "right", px(22), math.max(2, px(3)), MP.white)
	chev.LayoutOrder = 2
	for _, d in chev:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 3
		end
	end
	local priceRow: Frame? = nil
	local priceValue: TextLabel? = nil
	if s.id == "Cop" then
		-- the price until bought: padlock, UNLOCK, cash (refresh() shows it or PLAY AS COP)
		local pr = frame(act, { Name = "Price", Size = UDim2.fromScale(1, 1), ZIndex = 3, Visible = false })
		UIKit.list(pr, "x", px(10), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local ts = px(23)
		local lock = ShopIcons.draw("lock", pr, px(27), MP.white)
		lock.LayoutOrder = 1
		local wl = label(pr, "UNLOCK", ts, F.display, MP.white, { AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 3 })
		wl.FontFace = MenuKit.Font
		wl:SetAttribute("Fixed", true)
		local mr, mv = ShopIcons.money(pr, CopsConfig.Unlock.Price, ts, MP.white, nil, F.display, { LayoutOrder = 3, ZIndex = 3 })
		priceValue = mv
		for _, d in mr:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 3
			end
		end
		priceRow = pr
	end
	cards[s.id] = { card = card, play = playRow, price = priceRow, priceValue = priceValue, online = online }

	local hover, focused = false, false
	local function lit()
		local on = hover or focused
		TweenService:Create(scale, if on then SPRING else LIFT, { Scale = if on then 1.035 else 1 }):Play()
		TweenService:Create(edge, LIFT, { Transparency = if on then 0.05 else 0.6, Thickness = math.max(1, px(if on then 2.5 else 1.5)) }):Play()
		TweenService:Create(act, LIFT, { BackgroundTransparency = if on then 0.42 else 0.74 }):Play()
		TweenService:Create(actEdge, LIFT, { Transparency = if on then 0.1 else 0.5 }):Play()
		washGrad.Transparency = NumberSequence.new({ kp(0, if on then 0.56 else 0.72), kp(0.55, if on then 0.9 else 0.94), kp(1, 1) })
		sceneFocus(if on then s.id else nil)
	end
	card.MouseEnter:Connect(function()
		hover = true
		lit()
		UIKit.sound("hover")
	end)
	card.MouseLeave:Connect(function()
		hover = false
		lit()
	end)
	card.SelectionGained:Connect(function()
		focused = true
		lit()
		UIKit.sound("hover", true)
	end)
	card.SelectionLost:Connect(function()
		focused = false
		lit()
	end)
	card.MouseButton1Down:Connect(function()
		TweenService:Create(scale, LIFT, { Scale = 0.97 }):Play()
	end)
	card.MouseButton1Up:Connect(function()
		lit()
	end)
	card.Activated:Connect(function()
		UIKit.sound("click", card)
		task.spawn(press, s.id)
	end)
	return card
end

-- VS between the two cards: a dark disc in a blue | red ring.
local function versus(parent: Instance, size: number, pos: UDim2): Frame
	local v = frame(parent, {
		Name = "Versus", BackgroundTransparency = 0.08, BackgroundColor3 = Color3.fromRGB(8, 10, 15), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos, Size = UDim2.fromOffset(size, size), ZIndex = 2,
	})
	corner(v, "full")
	local ring = new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = math.max(2, math.floor(size * 0.06)), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, v)
	new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, BLUE), ColorSequenceKeypoint.new(0.499, BLUE), ColorSequenceKeypoint.new(0.501, RED), ColorSequenceKeypoint.new(1, RED) }) }, ring)
	local t = label(v, "VS", math.floor(size * 0.38), F.display, MP.white, { TextXAlignment = UIKit.CENTER, ZIndex = 3 })
	t.FontFace = MenuKit.Font
	t:SetAttribute("Fixed", true)
	return v
end

local function buildGui()
	local pg = player:WaitForChild("PlayerGui")
	local cam = workspace.CurrentCamera
	local vs = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local phone = math.min(vs.X, vs.Y) < 520
	local k = math.clamp(math.min(vs.X / 1280, vs.Y / 720), 0.6, 1.5)
	-- the dark shading at the top and bottom (full screen, under the notch too)
	local sh = new("ScreenGui", {
		Name = "RolePickShade", DisplayOrder = 71, ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, pg)
	shade = sh
	local top = frame(sh, { Name = "Top", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(6, 8, 12), Size = UDim2.fromScale(1, 0.3) })
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ kp(0, 0.25), kp(1, 1) }) }, top)
	-- (the cards sit in the middle now, over the city: a lighter shading at the bottom than when they stood along it)
	local bottom = frame(sh, {
		Name = "Bottom", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(6, 8, 12), AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.35),
	})
	new("UIGradient", { Rotation = -90, Transparency = NumberSequence.new({ kp(0, 0.3), kp(1, 1) }) }, bottom)
	-- input sink over the whole screen (no clicks through to the world)
	frame(sh, { Name = "Sink", Size = UDim2.fromScale(1, 1), Active = true })

	local g = new("ScreenGui", {
		Name = "RolePick", DisplayOrder = 72, ResetOnSpawn = false, IgnoreGuiInset = false, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, pg)
	gui = g
	local items = {}

	-- One block in the middle of the WHOLE screen (user: "make the ui choise centered", then "make the cards taller too and properly
	-- centered"): CHOOSE YOUR SIDE, the line for reasons, then the two tall cards side by side with VS between them. Its own ScreenGui with
	-- no insets, so its middle is the screen's (the RolePick one starts under Roblox's top bar); offsets from that middle.
	local cg = new("ScreenGui", {
		Name = "RolePickCentre", DisplayOrder = 72, ResetOnSpawn = false, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, pg)
	centreGui = cg
	local headSize = if phone then 22 else math.floor(40 * k)
	local subSize = if phone then 10 else math.max(11, math.floor(14 * k))
	local headH = headSize + 14 + subSize + 8
	local h = if phone then math.floor(math.clamp(vs.Y * 0.6, 180, 260)) else math.floor(math.clamp(vs.Y * 0.5, 300, 540))
	local w = if phone then math.floor(math.min(h * 0.9, vs.X * 0.36)) else math.floor(h * 0.8)
	local vsSize = if phone then 34 else math.floor(62 * k)
	local gapX = vsSize + 2 * (if phone then 10 else math.floor(18 * k))
	local sz = if phone then 13 else math.floor(18 * k)
	local gap = if phone then 4 else math.floor(10 * k)
	local blockH = headH + gap + (sz + 6) + gap + h
	local blockTop = -math.floor(blockH / 2)
	local statusBottom = blockTop + headH + gap + sz + 6
	local cardsMid = statusBottom + gap + math.floor(h / 2)

	-- CHOOSE YOUR SIDE, a blue | red line under it, and where to switch later
	local head = frame(cg, {
		Name = "Head", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, blockTop),
		Size = UDim2.fromOffset(math.floor(vs.X * 0.6), headH),
	})
	local title = label(head, "CHOOSE YOUR SIDE", headSize, F.display, MP.white, {
		Size = UDim2.new(1, 0, 0, headSize + 4), TextXAlignment = UIKit.CENTER, TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.55,
	})
	title.FontFace = MenuKit.Font
	title:SetAttribute("Fixed", true)
	local lw = if phone then 170 else math.floor(300 * k)
	local lh = if phone then 3 else math.max(3, math.floor(4 * k))
	for i, c in { BLUE, RED } do
		local half = frame(head, {
			Name = "Line" .. i, BackgroundTransparency = 0, BackgroundColor3 = c, AnchorPoint = Vector2.new(if i == 1 then 1 else 0, 0),
			Position = UDim2.new(0.5, if i == 1 then -2 else 2, 0, headSize + 8), Size = UDim2.fromOffset(math.floor(lw / 2), lh),
		})
		corner(half, "full")
		new("UIGradient", { Transparency = NumberSequence.new(if i == 1 then { kp(0, 1), kp(1, 0) } else { kp(0, 0), kp(1, 1) }) }, half)
	end
	local sub = label(head, "SWITCH ANY TIME IN THE SHOP", subSize, F.display, MP.silver, {
		Name = "Sub", Position = UDim2.fromOffset(0, headSize + 8 + lh + 6), Size = UDim2.new(1, 0, 0, subSize + 4), TextXAlignment = UIKit.CENTER,
		TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.15, -- (a dark edge: it sits over the lit city now)
	})
	sub:SetAttribute("Fixed", true)
	table.insert(items, head)

	-- BACK and your cash, top left
	local tl = frame(g, { Name = "TopLeft", Position = UDim2.fromOffset(if phone then 8 else math.floor(18 * k), if phone then 6 else math.floor(14 * k)), Size = UDim2.fromOffset(400, if phone then 34 else math.floor(44 * k)), AutomaticSize = UIKit.X })
	UIKit.list(tl, "x", if phone then 10 else math.floor(16 * k), Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	if closable then
		local bh = if phone then 34 else math.floor(44 * k)
		local back = MenuKit.button(tl, {
			name = "Back", kind = "secondary", text = "BACK", textSize = if phone then 13 else math.floor(16 * k), size = UDim2.fromOffset(if phone then 92 else math.floor(128 * k), bh),
			inset = math.floor(bh * 0.3), textColor = MP.silver, iconSize = math.floor(bh * 0.42),
			drawIcon = function(parent: Instance, size: number, color: Color3): any
				local hh = frame(parent, { Name = "Arrow", Size = UDim2.fromOffset(size, size), ZIndex = 2 })
				local ch = UIKit.chevron(hh, "left", size, if phone then 2 else 3, color, UDim2.fromScale(0.5, 0.5))
				ch.ZIndex = 2
				for _, d in ch:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 2
					end
				end
				return hh
			end,
			onActivate = function()
				RolePick.back()
			end,
		})
		back.LayoutOrder = 1
	end
	local cashSize = if phone then 15 else math.floor(21 * k)
	local row, value = ShopIcons.money(tl, cash(), cashSize, MP.blue, nil, F.display, { LayoutOrder = 2 })
	row.Name = "Cash"
	value.TextStrokeColor3, value.TextStrokeTransparency = Color3.new(0, 0, 0), 0.6
	cashLabel = value
	table.insert(items, tl)

	-- the two cards side by side in the middle, VS between them
	for _, s in SIDES do
		local holder = frame(cg, {
			Name = "Side_" .. s.id .. "_Holder", AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, s.side * math.floor((w + gapX) / 2), 0.5, cardsMid), Size = UDim2.fromOffset(w, h),
		})
		buttons[s.id] = sideCard(holder, s, w, h)
		table.insert(items, holder)
	end
	buttons.Cop.NextSelectionRight = buttons.Thief
	buttons.Thief.NextSelectionLeft = buttons.Cop
	table.insert(items, versus(cg, vsSize, UDim2.new(0.5, 0, 0.5, cardsMid)))
	if carConn then
		carConn:Disconnect()
	end
	carConn = RunService.RenderStepped:Connect(stepViews)

	-- the line above the cards (reasons, NEED <cash> MORE)
	local sr = frame(cg, {
		Name = "Status", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, statusBottom),
		Size = UDim2.fromOffset(math.floor(vs.X * 0.6), sz + 6),
	})
	UIKit.list(sr, "x", math.floor(sz * 0.35), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	statusRow = sr
	local st = label(sr, "", sz, F.display, MP.red, {
		Name = "Text", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, Visible = false,
		TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.5,
	})
	st:SetAttribute("Fixed", true)
	status = st
	refresh()

	-- keys: 1 / 2, B / Escape back (from the menu)
	ContextActionService:BindActionAtPriority("RoadsterRolePick", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.One or kc == Enum.KeyCode.KeypadOne then
			task.spawn(press, "Cop")
		elseif kc == Enum.KeyCode.Two or kc == Enum.KeyCode.KeypadTwo then
			task.spawn(press, "Thief")
		elseif (kc == Enum.KeyCode.ButtonB or kc == Enum.KeyCode.Escape) and closable then
			RolePick.back()
		else
			return Enum.ContextActionResult.Pass
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.KeypadOne, Enum.KeyCode.KeypadTwo, Enum.KeyCode.ButtonB, Enum.KeyCode.Escape)
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = buttons.Cop
	end
	return items
end

-- Up: the scene first (behind the black fade the caller started), then the buttons slide in as the fade clears.
local function open()
	if gui then
		close()
	end
	token += 1
	local my = token
	player:SetAttribute("RolePickOpen", true)
	busy = false
	hideGame(true)
	local s = getScene()
	if s then
		-- your Roadster wears what is equipped now (items bought in the garage since prepare())
		local opts = sceneOpts()
		s.look = opts.look
		if s.car and opts.visuals and opts.visuals.applyCustomization then
			pcall(opts.visuals.applyCustomization, s.car, opts.look, opts.config)
		end
		local ok, started = pcall(s.start, s)
		if not ok then
			warn("[RolePick] scene:", started)
		end
	end
	if my ~= token then
		return
	end
	local items = buildGui()
	fade(0, 0.4)
	MenuKit.enter(items, 0.07, 24)
	-- the cash and the price chip follow the profile while it is up
	task.spawn(function()
		while my == token and gui do
			refresh()
			task.wait(0.5)
		end
	end)
end

-- From the menu's PLAY: the pick, then `continue` once a role is picked; `back` for BACK / B / Esc.
function RolePick.ask(continue: () -> (), back: (() -> ())?)
	if gui or player:GetAttribute("RolePickOpen") == true then
		return -- (already up: a double press)
	end
	onPick = continue
	onBack = back
	closable = true
	worldMode = nil
	task.spawn(open)
end

-- BACK / B / Esc: the scene goes, then the caller's way back (the menu).
function RolePick.back()
	if not closable or busy then
		return
	end
	UIKit.sound("back")
	local cb = onBack
	onPick, onBack = nil, nil
	local my = token
	task.spawn(function()
		fade(1, 0.25)
		task.wait(0.27)
		if my ~= token then
			return
		end
		close()
		if cb then
			cb()
		else
			fade(0, 0.4)
		end
	end)
end

function RolePick.isOpen(): boolean
	return gui ~= nil
end

-- Is it up, where are the buttons, the scene (tests)
function RolePick.state(): any
	local out = {
		open = gui ~= nil, closable = closable, role = player:GetAttribute("Role"), owned = owns(), price = CopsConfig.Unlock.Price,
		cash = cash(), status = status and status.Visible and status.Text or nil, chip = cards.Cop ~= nil and cards.Cop.price ~= nil and cards.Cop.price.Visible,
		scene = scene and scene:state() or nil, inWorld = worldMode ~= nil,
	}
	for id, b in buttons do
		out[id] = { pos = b.AbsolutePosition, size = b.AbsoluteSize }
	end
	return out
end
RolePick.pick = function(role: string)
	task.spawn(press, role)
end
-- Studio / tests: the screen's GUI alone (no scene, nothing sent), to look at it in the edit view (a fake LocalPlayer whose PlayerGui is
-- CoreGui) -> its items; RolePick.debugClear() takes it down again
function RolePick.debugGui(): any
	local items = buildGui()
	MenuKit.enter(items, 0.07, 24)
	return items
end
function RolePick.debugClear()
	if shade then
		shade:Destroy()
		shade = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	if centreGui then
		centreGui:Destroy()
		centreGui = nil
	end
	if carConn then
		carConn:Disconnect()
		carConn = nil
	end
	for _, v in carViews do
		v.car:Destroy()
	end
	carViews = {}
	buttons, cards, status, statusRow, cashLabel = {}, {}, nil, nil, nil
end

function RolePick:Start()
	-- in the world with no role (the Direct arm has no PLAY; the Studio hook goes straight in): the pick, no BACK
	task.spawn(function()
		while true do
			task.wait(0.4)
			local m = player:GetAttribute("ClientMode")
			local world = m == "OnFoot" or m == "Driving"
			if world and player:GetAttribute("MenuReady") == true and player:GetAttribute("Role") == nil and not gui and player:GetAttribute("RolePickOpen") ~= true then
				onPick, onBack = nil, nil
				closable = false
				worldMode = m
				player:SetAttribute("RolePickOpen", true)
				fade(1, 0.2)
				task.wait(0.22)
				-- (the world's controllers leave the camera and controls alone while the mode isn't OnFoot / Driving)
				player:SetAttribute("ClientMode", "Menu")
				local okO, err = pcall(open)
				if not okO then
					warn("[RolePick]", err)
				end
			end
		end
	end)
end

return RolePick
