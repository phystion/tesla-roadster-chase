--!strict
-- Notify: little pink toasts at the top of the screen for anything the server
-- wants to tell you (a friend joined, coins, level up, music added) and the
-- "ride with me?" invite card with ACCEPT / MAYBE LATER.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = UIKit.Colors

local Notify = {}

local gui: ScreenGui
local root: Frame
local stack: Frame
local inviteCard: Frame? = nil
local phone = false

local STYLE = {
	Success = { glyph = "heart", color = C.Pink },
	Info = { glyph = "sparkle", color = C.Lilac },
	Gift = { glyph = "gift", color = C.Gold },
	LevelUp = { glyph = "crown", color = C.Gold },
	Music = { glyph = "music", color = C.Cyan },
}

function Notify:Show(kind: string, text: string)
	if not stack then
		return
	end
	local style = STYLE[kind] or STYLE.Info
	local chip = UIKit.chip(stack, { Name = "Toast", Size = UDim2.fromOffset(0, if phone then 34 else 42), AutomaticSize = Enum.AutomaticSize.X, StrokeColor = style.color, PadX = 16 })
	chip.LayoutOrder = -math.floor(os.clock() * 100)
	UIKit.icon(chip, style.glyph, if phone then 18 else 22)
	UIKit.text(chip, { Text = text, TextSize = if phone then 16 else 19, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26), LayoutOrder = 2 })
	UIKit.popIn(chip)
	task.delay(3.4, function()
		if chip.Parent then
			UIKit.tween(chip, { BackgroundTransparency = 1 }, 0.3)
			for _, d in chip:GetDescendants() do
				if d:IsA("TextLabel") then
					UIKit.tween(d, { TextTransparency = 1 }, 0.3)
				elseif d:IsA("UIStroke") then
					UIKit.tween(d, { Transparency = 1 }, 0.3)
				end
			end
			task.wait(0.35)
			chip:Destroy()
		end
	end)
	-- keep at most four on screen
	local toasts = {}
	for _, c in stack:GetChildren() do
		if c:IsA("Frame") then
			table.insert(toasts, c)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 5, #toasts do
		toasts[i]:Destroy()
	end
end

local function showInvite(info)
	if inviteCard then
		inviteCard:Destroy()
		inviteCard = nil
	end
	local body = UIKit.panel(root, { Name = "Invite", Size = UDim2.fromOffset(if phone then 320 else 400, if phone then 130 else 156), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 50 else 80), Radius = 24, ZIndex = 30 })
	local holder = body.Parent :: Frame
	inviteCard = holder
	body.Active = true
	UIKit.text(body, { Text = "RIDE WITH ME?", TextSize = if phone then 18 else 22, Color = C.Pink, Stroke = C.White, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 26) })
	UIKit.text(body, { Text = ("%s (Lvl %d) wants you in their crew!"):format(info.name, info.level or 1), TextSize = if phone then 14 else 17, Font = UIKit.BodyFont, Wrap = true, Position = UDim2.fromOffset(16, if phone then 36 else 40), Size = UDim2.new(1, -32, 0, if phone then 38 else 42) })
	local row = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -24, 0, if phone then 40 else 46), Parent = body })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = row })
	local function respond(yes: boolean)
		Net.send("CrewRespond", info.from, yes)
		if inviteCard == holder then
			inviteCard = nil
		end
		holder:Destroy()
	end
	UIKit.button(row, { Name = "Yes", Style = "pink", Text = "ACCEPT", Icon = "heart", TextSize = if phone then 17 else 21, Size = UDim2.fromOffset(if phone then 140 else 170, if phone then 40 else 46), OnClick = function()
		respond(true)
	end })
	UIKit.button(row, { Name = "No", Style = "white", Text = "MAYBE LATER", TextSize = if phone then 15 else 18, Size = UDim2.fromOffset(if phone then 140 else 170, if phone then 40 else 46), OnClick = function()
		respond(false)
	end })
	UIKit.popIn(holder)
	task.delay(info.expires or 25, function()
		if holder.Parent then
			holder:Destroy()
			if inviteCard == holder then
				inviteCard = nil
			end
		end
	end)
end

function Notify:Init()
	gui, _, root = UIKit.screen("Notify", 40, function(isPhone)
		phone = isPhone
		if stack then
			stack.Position = UDim2.new(0.5, 0, 0, if phone then 44 else 62)
		end
	end)
	stack = UIKit.make("Frame", { Name = "Stack", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(700, 220), Parent = root })
	UIKit.make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = stack })
end

function Notify:Start()
	Net.listen("Notify", function(kind, text)
		Notify:Show(kind, text)
	end)
	Store.observe("invite", function(info)
		if info then
			showInvite(info)
		end
	end)
end

return Notify
