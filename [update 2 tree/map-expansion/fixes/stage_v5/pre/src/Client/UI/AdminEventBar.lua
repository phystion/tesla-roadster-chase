--!strict
-- AdminEventBar: the bar across the top of the screen during Admin Abuse's MONEY RUN (2026-11-13; Shared/AdminAbuse/EventConfig),
-- built like the last event's (UI/AdminRunBar: the same screen scale, least sizes, fill and row of rewards). Top to bottom:
--   * the title, as the last event's bar said RUN FROM THE CIA (2026-11-14, user: "like in the first run from cia make it say COLLECT
--     THE MONEYBAGS"): EventConfig.BarTitle, the same place, size and weight, its golds running through it, a dark amber edge; a size
--     smaller, a px at a time, wherever it would be wider than the bar
--   * the bags the whole game has picked up over the goal, in short ("112.4K / 200K" since 2026-11-21; "/ 1M" before), at the bar's right end
--   * THE SHARED BAR: a rounded bar, the goal end to end, filling in running orange and gold; the fill is the whole bar's shape cut off
--     where the count is (a transparency step in the same gradient), a lip under it, an outline over it (a darker shade of what it goes
--     round: the fill's amber up to the count, the track's brown after), a light along the top; a line at each shared mark and under
--     the bar one row of rewards, each in a ringed circle with its icon (cash, the crate's art, the prize at the end), what it gives
--     under it: dim until the count reaches it, the next one pulsing, reached ones gold; a mark pops as it is reached
--   * UNDER THE BAR: the game-wide clock, centred: a clock, ENDS IN, the time left (2026-11-14, user: "for the actual game remove
--     the hud/ui under the bar, and add the Ends in timer. remove the event": until then their own timer stood here (a siren, the
--     time since their go began, the next own reward and the paint with their times) and the clock, as EVENT ENDS IN, sat small
--     over the bar's left end). Their own rewards are still paid and said by the line below; only the row is gone.
--   * a line that says what a mark just gave (a shared one: EVERYONE and what; an own one: what)
-- Its colours are EventConfig.Theme (2026-11-14, user: "make it orange yellow themed"): the money bags' gold and a warm orange, dark
-- amber and brown edges. The last event's bar keeps its own.
--   Bar.show() / Bar.hide() / Bar.shown() / Bar.set({ untilT, total, goal, go, own, shared }) / Bar.toast(text) / Bar.step(dt)
--   (step: every frame while shown). Bar.debugScreen / Bar.debugParent / Bar.now: tools (a screen size, a frame to build in, a clock).
-- Its bottom edge is the player attribute AdminRunBottom (screen px), as the last event's bar: the HUD's caught bar, its popups and
-- the notices go under it.
-- RING RUN 2026-11-27 (contract A2b "C", design reports/A2_design.md 1.4, report reports/A2b_C.md): ONE BAR, TWO EVENTS. The
-- bar is drawn from a SPEC: Bar.show(spec?) with no spec = the MONEY RUN's (moneySpec below: exactly what this file drew
-- before, every value read from EventConfig / EventRules as it was); RING RUN's is SkyConfig.barSpec() (S's: the title FLY
-- THROUGH THE RINGS, its sky theme in EventConfig.Theme's key names, its marks at markNeed(i) / goal, a ring glyph drawn from
-- frames by the count, the 3D SKY RING wheel as its last reward: UI/ItemPreview "Rims", else the garage's RIMS icon). A spec
-- with need(i, goal) re-lays its marks when the goal changes (the server's SkyGoal). Bar.spec() -> the spec on screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local RunBar = require(script.Parent:WaitForChild("AdminRunBar")) :: any
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local E = require(AA:WaitForChild("EventConfig"))
local Rules = require(AA:WaitForChild("EventRules"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label
local K = RunBar.kit

local Bar = {}
Bar.debugScreen = nil :: Vector2? -- tools: draw for a screen of this size
Bar.debugParent = nil :: Instance? -- tools: build in this frame, not a ScreenGui of the player's
Bar.now = function(): number
	return workspace:GetServerTimeNow()
end

local player = Players.LocalPlayer
local gui: Instance? = nil
local ui: any = nil
local builtFor = Vector2.zero
local builtGoal = 0 -- RING RUN 2026-11-27: the goal the marks were laid for (a spec with need() re-lays them on a new goal)
local phase = 0
local acc = 0
local data = { untilT = 0, total = 0, goal = 1, go = nil :: number?, own = 0, shared = 0 }
local shownK = 0 -- the fill, 0..1
local shownTotal = 0 -- the count as drawn (it runs up to the real one)
local reachedWas = 0

-- the event's colours (EventConfig.Theme): the bags' gold and a warm orange; every edge a darker shade of what it goes round
-- (RING RUN 2026-11-27: the spec's theme, the same keys; set by useSpec before each build)
local T = E.Theme
local GOLD = T.Yellow
local DEEP = T.Orange
local EDGE = T.Edge -- round the gold: the fill, a reached mark, the gold words
local TRACK = T.Track
local TRACK_EDGE = T.TrackEdge -- round the empty track
local TEXT = T.Text -- the light words
local TEXT_EDGE = T.TextEdge -- round them
local DIM = T.Dim
local RING = T.Ring -- the light round a mark not reached yet (as the last bar's white rings: what shows it against a night sky)

-- RING RUN 2026-11-27: THE SPEC. The MONEY RUN's is built from EventConfig / EventRules exactly as this file read them before:
--   kind, title, theme, marks ({ at = share of the goal, cash | crate | paint | wing | boost | rims }), need(i, goal)? (a spec
--   with it places mark i at need / goal and re-lays them when the goal changes), passed(total, goal) -> marks reached,
--   short(n, fixed?) -> text, countIcon (an image; "" with countGlyph = "ring" = a ring drawn from frames), clockIcon,
--   clock(s)?, isPrize(m), prizeLabel, prizeImage / rimsId / rimsSlot (the rims prize)
local function moneySpec(): any
	return {
		kind = "money", title = E.BarTitle, theme = E.Theme, marks = E.Shared.Marks,
		passed = function(total: number): number
			return Rules.sharedPassed(total)
		end,
		short = E.short, clock = E.clock, isPrize = E.isPrize, prizeLabel = E.PrizeLabel,
		countIcon = if E.Icons.bag ~= "" then E.Icons.bag else (ProgressConfig.Icons.cash or ""), -- (no bag art yet: the cash icon)
		clockIcon = E.Icons.clock,
	}
end
local spec: any = nil
local function useSpec(sp: any?)
	spec = sp or moneySpec()
	T = spec.theme or E.Theme
	GOLD, DEEP, EDGE = T.Yellow, T.Orange, T.Edge
	TRACK, TRACK_EDGE = T.Track, T.TrackEdge
	TEXT, TEXT_EDGE = T.Text, T.TextEdge
	DIM, RING = T.Dim, T.Ring
end
useSpec(nil)
-- the marks' places along the bar: { at, mark } (a spec with need(): need / goal; else the mark's own `at`)
local function placesOf(goal: number): { any }
	local out = {}
	for i, m in spec.marks do
		local at = m.at
		if spec.need then
			at = math.clamp(spec.need(i, goal) / math.max(1, goal), 0, 1)
		end
		out[i] = { at = at, m = m }
	end
	return out
end
local function passedOf(total: number): number
	return spec.passed(total, data.goal)
end

local function screenOf(g: Instance): Vector2
	if Bar.debugScreen then
		return Bar.debugScreen
	end
	return (g :: any).AbsoluteSize
end

-- gold and orange in waves along it, moving with t
local function wave(t: number, waves: number): ColorSequence
	local kp = {}
	for i = 0, 12 do
		local x = i / 12
		local k = 0.5 + 0.5 * math.sin((x * waves - t) * math.pi * 2)
		kp[i + 1] = ColorSequenceKeypoint.new(x, DEEP:Lerp(GOLD, k))
	end
	return ColorSequence.new(kp)
end

-- The bar's outline along it: the fill's dark amber up to where the fill ends (k), the track's dark brown after, so it is a darker
-- shade of what it goes round on both sides.
local function edgeStep(k: number): ColorSequence
	if k <= 0.002 then
		return ColorSequence.new(TRACK_EDGE)
	elseif k >= 0.997 then
		return ColorSequence.new(EDGE)
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, EDGE), ColorSequenceKeypoint.new(k, EDGE), ColorSequenceKeypoint.new(k + 0.002, TRACK_EDGE),
		ColorSequenceKeypoint.new(1, TRACK_EDGE),
	})
end

-- An outline round a word: a darker shade of the word's colour.
local function wordEdge(l: TextLabel, color: Color3, size: number)
	local st = Instance.new("UIStroke")
	st.Color = color
	st.Thickness = math.max(1, size * 0.09)
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	st.Parent = l
	return st
end

local function image(parent: Instance, id: string, share: number, z: number?): ImageLabel
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Image = id
	im.ScaleType = Enum.ScaleType.Fit
	im.AnchorPoint = Vector2.new(0.5, 0.5)
	im.Position = UDim2.fromScale(0.5, 0.5)
	im.Size = UDim2.fromScale(share, share)
	im.ZIndex = z or 1
	im.Parent = parent
	return im
end

-- A reward's picture inside a box: cash, a crate, the wing, the paint, the boost (the cosmetics' own pictures of the prizes where this
-- build has them, else the stand-ins: EventConfig.wingImage / wingPicture / paintLayers / boostImage / Icons). Returns what it made,
-- images or the wing's ViewportFrame (dimmed and lit together by ImageTransparency, which both have).
local function rewardIcon(parent: Instance, m: any, share: number): { any }
	local I = E.Icons
	if m.rims then
		-- RING RUN 2026-11-27: the real SKY RING wheel in 3D (UI/ItemPreview "Rims": a ViewportFrame filling its holder; round, so it
		-- fills the round circle), else the spec's stand-in image (the garage's RIMS tab icon)
		local holder = frame(parent, { Name = "Rims3D", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(share + 0.12, share + 0.12) })
		local ok, p = pcall(function(): any
			local mod = script.Parent:FindFirstChild("ItemPreview")
			return if mod then (require :: any)(mod).attach(holder, spec.rimsSlot or "Rims", { [spec.rimsSlot or "Rims"] = spec.rimsId or "SkyRing" }) else nil
		end)
		if ok and type(p) == "table" and p.viewport ~= nil then
			return { p.viewport }
		end
		holder:Destroy()
		return { image(parent, spec.prizeImage or "", share + 0.12) }
	elseif m.wing then
		-- the wing's own picture, a plain image, once it has one (2026-11-14: the cosmetics' art of it, EventCosmetics.Images)
		local art = E.wingImage()
		if art ~= "" then
			return { image(parent, art, share + 0.12) }
		end
		-- until then the real wing in 3D, in a box of its own (the picture fills its parent); else the stand-in image
		local holder = frame(parent, { Name = "Wing3D", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(share + 0.12, share + 0.12) })
		local p = E.wingPicture(holder, script.Parent)
		if p then
			return { p.viewport }
		end
		holder:Destroy()
		return { image(parent, I.wing, share + 0.12) }
	elseif m.paint then
		local out = {}
		for z, layer in E.paintLayers() do
			local im = image(parent, layer[1], share + 0.12, z)
			if layer[2] then
				im.ImageColor3 = layer[2]
			end
			out[z] = im
		end
		return out
	elseif m.boost then
		return { image(parent, E.boostImage(), share + 0.12) }
	elseif m.crate then
		return { image(parent, ProgressConfig.Icons["crate_" .. string.lower(m.crate)] or "", share) }
	end
	return { image(parent, ProgressConfig.Icons.cash or "", share) }
