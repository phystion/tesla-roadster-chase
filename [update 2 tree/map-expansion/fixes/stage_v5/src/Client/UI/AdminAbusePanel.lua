--!strict
-- AdminAbusePanel: the admin's panel (user: "add admin abuse panel that will apply to all servers. See +1 jump verity for
-- this"). Exactly what Config.Panel lists, drawn in the game's style: one section per row, each a raised card with its title over
-- one line of boxes and buttons, as tall as its rows need. Only built for a player the server has marked (attribute
-- AdminAbuseAdmin); every command is checked again on the server, so this file holds nothing an exploiter could use. Opens from
-- the ADMIN button standing on the left column, or P, in the world (or over the film, to STOP it). Only a tap outside closes it.
-- Drags by anything that isn't a box or a button (user: "a little smaller and i can drag it around screen"); it stays on screen and
-- where it was left.
--   Panel.toggle(), Panel.isOpen(), Panel.mount() (the button), Panel.debugSection(id) -> frame, Panel.debugDragTo(x, y)
-- V5 2026-11-28 (reports/V5_design.md section 6; the user's three asks: resize, scroll, re-order; kept in the admin's profile):
--   (a) SIZE: a corner grip (bottom right, 26 units, three diagonal lines on a raised square, hit area 44 screen px or more):
--       left / right = the scale k (x fitFor's, 0.6 .. 1.6; the corner follows the finger), up / down = the visible height h
--       (units: MIN_H .. every row; the rows scroll inside). k 1 and h 0 (= every row) = exactly today's fitFor.
--   (b) SCROLL: the bar shown (8 units, silver), never over a row (VerticalScrollBarInset); a gamepad's right stick scrolls while
--       the panel is open (700 units/s at full tilt).
--   (c) ORDER: a grip at the right of each section's title line (2 x 3 dots, hit area 44 px or more, under the line's buttons so
--       they keep their presses): drag up / down (the card lifts, a see-through copy follows, a cyan line shows where it drops);
--       with a gamepad (the last input) two arrow buttons beside it move it one place.
--   (d) KEPT: profile.adminPanel = { ax, ay, k, h, order } (the centre as a share of the screen, k, h, the section ids), read at
--       build (unknown ids dropped, new rows after in Config.Panel order); sent at each drag's end / arrow press, at most once a
--       second: Net "AdminAbuse" "panel" (the server checks and clamps it, admins only). Nothing of the commands changes.
--   Panel.layoutFor(size, rows, k, h) -> (scale, height)    Panel.layoutState() -> { ax, ay, k, h, order }   Panel.debugProfile
--   Panel.debugResize(dx, dy) / Panel.debugMove(id, dir) / Panel.debugReorder(id, toIndex) / Panel.debugStick(y, dt) (checks)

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
-- V5 2026-11-28: the kept layout (k, h in units: 0 = every row; order = section ids top to bottom) and what is under the finger
local lay = { k = 1, h = 0, order = {} :: { string } }
local resize: any = nil -- the corner grip's drag
local reorder: any = nil -- a section grip's drag
local sizeGrip: any = nil -- { square, hit }
local gripHits: { any } = {} -- each section's grip hit area (sized to 44 px at the panel's scale)
local stickY = 0 -- the gamepad's right stick, -1 .. 1
local sentAt = -math.huge
local sendQueued = false
local KMIN, KMAX = 0.6, 1.6
local MIN_H = 160 -- units: the header and about two rows
local HIT_PX = 44 -- a grip's least hit area, screen px
local STICK_SPEED = 700 -- units/s at full tilt
local buildLayout: () -> () = function() end -- (set below the build)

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
	if Panel.debugScreen then
		-- (V5 2026-11-28, tools: no layout engine: the box from the panel's size and scale)
		size = Panel.debugScreen
		local sc = root:FindFirstChildOfClass("UIScale")
		local s = if sc then sc.Scale else 1
		box = Vector2.new(root.Size.X.Offset * s, root.Size.Y.Offset * s)
	end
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

local onResizeMove: (Vector2) -> () = function() end -- V5 2026-11-28 (set below)
local onReorderMove: (Vector2) -> () = function() end
local onResizeEnd: () -> () = function() end
local onReorderEnd: () -> () = function() end
local saveLayout: () -> () = function() end
local function same(d: any, input: InputObject): boolean
	return d ~= nil and (input == d.input or (d.mouse and input.UserInputType == Enum.UserInputType.MouseMovement))
end
local function watchDrag()
	UserInputService.InputChanged:Connect(function(input: InputObject)
		-- V5 2026-11-28: the gamepad's right stick scrolls the rows
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local y = input.Position.Y
			stickY = if math.abs(y) < 0.15 then 0 else y
			return
		end
		if resize and same(resize, input) then
			onResizeMove(Vector2.new(input.Position.X, input.Position.Y))
			return
		end
		if reorder and same(reorder, input) then
			onReorderMove(Vector2.new(input.Position.X, input.Position.Y))
			return
		end
		if not drag then
			return
		end
		if input == drag.input or (drag.mouse and input.UserInputType == Enum.UserInputType.MouseMovement) then
			dragOffset = drag.at + (Vector2.new(input.Position.X, input.Position.Y) - drag.from)
			keepOnScreen()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local mouseUp = input.UserInputType == Enum.UserInputType.MouseButton1
		if resize and (input == resize.input or (resize.mouse and mouseUp)) then
			onResizeEnd()
		end
		if reorder and (input == reorder.input or (reorder.mouse and mouseUp)) then
			onReorderEnd()
		end
		if drag and (input == drag.input or (drag.mouse and input.UserInputType == Enum.UserInputType.MouseButton1)) then
			drag = nil
			saveLayout() -- (V5 2026-11-28: the place is kept)
		end
	end)
end

---------------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------------
-- V5 2026-11-28: ORDER. Each section's grip (2 x 3 dots at its title line's right end), its hit area (44 px or more, UNDER the
-- line's buttons: ZIndex 1, they keep their presses), the gamepad's arrows (shown while the last input is a gamepad).
---------------------------------------------------------------------------------------------
local GRIP_W, GRIP_H, ARROW = 18, 22, 22
local function dots(parent: Instance, w: number, h: number)
	for ix = 0, 1 do
		for iy = 0, 2 do
			local dot = frame(parent, { BackgroundTransparency = 0, BackgroundColor3 = C.dim, Size = UDim2.fromOffset(4, 4), Position = UDim2.fromOffset(math.floor((w - 12) / 2) + ix * 8, math.floor((h - 18) / 2) + iy * 7), ZIndex = 4 })
			corner(dot, "full")
		end
	end
end
local startReorder: (string, InputObject) -> () = function() end
local moveSection: (string, number) -> () = function() end
local function sectionGrip(holder: any, id: string)
	local grip = frame(holder, { Name = "OrderGrip", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 1), Size = UDim2.fromOffset(GRIP_W, GRIP_H), ZIndex = 4 })
	dots(grip, GRIP_W, GRIP_H)
	local hit = new("TextButton", {
		Name = "OrderHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(GRIP_W, GRIP_H), ZIndex = 1,
	}, grip)
	hit.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			startReorder(id, input)
		end
	end)
	table.insert(gripHits, hit)
	-- the gamepad's arrows: up / down one place
	for i, dir in { -1, 1 } do
		local b = new("TextButton", {
			Name = if dir < 0 then "OrderUp" else "OrderDown", Text = "", AutoButtonColor = true, BackgroundColor3 = C.raised, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6 - GRIP_W - 4 - (2 - i) * (ARROW + 4), 0, 1), Size = UDim2.fromOffset(ARROW, ARROW),
			ZIndex = 4, Visible = false,
		}, holder)
		corner(b, 6)
		strokeOf(b, shade(C.raised, 0.6))
		-- a chevron from two bars
		for _, side in { -1, 1 } do
			local bar = frame(b, {
				BackgroundTransparency = 0, BackgroundColor3 = C.silver, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 3),
				Position = UDim2.new(0.5, side * 3, 0.5, 0), Rotation = side * dir * -40, ZIndex = 5,
			})
			corner(bar, "full")
		end
		b.Activated:Connect(function()
			UIKit.sound("click", b)
			moveSection(id, dir)
		end)
	end
