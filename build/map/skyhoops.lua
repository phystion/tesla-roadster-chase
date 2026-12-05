--!nonstrict
-- build/map/skyhoops.lua (main place, 2026-11-07, the climbs agent): SKY HOOPS, a flying practice run over Downtown that
-- ends in a speed tube down to the street.
-- User, 2026-11-07: "add hoops that are different than these that are solid parkour over the city, we may decide to move
-- these but add like a parkour place for the car or a place someone can practice flying. Then add a tube at the end down
-- that makes the car go super fast. this tube cant be driven up maybe it makes the car shoot out. -> lets just see how this
-- is first with the hoops but consider if i dont like i may end up deleting it".
--
-- What it builds (owns Workspace.Map.SkyHoops, one Model, and nothing else):
--   START  two lead arrows on the park's grass pointing at the first deck (the same arrow image as the sky climbs).
--   DECKS  6 floating decks in the sky climbs' style (dark concrete body 4 thick, the cyan rim, white edge lines), 28 .. 178
--          up, each a FLY hop above the last; an arrow on each pointing at the next hoop. Landing refills the jets (Ground).
--   HOOPS  11 SOLID rings (one CSG union each: a charcoal ring with a cyan inner band; they collide, so the car has to fly
--          through the hole), inner radius 16 down to 11, in a Model each tagged SkyHoop (attribute Radius = the inner
--          radius; RingSoundController sounds the ring sound as your car goes through, like the Sky Park's rings, no pay).
--   TUBE   an octagonal tube (20 wide, 14 tall inside) from the top deck's west edge down along the z 144 avenue to 14 over
--          the road: a flat intake, a parabolic drop, a steep 50 deg run, a bend out level, the exit. Its panels on the
--          intake, the steep run and the exit are RaceFeatureController conveyor plates (tag RaceBoost, attributes OneWay,
--          Hold, Cap, Accel, Height): any car in there is pushed along the tube to Cap and held there (the intake holds a
--          car at a slow speed for the drop, the steep run and the exit at speed), so the tube shoots it out at the bottom
--          and a car driven in at the bottom is pushed back out.
-- Fewest parts: no shadows but on the decks' bodies, CanTouch off everywhere, CanQuery off on everything nothing needs to
-- find (lines, rims, arrows); change-only writes (each part's spec signature in attribute SkyHoopsSig).
--
-- MOVABLE: every piece is placed relative to ONE anchor, the start line (ANCHOR below for a fresh build). Once built, the
-- anchor is the Model's own pivot: drag Map.SkyHoops anywhere in Studio and a rebuild ("apply") keeps it where it is put
-- (nothing is moved back). A part dragged on its own and not changed in the spec is kept too (reported "hand-edited").
-- DELETE: mode "undo" (removes Map.SkyHoops between waypoints); the code it relies on is listed in the CLAUDE.md block.
--
-- Run in EDIT mode in the main place (PlaceId 122379697375766), the project served on 127.0.0.1:58761:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/map/skyhoops.lua", true))()("dry")
-- modes: "dry" (default: the plan and what a build would change; nothing made), "apply" (build / update, between the
-- waypoints "Before sky hoops" / "Sky hoops"), "undo" (delete Map.SkyHoops, between waypoints), "check" (the built Model
-- against the plan, flags, the map round it; nothing made), "spec" (returns the plan as tables for the check tools),
-- "movecheck" (copies of the built Model moved and turned, out of the world: they must plan as unchanged where they are).

local CHS = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")

local PLACE_ID = 122379697375766
local NAME = "SkyHoops"
local V3 = Vector3.new
local CF = CFrame.new
local UP = Vector3.yAxis

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local C = {
	deck = rgb(46, 50, 57), -- the sky decks' concrete
	accent = rgb(95, 227, 255), -- UIKit cyan (the decks' rim, the hoops' band)
	line = rgb(236, 240, 245),
	tube = rgb(52, 57, 66),
}
local M = Enum.Material
local ARROW = "rbxassetid://137390522097209" -- NC_TRC_Decal_Arrow (the sky climbs' arrows)
local ARROW_ACROSS, ARROW_ALONG, ARROW_T, ARROW_GAP = 0.896, 0.652, 0.05, 0.1

-- the anchor of a fresh build: the start line on the Downtown park's grass, facing the first flight (east)
local ANCHOR = CFrame.lookAt(V3(-20, -0.19, 92), V3(80, -0.19, 92))

-- THE COURSE (world coordinates for ANCHOR). Decks: c = the top's centre, w x l, yaw = the deck's frame faces this way
-- (its edge lines run along it); thick 4.
local DECKS = {
	{ id = "D1", c = V3(55, 24, 92), w = 40, l = 46 },
	{ id = "D2", c = V3(115, 49, 92), w = 44, l = 44 },
	{ id = "D3", c = V3(205, 78, 72), w = 44, l = 44 },
	{ id = "D4", c = V3(285, 103, 18), w = 44, l = 44 },
	{ id = "D5", c = V3(350, 128, 76), w = 44, l = 44 },
	{ id = "D6", c = V3(405, 153, 144), w = 60, l = 60 }, -- the top: the tube's intake on its west edge
}
local DECK_T = 4
-- Hoops: on their flight's line (from the takeoff deck's centre, or the start, to the landing deck's centre) s studs out,
-- the hole's centre y up, r = its inner radius; each faces along its flight
local HOOPS = {
	{ id = "H1", flight = "F1", s = 35, y = 32, r = 16 },
	{ id = "H2", flight = "F2", s = 31, y = 57, r = 15 },
	{ id = "H3a", flight = "F3", s = 38, y = 89, r = 14 },
	{ id = "H3b", flight = "F3", s = 58, y = 86, r = 14 },
	{ id = "H4a", flight = "F4", s = 38, y = 114, r = 13 },
	{ id = "H4b", flight = "F4", s = 60, y = 111, r = 13 },
	{ id = "H5a", flight = "F5", s = 32, y = 140, r = 12.5 },
	{ id = "H5b", flight = "F5", s = 46, y = 138, r = 12.5 },
	{ id = "H5c", flight = "F5", s = 60, y = 136, r = 12.5 },
	{ id = "H6a", flight = "F6", s = 30, y = 164, r = 11.5 },
	{ id = "H6b", flight = "F6", s = 44, y = 161, r = 11.5 },
}
local HOOP_BAND, HOOP_RIM = 1.2, 4 -- the cyan band r .. r + BAND, the charcoal ring to r + RIM
local HOOP_T = 3 -- the charcoal ring's thickness (the band 0.2 thicker: no face in a plane with the ring's)
-- Flights: from (a deck id or "start") to a deck, through these hoops in order
local FLIGHTS = {
	{ id = "F1", from = "start", to = "D1", hoops = { "H1" } },
	{ id = "F2", from = "D1", to = "D2", hoops = { "H2" } },
	{ id = "F3", from = "D2", to = "D3", hoops = { "H3a", "H3b" } },
	{ id = "F4", from = "D3", to = "D4", hoops = { "H4a", "H4b" } },
	{ id = "F5", from = "D4", to = "D5", hoops = { "H5a", "H5b", "H5c" } },
	{ id = "F6", from = "D5", to = "D6", hoops = { "H6a", "H6b" } },
}
-- The tube: its intake's floor starts at `at` (the top deck's west edge, level with its top) and runs along `dir`
local TUBE = {
	at = V3(374.9, 153, 144),
	dir = V3(-1, 0, 0),
	intake = 56, -- flat run in
	vd = 60, -- the drop's floor = a free fall's path at this speed (a car at or under it stays on the floor)
	steep = 50, -- degrees: the steep run
	dropFacets = 5,
	bendR = 70, -- the bend out level, its centre line
	bendFacets = 10,
	exitY = 14, -- the floor's height at the bottom (over the road)
	exit = 90, -- the level run to the mouth
	-- the conveyors (RaceFeatureController OneWay plates on every panel): cap studs/s, accel studs/s^2, hold = slow a faster
	-- car back to cap. The intake holds a car at a speed the drop's floor carries (under vd), the steep run and the exit at
	-- speed; the drop and the bend push only a car slower than their cap (one coming down is always faster there, so it
	-- rides them untouched): a car going up the tube, or stopped in it, is sent back down and out
	conveyors = {
		intake = { cap = 55, accel = 500, hold = true },
		drop = { cap = 50, accel = 300 },
		steep = { cap = 160, accel = 300, hold = true },
		bend = { cap = 100, accel = 300 },
		exit = { cap = 255, accel = 200, hold = true },
	},
	plateHeight = 12, -- a plate counts this far into the tube (the whole inside)
}
-- the octagon (inside 20 wide, 14 tall; floor / roof 10 wide, walls 4 tall): each panel's inner face centre (across,
-- up from the centre line), its inward normal, width; 1.5 thick, outward
local W2, H2, F2, WALL2 = 10, 7, 5, 2
local PANEL_T = 1.5
local PANELS = {
	{ key = "floor", a = 0, b = -H2, na = 0, nb = 1, w = 2 * F2 },
	{ key = "roof", a = 0, b = H2, na = 0, nb = -1, w = 2 * F2 },
	{ key = "wallL", a = -W2, b = 0, na = 1, nb = 0, w = 2 * WALL2 },
	{ key = "wallR", a = W2, b = 0, na = -1, nb = 0, w = 2 * WALL2 },
}
do
	local da, db = W2 - F2, H2 - WALL2 -- 5, 5
	local len = math.sqrt(da * da + db * db)
	for _, sa in { -1, 1 } do
		for _, sb in { -1, 1 } do
			table.insert(PANELS, {
				key = (if sb < 0 then "low" else "high") .. (if sa < 0 then "L" else "R"),
				a = sa * (F2 + W2) / 2, b = sb * (H2 + WALL2) / 2,
				na = -sa * db / len, nb = -sb * da / len, w = len,
			})
		end
	end
