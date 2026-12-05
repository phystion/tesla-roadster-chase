-- city2/45_signals.lua: City 2's traffic lights and stop signs, built the way build/map/streetfurniture.lua builds the
-- old city's (the same pole, arm, heads with a SurfaceGui "Lenses" of Red / Amber / Green frames, the same attributes and
-- tags), so the game's own TrafficSignalController cycles them and AI traffic (which reads the same RoadNetwork rules)
-- obeys what players see:
--   lights at every junction in the copy's RoadNetwork.Signals that this plan added (W.Signals): one pole per approach
--          on the far right corner, a head over each inbound lane + one on the pole; Model tag TrafficSignal, attributes
--          SignalJunction / SignalPhase / SignalOffset (from RoadNetwork.signalPhase / signalOffset);
--   a STOP sign on every approach of this plan's other junctions that RoadNetwork.approachControl puts under "stop".
-- Every pole is a breakable unit (Kind Signal / Sign, OwnBreakable: build/map/breakables.lua leaves it alone).
-- Run after 60_world.lua "net". Owns Map.City2Land.Signals and Map.City2Land.StopSigns.
--   opts (nil = City 2's own run; another city's builder, map-expansion/45_signals.lua, passes them): root = whose
--   chains' junctions get stop signs ("City2"), prefix = the node names a stop sign may stand at ("C2"), lights = the
--   junctions that get lights (W.Signals; one street grid's own when a layout has several), signals / stops = the two
--   folders ("Signals" / "StopSigns"), dry = count only (nothing made, no folder touched).
local C, opts = ...
local o = opts or {}
local W = C.world()
local L = C.lib()
local CollectionService = game:GetService("CollectionService")
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
local N = RN.Nodes
local FS, FT
if not o.dry then
	local land = C.landRoot()
	FS, FT = C.own(land, o.signals or "Signals"), C.own(land, o.stops or "StopSigns")
end
local POLE = L.C.DarkMetal
local HOUSING = Color3.fromRGB(22, 24, 24)
local WHITE = Color3.fromRGB(246, 246, 242)
local BACK = Color3.fromRGB(150, 154, 158)
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local function P(props: { [string]: any }, deco: boolean?): BasePart
	if deco then return L.deco(props) end
	props.CanTouch = false
	return L.part(props)
end
local function gui(part: BasePart, face: Enum.NormalId, pps: number, maxDist: number, influence: number?, bright: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "SignFace"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = influence or 0.4
	g.Brightness = bright or 1
	g.MaxDistance = maxDist
	g.ResetOnSpawn = false
	g.Parent = part
	return g
end
local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end
local function octagon(parent: Instance, scale: number, color: Color3, z: number)
	for _, rot in { 0, 45, 90, 135 } do
		frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(scale, scale * 0.4142 * 1.03), Rotation = rot, BackgroundColor3 = color, ZIndex = z })
	end
end
local function pole(m: Model, base: Vector3, h: number, dia: number)
	return P({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = V3(h, dia, dia),
		CFrame = CFrame.new(base + V3(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = POLE, CanCollide = true, CastShadow = true, Parent = m })
end
local function breakable(m: Model, kind: string, base: Vector3, facing: Vector3, radius: number, coreTop: number, height: number)
	m.WorldPivot = CFrame.lookAt(base, base + flat(facing))
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Base", base)
	m:SetAttribute("HitRadius", radius)
	m:SetAttribute("CoreTop", math.floor(coreTop * 10 + 0.5) / 10)
	m:SetAttribute("Height", math.floor(height * 10 + 0.5) / 10)
	m:SetAttribute("OwnBreakable", true)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "Breakable")
end
local function groundAt(p: Vector3, ref: number): number
	return C.groundY(p.X, p.Z, ref + 40) or (ref - 0.2)
end

local POLE_H, ARM_Y = 19.6, 18.6
local HEAD = V3(1.7, 4.8, 1.3)
local LENS_DARK = { Red = Color3.fromRGB(52, 14, 12), Amber = Color3.fromRGB(56, 38, 10), Green = Color3.fromRGB(10, 44, 30) }
local function signalHead(m: Model, cf: CFrame, plate: boolean)
	local h = P({ Name = "SignalHead", Size = HEAD, CFrame = cf, Material = MAT.SmoothPlastic, Color = HOUSING, Parent = m }, true)
	local g = gui(h, Enum.NormalId.Front, 30, 700, 0, 1.6)
	g.Name = "Lenses"
	for i, name in { "Red", "Amber", "Green" } do
		local f = frame(g, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, (2 * i - 1) / 6),
			Size = UDim2.fromScale(0.76, 0.76 * HEAD.X / HEAD.Y), BackgroundColor3 = LENS_DARK[name] })
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	if plate then
		P({ Name = "Backplate", Size = V3(2.9, 6, 0.1), CFrame = cf * CFrame.new(0, 0, HEAD.Z / 2 + 0.06),
			Material = MAT.SmoothPlastic, Color = Color3.fromRGB(14, 14, 14), Parent = m }, true)
	end
end

