--!strict
-- Garage: the shop / customisation screen. One screen for both places it opens:
--   * the in-world upgrade shop (GarageZone pad) and the main menu's GARAGE / SHOP: UIController's
--     Garage mode over the showroom car
--   * the HUD SHOP button anywhere in the world: PanelHost hosts it as an overlay and previews on
--     your own car (see PanelHost)
-- 2026-10-21 redesign (user: "improve garage ui to not only be nicer and more appealing -> but
-- also easier to naviagate"), Midnight Chrome from the Codex mockup
-- assets/menu/mockups/mockup_garage.png, built with MenuKit:
--   * top bar: BACK always top-left, the title, cash top-right
--   * ONE row of category tabs (icon + word), click / Q-E / gamepad L1-R1, the active one lit
--     with a red underline; the old TUNE / STYLE sub-pages are gone (every page is a tab)
--   * the car stays the hero (centre-right; showroom camera or your own car behind the overlay)
--   * item pages: a strip of square cards along the bottom with obvious states (cyan check =
--     equipped, silver check = owned, cash price, Robux price, crate tag = crate-only), and a
--     detail card on the left with stat bars (before -> after) and ONE big action (BUY / EQUIP /
--     EQUIPPED / UPGRADE / Robux / to the crates)
--   * CRATES (ShopCrates) and ROBUX are lists in the left column
-- Items are Config.Cosmetics rows; purchases go through Net "Buy" / "Equip" (GarageService) and
-- the real MarketplaceService prompt (ShopService grants; a product id of 0 keeps the prompt
-- silent until the real id is pasted into ProgressConfig.Products).
-- Emits "back", "preview"(category, id | nil), "engineRev"(engine: a click on a card whose engine
-- sounds in the shop) and "garageView"(view) through ui:_emit.
-- Built by its host: Garage.new(ui, fresh, keep). The host may give ui.register(button, fn)
-- (gamepad A while driving) and ui.shopOverlay = true.
-- ShopCrates relies on: self.ui, self.Config, self.panel, self.body (vertical list), self.bodyW,
-- self:button(parent, o), self:renderBody(keep). Garage.drawCard / rarityColor / robuxPrice /
-- promptProduct are used by ShopCrates and CashPanel.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local ItemPreview = require(script.Parent:WaitForChild("ItemPreview"))
local ItemVisual = require(script.Parent:WaitForChild("ItemVisual"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))
local C, F = UIKit.C, UIKit.F
local MP = MenuKit.P
local frame, label, corner, stroke, list, pad, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.pad, UIKit.new
local X = UIKit.X
local num = UIKit.num

-- glyph hints beside the tab row (keyboard Q / E, gamepad L1 / R1)
UIKit.KEYS.tabPrev = UIKit.KEYS.tabPrev or { "Q" }
UIKit.KEYS.tabNext = UIKit.KEYS.tabNext or { "E" }

local LABEL_FACE = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local NUM_FACE = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

-- Every page is a tab. kind: "perf" (upgrade cards), "tiers" (engine / wing cards with stats),
-- "grid" (cosmetic cards), "crates", "robux", "role" (COPS RP: COP / THIEF). view = the showroom camera.
local TABS = {
	{ id = "Performance", label = "UPGRADES", icon = "upgrades", fallback = "wrench", kind = "perf", view = "Performance" },
	{ id = "Engine", label = "ENGINE", icon = "engine", kind = "tiers", category = "Engine", view = "Performance" },
	{ id = "Wing", label = "WING", icon = "wing", fallback = "fly", kind = "tiers", category = "Wing", view = "Aero" },
	{ id = "Paint", label = "PAINT", icon = "paint", kind = "grid", category = "Paint", view = "Exterior" },
	{ id = "Rims", label = "RIMS", icon = "rims", kind = "grid", category = "Rims", view = "Exterior" },
	{ id = "Doors", label = "DOORS", icon = "doors", kind = "grid", category = "Doors", view = "Exterior" },
	{ id = "Tint", label = "TINT", icon = "tint", kind = "grid", category = "Tint", view = "Exterior" },
	{ id = "Underglow", label = "GLOW", icon = "underglow", kind = "grid", category = "Underglow", view = "Exterior" },
	{ id = "Rockets", label = "JETS", icon = "flame", kind = "grid", category = "BoostColor", view = "Rockets" },
	{ id = "Trail", label = "TRAIL", icon = "trail", kind = "grid", category = "Trail", view = "Exterior" },
	{ id = "Interior", label = "CABIN", icon = "cabin", kind = "grid", category = "Interior", view = "Interior" },
	{ id = "Crates", label = "CRATES", icon = "crate", kind = "crates", view = "Exterior" },
	{ id = "Robux", label = "ROBUX", icon = "robux", kind = "robuxgrid", view = "Exterior" },
	-- COPS RP (local copy only, 2026-11-06; user: "since theres no police option, add a option somewhere to switch to not a policeman",
	-- "same with the other side make it so you can switch to police or maybe you can do it in shop"): ROLE, COP or THIEF (renderRoles)
	{ id = "Role", label = "ROLE", icon = "copBadge", kind = "role", view = "Exterior" },
}
-- old tab ids (PanelHost.openShop("Robux"), MenuController's SHOP -> "Crates", saved state)
local ALIAS = { Tune = "Performance", Style = "Paint" }
-- COPS RP (local copy only): Shared/CopsConfig; nil without it (then no ROLE tab and no ARREST SPEED card)
local CopsCfg: any = nil
do
	local ok, m = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CopsConfig", 5) :: any)
	end)
	CopsCfg = if ok and type(m) == "table" then m else nil
end
-- COPS RP (local copy only, 2026-11-06): your side, the player attribute Role the server sets ("Cop" | "Thief"; nil before the first
-- pick, which UI/RolePick asks for at PLAY)
local function localRole(): string?
	local lp = Players.LocalPlayer
	local r = if lp then lp:GetAttribute("Role") else nil
	return if r == "Cop" or r == "Thief" then r else nil
end
-- COPS RP (local copy only, 2026-11-06; user: "cop is not a tesla roadster its a cop car", then for the cop shop "Upgrades and effects"):
-- a cop drives the police car (Shared/CopCarBody), which takes only the upgrades, the engine and the effects (GLOW, JETS, TRAIL): no WING,
-- PAINT, RIMS, DOORS, TINT or CABIN tabs for cops (the Roadster's, for when they play a thief); the crates and Robux tabs stay.
local COP_HIDDEN = { Wing = true, Paint = true, Rims = true, Doors = true, Tint = true, Interior = true }
local function tabsFor(): { any }
	local role = localRole()
	local t = {}
	for _, tab in TABS do
		if tab.kind == "role" then
			-- COPS RP (local copy only, 2026-11-06; user: "add a option somewhere to switch to not a policeman", "same with the other side"):
			-- ROLE for cops and thieves alike; none before the first pick (the pick screen at PLAY asks then)
			if CopsCfg and role then
				table.insert(t, tab)
			end
		elseif not (role == "Cop" and COP_HIDDEN[tab.id]) then
			table.insert(t, tab)
		end
	end
	return t
end
local UPGRADES = {
	{ id = "Boost", label = "JETS", icon = "flame", stats = { { "BOOST", "boostSeconds", "sec" }, { "FLY", "flySeconds", "sec" } } },
	{ id = "Speed", label = "SPEED", icon = "speed", stats = { { "TOP", "topSpeed", "mph" }, { "0-60", "accel", "zero60" } } },
	{ id = "Handling", label = "HANDLING", icon = "handling", stats = { { "GRIP", "grip", "pct" } } },
}
local TIER_STATS = {
	Engine = { { "TOP", "topSpeed", "mph" }, { "0-60", "accel", "zero60" } },
	Wing = { { "GRIP", "grip", "pct" } },
}
-- COPS RP (local copy only, 2026-11-06; user: "Cop shop shouldjust be the roadster shop for their car and it should match. Only thing that is
-- different for cops is they can purchase upgrades for Arrest Speed"): a 4th UPGRADES card for cops only (LocalPlayer attribute Role):
-- ARREST SPEED (Shared/CopsConfig.Upgrade.Arrest: the same prices as the other tracks; level in profile.cop.arrest; bought with remote
-- CopUpgrade, Services/CopsService). Its stat: how fast the arrest bar fills (x1.0 .. x2.0). (CopsCfg: required above, with the tabs.)
local COP_UP = { id = "Arrest", label = "ARREST SPEED", icon = "arrestSpeed", cop = true, stats = { { "ARREST", "arrest", "times" } } }
local function upgradesFor(): { any }
	local lp = game:GetService("Players").LocalPlayer
	if CopsCfg and lp and lp:GetAttribute("Role") == "Cop" then
		local t = table.clone(UPGRADES)
		table.insert(t, COP_UP)
		return t
	end
	return UPGRADES
end
local function upMax(up: any, Config: any): number
	return if up.cop then #CopsCfg.Upgrade.Arrest.Prices else #Config.UpgradePrices[up.id]
end
local function upLevel(up: any, profile: any, levels: any, maxLevel: number): number
	if up.cop then
		return CopsCfg.arrestLevel(profile)
	end
	return math.clamp(math.floor(tonumber(levels[up.id]) or 0), 0, maxLevel)
end

local Garage = {}
Garage.__index = Garage

-- Robux prices: managed pricing (regional prices + price tests) is on for every product, so the
-- number on screen is ALWAYS this player's live price (UI/RobuxPrices, progress agent), never
-- ProgressConfig's. nil until it arrives: the Robux icon shows with no number.
local RobuxPrices: any = nil
local function prices(): any
	if not RobuxPrices then
		-- never yields (cards render in one go); looked up again until the module exists
		local mod = script.Parent:FindFirstChild("RobuxPrices")
		local ok, m = pcall(function()
			return if mod then require(mod :: ModuleScript) :: any else nil
		end)
		if ok and type(m) == "table" then
			RobuxPrices = m
			pcall(m.load)
		end
	end
	return RobuxPrices
end
function Garage.robuxPrice(key: string): number?
	local R = prices()
	return if R then R.get(key) else nil
end
-- Keeps a TextLabel on the product's live price ("" until known).
function Garage.bindRobux(t: TextLabel?, key: string)
	if not t then
		return
	end
	local R = prices()
	if R and R.bind then
		R.bind(t, key)
	else
		t.Text = ""
	end
end

-- The real purchase prompt; silent while the product id is still 0 (ProgressConfig).
function Garage.promptProduct(key: string)
	local p = ProgressConfig.Products[key]
	if p and p.id > 0 then
		pcall(function()
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, p.id)
		end)
	end
end

-- The real game pass prompt (ProgressConfig.Passes; 2026-10-23, economy pass); silent while the
-- pass id is still 0 (no "coming soon"). ShopService grants + equips the set on purchase.
function Garage.promptPass(key: string)
	local p = ProgressConfig.Passes and ProgressConfig.Passes[key]
	if p and p.id > 0 then
		pcall(function()
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, p.id)
		end)
	end
end

-- TRY chip on the ROADSTER AURORA card (2026-10-24): the free 60 s test drive of the whole set on
-- your own car (UI/AuroraTrial + TrialService), once per server session, never for owners, only
-- while your car is in the world. Gone once used.
function Garage.trialChip(card: Instance, P: boolean)
	local mod = script.Parent:FindFirstChild("AuroraTrial")
	local okT, Trial = pcall(function()
		return if mod then require(mod :: ModuleScript) :: any else nil
	end)
	if not okT or type(Trial) ~= "table" or not Trial.canTry or not Trial.canTry() then
		return
	end
	local h = if P then 20 else 26
	local chip = new("TextButton", {
		Name = "TrialTry", Text = "TRY", AutoButtonColor = false, BorderSizePixel = 0, AutomaticSize = X,
		BackgroundTransparency = 0.05, BackgroundColor3 = Color3.fromRGB(10, 13, 19), TextColor3 = MP.white,
		Font = F.label, TextSize = if P then 11 else 14, Size = UDim2.fromOffset(0, h),
		AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(6, if P then 10 else 12), ZIndex = 5,
	}, card)
	chip:SetAttribute("Fixed", true)
	corner(chip, "full")
	pad(chip, if P then 8 else 11, if P then 8 else 11)
	local st = stroke(chip, Color3.new(1, 1, 1), if P then 1.5 else 2)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(80, 255, 190), Color3.fromRGB(170, 110, 255)),
	}, st)
	local conn = Players.LocalPlayer:GetAttributeChangedSignal("AuroraTrial"):Connect(function()
		if not Trial.canTry() then
			chip:Destroy()
		end
	end)
	chip.Destroying:Connect(function()
		conn:Disconnect()
	end)
	chip.Activated:Connect(function()
		UIKit.sound("click", chip)
		Trial.try()
		chip:Destroy()
	end)
end

-- Every item a pass grants: { { slot, item } } (ProgressConfig.passItems over Config).
local function passItems(key: string): { any }
	local okC, Config = pcall(function()
		return require(UIKit.Shared:WaitForChild("Config") :: ModuleScript) :: any
	end)
	return if okC and ProgressConfig.passItems then ProgressConfig.passItems(key, Config) else {}
end
Garage.passItems = passItems

-- A pass's own engine (the Roadster Aurora's, 2026-10-28, user: "make sure in shop you indicate somehow the
-- aurora pack comes with a special engine") and its top speed over the best engine sold, in MPH.
local function passEngine(key: string): (any?, number)
	for _, e in passItems(key) do
		if e.slot == "Engine" then
			local okC, Config = pcall(function()
				return require(UIKit.Shared:WaitForChild("Config") :: ModuleScript) :: any
			end)
			local best = 0
			for _, it in (okC and Config.Cosmetics.Engine) or {} do
				if not it.pass and it.stat then
					best = math.max(best, it.stat.top or 0)
				end
			end
			local top = e.item.stat and e.item.stat.top or 0
			return e.item, math.floor((top - best) * (if okC then Config.MphPerStud else 0.9) + 0.5)
		end
	end
	return nil, 0
end
Garage.passEngine = passEngine

-- Does the profile own this pass? Bought passes are in profile.passes (2026-10-23, economy v2;
-- the perk passes have no items), else every item of it (Galaxy paints also came from crates).
-- The passes' extra top speed in MPH for a profile (Roadster Aurora +10, ProgressConfig.passMph):
-- every stat shown here includes it, as the car does (2026-10-28)
local function passMph(profile: any): number
	return if type(profile) == "table" then ProgressConfig.passMph(profile.passes) else 0
end

local function ownsPass(profile: any, key: string): boolean
	if type(profile.passes) == "table" and profile.passes[key] == true then
		return true
	end
	local items = passItems(key)
	if #items == 0 then
		return false
	end
	for _, e in items do
		local owned = type(profile.owned) == "table" and profile.owned[e.slot]
		if not (type(owned) == "table" and owned[e.item.id] == true) then
			return false
		end
	end
	return true
end
Garage.ownsPass = ownsPass

-- The Starter Pack (economy v2): seconds left on this player's offer, nil when not on offer
-- (server attribute StarterPackUntil; never where paid random items are restricted: it holds a
-- crate).
function Garage.starterLeft(): number?
	local def = ProgressConfig.StarterPack
	if not def or not ProgressConfig.Products[def.product] then
		return nil
	end
	local lp = Players.LocalPlayer
	if lp:GetAttribute("PaidRandomRestricted") ~= false then
		return nil
	end
	local untilT = lp:GetAttribute("StarterPackUntil")
	if type(untilT) ~= "number" then
		return nil
	end
	local left = untilT - workspace:GetServerTimeNow()
	return if left > 0 then left else nil
end

-- "2D 14H" / "5H 12M" / "9M"
function Garage.timeLeft(sec: number): string
	local d = math.floor(sec / 86400)
	local h = math.floor(sec % 86400 / 3600)
	local m = math.floor(sec % 3600 / 60)
	if d > 0 then
		return string.format("%dD %dH", d, h)
	elseif h > 0 then
		return string.format("%dH %dM", h, m)
	end
	return string.format("%dM", math.max(1, m))
end

-- Not enough cash on a cash BUY: PanelHost.offerCash pops up the Robux purchase of the smallest
-- cash pack that covers the shortfall (2026-10-27; where packs are not sold: the CASH sheet with
-- the item's own Robux card, when product names one). false = not offered (packs not sold here
-- and no product): the caller keeps its normal buy (the server answers "can't afford").
function Garage.offerCash(need: number, product: string?): boolean
	local ok, PH = pcall(function()
		return require(script.Parent:WaitForChild("PanelHost")) :: any
	end)
	if not ok or type(PH) ~= "table" or not PH.offerCash then
		return false
	end
	local ok2, shown = pcall(PH.offerCash, { need = math.max(1, math.ceil(need)), product = product })
	return ok2 and shown == true
