--!strict
-- ShopCrates: the shop's CRATES page (built by Garage into its body) and the opening reveal.
-- Each crate card shows the crate (its colour), BUY (cash), the same crate for Robux (its Crate_*
-- product; hidden where paid random items are restricted), the crates you hold with OPEN,
-- and its drop odds per rarity; the % button unfolds every item's own odds (paid random items
-- must show odds before purchase). The roll happens on the server (ShopService): the reveal
-- starts when CrateResult arrives and lands on that item. A strip of cards spins and slows
-- onto the result, the rarity colour flashes, a duplicate shows its cash refund.
-- Quick Open pass (player attribute QuickOpen): no roll, a short flash and the result card at
-- once. Without it a small fast-forward + price button under the roll runs the pass prompt.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list, new, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list, UIKit.new, UIKit.tween
local X = UIKit.X
local num = UIKit.num

local ShopCrates = {}
ShopCrates.__index = ShopCrates
-- Fires when a crate reveal closes (EQUIP / OK / B); the tutorial listens to it.
ShopCrates.RevealClosed = Instance.new("BindableEvent")

local active: any = nil -- the page on screen (receives CrateResult)
local pending: { any } = {}
local listening = false
local expanded: { [string]: boolean } = {}

-- (user: "make the spin also last longer"): a long ease-out slowdown, then a short suspense
-- hold on the winning card before the reveal. After one full reveal this session a tap / B
-- skips straight to the result.
local SPIN_TIME = 5.6
local HOLD_TIME = 0.7
local seenReveal = false
local Garage_drawCard: (any, string, any, number, boolean, boolean?, boolean?) -> any
local STRIP = 52 -- cards in the strip; the result sits at RESULT_AT
local RESULT_AT = 46

local function listen()
	if listening then
		return
	end
	listening = true
	Net.listen("CrateResult", function(result)
		if type(result) ~= "table" then
			return
		end
		if active and active.garage.panel.Parent then
			active:reveal(result)
		else
			table.insert(pending, result)
		end
	end)
end

function ShopCrates.new(garage: any): any
	listen()
	local self = setmetatable({}, ShopCrates) :: any
	self.garage = garage
	self.ui = garage.ui
	self.revealing = false
	self:render()
	active = self
	if #pending > 0 then
		local r = table.remove(pending, 1)
		task.defer(function()
			if active == self then
				self:reveal(r)
			end
		end)
	end
	return self
end

-- Is a CRATES page on screen right now? (PanelHost: a Robux crate opens there, else it opens the
-- shop on CRATES first.)
function ShopCrates.isActive(): boolean
	return active ~= nil and active.garage ~= nil and active.garage.panel ~= nil and active.garage.panel.Parent ~= nil
end

function ShopCrates:destroy()
	if active == self then
		active = nil
	end
	if self.overlay then
		self.overlay:Destroy()
		self.overlay = nil
	end
end

function ShopCrates:onKey(kc: Enum.KeyCode): boolean
	if self.revealing and kc == Enum.KeyCode.ButtonY and self.quickPrompt then
		self.quickPrompt() -- the Quick Open pass prompt (button under the roll)
		return true
	end
	if self.revealing and kc == Enum.KeyCode.ButtonB then
		if self.okButton then
			self:closeReveal()
		elseif self.skip then
			self.skip()
		end
		return true
	end
	return self.revealing
end

-- the slot's icon on every roll card (ShopIcons keys; ProgressConfig.Icons images where uploaded)
local SLOT_ICON = {
	Paint = "paint", Tint = "tint", Underglow = "underglow", BoostColor = "flame", Trail = "trail",
	Rims = "rims", Interior = "cabin", Engine = "engine", Doors = "doors", Wing = "wing",
	Body = "car", -- (2026-11-06: the Roadster V2)
}

