--!nocheck
-- fixes/stage_jumppads/checks/j3_tool_check.luau (J3 2026-11-28; Lune): tools/j3_remove_jump_pads.lua on a FAKE place (not
-- Studio): Map.MXLand.Activities with the ten pads as the builder made them (each its part count from pre/J3's parts.json,
-- a LaunchZone tagged RaceLaunch, a board tagged ActivityBoard, a lamp tagged NightLight, RING TOSS's HoopZone tagged
-- RaceHoop), CAR GOLF's folder (Start, Paving.StartBase, Signs.Board and the course), LABS_CANNON and the five updrafts,
-- the stored copies. Runs dry -> apply -> check -> apply again -> undo -> check, and the refusals.
--   lune run j3_tool_check.luau      (exit 1 on a failure)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3

local MX = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local TOOL = fs.readFile(MX .. "tools/j3_remove_jump_pads.lua")
local pass, fail = 0, 0
local function check(name, ok, detail)
	if ok then
		pass += 1
	else
		fail += 1
		print("FAIL " .. name .. (if detail then ": " .. tostring(detail) else ""))
	end
end

local tags = setmetatable({}, { __mode = "k" }) -- [inst] = { tag = true }
local function newPlace()
	local all = {}
	local function inst(class, name, parent)
		local o = { ClassName = class, Name = name or class, _kids = {}, _attrs = {} }
		local mt = {}
		function o:GetChildren()
			return table.clone(o._kids)
		end
		function o:GetDescendants()
			local out = {}
			local function walk(x)
				for _, c in x._kids do
					table.insert(out, c)
					walk(c)
				end
			end
			walk(o)
			return out
		end
		function o:FindFirstChild(n, rec)
			for _, c in o._kids do
				if c.Name == n then
					return c
				end
			end
			if rec then
				for _, c in o:GetDescendants() do
					if c.Name == n then
						return c
					end
				end
			end
			return nil
		end
		function o:IsA(c)
			return c == o.ClassName or c == "Instance" or (c == "BasePart" and (o.ClassName == "Part" or o.ClassName == "WedgePart"))
				or (c == "Light" and o.ClassName == "SpotLight") or (c == "LuaSourceContainer" and (o.ClassName == "ModuleScript"))
		end
		function o:GetAttribute(k)
			return o._attrs[k]
		end
		function o:SetAttribute(k, v)
			o._attrs[k] = v
		end
		function o:GetFullName()
			local parts = {}
			local x = o
			while x and x.ClassName ~= "DataModel" do
				table.insert(parts, 1, x.Name)
				x = rawget(x, "_parent")
			end
			return table.concat(parts, ".")
		end
		function o:IsDescendantOf(a)
			local x = rawget(o, "_parent")
			while x do
				if x == a then
					return true
				end
				x = rawget(x, "_parent")
			end
			return false
		end
		function o:Destroy()
			o.Parent = nil
		end
		mt.__index = function(_, k)
			if k == "Parent" then
				return rawget(o, "_parent")
			end
			for _, c in rawget(o, "_kids") do
				if rawget(c, "Name") == k then
					return c
				end
			end
			return nil
		end
		mt.__newindex = function(_, k, v)
			if k == "Parent" then
				local old = rawget(o, "_parent")
				if old then
					for i, c in old._kids do
						if c == o then
							table.remove(old._kids, i)
							break
						end
					end
				end
				rawset(o, "_parent", v)
				if v then
					table.insert(v._kids, o)
				end
			else
				rawset(o, k, v)
			end
		end
		setmetatable(o, mt)
		if parent then
			o.Parent = parent
		end
		table.insert(all, o)
		return o
	end
	local game = inst("DataModel", "Game")
	local ws = inst("Workspace", "Workspace", game)
	local SS = inst("ServerStorage", "ServerStorage", game)
	local RS = inst("ReplicatedStorage", "ReplicatedStorage", game)
	local SP = inst("StarterPlayer", "StarterPlayer", game)
	local map = inst("Folder", "Map", ws)
	local land = inst("Folder", "MXLand", map)
	local acts = inst("Folder", "Activities", land)
	local P = { game = game, ws = ws, SS = SS, map = map, acts = acts, inst = inst }
	local function tag(o, t)
		tags[o] = tags[o] or {}
		tags[o][t] = true
	end
	P.tag = tag
	local function place(id, kind, nParts, extra)
		local f = inst("Folder", id, acts)
		f:SetAttribute("Activity", id)
		f:SetAttribute("Kind", kind)
		local zones = inst("Folder", "Zones", f)
		local z = inst("Part", "LaunchZone", zones)
		z:SetAttribute("Activity", id)
		z:SetAttribute("LaunchV", 70)
		z:SetAttribute("MX", "activities")
		tag(z, "RaceLaunch")
		local signs = inst("Folder", "Signs", f)
		local b = inst("Part", "Board", signs)
		b:SetAttribute("ActivityBoard", id)
		tag(b, "ActivityBoard")
		local lamps = inst("Folder", "Lamps", f)
		local lm = inst("Model", "ActivityLamp", lamps)
		local glow = inst("Part", "Glow", lm)
		tag(glow, "NightLight")
		local sp = inst("SpotLight", "SpotLight", glow)
		tag(sp, "NightLight")
		local made = 3
		local parts = inst("Folder", "Pad", f)
		for i = made + 1, nParts do
			inst("Part", "Rim", parts)
		end
		if extra then
			extra(f)
		end
		return f
	end
	P.place = place
	return P