end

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
	sectionGrip(holder, row.id) -- V5 2026-11-28 (ORDER)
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

-- V5 2026-11-28: the kept layout on a screen: k (x fitFor's scale, KMIN .. KMAX; never under the phone's floor, never wider than the
-- screen) and h (the visible height in units, MIN_H .. every row; 0 = every row). k 1 and h 0 = fitFor exactly.
function Panel.layoutFor(size: Vector2, rows: number, k: number?, h: number?): (number, number)
	local s0, h0 = Panel.fitFor(size, rows)
	local kk = math.clamp(tonumber(k) or 1, KMIN, KMAX)
	local hh = tonumber(h) or 0
	if math.abs(kk - 1) < 1e-6 and hh <= 0 then
		return s0, h0
	end
	local s = s0 * kk
	s = math.min(s, (size.X - 8) / PANEL_W, size.Y / (MIN_H + 8))
	s = math.max(SCALE_FLOOR, s)
	local want = if rows > 0 then HEADER_H + rows + 8 else 420
	local most = math.floor(math.min(want, size.Y / s - 8) + 0.01)
	local hv = if hh > 0 then math.clamp(math.floor(hh + 0.5), math.min(MIN_H, most), most) else most
	return s, hv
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
	if Panel.debugScreen then
		size = Panel.debugScreen -- (V5 2026-11-28, tools)
		rows = Panel.debugRows or rows
	end
	local s, h = Panel.layoutFor(size, rows, lay.k, lay.h) -- (V5 2026-11-28: fitFor's at k 1 / h 0)
	-- V5 2026-11-28: every grip's hit area 44 screen px or more at this scale
	local hitU = math.ceil(HIT_PX / math.max(0.1, s))
	for _, hit in gripHits do
		if hit.Parent then
			hit.Size = UDim2.fromOffset(math.max(GRIP_W, hitU), math.max(GRIP_H, hitU))
		end
	end
	if sizeGrip then
		sizeGrip.hit.Size = UDim2.fromOffset(math.max(26, hitU), math.max(26, hitU))
	end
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
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.None, ScrollBarThickness = 8, ScrollBarImageColor3 = C.silver,
		ScrollBarImageTransparency = 0.15, VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, -- (V5 2026-11-28: the bar shown, never over a row)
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
	buildLayout() -- V5 2026-11-28: the size grip, the kept layout (order, k, h, the place)
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	rowsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
	fit()
end

---------------------------------------------------------------------------------------------
-- V5 2026-11-28: THE KEPT LAYOUT, THE SIZE GRIP, THE RE-ORDER, THE STICK
---------------------------------------------------------------------------------------------
Panel.debugScreen = nil :: Vector2? -- tools: the screen (no layout engine)
Panel.debugRows = nil :: number? -- tools: the rows' height in units
Panel.debugProfile = nil :: any -- tools: the profile's adminPanel
Panel.debugClock = nil :: (() -> number)? -- tools: the clock the send's once-a-second rule reads

local function clock(): number
	return if Panel.debugClock then Panel.debugClock() else os.clock()
end

local function screenSize(): Vector2
	if Panel.debugScreen then
		return Panel.debugScreen
	end
	return if gui then gui.AbsoluteSize else Vector2.new(1280, 720)
end

local function panelScale(): number
	local sc = root and root:FindFirstChildOfClass("UIScale")
	return if sc then sc.Scale else 1
end

-- the built sections' ids in Config.Panel order
local function builtIds(): { string }
	local out = {}
	for _, row in Config.Panel do
		if sections[row.id] then
			table.insert(out, row.id)
		end
	end
	return out
end

-- a kept order cleaned: unknown ids and repeats dropped, the built rows it lacks appended in Config.Panel order
function Panel.cleanOrder(saved: any, ids: { string }): { string }
	local known: { [string]: boolean } = {}
	for _, id in ids do
		known[id] = true
	end
	local out, seen = {}, {}
	if type(saved) == "table" then
		for _, id in saved do
			if type(id) == "string" and known[id] and not seen[id] then
				seen[id] = true
				table.insert(out, id)
			end
		end
	end
	for _, id in ids do
		if not seen[id] then
			seen[id] = true
			table.insert(out, id)
		end
	end
	return out
end

local function applyOrder()
	for i, id in lay.order do
		local s = sections[id]
		if s then
			s.holder.LayoutOrder = i
		end
	end
end

function Panel.layoutState(): any
	local size = screenSize()
	return {
		ax = math.clamp(0.5 + dragOffset.X / math.max(1, size.X), 0, 1), ay = math.clamp(0.5 + dragOffset.Y / math.max(1, size.Y), 0, 1),
		k = lay.k, h = lay.h, order = table.clone(lay.order),
	}
end

-- the server keeps it (admins only, clamped there); at most once a second, the last state wins
saveLayout = function()
	if not root then
		return
	end
	local function send()
		sentAt = clock()
		sendQueued = false
		pcall(Net.send, "AdminAbuse", "panel", Panel.layoutState())
	end
	local wait = 1 - (clock() - sentAt)
	if wait <= 0 then
		send()
	elseif not sendQueued then
		sendQueued = true
		task.delay(wait, send)
	end
end

local function profileLayout(): any
	if Panel.debugProfile ~= nil then
		return Panel.debugProfile
	end
	local got: any = nil
	pcall(function()
		local UI = require(script.Parent:WaitForChild("UIController") :: any) :: any
		got = UI.profile and UI.profile.adminPanel
	end)
	return got
end

-- the size grip: bottom right, a raised square with three diagonal lines; its hit area is sized in fit()
local function buildSizeGrip()
	local sq = frame(root, {
		Name = "SizeGrip", BackgroundTransparency = 0, BackgroundColor3 = C.raised, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3),
		Size = UDim2.fromOffset(26, 26), ZIndex = 5,
	})
	corner(sq, 6)
	strokeOf(sq, shade(C.raised, 0.6))
	for i, len in { 14, 9, 4 } do
		local ln = frame(sq, {
			BackgroundTransparency = 0, BackgroundColor3 = C.dim, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(len, 2),
			Position = UDim2.fromOffset(13 + (i - 1) * 3.5, 13 + (i - 1) * 3.5), Rotation = -45, ZIndex = 6,
		})
		corner(ln, "full")
	end
	local hit = new("TextButton", {
		Name = "SizeHit", Text = "", BackgroundTransparency = 1, AutoButtonColor = false, Selectable = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(26, 26), ZIndex = 6,
	}, sq)
	hit.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		local s = panelScale()
		resize = {
			input = input, mouse = kind == Enum.UserInputType.MouseButton1, from = Vector2.new(input.Position.X, input.Position.Y),
			k = lay.k, s = s, w = PANEL_W * s, h = root.Size.Y.Offset * s, at = dragOffset,
		}
	end)
	sizeGrip = { square = sq, hit = hit }
