--!strict
-- LobbyHud: the small HUD while you walk around the Glam Station. Your level and
-- coins, MENU (back to the title screen), a mini crew card with READY and FIND A
-- FRIEND, the ride countdown, and a nudge to hop into a car bay with someone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)
local Panels = require(script.Parent.Panels)

local player = Players.LocalPlayer
local C = UIKit.Colors

local LobbyHud = {}

local gui: ScreenGui
local root: Frame
local phone = false
local els: { [string]: any } = {}

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = {}
	-- me
	local me = UIKit.chip(root, { Name = "Me", Size = UDim2.fromOffset(0, if phone then 38 else 44), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(if phone then 10 else 18, if phone then 8 else 14), PadX = 14 })
	UIKit.icon(me, "crown", if phone then 18 else 22)
	els.me = UIKit.text(me, { Text = "", TextSize = if phone then 17 else 19, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 2 })
	UIKit.icon(me, "coin", if phone then 16 else 20).LayoutOrder = 3
	els.coins = UIKit.text(me, { Text = "", TextSize = if phone then 17 else 19, Color = C.GoldDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 4 })
	-- menu buttons
	local col = UIKit.make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(if phone then 10 else 18, if phone then 56 else 70), Size = UDim2.fromOffset(if phone then 144 else 180, 220), Parent = root })
	UIKit.make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = col })
	local function menuBtn(order: number, text: string, icon: string, style: string, fn: () -> ())
		local b = UIKit.button(col, { Name = text, Style = style, Text = text, Icon = icon, TextSize = if phone then 18 else 19, Size = UDim2.new(1, 0, 0, if phone then 46 else 48), Radius = 16, OnClick = fn })
		b.LayoutOrder = order
		return b
	end
	menuBtn(1, "MENU", "star", "pink", function()
		Store.set("titleOpen", true)
	end)
	menuBtn(2, "INVITE", "users", "white", function()
		Panels:Open("Invite")
	end)
	menuBtn(3, "SHOP", "bag", "white", function()
		Panels:Open("Shop")
	end)
	-- mini crew card
	local card = UIKit.panel(root, { Name = "Crew", Size = UDim2.fromOffset(if phone then 280 else 320, if phone then 150 else 162), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if phone then -10 else -18, 0, if phone then 8 else 14), Radius = 22 })
	UIKit.text(card, { Text = "YOUR CREW", TextSize = if phone then 17 else 18, Color = C.Pink, Position = UDim2.fromOffset(14, 8), Size = UDim2.fromOffset(160, 22) })
	els.crewDriver = UIKit.text(card, { Text = "", TextSize = if phone then 15 else 16, Font = UIKit.BodyFont, Position = UDim2.fromOffset(14, if phone then 33 else 34), Size = UDim2.new(1, -28, 0, 20) })
	els.crewArtist = UIKit.text(card, { Text = "", TextSize = if phone then 15 else 16, Font = UIKit.BodyFont, Position = UDim2.fromOffset(14, if phone then 55 else 58), Size = UDim2.new(1, -28, 0, 20) })
	els.crewDriver.TextTruncate = Enum.TextTruncate.AtEnd
	els.crewArtist.TextTruncate = Enum.TextTruncate.AtEnd
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, if phone then 46 else 48), Parent = card })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	els.ready = UIKit.button(row, { Name = "Ready", Style = "pink", Text = "READY!", TextSize = if phone then 18 else 19, Size = UDim2.new(0.5, -4, 1, 0), Radius = 14, OnClick = function()
		local snap = Store.get("crew")
		if snap then
			local mine = if snap.mySeat == "Driver" then snap.readyDriver else snap.readyArtist
			Net.send("CrewReady", not mine)
		end
	end })
	els.find = UIKit.button(row, { Name = "Find", Style = "cyan", Text = "FIND", TextSize = if phone then 18 else 19, Size = UDim2.new(0.5, -4, 1, 0), Radius = 14, OnClick = function()
		local snap = Store.get("crew")
		Net.send("CrewFind", not (snap and snap.searching))
	end })
	els.ready.LayoutOrder = 1
	els.find.LayoutOrder = 2
	-- queue banner + bay tip
	els.queue = UIKit.chip(root, { Name = "Queue", Size = UDim2.fromOffset(0, if phone then 34 else 44), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 8 else 14), Color = C.Pink, StrokeColor = C.White })
	UIKit.icon(els.queue, "flag", if phone then 16 else 20)
	els.queueText = UIKit.text(els.queue, { Text = "", TextSize = if phone then 16 else 20, Color = C.White, Stroke = C.PinkDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), LayoutOrder = 2 })
	els.tip = UIKit.chip(root, { Name = "Tip", Size = UDim2.fromOffset(0, if phone then 36 else 42), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if phone then -10 else -24), StrokeColor = C.CyanLight })
	UIKit.icon(els.tip, "car", if phone then 16 else 20)
	els.tipText = UIKit.text(els.tip, { Text = "", TextSize = if phone then 16 else 17, Font = UIKit.BodyFont, Color = C.CyanDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2 })
	LobbyHud:Refresh()
end

function LobbyHud:Refresh()
	if not els.me then
		return
	end
	local profile = Store.get("profile")
	if profile then
		els.me.Text = ("%s  LVL %d"):format(player.DisplayName, profile.level)
		els.coins.Text = tostring(profile.coins) .. " COINS"
	end
	local crew = Store.get("crew")
	if crew then
		local function line(info, role: string)
			if not info then
				return role .. ": empty seat"
			end
			return ("%s: %s%s"):format(role, info.name, if info.ai then " (AI)" else "")
		end
		els.crewDriver.Text = line(crew.driver, "Driver")
		els.crewArtist.Text = line(crew.artist, "Glam artist")
		local full = crew.driver ~= nil and crew.artist ~= nil
		local mine = if crew.mySeat == "Driver" then crew.readyDriver else crew.readyArtist
		UIKit.setButtonStyle(els.ready, if not full then "mute" elseif mine then "gold" else "pink")
		UIKit.setButtonText(els.ready, if mine and full then "READY" else "READY!")
		els.find.Visible = not full
		UIKit.setButtonText(els.find, if crew.searching then "LOOKING..." else "FIND")
		els.tipText.Text = if full then "Hit READY, or hop into a car bay together!" elseif UIKit.isTouch() then "Walk up to a car bay to wait for a friend!" else "Walk up to a car bay and press E to wait for a friend!"
	end
	LobbyHud:RefreshQueue()
end

function LobbyHud:RefreshQueue()
	if not els.queue then
		return
	end
	local lobby = Store.get("lobby")
	local now = workspace:GetServerTimeNow()
	local text = nil
	if lobby and lobby.riding then
		text = "A ride is on the road - next one soon!"
	elseif lobby and lobby.countdown then
		text = ("Ride starts in %d!"):format(math.max(0, math.ceil(lobby.countdown - now)))
	end
	els.queue.Visible = text ~= nil
	els.queueText.Text = text or ""
end

function LobbyHud:Open()
	gui.Enabled = true
	LobbyHud:Refresh()
end

function LobbyHud:Close()
	gui.Enabled = false
end

function LobbyHud:Init()
	gui, _, root = UIKit.screen("LobbyHud", 4, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
end

function LobbyHud:Start()
	for _, key in { "profile", "crew", "lobby" } do
		Store.observe(key, function()
			LobbyHud:Refresh()
		end)
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			if gui.Enabled then
				LobbyHud:RefreshQueue()
			end
		end
	end)
end

return LobbyHud
