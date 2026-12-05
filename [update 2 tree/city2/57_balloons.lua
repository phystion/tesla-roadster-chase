-- city2/57_balloons.lua: City 2's HOT AIR BALLOONS (user: "hot air balloons, futuristic"). Built from plain parts (no
-- imported mesh): a round envelope in two colours' worth of pieces (a ball, a three-step skirt, a glowing band), four
-- cables, a burner, and under it A ROUND LANDING DECK instead of a basket: 56 across, solid, with a glowing rim and 26
-- studs of open air between it and the envelope, so a flying car comes in from the side and lands on it. A balloon over
-- the ground has a thin tether down to it. Nothing moves (the ferry balloon of the plan needs code: not here).
-- Where (W-relative numbers below): a STAIR OF SEVEN from the balloon field's three launch pads up over the mountain's
-- foot to the summit pad; two beside the highway towards the West Gate; three over the
-- Halo's corners that have no skyway; one over the charge plaza; the big one high over the balloon field (14; the Sky Ferry, drawn by each client, docks beside the Spire's deck).
-- Each deck is the place a quest can use later (a token, a checkpoint pad, a ring over it): attributes BalloonId and
-- DeckTop on the model. Owns Map.City2Balloons.
--   mode "apply" | "undo"
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local MAT = Enum.Material
local map = C.map
local old = map:FindFirstChild("City2Balloons")
if old then old:Destroy() end
if mode == "undo" then return "balloons removed" end
local root = Instance.new("Folder")
root.Name = "City2Balloons"
local CX, CZ = W.City.x, W.City.z
local function ang(k: number): number
	return math.pi + k * math.pi / 3
end
-- two-colour looks: the envelope, its skirt and band
local LOOKS = {
	{ Color3.fromRGB(226, 60, 64), Color3.fromRGB(244, 240, 232), Color3.fromRGB(255, 196, 70) }, -- red / cream, amber band
	{ Color3.fromRGB(40, 150, 214), Color3.fromRGB(244, 240, 232), Color3.fromRGB(70, 226, 255) }, -- blue / cream, cyan band
	{ Color3.fromRGB(246, 176, 40), Color3.fromRGB(226, 84, 40), Color3.fromRGB(255, 240, 150) }, -- amber / orange
	{ Color3.fromRGB(122, 70, 200), Color3.fromRGB(244, 240, 232), Color3.fromRGB(240, 120, 255) }, -- violet / cream, pink band
	{ Color3.fromRGB(40, 176, 120), Color3.fromRGB(244, 240, 232), Color3.fromRGB(140, 255, 190) }, -- green / cream
	{ Color3.fromRGB(26, 34, 58), Color3.fromRGB(70, 226, 255), Color3.fromRGB(70, 226, 255) }, -- navy / cyan
}
local function cyl(parent: Instance, name: string, x: number, y0: number, y1: number, z: number, radius: number, props: { [string]: any }): BasePart
	return L.part(C.with(props, { Name = name, Shape = Enum.PartType.Cylinder, Size = V3(y1 - y0, radius * 2, radius * 2),
		CFrame = CFrame.new(x, (y0 + y1) / 2, z) * CFrame.Angles(0, 0, math.pi / 2), Parent = parent }))
