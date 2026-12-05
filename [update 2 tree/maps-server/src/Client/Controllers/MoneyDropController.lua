--!strict
-- MoneyDropController: Admin Abuse's MONEY DROP on this client (Shared/AdminAbuse/DropConfig; server: Lib/AdminDrop).
-- The server says where each bag falls ("MoneyDrop" add) and when one is taken or the drop ends; this draws the bags
-- as the coins are drawn (CoinController): at most DropConfig.Pool of the nearest as parts (no collision, no shadows,
-- moved only while in view), each falling from the sky, then spinning and bobbing on its spot. Driving or walking into
-- one that has landed: the coin sound, sparkles, the bag gone here at once and the server told (DropBag); the server's
-- answer brings "+$4,500" into the HUD's popups (only then: someone else may have been first, and what a bag holds is
-- only known once it is taken). Nothing is drawn in the tutorial, a race, the menu, the garage or a film.
-- THE MONEY RUN'S BAGS (2026-11-13; Lib/AdminDrop's supply, Shared/AdminAbuse/EventConfig.Bags) are drawn and picked up here the
-- same way, beside a drop's (both can be on at once): they are numbered from DropConfig.SupplyBase up, each carries its life (it is
-- dropped here by itself when its time is up) and they are only drawn for a player the event is on for (attribute AdminEvent).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local AssetService = game:GetService("AssetService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local C = require(AA:WaitForChild("DropConfig"))
local BagGlow = require(AA:WaitForChild("BagGlow"))
local State = require(AA:WaitForChild("State"))
local Net = require(Shared:WaitForChild("Net"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))

local MoneyDropController = {}
-- (tests put a fake clock and a WorldModel here)
MoneyDropController.now = function(): number
	return workspace:GetServerTimeNow()
end
MoneyDropController.root = workspace :: any

local player = Players.LocalPlayer
local PICK_EVERY = 0.25 -- s between re-picking which bags are drawn
local SPARKLES = 18
local PENDING = 1.5 -- s a bag I ran into stays hidden while the server hasn't answered

type Bag = { id: number, pos: Vector3, kind: any, t: number, hideUntil: number?, life: number? }
type Slot = { part: BasePart, bag: number?, phase: number, kind: string?, glow: any }

local dropId = ""
local supplyId = "" -- the MONEY RUN's supply on now ("" = none); its bags are the ones numbered from C.SupplyBase up
local bags: { [number]: Bag } = {}
local count = 0
local slots: { Slot } = {}
local folder: Folder? = nil
local sparkle: ParticleEmitter? = nil
local burstFx: any = nil -- the pick-up burst (BagGlow.burstPoint); nil = the plain sparkles
local template: BasePart? = nil
local building = false
local pickedAt = 0
local shown = false
local myTotal = 0
local syncing = false

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

-- the $ on the sack's two broad sides
local function sign(part: BasePart, normal: Enum.NormalId)
	local g = Instance.new("SurfaceGui")
	g.Name = "Sign"
	g.Face = normal
	g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	g.CanvasSize = Vector2.new(150, 200)
	g.LightInfluence = 0.4
	g.MaxDistance = 300
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.64)
	t.Size = UDim2.fromScale(0.62, 0.46)
	t.Text = "$"
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.TextColor3 = C.Sign
	t.TextStrokeColor3 = C.SignEdge
	t.TextStrokeTransparency = 0.2
	t.Parent = g
end

local function dress(p: BasePart)
	p.Name = "MoneyBag"
	p.Material = C.Material -- (golden metal, as the coins: DropConfig)
	p.Reflectance = C.Reflectance
	p.Color = C.Gold
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Massless = true
	sign(p, Enum.NormalId.Front)
	sign(p, Enum.NormalId.Back)
end

