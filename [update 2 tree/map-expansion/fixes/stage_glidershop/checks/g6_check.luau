--!nocheck
-- fixes/stage_glidershop/checks/g6_check.luau (G6 2026-11-28; Lune 0.10.5): THE GLIDER SHOP JOB'S CHECKS, on the STAGED files of
-- fixes/stage_glidershop/src over today's src (before = fixes/stage_glidershop/pre/src). Run:
--   lune run "<MX>/fixes/stage_glidershop/checks/g6_check.luau"     (every fail, the notes, the counts; exit 1 on a fail)
-- Off the engine: g6_fake.luau (stage_v5's fake with Roblox's lookAt), g6_lib.luau (a standard R15 as fake instances, the
-- devices, the garage's panels), g6_frame.luau (the Glider view's framing). NOT Roblox: no renderer, no physics.
--   A  the files: compile, marks, no emoji / placeholder / weak table / per-frame hook in the new module; DriverPose = before +
--      two export lines; Config = before but the glider rows' colours and the neon palette (every card id the same)
--   B  Shared/Gliders: nine build, parts, flags, SmoothPlastic, no Neon / light, lines; the colours = the rows; the ADMIN
--      honeycomb (rows, offsets, carbon cells apart, <= 30 parts, inside the old box + 1, its lines on its cells); the dive's
--      place() = the model's frames at open 1 for every style
--   H  Shared/GliderHold: nine gliders on a standard R15 (hands on their lines / bar, the kite's one hand, the legs = the
--      dive's canopy pose, the lines re-hung at the shoulders, everything inert), a x1.3 and a wide body, hats, R6 / nil / a
--      missing joint = the glider alone, avatar()'s sources
--   S  Shared/Showroom: every other view's camera the same before / after; setGlider takes the car out and puts it back exactly;
--      the room's Ambient; framing on nine devices (g6_frame)
--   V  UI/ItemPreview and UI/ItemVisual: the holder in the detail card and on the in-world showcase (no car), lit from the
--      camera's side; every other kind / category builds the same instances before / after
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
_G.G6_FRAME_LIB = true
local L = require("./g6_lib")
local Fr = require("./g6_frame")
local F = L.F
local V2, V3, CF = L.V2, L.V3, L.CF
local RGB = roblox.Color3.fromRGB
local ST, PRE = L.ST, L.PRE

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
local function read(p)
	return (string.gsub(fs.readFile(p), "\r", ""))
end
local function code(s: string): string
	local out = {}
	for line in string.gmatch(s .. "\n", "(.-)\n") do
		table.insert(out, (string.gsub(line, "%-%-.*$", "")))
	end
	return table.concat(out, "\n")
end
local function near(a, b, eps)
	return (a - b).Magnitude <= (eps or 1e-4)
end
local function cfNear(a, b, eps)
	eps = eps or 1e-5
	return near(a.Position, b.Position, eps) and near(a.LookVector, b.LookVector, eps) and near(a.UpVector, b.UpVector, eps)
end
local IDS = Fr.IDS
local STD = V2(1920, 1080)

---------------------------------------------------------------------------------------------------------------------
-- A  the files
---------------------------------------------------------------------------------------------------------------------
print("section A", os.clock())
local CHANGED = { "Shared/Gliders.lua", "Shared/Config.lua", "Shared/DriverPose.lua", "Shared/Showroom.lua", "Client/UI/ItemVisual.lua", "Client/UI/ItemPreview.lua" }
local NEW = { "Shared/GliderHold.lua" }
local ALL = table.clone(CHANGED)
for _, rel in NEW do
	table.insert(ALL, rel)
end
for _, rel in ALL do
	local src = read(ST .. rel)
	local ok, err = pcall(luau.compile, src)
	check("A compiles " .. rel, ok, err)
	check("A the G6 hunks are marked in " .. rel, string.find(src, "G6 2026-11-28", 1, true) ~= nil)
	check("A no emoji literal in " .. rel, not string.find(src, "[\240-\244]"))
	local c = string.upper(code(src))
	for _, w in { '"SOON"', "COMING SOON", '"TODO', "PLACEHOLDER" } do
		check("A no placeholder text (" .. w .. ") in " .. rel, string.find(c, w, 1, true) == nil)
	end
	note(("%s: %d bytes (before %s)"):format(rel, #fs.readFile(ST .. rel), if fs.isFile(PRE .. rel) then tostring(#fs.readFile(PRE .. rel)) else "new"))
end
for _, rel in CHANGED do
	check("A the pre copy of " .. rel .. " = today's src", read(PRE .. rel) == read(L.SRC .. rel))
end
do
	local src = read(ST .. "Shared/GliderHold.lua")
	local c = code(src)
	check("A GliderHold --!strict", string.sub(src, 1, 9) == "--!strict")
	check("A GliderHold: no weak table, no per-frame hook, no Neon, no light, no camera", string.find(c, "__mode", 1, true) == nil
		and string.find(c, "RenderStepped", 1, true) == nil and string.find(c, "Heartbeat", 1, true) == nil and string.find(c, "Neon", 1, true) == nil
		and string.find(c, "Light\"", 1, true) == nil and string.find(c, "CurrentCamera", 1, true) == nil)
	check("A GliderHold reuses CineRig, DriverPose.solve, SkydiveView.pose, Gliders.hold / shoulder", string.find(c, "CineRig.fromCharacter", 1, true) ~= nil
		and string.find(c, "DriverPose.solve", 1, true) ~= nil and string.find(c, 'SkydiveView.pose("canopy"', 1, true) ~= nil
		and string.find(c, "Gliders.hold", 1, true) ~= nil and string.find(c, "Gliders.shoulder", 1, true) ~= nil)
	-- DriverPose: before + the export lines only
	local a, b = read(PRE .. "Shared/DriverPose.lua"), read(ST .. "Shared/DriverPose.lua")
	local added = {}
	for line in string.gmatch(b, "[^\n]+") do
		if not string.find(a, line, 1, true) then
			table.insert(added, line)
		end
	end
	local stripped = string.gsub(b, "%-%- G6 2026%-11%-28: the two%-bone solve[^\n]*\n%-%- the very functions[^\n]*\nDriverPose.solve = solve\nDriverPose.jointFrames = jointFrames\n", "")
	check("A DriverPose = before + 2 export lines (and their comment)", stripped == a, #added)
	-- Config: only the glider rows' colours, the neon palette, comments
	local ca, cb = read(PRE .. "Shared/Config.lua"), read(ST .. "Shared/Config.lua")
	local la, lb = string.split(ca, "\n"), string.split(cb, "\n")
	local onlyB = {}
	local setA = {}
	for _, l in la do
		setA[l] = true
	end
	for _, l in lb do
		if not setA[l] then
			table.insert(onlyB, l)
		end
	end
	local bad = 0
	for _, l in onlyB do
		local isRow = string.find(l, '{ id = "', 1, true) and string.find(l, "style = ", 1, true)
		local isPal = string.find(l, "gliderNeon = {", 1, true)
		local isCom = string.match(l, "^%s*%-%-")
		if not (isRow or isPal or isCom) then
			bad += 1
			note("Config line not a glider row: " .. l)
		end
	end
	check("A Config: only glider rows, the neon palette and comments changed", bad == 0, bad)
	local idsA, idsB = {}, {}
	for id, card in string.gmatch(ca, '{ id = "(%w+)", name = "[^"]*",[^\n]-card = (%d+)') do
		idsA[id] = card
	end
	for id, card in string.gmatch(cb, '{ id = "(%w+)", name = "[^"]*",[^\n]-card = (%d+)') do
		idsB[id] = card
	end
	local same, n = true, 0
	for id, card in idsA do
		n += 1
		if idsB[id] ~= card then
			same = false
		end
	end
	local nb = 0
	for _ in idsB do
		nb += 1
	end
	check(("A Config: every glider row's card id the same (%d rows)"):format(n), same and n == 9 and nb == 9, n)
	local ta, tb = 0, 0
	for _ in string.gmatch(ca, "card = %d+") do
		ta += 1
	end
	for _ in string.gmatch(cb, "card = %d+") do
		tb += 1
	end
	check(("A Config: as many card ids as before (%d)"):format(ta), ta == tb)
	check("A ProgressConfig is not staged", not fs.isFile(ST .. "Shared/ProgressConfig.lua"))
	check("A Hud / AdminEventBar / SkydiveIntro* not staged", not fs.isFile(ST .. "Client/UI/Hud.lua") and not fs.isFile(ST .. "Client/UI/AdminEventBar.lua")
		and not fs.isFile(ST .. "Shared/SkydiveIntro.lua") and not fs.isFile(ST .. "Client/Controllers/SkydiveIntroController.lua"))
end

---------------------------------------------------------------------------------------------------------------------
-- B  Shared/Gliders
---------------------------------------------------------------------------------------------------------------------
print("section B", os.clock())
local COUNTS = { Classic = 9, Dome = 9, Para = 11, Kite = 4, Delta = 8, Twin = 12, Checker = 18, Neon = 9, Admin = 28 }
local OLDROWS = {
	Classic = { { 214, 52, 48 }, { 240, 240, 236 } }, Dome = { { 236, 108, 38 }, { 240, 240, 236 } }, Para = { { 120, 220, 80 }, { 20, 120, 110 } },
	Kite = { { 214, 40, 46 }, { 255, 214, 0 } }, Delta = { { 35, 107, 237 }, { 240, 244, 250 }, { 60, 64, 72 } }, Twin = { { 180, 30, 50 }, { 235, 239, 244 } },
	Checker = { { 27, 31, 40 }, { 240, 240, 236 } }, Neon = { { 255, 60, 200 }, { 150, 80, 255 }, { 60, 230, 255 } }, Admin = { { 232, 178, 52 }, { 40, 43, 50 }, { 14, 15, 18 } },
}
local function hsv(c)
	local r, g, b = c[1] / 255, c[2] / 255, c[3] / 255
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	return (if mx > 0 then (mx - mn) / mx else 0), mx
end
local WB = L.world(L.OVER_ST, STD)
local WP = L.world(L.OVER_PRE, STD)
local G = WB.require("ReplicatedStorage.Shared.Gliders")
local Gp = WP.require("ReplicatedStorage.Shared.Gliders")
local Cfg = WB.require("ReplicatedStorage.Shared.Config")
do
	local rows = {}
	for _, r in Cfg.Cosmetics.Glider do
		rows[r.id] = r
	end
	for _, id in IDS do
		local ok, m = pcall(G.model, id, nil)
		check("B model " .. id .. " builds", ok, m)
		if not ok then
			continue
		end
		local ps = L.parts(m)
		check(("B %s: %d parts"):format(id, COUNTS[id]), #ps == COUNTS[id] and G.parts(id) == COUNTS[id], #ps)
		local bad = {}
		for _, p in ps do
			if p.Anchored ~= true or p.CanCollide ~= false or p.CanQuery ~= false or p.CanTouch ~= false or p.CastShadow ~= false then
				table.insert(bad, "flags")
			end
			local mat = tostring(p.Material)
			if not string.find(mat, "SmoothPlastic") then
				table.insert(bad, "material " .. mat)
			end
		end
		for _, d in m:GetDescendants() do
			local cl = d.ClassName
			if cl == "PointLight" or cl == "SpotLight" or cl == "SurfaceLight" or cl == "SurfaceGui" or cl == "Decal" or cl == "Texture" then
				table.insert(bad, cl)
			end
		end
		check(("B %s: every part anchored, inert, no shadow, SmoothPlastic (no Fabric, no Neon); no light / gui / decal"):format(id), #bad == 0, table.concat(bad, ","))
		local beams = 0
		for _, d in m:GetDescendants() do
			if d.ClassName == "Beam" then
				beams += 1
				local a0, a1 = d.Attachment0, d.Attachment1
				check(("B %s: a line's two ends sit on the glider's own parts"):format(id), a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart"))
			end
		end
		check(("B %s: %d lines"):format(id, if id == "Kite" or id == "Delta" then 2 else 4), beams == (if id == "Kite" or id == "Delta" then 2 else 4), beams)
		-- the colours = the row's (Classic with no paint: its row's red now)
		local row = rows[id]
		local main, accent, third = G.colors(id, nil)
		check(("B %s: main / accent = the row's"):format(id), main == RGB(row.color[1], row.color[2], row.color[3]) and accent == RGB(row.accent[1], row.accent[2], row.accent[3]))
		if row.third then
			check(("B %s: third = the row's"):format(id), third == RGB(row.third[1], row.third[2], row.third[3]))
		end
		-- brighter: each changed colour's saturation and value not lower (a black stays black: Checker's main deeper)
		for i, key in { "color", "accent", "third" } do
			local old, new = OLDROWS[id][i], row[key]
			if old and new and (old[1] ~= new[1] or old[2] ~= new[2] or old[3] ~= new[3]) then
				local so, vo = hsv(old)
				local sn, vn = hsv(new)
				local black = vo < 0.2
				local white = so < 0.1 and vo > 0.9
				check(("B %s %s: (%d, %d, %d) -> (%d, %d, %d) is %s"):format(id, key, old[1], old[2], old[3], new[1], new[2], new[3],
					if black then "a deeper black" elseif white then "a brighter, cleaner white" else "as saturated and bright or more"),
					if black then vn <= vo elseif white then (vn >= vo and sn <= 0.02) else (sn >= so - 1e-9 and vn >= vo - 1e-9))
			end
		end
		m:Destroy()
	end
	local m1 = G.colors("Classic", RGB(1, 2, 3))
	check("B Classic still takes the car's paint in a dive", m1 == RGB(1, 2, 3))
	-- the neon palette
	check("B gliderNeon palette = the Neon row's three colours", Cfg.AnimPalettes.gliderNeon.colors[1][2] == rows.Neon.color[2] and Cfg.AnimPalettes.gliderNeon.colors[3][1] == rows.Neon.third[1])
end
-- the ADMIN honeycomb
do
	local m = G.model("Admin", nil)
	local old = Gp.model("Admin", nil)
	local ps, ops = L.parts(m), L.parts(old)
	check(("B ADMIN: %d parts (<= 30)"):format(#ps), #ps <= 30, #ps)
	note(("ADMIN GLIDER parts: %d (was %d): 23 honeycomb cells + 5 of the badge"):format(#ps, #ops))
	local function box(list)
		local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
		for _, p in list do
			local h = p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = p.CFrame:PointToWorldSpace(V3(h.X * sx, h.Y * sy, h.Z * sz))
						lo, hi = lo:Min(c), hi:Max(c)
					end
				end
			end
		end
		return lo, hi
	end
	local lo, hi = box(ps)
	local olo, ohi = box(ops)
	local out = math.max(olo.X - lo.X, olo.Y - lo.Y, olo.Z - lo.Z, hi.X - ohi.X, hi.Y - ohi.Y, hi.Z - ohi.Z)
	check(("B ADMIN: inside the old canopy's box + 1 stud (worst %.3f)"):format(out), out <= 1, out)
	note(("ADMIN box old (%.2f, %.2f, %.2f)..(%.2f, %.2f, %.2f) new (%.2f, %.2f, %.2f)..(%.2f, %.2f, %.2f)"):format(olo.X, olo.Y, olo.Z, ohi.X, ohi.Y, ohi.Z, lo.X, lo.Y, lo.Z, hi.X, hi.Y, hi.Z))
	-- the cells: three rows along the depth, the middle 7 whole cells, the others 6 whole + 2 half, half a cell apart
	local cells, badge = {}, {}
	for i, p in ps do
		if i <= 23 then
			table.insert(cells, p)
		else
			table.insert(badge, p)
		end
	end
	local rowsZ = {}
	for _, p in cells do
		local z = math.floor(p.CFrame.Position.Z * 100 + 0.5) / 100
		rowsZ[z] = (rowsZ[z] or 0) + 1
	end
	local nz, counts = 0, {}
	for z, n in rowsZ do
		nz += 1
		counts[z] = n
	end
	check("B ADMIN: three rows of cells along the depth (8 / 7 / 8)", nz == 3 and counts[0] == 7, nz)
	-- each cell's angle on the arc (from its frame's roll)
	local function angleOf(p)
		local _, _, rz = p.CFrame:ToEulerAnglesXYZ()
		return -math.deg(rz)
	end
	local mid, side = {}, {}
	for _, p in cells do
		if math.abs(p.CFrame.Position.Z) < 0.01 then
			table.insert(mid, angleOf(p))
		elseif p.CFrame.Position.Z < 0 then
			table.insert(side, angleOf(p))
		end
	end
	table.sort(mid)
	table.sort(side)
	local slot = 120 / 7
	local okMid, okSide = #mid == 7, #side == 8
	for i, a in mid do
		okMid = okMid and math.abs(a - (-60 + slot * (i - 0.5))) < 0.05
	end
	for i = 2, 7 do
		okSide = okSide and math.abs(side[i] - (-60 + slot * (i - 1))) < 0.05
	end
	okSide = okSide and math.abs(side[1] - (-60 + slot / 4)) < 0.05 and math.abs(side[8] - (60 - slot / 4)) < 0.05
	check("B ADMIN: the middle row on whole slots, the rows beside it half a cell off (half cells at their ends)", okMid and okSide)
	-- seams open, no two cells overlap (corner test along the arc)
	local function overlaps(a, b)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local h = a.Size / 2
				local c = a.CFrame:PointToWorldSpace(V3(h.X * sx * 0.98, 0, h.Z * sz * 0.98))
				local lp = b.CFrame:PointToObjectSpace(c)
				local hb = b.Size / 2
				if math.abs(lp.X) < hb.X and math.abs(lp.Y) < hb.Y and math.abs(lp.Z) < hb.Z then
					return true
				end
			end
		end
		return false
	end
	local ov = 0
	for i = 1, #cells do
		for j = 1, #cells do
			if i ~= j and overlaps(cells[i], cells[j]) then
				ov += 1
			end
		end
	end
	check("B ADMIN: no two cells overlap (open seams)", ov == 0, ov)
	-- carbon cells: 6, none touching another (neighbours: the same row's next cell, the next row's two half a cell away)
	local carbon = {}
	local cA = RGB(40, 43, 50)
	for _, p in cells do
		if p.Color == cA then
			table.insert(carbon, p)
		end
	end
	local touch = 0
	for i = 1, #carbon do
		for j = i + 1, #carbon do
			local a, b = carbon[i], carbon[j]
			local dz = math.abs(a.CFrame.Position.Z - b.CFrame.Position.Z)
			local da = math.abs(angleOf(a) - angleOf(b))
			if (dz < 0.01 and da < slot * 1.01) or (dz > 0.01 and dz < 3 and da < slot * 0.51) then
				touch += 1
			end
		end
	end
	check(("B ADMIN: %d carbon cells, none touching another"):format(#carbon), #carbon == 6 and touch == 0, touch)
	-- the badge: black shield + gold bolt on the middle cell's top
	local midCell = nil
	for _, p in cells do
		if math.abs(p.CFrame.Position.Z) < 0.01 and math.abs(angleOf(p)) < 0.01 then
			midCell = p
		end
	end
	local onTop = midCell ~= nil and #badge == 5
	for _, p in badge do
		if midCell then
			local lp = midCell.CFrame:PointToObjectSpace(p.CFrame.Position)
			onTop = onTop and lp.Y > 0 and math.abs(lp.X) < midCell.Size.X / 2 and math.abs(lp.Z) < midCell.Size.Z / 2 + 0.05
		end
	end
	check("B ADMIN: the shield + bolt (5 parts) lie on the middle cell's top", onTop)
	-- the lines attach: the end cells of the middle row and its middle cell, underneath
	local beams = {}
	for _, d in m:GetDescendants() do
		if d.ClassName == "Beam" then
			table.insert(beams, d)
		end
	end
	local onCells = #beams == 4
	for _, b in beams do
		local a1 = b.Attachment1
		local part = a1 and a1.Parent
		onCells = onCells and part ~= nil and table.find(cells, part) ~= nil and math.abs(a1.Position.Y + part.Size.Y / 2) < 1e-4
	end
	check("B ADMIN: its four lines hang from the underside of middle-row cells", onCells)
	-- mirror symmetric (the bolt's last two parts aside)
	local unmatched = 0
	for i = 1, #ps - 2 do
		local q = ps[i].CFrame.Position
		local found = false
		for j = 1, #ps - 2 do
			local r = ps[j].CFrame.Position
			if math.abs(r.X + q.X) < 1e-3 and math.abs(r.Y - q.Y) < 1e-3 and math.abs(r.Z - q.Z) < 1e-3 then
				found = true
			end
		end
		if not found then
			unmatched += 1
		end
	end
	check("B ADMIN: mirror-symmetric left / right", unmatched == 0, unmatched)
	-- top view for the report's picture: every part's footprint (x, z) corners + colour
	local rowsOut = {}
	for _, p in ps do
		local h = p.Size / 2
		local cs = {}
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			for _, sy in { -1, 1 } do
				local w = p.CFrame:PointToWorldSpace(V3(h.X * c[1], h.Y * sy, h.Z * c[2]))
				table.insert(cs, ("[%.4f,%.4f]"):format(w.X, w.Z))
			end
		end
		table.insert(rowsOut, ('{"c":[%s],"rgb":[%d,%d,%d],"y":%.3f}'):format(table.concat(cs, ","), math.floor(p.Color.R * 255 + 0.5), math.floor(p.Color.G * 255 + 0.5), math.floor(p.Color.B * 255 + 0.5), p.CFrame.Position.Y))
	end
	local oldOut = {}
	for _, p in ops do
		local h = p.Size / 2
		local cs = {}
		for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			for _, sy in { -1, 1 } do
				local w = p.CFrame:PointToWorldSpace(V3(h.X * c[1], h.Y * sy, h.Z * c[2]))
				table.insert(cs, ("[%.4f,%.4f]"):format(w.X, w.Z))
			end
		end
		table.insert(oldOut, ('{"c":[%s],"rgb":[%d,%d,%d],"y":%.3f}'):format(table.concat(cs, ","), math.floor(p.Color.R * 255 + 0.5), math.floor(p.Color.G * 255 + 0.5), math.floor(p.Color.B * 255 + 0.5), p.CFrame.Position.Y))
	end
	fs.writeFile(L.WORK .. "fixes/stage_glidershop/checks/g6_admin_top.json", '{"new":[' .. table.concat(rowsOut, ",") .. '],"old":[' .. table.concat(oldOut, ",") .. "]}")
end
-- the dive: build + place() at open 1 = the model's frames (every style, the honeycomb too)
do
	local folder = WB.inst("Folder", "LocalSkydive", WB.workspace)
	for _, id in IDS do
		local okB, rig = pcall(G.build, id, RGB(10, 200, 30), folder)
		check("B dive build " .. id, okB, rig)
		if okB then
			local model = G.model(id, RGB(10, 200, 30))
			local mp = L.parts(model)
			local base = CF.new(100, 500, 200) * CF.Angles(0, 0.7, 0)
			local parts, cfs = {}, {}
			G.place(rig, base, 1, 0, 0.3, parts, cfs)
			local worst = 0
			for i in parts do
				worst = math.max(worst, (cfs[i].Position - (base * mp[i].CFrame).Position).Magnitude)
			end
			check(("B dive %s: place() at open 1 = the model on the body's frame (%d parts)"):format(id, #parts), #parts == COUNTS[id] and worst < 1e-4, worst)
			G.destroy(rig)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- H  Shared/GliderHold
---------------------------------------------------------------------------------------------------------------------
print("section H", os.clock())
local GH = WB.require("ReplicatedStorage.Shared.GliderHold")
local DP = WB.require("ReplicatedStorage.Shared.DriverPose")
local SV = WB.require("ReplicatedStorage.Shared.SkydiveView")
local function hangCheck(tag, opts, tol)
	for _, id in IDS do
		WB.warns = {}
		local body, P = L.r15(WB, opts)
		local ok, m, info = pcall(GH.pose, id, body)
		check(("H %s %s: posed"):format(tag, id), ok and info and info.holder == true and body.Parent == m and body.Name == "Holder", if ok then nil else m)
		if not (ok and info and info.holder) then
			continue
		end
		local style = G.hold(id).style
		local mode = GH.Config.Hold[style]
		local r, l = info.hands.Right, info.hands.Left
		if mode == "one" then
			check(("H %s %s: the right hand on its line (%.4f studs), the left free"):format(tag, id, r or -1), r ~= nil and r < tol and l == nil)
		else
			check(("H %s %s: both hands on the %s (%.4f / %.4f studs)"):format(tag, id, mode, r or -1, l or -1), r ~= nil and l ~= nil and r < tol and l < tol)
		end
		-- the held hands up over the shoulders (lines) or forward-up at the bar
		local ut = P.UpperTorso.CFrame
		local rh = P.RightHand.CFrame.Position
		check(("H %s %s: the right hand is above its shoulder"):format(tag, id), rh.Y > (ut * CF.new(1, 0.563, 0)).Position.Y)
		-- the legs: the dive's canopy pose (FK through the rig's own joints)
		local out = {}
		SV.pose("canopy", { t = 0, sink = 0, lean = 0, turn = 0, flare = 0, seed = 0 }, out)
		local pose = {}
		for name, a in out do
			pose[name] = CF.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
		end
		local want = DP.partAt(body, P.RightFoot, CF.new(), pose)
		check(("H %s %s: the legs are the dive's canopy pose (the right foot within 1e-4)"):format(tag, id), want and cfNear(P.RightFoot.CFrame, want, 1e-4))
		-- every part inert, anchored
		local badF = 0
		for _, p in L.parts(m) do
			if p.Anchored ~= true or p.CanCollide ~= false or p.CanQuery ~= false or p.CanTouch ~= false or p.CastShadow ~= false then
				badF += 1
			end
		end
		check(("H %s %s: every part anchored, no collide / query / touch / shadow"):format(tag, id), badF == 0, badF)
		-- the lines re-hung at the copy's shoulders (Gliders.shoulder on the posed upper torso)
		local hung = 0
		local total = 0
		for _, d in m:GetDescendants() do
			if d.ClassName == "Beam" then
				total += 1
				local a0 = d.Attachment0
				local w = a0.Parent.CFrame * a0.Position
				local lp = ut:PointToObjectSpace(w)
				local sx = P.UpperTorso.Size.X * 0.42
				if math.abs(lp.Y - P.UpperTorso.Size.Y * 0.48) < 1e-3 and math.abs(lp.Z) < 1e-3 and (math.abs(math.abs(lp.X) - sx) < 1e-3 or math.abs(math.abs(lp.X) - sx * 0.45) < 1e-3) then
					hung += 1
				end
			end
		end
		check(("H %s %s: its %d lines start at the copy's shoulders"):format(tag, id, total), total > 0 and hung == total, hung)
		check(("H %s %s: no warning"):format(tag, id), #WB.warns == 0, table.concat(WB.warns, " | "))
		if tag == "standard" then
			note(("%s held: R %.4f L %s; model %d parts; y %.2f .. %.2f"):format(id, r, if l then ("%.4f"):format(l) else "free", info.parts, info.minY, info.maxY))
		end
		m:Destroy()
	end
end
hangCheck("standard", {}, 0.02)
hangCheck("x1.3", { k = 1.3 }, 0.03)
hangCheck("wide x1.4", { wide = 1.4 }, 0.03)
hangCheck("small x0.8", { k = 0.8 }, 0.15) -- (the bar is fixed: a small body's shoulder slides its most, 0.4, and the hands stop ~0.11 short)
do
	-- hats: a 4-stud hat under the delta's keel is left off; under a ram canopy it stays; small hair stays under the delta
	local body = L.r15(WB, { hat = 4 })
	local m, info = GH.pose("Delta", body)
	check(("H a 4-stud hat under the Delta Wing's keel is left off (%d)"):format(info.hats), info.holder and info.hats == 1 and body:FindFirstChild("TallHat") == nil)
	local body2 = L.r15(WB, { hat = 4 })
	local _, info2 = GH.pose("Classic", body2)
	check("H the same hat under the Classic stays", info2.holder and info2.hats == 0 and body2:FindFirstChild("TallHat") ~= nil)
	local body3 = L.r15(WB, { hair = 0.5 })
	local _, info3 = GH.pose("Delta", body3)
	check("H hair under the Delta Wing stays", info3.holder and info3.hats == 0 and body3:FindFirstChild("Hair") ~= nil)
	-- the accessory moves with the head (its weld)
	local h = body3:FindFirstChild("Hair").Handle
	local head = body3:FindFirstChild("Head")
	check("H an accessory follows its weld onto the posed head", near(h.CFrame.Position, (head.CFrame * CF.new(0, head.Size.Y / 2 + 0.25, 0)).Position, 1e-4))
	-- R6 / nil / a missing joint: the glider alone, the body destroyed, never an error
	WB.warns = {}
	local r6 = L.r6(WB)
	local okR, mR, iR = pcall(GH.pose, "Para", r6)
	check("H an R6 body: the glider alone (11 parts), the body destroyed, no error", okR and iR.holder == false and #L.parts(mR) == 11 and L.destroyed(r6))
	local okN, mN, iN = pcall(GH.pose, "Kite", nil)
	check("H no body: the glider alone", okN and iN.holder == false and #L.parts(mN) == 4)
	local broken = L.r15(WB, { drop = "LeftWrist" })
	local okB, mB, iB = pcall(GH.pose, "Classic", broken)
	check("H a body without LeftWrist: the glider alone, destroyed, warned once", okB and iB.holder == false and #L.parts(mB) == 9 and L.destroyed(broken) and #WB.warns == 1, table.concat(WB.warns, " | "))
	local broken2 = L.r15(WB, { drop = "LeftWrist" })
	GH.pose("Classic", broken2)
	check("H ... and not warned again", #WB.warns == 1)
	check("H the glider-alone models carry GliderHolder = false", mR:GetAttribute("GliderHolder") == false and mN:GetAttribute("GliderHolder") == false)
end
do
	-- avatar(): its sources
	local W = L.world(L.OVER_ST, STD)
	local GHa = W.require("ReplicatedStorage.Shared.GliderHold")
	check("H avatar(): no character = nil", GHa.avatar() == nil)
	W.player.Character = L.r6(W)
	check("H avatar(): an R6 character = nil (the glider alone)", GHa.avatar() == nil)
	local char = L.r15(W, { name = "Tester" })
	char.Parent = W.workspace
	W.player.Character = char
	local a1 = GHa.avatar()
	local a2 = GHa.avatar()
	check("H avatar(): standing = a fresh copy each call (CineRig.fromCharacter, made once)", a1 ~= nil and a2 ~= nil and a1 ~= a2 and a1:FindFirstChild("UpperTorso") ~= nil and a1 ~= char)
	check("H avatar(): the copy is prepared (its root anchored, every part inert)", (function()
		for _, p in L.parts(a1) do
			if p.CanCollide ~= false or p.CanTouch ~= false or p.CanQuery ~= false then
				return false
			end
		end
		return true
	end)())
	-- seated: nil at first, the fetch once in the background (here CineRig.fromUser fails on the fake: the character copy), onReady once
	local hum = char:FindFirstChildOfClass("Humanoid")
	hum.SeatPart = W.inst("Seat", "DriverSeat", W.workspace)
	local called = 0
	local s1 = GHa.avatar(function()
		called += 1
	end)
	local s2 = GHa.avatar(function()
		called += 1
	end)
	check(("H avatar(): seated, the saved copy comes from the background fetch (first %s, then a copy; onReady %d)"):format(tostring(s1 ~= nil), called),
		s2 ~= nil and called >= 1)
	GHa.release()
	hum.SeatPart = nil
	check("H release(): a new copy after it", GHa.avatar() ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- S  Shared/Showroom
---------------------------------------------------------------------------------------------------------------------
print("section S", os.clock())
do
	-- every other view's camera: the same before / after (screens, times, the drift)
	local diffs, n = 0, 0
	for _, d in L.DEVICES do
		local vp = V2(d[2], d[3])
		local Wa = L.world(L.OVER_PRE, vp, { tv = d[7] })
		local Wb = L.world(L.OVER_ST, vp, { tv = d[7] })
		local Sa = Wa.require("ReplicatedStorage.Shared.Showroom")
		local Sb = Wb.require("ReplicatedStorage.Shared.Showroom")
		local sa = setmetatable({ origin = CF.new(0, 3000, 0), view = "Menu", visWarned = {}, visuals = {} }, Sa)
		local sb = setmetatable({ origin = CF.new(0, 3000, 0), view = "Menu", visWarned = {}, visuals = {} }, Sb)
		for view in Sa.Views do
			if view ~= "Glider" then
				for _, t in { 0, 3.7, 19.1, 61.2 } do
					local ca, fa = Sa.garageCamera(sa, view, t)
					local cb, fb = Sb.garageCamera(sb, view, t)
					n += 1
					if not (cfNear(ca, cb, 1e-9) and fa == fb) then
						diffs += 1
					end
				end
				local A, B = Sa.Views[view], Sb.Views[view]
				if not (A.eye == B.eye and A.look == B.look and A.fov == B.fov and A.screenX == B.screenX and A.yaw == B.yaw) then
					diffs += 1
				end
			end
		end
	end
	check(("S every other view's camera the same before / after (%d cameras on 9 devices)"):format(n), diffs == 0, diffs)
end
local function showroomSelf(W, Sh, body)
	local GHs = W.require("ReplicatedStorage.Shared.GliderHold")
	GHs.avatar = function()
		if body == false then
			return nil
		end
		return (L.r15(W, body))
	end
	local set = W.inst("Model", "RoadsterShowroom", W.workspace)
	local tt = W.inst("Part", "Turntable", set)
	W.inst("Part", "Floor", set)
	local car = W.inst("Model", "Roadster", set)
	W.inst("Part", "Body", car)
	local self = setmetatable({ set = set, origin = CF.new(0, 3000, 0), tableAngle = 0.4, turntable = tt, visWarned = {}, carModel = car,
		visuals = {}, view = "Exterior", shown = true, time = 0, look = {} }, Sh)
	return self, set, car
end
local function names(set)
	local out = {}
	for _, c in set:GetChildren() do
		table.insert(out, c.Name)
	end
	table.sort(out)
	return table.concat(out, ",")
end
do
	local W = L.world(L.OVER_ST, STD)
	local Sh = W.require("ReplicatedStorage.Shared.Showroom")
	local self, set, car = showroomSelf(W, Sh, {})
	local before = names(set)
	for _, id in IDS do
		Sh.setGlider(self, id)
		local g = set:FindFirstChild("ShowroomGlider")
		check(("S setGlider %s: the glider + the copy in the set, the car out of it"):format(id), g ~= nil and g:FindFirstChild("Holder") ~= nil and car.Parent == nil and self.carHidden == true and self.gliderHeld == true)
		-- its lowest point HOLD.clear over the deck, its top under HOLD.ceil
		local piv = g:GetPivot()
		local lo, hi = math.huge, -math.huge
		for _, p in L.parts(g) do
			if (p.Transparency or 0) < 1 then
				local h = p.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local y = p.CFrame:PointToWorldSpace(V3(h.X * sx, h.Y * sy, h.Z * sz)).Y - 3000
							lo, hi = math.min(lo, y), math.max(hi, y)
						end
					end
				end
			end
		end
		check(("S %s: the copy's feet %.2f over the deck (1.4), the top %.2f (<= 19.6), scale %.2f"):format(id, lo, hi, self.gliderScale), math.abs(lo - Sh.Hold.clear) < 1e-3 and hi <= Sh.Hold.ceil + 1e-3 and self.gliderScale == 1)
		self.tableAngle = 1.1
		Sh._poseTable(self)
		local yaw = select(2, g:GetPivot():ToEulerAnglesYXZ())
		check(("S %s: it turns with the turntable"):format(id), math.abs(yaw - 1.1) < 1e-6)
	end
	local g = set:FindFirstChild("ShowroomGlider")
	Sh.setGlider(self, nil)
	check("S setGlider(nil): the glider destroyed, the car back in the set exactly (the set's children as before)", g.Parent == nil and L.destroyed(g) and car.Parent == set
		and self.carHidden == false and names(set) == before, names(set))
	Sh.setGlider(self, nil)
	check("S setGlider(nil) again: nothing changes", car.Parent == set and names(set) == before)
	-- no copy: the glider alone, still no car
	local self2, set2, car2 = showroomSelf(W, Sh, false)
	Sh.setGlider(self2, "Delta")
	local g2 = set2:FindFirstChild("ShowroomGlider")
	check("S no copy (R6 / none): the glider alone over the turntable, the car still out", g2 ~= nil and g2:FindFirstChild("Holder") == nil and car2.Parent == nil and self2.gliderHeld == false)
	-- the car rebuilt (another body) while the glider shows stays out; it comes back with the car view
	local made = W.inst("Model", "RoadsterV2")
	self2.visuals = { createRoadster = function()
		return made
	end }
	self2.look = { Body = "V2" }
	Sh._rebuildCar(self2)
	check("S a car rebuilt while the glider shows stays out of the set", self2.carModel == made and made.Parent == nil)
	Sh.setGlider(self2, nil)
	check("S ... and is in the set when the car view comes back", made.Parent == set2)
	-- destroy while the car is out: nothing left
	local self3, set3, car3 = showroomSelf(W, Sh, {})
	Sh.setGlider(self3, "Twin")
	self3.hide = function() end
	Sh.destroy(self3)
	check("S destroy() with the car out of the set: the car and the glider destroyed", L.destroyed(car3) and L.destroyed(set3))
end
do
	-- the room's Ambient: nothing written in the other views; the Glider view's own, eased in and back out exactly
	local W = L.world(L.OVER_ST, STD)
	local Sh = W.require("ReplicatedStorage.Shared.Showroom")
	local Lighting = W.services.Lighting
	local self = showroomSelf(W, Sh, {})
	local base = Sh.Lighting.lighting.Ambient
	local SENT = RGB(1, 2, 3)
	Lighting.Ambient = SENT
	self.view = "Exterior"
	for _ = 1, 30 do
		Sh._viewLight(self, 1 / 60)
	end
	check("S other views: the room's Ambient never written", Lighting.Ambient == SENT and self.ambNow == nil)
	Lighting.Ambient = base
	self.view = "Glider"
	for _ = 1, 120 do
		Sh._viewLight(self, 1 / 60)
	end
	local want = Sh.Views.Glider.ambient
	check("S the Glider view: the room's Ambient eases to its own (150, 152, 160)", Lighting.Ambient == want and Lighting.OutdoorAmbient == want)
	self.view = "Exterior"
	for _ = 1, 120 do
		Sh._viewLight(self, 1 / 60)
	end
	check("S back to the car view: the garage's Ambient exactly, then no more writes", Lighting.Ambient == base and self.ambNow == nil)
	Lighting.Ambient = SENT
	Sh._viewLight(self, 1 / 60)
	check("S ... (nothing written after)", Lighting.Ambient == SENT)
end
do
	-- the framing: nine devices x nine gliders x (a standard R15, a x1.3 one)
	local worstBy = {}
	local eyeBad = 0
	for _, d in L.DEVICES do
		local w, sMax = -math.huge, 0
		local union = { math.huge, math.huge, -math.huge, -math.huge }
		for _, id in IDS do
			for _, bo in { {}, { k = 1.3 } } do
				local r = Fr.measure(d, id, bo)
				local ok, over, soft = Fr.judge(d, r.box)
				w = math.max(w, over)
				sMax = math.max(sMax, soft)
				for i = 1, 2 do
					union[i] = math.min(union[i], r.box[i])
				end
				for i = 3, 4 do
					union[i] = math.max(union[i], r.box[i])
				end
				for _, e in r.eyes do
					if math.abs(e.X) > 47 or e.Z > 41.5 or e.Z < -47.5 or e.Y > 26.5 or e.Y < 0.6 then
						eyeBad += 1
					end
				end
			end
		end
		local pn = L.panels(d)
		check(("S framing %s: every glider and body inside the view's open area (worst %+.3f of the screen)"):format(d[1], w), w <= 0, w)
		note(("framing %-15s subject x %.3f..%.3f y %.3f..%.3f | open x %.3f..%.3f y %.3f..%.3f | leaderboard / cash box over %.0f %% of the subject's box"):format(
			d[1], union[1], union[3], union[2], union[4], pn.free[1], pn.free[3], pn.free[2], pn.free[4], sMax * 100))
	end
	check("S framing: the camera stays inside the room (every device, the drift's whole cycle)", eyeBad == 0, eyeBad)
end

---------------------------------------------------------------------------------------------------------------------
-- V  UI/ItemPreview, UI/ItemVisual
---------------------------------------------------------------------------------------------------------------------
print("section V", os.clock())
local function uiWorld(over)
	local W = L.world(over, STD)
	-- a stand-in for Shared/Visuals (the real car does not build on the fake): a small car of named parts, so ItemVisual's /
	-- ItemPreview's car branches run the same way before and after
	local vis = W.find("ReplicatedStorage.Shared.Visuals")
	if vis then
		local function car(_, attrs)
			local m = W.inst("Model", "Roadster")
			local function part(name, size, at)
				local p = W.inst("Part", name, m)
				p.Size = size
				L.setCF(p, at)
				p.Transparency = 0
				return p
			end
			m.PrimaryPart = part("ChassisRoot", V3(1, 1, 1), CF.new(0, 1, 0))
			part("Body", V3(6, 2.5, 14), CF.new(0, 1.8, 0))
			part("LicensePlate", V3(0.1, 0.7, 1.4), CF.new(0, 1.2, 7))
			part("WingBlade", V3(5, 0.2, 1), CF.new(0, 3.4, 6))
			part("Tyre", V3(1, 2.4, 2.4), CF.new(-3, 1.2, -4.5))
			part("DriverSeat", V3(2, 1, 2), CF.new(-1.3, 1.4, 0.7))
			m:SetAttribute("Look", tostring(attrs and attrs.Paint))
			return m
		end
		W.modules[vis] = setmetatable({ createRoadster = car }, { __index = function()
			return function() end
		end })
	end
	local GHv = W.find("ReplicatedStorage.Shared.GliderHold") and W.require("ReplicatedStorage.Shared.GliderHold")
	if GHv then
		GHv.avatar = function()
			return (L.r15(W))
		end
	end
	return W
end
do
	local W = uiWorld(L.OVER_ST)
	local IP = W.require("Players.Tester.PlayerScripts.UI.ItemPreview")
	local p = IP.attach(W.inst("Frame", "Card", W.playerGui), "Glider", { Glider = "Admin" })
	local m = p and p.viewport:FindFirstChildOfClass("Model")
	check("V ItemPreview Glider without Holder (RING RUN's prize): the glider alone, as before", m ~= nil and m:FindFirstChild("Holder") == nil and #L.parts(m) == 28)
	check("V ItemPreview Glider: lit from the camera's side", p and p.viewport.LightDirection == IP.GliderLight.dir and p.viewport.Ambient == IP.GliderLight.ambient)
	local q = IP.attach(W.inst("Frame", "Card2", W.playerGui), "Glider", { Glider = "Para", Holder = true })
	local mq = q and q.viewport:FindFirstChildOfClass("Model")
	check("V ItemPreview Glider + Holder: the player's copy under it", mq ~= nil and mq:FindFirstChild("Holder") ~= nil)
	-- the detail card
	local IV = W.require("Players.Tester.PlayerScripts.UI.ItemVisual")
	local Config = W.require("ReplicatedStorage.Shared.Config")
	local box = W.inst("Frame", "Visual", W.inst("Frame", "Card3", W.playerGui))
	local h = IV.show(box, { cat = "Glider", item = Config.findCosmetic("Glider", "Twin"), equipped = {} })
	local vp = box:FindFirstChild("Preview")
	local model = vp and vp:FindFirstChildOfClass("Model")
	check("V ItemVisual detail card: the Twin Arc with the player's copy (no car)", h ~= nil and model ~= nil and model:FindFirstChild("Holder") ~= nil)
	W.clock += 1.3
	W.services.RunService.RenderStepped:Fire(1 / 60)
	local cam = vp and vp.CurrentCamera
	check("V ItemVisual detail card: the light follows the camera (KEY_LIGHT)", cam ~= nil and near(vp.LightDirection, cam.CFrame:VectorToWorldSpace(V3(-0.35, -0.65, -1).Unit), 1e-6))
	-- the in-world shop's turntable
	local box2 = W.inst("Frame", "Stage", W.inst("Frame", "Showcase", W.playerGui))
	local h2 = IV.show(box2, { cat = "Glider", item = Config.findCosmetic("Glider", "Delta"), equipped = { Paint = "Silver" }, whole = true, aspect = 1.4 })
	local vp2 = box2:FindFirstChild("Preview")
	local wm = vp2 and vp2:FindFirstChildOfClass("WorldModel")
	local kids = {}
	for _, c in (wm and wm:GetChildren() or {}) do
		table.insert(kids, c.Name)
	end
	table.sort(kids)
	check("V ItemVisual showcase (whole): the glider + the copy on the disc, NO car", h2 ~= nil and wm ~= nil and table.concat(kids, ",") == "Glider_Delta,Turntable,TurntableRim"
		and wm:FindFirstChild("Glider_Delta"):FindFirstChild("Holder") ~= nil, table.concat(kids, ","))
	local disc = wm and wm:FindFirstChild("Turntable")
	local g = wm and wm:FindFirstChild("Glider_Delta")
	local lo = math.huge
	for _, p2 in L.parts(g) do
		if (p2.Transparency or 0) < 1 then
			lo = math.min(lo, p2.CFrame.Position.Y - 0.5)
		end
	end
	check("V ItemVisual showcase: the disc under the copy's feet", disc ~= nil and disc.CFrame.Position.Y < lo)
	local cam2 = vp2.CurrentCamera
	local c0 = cam2.CFrame
	W.clock += 6
	W.services.RunService.RenderStepped:Fire(1 / 60)
	check("V ItemVisual showcase: only the camera turns, the light with it", cam2.CFrame ~= c0 and g:GetPivot() == CF.new()
		and near(vp2.LightDirection, cam2.CFrame:VectorToWorldSpace(V3(-0.35, -0.65, -1).Unit), 1e-6))
	local box3 = W.inst("Frame", "Stage", W.inst("Frame", "Showcase2", W.playerGui))
	local h3 = IV.show(box3, { cat = "Glider", item = nil, equipped = {}, whole = true, aspect = 1.4 })
	local wm3 = box3:FindFirstChild("Preview") and box3.Preview:FindFirstChildOfClass("WorldModel")
	check("V ItemVisual showcase with nothing picked: the tab's first glider (Classic), no car", h3 ~= nil and wm3 ~= nil and wm3:FindFirstChild("Glider_Classic") ~= nil)
	-- a seated driver: no copy at first (the fetch is out), the glider alone; when it lands the showcase is drawn again with it
	local GHv = W.require("ReplicatedStorage.Shared.GliderHold")
	local pending = nil
	GHv.avatar = function(onReady)
		if onReady then
			pending = onReady
		end
		return nil
	end
	local box4 = W.inst("Frame", "Stage", W.inst("Frame", "Showcase4", W.playerGui))
	W.inst("Frame", "Floor", box4)
	IV.show(box4, { cat = "Glider", item = Config.findCosmetic("Glider", "Para"), equipped = {}, whole = true, aspect = 1.4 })
	local wm4 = box4.Preview:FindFirstChildOfClass("WorldModel")
	check("V seated (the copy still coming): the showcase shows the glider alone, no car", wm4 ~= nil and wm4:FindFirstChild("Glider_Para") ~= nil and wm4.Glider_Para:FindFirstChild("Holder") == nil and pending ~= nil)
	GHv.avatar = function()
		return (L.r15(W))
	end
	pending()
	local previews, hits = 0, 0
	for _, c in box4:GetChildren() do
		if c.Name == "Preview" then
			previews += 1
		elseif c.Name == "SpinHit" then
			hits += 1
		end
	end
	local wm5 = box4:FindFirstChild("Preview") and box4.Preview:FindFirstChildOfClass("WorldModel")
	check("V ... when the copy lands: drawn again once, now with the copy (one view, one spin pad, the stage's own frames kept)", previews == 1 and hits == 1
		and wm5 ~= nil and wm5.Glider_Para:FindFirstChild("Holder") ~= nil and box4:FindFirstChild("Floor") ~= nil, previews .. "/" .. hits)
	check("V no warning on the UI side", #W.warns == 0, table.concat(W.warns, " | "))
end
do
	-- every other kind / category: the same instances before / after
	local function dumpOf(over, fn)
		local W = uiWorld(over)
		local ok, res = pcall(fn, W)
		if not ok then
			return "ERROR " .. tostring(res)
		end
		return res
	end
	local kinds = { { "Rims", { Rims = "Stock" } }, { "Wing", { WingFinish = "Carbon" } }, { "Doors", { DoorStyle = "Butterfly" } }, { "Body", { Body = "Roadster" } },
		{ "WingOnly", { WingFinish = "AdminWing" } } }
	local same, n = 0, 0
	local builtK = 0
	for _, k in kinds do
		local function f(W)
			local IP = W.require("Players.Tester.PlayerScripts.UI.ItemPreview")
			local card = W.inst("Frame", "Card", W.playerGui)
			local p = IP.attach(card, k[1], k[2])
			return (F.dump(card)) .. "|" .. tostring(p ~= nil)
		end
		local a, b = dumpOf(L.OVER_PRE, f), dumpOf(L.OVER_ST, f)
		n += 1
		if a == b then
			same += 1
		else
			note("ItemPreview " .. k[1] .. " differs")
		end
		if string.sub(b, -5) == "|true" then
			builtK = (builtK or 0) + 1
		end
	end
	check(("V ItemPreview: every other kind builds the same (%d / %d)"):format(same, n), same == n)
	note(("ItemPreview other kinds: %d / %d the same; %d built a view on the fake"):format(same, n, builtK or 0))
	local cats = { "Paint", "Rims", "Doors", "Wing", "Tint", "Underglow", "Trail", "BoostColor", "Interior", "Body", "Engine" }
	local sameC, nC, built = 0, 0, 0
	for _, cat in cats do
		for _, whole in { false, true } do
			local function f(W)
				local IV = W.require("Players.Tester.PlayerScripts.UI.ItemVisual")
				local Config = W.require("ReplicatedStorage.Shared.Config")
				local item = (Config.Cosmetics[cat] or {})[2] or (Config.Cosmetics[cat] or {})[1]
				local box = W.inst("Frame", "Stage", W.inst("Frame", "Holder", W.playerGui))
				local h = IV.show(box, { cat = cat, item = item, equipped = { Paint = "Silver" }, whole = whole, aspect = 1.4 })
				return (F.dump(box)) .. "|" .. tostring(h ~= nil)
			end
			local a, b = dumpOf(L.OVER_PRE, f), dumpOf(L.OVER_ST, f)
			nC += 1
			if a == b then
				sameC += 1
			else
				note(("ItemVisual %s whole=%s differs"):format(cat, tostring(whole)))
			end
			if string.find(b, "|true", 1, true) then
				built += 1
			end
		end
	end
	check(("V ItemVisual: every other category, detail and showcase, builds the same before / after (%d / %d; %d of them built a view on the fake)"):format(sameC, nC, built), sameC == nC)
	note(("ItemVisual other categories: %d / %d the same before / after; %d of the %d built a view on the fake (a car view needs Visuals' car: the rest fail the same way before and after)"):format(sameC, nC, built, nC))
end

for _, s in notes do
	print("NOTE " .. s)
end
for _, f in fails do
	print("FAIL " .. f)
end
local secs = {}
for k, v in tally do
	table.insert(secs, ("%s %d / %d"):format(k, v[1], v[2]))
end
table.sort(secs)
print("sections (passed / failed): " .. table.concat(secs, ", "))
print(("g6_check: %d passed, %d failed"):format(pass, fail))
if fail > 0 then
	process.exit(1)
end