if not o.dry then C.waypoint("Before City 2 signals") end
local mine = {}
for _, ch in W.Chains do
	if ch.root == (o.root or "City2") then
		for _, nm in { ch.nodes[1], ch.nodes[#ch.nodes] } do mine[nm] = true end
		for _, j in ch.junctions or {} do mine[ch.nodes[j.i]] = true end
	end
end
local isSignal = {}
for _, nm in W.Signals do isSignal[nm] = true end
local poles, junctions, stops, missing = 0, 0, 0, {}
for _, jn in o.lights or W.Signals do
	local c, adj = N[jn], RN.Adjacency[jn]
	local offset = RN.signalOffset(jn)
	if not c or not adj or not offset then
		table.insert(missing, jn)
		continue
	end
	junctions += 1
	if o.dry then
		poles += #adj
		continue
	end
	for _, a in adj do
		local d = flat(N[a.node] - c).Unit -- towards the approaching driver
		local h = -d
		local r = h:Cross(UP).Unit -- the driver's right
		local cross, ahead = 0, 0
		for _, b in adj do
			local dot = flat(N[b.node] - c).Unit:Dot(h)
			if math.abs(dot) < 0.5 then
				cross = math.max(cross, b.edge.width / 2)
			elseif dot > 0.9 then
				ahead = b.edge.width / 2
			end
		end
		local side = math.max(a.edge.width / 2, ahead)
		local spot = c + h * (cross + 3.5) + r * (side + 3.5)
		local base = V3(spot.X, groundAt(spot, c.Y), spot.Z)
		local m = L.model(FS, "TrafficSignal")
		pole(m, base, POLE_H, 1.1)
		local lanes = a.edge.lanes
		local lw = a.edge.width / lanes
		local poleR = (base - c):Dot(r)
		local far, heads = 0, {}
		for i = 1, lanes / 2 do
			local off = (i - 0.5) * lw
			table.insert(heads, poleR - off)
			far = math.max(far, poleR - off)
		end
		local armLen = far + 1.4
		local armMid = base + V3(0, ARM_Y, 0) - r * (armLen / 2)
		P({ Name = "Arm", Shape = Enum.PartType.Cylinder, Size = V3(armLen, 0.55, 0.55),
			CFrame = CFrame.fromMatrix(armMid, -r, UP), Material = MAT.Metal, Color = POLE, Parent = m }, true)
		for _, dist in heads do
			local hp = base + V3(0, ARM_Y - 0.28 - HEAD.Y / 2, 0) - r * dist
			signalHead(m, CFrame.lookAt(hp, hp + d), true)
		end
		local ph = base + V3(0, 10.5, 0) + d * (0.55 + HEAD.Z / 2)
		signalHead(m, CFrame.lookAt(ph, ph + d), false)
		m:SetAttribute("SignalJunction", jn)
		m:SetAttribute("SignalPhase", RN.signalPhase(jn, a.node))
		m:SetAttribute("SignalOffset", offset)
		CollectionService:AddTag(m, "TrafficSignal")
		breakable(m, "Signal", base, d, 0.6, POLE_H, POLE_H + 1)
		poles += 1
	end
end
local prefix = o.prefix or "C2"
for jn in mine do
	if isSignal[jn] then continue end
	local c, adj = N[jn], RN.Adjacency[jn]
	if not c or not adj then continue end
	-- no sign post where a road joins the Bayline (its shoulder is wider than its road data says) or up on a raised deck
	if string.sub(jn, 1, #prefix) ~= prefix or c.Y - groundAt(c, c.Y) > 6 then continue end
	for _, a in adj do
		if RN.approachControl(jn, a.node) ~= "stop" then continue end
		if o.dry then
			stops += 1
			continue
		end
		local d = flat(N[a.node] - c).Unit
		local h = -d
		local r = h:Cross(UP).Unit
		local cross = 0
		for _, b in adj do
			if b.node ~= a.node then cross = math.max(cross, b.edge.width / 2) end
		end
		local spot = c + d * (cross + 4) + r * (a.edge.width / 2 + 3)
		local base = V3(spot.X, groundAt(spot, c.Y), spot.Z)
		local m = L.model(FT, "StopSign")
		local H = 10.2
		pole(m, base, H, 0.32)
		local pp = base + V3(0, 7.6, 0) + d * 0.22
		local plate = P({ Name = "Plate", Size = V3(3.6, 3.6, 0.06), CFrame = CFrame.lookAt(pp, pp + d),
			Material = MAT.SmoothPlastic, Color = BACK, Transparency = 1, Parent = m }, true)
		local g = gui(plate, Enum.NormalId.Front, 50, 300)
		octagon(g, 1, WHITE, 1)
		octagon(g, 0.9, Color3.fromRGB(196, 22, 28), 2)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.Text = "STOP"
		t.TextScaled = true -- (the label is 140 x 65 px at 50 px a stud: under TextScaled's 100 px cap)
		t.TextColor3 = WHITE
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.5)
		t.Size = UDim2.fromScale(0.78, 0.36)
		t.ZIndex = 3
		t.Parent = g
		local gb = gui(plate, Enum.NormalId.Back, 20, 200)
		octagon(gb, 1, BACK, 1)
		breakable(m, "Sign", base, d, 0.4, H, H + 0.6)
		stops += 1
	end
end
local notIn = if #missing > 0 then "; NOT in the network: " .. table.concat(missing, " ") else ""
if o.dry then
	return ("dry: lights: %d poles at %d junctions%s; stop signs: %d"):format(poles, junctions, notIn, stops)
end
C.waypoint("City 2 signals")
local p1, _, g1 = C.count(FS)
local p2, _, g2 = C.count(FT)
return ("lights: %d poles at %d junctions (%d parts, %d SurfaceGuis)%s; stop signs: %d (%d parts, %d SurfaceGuis)")
	:format(poles, junctions, p1, g1, notIn, stops, p2, g2)
