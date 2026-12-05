--!strict
-- AdminBanner: what every player sees from Admin Abuse apart from the film.
--   * An announcement: the admin's head in a circle, their name with Roblox's verified badge, the message (user: "use a circle
--     around the head though and no verity", "add verified checkmark to name"). The name decodes, the badge pops, then the words
--     are typed and decoded behind a block cursor (user: "typing animation and reveals kind of like a secret agent"). Own
--     ScreenGui, top centre, up to three at a time, never over the film. As wide as its words, as tall as they need.
--   * The countdown: ADMIN ABUSE over a clock, top centre.
--   * The $ multiplier's timer: a chip beside the cash bar (it lives in the bar's own frame, so it hides and moves with the HUD,
--     and the bar itself never moves).
--   AdminBanner.announce(byId, byName, text) ; AdminBanner.step() (4 times a second, the controller's loop)
-- Every size here follows the screen (user: "make sure all of the admin abuse stuff is [scaled]. right now on mobile its way too
-- big"): sizeOf(design, least) is a size on a 1280 x 720 screen, kept at `least` so a phone can read it. The chip sits in the HUD's own
-- bar, so the HUD's scale takes it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TextService = game:GetService("TextService")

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
local typeSound: Sound? = nil

local VERIFIED = utf8.char(0xE000) -- Roblox's own verified badge, drawn by the font (Cedar_RB, the only admin, holds the real one)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local MONO_MEASURE = Enum.Font.RobotoMono -- the same letter widths, for measuring
local NOISE = "ABCDEFGHKLMNPRSTUVXYZ0123456789#$%*+=/"

Banner.debugScreen = nil :: Vector2? -- tools/ui_preview: draw for a screen of this size

local function screenOf(g: ScreenGui): Vector2
	return Banner.debugScreen or g.AbsoluteSize
end

-- 1 = a 1280 x 720 screen; 4K keeps the 1080p proportions, as the HUD's own scale does
local function screenK(g: ScreenGui): number
	local size = screenOf(g)
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.3, 3.2)
end

local function sizeOf(design: number, least: number, k: number): number
	return math.floor(math.max(least, design * k) + 0.5)
end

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

---------------------------------------------------------------------------------------------
-- The typing. A label always holds the whole text, the part not typed yet unseen, so its lines wrap from the first letter as
-- they will at the last and nothing jumps. RichText: a block cursor is a <mark> over a letter's own width, on any letter.
---------------------------------------------------------------------------------------------
local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&apos;" }
local function esc(s: string): string
	return (string.gsub(s, "[&<>\"']", ESCAPES))
end

local function lettersOf(text: string): { string }
	local out = {}
	local ok = pcall(function()
		for first, last in utf8.graphemes(text) do
			table.insert(out, string.sub(text, first, last))
		end
	end)
	return if ok and #out > 0 then out else string.split(text, "")
end

local function noise(letter: string): string
	if letter == " " then
		return letter -- (the words keep wrapping where they will)
	end
	local i = math.random(#NOISE)
	return string.sub(NOISE, i, i)
end

-- settled letters as they are, up to typed still scrambled, a block on the next one, the rest there but unseen
local function typedText(cells: { string }, settled: number, typed: number, cursor: boolean, color: string): string
	local out = esc(table.concat(cells, "", 1, settled))
	if typed > settled then
		local tail = {}
		for i = settled + 1, typed do
			tail[#tail + 1] = noise(cells[i])
		end
		out ..= '<font color="' .. color .. '">' .. esc(table.concat(tail)) .. "</font>"
	end
	local at = typed + 1
	if cursor and cells[at] then
		out ..= '<mark color="' .. color .. '"><font transparency="1">' .. esc(cells[at]) .. "</font></mark>"
		at += 1
	end
	if cells[at] then
		out ..= '<font transparency="1">' .. esc(table.concat(cells, "", at)) .. "</font>"
	end
	return out
end

local function keyTick()
	local g = gui
	if not g or not g.Enabled then
		return -- (the film's on)
	end
	if not typeSound then
		local s = Instance.new("Sound")
		s.Name = "AdminType"
		s.SoundId = Config.TypeSound.id
		s.Volume = Config.TypeSound.volume
		s.Parent = SoundService
		typeSound = s
	end
	local s = typeSound :: Sound
	s.PlaybackSpeed = Config.TypeSound.pitch * (0.92 + math.random() * 0.16)
	s.TimePosition = 0
	s:Play()
end

-- Types into a label over `seconds`; each letter stays scrambled `scramble` s after it lands. Yields until it's done.
local function typeOut(lbl: any, cells: { string }, count: number, seconds: number, scramble: number, cursor: boolean, color: string, ticks: boolean)
	local t0 = os.clock()
	local nextNoise, lastTyped, lastTick = 0, -1, 0
	while lbl.Parent do
		local t = os.clock() - t0
		if t >= seconds + scramble then
			break
		end
		local typed = math.min(count, math.floor(t / seconds * count))
		local settled = math.clamp(math.floor((t - scramble) / seconds * count), 0, count)
		if t >= nextNoise or typed ~= lastTyped then
			nextNoise = t + 0.05
			lastTyped = typed
			lbl.Text = typedText(cells, settled, typed, cursor, color)
		end
		if ticks and typed >= lastTick + 2 then
			lastTick = typed
			keyTick()
		end
		task.wait()
	end
	lbl.Text = typedText(cells, count, count, cursor, color)
end

local function fadeOut(row: any, scale: any)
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

function Banner.announce(byId: any, byName: any, text: any)
	if type(text) ~= "string" or text == "" then
		return
	end
	local g = ensureGui()
	local k = screenK(g)
	local h = sizeOf(52, 38, k) -- a one line row's height
	local head = math.floor(h * 0.8)
	local padL, padR, gapW = math.floor(h * 0.1), math.floor(h * 0.4), math.floor(h * 0.2)
	local name = tostring(byName or "")
	local nameSize = math.floor(sizeOf(13, 10, k) * UIKit.textK + 0.5)
	local msgSize = math.floor(sizeOf(16, 12, k) * UIKit.textK + 0.5)
	local badgeSize = math.floor(nameSize * 1.3)
	-- the row: as wide as its words, up to 62 % of the screen, and as many lines tall as they need at this size
	local nameLine = math.ceil(nameSize * 1.35)
	local far = Vector2.new(100000, 100000)
	local nameW = TextService:GetTextSize(name, nameSize, F.display, far).X + badgeSize * 1.6
	local textW = TextService:GetTextSize(text .. " ", msgSize, MONO_MEASURE, far).X
	local room = math.floor(screenOf(g).X * 0.62) - padL - padR - head - gapW
	local wordsW = math.ceil(math.min(math.max(nameW, textW) + 2, room))
	local msgH = math.ceil(TextService:GetTextSize(text .. " ", msgSize, MONO_MEASURE, Vector2.new(wordsW - 1, 100000)).Y)
	local rowW = padL + head + gapW + wordsW + padR
	local rowH = math.max(h, nameLine + msgH + math.floor(h * 0.22))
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
		Name = "Row", BackgroundTransparency = 0.08, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(rowW, rowH), LayoutOrder = os.time() % 100000,
	})
	rows += 1
	corner(row, math.floor(h * 0.5))
	local rs = UIKit.stroke(row, Color3.fromRGB(70, 76, 88), 1.5)
	pcall(function()
		(rs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	-- the lightbar along the bottom: red and blue
	local inner = frame(row, { Name = "Inner", Size = UDim2.fromScale(1, 1) })
	UIKit.pad(inner, padL, padR, 0, 0)
	UIKit.list(inner, "x", gapW, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local disc = Banner.drawHead(inner, head, tonumber(byId) or 0)
	disc.LayoutOrder = 1
	local words = frame(inner, { Name = "Words", Size = UDim2.fromOffset(wordsW, nameLine + msgH), LayoutOrder = 2 })
	-- the name, its badge just after it
	local who = frame(words, { Name = "Who", Size = UDim2.new(1, 0, 0, nameLine) })
	UIKit.list(who, "x", math.floor(nameSize * 0.35), Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local nameCells = lettersOf(name)
	local by = label(who, "", nameSize, F.display, C.cyan, {
		Name = "By", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, RichText = true,
	})
	by.TextSize = nameSize
	by.Text = typedText(nameCells, 0, 0, false, "#FFFFFF")
	local badge = label(who, VERIFIED, badgeSize, F.body, C.white, {
		Name = "Verified", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, TextTransparency = 1,
	})
	badge.TextSize = badgeSize
	local badgeScale = Instance.new("UIScale")
	badgeScale.Scale = 0.2
	badgeScale.Parent = badge
	-- the message: one size for the whole text (typed letter by letter, it can't scale itself)
	local cells = lettersOf(text)
	local count = #cells
	table.insert(cells, " ") -- the cursor's cell after the last letter: there from the start, so it can't move a line
	local msg = label(words, "", msgSize, F.body, C.white, {
		Name = "Text", Size = UDim2.new(1, 0, 0, msgH), Position = UDim2.fromOffset(0, nameLine), TextWrapped = true, RichText = true,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	msg.TextSize = msgSize
	msg.FontFace = MONO
	msg.Text = typedText(cells, 0, 0, true, "#5FE3FF")
	-- in: drops and grows; out: fades up
	local scale = Instance.new("UIScale")
	scale.Scale = 0.7
	scale.Parent = row
	UIKit.tween(scale, 0.28, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if not announceSound then
		local s = Instance.new("Sound")
		s.Name = "AdminAnnounce"
		s.SoundId = Config.AnnounceSound.id
		s.Volume = Config.AnnounceSound.volume
		s.Parent = SoundService
		announceSound = s
	end
	(announceSound :: Sound):Play()
	local T = Config.Typing
	local typing = math.clamp(count / T.PerSecond, T.MinTime, T.MaxTime)
	task.spawn(function()
		typeOut(by, nameCells, #nameCells, T.NameTime, 0.12, false, "#FFFFFF", false)
		if row.Parent then
			badge.TextTransparency = 0
			UIKit.tween(badgeScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		task.wait(0.1)
		typeOut(msg, cells, count, typing, T.Scramble, true, "#5FE3FF", true)
		-- all there: the cursor blinks until it goes
		local hold = math.max(Config.MessageHold, Config.MessageTime - T.NameTime - typing)
		local t0 = os.clock()
		local on = true
		while row.Parent and os.clock() - t0 < hold do
			task.wait(0.28)
			on = not on
			msg.Text = typedText(cells, count, count, on, "#5FE3FF")
		end
		if row.Parent then
			msg.Text = typedText(cells, count, count, false, "#5FE3FF")
			fadeOut(row, scale)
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
		local root = frame(list, { Name = "Countdown", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = -1 })
		UIKit.list(root, "y", 0, Enum.HorizontalAlignment.Center)
		local t = label(root, "ADMIN ABUSE", 10, F.display, Color3.fromRGB(255, 96, 100), {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = Color3.fromRGB(60, 8, 12), TextStrokeTransparency = 0,
		})
		local n = label(root, "", 18, F.display, C.white, {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = C.black, TextStrokeTransparency = 0,
		})
		clock = { root = root, title = t, num = n }
	end
	-- (every step: the screen can change while it runs)
	local k = screenK(g)
	local titleS, numS = sizeOf(16, 10, k), sizeOf(36, 18, k)
	if clock.title.TextSize ~= titleS then
		clock.title.TextSize = titleS
	end
	if clock.num.TextSize ~= numS then
		clock.num.TextSize = numS
	end
	local text = clockText(left)
	if clock.num.Text ~= text then
		clock.num.Text = text
	end
end

-- A $ multiplier just switched on (user 11-06: "for 2x cash multipliers add a text that states x2 Cash for x time activated or something"): a row in
-- the stack at the top, "x2 CASH" and "FOR 5 MIN · ACTIVATED" (or "ON · 3:12 LEFT" for someone who came in after it started), for Toast s. The chip
-- by the cash bar keeps the time.
local CASH_TOAST = 4.5
local lastCashFrom: any = nil
local function lengthText(s: number): string
	s = math.max(0, math.floor(s + 0.5))
	if s >= 60 and s % 60 == 0 then
		return tostring(s // 60) .. " MIN"
	elseif s < 60 then
		return tostring(s) .. " SEC"
	end
	return clockText(s)
end

local function cashToast(mult: number, total: number, left: number, fresh: boolean)
	local g = ensureGui()
	local k = screenK(g)
	local h = sizeOf(56, 40, k)
	local gold = Color3.fromRGB(255, 214, 90)
	local fill = Color3.fromRGB(52, 40, 10)
	local row = frame(list, {
		Name = "CashToast", BackgroundTransparency = 0.05, BackgroundColor3 = fill, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = os.time() % 100000,
	})
	rows += 1
	corner(row, math.floor(h * 0.5))
	local rs = UIKit.stroke(row, Color3.fromRGB(30, 23, 6), math.max(2, math.floor(h * 0.05)))
	pcall(function()
		(rs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	local scale = Instance.new("UIScale")
	scale.Scale = 0.8
	scale.Parent = row
	UIKit.pad(row, math.floor(h * 0.18), math.floor(h * 0.5), 0, 0)
	UIKit.list(row, "x", math.floor(h * 0.2), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Image = ProgressConfig.Icons.cash or ""
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(math.floor(h * 0.78), math.floor(h * 0.78))
	icon.LayoutOrder = 1
	icon.Parent = row
	local words = frame(row, { Name = "Words", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2 })
	UIKit.list(words, "y", 0, Enum.HorizontalAlignment.Left)
	local bigS, smallS = math.floor(h * 0.42), math.max(9, math.floor(h * 0.24))
	local big = label(words, "x" .. tostring(math.floor(mult * 10 + 0.5) / 10) .. " CASH", bigS, F.display, gold, {
		Name = "Title", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1,
		TextStrokeColor3 = Color3.fromRGB(40, 30, 6), TextStrokeTransparency = 0,
	})
	big.TextSize = bigS
	local sub = label(words, if fresh then "FOR " .. lengthText(total) .. "  ·  ACTIVATED" else "ON  ·  " .. clockText(left) .. " LEFT", smallS, F.label, C.white, {
		Name = "Sub", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2,
	})
	sub.TextSize = smallS
	UIKit.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	pcall(function()
		if announceSound then
			announceSound:Play()
		end
	end)
	task.delay(CASH_TOAST, function()
		if row.Parent then
			fadeOut(row, scale)
		end
	end)
end
Banner.cashToast = cashToast

-- The chip beside the cash bar: the cash icon, x2, the time left.
local function stepChip()
	local UI: any = nil
	pcall(function()
		UI = require(script.Parent:WaitForChild("UIController") :: any)
	end)
	local bar = UI and UI.hud and UI.hud.cashBar
	local left = State.cashLeft()
	-- a new $ multiplier: say so once (just switched on, or already on as this player arrives)
	local from = State.get("CashFrom")
	if left > 0 and from ~= lastCashFrom then
		lastCashFrom = from
		local untilT = State.get("CashUntil")
		local total = if type(untilT) == "number" and type(from) == "number" then untilT - from else left
		local fresh = type(from) ~= "number" or workspace:GetServerTimeNow() - from < 5
		pcall(cashToast, State.cashMulti(), total, left, fresh)
	elseif left <= 0 then
		lastCashFrom = nil
	end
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
