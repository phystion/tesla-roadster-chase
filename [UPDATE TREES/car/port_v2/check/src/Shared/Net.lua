--!strict
-- Net: builds the remotes from NetDefs (server) or waits for them (client), and
-- wraps every server handler in a per-player rate limit + argument type check.
-- Breaches are logged, never silently dropped.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Defs = require(script.Parent.NetDefs)

local Net = {}
local IS_SERVER = RunService:IsServer()
local folder: Folder? = nil
local buckets: { [Player]: { [string]: { tokens: number, last: number } } } = {}
local lastWarn: { [Player]: number } = {}

local function remote(name: string): Instance
	assert(folder, "Net.init() first")
	local r = folder:FindFirstChild(name)
	if not r and not IS_SERVER then
		r = folder:WaitForChild(name, 10)
	end
	assert(r, "unknown remote " .. name)
	return r
end

function Net.init()
	if folder then
		return
	end
	if IS_SERVER then
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		for name in Defs.ToServer do
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
		for _, name in Defs.ToClient do
			if not f:FindFirstChild(name) then
				local r = Instance.new("RemoteEvent")
				r.Name = name
				r.Parent = f
			end
		end
		for name in Defs.Functions do
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = f
		end
		f.Parent = ReplicatedStorage
		folder = f
		Players.PlayerRemoving:Connect(function(p)
			buckets[p] = nil
			lastWarn[p] = nil
		end)
	else
		folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	end
end

local function allowed(player: Player, name: string, rate: number): boolean
	local now = os.clock()
	local pb = buckets[player]
	if not pb then
		pb = {}
		buckets[player] = pb
	end
	local b = pb[name]
	if not b then
		b = { tokens = rate * 2, last = now }
		pb[name] = b
	end
	b.tokens = math.min(math.max(rate * 2, 1), b.tokens + (now - b.last) * rate)
	b.last = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function breach(player: Player, name: string, why: string)
	local now = os.clock()
	if (lastWarn[player] or 0) + 5 < now then
		lastWarn[player] = now
		warn(("[Net] %s dropped %s from %s (%s)"):format(name, why, player.Name, player.UserId))
	end
end

local function typesOk(spec: { string }, ...): boolean
	local n = select("#", ...)
	if n < #spec then
		return false
	end
	for i, t in spec do
		local v = select(i, ...)
		if t ~= "any" and typeof(v) ~= t then
			return false
		end
		if t == "number" and (v ~= v or v == math.huge or v == -math.huge) then
			return false
		end
	end
	return true
end

-- SERVER ---------------------------------------------------------------------------

function Net.on(name: string, handler: (Player, ...any) -> ())
	local def = Defs.ToServer[name]
	assert(def, "not a ToServer event: " .. name)
	local r = remote(name) :: RemoteEvent
	r.OnServerEvent:Connect(function(player, ...)
		if not allowed(player, name, def.rate) then
			breach(player, name, "rate limit")
			return
		end
		if not typesOk(def.args, ...) then
			breach(player, name, "bad arguments")
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(("[Net] handler %s errored: %s"):format(name, tostring(err)))
		end
	end)
end

function Net.handle(name: string, handler: (Player, ...any) -> any)
	local def = Defs.Functions[name]
	assert(def, "not a Function: " .. name)
	local r = remote(name) :: RemoteFunction
	r.OnServerInvoke = function(player, ...)
		if not allowed(player, name, def.rate) then
			breach(player, name, "rate limit")
			return nil
		end
		if not typesOk(def.args, ...) then
			breach(player, name, "bad arguments")
			return nil
		end
		local ok, result = pcall(handler, player, ...)
		if not ok then
			warn(("[Net] function %s errored: %s"):format(name, tostring(result)))
			return nil
		end
		return result
	end
end

function Net.fire(player: Player, name: string, ...)
	(remote(name) :: RemoteEvent):FireClient(player, ...)
end

function Net.fireAll(name: string, ...)
	(remote(name) :: RemoteEvent):FireAllClients(...)
end

function Net.fireList(players: { Player }, name: string, ...)
	local r = remote(name) :: RemoteEvent
	for _, p in players do
		if p.Parent then
			r:FireClient(p, ...)
		end
	end
end

-- CLIENT ---------------------------------------------------------------------------

function Net.send(name: string, ...)
	(remote(name) :: RemoteEvent):FireServer(...)
end

function Net.invoke(name: string, ...): any
	local ok, result = pcall(function(...)
		return (remote(name) :: RemoteFunction):InvokeServer(...)
	end, ...)
	if ok then
		return result
	end
	warn("[Net] invoke failed", name, result)
	return nil
end

function Net.listen(name: string, fn: (...any) -> ()): RBXScriptConnection
	return (remote(name) :: RemoteEvent).OnClientEvent:Connect(fn)
end

return Net
