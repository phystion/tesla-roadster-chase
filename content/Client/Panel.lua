--!nonstrict
-- Panel (content bot, CONTENT PLACE ONLY): the content bot's switches, a row at the bottom centre
-- (clear of the HUD: cash bottom left, the car button bottom right, the left column SHOP / QUESTS /
-- SETTINGS), only in the world (not the title menu, garage or intro). Each switch is the game's own
-- icon drawing (UIKit / ShopIcons) with one word under it, like the HUD's SHOP / QUESTS cells (user:
-- "not sure what the third 4th and 5th options are"):
--   REC    red dot  : record your drive (again to stop); with SLOW the world runs at half speed
--   PLAY   triangle : replay the last take with you in the passenger seat, the traffic rewound to it
--   LEAD   car      : a car right in front of you on your own route while you record (LeadDrive), and in
--                      PLAY on the route you drove (it takes the turns first)
--                      so PLAY shows it in front; on before REC or any time during it
--   AUTO   road     : your car weaves through traffic by itself on the Ring (AutoWeave: the middle
--                      lane, a lane or two over round the car in front); A / D / S take the wheel back
--   SLOW   clock    : record in slow motion (plays back at full speed)
--   DRIVER person   : a driver figure at the wheel (seen from the passenger seat in first person)
--   NIGHT  moon     : the game's NIGHT setting (user: "add option to turn it night")
--   HIDE   eye      : HIDE HUD (the Settings toggle); the panel hides with the HUD and comes back with it
-- (The AI weaving bot, Core.setBot, is off the panel since the user asked for record / replay: "this
-- seems to be way too hard. maybe theres a way for me to do a specific route and then we rewaind".)
-- Every machine uses MAX (every upgrade) by default: ContentBotServer.
-- On = cyan icon, word and ring (REC: red while recording); off = grey. A button breathes while its car
-- is being set up.
-- ContentConfig.PanelKey (J) shows / hides the panel by itself.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local Panel = {}

local W, H = 56, 58
local GAP = 7

local function personIcon(parent: Instance, size: number, color: Color3)
	local h = Instance.new("Frame")
	h.Name = "PersonIcon"
	h.BackgroundTransparency = 1
	h.Size = UDim2.fromOffset(size, size)
	h.AnchorPoint = Vector2.new(0.5, 0.5)
	h.Position = UDim2.fromScale(0.5, 0.5)
	h.Parent = parent
	local head = Instance.new("Frame")
	head.BackgroundColor3 = color
	head.Size = UDim2.fromOffset(math.floor(size * 0.36), math.floor(size * 0.36))
	head.AnchorPoint = Vector2.new(0.5, 0)
	head.Position = UDim2.new(0.5, 0, 0, math.floor(size * 0.06))
	head.Parent = h
	Instance.new("UICorner", head).CornerRadius = UDim.new(1, 0)
	local body = Instance.new("Frame")
	body.BackgroundColor3 = color
	body.Size = UDim2.fromOffset(math.floor(size * 0.7), math.floor(size * 0.38))
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.04))
	body.Parent = h
	Instance.new("UICorner", body).CornerRadius = UDim.new(0.45, 0)
	return h
end

local function dotIcon(parent: Instance, size: number, color: Color3)
	local f = Instance.new("Frame")
	f.Name = "Dot"
	f.BackgroundColor3 = color
	f.Size = UDim2.fromOffset(math.floor(size * 0.62), math.floor(size * 0.62))
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Parent = parent
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	return f
end

local function playIcon(parent: Instance, size: number, color: Color3)
	local l = Instance.new("TextLabel")
	l.Name = "Play"
	l.BackgroundTransparency = 1
	l.Text = utf8.char(0x25B6)
	l.Font = Enum.Font.GothamBold
	l.TextSize = math.floor(size * 0.9)
	l.TextColor3 = color
	l.Size = UDim2.fromOffset(size, size)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.new(0.5, 2, 0.5, 0)
	l.Parent = parent
	return l
end

