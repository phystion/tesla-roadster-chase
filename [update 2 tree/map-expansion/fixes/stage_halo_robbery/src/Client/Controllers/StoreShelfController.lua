--!strict
--[[
	StoreShelfController: a shop's things on its shelves, on this client (STORES 2, 2026-11-23, contract S1). User
	(2026-11-23, after playing the Downtown store): "Make it so that players caln pick things off shelves up to x amount
	of items ... if you collect up to all the items you get 50% more of whatever we set ... so lets say its 8 items, then
	its 1/8th per each item". The floors are Shared/StoreShops', the rules Services/BankHeistService's (the server decides
	every take), where a body can take from Shared/StoreGuard.canTake.

	ONE SHOP AT A TIME: the nearest place of Shared/BankHeist.Places that names a `shop`, within DRAW studs of the camera
	(looked at every PICK s). Nothing is built until the camera first comes that near to one; another shop taking over,
	or the shop's frame part going or moving, destroys everything drawn (one folder) and builds the new one's.
	Drawn here, for this player only (nothing of it is in the place or replicated; each player has their own shelves):
	  * THE N THINGS: each at its spot (an item on a shelf's face stands Take.Out in front of it on a small ledge; one on
	    a counter's or a case's top stands on it). What each looks like is StoreShops.Kinds[kind]: one of
	    Controllers/BankHeistController's item drawings (the podium items of the old stores and the banks: they exist),
	    Take.Size big, turning slowly, with NO light; or a clone of a vetted prop template from
	    ReplicatedStorage.RoadsterAssets.StoreProps on a gold tray (no template on this client: the drawing instead).
	    Shown while the shop is ready for me (not on its wait, no getaway of mine running) and I have not taken it.
	  * THE PROMPT of each thing I could take: Roblox's own ProximityPrompt, default style, the one word Take.Word
	    ("Steal") as its ActionText, ObjectText empty (STORES 3 2026-11-24; the user: "make it so the e, or thing we use
	    says "Steal" on it too"); keyboard E, gamepad X, a tap or a click on it. ITS HOLD (STORES 3 2026-11-24; the user:
	    "the e timer should be a little faster initially and then instant for all the others") is
	    StoreShops.holdFor(shop, my StoreTaken mask): the first thing of a visit Take.FirstShare x All / N, every later
	    one 0 (a press); written to each prompt only when it changes, the frame the mask changes. Enabled only while
	    StoreGuard.canTake says my body is within Take.Reach of it on its shelf's open side with no shelf between, I am
	    on foot, in no quest, not in the guard's arms. Its Triggered -> remote StoreTake(n); if the thing is still there
	    RETRY s later and the prompt still on, the same remote ONCE more (a later take the server refuses only until its
	    0.2 s sampler has seen me in reach). With Take.WalkUp = true there is no prompt: standing there for the same hold
	    sends the same remote.
	  * THE READOUT at the top centre while I am inside a ready shop or hold something of it: N pips (gold = taken) and
	    what leaving now would pay (BankHeist.pay; the cash icon and the number). No words.
	  * A BAG on the back of every player near who holds something of this shop (BankHeistController's cash bag drawing,
	    bigger with every thing taken, no light).
	  * the wait: nothing here (Controllers/BankHeistController stands the time left over the till, as it did over the
	    podium).
	While I am inside a shop's building the player attribute StoreInside (this client's own, not replicated) is its id:
	Controllers/OnFootController does not ENTER or RIDE a car through the shop's wall then (E / X are the take's keys).
	Sounds (the game's own UI sounds, no new upload): a take = "ring", a note higher with each one; everything taken
	back by the guard = "error".
	HALO ROBBERY 2026-11-25 (contract S4b): a shop whose StoreShops row carries `lamps` (Halo City's two) is lit by this
	client: its room lamps made within 300 of it and destroyed beyond 320 (shopLampsStep, at the PICK cadence). The
	nine have no `lamps`: nothing of it runs for them.
	API (tests): StoreShelfController.debug() -> { place, shown (things drawn), prompts (enabled), taken, pay, inside, bags,
	hold (STORES 3 2026-11-24: the hold the prompts carry now) }.
	WHOSE: taking things off shelves and the pay by the count are the user's; the hold prompt (their bank's item is a
	walk-up take), every size, colour and number here are the S1 agent's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local BankHeist = require(Shared:WaitForChild("BankHeist"))
local StoreShops = require(Shared:WaitForChild("StoreShops"))
local StoreGuard = require(Shared:WaitForChild("StoreGuard"))

local player = Players.LocalPlayer
local StoreShelfController = {}

local T = StoreShops.Take
local DRAW = 120 -- studs from a shop's frame inside which this client draws its things
local PICK = 0.5 -- s between looks for the nearest shop
local SWAP = 20 -- another shop takes over only when it is nearer by this
local GOLD = Color3.fromRGB(236, 190, 80)
local GOLD_LINE = Color3.fromRGB(118, 95, 40) -- (a stroke is a darker shade of what it goes round)
local EMPTY = Color3.fromRGB(38, 43, 50)
local EMPTY_LINE = Color3.fromRGB(19, 22, 25)
local LEDGE = Color3.fromRGB(46, 48, 54)
local HUD_TOP = 76 -- px under the safe area's top (under the chase bar's band, over RUN)
local BAG_BASE, BAG_STEP = 0.7, 0.09 -- the bag's size: BASE + STEP a thing
local RETRY = 0.35 -- STORES 3 2026-11-24: s after a press with the thing still there: the remote once more

