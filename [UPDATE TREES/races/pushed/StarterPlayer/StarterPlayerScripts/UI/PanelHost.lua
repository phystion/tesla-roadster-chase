--!strict
-- PanelHost: the HUD's SHOP / QUESTS / DAILY / SETTINGS buttons and the panels they open, on
-- top of the world (no menu screen: user, 2026-10-20 "no menu anymore").
--   * Mounts a small icon cluster into the HUD left of the minimap (desktop: one row; phone:
--     a 2 x 2 block, clear of the top-centre "being caught" bar) and re-mounts whenever the
--     HUD is rebuilt, like DayNightBadge, so Hud.lua needs no hook. QUESTS and DAILY get a red
--     dot when something can be claimed. SHOP also opens during a chase (2026-10-24); the server
--     keeps the chase's fine out of what can be spent.
--   * Panels: Shop = Garage.lua (the same panel as the in-world upgrade shop; a pick shows only in
--     its own car view, UI/ItemVisual: since 2026-10-28 it no longer sets your real car's look
--     attributes, user: "Clicking on it while driving you equip the engine which you shouldnt be
--     able to. Same goes with rest of items"), Quests, Daily, Settings.
--     A dim backdrop (its own ScreenGui, ScreenInsets None, so phones shade edge to edge)
--     closes on tap; X / BACK / gamepad B close too.
--   * Gamepad: D-pad down or Select (Xbox View; a PlayStation pad's Share on PC: Roblox has no
--     touchpad input) turns on Roblox's gamepad virtual cursor over the HUD (since 2026-10-27; it
--     starts on SHOP): the left stick moves it, A clicks like a mouse (the HUD buttons and the
--     panels they open), the right stick scrolls, B (no panel open) or the same key turn it off.
--     Before it a custom focus (focusCluster, below) marked the buttons with a 3 px silver outline
--     the user never saw; it stays only for the Studio hook debugFocus.
--     In a panel A presses the selected button (sunk above DriveController's A = FLY), B / Y
--     close, LB / RB switch shop tabs. UIController ignores HUD keys while a panel is open (UI.modal).
-- API: PanelHost.open(name) / PanelHost.close() / PanelHost.current() -> name?
--      PanelHost.shell(ui, opts) -> { panel, body, close }   shared frame for the panels
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local GamepadService = game:GetService("GamepadService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local Config = require(UIKit.Shared:WaitForChild("Config"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.new
local num = UIKit.num

local PanelHost = {}

local player = Players.LocalPlayer
local UI: any = nil
local built = false
local dimGui: ScreenGui, panelGui: ScreenGui, root: Frame, scale: UIScale, dim: TextButton
local adapter: any = nil
local openName: string? = nil
local openPanel: any = nil
local builtFor = ""
local actions: { [Instance]: () -> () } = {}
local lastFire: { [Instance]: number } = {}
local cluster: any = nil -- { root, hud, buttons = {name = button}, dots = {} }
local clusterFocus = 0

-- 2026-10-21 (user: "lets make it only the shop, flag and settings, remove gift and 3 lines";
-- then "add daily reward in lobby only. it should still apply, just make it auto popup when
-- player returns"): the HUD column is SHOP / QUESTS / SETTINGS; DAILY exists only in the main
-- menu: it pops up by itself over the menu each time you arrive there (join, back from the
-- world or the garage) while today's reward is unclaimed (autoDaily below). Same rewards and
-- streak (ProgressionService). Then "initially it shouldnt be first popup": never on the first
-- arrival after joining, only on returns; the lobby's top-bar DAILY button (menu agent) uses
-- PanelHost.openDaily() and PanelHost.dailyReady() / the LocalPlayer attribute DailyReady
-- (true while today's reward can be claimed) for its dot.
local ORDER = { "Shop", "Quests", "Settings" }
local AUTO_DAILY_DELAY = 1.2 -- seconds on the menu (after the loading screen) before it pops up
-- Players in the Direct arm of the join-flow A/B test (Shared/IntroTest, 2026-10-28) have no menu: it pops up
-- once per visit in the world, as soon as the loading screen is gone and they are free there (tutorial done,
-- no chase or arrest, no panel open, on foot or nearly stopped); their DAILY button sits under the minimap
-- (UI/DailyButton). 2026-10-29 (user: "everything needs to load when the loading screen is done. that
-- includes daily reward too", then "Yes, right away"): it waited 20 s; after a tutorial it still waits
-- DIRECT_DAILY_AFTER_TUTORIAL s, so it doesn't land on the tutorial's last moments
local DIRECT_DAILY_AFTER = 0
local DIRECT_DAILY_AFTER_TUTORIAL = 3
local ICON = { Shop = "shop", Quests = "quests", Daily = "daily", Settings = "settings" }
local MODULE = { Quests = "QuestsPanel", Daily = "DailyPanel", Settings = "SettingsPanel", Cash = "CashPanel", Free = "FreeRewardPanel", Races = "RacesPanel" } -- Cash: the cash bar's "+"; Free: the CASH sheet's FREE REWARD;
-- Races: the HUD's RACES button (UI/RacesPanel, races local copy 2026-11-06)

-- Buttons register here so gamepad A can press them while DriveController owns A (FLY).
-- register connects the button's Activated itself (create it without onActivate): every
-- press, ours or the engine's, goes through one debounce, so it is always one press.
local function register(btn: any, fn: () -> ())
	local function fire()
		local now = os.clock()
		if now - (lastFire[btn] or 0) < 0.25 or btn:GetAttribute("Disabled") then
			return
		end
		lastFire[btn] = now
		fn()
	end
	actions[btn] = fire
	btn.Activated:Connect(fire)
	btn.Destroying:Connect(function()
		actions[btn] = nil
		lastFire[btn] = nil
	end)
end

-- UIKit.button whose press goes through register (gamepad A + debounce) when the ui has it.
function PanelHost.button(ui: any, parent: Instance, o: any): any
	local fn = o.onActivate
	if fn and ui.register then
		local o2 = table.clone(o)
		o2.onActivate = nil
		local b = UIKit.button(parent, o2)
		ui.register(b, fn)
		return b
	end
	return UIKit.button(parent, o)
end

-- A pick in the shop (Garage "preview"): only the shop's own car view shows it (UI/ItemVisual: its
-- display loops and engine sound follow the picked item). Your real car keeps what you own: until
-- 2026-10-28 this set its look attributes locally, so a picked engine also changed the engine sound
-- you drove with, until you clicked off it.
local function preview(cat: string?, id: string?, _setKey: string?)
	pcall(function()
		(require(script.Parent:WaitForChild("ItemVisual")) :: any).setPicked(cat, id)
	end)
end

-- A click on a card whose engine sounds in the shop (Garage "engineRev"): one rev from the shop's view.
local function engineRev(engine: string?)
	if engine then
		pcall(function()
			(require(script.Parent:WaitForChild("ItemVisual")) :: any).revEngine(engine)
		end)
	end
end

local function sinkHandler(_, state: Enum.UserInputState, input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonA and GamepadService.GamepadCursorEnabled then
		return Enum.ContextActionResult.Pass -- the virtual cursor's click
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.ButtonA then
		local sel = GuiService.SelectedObject
		local fn = sel and actions[sel]
		if fn then
			fn()
		end
	elseif kc == Enum.KeyCode.ButtonY then
		PanelHost.close()
	elseif openPanel then
		if openPanel.onKey then
			openPanel:onKey(kc)
		elseif kc == Enum.KeyCode.ButtonB then
			PanelHost.close()
		end
	end
	return Enum.ContextActionResult.Sink
end

local function focusDefault()
	if UI.input ~= "Gamepad" or not adapter or GamepadService.GamepadCursorEnabled then
		return -- (the virtual cursor clicks like a mouse: no gamepad selection under it)
	end
	local b = adapter.defaultButton
	if b and b.Parent and b:IsDescendantOf(panelGui) and b.Visible then
		pcall(function()
			GuiService.SelectedObject = b
		end)
	end
end

local function build()
	if built then
		return
	end
	built = true
	-- the player's live Robux prices start loading with the first panel host (the menu can open the
	-- CASH sheet before the HUD exists)
	pcall(function()
		require(script.Parent:WaitForChild("RobuxPrices") :: any).load()
	end)
	local playerGui = player:WaitForChild("PlayerGui")
	dimGui = new("ScreenGui", { Name = "RoadsterPanelDim", ResetOnSpawn = false, DisplayOrder = 52, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = true })
	dimGui.IgnoreGuiInset = true
	dimGui.ScreenInsets = Enum.ScreenInsets.None
	dim = new("TextButton", {
		Name = "Dim", Text = "", AutoButtonColor = false, BorderSizePixel = 0, Selectable = false, Modal = true,
		BackgroundColor3 = C.black, BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), Visible = false,
	}, dimGui)
	dim.Activated:Connect(function()
		PanelHost.close()
	end)
	dimGui.Parent = playerGui
	panelGui = new("ScreenGui", { Name = "RoadsterPanels", ResetOnSpawn = false, DisplayOrder = 53, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	panelGui.IgnoreGuiInset = false
	panelGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	root = frame(panelGui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	scale = new("UIScale", nil, root)
	panelGui.Parent = playerGui
	adapter = setmetatable({
		screen = root,
		root = root,
		shopOverlay = true, -- (UIController.overlay is a Frame: a different name)
		register = register,
		_emit = function(_, name: string, ...: any)
			if name == "back" then
				PanelHost.close()
			elseif name == "preview" then
				preview(...)
			elseif name == "engineRev" then
				engineRev(...)
			end
		end,
		_selectedInGui = function(_)
			local sel = GuiService.SelectedObject
			return if sel and sel:IsDescendantOf(panelGui) then sel else nil
		end,
	}, { __index = UI })
end

local function fit()
	local s = num(UI.scale)
	if s <= 0 then
		s = 1
	end
	scale.Scale = s
	local abs = panelGui.AbsoluteSize
	root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
end

function PanelHost.current(): string?
	return openName
end

-- The open panel object (its `shell.panel` / `root` is the GuiObject), or nil (tutorial agent).
function PanelHost.panel(): any
	return openPanel
end

function PanelHost.close()
	if not openPanel then
		return
	end
	local p = openPanel
	openPanel, openName = nil, nil
	pcall(function()
		p:destroy()
	end)
	preview(nil, nil) -- nothing picked any more
	dim.Visible = false
	UI.modal = false
	ContextActionService:UnbindAction("RoadsterPanelSink")
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(panelGui) then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
end

function PanelHost.open(name: string)
	build()
	-- (2026-10-24, user: "when player presses shop let them during poliece chase": the shop opens
	-- in a chase too; the chase keeps running behind it, and the server keeps the chase's fine
	-- out of what can be spent, GarageService / ShopService)
	if openName == name then
		PanelHost.close()
		return
	end
	PanelHost.close()
	fit()
	adapter.defaultButton = nil
	local ok, panel = pcall(function()
		if name == "Shop" then
			local Garage = require(script.Parent:WaitForChild("Garage"))
			return Garage.new(adapter, true, nil)
		end
		local mod = require(script.Parent:WaitForChild(MODULE[name]))
		return mod.new(adapter)
	end)
	if not ok or not panel then
		warn("[PanelHost] open", name, panel)
		return
	end
	openPanel, openName = panel, name
	builtFor = tostring(UI.phone) .. ":" .. tostring(UI.minT)
	dim.Visible = true
	UI.modal = true
	local keys = { Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY }
	if panel.onKey and name == "Settings" then
		-- the SOUND bar takes D-pad left / right (up / down still move the selection)
		table.insert(keys, Enum.KeyCode.DPadLeft)
		table.insert(keys, Enum.KeyCode.DPadRight)
	end
	ContextActionService:BindActionAtPriority("RoadsterPanelSink", sinkHandler, false, Enum.ContextActionPriority.High.Value + 60, table.unpack(keys))
	focusDefault()
end

-- Shared panel frame for Quests / Daily / Settings: centred, title row with an icon and X.
-- opts = { name, icon, w, h }. Returns { panel, body, close, W, pd }.
function PanelHost.shell(ui: any, opts: any): any
	local P = ui.phone
	local W = opts.w or (if P then 420 else 520)
	local H = opts.h or (if P then 360 else 560)
	local maxH = ui.root.Size.Y.Offset - (if P then 16 else 60)
	if maxH > 100 then
		H = math.min(H, maxH)
	end
	local pd = if P then 10 else 18
	local panel = frame(ui.screen, {
		Name = opts.name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(W, H), BackgroundTransparency = 0.06, BackgroundColor3 = C.panel,
	})
	corner(panel, 14)
	stroke(panel, C.hair, 1, 0.2)
	local hh = ui:_t(if P then 36 else 42)
	local ic = ShopIcons.draw(opts.icon, panel, if P then 22 else 26, C.silver, UDim2.fromOffset(pd + hh / 2, pd + hh / 2))
	local _ = ic
	if opts.title then
		label(panel, opts.title, if P then 15 else 19, F.display, C.silver, { Size = UDim2.fromOffset(240, hh), Position = UDim2.fromOffset(pd + hh + 4, pd) })
	end
	-- tablets: the X keeps left of Roblox's leaderboard (UI:listCovers / listCut; 2026-11-01, user: "move x button
	-- too for cash ui so leaderboard doesnt cover it on tablet only"): only on the panels wide enough to reach it
	local closeRight = pd
	local rootW = ui.root.Size.X.Offset
	if rootW > 100 and ui.listCovers and ui:listCovers() then
		closeRight = math.max(pd, math.ceil(ui:listCut() - (rootW - W) / 2))
	end
	local close = PanelHost.button(ui, panel, {
		name = "Close", style = "ghost", size = UDim2.fromOffset(hh, hh), radius = hh // 2,
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -closeRight, 0, pd),
		onActivate = function()
			PanelHost.close()
		end,
	})
	UIKit.cross(close, math.floor(hh * 0.4), 2, C.silver)
	UIKit.style(close)
	close:SetAttribute("Sfx", "back")
	local bodyY = pd + hh + (if P then 8 else 14)
	local body = new("ScrollingFrame", {
		Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
		Position = UDim2.fromOffset(pd, bodyY), Size = UDim2.new(1, -pd * 2, 1, -(bodyY + pd)),
		CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = C.hair,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.Always,
	}, panel)
	return {
		panel = panel, body = body, close = close, W = W - pd * 2 - 8, pd = pd,
		button = function(parent: Instance, o: any): any
			return PanelHost.button(ui, parent, o)
		end,
	}
end

-- Claimable flags for the badges --------------------------------------------------------------
-- The server's UTC day (ProgressionService publishes it as the player attribute ProgressDay).
function PanelHost.today(): number
	local d = player:GetAttribute("ProgressDay")
	return if type(d) == "number" then d else ProgressConfig.dayOf(workspace:GetServerTimeNow())
end
local today = PanelHost.today

function PanelHost.questsClaimable(profile: any): boolean
	local inv = type(profile) == "table" and profile.invite
	if type(inv) == "table" and inv.sent == true and inv.claimed ~= true then
		return true -- (the Invite a friend row, shown under whichever list is on)
	end
	local starter = ProgressConfig.starterView(profile)
	if #starter > 0 then
		-- the starter missions come first: only they can be claimed until they are done
		for _, e in starter do
			if ProgressConfig.starterProgress(profile, e.def.id) >= e.def.target then
				return true
			end
		end
		return false
	end
	local q = type(profile) == "table" and profile.quests
	if type(q) == "table" and type(q.list) == "table" then
		for _, e in q.list do
			if not e.claimed and num(e.progress) >= num(e.target) then
				return true
			end
		end
	end
	local step = ProgressConfig.Career[num(profile and profile.career)]
	return step ~= nil and num(profile and profile.careerProg) >= step.target
end

function PanelHost.dailyClaimable(profile: any): boolean
	local _, can = ProgressConfig.dailyState(type(profile) == "table" and profile.daily or nil, today())
	return can
end

-- HUD cluster ---------------------------------------------------------------------------------
local function findHud(): (Instance?, Frame?)
	local hud = UI and UI.hud
	local r = hud and hud.root
	if not r or not r.Parent then
		return nil, nil
	end
	local mm = r:FindFirstChild("Minimap")
	return r, if mm and mm:IsA("Frame") then mm else nil
end

-- The HUD's side column owns the four buttons (Hud.buildLeft, 2026-10-21); PanelHost adds the
-- claim dots and the gamepad focus, and opens the panels. extra = the rest of the HUD for the
-- focus, in order: { btn = GuiObject (or get = () -> GuiObject?), press = () -> (), ring = bool? }.
function PanelHost.adopt(hudRoot: Instance, buttons: { [string]: any }, extra: { any }?)
	local out = { hud = hudRoot, buttons = {}, dots = {}, items = {} }
	for i, name in ORDER do
		local b = buttons[name]
		if not b then
			return
		end
		local bh = b.Size.Y.Offset
		local dot = UIKit.circle(b, math.max(10, math.floor(bh * 0.28)), { BackgroundTransparency = 0, BackgroundColor3 = C.red, Visible = false, ZIndex = 4 })
		dot.Name = "Dot"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.new(1, -3, 0, 3)
		stroke(dot, C.charcoal, 1.5)
		out.buttons[name], out.dots[name] = b, { dot = dot, scale = new("UIScale", nil, dot) }
		out.items[i] = {
			btn = b,
			press = function()
				PanelHost.open(name)
			end,
		}
	end
	-- then the rest of the HUD (Hud passes it: the top row, the CAR button, ENTER, the cash "+")
	for _, it in extra or {} do
		table.insert(out.items, it)
	end
	cluster = out
end

-- Robux offers (user: "ADD all robux buttons and all moments where it needs to pop up"):
--   PanelHost.offerCash({ need = number?, product = productKey?, auto = boolean?, reason = string? })
-- opens the CASH sheet as an offer: title "NOT ENOUGH CASH" (or "TOP UP"), the shortfall, the
-- packs that cover it highlighted, plus the item's own Robux product when one exists. `auto`
-- offers (the game opening it by itself) keep a per-session cooldown; nothing opens one now (the
-- top-up after a big busted fine was removed 2026-10-29, user: "stop adding top up popup when
-- getting caught by police").
-- A player's own BUY without the cash (`need`, not `auto`; 2026-10-27, user: "when a player
-- clicks on the cash button to purchase an item and they dont have enough money, the according
-- cash robux purchase should pop up for the player") skips the sheet: Roblox's purchase prompt
-- for that shortfall's pack (packFor) pops up over the shop, which stays open. Where cash packs
-- are not sold it is the sheet as before (the item's own Robux card, when it has one).
local AUTO_OFFER_GAP = 300 -- seconds between automatic offers in a session
local lastAutoOffer = -math.huge

-- The cash pack for a shortfall: the smallest on sale here that covers it, else the biggest.
-- nil where cash packs are not sold (PaidRandomRestricted) or none has its product id yet.
function PanelHost.packFor(need: number): string?
	if player:GetAttribute("PaidRandomRestricted") ~= false then
		return nil
	end
	local best, biggest = nil, nil
	for _, key in ProgressConfig.ProductOrder do
		local p = ProgressConfig.Products[key]
		if p and p.cash and p.id > 0 and not p.retired then
			if p.cash >= need and (not best or p.cash < ProgressConfig.Products[best].cash) then
				best = key
			end
			if not biggest or p.cash > ProgressConfig.Products[biggest].cash then
				biggest = key
			end
		end
	end
	return best or biggest
end

function PanelHost.offerCash(opts: any?): boolean
	build()
	opts = type(opts) == "table" and opts or {}
	if opts.auto then
		if os.clock() - lastAutoOffer < AUTO_OFFER_GAP or openPanel then
			return false
		end
		lastAutoOffer = os.clock()
	elseif type(opts.need) == "number" and opts.need > 0 then
		local key = PanelHost.packFor(opts.need)
		local okG, Garage = pcall(function()
			return require(script.Parent:WaitForChild("Garage")) :: any
		end)
		if key and okG and type(Garage) == "table" and Garage.promptProduct then
			Garage.promptProduct(key)
			return true
		end
	end
	if player:GetAttribute("PaidRandomRestricted") ~= false and not opts.product then
		return false -- no cash packs where they are not sold, and no item to offer
	end
	adapter.cashOffer = opts
	if openName == "Cash" then
		PanelHost.close()
	end
	PanelHost.open("Cash")
	adapter.cashOffer = nil
	return openName == "Cash"
end

-- The CASH sheet (the Robux cash packs + FREE REWARD) as a plain open: the HUD cash bar's "+" and
-- the shop / garage cash box (menu agent: user "in shop clicking on the cash ui should bring up
-- robux cash shop"). Not an offer: no "NOT ENOUGH CASH" title, no cooldown.
function PanelHost.openCash()
	build()
	if openName ~= "Cash" then
		PanelHost.open("Cash")
	end
end

-- The lobby's FREE REWARD button (menu agent, next to DAILY at the top-right): opens the FREE
-- REWARD popup (UI/FreeRewardPanel). freeRewardOpen() = not yet claimed (hide the button once false).
function PanelHost.openFree()
	build()
	if openName ~= "Free" then
		PanelHost.open("Free")
	end
end
function PanelHost.freeRewardOpen(): boolean
	local fr = UI and type(UI.profile) == "table" and UI.profile.freeReward
	return ProgressConfig.FreeReward ~= nil and not (type(fr) == "table" and fr.claimed == true)
end

-- The lobby's DAILY button (menu agent): open the daily panel / is a reward waiting?
function PanelHost.openDaily()
	PanelHost.open("Daily")
end
function PanelHost.dailyReady(): boolean
	return UI ~= nil and PanelHost.dailyClaimable(UI.profile)
end

-- Opens the shop on a tab ("Robux" from the cash bar's +).
function PanelHost.openShop(tab: string?)
	build()
	if openName == "Shop" and openPanel and openPanel.selectTab then
		openPanel:selectTab(tab or "Tune")
		return
	end
	adapter.garageTab = tab
	PanelHost.open("Shop")
end

-- The controller focus over the HUD (D-pad down or Select = PS touchpad / Xbox View in the world;
-- 2026-10-26, user: "make d pad down a ui, and then, make the poliece button a different
-- keybind", then "make the touchpad / View button open the HUD too"): every HUD button on screen,
-- the SHOP / QUESTS / SETTINGS column first, then what Hud passes to adopt (POLICE, RADIO, EXIT,
-- CAMERA, the CAR button, ENTER, the cash "+"). The D-pad moves to the nearest button in that
-- direction, A presses it, B / L3 / Select leave. UIKit buttons show it with their Selected stroke; the ones
-- with a look of their own (ring = true: the green "+", CALL CAR's core) get a ring round them.
local function itemButton(it: any): GuiObject?
	local b = if it.get then it.get() else it.btn
	return if typeof(b) == "Instance" and b:IsA("GuiObject") then b else nil
end

-- shown on screen: it and every ancestor Visible, not inside the HIDE HUD ghost group, its ScreenGui on
local function onScreen(b: GuiObject): boolean
	if b.AbsoluteSize.X < 2 then
		return false
	end
	local node: Instance? = b
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and (not node.Visible or (node:IsA("CanvasGroup") and node.GroupTransparency > 0.95)) then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: LayerCollector).Enabled
end

local function ring(b: GuiObject, on: boolean)
	local r = b:FindFirstChild("PadFocus") :: GuiObject?
	if not r and on then
		local f = frame(b, {
			Name = "PadFocus", Size = UDim2.new(1, 10, 1, 10), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6,
		})
		local c = b:FindFirstChildOfClass("UICorner")
		corner(f, if c and c.CornerRadius.Scale > 0 then "full" else (if c then c.CornerRadius.Offset + 5 else 8))
		stroke(f, C.silver, 3)
		r = f
	end
	if r then
		r.Visible = on
	end
end

local function mark(it: any, on: boolean)
	local b = itemButton(it)
	if not b then
		return
	end
	if it.ring then
		ring(b, on)
	elseif b:GetAttribute("Selected") ~= on then
		b:SetAttribute("Selected", on)
		UIKit.style(b)
	end
end

local function setFocus(i: number)
	clusterFocus = i
	if not cluster then
		return
	end
	for j, it in cluster.items do
		mark(it, j == i)
	end
end

local DIRS = {
	[Enum.KeyCode.DPadUp] = Vector2.new(0, -1), [Enum.KeyCode.DPadDown] = Vector2.new(0, 1),
	[Enum.KeyCode.DPadLeft] = Vector2.new(-1, 0), [Enum.KeyCode.DPadRight] = Vector2.new(1, 0),
}
local function centreOf(b: GuiObject): Vector2
	return b.AbsolutePosition + b.AbsoluteSize / 2
end

-- the nearest button on screen in that direction (distance along it plus twice the distance across):
-- first only within ~55 degrees of the direction (CAR -> left reaches the cash "+", not ENTER just
-- above it), else anywhere on that side (SHOP -> up reaches POLICE across the screen)
local CONE = 1.43 -- tan 55
local function moveFocus(dir: Vector2)
	local cur = cluster and cluster.items[clusterFocus]
	local cb = cur and itemButton(cur)
	if not cluster or not cb then
		return
	end
	local c = centreOf(cb)
	local best = nil
	for _, cone in { true, false } do
		local bestScore = math.huge
		for j, it in cluster.items do
			local b = itemButton(it)
			if j ~= clusterFocus and b and onScreen(b) then
				local v = centreOf(b) - c
				local along = v:Dot(dir)
				local across = (v - dir * along).Magnitude
				if along > 4 and (not cone or across <= along * CONE) then
					local score = along + across * 2
					if score < bestScore then
						best, bestScore = j, score
					end
				end
			end
		end
		if best then
			break
		end
	end
	if best then
		setFocus(best)
		UIKit.sound("hover", true)
	end
end

local FOCUS_KEYS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonL3, Enum.KeyCode.ButtonSelect }
local focusCluster: (boolean) -> ()
local function focusKey(kc: Enum.KeyCode)
	local dir = DIRS[kc]
	if dir then
		moveFocus(dir)
	elseif kc == Enum.KeyCode.ButtonA then
		local it = cluster and cluster.items[clusterFocus]
		focusCluster(false)
		if it and it.press then
			UIKit.sound("click")
			it.press()
		end
	else
		focusCluster(false)
	end
end

function focusCluster(on: boolean)
	if on and (not cluster or openPanel) then
		return
	end
	if on then
		local first = 0
		for j, it in cluster.items do
			local b = itemButton(it)
			if b and onScreen(b) then
				first = j
				break
			end
		end
		if first == 0 then
			return -- nothing on screen (HIDE HUD)
		end
		setFocus(first)
		UIKit.sound("hover", true)
		ContextActionService:BindActionAtPriority("RoadsterMenusFocus", function(_, state, input)
			if state == Enum.UserInputState.Begin then
				focusKey(input.KeyCode)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 55, table.unpack(FOCUS_KEYS))
		UI.modal = true
	else
		ContextActionService:UnbindAction("RoadsterMenusFocus")
		setFocus(0)
		if not openPanel then
			UI.modal = false
		end
	end
end

-- Opens the focus above (Studio tests: debugFocus("open")). A pad opens it with D-pad down or
-- Select (RoadsterHudFocus in the loop at the bottom).
function PanelHost.focusHud()
	if clusterFocus == 0 and UI and UI.mode == "HUD" and not openPanel then
		focusCluster(true)
	end
end

-- The virtual cursor clicks the Selectable GuiObject under it (user's real pad, 2026-10-27: "cursor
-- works, but opening any of the hud doesnt"): the HUD's buttons are Selectable = false (kept out
-- of the panels' gamepad navigation), so they turn Selectable while the cursor is on and back
-- after. UIKit buttons then show their cyan focus ring under the cursor (SelectionGained).
local madeSelectable: { [GuiObject]: boolean } = {}
local function hudSelectable(on: boolean)
	if on then
		for _, it in (if cluster then cluster.items else {}) do
			local b = itemButton(it)
			if b and not b.Selectable then
				b.Selectable = true
				madeSelectable[b] = true
			end
		end
	else
		for b in madeSelectable do
			if b.Parent then
				b.Selectable = false
			end
		end
		table.clear(madeSelectable)
	end
end

-- The controller cursor (RoadsterHudCursor in the loop at the bottom): Roblox's gamepad virtual
-- cursor, started on the first HUD button on screen (the cluster's order: SHOP, QUESTS, SETTINGS,
-- then the buttons Hud adopted). false = nothing on screen to start on (HIDE HUD).
local function cursorStart(): GuiObject?
	for _, it in (if cluster then cluster.items else {}) do
		local b = itemButton(it)
		if b and onScreen(b) then
			return b
		end
	end
	return nil
end

local ourCursorAt = -math.huge -- os.clock() of setCursor's last turn-on
local function setCursor(on: boolean): boolean
	if not on then
		pcall(function()
			GamepadService:DisableGamepadCursor()
		end)
		pcall(hudSelectable, false)
		return true
	end
	local start = cursorStart()
	if not start then
		return false
	end
	pcall(hudSelectable, true)
	ourCursorAt = os.clock()
	local ok, err = pcall(function()
		GamepadService:EnableGamepadCursor(start)
	end)
	if not ok then
		warn("[PanelHost] gamepad cursor:", err)
	end
	-- Roblox can decline it (no gamepad connected: Studio without a pad): then no change event
	-- comes, so the buttons go back here
	task.defer(function()
		if not GamepadService.GamepadCursorEnabled then
			pcall(hudSelectable, false)
		end
	end)
	return ok
end

-- The cursor on, started over `obj` (Hud's POLICE picker, 2026-10-29, user: "on console when opening
-- police section, make console controller crosshair open"): counted as ours, so the change handler
-- below doesn't move it back to SHOP. The caller makes `obj` and its siblings Selectable. false = no
-- cursor (no gamepad: Roblox declines).
function PanelHost.cursorAt(obj: GuiObject): boolean
	ourCursorAt = os.clock()
	local ok = pcall(function()
		GamepadService:EnableGamepadCursor(obj)
	end)
	return ok and GamepadService.GamepadCursorEnabled
end

function PanelHost.cursorOff()
	setCursor(false)
end

-- Studio tests (the MCP can't press a pad): the cursor on / off as D-pad down / B would; returns
-- whether it is on.
function PanelHost.debugCursor(on: boolean?): boolean
	if on ~= nil then
		setCursor(on)
	end
	return GamepadService.GamepadCursorEnabled
end

-- Studio tests (the MCP can't send gamepad buttons): runs a key through the focus as the pad would
-- ("open" / "up" / "down" / "left" / "right" / "a" / "b"), then reports the focused button's name.
function PanelHost.debugFocus(cmd: string?): string?
	if cmd == "open" then
		PanelHost.focusHud()
	elseif cmd and clusterFocus > 0 then
		local KC = { up = Enum.KeyCode.DPadUp, down = Enum.KeyCode.DPadDown, left = Enum.KeyCode.DPadLeft, right = Enum.KeyCode.DPadRight, a = Enum.KeyCode.ButtonA, b = Enum.KeyCode.ButtonB }
		local kc = KC[cmd]
		if kc then
			focusKey(kc)
		end
	end
	local it = cluster and clusterFocus > 0 and cluster.items[clusterFocus]
	local b = it and itemButton(it)
	return if b then b.Name else nil
end

local lastBadges: { [string]: boolean } = {}
local worldSince: number? = nil
local menuVisits = 0 -- menu stays left so far (0 = still the first arrival: no auto-popup)
local autoDailyDay: number? = nil
local directFreeSince: number? = nil
local directDailyShown = false
local directSawTutorial = false
local function directArm(): boolean
	local ok, IntroTest = pcall(function()
		return require(UIKit.Shared:FindFirstChild("IntroTest") :: any)
	end)
	return ok and type(IntroTest) == "table" and IntroTest.arm() == "Direct"
end
local function slowEnough(cm: any): boolean
	if cm ~= "Driving" then
		return true
	end
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	local root = car and car:IsA("Model") and car.PrimaryPart
	return root ~= nil and root.AssemblyLinearVelocity.Magnitude < 8
end
local function tick()
	if not UI then
		return
	end
	-- the HUD's buttons (adopted by Hud.buildLeft); forget them when the HUD is rebuilt
	local hudRoot = findHud()
	if cluster and (cluster.hud ~= hudRoot or not cluster.buttons.Shop.Parent) then
		cluster = nil
		focusCluster(false)
		lastBadges = {}
	end
	-- the focused button left the screen (EXIT after getting out, the garage, HIDE HUD): leave the focus
	if cluster and clusterFocus > 0 then
		local it = cluster.items[clusterFocus]
		local b = it and itemButton(it)
		if not b or not onScreen(b) or UI.mode ~= "HUD" then
			focusCluster(false)
		end
	end
	if cluster then
		local profile = UI.profile
		local badges = { Quests = PanelHost.questsClaimable(profile) }
		for name, on in badges do
			local d = cluster.dots[name]
			if d.dot.Visible ~= on then
				d.dot.Visible = on
			end
			if on and not lastBadges[name] then
				d.scale.Scale = 1.6
				UIKit.tween(d.scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
			end
			lastBadges[name] = on
		end
		-- (no chase dimming on SHOP since 2026-10-24: the shop opens during a chase too)
	end
	-- the daily reward pops up by itself over the main menu, once per arrival, while unclaimed
	local cm = player:GetAttribute("ClientMode")
	local onMenu = UI.mode == "Title" and cm == "Menu" and player:GetAttribute("MenuReady") == true
	local ready = PanelHost.dailyClaimable(UI.profile)
	if player:GetAttribute("DailyReady") ~= ready then
		player:SetAttribute("DailyReady", ready)
	end
	if not onMenu then
		if worldSince then
			menuVisits += 1
		end
		worldSince = nil
		autoDailyDay = nil -- the next arrival may pop it again
	elseif not worldSince then
		worldSince = os.clock()
	end
	if onMenu and menuVisits > 0 and not openPanel and worldSince and os.clock() - worldSince > AUTO_DAILY_DELAY
		and autoDailyDay == nil and ready then
		autoDailyDay = today()
		PanelHost.open("Daily")
	end
	-- the Direct arm (no menu): once per visit in the world, once the loading screen is gone (DIRECT_DAILY_AFTER)
	if ready and not directDailyShown and directArm() then
		if player:GetAttribute("TutorialActive") ~= nil then
			directSawTutorial = true
		end
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local free = UI.mode == "HUD" and (cm == "OnFoot" or cm == "Driving") and player:GetAttribute("MenuReady") == true
			and not (pg and pg:FindFirstChild("RoadsterLoading"))
			and not openPanel and player:GetAttribute("TutorialActive") == nil and (tonumber(player:GetAttribute("Heat")) or 0) <= 0
			and player:GetAttribute("Cuffed") == nil and slowEnough(cm)
		directFreeSince = if free then (directFreeSince or os.clock()) else nil
		local after = if directSawTutorial then DIRECT_DAILY_AFTER_TUTORIAL else DIRECT_DAILY_AFTER
		if directFreeSince and os.clock() - directFreeSince >= after then
			directDailyShown = true
			PanelHost.open("Daily")
		end
	end
	-- panels follow the HUD: an in-world garage / phone switch closes or rebuilds them
	if openPanel then
		-- the main menu opens SETTINGS too; the garage's own cash box / not-enough-cash BUY open
		-- the CASH sheet (and its FREE REWARD popup) over the garage, so those stay
		local garageSheet = UI.mode == "Garage" and (openName == "Cash" or openName == "Free")
		if UI.mode ~= "HUD" and UI.mode ~= "Title" and not garageSheet then
			PanelHost.close()
		elseif tostring(UI.phone) .. ":" .. tostring(UI.minT) ~= builtFor then
			local name = openName :: string
			PanelHost.close()
			PanelHost.open(name)
		else
			fit()
		end
	end
end

function PanelHost:Start()
	local ok, mod = pcall(require, script.Parent:WaitForChild("UIController"))
	if not ok then
		warn("[PanelHost] UIController missing:", mod)
		return
	end
	UI = mod
	build()
	Net.listen("Profile", function()
		task.defer(function()
			if openPanel and openPanel.setProfile then
				pcall(openPanel.setProfile, openPanel, UI.profile)
			end
		end)
	end)
	-- a claim / Robux grant went through: a cash popup on the HUD (crates show as a word)
	Net.listen("Reward", function(r)
		-- a Robux purchase the server granted: the celebration screen (user: "add a robux purchase
		-- screen and sfx + vfx when player purchases"); an offer sheet still open closes first
		if type(r) == "table" and r.kind == "Robux" then
			if openName == "Cash" then
				PanelHost.close()
			end
			if type(r.crate) == "string" then
				-- a crate bought with Robux (2026-10-23): it waits in the inventory (saved with the
				-- receipt); open it now on a CRATES page (the one on screen, else the shop opens on
				-- CRATES first), so the normal spin and reveal play
				local okSC, SC = pcall(function()
					return require(script.Parent:WaitForChild("ShopCrates") :: ModuleScript) :: any
				end)
				local onPage = okSC and type(SC) == "table" and SC.isActive and SC.isActive()
				if not onPage then
					pcall(PanelHost.openShop, "Crates")
				end
				task.delay(if onPage then 0 else 0.35, function()
					pcall(Net.send, "OpenCrate", r.crate)
				end)
				return
			end
			local ok, err = pcall(function()
				require(script.Parent:WaitForChild("PurchaseScreen") :: any).show(r)
			end)
			if not ok then
				warn("[PanelHost] purchase screen:", err)
			end
			return
		end
		if type(r) == "table" then
			UIKit.sound("reward")
		end
		if type(r) ~= "table" or not (UI.hud and UI.hud.popup) then
			return
		end
		local item = r.slot and Config.findCosmetic(r.slot, r.item)
		if item then
			pcall(UI.hud.popup, UI.hud, string.upper(item.name), nil, C.cyan)
		end
		if r.cash or r.crate then
			pcall(UI.hud.popup, UI.hud, if r.crate then "CRATE" else nil, if r.cash then "+" .. UIKit.cash(r.cash) else nil, C.cyan)
		end
	end)
	local MENU_KEYS = { [Enum.KeyCode.B] = "Shop", [Enum.KeyCode.J] = "Quests", [Enum.KeyCode.N] = "Settings" } -- DAILY: menu only
	UserInputService.InputBegan:Connect(function(input, processed)
		local name = MENU_KEYS[input.KeyCode]
		if not name or processed or UserInputService:GetFocusedTextBox() or UI.mode ~= "HUD" then
			return
		end
		if openName == name then
			PanelHost.close()
		else
			PanelHost.open(name)
		end
	end)
	-- L3 closes an open panel; it no longer opens the controller focus (2026-10-27, user: "i dont know
	-- why pressing left stick down opens hud either", then "remove L3 from opening the HUD cursor;
	-- keep D-pad down and the touchpad / View button")
	ContextActionService:BindAction("RoadsterMenus", function(_, state)
		if state == Enum.UserInputState.Begin and UI.mode == "HUD" and openPanel then
			PanelHost.close()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.ButtonL3)
	-- The controller cursor (2026-10-27, user: "down on controller d pad or dualshock touchpad button
	-- dont bring up controller ui cursor like they should", "you need to add a cursor for quests,
	-- settings, and shop", "we want to use controller cursor for hud ... GamepadService's
	-- EnableGamepadCursor"): D-pad down or Select turns Roblox's virtual cursor on over SHOP (not while
	-- a panel, the radio popup (D-pad down = next station there) or the POLICE picker is open); while
	-- it is on, D-pad down / Select turn it off, and so does B with no panel open (with one open,
	-- RoadsterPanelSink, above this, closes the panel first). Above the car's A / B (High).
	local function canOpen(kc: Enum.KeyCode): boolean
		if UI.mode ~= "HUD" or openPanel then
			return false
		end
		local hud = UI.hud
		return not (hud and (hud.pickerOpen or (kc == Enum.KeyCode.DPadDown and hud.radio and hud.radio.root.Visible)))
	end
	ContextActionService:BindActionAtPriority("RoadsterHudCursor", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.ButtonSelect then
			-- Select (Xbox View; the PS touchpad on a console) is Roblox's own cursor toggle on a
			-- console: the console shell flips the cursor off this same press (+1 Dash Attack Escape's
			-- GamepadUISelectClient found the same). Ours acts only if nothing changed a beat later,
			-- else the two toggles cancel out.
			local was = GamepadService.GamepadCursorEnabled
			task.delay(0.15, function()
				if GamepadService.GamepadCursorEnabled ~= was then
					return
				elseif was then
					setCursor(false)
				elseif canOpen(kc) then
					setCursor(true)
				end
			end)
			return Enum.ContextActionResult.Pass
		end
		if GamepadService.GamepadCursorEnabled then
			if kc ~= Enum.KeyCode.ButtonB or not openPanel then
				setCursor(false)
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end
		if kc == Enum.KeyCode.ButtonB or not canOpen(kc) then
			return Enum.ContextActionResult.Pass
		end
		return if setCursor(true) then Enum.ContextActionResult.Sink else Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 58, Enum.KeyCode.DPadDown, Enum.KeyCode.ButtonSelect, Enum.KeyCode.ButtonB)
	-- the HUD's keys rest while the cursor is on (UI.modal); off again: a panel left open gets its own
	-- gamepad selection back
	GamepadService:GetPropertyChangedSignal("GamepadCursorEnabled"):Connect(function()
		if GamepadService.GamepadCursorEnabled then
			UI.modal = true
			pcall(hudSelectable, true) -- (also when Roblox's console shell turned it on)
			-- turned on by Roblox itself (a console's touchpad / View toggle; user: "make touchpad make
			-- cursor appear like dpad down does now"): it starts where D-pad down starts it, on SHOP
			if os.clock() - ourCursorAt > 0.5 and not openPanel then
				local start = cursorStart()
				if start then
					pcall(function()
						GamepadService:EnableGamepadCursor(start)
					end)
				end
			end
			local sel = GuiService.SelectedObject
			if sel and sel:IsDescendantOf(panelGui) then
				pcall(function()
					GuiService.SelectedObject = nil
				end)
			end
		else
			pcall(hudSelectable, false)
			if openPanel then
				focusDefault()
			else
				UI.modal = false
			end
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function()
		task.defer(focusDefault)
	end)
	while true do
		local okTick, err = pcall(tick)
		if not okTick then
			warn("[PanelHost]", err)
		end
		task.wait(0.25)
	end
end

return PanelHost
