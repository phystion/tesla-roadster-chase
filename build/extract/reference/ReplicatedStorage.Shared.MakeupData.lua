--!strict
-- MakeupData: every makeup tool, colour palette, sticker, lash style, hair style
-- and accessory, as data. The studio UI, the face renderer, the look codec and
-- the AI judges all read from here, so a new lipstick shade or sticker is one
-- row, never a script change.
--
-- Item ids are stored in saved looks (LookCodec) — never renumber them, only add.

local MakeupData = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- strength = how opaque one pass of the stroke comes out (painting over it builds up)
-- kind: how FaceCanvas renders a dab
--   paint    soft round brush            shimmer  paint + tiny sparkles
--   glitter  coloured specks             freckle  tiny dots
--   stamp    sticker shape (param)       wipe     erase back to the bare face
--   blend    soften what is there
-- owned = a shop item the player needs before the tool unlocks
MakeupData.Items = {
	[1] = { name = "Foundation", cat = "Base", kind = "paint", size = 0.62, strength = 0.35, softness = 0.85, palette = "Skin" },
	[2] = { name = "Concealer", cat = "Base", kind = "paint", size = 0.30, strength = 0.45, softness = 0.80, palette = "Skin" },
	[3] = { name = "Contour", cat = "Base", kind = "paint", size = 0.36, strength = 0.25, softness = 1.00, palette = "Classic" },
	[4] = { name = "Highlighter", cat = "Base", kind = "shimmer", size = 0.22, strength = 0.35, softness = 0.90, palette = "Classic" },
	[5] = { name = "Blush", cat = "Cheeks", kind = "paint", size = 0.46, strength = 0.32, softness = 1.00, palette = "Classic" },
	[6] = { name = "Bronzer", cat = "Cheeks", kind = "paint", size = 0.50, strength = 0.25, softness = 1.00, palette = "Classic" },
	[7] = { name = "Freckles", cat = "Cheeks", kind = "freckle", size = 0.20, strength = 0.55, softness = 0.20, palette = "Classic" },
	[8] = { name = "Eyeshadow", cat = "Eyes", kind = "paint", size = 0.26, strength = 0.50, softness = 0.90, palette = "Classic" },
	[9] = { name = "Eyeliner", cat = "Eyes", kind = "paint", size = 0.05, strength = 0.95, softness = 0.10, palette = "Classic" },
	[10] = { name = "Glitter", cat = "Eyes", kind = "glitter", size = 0.24, strength = 0.85, softness = 0.00, palette = "Classic" },
	[11] = { name = "Brows", cat = "Eyes", kind = "paint", size = 0.08, strength = 0.55, softness = 0.40, palette = "Classic" },
	[12] = { name = "Lipstick", cat = "Lips", kind = "paint", size = 0.15, strength = 0.82, softness = 0.35, palette = "Classic" },
	[13] = { name = "Gloss", cat = "Lips", kind = "shimmer", size = 0.11, strength = 0.40, softness = 0.80, palette = "Classic" },
	[14] = { name = "Lip Liner", cat = "Lips", kind = "paint", size = 0.04, strength = 0.85, softness = 0.20, palette = "Classic" },
	[15] = { name = "Lashes", cat = "Lashes", kind = "paint", size = 0.035, strength = 0.95, softness = 0.05, palette = "Classic" },
	[16] = { name = "Stickers", cat = "Stickers", kind = "stamp", size = 0.30, strength = 1.00, softness = 0.00, palette = "Classic" },
	[17] = { name = "Wipe", cat = "Tools", kind = "wipe", size = 0.30, strength = 0.80, softness = 0.50, palette = "Classic" },
	[18] = { name = "Blender", cat = "Tools", kind = "blend", size = 0.30, strength = 0.60, softness = 0.50, palette = "Classic" },
	[19] = { name = "Bold Lashes", cat = "Lashes", kind = "paint", size = 0.06, strength = 0.95, softness = 0.10, palette = "Classic", owned = "lashes_pack" },
}

-- Left-panel layout of the MAKEUP tab.
MakeupData.Categories = {
	{ id = "Base", name = "BASE", items = { 1, 2, 3, 4 } },
	{ id = "Cheeks", name = "CHEEKS", items = { 5, 6, 7 } },
	{ id = "Eyes", name = "EYES", items = { 8, 9, 10, 11 } },
	{ id = "Lips", name = "LIPS", items = { 12, 13, 14 } },
	{ id = "Lashes", name = "LASHES", items = { 15, 19 } },
	{ id = "Stickers", name = "STICKERS", items = { 16 } },
}

MakeupData.WIPE_ITEM = 17
MakeupData.BLEND_ITEM = 18

-- Brush radius in head mesh units (heads are 2 units tall): size 0..1 (slider).
-- FaceCanvas turns it into texels with the head's own texels-per-unit, so a
-- brush covers the same part of the face on any head.
function MakeupData.radiusUnits(size: number): number
	return (0.0025 + 0.07 * math.max(0, size) ^ 1.3) * 1024 / 396
end

-- Brush radius in pixels of the first glam head's 1024 texture (kept for old callers)
function MakeupData.radiusPx(size: number, texWidth: number): number
	return texWidth * (0.0025 + 0.07 * math.max(0, size) ^ 1.3)
end

