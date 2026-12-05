--!strict
--[[
UIController: the Roadster Escape interface. Owns the ScreenGuis, scaling, input-type tracking and
the screens; Garage.lua, Hud.lua, Minimap.lua, RadioPanel.lua and TouchControls.lua build
into it. Style: UIKit.lua (charcoal / silver, red and cyan accents, Michroma / Gotham).

API for MenuController (call with a dot: UIController.showHUD(); colon calls also work).
No menu since 2026-10-20: MenuController shows the HUD on join and the garage from the
upgrade shop; the title / settings / intro screens below are kept but no longer used.
  showTitle()                    main menu column (2026-10-21): PLAY, GARAGE, INVITE, SETTINGS
  showGarage()                   garage panel: PERFORMANCE, PAINT, JETS, WING, INTERIOR
  showHUD()                      driving HUD, minimap, radio, touch controls. Visible only while
                                 LocalPlayer attribute ClientMode == "Driving" / "OnFoot" (or unset)
  showIntro()                    letterbox + SKIP (Space / gamepad B / the button)
  hideAll()                      clears every screen (fade, subtitles and title cards stay)
  setProfile(profile)            also arrives by itself on the Profile remote
  fade(alpha, seconds) -> Tween  full-screen black (its own ScreenGui, DisplayOrder 100)
  subtitle(text, speaker?)       lower third; "" or nil hides it
  titleCard(title, subtitle?, seconds?)
  notify(text)                   small top-centre toast (the Notify remote uses it too)
  getMode() -> "None" | "Title" | "Settings" | "Garage" | "HUD" | "Intro"
  on(name, fn) -> { Disconnect }  callbacks:
     "play", "garage", "shop"       main menu buttons (SETTINGS opens PanelHost itself)
     "back"                         garage BACK button or gamepad B in the garage
     "skip"                         intro SKIP (fires once per showIntro)
     "menu"                         the HUD's MENU button / M: back to the main menu
     "settings"                     opened: fn(); changed: fn(key, value). The UI has
                                    already sent SettingSet(key, value) to the server.
     "preview"                      fn(category, id) live garage preview; fn(nil) clears
     "garageView"                   fn(view): "Performance" | "Exterior" | "Rockets" | "Aero" | "Interior"
Remotes used: sends Buy, Equip, SettingSet, PoliceMode, RadioStation, RadioSkip, RadioPower;
listens to Profile, Notify, Event. Driving input goes to Controllers.DriveController
(setTouch / action / state), required lazily with pcall.
]]
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TextChatService = game:GetService("TextChatService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Config = require(UIKit.Shared:WaitForChild("Config"))
local Net = require(UIKit.Shared:WaitForChild("Net"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list, pad, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.pad, UIKit.new, UIKit.tween
local X, Y = UIKit.X, UIKit.Y
local num = UIKit.num

local UI: any = {}
UI.Config = Config
UI.Net = Net
UI.Kit = UIKit

local function strip(first: any, ...: any): ...any
	if first == UI then
		return ...
	end
	return first, ...
end

local function classify(t: Enum.UserInputType?): string?
	if t == nil then
		return nil
	end
	local n = t.Name
	if n:find("Gamepad") then
		return "Gamepad"
	elseif t == Enum.UserInputType.Touch then
		return "Touch"
	elseif t == Enum.UserInputType.Keyboard or n:find("Mouse") then
		return "Keyboard"
	end
	return nil
end

-- A touch screen with no keyboard, or Studio's phone view (it reports a keyboard, and there every mouse move or key is Keyboard input while
-- clicks are Touch): the touch HUD stays (SettingsController.touchDevice's rule). Each flip rebuilt the whole HUD, so the click that flipped
-- it never reached its button (2026-11-06, user: "on mobile view im clicking on police options and not getting a change in selection")
local function touchFirst(): boolean
	return UserInputService.TouchEnabled and (not UserInputService.KeyboardEnabled or RunService:IsStudio())
end

---------------------------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------------------------
function UI.on(...: any)
	local name, fn = strip(...)
	UI.listeners = UI.listeners or {}
	local list_ = UI.listeners[name]
	if not list_ then
		list_ = {}
		UI.listeners[name] = list_
	end
	table.insert(list_, fn)
	return {
		Disconnect = function()
			local i = table.find(list_, fn)
			if i then
				table.remove(list_, i)
			end
		end,
	}
end

function UI.showTitle()
	UI:_ensure()
	UI:_showTitle()
end
function UI.showGarage()
	UI:_ensure()
	UI:_showGarage(true)
end
function UI.showHUD()
	UI:_ensure()
	UI:_showHUD()
end
function UI.showIntro()
	UI:_ensure()
	UI:_showIntro(true)
end
function UI.hideAll()
	UI:_ensure()
	UI:_clear("None")
end
function UI.getMode(): string
	return UI.mode or "None"
end
function UI.setProfile(...: any)
	local p = strip(...)
	if type(p) ~= "table" then
		return
	end
	UI.profile = p
	UI.gotProfile = true
	if not UI.built then
		return
	end
	if UI.titleRefs then
		UI:_titleProfile()
	end
	if UI.garage then
		UI.garage:setProfile(p)
	end
	if UI.hud then
		UI.hud:setProfile(p)
	end
end
function UI.fade(...: any): Tween
	local alpha, seconds = strip(...)
	UI:_ensure()
	if UI.fadeTween then
		UI.fadeTween:Cancel()
	end
	local target = 1 - math.clamp(num(alpha), 0, 1)
	UI.fadeTween = TweenService:Create(UI.fadeFrame, TweenInfo.new(math.max(0, num(seconds)), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { BackgroundTransparency = target })
	UI.fadeTween:Play()
	return UI.fadeTween
end
-- The premiere's loading screen over its black (UI/IntroLoading; 11-07, user: "since the initial animation takes so long to load can you have
-- a loading screen in between the black screen"): action "begin" | "hold" | "reveal" (seconds) | "hide". A "reveal" of a screen that was up
-- takes the black away under it at once, so the picture comes in through its one fade.
function UI.introLoading(...: any): any
	local action, seconds = strip(...)
	local okM, m = pcall(function()
		return require(script.Parent:WaitForChild("IntroLoading", 2) :: any)
	end)
	if not okM or type(m) ~= "table" or type(action) ~= "string" or type(m[action]) ~= "function" then
		return nil
	end
	local r = m[action](seconds)
	if action == "reveal" and r == true and UI.fadeFrame then
		if UI.fadeTween then
			UI.fadeTween:Cancel()
			UI.fadeTween = nil
		end
		UI.fadeFrame.BackgroundTransparency = 1
	end
	return r
end
function UI.subtitle(...: any)
	local text, speaker = strip(...)
	UI:_ensure()
	UI:_subtitle(text, speaker)
end
function UI.titleCard(...: any)
	local title, sub, seconds = strip(...)
	UI:_ensure()
	UI:_titleCard(title, sub, seconds)
end
function UI.notify(...: any)
	local text = strip(...)
	UI:_ensure()
	UI:_notify(text)
end

---------------------------------------------------------------------------------------------
-- Lifecycle (Bootstrap calls Init then Start)
---------------------------------------------------------------------------------------------
function UI:Init()
	self:_ensure()
	table.insert(self.connections, Net.listen("Profile", function(p)
		UI.setProfile(p)
	end))
	table.insert(self.connections, Net.listen("Notify", function(text)
		UI.notify(tostring(text))
	end))
	table.insert(self.connections, Net.listen("Event", function(evt)
		if UI.hud and type(evt) == "table" then
			UI.hud:event(evt)
		end
	end))
end

function UI:Start()
	if not self.gotProfile then
		task.spawn(function()
			local p = Net.invoke("GetProfile")
			if type(p) == "table" and not self.gotProfile then
				UI.setProfile(p)
			end
		end)
	end
end

-- DriveController, required lazily: it may load after us or not exist yet.
function UI:_dc(): any
	if self.dcModule then
		return self.dcModule
	end
	if self.dcFailed and os.clock() - self.dcFailed < 5 then
		return nil
	end
	local ok, mod = pcall(function()
		local controllers = script.Parent.Parent:FindFirstChild("Controllers")
		local m = controllers and controllers:FindFirstChild("DriveController")
		return if m then require(m) else nil
	end)
	if ok and type(mod) == "table" then
		self.dcModule = mod
		return mod
	end
	self.dcFailed = os.clock()
	return nil
end

-- workspace.Cars (player and police cars); previews swap in a stub folder.
function UI:_cars(): Instance?
	return self.debugCars or workspace:FindFirstChild("Cars")
end

function UI:_drive(method: string, ...: any): any
	local dc = self:_dc()
	local fn = dc and dc[method]
	if type(fn) == "function" then
		local ok, result = pcall(fn, ...)
		if ok then
			return result
		end
	end
	return nil
end

function UI:_emit(name: string, ...: any)
	local list_ = self.listeners and self.listeners[name]
	if not list_ then
		return
	end
	for _, fn in table.clone(list_) do
		local ok, err = pcall(fn, ...)
		if not ok then
			warn("[UI] callback " .. name .. " failed: " .. tostring(err))
		end
	end
end

function UI:_ensure()
	if self.built then
		return
	end
	self.built = true
	self.listeners = self.listeners or {}
	self.profile = self.profile or Config.newProfile()
	self.mode = "None"
	self.connections, self.screenConns = {}, {}
	self.anims, self.screenAnims = {}, {}
	self.cache = {}
	self.glyphSlots = {}
	self.phone, self.scale, self.minT = false, 1, 0
	self.input = classify(UserInputService:GetLastInputType())
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "Touch")
		or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled and "Gamepad")
		or "Keyboard"
	if self.input == "Keyboard" and touchFirst() then
		self.input = "Touch"
	end
	local player: any = self.player or Players.LocalPlayer
	self.player = player
	local playerGui = if typeof(player) == "Instance" then player:WaitForChild("PlayerGui") else player.PlayerGui
	-- Menus pick their gamepad selection themselves; the Select button opens the game's own HUD
	-- focus (PanelHost, since 2026-10-26; it was the car reset, now R3), so Roblox's own Select
	-- selection must stay off.
	pcall(function()
		GuiService.AutoSelectGuiEnabled = false
	end)

	-- Back layer: full screen under the interface (scrim, letterbox, vignette, subtitles).
	self.backGui = new("ScreenGui", { Name = "RoadsterBack", ResetOnSpawn = false, DisplayOrder = 45, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	self.backGui.IgnoreGuiInset = true
	self.backGui.ScreenInsets = Enum.ScreenInsets.None
	self.back = frame(self.backGui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.backScale = new("UIScale", nil, self.back)
	self.backGui.Parent = playerGui

	-- Interface layer: safe area, scaled from 844x390 (phone) or 1280x720 (desktop).
	self.gui = new("ScreenGui", { Name = "RoadsterUI", ResetOnSpawn = false, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	self.gui.IgnoreGuiInset = false
	self.gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	self.root = frame(self.gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.uiscale = new("UIScale", nil, self.root)
	self.screen = frame(self.root, { Name = "Screen", Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	self.overlay = frame(self.root, { Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 20 })
	self.gui.Parent = playerGui

	-- Fade layer.
	self.fadeGui = new("ScreenGui", { Name = "RoadsterFade", ResetOnSpawn = false, DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	self.fadeGui.IgnoreGuiInset = true
	self.fadeGui.ScreenInsets = Enum.ScreenInsets.None
	self.fadeFrame = frame(self.fadeGui, { Name = "Black", BackgroundColor3 = C.black, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	self.fadeGui.Parent = playerGui

	self:_buildBack()
	self:_buildOverlay()

	local function resize()
		self:_resize()
	end
	table.insert(self.connections, self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	table.insert(self.connections, self.backGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	table.insert(self.connections, UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(resize))
	table.insert(self.connections, UserInputService.LastInputTypeChanged:Connect(function(t)
		local kind = classify(t)
		if kind then
			self:_setInput(kind)
		end
	end))
	-- a different controller (Xbox <-> PlayStation): GetImageForKeyCode answers with its glyphs
	for _, ev in { UserInputService.GamepadConnected, UserInputService.GamepadDisconnected } do
		table.insert(self.connections, ev:Connect(function()
			task.defer(function()
				self:_refreshGlyphs()
			end)
		end))
	end
	table.insert(self.connections, UserInputService.InputBegan:Connect(function(input, processed)
		self:_onKey(input, processed)
	end))
	table.insert(self.connections, UserInputService.WindowFocusReleased:Connect(function()
		if self.hud then
			self.hud:releaseTouch()
		end
	end))
	table.insert(self.connections, RunService.RenderStepped:Connect(function(dt)
		self:_animate(dt)
	end))
	self.ready = false
	self:_resize()
	self.ready = true
end

-- Testing hook for Studio previews and teardown.
function UI:_debug(opts: any)
	opts = opts or {}
	if opts.phone ~= nil then
		self.debugPhone = opts.phone
	end
	if opts.minT ~= nil then
		self.debugMinT = opts.minT
	end
	if opts.phone ~= nil or opts.minT ~= nil then
		self.phone = not self.phone
		self:_resize()
	end
	if opts.input then
		self:_setInput(opts.input)
	end
end

function UI:_destroy()
	if not self.built then
		return
	end
	self:_clear("None")
	for _, c in self.connections do
		c:Disconnect()
	end
	self.connections = {}
	self.anims = {}
	if self.fadeTween then
		self.fadeTween:Cancel()
	end
	self.gui:Destroy()
	self.backGui:Destroy()
	self.fadeGui:Destroy()
	self.built = false
end

---------------------------------------------------------------------------------------------
-- Frame loop, cached writes, scaling, input
---------------------------------------------------------------------------------------------
function UI:_put(obj: any, prop: string, value: any)
	local c = self.cache[obj]
	if not c then
		c = {}
		self.cache[obj] = c
	end
	if c[prop] ~= value then
		c[prop] = value
		obj[prop] = value
	end
end

function UI:_anim(key: string, fn: any)
	self.screenAnims[key] = fn
end

function UI:_animate(dt: number)
	local t = os.clock()
	for k, fn in self.anims do
		if fn(t, dt) == false then
			self.anims[k] = nil
		end
	end
	for k, fn in self.screenAnims do
		if fn(t, dt) == false then
			self.screenAnims[k] = nil
		end
	end
end

function UI:_resize()
	local abs = self.gui.AbsoluteSize
	if abs.X < 10 or abs.Y < 10 then
		return
	end
	local phone = math.min(abs.X, abs.Y) < 520
	if self.debugPhone ~= nil then
		phone = self.debugPhone
	end
	local design = if phone then Vector2.new(844, 390) else Vector2.new(1280, 720)
	local s = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2) -- 3.2: 4K keeps the 1080p proportions
	-- consoles (10-foot): read from a sofa, so everything a step larger
	local okTen, ten = pcall(function()
		return game:GetService("GuiService"):IsTenFootInterface()
	end)
	if okTen and ten and not phone then
		s = math.min(3.2, s * 1.15)
	end
	local minT = self.debugMinT or (if UserInputService.TouchEnabled then math.ceil(44 / s) else 0)
	self.uiscale.Scale = s
	self.root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
	local babs = self.backGui.AbsoluteSize
	self.backScale.Scale = s
	if babs.X > 10 then
		self.back.Size = UDim2.fromOffset(babs.X / s, babs.Y / s)
	end
	-- tablets (touch, short side 520+ GUI px: every phone preset is 440 or less, every tablet 600+):
	-- the HUD's touch controls are drawn 1.5x (user: "make peddles and buttons way bigger on
	-- tablet view for hud. only do this for touch ui/hud on tablet only"); phones / PC / console = 1
	local tablet = UserInputService.TouchEnabled and not phone
	if self.debugTablet ~= nil then
		tablet = self.debugTablet
	end
	-- small touch screens (short side under 380 points: Android phones at 360, iPhone 7 / SE at
	-- 375): text 12 % smaller (UIKit.textK); iPhone 12-17 (390+), iPads, PC, console: 1
	local full = self.backGui.AbsoluteSize
	local shortPts = math.min(full.X, full.Y)
	local textK = if UserInputService.TouchEnabled and shortPts > 10 and shortPts < 380 then 0.88 else 1
	if self.debugTextK ~= nil then
		textK = self.debugTextK
	end
	local textChanged = textK ~= UIKit.textK
	UIKit.textK = textK
	local rebuild = self.ready and (phone ~= self.phone or minT ~= self.minT or tablet ~= self.tablet or textChanged)
	self.phone, self.scale, self.minT = phone, s, minT
	self.tablet, self.tabletK = tablet, if tablet then 1.5 else 1
	self.width, self.height = abs.X / s, abs.Y / s
	if rebuild then
		self:_restyleBack()
		self:_refresh()
	end
end

function UI:_refresh()
	local mode = self.mode
	if mode == "Title" then
		self:_showTitle()
	elseif mode == "Settings" then
		self:_showSettings()
	elseif mode == "Garage" then
		self:_showGarage(false)
	elseif mode == "HUD" then
		self:_showHUD()
	elseif mode == "Intro" then
		self:_showIntro(false)
	end
end

function UI:_setInput(kind: string)
	if kind == "Keyboard" and touchFirst() then
		kind = "Touch" -- (the touch HUD stays: touchFirst)
	end
	if kind == self.input then
		return
	end
	local wasTouch = self.input == "Touch"
	self.input = kind
	self:_refreshGlyphs()
	if self.hud then
		if wasTouch ~= (kind == "Touch") then
			self:_showHUD()
		else
			self.hud:inputChanged()
		end
	end
	if self.introRefs then
		task.defer(self.introRefs.fit)
	end
	if kind == "Gamepad" then
		self:_focusDefault()
	end
end

function UI:_focusDefault()
	if self.input ~= "Gamepad" or self.mode == "HUD" then
		return
	end
	local b = self.defaultButton
	if b and b.Parent and b:IsDescendantOf(self.gui) and b.Visible and b.Selectable then
		pcall(function()
			GuiService.SelectedObject = b
		end)
	end
end

function UI:_selectedInGui(): any
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.gui) then
		return sel
	end
	return nil
end

function UI:_onKey(input: InputObject, processed: boolean)
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Unknown or self.modal then
		return -- self.modal: a PanelHost panel (shop / quests / daily / settings) owns the keys
	end
	-- typing in a TextBox or the Roblox chat bar: no game keys (2026-10-24, user: "when typing in
	-- chat you dont press other keybinds"; GetFocusedTextBox doesn't see the CoreGui chat bar)
	local chatBar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	local typing = UserInputService:GetFocusedTextBox() ~= nil or (chatBar ~= nil and chatBar.IsFocused)
	if typing and kc ~= Enum.KeyCode.ButtonB then
		return
	end
	if self.mode == "Intro" then
		if kc == Enum.KeyCode.ButtonB or (kc == Enum.KeyCode.Space and not typing) then
			self:_skip()
		end
	elseif self.mode == "Garage" and self.garage then
		self.garage:onKey(kc)
	elseif self.mode == "Settings" then
		if kc == Enum.KeyCode.ButtonB then
			self:_showTitle()
		end
	elseif self.mode == "HUD" and self.hud and not typing then
		self.hud:onKey(kc)
	end
end

function UI:_glyphSlot(parent: Instance, action: string, h: number, props: any?): any
	local f = frame(parent, { Name = "Glyph_" .. action, Size = UDim2.fromOffset(0, h), AutomaticSize = X })
	if props then
		for k, v in props do
			f[k] = v
		end
	end
	list(f, "x", math.max(3, math.floor(h * 0.15)))
	local slot = { frame = f, action = action, h = h }
	table.insert(self.glyphSlots, slot)
	UIKit.fillGlyph(f, action, h, self.input)
	return f
end

function UI:_refreshGlyphs()
	local keep = {}
	for _, slot in self.glyphSlots do
		if slot.frame.Parent then
			UIKit.fillGlyph(slot.frame, slot.action, slot.h, self.input)
			table.insert(keep, slot)
		end
	end
	self.glyphSlots = keep
end

-- Size floor for touch targets (44 physical px after UIScale).
function UI:_t(h: number): number
	return math.max(h, self.minT)
end

-- Roblox's leaderboard (the PlayerList, MenuController) sits in the top-right corner on PC and
-- tablets: every device but phones (a touch screen with a short side under 520 px, MenuController's
-- rule) and consoles (their list opens from Roblox's menu). LIST_CLEAR: the screen px from the right
-- edge it may cover (one column is ~245 px wide; Hud's LIST_CLEAR is the same number).
UI.LIST_CLEAR = 260
function UI:listDevice(): boolean
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.zero
	if UserInputService.TouchEnabled and v.X > 10 and math.min(v.X, v.Y) < 520 then
		return false
	end
	local ok, ten = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	return not (ok and ten)
end

-- Tablets (2026-11-01, user: "on tablet only. move the enter tesla roadster so its not covered by the
-- right side leaderboard", "make the cutoff the right side of 5 star ui where it is now"): there Roblox's
-- leaderboard reaches further in than LIST_CLEAR and runs down the right side, so below the top row the
-- HUD, the shop / garage and the panels keep listCut() HUD units from the right edge: where the
-- POLICE picker's INSANE card ended (its second row is centred under the first, (138 + 8) / 2 = 73 units in
-- from HARD, which ends LIST_CLEAR px in; iPad 10th gen: 327 px). listCovers: a tablet with the list on.
-- A game can't see a player close the list (UserGameSettings.PlayerListVisible needs RobloxScript, GetCore
-- has no PlayerListVisible, re-enabling the list doesn't reopen it), so a list that is on counts as open.
-- PC, phones and consoles: false (their layout never changes). Read twice a second.
UI.LIST_CUT_INSET = 73
function UI:listCovers(): boolean
	if not self.tablet then
		return false
	end
	local clock = os.clock()
	if not self.listCoversAt or clock - self.listCoversAt >= 0.5 then
		self.listCoversAt = clock
		local ok, on = pcall(function()
			return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) and not GuiService:IsTenFootInterface()
		end)
		self.listCoversOn = ok and on == true
	end
	return self.listCoversOn == true
end

function UI:listCut(): number
	return self.LIST_CLEAR / math.max(0.01, self.scale or 1) + self.LIST_CUT_INSET
end

-- Where Roblox's leaderboard ends on a tablet when it is full, in units from the top of self.screen
-- (2026-11-01, user: "test with max people", a live server holds 16). A game can't read its height, so this
-- is Roblox's own rule, read in its PlayerList scripts and measured with 16 rows on four tablet emulators: its
-- frame starts 62 px under the screen's top edge and is half the screen tall, the rows' rounded ends reach 16.5
-- px past that (iPad 10th gen: ends 488 px down), and the live game's HERE / FRIENDS / GLOBAL row adds its
-- tabs (Roblox's medium tabs, 48 px; not measured: they only draw in live games).
UI.LIST_TOP, UI.LIST_OVER, UI.LIST_TABS = 62, 16.5, 48
function UI:listBottom(): number
	local bottom = self.LIST_TOP + self.backGui.AbsoluteSize.Y / 2 + self.LIST_OVER + self.LIST_TABS
	local top = self.screen.AbsolutePosition.Y - self.backGui.AbsolutePosition.Y
	return (bottom - top) / math.max(0.01, self.scale or 1)
end

-- The HUD's top button row (POLICE / RADIO / EXIT / CAMERA) on PC and tablets, by Hud.new's rule
-- (Hud:phoneTop): its top in screen units (self.screen starts under Roblox's top bar, so up in the
-- bar is negative), its height, and whether it is up in Roblox's top-bar band. Up there when the
-- band's right side is free (GuiService.TopbarInset reaches the right edge): PC 20 x scale px under
-- the screen's top edge, tablets 6 px; otherwise just under the bar. Lets screens without the HUD
-- line up with it.
function UI:topRowLevel(): (number, number, boolean)
	local s = math.max(0.01, self.scale or 1)
	local h = math.floor(self:_t(40) * (self.tabletK or 1))
	local okI, inset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	local okT, tb = pcall(function()
		return GuiService.TopbarInset
	end)
	local insetY = if okI and typeof(inset) == "Vector2" then inset.Y else 0
	local rightFree = okT and typeof(tb) == "Rect" and tb.Width > 0 and tb.Max.X >= self.gui.AbsoluteSize.X - 4
	local touchPc = self.input == "Touch" and not self.tablet -- Hud.compactLayout: the row stays under the bar
	if rightFree and insetY > 0 and not touchPc then
		return math.floor(((if self.tablet then 6 else 20 * s) - insetY) / s), h, true
	end
	return (if self.tablet then 6 elseif touchPc then 24 else 14), h, false
end

---------------------------------------------------------------------------------------------
-- Shared layers
---------------------------------------------------------------------------------------------
function UI:_buildBack()
	local b = self.back
	self.scrim = frame(b, { Name = "Scrim", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Size = UDim2.fromScale(0.55, 1), Visible = false })
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.45, 0.4), NumberSequenceKeypoint.new(1, 1),
		}),
	}, self.scrim)
	-- The intro letterbox (2026-10-23, user: "they dont fill sides correctly on all devices theres
	-- small gaps": the bars were exactly the layer's size, and the layer can come out a pixel short
	-- of the screen, e.g. 799 x 359 on an 800 x 360 phone). Each bar is overscanned: LB_OVER past
	-- both sides and well past its outer screen edge, so no rounding, inset or notch can leave a
	-- sliver; only its inner edge moves (Position), parked just off screen while it is off.
	local LB_OVER = 400
	self.lbTop = frame(b, {
		Name = "LetterboxTop", BackgroundTransparency = 0, BackgroundColor3 = C.black,
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, -0.02), Size = UDim2.new(1, LB_OVER * 2, 0.5, LB_OVER), ZIndex = 2,
	})
	self.lbBottom = frame(b, {
		Name = "LetterboxBottom", BackgroundTransparency = 0, BackgroundColor3 = C.black,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 1.02), Size = UDim2.new(1, LB_OVER * 2, 0.5, LB_OVER), ZIndex = 2,
	})
	self.vignette = {}
	local edges = {
		{ UDim2.fromScale(1, 0.24), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90 },
		{ UDim2.fromScale(1, 0.24), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270 },
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0 },
		{ UDim2.fromScale(0.16, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180 },
	}
	for _, e in edges do
		local f = frame(b, { Name = "Vignette", BackgroundTransparency = 1, BackgroundColor3 = C.red, Size = e[1], Position = e[2], AnchorPoint = e[3], ZIndex = 3 })
		new("UIGradient", {
			Rotation = e[4],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1) }),
		}, f)
		table.insert(self.vignette, f)
	end
	-- Lower-third subtitle.
	local sub = frame(b, {
		Name = "Subtitle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.07, -20, 0.89, -10), AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 4, BackgroundTransparency = 0, BackgroundColor3 = C.charcoal,
	})
	new("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }),
	}, sub)
	corner(sub, 6)
	pad(sub, 20, 80, 10, 12)
	list(sub, "y", 4)
	local who = frame(sub, { Name = "Speaker", AutomaticSize = X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 1 })
	list(who, "x", 8)
	frame(who, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(3, 14), LayoutOrder = 1 })
	self.subSpeaker = label(who, "", 12, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 2 })
	self.subLine = label(sub, "", 22, F.body, C.silver, {
		AutomaticSize = X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.55,
	})
	self.subRoot, self.subWho = sub, who
	-- Title card.
	local card = frame(b, { Name = "TitleCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), AutomaticSize = Y, Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 4 })
	list(card, "y", 10, Enum.HorizontalAlignment.Center)
	self.cardTitle = label(card, "", 56, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, 64), TextXAlignment = UIKit.CENTER, LayoutOrder = 1, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.7 })
	self.cardBar = frame(card, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(56, 3), LayoutOrder = 2 })
	self.cardSub = label(card, "", 18, F.body, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, 24), TextXAlignment = UIKit.CENTER, LayoutOrder = 3, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.6 })
	self.cardRoot = card
	self.cardScale = new("UIScale", nil, card)
	self:_restyleBack()
end

function UI:_restyleBack()
	local P = self.phone
	self.subSpeaker.TextSize = if P then 10 else 12
	self.subLine.TextSize = if P then 17 else 22
	self.subLine.Size = UDim2.fromOffset(0, if P then 24 else 30)
	self.cardTitle.TextSize = if P then 34 else 56
	self.cardTitle.Size = UDim2.fromOffset(0, if P then 42 else 64)
	self.cardSub.TextSize = if P then 14 else 18
	self.scrim.Size = UDim2.fromScale(if P then 0.6 else 0.55, 1)
end

-- The bars' inner edges at 11 % of the screen height from the top and the bottom (on), or just off
-- screen (off); the bars themselves are overscanned (_buildBack), so only their edge travels.
function UI:_letterbox(on: boolean, instant: boolean?)
	local h = if on then 0.11 else -0.02 -- off: parked a little past the edge (the layer may be a pixel short)
	for _, e in { { self.lbTop, UDim2.fromScale(0.5, h) }, { self.lbBottom, UDim2.fromScale(0.5, 1 - h) } } do
		local b, pos = e[1], e[2]
		if instant then
			b.Position = pos
		else
			tween(b, if on then 0.7 else 0.45, { Position = pos }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		end
	end
end

function UI:_vignette(color: Color3?)
	for _, f in self.vignette do
		f.BackgroundColor3 = color or C.red
		f.BackgroundTransparency = 0.1
		tween(f, 0.55, { BackgroundTransparency = 1 })
	end
end

function UI:_buildOverlay()
	local toast = frame(self.overlay, {
		Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		AutomaticSize = X, Size = UDim2.fromOffset(0, 36), BackgroundTransparency = 0.06, BackgroundColor3 = C.raised, Visible = false, ZIndex = 5,
	})
	corner(toast, "full")
	stroke(toast, C.hair)
	pad(toast, 18, 18)
	self.toastLabel = label(toast, "", 15, F.body, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1) })
	self.toast = toast