end
local function balloon(id: string, x: number, y: number, z: number, look: number, scale: number?, tether: boolean?): Model
	local s = scale or 1
	local body, trim, glow = LOOKS[look][1], LOOKS[look][2], LOOKS[look][3]
	local m = Instance.new("Model")
	m.Name = "Balloon_" .. id
	-- (SmoothPlastic: under the game's light Fabric turned every colour dull and dark)
	local FAB = { Material = MAT.SmoothPlastic, CastShadow = true }
	local soft = { Material = MAT.SmoothPlastic, CanCollide = true, CastShadow = false }
	-- the deck: solid, its top at y
	local deck = cyl(m, "Deck", x, y - 2.4 * s, y, z, 28 * s, { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(196, 196, 192) })
	local rim = cyl(m, "DeckGlow", x, y - 1.6 * s, y - 0.8 * s, z, 28.6 * s, { Material = MAT.Neon, Color = glow, CanCollide = false, CastShadow = false })
	rim.CanQuery = false
	-- the envelope: a three-step skirt up to the ball; its mouth 26 above the deck
	local e0 = y + 26 * s
	cyl(m, "Skirt", x, e0, e0 + 6 * s, z, 9 * s, C.with(soft, { Color = trim }))
	cyl(m, "Skirt", x, e0 + 6 * s, e0 + 13 * s, z, 15.5 * s, C.with(soft, { Color = body }))
	cyl(m, "Skirt", x, e0 + 13 * s, e0 + 21 * s, z, 22.5 * s, C.with(soft, { Color = trim }))
	local R = 32 * s
	local centre = e0 + 15 * s + R
	L.part(C.with(FAB, { Name = "Envelope", Shape = Enum.PartType.Ball, Size = V3(R * 2, R * 2, R * 2), CFrame = CFrame.new(x, centre, z), Color = body, Parent = m }))
	local band = cyl(m, "Band", x, centre - 3 * s, centre + 3 * s, z, R + 0.5 * s, { Material = MAT.Neon, Color = glow, CanCollide = false, CastShadow = false })
	band.CanQuery = false
	L.deco({ Name = "Crown", Shape = Enum.PartType.Ball, Size = V3(9 * s, 9 * s, 9 * s), CFrame = CFrame.new(x, centre + R - 1.5 * s, z), Material = MAT.SmoothPlastic, Color = trim, Parent = m })
	-- the burner and four cables from the deck's edge to the envelope's mouth
	L.deco({ Name = "Burner", Size = V3(4 * s, 5 * s, 4 * s), CFrame = CFrame.new(x, e0 - 5 * s, z), Material = MAT.Neon, Color = Color3.fromRGB(255, 190, 90), Parent = m })
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		local p0 = V3(x + math.cos(a) * 24 * s, y, z + math.sin(a) * 24 * s)
		local p1 = V3(x + math.cos(a) * 8 * s, e0 + 1, z + math.sin(a) * 8 * s)
		L.deco({ Name = "Cable", Size = V3(0.5, 0.5, (p1 - p0).Magnitude), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Material = MAT.Metal, Color = L.C.DarkMetal, Parent = m })
	end
	if tether ~= false then
		local g = C.groundY(x, z, y - 3) or W.SURF
		local rr = workspace:Raycast(V3(x, y - 3, z), V3(0, -(y + 60), 0)) -- (whatever is under it: a pad, a road, the ground)
		if rr then g = rr.Position.Y end
		if y - 2.4 * s - g > 6 then
			L.deco({ Name = "Tether", Size = V3(0.6, y - 2.4 * s - g, 0.6), CFrame = CFrame.new(x, (y - 2.4 * s + g) / 2, z), Material = MAT.Metal, Color = L.C.DarkMetal, Parent = m })
		end
	end
	m.PrimaryPart = deck
	m:SetAttribute("BalloonId", id)
	m:SetAttribute("DeckTop", V3(x, y, z))
	m:SetAttribute("DeckRadius", 28 * s)
	m:SetAttribute("City2", true)
	m.Parent = root
	return m
end

C.waypoint("Before City 2 balloons")
local list = {}
local function add(id: string, x: number, y: number, z: number, look: number, scale: number?, tether: boolean?)
	table.insert(list, { id = id, x = x, y = y, z = z, look = look, scale = scale or 1, tether = tether })
end
-- THE USER, 2026-11-14, after seeing fifteen: "there are too many weather balloons". Only the quest's stair is left, and
-- that with five balloons instead of seven: from the balloon field's first launch pad up over the mountain's face to
-- the summit pad, about 180 apart (deck edge to deck edge ~125), 48 / 40 / 26 / 11 up. (Gone: the two more over the
-- field's pads, the two by the highway, the three over the Halo, the one over the charge plaza, the big one. The Sky
-- Ferry, drawn by each client, is the only other balloon.)
local F = W.Field
local padZ = F.z0 + 50
local sp = W.Summit.pos
add("Stair1", 4395, W.Level + 46, padZ, 1)
add("Stair2", 4450, 110, 250, 2)
add("Stair3", 4420, 150, 70, 3)
add("Stair4", 4390, 176, -110, 4)
add("Stair5", sp.X + 30, sp.Y + 62, sp.Z - 30, 5)
W.StairIds = { "Stair1", "Stair2", "Stair3", "Stair4", "Stair5" }
local hits = {}
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude
op.FilterDescendantsInstances = { root }
for _, b in list do
	balloon(b.id, b.x, b.y, b.z, b.look, b.scale, b.tether)
end
root.Parent = map
-- nothing else may stand in a balloon's own space (its deck up to its crown)
for _, b in list do
	local s = b.scale
	local h = 2.4 * s + 26 * s + 15 * s + 64 * s
	local cf = CFrame.new(b.x, b.y - 2.4 * s + h / 2, b.z)
	for _, p in workspace:GetPartBoundsInBox(cf, V3(66 * s, h, 66 * s), op) do
		if p ~= workspace.Terrain and p.Transparency < 1 then
			hits[b.id] = (hits[b.id] or "") .. " " .. p:GetFullName()
			break
		end
	end
end
C.waypoint("City 2 balloons")
local parts = C.count(root)
local bad = {}
for id, what in hits do table.insert(bad, id .. ":" .. what) end
local rows = {}
for _, b in list do table.insert(rows, ("%s (%.0f, %.0f, %.0f)%s"):format(b.id, b.x, b.y, b.z, if b.scale ~= 1 then " x" .. b.scale else "")) end
return ("%d balloons, %d parts; decks 56 across (the big one 101): %s\nin a balloon's space: %s"):format(#list, parts, table.concat(rows, "; "), if #bad > 0 then table.concat(bad, " | ") else "nothing")
