--!strict
-- MatchScreen: the big moments of a ride, drawn over whatever you are doing —
-- the theme reveal with a 3-2-1-GO countdown, gold banners when your crew
-- reaches a stop ("+150 FIRST TO CLOUD CAFE!"), the 30-seconds warning and
-- "TIME'S UP - off to the show!".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Stops = require(Shared.Stops)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = UIKit.Colors

local MatchScreen = {}

local gui: ScreenGui
local root: Frame
local phone = false
local reveal: Frame? = nil
local shadeGui: ScreenGui? = nil
local banner: Frame? = nil
local bannerToken = 0

-- the reveal's shade sits on its own full-display screen just under this one: this
-- screen stops at the safe area, so on phones it would leave the notch strips and the
-- top bar unshaded
local function shade(on: boolean)
	if not shadeGui then
		local g = UIKit.make("ScreenGui", { Name = "MatchShade", ResetOnSpawn = false, DisplayOrder = 19, IgnoreGuiInset = true, ScreenInsets = Enum.ScreenInsets.None, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
		UIKit.make("Frame", { Name = "Shade", BackgroundColor3 = Color3.fromRGB(80, 20, 70), BackgroundTransparency = 0.5, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = g })
		shadeGui = g
	end
	(shadeGui :: ScreenGui).Enabled = on
end

local function clearReveal()
	if reveal then
		reveal:Destroy()
		reveal = nil
	end
	shade(false)
end

-- where a banner goes: top centre, except over the makeup screen, where the
-- middle is the mirror; there it tucks into a free top corner
local function bannerPlacement(): (UDim2, Vector2, number)
	if Store.get("phase") == "makeup" then
		if phone then
			return UDim2.new(1, -10, 0, 6), Vector2.new(1, 0), 38 -- above the brush panel
		end
		return UDim2.fromOffset(20, 12), Vector2.zero, 52 -- above the driver card
	end
	if phone then
		return UDim2.new(0.5, 80, 0, 52), Vector2.new(0.5, 0), 42 -- right of the STOPS / RADIO pills
	end
	return UDim2.new(0.5, 0, 0, 72), Vector2.new(0.5, 0), 62
end

local function showBanner(text: string, sub: string?, style: string?, seconds: number?)
	bannerToken += 1
	local token = bannerToken
	if banner then
		banner:Destroy()
	end
	local gold = style ~= "pink"
	local pos, anchor, height = bannerPlacement()
	local b = UIKit.chip(root, {
		Name = "Banner",
		Size = UDim2.fromOffset(0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		AnchorPoint = anchor,
		Position = pos,
		Color = if gold then Color3.fromRGB(255, 214, 94) else C.Pink,
		StrokeColor = C.White,
		StrokeThickness = 4,
		PadX = 22,
	})
	UIKit.text(b, { Text = text, TextSize = if phone then 19 else 27, Color = if gold then Color3.fromRGB(122, 74, 0) else C.White, Stroke = if gold then nil else C.PinkDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30) })
	if sub then
		UIKit.text(b, { Text = sub, TextSize = if phone then 14 else 17, Font = UIKit.BodyFont, Color = if gold then Color3.fromRGB(150, 96, 10) else C.White, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2 })
	end
	b.Rotation = -2
	banner = b
	UIKit.popIn(b)
	task.delay(seconds or 3.5, function()
		if bannerToken == token and b.Parent then
			b:Destroy()
			banner = nil
		end
	end)
end

local function themeReveal(data)
	clearReveal()
	local theme = Config.themeById(data.theme) or Config.Themes[1]
	local dim = UIKit.make("Frame", { Name = "Reveal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })
	reveal = dim
	shade(true)
	local body = UIKit.panel(dim, { Name = "Card", Size = UDim2.fromOffset(if phone then 420 else 560, if phone then 250 else 340), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Radius = 34 })
	UIKit.text(body, { Text = "TODAY'S THEME", TextSize = if phone then 15 else 19, Font = UIKit.BodyFont, Color = C.PinkDark, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 14 else 22), Size = UDim2.new(1, 0, 0, 22) })
	UIKit.text(body, { Text = string.upper(theme.name), TextSize = if phone then 34 else 48, Color = C.Pink, Stroke = C.White, StrokeThickness = 5, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 38 else 50), Size = UDim2.new(1, 0, 0, if phone then 42 else 58) })
	UIKit.text(body, { Text = theme.tip, TextSize = if phone then 15 else 19, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Center, Wrap = true, Position = UDim2.fromOffset(20, if phone then 84 else 116), Size = UDim2.new(1, -40, 0, 44) })
	local sw = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 130 else 172), Size = UDim2.fromOffset(300, if phone then 34 else 46), Parent = body })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = sw })
	for _, c in theme.colors do
		local d = UIKit.make("Frame", { BackgroundColor3 = c, Size = UDim2.fromOffset(if phone then 34 else 46, if phone then 34 else 46), Parent = sw })
		UIKit.corner(d, 999)
		UIKit.stroke(d, C.White, 4)
	end
	local count = UIKit.text(body, { Text = "", TextSize = if phone then 40 else 56, Color = C.White, Stroke = C.Pink, StrokeThickness = 5, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, 0, 0, if phone then 46 else 64) })
	local crews = #(data.crews or {})
	UIKit.text(body, { Text = ("%d %s on the road - race to the stops!"):format(crews, if crews == 1 then "crew" else "crews"), TextSize = if phone then 14 else 16, Font = UIKit.BodyFont, Color = C.CyanDark, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if phone then -60 else -80), Size = UDim2.new(1, 0, 0, 18) })
	UIKit.popIn(body.Parent :: Frame)
	task.spawn(function()
		while reveal == dim and dim.Parent do
			local left = (data.introEnds or 0) - workspace:GetServerTimeNow()
			if left <= 0 then
				break
			end
			count.Text = if left <= 3 then tostring(math.ceil(left)) else ""
			task.wait(0.1)
		end
		if reveal == dim then
			count.Text = "GO!"
			task.wait(0.6)
			clearReveal()
		end
	end)
end

function MatchScreen:Init()
	gui, _, root = UIKit.screen("MatchScreen", 20, function(isPhone)
		phone = isPhone
	end)
end

function MatchScreen:Start()
	Store.observe("match", function(m)
		if not m then
			return
		end
		if m.kind == "Intro" then
			themeReveal(m.data)
		elseif m.kind == "Go" then
			clearReveal()
			showBanner("GO GO GO!", if phone then "first crew at a stop wins a bonus" else "pick a stop - first crew there wins a bonus", "pink", 2.5)
		elseif m.kind == "WrapUp" then
			showBanner("30 SECONDS LEFT!", nil, "pink", 4)
		elseif m.kind == "RideOver" then
			clearReveal()
			showBanner("TIME'S UP!", nil, "pink", 4)
		elseif m.kind == "Ended" then
			clearReveal()
		end
	end)
	Store.observe("arrival", function(a)
		if not a then
			return
		end
		if a.tutorial then
			return -- Mia says it in her bubble
		end
		local stop = Stops.ById[a.stop]
		local name = if stop then string.upper(stop.name) else "THE STOP"
		local text = if a.rank == 1 then ("1ST AT %s!  +%d"):format(name, a.bonus) else ("#%d AT %s  +%d"):format(a.rank, name, a.bonus)
		showBanner(text, nil, "gold", 4)
	end)
end

return MatchScreen
