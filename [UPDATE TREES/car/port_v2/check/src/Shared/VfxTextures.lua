--!strict
-- VfxTextures: the particle / effect textures generated with Codex (2026-10-20, user: "try codex
-- for vfx too"). The PNGs are in assets/vfx/<file>; 11 were uploaded 2026-10-20 at 512 px to North
-- & Co. Games (group 427251353) as "NC_RE_Vfx_<file>". The 5 with an empty id weren't generated
-- yet (Codex usage limit / a falsely blocked prompt): those emitters keep their current built-in
-- texture (the fallback passed to get()) until an id is pasted in.
-- Readers: AChassis/Tires (tyre smoke, clods, grass, spray, sparks, skid marks),
-- ExhaustFxController (flames, pop smoke, afterburner, heat shimmer, fly blast),
-- AmbientVfxController (map leaves, mist, steam, fireflies; swapped at runtime by Kind, so the
-- built map needs no rebuild).

local VfxTextures = {}

VfxTextures.List = {
	ExhaustFlame = { file = "exhaust_flame.png", id = "rbxassetid://117305302092142" },
	-- smoke: Roblox's own smoke_main.dds everywhere (2026-10-21, user: "i dont like smoke images, use
	-- just regular smoke in game"); the Codex ones were rbxassetid://101617013131804 (smoke_puff)
	-- and rbxassetid://102770838805189 (tyre_smoke), still in North & Co. Games if ever wanted
	Smoke = { file = "smoke_puff.png", id = "" },
	TyreSmoke = { file = "tyre_smoke.png", id = "" },
	Spark = { file = "spark.png", id = "rbxassetid://113380718535795" },
	DirtClod = { file = "dust_clod.png", id = "rbxassetid://106212523370962" },
	GrassBits = { file = "grass_bits.png", id = "rbxassetid://106237090957080" },
	WaterSpray = { file = "water_spray.png", id = "rbxassetid://134918521967131" },
	AfterburnerCore = { file = "afterburner_core.png", id = "rbxassetid://77820447542073" },
	HeatShimmer = { file = "heat_shimmer.png", id = "rbxassetid://105010441991469" },
	SkidMark = { file = "skid_mark.png", id = "" },
	-- map ambience (AmbientVfxController, by emitter Kind)
	LeafMaple = { file = "leaf_maple.png", id = "rbxassetid://111512594496232" },
	LeafOak = { file = "leaf_oak.png", id = "rbxassetid://72598134995630" },
	LeafBirch = { file = "leaf_birch.png", id = "" },
	MistWisp = { file = "mist_wisp.png", id = "" },
	Steam = { file = "steam.png", id = "" },
	FireflyGlow = { file = "firefly_glow.png", id = "" },
}

-- The texture for `key`, or `fallback` while no id has been pasted in.
function VfxTextures.get(key: string, fallback: string): string
	local e = VfxTextures.List[key]
	if e and e.id ~= "" then
		return e.id
	end
	return fallback
end

-- Whether `key` has an uploaded id.
function VfxTextures.has(key: string): boolean
	local e = VfxTextures.List[key]
	return e ~= nil and e.id ~= ""
end

-- Ambient emitter Kind -> texture keys (several = one picked per emitter by its position).
VfxTextures.Ambient = {
	Leaves = { "LeafMaple", "LeafOak", "LeafBirch" },
	Mist = { "MistWisp" },
	Steam = { "Steam" },
	Fireflies = { "FireflyGlow" },
	Motes = { "FireflyGlow" },
}

return VfxTextures
