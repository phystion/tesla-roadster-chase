-- build/map/ambient.lua: AMBIENT VFX, the fall city's quiet life (user, 2026-10-20: "like in
-- north pole add vfx for the map"; "make vfx ... more realistic"). Subtle, lit by the scene
-- (LightInfluence 1) except real light sources (fireflies, welding sparks).
--   Leaves     a ParticleEmitter in each street/park tree's crown (and every 2nd forest tree
--              near a road): single leaves in the crown's colour tumble down on a breeze
--   Motes      fine dust in the pools of downtown / Home / pier lamps (night)
--   Mist       thin ground-hugging banks (flattened by Squash) over the viaduct valley's
--              creek, the forest ravine and the sea; denser at dusk and night
--   Steam      wisps from painted manholes on downtown streets
--   Smoke      slow grey plumes from roof stacks on the industrial warehouses
--   Spray      fine sea spray along the waterline, pulsing like breaking waves
--   Fireflies  a few blinking specks over the downtown park lawns (night)
--   Sparks     blue-white welding sparks at two industrial dock doors, in short bursts
-- Every emitter starts disabled and is tagged "AmbientVfx" with attributes Kind, Range
-- (camera distance that enables it), Rate (base rate) and Night ("night" = night only).
-- The client's AmbientVfxController enables only what is near the camera, scales mist by
-- the time of day and pulses spray and sparks. Emitters stream with the map.
-- Owns Map.Ambient (anchor parts) and adds emitters/manhole paint to other folders'
-- parts: rerun after roads/city/forest/coast/industrial rebuilds (order: ... finish ->
-- ambient -> breakables -> bounds -> verify).

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3, CF = L.V3, L.CF
local NS, CS = NumberSequence.new, ColorSequence.new
local NSK = NumberSequenceKeypoint.new

local map = L.map()
local amb = L.folder(map, "Ambient", true)
local rng = Random.new(2026)
local report = {}

-- textures: Roblox's built-in smoke puff (always loads) and one white leaf silhouette that
-- takes the tree's colour ("Leaf Icon - Colorable - Transparent Background", decal
-- 128125396224463 by water_dragon13, 2024-10-19; image 131949649160319), soft glow dot from
-- the North Pole template's lights (4509687978)
-- (2026-10-20: the Codex textures in assets/vfx replace these at runtime once their ids are in
-- Shared/VfxTextures: AmbientVfxController swaps them by emitter Kind, so no rebuild is needed)
local TEX = {
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	leaf = "rbxassetid://131949649160319",
	dot = "rbxassetid://4509687978",
}

-- clear what an earlier run added to other folders
for _, d in map:GetDescendants() do
	if d:IsA("ParticleEmitter") and CollectionService:HasTag(d, "AmbientVfx") then
		d:Destroy()
	elseif d:IsA("Frame") and d.Name == "Manhole" then
		d:Destroy()
	end
end

local counts = {}
local function emitter(parent: Instance, kind: string, range: number, props: { [string]: any }, night: boolean?): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Ambient" .. kind
	e.Enabled = false
	e.LightInfluence = 1
	e.LightEmission = 0
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	for k, v in props do
		(e :: any)[k] = v
	end
	e:SetAttribute("Kind", kind)
	e:SetAttribute("Range", range)
	e:SetAttribute("Rate", e.Rate)
	if night then
		e:SetAttribute("Night", "night")
	end
	CollectionService:AddTag(e, "AmbientVfx")
	e.Parent = parent
	counts[kind] = (counts[kind] or 0) + 1
	return e
end

local function anchor(name: string, cf: CFrame, size: Vector3, parent: Instance?): BasePart
	return L.zone({ Name = name, CFrame = cf, Size = size, Parent = parent or amb })
end

local function nearRoad(p: Vector3, dist: number): boolean
	for _, e in RN.Edges do
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		if (ap - ab * t).Magnitude < dist + e.width / 2 then
			return true
		end
	end
	return false
end