end
-- the start's lead arrows (on the grass, pointing at D1's centre), each deck's arrow (pointing at the next flight's first
-- hoop) sizes
local START_ARROWS = { V3(-46, 0, 92), V3(-12, 0, 92) } -- (either side of the park path, x -34 .. -26: flat grass under both)
local START_S, DECK_S = 12, 12

local out: { string } = {}
local function say(s: string)
	table.insert(out, s)
end

local function flat(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else V3(0, 0, -1)
end

local function byId(list, id)
	for _, e in list do
		if e.id == id then
			return e
		end
	end
	return nil
end

-- the ground under (x, z) for the start arrows: collidable map parts and terrain, ignoring this Model
local function groundY(x: number, z: number, skip: Instance?): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = if skip then { skip } else {}
	rp.RespectCanCollide = true
	rp.IgnoreWater = true
	local r = workspace:Raycast(V3(x, 400, z), V3(0, -800, 0), rp)
	return if r then r.Position.Y else 0
end

-- each hoop's facing: along its flight's line (from the flight's start point to its landing deck's centre)
local function startPoint(): Vector3
	return ANCHOR.Position
end
local function flightLine(f: any): (Vector3, Vector3)
	local a = if f.from == "start" then startPoint() else byId(DECKS, f.from).c
	local b = byId(DECKS, f.to).c
	return a, b
end
-- a hoop's centre (world, for ANCHOR)
local function hoopCentre(h: any): Vector3
	local a, b = flightLine(byId(FLIGHTS, h.flight))
	local d = flat(b - a)
	local p = a + d * h.s
	return V3(p.X, h.y, p.Z)
end

-- a deck's top frame (world, for ANCHOR): it faces along the flight that leaves it (its first hoop), the top deck along the tube
local function deckFrame(dk: any): CFrame
	local nextF = nil
	for _, f in FLIGHTS do
		if f.from == dk.id then
			nextF = f
		end
	end
	local look = if nextF then flat(hoopCentre(byId(HOOPS, nextF.hoops[1])) - dk.c) else flat(TUBE.dir)
	return CFrame.lookAt(dk.c, dk.c + look), nextF
end

-- the tube's centre line: stations along it (each a point), the segment kinds; all in world space for ANCHOR
local function tubeLine(): ({ Vector3 }, { string })
	local T = TUBE
	local d = flat(T.dir)
	local pts: { Vector3 } = {}
	local kinds: { string } = {}
	local function at(u: number, floorY: number): Vector3
		return T.at + d * u + UP * (floorY - T.at.Y)
	end
	-- floor points (the centre line is H2 over the floor, along each segment's normal: offset below, per segment)
	local floor: { Vector3 } = {}
	table.insert(floor, at(0, T.at.Y))
	table.insert(floor, at(T.intake, T.at.Y))
	table.insert(kinds, "intake")
	-- the drop: chords of y = -g x^2 / (2 vd^2) at equal steps of slope angle (0 .. steep)
	local g = 90
	local vd = T.vd
	local th = math.rad(T.steep)
	for i = 1, T.dropFacets do
		local a = th * i / T.dropFacets
		local x = vd * vd * math.tan(a) / g
		local y = g * x * x / (2 * vd * vd)
		table.insert(floor, at(T.intake + x, T.at.Y - y))
		table.insert(kinds, "drop")
	end
	-- the steep run down to the bend, then the bend (R on the floor's outside: the floor is the bend's outer side,
	-- its radius bendR + H2), level at exitY
	local dropEnd = floor[#floor]
	local Rf = T.bendR + H2
	local bendDrop = Rf * (1 - math.cos(th))
	local bendRun = Rf * math.sin(th)
	local steepDrop = (dropEnd.Y - T.exitY) - bendDrop
	assert(steepDrop > 0, "tube: no room for the steep run")
	local steepRun = steepDrop / math.tan(th)
	local u0 = (dropEnd - T.at):Dot(d) + steepRun
	table.insert(floor, at(u0, T.exitY + bendDrop))
	table.insert(kinds, "steep")
	for i = 1, T.bendFacets do
		local a = th * (1 - i / T.bendFacets) -- the slope at this vertex, down to 0
		local x = Rf * (math.sin(th) - math.sin(a))
		local y = Rf * (math.cos(a) - math.cos(th))
		table.insert(floor, at(u0 + x, T.exitY + bendDrop - y))
		table.insert(kinds, "bend")
	end
	local last = floor[#floor]
	table.insert(floor, last + d * T.exit)
	table.insert(kinds, "exit")
	return floor, kinds
end

-- the plan: every part / model as a spec, world space for a given anchor
local function plan(anchor: CFrame, modelRef: Instance?): { any }
	local items = {}
	local rel = anchor * ANCHOR:Inverse() -- default world -> actual world
	local function put(t: any)
		t.loc = ANCHOR:ToObjectSpace(t.cf)
		t.cf = rel * t.cf
		table.insert(items, t)
		return t
	end
	local function arrow(id: string, at: Vector3, n: Vector3, dirV: Vector3, S: number)
		local c = at + n * (ARROW_GAP - ARROW_T / 2)
		put({
			id = id, kind = "part", name = "Arrow", cf = CFrame.lookAt(c, c + n, dirV), size = V3(S, S, ARROW_T),
			color = C.accent, material = M.SmoothPlastic, transparency = 1, collide = false, query = false,
			decal = ARROW,
		})
	end
	-- start arrows
	do
		local d1 = byId(DECKS, "D1").c
		for i, p in START_ARROWS do
			local dirV = flat(d1 - p)
			-- the highest ground under the chevron (9 points), as world_data's leadArrows; for a moved model the
			-- ground there is measured after placing (rel) at build time
			local wp = rel * p
			local wd = rel:VectorToWorldSpace(dirV)
			local r = V3(-wd.Z, 0, wd.X)
			local hp, ha = ARROW_ALONG / 2 * START_S, ARROW_ACROSS / 2 * START_S
			local y = -math.huge
			for _, a in { -1, 0, 1 } do
				for _, b in { -1, 0, 1 } do
					local s = wp + wd * (a * hp) + r * (b * ha)
					y = math.max(y, groundY(s.X, s.Z, modelRef))
				end
			end
			-- (back to default space: put() applies rel)
			local local0 = rel:PointToObjectSpace(V3(wp.X, y, wp.Z))
			arrow("start.arrow" .. i, local0, UP, dirV, START_S)
		end
	end
	-- decks
	for i, dk in DECKS do
		local top, nextF = deckFrame(dk)
		local look = top.LookVector
		local w, l = dk.w, dk.l
		put({
			id = dk.id .. ".body", kind = "part", name = "Deck", cf = top * CF(0, -DECK_T / 2, 0), size = V3(w, DECK_T, l),
			color = C.deck, material = M.Concrete, shadow = true,
		})
		put({
			id = dk.id .. ".rim", kind = "part", name = "Rim", cf = top * CF(0, -0.75, 0), size = V3(w + 0.4, 0.9, l + 0.4),
			color = C.accent, material = M.SmoothPlastic, collide = false, query = false,
		})
		local lw, inset, h = 0.8, 0.3, 0.06
		local x = w / 2 - inset - lw / 2
		local z = l / 2 - inset - lw / 2
		for k, s in { -1, 1 } do
			put({ id = dk.id .. ".lineX" .. k, kind = "part", name = "EdgeLine", cf = top * CF(s * x, h / 2, 0), size = V3(lw, h, l - 2 * inset),
				color = C.line, material = M.SmoothPlastic, collide = false, query = false })
			put({ id = dk.id .. ".lineZ" .. k, kind = "part", name = "EdgeLine", cf = top * CF(0, h / 2, s * z), size = V3(w - 2 * inset - 2 * lw, h, lw),
				color = C.line, material = M.SmoothPlastic, collide = false, query = false })
		end
		if nextF then
			-- the arrow 3 in from the deck's front edge middle, pointing at the next hoop
			local S = DECK_S
			local at = dk.c + look * (l / 2 - 1.5 - ARROW_ALONG / 2 * S - 2)
			arrow(dk.id .. ".arrow", at, UP, look, S)
		end
	end
	-- hoops (a Model each; its pivot = the hole's centre facing along the flight)
	for _, f in FLIGHTS do
		local a, b = flightLine(f)
		local d = flat(b - a)
		for _, hid in f.hoops do
			local hp = byId(HOOPS, hid)
			local c = hoopCentre(hp)
			put({
				id = hid, kind = "hoop", name = "Hoop", cf = CFrame.lookAt(c, c + d), r = hp.r,
			})
		end
	end
	-- the tube
	do
		local floor, kinds = tubeLine()
		local d = flat(TUBE.dir)
		local side = V3(-d.Z, 0, d.X) -- the across axis (left of the way down)
		local n = #floor
		-- each segment's tangent and normal (in the vertical plane: normal = the tube's up)
		local tang, norm = {}, {}
		for k = 1, n - 1 do
			local t = (floor[k + 1] - floor[k]).Unit
			tang[k] = t
			norm[k] = side:Cross(t).Unit
			if norm[k].Y < 0 then
				norm[k] = -norm[k]
			end
		end
		-- the point on vertex k offset by b along the joint's bisecting normal, so b is square to both segments
		local function joint(k: number, b: number): Vector3
			if k == 1 then
				return floor[1] + norm[1] * b
			elseif k == n then
				return floor[n] + norm[n - 1] * b
			end
			local m = (norm[k - 1] + norm[k]).Unit
			local c = m:Dot(norm[k])
			return floor[k] + m * (b / c)
		end
		for k = 1, n - 1 do
			local kind = kinds[k]
			local conv = TUBE.conveyors[kind]
			for _, P in PANELS do
				-- the panel's inner face centre is (a across, H2 + b up from the floor): its polyline along the floor's
				local bOff = H2 + P.b
				local p0 = joint(k, bOff) + side * P.a
				local p1 = joint(k + 1, bOff) + side * P.a
				local t = (p1 - p0)
				local len = t.Magnitude
				t = t.Unit
				local inward = (side * P.na + norm[k] * P.nb).Unit
				-- no two panels' faces in one plane where they overlap at a joint (a flicker): the walls (in the bend's own
				-- plane) of every other segment 0.05 further out and 0.2 longer (closing the slit a bend leaves at their outer
				-- edge), the others 0.08 longer, and every other one 0.08 wider (its side faces then sit inside the panels
				-- beside it, never in one plane with the next segment's)
				local wall = P.na ~= 0 and P.nb == 0
				local even = k % 2 == 0
				local out = if wall and even then 0.05 else 0
				local centre = (p0 + p1) / 2 - inward * (PANEL_T / 2 + out)
				-- the plate's frame: LookVector down the tube, UpVector into it (a conveyor reads both)
				local cf = CFrame.lookAt(centre, centre + t, inward)
				local spec = {
					id = string.format("tube.%02d.%s", k, P.key), kind = "part", name = "TubePanel", cf = cf,
					size = V3(P.w + (if even and not wall then 0.08 else 0), PANEL_T, len + (if wall then 0.2 else 0.08)),
					color = C.tube, material = M.SmoothPlastic,
				}
				if conv then
					spec.tags = { "RaceBoost" }
					spec.attrs = { OneWay = true, Hold = conv.hold == true, Cap = conv.cap, Accel = conv.accel, Height = TUBE.plateHeight }
				end
				put(spec)
			end
		end
	end
	return items
end

-- a spec's signature: what it is, not where (its place relative to the anchor is attribute SkyHoopsAt, compared with a
-- tolerance: frames composed with a moved anchor differ in their last float digits)
local function round(x: number): string
	return string.format("%.3f", x)
end
local function sameFrame(a: CFrame, b: CFrame, tol: number): boolean
	return (a.Position - b.Position).Magnitude <= tol and a.LookVector:Dot(b.LookVector) >= 0.99999 and a.UpVector:Dot(b.UpVector) >= 0.99999
end
local function sigOf(s: any, _anchor: CFrame?): string
	local parts = { s.kind, s.name }
	if s.size then
		table.insert(parts, round(s.size.X) .. "," .. round(s.size.Y) .. "," .. round(s.size.Z))
	end
	if s.r then
		table.insert(parts, "r" .. round(s.r) .. "/" .. HOOP_BAND .. "/" .. HOOP_RIM .. "/" .. HOOP_T)
	end
	table.insert(parts, tostring(s.color) .. tostring(s.material) .. tostring(s.transparency or 0))
	table.insert(parts, tostring(s.collide ~= false) .. tostring(s.query) .. tostring(s.shadow == true))
	if s.tags then
		table.insert(parts, table.concat(s.tags, "+"))
	end
	if s.attrs then
		local keys = {}
		for k in s.attrs do
			table.insert(keys, k)
		end
		table.sort(keys)
		for _, k in keys do
			table.insert(parts, k .. "=" .. tostring(s.attrs[k]))
		end
	end
	if s.decal then
		table.insert(parts, "decal" .. s.decal)
	end
	return table.concat(parts, "|")
end

local function applyPart(p: BasePart, s: any)
	p.Name = s.name
	p.Size = s.size
	p.CFrame = s.cf
	p.Color = s.color
	p.Material = s.material
	p.Transparency = s.transparency or 0
	p.Anchored = true
	p.CanCollide = s.collide ~= false
	p.CanQuery = if s.query == nil then s.collide ~= false else s.query
	p.CanTouch = false
	p.CastShadow = s.shadow == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for _, t in CollectionService:GetTags(p) do
		CollectionService:RemoveTag(p, t)
	end
	for _, t in s.tags or {} do
		CollectionService:AddTag(p, t)
	end
	for k in p:GetAttributes() do
		if k ~= "SkyHoopsId" and k ~= "SkyHoopsSig" and k ~= "SkyHoopsAt" then
			p:SetAttribute(k, nil)
		end
	end
	for k, v in s.attrs or {} do
		p:SetAttribute(k, v)
	end
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	if s.decal then
		local d = Instance.new("Decal")
		d.Name = "Arrow"
		d.Texture = s.decal
		d.Face = Enum.NormalId.Front
		d.Parent = p
	end
end

-- a hoop: a Model (pivot = the hole's centre facing along the flight) with one union: the charcoal ring and the cyan band
local function buildHoop(parent: Instance, s: any): Model
	local m = Instance.new("Model")
	m.Name = "Hoop"
	m.Parent = parent
	local cylCF = s.cf * CFrame.Angles(0, math.pi / 2, 0) -- a cylinder's axis is its X: along the hoop's facing
	local function cyl(d: number, t: number, color: Color3): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = V3(t, d, d)
		p.CFrame = cylCF
		p.Anchored = true
		p.Color = color
		p.Material = M.SmoothPlastic
		p.Parent = m
		return p
	end
	local r = s.r
	local ringO = cyl(2 * (r + HOOP_RIM), HOOP_T, C.deck)
	local ringI = cyl(2 * (r + HOOP_BAND), HOOP_T + 2, C.deck)
	local bandO = cyl(2 * (r + HOOP_BAND), HOOP_T + 0.2, C.accent)
	local bandI = cyl(2 * r, HOOP_T + 2.2, C.accent)
	local ring = ringO:SubtractAsync({ ringI }, Enum.CollisionFidelity.PreciseConvexDecomposition)
	ring.Parent = m
	local band = bandO:SubtractAsync({ bandI }, Enum.CollisionFidelity.PreciseConvexDecomposition)
	band.Parent = m
	local u = ring:UnionAsync({ band }, Enum.CollisionFidelity.PreciseConvexDecomposition)
	for _, p in { ringO, ringI, bandO, bandI, ring, band } do
		p:Destroy()
	end
	u.Name = "HoopRing"
	u.UsePartColor = false
	u.Anchored = true
	u.CanCollide = true
	u.CanQuery = true
	u.CanTouch = false
	u.CastShadow = false
	u.Parent = m
	m.PrimaryPart = nil
	m.WorldPivot = s.cf
	m:SetAttribute("Radius", r)
	CollectionService:AddTag(m, "SkyHoop")
	return m
end

local function run(mode: string): any
	assert(game.PlaceId == PLACE_ID, "skyhoops: main place only")
	local map = workspace:FindFirstChild("Map")
	assert(map, "no Workspace.Map")
	local model = map:FindFirstChild(NAME)
	local anchor = if model and model:IsA("Model") then model.WorldPivot else ANCHOR
	local items = plan(anchor, model)
	if mode == "spec" then
		-- the plan for the check tools: the world positions of the decks, hoops, flights and the tube's floor line
		local rel = anchor * ANCHOR:Inverse()
		local decks, hoops, flights = {}, {}, {}
		for _, dk in DECKS do
			table.insert(decks, { id = dk.id, top = rel * (deckFrame(dk)), w = dk.w, l = dk.l, thick = DECK_T })
		end
		for _, s in items do
			if s.kind == "hoop" then
				table.insert(hoops, { id = s.id, cf = s.cf, r = s.r, rim = HOOP_RIM, t = HOOP_T + 0.2 })
			end
		end
		for _, f in FLIGHTS do
			table.insert(flights, { id = f.id, from = f.from, to = f.to, hoops = f.hoops })
		end
		local floor, kinds = tubeLine()
		local wf = {}
		for i, p in floor do
			wf[i] = rel * p
		end
		return {
			anchor = anchor, start = rel * startPoint(), decks = decks, hoops = hoops, flights = flights, items = items,
			tube = { floor = wf, kinds = kinds, conveyors = TUBE.conveyors, plateHeight = TUBE.plateHeight, inside = { w = 2 * W2, h = 2 * H2 }, panelT = PANEL_T },
		}
	end
	-- what's there now
	local function diff(m: Instance?, anc: CFrame, its: { any }): (any, any, any, any, any, any)
		local hv: { [string]: Instance } = {}
		if m then
			for _, d in m:GetDescendants() do
				local id = d:GetAttribute("SkyHoopsId")
				if type(id) == "string" then
					hv[id] = d
				end
			end
		end
		local nw, up, sm, hd, rm = {}, {}, {}, {}, {}
		local want: { [string]: boolean } = {}
		for _, s in its do
			want[s.id] = true
			local sig = sigOf(s)
			local inst = hv[s.id]
			local at = inst and inst:GetAttribute("SkyHoopsAt")
			if not inst then
				table.insert(nw, s)
			elseif inst:GetAttribute("SkyHoopsSig") ~= sig or typeof(at) ~= "CFrame" or not sameFrame(at, s.loc, 0.005) then
				table.insert(up, s)
			else
				local cur = if inst:IsA("Model") then inst:GetPivot() else (inst :: BasePart).CFrame
				if not sameFrame(cur, anc * at, 0.01) then
					table.insert(hd, s)
				else
					table.insert(sm, s)
				end
			end
		end
		for id in hv do
			if not want[id] then
				table.insert(rm, id)
			end
		end
		return hv, nw, up, sm, hd, rm
	end
	if mode == "movecheck" then
		-- "we may decide to move these": a copy of the built Model dragged somewhere else (out of the world, in
		-- ServerStorage) must plan as unchanged where it is; one part dragged on its own = kept (hand-edited)
		assert(model, "movecheck: build first")
		local SS = game:GetService("ServerStorage")
		local lines = {}
		for _, mv in { { "moved 150 east, 260 south, 12 up, turned 35 deg", CFrame.new(150, 12, 260) * CFrame.Angles(0, math.rad(35), 0) },
			{ "moved 400 west, turned 180 deg", CFrame.new(-400, 0, 0) * CFrame.Angles(0, math.pi, 0) } } do
			local c = model:Clone()
			c.Parent = SS
			c:PivotTo(CFrame.new(model.WorldPivot.Position) * mv[2] * model.WorldPivot.Rotation)
			local its = plan(c.WorldPivot, c)
			local _, nw, up, sm, hd, rm = diff(c, c.WorldPivot, its)
			local ups = {}
			for _, s in up do
				table.insert(ups, s.id)
			end
			table.insert(lines, string.format("  %s: new %d, updated %d (%s), unchanged %d, hand-edited %d, removed %d", mv[1], #nw, #up,
				if #ups > 0 then table.concat(ups, ", ") else "-", #sm, #hd, #rm))
			-- one deck dragged by hand on top of the move
			local d1 = nil
			for _, d in c:GetDescendants() do
				if d:GetAttribute("SkyHoopsId") == "D3.body" then
					d1 = d
				end
			end
			if d1 then
				(d1 :: BasePart).CFrame = (d1 :: BasePart).CFrame * CFrame.new(5, 0, 0)
				local _, nw2, up2, sm2, hd2, rm2 = diff(c, c.WorldPivot, its)
				table.insert(lines, string.format("    + D3's body dragged 5 on its own: new %d, updated %d, unchanged %d, hand-edited %d, removed %d", #nw2, #up2, #sm2, #hd2, #rm2))
			end
			c:Destroy()
		end
		return "SKY HOOPS movecheck (copies in ServerStorage, deleted after):\n" .. table.concat(lines, "\n")
	end
	local have, new, updated, same, hand, removed = diff(model, anchor, items)
	local nParts = 0
	for _, s in items do
		nParts += 1
	end
	say(string.format("SKY HOOPS %s: %d planned (%d parts + %d hoop models), anchor (%.2f, %.2f, %.2f)%s", mode, #items, nParts - #HOOPS, #HOOPS,
		anchor.X, anchor.Y, anchor.Z, if model then " (the built model's pivot)" else " (a fresh build)"))
	say(string.format("  new %d, updated %d, unchanged %d, hand-edited kept %d, removed %d", #new, #updated, #same, #hand, #removed))
	if mode == "check" then
		-- the built Model against the plan, and its parts' flags
		local problems = 0
		local function bad(t: string)
			problems += 1
			say("  PROBLEM: " .. t)
		end
		if not model then
			bad("no Map." .. NAME)
			return table.concat(out, "\n")
		end
		if #new + #updated + #removed > 0 then
			bad(string.format("the model differs from the plan (new %d, updated %d, removed %d)", #new, #updated, #removed))
		end
		local nParts, nShadow, nPlates, nHoops = 0, 0, 0, 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				nParts += 1
				if d.CanTouch then
					bad(d:GetFullName() .. " CanTouch on")
				end
				if d.CastShadow then
					nShadow += 1
					if d.Name ~= "Deck" then
						bad(d:GetFullName() .. " casts a shadow")
					end
				end
				if not d.Anchored then
					bad(d:GetFullName() .. " not anchored")
				end
				if CollectionService:HasTag(d, "RaceBoost") then
					nPlates += 1
					if d:GetAttribute("OneWay") ~= true or type(d:GetAttribute("Cap")) ~= "number" or type(d:GetAttribute("Accel")) ~= "number" then
						bad(d:GetFullName() .. " a tube plate without its conveyor attributes")
					end
				end
				if d:IsA("UnionOperation") then
					if not (d.CanCollide and d.CanQuery) or d.CollisionFidelity ~= Enum.CollisionFidelity.PreciseConvexDecomposition or d.UsePartColor then
						bad(d:GetFullName() .. " a hoop ring not solid / precise / two-tone")
					end
				end
			elseif d:IsA("Model") and d.Name == "Hoop" then
				nHoops += 1
				if not CollectionService:HasTag(d, "SkyHoop") or type(d:GetAttribute("Radius")) ~= "number" then
					bad(d:GetFullName() .. " not tagged SkyHoop with a Radius")
				end
				if not d:FindFirstChildOfClass("UnionOperation") then
					bad(d:GetFullName() .. " has no ring")
				end
			end
		end
		say(string.format("  built: %d parts (%d hoop rings), %d conveyor plates, %d casting shadows (the deck bodies); %d problems",
			nParts, nHoops, nPlates, nShadow, problems))
		return table.concat(out, "\n")
	end
	if mode == "dry" then
		return table.concat(out, "\n")
	end
	if mode == "undo" then
		if not model then
			return "nothing to undo: no Map." .. NAME
		end
		CHS:SetWaypoint("Before sky hoops removed")
		model:Destroy()
		CHS:SetWaypoint("Sky hoops removed")
		return "removed Map." .. NAME
	end
	assert(mode == "apply", "mode: dry | apply | undo | check | spec")
	CHS:SetWaypoint("Before sky hoops")
	if not model then
		model = Instance.new("Model")
		model.Name = NAME
		model.Parent = map
	end
	(model :: Model).WorldPivot = anchor
	for _, id in removed do
		have[id]:Destroy()
	end
	local function make(s: any)
		local old = have[s.id]
		if old then
			old:Destroy()
		end
		local inst: Instance
		if s.kind == "hoop" then
			inst = buildHoop(model :: Instance, s)
		else
			local p = Instance.new("Part")
			applyPart(p, s)
			p.Parent = model
			inst = p
		end
		inst:SetAttribute("SkyHoopsId", s.id)
		inst:SetAttribute("SkyHoopsSig", sigOf(s))
		inst:SetAttribute("SkyHoopsAt", s.loc)
	end
	for _, s in new do
		make(s)
	end
	for _, s in updated do
		if s.kind == "hoop" then
			make(s)
		else
			local p = have[s.id] :: BasePart
			applyPart(p, s)
			p:SetAttribute("SkyHoopsSig", sigOf(s))
			p:SetAttribute("SkyHoopsAt", s.loc)
		end
	end
	CHS:SetWaypoint("Sky hoops")
	return table.concat(out, "\n")
end

return function(mode: string?): any
	out = {}
	local ok, r = pcall(run, mode or "dry")
	if not ok then
		return "ERROR " .. tostring(r)
	end
	return r
end