end

-- The Robux CASH sheet (progress agent's CashPanel through PanelHost). PanelHost shows one panel
-- at a time, so from the in-game shop the sheet replaces the shop.
function Garage.openCashShop()
	local ok, PH = pcall(function()
		return require(script.Parent:WaitForChild("PanelHost")) :: any
	end)
	-- PanelHost.openCash: the plain CASH sheet (Robux cash packs + FREE REWARD); offerCash stays
	-- for the not-enough-cash case
	if ok and type(PH) == "table" then
		if PH.openCash then
			pcall(PH.openCash)
		elseif PH.open then
			pcall(PH.open, "Cash")
		end
	end
end

-- A tab / item icon: MenuKit's menu icons, else ShopIcons (ProgressConfig.Icons image or drawn).
local function drawIcon(key: string, parent: Instance?, size: number, color: Color3, fallback: string?): any
	local id = MenuKit.Icons[key] or (MenuKit.TabIcons and MenuKit.TabIcons[key])
	if type(id) == "string" and id ~= "" then
		local h = frame(parent, { Name = "Icon_" .. key, Size = UDim2.fromOffset(size, size) })
		new("ImageLabel", {
			Name = "Image", BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1.15, 1.15), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		}, h)
		return h
	end
	local h = ShopIcons.draw(key, parent, size, color)
	if fallback and #h:GetChildren() == 0 then
		h:Destroy()
		h = ShopIcons.draw(fallback, parent, size, color)
	end
	h.AnchorPoint, h.Position = Vector2.zero, UDim2.new()
	return h
end
Garage.drawIcon = drawIcon

function Garage.new(ui: any, fresh: boolean, keep: any?): any
	local self = setmetatable({}, Garage) :: any
	self.ui = ui
	self.Config = ui.Config
	local want = (keep and keep.tab) or ui.garageTab or "Performance"
	self.tab = ALIAS[want] or want
	if COP_HIDDEN[self.tab] and game:GetService("Players").LocalPlayer:GetAttribute("Role") == "Cop" then
		self.tab = "Performance" -- (COPS RP: a Roadster-only tab remembered from playing a thief)
	end
	self.sel = if fresh or not keep then {} else keep.sel
	self.upSel = (keep and keep.upSel) or "Boost"
	Garage.current = self
	-- the in-game shop (PanelHost over the world) is the same screen as the lobby garage; the HUD
	-- under it is hidden while it is open (user: "make layout of shop in game same as garage menu
	-- layout"), touch driving input let go first, and shown again on close
	if ui.shopOverlay then
		local hud = ui.hud
		if hud and hud.root then
			pcall(function()
				if hud.releaseTouch then
					hud:releaseTouch()
				end
			end)
			self.hiddenHud = hud.root
			self.hudWasVisible = hud.root.Visible
			hud.root.Visible = false
		end
	end
	self:build(fresh)
	self:watchRole() -- (COPS RP: a role switch builds the screen again, Garage:rebuild)
	-- Q / E switch tabs (high priority, so nothing else takes them while the shop is open)
	self.actionName = "RoadsterGarageTabs" .. tostring(math.random(1, 1e9))
	ContextActionService:BindActionAtPriority(self.actionName, function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		if UserInputService:GetFocusedTextBox() ~= nil then
			return Enum.ContextActionResult.Pass
		end
		self:stepTab(if input.KeyCode == Enum.KeyCode.E then 1 else -1)
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, Enum.KeyCode.Q, Enum.KeyCode.E)
	return self
end

-- Stable handles for the tutorial spotlight (read-only): the open shop / garage screen and a
-- named element in it ("Tab_<id>", "BuyCrate_<id>", "OpenCrate_<id>", "Swatch_<itemId>",
-- "Product_<key>", "Card_<upgradeId>", "Back", "Cash"). nil when nothing is open.
Garage.current = nil :: any
function Garage.getElement(name: string): GuiObject?
	local g = Garage.current
	if not g or not g.panel or not g.panel.Parent then
		return nil
	end
	local found = g.panel:FindFirstChild(name, true)
	return if found and found:IsA("GuiObject") then found else nil
end

function Garage:state(): any
	return { tab = self.tab, sel = self.sel, upSel = self.upSel }
end

function Garage:destroy()
	-- (COPS RP, local copy only: no more rebuilds on a role switch, and no answer to a role pick is acted on)
	self.dead = true
	if self.roleConn then
		self.roleConn:Disconnect()
		self.roleConn = nil
	end
	if Garage.current == self then
		Garage.current = nil
	end
	self.ui.garageTab = self.tab
	self.ui.toastY = nil
	if self.hiddenHud then
		if self.hiddenHud.Parent then
			self.hiddenHud.Visible = self.hudWasVisible ~= false
		end
		self.hiddenHud = nil
	end
	if self.actionName then
		ContextActionService:UnbindAction(self.actionName)
		self.actionName = nil
	end
	if self.crates then
		self.crates:destroy()
		self.crates = nil
	end
	if self.panel then
		self.panel:Destroy()
	end
end

-- UIKit.button; under PanelHost its press goes through the host's registry (gamepad A while
-- driving, one debounced press).
function Garage:button(parent: Instance, o: any): any
	local b = self:_button(parent, o)
	-- a buy you can't afford yet (drawn "secondary") answers with the error sound
	local n = tostring(o.name or "")
	if o.style == "secondary" and (n:find("^Buy") or n:find("^Upgrade_") or (n == "Action" and tostring(o.text or ""):find("^BUY"))) then
		b:SetAttribute("Sfx", "error")
	end
	return b
end

function Garage:_button(parent: Instance, o: any): any
	local fn = o.onActivate
	if fn and self.ui.register then
		local o2 = table.clone(o)
		o2.onActivate = nil
		local b = UIKit.button(parent, o2)
		self.ui.register(b, fn)
		return b
	end
	return UIKit.button(parent, o)
end

-- MenuKit.button (9-slice art), registered like the UIKit ones under PanelHost.
function Garage:mkButton(parent: Instance, o: any): any
	local fn = o.onActivate
	if fn and self.ui.register then
		local o2 = table.clone(o)
		o2.onActivate = nil
		local b = MenuKit.button(parent, o2)
		self.ui.register(b, fn)
		return b
	end
	return MenuKit.button(parent, o)
end

function Garage:statText(value: number, kind: string): string
	local MPH = self.Config.MphPerStud or 1.25
	if kind == "sec" then
		return string.format("%.1fs", value)
	elseif kind == "mph" then
		return tostring(math.floor(value * MPH + 0.5)) .. " MPH"
	elseif kind == "zero60" then
		return string.format("%.1fs", 60 / math.max(1, value * MPH))
	elseif kind == "pct" then
		return string.format("%d%%", math.floor(value * 100 + 0.5))
	elseif kind == "times" then
		return string.format("x%.1f", value) -- (COPS RP: ARREST SPEED)
	end
	return string.format("%.1f", value)
end

function Garage.isOwned(profile: any, category: string, item: any): boolean
	if item.default then
		return true
	end
	local owned = type(profile.owned) == "table" and profile.owned[category]
	return type(owned) == "table" and owned[item.id] == true
end
local isOwned = Garage.isOwned

function Garage:equippedId(category: string): string?
	local p = self.ui.profile
	local e = type(p.equipped) == "table" and p.equipped[category]
	if e then
		return e
	end
	local d = self.Config.defaultItem(category)
	return d and d.id
end