end

local TEN = {
	{ "PAD_ROADJUMP", 48 }, { "PAD_MESA", 47 }, { "PAD_FARMDARTS", 42 }, { "PAD_SEADARTS", 45 }, { "PAD_RINGTOSS", 64 }, { "PAD_SALTHOP", 47 },
	{ "PAD_FROSTDARTS", 39 }, { "PAD_RIDGEHOP", 44 }, { "PAD_DUNEHOP", 44 }, { "PAD_LAGOON", 45 },
}

local function build(opts)
	local P = newPlace()
	for _, t in TEN do
		if not (opts and opts.skip == t[1]) then
			P.place(t[1], "pad", t[2], function(f)
				if t[1] == "PAD_RINGTOSS" then
					local rings = P.inst("Folder", "Rings", f)
					local ring = P.inst("Model", "TossRing", rings)
					local hz = P.inst("Part", "HoopZone", ring)
					P.tag(hz, "RaceHoop")
					P.inst("Part", "Ring", ring) -- (so the extra 2 are inside the count: remove 2 Rims)
					local rims = f:FindFirstChild("Pad")
					rims:GetChildren()[1].Parent = nil
					rims:GetChildren()[1].Parent = nil
				end
			end)
		end
	end
	P.place("LABS_CANNON", "pad", 68)
	for _, id in { "UP_DUSTDEVIL", "UP_WINDFALL", "UP_GULLLIFT", "UP_SNOWSPOUT", "UP_WATERSPOUT" } do
		local f = P.place(id, "updraft", 57)
		local fl = f:FindFirstChild("Zones")
		local col = P.inst("Part", "UpdraftColumn", fl)
		P.tag(col, "RaceFloat")
	end
	-- golf
	local g = P.inst("Folder", "GOLF_UPLAND", P.acts)
	g:SetAttribute("Activity", "GOLF_UPLAND")
	g:SetAttribute("Kind", "golf")
	local start = P.inst("Folder", "Start", g)
	P.inst("Part", "StartRing", start)
	local sp = P.inst("Part", "StartPad", start)
	sp:SetAttribute("Activity", "GOLF_UPLAND")
	P.inst("Part", "StartMark", start)
	local paving = P.inst("Folder", "Paving", g)
	P.inst("Part", "Apron", paving)
	local sb = P.inst("Part", "StartBase", paving)
	sb:SetAttribute("G2b", true)
	local signs = P.inst("Folder", "Signs", g)
	local board = P.inst("Part", "Board", signs)
	board:SetAttribute("ActivityBoard", "GOLF_UPLAND")
	P.tag(board, "ActivityBoard")
	P.inst("Part", "Post", signs)
	P.inst("Part", "Post", signs)
	local course = P.inst("Folder", "Golf", g)
	for _ = 1, 40 do
		P.inst("Part", "Green", course)
	end
	-- the stored copies and the map scripts
	local mt2 = P.inst("Folder", "MT2Assets", P.SS)
	local orig = P.inst("Folder", "MapOriginals", mt2)
	for _, n in { "MinimapPOI", "MapData", "MapRoadNames" } do
		local v = P.inst("StringValue", n, orig)
		v.Value = "-- " .. n .. " text with THE LAGOON and JUMP LANE (other places) and no pad"
	end
	return P
