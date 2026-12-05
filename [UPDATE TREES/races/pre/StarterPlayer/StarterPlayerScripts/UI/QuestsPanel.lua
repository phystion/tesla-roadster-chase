--!strict
-- QuestsPanel: first the STARTER missions (ProgressConfig.Starter, a green stripe; user: "simple missions at
-- first like play 10 minutes, get x close calls"), then, once those are all claimed, the three quest slots (Easy /
-- Medium / Hard, a coloured stripe each) and the current career step; under either list the INVITE section (Invite a
-- friend), until it has been claimed and the panel closed. Each row: the metric's icon, what to do in words (ProgressConfig.questText: "Drive 3 miles"), a
-- progress bar with numbers, and the reward; when complete the reward turns into the claim button (it pulses).
-- One timer, under the panel's QUESTS title, only once all three slots are claimed: the time to the next new quest
-- (QuestRenew; 2026-11-04, user: "Its under the QUESTS TEXT ... dont add the 24hr timer, only 2 hr. Make it under QUESTS only
-- 1 timer, and make it only appear when all quests are complete"; a clock on each row for a day before that).
-- The server counts and checks everything (ProgressionService). Opened by PanelHost.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local Config = require(UIKit.Shared:WaitForChild("Config"))
local ChaseConfig = require(UIKit.Shared:WaitForChild("ChaseConfig"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, list, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.list, UIKit.new, UIKit.tween
local X = UIKit.X
local num = UIKit.num

local QuestsPanel = {}
QuestsPanel.__index = QuestsPanel

local TIER_COLOR = { Easy = C.silver, Medium = C.cyan, Hard = C.red, Career = Color3.fromRGB(255, 190, 60), Starter = Color3.fromRGB(116, 232, 128), Invite = Color3.fromRGB(116, 200, 255) }

-- Roblox's invite window closed (from here or the lobby's INVITE): the Invite a friend quest is done. Roblox no
-- longer tells a game whether anyone was invited (GameInvitePromptClosed's list is always empty).
SocialService.GameInvitePromptClosed:Connect(function(who)
	if who == Players.LocalPlayer then
		pcall(Net.send, "InviteSent")
	end
end)

local function menuKit(): any
	local ok, mk = pcall(function()
		return require(script.Parent:WaitForChild("MenuKit") :: any) :: any
	end)
	return if ok then mk else nil
end

local function fmt(metric: string, v: number): string
	local def = ProgressConfig.Metrics[metric]
	if def and def.decimals then
		return if v < 10 and v ~= math.floor(v) then string.format("%.1f", math.floor(v * 10) / 10) else UIKit.commas(math.floor(v))
	elseif def and def.unit == "s" then
		return UIKit.time(v)
	end
	return UIKit.commas(math.floor(v))
end

local function clockText(left: number): string
	left = math.max(0, math.floor(left))
	return string.format("%d:%02d:%02d", left // 3600, (left % 3600) // 60, left % 60)
end

-- When a slot's quest is replaced (the server does it: ProgressionService, QuestRenew).
local function renewAt(e: any): number
	local R = ProgressConfig.QuestRenew
	local at = num(e.at) + R.Life
	if e.claimed == true then
		at = math.min(at, num(e.claimedAt) + R.AfterClaim)
	end
	return at
end

-- Is this quest's / career step's police mode still locked for this profile?
local function modeLocked(def: any, profile: any): boolean
	local d = def.mode and ChaseConfig.Difficulty[def.mode]
	return d ~= nil and ChaseConfig.locked(d, profile.levels, profile.owned)
end

function QuestsPanel.new(ui: any): any
	local self = setmetatable({}, QuestsPanel) :: any
	self.ui = ui
	self.alive = true
	self.timers = {}
	self.shell = PanelHost.shell(ui, { name = "Quests", icon = "quests", title = "QUESTS", h = if ui.phone then 380 else 640 }) -- tall enough for all six starter missions on PC
	-- the one timer: right under the title's word, in the gap above the list (shell: title row hh tall, text 15 / 19, centred)
	local P = ui.phone
	local hh = ui:_t(if P then 36 else 42)
	local pd = self.shell.pd
	self.renewClock = frame(self.shell.panel, {
		Name = "RenewClock", Visible = false, Size = UDim2.fromOffset(120, if P then 13 else 16),
		Position = UDim2.fromOffset(pd + hh + 4, pd + math.floor(hh / 2) + (if P then 8 else 10)),
	})
	list(self.renewClock, "x", 4, nil, Enum.VerticalAlignment.Center)
	ShopIcons.draw("clock", self.renewClock, if P then 11 else 13, C.muted).LayoutOrder = 1
	self.renewLabel = label(self.renewClock, "", if P then 11 else 13, F.label, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	-- claimed before this panel opened: no INVITE section (claimed while it's open, the row stays with its check until the panel closes)
	self.inviteDone = type(ui.profile) == "table" and type(ui.profile.invite) == "table" and ui.profile.invite.claimed == true
	-- a player who can't send invites (Roblox's rule) has no Invite a friend row
	task.spawn(function()
		local ok, can = pcall(ui._canInvite, ui)
		if self.alive and ok and can == false then
			self.noInvite = true
			self:render()
		end
	end)
	self:render()
	task.spawn(function()
		while self.alive do
			local now = workspace:GetServerTimeNow()
			for _, t in self.timers do
				t.label.Text = clockText(t.at - now)
			end
			if self.dailyTimer and self.dailyTimer.Parent then
				self.dailyTimer.Text = clockText(86400 - (now % 86400))
			end
			task.wait(1)
		end
	end)
	return self
end

-- The first claimable claim button (buttons are named "Claim_<key>": s1.., 1..3, career, invite), or nil;
-- key: that claim's button only (the tutorial's quest step).
function QuestsPanel:claimButton(key: string?): GuiObject?
	for _, d in self.shell.body:GetDescendants() do
		if d:IsA("GuiButton") and string.sub(d.Name, 1, 6) == "Claim_" and d:GetAttribute("Style") == "primary"
			and (key == nil or d.Name == "Claim_" .. key) then
			return d
		end
	end
	return nil
end

function QuestsPanel:destroy()
	self.alive = false
	self.shell.panel:Destroy()
end

-- Rebuild only on visible changes: claims, completion, the career step, 5% progress steps.
function QuestsPanel:setProfile(p: any)
	local parts = { tostring(p.career) }
	local q = type(p.quests) == "table" and p.quests or {}
	for _, e in (type(q.list) == "table" and q.list or {}) do
		table.insert(parts, tostring(e.id) .. ":" .. tostring(e.at) .. ":" .. tostring(e.claimed) .. ":" .. math.floor(math.min(1, num(e.progress) / math.max(1e-6, num(e.target))) * 20))
	end
	for _, e in ProgressConfig.starterAll(p) do
		table.insert(parts, tostring(e.claimed))
		table.insert(parts, e.def.id .. ":" .. math.floor(math.min(1, ProgressConfig.starterProgress(p, e.def.id) / e.def.target) * 20))
	end
	local inv = type(p.invite) == "table" and p.invite or {}
	table.insert(parts, tostring(inv.sent) .. ":" .. tostring(inv.claimed))
	local step = ProgressConfig.Career[num(p.career)]
	if step then
		table.insert(parts, tostring(math.floor(math.min(1, num(p.careerProg) / step.target) * 20)) .. ":" .. tostring(modeLocked(step, p)))
	end
	local d = type(p.daily) == "table" and p.daily or {}
	table.insert(parts, tostring(d.last) .. ":" .. tostring(d.streak))
	local sig = table.concat(parts, "|")
	if sig ~= self.sig then
		self.sig = sig
		self:render()
	end
end

-- opts: locked (its police mode: a padlock instead of the icon), text / image (instead of the metric's words / icon), noBar, onPress + word (a
-- button that does something other than claim, pressable before the row is complete: the invite).
function QuestsPanel:row(y: number, tierColor: Color3, metric: string, target: number, progress: number, claimed: boolean, reward: any, claimKey: string, opts: any?): (number, any?)
	local ui, P = self.ui, self.ui.phone
	local o = opts or {}
	local body, W = self.shell.body, self.shell.W
	local rowH = if P then 62 else 74
	local row = frame(body, { Name = "Quest_" .. claimKey, BackgroundTransparency = 0.35, BackgroundColor3 = C.raised, Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	corner(row, 10)
	local stripe = frame(row, { BackgroundTransparency = 0, BackgroundColor3 = tierColor, Size = UDim2.new(0, 4, 1, -16), Position = UDim2.fromOffset(6, 8) })
	corner(stripe, 2)
	local def = ProgressConfig.Metrics[metric] or {}
	local iconD = if P then 34 else 42
	-- (a metric's art has its own margin and takes the whole box, or a detailed icon is a blur at this size)
	local image = o.image or (if o.locked then nil else ProgressConfig.Icons[def.icon or ""])
	local icon = if o.locked then "lock" else def.icon or "star"
	local box = frame(row, { Size = UDim2.fromOffset(iconD, iconD), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal })
	corner(box, 8)
	if image then
		local k = if o.image then 0.84 else 1
		new("ImageLabel", { BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(k, k), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) }, box)
	else
		ShopIcons.draw(icon, box, math.floor(iconD * 0.62), if o.locked then C.muted else tierColor)
	end
	local tx = 16 + iconD + (if P then 10 else 14)
	local btnW = if P then 104 else 124
	local done = progress >= target
	-- what to do, in words (wraps, and shrinks if it still doesn't fit)
	local textH = if o.noBar then rowH - 16 else (if P then 31 else 38)
	local words = label(row, o.text or ProgressConfig.questText(metric, target), 16, F.label, if o.locked then C.muted else C.silver, {
		Size = UDim2.fromOffset(W - (tx + btnW + 20), textH), Position = UDim2.fromOffset(tx, if P then 8 else 9),
		TextWrapped = true,
	})
	-- (a size cap is in screen px, the panel's UIScale doesn't reach it: at 16 the words were tiny on a big screen)
	new("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(words.TextSize * (ui.scale or 1))), MinTextSize = 8 }, words)
	words.TextScaled = true
	if not o.noBar then
		-- progress bar + numbers
		local barW = W - (tx + btnW + 20) - (if P then 70 else 90)
		local track = frame(row, { BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(barW, if P then 7 else 8), Position = UDim2.fromOffset(tx, if P then 44 else 54) })
		corner(track, "full")
		local k = math.clamp(progress / math.max(1e-6, target), 0, 1)
		local fill = frame(track, { BackgroundTransparency = 0, BackgroundColor3 = if claimed then C.dim else tierColor, Size = UDim2.fromScale(k, 1) })
		corner(fill, "full")
		label(row, fmt(metric, math.min(progress, target)) .. "/" .. fmt(metric, target), if P then 10 else 12, F.label, C.muted, {
			Size = UDim2.fromOffset(if P then 66 else 86, if P then 16 else 18), Position = UDim2.fromOffset(tx + barW + 6, if P then 39 else 49),
		})
	end
	-- reward / claim
	local bh = ui:_t(if P then 38 else 44)
	local btn
	if claimed then
		local tag = frame(row, { Size = UDim2.fromOffset(btnW, bh), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundTransparency = 0.3, BackgroundColor3 = C.panel })
		corner(tag, 8)
		ShopIcons.draw("check", tag, math.floor(bh * 0.55), C.cyan)
	else
		btn = self.shell.button(row, {
			name = "Claim_" .. claimKey, style = if done or o.onPress then "primary" else "disabled", size = UDim2.fromOffset(btnW, bh),
			anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -10, 0.5, 0), selectable = done or o.onPress ~= nil,
			onActivate = function()
				if o.onPress then
					o.onPress()
				else
					pcall(Net.send, "ClaimQuest", claimKey)
				end
			end,
		})
		local content = frame(btn, { Size = UDim2.fromScale(1, 1) })
		list(content, "x", 6, Enum.HorizontalAlignment.Center)
		if o.word then
			label(content, o.word, if P then 11 else 13, F.label, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 0 })
		end
		if reward.cash then
			ShopIcons.money(content, reward.cash, if P then 12 else 14, C.silver, nil, nil, { LayoutOrder = 1 })
		end
		if reward.crate then
			local ic = ShopIcons.draw("crate_" .. string.lower(reward.crate), content, if P then 16 else 18, C.silver)
			ic.LayoutOrder = 2
		end
		if reward.item then
			-- the career's last prize: its paint bucket
			local it = Config.findCosmetic(reward.item[1], reward.item[2])
			local mk = menuKit()
			local bk = it and mk and mk.bucket(content, if P then 18 else 22, UIKit.colorOf(it.color))
			if bk then
				bk.LayoutOrder = 3
			end
		end
		UIKit.style(btn)
		if not done then
			if not o.onPress then
				btn = nil
			end
		else
			local sc = new("UIScale", nil, btn)
			task.spawn(function()
				while sc.Parent and self.alive do
					tween(sc, 0.5, { Scale = 1.06 }, Enum.EasingStyle.Sine)
					task.wait(0.5)
					if not sc.Parent then
						break
					end
					tween(sc, 0.5, { Scale = 1 }, Enum.EasingStyle.Sine)
					task.wait(0.9)
				end
			end)
		end
	end
	return y + rowH + (if P then 6 else 10), btn
end

-- The bottom section, once (user: "add separate section for invite a friend call it INVITE, obviously make the section
-- and quest disappear after claimed and closing the quests ui"): Invite a friend (ProgressConfig.Invite). Its button
-- opens Roblox's invite window; when that has closed (the InviteSent report; PanelHost's badge lights) the same button
-- claims the crate. Claimed, the row shows its check until this panel closes; the next panel has no section.
function QuestsPanel:inviteSection(y: number, buttons: { any }): number
	local ui, P = self.ui, self.ui.phone
	local inv = type(ui.profile.invite) == "table" and ui.profile.invite or {}
	local claimed = inv.claimed == true
	if self.inviteDone or (self.noInvite and inv.sent ~= true and not claimed and not RunService:IsStudio()) then
		return y
	end
	local head = frame(self.shell.body, { Size = UDim2.fromOffset(self.shell.W, if P then 22 else 26), Position = UDim2.fromOffset(4, y + 2) })
	list(head, "x", 8)
	label(head, "INVITE", if P then 11 else 13, F.label, TIER_COLOR.Invite, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	y += (if P then 26 else 32)
	local mk = menuKit()
	local sent = inv.sent == true or claimed
	local btn
	y, btn = self:row(y, TIER_COLOR.Invite, "", 1, if sent then 1 else 0, claimed, ProgressConfig.Invite, "invite", {
		text = "Invite a friend", image = mk and mk.Icons and mk.Icons.invite, noBar = true,
		word = if sent then nil else "INVITE",
		onPress = if sent then nil else function()
			task.spawn(ui._invite, ui)
		end,
	})
	if btn then
		table.insert(buttons, btn)
	end
	return y
end

-- The daily reward card: gift icon, DAILY + day n/7, today's reward as a claim button (pulses),
-- or, once claimed, the time to the next day.
function QuestsPanel:dailyCard(y: number, buttons: { any }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local profile = ui.profile
	local idx, can = ProgressConfig.dailyState(profile.daily, PanelHost.today())
	local rowH = if P then 56 else 66
	local gold = Color3.fromRGB(255, 190, 60)
	local row = frame(body, { Name = "Daily", BackgroundTransparency = 0.35, BackgroundColor3 = C.raised, Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	corner(row, 10)
	local stripe = frame(row, { BackgroundTransparency = 0, BackgroundColor3 = gold, Size = UDim2.new(0, 4, 1, -16), Position = UDim2.fromOffset(6, 8) })
	corner(stripe, 2)
	local iconD = if P then 34 else 42
	local box = frame(row, { Size = UDim2.fromOffset(iconD, iconD), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal })
	corner(box, 8)
	ShopIcons.draw("daily", box, math.floor(iconD * 0.62), gold)
	local tx = 16 + iconD + (if P then 10 else 14)
	local head = frame(row, { Size = UDim2.new(0, 200, 1, 0), Position = UDim2.fromOffset(tx, 0) })
	list(head, "x", 8, nil, Enum.VerticalAlignment.Center)
	label(head, "DAILY", if P then 11 else 13, F.label, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	label(head, idx .. "/" .. #ProgressConfig.Daily, if P then 13 else 16, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local btnW = if P then 104 else 124
	local bh = ui:_t(if P then 38 else 44)
	if can then
		local reward = ProgressConfig.Daily[idx] or {}
		local btn = self.shell.button(row, {
			name = "ClaimDaily", style = "primary", size = UDim2.fromOffset(btnW, bh), anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -10, 0.5, 0),
			onActivate = function()
				pcall(Net.send, "ClaimDaily")
			end,
		})
		local content = frame(btn, { Size = UDim2.fromScale(1, 1) })
		list(content, "x", 6, Enum.HorizontalAlignment.Center)
		if reward.cash then
			ShopIcons.money(content, reward.cash, if P then 12 else 14, C.charcoal, nil, nil, { LayoutOrder = 1 })
		end
		if reward.crate then
			local ic = ShopIcons.draw("crate", content, if P then 16 else 18, C.charcoal)
			ic.LayoutOrder = 2
		end
		UIKit.style(btn)
		local sc = new("UIScale", nil, btn)
		task.spawn(function()
			while sc.Parent and self.alive do
				tween(sc, 0.5, { Scale = 1.06 }, Enum.EasingStyle.Sine)
				task.wait(0.5)
				if not sc.Parent then
					break
				end
				tween(sc, 0.5, { Scale = 1 }, Enum.EasingStyle.Sine)
				task.wait(0.9)
			end
		end)
		table.insert(buttons, btn)
	else
		local tag = frame(row, { Size = UDim2.fromOffset(btnW, bh), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundTransparency = 0.3, BackgroundColor3 = C.panel })
		corner(tag, 8)
		self.dailyTimer = label(tag, "", if P then 12 else 14, F.display, C.muted, { TextXAlignment = UIKit.CENTER })
	end
	return y + rowH + (if P then 10 else 14)
end

function QuestsPanel:render()
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	self.timers = {}
	self.renewClock.Visible = false
	local profile = ui.profile
	local y = 4
	local buttons = {}
	-- (the DAILY card moved out again: daily rewards live in the main menu only)
	local starter = ProgressConfig.starterAll(profile) -- all of this player's, claimed ones marked
	if #starter > 0 then
		-- (counted from the rows: the tutorial's own mission is listed only for tutorial players)
		local claimedN = 0
		for _, e in starter do
			if e.claimed then
				claimedN += 1
			end
		end
		local head = frame(body, { Size = UDim2.fromOffset(self.shell.W, if P then 22 else 26), Position = UDim2.fromOffset(4, y) })
		list(head, "x", 8)
		label(head, "STARTER", if P then 11 else 13, F.label, TIER_COLOR.Starter, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		label(head, claimedN .. "/" .. #starter, if P then 11 else 13, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		y += (if P then 26 else 32)
		for _, e in starter do
			local btn
			local prog = if e.claimed then e.def.target else ProgressConfig.starterProgress(profile, e.def.id)
			y, btn = self:row(y, TIER_COLOR.Starter, e.def.metric, e.def.target, prog, e.claimed, e.def, "s" .. e.index)
			if btn then
				table.insert(buttons, btn)
			end
		end
		y = self:inviteSection(y, buttons)
		self:finish(y, buttons)
		return
	end
	local q = type(profile.quests) == "table" and profile.quests or {}
	local listQ = if type(q.list) == "table" then q.list else {}
	local allClaimed = #listQ > 0
	local nextQuest = math.huge
	for i, e in listQ do
		local reward = ProgressConfig.questDef(tostring(e.id)) or {}
		local btn
		y, btn = self:row(y, TIER_COLOR[e.tier] or C.silver, e.metric, num(e.target), num(e.progress), e.claimed == true, reward, tostring(i))
		if btn then
			table.insert(buttons, btn)
		end
		allClaimed = allClaimed and e.claimed == true
		nextQuest = math.min(nextQuest, renewAt(e))
	end
	if allClaimed then
		self.renewLabel.Text = clockText(nextQuest - workspace:GetServerTimeNow())
		self.renewClock.Visible = true
		table.insert(self.timers, { label = self.renewLabel, at = nextQuest })
	end
	-- career
	local step = ProgressConfig.Career[num(profile.career)]
	local head = frame(body, { Size = UDim2.fromOffset(self.shell.W, if P then 22 else 26), Position = UDim2.fromOffset(4, y + 2) })
	list(head, "x", 8)
	label(head, "CAREER", if P then 11 else 13, F.label, TIER_COLOR.Career, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	label(head, math.min(num(profile.career), #ProgressConfig.Career) .. "/" .. #ProgressConfig.Career, if P then 11 else 13, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	y += (if P then 26 else 32)
	if step then
		local btn
		y, btn = self:row(y, TIER_COLOR.Career, step.metric, step.target, num(profile.careerProg), false, step, "career", { locked = modeLocked(step, profile) })
		if btn then
			table.insert(buttons, btn)
		end
	else
		local done = frame(body, { Size = UDim2.fromOffset(self.shell.W, if P then 40 else 50), Position = UDim2.fromOffset(4, y), BackgroundTransparency = 0.35, BackgroundColor3 = C.raised })
		corner(done, 10)
		ShopIcons.draw("check", done, if P then 24 else 30, TIER_COLOR.Career)
		y += (if P then 46 else 58)
	end
	y = self:inviteSection(y, buttons)
	self:finish(y, buttons)
end

function QuestsPanel:finish(y: number, buttons: { any })
	local ui = self.ui
	local body = self.shell.body
	body.CanvasSize = UDim2.fromOffset(0, y)
	UIKit.linkV(buttons)
	if buttons[1] then
		buttons[1].NextSelectionUp = self.shell.close
	end
	self.shell.close.NextSelectionDown = buttons[1]
	ui.defaultButton = buttons[1] or self.shell.close
	if ui.input == "Gamepad" then
		local sel = game:GetService("GuiService").SelectedObject
		if not (sel and sel.Parent and sel:IsDescendantOf(self.shell.panel)) then
			pcall(function()
				game:GetService("GuiService").SelectedObject = ui.defaultButton
			end)
		end
	end
end

return QuestsPanel