function Garage:tabDef(id: string?): any
	id = ALIAS[id or ""] or id
	-- (COPS RP: a cop's shop has no Roadster-only tabs: those fall back to the first. self.tabSet = the tabs this screen was built with,
	-- so a role switch never asks for a tab the strip doesn't have before Garage:rebuild builds it again)
	local tabs = self.tabSet or tabsFor()
	for _, t in tabs do
		if t.id == id then
			return t
		end
	end
	return tabs[1]
end

-- What the shop shows (quest progress pushes every few seconds while driving must not rebuild
-- the page under the player's finger).
-- Cash alone is NOT part of it: driving income changes cash every 0.5 s and rebuilt the whole
-- page each time (the "shop keeps flickering ... while moving"); see affordKey.
local function shopSig(p: any): string
	local parts = {}
	-- (+ the passes owned and the Starter Pack, economy v2: a perk pass has no item to change)
	-- (+ p.cop: COPS RP's ARREST SPEED level, local copy only)
	for _, t in { p.levels, p.equipped, p.crates, p.passes, p.starterPack, p.cop } do
		if type(t) == "table" then
			local keys = {}
			for k, v in t do
				table.insert(keys, tostring(k) .. "=" .. tostring(v))
			end
			table.sort(keys)
			table.insert(parts, table.concat(keys, ","))
		end
	end
	if type(p.owned) == "table" then
		local keys = {}
		for slot, set in p.owned do
			if type(set) == "table" then
				for id in set do
					table.insert(keys, slot .. "." .. tostring(id))
				end
			end
		end
		table.sort(keys)
		table.insert(parts, table.concat(keys, ","))
	end
	return table.concat(parts, "|")
end

---------------------------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------------------------
function Garage:build(fresh: boolean)
	local ui = self.ui
	local P = ui.phone
	local SW = ui.root.Size.X.Offset
	local SH = ui.root.Size.Y.Offset
	if SW < 100 then
		SW, SH = if P then 844 else 1280, if P then 390 else 720
	end
	-- phones: a wider margin so nothing sits in the rounded screen corners (user: "bottom left
	-- garage ui is getting cut off on mobile"); the bottom row gets more again (see below)
	local pd = if P then 16 else 22
	self.P, self.SW, self.SH, self.pd = P, SW, SH, pd
	local panel = frame(ui.screen, { Name = "Garage", Size = UDim2.fromScale(1, 1) })
	self.panel = panel

	-- ONE slim top row (user: "the top bar is so big that it shiifts it all down so much", "why is
	-- the bar going across"): [BACK][MENU] [Q] tabs... [E] [cash]. No title, no full-width band.
	local hh = ui:_t(if P then 34 else 42)
	local gap = if P then 6 else 8
	local bw = if P then 84 else 112
	local back = self:mkButton(panel, {
		name = "Back", kind = "secondary", text = "BACK", textSize = if P then 11 else 14, align = "left",
		inset = if P then 10 else 14, size = UDim2.fromOffset(bw, hh), pos = UDim2.fromOffset(pd, pd),
		textColor = MP.white,
		drawIcon = function(parent, size, color)
			return UIKit.chevron(parent, "left", math.floor(size * 0.7), 2, MP.blue)
		end,
		onActivate = function()
			ui:_emit("back")
		end,
	})
	back:SetAttribute("Sfx", "back")
	self.back = back
	-- console glyphs: B on BACK
	ui:_glyphSlot(back, "back", if P then 14 else 16, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 4, 1, 4), ZIndex = 3 })
	local x = pd + bw + gap
	-- no MENU / house button (user: "Keep only BACK: from the lobby it goes to the menu, from the
	-- world it returns to the game. Remove the house button."): BACK's "back" is answered by the host
	-- cash: big and high-contrast (user: "make it so the cash is clearer to see"): the HUD's bill
	-- icon + a large white number
	local cw = if P then 128 else 210
	local cashBox = frame(panel, {
		Name = "Cash", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -pd, 0, pd), Size = UDim2.fromOffset(cw, hh),
	})
	-- tablets with Roblox's leaderboard on (UI:listCovers; 2026-11-01, user: "tablet only place the cash in shop
	-- bottom right and the top bar make the cutoff the right side of 5 star ui where it is now", "adjust garage too
	-- on tablet not just shop"): the cash box goes to the bottom-right corner (in the shop a little in from the car
	-- view's corner) and the top bar ends at the cutoff (UI:listCut, where the POLICE picker's INSANE card ended)
	local listCut = if ui.listCovers and ui:listCovers() then ui:listCut() else nil
	if listCut then
		local inset = if ui.shopOverlay then 10 else 0
		cashBox.AnchorPoint = Vector2.new(1, 1)
		cashBox.Position = UDim2.new(1, -(pd + inset), 1, -(pd + inset))
		cashBox.ZIndex = 4 -- (over the shop's car view, built after it)
	end
	MenuKit.art(cashBox, "secondary")
	local cashRow = frame(cashBox, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	pad(cashRow, 8, 12)
	list(cashRow, "x", 8, Enum.HorizontalAlignment.Right)
	local ci = drawIcon("cash", cashRow, math.floor(hh * 0.78), MP.white)
	ci.LayoutOrder = 1
	self.cash = label(cashRow, "", if P then 17 else 24, F.display, MP.white, {
		AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2, TextStrokeColor3 = C.black, TextStrokeTransparency = 0.5,
	})
	self.cash.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	-- tap / click / gamepad A on the cash box: the Robux CASH sheet (user: "in shop clicking on the
	-- cash ui should bring up robux cash shop")
	local cashHit = self:_button(cashBox, {
		name = "CashButton", style = "ghost", size = UDim2.fromScale(1, 1), radius = 10, selectable = true,
		onActivate = function()
			Garage.openCashShop()
		end,
	})
	cashHit.BackgroundTransparency = 1
	cashHit.ZIndex = 3
	for _, d in cashHit:GetDescendants() do
		if d:IsA("UIStroke") then
			d.Enabled = false
		end
	end
	self.cashButton = cashHit

	-- tabs in the same row: [Q] tabs... [E]
	local tabY = pd
	local tabH = hh
	self.tabY, self.tabH = tabY, tabH
	local gh = if P then 14 else 18
	local gw = if P then 20 else 26
	local right = if listCut then math.ceil(listCut) - gw else pd + cw + gap -- (the tab strip ends at the cutoff)
	local gq = ui:_glyphSlot(panel, "tabPrev", gh, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(x, tabY + tabH / 2) })
	local ge = ui:_glyphSlot(panel, "tabNext", gh, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0, tabY + tabH / 2) })
	local _g = { gq, ge }
	local strip = new("ScrollingFrame", {
		Name = "Tabs", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
		Position = UDim2.fromOffset(x + gw, tabY), Size = UDim2.new(1, -(x + gw + right + gw), 0, tabH + 2),
		CanvasSize = UDim2.new(), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
	}, panel)
	list(strip, "x", if P then 2 else 4)
	self.tabStrip = strip
	self.tabs = {}
	self.tabSet = tabsFor() -- (COPS RP: kept with the strip; tabDef / stepTab / renderBody read it)
	for i, tab in self.tabSet do
		local ts = if P then 10 else 12
		local isz = math.floor(tabH * 0.56)
		local tpad, tgap = if P then 7 else 10, if P then 4 else 6
		local textW = TextService:GetTextSize(tab.label, ts, Enum.Font.GothamBold, Vector2.new(1000, 100)).X
		local b = self:button(strip, {
			name = "Tab_" .. tab.id, style = "tab", size = UDim2.fromOffset(tpad * 2 + isz + tgap + textW + 4, tabH), radius = 6,
			onActivate = function()
				self:selectTab(tab.id)
			end,
		})
		b.LayoutOrder = i
		local row = frame(b, { Name = "Row", Size = UDim2.fromScale(1, 1) })
		pad(row, tpad, tpad)
		list(row, "x", tgap)
		local ic = drawIcon(tab.icon, row, isz, C.muted, tab.fallback)
		ic.LayoutOrder = 1
		local t = label(row, tab.label, ts, F.label, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		t.FontFace = LABEL_FACE
		local underline = frame(b, {
			Name = "Underline", BackgroundTransparency = 0, BackgroundColor3 = MP.red, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -1), Size = UDim2.new(1, -14, 0, 3), Visible = false,
		})
		underline:SetAttribute("Fixed", true)
		corner(underline, 2)
		self.tabs[tab.id] = b
	end

	-- content: the detail card / list column on the left, the item strip along the bottom
	self.contentY = tabY + tabH + (if P then 6 else 12)
	-- UIController's toast ("SPORT EQUIPPED") sits just under the tab row, centred
	ui.toastY = self.contentY
	self.colW = if P then 250 else 340
	self.stripH = if P then 86 else 100
	self.contentH = SH - self.contentY - pd
	self.detail = frame(panel, { Name = "Detail", Position = UDim2.fromOffset(pd, self.contentY), Size = UDim2.fromOffset(self.colW, 100) })
	self.cardGap = if P then 8 else 10
	if P then
		-- phones: one swipe row of cards along the bottom (no scrollbar line)
		-- (user, 10-23: "fix bottom choice option in garage and shop being cut off on mobile view"):
		-- the row shows WHOLE cards only (its window is sized to n cards, the rest are a swipe away,
		-- so no card is ever sliced by the window edge), and the window has a margin inside it so
		-- the selected card's ring is never clipped. The cards themselves sit where they always did.
		local ring = 5 -- room for the selection ring / focus outline around a card
		local avail = SW - (pd * 2 + 28)
		local n = math.max(1, math.floor((avail + self.cardGap) / (self.stripH + self.cardGap)))
		local rowW = n * self.stripH + (n - 1) * self.cardGap
		self.items = new("ScrollingFrame", {
			Name = "Items", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
			-- the bottom corners of a phone are rounded: the row starts further in and sits higher
			AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, pd + 14 - ring, 1, -(pd + 6 + 3 - ring)),
			Size = UDim2.fromOffset(rowW + ring * 2, self.stripH + ring * 2),
			CanvasSize = UDim2.new(), ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X,
			AutomaticCanvasSize = Enum.AutomaticSize.X,
		}, panel)
		list(self.items, "x", self.cardGap)
		pad(self.items, ring, ring, ring, ring)
		self.itemsBox = self.items
		self.itemsH = self.stripH + 6 + 6
	else
		-- PC (user: "the options should be in container to side of equip and explaining its value
		-- not way under it"): the options grid sits in its own glass panel right beside the detail
		-- card, same top, same height; the car stays visible to the right of both
		local ix = pd + self.colW + 12
		local cols = 3
		self.itemsW = cols * self.stripH + (cols - 1) * self.cardGap + 22
		local box = frame(panel, {
			Name = "ItemsBox", Position = UDim2.fromOffset(ix, self.contentY), Size = UDim2.fromOffset(self.itemsW, self.contentH),
			-- over the world (HUD shop) the HUD under it must not show through the panels
			BackgroundTransparency = if ui.shopOverlay then 0.04 else 0.18, BackgroundColor3 = Color3.fromRGB(10, 13, 19),
		})
		corner(box, 10)
		stroke(box, MP.silver, 1, 0.55)
		self.items = new("ScrollingFrame", {
			Name = "Items", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
			Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -8, 1, -12),
			CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = C.hair,
			ScrollingDirection = Enum.ScrollingDirection.Y, AutomaticCanvasSize = Enum.AutomaticSize.Y,
			VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		}, box)
		new("UIGridLayout", {
			CellSize = UDim2.fromOffset(self.stripH, self.stripH), CellPadding = UDim2.fromOffset(self.cardGap, self.cardGap),
			FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		}, self.items)
		pad(self.items, 2, 2, 2, 4)
		self.itemsBox = box
		self.itemsH = 0
	end
	self.body = new("ScrollingFrame", {
		Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
		Position = UDim2.fromOffset(pd - 6, self.contentY), Size = UDim2.new(0, self.colW + 12, 1, -(self.contentY + pd)),
		CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = C.hair,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.Always,
	}, panel)
	self.bodyW = self.colW - 6
	-- in-game shop (over the world): a turning 3D car in the space where the lobby garage shows its
	-- turntable (user: "add like a rotating 3d display in the ui though of the car kind of like the
	-- garage but a ui version"): right of the detail card / options, above the phone card row
	if ui.shopOverlay then
		local x0 = if P then pd + self.colW + 10 else pd + self.colW + 12 + (self.itemsW or 0) + 12
		local y1 = if P then SH - (self.itemsH or self.stripH) - pd - 12 else self.contentY + self.contentH
		local w, h = SW - pd - x0, y1 - self.contentY
		if w > 120 and h > 90 then
			self.showcase = frame(panel, { Name = "Showcase", Position = UDim2.fromOffset(x0, self.contentY), Size = UDim2.fromOffset(w, h) })
			self.showcaseW, self.showcaseH = w, h
		end
	end
	self:refreshCash()
	self.sig = shopSig(ui.profile)
	self.lastCash = num(ui.profile.cash)
	self.afford = self:affordKey(self.lastCash)
	self:selectTab(self.tab, true, fresh)
	ui:_refreshGlyphs()
end

function Garage:refreshCash()
	self.cash.Text = UIKit.commas(self.ui.profile.cash)
end

-- Which prices the cash covers (every upgrade / item / crate price): the page only re-renders
-- when crossing one of them changes what is affordable, never on plain cash ticks.
local priceList: { number }? = nil
function Garage:affordKey(cash: number): number
	if not priceList then
		local prices: { number } = {}
		for _, list_ in self.Config.UpgradePrices do
			for _, v in list_ do
				table.insert(prices, v)
			end
		end
		for _, items in self.Config.Cosmetics do
			for _, item in items do
				if item.cost then
					table.insert(prices, item.cost)
				end
			end
		end
		for _, crate in ProgressConfig.Crates or {} do
			if type(crate) == "table" and crate.cost then
				table.insert(prices, crate.cost)
			end
		end
		-- (COPS RP, local copy only: the cop role's price too, so the ROLE tab's UNLOCK lights up as the cash reaches it)
		if CopsCfg and type(CopsCfg.Unlock) == "table" and type(CopsCfg.Unlock.Price) == "number" then
			table.insert(prices, CopsCfg.Unlock.Price)
		end
		priceList = prices
	end
	local n = 0
	for _, v in priceList :: { number } do
		if cash >= v then
			n += 1
		end
	end
	return n
end

function Garage:setProfile(p: any)
	local prof = p or self.ui.profile
	local cash = num(prof.cash)
	local sig = shopSig(prof)
	local afford = self:affordKey(cash)
	self:refreshCash()
	if sig == self.sig and afford == self.afford then
		self.lastCash = cash
		return -- cash ticked (driving income): the number updates, the page stays put
	end
	-- a purchase went through (cash went down and something changed): the confirm sound
	if sig ~= self.sig and self.lastCash and cash < self.lastCash then
		UIKit.sound("confirm")
	end
	self.lastCash = cash
	self.sig = sig
	self.afford = afford
	if self.crates and self.crates.revealing then
		return -- the crate reveal is playing: re-render when it closes
	end
	self:renderBody(true)
end

function Garage:stepTab(dir: number)
	local idx = 1
	local tabs = self.tabSet or tabsFor() -- (COPS RP: the strip's own tabs)
	for i, tab in tabs do
		if tab.id == self.tab then
			idx = i
		end
	end
	idx = (idx - 1 + dir) % #tabs + 1
	self:selectTab(tabs[idx].id)
	UIKit.sound("hover", true)
end

function Garage:onKey(kc: Enum.KeyCode)
	if self.crates and self.crates:onKey(kc) then
		return
	end
	if kc == Enum.KeyCode.ButtonB then
		self.ui:_emit("back")
	elseif kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 then
		self:stepTab(if kc == Enum.KeyCode.ButtonR1 then 1 else -1)
	end
end

-- compatibility: callers that still pick a sub page
function Garage:selectSub(id: string)
	self:selectTab(id)
end

function Garage:selectTab(id: string, force: boolean?, announce: boolean?)
	local tab = self:tabDef(id)
	id = tab.id
	local changed = id ~= self.tab
	if not changed and not force then
		return
	end
	self.tab = id
	for tid, b in self.tabs do
		local on = tid == id
		UIKit.style(b, if on then "tabOn" else "tab")
		b.Underline.Visible = on
		local row = b:FindFirstChild("Row")
		if row then
			for _, d in row:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextColor3 = if on then MP.white else MP.silver
				end
			end
		end
	end
	-- keep the active tab in view
	local b = self.tabs[id]
	task.defer(function()
		if b.Parent and self.tabStrip.Parent then
			local s = self.tabStrip
			local left = b.AbsolutePosition.X - s.AbsolutePosition.X + s.CanvasPosition.X
			local want = left - (s.AbsoluteSize.X - b.AbsoluteSize.X) / 2
			local maxX = math.max(0, s.AbsoluteCanvasSize.X - s.AbsoluteSize.X)
			s.CanvasPosition = Vector2.new(math.clamp(want, 0, maxX), 0)
		end
	end)
	if changed or announce then
		self.ui:_emit("preview", nil)
		if tab.category then
			self.sel[tab.category] = nil -- each visit starts on the equipped item
		end
		self.ui:_emit("garageView", tab.view)
	end
	self:renderBody(not changed)
end

function Garage:clearBody()
	if self.crates then
		self.crates:destroy()
		self.crates = nil
	end
	for _, holder in { self.body, self.items, self.detail } do
		for _, c in holder:GetChildren() do
			if not c:IsA("UIComponent") then
				c:Destroy()
			end
		end
	end
	self.cards, self.action, self.actionAlt, self.cardList, self.selectedCard = {}, nil, nil, {}, nil
end

function Garage:renderBody(keepSelection: boolean)
	local ui = self.ui
	local selName
	local sel = ui:_selectedInGui()
	if keepSelection and sel and sel:IsDescendantOf(self.panel) then
		selName = sel.Name
	end
	local canvasY = self.body.CanvasPosition.Y
	local itemsCanvas = self.items.CanvasPosition
	self:clearBody()
	local tab = self:tabDef(self.tab)
	local listKind = tab.kind == "crates" or tab.kind == "robux"
	self.body.Visible = listKind
	self.itemsBox.Visible = not listKind
	self.detail.Visible = not listKind
	if self.showcase then
		self.showcase.Visible = not (self.P and listKind) -- phones: the wide crate list takes that space
	end
	if listKind then
		-- the crate / Robux lists want a wider column than the detail card
		local lw = math.min(if self.P then 400 else 470, self.SW * 0.55)
		self.bodyW = lw - 6
		self.body.Size = UDim2.new(0, lw + 12, 1, -(self.contentY + self.pd))
	end
	local first
	if tab.kind == "perf" then
		first = self:renderUpgrades()
	elseif tab.kind == "tiers" or tab.kind == "grid" then
		first = self:renderItems(tab)
	elseif tab.kind == "crates" then
		local ShopCrates = require(script.Parent:WaitForChild("ShopCrates"))
		self.crates = ShopCrates.new(self)
		first = self.crates.first
	elseif tab.kind == "robux" then
		first = self:renderRobux()
	elseif tab.kind == "robuxgrid" then
		first = self:renderRobuxGrid()
	elseif tab.kind == "role" then
		first = self:renderRoles(not keepSelection) -- COPS RP: COP / THIEF (a new visit starts on your own side)
	end
	if keepSelection then
		self.body.CanvasPosition = Vector2.new(0, canvasY)
		self.items.CanvasPosition = itemsCanvas
	end
	-- gamepad links: back -> tabs -> (action) -> cards
	local currentTab = self.tabs[self.tab]
	local tabList = {}
	for _, t in self.tabSet or tabsFor() do -- (COPS RP: the strip's own tabs)
		table.insert(tabList, self.tabs[t.id])
	end
	UIKit.linkH(tabList)
	if self.cashButton and tabList[#tabList] then
		-- gamepad: right from the last tab reaches the cash box (the CASH sheet)
		tabList[#tabList].NextSelectionRight = self.cashButton
		self.cashButton.NextSelectionLeft = tabList[#tabList]
		self.cashButton.NextSelectionDown = self.action or self.selectedCard or first
	end
	local down = if listKind then first else (self.action or self.selectedCard or first)
	for _, b in tabList do
		b.NextSelectionUp = self.back
		b.NextSelectionDown = down
	end
	for _, a in { self.action, self.actionAlt } do
		a.NextSelectionUp = currentTab
		a.NextSelectionDown = self.selectedCard or first
	end
	self:linkCardsUp(self.action or currentTab)
	if listKind and first then
		first.NextSelectionUp = first.NextSelectionUp or currentTab
	end
	self.back.NextSelectionDown = currentTab
	ui.defaultButton = (if listKind then first else (self.selectedCard or first)) or currentTab
	self:refreshShowcase()
	if ui.input == "Gamepad" then
		local target
		if selName then
			local found = self.panel:FindFirstChild(selName, true)
			if found and found:IsA("GuiButton") and found.Selectable and found.Visible then
				target = found
			end
		end
		if not target and not (sel and sel.Parent and sel:IsDescendantOf(self.panel)) then
			target = ui.defaultButton
		end
		if target then
			pcall(function()
				GuiService.SelectedObject = target
			end)
		end
	end
end

---------------------------------------------------------------------------------------------
-- Cards (bottom strip)
---------------------------------------------------------------------------------------------
-- A square card: art inside, state badge top-right, price / tag along the bottom.
function Garage:card(name: string, onPick: () -> ()): any
	local ch = self.stripH
	local btn = self:button(self.items, {
		name = name, style = "swatch", size = UDim2.fromOffset(ch, ch), radius = 10, onActivate = onPick,
	})
	btn.BackgroundColor3 = Color3.fromRGB(22, 26, 33)
	btn.LayoutOrder = #self.cardList + 1
	table.insert(self.cardList, btn)
	-- hovering / focusing a card previews it too (the pick still takes a click / A)
	return btn
end

-- bottom tag: cash price, Robux price, crate-only, or nothing (owned)
function Garage:cardTag(btn: any, item: any, cat: string?)
	local P = self.P
	local h = if P then 18 else 24
	local tag = frame(btn, {
		Name = "Tag", BackgroundTransparency = 0.12, BackgroundColor3 = Color3.fromRGB(8, 10, 14), AutomaticSize = X,
		Size = UDim2.fromOffset(0, h), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5),
	})
	corner(tag, "full")
	pad(tag, 7, 7)
	list(tag, "x", 4, Enum.HorizontalAlignment.Center)
	if item.cost then
		-- the HUD's bill icon instead of "$" (user: "for cash use dollar icon instead of $")
		local ic = drawIcon("cash", tag, if P then 13 else 17, MP.white)
		ic.LayoutOrder = 1
		local t = label(tag, UIKit.commas(item.cost), if P then 10 else 13, F.label, MP.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		t.FontFace = NUM_FACE
		t:SetAttribute("Fixed", true)
	elseif item.robux or item.pass then
		-- a Developer Product or a game pass: the Robux glyph + this player's live price
		local ic = ShopIcons.draw("robux", tag, if P then 12 else 15, MP.white)
		ic.LayoutOrder = 1
		local t = label(tag, "", if P then 10 else 13, F.label, MP.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		t.FontFace = NUM_FACE
		t:SetAttribute("Fixed", true)
		Garage.bindRobux(t, item.robux or item.pass)
	elseif item.career then
		-- the career's last prize (Career Yellow): not for sale, not in a crate
		local ic = ShopIcons.draw("star", tag, if P then 13 else 16, MP.silver)
		ic.LayoutOrder = 1
		local lk = ShopIcons.draw("lock", tag, if P then 11 else 14, MP.silver)
		lk.LayoutOrder = 2
	else
		local ic = ShopIcons.draw("crate", tag, if P then 13 else 16, MP.silver)
		ic.LayoutOrder = 1
		local lk = ShopIcons.draw("lock", tag, if P then 11 else 14, MP.silver)
		lk.LayoutOrder = 2
	end
end

-- top-right badge: cyan ring + check = equipped, faint silver check = owned (the card's style
-- recolours drawn icons, so the ring carries the colour)
function Garage:cardBadge(btn: any, equipped: boolean)
	local P = self.P
	local ds = if P then 18 else 24
	local disc = frame(btn, {
		Name = if equipped then "Equipped" else "Owned", BackgroundTransparency = if equipped then 0 else 0.25,
		BackgroundColor3 = if equipped then Color3.fromRGB(10, 40, 52) else Color3.fromRGB(8, 10, 14),
		Size = UDim2.fromOffset(ds, ds), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 9),
	})
	corner(disc, "full")
	local ring = new("UIStroke", { Color = if equipped then MP.cyan else MP.silver, Thickness = if equipped then 2 else 1, Transparency = if equipped then 0 else 0.5 }, disc)
	local _ = ring
	ShopIcons.draw("check", disc, math.floor(ds * 0.62), MP.silver)
end

function Garage:markSelected()
	self.selectedCard = nil
	for _, c in self.cardList do
		local on = c:GetAttribute("Pick") == true
		c:SetAttribute("Selected", on)
		UIKit.style(c)
		if on then
			self.selectedCard = c
		end
	end
end

-- A pass's tag word (ProgressConfig.Passes `tag`, the Roadster Aurora's "OP!"; 2026-10-28, user: "add a OP! text
-- to top right card of roadster aurora in the same gradient color scheme", "make OP! top right, also make it on left
-- side card too"): heavy type in the set's own flowing gradient (rarityPaint, in step with its strips; x as in
-- flowRarity), outlined dark so it reads over the art.
function Garage.tagLabel(parent: Instance, text: string, size: number, x: any, props: { [string]: any }?): TextLabel
	local t = label(parent, text, size, F.label, Color3.new(1, 1, 1), props)
	t.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	t:SetAttribute("Fixed", true)
	new("UIStroke", { Color = Color3.fromRGB(8, 10, 14), Thickness = if size < 17 then 1.5 else 2, Transparency = 0.1 }, t)
	Garage.rarityPaint(t, x)
	return t
end

-- Card looks per slot -------------------------------------------------------------------------
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 210, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
})
Garage.RAINBOW = RAINBOW

function Garage.rarityColor(item: any): Color3
	local r = item and ProgressConfig.Rarity[item.rarity or "Common"]
	return UIKit.colorOf(r and r.color)
end

-- Exclusive (the ROADSTER AURORA set, 2026-10-24; user: "the aurora car top is still yellow i said it
-- shouldnt be legendary, it needs to be its own rarity") and Mythic (the rainbow glow / trail,
-- 2026-10-27; user: "rainbow glow and trail are rarest"): every strip / border a rarity colour fills
-- shows that rarity's `gradient` (ProgressConfig.Rarity: Exclusive's aurora, Mythic's rainbow)
-- flowing slowly across it: a UIGradient (no Neon) on a white fill (a gradient multiplies
-- BackgroundColor3), its Offset swung by ONE shared Heartbeat loop at ~30 Hz; destroyed strips drop
-- out of the list.
local exclusiveFlows: { UIGradient } = {}
local exclusiveConn: RBXScriptConnection? = nil
-- x = an item row, a rarity name or the Color3 rarityColor gave -> its rarity's name when that
-- rarity has a flowing gradient (Exclusive, Mythic), else nil
function Garage.flowRarity(x: any): string?
	local defs = ProgressConfig.Rarity :: any
	local name: string? = nil
	if type(x) == "table" then
		name = x.rarity
	elseif type(x) == "string" then
		name = x
	elseif typeof(x) == "Color3" then
		for r, d in defs do
			local c = UIKit.colorOf(d.color)
			if d.gradient and math.abs(x.R - c.R) + math.abs(x.G - c.G) + math.abs(x.B - c.B) < 0.01 then
				name = r
			end
		end
	end
	local d = if name then defs[name] else nil
	return if d and d.gradient then name else nil
end
function Garage.isExclusive(x: any): boolean
	return Garage.flowRarity(x) == "Exclusive"
end
function Garage.exclusiveSequence(rarity: string?): ColorSequence
	local d = (ProgressConfig.Rarity :: any)[rarity or "Exclusive"]
	local cols = (d and d.gradient) or { { 40, 235, 190 }, { 90, 255, 140 }, { 160, 90, 255 } }
	local kps = {}
	for i, c in cols do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / math.max(1, #cols - 1), UIKit.colorOf(c)))
	end
	return ColorSequence.new(kps)
end
-- obj = a Frame (its fill) or a UIStroke; x as in flowRarity. Does nothing for other rarities.
function Garage.rarityPaint(obj: Instance, x: any)
	local rarity = if obj then Garage.flowRarity(x) else nil
	if not rarity then
		return
	end
	if obj:IsA("UIStroke") then
		obj.Color = Color3.new(1, 1, 1)
	elseif obj:IsA("GuiObject") then
		(obj :: any).BackgroundColor3 = Color3.new(1, 1, 1)
	end
	local g = Instance.new("UIGradient")
	g.Name = "ExclusiveFlow"
	g.Color = Garage.exclusiveSequence(rarity)
	g.Parent = obj
	table.insert(exclusiveFlows, g)
	if not exclusiveConn then
		local acc = 0
		exclusiveConn = RunService.Heartbeat:Connect(function(dt: number)
			acc += dt
			if acc < 1 / 30 then
				return
			end
			acc = 0
			-- teal -> green -> violet sliding back and forth (one sweep ~3.5 s)
			local off = Vector2.new(math.sin(os.clock() * math.pi / 3.5) * 0.45, 0)
			for i = #exclusiveFlows, 1, -1 do
				local f = exclusiveFlows[i]
				if f.Parent == nil then
					table.remove(exclusiveFlows, i)
				else
					f.Offset = off
				end
			end
			if #exclusiveFlows == 0 and exclusiveConn then
				exclusiveConn:Disconnect()
				exclusiveConn = nil
			end
		end)
	end
end

-- Two-layer card art (UI/CardArt, ART agent): GLOW / JETS / TRAIL / CABIN / TINT / ENGINE and flat
-- DOORS; nil when the module is missing (the old drawn art stays).
local CardArtMod: any = nil
local function cardArt(): any
	if CardArtMod == nil then
		local mod = script.Parent:FindFirstChild("CardArt")
		local ok, m = pcall(function()
			return if mod then require(mod :: ModuleScript) :: any else nil
		end)
		CardArtMod = if ok and type(m) == "table" then m else false
	end
	return CardArtMod or nil
end
Garage.cardArt = cardArt

-- The flat drawn wheel (crate roll cards, crate odds rows): dark tyre, the rim in its colour
-- (glowing rims, item.glow, get a glow edge), spokes and a hub. Below 30 px the spokes would blur into mush, so
-- tiny wheels keep just the rim and the hub.
function Garage.drawWheel(parent: Instance, d: number, col: Color3, neon: boolean?): Frame
	local tyre = UIKit.circle(parent, d, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(16, 17, 19) })
	if d < 30 then
		-- small (odds rows): a light tyre edge so dark rims (Gloss Black) still read as a wheel
		stroke(tyre, Color3.fromRGB(150, 156, 168), 1, 0.35)
	end
	local rim = UIKit.circle(tyre, math.floor(d * 0.74), { BackgroundTransparency = 0, BackgroundColor3 = col })
	if neon then
		stroke(rim, col, if d < 30 then 1 else 2, 0)
	end
	if d >= 30 then
		for k = 0, 5 do
			local a = math.rad(k * 60 + 15)
			local sp = frame(rim, {
				BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(40, 43, 48), Size = UDim2.fromOffset(2, math.floor(d * 0.34)),
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * d * 0.17, 0.5, -math.cos(a) * d * 0.17), Rotation = k * 60 + 15,
			})
			corner(sp, 1)
		end
	end
	UIKit.circle(rim, math.max(3, math.floor(d * (if d < 30 then 0.26 else 0.18))), { BackgroundTransparency = 0, BackgroundColor3 = if d < 30 then Color3.fromRGB(96, 102, 112) else Color3.fromRGB(40, 43, 48) })
	tyre:SetAttribute("Fixed", true)
	return tyre
end

-- flat = true: 2D art only, never a 3D ItemPreview (the crate roll draws dozens of cards).
-- centred = true: a card with no price tag (the crate reveal): the art sits in the middle.
function Garage.drawCard(btn: any, cat: string, item: any, ch: number, P: boolean, flat: boolean?, centred: boolean?): any
	local col = UIKit.colorOf(item.color)
	local animated = item.anim == "cycle" or item.anim == "rainbow"
	if cat == "Paint" then
		local bk = MenuKit.bucket(btn, math.floor(ch * 0.68), col, animated, item.galaxy)
		if bk then
			bk.AnchorPoint, bk.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45)
			return
		end
	end
	-- the ART agent's card art (the garage keeps its 3D doors; flat doors art is for crate cards)
	local CA = cardArt()
	if CA and CA.has(cat, item) and (cat ~= "Doors" or flat) then
		CA.draw(btn, cat, item, ch, { at = if flat or centred then CA.CRATE_AT else nil })
		return
	end
	if cat == "Paint" or cat == "BoostColor" or cat == "Interior" or cat == "Tint" then
		btn.BackgroundColor3 = col
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.white, Color3.new(0.68, 0.68, 0.72)) }, btn)
		if cat == "Tint" then
			-- a glass sheen across the swatch
			local sheen = frame(btn, { BackgroundTransparency = 0.88, BackgroundColor3 = C.white, Size = UDim2.new(0.09, 0, 1.05, 0), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.5), Rotation = 24 }) -- thin and faint: the tint colour dominates (user)
			sheen:SetAttribute("Fixed", true)
		end
		return
	end
	if cat == "Rims" and not flat then
		local pv = ItemPreview.attach(btn, "Rims", { Rims = item.id })
		if pv then
			return pv -- the real wheel, in 3D
		end
	elseif cat == "Doors" and not flat then
		local pv = ItemPreview.attach(btn, "Doors", { DoorStyle = item.id })
		if pv then
			return pv -- the car with these doors open, in 3D
		end
	end
	if cat == "Doors" then
		-- flat: the doors icon (or a car) on the item's colour
		btn.BackgroundColor3 = col:Lerp(Color3.new(0, 0, 0), 0.65)
		local ic = drawIcon("doors", btn, math.floor(ch * 0.62), C.white, "car")
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		if #ic:GetChildren() == 0 then
			ic:Destroy()
			UIKit.carIcon(btn, math.floor(ch * 0.62), C.white)
		end
		return
	end
	if cat == "Rims" then
		Garage.drawWheel(btn, math.floor(ch * 0.66), col, item.glow)
	elseif cat == "Underglow" then
		if item.id == "None" then
			UIKit.cross(btn, math.floor(ch * 0.3), 2, C.dim)
			return
		end
		-- a car-ish dark body with light spilling on the ground under it
		local glow = frame(btn, { BackgroundTransparency = 0, BackgroundColor3 = if animated then C.white else col, Size = UDim2.new(0.86, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86) })
		corner(glow, "full")
		new("UIGradient", {
			Color = if animated then RAINBOW else nil,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.05), NumberSequenceKeypoint.new(1, 1) }),
		}, glow)
		local body = frame(btn, { BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(16, 17, 19), Size = UDim2.new(0.62, 0, 0.18, 0), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.6) })
		corner(body, 4)
	elseif cat == "Trail" then
		if item.id == "None" then
			UIKit.cross(btn, math.floor(ch * 0.3), 2, C.dim)
			return
		end
		for i, yk in { 0.3, 0.52 } do
			local streak = frame(btn, { BackgroundTransparency = 0, BackgroundColor3 = if animated then C.white else col, Size = UDim2.new(0.78, 0, 0, if P then 5 else 7), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.08, yk) })
			corner(streak, "full")
			new("UIGradient", {
				Color = if animated then RAINBOW else nil,
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, if i == 1 then 0 else 0.2) }),
			}, streak)
		end
	end
