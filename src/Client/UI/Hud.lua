--!strict
-- Hud: the world screen. Built by UIController.showHUD(); visible while the LocalPlayer
-- attribute ClientMode is "Driving" or "OnFoot" (or unset). The driving cluster (speed,
-- BOOST / FLY, touch pad and pedals) shows only while driving. No MENU button any more.
-- Police modes (2026-10-20 redesign): POLICE (H, gamepad D-pad left since 2026-10-26) opens a small picker
-- right under the button row: NO POLICE (struck-through siren) / NORMAL (2 stars) / HARD
-- (3 stars), and under NORMAL / HARD a second row EXTREME (4) / INSANE (5) (ChaseConfig.Difficulties,
-- the last two since 2026-10-28, locked under a car power: a padlock with kW), each with one word and
-- its money line (earn per second, fine); the current mode is lit and persists. Keyboard 1 .. 5,
-- gamepad D-pad left/right + A (B closes), or tap.
-- A chase can't be escaped: it ends when the AI police catch you (CAUGHT screen: fine,
-- earned, net; you stay by your car and the cops drive off) or when you pick NO POLICE.
-- Money (user: "over money add a +$x vfx for each dollar made when player moves faster, have
-- it move up and scale and fade out when earned"): every cash credit pops a "+$x" over the
-- CASH value that rises, grows 0.8 -> 1.15 and fades in 0.8 s (credits within 0.3 s are
-- merged; 8 pooled labels, no Instance churn); a fine drops a red "-$x"; CASH counts up
-- smoothly. In a chase the driving income goes to the chase pot: red pops over EARNED.
-- Trick popups show the base cash plus a red "x1.5" / "x2" chase badge while police are on.
--   Top-left   chase panel (only in a chase): difficulty stars + chase timer, EARNED (this
--              chase, climbing), FINE at stake (red); CAR on foot far from the car.
--   Left       (2026-10-21, user: "keep $ amount in bottom left and have a + button too";
--              "not all ui needs to be left side only shop flag, gift and settings"): the
--              green CASH bar bottom-left with a "+" (the shop's ROBUX tab) and, above it, the
--              MENU / SHOP / QUESTS / DAILY / SETTINGS column (PanelHost runs the panels).
--              Phones / touch (2026-10-21 user: "map and right side hud up top needs to be top
--              of phone. the money counter can be bottom left just make sure its much smaller,
--              the mobile ui should be 2 colums"): a small cash bar bottom-left, just above the
--              steering pad; the buttons a 2-column grid centred in the band above it; the
--              chase panel / CAR right of the grid; on phones the minimap and the top-right row
--              sit at the very top of the screen (up in the topbar band when Roblox's own
--              buttons leave its right side free, GuiService.TopbarInset).
--              The amount is TextScaled with a size cap so $1,234,567 fits beside the "+",
--              which keeps its own square (and a 44 px hit area on touch).
--   Left, 2nd (races local copy, 2026-11-06, user: "For hud add a second column that includes "Crew" "Races"
--              column     and put "reward " there too. adjust for each device as we have our device hud
--              differences"): CREW / RACES / REWARD right beside SHOP / QUESTS / SETTINGS, the same
--              cells, top-aligned, moving with them on every device (Hud.buildMeta, layoutSide,
--              flowSide); shown the whole time, the tutorial included (2026-11-07), its presses saying FINISH THE
--              TUTORIAL while it runs. REWARD = the daily reward for everyone
--              (UI/DailyButton retired); RACES opens PanelHost "Races"; CREW opens PanelHost "Crew" (UI/CrewPanel).
--   Top-centre the "being caught" bar (cuffs icon, red) only while a pull-over builds up or
--              an officer is on the way; popups under it; POLICE / CAUGHT banners lower.
--   Top-right  one row left of the minimap: POLICE | RADIO | EXIT (F, in the car) | CAMERA
--              (V, driving) (user: "make the v and exit hud on right side too. to right of
--              radio"); the picker and the radio panel fold out below; then the minimap
--              (tablets: over the steering pad instead, Hud:placeTabletMap, 2026-10-29).
--   2026-10-21 batch (user): the left column is SHOP / QUESTS / SETTINGS only ("remove gift and
--              3 lines"; DAILY lives in QUESTS and pops up by itself); phones: the cash bar is
--              small in the very bottom-left corner with the steering pad just above it, the
--              2-column grid sits low above the pad, MODE is right of BOOST, the right-hand
--              clusters hug the safe-area edge (mR); HIDE HUD (settings) hides it all except
--              the touch driving controls and leaves a small eye button to bring it back; on
--              foot far from your car (attribute CarFar) a CALL CAR button bottom-right with a
--              cooldown ring (CallCarReadyAt) fires CallCar (C).
--   Cash bar   (user: "the +$ should be over the cash icon and $"): "+$x" pops rise from over
--              the cash icon / amount at the bar's left end. The "+" opens CashPanel (just the
--              Robux cash packs; user: "pressing + button should only pop up the + cash robux
--              items"); hidden where cash packs are not sold (PaidRandomRestricted). While the
--              income multiplier is up (player attribute IncomeMulti > 1 = air x near misses,
--              ChaseService; 10-23) a gold "x2.0" chip sits just above the bar's left end and
--              the gold number shows at the top centre: in when it rises, ticking up live with a
--              pulse on each 0.1 step, out when it is back to x1. The bar never moves or resizes.
--   Right      ENTER (E, gamepad X, tap) when you stand by your car.
--   Bottom     keyboard/gamepad: speedometer dial + FLY and BOOST gauges with key glyphs.
--              Touch: steering pad, GAS / BRAKE pedals (they also tilt the car in the air),
--              FLY and BOOST as held buttons and a compact speed readout. (The MODE control,
--              SMOOTH / SPORT / TRACK, left on 2026-10-28 with the drive modes; user: "that also
--              means remove the smmooth, sport track". UI/DriveModeBadge is retired.)
-- After a chase: CAUGHT with earned / fined / net; you stay by your car, the cops drive off.
-- Data: DriveController.state() every frame, Player attributes (Heat, ChaseDifficulty,
-- ChaseTime, ChaseEarned, ChaseFine, PullOver, Arrest) at 15 Hz, text at 10 Hz, every
-- property write cached through ui:_put.
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))
local RadioPanel = require(script.Parent:WaitForChild("RadioPanel"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list, pad, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.pad, UIKit.new, UIKit.tween
local X, XY = UIKit.X, UIKit.XY
local num = UIKit.num

-- BOOST (forward thrust) and FLY (hover on the jets) are held; there is no rocket jump any
-- more (user, 2026-10-20: "remove rocket it should just be fly and boost - > fly is space").
-- In the air the movement controls tilt the car (DriveController): no button needed.
local HOLDS = { boost = "Boost", fly = "Fly" }
local WORDS = { boost = "BOOST", fly = "FLY" }
local MAX_STARS = 5 -- NORMAL lights 2, HARD 3, EXTREME 4, INSANE 5 (ChaseConfig Stars; 3 until 2026-10-28)
local FLY_JOY_K = 1.15 * 1.3 -- the round flight joystick's largest diameter, in steering-pad heights (planFlight)
local ChaseCfg = UIKit.optional("ChaseConfig")
-- the lit stars of a police mode by name (ChaseDifficulty, a HeatUp event's difficulty)
local function starsOf(name: any): number
	local d = ChaseCfg and type(name) == "string" and ChaseCfg.Difficulty[name]
	return if d and d.Stars then d.Stars else 2
end
-- Studio's device emulator turns the mouse into one finger, and a click that also brings the
-- Studio window into focus can start a touch whose end never arrives (2026-10-27, user: "in
-- tutoraial when i pressed the fly button quickly and let go it held it down continuously"; the
-- input log showed a Focus input, then a Touch Begin with no End). EMULATED: in Studio a touch
-- FLY / BOOST hold also ends when any other click / touch starts (one pointer) and a press within
-- FOCUS_TAP s of the window gaining focus is a tap. Real devices never take these paths.
local EMULATED = RunService:IsStudio()
local FOCUS_TAP = 0.35
local focusedAt = -math.huge
UserInputService.WindowFocused:Connect(function()
	focusedAt = os.clock()
end)

local Hud = {}
Hud.__index = Hud

-- Race winnings held off the shown balance (races copy, 2026-11-06, user: "when you come back from race have a vfx that
-- shows the money + you got and it going into your balence"): the server pays at the finish, and the balance would show it
-- at once with its "+$x" pop. RaceMoments.holdPay (at "finish") calls hud:holdCash(amount): the next `amount` of credit (or
-- the one that came a moment before, still waiting for its pop) goes into `bank` instead of the balance, with no pop; at the
-- trip home RaceMoments.payout flies the money into the balance and calls hud:releaseCash(), and the balance counts up
-- from there as usual. Module level, so a HUD rebuilt in between (a touch / PC switch) keeps it. expect = credit told of
-- but not here yet (forgotten after HOLD_EXPECT s); bank = here, not shown (shown anyway after HOLD_MAX s: never for good).
local HOLD_EXPECT = 10
local HOLD_MAX = 75
local cashHold = { expect = 0, expectUntil = 0, bank = 0, bankUntil = 0 }
Hud.cashHold = cashHold

function Hud.new(ui: any): any
	local self = setmetatable({}, Hud) :: any
	self.ui = ui
	self.Config = ui.Config
	self.conns = {}
	self.pops = {}
	self.textAt, self.attrAt, self.radioAt = 0, 0, 0
	self.caughtShown = 0
	self.attrs = { Heat = 0, ChaseTime = 0, ChaseEarned = 0, ChaseFine = 0 }
	local P = ui.phone
	self.m = if P then 12 else 20
	-- phones / touch: the top rows sit lower, clear of the notch and status bar (user: "on
	-- mobile dont make hud high up")
	self.top = if P then 20 elseif ui.input == "Touch" then 24 else 14
	-- phones: the right-hand clusters go further right (user), the safe-area insets of the HUD's
	-- ScreenGui (CoreUISafeInsets) keep them clear of rounded corners and the notch
	self.mR = if P then 4 else self.m
	self.topR = self.top
	if P or ui.tablet then
		-- phones and tablets (user, iPad: "why is top right and menu so low make it higher on
		-- ipads so its top right corner"): up into the topbar band where Roblox's own buttons
		-- leave the right side free
		self.topR = self:phoneTop()
	elseif not self.compactLayout(ui) then
		-- PC / console (user, 10-23: "move the map and top right hud top right of screen"): the
		-- same, with the HUD's own corner margin (m) from the screen's top edge
		self.topR = self:phoneTop(self.m * (ui.scale or 1))
	end
	self.root = frame(ui.screen, { Name = "HUD", Size = UDim2.fromScale(1, 1) })
	self.root:SetAttribute("NoKeyChips", true) -- user: "remove the keybinds for hud on pc" (keys still work)
	self:setProfile(ui.profile)
	self:buildLeft()
	self:buildCentre()
	local S = if P then 124 else 190
	self.minimap = Minimap.new(ui, self.root, S, UDim2.new(1, -self.mR, 0, self.topR), Vector2.new(1, 0))
	self.driveLayer = frame(self.root, { Name = "Drive", Size = UDim2.fromScale(1, 1) })
	self:buildBottom()
	self:placeTabletMap()
	self:buildContext()
	task.spawn(function()
		pcall(function()
			require(script.Parent:WaitForChild("BustedScreen") :: any).preload() -- the stinger is ready before the first arrest
			require(script.Parent:WaitForChild("PurchaseScreen") :: any).preload() -- and the purchase fanfare
			require(script.Parent:WaitForChild("RobuxPrices") :: any).load() -- the player's Robux prices, before any shop opens
		end)
	end)
	ui:_anim("hud", function(t: number, dt: number)
		return self:step(t, dt)
	end)
	return self
end

-- Phones: the y (HUD units) that puts the right-hand top row and the minimap a few pixels under
-- the physical top edge. The HUD's ScreenGui starts under Roblox's topbar (CoreUISafeInsets);
-- its right side is ours when GuiService.TopbarInset reaches the right edge (no core buttons
-- there), so the row moves up into that band; otherwise it stays just under the topbar.
function Hud.compactLayout(ui: any): boolean
	return ui.phone == true or ui.input == "Touch"
end

function Hud:phoneTop(marginPx: number?): number
	local ui = self.ui
	local GuiService = game:GetService("GuiService")
	local s = math.max(0.01, ui.scale or 1)
	local ok, inset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	local okT, tb = pcall(function()
		return GuiService.TopbarInset
	end)
	local screenW = ui.gui and ui.gui.AbsoluteSize.X or 0
	local insetY = if ok and typeof(inset) == "Vector2" then inset.Y else 0
	local rightFree = okT and typeof(tb) == "Rect" and tb.Max.X >= screenW - 4 and tb.Width > 0
	local gapPx = marginPx or 6
	if rightFree and insetY > 0 then
		return math.floor((gapPx - insetY) / s)
	end
	return if marginPx then self.top else 6
end

-- Tablets (2026-10-29, user, iPad: "make it so the map is in bottom right over the joystick and not
-- too far left covering left side hud either this is for ipad only"): the minimap stands right over
-- the steering pad (the left / right joystick), clear of the round flight joystick's reach, centred on
-- the pad but kept off the SHOP / QUESTS / SETTINGS column. In the top-right corner it sat under
-- Roblox's leaderboard. Phones, PC and consoles keep it top right. (DayNightBadge stacks above a minimap
-- anchored at its bottom.) Since 2026-11-06 the "column" is both columns (SHOP / QUESTS / SETTINGS and
-- CREW / RACES / REWARD, 2 columns of 3 on tablets): the same rule, by the Side frame's left edge and width.
function Hud:placeTabletMap()
	local ui, tc, mm = self.ui, self.touch, self.minimap
	if not ui.tablet or not tc or not tc.ph or not mm or not mm.root then
		return
	end
	local S = mm.size
	local bottom = tc.cyB + tc.ph * FLY_JOY_K / 2 + 10
	-- then (user, iPad: "put map left side aligned with left side hud and just move left side hud up"):
	-- the column stands right above the map, the map's left edge on the column's; on foot the column
	-- stays there too (it slid to the middle of the screen, onto the map)
	local sy = self.sideY
	if sy and self.side then
		local colY = math.floor((ui.height or 768) - bottom - S - 14 - sy.colH)
		if colY >= self.top then
			sy.drive, sy.foot, sy.shown, sy.target, sy.pinned = colY, colY, colY, nil, true
			self.side.Position = UDim2.fromOffset(self.sideX or self.m, colY)
			mm.root.AnchorPoint = Vector2.new(0, 1)
			mm.root.Position = UDim2.new(0, self.sideX or self.m, 1, -math.floor(bottom))
			return
		end
	end
	-- (no room above the map, short tablets: the map right of the column)
	local sideRight = (self.sideX or self.m) + (if self.side then self.side.Size.X.Offset else 0)
	local x = math.max(tc.cx, sideRight + 32 + S / 2)
	mm.root.AnchorPoint = Vector2.new(0.5, 1)
	mm.root.Position = UDim2.new(0, math.floor(x), 1, -math.floor(bottom))
end

-- PC / console: a window resize changes ui.scale without rebuilding the HUD, so the corner
-- position of the top-right row and the minimap is worked out again when the scale or the
-- width changes (phones / tablets keep the value from Hud.new)
function Hud:placeCorner()
	local ui = self.ui
	if ui.phone or ui.tablet or self.compactLayout(ui) then
		return
	end
	-- checked twice a second (the AbsoluteSize read forces a layout; a resize can wait 0.5 s)
	local clock = os.clock()
	if self.cornerAt and clock - self.cornerAt < 0.5 then
		return
	end
	self.cornerAt = clock
	local key = string.format("%.4f/%d", ui.scale or 1, ui.gui and ui.gui.AbsoluteSize.X or 0)
	if key == self.cornerKey then
		return
	end
	self.cornerKey = key
	local y = self:phoneTop(self.m * (ui.scale or 1))
	if y == self.topR then
		return
	end
	self.topR = y
	if self.minimap and self.minimap.root then
		local p = self.minimap.root.Position
		self.minimap.root.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, y)
	end
	if self.topRight then
		local p = self.topRight.Position
		self.topRight.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, y)
	end
end

-- Roblox's leaderboard (MenuController: on for PC / tablets, the tutorial included; off on phones) sits
-- in the top-right corner (2026-10-28, user: "the buttons are still visible over the leaderboard and the
-- map isnt important"): while it is on, the POLICE / RADIO / EXIT / CAMERA row ends LIST_CLEAR screen px
-- from the right edge (the plain list with one column is ~245 px wide on PC and iPads; on an iPad CAMERA
-- sat over the list's corner and its close X). The minimap stays where it is, under the list (it was
-- hidden for a while; user: "where is the map top right"). Consoles: no list in the corner (Roblox's
-- menu opens theirs). Read twice a second.
local LIST_CLEAR = 260
function Hud:coreListOn(): boolean
	local clock = os.clock()
	if not self.listAt or clock - self.listAt >= 0.5 then
		self.listAt = clock
		local ok, on = pcall(function()
			return game:GetService("StarterGui"):GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList)
				and not game:GetService("GuiService"):IsTenFootInterface()
		end)
		self.listOn = ok and on == true
	end
	return self.listOn == true
end

-- The top-right row's x (HUD units, from the right edge): just left of the minimap, and clear of
-- Roblox's leaderboard while it is on.
function Hud:topRightX(listOn: boolean): number
	local x = self.mR + (if self.ui.phone then 124 else 190) + 10 -- the minimap's size (Hud.new)
	if listOn then
		x = math.max(x, LIST_CLEAR / math.max(0.01, self.ui.scale or 1))
	end
	return -math.floor(x + 0.5)
end

-- Tutorial handles (tutorial agent): stable names -> the live GuiObject (nil if not built).
--   shop, quests, settings, radio, police, exit, camera, cash, minimap, mode, boost, fly,
--   speed (dial or touch pill), callCar, air (the centre multiplier), steer, gas, brake,
--   enter, radioPanel, radioPower, radioSong (next song), radioStation (next station),
--   picker, policeNormal (the picker's NORMAL option), crew, races, reward (the second column)
-- Call as hud:getElement("shop") or Hud.getElement("shop") (the live HUD).
function Hud.getElement(a: any, b: any): GuiObject?
	local self, name = a, b
	if type(a) == "string" then
		local ok, UI = pcall(function()
			return require(script.Parent:WaitForChild("UIController") :: any)
		end)
		self, name = ok and UI and UI.hud, a
		if not self then
			return nil
		end
	end
	local n = string.lower(name)
	local m = self.menuButtons or {}
	local g = self.gauges or {}
	local t = self.touch
	local map: { [string]: any } = {
		shop = m.Shop, quests = m.Quests, settings = m.Settings, crew = m.Crew, races = m.Races, reward = m.Reward,
		radio = self.radioButton, police = self.heatButton, exit = self.exitButton, camera = self.cameraButton,
		cash = self.cashBar, minimap = self.minimap and self.minimap.root,
		boost = g.boost and g.boost.root, fly = g.fly and g.fly.root,
		speed = self.dial or self.speedPill, callcar = self.call and self.call.root, air = self.airBar and self.airBar.root,
		steer = t and t.pad, gas = t and t.gasBtn, brake = t and t.brakeBtn,
		enter = self.enterButton,
		radiopanel = self.radio and self.radio.root, radiopower = self.radio and self.radio.power,
		radiosong = self.radio and self.radio.nextSong, radiostation = self.radio and self.radio.nextStation,
		picker = self.picker, policenormal = self.pickButtons and self.pickButtons[2],
	}
	local o = map[n]
	return if typeof(o) == "Instance" and o:IsA("GuiObject") then o else nil
end

function Hud:setProfile(p: any)
	self.profile = p -- (the POLICE picker's locks read what was bought: lockedFor)
	local levels = if type(p) == "table" and type(p.levels) == "table" then p.levels else {}
	-- engine adds top speed, and the passes' MPH (Roadster Aurora +10): the dial's ticks span the real top speed
	local okPC, PC = pcall(function()
		return require(UIKit.Shared:WaitForChild("ProgressConfig") :: any)
	end)
	local extra = if okPC and type(PC) == "table" and PC.passMph and type(p) == "table" then PC.passMph(p.passes) else 0
	self.stats = self.Config.stats(levels, type(p) == "table" and p.equipped or nil, extra)
end

---------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------
function Hud:roundButton(parent: Instance, name: string, size: number, draw: (any) -> (), onActivate: () -> (), glyph: string?): any
	local ui = self.ui
	local b = UIKit.button(parent, {
		name = name, style = "ghost", size = UDim2.fromOffset(size, size), radius = size // 2, selectable = false,
		onActivate = onActivate,
	})
	draw(b)
	UIKit.style(b)
	if glyph then
		ui:_glyphSlot(b, glyph, if ui.phone then 13 else 15, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 5), ZIndex = 3 })
	end
	return b
end

function Hud:buildLeft()
	local ui, P = self.ui, self.ui.phone
	self.compact = P or ui.input == "Touch"
	self:buildCash()
	local x0 = self.m -- compact: moved right of the button grid in buildMeta
	local col = frame(self.root, { Name = "Left", Position = UDim2.fromOffset(x0, self.top), AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), ZIndex = 3 })
	list(col, "y", if P then 8 else 10)
	self.leftCol = col

	local panel = frame(col, { Name = "Chase", AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal, LayoutOrder = 1 })
	corner(panel, 10)
	pad(panel, if P then 12 else 16, if P then 14 else 18, if P then 8 else 10, if P then 8 else 12)
	list(panel, "y", if P then 4 else 6)
	self.panel = panel

	-- Difficulty stars (1-5) + chase timer. The star glyph draws at only about half its
	-- TextSize, so each star is oversized inside a fixed cell.
	local cell = if P then 22 else 26
	local heatRow = frame(panel, { Name = "Wanted", AutomaticSize = X, Size = UDim2.fromOffset(0, cell), LayoutOrder = 1, Visible = false })
	list(heatRow, "x", if P then 2 else 3, nil, Enum.VerticalAlignment.Center)
	self.heatBars, self.heatPops = {}, {}
	for i = 1, MAX_STARS do
		local c = frame(heatRow, { Name = "Star" .. i, Size = UDim2.fromOffset(cell, cell), LayoutOrder = i })
		self.heatBars[i] = label(c, UIKit.STAR, math.floor(cell * 1.5), F.display, C.dim, {
			TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.55,
		})
		self.heatPops[i] = new("UIScale", nil, self.heatBars[i])
	end
	frame(heatRow, { Size = UDim2.fromOffset(if P then 4 else 6, 1), LayoutOrder = 6 })
	self.chaseTime = label(heatRow, "", if P then 15 else 19, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, cell), LayoutOrder = 7 })
	self.heatRow = heatRow

	-- money rows: + earned this chase (cyan), - fine at stake (red), cash
	local function row(name: string, sign: string, color: Color3, order: number, big: boolean?): (any, any)
		local r = frame(panel, { Name = name, AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 20 else 24), LayoutOrder = order })
		list(r, "x", 4, nil, Enum.VerticalAlignment.Center)
		label(r, sign, if P then 14 else 17, F.display, color, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		local okI, SI = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
		if okI then
			local ic = SI.draw("cash", r, if P then 15 else 19, color)
			ic.LayoutOrder = 2
		end
		local v = label(r, "0", if big then (if P then 16 else 20) else (if P then 14 else 17), F.display, if sign == "" then C.silver else color, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		return r, v
	end
	self.earnRow, self.earnValue = row("Earned", "+", C.cyan, 2, true)
	self.fineRow, self.fineValue = row("Fine", "-", C.red, 3)
	self.earnRow.Visible, self.fineRow.Visible = false, false
	panel.Visible = false -- only in a chase (CASH lives in the cash bar now)


	-- Button row (tablets: 1.5x, ui.tabletK).
	local T = ui.tabletK or 1
	local bh = math.floor(ui:_t(if P then 38 else 40) * T)
	local buttons = frame(col, { Name = "Buttons", AutomaticSize = X, Size = UDim2.fromOffset(0, bh), LayoutOrder = 2 })
	list(buttons, "x", if P then 8 else 10)
	-- Free roam: POLICE (was "WANTED"; user: "instead of wanted make it police") opens the
	-- difficulty picker. Touch screens raise bh to the 44 px minimum, so the width follows bh and
	-- the measured word instead of a constant.
	local wordSize = math.floor((if P then 11 else 12) * T)
	local wordW = TextService:GetTextSize("POLICE", wordSize, F.display, Vector2.new(1000, 100)).X
	local heatW = math.floor(bh * 0.85) + math.ceil(wordW) + math.floor(bh * 0.4)
	local heat = UIKit.button(buttons, {
		name = "Heat", style = "danger", size = UDim2.fromOffset(heatW, bh), radius = bh // 2, selectable = false,
		onActivate = function()
			self:togglePicker()
		end,
	})
	heat.LayoutOrder = 1
	UIKit.starIcon(heat, math.floor(bh * 0.55), C.red, UDim2.new(0, math.floor(bh * 0.5), 0.5, 0))
	label(heat, "POLICE", wordSize, F.display, C.red, { Position = UDim2.fromOffset(math.floor(bh * 0.85), 0), Size = UDim2.new(0, math.ceil(wordW) + 2, 1, 0) })
	UIKit.style(heat)
	-- PC: [H] / [R] / [F] / [V] on the whole top row (2026-10-25, user: "a keybind for top bar r for
	-- radio and v for view"); a gamepad shows its buttons there as before
	heat:SetAttribute("AllowKeyChips", true)
	ui:_glyphSlot(heat, "heat", if P then 13 else 15, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 5, 1, 5), ZIndex = 3 })
	self.heatButton = heat
	-- EXIT the car: a round button here (the right edge holds the pedals and gauges)
	local exit = self:roundButton(buttons, "Exit", bh, function(b)
		UIKit.doorIcon(b, math.floor(bh * 0.6), C.silver, true)
	end, function()
		self:onFoot("press", "Enter", true)
	end, "exit") -- F in the car (E is the next drive mode there)
	exit:SetAttribute("AllowKeyChips", true) -- PC: [F] on EXIT (user)
	exit.LayoutOrder = 0
	exit.Visible = false
	self.exitButton = exit
	-- the button and R open the radio panel; D-pad up only turns the radio on and off (onKey)
	local radio = self:roundButton(buttons, "Radio", bh, function(b)
		UIKit.radioIcon(b, math.floor(bh * 0.5), C.silver)
	end, function()
		self.radio:toggle()
	end, "radio")
	radio:SetAttribute("AllowKeyChips", true)
	radio.LayoutOrder = 3
	self.radioButton = radio
	local camera = self:roundButton(buttons, "Camera", bh, function(b)
		UIKit.cameraIcon(b, math.floor(bh * 0.52), C.silver)
	end, function()
		ui:_drive("action", "Camera")
	end, "camera")
	camera:SetAttribute("AllowKeyChips", true)
	camera.LayoutOrder = 4
	self.cameraButton = camera
	pcall(function()
		ui:_refreshGlyphs() -- the chips allowed above
	end)
	local callCar = self:roundButton(buttons, "CallCar", bh, function(b)
		UIKit.carIcon(b, math.floor(bh * 0.6), C.silver)
	end, function()
		self:onFoot("press", "Call", true)
	end, "call")
	callCar.LayoutOrder = 5
	callCar.Visible = false
	self.callButton = callCar

	-- POLICE, RADIO, EXIT and CAMERA sit top-right, just left of the minimap (user: "make top
	-- police, radio to left of map"; "make the v and exit hud on right side too. to right of
	-- radio"); the picker and the radio panel fold out below them, right-aligned.
	local S = if P then 124 else 190 -- the minimap's size (Hud.new)
	local tr = frame(self.root, {
		Name = "TopRight", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(self.mR + S + 10), 0, self.topR),
		AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), ZIndex = 3,
	})
	list(tr, "y", if P then 8 else 10, Enum.HorizontalAlignment.Right)
	local trRow = frame(tr, { Name = "Buttons", AutomaticSize = X, Size = UDim2.fromOffset(0, bh), LayoutOrder = 1 })
	list(trRow, "x", if P then 8 else 10, Enum.HorizontalAlignment.Right)
	heat.Parent = trRow
	radio.Parent = trRow
	exit.Parent = trRow
	camera.Parent = trRow
	heat.LayoutOrder, radio.LayoutOrder, exit.LayoutOrder, camera.LayoutOrder = 1, 2, 3, 4
	self.topRight = tr
	-- tablets: the picker and the radio panel fold out in one frame whose right padding keeps them clear of
	-- Roblox's leaderboard (applyListClear); PC / phones build them straight into the column as before
	local folds: Instance = tr
	if ui.tablet then
		folds = frame(tr, { Name = "Folds", AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2 })
		list(folds, "y", if P then 8 else 10, Enum.HorizontalAlignment.Right)
		self.foldPad = new("UIPadding", nil, folds)
	end
	self:buildPicker(folds)
	self.radio = RadioPanel.new(ui, folds, 4)
	self:buildMeta()
end

local CASH_GREEN = Color3.fromRGB(116, 232, 128)
local AIR_GOLD = Color3.fromRGB(255, 196, 64)

-- PanelHost, required lazily (it requires UIController at Start).
function Hud:panels(): any
	if self.ph == nil then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("PanelHost") :: any)
		end)
		self.ph = if ok then mod else false
	end
	return self.ph or nil
end

-- The CASH bar: a cash icon, the big green amount (the "+$x" pops rise off it) and a "+"
-- that opens the shop's ROBUX tab.
function Hud:buildCash()
	local ui = self.ui
	local compact = self.compact
	local touchLayout = ui.input == "Touch"
	-- compact: much smaller (user), bottom-left just above the steering pad
	local P = ui.phone
	-- phones: small, in the very bottom-left corner (user: "just make it smaller and place it
	-- really bottom left"); the steering pad sits just above it (buildBottom)
	-- tablets: a little bigger than phones, not the full 1.5x (user: "why is bottom left money ui
	-- so stretched on mobile and big on tablet")
	local T = if (ui.tabletK or 1) > 1 then 1.12 else 1
	-- touch: the original bar's proportions, scaled down EVENLY (height, icon, text, "+", padding;
	-- user: "make it smaller not shorter"), ONE fixed position and size at all times (user:
	-- "bottom left money bar container is moving still"); amounts that don't fit are shortened
	-- (123.4K, 1.2M) instead of growing the bar; the air tag shows just above it
	-- PC / console: 0.87 of the old bar (user, 10-23: "make bottom left cash hud a little smaller on
	-- pc/console"); same proportions, fixed like on touch
	local SHRINK = if compact then 0.85 else 0.87
	local cashH = math.floor((if P then 28 elseif compact then 36 else ui:_t(56)) * T * SHRINK)
	local cashW = math.floor((if P then 150 elseif compact then 190 else 320) * T * SHRINK)
	local fixedFont
	if compact then
		fixedFont = math.max(8, math.floor((if P then 14 else 18) * T * SHRINK * (UIKit.textK or 1) + 0.5))
	end
	local bottom = if compact then math.max(4, self.m - 6) else self.m
	local _ = touchLayout
	local bar = frame(self.root, {
		Name = "CashBar", Size = UDim2.fromOffset(cashW, cashH), BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, self.m, 1, -bottom),
	})
	self.cashBottom = bottom
	corner(bar, if compact then 8 else 10)
	stroke(bar, C.hair, 1, 0.3)
	local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	local iconW = math.floor(cashH * 0.95)
	local icon = frame(bar, { Size = UDim2.fromOffset(iconW, cashH) })
	if okIcons then
		ShopIcons.draw("cash", icon, math.floor(cashH * 0.6), CASH_GREEN)
	end
	-- the + keeps its own square at the right; the amount gets what is left, minus padding,
	-- TextScaled under a cap so long amounts shrink instead of crowding the +
	local plusS = cashH - 8
	local amountW = cashW - iconW - (plusS + 4) - 10
	self.cashFont = math.floor((if P then 14 elseif compact then 18 else 26) * T * (if compact then 1 else SHRINK))
	if fixedFont then
		self.cashFont = fixedFont -- already includes the small-screen text factor
	end
	self.cashValue = label(bar, "$0", self.cashFont, F.display, CASH_GREEN, {
		Name = "Amount", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, iconW, 0.5, 0),
		Size = UDim2.fromOffset(amountW, math.floor(cashH * 0.7)),
		TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.6,
	})
	self.cashValue.TextSize = self.cashFont -- (label() would apply the text factor a second time)
	self.cashAmountX, self.cashAmountW = iconW, amountW
	local function openCash()
		local ph = self:panels()
		if ph and ph.open then
			ph.open("Cash") -- just the Robux cash packs (CashPanel)
		end
	end
	local plus = UIKit.button(bar, {
		name = "AddCash", style = "secondary", size = UDim2.fromOffset(plusS, plusS), radius = if compact then 6 else 8, selectable = false,
		anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -4, 0.5, 0),
		onActivate = openCash,
	})
	if (ui.minT or 0) > plusS then
		-- touch: an invisible 44 px hit area round the small square
		local hit = new("TextButton", {
			Name = "AddCashHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false,
			Size = UDim2.fromOffset(ui.minT, ui.minT), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5,
		}, plus)
		hit.Activated:Connect(function()
			UIKit.sound("click")
			openCash()
		end)
	end
	self.addCash = plus
	local green, greenHi = Color3.fromRGB(48, 132, 70), Color3.fromRGB(62, 160, 88)
	plus.BackgroundColor3 = green
	-- the "+": on a phone's small square (plusS ~15) longer, square-ended arms (user 2026-10-27:
	-- "bottom left cash + on mobile isnt a +": 6 x 2.5 px pills read as a blob); bigger squares
	-- (tablet, PC, console) as before
	local small = plusS < 24
	local arm = math.floor(plusS * (if small then 0.7 else 0.5))
	local t = if small then math.max(3, math.floor(plusS * 0.2 + 0.5)) else math.max(3, math.floor(plusS * 0.1))
	for _, sz in { UDim2.fromOffset(arm, t), UDim2.fromOffset(t, arm) } do
		local b = frame(plus, { BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = sz, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		corner(b, if small then 1 else "full")
	end
	plus.MouseEnter:Connect(function()
		plus.BackgroundColor3 = greenHi
	end)
	plus.MouseLeave:Connect(function()
		plus.BackgroundColor3 = green
	end)
	self.cashBar = bar
	self.cashW = cashW
	-- the income multiplier chip (IncomeMulti: air x near misses); no $ in it (user's rule)
	local tagSize = if ui.phone then 11 elseif compact then 13 else 18
	local tagW = math.ceil(TextService:GetTextSize("x10.0", tagSize, F.display, Vector2.new(1000, 100)).X) + (if compact then 14 else 18)
	local tag = frame(bar, {
		Name = "AirMulti", Size = UDim2.fromOffset(tagW, math.floor(cashH * 0.62)), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, cashH, 0.5, 0), BackgroundTransparency = 1, BackgroundColor3 = C.charcoal, Visible = false, ZIndex = 4,
	})
	corner(tag, "full")
	local tagStroke = stroke(tag, AIR_GOLD, 1.5, 1)
	local tagText = label(tag, "", tagSize, F.display, AIR_GOLD, {
		TextXAlignment = UIKit.CENTER, Size = UDim2.fromScale(1, 1), TextTransparency = 1, ZIndex = 4,
		TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 1,
	})
	self.air = { frame = tag, stroke = tagStroke, text = tagText, scale = new("UIScale", nil, tag), w = tagW, shown = false, value = 0, grow = 0 }
	-- the bar never moves or resizes (touch since 10-23; PC / console too since the user's
	-- "a little smaller on pc/console" pass): the tag sits just above its left end instead of
	-- widening it
	do
		self.cashFixed = true
		tag.AnchorPoint = Vector2.new(0, 1)
		tag.Position = UDim2.new(0, 2, 0, -4)
	end
end

-- The centre AIR bar: "x1.0" counting up live in gold with a fill toward the cap
-- (ChaseConfig.Rewards.IncomeCap), a pop on every 0.1 step; back at x1 it fades up and away
-- (no $ text up there: the cash pops by the cash bar show the money).
function Hud:buildAirBar(y: number)
	local P = self.ui.phone
	local TK = if self.ui.tablet then (self.ui.tabletK or 1.5) else 1 -- tablets: 1.5x (user)
	local W, H = math.floor((if P then 150 else 200) * TK), math.floor((if P then 40 else 52) * TK)
	local root = frame(self.root, {
		Name = "AirBar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(W, H),
		BackgroundTransparency = 1, Visible = false, ZIndex = 6,
	})
	-- no card: the number floats, read by a dark text edge
	local st = new("UIStroke", { Color = C.charcoal, Thickness = 2.5, Transparency = 1 })
	local value = label(root, "x1.0", math.floor((if P then 28 else 38) * TK), F.display, AIR_GOLD, {
		Name = "Value", TextXAlignment = UIKit.CENTER, Size = UDim2.new(1, 0, 1, -6), TextTransparency = 1, ZIndex = 6,
	})
	st.Parent = value
	local track = frame(root, {
		BackgroundTransparency = 1, BackgroundColor3 = C.charcoal, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.62, 0, 0, if P then 3 else 4), ZIndex = 6,
	})
	corner(track, "full")
	local fill = frame(track, { BackgroundTransparency = 1, BackgroundColor3 = AIR_GOLD, Size = UDim2.fromScale(0, 1), ZIndex = 6 })
	corner(fill, "full")
	-- the fill runs toward the income cap (Rewards.IncomeCap, x3: air x near misses)
	local CC = UIKit.optional("ChaseConfig")
	local R = CC and CC.Rewards
	local max = (R and R.IncomeCap) or (R and R.AirMulti and R.AirMulti.Max) or 3
	self.airBar = {
		root = root, stroke = st, value = value, track = track, fill = fill, scale = new("UIScale", nil, root),
		max = max, y = y, state = "off", shown = 0, bank = 0,
	}
end

local function airBarFade(b: any, show: boolean, t: number)
	tween(b.stroke, t, { Transparency = if show then 0.1 else 1 })
	tween(b.value, t, { TextTransparency = if show then 0 else 1 })
	tween(b.track, t, { BackgroundTransparency = if show then 0.35 else 1 })
	tween(b.fill, t, { BackgroundTransparency = if show then 0 else 1 })
end

function Hud:stepAirBar(air: boolean, m: number, now: number)
	local b = self.airBar
	if not b then
		return
	end
	local P = self.ui.phone
	if air then
		if b.state ~= "air" then
			b.state = "air"
			b.bank, b.shown = 0, 0
			b.token = (b.token or 0) + 1
			b.root.Visible = true
			b.root.Position = UDim2.new(0.5, 0, 0, b.y)
			b.value.TextColor3 = AIR_GOLD
			b.track.Visible = true
			airBarFade(b, true, 0.15)
			b.scale.Scale = 0.6
			tween(b.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		local v = math.floor(m * 10 + 1e-6) / 10
		if v ~= b.shown then
			local up = v > b.shown and b.shown > 0
			b.shown = v
			b.value.Text = string.format("x%.1f", v)
			tween(b.fill, 0.15, { Size = UDim2.fromScale(math.clamp((v - 1) / math.max(0.01, b.max - 1), 0, 1), 1) })
			if up then
				b.scale.Scale = 1.1
				tween(b.scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quad)
				UIKit.sound("hover") -- a soft tick per step
			end
		end
		b.lastAir = now
	elseif b.state == "air" and now - (b.lastAir or 0) > 0.25 then
		-- landed: the number just fades away (user: "dont put $ amount up top in multiplier"; the
		-- money shows in the +$ pops by the cash bar)
		b.state = "landed"
		local token = b.token
		airBarFade(b, false, 0.35)
		tween(b.root, 0.35, { Position = UDim2.new(0.5, 0, 0, b.y - (if P then 12 else 16)) })
		task.delay(0.36, function()
			if b.token == token then
				b.root.Visible = false
				b.state = "off"
			end
		end)
	end
end

-- The multiplier chip + the centre number (user, 10-23: "make near misses a x multiplier, make the
-- x multiplier on flying start earlier too"): both read IncomeMulti (= the multiplier the server
-- actually applies to driving income: min(AirMulti x NearMulti, cap)), so they show on the ground
-- too after near misses. In when it rises over x1, live value with a pulse on each 0.1 step, out
-- when it is back to x1. (The tutorial's FLY step still reads AirMulti itself.)
function Hud:stepAir(now: number, dt: number)
	local a = self.air
	if not a then
		return
	end
	-- (AirMulti as the fallback: IncomeMulti >= AirMulti whenever it is set, so this only matters on
	-- a server build without IncomeMulti, where the air value still shows)
	local pl = self.ui.player
	local m = num(pl and (pl:GetAttribute("IncomeMulti") or pl:GetAttribute("AirMulti")))
	local driving = self.ui.player and self.ui.player:GetAttribute("ClientMode") == "Driving"
	local air = m > 1.001 and driving and not (pl and (pl:GetAttribute("AdminRunHud") == true or pl:GetAttribute("MissionChase") == true)) -- (Admin Abuse's run: no x multiplier; heist MISSION: a chase quest shows no x multiplier)
	if not driving and a.shown then
		-- out of the car: gone at once, no fade
		a.shown = false
		for _, tw in a.fades or {} do
			tw:Cancel()
		end
		a.fades = nil
		a.frame.Visible = false
		a.frame.BackgroundTransparency, a.stroke.Transparency = 1, 1
		a.text.TextTransparency, a.text.TextStrokeTransparency = 1, 1
		a.lastAir = nil
	end
	if air then
		a.lastAir = now
	end
	if not driving and self.airBar and self.airBar.state ~= "off" then
		self.airBar.token = (self.airBar.token or 0) + 1
		self.airBar.root.Visible = false
		self.airBar.state = "off"
	end
	self:stepAirBar(air, m, now)
	-- a short grace so a bump in the road doesn't flicker it off and on
	local want = air or (a.shown and driving and now - (a.lastAir or 0) < 0.25)
	if want and not a.shown then
		a.shown = true
		a.value = 0
		a.frame.Visible = true
		for _, tw in a.fades or {} do
			tw:Cancel()
		end
		a.fades = {
			tween(a.frame, 0.15, { BackgroundTransparency = 0.15 }),
			tween(a.stroke, 0.15, { Transparency = 0.1 }),
			tween(a.text, 0.15, { TextTransparency = 0, TextStrokeTransparency = 0.6 }),
		}
		a.scale.Scale = 0.5
		tween(a.scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	elseif not want and a.shown then
		a.shown = false
		for _, tw in a.fades or {} do
			tw:Cancel()
		end
		a.fades = {
			tween(a.frame, 0.35, { BackgroundTransparency = 1 }),
			tween(a.stroke, 0.35, { Transparency = 1 }),
			tween(a.text, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 }),
		}
		local token = {}
		a.hideToken = token
		task.delay(0.36, function()
			if a.hideToken == token and not a.shown then
				a.frame.Visible = false
			end
		end)
	end
	if a.shown and air then
		local shownM = math.floor(m * 10) / 10
		if shownM ~= a.value then
			local climbed = shownM > a.value and a.value > 0
			a.value = shownM
			a.text.Text = string.format("x%.1f", shownM)
			if climbed then
				a.scale.Scale = 1.18
				tween(a.scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Quad)
			end
		end
	end
	-- the bar widens to hold the tag (keyboard / gamepad only; on touch it is fixed and wide enough)
	if self.cashFixed then
		a.grow = 0
	end
	a.grow += ((if a.shown and not self.cashFixed then a.w + 8 else 0) - a.grow) * math.min(1, dt * 14)
	if math.abs(a.grow - (if a.shown and not self.cashFixed then a.w + 8 else 0)) < 0.5 then
		a.grow = if a.shown and not self.cashFixed then a.w + 8 else 0
	end
	local barW = math.floor(self.cashW + a.grow + 0.5)
	local bar = self.cashBar
	self.ui:_put(bar, "Size", UDim2.fromOffset(barW, bar.Size.Y.Offset))
	if a.shown and not self.cashFixed then
		-- the amount as drawn: its natural width at the cap, or the box width once it scales down
		local drawn = self.cashDrawnW or self.cashAmountW
		self.ui:_put(a.frame, "Position", UDim2.new(0, self.cashAmountX + math.ceil(drawn) + 8, 0.5, 0))
	end
	-- the "+" only where cash packs are sold
	local restricted = self.ui.player and self.ui.player:GetAttribute("PaidRandomRestricted") ~= false
	if self.addCash then
		self.ui:_put(self.addCash, "Visible", not restricted)
	end
end

-- The room under each side-column button for its pad glyph: on a gamepad only (the HUD shows no
-- keyboard glyphs). Only SHOP has one (D-pad down = the controller cursor, UIKit.PAD.shop).
local function metaBadge(input: string?, compact: boolean, PCK: number): number
	return math.floor((if input ~= "Gamepad" then 0 elseif compact then 6 else 10) * PCK)
end

-- The second column CREW / RACES / REWARD (races local copy, 2026-11-06; user: "For hud add a second column that
-- includes "Crew" "Races" and put "reward " there too. adjust for each device as we have our device hud
-- differences"; "For crew we weill do that later just focus on races"): right beside SHOP / QUESTS / SETTINGS,
-- the same cells (one builder, Hud.buildMeta's cell), top-aligned with them, inside the same Side frame, so
-- everything that places or moves the column (the phone band, the rise for the flight joystick, the tablet
-- map rule, HIDE HUD) moves both. It replaces the tablets' 2 x 2 grid with the Direct arm's DAILY cell
-- (UI/DailyButton, retired: REWARD is the daily reward for every player now).
-- Shown the whole time, the tutorial included (2026-11-07, user: "during the tutorial have regular hud -> dont add other hud after
-- tutorial ends"): the HUD in the tutorial is the HUD after it, nothing comes in or re-flows when it ends. While the tutorial runs
-- (TutorialActive) its presses open nothing (no panel over a tutorial step) and say why: FINISH THE TUTORIAL (UIKit.why
-- "tutorial"). It was hidden in the tutorial until then (flowSide re-flowed the Side frame when it ended; kept, a no-op now).
function Hud:col2Shown(): boolean
	return true
end

-- The Side frame's content width in HUD units: one cell, or both columns and the gap between them.
function Hud:sideWidth(): number
	local ms = self.metaSpec
	if not ms then
		return 0
	end
	return if self.sideTwo then 2 * ms.s + ms.padX else ms.s
end

-- The compact SHOP / QUESTS / SETTINGS (+ CREW / RACES / REWARD) cells (Hud.buildMeta's sideSpec): centred in
-- the band between the top and the steering pad (touch) / the cash bar; phones low, standing just above the
-- pad. Both columns side by side on every compact device (tablets: 2 columns of 3).
function Hud:layoutSide()
	local ui, sp, side = self.ui, self.sideSpec, self.side
	if not sp or not side then
		return
	end
	for _, d in side:GetChildren() do
		if d:IsA("UIScale") then
			d:Destroy()
		end
	end
	local cellH, gap = sp.cellH, sp.gap
	local colH = sp.n * cellH + (sp.n - 1) * gap
	local y0 = math.max(sp.bandTop, math.floor((sp.bandTop + sp.padTop - colH) / 2))
	if sp.phone then
		-- phones: low, standing just above the steering pad (user: "place shop settings and
		-- quests lower on mobile")
		y0 = math.max(sp.bandTop, math.floor(sp.padTop - colH))
	end
	side.Position = UDim2.fromOffset(self.sideX, y0)
	side.Size = UDim2.fromOffset(self:sideWidth() + 8, colH)
	-- short phones (Galaxy A06): shrink the columns a little (both together) rather than run into the pad
	local room = sp.padTop - y0
	local sc = 1
	if room < colH then
		sc = math.max(0.75, room / colH)
		new("UIScale", { Scale = sc }, side)
	end
	-- on foot there is no steering pad: the column slides so that QUESTS, the middle button,
	-- sits on the vertical centre of the HUD's safe area (user: "when player is not in car ->
	-- move left side hud centered", then "left side hud on mobile when not in car needs to be
	-- centered like the quests icon needs to be centered"); the three cells are equal, so the
	-- middle cell's centre is the column's centre at its drawn (scaled) height. Hud:step
	-- animates it; `foot` is re-measured from the root's real size there.
	-- each cell is the button with its word (and pad glyph) UNDER it, so the QUESTS button's own
	-- centre sits (badge + labelH) / 2 above its cell's centre: shift down by that
	local iconOff = sp.iconOff * sc
	self.sideY = { drive = y0, foot = math.floor(((ui.height or 390) - colH * sc) / 2 + iconOff), shown = y0, colH = colH * sc, iconOff = iconOff }
	-- the chase panel / CAR column goes right of the columns
	if self.leftCol then
		self.leftCol.Position = UDim2.fromOffset(self.sideX + self:sideWidth() + 16, self.top)
	end
end

-- (Since 2026-11-07 the second column always shows, so this only ever lays it out once.) Was: the tutorial started or
-- ended: the second column came or went. Only the Side frame's width changes (the
-- column height, its band and its rise are the same with one column or two), so nothing jumps; the chase
-- panel / CAR follows the new right edge, and on tablets the minimap's place is worked out again.
function Hud:flowSide()
	local two = self:col2Shown()
	if two == self.sideTwo or not self.sideCols or not self.side then
		return
	end
	self.sideTwo = two
	self.sideCols[2].Visible = two
	local side = self.side
	if self.sideSpec then
		side.Size = UDim2.fromOffset(self:sideWidth() + 8, side.Size.Y.Offset)
		if self.leftCol then
			self.leftCol.Position = UDim2.fromOffset(self.sideX + self:sideWidth() + 16, self.top)
		end
		self:placeTabletMap()
	else
		side.Size = UDim2.new(0, self:sideWidth() + 8, 0, 0)
	end
end

-- A claim dot on a cell's button (REWARD: DailyReady; RACES: RaceInvites): the red dot pulsing like the old
-- DAILY cell's (UI/DailyButton), on the button's top-right corner but no further out than `margin` (the free
-- room right of the cell) allows: its outer edge at the pulse's peak keeps 1 px inside it, else 3 px in.
local DOT_STROKE, DOT_PULSE = 1.5, 1.22
local function cellDot(b: GuiObject, s: number, margin: number): any
	local d = math.max(10, math.floor(s * 0.28))
	local reach = (d / 2 + DOT_STROKE) * DOT_PULSE -- centre to the outline's outer edge at the peak
	local inset = math.max(3, math.ceil(reach - margin + 1))
	local dot = UIKit.circle(b, d, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Visible = false, ZIndex = 4 })
	dot.Name = "Dot"
	dot.Position = UDim2.new(1, -inset, 0, 3)
	stroke(dot, C.charcoal, DOT_STROKE)
	local scale = new("UIScale", nil, dot)
	game:GetService("TweenService"):Create(scale, TweenInfo.new(0.63, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = DOT_PULSE }):Play()
	return dot
end

-- SHOP / QUESTS / SETTINGS and CREW / RACES / REWARD: square buttons with their icon and key glyph badge
-- on the bottom edge, the word under each. Desktop: both columns vertically centred on the left edge.
-- Compact: the band above the steering pad (layoutSide).
function Hud:buildMeta()
	local ui, P = self.ui, self.ui.phone
	local compact = self.compact
	local UIS = game:GetService("UserInputService")
	local T = ui.tabletK or 1 -- tablets: 1.5x
	-- PC / console: 1.15x (user, 10-23: "left side hud a little bigger for console/pc only")
	local PCK = if compact then 1 else 1.15
	local s = math.floor(ui:_t(if compact then 40 else 46) * T * PCK)
	local badge = metaBadge(ui.input, compact, PCK) -- only gamepad glyphs show on the HUD
	-- a small bold word under each button (user: "add text of left side hud, shop, Quests, Settings")
	local labelH = math.floor((if compact then 12 else 14) * T * PCK)
	local labelSize = math.floor((if compact then 9 else 11) * T * PCK)
	local gap = math.floor((if compact then 4 else 6) * T * PCK)
	local n = 3
	-- the gap between the columns: the words under the cells are wider than the buttons and must not
	-- touch, so the widest word's overhang plus a margin, never under 20 (the tablet grid used 24)
	local drawn = if UIKit.textK ~= 1 then math.max(6, math.floor(labelSize * UIKit.textK + 0.5)) else labelSize
	local wordW = 0
	for _, w in { "SHOP", "QUESTS", "SETTINGS", "CREW", "RACES", "REWARD" } do
		wordW = math.max(wordW, TextService:GetTextSize(w, drawn, F.display, Vector2.new(1000, 100)).X)
	end
	local padX = math.max(math.floor(20 * T * PCK), math.ceil(wordW - s) + math.floor(12 * T * PCK))
	self.metaSpec = { s = s, padX = padX }
	self.sideTwo = self:col2Shown()
	local side = frame(self.root, { Name = "Side" })
	self.side = side
	-- the two columns side by side, top-aligned (both shown the whole time, the tutorial included: col2Shown)
	list(side, "x", padX, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	local cols = {}
	for i = 1, 2 do
		local c = frame(side, { Name = "Col" .. i, Size = UDim2.fromOffset(s, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i })
		list(c, "y", gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
		cols[i] = c
	end
	cols[2].Visible = self.sideTwo
	self.sideCols = cols
	local cashH = self.cashBar.Size.Y.Offset
	if compact then
		-- centred in the band between the top and the steering pad (touch) / the cash bar. The
		-- cash bar sits under the steering pad in the bottom-left corner (user: "money under the
		-- left right joystick on mobile is best place to put it"); the pad stands on it.
		local _ = UIS
		local padTop = (ui.height or 390) - self.m
		if ui.input == "Touch" then
			local _, padH = TouchControls.sizes(ui)
			padTop = (ui.height or 390) - ((self.cashBottom or self.m) + cashH + 6) - padH - 8 - self:padLift()
		else
			padTop -= cashH + 8
		end
		side.AnchorPoint = Vector2.new(0, 0)
		-- tablets: the column stands a little further in from the edge (it read squeezed against it)
		self.sideX = if ui.tablet then math.floor(self.m * 1.6) else self.m
		self.sideSpec = {
			n = n, s = s, cellH = s + badge + labelH, gap = gap, padX = padX, padTop = padTop,
			bandTop = if P then 6 else self.top, phone = P == true, iconOff = (badge + labelH) / 2,
		}
		self:layoutSide()
	else
		-- vertically centred on the left edge (user: "left side hud needs to be centered");
		-- the top-left row's fold-outs draw over it (Left has the higher ZIndex)
		side.AnchorPoint = Vector2.new(0, 0.5)
		side.Position = UDim2.new(0, self.m, 0.5, 0)
		side.Size = UDim2.new(0, self:sideWidth() + 8, 0, 0)
		side.AutomaticSize = Enum.AutomaticSize.Y
	end
	local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	local holders = {}
	-- one cell: the square ghost button with its icon, the word under it, the pad glyph (if any) on its edge
	local function cell(col: Instance, name: string, order: number, icon: string, onActivate: () -> (), glyph: string?): any
		local holder = frame(col, { Name = "Cell_" .. name, Size = UDim2.fromOffset(s, s + badge + labelH), LayoutOrder = order })
		table.insert(holders, holder)
		label(holder, string.upper(name), labelSize, F.display, C.silver, {
			Name = "Word", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 20, 0, labelH),
			TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.45,
		})
		local b = UIKit.button(holder, {
			name = name, style = "ghost", size = UDim2.fromOffset(s, s), radius = 10, selectable = false, onActivate = onActivate,
		})
		if okIcons then
			ShopIcons.draw(icon, b, math.floor(s * 0.6), C.silver)
		end
		UIKit.style(b)
		if glyph then
			ui:_glyphSlot(b, glyph, if compact then 13 else 15, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, 2), ZIndex = 3 })
		end
		return b
	end
	-- (no MENU button any more: the main menu is reached from the garage)
	self.menuButton = nil
	local menus = {}
	for i, name in { "Shop", "Quests", "Settings" } do
		menus[name] = cell(cols[1], name, i, string.lower(name), function()
			local ph = self:panels()
			if ph then
				ph.open(name)
			end
		end, string.lower(name))
	end
	-- the second column (in the tutorial: FINISH THE TUTORIAL, nothing opens over its steps; col2Shown)
	local function tutorialHold(): boolean
		if ui.player and ui.player:GetAttribute("TutorialActive") == true then
			UIKit.why(nil, "tutorial")
			return true
		end
		return false
	end
	local function openRaces()
		if tutorialHold() then
			return
		end
		local ph = self:panels()
		if ph and ph.open then
			ph.open("Races") -- the RACES panel (ui agent: UI/RacesPanel, PanelHost MODULE.Races)
		end
	end
	local function openReward()
		if tutorialHold() then
			return
		end
		local ph = self:panels()
		if ph and ph.openDaily then
			ph.openDaily() -- toggles: a second press closes it
		end
	end
	local function crewPress()
		-- the CREW panel (UI/CrewPanel: JOIN / CREATE, or your crew, and LEADERBOARD); a second press closes it (crews,
		-- ported 2026-11-06 from the cops reward timer local copy)
		if tutorialHold() then
			return
		end
		local ph = self:panels()
		if ph and ph.open then
			ph.open("Crew")
		end
	end
	menus.Crew = cell(cols[2], "Crew", 1, "crew", crewPress)
	menus.Races = cell(cols[2], "Races", 2, "races", openRaces)
	menus.Reward = cell(cols[2], "Reward", 3, "daily", openReward)
	-- (no m:ss chip on RACES any more: the scheduled races are opt-in, user: "dont have hud popup over races")
	self.col2 = {
		rewardDot = cellDot(menus.Reward, s, padX), racesDot = cellDot(menus.Races, s, padX), at = nil,
	}
	self.menuButtons = menus
	-- desktop: a switch between keyboard and gamepad re-fits the cells (inputChanged); compact lays
	-- the column out from badge once (a switch to or from touch rebuilds the HUD anyway)
	self.metaFit = if compact then nil else { holders = holders, s = s, labelH = labelH, PCK = PCK }
	local ph = self:panels()
	if ph and ph.adopt then
		-- the controller focus (D-pad down / L3, PanelHost) covers the whole HUD: after the column, the
		-- second column (CREW / RACES / REWARD), the top row (RADIO opens its panel: D-pad up only turns
		-- the radio on and off), the CAR button, ENTER and the cash "+" (the last three are built after
		-- this, so they are looked up on use)
		local function openCash()
			local p = self:panels()
			if p and p.open then
				p.open("Cash")
			end
		end
		ph.adopt(self.root, menus, {
			{ btn = menus.Crew, press = crewPress },
			{ btn = menus.Races, press = openRaces },
			{ btn = menus.Reward, press = openReward },
			{ btn = self.heatButton, press = function()
				self:openPicker(true)
			end },
			{ btn = self.radioButton, press = function()
				self:openRadioPad()
			end },
			{ btn = self.exitButton, press = function()
				self:onFoot("press", "Enter", true)
			end },
			{ btn = self.cameraButton, press = function()
				ui:_drive("action", "Camera")
			end },
			{ get = function()
				return self.call and self.call.core
			end, ring = true, press = function()
				self:onFoot("press", "Call", true)
			end },
			{ get = function()
				return self.enterButton
			end, press = function()
				self:onFoot("press", "Enter", true)
			end },
			{ btn = self.addCash, ring = true, press = openCash },
		})
	end
end

-- The second column's live bits, at most 4 times a second (every write cached through ui:_put):
--   REWARD: the red dot while LocalPlayer DailyReady (PanelHost keeps it).
--   RACES: the red dot while LocalPlayer RaceInvites > 0 (the m:ss chip for the next scheduled race is gone: the
--   scheduled races are opt-in, user: "dont have hud popup over races"; the heads-up card has the countdown).
function Hud:stepCol2()
	local c2 = self.col2
	local ui = self.ui
	local pl = ui.player
	if not c2 or not pl then
		return
	end
	local now = os.clock()
	if c2.at and now - c2.at < 0.25 then
		return
	end
	c2.at = now
	self:flowSide() -- (a no-op since 2026-11-07: the second column always shows, col2Shown)
	ui:_put(c2.rewardDot, "Visible", pl:GetAttribute("DailyReady") == true)
	ui:_put(c2.racesDot, "Visible", (tonumber(pl:GetAttribute("RaceInvites")) or 0) > 0)
end

-- The difficulty picker: one option button per police mode (ChaseConfig.Difficulties), PICK_ROW to a
-- row, under the button row: NO POLICE / NORMAL / HARD, then EXTREME / INSANE centred under them
-- (2026-10-28, user: "make the 2 options under the current 2 and 3 and no police", then "center
-- extreme and insane"). Every option shows 5 star slots; a mode with a Color (EXTREME orange,
-- INSANE purple; user: "adjust extreme and insane colors to be different") lights its stars and word
-- in it over a faint wash of it. A mode with Unlock is locked until the player has bought what it asks
-- (ChaseConfig.locked; MinKW, the car power as equipped, until 2026-10-30) (user: "make the
-- lock, darker card and put lock ... Instead of kW just say "Upgrade Car""): a dark shade over the
-- card and, on top, the padlock (ProgressConfig.Icons.lock, Astra art; drawn one until it exists)
-- with UPGRADE CAR in the money line's place (pickerHighlight); it can't be picked (choose;
-- ChaseService refuses it too).
local DIFFS = (ChaseCfg and ChaseCfg.Difficulties) or { "None", "Normal", "Hard" }
local PICK_ROW = 3
local PICK_NUMBERS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4, [Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3, [Enum.KeyCode.KeypadFour] = 4, [Enum.KeyCode.KeypadFive] = 5,
}
-- (by what the player has bought: the profile's upgrade levels and owned engines, ChaseConfig.locked)
local function lockedFor(name: string, p: any): boolean
	local d = ChaseCfg and ChaseCfg.Difficulty[name]
	return d ~= nil and ChaseCfg.locked ~= nil and ChaseCfg.locked(d, type(p) == "table" and p.levels or nil, type(p) == "table" and p.owned or nil)
end
function Hud:buildPicker(col: Instance)
	local ui, P = self.ui, self.ui.phone
	local CC = ChaseCfg
	local pick = frame(col, { Name = "Picker", AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 3, Visible = false })
	list(pick, "y", if P then 6 else 8, Enum.HorizontalAlignment.Center)
	local okPC, PC = pcall(function()
		return require(UIKit.Shared:WaitForChild("ProgressConfig") :: any)
	end)
	local lockArt = okPC and type(PC) == "table" and PC.Icons and PC.Icons.lock or nil
	local w = if P then 118 else 138
	local lineH = if P then 16 else 18
	local h = ui:_t(if P then 74 else 84)
	local okI, SI = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	self.pickButtons, self.pickLocks = {}, {}
	local row: Instance = pick
	for i, name in DIFFS do
		if (i - 1) % PICK_ROW == 0 then
			local r = (i - 1) // PICK_ROW + 1
			row = frame(pick, { Name = "Row" .. r, AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = r })
			list(row, "x", if P then 6 else 8, Enum.HorizontalAlignment.Right)
		end
		local d = CC and CC.Difficulty and CC.Difficulty[name]
		local b = UIKit.button(row, {
			name = name, style = "ghost", size = UDim2.fromOffset(w, h), radius = 10, selectable = false,
			onActivate = function()
				self:choose(name)
			end,
		})
		b.LayoutOrder = i
		-- the mode's own colour (ChaseConfig Difficulty.Color): stars, word and a faint wash
		local tint = if d and type(d.Color) == "table" then Color3.fromRGB(d.Color[1], d.Color[2], d.Color[3]) else nil
		if tint then
			local wash = frame(b, { Name = "Wash", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.82, BackgroundColor3 = tint })
			corner(wash, 10)
		end
		local top = frame(b, { Name = "Badge", Size = UDim2.new(1, 0, 0, if P then 20 else 22), Position = UDim2.fromOffset(0, if P then 5 else 7) })
		if name == "None" then
			UIKit.noPoliceIcon(top, if P then 20 else 22, C.silver, C.red)
		else
			list(top, "x", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			for s = 1, MAX_STARS do
				local st = label(top, UIKit.STAR, if P then 22 else 26, F.display, if s <= (d and d.Stars or 0) then (tint or C.red) else C.dim, {
					Size = UDim2.fromOffset(if P then 16 else 18, if P then 18 else 20), TextXAlignment = UIKit.CENTER, LayoutOrder = s,
				})
				st:SetAttribute("Fixed", true)
			end
		end
		local word = label(b, (d and d.Word) or string.upper(name), if P then 11 else 13, F.display, tint or C.silver, {
			Size = UDim2.new(1, 0, 0, if P then 16 else 18), Position = UDim2.fromOffset(0, if P then 27 else 31), TextXAlignment = UIKit.CENTER,
		})
		if tint then
			word:SetAttribute("Fixed", true)
		end
		if d and not d.NoPolice then
			local money = frame(b, { Name = "Money", Size = UDim2.new(1, 0, 0, lineH), Position = UDim2.fromOffset(0, if P then 46 else 52) })
			list(money, "x", if P then 6 else 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
			if okI and d.Unlock then
				-- locked: the card goes dark under a shade, and over it the padlock + UPGRADE CAR in the
				-- money line's place (ZIndex above the shade)
				local shade = frame(b, { Name = "LockShade", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.35, BackgroundColor3 = Color3.fromRGB(6, 7, 9), ZIndex = 4, Visible = false })
				corner(shade, 10)
				local lock = frame(b, { Name = "Lock", Size = UDim2.new(1, 0, 0, lineH + 6), Position = UDim2.fromOffset(0, if P then 43 else 49), ZIndex = 5, Visible = false })
				list(lock, "x", 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
				local icS = if P then 18 else 22
				if lockArt then
					new("ImageLabel", { Name = "Padlock", Image = lockArt, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(icS, icS), LayoutOrder = 1, ZIndex = 5 }, lock)
				else
					local ic = SI.draw("lock", lock, if P then 12 else 14, C.silver)
					ic.LayoutOrder = 1
				end
				-- (two spaces: the display font's space is so narrow that one reads as "UPGRADECAR")
				-- 2026-11-11 (user: "for cop upgrades make it say x more upgrades instead of just upgrade car"): "3  MORE  UPGRADES", the
				-- levels still to buy (ChaseConfig.upgradesShort; pickerHighlight writes it); a fixed box beside the padlock, the text
				-- scaled down to fit it
				local t = label(lock, "UPGRADE  CAR", if P then 11 else 12, F.display, C.silver, { Size = UDim2.new(0, w - icS - 16, 1, 0), TextXAlignment = UIKit.CENTER, LayoutOrder = 2, ZIndex = 5 })
				t.TextScaled = true
				new("UITextSizeConstraint", { MaxTextSize = if P then 11 else 12, MinTextSize = 6 }, t)
				t:SetAttribute("Fixed", true)
				self.pickLocks[i] = { lock = lock, shade = shade, money = money, text = t }
			end
			if okI then
				local er, ev = SI.money(money, d.Earn.PerSecond, if P then 11 else 12, C.cyan, "+", nil, { LayoutOrder = 1 })
				self.pickRate = self.pickRate or {}
				self.pickRate[name] = { label = ev, base = d.Earn.PerSecond } -- live during a chase (step)
				local per = label(er, "/s", if P then 11 else 12, F.display, C.cyan, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 4 })
				local fr, fv = SI.money(money, d.Fine, if P then 11 else 12, C.red, "-", nil, { LayoutOrder = 2 })
				for _, l in { ev, per, fv, er:FindFirstChild("Sign"), fr:FindFirstChild("Sign") } do
					if l then
						l:SetAttribute("Fixed", true)
					end
				end
			end
		end
		-- keyboard 1 .. 5
		local keySlot = frame(b, { Name = "Key", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(0, if P then 14 else 16), AutomaticSize = X, ZIndex = 3 })
		self.pickKeys = self.pickKeys or {}
		self.pickKeys[i] = keySlot
		self.pickButtons[i] = b
	end
	self.picker = pick
	self.pickIndex = 2
end

-- Key caps on the options only with a keyboard (touch: the buttons are the hint).
function Hud:pickerGlyphs()
	for i, slot in self.pickKeys or {} do
		for _, c in slot:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if self.ui.input == "Keyboard" then
			UIKit.keycap(slot, tostring(i), if self.ui.phone then 14 else 16, 1)
		end
	end
end

function Hud:pickerHighlight()
	local mode = self.ui.player and self.ui.player:GetAttribute("PoliceMode") or "None"
	for i, b in self.pickButtons do
		local on = self.ui.input == "Gamepad" and i == self.pickIndex
		b:SetAttribute("Selected", on)
		local lk = self.pickLocks and self.pickLocks[i]
		local locked = lk ~= nil and lockedFor(DIFFS[i], self.profile)
		if lk then
			lk.lock.Visible = locked
			lk.shade.Visible = locked
			lk.money.Visible = not locked
			if locked and lk.text then
				local d = ChaseCfg and ChaseCfg.Difficulty[DIFFS[i]]
				local p = self.profile
				local n = if ChaseCfg and ChaseCfg.upgradesShort then ChaseCfg.upgradesShort(d, type(p) == "table" and p.levels or nil, type(p) == "table" and p.owned or nil) else nil
				local s = if n then (tostring(n) .. (if n == 1 then "  MORE  UPGRADE" else "  MORE  UPGRADES")) else "UPGRADE  CAR"
				if lk.text.Text ~= s then
					lk.text.Text = s
				end
			end
		end
		UIKit.style(b, if DIFFS[i] == mode then "on" elseif locked then "disabled" else "ghost")
		b:SetAttribute("NoticeWhy", if locked then "upgrade" else nil) -- (a click on a locked one: UI/Notice)
	end
end

local ContextActionService = game:GetService("ContextActionService")
local GamepadService = game:GetService("GamepadService")
local PICK_KEYS = { Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.Escape }
for kc, i in PICK_NUMBERS do
	if i <= #DIFFS then
		table.insert(PICK_KEYS, kc)
	end
end
function Hud:openPicker(open: boolean)
	if open and self.ui.player and self.ui.player:GetAttribute("Cuffed") ~= nil then
		open = false
		UIKit.why(nil, "arrest") -- (UI/Notice: why POLICE did nothing)
	end
	if self.pickerOpen == open then
		return
	end
	self.pickerOpen = open
	self.picker.Visible = open
	UIKit.style(self.heatButton, if open then "on" else "danger")
	-- the controller cursor with the picker (2026-10-29, user: "on console when opening police section,
	-- make console controller crosshair open"): on a pad it opens over the current mode (PanelHost runs
	-- the cursor, the options turn Selectable so its A clicks them); it closes with the picker, and
	-- turning the cursor off (B / D-pad down) closes the picker (the watcher below)
	if not open and self.pickerCursor then
		self.pickerCursor = nil
		for _, b in self.pickButtons do
			b.Selectable = false
		end
		local ph = self:panels()
		if ph and ph.cursorOff and GamepadService.GamepadCursorEnabled then
			pcall(ph.cursorOff)
		end
	end
	if open then
		self.pickIndex = table.find(DIFFS, self.ui.player and self.ui.player:GetAttribute("PoliceMode") or "None") or 1
		self:pickerGlyphs()
		self:pickerHighlight()
		local ph = if self.ui.input == "Gamepad" then self:panels() else nil
		if ph and ph.cursorAt then
			for _, b in self.pickButtons do
				b.Selectable = true
			end
			local start = self.pickButtons[self.pickIndex] or self.pickButtons[1]
			local ok, on = pcall(ph.cursorAt, start)
			if ok and on then
				self.pickerCursor = true
			else
				for _, b in self.pickButtons do
					b.Selectable = false -- (no cursor: no pad, e.g. Studio)
				end
			end
		end
		if not self.pickerCursorWatch then
			self.pickerCursorWatch = GamepadService:GetPropertyChangedSignal("GamepadCursorEnabled"):Connect(function()
				if not GamepadService.GamepadCursorEnabled and self.pickerOpen and self.pickerCursor then
					self:openPicker(false)
				end
			end)
			table.insert(self.conns, self.pickerCursorWatch) -- (Hud:destroy disconnects it)
		end
		-- above DriveController (A = FLY while driving) while the picker is open
		ContextActionService:BindActionAtPriority("RoadsterPicker", function(_, state, input)
			if input.KeyCode == Enum.KeyCode.ButtonA and GamepadService.GamepadCursorEnabled then
				return Enum.ContextActionResult.Pass -- the cursor's own click on the option under it
			end
			if state ~= Enum.UserInputState.Begin then
				return Enum.ContextActionResult.Sink
			end
			local kc = input.KeyCode
			local n = PICK_NUMBERS[kc]
			if n and DIFFS[n] then
				self:choose(DIFFS[n])
			elseif kc == Enum.KeyCode.DPadLeft or kc == Enum.KeyCode.DPadRight then
				self.pickIndex = math.clamp(self.pickIndex + (if kc == Enum.KeyCode.DPadRight then 1 else -1), 1, #DIFFS)
				self:pickerHighlight()
			elseif kc == Enum.KeyCode.ButtonA then
				self:choose(DIFFS[self.pickIndex])
			else
				self:openPicker(false)
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 50, table.unpack(PICK_KEYS))
	else
		ContextActionService:UnbindAction("RoadsterPicker")
	end
end

function Hud:togglePicker()
	self:openPicker(not self.pickerOpen)
end

function Hud:choose(name: string)
	if lockedFor(name, self.profile) then
		UIKit.why(nil, "upgrade") -- (UI/Notice: UPGRADE YOUR CAR)
		return -- not unlocked yet (Difficulty.Unlock): the padlock stays, the picker stays open
	end
	self.lastChoice, self.lastChoiceAt = name, os.clock() -- the tutorial reads it (NO POLICE = declined)
	self:openPicker(false)
	pcall(self.ui.Net.send, "PoliceMode", name)
end

function Hud:buildCentre()
	local ui, P = self.ui, self.ui.phone
	-- "being caught": a red bar with a cuffs icon, only while a pull-over is under way
	local MW = if P then 200 else 260
	-- compact screens: the top row (cash bar left, POLICE..CAMERA + minimap right) can reach the
	-- centre, so the caught bar and the popups start under it
	local rowBottom = (self.topR or self.top) + ui:_t(if P then 38 else 40)
	local topY = if self.compact then math.max(self.top, rowBottom + 10) else self.top
	self.centreTop = topY
	local caught = frame(self.root, {
		Name = "Caught", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, topY),
		Size = UDim2.fromOffset(MW, if P then 30 else 36), BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(caught, "full")
	local ic = frame(caught, { Size = UDim2.fromOffset(if P then 30 else 36, if P then 30 else 36), Position = UDim2.fromOffset(if P then 6 else 8, 0) })
	UIKit.cuffsIcon(ic, if P then 20 else 24, C.red)
	local track = frame(caught, {
		BackgroundTransparency = 0, BackgroundColor3 = C.hair, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, if P then 42 else 50, 0.5, 0), Size = UDim2.new(1, -(if P then 54 else 64), 0, if P then 7 else 8),
	})
	corner(track, "full")
	self.caughtFill = frame(track, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromScale(0, 1) })
	corner(self.caughtFill, "full")
	self.caughtScale = new("UIScale", nil, caught)
	self.caught = caught

	-- the AIR multiplier (user: "when player flies in air you dont have the center bar ui thing
	-- having their multiplier count up", then "no card or backdrop on the multiplier and make it
	-- higher up"): floating gold number at the top centre, just under the top row's line
	-- (PC / console keep it under the old row line: the corner move of the top-right group must
	-- not move the air number)
	local airY = math.max(4, (if self.compact then (self.topR or self.top) else self.top) + ui:_t(if P then 38 else 40) + 6)
	local popY = airY
	if ui.tablet then
		-- tablets: the multiplier just under the caught bar's slot and the popups (NEAR MISS ...) right
		-- under it, both 1.5x (2026-10-29, user, iPad: "the x multiplier and bar on ipad is way too low",
		-- then "nearmiss popup and that text container is too low on ipad even with the x multi and bar
		-- looking good"; both sat 30 % down since the tablet pass: "the notification text up top isnt
		-- centered and is so high up and small")
		airY = topY + 36 + 10
		popY = airY
	end
	self:buildAirBar(airY) -- just under the top row's buttons
	self.popCol = frame(self.root, {
		-- phones: floating text just under the air multiplier (user: "on mobile make near miss and
		-- others no backdrop and place them higher like the x hud position")
		Name = "Popups", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then airY + 44 else topY + 50 + 72),
		Size = UDim2.fromOffset(0, 0), AutomaticSize = XY,
	})
	list(self.popCol, "y", 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	if ui.tablet then
		self.popCol.Position = UDim2.new(0.5, 0, 0, popY + math.floor(52 * (ui.tabletK or 1)) + 10)
		new("UIScale", { Scale = ui.tabletK or 1.5 }, self.popCol)
	end
	self.popBase = self.popCol.Position.Y.Offset -- (where the popups start without an event's bar over them: update moves them under one)

	local banner = frame(self.root, { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.32), AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), Visible = false })
	list(banner, "y", 8, Enum.HorizontalAlignment.Center)
	self.bannerTitle = label(banner, "", if P then 30 else 46, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 36 else 54), TextXAlignment = UIKit.CENTER, LayoutOrder = 1, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.5 })
	self.bannerRule = frame(banner, { BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.fromOffset(56, 3), LayoutOrder = 2 })
	self.subSize, self.subH = if P then 15 else 20, if P then 20 else 26
	self.bannerSub = label(banner, "", self.subSize, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromOffset(0, self.subH), TextXAlignment = UIKit.CENTER, LayoutOrder = 3, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.5 })
	-- result line under CAUGHT: + earned   - fined   = net
	local result = frame(banner, { Name = "Result", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 24 else 30), LayoutOrder = 4, Visible = false })
	list(result, "x", if P then 14 else 20, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local function part(color: Color3, order: number): any
		return label(result, "", if P then 16 else 21, F.display, color, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = order, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.5 })
	end
	self.resEarn, self.resFine, self.resNet = part(C.cyan, 1), part(C.red, 2), part(C.silver, 3)
	self.result = result
	self.bannerScale = new("UIScale", nil, banner)
	self.banner = banner
end

-- A gauge: tick ring + round core with an icon. Touch: the core is the button and holds
-- the word. Keyboard/gamepad: a key pill (glyph + word) sits under the ring.
function Hud:gauge(parent: Instance, kind: string, touch: boolean, coreD: number, right: number, bottom: number): any
	local ui, P = self.ui, self.ui.phone
	local T = if touch and (ui.tabletK or 1) > 1 then 1.3 else 1 -- tablets: ring, ticks and words grow with the core (1.3x, user)
	local ringD = if touch then coreD + math.floor((if P then 14 else 16) * T) else coreD
	local tickH = math.floor((if P then 6 else 8) * T)
	local rowH = if touch then 0 else (if P then 20 else 24)
	local pillW = if kind == "fly" then (if P then 100 else 118) else (if P then 72 else 84) -- FLY's key is SPACE
	local w = if touch then ringD else math.max(ringD, pillW)
	local root = frame(parent, {
		Name = WORDS[kind], AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -right, 1, -bottom),
		Size = UDim2.fromOffset(w, ringD + (if touch then 0 else rowH + 6)),
	})
	local scale = new("UIScale", nil, root)
	local centre = UDim2.new(0.5, 0, 0, ringD / 2)
	local _, ticks = UIKit.tickRing(root, ringD, 24, 3, tickH, centre)
	local cd = if touch then coreD else ringD - 2 * (tickH + 4)
	local core: any = new("TextButton", {
		Name = "Core", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(cd, cd),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = centre,
	}, root)
	corner(core, "full")
	local coreStroke = stroke(core, C.hair, 1.5)
	local isz = math.floor(cd * (if touch then 0.36 else 0.46))
	local ipos = UDim2.new(0.5, 0, 0.5, if touch then -math.floor(cd * 0.12) else 0)
	local icon
	if kind == "boost" then
		icon = UIKit.boostIcon(core, isz, C.silver, ipos)
	else
		icon = UIKit.flyIcon(core, isz, C.silver, ipos)
	end
	-- press/release: the ability runs while held
	local function press(down: boolean)
		ui:_drive("setHold", HOLDS[kind], down)
	end
	local secs = label(core, "", if touch then math.floor((if P then 17 else 19) * T) else (if P then 13 else 16), F.display, C.silver, {
		TextXAlignment = UIKit.CENTER, Visible = false, Size = UDim2.new(1, 0, 0, math.floor(24 * T)), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, if touch then -math.floor(cd * 0.08) else 0),
	})
	local word
	if touch then
		-- the word: GAS / BRAKE's size and look (TouchControls.wordSize of this ring, white; 2026-10-31,
		-- user: "for fly and boost make text consistent to brake and gas"; was 9 / 10 x T, silver)
		local ws = TouchControls.wordSize(ringD)
		word = label(core, WORDS[kind], ws, F.display, C.white, {
			TextXAlignment = UIKit.CENTER, Size = UDim2.new(1, 0, 0, ws + 4), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, math.floor(cd * 0.25)),
			TextTransparency = TouchControls.WORD_TRANSPARENCY,
		})
		-- the press follows its own touch: released when THAT touch ends anywhere (the finger slid
		-- off, the HUD hid or rebuilt under it), not only by an InputEnded on the button (2026-10-26,
		-- user: "the car keeps flying with me touching nothing"), or when the window loses focus;
		-- in Studio's emulator also by the next click and after a focusing click (EMULATED)
		local holding: InputObject? = nil
		local heldAt = 0
		local watch: { RBXScriptConnection } = {}
		local function release()
			for _, cn in watch do
				cn:Disconnect()
			end
			table.clear(watch)
			if holding then
				holding = nil
				press(false)
			end
		end
		local function ends(input: InputObject): boolean
			local h = holding
			return h ~= nil and (input == h or input.UserInputType == Enum.UserInputType.MouseButton1 and h.UserInputType == Enum.UserInputType.MouseButton1)
		end
		local function pointer(input: InputObject): boolean
			return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
		end
		core.InputBegan:Connect(function(input: InputObject)
			if pointer(input) then
				holding = input
				heldAt = os.clock()
				press(true)
				self:kick(scale, 0.94)
				if #watch == 0 then
					table.insert(watch, UserInputService.InputEnded:Connect(function(i: InputObject)
						if ends(i) then
							release()
						end
					end))
					table.insert(watch, UserInputService.WindowFocusReleased:Connect(release))
					if EMULATED then
						table.insert(watch, UserInputService.InputBegan:Connect(function(i: InputObject)
							if holding and i ~= holding and pointer(i) then
								release()
							end
						end))
					end
					table.insert(watch, RunService.Heartbeat:Connect(function()
						local h = holding
						if not h or h.UserInputState == Enum.UserInputState.End or h.UserInputState == Enum.UserInputState.Cancel or not core:IsDescendantOf(game)
							or (EMULATED and heldAt - focusedAt < FOCUS_TAP and os.clock() - heldAt > 0.12) then
							release()
						end
					end))
				end
			end
		end)
		core.InputEnded:Connect(function(input: InputObject)
			if ends(input) then
				release()
			end
		end)
	else
		local pill = frame(root, {
			Name = "Key", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = X,
			Size = UDim2.fromOffset(0, rowH), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal,
		})
		corner(pill, "full")
		pad(pill, 4, 10)
		list(pill, "x", 6)
		pill:SetAttribute("AllowKeyChips", true) -- PC: [SHIFT] BOOST / [SPACE] FLY (user)
		ui:_glyphSlot(pill, kind, rowH - 6, { LayoutOrder = 1 })
		word = label(pill, WORDS[kind], if P then 9 else 10, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		core.MouseButton1Down:Connect(function()
			press(true)
		end)
		core.MouseButton1Up:Connect(function()
			press(false)
		end)
		core.MouseLeave:Connect(function()
			if HOLDS[kind] then
				press(false)
			end
		end)
	end
	return { root = root, width = w, height = root.Size.Y.Offset, scale = scale, ticks = ticks, core = core, coreStroke = coreStroke, icon = icon, secs = secs, word = word, touch = touch }
end

-- OnFootController, required lazily (it may load after the UI).
function Hud:onFoot(method: string, ...: any): any
	if not self.ofc then
		local ok, mod = pcall(function()
			local controllers = script.Parent.Parent:FindFirstChild("Controllers")
			local m = controllers and controllers:FindFirstChild("OnFootController")
			return if m then require(m) else nil
		end)
		self.ofc = if ok then mod else nil
	end
	local fn = self.ofc and self.ofc[method]
	if type(fn) == "function" then
		local ok, result = pcall(fn, ...)
		if ok then
			return result
		end
	end
	return nil
end

-- Tablets: how far down the whole screen ENTER's centre sits (0.5 = the very middle, over the character)
local TABLET_ENTER_Y = 0.8

-- An ENTER button on the right edge: icon + one word (+ key glyph).
function Hud:contextButton(h: number, w: number): any
	local ui, P = self.ui, self.ui.phone
	local b = UIKit.button(self.context, {
		name = "Enter", style = "ghost", size = UDim2.fromOffset(w, h), radius = h // 2, selectable = false,
		onActivate = function()
			self:onFoot("press", "Enter", true)
		end,
	})
	b.LayoutOrder = 1
	b.Visible = false
	if ui.tablet then
		-- tablets: icon and word as one group in the middle of the button (2026-11-01, user: "make sure icon and
		-- text is centered too also on ipad only"). The door icon's ink starts 0.11 of its box in, so the group
		-- sits half that left; the word's capitals draw a touch low in their line, so its box ends 3 units early.
		local iconD = math.floor(h * 0.56)
		local group = frame(b, { Name = "Group", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(-math.floor(iconD * 0.055 + 0.5), 0), ZIndex = 2 })
		list(group, "x", math.floor(h * 0.12), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local iconSlot = frame(group, { Name = "IconSlot", Size = UDim2.fromOffset(iconD, iconD), LayoutOrder = 1, ZIndex = 2 })
		UIKit.doorIcon(iconSlot, iconD, C.silver, false)
		local word = label(group, "ENTER", 14, F.display, C.silver, {
			Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2,
		})
		pad(word, 0, 0, 0, 3)
	else
		local iconSlot = frame(b, { Name = "IconSlot", Size = UDim2.fromOffset(h, h), Position = UDim2.fromOffset(math.floor(h * 0.12), 0), ZIndex = 2 })
		UIKit.doorIcon(iconSlot, math.floor(h * 0.56), C.silver, false)
		label(b, "ENTER", if P then 13 else 14, F.display, C.silver, {
			Name = "Word", Position = UDim2.fromOffset(math.floor(h * 1.1), 0), Size = UDim2.new(1, -math.floor(h * 1.1) - 8, 1, 0), ZIndex = 2,
		})
	end
	b:SetAttribute("AllowKeyChips", true) -- PC: [E] (user: "enter and e bind should be there too")
	ui:_glyphSlot(b, "enter", if P then 15 else 17, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -math.floor(h * 0.35), 0.5, 0), ZIndex = 3 })
	UIKit.style(b)
	return b
end

function Hud:buildContext()
	local ui, P = self.ui, self.ui.phone
	local T = ui.tabletK or 1
	local h = math.floor(ui:_t(if P then 50 else 54) * T)
	local w = math.floor((if P then 150 else 170) * T)
	local col = frame(self.root, {
		Name = "Context", AnchorPoint = if ui.tablet then Vector2.new(0.5, 0.5) else Vector2.new(1, 0.5),
		Position = if ui.tablet then UDim2.fromScale(0.5, 0.5) else UDim2.new(1, -self.mR, 0.5, if P then -8 else 0),
		Size = UDim2.fromOffset(w, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	list(col, "y", if P then 8 else 10, Enum.HorizontalAlignment.Right)
	self.context = col
	self.enterButton = self:contextButton(h, w)
	self:buildCallCar()
	self:buildEye()
end

-- CALL CAR (user: "make it so you can spawn in the vehicle when you get too far from it"):
-- bottom-right on foot while the server says your car is far (attribute CarFar), sized like
-- FLY, the car icon (ProgressConfig.Icons.callCar, else drawn), a key chip (C), and a ring that
-- fills as the cooldown (CallCarReadyAt, server time) runs out. Fires CallCar (OnFootController).
function Hud:buildCallCar()
	local ui, P = self.ui, self.ui.phone
	local touch = ui.input == "Touch"
	local T = if touch and (ui.tabletK or 1) > 1 then 1.3 else 1 -- tablets: 1.3x (user: "a little big" at 1.5x)
	local coreD = math.floor((if touch then (if P then 76 else 84) else (if P then 62 else 72)) * T)
	local ringD = coreD + math.floor((if P then 14 else 16) * T)
	local rowH = if touch then 0 else (if P then 20 else 24)
	local root = frame(self.root, {
		Name = "CallCar", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -(self.mR + 6), 1, -(self.m + 6)),
		Size = UDim2.fromOffset(math.max(ringD, 90), ringD + (if touch then 0 else rowH + 6)), Visible = false, ZIndex = 4,
	})
	local scale = new("UIScale", nil, root)
	local centre = UDim2.new(0.5, 0, 0, ringD / 2)
	local _, ticks = UIKit.tickRing(root, ringD, 24, 3, if P then 6 else 8, centre)
	local core: any = new("TextButton", {
		Name = "Core", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(coreD, coreD),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = centre,
	}, root)
	corner(core, "full")
	local coreStroke = stroke(core, C.cyan, 2)
	local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	local iconCall, iconDespawn
	if okIcons then
		local iconPos = UDim2.new(0.5, 0, 0.5, if touch then -math.floor(coreD * 0.08) else 0)
		iconCall = ShopIcons.draw("callCar", core, math.floor(coreD * 0.5), C.silver, iconPos)
		iconDespawn = ShopIcons.draw("despawnCar", core, math.floor(coreD * 0.5), C.silver, iconPos)
		iconDespawn.Visible = false
	end
	local word
	if touch then
		word = label(core, "CAR", math.floor((if P then 10 else 11) * T), F.display, C.silver, {
			TextXAlignment = UIKit.CENTER, Size = UDim2.new(1, 0, 0, math.floor(14 * T)), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, math.floor(coreD * 0.27)),
		})
	else
		local pill = frame(root, {
			Name = "Key", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = X,
			Size = UDim2.fromOffset(0, rowH), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal,
		})
		corner(pill, "full")
		pad(pill, 4, 10)
		list(pill, "x", 6, nil, Enum.VerticalAlignment.Center)
		pill:SetAttribute("AllowKeyChips", true) -- PC: [C] CAR; gamepad: the Y glyph (user)
		ui:_glyphSlot(pill, "call", rowH - 6, { LayoutOrder = 1 })
		word = label(pill, "CAR", if P then 9 else 10, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	end
	core.Activated:Connect(function()
		UIKit.sound("click")
		self:kick(scale, 0.92)
		self:onFoot("press", "Call", true)
	end)
	self.call = {
		root = root, ticks = ticks, core = core, stroke = coreStroke, lit = -1, mode = "call",
		iconCall = iconCall, iconDespawn = iconDespawn, word = word,
	}
	-- gamepad: Y calls the car while the button shows (on foot, so the drive mode's Y is free)
	game:GetService("ContextActionService"):BindActionAtPriority("RoadsterCallCarPad", function(_, state)
		if state == Enum.UserInputState.Begin and root.Parent and root.Visible then
			self:kick(scale, 0.92)
			self:onFoot("press", "Call", true)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 2, Enum.KeyCode.ButtonY)
	table.insert(self.conns, {
		Disconnect = function()
			game:GetService("ContextActionService"):UnbindAction("RoadsterCallCarPad")
		end,
	})
end

function Hud:stepCallCar(onFoot: boolean)
	local c = self.call
	if not c then
		return
	end
	local player = self.ui.player
	-- two states (2026-10-23, user: "when you are close to a vehicle, the car button becomes
	-- despawn button for the car"): CALL CAR while the server's CarFar is set (far / no car),
	-- DESPAWN while CarNear is set (close, on foot, no chase); hidden otherwise
	local far = player and player:GetAttribute("CarFar") == true
	-- (DESPAWN shows in the tutorial too since 2026-11-07, the regular HUD: a press there says FINISH THE TUTORIAL and keeps the
	-- car, OnFootController / CharacterService)
	local near = player and player:GetAttribute("CarNear") == true and (player:GetAttribute("Heat") or 0) <= 0
	local show = onFoot and (far or near) and not (self.hidden and self.ui.input ~= "Touch")
	self.ui:_put(c.root, "Visible", show == true)
	if not show then
		return
	end
	local mode = if far then "call" else "despawn"
	if mode ~= c.mode then
		c.mode = mode
		c.lit = -1
		if c.iconCall then
			c.iconCall.Visible = mode == "call"
		end
		if c.iconDespawn then
			c.iconDespawn.Visible = mode == "despawn"
		end
		if c.word then
			c.word.Text = if mode == "call" then "CAR" else "DESPAWN"
		end
		c.root.Name = if mode == "call" then "CallCar" else "DespawnCar"
	end
	if mode == "despawn" then
		-- no cooldown: the ring stays lit, red
		if c.lit ~= -2 then
			c.lit = -2
			for _, t in c.ticks do
				t.BackgroundColor3 = C.red
			end
			c.stroke.Color = C.red
			c.core.BackgroundTransparency = 0.2
		end
	end
	-- touch: stand left of Roblox's own jump button (it owns the bottom-right corner on foot);
	-- re-aligned twice a second (the layout reads are costly; the button only moves on a resize)
	local clock = os.clock()
	if self.ui.input == "Touch" and (not c.alignAt or clock - c.alignAt > 0.5) then
		c.alignAt = clock
		local tg = player:FindFirstChildOfClass("PlayerGui")
		local jb = tg and tg:FindFirstChild("TouchGui") and tg.TouchGui:FindFirstChild("JumpButton", true)
		if jb and jb:IsA("GuiObject") and jb.Visible then
			local s = math.max(0.01, self.ui.scale or 1)
			local ra = self.root.AbsolutePosition
			local x = (jb.AbsolutePosition.X - ra.X) / s - 12
			local y = (jb.AbsolutePosition.Y + jb.AbsoluteSize.Y - ra.Y) / s
			c.root.AnchorPoint = Vector2.new(1, 1)
			self.ui:_put(c.root, "Position", UDim2.fromOffset(math.floor(x), math.floor(y)))
		end
	end
	if mode ~= "call" then
		return
	end
	local readyAt = num(player:GetAttribute("CallCarReadyAt"))
	local left = readyAt - workspace:GetServerTimeNow()
	local cd = 15
	local frac = if left > 0 then math.clamp(1 - left / cd, 0, 1) else 1
	local count = #c.ticks
	local lit = math.floor(frac * count + 1e-6)
	if lit ~= c.lit then
		c.lit = lit
		local ready = lit >= count
		for i, t in c.ticks do
			t.BackgroundColor3 = if i <= lit then (if ready then C.cyan else C.silver) else C.hair
		end
		c.stroke.Color = if ready then C.cyan else C.hair
		c.core.BackgroundTransparency = if ready then 0.2 else 0.45
	end
end

-- HIDE HUD (settings): the eye that brings it back, top-left, only while hidden.
function Hud:buildEye()
	local ui = self.ui
	local d = math.floor(ui:_t(if ui.phone then 34 else 38) * (ui.tabletK or 1))
	local b = UIKit.button(self.root, {
		name = "ShowHud", style = "ghost", size = UDim2.fromOffset(d, d), radius = d // 2, selectable = false,
		pos = UDim2.fromOffset(self.m, self.top),
		onActivate = function()
			local ok, SC = pcall(function()
				return require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("SettingsController") :: any)
			end)
			if ok and SC then
				SC.set("hideHud", false)
			end
		end,
	})
	local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
	if okIcons then
		ShopIcons.draw("eye", b, math.floor(d * 0.6), C.silver)
	end
	UIKit.style(b)
	b.BackgroundTransparency = 0.55
	b.Visible = false
	b.ZIndex = 10
	self.eye = b
end

-- HIDE HUD hides ALL of the HUD but the eye (2026-10-23, user: "for disableing ui disable all the
-- hud including pedals etc"): every other child of the HUD root moves into one CanvasGroup at the
-- same place and size with GroupTransparency 1. Nothing is drawn, but every control keeps its
-- exact touch zone and still works (transparency never blocks input; Visible = false would), so a
-- player can still drive by touch while recording. The non-driving groups (cash bar, left column,
-- top-right row, minimap) are also Visible = false as before, so their buttons can't be hit by
-- accident. Back: everything returns to the root. Keyboard / gamepad are untouched.
-- Roblox's own on-foot thumbstick + jump button (PlayerGui.TouchGui.TouchControlFrame) get the
-- same treatment: the frame moves into an invisible CanvasGroup inside TouchGui and keeps working.
function Hud:ghostTouchGui(on: boolean)
	pcall(function()
		local pg = self.ui.player and self.ui.player:FindFirstChildOfClass("PlayerGui")
		local tg = pg and pg:FindFirstChild("TouchGui")
		if not tg then
			return
		end
		local cg = tg:FindFirstChild("HiddenTouch")
		local tcf = tg:FindFirstChild("TouchControlFrame") or (cg and cg:FindFirstChild("TouchControlFrame"))
		if not tcf then
			return
		end
		if on then
			if not cg then
				cg = new("CanvasGroup", {
					Name = "HiddenTouch", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
					GroupTransparency = 1,
				}, tg)
			end
			if tcf.Parent ~= cg then
				tcf.Parent = cg
			end
		elseif cg then
			tcf.Parent = tg
			cg:Destroy()
		end
	end)
end

function Hud:setGhost(on: boolean)
	if on and self.ui.input == "Touch" then
		self:ghostTouchGui(true) -- (cheap: only moves the frame when it isn't in the group yet)
	end
	if (self.ghosted == true) == on then
		if on then
			-- anything made directly under the root while hidden (a new popup) joins the ghost
			for _, ch in self.root:GetChildren() do
				if ch ~= self.ghost and ch ~= self.eye and ch:IsA("GuiObject") then
					ch.Parent = self.ghost
				end
			end
		end
		return
	end
	self.ghosted = on
	if on then
		if not self.ghost then
			self.ghost = new("CanvasGroup", {
				Name = "HiddenHud", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
				GroupTransparency = 1, ZIndex = 1,
			})
		end
		self.ghost.Parent = self.root
		for _, ch in self.root:GetChildren() do
			if ch ~= self.ghost and ch ~= self.eye and ch:IsA("GuiObject") then
				ch.Parent = self.ghost
			end
		end
	elseif self.ghost then
		for _, ch in self.ghost:GetChildren() do
			ch.Parent = self.root
		end
		self.ghost.Parent = nil
	end
	if not on then
		self:ghostTouchGui(false)
	end
end

-- Touch flight joystick (user: "the middle of the joystick when player is flying on touch control
-- needs to be exactly where the left and right ball is, and make the overall joystick bigger"):
-- centred on the steering ball (TouchControls anchors the pad on it), 1.3x the old size (old =
-- 1.15 x the pad height) where it fits, else as big as fits round the ball. While flying the cash
-- bar slides right beside the joystick and the SHOP / QUESTS / SETTINGS column rises above it, so
-- nothing overlaps; both slide back on landing.
-- Touch flight joystick (user: "the middle of the joystick when player is flying on touch control
-- needs to be exactly where the left and right ball is, and make the overall joystick bigger"):
-- centred on the steering ball (TouchControls anchors the pad on it), 1.3x the old size (old =
-- 1.15 x the pad height), capped by the screen edges. Only the SHOP / QUESTS / SETTINGS column
-- rises out of its way (as before); nothing else moves for it (user: "dont adjust the money hud
-- ... it should stay not move when the thing covers it"): the cash bar and speed pill keep their
-- places and may sit under it.
function Hud:padLift(): number
	return 0 -- (was: tablets stood the pad higher to make room; removed with the other dodges)
end

function Hud:planFlight()
	-- measured in screen pixels at the switch: the touch layer has its own UIScale on phones
	-- (SettingsController), so pad units are not HUD units
	local tc, ui = self.touch, self.ui
	if not tc or not tc.pad or tc.pad.AbsoluteSize.Y <= 0 then
		return nil
	end
	local pad = tc.pad
	local k = pad.AbsoluteSize.Y / tc.ph -- px per pad unit (the pad is at its ground size here)
	local sc = ui.scale or 1 -- px per HUD unit
	local rootPos, rootSize = self.root.AbsolutePosition, self.root.AbsoluteSize
	local c = pad.AbsolutePosition + pad.AbsoluteSize / 2 -- the ball's centre
	local gap = 6 * sc
	local edge = math.max(4, self.m * 0.5) * sc
	local Dp = math.min(tc.ph * FLY_JOY_K * k, 2 * (c.X - rootPos.X - edge), 2 * (rootPos.Y + rootSize.Y - c.Y - edge))
	-- the SHOP / QUESTS / SETTINGS column rises out of the joystick's way as far as needed (never
	-- above its band; user: "keep shop quests setting as it was before"), and the joystick stays
	-- under it
	local sy = self.sideY
	local flyY
	if sy and sy.colH and self.side then
		local colPx = sy.colH * sc
		local bandTop = (if ui.phone then 6 else self.top)
		local topPx = math.max(rootPos.Y + bandTop * sc, math.min(rootPos.Y + sy.drive * sc, c.Y - Dp / 2 - gap - colPx))
		Dp = math.min(Dp, 2 * (c.Y - (topPx + colPx + gap)))
		flyY = math.floor((topPx - rootPos.Y) / sc)
	end
	Dp = math.max(pad.AbsoluteSize.Y, Dp)
	if sy then
		sy.fly = flyY
	end
	self.flyPlan = { D = math.floor(Dp / k), ball = c, Dpx = Dp }
	return self.flyPlan
end

function Hud:flightLayout(_on: boolean)
	-- nothing else moves when the joystick appears (see planFlight)
end

-- Tablets with Roblox's leaderboard on (UI:listCovers; the cutoff UI:listCut, where the picker's INSANE card
-- ended; 2026-11-01): the POLICE picker and the radio panel move LIST_CUT_INSET units left (user: "make the hard
-- right side where 5 star upgrade car is", "adjust the radio too for tablet only"), and FLY / BOOST / BRAKE /
-- GAS shrink a little toward the bottom-right corner, words and all (user: "make bottom right fly boost revers
-- and gas a little smaller, adjust text too, and move them down so its easier to use without being covered by
-- leaderboard"). With the list off everything is as it was.
local LIST_CLUSTER_K = 0.85
function Hud:applyListClear(covers: boolean)
	if self.foldPad then
		self.foldPad.PaddingRight = UDim.new(0, if covers then (self.ui.LIST_CUT_INSET or 0) else 0)
	end
	local cl = self.cluster
	if cl and cl.frame.Parent then
		local k = if covers then LIST_CLUSTER_K else 1
		cl.scale.Scale = k
		cl.frame.Size = UDim2.fromScale(1 / k, 1 / k)
		if self.speedPill then
			-- the speed pill stays just left of BRAKE
			local p = self.speedPill.Position
			self.speedPill.Position = UDim2.new(1, -(math.floor(cl.edge * k + 0.5) + cl.gap), p.Y.Scale, p.Y.Offset)
		end
	end
end

function Hud:buildBottom()
	local ui, P = self.ui, self.ui.phone
	local m = self.m
	local root = self.driveLayer
	self.gauges = {}
	if ui.input == "Touch" then
		local mR = self.mR
		local cashTop = (self.cashBottom or m) + (if self.cashBar then self.cashBar.Size.Y.Offset else 0) + 6
		-- BOOST right above GAS, FLY above BRAKE (user: "keep fly around where it is but move boost
		-- above the gas pedal"); MODE stood beside the pedals until the drive modes went (2026-10-28).
		-- GAS / BRAKE are round since 2026-10-31 (TouchControls: Roblox's jump button look), so
		-- pedalW / gasH / brakeH below are their diameters, sized from BOOST / FLY's ring (built first).
		local T = ui.tabletK or 1 -- tablets: 1.5x thumb buttons
		-- BOOST and FLY the same size (user: "make boost and fly same size for mobile / touch buttons")
		-- tablets: the round buttons 1.3x (not the full 1.5x; user: "sport fly and boost are a little
		-- big and the pedals on tablet are too small"); TouchControls.ringFor mirrors this
		local TB = if T > 1 then 1.3 else 1
		local fc = math.floor((if P then 84 else 92) * TB)
		local bc = fc
		local fly = self:gauge(root, "fly", true, fc, 0, 0)
		local boost = self:gauge(root, "boost", true, bc, 0, 0)
		local tc = TouchControls.new(ui, root, m, { padBottom = (if self.compact then cashTop else m) + self:padLift(), mR = mR, ring = boost.width }) -- the pad stands on the cash bar
		self.touch = tc
		local gapV, gapH = math.floor(10 * T), math.floor(10 * T)
		local pg = math.floor(10 * T) -- TouchControls' gap between the pedals
		-- BOOST: centred over the GAS pedal (right-most), just above its top
		local boostRight = mR + (tc.pedalW - boost.width) / 2
		boostRight = math.max(mR, boostRight)
		local boostBottom = m + tc.gasH + gapV
		boost.root.Position = UDim2.new(1, -boostRight, 1, -boostBottom)
		self.gauges = { boost = boost, fly = fly }
		-- FLY: just above BRAKE's top, right beside BOOST (gapH from it; 2026-10-31, user: "on tablet/mobile,
		-- place the fly a little more right since it was in perfect positions before": centred over the bigger
		-- round BRAKE it had moved ~30-45 units left of its old spot)
		local brakeW = tc.clusterW - tc.pedalW - pg
		local fy = m + tc.brakeH + gapV
		local boostLeft = boostRight + boost.width
		local fx = boostLeft + gapH
		local overlapsBoostY = fy < boostBottom + boost.height and fy + fly.height > boostBottom
		if not overlapsBoostY then
			fx = mR + tc.pedalW + pg + (brakeW - fly.width) / 2 -- (never beside BOOST: centred over BRAKE)
		end
		fly.root.Position = UDim2.new(1, -fx, 1, -fy)
		-- tablets: FLY, BOOST, BRAKE and GAS in one frame on the bottom-right corner, so with Roblox's
		-- leaderboard on they shrink toward the corner together (applyListClear; positions inside it unchanged)
		if ui.tablet then
			local cf = frame(root, { Name = "TouchCluster", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromScale(1, 1) })
			for _, o in { fly.root, boost.root, tc.gasBtn, tc.brakeBtn } do
				o.Parent = cf
			end
			self.cluster = { frame = cf, scale = new("UIScale", nil, cf), edge = mR + tc.clusterW, gap = math.floor(16 * T) }
		end
		-- Compact speed readout, bottom centre.
		local sp: any = frame(root, {
			Name = "Speed", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if P then 6 else 10)),
			AutomaticSize = X, Size = UDim2.fromOffset(0, math.floor((if P then 34 else 40) * T)), BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal,
		})
		corner(sp, "full")
		if ui.tablet then
			-- tablets: the pill grows to the LEFT from just left of the pedals (where MODE stood until
			-- 2026-10-28), so its drive strip never runs under the dial (it did in flight at the centre)
			sp.AnchorPoint = Vector2.new(1, 1)
			sp.Position = UDim2.new(1, -(mR + tc.clusterW + math.floor(16 * T)), 1, -10)
		end
		pad(sp, 14, 14)
		list(sp, "x", 6, nil, Enum.VerticalAlignment.Center)
		self.speedPill = sp
		self.speedLabel = label(sp, "0", math.floor((if P then 22 else 26) * T), F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		label(sp, "MPH", math.floor((if P then 9 else 10) * T), F.label, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		local strip = frame(sp, { Name = "Gears", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		self:buildGears(strip, math.floor((if P then 12 else 14) * T))
	else
		local D = if P then 112 else 150
		local dial = frame(root, { Name = "Speedometer", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -self.mR, 1, -m), Size = UDim2.fromOffset(D, D) })
		self.dial, self.dialShift = dial, D + 14
		local disc = UIKit.circle(dial, D - 6, { BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal })
		disc.ZIndex = 0
		local _, ticks = UIKit.tickRing(dial, D, 36, if P then 3 else 4, if P then 8 else 11, nil, -135, 135)
		self.dialTicks = ticks
		self.speedLabel = label(dial, "0", if P then 30 else 42, F.display, C.silver, { TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -4), Size = UDim2.new(1, 0, 0, if P then 34 else 48) })
		label(dial, "MPH", if P then 9 else 11, F.label, C.muted, { TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, if P then 14 else 20), Size = UDim2.new(1, 0, 0, 14) })
		-- the drive strip (R N D) sits in the dial's open bottom
		local strip = frame(dial, {
			Name = "Gears", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if P then -6 else -10),
			AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 16 else 20),
		})
		self:buildGears(strip, if P then 12 else 15)
		local fc, bc = if P then 62 else 76, if P then 54 else 64
		local x = self.mR + D + 14
		for _, kind in { "fly", "boost" } do
			local g = self:gauge(root, kind, false, if kind == "fly" then fc else bc, x, m)
			self.gauges[kind] = g
			x += g.width + 6
		end
		-- first person: these slide right into the speed dial's place (see firstPerson)
		self.fpShift = {}
		for _, g in { self.gauges.fly, self.gauges.boost } do
			if g and g.root then
				self.fpShift[g.root] = g.root.Position
			end
		end
	end
end

-- First person (user: the cluster covered the in-car centre screen, which already shows speed
-- and P R N D): keyboard / gamepad hide the speed dial and move BOOST / FLY (85 % size) up
-- above the screen, right-aligned; touch hides the bottom-centre speed pill (the pedals and
-- thumb buttons stay where the thumbs are).
function Hud:firstPerson(on: boolean)
	self.fpOn = on
	if self.dial then
		self.dial.Visible = not on
		for root, pos in self.fpShift or {} do
			if root.Parent then
				-- the centre screen fills the lower right in first person: the cluster goes above
				-- it (bottom edge at 58 % of the height) and right into the dial's place
				local lift = math.floor((self.ui.height or 720) * 0.42)
				root.Position = if on then UDim2.new(pos.X.Scale, pos.X.Offset + self.dialShift, pos.Y.Scale, pos.Y.Offset - lift) else pos
				-- the gauge's own UIScale (one per object; keyboard gauges never kick it)
				local sc = root:FindFirstChildOfClass("UIScale")
				if not sc then
					sc = new("UIScale", nil, root)
				end
				(sc :: UIScale).Scale = if on then 0.85 else 1
			end
		end
	end
end

-- Drive strip (user: "in the speedometer have the gears and indicate which gear its in and
-- maybe if its in neutral or reverse"): R N 1..n (n = CarFeelConfig.Gearbox.Ratios); since the
-- car became single-speed (2026-10-28, user: "make it so there arent gears anymore") one
-- forward ratio reads R N D like the cockpit screen's P R N D. The current one bright (cyan;
-- R red) and a little larger with a pop on each change, the rest dim.
-- DriveController.state().gear: -1 reverse, 0 neutral, 1.. forward.
function Hud:buildGears(parent: Instance, size: number)
	local n = 4
	local ok, CFC = pcall(function()
		return require(UIKit.Shared:WaitForChild("CarFeelConfig") :: any)
	end)
	if ok and type(CFC) == "table" and type(CFC.Gearbox) == "table" and type(CFC.Gearbox.Ratios) == "table" then
		n = #CFC.Gearbox.Ratios
	end
	list(parent, "x", math.max(3, math.floor(size * 0.3)), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	self.gearCells = {}
	local names = { [-1] = "R", [0] = "N", [1] = if n == 1 then "D" else nil }
	for g = -1, n do
		local l = label(parent, names[g] or tostring(g), size, F.display, C.dim, {
			Name = "Gear" .. g, AutomaticSize = X, Size = UDim2.new(0, 0, 1, 0), LayoutOrder = g + 2, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 1,
		})
		self.gearCells[g] = { label = l, scale = new("UIScale", nil, l) }
	end
	self.gearShown = nil
end

function Hud:setGear(gear: number)
	if not self.gearCells or self.gearShown == gear then
		return
	end
	self.gearShown = gear
	for g, c in self.gearCells do
		local on = g == gear
		c.label.TextColor3 = if on then (if g == -1 then C.red else C.cyan) else C.dim
		c.label.TextStrokeTransparency = if on then 0.6 else 1
		if on then
			c.scale.Scale = 1.5
			tween(c.scale, 0.25, { Scale = 1.2 }, Enum.EasingStyle.Back)
		else
			c.scale.Scale = 1
		end
	end
end

---------------------------------------------------------------------------------------------
-- Update
---------------------------------------------------------------------------------------------
function Hud:setGauge(g: any, frac: number, mode: string, secs: number?)
	local ui = self.ui
	local count = #g.ticks
	-- the ring shows the energy left (user: "if fly or boost isnt fully filled have it highlighted
	-- to the amount ... so it looks like it still can be used"): partial = usable, cyan ring to the
	-- amount, bright icon; charging = empty / cooling down only
	local lit = if mode == "ready" then count else math.max(if mode == "charging" then 0 else 1, math.floor(frac * count + 1e-6))
	local key = mode .. lit
	if g.key ~= key then
		local modeChanged = g.mode ~= mode
		g.key, g.mode = key, mode
		local on = if mode == "ready" or mode == "active" or mode == "partial" then C.cyan elseif mode == "charging" then C.silver else C.dim
		for i, t in g.ticks do
			t.BackgroundColor3 = if i <= lit then on else C.hair
		end
		if modeChanged then
			local active = mode == "active"
			g.core.BackgroundColor3 = if active then C.cyan else C.panel
			g.core.BackgroundTransparency = if active then 0.1 elseif mode == "off" then 0.5 else 0.2
			local usable = mode == "ready" or mode == "partial"
			g.coreStroke.Color = if usable or active then C.cyan else C.hair
			g.coreStroke.Thickness = if mode == "ready" then 2 else 1.5
			g.icon.Visible = mode ~= "charging"
			g.secs.Visible = mode == "charging"
			UIKit.tint(g.icon, if active then C.charcoal elseif usable then C.cyan else C.dim)
			if g.touch then
				-- GAS / BRAKE's word look: white (dark on the lit core while burning, grey while charging)
				g.word.TextColor3 = if active then C.charcoal elseif usable then C.white else C.muted
				g.word.TextTransparency = if usable and not active then TouchControls.WORD_TRANSPARENCY else 0
			else
				g.word.TextColor3 = if usable or active then C.silver else C.muted
			end
		end
	end
	if mode == "charging" and secs then
		ui:_put(g.secs, "Text", if secs >= 9.95 then string.format("%d", math.ceil(secs)) else string.format("%.1f", secs))
	end
end

-- (heist MISSION) phones, a chase quest: POLICE and its picker move under the minimap, right-aligned with it (below the DAILY
-- cell / day-night badge when those show there), so the chase bar has the top centre; on = false puts them back
function Hud:missionPolice(on: boolean)
	local mp = self.missionPoliceHolder
	if on == (mp ~= nil) then
		if mp then
			local mm = self.minimap and self.minimap.root
			local y = self.topR or self.top
			if mm then
				y = mm.Position.Y.Offset + mm.Size.Y.Offset
				for _, n in { "DayNight", "DailyCell" } do
					local g = mm.Parent and mm.Parent:FindFirstChild(n)
					if g and g:IsA("GuiObject") and g.Visible then
						y = math.max(y, g.Position.Y.Offset + g.Size.Y.Offset)
					end
				end
			end
			local want = UDim2.new(1, -self.mR, 0, y + 8)
			if mp.Position ~= want then
				mp.Position = want
			end
		end
		return
	end
	if on then
		local holder = frame(self.root, { Name = "MissionPolice", AnchorPoint = Vector2.new(1, 0), AutomaticSize = XY, Size = UDim2.fromOffset(0, 0), ZIndex = 3 })
		list(holder, "y", if self.ui.phone then 6 else 8, Enum.HorizontalAlignment.Right)
		self.missionPoliceWas = { heat = self.heatButton.Parent, heatOrder = self.heatButton.LayoutOrder, picker = self.picker.Parent, pickerOrder = self.picker.LayoutOrder }
		self.missionPoliceHolder = holder
		self.heatButton.LayoutOrder = 1
		self.heatButton.Parent = holder
		self.picker.LayoutOrder = 2
		self.picker.Parent = holder
		self:missionPolice(true) -- (placed)
	else
		local was = self.missionPoliceWas
		if was then
			self.heatButton.Parent = was.heat
			self.heatButton.LayoutOrder = was.heatOrder
			self.picker.Parent = was.picker
			self.picker.LayoutOrder = was.pickerOrder
		end
		if mp then
			mp:Destroy()
		end
		self.missionPoliceHolder, self.missionPoliceWas = nil, nil
	end
end

function Hud:step(t: number, dt: number): boolean
	local ui = self.ui
	local player = ui.player
	local cm = player and player:GetAttribute("ClientMode")
	local visible = (cm == nil or cm == "Driving" or cm == "OnFoot") and not (player and player:GetAttribute("TalkActive"))
	local driving = cm == nil or cm == "Driving"
	ui:_put(self.root, "Visible", visible)
	-- HIDE HUD (settings) hides the keyboard / gamepad driving cluster too; touch keeps its controls
	ui:_put(self.driveLayer, "Visible", driving and not (player and player:GetAttribute("SettingHideHud") == true and ui.input ~= "Touch"))
	if not visible or not driving then
		if self.touch and not self.touchReleased then
			self.touch:release()
			self.touchReleased = true
		end
		if not visible then
			return true
		end
	else
		self.touchReleased = false
	end
	self:placeCorner()
	-- context buttons
	local acts = self:onFoot("actions") or {}
	-- (ride: another player's passenger door; hidden while the police picker is open: on phones its
	-- second row reaches ENTER's corner, and nobody gets in mid-pick)
	ui:_put(self.enterButton, "Visible", (acts.enter == true or acts.ride ~= nil) and not self.pickerOpen)
	ui:_put(self.exitButton, "Visible", acts.exit == true)
	ui:_put(self.callButton, "Visible", false) -- replaced by the CALL CAR button bottom-right
	-- HIDE HUD (settings): nothing shows but the eye (setGhost below: the touch driving controls
	-- stay usable, invisible); the eye brings it back
	local hidden = player and player:GetAttribute("SettingHideHud") == true
	self.hidden = hidden
	for _, g in { self.cashBar, self.side, self.topRight, self.leftCol, self.minimap and self.minimap.root } do
		if g then
			ui:_put(g, "Visible", not hidden and not (player and player:GetAttribute("AdminRunHud") == true)) -- (Admin Abuse's run: nothing but driving)
		end
	end
	self:missionPolice(ui.phone == true and player ~= nil and player:GetAttribute("MissionChase") == true and not hidden) -- (heist MISSION: phones, a chase quest)
	-- EVENT BAR TOP 2026-11-28 (user: "for top bar on mobile move the police and radio so the bar and text can be placed higher up"):
	-- phones, while the RING RUN's bar asks for the top band (UI/AdminEventBar's attribute EventBarTop): the whole POLICE / RADIO /
	-- EXIT / CAMERA row (with what folds out under it) stands under the minimap, right-aligned with it, as a chase quest's POLICE
	-- does (missionPolice), and the answer TopBandFree lets the bar up. Otherwise the row's own place, frame for frame as before.
	local bandFree = ui.phone == true and player ~= nil and player:GetAttribute("EventBarTop") == true and self.topRight ~= nil
	if player and (player:GetAttribute("TopBandFree") == true) ~= bandFree then
		player:SetAttribute("TopBandFree", if bandFree then true else nil)
	end
	self.rowUnderMap = nil
	if self.topRight then
		local x = self:topRightX(self:coreListOn())
		if bandFree then
			x = -math.floor(self.mR + 0.5)
		end
		if x ~= self.topRightOffX then
			self.topRightOffX = x
			local p = self.topRight.Position
			self.topRight.Position = UDim2.new(p.X.Scale, x, p.Y.Scale, p.Y.Offset)
		end
		-- (2026-11-21, user, of the bank rob's bar on a tablet: "isnt up top like it is for the admin abuse . fix that so its higher up":
		-- a chase quest's bar with no room beside this row keeps the top centre and the row goes 8 px under it: MissionChaseBar's
		-- MissionBarPushRow = the bar's bottom, screen px; none = the row's own place)
		local push = player and player:GetAttribute("MissionBarPushRow")
		local wantY = self.topR
		if type(push) == "number" then
			wantY = math.max(wantY, math.ceil((push + 8 - self.root.AbsolutePosition.Y) / math.max(0.01, ui.scale or 1)))
		end
		if bandFree then -- EVENT BAR TOP 2026-11-28: under the minimap (and its day badge / DAILY cell; under a chase quest's POLICE)
			local mm = self.minimap and self.minimap.root
			local y = self.topR or self.top
			if mm then
				y = mm.Position.Y.Offset + mm.Size.Y.Offset
				for _, n in { "DayNight", "DailyCell" } do
					local g = mm.Parent and mm.Parent:FindFirstChild(n)
					if g and g:IsA("GuiObject") and g.Visible then
						y = math.max(y, g.Position.Y.Offset + g.Size.Y.Offset)
					end
				end
			end
			local mp = self.missionPoliceHolder
			if mp and self.heatButton then
				y = math.max(y, mp.Position.Y.Offset + self.heatButton.Size.Y.Offset)
			end
			wantY = y + 8
			self.rowUnderMap = wantY
		end
		local p = self.topRight.Position
		if p.Y.Offset ~= wantY then
			self.topRight.Position = UDim2.new(p.X.Scale, p.X.Offset, 0, wantY)
		end
	end
	-- tablets: clear of Roblox's leaderboard while it is on (UI:listCovers, read twice a second)
	local covers = ui:listCovers()
	if covers ~= self.listCovered then
		self.listCovered = covers
		self:applyListClear(covers)
	end
	if self.eye then
		ui:_put(self.eye, "Visible", hidden == true)
	end
	self:setGhost(hidden == true)
	if self.speedPill then
		ui:_put(self.speedPill, "Visible", not hidden and not self.fpOn)
	end
	self:stepCallCar(cm == "OnFoot")
	-- The vertical centre of the WHOLE screen in HUD-root units: the HUD root starts under Roblox's
	-- topbar, so its own middle reads low by half the topbar. Full screen = the back layer
	-- (ScreenInsets None); its centre in the shared GUI space is fullH / 2 - the topbar inset.
	-- Worked out twice a second, not every frame (2026-10-25 perf pass: reading AbsolutePosition
	-- / AbsoluteSize forces a layout of the changing HUD, ~3.7 ms per second in Studio); it only
	-- changes when the screen does.
	local clock = os.clock()
	if not self.centreAt or clock - self.centreAt > 0.5 then
		self.centreAt = clock
		local fullH = if ui.backGui then ui.backGui.AbsoluteSize.Y else 0
		if fullH > 0 then
			local okI, inset = pcall(function()
				return game:GetService("GuiService"):GetGuiInset()
			end)
			local insetY = if okI and typeof(inset) == "Vector2" then inset.Y else 0
			local unit = math.max(0.01, ui.scale or 1)
			self.centreUnits = (fullH / 2 - insetY - self.root.AbsolutePosition.Y) / unit
			self.centreXUnits = (ui.backGui.AbsolutePosition.X + ui.backGui.AbsoluteSize.X / 2 - self.root.AbsolutePosition.X) / unit
			self.tabletEnterY = (fullH * TABLET_ENTER_Y - insetY - self.root.AbsolutePosition.Y) / unit
		else
			self.centreUnits, self.centreXUnits, self.tabletEnterY = nil, nil, nil
		end
	end
	local centreUnits = self.centreUnits
	-- ENTER on touch: on that centre too (user 2026-10-25: "on mobile make the enter button for car
	-- on right height centered"; the HUD root's middle, minus 8 on phones, read ~half a topbar low).
	-- Tablets: the middle of the screen across, lower down (2026-11-01, user: "On tablet only, make it so the enter
	-- vehicle is centered in the middle", then "not perfectly center on screen just centered position but lower")
	if self.context and ui.tablet then
		if self.tabletEnterY and self.centreXUnits then
			local x, y = math.floor(self.centreXUnits + 0.5), math.floor(self.tabletEnterY + 0.5)
			if self.contextX ~= x or self.contextY ~= y then
				self.contextX, self.contextY = x, y
				self.context.Position = UDim2.fromOffset(x, y)
			end
		end
	elseif self.context and ui.input == "Touch" and centreUnits then
		local y = math.floor(centreUnits + 0.5)
		-- ENTER CLEAR 2026-11-26 (user: "on mobile for the run -> you move the police button -> it covers the enter vehicle button make
		-- it so that it doesnt cover the vehiccle button on mobile when running"): a chase quest on a phone has POLICE under the
		-- minimap (missionPolice), on this same right edge; on a phone's short screen it reaches down over ENTER. While the two
		-- would meet, ENTER keeps its height (user 2026-10-25: "on right height centered") and stands just LEFT of POLICE; it goes
		-- back to the edge when the quest ends. Not moved down: Roblox's own jump button is under it on a phone. (POLICE's picker
		-- is never open with ENTER: ENTER hides while it is.) From the buttons' own design-pixel boxes: no Absolute* read.
		local x = self.mR
		local mp = self.missionPoliceHolder
		if mp and self.heatButton and self.enterButton then
			local top = mp.Position.Y.Offset
			local half = self.enterButton.Size.Y.Offset / 2
			if top - 8 < y + half and top + self.heatButton.Size.Y.Offset + 8 > y - half then
				x = self.mR + self.heatButton.Size.X.Offset + 8
			end
		end
		-- EVENT BAR TOP 2026-11-28: the same for the whole row while it stands under the minimap (its shown buttons' own widths)
		local rowY = self.rowUnderMap
		local row = rowY and self.topRight and self.topRight:FindFirstChild("Buttons")
		if row and self.enterButton then
			local half = self.enterButton.Size.Y.Offset / 2
			local rh = (row :: any).Size.Y.Offset
			if rowY - 8 < y + half and rowY + rh + 8 > y - half then
				local w, n = 0, 0
				for _, c in row:GetChildren() do
					if c:IsA("GuiObject") and c.Visible then
						w += c.Size.X.Offset
						n += 1
					end
				end
				x = math.max(x, self.mR + w + math.max(0, n - 1) * 8 + 8)
			end
		end
		if self.contextY ~= y or self.contextX ~= x then
			self.contextY, self.contextX = y, x
			self.context.Position = UDim2.new(1, -x, 0, y)
		end
	end
	-- the left column: above the steering pad while driving, centred on foot (smooth)
	local sy = self.sideY
	if sy and self.side then
		-- (pinned: tablets with the minimap under the column keep it there on foot too, placeTabletMap)
		if sy.colH and (ui.height or 0) > 0 and not sy.pinned then
			-- on foot QUESTS sits on the vertical centre of the WHOLE screen (user, 10-23: "on mobile
			-- when out of car the left side hud isnt centered")
			local top = (centreUnits or ui.height / 2) - sy.colH / 2 + (sy.iconOff or 0)
			-- never above the top band or below the safe area
			local bandTop = if ui.phone then 6 else self.top
			top = math.clamp(top, bandTop, math.max(bandTop, ui.height - sy.colH - 4))
			sy.foot = math.floor(top + 0.5)
		end
		local want = if driving and cm == "Driving" then sy.drive else sy.foot
		if self.touch and self.touch.flight and sy.fly and driving and cm == "Driving" then
			want = sy.fly -- flying: up out of the joystick's way (the column only; nothing else moves)
		end
		if sy.target ~= want then
			sy.target = want
			tween(self.side, 0.35, { Position = UDim2.fromOffset(self.sideX or self.m, want) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		end
	end
	self:stepCol2() -- CREW / RACES / REWARD: their dots (4 Hz)
	-- CAMERA also while riding along as a passenger (CameraController follows that car)
	ui:_put(self.cameraButton, "Visible", driving or (player ~= nil and player:GetAttribute("Seat") == "PassengerSeat"))
	local now = os.clock()
	local textDue = now - self.textAt >= 0.1
	if textDue then
		self.textAt = now
	end
	local a = self.attrs
	if now - self.attrAt >= 1 / 15 and player then
		self.attrAt = now
		for _, name in { "Heat", "ChaseDifficulty", "ChaseTime", "ChaseEarned", "ChaseFine", "PullOver", "Arrest", "PullTimes" } do
			a[name] = player:GetAttribute(name)
		end
		self.minimap:update(math.floor(num(a.Heat)))
	end
	-- live chase rate on the police picker (2026-10-24, user: "default hard is +25/s and normal
	-- +12/s they dont update like they should since i actually get 45"): the pot's rate grows each
	-- minute of a chase and driving pays x StuntMult into it, so during a chase the active mode
	-- shows what EARNED really grows by (averaged over ~2 s); otherwise its starting rate
	if textDue and self.pickRate then
		local earned, rs = num(a.ChaseEarned), self.rateSample
		if num(a.ChaseTime) <= 0 then
			self.rateSample, self.liveRate = nil, nil
		elseif not rs or earned < rs.e then
			self.rateSample = { t = now, e = earned }
		elseif now - rs.t >= 2 then
			self.liveRate = (earned - rs.e) / (now - rs.t)
			self.rateSample = { t = now, e = earned }
		end
		local mode = player and player:GetAttribute("PoliceMode")
		for name, r in self.pickRate do
			local v = if name == mode and self.liveRate then self.liveRate else r.base
			ui:_put(r.label, "Text", UIKit.commas(math.floor(v + 0.5)))
		end
	end
	-- (NORMAL's card showed the tutorial chase's $10 fine before the first catch for an hour on 2026-10-29;
	-- user: "normal still says -10", "make tutorial regular since it will be consistent")
	if now - self.radioAt >= 0.2 then
		self.radioAt = now
		self.radio:refresh()
	end
	local state = ui:_drive("state")
	-- touch: the steering pad becomes a 2D joystick while flying, back to the pad on landing
	if self.touch and type(state) == "table" then
		local fl = self.touch.flight
		local want = state.flying == true or (fl == true and state.airborne == true and state.grounded ~= true)
		if want ~= (fl == true) then
			local plan = if want then self:planFlight() else self.flyPlan
			self.touch:setFlight(want, plan and plan.D)
			self:flightLayout(want)
		end
	end
	if type(state) ~= "table" then
		state = {}
	end
	local chase = num(a.Heat) > 0
	-- touch: BRAKE reads REVERSE while the car stands still or rolls backward (2026-10-31, user: "brake text
	-- should change to Reverse when stationary/reversing"); the pedal is the same (brake, then reverse)
	if self.touch and textDue then
		self.touch:setBrakeWord(num(state.forward) < 1.5)
	end

	-- Speed.
	local speed = math.max(0, num(state.speed))
	local mph = math.floor(speed * (self.Config.MphPerStud or 1.25) + 0.5)
	if textDue then
		ui:_put(self.speedLabel, "Text", tostring(mph))
	end
	self:setGear(math.floor(num(state.gear)))
	if self.dialTicks then
		local count = #self.dialTicks
		local lit = math.clamp(math.floor(speed / math.max(1, self.stats.topSpeed) * count + 0.5), 0, count)
		local key = lit .. (if state.boostActive then "b" else "")
		if self.dialKey ~= key then
			self.dialKey = key
			local redFrom = math.floor(count * 0.85)
			for i, tk in self.dialTicks do
				tk.BackgroundColor3 = if i > lit then C.hair elseif state.boostActive then C.cyan elseif i > redFrom then C.red else C.silver
			end
		end
	end

	-- Gauges.
	local g = self.gauges
	-- held abilities: the ring shows the meter; lit while in use
	for kind, active in { boost = state.boostBurning == true, fly = state.flying == true } do -- (FLY's weaker boost doesn't light BOOST's ring)
		local meter = math.clamp(if state[kind .. "Meter"] == nil then 1 else num(state[kind .. "Meter"]), 0, 1)
		if active then
			self:setGauge(g[kind], meter, "active")
		elseif meter >= 0.999 then
			self:setGauge(g[kind], 1, "ready")
		elseif meter > 0.03 then
			self:setGauge(g[kind], meter, "partial") -- some energy: usable, ring to the amount
		else
			self:setGauge(g[kind], meter, "charging")
		end
	end
	-- (no ready pulse on the gauges: user "stop scaling up the space rocket hud")

	-- Chase panel.
	local stars = 0
	if chase then
		stars = starsOf(a.ChaseDifficulty)
	end
	if self.heatShown ~= stars then
		self.heatShown = stars
		for i, b in self.heatBars do
			b.TextColor3 = if i <= stars then C.red else C.dim
		end
	end
	ui:_put(self.heatRow, "Visible", chase)
	ui:_put(self.earnRow, "Visible", chase and not (player and player:GetAttribute("MissionChase") == true)) -- (heist MISSION: a chase quest has no EARNED)
	ui:_put(self.fineRow, "Visible", chase and not (player and player:GetAttribute("MissionChase") == true)) -- (heist MISSION: a chase quest has no FINE either)
	ui:_put(self.panel, "Visible", chase)
	local menuStyle = if chase then "disabled" else "ghost"
	if self.menuButton and self.menuButton:GetAttribute("Style") ~= menuStyle then
		UIKit.style(self.menuButton, menuStyle)
	end
	local active = player and player:GetAttribute("PoliceMode") ~= nil and player:GetAttribute("PoliceMode") ~= "None"
	if self.modeShown ~= active then
		self.modeShown = active
		-- the POLICE button's star is lit while a police mode is on
		for _, d in self.heatButton:GetDescendants() do
			if d:IsA("TextLabel") and d.Text == UIKit.STAR then
				d:SetAttribute("Fixed", true)
				d.TextColor3 = if active then C.red else C.dim
			end
		end
	end
	if textDue then
		ui:_put(self.chaseTime, "Text", UIKit.time(a.ChaseTime))
		ui:_put(self.earnValue, "Text", UIKit.commas(math.floor(num(a.ChaseEarned) + 0.5)))
		ui:_put(self.fineValue, "Text", UIKit.commas(math.floor(num(a.ChaseFine) + 0.5)))
	end
	-- CASH counts up smoothly; each change pops a "+$x" (or a falling red "-$x"). Race winnings held for the trip home
	-- (cashHold: Hud:holdCash / releaseCash) are left out of the shown balance and pop nothing (Hud:cashTarget).
	local cash = self:cashTarget(num(ui.profile.cash), now)
	if self.cashPending and now - (self.cashPendingAt or now) >= 0.3 then
		local delta = self.cashPending
		self.cashPending, self.cashPendingAt = nil, nil
		if delta ~= 0 then
			self:moneyPop(self.cashValue, delta, if delta < 0 then C.red elseif self.air and self.air.shown then AIR_GOLD else C.cyan)
		end
	end
	if self.cashShown ~= cash then
		local diff = cash - self.cashShown
		local stepCash = math.max(1, math.abs(diff) * math.min(1, dt * 6))
		self.cashShown = if math.abs(diff) <= stepCash then cash else self.cashShown + math.sign(diff) * stepCash
	end
	local cashN = math.floor(self.cashShown + 0.5)
	local cashText = UIKit.commas(cashN) -- the dollar icon sits left of it (no "$")
	if self.cashFixed and (cashText ~= self.cashFullText or self.cashFont ~= self.cashFullFont) then
		-- the full digits' width, measured once per amount (it was measured every frame)
		self.cashFullText, self.cashFullFont = cashText, self.cashFont
		self.cashFullW = TextService:GetTextSize(cashText, self.cashFont, F.display, Vector2.new(4000, 200)).X
	end
	if self.cashFixed and self.cashFullW > self.cashAmountW then
		-- touch: full digits while they fit the fixed box, else shortened (123.4K, 1.2M, 2.1B)
		local v, suf = cashN / 1e3, "K"
		if cashN >= 1e9 then
			v, suf = cashN / 1e9, "B"
		elseif cashN >= 1e6 then
			v, suf = cashN / 1e6, "M"
		end
		cashText = (if v >= 100 then string.format("%d", math.floor(v)) else string.format("%.1f", math.floor(v * 10) / 10)) .. suf
	end
	if cashText ~= self.cashText then
		-- fit: the full size while it fits, smaller for long amounts ($1,234,567 beside the +)
		self.cashText = cashText
		local natural = TextService:GetTextSize(cashText, self.cashFont, F.display, Vector2.new(4000, 200)).X
		local size = if natural > self.cashAmountW then math.max(8, math.floor(self.cashFont * self.cashAmountW / natural)) else self.cashFont
		self.cashDrawnW = math.min(natural, self.cashAmountW)
		self.cashValue.TextSize = size
		self.cashValue.Text = cashText
	end
	self:stepAir(now, dt)
	local camFirst = state.camera == "First"
	if self.camShown ~= camFirst then
		self.camShown = camFirst
		UIKit.style(self.cameraButton, if camFirst then "on" else "ghost")
		self:firstPerson(camFirst)
	end

	-- "being caught": the pull-over building up (the first half), then the officer closing in (the
	-- second), so it never drops back as the officer gets out (2026-10-29: a full pull-over bar fell
	-- to half there; user: "the police kept almost arresting me but the timing was a little slow and off")
	-- (2026-11-06, user: "i was pulled out of car before timer end, should not happen": the officer opens the door at Arrest 0.95, which
	-- showed as 97 %; now the bar is full as he gets to the door, so the pull-out starts as it ends)
	-- An even fill (2026-11-06, user: "make it fill up the caught bar consistent dont make it jump up"): the bar is split by how long each part
	-- takes (PullTimes from ChaseService: the pull-over hold, the officer's run, his wait at the door), the hold and the run sharing 92 % by
	-- their times and the wait the last 8 %, and it rises at that one steady pace toward where the server is (a little quicker while behind),
	-- never jumping with the 5-a-second updates; it drains as the timer runs down
	local times = a.PullTimes
	local hold, run, waitT = 1.1, 0.5, 3
	if typeof(times) == "Vector3" then
		hold, run, waitT = math.max(0.05, times.X), math.max(0.05, times.Y), math.max(0, times.Z)
	end
	local F = 0.92
	local pullShare = F * hold / (hold + run)
	local caught = pullShare * math.clamp(num(a.PullOver), 0, 1)
	if a.Arrest ~= nil then
		local ar = num(a.Arrest)
		caught = math.max(caught, if ar < 0.8 then pullShare + (F - pullShare) * ar / 0.8 elseif ar < 0.95 then F + (1 - F) * (ar - 0.8) / 0.15 else 1)
	end
	local showCaught = a.PullOver ~= nil or a.Arrest ~= nil
	ui:_put(self.caught, "Visible", showCaught)
	-- (Admin Abuse's run: its bar at the top centre; the caught bar goes below it, never behind it: AdminRunBar's AdminRunBottom, screen px)
	if showCaught and self.centreTop then
		local c = self.caught
		local y = self.centreTop
		local rb = game:GetService("Players").LocalPlayer:GetAttribute("AdminRunBottom") or game:GetService("Players").LocalPlayer:GetAttribute("MissionBarBottom") -- (heist MISSION: a chase quest's bar too; the caught bar goes 8 px below it: MissionBarBottom)
		if type(rb) == "number" and c.Size.Y.Offset > 0 and c.Parent then
			local k = c.AbsoluteSize.Y / c.Size.Y.Offset
			if k > 0 then
				y = math.max(y, math.ceil((rb + 8 - (c.Parent :: any).AbsolutePosition.Y) / k))
				-- (2026-11-21: the top button row pushed under a chase quest's bar, MissionBarPushRow: the caught bar goes under the row)
				local row = self.topRight and self.topRight:FindFirstChild("Buttons")
				if type(game:GetService("Players").LocalPlayer:GetAttribute("MissionBarPushRow")) == "number" and row and row:IsA("GuiObject") then
					y = math.max(y, math.ceil((row.AbsolutePosition.Y + row.AbsoluteSize.Y + 8 - (c.Parent :: any).AbsolutePosition.Y) / k))
				end
			end
		end
		ui:_put(c, "Position", UDim2.new(0.5, 0, 0, y))
	end
	-- (2026-11-13, Admin Abuse's MONEY RUN: its bags pop "+$" while its bar is up at the top centre. The popups start under the bar and
	-- under the caught bar's place below it, never over them; with no bar, where they always were. Worked out only when the bar's bottom
	-- changes: AdminRunBottom, screen px, the same attribute the caught bar reads)
	if self.popCol and self.popBase then
		local rb = game:GetService("Players").LocalPlayer:GetAttribute("AdminRunBottom")
		if rb ~= self.popFor then
			self.popFor = rb
			local py = self.popBase
			local c = self.caught
			if type(rb) == "number" and c then
				local k = math.max(0.01, ui.scale or 1) -- (the HUD's units to screen px)
				py = math.max(py, math.ceil((rb + 8 - self.root.AbsolutePosition.Y) / k) + c.Size.Y.Offset + 6)
			end
			ui:_put(self.popCol, "Position", UDim2.new(0.5, 0, 0, py))
		end
	end
	if showCaught then
		local shown = self.caughtShown
		if caught > shown then
			local rate = if shown < F then F / (hold + run) else (1 - F) / math.max(0.02, waitT)
			shown = math.min(caught, shown + rate * (1 + 3 * (caught - shown)) * dt)
		else
			-- down as evenly as up, at the fill's own pace (2026-11-06, user: "lets say you are furthur away when it goes down make it smooth
			-- down like its smooth up now"; it fell at 2 a second, following the server's 5-a-second steps and dropping in half a second when the
			-- officer gave up)
			shown = math.max(caught, shown - F / (hold + run) * dt)
		end
		self.caughtShown = shown
		ui:_put(self.caughtFill, "Size", UDim2.fromScale(math.floor(shown * 500) / 500, 1))
	else
		self.caughtShown = 0
	end
	return true
end

---------------------------------------------------------------------------------------------
-- Events, banners, popups
---------------------------------------------------------------------------------------------
function Hud:kick(scale: any, k: number)
	self.emph = self.emph or {}
	self.emph[scale] = true
	self.ui.cache[scale] = nil
	scale.Scale = k
	-- a press (k < 1) eases back without overshooting, so a button never grows past full size
	local tw = tween(scale, if k < 1 then 0.18 else 0.35, { Scale = 1 }, if k < 1 then Enum.EasingStyle.Quad else Enum.EasingStyle.Back)
	tw.Completed:Connect(function()
		if self.emph then
			self.emph[scale] = nil
		end
	end)
end

function Hud:showBanner(title: string, sub: string?, color: Color3, hold: number)
	self.bannerToken = (self.bannerToken or 0) + 1
	local token = self.bannerToken
	self.result.Visible = false
	self.bannerTitle.Text = title
	self.bannerTitle.TextColor3 = color
	self.bannerRule.BackgroundColor3 = color
	self.bannerSub.Text = sub or ""
	self.bannerSub.Visible = sub ~= nil and sub ~= ""
	self.bannerSub.TextSize = self.subSize
	self.bannerSub.Size = UDim2.fromOffset(0, self.subH)
	for _, o in { self.bannerTitle, self.bannerSub } do
		o.TextTransparency = 0
		o.TextStrokeTransparency = 0.5
	end
	self.bannerRule.BackgroundTransparency = 0
	self.banner.Visible = true
	self.bannerScale.Scale = 1.25
	tween(self.bannerScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(hold, function()
		if self.bannerToken ~= token or not self.banner.Parent then
			return
		end
		tween(self.bannerTitle, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(self.bannerSub, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
		tween(self.bannerRule, 0.5, { BackgroundTransparency = 1 })
		task.delay(0.5, function()
			if self.bannerToken == token and self.banner.Parent then
				self.banner.Visible = false
			end
		end)
	end)
end

-- The balance's bookkeeping for one frame (Hud:step; raw = profile.cash, now = os.clock()): a change in raw goes to the
-- "+$x" pop (cashPending, merged over 0.3 s) except what held race winnings take (cashHold.expect -> bank). Returns the
-- balance to show (raw less what is held).
function Hud:cashTarget(raw: number, now: number): number
	if cashHold.expect > 0 and now > cashHold.expectUntil then
		cashHold.expect = 0
	end
	if cashHold.bank > 0 and now > cashHold.bankUntil then
		cashHold.bank = 0 -- (held too long: shown the normal way, counting up)
	end
	if self.cashShown == nil then
		self.cashSeen = raw
		self.cashShown = raw - cashHold.bank
	end
	if raw ~= self.cashSeen then
		local d = raw - self.cashSeen
		self.cashSeen = raw
		if d > 0 and cashHold.expect > 0 then
			local take = math.min(d, cashHold.expect)
			cashHold.expect -= take
			cashHold.bank += take
			cashHold.bankUntil = now + HOLD_MAX
			d -= take
		end
		if d ~= 0 then
			self.cashPending = (self.cashPending or 0) + d
			local ab = self.airBar
			if ab and ab.state ~= "off" and d > 0 then
				ab.bank += d
			end
			self.cashPendingAt = self.cashPendingAt or now
		end
	end
	return raw - cashHold.bank
end

-- Race winnings: hold `amount` off the shown balance (RaceMoments.holdPay at the race's "finish"; see cashHold above).
-- A credit that already came (the profile push is fired before the race's "finish") is taken back from the "+$x" pop
-- still waiting for its 0.3 s merge, and the balance goes back to where it was; the rest is waited for. (now: tests)
function Hud:holdCash(amount: number, now: number?)
	local a = math.floor(tonumber(amount) or 0)
	if a <= 0 then
		return
	end
	local clock = now or os.clock()
	local p = self.cashPending
	if p and p > 0 then
		local take = math.min(p, a)
		p -= take
		if p == 0 then
			self.cashPending, self.cashPendingAt = nil, nil
		else
			self.cashPending = p
		end
		local ab = self.airBar
		if ab and ab.bank and ab.bank > 0 then
			ab.bank = math.max(0, ab.bank - take)
		end
		cashHold.bank += take
		cashHold.bankUntil = clock + HOLD_MAX
		a -= take
		if self.cashSeen and self.cashShown and self.cashShown > self.cashSeen - cashHold.bank then
			self.cashShown = self.cashSeen - cashHold.bank
		end
	end
	if a > 0 then
		cashHold.expect += a
		cashHold.expectUntil = clock + HOLD_EXPECT
	end
end

-- How much of the race winnings is held right now (arrived, not shown).
function Hud:heldCash(): number
	return cashHold.bank
end

-- Show the held winnings: the balance counts up to its real amount from here (no "+$x" pop: the payout's own money flew
-- in). Returns the amount let go.
function Hud:releaseCash(): number
	local b = cashHold.bank
	cashHold.bank, cashHold.expect = 0, 0
	return b
end

-- A "+$x" that rises off a money label, grows and fades (pooled, 8 labels).
function Hud:moneyPop(anchor: any, amount: number, color: Color3)
	if amount == 0 or not anchor or not anchor.Parent then
		return
	end
	local ui, P = self.ui, self.ui.phone
	if not self.moneyPool then
		local layer = frame(self.root, { Name = "MoneyPops", Size = UDim2.fromScale(1, 1), ZIndex = 30 })
		self.moneyLayer = layer
		self.moneyPool, self.moneyNext = {}, 1
		for i = 1, 8 do
			local l = label(layer, "", if P then 14 else 17, F.display, C.cyan, {
				Name = "Pop" .. i, AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 18 else 22), AnchorPoint = Vector2.new(0, 1),
				TextTransparency = 1, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 1, Visible = false, ZIndex = 30,
			})
			table.insert(self.moneyPool, { label = l, scale = new("UIScale", nil, l), tweens = {} })
		end
	end
	local slot = self.moneyPool[self.moneyNext]
	self.moneyNext = self.moneyNext % #self.moneyPool + 1
	for _, tw in slot.tweens do
		tw:Cancel()
	end
	local l = slot.label
	local s = math.max(0.01, ui.scale)
	local rootAbs = self.root.AbsolutePosition
	if anchor == self.cashValue and self.cashBar then
		anchor = self.cashBar -- over the cash icon and the amount, not the bar's right end
	end
	local a = anchor.AbsolutePosition
	local onBar = anchor == self.cashBar
	local x = (a.X - rootAbs.X) / s + (if onBar then math.floor(anchor.Size.Y.Offset * 0.2) else anchor.AbsoluteSize.X / s - (if P then 10 else 14))
	local y = (a.Y - rootAbs.Y) / s - (if onBar then 2 else 0)
	local below = false
	if below then
		y += anchor.AbsoluteSize.Y / s + (if P then 24 else 28)
	end
	local up = amount > 0
	l.Text = (if up then "+" else "-") .. UIKit.cash(math.abs(math.floor(amount + 0.5)))
	l.TextColor3 = color
	l.Position = UDim2.fromOffset(x, y)
	l.TextTransparency, l.TextStrokeTransparency = 0, 0.55
	l.Visible = true
	slot.scale.Scale = 0.8
	local dy = if below then (if up then -14 else 10) elseif up then -26 else 22
	slot.tweens = {
		tween(l, 0.8, { Position = UDim2.fromOffset(x, y + dy), TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		tween(slot.scale, 0.8, { Scale = 1.15 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	}
end

function Hud:popup(name: string?, amount: string?, color: Color3, mult: number?, amountColor: Color3?, bare: boolean?)
	local P = self.ui.phone
	if self.ui.player and self.ui.player:GetAttribute("MissionChase") == true and ((amount and (string.find(amount, "$", 1, true) or string.sub(amount, 1, 1) == "x")) or (type(mult) == "number" and mult > 1)) then
		return -- (heist MISSION: a chase quest has no $ or x popups; word-only ones stay)
	end
	if self.ui.player and self.ui.player:GetAttribute("AdminRunHud") == true and ((amount and (string.find(amount, "$", 1, true) or string.sub(amount, 1, 1) == "x")) or (type(mult) == "number" and mult > 1)) then
		return -- (Admin Abuse's run: no $ or x popups)
	end
	local plain = P or bare == true -- no card, just the words with a dark edge
	local pop = frame(self.popCol, {
		Name = "Popup", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 24 else 30),
		BackgroundTransparency = if plain then 1 else 0.25, BackgroundColor3 = C.charcoal, LayoutOrder = -os.clock() * 1000 // 1,
	})
	corner(pop, "full")
	pad(pop, 12, 12)
	list(pop, "x", 8)
	local labels = {}
	if name then
		table.insert(labels, label(pop, name, if P then 11 else 13, F.display, color, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 }))
	end
	if amount then
		local sign, digits = string.match(amount, "^([%+%-]?)%$([%d,]+)$")
		local okI, SI = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
		if digits and okI then
			-- cash: sign, dollar icon, number
			local n = tonumber((string.gsub(digits, ",", ""))) or 0
			local mrow, mval = SI.money(pop, n, if P then 13 else 16, C.silver, sign, nil, { LayoutOrder = 2 })
			table.insert(labels, mval)
			local sg = mrow:FindFirstChild("Sign")
			if sg then
				table.insert(labels, sg)
			end
		else
			table.insert(labels, label(pop, amount, if P then 13 else 16, F.display, amountColor or C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 }))
		end
	end
	if type(mult) == "number" and mult > 1 then
		-- the police bonus: a red chase badge
		local txt = "x" .. (if mult % 1 == 0 then string.format("%d", mult) else string.format("%.1f", mult))
		table.insert(labels, label(pop, txt, if P then 13 else 16, F.display, C.red, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 }))
	end
	if plain then
		for _, d in pop:GetDescendants() do
			if d:IsA("TextLabel") then
				local st = new("UIStroke", { Color = C.charcoal, Thickness = 2, Transparency = 0.15 })
				st.Parent = d
			end
		end
	end
	local sc = new("UIScale", { Scale = 1.2 }, pop)
	tween(sc, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	table.insert(self.pops, pop)
	while #self.pops > 4 do
		local old = table.remove(self.pops, 1)
		if old and old.Parent then
			old:Destroy()
		end
	end
	task.delay(1.6, function()
		if not pop.Parent then
			return
		end
		tween(pop, 0.4, { BackgroundTransparency = 1 })
		for _, l in labels do
			tween(l, 0.4, { TextTransparency = 1 })
		end
		for _, d in pop:GetDescendants() do
			if d:IsA("UIStroke") then
				tween(d, 0.4, { Transparency = 1 })
			elseif d:IsA("ImageLabel") then
				tween(d, 0.4, { ImageTransparency = 1 }) -- the dollar icon fades with the text
			elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
				tween(d, 0.4, { BackgroundTransparency = 1 })
			end
		end
		task.delay(0.42, function()
			if pop.Parent then
				pop:Destroy()
			end
			local i = table.find(self.pops, pop)
			if i then
				table.remove(self.pops, i)
			end
		end)
	end)
end

function Hud:event(evt: any)
	local kind = evt.type
	if kind == "Busted" then
		-- the busted moment (UI/BustedScreen: black-and-white freeze, "busted", stinger SFX, then
		-- + earned / - fine / = net small under it); no teleport: you stay by your car
		local ok, err = pcall(function()
			require(script.Parent:WaitForChild("BustedScreen") :: any).play(evt)
		end)
		if not ok then
			warn("[Hud] busted:", err)
			self:showBanner("CAUGHT", nil, C.red, 3.2)
		end
	elseif kind == "ChaseOff" then
		self:popup("NO POLICE", nil, C.muted)
	elseif kind == "Income" and evt.chase and not (self.ui.player and self.ui.player:GetAttribute("MissionChase") == true) then -- (heist MISSION: no pops over EARNED in a chase quest)
		self:moneyPop(self.earnValue, num(evt.cash), C.red)
	elseif kind == "HeatUp" then
		if evt.start then
			local stars = starsOf(evt.difficulty)
			self:showBanner("POLICE", string.rep(UIKit.STAR, stars), C.red, 1.4)
			-- the star glyph is half-size at a given TextSize: draw the banner's stars larger
			self.bannerSub.TextSize = self.subSize * 2
			self.bannerSub.Size = UDim2.fromOffset(0, self.subH * 2)
			self.ui:_vignette(C.red)
		else
			-- the police escalate: a red flash on the star row
			for _, pop in self.heatPops do
				self:kick(pop, 1.35)
			end
		end
	elseif kind == "Stunt" then
		if evt.capped == true then -- STUNT register 2026-11-23: counted, no cash (the stunt cash bucket was empty): the name alone
			self:popup(string.upper(tostring(evt.name or "STUNT")), nil, C.cyan)
		else
			self:popup(string.upper(tostring(evt.name or "STUNT")), "+" .. UIKit.cash(evt.base or evt.cash), C.cyan, evt.mult)
		end
	elseif kind == "NearMulti" then
		-- a near miss lifts the income multiplier (no cash any more; no $ in the multiplier); a
		-- flip right over a car counts as one too ("FLIP OVER", TrafficService)
		local near = num(evt.near)
		local word = if evt.word == "FLIP OVER" then "FLIP OVER" else "NEAR MISS"
		self:popup(word, if near > 1 then string.format("x%.1f", math.floor(near * 10 + 1e-6) / 10) else nil, C.muted, nil, AIR_GOLD)
	elseif kind == "NearMiss" then
		-- (old servers: the cash near miss)
		self:popup("NEAR MISS", "+" .. UIKit.cash(evt.base or evt.cash), C.muted, evt.mult)
	elseif kind == "Wrecked" then
		-- a takedown: no popup any more (2026-10-29, user: "stop putting any text for takedowns"; they pay
		-- nothing either, ChaseConfig.Rewards.Takedown)
	elseif kind == "Spiked" then
		self:popup("SPIKED", nil, C.red)
		self.ui:_vignette(C.red)
	elseif kind == "Locked" then
		self:popup("LOCKED", nil, C.red)
	elseif kind == "CarCalled" then
		self:popup("CAR", nil, C.cyan)
	elseif kind == "CallBlocked" then
		self:popup("CAR BLOCKED", nil, C.red)
		if self.call then
			self:kick(self.call.root:FindFirstChildOfClass("UIScale") :: any, 1.12)
		end
	end
end

-- Keyboard R / H and the gamepad D-pad reach the HUD-only buttons (a gamepad has no pointer):
-- D-pad up = radio on / off, D-pad left = POLICE, D-pad down or Select (PS touchpad / Xbox View) =
-- the controller focus over the whole HUD (PanelHost's own binding). 2026-10-26, user: "make d pad down a
-- ui, and then, make the poliece button a different keybind" (POLICE was D-pad down), then "make
-- the touchpad / View button open the HUD too" (car reset moved from Select to R3). With the radio
-- panel open, left / right still change the song and down the station.
function Hud:onKey(kc: Enum.KeyCode)
	if self.pickerOpen then
		if kc == Enum.KeyCode.H then
			self:openPicker(false)
		end
		return -- the picker owns 1/2/3, A, B and the D-pad while open (B closes it)
	end
	local radioOpen = self.radio.root.Visible
	-- (no M -> menu since 2026-10-24, user: "pressing m takes you to menu it shouldnt")
	if kc == Enum.KeyCode.DPadUp and os.clock() - (self.radio.padClosedAt or 0) < 0.2 then
		return -- this press just closed the radio's pad mode
	elseif kc == Enum.KeyCode.R then
		-- R opens / closes the radio panel like the RADIO button (2026-10-27, user: "why is pressing r
		-- turning on or off radio it should open the ui")
		self.radio:toggle()
	elseif kc == Enum.KeyCode.DPadUp then
		-- D-pad up: radio on / off, no panel (2026-10-25, user: "if its the radio, it should just turn
		-- on and off and no ui unless they click the ui itself"); a gamepad opens the panel from the
		-- controller focus (openRadioPad)
		self.radio:togglePower()
	elseif radioOpen and (kc == Enum.KeyCode.DPadLeft or kc == Enum.KeyCode.DPadRight) then
		-- left / right = previous / next song on this station (the popup's single arrows)
		self.radio:poke()
		pcall(self.ui.Net.send, "RadioSong", if kc == Enum.KeyCode.DPadRight then 1 else -1)
	elseif radioOpen and kc == Enum.KeyCode.DPadDown then
		-- down = next station (the popup's double arrows)
		self.radio:poke()
		self.radio:station_(1)
	elseif kc == Enum.KeyCode.H or kc == Enum.KeyCode.DPadLeft then
		self:openPicker(true)
	end
	-- (D-pad down / Select open the controller focus in PanelHost's own binding since 2026-10-27)
end

-- Gamepad: RADIO picked in the controller focus (PanelHost) opens the panel with the D-pad in it.
function Hud:openRadioPad()
	self.radio:setOpen(true)
	self.radio:padFocus(true)
end

function Hud:inputChanged()
	-- Keyboard <-> gamepad: glyph slots refresh themselves; layouts are identical except the side
	-- column's room under its buttons for SHOP's D-pad down glyph (metaBadge), so its words move
	local fit = self.metaFit
	if fit then
		local h = fit.s + metaBadge(self.ui.input, false, fit.PCK) + fit.labelH
		for _, holder in fit.holders do
			holder.Size = UDim2.fromOffset(fit.s, h)
		end
	end
end

function Hud:releaseTouch()
	if self.touch then
		self.touch:release()
	end
end

function Hud:destroy()
	if self.pickerOpen then
		self:openPicker(false)
	end
	self:ghostTouchGui(false) -- Roblox's thumbstick / jump back in view (a rebuild re-hides them)
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	if self.touch then
		self.touch:destroy()
		self.touch = nil
	end
	self.minimap:destroy()
	self.radio:destroy()
	self.root:Destroy()
end

return Hud
