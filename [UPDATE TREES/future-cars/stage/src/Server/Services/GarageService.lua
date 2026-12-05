--!strict
-- GarageService: upgrade and car item purchases (every Config.Cosmetics slot, engines and
-- wings included), validated against Config prices and the player's cash. Items without a
-- cash cost come only from crates or Robux (ShopService).
-- In a chase (2026-10-24, user: "when player presses shop let them during poliece chase") buying
-- and equipping work too, but the chase's fine (player attribute ChaseFine) stays out of reach:
-- a cash purchase may not take cash below it, so spending can't dodge the fine (it is taken
-- from cash when caught, and when leaving mid-chase). Nothing here touches the car or the chase:
-- VehicleService:applyLook only re-sets the car's attributes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local GarageService = {}

-- A refused buy's reason, to the player (Lib/Notices -> UI/Notice, over the shop panel; 2026-11-07: it was a top toast under it)
local function tell(player: Player, key: string, n: number?)
	pcall(function()
		require((script.Parent.Parent :: any).Lib.Notices).tell(player, key, n)
	end)
end

-- The cash a chase keeps back for its fine (0 outside a chase).
function GarageService.reserve(player: Player): number
	local heat = player:GetAttribute("Heat")
	if type(heat) ~= "number" or heat <= 0 then
		return 0
	end
	local fine = player:GetAttribute("ChaseFine")
	return if type(fine) == "number" and fine == fine and fine > 0 then math.floor(fine) else 0
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- Spends `price` unless that would leave less than the chase's fine. Tells the player why not.
function GarageService.spend(player: Player, profile: any, price: number): boolean
	local keep = GarageService.reserve(player)
	if keep > 0 and profile.cash >= price and profile.cash - price < keep then
		tell(player, "fine", keep) -- KEEP $x FOR THE FINE
		return false
	end
	if not DataService:spendCash(player, price) then
		tell(player, "cash")
		return false
	end
	return true
end

local function buy(player: Player, category: string, id: any, equipOnly: boolean)
	local profile = DataService:get(player)
	if not profile then
		return
	end
	local prices = Config.UpgradePrices[category]
	if prices and not equipOnly then
		local current = profile.levels[category] or 0
		local price = prices[current + 1]
		if not price then
			tell(player, "maxed")
			return
		end
		if not GarageService.spend(player, profile, price) then
			return
		end
		profile.levels[category] = current + 1
		DataService:push(player)
		Net.fire(player, "Notify", string.upper(category) .. " LEVEL " .. (current + 1))
		return
	end
	if type(id) ~= "string" or #id > 40 then
		return
	end
	local item = Config.findCosmetic(category, id)
	if not item then
		return
	end
	local owned = profile.owned[category]
	if item.default then
		owned[item.id] = true
	end
	if not owned[item.id] then
		if equipOnly then
			tell(player, "buyFirst")
			return
		end
		if type(item.cost) ~= "number" then
			return -- crate drop / Robux only (ShopService)
		end
		if not GarageService.spend(player, profile, item.cost) then
			return
		end
		owned[item.id] = true
	end
	profile.equipped[category] = item.id
	DataService:push(player)
	Net.fire(player, "Notify", string.upper(item.name) .. " EQUIPPED")
end

function GarageService:Init()
	Net.on("Buy", function(player, category, id)
		if type(category) == "string" and #category <= 20 then
			buy(player, category, id, false)
		end
	end)
	Net.on("Equip", function(player, category, id)
		if #category <= 20 then
			buy(player, category, id, true)
		end
	end)
end

return GarageService
