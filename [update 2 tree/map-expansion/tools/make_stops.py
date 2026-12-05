"""Makes 63_stops.lua (roadside stops) from 61_stuntbays.lua: the same road work (barrier opened, apron, tapers, outer
barrier), other content (a row of small buildings and houses). Run again after a change to 61's road work."""
import os

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = open(os.path.join(HERE, "61_stuntbays.lua"), "rb").read().decode("ascii")
NL = chr(10)
TAB = chr(9)


def sub(a, b):
    global d
    assert d.count(a) == 1, a[:70]
    d = d.replace(a, b)


sub("-- map-expansion/61_stuntbays.lua: STUNTS BUILT INTO THE HIGHWAYS",
    "-- map-expansion/63_stops.lua: ROADSIDE STOPS BUILT INTO THE HIGHWAYS (the user, 2026-11-21: \"fill the empty space" + NL
    + "-- across the entire mapp too either sections with buildings on the sides, or other roads/sideroads, or other places" + NL
    + "-- and activities where the players can go\"). MADE BY tools/make_stops.py FROM 61_stuntbays.lua: edit that or the" + NL
    + "-- tool, not this file. A STOP = a stunt bay's road work (the barrier opened, a paved apron beside the deck, tapers," + NL
    + "-- an outer barrier) 170 deep, with a row of the main area's small buildings and the towns' house along its far" + NL
    + "-- side, fronts to the highway, and a ground boost on the way out. Never where a stunt bay stands; 1,000+ apart." + NL
    + "-- (below: 61_stuntbays.lua's own header)" + NL
    + "-- STUNTS BUILT INTO THE HIGHWAYS")
sub('local NAME = "StuntBays" .. tostring(W.tag)', 'local NAME = "Stops" .. tostring(W.tag)')
sub('if d:GetAttribute("MXBay") then', 'if d:GetAttribute("MXStop") then')
sub('c:SetAttribute("MXBay", true)', 'c:SetAttribute("MXStop", true)')
sub('C.waypoint("Before MX stunt bays (" .. mode .. ")")', 'C.waypoint("Before MX roadside stops (" .. mode .. ")")')
sub('C.waypoint("MX stunt bays (undo)")', 'C.waypoint("MX roadside stops (undo)")')
sub('C.waypoint("MX stunt bays " .. NAME)', 'C.waypoint("MX roadside stops " .. NAME)')
sub("local KINDS = {", "local KINDS: any = {")
sub('local ORDER = { "loop", "pipe", "tunnel", "jump" }', 'local ORDER = { "stop" }' + NL + "KINDS = { stop = { want = 18, len = 420, width = 170 } }")
sub("local TAPER, APART = 130, 1600", "local TAPER, APART = 130, 1000")
sub("local takenAt = {}" + NL,
    "local takenAt = {}" + NL
    + "-- (the stunt bays that stand: no stop within 800 of one)" + NL
    + 'local baysF = land:FindFirstChild("StuntBays" .. tostring(W.tag))' + NL
    + "local bayAt = {}" + NL
    + "for _, b in (if baysF then baysF:GetChildren() else {}) do" + NL
    + TAB + 'local a = b:FindFirstChild("Apron")' + NL
    + TAB + "if a then table.insert(bayAt, a.Position) end" + NL
    + "end" + NL)
sub(TAB + "for _, t in takenAt do" + NL + TAB * 2 + "if (t - mid).Magnitude < APART then return nil end" + NL + TAB + "end" + NL,
    TAB + "for _, t in takenAt do" + NL + TAB * 2 + "if (t - mid).Magnitude < APART then return nil end" + NL + TAB + "end" + NL
    + TAB + "for _, t in bayAt do" + NL + TAB * 2 + "if (V3(t.X, 0, t.Z) - V3(mid.X, 0, mid.Z)).Magnitude < 800 then return nil end" + NL + TAB + "end" + NL)
sub(TAB + 'if kind == "jump" or K.model then', TAB + "if true then")
# a stop is 170 deep: past the road's level bench the mainland rolls, so the ground under a stop is levelled first
sub("if hi - lo > 2.2 or hi > deckTop + 0.4 or lo < deckTop - 3.2 then return nil end",
    "if hi - lo > 14 or hi > deckTop + 12 or lo < deckTop - 9 then return nil end")
sub(TAB + "-- 2. the apron: a slab beside the deck, and its two tapers in steps; its outer barrier" + NL,
    TAB + "-- (the ground under the stop levelled: filled to 7 under the deck's top and cleared from 6 under it up (smooth terrain swells over a slab otherwise); not recorded" + NL
    + TAB + "-- for undo: the mainland's 20_terrain reshape lays its own ground again)" + NL
    + TAB + "do" + NL
    + TAB * 2 + "local c = at(K.len / 2, HALF + K.width / 2 + 6, 0)" + NL
    + TAB * 2 + "local size = V3(K.width + 16, 0, K.len + 2 * TAPER + 16)" + NL
    + TAB * 2 + "local T = workspace.Terrain" + NL
    + TAB * 2 + "T:FillBlock(CFrame.lookAt(V3(c.X, top - 15, c.Z), V3(c.X, top - 15, c.Z) + td), V3(size.X, 16, size.Z), Enum.Material.Ground)" + NL
    + TAB * 2 + "T:FillBlock(CFrame.lookAt(V3(c.X, top + 17, c.Z), V3(c.X, top + 17, c.Z) + td), V3(size.X, 46, size.Z), Enum.Material.Air)" + NL
    + TAB + "end" + NL
    + TAB + "-- 2. the apron: a slab beside the deck, and its two tapers in steps; its outer barrier" + NL)
# the report's head
a = d.index("local head = (")
b = d.index('if mode == "dry" then return', a)
d = d[:a] + 'local head = ("%s: %d stops on %d straight stretches" .. string.char(10) .. "  %s"):format(NAME, #plan, #stretches, table.concat(notes, string.char(10) .. "  "))' + NL + d[b:]
# the content: buildings instead of a stunt
a = d.index(TAB + "if pad then" + NL + TAB * 2 + "local c = pad:Clone()" + NL + TAB * 2 + "local p = at(36, lane, top + c.Size.Y / 2 + 0.02)")
b = d.index(TAB + "stats.parts += C.count(f)")
CONTENT = r"""	-- a ground boost on the way out, in the lane nearest the highway
	if pad then
		local c = pad:Clone()
		local p = at(K.len - 30, HALF + 16, top + c.Size.Y / 2 + 0.02)
		c.CFrame = face(p)
		c.Anchored = true
		c:SetAttribute("MX", true)
		c.Parent = f
	end
	-- the row of buildings along the far side, fronts to the highway
	local BL = game:GetService("ServerStorage").MapProps.Buildings
	local kitF = game:GetService("ServerStorage"):FindFirstChild("MXKit")
	local house = kitF and kitF:FindFirstChild("House")
	local WALLS = { Color3.fromRGB(196, 120, 96), Color3.fromRGB(214, 190, 150), Color3.fromRGB(160, 128, 104), Color3.fromRGB(226, 214, 196), Color3.fromRGB(150, 160, 150), Color3.fromRGB(120, 150, 170) }
	local PACK = { "building_01", "building_02", "building_03", "building_07", "building_09", "building_12" }
	local s = 24
	local front = -right
	while s < K.len - 70 do
		local useHouse = house ~= nil and rng:NextNumber() < 0.3
		local proto = if useHouse then house else BL.Pack[PACK[rng:NextInteger(1, #PACK)]]
		local sc = if useHouse then 0.8 else rng:NextNumber(0.3, 0.4)
		local _, bs = proto:GetBoundingBox()
		local w = (proto:GetAttribute("Width") or bs.X) * sc
		local dd = (proto:GetAttribute("Depth") or bs.Z) * sc
		if s + w > K.len - 20 or dd > K.width - 60 then
			s += 30
			continue
		end
		local base = at(s + w / 2, HALF + K.width - 6 - dd / 2, top)
		local m
		if useHouse then
			m = proto:Clone()
			m:ScaleTo(sc)
			m:PivotTo(CFrame.lookAt(base, base + front))
			m.Parent = f
			local siding = m:FindFirstChild("Color")
			local col = WALLS[rng:NextInteger(1, #WALLS)]
			for _, q in (if siding then siding:GetDescendants() else {}) do
				if q:IsA("BasePart") then q.Color = col end
			end
		else
			m = L.realBuilding(proto, base, front, sc, f, rng, 0.1)
			local col = WALLS[rng:NextInteger(1, #WALLS)]
			for _, q in m:GetDescendants() do
				if q:IsA("BasePart") and string.find(string.lower(q.Name), "wall", 1, true) then q.Color = col end
			end
		end
		-- (no ride faces are measured for these: a low shop is a wall, not a ride)
		CS:RemoveTag(m, "RideWall")
		m:SetAttribute("MX", true)
		s += w + rng:NextNumber(10, 26)
	end
"""
d = d[:a] + CONTENT + d[b:]
open(os.path.join(HERE, "63_stops.lua"), "wb").write(d.encode("ascii"))
print("written", len(d))
