--!strict
-- AuroraTrial: the client side of the free Aurora test drive (Server/Services/TrialService;
-- 2026-10-24, user: "the free test drive with the Aurora offer").
--   * Auto start: once per server session, after AUTO_AFTER seconds of free driving
--     (ClientMode "Driving", tutorial done, no panel open, not cuffed / arrested, not just
--     busted) it asks the server (remote AuroraTrial "auto"; the server re-checks everything).
--   * TRY: the chip on the shop's ROADSTER AURORA card (Garage.trialChip) calls try().
--   * While it runs: a small ring at the right edge (screen y 0.42, clear of the cash bar, the
--     minimap row and the touch buttons): the pass art in the middle, ticks for the time left in
--     the aurora colours, the seconds under it. Tapping the ring opens the pass prompt.
--   * When the server ends it with offer = true (time up, car removed / recalled): ONE compact
--     offer card per session as soon as the player is free again (world, no panel, not cuffed):
--     the pass art, the live price (UI/RobuxPrices) on BUY (MarketplaceService
--     :PromptGamePassPurchase, ShopService grants + equips the set) and an X. It closes itself
--     after OFFER_LIFE s. Owners never see either (the server sends AuroraTrial = nil for them).
--   * Never moves the camera, never covers the cash bar.
-- Studio: Shift+T starts a 20 s dev trial (owners too); LocalPlayer.RoadsterTrialTest:Invoke(
-- "dev" | "offer" | "state").
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local RobuxPrices = require(script.Parent:WaitForChild("RobuxPrices"))
local Net = require(UIKit.Shared:WaitForChild("Net"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.new

local AuroraTrial = {}

local KEY = "Premium"
local AUTO_AFTER = 25 -- seconds of free driving before the auto start
local AUTO_TRIES = 3 -- a refused auto start asks again 10 s later, at most this often
local BUSTED_QUIET = 8 -- no start / offer within this many seconds of a Busted event
local OFFER_LIFE = 20
local TICKS = 30
local AURORA_A = Color3.fromRGB(80, 255, 190)
local AURORA_B = Color3.fromRGB(170, 110, 255)
local INK = Color3.fromRGB(10, 13, 19)

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local ring: any = nil -- { root, ticks, secs, lastLit }
local offer: GuiObject? = nil
local offerPending = false
local offerShown = false
local driveTime = 0
local autoTries = 0
local lastBusted = -math.huge
local PanelHost: any = nil

local function panelHost(): any
	if not PanelHost then
		local m = script.Parent:FindFirstChild("PanelHost")
		local ok, mod = pcall(function()
			return if m then require(m :: ModuleScript) :: any else nil
		end)
		PanelHost = if ok then mod else nil
	end
	return PanelHost
end

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

local function phone(): boolean
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(1920, 1080)
	return math.min(v.X, v.Y) < 500
end

local function panelOpen(): boolean
	local P = panelHost()
	local ok, cur = pcall(function()
		return P and P.current and P.current()
	end)
	return ok and cur ~= nil
end

-- free in the world: no arrest, no busted screen, no panel, world mode
local function free(modeOk: (string?) -> boolean): boolean
	if not modeOk(player:GetAttribute("ClientMode")) then
		return false
	end
	if player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
		return false
	end
	if os.clock() - lastBusted < BUSTED_QUIET then
		return false
	end
	return not panelOpen()
end

local function hue(k: number): Color3
	return AURORA_A:Lerp(AURORA_B, k)
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = new("ScreenGui", {
		Name = "RoadsterAuroraTrial", ResetOnSpawn = false, DisplayOrder = 51,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

local function promptPass()
	local p = ProgressConfig.Passes and ProgressConfig.Passes[KEY]
	if p and p.id > 0 then
		pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, p.id)
		end)
	end
end

---------------------------------------------------------------------------------------------
-- Countdown ring
---------------------------------------------------------------------------------------------
local function hideRing()
	if ring then
		ring.root:Destroy()
		ring = nil
	end
end

local function showRing()
	if ring then
		return
	end
	local g = ensureGui()
	local d = if phone() then 54 else 68
	local root = new("TextButton", {
		Name = "TrialRing", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
		Size = UDim2.fromOffset(d, d + 14), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.42, 0),
		Selectable = false,
	}, g)
	local disc = UIKit.circle(root, d - 4, { BackgroundTransparency = 0.15, BackgroundColor3 = INK })
	disc.AnchorPoint, disc.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 2)
	stroke(disc, Color3.fromRGB(16, 19, 24), 2)
	local _, ticks = UIKit.tickRing(disc, d - 8, TICKS, math.max(2, math.floor(d * 0.05)), math.max(5, math.floor(d * 0.11)))
	local icon = (ProgressConfig.Passes[KEY] :: any).icon
	if type(icon) == "string" and icon ~= "" then
		new("ImageLabel", {
			Name = "Art", BackgroundTransparency = 1, Image = icon, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.62, 0.62),
		}, disc)
	end
	local pill = frame(root, {
		Name = "Secs", BackgroundTransparency = 0.1, BackgroundColor3 = INK, AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(math.floor(d * 0.62), 18),
	})
	corner(pill, "full")
	local st = stroke(pill, Color3.new(1, 1, 1), 1.5)
	new("UIGradient", { Color = ColorSequence.new(AURORA_A, AURORA_B) }, st)
	local secs = label(pill, "", 13, F.display, C.silver, { Size = UDim2.fromScale(1, 1) })
	local sc = new("UIScale", {}, root)
	root.Activated:Connect(promptPass)
	ring = { root = root, ticks = ticks, secs = secs, scale = sc, lastS = -1 }
