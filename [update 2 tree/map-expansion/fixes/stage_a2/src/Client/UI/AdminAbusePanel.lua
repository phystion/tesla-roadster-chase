--!strict
-- AdminAbusePanel: the admin's panel (user: "add admin abuse panel that will apply to all servers. See +1 jump verity for
-- this"). Exactly what Config.Panel lists, drawn in the game's style: one section per row, each a raised card with its title over
-- one line of boxes and buttons, as tall as its rows need. Only built for a player the server has marked (attribute
-- AdminAbuseAdmin); every command is checked again on the server, so this file holds nothing an exploiter could use. Opens from
-- the ADMIN button standing on the left column, or P, in the world (or over the film, to STOP it). Only a tap outside closes it.
-- Drags by anything that isn't a box or a button (user: "a little smaller and i can drag it around screen"); it stays on screen and
-- where it was left.
--   Panel.toggle(), Panel.isOpen(), Panel.mount() (the button), Panel.debugSection(id) -> frame, Panel.debugDragTo(x, y)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Banner = require(script.Parent:WaitForChild("AdminBanner"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))

local C, F = UIKit.C, UIKit.F
local frame, corner, label, new = UIKit.frame, UIKit.corner, UIKit.label, UIKit.new

local Panel = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local root: any = nil
local scroll: any = nil
local rowsLayout: any = nil
local backdrop: any = nil
local buttonGui: ScreenGui? = nil
local sections: { [string]: any } = {}
local live: { [string]: any } = {} -- buttons that show the state of what they started
local dragOffset = Vector2.zero -- px from the screen's centre
local drag: any = nil

local BLUE = Color3.fromRGB(46, 112, 255)
local RED = Color3.fromRGB(214, 34, 46)
local PANEL_W = 440
local HEADER_H = 46
local LINE_H = 30 -- a line of boxes and buttons

-- a stroke is a darker shade of what it goes round (the UI rule)
local function shade(c: Color3, k: number?): Color3
	local v = k or 0.55
	return Color3.new(c.R * v, c.G * v, c.B * v)
end

local function strokeOf(o: Instance, color: Color3, t: number?): any
	local s = UIKit.stroke(o, color, t or 1.5)
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return s
end

local function action(parent: Instance, spec: any, onClick: () -> ()): (any, any)
	local color = if spec.style == "danger" then RED else BLUE
	local b = new("TextButton", {
		Name = spec.label, Text = "", AutoButtonColor = false, BackgroundColor3 = color, BorderSizePixel = 0,
		Size = UDim2.fromOffset(spec.width or 0, LINE_H), AutomaticSize = if spec.width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
	}, parent)
	corner(b, 8)
	strokeOf(b, shade(color))
	if not spec.width then
		UIKit.pad(b, 12, 12, 0, 0)
	end
	local l = label(b, spec.label, 11, F.display, C.white, {
		AutomaticSize = if spec.width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		Size = if spec.width then UDim2.fromScale(1, 1) else UDim2.fromScale(0, 1),
		TextXAlignment = if spec.width then UIKit.CENTER else Enum.TextXAlignment.Left,
		TextStrokeColor3 = shade(color, 0.4), TextStrokeTransparency = 0.3,
	})
	l.TextSize = 11
	local scale = new("UIScale", nil, b)
	b.MouseButton1Down:Connect(function()
		UIKit.tween(scale, 0.07, { Scale = 0.95 })
	end)
	b.MouseButton1Up:Connect(function()
		UIKit.tween(scale, 0.1, { Scale = 1 })
	end)
	b.MouseLeave:Connect(function()
		UIKit.tween(scale, 0.1, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		UIKit.sound("click", b)
		onClick()
	end)
	return b, l
end

local function flash(box: any)
	local s = box:FindFirstChildOfClass("UIStroke")
	if s then
		local was = s.Color
		s.Color = RED
		task.delay(0.8, function()
			if s.Parent then
				s.Color = was
			end
		end)
	end
end

local function field(parent: Instance, spec: any, share: number): any
	local gap = 6
	local box = new("TextBox", {
		Name = spec.id, BackgroundColor3 = Color3.fromRGB(14, 16, 20), BorderSizePixel = 0,
		Size = UDim2.new(1 / share, -gap * (share - 1) / share, 1, 0), Text = "", PlaceholderText = spec.hint or "",
		PlaceholderColor3 = C.muted, TextColor3 = C.silver, ClearTextOnFocus = false, Font = F.body, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true,
	}, parent)
	corner(box, 7)
	strokeOf(box, Color3.fromRGB(46, 50, 58))
	UIKit.pad(box, 8, 6, 0, 0)
	return box
end

local function value(spec: any, box: any): any
	if spec.kind == "number" then
		return tonumber((box.Text :: string):match("[%d%.]+") or "")
	end
	return box.Text
end

---------------------------------------------------------------------------------------------
-- Dragging. The panel moves in screen px; its UIScale is on itself, so what the finger moves is what its Position moves.
---------------------------------------------------------------------------------------------
local function keepOnScreen()
	if not root or not gui then
		return
	end
	local size, box = gui.AbsoluteSize, root.AbsoluteSize
	local mx, my = math.max(0, (size.X - box.X) / 2), math.max(0, (size.Y - box.Y) / 2)
	dragOffset = Vector2.new(math.clamp(dragOffset.X, -mx, mx), math.clamp(dragOffset.Y, -my, my))
	root.Position = UDim2.new(0.5, math.floor(dragOffset.X + 0.5), 0.5, math.floor(dragOffset.Y + 0.5))
end

-- Any part of the panel that isn't a control takes a drag. A control under the finger keeps its press.
local function dragZone(o: GuiObject)
	o.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if drag or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch) then
			return
		end
		local pg = player:FindFirstChildOfClass("PlayerGui")
		if pg then
			for _, hit in pg:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
				if hit == root then
					break
				end
				if hit:IsA("GuiButton") or hit:IsA("TextBox") then
					return
				end
			end
		end
		drag = {
			input = input, mouse = kind == Enum.UserInputType.MouseButton1,
			from = Vector2.new(input.Position.X, input.Position.Y), at = dragOffset,
		}
	end)
