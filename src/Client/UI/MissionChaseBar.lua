--!strict
-- MissionChaseBar (heist copy, MISSION agent): the bar across the top of the screen during a chase quest (Missions.Config
-- `chase`: ESCAPE / DELIVER; user, 2026-11-06: "we can use that bar and just make it so the reward icon would be at end
-- thinking yellow orange gradient", "put the escape centered"). Admin Abuse's run bar (UI/AdminRunBar) in looks:
--   * the mission's title in running reds with a dark red edge; the mission's own icon (MapIcons) in a dark well at the
--     bar's left end (DELIVER: the thing you carry; ESCAPE: the mission's)
--   * a rounded track filling in the same reds (the whole bar's shape cut off where it is: its ends stay round), a dark
--     outline over it, a light along the top; the Roadster (Astra NC_TRC_Icon_RunCar, as the run's) riding the end
--   * ONE reward circle at the bar's end: a yellow-to-orange gradient, its outline a darker shade of that, the cash
--     icon inside, the amount under it (ShopIcons.money; a repeat clear shows its share)
--   * under the bar: ESCAPE "1:12 / 2:00" (counted / needed); DELIVER the metres left (MapPing's metre) and the time
--     left if timed (red under 10 s)
--   * a quit X at the left (tap once to arm it red, again within 2 s: MissionQuit), like the tracker's
-- Where: centred at the top of the device's safe area (its own ScreenGui, DeviceSafeInsets, DisplayOrder 49: under the
-- HUD's 50, so the POLICE picker folding out draws over it). Narrower when the HUD's top row would touch it (measured
-- twice a second from the live HUD: the top-right row, the left column, the minimap, the moved POLICE button, Roblox's
-- own top-bar buttons); under FULL_TRACK of track it drops the item's well; if even that can't fit (or something there
-- crosses the screen's middle: a tablet's top row does), it goes just under what's in its way. Its bottom edge (screen px) is the player attribute MissionBarBottom: the HUD's caught bar (a Hud hook) sits
-- 8 px under it.
-- The numbers come from the server's player attributes (MissionService): MissionId, MissionChaseKind, MissionCount,
-- MissionNeed, MissionFrom, MissionEnds; the distance from MissionController.nextObjective.
--   Bar.show(id) / Bar.hide() / Bar.step(dt) (every frame while shown) / Bar.shown() -> boolean
--   Bar.layout() -> { root, track, circle, quit, info, w } screen-px rects (tests)
--   Bar.debugScreen: Vector2? (tests: draw for this screen size), Bar.debugObstacles: { rects }? (tests: the HUD's)
--   Bar.debugValues: { kind, count, need, dist, from, left }? (tests: what to show, no attributes)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MissionsFolder = Shared:WaitForChild("Missions")
local Config = require(MissionsFolder:WaitForChild("Config"))
local Rules = require(MissionsFolder:WaitForChild("Rules"))

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local Bar = {}
Bar.debugScreen = nil :: Vector2?
Bar.debugObstacles = nil :: { any }?
Bar.debugValues = nil :: any

local player = Players.LocalPlayer
local CAR_ICON = 129347045714000 -- NC_TRC_Icon_RunCar (Admin Abuse's run bar, Astra, North & Co.)
local CAR_ASPECT = 512 / 161

local RED = Color3.fromRGB(255, 52, 52)
local DEEP = Color3.fromRGB(176, 0, 18)
local EDGE = Color3.fromRGB(70, 0, 8) -- the outlines round the red: a darker shade of it
local TRACK = Color3.fromRGB(28, 20, 22)
local GOLD_TOP = Color3.fromRGB(255, 220, 70) -- the reward circle: yellow at the top ...
local GOLD_LOW = Color3.fromRGB(255, 136, 24) -- ... to orange at the bottom
local GOLD_EDGE = Color3.fromRGB(140, 66, 6) -- its outline: a darker shade of that orange
local QUIT = Color3.fromRGB(58, 30, 34)
local QUIT_EDGE = Color3.fromRGB(29, 15, 17)
local LOW_TIME = 10
local GAP = 12 -- screen px kept between the bar and the HUD's top row
local FULL_TRACK = 100 -- screen px: a track narrower than this drops the item's well (compact)
local MIN_TRACK = 70 -- screen px: a track narrower than this even compact goes under what's in its way instead

local gui: ScreenGui? = nil
local ui: any = nil
local missionId: string? = nil
local phase, acc, measureAcc = 0, 0, 0
local shownK = 0
local builtKey = ""
-- (2026-11-21, user, of the bank rob's bar: "isnt up top like it is for the admin abuse . fix that so its higher up", seen on a tablet:
-- "it displayed really low". A tablet's top button row crosses the screen's middle, so the bar went under it and then under everything else
-- in its span.) The HUD's top button row never sends the bar down any more: with no room beside the row the bar keeps the top centre and the
-- ROW goes under it (player attribute MissionBarPushRow = the bar's bottom in screen px; a Hud hook moves the row there, and the caught bar
-- under the row). pushing = that is on now (then the row isn't where it lives, so only its width is read).
local pushing = false
local armedUntil = 0
-- (2026-11-07) a cleared ESCAPE: the bar fills to the end and stays FINISH_HOLD s before it goes (Bar.finish); the last bar's id /
-- fill / need, kept past hide (the "complete" event can come a frame after its attributes have gone)
local FINISH_HOLD = 0.9
local finishUntil = 0
local lastId: string? = nil
local lastK, lastNeed = 0, 0

local function screenOf(g: ScreenGui): Vector2
	return Bar.debugScreen or g.AbsoluteSize
end

local function screenK(size: Vector2): number
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.3, 3.2)
end

local function sizeOf(design: number, least: number, k: number): number
	return math.floor(math.max(least, design * k) + 0.5)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function wave(t: number, waves: number): ColorSequence
	local kp = {}
	for i = 0, 12 do
		local x = i / 12
		local k = 0.5 + 0.5 * math.sin((x * waves - t) * math.pi * 2)
		kp[i + 1] = ColorSequenceKeypoint.new(x, DEEP:Lerp(RED, k))
	end
	return ColorSequence.new(kp)
end

local function cut(k: number): NumberSequence
	if k <= 0.002 then
		return NumberSequence.new(1)
	elseif k >= 0.997 then
		return NumberSequence.new(0)
	end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(k, 0), NumberSequenceKeypoint.new(k + 0.002, 1), NumberSequenceKeypoint.new(1, 1) })
end

local function edgeOn(o: Instance, color: Color3, thick: number): UIStroke
	local st = UIKit.stroke(o, color, thick)
	pcall(function()
		(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return st
end

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function missionIcon(parent: Instance, size: number, m: any): GuiObject?
	local MapIcons = lazy("UI", "MapIcons")
	if not MapIcons or not MapIcons.draw then
		return nil
	end
	local name = m.icon
	if MapIcons.has and not MapIcons.has(name) then
		name = m.iconAlt or name
	end
	local ok, h = pcall(MapIcons.draw, name, parent, size, C.white)
	return if ok then h else nil
end

-- What the reward circle shows: the payout this clear would get (a repeat pays its share)
local function rewardOf(id: string): number
	local m = Config.Missions[id]
	if not m then
		return 0
	end
	-- STORES 2 2026-11-23: a run that carries its own pay (a shop's getaway: by the things carried out) shows that
	local own = player:GetAttribute("MissionPay")
	if type(own) == "number" and player:GetAttribute("MissionId") == id then
		return own
	end
	local MC = lazy("Controllers", "MissionController")
	local st = MC and MC.state and MC.state()
	local done = st and st.done and st.done[id] or 0
	local amount = Rules.payout(m.reward or 0, done, id)
	return amount
end

---------------------------------------------------------------------------------------------------------------------
-- Room: the HUD's top-row pieces (screen px) the bar must keep clear of
---------------------------------------------------------------------------------------------------------------------
type Rect = { x: number, y: number, w: number, h: number }

local function hudRoot(): Instance?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local r = pg and pg:FindFirstChild("RoadsterUI")
	local root = r and r:FindFirstChild("Root")
	local screen = root and root:FindFirstChild("Screen")
	return screen and screen:FindFirstChild("HUD")
end

local function rectOf(g: GuiObject): Rect
	return { x = g.AbsolutePosition.X, y = g.AbsolutePosition.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
end

local function obstacles(): { Rect }
	if Bar.debugObstacles then
		return Bar.debugObstacles
	end
	local out: { Rect } = {}
	local hr = hudRoot()
	if hr and hr:IsA("GuiObject") and hr.Visible then
		local tr = hr:FindFirstChild("TopRight")
		local row = tr and tr:FindFirstChild("Buttons")
		for _, g in { row, hr:FindFirstChild("Left"), hr:FindFirstChild("Minimap"), hr:FindFirstChild("MissionPolice") } do
			if g and g:IsA("GuiObject") and g.Visible and g.AbsoluteSize.X > 2 then
				local r = rectOf(g);
				(r :: any).row = g == row -- (the top button row: fit's own rule)
				table.insert(out, r)
			end
		end
	end
	-- Roblox's own top-bar buttons (left of the free top-bar area, and right of it when there are any)
	local ok, tb = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(tb) == "Rect" and tb.Height > 0 then
		local gs = gui and gui.AbsoluteSize.X or 0
		if tb.Min.X > 0 then
			table.insert(out, { x = 0, y = tb.Min.Y, w = tb.Min.X, h = tb.Height })
		end
		if gs > 0 and tb.Max.X < gs - 4 then
			table.insert(out, { x = tb.Max.X, y = tb.Min.Y, w = gs - tb.Max.X, h = tb.Height })
		end
	end
	return out
end

-- The widest half-width centred on cx that keeps GAP from every obstacle overlapping [y0, y1]; and the lowest bottom
-- of those obstacles (for the fall-back: under them).
-- (something in the band across the middle leaves no room at all)
local function room(cx: number, y0: number, y1: number, obs: { Rect }, left: number, right: number): number
	local half = math.min(cx - left, right - cx) - 4
	for _, r in obs do
		if r.y < y1 and r.y + r.h > y0 then
			if r.x >= cx then
				half = math.min(half, r.x - cx - GAP)
			elseif r.x + r.w <= cx then
				half = math.min(half, cx - (r.x + r.w) - GAP)
			else
				half = 0
			end
		end
	end
	return half
end

-- The bar's fixed widths (screen px): quit X, the item's well, gaps, the reward circle; compact = no well
local function parts(k: number): (number, number, number, number, number)
	local H = sizeOf(18, 11, k)
	local D = math.floor(H * 2)
	local qd = math.floor(H * 1.35)
	local well = math.floor(H * 1.7)
	local sp = sizeOf(6, 3, k)
	return H, D, qd, well, sp
end
local function fixedW(k: number, compact: boolean): number
	local _, D, qd, well, sp = parts(k)
	return qd + sp + (if compact then 0 else well + sp) + D + math.floor(D * 0.2)
end

---------------------------------------------------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------------------------------------------------
local function build(g: ScreenGui, id: string, totalW: number?, y: number?, compact: boolean?)
	if ui then
		ui.root:Destroy()
		ui = nil
	end
	local m = Config.Missions[id]
	if not m then
		return
	end
	local screen = screenOf(g)
	local k = screenK(screen)
	-- H the track's height, D the reward circle, qd the quit X, well the item's well
	local H, D, qd, well, sp = parts(k)
	local W0 = sizeOf(540, 260, k)
	local Wtot = math.floor(math.min(totalW or W0, W0, screen.X - 8))
	local trackW = math.max(40, Wtot - fixedW(k, compact == true))
	local titleS = sizeOf(22, 12, k)
	local infoS = sizeOf(15, 10, k)
	local cashS = math.max(9, math.floor(D * 0.42))
	local root = frame(g, {
		Name = "Chase", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y or sizeOf(2, 1, k)),
		Size = UDim2.fromOffset(Wtot, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.list(root, "y", sizeOf(2, 1, k), Enum.HorizontalAlignment.Center)
	-- the title
	local title = label(root, m.title or string.upper(id), titleS, F.display, C.white, {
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
	-- the line: quit X, the item's well, the track, the reward circle
	local lineH = D + cashS + 2
	local line = frame(root, { Name = "Line", Size = UDim2.fromOffset(Wtot, lineH), LayoutOrder = 2 })
	local midY = math.floor(D / 2)
	-- quit
	local quit = Instance.new("TextButton")
	quit.Name = "Quit"
	quit.Text = ""
	quit.AutoButtonColor = false
	quit.BackgroundTransparency = 1
	quit.Size = UDim2.fromOffset(qd, qd)
	quit.AnchorPoint = Vector2.new(0, 0.5)
	quit.Position = UDim2.fromOffset(0, midY)
	quit.Selectable = true
	quit.SelectionImageObject = UIKit.blank
	quit.Parent = line
	local qf = frame(quit, { Name = "Face", BackgroundTransparency = 0, BackgroundColor3 = QUIT, Size = UDim2.fromScale(1, 1) })
	corner(qf, "full")
	edgeOn(qf, QUIT_EDGE, math.max(1.5, math.floor(qd * 0.07)))
	UIKit.cross(qf, math.floor(qd * 0.46), math.max(2, math.floor(qd * 0.1)), C.silver)
	quit.Activated:Connect(function()
		local now = os.clock()
		if now < armedUntil then
			armedUntil = 0
			UIKit.sound("back")
			local Net = require(Shared:WaitForChild("Net")) :: any
			pcall(Net.send, "MissionQuit")
		else
			armedUntil = now + 2
			UIKit.sound("click")
		end
	end)
	-- the item's well (the mission's icon; not on a compact bar)
	local wx = qd + sp
	if not compact then
		local wellF = UIKit.circle(line, well, { Name = "Item", BackgroundTransparency = 0.1, BackgroundColor3 = TRACK })
		wellF.AnchorPoint = Vector2.new(0, 0.5)
		wellF.Position = UDim2.fromOffset(wx, midY)
		edgeOn(wellF, EDGE, math.max(1.5, math.floor(well * 0.07)))
		local icon = missionIcon(wellF, math.floor(well * 0.62), m)
		if icon then
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		end
	end
	-- the track
	local tx = if compact then wx else wx + well + sp
	local track = frame(line, {
		Name = "Track", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(tx, midY), Size = UDim2.fromOffset(trackW, H),
	})
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(fill, "full")
	local fg = Instance.new("UIGradient")
	fg.Color = wave(0, 3)
	fg.Transparency = cut(0)
	fg.Parent = fill
	local gloss = frame(track, { Name = "Gloss", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(gloss, "full")
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.45, 0.92), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = gloss
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	edgeOn(outline, EDGE, math.max(1.5, H * 0.1))
	-- the reward circle: a soft shadow, the yellow-to-orange disc, its darker outline, the cash icon; the amount under it
	local cx = tx + trackW + math.floor(D * 0.2) + math.floor(D / 2)
	local shadow = UIKit.circle(line, D, { Name = "RewardShadow", BackgroundTransparency = 0.6, BackgroundColor3 = C.black })
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.fromOffset(cx + 1, midY + math.max(2, math.floor(D * 0.06)))
	local disc = UIKit.circle(line, D, { Name = "Reward", BackgroundTransparency = 0, BackgroundColor3 = C.white })
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromOffset(cx, midY)
	disc.ZIndex = 2
	local dg = Instance.new("UIGradient")
	dg.Rotation = 90
	dg.Color = ColorSequence.new(GOLD_TOP, GOLD_LOW)
	dg.Parent = disc
	edgeOn(disc, GOLD_EDGE, math.max(1.5, math.floor(D * 0.07)))
	local PC = require(Shared:WaitForChild("ProgressConfig")) :: any
	local cashIcon = Instance.new("ImageLabel")
	cashIcon.Name = "Cash"
	cashIcon.BackgroundTransparency = 1
	cashIcon.Image = PC.Icons and PC.Icons.cash or ""
	cashIcon.ScaleType = Enum.ScaleType.Fit
	cashIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	cashIcon.Position = UDim2.fromScale(0.5, 0.5)
	cashIcon.Size = UDim2.fromScale(0.64, 0.64)
	cashIcon.ZIndex = 3
	cashIcon.Parent = disc
	local amtHolder = frame(line, {
		Name = "Amount", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(cx, D + 1), Size = UDim2.fromOffset(0, cashS + 2),
		AutomaticSize = Enum.AutomaticSize.X,
	})
	local okM, row = pcall(ShopIcons.money, amtHolder, rewardOf(id), cashS, GOLD_TOP)
	if okM and row then
		for _, d in (row :: Instance):GetDescendants() do
			if d:IsA("TextLabel") then
				d.TextStrokeColor3 = shade(GOLD_LOW, 0.3)
				d.TextStrokeTransparency = 0.25
			end
		end
	end
	-- the car riding the end of the fill
	local carH = math.floor(H * 1.6)
	local car = frame(line, { Name = "Car", Size = UDim2.fromOffset(math.floor(carH * CAR_ASPECT), carH), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 6 })
	for z, tone in { { 6, Color3.new(0, 0, 0), 0.45 }, { 7, Color3.new(1, 1, 1), 0 } } do
		local im = Instance.new("ImageLabel")
		im.Name = if z == 1 then "Shadow" else "Image"
		im.BackgroundTransparency = 1
		im.Image = "rbxassetid://" .. CAR_ICON
		im.ImageColor3 = tone[2]
		im.ImageTransparency = tone[3]
		im.ScaleType = Enum.ScaleType.Fit
		im.Size = UDim2.fromScale(1, 1)
		im.Position = if z == 1 then UDim2.fromOffset(math.max(1, math.floor(carH * 0.04)), math.max(2, math.floor(carH * 0.07))) else UDim2.new()
		im.ZIndex = tone[1]
		im.Parent = car
	end
	car.Position = UDim2.fromOffset(tx, midY)
	-- under the bar: the time / metres
	local info = label(root, "", infoS, F.display, C.white, {
		Name = "Info", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, infoS + 2), LayoutOrder = 3, TextXAlignment = UIKit.CENTER,
		TextStrokeColor3 = C.black, TextStrokeTransparency = 0.2,
	})
	info.TextSize = infoS
	ui = {
		root = root, title = title, tg = tg, fg = fg, car = car, track = track, quit = quit, quitFace = qf, disc = disc,
		info = info, tx = tx, trackW = trackW, midY = midY, W = Wtot, k = k, compact = compact == true,
	}
end

local function ensure(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "MissionChaseBar"
	g.ResetOnSpawn = false
	g.DisplayOrder = 49
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

-- How wide it can be and where (screen px): centred at the top while the HUD's top row leaves room (FULL_TRACK of track,
-- or MIN_TRACK compact), else stepped down just under whatever blocks the bar's span there. -> (width, y, compact)
local function fit(g: ScreenGui, _id: string): (number, number, boolean)
	local screen = screenOf(g)
	local k = screenK(screen)
	local W0 = sizeOf(540, 260, k)
	local _, D = parts(k)
	local origin = if Bar.debugScreen then Vector2.zero else g.AbsolutePosition
	local cx = origin.X + screen.X / 2
	local height = sizeOf(22, 12, k) + 4 + D + math.max(9, math.floor(D * 0.42)) + 2 + sizeOf(15, 10, k) + 2 + 3 * sizeOf(2, 1, k)
	local obs = obstacles()
	local y = sizeOf(2, 1, k)
	-- The top button row (see `pushing`): can the bar stand beside it at the top? The row is read where it lives (while it is pushed
	-- under the bar: its width, as if it stood in the bar's band). If not, the bar is placed without it and the row is pushed under.
	local rowRect: any, rest = nil, {} :: { Rect }
	for _, r in obs do
		if (r :: any).row then
			rowRect = r
		else
			table.insert(rest, r)
		end
	end
	local wantPush = false
	if rowRect then
		local withRow = table.clone(rest)
		table.insert(withRow, if pushing then { x = rowRect.x, y = origin.Y + y, w = rowRect.w, h = height } else rowRect)
		local half = room(cx, origin.Y + y, origin.Y + y + height, withRow, origin.X, origin.X + screen.X)
		if math.min(W0, math.floor(half * 2)) - fixedW(k, true) >= MIN_TRACK then
			obs = withRow -- room beside it: an obstacle like the others
		else
			-- no room beside it: would the bar have the top without it?
			local alone = room(cx, origin.Y + y, origin.Y + y + height, rest, origin.X, origin.X + screen.X)
			if math.min(W0, math.floor(alone * 2)) - fixedW(k, true) >= MIN_TRACK then
				obs = rest
				wantPush = true
			end
		end
	end
	pushing = wantPush
	for _ = 1, 5 do
		local half = room(cx, origin.Y + y, origin.Y + y + height, obs, origin.X, origin.X + screen.X)
		local w = math.min(W0, math.floor(half * 2))
		if w - fixedW(k, false) >= FULL_TRACK then
			return w, y, false
		elseif w - fixedW(k, true) >= MIN_TRACK then
			return w, y, true
		end
		-- just under what blocks the bar's span at this height
		local span = W0 / 2 + GAP
		local below = y
		for _, r in obs do
			if r.y < origin.Y + y + height and r.y + r.h > origin.Y + y and r.x < cx + span and r.x + r.w > cx - span then
				below = math.max(below, math.ceil(r.y + r.h - origin.Y) + GAP + 1)
			end
		end
		if below <= y then
			break
		end
		y = below
	end
	return math.min(W0, math.floor(screen.X - 8)), y, false
end

function Bar.show(id: string)
	local g = ensure()
	g.Enabled = true
	if missionId ~= id or not ui then
		missionId = id
		shownK = 0
		local w, y, compact = fit(g, id)
		builtKey = string.format("%s|%d|%d|%d|%d|%s", id, screenOf(g).X, screenOf(g).Y, w, y, tostring(compact))
		build(g, id, w, y, compact)
	end
end

function Bar.hide()
	if missionId then
		lastId, lastK = missionId, shownK
	end
	finishUntil = 0
	if gui then
		gui:Destroy()
		gui = nil
	end
	ui = nil
	missionId = nil
	if player:GetAttribute("MissionBarBottom") ~= nil then
		player:SetAttribute("MissionBarBottom", nil)
	end
	pushing = false
	if player:GetAttribute("MissionBarPushRow") ~= nil then
		player:SetAttribute("MissionBarPushRow", nil)
	end
end

function Bar.shown(): boolean
	return ui ~= nil
end

-- (2026-11-07) a cleared ESCAPE (MissionHud on "complete"): the bar fills to the end and stays FINISH_HOLD s, then MissionHud hides
-- it (2026-11-07, the user: "it also didnt fill fully"; it went the moment the count was in, at 119 of 120). Brought back for that
-- moment if its attributes went a frame before the event.
function Bar.finish(id: string)
	if missionId ~= id and lastId ~= id then
		return
	end
	local k = if missionId == id then shownK else lastK
	Bar.show(id)
	shownK = k
	finishUntil = os.clock() + FINISH_HOLD
end

function Bar.finishing(): boolean
	return ui ~= nil and os.clock() < finishUntil
end

-- What to show now: (fill 0..1, info text, low time?, the count standing still?)
local function values(id: string): (number, string, boolean, boolean)
	local v = Bar.debugValues
	if os.clock() < finishUntil then
		return 1, UIKit.time(lastNeed) .. " / " .. UIKit.time(lastNeed), false, false -- (a cleared ESCAPE: full)
	end
	local kind = if v then v.kind else player:GetAttribute("MissionChaseKind")
	if kind == "escape" then
		local count = tonumber(if v then v.count else player:GetAttribute("MissionCount")) or 0
		local need = math.max(1, tonumber(if v then v.need else player:GetAttribute("MissionNeed")) or 1)
		lastNeed = need
		-- (2026-11-07) MissionPaused: the count stands still (stopped, an officer on his way, circling a stunt piece)
		local paused = (if v then v.paused else player:GetAttribute("MissionPaused")) == true
		return math.clamp(count / need, 0, 1), UIKit.time(count) .. " / " .. UIKit.time(need), false, paused
	end
	-- deliver: how far you've come toward the target
	local from = tonumber(if v then v.from else player:GetAttribute("MissionFrom")) or 0
	local dist = if v then tonumber(v.dist) else nil
	if not dist then
		local MC = lazy("Controllers", "MissionController")
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local here = root and (root :: BasePart).Position
		local to = MC and MC.nextObjective and here and MC.nextObjective(here)
		if here and to then
			local d = (to :: Vector3) - (here :: Vector3)
			dist = Vector3.new(d.X, 0, d.Z).Magnitude
		end
	end
	local MapPing = lazy("UI", "MapPing")
	local text = ""
	if dist then
		text = if MapPing and MapPing.metres then MapPing.metres(dist :: number) else UIKit.commas(math.floor((dist :: number) / 2.5 + 0.5)) .. " m"
	end
	local left: number? = if v then tonumber(v.left) else nil
	if not v then
		local ends = player:GetAttribute("MissionEnds")
		if type(ends) == "number" then
			left = math.max(0, ends - workspace:GetServerTimeNow())
		end
	end
	local low = false
	if left then
		text = (if text ~= "" then text .. "   " else "") .. UIKit.time(math.ceil(left :: number))
		low = (left :: number) <= LOW_TIME
	end
	local k = if from > 0 and dist then math.clamp(1 - (dist :: number) / from, 0, 1) else 0
	return k, text, low, false
end

function Bar.step(dt: number)
	if not ui or not gui or not missionId then
		return
	end
	-- the room: re-measured twice a second; rebuilt only when it moves
	measureAcc += dt
	if measureAcc >= 0.5 then
		measureAcc = 0
		local w, y, compact = fit(gui, missionId)
		local key = string.format("%s|%d|%d|%d|%d|%s", missionId, screenOf(gui).X, screenOf(gui).Y, w, y, tostring(compact))
		if key ~= builtKey then
			builtKey = key
			build(gui, missionId, w, y, compact)
		end
	end
	if not ui then
		return
	end
	local target, text, low, paused = values(missionId)
	shownK += (target - shownK) * math.min(1, dt * 6)
	if not paused then
		phase += dt * 0.45 -- (the reds stop running while the count stands still)
	end
	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	ui.fg.Color = wave(phase, 3)
	ui.fg.Transparency = cut(shownK)
	ui.tg.Color = wave(phase * 0.8, 1.2)
	ui.car.Position = UDim2.fromOffset(ui.tx + math.floor(ui.trackW * shownK), ui.midY)
	if ui.info.Text ~= text then
		ui.info.Text = text
	end
	local col = if low then RED else C.white
	if ui.info.TextColor3 ~= col then
		ui.info.TextColor3 = col
	end
	ui.info.TextTransparency = if low then 0.25 - 0.25 * math.cos(phase * 20) elseif paused then 0.5 else 0
	local qc = if os.clock() < armedUntil then RED else QUIT
	if ui.quitFace.BackgroundColor3 ~= qc then
		ui.quitFace.BackgroundColor3 = qc
	end
	-- the bottom edge (screen px): the HUD's caught bar stacks 8 px under it (Hud hook, MissionBarBottom)
	if not Bar.debugScreen then
		local bottom = math.ceil(ui.root.AbsolutePosition.Y + ui.root.AbsoluteSize.Y)
		if player:GetAttribute("MissionBarBottom") ~= bottom then
			player:SetAttribute("MissionBarBottom", bottom)
		end
		-- (the top button row goes under the bar: Hud hook)
		local push = if pushing then bottom else nil
		if player:GetAttribute("MissionBarPushRow") ~= push then
			player:SetAttribute("MissionBarPushRow", push)
		end
	end
end

-- (tests) the pieces' rects in screen px
function Bar.layout(): any
	if not ui then
		return nil
	end
	local function r(g: GuiObject): any
		return { x = g.AbsolutePosition.X, y = g.AbsolutePosition.Y, w = g.AbsoluteSize.X, h = g.AbsoluteSize.Y }
	end
	return { root = r(ui.root), track = r(ui.track), circle = r(ui.disc), quit = r(ui.quit), info = r(ui.info), title = r(ui.title), w = ui.W, compact = ui.compact }
end

return Bar
