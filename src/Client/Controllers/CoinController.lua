--!strict
-- CoinController: the coins floating round the map (Shared/CoinConfig; user, 2026-11-01: "floating rotated coins
-- that play a sfx when collected and maybe just +1 Coin in the notification container"). Client only, and only while
-- you have a coin quest open (user: "make coins only spawn in when the player has the quest for it"): at most
-- CoinConfig.Pool coins near you exist as parts (no collision, no shadows, moved only while in view), each spins and
-- bobs. Driving through one (or walking into it): the coin sound, sparkles, "+1 COIN" in the HUD's popups with no
-- backdrop (user: "dont add backdrop to +1 coin"), and the server is told (CoinService checks it and counts it for the
-- quests). It comes back for you RespawnAfter s later.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CC = require(Shared:WaitForChild("CoinConfig"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig"))
local Net = require(Shared:WaitForChild("Net"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))

local CoinController = {}

local player = Players.LocalPlayer
local PICK_EVERY = 0.25 -- s between re-picking which coins are drawn
local SPARKLES = 14

local points: { Vector3 } = {}
local backAt: { [number]: number } = {} -- coin -> os.clock() it comes back for me
type Slot = { part: BasePart, coin: number?, phase: number }
local slots: { Slot } = {}
local folder: Folder? = nil
local sparkle: ParticleEmitter? = nil
local pickedAt = 0
local wanted = false -- a coin quest is open for me
local shown = false -- the coins are in the world (driving / on foot, with a coin quest)

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function face(part: BasePart, normal: Enum.NormalId)
	local g = Instance.new("SurfaceGui")
	g.Face = normal
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 28
	g.LightInfluence = 0.25
	g.Brightness = 1.25
	g.MaxDistance = CC.FaceWithin
	g.Parent = part
	local disc = Instance.new("Frame")
	disc.BorderSizePixel = 0
	disc.BackgroundColor3 = CC.Face
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromScale(0.97, 0.97)
	disc.Parent = g
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = disc
	local rim = Instance.new("UIStroke")
	rim.Color = CC.Mark
	rim.Thickness = 5
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = disc
	local star = Instance.new("TextLabel")
	star.BackgroundTransparency = 1
	star.Size = UDim2.fromScale(1, 1)
	star.Text = utf8.char(0x2605) -- (a star)
	star.TextScaled = true
	star.Font = Enum.Font.GothamBlack
	star.TextColor3 = CC.Mark
	star.Parent = disc
end

local function newCoin(): BasePart
	local p = Instance.new("Part")
	p.Name = "Coin"
	p.Shape = Enum.PartType.Cylinder -- (the round faces are Left / Right; spun about Y they sweep round)
	p.Size = Vector3.new(CC.Thick, CC.Size, CC.Size)
	p.Material = Enum.Material.Metal
	p.Color = CC.Color
	p.Reflectance = 0.15
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Massless = true
	face(p, Enum.NormalId.Left)
	face(p, Enum.NormalId.Right)
	return p
end

local function build()
	points = CC.points()
	local f = Instance.new("Folder")
	f.Name = "LocalCoins"
	f.Parent = workspace
	folder = f
	local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	for i = 1, if touchOnly then CC.PoolPhone else CC.Pool do
		slots[i] = { part = newCoin(), coin = nil, phase = i * 1.7 }
	end
	local holder = Instance.new("Part")
	holder.Name = "CoinSparkle"
	holder.Size = Vector3.new(1, 1, 1)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide, holder.CanTouch, holder.CanQuery = false, false, false
	holder.CastShadow = false
	holder.Parent = f
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Rate = 0
	e.Color = ColorSequence.new(CC.Face)
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.3, 0.6)
	e.Speed = NumberRange.new(10, 20)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = holder
	sparkle = e
end

-- what picks coins up: my car while I drive it, else my character (a passenger's sits in the car)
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

local function setShown(on: boolean)
	shown = on
	if not on then
		for _, s in slots do
			s.coin = nil
			s.part.Parent = nil
		end
	end
end

-- Which coins are drawn: the nearest ones that are up, within DrawWithin.
local function pick(at: Vector3, now: number)
	local range = CC.DrawWithin * CC.DrawWithin
	local near = {}
	for i, p in points do
		if (backAt[i] or 0) <= now then
			local d = p - at
			local dd = d.X * d.X + d.Y * d.Y + d.Z * d.Z
			if dd <= range then
				table.insert(near, { i = i, dd = dd })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.dd < b.dd
	end)
	-- A slot keeps its coin while that coin is still wanted, and a new coin is put in place at once: step() doesn't
	-- move coins out of view, so a slot handed on would stay where its old coin was (right by the camera, huge).
	local want: { [number]: boolean } = {}
	for n = 1, math.min(#slots, #near) do
		want[near[n].i] = true
	end
	for _, s in slots do
		if s.coin and want[s.coin] then
			want[s.coin] = nil
		else
			s.coin = nil
		end
	end
	for _, s in slots do
		if not s.coin then
			local i = next(want)
			if i then
				want[i] = nil
				s.coin = i
				s.part.CFrame = CFrame.new(points[i])
			end
		end
		local parent = if s.coin then folder else nil
		if s.part.Parent ~= parent then
			s.part.Parent = parent
		end
	end
end

local function collect(i: number, s: Slot, now: number)
	backAt[i] = now + CC.RespawnAfter
	s.coin = nil
	s.part.Parent = nil
	local at = points[i]
	if sparkle then
		(sparkle.Parent :: BasePart).Position = at
		sparkle:Emit(SPARKLES)
	end
	local UIKit = lazy("UI", "UIKit")
	if UIKit then
		pcall(UIKit.sound, "coin")
		pcall(UIKit.sound, "coin2")
	end
	local UI = lazy("UI", "UIController")
	if UI and UI.hud and UI.hud.popup then
		pcall(UI.hud.popup, UI.hud, "+1 COIN", nil, CC.Face, nil, nil, true)
	end
	pcall(Net.send, "Coin", i)
end

local function step()
	local mode = player:GetAttribute("ClientMode")
	local world = wanted and (mode == "Driving" or mode == "OnFoot")
	if world ~= shown then
		setShown(world)
	end
	if not world then
		return
	end
	local b = body()
	if not b then
		return
	end
	local at = b.Position
	local now = os.clock()
	if now - pickedAt >= PICK_EVERY then
		pickedAt = now
		pick(at, now)
	end
	local view = ViewCull.frame()
	local t = workspace:GetServerTimeNow()
	local parts, cfs = {}, {}
	for _, s in slots do
		local i = s.coin
		if i then
			local p = points[i]
			local d = at - p
			if Vector3.new(d.X, 0, d.Z).Magnitude <= CC.Reach and math.abs(d.Y) <= CC.ReachY then
				collect(i, s, now)
			elseif ViewCull.visible(view, p, CC.Size) then
				parts[#parts + 1] = s.part
				cfs[#cfs + 1] = CFrame.new(p.X, p.Y + math.sin(t * CC.BobRate + s.phase) * CC.Bob, p.Z) * CFrame.Angles(0, (t * CC.Spin + s.phase) % (2 * math.pi), 0)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Tests: what is up right now.
function CoinController.debugState(): any
	local drawn = 0
	for _, s in slots do
		if s.coin then
			drawn += 1
		end
	end
	local out = 0
	local now = os.clock()
	for _, at in backAt do
		if at > now then
			out += 1
		end
	end
	return { coins = #points, drawn = drawn, taken = out, shown = shown, wanted = wanted }
end

local function onProfile(p: any)
	wanted = ProgressConfig.questOpen(p, "coins")
end

function CoinController:Start()
	build()
	Net.listen("Profile", onProfile)
	local UI = lazy("UI", "UIController") -- (a profile that came before this listener)
	if UI then
		onProfile(UI.profile)
	end
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[CoinController]", err)
		end
	end)
end

return CoinController
