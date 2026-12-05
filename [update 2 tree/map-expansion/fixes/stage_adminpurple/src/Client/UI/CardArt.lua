--!strict
-- CardArt (ART agent, 2026-10-21): the item-card art for the kinds a colour square could not
-- explain (user: "glow assets look really poor ... how do you know thats a under glow", then "not a
-- big problem in garage more so in crates is why we need this"). Used by the garage cards, the crate
-- roll / reveal and anywhere a card is drawn flat; the menu agent wires it in Garage.drawCard and
-- ShopCrates, this module only holds the art and how to draw it.
--
--   * Underglow (GLOW), BoostColor (JETS), Trail, Interior (CABIN), Tint: layers on one canvas, like
--     the paint bucket (MenuKit.bucket): a neutral base (our real Roadster rendered in game; the
--     seat for CABIN), a WHITE effect layer tinted per item with ImageColor3 (one upload set covers
--     every colour) and an optional untinted white top (hot jet cores, ribbon cores, glass glints,
--     the leather's sheen). Sources: assets/icons/cardart/planb/<kind>_base / _fx / _top.png
--     (build/tools/art_render_client.lua + matte_capture.py + planb_layers.py; cabin_seat.py).
--   * Animated items tint per frame from ONE RenderStepped loop for every live card (smooth, gentle):
--     anim "cycle" (GLOW Pulse) turns its hue like the car's own Pulse light, anim "rainbow" (TRAIL
--     Rainbow) is a rainbow that flows slowly along the ribbons. A palette anim (Config.AnimPalettes,
--     e.g. "aurora": the ROADSTER AURORA glow, 2026-10-23) sweeps its colours like the car does
--     (Config.animColor); on a trail the palette lies along the ribbons (Config.animSequence).
--   * Doors: one untinted image per door style (the car with those doors open), for FLAT cards only
--     (crates); the garage keeps its 3D ItemPreview doors.
--   * Engine: the engine icon with its accent lights tinted by the tier's colour.
-- An id of "" makes has() false and draw() return nil, so the caller keeps its old look.
--
-- API
--   CardArt.has(cat, item) -> boolean
--   CardArt.draw(parent, cat, item, ch, opts?) -> Frame?
--       ch = the card's side in px; the art sizes and places itself inside the card (clear of the
--       rarity bar and the price tag). opts.at = Vector2 centre (card scale), opts.scale = size
--       multiplier, opts.still = true (no animation), opts.zIndex. Crate tiles (no price tag):
--       pass opts.at = CardArt.CRATE_AT.
--   CardArt.tint(cat, item) -> Color3      the colour the effect layer is drawn in
-- V5 2026-11-28 (the shop's GLIDER tab, reports/V5_design.md G3):
--   * "Glider": a row's own `card` (an asset id: a non-zero number or a non-empty "rbxassetid://" string) is drawn as the Body
--     cards are (one untinted square image); `card = 0` / "" = no art: has() false, the caller draws THE SWATCH.
--   CardArt.gliderSwatch(id | row) -> { main, accent, kind = "band" | "checker" | "gradient", seq? }   Shared/Gliders.swatch
--       when that module is there, else the Config.Cosmetics.Glider row's own colours (CLASSIC: red / white)
--   CardArt.gliderBand(card, id | row)          the swatch on a square card: the main colour (under the caller's white-to-grey
--       UIGradient), a band of the accent across its lower third (CHECKER: 8 accent squares; NEON PULSE: the palette)
--   CardArt.gliderDisc(parent, id | row, d) -> Frame   a round swatch d px across (the RING RUN bar's prize, the pop)
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CardArt = {}

-- Config (for the palette anims), looked up once; nil if it can't load (cards then tint flat)
local ConfigMod: any = nil
local function config(): any
	if ConfigMod == nil then
		local ok, m = pcall(function()
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config") :: ModuleScript) :: any
		end)
		ConfigMod = if ok and type(m) == "table" then m else false
	end
	return ConfigMod or nil
end
local function hasPalette(anim: any): boolean
	local C = config()
	return type(anim) == "string" and C ~= nil and type(C.AnimPalettes) == "table" and C.AnimPalettes[anim] ~= nil
end

-- Uploaded images (North & Co. Games, 427251353, "NC_TRC_Card_<Kind>_<Layer>"; uploaded and
-- pixel-verified 2026-10-21, the user checked the first on roblox.com); "" = not uploaded.
CardArt.Ids = {
	glow_base = "rbxassetid://124429206046138", glow_fx = "rbxassetid://132411776695265",
	jets_base = "rbxassetid://125970941231865", jets_fx = "rbxassetid://121302139191507", jets_top = "rbxassetid://74832309971076",
	trail_base = "rbxassetid://72775359745098", trail_fx = "rbxassetid://90096093698152", trail_top = "rbxassetid://88088256506914",
	cabin_base = "rbxassetid://81178890122066", cabin_fx = "rbxassetid://78337940838260", cabin_top = "rbxassetid://93346065187846",
	tint_base = "rbxassetid://100157422227907", tint_fx = "rbxassetid://77492500765073", tint_top = "rbxassetid://86685465454829",
	doors_gullwing = "rbxassetid://85737795329651", doors_butterfly = "rbxassetid://105062440884588",
	engine_base = "rbxassetid://81613256328382", engine_fx = "rbxassetid://73983358429094",
	-- the cars (2026-11-06, Astra, user: "for the car image use astra"; UPGRADES' car cards, the crate roll / reveal / odds): the Roadster, the
	-- Roadster V2 ("" = not uploaded: the card draws the car itself). NC_TRC_Card_Car_Roadster / _V2 (North & Co., read back pixel-exact)
	body_roadster = "rbxassetid://138251805099212", body_v2 = "rbxassetid://140418666909755",
	-- the Admin Blue trail's glint (2026-11-07, Astra: assets/icons/cardart/trail_glint.png, NC_TRC_Card_Glint, North & Co.): twinkles
	-- over its card's ribbons (TRAIL_GLINTS); "" = the ribbons only
	trail_glint = "rbxassetid://122338004017027", -- (uploaded 11-07 on the user's "Yes, upload it"; read back pixel-exact, 256 x 256)
}
local ID = CardArt.Ids

-- Per kind: the layers (base, the tinted fx and an optional untinted white top: hot jet cores,
-- ribbon cores, glass glints, the leather's sheen), the canvas aspect (width / height), the art's
-- width as a share of the card side and its centre in card scale. minValue lifts very dark tints so
-- they still read on the dark card (Carbon Black seats); gain brightens the (near-black) glass tints
-- so their hue shows.
type Kind = { base: string, fx: string?, top: string?, aspect: number, width: number, at: Vector2, minValue: number?, gain: number? }
local KINDS: { [string]: Kind } = {
	Underglow = { base = "glow_base", fx = "glow_fx", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) },
	BoostColor = { base = "jets_base", fx = "jets_fx", top = "jets_top", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) },
	Trail = { base = "trail_base", fx = "trail_fx", top = "trail_top", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) },
	Tint = { base = "tint_base", fx = "tint_fx", top = "tint_top", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42), gain = 2.4 },
	Interior = { base = "cabin_base", fx = "cabin_fx", top = "cabin_top", aspect = 1, width = 0.66, at = Vector2.new(0.5, 0.43), minValue = 0.34 },
	Engine = { base = "engine_base", fx = "engine_fx", aspect = 1, width = 0.6, at = Vector2.new(0.5, 0.42) },
}
local DOORS = { GullWing = "doors_gullwing", Butterfly = "doors_butterfly" }
local DOORS_KIND: Kind = { base = "", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) }
-- the cars (Body): one untinted square image per body (the car across its middle), drawn like the doors' images
local BODIES = { Roadster = "body_roadster", V2 = "body_v2" }
local BODY_KIND: Kind = { base = "", aspect = 1, width = 0.94, at = Vector2.new(0.5, 0.44) }
CardArt.CRATE_AT = Vector2.new(0.5, 0.5) -- crate tiles have no price tag: the art sits a little lower

-- V5 2026-11-28: a glider's own card art (its Config.Cosmetics.Glider row's `card`); drawn as the cars' images
local GLIDER_KIND: Kind = BODY_KIND