-- The category badge (round, top-left) on roll and reveal cards: the same icon as the shop tab.
local function slotBadge(card: Instance, slot: string, d: number, z: number): Frame?
	local key = SLOT_ICON[slot]
	if not key then
		return nil
	end
	local badge = frame(card, {
		Name = "Slot", BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(d, d),
		Position = UDim2.fromOffset(4, 4), ZIndex = z,
	})
	corner(badge, "full")
	-- Garage.drawIcon: MenuKit's tab icons (rims, cabin, doors, wing...) first, then ShopIcons
	local Garage = require(script.Parent:WaitForChild("Garage")) :: any
	local ic = Garage.drawIcon(key, badge, math.floor(d * 0.76), C.silver)
	ic.AnchorPoint, ic.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	for _, o in ic:GetDescendants() do
		if o:IsA("GuiObject") then
			o.ZIndex = z
		end
	end
	ic.ZIndex = z
	return badge
end

-- Roll ticks: Roblox_UI_Small_Click (the verified UI hover sound), a pool of 4 so fast ticks
-- don't cut each other off; through the SFX volume group.
local TICK_ID = "rbxassetid://15675032796"
local tickPool: { Sound } = {}
local tickNext = 1
local function playTick(pitch: number)
	if #tickPool == 0 then
		local group = SoundService:FindFirstChild("RoadsterSfx", true)
		for i = 1, 4 do
			local s = Instance.new("Sound")
			s.Name = "CrateTick" .. i
			s.SoundId = TICK_ID
			s.Volume = 0.45
			if group and group:IsA("SoundGroup") then
				s.SoundGroup = group
			end
			s.Parent = SoundService
			tickPool[i] = s
		end
	end
	local s = tickPool[tickNext]
	tickNext = tickNext % #tickPool + 1
	s.PlaybackSpeed = pitch
	s.TimePosition = 0
	s:Play()
end

local function rarityColor(r: string): Color3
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