end

local function runTool(P, mode)
	local CS = {
		GetTags = function(_, o)
			local out = {}
			for t in tags[o] or {} do
				table.insert(out, t)
			end
			table.sort(out)
			return out
		end,
		RemoveTag = function(_, o, t)
			if tags[o] then
				tags[o][t] = nil
			end
		end,
		AddTag = function(_, o, t)
			tags[o] = tags[o] or {}
			tags[o][t] = true
		end,
		HasTag = function(_, o, t)
			return tags[o] ~= nil and tags[o][t] == true
		end,
		GetTagged = function(_, t)
			local out = {}
			for o, set in tags do
				if set[t] then
					table.insert(out, o)
				end
			end
			return out
		end,
	}
	local waypoints = {}
	local services = {
		CollectionService = CS,
		ChangeHistoryService = { SetWaypoint = function(_, n)
			table.insert(waypoints, n)
		end },
		ServerStorage = P.SS,
		StarterPlayer = P.game:FindFirstChild("StarterPlayer"),
		ReplicatedStorage = P.game:FindFirstChild("ReplicatedStorage"),
	}
	local game = setmetatable({ Name = "Game" }, { __index = function(_, k)
		if k == "GetService" then
			return function(_, n)
				return services[n]
			end
		elseif k == "FindFirstChild" then
			return function(_, n)
				return P.game:FindFirstChild(n)
			end
		end
		return nil
	end })
	P.ws.GetPartBoundsInRadius = function()
		return {}
	end
	local env = setmetatable({
		game = game,
		workspace = P.ws,
		_G = { J3_MODE = mode },
		Instance = { new = function(class)
			return P.inst(class, class, nil)
		end },
		Vector3 = V3,
		OverlapParams = { new = function()
			return {}
		end },
		Enum = setmetatable({}, { __index = function(_, k)
			return setmetatable({}, { __index = function(_, k2)
				return k .. "." .. k2
			end })
		end }),
	}, { __index = _G })
	local fn = luau.load(TOOL, { debugName = "j3_tool", environment = env })
	local ok, res = pcall(fn)
	return if ok then res else "ERROR " .. tostring(res), waypoints
end