-- Motion (per frame, gentle)
local CYCLE_RATE = 0.15 -- hue turns per second for "cycle" (the car's own Pulse light runs 0.25)
local RAINBOW_RATE = 0.08 -- how fast the rainbow flows along the ribbons
local RAINBOW_ROT = 32 -- the rainbow gradient runs along the trail ribbons

local function idOf(key: string): string?
	local v = ID[key]
	return if type(v) == "string" and v ~= "" then v else nil
end

-- a car's image: its Config.Cosmetics.Body row's own `card` ("rbxassetid://..."; 2026-11-21, a new car brings its art in its row), else BODIES'
local function bodyArt(item: any): string?
	if type(item.card) == "string" and item.card ~= "" then
		return item.card
	end
	local key = BODIES[item.id]
	return if key then idOf(key) else nil
end

-- V5 2026-11-28: a glider row's card image: `card` a non-zero asset number, or a non-empty string ("rbxassetid://<id>" or the bare id)
local function gliderArt(item: any): string?
	local c = item and item.card
	if type(c) == "number" and c > 0 and c == c then
		return "rbxassetid://" .. string.format("%d", c)
	elseif type(c) == "string" and c ~= "" and c ~= "0" then
		return if string.find(c, "^rbxasset") then c else "rbxassetid://" .. c
	end
	return nil
end

local function colorOf(c: any): Color3
	if typeof(c) == "Color3" then
		return c
	end
	if type(c) == "table" then
		return Color3.fromRGB(c[1] or 180, c[2] or 180, c[3] or 180)
	end
	return Color3.fromRGB(230, 233, 237)
end

-- Animation: one loop for every live animated layer ---------------------------------------------
type Live = { kind: string, phase: number, gradient: UIGradient?, lost: number?, anim: string?, rate: number?, size: number? }

-- A trail row's own sparkle (item.sparkle: the Admin Blue trail) on its card: the glint (Ids.trail_glint) twinkling at these spots
-- along and just behind the ribbons. { x, y } in the art's scale (measured on planb/trail_fx.png: the near ribbon x 250-395, the far
-- one x 348-490), size = a share of the art's width, then its flash's phase and rate (flashes a second); every other one icy cyan.
local TRAIL_GLINTS = {
	{ 0.53, 0.645, 0.12, 0.0, 0.55 }, { 0.62, 0.665, 0.09, 0.45, 0.7 }, { 0.71, 0.715, 0.13, 0.2, 0.5 }, { 0.785, 0.76, 0.08, 0.7, 0.8 },
	{ 0.72, 0.49, 0.1, 0.85, 0.6 }, { 0.81, 0.525, 0.13, 0.3, 0.5 }, { 0.895, 0.565, 0.09, 0.6, 0.75 }, { 0.96, 0.6, 0.11, 0.1, 0.65 },
}
local live: { [ImageLabel]: Live } = {}
local conn: RBXScriptConnection? = nil