function ShopCrates:render()
	local g, ui = self.garage, self.ui
	local P = ui.phone
	local Config = g.Config
	local profile = ui.profile
	local cash = num(profile.cash)
	local W = g.bodyW
	local y = 4
	local gap = if P then 8 else 12
	local btnH = ui:_t(if P then 36 else 42)
	local btnW = if P then 104 else 128
	local buttons = {}
	for _, id in ProgressConfig.CrateOrder do
		local crate = ProgressConfig.Crates[id]
		local held = math.floor(num(type(profile.crates) == "table" and profile.crates[id] or 0))
		local restricted = Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false
		if type(crate.cost) ~= "number" and restricted and held <= 0 then
			continue -- a Robux-only crate (Premium) where paid random items can't be sold, and none to open
		end
		local ipC = if P then 10 else 14
		local cardH = ipC + (if P then 50 else 62) + btnH + ipC + (if held > 0 then btnH + 6 else 0)
		local card = frame(g.body, {
			Name = "Crate_" .. id, BackgroundTransparency = 0.35, BackgroundColor3 = C.raised,
			Size = UDim2.fromOffset(W, cardH), Position = UDim2.fromOffset(6, y),
		})
		corner(card, 10)
		local cc = UIKit.colorOf(crate.color)
		local ip = if P then 10 else 14
		local boxD = if P then 54 else 66
		local box = frame(card, { Size = UDim2.fromOffset(boxD, boxD), Position = UDim2.fromOffset(ip, ip), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal })
		corner(box, 10)
		stroke(box, cc, 1.5, 0.1)
		ShopIcons.draw("crate_" .. string.lower(id), box, math.floor(boxD * 0.7), cc)
		local tx = ip + boxD + (if P then 10 else 14)
		label(card, string.upper(crate.name), if P then 14 else 17, F.display, C.silver, { Size = UDim2.fromOffset(160, if P then 18 else 22), Position = UDim2.fromOffset(tx, ip) })
		-- rarity odds: coloured dot + percent, for every rarity this crate can drop
		local odds = frame(card, { Size = UDim2.new(1, -(tx + ip), 0, if P then 18 else 22), Position = UDim2.fromOffset(tx, ip + (if P then 24 else 30)) })
		local cells = 0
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
		-- buttons: BUY (cash) and the odds list toggle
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
		if held > 0 then
			local open = g:button(card, {
				name = "OpenCrate_" .. id, style = "on", size = UDim2.fromOffset(btnW + 8 + btnH, btnH), pos = UDim2.fromOffset(tx, by + btnH + 6),
				onActivate = function()
					if not self.revealing then
						pcall(Net.send, "OpenCrate", id)
					end
				end,
			})
			local row = frame(open, { Size = UDim2.fromScale(1, 1) })
			list(row, "x", 8, Enum.HorizontalAlignment.Center)
			local ic = ShopIcons.draw("crate", row, if P then 16 else 18, C.cyan)
			ic.LayoutOrder = 1
			label(row, "x" .. held, if P then 13 else 15, F.display, C.cyan, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
			UIKit.style(open)
			table.insert(buttons, open)
		end
		y += cardH + gap
		-- every item's odds
		if expanded[id] then
			local rowsH = if P then 22 else 26
			for _, e in ProgressConfig.crateTable(id, Config) do
				local line = frame(g.body, { Size = UDim2.fromOffset(W, rowsH), Position = UDim2.fromOffset(6, y) })
				local sw = frame(line, { Size = UDim2.fromOffset(rowsH - 6, rowsH - 6), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), BackgroundTransparency = 0, BackgroundColor3 = UIKit.colorOf(e.item.color) })
				corner(sw, 4)
				stroke(sw, rarityColor(e.rarity), 2, 0)
				if e.slot == "Paint" then
					local MenuKit = require(script.Parent:WaitForChild("MenuKit")) :: any
					local bk = MenuKit.bucket(sw, rowsH + 2, sw.BackgroundColor3, e.item.anim == "cycle" or e.item.anim == "rainbow", e.item.galaxy)
					if bk then
						sw.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
						bk.AnchorPoint, bk.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
					end
				elseif e.slot == "Rims" then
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
				else
					local G = require(script.Parent:WaitForChild("Garage")) :: any
					local CA = G.cardArt and G.cardArt()
					if CA and CA.has(e.slot, e.item) then
						sw.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
						CA.draw(sw, e.slot, e.item, rowsH + 2, { at = Vector2.new(0.5, 0.5) })
					end
				end
				local key = SLOT_ICON[e.slot]
				if key then
					local G = require(script.Parent:WaitForChild("Garage")) :: any
					local ic = G.drawIcon(key, line, rowsH - 6, C.silver)
					ic.AnchorPoint, ic.Position = Vector2.new(0, 0.5), UDim2.new(0, rowsH + 8, 0.5, 0)
				end
				label(line, string.upper(e.item.name), if P then 10 else 12, F.label, C.silver, { Size = UDim2.new(1, -(140 + rowsH), 1, 0), Position = UDim2.fromOffset(rowsH * 2 + 12, 0), TextTruncate = Enum.TextTruncate.AtEnd })
				label(line, string.format("%.2f%%", e.pct), if P then 10 else 12, F.display, rarityColor(e.rarity), { Size = UDim2.new(0, 90, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), TextXAlignment = UIKit.RIGHT })
				y += rowsH
			end
			y += gap
		end
	end
	g.body.CanvasSize = UDim2.fromOffset(0, y)
	UIKit.linkV(buttons)
	self.first = buttons[1]
end

