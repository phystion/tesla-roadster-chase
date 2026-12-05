-- m4_runcheck.luau (contract M4, round 3): RUNS a staged MapRoadNames.lua body on plain stand-ins (no Roblox) and says ok;
-- a Luau crash shows as exit 3 with no message (the one-constructor NEW_NAMES of round 3 did that).
-- Run: lune run m4_runcheck.luau <MapRoadNames.lua>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local path = process.args[1]
local src = fs.readFile(path)
local stub = setmetatable({}, { __index = function() return function() return stub end end })
local env = { script = { Parent = { WaitForChild = function() return 1 end } }, game = { GetService = function() return {} end }, require = function() return { F = { body = 1 }, optional = function() return nil end } end, typeof = typeof, Color3 = { fromRGB = function() return 1 end } }
setmetatable(env, { __index = _G })
print("run")
local ok, m = pcall(luau.load(src, { debugName = "MRN", environment = env }))
print("ok", ok, ok and "" or m)
