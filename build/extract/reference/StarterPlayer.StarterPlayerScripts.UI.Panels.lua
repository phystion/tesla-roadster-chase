--!strict
-- Panels: the menu pop-ups opened from the title screen and the lobby HUD —
-- GARAGE (pick the red Range Rover or Jeep), GLAM PASS (a reward per level),
-- SHOP (makeup goodies for coins), RECORDS (your stats + leaderboards),
-- SETTINGS, INVITE (players in the server) and DAILY GIFT. One opens at a time.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = UIKit.Colors

local Panels = {}

local gui: ScreenGui
local root: Frame
local dimGui: ScreenGui -- the backdrop's own screen (see Init)
local phone = false
local current: string? = nil
local holder: Frame? = nil
local backdrop: Frame? = nil
local refreshers: { () -> () } = {}

local function profile()
	return Store.get("profile") or { coins = 0, level = 1, owned = {}, pass = {}, settings = {}, stats = {}, car = Config.DefaultCar, daily = {} }
end

function Panels:CloseAll()
	if holder then
		holder:Destroy()
		holder = nil
	end
	if backdrop then
		backdrop:Destroy()
		backdrop = nil
	end
	current = nil
	table.clear(refreshers)
	gui.Enabled = false
	dimGui.Enabled = false
end

-- a modal body with a title and an X; returns the content frame
local function modal(title: string, w: number, h: number): Frame
	Panels:CloseAll()
	gui.Enabled = true
	dimGui.Enabled = true
	local dim = UIKit.make("TextButton", { Name = "Backdrop", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(70, 20, 60), BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), Parent = dimGui })
	dim.Activated:Connect(function()
		Panels:CloseAll()
	end)
	backdrop = dim
	local body = UIKit.panel(root, { Name = "Panel", Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Radius = 30, ZIndex = 2 })
	holder = body.Parent :: Frame
	body.Active = true
	UIKit.text(body, { Text = title, TextSize = if phone then 22 else 30, Color = C.Pink, Stroke = C.White, StrokeThickness = 3, Position = UDim2.fromOffset(22, if phone then 8 else 14), Size = UDim2.new(1, -90, 0, if phone then 28 else 36) })
	UIKit.button(body, { Name = "Close", Style = "white", Icon = "close", TextSize = if phone then 18 else 21, Size = UDim2.fromOffset(if phone then 40 else 46, if phone then 40 else 46), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), OnClick = function()
		Panels:CloseAll()
	end })
	local content = UIKit.make("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(18, if phone then 44 else 62), Size = UDim2.new(1, -36, 1, if phone then -54 else -76), Parent = body })
	UIKit.popIn(holder)
	return content
end

local function scrolling(parent: Instance, horizontal: boolean?): ScrollingFrame
	local s = UIKit.make("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y,
		ScrollingDirection = if horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.PinkLight,
		Parent = parent,
	})
	return s
end