type Slot = {
	index: number,
	at: Vector3, -- where the thing is drawn (world)
	anchor: Attachment, -- its prompt's place
	prompt: ProximityPrompt?,
	draw: any?, -- a BankHeistController ITEMS kind (build / show / spin)
	item: any?, -- what its build returned
	parts: { BasePart }?, -- a prop clone's parts and its ledge / tray (shown by Transparency)
	see: { number }?, -- those parts' own Transparency
	shown: boolean,
	on: boolean, -- the prompt's Enabled as written last
	hold: number, -- STORES 3 2026-11-24: the prompt's HoldDuration as written last
	sentAt: number?, -- STORES 3 2026-11-24: when its Triggered sent StoreTake (nil = not waiting)
	retried: boolean, -- STORES 3 2026-11-24: the one retry is spent
}

local cur: any = nil -- the place drawn
local shop: any = nil
local origin: CFrame? = nil
local fx: Folder? = nil
local slots: { Slot } = {}
local lastPick = -math.huge
local items: any = nil -- BankHeistController.ITEMS
local gui: ScreenGui? = nil
local pips: { any } = {}
local pipsFor = 0
local payLabel: TextLabel? = nil
local payShown = -1
local scaleObj: UIScale? = nil
local lastMask = 0
local inside: string? = nil
local standAt: { [number]: number } = {} -- (WalkUp) since when I have stood within reach of each thing
local askedAt = 0
local bags: { [Player]: any } = {}
local bagScan = 0
local state = { shown = 0, prompts = 0, taken = 0, pay = 0, bags = 0, hold = 0 } -- (hold: STORES 3 2026-11-24)
local warnedAt = 0

