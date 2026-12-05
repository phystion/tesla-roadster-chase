--!nocheck
-- tools/z1c_traffic.luau (contract Z1c, 2026-11-23): the game's own traffic planner (src/Shared/Traffic.lua,
-- Traffic.build) run offline in Lune on today's road network and on Bowline revised, over a range of seeds. The z2 harness
-- (tools/z2_harness.luau, read only) loads the modules; its `Random` is a stand-in (xorshift32), NOT Roblox's, so one
-- seed's counts are not Studio's: what this measures is how each network fares over many seeds (how often the first
-- attempts schedule every tour), the revised one against today's. The network text is written as 60_world.lua "net" /
-- "slip" write it (tools/z1c_network.luau's writer = tools/z1b_network.luau's).
--   lune run tools/z1c_traffic.luau <variant> <first seed> <how many> [out file]
--     variant "src" = src's RoadNetwork as it stands (the flat Bowline, traffic variant B)
--             "z1c" = layouts/west_z1c.lua written into it
--   seed 0 = ChaseConfig's own seed (20261020 today), seed k = 20261020 + k
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local H = require("./z2_harness")

local ROOT = H.ROOT
local variant = process.args[1] or "src"
local seed0 = tonumber(process.args[2] or "0") or 0
local count = tonumber(process.args[3] or "1") or 1
local outPath = process.args[4]

local genv = getfenv(1)
local function env(): any
	return setmetatable({ Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, _G = {} }, { __index = genv })
end
local function loadText(text: string, name: string): any
	return luau.load(text, { debugName = name, environment = env() })()
end

local src = string.gsub(fs.readFile(ROOT .. "src/Shared/RoadNetwork.lua"), "\r", "")
local rnText
if variant == "src" then
	rnText = src
else
	-- (tools/z1c_network.luau writes the revised network: the same writer)
	local p = "tools/z1c_data/RoadNetwork_z1c.lua.txt"
	assert(fs.isFile(p), "run tools/z1c_network.luau first (it writes " .. p .. ")")
	rnText = string.gsub(fs.readFile(p), "\r", "")
end

local CC = H.chaseConfig(nil)
local out = {}
local function say(fmt: string, ...)
	local s = string.format(fmt, ...)
	table.insert(out, s)
	print(s)
end
local WATCH = { "WDiagT1", "WDiagT2", "WDiagT3", "WDiagT4", "WDiagT5", "TL6", "TL9", "TC1a", "TC1b1", "TC1b2", "TC1c1", "TC1c2", "TC1d1", "TC1d2", "TC1e", "TC1e1", "TC1e2", "TC1f" }
for k = 0, count - 1 do
	local seed = seed0 + k
	local T = H.trafficModule(ROOT .. "src/Shared/Traffic.lua", CC)
	local RN = H.roadNetwork(rnText)
	local t0 = os.clock()
	local wire, info = T.build(RN, if seed == 0 then nil else 20261020 + seed)
	local cpu = os.clock() - t0
	local empty = 0
	for _, t in wire.tours do
		if #t.cars == 0 then empty += 1 end
	end
	local drops = {}
	local dbg = T.lastDebug
	for ti, d in (if dbg and dbg.drops then dbg.drops else {}) do
		local why = d.why
		if type(why) == "table" then
			local parts = {}
			for kk, v in why do table.insert(parts, ("%s x%s"):format(tostring(kk), tostring(v))) end
			table.sort(parts)
			why = table.concat(parts, "; ")
		end
		table.insert(drops, ("tour %d len %.0f express %s blockers %s: %s"):format(ti, d.len or 0, tostring(d.express), tostring(d.nb), tostring(why)))
	end
	local roads = H.perRoad(T, RN, wire)
	local onD = {}
	for _, r in WATCH do
		if roads[r] then table.insert(onD, ("%s %.1f"):format(r, roads[r])) end
	end
	-- cars per 1,000 studs of road (each road's traffic edges, both ways together): Bowline's four against the grid's
	local len = {}
	for _, e in RN.Edges do
		if e.traffic and e.road then
			len[e.road] = (len[e.road] or 0) + (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude
		end
	end
	local function per(match: (string) -> boolean): (number, number)
		local c, l = 0, 0
		for r, L in len do
			if match(r) then
				c += roads[r] or 0
				l += L
			end
		end
		return c, l
	end
	local groups = {
		{ "Broadway", function(r) return string.sub(r, 1, 6) == "WDiagT" end },
		{ "Mill St", function(r) return r == "TL6" end },
		{ "Quay St", function(r) return r == "TL9" end },
		{ "Chandler Av", function(r) return string.sub(r, 1, 3) == "TC1" end },
		{ "grid streets", function(r) return string.match(r, "^WSt%d") ~= nil end },
		{ "grid avenues", function(r) return string.match(r, "^WAv%d") ~= nil end },
	}
	local dens = {}
	for _, g in groups do
		local c, l = per(g[2])
		if l > 0 then table.insert(dens, ("%s %.1f cars / %.0f studs = %.2f per 1,000"):format(g[1], c, l, c / l * 1000)) end
	end
	print("    density: " .. table.concat(dens, "; "))
	table.insert(out, "    density: " .. table.concat(dens, "; "))
	say("%s seed %d: %d cars, %d tours (%d empty), %d dropped, %d forced, attempt %d, %.1f s | %s", variant, seed, info.cars, info.tours, empty, info.droppedTours,
		info.forcedTurns, info.attempt, cpu, table.concat(onD, ", "))
	for _, d in drops do say("    DROP %s", d) end
	if outPath then fs.writeFile(outPath, table.concat(out, "\n") .. "\n") end
end
if outPath then fs.writeFile(outPath, table.concat(out, "\n") .. "\n") end
