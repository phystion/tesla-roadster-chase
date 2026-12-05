--!strict
-- TitleScreen: the main menu over the Glam Station (Claude Design boards "Title"
-- and "TitlePhone"). PLAY drops you into the lobby; GARAGE, GLAM PASS, SHOP,
-- RECORDS, SETTINGS open their panels; YOUR CREW shows the driver + glam artist
-- seats with INVITE, SWAP, READY and FIND A FRIEND; the daily gift sits top right.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)
local Panels = require(script.Parent.Panels)

local player = Players.LocalPlayer
local C = UIKit.Colors

local TitleScreen = {}

local gui: ScreenGui
local root: Frame
local phone = false
local els: { [string]: any } = {}
local thumbs: { [number]: string } = {}

local function headshot(userId: number): string
	if userId <= 0 then
		return ""
	end
	if thumbs[userId] then
		return thumbs[userId]
	end
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	thumbs[userId] = if ok then img else ""
	return thumbs[userId]
end

local function avatarCircle(parent: Instance, size: number, pos: UDim2, anchor: Vector2?): (Frame, ImageLabel, TextLabel)
	local ring = UIKit.make("Frame", { Name = "Avatar", BackgroundColor3 = Color3.fromRGB(255, 214, 234), Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor or Vector2.zero, Parent = parent })
	UIKit.corner(ring, 999)
	UIKit.stroke(ring, C.White, 4)
	local img = UIKit.make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = "", Parent = ring })
	UIKit.corner(img, 999)
	local glyph = UIKit.text(ring, { Text = "", TextSize = size * 0.45, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Font = Enum.Font.GothamBold })
	return ring, img, glyph
end

local function logo(parent: Instance, x: number, y: number, s: number)
	local holder = UIKit.make("Frame", { Name = "Logo", BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(400 * s, 200 * s), Parent = parent })
	local lines = {
		{ text = "DIVA", size = 96, color = C.Pink, y = 0 },
		{ text = "ROADTRIP", size = 54, color = Color3.fromRGB(255, 120, 190), y = 84 },
		{ text = "MAKEOVER!", size = 54, color = C.Lilac, y = 134 },
	}
	for i, l in lines do
		local t = UIKit.text(holder, {
			Name = "Line" .. i,
			Text = l.text,
			TextSize = l.size * s,
			Color = l.color,
			Stroke = C.White,
			StrokeThickness = 7 * s,
			Position = UDim2.fromOffset(0, l.y * s),
			Size = UDim2.fromOffset(420 * s, l.size * s),
			Rotation = -3,
		})
		t.Rotation = -3
		local shadow = UIKit.textStroke(t, Color3.fromRGB(184, 22, 106), 2)
		shadow.Enabled = false
	end
	local star = UIKit.icon(holder, "sparkle", 46 * s)
	star.Position = UDim2.fromOffset(300 * s, 6 * s)
	local star2 = UIKit.icon(holder, "star", 34 * s)
	star2.Position = UDim2.fromOffset(345 * s, 120 * s)
	return holder
end