end

local function watchDrag()
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not drag then
			return
		end
		if input == drag.input or (drag.mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
			dragOffset = drag.at + (Vector2.new(input.Position.X, input.Position.Y) - drag.from)
			keepOnScreen()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if drag and (input == drag.input or (drag.mouse and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			drag = nil
		end
	end)
end

---------------------------------------------------------------------------------------------

-- One section card: depth (a darker lip under the face), its title, then the boxes and, at the line's end, its buttons.
local function section(parent: Instance, row: any, order: number)
	local holder = frame(parent, { Name = "Section_" .. row.id, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
	local lip = frame(holder, { Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(10, 12, 15), Size = UDim2.new(1, 0, 1, 2), Position = UDim2.fromOffset(0, 2) })
	corner(lip, 9)
	local card = frame(holder, { Name = "Card", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	corner(card, 9)
	strokeOf(card, shade(C.panel, 0.62))
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 208, 214)) }, card)
	UIKit.pad(card, 10, 10, 6, 8)
	UIKit.list(card, "y", 3, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	dragZone(card)
	local title = label(card, row.title, 10, F.display, C.cyan, { Name = "Title", Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 1 })
	title.TextSize = 10
	local line = frame(card, { Name = "Line", Size = UDim2.new(1, 0, 0, LINE_H), LayoutOrder = 2 })
	UIKit.list(line, "x", 6)
	local boxes: { [string]: any } = {}
	local specs: { [string]: any } = {}
	if row.fields then
		-- the boxes take what the buttons leave
		local fields = frame(line, { Name = "Fields", Size = UDim2.new(0, 0, 1, 0), LayoutOrder = 1 })
		new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }, fields)
		UIKit.list(fields, "x", 6)
		for _, spec in row.fields do
			boxes[spec.id] = field(fields, spec, #row.fields)
			specs[spec.id] = spec
		end
	end
	if row.actions then
		local bar = frame(line, { Name = "Actions", Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 })
		UIKit.list(bar, "x", 6)
		for i, a in row.actions do
			local b, l = action(bar, a, function()
				for _, need in a.needs or {} do
					local box = boxes[need]
					if box and (value(specs[need], box) == nil or box.Text:match("^%s*$")) then
						flash(box)
						return
					end
				end
				local args = {}
				local n = 0
				for j, arg in a.args or {} do
					n = j
					if type(arg) == "string" and string.sub(arg, 1, 1) == "$" then
						local key = string.sub(arg, 2)
						if boxes[key] then
							args[j] = value(specs[key], boxes[key])
						end
					else
						args[j] = arg
					end
				end
				Net.send("AdminAbuse", a.cmd, table.unpack(args, 1, n))
				for _, key in a.clear or {} do
					if boxes[key] then
						boxes[key].Text = ""
					end
				end
			end)
			b.LayoutOrder = i
			if a.live then
				live[a.live] = { button = b, label = l, word = a.label, color = b.BackgroundColor3 }
			end
		end
	end
	sections[row.id] = { holder = holder, boxes = boxes }
end

-- PLAY says when a film's on. A press always shows on the button.
-- 2026-11-13: two films, a PLAY each: the CINEMATIC row's (live = "cine") lights for the chase only, the MONEY RUN row's (live = "dropFilm";
-- the MONEY DROP row's for a few hours that day) for the drop film. Which one is up: the state's CineFilm ("" on a film with no name = the
-- chase), for that film's own real length.
local LIVE_FILM: { [string]: string } = { cine = "chase", dropFilm = "drop" }
local function filmUp(): string?
	local id, start = State.get("CineId"), State.get("CineStart")
	if type(id) ~= "string" or id == "" or type(start) ~= "number" then
		return nil
	end
	local name = State.get("CineFilm")
	if type(name) ~= "string" or name == "" then
		name = "chase"
	end
	local film: any = nil -- (none = the chase's clock, Config.Cine)
	if name ~= "chase" then
		-- (the film's table, only when one that isn't the chase is up: it loads that film's data)
		local ok, Films = pcall(function()
			return require(AA:WaitForChild("CineFilms")) :: any
		end)
		film = if ok then Films.get(name) else nil
		if not film then
			return nil
		end
	end
	return if workspace:GetServerTimeNow() - start < Config.cineSeconds(film) then name else nil
end

-- RING RUN 2026-11-27: the RING RUN row's PLAY (live = "skyFilm") says PLAYING while its film is up on the servers: from the press
-- (state SkyPress) for the film's cut (SkyCut: SkyConfig.cutSeconds) + the black before it (SkyConfig.After)
local skyConfig: any = nil
local function skyFilmUp(): boolean
	local press, id = State.get("SkyPress"), State.get("SkyId")
	if type(id) ~= "string" or id == "" or type(press) ~= "number" or press <= 0 then
		return false
	end
	if skyConfig == nil then
		local ok, mod = pcall(function(): any
			return require(AA:WaitForChild("SkyConfig", 2) :: any)
		end)
		skyConfig = if ok and type(mod) == "table" then mod else false
	end
	local cut = State.get("SkyCut")
	local length = if skyConfig then skyConfig.cutSeconds(if type(cut) == "string" then cut else nil) + (skyConfig.After or 8) else 27.2
	return workspace:GetServerTimeNow() - press < length
end

local function stepLive()
	if next(live) == nil then
		return
	end
	local up = filmUp()
	for key, b in live do
		local busy = (up ~= nil and LIVE_FILM[key] == up) or (key == "skyFilm" and skyFilmUp())
		local word = if busy then "PLAYING" else b.word
		if b.label.Text ~= word then
			b.label.Text = word
			b.button.BackgroundColor3 = if busy then shade(b.color, 0.6) else b.color
		end
	end
end

-- About 70 % of the screen's height on any screen; a phone keeps what can still be read and pressed.
local SCALE_FLOOR = 0.72
function Panel.scaleFor(size: Vector2): number
	return math.clamp(math.min(size.X / 470, size.Y / 585), SCALE_FLOOR, 3.2)
end

-- 2026-11-13 (the MONEY RUN row made eight: 623 units of panel against a 1080p screen's room for 577, so the last row's buttons were under
-- the panel's edge): the panel's scale and height (units) on a screen for its rows' height (units). Where the whole panel can show, it does:
-- the scale comes down until it fits (PC 1080p x1.85 -> x1.71), never under the phone's floor; there the rows scroll.
function Panel.fitFor(size: Vector2, rows: number): (number, number)
	local s = Panel.scaleFor(size)
	local want = if rows > 0 then HEADER_H + rows + 8 else 420
	if want + 8 > size.Y / s then
		s = math.max(SCALE_FLOOR, math.min(s, size.Y / (want + 8)))
	end
	return s, math.floor(math.min(want, size.Y / s - 8) + 0.01)
end

local function fit()
	if not root or not gui then
		return
	end
	local size = gui.AbsoluteSize
	local scale = root:FindFirstChildOfClass("UIScale")
	-- as tall as its rows, or as the screen (AbsoluteContentSize is in screen px, the scale it was laid out at already in it; a canvas
	-- never reads under its window, so it can't say this). Whole units: every row's height is one.
	local at = if scale then scale.Scale else 1
	local rows = if rowsLayout then math.floor(rowsLayout.AbsoluteContentSize.Y / at + 0.5) else 0
	local s, h = Panel.fitFor(size, rows)
	if scale and math.abs(scale.Scale - s) > 1e-4 then
		scale.Scale = s
	end
	root.Size = UDim2.fromOffset(PANEL_W, h)
	-- 2026-11-13: the canvas by hand (the rows + their 2 + 2 of padding). Left to AutomaticCanvasSize it came out 4 units short per row
	-- (each row's lip hangs 4 under its card, which the automatic canvas doesn't count): with rows that scroll, the last one's buttons
	-- could never be scrolled into view.
	if scroll then
		scroll.CanvasSize = UDim2.fromOffset(0, if rows > 0 then rows + 4 else 0)
	end
	keepOnScreen()
end

local function build()
	if gui then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "AdminAbusePanel"
	g.ResetOnSpawn = false
	g.DisplayOrder = 70
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.Enabled = false
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	-- only a tap outside closes it: a tap on the panel lands on it, not on the backdrop (the UI rule's check)
	backdrop = new("TextButton", { Name = "Backdrop", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Size = UDim2.fromScale(1, 1), ZIndex = 1 }, g)
	backdrop.Activated:Connect(function(input: InputObject?)
		local pos = input and input.Position
		if pos then
			for _, o in (player:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(pos.X, pos.Y) do
				if o == root or o:IsDescendantOf(root) then
					return
				end
			end
		end
		Panel.close()
	end)
	root = frame(g, {
		Name = "Panel", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Active = true, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PANEL_W, 420), ZIndex = 2,
	})
	corner(root, 12)
	strokeOf(root, shade(C.charcoal, 0.5), 2)
	new("UIScale", nil, root)
	dragZone(root)
	watchDrag()
	-- header: the admin's head in its circle, the name, a grip, the X
	local head = frame(root, { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H) })
	UIKit.pad(head, 10, 10, 6, 6)
	dragZone(head)
	local rowH = frame(head, { Size = UDim2.fromScale(1, 1) })
	UIKit.list(rowH, "x", 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local disc = Banner.drawHead(rowH, 32, player.UserId)
	disc.LayoutOrder = 1
	local title = label(rowH, "ADMIN ABUSE", 15, F.display, C.silver, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	title.TextSize = 15
	local grip = frame(root, { Name = "Grip", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -48, 0, HEADER_H / 2), Size = UDim2.fromOffset(14, 20), ZIndex = 3 })
	for ix = 0, 1 do
		for iy = 0, 2 do
			local dot = frame(grip, { BackgroundTransparency = 0, BackgroundColor3 = C.dim, Size = UDim2.fromOffset(4, 4), Position = UDim2.fromOffset(1 + ix * 8, 1 + iy * 7) })
			corner(dot, "full")
		end
	end
	local closeB = new("TextButton", {
		Name = "Close", Text = "", AutoButtonColor = false, BackgroundColor3 = C.raised, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0, HEADER_H / 2), Size = UDim2.fromOffset(30, 30), ZIndex = 3,
	}, root)
	corner(closeB, 8)
	strokeOf(closeB, shade(C.raised, 0.6))
	UIKit.cross(closeB, 14, 3, C.silver, UDim2.fromScale(0.5, 0.5))
	closeB.Activated:Connect(function()
		UIKit.sound("back", closeB)
		Panel.close()
	end)
	-- the sections
	scroll = new("ScrollingFrame", {
		Name = "Scroll", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(1, 0, 1, -HEADER_H - 4),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.None, ScrollBarThickness = 4, ScrollBarImageColor3 = C.dim,
	}, root)
	dragZone(scroll)
	UIKit.pad(scroll, 10, 10, 2, 2)
	rowsLayout = UIKit.list(scroll, "y", 7, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	for i, row in Config.Panel do
		-- (a testing tool, MY CASH: drawn in the [TEST] game only, never in the live game; the server refuses it there as well)
		if not row.testOnly or Config.testTools(game.PlaceId, game.GameId) then
			section(scroll, row, i)
		end
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	rowsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	fit()
end

local function openable(): boolean
	local mode = player:GetAttribute("ClientMode")
	return mode == nil or mode == "Driving" or mode == "OnFoot" or mode == "AdminCine"
end

function Panel.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function Panel.open()
	if not openable() then
		return -- (the title screen, the garage: what's pressed here would be for a game they aren't in)
	end
	build()
	if gui then
		gui.Enabled = true
		fit()
		stepLive()
		if player:GetAttribute("ClientMode") == "AdminCine" then
			UserInputService.MouseIconEnabled = true -- over the film, to STOP it: the film hides the cursor
		end
	end
end

function Panel.close()
	drag = nil
	if gui then
		gui.Enabled = false
		if player:GetAttribute("ClientMode") == "AdminCine" then
			UserInputService.MouseIconEnabled = false
		end
	end
end

function Panel.toggle()
	if Panel.isOpen() then
		Panel.close()
	else
		Panel.open()
	end
end

function Panel.debugSection(id: string): any
	build()
	return sections[id]
end

-- Tests: as a drag to px from the screen's centre would leave it. Answers where it ended up.
function Panel.debugDragTo(x: number, y: number): Vector2
	build()
	dragOffset = Vector2.new(x, y)
	keepOnScreen()
	return dragOffset
end

-- The ADMIN button: stands on top of the left column, in that column's own style; never shown to anyone else.
function Panel.mount()
	if buttonGui then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "AdminAbuseButton"
	g.ResetOnSpawn = false
	g.DisplayOrder = 52
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.Parent = player:WaitForChild("PlayerGui")
	buttonGui = g
	local b = new("TextButton", {
		Name = "Admin", Text = "", AutoButtonColor = false, BackgroundColor3 = C.raised, BackgroundTransparency = 0.1, BorderSizePixel = 0,
		Size = UDim2.fromOffset(46, 46),
	}, g)
	corner(b, 10)
	strokeOf(b, shade(C.raised, 0.6))
	UIKit.starIcon(b, 28, Color3.fromRGB(255, 214, 90), UDim2.fromScale(0.5, 0.5))
	local word = label(b, "ADMIN", 11, F.display, C.silver, {
		Name = "Word", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.new(1, 24, 0, 14), TextXAlignment = UIKit.CENTER,
		TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.45,
	})
	word.TextSize = 11
	word.Parent = b
	local fitScale = new("UIScale", nil, b)
	b.Activated:Connect(function()
		UIKit.sound("click", b)
		Panel.toggle()
	end)
	-- where the column is now, on any device (it moves on foot, and the HUD rebuilds); the panel's live button
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		if Panel.isOpen() then
			if openable() then
				stepLive()
			else
				Panel.close()
			end
		end
		local UI: any = nil
		pcall(function()
			UI = require(script.Parent:WaitForChild("UIController") :: any)
		end)
		local mode = player:GetAttribute("ClientMode")
		local inWorld = mode == "Driving" or mode == "OnFoot" or mode == nil
		g.Enabled = inWorld and player:GetAttribute("SkyIntro") == nil -- (SKYDIVE 3 2026-11-26: not over the skydive's film)
		local side = UI and UI.hud and UI.hud.side
		if side and side.AbsoluteSize.Y > 0 then
			-- the same size as the column's own buttons (they change with the device)
			local h = 46 * (UI.scale or 1)
			for _, c in side:GetDescendants() do
				if c:IsA("GuiButton") and c.AbsoluteSize.X > 4 then
					h = c.AbsoluteSize.X
					break
				end
			end
			local k = h / 46
			if math.abs(fitScale.Scale - k) > 0.005 then
				fitScale.Scale = k
			end
			b.Position = UDim2.fromOffset(side.AbsolutePosition.X - g.AbsolutePosition.X, side.AbsolutePosition.Y - g.AbsolutePosition.Y - h - 22 * k)
		else
			b.Position = UDim2.fromOffset(12, math.floor(g.AbsoluteSize.Y * 0.2))
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= Config.PanelKey or UserInputService:GetFocusedTextBox() then
			return
		end
		Panel.toggle()
	end)
end

return Panel
