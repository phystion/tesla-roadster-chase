--!strict
-- TutorialController: the first-time tutorial (user, 2026-10-21: "add a tutorial so like make it
-- so you close to high opacity black out everything and just highlight enter ... Give option to
-- skip tutorial"). Runs once per profile, after the intro hands off into the world.
--   GO TO CAR (Highlight on the car + a flowing trail of studs-sized arrow billboards in mid-air
--   from you to it) -> ENTER VEHICLE (the ENTER button spotlit) -> DRIVE 200 m (meter) -> CHANGE
--   VIEW (the CAMERA button; one view change) -> FLY (the FLY gauge, then the gold x$ air
--   multiplier climbing) -> CHANGE VIEW BACK (CAMERA again) -> RADIO (open, power on) -> POLICE
--   (open, NORMAL, then get away... or get caught: waits for the Busted event, then puts the mode
--   back to NO POLICE) -> BACK TO CAR (after the bust, ~4 s on foot and still out of the car: the
--   car guide below; silent when they got back in by themselves) -> CLAIM (QUESTS spotlit, then the
--   tutorial's own starter mission: the chase just played, $1,500) -> UPGRADE (SHOP, opened on its
--   UPGRADES tab, JETS level 1 bought; the shop stays open for the other two) -> "You're ready!".
--   (CLAIM / UPGRADE 2026-10-31, user: "For tutorial too make it so when player gets caught it prompts
--   them to claim a quest, then to shop, and then to upgrades and makes them upgrade jets"; those two
--   steps show over the QUESTS / SHOP panel they need, allowPanel.)
--   CAR GUIDE (goToCar, shared by GO TO CAR and BACK TO CAR): FAR (server attribute CarFar: car
--   gone or more than Config.Roadster.CallCarFar = 120 studs away and callable) = CALL CAR
--   spotlit (C / gamepad A / tap; the called car seats you); CLOSE = Highlight on the car + ONE
--   arrow (trail when on screen, screen-edge arrow when not); at the door = ENTER spotlit.
--   2026-10-23 changes (user): DRIVE MODES became CHANGE VIEW BACK ("dont make changing drive mode
--   a step in tutorial. instead make player go back to changing their view"); RADIO lost its song
--   / station arrows ("all person has to do is click it and turn it on"); QUESTS, SHOP and the
--   ENGINE spotlight left the sequence ("no highlight for opening missions, for shop dont have it
--   in the tutorial as highliight only highlight open crate when player clicks shop button").
--   (Earlier that day a "stop after the drive" version shipped in v126 and was reverted.)
-- SHOP: no tutorial at all (2026-10-23, user: "when player opens shop, dont have any tutorial"; a
--   first-open crate hint existed for a few hours that day and was removed).
-- Look: UI/TutorialOverlay (0.85 dim with a hole + ring, a big short line beside it, SKIP
-- TUTORIAL always on screen, asks first). Steps that need the car re-run GO TO CAR / ENTER when
-- you get out. While driving the dim lets taps through and eases to 0.5 above a crawl.
-- Persistence: profile.tutorial { step, done, f } (Server/Services/TutorialService) through the
-- TutorialStep remote ("t:<step>", "t:done", "t:skip", funnel pings "t:entered" / "t:chase" /
-- "t:busted" / "t:incar": TutorialService logs the onboarding funnel). A rejoin resumes at the saved step (car / enter / drive restart at GO TO
-- CAR; "mode" = an old save, resumes at CHANGE VIEW BACK; quests / shop / tour = old saves, go
-- straight to the finish).
-- Pauses (overlay hidden) whenever ClientMode is not Driving / OnFoot (menu, garage, intro), and
-- until MenuReady (the loading screen still up).
-- Inputs: keyboard + mouse, touch, gamepad: console text never names a face button by letter
-- ("Press" / "Hold" + the platform's own glyph via UIKit.padImage, so Xbox and PlayStation both
-- read right; D-pad words stay); RT gas, left stick steer, A FLY, X in / out; A
-- presses the spotlit thing, panel targets get the gamepad selection (cleared again before any
-- driving step: driving ignores input while a GUI is selected); L3 = SKIP (R3 held resets the car, tapped zooms; Select opens the HUD focus).
-- Studio hook: LocalPlayer.RoadsterTutorialTest:Invoke("start", step?) | ("state") | ("skip")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local Config = require(Shared:WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local TutorialController = {}

local STEPS = { "car", "enter", "drive", "view", "fly", "back", "radio", "police", "incar", "claim", "upgrade" }
-- old step ids saved by earlier builds -> the step that took their place
local ALIAS: { [string]: string } = { mode = "back" }
-- old steps that left the sequence (2026-10-23): a profile saved there just finishes
local REMOVED: { [string]: boolean } = { quests = true, shop = true, tour = true }
-- the camera view before CHANGE VIEW (stepBack switches back to it)
local viewBefore: string? = nil
local INDEX: { [string]: number } = {}
for i, s in STEPS do
	INDEX[s] = i
end
local DRIVE_STUDS = 200
local AIR_TARGET = 1.3
local RING = Color3.fromRGB(95, 227, 255)
-- the user's images (user: "for tapping use 5709815834, and 302248703 for arrows in tutorial";
-- both are decals, so these are their images): a pointing hand and a down-pointing triangle
local ARROW_IMAGE = "rbxassetid://302248702"
TutorialController.TAP_IMAGE = "rbxassetid://5709815756"
local ABORT = "__tutorial_abort__"

-- Sounds (user: "add sfx to each complete tutorial, random"; "for tapping use 5709815834, and
-- 302248703 for arrows in tutorial"). All through the SFX group (RoadsterSfx), moderate levels;
-- step-complete is one of STEP at random, never the same twice in a row; DONE layers two.
-- STEP / DONE are Roblox-made (Roblox_UI_*) or Pro Sound Effects library sounds.
local SFX = {
	tap = {}, -- the user's "tap" id is an image (the hand); UIKit buttons already click
	arrow = {}, -- the user's "arrow" id is an image (the arrow billboards)
	step = {
		{ id = 9116394545, volume = 0.35, len = 1.3 }, -- Magic Glows Soft Clusters Of Chiming Hits 1 (Pro Sound Effects)
		{ id = 9116395089, volume = 0.3, len = 1.3 }, -- Magic Glows ... Chiming Hits 4 (Pro Sound Effects)
		{ id = 15675055424, volume = 0.4 }, -- Roblox_UI_Cute_Pop
		{ id = 15675085146, volume = 0.35, len = 1.2 }, -- Roblox_UI_Indicator
	},
	done = {
		{ id = 15675043410, volume = 0.6 }, -- Roblox_UI_Tonal_Stinger
		{ id = 9116395085, volume = 0.4, len = 2.6 }, -- Magic Glows ... Chiming Hits 5 (Pro Sound Effects)
	},
}
TutorialController.SFX = SFX
local soundPool: { [number]: Sound } = {}
local lastStep = 0

local function sound(def: any): Sound?
	local s = soundPool[def.id]
	if not s or not s.Parent then
		local SoundService = game:GetService("SoundService")
		local n = Instance.new("Sound")
		n.Name = "Tutorial_" .. def.id
		n.SoundId = "rbxassetid://" .. def.id
		n.SoundGroup = SoundService:FindFirstChild("RoadsterSfx", true) :: any
		n.Parent = SoundService
		soundPool[def.id] = n
		s = n
	end
	return s
end

local function playDef(def: any)
	local s = sound(def)
	if not s then
		return
	end
	s.Volume = def.volume or 0.4
	s.TimePosition = 0
	s:Play()
	if def.len then
		local token = (s:GetAttribute("Token") or 0) + 1
		s:SetAttribute("Token", token)
		task.delay(def.len, function()
			if s:GetAttribute("Token") == token and s.IsPlaying then
				local tw = game:GetService("TweenService"):Create(s, TweenInfo.new(0.35), { Volume = 0 })
				tw:Play()
				tw.Completed:Wait()
				if s:GetAttribute("Token") == token then
					s:Stop()
				end
			end
		end)
	end
end

local function sfx(name: string)
	local set = SFX[name]
	if not set then
		return
	end
	if name == "step" then
		local i = math.random(1, #set)
		if i == lastStep and #set > 1 then
			i = i % #set + 1 -- never the same twice in a row
		end
		lastStep = i
		playDef(set[i])
	else
		for _, def in set do
			playDef(def) -- "done" layers its two
		end
	end
end

local UI: any = nil
local profile: any = nil
local running = false
local aborted = false
local overlay: any = nil
local status = { step = "", phase = "" }
local busted = false

local function mod(folder: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(folder)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, r = pcall(require, m :: any)
	return if ok then r else nil
end

local function call(fn: any, ...: any): any
	if type(fn) ~= "function" then
		return nil
	end
	local ok, r = pcall(fn, ...)
	return if ok then r else nil
end

local function hud(): any
	return UI and UI.hud
end

local function el(name: string): GuiObject?
	local h = hud()
	if not h or type(h.getElement) ~= "function" then
		return nil
	end
	local ok, g = pcall(h.getElement, h, name)
	return if ok then g else nil
end

local function by(pc: string, pad: string, touch: string): string
	local i = UI and UI.input
	return if i == "Gamepad" then pad elseif i == "Touch" then touch else pc
end

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

local function carRoot(): BasePart?
	local car = myCar()
	return car and car.PrimaryPart
end

local function driving(): boolean
	return player:GetAttribute("ClientMode") == "Driving"
end

local function speed(): number
	local r = carRoot()
	return if r then r.AssemblyLinearVelocity.Magnitude else 0
end

-- Every step hides while a HUD panel (PanelHost: shop / quests / settings / cash) or the garage
-- overlay is open (menu agent: the "Enter Vehicle" card and its dim were drawn over the in-world
-- shop), except the panel the step itself works in (allowPanel: CLAIM's QUESTS, UPGRADE's SHOP).
local allowPanel: string? = nil
local function panelOpen(): boolean
	local ph = script.Parent.Parent:FindFirstChild("UI")
	ph = ph and ph:FindFirstChild("PanelHost")
	if ph then
		local ok, PH = pcall(require, ph :: any)
		if ok and type(PH) == "table" and type(PH.current) == "function" then
			local okC, cur = pcall(PH.current)
			if okC and cur ~= nil then
				return not (allowPanel ~= nil and cur == allowPanel)
			end
		end
	end
	local g = script.Parent.Parent:FindFirstChild("UI")
	g = g and g:FindFirstChild("Garage")
	if g then
		local ok, G = pcall(require, g :: any)
		if ok and type(G) == "table" and G.current ~= nil then
			return true
		end
	end
	return false
end

local function paused(): boolean
	local m = player:GetAttribute("ClientMode")
	if not (m == "Driving" or m == "OnFoot") or hud() == nil then
		return true
	end
	-- (and while the loading screen still covers the first screen: the Direct arm's world opens behind it,
	-- MenuController.firstScreen, 2026-10-28)
	if player:GetAttribute("MenuReady") ~= true then
		return true
	end
	return panelOpen()
end

local function save(step: string)
	status.step = step
	pcall(Net.send, "TutorialStep", "t:" .. step)
end

---------------------------------------------------------------------------------------------
-- World guide: car Highlight + arrow trail
---------------------------------------------------------------------------------------------
local Guide = {}
Guide.__index = Guide
local ARROWS = 14
local SPACING = 7

local function arrowBoard(parent: Instance, studs: number, onTop: boolean): (BillboardGui, Frame, Attachment)
	local att = Instance.new("Attachment")
	att.Name = "TutorialArrow"
	att.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Name = "TutorialArrow"
	bb.Adornee = att
	bb.Size = UDim2.fromScale(studs, studs) -- studs: shrinks with distance like a real sign
	bb.LightInfluence = 0
	bb.AlwaysOnTop = onTop
	bb.MaxDistance = 500
	bb.ResetOnSpawn = false
	bb.Enabled = false
	local holder = Instance.new("Frame")
	holder.Name = "Arrow"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = bb
	-- the user's arrow image (decal 302248703 "White Pointer Arrow" = image 302248702, a white
	-- triangle pointing DOWN at Rotation 0), tinted cyan; rotated so it points along the trail
	local img = Instance.new("ImageLabel")
	img.Name = "Img"
	img.BackgroundTransparency = 1
	img.Image = ARROW_IMAGE
	img.ImageColor3 = RING
	img.ScaleType = Enum.ScaleType.Fit
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1, 1)
	img.Rotation = -90 -- the holder's Rotation 0 means "pointing right"
	img.Parent = holder
	-- fallback while the image is not loaded: a fat ">" of two rounded bars
	for _, b in { { 0.36, 42 }, { 0.64, -42 } } do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = RING
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.52, b[1])
		bar.Size = UDim2.fromScale(0.6, 0.15)
		bar.Rotation = b[2]
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = bar
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(8, 28, 36)
		s.Thickness = 2
		s.Transparency = 0.2
		s.Parent = bar
		bar.Name = "Bar"
		bar.Parent = holder
	end
	bb.Parent = parent
	return bb, holder, att
end

-- The boards live in a Folder in PlayerGui, which Roblox clears on a respawn (an arrest, a fall):
-- _build runs again whenever that happened (BACK TO CAR follows a bust).
function Guide:_build()
	for _, a in self.arrows or {} do
		a.att:Destroy()
	end
	if self.marker then
		self.marker.att:Destroy()
	end
	if self.folder then
		self.folder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "RoadsterTutorialGuide"
	folder.Parent = player:WaitForChild("PlayerGui")
	self.folder = folder
	self.arrows = {}
	for i = 1, ARROWS do
		local bb, holder, att = arrowBoard(folder, 3, false)
		self.arrows[i] = { bb = bb, holder = holder, att = att }
	end
	local mb, mh, ma = arrowBoard(folder, 4.2, true) -- over the car, seen through buildings
	self.marker = { bb = mb, holder = mh, att = ma }
end

function Guide.new(): any
	local self = setmetatable({}, Guide) :: any
	self:_build()
	self.t = 0
	self.on = false
	self.params = RaycastParams.new()
	self.params.FilterType = Enum.RaycastFilterType.Exclude
	return self
end

function Guide:setHighlight(car: Model?)
	if self.hl and (not car or self.hl.Adornee ~= car) then
		self.hl:Destroy()
		self.hl = nil
	end
	if car and not self.hl then
		local h = Instance.new("Highlight")
		h.Name = "TutorialHighlight"
		h.Adornee = car
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillColor = RING
		h.OutlineColor = RING
		h.FillTransparency = 0.8
		h.OutlineTransparency = 0
		h.Parent = car
		self.hl = h
	end
end

function Guide:hide()
	for _, a in self.arrows do
		a.bb.Enabled = false
	end
	self.marker.bb.Enabled = false
	self.on = false
end

local function screenAngle(a: Vector3, b: Vector3): number?
	local pa, va = camera:WorldToViewportPoint(a)
	local pb, vb = camera:WorldToViewportPoint(b)
	if pa.Z <= 0 or pb.Z <= 0 then
		return nil
	end
	local _ = va or vb
	return math.deg(math.atan2(pb.Y - pa.Y, pb.X - pa.X))
end

function Guide:step(dt: number, showArrows: boolean)
	self.t += dt
	if self.folder.Parent == nil then
		self:_build()
	end
	local car = myCar()
	local root = car and car.PrimaryPart
	local char = player.Character
	local me = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if self.hl then
		self.hl.FillTransparency = 0.72 + 0.14 * math.sin(self.t * 4)
	end
	if not (showArrows and root and me) then
		self:hide()
		return
	end
	if not self.on or os.clock() - (self.arrowSfxAt or 0) > 1.6 then
		self.arrowSfxAt = os.clock()
		sfx("arrow")
	end
	self.on = true
	self.params.FilterDescendantsInstances = { char :: any, car :: any, self.folder }
	local from = me.Position
	local to = root.Position
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = flat.Magnitude
	local dir = if dist > 0.01 then flat / dist else Vector3.zAxis
	local phase = (self.t * 12) % SPACING
	for i, a in self.arrows do
		local s = 5 + phase + (i - 1) * SPACING
		if s > dist - 6 or dist < 12 then
			a.bb.Enabled = false
		else
			local p = from + dir * s
			local y = from.Y + (to.Y - from.Y) * (s / dist)
			local hit = workspace:Raycast(Vector3.new(p.X, y + 25, p.Z), Vector3.new(0, -60, 0), self.params)
			local gy = if hit then hit.Position.Y else y - 2.5
			local pos = Vector3.new(p.X, gy + 3.4 + math.sin(self.t * 3 + i) * 0.25, p.Z)
			a.att.WorldPosition = pos
			local ang = screenAngle(pos, pos + dir * 2)
			if ang and (pos - camera.CFrame.Position).Magnitude < 9 then
				ang = nil -- right by the camera it would fill the screen
			end
			if ang then
				a.holder.Rotation = ang
				local fadeIn = math.clamp((s - 5) / 4, 0, 1)
				local fadeOut = math.clamp((dist - 6 - s) / 6, 0, 1)
				local alpha = math.min(fadeIn, fadeOut)
				local img = a.holder:FindFirstChild("Img") :: ImageLabel?
				local useImg = img ~= nil and img.IsLoaded
				if img then
					img.ImageTransparency = 1 - alpha -- always shown (else it never loads)
				end
				for _, bar in a.holder:GetChildren() do
					if bar:IsA("Frame") then
						bar.Visible = not useImg
						bar.BackgroundTransparency = 1 - alpha
						local st = bar:FindFirstChildOfClass("UIStroke")
						if st then
							st.Transparency = 1 - alpha * 0.8
						end
					end
				end
				a.bb.Enabled = true
			else
				a.bb.Enabled = false
			end
		end
	end
	-- the marker over the car points down at it, only once the trail has ended (close): never
	-- trail and marker together (user: "dont add 2 arrows")
	local trailOn = false
	for _, a in self.arrows do
		if a.bb.Enabled then
			trailOn = true
			break
		end
	end
	local m = self.marker
	local top = to + Vector3.new(0, 6.5 + math.sin(self.t * 4) * 0.5, 0)
	m.att.WorldPosition = top
	local ang = if trailOn then nil else screenAngle(top, top - Vector3.new(0, 2, 0))
	m.bb.Enabled = ang ~= nil
	if ang then
		m.holder.Rotation = ang
		local img = m.holder:FindFirstChild("Img") :: ImageLabel?
		local useImg = img ~= nil and img.IsLoaded
		for _, c in m.holder:GetChildren() do
			if c:IsA("Frame") then
				c.Visible = not useImg
			end
		end
	end
end

function Guide:destroy()
	if self.hl then
		self.hl:Destroy()
		self.hl = nil
	end
	for _, a in self.arrows do
		a.att:Destroy()
	end
	self.marker.att:Destroy()
	self.folder:Destroy()
end

local guide: any = nil

---------------------------------------------------------------------------------------------
-- Flow helpers
---------------------------------------------------------------------------------------------
-- Waits (one Heartbeat at a time) until cond() is truthy, calling view(dt) every frame the
-- tutorial is not paused. Returns cond's value, or false when needCar and the car was left.
local function waitUntil(cond: () -> any, view: ((number) -> ())?, needCar: boolean?): any
	local dt = 0
	local outFor = 0
	while true do
		if aborted then
			error(ABORT)
		end
		if paused() then
			if overlay then
				overlay:setVisible(false)
			end
			if guide then
				guide:hide()
				guide:setHighlight(nil)
			end
		else
			if overlay and not overlay.visible then
				overlay:setVisible(true)
			end
			if needCar then
				outFor = if driving() then 0 else outFor + dt
				if outFor > 0.6 then
					return false
				end
			end
			if view then
				view(dt)
			end
			local r = cond()
			if r then
				return r
			end
		end
		dt = RunService.Heartbeat:Wait()
	end
end

local function pause(seconds: number, view: ((number) -> ())?)
	local untilT = os.clock() + seconds
	waitUntil(function()
		return os.clock() >= untilT
	end, view)
end

local function nextPressed(view: ((number) -> ())?, valid: (() -> boolean)?): boolean
	local pressed = false
	overlay:next(function()
		pressed = true
	end)
	local r = waitUntil(function()
		return pressed or (valid ~= nil and not valid())
	end, view)
	overlay:next(nil)
	return r == true
end

-- Gamepad selection on a spotlit panel button (A presses it natively; the focus ring shows it).
local mySel: GuiObject? = nil
local function select(target: GuiObject?)
	local want = if UI and UI.input == "Gamepad" and target and target.Selectable then target else nil
	if want == mySel and (want == nil or GuiService.SelectedObject == want) then
		return
	end
	pcall(function()
		if want then
			GuiService.SelectedObject = want
		elseif mySel and GuiService.SelectedObject == mySel then
			GuiService.SelectedObject = nil
		end
	end)
	mySel = want
end

-- NOTHING DARK after the first ENTER VEHICLE (2026-11-20, user: "in tutorial dont make screen black except for the initial enter
-- vehicle button"): every later spotlight passes shade = false to overlay:focus (the button is still pointed at, the tap hand
-- still shows, and where the rest of the screen took no taps it still takes none), and GO TO CAR has no dark edges.
local NO_SHADE = false

-- The in-car spotlight: lets taps through. Never holds a gamepad selection (driving ignores input while one exists).
-- zoomIn (2026-11-23, user: "in tutorial changing view have it make screen dark and then have the non darked spot like scale into the
-- view part, same for radio and the on button and then police too"): true = the screen goes dark again for this button and the lit
-- spot closes in on it from the whole screen (overlay:focus's `zoom`): CAMERA (both times the view is changed), RADIO, the radio's
-- power button, POLICE and (the same step: the coordinator's reading) its NORMAL option; and, the user right after: "do the same highlight
-- for quests, and shop too": the QUESTS button and its claim row, the SHOP button and its upgrade button (their own focus calls below).
-- FLY, CALL CAR and everything else stay undarkened.
local function carDim(targets: { any }?, zoomIn: boolean?)
	select(nil)
	overlay:focus(targets, if speed() < 12 then 0.85 else 0.5, true, nil, if zoomIn then true else NO_SHADE, zoomIn == true)
end

-- Screen direction (x right, y down) toward a world point that is off screen, else nil.
local function offscreenDir(world: Vector3): Vector2?
	local v, onScreen = camera:WorldToViewportPoint(world)
	if onScreen and v.Z > 0 then
		return nil
	end
	local rel = camera.CFrame:PointToObjectSpace(world)
	local d = Vector2.new(rel.X, -rel.Y)
	if rel.Z > 0 then
		-- behind the camera: sideways toward it, or straight down when it is right behind
		d = Vector2.new(rel.X, 0)
		if math.abs(rel.X) < 4 then
			d = Vector2.new(0, 1)
		end
	end
	return if d.Magnitude > 1e-3 then d.Unit else Vector2.new(0, 1)
end

local function reset()
	overlay:clearFocus()
	overlay:vignette(0)
	overlay:text(nil, nil)
	overlay:meter(nil)
	overlay:next(nil)
	overlay:activate(nil)
	overlay:edgeArrow(nil)
	select(nil)
	if guide then
		guide:hide()
		guide:setHighlight(nil)
	end
end

---------------------------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------------------------
local function goToCar()
	local wasDriving = driving()
	local ofc = mod("Controllers", "OnFootController")
	local farFor = 0
	while not driving() do
		local a = (ofc and call(ofc.actions)) or {}
		if a.enter then
			-- ENTER VEHICLE
			if INDEX[status.step] and INDEX[status.step] < INDEX.enter then
				save("enter")
			end
			status.phase = "enter"
			reset()
			farFor = 0
			waitUntil(function()
				local now = (ofc and call(ofc.actions)) or {}
				farFor = if now.enter then 0 else farFor + 1 / 60
				return driving() or farFor > 0.5
			end, function(dt)
				local b = el("enter")
				-- dark only the first time (the tutorial hasn't got past its "enter" step): getting back in later isn't
				overlay:focus(if b then { b } else nil, 0.85, nil, nil, (INDEX[status.step] or 0) <= INDEX.enter)
				overlay:text("Enter Vehicle", by("Press E", "Press", "Tap ENTER"), { Enum.KeyCode.ButtonX })
				overlay:activate(function()
					call(ofc and ofc.press, "Enter", true)
				end)
				guide:setHighlight(myCar())
				guide:step(dt, false)
			end)
		else
			-- GO TO CAR: FAR (the server's CarFar: gone, or farther than CallCarFar and callable) =
			-- CALL CAR spotlit; CLOSE = the car highlighted + one arrow
			status.phase = "car"
			reset()
			waitUntil(function()
				local now = (ofc and call(ofc.actions)) or {}
				return driving() or now.enter
			end, function(dt)
				local car = myCar()
				local callBtn = el("callCar")
				if player:GetAttribute("CarFar") == true and callBtn and callBtn.Visible then
					status.phase = "car-far"
					overlay:edgeArrow(nil)
					overlay:vignette(0)
					guide:hide()
					guide:setHighlight(nil)
					select(nil)
					overlay:focus({ callBtn }, 0.6, true, nil, NO_SHADE) -- taps through: walking still works
					-- the button reads "CAR"; on a gamepad CALL CAR is Y (UIKit.PAD.call), A is jump
					overlay:text("Call your car", by("Press C", "Press", "Tap CAR"), { Enum.KeyCode.ButtonY })
					overlay:activate(function()
						call(ofc and ofc.press, "Call", true)
					end)
					return
				end
				status.phase = "car"
				overlay:activate(nil)
				local root = car and car.PrimaryPart
				local char = player.Character
				local me = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				overlay:clearFocus()
				overlay:vignette(0) -- was 0.55 (dark screen edges): see NO_SHADE
				local sub = nil
				if root and me then
					sub = string.format("%d m", math.floor((root.Position - me.Position).Magnitude))
				end
				overlay:text("Go to car", sub, { Enum.KeyCode.Thumbstick1 })
				-- one guide at a time: the car off screen = only the screen-edge arrow; on screen =
				-- the arrow trail + the marker over it
				local off = if root then offscreenDir(root.Position) else nil
				overlay:edgeArrow(off)
				guide:setHighlight(car)
				guide:step(dt, off == nil)
			end)
		end
	end
	reset()
	if not wasDriving then
		pcall(Net.send, "TutorialStep", "t:entered")
		sfx("step")
	end
end

-- Runs body() (returns true when finished) with the car guaranteed; re-guides to the car when left.
local function inCar(body: () -> boolean)
	while true do
		goToCar()
		if body() then
			reset()
			return
		end
		reset()
	end
end

local function stepDrive()
	save("drive")
	local covered = 0
	local last: Vector3? = nil
	inCar(function()
		status.phase = "drive"
		last = nil
		local ok = waitUntil(function()
			return covered >= DRIVE_STUDS
		end, function()
			local r = carRoot()
			if r then
				local p = r.Position
				if last then
					local d = Vector3.new(p.X - last.X, 0, p.Z - last.Z).Magnitude
					if d < 30 then
						covered += d
					end
				end
				last = p
			end
			overlay:clearFocus()
			overlay:vignette(0)
			overlay:text(string.format("Drive %d m", DRIVE_STUDS), string.format("%d / %d m   ·   %s", math.floor(math.min(covered, DRIVE_STUDS)), DRIVE_STUDS,
				by("W to go, A / D to steer", "Gas, then steer", "Hold GAS, steer with the pad")), { Enum.KeyCode.ButtonR2, Enum.KeyCode.Thumbstick1 })
			overlay:meter(covered / DRIVE_STUDS)
		end, true)
		return ok == true
	end)
	sfx("step")
	overlay:splash("Nice!", nil, 1.2)
	pause(1.0)
end

-- CHANGE VIEW (user: "is changing views in car in tutorial?" -> "Add it after driving"): the HUD's
-- CAMERA button spotlit; done on ONE real view change, however it is made (the button, V, RB /
-- R3), read from DriveController.state().camera ("Third" | "First").
local function stepView()
	save("view")
	local DC = mod("Controllers", "DriveController")
	local function view(): string?
		local st = DC and call(DC.state)
		return if type(st) == "table" then st.camera else nil
	end
	inCar(function()
		status.phase = "view"
		local start = view()
		local ok = waitUntil(function()
			local now = view()
			if start == nil then
				start = now
				return false
			end
			if now ~= nil and now ~= start then
				viewBefore = start
				return true
			end
			return false
		end, function()
			local b = el("camera")
			carDim(if b then { b } else nil, true)
			overlay:text("Change view", by("Press V", "Press", "Tap CAMERA"), { Enum.KeyCode.ButtonR1 })
			overlay:activate(function()
				call(DC and DC.action, "Camera")
			end)
		end, true)
		overlay:activate(nil)
		return ok ~= false
	end)
	sfx("step")
	pause(0.8)
end

local function stepFly()
	save("fly")
	local flown = 0
	local best = 1
	inCar(function()
		status.phase = "fly"
		local ok = waitUntil(function()
			return best >= AIR_TARGET or flown >= 3.5
		end, function(dt)
			local car = myCar()
			local flying = car ~= nil and car:GetAttribute("Flying") == true
			local m = tonumber(player:GetAttribute("AirMulti")) or 1
			best = math.max(best, m)
			if flying then
				flown += dt
			end
			if not flying and m <= 1 then
				-- before take-off: spotlight FLY
				local f = el("fly")
				carDim(if f then { f } else nil)
				overlay:text("Fly!", by("Hold Space", "Hold", "Hold FLY"), { Enum.KeyCode.ButtonA })
			else
				-- in the air: the gold multiplier, no dim
				local air = el("air")
				overlay:focus(if air then { air } else nil, 0)
				overlay:text("Air = more cash", string.format("x%.1f$  ·  keep it up!", m))
			end
		end, true)
		return ok ~= false
	end)
	sfx("step")
	overlay:splash("Big air!", "Air time pays more", 1.6)
	pause(1.4)
end

-- CHANGE VIEW BACK (2026-10-23, user: "dont make changing drive mode a step in tutorial. instead
-- make player go back to changing their view"): CAMERA spotlit again; done when the view is back
-- to the one before CHANGE VIEW (viewBefore), or, when that is unknown (resumed here) or already
-- the current view, on one more real view change.
local function stepBack()
	save("back")
	local DC = mod("Controllers", "DriveController")
	local function view(): string?
		local st = DC and call(DC.state)
		return if type(st) == "table" then st.camera else nil
	end
	inCar(function()
		status.phase = "back"
		local start = view()
		local target = viewBefore
		local ok = waitUntil(function()
			local now = view()
			if start == nil then
				start = now
				return false
			end
			if now == nil then
				return false
			end
			if target ~= nil and start ~= target then
				return now == target
			end
			return now ~= start
		end, function()
			local b = el("camera")
			carDim(if b then { b } else nil, true)
			overlay:text("Change view back", by("Press V", "Press", "Tap CAMERA"), { Enum.KeyCode.ButtonR1 })
			overlay:activate(function()
				call(DC and DC.action, "Camera")
			end)
		end, true)
		overlay:activate(nil)
		return ok ~= false
	end)
	sfx("step")
	pause(0.8)
end

local function radioPanel(): any
	local h = hud()
	return h and h.radio
end

local function stepRadio()
	save("radio")
	inCar(function()
		status.phase = "radio-open"
		-- done once the panel is open (click / tap) or the radio is on: R / D-pad up turn it on without
		-- the panel since 2026-10-25, and the power phase below then passes at once
		local r = waitUntil(function()
			local p = el("radioPanel")
			local car = myCar()
			return (p ~= nil and p.Visible) or (car ~= nil and car:GetAttribute("RadioOn") == true)
		end, function()
			local b = el("radio")
			carDim(if b then { b } else nil, true)
			overlay:text("Radio", by("Click RADIO or press R", "Press D-pad up", "Tap RADIO"), { Enum.KeyCode.DPadUp })
			overlay:activate(function()
				local rp = radioPanel()
				if rp then
					call(rp.setOpen, rp, true)
				end
			end)
		end, true)
		if r == false then
			return false
		end
		overlay:activate(nil)
		local car0 = myCar()
		if car0 and car0:GetAttribute("RadioOn") == true then
			return true -- turned on with R / D-pad up: the panel stays closed
		end
		local function keepOpen()
			local rp = radioPanel()
			if rp then
				call(rp.poke, rp)
				local p = el("radioPanel")
				if p and not p.Visible then
					call(rp.setOpen, rp, true)
				end
			end
		end
		-- power
		status.phase = "radio-power"
		r = waitUntil(function()
			local car = myCar()
			return car ~= nil and car:GetAttribute("RadioOn") == true
		end, function()
			keepOpen()
			local b = el("radioPower")
			carDim(if b then { b } else nil, true)
			overlay:text("Turn it on", by("Click the power button", "Press", "Tap the power button"), { Enum.KeyCode.ButtonA })
			overlay:activate(function()
				pcall(Net.send, "RadioPower", true)
			end)
		end, true)
		if r == false then
			return false
		end
		overlay:activate(nil)
		-- 2026-10-23 (user: "for radio all person has to do is click it and turn it on, no steps for
		-- left and right"): open + power on, nothing more
		return true
	end)
	local rp = radioPanel()
	if rp then
		call(rp.setOpen, rp, false) -- the music keeps playing; the popup folds away
	end
	sfx("step")
	pause(0.6)
end

local function policeOn(): boolean
	local m = player:GetAttribute("PoliceMode")
	local d = if type(m) == "string" then ChaseConfig.Difficulty[m] else nil
	return d ~= nil and not d.NoPolice -- any police mode (NORMAL .. INSANE)
end

-- NO POLICE picked (user: "if player choses no poliece stop prompting them again to press normal.
-- dont say tutorial complete if they press no poliece just dont prompt them again"): the tutorial
-- ends here quietly, no card, done for good ("t:declined": TutorialService logs
-- TutorialPoliceDeclined instead of the Done funnel step).
local function declinePolice()
	reset()
	status.phase = "declined"
	pcall(Net.send, "TutorialStep", "t:declined")
	if type(profile) == "table" and type(profile.tutorial) == "table" then
		profile.tutorial.done = true
	end
	aborted = true
	error(ABORT)
end

local function stepPolice()
	save("police")
	busted = false
	local h0 = hud()
	local choice0 = h0 and h0.lastChoiceAt
	local function declined(): boolean
		local h = hud()
		return h ~= nil and h.lastChoiceAt ~= nil and h.lastChoiceAt ~= choice0 and h.lastChoice == "None"
	end
	while not busted do
		if declined() then
			declinePolice()
		end
		if not policeOn() then
			inCar(function()
				if declined() then
					declinePolice()
				end
				status.phase = "police-open"
				local r = waitUntil(function()
					local p = el("picker")
					return policeOn() or (p ~= nil and p.Visible)
				end, function()
					local b = el("police")
					carDim(if b then { b } else nil, true)
					overlay:text("Police chase", by("Click POLICE or press H", "Press D-pad left", "Tap POLICE"), { Enum.KeyCode.DPadLeft })
					overlay:activate(function()
						local h = hud()
						if h then
							call(h.openPicker, h, true)
						end
					end)
				end, true)
				if r == false then
					return false
				end
				status.phase = "police-pick"
				r = waitUntil(function()
					local p = el("picker")
					return policeOn() or (p == nil or not p.Visible)
				end, function()
					local b = el("policeNormal")
					carDim(if b then { b } else nil, true)
					overlay:text("Pick NORMAL", by("Click NORMAL or press 2", "Press", "Tap NORMAL"), { Enum.KeyCode.ButtonA })
					overlay:activate(function()
						local h = hud()
						if h then
							call(h.choose, h, "Normal")
						end
					end)
				end, true)
				if declined() then
					declinePolice()
				end
				if policeOn() then
					pcall(Net.send, "TutorialStep", "t:chase")
				end
				return r ~= false and policeOn()
			end)
		end
		-- the chase: nothing forced, it runs until you are caught
		status.phase = "police-chase"
		reset()
		if policeOn() then
			pcall(Net.send, "TutorialStep", "t:chase") -- funnel PoliceStarted
			sfx("step")
		end
		local shownAt = os.clock()
		waitUntil(function()
			return busted or not policeOn()
		end, function()
			overlay:clearFocus()
			local heat = tonumber(player:GetAttribute("Heat")) or 0
			if os.clock() - shownAt < 6 or heat <= 0 then
				overlay:text("Run away!", nil) -- user: "make it more simple just say run away"
			else
				overlay:text(nil, nil) -- out of the way of the chase HUD
			end
		end)
	end
	reset()
	-- the BUSTED screen plays (~3.4 s)
	pause(3.8, function()
		overlay:text(nil, nil)
	end)
	pcall(Net.send, "TutorialStep", "t:busted") -- funnel Busted (server: a chase on record)
	pcall(Net.send, "PoliceMode", "None") -- no new chase 15 s later
end

-- BACK TO CAR (2026-10-23, user: "if player after getting caught in poliece doesnt get back in car
-- give them tutorial to either spawn it if they are far or highlight the car and add arrows if
-- they are close enough"): once you have control on foot again (not cuffed), BACK_DELAY s to get
-- in by yourself (no card); still out = the car guide (goToCar: CALL CAR when far, highlight +
-- one arrow when close, ENTER at the door). Done once seated. The tutorial's catch pulls the
-- player out and cuffs them like any catch (since 2026-10-28; 10-25 .. 10-28 it left them in the
-- car), and ArrestService seats them back in their car as the CAUGHT screen ends, so this
-- normally finishes then.
local BACK_DELAY = 4
local function stepInCar()
	save("incar")
	status.phase = "incar-wait"
	reset()
	local freeFor = 0
	waitUntil(function()
		return driving() or freeFor >= BACK_DELAY
	end, function(dt)
		local m = player:GetAttribute("ClientMode")
		freeFor = if m == "OnFoot" and player:GetAttribute("Cuffed") == nil then freeFor + dt else 0
	end)
	if not driving() then
		goToCar()
	end
	pcall(Net.send, "TutorialStep", "t:incar") -- funnel BackInCar (server: seated in own car)
end

local function profileField(name: string): any
	local v = type(profile) == "table" and profile[name]
	return if type(v) == "table" then v else {}
end

-- CLAIM (2026-10-31): QUESTS spotlit, then the tutorial's own starter mission (ProgressConfig.tutorialStarter:
-- the chase just played, $1,500 = level 1 of JETS, Speed and Handling) and its claim button, the row lit so its reward
-- reads; done once the server has it claimed (the next Profile push). The panel then closes so SHOP shows.
-- No claimable mission after CLAIM_WAIT s with the panel open (it never counted): the step is passed.
local CLAIM_WAIT = 8
local function stepClaim()
	save("claim") -- (the server counts the chase for the mission if it missed it: ProgressionService:tutorialCredit)
	local idx, def = ProgressConfig.tutorialStarter()
	local function claimed(): boolean
		local st = profileField("starter")
		return def == nil or (type(st.claimed) == "table" and st.claimed[def.id] == true)
	end
	if not idx or claimed() then
		return
	end
	local key = "s" .. idx
	local PH = mod("UI", "PanelHost")
	allowPanel = "Quests"
	reset()
	local noButton = 0
	waitUntil(function()
		return claimed() or noButton >= CLAIM_WAIT
	end, function(dt)
		if PH and call(PH.current) == "Quests" then
			status.phase = "claim"
			local qp = call(PH.panel)
			local b = if qp and type(qp.claimButton) == "function" then call(qp.claimButton, qp, key) else nil
			noButton = if b then 0 else noButton + dt
			select(b)
			overlay:focus(if b then { b.Parent, b } else nil, 0.85, nil, b, true, true) -- the row lit, the hand on its claim button (dark, closing in: carDim's 2026-11-23 note)
			overlay:text("Claim your reward", by("Click to claim", "Press", "Tap to claim"), { Enum.KeyCode.ButtonA })
			overlay:activate(function()
				pcall(Net.send, "ClaimQuest", key)
			end)
		else
			status.phase = "claim-open"
			noButton = 0
			local b = el("quests")
			select(nil)
			overlay:focus(if b then { b } else nil, 0.85, nil, nil, true, true)
			overlay:text("Quests", by("Click QUESTS", "Press", "Tap QUESTS"), { Enum.KeyCode.ButtonA })
			overlay:activate(function()
				if PH and call(PH.current) ~= "Quests" then
					call(PH.open, "Quests")
				end
			end)
		end
	end)
	reset()
	if claimed() then
		sfx("step")
		pcall(Net.send, "TutorialStep", "t:claimed") -- funnel QuestClaimed (server: claimed)
		pause(0.8) -- the reward pops (PanelHost: "+$1,500" on the HUD as the panel goes)
	end
	if PH and call(PH.current) == "Quests" then
		call(PH.close)
	end
	allowPanel = nil
end

-- UPGRADE (2026-10-31): SHOP spotlit, then JETS' buy button; done once the server has JETS at level 1. No step
-- for the UPGRADES tab (user: "no need to add the tap upgrades part in shop. its already there so skip that
-- step"; for an hour it always asked for one tap on it): the shop opens on it, and one that remembered another
-- tab is switched to it as it opens; only a player who leaves it is pointed back at it. The JETS card only when
-- another upgrade is picked. The shop stays open afterwards (the claim left 1,000 for Speed and Handling level 1).
-- Skipped when JETS is already bought, or when the cash for it isn't there (only a profile whose claim was passed).
local function stepUpgrade()
	save("upgrade")
	local price = Config.UpgradePrices.Boost[1] or 0
	local function level(): number
		return tonumber(profileField("levels").Boost) or 0
	end
	local function broke(): boolean
		return (tonumber(type(profile) == "table" and profile.cash) or 0) < price
	end
	if level() >= 1 then
		pcall(Net.send, "TutorialStep", "t:jets")
		return
	end
	local PH = mod("UI", "PanelHost")
	local G = mod("UI", "Garage")
	allowPanel = "Shop"
	reset()
	local opened = false
	local shownFor: any = nil -- the shop screen already put on UPGRADES
	waitUntil(function()
		return level() >= 1 or broke()
	end, function()
		local g = G and G.current
		if PH and call(PH.current) == "Shop" and g then
			if not opened then
				opened = true
				pcall(Net.send, "TutorialStep", "t:shopopen") -- funnel ShopOpened
			end
			if g ~= shownFor then
				-- each time the shop opens: on UPGRADES (it remembers the last tab)
				shownFor = g
				if g.tab ~= "Performance" then
					call(g.selectTab, g, "Performance")
				end
			end
			local b, title, sub, act
			if g.tab ~= "Performance" then
				-- (left it after it opened: point back at it)
				status.phase = "upgrade-tab"
				b = call(G.getElement, "Tab_Performance")
				title, sub = "Upgrades", by("Click UPGRADES", "Press", "Tap UPGRADES")
				act = function()
					call(g.selectTab, g, "Performance")
				end
			elseif g.upSel ~= "Boost" then
				status.phase = "upgrade-card"
				b = call(G.getElement, "Card_Boost")
				title, sub = "JETS", by("Click JETS", "Press", "Tap JETS")
				act = function()
					g.upSel = "Boost"
					call(g.renderBody, g, true)
				end
			else
				status.phase = "upgrade-buy"
				b = call(G.getElement, "Upgrade_Boost")
				title, sub = "Upgrade JETS", by("Click to buy", "Press", "Tap to buy")
				act = function()
					pcall(Net.send, "Buy", "Boost", false)
				end
			end
			select(b)
			overlay:focus(if b then { b } else nil, 0.85, nil, nil, true, true)
			overlay:text(title, sub, { Enum.KeyCode.ButtonA })
			overlay:activate(act)
		else
			status.phase = "upgrade-shop"
			local b = el("shop")
			select(nil)
			overlay:focus(if b then { b } else nil, 0.85, nil, nil, true, true)
			overlay:text("Shop", by("Click SHOP", "Press", "Tap SHOP"), { Enum.KeyCode.ButtonA })
			overlay:activate(function()
				if PH and call(PH.current) ~= "Shop" then
					call(PH.openShop, "Performance")
				end
			end)
		end
	end)
	reset()
	allowPanel = nil
	if level() >= 1 then
		sfx("step")
		pcall(Net.send, "TutorialStep", "t:jets") -- funnel JetsUpgraded (server: JETS level 1+)
	end
end

local function finish()
	reset()
	status.phase = "done"
	pcall(Net.send, "TutorialStep", "t:done")
	if type(profile) == "table" and type(profile.tutorial) == "table" then
		profile.tutorial.done = true
	end
	overlay.skipButton.Visible = false
	sfx("done")
	overlay:splash("You're ready!", "Have fun out there", 2.6)
	task.wait(3.1)
end

local ORDER: { { id: string, fn: () -> () } } = {
	{ id = "drive", fn = stepDrive },
	{ id = "view", fn = stepView },
	{ id = "fly", fn = stepFly },
	{ id = "back", fn = stepBack },
	{ id = "radio", fn = stepRadio },
	{ id = "police", fn = stepPolice },
	{ id = "incar", fn = stepInCar },
	{ id = "claim", fn = stepClaim },
	{ id = "upgrade", fn = stepUpgrade },
}

local function cleanup()
	running = false
	allowPanel = nil
	if guide then
		pcall(guide.destroy, guide)
		guide = nil
	end
	if overlay then
		pcall(overlay.destroy, overlay)
		overlay = nil
	end
end

function TutorialController.run(from: string?)
	if running then
		return
	end
	running = true
	aborted = false
	local start = from or "car"
	start = ALIAS[start] or start
	if REMOVED[start] then
		start = "finish" -- matches no step: straight to "You're ready!"
	elseif start == "car" or start == "enter" or not INDEX[start] then
		-- car / enter / drive restart from GO TO CAR (inCar does it for every car step)
		start = "drive"
	end
	status.step = start
	pcall(Net.send, "TutorialStep", "t:car") -- funnel GoToCar (the server ignores repeats)
	task.spawn(function()
		local okUI, UIC = pcall(function()
			return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIController") :: any)
		end)
		UI = if okUI then UIC else nil
		local Overlay = mod("UI", "TutorialOverlay")
		if not Overlay then
			running = false
			return
		end
		overlay = Overlay.new(UI)
		overlay.sfx = sfx
		overlay:tapImage(TutorialController.TAP_IMAGE)
		overlay:arrowImage(ARROW_IMAGE)
		-- the card never covers these (user: "on mobile we see the card covering the money"; the MODE
		-- button left the list with the drive modes, 2026-10-28: "remove it from tutorial too")
		local AVOID = {
			"cash", "shop", "quests", "settings", "police", "radio", "exit", "camera", "minimap", "callCar",
			"speed", "steer", "gas", "brake", "boost", "fly", "air", "enter", "radioPanel", "picker",
			"crew", "races", "reward", -- (the second column, shown in the tutorial too since 2026-11-07)
		}
		overlay:topRow(function()
			-- only TutorialOverlay's unused fallback SKIP spot reads it (SKIP sits under the minimap since 2026-10-28)
			return { el("police"), el("radio"), el("exit"), el("camera") }
		end)
		overlay:avoid(function()
			local list = {}
			for _, n in AVOID do
				local g = el(n)
				if g then
					table.insert(list, g)
				end
			end
			return list
		end)
		guide = Guide.new()
		overlay:onSkip(function()
			aborted = true
			pcall(Net.send, "TutorialStep", "t:skip")
			if type(profile) == "table" and type(profile.tutorial) == "table" then
				profile.tutorial.done = true
			end
		end)
		local stepConn = RunService.RenderStepped:Connect(function(dt)
			if overlay then
				overlay:step(dt)
			end
		end)
		local ok, err = pcall(function()
			local go = false
			for _, s in ORDER do
				if s.id == start then
					go = true
				end
				if go then
					s.fn()
				end
			end
			finish()
		end)
		stepConn:Disconnect()
		if not ok and not string.find(tostring(err), ABORT, 1, true) then
			warn("[TutorialController]", err)
		end
		cleanup()
	end)
end

function TutorialController.state(): any
	return {
		running = running, step = status.step, phase = status.phase,
		saved = type(profile) == "table" and profile.tutorial or nil,
	}
end

function TutorialController.skip()
	if running then
		aborted = true
		pcall(Net.send, "TutorialStep", "t:skip")
	end
end

-- Starts once the profile says so and the player is in the world (after the intro / menu).
local function maybeStart()
	if running or type(profile) ~= "table" then
		return
	end
	local t = profile.tutorial
	if type(t) ~= "table" or t.done == true then
		return
	end
	if paused() then
		return
	end
	TutorialController.run(t.step)
end

function TutorialController:Init() end

function TutorialController:Start()
	-- funnel pings for PRESSED PLAY and PASSED CUTSCENE (no MenuController hook needed): the first
	-- move out of the lobby (ClientMode Menu -> Intro / OnFoot / Driving) is PLAY; leaving Intro (or
	-- skipping straight past it) is the cutscene passed, "cutskip" when the intro's SKIP was used.
	local introSkipped = false
	task.spawn(function()
		-- paused() needs the HUD, so UI must be known before the first run
		local ok, UIC = pcall(function()
			return require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIController") :: any)
		end)
		if ok and not UI then
			UI = UIC
		end
		if UI and type(UI.on) == "function" then
			pcall(UI.on, "skip", function()
				if player:GetAttribute("ClientMode") == "Intro" then
					introSkipped = true
				end
			end)
		end
	end)
	local lastMode = player:GetAttribute("ClientMode")
	player:GetAttributeChangedSignal("ClientMode"):Connect(function()
		local m = player:GetAttribute("ClientMode")
		local world = m == "OnFoot" or m == "Driving"
		if lastMode == "Menu" and (m == "Intro" or world) then
			pcall(Net.send, "TutorialStep", "t:play")
			if world then
				pcall(Net.send, "TutorialStep", "t:cut") -- no intro this time: nothing to pass
			end
		elseif lastMode == "Intro" and world then
			pcall(Net.send, "TutorialStep", if introSkipped then "t:cutskip" else "t:cut")
			introSkipped = false
		end
		lastMode = m
	end)
	Net.listen("Profile", function(data)
		if type(data) == "table" then
			profile = data
		end
	end)
	task.spawn(function()
		-- the first Profile may have gone out before this listener existed
		for _ = 1, 10 do
			if type(profile) == "table" and type(profile.tutorial) == "table" then
				return
			end
			local ok, p = pcall(Net.invoke, "GetProfile")
			if ok and type(p) == "table" and type(p.tutorial) == "table" and not (type(profile) == "table" and type(profile.tutorial) == "table") then
				profile = p
				return
			end
			task.wait(3)
		end
	end)
	Net.listen("Event", function(evt)
		if type(evt) == "table" and evt.type == "Busted" then
			busted = true
		end
	end)
	-- the world needs to be up for a moment (the intro's fade-in) before it starts
	task.spawn(function()
		local inWorldFor = 0
		while true do
			task.wait(0.5)
			if not running and not paused() then
				inWorldFor += 0.5
				if inWorldFor >= 1.5 then
					maybeStart()
				end
			else
				inWorldFor = 0
			end
		end
	end)
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "RoadsterTutorialTest"
		hook.OnInvoke = function(action: string, arg: any)
			if action == "start" then
				TutorialController.run(arg)
				return true
			elseif action == "next" then
				if overlay then
					overlay:fireNext()
				end
				return true
			elseif action == "askSkip" then
				-- presses SKIP TUTORIAL (it skips at once now: no "are you sure" panel)
				if overlay then
					overlay:skip()
				end
				return true
			elseif action == "skip" then
				TutorialController.skip()
				return true
			end
			return TutorialController.state()
		end
		hook.Parent = player
	end
end

return TutorialController
