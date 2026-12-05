--!strict
-- ShopService: crates and Robux (numbers in ProgressConfig, items in Config.Cosmetics).
--   Crates: bought with cash (BuyCrate: pay, then open at once) or opened from the inventory
--   (OpenCrate: crates from daily rewards / quests). The server rolls with its own RNG, grants
--   the item into the profile (a duplicate pays its rarity's refund in cash) and only then
--   sends CrateResult, so the reveal animation only shows what is already yours.
--   Robux: Developer Products (ProgressConfig.Products; id 0 = not created yet, the client
--   prompt stays silent). ProcessReceipt grants once per PurchaseId: the ids are kept in the
--   profile (newest ReceiptMemory) and PurchaseGranted is returned only after the profile
--   saved, so a crash before the save makes Roblox retry and the retry grants again. A crate
--   product (Crate_Street / Crate_Pro, 2026-10-23) puts the crate in the inventory (saved with
--   the receipt) and the client opens it at once (OpenCrate: the normal reveal). Retired products
--   (the wing products, off sale) still grant a late receipt.
--   Game passes (ProgressConfig.Passes, 2026-10-23): on join every pass the player owns
--   (UserOwnsGamePassAsync, 3 tries) grants its items into the profile; a purchase in game
--   (PromptGamePassPurchaseFinished) grants and equips the whole set, saves, and sends Reward
--   { kind = "Robux", pass, slot, item } (PurchaseScreen). Items are never taken away (a failed or
--   negative check changes nothing). EquipSet(key) puts every owned item of a pass on.
--   Perk passes (economy v2, 2026-10-23: Cash2x, VIP; no items): every owned pass is kept in
--   profile.passes; ShopService publishes player attributes CashMulti (ChaseService multiplies
--   the cash earned in play by it) and VIP (the licence-plate badge, Visuals.setPlate); QuickOpen
--   (2026-10-24) sets QuickOpen (UI/ShopCrates skips the roll; the server's roll is unchanged).
--   Starter Pack (Products.StarterPack, a dev product): on offer for ProgressConfig.StarterPack
--   .days days after profile.firstJoin until bought (profile.starterPack); player attribute
--   StarterPackUntil (os.time) while on offer; the BuyStarterPack remote re-checks and prompts it
--   from the server. A receipt for it is always granted ($100k + a Pro crate into the inventory +
--   Signature Red, equipped, or its cash price when owned); it marks the pack bought.
--   Timed cash boost (Products.Boost_2x30, 2026-11-21: "a 30 minute 2x cash dev product"): a receipt gives
--   CashBoostService:give(player, mult, seconds) once per PurchaseId, the reward codes' grant (a running boost gets the
--   time added). Only when the whole time fits under CashBoost.MaxSeconds (the client prompts it only then); else
--   NotProcessedYet, nothing given, so Roblox offers the receipt again later instead of the time being cut.
--   Paid random items: crates are bought with cash or Robux; cash packs and Robux crates are
--   hidden by the UI for players whose PolicyService says ArePaidRandomItemsRestricted (player
--   attribute PaidRandomRestricted, true while unknown). A receipt is always honoured.
-- API: ShopService:giveCrate(player, crateId, n?) -> boolean (never a Premium crate: ProgressConfig.neverFree)
--      ShopService:grantProduct(player, key, purchaseId?) -> boolean (false = nothing given: NotProcessedYet)
--      ShopService:grantPass(player, key, equip) -> changes  ShopService:onPassPurchased(player, passId, purchased)
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ProgressConfig = require(Shared.ProgressConfig)
local Net = require(Shared.Net)
local IntroTest = require(Shared.IntroTest)
local DataService = require(script.Parent.DataService)

local ShopService = {}

-- CashBoostService and Shared/CashBoost (the Robux timed boost), looked up when a receipt needs them.
local function boostService(): any
	local mod = script.Parent:FindFirstChild("CashBoostService")
	local ok, m = pcall(function(): any
		return if mod then require(mod :: ModuleScript) else nil
	end)
	return if ok and type(m) == "table" then m else nil
end
local function cashBoost(): any
	local mod = Shared:FindFirstChild("CashBoost")
	local ok, m = pcall(function(): any
		return if mod then require(mod :: ModuleScript) else nil
	end)
	return if ok and type(m) == "table" then m else nil
end

-- The join-flow A/B test (Shared/IntroTest, 2026-10-28): Robux spent per arm, custom event
-- "IntroArmRobux" (value = Robux: a product's CurrencySpent, a pass's reference `robux`;
-- CustomField01 = the product / pass key, CustomField03 = the arm). Logged once per new grant.
local function logRobux(player: Player, key: string, robux: any)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "IntroArmRobux", if type(robux) == "number" then robux else 0, IntroTest.fields(player, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = key,
		}))
	end)