-- Palettes. `unlock` = the stop id that unlocks it during a ride (or owned forever via the shop).
MakeupData.PaletteOrder = { "Classic", "Skin", "Pastel", "Neon", "Chrome", "Custom" }
MakeupData.Palettes = {
	Classic = {
		name = "Classic",
		colors = {
			rgb(214, 46, 78), rgb(255, 92, 140), rgb(255, 150, 175), rgb(247, 112, 92),
			rgb(196, 112, 104), rgb(168, 84, 100), rgb(122, 40, 66), rgb(232, 180, 160),
			rgb(176, 120, 86), rgb(110, 70, 45), rgb(60, 38, 30), rgb(25, 18, 22),
			rgb(250, 246, 240), rgb(235, 196, 110), rgb(180, 120, 220), rgb(120, 70, 170),
			rgb(90, 140, 230), rgb(60, 180, 200), rgb(110, 190, 120), rgb(255, 200, 90),
		},
	},
	Skin = {
		name = "Skin",
		colors = {
			rgb(255, 232, 214), rgb(250, 220, 196), rgb(244, 206, 176), rgb(236, 192, 160), rgb(228, 180, 146),
			rgb(214, 164, 126), rgb(198, 146, 108), rgb(180, 128, 92), rgb(160, 110, 78), rgb(140, 94, 66),
			rgb(118, 78, 54), rgb(98, 64, 46), rgb(80, 52, 38), rgb(64, 42, 32), rgb(48, 32, 26),
		},
	},
	Pastel = {
		name = "Pastel",
		unlock = "flowers",
		shop = "palette_pastel",
		colors = {
			rgb(255, 196, 214), rgb(255, 214, 180), rgb(255, 240, 170), rgb(200, 240, 190), rgb(180, 228, 240),
			rgb(196, 200, 255), rgb(226, 196, 255), rgb(255, 205, 240), rgb(250, 250, 250), rgb(210, 255, 236),
		},
	},
	Neon = {
		name = "Neon",
		unlock = "beauty",
		shop = "palette_neon",
		colors = {
			rgb(255, 30, 160), rgb(255, 60, 60), rgb(255, 150, 0), rgb(255, 240, 0), rgb(120, 255, 40),
			rgb(0, 255, 180), rgb(0, 220, 255), rgb(60, 120, 255), rgb(170, 60, 255), rgb(255, 0, 255),
		},
	},
	Chrome = {
		name = "Chrome",
		unlock = "boutique",
		shop = "palette_chrome",
		shimmer = true,
		colors = {
			rgb(222, 222, 232), rgb(212, 175, 95), rgb(232, 160, 150), rgb(180, 150, 220), rgb(140, 200, 230),
			rgb(150, 220, 180), rgb(240, 120, 180), rgb(120, 110, 130), rgb(255, 220, 160), rgb(200, 200, 255),
		},
	},
}

-- Sticker shapes (stroke.param for the Stickers item). unlock = stop id.
-- unlock = the stop that unlocks it during a ride; shop = the shop item that owns it forever
MakeupData.Stickers = {
	{ id = 1, name = "Star" },
	{ id = 2, name = "Heart" },
	{ id = 5, name = "Sparkle" },
	{ id = 7, name = "Moon" },
	{ id = 8, name = "Rhinestone", shop = "stickers_star" },
	{ id = 3, name = "Gem", unlock = "boutique", shop = "stickers_gem" },
	{ id = 4, name = "Flower", unlock = "flowers", shop = "stickers_flower" },
	{ id = 6, name = "Butterfly", unlock = "icecream", shop = "stickers_butterfly" },
}

MakeupData.LashStyles = {
	{ id = 1, name = "Natural" },
	{ id = 2, name = "Doll" },
	{ id = 3, name = "Wispy" },
	{ id = 4, name = "Drama" },
	{ id = 5, name = "Bottom" },
}

-- Hair (built from parts by FaceModel). unlock = stop id.
MakeupData.HairStyles = {
	{ id = 1, name = "Long" },
	{ id = 2, name = "Bob" },
	{ id = 3, name = "Space Buns" },
	{ id = 4, name = "Ponytail", unlock = "salon" },
	{ id = 5, name = "Pixie" },
	{ id = 6, name = "Puff", unlock = "salon" },
	{ id = 0, name = "None" },
}

MakeupData.HairColors = {
	rgb(84, 52, 36), rgb(40, 28, 24), rgb(150, 98, 60), rgb(232, 196, 120), rgb(240, 226, 196),
	rgb(196, 70, 50), rgb(255, 150, 190), rgb(170, 130, 240), rgb(110, 200, 240), rgb(250, 250, 250),
}

MakeupData.Accessories = {
	{ id = 1, name = "Bow" },
	{ id = 4, name = "Headband" },
	{ id = 5, name = "Star Clips", unlock = "salon" },
	{ id = 2, name = "Tiara", unlock = "mall" },
	{ id = 3, name = "Flower Crown", unlock = "flowers" },
	{ id = 6, name = "Sunnies", unlock = "beach" },
}

MakeupData.EyeColors = {
	rgb(110, 70, 45), rgb(70, 45, 30), rgb(80, 130, 200), rgb(80, 150, 100), rgb(150, 120, 70), rgb(130, 100, 190), rgb(90, 100, 110),
}

MakeupData.DefaultLook = {
	skin = rgb(244, 206, 176),
	eyes = rgb(110, 70, 45),
	hairStyle = 1,
	hairColor = rgb(84, 52, 36),
	accessories = {},
}

return MakeupData
