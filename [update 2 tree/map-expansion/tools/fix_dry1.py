"""One-off edit (2026-11-21): what the first dry runs in the main place showed.
1. 10_clear: the Coast's barrier pieces are 4.1 .. 4.3 tall, not exactly 4.2: two of the four in the fork were missed.
2. 10_clear: a lamp is in the way only when it stands on the deck (half + 2); the Coast's own lamp at (3005, 2112), behind
   its inner barrier, lights the highway and stays. Trees keep the 12 (their crowns).
3. layout: today's sea west of x 4,000 holds terrain to z 3,592 (two voxel rows past 3,584): the 27 tiles of slab 1's
   first row read as "held" and would have been skipped whole, leaving a strip with no sea."""
import io

def edit(path, pairs):
    s = io.open(path, encoding="utf-8").read()
    for a, b in pairs:
        assert s.count(a) == 1, (path, a[:70], s.count(a))
        s = s.replace(a, b)
    io.open(path, "w", encoding="utf-8", newline="\n").write(s)

edit("10_clear.lua", [
("""math.abs(p.Size.X - 2) < 0.01 and math.abs(p.Size.Y - 4.2) < 0.01""",
 """math.abs(p.Size.X - 2) < 0.01 and math.abs(p.Size.Y - 4.2) < 0.25"""),
("""local HALF, CLEAR = 96 / 2, 12 -- the deck's half width (a bridge's own halfAt where it is narrower), the clearance beside it
""",
 """-- the deck's half width (a bridge's own halfAt where it is narrower); beside it a tree goes within TREE (its crown), a
-- lamp only where it would stand on the deck's edge (the road's own lamps behind its barriers stay)
local HALF, TREE, LAMP = 96 / 2, 12, 2
"""),
("""		if math.min(a.Z, e.Z) >= W.OldShore + HALF + CLEAR then break end""",
 """		if math.min(a.Z, e.Z) >= W.OldShore + HALF + TREE then break end"""),
("""		local function inBed(p: Vector3): boolean
			local d = flat(p) - a
			local half = if b.halfAt then b.halfAt(from + d:Dot(u)) else HALF
			return math.abs(d:Dot(r)) <= half + CLEAR and d:Dot(u) >= 0 and d:Dot(u) <= len
		end""",
 """		local function inBed(p: Vector3, clear: number): boolean
			local d = flat(p) - a
			local half = if b.halfAt then b.halfAt(from + d:Dot(u)) else HALF
			return math.abs(d:Dot(r)) <= half + clear and d:Dot(u) >= 0 and d:Dot(u) <= len
		end"""),
("""V3(2 * (HALF + CLEAR) + 4, 100, len + 4), op) do""", """V3(2 * (HALF + TREE) + 4, 100, len + 4), op) do"""),
("""				if tree and inBed(part.Position) then picked[tree] = "tree" end""",
 """				if tree and inBed(part.Position, TREE) then picked[tree] = "tree" end"""),
("""(m.Name == "StreetLamp" or m.Name == "HighwayLamp") and inBed(part.Position) then""",
 """(m.Name == "StreetLamp" or m.Name == "HighwayLamp") and inBed(part.Position, LAMP) then"""),
])
edit("layout.lua", [
("""-- THE TERRAIN WRITTEN (city2/20_terrain.lua): the sea from where today's ends (z 3,584 west of City 2's slab, 3,744
-- along it)""",
 """-- THE TERRAIN WRITTEN (city2/20_terrain.lua): the sea from where today's ends (z 3,592 west of City 2's slab: measured
-- 2026-11-21, the old sea's last two voxel rows lie past 3,584; 3,744 along City 2's slab)"""),
("""	{ x0 = -3072, x1 = 4000, z0 = 3584, z1 = 11264 },""", """	{ x0 = -3072, x1 = 4000, z0 = 3592, z1 = 11264 },"""),
])
print("ok")