---------------------------------------------------------------------------
-- GARAGE
---------------------------------------------------------------------------
local function garage()
	local content = modal("GARAGE", if phone then 560 else 820, if phone then 330 else 480)
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 18), Parent = row })
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local cars = assets and assets:FindFirstChild("Cars")
	local buttons = {}
	for i, kind in Config.CarOrder do
		local def = Config.Cars[kind]
		local card = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(0.47, 0, 1, -6), LayoutOrder = i, Parent = row })
		UIKit.corner(card, 24)
		UIKit.stroke(card, C.RowStroke, 3)
		local vp = UIKit.make("ViewportFrame", { BackgroundColor3 = Color3.fromRGB(255, 236, 246), Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0.62, 0), Ambient = Color3.fromRGB(200, 190, 200), LightColor = Color3.fromRGB(255, 250, 245), LightDirection = Vector3.new(-1, -1.4, -0.6), Parent = card })
		UIKit.corner(vp, 18)
		local template = cars and cars:FindFirstChild(kind)
		if template then
			local m = (template :: Model):Clone()
			for _, d in m:GetDescendants() do
				if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("Constraint") then
					d:Destroy()
				end
			end
			m:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(200), 0))
			m.Parent = vp
			local cam = Instance.new("Camera")
			cam.FieldOfView = 34
			cam.CFrame = CFrame.lookAt(Vector3.new(-17, 9, -22), Vector3.new(0, 2.6, 0))
			cam.Parent = vp
			vp.CurrentCamera = cam
		end
		UIKit.text(card, { Text = def.displayName, TextSize = if phone then 18 else 26, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.64, 4), Size = UDim2.new(1, -20, 0, 30) })
		UIKit.text(card, { Text = if kind == "Jeep" then "open top - extra bumpy!" else "comfy ride - smooth roads", TextSize = if phone then 15 else 16, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.64, if phone then 30 else 36), Size = UDim2.new(1, -20, 0, 19) })
		local btn = UIKit.button(card, { Name = "Pick", Style = "pink", Text = "PICK", TextSize = if phone then 16 else 22, Size = UDim2.new(0.7, 0, 0, if phone then 34 else 46), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), OnClick = function()
			Net.send("CrewSetCar", kind)
		end })
		buttons[kind] = btn
	end
	local function refresh()
		local car = profile().car
		for kind, btn in buttons do
			local picked = car == kind
			UIKit.setButtonStyle(btn, if picked then "gold" else "pink")
			UIKit.setButtonText(btn, if picked then "YOUR CAR" else "PICK")
		end
	end
	table.insert(refreshers, refresh)
	refresh()
end

---------------------------------------------------------------------------
-- GLAM PASS
---------------------------------------------------------------------------
local function pass()
	local content = modal("GLAM PASS", if phone then 600 else 900, if phone then 320 else 440)
	local p = profile()
	UIKit.text(content, { Text = ("Level %d - %s. Every level unlocks a reward!"):format(p.level, p.title or ""), TextSize = if phone then 15 else 17, Font = UIKit.BodyFont, Color = C.TextSoft, Size = UDim2.new(1, 0, 0, 20) })
	local frame = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 1, -28), Parent = content })
	local list = scrolling(frame, true)
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local tiles = {}
	for level = 2, Config.PassMax do
		local reward = Config.Pass[level]
		if not reward then
			continue
		end
		local tile = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(0, if phone then 120 else 150, 1, -16), LayoutOrder = level, Parent = list })
		UIKit.corner(tile, 22)
		local st = UIKit.stroke(tile, C.RowStroke, 3)
		local lvl = UIKit.chip(tile, { Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Color = C.Lilac, StrokeColor = C.White, PadX = 10 })
		UIKit.text(lvl, { Text = "LVL " .. level, TextSize = 14, Color = C.White, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20) })
		local glyph = if reward.coins then "coin" else ((Config.ShopById[reward.item] or {}).glyph or "gift")
		local ic = UIKit.icon(tile, glyph, if phone then 44 else 60)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.42)
		local label = if reward.coins then ("%d coins"):format(reward.coins) else (Config.ShopById[reward.item] or {}).name or "Gift"
		UIKit.text(tile, { Text = label, TextSize = if phone then 15 else 18, Wrap = true, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.45, 0), Size = UDim2.new(1, -12, 0, 44) })
		local btn = UIKit.button(tile, { Name = "Claim", Style = "pink", Text = "CLAIM", TextSize = if phone then 14 else 17, Size = UDim2.new(1, -20, 0, if phone then 30 else 38), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), OnClick = function()
			Net.send("PassClaim", level)
		end })
		tiles[level] = { btn = btn, stroke = st }
	end
	local function refresh()
		local pr = profile()
		for level, t in tiles do
			local claimed = pr.pass and pr.pass[tostring(level)]
			local reached = pr.level >= level
			if claimed then
				UIKit.setButtonStyle(t.btn, "mute")
				UIKit.setButtonText(t.btn, "CLAIMED")
			elseif reached then
				UIKit.setButtonStyle(t.btn, "pink")
				UIKit.setButtonText(t.btn, "CLAIM")
			else
				UIKit.setButtonStyle(t.btn, "white")
				UIKit.setButtonText(t.btn, "LVL " .. level)
			end
			t.stroke.Color = if reached and not claimed then C.Pink else C.RowStroke
		end
	end
	table.insert(refreshers, refresh)
	refresh()