end

---------------------------------------------------------------------------------------------
-- Detail card (left)
---------------------------------------------------------------------------------------------
-- Opens the detail card: smoked glass, rarity stripe, name. Returns (card, y, inner width).
-- vis: what the item looks like in game, at the top of the card (ItemVisual spec, or
-- { icon = key, color = Color3 } for things with no 3D look). tag: a pass's tag word, top-right
-- beside the name (Garage.tagLabel).
function Garage:detailCard(title: string, rarity: Color3?, h: number, desc: string?, vis: any?, tag: string?): (any, number, number)
	local P = self.P
	local vh = 0
	if P then
		local maxH = self.SH - self.contentY - (self.itemsH or self.stripH) - self.pd - 10
		if vis then
			-- phones: whatever room the card has left, up to 96 px (none below 52)
			vh = math.clamp(maxH - h - 8, 0, 96)
			if vh < 52 then
				vh = 0
			end
			h += if vh > 0 then vh + 8 else 0
		end
		h = math.min(h, maxH)
	else
		if vis then
			vh = math.clamp(math.floor(self.contentH * 0.36), 120, 240)
		end
		-- PC: the card runs the full height beside the options panel; the action sits at its foot
		h = self.contentH
	end
	self.cardH = h
	self.detail.Size = UDim2.fromOffset(self.colW, h)
	local card = frame(self.detail, { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundTransparency = if self.ui.shopOverlay then 0.04 else 0.18, BackgroundColor3 = Color3.fromRGB(10, 13, 19) })
	corner(card, 10)
	stroke(card, MP.silver, 1, 0.55)
	local ip = if P then 12 else 18
	if rarity then
		local stripe = frame(card, { BackgroundTransparency = 0, BackgroundColor3 = rarity, Size = UDim2.new(0, 3, 0, if P then 18 else 24), Position = UDim2.fromOffset(ip, ip) })
		corner(stripe, 2)
		Garage.rarityPaint(stripe, rarity)
	end
	local tagW = 0
	if tag then
		local ts = if P then 15 else 22
		Garage.tagLabel(card, tag, ts, rarity, {
			Name = "PassTag", AutomaticSize = X, Size = UDim2.fromOffset(0, if P then 18 else 24), AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -ip, 0, ip), TextXAlignment = UIKit.RIGHT,
		})
		tagW = TextService:GetTextSize(tag, ts, Enum.Font.GothamBlack, Vector2.new(1000, 100)).X + 10
	end
	local tl = label(card, string.upper(title), if P then 15 else 20, F.display, MP.white, {
		Size = UDim2.new(1, -ip * 2 - 10 - tagW, 0, if P then 18 else 24), Position = UDim2.fromOffset(ip + (if rarity then 10 else 0), ip),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	tl.FontFace = MenuKit.Font
	local y = ip + (if P then 26 else 36)
	if vh > 0 then
		self:itemVisual(card, ip, y, self.colW - ip * 2, vh, vis)
		y += vh + (if P then 8 else 12)
	end
	-- what it is / does (user: "explaining its value"); PC only, phones keep the card compact
	if desc and desc ~= "" and not P then
		local dl = label(card, desc, 13, F.body, MP.silver, {
			Size = UDim2.new(1, -ip * 2, 0, 36), Position = UDim2.fromOffset(ip, y), TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		dl.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
		y += 42
	end
	return card, y, self.colW - ip * 2
end

-- The item as it looks in game: a dark stage with the live 3D view (ItemVisual), or a big icon
-- on a soft glow for things with no 3D look (engines, cash, upgrades).
function Garage:itemVisual(card: Instance, x: number, y: number, w: number, h: number, vis: any)
	local box = frame(card, {
		Name = "Visual", BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(14, 18, 26), ClipsDescendants = true,
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y),
	})
	corner(box, 8)
	stroke(box, MP.silver, 1, 0.8)
	-- a lit floor: lighter toward the bottom
	local floor = frame(box, {
		Name = "Floor", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(70, 82, 104), Size = UDim2.fromScale(1, 0.5),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = 0,
	})
	new("UIGradient", {
		Rotation = -90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
	}, floor)
	if vis.offer then
		-- (VIP keeps its offer art here: the plate close-up lives on the showcase; the card's 2D plate
		-- overlay sat badly off the angled 3D plate, user 2026-10-25 "the vip plate is soo off in the left side view")
		-- the Starter Pack / a perk pass (economy v2): its art or drawn stand-in
		local side = math.floor(h * 0.96)
		local holder = frame(box, { Name = "Offer", Size = UDim2.fromOffset(side, side), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		Garage.drawOffer(holder, vis.offer, side, self.P)
		return
	end
	if vis.image then
		-- a cash pack's own art (ProgressConfig.Products[key].icon)
		local side = math.floor(h * 0.96)
		new("ImageLabel", {
			Name = "Art", Image = vis.image, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(side, side),
		}, box)
		return
	end
	if vis.icon then
		local glow = frame(box, {
			Name = "Glow", BackgroundTransparency = 0.78, BackgroundColor3 = vis.color or MP.blue, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(math.floor(h * 1.5), math.floor(h * 0.9)),
		})
		corner(glow, "full")
		local ic = drawIcon(vis.icon, box, math.floor(h * 0.74), MP.white, vis.fallback)
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		return
	end
	local ok, res = pcall(ItemVisual.show, box, { cat = vis.cat, item = vis.item, equipped = vis.equipped, set = vis.set, lite = self.P, aspect = w / math.max(1, h) })
	if ok and res and vis.cat == "Paint" then
		local bk = MenuKit.bucket(box, math.floor(h * 0.34), UIKit.colorOf(vis.item.color), vis.item.anim == "cycle" or vis.item.anim == "rainbow", vis.item.galaxy)
		if bk then
			bk.AnchorPoint, bk.Position, bk.ZIndex = Vector2.new(1, 0), UDim2.new(1, -6, 0, 6), 5
		end
	end
	if not ok or not res then
		if not ok then
			warn("[Garage] item visual:", res)
		end
		-- no 3D look: the card art, big
		local side = math.floor(h * 0.86)
		local holder = frame(box, { Size = UDim2.fromOffset(side, side), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		corner(holder, 8)
		pcall(Garage.drawCard, holder, vis.cat, vis.item, side, self.P, true)
	end
end

-- One line on what an item does and how it is had.
local SLOT_TEXT = {
	Engine = "More top speed and faster acceleration.", Wing = "Rear wing: more grip in corners.",
	Paint = "Body colour.", Rims = "Wheel rims.", Doors = "Door style: how the doors open.", Tint = "Window tint.",
	Underglow = "Light under the car.", BoostColor = "Colour of your jets when you boost and fly.",
	Trail = "Light trail behind the car.", Interior = "Cabin colour.",
}
function Garage:describe(cat: string, item: any): string
	local how = if item.default then "Free"
		elseif item.cost and item.robux then "Cash or Robux"
		elseif item.cost then "Cash"
		elseif item.robux or item.pass then "Robux"
		elseif item.career then "Finish the career"
		else "Crates only"
	return (SLOT_TEXT[cat] or "") .. "  " .. string.upper(item.rarity or "Common") .. " · " .. how
end

-- Stat bars: LABEL  [====|++  ]  now -> next (next in police blue). Bars are value / best value.
function Garage:statBars(card: Instance, x: number, y: number, w: number, stats: any, cur: any, nxt: any?, best: any): number
	local P = self.P
	local lh = if P then 26 else 34
	for _, st in stats do
		local key = st[2]
		local row = frame(card, { Size = UDim2.fromOffset(w, lh), Position = UDim2.fromOffset(x, y) })
		local l = label(row, st[1], if P then 9 else 11, F.label, MP.silver, { Size = UDim2.new(0, if P then 38 else 48, 0, 14) })
		l.FontFace = LABEL_FACE
		local valueText = self:statText(cur[key], st[3])
		local changed = nxt ~= nil and nxt[key] ~= cur[key]
		if changed then
			valueText = valueText .. "  >  " .. self:statText((nxt :: any)[key], st[3])
		end
		local v = label(row, valueText, if P then 10 else 13, F.label, if changed then MP.blue else MP.white, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(1, -(if P then 40 else 50), 0, 14),
			TextXAlignment = UIKit.RIGHT,
		})
		v.FontFace = NUM_FACE
		local track = frame(row, {
			BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(30, 35, 44), Size = UDim2.new(1, 0, 0, if P then 5 else 6),
			Position = UDim2.fromOffset(0, if P then 17 else 21),
		})
		corner(track, "full")
		local top = math.max(1e-6, num(best[key]))
		local a = math.clamp(num(cur[key]) / top, 0, 1)
		local b = if changed then math.clamp(num((nxt :: any)[key]) / top, 0, 1) else a
		if b > a then
			local gain = frame(track, { BackgroundTransparency = 0, BackgroundColor3 = MP.blue, Size = UDim2.fromScale(b, 1) })
			corner(gain, "full")
		end
		local now = frame(track, { BackgroundTransparency = 0, BackgroundColor3 = if b < a then MP.red else MP.white, Size = UDim2.fromScale(math.max(a, 0.02), 1) })
		corner(now, "full")
		y += lh + (if P then 2 else 4)
	end
	return y
end

-- The best each stat can be (max levels + the best engine and wing): the bars' full length.
function Garage:bestStats(): any
	local Config = self.Config
	local maxLevels = {}
	for id, prices in Config.UpgradePrices do
		maxLevels[id] = #prices
	end
	local engines, wings = Config.Cosmetics.Engine, Config.Cosmetics.Wing
	-- (+ every pass's MPH: the most a car can have)
	local allPasses = {}
	for key in ProgressConfig.Passes do
		allPasses[key] = true
	end
	return Config.stats(maxLevels, { Engine = engines[#engines].id, Wing = wings[#wings].id }, ProgressConfig.passMph(allPasses))
end

-- The one big action at the bottom of the detail card.
function Garage:actionButton(card: Instance, y: number, o: any): any
	local P = self.P
	local ip = if P then 12 else 18
	local ah = self.ui:_t(if P then 44 else 56)
	local w = self.colW - ip * 2
	if self.cardH then
		if not P then
			y = self.cardH - ip - ah -- PC: always at the foot of the full-height card
		else
			-- phones: never below the card's own bottom (the card is capped to the screen)
			y = math.min(y, self.cardH - ip - ah)
		end
	end
	local b = self:mkButton(card, {
		name = o.name or "Action", kind = o.kind or "primary", text = o.text, textSize = o.textSize or (if P then 15 else 19),
		align = "center", size = UDim2.fromOffset(o.w or w, ah), pos = UDim2.fromOffset(o.x or ip, y),
		drawIcon = o.drawIcon, textColor = o.textColor, onActivate = o.onActivate,
	})
	if o.sfx then
		b:SetAttribute("Sfx", o.sfx)
	end
	if o.robuxKey then
		-- the live Robux price ("" = just the icon until it arrives)
		local l = b:FindFirstChild("Label", true)
		Garage.bindRobux(if l and l:IsA("TextLabel") then l else nil, o.robuxKey)
	end
	-- console glyph: A on the big action (shown only with a gamepad)
	if o.onActivate then
		self.ui:_glyphSlot(b, "confirm", if P then 16 else 20, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), ZIndex = 3 })
	end
	return b, ah
end

---------------------------------------------------------------------------------------------
-- UPGRADES
---------------------------------------------------------------------------------------------
function Garage:renderUpgrades(): any
	local ui, P, Config = self.ui, self.P, self.Config
	local profile = ui.profile
	local cash = num(profile.cash)
	local levels = if type(profile.levels) == "table" then profile.levels else {}
	local current = Config.stats(levels, profile.equipped, passMph(profile))
	local first
	local ups = upgradesFor() -- (COPS RP: + ARREST SPEED for cops)
	for _, up in ups do
		local maxLevel = upMax(up, Config)
		local level = upLevel(up, profile, levels, maxLevel)
		local btn = self:card("Card_" .. up.id, function()
			self.upSel = up.id
			self:renderBody(true)
		end)
		local ic = drawIcon(up.icon, btn, math.floor(self.stripH * 0.42), MP.white)
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.38)
		-- level pips along the bottom
		local pips = frame(btn, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(1, -20, 0, if P then 5 else 6) })
		list(pips, "x", 3, Enum.HorizontalAlignment.Center)
		local pw = math.floor((self.stripH - 20 - 3 * (maxLevel - 1)) / maxLevel)
		for i = 1, maxLevel do
			local pip = frame(pips, { BackgroundTransparency = if i <= level then 0 else 0.7, BackgroundColor3 = if i <= level then MP.blue else MP.silver, Size = UDim2.fromOffset(pw, if P then 5 else 6), LayoutOrder = i })
			corner(pip, 2)
			pip:SetAttribute("Fixed", true)
		end
		btn:SetAttribute("Pick", up.id == self.upSel)
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)

	-- detail: the selected upgrade
	local up = UPGRADES[1]
	for _, u in ups do
		if u.id == self.upSel then
			up = u
		end
	end
	local maxLevel = upMax(up, Config)
	local level = upLevel(up, profile, levels, maxLevel)
	local nextLevels = table.clone(levels)
	nextLevels[up.id] = math.min(maxLevel, level + 1)
	local nextStats = Config.stats(nextLevels, profile.equipped, passMph(profile))
	local best = self:bestStats()
	local maxed = level >= maxLevel
	local price = if up.cop then CopsCfg.Upgrade.Arrest.Prices[level + 1] else Config.UpgradePrices[up.id][level + 1]
	local desc = Config.UpgradeDescriptions and Config.UpgradeDescriptions[up.id] or nil
	if up.cop then
		-- COPS RP: ARREST SPEED's own stat, the arrest bar's speed (x1.0 at level 0)
		current = { arrest = CopsCfg.arrestMult(level) }
		nextStats = { arrest = CopsCfg.arrestMult(math.min(maxLevel, level + 1)) }
		best = { arrest = CopsCfg.arrestMult(maxLevel) }
		desc = "Arrest thieves faster"
	end
	local lh = if P then 28 else 38
	-- the action's real height (touch screens enlarge buttons: ui:_t), or it spills out of the card
	local h = (if P then 38 else 54) + #up.stats * lh + ui:_t(if P then 44 else 56) + (if P then 22 else 34)
	local card, y, w = self:detailCard(up.label, nil, h, desc, { icon = up.icon, fallback = "wrench", color = MP.blue })
	local ip = if P then 12 else 18
	-- level pips beside the title
	local lv = label(card, level .. "/" .. maxLevel, if P then 11 else 14, F.label, MP.blue, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -ip, 0, ip), Size = UDim2.fromOffset(60, if P then 18 else 24), TextXAlignment = UIKit.RIGHT,
	})
	lv.FontFace = NUM_FACE
	y = self:statBars(card, ip, y, w, up.stats, current, if maxed then nil else nextStats, best)
	local afford = price ~= nil and cash >= price
	if maxed then
		self:actionButton(card, y + 4, { name = "Upgrade_" .. up.id, kind = "secondary", text = "MAX", textColor = MP.silver })
		self.action = nil
	else
		self.action = self:actionButton(card, y + 4, {
			name = "Upgrade_" .. up.id, kind = if afford then "primary" else "secondary", text = UIKit.commas(price),
			textColor = if afford then nil else MP.silver, sfx = if afford then nil else "error",
			drawIcon = function(parent, size, color)
				return drawIcon("cash", parent, math.floor(size * 1.15), MP.white)
			end,
			onActivate = function()
				local have = num(ui.profile.cash)
				if price and have < price and Garage.offerCash(price - have, nil) then
					return
				end
				if up.cop then
					pcall(ui.Net.send, "CopUpgrade", "Arrest") -- COPS RP: the cop-only upgrade (CopsService)
					return
				end
				-- Upgrades carry no id; false keeps the argument count NetDefs expects.
				pcall(ui.Net.send, "Buy", up.id, false)
			end,
		})
	end
	self:linkCards()
	return self.selectedCard or first
end

-- Card grid navigation: PC = 3 per row in the side panel; phones = one row.
function Garage:layoutItems(_n: number)
	self.perRow = if self.P then math.huge else 3
end

function Garage:linkCards()
	UIKit.linkH(self.cardList)
	local per = self.perRow or math.huge
	for i, c in self.cardList do
		c.NextSelectionDown = if per < math.huge then self.cardList[i + per] else nil
	end
end

-- Up from a card: the card above it in the grid, else the action button (else the tab).
function Garage:linkCardsUp(fallback: any)
	local per = self.perRow or math.huge
	for i, c in self.cardList do
		c.NextSelectionUp = (if per < math.huge and i > per then self.cardList[i - per] else nil) or fallback
	end
end

---------------------------------------------------------------------------------------------
-- ENGINE / WING / cosmetics: cards + detail
---------------------------------------------------------------------------------------------
function Garage:renderItems(tab: any): any
	local ui, P, Config = self.ui, self.P, self.Config
	local cat = tab.category
	local catalog = Config.Cosmetics[cat] or {}
	local profile = ui.profile
	local equipped = self:equippedId(cat)
	if not self.sel[cat] or not Config.findCosmetic(cat, self.sel[cat]) then
		self.sel[cat] = equipped
	end
	local ch = self.stripH
	local first
	for _, item in catalog do
		local btn = self:card("Swatch_" .. item.id, function()
			self:pick(cat, item.id)
			if not item.cost and not isOwned(ui.profile, cat, item) then
				-- Robux-only and locked: straight to the purchase (a game pass item: its pass)
				if item.pass then
					Garage.promptPass(item.pass)
				elseif item.robux then
					Garage.promptProduct(item.robux)
				end
			end
		end)
		if cat == "Engine" then
			local CA = cardArt()
			if CA and CA.has("Engine", item) then
				CA.draw(btn, "Engine", item, ch) -- the chrome engine, its lights in the tier colour
			else
				local ic = drawIcon("engine", btn, math.floor(ch * 0.5), Garage.rarityColor(item))
				ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42)
			end
		elseif cat == "Wing" then
			if item.shape then
				local equippedPaint = type(profile.equipped) == "table" and profile.equipped.Paint or nil
				local pv = ItemPreview.attach(btn, "Wing", { WingFinish = item.id, Paint = equippedPaint })
				if pv then
					btn.MouseEnter:Connect(function()
						pv.setActive(true)
					end)
					btn.MouseLeave:Connect(function()
						pv.setActive(false)
					end)
				end
			else
				UIKit.cross(btn, math.floor(ch * 0.3), 2, C.dim)
			end
		else
			Garage.drawCard(btn, cat, item, ch, P)
		end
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
		btn:SetAttribute("Pick", item.id == self.sel[cat])
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)
	self:renderDetail(tab)
	self:linkCards()
	return self.selectedCard or first
end

-- The in-game shop's turning car: your look + the selected item (rebuilt only when that changes).
function Garage:refreshShowcase()
	local host = self.showcase
	if not host or not host.Parent then
		return
	end
	local Config = self.Config
	local tab = self:tabDef(self.tab)
	local cat, item
	local setLook: { [string]: string }? = nil
	if tab and (tab.kind == "tiers" or tab.kind == "grid") then
		cat = tab.category
		item = Config.findCosmetic(cat, self.sel[cat])
	elseif tab and tab.kind == "robuxgrid" and self.sel.Robux then
		local p = ProgressConfig.Products[self.sel.Robux]
		if p and p.item then
			cat = p.item[1]
			item = Config.findCosmetic(p.item[1], p.item[2])
		elseif p and p.bundle and type(p.bundle.item) == "table" then
			-- the Starter Pack: your car in its paint
			cat = p.bundle.item[1]
			item = Config.findCosmetic(p.bundle.item[1], p.bundle.item[2])
		elseif ProgressConfig.Passes and ProgressConfig.Passes[self.sel.Robux] then
			-- a game pass: your car wearing its whole set
			local items = passItems(self.sel.Robux)
			if items[1] then
				cat, item = items[1].slot, items[1].item
				setLook = {}
				for _, e in items do
					(setLook :: any)[e.slot] = e.item.id
				end
			end
		end
	end
	local equipped = type(self.ui.profile.equipped) == "table" and self.ui.profile.equipped or {}
	if setLook then
		equipped = table.clone(equipped)
		for slot, id in setLook do
			equipped[slot] = id
		end
	end
	local parts = {}
	for k, v in equipped do
		table.insert(parts, tostring(k) .. "=" .. tostring(v))
	end
	table.sort(parts)
	local sig = tostring(cat) .. ":" .. tostring(item and item.id) .. "|" .. table.concat(parts, ",")
	if sig == self.showcaseSig then
		return
	end
	self.showcaseSig = sig
	for _, c in host:GetChildren() do
		c:Destroy()
	end
	-- a smoked-glass stage like the other panels, so the car reads as part of the shop, not the world
	local box = frame(host, {
		Name = "Stage", Size = UDim2.fromScale(1, 1), ClipsDescendants = true,
		BackgroundTransparency = 0.12, BackgroundColor3 = Color3.fromRGB(10, 13, 19),
	})
	corner(box, 10)
	stroke(box, MP.silver, 1, 0.55)
	local glow = frame(box, {
		Name = "Floor", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(60, 74, 98), Size = UDim2.fromScale(1, 0.55),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), ZIndex = 0,
	})
	new("UIGradient", { Rotation = -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }) }, glow)
	local ok, res = pcall(ItemVisual.show, box, {
		cat = cat, item = item, equipped = equipped, whole = true, set = setLook ~= nil, aspect = self.showcaseW / math.max(1, self.showcaseH),
	})
	if not ok then
		warn("[Garage] showcase:", res)
	end
