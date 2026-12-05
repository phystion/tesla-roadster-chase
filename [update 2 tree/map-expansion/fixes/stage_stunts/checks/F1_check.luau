--!nocheck
-- fixes/stage_stunts/checks/F1_check.luau (contract F1, 2026-11-23; Lune 0.10.5, offline):
--   lune run F1_check.luau
-- THE REAL StuntService (today's src copy = stage_stunts/pre, and the staged one), the real Lib/AnyWall and the real
-- ChaseConfig / Config / DriveConfig, on a fake world: parts as boxes, workspace:Raycast = ray against boxes, a fake clock,
-- ChaseService:reward / ProgressionService:onReward as copies of their real rules (ChaseService.lua 623-675,
-- ProgressionService.lua 270-287). Car paths are drawn by formula (coasting on loops: Stick SurfaceGravity 0.35 x GravComp
-- 90; ballistic jumps at GravComp 90), sampled every 0.1 s like the server.
-- Also: the loop copies' GuideAxis against their segments, a model of Arcade's loop guide on a copy, the loop gates'
-- Window against coasting loop times, and the cash bucket's refusals.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local V3, RCF = roblox.Vector3, roblox.CFrame

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local STAGE = ROOT .. "[update 2 tree/map-expansion/fixes/stage_stunts/"
local SRC = { pre = STAGE .. "pre/src/Server/Services/StuntService.lua", post = STAGE .. "src/Server/Services/StuntService.lua" }

local fails, checks = 0, 0
local function ok(cond: boolean, what: string)
	checks += 1
	if not cond then
		fails += 1
		print("  FAIL: " .. what)
	end
end
local function f2(x) return string.format("%.2f", x) end

---------------------------------------------------------------------------------------------------------------------
-- a tiny DataModel
---------------------------------------------------------------------------------------------------------------------
local U -- the universe of one run: { all = {}, clock = 0, ... }
local Inst = {}
local IsA = {
	Part = { Part = true, BasePart = true, PVInstance = true, Instance = true },
	WedgePart = { WedgePart = true, BasePart = true, PVInstance = true, Instance = true },
	Model = { Model = true, PVInstance = true, Instance = true },
	Folder = { Folder = true, Instance = true },
	ModuleScript = { ModuleScript = true, Instance = true },
	Player = { Player = true, Instance = true },
	Service = { Instance = true },
}
local Methods = {}
local MT = {
	__index = function(o, k)
		if k == "Position" then
			local cf = rawget(o, "CFrame")
			return cf and cf.Position
		elseif k == "Parent" then
			return rawget(o, "_parent")
		end
		return Methods[k]
	end,
	__newindex = function(o, k, v)
		if k == "Parent" then
			local old = rawget(o, "_parent")
			if old then
				local i = table.find(old._ch, o)
				if i then table.remove(old._ch, i) end
			end
			rawset(o, "_parent", v)
			if v then table.insert(v._ch, o) end
			if U then U.dirty = true end
		else
			rawset(o, k, v)
		end
	end,
	__tostring = function(o) return o.Name end,
}
local function new(class: string, name: string, parent: any?, props: any?)
	local o = setmetatable({ ClassName = class, Name = name, _ch = {}, _attr = {}, _tags = {} }, MT)
	for k, v in props or {} do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	table.insert(U.all, o)
	return o
end
function Methods:Destroy()
	self.Parent = nil
end
function Methods:Clone()
	local c = new(self.ClassName, self.Name, nil)
	for k, v in self do
		if k ~= "_parent" and k ~= "_ch" and k ~= "_attr" and k ~= "_tags" and k ~= "ClassName" and k ~= "Name" then
			rawset(c, k, v)
		end
	end
	c._attr, c._tags = table.clone(self._attr), table.clone(self._tags)
	for _, ch in self._ch do
		ch:Clone().Parent = c
	end
	return c
end
function Methods:FindFirstChildOfClass(c)
	for _, ch in self._ch do
		if ch.ClassName == c then return ch end
	end
	return nil
end
function Methods:PivotTo(cf)
	local old = self:GetPivot()
	local T = cf * old:Inverse()
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame = T * d.CFrame end
	end
	rawset(self, "_pivot", cf)
end
function Methods:GetPivot()
	return rawget(self, "_pivot") or (self:GetBoundingBox())
end
function Methods:IsA(c) return (IsA[self.ClassName] or {})[c] == true end
function Methods:GetAttribute(k) return self._attr[k] end
function Methods:SetAttribute(k, v) self._attr[k] = v end
function Methods:GetAttributeChangedSignal() return { Connect = function() return {} end } end
function Methods:GetChildren() return table.clone(self._ch) end
function Methods:GetDescendants()
	local out = {}
	local function walk(o)
		for _, c in o._ch do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Methods:FindFirstChild(n)
	for _, c in self._ch do
		if c.Name == n then return c end
	end
	return nil
end
function Methods:WaitForChild(n)
	return assert(self:FindFirstChild(n), "WaitForChild " .. n .. " under " .. self.Name)
end
function Methods:IsDescendantOf(a)
	local p = self.Parent
	while p do
		if p == a then return true end
		p = p.Parent
	end
	return false
end
function Methods:GetFullName()
	local names, o = {}, self
	while o and o.ClassName ~= "DataModel" do
		table.insert(names, 1, o.Name)
		o = o.Parent
	end
	return table.concat(names, ".")
end
function Methods:GetBoundingBox()
	local lo, hi = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, d in self:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, s in { { 1, 1, 1 }, { 1, 1, -1 }, { 1, -1, 1 }, { 1, -1, -1 }, { -1, 1, 1 }, { -1, 1, -1 }, { -1, -1, 1 }, { -1, -1, -1 } } do
				local p = d.CFrame:PointToWorldSpace(V3.new(h.X * s[1], h.Y * s[2], h.Z * s[3]))
				lo, hi = lo:Min(p), hi:Max(p)
			end
		end
	end
	return RCF.new((lo + hi) / 2), hi - lo
end

local function part(parent, name, cf, size, opt)
	opt = opt or {}
	local p = new(opt.class or "Part", name, parent, {
		CFrame = cf, Size = size, CanCollide = opt.canCollide ~= false,
		AssemblyLinearVelocity = V3.zero, AssemblyAngularVelocity = V3.zero,
	})
	for _, t in opt.tags or {} do
		p._tags[t] = true
	end
	for k, v in opt.attrs or {} do
		p._attr[k] = v
	end
	return p
end

-- ray against an oriented box: (t in 0..1, local normal) or nil; a ray starting inside the box sees nothing (Roblox)
local function rayBox(o, d, p)
	local lo = p.CFrame:PointToObjectSpace(o)
	local ld = p.CFrame:VectorToObjectSpace(d)
	local h = p.Size / 2
	local tmin, tmax, nAxis, nSign = -math.huge, math.huge, nil, 0
	local L = { lo.X, lo.Y, lo.Z }
	local D = { ld.X, ld.Y, ld.Z }
	local H = { h.X, h.Y, h.Z }
	for i = 1, 3 do
		if math.abs(D[i]) < 1e-12 then
			if L[i] < -H[i] or L[i] > H[i] then return nil end
		else
			local t1, t2 = (-H[i] - L[i]) / D[i], (H[i] - L[i]) / D[i]
			local s = -1
			if t1 > t2 then t1, t2 = t2, t1; s = 1 end
			if t1 > tmin then tmin, nAxis, nSign = t1, i, s end
			if t2 < tmax then tmax = t2 end
			if tmin > tmax then return nil end
		end
	end
	if tmin < 0 or tmin > 1 or not nAxis then return nil end
	local n = ({ V3.xAxis, V3.yAxis, V3.zAxis })[nAxis] * nSign
	return tmin, p.CFrame:VectorToWorldSpace(n)
end

local seal
local function raycast(ws, origin, dir, params)
	if U.dirty and U.parts and #U.parts > 0 then seal() end
	local best, bt, bn = nil, math.huge, nil
	local skip = params and params.FilterDescendantsInstances or {}
	local include = params and params.FilterType == "Include"
	for _, p in U.parts do
		if p.Parent and (not params or not params.RespectCanCollide or p.CanCollide) then
			local listed = false
			for _, f in skip do
				if p == f or p:IsDescendantOf(f) then listed = true break end
			end
			if listed == include then
				local t, n = rayBox(origin, dir, p)
				if t and t < bt then best, bt, bn = p, t, n end
			end
		end
	end
	if not best then return nil end
	return { Instance = best, Position = origin + dir * bt, Normal = bn, Distance = dir.Magnitude * bt }
end

---------------------------------------------------------------------------------------------------------------------
-- one universe: services, the real modules, fakes
---------------------------------------------------------------------------------------------------------------------
local cache = {}
local function source(path)
	cache[path] = cache[path] or string.gsub(fs.readFile(path), "\r", "")
	return cache[path]
end

local function universe(which: string)
	U = { all = {}, clock = 1000, events = {}, counts = {}, heartbeat = nil, cash = 0 }
	local game = new("DataModel", "game", nil)
	local svcs = {}
	local function service(name)
		svcs[name] = svcs[name] or new("Service", name, game)
		return svcs[name]
	end
	U.game = game
	local ws = service("Workspace")
	U.ws, U.map, U.cars = ws, new("Folder", "Map", ws), new("Folder", "Cars", ws)
	ws.Raycast = function(self, o, d, params) return raycast(self, o, d, params) end
	local CS = service("CollectionService")
	CS.GetTagged = function(_, tag)
		local out = {}
		for _, o in U.all do
			if o._tags[tag] and o:IsDescendantOf(game) then table.insert(out, o) end
		end
		return out
	end
	CS.HasTag = function(_, o, tag) return o._tags ~= nil and o._tags[tag] == true end
	CS.GetInstanceAddedSignal = function() return { Connect = function() return {} end } end
	CS.GetInstanceRemovedSignal = CS.GetInstanceAddedSignal
	local Players = service("Players")
	Players.PlayerRemoving = { Connect = function() return {} end }
	U.player = new("Player", "P1", Players)
	Players.GetPlayers = function() return { U.player } end
	local RS = service("RunService")
	RS.Heartbeat = { Connect = function(_, fn) U.heartbeat = fn return {} end }
	local Rep = service("ReplicatedStorage")
	local Shared = new("Folder", "Shared", Rep)
	local SSS = service("ServerScriptService")
	local Services = new("Folder", "Services", SSS)
	local Lib = new("Folder", "Lib", SSS)
	game.GetService = function(_, n) return service(n) end

	local function mod(parent, name, path) return new("ModuleScript", name, parent, { _path = path }) end
	mod(Shared, "ChaseConfig", ROOT .. "src/Shared/ChaseConfig.lua")
	mod(Shared, "Config", ROOT .. "src/Shared/Config.lua")
	mod(Shared, "DriveConfig", ROOT .. "src/Shared/DriveConfig.lua")
	mod(Lib, "AnyWall", ROOT .. "src/Server/Lib/AnyWall.lua")
	local stunt = mod(Services, "StuntService", SRC[which])

	local loaded = {}
	local env
	local function req(m)
		if m._fake then return m._fake end
		if loaded[m] == nil then
			local fn = luau.load(source(m._path), { debugName = m.Name, environment = env(m) })
			loaded[m] = fn()
		end
		return loaded[m]
	end
	local RaycastParams = { new = function() return { FilterDescendantsInstances = {}, RespectCanCollide = false } end }
	local Enum = { RaycastFilterType = { Exclude = "Exclude", Include = "Include" } }
	local fakeOs = setmetatable({ clock = function() return U.clock end }, { __index = os })
	env = function(script)
		return setmetatable({
			game = game, workspace = ws, script = script, require = req, Vector3 = V3, CFrame = RCF,
			RaycastParams = RaycastParams, Enum = Enum, os = fakeOs, Color3 = roblox.Color3,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, ColorSequence = roblox.ColorSequence, Vector2 = roblox.Vector2,
			Random = roblox.Random or Random,
		}, { __index = _G })
	end
	local CC = req(Shared:FindFirstChild("ChaseConfig"))
	U.CC = CC
	local R = CC.Rewards
	-- fakes: ChaseService:reward = ChaseService.lua 623-675 (free roam; pass multiplier 1), ProgressionService:onReward =
	-- ProgressionService.lua 270-287
	local PG = {}
	local STUNT_METRIC = { ["LOOP"] = "loops", ["WALL RIDE"] = "wallrides" }
	local function record(m) U.counts[m] = (U.counts[m] or 0) + 1 end
	function PG:onReward(_p, kind, extra)
		if kind == "Stunt" then
			local name = type(extra) == "table" and extra.name or ""
			if name ~= "AIR ROLL" and name ~= "RING" then record("stunts") end
			local m = STUNT_METRIC[name]
			if m then record(m) end
		end
	end
	local CSv = { bucket = R.CashBucket, bucketAt = U.clock }
	U.chase = CSv
	function CSv:carOf() return U.car end
	function CSv:reward(player, kind, cash, extra)
		if not player.Parent or type(cash) ~= "number" or cash ~= cash or cash <= 0 then return 0 end
		local t = U.clock
		self.bucket = math.min(R.CashBucket, self.bucket + (t - self.bucketAt) * R.CashRefill)
		self.bucketAt = t
		if self.bucket < cash then return 0 end
		self.bucket -= cash
		local paid = math.floor(cash * R.FreeRoamRate * 1 * CC.MoneyScale + 0.5)
		if paid <= 0 then return 0 end
		U.cash += paid
		local evt = { type = kind, cash = paid, base = cash }
		for k, v in extra or {} do evt[k] = v end
		table.insert(U.events, evt)
		PG:onReward(player, kind, extra)
		return paid
	end
	mod(Services, "ChaseService")._fake = CSv
	mod(Services, "ProgressionService")._fake = PG
	mod(Services, "CharacterService")._fake = { isDriving = function() return true end }
	mod(Services, "VehicleService")._fake = {}
	mod(Shared, "Net")._fake = { fire = function(_p, name, evt) if name == "Event" then table.insert(U.events, evt) end end }

	-- the car
	local car = new("Model", "Car", U.cars)
	local ch = part(car, "Chassis", RCF.new(0, -500, 0), V3.new(7, 2, 15))
	car.PrimaryPart = ch
	U.car, U.ch = car, ch

	local S = req(stunt)
	S:Init()
	S:Start()
	U.parts = {}
	return S
end

-- after the world is built: the list of parts the rays see
function seal()
	U.dirty = false
	U.parts = {}
	for _, o in U.all do
		if o:IsA("BasePart") and o:IsDescendantOf(U.game) then table.insert(U.parts, o) end
	end
end

-- the car's frame from its forward and up
local function frame(pos, fwd, up)
	fwd = fwd.Unit
	local right = fwd:Cross(up).Unit
	local up2 = right:Cross(fwd).Unit
	return RCF.fromMatrix(pos, right, up2, -fwd)
end
-- drive a list of samples { cf, vel, flying? } at 0.1 s
local function drive(samples)
	for _, s in samples do
		U.ch.CFrame = s.cf
		U.ch.AssemblyLinearVelocity = s.vel
		U.ch.AssemblyAngularVelocity = s.ang or V3.zero
		U.car._attr.Flying = s.flying or nil
		U.clock += 0.1
		U.heartbeat(0.1)
	end
end
-- a straight run on flat ground (y = top) from a to b at speed v
local function straight(out, a, b, v, top)
	local d = b - a
	local n = math.max(1, math.floor(d.Magnitude / (v * 0.1)))
	for i = 1, n do
		local p = a + d * (i / n)
		table.insert(out, { cf = frame(V3.new(p.X, top + 2.2, p.Z), d, V3.yAxis), vel = d.Unit * v })
	end
end
local function stuntNames()
	local list = {}
	for _, e in U.events do
		if e.type == "Stunt" then table.insert(list, (e.name or "?") .. (if e.capped then "(capped)" else "")) end
	end
	return table.concat(list, ", ")
end
local function countOf(name)
	local n = 0
	for _, e in U.events do
		if e.type == "Stunt" and e.name == name then n += 1 end
	end
	return n
end

---------------------------------------------------------------------------------------------------------------------
-- the pieces (formulas of build/map/stunts.lua and citystunts.lua)
---------------------------------------------------------------------------------------------------------------------
local TOP = 0.4
local LOOP = { x0 = 1080, z0 = 250, R = 55, W = 66, SHIFT = 80, SEG = 72 }
local function loopP(phi) return V3.new(LOOP.x0 + LOOP.SHIFT * phi / (2 * math.pi), TOP + LOOP.R * (1 - math.cos(phi)), LOOP.z0 + LOOP.R * math.sin(phi)) end
local function loopN(phi) return V3.new(0, math.cos(phi), -math.sin(phi)) end
local function loopT(phi) return V3.new(LOOP.SHIFT / (2 * math.pi), LOOP.R * math.sin(phi), LOOP.R * math.cos(phi)).Unit end
-- the segments' frames and axes (stunts.lua 95-108), in the original's place
local function loopSegments()
	local list = {}
	for k = 0, LOOP.SEG - 1 do
		local p0, p1 = (k / LOOP.SEG) * 2 * math.pi, ((k + 1) / LOOP.SEG) * 2 * math.pi
		local mid = (p0 + p1) / 2
		local chord = loopP(p1) - loopP(p0)
		local run = V3.new(0, chord.Y, chord.Z)
		local up = loopN(mid)
		local cf = RCF.fromMatrix((loopP(p0) + loopP(p1)) / 2 - up, run.Unit:Cross(up).Unit, up, -run.Unit)
		table.insert(list, { cf = cf, size = V3.new(LOOP.W * chord.Magnitude / run.Magnitude + math.abs(chord.X) + 0.06, 2, run.Magnitude + 0.7), axis = chord.Unit, mid = mid })
	end
	return list
end
-- a loop model under parent, moved by T; axes: "stale" (the original's world value, as 61 left them), "turned" (74's)
local function buildLoop(parent, T, axes)
	local m = new("Model", "Loop", parent)
	m._pivot = T * RCF.new(1120, 55, 265)
	for _, s in loopSegments() do
		local a = if axes == "turned" then T:VectorToWorldSpace(s.axis) else s.axis
		part(m, "LoopSegment", T * s.cf, s.size, { tags = { "Stick" }, attrs = { GuideAxis = a } })
	end
	part(m, "Runway", T * RCF.new(LOOP.x0, TOP - 0.5, LOOP.z0 - 70), V3.new(LOOP.W, 1, 141), {})
	part(m, "Runway", T * RCF.new(LOOP.x0 + LOOP.SHIFT, TOP - 0.5, LOOP.z0 + 85), V3.new(LOOP.W, 1, 171), {})
	return m
end
local function loopGates(folder, T)
	local W = LOOP.W
	local list = {
		{ RCF.new(LOOP.x0, 12, LOOP.z0 - 40), V3.new(W + 6, 24, 10) },
		{ RCF.new(LOOP.x0 + LOOP.SHIFT / 2, TOP + 2 * LOOP.R - 6, LOOP.z0), V3.new(W + 6, 22, 34) },
		{ RCF.new(LOOP.x0 + LOOP.SHIFT, 12, LOOP.z0 + 40), V3.new(W + 6, 24, 10) },
	}
	for i, g in list do
		part(folder, "Gate" .. i, T * g[1], g[2], { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "Loop", Order = i, Reward = 150, Window = 5 } })
	end
end
local function ground(x, z)
	part(U.map, "Ground", RCF.new(x, TOP - 1, z), V3.new(4000, 2, 4000), {})
end
-- a loop ride, coasting: v0 at the foot; phiMax < 2 pi = stalls there and slides back; drop = falls off at the top
local SG = 0.35 * 90
local function loopRide(v0, T, opt)
	opt = opt or {}
	local out = {}
	local function add(pos, fwd, up, v)
		table.insert(out, { cf = T * frame(pos, fwd, up), vel = T:VectorToWorldSpace(fwd.Unit * v), ang = V3.zero })
	end
	for z = LOOP.z0 - 260, LOOP.z0 - 1, v0 * 0.1 do
		add(V3.new(LOOP.x0, TOP + 2.2, z), V3.zAxis, V3.yAxis, v0)
	end
	local L1 = math.sqrt(LOOP.R ^ 2 + (LOOP.SHIFT / (2 * math.pi)) ^ 2)
	local phi, dir = 0, 1
	local phiMax = opt.phiMax or 2 * math.pi
	local function speed(p) return math.sqrt(math.max(0, v0 ^ 2 - 2 * SG * LOOP.R * (1 - math.cos(p)))) end
	while true do
		local v = math.max(speed(phi), 4)
		phi += dir * v * 0.1 / L1
		if dir > 0 and phi >= phiMax then
			if opt.drop then
				-- falls off the top: drops straight down, turned upright, moving the way the car went over the top (-Z here)
				local p = loopP(phi) + loopN(phi) * 2.2
				local vt = speed(phi)
				local y, vy = p.Y, 0
				local z = p.Z
				while y > TOP + 2.2 do
					vy -= 90 * 0.1
					y += vy * 0.1
					z -= vt * 0.1
					add(V3.new(p.X, math.max(y, TOP + 2.2), z), -V3.zAxis, V3.yAxis, vt)
				end
				for _ = 1, 6 do
					z -= vt * 0.1
					add(V3.new(p.X, TOP + 2.2, z), -V3.zAxis, V3.yAxis, vt)
				end
				return out
			end
			if phiMax < 2 * math.pi then
				dir = -1 -- stalled: slides back (the car still faces up the loop, moving backwards)
			else
				break
			end
		end
		if dir < 0 and phi <= 0 then
			for i = 1, 8 do
				add(V3.new(LOOP.x0, TOP + 2.2, LOOP.z0 - i * 6), V3.zAxis, V3.yAxis, -30)
			end
			return out
		end
		local pos = loopP(phi) + loopN(phi) * 2.2
		add(pos, loopT(phi), loopN(phi), dir * v)
	end
	for z = LOOP.z0 + 1, LOOP.z0 + 260, v0 * 0.1 do
		add(V3.new(LOOP.x0 + LOOP.SHIFT, TOP + 2.2, z), V3.zAxis, V3.yAxis, v0)
	end
	return out
end

-- a kicker: a box pitched up `deg` along +Z, its lip at (x, top + h, zLip)
local function kicker(parent, x, zLip, deg, len, tags)
	local a = math.rad(deg)
	local h = len * math.sin(a)
	local mid = V3.new(x, TOP + h / 2, zLip - len * math.cos(a) / 2)
	local fwd = V3.new(0, math.sin(a), math.cos(a))
	local cf = frame(mid, fwd, V3.new(0, math.cos(a), -math.sin(a))) * RCF.new(0, -1, 0)
	return part(parent, "Kicker", cf, V3.new(30, 2, len), { tags = tags or { "Ramp" }, class = "WedgePart" }), h
end
-- up the kicker, off its lip, ballistic (GravComp 90), on flat ground at y = TOP; flying = the FLY jets on in the air
local function jumpRide(x, zLip, deg, len, v, flying)
	local out = {}
	local a = math.rad(deg)
	local h = len * math.sin(a)
	for z = zLip - len - 200, zLip - len, v * 0.1 do
		table.insert(out, { cf = frame(V3.new(x, TOP + 2.2, z), V3.zAxis, V3.yAxis), vel = V3.zAxis * v })
	end
	local fwd = V3.new(0, math.sin(a), math.cos(a))
	local up = V3.new(0, math.cos(a), -math.sin(a))
	for s = 0, len, v * 0.1 do
		local p = V3.new(x, TOP, zLip - len * math.cos(a)) + fwd * s + up * 2.2
		table.insert(out, { cf = frame(p, fwd, up), vel = fwd * v })
	end
	local p = V3.new(x, TOP + h, zLip) + up * 2.2
	local vel = fwd * v
	local t = 0
	while true do
		t += 0.1
		vel = vel - V3.yAxis * 9
		p = p + vel * 0.1
		if p.Y <= TOP + 2.2 then break end
		table.insert(out, { cf = frame(p, V3.new(0, 0, 1), V3.yAxis), vel = vel, flying = flying })
	end
	for i = 1, 8 do
		local q = V3.new(x, TOP + 2.2, p.Z + i * v * 0.1)
		table.insert(out, { cf = frame(q, V3.zAxis, V3.yAxis), vel = V3.zAxis * v })
	end
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- SCENARIOS (each: a fresh universe with today's StuntService ("pre") and the staged one ("post"))
---------------------------------------------------------------------------------------------------------------------
local T90 = RCF.new(5402, 0, -5380) * RCF.Angles(0, math.pi / 2, 0) * RCF.new(-1120, 0, -265) -- a bay copy turned 90 degrees
local TID = RCF.new()
local scen = {}
local function scenario(name, build, expect)
	table.insert(scen, { name = name, build = build, expect = expect })
end

scenario("StuntPark loop (gated), foot 120", function()
	ground(1100, 250)
	buildLoop(U.map:FindFirstChild("StuntPark") or new("Folder", "StuntPark", U.map), TID, "stale")
	loopGates(new("Folder", "Loop", new("Folder", "StuntGates", U.map)), TID)
	seal()
	drive(loopRide(120, TID))
end, { pre = { LOOP = 1, loops = 1, stunts = 1, cash = 75 }, post = { LOOP = 1, loops = 1, stunts = 1, cash = 75 } })

scenario("StuntPark loop twice within 12 s (gated)", function()
	ground(1100, 250)
	buildLoop(new("Folder", "StuntPark", U.map), TID, "stale")
	loopGates(new("Folder", "Loop", new("Folder", "StuntGates", U.map)), TID)
	seal()
	drive(loopRide(120, TID))
	drive(loopRide(120, TID))
end, { pre = { LOOP = 2 }, post = { LOOP = 1, loops = 1 } })

scenario("StuntPark loop twice 25 s apart (gated)", function()
	ground(1100, 250)
	buildLoop(new("Folder", "StuntPark", U.map), TID, "stale")
	loopGates(new("Folder", "Loop", new("Folder", "StuntGates", U.map)), TID)
	seal()
	drive(loopRide(120, TID))
	U.clock += 20
	drive(loopRide(120, TID))
end, { pre = { LOOP = 2 }, post = { LOOP = 2, loops = 2 } })

scenario("StuntPark loop (gated), slow foot 88 (coasting)", function()
	ground(1100, 250)
	buildLoop(new("Folder", "StuntPark", U.map), TID, "stale")
	loopGates(new("Folder", "Loop", new("Folder", "StuntGates", U.map)), TID)
	seal()
	drive(loopRide(88, TID))
end, { pre = { LOOP = 0, loops = 0 }, post = { LOOP = 1, loops = 1 } })

scenario("bay loop copy turned 90 (no gates, as 61 left it)", function()
	ground(5400, -5380)
	local bay = new("Folder", "loop_01", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	buildLoop(bay, T90, "stale")
	seal()
	drive(loopRide(120, T90))
end, { pre = { LOOP = 0, loops = 0, stunts = 0 }, post = { LOOP = 1, loops = 1, stunts = 1 } })

scenario("bay loop copy after 74 (axes turned + the original's gates moved)", function()
	ground(5400, -5380)
	local bay = new("Folder", "loop_01", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	buildLoop(bay, T90, "turned")
	local f = new("Folder", "F1Gates", bay)
	loopGates(f, T90)
	for _, g in f:GetChildren() do g._attr.Feature = "MXBAY|" .. bay:GetFullName() end
	seal()
	drive(loopRide(120, T90))
end, { pre = { LOOP = 1, loops = 1 }, post = { LOOP = 1, loops = 1, stunts = 1 } })

scenario("bay loop: stalls past the top and slides back", function()
	ground(5400, -5380)
	local bay = new("Folder", "loop_01", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	buildLoop(bay, T90, "turned")
	seal()
	drive(loopRide(120, T90, { phiMax = math.rad(160) }))
end, { pre = { LOOP = 0 }, post = { LOOP = 0, stunts = 0 } })

scenario("bay loop: drops off the top", function()
	ground(5400, -5380)
	local bay = new("Folder", "loop_01", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	buildLoop(bay, T90, "turned")
	seal()
	drive(loopRide(120, T90, { phiMax = math.pi, drop = true }))
end, { pre = { LOOP = 0 }, post = { LOOP = 0, stunts = 0 } })

scenario("StuntPark loop with the cash bucket empty", function()
	ground(1100, 250)
	buildLoop(new("Folder", "StuntPark", U.map), TID, "stale")
	loopGates(new("Folder", "Loop", new("Folder", "StuntGates", U.map)), TID)
	seal()
	U.chase.bucket, U.chase.bucketAt = 0, U.clock
	drive(loopRide(120, TID))
end, { pre = { LOOP = 0, loops = 0, stunts = 0, cash = 0 }, post = { LOOP = 1, capped = 1, loops = 1, stunts = 1, cash = 0 } })

scenario("bay kicker jump (Ramp), 20 deg at 110", function()
	ground(0, 0)
	local bay = new("Folder", "jump_07", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	kicker(bay, 0, 0, 20, 40)
	seal()
	drive(jumpRide(0, 0, 20, 40, 110))
end, { pre = { JUMP = 0, stunts = 0 }, post = { JUMP = 1, stunts = 1 } })

scenario("small hop off a 5 deg kicker at 60", function()
	ground(0, 0)
	kicker(U.map, 0, 0, 5, 20)
	seal()
	drive(jumpRide(0, 0, 5, 20, 60))
end, { pre = { JUMP = 0 }, post = { JUMP = 0, stunts = 0 } })

scenario("kicker jump with FLY on in the air", function()
	ground(0, 0)
	kicker(U.map, 0, 0, 20, 40)
	seal()
	drive(jumpRide(0, 0, 20, 40, 110, true))
end, { pre = { JUMP = 0 }, post = { JUMP = 0, stunts = 0 } })

scenario("62's gap jump (its own GapJump gates)", function()
	ground(0, 0)
	local m = new("Model", "gapjump_1", new("Folder", "RoadStuntsmain", new("Folder", "MXLand", U.map)))
	kicker(m, 0, 0, 20, 40)
	part(m, "GapJump_1", RCF.new(0, 20, 15), V3.new(40, 30, 10), { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "GapJump", Order = 1, Reward = 150, Window = 5, Feature = "gapjump_1", Cooldown = 15 } })
	part(m, "GapJump_2", RCF.new(0, 10, 95), V3.new(40, 20, 40), { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "GapJump", Order = 2, Reward = 150, Window = 5, Feature = "gapjump_1", Cooldown = 15 } })
	seal()
	drive(jumpRide(0, 0, 20, 40, 110))
end, { pre = { ["GAP JUMP"] = 1, JUMP = 0, stunts = 1 }, post = { ["GAP JUMP"] = 1, JUMP = 0, stunts = 1 } })

scenario("the canyon jump (NoPayStunts gates by its kicker)", function()
	ground(0, 0)
	kicker(U.map, 0, 0, 20, 40)
	local f = new("Folder", "CanyonJump", new("Folder", "StuntGates", U.map))
	part(f, "Gate1", RCF.new(0, 20, 15), V3.new(40, 30, 10), { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "CanyonJump", Order = 1, Reward = 100, Window = 4 } })
	part(f, "Gate2", RCF.new(0, 10, 95), V3.new(40, 20, 40), { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "CanyonJump", Order = 2, Reward = 100, Window = 4 } })
	seal()
	drive(jumpRide(0, 0, 20, 40, 110))
end, { pre = { JUMP = 0, stunts = 0 }, post = { JUMP = 0, stunts = 0 } })

local function building(parent, name, x, z, w, d, h)
	local m = new("Model", name, parent)
	m._tags.RideWall = true
	part(m, "Body", RCF.new(x, h / 2, z), V3.new(w, h, d), {})
	return m
end
local function roofRun(zEdgeA, zB, hA, hB, v)
	local out = {}
	for z = zEdgeA - 120, zEdgeA - 1, v * 0.1 do
		table.insert(out, { cf = frame(V3.new(0, hA + 2.2, z), V3.zAxis, V3.yAxis), vel = V3.zAxis * v })
	end
	local p, vel = V3.new(0, hA + 2.2, zEdgeA), V3.zAxis * v
	while true do
		vel = vel - V3.yAxis * 9
		p = p + vel * 0.1
		if p.Z >= zB - 7 and p.Y <= hB + 2.2 then break end
		if p.Y < 2.6 then break end
		table.insert(out, { cf = frame(p, V3.zAxis, V3.yAxis), vel = vel })
	end
	local y = if p.Z >= zB - 7 then hB + 2.2 else TOP + 2.2
	for i = 1, 8 do
		table.insert(out, { cf = frame(V3.new(0, y, p.Z + i * v * 0.1), V3.zAxis, V3.yAxis), vel = V3.zAxis * v })
	end
	return out
end

scenario("roof gap: building A's roof onto building B's (30 apart)", function()
	ground(0, 0)
	local city = new("Folder", "MXBuildings", U.map)
	building(city, "A", 0, -40, 60, 80, 40) -- roof z -80 .. 0
	building(city, "B", 0, 70, 60, 80, 36) -- roof z 30 .. 110
	seal()
	drive(roofRun(0, 30, 40, 36, 90))
end, { pre = { ["ROOF GAP"] = 0, stunts = 0 }, post = { ["ROOF GAP"] = 1, stunts = 1 } })

scenario("roof gap within one building (two wings of one model)", function()
	ground(0, 0)
	local city = new("Folder", "MXBuildings", U.map)
	local m = building(city, "A", 0, -40, 60, 80, 40)
	part(m, "Wing", RCF.new(0, 18, 70), V3.new(60, 36, 80), {})
	seal()
	drive(roofRun(0, 30, 40, 36, 90))
end, { pre = { ["ROOF GAP"] = 0 }, post = { ["ROOF GAP"] = 0, stunts = 0 } })

-- the bays' kicker = StuntPark's widest (stunts.lua 267: 40 wide, 36 long, 10 high = 15.5 degrees)
scenario("the bays' kicker (15.5 deg, 10 high) at 100", function()
	ground(0, 0)
	kicker(U.map, 0, 0, 15.5, 37.4)
	seal()
	drive(jumpRide(0, 0, 15.5, 37.4, 100))
end, { pre = { JUMP = 0 }, post = { JUMP = 1 } })

scenario("the bays' kicker at 70", function()
	ground(0, 0)
	kicker(U.map, 0, 0, 15.5, 37.4)
	seal()
	drive(jumpRide(0, 0, 15.5, 37.4, 70))
end, { pre = { JUMP = 0 }, post = { JUMP = 1 } })

scenario("off a roof onto the street (no roof gap)", function()
	ground(0, 0)
	local city = new("Folder", "MXBuildings", U.map)
	building(city, "A", 0, -40, 60, 80, 40)
	seal()
	drive(roofRun(0, 1e6, 40, 0, 90))
end, { pre = { ["ROOF GAP"] = 0 }, post = { ["ROOF GAP"] = 0, JUMP = 0, stunts = 0 } })

-- the half pipe (stunts.lua 183-211): along +Z at X 1360, z 0..600; the car rides the +X wall high in the middle
local HP = { X = 1360, ZA = 0, ZB = 600, FLOOR = 40, R = 30 }
local function pipeGates(folder, T, feature)
	local X, ZA, ZB, FLOOR, R = HP.X, HP.ZA, HP.ZB, HP.FLOOR, HP.R
	local list = {
		{ RCF.new(X, 15, ZA + 12), V3.new(FLOOR + 2 * R + 4, 30, 8) },
		{ RCF.new(X, TOP + 26, (ZA + ZB) / 2), V3.new(FLOOR + 2 * R + 4, 16, 220) },
		{ RCF.new(X, 15, ZB - 12), V3.new(FLOOR + 2 * R + 4, 30, 8) },
	}
	for i, g in list do
		part(folder, "Gate" .. i, T * g[1], g[2], { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "HalfPipe", Order = i, Reward = 80, Window = 8, Feature = feature } })
		part(folder, "Gate" .. i, T * g[1], g[2], { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = "HalfPipe2", Order = #list - i + 1, Reward = 80, Window = 8, Feature = feature } })
	end
end
local function pipeModel(parent, T)
	local m = new("Model", "HalfPipe", parent)
	m._pivot = T * RCF.new(1360, 15, 300)
	part(m, "HalfPipeFloor", T * RCF.new(HP.X, TOP - 0.75, 300), V3.new(40.6, 1.5, 600), { tags = { "Stick" } })
	-- the steep band the car rides in the middle: a wall 60 degrees up, its face toward the pipe's middle
	local th = math.rad(60)
	local c = V3.new(HP.X + 20 + HP.R * math.sin(th), TOP + HP.R - HP.R * math.cos(th), 300)
	local inward = V3.new(-math.sin(th), math.cos(th), 0)
	part(m, "HalfPipeWall", T * frame(c - inward * 0.75, V3.zAxis, inward), V3.new(12, 1.5, 600), { tags = { "Stick" } })
	return m
end
local function pipeRide(T)
	local out = {}
	local function add(p, fwd, up, v) table.insert(out, { cf = T * frame(p, fwd, up), vel = T:VectorToWorldSpace(fwd * v) }) end
	for z = -150, 140, 9 do add(V3.new(HP.X, TOP + 2.2, z), V3.zAxis, V3.yAxis, 90) end
	local th = math.rad(60)
	local inward = V3.new(-math.sin(th), math.cos(th), 0)
	local c = V3.new(HP.X + 20 + HP.R * math.sin(th), TOP + HP.R - HP.R * math.cos(th), 0)
	for z = 150, 450, 9 do add(V3.new(c.X, c.Y, z) + inward * 2.2, V3.zAxis, inward, 90) end
	for z = 460, 760, 9 do add(V3.new(HP.X, TOP + 2.2, z), V3.zAxis, V3.yAxis, 90) end
	return out
end
scenario("StuntPark half pipe (its gates)", function()
	ground(1360, 300)
	pipeModel(new("Folder", "StuntPark", U.map), TID)
	pipeGates(new("Folder", "HalfPipe", new("Folder", "StuntGates", U.map)), TID, nil)
	seal()
	drive(pipeRide(TID))
end, { pre = { ["HALF PIPE"] = 1 }, post = { ["HALF PIPE"] = 1 } })

scenario("bay half pipe copy (no gates, as 61 left it)", function()
	ground(5400, -5380)
	local bay = new("Folder", "pipe_04", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	pipeModel(bay, T90)
	seal()
	drive(pipeRide(T90))
end, { pre = { ["HALF PIPE"] = 0 }, post = { ["HALF PIPE"] = 0 } })

scenario("bay half pipe copy after 74 (the original's gates moved)", function()
	ground(5400, -5380)
	local bay = new("Folder", "pipe_04", new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map)))
	pipeModel(bay, T90)
	pipeGates(new("Folder", "F1Gates", bay), T90, "MXBAY|Workspace.Map.MXLand.StuntBaysmain.pipe_04")
	seal()
	drive(pipeRide(T90))
end, { pre = { ["HALF PIPE"] = 1 }, post = { ["HALF PIPE"] = 1 } })

scenario("62's long wall: riding along its upright face (any-surface WALL RIDE)", function()
	ground(0, 0)
	local m = new("Model", "longwall_1", new("Folder", "RoadStuntsmain", new("Folder", "MXLand", U.map)))
	part(m, "Shell", frame(V3.new(40.8, 25, 0), V3.zAxis, V3.new(-1, 0, 0)) * RCF.new(0, -0.8, 0), V3.new(10, 1.6, 300), { tags = { "Stick" }, attrs = { StickGuide = "wall" } })
	seal()
	local out = {}
	for z = -140, 140, 9 do table.insert(out, { cf = frame(V3.new(40 - 2.2, 25, z), V3.zAxis, V3.new(-1, 0, 0)), vel = V3.zAxis * 90 }) end
	drive(out)
end, { pre = { ["WALL RIDE"] = 1, wallrides = 1 }, post = { ["WALL RIDE"] = 1, wallrides = 1 } })

-- run every scenario on both scripts
print("SCENARIOS (the real StuntService, pre = today's src, post = staged)")
for _, s in scen do
	for _, which in { "pre", "post" } do
		universe(which)
		local okRun, err = pcall(s.build)
		if not okRun then
			ok(false, s.name .. " [" .. which .. "] errored: " .. tostring(err))
		else
			local got = { cash = U.cash, capped = 0 }
			for _, e in U.events do
				if e.type == "Stunt" then
					got[e.name] = (got[e.name] or 0) + 1
					if e.capped then got.capped += 1 end
				end
			end
			for k, v in U.counts do got[k] = v end
			local want = s.expect[which]
			local bits = {}
			for k, v in want do
				local g = got[k] or 0
				ok(g == v, ("%s [%s]: %s = %s, want %s"):format(s.name, which, k, tostring(g), tostring(v)))
				table.insert(bits, k .. "=" .. tostring(g))
			end
			table.sort(bits)
			print(("  %-62s %-4s popups: %-28s %s"):format(s.name, which, if stuntNames() == "" then "-" else stuntNames(), table.concat(bits, " ")))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- M1: the copies' GuideAxis against their own segments (74's check rule: |axis.up| <= 0.02, axis.look >= 0.9)
---------------------------------------------------------------------------------------------------------------------
print("\nM1 GuideAxis of a StuntPark loop copy, per yaw (stale = as 61 left it; turned = 74's)")
local segs = loopSegments()
local stale90 = {}
for _, yaw in { 0, 90, 180, 270 } do
	local T = RCF.Angles(0, math.rad(yaw), 0)
	local worst = { up = 0, look = 1, ang = 0, upT = 0, lookT = 1 }
	local caught = 0
	for _, s in segs do
		local cf = T * s.cf
		local want = T:VectorToWorldSpace(s.axis)
		local u, l = math.abs(s.axis:Dot(cf.UpVector)), s.axis:Dot(cf.LookVector)
		worst.up, worst.look = math.max(worst.up, u), math.min(worst.look, l)
		worst.ang = math.max(worst.ang, math.acos(math.clamp(s.axis:Dot(want), -1, 1)))
		worst.upT, worst.lookT = math.max(worst.upT, math.abs(want:Dot(cf.UpVector))), math.min(worst.lookT, want:Dot(cf.LookVector))
		if u > 0.02 or l < 0.9 then caught += 1 end
	end
	print(("  yaw %3d: stale |axis.up| <= %s, axis.look >= %s, off the right axis by up to %s deg; %d of %d segments fail the check rule; turned: |axis.up| <= %s, axis.look >= %s"):format(
		yaw, f2(worst.up), f2(worst.look), f2(math.deg(worst.ang)), caught, #segs, f2(worst.upT), f2(worst.lookT)))
	if yaw == 0 then
		ok(caught == 0, "the original loop passes 74's check rule")
	else
		ok(caught > #segs / 2, ("yaw %d: the check rule catches a stale copy"):format(yaw))
	end
	ok(worst.upT < 1e-4 and worst.lookT > 0.9, ("yaw %d: the turned axes fit their segments"):format(yaw))
end

---------------------------------------------------------------------------------------------------------------------
-- M2: Arcade's loop guide (Arcade.lua 805-890: no steering, |angle| < AssistAngle 25 deg -> heading yaws onto the axis at
-- Assist 6/s, lateral velocity pulled to -offset x Center 2.5 at clamp(dt x 8)), modelled in the loop's own lane
-- coordinates (u = across the true centre line; e = heading off the true line), 60 frames a second, coasting from 120.
-- Not the car's physics: a model of what the guide asks for. Rails at |u| = 33 - 3.6 (half the car).
---------------------------------------------------------------------------------------------------------------------
print("\nM2 the loop guide on a copy (model): where the car meets a side rail")
local AA, AS, CEN = math.rad(25), 6, 2.5
local function guideRun(yaw, turned)
	local T = RCF.Angles(0, math.rad(yaw), 0)
	local L1 = math.sqrt(LOOP.R ^ 2 + (LOOP.SHIFT / (2 * math.pi)) ^ 2)
	local u, e, phi = 0, 0, 0
	local dt = 1 / 60
	local active = 0
	while phi < 2 * math.pi do
		local k = math.clamp(math.floor(phi / (2 * math.pi) * LOOP.SEG) + 1, 1, LOOP.SEG)
		local s = segs[k]
		local cf = T * s.cf
		local n = cf.UpVector
		local at = T:VectorToWorldSpace(s.axis) -- the true line
		local side = at:Cross(n).Unit
		local raw = if turned then T:VectorToWorldSpace(s.axis) else s.axis
		local as = raw - n * raw:Dot(n)
		local v = math.sqrt(math.max(256, 120 ^ 2 - 2 * SG * LOOP.R * (1 - math.cos(phi))))
		if as.Magnitude > 0.2 then
			as = as.Unit
			local hd = (at * math.cos(e) + side * math.sin(e)).Unit
			if as:Dot(hd) < 0 then as = -as end
			local d = math.atan2(as:Dot(side), as:Dot(at)) -- the guide's line, off the true one
			local ang = math.abs(d - e)
			if ang > 1e-3 and ang < AA then
				active += dt
				local want = math.min(ang * AS, ang / dt)
				e += (if d > e then 1 else -1) * want * dt
				-- the centre pull, across the guide's own side (Arcade 884-888)
				local sideS = V3.new(0, 0, 0) + (side * math.cos(d) - at * math.sin(d))
				local off = u * side:Dot(sideS)
				local haveLat = v * math.sin(e - d)
				local wantLat = -off * CEN
				local dLat = (wantLat - haveLat) * math.clamp(dt * 8, 0, 1)
				e += dLat / v * math.cos(0) -- a lateral push turns the velocity
			end
		end
		u += v * math.sin(e) * dt
		phi += v * math.cos(e) * dt / L1
		if math.abs(u) > LOOP.W / 2 - 3.6 then
			return math.deg(phi), u, active
		end
	end
	return nil, u, active
end
for _, yaw in { 0, 90, 180, 270 } do
	local hitS, uS, actS = guideRun(yaw, false)
	local hitT, uT = guideRun(yaw, true)
	print(("  yaw %3d: stale axes -> %s (guide active %.1f s); turned axes -> %s"):format(yaw,
		if hitS then ("the rail at %.0f deg round the loop (u %.1f)"):format(hitS, uS) else ("no rail, ends %.1f off the line"):format(uS), actS,
		if hitT then ("the rail at %.0f deg"):format(hitT) else ("no rail, ends %.1f off the line"):format(uT)))
	ok(hitT == nil and math.abs(uT) < 1, ("yaw %d: turned axes keep the car on the line"):format(yaw))
	if yaw == 90 or yaw == 270 then
		ok(hitS ~= nil, ("yaw %d: the stale axes take the car to a rail (the user's report)"):format(yaw))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- M3: the loop gates' Window against coasting loop times (gate 1 to gate 3; the engine not counted, so real times are
-- shorter at full throttle)
---------------------------------------------------------------------------------------------------------------------
print("\nM3 loop gate windows (coasting)")
local function loopTime(R, shift, v0, before, after)
	local L1 = math.sqrt(R ^ 2 + (shift / (2 * math.pi)) ^ 2)
	local t, phi, dphi = (before + after) / v0, 0, 1e-3
	while phi < 2 * math.pi do
		local v = math.sqrt(v0 ^ 2 - 2 * SG * R * (1 - math.cos(phi)))
		t += L1 * dphi / v
		phi += dphi
	end
	return t
end
for _, L in { { "StuntPark loop (R 55, Window 5)", 55, 80, 40, 40, 5 }, { "city loops (R 36, Window 6; Industrial 26 wide, same R)", 36, 32, 26, 26, 6 } } do
	local R = L[2]
	local vmin = math.sqrt(16 ^ 2 + 4 * SG * R) -- the top at Stick MinSpeed 16
	local vwin = vmin
	while loopTime(R, L[3], vwin, L[4], L[5]) > L[6] do vwin += 0.5 end
	print(("  %s: rounds from %.1f studs/s at the foot; gate 1 -> 3 takes %.2f s there; within the window from %.1f (%.1f s at 120)"):format(
		L[1], vmin, loopTime(R, L[3], vmin + 0.01, L[4], L[5]), vwin, loopTime(R, L[3], 120, L[4], L[5])))
end

---------------------------------------------------------------------------------------------------------------------
-- M4: the cash bucket (CashBucket 120, CashRefill 2/s): stunts of base cash c every g seconds for 10 minutes, how many
-- reach the HUD and the quests today (all of them since the change)
---------------------------------------------------------------------------------------------------------------------
print("\nM4 the stunt cash bucket: share of stunts that registered before the change")
do
	universe("pre")
	local R = U.CC.Rewards
	for _, c in { { "loops (50)", 50 }, { "wall rides (40)", 40 }, { "half pipes (80 x 1/3 = 27)", 80 / 3 } } do
		local line = {}
		for _, g in { 5, 10, 15, 20, 30 } do
			local bucket, okN, n = R.CashBucket, 0, 0
			for t = 0, 600 - g, g do
				bucket = math.min(R.CashBucket, bucket + g * R.CashRefill)
				n += 1
				local cash = math.floor(c[2] + 0.5)
				if bucket >= cash then bucket -= cash okN += 1 end
			end
			table.insert(line, ("every %2ds %3d%%"):format(g, math.floor(okN / n * 100 + 0.5)))
		end
		print("  " .. c[1] .. ": " .. table.concat(line, ", "))
	end
end

---------------------------------------------------------------------------------------------------------------------
-- B: 74_stunt_register.lua itself on a fake place: Map.StuntPark's Loop and HalfPipe with their gates, a bay loop and a
-- bay half pipe copied and turned as 61 did (axes stale, no gates); check -> dry -> apply -> check -> apply -> undo; then
-- the staged StuntService drives the fixed copy
---------------------------------------------------------------------------------------------------------------------
print("\nB 74_stunt_register.lua on a fake place")
do
	universe("post")
	ground(5400, -5380)
	ground(1100, 250)
	local SPf = new("Folder", "StuntPark", U.map)
	buildLoop(SPf, TID, "stale")
	pipeModel(SPf, TID)
	local SGf = new("Folder", "StuntGates", U.map)
	loopGates(new("Folder", "Loop", SGf), TID)
	do
		local tmp = new("Folder", "tmp", nil)
		pipeGates(tmp, TID, nil)
		local h1, h2 = new("Folder", "HalfPipe", SGf), new("Folder", "HalfPipe2", SGf)
		for _, g in tmp:GetChildren() do
			g._attr.Feature = nil
			g.Parent = if g._attr.Stunt == "HalfPipe" then h1 else h2
		end
	end
	local bays = new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map))
	local b1 = new("Folder", "loop_01", bays)
	local lm = buildLoop(b1, T90, "stale")
	lm._attr.MX = true
	local apCF = T90 * RCF.new(1120, -0.6, 265) * RCF.Angles(0, math.pi, 0)
	part(b1, "Apron", apCF, V3.new(201, 2, 430), {})
	local T90b = RCF.new(3039, 0, -5354) * RCF.Angles(0, -math.pi / 2, 0) * RCF.new(-1360, 0, -300)
	local b2 = new("Folder", "pipe_04", bays)
	local pm = pipeModel(b2, T90b)
	pm._attr.MX = true
	seal()
	local staleAxes = {}
	for _, d in lm:GetDescendants() do
		if d.Name == "LoopSegment" then staleAxes[d] = d._attr.GuideAxis end
	end
	local C = { map = U.map, waypoint = function() end }
	local function run74(mode)
		local env = setmetatable({
			game = U.game, workspace = U.ws, Vector3 = V3, CFrame = RCF, typeof = typeof,
			Instance = { new = function(class) local o = new(class, class, nil); if o:IsA("BasePart") then o.CanCollide = true; o.CFrame = RCF.new(); o.Size = V3.new(4, 1, 2) end; return o end },
			Enum = { RaycastFilterType = { Exclude = "Exclude", Include = "Include" }, SurfaceType = { Smooth = "Smooth" } },
			RaycastParams = { new = function() return { FilterDescendantsInstances = {}, RespectCanCollide = false } end },
		}, { __index = _G })
		seal()
		local r = luau.load(source(ROOT .. "[update 2 tree/map-expansion/74_stunt_register.lua"), { debugName = "74", environment = env })(C, mode)
		seal()
		return r
	end
	local function problems(s) return tonumber(string.match(s, "(%d+) problems")) or -1 end
	local r0 = run74("check")
	print("  check before: " .. string.gsub(string.match(r0, "RESULT[^\n]*"), "\n", " "))
	ok(problems(r0) == 3, "check before: the stale loop and the two gate-less copies are flagged (3)")
	local rd = run74("dry")
	print("  " .. string.gsub(rd, "\n", "\n  "))
	ok(string.find(rd, "72 segments hold the original's world value", 1, true) ~= nil, "dry: 72 stale segments found")
	ok(string.find(rd, "DRY: 0 GuideAxis", 1, true) ~= nil, "dry writes nothing")
	local stillStale = 0
	for d, a in staleAxes do if d._attr.GuideAxis == a then stillStale += 1 end end
	ok(stillStale == 72, "dry left every axis as it was")
	local ra = run74("apply")
	print("  apply: " .. string.match(ra, "APPLY:[^\n]*"))
	ok(string.find(ra, "APPLY: 72 GuideAxis values turned, 9 gates made", 1, true) ~= nil, "apply: 72 axes, 9 gates (3 loop + 6 half pipe)")
	local r1 = run74("check")
	print("  check after: " .. string.match(r1, "RESULT[^\n]*"))
	ok(problems(r1) == 0, "check after apply: 0 problems")
	local ra2 = run74("apply")
	ok(string.find(ra2, "APPLY: 72 GuideAxis values turned, 9 gates made", 1, true) ~= nil, "apply again: the same (undo first)")
	local nF = 0
	for _, b in { b1, b2 } do
		for _, c in b:GetChildren() do if c.Name == "F1Gates" then nF += 1 end end
	end
	ok(nF == 2, "apply twice: one F1Gates folder per bay")
	-- the staged StuntService on the fixed copy (its gates and the shape rule: one LOOP)
	U.events, U.counts = {}, {}
	drive(loopRide(120, T90))
	ok(countOf("LOOP") == 1 and (U.counts.loops or 0) == 1, "after apply: the bay loop counts once (" .. stuntNames() .. ")")
	local ru = run74("undo")
	print("  " .. ru)
	ok(string.find(ru, "72 GuideAxis values back, 2 F1Gates folders gone", 1, true) ~= nil, "undo: 72 axes back, 2 folders gone")
	local back = 0
	for d, a in staleAxes do if d._attr.GuideAxis == a and d._attr.F1WasGuideAxis == nil then back += 1 end end
	ok(back == 72, "undo: every axis exactly as before, no record left")
	local r2 = run74("check")
	ok(problems(r2) == 3, "check after undo: as before (3)")
	local srcTouched = 0
	for _, d in SPf:GetDescendants() do if d._attr.F1WasGuideAxis ~= nil then srcTouched += 1 end end
	ok(srcTouched == 0, "the originals are never touched")
end

---------------------------------------------------------------------------------------------------------------------
-- C (round 2): a loop bay as 61 builds it (main apron, stepped tapers, outer + diagonal barriers, the pad on the middle
-- line with two chevrons on it and one elsewhere), turned -109.8 like loop_01, the loop's entry lane 40.5 right of the
-- middle line (the place's numbers); and bay tunnels: StuntPark's WallRideTunnel as stunts.lua builds it (20 panels,
-- 40 portal lenses, 4 guide lines = 64 parts) with its WallRide / WallRide2 gates; copies turned and moved, 35 plain
-- parts of each trimmed (as an overlap pass does); one with a wrong pivot; one stretched (a different tube)
---------------------------------------------------------------------------------------------------------------------
print("\nC 74 round 2: the loop bay's line-up and the bay tunnels")
do
	universe("post")
	local SPf = new("Folder", "StuntPark", U.map)
	buildLoop(SPf, TID, "stale")
	local SGf = new("Folder", "StuntGates", U.map)
	loopGates(new("Folder", "Loop", SGf), TID)
	local TX, ZA, ZB, TR, SIDES = 740, 150, 510, 34, 20
	local axisY = TOP + TR
	local function beamCF(a, b, thick, up)
		local look = (b - a).Unit
		local rightV = look:Cross(up).Unit
		local upV = rightV:Cross(look).Unit
		return RCF.fromMatrix((a + b) / 2 - upV * (thick / 2), rightV, upV, -look), (b - a).Magnitude
	end
	local function tunnelModel(parent, T, scale)
		scale = scale or 1
		local m = new("Model", "WallRideTunnel", parent)
		m._pivot = T * RCF.new(TX, axisY, (ZA + ZB) / 2)
		local R = TR * scale
		local w = 2 * R * math.tan(math.pi / SIDES) + 0.4
		for k = 0, SIDES - 1 do
			local a = k * 2 * math.pi / SIDES
			local dir = V3.new(math.sin(a), -math.cos(a), 0)
			local cf, len = beamCF(V3.new(TX, axisY, ZA) + dir * R, V3.new(TX, axisY, ZB) + dir * R, 2, -dir)
			part(m, "TunnelPanel", T * cf, V3.new(w, 2, len), { tags = { "Stick" } })
			for _, z in { ZA, ZB } do
				local c = V3.new(TX, axisY, z) + dir * (R + 1)
				part(m, "Part", T * RCF.fromMatrix(c, V3.new(math.cos(a), math.sin(a), 0), dir), V3.new(w, 2.4, 1.2), { canCollide = false })
			end
		end
		for _, dg in { 45, 135, 225, 315 } do
			local a = math.rad(dg)
			local dir = V3.new(math.sin(a), -math.cos(a), 0)
			local cf, len = beamCF(V3.new(TX, axisY, ZA + 6) + dir * (R + 0.05), V3.new(TX, axisY, ZB - 6) + dir * (R + 0.05), 0.3, -dir)
			part(m, "Part", T * cf, V3.new(1.2, 0.3, len), { canCollide = false })
		end
		return m
	end
	tunnelModel(SPf, TID)
	local function wallGates(folder, stunt, rev)
		local list = {
			{ RCF.new(TX, 20, ZA + 10), V3.new(2 * TR + 4, 40, 8) },
			{ RCF.new(TX, axisY + 23, (ZA + ZB) / 2), V3.new(2 * TR - 10, 22, ZB - ZA - 80) },
			{ RCF.new(TX, 20, ZB - 10), V3.new(2 * TR + 4, 40, 8) },
		}
		for i, g in list do
			local order = if rev then #list - i + 1 else i
			part(folder, "Gate" .. order, g[1], g[2], { canCollide = false, tags = { "StuntGate" }, attrs = { Stunt = stunt, Order = order, Reward = 120, Window = 6 } })
		end
	end
	wallGates(new("Folder", "WallRide", SGf), "WallRide", false)
	wallGates(new("Folder", "WallRide2", SGf), "WallRide2", true)
	local bays = new("Folder", "StuntBaysmain", new("Folder", "MXLand", U.map))

	-- the loop bay in its own frame (travel +Z, right -X, the apron's middle at the origin), then turned -109.8
	local Wb = RCF.new(5402, 0, -5380) * RCF.Angles(0, math.rad(-109.8), 0)
	local DECK = 0.4
	local top = DECK - 0.03
	local b1 = new("Folder", "loop_01", bays)
	local RT, TD = V3.new(-1, 0, 0), V3.new(0, 0, 1)
	local function face(s, lat, y) return Wb * RCF.fromMatrix(V3.new(0, y, 0) + TD * s + RT * lat, RT, V3.yAxis, -TD) end
	local ap = part(b1, "Apron", face(0, 0, top - 1), V3.new(201, 2, 430), {})
	for k = 1, 5 do
		local w = 200 * (5 - k + 0.5) / 5
		for _, sg in { -1, 1 } do
			part(b1, "Apron", face(sg * (215 + (k - 0.5) * 26), w / 2 - 100, top - 1 - 0.01 * (k % 2)), V3.new(w + 1, 2, 26.02), {})
		end
	end
	part(b1, "Barrier", face(0, 101.5, DECK + 1.1), V3.new(2, 4, 430), {})
	for _, e2 in { { -280, 1 }, { 280, -1 } } do
		local c = V3.new(0, DECK + 1.1, 0) + TD * e2[1] + RT * 1.5
		local along = (TD * 130 * e2[2] + RT * 200).Unit
		part(b1, "Barrier", Wb * frame(c, along, V3.yAxis), V3.new(2, 4, math.sqrt(130 ^ 2 + 200 ^ 2)), {})
	end
	local pad = part(b1, "BoostPad", face(-179, 0.5, DECK + 0.08), V3.new(20, 0.12, 26), { canCollide = false, tags = { "RaceBoost" }, attrs = { MX = true, MaxAngle = 60 } })
	local chev1 = part(b1, "Chevron", face(-185, 0.5, DECK + 0.25), V3.new(6, 0.1, 3), { canCollide = false })
	local chev2 = part(b1, "Chevron", face(-173, 0.5, DECK + 0.25), V3.new(6, 0.1, 3), { canCollide = false })
	local chevFar = part(b1, "Chevron", face(100, 0.5, DECK + 0.25), V3.new(6, 0.1, 3), { canCollide = false })
	local Tl = Wb * RCF.new(-1120.5, 0, -245) -- the entry lane (x0 1080) 40.5 right (= -X) of the middle line, its runway from s -135
	local lm = buildLoop(b1, Tl, "stale")
	lm._attr.MX = true

	-- the tunnels
	local function trim(m, n)
		local k = 0
		for _, d in m:GetDescendants() do
			if d.Name == "Part" and k < n then
				k += 1
				d.Size = d.Size + V3.new(0.3, 0, 0)
				d._attr.OverlapWas = "trimmed"
			end
		end
	end
	local Tt5 = RCF.new(259, 0, -2681) * RCF.Angles(0, math.rad(37), 0) * RCF.new(-740, 0, -330)
	local t5 = tunnelModel(new("Folder", "tunnel_05", bays), Tt5)
	t5._attr.MX = true
	trim(t5, 35)
	local Tt6 = RCF.new(10847, 0, -293) * RCF.Angles(0, math.rad(-90), 0) * RCF.new(-740, 0, -330)
	local t6 = tunnelModel(new("Folder", "tunnel_06", bays), Tt6)
	t6._attr.MX = true
	trim(t6, 35)
	t6._pivot = t6._pivot * RCF.new(5, 2, -7) -- a pivot that no longer matches (as after a pivot edit)
	local Tt9 = RCF.new(-3000, 0, 900) * RCF.new(-740, 0, -330)
	local t9 = tunnelModel(new("Folder", "tunnel_09", bays), Tt9, 1.1)
	t9._attr.MX = true
	seal()

	local function snap()
		local list = {}
		for _, d in U.map:GetDescendants() do
			if d:IsA("BasePart") then
				local p, l, u = d.CFrame.Position, d.CFrame.LookVector, d.CFrame.UpVector
				local at = {}
				for k, v in d._attr do table.insert(at, k .. "=" .. tostring(v)) end
				table.sort(at)
				table.insert(list, ("%s|%s|%.3f,%.3f,%.3f|%.4f,%.4f,%.4f|%.4f,%.4f,%.4f|%s|%s"):format(d:GetFullName(), d.ClassName, p.X, p.Y, p.Z, l.X, l.Y, l.Z, u.X, u.Y, u.Z,
					tostring(d.Size), table.concat(at, ";")))
			end
		end
		table.sort(list)
		return table.concat(list, "\n")
	end
	local C2 = { map = U.map, waypoint = function() end }
	local function run74(mode)
		local env = setmetatable({
			game = U.game, workspace = U.ws, Vector3 = V3, CFrame = RCF, typeof = typeof,
			Instance = { new = function(class) local o = new(class, class, nil); if o:IsA("BasePart") then o.CanCollide = true; o.CFrame = RCF.new(); o.Size = V3.new(4, 1, 2) end; return o end },
			Enum = { RaycastFilterType = { Exclude = "Exclude", Include = "Include" }, SurfaceType = { Smooth = "Smooth" } },
			RaycastParams = { new = function() return { FilterDescendantsInstances = {}, RespectCanCollide = false } end },
		}, { __index = _G })
		seal()
		local r = luau.load(source(ROOT .. "[update 2 tree/map-expansion/74_stunt_register.lua"), { debugName = "74", environment = env })(C2, mode)
		seal()
		return r
	end
	local function problems(s) return tonumber(string.match(s, "(%d+) problems")) or -1 end
	local function lat(p) return (p.Position - ap.Position):Dot(ap.CFrame.RightVector) end
	local before = snap()
	local padCF, c1CF, c2CF, cfCF = pad.CFrame, chev1.CFrame, chev2.CFrame, chevFar.CFrame

	local rd = run74("dry")
	print("  " .. string.gsub(rd, "\n", "\n  "))
	ok(snap() == before, "dry changes nothing")
	ok(string.find(rd, "LINE-UP: traffic meets the entry (entry . travel 1.00); that lane 40.50 right of the middle line", 1, true) ~= nil, "dry: the entry lane at 40.50 (the place's number)")
	ok(string.find(rd, "the other lane -39.50", 1, true) ~= nil, "dry: the exit lane at -39.50")
	ok(string.find(rd, "0.50 right of the middle line at s -179.00, 3 parts (the pad + 2 chevron / child parts); to move 40.00 across", 1, true) ~= nil, "dry: the pad + its 2 chevrons, 40.00 to move (not the far chevron)")
	ok(string.find(rd, "tunnel_05.WallRideTunnel", 1, true) ~= nil and string.find(rd, "35 of 64 parts unpaired", 1, true) ~= nil, "dry: tunnel_05 35 of 64 unpaired by pivots (the place's count)")
	ok(select(2, string.gsub(rd, "all 20 ride surfaces paired, 29 of 64 parts in all", "")) == 2, "dry: both trimmed tunnels proven by their 20 panels, 29 parts paired")
	ok(string.find(rd, "frame from TunnelPanel", 1, true) ~= nil, "dry: tunnel_06 (pivot off) found from a panel's own frame")
	ok(string.find(rd, "35 differ in size", 1, true) ~= nil, "dry: the 35 named as resized parts")
	ok(string.find(rd, "tunnel_09: the copy's tube is not the original's shape: gates not made", 1, true) ~= nil, "dry: the stretched tunnel refused")

	local ra = run74("apply")
	local line = string.match(ra, "APPLY: %d+ GuideAxis[^\n]*") or "?"
	print("  apply: " .. line)
	ok(string.find(line, "APPLY: 72 GuideAxis values turned, 15 gates made, 3 pad parts / models moved, 2 paving slabs laid", 1, true) ~= nil, "apply: 72 axes, 15 gates (3 loop + 2 x 6 tunnel), pad + 2 chevrons, 2 taper slabs")
	ok(math.abs(lat(pad) - 40.5) < 1e-3 and math.abs(lat(chev1) - 40.5) < 1e-3 and math.abs(lat(chev2) - 40.5) < 1e-3, ("the pad and its chevrons on the entry lane (%.3f, %.3f, %.3f)"):format(lat(pad), lat(chev1), lat(chev2)))
	local dAlong, dY = (pad.CFrame.Position - padCF.Position):Dot(ap.CFrame.LookVector), pad.CFrame.Position.Y - padCF.Position.Y
	ok(math.abs(dAlong) < 1e-3 and math.abs(dY) < 1e-6, ("the pad keeps its place along the road and its height (%.6f, %.6f)"):format(dAlong, dY))
	-- the taper slabs: a WedgePart's solid is the triangle with its right angle at local (-Y/2, +Z/2) and corners at
	-- (-Y/2, -Z/2) and (+Y/2, +Z/2): those three corners must be the taper's (the fake rays see a wedge as its box)
	local function sl(p) return (p - ap.Position):Dot(ap.CFrame.LookVector), (p - ap.Position):Dot(ap.CFrame.RightVector) end
	local wedges = 0
	for _, w in b1:GetChildren() do
		if w.Name == "LineupPaving" and w.ClassName == "WedgePart" then
			wedges += 1
			local h = w.Size / 2
			local sR, lR = sl(w.CFrame:PointToWorldSpace(V3.new(0, -h.Y, h.Z)))
			local sA, lA = sl(w.CFrame:PointToWorldSpace(V3.new(0, -h.Y, -h.Z)))
			local sB, lB = sl(w.CFrame:PointToWorldSpace(V3.new(0, h.Y, h.Z)))
			local sg = if sR < 0 then -1 else 1
			print(("  taper slab: right angle at s %.2f lat %.2f; along to s %.2f lat %.2f; across to s %.2f lat %.2f; top %.3f under the apron's"):format(sR, lR, sA, lA, sB, lB,
				(ap.Position.Y + ap.Size.Y / 2) - (w.Position.Y + h.X)))
			ok(math.abs(sR - sg * 214.5) < 0.01 and math.abs(lR + 100.5) < 0.01, "slab: right angle at the apron's end, on its inner edge")
			ok(math.abs(math.abs(sA) - 344.6) < 1.5 and math.abs(lA + 100.5) < 0.01, "slab: along the deck's side to where the barrier meets it")
			ok(math.abs(sB - sg * 214.5) < 0.01 and lB > 98 and lB < 100.6, "slab: across to the barrier's inner face")
			ok(math.abs((ap.Position.Y + ap.Size.Y / 2) - (w.Position.Y + h.X) - 0.05) < 1e-6, "slab: top 0.05 under the apron's")
		end
	end
	ok(wedges == 2, "two taper slabs")
	ok(chevFar.CFrame == cfCF, "the chevron elsewhere stays")
	ok(pad._attr.LoopEntryPad == true, "the pad carries LoopEntryPad")
	_G.F1_DEBUG = true
	local rc = run74("check")
	_G.F1_DEBUG = nil
	print("  check after: " .. string.gsub(string.match(rc, "RESULT[^\n]*"), "\n", ""))
	for l in string.gmatch(rc, "[^\n]+") do
		if string.find(l, "loop_01", 1, true) or string.find(l, "tunnel", 1, true) or string.find(l, "bare at", 1, true) then print("   " .. l) end
	end
	ok(problems(rc) == 1 and string.find(rc, "tunnel_09: gates 0 of 6", 1, true) ~= nil, "check after: only the stretched tunnel (0 of 6 gates)")
	local after1 = snap()
	local ra2 = run74("apply")
	ok(snap() == after1, "a second apply changes nothing")
	-- the staged StuntService: the bay loop counts once, entered on its lane
	U.events, U.counts = {}, {}
	drive(loopRide(120, Tl))
	ok(countOf("LOOP") == 1, "the bay loop counts once after round 2 (" .. stuntNames() .. ")")
	local ru = run74("undo")
	print("  " .. ru)
	ok(string.find(ru, "72 GuideAxis values back, 3 F1Gates folders gone, 3 pad parts / models back, 2 LineupPaving slabs gone", 1, true) ~= nil, "undo: axes, 3 gate folders, 3 pad parts, 2 slabs")
	ok(pad.CFrame == padCF and chev1.CFrame == c1CF and chev2.CFrame == c2CF and pad._attr.LoopEntryPad == nil, "undo: the pad and chevrons exactly back, no mark")
	ok(snap() == before, "undo: the place exactly as before")
end

print(("\nRESULT %d checks, %d failed"):format(checks, fails))
