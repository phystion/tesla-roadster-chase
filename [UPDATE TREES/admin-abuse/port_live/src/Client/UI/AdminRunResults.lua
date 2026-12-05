--!strict
-- AdminRunResults: the screen after Admin Abuse's run is over for you (user, 11-06: "Have a screen after getting caught that tells them what items they
-- got and have popup effects in a layered animated container for each item so they can see"). Caught: RUN OVER (after the busted screen); the 30 minutes
-- made: ESCAPED (after the full bar's hold). The time you lasted, big; then each thing the run gave you on its own card, popping in one after another:
-- the cash (one card, all of it), each kind of crate (x how many), the exclusive paint (Config.Run.PaintImage: the Astra picture of the car in it, a
-- wider card). A card is layers: a shadow under it, a ring bursting out behind it, its plate (the reward's colour, an outline a darker shade of it), a
-- light top, the icon, the amount, and a shine across once it's in. Nothing earned: a dim cash card at 0. OK closes it (and Hold s by itself).
--   Results.show({ why = "caught" | "done", seconds = n, paid = marks paid })      Results.hide()
--   Results.itemsFor(paid) -> the cards (checks)                                 Results.debugScreen (tools: a screen size to lay out for)
-- Sizes follow the screen like AdminRunBar's: a size on a 1280 x 720 screen, kept at a least size a phone can read. Every place is worked out here
-- (no automatic sizes), so nothing moves when the cards or OK come in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local Results = {}
Results.debugScreen = nil :: Vector2?
Results.Hold = 14 -- s it stays if nobody presses OK
Results.Every = 0.28 -- s between two cards popping
-- the paint's card: this many cards wide (a wide picture only; its bucket, square since 11-06, gets an ordinary card)
Results.PaintWide = if (Config.Run.PaintImageAspect or 1) > 1.5 then 2.4 else 1

local player = Players.LocalPlayer
local cur: any = nil -- { gui, dim, scale }
local token = 0

local GOLD = Color3.fromRGB(255, 200, 70)
local RED = Color3.fromRGB(255, 52, 52)
local CARD = {
	cash = { fill = Color3.fromRGB(40, 120, 70), glow = Color3.fromRGB(110, 230, 140) },
	Street = { fill = Color3.fromRGB(46, 96, 170), glow = Color3.fromRGB(120, 190, 255) },
	Pro = { fill = Color3.fromRGB(120, 60, 170), glow = Color3.fromRGB(205, 140, 255) },
	paint = { fill = Color3.fromRGB(16, 44, 120), glow = Color3.fromRGB(90, 220, 255) },
	none = { fill = Color3.fromRGB(46, 50, 58), glow = Color3.fromRGB(110, 116, 126) },
}

local function sizeOf(design: number, least: number, k: number): number
	return math.floor(math.max(least, design * k) + 0.5)
end

local function darker(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function short(n: number): string
	if n >= 1000000 then
		return (string.gsub(string.format("%.1fM", n / 1000000), "%.0M", "M"))
	elseif n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return tostring(math.floor(n))
end

local function sound(kind: string, pitch: number?)
	pcall(function()
		local S = require(script.Parent:WaitForChild("UISounds", 2) :: ModuleScript) :: any
		S.play(kind, pitch)
	end)
end

local function tween(o: Instance, t: number, props: any, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- An outline round o, a darker shade of what it goes round, on the edge (no seam round rounded frames)
local function edge(o: Instance, color: Color3, thickness: number, mode: Enum.ApplyStrokeMode?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	s.Parent = o
	return s
end

-- What the run gave: the marks paid, in Config.Run.Marks order, as cards
function Results.itemsFor(paid: number): { any }
	local R = Config.Run
	local cash, paint = 0, false
	local crates, crateOrder = {} :: { [string]: number }, {} :: { string }
	for i = 1, math.clamp(math.floor(tonumber(paid) or 0), 0, #R.Marks) do
		local m = R.Marks[i]
		cash += m.cash or 0
		if m.crate then
			if not crates[m.crate] then
				table.insert(crateOrder, m.crate)
			end
			crates[m.crate] = (crates[m.crate] or 0) + 1
		end
		if m.paint then
			paint = true
		end
	end
	local out = {}
	if cash > 0 then
		table.insert(out, { kind = "cash", amount = cash })
	end
	for _, c in crateOrder do
		table.insert(out, { kind = "crate", tier = c, count = crates[c] })
	end
	if paint then
		table.insert(out, { kind = "paint" })
	end
	if #out == 0 then
		table.insert(out, { kind = "none" })
	end
	return out
end

-- One card, built hidden; returns it and a function that pops it in.
local function card(parent: Instance, item: any, w: number, h: number, x: number, k: number, order: number): (Frame, () -> ())
	local style = if item.kind == "crate" then (CARD[item.tier] or CARD.Street) else (CARD[item.kind] or CARD.none)
	local S = h
	local r = math.floor(S * 0.16)
	local slot = frame(parent, { Name = "Item" .. order, Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, 0), ZIndex = 3 })
	-- a soft glow and a ring bursting out behind it
	local glow = UIKit.circle(slot, math.floor(math.max(w, h) * 1.1), { Name = "Glow", BackgroundColor3 = style.glow, BackgroundTransparency = 1, ZIndex = 3 })
	local glowScale = Instance.new("UIScale")
	glowScale.Scale = 0.5
	glowScale.Parent = glow
	local ring = UIKit.circle(slot, math.floor(math.max(w, h) * 0.95), { Name = "Ring", BackgroundTransparency = 1, ZIndex = 3 })
	local ringEdge = edge(ring, style.glow, math.max(2, math.floor(S * 0.06)))
	ringEdge.Transparency = 1
	local ringScale = Instance.new("UIScale")
	ringScale.Scale = 0.5
	ringScale.Parent = ring
	-- the card (its UIScale pops it)
	local holder = frame(slot, { Name = "Card", Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
	local pop = Instance.new("UIScale")
	pop.Scale = 0
	pop.Parent = holder
	local shadow = frame(holder, {
		Name = "Shadow", BackgroundTransparency = 0.55, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, math.max(2, math.floor(S * 0.05))), ZIndex = 4,
	})
	corner(shadow, r)
	local plate = frame(holder, { Name = "Plate", BackgroundTransparency = 0, BackgroundColor3 = style.fill, Size = UDim2.fromScale(1, 1), ZIndex = 5 })
	corner(plate, r)
	edge(plate, darker(style.fill, 0.55), math.max(2, math.floor(S * 0.045)))
	-- light on the top half (its own rounded shape, so the corners stay round)
	local light = frame(plate, { Name = "Light", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	corner(light, r)
	local lg = Instance.new("UIGradient")
	lg.Rotation = 90
	lg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.74), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 1) })
	lg.Parent = light
	-- the picture or the icon and its amount
	if item.kind == "paint" then
		local id = Config.Run.PaintImage
		local can, layer = Config.Run.PaintCan, Config.Run.PaintLayer
		if type(can) == "number" and can > 0 and type(layer) == "number" and layer > 0 then
			-- (11-06) the moving paint as the shop draws it: its can with the paint's own layer, EXCLUSIVE under it like the other cards' amounts
			for z, part in { can, layer } do
				local im = Instance.new("ImageLabel")
				im.Name = if z == 1 then "Can" else "Paint"
				im.BackgroundTransparency = 1
				im.Image = "rbxassetid://" .. part
				im.ScaleType = Enum.ScaleType.Fit
				im.AnchorPoint = Vector2.new(0.5, 0.5)
				im.Position = UDim2.fromScale(0.5, 0.4)
				im.Size = UDim2.fromScale(0.66, 0.66)
				im.ZIndex = 6 + z
				im.Parent = plate
			end
			local word = Config.Run.PaintLabel
			if type(word) == "string" and word ~= "" then
				local ts = sizeOf(18, 11, k)
				local w = label(plate, word, ts, F.display, Config.Run.PaintLabelColor or C.white, {
					Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
					TextXAlignment = UIKit.CENTER, ZIndex = 9, TextScaled = true,
				})
				local cap = Instance.new("UITextSizeConstraint")
				cap.MaxTextSize = ts
				cap.Parent = w
			end
		elseif type(id) == "number" and id > 0 then
			local im = Instance.new("ImageLabel")
			im.Name = "Paint"
			im.BackgroundTransparency = 1
			im.Image = "rbxassetid://" .. id
			im.ScaleType = Enum.ScaleType.Fit
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.5)
			im.Size = if Results.PaintWide > 1 then UDim2.fromScale(0.92, 0.84) else UDim2.fromScale(0.78, 0.78)
			im.ZIndex = 7
			im.Parent = plate
		else
			local sw = UIKit.circle(plate, math.floor(h * 0.6), { Name = "Swatch", BackgroundColor3 = Config.Run.PaintColor, BackgroundTransparency = 0, ZIndex = 7 })
			edge(sw, darker(Config.Run.PaintColor, 0.5), math.max(2, math.floor(S * 0.04)))
		end
	else
		local id = if item.kind == "crate" then ProgressConfig.Icons["crate_" .. string.lower(item.tier)] else ProgressConfig.Icons.cash
		local im = Instance.new("ImageLabel")
		im.Name = "Icon"
		im.BackgroundTransparency = 1
		im.Image = id or ""
		im.ImageTransparency = if item.kind == "none" then 0.55 else 0
		im.ScaleType = Enum.ScaleType.Fit
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.5, 0.4)
		im.Size = UDim2.fromScale(0.6, 0.6)
		im.ZIndex = 7
		im.Parent = plate
		local text = if item.kind == "cash" then "+" .. short(item.amount) elseif item.kind == "crate" then "x" .. tostring(item.count) else "0"
		local tc = if item.kind == "cash" then GOLD elseif item.kind == "none" then C.muted else C.white
		local ts = sizeOf(18, 11, k)
		local amt = label(plate, text, ts, F.display, tc, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 8,
		})
		amt.TextSize = ts
		edge(amt, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
	end
	-- the shine that crosses it once it's in: a bright band in a gradient, moved across (stays inside the round corners)
	local shine = frame(plate, { Name = "Shine", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 9 })
	corner(shine, r)
	local sg = Instance.new("UIGradient")
	sg.Rotation = 20
	sg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
	})
	sg.Offset = Vector2.new(-1, 0)
	sg.Parent = shine
	local function popIn()
		if not slot.Parent then
			return
		end
		glow.BackgroundTransparency = 0.55
		tween(glowScale, 0.6, { Scale = 1.35 })
		tween(glow, 0.6, { BackgroundTransparency = 1 })
		ringEdge.Transparency = 0.1
		tween(ringScale, 0.55, { Scale = 1.6 })
		tween(ringEdge, 0.55, { Transparency = 1 })
		tween(pop, 0.34, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.3, function()
			if sg.Parent then
				tween(sg, 0.6, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			end
		end)
	end
	return slot, popIn
end

function Results.hide()
	token += 1
	local c = cur
	cur = nil
	if c then
		tween(c.scale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		tween(c.dim, 0.25, { BackgroundTransparency = 1 })
		task.delay(0.27, function()
			c.gui:Destroy()
		end)
	end
end

function Results.show(data: any)
	Results.hide()
	token += 1
	local my = token
	local g = Instance.new("ScreenGui")
	g.Name = "AdminRunResults"
	g.ResetOnSpawn = false
	g.DisplayOrder = 62
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = player:WaitForChild("PlayerGui")
	local screen = Results.debugScreen or g.AbsoluteSize
	if screen.X < 10 then
		screen = if workspace.CurrentCamera then workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	end
	local k = math.clamp(math.min(screen.X / 1280, screen.Y / 720), 0.3, 3.2)
	local done = data.why == "done"
	-- the dim (lets touches through: the car's controls stay under it)
	local dim = frame(g, { Name = "Dim", BackgroundTransparency = 1, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1) })
	tween(dim, 0.3, { BackgroundTransparency = 0.45 })
	-- the sizes, shrunk together if the cards don't fit across
	local items = Results.itemsFor(data.paid or 0)
	local S = sizeOf(96, 56, k)
	local gap = sizeOf(14, 8, k)
	local pad = sizeOf(22, 12, k)
	local function widthOf(it: any, s: number): number
		return if it.kind == "paint" then math.floor(s * Results.PaintWide) else s
	end
	local function rowOf(s: number, gp: number): number
		local wsum = 0
		for _, it in items do
			wsum += widthOf(it, s)
		end
		return wsum + gp * (#items - 1)
	end
	local maxW = math.floor(screen.X * 0.94)
	local rowW = rowOf(S, gap)
	if rowW + pad * 2 > maxW then
		local f = (maxW - pad * 2) / rowW
		S, gap = math.floor(S * f), math.max(4, math.floor(gap * f))
		rowW = rowOf(S, gap)
	end
	local titleS = sizeOf(34, 18, k)
	local clockS = sizeOf(24, 14, k)
	local bh = sizeOf(42, 26, k)
	local g2 = sizeOf(10, 6, k)
	local W = math.min(math.max(sizeOf(380, 240, k), rowW + pad * 2), maxW)
	local yTitle = pad
	local yClock = yTitle + titleS + 4 + g2
	local yRow = yClock + clockS + 2 + math.floor(g2 * 1.6)
	local yBtn = yRow + S + math.floor(g2 * 1.8)
	local H = yBtn + bh + pad
	-- the panel: its fill, an outline a darker shade of it, a shadow under it; pops up
	local wrap = frame(g, { Name = "Wrap", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H) })
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = wrap
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local R = sizeOf(18, 10, k)
	local shadow = frame(wrap, { Name = "Shadow", BackgroundTransparency = 0.5, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, sizeOf(6, 3, k)) })
	corner(shadow, R)
	local panel = frame(wrap, { Name = "Panel", BackgroundTransparency = 0, BackgroundColor3 = C.panel, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(panel, R)
	edge(panel, C.charcoal, math.max(2, sizeOf(3, 2, k)))
	local sheen = frame(panel, { Name = "Sheen", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(sheen, R)
	local shg = Instance.new("UIGradient")
	shg.Rotation = 90
	shg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(1, 1) })
	shg.Parent = sheen
	-- the title, and the time you lasted
	local hue = if done then GOLD else RED
	local title = label(panel, if done then "ESCAPED" else "RUN OVER", titleS, F.display, C.white, {
		Name = "Title", Position = UDim2.fromOffset(0, yTitle), Size = UDim2.new(1, 0, 0, titleS + 4), TextXAlignment = UIKit.CENTER, ZIndex = 3,
	})
	title.TextSize = titleS
	local tgr = Instance.new("UIGradient")
	tgr.Color = ColorSequence.new(hue:Lerp(C.white, 0.35), darker(hue, 0.8))
	tgr.Rotation = 90
	tgr.Parent = title
	edge(title, darker(hue, 0.3), math.max(1.5, titleS * 0.08), Enum.ApplyStrokeMode.Contextual)
	local s = math.max(0, math.floor(tonumber(data.seconds) or 0))
	local clock = label(panel, string.format("%d:%02d", s // 60, s % 60), clockS, F.display, C.silver, {
		Name = "Time", Position = UDim2.fromOffset(0, yClock), Size = UDim2.new(1, 0, 0, clockS + 2), TextXAlignment = UIKit.CENTER, ZIndex = 3,
	})
	clock.TextSize = clockS
	-- the cards, centred
	local row = frame(panel, { Name = "Items", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, yRow), Size = UDim2.fromOffset(rowW, S), ZIndex = 3 })
	local pops = {}
	local x = 0
	for i, it in items do
		local w = widthOf(it, S)
		local _, popIn = card(row, it, w, S, x, k, i)
		x += w + gap
		pops[i] = { popIn, it }
	end
	-- OK: in its place from the start, shown once the cards are in
	local btn = Instance.new("TextButton")
	btn.Name = "OK"
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = C.red
	btn.BorderSizePixel = 0
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.Position = UDim2.new(0.5, 0, 0, yBtn)
	btn.Size = UDim2.fromOffset(sizeOf(150, 90, k), bh)
	btn.Text = "OK"
	btn.Font = F.display
	btn.TextSize = sizeOf(18, 11, k)
	btn.TextColor3 = C.white
	btn.ZIndex = 3
	btn.Visible = false
	btn.Parent = panel
	corner(btn, math.floor(bh * 0.5))
	edge(btn, darker(C.red, 0.55), math.max(2, sizeOf(2.5, 1.5, k)))
	btn.Activated:Connect(function()
		sound("click")
		Results.hide()
	end)
	cur = { gui = g, dim = dim, scale = scale }
	-- one after another
	task.spawn(function()
		task.wait(0.35)
		for i, p in pops do
			if token ~= my then
				return
			end
			p[1]()
			sound(if p[2].kind == "paint" then "confirm" elseif p[2].kind == "none" then "back" else "reward", 1 + 0.06 * (i - 1))
			task.wait(Results.Every)
		end
		if token ~= my then
			return
		end
		btn.Visible = true
		pcall(function()
			if GuiService:IsTenFootInterface() or UserInputService.GamepadEnabled then
				GuiService.SelectedObject = btn
			end
		end)
		task.wait(Results.Hold)
		if token == my then
			Results.hide()
		end
	end)
	return g
end

return Results
