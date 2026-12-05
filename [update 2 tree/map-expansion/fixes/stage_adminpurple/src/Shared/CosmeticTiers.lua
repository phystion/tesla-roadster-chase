--!strict
-- CosmeticTiers: how loud each GLOW (Underglow), JETS (BoostColor) and TRAIL item looks, from its
-- rarity (2026-10-24, user: "making items like trails much cooler, jets too, and under glow";
-- looks sell because OTHER players see them, so every tier must read by day and from a chase).
--   level 1 Common     clean and simple
--   level 2 Rare       brighter, a little motion (breathing glow, shimmering ribbon, flickering jets)
--   level 3 Epic       animated + layered (a light chasing along the underglow's LED strips, ribbon
--                      pulses, jet halos + embers)
--   level 4 Legendary  all of it, plus sparkles and colour that flows (Pulse, Rainbow, Aurora)
-- Items with no cash price (crate-only / pass-only) get the trail / jet sparkle layer at any level,
-- so the crate and Robux items stay the best of their slot. Item ids / prices are never read or
-- changed: the look comes from `rarity`, `cost`, `anim`, `fire` and `pass` (Config.Cosmetics rows).
-- No Neon anywhere: SurfaceGuis (LightInfluence 0), Beams, Trails and ParticleEmitters only.
-- Drawn by CosmeticFxController (glow, trail), ExhaustFxController (jets) and UI/ItemVisual (shop).
-- Budget (per car, High; phones x0.5, Low graphics = no sparkles / embers):
--   glow     4 LED strips + the road glow (SurfaceGui frames), 3 lights
--   trail    2 ribbons x (glow + core), <= 2 x 14 sparkles/s (~20 alive), only while on the gas; the Admin Blue trail
--            (Sparkle.admin) <= 2 x (18 twinkles + 3 glints)/s (~36 alive) instead
--   jets     <= 22 embers/s per nozzle while burning (~40 alive for 4 nozzles), 10 sparkles/s
--   animation writes at 30 Hz within 140 studs, 12 Hz to 320, none beyond (static look)
local Config = require(script.Parent:WaitForChild("Config"))
local Geometry = require(script.Parent:WaitForChild("RoadsterGeometry"))
local BodyKits = require(script.Parent:WaitForChild("BodyKits"))

local CosmeticTiers = {}

-- Where the underglow kit and the trail sit on the Roadster, shared by the world / garage
-- (CosmeticFxController) and the shop's 3D preview (UI/ItemVisual) so they always match. All in the
-- car visual's root frame (the root at tyre-bottom height = the road, -Z = the nose), from its body
-- (RoadsterGeometry: the sill line ySill 0.42-0.68 up and xSill 2.95-3.42 out, axles ZF / ZR,
-- arches RA, nose ZNOSE, tail ZTAIL, rear wheel centre line WX).
--   strips   the LED strips (the light source: a thin bright line just under the body's edge) along
--            both sills between the wheel arches, under the nose and under the tail, in lap order
--            for the chase (left side nose to tail, the tail left to right, right side tail to
--            nose, the nose right to left); face = the lit face, from / len = where each starts
--            along the lap and its length (studs)
--   outline  the body's plan the road glow hugs (a rounded rectangle, studs)
--   glow     the road glow's profile past that outline: Peak opacity right under the edge, then a
--            bright core e^(-d / Fall) (Core of it) + a soft halo e^(-(d / Halo)^2), faded out by
--            Margin; Hot = how far toward white it is at the edge (the core's share of it)
--   trail    where the ribbons start: just behind where each rear tyre meets the road
-- (2026-11-06) A kit per body: the Roadster V2 sits on its own geometry (RoadsterGeometryV2). Kit = the Roadster's (as before),
-- CosmeticTiers.kitFor(body) = a car's own (its Body attribute). (2026-11-21) kitOf builds a kit from its numbers: a body's BodyKits row
-- `glow` (a template car's, measured from its outline: the fields numbersOf returns), else worked out from its row's `geometry` module.
local function numbersOf(G: any): any
	local GP = G.P
	return {
		-- the side strips run between the wheel arches, along the sill line
		sideZ0 = GP.ZF + GP.RA + 0.15, sideZ1 = GP.ZR - GP.RA - 0.15, sillX = 3.12, sillY = 0.37,
		-- the tail strip tucks under the diffuser's rear edge (Visuals: the black plate ramps up to the
		-- tail's bottom edge at y 0.6, z endZ(0, 0.6)), inside its 5-stud width (2026-10-27, user: "make
		-- back under light connected to car too its floating": at ZTAIL - 0.5 it hung 0.38 behind the edge)
		tailZ = G.endZ(0, 0.6, false) - 0.15, tailW = 4.8, noseW = 4.6,
		halfX = 3.42, front = GP.ZNOSE, back = GP.ZTAIL, corner = 1.6,
		trailX = GP.WX, trailZ = GP.ZR + 0.55,
	}
end
local function kitOf(n: any): any
	local SIDE_LEN = n.sideZ1 - n.sideZ0
	local SIDE_Z = (n.sideZ0 + n.sideZ1) / 2
	local END_Y = n.endY or 0.5 -- the nose and tail strips' height (a row's `glow.endY`: a body that rides high, the Orbit)
	return {
		strips = {
			{ pos = Vector3.new(-n.sillX, n.sillY, SIDE_Z), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Left, from = 0, len = SIDE_LEN },
			{ pos = Vector3.new(0, END_Y, n.tailZ), size = Vector3.new(n.tailW, 0.1, 0.1), face = Enum.NormalId.Back, from = SIDE_LEN, len = n.tailW },
			{ pos = Vector3.new(n.sillX, n.sillY, SIDE_Z), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Right, from = SIDE_LEN + n.tailW, len = SIDE_LEN },
			{ pos = Vector3.new(0, END_Y, n.front + 0.75), size = Vector3.new(n.noseW, 0.1, 0.1), face = Enum.NormalId.Front, from = 2 * SIDE_LEN + n.tailW, len = n.noseW },
		},
		lap = 2 * SIDE_LEN + n.tailW + n.noseW,
		outline = { halfX = n.halfX, front = n.front, back = n.back, corner = n.corner },
		glow = { Margin = 3.4, Fall = 0.45, Halo = 1.6, Core = 0.62, Peak = 0.85, Hot = 0.28 },
		trail = { X = n.trailX, Z = n.trailZ, CoreY = 0.13, GlowY = 0.08 },
	}
end
CosmeticTiers.Kit = kitOf(numbersOf(Geometry))
local kits: { [any]: any } = { [BodyKits.get(nil)] = CosmeticTiers.Kit } -- [its BodyKits row]
function CosmeticTiers.kitFor(body: string?): any
	local row = BodyKits.get(body)
	local k = kits[row]
	if k == nil then
		k = CosmeticTiers.Kit
		if row.glow then
			k = kitOf(row.glow)
		elseif row.geometry then
			-- loaded the first time a car of that body needs it (VisualsV2 builds the V2 on the same geometry)
			local ok, G = pcall(function(): any
				return require(script.Parent:WaitForChild(row.geometry, 10) :: ModuleScript)
			end)
			if ok and type(G) == "table" then
				k = kitOf(numbersOf(G))
			end
		end
		kits[row] = k
	end
	return k
end

-- The road glow's opacity d studs past the body's edge (Kit.glow), and how far toward white.
function CosmeticTiers.glowAt(d: number): (number, number)
	local G = CosmeticTiers.Kit.glow
	local core = math.exp(-d / G.Fall)
	return G.Peak * (G.Core * core + (1 - G.Core) * math.exp(-(d / G.Halo) ^ 2)), G.Hot * core
end

local LEVEL = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 4, Exclusive = 4, Event = 4 } -- Mythic = the rainbow glow / trail, Exclusive = the Aurora pass set, Event = a prize nobody can buy (the Admin Blue trail): the top look

CosmeticTiers.Anim = {
	Near = 1 / 30, -- s between animation writes for cars within NearDist
	Mid = 1 / 12, -- beyond it, up to Range
	NearDist = 140,
	Range = 320,
	ParticleDist = 160, -- no sparkles / embers beyond this from the camera
}

-- Underglow (2026-10-26 rework, user with a GTA garage photo: "Underglow make it more realistic
-- like in referenced image": a bright neon line under the body's edge and a tight glow on the
-- ground hugging the car; the road outline, ripples and rising sparkles of 10-24 are gone).
-- gain: x the road glow's opacity; bright: its SurfaceGui Brightness (under the bloom threshold
-- 2); strip: the LED strips' Brightness (over it, so the line itself blooms a little, like a real
-- neon tube); light: x the lights under the car; breathe: +- share of all of it (0.5 Hz, a
-- heartbeat for Pulse); chase: laps / s of a bright pulse running along every strip (an LED kit's
-- chase mode).
CosmeticTiers.Underglow = {
	[1] = { gain = 1, bright = 1.75, strip = 2.1, light = 1 },
	[2] = { gain = 1.06, bright = 1.85, strip = 2.25, light = 1.1, breathe = 0.08 },
	[3] = { gain = 1.12, bright = 1.9, strip = 2.4, light = 1.2, breathe = 0.06, chase = 0.55 },
	[4] = { gain = 1.16, bright = 1.95, strip = 2.5, light = 1.3, breathe = 0.1, chase = 0.8 },
}

