--!strict
--[[
	BankHeist: the bank job's numbers and its laser course (2026-11-20, user: "bank also needs a system where players have to go
	through a lazer obvstical course, take a diamond , escape the building and escape police for x amount of time", "5k every
	15 min"). Data + pure geometry: the server (Services/BankHeistService) and every client (Controllers/BankHeistController)
	read the same table, and the lasers move on the shared server clock, so everyone sees the same beams.

	THE JOB: walk into the bank (Workspace.Map.GarageBank.Bank, built by backups/2026-11-20-garage-bank/build_garage_bank.lua),
	through the lobby's north door, along the three lanes of the laser hall (west lane north, middle lane south, east lane north),
	into the vault, and take the diamond off its podium. A beam touched = back to the lobby door (nothing else lost). With the
	diamond the beams are off; out of the building, the getaway starts: the chase quest `bankjob` (Missions.Config; MissionService
	.startDirect): Escape s of being chased and moving, then Reward. Caught = failed, no fine (the chase quests' rule). Reward
	and Cooldown are the user's ("5k every 15 min": every clear pays in full, Missions.Config `fullRepeat`); Escape (2:00), the
	police (LOSE THEM's: stage 1 rising to 3) and "back to the lobby door" are this session's choices, not the user's words.

	The frame: Bank.Heist.Origin (a Persistent model: on every client). Local (u, y, d): u = east of the bank's middle, y = up
	from the bank's floor, d = into the building from the sidewalk's edge. World = Origin.CFrame * Vector3.new(u, y, -d).

	Lasers: { kind, lane, ... }, each a thin beam (or three, "blink"):
	  bar    across the lane at d, y: still. Jump it.
	  sweep  a bar sliding d0 <-> d1 at y, there and back in `period` s.
	  rise   a bar at d going up and down y0 <-> y1: under it while it is up, or over it while it is down.
	  blink  three bars at d (ys) on for `on` s, off for `off` s: through while they are off.
	  post   an upright beam at d sliding across the lane, side to side in `period` s: round it.
	`phase` (0..1) shifts one against the other.
]]

local BankHeist = {}

BankHeist.MissionId = "bankjob"
BankHeist.Reward = 5000 -- $ every clear (the user's)
BankHeist.Cooldown = 900 -- s between paid heists per player, saved (the user's: "every 15 min")
BankHeist.Escape = 120 -- s of chase to survive (this session's number)
BankHeist.Chase = { from = 1, to = 3, every = 40, grace = 8 } -- Missions.ChaseRules stages (LOSE THEM's)

BankHeist.Path = { "Map", "GarageBank", "Bank", "Heist", "Origin" }
-- the building, porch included: leaving this box with the diamond starts the getaway
BankHeist.Bounds = { u0 = -21.5, u1 = 21.5, d0 = 3.2, d1 = 76, y0 = -4, y1 = 18 }
BankHeist.Hall = { u0 = -19.5, u1 = 19.5, d0 = 35, d1 = 62 } -- where beams can touch you
BankHeist.Start = { u = -13.5, d = 30, face = 0 } -- the lobby, in front of the hall's door: where a touched beam puts you
BankHeist.Diamond = { u = -8, y = 5.5, d = 68.5, reach = 4.5, serverReach = 9, size = 1.5 }
BankHeist.MinRun = 4 -- s from the hall's door to the diamond a player cannot beat on foot (server: a take sooner is refused)
BankHeist.Body = { radius = 0.9, tall = 5.3 } -- the player against a beam: a standing post this wide and tall
BankHeist.Beam = { radius = 0.12, color = Color3.fromRGB(255, 40, 40), hitColor = Color3.fromRGB(255, 255, 255) }
BankHeist.Near = 170 -- studs from the bank inside which a client draws the beams at all

BankHeist.Lanes = {
	{ u0 = -19.5, u1 = -7 }, -- west: north from the lobby door
	{ u0 = -6, u1 = 6 }, -- middle: back south
	{ u0 = 7, u1 = 19.5 }, -- east: north to the vault's door
}

BankHeist.Lasers = {
	{ kind = "bar", lane = 1, d = 40, y = 1.2 },
	{ kind = "rise", lane = 1, d = 46, y0 = 0.4, y1 = 8.4, period = 3.0, phase = 0 },
	{ kind = "sweep", lane = 1, d0 = 49.5, d1 = 54.5, y = 1.2, period = 2.4, phase = 0 },
	{ kind = "post", lane = 2, d = 54, period = 2.6, phase = 0 },
	{ kind = "blink", lane = 2, d = 49, ys = { 1.2, 3.4, 5.6 }, on = 1.5, off = 1.5, phase = 0 },
	{ kind = "post", lane = 2, d = 44, period = 2.0, phase = 0.5 },
	{ kind = "blink", lane = 3, d = 44, ys = { 1.2, 3.4, 5.6 }, on = 1.4, off = 1.2, phase = 0.3 },
	{ kind = "rise", lane = 3, d = 49, y0 = 0.4, y1 = 8.4, period = 2.4, phase = 0.5 },
	{ kind = "post", lane = 3, d = 53, period = 2.2, phase = 0 },
	{ kind = "post", lane = 3, d = 56, period = 2.2, phase = 0.5 },
	{ kind = "bar", lane = 3, d = 59.5, y = 1.2 },
}
BankHeist.PostTop = 12 -- an upright beam's height
BankHeist.PostInset = 0.8 -- how near a lane's wall an upright beam comes

-- 0 -> 1 -> 0 over one period (a triangle wave), x in periods
local function tri(x: number): number
	local f = x - math.floor(x)
	return if f < 0.5 then f * 2 else 2 - f * 2
end

function BankHeist.origin(): CFrame?
	local at: Instance? = workspace
	for _, name in BankHeist.Path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return if at and at:IsA("BasePart") then at.CFrame else nil
end

function BankHeist.toWorld(origin: CFrame, u: number, y: number, d: number): Vector3
	return origin * Vector3.new(u, y, -d)
end

function BankHeist.toLocal(origin: CFrame, pos: Vector3): (number, number, number)
	local p = origin:PointToObjectSpace(pos)
	return p.X, p.Y, -p.Z
end

function BankHeist.inside(origin: CFrame, pos: Vector3): boolean
	local u, y, d = BankHeist.toLocal(origin, pos)
	local b = BankHeist.Bounds
	return u >= b.u0 and u <= b.u1 and d >= b.d0 and d <= b.d1 and y >= b.y0 and y <= b.y1
end

-- The beams of one laser at clock t: a list of { a = Vector3(u, y, d), b = Vector3(u, y, d), post = boolean }, empty while a
-- "blink" is off. (Local points; the caller turns them into the world's with toWorld.)
function BankHeist.beams(l: any, t: number): { any }
	local lane = BankHeist.Lanes[l.lane]
	local out = {}
	local x = if l.period then t / l.period + (l.phase or 0) else 0
	if l.kind == "bar" then
		out[1] = { a = Vector3.new(lane.u0, l.y, l.d), b = Vector3.new(lane.u1, l.y, l.d), post = false }
	elseif l.kind == "sweep" then
		local d = l.d0 + (l.d1 - l.d0) * tri(x)
		out[1] = { a = Vector3.new(lane.u0, l.y, d), b = Vector3.new(lane.u1, l.y, d), post = false }
	elseif l.kind == "rise" then
		local y = l.y0 + (l.y1 - l.y0) * tri(x)
		out[1] = { a = Vector3.new(lane.u0, y, l.d), b = Vector3.new(lane.u1, y, l.d), post = false }
	elseif l.kind == "blink" then
		local whole = l.on + l.off
		local f = (t / whole + (l.phase or 0)) % 1
		if f * whole < l.on then
			for i, y in l.ys do
				out[i] = { a = Vector3.new(lane.u0, y, l.d), b = Vector3.new(lane.u1, y, l.d), post = false }
			end
		end
	elseif l.kind == "post" then
		local inset = BankHeist.PostInset
		local u = lane.u0 + inset + (lane.u1 - lane.u0 - 2 * inset) * tri(x)
		out[1] = { a = Vector3.new(u, 0, l.d), b = Vector3.new(u, BankHeist.PostTop, l.d), post = true }
	end
	return out
end

-- Does a player standing at local (u, d), feet at y `feet`, touch any beam at clock t?
function BankHeist.touched(t: number, u: number, feet: number, d: number): boolean
	local h = BankHeist.Hall
	if u < h.u0 or u > h.u1 or d < h.d0 - 1 or d > h.d1 + 1 then
		return false
	end
	local r = BankHeist.Body.radius + BankHeist.Beam.radius
	local head = feet + BankHeist.Body.tall
	for _, l in BankHeist.Lasers do
		for _, beam in BankHeist.beams(l, t) do
			if beam.post then
				local du, dd = u - beam.a.X, d - beam.a.Z
				if du * du + dd * dd < r * r and feet < beam.b.Y then
					return true
				end
			elseif math.abs(d - beam.a.Z) < r and u > beam.a.X - r and u < beam.b.X + r then
				local y = beam.a.Y
				if y > feet - BankHeist.Beam.radius and y < head + BankHeist.Beam.radius then
					return true
				end
			end
		end
	end
	return false
end

return BankHeist
