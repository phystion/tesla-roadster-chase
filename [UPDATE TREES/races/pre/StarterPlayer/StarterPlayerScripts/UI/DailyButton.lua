--!strict
-- DailyButton: a DAILY button under the HUD minimap for players who never see the main menu: the
-- join-flow A/B test's "Direct" arm (Shared/IntroTest). DAILY lives in the menu's top bar
-- (UIController), so a Direct player had no way to open it (2026-10-28, user: "because daily reward is
-- only in the title screen we need to put it for playters that are no show intro/no title screen, we
-- need to make it so the Daily and Daily icon is bottom right under the map", then "that should only
-- apply to people that dont have the intro/title screen ever"). Intro-arm players never get it.
--   Looks like the HUD's SHOP / QUESTS / SETTINGS cells (Hud.buildMeta: a square ghost button with the
--   gift icon, the word under it, the same sizes), right-aligned just under the minimap (under the
--   day / night badge when that shows; on tablets, where the minimap stands over the steering pad,
--   just above it), with the lobby DAILY button's pulsing red dot while today's
--   reward can be claimed (LocalPlayer attribute DailyReady, kept by PanelHost). A press opens / closes
--   PanelHost's DAILY panel. Hidden with the minimap (HIDE HUD), while the tutorial runs (SKIP
--   TUTORIAL sits under the minimap then) and on touch layouts while BOOST / FLY would crowd it
--   (crowded: phones, driving). PanelHost still pops the panel up once per visit for these players
--   (DIRECT_DAILY_AFTER).
--   The controller cursor (PanelHost, D-pad down) can click it: it is Selectable while the cursor is on.
-- It mounts itself into the HUD beside the Minimap frame and re-mounts whenever the HUD is rebuilt
-- (like DayNightBadge), so Hud.lua needs no hook. DailyButton.state() reports it for tests.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local GamepadService = game:GetService("GamepadService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))

local C, F = UIKit.C, UIKit.F
local frame, label, stroke, new = UIKit.frame, UIKit.label, UIKit.stroke, UIKit.new

local DailyButton = {}

local GAP = 8 -- below the minimap (and the day / night badge), like DayNightBadge
local POLL = 0.25
local DOT_STROKE, DOT_PULSE = 1.5, 1.22 -- the claim dot's outline and pulse size

local player = Players.LocalPlayer
local UI: any = nil
local cell: any = nil -- { root, button, dot, minimap }

local function directArm(): boolean
	local ok, IntroTest = pcall(function()
		return require(UIKit.Shared:FindFirstChild("IntroTest") :: any)
	end)
	return ok and type(IntroTest) == "table" and IntroTest.arm() == "Direct"
end

local function openDaily()
	local ok, PH = pcall(function()
		return require(script.Parent:WaitForChild("PanelHost") :: any)
	end)
	if ok and type(PH) == "table" and PH.openDaily then
		PH.openDaily() -- open toggles: a second press closes it
	end
end

-- right-aligned just under the minimap (offsets are design pixels: the HUD root carries the UIScale);
-- just ABOVE a minimap anchored at its bottom (tablets since 2026-10-29: Hud.placeTabletMap puts it
-- over the steering pad, so under it is the joystick)
local function place(c: any)
	-- tablets: the 4th slot of the HUD's 2 x 2 grid (Hud.sideGrid: SHOP / QUESTS, SETTINGS / DAILY;
	-- 2026-10-29, user, iPad: "so move the column with 3, so its 2 columns of 2")
	local hud = c.hud
	local g = hud and hud.sideGrid
	if g and hud.side and hud.side.Parent then
		local sp = hud.side.Position
		local slot = UDim2.new(sp.X.Scale, sp.X.Offset + g.dx, sp.Y.Scale, sp.Y.Offset + g.dy)
		if c.root.AnchorPoint ~= Vector2.zero then
			c.root.AnchorPoint = Vector2.zero
		end
		if c.root.Position ~= slot then
			c.root.Position = slot
		end
		return
	end
	local mm = c.minimap
	local pos, anchor = mm.Position, mm.AnchorPoint
	local right = pos.X.Offset + (1 - anchor.X) * mm.Size.X.Offset
	local above = anchor.Y >= 1
	local top = pos.Y.Offset - anchor.Y * mm.Size.Y.Offset
	local y = if above then top - GAP else top + mm.Size.Y.Offset + GAP
	local dn = mm.Parent and mm.Parent:FindFirstChild("DayNight")
	if dn and dn:IsA("GuiObject") and dn.Visible then
		y += (if above then -1 else 1) * (dn.Size.Y.Offset + GAP)
	end
	local ay = if above then 1 else 0
	if c.root.AnchorPoint.Y ~= ay then
		c.root.AnchorPoint = Vector2.new(1, ay)
	end
	local at = UDim2.new(pos.X.Scale, right, pos.Y.Scale, y)
	if c.root.Position ~= at then
		c.root.Position = at
	end
end