-- Trail (2026-10-26 rework, user: "The car trail needs to appear close to the wheels. It also
-- shouldnt cover the camera when driving ... the middle part of trail isnt too good. make it more
-- connected to wheels and make it appear only on acceleration and on ground like rocket league"):
-- two ribbons lying flat on the road from just behind each rear tyre (never up in front of the
-- chase camera; the streak between the wheels is gone), on only while that car is on the ground
-- with the gas down. life: s; glow / core: widths (studs; the glow a soft additive halo, the core a
-- solid bright line that reads by day); glowT: the glow's transparency at the tyre; shimmer: +- the
-- core's brightness; band: bright pulses per s running back along the core; sparkle: per ribbon
-- per s while it is on.
CosmeticTiers.Trail = {
	[1] = { life = 0.45, glow = 1.6, core = 0.5, glowT = 0.5 },
	[2] = { life = 0.55, glow = 1.8, core = 0.56, glowT = 0.42, shimmer = 0.2 },
	[3] = { life = 0.65, glow = 2.0, core = 0.62, glowT = 0.36, shimmer = 0.15, band = 1.6 },
	[4] = { life = 0.75, glow = 2.2, core = 0.7, glowT = 0.3, shimmer = 0.15, band = 2.0, sparkle = 14 },
	exclusiveSparkle = 8,
	MinSpeed = 12, -- studs/s: no trail slower than this
	OffDelay = 0.12, -- s the ground / gas must be gone before it stops (a bump doesn't flicker it)
}

-- Jets (BoostColor). width: x the flame / beam widths; light: x the jet lights; halo: an outer
-- glow beam round each flame (its transparency at the nozzle; nil = none); flicker: x the flame
-- flicker; embers: sparks per nozzle per s while burning; sparkle: twinkles round each boost plume.
CosmeticTiers.Jets = {
	[1] = { width = 1, light = 1, flicker = 1 },
	[2] = { width = 1.15, light = 1.25, halo = 0.72, flicker = 1.5 },
	[3] = { width = 1.25, light = 1.4, halo = 0.58, flicker = 1.5, embers = 16 },
	[4] = { width = 1.35, light = 1.5, halo = 0.48, flicker = 1.6, embers = 22, sparkle = 10 },
	exclusiveEmbers = 10,
	FlowRate = 1 / 20, -- s between colour writes for flowing (Aurora) jets
}

-- How far along a ribbon / beam a flowing palette is spread (s of the colour clock).
CosmeticTiers.Span = { cycle = 2.5, rainbow = 3.2, aurora = 6, adminblue = 2.4, adminred = 2.4 } -- (adminred: ADMIN RED 2026-11-28, as adminblue)

-- Textures (built-in; no upload needed)
CosmeticTiers.SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- A trail row's own sparkle (its `sparkle` field), in place of the plain sparkle layer. "admin" = the Admin Blue trail (2026-11-07,
-- user: "Make it have cool sparkle vfx"): TWINKLES, small stars shed on the road along and behind the ribbons (left where they are
-- born while the car drives on), each blinking a few times as it fades and rising a little, never a puff; GLINTS, a few brighter
-- stars that flash and are gone. Per ribbon per second at full graphics, x the particle share (phones x0.5, none on Low graphics
-- or beyond Anim.ParticleDist); the twinkles follow the car's speed (one about every perStud studs of road, held to min .. max), so
-- a fast car doesn't thin them out and a slow one doesn't pile them up; `display` for a car standing in the garage or the lobby.
-- colors: birth (white), the middle (ice cyan), death (blue).
CosmeticTiers.Sparkle = {
	admin = {
		twinkle = { perStud = 4, min = 6, max = 18, display = 5, life = { 0.7, 1.2 }, size = 0.42, spread = 0.14, brightness = 2.6 },
		glint = { rate = 3, life = { 0.18, 0.3 }, size = 1.15, brightness = 4 },
		colors = { { 255, 255, 255 }, { 150, 238, 255 }, { 70, 150, 255 } },
	},
}
-- ADMIN RED 2026-11-28 (the Admin Red trail, the MONEY RUN's group reward): the SAME twinkles and glints as "admin" (the very tables: every
-- number shared), in red / white: birth white, the middle a pale red, death a hot red. cardGlint = the shop card's every other glint
-- (UI/CardArt; a row's sparkle without it keeps Admin Blue's ice cyan 170, 240, 255).
CosmeticTiers.Sparkle.adminred = {
	twinkle = CosmeticTiers.Sparkle.admin.twinkle,
	glint = CosmeticTiers.Sparkle.admin.glint,
	colors = { { 255, 255, 255 }, { 255, 170, 150 }, { 255, 60, 40 } },
	cardGlint = { 255, 190, 175 },
}

-- The sparkle table of an item (nil = none of its own).
function CosmeticTiers.sparkleOf(item: any): any
	return if type(item) == "table" and type(item.sparkle) == "string" then CosmeticTiers.Sparkle[item.sparkle] else nil
end

-- Twinkles per ribbon per second: at `speed` (studs/s; nil = a car standing in the garage / lobby: `display`), x k (the particle
-- share), in half steps (an emitter's Rate is rewritten only when it moves).
function CosmeticTiers.twinkleRate(f: any, speed: number?, k: number): number
	local T = f.twinkle
	local per = if speed then math.clamp(speed / T.perStud, T.min, T.max) else T.display
	return math.floor(per * k * 2 + 0.5) / 2
end

export type Style = { level: number, exclusive: boolean, flow: string?, fire: boolean, sparkle: boolean }

-- The look of an item (nil item = level 0). flow: "cycle" / "rainbow" / a Config.AnimPalettes key,
-- also for pass items named after a palette (the Aurora jets have no `anim` row field).
function CosmeticTiers.style(item: any): Style
	if type(item) ~= "table" then
		return { level = 0, exclusive = false, flow = nil, fire = false, sparkle = false }
	end
	local level = LEVEL[item.rarity] or 1
	local exclusive = item.cost == nil and not item.default
	local flow = item.anim
	if flow == nil and item.pass and type(item.id) == "string" and Config.AnimPalettes[string.lower(item.id)] then
		flow = string.lower(item.id)
	end
	return { level = level, exclusive = exclusive, flow = flow, fire = item.fire == true, sparkle = level >= 4 or exclusive }
end

function CosmeticTiers.rgb(c: any): Color3
	if typeof(c) == "Color3" then
		return c
	end
	return if type(c) == "table" then Color3.fromRGB(c[1], c[2], c[3]) else Color3.new(1, 1, 1)
end

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

-- The item's colour at time t (flowing items change; the rest are their own colour).
function CosmeticTiers.colorAt(flow: string?, base: Color3, t: number): Color3
	if flow == "cycle" then
		return Color3.fromHSV((t * 0.25) % 1, 0.78, 1)
	elseif flow == "rainbow" then
		return Color3.fromHSV((t * 0.3) % 1, 0.72, 1)
	elseif flow then
		return Config.animColor(flow, t) or base
	end
	return base
end

-- A ribbon / beam's colours: `span` s of the colour clock laid along it (index 0 = the newest end),
-- so the colours flow back along it as t runs. hot: the first key this far toward white.
function CosmeticTiers.flowSequence(flow: string?, base: Color3, t: number, hot: number?, n: number?): ColorSequence
	local count = n or 6
	local span = CosmeticTiers.Span[flow or ""] or 3
	local keys = table.create(count)
	for i = 0, count - 1 do
		local x = i / (count - 1)
		local c = CosmeticTiers.colorAt(flow, base, t - x * span)
		if i == 0 and hot then
			c = c:Lerp(WHITE, hot)
		end
		keys[i + 1] = ColorSequenceKeypoint.new(x, c)
	end
	return ColorSequence.new(keys)
end

-- A static ribbon: white-hot at the source, the item colour, a little deeper at the tail.
function CosmeticTiers.hotSequence(base: Color3, hot: number): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, base:Lerp(WHITE, hot)),
		ColorSequenceKeypoint.new(0.3, base),
		ColorSequenceKeypoint.new(1, base:Lerp(BLACK, 0.2)),
	})
