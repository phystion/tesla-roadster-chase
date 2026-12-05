--!nonstrict
-- Lanes (content bot, CONTENT PLACE ONLY): lane checks on Planner.tracks (where traffic, and any car
-- given as a track, will be) for the cars that weave the Ring: the car in front (LeadDrive) and AUTO
-- (AutoWeave). Tracks are relative to the weaving car (s ahead of it, d right of the centre line).
-- API: Lanes.onRing(pos, look) -> (on your side of the Ring, its direction for Road.get)
--      Lanes.hitTime(tracks, d, v, horizon, clear) -> (s until a car in lane d is within `clear` studs of
--        the nose at speed v, the car) ; math.huge = open all the way
--      Lanes.canEnter(tracks, d, v, horizon, clear) -> nothing in lane d beside it, just ahead or just
--        behind for the first `horizon` s (a lane change can start now)
local Road = require(script.Parent:WaitForChild("Road"))
local Planner = require(script.Parent:WaitForChild("Planner"))

local HL = Planner.EGO_HL
local DT = Planner.P.DT

local Lanes = {}

-- (Core's check) on the Ring's carriageway on your side, and which way along it you face
function Lanes.onRing(pos: Vector3, look: Vector3): (boolean, boolean)
	local fwd = Road.directionAt(pos, look)
	local r = Road.get(fwd)
	local s, d = r:project(pos)
	local p = r:world(s, 0)
	return d > 1 and d < 31 and math.abs(pos.Y - p.Y) < 8, fwd
end

function Lanes.hitTime(tracks: any, d: number, v: number, horizon: number, clear: number): (number, any)
	local best, by = math.huge, nil
	for _, tr in tracks do
		for k = 1, tr.n do
			local t = (k - 1) * DT
			if t > horizon or t >= best then
				break
			end
			local gap = tr.s[k] - v * t -- its centre ahead of ours then
			if math.abs(tr.d[k] - d) < 6 and gap > -(tr.hl + HL) and gap < clear + tr.hl + HL then
				best, by = t, tr
				break
			end
		end
	end
	return best, by
end

function Lanes.canEnter(tracks: any, d: number, v: number, horizon: number, clear: number): boolean
	for _, tr in tracks do
		for k = 1, tr.n do
			local t = (k - 1) * DT
			if t > horizon then
				break
			end
			local gap = tr.s[k] - v * t
			if math.abs(tr.d[k] - d) < 7 and gap > -(clear * 0.6 + tr.hl + HL) and gap < clear + tr.hl + HL then
				return false
			end
		end
	end
	return true
end

return Lanes
