----------------------------------------------------------------------------------------
-- CONTRACT T1b (2026-11-23, contracts/T1b_loop_pilot.md; the plan reports/T1.md section 1, the build reports/T1.md
-- section 3, the picture reports/T1_pilot.png): THE LOOP's VAULT LINE, the pilot of Jackpot City's underground.
-- This block is written into layouts/main_t1.lua by tools/t1_make_layout.py (never by hand); 79_tunnels.lua builds
-- everything of it that is not a road deck from W.T1b. Every chain here: kind "road", NO AI traffic, district "Jackpot",
-- no street lamps (lampStep 1e6), after every other chain of the mainland (so every older edge keeps its index).
--   THE WEST GATE: a T on AvWest at z -5,720 (a new node on JAvWest's edge MXJ_m300_m5480 - MXJ_m300_m6120: 240 and 400
--     long, traffic as before), level 40, then down at 8 % (vertical curves of 3 % per 16) in an OPEN CUTTING (retaining
--     walls 5 thick, their tops 4.0 over the ground's -0.2 all along) through fill building J_030's lot (it goes to a
--     record: no other line from AvWest reaches the hall) and the Skyway Park's south lawn row, to its portal at x 123
--     (deck node -28.93: one full cell of ground over the roof from there on, the surface rule). LoopWestGate, root
--     MXMain (45_signals' Jackpot pass stands its STOP sign at the T).
--   THE WEST TUBE: on down to -36 at x 232.7, level into THE VAULT. LoopWestTube, root MXTunnels.
--   THE VAULT: a round hall under the Strip, the bank's corner and the Skyway, centre (400, -5,720): its wall's inner face
--     90 from the centre, the floor at the ring's deck (node -36), 25 clear (the ceiling at -10.6: one full cell of
--     ground under the Strip's bed); a roundabout (LoopVaultRing, 28 wide, its centre line 58 from the centre) round a
--     gold VAULT DRUM (radius 30, floor to ceiling) on an island (44); the arms meet it west and east, its south mouth a
--     closed, finished portal (a later build opens it: node MXT_V06 is there for it).
--   THE EAST TUBE: level at -36 under the Strip's east side and the Skyway car park to THE SPIRAL's foot. LoopEastTube.
--   THE SPIRAL: one turn round a core down an open round shaft at the car park's east end, centre (1,060, -5,792) (clear
--     of J_095, J_096, J_104 and the Skyway's bend), its road's centre line 72 from the centre, 7.96 % (36 in 452), 36
--     between the foot and the top over it; the foot and the top both on the line z -5,720, so the tube comes in and the
--     gate road goes out on one straight line. LoopSpiral, root MXTunnels.
--   THE EAST GATE: from the spiral's top at grade over the shaft's south-east side (a bridge with walkways and parapets)
--     east to a T on AvEast at z -5,720 (a new node on JAvEast's edge MXJ_1300_m5480 - MXJ_1300_m6120). LoopEastGate,
--     root MXMain.
-- Every number is the pilot's own (reports/T1.md section 3 lists the choices), not the user's.
----------------------------------------------------------------------------------------
do
	local T = { piece = "vault", by = "[update 2 tree/map-expansion/79_tunnels.lua" }
	W.T1b = T
	-- THE SECTION: a 32 road (2 lanes of 16), walkways 4 each side (their top 0.4 over the road's), walls 5 thick: 40
	-- inside, 50 outside; 18 clear in a tube (25 in the hall), the roof slab 3; the open cuttings' and the shaft's wall
	-- tops (and the bridge's parapets) at 4.0 (3.8 over the city's ground). MARGIN: every 4-stud terrain cell within 2.5 of
	-- an inside is cleared (the surface rule: a solid cell's face stands up to 2 into the empty cell beside it); a column is
	-- cleared when its middle is inside a wall's OUTER face (so the earth's face beside it lands inside the 5-stud wall).
	T.S = { road = 32, walk = 4, wall = 5, clear = 18, hallClear = 25, roof = 3, top = 4.0, kerb = 0.4, margin = 2.5, deckTop = W.TOP }
	T.UNDER_GAP = 25 -- (the layout's own check: a pilot's deck and another may meet in plan only this far apart in height)
	T.UNDER = { LoopWestTube = true, LoopVaultRing = true, LoopEastTube = true, LoopSpiral = true } -- (RoadNetwork's `under`)
	T.mine = {}
	T.chains = {}
	local Z = -5720 -- the line of the west gate, the hall's centre, the east tube and both T's
	local G, VC = 0.08, 128 / 3 -- 8 %; a vertical curve's length (0 -> 8 % in 3 % per 16 studs)
	-- the west line's node height at x (AvWest x -300 to the hall): level to -260, the top curve, 8 %, the bottom curve
	-- to -36 at 232.67, level on
	local XB, XC = -260 + VC, 190
	local XD = XC + VC
	local function westY(x: number): number
		if x <= -260 then return 0 end
		if x <= XB then
			local u = x + 260
			return -G * u * u / (2 * VC)
		end
		if x <= XC then return -G * VC / 2 - G * (x - XB) end
		if x <= XD then
			local v = x - XC
			return -G * VC / 2 - G * (XC - XB) - (G * v - G * v * v / (2 * VC))
		end
		return -36
	end
	T.westY = westY
	local function r2(v: number): number
		return math.floor(v * 100 + 0.5) / 100
	end
	local function road(ch: any): any
		ch.kind, ch.lanes, ch.traffic, ch.district, ch.lampStep = "road", 2, false, "Jackpot", 1e6
		table.insert(W.Chains, ch)
		T.mine[ch.name] = true
		table.insert(T.chains, ch.name)
		return ch
	end
	-- 1. THE T's: a node in each frontage street where its gate meets it (no junction entry: the street's deck stands
	-- and is not laid again; if JAvWest / JAvEast are ever laid again from this layout, give each a noPaint range over
	-- its gate's mouth on that side)
	T.tees = {}
	for _, t in { { street = "JAvWest", x = -300, after = "MXJ_m300_m5480", before = "MXJ_m300_m6120", node = "MXJ_m300_m5720" },
		{ street = "JAvEast", x = 1300, after = "MXJ_1300_m5480", before = "MXJ_1300_m6120", node = "MXJ_1300_m5720" } } do
		local ch
		for _, c in W.Chains do
			if c.name == t.street then ch = c end
		end
		assert(ch, "T1b: " .. t.street .. " is not in the layout")
		local i = table.find(ch.nodes, t.after)
		assert(i and ch.nodes[i + 1] == t.before, "T1b: " .. t.street .. "'s nodes are not as they were built")
		table.insert(ch.nodes, i + 1, t.node)
		table.insert(ch.pts, i + 1, V3(t.x, 0, Z))
		for _, j in ch.junctions or {} do
			if j.i > i then j.i += 1 end
		end
		table.insert(T.tees, { street = t.street, node = t.node, at = V3(t.x, 0, Z), half = ch.width / 2 })
	end
	-- 2. THE CHAINS
	-- the west gate, from the portal west to the T (the 8 % in 7 chords, the top curve in 3)
	local wg = { 123 }
	for k = 1, 7 do table.insert(wg, 123 + (XB - 123) * k / 7) end
	for k = 1, 3 do table.insert(wg, XB + (-260 - XB) * k / 3) end
	table.insert(wg, -270)
	table.insert(wg, -300)
	local pts, nodes = {}, {}
	for i, x in wg do
		pts[i] = V3(r2(x), r2(westY(x)), Z)
		nodes[i] = if i == 1 then "MXT_WM" elseif i == #wg then "MXJ_m300_m5720" else ("MXT_WG%02d"):format(i - 1)
	end
	road({ name = "LoopWestGate", root = "MXMain", width = 32, speed = 40, pts = pts, nodes = nodes, trim1 = 18, stop1 = true })
	-- the west tube, from the ring's west node to the portal (its bottom curve in 3 chords)
	local wt = { 342, 305, XD, XD - VC / 3, XD - 2 * VC / 3, XC, (XC + 123) / 2, 123 }
	pts, nodes = {}, {}
	for i, x in wt do
		pts[i] = V3(r2(x), r2(westY(x)), Z)
		nodes[i] = if i == 1 then "MXT_V12" elseif i == #wt then "MXT_WM" else ("MXT_WT%d"):format(i - 1)
	end
	road({ name = "LoopWestTube", root = "MXTunnels", width = 32, speed = 45, pts = pts, nodes = nodes, trim0 = 12, lowStart = true, stop0 = true })
	-- THE VAULT's ring: 24 chords, node k at 15 k degrees from east toward south
	local H = { c = V3(400, -36, Z), ringR = 58, ringW = 28, island = 44, drum = 30, wallIn = 90, n = 24 }
	T.hall = H
	pts, nodes = {}, {}
	for k = 0, H.n do
		local a = math.rad(360 * (k % H.n) / H.n)
		pts[k + 1] = V3(r2(H.c.X + H.ringR * math.cos(a)), -36, r2(H.c.Z + H.ringR * math.sin(a)))
		nodes[k + 1] = ("MXT_V%02d"):format(k % H.n)
	end
	local chord = 2 * H.ringR * math.sin(math.pi / H.n)
	local total = chord * H.n
	road({ name = "LoopVaultRing", root = "MXTunnels", width = H.ringW, speed = 30, pts = pts, nodes = nodes, closed = true,
		noPaint = { { -1, 18 }, { total / 2 - 18, total / 2 + 18 }, { total - 18, total + 1 } } })
	-- the east tube, from the ring's east node to the spiral's foot
	local SH = { c = V3(1060, 0, -5792), rc = 72, core = 52.2, wallIn = 92, wallOut = 97, foot = -36, top = 0 }
	T.shaft = SH
	local et = { 458, 495, 595, 695, 795, 895, 975, SH.c.X }
	pts, nodes = {}, {}
	for i, x in et do
		pts[i] = V3(x, -36, Z)
		nodes[i] = if i == 1 then "MXT_V00" elseif i == #et then "MXT_SF" else ("MXT_ET%d"):format(i - 1)
	end
	road({ name = "LoopEastTube", root = "MXTunnels", width = 32, speed = 45, pts = pts, nodes = nodes, trim0 = 12, lowStart = true, stop0 = true })
	-- THE SPIRAL: angles from the foot (90: due south of the centre, on the line z -5,720) DOWN by 360 to the top over it;
	-- y rises with the turn. The first and last chords are 1 degree (a section at each end square to the line z -5,720,
	-- so the tube's deck and the gate's meet it without a wedge)
	local angles = { 90, 89 }
	for a = 75, -255, -15 do table.insert(angles, a) end
	table.insert(angles, -269)
	table.insert(angles, -270)
	SH.angles = angles
	local function helixAt(a: number): Vector3
		local p = (90 - a) / 360
		local r = math.rad(a)
		return V3(SH.c.X + SH.rc * math.cos(r), SH.foot + (SH.top - SH.foot) * p, SH.c.Z + SH.rc * math.sin(r))
	end
	SH.at = helixAt
	pts, nodes = {}, {}
	for i, a in angles do
		local p = helixAt(a)
		pts[i] = V3(r2(p.X), r2(p.Y), r2(p.Z))
		nodes[i] = if i == 1 then "MXT_SF" elseif i == #angles then "MXT_ST" else ("MXT_SP%02d"):format(i - 1)
	end
	road({ name = "LoopSpiral", root = "MXTunnels", width = 32, speed = 35, pts = pts, nodes = nodes })
	-- the east gate: from the spiral's top east over the shaft's edge to the T
	road({ name = "LoopEastGate", root = "MXMain", width = 32, speed = 40, pts = { V3(SH.c.X, 0, Z), V3(1140, 0, Z), V3(1300, 0, Z) },
		nodes = { "MXT_ST", "MXT_EG1", "MXJ_1300_m5720" }, trim1 = 18, stop1 = true })
	-- 3. THE PIECE (the table of pieces is data: the later ones are rows; 79_tunnels.lua's opt.piece picks one)
	T.pieces = {
		vault = {
			label = "THE LOOP's VAULT LINE",
			chains = table.clone(T.chains),
			-- open cuttings: a chain's stretch (flat studs along it from its first point; `from` may lie before it: the
			-- line run on) with retaining walls, walkways, no roof
			cuttings = { { chain = "LoopWestGate", from = -5, to = 393 } },
			-- covered tubes: walls, walkways, the roof slab, two light bands (magenta left, gold right, looking along)
			tubes = { { chain = "LoopWestTube", from = 37, to = 219 }, { chain = "LoopEastTube", from = 37, to = 517 } },
			-- portals: a head wall over a tube's mouth (`into` studs thick, over the tube), its name in self-lit letters
			portals = { { chain = "LoopWestGate", at = 0, into = -5, name = "THE LOOP" } },
			hall = { ring = "LoopVaultRing", arms = { { chain = "LoopWestTube", angle = 180 }, { chain = "LoopEastTube", angle = 0 } },
				closed = { { angle = 90, name = "south mouth (a later build opens it)" } }, lights = { 45, 135, 225, 315 } },
			shaft = { spiral = "LoopSpiral", arm = "LoopEastTube", armFrom = 517, gate = "LoopEastGate", gateTo = 80 },
			-- the T's: the sidewalk strip of the street across the gate's deck is cut (its pieces laid again either side)
			mouths = { { chain = "LoopWestGate", tee = "MXJ_m300_m5720", street = "JAvWest" }, { chain = "LoopEastGate", tee = "MXJ_1300_m5720", street = "JAvEast" } },
			-- what "clear" takes out by name (moved to ServerStorage.MXRemoved.Tunnels, "undo" puts it back); everything
			-- else standing in a cutting, portal, the shaft or a mouth is taken only if it is one of the KINDS below
			take = { { path = "MXBuildings.FillJ.J_030", why = "the West Gate's cutting runs through its lot", box = { -275, -155, -5859, -5656 } } },
			-- the kinds "clear" may move or cut where they stand in a footprint (anything else there: "dry" says STOP)
			kinds = {
				cut = { { "MXLand.StructJ.SkywayPark", "Paving" }, { "MXLand.StructJ.CarPark", "Paving" }, { "MXLand.SidewalksJ", "Sidewalk" } },
				move = { "MXLand.PalmsJ", "MXLand.StructJ.SkywayPark", "MXLand.StructJ.CarPark", "Roads.MXMain.JAvWest.StreetLamp", "Roads.MXMain.JAvEast.StreetLamp",
					"MXLand.Roadsidemain" },
			},
			-- the four real lights (SurfaceLights in THE VAULT's ceiling over the ring, facing down)
			light = { range = 30, brightness = 2.2, angle = 120, color = { 255, 214, 150 } },
			-- the self-lit bands (the lit finish: no Neon, no Light)
			colors = { left = { 236, 64, 170 }, right = { 255, 196, 70 }, hall = { 255, 196, 70 }, sign = { 255, 226, 150 } },
			-- the street lamps whose light would reach into a tube or the hall at night: their Range cut to this
			lampRange = 30,
			-- where the pieces are counted (90_check "count", the builder's check): the hall, the shaft
			spots = { { "THE VAULT (T1b)", V3(400, 0, -5720) }, { "THE SPIRAL (T1b)", V3(1060, 0, -5792) } },
		},
	}
	-- 4. THE LAYOUT'S OWN CHECK (below) lets a pilot's deck meet another deck in plan where the two are UNDER_GAP or more
	-- apart in height at every point of the overlap (the tubes under the Strip and the Skyway, the hall's ring, the
	-- spiral under its own top and the gate's bridge)
	local over0 = W.Z2.over
	function W.Z2.over(p: any, q: any): boolean
		if over0(p, q) then return true end
		if not (T.mine[p.ch.name] or T.mine[q.ch.name]) then return false end
		local len = (V3(p.b.X, 0, p.b.Z) - V3(p.a.X, 0, p.a.Z)).Magnitude
		local n = math.max(2, math.ceil(len))
		for k = 0, n do
			local pp = p.a:Lerp(p.b, k / n)
			local d, u = segD(q.a.X, q.a.Z, q.b.X, q.b.Z, pp.X, pp.Z)
			if d < p.half + q.half then
				local pq = q.a:Lerp(q.b, u)
				if math.abs(pp.Y - pq.Y) < T.UNDER_GAP then return false end
			end
		end
		return true
	end
	-- 5. THE ROAD DATA'S UNDER BLOCK (79_tunnels.lua "apply" writes it into RoadNetwork before its lookup tables; "undo"
	-- takes it out): every edge of a chain in T.UNDER carries `under = true`
	T.BLOCK_BEGIN = "-- TUNNELS BEGIN (generated by [update 2 tree/map-expansion/79_tunnels.lua: contract T1b)\n"
	T.BLOCK_END = "-- TUNNELS END\n"
	T.BLOCK_ANCHOR = "----------------------------------------------------------------------------------------\n-- Lookup tables\n"
	function T.underBlock(): string
		local names = {}
		for n in T.UNDER do table.insert(names, n) end
		table.sort(names)
		local rows = {}
		for _, n in names do table.insert(rows, ("%s = true"):format(n)) end
		return T.BLOCK_BEGIN
			.. "-- The roads under the ground (Map.MXLand.Tunnels): an edge of a chain listed here carries `under = true`: UI/MapLayers draws it\n"
			.. "-- dashed under the other roads, PoliceService never drops a car onto it (a place without the folder: as before).\n"
			.. "RoadNetwork.Under = { " .. table.concat(rows, ", ") .. " }\n"
			.. "for _, e in Edges do\n\tif RoadNetwork.Under[e.road] then\n\t\te.under = true\n\tend\nend\n"
			.. T.BLOCK_END
	end
	-- 6. THE MAPS' NAMES AND THE COUNT'S SPOTS
	for _, r in { { "LoopWestGate", "The Loop" }, { "LoopWestTube", "The Loop" }, { "LoopVaultRing", "The Vault" }, { "LoopEastTube", "The Loop" },
		{ "LoopSpiral", "The Spiral" }, { "LoopEastGate", "The Loop" } } do
		table.insert(W.Map.roads, r)
	end
	for _, s in T.pieces.vault.spots do table.insert(W.Spots, s) end
end
