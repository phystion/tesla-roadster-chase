--!nonstrict
-- KitSelfTest (RoadsterKit, Studio only): the kit's own drive check for a new map. In a running Studio test, from the
-- command bar / an MCP client eval on the CLIENT:
--   local T = require(game.ReplicatedStorage.RoadsterKitClient.Controllers.KitSelfTest)
--   T.start()      -- the car drives itself (DriveController.debugInput, which only works in Studio)
--   print(T.report())   -- any time: the numbers so far
-- What it does: rest 3 s (is the height steady?) -> a short right-left (does steering turn it?) -> stop -> full throttle,
-- no BOOST, to the end of the clear road (0-60, 0-100, top speed) -> brake -> U-turn (no room for one within 10 s, as on
-- a one-way carriageway: RESPAWN to the spawn instead) -> throttle + BOOST (top under BOOST) -> again until 60 s of
-- driving -> RESPAWN (back on the spawn?). The road ahead is read by rays every frame (the floor goes on,
-- nothing at bumper height) out to the braking distance, so it stops before whatever ends the straight.
-- It never starts by itself and does nothing outside Studio.
local KitSelfTest = {}

local T: any = nil

function KitSelfTest.report(): string
	return if T then T.report() else "not started"
end

function KitSelfTest.state(): any
	return T
end

function KitSelfTest.stop()
	if T then
		T.running = false
	end
end