end

function UI:_notify(text: any)
	self.noticeToken = (self.noticeToken or 0) + 1
	local token = self.noticeToken
	self.toastLabel.Text = tostring(text or "")
	-- In the HUD the top centre holds the chase meters; drop the toast under them. The garage
	-- sets toastY (under its tab row) so "X EQUIPPED" never covers its title or tabs.
	local toastY = if self.mode == "HUD" then (if self.phone then 58 else 72) elseif self.mode == "Garage" and self.toastY then self.toastY else 12
	-- tablets in the world: lower and 1.5x, like the HUD's air number / popups (user: "the
	-- notification text up top isnt centered and is so high up and small")
	local tabletHud = self.tablet == true and self.mode == "HUD"
	if tabletHud then
		toastY = math.floor((self.height or 768) * 0.22)
	end
	local ts = self.toast:FindFirstChild("TabletScale") or new("UIScale", { Name = "TabletScale" }, self.toast)
	ts.Scale = if tabletHud then (self.tabletK or 1.5) else 1
	self.toast.Position = UDim2.new(0.5, 0, 0, toastY)
	self.toast.Visible = true
	self.toastLabel.TextTransparency = 0
	self.toast.BackgroundTransparency = 0.06
	task.delay(2.6, function()
		if token ~= self.noticeToken or not self.built then
			return
		end
		tween(self.toastLabel, 0.3, { TextTransparency = 1 })
		tween(self.toast, 0.3, { BackgroundTransparency = 1 })
		task.delay(0.32, function()
			if token == self.noticeToken and self.built then
				self.toast.Visible = false
			end
		end)
	end)