-- the whole round trip
do
	local P = build()
	local before = {}
	for _, d in P.ws:GetDescendants() do
		before[d] = { parent = d.Parent, name = d.Name, tags = table.concat((function()
			local out = {}
			for t in tags[d] or {} do
				table.insert(out, t)
			end
			table.sort(out)
			return out
		end)(), ",") }
	end
	local dry = runTool(P, "dry")
	check("dry: no refusal, nothing written", type(dry) == "string" and string.find(dry, "nothing written", 1, true) ~= nil and not string.find(dry, "REFUSED", 1, true), dry)
	check("dry: every pad matches the builder's part count", not string.find(dry, "DIFFERS", 1, true), dry)
	check("dry: the ten listed", select(2, string.gsub(dry, "PAD_", "")) >= 10)
	check("dry moved nothing", P.acts:FindFirstChild("PAD_MESA") ~= nil and P.SS:FindFirstChild("MXRemoved") == nil)
	local applied, wp = runTool(P, "apply")
	check("apply: applied", string.find(applied, "APPLIED: 13 instances moved (10 pads' folders, 3 golf pieces)", 1, true) ~= nil, applied)
	check("apply: two waypoints", #wp == 2)
	local store = P.SS:FindFirstChild("MXRemoved"):FindFirstChild("JumpPads")
	local gstore = P.SS:FindFirstChild("MXRemoved"):FindFirstChild("GolfStart")
	check("apply: the ten in MXRemoved.JumpPads.<id>, golf's three in MXRemoved.GolfStart", store and #store:GetChildren() == 10 and gstore and #gstore:GetChildren() == 3)
	local leftTags = 0
	for _, d in store:GetDescendants() do
		leftTags += #(runTool and (function()
			local out = {}
			for t in tags[d] or {} do
				table.insert(out, t)
			end
			return out
		end)())
	end
	check("apply: no tag left on anything moved", leftTags == 0, tostring(leftTags))
	check("apply: nothing of the ten left under Map.MXLand.Activities", (function()
		for _, t in TEN do
			if P.acts:FindFirstChild(t[1]) then
				return false
			end
		end
		return true
	end)())
	local g = P.acts:FindFirstChild("GOLF_UPLAND")
	check("apply: golf's course stays, its START pad and board gone", g and g:FindFirstChild("Golf") and #g.Golf:GetChildren() == 40 and not g:FindFirstChild("Start") and not g:FindFirstChild("Signs")
		and not g.Paving:FindFirstChild("StartBase") and g.Paving:FindFirstChild("Apron"))
	check("apply: LABS_CANNON and the updrafts untouched", P.acts:FindFirstChild("LABS_CANNON") and P.acts:FindFirstChild("UP_DUSTDEVIL"))
	local chk = runTool(P, "check")
	check("check after apply: RESULT 0", string.find(chk, "RESULT 0 things", 1, true) ~= nil, chk)
	local again = runTool(P, "apply")
	check("apply again: everything already in the store, nothing moved", string.find(again, "already in the store", 1, true) ~= nil and #store:GetChildren() == 10, again)
	local undo, wp2 = runTool(P, "undo")
	check("undo: back", string.find(undo, "undo: 13 instances back", 1, true) ~= nil and #wp2 == 2, undo)
	local same = true
	for d, b in before do
		local t = (function()
			local out = {}
			for tg in tags[d] or {} do
				table.insert(out, tg)
			end
			table.sort(out)
			return table.concat(out, ",")
		end)()
		if d.Parent ~= b.parent or d.Name ~= b.name or t ~= b.tags or d:GetAttribute("J3Tags") ~= nil or d:GetAttribute("J3Parent") ~= nil then
			same = false
		end
	end
	check("undo: every instance exactly where it stood, its name, its tags, no J3 attribute left", same)
	check("undo: the store folders gone (they were the tool's own)", P.SS:FindFirstChild("MXRemoved"):FindFirstChild("JumpPads") == nil and P.SS:FindFirstChild("MXRemoved"):FindFirstChild("GolfStart") == nil)
	local chk2 = runTool(P, "check")
	check("check after undo: it sees the pads back (not 0)", string.find(chk2, "RESULT 0 things", 1, true) == nil, chk2)
end

-- refusals
do
	local P = build({ skip = "PAD_MESA" })
	local res = runTool(P, "apply")
	check("a pad missing (not in the map, not in the store): apply refuses and moves nothing", string.find(res, "REFUSED", 1, true) ~= nil and string.find(res, "PAD_MESA", 1, true) ~= nil
		and P.SS:FindFirstChild("MXRemoved") == nil and P.acts:FindFirstChild("PAD_ROADJUMP") ~= nil, res)
	local P2 = build()
	P2.acts:FindFirstChild("PAD_SEADARTS"):SetAttribute("Kind", "trial")
	local r2 = runTool(P2, "apply")
	check("a folder that is not the builder's (Kind): refused", string.find(r2, "REFUSED", 1, true) ~= nil and P2.SS:FindFirstChild("MXRemoved") == nil, r2)
	local P3 = build()
	runTool(P3, "apply")
	P3.acts.Parent = nil -- (where they stood is gone)
	local r3 = runTool(P3, "undo")
	check("undo with the old parents gone: refused, nothing moved", string.find(r3, "REFUSED", 1, true) ~= nil and #P3.SS.MXRemoved.JumpPads:GetChildren() == 10, r3)
	local P4 = build()
	P4.SS:FindFirstChild("MT2Assets").MapOriginals.MinimapPOI.Value = "{ name = \"SEA DARTS\" }"
	runTool(P4, "apply")
	local r4 = runTool(P4, "check")
	check("check reads the stored copies (a pad name planted in one: found)", string.find(r4, "SEA DARTS", 1, true) ~= nil and string.find(r4, "RESULT 0", 1, true) == nil, r4)
end

print(("j3_tool_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
