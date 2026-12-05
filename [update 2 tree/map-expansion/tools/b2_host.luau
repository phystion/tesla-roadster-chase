--!nocheck
-- tools/b2_host.luau = a copy of tools/s1_host.luau (contract B2, 2026-11-24) with more of Roblox's datatypes in the modules'
-- globals (Vector2, UDim2 ...: the real Config / ChaseConfig need them); everything else as s1_host. Its header:
-- tools/s1_host.luau (contract S1, 2026-11-23; Lune 0.10.5): what the S1 offline checks share: Roblox's datatypes, the
-- paths, a loader that runs a STAGED (or src) module with a fake `script`, and a small stand-in WORLD (clock, players,
-- the stores' frame parts, Net, MissionService) for the two real services. NOT Roblox: no physics, no parts, no engine;
-- what a check proves here is the modules' own logic on the numbers given.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local H = {}
H.ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
H.WORK = H.ROOT .. "[update 2 tree/map-expansion/"
H.STAGE = H.WORK .. "fixes/stage_stores2/"
H.ST = H.STAGE .. "src/"
H.PRE = H.STAGE .. "pre/src/"
H.SRC = H.ROOT .. "src/"
H.DATA = H.WORK .. "tools/s1_data/"

local V3 = roblox.Vector3
H.Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), one = V3.new(1, 1, 1) }, { __index = V3 })
local CF = roblox.CFrame
local function lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or V3.new(0, 1, 0))
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3.new(0, 0, 1))
	end
	right = right.Unit
	return CF.fromMatrix(at, right, right:Cross(look), -look)
end
H.CFrame = setmetatable({ lookAt = lookAt, identity = CF.new() }, { __index = CF })
H.Color3 = roblox.Color3

function H.read(path: string): string
	return (string.gsub(fs.readFile(path), "\r", ""))
end
function H.exists(path: string): boolean
	return fs.isFile(path)
end
function H.json(path: string): any
	return serde.decode("json", fs.readFile(path))
end
function H.compiles(path: string): (boolean, string?)
	local ok, err = pcall(function()
		luau.compile(H.read(path))
	end)
	return ok, if ok then nil else tostring(err)
end
function H.files(dir: string, into: { string }?): { string }
	local out = into or {}
	for _, name in fs.readDir(dir) do
		local p = dir .. name
		if fs.isDir(p) then
			H.files(p .. "/", out)
		else
			out[#out + 1] = p
		end
	end
	return out
end

local BASE = {
	math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, next = next, type = type, tostring = tostring,
	tonumber = tonumber, select = select, pcall = pcall, xpcall = xpcall, error = error, assert = assert, setmetatable = setmetatable,
	getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal, unpack = unpack, print = print, utf8 = utf8,
	bit32 = bit32, buffer = buffer, coroutine = coroutine, debug = debug,
}
function H.typeof(v: any): string
	local t = type(v)
	if t == "userdata" or t == "vector" then
		if pcall(function() return v.LookVector end) and pcall(function() return v:ToObjectSpace(v) end) then
			return "CFrame"
		end
		if pcall(function() return v:Cross(v) end) then
			return "Vector3"
		end
		return tostring(v)
	end
	if t == "table" and v.__class ~= nil then
		return "Instance"
	end
	return t
end

---------------------------------------------------------------------------------------------------------------------
-- stand-in Instances: a name, a class, children, attributes, a few properties
---------------------------------------------------------------------------------------------------------------------
local Inst = {}
Inst.__index = Inst
function H.inst(class: string, name: string, parent: any?, props: { [string]: any }?): any
	local self = setmetatable({ __class = class, Name = name, __kids = {}, __attrs = {}, __log = nil, Parent = nil }, Inst)
	for k, v in props or {} do
		self[k] = v
	end
	if parent then
		self.Parent = parent
		table.insert(parent.__kids, self)
	end
	return self
end
function Inst:IsA(class: string): boolean
	return self.__class == class or (class == "BasePart" and (self.__class == "Part" or self.__class == "MeshPart")) or (class == "Instance")
end
function Inst:FindFirstChild(name: string): any
	for _, k in self.__kids do
		if k.Name == name then
			return k
		end
	end
	return nil
end
function Inst:WaitForChild(name: string): any
	return self:FindFirstChild(name)
end
function Inst:FindFirstChildOfClass(class: string): any
	for _, k in self.__kids do
		if k.__class == class then
			return k
		end
	end
	return nil
end
function Inst:GetChildren(): { any }
	return table.clone(self.__kids)
end
function Inst:GetAttribute(name: string): any
	return self.__attrs[name]
end
function Inst:SetAttribute(name: string, value: any)
	if self.__log then
		table.insert(self.__log, { self.Name, name, value })
	end
	self.__attrs[name] = value
end
function Inst:GetAttributes(): { [string]: any }
	return table.clone(self.__attrs)
end
local function signal(): any
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() end, Connected = true }
	end
	function s:fire(...)
		for _, fn in self.fns do
			fn(...)
		end
	end
	return s
