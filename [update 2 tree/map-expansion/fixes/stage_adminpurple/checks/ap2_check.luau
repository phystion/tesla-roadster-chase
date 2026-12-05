--!nocheck
-- fixes/stage_adminpurple/checks/ap2_check.luau (ADMIN RED 2026-11-28, ROUND 2; Lune 0.10.5): A NEW EDITION OF THE ADMIN ABUSE
-- REWARDS. The MONEY RUN's own ladder ends in Admin Purple (as RUN FROM THE CIA's), its shared bar in the new trail Admin Red; no
-- event gives Admin Green's paint or BOOST any more. The game's own modules OFF THE ENGINE on ./v5_u_fake.luau (the server's
-- Lib/AdminEvent and Services/GarageService too, with the stand-ins in ./ap2_fakes/). "Before" = the project's src (= pre/src);
-- "after" = src + this stage's src over it. Run:
--   lune run "<MX>/fixes/stage_adminpurple/checks/ap2_check.luau"
--   K  the 11 staged files compile; pre/src = src; the inserted blocks are all the change where a file only gains lines (Config.lua:
--      staged minus its three marked blocks = pre; AdminEventBar and Lib/AdminEvent likewise); the coordinator's EVENT BAR TOP /
--      END ICON hunks kept byte for byte
--   D  the data: the Trail row AdminRed and its palette and sparkle (Admin Blue's numbers, red colours); Admin Blue's trail look
--      unchanged; EventConfig's new edition; the stand-in pictures; no ladder of any event gives an Admin Green item
--   S  the real Lib/AdminEvent on fakes, the same scenario before and after (3 players: fresh / owner of both green items / a late
--      joiner; a catch; the bar's last mark reached after the end): own 10 grants Paint.AdminPurple once, written after rec.own = 10;
--      shared 10 grants Trail.AdminRed once to every member, written after rec.shared = 10 (live and late); no green item granted;
--      every call of every other mark the same as before
--   G  the real GarageService: owners of the green paint / BOOST (and of Admin Red) equip them; a non-owner can neither equip nor buy
--      Admin Red; the Trail cards (UI/Garage.drawCard -> UI/CardArt) of every trail row before = after, Admin Red's glints red / white
--   B  the MONEY RUN's bar (UI/AdminEventBar): the last circle = the trail's stand-in picture; everything else the same as before
--   R  its results (UI/AdminRunResults): the whole event's cards end with the paint (Admin Purple's stand-in) and the trail; every
--      popup without the last marks the same as before
--   T  the toasts (Controllers/AdminAbuseController "eventPaid"): the shared 10th says EXCLUSIVE TRAIL; every other line as before
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local LuneTask = require("@lune/task")
local F = require("./v5_u_fake")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local STAGE = ROOT .. "[update 2 tree/map-expansion/fixes/stage_adminpurple/"
local ST = STAGE .. "src/"
local PRE = STAGE .. "pre/src/"
local SRC = ROOT .. "src/"
local FAKES = STAGE .. "checks/ap2_fakes/"
local V2 = roblox.Vector2.new
local V3 = roblox.Vector3.new
local RGB = roblox.Color3.fromRGB

local pass, fail = 0, 0
local fails, notes = {}, {}
local tally = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = tally[sec] or { 0, 0 }
	if ok then
		pass += 1
		tally[sec][1] += 1
	else
		fail += 1
		tally[sec][2] += 1
		table.insert(fails, name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function note(s)
	table.insert(notes, s)
end
local function firstDiff(a: string, b: string): string
	local la, lb = string.split(a, "\n"), string.split(b, "\n")
	for i = 1, math.max(#la, #lb) do
		if la[i] ~= lb[i] then
			return ("line %d:\n  before %s\n  after  %s"):format(i, tostring(la[i]), tostring(lb[i]))
		end
	end
	return "same"
end
local function ser(v: any, depth: number?): string
	depth = depth or 0
	if type(v) ~= "table" or depth > 6 then
		return if type(v) == "function" then "<fn>" else (typeof(v) .. ":" .. tostring(v))
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, tostring(k) .. "=" .. ser(v[k], depth + 1))
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

local FILES = {
	"Shared/Config.lua", "Shared/EventCosmetics.lua", "Shared/AdminAbuse/Config.lua", "Shared/AdminAbuse/EventConfig.lua", "Shared/CosmeticTiers.lua",
	"Client/UI/AdminRunResults.lua", "Client/UI/AdminEventBar.lua", "Client/UI/CardArt.lua", "Client/Controllers/AdminAbuseController.lua",
	"Server/Lib/AdminRun.lua", "Server/Lib/AdminEvent.lua",
}
local SERVER = {
	["Server/Lib/AdminRun.lua"] = "ServerScriptService.Lib.AdminRun",
	["Server/Lib/AdminEvent.lua"] = "ServerScriptService.Lib.AdminEvent",
	["Server/Services/GarageService.lua"] = "ServerScriptService.Services.GarageService",
}
local OVER_ST = {}
for _, f in FILES do
	OVER_ST[f] = ST .. f
end

-- a fresh world: src (+ the stage over it when `after`), the server modules, the stand-ins in `fakes` = { [DataModel path] = file }
local function world(after: boolean, screen: any?, fakes: any?, overExtra: any?)
	screen = screen or V2(1920, 1080)
	local over = if after then table.clone(OVER_ST) else {}
	for k, v in overExtra or {} do
		over[k] = v
	end
	local files = F.tree(SRC, over, { UISounds = true })
	for rel, path in SERVER do
		files[path] = if after and OVER_ST[rel] then OVER_ST[rel] else SRC .. rel
	end
	for path, file in fakes or {} do
		files[path] = file
	end
	local W = F.world({ files = files, screen = screen, inset = 36 })
	W.read = function(_, k)
		if k == "AbsolutePosition" then
			return V2(0, 0)
		elseif k == "AbsoluteSize" or k == "AbsoluteWindowSize" then
			return screen
		elseif k == "AbsoluteContentSize" then
			return V2(0, 600)
		end
		return nil
	end
	return W
end

---------------------------------------------------------------------------------------------------------------------
-- K  compile, pre, the blocks
---------------------------------------------------------------------------------------------------------------------
for _, f in FILES do
	local ok, err = pcall(function()
		luau.compile(fs.readFile(ST .. f))
	end)
	check("K compiles: " .. f, ok, err)
	check("K pre/src = the project's src today: " .. f, fs.readFile(PRE .. f) == fs.readFile(SRC .. f))
	note(("K %-44s pre %6d bytes, staged %6d bytes"):format(f, #fs.readFile(PRE .. f), #fs.readFile(ST .. f)))
end
-- staged minus blocks (each: the first line's text, its line count) = pre
local function minusBlocks(rel: string, blocks: { any }): (boolean, string)
	local staged = fs.readFile(ST .. rel)
	local nl = if string.find(staged, "\r\n", 1, true) then "\r\n" else "\n"
	local lines = string.split(staged, nl)
	for _, b in blocks do
		local at = nil
		for i, l in lines do
			if string.find(l, b[1], 1, true) then
				if at then
					return false, "two lines match " .. b[1]
				end
				at = i
			end
		end
		if not at then
			return false, "no line " .. b[1]
		end
		for _ = 1, b[2] do
			table.remove(lines, at)
		end
	end
	local same = table.concat(lines, nl) == fs.readFile(PRE .. rel)
	return same, if same then "" else firstDiff(fs.readFile(PRE .. rel), table.concat(lines, nl))
end
do
	local ok, d = minusBlocks("Shared/Config.lua", {
		{ "-- ADMIN PURPLE 2026-11-28 (RUN FROM THE CIA's last reward", 5 },
		{ "-- ADMIN RED 2026-11-28 (the MONEY RUN's shared bar's last reward", 4 },
		{ "-- ADMIN RED 2026-11-28 (the Admin Red trail): adminblue's four steps", 2 },
	})
	check("K Config.lua: staged minus its three marked blocks (5 + 4 + 2 lines) = pre, byte for byte", ok, d)
	local s = fs.readFile(ST .. "Shared/Config.lua")
	local _, nP = string.gsub(s, "ADMIN PURPLE 2026%-11%-28", "")
	local _, nR = string.gsub(s, "ADMIN RED 2026%-11%-28", "")
	check("K Config.lua: one ADMIN PURPLE mark, two ADMIN RED marks", nP == 1 and nR == 2, nP .. " / " .. nR)
	local okB, dB = minusBlocks("Client/UI/AdminEventBar.lua", { { "	elseif m.trail then", 12 } })
	check("K AdminEventBar: staged minus its one block (12 lines) = pre (= the coordinator's current file), byte for byte", okB, dB)
	for _, mark in { "EVENT BAR TOP 2026-11-28", "END ICON 2026-11-28" } do
		local pat = string.gsub(mark, "%-", "%%-")
		local _, a = string.gsub(fs.readFile(SRC .. "Client/UI/AdminEventBar.lua"), pat, "")
		local _, b = string.gsub(fs.readFile(ST .. "Client/UI/AdminEventBar.lua"), pat, "")
		check("K AdminEventBar: the coordinator's " .. mark .. " hunks there (" .. a .. " marks)", a > 0 and a == b)
	end
	local okE, dE = minusBlocks("Server/Lib/AdminEvent.lua", { { "if mark.trail then -- ADMIN RED", 3 } })
	check("K Lib/AdminEvent: staged minus its one block (3 lines) = pre", okE, dE)
	local okT, dT = minusBlocks("Shared/CosmeticTiers.lua", { { "-- ADMIN RED 2026-11-28 (the Admin Red trail, the MONEY RUN's group reward)", 9 } })
	check("K CosmeticTiers: staged minus its block (9 lines) = pre but for the one Span line", (function()
		if okT then
			return false
		end
		-- the Span line is the only other change
		local staged = fs.readFile(ST .. "Shared/CosmeticTiers.lua")
		local s2 = string.gsub(staged, "CosmeticTiers.Span = { cycle = 2.5, rainbow = 3.2, aurora = 6, adminblue = 2.4, adminred = 2.4 } %-%- %(adminred: ADMIN RED 2026%-11%-28, as adminblue%)",
			"CosmeticTiers.Span = { cycle = 2.5, rainbow = 3.2, aurora = 6, adminblue = 2.4 }")
		local lines = string.split(s2, "\n")
		for i, l in lines do
			if string.find(l, "-- ADMIN RED 2026-11-28 (the Admin Red trail, the MONEY RUN's group reward)", 1, true) then
				for _ = 1, 9 do
					table.remove(lines, i)
				end
				break
			end
		end
		return table.concat(lines, "\n") == fs.readFile(PRE .. "Shared/CosmeticTiers.lua")
	end)(), dT)
end

---------------------------------------------------------------------------------------------------------------------
-- D  the data
---------------------------------------------------------------------------------------------------------------------
print("section D", os.clock())
do
	local ok, err = pcall(function()
		local WA, WB = world(false), world(true)
		local GA, GB = WA.require("ReplicatedStorage.Shared.Config"), WB.require("ReplicatedStorage.Shared.Config")
		local CA, CB = WA.require("ReplicatedStorage.Shared.CosmeticTiers"), WB.require("ReplicatedStorage.Shared.CosmeticTiers")
		local EA, EB = WA.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig"), WB.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig")
		local XB = WB.require("ReplicatedStorage.Shared.EventCosmetics")
		local AB = WB.require("ReplicatedStorage.Shared.AdminAbuse.Config")
		local SkyB = WB.require("ReplicatedStorage.Shared.AdminAbuse.SkyConfig")
		local row = GB.findCosmetic("Trail", "AdminRed")
		local blue = GB.findCosmetic("Trail", "AdminBlue")
		check("D the Trail row AdminRed: named Admin Red, rarity Event, event \"Admin Abuse event\", anim adminred, sparkle adminred", row ~= nil and row.name == "Admin Red"
			and row.rarity == "Event" and row.event == "Admin Abuse event" and row.anim == "adminred" and row.sparkle == "adminred")
		check("D ... no price / crate / pass / robux / career / code; owned-only (the garage shows it to owners only)", row.cost == nil and row.crate == nil and row.pass == nil
			and row.robux == nil and row.career == nil and GB.ownedOnly(row) == true)
		check("D ... the last Trail row, right after Admin Blue's; unknown before", GB.Cosmetics.Trail[#GB.Cosmetics.Trail] == row and GB.Cosmetics.Trail[#GB.Cosmetics.Trail - 1] == blue
			and GA.findCosmetic("Trail", "AdminRed") == nil)
		local okCode = true
		for _, f in { "Server/Lib/RewardCodes.lua", "Server/Lib/OwnerGrants.lua", "Server/Services/CodeService.lua" } do
			if string.find(fs.readFile(SRC .. f), "AdminRed", 1, true) then
				okCode = false
			end
		end
		check("D ... no reward code or owner grant names it", okCode)
		local pr, pb = GB.AnimPalettes.adminred, GB.AnimPalettes.adminblue
		check("D palette adminred: 4 colours, adminblue's period (3.2)", pr ~= nil and #pr.colors == 4 and pr.period == pb.period)
		local reds = true
		for _, c in pr.colors do
			reds = reds and c[1] >= 180 and c[1] > c[2] + 40 and c[1] > c[3] + 40
		end
		check("D ... every colour a red (R 180+, well over G and B)", reds, ser(pr.colors))
		check("D ... a deep crimson, a hot red, a pale glint, a red-orange", pr.colors[1][1] < 200 and pr.colors[2][1] == 255 and pr.colors[3][2] > 150 and pr.colors[4][2] > pr.colors[2][2])
		check("D ... Span adminred = adminblue's (2.4)", CB.Span.adminred == CB.Span.adminblue and CB.Span.adminblue == 2.4)
		local sp, sa = CB.sparkleOf(row), CB.sparkleOf(blue)
		check("D sparkle adminred: the SAME twinkle and glint tables as Admin Blue's (every number shared)", sp ~= nil and sp.twinkle == sa.twinkle and sp.glint == sa.glint)
		check("D ... its colours white -> pale red -> hot red, its card glint pale red", ser(sp.colors) == ser({ { 255, 255, 255 }, { 255, 170, 150 }, { 255, 60, 40 } })
			and ser(sp.cardGlint) == ser({ 255, 190, 175 }))
		local sty = CB.style(row)
		check("D ... its tier look: Event's level, exclusive, flows adminred, sparkle on, no fire (as Admin Blue's with its own palette)",
			sty.level == CB.style(blue).level and sty.exclusive == true and sty.flow == "adminred" and sty.sparkle == true and sty.fire == false)
		-- Admin Blue's look: the same as before
		check("D Admin Blue's trail look unchanged: row, palette, sparkle table, Span, tier style", ser(GA.findCosmetic("Trail", "AdminBlue")) == ser(blue)
			and ser(GA.AnimPalettes.adminblue) == ser(pb) and ser(CA.Sparkle.admin) == ser(CB.Sparkle.admin) and CA.Span.adminblue == CB.Span.adminblue
			and ser(CA.style(GA.findCosmetic("Trail", "AdminBlue"))) == ser(CB.style(blue)) and CB.sparkleOf(blue).cardGlint == nil)
		local same = true
		for slot, rows in GA.Cosmetics do
			for i, r in rows do
				if ser(r) ~= ser(GB.Cosmetics[slot][i]) then
					same = false
				end
			end
		end
		check("D every cosmetic row of before the same after, in the same place (Admin Green's paint and BOOST rows among them)", same)
		check("D ... two rows more in all: Paint AdminPurple, Trail AdminRed", #GB.Cosmetics.Paint == #GA.Cosmetics.Paint + 1 and #GB.Cosmetics.Trail == #GA.Cosmetics.Trail + 1)
		check("D ... every other palette and sparkle table the same", (function()
			for k, v in GA.AnimPalettes do
				if ser(v) ~= ser(GB.AnimPalettes[k]) then
					return false
				end
			end
			for k, v in CA.Sparkle do
				if ser(v) ~= ser(CB.Sparkle[k]) then
					return false
				end
			end
			return true
		end)())
		-- EventConfig's new edition
		check("D EventConfig: PaintId AdminPurple (before AdminGreen), PaintColor = its row's, PaintBucketKey AdminPurpleBucket", EB.PaintId == "AdminPurple" and EA.PaintId == "AdminGreen"
			and EB.PaintColor == RGB(78, 8, 128) and EB.PaintBucketKey == "AdminPurpleBucket")
		check("D ... the same paint as RUN FROM THE CIA's (Config.Run.PaintId)", EB.PaintId == AB.Run.PaintId)
		check("D ... TrailSlot Trail, TrailId AdminRed, TrailColor = its row's, TrailIconKey AdminRedTrailIcon (an EventCosmetics.Images key, 0)",
			EB.TrailSlot == "Trail" and EB.TrailId == "AdminRed" and EB.TrailColor == RGB(row.color[1], row.color[2], row.color[3]) and EB.TrailIconKey == "AdminRedTrailIcon"
			and XB.Images.AdminRedTrailIcon == 0)
		check("D ... the shared bar's last mark is the trail (before the BOOST); isPrize true; every other shared mark the same",
			EB.Shared.Marks[10].trail == true and EB.Shared.Marks[10].boost == nil and EA.Shared.Marks[10].boost == true and EB.isPrize(EB.Shared.Marks[10]) == true
			and (function()
				for i = 1, 9 do
					if ser(EA.Shared.Marks[i]) ~= ser(EB.Shared.Marks[i]) then
						return false
					end
				end
				return #EB.Shared.Marks == 10 and EB.Shared.Marks[10].at == EA.Shared.Marks[10].at
			end)())
		check("D ... the own ladder the same marks (the last still the paint)", ser(EA.Own.Marks) == ser(EB.Own.Marks) and EB.Own.Marks[10].paint == true)
		local diffKeys = {}
		for k, v in EA do
			if ser(v) ~= ser(EB[k]) then
				table.insert(diffKeys, k)
			end
		end
		for k in EB do
			if EA[k] == nil then
				table.insert(diffKeys, "+" .. k)
			end
		end
		table.sort(diffKeys)
		check("D ... no other EventConfig field changed", table.concat(diffKeys, ",") == "+TrailColor,+TrailIconKey,+TrailId,+TrailSlot,+trailLayers,Icons,PaintBucketKey,PaintColor,PaintId,Shared",
			table.concat(diffKeys, ","))
		check("D ... Icons: only the four trail entries added", (function()
			for k, v in EA.Icons do
				if EB.Icons[k] ~= v then
					return false
				end
			end
			local n = 0
			for k in EB.Icons do
				if EA.Icons[k] == nil then
					n += 1
				end
			end
			return n == 4 and EB.Icons.trailArt == "" and EB.Icons.trailBase == "rbxassetid://72775359745098" and EB.Icons.trailFx == "rbxassetid://90096093698152"
				and EB.Icons.trailTop == "rbxassetid://88088256506914"
		end)())
		check("D ... isPrize as before for every other kind of mark", EB.isPrize({ paint = true }) and EB.isPrize({ wing = true }) and EB.isPrize({ boost = true })
			and not EB.isPrize({ cash = 5 }) and not EB.isPrize({ crate = "Pro" }))
		-- the pictures
		local CAI = WB.require("Players.Tester.PlayerScripts.UI.CardArt").Ids
		check("D the trail stand-in's three ids are the shop's TRAIL card art (UI/CardArt.Ids trail_base / _fx / _top)", EB.Icons.trailBase == CAI.trail_base
			and EB.Icons.trailFx == CAI.trail_fx and EB.Icons.trailTop == CAI.trail_top)
		local TL = EB.trailLayers()
		check("D trailLayers, nothing uploaded: base, the ribbons tinted 255, 48, 40, the white top", #TL == 3 and TL[1][1] == EB.Icons.trailBase and TL[1][2] == nil
			and TL[2][1] == EB.Icons.trailFx and TL[2][2] == RGB(255, 48, 40) and TL[3][1] == EB.Icons.trailTop and TL[3][2] == nil, ser(TL))
		XB.Images.AdminRedTrailIcon = 7777
		local TL2 = EB.trailLayers()
		XB.Images.AdminRedTrailIcon = 0
		check("D ... its picture uploaded (7777): that one picture", ser(TL2) == ser({ { "rbxassetid://7777" } }), ser(TL2))
		local PL = EB.paintLayers()
		check("D the MONEY RUN's paint picture, nothing uploaded: the shop's can + the plain layer tinted 78, 8, 128 (= the CIA run's)", #PL == 2
			and PL[1][1] == "rbxassetid://122253967811150" and PL[2][1] == "rbxassetid://121741065889829" and PL[2][2] == RGB(78, 8, 128)
			and ser(PL) == ser(AB.runPaintLayers()), ser(PL))
		check("D ... before: Admin Green's Astra picture", ser(EA.paintLayers()) == ser({ { "rbxassetid://127888263552450" } }))
		-- no ladder of any event gives a green item
		local given = {}
		local function add(slot, id)
			given[slot .. "." .. tostring(id)] = true
		end
		for _, m in AB.Run.Marks do
			if m.paint then add("Paint", AB.Run.PaintId) end
		end
		for _, list in { EB.Own.Marks, EB.Shared.Marks } do
			for _, m in list do
				if m.paint then add(EB.PaintSlot, EB.PaintId) end
				if m.wing then add(EB.WingSlot, EB.WingId) end
				if m.boost then add(EB.BoostSlot, EB.BoostId) end
				if m.trail then add(EB.TrailSlot, EB.TrailId) end
			end
		end
		for _, m in SkyB.Marks do
			if m.glider then add("Glider", m.glider) end
			if m.rims then add("Rims", "SkyRing") end
			if m.paint or m.boost or m.trail or m.wing then add("?", "a sky mark with a cosmetic") end
		end
		local keys = {}
		for k in given do
			table.insert(keys, k)
		end
		table.sort(keys)
		check("D the prizes of all three events now: Glider.Admin, Paint.AdminPurple, Rims.SkyRing, Trail.AdminRed: no Admin Green item, no repeat between the MONEY RUN's two ladders",
			table.concat(keys, ",") == "Glider.Admin,Paint.AdminPurple,Rims.SkyRing,Trail.AdminRed", table.concat(keys, ","))
		check("D no warning", #WA.warns == 0 and #WB.warns == 0, table.concat(WB.warns, " | "))
	end)
	check("D ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- S  the real Lib/AdminEvent on fakes
---------------------------------------------------------------------------------------------------------------------
print("section S", os.clock())
local function eventSim(after: boolean)
	local W = world(after, nil, { ["ServerScriptService.Lib.EventTally"] = FAKES .. "EventTally.lua" })
	local Event = W.require("ServerScriptService.Lib.AdminEvent")
	local E = W.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig")
	local log = {}
	local writes = {} -- [player name] = { "<slot>.<id> own=<n> shared=<n>" }
	local now, clock = 10000, 100
	Event.now = function()
		return now
	end
	Event.clock = function()
		return clock
	end
	Event.spawn = function(f, ...)
		f(...)
	end
	local tallyObj = nil
	local TallyFake = W.require("ServerScriptService.Lib.EventTally")
	Event.newTally = function()
		tallyObj = TallyFake.new({})
		return tallyObj
	end
	local list = {}
	rawget(W.find("Players"), "_p").GetPlayers = function()
		return table.clone(list)
	end
	local function newPlayer(name: string, owned: { [string]: { [string]: boolean } })
		local a = {}
		local p = { Name = name, Parent = {}, heat = 0, attrs = a }
		function p:SetAttribute(k, v)
			a[k] = v
		end
		function p:GetAttribute(k)
			return a[k]
		end
		local profile = { cash = 0, owned = {} }
		p.profile = profile
		p.back = {}
		writes[name] = {}
		for _, slot in { "Paint", "Trail", "BoostColor", "Wing" } do
			local back = table.clone(owned[slot] or {})
			p.back[slot] = back
			profile.owned[slot] = setmetatable({}, {
				__index = back,
				__newindex = function(_, k, v)
					local rec = profile.adminEvent or {}
					local line = ("%s.%s own=%s shared=%s"):format(slot, tostring(k), tostring(rec.own), tostring(rec.shared))
					table.insert(writes[name], line)
					table.insert(log, ("t=%.2f %s own %s"):format(now - 10000, name, line))
					back[k] = v
				end,
				__iter = function()
					return next, back
				end,
			})
		end
		return p
	end
	local chase = {}
	function chase:heatOf(p)
		return p.heat
	end
	function chase:difficultyOf(p)
		return if p.heat > 0 then { AdminEvent = true } else nil
	end
	function chase:startChase(p)
		p.heat = 1
		table.insert(log, ("t=%.2f %s chase"):format(now - 10000, p.Name))
		return true
	end
	function chase:setMode(p)
		p.heat = 0
	end
	function chase:bodyOf()
		return { Position = V3(0, 0, 0) }
	end
	local data = {}
	function data:get(p)
		return p.profile
	end
	function data:stats()
		return nil
	end
	function data:addCash(p, n, why)
		p.profile.cash += n
		table.insert(log, ("t=%.2f %s cash %d %s"):format(now - 10000, p.Name, n, tostring(why)))
	end
	function data:push() end
	function data:isPersistent()
		return true
	end
	local shop = {}
	function shop:giveCrate(p, tier, n)
		table.insert(log, ("t=%.2f %s crate %s x%d"):format(now - 10000, p.Name, tier, n))
		return true
	end
	local net = { fire = function(p, name, kind, payload)
		if name == "AdminAbuse" then
			local keys = {}
			for k, v in payload or {} do
				table.insert(keys, k .. "=" .. tostring(v))
			end
			table.sort(keys)
			table.insert(log, ("t=%.2f %s net %s {%s}"):format(now - 10000, p.Name, kind, table.concat(keys, ",")))
		end
	end }
	local drop = { supply = function() end, supplyStop = function() end }
	Event.bind({ chase = chase, data = data, shop = shop, net = net, drop = drop, set = function() end })
	local A = newPlayer("A", {})
	local B = newPlayer("B", { Paint = { AdminGreen = true, Blaze = true }, BoostColor = { AdminGreen = true }, Trail = { AdminBlue = true } })
	local C = newPlayer("C", { Paint = { AdminGreen = true } })
	list = { A, B }
	local goal = E.goal()
	Event.start("ev-new", now, now + 300, {})
	local t = 0
	while t < 330 do
		t += 0.25
		now += 0.25
		clock += 0.25
		if math.abs(t - 100) < 0.01 then
			tallyObj.n = math.floor(goal * 0.35) -- shared marks 1 .. 3
		elseif math.abs(t - 150) < 0.01 then
			B.heat = 0 -- caught: the go is over
			table.insert(log, ("t=%.2f B caught"):format(t))
		elseif math.abs(t - 200) < 0.01 then
			table.insert(list, C) -- a late joiner
		elseif math.abs(t - 220) < 0.01 then
			tallyObj.n = math.floor(goal * 0.95) -- marks 4 .. 9
		elseif math.abs(t - 310) < 0.01 then
			tallyObj.n = goal -- after the end: the last pick-ups of other servers reach the 10th ("eventLate")
		end
		for _, p in list do
			Event.ready(p, true)
		end
		Event.step(0.25)
	end
	return { log = log, writes = writes, A = A, B = B, C = C, warns = W.warns }
end
local function count(list, prefix)
	local n = 0
	for _, l in list do
		if string.sub(l, 1, #prefix) == prefix then
			n += 1
		end
	end
	return n
end
do
	local ok, err = pcall(function()
		local before = eventSim(false)
		local after = eventSim(true)
		local A, B, C = after.A, after.B, after.C
		local wA, wB, wC = after.writes.A, after.writes.B, after.writes.C
		check("S A (fresh): owned.Paint.AdminPurple written exactly once, with rec.own = 10 already written (written before paid)", count(wA, "Paint.AdminPurple") == 1
			and count(wA, "Paint.AdminPurple own=10 ") == 1, table.concat(wA, " | "))
		local function trailOk(w)
			local n, okOrder = 0, true
			for _, l in w do
				if string.find(l, "^Trail%.AdminRed") then
					n += 1
					okOrder = okOrder and string.find(l, "shared=10$") ~= nil
				end
			end
			return n == 1 and okOrder
		end
		check("S A: owned.Trail.AdminRed written exactly once, with rec.shared = 10 already written", trailOk(wA), table.concat(wA, " | "))
		check("S B (owns Admin Green paint + BOOST + Admin Blue's paint and trail): owned.Trail.AdminRed exactly once (rec.shared = 10 first)", trailOk(wB), table.concat(wB, " | "))
		check("S C (joined 200 s in, owns the green paint): owned.Trail.AdminRed exactly once (rec.shared = 10 first)", trailOk(wC), table.concat(wC, " | "))
		check("S the trail came AFTER the event's end, to all three (the late pick-ups: eventLate)", count(after.log, "") > 0 and (function()
			local n = 0
			for _, l in after.log do
				if string.find(l, "own Trail.AdminRed", 1, true) then
					local tt = tonumber(string.match(l, "^t=([%d%.]+)"))
					if tt and tt > 300 then
						n += 1
					end
				end
			end
			return n == 3
		end)())
		local green = 0
		for _, l in after.log do
			if string.find(l, "AdminGreen", 1, true) then
				green += 1
			end
		end
		check("S no Admin Green item granted to anyone (0 writes of Paint / BoostColor AdminGreen)", green == 0 and count(wA, "BoostColor") == 0 and count(wB, "BoostColor") == 0
			and count(wC, "BoostColor") == 0)
		check("S ... and nothing taken: B still owns Paint AdminGreen + Blaze, BoostColor AdminGreen, Trail AdminBlue; C Paint AdminGreen",
			B.back.Paint.AdminGreen and B.back.Paint.Blaze and B.back.BoostColor.AdminGreen and B.back.Trail.AdminBlue and C.back.Paint.AdminGreen)
		check("S the own ladder's paint only to whoever reached 4:00 in one go (A; B was caught at 2:30, C came late)", count(wA, "Paint.AdminPurple") == 1
			and count(wB, "Paint.AdminPurple") == 0 and count(wC, "Paint.AdminPurple") == 0)
		check("S before: A got Paint.AdminGreen and all three BoostColor.AdminGreen (the same scenario on the project's src)", count(before.writes.A, "Paint.AdminGreen") == 1
			and count(before.writes.A, "BoostColor.AdminGreen") == 1 and count(before.writes.B, "BoostColor.AdminGreen") == 1 and count(before.writes.C, "BoostColor.AdminGreen") == 1)
		-- every call the same but the two prizes
		local mapped = {}
		for _, l in before.log do
			l = string.gsub(l, "own Paint%.AdminGreen", "own Paint.AdminPurple")
			l = string.gsub(l, "own BoostColor%.AdminGreen", "own Trail.AdminRed")
			table.insert(mapped, l)
		end
		-- (the server walks its players in a table's order: compared player by player in order, and as a whole sorted)
		local function perPlayer(lines, who)
			local out = {}
			for _, l in lines do
				if string.find(l, "^t=[%d%.]+ " .. who .. " ") then
					table.insert(out, l)
				end
			end
			return table.concat(out, "\n")
		end
		local samePer, firstBad = true, ""
		for _, who in { "A", "B", "C" } do
			local x, y = perPlayer(mapped, who), perPlayer(after.log, who)
			if x ~= y then
				samePer = false
				firstBad = who .. ": " .. firstDiff(x, y)
			end
		end
		local sa, sb = table.clone(mapped), table.clone(after.log)
		table.sort(sa)
		table.sort(sb)
		local a, b = table.concat(sa, "\n"), table.concat(sb, "\n")
		check(("S every call of the scenario (%d lines: chases, cash, crates, eventPaid / eventLate / eventOver, grants) the same before and after but the two prizes' ids, player by player in order"):format(#after.log),
			samePer and a == b, if samePer then firstDiff(a, b) else firstBad)
		check("S ... the scenario reached both 10th marks and the late path", string.find(b, "net eventLate", 1, true) ~= nil and string.find(b, "kind=own,to=10", 1, true) ~= nil)
		check("S no warning", #before.warns == 0 and #after.warns == 0, table.concat(after.warns, " | "))
		note(("S A's writes: %s | B's: %s | C's: %s"):format(table.concat(wA, ", "), table.concat(wB, ", "), table.concat(wC, ", ")))
		note(("S cash paid after: A $%d, B $%d, C $%d"):format(A.profile.cash, B.profile.cash, C.profile.cash))
	end)
	check("S ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- G  equip (the real GarageService) + the Trail cards
---------------------------------------------------------------------------------------------------------------------
print("section G", os.clock())
do
	local ok, err = pcall(function()
		local W = world(true, nil, { ["ServerScriptService.Services.DataService"] = FAKES .. "DataService.lua" }, { ["Shared/Net.lua"] = FAKES .. "Net.lua" })
		local Garage = W.require("ServerScriptService.Services.GarageService")
		local Net = W.require("ReplicatedStorage.Shared.Net")
		local D = W.require("ServerScriptService.Services.DataService")
		Garage:Init()
		local function mk(owned)
			return { cash = 0, levels = {}, equipped = {}, owned = { Paint = owned.Paint or {}, BoostColor = owned.BoostColor or {}, Trail = owned.Trail or {} } }
		end
		local P1 = { Name = "Owner", GetAttribute = function() return nil end }
		local P2 = { Name = "Other", GetAttribute = function() return nil end }
		D.profiles[P1] = mk({ Paint = { AdminGreen = true }, BoostColor = { AdminGreen = true }, Trail = { AdminRed = true } })
		D.profiles[P2] = mk({})
		Net.handlers.Equip(P1, "Paint", "AdminGreen")
		Net.handlers.Equip(P1, "BoostColor", "AdminGreen")
		check("G an owner of the green paint and the green BOOST equips both (as before)", D.profiles[P1].equipped.Paint == "AdminGreen" and D.profiles[P1].equipped.BoostColor == "AdminGreen")
		Net.handlers.Equip(P1, "Trail", "AdminRed")
		check("G an owner of Admin Red equips it", D.profiles[P1].equipped.Trail == "AdminRed")
		Net.handlers.Equip(P2, "Trail", "AdminRed")
		Net.handlers.Buy(P2, "Trail", "AdminRed")
		check("G a non-owner can neither equip nor buy Admin Red (no price): nothing owned, nothing equipped, no cash taken", D.profiles[P2].equipped.Trail == nil
			and D.profiles[P2].owned.Trail.AdminRed == nil and D.profiles[P2].cash == 0)
		Net.handlers.Equip(P2, "Paint", "AdminGreen")
		check("G ... nor the green paint", D.profiles[P2].equipped.Paint == nil)
		-- the Trail cards
		local function cards(after: boolean): (string, any)
			local Wc = world(after)
			local G = Wc.require("Players.Tester.PlayerScripts.UI.Garage")
			local Cf = Wc.require("ReplicatedStorage.Shared.Config")
			local out, red = {}, nil
			for _, item in Cf.Cosmetics.Trail do
				for _, flat in { true, false } do
					local btn = Wc.inst("TextButton", "Card", Wc.playerGui)
					local okC, e = pcall(G.drawCard, btn, "Trail", item, 100, false, flat, false)
					if item.id == "AdminRed" then
						red = red or btn
						if not okC then
							error(e)
						end
					else
						table.insert(out, ("== %s %s\n%s"):format(item.id, tostring(flat), (F.dump(btn))))
						btn:Destroy()
					end
				end
			end
			return table.concat(out, "\n"), red
		end
		local a = cards(false)
		local b, red = cards(true)
		check("G every other Trail card (Admin Blue's with its ice-cyan glints among them), flat and not, the same before and after", a == b, firstDiff(a, b))
		local glints, tints = 0, {}
		for _, d in red:GetDescendants() do
			if string.sub(d.Name, 1, 5) == "Glint" then
				glints += 1
				tints[d.ImageColor3 == RGB(255, 190, 175) and "pale red" or (d.ImageColor3 == roblox.Color3.new(1, 1, 1) and "white" or tostring(d.ImageColor3))] = true
			end
		end
		check("G Admin Red's card: 8 glints, white and pale red (none ice cyan)", glints == 8 and tints["pale red"] and tints.white and (function()
			for k in tints do
				if k ~= "pale red" and k ~= "white" then
					return false
				end
			end
			return true
		end)(), glints)
		local fx = red:FindFirstChild("Effect", true)
		local g = fx and fx:FindFirstChildOfClass("UIGradient")
		local redSeq = g ~= nil
		if g then
			for _, kp in g.Color.Keypoints do
				redSeq = redSeq and kp.Value.R > kp.Value.G and kp.Value.R > kp.Value.B
			end
		end
		check("G ... its ribbons: the adminred palette along them (every keypoint red)", redSeq)
		check("G no warning", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("G ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- B  the MONEY RUN's bar
---------------------------------------------------------------------------------------------------------------------
print("section B", os.clock())
local function moneyBar(after: boolean)
	local W = world(after)
	local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminEventBar")
	local E = W.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig")
	local holder = W.inst("Frame", "Holder", W.playerGui)
	Bar.debugScreen = V2(1920, 1080)
	Bar.debugParent = holder
	Bar.now = function()
		return W.now
	end
	Bar.show()
	local dumps = {}
	for _, share in { 0, 0.55, 1 } do
		Bar.set({ untilT = W.now + E.Total - 1, total = math.floor(E.goal() * share), goal = E.goal(), go = W.now - 161, own = 2, shared = 3 })
		for _ = 1, 8 do
			W.now += 0.05
			Bar.step(0.05)
		end
		table.insert(dumps, (F.dump(holder, function(o)
			return o.Name == "Reward10"
		end)))
	end
	return W, holder, table.concat(dumps, "\n====\n")
end
do
	local ok, err = pcall(function()
		local WA, _, a = moneyBar(false)
		local WB, holder, b = moneyBar(true)
		check("B every part of the MONEY RUN's bar but the last reward (3 counts, 8 frames each) the same before and after", a == b, firstDiff(a, b))
		local slot = holder:FindFirstChild("Reward10", true)
		local disc = slot and slot:FindFirstChild("Disc")
		local ims = {}
		for _, c in disc:GetChildren() do
			if c.ClassName == "ImageLabel" then
				table.insert(ims, c)
			end
		end
		table.sort(ims, function(x, y)
			return x.ZIndex < y.ZIndex
		end)
		check("B the last circle: the shop's TRAIL card art, its ribbons tinted 255, 48, 40 (nothing uploaded)", #ims == 3 and ims[1].Image == "rbxassetid://72775359745098"
			and ims[2].Image == "rbxassetid://90096093698152" and ims[2].ImageColor3 == RGB(255, 48, 40) and ims[3].Image == "rbxassetid://88088256506914",
			#ims .. " " .. (ims[1] and ims[1].Image or ""))
		local cash = slot:FindFirstChild("Cash")
		check("B ... EXCLUSIVE under it; its ring the prize's (a gradient with the light going round)", cash ~= nil and cash.Text == "EXCLUSIVE"
			and disc:FindFirstChildOfClass("UIStroke") ~= nil and disc:FindFirstChildOfClass("UIStroke"):FindFirstChildOfClass("UIGradient") ~= nil)
		check("B ... no Admin Green BOOST picture", not string.find((F.dump(slot)), "84647059939513", 1, true))
		note(("B bar dump %d bytes compared"):format(#a))
		check("B no warning", #WA.warns == 0 and #WB.warns == 0, table.concat(WB.warns, " | "))
	end)
	check("B ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- R  the results
---------------------------------------------------------------------------------------------------------------------
print("section R", os.clock())
local OTHER = {
	{ "showEvent", { bags = 0, cash = 0, own = 0, shared = 0, best = 0 } },
	{ "showEvent", { bags = 1234, cash = 18450, own = 9, shared = 9, best = 230 } },
	{ "showEventMarks", { kind = "own", from = 1, to = 9 } }, { "showEventMarks", { kind = "shared", from = 4, to = 9 } },
	{ "show", { why = "caught", seconds = 400, paid = 4 } },
}
local function results(after: boolean, calls: any): (any, string)
	local W = world(after)
	local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
	R.debugScreen = V2(1920, 1080)
	local out = {}
	for _, c in calls do
		local g = R[c[1]](c[2])
		table.insert(out, ("== %s\n%s"):format(c[1], if g then (F.dump(g)) else "nil"))
		R.hide()
	end
	return W, table.concat(out, "\n")
end
do
	local ok, err = pcall(function()
		local _, a = results(false, OTHER)
		local WB, b = results(true, OTHER)
		check("R every MONEY RUN popup without the 10th marks (and a CIA one) the same before and after", a == b, firstDiff(a, b))
		note(("R popups: %d bytes of dump compared"):format(#a))
		local W = world(true)
		local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		R.debugScreen = V2(1920, 1080)
		local kinds = {}
		for _, it in R.itemsForEvent({ bags = 900, cash = 4000, own = 10, shared = 10, best = 240 }) do
			table.insert(kinds, it.kind .. (if it.tier then ":" .. it.tier else ""))
		end
		check("R the whole event's cards: cash, the crates, the paint, the trail (no boost)", table.concat(kinds, ",") == "cash,crate:Street,crate:Pro,prizePaint,prizeTrail", table.concat(kinds, ","))
		local Wb = world(false)
		local Rb = Wb.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		local kb = {}
		for _, it in Rb.itemsForEvent({ bags = 900, cash = 4000, own = 10, shared = 10, best = 240 }) do
			table.insert(kb, it.kind .. (if it.tier then ":" .. it.tier else ""))
		end
		check("R ... before: the paint and the BOOST", table.concat(kb, ",") == "cash,crate:Street,crate:Pro,prizePaint,prizeBoost", table.concat(kb, ","))
		local g = R.showEvent({ bags = 900, cash = 4000, own = 10, shared = 10, best = 240 })
		local plates = {}
		for _, d in g:GetDescendants() do
			if d.Name == "Amount" and d.Text == "EXCLUSIVE" then
				table.insert(plates, d.Parent)
			end
		end
		check("R two EXCLUSIVE cards", #plates == 2, #plates)
		local function imagesOf(p)
			local ims = {}
			for _, c in p:GetChildren() do
				if c.ClassName == "ImageLabel" then
					table.insert(ims, c)
				end
			end
			table.sort(ims, function(x, y)
				return x.ZIndex < y.ZIndex
			end)
			return ims
		end
		local paintOk, trailOk = false, false
		for _, p in plates do
			local ims = imagesOf(p)
			if #ims == 2 and ims[1].Image == "rbxassetid://122253967811150" and ims[2].ImageColor3 == RGB(78, 8, 128) then
				paintOk = true
			elseif #ims == 3 and ims[1].Image == "rbxassetid://72775359745098" and ims[2].ImageColor3 == RGB(255, 48, 40) and ims[3].Image == "rbxassetid://88088256506914" then
				trailOk = true
			end
		end
		check("R the paint's card: the can + the layer tinted Admin Purple's 78, 8, 128", paintOk)
		check("R the trail's card: the shop's TRAIL art, its ribbons in Admin Red's 255, 48, 40", trailOk)
		check("R no warning", #W.warns == 0 and #WB.warns == 0, table.concat(W.warns, " | "))
	end)
	check("R ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- T  the toasts
---------------------------------------------------------------------------------------------------------------------
print("section T", os.clock())
local function toasts(after: boolean): (boolean, any, any)
	local W = world(after, nil, nil, { ["Shared/Net.lua"] = FAKES .. "Net.lua" })
	local Net = W.require("ReplicatedStorage.Shared.Net")
	local Ctl = W.require("Players.Tester.PlayerScripts.Controllers.AdminAbuseController")
	local State = W.require("ReplicatedStorage.Shared.AdminAbuse.State")
	W.inst("Folder", State.FolderName, W.find("ReplicatedStorage"))
	local okS, errS = pcall(function()
		Ctl:Start()
	end)
	if not okS then
		return false, errS, nil
	end
	local out = {}
	for _, kind in { "own", "shared" } do
		for i = 1, 10 do
			Net.listeners.AdminAbuse("eventPaid", { kind = kind, from = i, to = i })
			table.insert(out, kind .. " " .. i .. ": " .. tostring(Ctl.last.eventPaid and Ctl.last.eventPaid.words))
		end
		Net.listeners.AdminAbuse("eventPaid", { kind = kind, from = 1, to = 10 })
		table.insert(out, kind .. " 1-10: " .. tostring(Ctl.last.eventPaid.words))
	end
	return true, out, W
end
do
	local okA, a = toasts(false)
	local okB, b = toasts(true)
	check("T the controller starts in the fake, before and after", okA and okB, if okA then b else a)
	if okA and okB then
		local same = true
		for i, l in a do
			local want = string.gsub(l, "EXCLUSIVE BOOST", "EXCLUSIVE TRAIL")
			if b[i] ~= want then
				same = false
			end
		end
		check("T every line the same as before but the shared 10th: EXCLUSIVE TRAIL for EXCLUSIVE BOOST", same and #a == #b, table.concat(b, " | "))
		check("T the shared 10th: \"EXCLUSIVE TRAIL\"; the own 10th: \"EXCLUSIVE PAINT\"", b[21] == "shared 10: EXCLUSIVE TRAIL" and b[10] == "own 10: EXCLUSIVE PAINT", b[21] .. " / " .. b[10])
		note("T after: " .. b[22] .. " || " .. b[11])
	end
end

---------------------------------------------------------------------------------------------------------------------
print("")
for _, n in notes do
	print("  " .. n)
end
local secs = {}
for s in tally do
	table.insert(secs, s)
end
table.sort(secs)
for _, s in secs do
	print(("  section %s: %d passed, %d failed"):format(s, tally[s][1], tally[s][2]))
end
for _, f in fails do
	print("FAIL " .. f)
end
print(("ap2_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
