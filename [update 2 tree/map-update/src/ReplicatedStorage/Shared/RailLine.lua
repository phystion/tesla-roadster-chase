--!strict
--[[
	RailLine (map update, local copy "map update.rbxl", 2026-11-14): the railway as data, for the train.
	Pure data and maths, no Instances; the rail builder ([update 2 tree/map-update/build/23_rail.lua) lays the
	track from this file, so the two can never disagree.

	The line, south to north to east (distance d in studs from the south buffer):
	  d 0       the old spur's south buffer (x -560, z 950)
	  d 2450    the old spur's north end (z -1500); from here on the line is new
	  d 2450-3250  climbs 28 studs (4.1 %) up to and through the Divide Tunnel (d 2730..3160)
	  d 3160 on    a viaduct 28 studs up (25 clear under it): over the Sports Road, round a curve of radius 520
	            (d 3950..4766.8) and east over Northgate's four avenues to the east buffer (x 2400, z -3520)
	Stations (platforms built as plain slabs; a site for the train's stops): Sports Park, Northgate.

	Heights: a point's Y is the line's ground level, like a RoadNetwork node: the ballast's top is Y + 0.4,
	the rails' top Y + RailTop. On the viaduct that level is the top of the deck's ballast bed.

	RailLine.Points   { Vector3 }   the centre line (at most 40 apart on ramps and the curve)
	RailLine.Dist     { number }    distance from the south buffer at each point
	RailLine.Length   number
	RailLine.at(d) -> CFrame        on the centre line at the rails' top, facing the way d grows
	RailLine.nearest(pos) -> d      the distance of the point on the line nearest to pos
	RailLine.height(d) -> y         ground level at d
	RailLine.Stations, Tunnels, Crossings, Buffers, Viaduct, OldSpur: see below
	RailLine.PlatformTop            the platforms' top over the line's ground level; their edge is 11.2 from the centre line
]]

local RailLine = {}

local V = Vector3.new

RailLine.Gauge = 5.2 -- between the two rails' centres (rails 2.6 either side of the centre line)
RailLine.RailTop = 1.2 -- the rails' top over the line's ground level (ballast top 0.4, sleeper top 0.75)
RailLine.BallastWidth = 14
RailLine.PlatformTop = 2.4 -- a station platform's top over the line's ground level (1.2 over the rails' top)
RailLine.SleeperSpacing = 12
-- what stays clear round the track everywhere (tunnel, bridges, the Ring overpass over the old spur): a box
-- this wide, this high over the rails' top
RailLine.Clearance = { width = 22, height = 22 }

local X0 = -560 -- the old spur's line
local Z_SOUTH, Z_OLD_END = 950, -1500
local CLIMB = { z0 = -1500, z1 = -2300, height = 28, blend = 120 }
local CURVE = { z = -3000, r = 520 } -- turns east: centre (X0 + r, z)
local Z_EAST = CURVE.z - CURVE.r -- -3520
local X_END = 2400

local D_OLD_END = Z_SOUTH - Z_OLD_END -- 2450
local D_CURVE0 = Z_SOUTH - CURVE.z -- 3950
local D_CURVE1 = D_CURVE0 + CURVE.r * math.pi / 2
local LENGTH = D_CURVE1 + (X_END - (X0 + CURVE.r))
RailLine.Length = LENGTH

local function ease(d: number, L: number, b: number): number
	d = math.clamp(d, 0, L)
	local s = 1 / (L - b)
	if d < b then
		return 0.5 * s * d * d / b
	elseif d > L - b then
		local e = L - d
		return 1 - 0.5 * s * e * e / b
	end
	return 0.5 * s * b + s * (d - b)
end

function RailLine.height(d: number): number
	local d0 = Z_SOUTH - CLIMB.z0
	local L = CLIMB.z0 - CLIMB.z1
	return CLIMB.height * ease(d - d0, L, CLIMB.blend)
end

-- (x, z) and the heading (unit, flat) at distance d
local function flatAt(d: number): (number, number, number, number)
	d = math.clamp(d, 0, LENGTH)
	if d <= D_CURVE0 then
		return X0, Z_SOUTH - d, 0, -1
	elseif d <= D_CURVE1 then
		local a = (d - D_CURVE0) / CURVE.r -- 0 .. pi/2
		local cx, cz = X0 + CURVE.r, CURVE.z
		return cx - CURVE.r * math.cos(a), cz - CURVE.r * math.sin(a), math.sin(a), -math.cos(a)
	end
	return X0 + CURVE.r + (d - D_CURVE1), Z_EAST, 1, 0
end

function RailLine.point(d: number): Vector3
	local x, z = flatAt(d)
	return V(x, RailLine.height(d), z)
end

-- On the centre line at the rails' top, facing the way d grows (pitched with the grade).
function RailLine.at(d: number): CFrame
	local p = RailLine.point(d) + V(0, RailLine.RailTop, 0)
	local q = RailLine.point(math.min(LENGTH, d + 1)) + V(0, RailLine.RailTop, 0)
	if (q - p).Magnitude < 1e-3 then
		local _, _, tx, tz = flatAt(d)
		return CFrame.lookAt(p, p + V(tx, 0, tz))
	end
	return CFrame.lookAt(p, q)
end

-- Points: every 200 on the level straights, 40 on the climb, 26 round the curve.
do
	local stops = { 0, D_OLD_END, Z_SOUTH - CLIMB.z1, D_CURVE0, D_CURVE1, LENGTH }
	local ds = {}
	for i = 1, #stops - 1 do
		local a, b = stops[i], stops[i + 1]
		local step = if i == 2 then 40 elseif i == 4 then 26 else 200
		local n = math.max(1, math.ceil((b - a) / step))
		for k = 0, n - 1 do
			table.insert(ds, a + (b - a) * k / n)
		end
	end
	table.insert(ds, LENGTH)
	local pts = {}
	for i, d in ds do
		pts[i] = RailLine.point(d)
	end
	RailLine.Points = pts
	RailLine.Dist = ds
end

function RailLine.nearest(pos: Vector3): number
	local best, bd = 0, math.huge
	local n = math.ceil(LENGTH / 8)
	for k = 0, n do
		local d = LENGTH * k / n
		local dd = (RailLine.point(d) - pos).Magnitude
		if dd < bd then
			best, bd = d, dd
		end
	end
	return best
end

local function dOfZ(z: number): number
	return Z_SOUTH - z
end

-- The old spur (build/map/roads.lua): what was there before the map update.
RailLine.OldSpur = { x = X0, z0 = Z_OLD_END, z1 = Z_SOUTH, d0 = 0, d1 = D_OLD_END }
RailLine.Buffers = {
	South = { d = 0, pos = RailLine.point(0) },
	East = { d = LENGTH, pos = RailLine.point(LENGTH) },
}
-- The Divide Tunnel: the clear box runs between these two portal faces.
RailLine.Tunnels = {
	{ name = "Divide", d0 = dOfZ(-1780), d1 = dOfZ(-2210), a = RailLine.point(dOfZ(-1780)), b = RailLine.point(dOfZ(-2210)) },
}
-- The viaduct: the deck stands on piers from here to the east buffer.
RailLine.Viaduct = { d0 = dOfZ(-2210), d1 = LENGTH, height = CLIMB.height }
-- Stations: pos = the middle of the platform's edge line on the track's centre line (ground level); the
-- platform is `length` along the track, `width` deep, on `side` of the track looking the way d grows.
RailLine.Stations = {
	{ name = "Sports Park", d = dOfZ(-2900), pos = RailLine.point(dOfZ(-2900)), side = "left", length = 120, width = 12 },
	{ name = "Northgate", d = D_CURVE1 + 840, pos = RailLine.point(D_CURVE1 + 840), side = "right", length = 160, width = 12 },
}
-- Where roads and the track meet. level = a level crossing on the old spur (static gate arms in
-- Map.Escapes.RailCrossings; AI traffic does not stop for a train). over = a road bridge over the track.
-- under = a road passing under the viaduct (nothing to do: listed so nobody has to look).
RailLine.Crossings = {
	{ kind = "level", name = "Desert", road = "Desert", d = dOfZ(800), pos = RailLine.point(dOfZ(800)) },
	{ kind = "level", name = "West3", road = "West3", d = dOfZ(140), pos = RailLine.point(dOfZ(140)) },
	{ kind = "level", name = "West", road = "West", d = dOfZ(-110), pos = RailLine.point(dOfZ(-110)) },
	{ kind = "over", name = "Ring overpass", road = "Ring", d = dOfZ(-1150), pos = RailLine.point(dOfZ(-1150)), clear = 22 },
	{ kind = "over", name = "Summit Pass ramp", road = "SummitPass", d = dOfZ(-1640), pos = RailLine.point(dOfZ(-1640)), clear = 23 },
	{ kind = "under", name = "Sports Road", road = "SportsRoad", d = dOfZ(-2900), pos = RailLine.point(dOfZ(-2900)) },
	{ kind = "under", name = "NG_AveA", road = "NG_AveA", d = D_CURVE1 + 240, pos = RailLine.point(D_CURVE1 + 240) },
	{ kind = "under", name = "NorthAve", road = "NorthAve", d = D_CURVE1 + 640, pos = RailLine.point(D_CURVE1 + 640) },
	{ kind = "under", name = "NG_AveC", road = "NG_AveC", d = D_CURVE1 + 1040, pos = RailLine.point(D_CURVE1 + 1040) },
	{ kind = "under", name = "NG_AveD", road = "NG_AveD", d = D_CURVE1 + 1440, pos = RailLine.point(D_CURVE1 + 1440) },
}

return RailLine
