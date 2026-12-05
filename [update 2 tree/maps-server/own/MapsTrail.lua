--!strict
-- MapsTrail ([MAPS] Testing Server only; user, told that police never arrive on Shuto Expressway because a raised road has no
-- open ground beside it and the map has no road data: "Follow my trail"). The road a player has driven IS a road: this keeps
-- each player's trail (ground points STEP apart, the newest KEEP of them), and PoliceService (maps-server/tools/patches.py)
--   * takes points of it as places a cop may appear (landPoint: behind the player, on ground they drove over), and
--   * drives a cop along it (drive: toward the point LOOK crumbs past the one nearest the cop) until the cop is within the
--     trail's last NEAR crumbs of the player, where it aims at the player as the game always does.
-- A crumb is laid only while the player DRIVES their own car on something solid. A jump of JUMP+ studs (a teleport, a respawn)
-- starts the trail over. Sampled HZ times a second for every player; nothing is ever sent to clients.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MapsTrail = {}

local STEP = 25 -- studs between crumbs
local KEEP = 90 -- crumbs kept (2,250 studs of road)
local JUMP = 220 -- further than this from the last crumb in one sample: a teleport, the trail starts over
local HZ = 8
local LOOK = 3 -- a cop aims this many crumbs past the one nearest it
local NEAR = 3 -- within this many crumbs of the trail's end a cop aims at the player itself
local OFF = 140 -- a cop further than this from every crumb drives to the nearest one first

local trails: { [Player]: { Vector3 } } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- checks: lay a trail by hand / read it
function MapsTrail.set(player: any, points: { Vector3 })
	trails[player] = points
end
function MapsTrail.get(player: any): { Vector3 }
	return trails[player] or {}
end

local function sample()
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return
	end
	params.FilterDescendantsInstances = { cars }
	for _, player in Players:GetPlayers() do
		local car = cars:FindFirstChild("Roadster_" .. tostring(player.UserId))
		local ch = car and car:IsA("Model") and car.PrimaryPart
		if not ch or (car :: Instance):GetAttribute("Driver") ~= player.UserId then
			continue
		end
		local hit = workspace:Raycast(ch.Position, Vector3.new(0, -10, 0), params)
		if not hit or hit.Normal.Y < 0.6 then
			continue -- in the air, on a wall
		end
		local t = trails[player]
		if not t then
			t = {}
			trails[player] = t
		end
		local last = t[#t]
		local d = if last then (hit.Position - last).Magnitude else math.huge
		if last and d > JUMP then
			table.clear(t)
			last = nil
		end
		if not last or d >= STEP then
			table.insert(t, hit.Position)
			if #t > KEEP then
				table.remove(t, 1)
			end
		end
	end
end

-- Places on the trail a cop may appear: crumbs lo .. hi from `tpos` (flat), up to `most` of them spread over that stretch, each
-- with the way along the trail toward the player. A trail shorter than lo: its oldest crumb, if it is at least `least` away.
function MapsTrail.behind(player: any, tpos: Vector3, lo: number, hi: number, most: number?, least: number?): { { p: Vector3, dir: Vector3 } }
	local t = trails[player]
	local out = {}
	if not t or #t < 3 then
		return out
	end
	local hits = {}
	for i = #t - 1, 1, -1 do
		local p = t[i]
		local d = Vector3.new(p.X - tpos.X, 0, p.Z - tpos.Z).Magnitude
		if d >= lo and d <= hi then
			table.insert(hits, i)
		end
	end
	if #hits == 0 then
		local p = t[1]
		if Vector3.new(p.X - tpos.X, 0, p.Z - tpos.Z).Magnitude >= (least or 80) then
			hits = { 1 }
		end
	end
	local n = math.min(most or 4, #hits)
	for k = 1, n do
		local i = hits[math.clamp(math.floor((k - 0.5) / n * #hits) + 1, 1, #hits)]
		local dir = t[i + 1] - t[i]
		dir = Vector3.new(dir.X, 0, dir.Z)
		if dir.Magnitude > 0.1 then
			table.insert(out, { p = t[i], dir = dir.Unit })
		end
	end
	return out
end

-- Where a cop at `pos` chasing `player` should aim to drive along the trail; nil = aim as usual (no trail, or the cop is at
-- the trail's end, close to the player).
function MapsTrail.aim(player: any, pos: Vector3): Vector3?
	local t = trails[player]
	if not t or #t < NEAR + 2 then
		return nil
	end
	local best, bestD = 0, math.huge
	for i = 1, #t do
		local d = (t[i] - pos).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	if best >= #t - NEAR then
		return nil
	end
	if bestD > OFF then
		return t[best]
	end
	return t[math.min(#t, best + LOOK)]
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 1 / HZ then
		acc = 0
		local ok, err = pcall(sample)
		if not ok then
			warn("[MapsTrail] " .. tostring(err))
		end
	end
end)
Players.PlayerRemoving:Connect(function(p)
	trails[p] = nil
end)

return MapsTrail
