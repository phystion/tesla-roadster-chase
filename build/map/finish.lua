-- build/map/finish.lua: the last pass after every builder.
--   1. Day-night tags: every map light (PointLight/SpotLight/SurfaceLight) and every light
--      fixture's lens (lamp heads, ceiling strips...; no Neon) gets the CollectionService tag
--      NightLight. Lit parts also get attributes NightColor, NightTransparency (their
--      built night look), DayColor and DayMaterial (what DayNightController shows by day:
--      dark Glass for windows, pale grey SmoothPlastic for lamp heads). Signs and warning lights stay lit all day.
--   2. Streaming: workspace.StreamingEnabled on (the map is ~6.8k x 6k studs now). What
--      clients read is made Persistent: Map.Spawns, Map.Venue, Map.Hideouts and
--      Map.StuntGates become Models with ModelStreamingMode Persistent (minimap icons, the
--      intro's stage anchor and IntroExit), and the GarageZone sits in a Persistent model.
--      Map attributes StageAnchor (CFrame), IntroExit (CFrame) and VenueCenter (Vector3)
--      let the Cinematic find the venue before it streams in.
-- Run after all district builders, before verify.lua.

local CollectionService = game:GetService("CollectionService")
local L = loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")
local report = {}

----------------------------------------------------------------------------------------
-- 0. No Neon anywhere (user, 2026-10-20: "remove the remaining neon everywhere too ... Use
-- lit non-neon finishes instead"): any Neon a template brought in (Beachfront set
-- dressing, packs) gets L.litFinish. The other agents' folders are theirs to convert.
----------------------------------------------------------------------------------------
do
	local OTHERS = { CityStunts = true, StuntPark = true, PoliceStation = true, ThiefHideout = true }
	local n = 0
	for _, top in map:GetChildren() do
		if not OTHERS[top.Name] then
			for _, d in top:GetDescendants() do
				if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
					L.litFinish(d)
					n += 1
				end
			end
		end
	end
	table.insert(report, string.format("Neon -> lit finish: %d parts", n))
end

----------------------------------------------------------------------------------------
-- 0b. No grass through hard surfaces (user, 2026-10-21: "fix grass clipping in this
-- hole"): terrain under every level-topped collidable part (streets, sidewalks, floors,
-- plazas, car parks, lots, yards, pads) is trimmed 1.2 under its top and grass there turns
-- to Ground, so no grass blades poke up through it. roads.lua does the same for the decks.
----------------------------------------------------------------------------------------
do
	local roots = {}
	for _, n in { "Roads", "Uptown", "Downtown", "Home", "Upgrade", "Industrial", "Escapes", "Venue", "Suburbs", "Coast", "CityStunts", "StuntPark", "Hideouts" } do
		local f = map:FindFirstChild(n)
		if f then
			table.insert(roots, f)
		end
	end
	local cols, parts = L.clearTerrainUnderSurfaces(roots, 1.2)
	table.insert(report, string.format("terrain under hard surfaces: %d parts, %d voxel columns trimmed or de-grassed", parts, cols))
	local gcols, gaps = L.degrassGaps(roots)
	table.insert(report, string.format("grass gaps between hard surfaces: %d found, %d columns de-grassed", gaps, gcols))
end

----------------------------------------------------------------------------------------
-- 1. NightLight tags
----------------------------------------------------------------------------------------
local WINDOW_DAY = Color3.fromRGB(28, 34, 44)
local LAMP_DAY = Color3.fromRGB(190, 190, 184)
-- Light fixtures' visible parts (no Neon since 2026-10-20: lit = their built SmoothPlastic
-- lens colour, NightMaterial records the built material; never Neon).
local NIGHT = {
	Lit = WINDOW_DAY, LitGlow = WINDOW_DAY, Shopfront = WINDOW_DAY, Crown = WINDOW_DAY, SideLit = WINDOW_DAY,
	BackGlow = LAMP_DAY, DockLit = Color3.fromRGB(80, 82, 88),
	Glow = LAMP_DAY, PorchLight = LAMP_DAY, CeilingLight = LAMP_DAY, StripLight = LAMP_DAY, DockLamp = LAMP_DAY,
	RoofLine = LAMP_DAY, WashLight = LAMP_DAY, WheelLight = Color3.fromRGB(230, 226, 214), LighthouseLamp = Color3.fromRGB(230, 226, 214),
	TunnelLight = LAMP_DAY, TowerLight = LAMP_DAY,
}
for _, t in CollectionService:GetTagged("NightLight") do
	if t:IsDescendantOf(map) then
		CollectionService:RemoveTag(t, "NightLight")
	end
end
local parts, lights = 0, 0
for _, d in map:GetDescendants() do
	if d:IsA("Light") then
		CollectionService:AddTag(d, "NightLight")
		lights += 1
	elseif d:IsA("BasePart") and NIGHT[d.Name] then
		if d.Material == Enum.Material.Neon then
			d.Material = Enum.Material.SmoothPlastic -- no Neon light fixtures (user)
		end
		CollectionService:AddTag(d, "NightLight")
		d:SetAttribute("NightMaterial", d.Material.Name)
		d:SetAttribute("NightColor", d.Color)
		d:SetAttribute("NightTransparency", d.Transparency)
		d:SetAttribute("DayColor", NIGHT[d.Name])
		d:SetAttribute("DayMaterial", if NIGHT[d.Name] == WINDOW_DAY then "Glass" else "SmoothPlastic")
		if d.Name == "LitGlow" then
			d:SetAttribute("DayTransparency", 1) -- glow panels on real facades vanish by day
		end
		parts += 1
	end
end
table.insert(report, string.format("NightLight: %d lit parts, %d lights", parts, lights))

----------------------------------------------------------------------------------------
-- 2. Streaming
----------------------------------------------------------------------------------------
local function persistentModel(parent: Instance, name: string): Model
	local f = parent:FindFirstChild(name)
	if f and f:IsA("Model") then
		f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		return f
	end
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	if f then
		for _, c in f:GetChildren() do
			c.Parent = m
		end
		for k, v in f:GetAttributes() do
			m:SetAttribute(k, v)
		end
		f:Destroy()
	end
	m.Parent = parent
	return m
end
for _, n in { "Spawns", "Venue", "Hideouts", "StuntGates" } do
	persistentModel(map, n)
end
local upgrade = map:FindFirstChild("Upgrade")
local zones = 0
for _, z in CollectionService:GetTagged("GarageZone") do
	if z:IsDescendantOf(map) then
		local holder = persistentModel(upgrade or map, "GarageZones")
		z.Parent = holder
		zones += 1
	end
end
local anchor = map.Venue:FindFirstChild("StageAnchor")
if anchor then
	map:SetAttribute("StageAnchor", anchor.CFrame * CFrame.new(0, -anchor.Size.Y / 2, 0))
	map:SetAttribute("VenueCenter", anchor.Position)
end
local exit = map.Spawns:FindFirstChild("IntroExit")
if exit then
	map:SetAttribute("IntroExit", exit.CFrame)
end
workspace.StreamingEnabled = true
-- The radius properties are not readable from execute_luau here; set them in the
-- Properties pane: StreamingMinRadius 256, StreamingTargetRadius 1400 (fast cars).
local radii = pcall(function()
	(workspace :: any).StreamingMinRadius = 256;
	(workspace :: any).StreamingTargetRadius = 1400
end)
table.insert(report, string.format("streaming on (radii set by script: %s); persistent: Spawns, Venue, Hideouts, StuntGates, %d GarageZone(s); map attributes StageAnchor/IntroExit/VenueCenter",
	tostring(radii), zones))
return table.concat(report, "\n")
