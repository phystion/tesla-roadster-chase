--!strict
-- AdminRunResults: the screen after Admin Abuse's run is over for you (user, 11-06: "Have a screen after getting caught that tells them what items they
-- got and have popup effects in a layered animated container for each item so they can see"). Caught: RUN OVER (after the busted screen); the 30 minutes
-- made: ESCAPED (after the full bar's hold). The time you lasted, big; then each thing the run gave you on its own card, popping in one after another:
-- the cash (one card, all of it), each kind of crate (x how many), the exclusive paint (Config.runPaintLayers: Admin Purple's picture since
-- 2026-11-28, Admin Green's 11-21 .. 11-28). A card is layers: a shadow under it, a ring bursting out behind it, its plate (the reward's colour, an outline a darker shade of it), a
-- light top, the icon, the amount, and a shine across once it's in. Nothing earned: a dim cash card at 0. OK closes it (and Hold s by itself).
--   Results.show({ why = "caught" | "done", seconds = n, paid = marks paid })      Results.hide()
--   Results.showRewards({ title?, sub?, items }): the same popup for a reward code (2026-11-07, user: "for the codes make it have the
--   popup when you do the police escape reward"; SettingsPanel): REDEEMED over the code, a card per thing it gave: { kind = "cash",
--   amount } / { kind = "crate", tier, count } / { kind = "boost", mult, seconds } (the cash icon, its x, how long) / { kind = "item",
--   slot, id } (its shop card art, EXCLUSIVE under it for an item nobody can buy).
--   Results.itemsFor(paid) -> the cards (checks)                                 Results.debugScreen (tools: a screen size to lay out for)
-- Sizes follow the screen like AdminRunBar's: a size on a 1280 x 720 screen, kept at a least size a phone can read. Every place is worked out here
-- (no automatic sizes), so nothing moves when the cards or OK come in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService") -- V5 2026-11-28 (showSky's pad keys)

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig")) :: any
local GameConfig = require(Shared:WaitForChild("Config")) :: any -- (the game's items: a code's item card)

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local Results = {}
Results.debugScreen = nil :: Vector2?
Results.Hold = 14 -- s it stays if nobody presses OK
Results.Every = 0.28 -- s between two cards popping
-- the paint's card: this many cards wide (a wide picture only: Config.Run.PaintImageAspect, none since 2026-11-21; its bucket and its icon, square,
-- get an ordinary card)
Results.PaintWide = if ((Config.Run :: any).PaintImageAspect or 1) > 1.5 then 2.4 else 1

local player = Players.LocalPlayer
local cur: any = nil -- { gui, dim, scale }
local token = 0

local GOLD = Color3.fromRGB(255, 200, 70)
local RED = Color3.fromRGB(255, 52, 52)
local CARD = {
	cash = { fill = Color3.fromRGB(40, 120, 70), glow = Color3.fromRGB(110, 230, 140) },
	Street = { fill = Color3.fromRGB(46, 96, 170), glow = Color3.fromRGB(120, 190, 255) },
	Pro = { fill = Color3.fromRGB(120, 60, 170), glow = Color3.fromRGB(205, 140, 255) },
	-- RUN FROM THE CIA's paint: from the run's config since ADMIN PURPLE 2026-11-28 (Config.Run.PaintPlate, the glow its PaintLabelColor: Admin
	-- Purple's purples); Admin Green's 14, 84, 38 / 110, 255, 140 (the fallbacks here) 11-21 .. 11-28, Admin Blue's 16, 44, 120 / 90, 220, 255 before
	paint = { fill = (Config.Run :: any).PaintPlate or Color3.fromRGB(14, 84, 38), glow = Config.Run.PaintLabelColor or Color3.fromRGB(110, 255, 140) },
	none = { fill = Color3.fromRGB(46, 50, 58), glow = Color3.fromRGB(110, 116, 126) },
	-- a reward code's (2026-11-07): the timed cash boost in the HUD chip's gold, an item in the Admin Blue paint card's blues
	boost = { fill = Color3.fromRGB(150, 104, 18), glow = Color3.fromRGB(255, 214, 90) },
	item = { fill = Color3.fromRGB(16, 44, 120), glow = Color3.fromRGB(90, 220, 255) },
	-- the MONEY RUN's exclusive paint, wing and boost (2026-11-13; the boost 2026-11-20): the bags' gold
	prizePaint = { fill = Color3.fromRGB(146, 96, 14), glow = Color3.fromRGB(255, 214, 90) },
	prizeWing = { fill = Color3.fromRGB(146, 96, 14), glow = Color3.fromRGB(255, 214, 90) },
	prizeBoost = { fill = Color3.fromRGB(146, 96, 14), glow = Color3.fromRGB(255, 214, 90) },
}
-- an item card's word (a reward code's Admin Blue trail): Admin Blue's light, the run paint's word colour until 2026-11-21 (that one is green since)
local ITEM_WORD = Color3.fromRGB(110, 205, 255)
-- an item card's slot icon when it has no card art (ShopCrates' SLOT_ICON keys, ProgressConfig.Icons)
local SLOT_ICON = { Paint = "paint", Tint = "tint", Underglow = "underglow", BoostColor = "flame", Trail = "trail", Engine = "engine", Body = "car" }
local cardArtMod: any = nil
local function cardArt(): any
	if cardArtMod == nil then
		local m = script.Parent:FindFirstChild("CardArt")
		local ok, mod = pcall(function(): any
			return if m then require(m :: ModuleScript) else nil
		end)
		cardArtMod = if ok and type(mod) == "table" then mod else false
	end
	return cardArtMod or nil
