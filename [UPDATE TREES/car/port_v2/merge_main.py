# Roadster V2 into the main game (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2. It should be the rarest crate
# item. .01% in 10k crate and .05% in the 25k crate. Should be its own rarity, and it should have the accelaration, top speed addition, look, and hitting cars twice as
# far. Add a Premium Crate -> use Astra to make it look cool and make it so its a 1% chance of the Roadster V2, 4% of the rainbow pulse, 10% of the rainbow trail, 25% of
# the Plasma Pink Jet, 60% of the 24k Gold wheels. Each crate should cost 129 robux, and 499 for x5").
#
# Hunks: each anchor must be found exactly once in the file as it is on disk NOW (other sessions port into the same files); a hunk whose result is already there is
# skipped, so this can run again. New files come from stage\src. Run only while holding build\PORT_LOCK.txt.
#   python -I merge_main.py [--dry] [--root <a src folder, default main's>]
import argparse, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
MAIN_SRC = r"C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\src"
STAGE = os.path.join(HERE, "stage", "src")

HUNKS = []  # (file under src, anchor, replacement)


def hunk(path, anchor, replacement):
    HUNKS.append((path, anchor, replacement))


# ---------------------------------------------------------------- Config ---------------------------------------------------------------------------------
hunk(r"Shared\Config.lua",
     'Config.SlotOrder = { "Engine", "Wing", "Paint", "Rims", "Doors", "Tint", "Underglow", "BoostColor", "Trail", "Interior" }',
     '-- (Body: 2026-11-06, the car itself: the Roadster or the Roadster V2, the crate car; its car attribute "Body" picks the look, VisualsV2)\n'
     'Config.SlotOrder = { "Engine", "Body", "Wing", "Paint", "Rims", "Doors", "Tint", "Underglow", "BoostColor", "Trail", "Interior" }')

hunk(r"Shared\Config.lua",
     '''		{ id = "Aurora", name = "Aurora", color = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium", stat = { top = 20 + 10 / Config.MphPerStud, accel = 10 } },
	},
''',
     '''		{ id = "Aurora", name = "Aurora", color = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium", stat = { top = 20 + 10 / Config.MphPerStud, accel = 10 } },
	},
	-- The car itself (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2. It should be the rarest crate item",
	-- "Should be its own rarity, and it should have the accelaration, top speed addition, look, and hitting cars twice as far"): the Roadster everyone has, and the
	-- Roadster V2, the new body made in the car model local copy ([UPDATE TREES\\car; VisualsV2 builds it), crate only, its own rarity Exotic. stat: topMul / accelMul
	-- on the whole top speed and acceleration, upgrades and engines included (Config.stats; the copy's Config.NewCar 1.13 / 2.5), throw = how much farther a traffic
	-- car I hit flies (TrafficController: its velocity x sqrt(throw)). Shown in the shop's UPGRADES tab.
	Body = {
		{ id = "Roadster", name = "Roadster", color = { 185, 191, 202 }, rarity = "Common", default = true },
		{ id = "V2", name = "Roadster V2", color = { 255, 40, 60 }, rarity = "Exotic", crate = true, stat = { topMul = 1.13, accelMul = 2.5, throw = 2 } },
	},
''')

hunk(r"Shared\Config.lua",
     '''	local topSpeed = 120 + speed * 8 + (es.top or 0) + bonus
	local accel = 38 + speed * 3 + (es.accel or 0)
''',
     '''	-- the Body (2026-11-06): the Roadster V2's own pace on the whole top speed and acceleration, upgrades and engines included; the Aurora pass's +10 MPH stays
	-- exactly that, on top
	local body = type(equipped) == "table" and Config.findCosmetic("Body", equipped.Body) or nil
	local bs = (body and body.stat) or {}
	local topSpeed = (120 + speed * 8 + (es.top or 0)) * (bs.topMul or 1) + bonus
	local accel = (38 + speed * 3 + (es.accel or 0)) * (bs.accelMul or 1)
''')

# ------------------------------------------------------------- ProgressConfig ----------------------------------------------------------------------------
hunk(r"Shared\ProgressConfig.lua",
     'ProgressConfig.Rarities = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Exclusive", "Career" }',
     '-- (Exotic: 2026-11-06, the Roadster V2 alone, the rarest crate drop, above Mythic)\n'
     'ProgressConfig.Rarities = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Exclusive", "Career" }')

hunk(r"Shared\ProgressConfig.lua",
     '''	Mythic = { color = { 255, 70, 190 }, refund = 10000, gradient = { { 255, 70, 70 }, { 255, 190, 50 }, { 80, 230, 110 }, { 70, 170, 255 }, { 190, 90, 255 } } },
''',
     '''	Mythic = { color = { 255, 70, 190 }, refund = 10000, gradient = { { 255, 70, 70 }, { 255, 190, 50 }, { 80, 230, 110 }, { 70, 170, 255 }, { 190, 90, 255 } } },
	-- Exotic (2026-11-06, user: "Should be its own rarity"; the rarest crate item): the Roadster V2 only. Racing red flowing into white and silver; a duplicate pays 50,000.
	Exotic = { color = { 255, 40, 60 }, refund = 50000, gradient = { { 255, 40, 60 }, { 255, 255, 255 }, { 190, 196, 210 }, { 255, 40, 60 } } },
''')

hunk(r"Shared\ProgressConfig.lua",
     'ProgressConfig.CrateOrder = { "Street", "Pro" }',
     'ProgressConfig.CrateOrder = { "Street", "Pro", "Premium" }')

hunk(r"Shared\ProgressConfig.lua",
     '''	Street = { name = "Street", cost = 10000, product = "Crate_Street", color = { 95, 227, 255 }, odds = { Common = 60, Rare = 30, Epic = 8.5, Legendary = 1.3, Mythic = 0.2 } },
	Pro = { name = "Pro", cost = 25000, product = "Crate_Pro", color = { 255, 190, 60 }, odds = { Common = 0, Rare = 44, Epic = 39, Legendary = 14, Mythic = 3 } },
''',
     '''	-- (2026-11-06, user: ".01% in 10k crate and .05% in the 25k crate": the Roadster V2, Exotic; taken from Common / Rare, so each still sums to 100)
	Street = { name = "Street", cost = 10000, product = "Crate_Street", color = { 95, 227, 255 }, odds = { Common = 59.99, Rare = 30, Epic = 8.5, Legendary = 1.3, Mythic = 0.2, Exotic = 0.01 } },
	Pro = { name = "Pro", cost = 25000, product = "Crate_Pro", color = { 255, 190, 60 }, odds = { Common = 0, Rare = 43.95, Epic = 39, Legendary = 14, Mythic = 3, Exotic = 0.05 } },
	-- PREMIUM (2026-11-06, user: "Add a Premium Crate -> use Astra to make it look cool and make it so its a 1% chance of the Roadster V2, 4% of the rainbow pulse, 10%
	-- of the rainbow trail, 25% of the Plasma Pink Jet, 60% of the 24k Gold wheels. Each crate should cost 129 robux, and 499 for x5"): Robux only (no cash cost), odds
	-- per ITEM (`items`: slot, id, percent; they sum to 100), `odds` per rarity made from them below for the odds dots. product = one crate, product5 = five.
	Premium = { name = "Premium", product = "Crate_Premium", product5 = "Crate_Premium5", color = { 255, 80, 200 },
		items = { { "Body", "V2", 1 }, { "Underglow", "Pulse", 4 }, { "Trail", "Rainbow", 10 }, { "BoostColor", "Pink", 25 }, { "Rims", "Gold", 60 } } },
''')

hunk(r"Shared\ProgressConfig.lua",
     '''	Crate_Pro = { id = 3721819000, robux = 84, crate = "Pro", count = 5 },
''',
     '''	Crate_Pro = { id = 3721819000, robux = 84, crate = "Pro", count = 5 },
	-- the Premium crate (2026-11-06, user: "Each crate should cost 129 robux, and 499 for x5"): one, and five ("Premium Crate", "x5 Premium Crates";
	-- made through Open Cloud 2026-11-06 17:15Z, managed pricing on; Roblox's default icon until the crate art is uploaded)
	Crate_Premium = { id = 3728936538, robux = 129, crate = "Premium", count = 1 },
	Crate_Premium5 = { id = 3728936560, robux = 499, crate = "Premium", count = 5 },
''')

hunk(r"Shared\ProgressConfig.lua",
     '''function ProgressConfig.crateTable(crateId: string, Config: any): { any }
	local crate = ProgressConfig.Crates[crateId]
	local out = {}
	if not crate then
		return out
	end
''',
     '''function ProgressConfig.crateTable(crateId: string, Config: any): { any }
	local crate = ProgressConfig.Crates[crateId]
	local out = {}
	if not crate then
		return out
	end
	-- a crate with odds per item (Premium, 2026-11-06): those rows as they are, the rarest first
	if crate.items then
		for _, row in crate.items do
			local item = Config.findCosmetic(row[1], row[2])
			if item then
				table.insert(out, { slot = row[1], item = item, rarity = item.rarity, pct = row[3] })
			end
		end
		local rank = {}
		for i, r in ProgressConfig.Rarities do
			rank[r] = i
		end
		table.sort(out, function(a, b)
			local ra, rb = rank[a.rarity] or 0, rank[b.rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return a.pct < b.pct
		end)
		return out
	end
''')

hunk(r"Shared\ProgressConfig.lua",
     '''	scale(ProgressConfig.Career)
	ProgressConfig.FreeReward.cash = nice(ProgressConfig.FreeReward.cash * Config.MoneyScale)
end
''',
     '''	scale(ProgressConfig.Career)
	ProgressConfig.FreeReward.cash = nice(ProgressConfig.FreeReward.cash * Config.MoneyScale)
	-- a crate with odds per item (Premium): its odds per rarity, for the odds dots and anything else that reads `odds`
	for _, crate in ProgressConfig.Crates do
		if crate.items and not crate.odds then
			crate.odds = {}
			for _, row in crate.items do
				local item = Config.findCosmetic(row[1], row[2])
				if item and item.rarity then
					crate.odds[item.rarity] = (crate.odds[item.rarity] or 0) + row[3]
				end
			end
		end
	end
end
''')

hunk(r"Shared\ProgressConfig.lua",
     '''	crate_street = "rbxassetid://138233090155263", crate_pro = "rbxassetid://93583881586298",
''',
     '''	crate_street = "rbxassetid://138233090155263", crate_pro = "rbxassetid://93583881586298",
	crate_premium = "rbxassetid://105128485570932", -- (2026-11-06, Astra: assets\\icons\\crate_premium.png, NC_TRC_Icon_CratePremium on North & Co.)
''')

# --------------------------------------------------------------- ShopService ------------------------------------------------------------------------------
hunk(r"Server\Services\ShopService.lua",
     '''local function openOne(player: Player, profile: any, crateId: string): any
	local crate = ProgressConfig.Crates[crateId]
	local rarity = rollRarity(crate)
	local pool = pools[rarity]
	local pick = pool[rng:NextInteger(1, #pool)]
''',
     '''local function openOne(player: Player, profile: any, crateId: string): any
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
''')

hunk(r"Server\Services\ShopService.lua",
     '''local function buyCrate(player: Player, crateId: string)
	local crate = ProgressConfig.Crates[crateId]
	local profile = DataService:get(player)
	if not crate or not profile then
		return
	end
''',
     '''local function buyCrate(player: Player, crateId: string)
	local crate = ProgressConfig.Crates[crateId]
	local profile = DataService:get(player)
	if not crate or not profile or type(crate.cost) ~= "number" then -- (no cost: Robux only, the Premium crate)
		return
	end
''')


# ---------------------------------------------------------------- Garage ----------------------------------------------------------------------------------
# The UPGRADES tab: after the three upgrade cards, a card per car (Config.Cosmetics.Body: the Roadster, the Roadster V2); a car card's detail is the items' own
# (renderDetail: TOP / 0-60 bars against the car you drive, EQUIP / EQUIPPED / CRATES).
hunk(r"Client\UI\Garage.lua",
     '''local TIER_STATS = {
	Engine = { { "TOP", "topSpeed", "mph" }, { "0-60", "accel", "zero60" } },
	Wing = { { "GRIP", "grip", "pct" } },
}
''',
     '''local TIER_STATS = {
	Engine = { { "TOP", "topSpeed", "mph" }, { "0-60", "accel", "zero60" } },
	Wing = { { "GRIP", "grip", "pct" } },
	-- the car itself (2026-11-06, the Roadster V2: x1.13 top speed, x2.5 acceleration), against the car you drive
	Body = { { "TOP", "topSpeed", "mph" }, { "0-60", "accel", "zero60" } },
}
''')

hunk(r"Client\UI\Garage.lua",
     '''	Trail = "Light trail behind the car.", Interior = "Cabin colour.",
}
function Garage:describe(cat: string, item: any): string
''',
     '''	Trail = "Light trail behind the car.", Interior = "Cabin colour.",
	Body = "The car itself.", -- (an item's own `desc` comes first: the Roadster V2's)
}
function Garage:describe(cat: string, item: any): string
''')

hunk(r"Client\UI\Garage.lua",
     '''	return (SLOT_TEXT[cat] or "") .. "  " .. string.upper(item.rarity or "Common") .. " · " .. how
''',
     '''	return (item.desc or SLOT_TEXT[cat] or "") .. "  " .. string.upper(item.rarity or "Common") .. " · " .. how
''')

hunk(r"Client\UI\Garage.lua",
     '''-- The best each stat can be (max levels + the best engine and wing): the bars' full length.
function Garage:bestStats(): any
''',
     '''-- The best each stat can be (max levels + the best engine and wing): the bars' full length. On the car you drive, or on `body`
-- (2026-11-06: the Roadster V2 multiplies top speed and acceleration, so on it every bar is measured against a maxed V2).
function Garage:bestStats(body: string?): any
''')

hunk(r"Client\UI\Garage.lua",
     '''	return Config.stats(maxLevels, { Engine = engines[#engines].id, Wing = wings[#wings].id }, ProgressConfig.passMph(allPasses))
''',
     '''	return Config.stats(maxLevels, { Engine = engines[#engines].id, Wing = wings[#wings].id, Body = body or self:equippedId("Body") }, ProgressConfig.passMph(allPasses))
''')

hunk(r"Client\UI\Garage.lua",
     '''		local after = Config.stats(levels, withItem, passMph(profile))
		y = self:statBars(card, ip, y, w, stats, current, if isOn then nil else after, self:bestStats())
	end
	y += 4
	if isOn then
''',
     '''		local after = Config.stats(levels, withItem, passMph(profile))
		local best = self:bestStats()
		if cat == "Body" then
			-- a car (the Roadster V2): bars long enough for both, the car you drive and this one
			best = table.clone(best)
			for k, v in self:bestStats(item.id) do
				if type(v) == "number" and type(best[k]) == "number" and v > best[k] then
					best[k] = v
				end
			end
		end
		y = self:statBars(card, ip, y, w, stats, current, if isOn then nil else after, best)
	end
	y += 4
	if isOn then
''')

hunk(r"Client\UI\Garage.lua",
     '''		btn:SetAttribute("Pick", up.id == self.upSel)
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)

	-- detail: the selected upgrade
	local up = UPGRADES[1]
''',
     '''		btn:SetAttribute("Pick", up.id == self.upSel)
		first = first or btn
	end
	-- the car itself (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2"): a card per car
	-- (Config.Cosmetics.Body: the Roadster, the Roadster V2), after the upgrades; picked = upSel "Body:<id>"
	local bodyOn = self:equippedId("Body")
	for _, item in Config.Cosmetics.Body or {} do
		local btn = self:card("Body_" .. item.id, function()
			self.upSel = "Body:" .. item.id
			self.sel.Body = item.id
			self.ui:_emit("preview", "Body", item.id)
			self:renderBody(true)
		end)
		Garage.drawCard(btn, "Body", item, self.stripH, P)
		self:itemMarks(btn, "Body", item, bodyOn)
		btn:SetAttribute("Pick", self.upSel == "Body:" .. item.id)
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)

	-- detail: a car (its stats against the car you drive, EQUIP / EQUIPPED / CRATES), else the selected upgrade
	local bodyId = string.match(tostring(self.upSel), "^Body:(.+)$")
	if bodyId and Config.findCosmetic("Body", bodyId) then
		self.sel.Body = bodyId
		self:renderDetail({ category = "Body" })
		self:linkCards()
		return self.selectedCard or first
	end
	local up = UPGRADES[1]
''')

# the item card's marks, shared by renderItems and the cars in UPGRADES (moved out of renderItems word for word)
hunk(r"Client\UI\Garage.lua",
     '''function Garage:markSelected()
''',
     '''-- An item card's marks: the rarity bar along the top edge, then the equipped / owned badge or the price tag (+ a small Robux
-- mark for an item sold for both). renderItems, and the cars in UPGRADES (2026-11-06).
function Garage:itemMarks(btn: any, cat: string, item: any, equipped: string?)
	local P = self.P
	local profile = self.ui.profile
	-- rarity: a coloured bar along the top edge
	local rb = frame(btn, {
		Name = "Rarity", BackgroundTransparency = 0, BackgroundColor3 = Garage.rarityColor(item), AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
	})
	corner(rb, "full")
	Garage.rarityPaint(rb, item)
	local owned = isOwned(profile, cat, item)
	if owned then
		if not item.default or item.id == equipped then
			self:cardBadge(btn, item.id == equipped)
		end
	else
		self:cardTag(btn, item, cat)
		if item.robux and item.cost then
			-- also sold for Robux: a small Robux mark top-left (the tag shows the cash price)
			local rm = frame(btn, {
				Name = "RobuxMark", BackgroundTransparency = 0.15, BackgroundColor3 = Color3.fromRGB(8, 10, 14),
				Size = UDim2.fromOffset(if P then 18 else 24, if P then 18 else 24), Position = UDim2.fromOffset(5, 9),
			})
			corner(rm, "full")
			ShopIcons.draw("robux", rm, if P then 12 else 16, MP.white)
		end
	end
end

function Garage:markSelected()
''')

hunk(r"Client\UI\Garage.lua",
     '''		-- rarity: a coloured bar along the top edge
		local rb = frame(btn, {
			Name = "Rarity", BackgroundTransparency = 0, BackgroundColor3 = Garage.rarityColor(item), AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
		})
		corner(rb, "full")
		Garage.rarityPaint(rb, item)
		local owned = isOwned(profile, cat, item)
		if owned then
			if not item.default or item.id == equipped then
				self:cardBadge(btn, item.id == equipped)
			end
		else
			self:cardTag(btn, item, cat)
			if item.robux and item.cost then
				-- also sold for Robux: a small Robux mark top-left (the tag shows the cash price)
				local rm = frame(btn, {
					Name = "RobuxMark", BackgroundTransparency = 0.15, BackgroundColor3 = Color3.fromRGB(8, 10, 14),
					Size = UDim2.fromOffset(if P then 18 else 24, if P then 18 else 24), Position = UDim2.fromOffset(5, 9),
				})
				corner(rm, "full")
				ShopIcons.draw("robux", rm, if P then 12 else 16, MP.white)
			end
		end
		btn:SetAttribute("Pick", item.id == self.sel[cat])
''',
     '''		self:itemMarks(btn, cat, item, equipped) -- rarity bar, badge or price tag
		btn:SetAttribute("Pick", item.id == self.sel[cat])
''')

hunk(r"Client\UI\Garage.lua",
     '''function Garage.drawCard(btn: any, cat: string, item: any, ch: number, P: boolean, flat: boolean?, centred: boolean?): any
	local col = UIKit.colorOf(item.color)
	local animated = item.anim == "cycle" or item.anim == "rainbow"
''',
     '''function Garage.drawCard(btn: any, cat: string, item: any, ch: number, P: boolean, flat: boolean?, centred: boolean?): any
	local col = UIKit.colorOf(item.color)
	local animated = item.anim == "cycle" or item.anim == "rainbow"
	if cat == "Body" then
		-- the car itself (2026-11-06, the Roadster V2; user: "for the car image use astra"): its Astra art (CardArt); until that is uploaded the
		-- real car in 3D (ItemPreview) on a garage card, a car in its colour on a flat one (the crate roll)
		local CA = cardArt()
		if CA and CA.has("Body", item) then
			CA.draw(btn, "Body", item, ch, { at = if flat or centred then CA.CRATE_AT else nil })
			return
		end
		if not flat then
			local pv = ItemPreview.attach(btn, "Body", { Body = item.id })
			if pv then
				return pv
			end
		end
		local ic = drawIcon("car", btn, math.floor(ch * 0.66), col)
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, if flat or centred then 0.5 else 0.42)
		return
	end
''')

hunk(r"Client\UI\Garage.lua",
     '''	if tab and (tab.kind == "tiers" or tab.kind == "grid") then
		cat = tab.category
		item = Config.findCosmetic(cat, self.sel[cat])
	elseif tab and tab.kind == "robuxgrid" and self.sel.Robux then
''',
     '''	if tab and (tab.kind == "tiers" or tab.kind == "grid") then
		cat = tab.category
		item = Config.findCosmetic(cat, self.sel[cat])
	elseif tab and tab.kind == "perf" and string.match(tostring(self.upSel), "^Body:") then
		-- a car card in UPGRADES (2026-11-06): your look on that car
		cat = "Body"
		item = Config.findCosmetic("Body", string.match(tostring(self.upSel), "^Body:(.+)$"))
	elseif tab and tab.kind == "robuxgrid" and self.sel.Robux then
''')

# -------------------------------------------------------------- ShopCrates --------------------------------------------------------------------------------
hunk(r"Client\UI\ShopCrates.lua",
     '''	Rims = "rims", Interior = "cabin", Engine = "engine", Doors = "doors", Wing = "wing",
}
''',
     '''	Rims = "rims", Interior = "cabin", Engine = "engine", Doors = "doors", Wing = "wing",
	Body = "car", -- (2026-11-06: the Roadster V2)
}
''')

# odds as they are: 59.99, 0.01, 0.05 (one decimal turned 0.01 into "0.0%"); a crate with six rarities packs its odds closer
hunk(r"Client\UI\ShopCrates.lua",
     '''local function rarityColor(r: string): Color3
	local d = ProgressConfig.Rarity[r]
	return UIKit.colorOf(d and d.color)
end
''',
     '''local function rarityColor(r: string): Color3
	local d = ProgressConfig.Rarity[r]
	return UIKit.colorOf(d and d.color)
end

-- A percent as written in ProgressConfig: 60, 8.5, 59.99, 0.01 (no trailing zeros, at most 2 decimals; 2026-11-06, the Exotic 0.01 / 0.05)
local function pctText(p: number): string
	if p == math.floor(p) then
		return tostring(p)
	end
	local one = string.format("%.1f", p)
	if math.abs((tonumber(one) or 0) - p) < 1e-9 then
		return one
	end
	return (string.gsub(string.format("%.2f", p), "0$", ""))
end
''')

hunk(r"Client\UI\ShopCrates.lua",
     '''		list(odds, "x", if P then 8 else 12)
		for i, r in ProgressConfig.Rarities do
			local pct = crate.odds[r] or 0
			if pct > 0 then
				local cell = frame(odds, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = i })
				list(cell, "x", 4)
				UIKit.circle(cell, if P then 8 else 10, { BackgroundTransparency = 0, BackgroundColor3 = rarityColor(r), LayoutOrder = 1 })
				label(cell, (if pct == math.floor(pct) then tostring(pct) else string.format("%.1f", pct)) .. "%", if P then 11 else 13, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			end
		end
''',
     '''		local cells = 0
		for _, r in ProgressConfig.Rarities do
			if (crate.odds[r] or 0) > 0 then
				cells += 1
			end
		end
		local tight = cells >= 6 -- (the Street crate since the Exotic: six odds in the same row)
		list(odds, "x", if tight then (if P then 5 else 8) else (if P then 8 else 12))
		for i, r in ProgressConfig.Rarities do
			local pct = crate.odds[r] or 0
			if pct > 0 then
				local cell = frame(odds, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = i })
				list(cell, "x", if tight then 3 else 4)
				UIKit.circle(cell, if P then 8 else 10, { BackgroundTransparency = 0, BackgroundColor3 = rarityColor(r), LayoutOrder = 1 })
				label(cell, pctText(pct) .. "%", if tight then (if P then 10 else 12) else (if P then 11 else 13), F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			end
		end
''')

# the Premium crate: Robux only (no cost), one crate for `product`, five for `product5`; hidden where paid random items are restricted unless some are held
hunk(r"Client\UI\ShopCrates.lua",
     '''		local held = math.floor(num(type(profile.crates) == "table" and profile.crates[id] or 0))
''',
     '''		local held = math.floor(num(type(profile.crates) == "table" and profile.crates[id] or 0))
		local restricted = Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
		if type(crate.cost) ~= "number" and restricted and held <= 0 then
			continue -- a Robux-only crate (Premium) where paid random items can't be sold, and none to open
		end
''')

hunk(r"Client\UI\ShopCrates.lua",
     '''		-- buttons: BUY (cash) and the odds list toggle
		local by = ip + (if P then 50 else 62)
		local buy = g:button(card, {
			name = "BuyCrate_" .. id, style = if cash >= crate.cost then "primary" else "secondary",
			size = UDim2.fromOffset(btnW, btnH), pos = UDim2.fromOffset(tx, by),
			onActivate = function()
				if not self.revealing then
					local have = num(self.ui.profile.cash)
					if have < crate.cost then
						local G = require(script.Parent:WaitForChild("Garage")) :: any
						if G.offerCash and G.offerCash(crate.cost - have, nil) then
							return
						end
					end
					pcall(Net.send, "BuyCrate", id)
				end
			end,
		})
		-- the HUD's bill icon + the number (user: "for cash use dollar icon instead of $")
		local priceRow = frame(buy, { Name = "Price", Size = UDim2.fromScale(1, 1) })
		list(priceRow, "x", 5, Enum.HorizontalAlignment.Center)
		local Garage = require(script.Parent:WaitForChild("Garage")) :: any
		local cic = Garage.drawIcon("cash", priceRow, math.floor(btnH * 0.62), C.white)
		cic.LayoutOrder = 1
		label(priceRow, UIKit.commas(crate.cost), if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		UIKit.style(buy)
		local oddsBtn = g:button(card, {
			name = "Odds_" .. id, text = "%", style = if expanded[id] then "on" else "ghost", textSize = if P then 14 else 16,
			size = UDim2.fromOffset(btnH, btnH), pos = UDim2.fromOffset(tx + btnW + 8, by),
			onActivate = function()
				expanded[id] = not expanded[id]
				g:renderBody(true)
			end,
		})
		table.insert(buttons, buy)
		buy.NextSelectionRight, oddsBtn.NextSelectionLeft = oddsBtn, buy
		-- the same crate for Robux (2026-10-23, economy pass): the Crate_* product, opened at once
		-- (the server puts it in the inventory with the receipt; PanelHost sends OpenCrate). Not
		-- sold where paid random items are restricted, like the cash packs; the odds stay right
		-- here on the card. Silent while the product id is still 0 (no "coming soon").
		local restricted = Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
		if crate.product and ProgressConfig.Products[crate.product] and not restricted then
			local rbW = if P then 76 else 96
			local rbx = g:button(card, {
				name = "RobuxCrate_" .. id, style = "secondary",
				size = UDim2.fromOffset(rbW, btnH), pos = UDim2.fromOffset(tx + btnW + 8 + btnH + 8, by),
				onActivate = function()
					if not self.revealing then
						Garage.promptProduct(crate.product)
					end
				end,
			})
			local rrow = frame(rbx, { Name = "Price", Size = UDim2.fromScale(1, 1) })
			list(rrow, "x", 4, Enum.HorizontalAlignment.Center)
			local ric = ShopIcons.draw("robux", rrow, math.floor(btnH * 0.48), C.silver)
			ric.LayoutOrder = 1
			local rl = label(rrow, "", if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			Garage.bindRobux(rl, crate.product) -- this player's live price ("" = just the glyph)
			UIKit.style(rbx)
			-- the Robux purchase gives `count` crates: a gold "x5" badge on the button's top-right corner
			-- (user 2026-10-27: "add x5 top right of crates ... mention in top right say x5")
			local count = ProgressConfig.Products[crate.product].count or 1
			if count > 1 then
				local ink = Color3.fromRGB(16, 19, 24)
				local badge = frame(rbx, {
					Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -8),
					Size = UDim2.fromOffset(if P then 28 else 34, if P then 16 else 19),
					BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 196, 64), ZIndex = 8,
				})
				corner(badge, 8)
				stroke(badge, ink, 1.5, 0)
				local xl = label(badge, "x" .. count, if P then 11 else 13, F.display, ink, { Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER, ZIndex = 9 })
				-- (UIKit.style repaints a button's labels in its highlight colour, white: not this one;
				-- user: "dont change x5 highlight to white")
				xl:SetAttribute("Fixed", true)
			end
			oddsBtn.NextSelectionRight, rbx.NextSelectionLeft = rbx, oddsBtn
		end
''',
     '''		-- buttons: BUY (cash) and the odds list toggle
		local by = ip + (if P then 50 else 62)
		local Garage = require(script.Parent:WaitForChild("Garage")) :: any
		-- the same crate for Robux (2026-10-23, economy pass): the Crate_* product, opened at once
		-- (the server puts it in the inventory with the receipt; PanelHost sends OpenCrate). Not
		-- sold where paid random items are restricted, like the cash packs; the odds stay right
		-- here on the card. Silent while the product id is still 0 (no "coming soon").
		-- (2026-11-06: one maker for every Robux crate button; the Premium crate, Robux only, sells one where the cash BUY would be
		-- and five in the usual place)
		local function robuxButton(name: string, key: string, x: number, w: number, style: string): any
			local rbx = g:button(card, {
				name = name, style = style,
				size = UDim2.fromOffset(w, btnH), pos = UDim2.fromOffset(x, by),
				onActivate = function()
					if not self.revealing then
						Garage.promptProduct(key)
					end
				end,
			})
			local rrow = frame(rbx, { Name = "Price", Size = UDim2.fromScale(1, 1) })
			list(rrow, "x", 4, Enum.HorizontalAlignment.Center)
			local ric = ShopIcons.draw("robux", rrow, math.floor(btnH * 0.48), C.silver)
			ric.LayoutOrder = 1
			local rl = label(rrow, "", if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			Garage.bindRobux(rl, key) -- this player's live price ("" = just the glyph)
			UIKit.style(rbx)
			-- the Robux purchase gives `count` crates: a gold "x5" badge on the button's top-right corner
			-- (user 2026-10-27: "add x5 top right of crates ... mention in top right say x5")
			local count = ProgressConfig.Products[key].count or 1
			if count > 1 then
				local ink = Color3.fromRGB(16, 19, 24)
				local badge = frame(rbx, {
					Name = "Count", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, -8),
					Size = UDim2.fromOffset(if P then 28 else 34, if P then 16 else 19),
					BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 196, 64), ZIndex = 8,
				})
				corner(badge, 8)
				stroke(badge, ink, 1.5, 0)
				local xl = label(badge, "x" .. count, if P then 11 else 13, F.display, ink, { Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER, ZIndex = 9 })
				-- (UIKit.style repaints a button's labels in its highlight colour, white: not this one;
				-- user: "dont change x5 highlight to white")
				xl:SetAttribute("Fixed", true)
			end
			return rbx
		end
		local function sells(key: string?): boolean
			return key ~= nil and ProgressConfig.Products[key] ~= nil and not restricted
		end
		local buy: any = nil
		if type(crate.cost) == "number" then
			buy = g:button(card, {
				name = "BuyCrate_" .. id, style = if cash >= crate.cost then "primary" else "secondary",
				size = UDim2.fromOffset(btnW, btnH), pos = UDim2.fromOffset(tx, by),
				onActivate = function()
					if not self.revealing then
						local have = num(self.ui.profile.cash)
						if have < crate.cost then
							local G = require(script.Parent:WaitForChild("Garage")) :: any
							if G.offerCash and G.offerCash(crate.cost - have, nil) then
								return
							end
						end
						pcall(Net.send, "BuyCrate", id)
					end
				end,
			})
			-- the HUD's bill icon + the number (user: "for cash use dollar icon instead of $")
			local priceRow = frame(buy, { Name = "Price", Size = UDim2.fromScale(1, 1) })
			list(priceRow, "x", 5, Enum.HorizontalAlignment.Center)
			local cic = Garage.drawIcon("cash", priceRow, math.floor(btnH * 0.62), C.white)
			cic.LayoutOrder = 1
			label(priceRow, UIKit.commas(crate.cost), if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			UIKit.style(buy)
		elseif sells(crate.product) then
			buy = robuxButton("RobuxCrate1_" .. id, crate.product, tx, btnW, "primary")
		end
		local oddsBtn = g:button(card, {
			name = "Odds_" .. id, text = "%", style = if expanded[id] then "on" else "ghost", textSize = if P then 14 else 16,
			size = UDim2.fromOffset(btnH, btnH), pos = UDim2.fromOffset(if buy then tx + btnW + 8 else tx, by),
			onActivate = function()
				expanded[id] = not expanded[id]
				g:renderBody(true)
			end,
		})
		table.insert(buttons, buy or oddsBtn)
		if buy then
			buy.NextSelectionRight, oddsBtn.NextSelectionLeft = oddsBtn, buy
		end
		local moreKey = if type(crate.cost) == "number" then crate.product else crate.product5
		if sells(moreKey) then
			local rbW = if P then 76 else 96
			local rbx = robuxButton("RobuxCrate_" .. id, moreKey :: string, tx + btnW + 8 + btnH + 8, rbW, "secondary")
			oddsBtn.NextSelectionRight, rbx.NextSelectionLeft = rbx, oddsBtn
		end
''')

hunk(r"Client\UI\ShopCrates.lua",
     '''				elseif e.slot == "Rims" then
					-- a small wheel in the rim's colour (the crate roll's flat wheel, scaled down)
					local G = require(script.Parent:WaitForChild("Garage")) :: any
					sw.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
					G.drawWheel(sw, rowsH - 4, UIKit.colorOf(e.item.color), e.item.glow)
''',
     '''				elseif e.slot == "Rims" then
					-- a small wheel in the rim's colour (the crate roll's flat wheel, scaled down)
					local G = require(script.Parent:WaitForChild("Garage")) :: any
					sw.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
					G.drawWheel(sw, rowsH - 4, UIKit.colorOf(e.item.color), e.item.glow)
				elseif e.slot == "Body" then
					-- a car (the Roadster V2): its card art (CardArt), else a car in its colour
					local G = require(script.Parent:WaitForChild("Garage")) :: any
					sw.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
					local CA = G.cardArt and G.cardArt()
					if CA and CA.has("Body", e.item) then
						CA.draw(sw, "Body", e.item, rowsH + 2, { at = Vector2.new(0.5, 0.5) })
					else
						local ic = G.drawIcon("car", sw, rowsH - 4, UIKit.colorOf(e.item.color))
						ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
					end
''')

# ----------------------------------------------------------------- CardArt --------------------------------------------------------------------------------
# The cars' card art (2026-11-06, user: "for the car image use astra"): one untinted image per body, like the door styles' ("" until uploaded).
CA_ = r"Client\UI\CardArt.lua"
hunk(CA_,
     '''	engine_base = "rbxassetid://81613256328382", engine_fx = "rbxassetid://73983358429094",
}
''',
     '''	engine_base = "rbxassetid://81613256328382", engine_fx = "rbxassetid://73983358429094",
	-- the cars (2026-11-06, Astra, user: "for the car image use astra"; UPGRADES' car cards, the crate roll / reveal / odds): the Roadster, the
	-- Roadster V2 ("" = not uploaded: the card draws the car itself). NC_TRC_Card_Car_Roadster / _V2 (North & Co., read back pixel-exact)
	body_roadster = "rbxassetid://138251805099212", body_v2 = "rbxassetid://140418666909755",
}
''')

hunk(CA_,
     '''local DOORS_KIND: Kind = { base = "", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) }
''',
     '''local DOORS_KIND: Kind = { base = "", aspect = 4 / 3, width = 0.9, at = Vector2.new(0.5, 0.42) }
-- the cars (Body): one untinted square image per body (the car across its middle), drawn like the doors' images
local BODIES = { Roadster = "body_roadster", V2 = "body_v2" }
local BODY_KIND: Kind = { base = "", aspect = 1, width = 0.94, at = Vector2.new(0.5, 0.44) }
''')

hunk(CA_,
     '''	if cat == "Doors" then
		local key = DOORS[item.id]
		return key ~= nil and idOf(key) ~= nil
	end
''',
     '''	if cat == "Doors" then
		local key = DOORS[item.id]
		return key ~= nil and idOf(key) ~= nil
	end
	if cat == "Body" then
		local key = BODIES[item.id]
		return key ~= nil and idOf(key) ~= nil
	end
''')

hunk(CA_,
     '''	local k: Kind = if cat == "Doors" then DOORS_KIND else KINDS[cat] :: Kind
''',
     '''	local k: Kind = if cat == "Doors" then DOORS_KIND elseif cat == "Body" then BODY_KIND else KINDS[cat] :: Kind
''')

hunk(CA_,
     '''	if cat == "Doors" then
		image(f, "Art", idOf(DOORS[item.id]) :: string, z)
		return f
	end
''',
     '''	if cat == "Doors" then
		image(f, "Art", idOf(DOORS[item.id]) :: string, z)
		return f
	end
	if cat == "Body" then
		image(f, "Art", idOf(BODIES[item.id]) :: string, z)
		return f
	end
''')

hunk(r"Client\UI\ShopCrates.lua",
     '''	local pitch = ({ Common = 0.9, Rare = 1, Epic = 1.12, Legendary = 1.25, Mythic = 1.38 })[result.rarity] or 1
''',
     '''	local pitch = ({ Common = 0.9, Rare = 1, Epic = 1.12, Legendary = 1.25, Mythic = 1.38, Exotic = 1.5 })[result.rarity] or 1
''')

# --------------------------------------------------------------- ShopIcons --------------------------------------------------------------------------------
hunk(r"Client\UI\ShopIcons.lua",
     '''	if name == "crate_street" or name == "crate_pro" then
		name = "crate"
	end
''',
     '''	if name == "crate_street" or name == "crate_pro" or name == "crate_premium" then -- (crate_premium: 2026-11-06, until its art is uploaded)
		name = "crate"
	end
''')


# ---------------------------------------------------------- CarVisualController ---------------------------------------------------------------------------
# Every car in the world: a Body change builds a new visual (Visuals.createRoadster picks the module); on a Roadster V2 visual (rec.v2) the wing follows
# the speed and the six-bar wheels turn at a rate, as in the car model local copy. The Roadster is drawn exactly as before.
CV = r"Client\Controllers\CarVisualController.lua"
hunk(CV,
     '''local CrewConfig = require(Shared:WaitForChild("CrewConfig")) -- (the crew tag on the name: CrewConfig.tagRich)
''',
     '''local CrewConfig = require(Shared:WaitForChild("CrewConfig")) -- (the crew tag on the name: CrewConfig.tagRich)
local WheelRay = require(Shared:WaitForChild("AChassis"):WaitForChild("WheelRay")) -- (the Roadster V2's wheel spin: WHEEL_SPIN)
''')

hunk(CV,
     '''local WHEEL_HOLD = 0.05
local WHEEL_HOLD_RATE = 40
''',
     '''local WHEEL_HOLD = 0.05
local WHEEL_HOLD_RATE = 40
-- The Roadster V2 (2026-11-06, from the car model local copy; Roadsters drawn by VisualsV2 only, rec.v2):
-- its deck wing (user there: "when equipped when moving it opens. When stopped it closes"; then "when car slows down the wing should go down too"):
-- how far out it stands follows the car's speed: in under WING_LOW studs/s, all the way out from WING_FULL (and while flying), in between in proportion,
-- so it comes down as the car slows. VisualsV2 eases it there (WING.deployTime / stowTime for the whole way), so a bump in the speed doesn't shake it.
local WING_LOW, WING_FULL = 6, 60
-- Its wheel spin (2026-11-03 there, user: "make sure they spin properly, also in air not sure if old wheels spun in air but these dont"). A visual
-- wheel turns at a RATE, added up frame by frame, instead of copying the physics wheel's angle:
-- * Touching something: the physics wheel's own rate (wheelspin, ABS, reversing all show as they do).
-- * In the air: physics stops a free wheel at once (with no road to turn it, the brake motor's drag and
--   regen win). A real wheel coasts, so this one holds the rate the car's speed over the ground asks for: comes up in about a third of a
--   second, runs down over about three when the car slows. Gas held in the air turns the physics wheel faster: that shows. Your own brake
--   pedal stops it (other cars send no pedal).
-- * MaxStep: the six bars look the same every 60 degrees, so a wheel turning 30+ degrees a frame seems to
--   stop or run backwards (at 60 fps from about 37 MPH, and it stands still near 74). It never turns more
--   than this in one frame: always forwards, as fast as a screen can show.
local WHEEL_SPIN = {
	Reach = 0.15, -- studs past the tyre: closer than this to something = touching
	GroundEase = 40, -- per s, towards the physics rate (a landing wheel's physics rate starts at 0)
	AirUp = 3, -- per s, towards a higher rate in the air
	AirDown = 0.35, -- per s, towards a lower one
	AirBrake = 8, -- per s, your own brake in the air
	KeepDir = 1, -- rad/s: a wheel turning faster keeps its way round in the air; a slower one takes the car's
	MaxStep = math.rad(24), -- rad a frame
}
''')

hunk(CV,
     '''-- Deck wing: with a wing item equipped it simply stands out (static; 2026-10-24, user: "dont make
-- it pop out in game"; the old near / far deploy is gone). Only the garage turntable loops it.
local LOOK_KEYS = { "Paint", "BoostColor", "Interior", "Wing", "WingFinish" }
''',
     '''-- Deck wing: with a wing item equipped it simply stands out (static; 2026-10-24, user: "dont make
-- it pop out in game"; the old near / far deploy is gone). Only the garage turntable loops it.
-- (The Roadster V2's follows the speed: WING_LOW / WING_FULL.) Body: the car itself (2026-11-06: "Roadster" or "V2"); a change
-- builds a new visual (Visuals.createRoadster picks the module by it).
local LOOK_KEYS = { "Paint", "BoostColor", "Interior", "Wing", "WingFinish", "Body" }
''')

hunk(CV,
     '''	wheels: { { k: Weld, t: Weld?, wheel: BasePart, arm: BasePart, flip: boolean, front: boolean, offset: Vector3, lastK: CFrame?, lastT: CFrame? } },
''',
     '''	wheels: { { k: Weld, t: Weld?, wheel: BasePart, arm: BasePart, flip: boolean, front: boolean, offset: Vector3, r: number, rate: number, angle: number, ground: boolean, lastK: CFrame?, lastT: CFrame? } },
	v2: boolean?, -- a Roadster V2 visual (VisualsV2 marks its cars Body "V2"): its wing by the speed, its wheels' spin by a rate
	wingOut: number?, -- its wing's share out (WING_LOW / WING_FULL)
''')

hunk(CV,
     '''	visual.Name = "Visual"
	-- licence plate: the owner's username (user: "Player's name")
''',
     '''	visual.Name = "Visual"
	rec.v2 = visual:GetAttribute("Body") == "V2"
	-- licence plate: the owner's username (user: "Player's name")
''')

hunk(CV,
     '''						table.insert(rec.wheels, { k = kw, t = tyreWelds[d], wheel = pw, arm = arm, flip = p.X > 0, front = p.Z < 0, offset = if typeof(off) == "Vector3" then off else Vector3.zero })
''',
     '''						table.insert(rec.wheels, { k = kw, t = tyreWelds[d], wheel = pw, arm = arm, flip = p.X > 0, front = p.Z < 0, offset = if typeof(off) == "Vector3" then off else Vector3.zero,
							r = pw.Size.Y / 2, rate = 0, angle = 0, ground = true })
''')

hunk(CV,
     '''	table.insert(rec.conns, car.AttributeChanged:Connect(function(name)
		if table.find(LOOK_KEYS, name) and rec.visual then
			Visuals.applyCustomization(rec.visual, equippedOf(car), Config)
		end
	end))
''',
     '''	table.insert(rec.conns, car.AttributeChanged:Connect(function(name)
		if name == "Body" and rec.visual and (rec.visual:GetAttribute("Body") or "Roadster") ~= (car:GetAttribute("Body") or "Roadster") then
			-- another car (2026-11-06: the Roadster or the Roadster V2): a new visual from its own module
			if recs[car] == rec then
				cleanup(car)
				task.spawn(build, car)
			end
		elseif table.find(LOOK_KEYS, name) and rec.visual then
			Visuals.applyCustomization(rec.visual, equippedOf(car), Config)
		end
	end))
''')

hunk(CV,
     '''local function remoteRoll(rec: Rec): number
''',
     '''-- One Roadster V2 wheel's turn this frame (WHEEL_SPIN above; the car model local copy's, word for word): rates in the knuckle's
-- frame, forward = negative. flat = the car's speed over the ground (a flip in the air doesn't change it, its nose's direction would).
local function spinWheel(w: any, dt: number, up: Vector3, fwd: number, flat: number, ownBrake: boolean): number
	local S = WHEEL_SPIN
	local phys = (w.wheel.AssemblyAngularVelocity - w.arm.AssemblyAngularVelocity):Dot(w.arm.CFrame.XVector)
	if w.flip then
		phys = -phys
	end
	-- Tires' ray for this wheel (no new rays); past Tires' range none is cast: the last answer stands
	local found, res = WheelRay.reuse(w.wheel, up, w.r + S.Reach)
	if found then
		w.ground = res ~= nil
	end
	local rate = w.rate
	if w.ground then
		rate += (phys - rate) * math.min(1, dt * S.GroundEase)
	elseif ownBrake then
		rate -= rate * math.min(1, dt * S.AirBrake)
	else
		-- (a parked wheel's rate is a tiny number of either sign: going by it, FLY from a standstill spun wheels backward)
		local want = (if math.abs(rate) > S.KeepDir then math.sign(rate) else -math.sign(fwd)) * flat / w.r
		if math.abs(phys) > math.abs(want) then
			want = phys
		end
		rate += (want - rate) * math.min(1, dt * (if math.abs(want) > math.abs(rate) then S.AirUp else S.AirDown))
	end
	w.rate = rate
	w.angle = (w.angle + math.clamp(rate * dt, -S.MaxStep, S.MaxStep)) % (2 * math.pi)
	return w.angle
end

local function remoteRoll(rec: Rec): number
''')

hunk(CV,
     '''	if clock >= meshCheckAt then
		meshCheckAt = clock + 4
		local cabinReady = Visuals.ensureCabin ~= nil and Visuals.ensureCabin()
		local upgrade: Model? = nil
		for car, rec in recs do
			local v = rec.visual
			local due = v ~= nil and (v:GetAttribute("BodyMode") == "Parts" or (cabinReady and v:GetAttribute("CabinMode") == "Parts"))
			if due and (upgrade == nil or rec.own) then
				upgrade = car
			end
		end
		local v = upgrade and recs[upgrade].visual
		if v and ((cabinReady and v:GetAttribute("CabinMode") == "Parts")
			or (v:GetAttribute("BodyMode") == "Parts" and Visuals.ensureMesh and Visuals.ensureMesh())) then
			cleanup(upgrade :: Model)
			task.spawn(build, upgrade)
		end
	end
''',
     '''	if clock >= meshCheckAt then
		meshCheckAt = clock + 4
		-- per body (2026-11-06): the Roadster V2's meshes are its own module's (ensureMesh / ensureCabin "V2"), and so are its six-bar
		-- wheels (WheelMode "Parts" while the wheel meshes were unavailable; Visuals asks VisualsV2 only once a V2 car was built)
		local readyOf: { [string]: { cabin: boolean, wheels: boolean } } = {}
		local function ready(v: Model): { cabin: boolean, wheels: boolean }
			local body = if v:GetAttribute("Body") == "V2" then "V2" else "Roadster"
			local r = readyOf[body]
			if not r then
				r = {
					cabin = Visuals.ensureCabin ~= nil and Visuals.ensureCabin(body) == true,
					wheels = body == "V2" and Visuals.ensureWheels ~= nil and Visuals.ensureWheels(body) == true,
				}
				readyOf[body] = r
			end
			return r
		end
		local upgrade: Model? = nil
		for car, rec in recs do
			local v = rec.visual
			local due = v ~= nil and (v:GetAttribute("BodyMode") == "Parts" or (ready(v).cabin and v:GetAttribute("CabinMode") == "Parts")
				or (ready(v).wheels and v:GetAttribute("WheelMode") == "Parts"))
			if due and (upgrade == nil or rec.own) then
				upgrade = car
			end
		end
		local v = upgrade and recs[upgrade].visual
		if v and ((ready(v).cabin and v:GetAttribute("CabinMode") == "Parts") or (ready(v).wheels and v:GetAttribute("WheelMode") == "Parts")
			or (v:GetAttribute("BodyMode") == "Parts" and Visuals.ensureMesh and Visuals.ensureMesh(if v:GetAttribute("Body") == "V2" then "V2" else nil))) then
			cleanup(upgrade :: Model)
			task.spawn(build, upgrade)
		end
	end
''')

hunk(CV,
     '''			rec.lastFwd = fwd
			-- doors: the server's DoorState ("Open" = driver's door) and the car's DoorStyle; the deck
			-- wing simply stands out (2026-10-24, user: "for the wing dont make it pop out in game")
			-- skipWheels: the A-Chassis branch below poses the same wheel welds from the physics
			-- wheels, so Visuals' own wheel writes would only be overwritten this frame
			Visuals.animate(visual, dt, { speed = fwd, steer = steer, thrust = 1, time = clock, height = height, brake = braking, reverse = reversing,
				doors = car:GetAttribute("DoorState"), doorStyle = car:GetAttribute("DoorStyle"), wingDeploy = true,
				skipWheels = rec.ac and #rec.wheels > 0 })
			if rec.ac then
				local rootCF = ch.CFrame * weld.C0
				for _, w in rec.wheels do
''',
     '''			rec.lastFwd = fwd
			local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
			if rec.v2 then
				-- the Roadster V2's deck wing: out by the speed, all the way while flying (WING_LOW / WING_FULL)
				rec.wingOut = if boosting then 1 else math.clamp((flat - WING_LOW) / (WING_FULL - WING_LOW), 0, 1)
			end
			-- doors: the server's DoorState ("Open" = driver's door) and the car's DoorStyle; the deck
			-- wing simply stands out (2026-10-24, user: "for the wing dont make it pop out in game"; the V2's: rec.wingOut)
			-- skipWheels: the A-Chassis branch below poses the same wheel welds from the physics
			-- wheels, so Visuals' own wheel writes would only be overwritten this frame
			Visuals.animate(visual, dt, { speed = fwd, steer = steer, thrust = 1, time = clock, height = height, brake = braking, reverse = reversing,
				doors = car:GetAttribute("DoorState"), doorStyle = car:GetAttribute("DoorStyle"), wingDeploy = if rec.v2 then rec.wingOut or 0 else true,
				skipWheels = rec.ac and #rec.wheels > 0 })
			if rec.ac then
				local rootCF = ch.CFrame * weld.C0
				-- (the V2's wheel spin) the pedal, not `braking`: d.brake also holds the speed limiter's brake (a fast fall in reverse gear reads 0.5)
				local ownBrake = (d and (tonumber(d.IBrake) or 0) > 0.05 and not reversing) == true
				for _, w in rec.wheels do
''')

hunk(CV,
     '''					if w.t then
						local up = acf:ToObjectSpace(w.wheel.CFrame).UpVector
						local spin = math.atan2(up.Z, up.Y)
						local tc = CFrame.Angles(if w.flip then -spin else spin, 0, 0)
						if not (w.lastT and tc:FuzzyEq(w.lastT, 1e-4)) then
''',
     '''					if w.t then
						local tc: CFrame
						if rec.v2 then
							-- the Roadster V2's six-bar wheels turn at a rate (WHEEL_SPIN)
							tc = CFrame.Angles(spinWheel(w, dt, cf.UpVector, fwd, flat, ownBrake), 0, 0)
						else
							local up = acf:ToObjectSpace(w.wheel.CFrame).UpVector
							local spin = math.atan2(up.Z, up.Y)
							tc = CFrame.Angles(if w.flip then -spin else spin, 0, 0)
						end
						if not (w.lastT and tc:FuzzyEq(w.lastT, 1e-4)) then
''')


# ---------------------------------------------------------------- Visuals ---------------------------------------------------------------------------------
# The dispatcher: Visuals stays the only module the game requires; a V2 look builds the V2 (VisualsV2, loaded the first time one is asked for), and every
# function about a car goes to the module that built it.
hunk(r"Shared\Visuals.lua",
     '''		for _, lamp in ipairs(st.amber) do lamp.Color = amberOn and AMBER_ON or AMBER_OFF end
		st.amberLight.Enabled = amberOn
	end
end

return Visuals
''',
     '''		for _, lamp in ipairs(st.amber) do lamp.Color = amberOn and AMBER_ON or AMBER_OFF end
		st.amberLight.Enabled = amberOn
	end
end

-- THE ROADSTER V2 (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2 ... it should have the
-- accelaration, top speed addition, look, and hitting cars twice as far"): a second body with its own module, Shared/VisualsV2 (on
-- Shared/RoadsterGeometryV2; the car model local copy's, [UPDATE TREES\\car), loaded the first time a V2 car is asked for, so a player who never
-- sees one never builds its geometry or loads its meshes. This module stays the only one the game requires:
--   createRoadster builds a V2 when the look says Body = "V2" (Config.lookAttributes: the Body slot); if that fails, the Roadster;
--   every function about a car goes to the module that built it (VisualsV2.owns; it marks its cars Body "V2"). A clone is nobody's: driftGalaxy's
--   generic path, the rest do nothing with it, as before. place / traffic / police stay here.
--   ensureMesh / ensureCabin take a body ("V2" asks the V2 module), ensureWheels is the V2's alone (its six-bar wheels).
do
	local V2: any = nil
	local V2failed = false
	local function v2(): any
		if V2 == nil and not V2failed then
			local ok, m = pcall(function()
				return require(script.Parent:WaitForChild("VisualsV2", 10))
			end)
			if ok and type(m) == "table" then
				V2 = m
			else
				V2failed = true
				warn("[Visuals] Roadster V2:", m)
			end
		end
		return V2
	end
	for _, name in { "driftGalaxy", "nozzleOffsets", "setPlate", "applyCustomization", "setFlight", "setDoors", "setWing", "wingOn", "poseWingAt",
		"cameraInside", "animate", "animateJets", "setInteriorView" } do
		local own = Visuals[name]
		Visuals[name] = function(model, ...)
			local m = V2
			if m ~= nil and model ~= nil and m.owns(model) then
				return m[name](model, ...)
			end
			return own(model, ...)
		end
	end
	local createOwn = Visuals.createRoadster
	function Visuals.createRoadster(parent, equipped, Config)
		if type(equipped) == "table" and equipped.Body == "V2" then
			local m = v2()
			if m then
				local ok, car = pcall(m.createRoadster, parent, equipped, Config)
				if ok and car then
					return car
				end
				warn("[Visuals] Roadster V2 build:", car)
			end
		end
		return createOwn(parent, equipped, Config)
	end
	local ensureOwn, cabinOwn = Visuals.ensureMesh, Visuals.ensureCabin
	function Visuals.ensureMesh(body)
		if body == "V2" then
			return V2 ~= nil and V2.ensureMesh() == true
		end
		return ensureOwn()
	end
	function Visuals.ensureCabin(body)
		if body == "V2" then
			return V2 ~= nil and V2.ensureCabin() == true
		end
		return cabinOwn()
	end
	function Visuals.ensureWheels(body)
		return body == "V2" and V2 ~= nil and V2.ensureWheels ~= nil and V2.ensureWheels() == true
	end
end

return Visuals
''')

# ------------------------------------------------------------- CosmeticTiers ------------------------------------------------------------------------------
hunk(r"Shared\CosmeticTiers.lua",
     '''local GP = Geometry.P
local SIDE_Z0, SIDE_Z1 = GP.ZF + GP.RA + 0.15, GP.ZR - GP.RA - 0.15
local SIDE_LEN = SIDE_Z1 - SIDE_Z0
-- the tail strip tucks under the diffuser's rear edge (Visuals: the black plate ramps up to the
-- tail's bottom edge at y 0.6, z endZ(0, 0.6)), inside its 5-stud width (2026-10-27, user: "make
-- back under light connected to car too its floating": at ZTAIL - 0.5 it hung 0.38 behind the edge)
local TAIL_Z, TAIL_W = Geometry.endZ(0, 0.6, false) - 0.15, 4.8
CosmeticTiers.Kit = {
	strips = {
		{ pos = Vector3.new(-3.12, 0.37, (SIDE_Z0 + SIDE_Z1) / 2), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Left, from = 0, len = SIDE_LEN },
		{ pos = Vector3.new(0, 0.5, TAIL_Z), size = Vector3.new(TAIL_W, 0.1, 0.1), face = Enum.NormalId.Back, from = SIDE_LEN, len = TAIL_W },
		{ pos = Vector3.new(3.12, 0.37, (SIDE_Z0 + SIDE_Z1) / 2), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Right, from = SIDE_LEN + TAIL_W, len = SIDE_LEN },
		{ pos = Vector3.new(0, 0.5, GP.ZNOSE + 0.75), size = Vector3.new(4.6, 0.1, 0.1), face = Enum.NormalId.Front, from = 2 * SIDE_LEN + TAIL_W, len = 4.6 },
	},
	lap = 2 * SIDE_LEN + TAIL_W + 4.6,
	outline = { halfX = 3.42, front = GP.ZNOSE, back = GP.ZTAIL, corner = 1.6 },
	glow = { Margin = 3.4, Fall = 0.45, Halo = 1.6, Core = 0.62, Peak = 0.85, Hot = 0.28 },
	trail = { X = GP.WX, Z = GP.ZR + 0.55, CoreY = 0.13, GlowY = 0.08 },
}
''',
     '''-- (2026-11-06) A kit per body: the Roadster V2 sits on its own geometry (RoadsterGeometryV2). kitOf builds a kit from a geometry module;
-- Kit = the Roadster's (as before), CosmeticTiers.kitFor(body) = a car's own (its Body attribute; "V2" = the V2's).
local function kitOf(G: any): any
	local GP = G.P
	local SIDE_Z0, SIDE_Z1 = GP.ZF + GP.RA + 0.15, GP.ZR - GP.RA - 0.15
	local SIDE_LEN = SIDE_Z1 - SIDE_Z0
	-- the tail strip tucks under the diffuser's rear edge (Visuals: the black plate ramps up to the
	-- tail's bottom edge at y 0.6, z endZ(0, 0.6)), inside its 5-stud width (2026-10-27, user: "make
	-- back under light connected to car too its floating": at ZTAIL - 0.5 it hung 0.38 behind the edge)
	local TAIL_Z, TAIL_W = G.endZ(0, 0.6, false) - 0.15, 4.8
	return {
		strips = {
			{ pos = Vector3.new(-3.12, 0.37, (SIDE_Z0 + SIDE_Z1) / 2), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Left, from = 0, len = SIDE_LEN },
			{ pos = Vector3.new(0, 0.5, TAIL_Z), size = Vector3.new(TAIL_W, 0.1, 0.1), face = Enum.NormalId.Back, from = SIDE_LEN, len = TAIL_W },
			{ pos = Vector3.new(3.12, 0.37, (SIDE_Z0 + SIDE_Z1) / 2), size = Vector3.new(0.1, 0.1, SIDE_LEN), face = Enum.NormalId.Right, from = SIDE_LEN + TAIL_W, len = SIDE_LEN },
			{ pos = Vector3.new(0, 0.5, GP.ZNOSE + 0.75), size = Vector3.new(4.6, 0.1, 0.1), face = Enum.NormalId.Front, from = 2 * SIDE_LEN + TAIL_W, len = 4.6 },
		},
		lap = 2 * SIDE_LEN + TAIL_W + 4.6,
		outline = { halfX = 3.42, front = GP.ZNOSE, back = GP.ZTAIL, corner = 1.6 },
		glow = { Margin = 3.4, Fall = 0.45, Halo = 1.6, Core = 0.62, Peak = 0.85, Hot = 0.28 },
		trail = { X = GP.WX, Z = GP.ZR + 0.55, CoreY = 0.13, GlowY = 0.08 },
	}
end
CosmeticTiers.Kit = kitOf(Geometry)
local kits: { [string]: any } = {}
function CosmeticTiers.kitFor(body: string?): any
	if body ~= "V2" then
		return CosmeticTiers.Kit
	end
	local k = kits.V2
	if k == nil then
		-- loaded the first time a V2 car needs it (VisualsV2 builds that car on the same geometry)
		local ok, G2 = pcall(function(): any
			return require(script.Parent:WaitForChild("RoadsterGeometryV2", 10) :: ModuleScript)
		end)
		k = if ok and type(G2) == "table" then kitOf(G2) else CosmeticTiers.Kit
		kits.V2 = k
	end
	return k
end
''')

# --------------------------------------------------------- CosmeticFxController ---------------------------------------------------------------------------
# The car model local copy's: the six-bar mesh wheel's rim glow (a clear plate in front of the bars; nothing on the Roadster's part wheels), plus, on V2
# cars only, its Track wing at the body's own 0.18 and its Gloss Black rims' finish (Config row `v2`); the underglow and trail on a car's own body's kit.
CF = r"Client\Controllers\CosmeticFxController.lua"
hunk(CF,
     '''	Ring = { Brightness = 1.3, Canvas = 256, FaceInset = 0.08, Lip = 0.07, Halo = 0.05, HaloAlpha = 0.8, Hub = 0.16, HubCanvas = 64 },
''',
     '''	Ring = { Brightness = 1.3, Canvas = 256, FaceInset = 0.08, Lip = 0.07, Halo = 0.05, HaloAlpha = 0.8, Hub = 0.16, HubCanvas = 64 },
	-- The mesh wheel (the Roadster V2's six-bar wheel, 2026-11-03 in the car model local copy): a mesh takes no SurfaceGui on its surface, so
	-- every lit piece of a wheel is drawn on ONE clear plate just in front of the bars (1 canvas a wheel
	-- where the parts wheel had 8): the six bars (Frames along them) and, for `ring` items, the rings.
	-- Studs, measured on the model (wheel_model.py): Diameter = the lip's outside.
	Plate = { Diameter = 2.21, Lift = 0.006, BarFrom = 0.23, BarTo = 0.97, BarWidth = 0.18, LipWidth = 0.07, HaloWidth = 0.05, HubRadius = 0.205, HubWidth = 0.035 },
''')

hunk(CF,
     '''	rimStrokes: { UIStroke }?, -- rings (Color follows the palette)
''',
     '''	rimStrokes: { UIStroke }?, -- rings (Color follows the palette)
	rimPlates: { BasePart }?, -- the mesh wheels' clear plates (destroyed with the glow)
''')

hunk(CF,
     '''	rec.rimGuis, rec.rimFills, rec.rimStrokes = nil, nil, nil
''',
     '''	for _, plate in rec.rimPlates or {} do
		plate:Destroy()
	end
	rec.rimGuis, rec.rimFills, rec.rimStrokes, rec.rimPlates = nil, nil, nil, nil
''')

hunk(CF,
     '''local function setRimGlow(rec: Rec, parts: { [string]: { BasePart } }, color: Color3, anim: string?, ring: boolean)
	clearRimGlow(rec)
	local ok, centre = pcall(function()
		return (rec.visual:GetBoundingBox()).Position
	end)
	local mid: Vector3 = if ok then centre else Vector3.zero
	rec.rimGuis, rec.rimFills, rec.rimStrokes = {}, {}, {}
	for _, p in parts.RimSpoke do
		if p:IsA("Part") and p.Shape == Enum.PartType.Block then
''',
     '''-- The mesh wheel's lit plate, welded to the tyre in front of the bars (see RIM_GLOW.Plate). Nothing to
-- do in a ViewportFrame preview (no weld there, and no SurfaceGuis draw): the painted meshes show.
local function meshGlowPlate(rec: Rec, spokes: BasePart, mid: Vector3, color: Color3, ring: boolean)
	local w = spokes:FindFirstChildOfClass("Weld")
	local tyre = w and w.Part0
	if not tyre then
		return
	end
	local P = RIM_GLOW.Plate
	local plate = Instance.new("Part")
	plate.Name = "RimGlowPlate"
	plate.Size = Vector3.new(0.02, P.Diameter, P.Diameter)
	plate.CFrame = spokes.CFrame * CFrame.new(spokes.Size.X / 2 + P.Lift + 0.01, 0, 0)
	plate.Transparency = 1
	plate.Anchored = false
	plate.Massless = true
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false, false
	plate.Parent = spokes.Parent
	local weld = Instance.new("Weld")
	weld.Part0 = tyre
	weld.Part1 = plate
	weld.C0 = tyre.CFrame:ToObjectSpace(plate.CFrame)
	weld.Parent = plate
	table.insert(rec.rimPlates :: { BasePart }, plate)
	local canvas = RIM_GLOW.Ring.Canvas
	local px = canvas / P.Diameter
	local gui = rimSurface(rec, plate, mid, Vector2.new(canvas, canvas), RIM_GLOW.Brightness)
	gui.MaxDistance = RIM_GLOW.Range
	local rm = (P.BarFrom + P.BarTo) / 2
	for k = 0, 5 do
		local a = math.rad(60 * k)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.AnchorPoint = Vector2.new(0.5, 0.5)
		fill.Position = UDim2.fromOffset(canvas / 2 + math.sin(a) * rm * px, canvas / 2 - math.cos(a) * rm * px)
		fill.Size = UDim2.fromOffset(P.BarWidth * px, (P.BarTo - P.BarFrom) * px)
		fill.Rotation = 60 * k
		fill.BackgroundColor3 = color
		if ring then
			local tube = Instance.new("UIGradient")
			tube.Name = "Tube"
			tube.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, RIM_GLOW.Tube),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, RIM_GLOW.Tube),
			})
			tube.Parent = fill
		end
		fill.Parent = gui
		table.insert(rec.rimFills :: { Frame }, fill)
	end
	if ring then
		local lip = math.max(2, math.floor(P.LipWidth * px + 0.5))
		rimRing(rec, gui, color, lip, 0)
		rimRing(rec, gui, color, math.max(2, math.floor(P.HaloWidth * px + 0.5)), lip, RIM_GLOW.Ring.HaloAlpha)
		local hub = math.max(2, math.floor(P.HubWidth * px + 0.5))
		rimRing(rec, gui, color, hub, math.floor((P.Diameter / 2 - P.HubRadius) * px + 0.5))
	end
	gui.Parent = plate
end

local function setRimGlow(rec: Rec, parts: { [string]: { BasePart } }, color: Color3, anim: string?, ring: boolean)
	clearRimGlow(rec)
	local ok, centre = pcall(function()
		return (rec.visual:GetBoundingBox()).Position
	end)
	local mid: Vector3 = if ok then centre else Vector3.zero
	rec.rimGuis, rec.rimFills, rec.rimStrokes, rec.rimPlates = {}, {}, {}, {}
	for _, p in parts.RimSpoke do
		if p:IsA("MeshPart") then
			meshGlowPlate(rec, p, mid, color, ring)
		elseif p:IsA("Part") and p.Shape == Enum.PartType.Block then
''')

hunk(CF,
     '''		paint(parts.WingPaint, rgb(p.color), "SmoothPlastic", 0.12)
''',
     '''		-- (the Roadster V2's wing is the deck's rear: the body's own 0.18, as in the car model local copy)
		paint(parts.WingPaint, rgb(p.color), "SmoothPlastic", if visual:GetAttribute("Body") == "V2" then 0.18 else 0.12)
''')

hunk(CF,
     '''	local rims = Config.findCosmetic("Rims", attrs.Rims)
	if rims and not rims.default then
''',
     '''	local rims = Config.findCosmetic("Rims", attrs.Rims)
	if rims and rims.v2 and visual:GetAttribute("Body") == "V2" then
		-- the Roadster V2's six-bar wheel wears some rims its own way (Config's row `v2`: Gloss Black)
		local r2 = table.clone(rims)
		for k, v in rims.v2 do
			r2[k] = v
		end
		rims = r2
	end
	if rims and not rims.default then
''')

hunk(CF,
     '''local KIT = CosmeticTiers.Kit
''',
     '''local KIT = CosmeticTiers.Kit
-- a car's own body's kit (2026-11-06: the Roadster V2 sits on its own geometry; the visual's Body attribute, CosmeticTiers.kitFor)
local function kitOf(visual: Instance?): any
	return if visual and CosmeticTiers.kitFor then CosmeticTiers.kitFor(visual:GetAttribute("Body")) else KIT
end
''')

hunk(CF,
     '''local function makePool(root: BasePart, holder: BasePart): any
	local O = KIT.outline
''',
     '''local function makePool(root: BasePart, holder: BasePart, kit: any?): any
	local O = (kit or KIT).outline
''')

hunk(CF,
     '''local function makeStrips(root: BasePart, holder: BasePart): { any }
	local out = {}
	for _, s in KIT.strips do
''',
     '''local function makeStrips(root: BasePart, holder: BasePart, kit: any?): { any }
	local out = {}
	for _, s in (kit or KIT).strips do
''')

hunk(CF,
     '''		rec.glow = { part = p, lights = lights, pool = makePool(root, p), strips = makeStrips(root, p) }
''',
     '''		local kit = kitOf(rec.visual)
		rec.glow = { part = p, lights = lights, pool = makePool(root, p, kit), strips = makeStrips(root, p, kit), lap = kit.lap }
''')

hunk(CF,
     '''		local lap = KIT.lap
''',
     '''		local lap = g.lap or KIT.lap
''')

hunk(CF,
     '''	for _, side in { -1, 1 } do
		local x = side * KIT.trail.X
''',
     '''	local KT = kitOf(rec.visual).trail -- (the car's own body's)
	for _, side in { -1, 1 } do
		local x = side * KT.X
''')

hunk(CF,
     '''		local glow = ribbon("CosmeticTrailGlow", att("TrailGlowA", Vector3.new(x - tier.glow / 2, KIT.trail.GlowY, KIT.trail.Z)), att("TrailGlowB", Vector3.new(x + tier.glow / 2, KIT.trail.GlowY, KIT.trail.Z)), {
''',
     '''		local glow = ribbon("CosmeticTrailGlow", att("TrailGlowA", Vector3.new(x - tier.glow / 2, KT.GlowY, KT.Z)), att("TrailGlowB", Vector3.new(x + tier.glow / 2, KT.GlowY, KT.Z)), {
''')

hunk(CF,
     '''		local core = ribbon("CosmeticTrail", att("TrailA", Vector3.new(x - tier.core / 2, KIT.trail.CoreY, KIT.trail.Z)), att("TrailB", Vector3.new(x + tier.core / 2, KIT.trail.CoreY, KIT.trail.Z)), {
''',
     '''		local core = ribbon("CosmeticTrail", att("TrailA", Vector3.new(x - tier.core / 2, KT.CoreY, KT.Z)), att("TrailB", Vector3.new(x + tier.core / 2, KT.CoreY, KT.Z)), {
''')

hunk(CF,
     '''			e.Parent = att("TrailSpark", Vector3.new(x, KIT.trail.CoreY + 0.15, KIT.trail.Z))
''',
     '''			e.Parent = att("TrailSpark", Vector3.new(x, KT.CoreY + 0.15, KT.Z))
''')

# Gloss Black: the Roadster V2's six-bar wheel wears it in Metal (the car model local copy's row; on the Roadster's wheels it stays as it is)
hunk(r"Shared\Config.lua",
     '''		{ id = "Black", name = "Gloss Black", color = { 24, 25, 28 }, rarity = "Common", cost = 1800, crate = true, material = "SmoothPlastic", reflectance = 0.1 },
''',
     '''		-- (v2: on the Roadster V2's six-bar wheel, 2026-11-06, the car model local copy's row: SmoothPlastic 0.1 mirrors the sky, on its disc it read
		-- teal; Metal stays black, a shade lighter than the bars so they still show. CosmeticFxController, V2 cars only)
		{ id = "Black", name = "Gloss Black", color = { 24, 25, 28 }, rarity = "Common", cost = 1800, crate = true, material = "SmoothPlastic", reflectance = 0.1,
			v2 = { color = { 40, 42, 47 }, material = "Metal", reflectance = 0.14 } },
''')

# --------------------------------------------------------------- ItemVisual -------------------------------------------------------------------------------
IV = r"Client\UI\ItemVisual.lua"
hunk(IV,
     '''	Wing = { dir = Vector3.new(0.9, 0.55, 1.0), fill = 0.8, sway = 0.35 },
''',
     '''	Wing = { dir = Vector3.new(0.9, 0.55, 1.0), fill = 0.8, sway = 0.35 },
	Body = { dir = Vector3.new(-0.95, 0.42, -0.8), fill = 0.8, sway = 0.4 }, -- (2026-11-06, the UPGRADES tab's cars: the whole car)
''')

hunk(IV,
     '''local masters: { [boolean]: Model } = {}
local doorRigs: { [string]: { [boolean]: any } } = { Butterfly = {}, GullWing = {} } -- [style][wingOn]
''',
     '''local masters: { [string]: Model } = {} -- [carKey]
local doorRigs: { [string]: { [string]: any } } = { Butterfly = {}, GullWing = {} } -- [style][carKey]
-- one dress-up car per body and wing state (2026-11-06: the Roadster V2 is a body of its own)
local function carKey(attrs: { [string]: any }): string
	return (if attrs.Body == "V2" then "V2" else "Roadster") .. "|" .. tostring(attrs.Wing ~= nil and attrs.Wing ~= "None")
end
''')

hunk(IV,
     '''	local m = masters[wingOn]
''',
     '''	local m = masters[carKey(attrs)]
''')

hunk(IV,
     '''				rigs[wingOn] = DL.capture(car, style) -- leaves the doors shut
''',
     '''				rigs[carKey(attrs)] = DL.capture(car, style) -- leaves the doors shut
''')

hunk(IV,
     '''	masters[wingOn] = built
''',
     '''	masters[carKey(attrs)] = built
''')

hunk(IV,
     '''			local rig = doorRigs[doorStyle][attrs.Wing ~= nil and attrs.Wing ~= "None"]
''',
     '''			local rig = doorRigs[doorStyle][carKey(attrs)]
''')

hunk(IV,
     '''				local offs = Visuals.nozzleOffsets(masters[attrs.Wing ~= nil and attrs.Wing ~= "None"])
''',
     '''				local offs = Visuals.nozzleOffsets(masters[carKey(attrs)])
''')

hunk(IV,
     '''					boost = spec.set == true, thrusters = thrusters,
''',
     '''					boost = spec.set == true, thrusters = thrusters, body = attrs.Body, -- (body: its kit, CosmeticTiers.kitFor)
''')

hunk(IV,
     '''		local K = CosmeticTiers.Kit
''',
     '''		local K = CosmeticTiers.kitFor(g.body) -- (the car's own body's: the Roadster V2 has its own)
''')

hunk(IV,
     '''				local at = ((t * tier.chase) % 1) * CosmeticTiers.Kit.lap
''',
     '''				local at = ((t * tier.chase) % 1) * K.lap
''')

hunk(IV,
     '''		local KT = CosmeticTiers.Kit.trail
''',
     '''		local KT = CosmeticTiers.kitFor(g.body).trail
''')

# -------------------------------------------------------------- ItemPreview -------------------------------------------------------------------------------
IP = r"Client\UI\ItemPreview.lua"
hunk(IP,
     '''	Doors = { dir = Vector3.new(-0.9, 0.55, -0.75), fill = 0.62 }, -- front three-quarter, doors open
''',
     '''	Doors = { dir = Vector3.new(-0.9, 0.55, -0.75), fill = 0.62 }, -- front three-quarter, doors open
	Body = { dir = Vector3.new(-0.95, 0.42, -0.8), fill = 0.66 }, -- (2026-11-06, the UPGRADES tab's cars) the whole car, front three-quarter
''')

hunk(IP,
     '''-- The framing box of the parts a kind is about (nil = the whole model).
''',
     '''-- Body (2026-11-06, the UPGRADES tab's cars: the Roadster, the Roadster V2): the whole car of that body in the stock look, built once per body
-- (no driver; Visuals.createRoadster builds a V2 by the look's Body) and cloned per card.
local bodyBase: { [string]: Model } = {}
local function bodyCar(body: string?): Model?
	local key = if body == "V2" then "V2" else "Roadster"
	local ok, model = pcall(function()
		local base = bodyBase[key]
		if not base then
			local Visuals = require(UIKit.Shared:WaitForChild("Visuals"))
			local m = Visuals.createRoadster(nil, Config.lookAttributes({ Body = key }), Config)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
					d:Destroy()
				end
			end
			bake(m)
			bodyBase[key] = m
			base = m
		end
		return base:Clone()
	end)
	return if ok then model else nil
end

-- The framing box of the parts a kind is about (nil = the whole model).
''')

hunk(IP,
     '''	elseif kind == "Wing" then
		src = wingCar(attrs.WingFinish, attrs.Paint)
	else
''',
     '''	elseif kind == "Wing" then
		src = wingCar(attrs.WingFinish, attrs.Paint)
	elseif kind == "Body" then
		src = bodyCar(attrs.Body)
	else
''')

hunk(IP,
     '''	local model = if kind == "Doors" or kind == "Wing" then src else src:Clone()
''',
     '''	local model = if kind == "Doors" or kind == "Wing" or kind == "Body" then src else src:Clone()
''')

# ---------------------------------------------------------------- DoorLoop --------------------------------------------------------------------------------
# The car model local copy's: while the doors are open the cut glass shows and the V2's whole glass (BodyGlassShut) hides; nothing on the Roadster.
hunk(r"Client\UI\DoorLoop.lua",
     '''	if #list == 0 then
		return nil
	end
	local handle: any = {}
	local last = -1
	function handle.pose(f: number)
		f = math.clamp(f, 0, 1)
		if math.abs(f - last) < 1e-4 then
''',
     '''	if #list == 0 then
		return nil
	end
	-- 2026-11-06 (the Roadster V2, user in the car model local copy: "fix the windshield that has small gaps i can see through it like its separated not
	-- one piece"): shut, one whole glass (VisualsV2's BodyGlassShut) stands in for the cut pieces, which stay hidden; while the doors are open the pieces
	-- show in its look and it hides. The Roadster has no BodyGlassShut: nothing changes for it.
	local whole = model:FindFirstChild("BodyGlassShut", true) :: BasePart?
	local pieces: { BasePart } = {}
	if whole then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "BodyGlass" or string.match(d.Name, "^DoorGlass[LR]$") or string.match(d.Name, "^DoorRoofGlass[LR]$")) then
				table.insert(pieces, d)
			end
		end
	end
	local shownT = if whole then whole.Transparency else 0
	local wasOpen = false
	local function swap(open: boolean)
		if not whole or open == wasOpen then
			return
		end
		wasOpen = open
		whole.Transparency = if open then 1 else shownT
		for _, p in pieces do
			p.Transparency = if open then shownT else 1
		end
	end
	local handle: any = {}
	local last = -1
	function handle.pose(f: number)
		f = math.clamp(f, 0, 1)
		swap(f > 1e-4)
		if math.abs(f - last) < 1e-4 then
''')

# ---------------------------------------------------------------- Showroom --------------------------------------------------------------------------------
hunk(r"Shared\Showroom.lua",
     '''function Showroom:applyLook(equipped)
	if type(equipped) ~= "table" then return end
	local look = {}
	for key, value in pairs(equipped) do look[key] = value end
	self.look = look
	self:_vis("applyCustomization", self.carModel, look, self.config)
end
''',
     '''function Showroom:applyLook(equipped)
	if type(equipped) ~= "table" then return end
	local look = {}
	for key, value in pairs(equipped) do look[key] = value end
	local otherCar = (look.Body or "Roadster") ~= (self.look.Body or "Roadster")
	self.look = look
	if otherCar then self:_rebuildCar() end
	self:_vis("applyCustomization", self.carModel, look, self.config)
end

-- Another car on the turntable (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it), where the
-- old one stood, the old one gone. MenuController reads the car through :car() each time, so it follows.
function Showroom:_rebuildCar()
	local ok, car = pcall(self.visuals.createRoadster, self.set, self.look, self.config)
	if not ok or not car then
		warn("[Showroom] car:", car)
		return
	end
	local old = self.carModel
	car.Parent = self.set
	self.carModel = car
	if old then old:Destroy() end
	self:_vis("setFlight", car, false, 0)
	local lp = game:GetService("Players").LocalPlayer
	if lp then self:_vis("setPlate", car, lp.Name) end
	self:_vis("setInteriorView", car, self.view == "Interior")
	self:_poseTable()
end
''')

# ------------------------------------------------------------- LobbyShowcase ------------------------------------------------------------------------------
hunk(r"Shared\LobbyShowcase.lua",
     '''function LobbyShowcase:setLook(attrs: any)
	self.look = self.cfg.look(self.config, attrs)
	if self.car then
''',
     '''function LobbyShowcase:setLook(attrs: any)
	local before = (self.look and self.look.Body) or "Roadster"
	self.look = self.cfg.look(self.config, attrs)
	if self.car and before ~= (self.look.Body or "Roadster") then
		self:_remake()
	end
	if self.car then
''')

hunk(r"Shared\LobbyShowcase.lua",
     '''-- The parked car's pose (and the lamps / wing for the current Lighting).
function LobbyShowcase:_park()
''',
     '''-- Another car (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it) where the old one was parked,
-- dressed as _make dresses it, the old one gone.
function LobbyShowcase:_remake()
	local player = Players.LocalPlayer
	local ok, car = pcall(self.visuals.createRoadster, self.folder, self.look, self.config)
	if not ok or not car then
		warn("[LobbyShowcase] car:", car)
		return
	end
	local old = self.car
	self.car = car
	self:_vis("setPlate", car, player and player.Name or "")
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			else
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
	end
	self:_vis("setFlight", car, false, 0)
	self:_vis("setWing", car, true, true)
	if old then
		old:Destroy()
	end
	if self.base then
		self:_park()
	end
end

-- The parked car's pose (and the lamps / wing for the current Lighting).
function LobbyShowcase:_park()
''')

# ------------------------------------------------------------ TrafficController ---------------------------------------------------------------------------
TRF = r"Client\Controllers\TrafficController.lua"
hunk(TRF,
     '''local CopView = require(Shared:WaitForChild("CopView"))
''',
     '''local CopView = require(Shared:WaitForChild("CopView"))
local Config = require(Shared:WaitForChild("Config")) -- (the car's Body: how far it throws traffic, its stat.throw)
''')

hunk(TRF,
     '''		local fast = HT ~= nil and pvFlat.Magnitude >= HT.Fly
		local ghost: boolean? = nil -- (asked of DriveController only on a contact)
''',
     '''		local fast = HT ~= nil and pvFlat.Magnitude >= HT.Fly
		-- how far my throws fly, x (2026-11-06, the Roadster V2; user: "it should have ... hitting cars twice as far"): the Body item's stat.throw
		-- (Config.Cosmetics.Body; the Roadster's none = 1). Every throw of mine at Hits.Fly+ (MyHit, FlyOver over me or aside) leaves with its whole
		-- velocity x sqrt(throw), sideways and up alike, so its whole path is throw x as long and as high (the car model local copy's MyThrow); its spin
		-- unchanged. Cops' throws (PoliceKnockSpeed, Fly+) don't follow.
		local bodyItem = Config.findCosmetic("Body", car:GetAttribute("Body"))
		local throwK = math.sqrt(math.max(0, tonumber(bodyItem and bodyItem.stat and bodyItem.stat.throw) or 1))
		local ghost: boolean? = nil -- (asked of DriveController only on a contact)
''')

hunk(TRF,
     '''						knock(c, pose, tvFlat * FO.Carry + way * FO.Boost * f, car, { up = up, spin = spin, lift = FO.Lift })
					else
						knock(c, pose, tv * 0.5 - away * FO.AsideShove, car)
					end
''',
     '''						knock(c, pose, (tvFlat * FO.Carry + way * FO.Boost * f) * throwK, car, { up = up * throwK, spin = spin, lift = FO.Lift })
					elseif throwK == 1 then
						knock(c, pose, tv * 0.5 - away * FO.AsideShove, car)
					else
						local push = (tv * 0.5 - away * FO.AsideShove) * throwK
						knock(c, pose, push, car, { up = (32 + math.min(22, push.Magnitude / throwK * 0.22)) * throwK, lift = 0 }) -- (the knock's own hop, x throwK)
					end
''')

hunk(TRF,
     '''					knock(c, pose, push, car, { up = up, lift = 0 })
				end
				break
''',
     '''					knock(c, pose, push * throwK, car, { up = up * throwK, lift = 0 })
				end
				break
''')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--root", default=MAIN_SRC)
    ap.add_argument("--only", default=None, help="comma list of files to apply")
    a = ap.parse_args()
    only = set(a.only.split(",")) if a.only else None
    texts, crlf, changed = {}, {}, {}
    bad = 0
    for path, anchor, repl in HUNKS:
        if only and path not in only:
            continue
        full = os.path.join(a.root, path)
        if path not in texts:
            raw = open(full, encoding="utf-8", newline="").read()
            crlf[path] = "\r\n" in raw
            texts[path] = raw.replace("\r\n", "\n")
        s = texts[path]
        if repl in s:
            print("already in:", path, anchor[:60].strip().replace("\n", " | "))
            continue
        n = s.count(anchor)
        if n != 1:
            print("ANCHOR x%d: %s :: %s" % (n, path, anchor[:90].strip().replace("\n", " | ")))
            bad += 1
            continue
        texts[path] = s.replace(anchor, repl)
        changed[path] = True
        print("ok:", path, anchor[:60].strip().replace("\n", " | "))
    if bad:
        print("NOT WRITTEN: %d anchors" % bad)
        return 1
    if a.dry:
        print("dry run: %d files would change" % len(changed))
        return 0
    for path in changed:
        s = texts[path]
        if crlf[path]:
            s = s.replace("\n", "\r\n")
        open(os.path.join(a.root, path), "w", encoding="utf-8", newline="").write(s)
    # new files
    for dirpath, _, files in os.walk(STAGE):
        for f in files:
            src = os.path.join(dirpath, f)
            rel = os.path.relpath(src, STAGE)
            if only and rel not in only:
                continue
            dst = os.path.join(a.root, rel)
            if os.path.exists(dst) and open(dst, "rb").read() == open(src, "rb").read():
                print("same:", rel)
                continue
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copyfile(src, dst)
            print("new file:", rel)
    print("written: %d files changed" % len(changed))
    return 0


if __name__ == "__main__":
    sys.exit(main())