end

-- The engine a pick shows: an Engine card, an engine product (Engine_Hyper ...) or a pass set that brings
-- one (the Roadster Aurora).
function Garage:pickEngine(cat: string, id: string): string?
	if cat == "Engine" then
		return id
	elseif cat ~= "Robux" then
		return nil
	elseif ProgressConfig.Passes and ProgressConfig.Passes[id] then
		for _, e in passItems(id) do
			if e.slot == "Engine" then
				return e.item.id
			end
		end
		return nil
	end
	local p = ProgressConfig.Products[id]
	return if p and type(p.item) == "table" and p.item[1] == "Engine" then p.item[2] else nil
end

-- A card clicked (or pressed with A: every caller is a card's press).
function Garage:pick(cat: string, id: string)
	self.sel[cat] = id
	-- one rev of the engine it shows (Config.engineSoundInShop: every engine; the host plays it:
	-- PanelHost -> ItemVisual.revEngine, MenuController -> Showroom:revEngine). Only here, so
	-- hovering, opening a tab or equipping stays silent (2026-10-31, user: "Play the sound just once when
	-- clicking on card not equipping it when selected in game")
	local engine = self:pickEngine(cat, id)
	if engine and self.Config.engineSoundInShop(engine) then
		self.ui:_emit("engineRev", engine)
	end
	if cat ~= "Robux" then
		self.ui:_emit("preview", cat, id)
	elseif ProgressConfig.Passes and ProgressConfig.Passes[id] then
		-- a game pass: preview its lead item; the third value asks a host that can (PanelHost) to
		-- put the whole set on your car (perk passes have none)
		local lead = passItems(id)[1]
		if lead then
			self.ui:_emit("preview", lead.slot, lead.item.id, id)
		end
	else
		-- a product's item (engines, the Gull-Wing doors: the turntable loops them) or the Starter
		-- Pack's (Signature Red); a cash pack previews nothing (the car shows what you own)
		local p = ProgressConfig.Products[id]
		local it = p and (p.item or (p.bundle and p.bundle.item))
		if type(it) == "table" then
			self.ui:_emit("preview", it[1], it[2])
		else
			self.ui:_emit("preview", nil, nil)
		end
	end
	local prefix = if cat == "Robux" then "Product_" else "Swatch_"
	for _, c in self.cardList do
		c:SetAttribute("Pick", c.Name == prefix .. id)
	end
	self:markSelected()
	for _, c in self.detail:GetChildren() do
		if not c:IsA("UIComponent") then
			c:Destroy()
		end
	end
	if cat == "Robux" then
		self:renderProductDetail(id)
	else
		self:renderDetail(self:tabDef(self.tab))
	end
	self:refreshShowcase()
	-- keep the gamepad links pointing at the new action
	local currentTab = self.tabs[self.tab]
	for _, t in self.tabs do
		t.NextSelectionDown = self.action or self.selectedCard
	end
	for _, a in { self.action, self.actionAlt } do
		a.NextSelectionUp = currentTab
		a.NextSelectionDown = self.selectedCard
	end
	self:linkCardsUp(self.action or currentTab)
end

function Garage:renderDetail(tab: any)
	local ui, P, Config = self.ui, self.P, self.Config
	local cat = tab.category
	local id = self.sel[cat]
	local item = Config.findCosmetic(cat, id)
	self.action, self.actionAlt = nil, nil
	if not item then
		return
	end
	local profile = ui.profile
	local cash = num(profile.cash)
	local owned = isOwned(profile, cat, item)
	local isOn = self:equippedId(cat) == id
	local stats = TIER_STATS[cat]
	local lh = if P then 28 else 38
	local ah = ui:_t(if P then 44 else 56)
	local twoButtons = not owned and item.cost ~= nil and item.robux ~= nil
	local h = (if P then 38 else 54) + (if stats then #stats * lh else 0) + ah + (if P then 22 else 34)
	local vis = if cat == "Engine" then { icon = "engine", color = Garage.rarityColor(item) }
		else { cat = cat, item = item, equipped = profile.equipped }
	local card, y, w = self:detailCard(item.name or id, Garage.rarityColor(item), h, self:describe(cat, item), vis)
	local ip = if P then 12 else 18
	if stats then
		local levels = if type(profile.levels) == "table" then profile.levels else {}
		local equippedT = table.clone(type(profile.equipped) == "table" and profile.equipped or {})
		local current = Config.stats(levels, equippedT, passMph(profile))
		local withItem = table.clone(equippedT)
		withItem[cat] = item.id
		local after = Config.stats(levels, withItem, passMph(profile))
		y = self:statBars(card, ip, y, w, stats, current, if isOn then nil else after, self:bestStats())
	end
	y += 4
	if isOn then
		self:actionButton(card, y, {
			name = "Action", kind = "secondary", text = "EQUIPPED", textColor = MP.cyan,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("check", parent, math.floor(size * 0.8), MP.cyan)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
		}).Active = false
		self.action = nil
		return
	end
	if owned then
		self.action = self:actionButton(card, y, {
			name = "Action", kind = "primary", text = "EQUIP",
			onActivate = function()
				if self:equippedId(cat) ~= item.id then
					pcall(ui.Net.send, "Equip", cat, item.id)
				end
			end,
		})
		return
	end
	-- cash and Robux side by side when an item has both
	local half = math.floor((w - 8) / 2)
	if item.cost then
		local afford = cash >= item.cost
		self.action = self:actionButton(card, y, {
			name = "Buy_" .. item.id, kind = if afford then "primary" else "secondary", text = UIKit.commas(item.cost),
			textColor = if afford then nil else MP.silver, sfx = if afford then nil else "error",
			w = if twoButtons then half else nil, textSize = if twoButtons then (if P then 12 else 15) else nil,
			drawIcon = function(parent, size, color)
				return drawIcon("cash", parent, math.floor(size * 1.15), MP.white)
			end,
			onActivate = function()
				local have = num(ui.profile.cash)
				if have < item.cost and Garage.offerCash(item.cost - have, item.robux) then
					return
				end
				pcall(ui.Net.send, "Buy", cat, item.id)
			end,
		})
	end
	if item.robux then
		local rb = self:actionButton(card, y, {
			w = if twoButtons then half else nil, x = if twoButtons then ip + half + 8 else nil,
			textSize = if twoButtons then (if P then 12 else 15) else nil,
			name = "Robux_" .. item.robux, kind = if item.cost then "secondary" else "primary", text = "", robuxKey = item.robux,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), if item.cost then MP.white else MP.ink)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
			onActivate = function()
				Garage.promptProduct(item.robux)
			end,
		})
		if self.action then
			self.action.NextSelectionRight = rb
			rb.NextSelectionLeft = self.action
			self.actionAlt = rb
		else
			self.action = rb
		end
		return
	end
	if item.pass and not item.cost then
		-- a game pass item (Galaxy Violet / Rose, the ROADSTER AURORA set): the pass's live price
		self.action = self:actionButton(card, y, {
			name = "Pass_" .. item.pass, kind = "primary", text = "", robuxKey = item.pass,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), MP.ink)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
			onActivate = function()
				Garage.promptPass(item.pass)
			end,
		})
		return
	end
	if item.career then
		-- unlocked only by the career's last quest (ProgressConfig.Career): shows how far along you are
		local steps = #ProgressConfig.Career
		self.action = self:actionButton(card, y, {
			name = "Action", kind = "secondary", text = "CAREER " .. math.clamp(num(profile.career) - 1, 0, steps) .. "/" .. steps, textColor = MP.white,
			drawIcon = function(parent, size, color)
				return ShopIcons.draw("lock", parent, math.floor(size * 0.9), MP.white)
			end,
			onActivate = function() end,
		})
		return
	end
	if not item.cost then
		-- crate only: the button takes you to the crates
		self.action = self:actionButton(card, y, {
			name = "Action", kind = "secondary", text = "CRATES", textColor = MP.white,
			drawIcon = function(parent, size, color)
				local h2 = drawIcon("crate", parent, math.floor(size * 1.1), MP.white)
				return h2
			end,
			onActivate = function()
				self:selectTab("Crates")
			end,
		})
	end