end
H.signal = signal

---------------------------------------------------------------------------------------------------------------------
-- THE WORLD: a fake place to run the real modules in.
--   local W = H.world({ stage = true })            the staged modules (false = today's src)
--   W.clock, W.unix, W.serverTime                  the three clocks (os.clock, os.time, workspace:GetServerTimeNow): W:advance(dt)
--   W:store(id, originCFrame)                      a store's frame part at Map.Stores.<id>.Store.Heist.Origin
--   W:bank(pathNames, originCFrame)                any place's frame part by its path
--   W:player(name, userId) -> player               a player with a character on foot (Humanoid + HumanoidRootPart)
--   W:shared(name) / W:service(name)               the real module (loaded once in this world)
--   W.MS                                           the stand-in MissionService: .left[player][mission] (cooldownLeft),
--                                                  .calls = { { player, mission, pay } }, .refuse = why (startDirect)
--   W:step(dt)                                     advances the clocks and fires Heartbeat(dt)
---------------------------------------------------------------------------------------------------------------------
function H.world(opts: any): any
	opts = opts or {}
	local W = { clock = 100, unix = 1700000000, serverTime = opts.serverTime or 1000, opts = opts }
	local base = if opts.stage == false then H.SRC else H.ST
	W.base = base
	local workspace = H.inst("Workspace", "Workspace")
	workspace.GetServerTimeNow = function()
		return W.serverTime
	end
	W.workspace = workspace
	local Players = H.inst("Players", "Players")
	Players.PlayerRemoving = signal()
	Players.PlayerAdded = signal()
	Players.GetPlayers = function()
		return table.clone(W.players)
	end
	W.players = {}
	local RunService = H.inst("RunService", "RunService")
	RunService.Heartbeat = signal()
	RunService.IsStudio = function() return false end
	RunService.IsServer = function() return true end
	RunService.IsClient = function() return false end
	local RS = H.inst("ReplicatedStorage", "ReplicatedStorage")
	local SharedFolder = H.inst("Folder", "Shared", RS)
	local SSS = H.inst("ServerScriptService", "ServerScriptService")
	local Services = H.inst("Folder", "Services", SSS)
	local StarterPlayer = H.inst("StarterPlayer", "StarterPlayer", nil, { CharacterWalkSpeed = 16, CharacterJumpPower = 50 })
	local services = { Players = Players, RunService = RunService, ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayer = StarterPlayer, Workspace = workspace }
	local game = { GetService = function(_, name)
		local s = services[name]
		if not s then
			s = H.inst(name, name)
			services[name] = s
		end
		return s
	end }
	W.game = game

	-- the stand-in Net: what a service registers and what it fires
	local Net = { handlers = {}, fired = {} }
	function Net.on(name, fn)
		Net.handlers[name] = fn
	end
	function Net.handle(name, fn)
		Net.handlers[name] = fn
	end
	function Net.fire(player, name, ...)
		table.insert(Net.fired, { player, name, ... })
	end
	function Net.fireAll(name, ...)
		table.insert(Net.fired, { nil, name, ... })
	end
	function Net.init() end
	W.Net = Net

	-- the stand-in MissionService
	local MS = { left = {}, calls = {}, refuse = nil }
	function MS.cooldownLeft(player, mission)
		local l = MS.left[player]
		return (l and l[mission]) or 0
	end
	function MS.startDirect(player, mission, pay)
		table.insert(MS.calls, { player = player, mission = mission, pay = pay, n = select("#", player, mission, pay) })
		if MS.refuse then
			return false, MS.refuse
		end
		player:SetAttribute("MissionId", mission)
		return true, nil
	end
	W.MS = MS

	local sharedMods: { [string]: any } = { Net = Net }
	-- (opts.realMission: the real MissionService is loaded instead of the stand-in; its own services are stand-ins the
	-- caller puts into W.serviceMods)
	local serviceMods: { [string]: any } = if opts.realMission then {} else { MissionService = MS }
	W.sharedMods, W.serviceMods = sharedMods, serviceMods

	local function env(scriptObj: any): any
		local e = table.clone(BASE)
		e.typeof = H.typeof
		e.Vector3, e.CFrame, e.Color3 = H.Vector3, H.CFrame, H.Color3
		-- (B2 2026-11-24: the rest of Roblox's datatypes the game's Config / DriveConfig / ChaseConfig build at require time)
		e.Vector2, e.UDim2, e.UDim, e.NumberRange, e.ColorSequence, e.NumberSequence = roblox.Vector2, roblox.UDim2, roblox.UDim, roblox.NumberRange, roblox.ColorSequence, roblox.NumberSequence
		e.ColorSequenceKeypoint, e.NumberSequenceKeypoint, e.TweenInfo, e.Rect, e.BrickColor = roblox.ColorSequenceKeypoint, roblox.NumberSequenceKeypoint, nil, roblox.Rect, roblox.BrickColor
		e.warn = function(...)
			if opts.warn then
				opts.warn(...)
			end
		end
		e.os = { clock = function() return W.clock end, time = function() return math.floor(W.unix) end, date = os.date }
		e.tick = function() return W.unix end
		e.task = {
			spawn = function(fn, ...) return fn(...) end,
			defer = function(fn, ...) return fn(...) end,
			delay = function() end,
			wait = function() return 0 end,
		}
		e.game, e.workspace, e.script = game, workspace, scriptObj
		e.Instance = { new = function(class) return H.inst(class, class) end }
		e.Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
		return e
	end

	local function token(kind: string, name: string): any
		return { __token = kind, __name = name }
	end
	-- what `script.Parent` and `ReplicatedStorage.Shared` hand out: tokens the fake require resolves
	-- (a sub-folder of Shared, e.g. Missions: a folder object whose children are "sub" tokens)
	local function subFolder(name: string): any
		local f = { Name = name, Parent = SharedFolder, ChildAdded = signal(), ChildRemoved = signal() }
		local function child(_, n)
			if H.exists(H.SRC .. "Shared/" .. name .. "/" .. n .. ".lua") then
				return { __token = "sub", __folder = name, __name = n }
			end
			return nil
		end
		f.WaitForChild, f.FindFirstChild = child, child
		return f
	end
	local function sharedChild(_, name)
		if fs.isDir(H.SRC .. "Shared/" .. name) then
			return subFolder(name)
		end
		if sharedMods[name] ~= nil or H.exists(base .. "Shared/" .. name .. ".lua") or H.exists(H.SRC .. "Shared/" .. name .. ".lua") then
			return token("shared", name)
		end
		return nil
	end
	SharedFolder.WaitForChild, SharedFolder.FindFirstChild = sharedChild, sharedChild
	function Services:WaitForChild(name) return if W:hasService(name) then token("service", name) else nil end
	function Services:FindFirstChild(name) return if W:hasService(name) then token("service", name) else nil end

	-- the services that exist in this world: the stand-ins a caller put in, and the three REAL ones this job stages
	-- (from the stage, or from src in a world of today's files). Any other service's name is simply not there, in both
	-- kinds of world alike (a real PoliceService must not be half-loaded from src in one and missing in the other).
	local REAL = { BankHeistService = true, StoreGuardService = true, MissionService = true }
	function W:hasService(name: string): boolean
		return serviceMods[name] ~= nil or (REAL[name] == true and H.exists(base .. "Server/Services/" .. name .. ".lua"))
	end
	local function pathOf(dir: string, name: string): string
		local p = base .. dir .. name .. ".lua"
		if not H.exists(p) then
			p = H.SRC .. dir .. name .. ".lua" -- (a module this job does not stage: today's)
		end
		return p
	end
	local function run(path: string, scriptObj: any, without: { string }?): any
		local e = env(scriptObj)
		e.require = function(tok: any)
			if type(tok) == "table" and tok.__token == "shared" then
				return W:shared(tok.__name)
			elseif type(tok) == "table" and tok.__token == "service" then
				return W:service(tok.__name)
			elseif type(tok) == "table" and tok.__token == "sub" then
				return W:sharedSub(tok.__folder, tok.__name)
			end
			error("s1_host: require of something that is no module token: " .. tostring(tok and tok.__name))
		end
		for _, name in without or {} do
			e[name] = nil
		end
		local fn = luau.load(H.read(path), { debugName = path, environment = e })
		return fn()
	end
	-- a file run the way a check tool loads it from disk: this world's globals and NO `script` (the garage-bank job's
	-- Studio checks loadstring src/Shared/BankHeist.lua in the command bar so); `without` = more globals such a tool
	-- does not have ({ "game", "require" }: tools/t1_dump's "pure data" loader). Not kept: a fresh table every call.
	function W:bare(path: string, without: { string }?): any
		return run(path, nil, without)
	end
	function W:shared(name: string): any
		if sharedMods[name] == nil then
			local sub = H.inst("ModuleScript", name)
			sub.Parent = SharedFolder
			-- (a module in a sub-folder of Shared is asked for by name through a chain of WaitForChild: not needed here)
			local scriptObj = { Name = name, Parent = SharedFolder }
			sharedMods[name] = run(pathOf("Shared/", name), scriptObj)
		end
		return sharedMods[name]
	end
	function W:service(name: string): any
		if serviceMods[name] == nil then
			local scriptObj = { Name = name, Parent = Services }
			serviceMods[name] = run(pathOf("Server/Services/", name), scriptObj)
		end
		return serviceMods[name]
	end
	-- a module in a sub-folder of Shared (Shared/Missions/Config): its script.Parent.Parent is Shared
	local subMods: { [string]: any } = {}
	function W:sharedSub(folder: string, name: string): any
		local id = folder .. "/" .. name
		if subMods[id] == nil then
			local sub = { Name = folder, Parent = SharedFolder }
			function sub:WaitForChild(n) return { __token = "sub", __folder = folder, __name = n } end
			function sub:FindFirstChild(n) return { __token = "sub", __folder = folder, __name = n } end
			local scriptObj = { Name = name, Parent = sub }
			local e = env(scriptObj)
			e.require = function(tok: any)
				if type(tok) == "table" and tok.__token == "shared" then
					return W:shared(tok.__name)
				elseif type(tok) == "table" and tok.__token == "sub" then
					return W:sharedSub(tok.__folder, tok.__name)
				end
				error("s1_host: require of something that is no module token")
			end
			local fn = luau.load(H.read(pathOf("Shared/" .. folder .. "/", name)), { debugName = id, environment = e })
			subMods[id] = fn()
		end
		return subMods[id]
	end

	-- a frame part at a path of names under Workspace
	function W:part(path: { string }, cf: any): any
		local at = workspace
		for i, name in path do
			local nxt = at:FindFirstChild(name)
			if not nxt then
				nxt = H.inst(if i == #path then "Part" else "Folder", name, at)
			end
			at = nxt
		end
		at.CFrame = cf
		at.Position = cf.Position
		return at
	end
	function W:store(id: string, cf: any): any
		return self:part({ "Map", "Stores", id, "Store", "Heist", "Origin" }, cf)
	end

	function W:player(name: string, userId: number): any
		local p = H.inst("Player", name, nil, { UserId = userId })
		local char = H.inst("Model", name)
		local hum = H.inst("Humanoid", "Humanoid", char, { Health = 100, SeatPart = nil, HipHeight = 2, WalkSpeed = 16, JumpPower = 50 })
		local root = H.inst("Part", "HumanoidRootPart", char, { Anchored = false, Size = H.Vector3.new(2, 2, 1), AssemblyLinearVelocity = H.Vector3.zero })
		root.CFrame = H.CFrame.new(0, 0, 0)
		root.Position = root.CFrame.Position
		p.Character = char
		p.hum, p.root = hum, root
		p.Parent = Players
		-- where the body is: sets CFrame and Position together
		function p:at(pos: any)
			root.CFrame = H.CFrame.new(pos)
			root.Position = pos
		end
		table.insert(W.players, p)
		return p
	end
	function W:leave(p: any)
		local i = table.find(W.players, p)
		if i then
			table.remove(W.players, i)
		end
		p.Parent = nil
		Players.PlayerRemoving:fire(p)
	end

	function W:advance(dt: number)
		W.clock += dt
		W.unix += dt
		W.serverTime += dt
	end
	function W:step(dt: number)
		W:advance(dt)
		-- a part whose CFrame a service set keeps its Position in step (the stand-in has no property setters)
		for _, p in W.players do
			if p.root.CFrame.Position ~= p.root.Position then
				p.root.Position = p.root.CFrame.Position
			end
		end
		RunService.Heartbeat:fire(dt)
	end
	-- start the services asked for: Init then Start (the Bootstrap's order)
	function W:boot(names: { string })
		local mods = {}
		for _, n in names do
			mods[n] = W:service(n)
		end
		for _, n in names do
			if mods[n].Init then mods[n]:Init() end
		end
		for _, n in names do
			if mods[n].Start then mods[n]:Start() end
		end
		return mods
	end
	return W
end

-- a tiny test tally
function H.tally(): any
	local T = { pass = 0, fail = 0, lines = {} }
	function T.ok(cond: any, what: string)
		if cond then
			T.pass += 1
		else
			T.fail += 1
			table.insert(T.lines, "FAIL: " .. what)
			print("  FAIL: " .. what)
		end
		return cond
	end
	function T.near(a: number, b: number, tol: number, what: string)
		return T.ok(type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol, string.format("%s (%s against %s, within %s)", what, tostring(a), tostring(b), tostring(tol)))
	end
	function T.done(name: string)
		print(string.format("%s: %d passed, %d failed", name, T.pass, T.fail))
		return T.fail
	end
	return T
end

return H
