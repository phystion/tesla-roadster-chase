-- build/map/materials.lua: the PBR MaterialVariants the map uses (fall city, 2026-10-20), copied by value from
-- the North Pole template's MaterialService ("Ultimate Material Pack (PBR 8K)" and its
-- sub-packs), parsed offline from D:/[Roblox Dev/Template Packs/Horror/North Pole.rbxl
-- (scratch script: build/tools/rbxl_parse.py). Only the variants the map uses are created
-- (the template has 1134; only the ones used here). Never add a studded variant (user rule: no studs anywhere).
-- Owns MaterialService.RoadsterEscape (rebuilt from scratch on every run) and the base
-- material overrides set at the bottom.
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/materials.lua", true))()

local MaterialService = game:GetService("MaterialService")

-- { Name, BaseMaterial (enum value), ColorMap, NormalMap, RoughnessMap, MetalnessMap,
--   StudsPerTile, MaterialPattern (0 Regular, 1 Organic) }
local VARIANTS = {
	{ "Road", 1376, "8444058248", "8444058900", "8444059378", "", 12, 1 },
	{ "Asphalt 2", 1376, "11883271586", "11883271653", "11883270870", "11883271224", 10, 0 },
	{ "Painted Worn Asphalt", 1376, "12913288176", "12913288224", "12913281132", "", 10, 1 },
	{ "Dirty Bricks", 848, "11286209539", "11286211560", "11286212655", "", 10, 0 },
	{ "Gray Bricks", 848, "11286302911", "11286304351", "11286305553", "", 10, 0 },
	{ "Stone Wall", 848, "11286453352", "11286454668", "11286454220", "", 10, 0 },
	{ "White Spruce", 512, "10411077378", "10411076042", "10411076088", "10411074783", 10, 0 },
	{ "Old Planks", 528, "11256616157", "11256618279", "11256618836", "", 10, 0 },
	{ "Roof", 1088, "10459242189", "10459242304", "10459242190", "10459242110", 10, 0 },
	{ "Worn Shiny Metal", 1088, "10434694300", "10434693710", "10434693479", "10434693088", 10, 0 },
	{ "Concrete 1", 816, "8440791539", "8440791880", "8440792151", "", 10, 0 },
	{ "Fine Particles Concrete", 816, "10443914291", "10443915090", "10443913647", "10443911896", 10, 0 },
	{ "Degraded Concrete", 816, "10443907720", "10443908486", "10443906910", "10443905957", 10, 0 },
	-- DP VEXA's road and roadside set (by ROKA_OFFICEKRO 2023, Hybrid_Foley 2022, remourned
	-- 2022, R4Z0R_RBX 2022; copied by value from DP VEXA Chassis.rbxl's MaterialService)
	{ "DP Asphalt", 816, "", "14663786396", "", "14663874336", 24, 1 }, -- MainRoadTexture (DP uses 10; 24 softens the bumpy look)
	{ "DP Road Wet", 816, "15041074908", "15041075694", "7875950481", "15041076352", 13, 0 }, -- Road2
	{ "DP Curb", 816, "15042013735", "15041075694", "7875950481", "15041076352", 13, 0 }, -- Road3
	{ "DP Barrier", 816, "15023667931", "15023670286", "15023673453", "15023674276", 12, 1 }, -- bb
	{ "DP Line", 848, "9176876496", "9176876993", "9176876738", "", 3, 0 }, -- Line
	{ "DP Tunnel", 816, "15042393229", "15042416572", "15042419966", "15042418670", 13, 0 },
	{ "DP Wall", 816, "15050447823", "15050448844", "15050450906", "15050449824", 15, 0 },
	{ "DP Brick", 848, "15050903144", "15050921177", "15050922206", "15050923440", 8, 0 },
	{ "DP Grass", 1280, "8559714411", "8559717198", "8559719144", "8559725214", 5, 0 },
	-- (DP VEXA's sand 10402475083/…800/…555 is archived on Roblox and fails to load: sand
	-- stays the built-in material)
}

local BASE = {}
for _, m in Enum.Material:GetEnumItems() do
	BASE[m.Value] = m
end
local function id(s: string): string
	return if s == "" then "" else "rbxassetid://" .. s
end

local folder = MaterialService:FindFirstChild("RoadsterEscape")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "RoadsterEscape"
local n = 0
for _, v in VARIANTS do
	assert(not string.find(string.lower(v[1]), "stud"), "studded variant " .. v[1])
	local mv = Instance.new("MaterialVariant")
	mv.Name = v[1]
	mv.BaseMaterial = BASE[v[2]]
	mv.ColorMap = id(v[3])
	mv.NormalMap = id(v[4])
	mv.RoughnessMap = id(v[5])
	mv.MetalnessMap = id(v[6])
	mv.StudsPerTile = v[7]
	mv.MaterialPattern = if v[8] == 1 then Enum.MaterialPattern.Organic else Enum.MaterialPattern.Regular
	mv.Parent = folder
	n += 1
end
folder.Parent = MaterialService

-- Base material overrides: terrain and parts of grass wear DP VEXA's PBR grass everywhere;
-- clear the snowy pass's Snow/Ice overrides.
for _, mat in { Enum.Material.Snow, Enum.Material.Ice, Enum.Material.Asphalt, Enum.Material.Sand } do
	pcall(function()
		MaterialService:SetBaseMaterialOverride(mat, "")
	end)
end
MaterialService:SetBaseMaterialOverride(Enum.Material.Grass, "DP Grass")
return "MaterialVariants: " .. n