-- 1.6 hue turns across the image, so the ribbons (about half the canvas) always show the whole
-- spectrum; 13 keys keep each step under 45 degrees of hue (ColorSequence blends in RGB)
local RAINBOW_SPAN = 1.6
local function rainbowAt(shift: number): ColorSequence
	local keys = {}
	for i = 0, 12 do
		local u = i / 12
		keys[i + 1] = ColorSequenceKeypoint.new(u, Color3.fromHSV((u * RAINBOW_SPAN + shift) % 1, 0.72, 1))
	end
	return ColorSequence.new(keys)
end

local function step()
	local t = os.clock()
	for o, a in live do
		if not o:IsDescendantOf(game) then
			-- dropped without Destroy: forget it after a while (a parked card may come back)
			a.lost = a.lost or t
			if t - (a.lost :: number) > 5 then
				live[o] = nil
			end
			continue
		end
		a.lost = nil
		if a.kind == "cycle" then
			o.ImageColor3 = Color3.fromHSV((t * CYCLE_RATE + a.phase) % 1, 0.75, 1)
		elseif a.kind == "rainbow" and a.gradient then
			a.gradient.Color = rainbowAt((t * RAINBOW_RATE + a.phase) % 1)
		elseif a.kind == "twinkle" then
			-- a glint flashing now and then (a third of the time), growing as it flashes
			local s = math.sin((t * (a.rate or 1) + a.phase) * math.pi * 2)
			local show = if s > 0 then s * s * s else 0
			o.ImageTransparency = 1 - show * 0.95
			local px = math.max(1, math.floor((a.size or 10) * (0.55 + 0.45 * show) + 0.5))
			if o.Size.X.Offset ~= px then
				o.Size = UDim2.fromOffset(px, px)
			end
		elseif a.kind == "palette" then
			local C = config()
			local c = C and C.animColor(a.anim, t + a.phase)
			if c then
				o.ImageColor3 = c
			end
		end
	end
	if next(live) == nil and conn then
		conn:Disconnect()
		conn = nil
	end
