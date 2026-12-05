-- world_reach.lua (heist copy, WORLD agent): can a STOCK Roadster make every hop of every sky course, with margin?
-- Runs world_data.lua with a ctx that only collects each course's pads and hops (builds nothing) and flies every hop
-- with the real numbers: Shared.DriveConfig.AChassis (Fly, Jump, AirControl), Shared.AChassis.Tune (GravComp,
-- Rig.ChassisY) and Shared.Config.stats({}) (stock: flySeconds 4), integrating the force rules of AChassis/Arcade.step
-- (FLY lift / MaxHeight hover / MaxRise cap / damping, the nose-down tilt carrying the lift forward, the Follow pull,
-- gravity) at 240 Hz. "Ground" under the car = the highest course pad under it, else the real map under it (a ray
-- like Arcade's height ray: water ignored, so over the sea it is the seabed). Above MaxHeight over that ground the jets
-- only hover: over open air between two sky pads a car can't climb, only coast up on what it had (vy / 3).
-- v2 2026-11-06: the car is a box (7.4 x 4.6 x 15.4 over its wheels, turned to its heading) and a pad's body is solid:
--   touching a pad's side or underside on the way is a FAIL ("hit the side of ..."; v1 let the car pass through and
--   land on top later, so its B results were too kind). Margins per hop: FLY left at touchdown (one burn, no refill),
--   the wheels' clearance over the target's edge as the car first gets over it, how far in it lands, and (B) the room
--   left to stop on the pad (braking 60 studs/s^2).
-- v3 2026-11-06: FlyFloor (coordinator / MISSION): while a run with checkpoint pads is armed, the height the FLY hover
--   rule compares with MaxHeight is min(height over the ground, height over the current checkpoint pad's top), so the
--   jets climb anywhere up to MaxHeight over the last pad stood on, over the gaps too. Modelled here with the
--   checkpoint = the pad the hop takes off from (opts.noFloor = true flies the old rule).
-- Technique A: stopped near the takeoff edge, press FLY (the jump) and hold it, climb straight up until the wheels clear
--   the target by 3, then tilt forward (35 deg at 2 rad/s, toward the target) and release FLY once the drop lands 6
--   inside the target: it drops onto it.
-- Technique B: drive at the target from the pad's far side (40 studs/s^2, cap 120), press FLY 8 before the edge, hold
--   FLY + forward, release over the target. (From the ground, a "ground" pad: the run-up across its own area.)
-- Usage: loadstring(HS:GetAsync(".../tools/world_reach.lua", true))()({ only = { "course_skyline" } })
--   opts.src = world_data source text to read instead of the file (a before / after comparison)
--   opts.courses = { [id] = { pads = {...}, hops = {...}, flat = groundY? } } to fly instead of world_data's
--   opts.detail = true: one line per technique with every number
-- v4 2026-11-06: a course may carry tokens = { Vector3 } (opts.courses): each flight records how close the car's centre
--   comes to each (result.near[i], studs; Rules.Pickup.Car 11 picks a token up), so a token put on a hop's arc can be
--   checked against all three techniques' paths
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/"

-- the car's box for touching pads: half width / half length, height over the wheels (the Roadster's body: 7.3 wide,
-- 15.05 long, 4.4 tall; a little more for the wheels' flare and the wing)
local CAR_HW, CAR_HL, CAR_H = 3.7, 7.7, 4.6
local BRAKE = 65 -- studs/s^2 on a deck (measured: a stock car stops from 122 in ~106-109 studs, ~69)
local CSPEED = 20 -- technique C's approach speed (studs/s; opts.cSpeed)

local function fresh(m: Instance): any
	local c = m:Clone()
	c.Parent = SS
	local ok, v = pcall(require, c)
	c:Destroy()
	assert(ok, "require failed: " .. tostring(v))
	return v
end

return function(opts: any?): string
	opts = opts or {}
	local Shared = RS:WaitForChild("Shared")
	-- (Tune requires siblings: clone the whole AChassis folder plus the modules it reads)
	local DC = fresh(Shared.DriveConfig)
	local tmp = Instance.new("Folder")
	tmp.Name = "Shared"
	for _, n in { "AChassis", "CarFeelConfig", "DriveConfig", "Config" } do
		local m = Shared:FindFirstChild(n)
		if m then
			m:Clone().Parent = tmp
		end
	end
	tmp.Parent = SS
	local okT, Tune = pcall(require, (tmp :: any).AChassis.Tune)
	local okC, Config = pcall(require, (tmp :: any).Config)
	tmp:Destroy()
	assert(okT, "Tune: " .. tostring(Tune))
	assert(okC, "Config: " .. tostring(Config))
	local stock = Config.stats({}, nil)
	local AC = DC.AChassis
	local F, AIR = AC.Fly, AC.AirControl
	local g = if Tune.GravComp > 0 then Tune.GravComp else workspace.Gravity
	local ride = Tune.Rig.ChassisY
	local meterSecs = stock.flySeconds
	local JUMP = AC.Jump.Speed
	local MAXP = AIR.FlyMaxPitch
	local PRATE = AIR.PitchRate
	local FOLLOW = AIR.Follow
	local top = (function()
		local map = workspace:FindFirstChild("Map")
		local mx = map and map:GetAttribute("WorldMax")
		return (if typeof(mx) == "Vector3" then mx.Y else math.huge) - 25
	end)()

	-- the data, collected
	local placesM = Shared:FindFirstChild("Missions") and Shared.Missions:FindFirstChild("Places")
	local Places = fresh(placesM)
	local courses = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local own = workspace.Map:FindFirstChild("Missions")
	params.FilterDescendantsInstances = if own then { own } else {}
	if opts.courses then
		courses = opts.courses
	else
		local ctx = {
			Places = Places,
			add = function() end,
			group = function() end,
			find = function() return nil end,
			ground = function(x: number, z: number): number
				local r = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1000, 0), params)
				return if r then r.Position.Y else 0
			end,
			course = function(id: string, info: any)
				courses[id] = info
			end,
		}
		local src = opts.src or HS:GetAsync(BASE .. "world_data.lua", true)
		src = string.gsub(src, "\r", "")
		assert(loadstring(src, "=world_data"))()(ctx)
	end

	-- footprint helpers
	local function inside(pad: any, p: Vector3, inset: number): boolean
		local l = pad.top:PointToObjectSpace(Vector3.new(p.X, pad.top.Y, p.Z))
		return math.abs(l.X) <= pad.w / 2 - inset and math.abs(l.Z) <= pad.l / 2 - inset
	end

	local function groundUnder(c: any, p: Vector3): number
		local best = -math.huge
		for _, pad in c.pads do
			if not pad.ground and pad.top.Y <= p.Y - ride + 0.5 and inside(pad, p, 0) then
				best = math.max(best, pad.top.Y)
			end
		end
		local world
		if c.flat then
			world = c.flat
		else
			local r = workspace:Raycast(Vector3.new(p.X, p.Y, p.Z), Vector3.new(0, -2000, 0), params)
			world = if r then r.Position.Y else -60
		end
		return math.max(best, world)
	end

	-- the car's box (yaw = heading) against a pad's body box (yaw = the pad's): do they overlap in plan?
	local function planOverlap(pos: Vector3, heading: Vector3, pad: any): boolean
		local hd = Vector3.new(heading.X, 0, heading.Z)
		hd = if hd.Magnitude > 1e-3 then hd.Unit else Vector3.new(0, 0, -1)
		local hr = Vector3.new(-hd.Z, 0, hd.X)
		local pr, pl = pad.top.RightVector, pad.top.LookVector
		pr = Vector3.new(pr.X, 0, pr.Z).Unit
		pl = Vector3.new(pl.X, 0, pl.Z).Unit
		local d = Vector3.new(pad.top.X - pos.X, 0, pad.top.Z - pos.Z)
		for _, ax in { hd, hr, pr, pl } do
			local ra = math.abs(hr:Dot(ax)) * CAR_HW + math.abs(hd:Dot(ax)) * CAR_HL
			local rb = math.abs(pr:Dot(ax)) * pad.w / 2 + math.abs(pl:Dot(ax)) * pad.l / 2
			if math.abs(d:Dot(ax)) > ra + rb then
				return false
			end
		end
		return true
	end

	-- the point of `a` nearest `b` along the centre line, `inset` inside a's edge (marching in 0.5 steps)
	local function edgePoint(a: any, b: any, inset: number): (Vector3, Vector3)
		local c0 = Vector3.new(a.top.X, a.top.Y, a.top.Z)
		local c1 = Vector3.new(b.top.X, a.top.Y, b.top.Z)
		local d = (c1 - c0)
		d = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, -1)
		local p = c0
		for s = 0, 2000, 0.5 do
			local q = c0 + d * s
			if not inside(a, q, inset) then
				break
			end
			p = q
		end
		return p, d
	end

	local function gapAlong(a: any, b: any): number
		local pa = edgePoint(a, b, 0)
		local c0 = Vector3.new(b.top.X, 0, b.top.Z)
		local d = Vector3.new(pa.X, 0, pa.Z) - c0
		d = if d.Magnitude > 1e-3 then d.Unit else Vector3.new(0, 0, 1)
		local pb = c0
		for s = 0, 2000, 0.5 do
			local q = c0 + d * s
			if not inside(b, Vector3.new(q.X, b.top.Y, q.Z), 0) then
				break
			end
			pb = q
		end
		return (Vector3.new(pa.X, 0, pa.Z) - pb).Magnitude
	end

	-- one flight: returns a result table
	local DT = 1 / 240
	local function fly(c: any, a: any, b: any, technique: string): any
		local start, dir
		local v = Vector3.zero
		if technique == "A" then
			start, dir = edgePoint(a, b, 9)
		else
			-- B: run up from the far side of a (9 in from its edge) toward b, FLY pressed 8 before the near edge
			local near
			near, dir = edgePoint(a, b, 0)
			local c0 = Vector3.new(a.top.X, a.top.Y, a.top.Z)
			local far = c0
			for s = 0, 2000, 0.5 do
				local q = c0 - dir * s
				if not inside(a, q, 9) then
					break
				end
				far = q
			end
			local run = (Vector3.new(near.X, 0, near.Z) - Vector3.new(far.X, 0, far.Z)).Magnitude - 8
			local speed = math.min(120, math.sqrt(2 * 40 * math.max(run, 0)))
			if technique == "C" then
				-- C (information): the same, but rolling up at an everyday speed instead of full throttle
				speed = math.min(speed, opts.cSpeed or CSPEED)
			end
			start = Vector3.new(near.X - dir.X * 8, a.top.Y, near.Z - dir.Z * 8)
			v = dir * speed
		end
		-- the player: heading at b's centre; climbs (no tilt) until the wheels clear b by 3; then flies there with the
		-- nose tilted forward / back to arrive over b's centre nearly stopped (brake planned at 50 studs/s^2 of the
		-- ~63 a 35 deg tilt gives), tapping FLY to hold that height (off over need + 8, on again under need + 3, no jump
		-- in the air); over the centre and slower than 8 studs/s, FLY off: it drops on.
		local pos = Vector3.new(start.X, a.top.Y + ride, start.Z)
		local vel = Vector3.new(v.X, JUMP, v.Z) -- the press: Arcade.jump
		local v0 = Vector3.new(v.X, 0, v.Z).Magnitude
		local meter, used = 1, 0
		local flying, pitch = true, 0
		local phase = "climb"
		local need = b.top.Y + ride + 3
		local peak = pos.Y
		local t = 0
		local result = nil
		local edgeClear: number? = nil -- wheels over b's top as the car first gets over its edge
		local trace = if opts.trace then {} else nil
		local function note(what: string)
			if trace then
				table.insert(trace, string.format("%s t %.2f pos (%.1f, %+.1f over a, %.1f) vel (%.1f, %.1f, %.1f)", what, t,
					pos.X, pos.Y - ride - a.top.Y, pos.Z, vel.X, vel.Y, vel.Z))
			end
		end
		-- the checkpoint the hop starts from (FlyFloor): the takeoff pad's top
		local floorY = if opts.noFloor then nil else a.top.Y
		-- (v4: the closest the car's centre comes to each of the course's tokens)
		local near = {}
		if c.tokens then
			for i = 1, #c.tokens do
				near[i] = 1e9
			end
		end
		while t < 25 do
			t += DT
			local groundY = groundUnder(c, pos)
			local height = math.max(0, (pos.Y - groundY) - ride)
			if floorY then
				height = math.min(height, math.max(0, pos.Y - ride - floorY))
			end
			local toB = Vector3.new(b.top.X - pos.X, 0, b.top.Z - pos.Z)
			local dist = toB.Magnitude
			local fwd = if dist > 1e-3 then toB.Unit else dir
			local vh = Vector3.new(vel.X, 0, vel.Z)
			local vAlong = vh:Dot(fwd)
			-- control
			local wantPitch = 0
			if phase == "climb" then
				if pos.Y >= need then
					phase = "go"
					note("go")
				elseif vel.Y < 0.5 and t > 0.5 then
					if technique == "A" then
						result = { ok = false, why = string.format("ceiling: stuck at %.1f over the takeoff, needs %.1f", pos.Y - a.top.Y, need - a.top.Y) }
						break
					end
					phase = "go" -- (B: carries on at the height it has)
				end
			end
			-- the tilt (along the heading, the only axis it pushes; the Follow pull turns sideways drift onto the nose):
			-- climbing in technique A it holds the car over the takeoff point (the Follow pull alone drags a climbing car
			-- forward at ~17.6 studs/s^2: AirControl.Follow 1.6 x 0.5 x 22), else it flies to b's centre
			local target = if phase == "climb" and technique == "A" then Vector3.new(start.X, 0, start.Z) else Vector3.new(b.top.X, 0, b.top.Z)
			local toT = target - Vector3.new(pos.X, 0, pos.Z)
			local distT = toT.Magnitude
			local vDesVec = if distT > 1e-3 then toT.Unit * math.min(140, math.sqrt(2 * 50 * math.max(distT - (if phase == "climb" then 0.5 else 2), 0))) else Vector3.zero
			wantPitch = math.clamp((vDesVec:Dot(fwd) - vAlong) * 0.05, -1, 1) * MAXP
			-- let go of FLY once the fall from here lands 6 inside b at no more than 45 studs/s (it brakes on the pad)
			if phase == "go" then
				local h = pos.Y - (b.top.Y + ride)
				if h > 0 then
					local tf = (vel.Y + math.sqrt(vel.Y * vel.Y + 2 * g * h)) / g
					local landAt = pos + vh * tf
					-- (6 in from the edges, less on a narrow deck: the car's centre within 4 of its middle on a 14-wide one)
					local dropIn = math.max(1, math.min(6, b.w / 2 - 3, b.l / 2 - 3))
					-- (A lets go once it has slowed to 45; B and C "release over the target" at whatever speed they have
					-- and brake on the deck: the room to stop is judged at touchdown)
					if inside(b, landAt, dropIn) and (technique ~= "A" or vh.Magnitude <= 45) then
						phase = "drop"
						note("drop")
					end
				end
			end
			-- A holds the height it climbed to (taps FLY: off while still rising over need + 8, on again the moment it
			-- starts to fall: under the ceiling the jets lift only ~0.25 g net, so a fall caught late takes over a second
			-- to stop); without the hover trap (FlyFloor) a held FLY would climb on to 60 over the floor and fall from there
			if technique == "A" and phase == "go" and meter > 0 then
				if pos.Y > need + 8 and vel.Y > 0 then
					flying = false
				elseif vel.Y < 0 or pos.Y < need + 3 then
					flying = true
				end
			end
			if phase == "drop" then
				flying = false
				wantPitch = 0
			end
			if flying and meter <= 0 then
				flying = false
			end
			pitch += math.clamp(wantPitch - pitch, -PRATE * DT, PRATE * DT)
			-- forces (per unit mass), as Arcade.step
			local upY = math.max(math.cos(pitch), 0.3)
			local upC = Vector3.yAxis * math.cos(pitch) + fwd * math.sin(pitch)
			local acc = Vector3.new(0, -g, 0)
			if flying then
				local lift = g * F.Lift / math.max(upY, 0.75)
				local vyy = vel.Y
				if height > F.MaxHeight or pos.Y > top then
					lift = (g - 3 * vyy) / upY
				elseif vyy > F.MaxRise then
					lift = (g - 4 * (vyy - F.MaxRise)) / upY
				else
					lift -= F.Damping * math.max(vyy, 0) / upY
				end
				lift = math.clamp(lift, 0, g * F.Lift * 1.4)
				acc += upC * lift
				if vel.Magnitude > 10 then
					local look = fwd * math.cos(pitch) - Vector3.yAxis * math.sin(pitch)
					local pull = (look * vel.Magnitude - vel) * FOLLOW
					acc += Vector3.new(pull.X, 0, pull.Z) * 0.5
				end
				meter -= DT / meterSecs
				used += DT
			end
			vel += acc * DT
			pos += vel * DT
			peak = math.max(peak, pos.Y)
			if c.tokens then
				for i, tp in c.tokens do
					local d = (pos - tp).Magnitude
					if d < near[i] then
						near[i] = d
					end
				end
			end
			local heading = if vh.Magnitude > 2 then vh else fwd
			local bottom = pos.Y - ride
			-- touching a pad's body from the side or below (any sky pad of the course; not the ground, not a building roof)
			local hit = nil
			for id, pad in c.pads do
				if pad.ground or pad.roof then
					continue
				end
				local T = pad.thick or 3
				-- (the car's centre over the pad and its wheels at most 2 under the top on the way down = this step's touchdown,
				-- not a hit: a car falling at 70 studs/s goes 0.3 past the top in one 1/240 s step)
				local landing = vel.Y <= 0 and bottom > pad.top.Y - 2 and inside(pad, pos, 0)
				if not landing and bottom < pad.top.Y - 0.25 and bottom + CAR_H > pad.top.Y - T and planOverlap(pos, heading, pad) then
					hit = id
					break
				end
			end
			if edgeClear == nil and planOverlap(pos, heading, b) then
				edgeClear = bottom - b.top.Y
			end
			if hit then
				result = { ok = false, why = string.format("hit the side of %s (wheels %.1f under its top)", tostring(hit), (c.pads[hit].top.Y - bottom)) }
				break
			end
			-- touchdown: wheels at a surface
			local floorY = groundUnder(c, pos)
			if vel.Y <= 0 and pos.Y - ride <= floorY then
				local onB = inside(b, pos, 0)
				local lx = b.top:PointToObjectSpace(Vector3.new(pos.X, b.top.Y, pos.Z))
				local edge = math.min(b.w / 2 - math.abs(lx.X), b.l / 2 - math.abs(lx.Z))
				if onB and math.abs(floorY - b.top.Y) < 0.6 then
					result = { ok = edge >= 2, why = if edge >= 2 then "landed" else "landed on the edge", edge = edge }
					-- room to stop: from the touchdown point along the flat velocity to b's edge (the nose's, so less half the
					-- car), less the braking distance
					local vhn = Vector3.new(vel.X, 0, vel.Z)
					local sp = vhn.Magnitude
					if sp > 1 then
						local u = vhn.Unit
						local run = 0
						for s = 0, 400, 0.5 do
							if not inside(b, pos + u * s, 0) then
								break
							end
							run = s
						end
						result.stopRoom = run - CAR_HL - sp * sp / (2 * BRAKE)
					else
						result.stopRoom = math.huge
					end
				else
					result = { ok = false, why = string.format("came down at y %.0f (target top %.0f)", floorY, b.top.Y) }
				end
				result.land = Vector3.new(vel.X, 0, vel.Z).Magnitude
				result.vy = vel.Y
				break
			end
		end
		result = result or { ok = false, why = "timeout" }
		result.used = used
		result.spare = meterSecs - used
		result.peak = peak - a.top.Y
		result.t = t
		result.edgeClear = edgeClear
		result.v0 = v0
		result.trace = trace
		result.near = if c.tokens then near else nil
		if result.ok and result.stopRoom and result.stopRoom < 0 then
			result.ok = false
			result.why = string.format("lands at %.0f studs/s and runs off the far side (%.1f short)", result.land, -result.stopRoom)
		end
		return result
	end

	local function fmt(r: any): string
		local s = if r.ok then "OK" else ("FAIL " .. r.why)
		local clear = if r.edgeClear then string.format("%+.1f", r.edgeClear) else "-"
		local room = if r.stopRoom and r.stopRoom < 1e6 then string.format(", stop room %.0f", r.stopRoom) else ""
		return string.format("%s | FLY %.2f s, %.2f s left | over the edge %s | lands %.1f in%s", s, r.used, r.spare, clear,
			r.edge or 0, room)
	end

	local lines = {}
	local worst = { course = "", hop = "", share = 0 }
	local failsA, failsB = 0, 0
	local ids = {}
	for id in courses do
		table.insert(ids, id)
	end
	table.sort(ids)
	local results = {}
	for _, id in ids do
		if opts.only and not table.find(opts.only, id) then
			continue
		end
		local c = courses[id]
		table.insert(lines, id .. ":")
		for _, h in c.hops do
			local a, b = c.pads[h[1]], c.pads[h[2]]
			if not a or not b then
				table.insert(lines, "  " .. h[1] .. " -> " .. h[2] .. ": MISSING PAD")
				failsA += 1
				continue
			end
			local rise = b.top.Y - a.top.Y
			local gap = gapAlong(a, b)
			local A = fly(c, a, b, "A")
			local B = fly(c, a, b, "B")
			local Cc = fly(c, a, b, "C")
			local share = A.used / meterSecs
			if share > worst.share then
				worst = { course = id, hop = h[1] .. "->" .. h[2], share = share }
			end
			if not A.ok then
				failsA += 1
			end
			if not B.ok then
				failsB += 1
			end
			table.insert(results, { course = id, from = h[1], to = h[2], rise = rise, gap = gap, A = A, B = B, C = Cc })
			table.insert(lines, string.format("  %-7s -> %-7s rise %+5.1f gap %5.1f%s", h[1], h[2], rise, gap,
				if h[3] then "  (" .. h[3] .. ")" else ""))
			table.insert(lines, "      A: " .. fmt(A))
			table.insert(lines, string.format("      B: %s (run-up %.0f studs/s)", fmt(B), B.v0 or 0))
			if opts.withC then
				table.insert(lines, string.format("      C: %s (rolling up at %.0f studs/s)", fmt(Cc), Cc.v0 or 0))
			end
		end
	end
	table.insert(lines, string.format("stock car: FLY %.1f s, g %.0f, lift x%.2f, MaxRise %d, MaxHeight %d, jump %d, ride %.2f, tilt %d deg",
		meterSecs, g, F.Lift, F.MaxRise, F.MaxHeight, JUMP, ride, math.deg(MAXP)))
	table.insert(lines, string.format("worst hop (A): %s %s uses %d%% of the meter; failures: A %d, B %d", worst.course, worst.hop,
		math.floor(worst.share * 100 + 0.5), failsA, failsB))
	if opts.raw then
		return HS:JSONEncode(results)
	end
	return table.concat(lines, "\n")
end