end

-- the corner follows the finger: the width sets k (through the scale), the height the visible rows; the top left stays put
onResizeMove = function(p: Vector2)
	local r = resize
	if not r or not root then
		return
	end
	local d = p - r.from
	local s0 = r.s / math.max(1e-6, r.k) -- fitFor's own scale
	local w1 = math.max(1, r.w + d.X)
	lay.k = math.clamp(w1 / PANEL_W / math.max(1e-6, s0), KMIN, KMAX)
	fit()
	local s1 = panelScale()
	local h1 = math.max(1, r.h + d.Y)
	lay.h = math.max(MIN_H, math.floor(h1 / s1 + 0.5)) -- (never under the header and two rows: 0 would read as every row)
	fit()
	-- every row shown = 0 (it stays "all" when rows are added)
	if root.Size.Y.Offset < lay.h then
		lay.h = 0
		fit()
	end
	-- the top left corner where it was
	local w2, h2 = PANEL_W * panelScale(), root.Size.Y.Offset * panelScale()
	dragOffset = r.at + Vector2.new((w2 - r.w) / 2, (h2 - r.h) / 2)
	keepOnScreen()
end
onResizeEnd = function()
	resize = nil
	saveLayout()
end
Panel.debugResize = function(dx: number, dy: number)
	build()
	local s = panelScale()
	resize = { from = Vector2.zero, k = lay.k, s = s, w = PANEL_W * s, h = root.Size.Y.Offset * s, at = dragOffset }
	onResizeMove(Vector2.new(dx, dy))
	onResizeEnd()