end

-- A core ribbon's transparency with a bright pulse at p (0..1 along it): base rises toward the tail.
function CosmeticTiers.bandSequence(p: number, start: number?): NumberSequence
	local s = start or 0.05
	local function base(x: number): number
		return math.clamp(s + (1 - s) * x ^ 1.6, 0, 1)
	end
	local keys = { NumberSequenceKeypoint.new(0, base(0)) }
	local a, b = p - 0.09, p + 0.09
	if a > 0.02 then
		table.insert(keys, NumberSequenceKeypoint.new(a, base(a)))
	end
	if p > 0.02 and p < 0.97 then
		table.insert(keys, NumberSequenceKeypoint.new(p, math.max(0, base(p) - 0.55)))
	end
	if b > 0.02 and b < 0.97 then
		table.insert(keys, NumberSequenceKeypoint.new(b, base(b)))
	end
	table.insert(keys, NumberSequenceKeypoint.new(1, 1))
	return NumberSequence.new(keys)
end

-- The particle multiplier for this client: phones x0.5, x the graphics setting (Low 0.35).
function CosmeticTiers.particleK(phone: boolean, setting: any): number
	return (if phone then 0.5 else 1) * (tonumber(setting) or 1)
end

-- Low graphics (or Medium on a phone): drop the extra layers (ripples, sparkles, embers, streak).
function CosmeticTiers.lite(k: number): boolean
	return k < 0.45
end

return CosmeticTiers