-- The opening reveal ------------------------------------------------------------------------
-- Centred on the whole screen (user: "as for the spinning animation make it centered on
-- screen"): its own ScreenGui above the panels with a full-bleed dim (ScreenInsets None +
-- IgnoreGuiInset, so phones shade edge to edge), and a centred stage in a safe-area ScreenGui,
-- scaled like the rest of the interface. The strip slows onto the server's result in the middle.
local function stageGui(ui: any): (ScreenGui, Frame)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", { Name = "RoadsterCrateReveal", ResetOnSpawn = false, DisplayOrder = 70, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	local dim = new("TextButton", {
		Name = "Dim", Text = "", AutoButtonColor = false, Selectable = false, Modal = true, BorderSizePixel = 0,
		BackgroundColor3 = C.black, BackgroundTransparency = 0.25, Size = UDim2.fromScale(1, 1),
	}, gui)
	dim:SetAttribute("Dim", true)
	gui.Parent = playerGui
	-- the stage: safe area, so nothing sits under a notch; destroyed with the dim layer
	local safe = new("ScreenGui", { Name = "RoadsterCrateStage", ResetOnSpawn = false, DisplayOrder = 71, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	safe.IgnoreGuiInset = false
	safe.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	safe.Parent = playerGui
	gui.Destroying:Connect(function()
		safe:Destroy()
	end)
	local s = math.max(0.01, num(ui.scale))
	local abs = safe.AbsoluteSize
	local root = frame(safe, { Name = "Root", Size = UDim2.fromOffset(abs.X / s, abs.Y / s) })
	new("UIScale", { Scale = s }, root)
	return gui, root
end

function ShopCrates:reveal(result: any)
	local g, ui = self.garage, self.ui
	local P = ui.phone
	local Config = g.Config
	local item = Config.findCosmetic(result.slot, result.item)
	if not item then
		return
	end
	self.revealing = true
	local gui, root = stageGui(ui)
	self.overlay = gui
	local lp = Players.LocalPlayer
	if lp:GetAttribute("QuickOpen") == true then
		-- Quick Open pass (2026-10-24): no roll; a short white flash behind the result card
		local flash = frame(gui, { Name = "QuickFlash", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.2, BackgroundColor3 = C.white, ZIndex = 5 })
		tween(flash, 0.35, { BackgroundTransparency = 1 })
		task.delay(0.4, function()
			flash:Destroy()
		end)
		seenReveal = true
		self:showResult(root, result, item)
		return
	end
	local tile = if P then 72 else 104
	local tgap = if P then 8 else 12
	local winW = math.min(root.Size.X.Offset - 40, if P then 640 else 900)
	local clip = frame(root, {
		Name = "Window", ClipsDescendants = true, Size = UDim2.fromOffset(winW, tile + 20), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42), BackgroundTransparency = 0.15, BackgroundColor3 = C.panel,
	})
	corner(clip, 12)
	stroke(clip, C.hair, 1, 0.2)
	local strip = frame(clip, { Name = "Strip", Size = UDim2.fromOffset(STRIP * (tile + tgap), tile), Position = UDim2.fromOffset(0, 10) })
	-- filler cards drawn from the crate's own odds (the result is fixed already)
	local table_ = ProgressConfig.crateTable(result.crate, Config)
	local rng = Random.new()
	local function pickFiller(): any
		local x = rng:NextNumber() * 100
		for _, e in table_ do
			x -= e.pct
			if x <= 0 then
				return e
			end
		end
		return table_[#table_]
	end
	for i = 1, STRIP do
		local e = if i == RESULT_AT then { slot = result.slot, item = item, rarity = result.rarity } else pickFiller()
		local card = frame(strip, {
			Name = "Card" .. i, Size = UDim2.fromOffset(tile, tile), Position = UDim2.fromOffset((i - 1) * (tile + tgap) + tgap / 2, 0),
			BackgroundTransparency = 0, BackgroundColor3 = C.raised,
		})
		corner(card, 8)
		-- every card shows its item (user: "on crate roll all items dont have an image"): flat art,
		-- never 3D previews (dozens of ViewportFrames came up blank), plus the slot's icon
		Garage_drawCard(card, e.slot, e.item, tile, P, true)
		slotBadge(card, e.slot, math.floor(tile * 0.34), 2)
		local rb = frame(card, { BackgroundTransparency = 0, BackgroundColor3 = rarityColor(e.rarity), AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.new(1, -10, 0, 4), Position = UDim2.new(0.5, 0, 1, -3) })
		corner(rb, "full")
	end
	-- centre marker
	frame(clip, { BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.new(0, 2, 1, 0), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), ZIndex = 3 })
	local function at(i: number): number
		return -((i - 1) * (tile + tgap) + tgap / 2 + tile / 2 - winW / 2)
	end
	local done = false
	local function finish(holdFor: number)
		if done or self.overlay ~= gui then
			return
		end
		done = true
		self.skip = nil
		tween(strip, 0.25, { Position = UDim2.fromOffset(at(RESULT_AT), 10) })
		-- suspense: the marker glows on the winner for a beat, then the strip gives way
		local winner = strip:FindFirstChild("Card" .. RESULT_AT) :: any
		if winner then
			stroke(winner, rarityColor(result.rarity), 3, 0)
		end
		task.delay(holdFor, function()
			if self.overlay ~= gui then
				return
			end
			clip.Visible = false
			seenReveal = true
			self:showResult(root, result, item)
		end)
	end
	local spin = tween(strip, SPIN_TIME, { Position = UDim2.fromOffset(at(RESULT_AT) + rng:NextNumber(-tile * 0.3, tile * 0.3), 10) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	-- a tick each time a card crosses the centre line (user: "add a sfx roll for each card that
	-- passses the line"), rising in pitch as the strip slows
	local started = os.clock()
	local lastCard = -1
	local tickConn
	tickConn = RunService.RenderStepped:Connect(function()
		if self.overlay ~= gui or done then
			tickConn:Disconnect()
			return
		end
		local x = -strip.Position.X.Offset + winW / 2 - tgap / 2
		local idx = math.floor(x / (tile + tgap))
		if idx ~= lastCard then
			if lastCard >= 0 then
				playTick(0.9 + 0.55 * math.clamp((os.clock() - started) / SPIN_TIME, 0, 1))
			end
			lastCard = idx
		end
	end)
	spin.Completed:Connect(function()
		finish(HOLD_TIME)
	end)
	-- Quick Open pass button under the roll (fast-forward + live price): runs the pass prompt
	-- (silent while its id is 0); bought mid-roll, this roll lands on the result at once.
	local qh = if P then 34 else 42
	local qb = new("TextButton", {
		Name = "QuickOpen", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 0.1,
		BackgroundColor3 = C.raised, AutomaticSize = X, Size = UDim2.fromOffset(0, qh), AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.42, math.floor((tile + 20) / 2) + (if P then 12 else 18)), ZIndex = 4,
	}, root)
	corner(qb, "full")
	stroke(qb, C.hair, 1, 0.2)
	qb.Visible = not require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).Enabled -- ([MAPS] Testing Server: no Robux items)
	new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14) }, qb)
	list(qb, "x", 6, Enum.HorizontalAlignment.Center)
	local ffIcon = ShopIcons.draw("fastForward", qb, qh - 12, C.white)
	ffIcon.LayoutOrder = 1
	local rIcon = ShopIcons.draw("robux", qb, qh - 20, C.white)
	rIcon.LayoutOrder = 2
	local priceLabel = label(qb, "", if P then 15 else 18, F.display, C.white, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
	pcall(function()
		(require(script.Parent:WaitForChild("RobuxPrices") :: any) :: any).bind(priceLabel, "QuickOpen")
	end)
	local function promptQuick()
		pcall(function()
			(require(script.Parent:WaitForChild("Garage") :: any) :: any).promptPass("QuickOpen")
		end)
	end
	qb.Activated:Connect(promptQuick)
	self.quickPrompt = promptQuick
	local quickConn = lp:GetAttributeChangedSignal("QuickOpen"):Connect(function()
		if lp:GetAttribute("QuickOpen") == true and not done and self.overlay == gui then
			finish(0.1)
			spin:Cancel()
		end
	end)
	gui.Destroying:Connect(function()
		quickConn:Disconnect()
	end)
	spin.Completed:Connect(function()
		qb:Destroy()
		quickConn:Disconnect()
		self.quickPrompt = nil
	end)
	if seenReveal then
		-- repeat openers: a tap on the screen / B jumps to the result
		self.skip = function()
			spin:Cancel()
			finish(0.15)
		end
		local dim = gui:FindFirstChild("Dim") :: TextButton?
		if dim then
			dim.Activated:Connect(function()
				if self.skip then
					self.skip()
				end
			end)
		end
	end
end

function ShopCrates:showResult(root: any, result: any, item: any)
	local g, ui = self.garage, self.ui
	local P = ui.phone
	local rc = rarityColor(result.rarity)
	local flash = frame(root, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.5, BackgroundColor3 = rc, ZIndex = 5 })
	tween(flash, 0.6, { BackgroundTransparency = 1 })
	local cardD = if P then 120 else 168
	local cy = 0.42
	-- the rarity glow behind the card (a sibling: children always draw over their parent)
	local glow = frame(root, { Size = UDim2.fromOffset(cardD + 80, cardD + 80), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, cy), BackgroundTransparency = 0, BackgroundColor3 = rc, ZIndex = 6 })
	corner(glow, 60)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }) }, glow)
	local card = frame(root, {
		Name = "Result", Size = UDim2.fromOffset(cardD, cardD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, cy),
		BackgroundTransparency = 0, BackgroundColor3 = C.raised, ZIndex = 7,
	})
	corner(card, 14)
	stroke(card, rc, 3, 0)
	local pv = Garage_drawCard(card, result.slot, item, cardD, P, false, true)
	slotBadge(card, result.slot, math.floor(cardD * 0.22), 8)
	-- the reveal sting, a little higher for rarer items
	local pitch = ({ Common = 0.9, Rare = 1, Epic = 1.12, Legendary = 1.25, Mythic = 1.38, Exotic = 1.5 })[result.rarity] or 1
	pcall(function()
		require(script.Parent:WaitForChild("UISounds") :: any).play(if result.dup then "click" else "reward", pitch)
	end)
	if pv then
		pv.setActive(true) -- a 3D item turns on the reveal
	end
	local sc = new("UIScale", { Scale = 0.4 }, card)
	tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local info = frame(root, { Size = UDim2.fromOffset(600, if P then 28 else 36), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, cy, cardD / 2 + (if P then 16 else 26)), ZIndex = 7 })
	list(info, "x", 12, Enum.HorizontalAlignment.Center)
	label(info, string.upper(item.name), if P then 18 else 24, F.display, rc, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 7 })
	if result.dup then
		local Garage = require(script.Parent:WaitForChild("Garage")) :: any
		local ric = Garage.drawIcon("cash", info, if P then 22 else 30, C.white)
		ric.LayoutOrder, ric.ZIndex = 2, 7
		label(info, "+" .. UIKit.commas(result.refund), if P then 18 else 24, F.display, C.cyan, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3, ZIndex = 7 })
	end
	local btnH = ui:_t(if P then 42 else 50)
	local row = frame(root, { Size = UDim2.fromOffset(400, btnH), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, cy, cardD / 2 + (if P then 56 else 78)), ZIndex = 7 })
	list(row, "x", 12, Enum.HorizontalAlignment.Center)
	local buttons = {}
	if not result.dup then
		local eq = g:button(row, {
			name = "RevealEquip", text = "EQUIP", style = "primary", textSize = if P then 13 else 15, size = UDim2.fromOffset(if P then 140 else 170, btnH),
			onActivate = function()
				pcall(Net.send, "Equip", result.slot, result.item)
				self:closeReveal()
			end,
		})
		eq.LayoutOrder = 1
		table.insert(buttons, eq)
	end
	local ok = g:button(row, {
		name = "RevealOk", style = "secondary", size = UDim2.fromOffset(if P then 96 else 120, btnH),
		onActivate = function()
			self:closeReveal()
		end,
	})
	ShopIcons.draw("check", ok, math.floor(btnH * 0.55), C.silver)
	UIKit.style(ok)
	ok:SetAttribute("Sfx", "back")
	ok.LayoutOrder = 2
	table.insert(buttons, ok)
	UIKit.linkH(buttons)
	self.okButton = ok
	ui.defaultButton = buttons[1]
	if ui.input == "Gamepad" then
		pcall(function()
			game:GetService("GuiService").SelectedObject = buttons[1]
		end)
	end
end

function ShopCrates:closeReveal()
	if self.overlay then
		self.overlay:Destroy()
		self.overlay = nil
	end
	self.okButton = nil
	self.skip = nil
	self.quickPrompt = nil
	self.revealing = false
	self.garage:renderBody(true)
	ShopCrates.RevealClosed:Fire()
end

-- Garage's card painter (required lazily: Garage requires this module).
Garage_drawCard = function(btn: any, slot: string, item: any, size: number, P: boolean, flat: boolean?, centred: boolean?): any
	local Garage = require(script.Parent:WaitForChild("Garage"))
	return Garage.drawCard(btn, slot, item, size, P, flat, centred)
end

local _ = Players
return ShopCrates
