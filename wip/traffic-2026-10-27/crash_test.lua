-- wip (traffic agent, 2026-10-27): play-test check of the traffic crash rules (client, in a
-- play test where the player drives their car on the Ring's south straight, westbound express
-- lane z 1033.5). _G.CrashTestMode = "headon" | "struck" | "rearend":
--   headon  = my car faces east, a westbound car comes down my lane, I drive at it
--   struck  = my car stands still facing west, a westbound car comes from behind
--   rearend = my car faces west behind a westbound car and drives into it
-- Logs every DriveController.crash call (mode), my speed every 0.1 s after the hit for 1.3 s, the
-- traffic car's highest point over my chassis and my car's lowest up-vector (a tumble).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local PS = lp:WaitForChild("PlayerScripts")
local TCtl = require(PS.Controllers.TrafficController)
local DC = require(PS.Controllers.DriveController)
local Traffic = require(RS.Shared.Traffic)
local MODE = _G.CrashTestMode or "headon"
local LANE_Z = 1033.5
local plan = TCtl.plan()
local mine = DC.getCar()
local ch = mine.PrimaryPart

-- wait for the right car
local target
local tw = os.clock()
while os.clock() - tw < 30 and not target do
	local now = workspace:GetServerTimeNow()
	local nearest, nd = nil, math.huge
	for _, car in plan.cars do
		local cf, sp = Traffic.state(car, now)
		local d = cf.Position - ch.Position
		if math.abs(cf.Z - LANE_Z) < 3 and cf.LookVector.X < -0.95 and sp > 45 then
			if MODE == "rearend" then
				-- ahead of me (west), 40-140 studs
				if d.X < 0 and -d.X > 40 and -d.X < 140 and -d.X < nd then
					nearest, nd = { car = car, sp = sp }, -d.X
				end
			elseif d.X > 0 and d.X < 420 and d.X < nd then
				nearest, nd = { car = car, sp = sp }, d.X
			end
		end
	end
	if nearest and (MODE == "rearend" or nd > 160) then
		target = nearest
	end
	task.wait(0.05)
end
if not target then
	return MODE .. ": no car came"
end
local id = target.car.id
local calls = {}
local orig = DC.crash
local t0 = os.clock()
DC.crash = function(...)
	local a = { ... }
	if a[1] == DC then
		table.remove(a, 1)
	end
	table.insert(calls, string.format("t=%.2f crash sev %.1f theirs %.1f mode %s", os.clock() - t0, tonumber(a[2]) or -1, tonumber(a[3]) or -1, tostring(a[4])))
	return orig(...)
end
-- drive (lane keeping) or stand still
local axis = if MODE == "struck" then 0 else 1
DC.debugInput = { axis = axis, steer = 0 }
local keep = RunService.RenderStepped:Connect(function()
	local cf = ch.CFrame
	local look = cf.LookVector
	local face = if look.X >= 0 then 1 else -1
	local err = (cf.Position.Z - LANE_Z) * face
	DC.debugInput = { axis = axis, steer = math.clamp(-err * 0.06 - look.Z * face * 2.5, -1, 1) }
end)
local hitAt
local speeds = {}
local nextS = 0
local maxH, upMin = -math.huge, 1
local before
while os.clock() - t0 < 8 do
	RunService.Heartbeat:Wait()
	local v = ch.AssemblyLinearVelocity
	local _, knocked = TCtl.debugActive()
	local k = knocked[id]
	if k and not hitAt then
		hitAt = os.clock() - t0
		before = v
	end
	if k and k.proxy and k.proxy.Parent then
		maxH = math.max(maxH, k.proxy.Position.Y - ch.Position.Y)
	end
	if hitAt then
		upMin = math.min(upMin, ch.CFrame.UpVector.Y)
		local dt = os.clock() - t0 - hitAt
		if dt >= nextS then
			table.insert(speeds, string.format("+%.1f %.1f", dt, Vector3.new(v.X, 0, v.Z).Magnitude))
			nextS += 0.1
		end
		if dt > 1.3 then
			break
		end
	end
end
keep:Disconnect()
DC.debugInput = { axis = 0, steer = 0 }
task.delay(1.5, function()
	DC.debugInput = nil
end)
DC.crash = orig
return string.format("%s: car %d (%.0f studs/s); hit at %s; my flat speed before %.1f; after: %s; traffic car's top over my chassis %.1f; my lowest up %.2f\n%s",
	MODE, id, target.sp, tostring(hitAt and string.format("%.2f s", hitAt)), before and Vector3.new(before.X, 0, before.Z).Magnitude or -1,
	table.concat(speeds, " "), maxH, upMin, table.concat(calls, "\n"))