end

function UI:_subtitle(text: any, speaker: any)
	local show = type(text) == "string" and text ~= ""
	if not show then
		self.subRoot.Visible = false
		return
	end
	local who = if type(speaker) == "string" and speaker ~= "" then string.upper(speaker) else nil
	self.subWho.Visible = who ~= nil
	self.subSpeaker.Text = who or ""
	local changed = self.subLine.Text ~= text or not self.subRoot.Visible
	self.subLine.Text = text
	self.subRoot.Visible = true
	if changed then
		self.subLine.TextTransparency = 1
		tween(self.subLine, 0.2, { TextTransparency = 0 })
	end
end

function UI:_titleCard(title: any, sub: any, seconds: any)
	self.cardToken = (self.cardToken or 0) + 1
	local token = self.cardToken
	local hold = if num(seconds) > 0 then num(seconds) else 2.2
	self.cardTitle.Text = if title then tostring(title) else ""
	local hasSub = type(sub) == "string" and sub ~= ""
	self.cardSub.Text = if hasSub then sub else ""
	self.cardSub.Visible = hasSub
	self.cardRoot.Visible = true
	self.cardTitle.TextTransparency, self.cardSub.TextTransparency, self.cardBar.BackgroundTransparency = 1, 1, 1
	self.cardTitle.TextStrokeTransparency, self.cardSub.TextStrokeTransparency = 1, 1
	self.cardScale.Scale = 0.96
	tween(self.cardScale, 0.5 + hold + 0.6, { Scale = 1.03 }, Enum.EasingStyle.Linear)
	tween(self.cardTitle, 0.45, { TextTransparency = 0, TextStrokeTransparency = 0.7 })
	tween(self.cardSub, 0.45, { TextTransparency = 0, TextStrokeTransparency = 0.6 })
	tween(self.cardBar, 0.45, { BackgroundTransparency = 0 })
	task.delay(0.45 + hold, function()
		if self.cardToken ~= token then
			return
		end
		tween(self.cardTitle, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(self.cardSub, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(self.cardBar, 0.6, { BackgroundTransparency = 1 })
		task.delay(0.6, function()
			if self.cardToken == token then
				self.cardRoot.Visible = false
			end
		end)
	end)
end

---------------------------------------------------------------------------------------------
-- Screens
---------------------------------------------------------------------------------------------
function UI:_clear(mode: string)
	local prev = self.mode
	if prev == "Garage" and mode ~= "Garage" then
		self:_emit("preview", nil)
	end
	if prev == "Intro" and mode ~= "Intro" then
		self:_letterbox(false)
		self:_subtitle("")
	end
	if self:_selectedInGui() then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
	if self.hud then
		self.hud:destroy()
		self.hud = nil
	end
	if self.garage then
		self.garage:destroy()
		self.garage = nil
	end
	for _, c in self.screenConns do
		c:Disconnect()
	end
	self.screenConns = {}
	self.screenAnims = {}
	self.cache = {}
	self.defaultButton = nil
	self.titleRefs, self.introRefs = nil, nil
	self.screen:ClearAllChildren()
	self.scrim.Visible = false
	self.mode = mode
	self:_refreshGlyphs()
end

-- Title ---------------------------------------------------------------------------------
function UI:_column(): (any, number)
	local P = self.phone
	local W = if P then 300 else 380
	local col = frame(self.screen, { Name = "Column", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, if P then 34 else 84, 0.5, 0) })
	return col, W
end

function UI:_wordmark(col: any, y: number, w: number?): number
	local P = self.phone
	-- the Codex-made logo (ProgressConfig.Branding.logo, aspect in MenuKit.Art.logo); until it is
	-- set, the type wordmark
	local PC = UIKit.optional("ProgressConfig")
	local logo = PC and PC.Branding and PC.Branding.logo
	if type(logo) == "string" and logo ~= "" then
		local okMK, MK = pcall(require, script.Parent:WaitForChild("MenuKit") :: any)
		local px = okMK and MK.Art.logo and MK.Art.logo.px or Vector2.new(3, 1)
		local lw = (w or (if P then 300 else 380)) + (if P then 20 else 40)
		local h = math.floor(math.min(lw * px.Y / px.X, if P then 104 else 180))
		lw = math.floor(h * px.X / px.Y) -- capped height: shrink the box too so the logo stays left-aligned
		new("ImageLabel", {
			Name = "Logo", BackgroundTransparency = 1, Image = logo, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(lw, h), Position = UDim2.fromOffset(if P then -6 else -10, y),
		}, col)
		return y + h + (if P then 8 else 16)
	end
	local wm = if P then 32 else 54
	local small = if P then 13 else 18
	-- the name is TESLA ROADSTER CHASE (user, 2026-10-21 night: "Make name Tesla Roadster Chase again")
	label(col, "T E S L A", small, F.display, C.silver, { Name = "Wordmark0", Size = UDim2.new(1, 40, 0, small + 4), Position = UDim2.fromOffset(0, y) })
	y += small + 6
	label(col, "ROADSTER", wm, F.display, C.silver, { Name = "Wordmark1", Size = UDim2.new(1, 40, 0, wm + 6), Position = UDim2.fromOffset(0, y) })
	y += wm + 4
	label(col, "CHASE", wm, F.display, C.silver, { Name = "Wordmark2", Size = UDim2.new(1, 40, 0, wm + 6), Position = UDim2.fromOffset(0, y) })
	y += wm + (if P then 12 else 20)
	frame(col, { Name = "Rule", BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(if P then 40 else 56, if P then 3 else 4), Position = UDim2.fromOffset(0, y) })
	return y + (if P then 14 else 24)
end

-- Main menu (2026-10-21, user: "lets actually have a menu for this game and clean loading
-- screens"): the wordmark over the showroom car, CASH + BEST CHASE, PLAY (into the world),
-- GARAGE (the shop panel on the TUNE / STYLE tabs, live on the showroom car), INVITE (Roblox's
-- friend invite sheet) and SETTINGS (PanelHost's settings panel). Emits "play", "garage".
function UI:_showTitle()
	local again = self.mode == "Title" -- a resize rebuild: no entrance animation
	self:_clear("Title")
	self.scrim.Visible = true
	local P = self.phone
	local MK = require(script.Parent:WaitForChild("MenuKit") :: any)
	local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	local function icon(key: string, fallback: ((Instance, number, Color3) -> any)?): (Instance, number, Color3) -> any
		return function(parent: Instance, size: number, color: Color3): any
			local id = MK.Icons[key]
			if type(id) == "string" and id ~= "" then
				return new("ImageLabel", {
					Name = "Icon", BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit,
					Size = UDim2.fromOffset(size, size), ZIndex = 2,
				}, parent)
			elseif fallback then
				return fallback(parent, size, color)
			elseif okIcons then
				return ShopIcons.draw(key, parent, size, color)
			end
			return nil
		end
	end
	MK.backdrop(self)
	local col, W = self:_column()
	local refs: any = {}
	local y = self:_wordmark(col, 0, W)

	-- stats: cash | best chase (icon + number, no captions), a hairline between
	local sh = if P then 36 else 46
	local card = frame(col, { Name = "Stats", Size = UDim2.new(1, 0, 0, sh), Position = UDim2.fromOffset(0, y) })
	local numFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	local function stat(i: number, draw: (Instance, number, Color3) -> any, color: Color3): any
		local cell = frame(card, { Name = "Stat" .. i, Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale((i - 1) * 0.5, 0), ZIndex = 2 })
		UIKit.pad(cell, if i == 1 then 2 else (if P then 14 else 20), 4)
		list(cell, "x", if P then 8 else 10)
		local ic = draw(cell, math.floor(sh * 0.8), color)
		if ic then
			ic.LayoutOrder = 1
		end
		local v = label(cell, "", if P then 16 else 21, F.display, color, {
			AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2,
			TextStrokeColor3 = C.black, TextStrokeTransparency = 0.6,
		})
		v.FontFace = numFace
		return v
	end
	-- cash only, in light-bar blue (user: "remove the timer in the lobby screen": the best-chase
	-- time is gone)
	refs.cash = stat(1, icon("cash"), MK.P.blue)
	-- "+" beside the cash (user: "in lobby add a + button lext to cash"), opening the Robux CASH
	-- sheet (PanelHost.openCash); hidden where cash packs are not sold
	local plusS = math.floor(sh * 0.78)
	local function openCash()
		local ok, PH = pcall(require, script.Parent:WaitForChild("PanelHost") :: any)
		if ok and type(PH) == "table" then
			if PH.openCash then
				PH.openCash()
			elseif PH.open then
				PH.open("Cash")
			end
		end
	end
	-- styled like GARAGE / INVITE / SETTINGS (MenuKit secondary glass, silver "+"; user: "lobby +
	-- button hafter highlighted stays grey, make a ui like the others thats grey anyways"): MenuKit's
	-- own hover / press / focus states, which always return to rest (the old green UIKit button
	-- with hand-set colours stayed grey after a hover)
	local plusHolder = frame(refs.cash.Parent, { Name = "AddCashHolder", Size = UDim2.fromOffset(plusS, plusS), LayoutOrder = 3, ZIndex = 2 })
	local plus = MK.button(plusHolder, {
		name = "AddCash", kind = "secondary", size = UDim2.fromOffset(plusS, plusS), inset = 0, iconSize = plusS,
		textColor = MK.P.silver,
		drawIcon = function(parent: Instance, size: number, color: Color3): any
			local g = new("Frame", { Name = "Plus", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ZIndex = 2 }, parent)
			local len, bar = math.floor(size * 0.46), math.max(2, math.floor(size * 0.1))
			for _, sz in { UDim2.fromOffset(len, bar), UDim2.fromOffset(bar, len) } do
				local b = frame(g, { BackgroundTransparency = 0, BackgroundColor3 = color, Size = sz, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3 })
				UIKit.corner(b, "full")
			end
			return g
		end,
		onActivate = openCash,
	})
	plus.ZIndex = 3
	if (self.minT or 0) > plusS then
		-- touch: an invisible 44 px hit area BEHIND the square (taps on the square itself reach the
		-- button and get its press state); no taller than the stats row + half its gap, so it never
		-- takes taps from PLAY below
		local hit = new("TextButton", {
			Name = "AddCashHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false,
			Size = UDim2.fromOffset(self.minT, math.min(self.minT, sh + 8)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 1,
		}, plusHolder)
		hit.Activated:Connect(function()
			UIKit.sound("click")
			openCash()
		end)
	end
	local function refreshPlus()
		plusHolder.Visible = self.player:GetAttribute("PaidRandomRestricted") == false and not require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).Enabled
	end
	refreshPlus()
	table.insert(self.screenConns, self.player:GetAttributeChangedSignal("PaidRandomRestricted"):Connect(refreshPlus))
	y += sh + (if P then 10 else 14)

	local ph = self:_t(if P then 58 else 74)
	local play = MK.button(col, {
		name = "Play", kind = "primary", text = "PLAY", textSize = if P then 24 else 32, align = "left", inset = if P then 32 else 42,
		chevron = true, size = UDim2.new(1, 0, 0, ph), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_emit("play")
		end,
	})
	y += ph + (if P then 8 else 12)
	local gh = self:_t(if P then 46 else 56)
	local garage = MK.button(col, {
		name = "Garage", kind = "secondary", text = "GARAGE", textSize = if P then 14 else 17, align = "left", inset = if P then 18 else 24,
		chevron = true, size = UDim2.new(1, 0, 0, gh), pos = UDim2.fromOffset(0, y),
		drawIcon = icon("garage", function(parent, size, color)
			return UIKit.carIcon(parent, size, color)
		end),
		onActivate = function()
			self:_emit("garage")
		end,
	})
	y += gh + (if P then 8 else 12)
	local th = self:_t(if P then 44 else 52)
	local half = (W - 10) / 2
	-- the bottom row is one frame: the entrance animation slides the row, not the buttons, so the
	-- INVITE check finishing mid-slide cannot pull SETTINGS back over INVITE (the overlap bug)
	local row = frame(col, { Name = "BottomRow", Size = UDim2.fromOffset(W, th), Position = UDim2.fromOffset(0, y) })
	-- INVITE (user: "instead of shop in the lobby make it say invite ... it should popup invite friend
	-- api"): Roblox's own invite sheet. The shop stays reachable from the HUD and the garage's CRATES.
	-- Hidden (SETTINGS takes the whole row) until SocialService says this player can send invites.
	local invite = MK.button(row, {
		name = "Invite", kind = "secondary", text = "INVITE", textSize = if P then 12 else 14, size = UDim2.fromOffset(half, th), textColor = MK.P.silver,
		pos = UDim2.fromOffset(0, 0), drawIcon = function(parent: Instance, size: number, color: Color3): any
			-- the art agent's icon at 1.15x its slot, like SETTINGS' gear beside it (ShopIcons.draw)
			local id = MK.Icons.invite
			if type(id) == "string" and id ~= "" then
				local h = new("Frame", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), ZIndex = 2 }, parent)
				new("ImageLabel", {
					Name = "Image", BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit, ZIndex = 2,
					Size = UDim2.fromScale(1.15, 1.15), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				}, h)
				return h
			end
			return if okIcons then ShopIcons.draw("plus", parent, size, color) else nil
		end,
		onActivate = function()
			self:_invite()
		end,
	})
	invite.Visible = false
	local settings = MK.button(row, {
		name = "Settings", kind = "secondary", text = "SETTINGS", textSize = if P then 12 else 14, size = UDim2.fromOffset(W, th), textColor = MK.P.silver,
		pos = UDim2.fromOffset(0, 0), drawIcon = icon("settings"),
		onActivate = function()
			local ok, PH = pcall(require, script.Parent:WaitForChild("PanelHost") :: any)
			if ok and PH and PH.open then
				PH.open("Settings")
			end
		end,
	})
	y += th
	col.Size = UDim2.fromOffset(W, y)

	-- DAILY in the top-right corner (user: "daily reward needs to be an extra like top bar button
	-- ... in lobby"): gift icon + word, a pulsing red dot while today's reward is claimable
	-- (LocalPlayer attribute DailyReady, kept by PanelHost); opens PanelHost.openDaily()
	local dh = self:_t(if P then 40 else 46)
	-- tablets: right under Roblox's leaderboard at its fullest (UI:listCovers / listBottom; 2026-11-01, user: "for
	-- ipad, instead of putting daily reward on left side of leaderboard. Make it so its on right side of screen
	-- likke before just placed right under the leaderboard"), placed again below if the list goes on / off
	local dailyRight, dailyTop = if P then 12 else 24, if P then 10 else 20
	local function dailyY(): number
		-- (+10: the pulsing red dot reaches past the button's top edge)
		return if self:listCovers() then math.ceil(self:listBottom()) + 10 else dailyTop
	end
	local dailyAt = dailyY()
	local daily = MK.button(self.screen, {
		name = "Daily", kind = "secondary", text = "DAILY", textSize = if P then 12 else 14, size = UDim2.fromOffset(if P then 116 else 140, dh),
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -dailyRight, 0, dailyAt), textColor = MK.P.white,
		drawIcon = icon("daily"),
		onActivate = function()
			local ok, PH = pcall(require, script.Parent:WaitForChild("PanelHost") :: any)
			if ok and PH then
				if PH.openDaily then
					PH.openDaily()
				elseif PH.open then
					PH.open("Daily")
				end
			end
		end,
	})
	local dot = frame(daily, {
		Name = "Dot", BackgroundTransparency = 0, BackgroundColor3 = MK.P.red, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(if P then 12 else 14, if P then 12 else 14), ZIndex = 4, Visible = false,
	})
	UIKit.corner(dot, "full")
	UIKit.stroke(dot, C.black, 1.5, 0.2)
	local dotScale = new("UIScale", nil, dot)
	local function refreshDot()
		dot.Visible = self.player:GetAttribute("DailyReady") == true
	end
	refreshDot()
	table.insert(self.screenConns, self.player:GetAttributeChangedSignal("DailyReady"):Connect(refreshDot))
	local dailyCheck = 0
	self:_anim("dailyDot", function(t: number)
		if dot.Visible then
			dotScale.Scale = 1 + 0.22 * (0.5 + 0.5 * math.sin(t * 5))
		end
		if t - dailyCheck >= 0.5 then -- (twice a second: listBottom reads the screen's layout)
			dailyCheck = t
			local y = dailyY()
			if y ~= dailyAt and daily.Parent then
				dailyAt = y
				daily.Position = UDim2.new(1, -dailyRight, 0, y)
			end
		end
		-- console: when a PanelHost panel (SETTINGS, DAILY, the auto daily popup) closes, the
		-- gamepad selection is cleared; put it back on the menu so nothing needs a mouse
		if self.input == "Gamepad" and not self.modal and self.mode == "Title" then
			local sel = GuiService.SelectedObject
			if not sel or not sel.Parent or not sel.Visible then
				self:_focusDefault()
			end
		end
		return nil
	end)
	play.NextSelectionRight = daily
	daily.NextSelectionLeft, daily.NextSelectionDown = play, play
	-- (no A glyph on PLAY since 2026-10-25, user: "its a menu so we dont need that, it doesnt work
	-- when player isnt highlighting it anyways": A presses whatever is highlighted)
	UIKit.linkV({ play, garage, settings })
	settings.NextSelectionUp = garage
	invite.NextSelectionUp = garage
	-- the row: INVITE | SETTINGS when invites are possible here, else SETTINGS alone, full width
	plus.NextSelectionDown, plus.NextSelectionRight = play, daily
	local function linkPlus()
		play.NextSelectionUp = if plusHolder.Visible then plus else nil
	end
	linkPlus()
	table.insert(self.screenConns, plusHolder:GetPropertyChangedSignal("Visible"):Connect(linkPlus))
	local function layoutInvite(can: boolean)
		if not invite.Parent then
			return
		end
		invite.Visible = can
		settings.Size = UDim2.fromOffset(if can then half else W, th)
		settings.Position = UDim2.fromOffset(if can then half + 10 else 0, 0)
		if can then
			UIKit.linkH({ invite, settings })
			garage.NextSelectionDown = invite
		else
			settings.NextSelectionLeft = nil
			garage.NextSelectionDown = settings
		end
	end
	layoutInvite(self.canInvite == true)
	task.spawn(function()
		local can = self:_canInvite()
		layoutInvite(can)
	end)
	self.titleRefs = refs
	self.defaultButton = play
	self:_titleProfile()
	if not again then
		local items = col:GetChildren()
		table.sort(items, function(a: any, b: any)
			return a.Position.Y.Offset < b.Position.Y.Offset
		end)
		MK.enter(items)
	end
	self:_focusDefault()
end

-- Invites (lobby INVITE): SocialService:CanSendGameInviteAsync, checked each time the menu opens
-- (cached in self.canInvite for the next build); the press opens Roblox's own invite sheet.
function UI:_canInvite(): boolean
	local SocialService = game:GetService("SocialService")
	local ok, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(self.player)
	end)
	self.canInvite = ok and can == true
	print(string.format("[UI] invite: CanSendGameInviteAsync ok=%s can=%s", tostring(ok), tostring(can)))
	return self.canInvite
end

function UI:_invite()
	local SocialService = game:GetService("SocialService")
	if not self:_canInvite() then
		return
	end
	local ok, err = pcall(function()
		SocialService:PromptGameInvite(self.player)
	end)
	print(string.format("[UI] invite: PromptGameInvite ok=%s %s", tostring(ok), if ok then "" else tostring(err)))
end

function UI:_titleProfile()
	local refs = self.titleRefs
	if not refs then
		return
	end
	local p = self.profile
	refs.cash.Text = UIKit.commas(p.cash) -- the bill icon sits beside it (no "$")
	if refs.best then
		refs.best.Text = UIKit.time(p.longestChase)
	end
end

-- Settings: camera mode and music volume --------------------------------------------------
function UI:_setting(key: string, value: any)
	local s = self.profile.settings
	if type(s) ~= "table" then
		s = {}
		self.profile.settings = s
	end
	s[key] = value
	pcall(Net.send, "SettingSet", key, value)
	self:_emit("settings", key, value)
end

function UI:_showSettings()
	local selName
	local sel = self:_selectedInGui()
	if self.mode == "Settings" and sel then
		selName = sel.Name
	end
	self:_clear("Settings")
	self.scrim.Visible = true
	local P = self.phone
	local col, W = self:_column()
	local settings = if type(self.profile.settings) == "table" then self.profile.settings else {}
	local y = 0
	label(col, "SETTINGS", if P then 22 else 32, F.display, C.silver, { Size = UDim2.new(1, 0, 0, if P then 30 else 42), Position = UDim2.fromOffset(0, y) })
	y += if P then 36 else 50
	frame(col, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(if P then 40 else 56, if P then 3 else 4), Position = UDim2.fromOffset(0, y) })
	y += if P then 14 else 22
	local rowH = self:_t(if P then 42 else 48)
	local half = (W - 10) / 2

	label(col, "CAMERA", if P then 10 else 11, F.label, C.muted, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, y) })
	y += 18
	local cam = settings.camera or "Third"
	local third = UIKit.button(col, {
		name = "CamThird", text = "THIRD", style = if cam == "Third" then "on" else "ghost", textSize = if P then 12 else 13,
		size = UDim2.fromOffset(half, rowH), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_setting("camera", "Third")
			self:_showSettings()
		end,
	})
	local first = UIKit.button(col, {
		name = "CamFirst", text = "FIRST", style = if cam == "First" then "on" else "ghost", textSize = if P then 12 else 13,
		size = UDim2.fromOffset(half, rowH), pos = UDim2.fromOffset(half + 10, y),
		onActivate = function()
			self:_setting("camera", "First")
			self:_showSettings()
		end,
	})
	y += rowH + (if P then 12 else 18)

	label(col, "MUSIC", if P then 10 else 11, F.label, C.muted, { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, y) })
	y += 18
	local vol = math.clamp(num(if settings.radioVolume == nil then Config.RadioVolume else settings.radioVolume), 0, 1)
	if settings.musicOn == false then
		vol = 0
	end
	local steps = math.floor(vol * 5 + 0.5)
	local function setSteps(n: number)
		n = math.clamp(n, 0, 5)
		self:_setting("radioVolume", n / 5)
		self:_setting("musicOn", n > 0)
		self:_showSettings()
	end
	local minus = UIKit.button(col, {
		name = "VolDown", style = "ghost", size = UDim2.fromOffset(rowH, rowH), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			setSteps(steps - 1)
		end,
	})
	frame(minus, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(14, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }):SetAttribute("Icon", true)
	local plus = UIKit.button(col, {
		name = "VolUp", style = "ghost", size = UDim2.fromOffset(rowH, rowH), anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, y),
		onActivate = function()
			setSteps(steps + 1)
		end,
	})
	frame(plus, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(14, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }):SetAttribute("Icon", true)
	frame(plus, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(2, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }):SetAttribute("Icon", true)
	local pips = frame(col, { Size = UDim2.new(1, -(rowH + 12) * 2, 0, rowH), Position = UDim2.fromOffset(rowH + 12, y) })
	list(pips, "x", 6, Enum.HorizontalAlignment.Center)
	for i = 1, 5 do
		local pip = frame(pips, {
			BackgroundTransparency = if i <= steps then 0 else 1, BackgroundColor3 = C.cyan,
			Size = UDim2.fromOffset(if P then 22 else 30, 8), LayoutOrder = i,
		})
		corner(pip, 2)
		if i > steps then
			stroke(pip, C.hair)
		end
	end
	y += rowH + (if P then 16 else 24)

	local back = UIKit.button(col, {
		name = "Back", text = "BACK", style = "secondary", textSize = if P then 13 else 15, align = UIKit.LEFT, inset = if P then 30 else 36,
		size = UDim2.new(1, 0, 0, self:_t(if P then 44 else 52)), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_showTitle()
		end,
	})
	UIKit.chevron(back, "left", if P then 14 else 16, 2, C.silver, UDim2.new(0, if P then 16 else 20, 0.5, 0))
	y += back.Size.Y.Offset
	col.Size = UDim2.fromOffset(W, y)

	UIKit.linkH({ third, first })
	UIKit.linkH({ minus, plus })
	third.NextSelectionDown, first.NextSelectionDown = minus, plus
	minus.NextSelectionUp, plus.NextSelectionUp = third, first
	minus.NextSelectionDown, plus.NextSelectionDown = back, back
	back.NextSelectionUp = minus
	self.defaultButton = third
	if selName and self.input == "Gamepad" then
		local found = col:FindFirstChild(selName, true)
		if found then
			pcall(function()
				GuiService.SelectedObject = found
			end)
			return
		end
	end
	self:_focusDefault()
