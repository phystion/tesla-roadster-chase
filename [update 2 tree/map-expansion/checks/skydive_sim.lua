-- map-expansion/checks/skydive_sim.lua (contract V, 2026-11-22): CLOUD NINE's skydive rules on a fake world. The real
-- Shared/SkydiveConfig, Shared/Skydive and Services/SkydiveService from stage_skydive\src\ (as staged), every other service,
-- the players, their characters and cars, the remotes, the clocks and the world's surfaces faked. Nothing in the place is
-- read or written: it runs in edit mode in any Studio (or offline in a plain Luau with Roblox's datatypes).
--   In Studio (the relay on 58761 serves the project root):
--     local HS = game:GetService("HttpService")
--     local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/"
--     local sim = loadstring(HS:GetAsync(BASE .. "checks/skydive_sim.lua", true))()
--     return sim({
--       read = function(rel) return HS:GetAsync(BASE .. "stage_skydive/" .. rel, true) end,
--       compile = function(src, name, env) local f = assert(loadstring(src, "=" .. name)); setfenv(f, env); return f end,
--       globals = getfenv(), Vector3 = Vector3, CFrame = CFrame, Color3 = Color3,
--       -- (contract W, SKYDIVE chase-hole 2026-11-22) both or neither: with them SkydiveService comes from stage_skydive_chase\
--       -- (A-F run on it too) and section G runs the staged ChaseService on today's src\Shared ChaseConfig / Config / SafeZone
--       fix = function(rel) return HS:GetAsync(BASE .. "stage_skydive_chase/" .. rel, true) end,
--       src = function(rel) return HS:GetAsync("http://127.0.0.1:58761/src/" .. rel, true) end,
--     })
-- Returns (the report, the number of failed checks). What it checks (the contract's list):
--   A  the data: rings, zones, the islet, the quest's need
--   B  the flight's numbers are frame-rate independent: 30 / 60 / 120 steps a second give the same path within a stud
--      (free fall, steering, the canopy opened by JUMP and by itself, turns, the brake)
--   C  every ring reachable from the jump zone by a player who steers perfectly (an autopilot from launches of 90 .. 180
--      studs/s, bailing 0.1 .. 0.5 s off the runway), the islet always reached, the quest's need always met
--   D  the islet still reachable after missing every ring (the same way flown 70 studs outside every ring; the canopy
--      opened at once)
--   E  every ring 120+ clear of the road's deck, the rock, the cables' zone (rings 3-10; 1-2 reported), the bend, the
--      spur, the pier and each other; no ring in the way between two others
--   F  the service: buying (not enough cash, twice, the save), the bail-out refused everywhere it must be and taken where it
--      may, a whole dive judged (rings counted, the islet landing scored, the car placed), the sea and the ground put back,
--      the judge (hovering, teleporting, out of the area, the clock, a claimed landing on nothing), a second player
--      unaffected, a disconnect and a death mid-dive leaving no car or state behind
--   G  (contract W, only with host.fix and host.src) the police chase hole: the real ChaseService (staged) beside the real
--      SkydiveService (staged): POLICE pressed mid-fall / mid-glide / in the put-back refused, the mode unchanged, Heat 0;
--      startChase (the quest / Admin Abuse road) refused mid-dive; a pick made just before the bail waits for the dive's end;
--      a chase possible again right after each end (islet, sea, stuck); no bail in a chase; a non-diver's pick as before;
--      the safety net (Heat forced > 0 mid-dive: ended with no pay and no fine, placed as today; the chase module throwing:
--      the put-back and the islet car still happen)
return function(host: any): (string, number)
	local V3, CF = host.Vector3, host.CFrame
	local G = host.globals or _G
	local lines, pass, fails = {}, 0, 0
	local function check(name: string, ok: any, info: any?)
		if ok then
			pass += 1
		else
			fails += 1
		end
		table.insert(lines, (if ok then "ok   " else "FAIL ") .. name .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end
	local function note(s: string)
		table.insert(lines, "     " .. s)
	end
	local function flat(v: Vector3): Vector3
		return V3.new(v.X, 0, v.Z)
	end

	------------------------------------------------------------------------------------------------------------------
	-- clocks, tasks, signals
	------------------------------------------------------------------------------------------------------------------
	local T = { now = 1000 }
	local queue = {}
	local fakeOs = setmetatable({ clock = function() return T.now end, time = function() return math.floor(T.now) end }, { __index = os })
	local fakeTask = {
		delay = function(s: number, fn: any, ...: any)
			table.insert(queue, { at = T.now + s, fn = fn, args = table.pack(...) })
		end,
		spawn = function(fn: any, ...: any)
			fn(...)
		end,
		defer = function(fn: any, ...: any)
			fn(...)
		end,
		wait = function() end,
	}
	local function runDue()
		local again = true
		while again do
			again = false
			table.sort(queue, function(a, b) return a.at < b.at end)
			for i, q in queue do
				if q.at <= T.now + 1e-9 then
					table.remove(queue, i)
					q.fn(table.unpack(q.args, 1, q.args.n))
					again = true
					break
				end
			end
		end
	end
	local function advance(dt: number)
		T.now += dt
		runDue()
	end
	local function signal()
		local s = { fns = {} }
		function s:Connect(fn)
			table.insert(self.fns, fn)
			return { Disconnect = function() end, Connected = true }
		end
		function s:Fire(...)
			for _, fn in self.fns do
				fn(...)
			end
		end
		return s
	end

	------------------------------------------------------------------------------------------------------------------
	-- the shared modules (real), loaded with a fake `script`
	------------------------------------------------------------------------------------------------------------------
	local FakeEnum = {
		RaycastFilterType = { Exclude = "Exclude", Include = "Include" },
		Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete", Slate = "Slate" },
	}
	local FakeRaycastParams = {
		new = function()
			return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false }
		end,
	}
	local shared: { [string]: any } = {}
	local function envFor(scriptObj: any, extra: any?): any
		local env = {
			script = scriptObj, Vector3 = V3, CFrame = CF, Color3 = host.Color3, Enum = FakeEnum, RaycastParams = FakeRaycastParams,
			os = fakeOs, task = fakeTask, warn = function(...) table.insert(lines, "     (warn) " .. table.concat({ ... }, " ")) end,
		}
		for k, v in extra or {} do
			env[k] = v
		end
		return setmetatable(env, { __index = G })
	end
	local loadShared
	local sharedFolder = {
		WaitForChild = function(_, n) return { __shared = n } end,
		FindFirstChild = function(_, n) return { __shared = n } end,
	}
	local fakeNet: any = nil
	local loadSrc -- SKYDIVE chase-hole 2026-11-22: today's src\Shared modules for the real ChaseService (section G)
	local function requireAny(tok: any): any
		if type(tok) == "table" and tok.__src then -- SKYDIVE chase-hole 2026-11-22
			return if tok.__src == "Net" then fakeNet else loadSrc(tok.__src) -- SKYDIVE chase-hole 2026-11-22
		end -- SKYDIVE chase-hole 2026-11-22
		if type(tok) == "table" and tok.__shared then
			if tok.__shared == "Net" then
				return fakeNet
			end
			return loadShared(tok.__shared)
		elseif type(tok) == "table" and tok.__fake then
			return tok.__fake
		end
		error("sim: require of something it doesn't know")
	end
	function loadShared(name: string): any
		if shared[name] then
			return shared[name]
		end
		local src = host.read("src/Shared/" .. name .. ".lua")
		local fn = host.compile(src, name, envFor({ Parent = sharedFolder }, { require = requireAny }))
		shared[name] = fn()
		return shared[name]
	end
	-- SKYDIVE chase-hole 2026-11-22: a second Shared folder whose modules are read from today's src\ (host.src): ChaseConfig,
	-- Config, DriveConfig, SafeZone for the real ChaseService; FindFirstChild finds nothing (CashBoost, Race: ChaseService's
	-- own stand-ins for a check's Shared), AdminAbuse's State has no WaitForChild (its x1 stand-in)
	local srcShared: { [string]: any } = {}
	local srcFolder: any = {
		WaitForChild = function(_, n) return { __src = n } end,
		FindFirstChild = function(_, _n) return nil end,
	}
	function loadSrc(name: string): any
		if srcShared[name] == nil then
			local src = host.src("Shared/" .. name .. ".lua")
			local extra: { [string]: any } = { require = requireAny }
			for k, v in host.types or {} do -- (offline: Roblox datatypes these modules use that the sim doesn't, e.g. Vector2)
				extra[k] = v
			end
			local fn = host.compile(src, name, envFor({ Parent = srcFolder }, extra))
			srcShared[name] = fn()
		end
		return srcShared[name]
	end
	local K = loadShared("SkydiveConfig")
	local S = loadShared("Skydive")
	local rings = S.rings()

	------------------------------------------------------------------------------------------------------------------
	-- A. the data
	------------------------------------------------------------------------------------------------------------------
	check("A ten rings, the quest needs 6 of them", #rings == 10 and K.Mission.Need == 6, #rings)
	local allIn = true
	for i, r in rings do
		if not S.inArea(r.pos) then
			allIn = false
			note("ring " .. i .. " outside the dive area")
		end
	end
	check("A every ring inside the dive area", allIn)
	local isl = V3.new(K.Land.Islet.x, K.Land.Islet.top + 3, K.Land.Islet.z)
	check("A the islet inside the dive area", S.inArea(isl))
	check("A the jump zone starts at the runway's end and spans its height", K.JumpZone.min.Z >= K.World.Runway.z1 - 30 and K.JumpZone.min.Y < K.World.Street
		and K.JumpZone.max.Y > K.World.Street + 60, K.JumpZone.min)
	check("A the islet's car spot on the islet, off the target", S.bullDist(S.carGround("islet").Position) <= K.Land.Islet.r - 10 and S.bullDist(S.carGround("islet").Position) > 38 + 6,
		S.bullDist(S.carGround("islet").Position))
	check("A the islet's car faces the spur road (west)", S.carGround("islet").LookVector:Dot(V3.new(-1, 0, 0)) > 0.99)
	check("A the runway's car faces the jump (south)", S.carGround("runway").LookVector:Dot(V3.new(0, 0, 1)) > 0.99)
	check("A the runway's car spot is on the runway", math.abs(K.Car.Runway.x - K.World.Runway.x) <= K.World.Runway.half and K.Car.Runway.z > K.World.Runway.z0 + 12
		and K.Car.Runway.z < K.World.Runway.z1 - 100)

	------------------------------------------------------------------------------------------------------------------
	-- the autopilot (a player who steers perfectly): free fall timed onto each ring's height, the canopy pursuing the next
	-- ring and braking off what height it has spare, then onto the bull's-eye
	------------------------------------------------------------------------------------------------------------------
	local function raw(x: number): number
		local dead = K.Canopy.Dead
		if math.abs(x) < 1e-6 then
			return 0
		end
		return math.sign(x) * (dead + math.min(1, math.abs(x)) * (1 - dead))
	end
	local function autopilot(d: any, aim: Vector3?, aimY: number?, final: boolean): (any, boolean)
		local input = {}
		local here = flat(d.p)
		local a = aim or V3.new(K.Land.Islet.x, 0, K.Land.Islet.z)
		local ay = aimY or (K.Land.Islet.top + 3)
		local D = (flat(a) - here).Magnitude
		local giveUp = false
		if d.phase == "fall" then
			local F = K.Fall
			local dy = d.p.Y - ay
			local lo, hi = 0.01, 30
			for _ = 1, 50 do
				local m = (lo + hi) / 2
				local fallen = F.Down * m + (-d.v.Y - F.Down) * F.TauV * (1 - math.exp(-m / F.TauV))
				if fallen < dy then
					lo = m
				else
					hi = m
				end
			end
			local tau = (lo + hi) / 2
			local coastDisp = d.coast * (F.TauCoast * (1 - math.exp(-tau / F.TauCoast)))
			local es = F.TauSteer * (1 - math.exp(-tau / F.TauSteer))
			local st = (flat(a) - here - coastDisp - d.steer * es) / math.max(0.05, tau - es)
			local mv = st / F.Across
			if mv.Magnitude > 1 and (st.Magnitude - F.Across) * math.max(0.05, tau - es) > K.Rings.Radius * 0.8 and not final then
				giveUp = true
			end
			if mv.Magnitude > 1 then
				mv = mv.Unit
			end
			input.move = mv
		else
			local C = K.Canopy
			local dir = if D > 1e-3 then (flat(a) - here).Unit else d.heading
			local h = d.p.Y - ay
			local ratio = D / math.max(0.5, h)
			local b = 0
			if ratio < C.Forward / C.Down and (final or D > 40) then
				b = math.clamp((C.Forward - ratio * C.Down) / ((C.Forward - C.BrakeForward) + ratio * (C.BrakeDown - C.Down)), 0, 1)
			end
			local ang = S.signedAngle(d.heading, dir)
			if math.abs(ang) > math.rad(60) then
				b = 0
			end
			input.turn = raw(math.clamp(ang / math.rad(20), -1, 1))
			input.brake = raw(b)
		end
		return input, giveUp
	end
	-- a whole flight: opts { pos, vel, dt, aims? (points to fly at instead of the rings), openAfter (0 = open at once),
	-- onStep(d, t)? }; -> { landed, count, got, p, t, bull }
	local function fly(opts: any): any
		local d = S.newDive(opts.pos, opts.vel, V3.new(0, 0, 1))
		local dt = opts.dt or 1 / 60
		local got, count, target = {}, 0, 1
		local openAfter = if opts.openAfter == nil then 2 else opts.openAfter
		if openAfter == 0 then
			S.open(d)
		end
		local t = 0
		local landed = nil
		local aims = opts.aims
		while t < 200 do
			local p0 = d.p
			local aim, aimY = nil, nil
			if aims then
				if aims[target] then
					aim, aimY = aims[target], aims[target].Y
				end
			elseif rings[target] then
				aim, aimY = rings[target].pos, rings[target].pos.Y
			end
			local input, giveUp = autopilot(d, aim, aimY, aim == nil)
			if giveUp then
				target += 1
				if target > openAfter then
					S.open(d)
				end
			end
			S.step(d, input, dt)
			t += dt
			for _, i in S.crossed(p0, d.p, got) do
				got[i] = true
				count += 1
			end
			if opts.onStep then
				opts.onStep(d, t)
			end
			if aims then
				local a = aims[target]
				if a and ((flat(d.p) - flat(a)).Magnitude < 25 or d.p.Y < a.Y - 30) then
					target += 1
				end
			else
				while rings[target] and got[target] do
					target += 1
				end
				if rings[target] and d.p.Y < rings[target].pos.Y - 30 then
					target += 1
				end
			end
			if d.phase == "fall" and openAfter > 0 and target > openAfter then
				S.open(d)
			end
			if d.p.Y <= K.Land.Islet.top + 3 then
				landed = if S.bullDist(d.p) <= K.Land.Islet.r then "islet" else "sea"
				break
			end
		end
		return { landed = landed, count = count, got = got, p = d.p, t = t, bull = S.bullDist(d.p), d = d }
	end
	-- the car off the runway's end at `speed` (due south), its centre 2.2 over the deck, gravity 196.2; out `delay` s later
	local function launch(speed: number, delay: number): (Vector3, Vector3)
		local g = 196.2
		return V3.new(2000, 420.4 + 2.2 - 0.5 * g * delay * delay + 1.5, 5400 + speed * delay), V3.new(0, -g * delay, speed)
	end

	------------------------------------------------------------------------------------------------------------------
	-- B. frame-rate independence
	------------------------------------------------------------------------------------------------------------------
	local function scripted(hz: number, autoOpen: boolean): { Vector3 }
		local pos, vel = launch(130, 0.2)
		local d = S.newDive(pos, vel, V3.new(0, 0, 1))
		local dt = 1 / hz
		local per = hz / 30 -- steps per 1/30 s
		local out = { d.p }
		local step = 0
		local t = 0
		while t < 75 and d.p.Y > 1 do
			-- the controls change only on 1/30 s marks (the same at every rate)
			local k = math.floor(step / per + 1e-9) -- 1/30 s ticks since the start
			local tt = k / 30
			local input: any = {}
			if tt < 1.0 then
				input.move = V3.new(0.6, 0, 0.5)
			elseif tt < 2.0 then
				input.move = V3.new(-0.8, 0, 0.2)
			else
				input.move = V3.new(0.3, 0, -0.9)
			end
			if not autoOpen and d.phase == "fall" and math.abs(tt - 2.5) < 1e-9 and step % per == 0 then
				S.open(d)
			end
			if tt >= 4 and tt < 9 then
				input.turn = 0.7
			elseif tt >= 9 and tt < 14 then
				input.turn = -1
				input.brake = 0.6
			elseif tt >= 14 and tt < 20 then
				input.turn = 0.35
			elseif tt >= 20 then
				input.brake = 1
			end
			S.step(d, input, dt)
			step += 1
			t += dt
			if step % per == 0 then
				table.insert(out, d.p)
			end
		end
		return out
	end
	for _, autoOpen in { false, true } do
		local a, b, c = scripted(30, autoOpen), scripted(60, autoOpen), scripted(120, autoOpen)
		local n = math.min(#a, #b, #c)
		local worst = 0
		for i = 1, n do
			worst = math.max(worst, (a[i] - c[i]).Magnitude, (b[i] - c[i]).Magnitude)
		end
		check(("B 30 / 60 / 120 Hz give the same path within a stud (%s)"):format(if autoOpen then "the canopy opening by itself at y 90" else "the canopy opened by JUMP"),
			worst <= 1 and n > 300, ("worst %.4f studs over %d marks, %.0f s"):format(worst, n, n / 30))
	end
	do
		-- the free fall's numbers: from rest it settles at 55 down, steering at full stick gives 40 across
		local d = S.newDive(V3.new(2000, 2000, 5800), V3.new(0, 0, 0), V3.new(0, 0, 1))
		for _ = 1, 600 do
			S.step(d, { move = V3.new(1, 0, 0) }, 1 / 60)
		end
		check("B free fall settles at Fall.Down down and Fall.Across across", d.phase == "fall" and math.abs(d.v.Y + K.Fall.Down) < 0.05 and math.abs(d.v.X - K.Fall.Across) < 0.05,
			("v (%.2f, %.2f, %.2f), phase %s"):format(d.v.X, d.v.Y, d.v.Z, d.phase))
		local e = S.newDive(V3.new(2000, 2000, 5800), V3.new(0, -55, 0), V3.new(0, 0, 1))
		S.open(e)
		for _ = 1, 600 do
			S.step(e, {}, 1 / 60)
		end
		check("B the canopy settles at Canopy.Forward along and Canopy.Down down", math.abs(flat(e.v).Magnitude - K.Canopy.Forward) < 0.05 and math.abs(e.v.Y + K.Canopy.Down) < 0.05,
			("v (%.2f, %.2f, %.2f)"):format(e.v.X, e.v.Y, e.v.Z))
		local f = S.newDive(V3.new(2000, 150, 5800), V3.new(0, -55, 0), V3.new(0, 0, 1))
		for _ = 1, 200 do
			S.step(f, {}, 1 / 60)
		end
		check("B the canopy opens by itself at AutoOpenY", f.phase == "canopy" and f.openAt ~= nil, f.phase)
	end

	------------------------------------------------------------------------------------------------------------------
	-- C. every ring reachable; the islet always
	------------------------------------------------------------------------------------------------------------------
	local everGot, allIslet, allNeed, perfect = {}, true, true, 0
	local worstBull = 0
	for _, sp in { 90, 110, 120, 140, 180 } do
		for _, dl in { 0.1, 0.2, 0.3, 0.5 } do
			local pos, vel = launch(sp, dl)
			local r = fly({ pos = pos, vel = vel })
			for i in r.got do
				everGot[i] = true
			end
			if r.landed ~= "islet" then
				allIslet = false
				note(("launch %d, out %.1f s: came down in the %s at (%.0f, %.0f)"):format(sp, dl, tostring(r.landed), r.p.X, r.p.Z))
			end
			if r.count < K.Mission.Need then
				allNeed = false
				note(("launch %d, out %.1f s: only %d rings"):format(sp, dl, r.count))
			end
			if r.count == #rings then
				perfect += 1
			end
			worstBull = math.max(worstBull, r.bull)
			note(("launch %3d studs/s, out %.1f s off the runway: %s, %2d rings, %.1f s, %.0f studs from the bull's-eye"):format(sp, dl, tostring(r.landed), r.count, r.t, r.bull))
		end
	end
	local every = true
	for i = 1, #rings do
		if not everGot[i] then
			every = false
			note("ring " .. i .. " never passed")
		end
	end
	check("C every ring passed by a perfect flyer", every)
	check("C all ten in one dive from a stock-speed launch", perfect > 0, perfect .. " of 20 launches")
	check("C every launch reaches the islet", allIslet)
	check("C every launch passes the quest's need", allNeed)

	------------------------------------------------------------------------------------------------------------------
	-- D. the islet after missing every ring
	------------------------------------------------------------------------------------------------------------------
	do
		local aims = {}
		local c = flat(K.World.Centre)
		for i = 3, #rings do
			local r = rings[i].pos
			local out = (flat(r) - c).Unit
			table.insert(aims, V3.new(r.X + out.X * 70, r.Y, r.Z + out.Z * 70))
		end
		for _, opened in { 0, 2 } do
			local pos, vel = launch(120, 0.2)
			local f = fly({ pos = pos, vel = vel, aims = aims, openAfter = opened })
			check(("D every ring missed (70 outside each%s): the islet still reached"):format(if opened == 0 then ", the canopy opened at once" else ", a free fall first"),
				f.landed == "islet" and f.count == 0, ("%s, %d rings, %.0f from the bull's-eye"):format(tostring(f.landed), f.count, f.bull))
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- E. clearances
	------------------------------------------------------------------------------------------------------------------
	local W = K.World
	local function boxDist(p: Vector3, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): number
		local dx = math.max(x0 - p.X, 0, p.X - x1)
		local dy = math.max(y0 - p.Y, 0, p.Y - y1)
		local dz = math.max(z0 - p.Z, 0, p.Z - z1)
		return math.sqrt(dx * dx + dy * dy + dz * dz)
	end
	local function deckDist(p: Vector3): number
		local best = math.huge
		for b = 0, 359.5, 0.5 do
			local y = S.turnHeight(b)
			for r = W.Turn.R - W.Turn.half, W.Turn.R + W.Turn.half, 6 do
				local rb = math.rad(b)
				local q = V3.new(W.Centre.X + r * math.sin(rb), y, W.Centre.Z - r * math.cos(rb))
				best = math.min(best, (q - p).Magnitude)
			end
		end
		return best
	end
	local function rockDist(p: Vector3): number
		local best = math.huge
		for a = 0, 359, 1 do
			local ra = math.rad(a)
			local q = V3.new(W.Centre.X + W.Rock.a * math.sin(ra), 0, W.Centre.Z - W.Rock.b * math.cos(ra))
			local y = math.clamp(p.Y, W.Rock.tip, W.Rock.top)
			best = math.min(best, (V3.new(q.X, y, q.Z) - p).Magnitude)
		end
		return best
	end
	local minAll = math.huge
	local okDeck, okRock, okBend, okSpur, okPier, okZone = true, true, true, true, true, true
	for i, r in rings do
		local p = r.pos
		local _, rad = S.polar(p)
		local dd, dr = deckDist(p), rockDist(p)
		local zone = math.sqrt(math.max(0, rad - W.Cables.r) ^ 2 + math.max(0, p.Y - W.Cables.top) ^ 2)
		local bend = boxDist(p, W.Bend.x0, W.Bend.x1, -10, W.Bend.y1, W.Bend.z0, W.Bend.z1)
		local spur = boxDist(p, W.Spur.x0, W.Spur.x1, -10, W.Spur.y1, W.Spur.z0, W.Spur.z1)
		local pier = boxDist(p, W.Pier.x0, W.Pier.x1, -10, W.Pier.y1, W.Pier.z0, W.Pier.z1)
		okDeck = okDeck and dd >= 120
		okRock = okRock and dr >= 120
		okBend = okBend and bend >= 120
		okSpur = okSpur and spur >= 120
		okPier = okPier and pier >= 120
		if i >= 3 then
			okZone = okZone and zone >= 120
		end
		note(("ring %2d (%4.0f, %3.0f, %4.0f): deck %4.0f, rock %4.0f, cables' zone %4.0f, bend %4.0f, spur %4.0f, pier %4.0f"):format(i, p.X, p.Y, p.Z, dd, dr, zone, bend, spur, pier))
		for j, o in rings do
			if j ~= i then
				minAll = math.min(minAll, (o.pos - p).Magnitude)
			end
		end
	end
	check("E every ring 120+ from the road's deck", okDeck)
	check("E every ring 120+ from the rock", okRock)
	check("E rings 3-10 120+ from the cables' zone (r < 800 under y 400)", okZone)
	check("E every ring 120+ from the bend, the spur and the pier", okBend and okSpur and okPier)
	check("E every ring 120+ from every other", minAll >= 120, ("closest two %.0f"):format(minAll))
	local inWay = 0
	for i = 1, #rings - 1 do
		local a, b = rings[i].pos, rings[i + 1].pos
		for j, o in rings do
			if j ~= i and j ~= i + 1 then
				local ab = b - a
				local tt = math.clamp((o.pos - a):Dot(ab) / ab:Dot(ab), 0, 1)
				if (a + ab * tt - o.pos).Magnitude < K.Rings.Radius + 40 then
					inWay += 1
					note(("ring %d stands in the way from %d to %d"):format(j, i, i + 1))
				end
			end
		end
	end
	check("E no ring in the way from one ring to the next", inWay == 0)
	check("E the last ring over the islet", S.bullDist(rings[#rings].pos) <= K.Land.Islet.r, S.bullDist(rings[#rings].pos))

	------------------------------------------------------------------------------------------------------------------
	-- F. the service on a fake world
	------------------------------------------------------------------------------------------------------------------
	-- the world's surfaces under a straight-down ray: the city's slab and the runway (420.4), the road's turn, the spur
	-- and the pier (0.4), the islet's sand (0.4), the sea (-3, water)
	local function surfaceUnder(x: number, z: number): (number?, string)
		local best, mat = nil, "Concrete"
		local function top(y: number, m: string)
			if not best or y > best then
				best, mat = y, m
			end
		end
		local dx, dz = x - W.Centre.X, z - W.Centre.Z
		if (dx / W.Rock.a) ^ 2 + (dz / W.Rock.b) ^ 2 <= 1 then
			top(420.4, "Concrete")
		end
		if math.abs(x - W.Runway.x) <= W.Runway.half and z >= W.Runway.z0 and z <= W.Runway.z1 then
			top(420.4, "Concrete")
		end
		local bearing, rad = S.polar(V3.new(x, 0, z))
		if rad >= W.Turn.R - W.Turn.half and rad <= W.Turn.R + W.Turn.half then
			top(S.turnHeight(bearing), "Concrete")
		end
		if x >= W.Spur.x0 and x <= W.Spur.x1 and z >= W.Spur.z0 and z <= W.Spur.z1 then
			top(0.4, "Concrete")
		end
		if x >= W.Pier.x0 and x <= W.Pier.x1 and z >= W.Pier.z0 and z <= W.Pier.z1 then
			top(0.4, "Concrete")
		end
		if S.bullDist(V3.new(x, 0, z)) <= K.Land.Islet.r then
			top(K.Land.Islet.top, "Sand")
		end
		return best, mat
	end
	local fakeWorkspace: any = {}
	function fakeWorkspace:FindFirstChild(_n)
		return nil
	end
	function fakeWorkspace:GetServerTimeNow()
		return T.now
	end
	function fakeWorkspace:Raycast(origin: Vector3, dir: Vector3, params: any)
		if math.abs(dir.X) > 1e-6 or math.abs(dir.Z) > 1e-6 or dir.Y >= 0 then
			return nil
		end
		local y0, y1 = origin.Y, origin.Y + dir.Y
		local s, mat = surfaceUnder(origin.X, origin.Z)
		local hitY, hitMat = nil, nil
		if s and s <= y0 and s >= y1 then
			hitY, hitMat = s, mat
		end
		local sea = W.SeaY
		if not (params and params.IgnoreWater) and sea <= y0 and sea >= y1 and (not hitY or sea > hitY) then
			hitY, hitMat = sea, "Water"
		end
		if not hitY then
			return nil
		end
		return { Position = V3.new(origin.X, hitY, origin.Z), Material = FakeEnum.Material[hitMat], Instance = { Name = hitMat } }
	end

	local function newWorld(opts: any?): any -- SKYDIVE chase-hole 2026-11-22: opts.realChase = the staged ChaseService (section G)
		local Wd: any = { players = {}, net = {}, cars = {}, mission = {}, spawns = {}, seats = {}, notices = {}, sanitizers = {} }
		Wd.paid, Wd.fines = {}, {} -- SKYDIVE chase-hole 2026-11-22
		T.now = 1000
		table.clear(queue)
		-- Players
		local PlayersFake: any = { PlayerRemoving = signal(), PlayerAdded = signal() }
		function PlayersFake:GetPlayers()
			local out = {}
			for _, p in Wd.players do
				table.insert(out, p)
			end
			return out
		end
		Wd.Players = PlayersFake
		-- Net
		fakeNet = {
			handlers = {},
			on = function(name, fn) fakeNet.handlers[name] = fn end,
			handle = function(name, fn) fakeNet.handlers[name] = fn end,
			fire = function(player, name, ...) table.insert(Wd.net, { player = player, name = name, args = table.pack(...) }) end,
		}
		Wd.netFake = fakeNet
		-- services
		local DS: any = { profiles = {} }
		function DS:get(p)
			return self.profiles[p]
		end
		function DS:spendCash(p, n)
			local pr = self.profiles[p]
			if not pr or pr.cash < n then
				return false
			end
			pr.cash -= n
			return true
		end
		function DS:addSanitizer(fn, owner)
			table.insert(Wd.sanitizers, { fn = fn, owner = owner })
		end
		function DS:push() end
		function DS:addCash(p, n, why) -- SKYDIVE chase-hole 2026-11-22: (ChaseService pays through these; SkydiveService never calls them)
			table.insert(Wd.paid, { player = p, n = n, why = why })
			self.profiles[p].cash += n
		end
		function DS:fine(p, n)
			table.insert(Wd.fines, { player = p, n = n })
			return 0
		end
		local function newCar(player: any, pos: Vector3, look: Vector3): any
			local ch: any = { Position = pos, AssemblyLinearVelocity = V3.new(0, 0, 0), CFrame = CF.lookAt(pos, pos + look), Name = "Chassis" }
			local seat: any = { Name = "PassengerSeat", Occupant = nil }
			function seat:IsA(c)
				return c == "Seat"
			end
			local car: any = { Name = "Roadster_" .. player.UserId, PrimaryPart = ch, Parent = "Cars", attrs = { Owner = player.UserId, Paint = "Red" }, seat = seat }
			function car:GetAttribute(k)
				return self.attrs[k]
			end
			function car:SetAttribute(k, v)
				self.attrs[k] = v
			end
			function car:FindFirstChild(n)
				return if n == "PassengerSeat" then self.seat else nil
			end
			return car
		end
		Wd.newCar = newCar
		local VS: any = {}
		function VS:getCar(p)
			return Wd.cars[p]
		end
		function VS:spawn(p, ground)
			local car = newCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
			Wd.cars[p] = car
			table.insert(Wd.spawns, { player = p, cf = ground })
			return car
		end
		function VS:despawn(p)
			local c = Wd.cars[p]
			if c then
				c.Parent = nil
			end
			Wd.cars[p] = nil
		end
		local CS: any = {}
		function CS:isDriving(p)
			local c = Wd.cars[p]
			return p._seat == "DriverSeat" and c ~= nil and c.Parent ~= nil
		end
		function CS:unseat(p, _at, noPlace)
			p._seat = nil
			p._unseatNoPlace = noPlace == true
		end
		function CS:root(p)
			local c = p.Character
			return if c and c.hum.Health > 0 then c.root else nil
		end
		function CS:seat(p, car, name)
			p._seat = name
			if p.Character then
				p.Character.root.Position = car.PrimaryPart.Position
				p.Character.root.AssemblyLinearVelocity = V3.new(0, 0, 0)
			end
			table.insert(Wd.seats, { player = p, car = car, name = name })
			return true
		end
		function CS:placeBeside() end
		function CS:bodyOf(p) -- SKYDIVE chase-hole 2026-11-22: (the real ChaseService's "where the player is": the car seated, else the root)
			local c = Wd.cars[p]
			if p._seat == "DriverSeat" and c and c.Parent then
				return c.PrimaryPart
			end
			return self:root(p)
		end
		function CS:rideOf(p)
			return if p._seat then { car = Wd.cars[p] } else nil
		end
		local Chase: any = {}
		function Chase:isChased(p)
			return p._chased == true
		end
		local AS: any = {}
		function AS:isArresting(p)
			return p._arresting == true
		end
		function AS:airGap() -- SKYDIVE chase-hole 2026-11-22
			return 0
		end
		function AS:begin() end
		local PS: any = {} -- SKYDIVE chase-hole 2026-11-22: no cop ever near (nothing seen, nothing caught)
		function PS:observe()
			return false, math.huge, math.huge
		end
		function PS:isStuntAt()
			return false
		end
		function PS:release() end
		local MS: any = {
			skydiveEvent = function(p, kind, data) table.insert(Wd.mission, { player = p, kind = kind, data = data }) end,
		}
		local Notices = { tell = function(p, key) table.insert(Wd.notices, { player = p, key = key }) end }
		local fakes = { DataService = DS, VehicleService = VS, CharacterService = CS, ChaseService = Chase, ArrestService = AS, MissionService = MS }
		fakes.PoliceService = PS -- SKYDIVE chase-hole 2026-11-22
		Wd.DS, Wd.VS, Wd.CS, Wd.MS = DS, VS, CS, MS
		local lib = { FindFirstChild = function(_, n) return if n == "Notices" then { __fake = Notices } else nil end }
		lib.Notices = { __fake = Notices } -- SKYDIVE chase-hole 2026-11-22: (ChaseService indexes script.Parent.Parent.Lib.Notices)
		local servicesFolder = {
			FindFirstChild = function(_, n) return if fakes[n] then { __fake = fakes[n] } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then lib else nil end, Lib = lib }, -- SKYDIVE chase-hole 2026-11-22: + Lib
		}
		local RunServiceFake = { Heartbeat = signal() }
		local RS = { WaitForChild = function(_, n) return if n == "Shared" then sharedFolder else nil end }
		if opts and opts.realChase then -- SKYDIVE chase-hole 2026-11-22: the staged ChaseService, its own Heartbeat (Wd.chaseTick)
			local chaseRun = { Heartbeat = signal(), IsStudio = function() return false end }
			local chaseGame = {
				GetService = function(_, n)
					if n == "Players" then
						return PlayersFake
					elseif n == "RunService" then
						return chaseRun
					elseif n == "ReplicatedStorage" then
						return { WaitForChild = function(_, m) return if m == "Shared" then srcFolder else nil end }
					end
					error("sim: no fake service " .. tostring(n))
				end,
			}
			local csrc = host.fix("src/Server/Services/ChaseService.lua")
			local cfn = host.compile(csrc, "ChaseService", envFor({ Parent = servicesFolder }, { require = requireAny, game = chaseGame, workspace = fakeWorkspace }))
			local RealChase = cfn()
			RealChase:Init()
			RealChase:Start()
			fakes.ChaseService = RealChase
			Wd.Chase = RealChase
			function Wd.chaseTick(seconds: number)
				for _ = 1, math.floor(seconds / 0.1 + 0.5) do
					advance(0.1)
					chaseRun.Heartbeat:Fire(0.1)
				end
			end
		end
		local gameFake = {
			GetService = function(_, n)
				if n == "Players" then
					return PlayersFake
				elseif n == "RunService" then
					return RunServiceFake
				elseif n == "ReplicatedStorage" then
					return RS
				end
				error("sim: no fake service " .. tostring(n))
			end,
		}
		local src = (if host.fix and host.src then host.fix else host.read)("src/Server/Services/SkydiveService.lua") -- SKYDIVE chase-hole 2026-11-22: the staged fix when given
		local fn = host.compile(src, "SkydiveService", envFor({ Parent = servicesFolder }, { require = requireAny, game = gameFake, workspace = fakeWorkspace }))
		local SD = fn()
		SD:Init()
		SD:Start()
		Wd.SD = SD
		-- players
		function Wd.player(id: number, cash: number?, chute: boolean?): any
			local p: any = { Name = "P" .. id, UserId = id, attrs = {}, Parent = PlayersFake, CharacterRemoving = signal() }
			function p:GetAttribute(k)
				return self.attrs[k]
			end
			function p:SetAttribute(k, v)
				self.attrs[k] = v
			end
			local root: any = { Name = "HumanoidRootPart", Position = V3.new(0, 0, 0), AssemblyLinearVelocity = V3.new(0, 0, 0) }
			function root:IsA(c)
				return c == "BasePart"
			end
			local hum = { Health = 100 }
			local char: any = { root = root, hum = hum }
			function char:FindFirstChild(n)
				return if n == "HumanoidRootPart" then root else nil
			end
			function char:FindFirstChildOfClass(c)
				return if c == "Humanoid" then hum else nil
			end
			function char:PivotTo(cf)
				root.Position = cf.Position
			end
			p.Character = char
			table.insert(Wd.players, p)
			DS.profiles[p] = { cash = cash or 0 }
			if chute then
				DS.profiles[p].skydive = { chute = true, dives = 0, best = 0, hint = false }
			end
			PlayersFake.PlayerAdded:Fire(p)
			return p
		end
		-- a car of p's at pos moving at vel, p in its driver's seat
		function Wd.drive(p: any, pos: Vector3, vel: Vector3?): any
			local car = newCar(p, pos, V3.new(0, 0, 1))
			car.PrimaryPart.AssemblyLinearVelocity = vel or V3.new(0, 0, 0)
			Wd.cars[p] = car
			p._seat = "DriverSeat"
			p.Character.root.Position = pos
			return car
		end
		function Wd.fired(p: any, name: string, kind: string?): { any }
			local out = {}
			for _, e in Wd.net do
				if e.player == p and e.name == name and (kind == nil or e.args[1] == kind) then
					table.insert(out, e)
				end
			end
			return out
		end
		function Wd.missionKinds(p: any): string
			local out = {}
			for _, e in Wd.mission do
				if e.player == p then
					table.insert(out, e.kind)
				end
			end
			return table.concat(out, ",")
		end
		return Wd
	end

	-- F1 buying
	do
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 10000)
		local ok, why = SD:buy(p)
		check("F buy with $10,000: refused, nothing taken", not ok and why == "cash" and Wd.DS.profiles[p].cash == 10000 and Wd.DS.profiles[p].skydive.chute == false, why)
		Wd.DS.profiles[p].cash = 30000
		ok, why = SD:buy(p)
		check("F buy with $30,000: bought, $25,000 taken, saved in profile.skydive.chute", ok and Wd.DS.profiles[p].cash == 5000 and Wd.DS.profiles[p].skydive.chute == true, why)
		Wd.DS.profiles[p].cash = 90000
		ok, why = SD:buy(p)
		check("F buy twice: refused as owned, nothing taken", not ok and why == "owned" and Wd.DS.profiles[p].cash == 90000, why)
		check("F owns()", SD:owns(p) == true)
		local san = Wd.sanitizers[1]
		check("F one sanitizer, owner SkydiveService", #Wd.sanitizers == 1 and san.owner == "SkydiveService")
		local prof = {}
		san.fn(prof, { skydive = { chute = true, dives = 3.7, best = 420.9, hint = true, junk = "x" } })
		check("F the save round trip: a stored record comes back clean", prof.skydive.chute == true and prof.skydive.dives == 3 and prof.skydive.best == 420 and prof.skydive.hint == true and prof.skydive.junk == nil)
		local prof2 = {}
		san.fn(prof2, { skydive = "garbage" })
		local prof3 = {}
		san.fn(prof3, {})
		check("F the save: garbage or nothing stored = not owned", prof2.skydive.chute == false and prof3.skydive.chute == false and prof3.skydive.dives == 0)
		local p2 = Wd.player(2, 26000)
		check("F a fresh profile (no skydive field): made on first use", SD:owns(p2) == false and type(Wd.DS.profiles[p2].skydive) == "table")
		local nan = {}
		san.fn(nan, { skydive = { chute = 1, dives = 0 / 0, best = -5 } })
		check("F the save: bad values (chute = 1, NaN, negative) are dropped", nan.skydive.chute == false and nan.skydive.dives == 0 and nan.skydive.best == 0)
	end

	-- F2 the bail-out refused
	local ZONE_POS = V3.new(2000, 412, 5470)
	local ZONE_VEL = V3.new(0, -20, 130)
	do
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, false)
		local function try(label: string, want: string, setup: () -> any, undo: (() -> ())?)
			local car = setup()
			local ok, why = SD:canBail(p, car)
			check("F bail refused: " .. label, not ok and why == want, tostring(why))
			if undo then
				undo()
			end
		end
		try("no parachute", "chute", function() return Wd.drive(p, ZONE_POS, ZONE_VEL) end)
		Wd.DS.profiles[p].skydive = { chute = true, dives = 0, best = 0, hint = false }
		local okNow = SD:canBail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
		check("F bail allowed: parachute, in the zone, in the air, free", okNow == true)
		try("on the runway (before the zone)", "zone", function() return Wd.drive(p, V3.new(2000, 422.6, 5300), ZONE_VEL) end)
		try("west of the zone", "zone", function() return Wd.drive(p, V3.new(1800, 400, 5600), ZONE_VEL) end)
		try("over the zone's top", "zone", function() return Wd.drive(p, V3.new(2000, K.JumpZone.max.Y + 30, 5600), ZONE_VEL) end)
		try("in the zone but on the road's deck under it", "ground", function() return Wd.drive(p, V3.new(2000, 225.5, 5460), ZONE_VEL) end)
		try("a chase (Heat)", "chase", function() p.attrs.Heat = 2; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p.attrs.Heat = nil end)
		try("a chase (ChaseService)", "chase", function() p._chased = true; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p._chased = nil end)
		try("a race", "race", function() p.attrs.RaceState = "Racing"; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p.attrs.RaceState = nil end)
		try("a race lobby", "race", function() p.attrs.RaceState = "Lobby"; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p.attrs.RaceState = nil end)
		try("the tutorial", "tutorial", function() p.attrs.TutorialActive = true; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p.attrs.TutorialActive = nil end)
		try("cuffed", "arrest", function() p.attrs.Cuffed = 1; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p.attrs.Cuffed = nil end)
		try("an arrest under way", "arrest", function() p._arresting = true; return Wd.drive(p, ZONE_POS, ZONE_VEL) end, function() p._arresting = nil end)
		try("someone riding along", "passenger", function()
			local c = Wd.drive(p, ZONE_POS, ZONE_VEL)
			c.seat.Occupant = {}
			return c
		end)
		try("a passenger asking (not the driver)", "car", function()
			local c = Wd.drive(p, ZONE_POS, ZONE_VEL)
			p._seat = "PassengerSeat"
			return c
		end)
		try("another player's car", "car", function()
			local c = Wd.drive(p, ZONE_POS, ZONE_VEL)
			c.attrs.Owner = 999
			return c
		end)
		K.Enabled = false
		try("switched off (SkydiveConfig.Enabled)", "off", function() return Wd.drive(p, ZONE_POS, ZONE_VEL) end)
		K.Enabled = true
		check("F a refused bail changed nothing (no dive, no attribute, no remote)", SD.debug(p) == nil and p.attrs.Skydive == nil and #Wd.fired(p, "Skydive") == 0)
	end

	-- F3 a whole dive judged by the service, onto the islet; a second player unaffected
	local function serviceDive(Wd: any, p: any, opts: any): any
		-- the client: the real flight step at 60 Hz with the autopilot; the server: a judge pass every 0.1 s
		local SD = Wd.SD
		local starts = Wd.fired(p, "Skydive", "start")
		local st = starts[#starts].args[2]
		local d = S.newDive(st.pos, st.vel, st.look)
		if opts.openAfter == 0 then
			S.open(d)
			SD.onRemote(p, "open")
		end
		local dt = 1 / 60
		local got, target = {}, 1
		local acc = 0
		local root = p.Character.root
		local landedClient = false
		for _ = 1, 60 * 140 do
			if not SD:isDiving(p) and not landedClient then
				break
			end
			if not landedClient then
				local aim, aimY = nil, nil
				local list = opts.aims
				if opts.path then
					aim, aimY = opts.path(d)
				elseif list then
					if list[target] then
						aim, aimY = list[target], list[target].Y
					end
				elseif rings[target] then
					aim, aimY = rings[target].pos, rings[target].pos.Y
				end
				local input, giveUp = autopilot(d, aim, aimY, aim == nil)
				if giveUp then
					target += 1
				end
				if opts.hover then
					input = {}
				end
				local wasFall = d.phase == "fall"
				local p0 = d.p
				if opts.hover and T.now - 1000 > 2 then
					d.v = V3.new(0, 0, 0) -- (an exploiting client holding still in the air)
				else
					S.step(d, input, dt)
					if opts.teleport and T.now - 1000 > 2 then
						d.p += V3.new(300 * dt, 0, 0) -- (an exploiting client sliding sideways at 300 studs/s on top of the flight)
					end
				end
				for _, i in S.crossed(p0, d.p, got) do
					got[i] = true
				end
				if list then
					if list[target] and ((flat(d.p) - flat(list[target])).Magnitude < 25 or d.p.Y < list[target].Y - 30) then
						target += 1
					end
				else
					while rings[target] and got[target] do
						target += 1
					end
					if rings[target] and d.p.Y < rings[target].pos.Y - 30 then
						target += 1
					end
				end
				local openAfter = if opts.openAfter == nil then 2 else opts.openAfter
				if d.phase == "fall" and openAfter > 0 and target > openAfter then
					S.open(d)
				end
				if wasFall and d.phase == "canopy" then
					SD.onRemote(p, "open")
				end
				-- touching down: the surface under the feet (the root 3 over them)
				local s, mat = surfaceUnder(d.p.X, d.p.Z)
				local floor = math.max(s or -math.huge, if mat == "Water" or not s then W.SeaY else -math.huge)
				if s == nil then
					floor = W.SeaY
				end
				if d.p.Y <= floor + 3 then
					d.p = V3.new(d.p.X, floor + 3, d.p.Z)
					d.v = V3.new(0, 0, 0)
					landedClient = true
					root.Position = d.p
					SD.onRemote(p, "land")
				end
				root.Position = d.p
				root.AssemblyLinearVelocity = d.v
			end
			advance(dt)
			acc += dt
			if acc >= 0.1 - 1e-9 then
				acc = 0
				SD.tick(T.now)
			end
			if landedClient and not SD:isDiving(p) then
				break
			end
		end
		advance(1)
		SD.tick(T.now)
		return { got = got, d = d }
	end

	do
		local Wd = newWorld()
		local SD = Wd.SD
		local a = Wd.player(1, 0, true)
		local b = Wd.player(2, 0, true)
		local bCar = Wd.drive(b, V3.new(2000, 422.6, 4700), V3.new(0, 0, 40))
		local bAttrs = 0
		for _ in b.attrs do
			bAttrs += 1
		end
		local pos, vel = launch(130, 0.2)
		local car = Wd.drive(a, pos - V3.new(0, 1.5, 0), vel)
		local ok = SD:bail(a, car)
		local st = Wd.fired(a, "Skydive", "start")
		check("F bail: out of the car, the car taken away", ok == true and Wd.cars[a] == nil and car.Parent == nil and a._seat == nil and a._unseatNoPlace == true)
		check("F bail: Skydive = Fall, SkyPaint = the car's paint", a.attrs.Skydive == "Fall" and a.attrs.SkyPaint == "Red")
		check("F bail: the character where the car was, at its speed", (a.Character.root.Position - (pos - V3.new(0, 1.5, 0) + V3.new(0, 1.5, 0))).Magnitude < 1e-3
			and (a.Character.root.AssemblyLinearVelocity - vel).Magnitude < 1e-3)
		check("F bail: Net \"Skydive\" \"start\" with the first-time hint", #st == 1 and st[1].args[2].hint == true and st[1].args[2].total == #rings)
		check("F bail: MissionService told", Wd.missionKinds(a) == "bail", Wd.missionKinds(a))
		check("F bail: a second bail while diving is refused", (SD:canBail(a, Wd.drive(a, pos, vel))) == false)
		Wd.cars[a] = nil
		a._seat = nil
		local res = serviceDive(Wd, a, {})
		local ends = Wd.fired(a, "Skydive", "end")
		local e = ends[#ends] and ends[#ends].args[2]
		local serverRings = #Wd.fired(a, "Skydive", "ring")
		local modelRings = 0
		for _ in res.got do
			modelRings += 1
		end
		check("F the dive ends on the islet", e ~= nil and e.result == "islet", e and e.result)
		check("F the server counted the rings the flight passed", e ~= nil and e.rings == serverRings and math.abs(serverRings - modelRings) <= 1 and serverRings >= K.Mission.Need,
			("server %d, the flight %d"):format(serverRings, modelRings))
		local dist = S.bullDist(res.d.p)
		check("F the landing scored: rings x 100 + the bull's-eye bonus", e ~= nil and e.score == S.score(e.rings, dist), e and ("%d rings, %.0f studs: %d"):format(e.rings, dist, e.score))
		local sp = Wd.spawns[#Wd.spawns]
		check("F the car put on the islet beside the target, facing the spur road", sp ~= nil and sp.player == a and (sp.cf.Position - S.carGround("islet").Position).Magnitude < 1e-3
			and sp.cf.LookVector:Dot(V3.new(-1, 0, 0)) > 0.99 and Wd.cars[a] ~= nil)
		check("F the dive's attributes gone, no dive left", a.attrs.Skydive == nil and a.attrs.SkyPaint == nil and SD.debug(a) == nil and SD.debugCount() == 0)
		check("F MissionService heard the rings and the landing", string.find(Wd.missionKinds(a), "land", 1, true) ~= nil and select(2, string.gsub(Wd.missionKinds(a), "ring", "")) == serverRings,
			Wd.missionKinds(a))
		check("F the best score saved", Wd.DS.profiles[a].skydive.best == e.score and Wd.DS.profiles[a].skydive.dives == 1)
		local bNow = 0
		for _ in b.attrs do
			bNow += 1
		end
		check("F a second player unaffected (car, attributes, remotes, state)", Wd.cars[b] == bCar and bCar.Parent ~= nil and bNow == bAttrs and #Wd.fired(b, "Skydive") == 0
			and #Wd.fired(b, "Mission") == 0 and SD.debug(b) == nil and b._seat == "DriverSeat")
		-- a second dive: no hint again
		local car2 = Wd.drive(a, ZONE_POS, ZONE_VEL)
		SD:bail(a, car2)
		local st2 = Wd.fired(a, "Skydive", "start")
		check("F the hint only the first time", st2[#st2].args[2].hint == false)
		SD.onLeave(a)
	end

	-- F4 the sea and the ground: put back at the runway's head, in the car
	local function putBackCase(label: string, opts: any, want: string)
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, true)
		local car = Wd.drive(p, ZONE_POS, ZONE_VEL)
		SD:bail(p, car)
		Wd.cars[p] = nil
		serviceDive(Wd, p, opts)
		local ends = Wd.fired(p, "Skydive", "end")
		local e = ends[#ends] and ends[#ends].args[2]
		local outs, ins = Wd.fired(p, "Mission", "fall"), {}
		for _, f in outs do
			if f.args[2].phase == "in" then
				table.insert(ins, f)
			end
		end
		local sp = Wd.spawns[#Wd.spawns]
		local seat = Wd.seats[#Wd.seats]
		check("F " .. label .. ": put back (" .. want .. ")", e ~= nil and e.result == want, e and e.result)
		check("F " .. label .. ": the fade out and back in", #outs == 2 and outs[1].args[2].phase == "out" and #ins == 1)
		check("F " .. label .. ": the car at the runway's head facing the jump, the player in it", sp ~= nil and (sp.cf.Position - S.carGround("runway").Position).Magnitude < 1e-3
			and sp.cf.LookVector:Dot(V3.new(0, 0, 1)) > 0.99 and seat ~= nil and seat.player == p and seat.name == "DriverSeat")
		check("F " .. label .. ": nothing left (attributes, state)", p.attrs.Skydive == nil and SD.debugCount() == 0 and string.find(Wd.missionKinds(p), "putback", 1, true) ~= nil)
		return Wd
	end
	putBackCase("the sea", { openAfter = 0, path = function(_d)
		return V3.new(2300, 0, 6100), -100 -- (out over the open sea south-east of the jump, braking all the way down)
	end }, "sea")
	putBackCase("the road's deck (anything else)", { openAfter = 0, path = function(d)
		-- down onto the turn's deck on the rock's east side (bearing 100: its top ~122)
		local b = math.rad(100)
		return V3.new(2000 + 760 * math.sin(b), 0, 4700 - 760 * math.cos(b)), 122
	end }, "ground")
	putBackCase("a hovering client (the judge)", { openAfter = 0, hover = true }, "judge")
	putBackCase("a teleporting client (the judge)", { openAfter = 0, teleport = true }, "judge")
	putBackCase("out of the dive area", { openAfter = 0, aims = { V3.new(2000, 300, 6800) } }, "area")
	do
		local keep = K.Judge.MaxTime
		K.Judge.MaxTime = 8
		putBackCase("the clock (MaxTime)", { openAfter = 0 }, "time")
		K.Judge.MaxTime = keep
	end
	do
		-- a client that says it touched down where the server sees nothing under it (a cliff face): put back after a second
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, true)
		SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
		Wd.cars[p] = nil
		p.Character.root.Position = V3.new(2100, 300, 5700)
		SD.onRemote(p, "land")
		local first = SD.debug(p)
		for _ = 1, 12 do
			advance(0.1)
			SD.tick(T.now)
		end
		local ends = Wd.fired(p, "Skydive", "end")
		check("F a claimed landing on nothing: put back after a second", first ~= nil and ends[1] ~= nil and ends[1].args[2].result == "stuck", ends[1] and ends[1].args[2].result)
	end

	do
		-- a client that jumps through a ring (a teleport across its plane): the ring doesn't count
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, true)
		SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
		Wd.cars[p] = nil
		local r3 = rings[3]
		local n = r3.cf.LookVector
		p.Character.root.Position = r3.pos - n * 150
		advance(0.1)
		SD.tick(T.now)
		p.Character.root.Position = r3.pos + n * 150
		advance(0.1)
		SD.tick(T.now)
		check("F a jump through a ring (300 studs in 0.1 s) doesn't count it", #Wd.fired(p, "Skydive", "ring") == 0 and (SD.debug(p) == nil or SD.debug(p).count == 0))
		-- and the same ring flown through at the canopy's speed does (80 along, 6 down a second)
		local Wd2 = newWorld()
		local q = Wd2.player(2, 0, true)
		Wd2.SD:bail(q, Wd2.drive(q, ZONE_POS, ZONE_VEL))
		Wd2.cars[q] = nil
		for k = 0, 10 do
			q.Character.root.Position = r3.pos - n * 40 + V3.new(0, 3, 0) + n * (8 * k) - V3.new(0, 0.6 * k, 0)
			advance(0.1)
			Wd2.SD.tick(T.now)
		end
		check("F ...and flown through at a real speed it does", #Wd2.fired(q, "Skydive", "ring") == 1, #Wd2.fired(q, "Skydive", "ring"))
	end

	-- F5 the canopy: JUMP opens it, the server sees it; it opens by itself at the floor
	do
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, true)
		SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
		SD.onRemote(p, "open")
		check("F JUMP opens the canopy: Skydive = Canopy", p.attrs.Skydive == "Canopy")
		local q = Wd.player(2, 0, true)
		SD:bail(q, Wd.drive(q, ZONE_POS, ZONE_VEL))
		q.Character.root.Position = V3.new(2300, 85, 5900)
		advance(0.1)
		SD.tick(T.now)
		check("F under AutoOpenY the server opens it by itself", q.attrs.Skydive == "Canopy")
		SD.onRemote(p, "nonsense")
		check("F an unknown action changes nothing", p.attrs.Skydive == "Canopy")
	end

	-- F6 a disconnect and a death mid-dive
	do
		local Wd = newWorld()
		local SD = Wd.SD
		local p = Wd.player(1, 0, true)
		SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
		Wd.cars[p] = nil
		for _ = 1, 10 do
			advance(0.1)
			SD.tick(T.now)
		end
		local before = #Wd.mission
		SD.onLeave(p)
		Wd.players = {}
		local okTick = pcall(function()
			for _ = 1, 20 do
				advance(0.1)
				SD.tick(T.now)
			end
		end)
		check("F a disconnect mid-dive: no dive, no car, no later events, the judge carries on", okTick and SD.debugCount() == 0 and Wd.cars[p] == nil and #Wd.mission == before and #queue == 0)
		local Wd2 = newWorld()
		local q = Wd2.player(1, 0, true)
		Wd2.SD:bail(q, Wd2.drive(q, ZONE_POS, ZONE_VEL))
		Wd2.cars[q] = nil
		q.Character.hum.Health = 0
		advance(0.1)
		Wd2.SD.tick(T.now)
		check("F a death mid-dive: the dive dropped, attributes gone, no car placed by the dive", Wd2.SD.debugCount() == 0 and q.attrs.Skydive == nil and #Wd2.spawns == 0)
		local Wd3 = newWorld()
		local r = Wd3.player(1, 0, true)
		Wd3.SD:bail(r, Wd3.drive(r, ZONE_POS, ZONE_VEL))
		Wd3.cars[r] = nil
		Wd3.SD.putBack(r, "sea")
		Wd3.SD.onLeave(r)
		Wd3.players = {}
		r.Parent = nil
		local okLeave = pcall(function()
			advance(1)
		end)
		check("F a disconnect during the put-back's fade: no car placed, nothing left", okLeave and #Wd3.spawns == 0 and Wd3.SD.debugCount() == 0)
		-- (SKYDIVE review) another system gives the diver a car mid-dive (a scheduled race's grid): the dive just stops, no
		-- put-back (no runway car, no seat, no fade)
		local Wd4 = newWorld()
		local s = Wd4.player(1, 0, true)
		Wd4.SD:bail(s, Wd4.drive(s, ZONE_POS, ZONE_VEL))
		Wd4.cars[s] = Wd4.newCar(s, V3.new(0, 3, 0), V3.new(0, 0, -1))
		s.attrs.RaceState = "Grid"
		advance(0.1)
		Wd4.SD.tick(T.now)
		advance(1)
		check("F a diver taken into a race mid-dive: the dive dropped, no put-back car, no seat, no fade", Wd4.SD.debugCount() == 0 and s.attrs.Skydive == nil
			and #Wd4.spawns == 0 and #Wd4.seats == 0 and #Wd4.fired(s, "Mission", "fall") == 0)
	end

	------------------------------------------------------------------------------------------------------------------
	-- G. the police chase hole (contract W, SKYDIVE chase-hole 2026-11-22): the staged ChaseService and SkydiveService
	------------------------------------------------------------------------------------------------------------------
	if not (host.fix and host.src) then
		note("G skipped: no host.fix / host.src (the chase-hole cases need the staged ChaseService and today's src\\Shared)")
	else
		local function setUp(Wd: any, id: number): any
			local p = Wd.player(id, 50000, true)
			local pr = Wd.DS.profiles[p]
			pr.chases, pr.tutorial, pr.tutorialDone, pr.settings = 1, { done = true }, true, { police = "None" }
			pr.levels, pr.owned, pr.equipped = {}, {}, {}
			return p
		end
		local function press(Wd: any, p: any, mode: string)
			Wd.netFake.handlers.PoliceMode(p, mode)
		end
		local function heat(p: any): number
			return tonumber(p.attrs.Heat) or 0
		end
		local function busy(Wd: any, p: any): number
			local n = 0
			for _, e in Wd.notices do
				if e.player == p and e.key == "busy" then
					n += 1
				end
			end
			return n
		end
		local function events(Wd: any, p: any, kind: string): number
			local n = 0
			for _, e in Wd.fired(p, "Event") do
				if type(e.args[1]) == "table" and e.args[1].type == kind then
					n += 1
				end
			end
			return n
		end
		-- after a dive's end: the dive gone, a POLICE pick taken and the chase on at the next look
		local function chaseAgain(label: string, Wd: any, p: any)
			local gone = p.attrs.Skydive == nil and Wd.SD.debugCount() == 0
			press(Wd, p, "Normal")
			Wd.chaseTick(0.3)
			check("G a chase possible again right after the dive's end (" .. label .. ")", gone and p.attrs.PoliceMode == "Normal" and heat(p) == 1,
				("dive gone %s, mode %s, Heat %s"):format(tostring(gone), tostring(p.attrs.PoliceMode), tostring(p.attrs.Heat)))
		end

		-- G1 a non-diver's pick exactly as before
		do
			local Wd = newWorld({ realChase = true })
			local q = setUp(Wd, 5)
			Wd.drive(q, V3.new(0, 3, 0), V3.new(0, 0, 0))
			local before = q.attrs.PoliceMode
			press(Wd, q, "Normal")
			local picked = q.attrs.PoliceMode
			Wd.chaseTick(0.3)
			check("G a non-diver's POLICE pick: taken at once, the chase on at the next look, no notice", before == "None" and picked == "Normal" and heat(q) == 1
				and busy(Wd, q) == 0 and #Wd.notices == 0, ("%s -> %s, Heat %d"):format(tostring(before), tostring(picked), heat(q)))
			press(Wd, q, "None")
			Wd.chaseTick(0.3)
			check("G ...and NO POLICE ends it with no pay and no fine, as before", heat(q) == 0 and q.attrs.PoliceMode == "None" and #Wd.fines == 0 and #Wd.paid == 0
				and events(Wd, q, "ChaseOff") == 1)
		end

		-- G2 POLICE pressed mid-fall, mid-glide and in the put-back's fade; startChase mid-dive
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			local okBail = SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
			local mode0 = p.attrs.PoliceMode
			press(Wd, p, "Normal")
			Wd.chaseTick(2)
			check("G POLICE pressed mid-fall: refused (NOT RIGHT NOW), the mode reads back as before, Heat stays 0", okBail and p.attrs.Skydive == "Fall"
				and p.attrs.PoliceMode == mode0 and mode0 == "None" and heat(p) == 0 and busy(Wd, p) == 1, ("mode %s, Heat %d"):format(tostring(p.attrs.PoliceMode), heat(p)))
			SD.onRemote(p, "open")
			press(Wd, p, "Normal")
			Wd.chaseTick(2)
			check("G POLICE pressed mid-glide: refused, the mode as before, Heat stays 0", p.attrs.Skydive == "Canopy" and p.attrs.PoliceMode == mode0 and heat(p) == 0
				and busy(Wd, p) == 2)
			local began = Wd.Chase:startChase(p, "Normal")
			check("G startChase mid-dive (a chase quest's, Admin Abuse's run / event road) refused, Heat 0", began == false and heat(p) == 0 and not Wd.Chase:isChased(p))
			press(Wd, p, "None")
			check("G NO POLICE mid-dive is still taken (it starts nothing; no notice)", p.attrs.PoliceMode == "None" and busy(Wd, p) == 2)
			SD.putBack(p, "sea")
			press(Wd, p, "Normal")
			check("G POLICE pressed in the put-back's fade: refused, the mode as before", p.attrs.Skydive == "Back" and p.attrs.PoliceMode == "None" and heat(p) == 0
				and busy(Wd, p) == 3)
			advance(1)
			local sp, seat = Wd.spawns[#Wd.spawns], Wd.seats[#Wd.seats]
			check("G ...the put-back itself as today (the runway's head, seated)", sp ~= nil and (sp.cf.Position - S.carGround("runway").Position).Magnitude < 1e-3
				and seat ~= nil and seat.player == p and seat.name == "DriverSeat")
			chaseAgain("the sea", Wd, p)
		end

		-- G3 a pick made just before the bail (Heat still 0): no chase in the air, the chase right after the dive
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			local car = Wd.drive(p, ZONE_POS, ZONE_VEL)
			press(Wd, p, "Normal")
			local okBail = SD:bail(p, car)
			Wd.chaseTick(3)
			local midHeat = heat(p)
			SD.putBack(p, "sea")
			advance(1)
			local atPlace = heat(p)
			Wd.chaseTick(0.2)
			check("G a pick made just before the bail: no chase in the air, the chase right after the dive (no escape)", okBail and midHeat == 0 and atPlace == 0
				and heat(p) == 1 and p.attrs.PoliceMode == "Normal" and p.attrs.Skydive == nil, ("mid %d, at the put-back %d, after %d"):format(midHeat, atPlace, heat(p)))
		end

		-- G4 a chase possible again right after the islet and the stuck ends (the sea: G2)
		do
			local Wd = newWorld({ realChase = true })
			local p = setUp(Wd, 1)
			local pos, vel = launch(130, 0.2)
			Wd.SD:bail(p, Wd.drive(p, pos - V3.new(0, 1.5, 0), vel))
			serviceDive(Wd, p, {})
			local ends = Wd.fired(p, "Skydive", "end")
			local e = ends[#ends] and ends[#ends].args[2]
			check("G (the islet dive ends on the islet)", e ~= nil and e.result == "islet", e and e.result)
			chaseAgain("the islet", Wd, p)
		end
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
			p.Character.root.Position = V3.new(2100, 300, 5700)
			SD.onRemote(p, "land")
			for _ = 1, 12 do
				advance(0.1)
				SD.tick(T.now)
			end
			advance(1)
			local ends = Wd.fired(p, "Skydive", "end")
			check("G (the claimed landing on nothing ends stuck)", ends[1] ~= nil and ends[1].args[2].result == "stuck", ends[1] and ends[1].args[2].result)
			chaseAgain("stuck", Wd, p)
		end

		-- G5 no bail in a chase (the real ChaseService's chase)
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			local car = Wd.drive(p, ZONE_POS, ZONE_VEL)
			press(Wd, p, "Normal")
			Wd.chaseTick(0.3)
			local ok, why = SD:canBail(p, car)
			local did = SD:bail(p, car)
			check("G bail in a chase still refused (chase), nothing changed", heat(p) == 1 and not ok and why == "chase" and did == false and p.attrs.Skydive == nil
				and Wd.cars[p] == car, tostring(why))
		end

		-- G6 the safety net: Heat forced > 0 mid-dive (the refusal sidestepped), then the put-back / the islet
		local function forceChase(Wd: any, p: any)
			local keep = p.attrs.Skydive
			p.attrs.Skydive = nil
			local began = Wd.Chase:startChase(p, "Normal")
			p.attrs.Skydive = keep
			Wd.Chase:reward(p, "Stunt", 100) -- (something in the pot: under Rewards.CashBucket)
			Wd.chaseTick(0.4)
			return began
		end
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
			local began = forceChase(Wd, p)
			local pot = tonumber(p.attrs.ChaseEarned) or 0
			local cash0 = Wd.DS.profiles[p].cash
			SD.putBack(p, "sea")
			advance(1)
			local sp, seat = Wd.spawns[#Wd.spawns], Wd.seats[#Wd.seats]
			check("G net, the sea: the forced chase ended with no pay and no fine (the pot dropped)", began and pot > 0 and heat(p) == 0 and not Wd.Chase:isChased(p)
				and Wd.DS.profiles[p].cash == cash0 and #Wd.paid == 0 and #Wd.fines == 0 and events(Wd, p, "Busted") == 0 and events(Wd, p, "ChaseOff") == 1,
				("pot %d, Heat %d, paid %d, fines %d"):format(pot, heat(p), #Wd.paid, #Wd.fines))
			check("G net, the sea: placed as today (the runway's head, seated, the dive gone, NO POLICE)", sp ~= nil and (sp.cf.Position - S.carGround("runway").Position).Magnitude < 1e-3
				and seat ~= nil and seat.player == p and seat.name == "DriverSeat" and p.attrs.Skydive == nil and SD.debugCount() == 0 and p.attrs.PoliceMode == "None")
		end
		do
			local Wd = newWorld({ realChase = true })
			local p = setUp(Wd, 1)
			local pos, vel = launch(130, 0.2)
			Wd.SD:bail(p, Wd.drive(p, pos - V3.new(0, 1.5, 0), vel))
			local began = forceChase(Wd, p)
			local cash0 = Wd.DS.profiles[p].cash
			serviceDive(Wd, p, {})
			local ends = Wd.fired(p, "Skydive", "end")
			local e = ends[#ends] and ends[#ends].args[2]
			local sp = Wd.spawns[#Wd.spawns]
			check("G net, the islet: the forced chase ended with no pay and no fine, the car on the islet as today", began and e ~= nil and e.result == "islet" and heat(p) == 0
				and Wd.DS.profiles[p].cash == cash0 and #Wd.paid == 0 and #Wd.fines == 0 and events(Wd, p, "Busted") == 0
				and sp ~= nil and (sp.cf.Position - S.carGround("islet").Position).Magnitude < 1e-3 and Wd.cars[p] ~= nil and p.attrs.Skydive == nil,
				("%s, Heat %d"):format(tostring(e and e.result), heat(p)))
		end
		-- the chase module throwing: the put-back and the islet car still happen (and a diver not in a chase never calls it)
		do
			local Wd = newWorld({ realChase = true })
			local SD = Wd.SD
			local p = setUp(Wd, 1)
			local calls = 0
			Wd.Chase.setMode = function()
				calls += 1
				error("sim: the chase module throws")
			end
			Wd.Chase.heatOf = function()
				error("sim: the chase module throws")
			end
			SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
			SD.putBack(p, "sea")
			advance(1)
			local sp, seat = Wd.spawns[#Wd.spawns], Wd.seats[#Wd.seats]
			check("G net, the chase module throwing, no chase: the put-back as today, setMode never called", calls == 0 and sp ~= nil and seat ~= nil and seat.player == p
				and p.attrs.Skydive == nil and SD.debugCount() == 0)
			SD:bail(p, Wd.drive(p, ZONE_POS, ZONE_VEL))
			p.attrs.Heat = 3 -- (forced, the module broken)
			local nSpawn, nSeat = #Wd.spawns, #Wd.seats
			SD.putBack(p, "sea")
			advance(1)
			check("G net, the chase module throwing, Heat forced 3: the put-back still happens (car, seat, the dive gone)", calls == 1 and #Wd.spawns == nSpawn + 1
				and #Wd.seats == nSeat + 1 and p.attrs.Skydive == nil and SD.debugCount() == 0, ("setMode calls %d"):format(calls))
			local Wd2 = newWorld({ realChase = true })
			local q = setUp(Wd2, 2)
			Wd2.Chase.setMode = function()
				error("sim: the chase module throws")
			end
			local pos, vel = launch(130, 0.2)
			Wd2.SD:bail(q, Wd2.drive(q, pos - V3.new(0, 1.5, 0), vel))
			q.attrs.Heat = 3
			serviceDive(Wd2, q, {})
			local ends = Wd2.fired(q, "Skydive", "end")
			local e = ends[#ends] and ends[#ends].args[2]
			local sp2 = Wd2.spawns[#Wd2.spawns]
			check("G net, the chase module throwing, Heat forced 3: the islet landing still puts the car on the islet", e ~= nil and e.result == "islet"
				and sp2 ~= nil and (sp2.cf.Position - S.carGround("islet").Position).Magnitude < 1e-3 and Wd2.cars[q] ~= nil and q.attrs.Skydive == nil)
		end
	end

	table.insert(lines, 1, ("skydive_sim: %d passed, %d failed"):format(pass, fails))
	return table.concat(lines, "\n"), fails
end
