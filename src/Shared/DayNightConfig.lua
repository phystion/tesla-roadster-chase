--!strict
--[[
	DayNightConfig (map agent): the day-night cycle that DayNightController plays on every
	client, in sync from workspace:GetServerTimeNow().

	The cycle maps to Lighting.ClockTime: daytime (Sunrise..Sunset) takes DayShare of the
	cycle, night the rest. Looks are keyed by ClockTime (Keys) and blended between
	neighbours; each look sets Lighting and its effects (Atmosphere, Bloom, SunRays,
	ColorCorrection). Day = the Beach City coastal map's daylight with the sun rays toned
	down; Night = the coastal colours at night; Dawn/Dusk = warm sunrise/sunset blends.
	Night weight (0 day .. 1 night) above LightsOn turns the NightLight-tagged lamps and
	windows on, staggered over LightStagger seconds.
	Skies: the cycle keeps the day skybox (Sky.Day) all night since 2026-11-20 (Roblox fades it
	out and brings the stars in by itself); Sky.Night is for Admin Abuse's night overrides.
]]

local C = Color3.fromRGB

local DayNightConfig = {}

DayNightConfig.CycleSeconds = 1200 -- one full day and night (20 minutes)
DayNightConfig.DayShare = 0.6 -- share of the cycle from Sunrise to Sunset
DayNightConfig.Sunrise = 6.0 -- ClockTime
DayNightConfig.Sunset = 18.5
DayNightConfig.Offset = 0.18 -- shifts the whole cycle (0..1) so a new server starts mid-morning
-- Holds the clock here for everyone instead of playing the cycle. nil = the day-night cycle runs.
-- Was 23.5 (night-only, 10-21), then 13.4 (always day, 10-23: "make the entire map light not
-- nightime anymore"), then 12.16 (11-03). nil since 2026-11-20 (user: "add a day/night sequence
-- too in the game, and in settings make it so players can turn on/off day/night sequence and if
-- off they can adjust whether they want it day or night").
DayNightConfig.FixedClock = nil :: number?
-- SETTINGS (per player, LocalPlayer attributes): DAY / NIGHT CYCLE (SettingDayCycle, on by
-- default) plays the cycle; off, the world holds still at DayClock, or at NightClock while NIGHT
-- (SettingNight) is on. A switch runs the clock forward to the new time over NightFade seconds,
-- a short time-lapse through dusk or dawn.
DayNightConfig.DayClock = 12.16 -- the held day: the clock the game was pinned to from 11-03 (Slim Chickens', see Looks.Day)
DayNightConfig.NightClock = 23.5 -- the held night (the old night-only value)
DayNightConfig.NightFade = 2.5
DayNightConfig.UpdateInterval = 0.5 -- seconds between Lighting updates
DayNightConfig.LightsOn = 0.45 -- night weight at which lamps and windows switch on
DayNightConfig.LightStagger = 6 -- seconds over which lamps come on (and go off) one by one
DayNightConfig.PauseModes = { Title = true, Garage = true, Intro = true } -- Showroom/Cinematic own Lighting

-- Skies (vetted by the coordinator: plain Sky objects, 0 scripts)
DayNightConfig.Sky = {
	Common = {
		StarCount = 3000,
		-- 2026-11-21 (user: "dont make the sun so big in the sky - > sun and mooon same size too"): the sun's and the moon's
		-- DISCS are the same size now, the moon's (it stays 7). Measured on Roblox's own textures (content\sky\sun.jpg /
		-- moon.jpg, the ones this Sky uses): the sun's disc is 0.49 of its square, the moon's 0.88, so the same disc needs
		-- the sun's number 1.8 x the moon's: 7 x 1.8 = 12.5 (a 6.2-degree disc each). Until then the cycle's sky drew the
		-- sun at 21 (the Day set's own, below: a 10.3-degree disc, 1.7 x the moon's); 14 here before. The coordinator's numbers.
		SunAngularSize = 12.5,
		MoonAngularSize = 7, -- as the coastal map (11 read as a huge moon at dusk)
		CelestialBodiesShown = true,
	},
	-- the user's "Realistic Sky" (Lighting, 2026-10-23: "chagne sky to sky i have in the viewport");
	-- was 17840659568 "Sunny Day Sky" (2024)
	Day = {
		SkyboxBk = "rbxassetid://150335574",
		SkyboxDn = "rbxassetid://150335585",
		SkyboxFt = "rbxassetid://150335628",
		SkyboxLf = "rbxassetid://150335620",
		SkyboxRt = "rbxassetid://150335610",
		SkyboxUp = "rbxassetid://150335642",
		-- (no SunAngularSize of its own since 2026-11-21: it was 21, "as that Sky"; Common's 12.5 = the moon's size)
	},
	-- 911025794 "Starry night sky" (2017)
	Night = {
		SkyboxBk = "rbxassetid://154185004",
		SkyboxDn = "rbxassetid://154184960",
		SkyboxFt = "rbxassetid://154185021",
		SkyboxLf = "rbxassetid://154184943",
		SkyboxRt = "rbxassetid://154184972",
		SkyboxUp = "rbxassetid://154185031",
	},
	-- NO SKY SWAP IN THE CYCLE since 2026-11-20 (user: "going into night or out of night turns completely black for a esecond the
	-- weather system should be one fluid seemless weather"): the Day faces stay up all night; Roblox itself fades a skybox out as the
	-- sun goes down and brings the stars and the moon in, which is continuous. The swap (to the Night faces at 19.6, back at 5.1) had
	-- to be hidden behind `Swap`'s dark haze. Put both numbers back (and `Swap`) for the old behaviour. The Night set is still what
	-- Admin Abuse's night overrides and films ask for (Sky = "Night").
	SwapDusk = nil :: number?, -- was 19.6
	SwapDawn = nil :: number?, -- was 5.1
	-- the lobby showcase's overcast day: the day faces with no sun or moon disc (Common puts them
	-- back whenever another set is applied). 2026-10-23 (user: "in title screen it doesnt use the
	-- right skybox"): the Realistic Sky faces, like Day (was 17840659568 "Sunny Day Sky").
	Lobby = {
		SkyboxBk = "rbxassetid://150335574",
		SkyboxDn = "rbxassetid://150335585",
		SkyboxFt = "rbxassetid://150335628",
		SkyboxLf = "rbxassetid://150335620",
		SkyboxRt = "rbxassetid://150335610",
		SkyboxUp = "rbxassetid://150335642",
		CelestialBodiesShown = false,
		StarCount = 0,
	},
}
-- The swell that hides the sky swap: within Hours of a swap time the atmosphere thickens
-- (Density, Haze added at the peak) and the scene dims a little (Brightness x (1 - b),
-- Exposure - e), all fading in and out on a smooth bell.
-- nil since 2026-11-20 (no swap, see Sky above): at night it was a thick dark fog over a dimmed scene, about 40 s of the cycle
-- round each swap, a fifth of a second in a settings switch. Was { Hours = 0.45, Density = 0.28, Haze = 2.2, Brightness = 0.35,
-- Exposure = 0.3 }.
DayNightConfig.Swap = nil :: { Hours: number, Density: number, Haze: number, Brightness: number, Exposure: number }?
DayNightConfig.GeographicLatitude = 38
-- by day (DayNightController: by the look's Night weight, so night and the lobby keep 38): a lower sun than 38 gave, about 51
-- degrees up against 64, long enough shadows to show shapes. Slim Chickens has 75.16 (38 degrees up), which on the wet road
-- (DP Road Wet) laid a white glare in front of a car heading at the sun, a blotch at phone-level graphics.
DayNightConfig.DayLatitude = 62

export type Look = {
	Night: number, -- 0 day .. 1 night (drives the NightLight switch)
	Lighting: { [string]: any },
	Atmosphere: { [string]: any },
	Bloom: { [string]: any },
	SunRays: { [string]: any },
	ColorCorrection: { [string]: any },
}

DayNightConfig.Looks = {
	-- The Beach City coastal map's daylight (Brightness 4.79, Exposure 0.23, Ambient 56 grey,
	-- warm OutdoorAmbient (93,71,30), ColorShift_Top (162,125,52), Atmosphere 0.29 cool-grey
	-- with a warm decay, Bloom 1/24/2). Changes: sun rays well under its 0.1/0.8 (user: "make
	-- the light rays not as extreme"), and environment diffuse 0.3 instead of 0 so the
	-- Roadster's paint and chrome still get reflections.
	-- 2026-10-23 (user: "make lighting less orangey"): OutdoorAmbient (93,71,30) -> cool neutral,
	-- ColorShift_Top (162,125,52) -> near-white sun, Atmosphere decay (165,146,98) -> cool grey.
	Day = {
		Night = 0,
		Lighting = {
			-- 2026-11-03 (user, with SilmChikcens.rbxl open: "make lighting how it was before, but make it look more similar to
			-- slim chickens lighting provided", "dont use the sky though but use the lighting"): that file's Lighting, its
			-- Atmosphere, Bloom and SunRays below, read off it. Not taken: its Sky; LightingStyle Soft (under our sky it
			-- turned shaded panels pink-lilac; Realistic stays); its sun's height (DayLatitude). Its colour grade is none: our
			-- ColorCorrection is zeroed and the ColorGrading effect stays. Before: Brightness 4.79, Ambient (56,56,56),
			-- OutdoorAmbient (98,102,110), ColorShift_Top (172,169,160), diffuse 0.3, exposure 0.23; Atmosphere density 0.3,
			-- offset 0, (132,160,200) / (118,142,186); Bloom 0.35 / 2.6; SunRays 0.05 / 0.6; Contrast 0.02, Saturation 0.02.
			Brightness = 3.5, Ambient = C(70, 70, 70), OutdoorAmbient = C(70, 70, 70),
			ColorShift_Top = C(0, 0, 0), ColorShift_Bottom = C(0, 0, 0),
			EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1, ExposureCompensation = 0,
			ShadowSoftness = 0.2,
		},
		-- Density 0.29 -> 0.12 (user 2026-10-24: "realistic sky makes things way too foggy and not
		-- clear enough"; the haze was the atmosphere, not the sky faces), then 0.18 + Haze 0.3
		-- ("add a little fog to make it realistic"); Haze back to 0 and Bloom 1 / 2 -> 0.35 / 2.6 for
		-- "why for lighting does it look like theres glow" (the daylight bloom bled off every white
		-- surface and the haze lit the horizon). 2026-10-25 (user: "i see you got rid of the blue fog in
		-- distance, can you add blue fog far away"): Density 0.18 -> 0.3 with a blue Color / Decay, so
		-- the far city and trees fade into blue while near things stay sharp; Haze stays 0 (no glow).
		-- The Atmosphere is shaded with the sky and lighting anyway: no measurable cost.
		Atmosphere = { Density = 0.3, Offset = 0.25, Color = C(199, 199, 199), Decay = C(106, 112, 125), Glare = 0, Haze = 0 },
		Bloom = { Intensity = 1, Size = 24, Threshold = 2 },
		SunRays = { Intensity = 0.01, Spread = 0.1 },
		ColorCorrection = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = C(255, 255, 255) },
	},
	-- Sunset: a low warm sun, orange top shift, peach haze, lamps coming on
	Dusk = {
		Night = 0.2, -- (0.5 until 2026-11-20: with the look now at 17.4 the lamps would come on at 17.3 in daylight; 0.2 = at 17.7)
		Lighting = {
			Brightness = 2.4, Ambient = C(66, 56, 54), OutdoorAmbient = C(118, 80, 56),
			ColorShift_Top = C(255, 136, 64), ColorShift_Bottom = C(40, 24, 20),
			EnvironmentDiffuseScale = 0.28, EnvironmentSpecularScale = 1, ExposureCompensation = 0.2,
			ShadowSoftness = 0.25,
		},
		Atmosphere = { Density = 0.33, Offset = 0.04, Color = C(204, 140, 108), Decay = C(172, 98, 58), Glare = 0.25, Haze = 1.2 },
		Bloom = { Intensity = 0.9, Size = 22, Threshold = 2 },
		SunRays = { Intensity = 0.05, Spread = 0.5 },
		ColorCorrection = { Brightness = 0, Contrast = 0.05, Saturation = 0.08, TintColor = C(255, 238, 224) },
	},
	-- Night: neutral-to-cool moonlight, no orange anywhere (user, 2026-10-20: "at night
	-- lets not have the orange glow"): cool-grey ambient/outdoor tint, blue-grey
	-- atmosphere and decay, white-LED street lamps (lib.lua L.C.Lamp). Clean bloom
	-- (threshold 2.2, no smear round the lamps: lamp lenses are not Neon), no sun rays.
	-- Environment specular 1 so cars reflect.
	-- 2026-10-21 "the map is a little too dark": exposure 0.75 -> 1.05, ambient/outdoor up ~15%
	-- (and lamp SpotLights x1.6, lib.lua L.lamp)
	-- 2026-10-21 "a little bit brighter since its hard to see on certain devices": exposure
	-- 1.05 -> 1.25, ambient/outdoor up ~10%
	-- 2026-10-30 (user: "fix lights at night, on the ground they look fine but the reflection off cars has
	-- some glow and looks so bright"): light car paint under the lamps / headlights went past the bloom
	-- threshold and glowed, and the paint mirrored its surroundings at full strength: Bloom Threshold 2.2 ->
	-- 3.2 (only really bright things bloom), EnvironmentSpecularScale 1 -> 0.5 (half the reflection); the
	-- lamps, exposure and the ground are unchanged
	Night = {
		Night = 1,
		Lighting = {
			Brightness = 1.8, Ambient = C(90, 95, 106), OutdoorAmbient = C(154, 160, 176),
			ColorShift_Top = C(100, 108, 124), ColorShift_Bottom = C(0, 0, 0),
			EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.5, ExposureCompensation = 1.25,
			ShadowSoftness = 0.2,
		},
		Atmosphere = { Density = 0.3, Offset = 0.14, Color = C(92, 106, 122), Decay = C(80, 90, 108), Glare = 0, Haze = 0.3 },
		Bloom = { Intensity = 0.6, Size = 18, Threshold = 3.2 },
		SunRays = { Intensity = 0, Spread = 0.8 },
		ColorCorrection = { Brightness = 0, Contrast = 0.06, Saturation = 0, TintColor = C(244, 248, 255) },
	},
	-- Sunrise: cooler pink-gold than the sunset
	Dawn = {
		Night = 0.2, -- (0.5 until 2026-11-20, as Dusk: the lamps go off at 6.3)
		Lighting = {
			Brightness = 2.2, Ambient = C(64, 60, 64), OutdoorAmbient = C(112, 92, 80),
			ColorShift_Top = C(255, 170, 110), ColorShift_Bottom = C(40, 30, 34),
			EnvironmentDiffuseScale = 0.28, EnvironmentSpecularScale = 1, ExposureCompensation = 0.2,
			ShadowSoftness = 0.25,
		},
		Atmosphere = { Density = 0.33, Offset = 0.04, Color = C(206, 166, 150), Decay = C(160, 112, 92), Glare = 0.2, Haze = 1 },
		Bloom = { Intensity = 0.9, Size = 22, Threshold = 2 },
		SunRays = { Intensity = 0.04, Spread = 0.5 },
		ColorCorrection = { Brightness = 0, Contrast = 0.04, Saturation = 0.06, TintColor = C(255, 242, 236) },
	},
	-- The lobby showcase only (2026-10-23, user: "make it so the tesla roadster with the wing is in a
	-- parking lot with it being bright", after a reference video shot on an overcast day): soft,
	-- slightly cool overcast daylight. A weak high sun (soft short shadows) under a milky sky (no sun
	-- disc, thick light haze), lots of cool sky light, a little desaturated and cool in the grade.
	-- Applied by DayNightController.setOverride("Lobby") while the menu's showcase runs; the world
	-- keeps the clock's own look (the cycle, or the player's held day / night). Keys are the
	-- same set every other look writes, so switching back restores every one of them.
	Lobby = {
		Night = 0,
		Lighting = {
			Brightness = 2.1, Ambient = C(122, 128, 140), OutdoorAmbient = C(156, 163, 176),
			ColorShift_Top = C(150, 158, 172), ColorShift_Bottom = C(24, 26, 30),
			EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 1, ExposureCompensation = 0.32,
			ShadowSoftness = 0.9,
		},
		-- Density 0.34 -> 0.2, Haze 1.7 -> 0.5 (same "too foggy" note: still soft, clearer)
		Atmosphere = { Density = 0.2, Offset = 0.1, Color = C(198, 206, 216), Decay = C(150, 162, 180), Glare = 0, Haze = 0.5 },
		Bloom = { Intensity = 0.55, Size = 24, Threshold = 2.2 },
		SunRays = { Intensity = 0, Spread = 0.5 },
		ColorCorrection = { Brightness = 0.02, Contrast = 0.1, Saturation = -0.1, TintColor = C(236, 244, 255) },
	},
}

-- Fixed looks that replace the clock's while something asks for them (DayNightController
-- .setOverride(name), applied at once and dropped at once, the lamps switched instantly): Clock =
-- the ClockTime (sun position), Sky = a Sky set above, Look = a look above.
DayNightConfig.Overrides = {
	Lobby = { Clock = 13.4, Sky = "Lobby", Look = "Lobby" },
}

-- Looks keyed by ClockTime (ascending; the list wraps round midnight).
-- Retimed 2026-11-20 (same user line as Sky above). Roblox's sun crosses the horizon at exactly 6.0 and 18.0 at any latitude
-- (Lighting:GetSunDirection, measured), the moon opposite. The old keys (4.8 Night, 6.2 Dawn, 18.4 Dusk, 19.8 Night) put the
-- sunset look, exposure 0.2 against the night's 1.25 and a dimmer ambient, 5 degrees AFTER the sun had gone, and had the sunrise
-- look nearly in at 6.0 before it was up: with no sun or moon on anything the world's light fell to about a third of the night's
-- (ambient x 2^exposure: 0.5 against 1.44) for some 40 s of the cycle each way, darker than the night it was heading into. Now
-- the Dusk and Dawn looks sit where the sun is 8 degrees up, and the Night look covers every moment it is down (at 18.0 and 6.0
-- the ambient light is 0.78 of the night's). The looks themselves are unchanged.
DayNightConfig.Keys = {
	{ 5.8, "Night" },
	{ 6.6, "Dawn" },
	{ 8.2, "Day" },
	{ 16.4, "Day" }, -- (16.8 before: with Dusk at 17.4 the day would turn to sunset in 35 s; from 16.4 it takes a minute, as it did)
	{ 17.4, "Dusk" },
	{ 18.2, "Night" },
}

return DayNightConfig