function Panel.new(Core: any, controllers: any, Takes: any, AutoWeave: any)
	local PS = player:WaitForChild("PlayerScripts")
	local UIF = PS:WaitForChild("UI")
	local UIKit = require(UIF:WaitForChild("UIKit"))
	local ShopIcons = require(UIF:WaitForChild("ShopIcons"))
	local CC = require(game:GetService("ReplicatedStorage"):WaitForChild("ContentBot"):WaitForChild("ContentConfig"))
	local C, F = UIKit.C, UIKit.F

	local gui = Instance.new("ScreenGui")
	gui.Name = "ContentBotPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundColor3 = C.charcoal
	row.BackgroundTransparency = 0.3
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.Position = UDim2.new(0.5, 0, 1, -14)
	row.AutomaticSize = Enum.AutomaticSize.XY
	row.Size = UDim2.new()
	row.Parent = gui
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 14)
	UIKit.stroke(row, C.hair, 1, 0.2)
	local pad = Instance.new("UIPadding", row)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0, GAP), UDim.new(0, GAP), UDim.new(0, GAP), UDim.new(0, GAP)
	local list = Instance.new("UIListLayout", row)
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, GAP)
	list.SortOrder = Enum.SortOrder.LayoutOrder

	local function hudHidden(): boolean
		return player:GetAttribute("SettingHideHud") == true
	end
	local function inWorld(): boolean
		local mode = player:GetAttribute("ClientMode")
		return mode == "Driving" or mode == "OnFoot"
	end

	local rows = {}
	local ICON = 26
	local function make(order: number, name: string, word: string, draw: (Instance, Color3) -> (), get: () -> boolean, toggle: () -> ())
		local b = Instance.new("TextButton")
		b.Name = name
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = order
		b.Size = UDim2.fromOffset(W, H)
		b.BackgroundColor3 = C.panel
		b.BackgroundTransparency = 0.15
		b.Parent = row
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
		local st = UIKit.stroke(b, C.hair, 1.5, 0)
		local holder = Instance.new("Frame")
		holder.Name = "Icon"
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.new(1, 0, 0, ICON + 10)
		holder.Position = UDim2.fromOffset(0, 4)
		holder.Parent = b
		local label = Instance.new("TextLabel")
		label.Name = "Word"
		label.BackgroundTransparency = 1
		label.Text = word
		label.Font = F.label
		label.TextSize = 10
		label.TextColor3 = C.muted
		label.Size = UDim2.new(1, 0, 0, 12)
		label.Position = UDim2.new(0, 0, 1, -16)
		label.Parent = b
		local r = { button = b, stroke = st, holder = holder, label = label, draw = draw, get = get, shown = nil }
		b.Activated:Connect(function()
			pcall(UIKit.sound, "click", b)
			toggle()
		end)
		table.insert(rows, r)
		return r
	end

	local TS = Takes.state
	local recRow = make(1, "Rec", "REC", function(h, c)
		dotIcon(h, ICON, if c == C.cyan then C.red else Color3.fromRGB(150, 60, 66))
	end, function()
		return TS.phase == "recording"
	end, function()
		Takes.toggleRec()
	end)
	recRow.onColor = C.red
	local playRow = make(2, "Play", "PLAY", function(h, c)
		playIcon(h, ICON, c)
	end, function()
		return TS.phase == "playing"
	end, function()
		Takes.togglePlay()
	end)
	local leadRow = make(3, "Lead", "LEAD", function(h, c)
		ShopIcons.draw("car", h, ICON, c)
	end, function()
		return TS.lead == true
	end, function()
		Takes.setLead(not TS.lead)
	end)
	local autoRow = make(4, "Auto", "AUTO", function(h, c)
		ShopIcons.draw("road", h, ICON, c)
	end, function()
		return AutoWeave.state.on == true
	end, function()
		AutoWeave.set(not AutoWeave.state.on)
	end)
	make(5, "Slow", "SLOW", function(h, c)
		ShopIcons.draw("clock", h, ICON, c)
	end, function()
		return TS.slow == true
	end, function()
		Takes.setSlow(not TS.slow)
	end)
	make(6, "Driver", "DRIVER", function(h, c)
		personIcon(h, ICON, c)
	end, function()
		return Core.state.driver == true
	end, function()
		Core.setDriver(not Core.state.driver)
	end)
	make(7, "Night", "NIGHT", function(h, c)
		ShopIcons.draw("moon", h, ICON, c)
	end, function()
		return player:GetAttribute("SettingNight") == true
	end, function()
		local sc = controllers.Settings
		if sc then
			sc.set("night", player:GetAttribute("SettingNight") ~= true)
		end
	end)
	make(8, "HideHud", "HIDE", function(h, c)
		ShopIcons.draw("eye", h, ICON, c)
	end, function()
		return hudHidden()
	end, function()
		local sc = controllers.Settings
		if sc then
			sc.set("hideHud", not hudHidden())
		end
	end)

	local shownByKey = true
	local function refresh()
		for _, r in rows do
			local on = r.get()
			if r.shown ~= on then
				r.shown = on
				r.holder:ClearAllChildren()
				local c = if on then C.cyan else C.muted
				r.draw(r.holder, c)
				local lit = r.onColor or C.cyan
				r.stroke.Color = if on then lit else C.hair
				r.label.TextColor3 = if on then lit else C.muted
			end
		end
		gui.Enabled = shownByKey and not hudHidden() and inWorld()
	end
	refresh()
	Core.changed.Event:Connect(refresh)
	Takes.changed.Event:Connect(refresh)
	AutoWeave.changed.Event:Connect(refresh)
	for _, attr in { "SettingHideHud", "ClientMode", "SettingNight" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == CC.PanelKey and not UserInputService:GetFocusedTextBox() then
			shownByKey = not shownByKey
			refresh()
		end
	end)
	-- REC / PLAY breathe while the car is being set up, LEAD while it looks for a spot ahead (recording
	-- off the Ring, or traffic in every lane), AUTO while it waits to drive (not at the wheel on your side
	-- of the Ring; not in a replay); REC's dot pulses while recording
	RunService.Heartbeat:Connect(function()
		local starting = TS.phase == "starting"
		local seeking = TS.phase == "recording" and TS.lead == true and not Takes.leadLive()
		local waiting = AutoWeave.waiting() and TS.phase ~= "playing"
		for r, on in { [recRow] = starting, [playRow] = starting, [leadRow] = seeking, [autoRow] = waiting } do
			if on then
				r.stroke.Color = C.silver
				r.stroke.Transparency = 0.5 + 0.5 * math.sin(os.clock() * 8)
			elseif r.stroke.Transparency ~= 0 then
				r.stroke.Transparency = 0
				r.stroke.Color = if r.shown then (r.onColor or C.cyan) else C.hair
			end
		end
		local dot = recRow.holder:FindFirstChild("Dot")
		if dot then
			dot.BackgroundTransparency = if TS.phase == "recording" then 0.35 - 0.35 * math.cos(os.clock() * 5) else 0
		end
	end)
	Panel.gui = gui
	Panel.refresh = refresh
	return Panel
end

return Panel
