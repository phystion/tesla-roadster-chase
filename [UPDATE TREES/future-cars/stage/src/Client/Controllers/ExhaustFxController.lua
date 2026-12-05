--!nonstrict
-- ExhaustFxController: the fire and thrust of every Roadster near you, client-side
-- (2026-10-20 feel pass; user: "spitting fire", "make vfx and car more realistic"; numbers
-- in Shared/CarFeelConfig.Exhaust). Driven by EngineSoundController's events, which come from
-- the real gearbox for your car and from the replicated Gear / EngineLoad attributes for
-- other players' cars, so nothing extra crosses the network.
--  * Exhaust pops: on up-shifts, lift-off at high rpm, limiter bounces (and down-shifts, less
--    often) each exhaust anchor shoots a short flame straight back (white-hot tongues going
--    orange and red, fire billowing round them, a blue-white glow in the pipe's mouth), a brief
--    warm light flash, a puff of smoke and the engine tier's backfire pop. Pop count and chance:
--    Exhaust.<event> x the engine tier's Pops x Feel.Pops, flame reach x the tier's Flames.
--    SWITCHED OFF since 2026-10-28 (user: "remove flame and engine bursts in car", "save the burst
--    flame vfx + sfx just in case. but it should not be active"): CarFeelConfig.Exhaust.Enabled is
--    false, so no engine event fires a pop (the flames, flash light and pop sounds are still built
--    and kept; debugPop still shows them in Studio). The car is single-speed too: no up-shift or
--    limiter events or their camera kicks. Except (2026-11-21) a body whose BodyKits row has `pops`
--    (the Lambro Cyclone): it pops at pretend up-shifts (Exhaust.PopShifts, step below), Enabled or not.
--  * BOOST (BoostActive): an afterburner straight out of the rear ports: flame tongues in the
--    jet colour round a white-hot core, a glow in each outlet, flaring as it lights, heat
--    shimmer, straight smoke growing out of it, a cool light. Replaces the old plasma jets
--    (CarVisualController no longer builds them).
--  * FLY (Flying): realistic downward thrust under the car from Visuals.nozzleOffsets: a short
--    hot core, heat shimmer, and whatever is below kicked up by the blast (dust, sand, grass
--    bits, water spray, by CarFeelConfig.surfaceOf), plus a glow on the ground. Replaces the
--    white vapour columns (CarVisualController no longer calls Visuals.setFlight for these).
--  * FLIP (2026-10-26, AChassis/Arcade.flip): while a car turns over, the FLY nozzles whose push
--    drives that turn fire long and hard with curling smoke, a burst and a whoosh as it starts
--    (CarFeelConfig.Fly.Flip), read from the car's own turn rate so every client sees it.
--  * Own car: a camera kick on every up-shift (CarShakeController, x the mode's Shake).
-- Never Neon: everything is particles, beams and lights. LOD: nothing is built beyond
-- Exhaust.MaxDistance; the shimmer stops beyond NEAR; phones get half the smoke (all the flame).
--
-- Anchor contract (for the car's visual body, any builder):
--   1. Attachments named "Exhaust*" anywhere in the visual model: one flame each, firing along
--      the attachment's X axis (Attachment.WorldAxis, outward from the pipe).
--   2. else BaseParts named "Exhaust*": firing along the part's X axis from its +X face.
--   3. else the rear ports "RearPort1".."RearPort4" (X axis = the tail face's outward normal).
--   An axis pointing back out of the tail is levelled: straight back along the car (findAnchors).
--   BOOST uses Attachments / BaseParts named "Thruster*" the same way, else the same rear
--   ports. FLY uses Visuals.nozzleOffsets(visual) (relative to the visual's PrimaryPart).
-- Jet colour: the car's BoostColor attribute (garage JETS item) tints the boost, fly and side
-- jets and their lights, followed live; Ice = the original blue look (see paletteFor).
-- API (Studio tests): ExhaustFxController.stats() -> { bursts, pops, flames, cars },
--   ExhaustFxController.jetColors(car) -> the applied palette (nil until built),
--   ExhaustFxController.debugPop(car, n?, power?) -> fires a burst of pops now

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local Visuals = require(Shared:WaitForChild("Visuals"))
local VfxTextures = require(Shared:WaitForChild("VfxTextures"))
local Config = require(Shared:WaitForChild("Config"))
-- JETS tiers (2026-10-24): Common = the jets as they were; Rare wider + brighter with a soft halo
-- and livelier flicker; Epic adds embers streaming off every flame; Legendary (and crate / pass
-- items) adds sparkles round the boost plumes; Aurora flows its palette through every flame.
-- Numbers: CosmeticTiers.Jets. No Neon: beams + particles only.
local CosmeticTiers = require(Shared:WaitForChild("CosmeticTiers"))
local BodyKits = require(Shared:WaitForChild("BodyKits"))

local player = Players.LocalPlayer
local EX = CarFeelConfig.Exhaust

local ExhaustFxController = {}

-- textures: the Codex set (Shared/VfxTextures) once uploaded, Roblox's built-in ones until then
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = VfxTextures.get("ExhaustFlame", "rbxasset://textures/particles/fire_main.dds")
local POP_SMOKE = VfxTextures.get("Smoke", SMOKE)
local SHIMMER = VfxTextures.get("HeatShimmer", SMOKE)
local CLOD = VfxTextures.get("DirtClod", SMOKE)
local GRASS = VfxTextures.get("GrassBits", CLOD)
local SPRAY = VfxTextures.get("WaterSpray", SMOKE)
local CORE_BEAM = VfxTextures.get("AfterburnerCore", "") -- beams stay untextured until uploaded
local COLUMN_SMOKE = VfxTextures.get("TyreSmoke", SMOKE) -- the thick billowy one
local EMBER = VfxTextures.get("Spark", "rbxasset://textures/particles/sparkles_main.dds")
local NEAR = 120
local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local PHONE_K = if phone then 0.5 else 1
local PK = PHONE_K -- x the settings' particle level (LocalPlayer SettingParticles), refreshed each frame
-- the pop flames and the BOOST flame are the look itself, so phones keep all of them (2026-10-27,
-- user: "the boost is too thin, same with the flame": seen in Studio's phone emulator, at half);
-- only the settings' particle level scales them. Smoke, shimmer and embers stay at PK.
local FK = 1

local recs: { [Model]: any } = {}
-- the garage turntable's car while its JETS view is open (MenuController, ExhaustFxController.display):
-- a Visuals Roadster outside workspace.Cars, flying with exactly the world's FLY jets
local display: { model: Model, jet: string? }? = nil
local stats = { bursts = 0, pops = 0, flames = 0, cars = 0, anchors = 0, boosts = 0, flies = 0, events = 0 }
local CarVisual: any = nil
local DriveController: any = nil
local Shake: any = nil
local rng = Random.new()
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false

local function kp(t: number, v: number)
	return NumberSequenceKeypoint.new(t, v)
end
local function ck(t: number, c: Color3)
	return ColorSequenceKeypoint.new(t, c)
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- An emitter's Rate, written only when it changes (rec.rates remembers the last one per key).
local function setRate(rec, key: string, e: ParticleEmitter, rate: number)
	if rec.rates[key] ~= rate then
		rec.rates[key] = rate
		e.Rate = rate
	end
end

-- Anchors: { part = BasePart, offset = CFrame relative to it } with X = outward.
-- The Roadster's outlets sit on a tail face that leans ~19 degrees down, so an anchor whose X axis
-- points back out of the tail fires straight back along the car instead, level with it (user
-- 2026-10-27: "make engine straight not pointed down"; the pops and BOOST followed the face
-- normal down toward the road). An anchor pointing any other way (a side pipe) keeps its axis.
local function levelled(root: BasePart?, part: BasePart, world: CFrame)
	if root then
		local back = -root.CFrame.LookVector
		if world.XVector:Dot(back) > 0.7 then
			world = CFrame.fromMatrix(world.Position, back, root.CFrame.UpVector)
		end
	end
	return { part = part, offset = part.CFrame:ToObjectSpace(world) }
end
local function findAnchors(visual: Model, prefix: string): { any }
	local root = visual.PrimaryPart
	local list = {}
	for _, d in visual:GetDescendants() do
		if d:IsA("Attachment") and string.sub(d.Name, 1, #prefix) == prefix and d.Parent and d.Parent:IsA("BasePart") then
			table.insert(list, levelled(root, d.Parent, d.WorldCFrame))
		end
	end
	if #list > 0 then
		return list
	end
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
			table.insert(list, levelled(root, d, d.CFrame * CFrame.new(d.Size.X / 2 + 0.02, 0, 0)))
		end
	end
	if #list > 0 then
		return list
	end
	for i = 1, 4 do
		local p = visual:FindFirstChild("RearPort" .. i, true)
		if p and p:IsA("BasePart") then
			table.insert(list, levelled(root, p, p.CFrame * CFrame.new(p.Size.X / 2 + 0.03, 0, 0)))
		end
	end
	return list
end

-- An attachment we own at the anchor (parented to the anchor's part, X axis outward).
local function anchorAttachment(a, name: string): Attachment
	local at = Instance.new("Attachment")
	at.Name = name
	at.CFrame = a.offset
	at.Parent = a.part
	return at
end

-- One more attachment beside `at` (same part), at `cf` in the part's space.
local function pointNear(at: Attachment, name: string, cf: CFrame, made: { Instance }): Attachment
	local p = Instance.new("Attachment")
	p.Name = name
	p.CFrame = cf
	p.Parent = at.Parent
	table.insert(made, p)
	return p
end

---------------------------------------------------------------------------------------------
-- Exhaust flames (2026-10-27, user: "the engine pop flames need to be more realistic", then "make
-- it like a real flame"): every pop shoots a flame straight out of the pipe, every particle riding
-- with the pipe (LockedToPart, so the flame keeps its shape at any speed):
--   * the jet: tongues of the ExhaustFlame texture stretched along their flight (VelocityParallel +
--     a negative Squash), white-hot out of the pipe going yellow, orange and red as they slow;
--   * the body: Roblox's own fireball texture blooming round the jet as it slows (the burst);
--   * the mouth: a blue-white glow in the pipe's mouth as it lights;
--   * the warm flash light, and a small dark puff of smoke left behind in the air.
-- The jet's speed (so the flame's reach) follows the pop's power x the engine tier's Flames. Per
-- frame only the stream's stop is checked. (Before: an untextured cone tapering to a point with wispy fire_main bits; a first
-- rework drew the flame image on beams, which read as stickers.) Numbers: CarFeelConfig.Exhaust.
---------------------------------------------------------------------------------------------
local FIREBALL = "rbxasset://textures/particles/explosion01_core_main.dds"
local MOUTH_GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
-- (each pop scales these per pipe: firePop)
local FLAME_JET_SIZE = NumberSequence.new({ kp(0, 0.3), kp(0.3, 0.7), kp(1, 0.12) })
local FLAME_BODY_SIZE = NumberSequence.new({ kp(0, 0.3), kp(0.3, 0.65), kp(1, 0.3) })
local function buildFlame(a, made: { Instance })
	local at = anchorAttachment(a, "FxExhaust")
	table.insert(made, at)
	-- (a flame-shaped lick, 2026-10-27, user: "the throughput is too thin. make a realistic burst",
	-- then "the flame burst needs to be more like a flame shape, and shorter, colors are good": each
	-- pop streams them for FlameTime instead of emitting all at once, so young small bits sit at the
	-- pipe, grown ones further out and shrinking ones at the tips. Then like the user's photo ("make
	-- flame like referenced image": a night shot of two pops under a hatchback's bumper): compact,
	-- billowing, about as tall as it is long, a bright yellow-white heart, orange edges, the tongues
	-- and billows curling UP as they slow (Acceleration), the bumper lit by them (Exhaust.FlashTime).
	-- Then "flames arent bad but they need to be more flame shaped and not last as long": tongues
	-- tapering to points lead (FLAME_JET_SIZE, a longer Squash at the tip), the fireball is smaller
	-- and fainter round them, every life shorter (a pop is over in ~0.2 s, was ~0.35))
	local jet = emitter(at, {
		Name = "FlameJet", Texture = FIRE, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ kp(0, -0.4), kp(1, -1.2) }),
		Size = FLAME_JET_SIZE,
		Lifetime = NumberRange.new(0.07, 0.11), Drag = 5, SpreadAngle = Vector2.new(8, 8),
		Acceleration = Vector3.new(0, 22, 0),
		Color = ColorSequence.new({ ck(0, Color3.fromRGB(255, 252, 240)), ck(0.25, EX.Hot), ck(0.6, EX.Mid), ck(1, EX.Tip) }),
		Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.6, 0.25), kp(1, 1) }), LightEmission = 0.8, ZOffset = 0.4,
	})
	local body = emitter(at, {
		Name = "FlameBody", Texture = FIREBALL, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Size = FLAME_BODY_SIZE,
		Lifetime = NumberRange.new(0.06, 0.1), Drag = 8, SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(0, 14, 0),
		Color = ColorSequence.new({ ck(0, Color3.fromRGB(255, 240, 205)), ck(0.35, EX.Hot:Lerp(EX.Mid, 0.5)), ck(0.7, EX.Tip), ck(1, EX.Ash) }),
		Transparency = NumberSequence.new({ kp(0, 0.2), kp(0.5, 0.4), kp(1, 1) }), LightEmission = 0.6, ZOffset = 0.3,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-260, 260),
	})
	local mouth = emitter(at, {
		Name = "FlameMouth", Texture = MOUTH_GLOW, LockedToPart = true, Speed = NumberRange.new(0.5, 2),
		Lifetime = NumberRange.new(0.05, 0.09), Size = NumberSequence.new({ kp(0, 0.8), kp(1, 1.2) }),
		Color = ColorSequence.new(EX.Core, EX.Hot), Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 1) }),
		LightEmission = 1, ZOffset = 0.5,
	})
	local smoke = emitter(at, {
		Name = "PopSmoke", Texture = POP_SMOKE, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.6, 1.0), Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(14, 14),
		Size = NumberSequence.new({ kp(0, 0.35), kp(0.4, 1.2), kp(1, 2.1) }),
		Transparency = NumberSequence.new({ kp(0, 0.5), kp(0.35, 0.68), kp(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(64, 60, 57), Color3.fromRGB(98, 94, 90)), LightInfluence = 1,
		VelocityInheritance = 0.6, Drag = 3, Acceleration = Vector3.new(0, 1.5, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-45, 45),
	})
	return { at = at, jet = jet, body = body, mouth = mouth, smoke = smoke }
end

---------------------------------------------------------------------------------------------
-- VAPOUR jets (2026-10-27, user with video/The Ramp Roadster.mp4: "for the smoke reference how it
-- looks in the video, not when it lands, but in the air how it comes out of the jets and how jets
-- look"; numbers CarFeelConfig.Fly.Vapor): in the video every jet is a pale icy-blue vapour
-- stream: narrow, dense and bright at the nozzle, widening into a feathery plume that fades out
-- several car-heights away; no flame. Every jet but `fire` items' (Inferno) is drawn that way: a
-- short pale CORE beam at the nozzle, the STREAM (soft smoke particles stretched along their
-- flight, VelocityParallel + a NEGATIVE Squash, so they overlap into one jet instead of a chain of
-- puffs; with VelocityParallel the quad's long axis is its horizontal, so a positive Squash drew
-- flat discs across the stream) and sparse bigger fainter WISPS round it for the ragged edge.
-- Lit by the world and mostly by themselves (they glow at night, as in the video).
-- The stream is LockedToPart: it rides with the car, so fast or banked flight keeps one
-- continuous jet (free particles fell behind a 200 studs/s car as separate streaks and fanned out
-- in turns); the wisps are free and trail behind, which shows the motion.
---------------------------------------------------------------------------------------------
local VP = CarFeelConfig.Fly.Vapor
local VAPOR_SEQ = ColorSequence.new(VP.Hot, VP.Cool)
local VAPOR_CORE = ColorSequence.new({ ck(0, Color3.new(1, 1, 1)), ck(0.35, VP.Hot), ck(1, VP.Cool) })
-- scale: x the widths (side jets are thinner)
local function vaporProps(name: string, scale: number): { [string]: any }
	return {
		Name = name, Texture = SMOKE, EmissionDirection = Enum.NormalId.Right,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ kp(0, VP.Stretch), kp(0.4, -0.9), kp(1, -0.2) }),
		Lifetime = NumberRange.new(VP.Life * 0.85, VP.Life * 1.15),
		Speed = NumberRange.new(VP.Speed * 0.92, VP.Speed * 1.08), SpreadAngle = Vector2.new(VP.Spread, VP.Spread),
		Size = NumberSequence.new({ kp(0, 1.1 * scale), kp(0.35, 1.7 * scale), kp(1, 3.6 * scale) }),
		Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.45, 0.3), kp(1, 1) }),
		Color = VAPOR_SEQ, LightEmission = 0.85, LightInfluence = 0.35, Drag = VP.Drag,
		LockedToPart = true, VelocityInheritance = 0,
		Rotation = NumberRange.new(0, 0), RotSpeed = NumberRange.new(0, 0),
	}