end

local function stepRing()
	local untilT = player:GetAttribute("AuroraTrialUntil")
	if type(untilT) ~= "number" or player:GetAttribute("ClientMode") == "Menu" then
		hideRing()
		return
	end
	showRing()
	local left = math.max(0, untilT - workspace:GetServerTimeNow())
	if ring.untilT ~= untilT then
		ring.untilT, ring.total = untilT, math.max(1, math.ceil(left - 0.05)) -- 60 s (Studio dev: 20)
	end
	local total = ring.total
	local s = math.ceil(left)
	if s ~= ring.lastS then
		ring.lastS = s
		ring.secs.Text = tostring(s)
		local lit = math.ceil(left / total * TICKS)
		for i, t in ring.ticks do
			if i <= lit then
				t.BackgroundColor3 = hue((i - 1) / (TICKS - 1))
				t.BackgroundTransparency = 0
			else
				t.BackgroundColor3 = C.hair
				t.BackgroundTransparency = 0.5
			end
		end
		if s <= 5 and s > 0 then
			ring.scale.Scale = 1.12
			UIKit.tween(ring.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end
end

---------------------------------------------------------------------------------------------
-- Offer card
---------------------------------------------------------------------------------------------
local function closeOffer()
	if offer then
		offer:Destroy()
		offer = nil
	end
	pcall(ContextActionService.UnbindAction, ContextActionService, "RoadsterAuroraOffer")
	if GuiService.SelectedObject and not GuiService.SelectedObject:IsDescendantOf(player.PlayerGui) then
		GuiService.SelectedObject = nil
	end
end

local function showOffer()
	if offer then
		return
	end
	offerShown = true
	local g = ensureGui()
	local P = phone()
	local w = if P then 230 else 300
	local artH = if P then 104 else 140
	local bh = if P then 40 else 50
	local h = artH + bh + (if P then 26 else 34)
	local card = frame(g, {
		Name = "TrialOffer", BackgroundTransparency = 0.06, BackgroundColor3 = INK, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(w, h), Active = true,
	})
	card.ZIndex = 1
	offer = card
	corner(card, 16)
	local st = stroke(card, Color3.new(1, 1, 1), 2)
	new("UIGradient", { Color = ColorSequence.new(AURORA_A, AURORA_B), Rotation = 30 }, st)
	local scale = new("UIScale", { Scale = 0.85 }, card)
	UIKit.tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local icon = (ProgressConfig.Passes[KEY] :: any).icon
	if type(icon) == "string" and icon ~= "" then
		new("ImageLabel", {
			Name = "Art", BackgroundTransparency = 1, Image = icon, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.new(1, -24, 0, artH),
		}, card)
	end
	-- X (top right)
	local xs = if P then 30 else 36
	local x = new("TextButton", {
		Name = "Close", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 0.1,
		BackgroundColor3 = Color3.fromRGB(28, 32, 38), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(xs, xs), ZIndex = 3,
	}, card)
	corner(x, "full")
	stroke(x, Color3.fromRGB(16, 19, 24), 2)
	local cr = UIKit.cross(x, math.floor(xs * 0.42), 3, C.silver)
	cr.ZIndex = 4
	x.Activated:Connect(function()
		UIKit.sound("back", x)
		closeOffer()
	end)
	-- BUY: Robux icon + the live price
	local buy = new("TextButton", {
		Name = "Buy", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(1, -28, 0, bh), ZIndex = 3,
	}, card)
	corner(buy, "full")
	new("UIGradient", { Color = ColorSequence.new(AURORA_A, AURORA_B) }, buy)
	stroke(buy, Color3.fromRGB(16, 19, 24), 2)
	local row = frame(buy, { Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	UIKit.list(row, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ic = ShopIcons.draw("robux", row, math.floor(bh * 0.5), INK)
	ic.LayoutOrder = 1
	local price = label(row, "", if P then 18 else 22, F.display, INK, {
		AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 4,
	})
	RobuxPrices.bind(price, KEY)
	buy.Activated:Connect(function()
		UIKit.sound("confirm", buy)
		promptPass()
	end)
	-- gamepad: A buys, B closes (above the drive actions while the card is up)
	ContextActionService:BindActionAtPriority("RoadsterAuroraOffer", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		if input.KeyCode == Enum.KeyCode.ButtonA then
			promptPass()
		else
			closeOffer()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB)
	task.delay(OFFER_LIFE, function()
		if offer == card then
			closeOffer()
		end
	end)
end

---------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------
-- The TRY chip shows while this is true: not used this session, not an owner, car in the world.
function AuroraTrial.canTry(): boolean
	if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).Enabled then
		return false -- ([MAPS] Testing Server: no Robux offers)
	end
	return player:GetAttribute("AuroraTrial") == "ready" and myCar() ~= nil
end

function AuroraTrial.try()
	if not AuroraTrial.canTry() then
		return
	end
	Net.send("AuroraTrial", "try")
	local P = panelHost()
	if P and P.close then
		pcall(P.close) -- back to the world to see the car
	end
end

local function driving(mode: string?): boolean
	return mode == "Driving"
end
local function inWorld(mode: string?): boolean
	return mode == "Driving" or mode == "OnFoot"
end

local function tick(dt: number)
	-- auto start
	if player:GetAttribute("AuroraTrial") == "ready" and autoTries < AUTO_TRIES
		and player:GetAttribute("TutorialActive") ~= true and free(driving) then
		driveTime += dt
		if driveTime >= AUTO_AFTER then
			autoTries += 1
			driveTime = AUTO_AFTER - 10
			Net.send("AuroraTrial", "auto")
		end
	end
	-- the offer once the player is free again
	if offerPending and not offer then
		if player:GetAttribute("AuroraTrial") == nil then
			offerPending = false -- bought (owner now)
		elseif free(inWorld) then
			offerPending = false
			showOffer()
		end
	end
end

function AuroraTrial:Start()
	Net.listen("Event", function(ev: any)
		if type(ev) ~= "table" then
			return
		end
		if ev.type == "Busted" then
			lastBusted = os.clock()
		elseif ev.type == "AuroraTrialEnd" then
			hideRing()
			if ev.offer == true and not offerShown then
				offerPending = true
			end
		end
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(p, _, purchased)
		if p == player and purchased then
			offerPending = false
			closeOffer()
		end
	end)
	player:GetAttributeChangedSignal("AuroraTrialUntil"):Connect(function()
		if player:GetAttribute("AuroraTrialUntil") == nil then
			hideRing()
		end
	end)
	task.spawn(function()
		local acc = 0
		RunService.Heartbeat:Connect(function(dt)
			if ring or type(player:GetAttribute("AuroraTrialUntil")) == "number" then
				stepRing()
			end
			acc += dt
			if acc >= 1 then
				pcall(tick, acc)
				acc = 0
			end
		end)
	end)
	if RunService:IsStudio() then
		UserInputService.InputBegan:Connect(function(input, gp)
			if not gp and input.KeyCode == Enum.KeyCode.T and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
				Net.send("AuroraTrial", "dev")
			end
		end)
		local hook = Instance.new("BindableFunction")
		hook.Name = "RoadsterTrialTest"
		hook.OnInvoke = function(cmd: string)
			if cmd == "dev" then
				Net.send("AuroraTrial", "dev")
			elseif cmd == "offer" then
				offerShown = false
				closeOffer()
				showOffer()
			end
			return {
				state = player:GetAttribute("AuroraTrial"), untilT = player:GetAttribute("AuroraTrialUntil"),
				driveTime = driveTime, autoTries = autoTries, offerPending = offerPending, offerShown = offerShown,
				ring = ring ~= nil, offer = offer ~= nil,
			}
		end
		hook.Parent = player
	end
end

return AuroraTrial
