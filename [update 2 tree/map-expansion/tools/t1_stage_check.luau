--!nocheck
-- tools/t1_stage_check.luau (contract T1b): the staged scripts (fixes/stage_tunnels) against their pre copies.
--   1. the diff: only lines added or changed, every changed line and every added block marked "TUNNELS 2026-11-23" (or
--      inside a marked block), the pre copies equal to today's src\.
--   2. MapLayers (pre and staged) run on a fake GUI with the pilot's road network (tools/t1_data/RoadNetwork_t1.lua.txt):
--      WITHOUT Map.MXLand.Tunnels both give the same road rows and the same items per layer (exactly as today); WITH it the
--      `under` edges (and only they) go to the dashed layer, the rest as before.
--   3. PoliceService's helpers (tunnelsStand, underNode, underEdge, cut from the staged text and run) on Shared/Traffic's
--      graph of that network: which nodes the spawn helper now skips (with the folder), none without it.
--   lune run tools/t1_stage_check.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local ST = WORK .. "fixes/stage_tunnels/"
local H = require("./z2_harness")
local lines, fails = {}, 0
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(lines, s)
end
local function fail(fmt, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end
local function read(p) return (string.gsub(fs.readFile(p), "\r", "")) end
local FILES = { "Server/Services/PoliceService.lua", "Client/UI/MapLayers.lua", "Client/Controllers/FreeCamController.lua" }
-- 1. the diff (a line-by-line LCS: small files, fine)
for _, rel in FILES do
	local pre, new, src = read(ST .. "pre/src/" .. rel), read(ST .. "src/" .. rel), read(ROOT .. "src/" .. rel)
	if pre ~= src then fail("%s: pre is not today's src (another push since: re-make the stage)", rel) end
	local a, b = string.split(pre, "\n"), string.split(new, "\n")
	-- common prefix / suffix, then the middle by LCS
	local i0 = 1
	while i0 <= #a and i0 <= #b and a[i0] == b[i0] do i0 += 1 end
	local ea, eb = #a, #b
	while ea >= i0 and eb >= i0 and a[ea] == b[eb] do
		ea -= 1
		eb -= 1
	end
	local A, B = {}, {}
	for i = i0, ea do table.insert(A, a[i]) end
	for i = i0, eb do table.insert(B, b[i]) end
	local n, m = #A, #B
	local L = {}
	for i = 0, n do
		L[i] = {}
		for j = 0, m do L[i][j] = 0 end
	end
	for i = n - 1, 0, -1 do
		for j = m - 1, 0, -1 do
			L[i][j] = if A[i + 1] == B[j + 1] then L[i + 1][j + 1] + 1 else math.max(L[i + 1][j], L[i][j + 1])
		end
	end
	local removed, added, unmarked = {}, {}, {}
	local i, j = 0, 0
	while i < n or j < m do
		if i < n and j < m and A[i + 1] == B[j + 1] then
			i += 1
			j += 1
		elseif j < m and (i >= n or L[i][j + 1] >= L[i + 1][j]) then
			j += 1
			table.insert(added, B[j])
		else
			i += 1
			table.insert(removed, A[i])
		end
	end
	-- every added line: marked, or inside a block whose comment is marked (the block's lines follow its marked comment)
	local inBlock = false
	for _, l in added do
		if string.find(l, "TUNNELS 2026-11-23", 1, true) then
			inBlock = true
		elseif not inBlock and not string.match(l, "^%s*$") then
			table.insert(unmarked, l)
		end
	end
	say("%s: %d lines removed or changed, %d added (%d before the first mark)", rel, #removed, #added, #unmarked)
	for _, l in removed do say("    - %s", l) end
	if #unmarked > 0 then
		for _, l in unmarked do say("    unmarked + %s", l) end
		fail("%s: added lines before any mark", rel)
	end
	local ok, err = pcall(luau.compile, new)
	if not ok then fail("%s does not compile: %s", rel, tostring(err)) end
end
-- 2. MapLayers on a fake GUI
local rnText = read(WORK .. "tools/t1_data/RoadNetwork_t1.lua.txt")
local RN = H.roadNetwork(rnText)
local function fakeWorkspace(withTunnels)
	local tunnels = { Name = "Tunnels" }
	local land = { FindFirstChild = function(_, n) return if n == "Tunnels" and withTunnels then tunnels else nil end }
	local map = { FindFirstChild = function(_, n) return if n == "MXLand" then land else nil end }
	return { FindFirstChild = function(_, n) return if n == "Map" then map else nil end }
end
local function loadLayers(path, withTunnels)
	local made = {}
	local UIKit = {
		frame = function(parent, props)
			local f = { props = props, parent = parent, children = {} }
			function f:Destroy() end
			table.insert(made, f)
			return f
		end,
		corner = function() end,
		optional = function(n) return if n == "RoadNetwork" then RN else nil end,
	}
	local env = setmetatable({
		script = { Parent = { WaitForChild = function(_, n) return { __mod = n } end } },
		require = function(m) return if m.__mod == "UIKit" then UIKit elseif m.__mod == "MapData" then {} else error("require " .. tostring(m.__mod)) end,
		workspace = fakeWorkspace(withTunnels), Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, UDim2 = roblox.UDim2, Color3 = roblox.Color3,
		UDim = roblox.UDim, Instance = { new = function() return { Parent = nil } end }, Enum = roblox.Enum,
	}, { __index = _G })
	local M = luau.load(read(path), { debugName = path, environment = env })()
	return M, made
end
local function rows(M)
	local segs = M.roadSegments()
	local t = {}
	for _, s in segs do table.insert(t, string.format("%.3f,%.3f,%.3f,%.3f,%s,%s,%s", s[1], s[2], s[3], s[4], tostring(s[5]), tostring(s[6]), tostring(s[7]))) end
	table.sort(t)
	return t, segs
end
local function items(M)
	local canvas = {}
	local layers = M.new(canvas)
	local per = {}
	for _, cell in layers.order do
		for _, it in cell.items do per[it[1]] = (per[it[1]] or 0) + 1 end
	end
	return per
end
local Mp = loadLayers(ST .. "pre/src/Client/UI/MapLayers.lua", false)
local Ms0 = loadLayers(ST .. "src/Client/UI/MapLayers.lua", false)
local rp, rs0 = rows(Mp), rows(Ms0)
local same = #rp == #rs0
for i = 1, math.min(#rp, #rs0) do
	if rp[i] ~= rs0[i] then same = false end
end
local ip, is0 = items(Mp), items(Ms0)
local sameItems = true
for k, v in ip do
	if is0[k] ~= v then sameItems = false end
end
for k, v in is0 do
	if ip[k] ~= v then sameItems = false end
end
say("MapLayers without Map.MXLand.Tunnels: road rows today %d, staged %d, the same: %s; items per layer the same: %s", #rp, #rs0, tostring(same), tostring(sameItems))
if not same or not sameItems then fail("MapLayers draws differently without the tunnels") end
local Ms1 = loadLayers(ST .. "src/Client/UI/MapLayers.lua", true)
local _, segs1 = rows(Ms1)
local underRows, underLen = 0, 0
for _, s in segs1 do
	if s[8] then
		underRows += 1
		underLen += math.sqrt((s[3] - s[1]) ^ 2 + (s[4] - s[2]) ^ 2)
	end
end
local is1 = items(Ms1)
local lp = {}
for k, v in is1 do table.insert(lp, k .. " " .. v) end
table.sort(lp)
say("MapLayers with the tunnels: %d road rows under the ground (%.0f studs, drawn as %d dashes), items per layer: %s", underRows, underLen, is1.under or 0, table.concat(lp, ", "))
-- the other layers lose exactly the under rows' casing and fill
local lost = (ip.casing or 0) - (is1.casing or 0)
-- (the under edges join into their own polylines: where an under chain meets an open one (the west portal, the spiral's
-- top) today's single polyline is two, so its simplified rows may differ by one at each such meeting)
say("  the casing layer: %d items today, %d with the tunnels (%d casings not drawn for %d under rows; meetings of an under chain and an open one: 2)",
	ip.casing or 0, is1.casing or 0, lost, underRows)
if math.abs(lost - underRows) > 2 then fail("the casings lost (%d) are not the under rows (%d)", lost, underRows) end
-- 3. PoliceService's helpers on the real graph
do
	local text = read(ST .. "src/Server/Services/PoliceService.lua")
	local a = string.find(text, "local function tunnelsStand", 1, true)
	local b = string.find(text, "local function lineOfSight", 1, true)
	assert(a and b and b > a, "the helpers are not where they should be")
	-- (the helpers' text, up to the next function of today's)
	local chunk = string.sub(text, a, b - 1)
	chunk = string.gsub(chunk, "%-%- Nothing hides b from a.-$", "")
	local CC = H.chaseConfig(nil)
	local T = H.trafficModule(ROOT .. "src/Shared/Traffic.lua", CC)
	local g = T.graph(RN)
	for _, withT in { false, true } do
		local env = setmetatable({ workspace = fakeWorkspace(withT) }, { __index = _G })
		local f = luau.load(chunk .. "\nreturn tunnelsStand, underNode, underEdge\n", { debugName = "helpers", environment = env })
		local ts, un, ue = f()
		local skipped, names = 0, {}
		for name in g.nodes do
			if ts() and un(g, name) then
				skipped += 1
				if string.sub(name, 1, 5) ~= "MXT_V" and string.sub(name, 1, 6) ~= "MXT_SP" and string.sub(name, 1, 6) ~= "MXT_ET" and string.sub(name, 1, 6) ~= "MXT_WT" then
					table.insert(names, name)
				end
			end
		end
		local underEdges = 0
		for _, e in g.edges do
			if ue(e) then underEdges += 1 end
		end
		table.sort(names)
		say("PoliceService's helpers %s the folder: tunnelsStand %s; nodes the spawn helper skips %d (besides the ring's, the spiral's and the tubes' own: %s); edges `under` %d",
			if withT then "with" else "without", tostring(ts()), skipped, table.concat(names, " "), underEdges)
		if not withT and skipped > 0 then fail("nodes skipped without the folder") end
		if withT then
			for _, must in { "MXT_SF" } do
				if not un(g, must) then fail("%s should be skipped", must) end
			end
			for _, mustNot in { "MXT_WM", "MXT_ST", "MXJ_m300_m5720", "MXJ_1300_m5720", "MXJ_400_m5480" } do
				if un(g, mustNot) then fail("%s should not be skipped", mustNot) end
			end
		end
	end
end
say("")
say("RESULT: %d failed", fails)
fs.writeFile(WORK .. "tools/t1_data/t1_stage_check_last.txt", table.concat(lines, "\n") .. "\n")