end

local function track(o: ImageLabel, a: Live)
	live[o] = a
	o.Destroying:Connect(function()
		live[o] = nil
	end)
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

-- Drawing ---------------------------------------------------------------------------------------
local function image(parent: Instance, name: string, id: string, z: number): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ScaleType = Enum.ScaleType.Fit
	img.Image = id
	img.ZIndex = z
	img:SetAttribute("Fixed", true) -- UIKit.style never recolours it
	img.Parent = parent
	return img
end

-- The colour an item's effect layer is drawn in (dark tints lifted / brightened per kind).
function CardArt.tint(cat: string, item: any): Color3
	local c = colorOf(item and item.color)
	local k = KINDS[cat]
	if k and k.gain then
		c = Color3.new(math.min(1, c.R * k.gain), math.min(1, c.G * k.gain), math.min(1, c.B * k.gain))
	end
	if k and k.minValue then
		local h, s, v = c:ToHSV()
		if v < k.minValue then
			c = Color3.fromHSV(h, s, k.minValue)
		end
	end
	return c
end

function CardArt.has(cat: string, item: any): boolean
	if not item or item.id == "None" then
		return false -- None keeps its X
	end
	if cat == "Doors" then
		local key = DOORS[item.id]
		return key ~= nil and idOf(key) ~= nil
	end
	if cat == "Body" then
		return bodyArt(item) ~= nil
	end
	if cat == "Glider" then
		return gliderArt(item) ~= nil -- V5 2026-11-28
	end
	local k = KINDS[cat]
	return k ~= nil and idOf(k.base) ~= nil and (k.fx == nil or idOf(k.fx :: string) ~= nil)
end

