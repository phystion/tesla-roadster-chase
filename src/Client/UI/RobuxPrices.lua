--!strict
-- RobuxPrices: the LOCAL PLAYER's Robux price of every developer product and game pass, read at
-- runtime.
--
-- Managed pricing is on for every product and pass (regional prices + price tests), so a
-- number typed into the UI is a "hard-coded price": the prompt would charge the player's
-- regional price while the button showed something else. Every Robux number on screen comes
-- from here.
-- ProgressConfig.Products[key].robux is never displayed (only the default / sort order).
--
-- On the client, MarketplaceService:GetProductInfoAsync(id, InfoType.Product).PriceInRobux is
-- the price this player pays (InfoType.GamePass for the game passes). All products and passes
-- are requested together (the engine batches concurrent calls); the ones that fail retry with
-- backoff (2, 4, 8 ... 60 s), and every price is refreshed every 10 minutes (price tests can
-- move it during a session). Keys: ProgressConfig.Products keys (cash packs, engines, doors,
-- the Crate_* products, StarterPack; retired ones are skipped) and ProgressConfig.Passes keys
-- (Premium, Cash2x, VIP, Galaxy_Violet, Galaxy_Rose). An id of 0 (not created yet) is never
-- fetched: only the Robux icon shows.
--
-- API:
--   RobuxPrices.get(key) -> number?            nil until the price has arrived
--   RobuxPrices.changed: RBXScriptSignal       fires (key, price) when a price arrives / changes
--   RobuxPrices.load()                         start fetching (idempotent; get / bind call it)
--   RobuxPrices.bind(label, key, fmt?) -> ()   keeps a TextLabel's Text on the price ("" until
--                                              known, so only the Robux icon shows); fmt(price)
--                                              -> string, default commas. Stops with the label.
--   RobuxPrices.text(key) -> string            the formatted price or ""

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProgressConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ProgressConfig") :: any)

local RobuxPrices = {}

local prices: { [string]: number } = {}
local event = Instance.new("BindableEvent")
RobuxPrices.changed = event.Event

local REFRESH = 600
local started = false

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- The id and info type behind a key: a developer product, or a game pass.
local function lookup(key: string): (number?, Enum.InfoType?)
	local p = ProgressConfig.Products[key]
	if p then
		return if p.retired then nil else p.id, Enum.InfoType.Product
	end
	local pass = ProgressConfig.Passes and ProgressConfig.Passes[key]
	if pass then
		return pass.id, Enum.InfoType.GamePass
	end
	return nil, nil
end

local function fetchOne(key: string): boolean
	local id, infoType = lookup(key)
	if not id or id <= 0 or not infoType then
		return true -- nothing to read (not a real product / pass yet): never retry
	end
	local ok, info = pcall(function()
		local m = MarketplaceService :: any
		if m.GetProductInfoAsync then
			return m:GetProductInfoAsync(id, infoType)
		end
		return m:GetProductInfo(id, infoType)
	end)
	if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
		local price = info.PriceInRobux
		if prices[key] ~= price then
			prices[key] = price
			event:Fire(key, price)
		end
		return true
	end
	return false
end

-- one pass over the given keys, all in parallel (transparent batching); returns the failures
local function pass(keys: { string }): { string }
	local failed = {}
	local left = #keys
	local done = Instance.new("BindableEvent")
	for _, key in keys do
		task.spawn(function()
			if not fetchOne(key) then
				table.insert(failed, key)
			end
			left -= 1
			if left == 0 then
				done:Fire()
			end
		end)
	end
	if left > 0 then
		done.Event:Wait()
	end
	done:Destroy()
	return failed
end

function RobuxPrices.load()
	if started then
		return
	end
	started = true
	-- every product (ProductOrder first, then the rest, e.g. the crate products) and every pass
	local all = table.clone(ProgressConfig.ProductOrder)
	for key in ProgressConfig.Products do
		if not table.find(all, key) then
			table.insert(all, key)
		end
	end
	for _, key in ProgressConfig.PassOrder or {} do
		table.insert(all, key)
	end
	task.spawn(function()
		while true do
			local keys = table.clone(all)
			local wait = 2
			while #keys > 0 do
				keys = pass(keys)
				if #keys > 0 then
					task.wait(wait)
					wait = math.min(wait * 2, 60)
				end
			end
			task.wait(REFRESH)
		end
	end)
end

function RobuxPrices.get(key: string): number?
	RobuxPrices.load()
	return prices[key]
end

function RobuxPrices.text(key: string, fmt: ((number) -> string)?): string
	local price = RobuxPrices.get(key)
	if not price then
		return ""
	end
	return if fmt then fmt(price) else commas(price)
end

function RobuxPrices.bind(label: TextLabel | TextButton, key: string, fmt: ((number) -> string)?)
	label.Text = RobuxPrices.text(key, fmt)
	local conn: RBXScriptConnection
	conn = RobuxPrices.changed:Connect(function(k: string)
		if k ~= key then
			return
		end
		if not label.Parent then
			conn:Disconnect()
			return
		end
		label.Text = RobuxPrices.text(key, fmt)
	end)
	label.Destroying:Connect(function()
		conn:Disconnect()
	end)
end

return RobuxPrices