----------------------------------------------------------------------------------------
-- Leaves
----------------------------------------------------------------------------------------
do
	local n, forestN = 0, 0
	for _, m in map:GetDescendants() do
		if m:IsA("Model") and (m.Name == "Tree1" or m.Name == "Tree3") then
			local top = m:GetFullName():match("^Workspace%.Map%.([^%.]+)")
			local ok = top ~= "Forest"
			if not ok then
				forestN += 1
				ok = forestN % 2 == 0 and nearRoad(m:GetPivot().Position, 90)
			end
			if ok then
				local crown, vol = nil, 0
				for _, d in m:GetChildren() do
					if d:IsA("BasePart") and d.Name == "Foliage" then
						local v = d.Size.X * d.Size.Y * d.Size.Z
						if v > vol then
							crown, vol = d, v
						end
					end
				end
				if crown then
					local c = crown.Color
					local leaf = Color3.new(c.R * 0.92, c.G * 0.88, c.B * 0.85)
					emitter(crown, "Leaves", 170, {
						Texture = TEX.leaf,
						Color = CS({ ColorSequenceKeypoint.new(0, leaf), ColorSequenceKeypoint.new(1, leaf:Lerp(Color3.fromRGB(96, 70, 40), 0.35)) }),
						Size = NS({ NSK(0, 0.45, 0.08), NSK(1, 0.4, 0.08) }),
						Transparency = NS({ NSK(0, 0.05), NSK(0.85, 0.05), NSK(1, 1) }),
						Lifetime = NumberRange.new(8, 12),
						Rate = 0.6,
						Speed = NumberRange.new(0.2, 0.7),
						SpreadAngle = Vector2.new(70, 70),
						Acceleration = V3(0.9, -1.5, 0.4), -- a light breeze from the west
						Drag = 0.45,
						Rotation = NumberRange.new(0, 360),
						RotSpeed = NumberRange.new(-150, 150),
						Shape = Enum.ParticleEmitterShape.Box,
						ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
					})
					n += 1
				end
			end
		end
	end
	table.insert(report, "leaf emitters " .. n)
end
task.wait()

----------------------------------------------------------------------------------------
-- Motes in lamp pools (night): downtown, Home, the pier and the quay
----------------------------------------------------------------------------------------
local MOTE_LAMPS = { StreetLamp = true, ParkLamp = true, PierLamp = true, QuayLamp = true, BoardwalkLamp = true, LotLamp = true, LaneLamp = true }
do
	local n = 0
	for _, folderName in { "Downtown", "Home", "Coast", "Uptown" } do
		local f = map:FindFirstChild(folderName)
		if f then
			for _, l in f:GetDescendants() do
				if (l:IsA("SpotLight") or l:IsA("PointLight")) and l.Parent and l.Parent.Name == "Glow" then
					local lampName = l.Parent.Parent and l.Parent.Parent.Name or ""
					if MOTE_LAMPS[lampName] then
						local head = l.Parent.Position
						local h = math.max(6, head.Y - 1)
						local a = anchor("Motes", CF(head.X, head.Y - h / 2 - 0.5, head.Z), V3(12, h, 12))
						emitter(a, "Motes", 90, {
							Texture = TEX.dot,
							Color = CS(Color3.fromRGB(236, 238, 244)),
							Size = NS({ NSK(0, 0.06, 0.02), NSK(1, 0.06, 0.02) }),
							Transparency = NS({ NSK(0, 1), NSK(0.2, 0.35), NSK(0.8, 0.35), NSK(1, 1) }),
							Lifetime = NumberRange.new(5, 8),
							Rate = 1.2,
							Speed = NumberRange.new(0.05, 0.25),
							SpreadAngle = Vector2.new(180, 180),
							Acceleration = V3(0.05, 0.02, 0.03),
							Drag = 1,
							LightInfluence = 1,
							LightEmission = 0.2,
							Shape = Enum.ParticleEmitterShape.Box,
							ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
						}, true)
						n += 1
					end
				end
			end
		end
	end
	table.insert(report, "mote emitters " .. n)
end

----------------------------------------------------------------------------------------
-- Mist over water: the viaduct valley creek, the forest ravine, the sea
----------------------------------------------------------------------------------------
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.FilterDescendantsInstances = { workspace.Terrain }
waterParams.IgnoreWater = false
local function waterAt(x: number, z: number): number?
	local r = workspace:Raycast(V3(x, 80, z), V3(0, -140, 0), waterParams)
	if r and r.Material == Enum.Material.Water then
		return r.Position.Y
	end
	return nil
end

local function mist(x: number, z: number, y: number, w: number, d: number, range: number)
	local a = anchor("Mist", CF(x, y + 1.2, z), V3(w, 1.5, d))
	emitter(a, "Mist", range, {
		Texture = TEX.smoke,
		Color = CS(Color3.fromRGB(206, 212, 220)),
		Size = NS({ NSK(0, 9, 2), NSK(0.5, 15, 3), NSK(1, 19, 3) }),
		Squash = NS({ NSK(0, -0.55), NSK(1, -0.6) }), -- flat banks that hug the water
		Transparency = NS({ NSK(0, 1), NSK(0.25, 0.85), NSK(0.75, 0.88), NSK(1, 1) }),
		Lifetime = NumberRange.new(18, 26),
		Rate = 0.22,
		Speed = NumberRange.new(0.2, 0.6),
		SpreadAngle = Vector2.new(180, 5),
		Acceleration = V3(0.12, 0, 0.05),
		Drag = 0.2,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-3, 3),
		Shape = Enum.ParticleEmitterShape.Box,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	})