end

---------------------------------------------------------------------------
-- SHOP
---------------------------------------------------------------------------
local function shop()
	local content = modal("SHOP", if phone then 600 else 860, if phone then 330 else 480)
	local coins = UIKit.chip(content, { Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, Color = Color3.fromRGB(255, 248, 214), StrokeColor = C.Gold })
	UIKit.icon(coins, "coin", 18)
	local coinText = UIKit.text(coins, { Text = "", TextSize = 16, Color = C.GoldDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2 })
	local frame = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), Parent = content })
	local list = scrolling(frame)
	UIKit.make("UIGridLayout", { CellSize = UDim2.fromOffset(if phone then 172 else 190, if phone then 112 else 150), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local cards = {}
	for i, item in Config.Shop do
		local card = UIKit.make("Frame", { BackgroundColor3 = C.Row, LayoutOrder = i, Parent = list })
		UIKit.corner(card, 20)
		UIKit.stroke(card, C.RowStroke, 3)
		local ic = UIKit.icon(card, item.glyph, if phone then 30 else 42)
		ic.Position = UDim2.fromOffset(12, 10)
		UIKit.text(card, { Text = item.name, TextSize = if phone then 16 else 18, Wrap = true, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, if phone then 36 else 44) })
		local btn = UIKit.button(card, { Name = "Buy", Style = "pink", Text = tostring(item.price) .. " COINS", TextSize = if phone then 15 else 18, Size = UDim2.new(1, -20, 0, if phone then 32 else 42), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), OnClick = function()
			Net.send("ShopBuy", item.id)
		end })
		cards[item.id] = { btn = btn, item = item }
	end
	local function refresh()
		local pr = profile()
		coinText.Text = tostring(pr.coins) .. " COINS"
		for id, c in cards do
			local owned = pr.owned and pr.owned[id]
			if owned then
				UIKit.setButtonStyle(c.btn, "mute")
				UIKit.setButtonText(c.btn, "OWNED")
			else
				UIKit.setButtonStyle(c.btn, if pr.coins >= c.item.price then "pink" else "white")
				UIKit.setButtonText(c.btn, tostring(c.item.price) .. " COINS")
			end
		end
	end
	table.insert(refreshers, refresh)
	refresh()
end

---------------------------------------------------------------------------
-- RECORDS
---------------------------------------------------------------------------
local function records()
	local content = modal("RECORDS", if phone then 620 else 900, if phone then 330 else 480)
	local mine = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(0.34, -8, 1, 0), Parent = content })
	UIKit.corner(mine, 20)
	UIKit.stroke(mine, C.RowStroke, 3)
	UIKit.text(mine, { Text = "ME", TextSize = 20, Color = C.Pink, Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(100, 24) })
	local statsText = UIKit.text(mine, { Text = "", TextSize = if phone then 15 else 17, Font = UIKit.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 1, -46) })
	local boards = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0.34, 8, 0, 0), Size = UDim2.new(0.66, -8, 1, 0), Parent = content })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), Parent = boards })
	local cols = {}
	for i, key in { "Stars", "Speed" } do
		local col = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(0.5, -5, 1, 0), LayoutOrder = i, Parent = boards })
		UIKit.corner(col, 20)
		UIKit.stroke(col, C.RowStroke, 3)
		local title = UIKit.text(col, { Text = if key == "Stars" then "TOP STARS" else "FIRST TO STOPS", TextSize = if phone then 15 else 18, Color = C.Pink, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 22) })
		local body = UIKit.text(col, { Text = "loading...", TextSize = if phone then 14 else 16, Font = UIKit.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 36), Size = UDim2.new(1, -28, 1, -44), RichText = true })
		body.RichText = true
		cols[key] = { title = title, body = body }
	end
	local function refreshMine()
		local s = profile().stats or {}
		statsText.Text = ("Rides: %d\nStars earned: %d\nFirst places: %d\nShow wins: %d\nBest look: %.1f stars\nLooks made: %d"):format(s.Rides or 0, s.Stars or 0, s.FirstPlaces or 0, s.ShowWins or 0, s.BestStars or 0, s.Looks or 0)
	end
	table.insert(refreshers, refreshMine)
	refreshMine()
	task.spawn(function()
		local data = Net.invoke("GetLeaderboards")
		if not data or not holder then
			return
		end
		for key, col in cols do
			local rows = data.boards and data.boards[key] or {}
			local lines = {}
			for i, r in rows do
				if i > 8 then
					break
				end
				table.insert(lines, ("<b>#%d</b> %s  -  %d"):format(r.rank, r.name, r.value))
			end
			col.body.Text = if #lines > 0 then table.concat(lines, "\n") else "Be the first!"
		end
	end)
