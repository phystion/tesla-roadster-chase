-- build/map/bridgedeck.lua (main, 2026-10-27; user, on the Ring's west drawbridge: "the bridge im on
-- remove the gap and make it a bridge across", "i dont like the red and white paint for it either it
-- should just be road"). Turns roads.lua's open drawbridge (Map.Roads.Bridge) into a plain road
-- bridge:
--   * the two raised leaves (LeafNorth / LeafSouth: the ramp decks with their red / white chevrons),
--     the red strips on their tips and the girders / side rails on them move to
--     ServerStorage.BridgeDeck2026_10_27_Removed (attribute RevertParent), and so do the BridgeJump /
--     BridgeJump2 stunt gates (driving across would pay the jump), and the 12 breakable barrels
--     that lined the jump's approaches in the outer lanes (escapes.lua; user, same day: "Remove the
--     12 barrels on the bridge approaches": AI traffic may cross the bridge);
--   * one flat deck spans the canyon between the approach decks (a copy of one: the same surface,
--     its top at ROAD_TOP), the approach barriers carry on across it (copies) and two steel girders
--     under it reach the blocks under the hinges;
--   * RW_BS .. RW_BN is painted like the rest of the Ring (roads.lua's highway lines: edge lines,
--     double yellow, dashed lanes 12 on / 40 in the Ring's own dash phase), the approach decks too.
-- The hinge towers, their lights and the blocks under the hinges stay (a lowered bascule bridge).
-- RoadNetwork has the edge RW_BS-RW_BN since the same day. Owns Map.Roads.Bridge.Deck and the
-- Paint guis it adds to the approach decks (all tagged BridgeDeck2026_10_27).
-- _G.BridgeDeckDryRun = true: change nothing, report what would move and be built.
-- _G.BridgeDeckRevert = true: everything moved goes back, the deck and its paint are deleted.
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/bridgedeck.lua", true))()

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3
local MAT = Enum.Material

local TAG = "BridgeDeck2026_10_27"
local DRY = _G.BridgeDeckDryRun == true
local REVERT = _G.BridgeDeckRevert == true
local TOP = RN.ROAD_TOP
local THICK = 2
local X = RN.RingBounds.W
local W = 66
local RIM_N, RIM_S = 60, 240 -- the canyon's rims at the ring (roads.lua's Bridge section)
local N = RN.Nodes
local zBN, zBS = N.RW_BN.Z, N.RW_BS.Z

local map = L.map()
local bridge = map:FindFirstChild("Roads") and map.Roads:FindFirstChild("Bridge")
assert(bridge, "no Map.Roads.Bridge")
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- put back / clear an earlier run -----------------------------------------------------------
local removed = ServerStorage:FindFirstChild("BridgeDeck2026_10_27_Removed")
local function resolve(path: string): Instance?
	local node: Instance? = game
	for name in string.gmatch(path, "[^%.]+") do
		if node == game and name == "Workspace" then
			node = workspace
		elseif node then
			node = node:FindFirstChild(name)
		end
	end
	return node
end
if not DRY then
	local back = 0
	if removed then
		for _, inst in removed:GetChildren() do
			local parent = resolve(inst:GetAttribute("RevertParent") or "")
			if parent then
				inst:SetAttribute("RevertParent", nil)
				inst.Parent = parent
				back += 1
			end
		end
		if #removed:GetChildren() == 0 then
			removed:Destroy()
			removed = nil
		end
	end
	local cleared = 0
	for _, inst in CollectionService:GetTagged(TAG) do
		if inst.Parent and inst:IsDescendantOf(workspace) then
			inst:Destroy()
			cleared += 1
		end
	end
	say("cleared: %d moved instances put back, %d tagged instances deleted", back, cleared)
	if REVERT then
		return table.concat(report, "\n")
	end
end

-- what goes: the raised leaves and everything lying along them (tilted), the jump's stunt gates ---------
local toMove: { Instance } = {}
local deckProto: BasePart? = nil
local approachDecks: { BasePart } = {}
local barrierProtos: { [number]: BasePart } = {}
for _, p in bridge:GetChildren() do
	if p:IsA("BasePart") then
		local z = p.Position.Z
		local tilted = math.abs(p.CFrame.LookVector.Y) > 0.1
		if p.Name == "LeafNorth" or p.Name == "LeafSouth" or (tilted and z > RIM_N - 5 and z < RIM_S + 5) then
			table.insert(toMove, p)
		elseif not tilted and ((z > zBN and z < RIM_N) or (z > RIM_S and z < zBS)) then
			if p.Size.X >= W - 1 and p.Size.Y < 3 then -- (not the blocks under the hinges)
				table.insert(approachDecks, p)
				deckProto = deckProto or p
			elseif math.abs(p.Size.X - 2) < 0.1 and math.abs(math.abs(p.Position.X - X) - 34) < 1 then
				barrierProtos[if p.Position.X > X then 1 else -1] = p
			end
		end
	end
end
local gates = map:FindFirstChild("StuntGates")
for _, name in { "BridgeJump", "BridgeJump2" } do
	local g = gates and gates:FindFirstChild(name)
	if g then
		table.insert(toMove, g)
	end
end
-- the barrels on the approaches (Map.Escapes.Breakables; escapes.lua puts them back if re-run)
local esc = map:FindFirstChild("Escapes")
local brk = esc and esc:FindFirstChild("Breakables")
for _, p in (if brk then brk:GetChildren() else {}) do
	if p:IsA("BasePart") and p.Name == "Barrel" and math.abs(p.Position.X - X) < 40 and p.Position.Z > zBN - 30 and p.Position.Z < zBS + 30 then
		table.insert(toMove, p)
	end
end
assert(deckProto and #approachDecks == 2, "approach decks not found (" .. #approachDecks .. ")")
assert(barrierProtos[1] and barrierProtos[-1], "approach barriers not found")
for _, inst in toMove do
	local kids = if inst:IsA("Folder") then #inst:GetChildren() else 0
	say("%s %s %s", if DRY then "would move" else "moves", inst:GetFullName(), if kids > 0 then "(" .. kids .. " gates)" else "")
end
if DRY then
	say("would build: a deck %d long, 2 barriers, 2 girders; paint RW_BS..RW_BN (%d studs)", RIM_S - RIM_N, zBS - zBN)
	return table.concat(report, "\n")
end
for _, inst in toMove do
	if not removed then
		removed = Instance.new("Folder")
		removed.Name = "BridgeDeck2026_10_27_Removed"
		removed.Parent = ServerStorage
	end
	inst:SetAttribute("RevertParent", (inst.Parent :: Instance):GetFullName())
	inst.Parent = removed
end

-- build ----------------------------------------------------------------------------------------
local folder = Instance.new("Folder")
folder.Name = "Deck"
folder.Parent = bridge
CollectionService:AddTag(folder, TAG)
local span = RIM_S - RIM_N
local midZ = (RIM_N + RIM_S) / 2
local proto = deckProto :: BasePart
local deck = proto:Clone()
deck.Name = "Deck"
deck:ClearAllChildren()
deck.Size = V3(proto.Size.X, proto.Size.Y, span + 0.1)
deck.CFrame = proto.CFrame.Rotation + V3(X, proto.Position.Y, midZ)
CollectionService:AddTag(deck, TAG)
deck.Parent = folder
for side, b in barrierProtos do
	local c = b:Clone()
	c.Name = "Barrier"
	c:ClearAllChildren()
	c.Size = V3(b.Size.X, b.Size.Y, span + 0.1)
	c.CFrame = b.CFrame.Rotation + V3(b.Position.X, b.Position.Y, midZ)
	CollectionService:AddTag(c, TAG)
	c.Parent = folder
end
-- steel girders under the deck, into the blocks under the hinges (the leaves had the same)
for _, side in { 1, -1 } do
	L.part({
		Name = "Girder", Size = V3(3, 5, span + 12), CFrame = CFrame.new(X + side * 26, TOP - THICK - 2.5, midZ),
		Material = MAT.Metal, Color = L.C.DarkMetal, CanCollide = false, CanQuery = false, CastShadow = false,
		Tags = { TAG }, Parent = folder,
	})
end

-- paint: the Ring's arc at RW_BS (roads.lua: flat distances from the chain's first node), so the
-- dashes go on in its 12 / 40 phase; s = studs east of the centre line (the lines are symmetric)
local ring = nil
for _, ch in RN.Chains do
	if ch.name == "Ring" then
		ring = ch
	end
end
assert(ring, "no Ring chain")
local A0 = nil
local arc = 0
for i, nm in ring.nodes do
	if nm == "RW_BS" then
		A0 = arc
		break
	end
	local nx = ring.nodes[i % #ring.nodes + 1]
	arc += L.flat(N[nx] - N[nm]).Magnitude
end
assert(A0, "RW_BS not on the Ring")
local A1 = A0 + (zBS - zBN)
local function at(a: number, s: number): Vector3
	return V3(X + s, TOP, zBS - (a - A0)) -- northward from RW_BS
end
local white, yellow = L.C.LineWhite, L.C.LineYellow
local strokes = 0
local function line(a0: number, a1: number, s: number, width: number, color: Color3)
	strokes += L.paintLine(at(a0, s), at(a1, s), width, color, { up = Vector3.yAxis })
end
for _, s in { W / 2 - 1.5, -(W / 2 - 1.5) } do
	line(A0, A1, s, 0.6, white)
end
for _, s in { 0.7, -0.7 } do
	line(A0, A1, s, 0.45, yellow)
end
for _, s in { -22, -11, 11, 22 } do
	local k = math.floor(A0 / 40)
	while k * 40 < A1 do
		local d0, d1 = math.max(A0, k * 40), math.min(A1, k * 40 + 12)
		if d1 > d0 + 0.5 then
			line(d0, d1, s, 0.5, white)
		end
		k += 1
	end
end
-- the approach decks had no paint: their new guis belong to this build
for _, p in approachDecks do
	for _, g in p:GetChildren() do
		if g:IsA("SurfaceGui") and g.Name == "Paint" then
			CollectionService:AddTag(g, TAG)
		end
	end
end
L.sanitize(folder)
say("built: %d parts (deck %d long, top %.2f), %d painted strokes; %d instances moved to ServerStorage", L.count(folder), span, deck.Position.Y + deck.Size.Y / 2, strokes, #toMove)
return table.concat(report, "\n")
