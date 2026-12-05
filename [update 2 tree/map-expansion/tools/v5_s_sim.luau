--!nocheck
-- tools/v5_s_sim.luau (V5 2026-11-28, GLIDERS: contract contracts/V5b_gliders_build.md, design reports/V5_design.md section 9 S,
-- builder S; Lune 0.10.5): JOB S's NEW RULES ON A FAKE WORLD. The staged modules as they are (fixes/stage_v5/src: Shared/Config,
-- Shared/SkydiveConfig, Shared/Skydive, Shared/AdminAbuse/SkyConfig, Services/SkydiveService, Lib/AdminSky, Services/
-- AdminAbuseService, the talk / accept part of Services/MissionService, the project's own GarageService), everything else faked.
-- The fake world is tools/a2_sky_sim.luau's (carried as tools/v5_s_a2sim.luau), the autopilot tools/v5_s_pilot.luau's.
--   "C:/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe" run tools/v5_s_sim.luau
--   (prints every failed check, the notes and the counts; exit code 1 on any failure)
--   G  the Glider rows; newProfile (the eleven old slots identical, no free glider); lookAttributes unchanged; the migration
--      (chute -> Classic owned and equipped; idempotent; nothing taken); owns / gliderOf; a buy through the real GarageService
--      (cash, owned, equipped; not enough cash; the chase's fine kept; equip unowned; the Admin row unbuyable)
--   N  no sale: needGlider from a pad (once per stop, no "offer", "buy" ignored), the glider a dive opens (SkyGlider); JETT's
--      talk with no sale and needGlider from an ACCEPT (MissionService's own onTalk / onAccept on fakes)
--   R  give() (once, saved, "skyGlider"; no lend left anywhere); AdminSky: CLASSIC to a member without one; marks 2 .. 18 by
--      rings, mark 10 never by a ring, paid by an islet landing with 20+, written before its reward, once; a miss keeps the
--      count; late landers after "time" / "stop" / "replaced" (paid on landing, skyOver after; a put-back, a leave, a lost
--      dive, MaxTime)
--   F  THE FREE DIVE: canBail in / out of the zone, every refusal (chase, race, tutorial, arrest, passenger, MONEY RUN, the
--      CIA run, a film), the air probe (and water), the car kept and not judged, no missionEvent, no ring, no Area, the world's
--      bounds, MaxTime, the judge, a claimed landing, a death: endFree on every end, never the far focus
--   S  the switch at any height with the 0.35 s debounce; noAuto (the server's and Shared/Skydive's step, markSwitch, d.floor)
--   P  commands.panel: the clamps, the order's ids, a non-admin refused, the CommandGap not used up
--   X  the Sfx table (29 rows, ids 0), the kinds' sounds, the Bounce / Free / Canopy / Judge / Cuts / Need / Shop numbers
--   B  the two map builders compile; their data (66b's need and lines; 81's boards, the zone's attributes, the kiosk)
--   Z  job S's files: compile, marked, --!strict kept, pre = src; the push rows cover every staged file
local process = require("@lune/process")
local luau = require("@lune/luau")
local H = require("./v2_host")
local P = require("./v5_s_pilot")
local A2 = H.WORK .. "fixes/stage_v5/"
H.ST = A2 .. "src/"
H.PRE = A2 .. "pre/src/"
local K, S = H.shared(H.ST)
local CONFIG = require("./v5_s_config")(H, H.ST .. "Shared/Config.lua") -- V5 2026-11-28
local V3, CF = H.Vector3, H.CFrame

local pass, fail = 0, 0
local fails = {}
local tally: { [string]: number } = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then ": " .. tostring(detail) else ""))
	end
end
local notes = {}
local function note(s: string)
	table.insert(notes, s)
end
local function near(a, b, e)
	return math.abs(a - b) <= (e or 1e-6)
end

-- SkyConfig with a given SkydiveConfig
local function loadSky(skydiveConfig)
	local scriptObj = { Name = "SkyConfig", Parent = { Parent = { WaitForChild = function(_, n) return { __name = n } end } } }
	local env = H.env({ script = scriptObj })
	env.require = function(tok)
		assert(tok.__name == "SkydiveConfig", "SkyConfig requires only SkydiveConfig")
		return skydiveConfig
	end
	return H.run(H.ST .. "Shared/AdminAbuse/SkyConfig.lua", env)
end
local SC = loadSky(K)
local EC = H.run(H.SRC .. "Shared/AdminAbuse/EventConfig.lua", H.env({ script = { Parent = { Parent = { FindFirstChild = function() return nil end } } } }))

---------------------------------------------------------------------------------------------------------------------
-- THE FAKE WORLD (C, D) (tools/v4_skydive_sim.luau's, with a Cars folder, seats and a state folder)
---------------------------------------------------------------------------------------------------------------------
local T = { now = 1000 }
local SERVER0 = 1764201600.25 - 1000
local queue = {}
local fakeOs = { clock = function() return T.now end, time = function() return math.floor(SERVER0 + T.now) end }
local fakeTask = {
	delay = function(s, fn, ...)
		table.insert(queue, { at = T.now + s, fn = fn, args = table.pack(...) })
	end,
	spawn = function(fn, ...) fn(...) end,
	defer = function(fn, ...) fn(...) end,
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
local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		local c = { Connected = true }
		function c:Disconnect()
			c.Connected = false
			local i = table.find(s.fns, fn)
			if i then
				table.remove(s.fns, i)
			end
		end
		return c
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			fn(...)
		end
	end
	return s
end
local registry = {}
local function inst(class: string, name: string?)
	local o = { ClassName = class, Name = name or class, attrs = {}, Parent = nil, Destroying = signal(), destroyed = false }
	table.insert(registry, o)
	function o:IsA(c)
		return c == class or (c == "BasePart" and (class == "Part" or class == "MeshPart")) or (c == "Instance")
	end
	function o:SetAttribute(k, v) self.attrs[k] = v end
	function o:GetAttribute(k) return self.attrs[k] end
	function o:GetChildren()
		local out = {}
		for _, x in registry do
			if x.Parent == self and not x.destroyed then
				table.insert(out, x)
			end
		end
		return out
	end
	function o:FindFirstChild(n)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.Name == n then
				return x
			end
		end
		return nil
	end
	function o:FindFirstChildOfClass(c)
		for _, x in registry do
			if x.Parent == self and not x.destroyed and x.ClassName == c then
				return x
			end
		end
		return nil
	end
	function o:GetDescendants()
		local out = {}
		local function walk(p)
			for _, x in registry do
				if x.Parent == p and not x.destroyed then
					table.insert(out, x)
					walk(x)
				end
			end
		end
		walk(self)
		return out
	end
	function o:Destroy()
		self.destroyed = true
		for _, x in self:GetDescendants() do
			x.destroyed = true
		end
		self.Parent = nil
	end
	return o
end
local FakeEnum = { RaycastFilterType = { Exclude = "Exclude", Include = "Include" }, Material = { Water = "Water", Sand = "Sand", Concrete = "Concrete" } }
local FakeRaycastParams = { new = function() return { FilterDescendantsInstances = {}, FilterType = "Exclude", IgnoreWater = false, RespectCanCollide = false } end }

local W = K.World
local players = {}
local Players = { PlayerRemoving = signal(), PlayerAdded = signal() }
function Players:GetPlayers()
	local out = {}
	for _, p in players do
		if p.Parent then
			table.insert(out, p)
		end
	end
	return out
end
local ws = inst("Workspace", "Workspace")
function ws:GetServerTimeNow() return SERVER0 + T.now end
local carsFolder = inst("Folder", "Cars")
carsFolder.Parent = ws
function ws:Raycast(origin, dir, params)
	local best = nil
	local function try(y, material, name)
		if origin.Y >= y and origin.Y + dir.Y <= y and (best == nil or y > best.Position.Y) then
			best = { Position = V3.new(origin.X, y, origin.Z), Material = material, Instance = { Name = name } }
		end
	end
	if S.bullDist(origin) <= K.Land.Islet.r then
		try(K.Land.Islet.top, "Sand", "Islet")
	end
	if math.abs(origin.X - W.Runway.x) <= W.Runway.half and origin.Z >= W.Runway.z0 and origin.Z <= W.Runway.z1 then
		try(W.Street, "Concrete", "Runway")
	end
	if math.abs(origin.X - 2033) <= 60 and math.abs(origin.Z - 4690) <= 60 then
		try(W.Street, "Concrete", "Street")
	end
	if not params.IgnoreWater then
		try(W.SeaY, "Water", "Terrain")
	end
	return best
end
local RSto = inst("ReplicatedStorage", "ReplicatedStorage")
local stateFolder = inst("Folder", "AdminAbuseState")
stateFolder.Parent = RSto
local assets = inst("Folder", "RoadsterAssets")
assets.Parent = RSto
local skyProps = inst("Folder", "SkyProps")
skyProps.Parent = assets
do -- the lifejacket template
	local m = inst("Model", "LifeJacket")
	local p = inst("MeshPart", "Part1")
	p.Size, p.CFrame = V3.new(2.12, 2.10, 1.16), CF.new(0, 0, 0)
	p.Parent = m
	local function setup(model)
		function model:ScaleTo() end
		function model:PivotTo(cf)
			for _, q in model:GetDescendants() do
				if q.ClassName == "MeshPart" then
					q.CFrame = cf
				end
			end
		end
		function model:Clone()
			local c = inst("Model", model.Name)
			for _, q in model:GetDescendants() do
				local x = inst(q.ClassName, q.Name)
				x.Size, x.CFrame = q.Size, q.CFrame
				x.Parent = c
			end
			setup(c)
			return c
		end
	end
	setup(m)
	m.Parent = skyProps
end
function RSto:WaitForChild(n)
	if n == "Shared" then
		return { WaitForChild = function(_, m)
			if m == "AdminAbuse" then
				return { WaitForChild = function(_, x) return { __aa = x } end }
			end
			return { __shared = m }
		end }
	end
	return self:FindFirstChild(n)
end
local net = { log = {}, handlers = {} }
local Net = {
	on = function(name, fn) net.handlers[name] = fn end,
	fire = function(player, name, ...) table.insert(net.log, { player = player, name = name, args = { ... } }) end,
}
local function sent(player, name, kind): { any }
	local out = {}
	for _, m in net.log do
		if m.player == player and m.name == name and m.args[1] == kind then
			table.insert(out, m.args[2] or true)
		end
	end
	return out
end
local notices = {}
local Notices = { tell = function(player, key) table.insert(notices, { player = player, key = key }) end }
local function noticed(player, key)
	local n = 0
	for _, m in notices do
		if m.player == player and m.key == key then
			n += 1
		end
	end
	return n
end
local profiles, cars, rides, missions = {}, {}, {}, {}
local grants = {} -- { player, kind, value, paidThen }
local DS = {}
function DS:get(p) return profiles[p] end
function DS:spendCash(p, n)
	if profiles[p].cash < n then
		return false
	end
	profiles[p].cash -= n
	return true
end
function DS:addCash(p, n, reason)
	profiles[p].cash += n
	table.insert(grants, { player = p, kind = "cash", value = n, reason = reason, paidThen = profiles[p].adminSky and profiles[p].adminSky.paid })
end
function DS:push(p) end
function DS:addSanitizer() end
local Shop = {}
function Shop:giveCrate(p, tier, n)
	table.insert(grants, { player = p, kind = "crate", value = tier, n = n, paidThen = profiles[p].adminSky and profiles[p].adminSky.paid })
	return tier ~= "Premium"
end
local function mkCar(p, pos, look)
	local ch = { Position = pos, CFrame = CF.lookAt(pos, pos + (look or V3.new(0, 0, 1))), AssemblyLinearVelocity = V3.new(0, 0, 0) }
	local car = inst("Model", "Roadster_" .. p.UserId)
	car.Parent = carsFolder
	car.PrimaryPart = ch
	car.attrs.Owner = p.UserId
	car.attrs.Paint = "red"
	local seat = inst("Seat", "PassengerSeat")
	seat.Parent = car
	cars[p] = car
	return car
end
local CSv = {}
local VS = { spawned = {} }
function VS:getCar(p) return cars[p] end
function VS:despawn(p)
	local c = cars[p]
	if c then
		CSv:vacate(c)
		c.Parent = nil
		c.destroyed = true
		cars[p] = nil
	end
end
function VS:spawn(p, ground)
	self:despawn(p)
	local c = mkCar(p, ground.Position + V3.new(0, 2.2, 0), ground.LookVector)
	table.insert(VS.spawned, { player = p, at = ground })
	return c
end
function CSv:isDriving(p) local r = rides[p] return r ~= nil and r.name == "DriverSeat" and r.car == cars[p] and r.car.Parent ~= nil end
function CSv:rideOf(p) local r = rides[p] return if r and r.car.Parent then r.car else nil end
function CSv:unseat(p)
	local r = rides[p]
	if r and r.name == "PassengerSeat" then
		local s = r.car:FindFirstChild("PassengerSeat")
		if s then
			s.Occupant = nil
		end
	end
	rides[p] = nil
end
function CSv:vacate(car)
	CSv.vacated = (CSv.vacated or 0) + 1
	for p, r in rides do
		if r.car == car then
			CSv:unseat(p)
		end
	end
end
function CSv:seat(p, car, name)
	rides[p] = { car = car, name = name or "DriverSeat" }
	if name == "PassengerSeat" then
		car:FindFirstChild("PassengerSeat").Occupant = "hum" .. p.UserId
	end
	return true
end
function CSv:root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
function CSv:placeBeside() end
local Chase = {}
function Chase:isChased(p) return (p.attrs.Heat or 0) > 0 end
function Chase:heatOf(p) return p.attrs.Heat or 0 end
function Chase:setMode(p) p.attrs.Heat = 0 end
local MS = { skydiveEvent = function(p, kind, data) table.insert(missions, { player = p, kind = kind, data = data }) end }
local RSv = { carry = function() return true end, uncarry = function() end, handBack = function() end }
local svcs = { DataService = DS, VehicleService = VS, CharacterService = CSv, ChaseService = Chase, MissionService = MS, RadioService = RSv, ShopService = Shop }
local hb = signal()
local function gameFake()
	return { GetService = function(_, n)
		if n == "Players" then
			return Players
		elseif n == "RunService" then
			return { Heartbeat = hb, IsStudio = function() return true end }
		elseif n == "ReplicatedStorage" then
			return RSto
		end
		return {}
	end }
end
local warns = {}
local function sdEnv()
	local scriptObj = {
		Name = "SkydiveService",
		Parent = {
			FindFirstChild = function(_, n) return if svcs[n] then { __svc = n } else nil end,
			Parent = { FindFirstChild = function(_, n) return if n == "Lib" then { FindFirstChild = function(_, m) return if m == "Notices" then { __lib = "Notices" } else nil end } else nil end },
		},
	}
	local env = H.env({
		script = scriptObj, os = fakeOs, task = fakeTask, Enum = FakeEnum, RaycastParams = FakeRaycastParams, workspace = ws,
		Instance = { new = function(class) return inst(class) end }, game = gameFake(),
	})
	env.warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end
	env.require = function(tok)
		if tok.__shared == "Net" then
			return Net
		elseif tok.__shared == "SkydiveConfig" then
			return K
		elseif tok.__shared == "Skydive" then
			return S
		elseif tok.__shared == "Config" then -- V5 2026-11-28: SkydiveService reads the Glider rows
			return CONFIG
		elseif tok.__svc then
			return svcs[tok.__svc]
		elseif tok.__lib then
			return Notices
		end
		error("require of " .. tostring(tok))
	end
	return env
end
local SD = H.run(H.ST .. "Server/Services/SkydiveService.lua", sdEnv())
svcs.SkydiveService = SD
SD:Init()
SD:Start()
assert(SD.lend == nil and SD.lentTo == nil and SD.buy == nil, "V5: SkydiveService still has lend / lentTo / buy")

local function loadAdminSky()
	local env = H.env({ script = { Name = "AdminSky" }, os = fakeOs, task = fakeTask, workspace = ws, game = gameFake() })
	env.warn = function(...) table.insert(warns, table.concat({ ... }, " ")) end
	env.require = function(tok)
		if tok.__aa == "SkyConfig" then
			return SC
		elseif tok.__shared == "SkydiveConfig" then
			return K
		end
		error("AdminSky require of " .. tostring(tok and (tok.__aa or tok.__shared)))
	end
	local Sky = H.run(H.ST .. "Server/Lib/AdminSky.lua", env)
	Sky.now = function() return SERVER0 + T.now end
	Sky.clock = function() return T.now end
	return Sky
end

local uid = 100
local JETT = V3.new(2033, W.Street + 3, 4690)
local function newCharacter(p, at)
	local char = inst("Model", "Character")
	local root = inst("Part", "HumanoidRootPart")
	root.Position, root.CFrame, root.AssemblyLinearVelocity, root.Anchored = at, CF.new(at), V3.new(0, 0, 0), false
	root.Parent = char
	local torso = inst("Part", "UpperTorso")
	torso.Size, torso.CFrame = V3.new(2, 1.6, 1), CF.new(at + V3.new(0, 1, 0))
	torso.Parent = char
	local hum = inst("Humanoid", "Humanoid")
	hum.Health = 100
	hum.Parent = char
	function char:PivotTo(cf) root.Position = cf.Position; root.CFrame = cf; torso.CFrame = cf end
	char.Parent = ws
	p.Character = char
	return char
end
local function mkPlayer(opts)
	opts = opts or {}
	uid += 1
	local p = inst("Player", "P" .. uid)
	p.UserId = uid
	p.Parent = Players
	p.CharacterRemoving = signal()
	function p:RequestStreamAroundAsync() end
	if opts.noChar ~= true then
		newCharacter(p, opts.at or JETT)
	end
	-- (V5 2026-11-28: a parachute = CLASSIC owned and equipped: the migration's result)
	profiles[p] = { cash = opts.cash or 0, skydive = { chute = opts.chute == true, dives = 0, best = 0, hint = false, seen = true },
		owned = { Glider = if opts.chute == true then { Classic = true } else {} }, equipped = { Glider = if opts.chute == true then "Classic" else nil } }
	table.insert(players, p)
	Players.PlayerAdded:Fire(p)
	return p
end
local function rootOf(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
-- THE SAFETY RULE, watched at every tick of C and D: the far focus ("film" / "hold") only on a HELD (anchored) body
local farOnFree = {} -- { "name phase focus" }
local function watchFocus()
	for _, p in players do
		local f = SD.focusOf(p)
		if f ~= nil then
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not (r and r.Anchored) or p.attrs.Skydive ~= nil then
				table.insert(farOnFree, ("%s %s %s"):format(p.Name, tostring(p.attrs.Skydive), f))
			end
		end
	end
end
local function tick(n: number?, sky: any?)
	for _ = 1, n or 1 do
		T.now += 0.1
		runDue()
		SD.tick(T.now)
		if sky then
			sky.step(0.1)
		end
		watchFocus()
	end
end
local function tickTo(t: number, sky: any?)
	while T.now < t - 1e-9 do
		tick(1, sky)
	end
end
local SKY_ATTRS = { "Skydive", "SkyPaint", "SkyIntro", "SkyCar", "SkyPad", "SkyArm", "SkyEvent", "SkyRings", "SkyPaid" }
local function leftOn(p): string
	local left = {}
	for _, a in SKY_ATTRS do
		if p.attrs[a] ~= nil then
			table.insert(left, a)
		end
	end
	local r = rootOf(p)
	if r and r.Anchored then
		table.insert(left, "anchored")
	end
	if p.ReplicationFocus ~= nil then
		table.insert(left, "focus")
	end
	return table.concat(left, ",")
end
-- a dive flown by the perfect pilot through the real judge, from the last "start" (rings: the judge's "ring" words)
local function dive(p, sky, stopAt)
	local root = rootOf(p)
	local st = sent(p, "Skydive", "start")
	local s0 = st[#st]
	local d = S.newDive(s0.pos, s0.vel, s0.look, true)
	local pilot = P.make(K, S, { V3 = V3, CF = CF, server0 = ws:GetServerTimeNow() - d.t, lag = 0, stick = 1, line = "easy" })
	local got = {}
	local seenMsgs = #net.log
	local steps, rings = 0, 0
	while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
		local inp, sw = pilot(d, got)
		if sw == "open" and S.canOpen(d) then
			S.open(d)
			net.handlers.Skydive(p, "open")
		end
		local was = d.phase
		S.step(d, inp, 1 / 60)
		if was == "fall" and d.phase == "canopy" and sw ~= "open" then
			net.handlers.Skydive(p, "open")
		end
		root.Position = d.p
		root.AssemblyLinearVelocity = d.v
		steps += 1
		if steps % 6 == 0 then
			tick(1, sky)
			for k = seenMsgs + 1, #net.log do
				local m = net.log[k]
				if m.player == p and m.name == "Skydive" and m.args[1] == "ring" then
					got[m.args[2].index] = true
					S.boost(d)
					rings += 1
				end
			end
			seenMsgs = #net.log
		end
		if stopAt and stopAt(d) then
			break
		end
		if steps > 60 * 700 then
			break
		end
	end
	return rings, d
end

---------------------------------------------------------------------------------------------------------------------
-- E  AdminAbuseService (real, on fakes; the staged file against today's)
---------------------------------------------------------------------------------------------------------------------
local function loadAAS(path: string, withSky: boolean, gap: number?)
	local E = { log = {}, t = 5000, sent = 1764000000, idN = 0, stamp = 1764000000000, profiles = {} }
	E.dataService = { get = function(_, p) return E.profiles[p] end }
	local function log(...)
		local parts = {}
		for _, v in { ... } do
			table.insert(parts, tostring(v))
		end
		table.insert(E.log, table.concat(parts, " "))
	end
	E.logf = log
	local folderAttrs = {}
	local folder = { Name = "", attrs = folderAttrs }
	function folder:SetAttribute(k, v) folderAttrs[k] = v end
	function folder:GetAttribute(k) return folderAttrs[k] end
	E.folder = folder
	local fakeInstance = { new = function(class)
		if class == "Folder" then
			return folder
		end
		return { SetAttribute = function() end }
	end }
	-- the Libs
	local function evLib(name)
		local L = { cur = nil }
		function L.active() return L.cur ~= nil and E.t < L.cur.untilT end
		function L.id() return L.cur and L.cur.id end
		function L.stop() log(name .. ".stop", L.cur and L.cur.id) L.cur = nil end
		function L.join() end
		function L.leave() end
		function L.ready(p, on) log(name .. ".ready", p.Name, on) end
		function L.bind() end
		function L.joinAll() end
		function L.closing() end
		function L.filmWide(id) log(name .. ".filmWide", id) end
		function L.filmSaid() return false end
		function L.filmStop() log(name .. ".filmStop") end
		return L
	end
	local AEv = evLib("Event")
	function AEv.start(id, from, untilT, opts)
		if AEv.cur and AEv.cur.id == id then
			return
		end
		if untilT <= E.t then
			return
		end
		log("Event.start", id, from, untilT, opts and opts.film)
		AEv.cur = { id = id, untilT = untilT }
	end
	local ARun = evLib("Run")
	function ARun.start(id, untilT, hold)
		log("Run.start", id, untilT, hold)
		ARun.cur = { id = id, untilT = untilT }
	end
	local ASky = evLib("Sky")
	function ASky.start(id, from, untilT, opts)
		if ASky.cur and ASky.cur.id == id then
			return
		end
		if untilT <= E.t then
			return
		end
		log("Sky.start", id, from, untilT, opts.cut, opts.press, opts.by)
		ASky.cur = { id = id, untilT = untilT }
	end
	E.event, E.run, E.sky = AEv, ARun, ASky
	local row = {}
	E.row = row
	local fakeSync = { new = function(opts)
		local s = { dispatch = opts.dispatch, log = {} }
		E.dispatch = opts.dispatch
		function s:start() end
		function s:debugPoll()
			local list = {}
			for _, p in row do
				table.insert(list, p)
			end
			table.sort(list, function(a, b) return a.Stamp > b.Stamp end)
			for _, p in list do
				opts.dispatch(table.clone(p), true)
			end
		end
		function s:publish(action, data, rows)
			E.idN += 1
			E.stamp += 1000
			local packet = { Id = ("P%03d"):format(E.idN), Sent = E.sent, Stamp = E.stamp, Action = action, Data = data }
			log("publish", action, packet.Id)
			opts.dispatch(packet, false)
			for key in rows or {} do
				row[key] = packet
			end
			return packet
		end
		return s
	end }
	E.packet = function(action, data, stampOff)
		E.idN += 1
		E.stamp += 1000
		return { Id = ("Q%03d"):format(E.idN), Sent = E.sent, Stamp = E.stamp + (stampOff or 0), Action = action, Data = data }
	end
	local libs = {
		AdminAbuseSync = fakeSync,
		AdminFreeze = { bind = function() end, holdChase = function() end, hold = function() end, release = function() end, releaseAll = function() log("Freeze.releaseAll") end },
		AdminFilmSet = { build = function() return { Parent = nil }, 0 end },
		AdminRun = ARun, AdminDrop = { bind = function() end, claim = function() end, sync = function() end, leave = function() end, active = function() return false end, id = function() return nil end, start = function() end, stop = function() end },
		AdminEvent = AEv, AdminSky = ASky,
		Notices = { tell = function(p, key) log("notice", p.Name, key) end },
	}
	local fakeConfig = {
		Panel = { { id = "message" }, { id = "rsvp" }, { id = "countdown" }, { id = "event" }, { id = "sky" } }, -- (V5: the panel's ids for commands.panel)
		Admins = { [1] = true }, openToAll = function() return false end, AdminGroup = nil, RowNews = 60, MessageMax = 200, CommandGap = gap or 0,
		Cine = { DropAfter = 8, TwinWindow = 3, LateWindow = 30, Grace = 5 }, Run = { Window = 3600 },
		cineSeconds = function(film) return if film and film.name == "drop" then 25.3 else 40 end,
		testTools = function() return false end, MaxCashMulti = 5, MaxBoostSeconds = 3600, MaxCountdownSeconds = 3600,
	}
	local films = { default = "chase", get = function(n) return if n == "chase" or n == "drop" then { name = n } else nil end }
	local shared = {
		Net = { on = function(name, fn) E["on_" .. name] = fn end, handle = function() end, fireAll = function(...) log("fireAll", ...) end, fire = function() end },
		ProgressConfig = { EventRsvp = { id = "8590722656526008980" } },
	}
	local aa = {
		Config = fakeConfig, State = { FolderName = "AdminAbuseState" }, CineFilms = films, DropConfig = { short = function(n) return tostring(n) end },
		EventConfig = { Film = { Name = "drop" }, Total = 300 }, SkyConfig = SC,
	}
	local scriptObj = {
		Name = "AdminAbuseService",
		Parent = {
			FindFirstChild = function(_, n) return if n == "DataService" then { __svcAAS = n } else nil end, -- (V5: the panel's profile)
			Parent = {
				WaitForChild = function(_, n) assert(n == "Lib") return { WaitForChild = function(_, m) return { __lib = m } end } end,
				Lib = { Notices = { __lib = "Notices" } },
			},
		},
	}
	local RS = { WaitForChild = function(_, n)
		assert(n == "Shared")
		return { WaitForChild = function(_, m)
			if m == "AdminAbuse" then
				return { WaitForChild = function(_, x) return { __aa = x } end }
			end
			return { __shared = m }
		end }
	end }
	local coros = {}
	local env = H.env({
		script = scriptObj, Instance = fakeInstance,
		workspace = { GetServerTimeNow = function() return E.t end, FindFirstChild = function() return nil end },
		os = { time = function() return E.sent end, clock = function() return E.t end },
		task = {
			spawn = function(fn, ...) local c = coroutine.create(fn) table.insert(coros, c) coroutine.resume(c, ...) end,
			wait = function() coroutine.yield() end,
			delay = function(s, fn, ...) log("delay", s) end,
			defer = function(fn, ...) fn(...) end,
		},
		game = {
			GetService = function(_, n)
				if n == "Players" then
					return { GetPlayers = function() return {} end, PlayerAdded = signal(), PlayerRemoving = signal() }
				elseif n == "ReplicatedStorage" then
					return RS
				elseif n == "RunService" then
					return { IsStudio = function() return true end, Heartbeat = signal() }
				end
				return {}
			end,
			BindToClose = function() end, PlaceId = 0, GameId = 0,
		},
		utf8 = utf8,
	})
	env.warn = function(...) log("warn", ...) end
	env.require = function(tok)
		if tok.__svcAAS then
			return E.dataService
		elseif tok.__lib then
			local m = libs[tok.__lib]
			assert(m ~= nil, "no fake Lib " .. tok.__lib)
			if tok.__lib == "AdminSky" then
				assert(withSky, "the pre file requires AdminSky")
			end
			return m
		elseif tok.__aa then
			assert(aa[tok.__aa] ~= nil, "no fake AA " .. tok.__aa)
			return aa[tok.__aa]
		elseif tok.__shared then
			assert(shared[tok.__shared] ~= nil, "no fake Shared " .. tok.__shared)
			return shared[tok.__shared]
		end
		error("require " .. tostring(tok))
	end
	local Service = H.run(path, env)
	Service:Init()
	Service:Start()
	E.svc = Service
	E.admin = { Name = "Admin", UserId = 1, SetAttribute = function() end, GetRankInGroup = function() return 0 end, DisplayName = "Admin" }
	E.cmd = function(...) Service.debug.command(E.admin, ...) end
	return E
end
---------------------------------------------------------------------------------------------------------------------
-- (V5) common helpers
---------------------------------------------------------------------------------------------------------------------
local loadConfig = require("./v5_s_config")
local PRECONFIG = loadConfig(H, H.PRE .. "Shared/Config.lua")
local function deepEq(a, b): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end
local function count(list, pred)
	local n = 0
	for _, x in list do
		if pred(x) then
			n += 1
		end
	end
	return n
end
local function codeOnly(s: string): string
	s = string.gsub(s, "%-%-%[(=*)%[.-%]%1%]", "")
	local out = {}
	for line in string.gmatch(s, "[^\n]+") do
		if not string.match(line, "^%s*%-%-") then
			table.insert(out, (string.gsub(line, "%-%-.*$", "")))
		end
	end
	return table.concat(out, "\n")
end
local function lastOf(list)
	return list[#list]
end

---------------------------------------------------------------------------------------------------------------------
-- G  THE GLIDERS: the rows, newProfile, the migration, owns / gliderOf, a buy through the real GarageService
---------------------------------------------------------------------------------------------------------------------
do
	local G = CONFIG.Cosmetics.Glider
	local want = {
		{ "Classic", 25000, "Epic", "ram" }, { "Dome", 28000, "Epic", "dome" }, { "Para", 32000, "Legendary", "para" }, { "Kite", 36000, "Legendary", "kite" },
		{ "Delta", 40000, "Legendary", "delta" }, { "Twin", 45000, "Legendary", "twin" }, { "Checker", 50000, "Legendary", "checker" },
		{ "Neon", 60000, "Legendary", "ram" }, { "Admin", nil, "Event", "admin" },
	}
	local okRows = type(G) == "table" and #G == #want
	for i, w in want do
		local r = G and G[i]
		if not r or r.id ~= w[1] or r.cost ~= w[2] or r.rarity ~= w[3] or r.style ~= w[4] or r.card ~= 0 or type(r.color) ~= "table" or type(r.accent) ~= "table" then
			okRows = false
		end
	end
	check("G the nine Glider rows in catalogue order: ids, prices, rarities, styles, card 0, colour + accent", okRows)
	check("G no row is default, a crate item, Robux or a pass; looks only (no stat)", count(G, function(r) return r.default ~= nil or r.crate ~= nil or r.robux ~= nil or r.pass ~= nil or r.stat ~= nil end) == 0)
	check("G CLASSIC costs SkydiveConfig.Shop.Price (the old parachute's)", G[1].cost == K.Shop.Price and K.Shop.Price == 25000)
	check("G the ADMIN GLIDER: event \"Ring Run event\" (shown only to its owner), no price", G[9].event == "Ring Run event" and G[9].cost == nil and CONFIG.ownedOnly(G[9]) == true
		and count(G, function(r) return CONFIG.ownedOnly(r) end) == 1)
	check("G NEON PULSE's palette gliderNeon { period 3.0, three colours }", G[8].anim == "gliderNeon" and CONFIG.AnimPalettes.gliderNeon and CONFIG.AnimPalettes.gliderNeon.period == 3.0
		and #CONFIG.AnimPalettes.gliderNeon.colors == 3 and CONFIG.animColor("gliderNeon", 1.2) ~= nil)
	check("G rarities follow the ladder (Epic under $30,000, Legendary from $30,000)", count(G, function(r)
		return r.cost ~= nil and ((r.cost < 30000 and r.rarity ~= "Epic") or (r.cost >= 30000 and r.rarity ~= "Legendary"))
	end) == 0)
	check("G Glider is NOT in Config.SlotOrder (never a car attribute)", table.find(CONFIG.SlotOrder, "Glider") == nil and deepEq(CONFIG.SlotOrder, PRECONFIG.SlotOrder))
	-- newProfile: the eleven old slots identical, the Glider empty
	local a, b = PRECONFIG.newProfile(), CONFIG.newProfile()
	local same = true
	for _, slot in PRECONFIG.SlotOrder do
		if not deepEq(a.owned[slot], b.owned[slot]) or a.equipped[slot] ~= b.equipped[slot] then
			same = false
		end
	end
	local bOwned, bEq = table.clone(b.owned), table.clone(b.equipped)
	bOwned.Glider, bEq.Glider = nil, nil
	check("G newProfile: the eleven old slots' owned / equipped identical to today's", same and deepEq(a.owned, bOwned) and deepEq(a.equipped, bEq))
	check("G newProfile: owned.Glider = {} and equipped.Glider = nil (no free CLASSIC)", type(b.owned.Glider) == "table" and next(b.owned.Glider) == nil and b.equipped.Glider == nil)
	local aRest, bRest = table.clone(a), table.clone(b)
	aRest.owned, aRest.equipped, bRest.owned, bRest.equipped = nil, nil, nil, nil
	check("G newProfile: every other field identical to today's", deepEq(aRest, bRest))
	check("G every old slot has a default row (the rule changes nothing for them)", (function()
		for _, slot in PRECONFIG.SlotOrder do
			local d = CONFIG.defaultItem(slot)
			if not d or d.default ~= true then
				return false
			end
		end
		return true
	end)())
	check("G defaultItem unchanged (Glider's first-row fallback still CLASSIC: newProfile alone refuses it)", CONFIG.defaultItem("Glider").id == "Classic")
	local eqs = { {}, { Paint = "Red", Wing = "Ducktail", Rims = "SkyRing", Glider = "Kite" }, PRECONFIG.newProfile().equipped }
	local lookSame = true
	for _, e in eqs do
		if not deepEq(PRECONFIG.lookAttributes(e), CONFIG.lookAttributes(e)) then
			lookSame = false
		end
	end
	check("G lookAttributes: the same car attributes as today's (a Glider equipped adds none)", lookSame)
	-- the migration
	local mig = SD.migrate
	local p1 = { skydive = { chute = true }, owned = { Glider = {}, Paint = { Red = true } }, equipped = { Paint = "Red" } }
	mig(p1)
	check("G migrate: the old parachute -> CLASSIC owned and equipped; chute kept; nothing else touched", p1.owned.Glider.Classic == true and p1.equipped.Glider == "Classic"
		and p1.skydive.chute == true and p1.owned.Paint.Red == true and p1.equipped.Paint == "Red")
	local snap = table.clone(p1.owned.Glider)
	mig(p1)
	mig(p1)
	check("G migrate: idempotent (three runs, the same)", deepEq(snap, p1.owned.Glider) and p1.equipped.Glider == "Classic")
	local p2 = { skydive = { chute = true }, owned = { Glider = { Kite = true } }, equipped = { Glider = "Kite" } }
	mig(p2)
	check("G migrate: an equipped glider that is owned stays equipped (CLASSIC added beside it)", p2.equipped.Glider == "Kite" and p2.owned.Glider.Classic == true and p2.owned.Glider.Kite == true)
	local p3 = { skydive = { chute = false }, owned = { Glider = { Twin = true, Para = true } }, equipped = { Glider = "Admin" } }
	mig(p3)
	check("G migrate: an equipped glider NOT owned -> the first owned in catalogue order (Para before Twin); nothing given", p3.equipped.Glider == "Para" and p3.owned.Glider.Classic == nil)
	local p4 = { skydive = { chute = false }, owned = { Glider = {} }, equipped = {} }
	mig(p4)
	check("G migrate: no parachute, no glider -> nothing owned, nothing equipped", next(p4.owned.Glider) == nil and p4.equipped.Glider == nil)
	local p5 = { skydive = { chute = true } }
	mig(p5)
	check("G migrate: a profile with no owned / equipped tables (a stand-in) gets them, CLASSIC in", p5.owned.Glider.Classic == true and p5.equipped.Glider == "Classic")
	local p6 = { skydive = { chute = false }, owned = { Glider = { Future = true } }, equipped = { Glider = "Future" } }
	mig(p6)
	check("G migrate: an unknown id (a newer build's) is kept owned, not equipped (none known owned)", p6.owned.Glider.Future == true and p6.equipped.Glider == nil)
	-- owns / gliderOf on the service
	local q = mkPlayer()
	check("G owns: no glider -> false; gliderOf nil", SD:owns(q) == false and SD.gliderOf(q) == nil)
	profiles[q].owned.Glider = { Twin = true, Dome = true }
	check("G owns: any row owned -> true; gliderOf (nothing equipped) = the first in catalogue order (Dome)", SD:owns(q) == true and SD.gliderOf(q) == "Dome")
	profiles[q].equipped = { Glider = "Twin" }
	check("G gliderOf = the equipped one when owned (Twin)", SD.gliderOf(q) == "Twin")
	profiles[q].equipped.Glider = "Neon"
	check("G gliderOf: an equipped glider not owned -> the first owned (Dome)", SD.gliderOf(q) == "Dome")
	profiles[q].owned.Glider = { Unknown = true }
	check("G owns: only an unknown id owned -> false", SD:owns(q) == false)
	-- the sanitizer registered by Init runs the migration (DataService's order: cosmetics first, then the sanitizers)
	local san = H.read(H.ST .. "Server/Services/SkydiveService.lua")
	check("G the sanitizer: profile.skydive cleaned, then migrate(profile)", string.find(san, "profile.skydive = sanitize(type(raw) == \"table\" and raw.skydive or nil)\n\t\t\tmigrate(profile)", 1, true) ~= nil)

	-- A BUY THROUGH THE REAL GarageService (the project's, unchanged) with the staged Config
	local gNet, gNotify, gNotice = {}, {}, {}
	local gProfiles = {}
	local gDS = {
		get = function(_, p) return gProfiles[p] end,
		spendCash = function(_, p, n)
			if gProfiles[p].cash < n then
				return false
			end
			gProfiles[p].cash -= n
			return true
		end,
		push = function(_, p) gProfiles[p].pushed = (gProfiles[p].pushed or 0) + 1 end,
	}
	local tokCfg, tokNet, tokDS, tokNot = { __g = "Config" }, { __g = "Net" }, { __g = "DS" }, { __g = "Notices" }
	local genv = H.env({
		script = { Parent = { DataService = tokDS, Parent = { Lib = { Notices = tokNot } } } },
		game = { GetService = function(_, n) return { WaitForChild = function(_, m) assert(m == "Shared") return { Config = tokCfg, Net = tokNet } end } end },
	})
	genv.require = function(tok)
		if tok == tokCfg then
			return CONFIG
		elseif tok == tokNet then
			return { on = function(name, fn) gNet[name] = fn end, fire = function(p, name, text) table.insert(gNotify, { p = p, name = name, text = text }) end }
		elseif tok == tokDS then
			return gDS
		elseif tok == tokNot then
			return { tell = function(p, key, n) table.insert(gNotice, { p = p, key = key, n = n }) end }
		end
		error("GarageService require")
	end
	local GS = H.run(H.SRC .. "Server/Services/GarageService.lua", genv)
	GS:Init()
	local function gp(cash, heat, fine)
		local p = { Name = "Buyer", UserId = 9, attrs = { Heat = heat, ChaseFine = fine } }
		function p:GetAttribute(k) return self.attrs[k] end
		local prof = CONFIG.newProfile()
		prof.cash = cash
		gProfiles[p] = prof
		return p, prof
	end
	local b1, pr1 = gp(30000)
	gNet.Buy(b1, "Glider", "Classic")
	check("G BUY Classic with $30,000: $25,000 spent, owned, equipped, pushed, \"CLASSIC EQUIPPED\"", pr1.cash == 5000 and pr1.owned.Glider.Classic == true and pr1.equipped.Glider == "Classic"
		and (pr1.pushed or 0) >= 1 and lastOf(gNotify) and lastOf(gNotify).text == "CLASSIC EQUIPPED")
	gNet.Buy(b1, "Glider", "Classic")
	check("G BUY Classic again: nothing spent (owned: just equipped)", pr1.cash == 5000)
	local b2, pr2 = gp(20000)
	gNet.Buy(b2, "Glider", "Dome")
	check("G BUY Sunset Dome with $20,000: refused (the notice cash), nothing owned", pr2.cash == 20000 and pr2.owned.Glider.Dome == nil and lastOf(gNotice).key == "cash")
	local b3, pr3 = gp(30000, 2, 10000)
	gNet.Buy(b3, "Glider", "Classic")
	check("G BUY in a chase: the fine kept back ($30,000 - $25,000 < the $10,000 fine: refused, the notice fine)", pr3.cash == 30000 and pr3.owned.Glider.Classic == nil
		and lastOf(gNotice).key == "fine")
	gNet.Equip(b2, "Glider", "Kite")
	check("G EQUIP a glider not owned: buyFirst, nothing equipped", lastOf(gNotice).key == "buyFirst" and pr2.equipped.Glider == nil)
	local b4, pr4 = gp(999999)
	gNet.Buy(b4, "Glider", "Admin")
	check("G BUY the ADMIN GLIDER: nothing (no price: an event's prize only)", pr4.cash == 999999 and pr4.owned.Glider.Admin == nil)
	gNet.Buy(b4, "Glider", "Neon")
	gNet.Equip(b4, "Glider", "Neon")
	check("G BUY + EQUIP Neon Pulse: $60,000, owned, equipped (the shop's own path)", pr4.cash == 999999 - 60000 and pr4.owned.Glider.Neon == true and pr4.equipped.Glider == "Neon")
	-- the server's gliderOf for that profile: what GarageService saved is what a dive opens
	local gq = mkPlayer()
	profiles[gq].owned, profiles[gq].equipped = pr4.owned, pr4.equipped
	check("G the bought, equipped Neon is the glider a dive opens (gliderOf)", SD.gliderOf(gq) == "Neon")
end

---------------------------------------------------------------------------------------------------------------------
-- N  NO SALE: needGlider from a pad, an intro, an ACCEPT; JETT's talk carries no sale (MissionService's own onTalk / onAccept)
---------------------------------------------------------------------------------------------------------------------
do
	-- the pad (the real SkydiveService)
	local p = mkPlayer({ cash = 99999 })
	local pad = K.Launch.Pads[1]
	local car = mkCar(p, pad.pos + V3.new(0, 2.2, 0), V3.new(0, 0, 1))
	CSv:seat(p, car, "DriverSeat")
	tick(15)
	check("N a car on pad 1 with no glider: the notice needGlider ONCE, no \"offer\" sent, no intro", noticed(p, "needGlider") == 1 and #sent(p, "Skydive", "offer") == 0
		and #sent(p, "Skydive", "intro") == 0)
	tick(30)
	check("N ... standing on: no second notice (once per stop)", noticed(p, "needGlider") == 1)
	net.handlers.Skydive(p, "buy")
	tick(2)
	check("N \"buy\" from the client: ignored (no cash taken, nothing owned)", profiles[p].cash == 99999 and next(profiles[p].owned.Glider) == nil)
	car.PrimaryPart.Position = pad.pos + V3.new(60, 2.2, 0)
	tick(3)
	car.PrimaryPart.Position = pad.pos + V3.new(0, 2.2, 0)
	tick(15)
	check("N off the pad and back: the notice again (a new stop)", noticed(p, "needGlider") == 2)
	profiles[p].owned.Glider.Kite = true
	car.PrimaryPart.Position = pad.pos + V3.new(60, 2.2, 0)
	tick(3)
	car.PrimaryPart.Position = pad.pos + V3.new(0, 2.2, 0)
	tick(15)
	check("N with a glider owned: the pad's intro (cut \"bounce\")", #sent(p, "Skydive", "intro") == 1 and sent(p, "Skydive", "intro")[1].cut == "bounce")
	tick(70)
	net.handlers.Skydive(p, "dive")
	tick(1)
	check("N the dive opens the owned glider: SkyGlider = Kite, start.glider = Kite", p.attrs.SkyGlider == "Kite" and lastOf(sent(p, "Skydive", "start")).glider == "Kite")
	SD.drop(p, "gone")
	check("N after the dive: SkyGlider cleared with SkyPaint", p.attrs.SkyGlider == nil and p.attrs.SkyPaint == nil)
	-- MissionService's onTalk / onAccept, cut out of the staged file and run on fakes
	local src = H.read(H.ST .. "Server/Services/MissionService.lua")
	local srcCode = codeOnly(src)
	local a0 = string.find(src, "local function onTalk(player: Player, npc: string): any", 1, true)
	local b0 = string.find(src, "-- A `direct` mission", 1, true)
	check("N MissionService: onTalk .. onAccept cut out", a0 ~= nil and b0 ~= nil and a0 < b0)
	check("N MissionService: the sale's code is gone (acceptSale, SD:buy, the card's price, Shop.Convo)", not string.find(srcCode, "acceptSale", 1, true) and not string.find(srcCode, "SD:buy(", 1, true)
		and not string.find(srcCode, "price = K.Shop.Price", 1, true) and not string.find(srcCode, "K.Shop.Convo", 1, true) and not string.find(srcCode, "\"buyFirst\"", 1, true))
	if a0 and b0 then
		local chunk = "local Config, Rules, sky, svc, notice, stateOf, talkCheck, record, start, offerFor, complete, script = ...\n" .. string.sub(src, a0, b0 - 1)
			.. "\nreturn { onTalk = onTalk, onAccept = onAccept }\n"
		local mNotices, started, intros = {}, {}, {}
		local owned = {}
		local fakeSD = {
			owns = function(_, pl) return owned[pl] == true end,
			intro = function(_, pl, from) table.insert(intros, { p = pl, from = from }) return true end,
		}
		local mConfig = {
			People = { jett = { name = "JETT" }, rosa = { name = "ROSA" } }, Hello = { jett = "jett_hello" },
			Missions = { leapoffaith = { giver = "jett", needs = "parachute", convo = { offer = "jett_offer", progress = "jett_progress", done = "jett_done" } },
				chiprun = { giver = "rosa", convo = { offer = "o", progress = "p", done = "d" } } },
			Convos = {},
		}
		local states = {}
		local function stateOf(pl)
			states[pl] = states[pl] or { active = nil, justDone = {}, intros = {}, offer = nil }
			return states[pl]
		end
		local Rules = { Offer = { Expire = 30, Chained = 10 }, Done = { Window = 20 }, canStart = function() return true end }
		local function offerFor(pl, st, npc)
			local id = if npc == "jett" then "leapoffaith" else "chiprun"
			st.offer = { id = id, npc = npc, at = os.clock(), extra = nil }
			return { offer = id, title = id }, nil, nil
		end
		local env = H.env({ os = fakeOs })
		local fn = luau.load(chunk, { debugName = "MissionService(talk)", environment = env })
		local M = fn(mConfig, Rules, function() return K end, function(n) return if n == "SkydiveService" then fakeSD else nil end,
			function(pl, key) table.insert(mNotices, { p = pl, key = key }) end, stateOf, function() return true, nil end, function() return { done = {}, last = {} } end,
			function(pl, st, id) table.insert(started, { p = pl, id = id }) return true end, offerFor, function() return 0, false end,
			{ Parent = { Parent = { Lib = { Notices = {} } } } })
		local who = { Name = "Talker" }
		local res = M.onTalk(who, "jett")
		check("N JETT's talk with no glider: his quest's offer as any giver's (no price, no title PARACHUTE, no sale card)", res.ok == true and res.offer == "leapoffaith"
			and res.price == nil and res.convo ~= "jett_sell" and res.title ~= "PARACHUTE")
		M.onAccept(who, "leapoffaith")
		check("N ACCEPT LEAP OF FAITH with no glider: the notice needGlider, nothing started, no intro", #mNotices == 1 and mNotices[1].key == "needGlider" and #started == 0 and #intros == 0)
		M.onAccept(who, K.Shop.OfferId)
		check("N an ACCEPT still carrying the old sale card's id, no glider: needGlider, nothing else", #mNotices == 2 and mNotices[2].key == "needGlider" and #started == 0)
		owned[who] = true
		M.onAccept(who, K.Shop.OfferId)
		check("N the old sale card's id WITH a glider: nothing at all", #mNotices == 2 and #started == 0 and #intros == 0)
		M.onTalk(who, "jett")
		M.onAccept(who, "leapoffaith")
		check("N ACCEPT LEAP OF FAITH with a glider: the quest starts and its intro (\"talk\")", #started == 1 and started[1].id == "leapoffaith" and #intros == 1 and intros[1].from == "talk")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- R  RING RUN: the gift (give), the ring marks, THE LANDING MARK, late landers (AdminSky on a fake skydive service)
---------------------------------------------------------------------------------------------------------------------
do
	-- give()
	local g = mkPlayer()
	local okG = SD:give(g, "Classic", "event")
	local gm = sent(g, "AdminAbuse", "skyGlider")
	check("R give: CLASSIC owned for good, equipped (none was), \"skyGlider\" { id, why = event }", okG == true and profiles[g].owned.Glider.Classic == true
		and profiles[g].equipped.Glider == "Classic" and #gm == 1 and gm[1].id == "Classic" and gm[1].why == "event")
	check("R give again: false, nothing sent twice (a row can't be owned twice)", SD:give(g, "Classic", "event") == false and #sent(g, "AdminAbuse", "skyGlider") == 1)
	profiles[g].equipped.Glider = "Classic"
	SD:give(g, "Dome", "event")
	check("R give with one equipped: owned, the equipped one kept", profiles[g].owned.Glider.Dome == true and profiles[g].equipped.Glider == "Classic")
	check("R give an unknown id: false, nothing", SD:give(g, "Nope", "event") == false and profiles[g].owned.Glider.Nope == nil)
	SD.onLeave(g)
	check("R a leave takes nothing away (no lend left anywhere)", profiles[g].owned.Glider.Classic == true and SD.lend == nil and SD.lentTo == nil)
	local srcs = {}
	for _, rel in { "Server/Lib/AdminSky.lua", "Server/Services/SkydiveService.lua", "Server/Services/MissionService.lua", "Server/Services/AdminAbuseService.lua" } do
		srcs[rel] = codeOnly(H.read(H.ST .. rel)) -- (comments left out)
	end
	check("R no lend / lentTo / buy / onBuy / \"offer\" left in the server's code", (function()
		for _, s in srcs do
			if string.find(s, "lend(", 1, true) or string.find(s, "lentTo", 1, true) or string.find(s, ":buy(", 1, true) or string.find(s, "onBuy", 1, true)
				or string.find(s, "\"offer\", {", 1, true) or string.find(s, "lent[", 1, true) then
				return false
			end
		end
		return true
	end)())

	-- AdminSky on a fake skydive service (isDiving by hand; owns / give the real service's)
	local divingSet = {}
	local fakeSD = {
		watch = function() return function() end end,
		isDiving = function(_, p) return divingSet[p] == true end,
		owns = function(_, p) return SD:owns(p) end,
		give = function(_, p, id, why) return SD:give(p, id, why) end,
		intro = function() return true end,
		introOf = function() return nil end,
		endIntro = function() end,
	}
	local Sky = loadAdminSky()
	local setAttrs = {}
	Sky.bind({ skydive = fakeSD, data = DS, shop = Shop, chase = Chase, net = Net, set = function(n, v) setAttrs[n] = v end })
	check("R AdminSky.bind: nothing lent is looked for (the fake has no lend)", fakeSD.lend == nil)
	-- members put straight in (their film seen: profile.adminSky.film = true for this event id)
	local press = SERVER0 + T.now
	local from = press + 1
	local untilT = from + SC.Total
	local function member(rings, paid, chute)
		local p = mkPlayer({ chute = chute })
		profiles[p].adminSky = { id = "L1", from = from, film = true, rings = rings, paid = paid, best = 0, dives = 0 }
		return p
	end
	local m6 = member(19, 8, true)
	local m7 = member(15, 0, true)
	local noGlider = member(0, 0, false)
	local late1 = member(25, 9, true)
	local late2 = member(22, 9, true)
	local late3 = member(30, 9, true)
	local late4 = member(21, 9, true)
	local notDiving = member(26, 9, true)
	-- the order the ADMIN GLIDER and the rims are written in: the record's paid at that moment
	local paidAt = {}
	local function watchOwned(p)
		local pr = profiles[p]
		pr.owned.Rims = pr.owned.Rims or {}
		for _, slot in { "Glider", "Rims" } do
			local real = pr.owned[slot]
			local proxy = setmetatable({}, {
				__index = real,
				__newindex = function(_, k, v)
					paidAt[p] = paidAt[p] or {}
					paidAt[p][slot .. "." .. k] = pr.adminSky.paid
					real[k] = v
				end,
				__iter = function() return next, real end,
			})
			pr.owned[slot] = proxy
		end
	end
	watchOwned(m6)
	Sky.start("L1", from, untilT, { cut = "run", press = press, by = 1 })
	check("R start: SkyGoal 20", setAttrs.SkyGoal == 20)
	Sky.step(0.25)
	check("R a member put straight in without a glider: CLASSIC given at their first step (\"skyGlider\")", SD:owns(noGlider) and #sent(noGlider, "AdminAbuse", "skyGlider") == 1
		and noGlider.attrs.SkyEvent == true)
	local rec6 = profiles[m6].adminSky
	check("R the step pays the ring marks reached but not paid (19 rings: marks to 9), never the landing's", rec6.paid == 9 and m6.attrs.SkyPaid == 9)
	Sky.onDive(m6, "ring", { index = 1 })
	check("R a ring to 20 (the goal): mark 10 is NOT paid by a ring (paid stays 9)", rec6.rings == 20 and rec6.paid == 9 and profiles[m6].owned.Glider.Admin == nil)
	Sky.onDive(m6, "ring", { index = 2 })
	Sky.onDive(m6, "ring", { index = 3 })
	check("R 22 rings: still 9 (only a landing pays the tenth)", rec6.paid == 9)
	local nPaid = #sent(m6, "AdminAbuse", "skyPaid")
	Sky.onDive(m6, "land", { rings = 22, enough = true })
	local pm = sent(m6, "AdminAbuse", "skyPaid")
	check("R an islet landing with 20+: mark 10 paid: rec.paid 10, skyPaid { 10, 10 }, the ADMIN GLIDER and the rims owned", rec6.paid == 10 and #pm == nPaid + 1
		and lastOf(pm).from == 10 and lastOf(pm).to == 10 and profiles[m6].owned.Glider.Admin == true and profiles[m6].owned.Rims.SkyRing == true and m6.attrs.SkyPaid == 10)
	check("R ... the mark WRITTEN BEFORE its reward (paid = 10 when the glider and the rims were written)", paidAt[m6] and paidAt[m6]["Glider.Admin"] == 10 and paidAt[m6]["Rims.SkyRing"] == 10)
	check("R ... the equipped glider kept (Classic was equipped: the Admin is owned beside it)", profiles[m6].equipped.Glider == "Classic")
	Sky.onDive(m6, "land", { rings = 25 })
	check("R a second landing: nothing more (once)", rec6.paid == 10 and #sent(m6, "AdminAbuse", "skyPaid") == nPaid + 1)
	local rec7 = profiles[m7].adminSky
	check("R 15 rings: marks to 7 at the step", rec7.paid == 7)
	Sky.onDive(m7, "land", { rings = 15 })
	check("R a landing with 15 (under the goal): nothing", rec7.paid == 7 and profiles[m7].owned.Glider.Admin == nil)
	Sky.onDive(m7, "putback", { why = "sea" })
	check("R a put-back keeps the count (rings never go down)", rec7.rings == 15 and rec7.paid == 7)
	-- THE END ("time"): late landers kept, the others' results at once
	for _, p in { late1, late2, late3, late4 } do
		divingSet[p] = true
	end
	T.now = untilT - SERVER0 + 0.5
	Sky.step(0.25)
	check("R the end (time): a member diving with 20+ and the landing not paid is a LATE LANDER: no skyOver yet, SkyEvent / SkyRings / SkyPaid kept",
		#sent(late1, "AdminAbuse", "skyOver") == 0 and late1.attrs.SkyEvent == true and late1.attrs.SkyRings == 25 and late1.attrs.SkyPaid == 9 and Sky.debug().late[late1] ~= nil)
	check("R ... not diving at the end: skyOver at once with what they have (no glider)", #sent(notDiving, "AdminAbuse", "skyOver") == 1 and lastOf(sent(notDiving, "AdminAbuse", "skyOver")).glider == nil
		and notDiving.attrs.SkyEvent == nil)
	check("R ... the member already paid: skyOver at once WITH glider = Admin", lastOf(sent(m6, "AdminAbuse", "skyOver")).glider == "Admin" and lastOf(sent(m6, "AdminAbuse", "skyOver")).paid == 10)
	Sky.onDive(late1, "ring", { index = 9 })
	check("R a late lander's ring after the end: never counted", profiles[late1].adminSky.rings == 25)
	Sky.onDive(late1, "land", { rings = 25 })
	local o1 = sent(late1, "AdminAbuse", "skyOver")
	check("R the late lander's islet landing: mark 10 paid, THEN skyOver (paid 10, glider Admin), nothing of the event left", profiles[late1].adminSky.paid == 10
		and profiles[late1].owned.Glider.Admin == true and #o1 == 1 and o1[1].paid == 10 and o1[1].glider == "Admin" and o1[1].why == "time"
		and late1.attrs.SkyEvent == nil and late1.attrs.SkyRings == nil and late1.attrs.SkyPaid == nil and Sky.debug().late[late1] == nil)
	Sky.onDive(late2, "putback", { why = "sea" })
	local o2 = sent(late2, "AdminAbuse", "skyOver")
	check("R a late lander put back (the sea): skyOver with what they have (paid 9, no glider), attributes cleared", #o2 == 1 and o2[1].paid == 9 and o2[1].glider == nil
		and profiles[late2].owned.Glider.Admin == nil and late2.attrs.SkyEvent == nil)
	divingSet[late3] = nil
	Sky.step(0.25)
	check("R a late lander no longer diving (the landing went unheard): skyOver at the next step", #sent(late3, "AdminAbuse", "skyOver") == 1 and late3.attrs.SkyEvent == nil)
	T.now += K.Judge.MaxTime + 1
	Sky.step(0.25)
	check("R a late lander past SkydiveConfig.Judge.MaxTime: skyOver with what they have", #sent(late4, "AdminAbuse", "skyOver") == 1 and lastOf(sent(late4, "AdminAbuse", "skyOver")).paid == 9
		and late4.attrs.SkyEvent == nil and next(Sky.debug().late) == nil)
	-- "stop" (the same rule) and a late lander who leaves
	local press2 = SERVER0 + T.now
	local from2, until2 = press2 + 1, press2 + 1 + SC.Total
	local s1 = mkPlayer({ chute = true })
	profiles[s1].adminSky = { id = "L2", from = from2, film = true, rings = 24, paid = 9, best = 0, dives = 0 }
	local s2 = mkPlayer({ chute = true })
	profiles[s2].adminSky = { id = "L2", from = from2, film = true, rings = 24, paid = 9, best = 0, dives = 0 }
	Sky.start("L2", from2, until2, { cut = "run", press = press2, by = 1 })
	Sky.step(0.25)
	divingSet[s1], divingSet[s2] = true, true
	Sky.stop()
	check("R STOP: late landers kept the same way (no skyOver yet)", #sent(s1, "AdminAbuse", "skyOver") == 0 and Sky.debug().late[s1] ~= nil)
	Sky.onDive(s1, "land", { rings = 24 })
	check("R ... a STOP's late lander landing: mark 10 paid, skyOver why stop with glider", profiles[s1].adminSky.paid == 10 and lastOf(sent(s1, "AdminAbuse", "skyOver")).why == "stop"
		and lastOf(sent(s1, "AdminAbuse", "skyOver")).glider == "Admin")
	s2.Parent = nil
	Sky.leave(s2)
	check("R a late lander who leaves: nothing sent, nothing left, out of the late list", #sent(s2, "AdminAbuse", "skyOver") == 0 and s2.attrs.SkyEvent == nil and Sky.debug().late[s2] == nil)
	-- a new event while a late lander's dive is under way: they join it only once that dive is over
	local press3 = SERVER0 + T.now
	local r1 = mkPlayer({ chute = true })
	profiles[r1].adminSky = { id = "L3", from = press3 + 1, film = true, rings = 20, paid = 9, best = 0, dives = 0 }
	Sky.start("L3", press3 + 1, press3 + 1 + SC.Total, { cut = "run", press = press3, by = 1 })
	Sky.step(0.25)
	divingSet[r1] = true
	Sky.start("L4", press3 + 2, press3 + 2 + SC.Total, { cut = "run", press = press3, by = 1 })
	check("R \"replaced\": the late lander is kept for the old event and NOT joined to the new one yet", Sky.debug().late[r1] ~= nil and Sky.state(r1) == nil
		and profiles[r1].adminSky.id == "L3")
	Sky.onDive(r1, "land", { rings = 20 })
	check("R ... their landing pays the OLD event's mark 10 (20 rings), skyOver why replaced", profiles[r1].owned.Glider.Admin == true
		and lastOf(sent(r1, "AdminAbuse", "skyOver")).why == "replaced")
	divingSet[r1] = nil
	r1.attrs.SkyEvent = nil
	Sky.step(0.25)
	check("R ... then they join the new event", Sky.state(r1) ~= nil and profiles[r1].adminSky.id == "L4")
	Sky.stop()
	Sky.step(0.25)
end

---------------------------------------------------------------------------------------------------------------------
-- F  THE FREE DIVE: canBail in / out of the zone, every refusal, bail, the judge, endFree
---------------------------------------------------------------------------------------------------------------------
do
	local nMissions = #missions
	local OVER_SEA = V3.new(8000, 300, 0) -- far outside JumpZone and the dive Area, over the open sea
	local function driver(opts)
		local p = mkPlayer({ chute = opts.chute ~= false, at = opts.at or OVER_SEA })
		local car = mkCar(p, opts.at or OVER_SEA, V3.new(0, 0, -1))
		car.PrimaryPart.AssemblyLinearVelocity = opts.vel or V3.new(0, -20, -120)
		CSv:seat(p, car, "DriverSeat")
		return p, car
	end
	local p, car = driver({})
	local ok, kind = SD:canBail(p, car)
	check("F out of the jump zone, in the air, a glider owned: canBail = (true, \"free\")", ok == true and kind == "free", tostring(kind))
	local np, ncar = driver({ chute = false })
	local okN, whyN = SD:canBail(np, ncar)
	check("F the same without a glider: (false, \"zone\") = today's EXIT, nothing read but owned.Glider (profile.skydive untouched)", okN == false and whyN == "zone")
	local function refusedBy(name, set, unset)
		local rp, rcar = driver({})
		set(rp, rcar)
		local okR = SD:canBail(rp, rcar)
		check("F a free dive refused " .. name .. " (today's EXIT)", okR == false)
		if unset then
			unset(rp, rcar)
		end
		SD.onLeave(rp)
	end
	refusedBy("in a chase (Heat)", function(rp) rp.attrs.Heat = 2 end)
	refusedBy("in a race", function(rp) rp.attrs.RaceState = "Racing" end)
	refusedBy("in the tutorial", function(rp) rp.attrs.TutorialActive = true end)
	refusedBy("cuffed", function(rp) rp.attrs.Cuffed = true end)
	refusedBy("with a passenger", function(_, rc) rc:FindFirstChild("PassengerSeat").Occupant = "someone" end)
	refusedBy("in MONEY RUN (AdminEvent)", function(rp) rp.attrs.AdminEvent = true end)
	refusedBy("in the CIA run (AdminRun)", function(rp) rp.attrs.AdminRun = true end)
	refusedBy("in a film (SkyIntro)", function(rp) rp.attrs.SkyIntro = 1 end)
	refusedBy("in an Admin Abuse film (AdminCine)", function(rp) rp.attrs.AdminCine = true end)
	refusedBy("not driving (a passenger's seat)", function(rp) rides[rp] = nil end)
	local gp, gcar = driver({ at = V3.new(2033, W.Street + 12, 4690) })
	local okGround = SD:canBail(gp, gcar)
	check("F 12 studs over a street (inside Free.AirProbe 16): refused (on the ground: today's EXIT)", okGround == false)
	local ap, acar = driver({ at = V3.new(2033, W.Street + 20, 4690) })
	check("F 20 studs over the same street: a free dive", (SD:canBail(ap, acar)) == true)
	local wp, wcar = driver({ at = V3.new(8000, 2, 0) })
	check("F 5 studs over the sea's water: a free dive (water counts as nothing)", (SD:canBail(wp, wcar)) == true)
	-- in the jump zone: today's course bail, unchanged
	local zp, zcar = driver({ at = V3.new(2000, 300, 5600), vel = V3.new(0, 0, 60) }) -- (not sinking: scanEdge leaves it)
	local okZ, kZ = SD:canBail(zp, zcar)
	check("F inside JumpZone: today's course bail (true, no \"free\")", okZ == true and kZ == nil)
	-- THE BAIL (a free dive): the body over the roof, the car kept
	profiles[p].owned.Glider.Dome = true
	profiles[p].equipped.Glider = "Dome"
	local ch = car.PrimaryPart
	local cf0, v0 = ch.CFrame, ch.AssemblyLinearVelocity
	local spawned0 = #VS.spawned
	local done = SD:bail(p, car)
	local st = lastOf(sent(p, "Skydive", "start"))
	local rootP = rootOf(p)
	local want = (cf0 * CF.new(K.Free.Out)).Position
	check("F bail (free): true; the body at the chassis's frame x Free.Out (over the roof), the car's velocity + Free.Up", done == true
		and (rootP.Position - want).Magnitude < 1e-6 and (rootP.AssemblyLinearVelocity - (v0 + V3.new(0, K.Free.Up, 0))).Magnitude < 1e-6)
	check("F the car is NOT despawned (it flies on empty), nothing spawned", cars[p] == car and car.destroyed ~= true and #VS.spawned == spawned0 and rides[p] == nil)
	check("F attributes: Skydive Fall, SkyPaint (the car's), SkyGlider = the equipped Dome, SkyFree", p.attrs.Skydive == "Fall" and p.attrs.SkyPaint == "red"
		and p.attrs.SkyGlider == "Dome" and p.attrs.SkyFree == true)
	check("F Net \"start\" { free = true, total = 0, need = 0, auto = false, glider }", st and st.free == true and st.total == 0 and st.need == 0 and st.auto == false and st.glider == "Dome")
	check("F never the far focus (the body's own); the vest on", p.ReplicationFocus == nil and SD.focusOf(p) == nil and p.Character:FindFirstChild("SkyVest") ~= nil)
	check("F no missionEvent for a free dive (the quest and RING RUN never hear it)", count(missions, function(m) return m.player == p end) == 0)
	check("F the dive state: free, its own car", SD.debug(p).free == true and SD.debug(p).count == 0)
	-- flown down through the real step, judged: no ring, no Area, no server auto-open; the sea: endFree
	local d = S.newDive(st.pos, st.vel, st.look, false)
	d.noAuto = true -- (the client's floor rule is D's; here the body free-falls to the sea)
	local steps, phases = 0, {}
	while p.attrs.Skydive == "Fall" or p.attrs.Skydive == "Canopy" do
		S.step(d, { move = V3.new(0, 0, -1), look = V3.new(0, 0, -1) }, 1 / 60)
		rootP.Position = d.p
		rootP.AssemblyLinearVelocity = d.v
		steps += 1
		if steps % 6 == 0 then
			tick(1)
			phases[p.attrs.Skydive or "nil"] = true
		end
		if steps > 60 * 120 then
			break
		end
	end
	local e = lastOf(sent(p, "Skydive", "end"))
	check("F flown outside the dive Area all the way (x 8,000): never put back for \"area\"; the server never opened it below 220", phases.Canopy == nil and e ~= nil
		and e.result ~= "area")
	check("F the touch-down (the sea): endFree: Net \"end\" { result = \"free\", where = \"sea\" }; no put-back fade, nothing placed", e and e.result == "free" and e.where == "sea"
		and #sent(p, "Mission", "fall") == 0 and #VS.spawned == spawned0)
	check("F after the end: Skydive / SkyPaint / SkyGlider / SkyFree cleared, the vest off, the focus the body's, the car still there",
		p.attrs.Skydive == nil and p.attrs.SkyPaint == nil and p.attrs.SkyGlider == nil and p.attrs.SkyFree == nil and p.Character:FindFirstChild("SkyVest") == nil
		and p.ReplicationFocus == nil and cars[p] == car and SD.debug(p) == nil)
	check("F no missionEvent at its end either", count(missions, function(m) return m.player == p end) == 0)
	check("F no ring counted on the way", count(sent(p, "Skydive", "ring"), function() return true end) == 0)
	-- the world's bounds (the Map's WorldMin / WorldMax): a free dive outside them just ends
	local mapF = inst("Folder", "Map")
	mapF.Parent = ws
	mapF.attrs.WorldMin, mapF.attrs.WorldMax = V3.new(-20000, -60, -20000), V3.new(7000, 960, 20000)
	local bp, bcar = driver({ at = V3.new(6990, 600, 0), vel = V3.new(150, 0, 0) })
	SD:bail(bp, bcar)
	local broot = rootOf(bp)
	for k = 1, 6 do
		broot.Position = broot.Position + V3.new(15, -11, 0)
		tick(1)
	end
	local eb = lastOf(sent(bp, "Skydive", "end"))
	check("F past WorldMax x: endFree \"bounds\" (the dive just ends where it is: no put-back)", eb and eb.result == "free" and eb.where == "bounds" and bp.attrs.Skydive == nil
		and #sent(bp, "Mission", "fall") == 0)
	check("F the bounds' y: only below (WorldMax y 960 is for cars: a body at 1,200 is in the world)", (function()
		local hp, hcar = driver({ at = V3.new(0, 1200, 0) })
		SD:bail(hp, hcar)
		tick(1)
		local inAir = hp.attrs.Skydive == "Fall"
		SD.drop(hp, "gone")
		return inAir
	end)())
	mapF.attrs.WorldMin, mapF.attrs.WorldMax = nil, nil
	-- the judge: a teleport, three samples in a row
	local jp, jcar = driver({ at = V3.new(8000, 900, 4000) })
	SD:bail(jp, jcar)
	local jroot = rootOf(jp)
	tick(1)
	for k = 1, 4 do
		jroot.Position = jroot.Position + V3.new(900, 0, 0)
		tick(1)
	end
	local ej = lastOf(sent(jp, "Skydive", "end"))
	check("F three implausible samples: endFree \"judge\" (no put-back)", ej and ej.result == "free" and ej.where == "judge" and jp.attrs.Skydive == nil and #VS.spawned == spawned0)
	-- the clock: Judge.MaxTime
	local tp, tcar = driver({ at = V3.new(8000, 900, 8000) })
	SD:bail(tp, tcar)
	T.now += K.Judge.MaxTime + 5
	SD.tick(T.now)
	local et = lastOf(sent(tp, "Skydive", "end"))
	check("F past Judge.MaxTime: endFree \"time\"", et and et.result == "free" and et.where == "time" and tp.attrs.Skydive == nil)
	-- a client's "land" with nothing under the body for a second: it ends there ("land")
	local lp, lcar = driver({ at = V3.new(-8000, 900, 0) })
	SD:bail(lp, lcar)
	tick(1)
	net.handlers.Skydive(lp, "land")
	T.now += 1.2
	SD.tick(T.now)
	local el = lastOf(sent(lp, "Skydive", "end"))
	check("F a touch-down the server's ray can't see (a roof's edge): \"land\" + 1 s = endFree \"land\"", el and el.result == "free" and el.where == "land" and lp.attrs.Skydive == nil)
	-- a death mid free dive: dropped, no missionEvent
	local dp, dcar = driver({ at = V3.new(8000, 900, -4000) })
	SD:bail(dp, dcar)
	dp.Character:FindFirstChildOfClass("Humanoid").Health = 0
	tick(1)
	check("F a death mid free dive: dropped, nothing left, no missionEvent", dp.attrs.Skydive == nil and dp.attrs.SkyFree == nil and count(missions, function(m) return m.player == dp end) == 0)
	check("F nobody's quest heard any of the free dives", #missions == nMissions)
	check("F the far focus never on a free body (every tick)", #farOnFree == 0, table.concat(farOnFree, "; "))
end

---------------------------------------------------------------------------------------------------------------------
-- S  THE SWITCH AT ANY HEIGHT; the debounce; noAuto (the server's and Shared/Skydive's)
---------------------------------------------------------------------------------------------------------------------
do
	local function courseDiver()
		local p = mkPlayer({ chute = true, at = V3.new(2000, 300, 5600) })
		local car = mkCar(p, V3.new(2000, 300, 5600), V3.new(0, 0, 1))
		car.PrimaryPart.AssemblyLinearVelocity = V3.new(0, -30, 60)
		CSv:seat(p, car, "DriverSeat")
		local ok = SD:bail(p, car)
		return p, ok
	end
	local p, ok = courseDiver()
	check("S a course dive from the jump zone (the old way in): started, not free, SkyGlider Classic", ok == true and SD.debug(p).free == false and p.attrs.SkyGlider == "Classic")
	local root = rootOf(p)
	root.Position = V3.new(2650, 10000, 3900)
	T.now += 0.5
	net.handlers.Skydive(p, "open")
	check("S \"open\" at y 10,000: TAKEN (any height)", p.attrs.Skydive == "Canopy" and SD.debug(p).noAuto == false)
	net.handlers.Skydive(p, "cut")
	check("S \"cut\" at once: refused (the debounce)", p.attrs.Skydive == "Canopy")
	T.now += 0.2
	net.handlers.Skydive(p, "cut")
	check("S \"cut\" 0.2 s on: refused (Cooldown 0.35 - SwitchSlack 0.1 = 0.25)", p.attrs.Skydive == "Canopy")
	T.now += 0.1
	net.handlers.Skydive(p, "cut")
	check("S \"cut\" 0.3 s on: taken (back to Fall)", p.attrs.Skydive == "Fall")
	root.Position = V3.new(2000, 100, 5600)
	T.now += 0.4
	net.handlers.Skydive(p, "open")
	check("S \"open\" at y 100: taken, and noAuto set (a hand switch under AutoOpenY)", p.attrs.Skydive == "Canopy" and SD.debug(p).noAuto == true)
	T.now += 0.4
	net.handlers.Skydive(p, "cut")
	check("S \"cut\" at y 100 (\"close at 100\"): taken (no floor any more)", p.attrs.Skydive == "Fall")
	root.Position = V3.new(2000, 90, 5600)
	SD.tick(T.now + 0.1)
	check("S a hand close under 220: the judge never opens it by itself again (still Fall at y 90)", p.attrs.Skydive == "Fall" and SD.debug(p).noAuto == true)
	SD.drop(p, "gone")
	local q = courseDiver()
	local qroot = rootOf(q)
	qroot.Position = V3.new(2000, 500, 5600)
	T.now += 0.5
	net.handlers.Skydive(q, "open")
	T.now += 0.4
	net.handlers.Skydive(q, "cut")
	check("S a hand open + close above 220: noAuto stays false", q.attrs.Skydive == "Fall" and SD.debug(q).noAuto == false)
	qroot.Position = V3.new(2000, 210, 5600)
	SD.tick(T.now + 0.1)
	check("S ... then under 220: the judge's fallback opens it by itself", q.attrs.Skydive == "Canopy")
	SD.drop(q, "gone")
	-- Shared/Skydive: the same rules for the client's step (markSwitch, d.floor, d.noAuto)
	local d = S.newDive(V3.new(2000, 400, 5600), V3.new(0, -110, 0), V3.new(0, 0, 1), false)
	check("S newDive: floor nil, noAuto false", d.floor == nil and d.noAuto == false)
	for _ = 1, 600 do
		S.step(d, nil, 1 / 60)
		if d.phase == "canopy" then
			break
		end
	end
	check("S hands off, no floor set: opens by itself at AutoOpenY 220 (the crossing found inside the step)", d.phase == "canopy" and math.abs(d.p.Y - 220) < 12, d.p.Y)
	local d2 = S.newDive(V3.new(2000, 600, 5600), V3.new(0, -110, 0), V3.new(0, 0, 1), false)
	d2.floor = 480
	for _ = 1, 600 do
		S.step(d2, nil, 1 / 60)
		if d2.phase == "canopy" then
			break
		end
	end
	check("S d.floor = 480 (60 over a deck at 420): opens by itself at 480", d2.phase == "canopy" and math.abs(d2.p.Y - 480) < 3, d2.p.Y)
	local d3 = S.newDive(V3.new(2000, 200, 5600), V3.new(0, -60, 0), V3.new(0, 0, 1), false)
	S.markSwitch(d3)
	check("S markSwitch at y 200 (under the floor 220): noAuto", d3.noAuto == true)
	for _ = 1, 120 do
		S.step(d3, nil, 1 / 60)
	end
	check("S ... and the step never opens it (still free fall at y < 200)", d3.phase == "fall" and d3.p.Y < 200)
	local d4 = S.newDive(V3.new(2000, 900, 5600), V3.new(0, -60, 0), V3.new(0, 0, 1), false)
	S.markSwitch(d4)
	check("S markSwitch at y 900 (over the floor): no noAuto", d4.noAuto == false)
	check("S canOpen at y 10,000 / canCut at y 100 after the Cooldown; not inside it", (function()
		local e = S.newDive(V3.new(0, 10000, 0), V3.new(0, -100, 0), nil, false)
		local a = S.canOpen(e)
		S.open(e)
		local b = S.canCut(e)
		e.t += 0.36
		e.p = V3.new(0, 100, 0)
		return a and not b and S.canCut(e)
	end)())
end

---------------------------------------------------------------------------------------------------------------------
-- P  THE ADMIN PANEL'S LAYOUT: commands.panel (the real AdminAbuseService)
---------------------------------------------------------------------------------------------------------------------
do
	local E = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true)
	local prof = {}
	E.profiles[E.admin] = prof
	local L = E.svc.panelLayout
	check("P panelLayout: a non-table -> nil (nothing written)", L(nil) == nil and L("x") == nil and L(5) == nil)
	E.cmd("panel", { ax = 2, ay = -1, k = 9, h = 50, order = { "message", "nope", "message", "countdown", 7 } })
	local a = prof.adminPanel
	check("P the admin's layout clamped and kept: ax 1, ay 0, k 1.6, h 120 (0 < h < 120 -> 120), order known ids only, no duplicate",
		a and a.ax == 1 and a.ay == 0 and a.k == 1.6 and a.h == 120 and #a.order == 2 and a.order[1] == "message" and a.order[2] == "countdown")
	E.cmd("panel", { ax = 0 / 0, ay = math.huge, k = -math.huge, h = 0, order = "x" })
	a = prof.adminPanel
	check("P NaN / inf -> the defaults (0.5, 0.5, 1), h 0 = every row, a bad order -> {}", a.ax == 0.5 and a.ay == 0.5 and a.k == 1 and a.h == 0 and #a.order == 0)
	E.cmd("panel", { ax = 0.25, ay = 0.75, k = 0.6, h = 9999 })
	check("P in range kept; h over 4000 -> 4000", prof.adminPanel.ax == 0.25 and prof.adminPanel.ay == 0.75 and prof.adminPanel.k == 0.6 and prof.adminPanel.h == 4000)
	local long = {}
	for i = 1, 60 do
		table.insert(long, "message")
	end
	E.cmd("panel", { order = long })
	check("P an order of 60 copies: one id kept", #prof.adminPanel.order == 1)
	local other = { Name = "Nobody", UserId = 777, SetAttribute = function() end, GetRankInGroup = function() return 0 end, DisplayName = "Nobody" }
	E.profiles[other] = {}
	local refused0 = E.svc.refused
	E.svc.debug.command(other, "panel", { ax = 0.1 })
	check("P a non-admin's \"panel\": refused (logged), nothing written", E.svc.refused == refused0 + 1 and E.profiles[other].adminPanel == nil)
	-- the panel's save never uses up the commands' CommandGap
	local G2 = loadAAS(H.ST .. "Server/Services/AdminAbuseService.lua", true, 5)
	G2.profiles[G2.admin] = {}
	G2.cmd("panel", { ax = 0.3 })
	G2.cmd("countdown", "stop")
	local n1 = count(G2.log, function(l) return l == "publish Countdown P001" end)
	G2.cmd("countdown", "stop")
	local n2 = count(G2.log, function(l) return string.find(l, "publish Countdown", 1, true) ~= nil end)
	check("P a command right after a panel save runs (the gap is not used up); a second command inside CommandGap does not (as today)", n1 == 1 and n2 == 1
		and G2.profiles[G2.admin].adminPanel.ax == 0.3)
end

---------------------------------------------------------------------------------------------------------------------
-- X  THE SOUND ROWS (SkydiveConfig.Sfx) and the ring kinds' sounds; THE BOUNCE TABLE; THE CANOPY / JUDGE / FREE NUMBERS
---------------------------------------------------------------------------------------------------------------------
do
	local NAMES = { "windFall", "windCanopy", "flutter", "gliderOpen", "gliderClose", "ringSoft", "ringSharp", "ringChain", "cloudBand", "landSoft", "landThud",
		"targetSting", "castleBoing", "castleAir", "whooshUp", "airBrake", "bounceLand", "vestRustle", "strapClick", "strapTug", "footstep", "doorOpen",
		"doorClose", "seatSettle", "engineStart", "revRun", "brakeStop", "windSky", "holdSting" }
	local LOOPS = { windFall = true, windCanopy = true, flutter = true, windSky = true }
	local n, bad = 0, {}
	for name, row in K.Sfx do
		n += 1
		if not table.find(NAMES, name) then
			table.insert(bad, "extra " .. name)
		elseif row.id ~= 0 or type(row.volume) ~= "number" or row.volume <= 0 or row.volume > 1 or row.pitch ~= 1 or row.start ~= 0 or row.loop ~= (LOOPS[name] == true) then
			table.insert(bad, name)
		end
	end
	check("X Sfx: the 29 rows of V5_sounds.md, every id 0, volume 0 .. 1, pitch 1, start 0, the four loops", n == 29 and #bad == 0, table.concat(bad, ","))
	local vols = { windFall = 0.6, windCanopy = 0.45, flutter = 0.5, gliderOpen = 0.9, gliderClose = 0.7, ringSoft = 0.7, ringSharp = 0.7, ringChain = 0.6, cloudBand = 0.6,
		landSoft = 0.8, landThud = 0.8, targetSting = 0.8, castleBoing = 1.0, castleAir = 0.6, whooshUp = 0.9, airBrake = 0.7, bounceLand = 0.8, vestRustle = 0.8,
		strapClick = 1.0, strapTug = 0.8, footstep = 0.7, doorOpen = 0.9, doorClose = 1.0, seatSettle = 0.7, engineStart = 0.9, revRun = 1.0, brakeStop = 0.8,
		windSky = 0.5, holdSting = 0.7 }
	check("X Sfx: every volume as V5_sounds.md's table", count(NAMES, function(nm) return K.Sfx[nm] == nil or K.Sfx[nm].volume ~= vols[nm] end) == 0)
	local want = { big = "ringSoft", easy = "ringSoft", breakout = "ringSoft", canopy = "ringSoft", slalom = "ringSharp", hard = "ringSharp", gate = "ringSharp",
		gap = "ringSharp", mover = "ringSharp", chain = "ringChain" }
	check("X Rings.Kinds: every kind's sfx (design D13) and a pitch; the chain +0.06 a ring", count(K.Rings.Kinds, function(k) return false end) == 0 and (function()
		for kind, s in want do
			local k = K.Rings.Kinds[kind]
			if not k or k.sfx ~= s or type(k.pitch) ~= "number" or k.pitch < 0.5 or k.pitch > 2 or K.Sfx[k.sfx] == nil then
				return false
			end
		end
		return K.Rings.Kinds.chain.pitchStep == 0.06
	end)())
	local B = K.Bounce
	check("X Bounce: the design's one table (Centre, Size, V -30, U 250, MinSpeed 30, MaxAngle 55, KickGap 0.3, SoftLand 18, SoftAcc 1260, SeeNear 45, SeeRise 150, Again 1.5)",
		B.Centre == V3.new(2000, 425.4, 5361.2) and B.Size == V3.new(30, 10, 6) and B.V == -30 and B.U == 250 and B.MinSpeed == 30 and B.MaxAngle == 55
		and B.KickGap == 0.3 and B.SoftLand == 18 and B.SoftAcc == 1260 and B.SeeNear == 45 and B.SeeRise == 150 and B.Again == 1.5)
	check("X Bounce.Centre on the castle's front face: Intro.Bouncer's footprint (z 5,361.2 .. 5,400)", math.abs(B.Centre.Z - (K.Intro.Bouncer.Centre.Z - 19.4)) < 0.01
		and B.Centre.X == K.Intro.Bouncer.Centre.X)
	check("X Free { AirProbe 16, Out (0, 4.7, -1), Up 8 }", K.Free.AirProbe == 16 and K.Free.Out == V3.new(0, 4.7, -1) and K.Free.Up == 8)
	check("X Canopy: no OpenMaxY / CutMinY, Cooldown 0.35, AutoOpenY 220, AutoOpenH 60; Judge.MaxTime 1500, no OpenSlack, SwitchSlack 0.1 (< Cooldown)",
		K.Canopy.OpenMaxY == nil and K.Canopy.CutMinY == nil and K.Canopy.Cooldown == 0.35 and K.Canopy.AutoOpenY == 220 and K.Canopy.AutoOpenH == 60
		and K.Judge.MaxTime == 1500 and K.Judge.OpenSlack == nil and K.Judge.SwitchSlack == 0.1 and K.Judge.SwitchSlack < K.Canopy.Cooldown)
	check("X the slowest honest glide by the design's sum (10,003 - 25) / BrakeDown + 25 / FlareDown <= MaxTime", (10003 - 25) / K.Canopy.BrakeDown + 25 / K.Canopy.FlareDown <= K.Judge.MaxTime)
	check("X Intro.Cuts: full 20.2, event 25.8, run 9, bounce 7, jets 6", math.abs(K.Intro.Cuts.full - 20.2) < 1e-9 and math.abs(K.Intro.Cuts.event - 25.8) < 1e-9
		and K.Intro.Cuts.run == 9 and K.Intro.Cuts.bounce == 7 and K.Intro.Cuts.jets == 6)
	check("X Mission.Need 20; Shop: Price 25,000 kept, no Convo / StartsQuest; OfferId kept (an old card's ACCEPT)", K.Mission.Need == 20 and K.Shop.Price == 25000 and K.Shop.Convo == nil
		and K.Shop.StartsQuest == nil and type(K.Shop.OfferId) == "string")
end

---------------------------------------------------------------------------------------------------------------------
-- B  THE TWO MAP BUILDERS (compile; their data read from the text)
---------------------------------------------------------------------------------------------------------------------
do
	local B66 = H.read(H.WORK .. "fixes/stage_v5/build/66b_quests_skydive.lua")
	local B81 = H.read(H.WORK .. "fixes/stage_v5/build/81_skydive_launch.lua")
	for name, s in { ["66b_quests_skydive.lua"] = B66, ["81_skydive_launch.lua"] = B81 } do
		local okC, err = pcall(luau.compile, s)
		check("B compiles: " .. name, okC, err)
	end
	-- 66b: the quest's row and JETT's lines, evaluated from the text
	local qa = string.find(B66, "local QUEST = {", 1, true)
	local qb = string.find(B66, "local PERSON = {", 1, true)
	local la = string.find(B66, "local LINES = {", 1, true)
	local lb = string.find(B66, "\n}\n", la, true)
	local okQ, Q = pcall(function()
		return luau.load(string.sub(B66, qa, qb - 1) .. "\nreturn { QUEST = QUEST, NEED_WORD = NEED_WORD, TOTAL = TOTAL }", { environment = H.env() })()
	end)
	local okL, LINES = pcall(function()
		return luau.load(string.sub(B66, la, lb + 2) .. "\nreturn LINES", { environment = H.env() })()
	end)
	check("B 66b: the QUEST row and LINES evaluate", okQ and okL, tostring(Q) .. " / " .. tostring(LINES))
	if okQ and okL then
		check("B 66b: need 20 = SkydiveConfig.Mission.Need, at most the course's 45; NEED_WORD twenty", Q.QUEST.need == 20 and Q.QUEST.need == K.Mission.Need and Q.QUEST.need <= Q.TOTAL
			and Q.TOTAL == #S.rings() and Q.NEED_WORD == "twenty" and Q.QUEST.needs == "parachute")
		local keys, all, wordsOk = {}, {}, true
		for _, row in LINES do
			table.insert(keys, row[1])
			for _, l in row[2] do
				table.insert(all, string.lower(l[1]))
				local w = select(2, string.gsub(l[1], "%S+", ""))
				if w < 4 or w > 16 or string.find(string.lower(l[1]), "tesla", 1, true) then
					wordsOk = false
				end
			end
		end
		local text = table.concat(all, " | ")
		check("B 66b: no jett_sell (the sale's lines gone); hello / offer / progress / done", table.concat(keys, ",") == "jett_hello,jett_offer,jett_progress,jett_done")
		check("B 66b: the lines hold \"twenty\", \"glider\", \"target\"; no \"parachute\", \"twenty-three\", \"ten\"", string.find(text, "twenty", 1, true) ~= nil
			and string.find(text, "glider", 1, true) ~= nil and string.find(text, "target", 1, true) ~= nil and not string.find(text, "parachute", 1, true)
			and not string.find(text, "twenty-three", 1, true) and not string.find(text, "%f[%a]ten%f[%A]"))
		check("B 66b: every line 4 .. 16 words, no brand", wordsOk)
		check("B 66b: its check reads the V5 numbers (need 20, no Shop.Convo, no jett_sell)", string.find(B66, "m.need == 20", 1, true) ~= nil
			and string.find(B66, "Sky.Shop.Convo == nil and Config.Convos.jett_sell == nil", 1, true) ~= nil)
	end
	-- 81: the boards, the zone's attributes = SkydiveConfig.Bounce, the kiosk's word
	local ba = string.find(B81, "local BOARD = {", 1, true)
	local bb = string.find(B81, "local KIOSK_WORD", 1, true)
	local okB, BD = pcall(function()
		return luau.load(string.sub(B81, ba, bb - 1) .. "\nreturn { BOARD = BOARD, FAR = BOARD_FAR, BOX = BOARD_BOX }", { environment = H.env({ V3 = V3.new }) })()
	end)
	check("B 81: the boards' offsets (0, 26, -7) / (0, 20, 0), MaxDistance 420, the 20 x 6 x 4 box", okB and BD.BOARD[1] == V3.new(0, 26, -7) and BD.BOARD[2] == V3.new(0, 20, 0)
		and BD.FAR == 420 and BD.BOX == V3.new(20, 6, 4), tostring(BD))
	local pad1 = K.Launch.Pads[1].pos
	if okB then
		local top = pad1.Y + BD.BOARD[1].Y - 2.25
		check("B 81: pad 1's board 7+ over the castle's top (y 436.3) and in front of it", top - (K.Intro.Bouncer.Centre.Y + 18.42 - K.Intro.Bouncer.Sink) > 7
			and pad1.Z + BD.BOARD[1].Z < K.Intro.Bouncer.Centre.Z - 19.4 - 20, ("bottom %.1f"):format(top))
	end
	local fa = string.find(B81, "local function bounceAttrs", 1, true)
	local fb = string.find(B81, "\nend\n", fa, true)
	local okF, attrs = pcall(function()
		return luau.load(string.sub(B81, fa, fb + 4) .. "\nreturn bounceAttrs(...)", { environment = H.env() })(K.Bounce)
	end)
	check("B 81: the bounce zone's attributes from SkydiveConfig.Bounce: LaunchV -30, LaunchU 250, LaunchTime 0, MaxAngle 55, MinSpeed 30, Kick, KickGap 0.3, SoftLand 18, SoftAcc 1260, Bounce castle",
		okF and attrs.LaunchV == -30 and attrs.LaunchU == 250 and attrs.LaunchTime == 0 and attrs.MaxAngle == 55 and attrs.MinSpeed == 30 and attrs.Kick == true
		and attrs.KickGap == 0.3 and attrs.SoftLand == 18 and attrs.SoftAcc == 1260 and attrs.Bounce == "castle", tostring(attrs))
	check("B 81: the zone laid as the design says (tag RaceLaunch, invisible, no collide / query / touch, LookVector +Z, set before parenting)",
		string.find(B81, 'z.CFrame = CFrame.lookAt(b.Centre, b.Centre + V3(0, 0, 1))', 1, true) ~= nil and string.find(B81, 'CS:AddTag(z, "RaceLaunch")', 1, true) ~= nil
		and string.find(B81, "z.CanCollide, z.CanQuery, z.CanTouch = false, false, false", 1, true) ~= nil and string.find(B81, "z.Transparency = 1", 1, true) ~= nil
		and (string.find(B81, "z.CFrame = ", 1, true) :: number) < (string.find(B81, "z.Parent = bf", 1, true) :: number))
	check("B 81: the kiosk's sign GLIDERS with TextWas, put back by undo; SkyBuild 5 (3 and 4 its own)", string.find(B81, 'local KIOSK_WORD, KIOSK_WAS = "GLIDERS", "PARACHUTES"', 1, true) ~= nil
		and string.find(B81, "local sign = kioskBack()", 1, true) ~= nil and string.find(B81, "return b == 3 or b == 4 or b == 5", 1, true) ~= nil)
	check("B 81: it refuses a pushed SkydiveConfig without the V5 Bounce block", string.find(B81, "the pushed SkydiveConfig / Skydive have no V5 blocks", 1, true) ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- Z  THE FILES: job S's staged files compile, are marked, --!strict kept, their pre = the project's src
---------------------------------------------------------------------------------------------------------------------
do
	for _, rel in { "Shared/Config.lua", "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/AdminAbuse/SkyConfig.lua", "Shared/NetDefs.lua", "Server/Services/SkydiveService.lua",
		"Server/Services/MissionService.lua", "Server/Services/AdminAbuseService.lua", "Server/Lib/AdminSky.lua" } do
		local s = H.read(H.ST .. rel)
		local okC, err = pcall(luau.compile, s)
		check("Z compiles: " .. rel, okC, err)
		check("Z marked V5 2026-11-28: " .. rel, string.find(s, "V5 2026-11-28", 1, true) ~= nil)
		check("Z --!strict kept: " .. rel, (string.sub(s, 1, 9) == "--!strict") == (string.sub(H.read(H.PRE .. rel), 1, 9) == "--!strict"))
		check("Z pre/src = the project's src (nothing moved under the stage): " .. rel, H.read(H.PRE .. rel) == H.read(H.SRC .. rel))
		check("Z no emoji / non-ASCII in: " .. rel, not string.find(s, "[\128-\255]"))
	end
	for _, rel in { "build/66b_quests_skydive.lua", "build/81_skydive_launch.lua" } do
		check("Z pre/build = the project's builder: " .. rel, H.read(H.WORK .. "fixes/stage_v5/pre/" .. rel) == H.read(H.WORK .. (string.gsub(rel, "^build/", ""))))
	end
	-- the push rows: every staged file of every job has a row; a row's file that is not there yet is noted (another job's
	-- unfinished new file)
	local fs = require("@lune/fs")
	local rows = H.read(H.WORK .. "fixes/stage_v5/push_rows.lua")
	local staged, missingRow = {}, {}
	local function walk(dir, rel)
		for _, name in fs.readDir(dir) do
			local full = dir .. name
			if fs.isDir(full) then
				walk(full .. "/", rel .. name .. "/")
			elseif string.sub(name, -4) == ".lua" then
				table.insert(staged, rel .. name)
				if not string.find(rows, '"' .. rel .. name .. '"', 1, true) then
					table.insert(missingRow, rel .. name)
				end
			end
		end
	end
	walk(H.ST, "")
	check(("Z push_rows.lua has a row for every staged file (%d)"):format(#staged), #missingRow == 0, table.concat(missingRow, ", "))
	local absent = {}
	for rel in string.gmatch(rows, '[%w%.]+", "([%w/]+%.lua)"%)') do
		if not fs.isFile(H.ST .. rel) then
			table.insert(absent, rel)
		end
	end
	note(("push rows whose staged file is not there (yet): %s"):format(if #absent == 0 then "none" else table.concat(absent, ", ")))
end

---------------------------------------------------------------------------------------------------------------------
for _, n in notes do
	print("   " .. n)
end
for _, f in fails do
	print("FAIL  " .. f)
end
local secs = {}
for _, s in { "G", "N", "R", "F", "S", "P", "X", "B", "Z" } do
	table.insert(secs, s .. " " .. (tally[s] or 0))
end
print(("v5_s_sim: %d passed, %d failed   (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
