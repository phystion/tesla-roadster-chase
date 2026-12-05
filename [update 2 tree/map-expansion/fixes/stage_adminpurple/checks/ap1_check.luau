--!nocheck
-- fixes/stage_adminpurple/checks/ap1_check.luau (ADMIN PURPLE 2026-11-28; Lune 0.10.5): RUN FROM THE CIA's last reward is the new paint
-- Admin Purple, by the game's own modules OFF THE ENGINE on ./v5_u_fake.luau (a copy of fixes/stage_v5/checks/v5_u_fake.luau: no layout
-- engine, no rendering, no tweens played). "Before" = the project's src (= pre/src); "after" = src + this stage's src over it. Run:
--   lune run "<MX>/fixes/stage_adminpurple/checks/ap1_check.luau"
--   K  every staged file compiles; Config.lua's change is the one marked hunk (staged minus it = pre, byte for byte)
--   D  the data: the AdminPurple row (galaxy, Event, owned-only, no price / crate / pass), its EventCosmetics images (0) and Paints row;
--      Admin Green's Paint and BOOST rows, every other cosmetic row, every Admin Green image and Paints row the same as before;
--      Config.Run: PaintId, the colours (purple, not near-black), every other field the same; the MONEY RUN's paint still Admin Green and
--      its picture the same; runPaintLayers / paintPrize in three image states; MenuKit.BucketGalaxy, Visuals' tiles
--   B  the CIA bar (UI/AdminRunBar, 1920 x 1080): the last circle draws the stand-in in the paint's violet; EXCLUSIVE, the ring, the sheen,
--      the glow in purples; every other part of the bar the same as before
--   R  the results (UI/AdminRunResults): the run's paint card (plate, outline, word); every other popup the same as before
--   S  the server (Lib/AdminRun on fakes): the last mark grants owned.Paint.AdminPurple exactly once, with and without Admin Green owned;
--      a finished record of THIS run gives nothing; before: Admin Green
--   G  the garage: the row hidden from a non-owner (Config.ownedOnly), its card draws
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local F = require("./v5_u_fake")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local STAGE = ROOT .. "[update 2 tree/map-expansion/fixes/stage_adminpurple/"
local ST = STAGE .. "src/"
local PRE = STAGE .. "pre/src/"
local SRC = ROOT .. "src/"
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
-- a table as text, keys sorted (Color3 etc. by tostring)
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

local FILES = { "Shared/Config.lua", "Shared/EventCosmetics.lua", "Shared/AdminAbuse/Config.lua", "Client/UI/AdminRunResults.lua", "Server/Lib/AdminRun.lua" }
local OVER_ST = {}
for _, f in FILES do
	OVER_ST[f] = ST .. f
end

local function world(after: boolean, screen: any?)
	screen = screen or V2(1920, 1080)
	local files = F.tree(SRC, if after then OVER_ST else {}, { UISounds = true })
	files["ServerScriptService.Lib.AdminRun"] = (if after then ST else SRC) .. "Server/Lib/AdminRun.lua"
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
local function runDelays(W)
	for _ = 1, 12 do
		local ds = W.delays
		if #ds == 0 then
			return
		end
		W.delays = {}
		for _, dl in ds do
			pcall(dl[2], table.unpack(dl[3]))
		end
	end
end
local function purple(c): boolean
	return c.R >= c.G - 0.002 and c.B >= c.G - 0.002