end

-- FREE REWARD (ProgressConfig.FreeReward; user's flow): each CLAIM press is one call.
--   not in the group  -> "join" (the client shows Roblox's join-group prompt)
--   in the group, first press -> "like" ("Like the game to claim reward"), stage = "liked-ask"
--   the next press    -> the cash, once per profile (claimed = true, saved), "granted"
-- Membership is re-checked on the server every press with a fresh GroupService:GetGroupsAsync
-- (never the cached Player:IsInGroup). One press at a time per player (busy), and the remote is
-- rate limited (NetDefs). Studio test hook: ShopService module attribute TestInGroup = true/false
-- overrides the membership answer (Studio only).
local freeBusy: { [Player]: boolean } = {}
local GroupService = game:GetService("GroupService")
local RunService = game:GetService("RunService")
local function inGroupFresh(player: Player, groupId: number): boolean?
	if RunService:IsStudio() then
		local t = script:GetAttribute("TestInGroup")
		if type(t) == "boolean" then
			return t
		end
	end
	local ok, groups = pcall(function()
		return GroupService:GetGroupsAsync(player.UserId)
	end)
	if not ok or type(groups) ~= "table" then
		return nil -- unknown (web error): the client is told to wait and try again
	end
	for _, g in groups do
		if type(g) == "table" and g.Id == groupId then
			return true
		end
	end
	return false
end
local function freeState(profile: any): any
	local fr = profile.freeReward
	if type(fr) ~= "table" then
		fr = { stage = "new", claimed = false }
		profile.freeReward = fr
	end
	return fr
end
local function claimFreeReward(player: Player): any
	local def = ProgressConfig.FreeReward
	local profile = DataService:get(player)
	if not profile or not def then
		return { state = "wait" }
	end
	local fr = freeState(profile)
	if fr.claimed then
		return { state = "claimed" }
	end
	if freeBusy[player] then
		return { state = "wait" }
	end
	freeBusy[player] = true
	local ok, result = pcall(function()
		local member = inGroupFresh(player, def.group)
		if member == nil then
			return { state = "wait" }
		end
		if not member then
			return { state = "join" }
		end
		if fr.stage ~= "liked-ask" then
			fr.stage = "liked-ask"
			DataService:push(player)
			return { state = "like" }
		end
		-- the grant: once, then saved
		fr.claimed = true
		fr.stage = "done"
		DataService:addCash(player, def.cash, "FreeReward")
		pcall(function()
			DataService:saveNow(player)
		end)
		return { state = "granted", cash = def.cash }
	end)
	freeBusy[player] = nil
	if not ok then
		warn("[ShopService] free reward:", result)
		return { state = "wait" }
	end
	return result
end

local rng = Random.new()
local MAX_CASH = 1e12

-- The cash a chase keeps back for its fine (0 outside a chase): crates can be bought during a
-- chase (2026-10-24, user: "when player presses shop let them during poliece chase"), but never
-- with the fine's money, so spending can't dodge it (GarageService does the same).
local function fineReserve(player: Player): number
	local heat = player:GetAttribute("Heat")
	if type(heat) ~= "number" or heat <= 0 then
		return 0
	end
	local fine = player:GetAttribute("ChaseFine")
	return if type(fine) == "number" and fine == fine and fine > 0 then math.floor(fine) else 0
end

-- Perk passes: player attributes from profile.passes. CashMulti = the passes' x on the cash earned in play
-- (nil = x1; Shared/CashBoost multiplies it with a reward code's timed boost and Admin Abuse's), VIP = the plate badge (nil = none).
local function applyPerks(player: Player, profile: any)
	local passes = if type(profile.passes) == "table" then profile.passes else {}
	local m = ProgressConfig.cashMulti(passes)
	player:SetAttribute("CashMulti", if m > 1 then m else nil)
	local vip, quick = false, false
	for key, on in passes do
		local def = ProgressConfig.Passes[key]
		if on == true and def and def.perk and def.perk.plate then
			vip = true
		end
		if on == true and def and def.perk and def.perk.quickOpen then
			quick = true
		end
	end
	player:SetAttribute("VIP", if vip then true else nil)
	-- QuickOpen pass: UI/ShopCrates shows the crate result at once (nil = the full roll)
	player:SetAttribute("QuickOpen", if quick then true else nil)
end

-- The Starter Pack's offer end (os.time) while it is on offer for this profile, else nil.
local function starterUntil(profile: any): number?
	local def = ProgressConfig.StarterPack
	if not def or not ProgressConfig.Products[def.product] or type(profile.firstJoin) ~= "number" then
		return nil
	end
	if type(profile.starterPack) == "table" and profile.starterPack.bought == true then
		return nil
	end
	local untilT = profile.firstJoin + def.days * 86400
	return if os.time() < untilT then untilT else nil
end
local function updateStarter(player: Player, profile: any)
	player:SetAttribute("StarterPackUntil", starterUntil(profile))
end

-- crate-eligible items by rarity (built once from Config)
local pools: { [string]: { { slot: string, item: any } } } = {}
for _, slot in Config.SlotOrder do
	for _, item in Config.Cosmetics[slot] or {} do
		if item.crate and item.rarity then
			pools[item.rarity] = pools[item.rarity] or {}
			table.insert(pools[item.rarity], { slot = slot, item = item })
		end
	end
end

local function rollRarity(crate: any): string
	local x = rng:NextNumber() * 100
	local acc = 0
	local last = "Common"
	for _, r in ProgressConfig.Rarities do
		local p = crate.odds[r] or 0
		if p > 0 and pools[r] and #pools[r] > 0 then
			last = r
			acc += p
			if x < acc then
				return r
			end
		end
	end
	return last
end

-- Rolls and grants one crate's item. Returns the result table sent to the client.
local function openOne(player: Player, profile: any, crateId: string): any
	local crate = ProgressConfig.Crates[crateId]
	local rarity, pick
	if crate.items then
		-- odds per item (the Premium crate, 2026-11-06): percent each, in crateTable's rows
		local rows = ProgressConfig.crateTable(crateId, Config)
		local total = 0
		for _, row in rows do
			total += row.pct
		end
		local x = rng:NextNumber() * total
		local chosen = rows[#rows]
		for _, row in rows do
			x -= row.pct
			if x < 0 then
				chosen = row
				break
			end
		end
		rarity, pick = chosen.rarity, { slot = chosen.slot, item = chosen.item }
	else
		rarity = rollRarity(crate)
		local pool = pools[rarity]
		pick = pool[rng:NextInteger(1, #pool)]
	end
	local owned = profile.owned[pick.slot]
	local dup = owned[pick.item.id] == true
	local refund = 0
	if dup then
		refund = ProgressConfig.Rarity[pick.item.rarity or rarity].refund -- (the item's own rarity: a Premium row shows another colour, 2026-11-07)
		profile.cash = math.min(MAX_CASH, profile.cash + refund)
	else
		owned[pick.item.id] = true
	end
	return { crate = crateId, slot = pick.slot, item = pick.item.id, rarity = rarity, dup = dup, refund = refund }
end

-- A crate was bought (cash or Robux): counted ("crates", a lifetime total; its BUY CRATE starter mission is
-- gone since 2026-11-01), and every crate opened counts for OPEN CRATE ("opens").
local function countCrate(player: Player, metric: string?)
	pcall(function()
		local PS = script.Parent:FindFirstChild("ProgressionService")
		if PS then
			require(PS):record(player, metric or "crates", 1)
		end
	end)
end

local function buyCrate(player: Player, crateId: string)
	local crate = ProgressConfig.Crates[crateId]
	local profile = DataService:get(player)
	if not crate or not profile or type(crate.cost) ~= "number" then -- (no cost: Robux only, the Premium crate)
		return
	end
	local keep = fineReserve(player)
	if keep > 0 and profile.cash >= crate.cost and profile.cash - crate.cost < keep then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "fine", keep) end) -- (UI/Notice: KEEP $x FOR THE FINE)
		return
	end
	if not DataService:spendCash(player, crate.cost) then
		pcall(function() require((script.Parent.Parent :: any).Lib.Notices).tell(player, "cash") end) -- (UI/Notice: NOT ENOUGH CASH)
		return
	end
	countCrate(player)
	local result = openOne(player, profile, crateId)
	countCrate(player, "opens") -- (a bought crate opens at once)
	DataService:push(player)
	Net.fire(player, "CrateResult", result)
end

local function openCrate(player: Player, crateId: string)
	local profile = DataService:get(player)
	if not ProgressConfig.Crates[crateId] or not profile then
		return
	end
	local n = profile.crates[crateId] or 0
	if n <= 0 then
		return
	end
	profile.crates[crateId] = n - 1
	local result = openOne(player, profile, crateId)
	countCrate(player, "opens")
	DataService:push(player)
	Net.fire(player, "CrateResult", result)
end

-- Crates into a profile's inventory: the one place they are added. The caller pushes.
local function addCrates(profile: any, crateId: string, n: number?)
	profile.crates[crateId] = math.min(999, (profile.crates[crateId] or 0) + (n or 1))
end

-- FREE crates into the inventory (daily rewards, quests, career, missions, codes, Admin Abuse's run). The caller pushes. True when
-- given. NEVER a free Premium crate (user, 2026-11-07: "we should NEVER give premium crates for free"): a crate with `neverFree`
-- (ProgressConfig.neverFree) is refused here whoever asks, with a warn, and nothing is given; only a Robux purchase adds one
-- (grantProduct -> addCrates, never through here).
function ShopService:giveCrate(player: Player, crateId: string, n: number?): boolean
	if ProgressConfig.neverFree and ProgressConfig.neverFree(crateId) then
		local src, line = debug.info(2, "sl")
		warn(("[ShopService] refused: %s x%s for %s: a %s crate is never given for free, only bought with Robux (asked by %s:%s)"):format(
			tostring(crateId), tostring(n or 1), player.Name, tostring(crateId), tostring(src), tostring(line)))
		return false
	end
	local profile = DataService:get(player)
	if profile and ProgressConfig.Crates[crateId] then
		addCrates(profile, crateId, n)
		return true
	end
	return false
end

-- Grants a product. An item already owned (bought twice) pays its cash price instead.
function ShopService:grantProduct(player: Player, key: string, purchaseId: string?): boolean
	local product = ProgressConfig.Products[key]
	local profile = DataService:get(player)
	if not product or not profile then
		return false
	end
	local reward: { [string]: any } = { kind = "Robux", product = key }
	if type(product.boost) == "table" then
		-- the timed cash boost (Boost_2x30): CashBoostService's own grant, nothing else touched. Not granted when its whole
		-- time doesn't fit under the cap (false = NotProcessedYet: no Robux taken for time that would be cut off).
		local mult, seconds = tonumber(product.boost.mult), tonumber(product.boost.seconds)
		local Boost, CB = boostService(), cashBoost()
		if not Boost or not Boost.give or not CB or not CB.fits or not mult or not seconds then
			warn("[ShopService] product", key, "can't give its boost")
			return false
		end
		if not CB.fits(player, seconds) then
			warn("[ShopService] product", key, "not granted yet: the boost is full (", CB.MaxSeconds, "s )")
			return false
		end
		if not Boost:give(player, mult, seconds) then
			return false
		end
		reward.boost = { mult = mult, seconds = math.floor(seconds) }
	elseif product.cash then
		profile.cash = math.min(MAX_CASH, profile.cash + product.cash)
		reward.cash = product.cash
	elseif product.crate then
		-- a crate for Robux: saved in the inventory with the receipt; the client opens it at once
		-- (OpenCrate -> the same server roll and reveal as a cash crate)
		if not ProgressConfig.Crates[product.crate] then
			warn("[ShopService] product", key, "names a missing crate")
			return false
		end
		local count = math.max(1, math.floor(tonumber(product.count) or 1)) -- (5 a purchase since 2026-10-27)
		addCrates(profile, product.crate, count) -- (a Robux purchase: the only way a never-free crate, Premium, is added)
		countCrate(player)
		reward.crate = product.crate
		reward.count = count
	elseif product.bundle then
		-- the Starter Pack: cash + a crate into the inventory + an item (its cash price if owned).
		-- Not x the cash passes. `crates` (not `crate`): the client must not open it at once.
		local b = product.bundle
		local cash = math.max(0, math.floor(tonumber(b.cash) or 0))
		if type(b.item) == "table" then
			local slot, id = b.item[1], b.item[2]
			local item = Config.findCosmetic(slot, id)
			local owned = profile.owned[slot]
			if item and type(owned) == "table" then
				if owned[id] then
					cash += item.cost or 0
				else
					owned[id] = true
					profile.equipped[slot] = id
					reward.slot, reward.item = slot, id
				end
			end
		end
		if type(b.crate) == "string" and ProgressConfig.Crates[b.crate] then
			addCrates(profile, b.crate, 1) -- (bought with Robux too)
			reward.crates = { [b.crate] = 1 }
		end
		profile.cash = math.min(MAX_CASH, profile.cash + cash)
		reward.cash = cash
		reward.bundle = key
		if ProgressConfig.StarterPack and key == ProgressConfig.StarterPack.product then
			profile.starterPack = { bought = true, at = os.time() }
			updateStarter(player, profile)
		end
	elseif product.item then
		local slot, id = product.item[1], product.item[2]
		local item = Config.findCosmetic(slot, id)
		if not item then
			warn("[ShopService] product", key, "names a missing item")
			return false
		end
		if profile.owned[slot][id] then
			local cash = item.cost or 0
			profile.cash = math.min(MAX_CASH, profile.cash + cash)
			reward.cash = cash
		else
			profile.owned[slot][id] = true
			profile.equipped[slot] = id -- a progress item: on at once
			reward.slot, reward.item = slot, id
		end
	end
	if purchaseId then
		table.insert(profile.receipts, purchaseId)
		while #profile.receipts > ProgressConfig.ReceiptMemory do
			table.remove(profile.receipts, 1)
		end
	end
	DataService:push(player)
	Net.fire(player, "Reward", reward)
	return true
end

local function keyForProduct(productId: number): string?
	if productId <= 0 then
		return nil
	end
	for key, p in ProgressConfig.Products do
		if p.id == productId then
			return key
		end
	end
	return nil
end

function ShopService.processReceipt(info: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = DataService:get(player)
	if not profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	if table.find(profile.receipts, purchaseId) then
		-- granted earlier (a retry): answer granted only once that grant is saved (a first try
		-- whose saveNow failed left the grant in the session only)
		if DataService:saveNow(player) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = keyForProduct(info.ProductId)
	if not key then
		warn("[ShopService] receipt for an unknown product", info.ProductId)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not ShopService:grantProduct(player, key, purchaseId) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if not DataService:saveNow(player) then
		-- the grant stays in this session (the id is recorded): a retry here answers granted
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	logRobux(player, key, info.CurrencySpent)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Game passes ------------------------------------------------------------------------------

-- Grants every item of pass `key` the profile lacks; equip = put the whole set on (a purchase).
-- Returns how many items were new. Never removes anything.
function ShopService:grantPass(player: Player, key: string, equip: boolean): number
	local profile = DataService:get(player)
	if not profile or not ProgressConfig.Passes[key] then
		return 0
	end
	local n = 0
	-- every owned pass is remembered (perk passes have no items to show it)
	if type(profile.passes) ~= "table" then
		profile.passes = {}
	end
	if profile.passes[key] ~= true then
		profile.passes[key] = true
		n += 1
	end
	-- a pass's one-time cash gift (VIP since 2026-10-24, user: "make vip give a cash bonus too ... 100k
	-- cash"): paid once per player, in game or on the join check (bought on the website / before the
	-- gift existed); remembered as passes["<key>_gift"], which the sanitizer keeps like any pass key
	local gift = ProgressConfig.Passes[key].perk and ProgressConfig.Passes[key].perk.gift
	if type(gift) == "number" and gift > 0 and profile.passes[key .. "_gift"] ~= true then
		profile.passes[key .. "_gift"] = true
		DataService:addCash(player, gift, key .. "Gift")
		n += 1
	end
	applyPerks(player, profile)
	for _, e in ProgressConfig.passItems(key, Config) do
		local owned = profile.owned[e.slot]
		if type(owned) == "table" then
			if not owned[e.item.id] then
				owned[e.item.id] = true
				n += 1
			end
			if equip then
				profile.equipped[e.slot] = e.item.id
			end
		end
	end
	return n
end

-- A pass bought in game (MarketplaceService.PromptGamePassPurchaseFinished on the server): grant
-- and equip the set, save, celebrate. The event comes from Roblox, never from a client.
function ShopService:onPassPurchased(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	local key = ProgressConfig.passKey(passId)
	if not key then
		return
	end
	DataService:onReady(player, function()
		self:grantPass(player, key, true)
		DataService:push(player)
		logRobux(player, key, ProgressConfig.Passes[key].robux)
		pcall(function()
			DataService:saveNow(player)
		end)
		local first = ProgressConfig.passItems(key, Config)[1] -- nil for a perk pass (2x Cash, VIP)
		Net.fire(player, "Reward", { kind = "Robux", pass = key, slot = first and first.slot, item = first and first.item.id })
	end)
end

-- On join: every pass the player owns (bought on the website, in another server, or before a data
-- problem) grants its items. Up to 3 tries per pass; a failed check changes nothing.
local function syncPasses(player: Player)
	for key, pass in ProgressConfig.Passes do
		if type(pass.id) == "number" and pass.id > 0 then
			task.spawn(function()
				local owns = false
				for attempt = 1, 3 do
					local ok, result = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
					end)
					if ok then
						owns = result == true
						break
					end
					task.wait(2 ^ attempt)
				end
				if owns and player.Parent and ShopService:grantPass(player, key, false) > 0 then
					DataService:push(player)
				end
			end)
		end
	end
end

-- EquipSet: put on every owned item of a pass at once (the ROBUX tab's set card).
local function equipSet(player: Player, key: string)
	local profile = DataService:get(player)
	if not profile or not ProgressConfig.Passes[key] then
		return
	end
	-- (allowed in a chase since 2026-10-24: equipping costs nothing and only re-sets the car's
	-- look attributes)
	local any = false
	for _, e in ProgressConfig.passItems(key, Config) do
		local owned = profile.owned[e.slot]
		if type(owned) == "table" and owned[e.item.id] then
			profile.equipped[e.slot] = e.item.id
			any = true
		end
	end
	if any then
		DataService:push(player)
	end
end

local function checkPolicy(player: Player)
	player:SetAttribute("PaidRandomRestricted", true)
	task.spawn(function()
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and type(info) == "table" and player.Parent then
			player:SetAttribute("PaidRandomRestricted", info.ArePaidRandomItemsRestricted == true)
		end
	end)
end

function ShopService:Init()
	DataService:addSanitizer(function(profile, raw)
		if type(raw.receipts) == "table" then
			for _, id in raw.receipts do
				if type(id) == "string" and #id <= 64 and #profile.receipts < ProgressConfig.ReceiptMemory then
					table.insert(profile.receipts, id)
				end
			end
		end
		if type(raw.crates) == "table" then
			for id in ProgressConfig.Crates do
				local n = tonumber(raw.crates[id])
				if n and n == n then
					profile.crates[id] = math.clamp(math.floor(n), 0, 999)
				end
			end
		end
		-- economy v2 (2026-10-23): owned passes (unknown keys kept too), the Starter Pack and the
		-- first join (its offer window; profiles from before get it from now)
		profile.passes = {}
		if type(raw.passes) == "table" then
			for k, v in raw.passes do
				if type(k) == "string" and #k <= 40 and v == true then
					profile.passes[k] = true
				end
			end
		end
		local sp = raw.starterPack
		profile.starterPack = if type(sp) == "table" and sp.bought == true
			then { bought = true, at = if type(sp.at) == "number" and sp.at == sp.at then math.floor(sp.at) else 0 }
			else { bought = false }
		local fj = raw.firstJoin
		profile.firstJoin = if type(fj) == "number" and fj == fj and fj > 0 and fj <= os.time() + 86400
			then math.floor(fj)
			else os.time()
	end)
	DataService:addSanitizer(function(profile, raw)
		-- FREE REWARD progress: { stage = "new" | "liked-ask" | "done", claimed = bool }
		local fr = raw.freeReward
		local stage, claimed = "new", false
		if type(fr) == "table" then
			claimed = fr.claimed == true
			if fr.stage == "liked-ask" or fr.stage == "done" then
				stage = fr.stage
			end
		end
		profile.freeReward = { stage = if claimed then "done" else stage, claimed = claimed }
	end, "ShopService")
	Net.handle("ClaimFreeReward", claimFreeReward)
	Players.PlayerRemoving:Connect(function(p)
		freeBusy[p] = nil
	end)
	Net.on("BuyCrate", function(player, crateId)
		if #crateId <= 20 then
			buyCrate(player, crateId)
		end
	end)
	Net.on("OpenCrate", function(player, crateId)
		if #crateId <= 20 then
			openCrate(player, crateId)
		end
	end)
	Net.on("EquipSet", function(player, key)
		if #key <= 40 then
			equipSet(player, key)
		end
	end)
	-- the Starter Pack's BUY: re-checked here, then the purchase prompt from the server (silent
	-- while the product id is still 0)
	Net.on("BuyStarterPack", function(player)
		local profile = DataService:get(player)
		local def = ProgressConfig.StarterPack
		local product = def and ProgressConfig.Products[def.product]
		if not profile or not product or product.id <= 0 or starterUntil(profile) == nil then
			return
		end
		-- the pack holds a Pro crate (a paid random item): never prompted where PolicyService
		-- restricts those (true while still unknown), same as the UI hiding it
		if player:GetAttribute("PaidRandomRestricted") ~= false then
			return
		end
		pcall(function()
			MarketplaceService:PromptProductPurchase(player, product.id)
		end)
	end)
	MarketplaceService.ProcessReceipt = ShopService.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		ShopService:onPassPurchased(player, passId, purchased)
	end)
end

function ShopService:Start()
	Players.PlayerAdded:Connect(checkPolicy)
	for _, p in Players:GetPlayers() do
		checkPolicy(p)
	end
	-- owned game passes grant their items once the profile is loaded; the perks remembered in
	-- the profile apply at once, and the Starter Pack offer is published
	local function ready(player: Player)
		local profile = DataService:get(player)
		if profile then
			-- a profile that never went through the sanitizer (a Studio session without a store,
			-- or a temporary session after a failed load: both start from Config.newProfile)
			-- gets the same defaults the sanitizer gives every loaded profile, so the Starter
			-- Pack's window starts at this join there too (2026-10-24: the user's Studio test showed
			-- no Starter Pack card because firstJoin was missing)
			if type(profile.firstJoin) ~= "number" then
				profile.firstJoin = os.time()
			end
			if type(profile.starterPack) ~= "table" then
				profile.starterPack = { bought = false }
			end
			if type(profile.passes) ~= "table" then
				profile.passes = {}
			end
			applyPerks(player, profile)
			updateStarter(player, profile)
		end
		syncPasses(player)
	end
	DataService:OnProfileReady(ready)
	for _, p in Players:GetPlayers() do
		if DataService:get(p) then
			ready(p)
		end
	end
end

return ShopService
