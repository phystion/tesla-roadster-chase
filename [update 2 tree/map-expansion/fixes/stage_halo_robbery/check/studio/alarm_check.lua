-- HALO ROBBERY 2026-11-25: A COPY of backups/2026-11-20-garage-bank/tools/alarm_check.lua for Halo City's bank (contract S4b), written by
-- fixes/stage_halo_robbery/check/make_studio_checks.py: 5 lines changed there (each marked HALO ROBBERY 2026-11-25); every other line is the standing tool's.
-- alarm_check.lua (v6, 2026-11-21): the bank alarm's sound and "RUN", by the REAL Controllers/BankHeistController and
-- Shared/BankHeist from disk, run on stand-ins in edit mode (door_check's way). Read-only for the place: everything the
-- controller makes goes into this check's own unparented tree (the bank's parts) or one Folder under CoreGui (the RUN gui),
-- and both are destroyed at the end; the user's camera is never touched (the controller reads a stand-in camera).
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/backups/2026-11-20-garage-bank/tools/alarm_check.lua", true))()
--
-- What is patched in the controller's source (each must match exactly once, or the check stops):
--   1. Players            -> a stand-in whose LocalPlayer is a table: GetAttribute from this check's `attrs`, Character with
--                            a stand-in Humanoid (Health), FindFirstChildOfClass("PlayerGui") = a Folder under CoreGui
--   2. SoundService       -> a stand-in whose FindFirstChild("RoadsterSfx", true) gives an unparented SoundGroup once
--                            `groupThere` is set (to see the group set again at play time when it was missing at build)
--   3. Net                -> a stand-in send() that counts calls
--   4. BankHeist          -> the disk file, loadstring'd (a fresh copy per controller, so one can switch the sound off)
--   5. RenderStepped      -> the step function handed to this check (_G.AC_T.step), called here frame by frame
--   6. workspace.CurrentCamera -> a stand-in { CFrame }
--   7. folder.Parent = workspace -> this check's unparented holder (nothing goes into the place's Workspace)
--   8. the clock          -> the chunk's environment gets an `os` whose clock() is this check's (setfenv: one patch)
-- workspace:GetServerTimeNow() (the lamp's / the pulse's clock) and the bank's origin part are the real ones (read only).
--
-- v8a (2026-11-21, BankHeist.Places: the controller draws ONE place, the nearest within Near of the camera, and builds it
-- at its first look, not at Start). THREE PARTS, each with its own count in the last lines:
--   DOWNTOWN   every check this file had (91), unchanged. Only the harness moved with the controller: a stand-in camera
--              starts inside the bank, and one step is run after Start (the build happens in a step now).
--   PLACES     pretend places added to this check's own copies of BankHeist (never the game's): "test", a bank whose frame
--              is an unparented part 500 studs east of Downtown's, turned 90 degrees, with its own lasers; "side", 100
--              studs east. Only the nearest is drawn; moving the camera to the other destroys every instance of the first
--              (counted) and builds the other in ITS frame with ITS course; back again = the same count by class; its
--              frame part gone = nothing left, back = built again, moved = built again there; the alarm sound for the
--              getaway of either place; the countdown follows the current place's own attribute; the Swap margin.
--   BEFORE / AFTER   the controller and BankHeist of backups/2026-11-20-garage-bank/pre_v8 and the disk ones, side by
--              side on the same stand-ins, clocks and attributes (here the server clock is a stand-in too, so both see
--              the same instant, and each has a stand-in body to be judged against the beams): after every moment every
--              instance each one made is compared (class, name, parent, and by class its CFrame, Size, look, light,
--              sound and text settings), with what each sent, where each put the body back, and its debug() numbers.
--              0 differences expected.
-- v8c (2026-11-21: each new bank its own course, item and clerk; DOWNTOWN MUST NOT CHANGE):
--   BEFORE / AFTER now compares against backups/2026-11-20-garage-bank/pre_v8c (the files as they were before v8c);
--              _G.GB_ALARM_PRE = "pre_v8" (read once and cleared) names another folder of that backup instead.
--   ITEMS      (new, counted apart) each bank's own item on its podium (BankHeist.Places `item.kind`: diamond, chips,
--              pearl), drawn by the real controller from disk at the bank's own frame (the frame part in the place, read
--              only; a stand-in part if the bank is not built), on a stand-in server clock: its part count against its cap
--              (8 / 8 / 6), every part plain (a Part or CornerWedgePart; no texture, decal, gui or mesh but an untextured
--              sphere), anchored, colliding with / touching / queried by nothing, no shadow; ONE light, without shadows,
--              no brighter and reaching no further than the diamond's; all of it within a body's reach of the podium's
--              spot and not under the diamond's own lowest point; seen while the job is on offer, turning slowly as one
--              rigid piece (a second on: the angle, and every part-to-part distance unchanged); unseen (and the light
--              off) while the job waits and while the item is carried; and a new bank's item is not the diamond.
--              Printed with each: what it is made of, and the cost of drawing that bank's whole course (its rods, its
--              housing parts, Lua ms a frame over 600 frames with the beams on: not judged).
-- v9 (2026-11-21, user: "Yes, start stores": the store robberies; THE THREE BANKS MUST NOT CHANGE):
--   BEFORE / AFTER now compares against backups/2026-11-20-garage-bank/pre_v9 by default (the files as they were before
--              the stores; _G.GB_ALARM_PRE names another folder, as before).
--   STORE      (new, counted apart; every other part's checks and count are what they were) each course of
--              BankHeist.Store.Courses, drawn by the real controller from disk on a store of its own (the list's place
--              that has the course, at its frame part in the place or a stand-in if it is not built; a pretend store
--              for a course no place has yet): its item gets the checks a bank's item gets (ITEMS: the same function,
--              its cap 6 parts); the store's effects are as many instances as its course says; the ALARM LAMP hangs
--              where BankHeist.lamp says (the store kit's spot, not the hall's middle 9 up) and reaches only its own
--              Range (under a bank's 44), without shadows; the alarm's Sound is on that lamp's Attachment.
local Http = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local TextService = game:GetService("TextService")
local BASE = "http://127.0.0.1:58761/"
local function get(path)
	return Http:GetAsync(BASE .. path .. "?t=" .. os.clock(), true)
end
local fails, n, lines = {}, 0, {}
local function ok(c, what)
	n += 1
	if not c then
		fails[#fails + 1] = what
	end
end
local function near(a, b, eps)
	return math.abs(a - b) <= (eps or 1e-6)
end

local cam0 = workspace.CurrentCamera
local camCF0, camType0 = cam0.CFrame, cam0.CameraType
local fxBefore = 0
for _, c in workspace:GetChildren() do
	if c.Name == "BankHeistFx" then
		fxBefore += 1
	end
end

-- (v10) _G.GB_ALARM_STAGE = true (read once and cleared): the STAGED BankHeist and controller of v10
-- (backups/2026-11-20-garage-bank/stage_v10/src), before their push; none: src's, as before
local STAGE10 = _G.GB_ALARM_STAGE == true
_G.GB_ALARM_STAGE = nil
local SRC = if STAGE10 then "%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/src/" else "src/" -- (HALO ROBBERY 2026-11-25: the stage's)
local bhSrc = get(SRC .. "Shared/BankHeist.lua")
local ctlSrc = get(SRC .. "Client/Controllers/BankHeistController.lua")
local PATCHES = {
	{ 'local Players = game:GetService%("Players"%)', "local Players = _G.AC_T.Players" },
	{ 'local SoundService = game:GetService%("SoundService"%)', "local SoundService = _G.AC_T.SoundService" },
	{ 'local Net = require%(Shared:WaitForChild%("Net"%)%)', "local Net = _G.AC_T.Net" },
	{ 'local BankHeist = require%(Shared:WaitForChild%("BankHeist"%)%)', "local BankHeist = _G.AC_T.BankHeist" },
	{ "RunService%.RenderStepped:Connect%(step%)", "_G.AC_T.step = step" },
	{ "workspace%.CurrentCamera", "_G.AC_T.cam" },
	{ "folder%.Parent = workspace", "folder.Parent = _G.AC_T.holder" },
}
local function patchOf(src, what)
	local out = src
	for i, p in PATCHES do
		local c
		out, c = out:gsub(p[1], p[2])
		if c ~= 1 then
			return nil, "alarm_check: patch " .. i .. " (" .. p[1] .. ") matched " .. c .. " times in " .. what .. ": the harness no longer fits the controller"
		end
	end
	return out, nil
end
local patched, patchErr = patchOf(ctlSrc, "the disk controller")
if not patched then
	return patchErr
end
-- (BEFORE / AFTER only) the server clock a stand-in too: both controllers must see the same instant
local function sameClock(src)
	local out, c = src:gsub("workspace:GetServerTimeNow%(%)", "_G.AC_T.now()")
	return out, c
end

-- the stand-ins
local pg = Instance.new("Folder")
pg.Name = "AlarmCheck_PlayerGui"
pg.Parent = CoreGui
local group = Instance.new("SoundGroup")
group.Name = "RoadsterSfx"
local attrs = {}
local hum = { Health = 100 }
local char = {}
function char:FindFirstChildOfClass(c)
	return if c == "Humanoid" then hum else nil
end
function char:FindFirstChild(_)
	return nil -- (no HumanoidRootPart: the controller never judges my body against the beams here)
end
local fakePlayer = { Character = char }
function fakePlayer:GetAttribute(k)
	return attrs[k]
end
function fakePlayer:FindFirstChildOfClass(c)
	return if c == "PlayerGui" then pg else nil
end
local groupThere = false
local fakeSS = {}
function fakeSS:FindFirstChild(name, _)
	return if groupThere and name == "RoadsterSfx" then group else nil
end
local sent = 0
local holders = {}

-- o (optional): camCF = where the stand-in camera starts (CFrame.new() if left out), src = another patched source,
-- player = another stand-in player, now = a stand-in server clock (with a source patched by sameClock).
-- (v8a) One step is run after Start: the controller builds the nearest place at its first look, in a step. Every step of
-- a controller must run with _G.AC_T = its own T (the patched source reads the camera and the holder from it then).
local function makeController(BH, o)
	o = o or {}
	local holder = Instance.new("Folder")
	holder.Name = "AlarmCheckHolder"
	holders[#holders + 1] = holder
	local T
	T = {
		Players = { LocalPlayer = o.player or fakePlayer }, SoundService = fakeSS, BankHeist = BH, holder = holder, t = 1000, sent = 0,
		Net = { send = function() sent += 1 T.sent += 1 end }, cam = { CFrame = o.camCF or CFrame.new() }, step = nil, now = o.now,
	}
	_G.AC_T = T
	local fn = assert(loadstring(o.src or patched, "=BankHeistController(disk, patched)"))
	local fakeOs = setmetatable({ clock = function() return T.t end }, { __index = os })
	setfenv(fn, setmetatable({ os = fakeOs }, { __index = getfenv(1) }))
	local DC = fn()
	DC:Start()
	if T.step then
		T.step()
	end
	return DC, T, holder
end

local PRE_NAME = if type(_G.GB_ALARM_PRE) == "string" then _G.GB_ALARM_PRE else "stage_v10/pre" -- (BEFORE / AFTER's "before": v10's = today's src before v10, stage_v10/pre; v9's was "pre_v9", v8c's "pre_v8c")
_G.GB_ALARM_PRE = nil
local BH = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
local A = BH.Alarm
local O = BH.origin()
if not O then
	pg:Destroy()
	return "alarm_check: the bank's origin (Map.GarageBank.Bank.Heist.Origin) is missing"
end
local NEAR_CF = O * CFrame.new(0, 8, -40) -- in the lobby / hall
local FAR_CF = O * CFrame.new(0, 8, -(BH.Near + 250))

local DC, T, holder = makeController(BH, { camCF = NEAR_CF })
ok(T.step ~= nil, "the controller's step was not handed over (origin not found or build failed)")
if not T.step then
	for _, h in holders do h:Destroy() end
	pg:Destroy()
	_G.AC_T = nil
	return "alarm_check: no step; checks " .. n .. ", fails " .. #fails .. "\n" .. table.concat(fails, "\n")
end
T.cam.CFrame = NEAR_CF
local function at(t)
	_G.AC_T = T
	T.t = t
	T.step()
end
local function frames(from, to)
	local t = from
	while t < to - 1e-9 do
		t += 1 / 60
		at(t)
	end
	return t
end

-- the Sound as built
local sounds = {}
for _, d in holder:GetDescendants() do
	if d:IsA("Sound") then sounds[#sounds + 1] = d end
end
ok(#sounds == 1, #sounds .. " Sounds built, expected 1")
local s = sounds[1]
local lampAt = s and s.Parent
local lamp = lampAt and lampAt:FindFirstChildOfClass("PointLight")
local H = BH.Hall
ok(lampAt ~= nil and lampAt:IsA("Attachment") and lampAt.Name == "Alarm" and lamp ~= nil, "the Sound is not on the alarm lamp's Attachment")
ok(lampAt ~= nil and (lampAt.WorldPosition - BH.toWorld(O, (H.u0 + H.u1) / 2, 9, (H.d0 + H.d1) / 2)).Magnitude < 1e-3, "the alarm Attachment is not in the middle of the hall, 9 up")
if s then
	ok(s.SoundId == "rbxassetid://7041558418" and A.Sound.Id == 7041558418, "SoundId " .. s.SoundId)
	ok(s.Looped == true, "not Looped")
	ok(near(s.Volume, 0.6) and near(A.Sound.Volume, 0.6), "Volume " .. s.Volume)
	ok(s.RollOffMode == Enum.RollOffMode.Linear, "RollOffMode " .. tostring(s.RollOffMode))
	ok(near(s.RollOffMinDistance, 40) and near(s.RollOffMaxDistance, 170) and A.Sound.Max == BH.Near, string.format("roll-off %g / %g", s.RollOffMinDistance, s.RollOffMaxDistance))
	ok(s.SoundGroup == nil, "SoundGroup set at build with no RoadsterSfx group there")
	ok(s.Playing == false, "playing as built")
end
groupThere = true -- (SettingsController makes it later in the game: the controller must set it at play time)

-- before the diamond
local t = frames(T.t, T.t + 0.5)
local d0 = DC.debug()
ok(d0.alarmSound == false and d0.alarmWanted == false, "sound on before the diamond")
ok(d0.run == false, "RUN before the diamond")
local g0 = pg:FindFirstChild("BankAlarmRun")
ok(g0 == nil or g0.Enabled == false, "RUN gui enabled before the diamond")
ok(d0.ready == true, "the job not ready with no attributes (the beams' path untested)")

-- the alarm goes off: BankDiamond true
attrs.BankDiamond = true
local tH = t + 1 / 60
at(tH)
local d1 = DC.debug()
ok(d1.alarmWanted == true and d1.alarmSound == true and s and s.Playing == true, "the sound is not playing once the diamond is taken")
ok(s and s.SoundGroup == group, "the SoundGroup was not set at play time")
ok(s and s.TimePosition < 0.05, "did not start from the top")
ok(lamp and lamp.Enabled == true, "the lamp is not lit while carrying")
local gui = pg:FindFirstChild("BankAlarmRun")
local label = gui and gui:FindFirstChild("Run")
local line = label and label:FindFirstChildOfClass("UIStroke")
local sc = label and label:FindFirstChildOfClass("UIScale")
ok(gui ~= nil and gui:IsA("ScreenGui") and label ~= nil and line ~= nil and sc ~= nil, "RUN's ScreenGui / label / stroke / scale missing")
ok(d1.run == true and gui and gui.Enabled == true, "RUN not shown when the alarm goes off")
if gui and label and line and sc then
	ok(gui.ResetOnSpawn == false, "ResetOnSpawn on")
	ok(gui.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets, "not inside the device's safe area: " .. tostring(gui.ScreenInsets))
	ok(gui.DisplayOrder == A.Run.DisplayOrder and gui.DisplayOrder < 49, "DisplayOrder " .. gui.DisplayOrder)
	ok(label.Text == "RUN" and A.Run.Text == "RUN", "text " .. label.Text)
	ok(label.Font == Enum.Font.Michroma, "font " .. tostring(label.Font) .. " (the display font, MISSION COMPLETE's, is Michroma)")
	ok(label.TextColor3 == A.Run.Fill and A.Run.Fill.R > 0.7 and A.Run.Fill.G < 0.3 and A.Run.Fill.B < 0.3, "fill is not red: " .. tostring(label.TextColor3))
	local fh, fs, fv = label.TextColor3:ToHSV()
	local lh, ls, lv = line.Color:ToHSV()
	ok(near(fh, lh, 0.003) and near(fs, ls, 0.01) and lv < fv * 0.75, string.format("stroke not the same red darker: fill h %.3f s %.3f v %.3f, stroke h %.3f s %.3f v %.3f", fh, fs, fv, lh, ls, lv))
	ok(line.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual and line.Thickness > 0, "the stroke does not outline the text")
	ok(label.TextStrokeTransparency == 1, "a text shadow / TextStroke is drawn")
	ok(label.BackgroundTransparency == 1, "a backdrop is drawn")
	local kinds, other = {}, 0
	for _, c in gui:GetDescendants() do
		kinds[c.ClassName] = (kinds[c.ClassName] or 0) + 1
		if c:IsA("GuiObject") and c ~= label then other += 1 end
	end
	ok(other == 0 and kinds.UIStroke == 1 and kinds.UIScale == 1 and kinds.TextLabel == 1, "something else is on RUN")
	local active = 0
	for _, c in gui:GetDescendants() do
		if c:IsA("GuiObject") and (c.Active or c.Selectable or c:IsA("GuiButton") or c.Interactable) then active += 1 end
	end
	ok(active == 0, active .. " RUN pieces take input")
	-- the punch-in at 0 s, its size and place
	ok(near(d1.runAge, 0) and near(d1.runPunch, 1.6), string.format("scale at 0 s: punch %.4f (age %.4f)", d1.runPunch, d1.runAge))
	ok(math.abs(d1.runPulse - 1) <= A.Run.Pulse + 1e-9, "pulse " .. d1.runPulse)
	ok(d1.runPx == BH.runPx(gui.AbsoluteSize.Y), "px " .. d1.runPx)
	ok(near(sc.Scale, d1.runPx / 100 * d1.runPunch * d1.runPulse), string.format("UIScale %.4f", sc.Scale))
	ok(label.TextTransparency == 0 and line.Transparency == 0, "not fully shown at 0 s")
	local mid = label.AbsolutePosition + label.AbsoluteSize / 2 - gui.AbsolutePosition
	ok(math.abs(mid.X - gui.AbsoluteSize.X / 2) <= 1 and math.abs(mid.Y - BH.runY(gui.AbsoluteSize.Y)) <= 1,
		string.format("RUN's middle at %.1f, %.1f of a %d x %d safe area (expected the top centre, %d down)", mid.X, mid.Y, gui.AbsoluteSize.X, gui.AbsoluteSize.Y, BH.runY(gui.AbsoluteSize.Y)))
	ok(BH.runY(gui.AbsoluteSize.Y) >= gui.AbsoluteSize.Y * A.Run.Y - 0.5, "RUN placed higher than 24 % down")
	ok(math.abs(label.AbsoluteSize.Y - 100 * sc.Scale) <= 1.5, string.format("drawn %.1f px tall at UIScale %.3f", label.AbsoluteSize.Y, sc.Scale))
	lines[#lines + 1] = string.format("this Studio's safe area %d x %d: RUN %d px (font size), drawn at 0 s %.0f x %.0f px", gui.AbsoluteSize.X, gui.AbsoluteSize.Y, d1.runPx, label.AbsoluteSize.X, label.AbsoluteSize.Y)

	at(tH + 0.09)
	ok(near(DC.debug().runPunch, BH.runPunch(0.09)) and DC.debug().runPunch < 1.6 and DC.debug().runPunch > 1, "punch at 0.09 s " .. DC.debug().runPunch)
	at(tH + 0.18)
	local d2 = DC.debug()
	ok(near(d2.runPunch, 1, 1e-9) and near(sc.Scale, d2.runPx / 100 * d2.runPulse), string.format("scale at 0.18 s: punch %.4f, UIScale %.4f", d2.runPunch, sc.Scale))
	at(tH + 1.0)
	ok(near(sc.Scale, DC.debug().runPx / 100 * DC.debug().runPulse) and label.TextTransparency == 0, "at 1 s: not pulse x size, or fading")
	at(tH + 2.9)
	local d3 = DC.debug()
	ok(d3.run == true and gui.Enabled == true, "not shown at 2.9 s")
	ok(near(label.TextTransparency, 0.8, 1e-4) and near(line.Transparency, 0.8, 1e-4), string.format("at 2.9 s see-through %.3f / %.3f, expected 0.8 (fading over the last 0.5 s)", label.TextTransparency, line.Transparency))
	at(tH + 3.0)
	ok(DC.debug().run == false and gui.Enabled == false, "still shown at 3.0 s")
	at(tH + 5)
	ok(DC.debug().run == false and gui.Enabled == false, "shown again during the same carry")
	ok(s and s.Playing == true, "the sound stopped while still carrying")
end

-- out of the building: BankDiamond off, the getaway on
attrs.BankDiamond = nil
attrs.MissionId = BH.MissionId
at(tH + 5.5)
local d4 = DC.debug()
ok(d4.alarmSound == true and s and s.Playing == true, "the sound stopped at the getaway's start")
ok(d4.run == false and (not gui or gui.Enabled == false), "RUN shown again at the getaway's start")
ok(lamp and lamp.Enabled == false, "the lamp still lit after the carry (it is only for the carry)")
local count = 0
for _, d in holder:GetDescendants() do if d:IsA("Sound") then count += 1 end end
ok(count == 1, count .. " Sounds during the getaway")
at(tH + 20)
ok(s and s.Playing == true, "the sound stopped during the getaway")
-- caught / quit / paid: no getaway, no diamond
attrs.MissionId = nil
at(tH + 20.5)
ok(DC.debug().alarmSound == false and DC.debug().alarmWanted == false and s and s.Playing == false, "the sound plays on after the getaway ended")

-- a second take: RUN again; the camera beyond Near stops the sound, back within it plays again from the top
attrs.BankDiamond = true
local t2 = tH + 30
at(t2)
ok(DC.debug().run == true and gui and gui.Enabled == true, "no RUN on the second take")
ok(near(DC.debug().runPunch, 1.6), "the second RUN does not punch in from the start")
ok(s and s.Playing == true, "no sound on the second take")
T.cam.CFrame = FAR_CF
at(t2 + 0.5)
ok(DC.debug().alarmSound == false and s and s.Playing == false, "the sound plays with the camera beyond Near")
ok(DC.debug().shown == false, "the bank still drawn with the camera beyond Near")
ok(DC.debug().run == true, "RUN (on the screen) went when the camera went beyond Near")
T.cam.CFrame = NEAR_CF
at(t2 + 1.0)
ok(DC.debug().alarmSound == true and s and s.Playing == true and s.TimePosition < 0.05, "the sound did not start again from the top back within Near")
-- the diamond lost while RUN shows: gone at once
attrs.BankDiamond = nil
at(t2 + 1.2)
ok(DC.debug().run == false and gui and gui.Enabled == false, "RUN stays after the diamond is lost")
-- a third take, then dying while RUN shows: gone at once (before the server clears BankDiamond)
attrs.BankDiamond = true
at(t2 + 5)
ok(DC.debug().run == true, "no RUN on the third take")
hum.Health = 0
at(t2 + 5.2)
ok(DC.debug().run == false and gui and gui.Enabled == false, "RUN stays after dying")
attrs.BankDiamond = nil
hum.Health = 100
at(t2 + 5.4)
ok(DC.debug().alarmSound == false, "the sound plays with neither the diamond nor the getaway")
-- the getaway alone (never carried on this client) shows no RUN
attrs.MissionId = BH.MissionId
at(t2 + 6)
ok(DC.debug().run == false, "RUN shown by the getaway alone")
ok(DC.debug().alarmSound == true, "no sound during the getaway (camera near)")
attrs.MissionId = nil
at(t2 + 6.5)
ok(sent == 0, sent .. " BankDiamond requests sent (no body here: none expected)")

-- Alarm.Sound.Enabled = false: no Sound instance at all; RUN still works
local BH2 = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
BH2.Alarm.Sound.Enabled = false
local runGuiBefore = pg:FindFirstChild("BankAlarmRun")
if runGuiBefore then runGuiBefore:Destroy() end
local DC2, T2, holder2 = makeController(BH2, { camCF = NEAR_CF })
T2.cam.CFrame = NEAR_CF
local soundCount = 0
for _, d in holder2:GetDescendants() do if d:IsA("Sound") then soundCount += 1 end end
ok(soundCount == 0, soundCount .. " Sounds with Alarm.Sound.Enabled = false")
attrs.BankDiamond = true
local okStep, errStep = pcall(function()
	T2.t = 5000
	T2.step()
end)
ok(okStep, "a step with no Sound failed: " .. tostring(errStep))
ok(DC2.debug().alarmSound == false and DC2.debug().run == true, "with no Sound: RUN not shown, or a sound reported")
attrs.BankDiamond = nil

-- where RUN sits (screen px of the safe area: DeviceSafeInsets, the same space MissionChaseBar uses), against the chase
-- quest bar centred at the top (its numbers copied from UI/MissionChaseBar: fit's height, at y = sizeOf(2, 1))
local bounds = TextService:GetTextSize("RUN", 100, Enum.Font.Michroma, Vector2.new(1e4, 1e4))
lines[#lines + 1] = string.format("Michroma \"RUN\" at 100: %d x %d", bounds.X, bounds.Y)
for _, sz in { { "PC 1280x720", 1280, 720 }, { "PC 1920x1080", 1920, 1080 }, { "PC 2560x1440", 2560, 1440 }, { "PC 3840x2160", 3840, 2160 },
	{ "iPhone 14 landscape 750x390 (safe)", 750, 390 }, { "iPhone SE 667x375", 667, 375 }, { "Android 800x360", 800, 360 }, { "iPad 1024x748 (safe)", 1024, 748 } } do
	local W, Hh = sz[2], sz[3]
	local px = BH.runPx(Hh)
	local k = px / 100
	local stroke = A.Run.Stroke * px
	local w, h = bounds.X * k + 2 * stroke, bounds.Y * k + 2 * stroke
	local cy = BH.runY(Hh)
	local top, bottom = cy - h / 2, cy + h / 2
	local kk = math.clamp(math.min(W / 1280, Hh / 720), 0.3, 3.2)
	local function sizeOf(d, least) return math.floor(math.max(least, d * kk) + 0.5) end
	local Hb = sizeOf(18, 11)
	local D = math.floor(Hb * 2)
	local barBottom = sizeOf(2, 1) + sizeOf(22, 12) + 4 + D + math.max(9, math.floor(D * 0.42)) + 2 + sizeOf(15, 10) + 2 + 3 * sizeOf(2, 1)
	lines[#lines + 1] = string.format("%-36s RUN %3d px, middle %3d (%.1f %%): box x %4.0f..%4.0f y %4.0f..%4.0f (with stroke; at punch 1.6: y %4.0f..%4.0f); chase bar centred ends y %3d (%+.0f to RUN)",
		sz[1], px, cy, cy / Hh * 100, W / 2 - w / 2, W / 2 + w / 2, top, bottom, cy - h * 0.8, cy + h * 0.8, barBottom, top - barBottom)
	ok(top > barBottom, sz[1] .. ": RUN reaches up into the centred chase bar")
	ok(px >= A.Run.MinPx and px <= A.Run.MaxPx, sz[1] .. ": px out of its caps")
end

-----------------------------------------------------------------------------------------------------------------------
-- PLACES (v8a): pretend places on this check's own copies of BankHeist; the same stand-in player
-----------------------------------------------------------------------------------------------------------------------
local nPlaces0, fPlaces0 = n, #fails
local stand = Instance.new("Folder") -- (unparented: the pretend frame parts)
local extraGuis = {}
do
	local function okP(c, what) ok(c, "places: " .. what) end
	local function fxFolders(h)
		local c = 0
		for _, ch in h:GetChildren() do if ch.Name == "BankHeistFx" then c += 1 end end
		return c
	end
	local function tally(h)
		local by = {}
		for _, d in h:GetDescendants() do by[d.ClassName .. " " .. d.Name] = (by[d.ClassName .. " " .. d.Name] or 0) + 1 end
		return by
	end
	local function sameTally(a, b)
		for k, v in a do if b[k] ~= v then return false end end
		for k, v in b do if a[k] ~= v then return false end end
		return true
	end
	-- what one place's effects are: a rod and four housing parts a beam slot, the item's 8 parts and its light, the podium
	-- anchor with the countdown (gui + label), the lamp's Attachment with its light and the Sound, and the folder itself
	local function expected(place)
		local slots = 0
		for _, l in place.Lasers do slots += if l.kind == "blink" then #l.ys else 1 end
		return slots * 5 + 16, slots
	end
	local function clearGui()
		local g = pg:FindFirstChild("BankAlarmRun")
		while g do g:Destroy() g = pg:FindFirstChild("BankAlarmRun") end
	end
	local okRun, err = pcall(function()
		attrs.BankDiamond, attrs.MissionId, attrs.BankReadyAt = nil, nil, nil
		hum.Health = 100
		clearGui()
		local BH3 = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
		okP(type(BH3.add) == "function", "this BankHeist has no add")
		local D = BH3.place()
		local part = Instance.new("Part")
		part.Name = "Origin"
		part.Anchored = true
		part.CFrame = O * CFrame.new(500, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		part.Parent = stand
		local TP = BH3.add({ id = "test", kind = "bank", name = "TEST BANK", root = stand, path = { "Origin" }, mark = part.Position,
			Lasers = { { kind = "bar", lane = 1, d = 40, y = 1.2 }, { kind = "blink", lane = 2, d = 49, ys = { 1.2, 3.4, 5.6 }, on = 1.5, off = 1.5, phase = 0 },
				{ kind = "post", lane = 3, d = 50, period = 3, phase = 0 } } })
		okP(TP ~= nil and TP.readyAttr == "BankReadyAt_test" and TP.mission == "bankjob_test", "the pretend place was not added")
		local OT = part.CFrame
		local NEAR_T = OT * CFrame.new(0, 8, -40)
		local DC3, T3, holder3 = makeController(BH3, { camCF = NEAR_CF })
		local t3 = T3.t
		local function at3(t)
			_G.AC_T = T3
			T3.t = t
			T3.step()
			okP(fxFolders(holder3) <= 1, "two places drawn at once at t " .. t)
		end
		local function go(cf) -- the camera there, then the next look for the nearest place (PickEvery later)
			T3.cam.CFrame = cf
			t3 += BH3.PickEvery + 0.1
			at3(t3)
		end
		-- Downtown first: the nearest
		local wantD, slotsD = expected(D)
		local wantT, slotsT = expected(TP)
		local allD = holder3:GetDescendants()
		local tallyD = tally(holder3)
		okP(DC3.debug().place == "downtown" and fxFolders(holder3) == 1 and #allD == wantD and DC3.debug().emitters == slotsD * 4,
			string.format("near Downtown: place %s, %d instances (expected %d)", tostring(DC3.debug().place), #allD, wantD))
		okP(DC3.debug().shown == true and DC3.debug().ready == true and DC3.debug().beams > 0, "near Downtown: its beams are not on")
		-- the camera at the other place: nothing changes until the next look, then Downtown is gone whole and test is built
		T3.cam.CFrame = NEAR_T
		at3(t3 + 0.2)
		okP(DC3.debug().place == "downtown" and DC3.debug().shown == false and #holder3:GetDescendants() == wantD, "before the next look: Downtown's is not kept (hidden)")
		t3 += BH3.PickEvery + 0.1
		at3(t3)
		local leftBehind = 0
		for _, d in allD do
			if d.Parent ~= nil or d:IsDescendantOf(holder3) then leftBehind += 1 end
		end
		local allT = holder3:GetDescendants()
		okP(DC3.debug().place == "test" and fxFolders(holder3) == 1, "at the other place: place " .. tostring(DC3.debug().place) .. ", " .. fxFolders(holder3) .. " folders")
		okP(leftBehind == 0, leftBehind .. " of Downtown's " .. #allD .. " instances were left behind")
		okP(#allT == wantT and DC3.debug().emitters == slotsT * 4, string.format("test: %d instances (expected %d), %d housing parts (expected %d)", #allT, wantT, DC3.debug().emitters, slotsT * 4))
		-- drawn in ITS frame with ITS course
		local H = TP.Hall
		local rodsOn, rodsOut, rods = 0, 0, 0
		for _, d in allT do
			if d.Name == "Beam" then
				rods += 1
				if d.Transparency == 0 then
					rodsOn += 1
					local u, _, dd = BH3.toLocal(OT, d.Position)
					if u < H.u0 or u > H.u1 or dd < H.d0 or dd > H.d1 then rodsOut += 1 end
				end
			end
		end
		okP(rods == slotsT and rodsOn >= 2 and rodsOn == DC3.debug().beams and rodsOut == 0, string.format("test: %d rods (%d lit, debug %d), %d lit outside its hall", rods, rodsOn, DC3.debug().beams, rodsOut))
		local fxT = holder3:FindFirstChild("BankHeistFx")
		local podium = fxT and fxT:FindFirstChild("Podium")
		local lampT = podium and podium:FindFirstChild("Alarm")
		local DT = TP.Diamond
		okP(podium ~= nil and (podium.Position - BH3.toWorld(OT, DT.u, DT.y + 0.4, DT.d)).Magnitude < 1e-3, "test: the podium anchor is not at its item's spot in its frame")
		okP(lampT ~= nil and (lampT.WorldPosition - BH3.toWorld(OT, (H.u0 + H.u1) / 2, 9, (H.d0 + H.d1) / 2)).Magnitude < 1e-3, "test: the lamp is not in the middle of its hall")
		local gems, gemFar = 0, 0
		for _, d in allT do
			if d.Name == "Diamond" then
				gems += 1
				gemFar = math.max(gemFar, (d.Position - BH3.toWorld(OT, DT.u, DT.y, DT.d)).Magnitude)
			end
		end
		okP(gems == 8 and gemFar < 2.5, string.format("test: %d item parts, the furthest %.2f from its podium", gems, gemFar))
		local sT = lampT and lampT:FindFirstChildOfClass("Sound")
		local clockGui = podium and podium:FindFirstChild("ReadyIn")
		local clockLabel = clockGui and clockGui:FindFirstChildOfClass("TextLabel")
		okP(sT ~= nil and clockGui ~= nil and clockLabel ~= nil, "test: no Sound / countdown")
		-- the countdown follows the CURRENT place's own attribute
		attrs.BankReadyAt = workspace:GetServerTimeNow() + 100.4 -- (Downtown's wait: nothing to test)
		t3 += 0.1 at3(t3)
		okP(DC3.debug().ready == true and clockGui and clockGui.Enabled == false, "at test: Downtown's wait (BankReadyAt) switched test off")
		attrs.BankReadyAt_test = workspace:GetServerTimeNow() + 100.4
		t3 += 0.1 at3(t3)
		okP(DC3.debug().ready == false and DC3.debug().beams == 0 and clockGui and clockGui.Enabled == true and clockLabel and (clockLabel.Text == "1:41" or clockLabel.Text == "1:40"),
			"at test: its own wait (BankReadyAt_test) does not show 1:41: ready " .. tostring(DC3.debug().ready) .. ", text " .. tostring(clockLabel and clockLabel.Text))
		attrs.BankReadyAt = nil
		t3 += 0.1 at3(t3)
		okP(DC3.debug().ready == false, "at test: its wait ended with Downtown's attribute")
		-- a place's getaway keeps the alarm sound AT THAT PLACE only (the planning session's rule, after the report); nothing is on offer at any place during it; any other quest does not
		attrs.BankReadyAt_test = nil
		attrs.MissionId = "bankjob_test"
		t3 += 0.1 at3(t3)
		okP(DC3.debug().alarmSound == true and sT and sT.Playing == true and DC3.debug().ready == false and DC3.debug().beams == 0, "at test: no alarm (or beams on) in test's getaway")
		attrs.MissionId = "bankjob"
		t3 += 0.1 at3(t3)
		okP(DC3.debug().alarmSound == false and DC3.debug().ready == false, "at test: the alarm sounds (or beams are on) in DOWNTOWN's getaway: it sounds only at the place robbed")
		attrs.MissionId = "losethem"
		t3 += 0.1 at3(t3)
		okP(DC3.debug().alarmSound == false and DC3.debug().ready == true, "at test: another quest sounds the alarm or switches the beams off")
		attrs.MissionId = nil
		-- carrying: RUN on the screen, the lamp at this place
		attrs.BankDiamond = true
		t3 += 0.1 at3(t3)
		local lampLight = lampT and lampT:FindFirstChildOfClass("PointLight")
		okP(DC3.debug().run == true and DC3.debug().alarmSound == true and lampLight and lampLight.Enabled == true and DC3.debug().holding == true, "at test: carrying = no RUN / alarm / lamp")
		attrs.BankDiamond = nil
		t3 += 0.1 at3(t3)
		-- back to Downtown: test gone whole, Downtown as it was (count and classes); its getaway rings there too
		go(NEAR_CF)
		local leftT = 0
		for _, d in allT do
			if d.Parent ~= nil or d:IsDescendantOf(holder3) then leftT += 1 end
		end
		okP(DC3.debug().place == "downtown" and leftT == 0 and #holder3:GetDescendants() == wantD and sameTally(tally(holder3), tallyD),
			string.format("back at Downtown: place %s, %d of test's left, %d instances (expected %d)", tostring(DC3.debug().place), leftT, #holder3:GetDescendants(), wantD))
		attrs.BankReadyAt_test = workspace:GetServerTimeNow() + 100.4
		t3 += 0.1 at3(t3)
		okP(DC3.debug().ready == true, "at Downtown: test's wait switched Downtown off")
		attrs.BankReadyAt_test = nil
		attrs.MissionId = "bankjob_test"
		t3 += 0.1 at3(t3)
		okP(DC3.debug().alarmSound == false and DC3.debug().ready == false, "at Downtown: the alarm sounds in TEST's getaway: it sounds only at the place robbed")
		attrs.MissionId = nil
		t3 += 0.1 at3(t3)
		okP(DC3.debug().alarmSound == false and DC3.debug().ready == true, "at Downtown: not ready again after the getaway")
		-- far from both: the last one stays built and hidden (as before v8a)
		go(O * CFrame.new(250, 8, 0))
		okP(DC3.debug().place == "downtown" and DC3.debug().shown == false and #holder3:GetDescendants() == wantD, "far from both: Downtown's is not kept, hidden")
		-- test's frame part streams out while it is drawn: nothing left; back: built again; moved: built again there
		go(NEAR_T)
		okP(DC3.debug().place == "test", "at test again: " .. tostring(DC3.debug().place))
		part.Parent = nil
		go(NEAR_T)
		okP(DC3.debug().place == nil and #holder3:GetDescendants() == 0 and DC3.debug().shown == false and DC3.debug().alarmSound == false,
			"its frame part gone: " .. #holder3:GetDescendants() .. " instances left, place " .. tostring(DC3.debug().place))
		t3 += 0.1 at3(t3) -- (a step with nothing built)
		part.Parent = stand
		go(NEAR_T)
		okP(DC3.debug().place == "test" and #holder3:GetDescendants() == wantT, "its frame part back: not built again")
		local before = holder3:GetDescendants()
		part.CFrame = OT * CFrame.new(0, 0, -6)
		go(part.CFrame * CFrame.new(0, 8, -40))
		local podium2 = holder3:FindFirstChild("Podium", true)
		local stale = 0
		for _, d in before do if d.Parent ~= nil then stale += 1 end end
		okP(DC3.debug().place == "test" and stale == 0 and #holder3:GetDescendants() == wantT and podium2
			and (podium2.Position - BH3.toWorld(part.CFrame, DT.u, DT.y + 0.4, DT.d)).Magnitude < 1e-3, "its frame part moved: not built again at the new frame (" .. stale .. " old instances left)")

		-- the Swap margin: "side" 100 studs east of Downtown; the camera walks the line between them
		clearGui()
		local BH4 = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
		local part4 = Instance.new("Part")
		part4.Name = "SideOrigin"
		part4.Anchored = true
		part4.CFrame = O * CFrame.new(100, 0, 0)
		part4.Parent = stand
		okP(BH4.add({ id = "side", kind = "store", name = "TEST STORE", root = stand, path = { "SideOrigin" }, mark = part4.Position }) ~= nil, "side was not added")
		local function camAt(x) return O * CFrame.new(x, 8, 0) end
		local DC4, T4, holder4 = makeController(BH4, { camCF = camAt(45) })
		local t4 = T4.t
		local function walk(x)
			T4.cam.CFrame = camAt(x)
			t4 += BH4.PickEvery + 0.1
			_G.AC_T = T4
			T4.t = t4
			T4.step()
			return DC4.debug().place, fxFolders(holder4)
		end
		okP(DC4.debug().place == "downtown", "45 from Downtown, 55 from side: " .. tostring(DC4.debug().place))
		local p1, f1 = walk(55)
		okP(p1 == "downtown" and f1 == 1, "side nearer by 10 (under Swap " .. BH4.Swap .. "): " .. tostring(p1))
		local p2, f2 = walk(65)
		okP(p2 == "side" and f2 == 1, "side nearer by 30: " .. tostring(p2))
		local p3 = walk(45)
		okP(p3 == "side", "Downtown nearer by 10 (under Swap): " .. tostring(p3))
		local p4, f4 = walk(30)
		okP(p4 == "downtown" and f4 == 1, "Downtown nearer by 40: " .. tostring(p4))
		attrs.MissionId = "bankjob_side"
		walk(30)
		okP(DC4.debug().alarmSound == false, "at Downtown: the alarm sounds in the store's getaway (it is the store's)")
		walk(65)
		okP(DC4.debug().alarmSound == true, "a store's getaway does not sound the alarm at the store")
		walk(30)
		attrs.MissionId = nil
		lines[#lines + 1] = string.format("places: Downtown %d instances (%d beam slots), test %d (%d); every swap left 0 behind", wantD, slotsD, wantT, slotsT)
	end)
	okP(okRun, "the part stopped on an error: " .. tostring(err))
	attrs.BankDiamond, attrs.MissionId, attrs.BankReadyAt, attrs.BankReadyAt_test = nil, nil, nil, nil
end
local nPlaces = n - nPlaces0
lines[#lines + 1] = string.format("PLACES: checks %d, fails %d", nPlaces, #fails - fPlaces0)

-----------------------------------------------------------------------------------------------------------------------
-- BEFORE / AFTER (v8a): the controller + BankHeist of before against the disk ones, the same stand-ins and moments
-- (v8c: "before" = pre_v8c, the files as they were before each new bank got its own course, item and clerk)
-----------------------------------------------------------------------------------------------------------------------
local nProof0, fProof0 = n, #fails
do
	local function okB(c, what) ok(c, "before/after: " .. what) end
	local okRun, err = pcall(function()
		local PRE = "backups/2026-11-20-garage-bank/" .. PRE_NAME .. "/"
		local oldBH = assert(loadstring(get(PRE .. "src/Shared/BankHeist.lua"), "=BankHeist(" .. PRE_NAME .. ")"))()
		local newBH = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
		if _G.GB_ALARM_SELFTEST then
			newBH.Diamond.y += 0.01
		end
		local oldSrc, e1 = patchOf(get(PRE .. "src/Client/Controllers/BankHeistController.lua"), PRE_NAME .. "'s controller")
		local newSrc, e2 = patchOf(ctlSrc, "the disk controller")
		okB(oldSrc ~= nil and newSrc ~= nil, tostring(e1 or e2))
		if not oldSrc or not newSrc then return end
		local c1, c2
		oldSrc, c1 = sameClock(oldSrc)
		newSrc, c2 = sameClock(newSrc)
		okB(c1 >= 3 and c2 >= 3, "the server clock was patched " .. c1 .. " / " .. c2 .. " times (3+ expected in each)")
		-- a stand-in player each, with a body (a real unparented Part as the root: its Position and Size are read)
		local function person(tag)
			local gui = Instance.new("Folder")
			gui.Name = "AlarmCheck_PlayerGui_" .. tag
			gui.Parent = CoreGui
			extraGuis[#extraGuis + 1] = gui
			local a, h, pivots = {}, { Health = 100, HipHeight = 2, SeatPart = nil }, {}
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Size = Vector3.new(2, 2, 1)
			root.Anchored = true
			local c = {}
			function c:FindFirstChildOfClass(cls) return if cls == "Humanoid" then h else nil end
			function c:FindFirstChild(name) return if name == "HumanoidRootPart" then root else nil end
			function c:PivotTo(cf) pivots[#pivots + 1] = cf root.CFrame = cf end
			local p = { Character = c }
			function p:GetAttribute(k) return a[k] end
			function p:FindFirstChildOfClass(cls) return if cls == "PlayerGui" then gui else nil end
			return { player = p, attrs = a, hum = h, root = root, pivots = pivots, gui = gui }
		end
		local server = { t = math.floor(workspace:GetServerTimeNow()) + 0.25 }
		local function now() return server.t end
		local sides = {}
		for i, def in { { "old", oldBH, oldSrc }, { "new", newBH, newSrc } } do
			local who = person(def[1])
			who.root.CFrame = CFrame.new(O * Vector3.new(-13.5, 3, -25)) -- in the lobby, feet on the floor
			local DCx, Tx, hx = makeController(def[2], { camCF = NEAR_CF, src = def[3], player = who.player, now = now })
			who.DC, who.T, who.holder = DCx, Tx, hx
			sides[i] = who
		end
		-- every instance a side made (its effects and its RUN gui), as a list of values
		local function snap(who)
			local out = {}
			for _, top in { who.holder, who.gui } do
				for _, d in top:GetDescendants() do
					local r = { d.ClassName, d.Name, if d.Parent == top then "(top)" else d.Parent.Name }
					if d:IsA("BasePart") then
						table.move({ d.CFrame, d.Size, d.Transparency, d.Color, d.Material, d.Reflectance, d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow,
							if d:IsA("Part") then d.Shape else false }, 1, 12, #r + 1, r)
					elseif d:IsA("PointLight") then
						table.move({ d.Enabled, d.Brightness, d.Range, d.Color, d.Shadows }, 1, 5, #r + 1, r)
					elseif d:IsA("Sound") then
						table.move({ d.SoundId, d.Looped, d.Volume, d.RollOffMode, d.RollOffMinDistance, d.RollOffMaxDistance, d.SoundGroup or false, d.Playing }, 1, 8, #r + 1, r)
					elseif d:IsA("Attachment") then
						table.move({ d.WorldPosition }, 1, 1, #r + 1, r)
					elseif d:IsA("BillboardGui") then
						table.move({ d.Enabled, d.Size, d.MaxDistance, d.LightInfluence }, 1, 4, #r + 1, r)
					elseif d:IsA("ScreenGui") then
						table.move({ d.Enabled, d.DisplayOrder, d.ResetOnSpawn, d.ScreenInsets }, 1, 4, #r + 1, r)
					elseif d:IsA("TextLabel") then
						table.move({ d.Text, d.Font, d.TextColor3, d.TextTransparency, d.TextStrokeTransparency, d.TextStrokeColor3, d.TextScaled, d.TextSize, d.Position, d.Size, d.BackgroundTransparency }, 1, 11, #r + 1, r)
					elseif d:IsA("UIStroke") then
						table.move({ d.Color, d.Thickness, d.Transparency }, 1, 3, #r + 1, r)
					elseif d:IsA("UIScale") then
						table.move({ d.Scale }, 1, 1, #r + 1, r)
					end
					out[#out + 1] = r
				end
			end
			return out
		end
		local moments, instances, values, diffs, firstDiff = 0, 0, 0, 0, nil
		local function note(what) diffs += 1 firstDiff = firstDiff or what end
		local clock = 1000
		-- one moment: `set(who)` on both sides, the same clocks, one step each, then everything compared
		local function moment(name, dClock, dServer, set)
			moments += 1
			clock += dClock
			server.t += dServer
			for _, who in sides do
				if set then set(who) end
				_G.AC_T = who.T
				who.T.t = clock
				who.T.step()
			end
			local a, b = snap(sides[1]), snap(sides[2])
			if #a ~= #b then note(name .. ": " .. #a .. " instances before, " .. #b .. " after") end
			for i = 1, math.min(#a, #b) do
				instances += 1
				local ra, rb = a[i], b[i]
				for k = 1, math.max(#ra, #rb) do
					values += 1
					if ra[k] ~= rb[k] then note(string.format("%s: %s %s value %d: %s / %s", name, tostring(ra[1]), tostring(ra[2]), k, tostring(ra[k]), tostring(rb[k]))) end
				end
			end
			local da, db = sides[1].DC.debug(), sides[2].DC.debug()
			for k, v in da do
				values += 1
				if db[k] ~= v then note(string.format("%s: debug().%s %s / %s", name, k, tostring(v), tostring(db[k]))) end
			end
			values += 2
			if sides[1].T.sent ~= sides[2].T.sent then note(name .. ": BankDiamond sent " .. sides[1].T.sent .. " / " .. sides[2].T.sent) end
			local pa, pb = sides[1].pivots, sides[2].pivots
			if #pa ~= #pb or (pa[#pa] ~= pb[#pb]) then note(name .. ": put back " .. #pa .. " / " .. #pb .. " times, or to another spot") end
		end
		local function standAt(u, d) -- feet on the floor at (u, d)
			return function(who) who.root.CFrame = CFrame.new(O * Vector3.new(u, 3, -d)) end
		end
		moment("as built, in the lobby", 0, 0, nil)
		moment("0.37 s on", 0.37, 0.37, nil)
		moment("1.9 s on (the gates' other half)", 1.53, 1.53, nil)
		moment("7.3 s on", 5.4, 5.4, nil)
		moment("in the first bar: touched, the flash, back to the lobby door", 0.1, 0.1, standAt(-13, 40))
		moment("the flash still on", 0.1, 0.1, nil)
		moment("the flash over, still safe", 0.4, 0.4, standAt(-13, 40))
		moment("in the bar again after the safe time", 0.6, 0.6, standAt(-13, 40))
		moment("at the diamond: asks for it", 1.0, 1.0, standAt(-8, 66.5))
		moment("still there 0.3 s later: no second ask yet", 0.3, 0.3, nil)
		moment("still there 0.7 s later: asks again", 0.4, 0.4, nil)
		moment("the diamond given: RUN, the lamp, the alarm", 0.1, 0.1, function(who) who.attrs.BankDiamond = true end)
		moment("RUN 0.09 s in", 0.09, 0.09, nil)
		moment("RUN 1 s in", 0.91, 0.91, nil)
		moment("RUN fading (2.9 s)", 1.9, 1.9, nil)
		moment("RUN over", 0.2, 0.2, nil)
		moment("out of the building: the getaway", 0.5, 0.5, function(who) who.attrs.BankDiamond = nil who.attrs.MissionId = "bankjob" standAt(-13.5, 1)(who) end)
		moment("the getaway 20 s on", 20, 20, nil)
		moment("paid: the wait, 500 s to go", 0.5, 0.5, function(who) who.attrs.MissionId = nil who.attrs.BankReadyAt = server.t + 500 end)
		moment("the wait 61 s on", 61, 61, nil)
		moment("the camera beyond Near", 0.5, 0.5, function(who) who.T.cam.CFrame = FAR_CF end)
		moment("the camera back, the wait over", 0.6, 0.6, function(who) who.T.cam.CFrame = NEAR_CF who.attrs.BankReadyAt = nil end)
		moment("a second take, then dead", 1, 1, function(who) who.attrs.BankDiamond = true end)
		moment("dead while RUN shows", 0.2, 0.2, function(who) who.hum.Health = 0 end)
		moment("another quest's chase (not the bank's)", 1, 1, function(who) who.hum.Health = 100 who.attrs.BankDiamond = nil who.attrs.MissionId = "losethem" end)
		if _G.GB_ALARM_SELFTEST then
			-- (the comparison's own test: the disk side's item was moved 0.01 before the moments, so differences MUST be found)
			okB(diffs > 0, "SELF-TEST: the disk side's podium was moved 0.01 and no difference was found")
			lines[#lines + 1] = "SELF-TEST (_G.GB_ALARM_SELFTEST): the disk side's item moved 0.01 on purpose: " .. diffs .. " differences found; the first: " .. tostring(firstDiff)
		else
			okB(diffs == 0, diffs .. " differences; the first: " .. tostring(firstDiff))
		end
		okB(sides[1].T.sent == 2 and sides[2].T.sent == 2 and #sides[1].pivots == 2 and #sides[2].pivots == 2,
			string.format("the moments did not do what they say: asks %d / %d (2 expected), put back %d / %d (2 expected)", sides[1].T.sent, sides[2].T.sent, #sides[1].pivots, #sides[2].pivots))
		okB(instances > 0 and #snap(sides[2]) == #snap(sides[1]) and sides[2].DC.debug().place == "downtown", "nothing was compared, or the disk controller is not at Downtown")
		lines[#lines + 1] = string.format("before / after (%s against disk, Downtown): %d moments, %d instances a side (%d compared in all), %d values compared, %d differences",
			PRE_NAME, moments, #snap(sides[1]), instances, values, diffs)

		-- COST (printed, not judged): Lua per rendered frame on this PC, in edit mode on these stand-ins (no rendering, no
		-- physics): the frame function called `frames` times 1/60 s apart, the real clock round the loop.
		local function cost(who, frames, set)
			if set then set(who) end
			local t0 = os.clock()
			for _ = 1, frames do
				clock += 1 / 60
				server.t += 1 / 60
				_G.AC_T = who.T
				who.T.t = clock
				who.T.step()
			end
			return (os.clock() - t0) / frames * 1000
		end
		local function clean(cf)
			return function(who)
				who.attrs.BankDiamond, who.attrs.MissionId, who.attrs.BankReadyAt = nil, nil, nil
				who.hum.Health = 100
				who.root.CFrame = CFrame.new(O * Vector3.new(-13.5, 3, -25))
				who.T.cam.CFrame = cf
			end
		end
		-- a third side: the disk controller on a BankHeist with three places (Downtown + two pretend ones 500 and 900 east)
		local threeBH = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
		for i, x in { 500, 900 } do
			local part = Instance.new("Part")
			part.Name = "Cost" .. i
			part.Anchored = true
			part.CFrame = O * CFrame.new(x, 0, 0)
			part.Parent = stand
			threeBH.add({ id = "cost" .. i, kind = "bank", name = "COST", root = stand, path = { part.Name }, mark = part.Position })
		end
		local three = person("three")
		three.root.CFrame = CFrame.new(O * Vector3.new(-13.5, 3, -25))
		three.DC, three.T, three.holder = makeController(threeBH, { camCF = NEAR_CF, src = newSrc, player = three.player, now = now })
		local N = 1500
		local AWAY = O * CFrame.new(0, 8, 5000) -- beyond Near of every place
		local nearOld, nearNew, nearThree = cost(sides[1], N, clean(NEAR_CF)), cost(sides[2], N, clean(NEAR_CF)), cost(three, N, clean(NEAR_CF))
		local farOld, farNew, farThree = cost(sides[1], N, clean(AWAY)), cost(sides[2], N, clean(AWAY)), cost(three, N, clean(AWAY))
		-- (the disk controller before it has built anything: a new one that starts away from every place)
		local idle1 = person("idle1")
		idle1.DC, idle1.T, idle1.holder = makeController(newBH, { camCF = AWAY, src = newSrc, player = idle1.player, now = now })
		local idle3 = person("idle3")
		idle3.DC, idle3.T, idle3.holder = makeController(threeBH, { camCF = AWAY, src = newSrc, player = idle3.player, now = now })
		local idleNew, idleThree = cost(idle1, N, nil), cost(idle3, N, nil)
		okB(#idle1.holder:GetDescendants() == 0 and idle1.DC.debug().place == nil and #idle3.holder:GetDescendants() == 0, "away from every place the disk controller built something")
		lines[#lines + 1] = string.format("COST, Lua ms per frame (%d frames each): in the bank, beams on: %s %.4f, disk %.4f (its places), %.4f (+ 2 pretend places)", N, PRE_NAME, nearOld, nearNew, nearThree)
		lines[#lines + 1] = string.format("  beyond Near, built and hidden: %s %.4f, disk %.4f (its places), %.4f (+ 2 pretend places); nothing built yet: disk %.4f (its places), %.4f (+ 2 pretend places)",
			PRE_NAME, farOld, farNew, farThree, idleNew, idleThree)
		for _, who in { three, idle1, idle3 } do who.root:Destroy() end
		for _, who in sides do who.root:Destroy() end
	end)
	okB(okRun, "the part stopped on an error: " .. tostring(err))
end
local nProof = n - nProof0
lines[#lines + 1] = string.format("BEFORE / AFTER: checks %d, fails %d", nProof, #fails - fProof0)

-----------------------------------------------------------------------------------------------------------------------
-- ITEMS (v8c): each bank's own item on its podium, drawn by the real controller at the bank's own frame
-----------------------------------------------------------------------------------------------------------------------
local nItems0, fItems0 = n, #fails
local itemChecks = nil -- (v9) one place's item, checked: set in the part below, used by it for the banks and by STORE
do
	local function okI(c, what) ok(c, "items: " .. what) end
	local okRun, err = pcall(function()
		attrs.BankDiamond, attrs.MissionId = nil, nil
		hum.Health = 100
		local clockSrc, clocks = sameClock(patched)
		okI(clocks >= 3, "the server clock was patched " .. clocks .. " times (3+ expected)")
		local CAPS = { diamond = 8, chips = 8, pearl = 6, cashbag = 6, goldbar = 6, ringbox = 6, -- parts (v9: + the stores' three)
			torch = 8, snowflake = 8, core = 8, lucky7 = 6, surfboard = 6, fish = 6, phone = 6, skis = 6, compass = 6 } -- (v10: the banks' 8 at most, the stores' 6)
		local NOT_ITEM = { Beam = true, Emitter = true, EmitterLens = true, Podium = true }
		local diamondLight = nil -- { Brightness, Range } of Downtown's
		local kinds = {}
		-- (v9: the loop's body as a function, so the stores' items get the very same checks. okI = the caller's counter;
		-- prepare(BHi) = optional, to add a pretend place to this item's own copy of BankHeist before it is looked up.
		-- Returns what it drew, for the caller's own checks.)
		itemChecks = function(ix, id, okI, prepare)
			local BHi = assert(loadstring(bhSrc, "=BankHeist(disk)"))()
			if prepare then prepare(BHi) end
			local Pl = BHi.place(id)
			okI(Pl ~= nil, id .. ": BankHeist has no such place")
			if not Pl then return nil end
			local kind = Pl.item.kind
			kinds[id] = kind
			local Oi = BHi.origin(Pl)
			local where = "its frame part in the place"
			if not Oi then
				-- (not built: a stand-in frame part, parented nowhere, 500 studs a bank east of Downtown's)
				local part = Instance.new("Part")
				part.Name = "ItemOrigin_" .. id
				part.Anchored = true
				part.CFrame = O * CFrame.new(500 * ix, 0, 0) * CFrame.Angles(0, math.pi / 2 * ix, 0)
				part.Parent = stand
				Pl.root, Pl.path = stand, { part.Name }
				Oi = part.CFrame
				where = "NOT BUILT: a stand-in frame part"
			end
			local server = { t = math.floor(workspace:GetServerTimeNow()) + 0.5 }
			local DCi, Ti, hi = makeController(BHi, { camCF = Oi * CFrame.new(0, 8, -40), src = clockSrc, now = function() return server.t end })
			local clock = Ti.t
			local function step(dClock, dServer)
				clock += dClock
				server.t += dServer
				_G.AC_T = Ti
				Ti.t = clock
				Ti.step()
			end
			step(0.1, 0.1)
			local fx = hi:FindFirstChild("BankHeistFx")
			okI(fx ~= nil and DCi.debug().place == id and DCi.debug().ready == true, string.format("%s: not drawn or not on offer (place %s, ready %s)", id, tostring(DCi.debug().place), tostring(DCi.debug().ready)))
			if not fx then return nil end
			local parts, lights, odd = {}, {}, {}
			for _, d in fx:GetChildren() do
				if d:IsA("BasePart") and not NOT_ITEM[d.Name] then
					parts[#parts + 1] = d
					local plain = (d.ClassName == "Part" or d.ClassName == "CornerWedgePart") and d.Anchored and not d.CanCollide and not d.CanTouch and not d.CanQuery and not d.CastShadow
						and d.Material ~= Enum.Material.Neon and d.Material ~= Enum.Material.ForceField
						and (not d:IsA("Part") or (d.TopSurface == Enum.SurfaceType.Smooth and d.BottomSurface == Enum.SurfaceType.Smooth))
					for _, c in d:GetChildren() do
						if c:IsA("PointLight") then
							lights[#lights + 1] = c
						elseif not (c:IsA("SpecialMesh") and c.MeshType == Enum.MeshType.Sphere and c.TextureId == "" and c.MeshId == "") then
							plain = false -- (a decal, texture, gui, file mesh, another light: none belongs on an item)
						end
					end
					if not plain then odd[#odd + 1] = d.Name end
				end
			end
			okI(CAPS[kind] ~= nil and #parts >= 1 and #parts <= (CAPS[kind] or 0), string.format("%s: its item \"%s\" has %d parts (the cap: %s)", id, tostring(kind), #parts, tostring(CAPS[kind])))
			okI(#odd == 0, string.format("%s: item parts that are not plain, anchored, untouchable and shadowless: %s", id, table.concat(odd, ", ")))
			local light = lights[1]
			okI(#lights == 1 and light.Shadows == false, string.format("%s: %d lights on its item (one, without shadows)", id, #lights))
			if id == "downtown" and light then diamondLight = { light.Brightness, light.Range } end
			okI(light ~= nil and diamondLight ~= nil and light.Brightness <= diamondLight[1] + 1e-6 and light.Range <= diamondLight[2] + 1e-6,
				string.format("%s: its item's light (brightness %s, range %s) is brighter or reaches further than the diamond's (%s, %s)", id, tostring(light and light.Brightness), tostring(light and light.Range),
					tostring(diamondLight and diamondLight[1]), tostring(diamondLight and diamondLight[2])))
			-- on offer: seen, lit; where it is about the podium's spot (bank frame: du, dy, dd from the spot)
			local Dm = Pl.Diamond
			local spot = BHi.toWorld(Oi, Dm.u, Dm.y, Dm.d)
			local function box()
				local e = { u0 = math.huge, u1 = -math.huge, y0 = math.huge, y1 = -math.huge, d0 = math.huge, d1 = -math.huge, far = 0 }
				for _, p in parts do
					local c = Oi:PointToObjectSpace(p.Position) - Oi:PointToObjectSpace(spot)
					local cf = Oi:ToObjectSpace(p.CFrame)
					local ex = math.abs(cf.XVector.X) * p.Size.X / 2 + math.abs(cf.YVector.X) * p.Size.Y / 2 + math.abs(cf.ZVector.X) * p.Size.Z / 2
					local ey = math.abs(cf.XVector.Y) * p.Size.X / 2 + math.abs(cf.YVector.Y) * p.Size.Y / 2 + math.abs(cf.ZVector.Y) * p.Size.Z / 2
					local ez = math.abs(cf.XVector.Z) * p.Size.X / 2 + math.abs(cf.YVector.Z) * p.Size.Y / 2 + math.abs(cf.ZVector.Z) * p.Size.Z / 2
					e.u0, e.u1 = math.min(e.u0, c.X - ex), math.max(e.u1, c.X + ex)
					e.y0, e.y1 = math.min(e.y0, c.Y - ey), math.max(e.y1, c.Y + ey)
					e.d0, e.d1 = math.min(e.d0, -c.Z - ez), math.max(e.d1, -c.Z + ez)
					e.far = math.max(e.far, math.sqrt(c.X * c.X + c.Z * c.Z))
				end
				return e
			end
			local seen, lit = 0, light ~= nil and light.Enabled
			for _, p in parts do if p.Transparency < 1 then seen += 1 end end
			okI(seen == #parts and lit, string.format("%s: on offer, %d of its item's %d parts are seen, its light on: %s", id, seen, #parts, tostring(lit)))
			local e0 = box()
			-- (the diamond: its point 1.43 under the spot, bobbing 0.12; a body reaches Diamond.reach from the spot)
			okI(e0.far <= 1.2 and e0.y0 >= -1.6 and e0.y1 <= 1.4 and e0.u1 - e0.u0 <= 3 and e0.d1 - e0.d0 <= 3,
				string.format("%s: its item is not about the podium's spot: part middles up to %.2f from its upright line, box y %.2f .. %.2f, %.2f x %.2f across", id, e0.far, e0.y0, e0.y1, e0.u1 - e0.u0, e0.d1 - e0.d0))
			-- turning slowly, as one rigid piece: a second on
			local was = {}
			for k, p in parts do was[k] = p.CFrame end
			step(1, 1)
			local turned, rigid = 0, 0
			for k, p in parts do
				local _, angle = (was[k]:ToObjectSpace(p.CFrame)).Rotation:ToAxisAngle()
				turned = math.max(turned, math.abs(angle))
				for j = k + 1, #parts do
					rigid = math.max(rigid, math.abs((was[k].Position - was[j].Position).Magnitude - (p.Position - parts[j].Position).Magnitude))
				end
			end
			okI(turned >= 0.2 and turned <= 1.0 and rigid <= 1e-3, string.format("%s: in one second its item turns %.3f rad (want 0.2 .. 1.0: slowly) and its parts shift %.5f against each other (want one rigid piece)", id, turned, rigid))
			-- not on offer: the wait, then carried
			attrs[Pl.readyAttr] = server.t + 100
			step(0.1, 0.1)
			local hidden = 0
			for _, p in parts do if p.Transparency == 1 then hidden += 1 end end
			okI(hidden == #parts and light ~= nil and light.Enabled == false and DCi.debug().ready == false, string.format("%s: while the job waits %d of %d item parts are unseen, its light on: %s", id, hidden, #parts, tostring(light and light.Enabled)))
			attrs[Pl.readyAttr] = nil
			step(0.1, 0.1)
			local back = 0
			for _, p in parts do if p.Transparency < 1 then back += 1 end end
			attrs.BankDiamond = true
			step(0.1, 0.1)
			hidden = 0
			for _, p in parts do if p.Transparency == 1 then hidden += 1 end end
			okI(back == #parts and hidden == #parts and light ~= nil and light.Enabled == false, string.format("%s: back on offer %d of %d parts seen; carried, %d unseen, its light on: %s", id, back, #parts, hidden, tostring(light and light.Enabled)))
			attrs.BankDiamond = nil
			step(0.1, 0.1)
			local g = pg:FindFirstChild("BankAlarmRun")
			while g do g:Destroy() g = pg:FindFirstChild("BankAlarmRun") end
			-- a new bank's item is its own
			local gems = 0
			for _, p in parts do if p.Name == "Diamond" then gems += 1 end end
			okI((id == "downtown") == (kind == "diamond") and (gems == #parts) == (id == "downtown"), string.format("%s: its item is \"%s\" with %d parts named Diamond of %d (Downtown alone has the diamond)", id, tostring(kind), gems, #parts))
			-- what it is, for the report
			local seenNames, list = {}, {}
			for _, p in parts do
				local key = string.format("%s %s%s %.2f x %.2f x %.2f, %s (%d, %d, %d)%s", p.Name:gsub("%d+$", ""), if p:IsA("Part") then p.Shape.Name else p.ClassName, if p:FindFirstChildOfClass("SpecialMesh") then " as an ellipsoid" else "",
					p.Size.X, p.Size.Y, p.Size.Z, p.Material.Name, math.round(p.Color.R * 255), math.round(p.Color.G * 255), math.round(p.Color.B * 255), if p.Reflectance > 0 then string.format(" reflectance %.2f", p.Reflectance) else "")
				if not seenNames[key] then
					seenNames[key] = 0
					list[#list + 1] = key
				end
				seenNames[key] += 1
			end
			for k, key in list do list[k] = seenNames[key] .. " x " .. key end
			lines[#lines + 1] = string.format("ITEM %s \"%s\" (%s): %d parts (cap %s), %d instances in all with its light; box about the podium's spot: %.2f x %.2f across, y %.2f .. %.2f; turns %.2f rad/s; light brightness %g, range %g, colour (%d, %d, %d), no shadows",
				id, tostring(kind), where, #parts, tostring(CAPS[kind]), #fx:GetDescendants() - (DCi.debug().emitters * 5 / 4) - 6, e0.u1 - e0.u0, e0.d1 - e0.d0, e0.y0, e0.y1, turned,
				if light then light.Brightness else 0 / 0, if light then light.Range else 0 / 0, if light then math.round(light.Color.R * 255) else 0, if light then math.round(light.Color.G * 255) else 0, if light then math.round(light.Color.B * 255) else 0)
			for _, key in list do lines[#lines + 1] = "    " .. key end
			-- (printed, not judged) the whole place drawn, beams on: Lua per frame on this PC, on these stand-ins
			local slotsHere = DCi.debug().emitters / 4
			local c0 = os.clock()
			for _ = 1, 600 do step(1 / 60, 1 / 60) end
			lines[#lines + 1] = string.format("    its course as drawn: %d beam rods + %d housing parts (%d lasers); %.4f ms of Lua a frame (600 frames, beams on, the item turning)",
				slotsHere, DCi.debug().emitters, #Pl.Lasers, (os.clock() - c0) / 600 * 1000)
			return { BH = BHi, place = Pl, origin = Oi, holder = hi, DC = DCi, T = Ti, parts = #parts, slots = slotsHere, kind = kind }
		end
		for ix, id in { "downtown", "jackpot", "coral", "neon", "summit", "halo" } do -- (v10: + Neon Harbor's, Summit City's; HALO ROBBERY 2026-11-25: + Halo City's)
			itemChecks(ix, id, okI, nil)
		end
		okI(kinds.downtown == "diamond" and kinds.jackpot == "chips" and kinds.coral == "pearl" and kinds.neon == "torch" and kinds.summit == "snowflake" and kinds.halo == "core", -- (HALO ROBBERY 2026-11-25: + core)
			string.format("the five banks' items are %s / %s / %s / %s / %s (want diamond / chips / pearl / torch / snowflake)", tostring(kinds.downtown), tostring(kinds.jackpot), tostring(kinds.coral), tostring(kinds.neon), tostring(kinds.summit)))
	end)
	okI(okRun, "the part stopped on an error: " .. tostring(err))
	attrs.BankDiamond, attrs.MissionId, attrs.BankReadyAt, attrs.BankReadyAt_jackpot, attrs.BankReadyAt_coral = nil, nil, nil, nil, nil
	attrs.BankReadyAt_halo = nil -- (HALO ROBBERY 2026-11-25)
end
local nItems = n - nItems0
lines[#lines + 1] = string.format("ITEMS (v8c): checks %d, fails %d", nItems, #fails - fItems0)

-----------------------------------------------------------------------------------------------------------------------
-- STORE (v9): each course of the store kit, drawn by the real controller: its item, its effects, its alarm lamp
-----------------------------------------------------------------------------------------------------------------------
local nStore0, fStore0 = n, #fails
do
	local function okS(c, what) ok(c, "store: " .. what) end
	local okRun, err = pcall(function()
		attrs.BankDiamond, attrs.MissionId = nil, nil
		hum.Health = 100
		okS(type(itemChecks) == "function" and type(BH.Store) == "table" and type(BH.lamp) == "function", "ITEMS did not run, or this BankHeist has no Store kit / lamp()")
		if type(itemChecks) ~= "function" or type(BH.Store) ~= "table" then return end
		local K = BH.Store
		-- a bank's lamp is what it was: its hall's middle, 9 up, range 44
		local bu, by, bd, br = BH.lamp(BH.place())
		okS(bu == (H.u0 + H.u1) / 2 and by == 9 and bd == (H.d0 + H.d1) / 2 and br == 44 and BH.place().Lamp == nil and A.Lamp.Range == 44, "BankHeist.lamp(Downtown) is not its hall's middle, 9 up, range 44")
		local used = {}
		for _, P in BH.Places do
			if P.course then used[P.course] = P.id end
		end
		local names = {}
		for name in K.Courses do names[#names + 1] = name end
		table.sort(names)
		okS(#names >= 3 and used.minimart == "downtown1", "the store kit has " .. #names .. " courses (3 expected), or the list's downtown1 does not have \"minimart\"")
		local seenKinds = {}
		for i, name in names do
			local id = used[name] or ("course_" .. name)
			local res = itemChecks(3 + i, id, okS, if used[name] then nil else function(BHi)
				-- (a pretend store with this course on this item's own copy of BankHeist; its frame part is not there, so
				-- the item's check stands one in, parented nowhere)
				BHi.add({ id = id, kind = "store", name = "COURSE " .. name, root = stand, path = { "NoFramePart_" .. name }, mark = Vector3.zero, course = name })
			end)
			okS(res ~= nil, name .. ": its store was not drawn")
			if res then
				local Pl, Oi, BHi = res.place, res.origin, res.BH
				seenKinds[res.kind] = (seenKinds[res.kind] or 0) + 1
				-- (v10: a store on its own floor: its floor's tables, BankHeist.Store.Floors, in place of the kit's)
				local FLi = if Pl.floor then BHi.Store.Floors[Pl.floor] else nil
				local KIT = FLi or BHi.Store
				okS(res.kind == K.Courses[name].item and res.kind ~= "diamond" and Pl.kind == "store" and Pl.Hall == KIT.Hall, string.format("%s: its item is \"%s\", the course's \"%s\"; or it is not on its floor (the store kit's, or its own)", name, tostring(res.kind), tostring(K.Courses[name].item)))
				-- its effects: a rod and four housing parts a beam slot, the item's parts and its light, the anchor with the
				-- countdown (gui + label), the lamp's Attachment with its light and the Sound, and the folder itself
				-- (+ the sphere mesh in each of the item's rounded parts)
				local meshes = 0
				for _, d in res.holder:GetDescendants() do
					if d:IsA("SpecialMesh") then meshes += 1 end
				end
				local want = res.slots * 5 + 8 + res.parts + meshes
				okS(#res.holder:GetDescendants() == want, string.format("%s: %d instances drawn, expected %d (%d beam slots, %d item parts, %d sphere meshes)", name, #res.holder:GetDescendants(), want, res.slots, res.parts, meshes))
				-- the alarm lamp: where BankHeist.lamp says, its own range, no shadows; the Sound on it
				local lampAt = res.holder:FindFirstChild("Alarm", true)
				local light = lampAt and lampAt:FindFirstChildOfClass("PointLight")
				local sound = lampAt and lampAt:FindFirstChildOfClass("Sound")
				local lu, ly, ld, lr = BHi.lamp(Pl)
				local SH = Pl.Hall
				local KL = (FLi and FLi.Lamp) or K.Lamp
				okS(Pl.Lamp == KIT.Lamp and lu == KL.u and ly == KL.y and ld == KL.d and lr == KL.Range and lr < A.Lamp.Range, name .. ": BankHeist.lamp(a store) is not its floor's Lamp")
				okS(lampAt ~= nil and lampAt:IsA("Attachment") and (lampAt.WorldPosition - BHi.toWorld(Oi, lu, ly, ld)).Magnitude < 1e-3
					and (lampAt.WorldPosition - BHi.toWorld(Oi, (SH.u0 + SH.u1) / 2, 9, (SH.d0 + SH.d1) / 2)).Magnitude > 1,
					name .. ": the alarm lamp does not hang where BankHeist.lamp says (or it hangs in its hall's middle, 9 up, as a bank's)")
				okS(light ~= nil and near(light.Range, lr, 1e-4) and light.Shadows == false and light.Enabled == false, string.format("%s: the alarm lamp's range is %s (BankHeist.lamp: %g), or it casts shadows / is lit with nothing carried", name, tostring(light and light.Range), lr))
				okS(sound ~= nil and sound.SoundId == "rbxassetid://7041558418" and near(sound.RollOffMinDistance, 12) and near(sound.RollOffMaxDistance, 60) and sound.Playing == false, name .. ": the alarm's Sound is not on the lamp's Attachment")
				-- carrying: the lamp lit at its own range, the alarm sounding; then off again
				local Ti = res.T
				attrs.BankDiamond = true
				local lit, range, sounding = false, 0, false
				local okStep = pcall(function()
					-- (two more frames of this store's own controller: carrying, then not)
					_G.AC_T = Ti
					Ti.t += 0.1
					Ti.step()
					lit, range, sounding = light ~= nil and light.Enabled, if light then light.Range else 0, res.DC.debug().alarmSound == true
					attrs.BankDiamond = nil
					Ti.t += 0.1
					Ti.step()
				end)
				attrs.BankDiamond = nil
				okS(okStep and lit and near(range, lr, 1e-4) and sounding and light ~= nil and light.Enabled == false, string.format("%s: carrying, the lamp is lit %s at range %s (want %g), the alarm sounding %s; or it stays lit after", name, tostring(lit), tostring(range), lr, tostring(sounding)))
				local g = pg:FindFirstChild("BankAlarmRun")
				while g do g:Destroy() g = pg:FindFirstChild("BankAlarmRun") end
				lines[#lines + 1] = string.format("STORE course %s (place %s): %d instances drawn (%d beam slots, %d item parts); alarm lamp at u %g, %g up, d %g, range %g (a bank's: its hall's middle, 9 up, 44)", name, id, want, res.slots, res.parts, lu, ly, ld, lr)
			end
		end
		okS(seenKinds.cashbag == 1 and seenKinds.goldbar == 1 and seenKinds.ringbox == 1, "the three stores' items are not cashbag / goldbar / ringbox, one each")
	end)
	okS(okRun, "the part stopped on an error: " .. tostring(err))
	attrs.BankDiamond, attrs.MissionId = nil, nil
	for k in attrs do attrs[k] = nil end
end
local nStore = n - nStore0
lines[#lines + 1] = string.format("STORE (v9, counted apart): checks %d, fails %d", nStore, #fails - fStore0)

-- clean up: everything made here goes; nothing left in the place, CoreGui or the camera
for _, h in holders do h:Destroy() end
stand:Destroy()
for _, g in extraGuis do g:Destroy() end
pg:Destroy()
group:Destroy()
_G.AC_T = nil
local fxAfter = 0
for _, c in workspace:GetChildren() do
	if c.Name == "BankHeistFx" then fxAfter += 1 end
end
ok(fxAfter == fxBefore, "a BankHeistFx folder was left in Workspace")
ok(CoreGui:FindFirstChild("AlarmCheck_PlayerGui") == nil and CoreGui:FindFirstChild("BankAlarmRun", true) == nil, "something left in CoreGui")
ok(workspace.CurrentCamera == cam0 and cam0.CFrame == camCF0 and cam0.CameraType == camType0, "the user's camera moved")
lines[#lines + 1] = string.format("DOWNTOWN (the checks from before v8a): checks %d", n - nPlaces - nProof - nItems - nStore)
lines[#lines + 1] = string.format("THE BANKS' PARTS (Downtown, places, before / after, items: what this check had before v9): checks %d", n - nStore)
return table.concat(lines, "\n") .. "\nchecks " .. n .. ", fails " .. #fails .. "\n" .. table.concat(fails, "\n")
