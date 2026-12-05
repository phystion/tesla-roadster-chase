-- map-update/build/50_look.lua: streaming for the bigger world, the Clouds object, and the file's own Lighting.
--   * STREAMING (Workspace): StreamOutBehavior Opportunistic (was Default = only when memory is low: with a map 2.2 x
--     the size everything ever visited would stay loaded), StreamingMinRadius 256 (was 64, Roblox's default: at 190
--     studs/s that is a third of a second of ground; 256 = 1.35 s, loaded first and never streamed out),
--     StreamingTargetRadius 1024 (unchanged: what the live game runs on; loading per second scales with radius x
--     speed and the dense old city is inside it too). StreamingIntegrityMode is left as it is.
--   * CLOUDS: a Clouds object under Terrain as in the Shuto Expressway reference (Cover 0.536, Density 0.6, white).
--     One object for every look (day, dusk, night, the lobby): DayNightController does not drive clouds.
--   * THE FILE'S LIGHTING: what Studio's edit view shows (at run time DayNightController writes the look of the
--     clock). Set to the copy's DayNightConfig Day look (Shuto's daylight), so edit view and play agree by day.
-- Every value replaced is remembered once in ServerStorage.MapUpdateRemoved.LookBefore (attributes); "undo" puts
-- them back and removes the Clouds object. Modes: "apply" (default), "undo".
local G, MODE = ...
MODE = MODE or "apply"
G.check("50_look")
local Lighting = game:GetService("Lighting")
local ServerStorage = game:GetService("ServerStorage")
local DN = G.load("src/ReplicatedStorage/Shared/DayNightConfig.lua")
local Day = DN.Looks.Day

local root = ServerStorage:FindFirstChild("MapUpdateRemoved")
if not root then
	root = Instance.new("Folder")
	root.Name = "MapUpdateRemoved"
	root.Parent = ServerStorage
end
local before = root:FindFirstChild("LookBefore")
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end
local function plain(v: any): any
	return if typeof(v) == "EnumItem" then "Enum:" .. tostring(v) else v
end
local function unplain(target: Instance, prop: string, v: any): any
	if type(v) == "string" and string.sub(v, 1, 5) == "Enum:" then
		-- "Enum:Enum.StreamOutBehavior.Default"
		local enumName, item = string.match(v, "^Enum:Enum%.(%w+)%.(%w+)$")
		return (Enum :: any)[enumName][item]
	end
	return v
end

G.waypoint("Before map update look (" .. MODE .. ")")
if MODE == "undo" then
	local n = 0
	if before then
		for key, v in before:GetAttributes() do
			local where, prop = string.match(key, "^(%w+)_(.+)$")
			local target: Instance? = if where == "Workspace" then workspace elseif where == "Lighting" then Lighting else Lighting:FindFirstChildOfClass(where)
			if target then
				pcall(function()
					(target :: any)[prop] = unplain(target, prop, v)
				end)
				n += 1
			end
		end
		before:Destroy()
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds and clouds:GetAttribute("MapUpdate") then
		clouds:Destroy()
	end
	G.waypoint("Map update look undone")
	return string.format("look undo: %d values put back, Clouds removed", n)
end

if not before then
	before = Instance.new("Configuration")
	before.Name = "LookBefore"
	before.Parent = root
end
local function set(where: string, target: Instance, prop: string, value: any)
	local ok, old = pcall(function()
		return (target :: any)[prop]
	end)
	if not ok then
		say("  %s.%s: cannot read (%s)", where, prop, tostring(old))
		return
	end
	local key = where .. "_" .. prop
	if before:GetAttribute(key) == nil then
		before:SetAttribute(key, plain(old))
	end
	local wrote, err = pcall(function()
		(target :: any)[prop] = value
	end)
	say("  %s.%s: %s -> %s%s", where, prop, tostring(old), tostring(value), if wrote then "" else "  WRITE FAILED: " .. tostring(err))
end

say("streaming:")
set("Workspace", workspace, "StreamOutBehavior", Enum.StreamOutBehavior.Opportunistic)
set("Workspace", workspace, "StreamingMinRadius", 256)
set("Workspace", workspace, "StreamingTargetRadius", 1024)

say("the file's Lighting = DayNightConfig.Looks.Day:")
for k, v in Day.Lighting do
	set("Lighting", Lighting, k, v)
end
for _, pair in { { "Atmosphere", Day.Atmosphere }, { "BloomEffect", Day.Bloom }, { "SunRaysEffect", Day.SunRays }, { "ColorCorrectionEffect", Day.ColorCorrection }, { "ColorGradingEffect", Day.ColorGrading } } do
	local inst = Lighting:FindFirstChildOfClass(pair[1])
	if inst and pair[2] then
		for k, v in pair[2] do
			set(pair[1], inst, k, v)
		end
	else
		say("  no %s in Lighting", pair[1])
	end
end

local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
if not clouds then
	clouds = Instance.new("Clouds")
	clouds.Name = "Clouds"
	clouds:SetAttribute("MapUpdate", true)
	clouds.Parent = workspace.Terrain
end
clouds.Cover = 0.536
clouds.Density = 0.6
clouds.Color = Color3.new(1, 1, 1)
clouds.Enabled = true
say("Clouds under Terrain: Cover %.3f, Density %.1f", clouds.Cover, clouds.Density)
G.waypoint("Map update look")
return table.concat(report, "\n")
