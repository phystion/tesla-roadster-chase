--!strict
-- DataService (RoadsterKit stub): no DataStore, no saving. VehicleService asks it for a player's profile (the look)
-- and stats (top speed, acceleration, grip, jet times); both come from one fixed profile:
--   default: every upgrade (Boost / Speed / Handling 5) + the fastest engine (Aurora): top speed 191.1 studs/s
--   kit setting StockCar = true (or the Workspace attribute RoadsterKitStock = true): the stock car, 120 studs/s
-- The numbers are the game's own Config.stats on that profile. Change the setting any time, also in a running test:
-- KitService re-applies it to every car.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local KitSettings = require(Shared:WaitForChild("KitSettings"))

local DataService = {}

DataService.StockAttribute = "RoadsterKitStock"

local function stock(): boolean
	local w = workspace:GetAttribute(DataService.StockAttribute)
	if type(w) == "boolean" then
		return w
	end
	return KitSettings.get("StockCar") == true
end

local cache: { [boolean]: any } = {}
local function profile(): any
	local s = stock()
	local p = cache[s]
	if not p then
		p = Config.newProfile()
		if not s then
			p.levels = { Boost = 5, Speed = 5, Handling = 5 }
			p.equipped.Engine = "Aurora"
			p.owned.Engine.Aurora = true
		end
		p.tutorialDone = true
		cache[s] = p
	end
	return p
end

function DataService:get(_player: Player): any
	return profile()
end

function DataService:stats(_player: Player): any
	local p = profile()
	return Config.stats(p.levels, p.equipped, 0)
end

function DataService:isStock(): boolean
	return stock()
end

return DataService
