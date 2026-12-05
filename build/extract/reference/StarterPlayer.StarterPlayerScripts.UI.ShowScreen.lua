--!strict
-- ShowScreen: the runway show. Who is on the runway, five big stars to rate
-- their look (not your own crew's), the three AI judges' stars and comments,
-- then the final leaderboard — stars + stop bonuses — and what you earned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local player = Players.LocalPlayer
local C = UIKit.Colors

local ShowScreen = {}

local gui: ScreenGui
local root: Frame
local phone = false
local els: { [string]: any } = {}
local presenting: any = nil
local myVote = -1
local theme: any = nil

local function starText(stars: number): string
	local n = if stars == math.floor(stars) then tostring(math.floor(stars)) else ("%.1f"):format(stars)
	return n .. (if stars == 1 then " STAR" else " STARS")
end

local function clearBody()
	if els.body then
		els.body:Destroy()
		els.body = nil
	end
end

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = {}
	local top = UIKit.chip(root, { Name = "Title", Size = UDim2.fromOffset(0, if phone then 36 else 50), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 8 else 14), Color = C.Pink, StrokeColor = C.White, PadX = 20 })
	UIKit.icon(top, "crown", if phone then 20 else 26)
	els.title = UIKit.text(top, { Text = "THE SHOW", TextSize = if phone then 19 else 27, Color = C.White, Stroke = C.PinkDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2 })
end

local function presentCard(data)
	clearBody()
	presenting = data
	myVote = -1
	local mine = table.find(data.memberIds or {}, player.UserId) ~= nil
	local w = if phone then 360 else 520
	local body = UIKit.panel(root, { Name = "Present", Size = UDim2.fromOffset(w, if phone then 160 else 206), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if phone then -10 else -24), Radius = 28 })
	els.body = body.Parent
	body.Active = true
	UIKit.text(body, { Text = "ON THE RUNWAY", TextSize = if phone then 13 else 15, Font = UIKit.BodyFont, Color = C.PinkDark, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 7), Size = UDim2.new(1, 0, 0, 18) })
	UIKit.text(body, { Text = data.name, TextSize = if phone then 23 else 31, Color = C.Pink, Stroke = C.White, StrokeThickness = 3, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, if phone then 28 else 36) })
	local sub = if data.bonus and data.bonus > 0 then ("stop bonus +%d  -  %s"):format(data.bonus, if (data.firsts or 0) == 0 then "no firsts" elseif data.firsts == 1 then "1 first place" else data.firsts .. " first places") else "no stop bonus this time"
	UIKit.text(body, { Text = sub, TextSize = if phone then 13 else 15, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 52 else 62), Size = UDim2.new(1, 0, 0, 18) })
	if mine then
		UIKit.text(body, { Text = "That's your look! Strike a pose!", TextSize = if phone then 17 else 22, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(1, -20, 0, 30) })
		return
	end
	UIKit.text(body, { Text = "Rate this look!", TextSize = if phone then 15 else 18, Font = UIKit.BodyFont, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 71 else 84), Size = UDim2.new(1, 0, 0, 20) })
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, if phone then 52 else 70), Parent = body })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, if phone then 6 else 10), Parent = row })
	local stars = {}
	local function paint()
		for i, b in stars do
			UIKit.setButtonStyle(b, if i <= myVote then "gold" else "white")
		end
	end
	for i = 1, 5 do
		local b = UIKit.button(row, { Name = "Star" .. i, Style = "white", Text = tostring(i), TextSize = if phone then 22 else 28, Size = UDim2.fromOffset(if phone then 52 else 70, if phone then 52 else 70), Radius = 18, OnClick = function()
			myVote = i
			Net.send("ShowRate", data.id, i)
			paint()
		end })
		b.LayoutOrder = i
		stars[i] = b
	end
end

local function ratedCard(data)
	clearBody()
	local w = if phone then 420 else 620
	local body = UIKit.panel(root, { Name = "Rated", Size = UDim2.fromOffset(w, if phone then 176 else 236), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if phone then -10 else -24), Radius = 28 })
	els.body = body.Parent
	UIKit.text(body, { Text = data.name, TextSize = if phone then 18 else 24, Color = C.Pink, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 26) })
	UIKit.text(body, { Text = starText(data.stars), TextSize = if phone then 22 else 30, Color = C.GoldDark, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 36 else 42), Size = UDim2.new(1, 0, 0, if phone then 28 else 36) })
	local votes = if data.votes and data.votes > 0 then ("%d friend %s + the judges"):format(data.votes, if data.votes == 1 then "vote" else "votes") else "rated by the judges"
	UIKit.text(body, { Text = votes, TextSize = if phone then 14 else 15, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 64 else 79), Size = UDim2.new(1, 0, 0, 18) })
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, if phone then 74 else 104), Parent = body })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = row })
	for i, j in data.judges or {} do
		local card = UIKit.make("Frame", { BackgroundColor3 = C.Row, Size = UDim2.new(0.32, -6, 1, 0), LayoutOrder = i, Parent = row })
		UIKit.corner(card, 16)
		UIKit.stroke(card, C.RowStroke, 2)
		local ic = UIKit.icon(card, j.glyph or "star", if phone then 18 else 24)
		ic.Position = UDim2.fromOffset(8, 6)
		UIKit.text(card, { Text = "Judge " .. j.name, TextSize = if phone then 14 else 17, Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 20) })
		UIKit.text(card, { Text = starText(j.stars), TextSize = if phone then 15 else 19, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 26 else 34), Size = UDim2.new(1, 0, 0, 22) })
		UIKit.text(card, { Text = '"' .. j.comment .. '"', TextSize = if phone then 14 else 15, Font = UIKit.BodyFont, Color = C.PinkDark, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 50 else 68), Size = UDim2.new(1, 0, 0, 18) })
	end
	UIKit.popIn(els.body)