local function seatCard(parent: Instance, name: string, role: string, pos: UDim2, size: Vector2)
	local dashed = role == "GLAM ARTIST"
	local body = UIKit.make("Frame", { Name = name, BackgroundColor3 = if dashed then Color3.fromRGB(250, 246, 255) else Color3.fromRGB(255, 236, 246), Position = pos, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	UIKit.corner(body, 22)
	UIKit.stroke(body, if dashed then C.Lilac else C.PinkLight, 3)
	local tag = UIKit.chip(body, { Name = "Tag", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Color = if dashed then C.Lilac else C.Pink, StrokeColor = C.White, StrokeThickness = 2, PadX = 10, Position = UDim2.fromOffset(if phone then 10 else 12, 9) })
	UIKit.text(tag, { Text = role, TextSize = 14, Font = UIKit.BodyFont, Color = C.White, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20) })
	local av = math.floor(size.Y * 0.42)
	local ring, img, glyph = avatarCircle(body, av, UDim2.new(0.5, 0, 0, if phone then 30 else 40), Vector2.new(0.5, 0))
	local nameLabel = UIKit.text(body, { Text = "", TextSize = if phone then 17 else 23, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, (if phone then 30 else 40) + av + 4), Size = UDim2.new(1, -16, 0, if phone then 21 else 27) })
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local sub = UIKit.text(body, { Text = "", TextSize = 14, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Wrap = true, YAlign = Enum.TextYAlignment.Top, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, (if phone then 30 else 40) + av + (if phone then 26 else 33)), Size = UDim2.new(1, -16, 0, if phone then 30 else 36) })
	local invite = UIKit.button(body, { Name = "Invite", Style = "pink", Text = "INVITE", TextSize = if phone then 16 else 21, Size = UDim2.fromOffset(if phone then 110 else 140, if phone then 38 else 48), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, (if phone then 30 else 40) + av + 2), OnClick = function()
		Panels:Open("Invite")
	end })
	local readyTick = UIKit.text(body, { Name = "Ready", Text = "READY", TextSize = 14, Color = Color3.fromRGB(46, 170, 110), XAlign = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 15), Size = UDim2.fromOffset(64, 18) })
	if phone then
		-- phones: a green pill on the bottom of the photo (the corner is the role tag's)
		readyTick.TextColor3 = C.White
		readyTick.BackgroundTransparency = 0
		readyTick.BackgroundColor3 = Color3.fromRGB(46, 170, 110)
		readyTick.TextXAlignment = Enum.TextXAlignment.Center
		readyTick.AnchorPoint = Vector2.new(0.5, 0.5)
		readyTick.Position = UDim2.new(0.5, 0, 0, 30 + av - 2)
		readyTick.Size = UDim2.fromOffset(64, 21)
		readyTick.ZIndex = 4
		UIKit.corner(readyTick, 999)
		UIKit.stroke(readyTick, C.White, 2)
	end
	readyTick.Visible = false
	return { body = body, ring = ring, img = img, glyph = glyph, name = nameLabel, sub = sub, invite = invite, tick = readyTick }
end

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = {}
	local s = if phone then 0.55 else 1

	-- left column
	logo(root, if phone then 14 else 30, if phone then 8 else 40, if phone then 0.42 else 0.78)
	local colX = if phone then 12 else 30
	local colW = if phone then 250 else 380
	local y = if phone then 104 else 252
	if not phone then
		local tag = UIKit.chip(root, { Name = "Tagline", Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(colX, y) })
		UIKit.text(tag, { Text = Config.Tagline, TextSize = 16, Font = UIKit.BodyFont, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22) })
		y += 46
	end
	UIKit.button(root, { Name = "Play", Style = "pink", Text = "PLAY", Icon = "play", TextSize = if phone then 32 else 46, Size = UDim2.fromOffset(colW, if phone then 56 else 80), Position = UDim2.fromOffset(colX, y), Radius = if phone then 18 else 26, Depth = 7, OnClick = function()
		Store.set("titleOpen", false)
	end })
	y += if phone then 66 else 96
	if phone then
		els.garage = UIKit.button(root, { Name = "Garage", Style = "cyan", Text = "GARAGE", TextSize = 17, Size = UDim2.fromOffset(120, 44), Position = UDim2.fromOffset(colX, y), Radius = 15, OnClick = function()
			Panels:Open("Garage")
		end })
		els.pass = UIKit.button(root, { Name = "Pass", Style = "lilac", Text = "PASS", TextSize = 17, Size = UDim2.fromOffset(120, 44), Position = UDim2.fromOffset(colX + 130, y), Radius = 15, OnClick = function()
			Panels:Open("Pass")
		end })
		y += 52
		for i, spec in { { "Shop", "bag" }, { "Records", "trophy" }, { "Settings", "gear" } } do
			UIKit.button(root, { Name = spec[1], Style = "white", Text = string.upper(spec[1]), TextSize = 14, Size = UDim2.fromOffset(76, 44), Position = UDim2.fromOffset(colX + (i - 1) * 87, y), Radius = 15, OnClick = function()
				Panels:Open(spec[1])
			end })
		end
		y += 52
	else
		els.garage = UIKit.button(root, { Name = "Garage", Style = "cyan", Text = "GARAGE", TextSize = 24, Size = UDim2.fromOffset(colW, 56), Position = UDim2.fromOffset(colX, y), Radius = 20, OnClick = function()
			Panels:Open("Garage")
		end })
		local carChip = UIKit.chip(els.garage, { Name = "CarChip", Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), ZIndex = 3 })
		els.carText = UIKit.text(carChip, { Text = "", TextSize = 15, Font = UIKit.BodyFont, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20), ZIndex = 3 })
		y += 70
		els.pass = UIKit.button(root, { Name = "Pass", Style = "lilac", Text = "GLAM PASS", TextSize = 24, Size = UDim2.fromOffset(colW, 56), Position = UDim2.fromOffset(colX, y), Radius = 20, OnClick = function()
			Panels:Open("Pass")
		end })
		local pbar = UIKit.make("Frame", { BackgroundColor3 = Color3.fromRGB(240, 230, 255), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0), Size = UDim2.fromOffset(110, 12), ZIndex = 3, Parent = els.pass })
		UIKit.corner(pbar, 999)
		local pfill = UIKit.make("Frame", { BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0.3, 1), ZIndex = 3, Parent = pbar })
		UIKit.corner(pfill, 999)
		els.passFill = pfill
		local lvl = UIKit.make("Frame", { BackgroundColor3 = C.White, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(40, 40), ZIndex = 3, Parent = els.pass })
		UIKit.corner(lvl, 999)
		els.passLevel = UIKit.text(lvl, { Text = "1", TextSize = 20, Color = C.LilacDark, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		-- the label sits on the left so the car chip / pass bar on the right never cover it
		for _, b in { els.garage, els.pass } do
			local row = b:FindFirstChild("Face") and b.Face:FindFirstChild("Row")
			local layout = row and row:FindFirstChildOfClass("UIListLayout")
			if layout then
				layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
				UIKit.make("UIPadding", { PaddingLeft = UDim.new(0, 22), Parent = row })
			end
		end
		y += 70
		for i, name in { "Shop", "Records", "Settings" } do
			UIKit.button(root, { Name = name, Style = "white", Text = string.upper(name), TextSize = 19, Size = UDim2.fromOffset(118, 56), Position = UDim2.fromOffset(colX + (i - 1) * 131, y), Radius = 18, OnClick = function()
				Panels:Open(name)
			end })
		end
		y += 76
	end

	-- player card
	local cardH = if phone then 58 else 92
	local card = UIKit.panel(root, { Name = "PlayerCard", Size = UDim2.fromOffset(colW, cardH), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, colX, 1, if phone then -8 else -16), Radius = 22, Depth = 5 })
	local _, img = avatarCircle(card, cardH - 18, UDim2.fromOffset(10, 9))
	task.spawn(function()
		img.Image = headshot(player.UserId)
	end)
	els.pName = UIKit.text(card, { Text = string.upper(player.DisplayName), TextSize = if phone then 17 else 23, Position = UDim2.fromOffset(cardH + 2, if phone then 7 else 13), Size = UDim2.new(1, -cardH - 100, 0, if phone then 20 else 27) })
	els.pName.TextTruncate = Enum.TextTruncate.AtEnd
	els.pLevel = UIKit.text(card, { Text = "", TextSize = if phone then 14 else 15, Font = UIKit.BodyFont, Color = C.PinkDark, Position = UDim2.fromOffset(cardH + 2, if phone then 28 else 42), Size = UDim2.new(1, -cardH - 100, 0, 17) })
	els.pLevel.TextTruncate = Enum.TextTruncate.AtEnd
	local xpBar = UIKit.make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 220, 236), Position = UDim2.fromOffset(cardH + 2, if phone then 46 else 66), Size = UDim2.new(1, -cardH - 100, 0, if phone then 6 else 9), Parent = card })
	UIKit.corner(xpBar, 999)
	local xpFill = UIKit.make("Frame", { BackgroundColor3 = C.White, Size = UDim2.fromScale(0, 1), Parent = xpBar })
	UIKit.corner(xpFill, 999)
	UIKit.gradient(xpFill, C.PinkLight, C.Pink, C.PinkDark)
	els.xpFill = xpFill
	local coins = UIKit.chip(card, { Name = "Coins", Size = UDim2.fromOffset(0, if phone then 30 else 38), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Color = Color3.fromRGB(255, 248, 214), StrokeColor = C.Gold })
	UIKit.icon(coins, "coin", if phone then 16 else 20)
	els.coins = UIKit.text(coins, { Text = "0", TextSize = if phone then 15 else 19, Color = C.GoldDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 2 })

	-- crew panel
	-- phones: the READY line sits under the buttons, so the panel is a little taller
	local crewW, crewH = if phone then 380 else 560, if phone then 264 else 400
	local crewX = if phone then 50 else 90
	local crew = UIKit.panel(root, { Name = "Crew", Size = UDim2.fromOffset(crewW, crewH), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, crewX, 0, 30), Radius = 30 })
	UIKit.text(crew, { Text = "YOUR CREW", TextSize = if phone then 18 else 24, Color = C.Pink, Stroke = C.White, Position = UDim2.fromOffset(20, if phone then 7 else 13), Size = UDim2.fromOffset(200, if phone then 24 else 28) })
	if not phone then
		els.crewHint = UIKit.text(crew, { Text = "2 friends per car", TextSize = 15, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 17), Size = UDim2.fromOffset(200, 20) })
	end
	local slotW, slotH = if phone then 160 else 236, if phone then 150 else 240
	local slotY = if phone then 34 else 50
	els.driver = seatCard(crew, "DriverSlot", "DRIVER", UDim2.fromOffset(if phone then 16 else 22, slotY), Vector2.new(slotW, slotH))
	els.artist = seatCard(crew, "ArtistSlot", "GLAM ARTIST", UDim2.new(1, if phone then -16 - slotW else -22 - slotW, 0, slotY), Vector2.new(slotW, slotH))
	els.swap = UIKit.button(crew, { Name = "Swap", Style = "cyan", Icon = "swap", TextSize = if phone then 14 else 16, Size = UDim2.fromOffset(if phone then 48 else 62, if phone then 40 else 50), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, slotY + slotH / 2), ZIndex = 4, OnClick = function()
		Net.send("CrewSwap")
	end })
	local btnY = slotY + slotH + (if phone then 10 else 18)
	local btnW = (crewW - (if phone then 44 else 60)) / 2
	els.ready = UIKit.button(crew, { Name = "Ready", Style = "mute", Text = "READY!", TextSize = if phone then 19 else 26, Size = UDim2.fromOffset(btnW, if phone then 44 else 60), Position = UDim2.fromOffset(if phone then 16 else 22, btnY), Radius = 20, OnClick = function()
		local snap = Store.get("crew")
		if not snap then
			return
		end
		local mine = if snap.mySeat == "Driver" then snap.readyDriver else snap.readyArtist
		Net.send("CrewReady", not mine)
	end })
	if phone then
		-- too small to read inside the button on a phone: the line goes under it
		els.readySub = UIKit.text(crew, { Text = "", TextSize = 14, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(16, btnY + 45), Size = UDim2.fromOffset(btnW, 17), ZIndex = 3 })
	else
		els.readySub = UIKit.text(els.ready, { Text = "", TextSize = 13, Font = UIKit.BodyFont, Color = C.White, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, 0, 0, 14), ZIndex = 3 })
	end
	els.find = UIKit.button(crew, { Name = "Find", Style = "cyan", Text = "FIND A FRIEND", TextSize = if phone then 17 else 23, Size = UDim2.fromOffset(btnW, if phone then 44 else 60), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if phone then -16 else -22, 0, btnY), Radius = 20, OnClick = function()
		local snap = Store.get("crew")
		Net.send("CrewFind", not (snap and snap.searching))
	end })
	local badge = UIKit.make("Frame", { BackgroundColor3 = C.Gold, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(if phone then 24 else 30, if phone then 24 else 30), ZIndex = 5, Parent = els.find })
	UIKit.corner(badge, 999)
	UIKit.stroke(badge, C.White, 2)
	els.badge = badge
	els.badgeText = UIKit.text(badge, { Text = "0", TextSize = if phone then 13 else 15, Color = C.GoldDark, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	els.leave = UIKit.button(crew, { Name = "Leave", Style = "white", Text = "LEAVE", TextSize = if phone then 14 else 15, Size = UDim2.fromOffset(if phone then 76 else 90, if phone then 28 else 32), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, if phone then 4 else 10), ZIndex = 4, OnClick = function()
		Net.send("CrewLeave")
	end })
	els.queue = UIKit.chip(root, { Name = "Queue", Size = UDim2.fromOffset(0, if phone then 32 else 42), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, crewX, 0, 30 + crewH + (if phone then 10 else 14)), Color = C.Pink, StrokeColor = C.White })
	UIKit.icon(els.queue, "flag", if phone then 16 else 20)
	els.queueText = UIKit.text(els.queue, { Text = "", TextSize = if phone then 15 else 19, Color = C.White, Stroke = C.PinkDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 2 })

	-- daily gift + lobby count (right)
	if phone then
		els.daily = UIKit.button(root, { Name = "Daily", Style = "white", Text = "DAILY GIFT", TextSize = 16, Size = UDim2.fromOffset(150, 42), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 8), OnClick = function()
			Panels:Open("Daily")
		end })
	else
		local daily = UIKit.panel(root, { Name = "DailyCard", Size = UDim2.fromOffset(212, 214), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 30), Radius = 24 })
		UIKit.text(daily, { Text = "DAILY GIFT", TextSize = 22, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(180, 24) })
		local pips = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 46), Size = UDim2.new(1, -32, 0, 22), Parent = daily })
		UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), Parent = pips })
		els.pips = {}
		for i = 1, #Config.DailyGift do
			local pip = UIKit.make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 220, 236), Size = UDim2.fromOffset(22, 22), LayoutOrder = i, Parent = pips })
			UIKit.corner(pip, 7)
			els.pips[i] = pip
		end
		els.dailyText = UIKit.text(daily, { Text = "", TextSize = 15, Font = UIKit.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(16, 78), Size = UDim2.new(1, -32, 0, 50) })
		els.claim = UIKit.button(daily, { Name = "Claim", Style = "pink", Text = "CLAIM", TextSize = 22, Size = UDim2.new(1, -32, 0, 46), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), OnClick = function()
			Net.send("DailyClaim")
		end })
		els.lobbyCount = UIKit.chip(root, { Name = "LobbyCount", Size = UDim2.fromOffset(212, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 268), StrokeColor = C.CyanLight })
		els.lobbyText = UIKit.text(els.lobbyCount, { Text = "", TextSize = 15, Font = UIKit.BodyFont, Color = C.CyanDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 20) })
	end
	TitleScreen:Refresh()
