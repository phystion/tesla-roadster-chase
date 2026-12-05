--!strict
-- CashChips: the timed cash multipliers' chips beside the cash bar (2026-11-07, the codes agent; Admin Abuse's chip moved here from
-- UI/AdminBanner). One row just right of the bar, inside the bar's own frame, so it hides and moves with the HUD and the bar itself
-- never moves or resizes; a chip per running multiplier: the cash icon, its x (gold), the time left (white; the last 10 s pulse red).
-- Readouts only: nothing to press (nothing here takes a touch over the controls). Two can run at once, side by side:
--   order 1  Admin Abuse's $ multiplier (UI/AdminBanner steps it)
--   order 2  the player's own timed boost (a reward code's "5 Minutes of x2 Cash": Shared/CashBoost), stepped here 4 times a second
-- API: CashChips.step(bar, key, mult, left, order)   a chip up to date (left <= 0 or mult <= 1: gone)
--      CashChips.draw(parent, h, mult, seconds, textSize?) -> Frame   a still chip h tall (SETTINGS > CODES' answer)
--      CashChips.info(key) -> { text, abs, size }?        (checks)
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local CashChips = {}

local GOLD = Color3.fromRGB(255, 214, 90)
local GOLD_EDGE = Color3.fromRGB(150, 118, 30)
local PULSE = Color3.fromRGB(255, 96, 100)
local NAMES = { Admin = "AdminCashChip", Boost = "BoostCashChip" }

type Chip = { root: Frame, bar: Instance, mult: TextLabel, time: TextLabel }
local chips: { [string]: Chip } = {}

local function clockText(left: number): string
	local s = math.max(0, math.ceil(left))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end
CashChips.clockText = clockText

local function multText(mult: number): string
	return "x" .. tostring(math.floor(mult * 10 + 0.5) / 10)
end

-- A chip h tall (the cash icon, the x, the time): the look every chip shares.
local function build(parent: Instance, name: string, h: number, radius: number): (Frame, TextLabel, TextLabel)
	local root = frame(parent, {
		Name = name, BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal,
		Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X,
	})
	corner(root, radius)
	local st = UIKit.stroke(root, GOLD_EDGE, 1.5)
	pcall(function()
		(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	UIKit.pad(root, math.floor(h * 0.25), math.floor(h * 0.35), 0, 0)
	UIKit.list(root, "x", math.floor(h * 0.15), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Cash"
	icon.BackgroundTransparency = 1
	icon.Image = ProgressConfig.Icons.cash or ""
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(math.floor(h * 0.68), math.floor(h * 0.68))
	icon.LayoutOrder = 1
	icon.Parent = root
	local fs = math.max(9, math.floor(h * 0.46))
	local m = label(root, "", fs, F.display, GOLD, { Name = "Multi", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	m.TextSize = fs
	local tl = label(root, "", fs, F.display, C.white, { Name = "Time", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
	tl.TextSize = fs
	return root, m, tl
end

-- The row right of the bar that holds its chips (made once per bar: a rebuilt HUD gets a new one).
local function rowOf(bar: Instance): Frame
	local row = bar:FindFirstChild("CashChips")
	if row and row:IsA("Frame") then
		return row
	end
	local h = (bar :: any).Size.Y.Offset
	local r = frame(bar, {
		Name = "CashChips", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0),
		Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X,
	})
	UIKit.list(r, "x", 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	return r
end

function CashChips.step(bar: Instance?, key: string, mult: number, left: number, order: number?)
	local chip = chips[key]
	if not bar or not (left > 0) or not (mult > 1) then
		if chip then
			chip.root:Destroy()
			chips[key] = nil
		end
		return
	end
	if chip and (chip.bar ~= bar or not chip.root.Parent) then
		chip.root:Destroy() -- the HUD was rebuilt
		chip = nil
	end
	if not chip then
		local h = (bar :: any).Size.Y.Offset
		local cr = bar:FindFirstChildOfClass("UICorner")
		local root, m, tl = build(rowOf(bar), NAMES[key] or (key .. "CashChip"), h, if cr then cr.CornerRadius.Offset else 8)
		root.LayoutOrder = order or 1
		chip = { root = root, bar = bar, mult = m, time = tl }
		chips[key] = chip
	end
	local c = chip :: Chip
	local ms = multText(mult)
	if c.mult.Text ~= ms then
		c.mult.Text = ms
	end
	local ts = clockText(left)
	if c.time.Text ~= ts then
		c.time.Text = ts
	end
	local col = if left < 10 and math.floor(left * 2) % 2 == 0 then PULSE else C.white
	if c.time.TextColor3 ~= col then
		c.time.TextColor3 = col
	end
end

function CashChips.draw(parent: Instance, h: number, mult: number, seconds: number, textSize: number?): Frame
	local root, m, tl = build(parent, "BoostChip", h, math.floor(h * 0.3))
	m.Text = multText(mult)
	tl.Text = clockText(seconds)
	if textSize then
		-- (the text beside it: label()'s small-screen factor, once)
		local ts = if UIKit.textK ~= 1 then math.max(6, math.floor(textSize * UIKit.textK + 0.5)) else textSize
		m.TextSize, tl.TextSize = ts, ts
	end
	return root
end

function CashChips.info(key: string): any
	local c = chips[key]
	return if c then { text = c.mult.Text .. " " .. c.time.Text, abs = c.root.AbsolutePosition, size = c.root.AbsoluteSize } else nil
end

-- The player's own timed boost, 4 times a second.
local CashBoost: any = nil
local UIC: any = nil
local function stepBoost()
	if CashBoost == nil then
		local ok, m = pcall(function(): any
			return require(UIKit.Shared:WaitForChild("CashBoost") :: ModuleScript)
		end)
		CashBoost = if ok and type(m) == "table" then m else false
	end
	if UIC == nil then
		local ok, m = pcall(function(): any
			return require(script.Parent:WaitForChild("UIController") :: ModuleScript)
		end)
		UIC = if ok and type(m) == "table" then m else false
	end
	local bar = UIC and UIC.hud and UIC.hud.cashBar
	local mult, left = 1, 0
	if CashBoost then
		mult, left = CashBoost.timed(Players.LocalPlayer)
	end
	CashChips.step(bar, "Boost", mult, left, 2)
end

function CashChips:Start()
	while true do
		task.wait(0.25)
		local ok, err = pcall(stepBoost)
		if not ok then
			warn("[CashChips]", err)
			task.wait(5)
		end
	end
end

return CashChips