end
local function wispProps(name: string, scale: number): { [string]: any }
	local p = vaporProps(name, scale)
	p.SpreadAngle = Vector2.new(VP.WispSpread, VP.WispSpread)
	p.Speed = NumberRange.new(VP.Speed * 0.6, VP.Speed * 0.85)
	p.Size = NumberSequence.new({ kp(0, 0.9 * scale), kp(0.5, 2.4 * scale), kp(1, 4.2 * scale) })
	p.Transparency = NumberSequence.new({ kp(0, 0.55), kp(0.5, 0.72), kp(1, 1) })
	p.Squash = NumberSequence.new({ kp(0, -0.3), kp(1, 0) })
	p.Lifetime = NumberRange.new(VP.Life * 0.9, VP.Life * 1.3)
	p.LockedToPart, p.VelocityInheritance = false, 0.15
	return p
end
-- The side jets (CarFeelConfig.Fly.Side; user 2026-10-27: "side jets need to come out with a lot more
-- force like in referenced video", "they need more smoke", "smoke needs to be condensed though for
-- side", then "it was better before ... just the bigger puff particles are too big when initially
-- coming out of jet"; judged from behind, the chase camera's view): a fast, tight stream (Force x
-- Fly.Vapor's speed for Life x its life, ~28 studs) wrapped in smoke puffs that are born small and
-- faint at the nozzle and only open up further out. Both ride with the car (LockedToPart, from
-- vaporProps), so a turn never fans them out into a cloud.
local function sideStream(S: any): { [string]: any }
	local p = vaporProps("JetVapor", 1)
	local sp, life = VP.Speed * S.Force, VP.Life * S.Life
	p.Speed = NumberRange.new(sp * 0.92, sp * 1.08)
	p.Lifetime = NumberRange.new(life * 0.85, life * 1.15)
	p.Drag = S.Drag
	p.SpreadAngle = Vector2.new(3, 3)
	p.Size = NumberSequence.new({ kp(0, 0.85), kp(0.35, 1.6), kp(1, 3) })
	p.Squash = NumberSequence.new({ kp(0, -1.3), kp(0.4, -0.6), kp(1, -0.1) })
	p.Transparency = NumberSequence.new({ kp(0, 0.03), kp(0.5, 0.25), kp(1, 1) })
	return p
end
local function sideSmoke(S: any): { [string]: any }
	local p = vaporProps("JetWisp", 1)
	local sp = VP.Speed * S.Force
	p.Orientation = Enum.ParticleOrientation.FacingCamera -- round puffs turning over: smoke
	p.Squash = NumberSequence.new(0)
	p.Rotation, p.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-40, 40)
	p.Size = NumberSequence.new({ kp(0, 0.3), kp(0.15, 0.9), kp(0.45, 2.2), kp(1, 3.6) })
	p.Transparency = NumberSequence.new({ kp(0, 0.75), kp(0.18, 0.4), kp(0.5, 0.55), kp(1, 1) })
	p.SpreadAngle = Vector2.new(6, 6)
	p.Speed = NumberRange.new(sp * 0.7, sp * 0.9)
	p.Lifetime = NumberRange.new(0.4, 0.6)
	p.Drag = S.Drag
	p.LightEmission, p.LightInfluence = 0.5, 0.55
	return p
end