end

local function fillSeat(seat, info, ready: boolean, isMe: boolean, emptyText: string)
	if info then
		seat.name.Text = string.upper(info.name)
		seat.sub.Text = if info.ai then "AI friend" else ("LVL %d"):format(info.level or 1)
		seat.sub.Visible = true
		seat.invite.Visible = false
		seat.ring.Visible = true
		seat.tick.Visible = ready
		if info.ai or info.userId <= 0 then
			seat.img.Image = ""
			seat.glyph.Text = string.upper(string.sub(info.name or "?", 1, 1))
		else
			seat.glyph.Text = ""
			local id = info.userId
			task.spawn(function()
				seat.img.Image = headshot(id)
			end)
		end
	else
		seat.name.Text = ""
		seat.sub.Text = emptyText
		seat.sub.Visible = false -- the INVITE button sits where this line would be
		seat.invite.Visible = true
		seat.ring.Visible = false
		seat.tick.Visible = false
	end
	if isMe and info then
		seat.name.Text ..= " (YOU)"
	end
end

function TitleScreen:Refresh()
	if not els.driver then
		return
	end
	local profile = Store.get("profile")
	if profile then
		els.pLevel.Text = if phone then ("LVL %d"):format(profile.level) else ("LVL %d  -  %s"):format(profile.level, profile.title)
		els.xpFill.Size = UDim2.fromScale(math.clamp(profile.xpInto / math.max(1, profile.xpNeed), 0, 1), 1)
		els.coins.Text = tostring(profile.coins) .. " COINS"
		if els.carText then
			local car = Config.Cars[profile.car]
			els.carText.Text = car and car.displayName or "Red Range Rover"
		end
		if els.passFill then
			els.passFill.Size = UDim2.fromScale(math.clamp(profile.xpInto / math.max(1, profile.xpNeed), 0.05, 1), 1)
			els.passLevel.Text = tostring(profile.level)
		end
		if els.pips then
			local d = profile.daily or {}
			for i, pip in els.pips do
				pip.BackgroundColor3 = if i <= (d.day or 0) then C.Pink else Color3.fromRGB(255, 220, 236)
			end
			local now = d.now or os.time()
			local ready = (d.last or 0) == 0 or now - (d.last or 0) >= Config.DailySeconds
			local nextDay = if (d.last or 0) == 0 or now - (d.last or 0) > Config.DailyStreakBreak or (d.day or 0) >= #Config.DailyGift then 1 else (d.day or 0) + 1
			local gift = Config.DailyGift[nextDay]
			local extra = if gift.item and Config.ShopById[gift.item] then " + " .. Config.ShopById[gift.item].name else ""
			els.dailyText.Text = if ready then ("Day %d: %d coins%s"):format(nextDay, gift.coins, extra) else "Come back tomorrow for Day " .. nextDay .. "!"
			UIKit.setButtonStyle(els.claim, if ready then "pink" else "mute")
			UIKit.setButtonText(els.claim, if ready then "CLAIM" else "CLAIMED")
		end
	end
	local crew = Store.get("crew")
	local lobby = Store.get("lobby")
	if crew then
		fillSeat(els.driver, crew.driver, crew.readyDriver, crew.mySeat == "Driver", "picks the stops + music")
		fillSeat(els.artist, crew.artist, crew.readyArtist, crew.mySeat == "Artist", "does the makeup on the way")
		if crew.driver and not phone then
			els.driver.sub.Text = ("LVL %d - picks the stops + music"):format(crew.driver.level or 1)
		end
		if crew.artist and not phone then
			els.artist.sub.Text = (if crew.artist.ai then "AI friend" else ("LVL %d"):format(crew.artist.level or 1)) .. " - does the makeup"
		end
		local full = crew.driver ~= nil and crew.artist ~= nil
		local mine = if crew.mySeat == "Driver" then crew.readyDriver else crew.readyArtist
		els.swap.Visible = full
		els.leave.Visible = full
		if els.crewHint then
			els.crewHint.Visible = not full
		end
		if not full then
			UIKit.setButtonStyle(els.ready, "mute")
			UIKit.setButtonText(els.ready, "READY!")
			els.readySub.Text = "needs a friend first"
		elseif mine then
			UIKit.setButtonStyle(els.ready, "gold")
			UIKit.setButtonText(els.ready, "READY")
			els.readySub.Text = if crew.queued then "waiting for the ride" else "waiting for your friend"
		else
			UIKit.setButtonStyle(els.ready, "pink")
			UIKit.setButtonText(els.ready, "READY!")
			els.readySub.Text = "tap when you're set"
		end
		UIKit.setButtonText(els.find, if crew.searching then "SEARCHING..." else "FIND A FRIEND")
		UIKit.setButtonStyle(els.find, if crew.searching then "lilac" else "cyan")
		els.find.Visible = not full
	end
	if lobby then
		els.badgeText.Text = tostring(lobby.searching or 0)
		els.badge.Visible = (lobby.searching or 0) > 0
		if els.lobbyText then
			els.lobbyText.Text = ("%d friends in the lobby"):format(math.max(0, (lobby.players or 1) - 1))
		end
	end
	TitleScreen:RefreshQueue()
