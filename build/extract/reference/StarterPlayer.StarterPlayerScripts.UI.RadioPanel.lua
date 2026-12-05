--!strict
-- RadioPanel: the driver's radio (part of DriveHud). On PC a card with the
-- station, the song, prev/play/skip and SONG (pick what plays next); on phones
-- a small pill that drops the same controls down under it (the STOPS list uses
-- the same spot, so opening one closes the other). Everything goes to
-- RadioService; the car's attributes say what is playing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)

local UIKit = require(script.Parent.UIKit)

local C = UIKit.Colors

local RadioPanel = {}

local els: { [string]: any } = {}
local phone = false
local lastStation = 1

-- phones: the dropdown spot under the STOPS / Radio pills (DriveHud's stops list uses it too)
local DROP_POS = UDim2.fromOffset(10, 112)
local DROP_H = 174

RadioPanel.onOpen = nil :: (() -> ())? -- DriveHud closes its STOPS list when the radio opens

local function currentStation(car: Model?): number
	return if car and car:GetAttribute("RadioOn") then (car:GetAttribute("RadioStation") or 1) else 0
end

local function togglePicker(on: boolean?)
	local picker = els.picker
	if not picker then
		return
	end
	local want = if on == nil then not picker.Visible else on
	picker.Visible = want
	if want then
		UIKit.popIn(picker)
	end
	if phone and els.card then
		-- the picker drops into the card's spot; closing it brings the card back
		els.card.Visible = not want and els.cardWanted == true
	end
end

local function buildPicker(parent: Instance)
	local w, h = if phone then 300 else 360, if phone then DROP_H else 420
	local body = UIKit.panel(parent, {
		Name = "SongPicker",
		Size = UDim2.fromOffset(w, h),
		AnchorPoint = if phone then Vector2.zero else Vector2.new(0.5, 0.5),
		Position = if phone then DROP_POS else UDim2.fromScale(0.5, 0.5),
		Radius = if phone then 18 else 24,
		Depth = if phone then 4 else 7,
		ZIndex = 20,
	})
	local holder = body.Parent :: Frame
	holder.Visible = false
	body.Active = true
	UIKit.text(body, { Text = "ADD MUSIC", TextSize = if phone then 16 else 22, Color = C.Pink, Stroke = C.White, Position = UDim2.fromOffset(if phone then 14 else 18, if phone then 8 else 10), Size = UDim2.fromOffset(200, if phone then 22 else 28), ZIndex = 21 })
	if not phone then
		UIKit.text(body, { Text = "tap a song to play it next", TextSize = 14, Font = UIKit.BodyFont, Color = C.TextSoft, Position = UDim2.fromOffset(18, 38), Size = UDim2.fromOffset(240, 16), ZIndex = 21 })
	end
	local closeSize = if phone then 32 else 38
	UIKit.button(body, { Name = "Close", Style = "white", Icon = "close", TextSize = if phone then 15 else 17, Size = UDim2.fromOffset(closeSize, closeSize), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, if phone then 6 else 10), ZIndex = 22, OnClick = function()
		togglePicker(false)
	end })
	local top = if phone then 38 else 62
	local scroll = UIKit.make("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(12, top),
		Size = UDim2.new(1, -24, 1, -top - 10),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.PinkLight,
		ZIndex = 21,
		Parent = body,
	})
	UIKit.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
	local order = 0
	for si, station in Config.Radio do
		order += 1
		local head = UIKit.text(scroll, { Text = string.upper(station.name), TextSize = 15, Color = station.color, Stroke = C.White, Size = UDim2.new(1, 0, 0, 22), ZIndex = 21, LayoutOrder = order })
		head.LayoutOrder = order
		for i, song in station.songs do
			order += 1
			local row = UIKit.make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.Row, Size = UDim2.new(1, -8, 0, 38), LayoutOrder = order, ZIndex = 21, Parent = scroll })
			UIKit.corner(row, 10)
			UIKit.stroke(row, C.RowStroke, 2)
			local note = UIKit.icon(row, "music", 20)
			note.Position = UDim2.new(0, 8, 0.5, 0)
			note.AnchorPoint = Vector2.new(0, 0.5)
			note.ZIndex = 22
			UIKit.text(row, { Text = song.name, TextSize = 16, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0), ZIndex = 22 })
			row.Activated:Connect(function()
				UIKit.click()
				Net.send("RadioRequest", si, i)
				togglePicker(false)
			end)
		end
	end
	els.picker = holder
end

