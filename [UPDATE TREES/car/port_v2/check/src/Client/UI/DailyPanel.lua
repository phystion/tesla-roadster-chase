--!strict
-- DailyPanel: the 7-day streak calendar (ProgressConfig.Daily). Seven cells, each with its day
-- number, the reward's icon (cash / crate) and amount; claimed days show a check, today glows
-- and pulses when it can be claimed, day 7 is gold and wider. The big button claims today's
-- reward; once claimed it shows the time until the next UTC day. A missed day restarts the
-- streak at day 1 (server: ProgressionService). Opened by PanelHost.
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.new, UIKit.tween
local X = UIKit.X
local num = UIKit.num

local GOLD = Color3.fromRGB(255, 190, 60)

local DailyPanel = {}
DailyPanel.__index = DailyPanel

local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(k) else string.format("%.1f", k)) .. "K" -- the cell shows the dollar icon
	end
	return UIKit.commas(n)
end

-- Layout (2026-10-21, user: "daily reward make ui positioned better"): the panel is sized to
-- its content (no scrolling, nothing cut off), centred by the shell; the 7 day cards are one
-- centred row (day 7 wider, gold) with room around them for today's pulse; the streak (star +
-- days) sits in the title row; under the row one big centred CLAIM button with today's reward,
-- or, once claimed, a centred pill with the time to the next day.
local function metrics(P: boolean): any
	return {
		cellH = if P then 96 else 124, gap = if P then 6 else 10, padY = if P then 8 else 10,
		claimGap = if P then 12 else 18, bw = if P then 220 else 280,
	}
end