end

---------------------------------------------------------------------------------------------
-- ROBUX: product cards + detail, the same format as the other tabs (user: "the robux tab is
-- horribly formatted")
---------------------------------------------------------------------------------------------
-- The art of a Robux offer that has no item to show (economy v2): the Starter Pack and the perk
-- passes. Their uploaded icon (Products.StarterPack.icon / Passes[key].icon) once set, else a
-- drawn stand-in: the pack = Signature Red's paint bucket + a Pro crate, 2x Cash = a gold "x2"
-- over the cash bill, VIP = the gold VIP plate badge. Fills `parent` (a card or a detail box).
function Garage.drawOffer(parent: Instance, key: string, size: number, P: boolean)
	local def: any = (ProgressConfig.Passes and ProgressConfig.Passes[key]) or ProgressConfig.Products[key]
	if not def then
		return
	end
	local gold = UIKit.colorOf(ProgressConfig.Rarity.Legendary.color)
	if type(def.icon) == "string" and def.icon ~= "" then
		local art = new("ImageLabel", {
			Name = "OfferArt", BackgroundTransparency = 1, Image = def.icon, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromScale(0.94, 0.82),
		}, parent)
		art:SetAttribute("Fixed", true)
		return
	end
	if def.bundle then
		local okC, Config = pcall(function()
			return require(UIKit.Shared:WaitForChild("Config") :: ModuleScript) :: any
		end)
		local it = def.bundle.item
		local paint = okC and type(it) == "table" and Config.findCosmetic(it[1], it[2]) or nil
		local bk = MenuKit.bucket(parent, math.floor(size * 0.5), if paint then UIKit.colorOf(paint.color) else C.red, false, nil)
		if bk then
			bk.AnchorPoint, bk.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.33, 0.44)
		end
		local cr = drawIcon("crate", parent, math.floor(size * 0.42), gold)
		cr.AnchorPoint, cr.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.68, 0.46)
		return
	end
	local perk = def.perk or {}
	if perk.quickOpen then
		-- Quick Open (until its art is uploaded): a gold crate with the fast-forward chevrons
		local cr = drawIcon("crate", parent, math.floor(size * 0.46), gold)
		cr.AnchorPoint, cr.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36)
		local ff = ShopIcons.draw("fastForward", parent, math.floor(size * 0.3), MP.cyan)
		ff.AnchorPoint, ff.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.7)
		return
	end
	if perk.plate then
		local badge = frame(parent, {
			Name = "VipBadge", BackgroundTransparency = 0, BackgroundColor3 = gold, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(math.floor(size * 0.62), math.floor(size * 0.36)),
		})
		corner(badge, 8)
		stroke(badge, Color3.fromRGB(40, 42, 47), 2, 0)
		local t = label(badge, "VIP", if P then 18 else 26, F.display, Color3.fromRGB(40, 42, 47), {
			Size = UDim2.fromScale(1, 1), TextXAlignment = UIKit.CENTER,
		})
		t.FontFace = MenuKit.Font
		t:SetAttribute("Fixed", true)
		return
	end
	local cash = drawIcon("cash", parent, math.floor(size * 0.46), MP.blue)
	cash.AnchorPoint, cash.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36)
	local mult = tonumber(perk.cash) or 2
	local t = label(parent, "x" .. (if mult == math.floor(mult) then tostring(mult) else string.format("%.2f", mult)), if P then 20 else 28, F.display, gold, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.new(1, -8, 0, if P then 22 else 30),
		TextXAlignment = UIKit.CENTER,
	})
	t.FontFace = NUM_FACE
	t:SetAttribute("Fixed", true)
end

-- The Starter Pack's time left (clock + "2D 14H"), top-right of a card; kept current.
function Garage:timerChip(parent: Instance): any
	local P = self.P
	local h = if P then 16 else 20
	local chip = frame(parent, {
		Name = "Timer", BackgroundTransparency = 0.1, BackgroundColor3 = Color3.fromRGB(8, 10, 14), AutomaticSize = X,
		Size = UDim2.fromOffset(0, h), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 10),
	})
	corner(chip, "full")
	pad(chip, 5, 6)
	list(chip, "x", 3, Enum.HorizontalAlignment.Center)
	local ic = ShopIcons.draw("clock", chip, h - 6, MP.white)
	ic.LayoutOrder = 1
	local t = label(chip, "", if P then 10 else 12, F.label, MP.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	t.FontFace = NUM_FACE
	t:SetAttribute("Fixed", true)
	local function refresh()
		local left = Garage.starterLeft()
		t.Text = if left then Garage.timeLeft(left) else ""
	end
	refresh()
	task.spawn(function()
		while chip.Parent do
			task.wait(15)
			if chip.Parent then
				refresh()
			end
		end
	end)
	return chip
end

-- The live Robux price pill at a card's foot (5 px up); returns it, so text above can clear it.
function Garage:robuxTag(btn: any, key: string): Frame
	local P = self.P
	local h = if P then 18 else 24
	local tag = frame(btn, {
		Name = "Tag", BackgroundTransparency = 0.12, BackgroundColor3 = Color3.fromRGB(8, 10, 14), AutomaticSize = X,
		Size = UDim2.fromOffset(0, h), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5),
	})
	corner(tag, "full")
	pad(tag, 7, 7)
	list(tag, "x", 4, Enum.HorizontalAlignment.Center)
	local ic = ShopIcons.draw("robux", tag, if P then 12 else 15, MP.white)
	ic.LayoutOrder = 1
	local t = label(tag, "", if P then 10 else 13, F.label, MP.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	t.FontFace = NUM_FACE
	t:SetAttribute("Fixed", true)
	Garage.bindRobux(t, key)
	return tag
end

-- ROBUX tab order (2026-10-23, economy pass): the game passes first (ROADSTER AURORA, then the
-- galaxy paints), then the Developer Products. Crates for Robux live on the CRATES page next to
-- their odds, not here.
function Garage:robuxKeys(): { string }
	local Config = self.Config
	local restricted = Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
	local keys = {}
	-- the Starter Pack on top while this player's offer runs (economy v2)
	if Garage.starterLeft() then
		table.insert(keys, ProgressConfig.StarterPack.product)
	end
	for _, key in ProgressConfig.PassOrder or {} do
		local pass = ProgressConfig.Passes[key]
		if pass and not pass.hidden and (pass.perk ~= nil or #passItems(key) > 0) then -- hidden: sold elsewhere (Quick Open)
			table.insert(keys, key)
		end
	end
	for _, key in ProgressConfig.ProductOrder do
		local p = ProgressConfig.Products[key]
		local item = p.item and Config.findCosmetic(p.item[1], p.item[2])
		if (p.cash ~= nil and restricted) or (p.item and not item) then
			continue -- cash buys crates: no Robux cash where paid random items are restricted
		end
		table.insert(keys, key)
	end
	return keys
end

function Garage:renderRobuxGrid(): any
	local ui, P, Config = self.ui, self.P, self.Config
	local profile = ui.profile
	local ch = self.stripH
	local keys = self:robuxKeys()
	if not self.sel.Robux or not table.find(keys, self.sel.Robux) then
		self.sel.Robux = keys[1]
	end
	local first
	local gold = UIKit.colorOf(ProgressConfig.Rarity.Legendary.color)
	for _, key in keys do
		local starter = ProgressConfig.StarterPack ~= nil and key == ProgressConfig.StarterPack.product
		local perkPass = ProgressConfig.Passes and ProgressConfig.Passes[key]
		if starter or (perkPass and perkPass.perk) then
			-- the Starter Pack (with its time-left chip) and the perk passes (2x Cash, VIP): their own
			-- art once uploaded, else a drawn stand-in
			local btn = self:card("Product_" .. key, function()
				self:pick("Robux", key)
			end)
			Garage.drawOffer(btn, key, ch, P)
			local rb = frame(btn, {
				Name = "Rarity", BackgroundTransparency = 0, BackgroundColor3 = gold, AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
			})
			corner(rb, "full")
			if starter then
				self:timerChip(btn)
			end
			if not starter and ownsPass(profile, key) then
				self:cardBadge(btn, false)
			else
				self:robuxTag(btn, key)
			end
			btn:SetAttribute("Pick", key == self.sel.Robux)
			first = first or btn
			continue
		end
		local pass = ProgressConfig.Passes and ProgressConfig.Passes[key]
		if pass then
			-- a game pass card: ROADSTER AURORA shows its own art, the galaxy paints their bucket
			local items = passItems(key)
			local lead = items[1]
			local btn = self:card("Product_" .. key, function()
				self:pick("Robux", key)
			end)
			if pass.icon and pass.icon ~= "" then
				local art = new("ImageLabel", {
					Name = "PassArt", BackgroundTransparency = 1, Image = pass.icon, ScaleType = Enum.ScaleType.Fit,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromScale(0.94, 0.8),
				}, btn)
				art:SetAttribute("Fixed", true)
			else
				Garage.drawCard(btn, lead.slot, lead.item, ch, P)
			end
			local rb = frame(btn, {
				Name = "Rarity", BackgroundTransparency = 0, BackgroundColor3 = Garage.rarityColor(lead.item), AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
			})
			corner(rb, "full")
			Garage.rarityPaint(rb, lead.item)
			if ownsPass(profile, key) then
				self:cardBadge(btn, false)
			else
				self:robuxTag(btn, key)
				if key == "Premium" then
					Garage.trialChip(btn, P)
				end
			end
			-- the pack comes with its own engine (the Aurora): an engine badge top-left, in the engine's colour
			local engineItem = passEngine(key)
			if engineItem then
				local ds = if P then 18 else 24
				local try = btn:FindFirstChild("TrialTry") :: GuiObject?
				local badge = frame(btn, {
					Name = "EngineBadge", BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(8, 10, 14),
					Size = UDim2.fromOffset(ds, ds), Position = UDim2.fromOffset(5, if try then (if P then 34 else 42) else 9),
				})
				corner(badge, "full")
				new("UIStroke", { Color = UIKit.colorOf(engineItem.color), Thickness = 1, Transparency = 0.35 }, badge)
				local ic = drawIcon("engine", badge, math.floor(ds * 0.66), UIKit.colorOf(engineItem.color))
				ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			end
			-- the pass's tag (ProgressConfig.Passes `tag`, the Roadster Aurora's "OP!") in the top-right corner;
			-- the owned check moves in beside it (user: "make OP! top right")
			if pass.tag then
				local ds = if P then 18 else 24
				local tr = frame(btn, {
					Name = "TopRight", AutomaticSize = X, Size = UDim2.fromOffset(0, ds), AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -6, 0, 9), ZIndex = 5,
				})
				list(tr, "x", 4, Enum.HorizontalAlignment.Right)
				local badge = btn:FindFirstChild("Owned")
				if badge then
					badge.LayoutOrder = 1
					badge.Parent = tr
				end
				Garage.tagLabel(tr, pass.tag, if P then 15 else 19, lead.item, {
					Name = "PassTag", AutomaticSize = X, Size = UDim2.fromOffset(0, ds), LayoutOrder = 2, ZIndex = 5,
				})
			end
			btn:SetAttribute("Pick", key == self.sel.Robux)
			first = first or btn
			continue
		end
		local p = ProgressConfig.Products[key]
		local item = p.item and Config.findCosmetic(p.item[1], p.item[2])
		local btn = self:card("Product_" .. key, function()
			self:pick("Robux", key)
		end)
		if item then
			local slot = p.item[1]
			local pv
			if slot == "Wing" then
				pv = ItemPreview.attach(btn, "Wing", { WingFinish = item.id, Paint = type(profile.equipped) == "table" and profile.equipped.Paint or nil })
			elseif slot == "Doors" then
				pv = ItemPreview.attach(btn, "Doors", { DoorStyle = item.id })
			end
			if not pv then
				local CA = cardArt()
				if CA and CA.has(slot, item) then
					CA.draw(btn, slot, item, ch)
				else
					local ic = drawIcon("engine", btn, math.floor(ch * 0.5), Garage.rarityColor(item))
					ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42)
				end
			end
			local rb = frame(btn, {
				Name = "Rarity", BackgroundTransparency = 0, BackgroundColor3 = Garage.rarityColor(item), AnchorPoint = Vector2.new(0.5, 0),
				Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
			})
			corner(rb, "full")
			Garage.rarityPaint(rb, item)
			if isOwned(profile, slot, item) then
				self:cardBadge(btn, false)
			else
				self:robuxTag(btn, key)
			end
		else
			if p.icon then
				-- the pack's own art (2026-10-27)
				local s = math.floor(ch * 0.58)
				new("ImageLabel", {
					Name = "Art", Image = p.icon, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit,
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(s, s),
				}, btn)
			else
				local ic = drawIcon("cash", btn, math.floor(ch * 0.46), MP.blue)
				ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.36)
			end
			-- the amount sits 2 px above the Robux pill (2026-10-28, user: "robux backdrops and robux
			-- text for cash robux purchase cards in shop they are covering the , in the number": at
			-- 0.66 of the card its box ran 4 px into the pill on PC, under the comma's tail)
			local tag = self:robuxTag(btn, key)
			local amt = label(btn, UIKit.commas(p.cash), if P then 11 else 14, F.label, MP.blue, {
				AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(5 + tag.Size.Y.Offset + 2)),
				Size = UDim2.new(1, -8, 0, if P then 14 else 18), TextXAlignment = UIKit.CENTER,
				TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.55, -- (over the art's foot)
			})
			amt.FontFace = NUM_FACE
			amt:SetAttribute("Fixed", true)
		end
		btn:SetAttribute("Pick", key == self.sel.Robux)
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)
	if self.sel.Robux then
		self:renderProductDetail(self.sel.Robux)
	end
	self:linkCards()
	return self.selectedCard or first
