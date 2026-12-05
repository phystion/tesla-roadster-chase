-- tools/sky_harness.lua (sky agent): load src modules straight from the file server into the races Studio
-- (edit mode; creates nothing): `script` / `require` are shimmed so a module's script.Parent / WaitForChild /
-- require reach the other src files, and anything without a src file is the real DataModel instance.
--   local H = loadstring(HS:GetAsync(".../tools/sky_harness.lua", true))()
--   local TrackKit = H.load("ReplicatedStorage/Shared/Race/TrackKit")
-- (setfenv turns off Luau's optimisations: never time a build through this; time the pushed modules)
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/src/"
local H = { loaded = {} }

local function enc(path: string): string
	return (string.gsub(path, " ", "%%20"))
end

local srcCache, dirCache = {}, {}
-- a GET with retries: only a real 404 counts as "not there" (the file server can drop a request when
-- several agents use it at once)
local function get(url: string): string | boolean
	for _ = 1, 4 do
		local ok, body = pcall(function()
			return HS:GetAsync(url, true)
		end)
		if ok then
			return body
		elseif string.find(tostring(body), "404", 1, true) then
			return false
		end
		task.wait(0.1)
	end
	error("file server not answering: " .. url)
end
-- The whole src tree is read up front (below): lookups run inside metamethods (script.Parent), which must
-- never yield, so after the prefetch they only read the caches.
local function getSrc(path: string)
	return srcCache[path] or false
end
local function getDir(path: string)
	return dirCache[path] or false
end
local function prefetch(dir: string)
	local listing = get(BASE .. (if dir == "" then "" else enc(dir) .. "/"))
	if type(listing) ~= "string" then
		return
	end
	if dir ~= "" then
		dirCache[dir] = listing
	end
	for href in string.gmatch(listing, 'href="([^"]+)"') do
		local name = (string.gsub(href, "%%20", " "))
		local sub = if dir == "" then "" else dir .. "/"
		if string.sub(name, -1) == "/" then
			prefetch(sub .. string.sub(name, 1, -2))
		elseif string.sub(name, -4) == ".lua" then
			local p = sub .. string.sub(name, 1, -5)
			local body = get(BASE .. enc(p) .. ".lua")
			srcCache[p] = if type(body) == "string" then (string.gsub(body, "\r", "")) else false
		end
	end
end

local function realAt(path: string): Instance?
	local parts = string.split(path, "/")
	local ok, cur = pcall(function()
		return game:GetService(parts[1])
	end)
	if not ok then
		return nil
	end
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

local Fake = {}
local fakes = {}
local function parentPath(path: string): string
	return (string.match(path, "^(.*)/[^/]+$")) or path
end
local function fake(path: string)
	if not fakes[path] then
		fakes[path] = setmetatable({ path = path }, Fake)
	end
	return fakes[path]
end
function H.node(path: string): any
	if getSrc(path) or getDir(path) then
		return fake(path)
	end
	return realAt(path)
end
Fake.__index = function(self, k)
	local path = rawget(self, "path")
	if k == "Parent" then
		return H.node(parentPath(path))
	elseif k == "Name" then
		return string.match(path, "([^/]+)$")
	elseif k == "ClassName" then
		return if getSrc(path) then "ModuleScript" else "Folder"
	elseif Fake[k] then
		return Fake[k]
	end
	return H.node(path .. "/" .. k)
end
function Fake.WaitForChild(self, name: string)
	return H.node(self.path .. "/" .. name)
end
function Fake.FindFirstChild(self, name: string)
	return H.node(self.path .. "/" .. name)
end
function Fake.IsA(self, cls: string): boolean
	if cls == "ModuleScript" or cls == "LuaSourceContainer" then
		return getSrc(self.path) ~= false
	end
	return cls == "Folder" or cls == "Instance"
end
function Fake.GetFullName(self): string
	return (string.gsub(self.path, "/", "."))
end
function Fake.GetChildren(self): { any }
	local out, seen = {}, {}
	local listing = getDir(self.path)
	if listing then
		for name in string.gmatch(listing, 'href="([^"/]+)%.lua"') do
			name = (string.gsub(name, "%%20", " "))
			seen[name] = true
			table.insert(out, fake(self.path .. "/" .. name))
		end
	end
	local real = realAt(self.path)
	if real then
		for _, c in real:GetChildren() do
			if not seen[c.Name] then
				table.insert(out, c)
			end
		end
	end
	return out
end

local function fakeRequire(x: any): any
	if type(x) == "table" and getmetatable(x) == Fake then
		return H.load(x.path)
	end
	return require(x)
end

-- extra (optional): more globals for this module only (e.g. a fake `os` clock); such a load is not cached
function H.load(path: string, extra: { [string]: any }?): any
	local m = H.loaded[path]
	if m ~= nil and not extra then
		return m
	end
	local src = getSrc(path)
	assert(src, "no src file for " .. path)
	local fn, err = loadstring(src, "=" .. path)
	assert(fn, err)
	local env = { script = fake(path), require = fakeRequire }
	for k, v in extra or {} do
		env[k] = v
	end
	setfenv(fn, setmetatable(env, { __index = getfenv(0) }))
	m = fn()
	if not extra then
		H.loaded[path] = m
	end
	return m
end

-- the sky agent's files: the Race folder and the feature controller (everything else stays the real Studio
-- instance: DriveConfig, AChassis, ...)
prefetch("ReplicatedStorage/Shared/Race")
do
	local p = "StarterPlayer/StarterPlayerScripts/Controllers/RaceFeatureController"
	local body = get(BASE .. enc(p) .. ".lua")
	srcCache[p] = if type(body) == "string" then (string.gsub(body, "\r", "")) else false
end
H.src = srcCache

-- compile every listed src path (syntax only)
function H.compile(paths: { string }): { string }
	local out = {}
	for _, p in paths do
		local src = getSrc(p)
		if not src then
			table.insert(out, p .. ": MISSING")
		else
			local fn, err = loadstring(src, "=" .. p)
			table.insert(out, p .. ": " .. (if fn then "ok " .. #src else "ERROR " .. tostring(err)))
		end
	end
	return out
end

return H