end
do
	local n = 0
	local VIA = RN.Viaduct
	local vz = (VIA.z1 + VIA.z2) / 2
	for x = -2650, -1750, 110 do
		local y = waterAt(x, vz)
		if y then
			mist(x, vz, y, 90, 60, 520)
			n += 1
		end
	end
	for x = -1760, -1040, 120 do
		local best = nil
		for dz = -40, 40, 10 do
			local y = waterAt(x, 150 + dz)
			if y then
				best = y
				break
			end
		end
		if best then
			mist(x, 150, best, 90, 40, 420)
			n += 1
		end
	end
	for x = -1900, 3400, 220 do
		local z = RN.shoreZ(x) + 70
		local y = waterAt(x, z)
		if y then
			mist(x, z, y, 200, 80, 650)
			n += 1
		end
	end
	table.insert(report, "mist emitters " .. n)
end
task.wait()

----------------------------------------------------------------------------------------
-- Steam from manholes on the downtown streets (painted covers, no parts on the road)
----------------------------------------------------------------------------------------
do
	local n = 0
	local roads = map.Roads:FindFirstChild("City")
	local cands = {}
	if roads then
		for _, p in roads:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "Asphalt" and p.Size.Magnitude > 150 then
				table.insert(cands, p)
			end
		end
	end
	table.sort(cands, function(a, b)
		return a.Position.X + a.Position.Z * 0.001 < b.Position.X + b.Position.Z * 0.001
	end)
	for i, p in cands do
		if i % 2 == 1 then
			local long = if p.Size.X > p.Size.Z then p.CFrame.RightVector else -p.CFrame.LookVector
			local side = long:Cross(Vector3.yAxis).Unit
			local len = math.max(p.Size.X, p.Size.Z)
			local at = p.Position + long * (rng:NextNumber(-0.3, 0.3) * len) + side * (if i % 4 == 1 then 4 else -4) + V3(0, p.Size.Y / 2, 0)
			-- the cover: a dark disc painted on the asphalt (SurfaceGui, like the lines)
			local face = L.paintFace(p, Vector3.yAxis)
			local fr = L.paintSeg(p, face, at - long * 1.2, at + long * 1.2, 2.4, Color3.fromRGB(46, 46, 48), 0.05)
			if fr then
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = fr
				fr.Name = "Manhole"
				local ring = Instance.new("UIStroke")
				ring.Color = Color3.fromRGB(70, 70, 72)
				ring.Thickness = 2
				ring.Parent = fr
			end
			local a = anchor("Steam", CF(at + V3(0, 0.15, 0)), V3(1.6, 0.2, 1.6))
			emitter(a, "Steam", 140, {
				Texture = TEX.smoke,
				Color = CS(Color3.fromRGB(228, 230, 234)),
				Size = NS({ NSK(0, 1.1, 0.3), NSK(0.4, 3, 0.6), NSK(1, 5, 1) }),
				Transparency = NS({ NSK(0, 1), NSK(0.12, 0.82), NSK(0.6, 0.9), NSK(1, 1) }),
				Lifetime = NumberRange.new(3, 5),
				Rate = 4,
				Speed = NumberRange.new(1.4, 2.4),
				SpreadAngle = Vector2.new(12, 12),
				Acceleration = V3(0.7, 0.5, 0.3),
				Drag = 0.6,
				Rotation = NumberRange.new(0, 360),
				RotSpeed = NumberRange.new(-25, 25),
				EmissionDirection = Enum.NormalId.Top,
			})
			n += 1
		end
	end
	table.insert(report, "steam vents " .. n)
end