end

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
	-- (item.style: a card's own fill and glow; the MONEY RUN's cards come in its theme's, EventConfig.Theme.Cards)
	local style = item.style or (if item.kind == "crate" then (CARD[item.tier] or CARD.Street) else (CARD[item.kind] or CARD.none))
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
	if item.kind == "prizeGlider" then
		-- V5 2026-11-28: THE ADMIN GLIDER (RING RUN's landing): the glider in 3D (UI/ItemPreview "Glider"), else its swatch disc
		-- (UI/CardArt.gliderDisc); PrizeLabel under it
		local EC = item.config
		local box = frame(plate, { Name = "Glider3D", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.7, 0.7), ZIndex = 7 })
		Instance.new("UIAspectRatioConstraint").Parent = box -- (square: the picture is framed for one)
		local okP, p = pcall(function(): any
			local m = script.Parent:FindFirstChild("ItemPreview")
			return if m then (require :: any)(m).attach(box, "Glider", { Glider = item.id }) else nil
		end)
		if okP and type(p) == "table" and p.viewport ~= nil then
			p.viewport.ZIndex = 7
		else
			box:Destroy()
			local CA = cardArt()
			if CA and CA.gliderDisc then
				local disc = CA.gliderDisc(plate, item.id, math.floor(S * 0.5))
				disc.Position = UDim2.fromScale(0.5, 0.4)
				disc.ZIndex = 7
				for _, d in disc:GetDescendants() do
					if d:IsA("GuiObject") then
						d.ZIndex = 8
					end
				end
			end
		end
		local ts = sizeOf(18, 11, k)
		local w = label(plate, EC.PrizeLabel or "EXCLUSIVE", ts, F.display, style.text or style.glow, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 9, TextScaled = true,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = ts
		cap.Parent = w
		if not style.plain then
			edge(w, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
		end
	elseif item.kind == "prizeRims" then
		-- RING RUN 2026-11-27: the SKY RING rims: the real wheel in 3D (UI/ItemPreview "Rims", as the wing's 3D prize), else the
		-- event's stand-in image (item.config.Icons.rims: the garage's RIMS tab icon); PrizeLabel under it
		local EC = item.config
		local box = frame(plate, { Name = "Rims3D", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.66, 0.66), ZIndex = 7 })
		Instance.new("UIAspectRatioConstraint").Parent = box -- (square: the picture is framed for one)
		local okP, p = pcall(function(): any
			local m = script.Parent:FindFirstChild("ItemPreview")
			local slot = EC.RimsSlot or "Rims"
			return if m then (require :: any)(m).attach(box, slot, { [slot] = EC.RimsId or "SkyRing" }) else nil
		end)
		if okP and type(p) == "table" and p.viewport ~= nil then
			p.viewport.ZIndex = 7
		else
			box:Destroy()
			local im = Instance.new("ImageLabel")
			im.Name = "Art"
			im.BackgroundTransparency = 1
			im.Image = (type(EC.Icons) == "table" and EC.Icons.rims) or ""
			im.ScaleType = Enum.ScaleType.Fit
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.4)
			im.Size = UDim2.fromScale(0.66, 0.66)
			im.ZIndex = 7
			im.Parent = plate
		end
		local ts = sizeOf(18, 11, k)
		local w = label(plate, EC.PrizeLabel or "EXCLUSIVE", ts, F.display, style.text or style.glow, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 9, TextScaled = true,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = ts
		cap.Parent = w
		if not style.plain then
			edge(w, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
		end
	elseif item.kind == "prizePaint" or item.kind == "prizeWing" or item.kind == "prizeBoost" or item.kind == "prizeTrail" then -- (prizeTrail: ADMIN RED 2026-11-28)
		-- (2026-11-13) the MONEY RUN's exclusives (Shared/AdminAbuse/EventConfig): the cosmetics' own pictures of them where this
		-- build has them (the wing's own image, 2026-11-14, else the wing in 3D; the paint's bucket; the boost's own image, 2026-11-20:
		-- EventConfig.wingImage / wingPicture / paintLayers / boostImage), else the stand-ins (the garage's WING icon, the shop's paint
		-- bucket in PaintColor, the shop's JETS icon); PrizeLabel under it. It needs no Shared/Config Cosmetics row
		local EC = item.config
		local I = EC.Icons
		local ids: { any } = {}
		if item.kind == "prizeWing" then
			local art = EC.wingImage()
			if art ~= "" then
				ids = { { art } }
			else
				local box = frame(plate, { Name = "Wing3D", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromScale(0.66, 0.66), ZIndex = 7 })
				Instance.new("UIAspectRatioConstraint").Parent = box -- (square: the picture is framed for one)
				local p = EC.wingPicture(box, script.Parent)
				if p then
					p.viewport.ZIndex = 7
				else
					box:Destroy()
					ids = { { I.wing } }
				end
			end
		elseif item.kind == "prizeBoost" then
			ids = { { EC.boostImage() } }
		elseif item.kind == "prizeTrail" then
			ids = EC.trailLayers() -- ADMIN RED 2026-11-28: the Admin Red trail (its own picture, else the shop's TRAIL card art in its red)
		else
			ids = EC.paintLayers()
		end
		for z, part in ids do
			local im = Instance.new("ImageLabel")
			im.Name = if z == 1 then "Art" else "Paint"
			im.BackgroundTransparency = 1
			im.Image = part[1]
			if part[2] then
				im.ImageColor3 = part[2]
			end
			im.ScaleType = Enum.ScaleType.Fit
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.4)
			im.Size = UDim2.fromScale(0.66, 0.66)
			im.ZIndex = 6 + z
			im.Parent = plate
		end
		local ts = sizeOf(18, 11, k)
		local w = label(plate, EC.PrizeLabel, ts, F.display, style.text or style.glow, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 9, TextScaled = true,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = ts
		cap.Parent = w
		if not style.plain then -- (dark words on a bright plate need no edge)
			edge(w, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
		end
	elseif item.kind == "paint" then
		-- RUN FROM THE CIA's paint (Admin Purple since ADMIN PURPLE 2026-11-28, Admin Green 11-21 .. 11-28): Config.runPaintLayers, the same picture as the Money Run's card (the paint's own
		-- Astra picture once uploaded, else the shop's can with its bucket layer; 11-06 .. 11-20 the can with Admin Blue's layer), EXCLUSIVE under it
		-- like the other cards' amounts, in the paint's light colour
		for z, part in Config.runPaintLayers() do
			local im = Instance.new("ImageLabel")
			im.Name = if z == 1 then "Can" else "Paint"
			im.BackgroundTransparency = 1
			im.Image = part[1]
			if part[2] then
				im.ImageColor3 = part[2]
			end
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
	elseif item.kind == "boost" then
		-- a reward code's timed cash boost: the cash icon with its x beside it, how long under it
		local im = Instance.new("ImageLabel")
		im.Name = "Icon"
		im.BackgroundTransparency = 1
		im.Image = ProgressConfig.Icons.cash or ""
		im.ScaleType = Enum.ScaleType.Fit
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.36, 0.4)
		im.Size = UDim2.fromScale(0.5, 0.5)
		im.ZIndex = 7
		im.Parent = plate
		local m = tonumber(item.mult) or 2
		local bs = math.max(12, math.floor(S * 0.3))
		local mx = label(plate, "x" .. (if m == math.floor(m) then tostring(math.floor(m)) else string.format("%.1f", m)), bs, F.display, GOLD, {
			Name = "Multi", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.72, 0.42), Size = UDim2.fromOffset(bs * 2, bs + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 8,
		})
		mx.TextSize = bs
		edge(mx, darker(style.fill, 0.35), math.max(1, bs * 0.09), Enum.ApplyStrokeMode.Contextual)
		local secs = math.max(0, math.floor(tonumber(item.seconds) or 0))
		local ts = sizeOf(18, 11, k)
		local amt = label(plate, string.format("%d:%02d", secs // 60, secs % 60), ts, F.display, C.white, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 8,
		})
		amt.TextSize = ts
		edge(amt, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
	elseif item.kind == "item" then
		-- an item (a reward code's Admin Blue trail): its shop card art (UI/CardArt; the trail's glints twinkle), else its slot's icon;
		-- EXCLUSIVE under it for an item nobody can buy (GameConfig.ownedOnly), else its name
		local it = GameConfig.findCosmetic(item.slot, item.id)
		local CA = cardArt()
		local drawn = false
		if it and CA and CA.has(item.slot, it) then
			drawn = CA.draw(plate, item.slot, it, math.floor(h * 1.15), { at = Vector2.new(0.5, 0.42), zIndex = 7 }) ~= nil
		end
		if not drawn then
			local im = Instance.new("ImageLabel")
			im.Name = "Icon"
			im.BackgroundTransparency = 1
			im.Image = ProgressConfig.Icons[SLOT_ICON[tostring(item.slot)] or ""] or ""
			im.ScaleType = Enum.ScaleType.Fit
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.4)
			im.Size = UDim2.fromScale(0.6, 0.6)
			im.ZIndex = 7
			im.Parent = plate
		end
		local word = if it and GameConfig.ownedOnly and GameConfig.ownedOnly(it) then "EXCLUSIVE" else string.upper(if it then it.name else "")
		local ts = sizeOf(18, 11, k)
		local amt = label(plate, word, ts, F.display, ITEM_WORD, {
			Name = "Amount", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(S * 0.06)), Size = UDim2.new(1, -4, 0, ts + 2),
			TextXAlignment = UIKit.CENTER, ZIndex = 9, TextScaled = true,
		})
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = ts
		cap.Parent = amt
		edge(amt, darker(style.fill, 0.4), math.max(1, ts * 0.09), Enum.ApplyStrokeMode.Contextual)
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
		local tc = style.text or (if item.kind == "cash" then GOLD elseif item.kind == "none" then C.muted else C.white)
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

local padBound = false -- V5 2026-11-28: showSky's A / Return / B bound
local PAD_ACTION = "RoadsterSkyResultsOK"
function Results.hide()
	token += 1
	if padBound then
		padBound = false
		pcall(function()
			ContextActionService:UnbindAction(PAD_ACTION)
		end)
	end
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

-- The panel: the title in its colour, a line under it (the time lasted; a code), the cards popping in one after another, OK.
-- look (2026-11-14, the MONEY RUN: EventConfig.Theme): the panel in a theme's own colours: its fill and outline, a lip under it, the
-- title from the theme's yellow down to its orange with a dark amber edge, OK a gold button (orange to yellow on white, a darker
-- lip under it, dark brown words: they read on both ends of it). nil = the game's own, as ever.
-- V5 2026-11-28: opts (RING RUN's showSky only; nil = as before): { pad = true } the OK shows the A glyph on a gamepad and A /
-- Return / B close it; { safe = true } the panel inside 90 % of the safe area (the device's insets under Roblox's top bar, read
-- by a probe ScreenGui; Results.debugSafe = { x, y, w, h } in tools)
Results.debugSafe = nil :: any
local function safeArea(screen: Vector2): (number, number, number, number)
	if Results.debugSafe then
		local s = Results.debugSafe
		return s.x, s.y, s.w, s.h
	end
	local ok, x, y, w, h = pcall(function()
		local probe = Instance.new("ScreenGui")
		probe.Name = "AdminRunResultsSafe"
		probe.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		probe.Parent = player:WaitForChild("PlayerGui")
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.Parent = probe
		local p, s = f.AbsolutePosition, f.AbsoluteSize
		-- (the results' ScreenGui ignores the top bar: its 0 is the screen's top)
		local inset = GuiService:GetGuiInset()
		probe:Destroy()
		return p.X, p.Y + inset.Y, s.X, s.Y
	end)
	if ok and type(w) == "number" and w > 10 and h > 10 then
		return x, y, w, h
	end
	return 0, 0, screen.X, screen.Y
end

local function present(titleText: string, hue: Color3, line: string, items: { any }, look: any?, opts: any?): ScreenGui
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
	-- the dim (lets touches through: the car's controls stay under it)
	local dim = frame(g, { Name = "Dim", BackgroundTransparency = 1, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1) })
	tween(dim, 0.3, { BackgroundTransparency = 0.45 })
	-- the sizes, shrunk together if the cards don't fit across
	local S = sizeOf(96, 56, k)
	local gap = sizeOf(14, 8, k)
	local pad = sizeOf(22, 12, k)
	local function widthOf(it: any, s: number): number
		return if it.kind == "paint" then math.floor(s * Results.PaintWide) elseif it.kind == "item" then math.floor(s * Results.ItemWide) else s
	end
	local function rowOf(s: number, gp: number): number
		local wsum = 0
		for _, it in items do
			wsum += widthOf(it, s)
		end
		return wsum + gp * (#items - 1)
	end
	local maxW = math.floor(screen.X * 0.94)
	local sx, sy, sw, sh = 0, 0, screen.X, screen.Y -- (V5 2026-11-28: the safe area, opts.safe only)
	if opts and opts.safe then
		sx, sy, sw, sh = safeArea(screen)
		maxW = math.min(maxW, math.floor(sw * 0.9))
	end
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
	local fitK = 1
	if opts and opts.safe then
		-- V5 2026-11-28: centred in the safe area, never more than 90 % of it (a phone's short screen: the whole card scaled down)
		wrap.Position = UDim2.fromOffset(math.floor(sx + sw / 2), math.floor(sy + sh / 2))
		fitK = math.min(1, (sh * 0.9) / math.max(1, H), (sw * 0.9) / math.max(1, W))
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85 * fitK
	scale.Parent = wrap
	tween(scale, 0.3, { Scale = fitK }, Enum.EasingStyle.Back)
	local R = sizeOf(18, 10, k)
	local shadow = frame(wrap, {
		Name = "Shadow", BackgroundTransparency = if look then 0.15 else 0.5, BackgroundColor3 = if look then look.PanelEdge else C.black,
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, sizeOf(6, 3, k)),
	})
	corner(shadow, R)
	local panel = frame(wrap, { Name = "Panel", BackgroundTransparency = 0, BackgroundColor3 = if look then look.Panel else C.panel, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(panel, R)
	edge(panel, if look then look.PanelEdge else C.charcoal, math.max(2, sizeOf(3, 2, k)))
	local sheen = frame(panel, { Name = "Sheen", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(sheen, R)
	local shg = Instance.new("UIGradient")
	shg.Rotation = 90
	shg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.35, 1), NumberSequenceKeypoint.new(1, 1) })
	shg.Parent = sheen
	-- the title, and the time you lasted
	local title = label(panel, titleText, titleS, F.display, C.white, {
		Name = "Title", Position = UDim2.fromOffset(0, yTitle), Size = UDim2.new(1, 0, 0, titleS + 4), TextXAlignment = UIKit.CENTER, ZIndex = 3,
	})
	title.TextSize = titleS
	local tgr = Instance.new("UIGradient")
	tgr.Color = if look then ColorSequence.new(look.Yellow, look.Orange) else ColorSequence.new(hue:Lerp(C.white, 0.35), darker(hue, 0.8))
	tgr.Rotation = 90
	tgr.Parent = title
	edge(title, if look then look.Edge else darker(hue, 0.3), math.max(1.5, titleS * 0.08), Enum.ApplyStrokeMode.Contextual)
	local clock = label(panel, line, clockS, F.display, if look then look.Text else C.silver, {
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
	local btnLip: Frame? = nil
	if look then
		-- a gold button: yellow down to orange on white, a darker lip under it, an outline a darker shade of it, dark brown words
		btn.BackgroundColor3 = C.white
		btn.TextColor3 = look.TextEdge
		local bg = Instance.new("UIGradient")
		bg.Rotation = 90
		bg.Color = ColorSequence.new(look.Yellow, look.Orange)
		bg.Parent = btn
		local lip = frame(panel, {
			Name = "OKLip", BackgroundTransparency = 0, BackgroundColor3 = look.Lip, AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, yBtn + math.max(2, sizeOf(3, 2, k))), Size = btn.Size, ZIndex = 2, Visible = false,
		})
		corner(lip, math.floor(bh * 0.5))
		btnLip = lip
		edge(btn, look.Edge, math.max(2, sizeOf(2.5, 1.5, k)))
	else
		edge(btn, darker(C.red, 0.55), math.max(2, sizeOf(2.5, 1.5, k)))
	end
	btn.Activated:Connect(function()
		sound("click")
		Results.hide()
	end)
	local padGlyph: any = nil
	if opts and opts.pad then
		-- V5 2026-11-28: a gamepad's A glyph before OK (shown while the last input is a gamepad), the words moved right of it
		local gs = math.floor(bh * 0.62)
		padGlyph = UIKit.padImage(btn, Enum.KeyCode.ButtonA, gs)
		if padGlyph then
			padGlyph.Name = "PadA"
			padGlyph.AnchorPoint = Vector2.new(0, 0.5)
			padGlyph.Position = UDim2.new(0, math.floor(bh * 0.3), 0.5, 0)
			padGlyph.ZIndex = 4
			padGlyph.Visible = false
		end
	end
	cur = { gui = g, dim = dim, scale = scale }
	-- one after another
	task.spawn(function()
		task.wait(0.35)
		for i, p in pops do
			if token ~= my then
				return
			end
			p[1]()
			local prize = p[2].kind == "paint" or p[2].kind == "item" or p[2].kind == "prizePaint" or p[2].kind == "prizeWing" or p[2].kind == "prizeBoost"
			or p[2].kind == "prizeTrail" -- (ADMIN RED 2026-11-28)
				or p[2].kind == "prizeRims" -- (RING RUN 2026-11-27)
			or p[2].kind == "prizeGlider" -- (V5 2026-11-28)
			sound(if prize then "confirm" elseif p[2].kind == "none" then "back" else "reward", 1 + 0.06 * (i - 1))
			task.wait(Results.Every)
		end
		if token ~= my then
			return
		end
		btn.Visible = true
		if btnLip then
			btnLip.Visible = true
		end
		if opts and opts.pad then
			-- V5 2026-11-28: A / Return / B close it (bound only while it shows: Results.hide unbinds)
			local pad = false
			pcall(function()
				local lt = UserInputService:GetLastInputType()
				pad = GuiService:IsTenFootInterface() or string.find(tostring(lt), "Gamepad") ~= nil
			end)
			if padGlyph then
				padGlyph.Visible = pad
				btn.TextXAlignment = Enum.TextXAlignment.Center
				if pad then
					btn.Text = "   OK" -- (room for the glyph at its left)
				end
			end
			pcall(function()
				ContextActionService:BindActionAtPriority(PAD_ACTION, function(_, state)
					if state == Enum.UserInputState.Begin and token == my then
						sound("click")
						Results.hide()
						return Enum.ContextActionResult.Sink
					end
					return Enum.ContextActionResult.Pass
				end, false, 3000, Enum.KeyCode.ButtonA, Enum.KeyCode.Return, Enum.KeyCode.ButtonB)
				padBound = true
			end)
		end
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

function Results.show(data: any)
	local done = data.why == "done"
	local s = math.max(0, math.floor(tonumber(data.seconds) or 0))
	return present(if done then "ESCAPED" else "RUN OVER", if done then GOLD else RED, string.format("%d:%02d", s // 60, s % 60), Results.itemsFor(data.paid or 0))
end

-- A reward code's popup (see the top): REDEEMED (gold, like ESCAPED) over the code, a card per thing it gave in the order given.
Results.ItemWide = 1.4 -- an item card this many cards wide (the trail's card art is 4 : 3)
function Results.showRewards(data: any): ScreenGui?
	local items = {}
	for _, it in (type(data) == "table" and type(data.items) == "table" and data.items) or {} do
		if type(it) ~= "table" then
			continue
		end
		if it.kind == "cash" and type(it.amount) == "number" and it.amount > 0 then
			table.insert(items, { kind = "cash", amount = it.amount })
		elseif it.kind == "crate" and type(it.tier) == "string" then
			table.insert(items, { kind = "crate", tier = it.tier, count = tonumber(it.count) or 1 })
		elseif it.kind == "boost" and type(it.mult) == "number" then
			table.insert(items, { kind = "boost", mult = it.mult, seconds = tonumber(it.seconds) or 0 })
		elseif it.kind == "item" and type(it.slot) == "string" and type(it.id) == "string" then
			table.insert(items, { kind = "item", slot = it.slot, id = it.id })
		end
	end
	if #items == 0 then
		return nil
	end
	return present(if type(data.title) == "string" then data.title else "REDEEMED", GOLD, if type(data.sub) == "string" then data.sub else "", items)
end

---------------------------------------------------------------------------------------------
-- THE MONEY RUN's results (2026-11-13; Shared/AdminAbuse/EventConfig): the same popup when the event ends, a card per thing the
-- whole event gave this player, on any server: the cash (one card: their bags' cash + the own and shared marks' cash), each kind of
-- crate (x how many), the exclusive paint, the exclusive wing, the exclusive boost. Over the cards: the bags they picked up and their
-- best time.
--   Results.showEvent({ bags, cash, own, shared, best })      own / shared = marks paid of EventConfig.Own / Shared
--   Results.itemsForEvent(data) -> the cards (checks)
--   Results.showEventMarks({ kind = "own" | "shared", from, to }): the marks from..to alone (shared marks the last pick-ups reached
--   after the event's end)
---------------------------------------------------------------------------------------------
local eventConfig: any = nil
local function EC(): any
	if eventConfig == nil then
		local ok, mod = pcall(function(): any
			return require(AA:WaitForChild("EventConfig", 5) :: ModuleScript)
		end)
		eventConfig = if ok and type(mod) == "table" then mod else false
	end
	return eventConfig or nil
end

-- The cards for these marks: { { marks, from, to } ... } + cash on top.
local function eventCards(E: any, ranges: { any }, cash: number): { any }
	local paint, wing, boost = false, false, false
	local trail = false -- ADMIN RED 2026-11-28: a mark's m.trail (the MONEY RUN's shared bar's last)
	local rims = false -- RING RUN 2026-11-27: a mark's m.rims (SkyConfig's last)
	local glider: string? = nil -- V5 2026-11-28: a mark's m.glider (SkyConfig's landing: the ADMIN GLIDER)
	local crates, crateOrder = {} :: { [string]: number }, {} :: { string }
	for _, r in ranges do
		for i = math.max(1, r.from), math.min(#r.marks, r.to) do
			local m = r.marks[i]
			cash += m.cash or 0
			if m.crate then
				if not crates[m.crate] then
					table.insert(crateOrder, m.crate)
				end
				crates[m.crate] = (crates[m.crate] or 0) + 1
			end
			paint = paint or m.paint == true
			wing = wing or m.wing == true
			boost = boost or m.boost == true
			trail = trail or m.trail == true
			rims = rims or m.rims == true
			if m.glider and not glider then
				glider = if type(m.glider) == "string" then m.glider else "Admin"
			end
		end
	end
	-- (2026-11-14: each card in the event's own warm colours, EventConfig.Theme.Cards)
	local TC: any = (type(E.Theme) == "table" and E.Theme.Cards) or {}
	local out = {}
	if cash > 0 then
		table.insert(out, { kind = "cash", amount = cash, style = TC.cash })
	end
	for _, c in crateOrder do
		table.insert(out, { kind = "crate", tier = c, count = crates[c], style = TC[c] })
	end
	if paint then
		table.insert(out, { kind = "prizePaint", config = E, style = TC.prize })
	end
	if wing then
		table.insert(out, { kind = "prizeWing", config = E, style = TC.prize })
	end
	if boost then
		table.insert(out, { kind = "prizeBoost", config = E, style = TC.prize })
	end
	if trail then
		table.insert(out, { kind = "prizeTrail", config = E, style = TC.prize }) -- ADMIN RED 2026-11-28
	end
	if glider then
		table.insert(out, { kind = "prizeGlider", id = glider, config = E, style = TC.prize }) -- V5 2026-11-28
	end
	if rims then
		table.insert(out, { kind = "prizeRims", config = E, style = TC.prize }) -- RING RUN 2026-11-27
	end
	if #out == 0 then
		table.insert(out, { kind = "none", style = TC.none })
	end
	return out
end

local function whole(v: any): number
	local n = tonumber(v)
	return if n and n == n then math.max(0, math.floor(n)) else 0
end

function Results.itemsForEvent(data: any): { any }
	local E = EC()
	if not E then
		return { { kind = "none" } }
	end
	return eventCards(E, {
		{ marks = E.Own.Marks, from = 1, to = whole(data.own) },
		{ marks = E.Shared.Marks, from = 1, to = whole(data.shared) },
	}, whole(data.cash))
end

function Results.showEvent(data: any): ScreenGui?
	local E = EC()
	if not E or type(data) ~= "table" then
		return nil
	end
	local line = UIKit.commas(whole(data.bags)) .. " BAGS   BEST " .. E.clock(whole(data.best))
	return present(E.Title, GOLD, line, Results.itemsForEvent(data), E.Theme)
end

function Results.showEventMarks(data: any): ScreenGui?
	local E = EC()
	if not E or type(data) ~= "table" then
		return nil
	end
	local marks = if data.kind == "own" then E.Own.Marks else E.Shared.Marks
	local items = eventCards(E, { { marks = marks, from = whole(data.from), to = whole(data.to) } }, 0)
	if #items == 1 and items[1].kind == "none" then
		return nil
	end
	return present(E.Title, GOLD, "", items, E.Theme)
end

---------------------------------------------------------------------------------------------
-- RING RUN 2026-11-27 (Shared/AdminAbuse/SkyConfig; contract A2b "C", design A2 1.5): the same popup when the event ends: RING
-- RUN in the event's sky theme, "58 RINGS   BEST 31" (its rings, the best dive's), a card per thing its marks gave (the cash,
-- each kind of crate x how many, the SKY RING rims as the real wheel in 3D and EXCLUSIVE); nothing earned: a dim 0 card.
--   Results.showSky({ id, why, rings, paid, best, dives, goal })      Results.itemsForSky(data) -> the cards (checks)
---------------------------------------------------------------------------------------------
local skyConfig: any = nil
local function SC(): any
	if skyConfig == nil then
		local ok, mod = pcall(function(): any
			return require(AA:WaitForChild("SkyConfig", 5) :: ModuleScript)
		end)
		skyConfig = if ok and type(mod) == "table" then mod else false
	end
	return skyConfig or nil
end
Results.skyConfig = SC -- (tools)

function Results.itemsForSky(data: any): { any }
	local K = SC()
	if not K or type(data) ~= "table" then
		return { { kind = "none" } }
	end
	return eventCards(K, { { marks = K.Marks, from = 1, to = whole(data.paid) } }, 0)
end

function Results.showSky(data: any): ScreenGui?
	local K = SC()
	if not K or type(data) ~= "table" then
		return nil
	end
	local line = UIKit.commas(whole(data.rings)) .. " RINGS   BEST " .. UIKit.commas(whole(data.best))
	-- (V5 2026-11-28: the OK's A glyph and A / Return / B, the card inside 90 % of the safe area: this popup only)
	return present(K.Title or "RING RUN", GOLD, line, Results.itemsForSky(data), K.Theme, { pad = true, safe = true })
end

return Results
