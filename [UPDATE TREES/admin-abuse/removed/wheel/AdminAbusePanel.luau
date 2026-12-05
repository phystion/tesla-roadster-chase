--!strict
-- AdminAbusePanel: the admin's panel (user: "add admin abuse panel that will apply to all servers. See +1 jump verity for
-- this"). Exactly what Config.Panel lists, drawn in the game's style: one section per row, each a raised card. Only built for
-- a player the server has marked (attribute AdminAbuseAdmin); every command is checked again on the server, so this file holds
-- nothing an exploiter could use. Opens from the ADMIN button standing on the left column, or P. Only a tap outside closes it.
--   Panel.toggle(), Panel.isOpen(), Panel.mount() (the button), Panel.debugSection(id) -> frame

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Banner = require(script.Parent:WaitForChild("AdminBanner"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Config = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label, new = UIKit.frame, UIKit.corner, UIKit.label, UIKit.new

local Panel = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local root: any = nil
local backdrop: any = nil
local buttonGui: ScreenGui? = nil
local sections: { [string]: any } = {}

local BLUE = Color3.fromRGB(46, 112, 255)
local RED = Color3.fromRGB(214, 34, 46)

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

local function action(parent: Instance, text: string, style: string?, onClick: () -> ()): any
	local color = if style == "danger" then RED else BLUE
	local b = new("TextButton", {
		Name = text, Text = "", AutoButtonColor = false, BackgroundColor3 = color, BorderSizePixel = 0,
		Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X,
	}, parent)
	corner(b, 8)
	strokeOf(b, shade(color))
	UIKit.pad(b, 14, 14, 0, 0)
	local l = label(b, text, 12, F.display, C.white, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextStrokeColor3 = shade(color, 0.4), TextStrokeTransparency = 0.3 })
	l.TextSize = 12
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
	return b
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
	local gap = 8
	local box = new("TextBox", {
		Name = spec.id, BackgroundColor3 = Color3.fromRGB(14, 16, 20), BorderSizePixel = 0,
		Size = UDim2.new(1 / share, -gap * (share - 1) / share, 1, 0), Text = "", PlaceholderText = spec.hint or "",
		PlaceholderColor3 = C.muted, TextColor3 = C.silver, ClearTextOnFocus = false, Font = F.body, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	corner(box, 8)
	strokeOf(box, Color3.fromRGB(46, 50, 58))
	UIKit.pad(box, 10, 8, 0, 0)
	return box
end

local function value(spec: any, box: any): any
	if spec.kind == "number" then
		return tonumber((box.Text :: string):match("[%d%.]+") or "")
	end
	return box.Text
end

-- One section card: depth (a darker lip under the face), its title, fields, its buttons in one row.
local function section(parent: Instance, row: any, order: number)
	local holder = frame(parent, { Name = "Section_" .. row.id, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order })
	local lip = frame(holder, { Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(10, 12, 15), Size = UDim2.new(1, 0, 1, 2), Position = UDim2.fromOffset(0, 2) })
	corner(lip, 10)
	local card = frame(holder, { Name = "Card", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	corner(card, 10)
	strokeOf(card, shade(C.panel, 0.62))
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 208, 214)) }, card)
	UIKit.pad(card, 12, 12, 8, 10)
	UIKit.list(card, "y", 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	local title = label(card, row.title, 11, F.display, C.cyan, { Name = "Title", Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1 })
	title.TextSize = 11
	local boxes: { [string]: any } = {}
	local specs: { [string]: any } = {}
	if row.fields then
		local rowsOf: { [any]: { any } } = {}
		for _, spec in row.fields do
			local key = spec.row or spec
			rowsOf[key] = rowsOf[key] or {}
			table.insert(rowsOf[key], spec)
		end
		local n = 10
		for _, spec in row.fields do
			local key = spec.row or spec
			local list = rowsOf[key]
			if list then
				rowsOf[key] = nil
				n += 1
				local line = frame(card, { Name = "Fields", Size = UDim2.new(1, 0, 0, 34), LayoutOrder = n })
				UIKit.list(line, "x", 8)
				for _, s in list do
					boxes[s.id] = field(line, s, #list)
					specs[s.id] = s
				end
			end
		end
	end
	local chosen: string? = nil
	if row.options == "slices" then
		local grid = frame(card, { Name = "Chips", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 30 })
		new("UIGridLayout", { CellSize = UDim2.fromOffset(62, 34), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
		local chips: { [string]: any } = {}
		local function paint()
			for id, chip in chips do
				local on = chosen == id
				chip.stroke.Color = if on then Color3.fromRGB(255, 226, 120) else shade(chip.fill)
				chip.stroke.Thickness = if on then 2.5 else 1.5
			end
		end
		for i, s in Config.Wheel.Slices do
			local b = new("TextButton", { Name = s.id, Text = "", AutoButtonColor = false, BackgroundColor3 = s.fill, BorderSizePixel = 0, LayoutOrder = i }, grid)
			corner(b, 8)
			local st = strokeOf(b, shade(s.fill))
			if s.icon then
				new("ImageLabel", { BackgroundTransparency = 1, Image = ProgressConfig.Icons[s.icon] or "", ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0.5, -22, 0.5, -12) }, b)
			end
			local l = label(b, if s.icon then s.text else s.text, 12, F.display, C.white, {
				TextXAlignment = if s.icon then Enum.TextXAlignment.Right else UIKit.CENTER,
				Size = UDim2.new(1, if s.icon then -6 else 0, 1, 0),
			})
			l.TextSize = 11
			chips[s.id] = { stroke = st, fill = s.fill }
			b.Activated:Connect(function()
				UIKit.sound("click", b)
				chosen = if chosen == s.id then nil else s.id
				paint()
			end)
		end
	end
	if row.actions then
		local bar = frame(card, { Name = "Actions", Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 40 })
		UIKit.list(bar, "x", 8)
		for i, a in row.actions do
			local b = action(bar, a.label, a.style, function()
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
						if key == "slice" then
							args[j] = chosen or ""
						elseif boxes[key] then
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
		end
	end
	sections[row.id] = { holder = holder, boxes = boxes }
end

local function fit()
	if not root or not gui then
		return
	end
	local size = gui.AbsoluteSize
	local scale = root:FindFirstChildOfClass("UIScale")
	local s = math.clamp(math.min(size.X / 620, size.Y / 560), 0.55, 1.4)
	if scale then
		scale.Scale = s
	end
	root.Size = UDim2.fromOffset(520, math.floor(math.min(size.Y / s - 16, 580)))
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
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 560), ZIndex = 2,
	})
	corner(root, 14)
	strokeOf(root, shade(C.charcoal, 0.5), 2)
	new("UIScale", nil, root)
	-- header: the admin's head in its circle, the name, the X
	local head = frame(root, { Name = "Header", Size = UDim2.new(1, 0, 0, 58) })
	UIKit.pad(head, 12, 12, 8, 8)
	local rowH = frame(head, { Size = UDim2.fromScale(1, 1) })
	UIKit.list(rowH, "x", 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local disc = Banner.drawHead(rowH, 42, player.UserId)
	disc.LayoutOrder = 1
	local title = label(rowH, "ADMIN ABUSE", 18, F.display, C.silver, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	title.TextSize = 18
	local closeB = new("TextButton", {
		Name = "Close", Text = "", AutoButtonColor = false, BackgroundColor3 = C.raised, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0, 29), Size = UDim2.fromOffset(38, 38), ZIndex = 3,
	}, root)
	corner(closeB, 10)
	strokeOf(closeB, shade(C.raised, 0.6))
	UIKit.cross(closeB, 18, 3, C.silver, UDim2.fromScale(0.5, 0.5))
	closeB.Activated:Connect(function()
		UIKit.sound("back", closeB)
		Panel.close()
	end)
	-- the sections
	local scroll = new("ScrollingFrame", {
		Name = "Scroll", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 1, -66),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = C.dim,
	}, root)
	UIKit.pad(scroll, 12, 16, 4, 12)
	UIKit.list(scroll, "y", 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	for i, row in Config.Panel do
		section(scroll, row, i)
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
end

function Panel.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function Panel.open()
	build()
	if gui then
		gui.Enabled = true
		fit()
	end
end

function Panel.close()
	if gui then
		gui.Enabled = false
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
	-- where the column is now, on any device (it moves on foot, it slides away for the wheel, and the HUD rebuilds): its size twice
	-- a second, its place every frame so it goes with the column
	local UI: any = nil
	local acc = 0
	local k = 1
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.5 then
			acc = 0
			pcall(function()
				UI = require(script.Parent:WaitForChild("UIController") :: any)
			end)
			local mode = player:GetAttribute("ClientMode")
			local inWorld = mode == "Driving" or mode == "OnFoot" or mode == nil
			g.Enabled = inWorld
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
				k = h / 46
				if math.abs(fitScale.Scale - k) > 0.005 then
					fitScale.Scale = k
				end
			end
		end
		local side = UI and UI.hud and UI.hud.side
		if side and side.Parent and side.AbsoluteSize.Y > 0 then
			-- (a cell's X, not the column's: for the wheel the cells slide inside the column, UI/AdminWheel)
			local cell = side:FindFirstChildWhichIsA("GuiObject")
			local x = if cell then cell.AbsolutePosition.X else side.AbsolutePosition.X
			local at = UDim2.fromOffset(x - g.AbsolutePosition.X, side.AbsolutePosition.Y - g.AbsolutePosition.Y - 46 * k - 22 * k)
			if b.Position ~= at then
				b.Position = at
			end
		elseif acc == 0 then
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