end

-- What a mark gives, in words under its circle.
local function rewardText(m: any): string
	if spec.isPrize(m) then -- (RING RUN 2026-11-27: the spec's; the MONEY RUN's = EventConfig's)
		return spec.prizeLabel
	elseif m.crate then
		return K.crateText(1)
	end
	return K.short(m.cash or 0)
end

-- A box of side s in a row (a UIListLayout places it), for an icon.
local function box(parent: Instance, s: number, order: number, name: string): Frame
	return frame(parent, { Name = name, Size = UDim2.fromOffset(s, s), LayoutOrder = order })
end

local function word(parent: Instance, text: string, size: number, color: Color3, edge: Color3, order: number, name: string): TextLabel
	local l = label(parent, text, size, F.display, color, {
		Name = name, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, size + 4), LayoutOrder = order, TextXAlignment = UIKit.CENTER,
	})
	l.TextSize = size
	wordEdge(l, edge, size)
	return l
end

local function build(parent: Instance)
	if ui then
		ui.root:Destroy()
		ui = nil
	end
	local screen = screenOf(parent)
	builtFor = screen
	local k = K.screenK(screen)
	local places = placesOf(data.goal) -- (RING RUN 2026-11-27: the spec's marks; the MONEY RUN's = EventConfig.Shared.Marks' own `at`)
	builtGoal = data.goal
	local W = math.min(K.sizeOf(640, 300, k), math.floor(screen.X * 0.62))
	local H = K.sizeOf(20, 12, k)
	local titleS = K.sizeOf(24, 13, k)
	local topS = K.sizeOf(16, 10, k)
	local ownS = K.sizeOf(20, 12, k)
	-- the closest two marks (and the first one's distance from the bar's start) set how big a circle can be and keep the row in one line
	local least, prev = 1, 0
	for _, pl in places do
		least = math.min(least, pl.at - prev)
		prev = pl.at
	end
	local D = math.max(12, math.min(K.sizeOf(30, 16, k), math.floor(W * least * 0.94)))
	local cashS = math.max(8, math.min(K.sizeOf(12, 8, k), math.floor(D * 0.62)))
	local rootW = W + D * 2
	-- the title is never wider than the bar: a size smaller, a px at a time, until it fits (a long title on a phone)
	local far = Vector2.new(100000, 100000)
	while titleS > 8 and TextService:GetTextSize(spec.title, titleS, F.display, far).X + titleS * 0.4 > rootW do
		titleS -= 1
	end
	local root = frame(parent, {
		Name = "Event", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, K.sizeOf(2, 1, k)),
		Size = UDim2.fromOffset(rootW, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.list(root, "y", K.sizeOf(3, 1, k), Enum.HorizontalAlignment.Center)

	-- THE TITLE, the event's golds running through it (white under the gradient), a dark amber edge
	local title = label(root, spec.title, titleS, F.display, C.white, {
		Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, titleS + 4), LayoutOrder = 1, TextXAlignment = UIKit.CENTER,
	})
	title.TextSize = titleS
	local tg = Instance.new("UIGradient")
	tg.Color = wave(0, 1.2)
	tg.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Color = EDGE
	ts.Thickness = math.max(1.5, titleS * 0.09)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = title

	-- THE COUNT, at the bar's right end
	local top = frame(root, { Name = "Top", Size = UDim2.fromOffset(W, topS + 4), LayoutOrder = 2 })
	local countRow = frame(top, {
		Name = "Count", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, topS + 4), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
	})
	UIKit.list(countRow, "x", math.max(3, math.floor(topS * 0.35)), Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	local bagBox = box(countRow, topS + 2, 1, "Icon")
	if (spec.countIcon == nil or spec.countIcon == "") and spec.countGlyph == "ring" then
		-- RING RUN 2026-11-27: a ring glyph from frames (as UI/SkydiveHud's ringGlyph): the light ring on a darker one round it
		local s = topS + 2
		local th = math.max(2, math.floor(s * 0.16))
		local under = frame(bagBox, { Name = "RingEdge", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s - 2, s - 2) })
		corner(under, "full")
		K.edgeOn(under, EDGE, th + 2)
		local ringG = frame(bagBox, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s - 2, s - 2) })
		corner(ringG, "full")
		K.edgeOn(ringG, GOLD, th)
	else
		image(bagBox, spec.countIcon or "", 1.1) -- (the MONEY RUN's: the bag, else the cash icon)
	end
	local count = word(countRow, "0", topS, GOLD, EDGE, 2, "Got")
	local goal = word(countRow, "/ " .. spec.short(data.goal), topS, TEXT, TEXT_EDGE, 3, "Goal")

	-- THE SHARED BAR, and the row of rewards under it
	local rowGap = K.sizeOf(5, 3, k)
	local holder = frame(root, { Name = "Holder", Size = UDim2.fromOffset(W, H + rowGap + D + cashS + 2), LayoutOrder = 3 })
	-- a darker lip under the bar (depth), in the gap over the rewards
	local lip = frame(holder, {
		Name = "Lip", BackgroundTransparency = 0.1, BackgroundColor3 = T.Lip, Position = UDim2.fromOffset(0, math.max(1, math.floor(H * 0.14))),
		Size = UDim2.fromOffset(W, H), ZIndex = 0,
	})
	corner(lip, "full")
	local track = frame(holder, { Name = "Track", BackgroundTransparency = 0.1, BackgroundColor3 = TRACK, Size = UDim2.fromOffset(W, H) })
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(fill, "full")
	local fg = Instance.new("UIGradient")
	fg.Color = wave(0, 3)
	fg.Transparency = K.cut(0)
	fg.Parent = fill
	local gloss = frame(track, { Name = "Gloss", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(gloss, "full")
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.45, 0.92), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = gloss
	local list = {}
	local row = {}
	for i, pl in places do
		local m, x = pl.m, pl.at
		local line: Frame? = nil
		if x < 0.999 then
			line = frame(track, {
				Name = "Mark" .. i, BackgroundTransparency = 0.5, BackgroundColor3 = RING, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, math.max(2, math.floor(H * 0.12)), 1, 0), ZIndex = 3,
			})
		end
		local slot = frame(holder, {
			Name = "Reward" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, H + rowGap),
			Size = UDim2.fromOffset(D, D + cashS + 2),
		})
		local prize = spec.isPrize(m)
		local disc = UIKit.circle(slot, D, { Name = "Disc", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK })
		disc.AnchorPoint = Vector2.new(0.5, 0)
		disc.Position = UDim2.fromScale(0.5, 0)
		-- a reached mark's circle: gold at the top to orange at the bottom (on white: switched on as it is reached)
		local fillG = Instance.new("UIGradient")
		fillG.Name = "Reached"
		fillG.Rotation = 90
		fillG.Color = ColorSequence.new(GOLD, DEEP)
		fillG.Enabled = false
		fillG.Parent = disc
		local ring = K.edgeOn(disc, RING, if prize then math.max(2, math.floor(D * 0.11)) else math.max(1.5, math.floor(D * 0.08)))
		local spin: UIGradient? = nil
		if prize then
			-- a prize's ring: orange and gold with a white light that goes round it
			ring.Color = C.white
			local rg = Instance.new("UIGradient")
			rg.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, DEEP), ColorSequenceKeypoint.new(0.6, GOLD), ColorSequenceKeypoint.new(0.92, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, GOLD),
			})
			rg.Parent = ring
			spin = rg
		end
		local icons = rewardIcon(disc, m, 0.66)
		local text = rewardText(m)
		local amt = label(slot, text, cashS, F.display, DIM, {
			Name = "Cash", Position = UDim2.fromOffset(0, D + 1), Size = UDim2.fromOffset(D, cashS + 1), TextXAlignment = UIKit.CENTER,
			TextStrokeColor3 = TEXT_EDGE, TextStrokeTransparency = 0.2,
		})
		amt.TextSize = cashS
		table.insert(row, { label = amt, text = text, c = x * W })
		local pop = Instance.new("UIScale")
		pop.Parent = slot
		list[i] = { line = line, disc = disc, fillG = fillG, ring = ring, icons = icons, amt = amt, pop = pop, prize = prize, spin = spin, lit = nil }
	end
	K.fitRow(row, cashS, D, W)
	-- the outline, over the fill (a stroke on the fill itself would be covered by it); its colours along it: edgeStep
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	local edgeStroke = K.edgeOn(outline, C.white, math.max(1.5, H * 0.1))
	local edgeG = Instance.new("UIGradient")
	edgeG.Color = edgeStep(0)
	edgeG.Parent = edgeStroke

	-- THE CLOCK, under the bar, centred: a clock, ENDS IN, the time left
	local clockRow = frame(root, { Name = "Clock", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, ownS + 6), LayoutOrder = 4 })
	UIKit.list(clockRow, "x", math.max(4, math.floor(ownS * 0.4)), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local clockBox = box(clockRow, ownS, 1, "Icon")
	if (spec.clockIcon or "") ~= "" then
		image(clockBox, spec.clockIcon, 1.1)
	else
		ShopIcons.draw("clock", clockBox, ownS, TEXT) -- (no clock art in the game yet: the QUESTS panel's drawn clock)
	end
	word(clockRow, "ENDS IN", ownS, TEXT, TEXT_EDGE, 2, "Words")
	local timeLeft = word(clockRow, "0:00", ownS, GOLD, EDGE, 3, "Time")

	-- what a mark just gave, under it all for a moment
	local toastS = K.sizeOf(16, 10, k)
	local toast = label(root, "", toastS, F.display, GOLD, {
		Name = "Toast", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, toastS + 4), LayoutOrder = 5, TextXAlignment = UIKit.CENTER,
		TextTransparency = 1, TextStrokeColor3 = EDGE, TextStrokeTransparency = 1,
	})
	toast.TextSize = toastS
	ui = {
		root = root, title = title, tg = tg, timeLeft = timeLeft, count = count, goal = goal, fill = fill, fg = fg, edgeG = edgeG, edgeK = -1,
		marks = list, toast = toast, W = W, H = H,
	}
	shownK = math.clamp(data.total / math.max(1, data.goal), 0, 1)
	shownTotal = data.total
	reachedWas = passedOf(data.total)
end

local function ensure(): Instance
	if Bar.debugParent then
		return Bar.debugParent
	end
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "AdminEventBar"
	g.ResetOnSpawn = false
	g.DisplayOrder = 54
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- (as the last event's bar: in the top row between Roblox's own buttons; the device's notch still kept clear)
	g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- RING RUN 2026-11-27: spec = what to draw (nil = the MONEY RUN's, as before)
function Bar.show(sp: any?)
	useSpec(sp)
	build(ensure())
end

function Bar.spec(): any
	return spec
end

function Bar.hide()
	if ui then
		ui.root:Destroy()
		ui = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	player:SetAttribute("AdminRunBottom", nil)
end

function Bar.shown(): boolean
	return ui ~= nil
end

-- What is so now: untilT (server time the event ends), total / goal (bags), go (server time my go began, nil = none), own / shared
-- (marks paid to me).
function Bar.set(d: any)
	data.untilT = tonumber(d.untilT) or 0
	data.total = math.max(0, tonumber(d.total) or 0)
	data.goal = math.max(1, tonumber(d.goal) or 1)
	data.go = tonumber(d.go)
	data.own = math.max(0, tonumber(d.own) or 0)
	data.shared = math.max(0, tonumber(d.shared) or 0)
end

-- A reward's words under the bar: up at once, fading after a moment.
local toastId = 0
function Bar.toast(text: string)
	if not ui or text == "" then
		return
	end
	toastId += 1
	local id = toastId
	local t = ui.toast
	t.Text = text
	t.TextTransparency = 0
	t.TextStrokeTransparency = 0.3
	task.delay(2.4, function()
		if ui and ui.toast == t and toastId == id then
			UIKit.tween(t, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

function Bar.step(dt: number)
	if not ui then
		return
	end
	local parent = ui.root.Parent
	if parent and (screenOf(parent) ~= builtFor or (spec.need ~= nil and data.goal ~= builtGoal)) then
		build(parent) -- (RING RUN 2026-11-27: or a spec's marks laid for another goal)
	end
	-- the fill and the count run up to where the game is (never down)
	local target = math.clamp(data.total / data.goal, 0, 1)
	if shownK < target then
		shownK = math.min(target, shownK + math.max(dt * 0.25, (target - shownK) * math.min(1, dt * 4)))
	end
	if shownTotal < data.total then
		shownTotal = math.min(data.total, shownTotal + math.max(1, (data.total - shownTotal) * math.min(1, dt * 4)))
	elseif shownTotal > data.total then
		shownTotal = data.total -- (a new event)
		shownK = target
	end
	phase += dt * 0.45
	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	local now = Bar.now()
	ui.tg.Color = wave(phase, 1.2)
	ui.fg.Color = wave(phase, 3)
	ui.fg.Transparency = K.cut(shownK)
	if ui.edgeK ~= shownK then
		ui.edgeK = shownK
		ui.edgeG.Color = edgeStep(shownK)
	end
	-- where the bar ends at the bottom, in screen px: the HUD's caught bar, its popups and the notices go under it
	if not Bar.debugParent then
		local bottom = math.ceil(ui.root.AbsolutePosition.Y + ui.root.AbsoluteSize.Y)
		if player:GetAttribute("AdminRunBottom") ~= bottom then
			player:SetAttribute("AdminRunBottom", bottom)
		end
	end
	local left = (spec.clock or E.clock)(math.max(0, data.untilT - now))
	if ui.timeLeft.Text ~= left then
		ui.timeLeft.Text = left
	end
	local got = spec.short(shownTotal, true)
	if ui.count.Text ~= got then
		ui.count.Text = got
	end
	local goalText = "/ " .. spec.short(data.goal)
	if ui.goal.Text ~= goalText then
		ui.goal.Text = goalText
	end
	-- the shared rewards: reached ones gold, the next one's ring pulsing, the rest dim; a mark pops as the count reaches it
	local reached = passedOf(data.total)
	if reached > reachedWas then
		for i = reachedWas + 1, reached do
			local m = ui.marks[i]
			if m then
				m.pop.Scale = 1.45
				UIKit.tween(m.pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			end
		end
		UIKit.sound("reward")
	end
	reachedWas = reached
	local pulse = 0.5 + 0.5 * math.sin(phase * 9)
	for i, m in ui.marks do
		local state = if i <= reached then "paid" elseif i == reached + 1 then "next" else "dim"
		if state ~= m.lit or state == "next" then
			m.lit = state
			local paid = state == "paid"
			-- (a reached mark: a gold circle, its ring a darker shade of the gold; one not reached: the track's brown under a pale gold
			-- light, faint when it is far, pulsing when it is next; a prize's light goes round until it is reached)
			m.disc.BackgroundColor3 = if paid then C.white else TRACK
			m.fillG.Enabled = paid
			m.disc.BackgroundTransparency = if state == "dim" then (if m.prize then 0.2 else 0.4) else 0.1
			m.ring.Transparency = if state == "dim" then (if m.prize then 0.1 else 0.5) elseif state == "next" then 0.5 * (1 - pulse) else 0
			if m.spin then
				m.spin.Enabled = not paid
				m.ring.Color = if paid then EDGE else C.white
			else
				m.ring.Color = if paid then EDGE else RING
			end
			for _, im in m.icons do
				im.ImageTransparency = if state == "dim" then (if m.prize then 0.15 else 0.45) else 0
			end
			m.amt.TextColor3 = if paid then GOLD elseif state == "next" then DIM:Lerp(TEXT, pulse) elseif m.prize then GOLD:Lerp(DIM, 0.35) else DIM
			if m.line then
				-- (its line in the bar: pale on the empty track, dark amber once the fill is under it)
				m.line.BackgroundColor3 = if paid then EDGE else RING
				m.line.BackgroundTransparency = if paid then 0.15 else 0.5
			end
		end
		if m.spin then
			m.spin.Rotation = (phase * 400) % 360
		end
	end
end

return Bar
