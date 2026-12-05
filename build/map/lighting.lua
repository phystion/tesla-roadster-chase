-- build/map/lighting.lua: the baseline Lighting the place is saved with: the DAY look of
-- the day-night cycle (src/Shared/DayNightConfig.lua, read here so there is one source of
-- truth) at ClockTime 14. In game, DayNightController (client) takes over and runs the
-- cycle from server time; Showroom.lua and the Cinematic own Lighting while they play.
-- Keeps exactly one Atmosphere, Sky, BloomEffect, ColorCorrectionEffect, SunRaysEffect and
-- DepthOfFieldEffect (off) in Lighting, and sets any ColorGradingEffect to the default
-- tonemapper (the old Retro preset washed everything out).
-- Technology and PrioritizeLightingQuality are not scriptable from execute_luau: the user
-- sets Technology = Future in the Properties pane (DP VEXA uses Future).

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Config = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/src/Shared/DayNightConfig.lua", true))()

local function one(class: string, name: string): Instance
	local found
	for _, c in Lighting:GetChildren() do
		if c.ClassName == class then
			if found then
				c:Destroy()
			else
				found = c
			end
		end
	end
	if not found then
		found = Instance.new(class)
		found.Parent = Lighting
	end
	found.Name = name
	return found
end
local function apply(target: Instance, props: { [string]: any })
	for k, v in props do
		(target :: any)[k] = v
	end
end

-- the place is saved in the Day look at 14:00 (or the Night look when DayNightConfig.FixedClock pins night)
local day = Config.Looks[if Config.FixedClock then "Night" else "Day"]
Lighting.ClockTime = Config.FixedClock or 14
Lighting.GeographicLatitude = Config.GeographicLatitude
Lighting.GlobalShadows = true
Lighting.FogStart = 0
Lighting.FogEnd = 100000
apply(Lighting, day.Lighting)
apply(one("Atmosphere", "Atmosphere"), day.Atmosphere)
local sky = one("Sky", "Sky") :: Sky
apply(sky, Config.Sky.Common)
apply(sky, if Config.FixedClock and (Config.FixedClock >= Config.Sky.SwapDusk or Config.FixedClock < Config.Sky.SwapDawn) then Config.Sky.Night else Config.Sky.Day)
sky.SunTextureId = "rbxasset://sky/sun.jpg"
sky.MoonTextureId = "rbxasset://sky/moon.jpg"
local bloom = one("BloomEffect", "Bloom")
apply(bloom, day.Bloom)
bloom.Enabled = true
local rays = one("SunRaysEffect", "SunRays")
apply(rays, day.SunRays)
rays.Enabled = true
local cc = one("ColorCorrectionEffect", "ColorGrade")
apply(cc, day.ColorCorrection)
cc.Enabled = true
local dof = one("DepthOfFieldEffect", "DepthOfField") :: DepthOfFieldEffect
dof.Enabled = false
for _, c in Lighting:GetChildren() do
	if c:IsA("ColorGradingEffect") then
		c.Enabled = true
		c.TonemapperPreset = Enum.TonemapperPreset.Default
	end
end

local names = {}
for _, c in Lighting:GetChildren() do
	table.insert(names, c.ClassName)
end
return "Lighting: baseline " .. (if Config.FixedClock then "Night" else "Day") .. " look (ClockTime " .. Lighting.ClockTime .. "); children " .. table.concat(names, ", ")
