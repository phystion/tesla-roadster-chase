--!strict
-- ShopService: everything bought or claimed from the menus — the daily gift
-- streak, the coin shop, Glam Pass rewards — plus saving settings. All prices,
-- rewards and timings come from Config; the client only asks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local Services = script.Parent
local DataService = require(Services.DataService)

local ShopService = {}

local SETTINGS: { [string]: string } = {
	Music = "number",
	Sfx = "number",
	Bumps = "boolean",
	Hints = "boolean",
}

local function grantItem(player: Player, itemId: string)
	if not Config.ShopById[itemId] then
		return
	end
	DataService:Update(player, function(d)
		d.Owned[itemId] = true
	end)
end

-- 0 = can't claim yet; otherwise the streak day (1..7) the next claim pays
function ShopService:DailyDay(data): number
	local now = os.time()
	if data.DailyLast > 0 and now - data.DailyLast < Config.DailySeconds then
		return 0
	end
	local day = data.DailyDay + 1
	if data.DailyLast == 0 or now - data.DailyLast > Config.DailyStreakBreak or day > #Config.DailyGift then
		day = 1
	end
	return day
end

function ShopService:Init()
	Net.on("DailyClaim", function(player)
		local data = DataService:Peek(player)
		if not data then
			return
		end
		local day = self:DailyDay(data)
		if day == 0 then
			Net.fire(player, "Notify", "Info", "Come back later for your next gift!")
			return
		end
		local gift = Config.DailyGift[day]
		DataService:Update(player, function(d)
			d.DailyDay = day
			d.DailyLast = os.time()
		end)
		DataService:Reward(player, gift.coins or 0, 10, "daily")
		if gift.item then
			grantItem(player, gift.item)
		end
		local extra = if gift.item and Config.ShopById[gift.item] then " + " .. Config.ShopById[gift.item].name else ""
		Net.fire(player, "Notify", "Gift", ("Day %d gift: %d coins%s!"):format(day, gift.coins or 0, extra))
	end)

	Net.on("ShopBuy", function(player, itemId)
		local item = Config.ShopById[itemId]
		if not item then
			return
		end
		if DataService:Owns(player, itemId) then
			Net.fire(player, "Notify", "Info", "You already have " .. item.name)
			return
		end
		if not DataService:Spend(player, item.price) then
			Net.fire(player, "Notify", "Info", "Not enough coins yet - go on a ride!")
			return
		end
		grantItem(player, itemId)
		Net.fire(player, "Notify", "Success", "You got " .. item.name .. "!")
	end)

	Net.on("PassClaim", function(player, level)
		level = math.floor(level)
		local reward = Config.Pass[level]
		local data = DataService:Peek(player)
		if not reward or not data then
			return
		end
		local myLevel = Config.levelFromXP(data.XP)
		if myLevel < level then
			Net.fire(player, "Notify", "Info", ("Reach level %d to claim this"):format(level))
			return
		end
		local key = tostring(level)
		if data.PassClaimed[key] then
			return
		end
		DataService:Update(player, function(d)
			d.PassClaimed[key] = true
		end)
		if reward.coins then
			DataService:Reward(player, reward.coins, 0, "pass")
			Net.fire(player, "Notify", "Gift", ("Glam Pass: %d coins!"):format(reward.coins))
		elseif reward.item then
			grantItem(player, reward.item)
			Net.fire(player, "Notify", "Gift", "Glam Pass: " .. Config.ShopById[reward.item].name .. "!")
		end
	end)

	Net.on("SettingSet", function(player, key, value)
		local kind = SETTINGS[key]
		if not kind or typeof(value) ~= kind then
			return
		end
		if kind == "number" then
			value = math.clamp(value, 0, 1)
		end
		DataService:Update(player, function(d)
			d.Settings[key] = value
		end)
	end)
end

function ShopService:Start() end

return ShopService
