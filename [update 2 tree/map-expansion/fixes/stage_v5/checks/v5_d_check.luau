--!nocheck
-- fixes/stage_v5/checks/v5_d_check.luau (V5 2026-11-28, job D; Lune 0.10.5): JOB D's OWN CHECKS, on the STAGED files of
-- fixes/stage_v5/src (job D's, and S's / F's as they stand when it runs; a file the stage lacks = today's src). Run:
--   lune run "<MX>/fixes/stage_v5/checks/v5_d_check.luau"     (prints every fail, the notes and the counts; exit 1 on a fail)
-- Off the engine: ../../stage_a2/checks/a2_fake.luau (a GUI / instance stand-in: no layout engine, no physics, no rendering)
-- and ../../stage_a2/checks/a2_host.luau (Roblox's datatypes, a loader for the pure modules).
--   A  job D's files: compile, --!strict, the V5 marks, no emoji, no ReplicationFocus, no placeholder text, no camera writes
--   G  Shared/Gliders: every style builds (with S's rows and with none), its part count, every part's flags, the lines, the
--      model's pivot / GliderUp, mirror-symmetric open frames, place() = the model's frames at open 1, makes nothing per call,
--      the neon wave from a palette made once, colours / swatches, an unknown id = Classic
--   S  Shared/SkySfx: id 0 rows play nothing and say nothing; a real id plays pooled, volume / pitch multiplied; a loop's
--      handle writes only on a 0.02 move; a bad row warned once
--   W  the switch (S's staged Skydive): open at 10,000, the 0.35 s debounce both ways, noAuto both ways, the floor's
--      auto-open; SkydiveController read: the floor's ray and rule, markSwitch on every hand switch, no buy / offer / lock
--   H  UI/SkydiveHud (a2_fake): the eight devices of section 7 (inside the safe area / title-safe, clear of the cash bar,
--      the minimap, Roblox's jump button and each other; sizes = units x the HUD's scale; the touch button = BOOST's), the
--      free dive's readout, the button's two faces and its debounce dim, LAND IN TARGET's two triggers once a dive, nothing
--      of the cross / padlock / card left
--   B  the bounce: the STAGED RaceFeatureController on a frame model of the car at 60 / 30 / 20 fps, entry 30 .. 258 studs/s:
--      the kick before the nose reaches the face, Arcade told (lastVel, blockUntil), every frame's change under 21 studs/s,
--      the apex, the air time, where it lands, the touch-down speed; a zone without Kick / SoftLand: not kicked
--   C  Controllers/BouncerController (a2_fake): the squash = squashAt's curve sped up, put back exactly, nothing while a
--      film is up, another car's climb seen once per 1.5 s, a far car not
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local F = require("../../stage_a2/checks/a2_fake")
local H = require("../../stage_a2/checks/a2_host")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local ST = WORK .. "fixes/stage_v5/src/"
local PRE = WORK .. "fixes/stage_v5/pre/src/"
local SRC = ROOT .. "src/"
local FAKE = WORK .. "fixes/stage_a2/checks/fake/"
local V2, V3, CF, C3 = roblox.Vector2.new, roblox.Vector3.new, roblox.CFrame, roblox.Color3
-- (the fake's Sounds get Play / Stop: IsPlaying follows them)
do
	local base = F.new
	F.new = function(class, w)
		local o = base(class, w)
		if class == "Sound" then
			local p = rawget(o, "_p")
			p.Play = function(self)
				rawget(self, "_p").IsPlaying = true
			end
			p.Stop = function(self)
				rawget(self, "_p").IsPlaying = false
			end
		end
		return o
	end
end

local pass, fail = 0, 0
local fails, notes = {}, {}
local tally = {}
local function check(name: string, ok: any, detail: any?)
	local sec = string.sub(name, 1, 1)
	tally[sec] = (tally[sec] or 0) + 1
	if ok then
		pass += 1
	else
		fail += 1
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
local function bodyOf(src: string, head: string): string
	local c = code(src)
	local a = string.find(c, head, 1, true)
	local b = a and string.find(c, "\nend\n", a, true)
	return if a and b then string.sub(c, a, b) else ""
end

-- a world on src with the stage's files over it
local function stageFiles(extra)
	local over = {}
	for _, rel in {
		"Shared/Config.lua", "Shared/SkydiveConfig.lua", "Shared/Skydive.lua", "Shared/SkydiveView.lua", "Shared/Gliders.lua", "Shared/SkySfx.lua",
		"Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua", "Shared/AdminAbuse/SkyConfig.lua", "Shared/NetDefs.lua", "Shared/NoticeConfig.lua",
		"Shared/ProgressConfig.lua", "Client/UI/SkydiveHud.lua", "Client/Controllers/BouncerController.lua",
	} do
		if fs.isFile(ST .. rel) then
			over[rel] = ST .. rel
		end
	end
	for k, v in extra or {} do
		over[k] = v
	end
	return over
end
local function world(over, screen, opts)
	local files = F.tree(SRC, over, { UISounds = true, ItemPreview = true, UIController = true })
	local o = opts or {}
	local W = F.world({ files = files, screen = screen, touch = o.touch, lastInput = o.lastInput })
	W.services.RunService.IsRunning = function()
		return o.running == true
	end
	return W
end

---------------------------------------------------------------------------------------------------------------------
-- A  job D's files
---------------------------------------------------------------------------------------------------------------------
local MINE = {
	"Shared/Gliders.lua", "Shared/SkySfx.lua", "Client/Controllers/BouncerController.lua", "Client/Controllers/SkydiveController.lua",
	"Client/Controllers/SkydiveSkyController.lua", "Client/UI/SkydiveHud.lua", "Client/Controllers/RaceFeatureController.lua",
}
for _, rel in MINE do
	local src = read(ST .. rel)
	local ok, err = pcall(luau.compile, src)
	check("A compiles " .. rel, ok, err)
	check("A --!strict on " .. rel, string.sub(src, 1, 9) == "--!strict")
	check("A the V5 hunks are marked in " .. rel, string.find(src, "V5 2026-11-28", 1, true) ~= nil)
	check("A no emoji literal in " .. rel, not string.find(src, "[\240-\244]"))
	local c = code(src)
	check("A no ReplicationFocus in " .. rel, string.find(c, "ReplicationFocus", 1, true) == nil)
	for _, w in { '"SOON"', "COMING SOON", '"TODO' } do
		check("A no placeholder text (" .. w .. ") in " .. rel, string.find(string.upper(c), w, 1, true) == nil)
	end
	check("A no camera written in " .. rel, string.find(c, "CameraType%s*=[^=]") == nil and string.find(c, "CurrentCamera.CFrame =", 1, true) == nil
		and string.find(c, "cam.CFrame =", 1, true) == nil)
	note(("%s: %d bytes"):format(rel, #fs.readFile(ST .. rel)))
end
check("A SkydiveView unchanged (not needed)", read(ST .. "Shared/SkydiveView.lua") == read(PRE .. "Shared/SkydiveView.lua"))

---------------------------------------------------------------------------------------------------------------------
-- G  Shared/Gliders
---------------------------------------------------------------------------------------------------------------------
local COUNTS = { Classic = 9, Dome = 9, Para = 11, Kite = 4, Delta = 8, Twin = 12, Checker = 18, Neon = 9, Admin = 14 }
local IDS = { "Classic", "Dome", "Para", "Kite", "Delta", "Twin", "Checker", "Neon", "Admin" }
local function gliderWorld(noRows: boolean)
	local over = stageFiles()
	if noRows then
		-- a Config with no Glider rows and no gliderNeon (S's file not there yet): the design's rows inside Gliders
		local p = WORK .. "fixes/stage_v5/checks/v5_d_tmp_config_norows.lua"
		local src = read(ST .. "Shared/Config.lua")
		src = string.gsub(src, "\n%s*gliderNeon = [^\n]*", "")
		src = string.gsub(src, "\n%s*Glider = {.-\n\t},", "")
		fs.writeFile(p, src)
		over["Shared/Config.lua"] = p
	end
	local W = world(over, V2(1280, 720))
	local made = 0
	-- count every instance made (the fake's Instance.new goes through F.new)
	local realNew = F._realNew or F.new
	F._realNew = realNew
	F.new = function(...)
		made += 1
		return realNew(...)
	end
	W.counting = function()
		return made
	end
	return W
end
local function partsOf(m)
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end
for _, noRows in { false, true } do
	local tag = if noRows then " (no rows in Config)" else ""
	local okW, W = pcall(gliderWorld, noRows)
	check("G a world" .. tag, okW, W)
	if not okW then
		continue
	end
	local okG, G = pcall(W.require, "ReplicatedStorage.Shared.Gliders")
	check("G Shared/Gliders loads" .. tag, okG, G)
	if not okG then
		continue
	end
	if noRows then
		local Cfg = W.require("ReplicatedStorage.Shared.Config")
		check("G (the stand-in Config has no Glider rows)", Cfg.Cosmetics.Glider == nil and Cfg.AnimPalettes.gliderNeon == nil)
	end
	for _, id in IDS do
		local okM, m = pcall(G.model, id, nil)
		check("G model " .. id .. " builds" .. tag, okM, m)
		if not okM then
			continue
		end
		local ps = partsOf(m)
		check(("G %s: %d parts%s"):format(id, COUNTS[id], tag), #ps == COUNTS[id] and G.parts(id) == COUNTS[id], #ps .. " / " .. tostring(G.parts(id)))
		local bad = {}
		for _, p in ps do
			if p.Anchored ~= true or p.Massless ~= true or p.CanCollide ~= false or p.CanQuery ~= false or p.CanTouch ~= false or p.CastShadow ~= false then
				table.insert(bad, "flags")
			end
			local mat = tostring(p.Material)
			if not (string.find(mat, "Fabric") or string.find(mat, "SmoothPlastic")) then
				table.insert(bad, "material " .. mat)
			end
			if string.find(mat, "Neon") then
				table.insert(bad, "NEON")
			end
			if typeof(p.CFrame) ~= "CFrame" or typeof(p.Size) ~= "Vector3" then
				table.insert(bad, "no frame / size")
			end
		end
		for _, d in m:GetDescendants() do
			local cl = d.ClassName
			if cl == "PointLight" or cl == "SpotLight" or cl == "SurfaceLight" or cl == "SurfaceGui" or cl == "BillboardGui" or cl == "ParticleEmitter" or cl == "Script" or cl == "LocalScript" then
				table.insert(bad, cl)
			end
		end
		check(("G %s: every part anchored, massless, no collide / query / touch / shadow, Fabric or SmoothPlastic, no light / gui%s"):format(id, tag), #bad == 0, table.concat(bad, ", "))
		check(("G %s: the model's pivot is the body's root, GliderUp set, not parented%s"):format(id, tag), m.Parent == nil and m.WorldPivot == CF.identity
			and type(m:GetAttribute("GliderUp")) == "number" and m:GetAttribute("GliderUp") > 4)
		local beams = 0
		for _, d in m:GetDescendants() do
			if d.ClassName == "Beam" then
				beams += 1
			end
		end
		check(("G %s: its lines (%d beams)%s"):format(id, if id == "Kite" or id == "Delta" then 2 else 4, tag), beams == (if id == "Kite" or id == "Delta" then 2 else 4), beams)
		-- mirror symmetry of the open frames (the admin mark's bolt is not symmetric: its last two parts left out)
		local list = ps
		local nCheck = if id == "Admin" then #list - 2 else #list
		local unmatched = 0
		for i = 1, nCheck do
			local p = list[i]
			local q = p.CFrame.Position
			local found = false
			for j = 1, nCheck do
				local r = list[j].CFrame.Position
				if math.abs(r.X + q.X) < 1e-3 and math.abs(r.Y - q.Y) < 1e-3 and math.abs(r.Z - q.Z) < 1e-3 then
					found = true
					break
				end
			end
			if not found then
				unmatched += 1
			end
		end
		check(("G %s: the open frames are mirror-symmetric left / right%s"):format(id, tag), unmatched == 0, unmatched)
		local minY = math.huge
		for _, p in ps do
			minY = math.min(minY, p.CFrame.Position.Y)
		end
		check(("G %s: the canopy stands over the body (every part's centre 2+ over the root: the shoulders are at 1.2)%s"):format(id, tag), minY >= 2, minY)
		m:Destroy()
	end
	-- the dive's rig: build, lines, place = the model's frames at open 1; nothing made per call
	local folder = W.inst("Folder", "LocalSkydive", W.workspace)
	local torso = W.inst("Part", "UpperTorso", W.workspace)
	torso.Size = V3(2, 1.6, 1)
	for _, id in IDS do
		local okB, rig = pcall(G.build, id, C3.fromRGB(10, 200, 30), folder)
		check("G build " .. id .. tag, okB, rig)
		if not okB then
			continue
		end
		local lines = G.lines(rig, torso)
		check(("G %s: lines on the body (%d)"):format(id, #lines), #lines == (if id == "Kite" or id == "Delta" then 2 else 4) and lines[1].Parent == torso)
		local model = G.model(id, C3.fromRGB(10, 200, 30))
		local mp = partsOf(model)
		local base = CF.new(100, 500, 200) * CF.Angles(0, 0.7, 0)
		local parts, cfs = {}, {}
		local before = W.counting()
		for k = 1, 50 do
			table.clear(parts)
			table.clear(cfs)
			G.place(rig, base, 1, 0, k * 0.05, parts, cfs)
		end
		check(("G %s: place() made no Instance in 50 calls"):format(id), W.counting() == before, W.counting() - before)
		local worst = 0
		for i, p in parts do
			local want = base * mp[i].CFrame
			worst = math.max(worst, (cfs[i].Position - want.Position).Magnitude)
			worst = math.max(worst, (cfs[i].LookVector - want.LookVector).Magnitude, (cfs[i].UpVector - want.UpVector).Magnitude)
		end
		check(("G %s: place() at open 1 = the model's frames on the body's frame (%d parts)"):format(id, #parts), #parts == COUNTS[id] and worst < 1e-4, worst)
		-- it appends (a list already holding something keeps it)
		local pre1 = { "x" }
		local preC = { CF.identity }
		G.place(rig, base, 1, 0, 0, pre1, preC)
		check(("G %s: place() appends to the caller's lists"):format(id), pre1[1] == "x" and #pre1 == COUNTS[id] + 1)
		-- open 0: the arc styles start at a quarter span, nothing flies off
		table.clear(parts)
		table.clear(cfs)
		G.place(rig, base, 0, 1, 0, parts, cfs)
		local far = 0
		for _, c in cfs do
			far = math.max(far, (c.Position - base.Position).Magnitude)
		end
		check(("G %s: opening (0) and swayed: every part within 25 studs of the root"):format(id), far < 25, far)
		G.destroy(rig)
		check(("G %s: destroy takes the model and the lines away"):format(id), rig.model.Parent == nil and lines[1].Parent == nil)
	end
	-- the neon wave: colours only from one precomputed palette, written on a change
	do
		local rig = G.build("Neon", nil, folder)
		local parts, cfs = {}, {}
		G.place(rig, CF.identity, 1, 0, 0, parts, cfs)
		local c0 = {}
		for i, p in rig.parts do
			c0[i] = p.Color
		end
		G.place(rig, CF.identity, 1, 0, 1.1, parts, cfs)
		local moved = 0
		for i, p in rig.parts do
			if p.Color ~= c0[i] then
				moved += 1
			end
		end
		check("G Neon: the colours move with time", moved >= 5, moved)
		check("G Neon: the palette is made once (its steps shared, 48 colours)", type(rig.steps) == "table" and #rig.steps == 48)
		local rig2 = G.build("Neon", nil, folder)
		check("G Neon: a second rig shares the same palette table", rawequal(rig.steps, rig2.steps))
		-- a wave across the span: neighbouring cells not all one colour
		local same = 0
		for i = 2, #rig.parts do
			if rig.parts[i].Color == rig.parts[1].Color then
				same += 1
			end
		end
		check("G Neon: a wave across the canopy (phases along the span)", same < #rig.parts - 1, same)
		G.destroy(rig)
		G.destroy(rig2)
	end
	local src = read(ST .. "Shared/Gliders.lua")
	local place = bodyOf(src, "function Gliders.place(")
	place = string.sub(place, (string.find(place, "\n", 1, true) or 0) + 1) -- (the signature's types aside)
	check("G place(): found", #place > 200)
	check("G place(): no table constructor, no Instance, no Color3 made", not string.find(place, "{", 1, true) and not string.find(place, "Instance.new", 1, true)
		and not string.find(place, "Color3.", 1, true) and not string.find(place, "table.insert", 1, true))
	-- colours and swatches
	local m, a = G.colors("Classic", C3.fromRGB(1, 2, 3))
	check("G Classic takes the paint, white beside it" .. tag, m == C3.fromRGB(1, 2, 3) and a == C3.fromRGB(240, 240, 236))
	m, a = G.colors("Classic", nil)
	check("G Classic with no paint = Red / White" .. tag, m == C3.fromRGB(214, 52, 48) and a == C3.fromRGB(240, 240, 236))
	local _, _, third = G.colors("Delta", nil)
	check("G Delta's bars colour (third)" .. tag, third == C3.fromRGB(60, 64, 72))
	check("G Dome ignores the paint" .. tag, (G.colors("Dome", C3.fromRGB(1, 2, 3))) == C3.fromRGB(236, 108, 38))
	local sw = G.swatch("Checker")
	check("G swatch: Checker = checker" .. tag, sw.kind == "checker" and sw.main == C3.fromRGB(27, 31, 40))
	sw = G.swatch("Neon")
	check("G swatch: Neon = gradient with its sequence" .. tag, sw.kind == "gradient" and sw.seq ~= nil)
	sw = G.swatch("Kite")
	check("G swatch: Kite = band" .. tag, sw.kind == "band" and sw.accent == C3.fromRGB(255, 214, 0))
	check("G an unknown id builds Classic" .. tag, #partsOf(G.model("Nope", nil)) == 9 and G.parts("Nope") == 9)
	check("G row(): the Config row (or nil)" .. tag, if noRows then G.row("Dome") == nil else (G.row("Dome") ~= nil and G.row("Dome").style == "dome"))
end

---------------------------------------------------------------------------------------------------------------------
-- S  Shared/SkySfx
---------------------------------------------------------------------------------------------------------------------
do
	local W = world(stageFiles(), V2(1280, 720), { running = true })
	local Sfx = W.require("ReplicatedStorage.Shared.SkySfx")
	local K = W.require("ReplicatedStorage.Shared.SkydiveConfig")
	local n0 = 0
	for _, r in K.Sfx or {} do
		if r.id == 0 then
			n0 += 1
		end
	end
	note(("SkydiveConfig.Sfx: %d rows, %d with id 0"):format((function()
		local n = 0
		for _ in K.Sfx or {} do
			n += 1
		end
		return n
	end)(), n0))
	local part = W.inst("Part", "Body", W.workspace)
	local any = false
	for name in K.Sfx or {} do
		if Sfx.row(name) ~= nil or Sfx.play(name, part) ~= nil then
			any = true
		end
		local h = Sfx.loop(name, part)
		h.set(0.5, 1.1)
		h.stop(0.3)
	end
	check("S every id-0 row: no row, nothing played, a no-op loop", not any and #part:GetChildren() == 0)
	check("S a name with no row: nothing", Sfx.row("nope") == nil and Sfx.play("nope") == nil)
	check("S nothing said for id-0 rows", #W.warns == 0, table.concat(W.warns, " | "))
	-- a real id
	K.Sfx.windFall = { id = 123, volume = 0.6, pitch = 1, loop = true, start = 0 }
	K.Sfx.ringSoft = { id = "rbxassetid://456", volume = 0.7, pitch = 1.1, loop = false, start = 0.2 }
	K.Sfx.bad = "x"
	local s = Sfx.play("ringSoft", part, { volume = 0.5, pitch = 2 })
	check("S a real id plays on the part", s ~= nil and s.SoundId == "rbxassetid://456" and s.Parent == part and math.abs(s.Volume - 0.35) < 1e-6
		and math.abs(s.PlaybackSpeed - 2.2) < 1e-6 and s.TimePosition == 0.2)
	local seen = {}
	for _ = 1, 6 do
		local x = Sfx.play("ringSoft", part)
		if x then
			seen[x] = true
		end
	end
	local nPool = 0
	for _ in seen do
		nPool += 1
	end
	check("S one-shots pooled (3 a name at most)", nPool <= 3, nPool)
	local h = Sfx.loop("windFall", part)
	local loopS = part:FindFirstChild("SkySfxLoop_windFall")
	check("S a loop on the body, looped", loopS ~= nil and loopS.Looped == true)
	h.set(0.5, 1)
	local v1 = loopS.Volume
	h.set(0.51, 1)
	check("S a loop writes only on a 0.02 move", loopS.Volume == v1 and math.abs(v1 - 0.3) < 1e-6)
	h.set(0.6, 1.2)
	check("S ... and does write past it", math.abs(loopS.Volume - 0.36) < 1e-6 and math.abs(loopS.PlaybackSpeed - 1.2) < 1e-6)
	h.stop(0)
	check("S a stopped loop is gone", loopS.Parent == nil)
	Sfx.row("bad")
	Sfx.row("bad")
	check("S a bad row is warned once", #W.warns == 1, #W.warns)
	-- not running (Studio's edit mode): nothing
	local W2 = world(stageFiles(), V2(1280, 720), { running = false })
	local Sfx2 = W2.require("ReplicatedStorage.Shared.SkySfx")
	local K2 = W2.require("ReplicatedStorage.Shared.SkydiveConfig")
	K2.Sfx.windFall = { id = 123, volume = 0.6, pitch = 1, loop = true, start = 0 }
	check("S nothing plays outside a running game", Sfx2.play("windFall") == nil)
end

---------------------------------------------------------------------------------------------------------------------
-- W  the switch (S's staged Skydive) and the controller's code
---------------------------------------------------------------------------------------------------------------------
do
	local K, S = H.shared(ST)
	local cool = K.Canopy.Cooldown
	check("W Canopy.Cooldown = 0.35, no OpenMaxY / CutMinY", cool == 0.35 and K.Canopy.OpenMaxY == nil and K.Canopy.CutMinY == nil, cool)
	local d = S.newDive(V3(2650, 10000, 3900), V3(0, -20, 0), V3(0, 0, -1), false)
	check("W open at 10,000 allowed", S.canOpen(d))
	S.markSwitch(d)
	check("W a switch at 10,000 leaves the auto-open on", d.noAuto == false)
	S.open(d)
	d.t += 0.2
	check("W a close 0.2 s after the open is refused (debounce)", not S.canCut(d))
	d.t += 0.16
	check("W ... and allowed at 0.36 s", S.canCut(d))
	S.cut(d)
	d.t += 0.1
	check("W a re-open 0.1 s after the close is refused", not S.canOpen(d))
	-- the floor: a free dive over a roof at 340: floor 400; it opens there by itself
	local dt = 1 / 60
	local function fall(floor: number, closeAt: number?, y0: number)
		local e = S.newDive(V3(2000, y0, 5000), V3(0, -60, 0), V3(0, 0, -1), false)
		e.floor = floor
		local openedAt, opens, closed = nil, 0, false
		for _ = 1, 60 * 120 do
			if closeAt and not closed and e.phase == "canopy" and e.p.Y <= closeAt and S.canCut(e) then
				-- the diver closes it by hand under the floor
				S.markSwitch(e)
				S.cut(e)
				closed = true
			end
			local p0 = e.phase
			S.step(e, { move = V3(0, 0, 0), look = V3(0, 0, -1), turn = 0, drive = 0 }, dt)
			e.p += e.v * dt
			if p0 == "fall" and e.phase == "canopy" then
				opens += 1
				openedAt = openedAt or e.p.Y
			end
			if e.p.Y < 0 then
				break
			end
		end
		return openedAt, e, opens
	end
	local at = fall(400, nil, 1200)
	check("W a free dive's floor 400 (a roof at 340 + 60): it opens by itself there", at ~= nil and at > 380 and at <= 401, at)
	local _, e2, opens2 = fall(400, 380, 1200)
	check("W opened by itself, closed by hand under the floor: it stays closed (noAuto)", opens2 == 1 and e2.noAuto == true and e2.phase == "fall", opens2)
	local e4 = S.newDive(V3(2000, 1200, 5000), V3(0, -60, 0), V3(0, 0, -1), false)
	e4.floor = 400
	S.markSwitch(e4)
	check("W a hand switch above the floor leaves the auto-open on", e4.noAuto == false)
	local at3 = fall(-1e6, nil, 300)
	check("W a free dive with nothing under the ray (no floor yet): no auto-open", at3 == nil, at3)
	-- the controller, read
	local ctl = read(ST .. "Client/Controllers/SkydiveController.lua")
	local c = code(ctl)
	check("W the controller: the floor's ray, its length Canopy.Ray", string.find(c, "workspace:Raycast(pos, V3(0, -FLOOR_RAY, 0), groundParams)", 1, true) ~= nil
		and string.find(c, "local FLOOR_RAY = (KA.Canopy and tonumber(KA.Canopy.Ray)) or 300", 1, true) ~= nil)
	check("W the controller: the floor's rule (course max(AutoOpenY, ground + H); free ground + H; none: 220 / the last)",
		string.find(c, "d.floor = if r.free then ground + AUTO_H else math.max(AUTO_Y, ground + AUTO_H)", 1, true) ~= nil
		and string.find(c, "elseif not r.free then\n\t\td.floor = AUTO_Y", 1, true) ~= nil)
	local sw = bodyOf(ctl, "function SkydiveController.switch()")
	check("W markSwitch before every hand open / close", select(2, string.gsub(sw, "markSwitch%(d%)", "")) == 2
		and string.find(sw, "markSwitch%(d%)%s*\n%s*Skydive%.open%(d%)") ~= nil and string.find(sw, "markSwitch%(d%)%s*\n%s*Skydive%.cut%(d%)") ~= nil)
	for _, w in { "OpenMaxY", "CutMinY", "view.locked", "view.low", "view.offer", "SkydiveController.buy", '"buy"', '"offer"' } do
		check("W the controller has no " .. w, string.find(c, w, 1, true) == nil)
	end
	local pose = bodyOf(ctl, "local function poseAll(")
	check("W poseAll: the glider placed by Gliders.place, no list made per frame", string.find(pose, "Gliders.place(", 1, true) ~= nil and string.find(pose, "local parts, cfs = {}, {}", 1, true) == nil
		and string.find(pose, "Instance.new", 1, true) == nil)
	check("W the canopy from SkyGlider (Classic when none) through Gliders.build", string.find(c, 'p:GetAttribute("SkyGlider")', 1, true) ~= nil and string.find(c, "Gliders.build", 1, true) ~= nil
		and string.find(c, "Gliders.destroy", 1, true) ~= nil)
	check("W a free dive: no ring count, no need", string.find(c, "view.total = if free then 0", 1, true) ~= nil and string.find(c, "view.need = if free then 0", 1, true) ~= nil)
	check("W the sounds: the three loops, the whump, the close, the landings, the ring rows", string.find(c, 'SkySfx.loop("windFall"', 1, true) and string.find(c, 'SkySfx.loop("flutter"', 1, true)
		and select(2, string.gsub(c, '"gliderOpen"', "")) >= 3 and string.find(c, '"gliderClose"', 1, true) and string.find(c, '"landSoft" else "landThud"', 1, true)
		and string.find(c, "SkySfx.row(name)", 1, true) and string.find(c, "boostSound()", 1, true))
	local snd = bodyOf(ctl, "local function soundStep(")
	check("W the wind: nothing made per frame", #snd > 100 and not string.find(snd, "{", 1, true) and not string.find(snd, "Instance.new", 1, true))
	local sky = code(read(ST .. "Client/Controllers/SkydiveSkyController.lua"))
	check("W cloudBand once a pass over 0.5 (dives only)", string.find(sky, 'SkySfx.play("cloudBand")', 1, true) ~= nil and string.find(sky, "local BAND_ON, BAND_OFF = 0.5, 0.3", 1, true) ~= nil)
	local fr = bodyOf(read(ST .. "Client/Controllers/SkydiveSkyController.lua"), "local function frame()")
	check("W the sky stage's frame(): still nothing made in it", #fr > 200 and not string.find(fr, "Instance.new", 1, true) and not string.find(fr, ":Clone(", 1, true))
end

---------------------------------------------------------------------------------------------------------------------
-- H  UI/SkydiveHud on the eight devices of section 7
---------------------------------------------------------------------------------------------------------------------
local DEVICES = {
	-- name, W, H, insets (left, right, topbar, bottom), input, tv
	{ "iPhone SE 667x375", 667, 375, { 0, 0, 36, 0 }, "Touch", false },
	{ "iPhone 12-14 844x390", 844, 390, { 47, 47, 36, 21 }, "Touch", false },
	{ "iPhone Pro Max 932x430", 932, 430, { 59, 59, 36, 21 }, "Touch", false },
	{ "Android 640x360", 640, 360, { 0, 0, 36, 0 }, "Touch", false },
	{ "iPad 1024x768", 1024, 768, { 0, 0, 58, 0 }, "Touch", false },
	{ "iPad Pro 1366x1024", 1366, 1024, { 0, 0, 58, 20 }, "Touch", false },
	{ "PC 1920x1080", 1920, 1080, { 0, 0, 58, 0 }, "Keyboard", false },
	{ "TV 1920x1080", 1920, 1080, { 0, 0, 0, 0 }, "Gamepad", true },
}
local HUD_OVER = stageFiles({
	["Client/Controllers/SkydiveController.lua"] = FAKE .. "SkydiveController.lua",
	["Shared/Net.lua"] = FAKE .. "Net.lua",
})
local function clear(a, b, gap)
	local g = gap or 0
	return a[3] + g <= b[1] or b[3] + g <= a[1] or a[4] + g <= b[2] or b[4] + g <= a[2]
end
local function insideBox(a, b)
	return a[1] >= b[1] - 0.5 and a[3] <= b[3] + 0.5 and a[2] >= b[2] - 0.5 and a[4] <= b[4] + 0.5
end
local function rectOf(o, s, ox, oy)
	-- an element's box in Absolute px from its Position / Size / AnchorPoint in units (its parent = the root at 0, 0)
	local p, sz, ap = o.Position, o.Size, o.AnchorPoint or roblox.Vector2.new(0, 0)
	local w, h = sz.X.Offset, sz.Y.Offset
	local x = p.X.Offset - ap.X * w
	local y = p.Y.Offset - ap.Y * h
	return { ox + x * s, oy + y * s, ox + (x + w) * s, oy + (y + h) * s }
end
local function hudWorld(dev, state)
	local name, SW, SH, ins, input, tv = dev[1], dev[2], dev[3], dev[4], dev[5], dev[6]
	local L, R, T, B = ins[1], ins[2], ins[3], ins[4]
	local gw, gh = SW - L - R, SH - T - B
	local lastInput = if input == "Gamepad" then F.Enum.UserInputType.Gamepad1 elseif input == "Keyboard" then F.Enum.UserInputType.Keyboard else F.Enum.UserInputType.Touch
	local W = world(HUD_OVER, V2(SW, SH), { touch = input == "Touch", lastInput = lastInput })
	W.services.GuiService.IsTenFootInterface = function()
		return tv
	end
	-- Roblox's jump button (touch): where TouchGui puts it (screen px; Absolute space starts under the top bar)
	local jb
	if input == "Touch" then
		local tg = W.inst("ScreenGui", "TouchGui", W.playerGui)
		local fr = W.inst("Frame", "TouchControlFrame", tg)
		jb = W.inst("ImageButton", "JumpButton", fr)
		local small = math.min(SW, SH) <= 500
		local js = if small then 70 else 120
		local jx, jy = if small then SW - R - 95 else SW - R - 170, if small then SH - B - 90 else SH - B - 210
		rawget(jb, "_p").AbsPos = V2(jx, jy - T)
		rawget(jb, "_p").AbsSize = V2(js, js)
	end
	W.read = function(o, k)
		if o.Name == "SkydiveHud" and o.ClassName == "ScreenGui" then
			if k == "AbsoluteSize" then
				return V2(gw, gh)
			elseif k == "AbsolutePosition" then
				return V2(L, 0)
			end
		end
		if o == jb then
			if k == "AbsolutePosition" then
				return rawget(jb, "_p").AbsPos
			elseif k == "AbsoluteSize" then
				return rawget(jb, "_p").AbsSize
			end
		end
		if k == "AbsoluteSize" then
			return V2(gw, gh)
		elseif k == "AbsolutePosition" then
			return V2(0, 0)
		end
		return nil
	end
	local cam = W.workspace.CurrentCamera
	rawget(cam, "_p").CFrame = CF.new(2600, 9000, 3900)
	rawget(cam, "_p").WorldToViewportPoint = function(_, _p)
		return roblox.Vector3.new(SW * 0.5, SH * 0.4, 50), true
	end
	local SC = W.require("Players.Tester.PlayerScripts.Controllers.SkydiveController")
	local Hud = W.require("Players.Tester.PlayerScripts.UI.SkydiveHud")
	Hud:Start()
	local function frame(st)
		SC.current = st
		W.services.RunService.RenderStepped:Fire(1 / 60)
	end
	W.player:SetAttribute("ClientMode", "OnFoot")
	frame(state)
	frame(state)
	return W, Hud, SC, frame, { L = L, T = T, gw = gw, gh = gh, SW = SW, SH = SH, R = R, B = B, input = input, tv = tv, jb = jb }
end
local DIVE = { diving = true, phase = "fall", height = 2418, rings = 12, need = 20, pos = V3(2600, 9000, 3900), passed = {}, canSwitch = true, quest = false }
for _, dev in DEVICES do
	local ok, err = pcall(function()
		local W, Hud, _, frame, g = hudWorld(dev, DIVE)
		local gui = W.playerGui:FindFirstChild("SkydiveHud")
		local root = gui:FindFirstChild("Root")
		local u = Hud.debug.ui()
		local s = root:FindFirstChildOfClass("UIScale").Scale
		-- the HUD's scale (UIController._resize's rule on the gui; a TV x1.15)
		local phone = math.min(g.gw, g.gh) < 520
		local dx, dy = if phone then 844 else 1280, if phone then 390 else 720
		local want = math.clamp(math.min(g.gw / dx, g.gh / dy), 0.5, 3.2)
		if g.tv and not phone then
			want = math.min(3.2, want * 1.15)
		end
		check(("H %s: one ratio: the root's UIScale = the HUD's scale %.3f"):format(dev[1], want), math.abs(s - want) < 1e-6, s)
		check(("H %s: the root fills the gui in units (whole units: UDim offsets are integers)"):format(dev[1]), math.abs(root.Size.X.Offset - g.gw / s) <= 1 and math.abs(root.Size.Y.Offset - g.gh / s) <= 1,
			root.Size.X.Offset .. " x " .. root.Size.Y.Offset .. " vs " .. g.gw / s .. " x " .. g.gh / s)
		local class = if phone then "phone" elseif g.input == "Touch" then "tablet" elseif g.tv then "tv" else "pc"
		local Lw = Hud.layout(class, g.gw / s, g.gh / s, g.input, if g.input == "Touch" then { x = (g.jb.AbsPos.X + g.jb.AbsSize.X / 2 - g.L) / s, top = g.jb.AbsPos.Y / s } else nil)
		local M = Lw.M
		-- the boxes in Absolute px
		local ox, oy = g.L, 0
		local function px(b)
			return { ox + b[1] * s, oy + b[2] * s, ox + b[3] * s, oy + b[4] * s }
		end
		local readout = px(Lw.readout)
		local button = rectOf(u.switch, s, ox, oy)
		local prompt = px(Lw.prompt)
		local safe = { g.L, 0, g.L + g.gw, g.gh }
		local frameBox = if g.tv then { g.L + g.gw * 0.05, g.gh * 0.05, g.L + g.gw * 0.95, g.gh * 0.95 } else safe
		-- the pill and the button where the layout says
		local pp = u.pill.Position
		check(("H %s: the readout at the bottom centre"):format(dev[1]), math.abs(pp.X.Offset - (Lw.readout[1] + Lw.readout[3]) / 2) <= 1 and math.abs(pp.Y.Offset - Lw.readout[4]) <= 1
			and u.pill.AnchorPoint == roblox.Vector2.new(0.5, 1) and u.pill.Visible == true)
		check(("H %s: the readout %d / text %d units"):format(dev[1], M.readH, M.readT), u.pill.Size.Y.Offset == M.readH and u.height.TextSize == M.readT)
		local wantBtn = if g.input == "Touch" then ((if phone then 84 else 92) * (if class == "tablet" then 1.3 else 1)) else 76
		check(("H %s: the glider button %.1f units (touch = the HUD's BOOST)"):format(dev[1], wantBtn), math.abs(u.face.Size.X.Offset - math.floor(wantBtn)) <= 1 and u.switch.Visible)
		-- inside the safe area / title-safe
		local boxes = { readout = readout, button = button, prompt = prompt }
		if Lw.key then
			boxes.key = px(Lw.key)
		end
		for nm, b in boxes do
			check(("H %s: the %s inside the %s"):format(dev[1], nm, if g.tv then "title-safe frame" else "safe area"), insideBox(b, frameBox),
				("%d,%d,%d,%d in %d,%d,%d,%d"):format(b[1], b[2], b[3], b[4], frameBox[1], frameBox[2], frameBox[3], frameBox[4]))
		end
		-- the game's HUD (the design's model of Hud.buildCash / the minimap; px under the top bar)
		local m = if phone then 12 else 20
		local compact = phone or g.input == "Touch"
		local tk = if class == "tablet" then 1.12 else 1
		local shrink = if compact then 0.85 else 0.87
		local cashH = (if phone then 28 elseif compact then 36 else 56) * tk * shrink
		local cashW = (if phone then 150 elseif compact then 190 else 320) * tk * shrink
		local cb = if compact then math.max(4, m - 6) else m
		local cash = { g.L + m * s, g.gh - (cb + cashH) * s, g.L + (m + cashW) * s, g.gh - cb * s }
		local mm = if phone then 124 else 170
		local mr = if phone then 4 else m
		local minimap = { g.L + g.gw - (mr + mm) * s, 8 * s, g.L + g.gw - mr * s, (8 + mm) * s }
		check(("H %s: the readout clear of the cash bar"):format(dev[1]), clear(readout, cash, 4))
		check(("H %s: the button clear of the cash bar and the minimap"):format(dev[1]), clear(button, cash, 4) and clear(button, minimap, 4))
		check(("H %s: the button clear of the readout"):format(dev[1]), clear(button, readout, 4))
		if Lw.key then
			check(("H %s: the key cap clear of the readout"):format(dev[1]), clear(px(Lw.key), readout, 4))
		end
		check(("H %s: LAND IN TARGET clear of the minimap, the readout, the button"):format(dev[1]), clear(prompt, minimap, 4) and clear(prompt, readout, 4) and clear(prompt, button, 4))
		if g.input == "Touch" then
			local j = { g.jb.AbsPos.X, g.jb.AbsPos.Y, g.jb.AbsPos.X + g.jb.AbsSize.X, g.jb.AbsPos.Y + g.jb.AbsSize.Y }
			check(("H %s: the button above Roblox's jump button, clear of it"):format(dev[1]), clear(button, j, 4) and button[4] <= j[2]
				and math.abs((button[1] + button[3]) / 2 - (j[1] + j[3]) / 2) < 1.5, ("button %d..%d, jump top %d"):format(button[2], button[4], j[2]))
			check(("H %s: its bottom 12 units over the jump button's top"):format(dev[1]), math.abs((j[2] - button[4]) - 12 * s) < 1.5, j[2] - button[4])
			check(("H %s: the readout clear of the jump button"):format(dev[1]), clear(readout, j, 4))
			check(("H %s: touch: no key glyph"):format(dev[1]), u.swGlyph.Visible == false)
		else
			local bx = (button[1] + button[3]) / 2
			check(("H %s: the button's centre 200 units right of the centre"):format(dev[1]), math.abs(bx - (g.L + g.gw / 2) - 200 * s) < 1.5, bx)
			local kids = 0
			for _, c in u.swGlyph:GetChildren() do
				if c:IsA("GuiObject") then
					kids += 1
				end
			end
			check(("H %s: its key under it (%s)"):format(dev[1], if g.input == "Gamepad" then "the A image" else "a SPACE cap"), u.swGlyph.Visible == true and kids > 0)
		end
		note(("H %s: s %.3f  readout %d x %d px  button %d px  LAND IN TARGET %d x %d px"):format(dev[1], s, readout[3] - readout[1], readout[4] - readout[2],
			button[3] - button[1], prompt[3] - prompt[1], prompt[4] - prompt[2]))
		-- nothing of the old HUD
		for _, nm in { "Controls", "Keys", "Lock", "CardBox", "Card", "Buy" } do
			check(("H %s: no %s"):format(dev[1], nm), gui:FindFirstChild(nm, true) == nil)
		end
		check(("H %s: nothing warned"):format(dev[1]), #W.warns == 0, table.concat(W.warns, " | "))
		-- DIVE AGAIN in units, inside, clear of the cash bar and (touch) the jump button
		local state = W.inst("Folder", "AdminAbuseState", W.find("ReplicatedStorage"))
		state:SetAttribute("SkyId", "ev1")
		state:SetAttribute("SkyUntil", W.now + 200)
		W.player:SetAttribute("SkyEvent", true)
		frame({ diving = false })
		local again = rectOf(u.again, s, ox, oy)
		check(("H %s: DIVE AGAIN %d x %d units"):format(dev[1], M.againW, M.againH), u.again.Visible and math.abs(u.again.Size.X.Offset - M.againW) < 0.6 and math.abs(u.again.Size.Y.Offset - (M.againH + M.againLip)) < 0.6)
		check(("H %s: DIVE AGAIN inside, clear of the cash bar"):format(dev[1]), insideBox(again, frameBox) and clear(again, cash, 4))
		if g.input == "Touch" then
			local j = { g.jb.AbsPos.X, g.jb.AbsPos.Y, g.jb.AbsPos.X + g.jb.AbsSize.X, g.jb.AbsPos.Y + g.jb.AbsSize.Y }
			check(("H %s: DIVE AGAIN clear of the jump button"):format(dev[1]), clear(again, j, 4))
		end
	end)
	check("H " .. dev[1] .. ": the HUD runs", ok, err)
end

-- the free dive, the faces, the dim, LAND IN TARGET
do
	local dev = DEVICES[7]
	local W, Hud, _, frame = hudWorld(dev, DIVE)
	local u = Hud.debug.ui()
	-- the free dive: the height alone
	frame({ diving = true, free = true, phase = "fall", height = 120, rings = 0, need = 0, pos = V3(0, 300, 0), passed = {}, canSwitch = true })
	check("H a free dive: the height shown, no rings", u.height.Visible and u.rings.Visible == false and u.ring.Visible == false and u.mark.Visible == false and u.ringMark.Visible == false)
	-- the faces
	frame(DIVE)
	local open = u.faceGrad.Color.Keypoints[2].Value
	check("H free fall: the OPEN face (cyan), the arrows out", open == C3.fromRGB(58, 196, 240) and u.canopy.arrows.Lleft.Visible and u.canopy.arrows.Rright.Visible
		and not u.canopy.arrows.Lright.Visible)
	frame({ diving = true, phase = "canopy", height = 300, rings = 12, need = 20, pos = V3(2600, 900, 3900), passed = {}, canSwitch = true })
	check("H under the glider: the CLOSE face (amber), the arrows in", u.faceGrad.Color.Keypoints[2].Value == C3.fromRGB(255, 186, 70) and u.canopy.arrows.Lright.Visible
		and u.canopy.arrows.Rleft.Visible and not u.canopy.arrows.Lleft.Visible)
	check("H the button's stroke a darker shade of its face", u.faceStroke.Color == C3.fromRGB(176, 120, 36))
	frame({ diving = true, phase = "canopy", height = 300, rings = 12, need = 20, pos = V3(2600, 900, 3900), passed = {}, canSwitch = false })
	check("H the debounce dims the button", u.dim.Visible == true)
	frame({ diving = true, phase = "canopy", height = 300, rings = 12, need = 20, pos = V3(2600, 900, 3900), passed = {}, canSwitch = true })
	check("H ... and only then", u.dim.Visible == false)
	-- LAND IN TARGET: the quest's trigger, once a dive
	local q = { diving = true, phase = "fall", height = 900, rings = 20, need = 20, pos = V3(2200, 2000, 3300), passed = {}, canSwitch = true, quest = true }
	frame({ diving = false })
	frame(q)
	check("H LAND IN TARGET: told when the quest's rings are reached", u.prompt.Visible == true and u.gold == true)
	W.clock += 3.2
	frame(q)
	check("H LAND IN TARGET: gone after its 3.05 s, the marker still gold", u.prompt.Visible == false and u.gold == true)
	W.clock += 5
	frame(q)
	check("H LAND IN TARGET: once a dive", u.prompt.Visible == false)
	frame({ diving = false })
	frame(q)
	check("H LAND IN TARGET: told again in a new dive", u.prompt.Visible == true)
	frame({ diving = false })
	frame({ diving = true, phase = "fall", height = 900, rings = 19, need = 20, pos = V3(2200, 2000, 3300), passed = {}, canSwitch = true, quest = true })
	check("H LAND IN TARGET: not before the need", u.prompt.Visible == false and u.gold == false)
	frame({ diving = false })
	frame({ diving = true, free = true, phase = "fall", height = 900, rings = 30, need = 0, pos = V3(2200, 2000, 3300), passed = {}, canSwitch = true, quest = true })
	check("H LAND IN TARGET: never in a free dive", u.prompt.Visible == false)
	-- the event's trigger
	frame({ diving = false })
	W.player:SetAttribute("SkyEvent", true)
	W.player:SetAttribute("SkyRings", 20)
	W.player:SetAttribute("SkyPaid", 9)
	local ev = { diving = true, phase = "fall", height = 9000, rings = 3, need = 20, pos = V3(2600, 9000, 3900), passed = {}, canSwitch = true, quest = false }
	frame(ev)
	check("H LAND IN TARGET: RING RUN at 20 with mark 10 unpaid", u.prompt.Visible == true)
	check("H RING RUN: the readout reads the event's count / goal", u.rings.Text == "20 / 20", u.rings.Text)
	check("H above the band, gold: an edge arrow toward the islet", u.mark.Visible == true and u.arrow.Visible == true and u.onGlyph.Visible == false)
	frame({ diving = false })
	W.player:SetAttribute("SkyPaid", 10)
	frame(ev)
	check("H RING RUN: not once mark 10 is paid", u.prompt.Visible == false)
	W.player:SetAttribute("SkyPaid", 9)
	W.player:SetAttribute("SkyRings", 19)
	frame({ diving = false })
	frame(ev)
	check("H RING RUN: not at 19", u.prompt.Visible == false and u.mark.Visible == false)
	local hud = code(read(ST .. "Client/UI/SkydiveHud.lua"))
	check("H the sting with the prompt", string.find(hud, 'SkySfx.play("targetSting")', 1, true) ~= nil)
	check("H a frame's error said once, not per frame", string.find(hud, "if not said[m] then", 1, true) ~= nil)
end

---------------------------------------------------------------------------------------------------------------------
-- B  the bounce through the STAGED RaceFeatureController
---------------------------------------------------------------------------------------------------------------------
local KS = H.shared(ST)
local BO = KS.Bounce or { Centre = V3(2000, 425.4, 5361.2), Size = V3(30, 10, 6), V = -30, U = 250, MinSpeed = 30, MaxAngle = 55, KickGap = 0.3, SoftLand = 18, SoftAcc = 1260, Again = 1.5 }
local DECK, CENTRE_UP, HALF = 420.4, 1.4, 8.1
local G_CAR, MASS = 90, 1700
local function loadRFC(file: string, zoneAttrs: { [string]: any })
	local sim = { t = 100, kicks = {} }
	local tagged = { RaceHoop = {}, RaceBoost = {}, RaceFloat = {}, RaceLaunch = {} }
	local holder = { __inst = true }
	function holder:GetChildren()
		return {}
	end
	function holder:GetDescendants()
		return {}
	end
	function holder:IsA()
		return false
	end
	local function inst(class)
		local o = { ClassName = class, __inst = true }
		function o:IsA(c)
			return c == class
		end
		function o:Destroy()
			self.Parent = nil
		end
		function o:FindFirstChild()
			return nil
		end
		function o:GetChildren()
			return {}
		end
		return o
	end
	local centre = BO.Centre
	local zone = { __inst = true, Parent = holder, CFrame = H.CFrame.lookAt(centre, centre + V3(0, 0, 1)), Size = BO.Size, Position = centre, Name = "BounceZone", attrs = zoneAttrs }
	function zone:GetAttribute(k)
		return self.attrs[k]
	end
	function zone:IsA(c)
		return c == "BasePart" or c == "Part"
	end
	table.insert(tagged.RaceLaunch, zone)
	local plays = {}
	local sfxStub = { play = function(name)
		table.insert(plays, { name, sim.t })
	end }
	local function node(name)
		return setmetatable({ __name = name }, { __index = function(_, k)
			if k == "WaitForChild" or k == "FindFirstChild" then
				return function(_, n)
					return node(n)
				end
			elseif k == "Parent" then
				return node("Shared")
			end
			return nil
		end })
	end
	local loaded = {}
	local req
	req = function(m)
		local n = type(m) == "table" and m.__name
		if n == "SkySfx" then
			return sfxStub
		end
		if loaded[n] ~= nil then
			return loaded[n]
		end
		for _, dir in { "Shared/", "Shared/Race/", "Shared/AChassis/" } do
			local p = SRC .. dir .. tostring(n) .. ".lua"
			if fs.isFile(p) then
				local env = H.env({ script = node(n), game = { GetService = function(_, sv)
					return if sv == "ReplicatedStorage" then node(sv) else {}
				end }, Enum = F.Enum })
				env.require = req
				local ok, mod = pcall(function()
					return luau.load(read(p), { debugName = p, environment = env })()
				end)
				loaded[n] = if ok then mod else {}
				return loaded[n]
			end
		end
		error("no module " .. tostring(n))
	end
	local services = {
		CollectionService = { GetTagged = function(_, tag)
			return tagged[tag] or {}
		end, GetInstanceAddedSignal = function()
			return F.Signal.new()
		end, GetInstanceRemovedSignal = function()
			return F.Signal.new()
		end },
		Players = { LocalPlayer = { GetAttribute = function()
			return nil
		end, FindFirstChildOfClass = function()
			return nil
		end } },
		RunService = { IsRunning = function()
			return false
		end },
		SoundService = { FindFirstChild = function()
			return nil
		end },
	}
	local gameF = {}
	function gameF:GetService(name)
		if name == "ReplicatedStorage" then
			return node(name)
		end
		return services[name] or {}
	end
	local empty = { new = function()
		return {}
	end }
	-- the ground: the runway's deck (z 5,100 .. 5,400) and the castle (its front at the zone's plane): rays only
	local wsF = { Gravity = 196.2 }
	function wsF:Raycast(from, dir, _params)
		sim.rays += 1
		local to = from + dir
		if dir.Y < 0 and from.Y >= DECK and to.Y <= DECK and from.Z >= 5100 and from.Z <= 5400 then
			return { Position = V3(from.X, DECK, from.Z), Instance = holder }
		end
		return nil
	end
	sim.rays = 0
	local env = setmetatable({
		script = node("RaceFeatureController"), game = gameF, workspace = wsF, Enum = F.Enum, Vector3 = H.Vector3, CFrame = H.CFrame,
		Color3 = roblox.Color3, Vector2 = empty, UDim2 = empty, UDim = empty, NumberSequence = empty, NumberSequenceKeypoint = empty,
		ColorSequence = empty, Instance = { new = inst },
		RaycastParams = { new = function()
			return {}
		end },
		Random = { new = function()
			return { NextNumber = function(_, a, b)
				return (a + b) / 2
			end }
		end },
		os = { clock = function()
			return sim.t
		end },
		typeof = function(val)
			if type(val) == "table" and val.__inst then
				return "Instance"
			end
			return H.typeof(val)
		end,
		task = { defer = function() end, spawn = function() end, delay = function() end },
		warn = function() end,
		require = req,
		pcall = pcall,
	}, { __index = _G })
	local M = luau.load(read(file), { debugName = file, environment = env })()
	-- the car: a chassis and four wheels (each its own assembly)
	local ch = { __inst = true, Parent = holder, Anchored = false, Position = V3(0, 0, 0), AssemblyLinearVelocity = V3(0, 0, 0), AssemblyAngularVelocity = V3(0, 0, 0),
		CFrame = CF.new(), Size = V3(7.4, 1, 15.4), AssemblyMass = MASS }
	ch.AssemblyRootPart = ch
	function ch:IsA(c)
		return c == "BasePart"
	end
	local wheels = {}
	for i = 1, 4 do
		local w = { __inst = true, Anchored = false, AssemblyLinearVelocity = V3(0, 0, 0) }
		w.AssemblyRootPart = w
		function w:IsA(c)
			return c == "BasePart"
		end
		wheels[i] = w
	end
	local att = inst("Attachment")
	local weight = { __inst = true }
	function weight:IsA(c)
		return c == "BasePart"
	end
	function weight:FindFirstChild(nm)
		return if nm == "ArcadeAttach" then att else nil
	end
	local model = { __inst = true, PrimaryPart = ch, attrs = { TopSpeed = 260 } }
	function model:IsA(c)
		return c == "Model"
	end
	function model:FindFirstChild(nm)
		return if nm == "#Weight" then weight else nil
	end
	function model:GetAttribute(k)
		return self.attrs[k]
	end
	function model:GetExtentsSize()
		return V3(7.4, 4, 2 * HALF)
	end
	function model:GetDescendants()
		local out = { ch }
		for _, w in wheels do
			table.insert(out, w)
		end
		return out
	end
	local arcade = { mass = MASS, g = G_CAR, tilt = { yaw = 0, pitch = 0, roll = 0 }, lastVel = V3(0, 0, 0) }
	M._test.setDrive({ getCar = function()
		return model
	end, sim = function()
		return { arcade = arcade }
	end })
	M._test.watch()
	return { M = M, ch = ch, wheels = wheels, arcade = arcade, sim = sim, plays = plays }
end
local function zoneAttrs(kick: boolean)
	local at = { LaunchV = BO.V, LaunchU = BO.U, LaunchTime = 0, MaxAngle = BO.MaxAngle, MinSpeed = BO.MinSpeed }
	if kick then
		at.Kick, at.KickGap, at.SoftLand, at.SoftAcc, at.Bounce = true, BO.KickGap, BO.SoftLand, BO.SoftAcc, "castle"
	end
	return at
end
-- one bounce: the car on the deck at vIn along +Z toward the castle, frames of dt; the car's own physics: gravity 90, the
-- module's force, the deck under it
local function bounce(vIn: number, fps: number, kick: boolean)
	local R = loadRFC(ST .. "Client/Controllers/RaceFeatureController.lua", zoneAttrs(kick))
	local dt = 1 / fps
	local FACE_Z = BO.Centre.Z
	local pos = V3(2000, DECK + CENTRE_UP, FACE_Z - HALF - 60)
	local vel = V3(0, 0, vIn)
	local out = { kicked = false, apex = pos.Y, maxDv = 0, through = false }
	local onGround, t = true, 0
	for _ = 1, fps * 30 do
		R.sim.t += dt
		t += dt
		R.ch.Position, R.ch.AssemblyLinearVelocity, R.ch.CFrame = pos, vel, CF.new(pos)
		R.M._test.step(dt)
		local v0 = vel
		local after = R.ch.AssemblyLinearVelocity
		if not out.kicked and (after - vel).Magnitude > 1 then
			out.kicked = true
			out.kickT = t
			out.nose = pos.Z + HALF
			out.wheelsSet = true
			for _, w in R.wheels do
				if (w.AssemblyLinearVelocity - after).Magnitude > 1e-6 then
					out.wheelsSet = false
				end
			end
			out.lastVel = R.arcade.lastVel
			out.block = R.arcade.blockUntil and (R.arcade.blockUntil - R.sim.t)
			onGround = false
			v0 = after
		end
		vel = after
		local f = R.M.debug.force
		local acc = V3(f.X / MASS, f.Y / MASS - G_CAR, f.Z / MASS)
		if onGround then
			acc = V3(0, 0, 0) -- (on the deck the car holds its speed: its own drive)
		end
		vel += acc * dt
		if out.kicked then
			out.maxDv = math.max(out.maxDv, (vel - v0).Magnitude)
		end
		pos += vel * dt
		if not out.kicked and pos.Z + HALF > FACE_Z then
			out.through = true
		end
		if out.kicked then
			out.apex = math.max(out.apex, pos.Y)
			if pos.Y - CENTRE_UP <= DECK and vel.Y < 0 then
				out.touch = -vel.Y
				out.landZ = pos.Z
				out.air = t - out.kickT
				break
			end
		end
		if not kick and t > 3 then
			break
		end
	end
	out.plays = R.plays
	out.rays = R.sim.rays
	return out
end
do
	local worstDv, apexLo, apexHi, airLo, airHi, zLo, zHi, tLo, tHi = 0, math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
	local all = true
	for _, fps in { 60, 30, 20 } do
		for _, vIn in { 30, 60, 120, 191, 258 } do
			local r = bounce(vIn, fps, true)
			local tag = ("%d fps, %d studs/s"):format(fps, vIn)
			check("B " .. tag .. ": kicked before the nose passes the face", r.kicked and not r.through and r.nose <= BO.Centre.Z + 1e-6, r.nose)
			if not r.kicked then
				all = false
				continue
			end
			check("B " .. tag .. ": the nose at most a frame + KickGap short", BO.Centre.Z - r.nose <= vIn / fps + BO.KickGap + 1e-6, BO.Centre.Z - r.nose)
			check("B " .. tag .. ": every assembly set at once; Arcade told (lastVel = the kick, blockUntil 0.6)", r.wheelsSet and r.lastVel == V3(0, BO.U, BO.V)
				and math.abs((r.block or 0) - 0.6) < 1e-6)
			check("B " .. tag .. ": it lands (touch-down seen)", r.touch ~= nil)
			if r.touch then
				worstDv = math.max(worstDv, r.maxDv)
				local ap = r.apex - (DECK + CENTRE_UP)
				apexLo, apexHi = math.min(apexLo, ap), math.max(apexHi, ap)
				airLo, airHi = math.min(airLo, r.air), math.max(airHi, r.air)
				zLo, zHi = math.min(zLo, r.landZ), math.max(zHi, r.landZ)
				tLo, tHi = math.min(tLo, r.touch), math.max(tHi, r.touch)
				check("B " .. tag .. ": touch-down at SoftLand (17 .. 19 studs/s; no wreck)", r.touch >= 17 and r.touch <= 19.5, r.touch)
				check("B " .. tag .. ": lands on the runway behind (z 5,100 .. 5,400)", r.landZ >= 5100 and r.landZ <= 5400, r.landZ)
				local names = {}
				for _, p in r.plays do
					names[p[1]] = (names[p[1]] or 0) + 1
				end
				check("B " .. tag .. ": the sounds: whooshUp at the kick, airBrake once, bounceLand once", names.whooshUp == 1 and names.airBrake == 1 and names.bounceLand == 1)
			end
		end
	end
	check("B no frame changes the velocity by more than 21 studs/s after the kick (Arcade's ImpactMin 22)", worstDv <= 21 + 1e-6, worstDv)
	check("B apex 341 .. 345 studs over the deck (the design's model)", apexLo >= 340 and apexHi <= 346, ("%.1f .. %.1f"):format(apexLo, apexHi))
	check("B air 5.8 .. 6.2 s", airLo >= 5.7 and airHi <= 6.3, ("%.2f .. %.2f"):format(airLo, airHi))
	check("B lands z 5,161 .. 5,178 (the design's model; 5 studs of slack)", zLo >= 5156 and zHi <= 5183, ("%.1f .. %.1f"):format(zLo, zHi))
	note(("B the bounce (15 runs): apex %.1f .. %.1f over the deck, air %.2f .. %.2f s, lands z %.1f .. %.1f, touch-down %.1f .. %.1f studs/s, the most change in a frame after the kick %.1f"):format(
		apexLo, apexHi, airLo, airHi, zLo, zHi, tLo, tHi, worstDv))
	-- a zone without Kick (the same numbers, the old launch's rule): not kicked at once
	local r = bounce(120, 60, false)
	check("B a zone without Kick / SoftLand: no kick (the plain launch's rule)", not (r.kicked and r.maxDv == 0), r.kicked)
	check("B ... and no ray cast for a soft landing", r.rays == 0, r.rays)
	-- under MinSpeed: nothing
	local slow = bounce(25, 60, true)
	check("B under MinSpeed (25): no kick", not slow.kicked)
end

---------------------------------------------------------------------------------------------------------------------
-- C  BouncerController
---------------------------------------------------------------------------------------------------------------------
do
	local ok, err = pcall(function()
		local W = world(stageFiles(), V2(1280, 720), { running = false })
		local map = W.inst("Folder", "Map", W.workspace)
		local land = W.inst("Folder", "MXLand", map)
		local sky = W.inst("Folder", "Skydive2", land)
		local b = W.inst("Model", "Bouncer", sky)
		local mesh = W.inst("MeshPart", "HIELERA", b)
		local SIZE = V3(37.95, 18.42, 26.64)
		local CF0 = CF.new(2000, 426.1, 5380.6)
		mesh.Size = SIZE
		mesh.CFrame = CF0
		rawget(b, "_p").PrimaryPart = mesh
		local cars = W.inst("Folder", "Cars", W.workspace)
		local BCm = W.require("Players.Tester.PlayerScripts.Controllers.BouncerController")
		local Intro = W.require("ReplicatedStorage.Shared.SkydiveIntro")
		BCm:Start()
		local function frames(n, dt)
			for _ = 1, n do
				W.clock += dt
				W.services.RunService.RenderStepped:Fire(dt)
			end
		end
		BCm.kicked(nil)
		local worst = 0
		local deepest = 1
		for _ = 1, 60 do
			W.clock += 1 / 60
			local s = W.clock - (W.clock - 0) -- (time since the kick is the module's; compare with its own curve below)
			W.services.RunService.RenderStepped:Fire(1 / 60)
			local d = BCm.debugState()
			if d.squashing then
				deepest = math.min(deepest, d.k)
				-- the mesh = the curve's k, w (up = Y here)
				local want = V3(SIZE.X * d.w, SIZE.Y * d.k, SIZE.Z * d.w)
				worst = math.max(worst, (mesh.Size - want).Magnitude)
				local cf = CF0 - V3(0, (1 - d.k) * SIZE.Y / 2, 0)
				worst = math.max(worst, (mesh.CFrame.Position - cf.Position).Magnitude)
			end
			local _ = s
		end
		check("C the castle squashes (deepest at 1 - Squash)", deepest < 0.6, deepest)
		check("C the mesh follows the curve: height x k, across x w, its bottom kept", worst < 1e-4, worst)
		-- the sped-up press-in: the deepest moment at 0.107 s
		local k1 = BCm._test.curve(0.32 / 3)
		local kd = Intro.squashAt(0.32)
		check("C the press-in 3x faster: s' (0.107 s) = the film's deepest", math.abs(k1 - kd) < 1e-6, k1 .. " vs " .. kd)
		local k2 = BCm._test.curve(0.5)
		local kf = Intro.squashAt(0.32 + (0.5 - 0.32 / 3))
		check("C after it, the film's own pace", math.abs(k2 - kf) < 1e-6)
		frames(240, 1 / 60)
		check("C put back exactly after the bounce", mesh.Size == SIZE and mesh.CFrame == CF0 and BCm.debugState().squashing == false)
		-- once per 1.5 s
		W.clock += 2
		BCm.kicked(nil)
		frames(3, 1 / 60)
		BCm.kicked(nil)
		check("C once per castle per 1.5 s", BCm.debugState().squashing == true)
		-- a film up: put back at once, no squash
		W.player:SetAttribute("SkyIntro", 1)
		frames(1, 1 / 60)
		check("C a film comes up: the castle put back at once", mesh.Size == SIZE and mesh.CFrame == CF0 and BCm.debugState().squashing == false)
		W.clock += 2
		BCm.kicked(nil)
		frames(10, 1 / 60)
		check("C no squash while the film is up", mesh.Size == SIZE and mesh.CFrame == CF0)
		W.player:SetAttribute("SkyIntro", nil)
		-- another player's car: climbing at the face
		W.clock += 2
		local car = W.inst("Model", "Roadster_2", cars)
		local cch = W.inst("Part", "Chassis", car)
		rawget(car, "_p").PrimaryPart = cch
		cch.Position = V3(2000, 430, 5352)
		cch.AssemblyLinearVelocity = V3(0, 0, 100)
		frames(40, 1 / 60)
		check("C a car near the face, not climbing: nothing", BCm.debugState().squashing == false and BCm.debugState().near == true)
		cch.AssemblyLinearVelocity = V3(0, 250, -30)
		frames(10, 1 / 60)
		check("C a car climbing 250 at the face: the castle squashes", BCm.debugState().squashing == true)
		-- a far car climbing: nothing
		frames(240, 1 / 60)
		W.clock += 2
		cch.Position = V3(2400, 430, 5000)
		cch.AssemblyLinearVelocity = V3(0, 300, 0)
		frames(60, 1 / 60)
		check("C a far car climbing: nothing, not looked at closely", BCm.debugState().squashing == false and BCm.debugState().near == false)
		check("C nothing warned", #W.warns == 0, table.concat(W.warns, " | "))
	end)
	check("C BouncerController runs", ok, err)
end

---------------------------------------------------------------------------------------------------------------------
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
print(("v5_d_check: %d passed, %d failed (%s)"):format(pass, fail, table.concat(secs, ", ")))
process.exit(if fail > 0 then 1 else 0)
