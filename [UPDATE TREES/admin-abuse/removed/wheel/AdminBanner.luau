--!strict
-- AdminBanner: what every player sees from Admin Abuse apart from the wheel and the film.
--   * An announcement: the admin's head in a circle, their name, the message (user: "use a circle around the head though and
--     no verity"). Own ScreenGui, top centre, up to three at a time, never over the film.
--   * The countdown: ADMIN ABUSE over a clock, top centre.
--   * The $ multiplier's timer: a chip beside the cash bar (it lives in the bar's own frame, so it hides and moves with the HUD,
--     and the bar itself never moves).
--   AdminBanner.announce(byId, byName, text) ; AdminBanner.step() (4 times a second, the controller's loop)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local AA = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local State = require(AA:WaitForChild("State"))
local ProgressConfig = require(ReplicatedStorage.Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local Banner = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local list: Frame? = nil
local clock: any = nil
local chip: any = nil
local rows = 0
local thumbs: { [number]: string } = {}
local announceSound: Sound? = nil

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "AdminBanner"
	g.ResetOnSpawn = false
	g.DisplayOrder = 56
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	local holder = frame(g, {
		Name = "Stack", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromScale(0.5, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.list(holder, "y", 6, Enum.HorizontalAlignment.Center)
	list = holder :: any
	return g
end

local function headshot(userId: number): string
	if thumbs[userId] then
		return thumbs[userId]
	end
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
	end)
	local out = if ok and type(img) == "string" then img else ""
	thumbs[userId] = out
	return out
end
Banner.headshot = headshot

-- The circle: the head on a dark disc with a ring (one shared draw: the panel's header uses it too).
function Banner.drawHead(parent: Instance, size: number, userId: number): any
	local disc = frame(parent, { Name = "Head", BackgroundTransparency = 0, BackgroundColor3 = C.raised, Size = UDim2.fromOffset(size, size) })
	corner(disc, "full")
	local ring = UIKit.stroke(disc, Color3.fromRGB(226, 230, 238), math.max(2, math.floor(size * 0.05)))
	pcall(function()
		(ring :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	local img = Instance.new("ImageLabel")
	img.Name = "Image"
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.Image = ""
	img.Parent = disc
	corner(img, "full")
	task.spawn(function()
		img.Image = headshot(userId)
	end)
	return disc
end

function Banner.announce(byId: any, byName: any, text: any)
	if type(text) ~= "string" or text == "" then
		return
	end
	local g = ensureGui()
	local width = g.AbsoluteSize.X
	local phone = g.AbsoluteSize.Y < 520
	-- a share of the screen, so a phone reads it as a monitor does
	local h = math.floor(math.clamp(g.AbsoluteSize.Y * 0.1, 44, 74))
	local head = math.floor(h * 0.8)
	local rowW = math.floor(math.min(width * 0.62, 760))
	if rows >= 3 and list then
		-- at most three: the oldest goes
		for _, c in list:GetChildren() do
			if c:IsA("Frame") and c.Name == "Row" then
				c:Destroy()
				rows -= 1
				break
			end
		end
	end
	local row = frame(list, {
		Name = "Row", BackgroundTransparency = 0.08, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(rowW, h), LayoutOrder = os.time() % 100000,
	})
	rows += 1
	corner(row, math.floor(h * 0.5))
	local rs = UIKit.stroke(row, Color3.fromRGB(70, 76, 88), 1.5)
	pcall(function()
		(rs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	-- the lightbar along the bottom: red and blue
	local inner = frame(row, { Name = "Inner", Size = UDim2.fromScale(1, 1) })
	UIKit.pad(inner, math.floor(h * 0.1), math.floor(h * 0.4), 0, 0)
	UIKit.list(inner, "x", math.floor(h * 0.2), Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local disc = Banner.drawHead(inner, head, tonumber(byId) or 0)
	disc.LayoutOrder = 1
	local words = frame(inner, { Name = "Words", Size = UDim2.new(1, -head - math.floor(h * 0.2), 1, 0), LayoutOrder = 2 })
	local nameSize = if phone then 11 else 14
	label(words, tostring(byName or ""), nameSize, F.display, C.cyan, { Name = "By", Size = UDim2.new(1, 0, 0.36, 0), Position = UDim2.fromScale(0, 0.08) })
	local msg = label(words, text, if phone then 13 else 18, F.body, C.white, {
		Name = "Text", Size = UDim2.new(1, 0, 0.56, 0), Position = UDim2.fromScale(0, 0.4), TextWrapped = true, TextScaled = true,
	})
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = if phone then 15 else 20
	cap.MinTextSize = 8
	cap.Parent = msg
	-- in: drops and grows; out: fades up
	local scale = Instance.new("UIScale")
	scale.Scale = 0.7
	scale.Parent = row
	UIKit.tween(scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if not announceSound then
		local s = Instance.new("Sound")
		s.Name = "AdminAnnounce"
		s.SoundId = Config.WheelSounds.Announce.id
		s.Volume = Config.WheelSounds.Announce.volume
		s.Parent = SoundService
		announceSound = s
	end
	(announceSound :: Sound):Play()
	task.delay(Config.MessageTime, function()
		if row.Parent then
			UIKit.tween(scale, 0.22, { Scale = 0.8 })
			local t = UIKit.tween(row, 0.22, { BackgroundTransparency = 1 })
			for _, d in row:GetDescendants() do
				if d:IsA("TextLabel") then
					UIKit.tween(d, 0.22, { TextTransparency = 1 })
				elseif d:IsA("ImageLabel") then
					UIKit.tween(d, 0.22, { ImageTransparency = 1 })
				elseif d:IsA("UIStroke") then
					UIKit.tween(d, 0.22, { Transparency = 1 })
				elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
					UIKit.tween(d, 0.22, { BackgroundTransparency = 1 })
				end
			end
			t.Completed:Wait()
			if row.Parent then
				row:Destroy()
				rows -= 1
			end
		end
	end)
end

local function clockText(left: number): string
	local s = math.max(0, math.ceil(left))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s % 3600) // 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

local function stepCountdown()
	local untilT = State.get("CountdownUntil")
	local left = if type(untilT) == "number" then untilT - workspace:GetServerTimeNow() else 0
	if left <= 0 then
		if clock then
			clock.root:Destroy()
			clock = nil
		end
		return
	end
	local g = ensureGui()
	if not clock then
		local phone = g.AbsoluteSize.Y < 520
		local root = frame(list, { Name = "Countdown", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = -1 })
		UIKit.list(root, "y", 0, Enum.HorizontalAlignment.Center)
		local titleS, numS = if phone then 12 else 18, if phone then 26 else 40
		local t = label(root, "ADMIN ABUSE", titleS, F.display, Color3.fromRGB(255, 96, 100), {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = Color3.fromRGB(60, 8, 12), TextStrokeTransparency = 0,
		})
		t.TextSize = titleS
		local n = label(root, "", numS, F.display, C.white, {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = C.black, TextStrokeTransparency = 0,
		})
		n.TextSize = numS
		clock = { root = root, num = n }
	end
	local text = clockText(left)
	if clock.num.Text ~= text then
		clock.num.Text = text
	end
end

-- The chip beside the cash bar: the cash icon, x2, the time left.
local function stepChip()
	local UI: any = nil
	pcall(function()
		UI = require(script.Parent:WaitForChild("UIController") :: any)
	end)
	local bar = UI and UI.hud and UI.hud.cashBar
	local left = State.cashLeft()
	if left <= 0 or not bar then
		if chip then
			chip.root:Destroy()
			chip = nil
		end
		return
	end
	if chip and chip.bar ~= bar then
		chip.root:Destroy() -- the HUD was rebuilt
		chip = nil
	end
	local mult = State.cashMulti()
	if not chip then
		local h = bar.Size.Y.Offset
		local gold = Color3.fromRGB(255, 214, 90)
		local root = frame(bar, {
			Name = "AdminCashChip", BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal,
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 0.5, 0), Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X,
		})
		corner(root, bar:FindFirstChildOfClass("UICorner") and bar:FindFirstChildOfClass("UICorner").CornerRadius.Offset or 8)
		local st = UIKit.stroke(root, Color3.fromRGB(150, 118, 30), 1.5)
		pcall(function()
			(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
		end)
		UIKit.pad(root, math.floor(h * 0.25), math.floor(h * 0.35), 0, 0)
		UIKit.list(root, "x", math.floor(h * 0.15), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = ProgressConfig.Icons.cash or ""
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Size = UDim2.fromOffset(math.floor(h * 0.68), math.floor(h * 0.68))
		icon.LayoutOrder = 1
		icon.Parent = root
		local fs = math.max(9, math.floor(h * 0.46))
		local m = label(root, "", fs, F.display, gold, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		m.TextSize = fs
		local tl = label(root, "", fs, F.display, C.white, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		tl.TextSize = fs
		chip = { root = root, bar = bar, mult = m, time = tl }
	end
	local ms = "x" .. tostring(math.floor(mult * 10 + 0.5) / 10)
	if chip.mult.Text ~= ms then
		chip.mult.Text = ms
	end
	local ts = clockText(left)
	if chip.time.Text ~= ts then
		chip.time.Text = ts
	end
	-- the last 10 s pulse
	chip.time.TextColor3 = if left < 10 and math.floor(left * 2) % 2 == 0 then Color3.fromRGB(255, 96, 100) else C.white
end

function Banner.step()
	local mode = player:GetAttribute("ClientMode")
	local g = gui
	local film = mode == "AdminCine"
	if g and g.Enabled == film then
		g.Enabled = not film
	end
	stepCountdown()
	stepChip()
end

function Banner.chipInfo(): any
	return if chip then { text = chip.mult.Text .. " " .. chip.time.Text, abs = chip.root.AbsolutePosition, size = chip.root.AbsoluteSize } else nil
end

return Banner
