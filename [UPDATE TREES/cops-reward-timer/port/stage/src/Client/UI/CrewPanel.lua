--!strict
-- CrewPanel: crews (2026-11-06, the "cops reward timer + community + crew" local copy; user: "add a secition where
-- palyers can Join Crew, Create Crew , and Leaderboard for Top Gangs which takes a collection of players Best Chase,
-- There should be crew names, crew tag (max 3 letters), and a invite code people type to join"). The HUD's CREW button
-- opens it (PanelHost "Crew"). The rules are Shared/CrewConfig's: the server (CrewService) checks the same ones.
-- Laid out after another game's Clubs page (the user, with a picture of it: "instead of top Gangs make it say
-- Leaderboard. Join Crew and Create Crew should be same option at least initially break upcreate Crew better too.
-- Reference how its done in image but obviously adjust to our criteria and ui style"): wider than the other panels, so
-- two cards fit side by side.
-- Tabs (L1 / R1 on a pad): not in a crew JOIN / CREATE and LEADERBOARD; in one MY CREW and LEADERBOARD.
--   JOIN / CREATE: the create card on the left (the crew emblem in a framed well, CREATE YOUR OWN CREW, CREATE) and the
--   join card on the right (JOIN A CREW: the invite code box and JOIN, lit once the code is whole).
--   CREATE (after pressing it) is two steps. The left card becomes the crew as you make it: the emblem, [TAG], the name,
--   and the tag before your name as it shows over your car and character. The right card holds the step: 1/2 the name
--   (NEXT), 2/2 the tag (CREATE), each box with its rule under it (ticked once the box passes). BACK, or B on a pad,
--   goes a step back and keeps what was typed; a name the server refuses (taken, against the rules) sends you back to 1.
--   MY CREW: the crew's tag and name, members (n / max), its total Best Chase and its LEADERBOARD place; the invite
--   code (select it to copy); the members by Best Chase (the owner starred, you striped); LEAVE (press twice).
--   LEADERBOARD (named TOP GANGS until 11-06; the old name stays in some server comments): place, the crew's name (no
--   tag: user, 11-06, "make leaderboard dont have the blue next to name"), members, total Best Chase in $ (the sum of
--   its members'; the order); your crew striped.
-- A refusal shows one short red line (WHY); typing again clears it.
-- Round 3 (11-06, user: "tag make it centered, not sure what this icon is delete it. make leaderboard dont have the blue
-- next to name. Yes make leaderboard by $. the backdrop for 1 doesnt look good make it look mroe futuristic. or car
-- like. I dont like the nametag either should be [] brackets in blue. mkae top bar crew smaller on mobile"): the tag is
-- "[TAG]" with the brackets blue everywhere it shows (CrewConfig.tagRich; the names over characters and cars too:
-- CrewNametagController, CarVisualController), the preview's name line has no car icon and is centred, the tag box
-- and the rules are centred, the place is a racing "P1" plate (place), and on phones the tabs sit in the title row.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")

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

local TAB_WORD = { join = "JOIN / CREATE", mine = "MY CREW", top = "LEADERBOARD" }
local WHY = {
	name = "NAME: " .. CrewConfig.Name.Min .. "-" .. CrewConfig.Name.Max .. " LETTERS / NUMBERS",
	tag = "TAG: " .. CrewConfig.Tag.Min .. "-" .. CrewConfig.Tag.Max .. " LETTERS",
	filtered = "NAME OR TAG NOT ALLOWED", -- (the server's filter check doesn't say which one)
	taken = "NAME TAKEN",
	code = "CODE NOT FOUND",
	full = "CREW FULL",
	increw = "LEAVE YOUR CREW FIRST",
	nocrew = "NOT IN A CREW",
	cash = "NOT ENOUGH CASH",
	try = "TRY AGAIN",
	busy = "TRY AGAIN",
}
-- making a crew: each step's title, and the rule under its box
local STEP_WORD = { "NAME YOUR CREW", "PICK A TAG" }
local RULE = {
	name = CrewConfig.Name.Min .. "-" .. CrewConfig.Name.Max .. " letters or numbers",
	tag = CrewConfig.Tag.Min .. "-" .. CrewConfig.Tag.Max .. " letters, shown before your name",
}
-- the panel (wider than the other panels: the two cards of JOIN / CREATE side by side)
local PANEL = { phoneW = 620, phoneH = 372, pcW = 700, pcH = 580 }
local TOP_FRESH = 20 -- s before LEADERBOARD asks the server again (the server reads the board once a minute)
local LEAVE_ARM = 3 -- s the second LEAVE press has

-- colours: the owner's star; the empty tag's letters ("[---]" while none is typed, C.dim)
local GOLD = Color3.fromRGB(255, 205, 80)
local DIM_HEX = "#545A63"
-- the place plates (place): 1-3 metal, light upper half and darker lower half (light, dark); the rest smoked
local PLATE_METAL = {
	{ Color3.fromRGB(255, 232, 140), Color3.fromRGB(222, 166, 44) }, -- gold
	{ Color3.fromRGB(244, 247, 251), Color3.fromRGB(160, 168, 180) }, -- silver
	{ Color3.fromRGB(248, 192, 142), Color3.fromRGB(176, 100, 52) }, -- bronze
}
local PLATE_SLANT = 16 -- degrees the plate's ends lean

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

-- A card's title strip (JOIN A CREW): a darker band across its top, a hairline under it, the title on its left.
local function header(parent: Instance, text: string, w: number, h: number, P: boolean)
	local strip = frame(parent, {
		Name = "Strip", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.fromOffset(w - 2, h - 1),
		Position = UDim2.fromOffset(1, 1),
	})
	corner(strip, 9)
	-- (its lower corners square: a plain band over them)
	frame(strip, {
		Name = "Square", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.new(1, 0, 0, math.ceil(h / 2)),
		Position = UDim2.new(0, 0, 1, -math.ceil(h / 2)),
	})
	frame(strip, { Name = "Hairline", BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1) })
	label(strip, text, if P then 11 else 12, F.label, C.muted, { Name = "Title", Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(14, 0) })
end

-- The crew emblem (the CREW icon) in a dark well with a thin mark at each corner: the left card's picture.
local function emblemWell(parent: Instance, x: number, y: number, w: number, h: number, P: boolean): any
	local well = frame(parent, {
		Name = "Emblem", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(w, h),
		Position = UDim2.fromOffset(x, y),
	})
	corner(well, 8)
	local inset, arm = if P then 8 else 12, if P then 10 else 14
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local ax, ay = c[1], c[2]
		local pos = UDim2.new(ax, if ax == 0 then inset else -inset, ay, if ay == 0 then inset else -inset)
		for _, size in { UDim2.fromOffset(arm, 2), UDim2.fromOffset(2, arm) } do
			frame(well, { Name = "Mark", BackgroundTransparency = 0, BackgroundColor3 = C.dim, Size = size, AnchorPoint = Vector2.new(ax, ay), Position = pos })
		end
	end
	ShopIcons.draw("crew", well, math.floor(math.min(w * 0.62, h * 0.7)), C.silver)
	return well
end

-- A button's word with a chevron before it (BACK) or after it (NEXT); the button's style recolours both.
local function chevronWord(btn: any, word: string, dir: string, ts: number)
	local content = frame(btn, { Name = "Content", Size = UDim2.fromScale(1, 1) })
	list(content, "x", math.floor(ts * 0.45), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	UIKit.chevron(content, dir, math.floor(ts * 1.1), 2, C.silver).LayoutOrder = if dir == "left" then 1 else 3
	label(content, word, ts, F.display, C.silver, { Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	UIKit.style(btn)
end

-- CREATE on a button: the word, and the cost when crews cost cash (CrewConfig.Create.Cost; 0 = free).
local function createWord(btn: any, ts: number)
	local cost = CrewConfig.Create.Cost or 0
	local content = frame(btn, { Name = "Content", Size = UDim2.fromScale(1, 1) })
	list(content, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	label(content, "CREATE", ts, F.display, C.silver, { Name = "Word", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	if cost > 0 then
		ShopIcons.money(content, cost, ts, C.silver, nil, nil, { LayoutOrder = 2 })
	end
	UIKit.style(btn)
end

-- [TAG] as words: the brackets blue, the letters in the label's colour (CrewConfig.tagRich; was a filled badge until
-- 11-06: "I dont like the nametag either should be [] brackets in blue")
local function tagLabel(parent: Instance, tag: string, size: number, props: any?): any
	local l = label(parent, CrewConfig.tagRich(tag), size, F.display, C.silver, {
		Name = "Tag", RichText = true, AutomaticSize = X, Size = UDim2.fromScale(0, 1),
	})
	if props then
		for k, v in props do
			l[k] = v
		end
	end
	return l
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

-- The place on the LEADERBOARD as a racing position plate (user, 11-06: "the backdrop for 1 doesnt look good make it
-- look mroe futuristic. or car like"): "P1" on a plate whose ends lean like a timing tower's; 1-3 in gold / silver /
-- bronze metal (a light upper half over a darker lower half with a bright line between, like polished chrome), the
-- rest smoked dark. The leaning ends: a tilted bar cut by the holder's top and bottom (the holder clips it).
local function place(parent: Instance, rank: number, w: number, h: number, size: number, props: any?): any
	local holder = frame(parent, { Name = "Place", Size = UDim2.fromOffset(w, h), ClipsDescendants = true })
	local metal = PLATE_METAL[rank]
	local a = math.rad(PLATE_SLANT)
	local bar = frame(holder, {
		Name = "Plate", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(math.floor((w - h * math.tan(a)) * math.cos(a)), h * 3),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = PLATE_SLANT,
	})
	local top = if metal then metal[1] else C.raised
	local low = if metal then metal[2] else C.charcoal
	local shine = if metal then 0.35 else 0.06 -- (the smoked plates only a faint line)
	-- (the bar is three times the holder's height: the middle third shows; the gradient runs straight down the screen)
	new("UIGradient", {
		Rotation = 90 - PLATE_SLANT,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, top),
			ColorSequenceKeypoint.new(0.47, top:Lerp(Color3.new(1, 1, 1), shine)),
			ColorSequenceKeypoint.new(0.5, top:Lerp(Color3.new(1, 1, 1), shine * 1.6)),
			ColorSequenceKeypoint.new(0.505, low),
			ColorSequenceKeypoint.new(1, shade(low, 0.8)),
		}),
	}, bar)
	label(holder, "P" .. tostring(rank), size, F.display, if metal then C.charcoal else C.silver, {
		Name = "Rank", Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER, ZIndex = 2,
	})
	if props then
		for k, v in props do
			holder[k] = v
		end
	end
	return holder
end

function CrewPanel.new(ui: any): any
	local self = setmetatable({}, CrewPanel) :: any
	self.ui = ui
	local P = ui.phone
	local PW = if P then PANEL.phoneW else PANEL.pcW
	self.shell = PanelHost.shell(ui, { name = "Crew", icon = "crew", title = "CREW", w = PW, h = if P then PANEL.phoneH else PANEL.pcH })
	local shell = self.shell
	shell.panel.Active = true -- taps on the panel stay on it (only a tap outside closes it)
	local pd = shell.pd
	local body = shell.body
	local bodyY = body.Position.Y.Offset
	self:clearList(PW)
	local top
	if P then
		-- phones: the tabs sit in the title row, right of CREW and left of the X: one row instead of two (user, 11-06:
		-- "mkae top bar crew smaller on mobile")
		local hh = shell.close.Size.Y.Offset
		local ok, tb = pcall(function()
			return TextService:GetTextSize("CREW", math.floor(15 * UIKit.textK + 0.5), F.display, Vector2.new(400, 100))
		end)
		local x0 = pd + hh + 4 + math.ceil(if ok then tb.X else 60) + 14
		local x1 = PW + shell.close.Position.X.Offset - hh - 8 -- (the X's left edge)
		self.tabH, self.tabW = hh, x1 - x0
		self.tabBar = frame(shell.panel, { Name = "Tabs", Size = UDim2.fromOffset(self.tabW, hh), Position = UDim2.fromOffset(x0, pd) })
		top = bodyY
	else
		-- PC / tablets: the tab row above the scrolling body
		local tabH = ui:_t(38)
		self.tabH, self.tabW = tabH, shell.W + 8
		self.tabBar = frame(shell.panel, { Name = "Tabs", Size = UDim2.new(1, -pd * 2, 0, tabH), Position = UDim2.fromOffset(pd, bodyY) })
		top = bodyY + tabH + 12
	end
	body.Position = UDim2.fromOffset(pd, top)
	body.Size = UDim2.new(1, -pd * 2, 1, -(top + pd))
	self.bodyH = shell.panel.Size.Y.Offset - top - pd -- the body's height on screen (JOIN / CREATE's cards fill it)
	self.crew = nil
	self.loading = true
	self.tab = if player:GetAttribute("CrewId") then "mine" else "join"
	self.step = nil -- making a crew: 1 the name, 2 the tag (nil: the JOIN / CREATE page)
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

-- Tablets with Roblox's leaderboard on (UI:listCovers): the panel moves left until its right edge clears the list (the
-- shell only moves the X; this panel is wide enough for the list to cover JOIN). Where the left side has no room for
-- all of it, the X still keeps left of the list, as the shell does it.
function CrewPanel:clearList(PW: number)
	local ui, shell = self.ui, self.shell
	local rootW = ui.root.Size.X.Offset
	if rootW <= 100 or not (ui.listCovers and ui:listCovers()) then
		return
	end
	local cut = ui:listCut()
	local free = rootW / 2 - cut - 10 -- room right of the screen's middle before the list
	local shift = math.ceil(math.clamp(PW / 2 - free, 0, math.max(0, rootW / 2 - PW / 2 - 10)))
	if shift <= 0 then
		return
	end
	shell.panel.Position = UDim2.new(0.5, -shift, 0.5, 0)
	local closeRight = math.max(shell.pd, math.ceil(cut - ((rootW - PW) / 2 + shift)))
	shell.close.Position = UDim2.new(1, -closeRight, 0, shell.pd)
end

function CrewPanel:destroy()
	self.dead = true
	for _, c in self.conns or {} do
		c:Disconnect()
	end
	self.shell.panel:Destroy()
end

-- Gamepad (PanelHost hands the panel's keys here): B goes a step back while making a crew, else closes; L1 / R1 change
-- the tab.
function CrewPanel:onKey(kc: Enum.KeyCode)
	if kc == Enum.KeyCode.ButtonB then
		if self.step then
			self:back()
		else
			PanelHost.close()
		end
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
	return { "join", "top" }
end

-- A tab press (JOIN / CREATE again from inside the steps = back to its first page; what was typed is kept).
function CrewPanel:select(tab: string)
	if self.dead then
		return
	end
	self.tab = tab
	self.step = nil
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
		if self.crew and self.tab == "join" then
			self.tab = "mine"
			self.step = nil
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

-- The red line on the page (no redraw: a box keeps its focus).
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
		self.step = nil
		self.tab = if self.crew then "mine" else "join"
		self.topAt = nil -- the board changed
		UIKit.sound("confirm")
		self:fetchTop(true)
		self:render()
		return true
	end
	UIKit.sound("error")
	local why = type(res) == "table" and res.why or "try"
	local text = WHY[why] or WHY.try
	if self.step == 2 and (why == "name" or why == "taken") then
		-- the name was refused: back to its step, the reason on it
		self.step = 1
		self.answerText = text
		self:render()
		self:focusBox()
	else
		self:showAnswer(text)
	end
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

-- Making a crew: to a step (1 the name, 2 the tag; nil = back to the JOIN / CREATE page).
function CrewPanel:toStep(n: number?)
	if self.dead then
		return
	end
	self.step = n
	self.answerText = nil
	self:render()
	self:focusBox()
end

function CrewPanel:back()
	if self.step == 2 then
		self:toStep(1)
	elseif self.step == 1 then
		self:toStep(nil)
	end
end

function CrewPanel:nextStep()
	if not CrewConfig.cleanName(self.newName) then
		UIKit.sound("error")
		self:showAnswer(WHY.name)
		return
	end
	self:toStep(2)
end

-- On a keyboard the step's box takes the typing at once (not on a pad or a touch screen: no keyboard pops up unasked).
function CrewPanel:focusBox()
	if self.ui.input ~= "Keyboard" or not self.step then
		return
	end
	local f = self.shell.panel:FindFirstChild(if self.step == 1 then "Create_Name" else "Create_Tag", true)
	local box = f and f:FindFirstChild("Box")
	if box and box:FindFirstAncestorOfClass("PlayerGui") then
		task.defer(function()
			if box.Parent then
				pcall(function()
					(box :: any):CaptureFocus()
				end)
			end
		end)
	end
end

function CrewPanel:create()
	local name = CrewConfig.cleanName(self.newName)
	local tag = CrewConfig.cleanTag(self.newTag)
	if not name then
		UIKit.sound("error")
		self.step = 1
		self.answerText = WHY.name
		self:render()
		return
	end
	if not tag then
		UIKit.sound("error")
		self:showAnswer(WHY.tag)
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
			self.step = nil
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
		self.step = nil
	end
	-- the tab row
	local rows: { { any } } = {}
	local tabRow = {}
	local gap = 6
	local tw = (self.tabW - gap * (#tabs - 1)) / #tabs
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
		y = if self.step then self:renderCreate(y, rows) else self:renderStart(y, rows)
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

-- JOIN / CREATE's two cards: the left card's width, the gap, the right card's x and width, their padding and gaps
function CrewPanel:columns(): any
	local P, W = self.ui.phone, self.shell.W
	local leftW = if P then 190 else 220
	local gap = if P then 10 else 14
	return { leftW = leftW, gap = gap, rightX = 4 + leftW + gap, rightW = W - leftW - gap, pad = if P then 10 else 14, g = if P then 8 else 10 }
end

-- the cards fill the body's height on screen (nothing to scroll), and are at least `need` tall
function CrewPanel:cardH(y: number, need: number): number
	return math.max(need, self.bodyH - y - 3 - 4) -- (3: a card's lip under it; 4: room under that)
end

-- JOIN / CREATE: the create card (left) and the join card (right), side by side
function CrewPanel:renderStart(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	local L = self:columns()
	local pad, g = L.pad, L.g
	local bh = ui:_t(if P then 40 else 46)
	local lineH = if P then 32 else 38
	local stripH = if P then 30 else 36
	local rowH = ui:_t(if P then 40 else 48)
	local headH, subH, ansH = if P then 22 else 26, if P then 18 else 20, if P then 22 else 26
	local gapRow = if P then 10 else 16
	local block = headH + 2 + subH + gapRow + rowH + 6 + ansH -- the join card's middle
	local cardH = self:cardH(y, math.max(pad * 2 + (if P then 84 else 120) + g * 2 + lineH + bh, stripH + block + pad * 2))
	-- the create card: the emblem, CREATE YOUR OWN CREW, CREATE
	local left = card(body, "CreateCard", 4, y, L.leftW, cardH)
	local innerL = L.leftW - pad * 2
	local wellH = cardH - pad * 2 - g * 2 - lineH - bh
	emblemWell(left, pad, pad, innerL, wellH, P)
	label(left, "CREATE YOUR OWN CREW", if P then 11 else 13, F.display, C.silver, {
		Name = "CreateLine", TextWrapped = true, Size = UDim2.fromOffset(innerL, lineH), Position = UDim2.fromOffset(pad, pad + wellH + g),
	})
	local start = self.shell.button(left, {
		name = "Create_Start", style = "primary", size = UDim2.fromOffset(innerL, bh), pos = UDim2.fromOffset(pad, cardH - pad - bh), radius = 8,
		onActivate = function()
			self:toStep(1)
		end,
	})
	createWord(start, if P then 12 else 14)
	-- the join card: JOIN A CREW; in its middle the invite code box and JOIN
	local right = card(body, "JoinCard", L.rightX, y, L.rightW, cardH)
	header(right, "JOIN A CREW", L.rightW, stripH, P)
	local innerR = L.rightW - pad * 2
	local by = stripH + math.max(pad, math.floor((cardH - stripH - block) / 2))
	label(right, "GOT AN INVITE CODE?", if P then 13 else 16, F.display, C.silver, {
		Name = "JoinLine", Size = UDim2.fromOffset(innerR, headH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	by += headH + 2
	label(right, "Ask a crew member for their code", if P then 11 else 13, F.body, C.muted, {
		Name = "JoinSub", Size = UDim2.fromOffset(innerR, subH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	by += subH + gapRow
	local fw = math.min(innerR, if P then 340 else 380)
	local bw = if P then 96 else 124
	local row = frame(right, { Name = "JoinRow", Size = UDim2.fromOffset(fw, rowH), Position = UDim2.fromOffset(pad + math.floor((innerR - fw) / 2), by) })
	local go: any = nil
	local field = TextField.new(self.shell.button, row, {
		name = "Join_Code", size = UDim2.fromOffset(fw - bw - 8, rowH), placeholder = "INVITE CODE", text = self.joinCode,
		textSize = if P then 15 else 18,
		filter = function(t: string): string
			return CrewConfig.typing("code", t)
		end,
		onChange = function(t: string)
			self.joinCode = t
			self:showAnswer(nil)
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
	UIKit.linkH({ start, field.root, go })
	table.insert(rows, { start, field.root, go })
	by += rowH + 6
	self.answerLabel = label(right, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(innerR, ansH), Position = UDim2.fromOffset(pad, by), TextXAlignment = UIKit.CENTER,
	})
	return y + cardH + 3 + 4
end

-- Making a crew, step 1 (the name) or 2 (the tag): the preview card (left) and the step card (right)
function CrewPanel:renderCreate(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body = self.shell.body
	local L = self:columns()
	local pad, g = L.pad, L.g
	local step = self.step
	local isName = step == 1
	local titleH = if P then 24 else 30
	local boxH = ui:_t(if P then 40 else 48)
	local ruleH = if P then 18 else 22
	local ansH = if P then 22 else 26
	local bh = ui:_t(if P then 38 else 44)
	local tagSize = if P then 15 else 19
	local chipH = if P then 24 else 30 -- (the tag line's height)
	local nameH = if P then 22 else 28
	local overH = if P then 22 else 26
	local cardH = self:cardH(y, math.max(
		pad * 2 + (if P then 70 else 100) + g * 3 + chipH + nameH + overH, -- the preview
		pad * 2 + titleH + g + boxH + 6 + ruleH + g + ansH + 4 + bh -- the step
	))
	-- the preview: the emblem, [TAG], the crew's name; at the bottom your name as it shows over you and your car
	local left = card(body, "Preview", 4, y, L.leftW, cardH)
	local innerL = L.leftW - pad * 2
	local wellH = cardH - pad * 2 - g * 3 - chipH - nameH - overH
	emblemWell(left, pad, pad, innerL, wellH, P)
	local ly = pad + wellH + g
	-- (the tag: "[TAG]" with the brackets blue, "[---]" until one is typed)
	local tagLine = label(left, "", tagSize, F.display, C.silver, {
		Name = "TagLine", RichText = true, Size = UDim2.fromOffset(innerL, chipH), Position = UDim2.fromOffset(pad, ly),
		TextXAlignment = UIKit.CENTER,
	})
	ly += chipH + g
	local nameSize = if P then 15 else 19
	local crewName = label(left, "", nameSize, F.display, C.silver, {
		Name = "CrewName", TextScaled = true, Size = UDim2.fromOffset(innerL, nameH), Position = UDim2.fromOffset(pad, ly),
		TextXAlignment = UIKit.CENTER,
	})
	new("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(nameSize * UIKit.textK + 0.5)), MinTextSize = 8 }, crewName)
	-- (your name over you and your car: "[TAG] Name" in the nametag's colours, centred; a long one cut with "..."; the
	-- car icon before it went: user, 11-06, "tag make it centered, not sure what this icon is delete it")
	local overName = label(left, "", if P then 11 else 13, F.label, C.silver, {
		Name = "OverName", RichText = true, Size = UDim2.fromOffset(innerL, overH), Position = UDim2.fromOffset(pad, cardH - pad - overH),
		TextXAlignment = UIKit.CENTER, TextStrokeColor3 = Color3.fromRGB(14, 15, 18), TextStrokeTransparency = 0.35,
	})
	-- the display name cut by hand to fit after the tag (Roblox's own TextTruncate drops all of it after a coloured part)
	local function fitName(tagPlain: string): string
		local name = player.DisplayName
		local function width(s: string): number
			local ok, v = pcall(function()
				return TextService:GetTextSize(s, overName.TextSize, overName.Font, Vector2.new(4000, 100)).X
			end)
			return if ok then v else 0
		end
		local room = innerL - 4
		if width(tagPlain .. name) <= room then
			return name
		end
		local starts = {}
		local okU = pcall(function()
			for p in utf8.codes(name) do
				table.insert(starts, p)
			end
		end)
		if not okU then
			starts = {}
			for i = 1, #name do
				starts[i] = i
			end
		end
		for k = #starts - 1, 1, -1 do
			local cut = string.sub(name, 1, starts[k + 1] - 1) .. "..."
			if width(tagPlain .. cut) <= room then
				return cut
			end
		end
		return "..."
	end
	local function preview()
		local tag = CrewConfig.cleanTag(self.newTag)
		local name = CrewConfig.cleanName(self.newName)
		local shown = tag or string.rep("-", CrewConfig.Tag.Max)
		local letters = if tag then nil else DIM_HEX
		tagLine.Text = CrewConfig.tagRich(shown, letters)
		crewName.Text = name or "CREW NAME"
		crewName.TextColor3 = if name then C.silver else C.dim
		overName.Text = CrewConfig.tagRich(shown, letters) .. " " .. CrewConfig.richEscape(fitName("[" .. shown .. "] "))
	end
	preview()
	-- the step card: its title and the step marks (1/2), the box and its rule, the red line, BACK and NEXT / CREATE
	local right = card(body, "StepCard", L.rightX, y, L.rightW, cardH)
	local innerR = L.rightW - pad * 2
	local marksW = if P then 76 else 90
	label(right, STEP_WORD[step], if P then 13 else 16, F.display, C.silver, {
		Name = "StepTitle", Size = UDim2.fromOffset(innerR - marksW - 6, titleH), Position = UDim2.fromOffset(pad, pad),
	})
	local marks = frame(right, {
		Name = "Steps", Size = UDim2.fromOffset(marksW, titleH), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -pad, 0, pad),
	})
	list(marks, "x", 5, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	label(marks, tostring(step) .. "/" .. tostring(#STEP_WORD), if P then 10 else 12, F.display, C.muted, {
		Name = "Count", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1,
	})
	for i = 1, #STEP_WORD do
		local m = frame(marks, {
			Name = "Mark" .. i, BackgroundTransparency = 0, BackgroundColor3 = if i == step then C.cyan elseif i < step then C.silver else C.dim,
			Size = UDim2.fromOffset(if P then 14 else 18, 4), LayoutOrder = 1 + i,
		})
		corner(m, 2)
	end
	-- (the box and its rule sit in the middle of the room between the title and the red line)
	local byBottom = cardH - pad - bh
	local ansY = byBottom - 4 - ansH
	local top0 = pad + titleH + g
	local formH = boxH + 6 + ruleH
	local by = top0 + math.max(0, math.floor((ansY - g - top0 - formH) / 2))
	local go: any = nil
	local tick: any = nil
	local ruleText: any = nil
	local function refresh()
		local ok = if isName then CrewConfig.cleanName(self.newName) ~= nil else CrewConfig.cleanTag(self.newTag) ~= nil
		if go and go.Parent then
			UIKit.style(go, if ok then "primary" else "disabled")
		end
		if tick then
			tick.Visible = ok
		end
		if ruleText then
			ruleText.TextColor3 = if ok then C.cyan else C.muted
		end
	end
	-- (the tag's box narrower, centred like the rule under it)
	local boxW = if isName then innerR else math.min(innerR, if P then 150 else 180)
	local field = TextField.new(self.shell.button, right, {
		name = if isName then "Create_Name" else "Create_Tag",
		size = UDim2.fromOffset(boxW, boxH), pos = UDim2.fromOffset(pad + math.floor((innerR - boxW) / 2), by),
		placeholder = if isName then "CREW NAME" else "TAG",
		text = if isName then self.newName else self.newTag,
		textSize = if isName then (if P then 15 else 18) else (if P then 17 else 21),
		filter = function(t: string): string
			return CrewConfig.typing(if isName then "name" else "tag", t)
		end,
		onChange = function(t: string)
			if isName then
				self.newName = t
			else
				self.newTag = t
			end
			self:showAnswer(nil)
			preview()
			refresh()
		end,
		onEnter = function()
			if isName then
				self:nextStep()
			else
				self:create()
			end
		end,
	})
	by += boxH + 6
	local rule = frame(right, { Name = "Rule", Size = UDim2.fromOffset(innerR, ruleH), Position = UDim2.fromOffset(pad, by) })
	list(rule, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	tick = ShopIcons.draw("check", rule, if P then 14 else 16, C.cyan)
	tick.LayoutOrder = 1
	ruleText = label(rule, RULE[if isName then "name" else "tag"], if P then 11 else 13, F.body, C.muted, {
		Name = "RuleText", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2,
	})
	self.answerLabel = label(right, self.answerText or "", if P then 11 else 13, F.display, C.red, {
		Name = "Answer", Size = UDim2.fromOffset(innerR, ansH), Position = UDim2.fromOffset(pad, ansY), TextXAlignment = UIKit.CENTER,
	})
	local bw = if P then 112 else 136
	local ts = if P then 11 else 13
	local back = self.shell.button(right, {
		name = "Create_Back", style = "ghost", size = UDim2.fromOffset(bw, bh), pos = UDim2.fromOffset(pad, byBottom), radius = 8,
		onActivate = function()
			self:back()
		end,
	})
	back:SetAttribute("Sfx", "back")
	chevronWord(back, "BACK", "left", ts)
	go = self.shell.button(right, {
		name = if isName then "Create_Next" else "Create_Go", style = "disabled",
		size = UDim2.fromOffset(if isName then bw else bw + (if P then 24 else 34), bh),
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -pad, 0, byBottom), radius = 8,
		onActivate = function()
			if isName then
				self:nextStep()
			else
				self:create()
			end
		end,
	})
	if isName then
		chevronWord(go, "NEXT", "right", ts)
	else
		createWord(go, ts)
	end
	refresh()
	UIKit.linkH({ back, go })
	table.insert(rows, { field.root })
	table.insert(rows, { go, back }) -- (down from the box lands on NEXT / CREATE)
	return y + cardH + 3 + 4
end

function CrewPanel:renderMine(y: number, rows: { { any } }): number
	local ui, P = self.ui, self.ui.phone
	local body, W = self.shell.body, self.shell.W
	local crew = self.crew
	-- the header: [TAG] name; members, total Best Chase, LEADERBOARD place
	local cardH = if P then 78 else 96
	local head = card(body, "Header", 4, y, W, cardH)
	local line1 = frame(head, {
		Name = "Line1", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 30 else 38),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if P then 8 else 11),
	})
	list(line1, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	tagLabel(line1, tostring(crew.tag or ""), if P then 15 else 19, { LayoutOrder = 1 })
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
		place(line2, rank, if P then 36 else 42, if P then 20 else 24, if P then 10 else 12, { LayoutOrder = 3 })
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
		local pw, ph = if P then 40 else 46, if P then 22 else 26
		place(f, r.rank, pw, ph, if P then 11 else 13, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0) })
		local tx = 16 + pw + 12
		local rightW = if P then 150 else 190
		-- the crew's name, no tag here ("make leaderboard dont have the blue next to name"); a long one stops short of the
		-- members and the total, cut with "..."
		label(f, tostring(r.name or ""), ts, F.label, C.silver, {
			Name = "Name", Size = UDim2.new(1, -(tx + rightW + 12), 1, 0), Position = UDim2.fromOffset(tx, 0),
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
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