-- HALO ROBBERY 2026-11-25 BEGIN (contract S4b): A CLIENT-LIT SHOP'S ROOM LAMPS. A shop of Shared/StoreShops that carries
-- `lamps` (Halo City's two: their buildings lay no Light, for the phone light cap round Halo City) is lit by THIS client:
-- its lamps are made once when the camera comes within LAMP_R of the shop's frame and destroyed when it is beyond
-- LAMP_R + LAMP_SWAP (or the frame part is gone), at the PICK cadence: no per-frame work, any number of such shops at once
-- (their counts are small: 3 each). Each lamp is the builder's own down cone (SpotLight, Face Bottom, no shadows) at
-- (u, y over the floor, d) of the shop's frame, its angle, range and brightness (store_floors.lua's, turned up as
-- tools/s1_brighten.lua turns every built shop's: x 2.6, at most 3.2); `cool` = the builder's cool colour. A shop
-- without `lamps` (the nine) has nothing here and lays its own, as before.
local LAMP_R = 300 -- studs (reports/S4_design.md 4.4: its lit windows come on well before you reach it)
local LAMP_SWAP = 20 -- studs more before they go again (standing at the edge never makes and destroys them by turns)
local LAMP_WARM, LAMP_COOL = Color3.fromRGB(255, 244, 226), Color3.fromRGB(210, 220, 255) -- (the bank builder's downLamp / cool)
local shopLamps: { [string]: Folder } = {}
local function shopLampsStep(pos: Vector3)
	for _, place in BankHeist.Places do
		local S = place.shop and StoreShops.Shops[place.shop]
		local list = S and S.lamps
		if not list then
			continue
		end
		local o = BankHeist.origin(place)
		local have = shopLamps[place.id]
		local dist = if o then (pos - o.Position).Magnitude else math.huge
		if have and (not o or have.Parent == nil or dist > LAMP_R + LAMP_SWAP) then
			have:Destroy()
			shopLamps[place.id] = nil
		elseif not have and o and dist < LAMP_R then
			local folder = Instance.new("Folder")
			folder.Name = "StoreLamps_" .. place.id
			local holder = Instance.new("Part")
			holder.Name = "Lamps"
			holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
			holder.Transparency = 1
			holder.Size = Vector3.new(0.2, 0.2, 0.2)
			holder.CFrame = o
			holder.Parent = folder
			for i, l in list do
				local a = Instance.new("Attachment")
				a.Name = "Lamp" .. i
				a.Parent = holder
				a.WorldCFrame = CFrame.new(BankHeist.toWorld(o, l.u, l.y, l.d)) -- (upright: the cone shines straight down)
				local s = Instance.new("SpotLight")
				s.Face = Enum.NormalId.Bottom
				s.Angle, s.Range, s.Brightness, s.Shadows = l.angle, l.range, l.bright, false
				s.Color = if l.cool then LAMP_COOL else LAMP_WARM
				s.Parent = a
			end
			folder.Parent = workspace
			shopLamps[place.id] = folder
		end
	end
end
-- HALO ROBBERY 2026-11-25 END

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function sound(kind: string, pitch: number?)
	local S = lazy("UI", "UISounds")
	if S and S.play then
		pcall(S.play, kind, pitch)
	end
end

local function plain(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color, p.Material = color, material
	p.Transparency = 1
	p.Parent = parent
	return p
end

-- a drawing of BankHeistController's, `size` big, with no light (its `light` field becomes a stand-in its show can write)
local function drawing(folder: Instance, kind: string, size: number): (any?, any?)
	local K = items and items[kind]
	if not K then
		return nil, nil
	end
	local ok, it = pcall(K.build, folder, { size = size })
	if not ok or type(it) ~= "table" then
		return nil, nil
	end
	local light = it.light
	if typeof(light) == "Instance" then
		light:Destroy()
		it.light = { Enabled = false }
	end
	return K, it
end

-- some parts' box in world axes: its middle (as a CFrame turned as the world is) and its size (the builder's worldBox:
-- the same for every model, whatever its pivot or PrimaryPart)
local function worldBox(parts: { BasePart }): (CFrame, Vector3)
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, p in parts do
		local c, s = p.CFrame, p.Size / 2
		local e = Vector3.new(
			math.abs(c.XVector.X) * s.X + math.abs(c.YVector.X) * s.Y + math.abs(c.ZVector.X) * s.Z,
			math.abs(c.XVector.Y) * s.X + math.abs(c.YVector.Y) * s.Y + math.abs(c.ZVector.Y) * s.Z,
			math.abs(c.XVector.Z) * s.X + math.abs(c.YVector.Z) * s.Y + math.abs(c.ZVector.Z) * s.Z
		)
		lo, hi = lo:Min(c.Position - e), hi:Max(c.Position + e)
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end

-- a clone of a prop template, `fit` studs across its widest side, its foot on `foot` (world), turned as the frame is
local function propClone(folder: Instance, name: string, fit: number, foot: Vector3, rot: CFrame): { BasePart }?
	local assets = ReplicatedStorage:FindFirstChild("RoadsterAssets")
	local props = assets and assets:FindFirstChild("StoreProps")
	local src = props and props:FindFirstChild(name)
	if not src then
		return nil
	end
	local m = src:Clone()
	local model: Model
	if m:IsA("Model") then
		model = m
	elseif m:IsA("BasePart") then
		model = Instance.new("Model")
		m.Parent = model
	else
		m:Destroy()
		return nil
	end
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
			parts[#parts + 1] = d
		elseif d:IsA("LuaSourceContainer") or d:IsA("Light") or d:IsA("Sound") or d:IsA("ClickDetector") or d:IsA("ProximityPrompt") then
			d:Destroy()
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil
	end
	local _, size = worldBox(parts)
	local widest = math.max(size.X, size.Y, size.Z)
	if widest > 1e-3 then
		model:ScaleTo(model:GetScale() * fit / widest)
	end
	local cf, sized = worldBox(parts)
	model:PivotTo((CFrame.new(foot + Vector3.new(0, sized.Y / 2, 0)) * rot) * cf:ToObjectSpace(model:GetPivot()))
	model.Name = name
	model.Parent = folder
	return parts
end

local function showSlot(s: Slot, on: boolean)
	if s.shown == on then
		return
	end
	s.shown = on
	if s.draw and s.item then
		s.draw.show(s.item, on)
	end
	local parts, see = s.parts, s.see
	if parts and see then
		for k, p in parts do
			p.Transparency = if on then see[k] else 1
		end
	end
end

local function clear()
	if fx then
		fx:Destroy()
	end
	fx = nil
	cur, shop, origin = nil, nil, nil
	table.clear(slots)
	table.clear(standAt)
	for _, b in bags do
		if b.folder then
			b.folder:Destroy()
		end
	end
	table.clear(bags)
	state.shown, state.prompts, state.bags = 0, 0, 0
end

local function build(place: any, o: CFrame)
	local BHC = lazy("Controllers", "BankHeistController")
	items = BHC and BHC.ITEMS
	local folder = Instance.new("Folder")
	folder.Name = "StoreShelfFx"
	folder.Parent = workspace
	fx = folder
	cur, origin = place, o
	shop = StoreShops.Shops[place.shop]
	local rot = o - o.Position
	local hold = StoreShops.holdFor(shop, 0) -- STORES 3 2026-11-24 (step writes the mask's own hold from the first frame)
	-- one unseen part holds every thing's prompt, each on its own Attachment at the thing's spot (no part a thing)
	local holder = plain(folder, "Prompts", Vector3.new(0.4, 0.4, 0.4), o, GOLD, Enum.Material.SmoothPlastic)
	for i, it in shop.items do
		local onFace = it.nu ~= 0 or it.nd ~= 0
		local out = if onFace then T.Out else 0
		local at = BankHeist.toWorld(o, it.u + out * it.nu, it.y, it.d + out * it.nd)
		local foot = at - Vector3.new(0, T.Size, 0)
		local anchor = Instance.new("Attachment")
		anchor.Name = "Thing" .. i
		anchor.Parent = holder
		anchor.WorldPosition = at -- (after parenting: set before it, the world position is taken as a local one)
		local s: Slot = { index = i, at = at, anchor = anchor, prompt = nil, draw = nil, item = nil, parts = nil, see = nil, shown = false, on = false, hold = hold, sentAt = nil, retried = false }
		local extra: { BasePart } = {}
		if onFace then
			-- the ledge it stands on: out of the shelf's face, under its foot (the frame's X = u, -Z = d)
			local wide = if it.nu ~= 0 then Vector3.new(T.Out + 0.5, 0.12, 1.5) else Vector3.new(1.5, 0.12, T.Out + 0.5)
			local mid = BankHeist.toWorld(o, it.u + (out - 0.2) / 2 * it.nu + 0.25 * it.nu, it.y - T.Size - 0.06, it.d + (out - 0.2) / 2 * it.nd + 0.25 * it.nd)
			extra[#extra + 1] = plain(folder, "Ledge" .. i, wide, CFrame.new(mid) * rot, LEDGE, Enum.Material.Metal)
		end
		local K = StoreShops.Kinds[it.kind] or { draw = shop.gold }
		local cloned: { BasePart }? = nil
		if K.prop then
			cloned = propClone(folder, K.prop, K.fit or 1.4, foot + Vector3.new(0, 0.1, 0), rot)
			if cloned then
				-- on a gold tray, so it reads as one of the things to take whatever the prop's own colours
				local tray = plain(folder, "Tray" .. i, Vector3.new(0.1, (K.fit or 1.4) + 0.3, (K.fit or 1.4) + 0.3), CFrame.new(foot + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2), GOLD, Enum.Material.Metal)
				tray.Shape = Enum.PartType.Cylinder
				extra[#extra + 1] = tray
				for _, p in cloned do
					extra[#extra + 1] = p
				end
			end
		end
		if not cloned then
			s.draw, s.item = drawing(folder, K.draw or shop.gold, T.Size)
			if not s.draw then
				s.draw, s.item = drawing(folder, shop.gold, T.Size)
			end
		end
		if #extra > 0 then
			local see: { number } = {}
			for k, p in extra do
				see[k] = if p.Name:sub(1, 5) == "Ledge" or p.Name:sub(1, 4) == "Tray" then 0 else p.Transparency
				p.Transparency = 1
			end
			s.parts, s.see = extra, see
		end
		if not T.WalkUp then
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "Take"
			pr.Style = Enum.ProximityPromptStyle.Default
			pr.ActionText = T.Word -- STORES 3 2026-11-24 ("Steal": the one word, StoreShops.Take.Word)
			pr.ObjectText = ""
			pr.HoldDuration = hold
			pr.KeyboardKeyCode = Enum.KeyCode.E
			pr.GamepadKeyCode = Enum.KeyCode.ButtonX
			pr.MaxActivationDistance = T.Reach + 3
			pr.RequiresLineOfSight = false -- (the rule is StoreGuard.canTake, from my body: `Enabled` below)
			pr.ClickablePrompt = true
			pr.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
			pr.Enabled = false
			pr.Parent = anchor
			pr.Triggered:Connect(function(who)
				if who == player then
					Net.send("StoreTake", i)
					s.sentAt, s.retried = os.clock(), false -- STORES 3 2026-11-24 (the one retry: step)
				end
			end)
			s.prompt = pr
		end
		slots[i] = s
	end
end

-- which shop to draw, with the camera at `pos` (BankHeistController's rule, for the places that are shops)
local function isShop(p: any): boolean
	return p.shop ~= nil
end
local function pick(pos: Vector3)
	local place, o, dist = BankHeist.nearest(pos, DRAW, isShop)
	local c = cur
	if c then
		local mine = BankHeist.origin(c)
		if mine and mine == origin then
			if not place or place == c then
				return
			end
			local d = (pos - mine.Position).Magnitude
			if d < DRAW and dist and dist > d - SWAP then
				return
			end
		end
		clear()
	end
	if place and o then
		build(place, o)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- the readout
---------------------------------------------------------------------------------------------------------------------
local function hudMake(n: number): boolean
	local g = gui
	if g and g.Parent and pipsFor == n then
		return true
	end
	if g then
		g:Destroy()
	end
	gui, payLabel, scaleObj = nil, nil, nil
	table.clear(pips)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return false
	end
	local sg = Instance.new("ScreenGui")
	sg.Name = "StoreBag"
	sg.ResetOnSpawn = false
	sg.Enabled = false
	sg.DisplayOrder = 48
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, HUD_TOP)
	row.Size = UDim2.fromOffset(0, 26)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Active = false
	local sc = Instance.new("UIScale")
	sc.Parent = row
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 5)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	for i = 1, n do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. i
		pip.LayoutOrder = i
		pip.Size = UDim2.fromOffset(16, 16)
		pip.BorderSizePixel = 0
		pip.BackgroundColor3 = EMPTY
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = pip
		local line = Instance.new("UIStroke")
		line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		line.Thickness = 2
		line.Color = EMPTY_LINE
		line.Parent = pip
		-- (depth: the lower third a shade darker)
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.BorderSizePixel = 0
		shade.AnchorPoint = Vector2.new(0, 1)
		shade.Position = UDim2.fromScale(0, 1)
		shade.Size = UDim2.new(1, 0, 0, 5)
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		shade.BackgroundTransparency = 0.78
		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UDim.new(0, 4)
		sCorner.Parent = shade
		shade.Parent = pip
		pip.Parent = row
		pips[i] = { frame = pip, line = line, on = false }
	end
	local gap = Instance.new("Frame")
	gap.Name = "Gap"
	gap.LayoutOrder = n + 1
	gap.BackgroundTransparency = 1
	gap.Size = UDim2.fromOffset(6, 1)
	gap.Parent = row
	-- what leaving now would pay: the game's own cash row (the dollar icon + the number)
	local SI = lazy("UI", "ShopIcons")
	local made = false
	if SI and SI.money then
		local ok, money, value = pcall(SI.money, row, 0, 18, GOLD)
		if ok and money then
			(money :: any).LayoutOrder = n + 2
			payLabel = value
			if value then
				local line = Instance.new("UIStroke")
				line.Color = GOLD_LINE
				line.Thickness = 2
				line.Parent = value
			end
			made = true
		end
	end
	if not made then
		local t = Instance.new("TextLabel")
		t.Name = "Pay"
		t.LayoutOrder = n + 2
		t.BackgroundTransparency = 1
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, 24)
		t.Font = Enum.Font.Michroma
		t.TextSize = 18
		t.TextColor3 = GOLD
		t.Text = "0"
		local line = Instance.new("UIStroke")
		line.Color = GOLD_LINE
		line.Thickness = 2
		line.Parent = t
		t.Parent = row
		payLabel = t
	end
	row.Parent = sg
	sg.Parent = pg
	gui, scaleObj, pipsFor, payShown = sg, sc, n, -1
	return true
end

local function commas(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function hud(on: boolean, n: number, mask: number, pay: number)
	if not on then
		if gui and gui.Enabled then
			gui.Enabled = false
		end
		return
	end
	if not hudMake(n) then
		return
	end
	local g = gui :: ScreenGui
	for i, pip in pips do
		local have = bit32.band(mask, bit32.lshift(1, i - 1)) ~= 0
		if pip.on ~= have then
			pip.on = have
			pip.frame.BackgroundColor3 = if have then GOLD else EMPTY
			pip.line.Color = if have then GOLD_LINE else EMPTY_LINE
		end
	end
	if payShown ~= pay and payLabel then
		payShown = pay
		payLabel.Text = commas(pay)
	end
	local sc = scaleObj
	if sc then
		local k = math.clamp(g.AbsoluteSize.Y / 720, 0.8, 1.3)
		if math.abs(sc.Scale - k) > 0.01 then
			sc.Scale = k
		end
	end
	if not g.Enabled then
		g.Enabled = true
	end
end

---------------------------------------------------------------------------------------------------------------------
-- the bags
---------------------------------------------------------------------------------------------------------------------
local function countOf(mask: any): number
	local n = 0
	local m = if type(mask) == "number" then mask else 0
	while m > 0 do
		n += m % 2
		m //= 2
	end
	return n
end

local function bagsStep(clock: number, near: boolean)
	local c = cur
	if clock - bagScan > 0.25 then
		bagScan = clock
		for _, p in Players:GetPlayers() do
			local n = if near and c and p:GetAttribute("StorePlace") == c.id then countOf(p:GetAttribute("StoreTaken")) else 0
			local b = bags[p]
			if n > 0 and (not b or b.count ~= n) and fx then
				if b and b.folder then
					b.folder:Destroy()
				end
				local folder = Instance.new("Folder")
				folder.Name = "Bag"
				folder.Parent = fx
				local K, it = drawing(folder, "cashbag", BAG_BASE + BAG_STEP * n)
				if K and it then
					K.show(it, true)
					bags[p] = { folder = folder, item = it, count = n, cfs = table.create(#it.parts) }
				else
					folder:Destroy()
					bags[p] = nil
				end
			elseif n == 0 and b then
				b.folder:Destroy()
				bags[p] = nil
			end
		end
		for p, b in bags do
			if p.Parent == nil then
				b.folder:Destroy()
				bags[p] = nil
			end
		end
	end
	local n = 0
	for p, b in bags do
		n += 1
		local char = p.Character
		local torso = char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart"))
		if torso and torso:IsA("BasePart") then
			-- on the back: the drawing's own frame has its foot under its spot; z = back
			local size = BAG_BASE + BAG_STEP * b.count
			local at = torso.CFrame * CFrame.new(0, size * 0.4, torso.Size.Z / 2 + size * 0.55)
			local it = b.item
			for k, off in it.offsets do
				b.cfs[k] = at * off
			end
			workspace:BulkMoveTo(it.parts, b.cfs, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
	state.bags = n
end

---------------------------------------------------------------------------------------------------------------------
local function myRoot(): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or hum.SeatPart or not root or not root:IsA("BasePart") then
		return nil
	end
	return root
end

local function setInside(id: string?)
	if inside ~= id then
		inside = id
		player:SetAttribute("StoreInside", id)
	end
end

local function step()
	local clock = os.clock()
	local cam = workspace.CurrentCamera
	if cam and clock - lastPick >= PICK then
		lastPick = clock
		pick(cam.CFrame.Position)
		shopLampsStep(cam.CFrame.Position) -- HALO ROBBERY 2026-11-25 (a client-lit shop's lamps: this cadence only)
	end
	local P, o, S = cur, origin, shop
	if not P or not o or not S then
		setInside(nil)
		hud(false, 0, 0, 0)
		return
	end
	local near = cam ~= nil and (cam.CFrame.Position - o.Position).Magnitude < DRAW
	local now = workspace:GetServerTimeNow()
	local readyAt = player:GetAttribute(P.readyAttr)
	local left = if type(readyAt) == "number" then readyAt - now else 0
	local quest = player:GetAttribute("MissionId") ~= nil
	local getaway = BankHeist.placeOfMission(player:GetAttribute("MissionId")) ~= nil
	local ready = left <= 0 and not getaway
	local mask: number = if player:GetAttribute("StorePlace") == P.id and type(player:GetAttribute("StoreTaken")) == "number" then player:GetAttribute("StoreTaken") :: number else 0
	-- a take's and a catch's sound
	if mask ~= lastMask then
		local was, have = countOf(lastMask), countOf(mask)
		if have > was then
			sound("ring", 2 ^ (math.min(have - 1, 9) / 12))
		elseif have == 0 and was > 0 and player:GetAttribute("StoreCarried") ~= nil then
			sound("error", 0.8)
		end
		lastMask = mask
	end
	local root = myRoot()
	local u, y, d = 0, 0, 0
	local within = false
	if root then
		u, y, d = BankHeist.toLocal(o, root.Position)
		within = BankHeist.inside(P, o, root.Position)
	end
	setInside(if within then P.id else nil)
	local free = root ~= nil and within and ready and not quest and player:GetAttribute("StoreCarried") == nil
	local shown, prompts = 0, 0
	local hold = StoreShops.holdFor(S, mask) -- STORES 3 2026-11-24: the first of a visit FirstShare x All / N, later 0
	for i, s in slots do
		local taken = bit32.band(mask, bit32.lshift(1, i - 1)) ~= 0
		local on = near and ready and not taken
		showSlot(s, on)
		if on then
			shown += 1
			if s.draw and s.item then
				s.draw.spin(s.item, s.at, now + i * 1.7)
			end
		end
		local can = on and free and StoreGuard.canTake(S, i, u, y, d, T.Reach)
		local pr = s.prompt
		if pr then
			-- STORES 3 2026-11-24 BEGIN: the hold follows the mask (change-only); one retry of an unanswered press
			if s.hold ~= hold then
				s.hold = hold
				pr.HoldDuration = hold
			end
			if s.sentAt then
				if taken or not can then
					s.sentAt = nil
				elseif not s.retried and clock - (s.sentAt :: number) >= RETRY then
					s.retried = true
					Net.send("StoreTake", i)
				end
			end
			-- STORES 3 2026-11-24 END
			if s.on ~= can then
				s.on = can
				pr.Enabled = can
			end
		elseif can then
			-- (Take.WalkUp) standing within reach for the hold takes it
			standAt[i] = standAt[i] or clock
			if clock - standAt[i] >= hold and clock - askedAt > 0.5 then
				askedAt = clock
				standAt[i] = clock
				Net.send("StoreTake", i)
			end
		else
			standAt[i] = nil
		end
		if can then
			prompts += 1
		end
	end
	state.shown, state.prompts = shown, prompts
	state.hold = hold -- STORES 3 2026-11-24
	local taken = countOf(mask)
	state.taken, state.pay = taken, BankHeist.pay(P, taken)
	hud(within and (ready or taken > 0) and not getaway, S.N, mask, state.pay)
	bagsStep(clock, near)
end

function StoreShelfController.debug(): any
	return { place = if cur then cur.id else nil, shown = state.shown, prompts = state.prompts, taken = state.taken, pay = state.pay, inside = inside, bags = state.bags, hold = state.hold } -- (hold: STORES 3 2026-11-24)
end

function StoreShelfController:Init() end

function StoreShelfController:Start()
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok and os.clock() - warnedAt > 5 then
			warnedAt = os.clock()
			warn("[StoreShelfController]", err)
		end
	end)
end

return StoreShelfController