-- The sack's mesh, made once; a plain rounded block if it can't be had (the bags still work).
local function makeTemplate(): BasePart
	local ok, mesh = pcall(function()
		return AssetService:CreateMeshPartAsync(C.Mesh, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic })
	end)
	local p: BasePart
	if ok and mesh then
		p = mesh
	else
		warn("[MoneyDrop] sack mesh:", mesh)
		local b = Instance.new("Part")
		b.Shape = Enum.PartType.Ball
		b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p = b
	end
	dress(p)
	return p
end

local function sizeOf(kind: any): Vector3
	local k = C.Height * kind.size / C.MeshSize.Y
	return C.MeshSize * k
end

local function build()
	if folder or building then
		return
	end
	building = true
	local t = makeTemplate()
	template = t
	local f = Instance.new("Folder")
	f.Name = "LocalMoneyBags"
	f.Parent = MoneyDropController.root
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	for i = 1, if touchOnly then C.PoolPhone else C.Pool do
		local part = t:Clone()
		-- (the golden level-up shine from Dive For Eggs: built once per pooled part; fewer particles on phones)
		slots[i] = { part = part, bag = nil, phase = i * 1.3, kind = nil, glow = BagGlow.add(part, C.Height, touchOnly) }
	end
	local holder = Instance.new("Part")
	holder.Name = "BagSparkle"
	holder.Size = Vector3.new(1, 1, 1)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
	holder.CastShadow = false
	holder.Parent = f
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 0
	e.Color = ColorSequence.new(C.Popup)
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.35, 0.7)
	e.Speed = NumberRange.new(12, 24)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = holder
	sparkle = e
	burstFx = BagGlow.burstPoint(f, touchOnly) -- (the golden level-up burst at a pick-up)
	folder = f
	building = false
end

-- what picks bags up: my car while I drive it, else my character
local function body(): BasePart?
	if player:GetAttribute("ClientMode") == "Driving" then
		local DC = lazy("Controllers", "DriveController")
		local car = DC and DC.getCar and DC.getCar()
		if car and car.PrimaryPart then
			return car.PrimaryPart
		end
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function clearSlots()
	for _, s in slots do
		s.bag = nil
		s.part.Parent = nil
	end
end

local function addBag(id: number, x: number, y: number, z: number, kindId: string, t: number, life: any)
	if bags[id] then
		return
	end
	bags[id] = { id = id, pos = Vector3.new(x, y, z), kind = C.kind(kindId), t = t, life = if type(life) == "number" then life else nil }
	count += 1
end

local function removeBag(id: number)
	if not bags[id] then
		return
	end
	bags[id] = nil
	count -= 1
	for _, s in slots do
		if s.bag == id then
			s.bag = nil
			s.part.Parent = nil
		end
	end
end

-- Every bag of the drop (sup = false) or of the supply (sup = true) gone here; the other's stay.
local function reset(sup: boolean)
	for id in bags do
		if (id >= C.SupplyBase) == sup then
			removeBag(id)
		end
	end
end

-- The bags lying there now, from the server (joined mid-drop, or came back into the world): the drop's, and the supply's.
local function sync()
	if syncing then
		return
	end
	syncing = true
	task.spawn(function()
		local ok, res = pcall(Net.invoke, "DropSync")
		syncing = false
		if not ok or type(res) ~= "table" or type(res.id) ~= "string" then
			return
		end
		if res.id == "" then
			dropId = ""
			reset(false)
		else
			if res.id ~= dropId then
				dropId = res.id
				reset(false)
			end
			for _, b in res.bags or {} do
				if type(b) == "table" and type(b[1]) == "number" then
					addBag(b[1], b[2], b[3], b[4], b[5], b[6])
				end
			end
		end
		local sp = res.supply
		if type(sp) == "table" and type(sp.id) == "string" and sp.id ~= "" then
			if sp.id ~= supplyId then
				supplyId = sp.id
				reset(true)
			end
			for _, b in sp.bags or {} do
				if type(b) == "table" and type(b[1]) == "number" then
					addBag(b[1], b[2], b[3], b[4], b[5], b[6], b[7])
				end
			end
		elseif supplyId ~= "" then
			supplyId = ""
			reset(true)
		end
	end)