end

---------------------------------------------------------------------------
-- SETTINGS
---------------------------------------------------------------------------
local function settingsPanel()
	local content = modal("SETTINGS", if phone then 460 else 560, if phone then 320 else 430)
	local s = profile().settings or {}
	local list = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	UIKit.make("UIListLayout", { Padding = UDim.new(0, if phone then 8 else 14), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	UIKit.slider(list, { Label = "Music", Value = s.Music or 0.6, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 1, OnChanged = function(v)
		Net.send("SettingSet", "Music", v)
	end })
	UIKit.slider(list, { Label = "Sounds", Value = s.Sfx or 0.8, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2, OnChanged = function(v)
		Net.send("SettingSet", "Sfx", v)
	end })
	local function toggleRow(order: number, label: string, key: string, value: boolean, invert: boolean)
		local row = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = order, Parent = list })
		UIKit.text(row, { Text = label, TextSize = 18, Size = UDim2.new(1, -70, 1, 0) })
		UIKit.toggle(row, { Value = if invert then not value else value, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), OnChanged = function(on)
			Net.send("SettingSet", key, if invert then not on else on)
		end })
	end
	toggleRow(3, "Gentle bumps (steadier brush)", "Bumps", s.Bumps ~= false, true)
	toggleRow(4, "Tips and hints", "Hints", s.Hints ~= false, false)
	local replay = UIKit.button(list, { Name = "Replay", Style = "cyan", Text = "PLAY THE TUTORIAL AGAIN", TextSize = if phone then 16 else 18, Size = UDim2.new(1, 0, 0, if phone then 42 else 48), OnClick = function()
		Net.send("TutorialStep", "replay")
		Panels:CloseAll()
	end })
	replay.LayoutOrder = 5
end