end
local function seqPurple(seq): (boolean, string)
	local all, strong, green, bright = true, 0, 0, 0
	for _, kp in seq.Keypoints do
		local c = kp.Value
		all = all and purple(c)
		if math.min(c.R, c.B) - c.G > 0.08 then
			strong += 1
		end
		if c.G > math.max(c.R, c.B) + 0.01 then
			green += 1
		end
		bright = math.max(bright, c.R, c.B)
	end
	return all and strong > 0 and green == 0 and bright >= 0.5, ("%d keypoints, %d strongly purple, %d green, brightest %.2f"):format(#seq.Keypoints, strong, green, bright)
end
local function seqRed(seq): boolean
	for _, kp in seq.Keypoints do
		local c = kp.Value
		if not (c.R > c.G and c.R > c.B) then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- K  compile + the Config hunk
---------------------------------------------------------------------------------------------------------------------
for _, f in FILES do
	local ok, err = pcall(function()
		luau.compile(fs.readFile(ST .. f))
	end)
	check("K compiles: " .. f, ok, err)
	note(("K %-34s pre %6d bytes, staged %6d bytes"):format(f, #fs.readFile(PRE .. f), #fs.readFile(ST .. f)))
	check("K pre/src = the project's src today: " .. f, fs.readFile(PRE .. f) == fs.readFile(SRC .. f))
end
do
	local staged = fs.readFile(ST .. "Shared/Config.lua")
	local nl = if string.find(staged, "\r\n", 1, true) then "\r\n" else "\n"
	local lines = string.split(staged, nl)
	local at = nil
	for i, l in lines do
		if string.find(l, "-- ADMIN PURPLE 2026-11-28", 1, true) then
			at = at or i
		end
	end
	local count = 0
	for _, l in lines do
		if string.find(l, "ADMIN PURPLE 2026-11-28", 1, true) then
			count += 1
		end
	end
	check("K Config.lua: one marked block (its first line the only ADMIN PURPLE mark)", at ~= nil and count == 1, count)
	if at then
		local out = table.clone(lines)
		for _ = 1, 5 do
			table.remove(out, at)
		end
		-- (ROUND 2, ADMIN RED 2026-11-28: its two blocks are ap2_check's; taken out here too so this compares round 1's alone)
		for _, b in { { "-- ADMIN RED 2026-11-28 (the MONEY RUN's shared bar's last reward", 4 }, { "-- ADMIN RED 2026-11-28 (the Admin Red trail): adminblue's four steps", 2 } } do
			for i, l in out do
				if string.find(l, b[1], 1, true) then
					for _ = 1, b[2] do
						table.remove(out, i)
					end
					break
				end
			end
		end
		check("K Config.lua: staged minus the 5-line block (4 comment lines + the row) and round 2's two = pre, byte for byte", table.concat(out, nl) == fs.readFile(PRE .. "Shared/Config.lua"))
		check("K Config.lua: the block sits right after the AdminGreen Paint row, before the Paint table closes", string.find(lines[at - 1], '{ id = "AdminGreen", name = "Admin Green", galaxy = "AdminGreen"', 1, true) ~= nil
			and string.match(lines[at + 5], "^%s*},%s*$") ~= nil, lines[at + 5])
	end
end

---------------------------------------------------------------------------------------------------------------------
-- D  the data
---------------------------------------------------------------------------------------------------------------------
print("section D", os.clock())
do
	local ok, err = pcall(function()
		local WA, WB = world(false), world(true)
		local GA, GB = WA.require("ReplicatedStorage.Shared.Config"), WB.require("ReplicatedStorage.Shared.Config")
		local EA, EB = WA.require("ReplicatedStorage.Shared.EventCosmetics"), WB.require("ReplicatedStorage.Shared.EventCosmetics")
		local AA, AB = WA.require("ReplicatedStorage.Shared.AdminAbuse.Config"), WB.require("ReplicatedStorage.Shared.AdminAbuse.Config")
		local XA, XB = WA.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig"), WB.require("ReplicatedStorage.Shared.AdminAbuse.EventConfig")
		local R = AB.Run
		-- the new row
		local row = GB.findCosmetic("Paint", "AdminPurple")
		check("D the Paint row AdminPurple is there, named Admin Purple", row ~= nil and row.name == "Admin Purple", row and row.name)
		check("D ... galaxy AdminPurple, rarity Event, event = \"Admin Abuse event\" (as Admin Green / Admin Blue write it)", row ~= nil and row.galaxy == "AdminPurple" and row.rarity == "Event"
			and row.event == "Admin Abuse event" and row.event == GB.findCosmetic("Paint", "AdminGreen").event and row.event == GB.findCosmetic("Paint", "Blaze").event)
		check("D ... base 78, 8, 128 (inside 60..80, 5..12, 110..130) and door lines 220, 100, 255", row ~= nil and row.color[1] == 78 and row.color[2] == 8 and row.color[3] == 128
			and row.accent[1] == 220 and row.accent[2] == 100 and row.accent[3] == 255)
		check("D ... no price, crate, pass, robux, career; owned-only (garage shows it to owners only)", row ~= nil and row.cost == nil and row.crate == nil and row.pass == nil and row.robux == nil
			and row.career == nil and GB.ownedOnly(row) == true)
		check("D ... not in a crate's pool or for sale: no other Event paint is either (same rule)", GB.ownedOnly(GB.findCosmetic("Paint", "AdminGreen")) and GB.ownedOnly(GB.findCosmetic("Paint", "AdminGold")))
		check("D ... the last Paint row (after Admin Green)", GB.Cosmetics.Paint[#GB.Cosmetics.Paint] == row and GB.Cosmetics.Paint[#GB.Cosmetics.Paint - 1].id == "AdminGreen")
		check("D ... unknown before (the project's src has no such row)", GA.findCosmetic("Paint", "AdminPurple") == nil)
		-- every other cosmetic row the same
		local same, n = true, 0
		for slot, rows in GA.Cosmetics do
			for i, r in rows do
				n += 1
				if ser(r) ~= ser(GB.Cosmetics[slot][i]) then
					same = false
				end
			end
		end
		check(("D every cosmetic row of before (%d rows, Admin Green's Paint and BOOST rows among them) the same after, in the same places"):format(n), same)
		check("D ... Paint has exactly one row more", #GB.Cosmetics.Paint == #GA.Cosmetics.Paint + 1)
		local slotsA, slotsB = {}, {}
		for s in GA.Cosmetics do table.insert(slotsA, s) end
		for s in GB.Cosmetics do table.insert(slotsB, s) end
		table.sort(slotsA)
		table.sort(slotsB)
		check("D ... the same slots", table.concat(slotsA, ",") == table.concat(slotsB, ","))
		check("D Config.FirePalettes the same (Admin Green's BOOST fire)", ser(GA.FirePalettes) == ser(GB.FirePalettes))
		-- EventCosmetics
		local imgSame = true
		for k, v in EA.Images do
			if EB.Images[k] ~= v then
				imgSame = false
			end
		end
		check("D EventCosmetics.Images: every id of before the same after (Admin Green's four uploaded ids among them)", imgSame and EB.Images.AdminGreenTile == 122218318060460
			and EB.Images.AdminGreenPaintIcon == 127888263552450)
		check("D ... AdminPurpleTile / AdminPurpleBucket / AdminPurplePaintIcon = 0 (not uploaded)", EB.Images.AdminPurpleTile == 0 and EB.Images.AdminPurpleBucket == 0
			and EB.Images.AdminPurplePaintIcon == 0)
		check("D ... image() of each is \"\" (every reader falls back)", EB.image("AdminPurpleTile") == "" and EB.image("AdminPurpleBucket") == "" and EB.image("AdminPurplePaintIcon") == "")
		check("D EventCosmetics.Paints.AdminPurple = its three keys; Admin Gold's and Admin Green's rows the same", ser(EB.Paints.AdminPurple) == ser({ tile = "AdminPurpleTile", bucket = "AdminPurpleBucket", icon = "AdminPurplePaintIcon" })
			and ser(EA.Paints.AdminGreen) == ser(EB.Paints.AdminGreen) and ser(EA.Paints.AdminGold) == ser(EB.Paints.AdminGold))
		check("D paintPrize(AdminGreen) the same before and after (its one Astra picture)", ser(EA.paintPrize("AdminGreen")) == ser(EB.paintPrize("AdminGreen")) and #EB.paintPrize("AdminGreen") == 1)
		check("D paintPrize(AdminPurple) = nil while nothing is uploaded (the caller's stand-in)", EB.paintPrize("AdminPurple") == nil)
		-- the run
		check("D Config.Run.PaintId = AdminPurple (before AdminGreen)", R.PaintId == "AdminPurple" and AA.Run.PaintId == "AdminGreen")
		check("D ... PaintColor = the row's colour", R.PaintColor == RGB(row.color[1], row.color[2], row.color[3]))
		check("D ... PaintLabelColor = the row's door lines", R.PaintLabelColor == RGB(row.accent[1], row.accent[2], row.accent[3]))
		for _, k in { "PaintColor", "PaintShine", "PaintLabelColor", "PaintPlate" } do
			local c = R[k]
			check("D ... " .. k .. " is a purple (R and B over G)", typeof(c) == "Color3" and purple(c) and math.min(c.R, c.B) - c.G > 0.2, tostring(c))
		end
		check("D ... PaintShine and PaintLabelColor bright (max channel 0.9+: the word reads purple, not near-black)", math.max(R.PaintShine.R, R.PaintShine.B) >= 0.9 and math.max(R.PaintLabelColor.R, R.PaintLabelColor.B) >= 0.9)
		local runSame = true
		local diffKeys = {}
		for k, v in AA.Run do
			if ser(v) ~= ser(AB.Run[k]) then
				table.insert(diffKeys, k)
			end
		end
		for k in AB.Run do
			if AA.Run[k] == nil then
				table.insert(diffKeys, "+" .. k)
			end
		end
		table.sort(diffKeys)
		check("D ... every other Config.Run field the same (marks, stages, times): only PaintColor, PaintId, PaintLabelColor, PaintShine and the new PaintPlate differ",
			table.concat(diffKeys, ",") == "+PaintPlate,PaintColor,PaintId,PaintLabelColor,PaintShine", table.concat(diffKeys, ","))
		local okRest = true
		for k, v in AA do
			if k ~= "Run" and type(v) ~= "function" and ser(v) ~= ser(AB[k]) then
				okRest = false
			end
		end
		check("D ... every other field of AdminAbuse/Config the same", okRest)
		check("D the run's last mark is still the paint (10 marks, the last paint only)", #R.Marks == 10 and R.Marks[10].paint == true and R.Marks[10].cash == nil)
		-- the MONEY RUN
		check("D the MONEY RUN's own-ladder paint still AdminGreen (EventConfig.PaintId), its picture the same as before", XB.PaintId == "AdminGreen" and XA.PaintId == "AdminGreen"
			and ser(XA.paintLayers()) == ser(XB.paintLayers()) and ser(XB.paintLayers()) == ser(EB.paintPrize("AdminGreen")))
		check("D ... its BOOST still AdminGreen", XB.BoostId == "AdminGreen" and XB.BoostSlot == "BoostColor")
		-- runPaintLayers: on disk, and with the images patched in this run's loaded table
		local L = AB.runPaintLayers()
		check("D runPaintLayers, nothing uploaded (as staged): the shop's can + the plain layer tinted 78, 8, 128", #L == 2 and L[1][1] == "rbxassetid://122253967811150" and L[1][2] == nil
			and L[2][1] == "rbxassetid://121741065889829" and L[2][2] == R.PaintColor, ser(L))
		check("D ... before: Admin Green's one Astra picture", ser(AA.runPaintLayers()) == ser({ { "rbxassetid://127888263552450" } }), ser(AA.runPaintLayers()))
		EB.Images.AdminPurpleBucket = 4444
		local L2 = AB.runPaintLayers()
		check("D ... the bucket uploaded: the can + rbxassetid://4444 untinted", #L2 == 2 and L2[1][1] == "rbxassetid://122253967811150" and L2[2][1] == "rbxassetid://4444" and L2[2][2] == nil, ser(L2))
		EB.Images.AdminPurplePaintIcon = 5555
		local L3 = AB.runPaintLayers()
		check("D ... the icon uploaded: that one picture", ser(L3) == ser({ { "rbxassetid://5555" } }), ser(L3))
		EB.Images.AdminPurpleBucket, EB.Images.AdminPurplePaintIcon = 0, 0
		-- MenuKit's buckets
		local MA, MB = WA.require("Players.Tester.PlayerScripts.UI.MenuKit"), WB.require("Players.Tester.PlayerScripts.UI.MenuKit")
		check("D MenuKit.BucketGalaxy.AdminPurple = \"\" (the plain paint layer in the row's colour)", MB.BucketGalaxy.AdminPurple == "", MB.BucketGalaxy.AdminPurple)
		local bSame = true
		for k, v in MA.BucketGalaxy do
			if MB.BucketGalaxy[k] ~= v then
				bSame = false
			end
		end
		check("D ... every other bucket the same (AdminGreen = rbxassetid://103203950992226)", bSame and MB.BucketGalaxy.AdminGreen == "rbxassetid://103203950992226")
		-- Visuals' tiles
		local okV, VB = pcall(WB.require, "ReplicatedStorage.Shared.Visuals")
		local okVA, VA = pcall(WA.require, "ReplicatedStorage.Shared.Visuals")
		if okV and okVA and type(VB) == "table" and VB.galaxyTexture then
			check("D Visuals.galaxyTexture(AdminPurple) = nil (the car wears the row's plain violet)", VB.galaxyTexture("AdminPurple") == nil)
			check("D ... AdminGreen's tile the same: rbxassetid://122218318060460", VB.galaxyTexture("AdminGreen") == "rbxassetid://122218318060460" and VA.galaxyTexture("AdminGreen") == VB.galaxyTexture("AdminGreen"))
		else
			note("D Visuals does not load on the fake (" .. tostring(if okV then "no galaxyTexture" else VB) .. "): its tiles come from the same EventCosmetics.Paints loop as MenuKit's (file unchanged)")
		end
		note(("D colours: row %s door %s | run deep %s shine %s label %s plate %s"):format(ser(row.color), ser(row.accent), tostring(R.PaintColor), tostring(R.PaintShine), tostring(R.PaintLabelColor), tostring(R.PaintPlate)))
		check("D no warning", #WA.warns == 0 and #WB.warns == 0, table.concat(WB.warns, " | "))
	end)
	check("D ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- B  the CIA bar
---------------------------------------------------------------------------------------------------------------------
print("section B", os.clock())
local function bar(after: boolean)
	local W = world(after)
	local Bar = W.require("Players.Tester.PlayerScripts.UI.AdminRunBar")
	local AC = W.require("ReplicatedStorage.Shared.AdminAbuse.Config")
	Bar.debugScreen = V2(1920, 1080)
	Bar.show(nil)
	Bar.set(312, 5)
	for _ = 1, 20 do
		Bar.step(1 / 20)
	end
	local g = W.playerGui:FindFirstChild("AdminRunBar")
	local root = g and g:FindFirstChild("Run")
	return W, Bar, AC, root
end
do
	local ok, err = pcall(function()
		local WA, BarA, _, rootA = bar(false)
		local WB, BarB, AC, root = bar(true)
		local R = AC.Run
		check("B the bar builds, before and after", rootA ~= nil and root ~= nil)
		local n = #R.Marks
		local slot = root.Holder:FindFirstChild("Reward" .. n)
		local disc = slot and slot:FindFirstChild("Disc")
		check("B the last mark's circle is there", disc ~= nil)
		local ims = {}
		for _, c in disc:GetChildren() do
			if c.ClassName == "ImageLabel" then
				table.insert(ims, c)
			end
		end
		table.sort(ims, function(a, b)
			return a.ZIndex < b.ZIndex
		end)
		check("B the last circle: the shop's can + the plain layer tinted the paint's violet (78, 8, 128), nothing uploaded", #ims == 2 and ims[1].Image == "rbxassetid://122253967811150"
			and rawget(ims[1], "_p").ImageColor3 == nil and ims[2].Image == "rbxassetid://121741065889829" and ims[2].ImageColor3 == RGB(78, 8, 128),
			#ims .. " " .. tostring(ims[2] and ims[2].ImageColor3))
		check("B ... no Admin Green picture and no Admin Blue one", ims[1].Image ~= "rbxassetid://127888263552450" and ims[2].Image ~= "rbxassetid://103203950992226" and ims[2].Image ~= "rbxassetid://119100638954746")
		local cash = slot:FindFirstChild("Cash")
		check("B under it EXCLUSIVE", cash ~= nil and cash.Text == "EXCLUSIVE", cash and cash.Text)
		local wg = cash and cash:FindFirstChildOfClass("UIGradient")
		local okW, dW = false, "no gradient"
		if wg then
			okW, dW = seqPurple(wg.Color)
		end
		check("B the EXCLUSIVE word's moving colours are purples (none green, bright)", okW, dW)
		local glintSeen = false
		for _ = 1, 60 do
			BarB.step(1 / 20)
			local o2 = seqPurple(wg.Color)
			okW = okW and o2
		end
		check("B ... still purple as they move (3 s more, every frame)", okW)
		check("B ... the word's edge a dark purple (the paint's deep x 0.4)", purple(cash.TextStrokeColor3) and cash.TextStrokeColor3.B < 0.3 and cash.TextStrokeColor3.B > cash.TextStrokeColor3.G,
			tostring(cash.TextStrokeColor3))
		local ring = disc:FindFirstChildOfClass("UIStroke")
		local rg = ring and ring:FindFirstChildOfClass("UIGradient")
		local okR, dR = false, "no ring gradient"
		if rg then
			okR, dR = seqPurple(rg.Color)
		end
		check("B its ring: the deep violet through purples to white (none green)", okR, dR)
		local sheen = disc:FindFirstChildOfClass("UIGradient")
		local okS = sheen ~= nil
		if sheen then
			for _, kp in sheen.Color.Keypoints do
				okS = okS and purple(kp.Value) and kp.Value.B > kp.Value.G
			end
		end
		check("B its circle's sheen: the paint's dark violet", okS)
		local glows, okG = 0, true
		for _, b in { "Glow1", "Glow2" } do
			local h = slot:FindFirstChild(b)
			local s2 = h and h:FindFirstChildOfClass("UIStroke")
			local gg = s2 and s2:FindFirstChildOfClass("UIGradient")
			if gg then
				glows += 1
				okG = okG and (seqPurple(gg.Color))
			end
		end
		check("B its glow, both bands: purple", glows == 2 and okG, glows)
		local title = root:FindFirstChild("Title")
		local tg = title and title:FindFirstChildOfClass("UIGradient")
		check("B the rest keeps its reds: RUN FROM THE CIA", title ~= nil and title.Text == "RUN FROM THE CIA" and tg ~= nil and seqRed(tg.Color))
		-- every other part of the bar the same as before (the last mark's slot left out)
		local function skip(o)
			return o.Name == "Reward" .. n
		end
		local a = F.dump(rootA, skip)
		local b = F.dump(root, skip)
		-- (B was stepped 60 more frames above; step A the same so the moving parts match)
		for _ = 1, 60 do
			BarA.step(1 / 20)
		end
		a = F.dump(rootA, skip)
		check("B every other part of the bar (title, clock, track, fill, the nine other marks, the car) the same as before", a == b, firstDiff(a, b))
		note(("B bar dump %d bytes compared; word keypoint 1 = %s, ring %s .. %s, edge %s"):format(#a, tostring(wg.Color.Keypoints[1].Value), tostring(rg.Color.Keypoints[1].Value),
			tostring(rg.Color.Keypoints[3].Value), tostring(cash.TextStrokeColor3)))
		BarB.hide()
		BarA.hide()
		check("B no warning", #WA.warns == 0 and #WB.warns == 0, table.concat(WB.warns, " | "))
	end)
	check("B ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- R  the results
---------------------------------------------------------------------------------------------------------------------
print("section R", os.clock())
local OTHER_CALLS = {
	{ "show", { why = "caught", seconds = 95, paid = 0 } }, { "show", { why = "caught", seconds = 400, paid = 4 } },
	{ "show", { why = "caught", seconds = 560, paid = 9 } },
	{ "showEvent", { bags = 1234, cash = 18450, own = 5, shared = 3, best = 161 } },
	{ "showEvent", { bags = 99999, cash = 120000, own = 10, shared = 10, best = 240 } },
	{ "showEventMarks", { kind = "own", from = 9, to = 10 } }, { "showEventMarks", { kind = "shared", from = 4, to = 10 } },
	{ "showRewards", { items = { { kind = "cash", amount = 5000 }, { kind = "item", slot = "Trail", id = "AdminBlue" }, { kind = "item", slot = "Paint", id = "AdminGreen" } } } },
}
local function results(after: boolean, calls: any): (any, string)
	local W = world(after, V2(1920, 1080))
	local R = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
	R.debugScreen = V2(1920, 1080)
	local out = {}
	for _, c in calls do
		local g = R[c[1]](c[2])
		table.insert(out, ("== %s\n%s"):format(c[1], if g then (F.dump(g)) else "nil"))
		R.hide()
		runDelays(W)
	end
	return W, table.concat(out, "\n")
end
do
	local ok, err = pcall(function()
		local _, a = results(false, OTHER_CALLS)
		local WB, b = results(true, OTHER_CALLS)
		check("R every other popup (caught at 0 / 4 / 9 marks, the MONEY RUN's results and late marks, a code's items incl. an Admin Green item card) the same as before", a == b, firstDiff(a, b))
		note(("R other popups: %d bytes of dump compared"):format(#a))
		-- the whole run's card
		local W = world(true, V2(1920, 1080))
		local Res = W.require("Players.Tester.PlayerScripts.UI.AdminRunResults")
		local AC = W.require("ReplicatedStorage.Shared.AdminAbuse.Config")
		Res.debugScreen = V2(1920, 1080)
		local items = Res.itemsFor(10)
		check("R the whole run's cards end with the paint", items[#items].kind == "paint")
		local g = Res.show({ why = "done", seconds = AC.Run.Total, paid = 10 }) -- (inspected as built: its delays hold the auto-close)
		local plate = nil
		for _, d in g:GetDescendants() do
			if d.Name == "Amount" and d.Text == "EXCLUSIVE" and d.Parent and d.Parent:FindFirstChild("Can") then
				plate = d.Parent
			end
		end
		check("R the paint's card is there (a plate with the can and EXCLUSIVE)", plate ~= nil)
		if plate then
			local can, paint = plate:FindFirstChild("Can"), plate:FindFirstChild("Paint")
			check("R ... the same picture as the bar's last circle (the can + the plain layer tinted 78, 8, 128)", can.Image == "rbxassetid://122253967811150" and paint ~= nil
				and paint.Image == "rbxassetid://121741065889829" and paint.ImageColor3 == RGB(78, 8, 128))
			check("R ... EXCLUSIVE in the paint's light purple (220, 100, 255)", plate.Amount.TextColor3 == RGB(220, 100, 255), tostring(plate.Amount.TextColor3))
			check("R ... its plate the run's PaintPlate 86, 26, 148 (not Admin Green's 14, 84, 38)", plate.BackgroundColor3 == RGB(86, 26, 148), tostring(plate.BackgroundColor3))
			local st = plate:FindFirstChildOfClass("UIStroke")
			local sc = st and st.Color
			check("R ... its outline a darker shade of the plate (each channel lower, still purple)", sc ~= nil and sc.R < plate.BackgroundColor3.R and sc.G <= plate.BackgroundColor3.G
				and sc.B < plate.BackgroundColor3.B and purple(sc), tostring(sc))
			local ws = plate.Amount:FindFirstChildOfClass("UIStroke")
			-- (the paint card's word has no outline of its own, before as after: that code path is unchanged; noted, not checked)
			note("R the paint card's EXCLUSIVE: " .. (if ws then "outline " .. tostring(ws.Color) else "no outline (as before: unchanged code)") .. ", TextStrokeTransparency " .. tostring(plate.Amount.TextStrokeTransparency))
			note(("R paint card: plate %s, outline %s, word %s"):format(tostring(plate.BackgroundColor3), tostring(sc), tostring(plate.Amount.TextColor3)))
		end
		-- a ring / glow behind it in the paint's light
		local glowOk = false
		for _, d in g:GetDescendants() do
			if (d.ClassName == "UIStroke" or d.ClassName == "Frame" or d.ClassName == "ImageLabel") then
				local c = d.ClassName == "UIStroke" and d.Color or d.BackgroundColor3
				if c == RGB(220, 100, 255) then
					glowOk = true
				end
			end
		end
		check("R ... its glow / ring in the paint's light (220, 100, 255) somewhere on the card", glowOk)
		check("R no warning", #W.warns == 0 and #WB.warns == 0, table.concat(W.warns, " | "))
	end)
	check("R ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- S  the server grant
---------------------------------------------------------------------------------------------------------------------
print("section S", os.clock())
local function server(after: boolean)
	local W = world(after)
	local Run = W.require("ServerScriptService.Lib.AdminRun")
	local AC = W.require("ReplicatedStorage.Shared.AdminAbuse.Config")
	local R = AC.Run
	local clock, now = 0, 10000
	Run.clock = function()
		return clock
	end
	Run.now = function()
		return now
	end
	local function newPlayer(name: string, owned: { [string]: boolean }, record: any?)
		local a = {}
		local log = {}
		local back = table.clone(owned)
		local paints = setmetatable({}, {
			__index = back,
			__newindex = function(_, k, v)
				table.insert(log, k)
				back[k] = v
			end,
			__iter = function()
				return next, back
			end,
		})
		local p = { Name = name, Parent = {}, pos = V3(0, 0, 0), heat = 0, attrs = a, log = log, back = back }
		p.profile = { cash = 0, owned = { Paint = paints }, adminRun = record }
		function p:SetAttribute(k, v)
			a[k] = v
		end
		function p:GetAttribute(k)
			return a[k]
		end
		return p
	end
	local sent = {}
	local chase = {}
	function chase:bodyOf(p)
		return { Position = p.pos }
	end
	function chase:heatOf(p)
		return p.heat
	end
	function chase:startChase(p)
		p.heat = 1
		return true
	end
	function chase:isChased(p)
		return p.heat > 0
	end
	function chase:difficultyOf()
		return nil
	end
	function chase:setMode(p)
		p.heat = 0
	end
	local data = {}
	function data:get(p)
		return p.profile
	end
	function data:stats()
		return nil
	end
	function data:addCash(p, n)
		p.profile.cash += n
	end
	function data:push() end
	local shop = {}
	function shop:giveCrate(p, tier)
		p.profile.crates = p.profile.crates or {}
		p.profile.crates[tier] = (p.profile.crates[tier] or 0) + 1
		return true
	end
	local net = { fire = function(p, name, kind, payload)
		if name == "AdminAbuse" then
			table.insert(sent, { p = p, kind = kind, data = payload })
		end
	end }
	Run.bind({ chase = chase, data = data, shop = shop, net = net })
	local players = {
		A = newPlayer("A", {}), -- a fresh player
		B = newPlayer("B", { AdminGreen = true, Blaze = true }, { id = "run-old", paid = 10, done = true }), -- Admin Green + Admin Blue, an EARLIER run finished
		D = newPlayer("D", { AdminGreen = true }), -- Admin Green from the Money Run, never ran this
		C = newPlayer("C", { AdminGreen = true }, { id = "run-new", paid = 10, done = true }), -- THIS run finished already (another server)
	}
	Run.start("run-new", now + 3600, true)
	for _, p in players do
		Run.join(p)
		Run.ready(p, true)
	end
	local t = 0
	while t < R.Total + 20 do
		clock += 0.25
		now += 0.25
		t += 0.25
		for _, p in players do
			p.pos += V3(10, 0, 0)
		end
		Run.step(0.25)
	end
	for _, p in players do
		p.over = p.attrs.RunOver -- (before Run.stop clears the attributes)
	end
	Run.stop()
	return players, sent, R, W
end
local function count(list, id)
	local n = 0
	for _, k in list do
		if k == id then
			n += 1
		end
	end
	return n
end
do
	local ok, err = pcall(function()
		local P, sent, R, W = server(true)
		local A, B, D, C = P.A, P.B, P.D, P.C
		check("S a fresh player at the last mark: owned.Paint.AdminPurple, written exactly once", A.back.AdminPurple == true and count(A.log, "AdminPurple") == 1 and #A.log == 1,
			table.concat(A.log, ","))
		check("S ... no Admin Green, no Admin Blue given", A.back.AdminGreen == nil and A.back.Blaze == nil)
		check("S ... the run over as done, all 10 marks paid, saved", A.over == "done" and A.profile.adminRun.paid == 10 and A.profile.adminRun.done == true
			and A.profile.adminRun.id == "run-new")
		check("S ... the cash the marks pay ($56,000) and 2 Street + 2 Pro crates, as before", A.profile.cash == 56000 and A.profile.crates.Street == 2 and A.profile.crates.Pro == 2, A.profile.cash)
		local paintMsgs = {}
		for _, s in sent do
			if s.kind == "runPaid" and s.data.paint then
				paintMsgs[s.p.Name] = (paintMsgs[s.p.Name] or 0) + 1
				check("S ... the client told runPaid with paint = AdminPurple at mark 10 (" .. s.p.Name .. ")", s.data.paint == "AdminPurple" and s.data.i == 10, s.data.paint)
			end
		end
		check("S ... one paint message for each of A, B, D and none for C", paintMsgs.A == 1 and paintMsgs.B == 1 and paintMsgs.D == 1 and paintMsgs.C == nil)
		check("S Admin Green + Admin Blue owner with an EARLIER run's finished record: a new run from 0, Admin Purple granted once, both kept",
			B.back.AdminPurple == true and count(B.log, "AdminPurple") == 1 and #B.log == 1 and B.back.AdminGreen == true and B.back.Blaze == true and B.profile.adminRun.id == "run-new"
			and B.profile.cash == 56000, table.concat(B.log, ","))
		check("S an Admin Green owner (the Money Run's) who never ran: Admin Purple granted once, Admin Green kept", D.back.AdminPurple == true and count(D.log, "AdminPurple") == 1
			and #D.log == 1 and D.back.AdminGreen == true)
		check("S a finished record of THIS run: nothing again (no Admin Purple, no cash, no chase)", D ~= C and C.back.AdminPurple == nil and #C.log == 0 and C.profile.cash == 0
			and C.heat == 0 and C.attrs.AdminRun == nil)
		check("S no warning", #W.warns == 0, table.concat(W.warns, " | "))
		local PA = server(false)
		check("S before (the project's src): the same run granted Admin Green (so the change is the config's PaintId alone)", PA.A.back.AdminGreen == true and PA.A.back.AdminPurple == nil
			and count(PA.A.log, "AdminGreen") == 1)
		check("S ... and an Admin Green owner got nothing new before", PA.D.back.AdminPurple == nil and #PA.D.log == 1 and PA.D.log[1] == "AdminGreen")
	end)
	check("S ran", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
-- G  the garage
---------------------------------------------------------------------------------------------------------------------
print("section G", os.clock())
do
	local ok, err = pcall(function()
		local W = world(true)
		local Garage = W.require("Players.Tester.PlayerScripts.UI.Garage")
		local Config = W.require("ReplicatedStorage.Shared.Config")
		local row = Config.findCosmetic("Paint", "AdminPurple")
		local src = fs.readFile(SRC .. "Client/UI/Garage.lua")
		check("G the garage hides an owned-only row from a non-owner (its rule, Garage.lua unchanged) and the row is owned-only",
			string.find(src, "if ownedOnly and not isOwned(profile, cat, item) then", 1, true) ~= nil and Config.ownedOnly(row))
		local btn = W.inst("TextButton", "Card", W.playerGui)
		local okC, e2 = pcall(Garage.drawCard, btn, "Paint", row, 100, false, false, false)
		check("G Admin Purple's card draws", okC, e2)
		local bucket = btn:FindFirstChild("Bucket", true)
		local pl = bucket and bucket:FindFirstChild("Paint")
		check("G ... the shop bucket: the plain paint layer tinted the row's violet (its baked layer not uploaded)", pl ~= nil and pl.Image == "rbxassetid://121741065889829"
			and pl.ImageColor3 == RGB(78, 8, 128), pl and (pl.Image .. " " .. tostring(pl.ImageColor3)))
		local words = {}
		for _, d in btn:GetDescendants() do
			if d.ClassName == "TextLabel" and d.Text ~= "" then
				table.insert(words, d.Text)
			end
		end
		local bad = false
		for _, w in words do
			local u = string.upper(w)
			if string.find(u, "SOON", 1, true) or string.find(u, "ERROR", 1, true) or string.find(u, "NIL", 1, true) then
				bad = true
			end
		end
		check("G ... no SOON / error words on it", not bad, table.concat(words, " | "))
		note("G card words: " .. table.concat(words, " | "))
		check("G no warning", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("G ran", ok, err)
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
print(("ap1_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