end

local function onEvent(kind: any, id: any, ...: any)
	if type(kind) ~= "string" or type(id) ~= "string" then
		return
	end
	if kind == "start" then
		local _, _, what = ...
		if what == "supply" then
			supplyId = id
			reset(true)
		else
			dropId = id
			myTotal = 0
			reset(false)
		end
	elseif kind == "end" then
		if id == dropId then
			dropId = ""
			reset(false)
		elseif id == supplyId then
			supplyId = ""
			reset(true)
		end
	elseif kind == "add" then
		local n, x, y, z, kindId, t, life = ...
		if type(n) ~= "number" then
			return
		end
		-- (a drop, or a supply, this client never heard start: its other bags come by sync)
		if n >= C.SupplyBase then
			if id ~= supplyId then
				supplyId = id
				reset(true)
				sync()
			end
		elseif id ~= dropId then
			dropId = id
			reset(false)
			sync()
		end
		if type(x) == "number" and type(y) == "number" and type(z) == "number" and type(kindId) == "string" and type(t) == "number" then
			addBag(n, x, y, z, kindId, t, life)
		end
	elseif kind == "take" and (id == dropId or id == supplyId) then
		local n, userId, value = ...
		if type(n) ~= "number" then
			return
		end
		local bag = bags[n]
		local mine = userId == player.UserId
		if bag and not mine and sparkle and shown and (bag.hideUntil or 0) < os.clock() then
			-- someone else's: a little puff where it was
			(sparkle.Parent :: BasePart).Position = bag.pos
			sparkle:Emit(6)
		end
		removeBag(n)
		if mine and type(value) == "number" then
			myTotal += value
			local UI = lazy("UI", "UIController")
			if UI and UI.hud and UI.hud.popup then
				pcall(UI.hud.popup, UI.hud, "+" .. C.money(value), nil, C.Popup, nil, nil, true)
			end
		end
	end
end

local function world(): boolean
	local mode = player:GetAttribute("ClientMode")
	return (dropId ~= "" or supplyId ~= "") and count > 0 and (mode == "Driving" or mode == "OnFoot")
		and player:GetAttribute("TutorialActive") ~= true and player:GetAttribute("RaceState") == nil
end