---------------------------------------------------------------------------
-- INVITE
---------------------------------------------------------------------------
local function invite()
	local content = modal("INVITE A FRIEND", if phone then 520 else 640, if phone then 320 else 470)
	local frame = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = content })
	local list = scrolling(frame)
	UIKit.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local empty = UIKit.text(frame, { Text = "Loading friends in this lobby...", TextSize = 16, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 30) })
	task.spawn(function()
		local players = Net.invoke("GetLobbyPlayers") or {}
		if not holder then
			return
		end
		empty.Text = if #players == 0 then "Nobody else is here yet - try FIND A FRIEND!" else ""
		for i, info in players do
			local row = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(1, -10, 0, if phone then 50 else 62), LayoutOrder = i, Parent = list })
			UIKit.corner(row, 16)
			UIKit.stroke(row, C.RowStroke, 2)
			local av = UIKit.make("ImageLabel", { BackgroundColor3 = Color3.fromRGB(255, 220, 236), Size = UDim2.fromOffset(if phone then 38 else 48, if phone then 38 else 48), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
			UIKit.corner(av, 999)
			task.spawn(function()
				local ok, img = pcall(function()
					return Players:GetUserThumbnailAsync(info.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				end)
				if ok then
					av.Image = img
				end
			end)
			local x = if phone then 54 else 66
			UIKit.text(row, { Text = info.name, TextSize = if phone then 16 else 19, Position = UDim2.fromOffset(x, if phone then 4 else 8), Size = UDim2.new(1, -x - 140, 0, 22) })
			local status = if info.busy then "on a ride" elseif info.hasCrew then "has a crew" elseif info.searching then "looking for a friend!" else ("LVL %d - %s"):format(info.level, info.title)
			local statusLabel = UIKit.text(row, { Text = status, TextSize = if phone then 13 else 15, Font = UIKit.BodyFont, Color = C.TextSoft, Position = UDim2.fromOffset(x, if phone then 26 else 34), Size = UDim2.new(1, -x - 120, 0, 18) })
			statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local can = not info.busy and not info.hasCrew
			local btn = UIKit.button(row, { Name = "Invite", Style = if can then "pink" else "mute", Text = "INVITE", TextSize = if phone then 14 else 17, Size = UDim2.fromOffset(if phone then 100 else 120, if phone then 34 else 42), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), OnClick = function()
				if can then
					Net.send("CrewInvite", info.userId)
				end
			end })
			btn.Active = can
		end
	end)
end

---------------------------------------------------------------------------
-- DAILY (phone layout; PC shows the card on the title screen)
---------------------------------------------------------------------------
local function daily()
	local content = modal("DAILY GIFT", 420, 300)
	local pips = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = content })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), Parent = pips })
	local pipFrames = {}
	for i, gift in Config.DailyGift do
		local pip = UIKit.make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 220, 236), Size = UDim2.fromOffset(44, 40), LayoutOrder = i, Parent = pips })
		UIKit.corner(pip, 10)
		UIKit.text(pip, { Text = tostring(gift.coins), TextSize = 14, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
		pipFrames[i] = pip
	end
	local text = UIKit.text(content, { Text = "", TextSize = 16, Font = UIKit.BodyFont, Wrap = true, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 50) })
	local btn = UIKit.button(content, { Name = "Claim", Style = "pink", Text = "CLAIM", TextSize = 22, Size = UDim2.new(0.7, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), OnClick = function()
		Net.send("DailyClaim")
	end })
	local function refresh()
		local d = profile().daily or {}
		for i, pip in pipFrames do
			pip.BackgroundColor3 = if i <= (d.day or 0) then C.Pink else Color3.fromRGB(255, 220, 236)
		end
		local now = d.now or os.time()
		local ready = (d.last or 0) == 0 or now - (d.last or 0) >= Config.DailySeconds
		local nextDay = if (d.last or 0) == 0 or now - (d.last or 0) > Config.DailyStreakBreak or (d.day or 0) >= #Config.DailyGift then 1 else (d.day or 0) + 1
		text.Text = if ready then ("Day %d: %d coins waiting for you!"):format(nextDay, Config.DailyGift[nextDay].coins) else "Come back tomorrow!"
		UIKit.setButtonStyle(btn, if ready then "pink" else "mute")
		UIKit.setButtonText(btn, if ready then "CLAIM" else "CLAIMED")
	end
	table.insert(refreshers, refresh)
	refresh()
end

local BUILD: { [string]: () -> () } = {
	Garage = garage,
	Pass = pass,
	Shop = shop,
	Records = records,
	Settings = settingsPanel,
	Invite = invite,
	Daily = daily,
}

function Panels:Open(name: string)
	local fn = BUILD[name]
	if fn then
		fn()
		current = name
	end
end

function Panels:Current(): string?
	return current
end

function Panels:Init()
	gui, _, root = UIKit.screen("Panels", 30, function(isPhone)
		phone = isPhone
		if current then
			local name = current
			Panels:Open(name)
		end
	end)
	gui.Enabled = false
	-- the backdrop dims the whole display from its own screen, just under the panels:
	-- the panels' screen stops at the safe area, so on phones a backdrop in it would
	-- leave the notch strips and the top bar undimmed
	dimGui = UIKit.make("ScreenGui", { Name = "PanelsDim", ResetOnSpawn = false, DisplayOrder = 29, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
end

function Panels:Start()
	Store.observe("profile", function()
		for _, fn in refreshers do
			task.spawn(fn)
		end
	end)
end

return Panels
