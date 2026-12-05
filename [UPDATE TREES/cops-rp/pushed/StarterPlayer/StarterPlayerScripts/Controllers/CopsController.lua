--!strict
--[[
	CopsController (COPS RP, local copy only, 2026-11-06): the cop's side of a PLAYER CHASE on this client (Services/CopsService sends it
	all on remote "Cops"; the design: `[UPDATE TREES\cops-rp\SPEC.md`).
	  call  -> a siren chirp, the CALL banner (the HUD's), and the thief's ping kept in `pings` (UI/Minimap draws it as a large yellow circle)
	  ping  -> the circle moves (a new random spot with the thief somewhere inside it)
	  end   -> it goes (arrested / escaped / off / left)
	  arrest-> ARRESTED and the bounty (this cop helped) or just ARRESTED (another cop did)
	  role  -> UI/RolePick hears whether PickRole went through (RoleReply)
	In the world, for a cop: each call's circle as a ring of light on the ground (RING segments, each on the ground under it), a tall beam at
	its centre and a label over it (name, distance, time left; visible from anywhere), in workspace.CopsFx (this client only). Within
	CopsConfig.PlayerChase.Reveal studs of a thief in a PLAYER CHASE a cop sees a WANTED chevron over them.
	API: CopsController.pings() -> { [userId]: { name, centre, radius, at, escapeAt } } (cops only) ; CopsController.RoleReply (BindableEvent)
	     CopsController.state() (tests)
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CopsConfig = require(Shared:WaitForChild("CopsConfig"))

local player = Players.LocalPlayer
local PC = CopsConfig.PlayerChase
local YELLOW = CopsConfig.color("ping")
local BLUE = CopsConfig.color("cop")

local CopsController = {}
CopsController.RoleReply = Instance.new("BindableEvent")

local RING = 40 -- ground segments round a call's circle
local BEAM_H = 420 -- the centre beam's height
local CALL_SOUND = "rbxassetid://9112871822" -- the AI cruisers' siren (Config.Sounds.Siren): a short chirp of it is the call
local STUDS_PER_M = 2.5 -- (the game's distances: 2.5 studs = 1 m)

type Ping = { name: string, centre: Vector3, radius: number, at: number, escapeAt: number? }
local pings: { [number]: Ping } = {}
local markers: { [number]: any } = {} -- userId -> { model, segs, beam, board, label }
local wanted: { [Player]: BillboardGui } = {}
local UI: any = nil
local fx: Folder? = nil

local function isCop(): boolean
	return player:GetAttribute("Role") == "Cop"
end

function CopsController.pings(): { [number]: Ping }
	if not isCop() then
		return {}
	end
	return pings
end

function CopsController.state(): any
	local n, m = 0, 0
	for _ in pings do
		n += 1
	end
	for _ in markers do
		m += 1
	end
	local w = 0
	for _ in wanted do
		w += 1
	end
	return { pings = n, markers = m, wanted = w, role = player:GetAttribute("Role") }
end

local function hud(): any
	if not UI then
		local folder = script.Parent.Parent:FindFirstChild("UI")
		local m = folder and folder:FindFirstChild("UIController")
		if m then
			local ok, mod = pcall(require, m)
			UI = if ok then mod else nil
		end
	end
	return UI and UI.hud
end

local function fxFolder(): Folder
	if fx and fx.Parent then
		return fx
	end
	local f = Instance.new("Folder")
	f.Name = "CopsFx"
	f.Parent = workspace
	fx = f
	return f
end

local function chirp()
	local s = Instance.new("Sound")
	s.Name = "CopsCall"
	s.SoundId = CALL_SOUND
	s.Volume = 0.7
	local g = SoundService:FindFirstChild("RoadsterSfx")
	if g and g:IsA("SoundGroup") then
		s.SoundGroup = g
	end
	s.Parent = SoundService
	s:Play()
	task.delay(1.15, function()
		s:Stop()
		s:Destroy()
	end)
end

local function groundParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local list: { Instance } = { fxFolder() }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	p.FilterDescendantsInstances = list
	return p
end

local function groundAt(x: number, z: number, fromY: number, params: RaycastParams): number
	local hit = workspace:Raycast(Vector3.new(x, fromY, z), Vector3.new(0, -900, 0), params)
	return if hit then hit.Position.Y else 0
end

local function newPart(name: string, size: Vector3, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = YELLOW
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function buildMarker(id: number): any
	local model = Instance.new("Model")
	model.Name = "Call_" .. id
	local segs = {}
	for i = 1, RING do
		local s = newPart("Ring", Vector3.new(0.8, 2.4, 1), 0.3)
		s.Parent = model
		segs[i] = s
	end
	local beam = newPart("Beam", Vector3.new(BEAM_H, 3, 3), 0.62)
	beam.Shape = Enum.PartType.Cylinder
	beam.Parent = model
	local top = Instance.new("Attachment")
	top.Name = "Top"
	top.Parent = beam
	local board = Instance.new("BillboardGui")
	board.Name = "CallBoard"
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = 1e5
	board.Size = UDim2.fromOffset(190, 56)
	board.ExtentsOffsetWorldSpace = Vector3.new(0, 4, 0)
	board.Adornee = top
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 19, 24)
	bg.BackgroundTransparency = 0.25
	bg.BorderSizePixel = 0
	bg.Parent = board
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = bg
	local st = Instance.new("UIStroke")
	st.Color = YELLOW
	st.Thickness = 2
	st.Parent = bg
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, -12, 0.55, 0)
	name.Position = UDim2.fromOffset(6, 2)
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextColor3 = YELLOW
	name.Parent = bg
	local info = Instance.new("TextLabel")
	info.Name = "Info"
	info.BackgroundTransparency = 1
	info.Size = UDim2.new(1, -12, 0.4, 0)
	info.Position = UDim2.new(0, 6, 0.56, 0)
	info.Font = Enum.Font.GothamBold
	info.TextScaled = true
	info.TextColor3 = Color3.fromRGB(235, 238, 244)
	info.Parent = bg
	board.Parent = model
	model.Parent = fxFolder()
	return { model = model, segs = segs, beam = beam, top = top, board = board, name = name, info = info }
end

-- Puts a marker on its ping: every ring segment on the ground under its point, the beam on the ground at the centre.
local function placeMarker(mk: any, pg: Ping)
	local params = groundParams()
	local c = pg.centre
	local from = math.max(c.Y, 0) + 260
	local r = pg.radius
	local arc = 2 * math.pi * r / RING
	for i, s in mk.segs do
		local a = (i - 0.5) / RING * 2 * math.pi
		local x, z = c.X + math.cos(a) * r, c.Z + math.sin(a) * r
		local y = groundAt(x, z, from, params)
		s.Size = Vector3.new(0.8, 2.4, arc + 0.6)
		-- standing on the ground, along the circle (its length tangent to it)
		s.CFrame = CFrame.new(x, y + 1.2, z) * CFrame.Angles(0, -a, 0)
	end
	local gy = groundAt(c.X, c.Z, from, params)
	mk.beam.CFrame = CFrame.new(c.X, gy + BEAM_H / 2, c.Z) * CFrame.Angles(0, 0, math.rad(90))
	mk.top.Position = Vector3.new(BEAM_H / 2 - 1, 0, 0) -- (the cylinder's axis is its X: the top end)
	mk.name.Text = pg.name
end

local function dropMarker(id: number)
	local mk = markers[id]
	if mk then
		mk.model:Destroy()
		markers[id] = nil
	end
end

local function clearAll()
	for id in markers do
		dropMarker(id)
	end
	table.clear(pings)
	for p, b in wanted do
		b:Destroy()
		wanted[p] = nil
	end
end

local function onPing(msg: any)
	if typeof(msg.centre) ~= "Vector3" or type(msg.thief) ~= "number" then
		return
	end
	local pg: Ping = {
		name = tostring(msg.name or "Thief"), centre = msg.centre, radius = tonumber(msg.radius) or PC.Ping.Radius,
		at = tonumber(msg.at) or 0, escapeAt = tonumber(msg.escapeAt),
	}
	pings[msg.thief] = pg
	local mk = markers[msg.thief] or buildMarker(msg.thief)
	markers[msg.thief] = mk
	placeMarker(mk, pg)
end

local function onMessage(msg: any)
	if type(msg) ~= "table" then
		return
	end
	local kind = msg.type
	if kind == "role" then
		CopsController.RoleReply:Fire(msg)
		if msg.role ~= "Cop" then
			clearAll()
		end
		return
	end
	if not isCop() then
		return
	end
	if kind == "call" then
		onPing(msg)
		if not msg.quiet then
			chirp()
			local h = hud()
			if h and h.showBanner then
				pcall(h.showBanner, h, "CALL", tostring(msg.name or "") .. "  PLAYER CHASE", YELLOW, 3)
			end
			if UI and UI._vignette then
				pcall(UI._vignette, UI, YELLOW)
			end
		end
	elseif kind == "ping" then
		onPing(msg)
	elseif kind == "end" then
		if type(msg.thief) == "number" then
			pings[msg.thief] = nil
			dropMarker(msg.thief)
		end
		if msg.reason == "escaped" then
			local h = hud()
			if h and h.popup then
				pcall(h.popup, h, "GOT AWAY", nil, Color3.fromRGB(176, 183, 194))
			end
		end
	elseif kind == "arrest" then
		if type(msg.thief) == "number" then
			pings[msg.thief] = nil
			dropMarker(msg.thief)
		end
		local h = hud()
		if h and h.showBanner then
			local cash = math.floor(tonumber(msg.cash) or 0)
			local s = tostring(cash):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
			pcall(h.showBanner, h, "ARRESTED", if cash > 0 then "+$" .. s else tostring(msg.name or ""), BLUE, 2.6)
		end
	end
end

-- The board's distance and time left, and the WANTED chevrons (4 Hz).
local function refresh()
	if not isCop() then
		if next(markers) or next(wanted) then
			clearAll()
		end
		return
	end
	local cam = workspace.CurrentCamera
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = if root and root:IsA("BasePart") then root.Position elseif cam then cam.Focus.Position else Vector3.zero
	local now = workspace:GetServerTimeNow()
	for id, mk in markers do
		local pg = pings[id]
		if pg then
			local d = Vector3.new(pg.centre.X - here.X, 0, pg.centre.Z - here.Z).Magnitude
			local left = if pg.escapeAt then math.max(0, math.floor(pg.escapeAt - now)) else nil
			mk.info.Text = string.format("%d m", math.floor(d / STUDS_PER_M + 0.5)) .. (if left then string.format("   %d:%02d", left // 60, left % 60) else "")
		end
	end
	-- WANTED over every thief in a PLAYER CHASE within Reveal studs
	local cars = workspace:FindFirstChild("Cars")
	for _, other in Players:GetPlayers() do
		local on = other ~= player and other:GetAttribute("ChaseDifficulty") == "Player" and (tonumber(other:GetAttribute("Heat")) or 0) > 0
		local b = wanted[other]
		if not on then
			if b then
				b:Destroy()
				wanted[other] = nil
			end
			continue
		end
		local car = cars and cars:FindFirstChild("Roadster_" .. other.UserId)
		local seated = other:GetAttribute("SeatCar") ~= nil
		local adornee: Instance? = if seated and car and car:IsA("Model") then car.PrimaryPart else (other.Character and other.Character:FindFirstChild("HumanoidRootPart"))
		if not b then
			b = Instance.new("BillboardGui")
			b.Name = "Wanted"
			b.AlwaysOnTop = true
			b.LightInfluence = 0
			b.MaxDistance = PC.Reveal
			b.Size = UDim2.new(6, 0, 3, 0)
			b.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
			-- a yellow chevron pointing down at them (two bars, outlined), the name under it
			local chev = Instance.new("Frame")
			chev.BackgroundTransparency = 1
			chev.Size = UDim2.fromScale(0.5, 0.5)
			chev.Position = UDim2.fromScale(0.25, 0.06)
			chev.Parent = b
			for _, side in { -1, 1 } do
				local bar = Instance.new("Frame")
				bar.BorderSizePixel = 0
				bar.BackgroundColor3 = YELLOW
				bar.AnchorPoint = Vector2.new(0.5, 0.5)
				bar.Size = UDim2.fromScale(0.62, 0.2)
				bar.Position = UDim2.fromScale(0.5 + side * 0.2, 0.42)
				bar.Rotation = side * -40
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(1, 0)
				bc.Parent = bar
				local bs = Instance.new("UIStroke")
				bs.Color = Color3.fromRGB(16, 19, 24)
				bs.Thickness = 2
				bs.Parent = bar
				bar.Parent = chev
			end
			local nm = Instance.new("TextLabel")
			nm.BackgroundTransparency = 1
			nm.Size = UDim2.fromScale(1, 0.38)
			nm.Position = UDim2.fromScale(0, 0.62)
			nm.Font = Enum.Font.GothamBlack
			nm.Text = other.DisplayName
			nm.TextScaled = true
			nm.TextColor3 = YELLOW
			nm.TextStrokeTransparency = 0.2
			nm.Parent = b
			b.Parent = fxFolder()
			wanted[other] = b
		end
		if b.Adornee ~= adornee then
			b.Adornee = adornee
		end
	end
	for p, b in wanted do
		if not p.Parent then
			b:Destroy()
			wanted[p] = nil
		end
	end
end

function CopsController:Start()
	Net.listen("Cops", onMessage)
	player:GetAttributeChangedSignal("Role"):Connect(function()
		if not isCop() then
			clearAll()
		end
	end)
	task.spawn(function()
		while true do
			local ok, err = pcall(refresh)
			if not ok then
				warn("[CopsController]", err)
			end
			task.wait(0.25)
		end
	end)
end

return CopsController
