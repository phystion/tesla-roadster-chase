--!nocheck
-- tools/f2_env.luau (contract F2, offline, Lune 0.10.5): the environment the F2 offline tools load the game's modules in.
-- LUNE 0.10.5's CFrame.lookAt IS WRONG: it mirrors the look direction's Z (lookAt(0, (0, 0, 1)) returns the identity,
-- LookVector (0, 0, -1); lookAt(0, (1, 0, 1)) looks along (0.71, 0, -0.71)); Roblox's looks at the target. Every
-- offline tool that runs RoadNetwork.edgeFrame (lanes, slip curves) through Lune's own lookAt gets lanes mirrored on
-- any edge that is not due east / west. Here lookAt is rebuilt from fromMatrix (checked below: fromMatrix, CFrame.new,
-- CFrame.Angles and products agree with Roblox) and asserted on load.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local V3 = roblox.Vector3
local RCF = roblox.CFrame
local E = {}
E.ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
E.WORK = E.ROOT .. "[update 2 tree/map-expansion/"

local function lookAt(at, target, upHint)
	local look = (target - at)
	if look.Magnitude < 1e-9 then
		return RCF.new(at)
	end
	look = look.Unit
	local up = upHint or V3.new(0, 1, 0)
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3.new(0, 0, 1))
	end
	right = right.Unit
	local up2 = right:Cross(look).Unit
	return RCF.fromMatrix(at, right, up2, -look)
end
local CF = setmetatable({ lookAt = lookAt }, { __index = RCF })
E.CFrame, E.Vector3 = CF, V3

-- the fix proved against Roblox's own conventions
do
	local cf = lookAt(V3.new(5, 1, 2), V3.new(5, 1, 3))
	assert((cf.LookVector - V3.new(0, 0, 1)).Magnitude < 1e-6, "lookAt look")
	assert((cf.RightVector - V3.new(-1, 0, 0)).Magnitude < 1e-6, "lookAt right (Roblox: facing +Z, right is -X)")
	assert(((cf * RCF.new(9, 0, 0)).Position - V3.new(-4, 1, 2)).Magnitude < 1e-6, "offset along the right")
	local c2 = lookAt(V3.zero, V3.new(1, 0, 0))
	assert((c2.RightVector - V3.new(0, 0, 1)).Magnitude < 1e-6, "facing +X, right is +Z")
	local t = c2 * RCF.Angles(0, math.pi, 0)
	assert((t.LookVector - V3.new(-1, 0, 0)).Magnitude < 1e-6, "turned round")
	local a = RCF.Angles(0, 0, math.rad(10))
	assert(math.abs(a.RightVector.Y - math.sin(math.rad(10))) < 1e-6, "roll")
end

function E.env(extra)
	local t = { Vector3 = V3, CFrame = CF, _G = setmetatable(extra or {}, { __index = _G }) }
	return setmetatable(t, { __index = _G })
end

function E.roads(path)
	local src = string.gsub(fs.readFile(path or (E.ROOT .. "src/Shared/RoadNetwork.lua")), "\r", "")
	return luau.load(src, { debugName = "RoadNetwork", environment = E.env() })()
end

return E