end

-- Garage --------------------------------------------------------------------------------
function UI:_showGarage(fresh: boolean)
	if self.mode == "Garage" and self.garage and fresh then
		self.garage:setProfile(self.profile)
		return
	end
	local keep = if self.garage then self.garage:state() else nil
	self:_clear("Garage")
	self.scrim.Visible = true
	local Garage = require(script.Parent:WaitForChild("Garage"))
	self.garage = Garage.new(self, fresh, keep)
end

-- HUD -----------------------------------------------------------------------------------
function UI:_showHUD()
	self:_clear("HUD")
	local Hud = require(script.Parent:WaitForChild("Hud"))
	self.hud = Hud.new(self)
end

-- Intro ---------------------------------------------------------------------------------
function UI:_skip()
	if self.mode ~= "Intro" or self.skipSent then
		return
	end
	self.skipSent = true
	self:_emit("skip")
end

function UI:_showIntro(fresh: boolean)
	self:_clear("Intro")
	if fresh then
		self.skipSent = false
		self:_letterbox(true)
	else
		self:_letterbox(true, true)
	end
	local P = self.phone
	local h = self:_t(if P then 36 else 42)
	local curH = h -- PC / tablets: a step smaller when Roblox's top-bar band is shorter (place)
	local cornerPos = UDim2.new(1, -(if P then 14 else 24), 0, if P then 10 else 16)
	local skip = UIKit.button(self.screen, {
		name = "Skip", style = "ghost", size = UDim2.fromOffset(120, h), radius = h // 2,
		anchor = Vector2.new(1, 0), pos = cornerPos,
		onActivate = function()
			self:_skip()
		end,
	})
	local content = frame(skip, { Name = "Content", Size = UDim2.fromScale(1, 1) })
	list(content, "x", 8, Enum.HorizontalAlignment.Center)
	local glyph = self:_glyphSlot(content, "skip", if P then 20 else 24, { LayoutOrder = 1 })
	label(content, "SKIP", if P then 12 else 13, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local function fit()
		if not skip.Parent then
			return
		end
		local w = 36 + (if P then 40 else 46)
		if glyph.Visible then
			w += glyph.AbsoluteSize.X / math.max(0.01, self.scale) + 8
		end
		skip.Size = UDim2.fromOffset(math.max(w, curH), curH)
	end
	task.defer(fit)
	-- PC and tablets (2026-10-28, user: "put skip cutscene and skip tutorial at that level for
	-- leaderboard devices so tablet and pc", "we still need to make sure its not within the
	-- leaderboard", then "keep it on right side"): in the top-right corner, raised up level with the
	-- HUD's top button row into Roblox's top-bar band, and never lower than 2 px under the band's
	-- bottom edge: Roblox's leaderboard starts 4 px under it, so it never covers SKIP. Where the row
	-- reaches below the band (big screens) SKIP stays in the band, a step smaller if the band is
	-- shorter than the button. Where Roblox has buttons at the band's right end, at the row's level
	-- LIST_CLEAR px from the right edge instead (clear of the leaderboard). Phones and consoles keep the
	-- corner under the top bar. Worked out again twice a second (window resizes, the top bar).
	local function place()
		if not skip.Parent then
			return
		end
		local pos, hh = cornerPos, h
		if self:listDevice() then
			local s = math.max(0.01, self.scale or 1)
			local rowY, rowH, inBand = self:topRowLevel()
			if inBand then
				-- self.screen starts at the band's bottom edge: the band is -insetY .. 0 px above it
				local okI, inset = pcall(function()
					return GuiService:GetGuiInset()
				end)
				local insetY = if okI and typeof(inset) == "Vector2" then inset.Y else 0
				hh = math.min(h, math.floor(insetY / s))
				local y = math.clamp(rowY + (rowH - hh) / 2, (2 - insetY) / s, 2 / s - hh)
				pos = UDim2.new(cornerPos.X.Scale, cornerPos.X.Offset, 0, math.floor(y))
			else
				pos = UDim2.new(1, -math.ceil(self.LIST_CLEAR / s), 0, rowY + (rowH - h) // 2)
			end
		end
		self:_put(skip, "Position", pos)
		if hh ~= curH then
			curH = hh
			fit()
		end
	end
	place()
	local placedAt = os.clock()
	self:_anim("introSkip", function(t: number)
		if t - placedAt >= 0.5 then
			placedAt = t
			place()
		end
		return skip.Parent ~= nil
	end)
	self.introRefs = { skip = skip, fit = fit }
	self.defaultButton = skip
	self:_focusDefault()
end

return UI
