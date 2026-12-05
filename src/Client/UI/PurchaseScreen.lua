--!strict
-- PurchaseScreen: the celebration after a SUCCESSFUL Robux purchase (user: "add a robux purchase
-- screen and sfx + vfx when player purchases"). Shown on the server's Reward event of kind
-- "Robux" (ShopService.grantProduct, after ProcessReceipt granted it), never on the prompt
-- closing. Its own full-screen ScreenGui (IgnoreGuiInset, ScreenInsets None):
--   * dim backdrop, slowly turning light rays and a pulse ring behind the prize
--   * the prize: the item in 3D (wings / doors via ItemPreview) or its icon (engine), or the
--     dollar icon for a cash pack; its line "SPORT ENGINE UNLOCKED!" or a cash count-up
--   * confetti bursting out and falling, a shine sweep across the prize
--   * SFX in RoadsterSfx: APM "Victorious Journey Sting" (faded after ~3 s) + Roblox's tonal
--     stinger; a coin tick while the cash counts up
--   * tap / click / gamepad A or B to close. The server has already equipped a new item.
--   * a game pass (reward.pass): "ROADSTER AURORA UNLOCKED!" with the pass art, or the galaxy
--     paint bucket for a galaxy paint pass (2026-10-23, economy pass); the perk passes (2X CASH,
--     VIP) the same, their art or the cash icon; the Starter Pack (reward.bundle) "STARTER PACK
--     UNLOCKED!" with its art or its paint's bucket (economy v2)
--   * the timed cash boost (reward.boost, Products.Boost_2x30, 2026-11-21): its art or the gold cash icon, "2x CASH 30:00"
-- API: PurchaseScreen.show(reward)   reward = { kind = "Robux", product? | pass?, cash?, slot?, item?, boost? = { mult, seconds } }
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F

local PurchaseScreen = {}

local GOLD = Color3.fromRGB(255, 196, 64)
local SFX = {
	sting = { id = "rbxassetid://94590027038118", volume = 0.55, length = 3.2 }, -- APM "Victorious Journey Sting"
	ding = { id = "rbxassetid://15675043410", volume = 0.6 }, -- Roblox_UI_Tonal_Stinger
	tick = { id = "rbxassetid://15675032796", volume = 0.25 }, -- Roblox UI small click (the count-up)
}
local CONFETTI = { Color3.fromRGB(95, 227, 255), Color3.fromRGB(255, 196, 64), Color3.fromRGB(224, 49, 59), Color3.fromRGB(116, 232, 128), Color3.fromRGB(240, 240, 245) }

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local sounds: { [string]: Sound } = {}

local function tween(o: Instance, t: number, props: any, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function sound(kind: string): Sound
	local s = sounds[kind]
	if s and s.Parent then
		return s
	end
	local def = SFX[kind]
	local snd = Instance.new("Sound")
	snd.Name = "Purchase_" .. kind
	snd.SoundId = def.id
	snd.Volume = def.volume
	local g = SoundService:FindFirstChild("RoadsterSfx")
	snd.SoundGroup = if g and g:IsA("SoundGroup") then g else nil
	snd.Parent = SoundService
	sounds[kind] = snd
	return snd
end

-- Preload the sounds (called when the HUD builds) so the first purchase is not silent.
function PurchaseScreen.preload()
	local list = {}
	for kind in SFX do
		table.insert(list, sound(kind))
	end
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)
end

local function close()
	local g = gui
	if not g then
		return
	end
	gui = nil
	ContextActionService:UnbindAction("RoadsterPurchaseClose")
	local st = sound("sting")
	if st.IsPlaying then
		local tw = tween(st, 0.4, { Volume = 0 })
		tw.Completed:Once(function()
			st:Stop()
			st.Volume = SFX.sting.volume
		end)
	end
	for _, d in g:GetDescendants() do
		if d:IsA("GuiObject") then
			if d:IsA("TextLabel") then
				tween(d, 0.25, { TextTransparency = 1 })
			elseif d:IsA("ImageLabel") then
				tween(d, 0.25, { ImageTransparency = 1 })
			end
			if d.BackgroundTransparency < 1 then
				tween(d, 0.25, { BackgroundTransparency = 1 })
			end
		end
	end
	task.delay(0.28, function()
		g:Destroy()
	end)
end

-- The prize's name for an item reward ("SPORT ENGINE UNLOCKED!").
local function itemTitle(slot: string, id: string): string
	local item = Config.findCosmetic(slot, id)
	local name = string.upper(item and item.name or id)
	local word = ({ Engine = "ENGINE", Wing = "WING", Doors = "DOORS" })[slot]
	if word and not string.find(name, word, 1, true) then
		name ..= " " .. word
	end
	return name .. " UNLOCKED!"
end

function PurchaseScreen.show(reward: any)
	if type(reward) ~= "table" then
		return
	end
	close()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "RoadsterPurchase"
	g.ResetOnSpawn = false
	g.DisplayOrder = 70
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui = g

	-- backdrop (tap anywhere closes)
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = g
	tween(dim, 0.25, { BackgroundTransparency = 0.35 })
	dim.Activated:Connect(close)

	-- the stage: a square sized by the screen's short side, centred a little above the middle
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.BackgroundTransparency = 1
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.44)
	stage.Size = UDim2.fromScale(0.5, 0.5)
	stage.SizeConstraint = Enum.SizeConstraint.RelativeYY
	stage.ZIndex = 2
	stage.Parent = g

	-- light rays (12 soft bars) turning slowly
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.BackgroundTransparency = 1
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(2.2, 2.2)
	rays.ZIndex = 2
	rays.Parent = stage
	local accent = if reward.cash and not reward.item then Color3.fromRGB(116, 232, 128) else GOLD
	for i = 1, 12 do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = accent
		bar.BackgroundTransparency = 1
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.05, 0.5)
		bar.Rotation = 0
		bar.ZIndex = 2
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 0.25) })
		grad.Parent = bar
		local pivot = Instance.new("Frame")
		pivot.BackgroundTransparency = 1
		pivot.Size = UDim2.fromScale(1, 1)
		pivot.Rotation = (i - 1) * 30
		pivot.ZIndex = 2
		pivot.Parent = rays
		bar.Parent = pivot
		tween(bar, 0.5, { BackgroundTransparency = 0.6 })
	end
	task.spawn(function()
		while gui == g and rays.Parent do
			rays.Rotation = (rays.Rotation + 0.35) % 360
			task.wait()
		end
	end)

	-- the prize
	local prize = Instance.new("Frame")
	prize.Name = "Prize"
	prize.BackgroundTransparency = 1
	prize.AnchorPoint = Vector2.new(0.5, 0.5)
	prize.Position = UDim2.fromScale(0.5, 0.5)
	prize.Size = UDim2.fromScale(0.62, 0.62)
	prize.ZIndex = 4
	prize.Parent = stage
	local pscale = Instance.new("UIScale")
	pscale.Scale = 0.2
	pscale.Parent = prize
	local shown3d = false
	-- a game pass (2026-10-23, economy pass): its own art (ROADSTER AURORA) or, for a galaxy
	-- paint pass, that galaxy's paint bucket
	local pass = if type(reward.pass) == "string" and ProgressConfig.Passes then ProgressConfig.Passes[reward.pass] else nil
	-- the Starter Pack (economy v2): its art, else its paint's bucket
	local bundle = if type(reward.bundle) == "string" then ProgressConfig.Products[reward.bundle] else nil
	local offer = pass or bundle
	-- the timed cash boost (reward.boost = { mult, seconds }, Products.Boost_2x30, 2026-11-21): its art, else the gold cash icon
	local boost = if type(reward.boost) == "table" then reward.boost else nil
	local boostDef = if boost then ProgressConfig.Products[reward.product or ""] else nil
	local artOf = offer or boostDef
	if artOf and type(artOf.icon) == "string" and artOf.icon ~= "" then
		local art = Instance.new("ImageLabel")
		art.Name = "PassArt"
		art.BackgroundTransparency = 1
		art.Image = artOf.icon
		art.ScaleType = Enum.ScaleType.Fit
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		art.Size = UDim2.fromScale(1.15, 1.15)
		art.ZIndex = 4
		art.Parent = prize
		shown3d = true
	elseif (offer or reward.career) and reward.slot == "Paint" then
		local item = Config.findCosmetic("Paint", reward.item)
		if item and (item.galaxy or bundle or reward.career) then
			task.defer(function()
				if not prize.Parent then
					return
				end
				pcall(function()
					local MenuKit = require(script.Parent:WaitForChild("MenuKit") :: any) :: any
					local px = math.max(80, math.floor(prize.AbsoluteSize.Y))
					local bk = MenuKit.bucket(prize, px, UIKit.colorOf(item.color), false, item.galaxy)
					if bk then
						bk.AnchorPoint, bk.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
						for _, d in bk:GetDescendants() do
							if d:IsA("GuiObject") then
								d.ZIndex = 4 + (d.ZIndex - 1)
							end
						end
					end
				end)
			end)
			shown3d = true
		end
	end
	if not shown3d and (reward.slot == "Wing" or reward.slot == "Doors") then
		local okP, ItemPreview = pcall(function()
			return require(script.Parent:WaitForChild("ItemPreview") :: any)
		end)
		if okP and ItemPreview and ItemPreview.attach then
			local attrs = if reward.slot == "Wing" then { WingFinish = reward.item } else { DoorStyle = reward.item }
			local okA, pv = pcall(ItemPreview.attach, prize, reward.slot, attrs)
			shown3d = okA and pv ~= nil
		end
	end
	task.defer(function()
		if shown3d or not prize.Parent then
			return
		end
		local px = math.max(80, math.floor(prize.AbsoluteSize.Y))
		local icon = if reward.slot == "Engine" then "engine" elseif reward.slot then string.lower(reward.slot) else "cash"
		local ok = pcall(function()
			local h = ShopIcons.draw(if ShopIcons.has(icon) then icon else "cash", prize, px, accent)
			for _, d in h:GetDescendants() do
				if d:IsA("GuiObject") then
					d.ZIndex = 4
				end
			end
		end)
		local _ = ok
	end)
	tween(pscale, 0.55, { Scale = 1 }, Enum.EasingStyle.Back)

	-- shine sweep across the prize
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.55
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Position = UDim2.fromScale(-0.3, 0.5)
	shine.Size = UDim2.fromScale(0.12, 1.4)
	shine.Rotation = 20
	shine.ZIndex = 5
	local sg = Instance.new("UIGradient")
	sg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
	sg.Parent = shine
	shine.Parent = prize
	task.delay(0.5, function()
		if shine.Parent then
			local tw = tween(shine, 0.7, { Position = UDim2.fromScale(1.3, 0.5) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			tw.Completed:Once(function()
				shine.Visible = false
			end)
		end
	end)

	-- the line: item name or the cash count-up (dollar icon + number)
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0.74)
	line.Size = UDim2.fromScale(0.8, 0.09)
	line.ZIndex = 6
	line.Parent = g
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- "+", icon, number (by Name the icon Frame came first)
	layout.Parent = line
	local function bigText(text: string, color: Color3, order: number): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
		l.Text = text
		l.TextColor3 = color
		-- a fixed TextSize fitted to the line's height (TextScaled + AutomaticSize X measured the
		-- label at the base size, so the "+" overflowed and the cash icon sat left of it)
		l.TextScaled = false
		l.AutomaticSize = Enum.AutomaticSize.X
		l.Size = UDim2.fromScale(0, 1)
		l.LayoutOrder = order
		l.ZIndex = 6
		local function fit()
			l.TextSize = math.clamp(math.floor(line.AbsoluteSize.Y * 0.86), 20, 54)
		end
		fit()
		line:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		local st = Instance.new("UIStroke")
		st.Color = C.charcoal
		st.Thickness = 2
		st.Transparency = 0.2
		st.Parent = l
		l.Parent = line
		return l
	end
	local cash = tonumber(reward.cash) or 0
	if boost then
		-- "2x CASH 30:00": the boost's x and the time it adds (the HUD chip beside the cash bar counts it down)
		local s = math.max(0, math.floor(tonumber(boost.seconds) or 0))
		local clock = if s >= 3600 then string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60) else string.format("%d:%02d", s // 60, s % 60)
		bigText(string.format("%gx CASH", tonumber(boost.mult) or 2), GOLD, 1).Name = "BoostMulti"
		bigText(clock, C.white, 2).Name = "BoostTime"
	elseif offer and type(offer.name) == "string" then
		bigText(string.upper(offer.name) .. " UNLOCKED!", GOLD, 1)
	elseif reward.slot and reward.item then
		bigText(itemTitle(reward.slot, reward.item), GOLD, 1)
	elseif cash > 0 then
		bigText("+", Color3.fromRGB(116, 232, 128), 1)
		local ic = Instance.new("Frame")
		ic.BackgroundTransparency = 1
		ic.SizeConstraint = Enum.SizeConstraint.RelativeYY
		ic.Size = UDim2.fromScale(1, 1)
		ic.LayoutOrder = 2
		ic.ZIndex = 6
		ic.Parent = line
		task.defer(function()
			pcall(function()
				local h = ShopIcons.draw("cash", ic, math.floor(ic.AbsoluteSize.Y * 0.9), Color3.fromRGB(116, 232, 128))
				for _, d in h:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 6
					end
				end
			end)
		end)
		local value = bigText("0", Color3.fromRGB(116, 232, 128), 3)
		-- count up over ~1.3 s with a soft tick
		task.spawn(function()
			local t0, dur = os.clock(), 1.3
			local lastTick = 0
			while gui == g and value.Parent do
				local k = math.clamp((os.clock() - t0) / dur, 0, 1)
				local e = 1 - (1 - k) ^ 3
				value.Text = UIKit.commas(math.floor(cash * e + 0.5))
				if os.clock() - lastTick > 0.07 and k < 1 then
					lastTick = os.clock()
					local tk = sound("tick")
					tk.PlaybackSpeed = 0.9 + 0.6 * e
					tk.TimePosition = 0
					tk:Play()
				end
				if k >= 1 then
					break
				end
				task.wait()
			end
		end)
	end
	-- a small hint under it
	local hint = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.Font = F.display
	hint.Text = "TAP TO CONTINUE"
	hint.TextColor3 = C.silver
	hint.TextTransparency = 1
	hint.TextScaled = true
	hint.AnchorPoint = Vector2.new(0.5, 0)
	hint.Position = UDim2.fromScale(0.5, 0.86)
	hint.Size = UDim2.fromScale(0.4, 0.035)
	hint.ZIndex = 6
	local hcap = Instance.new("UITextSizeConstraint")
	hcap.MaxTextSize = 18
	hcap.MinTextSize = 11
	hcap.Parent = hint
	hint.Parent = g
	task.delay(1.4, function()
		if hint.Parent then
			tween(hint, 0.4, { TextTransparency = 0.25 })
		end
	end)

	-- confetti: a burst out of the prize, then falling
	local layer = Instance.new("Frame")
	layer.Name = "Confetti"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 7
	layer.Parent = g
	local rng = Random.new()
	for _ = 1, 70 do
		local c = Instance.new("Frame")
		c.BorderSizePixel = 0
		c.BackgroundColor3 = CONFETTI[rng:NextInteger(1, #CONFETTI)]
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.5, 0.44)
		c.Size = UDim2.fromOffset(rng:NextInteger(6, 11), rng:NextInteger(10, 18))
		c.Rotation = rng:NextNumber(0, 360)
		c.ZIndex = 7
		c.Parent = layer
		local ang = rng:NextNumber(0, math.pi * 2)
		local dist = rng:NextNumber(0.18, 0.45)
		local mid = UDim2.fromScale(0.5 + math.cos(ang) * dist * 0.6, 0.44 + math.sin(ang) * dist * 0.8 - 0.1)
		local t1 = rng:NextNumber(0.35, 0.6)
		tween(c, t1, { Position = mid, Rotation = c.Rotation + rng:NextNumber(-220, 220) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.delay(t1, function()
			if c.Parent then
				local t2 = rng:NextNumber(1.4, 2.4)
				tween(c, t2, {
					Position = UDim2.fromScale(mid.X.Scale + rng:NextNumber(-0.06, 0.06), 1.1),
					Rotation = c.Rotation + rng:NextNumber(-360, 360),
					BackgroundTransparency = 0.3,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
		end)
	end

	-- sound
	local ding = sound("ding")
	ding.TimePosition = 0
	ding:Play()
	local st = sound("sting")
	st.Volume = SFX.sting.volume
	st.TimePosition = 0
	st:Play()
	task.delay(SFX.sting.length, function()
		if st.IsPlaying then
			local tw = tween(st, 0.8, { Volume = 0 })
			tw.Completed:Once(function()
				st:Stop()
				st.Volume = SFX.sting.volume
			end)
		end
	end)

	-- gamepad / keyboard: A, B, Enter or Space close it too (after a beat, so a held A doesn't)
	task.delay(0.6, function()
		if gui ~= g then
			return
		end
		ContextActionService:BindActionAtPriority("RoadsterPurchaseClose", function(_, state)
			if state == Enum.UserInputState.Begin then
				close()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 80, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.Return, Enum.KeyCode.Space)
	end)
	g.Parent = pg
end

-- The product for a reward (for callers that only know the key).
function PurchaseScreen.productOf(reward: any): any
	return reward and ProgressConfig.Products[reward.product or ""]
end

return PurchaseScreen