function DailyPanel.new(ui: any): any
	local self = setmetatable({}, DailyPanel) :: any
	self.ui = ui
	self.alive = true
	local P = ui.phone
	local m = metrics(P)
	local pd = if P then 10 else 18
	local hh = ui:_t(if P then 36 else 42)
	local bh = ui:_t(if P then 44 else 52)
	-- shell: pd + title row + gap, then the body (cards, gap, button), then pd
	local bodyH = m.padY + m.cellH + m.claimGap + bh + m.padY
	local h = pd + hh + (if P then 8 else 14) + bodyH + pd
	self.shell = PanelHost.shell(ui, { name = "Daily", icon = "daily", title = "DAILY", w = if P then 460 else 640, h = h })
	self.shell.body.ScrollingEnabled = false
	self.shell.body.ScrollBarThickness = 0
	self.shell.body.ClipsDescendants = false -- today's pulse may grow past the row
	-- streak: star + days, right of the title (left of X)
	local streak = frame(self.shell.panel, {
		Name = "Streak", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -(pd + hh + 12), 0, pd),
		AutomaticSize = X, Size = UDim2.fromOffset(0, hh),
	})
	list(streak, "x", 6, nil, Enum.VerticalAlignment.Center)
	local star = UIKit.starIcon(streak, if P then 22 else 26, GOLD)
	star.LayoutOrder = 1
	self.streakText = label(streak, "0", if P then 17 else 20, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	self.pd, self.hh = pd, hh
	self:centre()
	local back = ui.backGui
	if back then
		self.centreConn = back:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			self:centre()
		end)
	end
	self:freeChip()
	self:render()
	task.spawn(function()
		while self.alive do
			if self.timer then
				local left = 86400 - (workspace:GetServerTimeNow() % 86400)
				self.timer.Text = string.format("%d:%02d:%02d", left // 3600, (left % 3600) // 60, left % 60)
			end
			task.wait(1)
		end
	end)
	return self
end

-- Centre on the WHOLE screen (user, 10-23: "make daily reward ui centered on screen"): the shell is
-- centred in ui.screen, which starts under Roblox's topbar and inside the notch insets
-- (CoreUISafeInsets), so it read half a topbar low (and off to one side next to a notch). The
-- offset is clamped so the panel never leaves the safe area.
function DailyPanel:centre()
	local ui = self.ui
	local panel = self.shell.panel
	local back, scr = ui.backGui, ui.screen
	if not (back and scr and panel.Parent) then
		return
	end
	local s = math.max(0.01, ui.scale or 1)
	local bp, bs = back.AbsolutePosition, back.AbsoluteSize
	local sp, ss = scr.AbsolutePosition, scr.AbsoluteSize
	if bs.X < 10 or ss.X < 10 then
		return
	end
	local dx = ((bp.X + bs.X / 2) - (sp.X + ss.X / 2)) / s
	local dy = ((bp.Y + bs.Y / 2) - (sp.Y + ss.Y / 2)) / s
	-- room left between the panel and the safe area's edges (screen units)
	local ps = panel.Size
	local roomX = math.max(0, (ss.X / s - ps.X.Offset) / 2 - 4)
	local roomY = math.max(0, (ss.Y / s - ps.Y.Offset) / 2 - 4)
	dx = math.clamp(dx, -roomX, roomX)
	dy = math.clamp(dy, -roomY, roomY)
	panel.Position = UDim2.new(0.5, math.floor(dx + 0.5), 0.5, math.floor(dy + 0.5))
end

function DailyPanel:destroy()
	self.alive = false
	if self.centreConn then
		self.centreConn:Disconnect()
		self.centreConn = nil
	end
	self.shell.panel:Destroy()
end

-- FREE REWARD chip in the header, right after the DAILY title (user: "move the free reward next to
-- daily text -> like the daily text up top"): thumbs-up + FREE + [cash] 2,500, opens the FREE
-- REWARD popup; gone once claimed (here and in the CASH sheet), never back after a rejoin.
function DailyPanel:freeChip()
	local ui, P = self.ui, self.ui.phone
	local fr = type(ui.profile) == "table" and type(ui.profile.freeReward) == "table" and ui.profile.freeReward or {}
	local show = ProgressConfig.FreeReward ~= nil and fr.claimed ~= true
	if not show then
		if self.free then
			self.free:Destroy()
			self.free = nil
			self:link()
		end
		return
	end
	if self.free then
		return
	end
	local pd, hh = self.pd, self.hh
	local titleSize = if P then 15 else 19
	local titleW = titleSize * 3.9 -- "DAILY" in the display font (measured below when possible)
	pcall(function()
		local ts = game:GetService("TextService")
		titleW = ts:GetTextSize("DAILY", titleSize, F.display, Vector2.new(1000, 100)).X
	end)
	local ch = math.floor(hh * 0.8)
	local cw = if P then 148 else 176
	local chip = self.shell.button(self.shell.panel, {
		name = "FreeReward", style = "secondary", size = UDim2.fromOffset(cw, ch), radius = ch // 2,
		anchor = Vector2.new(0, 0.5), pos = UDim2.fromOffset(pd + hh + 4 + titleW + (if P then 8 else 12), pd + hh / 2),
		onActivate = function()
			PanelHost.open("Free")
		end,
	})
	local content = frame(chip, { Size = UDim2.fromScale(1, 1) })
	list(content, "x", 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ic = ShopIcons.draw("like", content, math.floor(ch * 0.72), C.silver)
	ic.LayoutOrder = 1
	local green = Color3.fromRGB(116, 232, 128)
	label(content, "FREE", if P then 12 else 14, F.display, green, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	ShopIcons.money(content, ProgressConfig.FreeReward.cash, if P then 11 else 13, green, nil, nil, { LayoutOrder = 3 })
	-- the green stays green through hover / focus restyles (UIKit.style recolours unfixed labels);
	-- press scale, hover, gamepad focus ring and the click sound come with UIKit.button
	for _, d in chip:GetDescendants() do
		if d:IsA("TextLabel") then
			d:SetAttribute("Fixed", true)
		end
	end
	UIKit.style(chip)
	self.free = chip
	self:link()
end

-- gamepad: up from CLAIM reaches the chip, the chip's right is the X
function DailyPanel:link()
	local btn = self.claimBtn
	local close = self.shell.close
	if self.free then
		self.free.NextSelectionRight = close
		close.NextSelectionLeft = self.free
		self.free.NextSelectionDown = btn or nil
		if btn then
			btn.NextSelectionUp = self.free
		end
	elseif btn then
		btn.NextSelectionUp = close
	end
end

-- Only when the streak changed (other pushes must not rebuild the claim button under the finger).
function DailyPanel:setProfile(p: any)
	self:freeChip()
	local d = type(p) == "table" and type(p.daily) == "table" and p.daily or {}
	local sig = tostring(d.last) .. ":" .. tostring(d.streak) .. ":" .. tostring(PanelHost.today())
	if sig ~= self.sig then
		self.sig = sig
		self:render()
	end
end

function DailyPanel:render()
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	self.timer = nil
	local m = metrics(P)
	local profile = ui.profile
	local today = PanelHost.today()
	local idx, can, streak = ProgressConfig.dailyState(profile.daily, today)
	self.streakText.Text = tostring(if can then math.max(0, streak - 1) else streak)
	local n = #ProgressConfig.Daily
	local fullW = self.shell.W + 8 -- the body's real width (shell.W leaves room for a scrollbar)
	local inner = fullW - 8 -- room for today's pulse at both ends
	local gap = m.gap
	local cellW = math.floor((inner - gap * (n - 1)) / (n + 0.5)) -- day 7 = 1.5 cells
	local bigW = math.floor(cellW * 1.5)
	local rowW = cellW * (n - 1) + bigW + gap * (n - 1)
	local x = math.floor((fullW - rowW) / 2)
	local cellH = m.cellH
	local y0 = m.padY
	for d = 1, n do
		local reward = ProgressConfig.Daily[d]
		local w = if d == n then bigW else cellW
		local state = if d < idx then "done" elseif d == idx then (if can then "today" else "done") else "next"
		local cell = frame(body, {
			Name = "Day" .. d, Size = UDim2.fromOffset(w, cellH), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x + w / 2, y0 + cellH / 2),
			BackgroundTransparency = if state == "done" then 0.55 else 0.25, BackgroundColor3 = if d == n then Color3.fromRGB(58, 48, 26) else C.raised,
		})
		corner(cell, 10)
		stroke(cell, if state == "today" then C.cyan elseif d == n then GOLD else C.hair, if state == "today" then 2 else 1, 0)
		label(cell, tostring(d), if P then 13 else 15, F.display, if d == n then GOLD elseif state == "today" then C.cyan else C.muted, {
			Size = UDim2.new(1, 0, 0, if P then 20 else 24), Position = UDim2.fromOffset(0, 4), TextXAlignment = UIKit.CENTER,
		})
		local iconY = math.floor(cellH * 0.47)
		local iconS = math.min(if P then 30 else 38, math.floor(cellW * 0.6))
		local col = if d == n then GOLD elseif state == "done" then C.dim else C.silver
		if reward.crate and reward.cash then
			ShopIcons.draw("cash", cell, iconS - 4, col, UDim2.new(0.5, -iconS * 0.55, 0, iconY))
			ShopIcons.draw("crate", cell, iconS, UIKit.colorOf(ProgressConfig.Crates[reward.crate].color), UDim2.new(0.5, iconS * 0.55, 0, iconY))
		elseif reward.crate then
			ShopIcons.draw("crate", cell, iconS, if state == "done" then C.dim else UIKit.colorOf(ProgressConfig.Crates[reward.crate].color), UDim2.new(0.5, 0, 0, iconY))
		else
			ShopIcons.draw("cash", cell, iconS, col, UDim2.new(0.5, 0, 0, iconY))
		end
		local amount = if reward.cash then short(reward.cash) else "x1"
		local amt = label(cell, amount, if P then 12 else 15, F.display, if state == "done" then C.dim else C.silver, {
			Size = UDim2.new(1, -4, 0, if P then 18 else 22), Position = UDim2.new(0, 2, 1, -(if P then 24 else 30)), TextXAlignment = UIKit.CENTER,
		})
		local _ = amt
		if state == "done" then
			local ck = frame(cell, { Size = UDim2.fromOffset(if P then 20 else 24, if P then 20 else 24), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = C.charcoal })
			corner(ck, "full")
			ShopIcons.draw("check", ck, if P then 14 else 16, C.cyan)
		elseif state == "today" then
			local sc = new("UIScale", nil, cell)
			task.spawn(function()
				while sc.Parent and self.alive do
					tween(sc, 0.55, { Scale = 1.05 }, Enum.EasingStyle.Sine)
					task.wait(0.55)
					if not sc.Parent then
						break
					end
					tween(sc, 0.55, { Scale = 1 }, Enum.EasingStyle.Sine)
					task.wait(0.9)
				end
			end)
		end
		x += w + gap
	end
	-- the claim (or the wait), centred under the row
	local y = y0 + cellH + m.claimGap
	local bh = ui:_t(if P then 44 else 52)
	local bw = m.bw
	local btn
	if can then
		btn = self.shell.button(body, {
			name = "Claim", style = "primary", accent = false, size = UDim2.fromOffset(bw, bh), anchor = Vector2.new(0.5, 0), pos = UDim2.new(0.5, 0, 0, y),
			onActivate = function()
				pcall(Net.send, "ClaimDaily")
			end,
		})
		local content = frame(btn, { Size = UDim2.fromScale(1, 1) })
		list(content, "x", 8, Enum.HorizontalAlignment.Center)
		local ic = ShopIcons.draw("daily", content, math.floor(bh * 0.55), C.charcoal)
		ic.LayoutOrder = 1
		local reward = ProgressConfig.Daily[idx]
		if reward.cash then
			ShopIcons.money(content, reward.cash, if P then 16 else 19, C.charcoal, nil, nil, { LayoutOrder = 2 })
		end
		if reward.crate then
			local cr = ShopIcons.draw("crate", content, math.floor(bh * 0.5), C.charcoal)
			cr.LayoutOrder = 3
		end
		UIKit.style(btn)
	else
		local wait = frame(body, { Size = UDim2.fromOffset(bw, bh), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), BackgroundTransparency = 0.3, BackgroundColor3 = C.panel })
		corner(wait, bh // 2)
		stroke(wait, C.hair)
		self.timer = label(wait, "", if P then 16 else 19, F.display, C.muted, { TextXAlignment = UIKit.CENTER })
	end
	body.CanvasSize = UDim2.fromOffset(0, y + bh + m.padY)
	ui.defaultButton = btn or self.free or self.shell.close
	if btn then
		btn.NextSelectionUp = self.shell.close
		self.shell.close.NextSelectionDown = btn
	end
	self.claimBtn = btn
	self:link()
	if ui.input == "Gamepad" then
		pcall(function()
			game:GetService("GuiService").SelectedObject = ui.defaultButton
		end)
	end
	local _ = num
end

return DailyPanel
