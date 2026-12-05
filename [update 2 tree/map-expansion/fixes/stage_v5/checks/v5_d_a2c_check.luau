--!nocheck
-- fixes/stage_v5/checks/v5_d_a2c_check.luau (V5 2026-11-28, job D): fixes/stage_a2/checks/a2_c_check.luau (which holds every
-- check of fixes/stage_skydive4/checks/v4_c_check.luau) carried onto the V5 stage (./v5_d_host.luau = a2_host on stage_v5: a
-- file the stage lacks = today's src), with the design's section 10 changes: the padlock / view.locked / view.low and the
-- controls' cross are gone (D's two lock checks replaced by V5's: no lock, the glider button, need 20, the switch ABOVE the
-- jump button, the canopy from Shared/Gliders, DIVE AGAIN in units); K's two film checks read F's V5 film (the call card
-- gone with E1 / E3; SkydiveIntroClips marked RING RUN or V5). Everything else as it was. What follows is a2_c_check's header.
-- fixes/stage_a2/checks/a2_c_check.luau (RING RUN 2026-11-27, contract A2b "C"; Lune 0.10.5): SKYDIVE 4's client check carried
-- over onto the stage fixes/stage_a2/src (a file the stage does not hold is today's, from src: ./a2_host.luau), every check of it
-- kept, plus section K: the RING RUN client files compile and keep --!strict, and their code, read (the bar's spec, the dive
-- pill under the bar, DIVE AGAIN, the results, the panel's key, the film's event pieces). Run:
--   lune run "<MX>/fixes/stage_a2/checks/a2_c_check.luau"
-- What follows is v4_c_check's header as it was:
-- fixes/stage_skydive4/checks/v4_c_check.luau (contract V4, builder C, 2026-11-27; Lune 0.10.5): the client side of SKYDIVE 4
-- offline, carried over from tools/v3_c_check.luau (SKYDIVE 3) with the sky stage added.
--   lune run "<MX>/fixes/stage_skydive4/checks/v4_c_check.luau"   (prints every failed check, the notes and the counts; exit 1 on a fail)
-- On the staged files in fixes/stage_skydive4/src (whatever S has staged of Shared/Skydive + SkydiveConfig by then); Roblox's
-- datatypes from ./v4_host.luau (a copy of tools/v2_host.luau). NOT Roblox: no engine, no parts, no rendering.
--   A  every file builder C changed or made compiles (Luau's compiler: a syntax check, NOT Roblox's type checker)
--   B  SkydiveView's camera (as V3): each phase frames the body, no jump at a phase change, the fall never turns by itself
--   C  SkydiveView's body (as V3): every joint finite in both phases
--   D  the code, read: no ascent; the SKYDIVE 3 pieces kept; SKYDIVE 4's: the sky stage never moves ReplicationFocus or anchors
--      the body, creates nothing in its frame function, moves with BulkMoveTo, casts no shadow; the film leaves the white-out
--      on and calls the stage's sync in finish(); the HUD has the padlock and the ring marker
--   E  whole dives through the real staged Skydive.step from Launch.Apex at 30 / 60 / 144 Hz (no NaN, it comes down)
--   F  the sky stage's maths: Sky's defaults, the white-out, the deck's tiles (whole steps, its edge), the rings to draw, the
--      next ring, the clouds (seeded, clear of the course and the rings, within their caps), the edge marker, a mover
--   G  a whole sky stage flown: a diver falling from the apex to the deck on a test course of SKYDIVE 4's shape; how often
--      each list is read again, the most parts in view (<= Sky.Budget)
--   H  the staged course (S's Skydive.rings()): its sky rings, the parts the client would draw, the clouds kept off it
local process = require("@lune/process")
local H = require("./v5_d_host")
local ST = H.WORK .. "fixes/stage_v5/src/"
local PRE = H.WORK .. "fixes/stage_v5/pre/src/"
local K, S, View = H.shared(ST)
local V3, CF = H.Vector3, H.CFrame

local pass, fail = 0, 0
local fails = {}
local notes = {}
local tally: { [string]: number } = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail ~= nil then ": " .. tostring(detail) else ""))
	end
end
local function note(s: string)
	table.insert(notes, s)
end
local function finite(x: number): boolean
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end
local function finiteV(v): boolean
	return finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function code(s: string): string
	-- (comments out: a word in a comment is not a use)
	local out = {}
	for line in string.gmatch(s .. "\n", "(.-)\n") do
		table.insert(out, (string.gsub(line, "%-%-.*$", "")))
	end
	return table.concat(out, "\n")
end

-- A -----------------------------------------------------------------------------------------------------------------
local FILES = {
	"Client/Controllers/SkydiveController.lua", "Client/Controllers/SkydiveCamController.lua", "Client/UI/SkydiveHud.lua",
	"Shared/SkydiveView.lua", "Client/Controllers/SkydiveSkyController.lua", "Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua",
	"Client/Controllers/SkydiveIntroController.lua",
}
for _, rel in FILES do
	local ok, err = H.compiles(ST .. rel)
	check("A compiles " .. rel, ok, err)
	local src = H.read(ST .. rel)
	local was = H.exists(PRE .. rel) and H.read(PRE .. rel) or "--!strict"
	check("A --!strict kept " .. rel, string.sub(src, 1, 9) == "--!strict" or not string.find(was, "^%-%-!strict"))
end

-- B -----------------------------------------------------------------------------------------------------------------
local APEX = K.Launch.Apex
-- (the test course and the flown sky stage start at SKYDIVE 4's apex whatever the staged config says)
local TOP = V3.new(APEX.X, math.max(APEX.Y, 10000), APEX.Z)
do
	local cam = View.newCam()
	local h = V3.new(0.6, 0, -0.8).Unit
	local pos = APEX + V3.new(0, 3, 0)
	local function info(phase, p, extra)
		local t = { phase = phase, pos = p, heading = h, speed = 120, dYaw = 0, dPitch = 0, input = false, now = os.clock() }
		for k, v in extra or {} do
			t[k] = v
		end
		return t
	end
	check("B 'ascent' is not a phase", View.camStep(cam, info("ascent", pos)) == nil)
	View.camReset(cam)
	local lastAt, maxJump, now = nil, 0, 0
	for _, ph in { { "fall", 240 }, { "canopy", 240 }, { "land", 90 } } do
		for _ = 1, ph[2] do
			now += 1 / 60
			pos += V3.new(0.5, -1.5, -0.6)
			local cf, fov, focus = View.camStep(cam, info(ph[1], pos, { now = now, speed = if ph[1] == "fall" then 160 else 30 }), 1 / 60)
			check("B frames the body (" .. ph[1] .. ")", cf ~= nil and fov ~= nil and focus ~= nil and (focus - pos).Magnitude < 8 and finiteV(cf.Position))
			if lastAt then
				maxJump = math.max(maxJump, (cf.Position - lastAt).Magnitude)
			end
			lastAt = cf.Position
		end
	end
	check("B no jump at a phase change (studs in one frame)", maxJump < 6, maxJump)
	View.camReset(cam)
	local cfA = View.camStep(cam, info("fall", pos, { now = 0 }), 1 / 60)
	local yaw0 = math.atan2(-cfA.LookVector.X, -cfA.LookVector.Z)
	local cfB
	for i = 1, 300 do
		local a = i * 0.02
		cfB = View.camStep(cam, { phase = "fall", pos = pos, heading = V3.new(math.sin(a), 0, -math.cos(a)), speed = 100, now = i / 60, dYaw = 0, dPitch = 0 }, 1 / 60)
	end
	check("B the fall never turns by itself", math.abs(math.atan2(-cfB.LookVector.X, -cfB.LookVector.Z) - yaw0) < 1e-6)
end

-- C -----------------------------------------------------------------------------------------------------------------
do
	local bad, n = 0, 0
	for _, phase in { "fall", "canopy" } do
		for _, sink in { -20, 0, 9, 55, 110, 176, 300 } do
			for _, lean in { -1, 0, 1 } do
				for _, x in { -1, 0, 1 } do
					for _, tumble in { nil, 0, 1 } do
						local out = {}
						View.pose(phase, { t = 3.7, sink = sink, lean = lean, bank = x, turn = x, flare = math.abs(x), open = 0.3, tumble = tumble, seed = 2 }, out)
						n += 1
						for _, j in View.Joints do
							local a = out[j]
							if not (a and finite(a[1]) and finite(a[2]) and finite(a[3])) then
								bad += 1
								break
							end
						end
					end
				end
			end
		end
	end
	check("C every joint finite (" .. n .. " poses)", bad == 0, bad)
end

-- D -----------------------------------------------------------------------------------------------------------------
do
	local ctl = H.read(ST .. "Client/Controllers/SkydiveController.lua")
	local cam = H.read(ST .. "Client/Controllers/SkydiveCamController.lua")
	local hud = H.read(ST .. "Client/UI/SkydiveHud.lua")
	local sky = H.read(ST .. "Client/Controllers/SkydiveSkyController.lua")
	local film = H.read(ST .. "Client/Controllers/SkydiveIntroController.lua")
	local view = H.read(ST .. "Shared/SkydiveView.lua")
	for name, src in { SkydiveController = ctl, SkydiveCamController = cam, SkydiveHud = hud, SkydiveSkyController = sky } do
		local c = code(src)
		for _, word in { "SkyRide", "SkyT0", "SkyOff", '"launch"', "beginAscent", "stepAscent" } do
			check("D no ascent in " .. name .. ": " .. word, string.find(c, word, 1, true) == nil)
		end
	end
	for name, src in { SkydiveController = ctl, SkydiveHud = hud, SkydiveSkyController = sky, SkydiveView = view, SkydiveIntroController = film } do
		local c = code(src)
		check("D " .. name .. " never touches ReplicationFocus", string.find(c, "ReplicationFocus", 1, true) == nil)
	end
	check("D the sky stage never anchors / moves the body", string.find(code(sky), "HumanoidRootPart", 1, true) == nil and string.find(code(sky), "Character", 1, true) == nil)
	check("D the HUD reads SkyIntro and SkyCar", string.find(hud, 'GetAttribute("SkyIntro")', 1, true) ~= nil and string.find(hud, 'GetAttribute("SkyCar")', 1, true) ~= nil)
	check("D the HUD's ring count is 'got / need'", string.find(hud, '"%d / %d"', 1, true) ~= nil)
	check("D the camera stands down during the film", string.find(cam, 'GetAttribute("SkyIntro")', 1, true) ~= nil)
	check("D the rig's force is finite", string.find(ctl, "lv.MaxForce = mass * RIG_ACCEL", 1, true) ~= nil)
	check("D the rig waits for an unanchored root", string.find(ctl, ".Anchored", 1, true) ~= nil)
	-- the sky stage's frame function: nothing made or destroyed in it
	local c = code(sky)
	local a = string.find(c, "local function frame()", 1, true)
	local b = a and string.find(c, "\nend\n", a, true)
	local body = if a and b then string.sub(c, a, b) else ""
	check("D the sky stage's frame() was found", #body > 200)
	for _, word in { "Instance.new", ":Clone(", ":Destroy(", "ScaleTo(", "GetDescendants" } do
		check("D nothing made / scanned in the sky stage's frame(): " .. word, string.find(body, word, 1, true) == nil)
	end
	check("D the sky stage moves many parts with BulkMoveTo", select(2, string.gsub(body, "BulkMoveTo", "")) >= 2)
	check("D the sky stage's parts cast no shadow, collide / query / touch nothing", string.find(c, "p.CastShadow = false", 1, true) ~= nil and string.find(c, "p.CanCollide, p.CanQuery, p.CanTouch = false, false, false", 1, true) ~= nil)
	check("D the sky stage makes no light", string.find(c, "Instance.new(\"PointLight", 1, true) == nil and string.find(c, "Instance.new(\"SpotLight", 1, true) == nil and string.find(c, "Instance.new(\"SurfaceLight", 1, true) == nil)
	check("D the deck is opaque (no Transparency written on a deck tile)", string.find(c, "Transparency = ", 1, true) == nil or string.find(c, "p.Transparency", 1, true) == nil)
	check("D the sky stage's white-out is under the HUDs (DisplayOrder 5)", string.find(c, "g.DisplayOrder = 5", 1, true) ~= nil)
	check("D the film leaves the white-out on", string.find(film, "SkyStageWhite = true", 1, true) ~= nil)
	check("D the film's finish() reads the sky stage again", string.find(film, 'lazy("Controllers", "SkydiveSkyController")', 1, true) ~= nil)
	check("D the film still hands the camera back in the start frame", string.find(film, 'finish("start", true)', 1, true) ~= nil)
	-- V5 2026-11-28 (design section 10): no padlock, no view.locked / view.low, no controls' cross; the ring marker kept
	check("D (V5) the HUD has no padlock, no cross; the ring marker kept", string.find(hud, 'Name = "Lock"', 1, true) == nil and string.find(hud, 'Name = "Controls"', 1, true) == nil
		and string.find(hud, 'Name = "RingMark"', 1, true) ~= nil)
	check("D (V5) view.locked / view.low gone from the controller and the HUD", string.find(code(ctl), "view.locked", 1, true) == nil and string.find(code(ctl), "view.low", 1, true) == nil
		and string.find(code(hud), "v.locked", 1, true) == nil)
	check("D (V5) the glider button: OPEN / CLOSE faces, the switch above Roblox's jump button (12 units)", string.find(hud, "local function paintButton(mode: string)", 1, true) ~= nil
		and string.find(hud, "jumpGap = 12", 1, true) ~= nil and string.find(hud, "local bottom = jt - M.jumpGap", 1, true) ~= nil)
	check("D (V5) the quest's need is 20", K.Mission.Need == 20, K.Mission.Need)
	check("D (V5) the canopy from Shared/Gliders", string.find(ctl, "pcall(Gliders.build,", 1, true) ~= nil and string.find(ctl, "Gliders.place(", 1, true) ~= nil)
	check("D (V5) DIVE AGAIN in the HUD's units (section 7: 150 x 54 / 184 x 64, tablets x1.3)", string.find(hud, "againW = (if phone then 150 elseif tablet then 150 * 1.3 else 184)", 1, true) ~= nil)
	check("D the controller counts passed rings by index", string.find(ctl, "view.passed[index] = true", 1, true) ~= nil)
	check("D no emoji literal in any client file", not string.find(ctl .. cam .. hud .. sky .. film .. view, "[\240-\244]"))
end

-- E -----------------------------------------------------------------------------------------------------------------
do
	for _, hz in { 30, 60, 144 } do
		local look = V3.new(-0.6, 0, -0.8)
		local d = S.newDive(APEX + V3.new(0, 3, 0), look * 30, look, true)
		local nan, t = false, 0
		local right = V3.new(-look.Z, 0, look.X)
		while d.p.Y > 5 and t < 1200 do
			t += 1 / hz
			local mv = if d.p.Y > 1500 then V3.new(0, 0, -1) else V3.new(0.7, 0, -0.7)
			local world = right * mv.X + look * (-mv.Z)
			if world.Magnitude > 1 then
				world = world.Unit
			end
			S.step(d, { move = world, look = look, turn = mv.X, drive = -mv.Z }, 1 / hz)
			if not finiteV(d.v) or not finiteV(d.p) then
				nan = true
				break
			end
		end
		check(("E no NaN in a whole dive from the apex (%d Hz)"):format(hz), not nan)
		check(("E the dive comes down (%d Hz)"):format(hz), d.p.Y <= 5, d.p.Y)
		if hz == 60 then
			note(("a full dive from y %.0f: %.0f s"):format(APEX.Y, t))
		end
	end
end

-- F -----------------------------------------------------------------------------------------------------------------
local SK = View.sky()
do
	check("F Sky: the band holds the deck", SK.Band.top > SK.DeckY and SK.Band.bottom < SK.DeckY, ("%d < %d < %d"):format(SK.Band.bottom, SK.DeckY, SK.Band.top))
	check("F Sky: DeckGrid odd", SK.DeckGrid % 2 == 1)
	check("F Sky: a deck part fits a part's size limit", SK.DeckTile <= 2048 and math.min(SK.DeckTile, SK.TileWide) <= 2048)
	check("F Sky: the deck reaches DeckFar x the stage's height", SK.DeckWide >= SK.DeckFar * (SK.Top - SK.DeckY) - 1e-6)
	-- whiteness
	check("F white 0 above the band", View.whiteness(SK.Band.top + 1, SK) == 0 and View.whiteness(SK.Band.top, SK) == 0)
	check("F white 0 under the band", View.whiteness(SK.Band.bottom - 1, SK) == 0)
	check("F white full at the deck", View.whiteness(SK.DeckY, SK) >= 0.999, View.whiteness(SK.DeckY, SK))
	local mono = true
	local prev = 0
	for y = SK.Band.top, SK.DeckY, -5 do
		local w = View.whiteness(y, SK)
		if w < prev - 1e-9 then
			mono = false
		end
		prev = w
	end
	prev = 0
	for y = SK.Band.bottom, SK.DeckY, 5 do
		local w = View.whiteness(y, SK)
		if w < prev - 1e-9 then
			mono = false
		end
		prev = w
	end
	check("F white grows toward the deck from both sides", mono)
	-- the deck
	local worstEdge = math.huge
	local keys, last = 0, nil
	for i = 0, 4000 do
		local x, z = -150000 + i * 75.3, 4000 + i * 31.7
		local key, centres, T = View.deckLayout(x, z, SK)
		local di, dk = View.deckCell(x, z, SK)
		check("F deck: the cell and the layout agree", key == di .. "," .. dk)
		if key ~= last then
			keys += 1
			last = key
		end
		-- the camera over the middle tile; the deck's edge at least (grid - 1) / 2 tiles off
		local mid = centres[(#centres + 1) / 2]
		local half = (SK.DeckGrid * T) / 2
		local ex = half - math.abs(x - mid.X)
		local ez = half - math.abs(z - mid.Z)
		worstEdge = math.min(worstEdge, ex, ez)
		if i == 0 then
			check("F deck: DeckGrid^2 tiles", #centres == SK.DeckGrid * SK.DeckGrid)
			check("F deck: the tiles' tops at DeckY", math.abs(mid.Y + SK.DeckThick / 2 - SK.DeckY) < 1e-6)
		end
	end
	local moved = math.sqrt((4000 * 75.3) ^ 2 + (4000 * 31.7) ^ 2)
	check("F deck: steps only in whole tiles (key changes <= the tiles crossed + 2)", keys <= (4000 * 75.3 + 4000 * 31.7) / SK.TileWide + 2, keys)
	check("F deck: its edge never nearer than a whole tile", worstEdge >= SK.TileWide - 1e-6, worstEdge)
	local h = SK.Top - SK.DeckY
	local under = math.deg(math.atan2(h, worstEdge))
	note(("deck: %d x %d tiles of %.0f studs (a %d-stud part, SpecialMesh x %.1f) = %.0f across; from the top (%.0f over it) its nearest edge is %.0f off, %.1f deg under the horizon (from DeckY + 1,000: %.1f deg); %d steps over %.0f studs"):format(
		SK.DeckGrid, SK.DeckGrid, SK.TileWide, math.min(SK.DeckTile, SK.TileWide), SK.TileWide / math.min(SK.DeckTile, SK.TileWide), SK.DeckWide, h, worstEdge, under,
		math.deg(math.atan2(1000, worstEdge)), keys, moved))
	check("F deck: from the stage's top its edge is within 8 deg of the horizon", under <= 8, under)
	-- mist
	check("F mist 0 outside a cloud", View.mist(100, 90, SK) == 0)
	check("F mist at the heart = Mist", math.abs(View.mist(0, 90, SK) - SK.Mist) < 1e-9)
	-- the edge marker
	local inside, x, y = View.edgeMark(400, 300, 10, 800, 600, 46, 40)
	check("F edge: a point on screen is inside, as it is", inside and x == 400 and y == 300)
	local i2, x2, y2, r2 = View.edgeMark(5000, 280, 10, 800, 600, 46, 40)
	check("F edge: far right -> the right edge, pointing right", not i2 and math.abs(x2 - (800 - 46)) < 1e-6 and math.abs(r2 - 90) < 5, ("%.1f %.1f %.1f"):format(x2, y2, r2))
	local i3, x3, y3, r3 = View.edgeMark(400, -3000, 10, 800, 600, 46, 40)
	check("F edge: far up -> the top edge, pointing up", not i3 and math.abs(y3 - 46) < 1e-6 and math.abs(r3) < 1, ("%.1f %.1f %.1f"):format(x3, y3, r3))
	local i4, x4, y4, r4 = View.edgeMark(400, 9000, 10, 800, 600, 46, 40)
	check("F edge: far down -> over the bottom pad, pointing down", not i4 and math.abs(y4 - (600 - 46 - 40)) < 1e-6 and math.abs(math.abs(r4) - 180) < 1, ("%.1f %.1f %.1f"):format(x4, y4, r4))
	local i5, x5, y5, r5 = View.edgeMark(600, 300, -10, 800, 600, 46, 40)
	check("F edge: behind the camera -> mirrored (to the left)", not i5 and x5 < 400 and math.abs(r5 + 90) < 10, ("%.1f %.1f %.1f"):format(x5, y5, r5))
	local i6 = View.edgeMark(400, 300, -10, 800, 600, 46, 40)
	check("F edge: a point behind the camera is never 'inside'", not i6)
	-- the kinds' colours: one each, all different
	local seen, distinct = {}, true
	for _, kind in { "big", "slalom", "chain", "gap", "gate", "easy", "hard", "mover", "breakout", "canopy" } do
		local c = View.kindColor(kind)
		local k = ("%d,%d,%d"):format(math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
		if seen[k] then
			distinct = false
		end
		seen[k] = true
	end
	check("F every kind its own colour", distinct)
end

-- a test course of SKYDIVE 4's shape (contract V4 2.5, heights as there; NOT S's course): sky rings A .. G, a fork, movers;
-- H / I ground rings
local function testCourse(): { any }
	local list = {}
	local p = V3.new(TOP.X, 0, TOP.Z)
	local function ring(y, r, kind, section, dx, dz, opt)
		p = p + V3.new(dx, 0, dz)
		local at = V3.new(p.X, y, p.Z)
		local cf = CF.lookAt(at, at + V3.new(0, -1, 0), V3.new(0, 0, -1))
		local row = { index = #list + 1, cf = cf, r = r, kind = kind, stage = if y > 3400 then "sky" else "ground", section = section }
		for k, v in opt or {} do
			row[k] = v
		end
		table.insert(list, row)
		return row
	end
	for i = 1, 4 do ring(9700 - (i - 1) * 200, 50, "big", "A", 0, -60) end
	for i = 1, 6 do ring(8900 - (i - 1) * 280, 30, "slalom", "B", if i % 2 == 0 then 380 else -380, -60) end
	for i = 1, 6 do ring(7300 - (i - 1) * 80, 20, "chain", "C", 0, 0) end
	ring(6800, 40, "gap", "D", 0, -100)
	ring(6000, 40, "gap", "D", 650, 0)
	for i = 1, 5 do ring(5900 - (i - 1) * 220, 36, "gate", "E", 120, -60) end
	ring(4900, 40, "big", "F", 0, -60)
	local fork = p
	for i = 1, 4 do ring(4750 - (i - 1) * 150, 45, "easy", "F", -40, -60, { branch = "easy" }) end
	p = fork
	for i = 1, 4 do ring(4750 - (i - 1) * 150, 22, "hard", "F", if i % 2 == 0 then 300 else -100, -40, { branch = "hard" }) end
	for i = 1, 4 do ring(4200 - (i - 1) * 130, 34, "mover", "G", 0, -80, { move = { axis = V3.new(1, 0, 0), amp = 80, period = 5, phase = i, circle = i == 3 } }) end
	for i = 1, 6 do ring(3000 - (i - 1) * 420, 40, "breakout", "H", -60, 80) end
	for i = 1, 3 do ring(160 - (i - 1) * 40, 32, "canopy", "I", 80, 0) end
	return list
end
local function fakeSky(list)
	return { rings = function() return list end, ringReach = function(r) return (r.r or 32) + 2 end }
end

do
	local course = testCourse()
	local F = fakeSky(course)
	local rows = View.ringList(F)
	local nSky = 0
	for _, r in rows do
		if r.stage == "sky" then
			nSky += 1
		end
	end
	check("F test course: " .. #rows .. " rings, " .. nSky .. " in the sky", #rows == 45 and nSky == 36, #rows .. " / " .. nSky)
	-- the ring plan
	local plan = View.ringPlan(rows, 9800, {}, 9, 2200)
	check("F plan: at most the cap", #plan <= 9, #plan)
	local okPlan = true
	for _, r in plan do
		if r.stage ~= "sky" or r.pos.Y > 9800 + r.r + 40 or r.pos.Y < 9800 - 2200 then
			okPlan = false
		end
	end
	check("F plan: only sky rings within the height window", okPlan)
	check("F plan: nearest under first", plan[1] and plan[1].index == 1)
	local passed = { [1] = true, [2] = true }
	local plan2 = View.ringPlan(rows, 9500, passed, 9, 2200)
	local hasPassed = false
	for _, r in plan2 do
		if passed[r.index] then
			hasPassed = true
		end
	end
	check("F plan: a passed ring is not drawn", not hasPassed)
	check("F plan: nothing under the deck", #View.ringPlan(rows, 3000, {}, 9, 2200) == 0)
	-- the next ring
	local nx = View.nextRing(rows, V3.new(TOP.X, 9750, TOP.Z - 60), {})
	check("F next: the first ring from just over it", nx and nx.index == 1, nx and nx.index)
	local nx2 = View.nextRing(rows, V3.new(TOP.X, 9650, TOP.Z - 60), {})
	check("F next: a ring above the diver is skipped (missed)", nx2 and nx2.index == 2, nx2 and nx2.index)
	-- the fork: from just under the shared ring, the line under the diver's side
	local easy1, hard1
	for _, r in rows do
		if r.branch == "easy" and not easy1 then easy1 = r end
		if r.branch == "hard" and not hard1 then hard1 = r end
	end
	local onHard = View.nextRing(rows, V3.new(hard1.pos.X, 4800, hard1.pos.Z), {})
	local onEasy = View.nextRing(rows, V3.new(easy1.pos.X, 4800, easy1.pos.Z), {})
	check("F next: in the fork, the line under the diver", onHard == hard1 and onEasy == easy1, (onHard and onHard.index or -1) .. " " .. (onEasy and onEasy.index or -1))
	-- the path
	local path = View.skyPath(rows, TOP, SK)
	local forkRow
	for _, r in rows do
		if r.section == "F" and r.branch == nil then forkRow = r end
	end
	local toEasy, toHard = false, false
	for _, sgm in path do
		if (sgm.a - forkRow.pos).Magnitude < 1e-6 and (sgm.b - easy1.pos).Magnitude < 1e-6 then toEasy = true end
		if (sgm.a - forkRow.pos).Magnitude < 1e-6 and (sgm.b - hard1.pos).Magnitude < 1e-6 then toHard = true end
	end
	check("F path: the fork leads to both lines", toEasy and toHard)
	check("F path: the apex to the first ring", (path[1].a - TOP).Magnitude < 1e-6 and (path[1].b - rows[1].pos).Magnitude < 1e-6)
	-- the clouds
	local cam = V3.new(TOP.X + 300, 8000, TOP.Z - 500)
	local k1, l1 = View.airClouds(cam, SK, rows, path, SK.AirCap)
	local k2, l2 = View.airClouds(cam, SK, rows, path, SK.AirCap)
	local same = k1 == k2 and #l1 == #l2
	for i = 1, math.min(#l1, #l2) do
		if l1[i].key ~= l2[i].key or (l1[i].pos - l2[i].pos).Magnitude > 1e-9 then same = false end
	end
	check("F clouds: seeded (the same twice)", same)
	check("F clouds: at most the cap", #l1 <= SK.AirCap, #l1)
	-- clear of the course, the film's climb and the rings, over the deck: over many places
	local nearPath, nearRing, low, total = 0, 0, 0, 0
	for y = SK.DeckY + 200, SK.Top, 210 do
		for _, off in { V3.new(0, 0, 0), V3.new(700, 0, -300), V3.new(-900, 0, 400), V3.new(200, 0, -1600) } do
			local c = V3.new(TOP.X, y, TOP.Z) + off
			local _, list = View.airClouds(c, SK, rows, path, SK.AirCap)
			for _, cl in list do
				total += 1
				for _, sgm in path do
					if View.segDist(cl.pos, sgm.a, sgm.b) < cl.radius + SK.CloudClear + sgm.pad - 1e-6 then nearPath += 1 break end
				end
				for _, r in rows do
					if r.stage == "sky" and (cl.pos - r.pos).Magnitude < cl.radius + r.reach + (r.move and r.move.amp or 0) + SK.RingClear - 1e-6 then nearRing += 1 break end
				end
				if cl.pos.Y - cl.radius * 0.4 < SK.DeckY + SK.CloudFloor - 1e-6 then low += 1 end
			end
		end
	end
	check("F clouds: none near the course or the film's climb (" .. total .. " placed)", nearPath == 0, nearPath)
	check("F clouds: none through a ring's opening", nearRing == 0, nearRing)
	check("F clouds: none down at the deck", low == 0, low)
	check("F clouds: some are placed", total > 50, total)
	local pk, puffs = View.deckPuffs(cam, SK, SK.PuffCap)
	local puffOk = #puffs <= SK.PuffCap
	for _, pf in puffs do
		if math.abs(pf.pos.Y - SK.DeckY) > pf.size * 0.1 then puffOk = false end
	end
	check("F puffs: at most the cap, lying on the deck", puffOk and #puffs > 0, #puffs)
	-- a mover with no Skydive.ringCF: the client's own guess moves it by its amplitude at most
	local mover
	for _, r in rows do
		if r.move and not r.move.circle then mover = r break end
	end
	local far = 0
	for t = 0, 10, 0.1 do
		far = math.max(far, (View.ringCF(mover, t, F).Position - mover.pos).Magnitude)
	end
	check("F mover (the client's guess): slides by its amplitude", math.abs(far - mover.move.amp) < 1, far)
	local F2 = fakeSky(course)
	F2.ringCF = function(r, t) return r.cf + V3.new(0, 0, t) end
	check("F mover: Skydive.ringCF is used when there is one", (View.ringCF(mover, 7, F2).Position - mover.pos - V3.new(0, 0, 7)).Magnitude < 1e-9)
	-- an old-shape list (SKYDIVE 3's): every ring a map ring, none drawn by the client
	local old = { { pos = V3.new(0, 2600, 0), cf = CF.new(0, 2600, 0), radius = 32, stack = 1 } }
	local orows = View.ringList({ rings = function() return old end, ringReach = function() return 34 end })
	check("F an old-shape list: a ground ring of radius 32", #orows == 1 and orows[1].stage == "ground" and orows[1].r == 32 and orows[1].reach == 34)
end

-- G -----------------------------------------------------------------------------------------------------------------
-- a diver falling from the apex to under the band on the test course (as the sky stage reads it each frame at 60 Hz):
-- how often each list is read again, the most parts in view
do
	local rows = View.ringList(fakeSky(testCourse()))
	local path = View.skyPath(rows, TOP, SK)
	local RING_PARTS, CLOUD_PARTS = 12, 1
	local deckN = SK.DeckGrid * SK.DeckGrid
	local cap = math.clamp(math.floor((SK.Budget - deckN - (SK.AirCap + SK.PuffCap) * CLOUD_PARTS) / RING_PARTS), 1, tonumber(K.Rings.DrawMax) or 10)
	note(("budget: deck %d + clouds %d + puffs %d (one part each) + rings %d x %d = %d of %d"):format(deckN, SK.AirCap, SK.PuffCap, cap, RING_PARTS, deckN + SK.AirCap + SK.PuffCap + cap * RING_PARTS, SK.Budget))
	check("G the budget leaves room for rings", cap >= 5, cap)
	local p = TOP + V3.new(0, 3, 0)
	local reads = { deck = 0, air = 0, puffs = 0, rings = 0 }
	local key = {}
	local passed = {}
	local most, frames = 0, 0
	local t = 0
	local target = 1
	while p.Y > SK.Band.bottom - 50 do
		frames += 1
		t += 1 / 60
		-- steer at the next sky ring at 150 across, 140 down (the new Fall's Track and Down)
		local nx = View.nextRing(rows, p, passed)
		local flat = V3.new(0, 0, 0)
		if nx then
			local d = V3.new(nx.pos.X - p.X, 0, nx.pos.Z - p.Z)
			if d.Magnitude > 2 then
				flat = d.Unit * math.min(150, d.Magnitude * 3)
			end
		end
		local np = p + (flat + V3.new(0, -140, 0)) / 60
		for _, r in rows do
			if not passed[r.index] and r.stage == "sky" and (np.Y - r.pos.Y) * (p.Y - r.pos.Y) <= 0 and (V3.new(np.X, r.pos.Y, np.Z) - r.pos).Magnitude <= r.reach then
				passed[r.index] = true
			end
		end
		p = np
		local cam = p + V3.new(0, 14, 9)
		local parts = 0
		if cam.Y > SK.DeckY + 1 then
			local di, dk = View.deckCell(cam.X, cam.Z, SK)
			if key.di ~= di or key.dk ~= dk then key.di, key.dk = di, dk; reads.deck += 1 end
			local pi, pk = View.puffCell(cam, SK)
			if key.pi ~= pi or key.pk ~= pk then
				key.pi, key.pk = pi, pk
				reads.puffs += 1
				local _, l = View.deckPuffs(cam, SK, SK.PuffCap)
				key.puffs = #l
			end
			parts += deckN + (key.puffs or 0) * CLOUD_PARTS
		end
		local ai, aj, ak = View.airCell(cam, SK)
		if key.ai ~= ai or key.aj ~= aj or key.ak ~= ak then
			key.ai, key.aj, key.ak = ai, aj, ak
			reads.air += 1
			local _, l = View.airClouds(cam, SK, rows, path, SK.AirCap)
			key.air = #l
		end
		parts += (key.air or 0) * CLOUD_PARTS
		local n = 0
		for _ in passed do n += 1 end
		local rk = math.floor(p.Y / 40) .. "|" .. n
		if key.rk ~= rk then
			key.rk = rk
			reads.rings += 1
			key.rings = #View.ringPlan(rows, p.Y, passed, cap, tonumber(K.Rings.DrawAhead) or 2200)
		end
		parts += (key.rings or 0) * RING_PARTS
		most = math.max(most, parts)
	end
	local n = 0
	for _ in passed do n += 1 end
	note(("the sky stage flown (test course, %d frames, %.0f s): lists read again: deck %d, puffs %d, air clouds %d, rings %d; at most %d parts in view; %d sky rings passed by the test autopilot"):format(
		frames, t, reads.deck, reads.puffs, reads.air, reads.rings, most, n))
	check("G at most Sky.Budget parts in view", most <= SK.Budget, most)
	check("G the air clouds' list is read again rarely (< 1 frame in 10)", reads.air < frames / 10, reads.air .. " / " .. frames)
	check("G the ring plan is read again rarely (< 1 frame in 8)", reads.rings < frames / 8, reads.rings .. " / " .. frames)
end

-- H -----------------------------------------------------------------------------------------------------------------
do
	local rows = View.ringList(S)
	local nSky, kinds = 0, {}
	for _, r in rows do
		if r.stage == "sky" then
			nSky += 1
			kinds[r.kind or "?"] = (kinds[r.kind or "?"] or 0) + 1
		end
	end
	local ks = {}
	for k, v in kinds do
		table.insert(ks, k .. " " .. v)
	end
	table.sort(ks)
	note(("the STAGED course (S's Skydive.rings()): %d rings, %d in the sky stage (%s); Sky block in the staged config: %s; Rings.Kinds: %s; Canopy.OpenMaxY: %s; ringCF: %s"):format(
		#rows, nSky, table.concat(ks, ", "), tostring(type(K.Sky) == "table"), tostring(type(K.Rings.Kinds) == "table"), tostring(K.Canopy.OpenMaxY), tostring(type(S.ringCF) == "function")))
	if nSky > 0 then
		local path = View.skyPath(rows, TOP, SK)
		local near = 0
		local total = 0
		for y = SK.DeckY + 200, SK.Top, 300 do
			local _, list = View.airClouds(V3.new(APEX.X, y, APEX.Z), SK, rows, path, SK.AirCap)
			for _, cl in list do
				total += 1
				for _, r in rows do
					if r.stage == "sky" and (cl.pos - r.pos).Magnitude < cl.radius + r.reach then near += 1 break end
				end
			end
		end
		check("H staged course: no cloud through a ring (" .. total .. " placed)", near == 0, near)
		local first
		for _, r in rows do
			if r.stage == "sky" and (not first or r.index < first.index) then first = r end
		end
		note(("staged course: the first sky ring %d at (%.0f, %.0f, %.0f), radius %.0f, %.0f under the apex"):format(first.index, first.pos.X, first.pos.Y, first.pos.Z, first.r, APEX.Y - first.pos.Y))
	else
		check("H staged course: none in the sky yet (S's old file): the client draws nothing, the map has them", true)
	end
end

-- I -----------------------------------------------------------------------------------------------------------------
-- S's STAGED COURSE DATA (SkydiveConfig.Rings.List, S's real numbers) through a STAND-IN Skydive.rings() of the contract's
-- shape (S's Skydive.lua is not staged yet): the frame from pos + face as SKYDIVE 3's rings() makes it, r, kind, section,
-- branch, move, stage by height. The same lists the client would draw over the whole sky stage, flown.
do
	local list = K.Rings.List or {}
	local rings = {}
	for i, row in list do
		if typeof(row.pos) == "Vector3" and row.kind ~= nil then
			local dir = if typeof(row.face) == "Vector3" then row.face.Unit else V3.new(0, -1, 0)
			local up = if math.abs(dir.Y) > 0.95 then V3.new(0, 0, -1) else V3.new(0, 1, 0)
			table.insert(rings, { index = i, cf = CF.lookAt(row.pos, row.pos + dir, up), r = row.r, kind = row.kind, section = row.section, branch = row.branch, move = row.move })
		end
	end
	if #rings == 0 then
		check("I S's course data is not staged (no SKYDIVE 4 rows): nothing to fly", true)
	else
		local F = fakeSky(rings)
		local rows = View.ringList(F)
		local nSky, sections = 0, {}
		for _, r in rows do
			if r.stage == "sky" then
				nSky += 1
				sections[r.section] = true
			end
		end
		local secs = {}
		for k in sections do table.insert(secs, k) end
		table.sort(secs)
		note(("S's course data: %d rings, %d in the sky stage (sections %s), need %s"):format(#rows, nSky, table.concat(secs, ""), tostring(K.Mission.Need)))
		check("I S's course: the sky stage is sections A .. G", table.concat(secs, "") == "ABCDEFG", table.concat(secs, ""))
		local path = View.skyPath(rows, APEX, SK)
		-- the fork in S's data leads to both lines
		local shared, e1, h1
		for _, r in rows do
			if r.section == "F" and r.branch == nil then shared = r end
			if r.branch == "easy" and not e1 then e1 = r end
			if r.branch == "hard" and not h1 then h1 = r end
		end
		local toE, toH = false, false
		for _, sgm in path do
			if shared and (sgm.a - shared.pos).Magnitude < 1e-6 then
				if e1 and (sgm.b - e1.pos).Magnitude < 1e-6 then toE = true end
				if h1 and (sgm.b - h1.pos).Magnitude < 1e-6 then toH = true end
			end
		end
		check("I S's course: the fork's shared ring leads to both lines", toE and toH)
		-- the sky stage flown on S's course (the autopilot of G: 150 across, 140 down, at the next ring)
		local deckN = SK.DeckGrid * SK.DeckGrid
		local cap = math.clamp(math.floor((SK.Budget - deckN - (SK.AirCap + SK.PuffCap)) / 12), 1, tonumber(K.Rings.DrawMax) or 10)
		local p = APEX + V3.new(0, 3, 0)
		local passed, key = {}, {}
		local most, frames, reads, total, nearPath, nearRing = 0, 0, 0, 0, 0, 0
		local planMost = 0
		while p.Y > SK.Band.bottom - 50 do
			frames += 1
			local nx = View.nextRing(rows, p, passed)
			local flat = V3.new(0, 0, 0)
			if nx then
				local cf = View.ringCF(nx, frames / 60, F)
				local d = V3.new(cf.Position.X - p.X, 0, cf.Position.Z - p.Z)
				if d.Magnitude > 2 then flat = d.Unit * math.min(150, d.Magnitude * 3) end
			end
			local np = p + (flat + V3.new(0, -140, 0)) / 60
			for _, r in rows do
				if not passed[r.index] and r.stage == "sky" and (np.Y - r.pos.Y) * (p.Y - r.pos.Y) <= 0 and (V3.new(np.X, r.pos.Y, np.Z) - View.ringCF(r, frames / 60, F).Position).Magnitude <= r.reach + 8 then
					passed[r.index] = true
				end
			end
			p = np
			local cam = p + V3.new(0, 14, 9)
			local ai, aj, ak = View.airCell(cam, SK)
			if key.ai ~= ai or key.aj ~= aj or key.ak ~= ak then
				key.ai, key.aj, key.ak = ai, aj, ak
				reads += 1
				local _, l = View.airClouds(cam, SK, rows, path, SK.AirCap)
				key.air = #l
				for _, cl in l do
					total += 1
					for _, sgm in path do
						if View.segDist(cl.pos, sgm.a, sgm.b) < cl.radius + SK.CloudClear + sgm.pad - 1e-6 then nearPath += 1 break end
					end
					for _, r in rows do
						if r.stage == "sky" and (cl.pos - r.pos).Magnitude < cl.radius + r.reach + (r.move and r.move.amp or 0) + SK.RingClear - 1e-6 then nearRing += 1 break end
					end
				end
			end
			local n = 0
			for _ in passed do n += 1 end
			local rk = math.floor(p.Y / 40) .. "|" .. n
			if key.rk ~= rk then
				key.rk = rk
				key.rings = #View.ringPlan(rows, p.Y, passed, cap, tonumber(K.Rings.DrawAhead) or 2200)
				planMost = math.max(planMost, key.rings)
			end
			local parts = (if cam.Y > SK.DeckY then deckN + SK.PuffCap else 0) + (key.air or 0) + (key.rings or 0) * 12
			most = math.max(most, parts)
		end
		local n = 0
		for _ in passed do n += 1 end
		note(("S's course flown by the test autopilot (%d frames): %d sky rings passed; air-cloud lists read %d times (%d clouds placed in all); the most rings drawn at once %d (cap %d); at most %d parts in view (12 a ring, 1 a cloud)"):format(
			frames, n, reads, total, planMost, cap, most))
		check("I S's course: no cloud near the course or the film's climb", nearPath == 0, nearPath)
		check("I S's course: no cloud through a ring", nearRing == 0, nearRing)
		check("I S's course: at most Sky.Budget parts in view", most <= SK.Budget, most)
		check("I S's course: clouds are placed", total > 20, total)
	end
end

-- K  RING RUN 2026-11-27: builder C's files, compiled and read ---------------------------------------------------------
do
	local MINE = {
		"Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua", "Client/Controllers/SkydiveIntroController.lua",
		"Client/Controllers/AdminAbuseController.lua", "Client/UI/AdminEventBar.lua", "Client/UI/AdminRunResults.lua",
		"Client/UI/AdminAbusePanel.lua", "Client/UI/SkydiveHud.lua",
	}
	local srcs = {}
	for _, rel in MINE do
		local ok, err = H.compiles(ST .. rel)
		check("K compiles " .. rel, ok, err)
		local src = H.read(ST .. rel)
		srcs[rel] = src
		check("K --!strict kept " .. rel, string.sub(src, 1, 9) == "--!strict")
		check("K the hunks are marked RING RUN 2026-11-27 (or V5 2026-11-28) in " .. rel, string.find(src, "RING RUN 2026-11-27", 1, true) ~= nil or string.find(src, "V5 2026-11-28", 1, true) ~= nil)
		check("K no emoji literal in " .. rel, not string.find(src, "[\240-\244]"))
		local c = code(src)
		check("K no ReplicationFocus in " .. rel, string.find(c, "ReplicationFocus", 1, true) == nil)
		for _, w in { '"SOON"', "COMING SOON", '"TODO' } do -- (PlaceholderText is a TextBox property, not a placeholder shown)
			check("K no placeholder text (" .. w .. ") in " .. rel, string.find(string.upper(c), w, 1, true) == nil)
		end
		if rel ~= "Client/Controllers/SkydiveIntroController.lua" then
			-- the player's camera is never turned outside the film
			check("K no camera written in " .. rel, string.find(c, "CameraType", 1, true) == nil and string.find(c, "CurrentCamera.CFrame =", 1, true) == nil
				and string.find(c, "cam.CFrame =", 1, true) == nil)
		end
	end
	local film = code(srcs["Client/Controllers/SkydiveIntroController.lua"])
	check("K (V5) the film: the call card is gone with E1 / E3 (F17)", string.find(film, "s.call.gui", 1, true) == nil and string.find(film, "callCard", 1, true) == nil)
	check("K the film: the convoy is built in the film's folder (gone with it)", string.find(film, "buildConvoy, s, folder", 1, true) ~= nil)
	check("K the film: the streaming wait is capped by EventLoad from the intro", string.find(film, "local deadline = s.got + eventLoad()", 1, true) ~= nil)
	check("K the film: the fallback chain (the run cut, the hold alone)", string.find(film, 's.plan = Intro.plan("run", ctx)', 1, true) ~= nil and string.find(film, "s.startAt = s.plan.length", 1, true) ~= nil)
	check("K the film: an event intro's hold waits for the server's dive", string.find(film, "local function eventHold", 1, true) ~= nil and select(2, string.gsub(film, "eventHold%(s%)", "")) >= 2)
	check("K the film: the black's cap for an event intro covers the wait", string.find(film, "s.buildMax = eventLoad() + 2 + T.PreloadMax", 1, true) ~= nil and string.find(film, "(s.buildMax or T.BuildMax)", 1, true) ~= nil)
	check("K the film: skip still only as the server says (s.skip = data.skip == true)", string.find(film, "skip = data.skip == true", 1, true) ~= nil)
	check("K the film: DIVE AGAIN's start from the server's intro", string.find(film, 'typeof(data.start) == "CFrame"', 1, true) ~= nil)
	local ctl = code(srcs["Client/Controllers/AdminAbuseController.lua"])
	check("K the controller: MONEY RUN's EventReady word first, as before", string.find(ctl, "local word = if announced then free else", 1, true) ~= nil)
	check("K the controller: the bar from SkyConfig.barSpec, the HUD untouched (no AdminRunHud in stepSky)", string.find(ctl, "pcall(K.barSpec)", 1, true) ~= nil and (function()
		local a = string.find(ctl, "local function stepSky", 1, true)
		local b = a and string.find(ctl, "\nend\n", a, true)
		local body = if a and b then string.sub(ctl, a, b) else "AdminRunHud"
		return string.find(body, "AdminRunHud", 1, true) == nil and string.find(body, "night(", 1, true) == nil and string.find(body, "RunMusic", 1, true) == nil
	end)())
	check("K the controller: skyPaid / skyOver heard", string.find(ctl, 'kind == "skyPaid"', 1, true) ~= nil and string.find(ctl, 'kind == "skyOver"', 1, true) ~= nil)
	local bar = code(srcs["Client/UI/AdminEventBar.lua"])
	check("K the bar: Bar.show(spec?) and the MONEY RUN's own spec", string.find(bar, "function Bar.show(sp: any?)", 1, true) ~= nil and string.find(bar, "local function moneySpec()", 1, true) ~= nil)
	local hud = code(srcs["Client/UI/SkydiveHud.lua"])
	check("K the HUD: DIVE AGAIN sends Skydive again", string.find(hud, 'pcall(netMod.send, "Skydive", "again")', 1, true) ~= nil)
	check("K the HUD: its keys U and L3, bound only while it shows", string.find(hud, "AGAIN_KEY, AGAIN_PAD = Enum.KeyCode.U, Enum.KeyCode.ButtonL3", 1, true) ~= nil and string.find(hud, "bindAgain(want and kind ~= \"Touch\")", 1, true) ~= nil)
	local panel = code(srcs["Client/UI/AdminAbusePanel.lua"])
	check("K the panel: the skyFilm key lights only its own row", string.find(panel, '(key == "skyFilm" and skyFilmUp())', 1, true) ~= nil)
end

for _, f in fails do
	print("FAIL " .. f)
end
for _, n in notes do
	print("NOTE " .. n)
end
local secs = {}
for k, v in tally do
	table.insert(secs, k .. " " .. v)
end
table.sort(secs)
print(("v5_d_a2c_check (a2_c_check carried): %d passed, %d failed (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