end

-- where a section sits now (units in the root, from the holders' places in the list) and which slot a point falls in
local function slotAt(yPx: number, moving: string): number
	-- the order without the moving one; the slot = how many of the others' middles lie above the point
	local n = 0
	for _, id in lay.order do
		if id ~= moving then
			local h = sections[id].holder
			local mid = h.AbsolutePosition.Y + h.AbsoluteSize.Y / 2
			if yPx > mid then
				n += 1
			end
		end
	end
	return n + 1
end

local function setOrder(id: string, to: number)
	local list = {}
	for _, x in lay.order do
		if x ~= id then
			table.insert(list, x)
		end
	end
	table.insert(list, math.clamp(to, 1, #list + 1), id)
	lay.order = list
	applyOrder()
end

startReorder = function(id: string, input: InputObject)
	if not root or reorder then
		return
	end
	local s = sections[id]
	if not s then
		return
	end
	local h = s.holder
	-- the card lifts: its lip deeper; a see-through copy follows the pointer; a cyan line where it will drop
	local lip = h:FindFirstChild("Lip")
	if lip then
		lip.Position = UDim2.fromOffset(0, 5)
	end
	local sc = panelScale()
	local ghost = Instance.new("CanvasGroup")
	ghost.Name = "OrderGhost"
	ghost.BackgroundTransparency = 1
	ghost.GroupTransparency = 0.5
	ghost.ZIndex = 8
	ghost.Size = UDim2.fromOffset(math.floor(h.AbsoluteSize.X / sc), math.floor(h.AbsoluteSize.Y / sc))
	ghost.Position = UDim2.fromOffset(math.floor((h.AbsolutePosition.X - root.AbsolutePosition.X) / sc), math.floor((h.AbsolutePosition.Y - root.AbsolutePosition.Y) / sc))
	local copy = h:Clone()
	copy.Position = UDim2.new()
	copy.Size = UDim2.fromScale(1, 1)
	copy.AutomaticSize = Enum.AutomaticSize.None
	for _, d in copy:GetDescendants() do
		if d:IsA("GuiButton") or d:IsA("TextBox") then
			(d :: any).Active = false
			d.Selectable = false
		end
	end
	copy.Parent = ghost
	ghost.Parent = root
	local line = frame(root, { Name = "OrderDrop", BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.new(1, -20, 0, 3), Position = UDim2.fromOffset(10, 0), ZIndex = 9, Visible = false })
	corner(line, "full")
	reorder = {
		id = id, input = input, mouse = input.UserInputType == Enum.UserInputType.MouseButton1, from = Vector2.new(input.Position.X, input.Position.Y),
		ghost = ghost, line = line, lip = lip, top = ghost.Position.Y.Offset, slot = table.find(lay.order, id) or 1,
	}
end

onReorderMove = function(p: Vector2)
	local r = reorder
	if not r or not root then
		return
	end
	local sc = panelScale()
	r.ghost.Position = UDim2.fromOffset(r.ghost.Position.X.Offset, math.floor(r.top + (p.Y - r.from.Y) / sc))
	r.slot = slotAt(p.Y, r.id)
	-- the drop line: over the slot's section (or under the last one)
	local others = {}
	for _, id in lay.order do
		if id ~= r.id then
			table.insert(others, id)
		end
	end
	local yPx: number
	if others[r.slot] then
		yPx = sections[others[r.slot]].holder.AbsolutePosition.Y - 4
	elseif #others > 0 then
		local last = sections[others[#others]].holder
		yPx = last.AbsolutePosition.Y + last.AbsoluteSize.Y + 3
	else
		yPx = root.AbsolutePosition.Y + HEADER_H * sc
	end
	r.line.Position = UDim2.fromOffset(10, math.floor((yPx - root.AbsolutePosition.Y) / sc))
	r.line.Visible = true
end

onReorderEnd = function()
	local r = reorder
	reorder = nil
	if not r then
		return
	end
	r.ghost:Destroy()
	r.line:Destroy()
	if r.lip and r.lip.Parent then
		r.lip.Position = UDim2.fromOffset(0, 2)
	end
	local was = table.find(lay.order, r.id)
	setOrder(r.id, r.slot)
	if table.find(lay.order, r.id) ~= was then
		saveLayout()
	end
end

moveSection = function(id: string, dir: number)
	local i = table.find(lay.order, id)
	if not i then
		return
	end
	local to = math.clamp(i + dir, 1, #lay.order)
	if to ~= i then
		setOrder(id, to)
		saveLayout()
	end
end
Panel.debugMove = moveSection
Panel.debugReorder = function(id: string, to: number)
	build()
	setOrder(id, to)
	saveLayout()
end

-- the arrows only while the last input is a gamepad (nothing to drag with)
local function padArrows()
	local pad = false
	pcall(function()
		pad = string.find(tostring(UserInputService:GetLastInputType()), "Gamepad") ~= nil
	end)
	for _, s in sections do
		for _, nm in { "OrderUp", "OrderDown" } do
			local b = s.holder:FindFirstChild(nm)
			if b and b.Visible ~= pad then
				b.Visible = pad
			end
		end
	end
end

-- the stick: 700 units/s at full tilt (the canvas is in units: the panel's UIScale is over it)
local function stepStick(dt: number)
	if not scroll or stickY == 0 or not Panel.isOpen() then
		return
	end
	local maxY = math.max(0, scroll.CanvasSize.Y.Offset - scroll.AbsoluteWindowSize.Y / math.max(0.1, panelScale()))
	local y = math.clamp(scroll.CanvasPosition.Y - stickY * STICK_SPEED * dt, 0, maxY)
	scroll.CanvasPosition = Vector2.new(0, y)
end
Panel.debugStick = function(y: number, dt: number)
	stickY = y
	stepStick(dt)
	stickY = 0
end

-- at build: the grip, then the kept layout (Config.Panel order for rows it doesn't know; k, h; the place, kept on screen)
buildLayout = function()
	buildSizeGrip()
	local saved = profileLayout()
	local ids = builtIds()
	lay.order = Panel.cleanOrder(if type(saved) == "table" then saved.order else nil, ids)
	if type(saved) == "table" then
		local k, h = tonumber(saved.k), tonumber(saved.h)
		lay.k = if k and k == k then math.clamp(k, KMIN, KMAX) else 1
		lay.h = if h and h == h and h > 0 then math.clamp(h, 120, 4000) else 0
		local ax, ay = tonumber(saved.ax), tonumber(saved.ay)
		if ax and ay and ax == ax and ay == ay then
			local size = screenSize()
			dragOffset = Vector2.new((math.clamp(ax, 0, 1) - 0.5) * size.X, (math.clamp(ay, 0, 1) - 0.5) * size.Y)
		end
	end
	applyOrder()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		if not Panel.isOpen() then
			return
		end
		stepStick(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			padArrows()
		end
	end)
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
	if resize then
		onResizeEnd() -- (V5 2026-11-28)
	end
	if reorder then
		onReorderEnd()
	end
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
