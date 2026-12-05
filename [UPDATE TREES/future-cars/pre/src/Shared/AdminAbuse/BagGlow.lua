--!strict
-- AdminAbuse/BagGlow: the money bags' effects, a golden version of the LEVEL-UP burst in the user's game Dive For Eggs
-- (2026-11-14, user: "make it the vfx a golden version of what it looks like when someone levels up in dive for eggs"; before
-- that, the same day, the bags wore that game's rare-egg glow: "the shine for the money bags is way too bright and large").
-- That burst is a shine aura (a soft glow and two sets of rays growing out of the centre) and a confetti burst (ribbons, stars,
-- specks, a pulse, two impact rings, a flash): every emitter and number is that game's (AdminAbuse/LevelUpFx, generated from its
-- place file), recoloured to gold here.
--   * On a bag (always on): the shine aura, sized to the bag and toned down (DropConfig.Glow: Scale / Bright / Alpha / Rate).
--   * When a bag is picked up: the whole burst, once, where it was (BagGlow.burst).
-- All ParticleEmitters, built once (per pooled bag part; one burst point) and left there; nothing runs per frame.
--   local glow = BagGlow.add(part, r, lite)   -- once per part; r = the bag's height in studs
--   BagGlow.resize(glow, r)                   -- the part became another kind of bag (change-only)
--   BagGlow.fill(glow)                        -- the part has just come back into the world: its aura at once
--   local b = BagGlow.burstPoint(parent, lite) -- once: a hidden part holding the burst's emitters
--   BagGlow.burst(b, position, r)             -- a bag of height r was picked up there
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AA = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AdminAbuse")
local C = require(AA:WaitForChild("DropConfig"))
local Fx = require(AA:WaitForChild("LevelUpFx"))

local BagGlow = {}

-- That game's colour turned gold: its brightness kept, its hue moved into the gold range (the further round the colour wheel it
-- was, the deeper the gold), its strength capped; white and grey stay as they are.
local function gold(c: Color3): Color3
	local G = C.Glow
	local h, s, v = c:ToHSV()
	if s < 0.08 then
		return c
	end
	return Color3.fromHSV(G.Hue + (h - 0.5) * G.HueSpread, math.min(s, G.Sat), v)
end

local function goldSeq(s: ColorSequence): ColorSequence
	local keys = table.create(#s.Keypoints)
	for i, k in s.Keypoints do
		keys[i] = ColorSequenceKeypoint.new(k.Time, gold(k.Value))
	end
	return ColorSequence.new(keys)
end

local function scaled(s: NumberSequence, k: number): NumberSequence
	local keys = table.create(#s.Keypoints)
	for i, p in s.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(keys)
end

-- A transparency curve made fainter: each point's solidness (1 - transparency) x alpha.
local function fainter(s: NumberSequence, alpha: number): NumberSequence
	local keys = table.create(#s.Keypoints)
	for i, p in s.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(p.Time, 1 - (1 - p.Value) * alpha, p.Envelope * alpha)
	end
	return NumberSequence.new(keys)
end

local function emitter(row: any, parent: Instance): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Name = row.name
	for k, v in row.props do
		(pe :: any)[k] = v
	end
	pe.Color = goldSeq(pe.Color)
	pe.Parent = parent
	return pe
end

-- The shine aura on this part, built once; nil where DropConfig.Glow is off. r = the bag's height in studs.
function BagGlow.add(part: BasePart, r: number, lite: boolean?): any
	local G = C.Glow
	if not G or G.Enabled == false then
		return nil
	end
	local at = Instance.new("Attachment")
	at.Name = "GlowCore"
	at.Parent = part
	local glow = { r = -1, rows = {} :: { any }, lite = lite == true }
	for _, row in Fx.shine do
		local pe = emitter(row, at)
		pe.Enabled = true
		pe.LockedToPart = true
		pe.Brightness *= G.Bright
		pe.Rate *= G.Rate * (if glow.lite then G.LiteRate else 1)
		pe.Transparency = fainter(pe.Transparency, G.Alpha)
		table.insert(glow.rows, { pe = pe, size = row.props.Size })
	end
	BagGlow.resize(glow, r)
	return glow
end

-- The bag is another size now (a pooled part given another kind of bag). Nothing is written when r is the same.
function BagGlow.resize(glow: any, r: number)
	if not glow or glow.r == r then
		return
	end
	glow.r = r
	local k = r / C.Glow.Ref * C.Glow.Scale -- (that game's sizes are for a character Ref studs tall)
	for _, row in glow.rows do
		row.pe.Size = scaled(row.size, k)
	end
end

-- Right after the part came (back) into the world: one of each at once.
function BagGlow.fill(glow: any)
	if not glow then
		return
	end
	for _, row in glow.rows do
		row.pe:Emit(1)
	end
end

-- The burst's emitters on a hidden part under `parent`, built once; nil where the glow is off.
function BagGlow.burstPoint(parent: Instance, lite: boolean?): any
	local G = C.Glow
	if not G or G.Enabled == false then
		return nil
	end
	local holder = Instance.new("Part")
	holder.Name = "BagBurst"
	holder.Size = Vector3.new(1, 1, 1)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
	holder.CastShadow = false
	holder.Parent = parent
	local at = Instance.new("Attachment")
	at.Name = "Burst"
	at.Parent = holder
	local b = { holder = holder, rows = {} :: { any }, r = -1, lite = lite == true }
	for _, row in Fx.confetti do
		local pe = emitter(row, at)
		pe.Enabled = false
		pe.Brightness *= G.BurstBright
		table.insert(b.rows, { pe = pe, size = row.props.Size, speed = row.props.Speed, emit = row.emit, flash = row.emit == 1 })
	end
	-- (the burst's own shine: the aura's three, one of each, as that game flashes it for a moment)
	for _, row in Fx.shine do
		local pe = emitter(row, at)
		pe.Enabled = false
		pe.Brightness *= G.BurstBright
		pe.Transparency = fainter(pe.Transparency, G.BurstAlpha)
		table.insert(b.rows, { pe = pe, size = row.props.Size, speed = row.props.Speed, emit = 1, flash = true })
	end
	return b
end

-- A bag of height r was picked up at `at`: the whole burst, once.
function BagGlow.burst(b: any, at: Vector3, r: number)
	if not b then
		return
	end
	local G = C.Glow
	if b.r ~= r then
		b.r = r
		local k = r / G.Ref * G.BurstScale
		for _, row in b.rows do
			row.pe.Size = scaled(row.size, k)
			row.pe.Speed = NumberRange.new(row.speed.Min * k, row.speed.Max * k)
		end
	end
	b.holder.Position = at
	for _, row in b.rows do
		row.pe:Emit(if row.flash then 1 else math.max(1, math.floor(row.emit * (if b.lite then G.LiteBurst else 1) + 0.5)))
	end
end

-- Images a client may load ahead (ContentProvider).
function BagGlow.assets(): { string }
	local seen, out = {}, {}
	for _, list in { Fx.shine, Fx.confetti } do
		for _, row in list do
			local t = row.props.Texture
			if t and not seen[t] then
				seen[t] = true
				table.insert(out, t)
			end
		end
	end
	return out
end

return BagGlow