----------------------------------------------------------------------------------------
-- Industrial roof stacks (industrial.lua builds the stacks: Map.Industrial...Stack)
----------------------------------------------------------------------------------------
do
	local n = 0
	local ind = map:FindFirstChild("Industrial")
	if ind then
		for _, s in ind:GetDescendants() do
			if s:IsA("BasePart") and s.Name == "Stack" then
				local top = s.Position + V3(0, s.Size.X / 2 + 0.5, 0) -- cylinder: X is its length (stood upright)
				local a = anchor("Smoke", CF(top), V3(1.6, 0.4, 1.6))
				emitter(a, "Smoke", 900, {
					Texture = TEX.smoke,
					Color = CS({ ColorSequenceKeypoint.new(0, Color3.fromRGB(104, 104, 108)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 152, 156)) }),
					Size = NS({ NSK(0, 3, 0.5), NSK(0.5, 10, 1.5), NSK(1, 18, 2) }),
					Transparency = NS({ NSK(0, 0.3), NSK(0.45, 0.55), NSK(1, 1) }),
					Lifetime = NumberRange.new(12, 16),
					Rate = 3,
					Speed = NumberRange.new(4.5, 6),
					SpreadAngle = Vector2.new(8, 8),
					Acceleration = V3(2, 0.2, 0.8),
					Drag = 0.35,
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-12, 12),
					EmissionDirection = Enum.NormalId.Top,
				})
				n += 1
			end
		end
		-- welding sparks at two dock doors (blue-white arc light, short bursts)
		local docks = {}
		for _, d in ind:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "DockLit" then
				table.insert(docks, d)
			end
		end
		for i = 1, math.min(2, #docks) do
			local d = docks[i * 2] or docks[i]
			local a = anchor("Sparks", CF(d.Position + V3(-2.5, -4.5, 0)), V3(0.4, 0.4, 0.4))
			local e = emitter(a, "Sparks", 160, {
				Texture = TEX.dot,
				Color = CS(Color3.fromRGB(214, 228, 255)),
				Size = NS({ NSK(0, 0.09), NSK(1, 0.03) }),
				Transparency = NS({ NSK(0, 0), NSK(1, 0.6) }),
				Lifetime = NumberRange.new(0.35, 0.8),
				Rate = 30,
				Speed = NumberRange.new(6, 13),
				SpreadAngle = Vector2.new(55, 55),
				Acceleration = V3(0, -40, 0),
				Drag = 0.8,
				LightInfluence = 0,
				LightEmission = 1,
				Brightness = 3,
				EmissionDirection = Enum.NormalId.Left,
			})
			local pl = Instance.new("PointLight")
			pl.Name = "ArcLight"
			pl.Color = Color3.fromRGB(200, 220, 255)
			pl.Range = 10
			pl.Brightness = 0
			pl.Shadows = false
			pl.Parent = a
			local _ = e
		end
	end
	table.insert(report, "smoke stacks " .. n)
end

----------------------------------------------------------------------------------------
-- Sea spray along the waterline (pulsed by the controller like breaking waves)
----------------------------------------------------------------------------------------
do
	local n = 0
	for x = -1500, 3400, 80 do
		if x < 2230 or x > 2970 then -- not inside the harbour basin
			local z = RN.shoreZ(x)
			local y = nil
			local zz = z
			for dz = 0, 30, 6 do
				y = waterAt(x, z + dz)
				if y then
					zz = z + dz
					break
				end
			end
			if y then
				local a = anchor("Spray", CF(x, y + 0.8, zz + 1), V3(60, 0.6, 3))
				emitter(a, "Spray", 170, {
					Texture = TEX.smoke,
					Color = CS(Color3.fromRGB(240, 244, 248)),
					Size = NS({ NSK(0, 0.8, 0.3), NSK(1, 2.6, 0.5) }),
					Transparency = NS({ NSK(0, 0.35), NSK(0.5, 0.6), NSK(1, 1) }),
					Lifetime = NumberRange.new(0.8, 1.5),
					Rate = 18,
					Speed = NumberRange.new(3.5, 7),
					SpreadAngle = Vector2.new(30, 30),
					Acceleration = V3(0, -14, -1),
					Drag = 0.6,
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-60, 60),
					EmissionDirection = Enum.NormalId.Top,
					Shape = Enum.ParticleEmitterShape.Box,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				})
				n += 1
			end
		end
	end
	table.insert(report, "spray emitters " .. n)
end

----------------------------------------------------------------------------------------
-- Fireflies over the downtown park lawns (night)
----------------------------------------------------------------------------------------
do
	local n = 0
	for _, p in { { -100, -40 }, { -40, 60 }, { 30, -60 }, { 40, 80 }, { -110, 70 }, { -30, -10 } } do
		local gy = L.groundAt(V3(p[1], 0, p[2]), 60) or 0
		local a = anchor("Fireflies", CF(p[1], gy + 3, p[2]), V3(36, 4, 36))
		emitter(a, "Fireflies", 130, {
			Texture = TEX.dot,
			Color = CS(Color3.fromRGB(214, 255, 150)),
			Size = NS({ NSK(0, 0.16, 0.04), NSK(1, 0.16, 0.04) }),
			-- slow blinks: off, glow, off, glow
			Transparency = NS({ NSK(0, 1), NSK(0.15, 0.1), NSK(0.3, 1), NSK(0.55, 1), NSK(0.7, 0.15), NSK(0.85, 1), NSK(1, 1) }),
			Lifetime = NumberRange.new(5, 8),
			Rate = 1,
			Speed = NumberRange.new(0.2, 0.6),
			SpreadAngle = Vector2.new(180, 180),
			Acceleration = V3(0, 0.05, 0),
			Drag = 0.6,
			LightInfluence = 0,
			LightEmission = 1,
			Brightness = 2,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}, true)
		n += 1
	end
	table.insert(report, "firefly emitters " .. n)
end

local total = 0
for _, v in counts do
	total += v
end
table.insert(report, string.format("total ambient emitters %d, anchor parts %d", total, #amb:GetChildren()))
return table.concat(report, "\n")
