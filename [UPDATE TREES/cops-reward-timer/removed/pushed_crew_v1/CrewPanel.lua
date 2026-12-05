--!strict
-- CrewPanel: crews (2026-11-06, the "cops reward timer + community + crew" local copy; user: "add a secition where
-- palyers can Join Crew, Create Crew , and Leaderboard for Top Gangs which takes a collection of players Best Chase,
-- There should be crew names, crew tag (max 3 letters), and a invite code people type to join"). The HUD's CREW button
-- opens it (PanelHost "Crew"). The rules are Shared/CrewConfig's: the server (CrewService) checks the same ones.
-- Tabs (L1 / R1 on a pad): not in a crew JOIN / CREATE / TOP GANGS; in one MY CREW / TOP GANGS.
--   JOIN: the invite code box and JOIN (lit once the code is whole).
--   CREATE: a preview of the tag (as it shows before your name over your car and character), the name and tag boxes,
--   CREATE (lit once both pass the rules).
--   MY CREW: the crew's tag and name, members (n / max), its total Best Chase and its TOP GANGS place; the invite
--   code (select it to copy); the members by Best Chase (the owner starred, you striped); LEAVE (press twice).
--   TOP GANGS: place, [TAG] name, members, total Best Chase (the sum of its members'); your crew striped.
-- A refusal shows one short red line (WHY).
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local TextField = require(script.Parent:WaitForChild("TextField"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local CrewConfig = require(UIKit.Shared:WaitForChild("CrewConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, list, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.list, UIKit.new
local X = Enum.AutomaticSize.X
local player = Players.LocalPlayer

local CrewPanel = {}
CrewPanel.__index = CrewPanel

local TAB_WORD = { join = "JOIN", create = "CREATE", mine = "MY CREW", top = "TOP GANGS" }
local WHY = {
	name = "NAME: " .. CrewConfig.Name.Min .. "-" .. CrewConfig.Name.Max .. " LETTERS / NUMBERS",
	tag = "TAG: " .. CrewConfig.Tag.Min .. "-" .. CrewConfig.Tag.Max .. " LETTERS",
	filtered = "NOT ALLOWED",
	taken = "NAME TAKEN",
	code = "CODE NOT FOUND",
	full = "CREW FULL",
	increw = "LEAVE YOUR CREW FIRST",
	nocrew = "NOT IN A CREW",
	cash = "NOT ENOUGH CASH",
	try = "TRY AGAIN",
	busy = "TRY AGAIN",
}
local TOP_FRESH = 20 -- s before TOP GANGS asks the server again (the server reads the board once a minute)
local LEAVE_ARM = 3 -- s the second LEAVE press has

-- colours: the tag badge (fill, its darker stroke, the letters), the places' medals, the owner's star
local TAG_FILL, TAG_EDGE = Color3.fromRGB(16, 58, 70), Color3.fromRGB(9, 33, 40)
local GOLD = Color3.fromRGB(255, 205, 80)
local MEDAL = { Color3.fromRGB(255, 205, 80), Color3.fromRGB(206, 213, 222), Color3.fromRGB(214, 142, 84) }

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function centreStroke(s: any)
	pcall(function()
		s.BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
end

-- A card standing off the panel: a darker lip under the face, the face shaded top to bottom, its outline a darker
-- shade of the face. stripe = a cyan bar down its left (you / your crew).
local function card(parent: Instance, name: string, x: number, y: number, w: number, h: number, stripe: boolean?): any
	local lip = frame(parent, {
		Name = name .. "_Lip", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal,
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y + 3),
	})
	corner(lip, 10)
	local f = frame(parent, {
		Name = name, BackgroundTransparency = 0.08, BackgroundColor3 = C.raised,
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y),
	})
	corner(f, 10)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(196, 200, 206)) }, f)
	centreStroke(UIKit.stroke(f, shade(C.raised, 0.62), 1, 0))
	if stripe then
		local s = frame(f, { Name = "Stripe", BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.new(0, 4, 1, -14), Position = UDim2.fromOffset(6, 7) })
		corner(s, 2)
	end
	return f
end

-- [TAG] as a badge: the letters in cyan on a dark cyan fill
local function tagChip(parent: Instance, tag: string, size: number, props: any?): any
	local chip = frame(parent, {
		Name = "Tag", AutomaticSize = X, Size = UDim2.fromOffset(0, math.floor(size * 1.75)),
		BackgroundTransparency = 0, BackgroundColor3 = TAG_FILL,
	})
	corner(chip, 6)
	centreStroke(UIKit.stroke(chip, TAG_EDGE, 1.5, 0))
	UIKit.pad(chip, math.floor(size * 0.55), math.floor(size * 0.55), 0, 0)
	label(chip, tag, size, F.display, C.cyan, { Name = "Letters", AutomaticSize = X, Size = UDim2.fromScale(0, 1) })
	if props then
		for k, v in props do
			chip[k] = v
		end
	end
	return chip
end

local function headshot(parent: Instance, userId: any, d: number, props: any?): any
	local img = new("ImageLabel", {
		Name = "Head", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(d, d),
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(userId) .. "&w=48&h=48",
	}, parent)
	corner(img, "full")
	if props then
		for k, v in props do
			img[k] = v
		end
	end
	return img
end

-- the place on TOP GANGS: 1-3 a medal (its outline a darker shade), then the plain number
local function place(parent: Instance, rank: number, d: number, size: number, props: any?): any
	local medal = MEDAL[rank]
	local h = frame(parent, { Name = "Place", Size = UDim2.fromOffset(d, d) })
	if medal then
		h.BackgroundTransparency = 0
		h.BackgroundColor3 = medal
		corner(h, "full")
		centreStroke(UIKit.stroke(h, shade(medal, 0.6), 1.5, 0))
	end
	label(h, tostring(rank), size, F.display, if medal then C.charcoal else C.muted, { Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER })
	if props then
		for k, v in props do
			h[k] = v
		end
	end
	return h
end

function CrewPanel.new(ui: any): any
	local self = setmetatable({}, CrewPanel) :: any
	self.ui = ui
	local P = ui.phone
	self.shell = PanelHost.shell(ui, { name = "Crew", icon = "crew", title = "CREW", h = if P then 372 else 580 })
	local shell = self.shell
	shell.panel.Active = true -- taps on the panel stay on it (only a tap outside closes it)
	-- the tab row sits above the scrolling body
	local pd = shell.pd
	local body = shell.body
	local tabH = ui:_t(if P then 32 else 38)
	local bodyY = body.Position.Y.Offset
	self.tabH = tabH
	self.tabBar = frame(shell.panel, { Name = "Tabs", Size = UDim2.new(1, -pd * 2, 0, tabH), Position = UDim2.fromOffset(pd, bodyY) })
	local top = bodyY + tabH + (if P then 8 else 12)
	body.Position = UDim2.fromOffset(pd, top)
	body.Size = UDim2.new(1, -pd * 2, 1, -(top + pd))
	self.crew = nil
	self.loading = true
	self.tab = if player:GetAttribute("CrewId") then "mine" else "join"
	self.joinCode, self.newName, self.newTag = "", "", ""
	self.conns = {
		player:GetAttributeChangedSignal("CrewId"):Connect(function()
			self:fetchInfo()
		end),
	}
	self:render()
	self:fetchInfo()
	return self
end

function CrewPanel:destroy()
	self.dead = true
	for _, c in self.conns or {} do
		c:Disconnect()
	end
	self.shell.panel:Destroy()
end

-- Gamepad (PanelHost hands the panel's keys here): B closes, L1 / R1 change the tab.
function CrewPanel:onKey(kc: Enum.KeyCode)
	if kc == Enum.KeyCode.ButtonB then
		PanelHost.close()
	elseif kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 then
		local tabs = self:tabs()
		local i = table.find(tabs, self.tab) or 1
		i += if kc == Enum.KeyCode.ButtonR1 then 1 else -1
		self:select(tabs[(i - 1) % #tabs + 1])
	end
end

function CrewPanel:tabs(): { string }
	if self.crew or (self.loading and player:GetAttribute("CrewId")) then
		return { "mine", "top" }
	end
	return { "join", "create", "top" }
end

function CrewPanel:select(tab: string)
	if self.dead then
		return
	end
	self.tab = tab
	self.answerText = nil
	self.leaveAt = nil
	if tab == "top" or tab == "mine" then
		self:fetchTop(false)
	end
	self:render()
end

-- The crew as the server has it now (on open, and whenever CrewId changes).
function CrewPanel:fetchInfo()
	if self.fetching then
		self.fetchAgain = true
		return
	end
	self.fetching = true
	task.spawn(function()
		local res
		for tries = 1, 3 do
			res = Net.invoke("CrewInfo")
			if self.dead or (type(res) == "table" and res.ok) then
				break
			end
			task.wait(1.2 * tries)
		end
		self.fetching = false
		if self.dead then
			return
		end
		local had = self.crew
		self.loading = false
		if type(res) == "table" and res.ok then
			self.crew = res.crew
		end
		if self.crew and (self.tab == "join" or self.tab == "create") then
			self.tab = "mine"
		elseif not self.crew and self.tab == "mine" then
			self.tab = "join"
		end
		-- (a redraw would drop the focus of a box being typed in: only when something changed)
		if had ~= nil or self.crew ~= nil or self.tab == "mine" or self.tab == "top" then
			self:render()
		end
		if self.crew then
			self:fetchTop(false)
		end
		if self.fetchAgain then
			self.fetchAgain = false
			self:fetchInfo()
		end
	end)
end

function CrewPanel:fetchTop(force: boolean)
	if self.topLoading or (not force and self.topAt and os.clock() - self.topAt < TOP_FRESH) then
		return
	end
	self.topLoading = true
	task.spawn(function()
		local res = Net.invoke("CrewTop")
		self.topLoading = false
		if self.dead then
			return
		end
		if type(res) == "table" and res.ok and type(res.rows) == "table" then
			self.topRows = res.rows
			self.topAt = os.clock()
		elseif not self.topRows then
			self.topRows = {}
			self.topFailed = true
		end
		if self.tab == "top" or self.tab == "mine" then
			self:render()
		end
	end)
end

-- The red line under a tab's controls (no redraw: a box keeps its focus).
function CrewPanel:showAnswer(text: string?)
	self.answerText = text
	local a = self.answerLabel
	if a and a.Parent then
		a.Text = text or ""
	end
end

function CrewPanel:done(res: any)
	if type(res) == "table" and res.ok then
		self.crew = res.crew
		self.loading = false
		self.joinCode, self.newName, self.newTag = "", "", ""
		self.answerText = nil
		self.tab = if self.crew then "mine" else "join"
		self.topAt = nil -- the board changed
		UIKit.sound("confirm")
		self:fetchTop(true)
		self:render()
		return true
	end
	UIKit.sound("error")
	self:showAnswer(WHY[type(res) == "table" and res.why or "try"] or WHY.try)
	return false
end

function CrewPanel:join()
	local code = CrewConfig.cleanCode(self.joinCode)
	if not code then
		UIKit.sound("error")
		self:showAnswer(WHY.code)
		return
	end
	if self.acting then
		return
	end
	self.acting = true
	self:showAnswer(nil)
	task.spawn(function()
		local res = Net.invoke("CrewJoin", code)
		self.acting = false
		if not self.dead then
			self:done(res)
		end
	end)
end

function CrewPanel:create()
	local name = CrewConfig.cleanName(self.newName)
	local tag = CrewConfig.cleanTag(self.newTag)
	if not name or not tag then
		UIKit.sound("error")
		self:showAnswer(if not name then WHY.name else WHY.tag)
		return
	end
	if self.acting then
		return
	end
	self.acting = true
	self:showAnswer(nil)
	task.spawn(function()
		local res = Net.invoke("CrewCreate", name, tag)
		self.acting = false
		if not self.dead then
			self:done(res)
		end
	end)
end

function CrewPanel:leave(btn: any)
	local now = os.clock()
	if not self.leaveAt or now - self.leaveAt > LEAVE_ARM then
		-- first press: SURE? for a moment
		self.leaveAt = now
		local lbl = btn:FindFirstChild("Label")
		if lbl then
			lbl.Text = "SURE?"
		end
		task.delay(LEAVE_ARM, function()
			if self.leaveAt == now and lbl and lbl.Parent then
				self.leaveAt = nil
				lbl.Text = "LEAVE"
			end
		end)
		return
	end
	if self.acting then
		return
	end
	self.acting = true
	self.leaveAt = nil
	task.spawn(function()
		local res = Net.invoke("CrewLeave")
		self.acting = false
		if self.dead then
			return
		end
		if type(res) == "table" and res.ok then
			self.crew = nil
			self.tab = "join"
			self.answerText = nil
			self.topAt = nil
			UIKit.sound("back")
			self:render()
		else
			UIKit.sound("error")
			self:showAnswer(WHY[type(res) == "table" and res.why or "try"] or WHY.try)
		end
	end)
end

function CrewPanel:render()
	if self.dead then
		return
	end
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local selName
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.shell.panel) then
		selName = sel.Name
	end
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in self.tabBar:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	self.answerLabel = nil
	local tabs = self:tabs()
	if not table.find(tabs, self.tab) then
		self.tab = tabs[1]
	end
	-- the tab row
	local rows: { { any } } = {}
	local tabRow = {}
	local gap = 6
	local innerW = W + 8
	local tw = (innerW - gap * (#tabs - 1)) / #tabs
	for i, t in tabs do
		local b = self.shell.button(self.tabBar, {
			name = "Tab_" .. t, text = TAB_WORD[t], style = if t == self.tab then "tabOn" else "tab", font = F.display,
			textSize = if P then 10 else 12, size = UDim2.fromOffset(tw, self.tabH), pos = UDim2.fromOffset((i - 1) * (tw + gap), 0), radius = 8,
			onActivate = function()
				self:select(t)
			end,
		})
		table.insert(tabRow, b)
	end
	UIKit.linkH(tabRow)
	table.insert(rows, tabRow)
	local y = 4
	if self.loading and self.tab == "mine" then
		label(body, "LOADING", if P then 12 else 14, F.display, C.muted, { Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER })
		y += 60
	elseif self.tab == "join" then
		y = self:renderJoin(y, rows)
	elseif self.tab == "create" then
		y = self:renderCreate(y, rows)
	elseif self.tab == "mine" then
		y = self:renderMine(y, rows)
	else
		y = self:renderTop(y, rows)
	end
	body.CanvasSize = UDim2.fromOffset(0, y)
	-- gamepad: rows link up / down (the first control of each row)
	for i, r in rows do
		for _, b in r do
			b.NextSelectionUp = if rows[i - 1] then rows[i - 1][1] else self.shell.close
			b.NextSelectionDown = if rows[i + 1] then rows[i + 1][1] else nil
		end
	end
	self.shell.close.NextSelectionDown = rows[1] and rows[1][1]
	ui.defaultButton = (rows[2] and rows[2][1]) or rows[1][1]
	if ui.input == "Gamepad" then
		local target = (selName and self.shell.panel:FindFirstChild(selName, true)) or ui.defaultButton
		pcall(function()
			GuiService.SelectedObject = target
		end)
	end
end

-- the red answer line (one per tab), at y; returns the next y
function CrewPanel:answerLine(y: number): number
	local P = self.ui.phone
	local h = if P then 22 else 26
	self.answerLabel = label(self.shell.body, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(self.shell.W, h), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER,
	})
	return y + h + 6
end

function CrewPanel:renderJoin(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	-- the crew icon in a well, over the box
	local iconD = if P then 54 else 76
	local well = frame(body, {
		Name = "JoinIcon", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(iconD + 18, iconD + 18),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(4 + W / 2, y),
	})
	corner(well, 14)
	ShopIcons.draw("crew", well, iconD, C.silver)
	y += iconD + 18 + (if P then 12 else 18)
	local rowH = ui:_t(if P then 40 else 48)
	local bw = if P then 96 else 124
	local fw = math.min(W, if P then 330 else 400)
	local row = frame(body, { Name = "JoinRow", Size = UDim2.fromOffset(fw, rowH), Position = UDim2.fromOffset(4 + (W - fw) / 2, y) })
	local go: any = nil
	local field = TextField.new(self.shell.button, row, {
		name = "Join_Code", size = UDim2.fromOffset(fw - bw - 8, rowH), placeholder = "INVITE CODE", text = self.joinCode,
		textSize = if P then 15 else 18,
		filter = function(t: string): string
			return CrewConfig.typing("code", t)
		end,
		onChange = function(t: string)
			self.joinCode = t
			if go and go.Parent then
				UIKit.style(go, if CrewConfig.cleanCode(t) then "primary" else "disabled")
			end
		end,
		onEnter = function()
			self:join()
		end,
	})
	go = self.shell.button(row, {
		name = "Join_Go", text = "JOIN", style = if CrewConfig.cleanCode(self.joinCode) then "primary" else "disabled",
		font = F.display, textSize = if P then 12 else 14, size = UDim2.fromOffset(bw, rowH),
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, 0), radius = 8,
		onActivate = function()
			self:join()
		end,
	})
	UIKit.linkH({ field.root, go })
	table.insert(rows, { field.root, go })
	y += rowH + 8
	return self:answerLine(y)
end

function CrewPanel:renderCreate(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	-- the preview: [TAG] crew name, and under it the tag before your name as it shows over your car / character
	local cardH = if P then 74 else 92
	local pv = card(body, "Preview", 4, y, W, cardH)
	local line1 = frame(pv, {
		Name = "Line1", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 30 else 38),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then 8 else 10),
	})
	list(line1, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local chip = tagChip(line1, "", if P then 13 else 16, { LayoutOrder = 1 })
	local crewName = label(line1, "", if P then 15 else 19, F.display, C.silver, { Name = "CrewName", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local line2 = frame(pv, {
		Name = "Line2", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 22 else 26),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if P then 8 else 10)),
	})
	list(line2, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	UIKit.carIcon(line2, if P then 16 else 20, C.muted).LayoutOrder = 1
	local overName = label(line2, "", if P then 11 else 13, F.label, C.muted, { Name = "OverName", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local letters = chip:FindFirstChild("Letters")
	local function preview()
		local tag = CrewConfig.cleanTag(self.newTag)
		local name = CrewConfig.cleanName(self.newName)
		if letters then
			letters.Text = tag or string.rep("-", CrewConfig.Tag.Max)
			letters.TextColor3 = if tag then C.cyan else C.dim
		end
		crewName.Text = name or "CREW NAME"
		crewName.TextColor3 = if name then C.silver else C.dim
		overName.Text = CrewConfig.tagText(tag or string.rep("-", CrewConfig.Tag.Max)) .. player.DisplayName
	end
	preview()
	y += cardH + 3 + (if P then 10 else 14)
	-- the name and tag boxes
	local rowH = ui:_t(if P then 40 else 48)
	local tagW = if P then 92 else 116
	local row = frame(body, { Name = "CreateRow", Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(4, y) })
	local go: any = nil
	local function lit()
		if go and go.Parent then
			local ok = CrewConfig.cleanName(self.newName) ~= nil and CrewConfig.cleanTag(self.newTag) ~= nil
			UIKit.style(go, if ok then "primary" else "disabled")
		end
	end
	local nameField = TextField.new(self.shell.button, row, {
		name = "Create_Name", size = UDim2.fromOffset(W - tagW - 8, rowH), placeholder = "CREW NAME", text = self.newName,
		textSize = if P then 14 else 17,
		filter = function(t: string): string
			return CrewConfig.typing("name", t)
		end,
		onChange = function(t: string)
			self.newName = t
			preview()
			lit()
		end,
	})
	local tagField = TextField.new(self.shell.button, row, {
		name = "Create_Tag", size = UDim2.fromOffset(tagW, rowH), anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, 0),
		placeholder = "TAG", text = self.newTag, textSize = if P then 15 else 18,
		filter = function(t: string): string
			return CrewConfig.typing("tag", t)
		end,
		onChange = function(t: string)
			self.newTag = t
			preview()
			lit()
		end,
		onEnter = function()
			self:create()
		end,
	})
	UIKit.linkH({ nameField.root, tagField.root })
	table.insert(rows, { nameField.root, tagField.root })
	y += rowH + (if P then 8 else 12)
	-- CREATE (its cost on it when crews cost cash)
	local bh = ui:_t(if P then 40 else 48)
	local bw = math.min(W, if P then 220 else 260)
	local cost = CrewConfig.Create.Cost or 0
	go = self.shell.button(body, {
		name = "Create_Go", text = if cost > 0 then nil else "CREATE", style = "disabled", font = F.display,
		textSize = if P then 12 else 14, size = UDim2.fromOffset(bw, bh), anchor = Vector2.new(0.5, 0),
		pos = UDim2.fromOffset(4 + W / 2, y), radius = 8,
		onActivate = function()
			self:create()
		end,
	})
	if cost > 0 then
		local content = frame(go, { Size = UDim2.fromScale(1, 1) })
		list(content, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		label(content, "CREATE", if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		ShopIcons.money(content, cost, if P then 12 else 14, C.silver, nil, nil, { LayoutOrder = 2 })
	end
	lit()
	table.insert(rows, { go })
	y += bh + 8
	return self:answerLine(y)
end

function CrewPanel:renderMine(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local crew = self.crew
	-- the header: [TAG] name; members, total Best Chase, TOP GANGS place
	local cardH = if P then 78 else 96
	local head = card(body, "Header", 4, y, W, cardH)
	local line1 = frame(head, {
		Name = "Line1", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 30 else 38),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then 8 else 11),
	})
	list(line1, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	tagChip(line1, tostring(crew.tag or ""), if P then 13 else 16, { LayoutOrder = 1 })
	label(line1, tostring(crew.name or ""), if P then 15 else 19, F.display, C.silver, { Name = "CrewName", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local line2 = frame(head, {
		Name = "Line2", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 22 else 26),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if P then 9 else 12)),
	})
	list(line2, "x", if P then 12 else 18, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ts = if P then 12 else 14
	local members = frame(line2, { Name = "Members", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	list(members, "x", 4, nil, Enum.VerticalAlignment.Center)
	ShopIcons.draw("crew", members, ts + 6, C.silver).LayoutOrder = 1
	label(members, tostring(crew.count or 0) .. "/" .. tostring(crew.max or CrewConfig.MaxMembers), ts, F.display, C.silver, {
		AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
	})
	ShopIcons.money(line2, tonumber(crew.total) or 0, ts, C.silver, nil, nil, { LayoutOrder = 2 })
	local rank
	for _, r in self.topRows or {} do
		if r.id == crew.id then
			rank = r.rank
			break
		end
	end
	if rank then
		place(line2, rank, if P then 22 else 26, if P then 10 else 12, { LayoutOrder = 3 })
	end
	y += cardH + 3 + (if P then 8 else 12)
	-- the invite code (a box you can select the code in, to copy it)
	local codeH = if P then 50 else 60
	local cc = card(body, "Invite", 4, y, W, codeH)
	label(cc, "INVITE CODE", if P then 10 else 12, F.label, C.muted, {
		Size = UDim2.new(0.45, -16, 1, 0), Position = UDim2.fromOffset(16, 0), TextXAlignment = UIKit.LEFT,
	})
	local code = new("TextBox", {
		Name = "Code", BackgroundTransparency = 1, Text = tostring(crew.code or ""), TextEditable = false, ClearTextOnFocus = false,
		Font = F.display, TextSize = math.floor((if P then 18 else 22) * UIKit.textK + 0.5), TextColor3 = C.cyan,
		TextXAlignment = UIKit.RIGHT, Size = UDim2.new(0.55, -16, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0),
		Selectable = false,
	}, cc)
	local _ = code
	y += codeH + 3 + (if P then 8 else 12)
	-- the members, best Best Chase first
	local rowH = if P then 42 else 50
	local d = if P then 28 else 34
	local you = tostring(player.UserId)
	for i, m in crew.members or {} do
		local isYou = tostring(m.id) == you
		local r = card(body, "Member_" .. tostring(m.id), 4, y, W, rowH, isYou)
		label(r, tostring(i), if P then 11 else 13, F.display, C.muted, {
			Size = UDim2.fromOffset(if P then 22 else 26, rowH), Position = UDim2.fromOffset(14, 0), TextXAlignment = UIKit.CENTER,
		})
		local hx = 14 + (if P then 24 else 30)
		headshot(r, m.id, d, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, hx, 0.5, 0) })
		local nx = hx + d + 10
		local moneyW = if P then 110 else 140
		local namesW = W - (nx + moneyW + 14)
		local starD = if P then 14 else 16
		local names = frame(r, { Name = "Names", Size = UDim2.new(1, -(nx + moneyW + 14), 1, 0), Position = UDim2.fromOffset(nx, 0) })
		list(names, "x", 6, nil, Enum.VerticalAlignment.Center)
		local disp = label(names, tostring(m.display or m.name or ""), if P then 12 else 14, F.label, C.silver, {
			Name = "Display", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		-- (a long name stops short of the star and the money: cut with "...")
		new("UISizeConstraint", { MaxSize = Vector2.new(math.max(40, namesW - (if m.owner then starD + 6 else 0)), math.huge) }, disp)
		if m.owner then
			UIKit.starIcon(names, starD, GOLD).LayoutOrder = 2
		end
		ShopIcons.money(r, tonumber(m.best) or 0, if P then 12 else 14, C.silver, nil, nil, {
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0),
		})
		y += rowH + 3 + (if P then 5 else 7)
	end
	-- LEAVE (twice)
	local bh = ui:_t(if P then 38 else 44)
	local bw = math.min(W, if P then 170 else 200)
	y += 4
	local leaveBtn: any = nil
	leaveBtn = self.shell.button(body, {
		name = "Leave", text = "LEAVE", style = "danger", font = F.display, textSize = if P then 12 else 14,
		size = UDim2.fromOffset(bw, bh), anchor = Vector2.new(0.5, 0), pos = UDim2.fromOffset(4 + W / 2, y), radius = 8,
		onActivate = function()
			self:leave(leaveBtn)
		end,
	})
	table.insert(rows, { leaveBtn })
	y += bh + 8
	return self:answerLine(y)
end

function CrewPanel:renderTop(y: number, rows: { { any } }): number
	local P = self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local list_ = self.topRows
	if not list_ then
		label(body, "LOADING", if P then 12 else 14, F.display, C.muted, { Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER })
		return y + 60
	end
	if #list_ == 0 then
		label(body, if self.topFailed then WHY.try else "NO CREWS YET", if P then 12 else 14, F.display, C.muted, {
			Size = UDim2.fromOffset(W, 60), Position = UDim2.fromOffset(4, y), TextXAlignment = UIKit.CENTER,
		})
		return y + 60
	end
	local mine = self.crew and self.crew.id
	local rowH = if P then 44 else 52
	local ts = if P then 12 else 14
	for _, r in list_ do
		local f = card(body, "Gang_" .. tostring(r.rank), 4, y, W, rowH, r.id == mine)
		local pd = if P then 26 else 30
		place(f, r.rank, pd, if P then 11 else 13, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0) })
		local tx = 16 + pd + 10
		local rightW = if P then 150 else 190
		local midW = W - (tx + rightW + 12)
		local mid = frame(f, { Name = "Crew", Size = UDim2.new(1, -(tx + rightW + 12), 1, 0), Position = UDim2.fromOffset(tx, 0) })
		list(mid, "x", 8, nil, Enum.VerticalAlignment.Center)
		local chipSize = if P then 11 else 13
		tagChip(mid, tostring(r.tag or ""), chipSize, { LayoutOrder = 1 })
		local nm = label(mid, tostring(r.name or ""), ts, F.label, C.silver, {
			Name = "Name", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, TextTruncate = Enum.TextTruncate.AtEnd,
		})
		-- (a long name stops short of the members and the total: cut with "..."; the badge is at most 3 wide letters)
		local chipMax = math.floor(chipSize * 1.1) * CrewConfig.Tag.Max + math.floor(chipSize * 0.55) * 2
		new("UISizeConstraint", { MaxSize = Vector2.new(math.max(40, midW - chipMax - 8), math.huge) }, nm)
		local right = frame(f, {
			Name = "Right", AutomaticSize = X, Size = UDim2.fromOffset(0, rowH), AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
		})
		list(right, "x", if P then 10 else 14, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
		local n = frame(right, { Name = "Members", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		list(n, "x", 3, nil, Enum.VerticalAlignment.Center)
		ShopIcons.draw("crew", n, ts + 4, C.muted).LayoutOrder = 1
		label(n, tostring(r.n or 0), ts, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		ShopIcons.money(right, tonumber(r.total) or 0, ts, C.silver, nil, nil, { LayoutOrder = 2 })
		y += rowH + 3 + (if P then 5 else 7)
	end
	local _ = rows
	return y
end

return CrewPanel