-- Which bags are drawn: the nearest ones within DrawWithin (a bag I ran into stays out while the server decides). The MONEY RUN's
-- bags: gone once their time is up, and only for a player the event is on for.
local function pick(at: Vector3, now: number)
	local range = C.DrawWithin * C.DrawWithin
	local near = {}
	local t = MoneyDropController.now()
	local inEvent = player:GetAttribute("AdminEvent") == true
	for id, b in bags do
		if b.life and t >= b.t + b.life then
			removeBag(id)
		elseif (inEvent or id < C.SupplyBase) and (b.hideUntil or 0) <= now then
			-- (an event bag while the event isn't on for me isn't drawn; it stays in the list: the event may come on before its time is up)
			local d = b.pos - at
			local dd = d.X * d.X + d.Y * d.Y + d.Z * d.Z
			if dd <= range then
				table.insert(near, { i = id, dd = dd })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.dd < b.dd
	end)
	local want: { [number]: boolean } = {}
	for n = 1, math.min(#slots, #near) do
		want[near[n].i] = true
	end
	for _, s in slots do
		if s.bag and want[s.bag] then
			want[s.bag] = nil
		else
			s.bag = nil
		end
	end
	for _, s in slots do
		if not s.bag then
			local i = next(want)
			if i then
				want[i] = nil
				s.bag = i
				local b = bags[i]
				if s.kind ~= b.kind.id then
					s.kind = b.kind.id
					s.part.Size = sizeOf(b.kind)
					s.part.Color = b.kind.color
					BagGlow.resize(s.glow, C.Height * b.kind.size)
				end
				s.part.CFrame = CFrame.new(b.pos + Vector3.new(0, C.FallHeight, 0))
			end
		end
		local parent = if s.bag then folder else nil
		if s.part.Parent ~= parent then
			s.part.Parent = parent
			if parent then
				BagGlow.fill(s.glow) -- (back in the world: its rays and halo at once)
			end
		end
	end
end

local function collect(b: Bag, s: Slot, now: number)
	b.hideUntil = now + PENDING
	s.bag = nil
	s.part.Parent = nil
	if burstFx then
		BagGlow.burst(burstFx, b.pos, C.Height * b.kind.size)
	elseif sparkle then
		(sparkle.Parent :: BasePart).Position = b.pos
		sparkle:Emit(SPARKLES)
	end
	local UIKit = lazy("UI", "UIKit")
	if UIKit then
		pcall(UIKit.sound, "coin")
		pcall(UIKit.sound, "coin2")
	end
	pcall(Net.send, "DropBag", b.id)
end

local function step()
	local on = world()
	if on and not folder then
		if not building then
			task.spawn(build)
		end
		return
	end
	if on ~= shown then
		shown = on
		if not on then
			clearSlots()
		end
	end
	if not on then
		return
	end
	local bd = body()
	if not bd then
		return
	end
	local at = bd.Position
	local now = os.clock()
	if now - pickedAt >= PICK_EVERY then
		pickedAt = now
		pick(at, now)
	end
	local view = ViewCull.frame()
	local t = MoneyDropController.now()
	local parts, cfs = {}, {}
	for _, s in slots do
		local b = s.bag and bags[s.bag]
		if b then
			local p = b.pos
			local e = math.clamp((t - b.t) / C.FallTime, 0, 1)
			local d = at - p
			if e >= 1 and Vector3.new(d.X, 0, d.Z).Magnitude <= C.Reach + b.kind.size and math.abs(d.Y) <= C.ReachY then
				collect(b, s, now)
			else
				local y = p.Y + C.FallHeight * (1 - e * e)
				if e >= 1 then
					y = p.Y + math.sin(t * C.BobRate + s.phase) * C.Bob
				end
				if ViewCull.visible(view, Vector3.new(p.X, y, p.Z), C.Height * b.kind.size) then
					parts[#parts + 1] = s.part
					cfs[#cfs + 1] = CFrame.new(p.X, y, p.Z) * CFrame.Angles(0, (t * C.Spin + s.phase) % (2 * math.pi), 0)
				end
			end
		end
	end
	if #parts > 0 then
		MoneyDropController.root:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- For the banner's clock (UI/AdminBanner) and tests.
function MoneyDropController.total(): number
	return myTotal
end

MoneyDropController.debugStep = step -- (tests)
MoneyDropController.debugEvent = onEvent

function MoneyDropController.debugState(): any
	local drawn = 0
	for _, s in slots do
		if s.bag then
			drawn += 1
		end
	end
	return { id = dropId, supply = supplyId, bags = count, drawn = drawn, shown = shown, total = myTotal }
end

function MoneyDropController:Start()
	Net.listen("MoneyDrop", onEvent)
	local f = ReplicatedStorage:WaitForChild(State.FolderName, 30)
	if f then
		local function onId()
			local id = f:GetAttribute("DropId")
			if type(id) == "string" and id ~= "" and id ~= dropId then
				sync()
			end
		end
		f:GetAttributeChangedSignal("DropId"):Connect(onId)
		onId()
		-- (the MONEY RUN: joined while it is on, its bags lying there come by the same sync; bags falling from now on by "add")
		local function onEventId()
			local id = f:GetAttribute("EventId")
			if type(id) == "string" and id ~= "" and id ~= supplyId then
				sync()
			end
		end
		f:GetAttributeChangedSignal("EventId"):Connect(onEventId)
		onEventId()
	end
	-- back into the world mid-drop (the garage, a race, a film): what was taken meanwhile is known (take reaches every
	-- client), so nothing to ask; the pool is only drawn again
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[MoneyDropController]", err)
		end
	end)
end

return MoneyDropController