end

function TitleScreen:RefreshQueue()
	if not els.queue then
		return
	end
	local lobby = Store.get("lobby")
	local crew = Store.get("crew")
	local now = workspace:GetServerTimeNow()
	local text = nil
	if lobby and lobby.riding then
		local left = (lobby.rideEndsAt or now) - now
		text = if left > 0 then ("A ride is on the road (%d:%02d) - next one soon!"):format(left // 60, math.floor(left % 60)) else "The show is on - next ride soon!"
	elseif lobby and lobby.countdown then
		local left = math.max(0, math.ceil(lobby.countdown - now))
		local n = lobby.queued or 0
		text = ("Ride starts in %d!  %d %s ready"):format(left, n, if n == 1 then "crew" else "crews")
	elseif crew and crew.searching then
		text = "Looking for a friend..."
	end
	els.queue.Visible = text ~= nil
	els.queueText.Text = text or ""
end

function TitleScreen:Open()
	gui.Enabled = true
	TitleScreen:Refresh()
end

function TitleScreen:Close()
	gui.Enabled = false
	Panels:CloseAll()
end

function TitleScreen:Init()
	gui, _, root = UIKit.screen("TitleScreen", 10, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
end

function TitleScreen:Start()
	for _, key in { "profile", "crew", "lobby" } do
		Store.observe(key, function()
			TitleScreen:Refresh()
		end)
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gui.Enabled then
				TitleScreen:RefreshQueue()
			end
		end
	end)
end

return TitleScreen