end

-- A game pass's detail (ROBUX tab): your car wearing the whole set, a row of the items it grants
-- (no words), and one action: the pass's live Robux price, or EQUIP SET / EQUIPPED once owned.
function Garage:renderPassDetail(key: string)
	local ui, P = self.ui, self.P
	self.action, self.actionAlt = nil, nil
	local pass = ProgressConfig.Passes and ProgressConfig.Passes[key]
	local items = passItems(key)
	if pass and pass.perk and #items == 0 then
		self:renderPerkDetail(key)
		return
	end
	if not pass or #items == 0 then
		return
	end
	local profile = ui.profile
	local lead = items[1]
	local owned = ownsPass(profile, key)
	local look = table.clone(type(profile.equipped) == "table" and profile.equipped or {})
	local allOn = true
	for _, e in items do
		look[e.slot] = e.item.id
		if self:equippedId(e.slot) ~= e.item.id then
			allOn = false
		end
	end
	local set = #items > 1
	local cell = if P then 30 else 40
	local ah = ui:_t(if P then 44 else 56)
	local h = (if P then 38 else 54) + (if set then cell + 8 else 0) + ah + (if P then 22 else 34)
	-- the pack's own engine first (the Aurora's: "ENGINE +10 MPH"); its swatch is in the row below too
	local engineItem, engineGain = passEngine(key)
	local card, y, w = self:detailCard(string.upper(pass.name), Garage.rarityColor(lead.item), h,
		(if engineItem then "ENGINE " .. (if engineGain > 0 then "+" .. engineGain .. " MPH  " else " ") else "")
			.. (if set then "SET  " .. string.upper(lead.item.rarity or "Common") .. " · Robux" else self:describe(lead.slot, lead.item)),
		{ cat = lead.slot, item = lead.item, equipped = look, set = set }, pass.tag)
	local ip = if P then 12 else 18
	if set then
		-- one small swatch per item the pass grants: the pack's engine first (2026-10-28), every swatch in one
		-- row that fits the card (8 for the Aurora: 40 units each overflowed and hid the engine)
		local shown = {}
		for _, e in items do
			if e.slot == "Engine" then
				table.insert(shown, e)
			end
		end
		for _, e in items do
			if e.slot ~= "Engine" then
				table.insert(shown, e)
			end
		end
		cell = math.max(18, math.min(cell, math.floor((w - (#shown - 1) * 6) / #shown)))
		local row = frame(card, { Name = "SetItems", Size = UDim2.fromOffset(w, cell), Position = UDim2.fromOffset(ip, y) })
		list(row, "x", 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		for i, e in shown do
			local sw = frame(row, {
				Name = "Item_" .. e.slot, Size = UDim2.fromOffset(cell, cell), BackgroundTransparency = 0.2,
				BackgroundColor3 = Color3.fromRGB(22, 26, 33), LayoutOrder = i, ClipsDescendants = true,
			})
			corner(sw, 6)
			pcall(Garage.drawCard, sw, e.slot, e.item, cell, P, true, true)
		end
		y += cell + 8
	end
	y += 4
	if owned then
		if allOn then
			self:actionButton(card, y, {
				name = "Owned", kind = "secondary", text = "EQUIPPED", textColor = MP.cyan,
				drawIcon = function(parent, size, color)
					local h2 = ShopIcons.draw("check", parent, math.floor(size * 0.8), MP.cyan)
					h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
					return h2
				end,
			}).Active = false
		else
			self.action = self:actionButton(card, y, {
				name = "EquipSet_" .. key, kind = "primary", text = "EQUIP",
				onActivate = function()
					pcall(ui.Net.send, "EquipSet", key)
				end,
			})
		end
		return
	end
	self.action = self:actionButton(card, y, {
		name = "Pass_" .. key, kind = "primary", text = "", robuxKey = key,
		drawIcon = function(parent, size, color)
			local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), MP.ink)
			h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
			return h2
		end,
		onActivate = function()
			Garage.promptPass(key)
		end,
	})
end

-- A perk pass's detail (2x Cash, VIP; economy v2): its art, what it does in numbers, the Robux
-- button or OWNED.
function Garage:renderPerkDetail(key: string)
	local ui, P = self.ui, self.P
	local pass = ProgressConfig.Passes[key]
	local perk = pass.perk or {}
	local gold = UIKit.colorOf(ProgressConfig.Rarity.Legendary.color)
	local mult = tonumber(perk.cash) or 1
	local what = "x" .. string.format("%g", mult) .. " CASH"
	if perk.plate then
		what ..= " + VIP PLATE"
	end
	if type(perk.gift) == "number" and perk.gift > 0 then
		what = "$" .. UIKit.commas(perk.gift) .. " + " .. what -- VIP's one-time cash gift
	end
	if perk.quickOpen and not perk.cash then
		what = "INSTANT CRATES" -- Quick Open: no cash multiplier
	end
	local ah = ui:_t(if P then 44 else 56)
	local h = (if P then 38 else 54) + ah + (if P then 22 else 34)
	local card, y = self:detailCard(string.upper(pass.name), gold, h, what .. " · Robux", { offer = key })
	y += 4
	if ownsPass(ui.profile, key) then
		self:actionButton(card, y, {
			name = "Owned", kind = "secondary", text = "OWNED", textColor = MP.cyan,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("check", parent, math.floor(size * 0.8), MP.cyan)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
		}).Active = false
		return
	end
	self.action = self:actionButton(card, y, {
		name = "Pass_" .. key, kind = "primary", text = "", robuxKey = key,
		drawIcon = function(parent, size, color)
			local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), MP.ink)
			h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
			return h2
		end,
		onActivate = function()
			Garage.promptPass(key)
		end,
	})
end

-- The Starter Pack's detail (economy v2): its art, the time left, the three things in it (cash,
-- the Pro crate, Signature Red), and the Robux button (the server re-checks and prompts it).
function Garage:renderStarterDetail(key: string)
	local ui, P, Config = self.ui, self.P, self.Config
	local p = ProgressConfig.Products[key]
	local b = p.bundle or {}
	local gold = UIKit.colorOf(ProgressConfig.Rarity.Legendary.color)
	local left = Garage.starterLeft()
	local cell = if P then 30 else 40
	local ah = ui:_t(if P then 44 else 56)
	local h = (if P then 38 else 54) + cell + 8 + ah + (if P then 22 else 34)
	local card, y, w = self:detailCard("STARTER PACK", gold, h, if left then Garage.timeLeft(left) else nil, { offer = key })
	local ip = if P then 12 else 18
	-- what is in it, no words: cash + amount, the crate, the paint
	local row = frame(card, { Name = "PackItems", Size = UDim2.fromOffset(w, cell), Position = UDim2.fromOffset(ip, y) })
	list(row, "x", 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local cashCell = frame(row, { Name = "Cash", AutomaticSize = X, Size = UDim2.fromOffset(0, cell), LayoutOrder = 1 })
	list(cashCell, "x", 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local cic = drawIcon("cash", cashCell, math.floor(cell * 0.7), MP.blue)
	cic.LayoutOrder = 1
	local amt = label(cashCell, UIKit.commas(b.cash or 0), if P then 12 else 15, F.label, MP.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	amt.FontFace = NUM_FACE
	if type(b.crate) == "string" then
		local crateCell = frame(row, { Name = "Crate", Size = UDim2.fromOffset(cell, cell), LayoutOrder = 2 })
		local cc = ProgressConfig.Crates[b.crate]
		ShopIcons.draw("crate_" .. string.lower(b.crate), crateCell, math.floor(cell * 0.9), if cc then UIKit.colorOf(cc.color) else gold)
	end
	local it = b.item and Config.findCosmetic(b.item[1], b.item[2])
	if it then
		local itemCell = frame(row, { Name = "Item", Size = UDim2.fromOffset(cell, cell), LayoutOrder = 3, BackgroundTransparency = 0.2, BackgroundColor3 = Color3.fromRGB(22, 26, 33), ClipsDescendants = true })
		corner(itemCell, 6)
		pcall(Garage.drawCard, itemCell, b.item[1], it, cell, P, true, true)
	end
	y += cell + 12
	self.action = self:actionButton(card, y, {
		name = "Robux_" .. key, kind = "primary", text = "", robuxKey = key,
		drawIcon = function(parent, size, color)
			local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), MP.ink)
			h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
			return h2
		end,
		onActivate = function()
			pcall(ui.Net.send, "BuyStarterPack")
		end,
	})
end

function Garage:renderProductDetail(key: string)
	local ui, P, Config = self.ui, self.P, self.Config
	self.action, self.actionAlt = nil, nil
	if ProgressConfig.Passes and ProgressConfig.Passes[key] then
		self:renderPassDetail(key)
		return
	end
	if ProgressConfig.StarterPack and key == ProgressConfig.StarterPack.product then
		self:renderStarterDetail(key)
		return
	end
	local p = ProgressConfig.Products[key]
	if not p then
		return
	end
	local profile = ui.profile
	local item = p.item and Config.findCosmetic(p.item[1], p.item[2])
	local slot = p.item and p.item[1]
	local stats = slot and TIER_STATS[slot]
	local owned = item ~= nil and isOwned(profile, slot, item)
	local lh = if P then 28 else 38
	local ah = ui:_t(if P then 44 else 56)
	local h = (if P then 38 else 54) + (if stats then #stats * lh else 0) + ah + (if P then 22 else 34)
	local card, y, w = self:detailCard(if item then item.name else (UIKit.commas(p.cash) .. " CASH"), if item then Garage.rarityColor(item) else MP.blue, h,
		if item then self:describe(slot, item) else "Adds " .. UIKit.commas(p.cash) .. " to your cash right away.",
		if not item then (if p.icon then { image = p.icon } else { icon = "cash", color = MP.blue })
			elseif slot == "Engine" then { icon = "engine", color = Garage.rarityColor(item) }
			else { cat = slot, item = item, equipped = profile.equipped })
	local ip = if P then 12 else 18
	if stats and item then
		local levels = if type(profile.levels) == "table" then profile.levels else {}
		local equippedT = table.clone(type(profile.equipped) == "table" and profile.equipped or {})
		local current = Config.stats(levels, equippedT, passMph(profile))
		local withItem = table.clone(equippedT)
		withItem[slot] = item.id
		local after = Config.stats(levels, withItem, passMph(profile))
		y = self:statBars(card, ip, y, w, stats, current, if owned then nil else after, self:bestStats())
	end
	y += 4
	if owned then
		self:actionButton(card, y, {
			name = "Owned", kind = "secondary", text = "OWNED", textColor = MP.cyan,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("check", parent, math.floor(size * 0.8), MP.cyan)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
		}).Active = false
		return
	end
	self.action = self:actionButton(card, y, {
		name = "Robux_" .. key, kind = "primary", text = "", robuxKey = key,
		drawIcon = function(parent, size, color)
			local h2 = ShopIcons.draw("robux", parent, math.floor(size * 0.9), MP.ink)
			h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
			return h2
		end,
		onActivate = function()
			Garage.promptProduct(key)
		end,
	})
end

---------------------------------------------------------------------------------------------
-- ROBUX (left list; kept for reference, the tab now uses renderRobuxGrid)
---------------------------------------------------------------------------------------------
-- A small "robux icon + price" button.
function Garage:robuxButton(parent: Instance, key: string, size: UDim2, pos: UDim2, anchor: Vector2?): any
	local P = self.P
	local b = self:button(parent, {
		name = "Robux_" .. key, style = "secondary", size = size, pos = pos, anchor = anchor,
		onActivate = function()
			Garage.promptProduct(key)
		end,
	})
	local row = frame(b, { Size = UDim2.fromScale(1, 1) })
	list(row, "x", 5, Enum.HorizontalAlignment.Center)
	local ic = ShopIcons.draw("robux", row, if P then 15 else 17, C.silver)
	ic.LayoutOrder = 1
	Garage.bindRobux(label(row, "", if P then 12 else 14, F.display, C.silver, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 }), key)
	UIKit.style(b)
	return b
end

function Garage:renderRobux(): any
	local ui, P, Config = self.ui, self.P, self.Config
	local profile = ui.profile
	local restricted = Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
	local W = self.bodyW
	local y = 4
	local gap = if P then 6 else 10
	local rowH = ui:_t(if P then 52 else 64)
	local btnW = if P then 96 else 120
	local btnH = ui:_t(if P then 36 else 42)
	local buttons = {}
	for _, key in ProgressConfig.ProductOrder do
		local p = ProgressConfig.Products[key]
		local item = p.item and Config.findCosmetic(p.item[1], p.item[2])
		local isCash = p.cash ~= nil
		if (isCash and restricted) or (p.item and not item) then
			continue -- cash buys crates: no Robux cash where paid random items are restricted
		end
		local row = frame(self.body, {
			Name = "Product_" .. key, BackgroundTransparency = 0.18, BackgroundColor3 = Color3.fromRGB(10, 13, 19),
			Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(6, y),
		})
		corner(row, 10)
		stroke(row, MP.silver, 1, 0.6)
		local ip = if P then 10 else 14
		local iconD = rowH - (if P then 16 else 20)
		local iconBox = frame(row, { Size = UDim2.fromOffset(iconD, iconD), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, ip, 0.5, 0), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal })
		corner(iconBox, 8)
		local textX = ip + iconD + (if P then 10 else 14)
		if isCash then
			if p.icon then
				new("ImageLabel", { Name = "Art", Image = p.icon, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(1, 1) }, iconBox)
			else
				drawIcon("cash", iconBox, math.floor(iconD * 0.8), MP.blue).Position = UDim2.fromOffset(iconD * 0.1, iconD * 0.1)
			end
			label(row, UIKit.cash(p.cash), if P then 15 else 19, F.display, MP.blue, { Size = UDim2.new(1, -(textX + btnW + ip), 1, 0), Position = UDim2.fromOffset(textX, 0) })
		else
			local rc = Garage.rarityColor(item)
			Garage.rarityPaint(stroke(iconBox, rc, 1.5, 0.1), item)
			if p.item[1] == "Doors" and ItemPreview.attach(iconBox, "Doors", { DoorStyle = item.id }) then
				-- the car with these doors open, in 3D
			elseif p.item[1] == "Wing" and ItemPreview.attach(iconBox, "Wing", { WingFinish = item.id, Paint = type(profile.equipped) == "table" and profile.equipped.Paint or nil }) then
				-- the real wing, in 3D
			else
				ShopIcons.draw("engine", iconBox, math.floor(iconD * 0.62), rc)
			end
			local nameRow = frame(row, { Size = UDim2.new(1, -(textX + btnW + ip), 0.5, 0), Position = UDim2.fromOffset(textX, if P then 4 else 6) })
			local nl = label(nameRow, string.upper(item.name), if P then 13 else 16, F.display, MP.white, { TextTruncate = Enum.TextTruncate.AtEnd })
			nl.FontFace = MenuKit.Font
			local stat = item.stat or {}
			local s = if p.item[1] == "Engine" then ("+" .. math.floor((stat.top or 0) * Config.MphPerStud + 0.5) .. " MPH")
				elseif p.item[1] == "Wing" then ("+" .. math.floor((stat.grip or 0) * 100 + 0.5) .. "% GRIP")
				else ""
			label(row, s, if P then 11 else 13, F.display, MP.blue, { Size = UDim2.new(1, -(textX + btnW + ip), 0.5, -4), Position = UDim2.new(0, textX, 0.5, 0) })
		end
		local owned = item ~= nil and isOwned(profile, p.item[1], item)
		if owned then
			local done = frame(row, { Size = UDim2.fromOffset(btnW, btnH), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -ip, 0.5, 0), BackgroundTransparency = 0.2, BackgroundColor3 = C.panel })
			corner(done, 8)
			stroke(done, C.cyan, 1, 0.35)
			ShopIcons.draw("check", done, math.floor(btnH * 0.6), C.cyan)
		else
			table.insert(buttons, self:robuxButton(row, key, UDim2.fromOffset(btnW, btnH), UDim2.new(1, -ip, 0.5, 0), Vector2.new(1, 0.5)))
		end
		y += rowH + gap
	end
	self.body.CanvasSize = UDim2.fromOffset(0, y)
	UIKit.linkV(buttons)
	return buttons[1]