function CardArt.draw(parent: Instance, cat: string, item: any, ch: number, opts: any?): Frame?
	if not CardArt.has(cat, item) then
		return nil
	end
	local o = opts or {}
	local k: Kind = if cat == "Doors" then DOORS_KIND elseif cat == "Body" then BODY_KIND elseif cat == "Glider" then GLIDER_KIND else KINDS[cat] :: Kind
	local w = ch * k.width * (o.scale or 1)
	local at: Vector2 = o.at or k.at
	local f = Instance.new("Frame")
	f.Name = "CardArt"
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(at.X, at.Y)
	f.Size = UDim2.fromOffset(math.floor(w + 0.5), math.floor(w / k.aspect + 0.5))
	f:SetAttribute("Fixed", true)
	local z = o.zIndex or 1
	f.ZIndex = z
	f.Parent = parent
	if cat == "Doors" then
		image(f, "Art", idOf(DOORS[item.id]) :: string, z)
		return f
	end
	if cat == "Body" then
		image(f, "Art", bodyArt(item) :: string, z)
		return f
	end
	if cat == "Glider" then
		image(f, "Art", gliderArt(item) :: string, z) -- V5 2026-11-28
		return f
	end
	image(f, "Base", idOf(k.base) :: string, z)
	local fx = image(f, "Effect", idOf(k.fx :: string) :: string, z + 1)
	if item.anim == "cycle" then
		fx.ImageColor3 = Color3.fromHSV(0.9, 0.75, 1)
		if not o.still then
			track(fx, { kind = "cycle", phase = math.random() })
		end
	elseif item.anim == "rainbow" then
		fx.ImageColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Rotation = RAINBOW_ROT
		g.Color = rainbowAt(0)
		g.Parent = fx
		if not o.still then
			track(fx, { kind = "rainbow", phase = math.random(), gradient = g })
		end
	elseif hasPalette(item.anim) then
		local C = config()
		if cat == "Trail" then
			-- the palette along the ribbons, like the car's trail
			fx.ImageColor3 = Color3.new(1, 1, 1)
			local g = Instance.new("UIGradient")
			g.Rotation = RAINBOW_ROT
			g.Color = C.animSequence(item.anim)
			g.Parent = fx
		else
			-- the colour sweeps like the car's (glow, rims ...)
			fx.ImageColor3 = C.animColor(item.anim, 0) or CardArt.tint(cat, item)
			if not o.still then
				track(fx, { kind = "palette", anim = item.anim, phase = math.random() * 8 })
			end
		end
	else
		fx.ImageColor3 = CardArt.tint(cat, item)
	end
	local topId = k.top and idOf(k.top)
	if topId then
		image(f, "Top", topId, z + 2) -- untinted white: hot cores / glints / sheen
	end
	local glintId = if cat == "Trail" and type(item.sparkle) == "string" then idOf("trail_glint") else nil
	if glintId then
		-- the row's own sparkle (the Admin Blue trail): glints twinkling along and behind the ribbons (TRAIL_GLINTS)
		-- ADMIN RED 2026-11-28: every other glint in the row's sparkle's cardGlint (Shared/CosmeticTiers.Sparkle), else Admin Blue's ice cyan
		local tint2 = Color3.fromRGB(170, 240, 255)
		pcall(function()
			local CT = (require :: any)(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CosmeticTiers"))
			local sp = CT.sparkleOf(item)
			local c = sp and sp.cardGlint
			if type(c) == "table" then
				tint2 = Color3.fromRGB(c[1], c[2], c[3])
			end
		end)
		for i, g in TRAIL_GLINTS do
			local px = math.max(4, math.floor(w * g[3] + 0.5))
			local img = image(f, "Glint" .. i, glintId :: string, z + 3)
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(g[1], g[2])
			img.Size = UDim2.fromOffset(px, px)
			img.ImageColor3 = if i % 2 == 0 then tint2 else Color3.new(1, 1, 1)
			img.ImageTransparency = if o.still then 0.25 else 1
			if not o.still then
				track(img, { kind = "twinkle", phase = g[4], rate = g[5], size = px })
			end
		end
	end
	return f
end

---------------------------------------------------------------------------------------------------
-- V5 2026-11-28: THE GLIDER SWATCH (a glider row with no card art yet; reports/V5_design.md G3)
---------------------------------------------------------------------------------------------------
local RED, WHITE = Color3.fromRGB(214, 52, 48), Color3.fromRGB(240, 240, 236)
local GlidersMod: any = nil
local glidersWarned = false
local function gliders(): any
	if GlidersMod == nil then
		local ok, m = pcall(function(): any
			local mod = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("Gliders")
			return if mod then (require :: any)(mod) else nil
		end)
		GlidersMod = if ok and type(m) == "table" then m else false
		if not ok and not glidersWarned then
			glidersWarned = true
			warn("[CardArt] Shared/Gliders:", m)
		end
	end
	return GlidersMod or nil
end

local function gliderRow(x: any): any
	if type(x) == "table" then
		return x
	end
	local C = config()
	return if C and type(C.findCosmetic) == "function" then C.findCosmetic("Glider", x) else nil
end

function CardArt.gliderSwatch(x: any): any
	local row = gliderRow(x)
	local id = if type(x) == "string" then x elseif row then row.id else nil
	local G = gliders()
	if G and type(G.swatch) == "function" and type(id) == "string" then
		local ok, sw = pcall(G.swatch, id)
		if ok and type(sw) == "table" and typeof(sw.main) == "Color3" and typeof(sw.accent) == "Color3" then
			return sw
		end
	end
	-- the row's own colours (Shared/Gliders not there yet, or it knows no such id)
	local main = if row and row.color then colorOf(row.color) else RED
	local accent = if row and row.accent then colorOf(row.accent) else WHITE
	if id == "Classic" then
		main, accent = RED, WHITE -- (its look with no paint known)
	end
	local kind = "band"
	local seq: ColorSequence? = nil
	if row and row.style == "checker" then
		kind = "checker"
	elseif row and hasPalette(row.anim) then
		local C = config()
		seq = C.animSequence(row.anim)
		kind = if seq then "gradient" else "band"
		local c0 = C.animColor(row.anim, 0)
		if c0 then
			main = c0
		end
	end
	return { main = main, accent = accent, kind = kind, seq = seq }
end

local function fixedFrame(parent: Instance, name: string, color: Color3, size: UDim2, pos: UDim2, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	f.Size = size
	f.Position = pos
	f.ZIndex = z or 1
	f:SetAttribute("Fixed", true) -- UIKit.style never recolours it
	f.Parent = parent
	return f
end

-- On a square card: the card's own fill = the main colour (the caller sets it and its white-to-grey gradient, as PAINT / TINT),
-- a band of the accent across its lower third, clear of the price tag under it.
function CardArt.gliderBand(card: Instance, x: any): Frame
	local sw = CardArt.gliderSwatch(x)
	local band = fixedFrame(card, "GliderBand", sw.accent, UDim2.new(1, 0, 0.2, 0), UDim2.fromScale(0, 0.54))
	if sw.kind == "checker" then
		-- 8 accent squares in two rows (the band itself the main colour)
		band.BackgroundColor3 = sw.main
		for r = 0, 1 do
			for c = 0, 7 do
				if (r + c) % 2 == 0 then
					fixedFrame(band, "Sq" .. (r * 8 + c), sw.accent, UDim2.fromScale(1 / 8, 0.5), UDim2.fromScale(c / 8, r * 0.5))
				end
			end
		end
	elseif sw.kind == "gradient" and sw.seq then
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Color = sw.seq
		g.Parent = band
	end
	return band
end

-- A round swatch d px across: the main colour, the accent as a smaller disc in it (NEON PULSE: the palette across it).
function CardArt.gliderDisc(parent: Instance, x: any, d: number): Frame
	local sw = CardArt.gliderSwatch(x)
	local disc = fixedFrame(parent, "GliderSwatch", sw.main, UDim2.fromOffset(d, d), UDim2.fromScale(0.5, 0.5))
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.5, 0)
	cr.Parent = disc
	if sw.kind == "gradient" and sw.seq then
		disc.BackgroundColor3 = Color3.new(1, 1, 1)
		local g = Instance.new("UIGradient")
		g.Color = sw.seq
		g.Parent = disc
	else
		local inner = fixedFrame(disc, "Accent", sw.accent, UDim2.fromScale(0.46, 0.46), UDim2.fromScale(0.5, 0.5))
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		local ci = Instance.new("UICorner")
		ci.CornerRadius = UDim.new(0.5, 0)
		ci.Parent = inner
	end
	-- its edge a darker shade of the main colour, on its edge
	local st = Instance.new("UIStroke")
	st.Color = sw.main:Lerp(Color3.new(0, 0, 0), 0.45)
	st.Thickness = math.max(1, math.floor(d * 0.06))
	pcall(function()
		(st :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Center
	end)
	st.Parent = disc
	return disc
end

return CardArt