---------------------------------------------------------------------------------------------
-- BOOST afterburner
---------------------------------------------------------------------------------------------
-- the BOOST smoke's own colours before the jet tint (tintSmoke: BOOST_TINT of the way to the boost
-- colour) and its stream's speed (studs/s; the airborne burst scales it)
local BOOST_SMOKE = ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(200, 220, 245))
local BOOST_SMOKE_SPEED = 32
-- The afterburner (2026-10-27, user: "make the boost more realistic too", then "the smoke coming out
-- of engines looks weird why is it an image": a first version painted the shop's afterburner picture
-- on camera-facing strips, which from the side read as a flat image): particles like the pops'
-- flame, riding with the outlet (LockedToPart): a jet of flame tongues (the ExhaustFlame texture
-- stretched along their flight, VelocityParallel + a negative Squash), white-hot out of the outlet
-- going into the jet colour, round a body of rolling flame (the same texture, turning), a short
-- white-hot core inside and a steady glow in the outlet's mouth; as BOOST lights it flares (a
-- burst of tongues, a brighter light). Rates: per outlet per
-- second (x FarShare beyond NEAR, x the particle setting); about BOOST_REACH studs of flame.
-- (thicker 2026-10-27, user: "the boost is too thin ... the boost obviously is a different
-- throughput and animation then the burst": a steady roaring column, fat tongues round a body of
-- rolling flame, where the pops are one short burst)
local BOOST_RATE = { jet = 110, body = 60, core = 60, mouth = 40, halo = 22 }
local BOOST_REACH = 3.4 -- studs: where the flame ends (the smoke trail and the sparkles start there)
local BOOST_SMOKE_FROM = 1.4 -- studs: the straight smoke grows out of the flame from here
local BOOST_FLARE_N = 8 -- extra tongues as BOOST lights
local BOOST_FLARE, BOOST_FLARE_TIME = 0.4, 0.3 -- the light: this much brighter as it lights, easing back over this long (s)
local BOOST_JET_SIZE = NumberSequence.new({ kp(0, 0.55), kp(0.35, 0.85), kp(1, 0.55) })
local BOOST_BODY_SIZE = NumberSequence.new({ kp(0, 0.45), kp(0.4, 0.85), kp(1, 0.65) })
local function buildBoost(a, made: { Instance }, tint: Color3)
	local at = anchorAttachment(a, "FxBoost")
	table.insert(made, at)
	local plumeTip = pointNear(at, "FxBoostPlume", at.CFrame * CFrame.new(BOOST_REACH, 0, 0), made)
	local smokeAt = pointNear(at, "FxBoostSmoke", at.CFrame * CFrame.new(BOOST_SMOKE_FROM, 0, 0), made)
	local hot = Color3.fromRGB(235, 245, 255)
	local jet = emitter(at, {
		Name = "BoostJet", Texture = FIRE, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Squash = NumberSequence.new({ kp(0, -0.8), kp(1, -0.6) }), Size = BOOST_JET_SIZE,
		Lifetime = NumberRange.new(0.08, 0.12), Speed = NumberRange.new(30, 42), Drag = 2, SpreadAngle = Vector2.new(2, 2),
		Color = ColorSequence.new({ ck(0, hot), ck(0.3, tint), ck(1, tint) }),
		Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.6, 0.25), kp(1, 1) }), LightEmission = 0.9, ZOffset = 0.3,
	})
	-- the rolling flame round the tongues (the same texture facing the camera, turning)
	local body = emitter(at, {
		Name = "BoostBody", Texture = FIRE, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Size = BOOST_BODY_SIZE, Lifetime = NumberRange.new(0.09, 0.13), Speed = NumberRange.new(24, 34), Drag = 2,
		SpreadAngle = Vector2.new(4, 4), Color = ColorSequence.new({ ck(0, tint:Lerp(hot, 0.35)), ck(0.5, tint), ck(1, tint) }),
		Transparency = NumberSequence.new({ kp(0, 0.3), kp(0.5, 0.45), kp(1, 1) }), LightEmission = 1, ZOffset = 0.25,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300),
	})
	local core = emitter(at, {
		Name = "BoostCore", Texture = MOUTH_GLOW, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(-1.2),
		Size = NumberSequence.new({ kp(0, 0.42), kp(1, 0.24) }),
		Lifetime = NumberRange.new(0.05, 0.07), Speed = NumberRange.new(20, 26), Drag = 1, SpreadAngle = Vector2.new(1, 1),
		Color = ColorSequence.new({ ck(0, hot), ck(0.55, hot:Lerp(tint, 0.35)), ck(1, tint) }),
		Transparency = NumberSequence.new({ kp(0, 0), kp(0.7, 0.2), kp(1, 1) }), LightEmission = 1, ZOffset = 0.4,
	})
	local mouth = emitter(at, {
		Name = "BoostMouth", Texture = MOUTH_GLOW, LockedToPart = true, Speed = NumberRange.new(0),
		Lifetime = NumberRange.new(0.06, 0.09), Size = NumberSequence.new({ kp(0, 0.75), kp(1, 0.95) }),
		Color = ColorSequence.new(hot, tint), Transparency = NumberSequence.new({ kp(0, 0.25), kp(1, 1) }),
		LightEmission = 1, ZOffset = 0.5,
	})
	-- heat shimmer: faint grey-white wisps that read as distortion
	local shimmer = emitter(at, {
		Name = "Shimmer", Texture = SHIMMER, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(10, 16), SpreadAngle = Vector2.new(6, 6),
		Size = NumberSequence.new({ kp(0, 0.5), kp(1, 1.8) }),
		Transparency = NumberSequence.new({ kp(0, 0.93), kp(0.5, 0.95), kp(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(220, 225, 235)), LightInfluence = 1, VelocityInheritance = 0.8,
	})
	-- BOOST is a hybrid (2026-10-27, user: "the boost system cips into ground the vfx and it doesnt
	-- look great like the old system looks better so maybe a hybrid"): the afterburner and the old
	-- smoke trail off the flame's end, plus a thin straight smoke stream out of each thruster, on the
	-- road and in the air (user: "wheres the smoke i asked for it too / just make it more minimal and
	-- more straight so it doesnt cover the players view"): narrow (the outlets sit ~1.2 up, so it
	-- never reaches the road: the first, wide one cut into the asphalt).
	-- The BOOST smoke is real smoke in straight lines, in the jet's colour (user 2026-10-27: "the boost
	-- smoke needs to be smoke and straight", "its not vibrant at all. make it vibrant"; before: a
	-- stretched vapour stream with wisps): round puffs of the game's smoke texture, no spread.
	-- The trail: puffs left along the path off the flame's end (a line on the road behind the car).
	local trail = emitter(plumeTip, {
		Name = "BoostTrail", Texture = VfxTextures.get("Smoke", SMOKE), EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(16, 22), SpreadAngle = Vector2.new(0, 0),
		Size = NumberSequence.new({ kp(0, 0.4), kp(0.5, 1.0), kp(1, 1.8) }),
		Transparency = NumberSequence.new({ kp(0, 0.25), kp(0.5, 0.55), kp(1, 1) }),
		Color = BOOST_SMOKE, LightEmission = 0.3, LightInfluence = 0.5,
		Drag = 1.6, VelocityInheritance = 0.1, Rotation = NumberRange.new(0, 360),
	})
	-- The stream: puffs riding with the car (LockedToPart: always one straight line, whatever the car
	-- does) growing out of the flame (born faint inside it, so the outlet shows the flame, not a
	-- puff; user: "the smoke coming out of angines looks weird"), short (to ~7 studs: the chase
	-- camera sits ~6 studs behind the tail; a 16-stud stream filled its view), glowing a little
	-- (LightEmission) so the colour shows by night too.
	local vapor = emitter(smokeAt, {
		Name = "BoostVapor", Texture = SMOKE, EmissionDirection = Enum.NormalId.Right,
		Orientation = Enum.ParticleOrientation.FacingCamera, LockedToPart = true, VelocityInheritance = 0,
		Lifetime = NumberRange.new(0.17, 0.22), Speed = NumberRange.new(BOOST_SMOKE_SPEED * 0.94, BOOST_SMOKE_SPEED * 1.06),
		Drag = 1.2, SpreadAngle = Vector2.new(0, 0),
		Size = NumberSequence.new({ kp(0, 0.35), kp(0.4, 0.75), kp(1, 1.2) }),
		Transparency = NumberSequence.new({ kp(0, 0.75), kp(0.15, 0.12), kp(0.55, 0.35), kp(1, 1) }),
		Color = BOOST_SMOKE, LightEmission = 0.55, LightInfluence = 0.35,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
	})
	-- tier layers (CosmeticTiers.Jets): a soft glow round the flame, embers streaming back, sparkles
	-- twinkling round the flame's end; rate 0 below their tier
	local halo = emitter(at, {
		Name = "BoostHalo", Texture = MOUTH_GLOW, EmissionDirection = Enum.NormalId.Right, LockedToPart = true,
		Lifetime = NumberRange.new(0.1, 0.14), Speed = NumberRange.new(14, 20), Drag = 1,
		Size = NumberSequence.new({ kp(0, 0.8), kp(1, 1.3) }), Color = ColorSequence.new(tint),
		Transparency = NumberSequence.new({ kp(0, 0.6), kp(0.6, 0.82), kp(1, 1) }), LightEmission = 1, ZOffset = 0.1,
	})
	local embers = emitter(at, {
		Name = "Embers", Texture = EMBER, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(16, 26), SpreadAngle = Vector2.new(10, 10),
		Drag = 3, Acceleration = Vector3.new(0, -4, 0), Size = NumberSequence.new({ kp(0, 0.24), kp(1, 0) }),
		Transparency = NumberSequence.new({ kp(0, 0), kp(1, 0.5) }), Color = ColorSequence.new(hot, tint),
		LightEmission = 1, VelocityInheritance = 0.4, Rotation = NumberRange.new(0, 360),
	})
	local sparkle = emitter(plumeTip, {
		Name = "Sparkle", Texture = CosmeticTiers.SPARKLE, Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new({ kp(0, 0), kp(0.3, 0.5), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0), kp(1, 0.4) }),
		Color = ColorSequence.new(hot), LightEmission = 1, Brightness = 2, VelocityInheritance = 0.2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
	})
	return {
		at = at, plumeTip = plumeTip, jet = jet, body = body, core = core, mouth = mouth, shimmer = shimmer, trail = trail,
		vapor = vapor, halo = halo, embers = embers, sparkle = sparkle, rates = {},
	}
end

---------------------------------------------------------------------------------------------
-- FLY downward thrust (2026-10-21, user: "make fly vfx look more like this", the night photo
-- assets/reference/fly-vfx-reference.png): per nozzle a white-hot core flaring into a saturated
-- blue flame cone about a third of the hover height long, feeding a thick white smoke column
-- that widens as it falls; where the columns hit the ground a big rolling cloud spreads out
-- and lingers; the underside glows in the jet colour (red-orange for every item until 2026-10-27).
-- Numbers in CarFeelConfig.Fly.
---------------------------------------------------------------------------------------------
local FLAME_WHITE = Color3.fromRGB(245, 250, 255)
local FLAME_BLUE = Color3.fromRGB(70, 150, 255)
local FLAME_DEEP = Color3.fromRGB(30, 80, 230)
local FLAME_LIGHT = Color3.fromRGB(150, 205, 255)
local FLY_FLAME = ColorSequence.new({ ck(0, FLAME_WHITE), ck(0.25, FLAME_LIGHT), ck(0.6, FLAME_BLUE), ck(1, FLAME_DEEP) })


---------------------------------------------------------------------------------------------
-- Jet colour (the garage's JETS slot, car attribute BoostColor; 2026-10-21 fix: the jets used
-- to stay blue whatever was equipped). Every blue shade above (and the jet lights) was tuned
-- for the default Ice item, so each is re-derived from the equipped item's colour in HSV:
-- saturation and value scale by item / Ice, the hue becomes the item's, keeping the shade's
-- own small hue offset from Ice while the item is near Ice (fades out from 20 to 60 degrees).
-- Ice therefore gives exactly the old colours; the white-hot cores stay white. Item colours
-- come from Config.Cosmetics.BoostColor (the same source Visuals.applyCustomization resolves).
---------------------------------------------------------------------------------------------
local ICE_H, ICE_S, ICE_V = Color3.fromRGB(112, 223, 255):ToHSV()
local ICE_HEX = Color3.fromRGB(112, 223, 255):ToHex()
local JET_REF = {
	tint = Color3.fromRGB(130, 190, 255), -- afterburner core / plume / diamonds
	plume = Color3.fromRGB(120, 70, 200), -- the plume's violet mid shade
	boostLight = Color3.fromRGB(140, 190, 255),
	glow = Color3.fromRGB(170, 200, 255), -- FlyGlow on the ground
	sideLight = Color3.fromRGB(205, 222, 255),
	jetLight = Color3.fromRGB(190, 212, 255),
	underGlow = CarFeelConfig.Fly.UnderGlow, -- the underside while flying (buildUnderGlow)
}

local function hueDiff(a: number, b: number): number
	local d = (a - b) % 1
	return if d > 0.5 then d - 1 else d
end

local function jetShade(ref: Color3, item: Color3): Color3
	local rh, rs, rv = ref:ToHSV()
	local ih, is, iv = item:ToHSV()
	local away = math.abs(hueDiff(ih, ICE_H)) * 360
	local drift = 1 - math.clamp((away - 20) / 40, 0, 1)
	local h = (ih + hueDiff(rh, ICE_H) * drift) % 1
	return Color3.fromHSV(h, math.clamp(rs * is / ICE_S, 0, 1), math.clamp(rv * iv / ICE_V, 0, 1))
end

local function jetItem(id: any): any
	return Config.findCosmetic("BoostColor", id) or Config.defaultItem("BoostColor")
end

local function itemColor(id: any): Color3
	local item = jetItem(id)
	local c = item and item.color
	if typeof(c) == "Color3" then
		return c
	elseif type(c) == "table" and c[1] then
		return Color3.fromRGB(c[1], c[2], c[3])
	end
	return Color3.fromRGB(112, 223, 255)
end

local palettes: { [string]: any } = {}
local function paletteFor(item: Color3): any
	local key = item:ToHex()
	local p = palettes[key]
	if p then
		return p
	end
	p = {}
	for name, ref in JET_REF do
		p[name] = jetShade(ref, item)
	end
	local blue, deep = jetShade(FLAME_BLUE, item), jetShade(FLAME_DEEP, item)
	p.flyFlame = ColorSequence.new({ ck(0, FLAME_WHITE), ck(0.25, jetShade(FLAME_LIGHT, item)), ck(0.6, blue), ck(1, deep) })
	p.cone = ColorSequence.new(blue, deep)
	-- the afterburner: a white-hot core (and mouth glow) in flame tongues white out of the outlet,
	-- then the jet colour, a touch of the plume's violet, deep at the tips
	local hot = Color3.fromRGB(235, 245, 255)
	p.boostCore = ColorSequence.new({ ck(0, hot), ck(0.55, hot:Lerp(p.tint, 0.35)), ck(1, p.tint) })
	p.boostPlume = ColorSequence.new({ ck(0, hot), ck(0.3, p.tint), ck(0.75, p.tint:Lerp(p.plume, 0.4)), ck(1, deep) })
	p.boostBody = ColorSequence.new({ ck(0, p.tint:Lerp(hot, 0.35)), ck(0.5, p.tint), ck(1, deep) })
	p.halo = ColorSequence.new(p.tint:Lerp(Color3.new(1, 1, 1), 0.15), deep)
	p.ember = ColorSequence.new({ ck(0, Color3.fromRGB(245, 250, 255)), ck(0.35, p.tint), ck(1, deep) })
	-- the smoke tint (tintSmoke): the item colour itself; Ice keeps the plain smoke
	p.smoke = if key == ICE_HEX then nil else item
	-- the vapour core (white at the nozzle into the vapour's colours, a little of the item's in
	-- them; Ice = exactly the video's icy blue)
	p.vaporCore = if key == ICE_HEX
		then VAPOR_CORE
		else ColorSequence.new({ ck(0, Color3.new(1, 1, 1)), ck(0.35, VP.Hot:Lerp(item, 0.35)), ck(1, VP.Cool:Lerp(item, 0.55)) })
	palettes[key] = p
	return p
end

-- `fire` items (Inferno; 2026-10-24, user: "is that actually what the red glow looks like it
-- doenst look good. same with jets"): real fire instead of a red-tinted blue jet. RED fire since
-- 2026-10-27 (user: "red jets look oranfge make it red"; it graded white -> yellow -> orange ->
-- red): a white-hot core into a short hot red, then red, crimson and deep red at the tips; the
-- lights red so the jets read red by day too. The colours are data since 2026-11-20
-- (Config.FirePalettes, by the row's `flame`, none = red: Admin Green burns green; the shop's
-- preview UI/ItemVisual reads them too): one palette built per Config palette.
local firePals: { [any]: any } = {}
local function firePalette(item: any): any
	local F = Config.firePalette(item)
	if firePals[F] then
		return firePals[F]
	end
	local c: { [string]: Color3 } = {}
	for k, v in F do
		c[k] = CosmeticTiers.rgb(v)
	end
	local p = {
		tint = c.main,
		plume = c.dark,
		boostLight = c.boostLight,
		glow = c.glow,
		sideLight = c.sideLight,
		jetLight = c.jetLight,
		underGlow = c.underGlow or CarFeelConfig.Fly.UnderGlowFire,
	}
	p.flyFlame = ColorSequence.new({ ck(0, c.core), ck(0.18, c.hot), ck(0.45, c.main), ck(0.75, c.dark), ck(1, c.deep) })
	p.cone = ColorSequence.new({ ck(0, c.hot), ck(0.5, c.main), ck(1, c.dark) })
	p.boostCore = ColorSequence.new({ ck(0, c.core), ck(0.35, c.hot), ck(0.7, c.main), ck(1, c.dark) })
	p.boostPlume = ColorSequence.new({ ck(0, c.core), ck(0.25, c.hot), ck(0.55, c.main), ck(0.85, c.dark), ck(1, c.deep) })
	p.boostBody = ColorSequence.new({ ck(0, c.hot), ck(0.5, c.main), ck(1, c.dark) })
	p.halo = ColorSequence.new(c.main, c.dark)
	-- embers: white-hot sparks cooling through hot to dark
	p.ember = ColorSequence.new({ ck(0, c.core), ck(0.3, c.hot), ck(0.65, c.main), ck(1, c.dark) })
	p.smoke = c.main -- smoke in the fire's own colour
	p.vaporCore = p.flyFlame -- (fire items draw their flame core instead)
	firePals[F] = p
	return p
end

local function buildFly(root: BasePart, offset: CFrame, made: { Instance })
	-- offset LookVector points down; our X axis = that direction
	local cf = CFrame.fromMatrix(offset.Position, offset.LookVector, -offset.RightVector)
	local at = Instance.new("Attachment")
	at.Name = "FxFly"
	at.CFrame = cf
	at.Parent = root
	local tip = Instance.new("Attachment")
	tip.Name = "FxFlyTip"
	tip.CFrame = cf * CFrame.new(1.5, 0, 0)
	tip.Parent = root
	table.insert(made, at)
	table.insert(made, tip)
	-- the core: the dense bright vapour right at the nozzle (a fire item's: its flame core; see
	-- coreLook) plus, for fire items only, a cone of fire particles
	local core = Instance.new("Beam")
	core.Name = "FlyCore"
	core.Attachment0, core.Attachment1 = at, tip
	core.FaceCamera = true
	core.Segments = 6
	core.Texture = CORE_BEAM
	core.TextureMode = Enum.TextureMode.Stretch
	core.Enabled = false
	core.Parent = at
	local cone = Instance.new("Beam")
	cone.Name = "FlyCone"
	cone.Attachment0, cone.Attachment1 = at, tip
	cone.FaceCamera = true
	cone.LightEmission = 0.9
	cone.LightInfluence = 0
	cone.Segments = 6
	cone.Width0, cone.Width1 = 0.8, 0.3
	-- untextured on purpose: with the AfterburnerCore texture the cone all but vanished (10-21);
	-- the taper (Width1, set per frame) keeps it from reading as a flat slab
	cone.Color = ColorSequence.new(FLAME_BLUE, FLAME_DEEP)
	cone.Transparency = NumberSequence.new({ kp(0, 0.35), kp(0.6, 0.5), kp(1, 1) })
	cone.Enabled = false
	cone.Parent = at
	local flame = emitter(at, {
		Name = "FlyFlame", Texture = FIRE, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.06, 0.11), Speed = NumberRange.new(20, 28), SpreadAngle = Vector2.new(5, 5),
		Size = NumberSequence.new({ kp(0, 0.7), kp(0.5, 0.55), kp(1, 0.2) }),
		Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.7, 0.35), kp(1, 1) }),
		Color = FLY_FLAME, LightEmission = 1, LightInfluence = 0, VelocityInheritance = 1, ZOffset = 0.3,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180),
	})
	local shimmer = emitter(at, {
		Name = "Shimmer", Texture = SHIMMER, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.25, 0.4), Speed = NumberRange.new(14, 20), SpreadAngle = Vector2.new(8, 8),
		Size = NumberSequence.new({ kp(0, 0.45), kp(1, 1.9) }),
		Transparency = NumberSequence.new({ kp(0, 0.92), kp(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(225, 228, 235)), LightInfluence = 1, VelocityInheritance = 0.7,
	})
	-- the vapour stream and its wisps, straight out of the nozzle (the stream of the video; the old
	-- column was round white puffs falling in a chain from the flame tip)
	local smoke = emitter(at, vaporProps("JetVapor", 1))
	local wisp = emitter(at, wispProps("JetWisp", 1))
	-- tier layers (CosmeticTiers.Jets): a halo round the flame, embers raining from it
	local halo = Instance.new("Beam")
	halo.Name = "FlyHalo"
	halo.Attachment0, halo.Attachment1 = at, tip
	halo.FaceCamera = true
	halo.LightEmission = 1
	halo.LightInfluence = 0
	halo.Segments = 6
	halo.Width0, halo.Width1 = 1.3, 0.6
	halo.Color = ColorSequence.new(FLAME_BLUE)
	halo.Transparency = NumberSequence.new({ kp(0, 0.6), kp(0.6, 0.8), kp(1, 1) })
	halo.Enabled = false
	halo.Parent = at
	local embers = emitter(at, {
		Name = "Embers", Texture = EMBER, EmissionDirection = Enum.NormalId.Right,
		Lifetime = NumberRange.new(0.2, 0.35), Speed = NumberRange.new(20, 30), SpreadAngle = Vector2.new(14, 14),
		Drag = 2, Size = NumberSequence.new({ kp(0, 0.26), kp(1, 0) }), Transparency = NumberSequence.new({ kp(0, 0), kp(1, 0.5) }),
		Color = FLY_FLAME, LightEmission = 1, VelocityInheritance = 0.6, Rotation = NumberRange.new(0, 360),
	})
	return { at = at, tip = tip, base = cf, core = core, cone = cone, flame = flame, shimmer = shimmer, smoke = smoke, wisp = wisp, halo = halo, embers = embers }
end

-- A jet's core beam as vapour (pale, widening from the nozzle) or as a fire item's flame core.
local function coreLook(core: Beam, fire: boolean, scale: number?)
	local k = scale or 1
	if fire then
		core.Width0, core.Width1 = 0.6 * k, 0.18 * k
		core.LightEmission, core.LightInfluence = 1, 0
		core.Transparency = NumberSequence.new({ kp(0, 0), kp(0.55, 0.15), kp(1, 0.9) })
	else
		core.Width0, core.Width1 = 0.42 * k, 0.85 * k
		core.LightEmission, core.LightInfluence = 0.9, 0.1
		core.Transparency = NumberSequence.new({ kp(0, 0.05), kp(0.5, 0.35), kp(1, 1) })
	end
end

-- The ground under a flying car: a big rolling cloud where the columns land, debris on soft
-- ground, a cool glow on the floor. The emitter sits on an invisible disc part (local only).
local CLOUD_SIZE = NumberSequence.new({ kp(0, 3), kp(0.4, 6.5), kp(1, 10) })
local function scaledSeq(seq: NumberSequence, k: number): NumberSequence
	local out = {}
	for i, p in seq.Keypoints do
		out[i] = NumberSequenceKeypoint.new(p.Time, p.Value * k, p.Envelope * k)
	end
	return NumberSequence.new(out)
end

local function buildGround(made: { Instance })
	local pad = Instance.new("Part")
	pad.Name = "FxFlyCloud"
	pad.Anchored = true
	pad.CanCollide = false
	pad.CanQuery = false
	pad.CanTouch = false
	pad.CastShadow = false
	pad.Transparency = 1
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	pad.Size = Vector3.new(CarFeelConfig.Fly.CloudSize, 0.2, CarFeelConfig.Fly.CloudSize)
	pad.CFrame = CFrame.new(0, -5e4, 0)
	pad.Parent = workspace.CurrentCamera
	table.insert(made, pad)
	local cloud = emitter(pad, {
		Name = "Cloud", Texture = SMOKE, EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Disc,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Lifetime = NumberRange.new(2.4, 4), Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(80, 80),
		Size = CLOUD_SIZE,
		Transparency = NumberSequence.new({ kp(0, 0.3), kp(0.5, 0.5), kp(1, 1) }),
		Color = ColorSequence.new(Color3.fromRGB(226, 228, 232)), LightInfluence = 1, LightEmission = 0, Drag = 1.0,
		Acceleration = Vector3.new(0, 2.5, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
	})
	local at = Instance.new("Attachment")
	at.Name = "FxFlyGround"
	at.Parent = pad
	local bits = emitter(at, {
		Name = "Bits", Texture = CLOD, EmissionDirection = Enum.NormalId.Top, Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(70, 70), Size = NumberSequence.new(0.28, 0.1),
		Transparency = NumberSequence.new({ kp(0, 0.05), kp(1, 1) }), LightInfluence = 1, Acceleration = Vector3.new(0, -50, 0),
	})
	local light = Instance.new("PointLight")
	light.Name = "FlyGlow"
	light.Range = 14
	light.Brightness = 0
	light.Color = Color3.fromRGB(170, 200, 255)
	light.Shadows = false
	light.Parent = at
	return { pad = pad, at = at, dust = cloud, bits = bits, light = light, surface = "", k = 1 }
end

-- the underside lit by the jets while flying, in the jet colour (applyPalette / flowJets)
local function buildUnderGlow(root: BasePart, made: { Instance })
	local at = Instance.new("Attachment")
	at.Name = "FxUnderGlow"
	at.Position = Vector3.new(0, -0.35, 0)
	at.Parent = root
	table.insert(made, at)
	local l = Instance.new("PointLight")
	l.Name = "UnderGlow"
	l.Color = CarFeelConfig.Fly.UnderGlow
	l.Range = CarFeelConfig.Fly.UnderGlowRange
	l.Brightness = 0
	l.Shadows = false
	l.Parent = at
	return l
end

---------------------------------------------------------------------------------------------
-- Per car
---------------------------------------------------------------------------------------------
local function destroy(r)
	for _, i in r.made do
		i:Destroy()
	end
	r.made = {}
	r.flames, r.boosts, r.flies, r.ground, r.light, r.underGlow, r.jetLight = {}, {}, {}, nil, nil, nil, nil
	r.sides, r.prevHeading, r.yawS = nil, nil, 0
	r.visual = nil
	r.jetKey = nil
end

-- Jet smoke takes the jet colour too (2026-10-24, user: "for smoke the jets are the color but the
-- smoke isnt"): the BOOST trail and the FLY / side-jet smoke are their plain grey-white lerped
-- SMOKE_TINT of the way toward the jet colour, still lit by the world (LightInfluence kept), so
-- it reads as coloured smoke, not glow. Ice (the default item) keeps the plain smoke exactly; the
-- ground cloud keeps its surface colour.
local SMOKE_TINT = 0.5
-- The BOOST smoke is vivid (user 2026-10-27: "its not vibrant at all. make it vibrant"): BOOST_TINT
-- of the way to the boost colour (the palette's boostLight: Ice's icy blue, the item's shade, fire's
-- orange; Aurora flowing), Ice included.
local BOOST_TINT = 0.8
local function tintSeq(base: ColorSequence, c: Color3?, k: number?): ColorSequence
	if not c then
		return base
	end
	local out = {}
	for i, kp in base.Keypoints do
		out[i] = ColorSequenceKeypoint.new(kp.Time, kp.Value:Lerp(c, k or SMOKE_TINT))
	end
	return ColorSequence.new(out)
end
local function tintSmoke(r, c: Color3?, boostC: Color3?)
	for _, b in r.boosts do
		b.trailBase = b.trailBase or b.trail.Color
		b.trail.Color = tintSeq(b.trailBase, boostC, BOOST_TINT)
		b.vaporBase = b.vaporBase or b.vapor.Color
		b.vapor.Color = tintSeq(b.vaporBase, boostC, BOOST_TINT)
	end
	local function jet(f)
		f.smokeBase = f.smokeBase or f.smoke.Color
		f.smoke.Color = tintSeq(f.smokeBase, c)
		f.wisp.Color = tintSeq(f.smokeBase, c)
	end
	for _, f in r.flies do
		jet(f)
	end
	for _, sj in r.sides or {} do
		jet(sj.jet)
	end
end

-- Tint every jet piece of a car with a palette (paletteFor): boost core / flame,
-- the fly and side jets' flame beams and fire, the jet lights, and the jet smoke (p.smoke).
local function applyPalette(r, p)
	r.pal = p
	tintSmoke(r, p.smoke, p.boostLight)
	local fire = r.fire == true
	for _, b in r.boosts do
		-- the afterburner, every item (the BOOST hybrid, buildBoost)
		b.core.Color, b.mouth.Color = p.boostCore, p.boostCore
		b.jet.Color, b.body.Color = p.boostPlume, p.boostBody
		b.halo.Color = p.halo
		b.embers.Color = p.ember
		b.sparkle.Color = ColorSequence.new(p.tint:Lerp(Color3.new(1, 1, 1), 0.4))
	end
	local function jet(f)
		coreLook(f.core, fire)
		f.core.Color = if fire then p.flyFlame else p.vaporCore
		f.cone.Color = p.cone
		f.flame.Color = p.flyFlame
		f.halo.Color = p.halo
		f.embers.Color = p.ember
	end
	for _, f in r.flies do
		jet(f)
	end
	for _, sj in r.sides or {} do
		jet(sj.jet)
		if sj.jet.light then
			sj.jet.light.Color = p.sideLight
		end
	end
	if r.ground then
		r.ground.light.Color = p.glow
	end
	if r.jetLight then
		r.jetLight.Color = p.jetLight
	end
	if r.underGlow then
		r.underGlow.Color = p.underGlow
	end
end

-- The JETS item's tier (CosmeticTiers.Jets): widths, halo strength, ember / sparkle rates.
local function haloSeq(t0: number): NumberSequence
	return NumberSequence.new({ kp(0, t0), kp(0.6, t0 + (1 - t0) * 0.55), kp(1, 1) })
end
local function applyTier(r, item: any)
	local J = CosmeticTiers.Jets
	local st = CosmeticTiers.style(item)
	local jt = J[math.clamp(st.level, 1, 4)]
	r.js, r.jt = st, jt
	r.emberRate = jt.embers or (if st.exclusive then J.exclusiveEmbers else 0)
	r.sparkleRate = if st.sparkle then (jt.sparkle or 6) else 0
	local w = jt.width
	for _, b in r.boosts do
		b.jet.Size, b.body.Size = scaledSeq(BOOST_JET_SIZE, w), scaledSeq(BOOST_BODY_SIZE, w)
		if jt.halo then
			b.halo.Transparency = haloSeq(jt.halo)
		end
	end
	for _, f in r.flies do
		if jt.halo then
			f.halo.Transparency = haloSeq(jt.halo)
		end
	end
	r.boostOn = nil -- re-applies the enabled states next frame
	r.flowNext, r.flowColor = 0, nil
end

-- Flowing jets (Aurora): the palette runs through every flame, halo, ember and light (FlowRate).
local function flowJets(r, now: number)
	local st = r.js
	local base = r.flowBase or Color3.new(1, 1, 1)
	local c = CosmeticTiers.colorAt(st.flow, base, now)
	r.flowColor = c
	local core = CosmeticTiers.flowSequence(st.flow, base, now, 0.7, 4)
	local body = CosmeticTiers.flowSequence(st.flow, base, now, nil, 4)
	local ember = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.5), c)
	for _, b in r.boosts do
		b.core.Color, b.mouth.Color, b.jet.Color, b.body.Color, b.halo.Color = core, core, body, body, body
		b.embers.Color = ember
		b.sparkle.Color = ColorSequence.new(c:Lerp(Color3.new(1, 1, 1), 0.4))
	end
	for _, f in r.flies do
		f.core.Color, f.flame.Color = core, core
		f.cone.Color, f.halo.Color = body, body
		f.embers.Color = ember
	end
	tintSmoke(r, c, c) -- the smoke flows with the palette too
	if r.jetLight then
		r.jetLight.Color = c
	end
	if r.underGlow then
		r.underGlow.Color = c
	end
	if r.ground then
		r.ground.light.Color = c
	end
end

local function build(r, visual: Model)
	destroy(r)
	r.visual = visual
	local made = r.made
	for _, a in findAnchors(visual, "Exhaust") do
		table.insert(r.flames, buildFlame(a, made))
	end
	local tint = Color3.fromRGB(130, 190, 255) -- afterburner blue
	for _, a in findAnchors(visual, "Thruster") do
		table.insert(r.boosts, buildBoost(a, made, tint))
	end
	local root = visual.PrimaryPart
	if root then
		local ok, offsets = pcall(Visuals.nozzleOffsets, visual)
		for _, off in (if ok and offsets then offsets else {}) do
			table.insert(r.flies, buildFly(root, off, made))
		end
		-- side thrusters at the front corners (user's photos), firing EXACTLY sideways and level
		-- (user 10-21: "need to be perfectly left and right not slanted"): a short blue flame
		-- feeding a tight, straight, horizontal plain-smoke jet ("more of a jet ... focused")
		local S = CarFeelConfig.Fly.Side
		-- (2026-11-21) where they sit is the body's (its BodyKits row's sideJets: the right one; false = none, nil = Fly.Side's)
		local at = BodyKits.get(visual:GetAttribute("Body")).sideJets
		if S and at ~= false then
			at = at or Vector3.new(S.X, S.Y, S.Z)
			r.sides = {}
			for _, right in { true, false } do
				local sgn = if right then 1 else -1
				local pos = Vector3.new(sgn * at.X, at.Y, at.Z)
				local dir = Vector3.new(sgn, 0, 0)
				local jet = buildFly(root, CFrame.lookAt(pos, pos + dir), made)
				-- the video's sideways jets: a far-reaching stream packed with small smoke (sideStream)
				for k, v in sideStream(S) do
					(jet.smoke :: any)[k] = v
				end
				for k, v in sideSmoke(S) do
					(jet.wisp :: any)[k] = v
				end
				-- the jet's own light on its plume (world light, not a glow on the smoke)
				local sl = Instance.new("PointLight")
				sl.Name = "SideJetLight"
				sl.Color = Color3.fromRGB(205, 222, 255)
				sl.Range = 12
				sl.Brightness = 0
				sl.Shadows = false
				sl.Parent = jet.tip
				jet.light = sl
				jet.cone.Width0 = 0.45
				table.insert(r.sides, { jet = jet, right = right, k = 0, on = false, seed = if right then 7.3 else 9.1 })
			end
		end
		r.ground = buildGround(made)
		r.underGlow = buildUnderGlow(root, made)
		-- the jets' own light under the car: lights the plain smoke plumes at night the natural
		-- way (the smoke itself is not self-lit)
		local ja = Instance.new("Attachment")
		ja.Name = "FxFlyJetLight"
		ja.Position = Vector3.new(0, -2.2, 0)
		ja.Parent = root
		table.insert(made, ja)
		local jl = Instance.new("PointLight")
		jl.Name = "FlyJetLight"
		jl.Color = Color3.fromRGB(190, 212, 255)
		jl.Range = 22
		jl.Brightness = 0
		jl.Shadows = false
		jl.Parent = ja
		r.jetLight = jl
	end
	stats.anchors, stats.boosts, stats.flies = #r.flames, #r.boosts, #r.flies
	-- one light per car for pops (warm) and boost (cool)
	local holder: Instance? = r.flames[1] and r.flames[1].at
	if not holder and root then
		holder = Instance.new("Attachment")
		holder.Name = "FxLightHolder"
		holder.Parent = root
		table.insert(made, holder)
	end
	if holder then
		local l = Instance.new("PointLight")
		l.Name = "FxExhaustLight"
		l.Range = EX.LightRange
		l.Brightness = 0
		l.Shadows = false
		l.Color = EX.Light
		l.Parent = holder
		r.light = l
		table.insert(made, l)
	end
end

local function recFor(car: Model)
	local r = recs[car]
	if r then
		return r
	end
	r = { car = car, made = {}, flames = {}, boosts = {}, flies = {}, visual = nil, flashUntil = 0, boostOn = false, flyOn = false, queue = {} }
	recs[car] = r
	return r
end

-- A burst of n pops on every exhaust anchor.
local function burst(r, n: number, power: number, flames: number)
	if #r.flames == 0 then
		return
	end
	stats.bursts += 1
	local prof = CarFeelConfig.engineOf(r.car)
	local now = os.clock()
	for i = 0, n - 1 do
		table.insert(r.queue, { at = now + i * (EX.BurstGap + rng:NextNumber(0, 0.04)), power = power * rng:NextNumber(0.7, 1), flames = flames, pop = prof.pop })
	end
end

local function firePop(r, q, near: boolean)
	stats.pops += 1
	-- Every pipe makes its own pop (user 2026-10-27: "have some more variation between each of the
	-- 4"): it starts up to Exhaust.Stagger s after the others, reaches further or shorter, is bigger
	-- or smaller, more tongue or more fireball (mix), rises more or less and curls off to one side,
	-- streams for longer or shorter, and on the smaller pops now and then doesn't fire (Exhaust.Skip
	-- x (1 - power); one always does). The stream starts and stops in step.
	local reach = q.flames * (0.55 + 0.45 * q.power)
	local S = EX.FlameSpeed
	local share = (if near then 1 else EX.FarShare) * FK
	local now = os.clock()
	local fired = 0
	for i, f in r.flames do
		local last = i == #r.flames and fired == 0
		if not last and rng:NextNumber() < EX.Skip * (1 - q.power) then
			continue
		end
		fired += 1
		local k = reach * rng:NextNumber(0.55, 1.35)
		local size = rng:NextNumber(0.65, 1.35)
		local mix = rng:NextNumber(0.8, 1.6) -- (more tongue than fireball: "more flame shaped")
		-- it rises by its own amount and curls off to one side (across the car)
		local up = f.at.WorldCFrame.YVector
		local side = f.at.WorldCFrame.ZVector * rng:NextNumber(-1, 1)
		f.jet.Speed = NumberRange.new(S[1] * k, S[2] * k)
		f.body.Speed = NumberRange.new(S[1] * 0.4 * k, S[2] * 0.7 * k)
		f.jet.Size = scaledSeq(FLAME_JET_SIZE, size)
		f.body.Size = scaledSeq(FLAME_BODY_SIZE, size)
		f.jet.Acceleration = up * rng:NextNumber(8, 36) + side * 16
		f.body.Acceleration = up * rng:NextNumber(6, 24) + side * 10
		f.jetRate = EX.FlameJetRate * share * mix
		f.bodyRate = EX.FlameBodyRate * share * (2 - mix)
		f.startAt = now + rng:NextNumber(0, EX.Stagger)
		f.streamUntil = f.startAt + EX.FlameTime * rng:NextNumber(0.6, 1.3)
		if near then
			f.smoke:Emit(1)
		end
		stats.flames += 1
	end
	r.flashUntil = os.clock() + EX.FlashTime
	if r.light then
		r.light.Color = EX.Light
		r.light.Brightness = EX.LightBrightness * (0.6 + 0.4 * q.power)
	end
	local anchor = r.flames[rng:NextInteger(1, #r.flames)]
	if q.pop and anchor then
		local s = Instance.new("Sound")
		s.SoundId = q.pop
		s.Volume = 0.55 + 0.5 * q.power
		s.PlaybackSpeed = rng:NextNumber(0.85, 1.2)
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 10
		s.RollOffMaxDistance = 260
		s.Parent = anchor.at
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		task.delay(2, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
end

local function onEvent(car: Model, kind: string, power: number, own: boolean)
	stats.events += 1
	local r = recs[car]
	if not r or not r.visual then
		return
	end
	local prof = CarFeelConfig.engineOf(car)
	local mode = CarFeelConfig.Feel
	if own and kind == "Upshift" and Shake then
		Shake.kick(CarFeelConfig.Shake.ShiftKick * (mode.Shake or 1) * (prof.Stutter or 1) * (0.5 + 0.5 * power))
	elseif own and kind == "Limiter" and Shake then
		Shake.kick(CarFeelConfig.Shake.LimiterKick * (mode.Stutter or 1) * (prof.Stutter or 1))
	end
	local spec = EX[kind]
	if not spec or not EX.Enabled then -- (the pops are switched off: Exhaust.Enabled)
		return
	end
	-- the limiter can cut many times a second: pop on at most one cut per LimiterGap
	if kind == "Limiter" then
		local now = os.clock()
		if now - (r.limiterPopAt or -math.huge) < (EX.LimiterGap or 0.25) then
			return
		end
		r.limiterPopAt = now
	end
	local popsK = (prof.Pops or 1) * (mode.Pops or 1)
	if popsK <= 0 then
		return
	end
	-- pops need some revs (EX.MinRpm share per event; a throttle blip at idle always may)
	if power < (EX.MinRpm[kind] or 0.4) then
		return
	end
	-- never spam: one burst per BurstGapMin s per car, whatever the event
	local now = os.clock()
	if now - (r.lastBurstAt or -math.huge) < EX.BurstGapMin then
		return
	end
	if rng:NextNumber() > math.min(spec[2] * popsK, 1) then
		return
	end
	r.lastBurstAt = now
	local n = math.max(1, math.floor(spec[1] * math.min(popsK, 1.8) + rng:NextNumber(0, 0.99)))
	burst(r, n, power, (prof.Flames or 1) * math.min(mode.Pops or 1, 1.5))
end

local function step(dt: number)
	local cam = workspace.CurrentCamera
	local cars = workspace:FindFirstChild("Cars")
	if not cam or not cars or not CarVisual then
		return
	end
	local now = os.clock()
	FK = tonumber(player:GetAttribute("SettingParticles")) or 1
	PK = PHONE_K * FK
	local camPos = cam.CFrame.Position
	local ownState = DriveController and DriveController.state()
	local n = 0
	for car, r in recs do
		if not car.Parent or (r.display and (display == nil or display.model ~= car)) then
			destroy(r)
			recs[car] = nil
		end
	end
	local list = cars:GetChildren()
	if display and display.model.Parent then
		table.insert(list, display.model)
	end
	for _, car in list do
		-- the garage turntable's car (display): always flying, never boosting, turning over or
		-- firing its side jets (the turntable's swing is no turn)
		local shown = display ~= nil and car == display.model
		if not shown and (not car:IsA("Model") or car:GetAttribute("AChassis") ~= true or car:GetAttribute("Police") == true) then
			continue
		end
		local ch = car.PrimaryPart
		if not ch then
			continue
		end
		local dist = (ch.Position - camPos).Magnitude
		local r = recs[car]
		if dist > EX.MaxDistance then
			if r and r.visual then
				destroy(r)
			end
			continue
		end
		r = recFor(car)
		r.display = shown
		local visual = if shown then car else CarVisual.visualOf(car)
		if visual ~= r.visual then
			if visual and visual.Parent then
				build(r, visual)
			else
				destroy(r)
				continue
			end
		end
		n += 1
		-- jet colour: the equipped JETS item (car attribute BoostColor), followed live; `fire`
		-- items burn in their own fire palette (firePalette)
		local jetId = if shown and display then display.jet else car:GetAttribute("BoostColor")
		local jetColor = itemColor(jetId)
		local jitem = jetItem(jetId)
		local fire = (jitem or {}).fire == true
		local jetKey = tostring(jitem and jitem.id) .. ":" .. jetColor:ToHex() .. (if fire then ":fire" else "")
		if jetKey ~= r.jetKey then
			r.jetKey = jetKey
			r.fire = fire -- (fire items keep their flames; every other jet is vapour)
			applyPalette(r, if fire then firePalette(jitem) else paletteFor(jetColor))
			applyTier(r, jitem)
			r.flowBase = jetColor
		end
		local isFire = r.fire == true
		local jt = r.jt or CosmeticTiers.Jets[1]
		local lite = CosmeticTiers.lite(PK)
		local near = dist < NEAR
		local own = not shown and car:GetAttribute("Owner") == player.UserId
		-- every light this controller hangs on a car (they reach through the body: no shadows) stays off
		-- while the camera is in that car's cabin, so first person never sees the cabin tinted by them
		-- (user 2026-10-27: "when in first person dont make the underglow ... affect highlight colors",
		-- then "the flames and boost still cause lighting changes in first person"); any car, since a
		-- passenger's first person sits in someone else's (2026-10-27)
		local inside = not shown and Visuals.cameraInside(visual)
		-- a `pops` body's pretend up-shifts (EX.PopShifts): the forward speed rising through a shift point with the gas down fires the
		-- up-shift's burst (its pop count and flames as onEvent's, every time); the point re-arms PopRearm under it
		if not shown and BodyKits.get(visual:GetAttribute("Body")).pops then
			local top = car:GetAttribute("TopSpeed") or math.huge
			local k = ch.AssemblyLinearVelocity:Dot(visual:GetPivot().LookVector) / top
			local gas = if own and ownState then (ownState.pedal or 0) > 0.25 else car:GetAttribute("EngineLoad") == 1
			r.popArmed = r.popArmed or {}
			for i, at in EX.PopShifts do
				if k < at - EX.PopRearm then
					r.popArmed[i] = true
				elseif k >= at and r.popArmed[i] then
					r.popArmed[i] = false
					if gas then
						local prof, popsK = CarFeelConfig.engineOf(car), CarFeelConfig.Feel.Pops or 1
						popsK *= prof.Pops or 1
						burst(r, math.max(1, math.floor(EX.Upshift[1] * math.min(popsK, 1.8) + rng:NextNumber(0, 0.99))), 1,
							(prof.Flames or 1) * math.min(CarFeelConfig.Feel.Pops or 1, 1.5))
					end
				end
			end
		end
		-- queued pops
		if #r.queue > 0 then
			local keep = {}
			for _, q in r.queue do
				if now >= q.at then
					firePop(r, q, near)
				else
					table.insert(keep, q)
				end
			end
			r.queue = keep
		end
		-- a pipe's pop (firePop): its stream starts at startAt (the mouth lights) and stops at streamUntil
		for _, f in r.flames do
			if f.startAt and now >= f.startAt then
				f.startAt = nil
				f.jet.Rate, f.body.Rate = f.jetRate, f.bodyRate
				f.mouth:Emit(1)
			end
			if f.streamUntil and not f.startAt and now >= f.streamUntil then
				f.streamUntil = nil
				f.jet.Rate, f.body.Rate = 0, 0
			end
		end
		local boostOn = if shown then false elseif own and ownState then ownState.boostActive == true else car:GetAttribute("BoostActive") == true
		local flyOn = if shown then true elseif own and ownState then ownState.flying == true else car:GetAttribute("Flying") == true
		-- the ground under the car (FLY's cloud and height scaling, BOOST's vapour in the air)
		local FLY = CarFeelConfig.Fly
		local g = r.ground
		local h, res = math.huge, nil
		if (flyOn or boostOn) and g then
			groundParams.FilterDescendantsInstances = if shown then { cars, cam, car } else { cars, cam }
			res = workspace:Raycast(ch.Position, Vector3.new(0, -FLY.Reach, 0), groundParams)
			h = if res then res.Distance else math.huge
		end
		-- BOOST (the hybrid, buildBoost): the afterburner out of each thruster (flame tongues, core,
		-- mouth glow; fire items burn red), its smoke trail and the straight smoke stream
		if boostOn ~= r.boostOn then
			if boostOn and r.boostOn == false then
				-- it lights: a burst of tongues and a brighter light (BOOST_FLARE)
				r.boostAt = now
				for _, b in r.boosts do
					b.jet:Emit(math.max(1, math.floor(BOOST_FLARE_N * FK + 0.5)))
					b.body:Emit(math.max(1, math.floor(BOOST_FLARE_N * 0.5 * FK + 0.5)))
				end
			end
			r.boostOn = boostOn
			for _, b in r.boosts do
				b.shimmer.Rate = if boostOn and near then 26 * PK else 0
			end
		end
		local emberOn = boostOn and near and not lite
		local bk = (if near then 1 else CarFeelConfig.Fly.FarShare) * PK
		-- the vapour: as the car gets airborne while boosting (or BOOST starts in the air) it bursts
		-- out faster and denser first (BoostBurst), easing back over BoostBurstTime
		local airborne = boostOn and h > VP.BoostAir
		local ak0 = r.boostAirK or 0
		local ak = math.clamp(ak0 + (if airborne then 1 else -4) * VP.BoostAirRate * dt, 0, 1)
		r.boostAirK = ak
		if ak > 0 and ak0 <= 0 then
			r.boostBurstAt = now
		end
		local bu = math.clamp((now - (r.boostBurstAt or -math.huge)) / VP.BoostBurstTime, 0, 1)
		local burst = 1 + (VP.BoostBurst - 1) * (1 - bu) * (1 - bu)
		if math.abs(burst - (r.boostBurstK or 1)) > 0.03 or (burst == 1 and r.boostBurstK ~= 1) then
			r.boostBurstK = burst
			for _, b in r.boosts do
				b.vapor.Speed = NumberRange.new(BOOST_SMOKE_SPEED * 0.94 * burst, BOOST_SMOKE_SPEED * 1.06 * burst)
			end
		end
		-- emission rates, written only when they change (the flame at FK: phones keep all of it)
		local haloOn = boostOn and jt.halo ~= nil
		local fk = (if near then 1 else CarFeelConfig.Fly.FarShare) * FK
		for _, b in r.boosts do
			setRate(b, "trail", b.trail, if boostOn then (if flyOn then 18 else 12) * (if near then 1 else 0.4) * PK else 0)
			setRate(b, "vapor", b.vapor, if boostOn then VP.Rate * 0.5 * bk * burst else 0)
			setRate(b, "jet", b.jet, if boostOn then BOOST_RATE.jet * fk else 0)
			setRate(b, "body", b.body, if boostOn then BOOST_RATE.body * fk else 0)
			setRate(b, "core", b.core, if boostOn then BOOST_RATE.core * fk else 0)
			setRate(b, "mouth", b.mouth, if boostOn then BOOST_RATE.mouth * fk else 0)
			setRate(b, "halo", b.halo, if haloOn then BOOST_RATE.halo * fk else 0)
			setRate(b, "embers", b.embers, if emberOn then (r.emberRate or 0) * PK else 0)
			setRate(b, "sparkle", b.sparkle, if emberOn then (r.sparkleRate or 0) * PK else 0)
		end
		local flowing = r.js and r.js.flow ~= nil and (boostOn or flyOn) and dist < CosmeticTiers.Anim.Range
		if flowing and now >= (r.flowNext or 0) then
			r.flowNext = now + CosmeticTiers.Jets.FlowRate
			flowJets(r, now)
		end
		-- downward thrust: flame, smoke column, ground cloud, scaled by the hover height
		r.flyOn = flyOn
		local low = if h < math.huge then math.clamp(1 - h / FLY.Reach, 0.15, 1) else 0.15
		local flameLen = if h < math.huge then math.clamp(h / 2.8, FLY.FlameMin, FLY.FlameMax) else FLY.FlameMax * 0.7
		-- the vapour's life: VP.Life, cut to the time it takes to slow-travel to the ground when that
		-- is nearer (Speed / Drag studs at most), so the stream never pours through it
		local vaporLife = VP.Life
		do
			local reach = h * VP.Drag / VP.Speed
			if reach < 1 then
				vaporLife = math.clamp(-math.log(1 - reach) / VP.Drag, 0.12, VP.Life)
			end
		end
		local lod = if near then 1 else FLY.FarShare
		-- FLIP jets: the turn rate about the car's pitch / roll axes, from its CFrame frame to frame
		-- (own car: only while it is flipping), and per nozzle how much its push (up, at its corner)
		-- drives that turn: lever (r x up) . turn axis
		local FL = FLY.Flip
		local flipK, overDir = 0, nil
		do
			local rot = ch.CFrame.Rotation
			local w = Vector3.zero
			if r.prevRot and dt > 0 then
				local ax, an = (rot * r.prevRot:Inverse()):ToAxisAngle()
				if an == an and ax == ax then
					w = ax * (an / dt)
				end
			end
			r.prevRot = rot
			r.wS = (r.wS or Vector3.zero):Lerp(w, math.clamp(dt * 20, 0, 1))
			local wl = ch.CFrame:VectorToObjectSpace(r.wS)
			local over = Vector3.new(wl.X, 0, wl.Z)
			local mag = over.Magnitude
			local minW = if own then FL.SpinMin else FL.SpinMinRemote
			local gate = if shown then false elseif own and ownState then ownState.flipping == true else true
			if gate and mag > minW then
				flipK = math.clamp((mag - minW) / (FL.SpinFull - minW), 0, 1)
				overDir = over / mag
			end
		end
		local starting = flipK > 0.3 and not r.flipFired
		if flipK > 0.3 then
			r.flipFired = true
		elseif flipK < 0.05 then
			r.flipFired = false
		end
		for _, f in r.flies do
			local target = 0
			if overDir then
				local p = f.base.Position
				local lever = Vector3.new(-p.Z, 0, p.X)
				if lever.Magnitude > 1e-3 then
					target = flipK * math.clamp(lever.Unit:Dot(overDir), 0, 1)
				end
			end
			local cur = f.flipK or 0
			f.flipK = cur + (target - cur) * math.clamp(dt * (if target > cur then FL.EaseIn else FL.EaseOut), 0, 1)
			if starting and target > 0.3 then
				-- the ignition: a burst of vapour (fire items: fire too) from each nozzle that fires
				if isFire then
					f.flame:Emit(math.max(1, math.floor(FL.BurstFlame * PK + 0.5)))
				end
				f.smoke:Emit(math.max(1, math.floor(FL.BurstSmoke * PK * lod + 0.5)))
				f.flipK = math.max(f.flipK, target)
			end
		end
		if starting and dist < FL.SoundRange and r.flies[1] then
			local s = Instance.new("Sound")
			s.SoundId = FL.Sound
			s.Volume = FL.SoundVolume
			s.PlaybackSpeed = FL.SoundSpeed * rng:NextNumber(0.94, 1.06)
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = 10
			s.RollOffMaxDistance = FL.SoundRange
			s.Parent = r.flies[1].at
			s:Play()
			s.Ended:Once(function()
				s:Destroy()
			end)
			task.delay(3, function()
				if s.Parent then
					s:Destroy()
				end
			end)
		end
		for i, f in r.flies do
			-- each nozzle burns for the hover (FLY) or the flip, whichever is stronger
			local fk = f.flipK or 0
			local flipping = fk > 0.04
			local on = flyOn or flipping
			f.core.Enabled = on
			f.cone.Enabled = on and isFire
			f.halo.Enabled = on and jt.halo ~= nil
			if on then
				local fl = 0.88 + 0.18 * jt.flicker * math.noise(now * 23, i * 1.9)
				local wk = 1 + 0.35 * fk -- a flip burns wider
				if isFire then
					local len = if flyOn then flameLen else 0
					if flipping then
						len = math.max(len, FL.Length * (0.45 + 0.55 * fk))
					end
					f.tip.CFrame = f.base * CFrame.new(len * fl, 0, 0)
					f.core.Width0 = (0.52 + 0.12 * fl) * jt.width * wk
					f.cone.Width1 = (0.22 + 0.12 * fl) * jt.width * wk
					f.flame.Rate = (if near then math.max(if flyOn then FLY.FlameRate else 0, FL.FlameRate * fk) else 0) * PK
				else
					-- vapour: a short dense core (longer in a flip), widening out of the nozzle
					f.tip.CFrame = f.base * CFrame.new(VP.CoreLength * (1 + 0.6 * fk) * fl, 0, 0)
					f.core.Width0, f.core.Width1 = 0.42 * jt.width * wk, 0.85 * jt.width * wk
					f.flame.Rate = 0
				end
				f.halo.Width0 = 1.3 * jt.width * fl * wk
				f.shimmer.Rate = (if near and flyOn then 12 else 0) * PK
				-- the stream and its wisps, at the hover's or the flip's strength, whichever is more
				local vk = math.max(if flyOn then 1 else 0, fk) * lod * PK
				local life = if flyOn then vaporLife else VP.Life
				f.smoke.Rate = VP.Rate * vk
				f.wisp.Rate = VP.WispRate * vk
				f.smoke.Lifetime = NumberRange.new(life * 0.85, life * 1.15)
				f.wisp.Lifetime = NumberRange.new(life * 0.9, life * 1.3)
				-- four nozzles share the ember budget (0.6 each)
				f.embers.Rate = if near and not lite then (r.emberRate or 0) * 0.6 * PK else 0
			else
				f.flame.Rate, f.shimmer.Rate, f.smoke.Rate, f.wisp.Rate, f.embers.Rate = 0, 0, 0, 0, 0
			end
		end
		r.flipK = flipK
		-- side thrusters: turning left (heading angle rising) fires the RIGHT jet, turning right
		-- the LEFT one. My own car: from the steer input itself, so they come and go with the key /
		-- stick (2026-10-27, user: "the side jets seem to come out delayed ... the timing of when they
		-- appear": the heading change only builds up once the car has turned and lingers after);
		-- other cars: from their heading change (no input is replicated)
		do
			local look = ch.CFrame.LookVector
			local heading = math.atan2(-look.X, -look.Z)
			local yaw = 0
			if r.prevHeading and dt > 0 then
				local dh = heading - r.prevHeading
				if dh > math.pi then
					dh -= 2 * math.pi
				elseif dh < -math.pi then
					dh += 2 * math.pi
				end
				yaw = dh / dt
			end
			r.prevHeading = heading
			r.yawS = (r.yawS or 0) + (yaw - (r.yawS or 0)) * math.clamp(dt * 10, 0, 1)
			local S = FLY.Side
			if r.sides and S then
				local want, left = 0, r.yawS > 0
				if flyOn and not shown then
					local steer = if own and ownState then tonumber(ownState.steer) else nil
					if steer then
						want = math.clamp((math.abs(steer) - S.SteerMin) / (S.SteerFull - S.SteerMin), 0, 1)
						left = steer < 0
					else
						want = math.clamp((math.abs(r.yawS) - S.YawMin) / (S.YawFull - S.YawMin), 0, 1)
					end
				end
				for _, sj in r.sides do
					local target = if left == sj.right then want else 0
					sj.k += (target - sj.k) * math.clamp(dt * (if target > sj.k then S.EaseIn else S.EaseOut), 0, 1)
					local on = sj.k > 0.04
					local f = sj.jet
					if on and not sj.on and (S.Puff or 0) > 0 then
						f.smoke:Emit(math.max(1, math.floor(S.Puff * PK * lod + 0.5))) -- a short puff as it lights
					end
					sj.on = on
					f.core.Enabled = on
					f.cone.Enabled = on and isFire
					if on then
						local fl = 0.88 + 0.18 * math.noise(now * 23, sj.seed)
						if isFire then
							f.tip.CFrame = f.base * CFrame.new(S.Length * (0.35 + 0.65 * sj.k) * fl, 0, 0)
							f.core.Width0 = (0.34 + 0.18 * sj.k) * fl
							f.cone.Width1 = 0.15 + 0.1 * fl
							f.flame.Rate = (if near then S.FlameRate * sj.k else 0) * PK
						else
							f.tip.CFrame = f.base * CFrame.new(S.CoreLength * (0.35 + 0.65 * sj.k) * fl, 0, 0)
							f.core.Width0, f.core.Width1 = 0.42 * S.Scale * (0.6 + 0.4 * sj.k), 0.85 * S.Scale * (0.6 + 0.4 * sj.k)
							f.flame.Rate = 0
						end
						f.shimmer.Rate = 0
						f.smoke.Rate = VP.Rate * S.Rate * sj.k * lod * PK
						f.wisp.Rate = VP.WispRate * S.SmokeRate * sj.k * lod * PK
						if f.light then
							f.light.Brightness = if inside then 0 else 1.8 * sj.k
						end
					else
						f.flame.Rate, f.shimmer.Rate, f.smoke.Rate, f.wisp.Rate = 0, 0, 0, 0
						if f.light then
							f.light.Brightness = 0
						end
					end
				end
			end
		end
		if g then
			local rate, bits, glow = 0, 0, 0
			if flyOn and res then
				g.pad.CFrame = CFrame.new(res.Position + Vector3.new(0, 0.3, 0)) * (ch.CFrame - ch.CFrame.Position)
				local key = CarFeelConfig.surfaceOf(res)
				if key ~= g.surface then
					g.surface = key
					local surf = CarFeelConfig.Surfaces[key] or CarFeelConfig.Surfaces.road
					local col = Color3.fromRGB(236, 238, 242) -- white steam on road / water / metal
					if key == "dirt" or key == "sand" then
						col = surf.Smoke or Color3.fromRGB(210, 188, 150) -- dusty tan
					elseif key == "grass" then
						col = Color3.fromRGB(196, 202, 186) -- green-grey with the bits
					end
					g.dust.Color = ColorSequence.new(col)
					g.bits.Color = ColorSequence.new(if surf.Debris then surf.Debris[1] else (surf.MarkColor or col))
					g.bits.Texture = if key == "grass" then GRASS elseif key == "water" then SPRAY else CLOD
				end
				-- puffs sized to the hover height: a low hover makes a low cloud, not a wall
				local k = math.clamp(h / FLY.CloudHeightRef, 0.5, 1.25)
				if math.abs(k - g.k) > 0.08 then
					g.k = k
					g.dust.Size = scaledSeq(CLOUD_SIZE, k)
				end
				rate = FLY.CloudRate * low * lod * PK
				bits = if g.surface == "grass" or g.surface == "dirt" or g.surface == "sand" or g.surface == "water" then 40 * PK * low else 0
				glow = 1.6 * low * jt.light
			else
				g.pad.CFrame = CFrame.new(0, -5e4, 0)
			end
			g.dust.Rate = rate
			g.bits.Rate = bits
			g.light.Brightness = if inside then 0 else glow
		end
		-- the lights under the car: off from inside its cabin (`inside` above)
		if r.jetLight then
			local lk = math.max(if flyOn then 1 else 0, flipK)
			r.jetLight.Brightness = if lk > 0 and not inside then 2.2 * lk * jt.light * (0.9 + 0.15 * math.noise(now * 13, 2.7)) else 0
		end
		if r.underGlow then
			r.underGlow.Brightness = if flyOn and not inside then FLY.UnderGlowBrightness * (0.85 + 0.25 * math.noise(now * 9, 5.1)) else 0
		end
		-- light: pop flash, else a cool afterburner glow; off from inside the cabin (a pop's flash set
		-- in firePop this frame is put out here, before the frame draws)
		if r.light then
			if inside then
				if r.light.Brightness > 0 then
					r.light.Brightness = 0
				end
			elseif now < r.flashUntil then
				-- set in firePop
			elseif boostOn then
				r.light.Color = r.flowColor or (if r.pal then r.pal.boostLight else JET_REF.boostLight)
				local flare = 1 + BOOST_FLARE * (1 - math.clamp((now - (r.boostAt or 0)) / BOOST_FLARE_TIME, 0, 1)) ^ 2
				r.light.Brightness = (2.4 + 0.5 * math.noise(now * 20, 3)) * jt.light * flare
			elseif r.light.Brightness > 0 then
				r.light.Brightness = 0
			end
		end
	end
	stats.cars = n
end

-- Studio tests: the flip jets for a car: { k = turn-over strength 0-1, nozzles = { 0-1 per FLY nozzle } }
function ExhaustFxController.flipState(car: Model)
	local r = recs[car]
	if not r or not r.flies then
		return nil
	end
	local out = { k = r.flipK or 0, nozzles = {} }
	for i, f in r.flies do
		out.nozzles[i] = f.flipK or 0
	end
	return out
end

-- Studio tests: the side thrusters' strength 0-1 for a car
function ExhaustFxController.sideState(car: Model)
	local r = recs[car]
	if not r or not r.sides then
		return nil
	end
	local out = { yaw = r.yawS }
	for _, sj in r.sides do
		out[if sj.right then "right" else "left"] = sj.k
	end
	return out
end

-- Studio tests: the jet palette applied to a car ({ key, tint, glow, jetLight, ... })
function ExhaustFxController.jetColors(car: Model)
	local r = recs[car]
	if not r or not r.pal then
		return nil
	end
	local out = { key = r.jetKey }
	for k, v in r.pal do
		if typeof(v) == "Color3" then
			out[k] = v:ToHex()
		end
	end
	return out
end

function ExhaustFxController.stats()
	return table.clone(stats)
end

-- Studio tests: a burst of n pops (power 0-1) on a car right now, as an engine event would fire;
-- false while the car has no effects built (too far, no visual)
function ExhaustFxController.debugPop(car: Model, n: number?, power: number?)
	local r = recs[car]
	if not r or not r.visual then
		return false
	end
	burst(r, n or 1, power or 1, CarFeelConfig.engineOf(car).Flames or 1)
	return true
end

-- The garage turntable (MenuController, JETS view; user 2026-10-26: "if you update anything make
-- sure you update shop and garage too"): its Visuals car `model` flies with the FLY jets of the
-- JETS item `jetId`, the world's look exactly (vapour stream, wisps, core, lights, the cloud on
-- the floor). display(nil) stops it.
function ExhaustFxController.display(model: Model?, jetId: string?)
	display = if model then { model = model, jet = jetId } else nil
end

function ExhaustFxController:Init() end

function ExhaustFxController:Start()
	local ok, cv = pcall(require, script.Parent:WaitForChild("CarVisualController"))
	CarVisual = if ok then cv else nil
	local ok2, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok2 then dc else nil
	local ok3, sc = pcall(require, script.Parent:WaitForChild("CarShakeController"))
	Shake = if ok3 then sc else nil
	local ok4, es = pcall(require, script.Parent:WaitForChild("EngineSoundController"))
	if ok4 and es and es.Events then
		es.Events:Connect(function(car, kind, power, own)
			local okE, err = pcall(onEvent, car, kind, power, own)
			if not okE then
				warn("[ExhaustFxController]", err)
			end
		end)
	end
	RunService:BindToRenderStep("RoadsterExhaustFx", Enum.RenderPriority.Camera.Value + 6, function(dt)
		local okS, err = pcall(step, dt)
		if not okS then
			warn("[ExhaustFxController]", err)
		end
	end)
end

return ExhaustFxController
