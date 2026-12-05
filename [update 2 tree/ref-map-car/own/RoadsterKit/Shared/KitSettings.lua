--!strict
-- KitSettings (RoadsterKit): every setting of the kit, with its default. A map needs none of them set.
-- Set them as ATTRIBUTES ON THE RoadsterKit FOLDER (the one you dropped into ServerScriptService), in Studio's
-- Properties panel. The Loader copies them onto ReplicatedStorage.Shared when the game starts, where the server and
-- every client read them through this module.
--   StockCar    boolean  false   true = the stock car (120 studs/s); false = every upgrade + the fastest engine (191)
--   Hud         boolean  true    the driving HUD (speed, BOOST / FLY, touch pedals and steering, RESPAWN)
--   Boost       boolean  true    BOOST (Left Shift / gamepad B / the touch button)
--   Fly         boolean  true    FLY, the jump and the flip (Space / gamepad A / the touch button)
--   WallRide    boolean  true    driving up building walls
--   RespawnKey  string   "R"     an Enum.KeyCode name; gamepad D-pad down and the HUD button always work
-- Found from the map by itself when the game starts; set one only where that guess is wrong:
--   WorldMin    Vector3  the playable box's low corner (X / Z: leaving it puts the car back; Y: the floor)
--   WorldMax    Vector3  its high corner (Y - 25 = the jets' ceiling)
--   FloorY      number   only the floor (under it = fell out of the world)
--   CeilingY    number   only the jets' ceiling
-- The spawn is not a setting: a part named RoadsterSpawn anywhere in Workspace (nose along its front), else the
-- map's SpawnLocation, else drivable ground near the map's middle.
local KitSettings = {}

KitSettings.Defaults = {
	StockCar = false,
	Hud = true,
	Boost = true,
	Fly = true,
	WallRide = true,
	RespawnKey = "R",
}
KitSettings.Overrides = { WorldMin = "Vector3", WorldMax = "Vector3", FloorY = "number", CeilingY = "number" }

local holder: Instance = script.Parent :: Instance -- ReplicatedStorage.Shared at run time

-- The value in force: the attribute if it has the default's type, else the default (overrides: nil when unset).
function KitSettings.get(name: string): any
	local v = holder:GetAttribute(name)
	local d = (KitSettings.Defaults :: any)[name]
	if d ~= nil then
		return if typeof(v) == typeof(d) then v else d
	end
	local t = (KitSettings.Overrides :: any)[name]
	if t ~= nil then
		return if typeof(v) == t then v else nil
	end
	return v
end

function KitSettings.changed(name: string, fn: () -> ()): RBXScriptConnection
	return holder:GetAttributeChangedSignal(name):Connect(fn)
end

-- (the Loader, server) copy the kit folder's attributes here, defaults filled in
function KitSettings.publish(from: Instance)
	for name, d in KitSettings.Defaults :: any do
		local v = from:GetAttribute(name)
		holder:SetAttribute(name, if typeof(v) == typeof(d) then v else d)
	end
	for name, t in KitSettings.Overrides :: any do
		local v = from:GetAttribute(name)
		holder:SetAttribute(name, if typeof(v) == t then v else nil)
	end
end

return KitSettings
