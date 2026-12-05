--!strict
-- CashPanel: the small popup behind the cash bar's green "+" (user: "pressing + button should
-- only pop up the + cash robux items"). Just the Robux cash packs (ProgressConfig.Products
-- entries with `cash`, in ProductOrder), one card each: the cash icon (bigger per pack), the
-- amount and a Robux price button that runs the real purchase prompt (silent while the id is
-- 0). Same shell as the other panels (PanelHost.shell: title row + X; dim backdrop closes).
-- Where paid random items are restricted (PaidRandomRestricted) cash packs are not sold, so
-- the Hud hides the "+" and this panel says nothing extra. SHOP still opens the full shop.
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local PanelHost = require(script.Parent:WaitForChild("PanelHost"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))
local RobuxPrices = require(script.Parent:WaitForChild("RobuxPrices"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, list = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.list
local X = UIKit.X

local CASH_GREEN = Color3.fromRGB(116, 232, 128)

local CashPanel = {}
CashPanel.__index = CashPanel

-- The cash packs on sale here (none where paid random items are restricted).
function CashPanel.packs(): { string }
	local out = {}
	if Players.LocalPlayer:GetAttribute("PaidRandomRestricted") ~= false then
		return out
	end
	for _, key in ProgressConfig.ProductOrder do
		local p = ProgressConfig.Products[key]
		if p and p.cash then
			table.insert(out, key)
		end
	end
	return out
end

function CashPanel.new(ui: any): any
	local self = setmetatable({}, CashPanel) :: any
	self.ui = ui
	local P = ui.phone
	-- an offer (PanelHost.offerCash): "NOT ENOUGH CASH" + the shortfall + the item's own product
	local offer = ui.cashOffer
	self.offer = offer
	local title = if offer and offer.need then "NOT ENOUGH CASH" elseif offer then "TOP UP" else "CASH"
	local extra = if offer and offer.product and ProgressConfig.Products[offer.product] then 1 else 0
	-- FREE REWARD row under the packs until it has been claimed (user: "in that option add a Free
	-- Reward button"); claimed = the row is gone
	local fr = type(ui.profile) == "table" and ui.profile.freeReward
	self.freeOpen = ProgressConfig.FreeReward ~= nil and not (type(fr) == "table" and fr.claimed == true)
	self.freeH = if self.freeOpen then (if P then 46 else 56) else 0
	-- (four packs since 2026-10-27: the sheet widens past three)
	local more = math.max(0, #CashPanel.packs() - 3)
	self.shell = PanelHost.shell(ui, {
		name = "Cash", icon = "cash", title = title,
		w = (if P then 400 else 540) + extra * (if P then 130 else 180) + more * (if P then 100 else 140),
		h = (if P then 236 else 300) + (if offer and offer.need then 26 else 0) + self.freeH,
	})
	if offer and offer.need and offer.need > 0 then
		-- the shortfall under the title: "NEED [icon] 2,500 MORE"
		local row = UIKit.frame(self.shell.panel, { Name = "Need", AutomaticSize = X, Size = UDim2.fromOffset(0, 22), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, self.shell.pd + (if P then 40 else 46)) })
		list(row, "x", 6, nil, Enum.VerticalAlignment.Center)
		label(row, "NEED", if P then 12 else 14, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
		ShopIcons.money(row, offer.need, if P then 13 else 15, C.red, nil, nil, { LayoutOrder = 2 })
		label(row, "MORE", if P then 12 else 14, F.display, C.muted, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
		self.shell.body.Position += UDim2.fromOffset(0, 26)
		self.shell.body.Size -= UDim2.fromOffset(0, 26)
	end
	self:render()
	return self
end

function CashPanel:destroy()
	self.shell.panel:Destroy()
end

function CashPanel:render()
	local ui, P = self.ui, self.ui.phone
	local Garage = require(script.Parent:WaitForChild("Garage") :: any)
	local body, W = self.shell.body, self.shell.W
	local packs = CashPanel.packs()
	local offer = self.offer
	-- the item's own product first (engine / wing / doors), when the offer names one
	if offer and offer.product and ProgressConfig.Products[offer.product] and ProgressConfig.Products[offer.product].item then
		table.insert(packs, 1, offer.product)
	end
	-- the smallest pack that covers the shortfall gets a gold ring (the others still show)
	local best: string? = nil
	if offer and offer.need then
		for _, key in packs do
			local p = ProgressConfig.Products[key]
			if p.cash and p.cash >= offer.need and (not best or p.cash < ProgressConfig.Products[best].cash) then
				best = key
			end
		end
	end
	local n = math.max(1, #packs)
	local gap = if P then 8 else 12
	-- an inner margin on every side, so the gold "best pack" ring (a 2 px stroke drawn OUTSIDE the
	-- card) and the focus rings are never clipped by the body (user: "you dont see left side of
	-- card being cut off in this container?")
	local inset = 4
	local cardW = math.floor((W - inset * 2 - gap * (n - 1)) / n)
	local cardH = body.AbsoluteSize.Y / math.max(0.01, ui.scale or 1) - (self.freeH or 0)
	cardH = math.max(if P then 130 else 170, math.min(cardH - inset * 2, if P then 160 else 210))
	if #packs == 0 then
		cardH = 0 -- (no packs where paid random items are restricted: only FREE REWARD)
	end
	local btnH = ui:_t(if P then 34 else 40)
	local buttons = {}
	for i, key in packs do
		local p = ProgressConfig.Products[key]
		local card = frame(body, {
			Name = "Pack_" .. key, BackgroundTransparency = 0.35, BackgroundColor3 = C.raised,
			Size = UDim2.fromOffset(cardW, cardH), Position = UDim2.fromOffset(inset + 2 + (i - 1) * (cardW + gap), inset),
		})
		corner(card, 12)
		stroke(card, if key == best then Color3.fromRGB(255, 196, 64) else C.hair, if key == best then 2 else 1, if key == best then 0 else 0.3)
		local iconBox = frame(card, { Size = UDim2.new(1, 0, 0, if P then 64 else 84), Position = UDim2.fromOffset(0, if P then 6 else 10) })
		if p.item then
			-- an item product: its 3D preview / icon and its name
			local slot, id = p.item[1], p.item[2]
			local okP, ItemPreview = pcall(function()
				return require(script.Parent:WaitForChild("ItemPreview") :: any)
			end)
			local shown = false
			if okP and (slot == "Wing" or slot == "Doors") then
				local okA, pv = pcall(ItemPreview.attach, iconBox, slot, if slot == "Wing" then { WingFinish = id } else { DoorStyle = id })
				shown = okA and pv ~= nil
			end
			if not shown then
				ShopIcons.draw(if slot == "Engine" then "engine" else "crate", iconBox, if P then 40 else 52, Color3.fromRGB(255, 196, 64))
			end
			local Config = require(UIKit.Shared:WaitForChild("Config") :: any)
			local item = Config.findCosmetic(slot, id)
			label(card, string.upper(item and item.name or id), if P then 13 else 16, F.display, Color3.fromRGB(255, 196, 64), {
				Name = "Amount", TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0, 1), TextTruncate = Enum.TextTruncate.AtEnd,
				Size = UDim2.new(1, -8, 0, if P then 22 else 28), Position = UDim2.new(0, 4, 1, -(btnH + (if P then 14 else 20))),
			})
		else
		if p.icon then
			-- the pack's own art (2026-10-27, user: "update cash uis for each cash option using astra
			-- image gen"): the pile grows with the pack, so every card's image is the same size
			local s = math.min(cardW - 12, iconBox.Size.Y.Offset)
			UIKit.new("ImageLabel", {
				Name = "Art", Image = p.icon, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s, s),
			}, iconBox)
		else
		-- bigger pack, bigger icon
		local iconS = math.floor((if P then 34 else 44) * (1 + (i - 1) * 0.22))
		ShopIcons.draw("cash", iconBox, iconS, CASH_GREEN)
		end
		label(card, UIKit.commas(p.cash), if P then 17 else 22, F.display, CASH_GREEN, { -- the big dollar icon is above it
			Name = "Amount", TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0, 1),
			Size = UDim2.new(1, 0, 0, if P then 22 else 28), Position = UDim2.new(0, 0, 1, -(btnH + (if P then 14 else 20))),
			TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.6,
		})
		end
		local b = self.shell.button(card, {
			name = "Robux_" .. key, style = "secondary", size = UDim2.new(1, -(if P then 16 else 24), 0, btnH),
			anchor = Vector2.new(0.5, 1), pos = UDim2.new(0.5, 0, 1, -(if P then 8 else 12)),
			onActivate = function()
				Garage.promptProduct(key)
			end,
		})
		local row = frame(b, { Size = UDim2.fromScale(1, 1) })
		list(row, "x", 5, Enum.HorizontalAlignment.Center)
		local ic = ShopIcons.draw("robux", row, if P then 15 else 17, C.silver)
		ic.LayoutOrder = 1
		-- the player's own (regional / price-test) price, read at runtime; just the icon until it arrives
		local priceL = label(row, "", if P then 13 else 15, F.display, C.silver, { Name = "Price", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		RobuxPrices.bind(priceL, key)
		UIKit.style(b)
		table.insert(buttons, b)
	end
	local bottom = inset + cardH + inset
	if self.freeOpen then
		-- FREE REWARD: a full-width green button under the packs -> the FREE REWARD popup
		local fh = (if P then 38 else 46)
		local y = (if #packs > 0 then inset + cardH + (if P then 8 else 10) else inset)
		local fb = self.shell.button(body, {
			name = "FreeReward", style = "primary", accent = false, size = UDim2.fromOffset(W - inset * 2, fh), pos = UDim2.fromOffset(inset + 2, y),
			onActivate = function()
				PanelHost.open("Free")
			end,
		})
		local content = frame(fb, { Size = UDim2.fromScale(1, 1) })
		list(content, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local ic = ShopIcons.draw("daily", content, math.floor(fh * 0.6), C.charcoal)
		ic.LayoutOrder = 1
		label(content, "FREE REWARD", if P then 15 else 18, F.display, C.charcoal, { AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
		UIKit.style(fb)
		table.insert(buttons, fb)
		bottom = y + fh + inset
	end
	body.CanvasSize = UDim2.fromOffset(0, bottom)
	UIKit.linkH(buttons)
	ui.defaultButton = buttons[1] or self.shell.close
end

return CashPanel