function KitSelfTest.start(): string
	local RS = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local Players = game:GetService("Players")
	local lp = Players.LocalPlayer
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local DC = require(script.Parent:WaitForChild("DriveController"))
	local KC = require(script.Parent:WaitForChild("KitClient"))
	if T and T.running then
		return "already running"
	end
	if not DC.getCar() then
		return "no car yet"
	end
	T = { running = true, phase = "rest", log = {}, t0 = os.clock(), top = 0, topBoost = 0, driveTime = 0, dist = 0, frames = 0, worst = 0, airTime = 0, maxAir = 0, turns = 0, impacts = 0 }
	local function note(s)
		table.insert(T.log, string.format("%.1fs %s", os.clock() - T.t0, s))
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local function refresh()
		local list = {}
		for _, n in { "Cars", "RideAssist" } do
			local f = workspace:FindFirstChild(n)
			if f then table.insert(list, f) end
		end
		if lp.Character then table.insert(list, lp.Character) end
		params.FilterDescendantsInstances = list
	end
	refresh()
	local function flat(v)
		local f = Vector3.new(v.X, 0, v.Z)
		return f.Magnitude > 1e-3 and f.Unit or Vector3.new(0, 0, -1)
	end
	-- clear road ahead of pos along d (studs, up to max)
	local function ahead(pos, d, max)
		local g = workspace:Raycast(pos, Vector3.new(0, -8, 0), params)
		if not g then return 0 end
		local prev = g.Position
		local len = 0
		for s = 12, max, 12 do
			local q = Vector3.new(pos.X, prev.Y, pos.Z) + d * s
			local c = workspace:Raycast(q + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), params)
			if not c or c.Normal.Y < 0.9 or math.abs(c.Position.Y - prev.Y) > 2.2 then break end
			local a = prev + Vector3.new(0, 2, 0)
			if workspace:Raycast(a, (c.Position + Vector3.new(0, 2, 0)) - a, params) then break end
			prev = c.Position
			len = s
		end
		return len
	end
	function T.report()
		local car = DC.getCar()
		local ch = car and car.PrimaryPart
		local s = DC.state()
		local o = {
			("phase %s running %s t %.0fs | rest Y %.3f..%.3f | 0-60 %s 0-100 %s | top %.1f (no BOOST) %.1f (BOOST) | throttle held %.1fs | driving %.1fs dist %.0f | steer: %.0f deg in the slalom, %.0f deg in %d U-turns (%d times back to the spawn instead) | air %.1fs (longest %.2fs) | frames %d avg %.1f ms worst %.0f ms | putbacks %s (%s) | crumbs %s"):format(
				T.phase, tostring(T.running), os.clock() - T.t0, T.restMin or 0, T.restMax or 0, T.t60 and string.format("%.2fs", T.t60) or "-", T.t100 and string.format("%.2fs", T.t100) or "-",
				T.top, T.topBoost, T.held or 0, T.driveTime, T.dist, T.steerDeg or 0, T.turned or 0, T.turns, T.backs or 0, T.airTime, T.maxAir, T.frames, T.frames > 0 and (os.clock() - T.t0) * 1000 / T.frames or 0, T.worst * 1000,
				tostring(lp:GetAttribute("KitPutBacks")), tostring(lp:GetAttribute("KitPutBackWhy")), tostring(lp:GetAttribute("KitCrumbs"))),
			("now: pos %s speed %.1f grounded %s up %.2f | respawn %s | err %s"):format(ch and tostring(ch.Position) or "no car", s.speed, tostring(s.grounded), ch and ch.CFrame.UpVector.Y or 0, tostring(T.respawn), tostring(T.err)),
			table.concat(T.log, " ; "),
		}
		return table.concat(o, "\n")
	end
	task.spawn(function()
		local ok, err = pcall(function()
			local car = DC.getCar()
			local ch = car.PrimaryPart
			local spawnPos = ch.Position
			local target = flat(ch.CFrame.LookVector)
			local spawnLook = target
			local last = os.clock()
			local lastPos = ch.Position
			local airStart = nil
			local phase, phaseAt = "rest", os.clock()
			local launch, launchAt, heldFrom = 0, nil, nil
			local turnFrom, revUntil = nil, 0
			local respawnAt = nil
			local prevSpeed = 0
			local input = { axis = 0, steer = 0, handbrake = true }
			DC.debugInput = input
			local function set(p)
				phase, phaseAt = p, os.clock()
				T.phase = p
				note(p)
			end
			while T.running do
				RunService.Heartbeat:Wait()
				local now = os.clock()
				local dt = now - last
				last = now
				T.frames += 1
				T.worst = math.max(T.worst, dt)
				car = DC.getCar()
				ch = car and car.PrimaryPart
				if not ch then
					note("no car")
					continue
				end
				if T.frames % 120 == 0 then refresh() end
				local s = DC.state()
				local v = s.speed
				local pos = ch.Position
				local step = (pos - lastPos).Magnitude
				lastPos = pos
				local look = flat(ch.CFrame.LookVector)
				if phase ~= "rest" and phase ~= "respawn" and phase ~= "done" and phase ~= "back" then
					T.driveTime += dt
					if step < 60 then T.dist += step end
				end
				if not s.grounded then
					airStart = airStart or now
					T.airTime += dt
				elseif airStart then
					T.maxAir = math.max(T.maxAir, now - airStart)
					if now - airStart > 0.4 then note(("air %.2fs at %s"):format(now - airStart, tostring(pos))) end
					airStart = nil
				end
				if prevSpeed - v > 45 and dt < 0.1 then
					T.impacts += 1
					note(("lost %.0f studs/s in a frame at %s"):format(prevSpeed - v, tostring(pos)))
				end
				prevSpeed = v
				local stopDist = v * v / 140 + 60
				-- (a launch reads the road along its line, not along a nose that is a degree or two off it)
				local clear = ahead(pos, if phase == "launch1" or phase == "launchB" then target else look, math.min(1100, stopDist + 240))
				if phase == "rest" then
					T.restMin = math.min(T.restMin or math.huge, pos.Y)
					T.restMax = math.max(T.restMax or -math.huge, pos.Y)
					if now - phaseAt >= 3 then
						set("steer")
					end
				elseif phase == "steer" then
					-- steering: a short right-then-left at about 20 studs/s (the most the heading swings from where it was), then
					-- back onto the road's line
					local e = now - phaseAt
					input.handbrake = false
					input.axis = if v < 20 then 0.5 else 0
					local back = -math.asin(math.clamp(look:Cross(target).Y, -1, 1))
					input.steer = if e < 0.5 then 0 elseif e < 0.85 then 1 elseif e < 1.2 then -1 else math.clamp(back * 3, -0.5, 0.5)
					T.steerDeg = math.max(T.steerDeg or 0, math.deg(math.acos(math.clamp(look:Dot(target), -1, 1))))
					if e > 2.4 then
						set("settle")
					end
				elseif phase == "settle" then
					-- to a stop (brake only while rolling forward: held, the pedal would go on into reverse), then from rest
					local rolling = (tonumber(s.forward) or 0) > 2
					input.axis, input.steer, input.handbrake = if rolling then -1 else 0, 0, not rolling
					if not rolling then
						T.stillAt = T.stillAt or now
						if now - T.stillAt > 0.7 then
							input.handbrake = false
							launch = 1
							launchAt, heldFrom = now, now
							set("launch1")
						end
					else
						T.stillAt = nil
					end
				elseif phase == "launch1" or phase == "launchB" then
					local boost = phase == "launchB"
					local ang = -math.asin(math.clamp(look:Cross(target).Y, -1, 1))
					input.axis, input.handbrake, input.boost = 1, false, boost and v > 30
					input.steer = math.clamp(ang * 2.5, -0.25, 0.25)
					if launch == 1 then
						if not T.t60 and v >= 60 then T.t60 = now - launchAt end
						if not T.t100 and v >= 100 then T.t100 = now - launchAt end
					end
					if boost then T.topBoost = math.max(T.topBoost, v) else T.top = math.max(T.top, v) end
					T.held = math.max(T.held or 0, now - heldFrom)
					if clear < stopDist or now - phaseAt > 14 then
						input.boost = false
						set("brake")
					end
				elseif phase == "brake" then
					input.axis, input.steer, input.boost = -1, 0, false
					if v < 6 or now - phaseAt > 8 then
						input.axis = 0
						turnFrom = look
						T.turns += 1
						set("uturn")
					end
				elseif phase == "uturn" then
					-- full lock at walking pace; a wall ahead = back up on the other lock
					local dot = look:Dot(-target)
					local near = ahead(pos, look, 36)
					if now < revUntil then
						input.axis, input.steer = -1, -1
					elseif near < 24 and dot < 0.9 then
						revUntil = now + 2
					else
						input.axis = (v < 14) and 0.55 or 0
						input.steer = 1
					end
					input.handbrake = false
					if dot <= 0.985 and now - phaseAt > 10 then
						-- no room to turn round here (a one-way carriageway between walls): back to the spawn, and again from there
						T.turned = (T.turned or 0) + math.deg(math.acos(math.clamp(turnFrom:Dot(look), -1, 1)))
						T.backs = (T.backs or 0) + 1
						input.axis, input.steer, input.handbrake = 0, 0, true
						KC.respawn()
						target = spawnLook
						set("back")
					elseif dot > 0.985 then
						T.turned = (T.turned or 0) + math.deg(math.acos(math.clamp(turnFrom:Dot(look), -1, 1)))
						target = -target
						input.steer = 0
						heldFrom = now
						launch += 1
						if T.driveTime >= 60 then
							set("stop")
						else
							set("launchB")
						end
					end
				elseif phase == "back" then
					if now - phaseAt > 2.8 then
						input.handbrake = false
						heldFrom = now
						launch += 1
						set(if T.driveTime >= 60 then "stop" else "launchB")
					end
				elseif phase == "stop" then
					input.axis, input.steer, input.boost = -1, 0, false
					if v < 4 or now - phaseAt > 6 then
						input.axis, input.handbrake = 0, true
						respawnAt = now
						KC.respawn()
						set("respawn")
					end
				elseif phase == "respawn" then
					if now - respawnAt > 2.5 then
						T.respawn = ("%.1f studs from the spawn, up %.2f, speed %.1f"):format((pos - spawnPos).Magnitude, ch.CFrame.UpVector.Y, v)
						set("done")
						T.running = false
					end
				end
				if phase ~= "rest" and phase ~= "respawn" and phase ~= "done" and T.driveTime >= 60 and (phase == "launch1" or phase == "launchB") and v < 250 then
					-- enough driving: stop where it is
					set("stop")
				end
			end
		end)
		T.err = if ok then nil else tostring(err)
		T.running = false
		DC.debugInput = nil
	end)
	return "started"
end

return KitSelfTest
