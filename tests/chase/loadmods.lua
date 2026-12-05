-- Test helper (Edit VM, no scripts created): loads project modules over the local file
-- server with a fake `script` so `script.Parent:WaitForChild(name)` + require resolve to
-- other loaded modules. Paste in front of a test body; call M("Traffic") etc.
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/src/Shared/"
local cache = {}
local M
local fakeParent = {}
function fakeParent:WaitForChild(name)
	return { __mod = name }
end
function fakeParent:FindFirstChild(name)
	return { __mod = name, IsA = function() return true end }
end
M = function(name)
	if cache[name] then
		return cache[name]
	end
	local src = HS:GetAsync(BASE .. name .. ".lua", true)
	local fn, err = loadstring(src, "=" .. name)
	assert(fn, err)
	local env = setmetatable({
		script = { Parent = fakeParent, Name = name },
		require = function(x)
			if type(x) == "table" and x.__mod then
				return M(x.__mod)
			end
			return require(x)
		end,
	}, { __index = getfenv(0) })
	setfenv(fn, env)
	cache[name] = fn()
	return cache[name]
end