-- Hud.buildMeta's cell: the same button, icon and word sizes (no gamepad glyph: DAILY has no key)
local function build(hud: any, minimap: Frame): any
	local ui = UI
	local compact = hud.compact == true
	local T = ui.tabletK or 1
	local PCK = if compact then 1 else 1.15
	local s = math.floor(ui:_t(if compact then 40 else 46) * T * PCK)
	local labelH = math.floor((if compact then 12 else 14) * T * PCK)
	local labelSize = math.floor((if compact then 9 else 11) * T * PCK)
	local root = frame(minimap.Parent, { Name = "DailyCell", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(s, s + labelH) })
	label(root, "DAILY", labelSize, F.display, C.silver, {
		Name = "Word", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 20, 0, labelH),
		TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.45,
	})
	local b = UIKit.button(root, {
		name = "Daily", style = "ghost", size = UDim2.fromOffset(s, s), radius = 10, selectable = false, onActivate = openDaily,
	})
	ShopIcons.draw("daily", b, math.floor(s * 0.6), C.silver)
	UIKit.style(b)
	-- the claim dot: PanelHost's QUESTS dot, pulsing like the lobby DAILY button's, on the button's
	-- top-right corner but no further out than the HUD's right margin allows: on phones this cell
	-- stands 4 px from the safe area's edge (Hud mR, like the minimap) and the ScreenGui clips there
	-- (ClipToDeviceSafeArea), which cut off the right side of the dot when it sat 3 px in (2026-10-29,
	-- user: "on mobile somehow right side of red circle is getting cut for daily reweard"): now its
	-- outer edge at the pulse's peak keeps 1 px inside that edge. PC / tablets (margin 20): 3 px in.
	local d = math.max(10, math.floor(s * 0.28))
	local reach = (d / 2 + DOT_STROKE) * DOT_PULSE -- centre to the outline's outer edge at the peak
	local inset = math.max(3, math.ceil(reach - (hud.mR or 0) + 1))
	local dot = UIKit.circle(b, d, { BackgroundTransparency = 0, BackgroundColor3 = C.red, Visible = false, ZIndex = 4 })
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -inset, 0, 3)
	stroke(dot, C.charcoal, DOT_STROKE)
	local scale = new("UIScale", nil, dot)
	TweenService:Create(scale, TweenInfo.new(0.63, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = DOT_PULSE }):Play()
	local c = { root = root, button = b, dot = dot, minimap = minimap, hud = hud }
	place(c)
	return c
end

local function shown(g: GuiObject): boolean
	local a: Instance? = g
	while a and a:IsA("GuiObject") do
		if not a.Visible then
			return false
		end
		a = a.Parent
	end
	return true
end

-- Touch layouts: driving, BOOST / FLY stand just under the minimap on phones (the cell ended 2 px above
-- BOOST on an iPhone 17 Pro): DAILY steps aside (hidden) while it would come within GAP px of them, rather
-- than sit where a slip of the thumb opens it mid-drive. On foot, and wherever there is room, it shows.
local function crowded(hud: any): boolean
	if not hud.compact then
		return false
	end
	local p0, s0 = cell.root.AbsolutePosition, cell.root.AbsoluteSize
	for _, name in { "boost", "fly" } do
		local ok, g = pcall(hud.getElement, hud, name)
		if ok and g and shown(g) then
			local p1, s1 = g.AbsolutePosition, g.AbsoluteSize
			if p0.X < p1.X + s1.X + GAP and p1.X < p0.X + s0.X + GAP and p0.Y < p1.Y + s1.Y + GAP and p1.Y < p0.Y + s0.Y + GAP then
				return true
			end
		end
	end
	return false
end

local function tick()
	local hud = UI and UI.hud
	local mm = hud and hud.minimap and hud.minimap.root
	if cell and (cell.minimap ~= mm or not cell.root.Parent or not cell.minimap.Parent) then
		cell.root:Destroy()
		cell = nil
	end
	if not directArm() then
		return
	end
	if not cell then
		if not (mm and mm.Parent and mm:IsA("Frame")) then
			return
		end
		cell = build(hud, mm)
	end
	place(cell)
	local show = mm.Visible and not player:GetAttribute("TutorialActive") and not crowded(hud)
	if cell.root.Visible ~= show then
		cell.root.Visible = show
	end
	local ready = player:GetAttribute("DailyReady") == true
	if cell.dot.Visible ~= ready then
		cell.dot.Visible = ready
	end
	local sel = GamepadService.GamepadCursorEnabled
	if cell.button.Selectable ~= sel then
		cell.button.Selectable = sel
	end
end

-- tests: is it up, shown, dotted, and where (screen px)?
function DailyButton.state(): any
	if not cell then
		return { mounted = false, direct = directArm() }
	end
	local b = cell.button
	return {
		mounted = true, direct = directArm(), visible = cell.root.Visible, dot = cell.dot.Visible,
		pos = b.AbsolutePosition, size = b.AbsoluteSize, minimap = cell.minimap.AbsolutePosition + cell.minimap.AbsoluteSize,
	}
end

function DailyButton:Start()
	local ok, mod = pcall(require, script.Parent:WaitForChild("UIController"))
	if not ok then
		warn("[DailyButton] UIController missing:", mod)
		return
	end
	UI = mod
	while true do
		local okT, err = pcall(tick)
		if not okT then
			warn("[DailyButton]", err)
		end
		task.wait(POLL)
	end
end

return DailyButton
