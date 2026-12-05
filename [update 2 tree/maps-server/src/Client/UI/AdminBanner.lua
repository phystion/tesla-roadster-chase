--!strict
-- AdminBanner: what every player sees from Admin Abuse apart from the film.
--   * An announcement: the admin's head in a circle, their name with Roblox's verified badge, the message (user: "use a circle
--     around the head though and no verity", "add verified checkmark to name"). The name decodes, the badge pops, then the words
--     are typed and decoded behind a block cursor (user: "typing animation and reveals kind of like a secret agent"). Own
--     ScreenGui, top centre, up to three at a time, never over the film. As wide as its words, as tall as they need.
--   * The countdown: ADMIN ABUSE over a clock, top centre.
--   * The $ multiplier's timer: a chip beside the cash bar (it lives in the bar's own frame, so it hides and moves with the HUD,
--     and the bar itself never moves).
--   AdminBanner.announce(byId, byName, text, verified?) ; AdminBanner.step() (4 times a second, the controller's loop)
-- Every size here follows the screen (user: "make sure all of the admin abuse stuff is [scaled]. right now on mobile its way too
-- big"): sizeOf(design, least) is a size on a 1280 x 720 screen, kept at `least` so a phone can read it. The chip sits in the HUD's own
-- bar, so the HUD's scale takes it.
-- (11-07, user: "make the admin abuse text smaller on mobile -> long texts should also go down and not be one big line since it covers
-- a lot on mobile".) Phones: smaller (the least sizes: message 12 -> 10, name 10 -> 9, the row 38 -> 32 tall). Every device: a message
-- wraps at LINE_CHARS letters a line (it was one line up to 62 % of the screen), the row as wide as its longest line, as tall as its
-- lines. The stack keeps off the HUD's buttons and drive controls (room(): the buttons beside it narrow it, the ones it would meet
-- above start it lower, the ones under it are its floor): when the rows don't fit over that floor the oldest goes early (always one).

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
local seq = 0 -- (the rows' order: oldest first)
local thumbs: { [number]: string } = {}
local announceSound: Sound? = nil
local typeSound: Sound? = nil

local VERIFIED = utf8.char(0xE000) -- Roblox's own verified badge, drawn by the font (Cedar_RB, the only admin, holds the real one)
local MONO = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
local MONO_MEASURE = Enum.Font.RobotoMono -- the same letter widths, for measuring
local NOISE = "ABCDEFGHKLMNPRSTUVXYZ0123456789#$%*+=/"

Banner.debugScreen = nil :: Vector2? -- tools/ui_preview: draw for a screen of this size
Banner.debugHud = nil :: any -- checks: the HUD to keep clear of (else UIController's)

local LINE_CHARS = 44 -- a long message wraps at this many letters a line (RobotoMono: every letter one width)
local TOP = 4 -- px under Roblox's bar
local GAP = 8 -- px kept between the stack and a HUD button
local STACK_GAP = 6 -- the stack's own spacing
-- the HUD's buttons and drive controls (Hud.getElement's names); readouts (cash, speed, the air bar, the chase panel) may be under it
local AVOID = { "shop", "quests", "settings", "crew", "races", "reward", "police", "radio", "exit", "camera", "minimap", "boost", "fly",
	"steer", "gas", "brake", "enter", "callcar", "picker" }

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

---------------------------------------------------------------------------------------------
-- The room: the HUD's shown buttons, in this gui's px (AbsolutePosition is one space for every ScreenGui).
---------------------------------------------------------------------------------------------
local function shownOnScreen(o: Instance): boolean
	local n: Instance? = o
	while n do
		if n:IsA("GuiObject") then
			if not (n :: GuiObject).Visible then
				return false
			end
		elseif n:IsA("LayerCollector") then
			return (n :: any).Enabled == true
		end
		n = n.Parent
	end
	return false
end

local function hudBoxes(g: any): { { number } }
	local hud = Banner.debugHud
	if not hud then
		local ok, UI = pcall(function(): any
			local m = script.Parent:FindFirstChild("UIController")
			return if m then require(m :: ModuleScript) else nil
		end)
		hud = ok and UI and UI.hud
	end
	local out = {}
	if not hud or type(hud.getElement) ~= "function" then
		return out
	end
	local origin = g.AbsolutePosition
	for _, name in AVOID do
		local ok, o = pcall(hud.getElement, hud, name)
		if ok and typeof(o) == "Instance" and shownOnScreen(o) then
			local p, s = o.AbsolutePosition - origin, o.AbsoluteSize
			if s.X > 1 and s.Y > 1 then
				table.insert(out, { p.X, p.Y, p.X + s.X, p.Y + s.Y })
			end
		end
	end
	return out
end

-- half: how far either side of the centre a row may reach (the buttons beside the stack); then, for rows `width` wide: top (under
-- the buttons it would meet up there: the top-right row on tablets / PC reaches under Roblox's bar) and bottom (the buttons under it)
local function room(g: any, width: number?): (number, number, number)
	local size = screenOf(g)
	local cx = size.X / 2
	local half, top, bottom = cx, TOP, size.Y
	-- (2026-11-13: under an event's bar at the top centre, the last event's or the MONEY RUN's, never over it: its bottom edge is the
	-- player attribute AdminRunBottom, screen px, the one the HUD's caught bar reads)
	local barBottom = player:GetAttribute("AdminRunBottom")
	if type(barBottom) == "number" then
		top = math.max(top, barBottom - g.AbsolutePosition.Y + GAP)
	end
	local boxes = hudBoxes(g)
	local upper, lower = {}, {}
	for _, b in boxes do
		local beside = b[4] > TOP + 32 and (b[2] + b[4]) / 2 < size.Y * 0.5
		if beside and b[3] <= cx then
			half = math.min(half, cx - b[3] - GAP)
		elseif beside and b[1] >= cx then
			half = math.min(half, b[1] - cx - GAP)
		elseif (b[2] + b[4]) / 2 < size.Y * 0.5 then
			table.insert(upper, b)
		else
			table.insert(lower, b)
		end
	end
	local w = math.min(width or half * 2, half * 2)
	local x0, x1 = cx - w / 2, cx + w / 2
	for _, b in upper do
		if b[1] < x1 + GAP and b[3] > x0 - GAP then
			top = math.max(top, b[4] + GAP)
		end
	end
	for _, b in lower do
		if b[1] < x1 + GAP and b[3] > x0 - GAP and b[2] > top then
			bottom = math.min(bottom, b[2] - GAP)
		end
	end
	return math.max(0, half), top, bottom
end
Banner.room = room

-- The stack over its floor: placed under the buttons above it, and the oldest rows go while it reaches past the buttons under it.
local function fit()
	local g, l = gui, list
	if not g or not l then
		return
	end
	local rowsNow, widest, total = {}, 0, 0
	for _, c in l:GetChildren() do
		if c:IsA("Frame") and c.Name == "Row" then
			table.insert(rowsNow, c)
			widest = math.max(widest, c.Size.X.Offset)
			total += c.Size.Y.Offset
		end
	end
	local clockH = if clock and clock.root.Parent then clock.root.AbsoluteSize.Y else 0
	if clock then
		widest = math.max(widest, clock.root.AbsoluteSize.X)
	end
	if #rowsNow == 0 and clockH == 0 then
		return
	end
	local _, top, bottom = room(g, widest)
	local y = UDim2.new(0.5, 0, 0, top)
	if l.Position ~= y then
		l.Position = y
	end
	table.sort(rowsNow, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local count = #rowsNow + (if clockH > 0 then 1 else 0)
	local height = clockH + total + STACK_GAP * math.max(0, count - 1)
	local i = 1
	while height > bottom - top and #rowsNow - i >= 1 do
		local old = rowsNow[i]
		height -= old.Size.Y.Offset + STACK_GAP
		old:Destroy()
		rows -= 1
		i += 1
	end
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

function Banner.announce(byId: any, byName: any, text: any, verified: any)
	if type(text) ~= "string" or text == "" then
		return
	end
	-- Roblox's verified badge only when the server says its sender has one (11-06: in the [TEST] game everyone may send)
	local showBadge = verified == true
	local g = ensureGui()
	local k = screenK(g)
	local h = sizeOf(52, 32, k) -- a one line row's height (phones 32: was 38)
	local head = math.floor(h * 0.8)
	local padL, padR, gapW = math.floor(h * 0.1), math.floor(h * 0.4), math.floor(h * 0.2)
	local name = tostring(byName or "")
	local nameSize = math.floor(sizeOf(13, 9, k) * UIKit.textK + 0.5) -- (phones 9: was 10)
	local msgSize = math.floor(sizeOf(16, 10, k) * UIKit.textK + 0.5) -- (phones 10: was 12)
	local badgeSize = math.floor(nameSize * 1.3)
	-- the row: as wide as its words, up to 62 % of the screen, and as many lines tall as they need at this size
	local nameLine = math.ceil(nameSize * 1.35)
	local far = Vector2.new(100000, 100000)
	local nameW = TextService:GetTextSize(name, nameSize, F.display, far).X + (if showBadge then badgeSize * 1.6 else 0)
	local textW = TextService:GetTextSize(text .. " ", msgSize, MONO_MEASURE, far).X
	-- the words' width: LINE_CHARS letters at most, up to 62 % of the screen, inside the room the HUD's buttons beside it leave; the
	-- row then as wide as its longest line (TextService wraps as the label will: the same width, font and size)
	local half = room(g)
	local charW = TextService:GetTextSize("0000000000", msgSize, MONO_MEASURE, far).X / 10
	local fits = math.floor(math.min(screenOf(g).X * 0.62, half * 2)) - padL - padR - head - gapW
	local limit = math.max(charW * 8, math.min(math.ceil(charW * LINE_CHARS) + 2, fits))
	local wrapped = if textW + 2 <= limit then textW else TextService:GetTextSize(text .. " ", msgSize, MONO_MEASURE, Vector2.new(limit - 1, 100000)).X
	local wordsW = math.ceil(math.min(math.max(nameW, wrapped) + 2, limit))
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
	seq += 1
	local row = frame(list, {
		Name = "Row", BackgroundTransparency = 0.08, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(rowW, rowH), LayoutOrder = seq + 1,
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
		Visible = showBadge,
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
	fit() -- (over the HUD's buttons under it: the oldest goes)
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

-- The MONEY DROP's clock (2026-11-13; Shared/AdminAbuse/DropConfig), under the countdown and drawn like it: its name, the time left
-- and, once this player has picked a bag up, what they have collected. When the drop ends their total stays up DropConfig.EndHold s.
local DropConfig: any = nil
local drop: any = nil -- { root, title, num, sum }
local dropWas: { id: string, total: number, endedAt: number? } = { id = "", total = 0 }
local function stepDrop()
	if DropConfig == nil then
		local ok, mod = pcall(function(): any
			return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("AdminAbuse"):WaitForChild("DropConfig"))
		end)
		DropConfig = if ok and type(mod) == "table" then mod else false
	end
	if not DropConfig then
		return
	end
	local id, from, untilT = State.get("DropId"), State.get("DropFrom"), State.get("DropUntil")
	local now = workspace:GetServerTimeNow()
	local on = type(id) == "string" and id ~= "" and type(from) == "number" and type(untilT) == "number" and now >= from and now < untilT
	local total = tonumber(player:GetAttribute("DropCash")) or 0
	if on then
		dropWas = { id = id :: string, total = total }
	elseif dropWas.id ~= "" and not dropWas.endedAt then
		dropWas.endedAt = os.clock()
	end
	local held = not on and dropWas.endedAt ~= nil and os.clock() - dropWas.endedAt < DropConfig.EndHold and dropWas.total > 0
	if not on and not held then
		if dropWas.endedAt and os.clock() - dropWas.endedAt >= DropConfig.EndHold then
			dropWas = { id = "", total = 0 }
		end
		if drop then
			drop.root:Destroy()
			drop = nil
		end
		return
	end
	local g = ensureGui()
	if not drop then
		local root = frame(list, { Name = "MoneyDrop", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 0 })
		UIKit.list(root, "y", 0, Enum.HorizontalAlignment.Center)
		local t = label(root, DropConfig.Title, 10, F.display, DropConfig.TitleColor, {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = DropConfig.TitleEdge, TextStrokeTransparency = 0,
		})
		local n = label(root, "", 18, F.display, C.white, {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = C.black, TextStrokeTransparency = 0,
		})
		local s = label(root, "", 12, F.display, DropConfig.TitleColor, {
			AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 3, TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = DropConfig.TitleEdge, TextStrokeTransparency = 0,
		})
		drop = { root = root, title = t, num = n, sum = s }
	end
	local k = screenK(g)
	local titleS, numS, sumS = sizeOf(16, 10, k), sizeOf(36, 18, k), sizeOf(22, 12, k)
	if drop.title.TextSize ~= titleS then
		drop.title.TextSize = titleS
	end
	if drop.num.TextSize ~= numS then
		drop.num.TextSize = numS
	end
	if drop.sum.TextSize ~= sumS then
		drop.sum.TextSize = sumS
	end
	local shownTotal = if on then total else dropWas.total
	local text = if on then clockText((untilT :: number) - now) else ""
	if drop.num.Text ~= text then
		drop.num.Text = text
	end
	if drop.num.Visible ~= on then
		drop.num.Visible = on
	end
	local sum = if shownTotal > 0 then "+" .. DropConfig.money(shownTotal) else ""
	if drop.sum.Text ~= sum then
		drop.sum.Text = sum
	end
	if drop.sum.Visible ~= (sum ~= "") then
		drop.sum.Visible = sum ~= ""
	end
end

-- The chip beside the cash bar: the cash icon, x2, the time left. UI/CashChips draws it (2026-11-07: in one row with a reward
-- code's timed boost, so the two never overlap; the same look as before).
local CashChips: any = nil
local function stepChip()
	if CashChips == nil then
		local m = script.Parent:FindFirstChild("CashChips")
		local ok, mod = pcall(function(): any
			return if m then require(m :: ModuleScript) else nil
		end)
		CashChips = if ok and type(mod) == "table" then mod else false
	end
	if not CashChips then
		return
	end
	local UI: any = nil
	pcall(function()
		UI = require(script.Parent:WaitForChild("UIController") :: any)
	end)
	local bar = UI and UI.hud and UI.hud.cashBar
	-- (its announcement is a message, sent by the server as the boost starts: AdminAbuseService boostText)
	CashChips.step(bar, "Admin", State.cashMulti(), State.cashLeft(), 1)
end

function Banner.step()
	local mode = player:GetAttribute("ClientMode")
	local g = gui
	local film = mode == "AdminCine"
	if g and g.Enabled == film then
		g.Enabled = not film
	end
	stepCountdown()
	local okDrop, errDrop = pcall(stepDrop)
	if not okDrop then
		warn("[AdminAbuse] drop clock:", errDrop)
	end
	fit()
	stepChip()
end

function Banner.chipInfo(): any
	return if CashChips then CashChips.info("Admin") else nil
end

return Banner