end

local function resultsCard(data)
	clearBody()
	local w = if phone then 460 else 680
	local h = if phone then 324 else 480
	local body = UIKit.panel(root, { Name = "Results", Size = UDim2.fromOffset(w, h), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, if phone then 14 else 20), Radius = 32 })
	els.body = body.Parent
	UIKit.text(body, { Text = if data.tutorial then "YOUR FIRST SHOW!" else "FINAL LEADERBOARD", TextSize = if phone then 22 else 32, Color = C.Pink, Stroke = C.White, StrokeThickness = 3, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, if phone then 28 else 40) })
	local list = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, if phone then 44 else 62), Size = UDim2.new(1, -36, 1, if phone then -110 else -150), Parent = body })
	UIKit.make("UIListLayout", { Padding = UDim.new(0, if phone then 5 else 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	local me = data.me
	for i, s in data.standings or {} do
		if i > 6 then
			break
		end
		local isMe = me ~= nil and me.crewId == s.id
		local row = UIKit.make("Frame", { BackgroundColor3 = if isMe then Color3.fromRGB(255, 226, 241) else C.Row, Size = UDim2.new(1, 0, 0, if phone then 31 else 43), LayoutOrder = i, Parent = list })
		UIKit.corner(row, 12)
		UIKit.stroke(row, if isMe then C.Pink else C.RowStroke, 2)
		local medal = if s.rank == 1 then "1ST" elseif s.rank == 2 then "2ND" elseif s.rank == 3 then "3RD" else "#" .. s.rank
		UIKit.text(row, { Text = medal, TextSize = if phone then 16 else 21, XAlign = Enum.TextXAlignment.Center, Size = UDim2.new(0, 44, 1, 0) })
		local nameLabel = UIKit.text(row, { Text = s.name .. (if s.ai then "  (AI)" else ""), TextSize = if phone then 15 else 19, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(0.5, -52, 1, 0) })
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		UIKit.text(row, { Text = if phone then ("%.1f stars  +%d"):format(s.stars, s.bonus) else ("%.1f stars  +%d bonus"):format(s.stars, s.bonus), TextSize = if phone then 14 else 15, Font = UIKit.BodyFont, Color = C.TextSoft, Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.new(0.32, 0, 1, 0) })
		UIKit.text(row, { Text = tostring(s.score), TextSize = if phone then 16 else 21, Color = C.PinkDark, XAlign = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0.16, 0, 1, 0) })
	end
	local rewards = UIKit.chip(body, { Size = UDim2.fromOffset(0, if phone then 40 else 52), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Color = Color3.fromRGB(255, 248, 214), StrokeColor = C.Gold, PadX = 20 })
	local text
	if data.tutorial then
		text = "Tutorial complete! Your coins are on the way"
	elseif me then
		text = ("You placed #%d!  +%d coins  +%d XP"):format(me.rank, me.coins, me.xp)
	else
		text = "Thanks for watching!"
	end
	UIKit.icon(rewards, "coin", if phone then 20 else 26)
	UIKit.text(rewards, { Text = text, TextSize = if phone then 16 else 21, Color = C.GoldDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28), LayoutOrder = 2 })
	UIKit.popIn(els.body)
end

function ShowScreen:Open()
	gui.Enabled = true
end

function ShowScreen:Close()
	gui.Enabled = false
	clearBody()
end

function ShowScreen:Init()
	gui, _, root = UIKit.screen("ShowScreen", 8, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
end

function ShowScreen:Start()
	Store.observe("show", function(ev)
		if not ev then
			return
		end
		local kind, data = ev.kind, ev.data
		if kind == "Begin" then
			theme = Config.themeById(data.theme)
			if els.title then
				els.title.Text = "THE SHOW" .. (if theme then "  -  " .. theme.name else "")
			end
			clearBody()
		elseif kind == "Present" then
			presentCard(data)
		elseif kind == "Rated" then
			ratedCard(data)
		elseif kind == "Results" then
			resultsCard(data)
		elseif kind == "End" then
			clearBody()
		end
	end)
end

return ShowScreen