end

---------------------------------------------------------------------------------------------
-- ROLE (COPS RP, local copy only, 2026-11-06; user: "since theres no police option, add a option somewhere to switch to not a
-- policeman", "same with the other side make it so you can switch to police or maybe you can do it in shop")
---------------------------------------------------------------------------------------------
-- Two cards, COP and THIEF: the side's Astra icon, its colour along the top edge; your side marked like an equipped item, COP with a
-- padlock and its price until bought. The picked one on the detail card in UI/RolePick's words, with one action: CURRENT (your side),
-- UNLOCK + the price (COP not bought: remote CopUpgrade("Role"), the cash and then the role in one go; short of cash: NEED <cash> MORE
-- and the cash pack for it, as the pick screen does) or SWITCH (remote PickRole). The server (CopsService) answers both with
-- Cops { type = "role", ok, role, why }: a refusal shows on the shop's toast (UI.notify, the one the Notify remote uses); a switch
-- changes the player attribute Role, and the screen is built again on this tab (watchRole / rebuild).
local ROLE_SIDES = {
	{ id = "Cop", word = "COP", icon = "copBadge", color = "cop", line = "Answer calls. Arrest thieves." },
	{ id = "Thief", word = "THIEF", icon = "thiefMask", color = "thief", line = "Steal the Roadster. Run." },
}
local ROLE_WHY = { chase = "Not during a chase", cuffed = "Not while cuffed", cash = "Not enough cash", locked = "Unlock COP first", bad = "Try again" }

local function roleSide(id: any): any
	for _, s in ROLE_SIDES do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- The server's answer to a role pick (Cops { type = "role" }, fired on as Controllers/CopsController.RoleReply), at most 4 s; your Role
-- turning to it counts as a yes (UI/RolePick's waitReply).
local function roleReply(role: string, send: () -> ()): any
	local folder = script.Parent.Parent:FindFirstChild("Controllers")
	local mod = folder and folder:FindFirstChild("CopsController")
	local okC, CopsCtl = pcall(function()
		return if mod then require(mod :: ModuleScript) :: any else nil
	end)
	local reply: any = nil
	local conn: RBXScriptConnection? = nil
	if okC and type(CopsCtl) == "table" and CopsCtl.RoleReply then
		conn = CopsCtl.RoleReply.Event:Connect(function(msg)
			reply = msg
		end)
	end
	send()
	local t0 = os.clock()
	while reply == nil and os.clock() - t0 < 4 do
		if localRole() == role and os.clock() - t0 > 0.3 then
			reply = { ok = true, role = role }
		end
		task.wait(0.05)
	end
	if conn then
		conn:Disconnect()
	end
	return reply
end

local function shakeGui(b: GuiObject)
	local x = b.Position
	for i, dx in { 8, -6, 4, -2, 0 } do
		task.delay((i - 1) * 0.05, function()
			if b.Parent then
				b.Position = x + UDim2.fromOffset(dx, 0)
			end
		end)
	end
end

-- While the shop is open (Garage.new): your side changing builds the screen again.
function Garage:watchRole()
	local lp = Players.LocalPlayer
	if not lp then
		return
	end
	self.roleConn = lp:GetAttributeChangedSignal("Role"):Connect(function()
		task.defer(function()
			self:rebuild()
		end)
	end)
end

-- The whole screen again after a role switch (a cop's shop has other tabs, COP_HIDDEN, and the ARREST SPEED card), on the tab it was
-- on: ROLE after a switch from it; a tab the new side doesn't have falls back to the first (tabDef). Built the way the shop opens, so
-- the showcase (the police car for a cop, UI/ItemVisual) and the lobby turntable follow too (build(true) sends "preview": the menu's
-- refreshShowroomCar asks Showroom:setCop).
function Garage:rebuild()
	if self.dead or not (self.panel and self.panel.Parent) then
		return
	end
	if self.upSel == COP_UP.id and localRole() ~= "Cop" then
		self.upSel = UPGRADES[1].id -- (ARREST SPEED is a cop's card)
	end
	if self.crates then
		self.crates:destroy()
		self.crates = nil
	end
	self.panel:Destroy()
	self.panel, self.showcase, self.showcaseSig = nil, nil, nil
	self:build(true)
end

function Garage:renderRoles(fresh: boolean): any
	if not CopsCfg then
		return nil
	end
	local P = self.P
	local profile = self.ui.profile
	local role = localRole()
	if fresh or not roleSide(self.sel.Role) then
		self.sel.Role = role or "Cop" -- (each visit starts on your own side, like the equipped item on the other tabs)
	end
	local ch = self.stripH
	local first
	for _, s in ROLE_SIDES do
		local col = CopsCfg.color(s.color)
		local btn = self:card("Role_" .. s.id, function()
			self:pickRole(s.id)
		end)
		local ic = drawIcon(s.icon, btn, math.floor(ch * 0.5), col)
		ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.44)
		-- the side's colour along the top edge, where the other cards show their rarity
		local bar = frame(btn, {
			Name = "Side", BackgroundTransparency = 0, BackgroundColor3 = col, AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.new(1, -18, 0, if P then 3 else 4), Position = UDim2.new(0.5, 0, 0, 4),
		})
		corner(bar, "full")
		if s.id == role then
			self:cardBadge(btn, true) -- your side: the equipped mark
		elseif s.id == "Cop" and not CopsCfg.ownsCop(profile) then
			self:roleLock(btn)
			self:cardTag(btn, { cost = CopsCfg.Unlock.Price }) -- the price along the bottom (CopsConfig.Unlock, once)
		elseif s.id == "Cop" then
			self:cardBadge(btn, false) -- bought: the owned mark (THIEF is free, like a default item: no mark)
		end
		btn:SetAttribute("Pick", s.id == self.sel.Role)
		first = first or btn
	end
	self:markSelected()
	self:layoutItems(#self.cardList)
	self:renderRoleDetail()
	self:linkCards()
	return self.selectedCard or first
end

-- The padlock where the badges go (top-right): COP not bought yet.
function Garage:roleLock(btn: any)
	local ds = if self.P then 18 else 24
	local disc = frame(btn, {
		Name = "Locked", BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(8, 10, 14),
		Size = UDim2.fromOffset(ds, ds), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -5, 0, 9),
	})
	corner(disc, "full")
	new("UIStroke", { Color = MP.silver, Thickness = 1, Transparency = 0.5 }, disc)
	ShopIcons.draw("lock", disc, math.floor(ds * 0.72), MP.silver)
end

-- A card clicked (or pressed with A).
function Garage:pickRole(id: string)
	if not roleSide(id) then
		return
	end
	self.sel.Role = id
	for _, c in self.cardList do
		c:SetAttribute("Pick", c.Name == "Role_" .. id)
	end
	self:markSelected()
	for _, c in self.detail:GetChildren() do
		if not c:IsA("UIComponent") then
			c:Destroy()
		end
	end
	self:renderRoleDetail()
	-- keep the gamepad links pointing at the new action (as Garage:pick)
	local currentTab = self.tabs[self.tab]
	for _, t in self.tabs do
		t.NextSelectionDown = self.action or self.selectedCard
	end
	if self.cashButton then
		self.cashButton.NextSelectionDown = self.action or self.selectedCard
	end
	if self.action then
		self.action.NextSelectionUp = currentTab
		self.action.NextSelectionDown = self.selectedCard
	end
	self:linkCardsUp(self.action or currentTab)
end

function Garage:renderRoleDetail()
	local ui, P = self.ui, self.P
	self.action, self.actionAlt, self.roleNeedRow = nil, nil, nil
	local s = roleSide(self.sel.Role)
	if not s or not CopsCfg then
		return
	end
	local profile = ui.profile
	local col = CopsCfg.color(s.color)
	local buy = s.id == "Cop" and not CopsCfg.ownsCop(profile)
	local needH = if P then 18 else 24
	local ah = ui:_t(if P then 44 else 56)
	local h = (if P then 38 else 54) + (if buy then needH + 4 else 0) + ah + (if P then 22 else 34)
	local card, y, w = self:detailCard(s.word, col, h, s.line, { icon = s.icon, color = col })
	for _, d in card:GetChildren() do
		if d:IsA("TextLabel") and d.Text == s.word then
			d.TextColor3 = col -- the title in the side's colour
		end
	end
	local ip = if P then 12 else 18
	y += 4
	if s.id == localRole() then
		-- your side now: CURRENT, like EQUIPPED on the other tabs
		self:actionButton(card, y, {
			name = "Action", kind = "secondary", text = "CURRENT", textColor = MP.cyan,
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("check", parent, math.floor(size * 0.8), MP.cyan)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
		}).Active = false
		return
	end
	if buy then
		-- COP not bought yet: UNLOCK and its price (CopsConfig.Unlock, once), the shop's cash button: grey while short of the cash
		local price = CopsCfg.Unlock.Price
		local afford = num(profile.cash) >= price
		local ts = if P then 13 else 17
		local b = self:actionButton(card, y + needH + 4, {
			name = "UnlockCop", kind = if afford then "primary" else "secondary", text = "UNLOCK", textSize = ts,
			textColor = if afford then nil else MP.silver, sfx = if afford then nil else "error",
			drawIcon = function(parent, size, color)
				local h2 = ShopIcons.draw("lock", parent, math.floor(size * 0.85), MP.white)
				h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
				return h2
			end,
			onActivate = function()
				self:roleAction("Cop")
			end,
		})
		-- after the word: the cash icon and the price, in the button's own row
		local content = b:FindFirstChild("Content")
		if content then
			local ic = drawIcon("cash", content, math.floor(ts * 1.45), MP.white)
			ic.LayoutOrder = 3
			local pl = label(content, UIKit.commas(price), ts, F.display, if afford then MP.ink else MP.silver, {
				Name = "Price", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 4, ZIndex = 2,
			})
			pl.FontFace = MenuKit.Font
			pl:SetAttribute("Fixed", true)
		end
		-- NEED <cash> MORE over it after a press while short (roleNeed)
		local row = frame(card, {
			Name = "Need", Size = UDim2.fromOffset(w, needH), Visible = false,
			Position = UDim2.fromOffset(ip, b.Position.Y.Offset - needH - (if P then 2 else 6)),
		})
		list(row, "x", 5, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		self.roleNeedRow = row
		self.action = b
		return
	end
	-- the other side, free (THIEF) or bought (COP): SWITCH (CopsService refuses it mid-chase or while cuffed)
	self.action = self:actionButton(card, y, {
		name = "SwitchRole", kind = "primary", text = "SWITCH",
		drawIcon = function(parent, size, color)
			local h2 = ShopIcons.draw(s.icon, parent, math.floor(size * 0.95), MP.white)
			h2.AnchorPoint, h2.Position = Vector2.zero, UDim2.new()
			return h2
		end,
		onActivate = function()
			self:roleAction(s.id)
		end,
	})
end

-- NEED <cash> MORE over UNLOCK (UI/RolePick's line), after a press while short of cash.
function Garage:roleNeed(need: number)
	local row = self.roleNeedRow
	if not (row and row.Parent) then
		return
	end
	for _, c in row:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local size = if self.P then 12 else 15
	local a = label(row, "NEED", size, F.display, MP.red, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	a:SetAttribute("Fixed", true)
	ShopIcons.money(row, need, size, MP.red, nil, F.display, { LayoutOrder = 2 })
	local b = label(row, "MORE", size, F.display, MP.red, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
	b:SetAttribute("Fixed", true)
	row.Visible = true
end

-- SWITCH / UNLOCK pressed: short of cash for COP, the cash pack for it; else the remote, then the server's answer (a refusal on the toast).
function Garage:roleAction(role: string)
	if self.roleBusy or not CopsCfg then
		return
	end
	local ui = self.ui
	local buy = role == "Cop" and not CopsCfg.ownsCop(ui.profile)
	if buy then
		local price = CopsCfg.Unlock.Price
		local have = num(ui.profile.cash)
		if have < price then
			-- short: how much more, and the cash pack for it (UI/RolePick's way; the grey button plays the error sound itself)
			self:roleNeed(price - have)
			if self.action then
				shakeGui(self.action)
			end
			Garage.offerCash(price - have, nil)
			return
		end
	end
	self.roleBusy = true
	task.spawn(function()
		local reply = roleReply(role, function()
			if buy then
				pcall(ui.Net.send, "CopUpgrade", "Role") -- the cash, then the role (CopsService)
			else
				pcall(ui.Net.send, "PickRole", role)
			end
		end)
		self.roleBusy = nil
		if self.dead then
			return
		end
		if reply and reply.ok and reply.role == role then
			if not buy then
				UIKit.sound("confirm") -- (a purchase has its own: setProfile)
			end
			return -- (the Role attribute's change builds the screen again: watchRole)
		end
		UIKit.sound("error")
		local why = ROLE_WHY[tostring(reply and reply.why or "bad")] or ROLE_WHY.bad
		if type(ui.notify) == "function" then
			pcall(ui.notify, why)
		end
	end)
end

return Garage
