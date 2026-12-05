-- drop_sim.lua: Admin Abuse's MONEY DROP checked by code (edit mode; nothing is left in the place).
-- The real Shared/AdminAbuse/DropConfig, Server/Lib/AdminDrop and Client/Controllers/MoneyDropController from disk
-- (http://127.0.0.1:58761/, the project root: `python -m http.server 58761 --bind 127.0.0.1`) on a fake clock, fake
-- players and cars and the REAL RoadNetwork. Returns a report string; "FAIL" lines are failures.
--   local run = loadstring(source)(); return run({ parts = { "bags", "server", "client" } })
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local BASE = "http://127.0.0.1:58761/"

local function get(path)
	return (HttpService:GetAsync(BASE .. path .. "?t=" .. tostring(os.clock()), true):gsub("\r", ""))
end

return function(opts)
	opts = opts or {}
	local want = {}
	for _, p in opts.parts or { "bags", "server", "client", "banner" } do
		want[p] = true
	end
	local out, pass, fail = {}, 0, 0
	local function check(name, ok, detail)
		if ok then
			pass += 1
		else
			fail += 1
			table.insert(out, "FAIL " .. name .. (if detail then " :: " .. tostring(detail) else ""))
		end
	end
	local function note(s)
		table.insert(out, s)
	end

	local RoadNetwork = require(game.ReplicatedStorage.Shared.RoadNetwork)
	local dcSrc = get("src/Shared/AdminAbuse/DropConfig.lua")
	local C = assert(loadstring(dcSrc, "DropConfig"))()

	---------------------------------------------------------------------------------------
	if want.bags then
		local worst = 0
		for _, amount in { 1000, 5000, 50000, 1000000, 5000000, 100000000 } do
			for _, seconds in { 20, 60, 180, 600, 1800 } do
				for seed = 1, 4 do
					local list = C.bags(amount, seconds, seed * 977)
					local sum, low, lastAt, order = 0, math.huge, -1, true
					local kinds = {}
					for _, b in list do
						sum += b.value
						low = math.min(low, b.value)
						if b.at < lastAt then
							order = false
						end
						lastAt = b.at
						kinds[b.kind] = (kinds[b.kind] or 0) + 1
					end
					local tag = amount .. "/" .. seconds .. "/" .. seed
					worst = math.max(worst, math.abs(sum - amount))
					check("sum " .. tag, sum == amount, sum)
					check("count " .. tag, #list == C.count(amount, seconds) and #list >= 1 and #list <= C.MaxBags, #list)
					check("min " .. tag, low >= C.MinValue, low)
					check("order " .. tag, order)
					check("rain " .. tag, lastAt <= seconds * C.Rain + 0.001 and list[1].at >= 0, lastAt)
					if #list >= 20 then
						check("kinds " .. tag, (kinds.jackpot or 0) >= 1 and (kinds.small or 0) > (kinds.mid or 0) and (kinds.mid or 0) >= (kinds.big or 0), HttpService:JSONEncode(kinds))
					end
				end
			end
		end
		local a, b = C.bags(1000000, 180, 5), C.bags(1000000, 180, 5)
		local same = #a == #b
		for i = 1, #a do
			same = same and a[i].value == b[i].value and a[i].kind == b[i].kind and a[i].at == b[i].at
		end
		check("same seed same bags", same)
		local list = C.bags(1000000, 180, 12345)
		local vals = {}
		local hi, lo = 0, math.huge
		for _, x in list do
			vals[x.value] = true
			hi, lo = math.max(hi, x.value), math.min(lo, x.value)
		end
		local distinct = 0
		for _ in vals do
			distinct += 1
		end
		check("values vary", distinct >= 15, distinct)
		note(("bags: $1M / 180 s = %d bags, $%d .. $%d, %d different amounts; worst sum error over all cases %d"):format(#list, lo, hi, distinct, worst))
		check("money text", C.money(1234567) == "$1,234,567" and C.money(950) == "$950" and C.short(1000000) == "$1M" and C.short(2500000) == "$2.5M" and C.short(750000) == "$750K" and C.short(1250) == "$1,250", C.money(1234567) .. " " .. C.short(2500000))
		check("nice", C.nice(4567) == 4500 and C.nice(123456) == 120000 and C.nice(7) == C.MinValue, C.nice(4567))
	end

	---------------------------------------------------------------------------------------
	-- fakes for the server module
	local function fakeSignal()
		local s = { fns = {} }
		function s:Connect(fn)
			table.insert(self.fns, fn)
			local c = {}
			function c.Disconnect()
				local i = table.find(s.fns, fn)
				if i then
					table.remove(s.fns, i)
				end
			end
			return c
		end
		function s:fire(...)
			for _, fn in table.clone(self.fns) do
				fn(...)
			end
		end
		return s
	end
	local function fakePlayer(id)
		local p = { UserId = id, Name = "P" .. id, attrs = {}, Character = nil }
		function p:SetAttribute(k, v)
			self.attrs[k] = v
		end
		function p:GetAttribute(k)
			return self.attrs[k]
		end
		return p
	end

	if want.server then
		local heartbeat = fakeSignal()
		local players = {}
		local clock = 1000
		local shared = {}
		local tokens = { DropConfig = {}, RoadNetwork = {} }
		local function child(name)
			return tokens[name] or error("no fake " .. name)
		end
		local AAfolder = { WaitForChild = function(_, n) return child(n) end }
		local Shared = { WaitForChild = function(_, n) return if n == "AdminAbuse" then AAfolder else child(n) end }
		local fakeGame = {
			GetService = function(_, name)
				if name == "Players" then
					return { GetPlayers = function() return table.clone(players) end }
				elseif name == "RunService" then
					return { Heartbeat = heartbeat }
				elseif name == "ReplicatedStorage" then
					return { WaitForChild = function(_, n) return Shared end }
				end
				return game:GetService(name)
			end,
		}
		local env = setmetatable({
			game = fakeGame,
			require = function(tok)
				if tok == tokens.DropConfig then
					return C
				elseif tok == tokens.RoadNetwork then
					return RoadNetwork
				end
				error("require?")
			end,
			workspace = { GetServerTimeNow = function() return clock end },
		}, { __index = getfenv() })
		local fn = assert(loadstring(get("src/Server/Lib/AdminDrop.lua"), "AdminDrop"))
		setfenv(fn, env)
		local Drop = fn()
		Drop.now = function()
			return clock
		end
		local seeded = Random.new(4242)
		Drop.rng = function()
			return seeded
		end
		local events = {}
		local attrs = {}
		local cash = {}
		local profiles = {}
		local cars = {}
		Drop.bind({
			vehicle = { getCar = function(_, p) return cars[p] end },
			data = {
				get = function(_, p) return profiles[p] end,
				addCash = function(_, p, n, why)
					cash[p] = (cash[p] or 0) + n
				end,
			},
			net = { fireAll = function(...) table.insert(events, { ... }) end },
			set = function(k, v) attrs[k] = v end,
		})
		local function car(pos, vel)
			return { PrimaryPart = { Position = pos, AssemblyLinearVelocity = vel or Vector3.zero } }
		end
		local function run(seconds, each)
			local t = 0
			while t < seconds do
				clock += 0.1
				t += 0.1
				heartbeat:fire(0.1)
				if each then
					each()
				end
			end
		end
		local function count(kind)
			local n = 0
			for _, e in events do
				if e[1] == "MoneyDrop" and e[2] == kind then
					n += 1
				end
			end
			return n
		end

		-- three players: one parked Downtown, one driving east along a street at 120, one with nothing in the world
		local A, B, Cc = fakePlayer(1), fakePlayer(2), fakePlayer(3)
		players = { A, B, Cc }
		profiles[A], profiles[B] = {}, {}
		local nodeA = RoadNetwork.Nodes.A1 or select(2, next(RoadNetwork.Nodes))
		cars[A] = car(nodeA + Vector3.new(0, 2, 0))
		local e1 = RoadNetwork.Edges[1]
		local pB = RoadNetwork.Nodes[e1.a]:Lerp(RoadNetwork.Nodes[e1.b], 0.5)
		local dirB = (RoadNetwork.Nodes[e1.b] - RoadNetwork.Nodes[e1.a]).Unit
		cars[B] = car(pB + Vector3.new(0, 2, 0), dirB * 120)

		local amount, seconds = 1000000, 180
		local plan = C.bags(amount, seconds, 1)
		Drop.start("drop-1", clock, seconds, amount)
		check("active", Drop.active() and Drop.id() == "drop-1")
		check("attrs on", attrs.DropId == "drop-1" and attrs.DropUntil == clock + seconds and attrs.DropFrom == clock)
		check("start told", count("start") == 1)
		local st = Drop.state()
		local planN = #st.plan
		-- run the rain; note where each bag lands against who was where
		local offRoad, tooClose, nearA, nearB, far = 0, 0, 0, 0, 0
		local seenAdd = 0
		local adds, firstNear = 0, 0
		local worstRoad = 0
		run(seconds * C.Rain + 2, function()
			while seenAdd < #events do
				seenAdd += 1
				local e = events[seenAdd]
				if e[2] == "add" then
					local pos = Vector3.new(e[5], e[6], e[7])
					local q, _, _, edge = RoadNetwork.nearestOnRoad(pos)
					local flat = (Vector3.new(q.X, 0, q.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
					worstRoad = math.max(worstRoad, flat - (edge.width or 36) / 2)
					if flat > (edge.width or 36) / 2 + 0.5 then
						offRoad += 1
					end
					local dA = (pos - cars[A].PrimaryPart.Position).Magnitude
					local dB = (pos - cars[B].PrimaryPart.Position).Magnitude
					local wide = 1 + 5 * C.Widen
					adds += 1
					if adds <= 30 and (dA <= C.Near[2] * C.Stray + 20 or dB <= C.Ahead[2] * C.Stray + 20) then
						firstNear += 1
					end
					if dA <= C.Near[2] * C.Stray * wide + 20 then
						nearA += 1
					elseif dB <= C.Ahead[2] * C.Stray * wide + 20 then
						nearB += 1
					else
						far += 1
					end
				end
			end
		end)
		check("every bag fell", count("add") == planN, count("add") .. " of " .. planN)
		check("on a road", offRoad == 0, offRoad .. " off, worst " .. worstRoad)
		check("the first 30 bags: close to a player", firstNear >= 27, firstNear)
		check("all bags: round the players (further out as their roads fill)", far <= planN * 0.1, ("A %d B %d far %d"):format(nearA, nearB, far))
		local live = {}
		for _, b in Drop.state().live do
			table.insert(live, b)
		end
		for i = 1, #live do
			for j = i + 1, #live do
				local d = live[i].pos - live[j].pos
				if Vector3.new(d.X, 0, d.Z).Magnitude < C.Apart - 0.01 and math.abs(d.Y) < 20 then
					tooClose += 1
				end
			end
		end
		check("bags apart", tooClose <= planN * 0.05, tooClose)
		note(("server: %d bags fell (A parked %d, B driving %d, elsewhere %d), %d pairs closer than %d studs"):format(planN, nearA, nearB, far, tooClose, C.Apart))
		local sumPlan = 0
		for _, b in Drop.state().plan do
			sumPlan += b.value
		end
		check("plan adds up", sumPlan == amount, sumPlan)

		-- claims
		local one = live[1]
		local before = #events
		cars[A] = car(one.pos + Vector3.new(400, 0, 0))
		Drop.claim(A, one.id)
		check("far: refused", cash[A] == nil and Drop.state().live[one.id] ~= nil)
		cars[A] = car(one.pos + Vector3.new(6, 0, 0))
		Drop.claim(Cc, one.id)
		check("no body / no profile: refused", cash[Cc] == nil and Drop.state().live[one.id] ~= nil)
		Drop.claim(A, "x")
		Drop.claim(A, 99999)
		check("bad ids: nothing", cash[A] == nil)
		Drop.claim(A, one.id)
		check("near: paid its own amount", cash[A] == one.value and Drop.state().live[one.id] == nil, cash[A])
		check("total attribute", A.attrs.DropCash == one.value)
		local e = events[#events]
		check("take told", #events == before + 1 and e[2] == "take" and e[4] == one.id and e[5] == A.UserId and e[6] == one.value)
		cars[B] = car(one.pos)
		Drop.claim(B, one.id)
		check("second taker: nothing", cash[B] == nil)
		-- a fast car is seen late: its reach grows with its speed
		local two = live[2]
		cars[B] = car(two.pos + Vector3.new(C.ServerReach + 30, 0, 0), Vector3.new(190, 0, 0))
		Drop.claim(B, two.id)
		check("fast car a moment late: paid", cash[B] == two.value, cash[B])
		-- sync
		local s = Drop.sync(A)
		check("sync", s.id == "drop-1" and #s.bags == planN - 2 and s.untilT == attrs.DropUntil, #s.bags)
		-- no profile
		profiles[Cc] = nil
		cars[Cc] = car(live[3].pos)
		Drop.claim(Cc, live[3].id)
		check("no profile: the bag stays", Drop.state().live[live[3].id] ~= nil)
		-- everyone grabs everything: never more than the amount
		profiles[Cc] = {}
		for _, b in live do
			cars[A] = car(b.pos)
			Drop.claim(A, b.id)
		end
		local paid = (cash[A] or 0) + (cash[B] or 0) + (cash[Cc] or 0)
		check("all taken = the amount", paid == amount, paid)
		-- the end
		run(seconds * (1 - C.Rain) + 1)
		check("ended", not Drop.active() and attrs.DropId == "" and count("end") == 1)
		Drop.claim(A, live[4].id)
		check("after the end: nothing", (cash[A] or 0) + (cash[B] or 0) + (cash[Cc] or 0) == amount)
		check("heartbeat let go", #heartbeat.fns == 0, #heartbeat.fns)

		-- a bag still in the air can't be taken
		table.clear(events)
		cash = {}
		Drop.start("drop-2", clock, 60, 50000)
		run(3)
		local firstAdd
		for _, ev in events do
			if ev[2] == "add" then
				firstAdd = ev
			end
		end
		check("a bag fell", firstAdd ~= nil)
		if firstAdd then
			local id = firstAdd[4]
			local bag = Drop.state().live[id]
			cars[A] = car(bag.pos)
			clock = bag.t + 0.3
			Drop.claim(A, id)
			check("in the air: refused", cash[A] == nil)
			clock = bag.t + C.FallTime
			Drop.claim(A, id)
			check("landed: paid", cash[A] == bag.value)
		end
		-- a newer drop replaces it; the same id again changes nothing
		local ends = count("end")
		Drop.start("drop-3", clock, 60, 80000)
		check("replaced", Drop.id() == "drop-3" and count("end") == ends + 1 and A.attrs.DropCash == nil)
		local stt = Drop.state()
		Drop.start("drop-3", clock, 60, 80000)
		check("same id: the same drop", Drop.state() == stt)
		Drop.stop()
		check("stop", not Drop.active() and attrs.DropId == "")
		-- heard late: what was due long before is passed over, the rest falls
		table.clear(events)
		Drop.start("drop-4", clock - 100, 180, 1000000)
		local p4 = Drop.state().plan
		local due = 0
		for _, b in p4 do
			if b.at < 100 - Drop.LateBags then
				due += 1
			end
		end
		run(180 * C.Rain - 100 + 3)
		check("heard 100 s late: only what was still to fall", count("add") == #p4 - due and due > 0, count("add") .. " of " .. #p4 .. ", passed over " .. due)
		Drop.stop()
		-- over already: nothing
		Drop.start("drop-5", clock - 500, 180, 1000000)
		check("over already: not started", not Drop.active())
		-- waits for its start (a film first)
		table.clear(events)
		Drop.start("drop-6", clock + 40, 60, 100000)
		run(39)
		check("before its start: nothing falls", count("add") == 0 and Drop.active() and attrs.DropFrom > clock - 0.01)
		run(5)
		check("then it rains", count("add") >= 1, count("add"))
		Drop.stop()
		-- nobody in the world: the bags still fall, on roads
		table.clear(events)
		cars = {}
		Drop.start("drop-7", clock, 30, 20000)
		run(26)
		check("nobody here: still falls", count("add") == #C.bags(20000, 30, 1), count("add"))
		Drop.stop()
	end

	---------------------------------------------------------------------------------------
	if want.client then
		local world = Instance.new("WorldModel")
		world.Name = "DropSimWorld"
		world.Parent = CoreGui
		local ok, err = pcall(function()
			local clock = 500
			local me = fakePlayer(77)
			me.attrs.ClientMode = "Driving"
			me.PlayerScripts = nil
			local sent = {}
			local listeners = {}
			local popups = {}
			local sounds = {}
			local syncAnswer = { id = "" }
			local stateFolder = { attrs = { DropId = "" }, sig = fakeSignal() }
			function stateFolder:GetAttribute(k)
				return self.attrs[k]
			end
			function stateFolder:GetAttributeChangedSignal()
				return self.sig
			end
			local carPart = { Position = Vector3.new(0, 3, 0) }
			local tokens = { DropConfig = {}, State = {}, Net = {}, ViewCull = {}, UIKit = {}, UIController = {}, DriveController = {}, BagGlow = {} }
			local AAfolder = { WaitForChild = function(_, n) return tokens[n] end }
			local Shared = { WaitForChild = function(_, n) return if n == "AdminAbuse" then AAfolder else tokens[n] end }
			local render = fakeSignal()
			local fakeGame = {
				GetService = function(_, name)
					if name == "Players" then
						return { LocalPlayer = me }
					elseif name == "RunService" then
						return { RenderStepped = render }
					elseif name == "ReplicatedStorage" then
						return { WaitForChild = function(_, n) return if n == "Shared" then Shared else stateFolder end }
					elseif name == "UserInputService" then
						return { TouchEnabled = opts.phone == true, KeyboardEnabled = opts.phone ~= true }
					end
					return game:GetService(name)
				end,
			}
			-- the real BagGlow from disk: it asks ReplicatedStorage.Shared.AdminAbuse for DropConfig
			local glowFn = assert(loadstring(get("src/Shared/AdminAbuse/BagGlow.lua"), "BagGlow"))
			setfenv(glowFn, setmetatable({
				game = { GetService = function(_, name)
					if name == "ReplicatedStorage" then
						local chain
						chain = { WaitForChild = function(_, n) return if n == "DropConfig" then tokens.DropConfig elseif n == "LevelUpFx" then "LevelUpFx" else chain end }
						return chain
					end
					return game:GetService(name)
				end },
				require = function(tok)
					if tok == tokens.DropConfig then
						return C
					elseif tok == "LevelUpFx" then
						return assert(loadstring(get("src/Shared/AdminAbuse/LevelUpFx.lua"), "LevelUpFx"))()
					end
					error("require?")
				end,
			}, { __index = getfenv() }))
			local RealGlow = glowFn()
			local mods = {
				[tokens.DropConfig] = C,
				[tokens.BagGlow] = RealGlow,
				[tokens.State] = { FolderName = "AdminAbuseState" },
				[tokens.Net] = {
					listen = function(name, fn) listeners[name] = fn end,
					send = function(...) table.insert(sent, { ... }) end,
					invoke = function(name) return syncAnswer end,
				},
				[tokens.ViewCull] = { frame = function() return nil end, visible = function() return true end },
				[tokens.UIKit] = { sound = function(k) table.insert(sounds, k) end },
				[tokens.UIController] = { hud = { popup = function(_, text, _, color) table.insert(popups, text) end } },
				[tokens.DriveController] = { getCar = function() return { PrimaryPart = carPart } end },
			}
			local folders = {
				UI = { FindFirstChild = function(_, n) return tokens[n] end },
				Controllers = { FindFirstChild = function(_, n) return tokens[n] end },
			}
			local fakeScript = { Parent = { Parent = { FindFirstChild = function(_, n) return folders[n] end } } }
			local env = setmetatable({
				game = fakeGame, script = fakeScript,
				require = function(tok) return mods[tok] or error("require?") end,
				workspace = world,
			}, { __index = getfenv() })
			local fn = assert(loadstring(get("src/Client/Controllers/MoneyDropController.lua"), "MoneyDropController"))
			setfenv(fn, env)
			local M = fn()
			M.now = function()
				return clock
			end
			M.root = world
			M:Start()
			local ev = listeners.MoneyDrop
			check("listening", ev ~= nil)
			local function frames(n)
				for _ = 1, n do
					clock += 1 / 60
					M.debugStep()
					task.wait()
				end
			end
			ev("start", "d1", clock, clock + 180)
			-- 30 bags in a row along x, 20 apart, the first 40 ahead; kinds mixed
			local kinds = { "small", "mid", "big", "jackpot" }
			for i = 1, 30 do
				ev("add", "d1", i, 40 + (i - 1) * 20, 3.5, 0, kinds[(i - 1) % 4 + 1], clock)
			end
			frames(3)
			local t0 = os.clock()
			while not world:FindFirstChild("LocalMoneyBags") and os.clock() - t0 < 12 do
				frames(2)
			end
			local folder = world:FindFirstChild("LocalMoneyBags")
			check("built", folder ~= nil)
			if not folder then
				return
			end
			frames(20) -- (os.clock moves on: a re-pick)
			task.wait(0.3)
			frames(3)
			local st = M.debugState()
			check("bags known", st.bags == 30 and st.id == "d1", st.bags)
			check("pool drawn", st.drawn == (if opts.phone then C.PoolPhone else C.Pool), st.drawn)
			local parts = {}
			for _, p in folder:GetChildren() do
				if p.Name == "MoneyBag" then
					table.insert(parts, p)
				end
			end
			check("parts in the world = drawn", #parts == st.drawn, #parts)
			local mesh = parts[1] and parts[1]:IsA("MeshPart")
			check("the sack mesh loaded", mesh == true, parts[1] and parts[1].ClassName)
			local bad = 0
			local sizes = {}
			for _, p in parts do
				if p.CanCollide or p.CanTouch or p.CanQuery or p.CastShadow or not p.Anchored then
					bad += 1
				end
				sizes[math.floor(p.Size.Y * 10 + 0.5) / 10] = true
				local signs = 0
				for _, c in p:GetChildren() do
					if c:IsA("SurfaceGui") then
						signs += 1
					end
				end
				if signs ~= 2 then
					bad += 1
				end
			end
			check("parts: anchored, touch nothing, no shadow, two $ signs", bad == 0, bad)
			local nSizes = 0
			for _ in sizes do
				nSizes += 1
			end
			check("four sizes", nSizes == 4, nSizes)
			-- the bags' shine (Dive For Eggs' level-up shine aura, gold): on every drawn bag, sized to it, toned down
			do
				local G = C.Glow
				local bad, lights, sizeBad, notGold = 0, 0, 0, 0
				local worstSize, worstBright, worstSolid, perSecond = 0, 0, 0, 0
				for _, bp in parts do
					local core = bp:FindFirstChild("GlowCore")
					local n = 0
					for _, dsc in bp:GetDescendants() do
						if dsc:IsA("ParticleEmitter") then
							n += 1
							if not dsc.LockedToPart or not dsc.Enabled or dsc.Texture == "" then
								bad += 1
							end
							for _, k in dsc.Color.Keypoints do
								local h, s = k.Value:ToHSV()
								if s >= 0.08 and (h < 0.06 or h > 0.17) then
									notGold += 1
								end
							end
							for _, k in dsc.Size.Keypoints do
								worstSize = math.max(worstSize, k.Value / bp.Size.Y)
							end
							worstBright = math.max(worstBright, dsc.Brightness)
							for _, k in dsc.Transparency.Keypoints do
								worstSolid = math.max(worstSolid, 1 - k.Value)
							end
							if bp == parts[1] then
								perSecond += dsc.Rate * dsc.Lifetime.Max
							end
						elseif dsc:IsA("PointLight") then
							lights += 1
						end
					end
					if not core or n ~= 3 then
						bad += 1
					end
				end
				check("shine: 3 emitters on every drawn bag, on, locked to it, with their images", bad == 0, bad)
				check("shine: every colour is gold (or white)", notGold == 0, notGold)
				check("shine: no lights", lights == 0, lights)
				check("shine: widest particle = the level-up's 7.4 studs for a 5-stud body, x the bag's height x Scale",
					math.abs(worstSize - 7.425 / G.Ref * G.Scale) < 0.02, worstSize)
				check("shine: toned down (under 1.2 bag heights, brightness under 0.7, never more than 0.6 solid)",
					worstSize <= 1.2 and worstBright <= 0.7 and worstSolid <= 0.6, ("%.2f / %.2f / %.2f"):format(worstSize, worstBright, worstSolid))
				note(("shine: widest %.2f bag heights, brightness %.2f, most solid %.2f, about %.1f particles alive a bag"):format(worstSize, worstBright, worstSolid, perSecond))
				-- the pick-up burst: one hidden part with the 12 confetti emitters + the 3 shine ones, all off until a pick-up
				local burst = folder:FindFirstChild("BagBurst")
				local bn, bOn, bNotGold = 0, 0, 0
				if burst then
					for _, dsc in burst:GetDescendants() do
						if dsc:IsA("ParticleEmitter") then
							bn += 1
							if dsc.Enabled then
								bOn += 1
							end
							for _, k in dsc.Color.Keypoints do
								local h, s = k.Value:ToHSV()
								if s >= 0.08 and (h < 0.06 or h > 0.17) then
									bNotGold += 1
								end
							end
						end
					end
				end
				check("burst: one point with 15 emitters, none running, all gold", burst ~= nil and bn == 15 and bOn == 0 and bNotGold == 0, ("%d / %d on / %d not gold"):format(bn, bOn, bNotGold))
			end
			-- falling: a bag just added (the nearest, so drawn at the next pick) is high up; after FallTime all are on their spots
			ev("add", "d1", 31, 12, 3.5, 30, "small", clock)
			task.wait(0.3)
			frames(2)
			local highest = 0
			for _, p in parts do
				highest = math.max(highest, p.Position.Y)
			end
			check("falling from above", highest > 20, highest)
			clock += C.FallTime
			frames(3)
			local off = 0
			for _, p in parts do
				if math.abs(p.Position.Y - 3.5) > C.Bob + 0.01 then
					off += 1
				end
			end
			check("landed on their spots (bobbing)", off == 0, off)
			-- drive along the row at 120 studs/s: each bag picked up once as the car reaches it
			table.clear(sent)
			table.clear(sounds)
			local x = 0
			while x < 40 + 29 * 20 + 30 do
				x += 2
				carPart.Position = Vector3.new(x, 3, 0)
				clock += 1 / 60
				M.debugStep()
				task.wait() -- (real frames: the pool is re-picked by the real clock)
			end
			task.wait(0.3)
			local ids = {}
			local dup = 0
			for _, s in sent do
				if s[1] == "DropBag" then
					if ids[s[2]] then
						dup += 1
					end
					ids[s[2]] = true
				end
			end
			local got = 0
			for _ in ids do
				got += 1
			end
			check("drove through the row: every bag claimed once", got >= 28 and dup == 0, got .. " claimed, " .. dup .. " twice")
			check("the coin sounds", #sounds >= got * 2 - 2 and sounds[1] == "coin", #sounds)
			do
				local burst = folder:FindFirstChild("BagBurst")
				check("burst: went off where a bag was picked up", burst ~= nil and math.abs(burst.Position.Z) < 0.01 and burst.Position.X >= 40 and math.abs(burst.Position.Y - 3.5) < 0.01, burst and tostring(burst.Position))
			end
			check("no + before the server answers", #popups == 0, #popups)
			-- the server's answers: mine pay, someone else's don't
			ev("take", "d1", 1, 77, 4500)
			ev("take", "d1", 2, 12, 9000)
			check("mine: +$4,500", #popups == 1 and popups[1] == "+$4,500", popups[1])
			check("total", M.total() == 4500)
			check("gone from the list", M.debugState().bags == 29, M.debugState().bags)
			-- one the server never answers comes back after a moment
			carPart.Position = Vector3.new(-500, 3, 0)
			local t1 = os.clock()
			while os.clock() - t1 < 1.9 do
				frames(2)
			end
			carPart.Position = Vector3.new(40 + 2 * 20 - 30, 3, 0)
			frames(3)
			task.wait(0.3)
			frames(3)
			check("unanswered bags are drawn again", M.debugState().drawn > 0, M.debugState().drawn)
			-- not in the world: nothing drawn; back: drawn again
			me.attrs.ClientMode = "Garage"
			frames(2)
			check("garage: none", M.debugState().drawn == 0 and folder:FindFirstChild("MoneyBag") == nil, #folder:GetChildren())
			me.attrs.ClientMode = "Driving"
			me.attrs.RaceState = "Racing"
			frames(2)
			check("race: none", M.debugState().drawn == 0)
			me.attrs.RaceState = nil
			me.attrs.TutorialActive = true
			frames(2)
			check("tutorial: none", M.debugState().drawn == 0)
			me.attrs.TutorialActive = nil
			frames(2)
			task.wait(0.3)
			frames(2)
			check("back in the world: drawn", M.debugState().drawn > 0)
			-- the end
			ev("end", "d1")
			frames(2)
			check("end: all gone", M.debugState().bags == 0 and M.debugState().drawn == 0 and M.debugState().id == "")
			-- joined mid-drop: the state's id, then the bags by sync
			syncAnswer = { id = "d2", from = clock - 50, untilT = clock + 100, bags = { { 5, 30, 3.5, 0, "big", clock - 20 }, { 6, 60, 3.5, 0, "small", clock - 10 } } }
			stateFolder.attrs.DropId = "d2"
			stateFolder.sig:fire()
			task.wait(0.1)
			check("joined mid-drop: synced", M.debugState().id == "d2" and M.debugState().bags == 2, M.debugState().bags)
			-- a bag of a drop never heard of: adopted
			syncAnswer = { id = "d3", bags = {} }
			ev("add", "d3", 1, 10, 3.5, 0, "mid", clock)
			task.wait(0.1)
			check("an unheard drop's bag: adopted", M.debugState().id == "d3" and M.debugState().bags == 1, M.debugState().bags)
			note("client: " .. (if opts.phone then "phone" else "pc") .. " pool " .. st.drawn .. ", mesh " .. tostring(mesh))
		end)
		world:Destroy()
		check("client ran", ok, err)
	end

	---------------------------------------------------------------------------------------
	-- the clock in the banner: the real UI/AdminBanner (from disk) with the real UIKit, a fake state and player
	if want.banner then
		local holder = Instance.new("Folder")
		holder.Name = "DropSimGui"
		holder.Parent = CoreGui
		local ok, err = pcall(function()
			local real = game:GetService("StarterPlayer").StarterPlayerScripts.UI
			local me = fakePlayer(77)
			me.attrs.ClientMode = "Driving"
			function me:WaitForChild()
				return holder
			end
			function me:FindFirstChildOfClass()
				return holder
			end
			local state = {}
			local tokens = { Config = {}, State = {}, DropConfig = {}, ProgressConfig = {} }
			local AAp = { WaitForChild = function(_, n) return tokens[n] end }
			local SharedP = { WaitForChild = function(_, n) return if n == "AdminAbuse" then AAp else tokens[n] end }
			local RSp = { WaitForChild = function(_, n) return SharedP end, Shared = SharedP }
			local fakeGame = {
				GetService = function(_, name)
					if name == "Players" then
						return { LocalPlayer = me }
					elseif name == "ReplicatedStorage" then
						return RSp
					end
					return game:GetService(name)
				end,
			}
			local RS = game:GetService("ReplicatedStorage")
			local mods = {
				[tokens.Config] = require(RS.Shared.AdminAbuse.Config),
				[tokens.State] = {
					FolderName = "AdminAbuseState",
					get = function(k) return state[k] end,
					cashMulti = function() return 1 end,
					cashLeft = function() return 0 end,
				},
				[tokens.DropConfig] = C,
				[tokens.ProgressConfig] = require(RS.Shared.ProgressConfig),
			}
			local fakeScript = {
				Parent = {
					WaitForChild = function(_, n) return real:WaitForChild(n) end,
					FindFirstChild = function(_, n) return if n == "UIController" or n == "CashChips" then nil else real:FindFirstChild(n) end,
				},
			}
			local env = setmetatable({
				game = fakeGame, script = fakeScript,
				require = function(tok) return mods[tok] or require(tok) end,
			}, { __index = getfenv() })
			local fn = assert(loadstring(get("src/Client/UI/AdminBanner.lua"), "AdminBanner"))
			setfenv(fn, env)
			local B = fn()
			B.debugHud = { getElement = function() return nil end }
			local function texts()
				local t = {}
				local g = holder:FindFirstChild("AdminBanner")
				local root = g and g:FindFirstChild("MoneyDrop", true)
				if root then
					for _, l in root:GetChildren() do
						if l:IsA("TextLabel") and l.Visible then
							table.insert(t, l.Text)
						end
					end
				end
				return table.concat(t, " | "), root
			end
			for _, dev in { { "pc", Vector2.new(1920, 1080) }, { "phone", Vector2.new(852, 393) } } do
				B.debugScreen = dev[2]
				local now = workspace:GetServerTimeNow()
				state.DropId, state.DropFrom, state.DropUntil = "", 0, 0
				me.attrs.DropCash = nil
				B.step()
				check(dev[1] .. " no drop: no clock", select(2, texts()) == nil)
				-- ordered, a film first: nothing yet
				state.DropId, state.DropFrom, state.DropUntil = "d1", now + 30, now + 210
				B.step()
				check(dev[1] .. " before its start: no clock", select(2, texts()) == nil)
				state.DropFrom, state.DropUntil = now - 10, now + 151
				B.step()
				local t = texts()
				check(dev[1] .. " on: name and time", t == "MONEY DROP | 2:31" or t == "MONEY DROP | 2:30", t)
				me.attrs.DropCash = 12450
				B.step()
				t = texts()
				check(dev[1] .. " collected shows", string.find(t, "+$12,450", 1, true) ~= nil, t)
				local _, root = texts()
				local sizes = {}
				for _, l in root:GetChildren() do
					if l:IsA("TextLabel") then
						table.insert(sizes, l.TextSize)
					end
				end
				note("banner " .. dev[1] .. ": " .. t .. " (text sizes " .. table.concat(sizes, " / ") .. ")")
				-- over: the total stays a moment, the time goes
				state.DropId, state.DropFrom, state.DropUntil = "", 0, 0
				B.step()
				t = texts()
				check(dev[1] .. " ended: the total stays", t == "MONEY DROP | +$12,450", t)
				local t0 = os.clock()
				while os.clock() - t0 < C.EndHold + 0.3 do
					task.wait(0.2)
				end
				B.step()
				check(dev[1] .. " after the hold: gone", select(2, texts()) == nil)
			end
		end)
		holder:Destroy()
		check("banner ran", ok, err)
	end

	table.insert(out, 1, ("drop_sim: %d ok, %d FAILED"):format(pass, fail))
	return table.concat(out, "\n")
end
