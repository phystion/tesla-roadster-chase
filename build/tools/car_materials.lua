-- build/tools/car_materials.lua: the Roadster's MaterialVariants (MaterialService.RoadsterCar).
-- Visuals.lua references them by name (VARIANT.Carbon / VARIANT.Chrome); parts fall back to
-- plain Metal when they are missing. Maps come from the "Ultimate Material Pack (PBR 8K)" in
-- the North Pole template (variants "Metal Weave 1" and "Polished Metal", uploaded 2020/2021).
-- Run in Studio Edit mode through execute_luau: loadstring(HttpService:GetAsync(
--   "http://127.0.0.1:58761/build/tools/car_materials.lua", true))()
local MS = game:GetService("MaterialService")
local folder = MS:FindFirstChild("RoadsterCar") or Instance.new("Folder")
folder.Name = "RoadsterCar"
folder.Parent = MS

local function variant(name: string, maps: { number }, tile: number)
	local v = folder:FindFirstChild(name) or Instance.new("MaterialVariant")
	v.Name = name
	v.BaseMaterial = Enum.Material.Metal
	v.ColorMap = "rbxassetid://" .. maps[1]
	v.NormalMap = "rbxassetid://" .. maps[2]
	v.MetalnessMap = "rbxassetid://" .. maps[3]
	v.RoughnessMap = "rbxassetid://" .. maps[4]
	v.StudsPerTile = tile
	v.Parent = folder
end

variant("RE_Carbon", { 4544954463, 4544953387, 4544953655, 4544953003 }, 1.6) -- fine carbon weave
variant("RE_Chrome", { 8035492489, 8035495344, 8035493638, 8035496869 }, 4)

-- RE_Paint (2026-10-21 materials pass): a clear-coated paint on SmoothPlastic: no colour map
-- (the part's Color is the paint), no metalness (a dielectric clear coat), only the polished
-- metal's roughness map for a glossy, tight highlight with a soft roll-off.
local paint = folder:FindFirstChild("RE_Paint") or Instance.new("MaterialVariant")
paint.Name = "RE_Paint"
paint.BaseMaterial = Enum.Material.SmoothPlastic
paint.ColorMap = ""
paint.NormalMap = ""
paint.MetalnessMap = ""
paint.RoughnessMap = "rbxassetid://8035496869"
paint.StudsPerTile = 6
paint.Parent = folder
return "ok"