local function buildCard(parent: Instance, pos: UDim2, w: number)
	local body = UIKit.panel(parent, { Name = "Radio", Size = UDim2.fromOffset(w, 104), Position = pos, Radius = 22, Depth = 4, StrokeColor = C.CyanLight })
	local disc = UIKit.make("Frame", { BackgroundColor3 = C.Cyan, Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(12, 10), Parent = body })
	UIKit.corner(disc, 10)
	UIKit.text(disc, { Text = "FM", TextSize = 14, Color = C.White, XAlign = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1) })
	els.station = UIKit.text(body, { Text = "RADIO OFF", TextSize = 14, Font = UIKit.BodyFont, Color = C.CyanDark, Position = UDim2.fromOffset(54, 7), Size = UDim2.new(1, -64, 0, 17) })
	els.station.TextTruncate = Enum.TextTruncate.AtEnd
	els.song = UIKit.text(body, { Text = "tap play", TextSize = 19, Position = UDim2.fromOffset(54, 24), Size = UDim2.new(1, -64, 0, 22) })
	els.song.TextTruncate = Enum.TextTruncate.AtEnd
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 0, 40), Parent = body })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	local function station(delta: number)
		local car = els.car
		local cur = currentStation(car)
		local n = #Config.Radio
		local nxt = if cur == 0 then lastStation else ((cur - 1 + delta) % n) + 1
		lastStation = nxt
		Net.send("RadioStation", nxt)
	end
	local prev = UIKit.button(row, { Name = "Prev", Style = "white", Text = "BACK", TextSize = 14, Size = UDim2.fromOffset(54, 38), OnClick = function()
		station(-1)
	end })
	prev.LayoutOrder = 1
	local play = UIKit.button(row, { Name = "Play", Style = "cyan", Text = "PLAY", TextSize = 14, Size = UDim2.fromOffset(54, 38), OnClick = function()
		local car = els.car
		if currentStation(car) == 0 then
			Net.send("RadioStation", lastStation)
		else
			lastStation = currentStation(car)
			Net.send("RadioStation", 0)
		end
	end })
	play.LayoutOrder = 2
	els.play = play
	local skip = UIKit.button(row, { Name = "Skip", Style = "white", Text = "NEXT", TextSize = 14, Size = UDim2.fromOffset(54, 38), OnClick = function()
		if currentStation(els.car) == 0 then
			station(1)
		else
			Net.send("RadioSkip")
		end
	end })
	skip.LayoutOrder = 3
	local song = UIKit.button(row, { Name = "Song", Style = "pink", Text = "SONGS", TextSize = 14, Size = UDim2.fromOffset(78, 38), OnClick = function()
		togglePicker()
	end })
	song.LayoutOrder = 4
	return body.Parent
end

function RadioPanel:Build(root: Frame, isPhone: boolean)
	phone = isPhone
	els = {}
	if phone then
		local card = buildCard(root, DROP_POS, 300)
		card.Visible = false
		card.ZIndex = 15
		els.card = card
		local pill = UIKit.button(root, { Name = "RadioPill", Style = "white", Text = "RADIO", TextSize = 15, Size = UDim2.fromOffset(150, 34), Position = UDim2.fromOffset(128, 70), OnClick = function()
			RadioPanel:SetOpen(not (card.Visible or (els.picker and els.picker.Visible)))
		end })
		els.pill = pill
	else
		els.card = buildCard(root, UDim2.new(0, 20, 1, -232), 330) -- a little gap under the STOPS list
	end
	buildPicker(root)
end

-- phones: drop the radio card down (or put it and the song picker away)
function RadioPanel:SetOpen(on: boolean)
	if not phone or not els.card then
		return
	end
	els.cardWanted = on
	if els.picker then
		els.picker.Visible = false
	end
	els.card.Visible = on
	if on then
		UIKit.popIn(els.card)
		if RadioPanel.onOpen then
			RadioPanel.onOpen()
		end
	end
end

function RadioPanel:Update(car: Model?)
	els.car = car
	if not car or not els.song then
		return
	end
	local on = car:GetAttribute("RadioOn") == true
	local st = Config.Radio[car:GetAttribute("RadioStation") or 1]
	els.station.Text = if on and st then string.upper(st.name) else "RADIO OFF"
	local song = car:GetAttribute("RadioSong")
	local nxt = car:GetAttribute("RadioNext")
	els.song.Text = if on and song then song else "tap play"
	if els.pill then
		UIKit.setButtonText(els.pill, if on and song then song else "RADIO")
	end
	if els.play then
		UIKit.setButtonText(els.play, if on then "STOP" else "PLAY")
	end
	if on and nxt and els.station then
		els.station.Text ..= "  -  next: " .. nxt
	end
end

return RadioPanel
