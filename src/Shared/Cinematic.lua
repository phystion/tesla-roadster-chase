--[[
	Cinematic.lua (client presentation, owned by the world agent)

	The premiere, staged in the real map, in four shots:
	  1 Establish  0.0-3.2   crane down over the waiting crowd, spotlights sweeping
	  2 Presenter  3.2-6.55  medium shot, "Ladies and gentlemen... the all-new Roadster!" (the
	                         user's recording since 2026-10-25, timed to its words: see LINE_AT)
	  3 Reveal     6.55-9.95 curtains open on an EMPTY spinning platform; lights snap onto it
	  4 Cops       9.95-13.75 (COPS, 2026-10-23, user: "make the last scene instead of what it is
	                         now cops playing sound "127714289075929" - a siren sound, come out
	                         flying with the jets under them and speed off past camera as we hear
	                         the engine go past the camera as they speed fast"): six police
	                         cruisers in two waves (four on Low graphics; 2026-10-25, user: "add
	                         more cop cars") (Shared/PoliceCar, the in-game model) lift off from behind
	                         the stage on their jets, lightbars flashing, sirens wailing (they
	                         start under the end of the reveal), fly out over the stage and the
	                         crowd and blast past a low camera behind the crowd, then away over
	                         the plaza. The camera never moves; its aim follows the pack with a
	                         soft limit, so they sweep out of frame. Sirens, engines, jets and a
	                         whoosh per cruiser come from IntroAudio (doppler from the real
	                         closing speed). The picture fades to black over the last 0.9 s; the
	                         caller hands off at IntroExit with the chase camera.
	  (Shock      cut: RAGE = false; user 2026-10-23: "remove very last scene where man gets
	              angry and instead have cops come out". It was the push-in on the presenter's
	              RAGE (the rage yell + the tea-kettle whistle from IntroAudio at RAGE_AT; user
	              2026-10-21: "make him rage ... and tea kettle sound on top"), ending RAGE_HOLD
	              after the rage. Its code stays: RAGE = true brings it back (and ends there).)
	  (5 Getaway  cut: GETAWAY = false; user: "end it right after the 2nd time the guy speaks".
	              The getaway code below stays for a revival.)

	  local director = Cinematic.new({ui =, camera =, config =, visuals =, showroom =})
	  director:play(onDone)   -- onDone("finished" | "skipped") exactly once
	  director:skip()         -- fast fade to black (left covering the screen), then onDone("skipped")
	  director:cancel()       -- stop with no callback and remove the set and replicas
	  director:isPlaying() -> bool
	  director:handoff() -> {spawn = CFrame, camera = CFrame, fov = number}
	  director:prepare()      -- optional: resolve the map and build the set ahead of play (yields)
	  director:duration() -> seconds of the cut; director:realDuration() -> real seconds (Cinematic.Rate, x1 in Natural)
	  director:pose(t)        -- render the frame at t without playing (previews, tests)
	  director:destroy()

	The stage set is client-built and placed at workspace.Map.Venue.StageAnchor. The anchor
	is the centre of the stage deck at ground level, its LookVector toward the audience; the
	set needs about 120 x 100 studs (stage behind the anchor, crowd and lights up to 55 studs
	in front), with a clear lane from the stage's right side (the anchor's -RightVector) out
	to the street. The getaway ends exactly on the PlayerSpawn part IntroExit. Missing parts
	fall back to sensible spots. After "finished" the set and replicas stay frozen on the
	last frame until cancel() (call it once your fade covers the screen) or 6 s pass.

	The director owns one BindToRenderStep binding and a token; finish, skip and cancel
	release both, so stale frames and delayed callbacks exit. The set is reset after every
	play, so a replay looks identical. UI calls are dot-calls (ui.subtitle(text, speaker),
	ui.titleCard(title, subtitle, seconds), ui.fade(alpha, seconds), ui.showIntro()), each
	pcall'd and optional. MenuController sets LocalPlayer.ClientMode = "Intro" around play().
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Cinematic = {}
Cinematic.__index = Cinematic
-- The premiere's people as dressed R15 avatars (Shared/IntroCast, 2026-11-05); without it the part people below stay.
local IntroCast = nil
do
	local m = script.Parent:FindFirstChild("IntroCast")
	if m then
		local ok, cast = pcall(require, m)
		IntroCast = if ok then cast else nil
	end
end

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C = Color3.fromRGB
local PI, TAU = math.pi, math.pi*2
local sin, cos, abs, floor, min, max, clamp = math.sin, math.cos, math.abs, math.floor, math.min, math.max, math.clamp
local MAT = Enum.Material
local SHAPE = Enum.PartType
local IDENTITY = CFrame.identity
local VERTICAL = ANG(0, 0, PI/2) -- turns a cylinder's axis (X) upright
local SIDES = {{"L", -1}, {"R", 1}}
local SIDE_LIST = {-1, 1}
local EMPTY = {}
local UP = V3(0, 1, 0)

-- The presenter's line is the user's recording (2026-10-25, user: "use "88287541526348" for the
-- intro ladies and gentlemen ... voiceline instead of the ai generated one. make sure animation
-- and text and scene length matches"; IntroAudioConfig.Voice[1]). Measured from the file
-- (3.32 s): "Ladies and gentlemen" 0.06-1.06 s, "the" 1.21-1.46, "all-new" 1.60-2.30,
-- "Roadster!" 2.35-2.98 ("ROAD" at 2.40). The crowd erupts on "Roadster" and the reveal cuts in
-- 0.12 s after the last word (0.57 s was too long, user: "the all new roadster cuts a little
-- late"). The presenter shot is 0.15 s longer than with the text-to-speech line, so every beat
-- from the reveal on runs LATER s later.
-- A new recording needs LINE_ROADSTER / LINE_END re-measured (its waveform; see CLAUDE.md).
local LINE_AT = 3.45 -- the line starts: subtitle up, the recording plays
local LINE_ROADSTER = LINE_AT + 2.40 -- "ROAD-ster": the crowd erupts
local LINE_END = LINE_AT + 2.98 -- the last word ends
local REVEAL_AT = LINE_END + 0.12 -- the cut to the reveal (6.4 with the text-to-speech line)
local LATER = REVEAL_AT - 6.4

local SHOTS = {
	{name = "Establish", t0 = 0, t1 = 3.2},
	{name = "Presenter", t0 = 3.2, t1 = REVEAL_AT},
	{name = "Reveal", t0 = REVEAL_AT, t1 = 9.8 + LATER},
	{name = "Shock", t0 = 9.8 + LATER, t1 = 12 + LATER},
	{name = "Getaway", t0 = 12 + LATER},
}
Cinematic.Shots = SHOTS
local RUN_AT = 12 + LATER
local BURN = 0.55 -- seconds of wheelspin before the car launches
local SWING_AT = RUN_AT + 2.0 -- second getaway camera: the swing in behind the car
local GETAWAY = false -- the getaway shot is cut (see the header)
-- the Shock scene (the presenter's rage) is cut; true brings it back and the intro ends on it
local RAGE = false
local RAGE_AT, RAGE_LEN, RAGE_HOLD = 10.05 + LATER, 1.91, 0.7 -- rage start, fallback length, beat after it
-- the last scene: the police fly out from behind the stage past a low camera (header, shot 4)
local COPS = true
local COPS_AT = 9.8 + LATER -- the cut from the reveal
local COPS_LEN = 3.8 -- then the intro ends (the picture fades over the last PICTURE_FADE s)
local PICTURE_FADE = 0.9 -- the picture fades to black over the intro's last seconds
-- The premiere plays this much faster than it's cut (11-07, user: "make the intro animation play a little faster"): its clock
-- (Cinematic:_step), so every pose, cue and subtitle with it; IntroAudio reads the clock (Cinematic.rateAt / realBetween / advance) for
-- where each sound starts and how long its fades last, and plays every sound at its own speed (as before the speed-up, no pitch shifter).
-- Every time in this file stays the cut's time, Cinematic:duration() too; the real run is Cinematic:realDuration(). 1 = as cut.
Cinematic.Rate = 1.12
local RATE = Cinematic.Rate
-- ...except the presenter's shot, which runs at x1 (11-07 later: the boss's voice and the first sounds "sound so weird", "i dont think its
-- what it used to be", through the pitch shifters; asked, the user: "Yes, fix it"): his recording plays at its own speed with no pitch shifter
-- and still lands on LINE_AT / LINE_ROADSTER / LINE_END (his mouth, the subtitle, the cheer). The clock's speed changes exactly on that
-- shot's two cuts (SHOTS[2]: 3.2 and REVEAL_AT), so nobody sees it. Windows of the cut's time { from, to } that run at x1, in order, apart:
Cinematic.Natural = {{SHOTS[2].t0, SHOTS[2].t1}}
local NATURAL = Cinematic.Natural

-- The clock's speed at the cut's time t: 1 inside a Natural window, RATE elsewhere.
function Cinematic.rateAt(t: number): number
	for _, w in NATURAL do
		if t >= w[1] and t < w[2] then return 1 end
	end
	return RATE
end

-- The cut's time `real` seconds after the cut's time t (the speed changes exactly on a window's edge).
function Cinematic.advance(t: number, real: number): number
	for _ = 1, 2*#NATURAL + 2 do
		if real <= 0 then return t end
		local r = Cinematic.rateAt(t)
		local edge = math.huge
		for _, w in NATURAL do
			if w[1] > t then edge = min(edge, w[1]) end
			if w[2] > t then edge = min(edge, w[2]) end
		end
		local need = (edge - t)/r
		if need >= real then return t + real*r end
		real -= need
		t = edge
	end
	return t + max(real, 0)*Cinematic.rateAt(t)
end

-- Real seconds between the cut's times a and b.
function Cinematic.realBetween(a: number, b: number): number
	if b <= a then return 0 end
	local real = (b - a)/RATE
	for _, w in NATURAL do
		local lo, hi = max(a, w[1]), min(b, w[2])
		if hi > lo then real += (hi - lo)*(1 - 1/RATE) end
	end
	return real
end
-- Matches the gameplay chase camera (CameraController DIST/HEIGHT/FOCUS_UP) at a standstill.
local FINAL_EYE, FINAL_AIM, FINAL_FOV = V3(0, 4.0, 12.5), V3(0, 1.6, -10), 70
Cinematic.FinalCamera = {eye = FINAL_EYE, aim = FINAL_AIM, fov = FINAL_FOV}

-- Stage cues (seconds)
local CHEER_AT, CHEER_UNTIL, RECOIL_AT = LINE_ROADSTER, 8.65 + LATER, 9.0 + LATER
local CURTAIN_AT, CURTAIN_TIME = 6.9 + LATER, 1.8
local SNAP_AT = 8.0 + LATER

local CUES = {
	{LINE_AT, "subtitle", "Ladies and gentlemen... the all-new Roadster!", "Presenter"},
	{REVEAL_AT - 0.1, "subtitle", nil},
}
-- For Shared/IntroAudio (sound pass + voice-over, cued from the same clock).
Cinematic.Cues = CUES
function Cinematic:beats()
	return {start = 0, line1 = CUES[1][1], cheer = CHEER_AT, cheerEnd = CHEER_UNTIL, curtain = CURTAIN_AT,
		curtainTime = CURTAIN_TIME, snap = SNAP_AT, recoil = RECOIL_AT, shock = SHOTS[4].t0,
		rage = RAGE_AT, rageEnd = self.rageEnd or (RAGE_AT + RAGE_LEN),
		cops = COPS_AT, copsEnd = COPS_AT + COPS_LEN,
		run = RUN_AT, burn = BURN, launch = RUN_AT + BURN, swing = SWING_AT, total = self.total}
end

-- Which optional scenes play ("Shock" = the presenter's rage, "Cops" = the police fly-out,
-- "Getaway"): IntroAudio schedules a cue with a `scene` only while its scene is on.
function Cinematic:sceneOn(name)
	if name == "Shock" then return RAGE end
	if name == "Cops" then return COPS and not RAGE and not GETAWAY end
	if name == "Getaway" then return GETAWAY end
	return true
end

local function lerp(a, b, t) return a + (b - a)*t end
local function smooth(t) t = clamp(t, 0, 1); return t*t*(3 - 2*t) end
local function smoother(t) t = clamp(t, 0, 1); return t*t*t*(t*(t*6 - 15) + 10) end
local function sine(t) t = clamp(t, 0, 1); return 0.5 - 0.5*cos(t*PI) end
local function cubic(t)
	t = clamp(t, 0, 1)
	if t < 0.5 then return 4*t*t*t end
	local f = -2*t + 2
	return 1 - f*f*f/2
end
-- 0 before a, eased to 1 by b.
local function win(t, a, b) return smooth((t - a)/(b - a)) end
local function bezier(p0, p1, p2, p3, t)
	local u = 1 - t
	return p0*(u*u*u) + p1*(3*u*u*t) + p2*(3*u*t*t) + p3*(t*t*t)
end
local function angleDiff(a, b) return (a - b + PI)%TAU - PI end

-- Park-Miller generator: the same seed always dresses the crowd the same way.
local function newRng(seed)
	local state = floor(abs(seed))%2147483646 + 1
	return function(a, b)
		state = (state*16807)%2147483647
		local u = state/2147483647
		if a then return a + (b - a)*u end
		return u
	end
end
local function pick(r, list) return list[min(#list, floor(r(1, #list + 1)))] end

local function flat(v)
	local f = V3(v.X, 0, v.Z)
	return (f.Magnitude > 1e-4) and f.Unit or V3(0, 0, -1)
end

----------------------------------------------------------------------------------------
-- Instance builders (batched: a short yield every 200 parts)
----------------------------------------------------------------------------------------
local built = 0
local function tickBuild()
	built += 1
	if built%200 == 0 then task.wait() end
end

local function part(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Size = size
	p.CFrame = cf or IDENTITY
	p.Color = color or C(160, 160, 160)
	p.Material = material or MAT.SmoothPlastic
	p.Parent = parent
	tickBuild()
	return p
end

local function cylinder(parent, name, height, diameter, cf, color, material)
	return part(parent, name, V3(height, diameter, diameter), cf*VERTICAL, color, material, SHAPE.Cylinder)
end

local function weld(root, p, c0)
	p.Anchored = false
	p.Massless = true
	local w = Instance.new("Weld")
	w.C0 = c0 or root.CFrame:ToObjectSpace(p.CFrame)
	w.C1 = IDENTITY
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	tickBuild()
	return w
end

local function weldAll(model, root)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root and d.Anchored then weld(root, d) end
	end
end

local function light(class, parentPart, props)
	local l = Instance.new(class)
	for k, v in pairs(props) do l[k] = v end
	l.Parent = parentPart
	return l
end

local function surfaceGui(onPart, face, pps)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 30
	g.LightInfluence = 0.15
	g.ResetOnSpawn = false
	g.Parent = onPart
	return g
end

local function label(parent, txt, color, font, pos, size)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos or UDim2.fromScale(0.5, 0.5)
	l.Size = size or UDim2.fromScale(1, 1)
	l.Text = txt
	l.TextColor3 = color
	l.Font = font or Enum.Font.GothamBold
	l.TextScaled = true
	l.Parent = parent
	return l
end

local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function rootPart(model, cf)
	local root = part(model, "Root", V3(0.2, 0.2, 0.2), cf or IDENTITY, C(0, 0, 0))
	root.Transparency = 1
	model.PrimaryPart = root
	return root
end

----------------------------------------------------------------------------------------
-- The premiere stage set (stage-local space: the audience faces -Z, i.e. stands at +Z)
----------------------------------------------------------------------------------------
local STAGE_TOP = 3
local CURTAIN_Z = 3.2
local CURTAIN_N, CURTAIN_W, CURTAIN_H = 12, 2.3, 20.5
local CURTAIN_ANCHOR = 31.2
local PLATFORM_CENTER = V3(0, STAGE_TOP, -9)
local DECK_CENTER_Z = -6 -- the StageAnchor marks the deck centre
local RAMP_FOOT = V3(45, 0, -9) -- where the stolen car left the stage
local RAMP_DIR = V3(1, 0, 0)
-- The red carpet down the aisle. It lies across the plaza's painted stripes (Map.Venue.Band,
-- 0.06 thick); with its top at 0.06 too it flickered against the stripe under its right edge
-- (user 2026-10-25: "fix clipping on ground for the intro animation"), so it is thicker now and
-- the guests on it stand on top of it (none straddles its edge).
local AISLE = {x = 0, w = 10, z0 = 14, z1 = 54, top = 0.14}

local SKIN_TONES = {C(255, 214, 172), C(236, 190, 150), C(208, 152, 114), C(170, 116, 82), C(128, 86, 60), C(96, 64, 46)}
local HAIR_COLORS = {C(30, 24, 22), C(62, 42, 30), C(116, 80, 50), C(190, 152, 98), C(44, 44, 50), C(146, 62, 40)}
local SHIRTS = {C(52, 70, 104), C(144, 46, 54), C(60, 98, 78), C(190, 172, 140), C(46, 48, 56), C(118, 90, 150),
	C(212, 122, 62), C(70, 122, 152), C(222, 222, 224), C(98, 66, 50), C(176, 64, 96), C(84, 84, 90)}
local PANTS = {C(32, 36, 48), C(44, 46, 52), C(58, 70, 96), C(86, 74, 60), C(26, 28, 32), C(70, 70, 76)}

-- Two-bone arm IK for two-segment rigs: a.hand is the hand target and a.bend the elbow
-- hint, both in torso space in rig units (torso centre at the origin, facing -Z).
local function ikArm(rig, torso, sx, a, out, name)
	local k = rig.k
	local S = torso*V3(sx*1.5*k, 0.5*k, 0)
	local toT = torso*(a.hand*k) - S
	local L1, L2 = 0.5*k, 0.855*k
	local dist = clamp(toT.Magnitude, abs(L1 - L2) + 0.05*k, L1 + L2 - 0.02*k)
	local dir = (toT.Magnitude > 1e-4) and toT.Unit or -torso.UpVector
	local hint = torso:VectorToWorldSpace(a.bend or V3(sx*0.3, 0, 1))
	local perp = hint - dir*hint:Dot(dir)
	perp = (perp.Magnitude > 1e-4) and perp.Unit or torso.LookVector
	local along = (L1*L1 - L2*L2 + dist*dist)/(2*dist)
	local elbow = S + dir*along + perp*math.sqrt(max(0, L1*L1 - along*along))
	local hand = S + dir*dist
	local up1, up2 = (S - elbow).Unit, (elbow - hand).Unit
	local x1, x2 = up1:Cross(perp), up2:Cross(perp)
	if x1.Magnitude < 1e-4 then x1 = torso.RightVector end
	if x2.Magnitude < 1e-4 then x2 = torso.RightVector end
	out["Upper"..name] = CFrame.fromMatrix(S, x1.Unit, up1)
	out["Fore"..name] = CFrame.fromMatrix(elbow - up2*0.325*k, x2.Unit, up2)
end

-- Rig pose -> bone CFrames. Rigs face -Z at rest; pivots follow R6 proportions.
-- pose: lift, pitch/yaw/roll (torso about the hips), headPitch/headYaw/headRoll,
-- armL/armR = {pitch, abduction, twist, elbow} or {hand = Vector3, bend = Vector3} (IK,
-- two-segment rigs), legL/legR = swing.
local function rigPose(rig, root, pose, out)
	local k = rig.k
	local lift = pose.lift or 0
	local hip = root*CF(0, 2*k + lift, 0)
	local torso = hip*ANG(pose.pitch or 0, pose.yaw or 0, pose.roll or 0)*CF(0, k, 0)
	out.Torso = torso
	out.Head = torso*CF(0, k, 0)*ANG(pose.headPitch or 0, pose.headYaw or 0, pose.headRoll or 0)*CF(0, 0.6*k, 0)
	for _, s in ipairs(SIDES) do
		local name, sx = s[1], s[2]
		local a = (sx < 0 and pose.armL or pose.armR) or EMPTY
		local shoulder = torso*CF(sx*1.5*k, 0.5*k, 0)*ANG(a[1] or 0, (a[3] or 0)*sx, sx*(a[2] or 0.06))
		if rig.twoSeg and a.hand then
			ikArm(rig, torso, sx, a, out, name)
		elseif rig.twoSeg then
			out["Upper"..name] = shoulder
			out["Fore"..name] = shoulder*CF(0, -0.5*k, 0)*ANG(a[4] or 0, 0, 0)*CF(0, -0.325*k, 0)
		else
			out["Arm"..name] = shoulder*CF(0, -0.5*k, 0)
		end
		local swing = (sx < 0 and pose.legL or pose.legR) or 0
		out["Leg"..name] = root*CF(sx*0.5*k, 2*k + lift, 0)*ANG(swing, 0, 0)*CF(0, -k, 0)
	end
	return out
end
Cinematic.rigPose = rigPose

local function buildRig(parent, spec)
	local k = spec.scale or 1
	local model = newModel(parent, spec.name or "Guest")
	local rig = {k = k, model = model, twoSeg = spec.twoSeg == true, bones = {}, face = {}}
	local function bone(name, size, color)
		local p = part(model, name, size*k, IDENTITY, color)
		p.CastShadow = true
		rig.bones[name] = p
		return p
	end
	bone("Torso", V3(2, 2, 1), spec.shirt)
	local head = bone("Head", V3(1.2, 1.2, 1.2), spec.skin)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Parent = head
	bone("LegL", V3(1, 2, 1), spec.pants)
	bone("LegR", V3(1, 2, 1), spec.pants)
	for _, s in ipairs(SIDES) do
		if rig.twoSeg then
			bone("Upper"..s[1], V3(1, 1, 1), spec.sleeve)
			bone("Fore"..s[1], V3(0.92, 0.65, 0.92), spec.sleeve)
		else
			bone("Arm"..s[1], V3(1, 2, 1), spec.sleeve)
		end
	end
	for name, cf in pairs(rigPose(rig, IDENTITY, EMPTY, {})) do rig.bones[name].CFrame = cf end

	-- Decorations are welded to their bone; local offsets are in rig units.
	local function deco(boneName, name, size, localCF, color, material, meshType)
		local b = rig.bones[boneName]
		local lc = CF(localCF.Position*k)*localCF.Rotation
		local p = part(model, name, size*k, b.CFrame*lc, color, material)
		if meshType then
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = meshType
			sm.Parent = p
		end
		weld(b, p, lc)
		return p
	end
	rig.deco = deco
	for _, s in ipairs(SIDES) do
		if rig.twoSeg then
			deco("Fore"..s[1], "Hand", V3(0.8, 0.42, 0.8), CF(0, -0.53, 0), spec.skin)
		else
			deco("Arm"..s[1], "Hand", V3(1.03, 0.42, 1.03), CF(0, -0.8, 0), spec.skin)
		end
		deco("Leg"..s[1], "Shoe", V3(1.05, 0.32, 1.24), CF(0, -0.85, -0.1), spec.shoes or C(26, 26, 30))
	end
	local hair = spec.hairColor or C(30, 24, 22)
	local style = spec.hair or "short"
	if style ~= "bald" then
		deco("Head", "Hair", V3(1.28, 0.5, 1.3), CF(0, 0.56, 0.1), hair, MAT.SmoothPlastic, Enum.MeshType.Sphere)
	end
	if style == "long" then
		deco("Head", "HairBack", V3(1.18, 1, 0.36), CF(0, -0.06, 0.5), hair)
	elseif style == "cap" then
		deco("Head", "Brim", V3(0.92, 0.08, 0.6), CF(0, 0.32, -0.74), hair)
	elseif style == "bun" then
		deco("Head", "Bun", V3(0.5, 0.5, 0.5), CF(0, 0.6, 0.44), hair, MAT.SmoothPlastic, Enum.MeshType.Sphere)
	end
	return rig
end

local function buildStage()
	local g = Instance.new("Model")
	g.Name = "PremiereStage"
	local st = {model = g, curtain = {}, spots = {}, searchlights = {}, houseLights = {}, crowd = {}}
	local r = newRng(90210)

	part(g, "Aisle", V3(AISLE.w, AISLE.top, AISLE.z1 - AISLE.z0), CF(AISLE.x, AISLE.top/2, (AISLE.z0 + AISLE.z1)/2), C(110, 20, 32), MAT.Fabric)

	-- Stage deck with a warm lip light, fascia and steps.
	local deck = part(g, "Deck", V3(64, STAGE_TOP, 32), CF(0, STAGE_TOP/2, -6), C(62, 64, 70))
	deck.Reflectance = 0.08
	part(g, "DeckLip", V3(64.2, 0.12, 0.2), CF(0, STAGE_TOP - 0.08, 10.04), C(150, 140, 124), MAT.Neon)
	part(g, "Fascia", V3(64, STAGE_TOP - 0.25, 0.25), CF(0, (STAGE_TOP - 0.25)/2, 10.1), C(12, 13, 16))
	for i = 1, 3 do
		part(g, "Step", V3(7, i, 1.6), CF(-24, i/2, 10 + (4 - i)*1.6 - 0.8), C(26, 27, 31))
	end

	-- Display platform: the turntable that should have held the car. Still spinning.
	local plat = newModel(g, "DisplayPlatform")
	local pRoot = rootPart(plat, CF(PLATFORM_CENTER))
	cylinder(plat, "Plinth", 0.7, 22, CF(PLATFORM_CENTER + V3(0, 0.35, 0)), C(36, 38, 44), MAT.Metal).Reflectance = 0.12
	cylinder(plat, "Top", 0.03, 20.4, CF(PLATFORM_CENTER + V3(0, 0.71, 0)), C(84, 88, 96)).Reflectance = 0.15
	cylinder(plat, "Ring", 0.14, 22.5, CF(PLATFORM_CENTER + V3(0, 0.08, 0)), C(210, 230, 255), MAT.Neon)
	for i = 0, 3 do
		part(plat, "Spoke", V3(0.22, 0.03, 9.2), CF(PLATFORM_CENTER + V3(0, 0.72, 0))*ANG(0, i*PI/2, 0)*CF(0, 0, -5.2), C(150, 158, 170), MAT.Metal)
	end
	cylinder(plat, "Hub", 0.05, 3.2, CF(PLATFORM_CENTER + V3(0, 0.72, 0)), C(224, 49, 59), MAT.Neon)
	weldAll(plat, pRoot)
	st.platform = pRoot
	st.platformBase = CF(PLATFORM_CENTER)

	-- The getaway evidence: dropped car cover, burnout and tyre tracks to the ramp,
	-- knocked-over stanchion.
	local cover = C(178, 182, 190)
	part(g, "Cover", V3(6.2, 0.5, 4.6), CF(12.6, STAGE_TOP + 0.2, -6.4)*ANG(0.12, 0.5, 0.08), cover, MAT.Fabric)
	part(g, "Cover", V3(4.8, 0.8, 3.4), CF(14.4, STAGE_TOP + 0.3, -4.6)*ANG(-0.18, 1.2, 0.22), cover, MAT.Fabric)
	part(g, "Cover", V3(4.2, 0.35, 6.4), CF(10.4, STAGE_TOP + 0.95, -8.6)*ANG(0, 0.25, 0.5), cover, MAT.Fabric)
	part(g, "Cover", V3(8, 0.22, 2.2), CF(19.5, STAGE_TOP + 0.1, -5.4)*ANG(0, -0.3, 0), cover, MAT.Fabric)
	-- Pale display runway to the exit ramp, so the black tyre tracks read against it.
	-- floor layers 0.03+ apart (deck 3.0, runway 3.03, tracks 3.06, burnout 3.1): at 0.01 they shimmered
	part(g, "Runway", V3(21, 0.02, 10), CF(21, STAGE_TOP + 0.02, -9), C(170, 174, 182)).Reflectance = 0.1
	part(g, "Burnout", V3(0.03, 7, 7), CF(13, STAGE_TOP + 0.085, -9)*VERTICAL, C(16, 16, 18), MAT.SmoothPlastic, SHAPE.Cylinder).Transparency = 0.35
	for _, off in ipairs({-3.1, 3.1}) do
		local prev
		for i = 0, 6 do
			local t = i/6
			local x = lerp(12, 31.5, t)
			local z = -9 + off + 1.8*sin(t*PI)
			local p = V3(x, STAGE_TOP + 0.05, z)
			if prev then
				local mid = (prev + p)/2
				part(g, "TyreTrack", V3(1.1, 0.02, (p - prev).Magnitude + 0.2), CFrame.lookAt(mid, p), C(12, 12, 14)).Transparency = 0.04 + 0.07*i
			end
			prev = p
		end
	end
	part(g, "ExitRamp", V3(10, STAGE_TOP, 12), CF(37.4, STAGE_TOP/2, -9)*ANG(0, -PI/2, 0), C(26, 27, 31), MAT.SmoothPlastic, SHAPE.Wedge)
	local chrome = C(196, 200, 208)
	for i, x in ipairs({-7, 0}) do
		cylinder(g, "Stanchion", 3, 0.3, CF(x, STAGE_TOP + 1.5, 4.6), chrome, MAT.Metal)
		cylinder(g, "StanchionBase", 0.2, 1.4, CF(x, STAGE_TOP + 0.1, 4.6), chrome, MAT.Metal)
		if i == 1 then
			part(g, "Rope", V3(0.22, 0.22, 7.2), CF(-3.5, STAGE_TOP + 2.6, 4.6)*ANG(0, PI/2, 0), C(150, 20, 36), MAT.Fabric)
		end
	end
	part(g, "FallenStanchion", V3(3, 0.3, 0.3), CF(8.6, STAGE_TOP + 0.2, 4.2)*ANG(0, 0.4, 0), chrome, MAT.Metal, SHAPE.Cylinder)
	part(g, "FallenRope", V3(0.2, 0.2, 7), CF(4, STAGE_TOP + 0.12, 5.2)*ANG(0, 1.35, 0), C(150, 20, 36), MAT.Fabric)

	-- Backdrop LED wall with the title the empty platform now mocks.
	part(g, "BackWall", V3(66, 27, 1), CF(0, 13.5, -22.6), C(11, 12, 16))
	local screen = part(g, "LEDWall", V3(52, 17.5, 0.3), CF(0, 13.4, -21.9), C(14, 18, 32), MAT.Neon)
	local sg = surfaceGui(screen, Enum.NormalId.Back, 20)
	sg.LightInfluence = 0
	label(sg, "ROADSTER", C(232, 236, 244), Enum.Font.Michroma, UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.8, 0.24))
	label(sg, "W O R L D    P R E M I E R E", C(150, 160, 178), Enum.Font.GothamMedium, UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.5, 0.07))
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.52)
	line.Size = UDim2.fromScale(0.16, 0.008)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = C(224, 49, 59)
	line.Parent = sg

	-- Proscenium towers and header truss.
	for _, side in ipairs(SIDE_LIST) do
		part(g, "Tower", V3(2.4, 28, 2.4), CF(side*28.8, 14, CURTAIN_Z), C(27, 29, 33), MAT.Metal)
		part(g, "TowerLED", V3(0.3, 23, 0.2), CF(side*28.8, 14.5, CURTAIN_Z + 1.25), C(224, 49, 59), MAT.Neon)
	end
	part(g, "Header", V3(60, 2.6, 2.4), CF(0, 27.2, CURTAIN_Z), C(27, 29, 33), MAT.Metal)

	-- Curtains (posed every frame) and the valance.
	for _, side in ipairs(SIDE_LIST) do
		for i = 1, CURTAIN_N do
			local shade = (i%2 == 0) and C(138, 16, 30) or C(108, 10, 24)
			local strip = part(g, "Velvet", V3(CURTAIN_W, CURTAIN_H, 0.5), IDENTITY, shade, MAT.Fabric)
			strip.CastShadow = true
			table.insert(st.curtain, {part = strip, side = side, i = i})
		end
	end
	local topY = STAGE_TOP + CURTAIN_H
	part(g, "Valance", V3(57, 3.2, 0.9), CF(0, topY + 0.9, CURTAIN_Z + 0.7), C(100, 8, 22), MAT.Fabric)
	part(g, "ValanceTrim", V3(57, 0.24, 1), CF(0, topY - 0.7, CURTAIN_Z + 0.7), C(204, 166, 92), MAT.Metal)
	for i = -3, 3 do
		local swag = part(g, "Swag", V3(8.6, 3.2, 1.3), CF(i*8.1, topY - 0.85, CURTAIN_Z + 1.3), C(118, 12, 26), MAT.Fabric)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = swag
	end

	-- Footlights washing the curtain.
	for i = -2, 2 do
		local pos = V3(i*11, STAGE_TOP + 0.35, 8.6)
		local fixture = part(g, "Footlight", V3(1.4, 0.7, 0.9), CFrame.lookAt(pos, V3(i*11, 14, CURTAIN_Z)), C(24, 25, 28), MAT.Metal)
		light("SpotLight", fixture, {Face = Enum.NormalId.Front, Brightness = 1.6, Range = 24, Angle = 75, Color = C(255, 196, 150)})
	end

	-- Front lighting truss on legs, carrying moving heads.
	part(g, "FrontTruss", V3(58, 1.2, 1.2), CF(0, 25.6, 13.5), C(44, 46, 52), MAT.DiamondPlate)
	for _, side in ipairs(SIDE_LIST) do
		part(g, "TrussLeg", V3(1, 25.6, 1), CF(side*29, 12.8, 13.5), C(44, 46, 52), MAT.DiamondPlate)
	end
	local beamAnchor = part(g, "BeamAnchor", V3(0.2, 0.2, 0.2), IDENTITY, C(0, 0, 0))
	beamAnchor.Transparency = 1
	st.beamAnchor = beamAnchor
	local function movingHead(pos, sweep, focusTarget, opts)
		part(g, "Yoke", V3(1.4, 1.1, 1.4), CF(pos + V3(0, 0.9, 0)), C(30, 31, 35), MAT.Metal)
		local head = part(g, "SpotHead", V3(1.3, 1.3, 2), CF(pos), C(26, 27, 31), MAT.Metal)
		local lens = part(g, "Lens", V3(1, 1, 0.1), CF(pos)*CF(0, 0, -1.02), opts.color or C(255, 246, 232), MAT.Neon)
		weld(head, lens)
		local spot = light("SpotLight", lens, {Face = Enum.NormalId.Front, Brightness = opts.brightness or 3, Range = opts.range or 70,
			Angle = opts.angle or 22, Color = opts.color or C(255, 244, 228), Shadows = opts.shadows == true})
		local a0 = Instance.new("Attachment")
		a0.Parent = lens
		local a1 = Instance.new("Attachment")
		a1.Parent = beamAnchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(opts.color or C(255, 244, 228))
		beam.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, opts.t0 or 0.74), NumberSequenceKeypoint.new(1, 0.99)})
		beam.Width0 = opts.width0 or 0.9
		beam.Width1 = 6
		beam.Parent = lens
		return {pos = pos, head = head, light = spot, att = a1, beam = beam, sweep = sweep, focus = focusTarget,
			base = opts.brightness or 3, spread = opts.spread or 0.28}
	end
	for i, x in ipairs({-19, -6.5, 6.5, 19}) do
		local phase = i*1.7
		local crowdSweep = (i%2 == 0)
		table.insert(st.spots, movingHead(V3(x, 24.4, 13.5), function(t)
			if crowdSweep then
				return V3(sin(t*0.8 + phase)*18, 3 + 2*sin(t*1.3 + phase), 24 + 5*cos(t*0.7 + phase))
			end
			return V3(sin(t*0.9 + phase)*20, 9 + 6*sin(t*1.2 + phase), CURTAIN_Z + 0.6)
		end, PLATFORM_CENTER + V3((i - 2.5)*0.9, 0.75, (i%2)*1.4 - 0.7), {brightness = 3, shadows = i == 2, angle = 20}))
	end
	for _, side in ipairs(SIDE_LIST) do
		local phase = side*0.9
		table.insert(st.spots, movingHead(V3(side*28.8, 29.2, CURTAIN_Z), function(t)
			return V3(side*28.8 + sin(t*0.55 + phase)*45, 120, CURTAIN_Z - 30 + cos(t*0.42 + phase)*40)
		end, (side > 0) and V3(19, STAGE_TOP, -7.5) or PLATFORM_CENTER + V3(-1.6, 0.75, 0.6),
			{brightness = 2.4, angle = (side > 0) and 26 or 18, range = 80, t0 = 0.8}))
	end
	-- Overhead key light that snaps onto the empty platform at the reveal.
	local keyFixture = part(g, "KeyLight", V3(1.6, 1, 1.6), CFrame.lookAt(V3(0, 25.8, -6), PLATFORM_CENTER), C(26, 27, 31), MAT.Metal)
	st.keyLight = light("SpotLight", keyFixture, {Face = Enum.NormalId.Front, Brightness = 0, Range = 40, Angle = 34, Color = C(250, 250, 255), Shadows = true})
	-- Two searchlights behind the stage sweeping the sky. The base stands on the plaza and the head
	-- turns on a yoke, its centre 2.4 studs over the base (more than half its diagonal, 2.34), so
	-- no corner ever dips into the base or the paving (2026-10-23, user: "fix the one part of the
	-- world in the initial animation that is clipping on ground": the head sat 1.6 up and sank up
	-- to 0.74 studs into the plaza as it swept, the base 0.4 under it).
	for _, side in ipairs(SIDE_LIST) do
		local pos = V3(side*40, 4.0, -34) -- the head's centre
		part(g, "SearchBase", V3(4, 1.6, 4), CF(pos.X, 0.8, pos.Z), C(30, 32, 36), MAT.Metal)
		part(g, "SearchYoke", V3(0.8, 2.4, 0.8), CF(pos.X, 2.8, pos.Z), C(30, 32, 36), MAT.Metal)
		local head = part(g, "Searchlight", V3(3, 3, 3.6), CF(pos), C(36, 38, 42), MAT.Metal)
		local lens = part(g, "SearchLens", V3(2.6, 2.6, 0.1), CF(pos)*CF(0, 0, -1.85), C(255, 250, 240), MAT.Neon)
		weld(head, lens)
		local a0 = Instance.new("Attachment")
		a0.Parent = lens
		local a1 = Instance.new("Attachment")
		a1.Parent = beamAnchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(C(220, 230, 255))
		beam.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1)})
		beam.Width0 = 2.4
		beam.Width1 = 34
		beam.Parent = lens
		local phase = side*1.3
		table.insert(st.searchlights, {pos = pos, head = head, att = a1, sweep = function(t)
			return V3(side*40 + sin(t*0.42 + phase)*150, 380, -150 + cos(t*0.33 + phase)*170)
		end})
	end

	-- Around the audience: lamp posts (house lights), banners, crowd barrier, follow-spots.
	for _, p in ipairs({V3(-38, 0, 0), V3(38, 0, 0), V3(-38, 0, 30), V3(38, 0, 30), V3(-31, 0, 50), V3(31, 0, 50)}) do
		part(g, "LampPost", V3(0.5, 13, 0.5), CF(p + V3(0, 6.5, 0)), C(40, 42, 48), MAT.Metal)
		local globe = part(g, "LampGlobe", V3(1.6, 1.6, 1.6), CF(p + V3(0, 13.4, 0)), C(255, 210, 160), MAT.Neon, SHAPE.Ball)
		local l = light("PointLight", globe, {Range = 26, Brightness = 1.4, Color = C(255, 200, 150), Shadows = false})
		table.insert(st.houseLights, {globe = globe, light = l})
	end
	for _, side in ipairs(SIDE_LIST) do
		for _, z in ipairs({-4, 16}) do
			local x = side*36
			part(g, "BannerPole", V3(0.35, 22, 0.35), CF(x, 11, z), C(40, 42, 48), MAT.Metal)
			part(g, "Banner", V3(0.1, 13, 4.4), CF(x + side*0.25, 13.5, z + 2.3), C(20, 22, 28), MAT.Fabric)
			part(g, "BannerStripe", V3(0.12, 13, 0.5), CF(x + side*0.25, 13.5, z + 0.6), C(224, 49, 59), MAT.Fabric)
		end
	end
	for _, side in ipairs(SIDE_LIST) do
		local pos = V3(side*27, 16, 50)
		part(g, "FOHPole", V3(0.4, 16, 0.4), CF(pos.X, 8, pos.Z), C(40, 42, 48), MAT.Metal)
		local can = part(g, "FOHSpot", V3(1.2, 1.2, 1.8), CFrame.lookAt(pos, V3(side*4, 4, 22)), C(28, 29, 33), MAT.Metal)
		light("SpotLight", can, {Face = Enum.NormalId.Front, Brightness = 1.4, Range = 50, Angle = 50, Color = C(200, 214, 255)})
	end
	part(g, "BarrierRail", V3(50, 0.25, 0.25), CF(0, 3.3, 16.4), C(170, 174, 180), MAT.Metal)
	part(g, "BarrierRail", V3(50, 0.25, 0.25), CF(0, 1.1, 16.4), C(170, 174, 180), MAT.Metal)
	for i = -4, 4 do
		part(g, "BarrierLeg", V3(0.2, 3.4, 0.2), CF(i*6.1, 1.7, 16.4), C(170, 174, 180), MAT.Metal)
	end

	-- Presenter (articulated, two-segment arms, posed face) and the crowd.
	local presenter = buildRig(g, {name = "Presenter", scale = 1.25, twoSeg = true, shirt = C(28, 32, 44), sleeve = C(28, 32, 44),
		pants = C(22, 24, 30), skin = C(232, 186, 146), hair = "short", hairColor = C(36, 26, 22), shoes = C(14, 14, 16)})
	local d = presenter.deco
	d("Torso", "Shirt", V3(0.6, 1.5, 0.05), CF(0, 0.22, -0.51), C(240, 240, 236))
	d("Torso", "Tie", V3(0.2, 1.2, 0.06), CF(0, 0.16, -0.54), C(150, 20, 34))
	d("Torso", "LapelL", V3(0.36, 1.15, 0.05), CF(-0.32, 0.3, -0.53)*ANG(0, 0, -0.32), C(36, 40, 54))
	d("Torso", "LapelR", V3(0.36, 1.15, 0.05), CF(0.32, 0.3, -0.53)*ANG(0, 0, 0.32), C(36, 40, 54))
	d("Torso", "PocketSquare", V3(0.3, 0.12, 0.05), CF(-0.62, 0.55, -0.52), C(240, 240, 236))
	d("Torso", "Belt", V3(2.02, 0.16, 1.02), CF(0, -0.92, 0), C(12, 12, 14))
	d("ForeR", "MicHandle", V3(0.22, 0.95, 0.22), CF(0, -0.95, -0.05), C(16, 16, 18), MAT.Metal)
	d("ForeR", "MicHead", V3(0.42, 0.42, 0.42), CF(0, -1.5, -0.05), C(70, 74, 80), MAT.Metal, Enum.MeshType.Sphere)
	d("ForeR", "MicBand", V3(0.25, 0.08, 0.25), CF(0, -1.25, -0.05), C(224, 49, 59), MAT.Neon)
	for _, s in ipairs(SIDES) do
		d("Fore"..s[1], "Cuff", V3(0.94, 0.1, 0.94), CF(0, -0.3, 0), C(240, 240, 236))
	end
	local faceColor = C(28, 22, 20)
	for _, s in ipairs(SIDES) do
		presenter.face["Eye"..s[1]] = part(presenter.model, "Eye"..s[1], V3(0.13, 0.22, 0.05)*1.25, IDENTITY, faceColor)
		presenter.face["Brow"..s[1]] = part(presenter.model, "Brow"..s[1], V3(0.3, 0.07, 0.05)*1.25, IDENTITY, C(36, 26, 22))
	end
	presenter.face.Mouth = part(presenter.model, "Mouth", V3(0.46, 0.08, 0.05)*1.25, IDENTITY, C(60, 20, 22))
	st.presenter = presenter
	st.presenterMark = CF(-15.5, STAGE_TOP, 6.8)*ANG(0, PI + 0.25, 0)

	local hairStyles = {"short", "short", "cap", "long", "bun", "bald", "long", "short"}
	for row = 1, 3 do
		for col = 1, 10 do
			local x = (col - 5.5)*3.95 + r(-0.55, 0.55) + ((row%2 == 0) and 1.3 or 0)
			local z = 19 + (row - 1)*4.3 + r(-0.6, 0.6)
			local k = r(1.08, 1.22)
			-- the shoes reach about 1.05 k either side: wholly on the carpet or wholly beside it
			local edge, foot = AISLE.w/2, 1.05*k + 0.1
			local off = x - AISLE.x
			if abs(off) > edge - foot and abs(off) < edge + foot then
				off = math.sign(off)*(if abs(off) < edge then edge - foot else edge + foot)
				x = AISLE.x + off
			end
			local floorY = if abs(off) < edge and z > AISLE.z0 and z < AISLE.z1 then AISLE.top else 0
			local skin = pick(r, SKIN_TONES)
			local hasPhone = r() < 0.62
			local rig = buildRig(g, {name = "Guest", scale = k, shirt = pick(r, SHIRTS), pants = pick(r, PANTS), skin = skin,
				hair = pick(r, hairStyles), hairColor = pick(r, HAIR_COLORS)})
			for _, s in ipairs(SIDES) do
				rig.deco("Head", "Eye", V3(0.12, 0.2, 0.05), CF(s[2]*0.21, 0.1, -0.615), faceColor)
			end
			local mouth = rig.deco("Head", "Mouth", V3(0.4, 0.07, 0.05), CF(0, -0.25, -0.615), C(60, 22, 24))
			if hasPhone then
				local grip = CF(0, -1.05, -0.04)*ANG(-2.45, 0, 0)
				rig.deco("ArmR", "Phone", V3(0.5, 0.9, 0.1), grip, C(18, 18, 22))
				rig.deco("ArmR", "Screen", V3(0.42, 0.78, 0.02), grip*CF(0, 0, 0.06), C(196, 222, 255), MAT.Neon)
			end
			local dx, dz = -x, (PLATFORM_CENTER.Z + 3) - z
			table.insert(st.crowd, {
				rig = rig, base = CF(x, floorY, z)*ANG(0, math.atan2(-dx, -dz) + r(-0.12, 0.12), 0),
				phase = r(0, TAU), delay = r(0, 0.32), phone = hasPhone, style = r(), lookDir = (r() < 0.5) and -1 or 1,
				mouth = mouth, mouthClosed = V3(0.4, 0.07, 0.05)*k, mouthOpen = V3(0.24, 0.3, 0.05)*k, open = false,
			})
		end
	end

	st.marks = {
		presenter = st.presenterMark,
		platform = PLATFORM_CENTER + V3(0, 0.72, 0),
		curtainZ = CURTAIN_Z,
		stageTop = STAGE_TOP,
		crowd = V3(0, 0, 25),
	}
	g.WorldPivot = IDENTITY
	return st
end

local function curtainPose(entry, u)
	local i, side = entry.i, entry.side
	-- Inner strips lead and travel furthest; outer folds start later and bunch.
	local delay = (i - 1)/(CURTAIN_N - 1)*0.28
	local ui = smooth((u - delay)/(1 - delay))
	local closedAngle, openAngle = 0.16, 1.2
	local angle = lerp(closedAngle, openAngle, ui)
	local closedX = (i - 0.5)*CURTAIN_W*cos(closedAngle)
	local openX = CURTAIN_ANCHOR - (CURTAIN_N - i + 0.5)*CURTAIN_W*cos(openAngle)
	local x = lerp(closedX, openX, ui)
	local yaw = ((i%2 == 0) and angle or -angle)*side
	local sway = -side*sin(ui*PI)*0.05*(1 - (i - 1)/CURTAIN_N)
	local top = CF(side*x, STAGE_TOP + CURTAIN_H, CURTAIN_Z)
	return top*ANG(0, yaw, sway)*CF(0, -CURTAIN_H/2, 0)
end

----------------------------------------------------------------------------------------
-- The map: anchors, ground, roads
----------------------------------------------------------------------------------------
-- The map root: workspace.Map (opts.map overrides it, e.g. for a lab copy).
function Cinematic:_map()
	local map = self.opts.map
	if map then return map end
	return workspace:FindFirstChild("Map")
end

-- The ground under a point (the map's surfaces; replicas and the stage set are excluded).
function Cinematic:_ground(pos, rise)
	local params = RaycastParams.new()
	local map = self:_map()
	if map then
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = {map, workspace.Terrain}
	else
		params.FilterType = Enum.RaycastFilterType.Exclude
		local list = {}
		if self.folder then table.insert(list, self.folder) end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr.Character then table.insert(list, plr.Character) end
		end
		params.FilterDescendantsInstances = list
	end
	local hit = workspace:Raycast(pos + V3(0, rise or 120, 0), V3(0, -400, 0), params)
	if hit then return hit.Position, hit.Normal end
	return nil
end

-- A clear line of sight from a to b against the map (for camera placement).
function Cinematic:_occlusion(a, b)
	local map = self:_map()
	if not map then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {map, workspace.Terrain}
	return workspace:Raycast(a, b - a, params)
end

local function findStageAnchor(map)
	if not map then return nil end
	local attr = map:GetAttribute("StageAnchor")
	if typeof(attr) == "CFrame" then return attr end
	local venue = map:FindFirstChild("Venue")
	local anchor = venue and venue:FindFirstChild("StageAnchor")
	if anchor and anchor:IsA("BasePart") then
		return anchor.CFrame*CF(0, -anchor.Size.Y/2, 0)
	end
	return nil
end

local function findIntroExit(map)
	if map then
		local attr = map:GetAttribute("IntroExit")
		if typeof(attr) == "CFrame" then return attr end
		local spawns = map:FindFirstChild("Spawns")
		local p = (spawns and spawns:FindFirstChild("IntroExit")) or map:FindFirstChild("IntroExit", true)
		if p and p:IsA("BasePart") then return p.CFrame end
	end
	for _, p in ipairs(CollectionService:GetTagged("PlayerSpawn")) do
		if p.Name == "IntroExit" and p:IsA("BasePart") then return p.CFrame end
	end
	return nil
end

-- Yaw-only frame at a ground point facing `look`.
local function yawFrame(pos, look)
	local f = flat(look)
	return CFrame.lookAt(pos, pos + f)
end

function Cinematic:_roadNetwork()
	if self.roadNetwork ~= nil then return self.roadNetwork or nil end
	local rn = self.opts.roadNetwork
	if not rn then
		local holder = script and script.Parent
		local module = holder and holder:FindFirstChild("RoadNetwork")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then rn = result end
		end
	end
	self.roadNetwork = rn or false
	return rn
end

-- Road points from a to b (Vector3 list) via RoadNetwork.route, or path + Nodes.
local function routePoints(rn, a, b)
	local ok, pts = pcall(function()
		if type(rn.route) == "function" then return rn.route(a, b) end
		if type(rn.path) == "function" and type(rn.nearestNode) == "function" and type(rn.Nodes) == "table" then
			local names = rn.path(rn.nearestNode(a), rn.nearestNode(b))
			local out = {}
			for _, n in ipairs(names or EMPTY) do
				local p = rn.Nodes[n]
				if typeof(p) == "Vector3" then table.insert(out, p) end
			end
			return out
		end
		return nil
	end)
	if ok and type(pts) == "table" and #pts > 0 then return pts end
	return nil
end

----------------------------------------------------------------------------------------
-- The getaway path: a ground-hugging spline from the stage ramp to IntroExit
----------------------------------------------------------------------------------------
local PATH_STEP = 2
local LINEUP = 60 -- studs of straight approach into IntroExit
local SETTLE = 26 -- the last studs of the path blend the car's heading onto IntroExit's

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t*t, t*t*t
	return (p1*2 + (p2 - p0)*t + (p0*2 - p1*5 + p2*4 - p3)*t2 + (p1*3 - p0 - p2*3 + p3)*t3)*0.5
end

-- points: Vector3 list; fixed: optional set of indices into points that must stay (the
-- ramp exit and the straight line-up into IntroExit).
function Cinematic:_buildPath(points, fixed)
	fixed = fixed or EMPTY
	-- Drop near-duplicates and U-turn spikes (a route can start or end behind its endpoint).
	local clean, keep = {}, {}
	for i, p in ipairs(points) do
		local q = V3(p.X, 0, p.Z)
		local last = clean[#clean]
		if not last or (q - last).Magnitude > 6 then
			table.insert(clean, q)
			table.insert(keep, fixed[i] == true)
		elseif fixed[i] then
			keep[#keep] = true
		end
	end
	local changed = true
	while changed and #clean > 3 do
		changed = false
		for i = 2, #clean - 1 do
			local a, b = clean[i] - clean[i - 1], clean[i + 1] - clean[i]
			if a.Magnitude > 1e-3 and b.Magnitude > 1e-3 and a.Unit:Dot(b.Unit) < -0.8 then -- a U-turn (> ~145 deg), not a street corner
				-- Remove the spike itself, or a free neighbour when the spike is a fixed point.
				local victim = (not keep[i] and i) or (i + 1 < #clean and not keep[i + 1] and i + 1)
					or (i - 1 > 1 and not keep[i - 1] and i - 1) or nil
				if victim then
					table.remove(clean, victim)
					table.remove(keep, victim)
					changed = true
					break
				end
			end
		end
	end
	-- Cut street corners (a chamfer the spline rounds), so 90-degree turns read as a fast
	-- sweep instead of a snap.
	local rounded = {clean[1]}
	for i = 2, #clean - 1 do
		local a, p, b = clean[i - 1], clean[i], clean[i + 1]
		local da, db = p - a, b - p
		if da.Magnitude > 1e-3 and db.Magnitude > 1e-3 and da.Unit:Dot(db.Unit) < 0.94 then
			local r = min(22, da.Magnitude*0.45, db.Magnitude*0.45)
			table.insert(rounded, p - da.Unit*r)
			table.insert(rounded, p + db.Unit*r)
		else
			table.insert(rounded, p)
		end
	end
	if #clean > 1 then table.insert(rounded, clean[#clean]) end
	clean = rounded
	-- Split long legs into ~16-stud pieces: Catmull-Rom overshoots badly where a short leg
	-- meets a long one (the car swerved off the ramp and S-bent into IntroExit).
	local even = {clean[1]}
	for i = 2, #clean do
		local a, b = clean[i - 1], clean[i]
		local pieces = max(1, floor((b - a).Magnitude/16 + 0.5))
		for k = 1, pieces do table.insert(even, a:Lerp(b, k/pieces)) end
	end
	clean = even
	-- Catmull-Rom through the points, then resample every PATH_STEP studs of arc.
	local dense = {}
	local n = #clean
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = clean[max(1, i - 1)], clean[i], clean[i + 1], clean[min(n, i + 2)]
		local steps = max(2, math.ceil((p2 - p1).Magnitude/1.5))
		for k = 0, steps - 1 do table.insert(dense, catmull(p0, p1, p2, p3, k/steps)) end
	end
	table.insert(dense, clean[n])
	local samples = {dense[1]}
	local acc = 0
	for i = 2, #dense do
		local a, b = dense[i - 1], dense[i]
		local seg = (b - a).Magnitude
		while acc + seg >= PATH_STEP do
			local f = (PATH_STEP - acc)/seg
			a = a:Lerp(b, f)
			seg = (b - a).Magnitude
			acc = 0
			table.insert(samples, a)
		end
		acc += seg
	end
	if (samples[#samples] - clean[n]).Magnitude > 0.05 then table.insert(samples, clean[n]) end
	-- Ground height and normals (smoothed so the car never jitters on seams).
	local ys, normals = {}, {}
	local lastY = self.groundY or 0
	for i, p in ipairs(samples) do
		local hit, normal = self:_ground(V3(p.X, lastY, p.Z), 14)
		ys[i] = hit and hit.Y or lastY
		normals[i] = normal or UP
		lastY = ys[i]
	end
	local path = {pos = {}, s = {}, up = {}}
	local s = 0
	for i, p in ipairs(samples) do
		local q = V3(p.X, ys[i], p.Z)
		if i > 1 then s += (q - path.pos[i - 1]).Magnitude end
		path.pos[i] = q
		path.s[i] = s
		local nsum = V3()
		for j = max(1, i - 3), min(#samples, i + 3) do nsum += normals[j] end
		path.up[i] = (nsum.Magnitude > 1e-3) and nsum.Unit or UP
	end
	path.length = s
	return path
end

-- Position, forward, up and signed curvature on the path at arc length s.
local function pathAt(path, s)
	local n = #path.pos
	s = clamp(s, 0, path.length)
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi)//2
		if path.s[mid] <= s then lo = mid else hi = mid end
	end
	local s0, s1 = path.s[lo], path.s[hi]
	local f = (s1 > s0) and (s - s0)/(s1 - s0) or 0
	local pos = path.pos[lo]:Lerp(path.pos[hi], f)
	local a, b = path.pos[max(1, lo - 2)], path.pos[min(n, hi + 2)]
	local fwd = (b - a).Magnitude > 1e-3 and (b - a).Unit or V3(0, 0, -1)
	local up = path.up[lo]:Lerp(path.up[hi], f)
	-- Curvature from the heading change across a few samples.
	local p0, p1 = path.pos[max(1, lo - 4)], path.pos[min(n, hi + 4)]
	local d0, d1 = flat(pos - p0), flat(p1 - pos)
	local turn = math.atan2(d0:Cross(d1).Y, d0:Dot(d1))
	local span = max(1, (p1 - p0).Magnitude)
	return pos, fwd, up, -turn/span
end

local function pathFrame(path, s, lateral)
	local pos, fwd, up, curv = pathAt(path, s)
	local right = fwd:Cross(up)
	right = (right.Magnitude > 1e-3) and right.Unit or V3(1, 0, 0)
	up = right:Cross(fwd).Unit
	return CFrame.fromMatrix(pos + right*(lateral or 0), right, up), curv
end

-- Getaway speed profile: launch, cruise, brake to a stop on IntroExit.
-- Fraction of the path covered at u in [0, 1] and the relative speed there.
local ACCEL, BRAKE = 0.3, 0.2
local PROFILE_AREA = ACCEL/2 + (1 - ACCEL - BRAKE) + BRAKE/2
local function integSmooth(x) x = clamp(x, 0, 1); return x*x*x*(1 - x/2) end
local function profile(u)
	u = clamp(u, 0, 1)
	local area, rate
	if u < ACCEL then
		area, rate = ACCEL*integSmooth(u/ACCEL), smooth(u/ACCEL)
	elseif u < 1 - BRAKE then
		area, rate = ACCEL/2 + (u - ACCEL), 1
	else
		local w = (1 - u)/BRAKE
		area, rate = ACCEL/2 + (1 - ACCEL - BRAKE) + BRAKE*(0.5 - integSmooth(w)), smooth(w)
	end
	return area/PROFILE_AREA, rate/PROFILE_AREA
end

----------------------------------------------------------------------------------------
-- Director
----------------------------------------------------------------------------------------
local nextId = 0

function Cinematic.new(opts)
	opts = opts or {}
	local self = setmetatable({}, Cinematic)
	self.opts = opts
	self.ui = opts.ui
	self.camera = opts.camera or workspace.CurrentCamera
	self.config = opts.config or {}
	self.visuals = opts.visuals
	self.showroom = opts.showroom
	self.token = 0
	self.playing = false
	self.finishing = false
	self.t = 0
	self.total = RUN_AT + 6
	nextId += 1
	self.bindName = "RoadsterCinematic"..nextId
	self.visWarned = {}
	self.armL, self.armR = {}, {}
	self.presenterPose, self.face, self.presenterState = {}, {}, {}
	self.stateTable = {crowd = {cheerAt = CHEER_AT, cheerUntil = CHEER_UNTIL, recoilAt = RECOIL_AT}}
	self.parts, self.cframes, self.poseScratch = {}, {}, {}
	self.crowdPose, self.crowdArmL, self.crowdArmR = {}, {0, 0, 0, 0}, {0, 0, 0, 0}
	return self
end

function Cinematic:_ui(method, ...)
	local ui = self.ui
	local f = ui and ui[method]
	if type(f) ~= "function" then return nil end
	-- Dot-calls (UIController.subtitle(text, speaker)), as the UI contract specifies.
	local ok, result = pcall(f, ...)
	if not ok then warn("[Cinematic] ui."..method.." failed: "..tostring(result)) return nil end
	return result
end

function Cinematic:_vis(name, ...)
	local f = self.visuals and self.visuals[name]
	if type(f) ~= "function" then return nil end
	local ok, a = pcall(f, ...)
	if not ok then
		if not self.visWarned[name] then
			self.visWarned[name] = true
			warn("[Cinematic] Visuals."..name.." failed: "..tostring(a))
		end
		return nil
	end
	return a
end

-- The sound pass and voice-over (Shared/IntroAudio); optional, every call pcall'd.
function Cinematic:_audio(method, ...)
	if self.audio == nil then
		local ok, mod = pcall(function() return require(script.Parent:WaitForChild("IntroAudio", 2)) end)
		local made, a = false, nil
		if ok and mod then made, a = pcall(mod.get or mod.new) end
		self.audio = made and a or false
		if not self.audio then warn("[Cinematic] no intro audio: "..tostring(made and "" or a or mod)) end
	end
	local a = self.audio
	if not a then return end
	local ok, err = pcall(a[method], a, ...)
	if not ok and not self.visWarned["audio."..method] then
		self.visWarned["audio."..method] = true
		warn("[Cinematic] IntroAudio:"..method.." failed: "..tostring(err))
	end
end

function Cinematic:_place(model, cf)
	if not model then return end
	local f = self.visuals and self.visuals.place
	if type(f) == "function" and pcall(f, model, cf) then return end
	pcall(model.PivotTo, model, cf)
end

function Cinematic:duration()
	return self.total
end

-- How long the intro really runs, in seconds (its cut's time through Cinematic.rateAt).
function Cinematic:realDuration()
	return Cinematic.realBetween(0, self.total)
end

-- Resolve the venue and the exit, build or move the stage set, lay out the getaway and the
-- replicas. Yields (streaming, building); safe to call again (replays reuse everything).
function Cinematic:prepare()
	local player = Players.LocalPlayer
	self.blackFrom = self.blackFrom or os.clock() -- (the log's line on the black before the premiere: from the first prepare)
	if IntroCast and not self.castTried then pcall(IntroCast.warm) end -- (IntroCast: the R15 people start building now, once a premiere; attached at the end of prepare)
	local opts = self.opts
	local stageCF = opts.stageAnchor or findStageAnchor(self:_map())
	local exitCF = opts.introExit or findIntroExit(self:_map())
	-- Under StreamingEnabled the venue may not be on this client yet: ask for it.
	if player and (not stageCF or not exitCF) then
		local map = self:_map()
		local hint = map and (map:GetAttribute("VenueCenter") or map:GetAttribute("StageAnchor"))
		if typeof(hint) == "CFrame" then hint = hint.Position end
		if typeof(hint) == "Vector3" then pcall(player.RequestStreamAroundAsync, player, hint, 3) end
		local deadline = os.clock() + 2
		while (not stageCF or not exitCF) and os.clock() < deadline and self:_map() do
			task.wait(0.1)
			stageCF, exitCF = stageCF or findStageAnchor(self:_map()), exitCF or findIntroExit(self:_map())
		end
	end
	if player then
		for _, cf in ipairs({stageCF, exitCF}) do
			if cf then pcall(player.RequestStreamAroundAsync, player, cf.Position, 3) end
		end
	end
	-- Fallbacks: a stage beside the exit's street, or an exit down the road from the stage.
	if not stageCF and exitCF then
		local pos = exitCF.Position - flat(exitCF.LookVector)*120 - flat(exitCF.RightVector)*95
		stageCF = yawFrame(pos, flat(exitCF.RightVector))
	elseif not stageCF then
		stageCF = CF(0, 0, 0)
	end
	local stageGround = self:_ground(stageCF.Position, 10)
	local anchorPos = stageGround or stageCF.Position
	self.groundY = anchorPos.Y
	-- Stage-local frame: the deck centre on the anchor, the audience along its LookVector.
	self.origin = yawFrame(anchorPos, stageCF.LookVector)*ANG(0, PI, 0)*CF(0, 0, -DECK_CENTER_Z)
	if not exitCF then
		local o = self.origin
		exitCF = yawFrame(o*V3(140, 0, -60), o:VectorToWorldSpace(V3(0.3, 0, -1)))
	end
	local exitGround = self:_ground(exitCF.Position, 10)
	self.exit = yawFrame(exitGround or V3(exitCF.Position.X, anchorPos.Y, exitCF.Position.Z), exitCF.LookVector)

	-- Instances: one folder in the workspace while playing.
	if not self.folder then
		self.folder = Instance.new("Folder")
		self.folder.Name = "RoadsterIntro"
	end
	if not self.stage then
		self.stage = buildStage()
	end
	self.stage.model.Parent = self.folder
	self.stage.model:PivotTo(self.origin)
	if not self.car then
		self.car = self.visuals.createRoadster(self.folder, self:_look(), self.config)
		self.car.Parent = self.folder
		-- licence plate: the local player's name (Visuals.setPlate)
		local lp = game:GetService("Players").LocalPlayer
		if lp then self:_vis("setPlate", self.car, lp.Name) end
		self.cops = {}
		for i = 1, 2 do
			local cop = self:_vis("createTraffic", self.folder, "Police", i)
			if cop then
				cop.Parent = self.folder
				table.insert(self.cops, {model = cop, i = i})
			end
		end
		local smoke = part(self.folder, "BurnoutSmoke", V3(0.4, 0.4, 0.4), IDENTITY, C(0, 0, 0))
		smoke.Transparency = 1
		self.smokePart = smoke
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(C(236, 238, 242), C(196, 198, 204))
		e.LightEmission = 0.08
		e.LightInfluence = 0.85
		e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 11)})
		e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(1, 1)})
		e.Lifetime = NumberRange.new(1.1, 1.9)
		e.Speed = NumberRange.new(3, 9)
		e.SpreadAngle = Vector2.new(60, 60)
		e.Drag = 1.5
		e.Acceleration = V3(0, 2, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-30, 30)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = 0
		e.Enabled = false
		e.Parent = smoke
		self.smoke = e
	else
		self:_vis("applyCustomization", self.car, self:_look(), self.config)
	end
	self:_vis("setFlight", self.car, false, 0)

	-- The route: down the stage ramp, out to the nearest road, along the roads to IntroExit.
	local o = self.origin
	local start = o*RAMP_FOOT
	local startDir = o:VectorToWorldSpace(RAMP_DIR)
	local exitPos, exitDir = self.exit.Position, self.exit.LookVector
	local lineUp = exitPos - exitDir*LINEUP
	local points = {start, start + startDir*16}
	local rn = self:_roadNetwork()
	local route = rn and routePoints(rn, start + startDir*16, lineUp)
	local entryIndex
	if route then
		-- Trim route points that overshoot the line-up point along the exit direction.
		while #route > 0 and (route[#route] - lineUp):Dot(exitDir) > -6 do table.remove(route) end
		entryIndex = #points + 1
		for _, p in ipairs(route) do table.insert(points, p) end
	end
	-- A straight run-in along the exit's facing, so the car arrives lined up with IntroExit.
	-- (The ramp's run-off point stays free: if the street lies behind the ramp, dropping it
	-- beats a hairpin on the stage apron.)
	local fixed = {[1] = true}
	for _, back in ipairs({LINEUP, LINEUP*0.55, LINEUP*0.2, 0}) do
		table.insert(points, exitPos - exitDir*back)
		fixed[#points] = true
	end
	local path = self:_buildPath(points, fixed)
	self.path = path
	-- Where the road starts (the parked cruisers wait just past it).
	local entryS = path.length*0.25
	if entryIndex and points[entryIndex] then
		local target = points[entryIndex]
		local best = math.huge
		for i, p in ipairs(path.pos) do
			local dd = (V3(p.X, 0, p.Z) - V3(target.X, 0, target.Z)).Magnitude
			if dd < best then best, entryS = dd, path.s[i] end
		end
	end
	self.entryS = clamp(entryS, 20, max(20, path.length*0.5))
	-- Shot length from the distance: a sprint, not a tour.
	self.getaway = clamp(path.length/72 + 0.6, 4.8, 7.2)
	self.total = GETAWAY and RUN_AT + self.getaway or RUN_AT -- the rage-based end is set below
	if self:sceneOn("Cops") then
		self.total = COPS_AT + COPS_LEN -- the police fly-out ends the intro
	end
	self.vmax = path.length/(self.getaway - BURN)
	if IntroCast and not self.castTried then
		-- (IntroCast: waits for the R15 people, at most IntroCast.Config.Wait s from the start; then they stand in for the part people)
		self.castTried = true
		local okCast, castErr = pcall(IntroCast.attach, self.stage)
		if not okCast then warn("[Cinematic] intro cast: "..tostring(castErr)) end
	end
	self:_stageReset()
	self.carHidden = false
	self:_hideCar()
	self:_buildFlyCops()
	self:_poseCops(RUN_AT)
	self:_poseFlyCops(0, 0)
	self:_audio("prepare", self) -- generates the voice lines (yields a little, once)
	if not GETAWAY and RAGE then
		-- the intro ends a beat after the rage; its real length comes from the loaded sound
		local len = self.audio and self.audio.lengthOf and self.audio:lengthOf("Rage")
		self.rageEnd = RAGE_AT + ((type(len) == "number" and len > 0) and len or RAGE_LEN)
		self.total = self.rageEnd + RAGE_HOLD
	end
	self.preparedFresh = true -- (play() right after needs no second prepare: nothing has played since)
end

function Cinematic:_look()
	local look = self.showroom and self.showroom.look or self.opts.equipped
	if type(look) ~= "table" then look = {Paint = "Silver", BoostColor = "Ice", Interior = "Ivory", Wing = "None"} end
	return look
end

----------------------------------------------------------------------------------------
-- Stage posing (all poses are built in stage-local space, then moved by self.origin)
----------------------------------------------------------------------------------------
function Cinematic:_push(p, cf)
	local n = #self.parts + 1
	self.parts[n] = p
	self.cframes[n] = self.origin*cf
end

function Cinematic:_flush()
	local parts, cfs = self.parts, self.cframes
	if self.folder and self.folder:IsDescendantOf(workspace) then
		workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	else
		for i, p in ipairs(parts) do p.CFrame = cfs[i] end
	end
	table.clear(parts)
	table.clear(cfs)
end

function Cinematic:_posePresenter(p)
	local st = self.stage
	local rig = st.presenter
	if rig.r15 then -- (IntroCast: the R15 presenter)
		self:_push(rig.r15.root, IntroCast.pose(rig.r15, p.root or st.presenterMark, p.pose or EMPTY))
		IntroCast.face(rig.r15, p.face or EMPTY)
		return
	end
	local out = rigPose(rig, p.root or st.presenterMark, p.pose or EMPTY, self.poseScratch)
	for name, cf in pairs(out) do
		local b = rig.bones[name]
		if b then self:_push(b, cf) end
	end
	local face = p.face or EMPTY
	local k = rig.k
	local head = out.Head
	local fz = -0.6*k - 0.012
	local brow, slant = face.brow or 0, face.slant or 0
	local eyes, mouth = face.eyes or 1, face.mouth or 0
	for _, s in ipairs(SIDES) do
		local sx = s[2]
		local eye = rig.face["Eye"..s[1]]
		local eyeSize = V3(0.13*(1 + 0.25*max(0, eyes - 1)), 0.22*eyes, 0.05)*k
		if eye.Size ~= eyeSize then eye.Size = eyeSize end
		self:_push(eye, head*CF(sx*0.21*k, 0.08*k, fz))
		self:_push(rig.face["Brow"..s[1]], head*CF(sx*0.22*k, (0.27 + 0.09*brow)*k, fz)*ANG(0, 0, -sx*slant*0.5))
	end
	local mouthSize = V3((0.46 - 0.2*mouth)*k, (0.08 + 0.32*mouth)*k, 0.05*k)
	local m = rig.face.Mouth
	if (m.Size - mouthSize).Magnitude > 1e-3 then m.Size = mouthSize end
	self:_push(m, head*CF(0, (-0.25 - 0.06*mouth)*k, fz))
end

local ARM_DOWN = {0.08, 0.1, 0, 0}
function Cinematic:_poseCrowd(t, cues)
	local cheerAt, cheerUntil, recoilAt = cues.cheerAt or 1e9, cues.cheerUntil or 1e9, cues.recoilAt or 1e9
	local pose = self.crowdPose
	local armL, armR = self.crowdArmL, self.crowdArmR
	for _, m in ipairs(self.stage.crowd) do
		local tt = t - m.delay
		local cheer = smooth((tt - cheerAt)/0.35)*(1 - smooth((tt - cheerUntil)/0.35))
		local recoil = smooth((tt - recoilAt)/0.4)
		local calm = 1 - recoil
		local ph = m.phase
		pose.lift = 0.4*m.rig.k*abs(sin(t*6.4 + ph))*cheer*calm
		pose.pitch = 0.2*recoil + 0.025*sin(t*0.9 + ph)
		pose.roll = 0.035*sin(t*1.3 + ph)*calm
		pose.yaw = 0.07*sin(t*0.6 + ph*1.7)
		pose.headPitch = -0.1*cheer - 0.05*recoil
		local look = smooth((tt - recoilAt - 0.8)/0.5)
		pose.headYaw = 0.12*sin(t*0.8 + ph)*calm + look*m.lookDir*0.6
		pose.headRoll = 0
		-- Arms: down -> filming / cheering -> recoil flare.
		local up = 2.9 + 0.14*sin(t*7.4 + ph)
		local flareP, flareA = 1.3 + 0.5*m.style, 0.7 + 0.3*m.style
		local lp = lerp(ARM_DOWN[1], up, cheer)
		local la = lerp(ARM_DOWN[2], 0.35, cheer)
		local rp, ra
		if m.phone then
			rp, ra = 2.25 + 0.04*sin(t*1.1 + ph), 0.1
		else
			rp, ra = lp, la
		end
		armL[1], armL[2] = lerp(lp, flareP, recoil), lerp(la, flareA, recoil)
		armR[1], armR[2] = lerp(rp, m.phone and 0.5 or flareP, recoil), lerp(ra, m.phone and 0.2 or flareA, recoil)
		pose.armL, pose.armR = armL, armR
		if m.r15 then -- (IntroCast: an R15 guest)
			self:_push(m.r15.root, IntroCast.pose(m.r15, m.base*CF(0, 0, 0.9*recoil), pose))
			IntroCast.guestFace(m.r15, t, cheer, recoil)
			continue
		elseif m.hidden then
			continue
		end
		local out = rigPose(m.rig, m.base*CF(0, 0, 0.9*recoil), pose, self.poseScratch)
		for name, cf in pairs(out) do
			local b = m.rig.bones[name]
			if b then self:_push(b, cf) end
		end
		local open = recoil > 0.5
		if open ~= m.open then
			m.open = open
			m.mouth.Size = open and m.mouthOpen or m.mouthClosed
		end
	end
end

function Cinematic:_poseSpots(t, focus, level)
	local st = self.stage
	local f = smooth(focus)
	for _, spot in ipairs(st.spots) do
		local target = spot.sweep(t):Lerp(spot.focus, f)
		self:_push(spot.head, CFrame.lookAt(spot.pos, target))
		spot.att.Position = target
		spot.beam.Width1 = max(1.5, (target - spot.pos).Magnitude*spot.spread)
		spot.light.Brightness = spot.base*level*(1 + 0.5*f)
	end
	for _, s in ipairs(st.searchlights) do
		local target = s.sweep(t)
		self:_push(s.head, CFrame.lookAt(s.pos, target))
		s.att.Position = target
	end
	st.keyLight.Brightness = 9*smooth((focus - 0.4)/0.6)
end

function Cinematic:_setHouse(level)
	local st = self.stage
	if st.houseLevel and abs(st.houseLevel - level) < 0.01 then return end
	st.houseLevel = level
	for _, h in ipairs(st.houseLights) do
		h.light.Brightness = 1.4*level
		h.globe.Color = C(70, 56, 44):Lerp(C(255, 210, 160), level)
	end
end

-- state = {t, curtain (0..1), platformAngle, spotFocus (0..1), spotLevel (0..1), house (0..1),
--          presenter = {root, pose, face}, crowd = {cheerAt, cheerUntil, recoilAt}}
function Cinematic:_stagePose(state)
	local st = self.stage
	local t = state.t or 0
	self:_push(st.platform, st.platformBase*ANG(0, state.platformAngle or 0, 0))
	local u = clamp(state.curtain or 0, 0, 1)
	for _, entry in ipairs(st.curtain) do self:_push(entry.part, curtainPose(entry, u)) end
	self:_poseSpots(t, state.spotFocus or 0, state.spotLevel or 0.6)
	self:_setHouse(state.house or 1)
	self:_posePresenter(state.presenter or EMPTY)
	self:_poseCrowd(t, state.crowd or EMPTY)
	self:_flush()
end

function Cinematic:_stageReset()
	local st = self.stage
	if not st then return end
	for _, m in ipairs(st.crowd) do
		if m.open then
			m.open = false
			m.mouth.Size = m.mouthClosed
		end
	end
	self:_stagePose({t = 0, curtain = 0, platformAngle = 0, spotFocus = 0, spotLevel = 0.6, house = 1,
		presenter = {root = st.presenterMark, pose = EMPTY, face = EMPTY}, crowd = EMPTY})
end

----------------------------------------------------------------------------------------
-- Presenter choreography
----------------------------------------------------------------------------------------
-- Hand targets for the presenter's arm IK, in torso space (rig units; the torso centre is
-- the origin, the rig faces -Z, the head centre sits at (0, 1.6, 0)).
local L_IDLE, L_IDLE_BEND = V3(-1.6, -1.2, -0.3), V3(-0.3, 0, 1)
local L_WAVE_BEND = V3(-1, -0.6, 0.2)
local L_TALK_BEND = V3(-0.6, -1, 0.3)
local L_PRESENT, L_PRESENT_BEND = V3(-3.25, 1, -1.2), V3(0, -1, 0.5)
local L_HEAD, L_HEAD_BEND = V3(-0.95, 1.75, -0.25), V3(-1, 0.5, 0.2)
local R_MIC, R_MIC_BEND = V3(0.45, 0.75, -0.75), V3(1, -1, 0)
local R_LOW, R_LOW_BEND = V3(0.95, 0.05, -0.9), V3(1, -1, 0.3)
local R_DROP, R_DROP_BEND = V3(1.6, -0.75, -0.6), V3(0.6, -1, 0.6)

function Cinematic:_presenterAt(t)
	local marks = self.stage.marks
	-- the beats from the reveal on were set for the shorter text-to-speech line: LATER s later now
	local tl = t - LATER
	local look = win(tl, 8.55, 8.95)*(1 - win(tl, 9.5, 9.7))
	local shock = win(tl, 9.62, 9.92)
	local step = win(tl, 10.15, 10.65)
	local present = win(t, CHEER_AT - 0.2, CHEER_AT + 0.2)*(1 - win(tl, 8.6, 9.1))
	local yaw = 0.55*look - 0.62*win(tl, 9.6, 10) + 0.12*present
	local root = marks.presenter*ANG(0, yaw, 0)*CF(0, 0, 0.9*step)

	-- Left hand: idle, wave to the crowd, talk, present the curtain (on "Roadster"), then to the head.
	local wave = win(t, 1.0, 1.35)*(1 - win(t, 2.6, 2.95))
	local talk = win(t, LINE_AT - 0.05, LINE_AT + 0.35)*(1 - win(t, CHEER_AT - 0.3, CHEER_AT))
	local toHead = win(tl, 10.25, 10.6)
	local hand = L_IDLE:Lerp(V3(-2.3 + 0.25*sin(t*9), 2.1, -0.4), wave)
	local bend = L_IDLE_BEND:Lerp(L_WAVE_BEND, wave)
	hand = hand:Lerp(V3(-1.7 + 0.12*sin(t*2.6), -0.1 + 0.15*sin(t*3.3), -0.95), talk)
	bend = bend:Lerp(L_TALK_BEND, talk)
	hand, bend = hand:Lerp(L_PRESENT, present), bend:Lerp(L_PRESENT_BEND, present)
	hand, bend = hand:Lerp(L_HEAD, toHead), bend:Lerp(L_HEAD_BEND, toHead)
	local L = self.armL
	L.hand, L.bend = hand, bend

	-- Right hand holds the microphone at the mouth; it sinks when the car is gone.
	local drop = win(tl, 10.15, 10.5)
	local R = self.armR
	R.hand = R_MIC:Lerp(R_LOW, look):Lerp(R_DROP, drop)
	R.bend = R_MIC_BEND:Lerp(R_LOW_BEND, look):Lerp(R_DROP_BEND, drop)

	local rageEnd = self.rageEnd or (RAGE_AT + RAGE_LEN)
	-- (the rage beats only with RAGE: the Shock scene is cut, the presenter just stands aghast)
	local talking = win(t, LINE_AT + 0.05, LINE_AT + 0.15)*(1 - win(t, LINE_END - 0.05, LINE_END + 0.1)) + (if RAGE then win(t, RAGE_AT, RAGE_AT + 0.1)*(1 - win(t, rageEnd - 0.15, rageEnd)) else 0)
	local shake = win(tl, 11.0, 11.3)*(1 - win(tl, 11.85, 12))
	local pose = self.presenterPose
	pose.lift = 0
	pose.yaw = 0.25*present + 0.42*look
	pose.pitch = -0.07*look + 0.13*win(tl, 9.7, 10.1)
	pose.roll = 0.02*sin(t*1.1)
	pose.headYaw = 0.22*sin(t*0.7)*(1 - look)*(1 - shock) + 0.95*look + 0.24*sin(t*8.5)*shake
	pose.headPitch = 0.05*sin(t*5.3)*talking - 0.07*shock
	pose.headRoll = 0
	pose.armL, pose.armR = L, R
	pose.legL = -0.35*sin(PI*win(tl, 10.15, 10.4))
	pose.legR = 0.3*sin(PI*win(tl, 10.35, 10.65))

	local face = self.face
	-- the mouth follows the recording's loudness (IntroAudio's envelope: shut in its pauses),
	-- else (the text-to-speech fallback) a generic chatter
	local chatter = 0.12 + 0.3*abs(sin(t*12.5))*(0.6 + 0.4*sin(t*3.1))
	local audio = self.audio
	if audio and audio.envelope then
		local okEnv, e = pcall(audio.envelope, audio, "Presenter1", t - LINE_AT)
		if okEnv and type(e) == "number" then chatter = 0.04 + 0.5*e end
	end
	local confused = win(tl, 8.7, 9.0)*(1 - shock)
	face.brow = 0.15 + 0.25*confused + 0.85*shock
	face.slant = 0.15 + 0.3*confused + 0.8*shock
	face.eyes = 1 + 0.5*shock
	local mouth = 0.04 + chatter*talking
	if shock > 0 then
		-- Gaping O, opening and closing while the line is spoken.
		local line = if RAGE then win(t, RAGE_AT, RAGE_AT + 0.1)*(1 - win(t, rageEnd - 0.15, rageEnd)) else 0
		mouth = lerp(mouth, lerp(0.92, 0.45 + 0.5*abs(sin(t*11)), line), shock)
	end
	face.mouth = clamp(mouth, 0, 1)
	for _, b in ipairs({1.7, 4.6, 7.2 + LATER}) do
		if abs(t - b) < 0.07 then face.eyes = 0.12 end
	end
	-- RAGE (user: "the yell at last scene the man needs to match his expression to the sound"):
	-- angry brows, squinted eyes, a wide yelling mouth, both fists up and shaking, leaning in,
	-- head shaking; everything scaled by the rage sound's own loudness envelope (IntroAudio).
	local rageOn = if RAGE then win(t, RAGE_AT - 0.06, RAGE_AT + 0.08)*(1 - win(t, rageEnd, rageEnd + 0.3)) else 0
	if rageOn > 0 then
		local env = 0.75 + 0.25*sin(t*17)
		local a = self.audio
		if a and a.envelope then
			local okEnv, e = pcall(a.envelope, a, "Rage", t - RAGE_AT)
			if okEnv and type(e) == "number" then env = e end
		end
		local k = rageOn*(0.45 + 0.55*env)
		local shakeX, shakeY = 0.16*env*sin(t*31), 0.12*env*sin(t*23 + 1)
		L.hand = L.hand:Lerp(V3(-1.45 + shakeX, 1.25 + shakeY, -0.75), rageOn)
		L.bend = L.bend:Lerp(V3(-1, -0.4, 0.3), rageOn)
		R.hand = R.hand:Lerp(V3(1.45 - shakeX, 1.25 - shakeY, -0.75), rageOn)
		R.bend = R.bend:Lerp(V3(1, -0.4, 0.3), rageOn)
		pose.lift = 0.08*k*abs(sin(t*14))
		pose.pitch = lerp(pose.pitch, 0.22 + 0.08*env, rageOn)
		pose.headYaw = lerp(pose.headYaw, 0.28*env*sin(t*19), rageOn)
		pose.headPitch = lerp(pose.headPitch, -0.12 - 0.08*env, rageOn)
		face.brow = lerp(face.brow, -0.7, rageOn)
		face.slant = lerp(face.slant, -1.1, rageOn)
		face.eyes = lerp(face.eyes, 0.62, rageOn)
		face.mouth = lerp(face.mouth, clamp(0.55 + 0.45*env, 0, 1), rageOn)
	end
	local p = self.presenterState
	p.root, p.pose, p.face = root, pose, face
	return p
end

function Cinematic:_stageState(t)
	local st = self.stateTable
	st.t = t
	st.curtain = smoother((t - CURTAIN_AT)/CURTAIN_TIME)
	st.platformAngle = 0.35*t
	st.spotFocus = win(t, SNAP_AT, SNAP_AT + 0.3)
	st.spotLevel = 0.7 + 0.3*st.spotFocus
	st.house = 1 - 0.45*win(t, REVEAL_AT, REVEAL_AT + 0.6)
	st.presenter = self:_presenterAt(t)
	return st
end

-- Stage shots, built in stage-local space.
function Cinematic:_stageCamera(t)
	local mark = self.stage.marks.presenter.Position
	local cf, fov
	if t < SHOTS[2].t0 then
		local u = smoother(t/3.2)
		local eye = V3(16, 30, 70):Lerp(V3(5.5, 12.8, 47), u)
		local target = V3(0, 14.5, 0):Lerp(V3(-1, 9.2, -2), u)
		cf, fov = CFrame.lookAt(eye, target), lerp(52, 46, u)
	elseif t < SHOTS[3].t0 then
		local u = sine((t - SHOTS[2].t0)/(SHOTS[2].t1 - SHOTS[2].t0))
		local eye = (mark + V3(5.6, 4.5, 11.6)):Lerp(mark + V3(3.1, 4.8, 11), u)
		cf, fov = CFrame.lookAt(eye, mark + V3(0.3, 4.6, 0)), lerp(37, 34, u)
	elseif t < SHOTS[4].t0 then
		local u = sine((t - SHOTS[3].t0)/(SHOTS[3].t1 - SHOTS[3].t0))
		local eye = V3(0, 13.2, 49):Lerp(V3(0, 11.6, 40.5), u)
		local target = V3(0, 8.6, -2):Lerp(V3(0, 5.6, -8), u)
		cf, fov = CFrame.lookAt(eye, target), lerp(44, 40, u)
	else
		local u = cubic((t - SHOTS[4].t0)/2.2)
		local head = (self.presenterState.root or self.stage.marks.presenter)*V3(0, 5.75, 0)
		local eye = V3(-21.6, 7.6, 20.5):Lerp(V3(-20.3, 8.2, 16.6), u)
		local target = V3(-10, 6.5, 0):Lerp(head, u)
		-- no handheld wobble (user: "dont have camera shake on intro"): a smooth push-in only
		cf, fov = CFrame.lookAt(eye, target), lerp(34, 26, u)
	end
	return self.origin*cf, fov
end

----------------------------------------------------------------------------------------
-- The getaway (shot 5)
----------------------------------------------------------------------------------------
-- Car distance along the path and its speed at shot time tau (seconds since RUN_AT).
function Cinematic:_carAt(tau)
	local span = self.getaway - BURN
	local frac, rate = profile((tau - BURN)/span)
	return self.path.length*frac, self.path.length*rate/span
end

-- The stolen car is nowhere to be seen until the getaway: parked out of sight under the set.
function Cinematic:_hideCar()
	if self.carHidden then return end
	self.carHidden = true
	self:_place(self.car, self.origin*CF(0, -200, 0))
	if self.smokePart then self.smokePart.CFrame = self.origin*CF(0, -200, 0) end
end

-- Pose the car for shot time t; returns its CFrame and speed.
function Cinematic:_poseCar(t, dt, snap)
	self.carHidden = false
	local path = self.path
	local tau = t - RUN_AT
	local s, v = self:_carAt(tau)
	self.carS = s
	local carCF, curv = pathFrame(path, s, 0)
	if tau < BURN + 0.25 then
		-- Wheelspin: the tail squirms on the spot, then the car hooks up and goes.
		local w = 1 - smooth((tau - BURN)/0.25)
		carCF *= CF(0, 0, 4)*ANG(0, 0.05*sin(t*38)*w, 0)*CF(0, 0, -4)
	end
	-- Body roll toward the outside of a turn, a nose dip while braking into IntroExit.
	local lean = clamp(curv*v*v*0.00055, -0.06, 0.06)
	local brake = (tau > self.getaway*0.7) and clamp((self.vmax*0.9 - v)/max(1, self.vmax), 0, 1) or 0
	carCF *= CF(0, 2, 0)*ANG(-0.03*brake*(1 - smooth((tau - self.getaway + 0.15)/0.15)), 0, lean)*CF(0, -2, 0)
	-- Settle exactly onto IntroExit's heading (even if the road arrives at an angle), so the
	-- last frame matches the spawn and the driving camera.
	local settle = smooth((s - (path.length - SETTLE))/SETTLE)
	if settle > 0 then
		local target = self.exit.Rotation
		carCF = CF(carCF.Position:Lerp(self.exit.Position, smooth((s - (path.length - 4))/4)))*carCF.Rotation:Lerp(target, settle)
	end
	self:_place(self.car, carCF)
	local spin = (tau < BURN) and 190 or v
	self:_vis("animate", self.car, dt or 0, {speed = spin, steer = clamp(curv*18, -1, 1), thrust = 0, time = t, height = 0})
	-- Tyre smoke: the burnout, then a thinning trail as it launches.
	self.smokePart.CFrame = carCF*CF(0, 0.4, 5.2)
	if not snap and dt and dt > 0 and tau >= 0 and tau < BURN + 0.7 then
		self.smokeDebt = (self.smokeDebt or 0) + dt*((tau < BURN) and 70 or 70*(1 - (tau - BURN)/0.7))
		local n = floor(self.smokeDebt)
		if n > 0 then
			self.smokeDebt -= n
			self.smoke:Emit(n)
		end
	end
	return carCF, v
end

-- The two cruisers wait across the lanes past the venue exit, pull out once the car has
-- gone by and chase it, dropping back as it stops (lights flashing all along).
function Cinematic:_poseCops(t)
	if not GETAWAY then
		-- they belong to the cut getaway: out of sight under the set (the last scene's flying
		-- cruisers are the in-game police model, see _poseFlyCops)
		if not self.copsParked then
			self.copsParked = true
			for _, cop in ipairs(self.cops or EMPTY) do
				self:_place(cop.model, self.origin*CF(0, -220, 0))
			end
		end
		return
	end
	local path = self.path
	local tau = t - RUN_AT
	local s = self:_carAt(tau)
	local endGap = smooth((tau - self.getaway*0.7)/(self.getaway*0.3))
	for _, cop in ipairs(self.cops) do
		local side = (cop.i == 1) and -1 or 1
		local parkS, goAt = self:_copPlan(cop.i)
		local go = tau - goAt
		local cs, lateral, yaw
		if go <= 0 then
			cs, lateral, yaw = parkS, side*13, side*1.15
		else
			local run = self.vmax*1.05*(go - 0.6*(1 - math.exp(-go/0.6)))
			local gap = lerp(24 + 14*(cop.i - 1), 56 + 16*(cop.i - 1), endGap)
			cs = max(parkS, min(parkS + run, s - gap))
			local turn = smooth(go/0.9)
			lateral = lerp(side*13, side*5, turn)
			yaw = lerp(side*1.15, 0, turn)
		end
		self:_place(cop.model, pathFrame(path, cs, lateral)*ANG(0, yaw, 0))
		self:_vis("setPoliceLights", cop.model, t + cop.i*0.23)
	end
end

-- Cruiser i's parking spot (arc length) and the shot time (since RUN_AT) it would pull out:
-- never now, they stay parked (the chase was cut from the intro).
function Cinematic:_copPlan(i)
	local parkS = min(self.entryS + 12 + 20*(i - 1), self.path.length*0.6)
	return parkS, math.huge
end

-- Where the getaway camera stands (arc length): downstream of both parked cruisers.
function Cinematic:_camS()
	return min(self.entryS + 60, self.path.length*0.75)
end

-- Shot time (since RUN_AT) at which the car reaches arc length s (bisection on the profile).
function Cinematic:_timeAtS(s)
	local lo, hi = 0, self.getaway
	for _ = 1, 24 do
		local mid = (lo + hi)/2
		if self:_carAt(mid) < s then lo = mid else hi = mid end
	end
	return hi
end

-- Keep a camera eye out of the map's geometry: pull it toward the subject if blocked.
-- Thin occluders (posts, poles, lamp standards) are looked past: snapping the eye in for a
-- pole that crosses the line for a frame or two jerks the shot worse than the pole does.
local function thin(inst)
	if not inst:IsA("BasePart") then return false end
	local size = inst.Size
	return math.max(size.X, size.Z) < 6 or (size.Y < 6 and math.min(size.X, size.Z) < 3)
end
function Cinematic:_clearEye(eye, subject)
	local from = subject
	for _ = 1, 4 do
		local hit = self:_occlusion(from, eye)
		if not hit then return eye end
		if not thin(hit.Instance) then return hit.Position + (subject - eye).Unit*1.5 end
		-- A thin post between lens and subject would fill the foreground: hide it locally
		-- for the rest of the intro (restored in _restore).
		self.hiddenPosts = self.hiddenPosts or {}
		if not self.hiddenPosts[hit.Instance] then
			self.hiddenPosts[hit.Instance] = hit.Instance.LocalTransparencyModifier
			hit.Instance.LocalTransparencyModifier = 1
		end
		from = hit.Position + (eye - from).Unit*0.2
		if (eye - from):Dot(eye - subject) <= 0 then return eye end
	end
	return eye
end

function Cinematic:_getawayCamera(t, carCF)
	local tau = t - RUN_AT
	local path = self.path
	if t < SWING_AT then
		-- At the venue exit, low beside the road: the car bursts out toward the camera and
		-- the camera pans to follow it past the parked cruisers.
		-- Downstream of both parked cruisers (they wait at entryS + 12 and + 32, 13 studs
		-- off the centre line), so they frame the shot instead of filling the lens.
		local base = pathFrame(path, self:_camS(), 0)
		local eye = base*V3(16, 3.4, 0)
		local subject = carCF*V3(0, 2, 0)
		eye = self:_clearEye(eye, base*V3(0, 2, 0))
		-- The eye stays put while the car moves, so also hide any thin post that crosses the
		-- line to the car itself (only thin ones: the eye never jumps mid-shot).
		local from = subject
		for _ = 1, 4 do
			local hit = self:_occlusion(from, eye)
			if not hit or not thin(hit.Instance) then break end
			self.hiddenPosts = self.hiddenPosts or {}
			if not self.hiddenPosts[hit.Instance] then
				self.hiddenPosts[hit.Instance] = hit.Instance.LocalTransparencyModifier
				hit.Instance.LocalTransparencyModifier = 1
			end
			from = hit.Position + (eye - from).Unit*0.2
		end
		local u = smooth(tau/(SWING_AT - RUN_AT))
		return CFrame.lookAt(eye, subject:Lerp(subject + carCF.LookVector*6, u)), lerp(50, 44, u)
	end
	-- The swing: from the car's right flank (the car in the middle of the frame) to the chase
	-- camera behind it, arriving exactly as the car stops on IntroExit.
	local u = clamp((t - SWING_AT)/(self.total - SWING_AT), 0, 1)
	local e = sine(u)
	local eyeLocal = bezier(V3(15, 3.2, -9), V3(16, 5.5, 5), V3(6, 6, 15), FINAL_EYE, e)
	-- aim at the car itself (no police behind it any more), then ahead like the chase camera
	local aimLocal = V3(0, 2, 0):Lerp(FINAL_AIM, smooth((u - 0.25)/0.65))
	-- The camera rides a smoothed heading (the path direction over +-32 studs), so street
	-- corners don't whip it around; over the run-in it settles onto IntroExit's heading.
	local s = self.carS or 0
	local behind, ahead = pathAt(path, s - 32), pathAt(path, s + 32)
	local heading = (ahead - behind).Magnitude > 1 and flat(ahead - behind) or flat(carCF.LookVector)
	heading = flat(heading:Lerp(flat(self.exit.LookVector), smooth((s - (path.length - SETTLE))/SETTLE)))
	local base = CFrame.lookAt(carCF.Position, carCF.Position + heading)
	local eye = self:_clearEye(base*eyeLocal, carCF*V3(0, 2.5, 0))
	return CFrame.lookAt(eye, base*aimLocal, UP), lerp(46, FINAL_FOV, e)
end

----------------------------------------------------------------------------------------
-- The police fly-out (shot 4, COPS; user 2026-10-23: "cops ... come out flying with the jets
-- under them and speed off past camera as we hear the engine go past the camera")
----------------------------------------------------------------------------------------
-- The lead cruiser's flight, stage-local (the audience at +Z): on the ground behind the back wall
-- (hidden), straight up over it on the jets, over the stage (clear of the header at 27-28.5 and
-- the front truss at 25.6-26.2), down over the crowd, past the low camera behind the crowd, then
-- away over the plaza. A cruiser's body sits on its root (ground centre) up to ~5.5 above it.
local COP_PATH = {
	V3(0, 1.5, -44), V3(0, 15, -43), V3(0, 32, -32), V3(1, 33, -8), V3(3, 29.5, 14), V3(5, 18, 42),
	V3(8, 9, 70), V3(10, 10, 100), V3(12, 18, 150), V3(14, 34, 230), -- climbing away (the downtown blocks are north of the plaza)
}
-- Each cruiser: an offset from the lead's path (stage-local x / z) and its lift-off (s after COPS_AT).
-- 2026-10-25 (user: "add more cop cars too in last scene"): a second wave of three behind the first,
-- passing the camera 14-31 studs off (the first three 10-22) by ~2.75 s, before the picture fades.
local COP_FORMATION = {
	{ x = 0, z = 0, delay = 0.05 }, { x = -7, z = -5, delay = 0.33 }, { x = 6, z = -8, delay = 0.58 },
	{ x = -15, z = -13, delay = 0.8 }, { x = 2, z = -17, delay = 1.0 }, { x = -8, z = -21, delay = 1.2 },
}
local COPS_LOW = 4 -- cruisers on the Low graphics setting (a player's pick; every device defaults to High)
-- Speed along the path: lift-off at min (studs/s), full speed by `accel` s (smoothstep in between)
local COP_SPEED = { min = 16, max = 195, accel = 1.75 }
local COPS_PRE = 0.6 -- s before the cut the cruisers are posed behind the wall (their sirens pre-lap)
-- The low camera behind the crowd, stage right (stage-local), where it looks first (where the
-- cruisers come up over the wall), and how far its aim may follow them (soft limits).
local COPS_CAM = { eye = V3(23, 3.2, 72), look = V3(-2, 21, -28), fov = 58, maxYaw = math.rad(50), maxPitch = math.rad(26), lag = 0.32 }
Cinematic.CopsScene = { path = COP_PATH, formation = COP_FORMATION, speed = COP_SPEED, camera = COPS_CAM, at = COPS_AT, len = COPS_LEN }

-- An arc-length table for a smooth curve through points (Catmull-Rom).
local function buildFlight(points)
	local pos, acc = {}, {}
	local n = #points
	local total, prev = 0, nil
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = points[max(1, i - 1)], points[i], points[i + 1], points[min(n, i + 2)]
		local steps = max(4, math.ceil((p2 - p1).Magnitude/1.5))
		for k = (i == 1) and 0 or 1, steps do
			local q = catmull(p0, p1, p2, p3, k/steps)
			if prev then total += (q - prev).Magnitude end
			pos[#pos + 1] = q
			acc[#acc + 1] = total
			prev = q
		end
	end
	return {pos = pos, s = acc, length = total}
end

-- Position and unit tangent at arc length s (straight on past either end).
local function flightAt(f, s)
	local pos, acc = f.pos, f.s
	local n = #pos
	if s <= 0 then
		local d = (pos[2] - pos[1]).Unit
		return pos[1] + d*s, d
	elseif s >= f.length then
		local d = (pos[n] - pos[n - 1]).Unit
		return pos[n] + d*(s - f.length), d
	end
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = (lo + hi)//2
		if acc[mid] <= s then lo = mid else hi = mid end
	end
	local span = acc[hi] - acc[lo]
	local u = if span > 1e-6 then (s - acc[lo])/span else 0
	local a, b = pos[max(1, lo - 1)], pos[min(n, hi + 1)]
	local tan = b - a
	return pos[lo]:Lerp(pos[hi], u), if tan.Magnitude > 1e-6 then tan.Unit else UP
end

-- Distance flown and speed tau seconds after lift-off.
local function copRun(tau)
	if tau <= 0 then return 0, COP_SPEED.min end
	local S = COP_SPEED
	local x = tau/S.accel
	local area = if x < 1 then x*x*x - x*x*x*x/2 else x - 0.5
	return S.min*tau + (S.max - S.min)*S.accel*area, S.min + (S.max - S.min)*smooth(x)
end

function Cinematic:_buildFlyCops()
	if self.flyCops or not self:sceneOn("Cops") then return end
	self.flyCops = {}
	self.copFlight = buildFlight(COP_PATH)
	local ok, PoliceCar = pcall(function() return require(script.Parent:WaitForChild("PoliceCar", 5)) end)
	if not ok or type(PoliceCar) ~= "table" then
		warn("[Cinematic] no PoliceCar for the fly-out: "..tostring(PoliceCar))
		return
	end
	self.PoliceCar = PoliceCar
	local player = Players.LocalPlayer
	local low = player and (player:GetAttribute("SettingParticles") or 1) < 0.5
	for i, form in ipairs(COP_FORMATION) do
		if low and i > COPS_LOW then break end
		local made, m = pcall(PoliceCar.create, self.folder)
		if made and m then
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("Sound") then
					-- its own siren stays off: the scene's sirens come from IntroAudio
					d.SoundId = ""
					d.Name = "OwnSiren"
				elseif d:IsA("BasePart") then
					d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
				end
			end
			table.insert(self.flyCops, {model = m, i = i, form = form, delay = form.delay, shown = true})
		end
	end
end

-- Cruiser c's frame (stage-local) and speed tau seconds after its lift-off: on the path with its
-- formation offset, facing along it (yaw eased toward the audience while the climb is vertical,
-- nose pitch limited), banked a little into the curve.
function Cinematic:_flyCopFrame(c, tau)
	local f = self.copFlight
	local s, v = copRun(tau)
	local p, tan = flightAt(f, s)
	p += V3(c.form.x, 0, c.form.z)
	local h = V3(tan.X, 0, tan.Z)
	local w = clamp(h.Magnitude/0.6, 0, 1)
	local dir = V3(0, 0, 1):Lerp(if h.Magnitude > 1e-4 then h.Unit else V3(0, 0, 1), w)
	dir = if dir.Magnitude > 1e-4 then dir.Unit else V3(0, 0, 1)
	local pitch = clamp(math.atan2(tan.Y, max(h.Magnitude, 1e-3)), -0.3, 0.26)
	local _, ta = flightAt(f, s - 6)
	local _, tb = flightAt(f, s + 6)
	local ha, hb = V3(ta.X, 0, ta.Z), V3(tb.X, 0, tb.Z)
	local bank = 0
	if ha.Magnitude > 0.2 and hb.Magnitude > 0.2 then
		bank = clamp(-ha.Unit:Cross(hb.Unit).Y*2.5, -0.22, 0.22)
	end
	return CFrame.lookAt(p, p + dir)*ANG(pitch, 0, bank), v, p.Y
end

-- The pack's mean position (stage-local) at intro time t.
function Cinematic:_copsPack(t)
	local sum, n = V3(), 0
	for _, c in ipairs(self.flyCops or EMPTY) do
		local cf = self:_flyCopFrame(c, t - COPS_AT - c.delay)
		sum += cf.Position
		n += 1
	end
	return if n > 0 then sum/n else COPS_CAM.look
end

-- Seconds after COPS_AT at which cruiser i passes closest to the camera (IntroAudio's whooshes).
function Cinematic:copPassAt(i)
	local c
	for _, x in ipairs(self.flyCops or EMPTY) do
		if x.i == i then c = x end
	end
	if not c or not self.copFlight then return 1.5 end
	local best, bestD = 0, math.huge
	for k = 0, 80 do
		local tau = k*0.05
		local d = (self:_flyCopFrame(c, tau).Position - COPS_CAM.eye).Magnitude
		if d < bestD then best, bestD = tau, d end
	end
	return c.delay + best, bestD
end

function Cinematic:_poseFlyCops(t, dt)
	local PC = self.PoliceCar
	if not PC or not self.flyCops then return end
	local on = self:sceneOn("Cops") and t >= COPS_AT - COPS_PRE
	for _, c in ipairs(self.flyCops) do
		if not on then
			if c.shown then
				c.shown = false
				PC.setFlight(c.model, false)
				PC.place(c.model, self.origin*CF(0, -240, 0))
			end
		else
			if not c.shown then
				c.shown = true
				PC.setFlight(c.model, true)
			end
			local cf, v, height = self:_flyCopFrame(c, t - COPS_AT - c.delay)
			PC.place(c.model, self.origin*cf)
			PC.animate(c.model, (dt and dt > 0) and dt or 1/60, {speed = v, steer = 0, chasing = true, near = true, time = t + c.i*0.23, height = height})
		end
	end
end

-- The fly-out's camera: fixed low behind the crowd; its aim starts on the back wall's top (where
-- the cruisers rise) and follows the pack, turned at most ~maxYaw / maxPitch from that first look
-- (soft limits), averaged over the last `lag` s (deterministic: previews match playback). Nothing
-- moves the lens, so nothing shakes.
function Cinematic:_copsCamera(t)
	local C = COPS_CAM
	local eye = C.eye
	local base = C.look - eye
	local yaw0 = math.atan2(-base.X, -base.Z)
	local pitch0 = math.atan2(base.Y, V3(base.X, 0, base.Z).Magnitude)
	local function aim(tt)
		local target = C.look:Lerp(self:_copsPack(tt) + V3(0, 1.5, 0), smooth((tt - COPS_AT - 0.35)/0.7))
		local d = target - eye
		local yaw = (math.atan2(-d.X, -d.Z) - yaw0 + PI)%TAU - PI
		local pitch = math.atan2(d.Y, max(V3(d.X, 0, d.Z).Magnitude, 1e-3)) - pitch0
		return C.maxYaw*math.tanh(yaw/C.maxYaw), C.maxPitch*math.tanh(pitch/C.maxPitch)
	end
	local yaw, pitch, n = 0, 0, 7
	for k = 0, n - 1 do
		local y, p = aim(t - C.lag*k/(n - 1))
		yaw += y
		pitch += p
	end
	local cf = CF(eye)*CFrame.fromEulerAnglesYXZ(pitch0 + pitch/n, yaw0 + yaw/n, 0)
	return self.origin*cf, C.fov
end

----------------------------------------------------------------------------------------
-- Frame driver
----------------------------------------------------------------------------------------
function Cinematic:_cues(t)
	while self.cue <= #CUES and CUES[self.cue][1] <= t do
		local cue = CUES[self.cue]
		self.cue += 1
		if not self.finishing then
			self:_ui(cue[2], cue[3], cue[4], cue[5])
		end
	end
end

function Cinematic:_frame(t, dt, preview)
	local cam = self.camera
	if not preview then self:_cues(t) end
	cam.CameraType = Enum.CameraType.Scriptable
	local cf, fov
	if t < RUN_AT or not GETAWAY then
		self:_stagePose(self:_stageState(t))
		if t >= COPS_AT and self:sceneOn("Cops") then
			cf, fov = self:_copsCamera(t)
		else
			cf, fov = self:_stageCamera(t)
		end
		self:_hideCar()
		self:_poseCops(RUN_AT)
		self:_poseFlyCops(t, dt)
	else
		if not self.inRun then
			self.inRun = true
			self:_stagePose(self:_stageState(RUN_AT)) -- the set freezes as the shot leaves it
		end
		local carCF = self:_poseCar(t, (dt and dt > 0) and dt or 1/60, preview)
		self:_poseCops(t)
		cf, fov = self:_getawayCamera(t, carCF)
	end
	self.lastCamera, self.lastFov = cf, fov
	cam.CFrame = cf
	cam.FieldOfView = fov
	if not preview then
		self:_audio("update", self, t)
		if not GETAWAY and not self.fadeSent and t >= self.total - PICTURE_FADE then
			-- fade to black over the last beat, in step with IntroAudio's outro (user: "at end
			-- make music and sfx fade out"); the caller's own fade then finds it black
			self.fadeSent = true
			self:_ui("fade", 1, Cinematic.realBetween(self.total - PICTURE_FADE, self.total)) -- (real seconds: the picture's last PICTURE_FADE s)
		end
	end
end

function Cinematic:_unbind()
	if self.bound then
		self.bound = false
		pcall(RunService.UnbindFromRenderStep, RunService, self.bindName)
	end
end

-- Take the set and the replicas out of the workspace (kept for a replay).
function Cinematic:_cleanup()
	if self.cleanupTask then
		pcall(task.cancel, self.cleanupTask)
		self.cleanupTask = nil
	end
	if self.smoke then
		self.smoke:Clear()
	end
	if self.folder then self.folder.Parent = nil end
	self.inRun = false
	-- Show the posts the getaway hid from the lens again.
	for part, original in self.hiddenPosts or {} do
		if part.Parent then part.LocalTransparencyModifier = original end
	end
	self.hiddenPosts = nil
end

function Cinematic:_finish(reason, token)
	if self.token ~= token then return end
	self.token += 1
	self:_unbind()
	self.playing = false
	self.finishing = false
	self:_ui("subtitle", nil)
	self:_ui("introLoading", "hide")
	self:_audio("stop", reason, self)
	if reason == "finished" then
		-- Keep the last frame on screen until the caller's fade covers it.
		local myToken = self.token
		self.cleanupTask = task.delay(6, function()
			self.cleanupTask = nil
			if self.token == myToken and not self.playing then self:_cleanup() end
		end)
	else
		self:_cleanup()
	end
	local callback = self.onDone
	self.onDone = nil
	if callback then task.spawn(callback, reason) end
end

function Cinematic:_step(dt, token)
	-- the cut's time runs Cinematic.rateAt times the real time (RATE; x1 in the Natural windows, switched exactly on their cuts)
	local t0 = self.t
	self.t = min(self.total, Cinematic.advance(t0, clamp(dt, 0, 1/15)))
	self:_frame(self.t, Cinematic.advance(t0, max(dt, 0)) - t0)
	if self.t >= self.total and not self.finishing and self.token == token then
		self:_finish("finished", token)
	end
end

function Cinematic:play(onDone)
	if self.playing then self:cancel() end
	self.token += 1
	local token = self.token
	self.onDone = onDone
	self.playing = true
	self.finishing = false
	self.t = 0
	self.cue = 1
	self.fadeSent = false
	self.inRun = false
	self:_ui("showIntro")
	self:_ui("fade", 1, 0)
	task.spawn(function()
		-- (MenuController prepares behind its black and then plays: prepared and nothing played since = ready as it is; 11-07 later, user: "the
		-- timer it takes to play the intro takes so long")
		local p0 = os.clock()
		self:_ui("introLoading", "begin") -- (UI/IntroLoading over the black: MenuController's began it already; a replay's starts here)
		local ok, err = true, nil
		if not self.preparedFresh then
			ok, err = pcall(self.prepare, self)
		end
		self.preparedFresh = false
		local p1 = os.clock()
		if self.token ~= token or not self.playing then return end
		if not ok then
			-- Never leave the player stuck: skip straight on.
			warn("[Cinematic] could not stage the premiere: "..tostring(err))
			self.finishing = true
			self:_finish("skipped", token)
			return
		end
		self.folder.Parent = workspace
		-- (IntroCast: drawn behind the black first, at a few moments of the premiere, until what it shows has come in: user 11-06, "initial animation ->
		-- the assets arent loading in like the crowd before it starts. You see them load in during the animation -> dont do that")
		if IntroCast and IntroCast.settle then
			local settleTo = (if GETAWAY then RUN_AT else self.total) - 0.05
			local times = { 0 }
			for i = 1, 5 do
				table.insert(times, settleTo*i/5)
			end
			pcall(IntroCast.settle, function(at) self:_frame(at, 1/60, true) end, times)
			if self.token ~= token or not self.playing then return end
		end
		do
			-- one line in the log: where the black before the picture went (from the first prepare, MenuController's, 0.32 s after PLAY)
			local s1 = os.clock()
			local from = self.blackFrom or p0
			print(string.format("[Cinematic] the premiere opens %.2f s after its first prepare: prepare %.2f s, play's own prepare %.2f s, settle %.2f s",
				s1 - from, p0 - from, p1 - p0, s1 - p1))
			self.blackFrom = nil
		end
		-- the loading screen (if it came up: the black lasted over its SHOW_AFTER) fills its bar and stays up its readable minimum
		self:_ui("introLoading", "hold")
		if self.token ~= token or not self.playing then return end
		self:_audio("start", self)
		self:_frame(0, 0)
		-- out of it into the first frame: it fades over the picture at the picture's own pace (the black under it goes at once)
		self:_ui("introLoading", "reveal", 0.7)
		self:_ui("fade", 0, 0.7)
		local failed = false
		RunService:BindToRenderStep(self.bindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
			if failed or self.token ~= token or not self.playing then return end
			local okStep, stepErr = pcall(self._step, self, dt, token)
			if not okStep then
				-- Never leave the player stuck in a broken cutscene: stop stepping, fade, hand off.
				failed = true
				warn("[Cinematic] frame failed: "..tostring(stepErr))
				if self.token == token then self:skip() end
			end
		end)
		self.bound = true
	end)
end

-- Fast fade to black, then onDone("skipped"). The fade is left covering the screen.
function Cinematic:skip()
	if not self.playing or self.finishing then return end
	self.finishing = true
	local token = self.token
	self:_ui("subtitle", nil)
	self:_audio("fadeOut", 0.25, self)
	self:_ui("fade", 1, 0.25)
	task.delay(0.27, function()
		if self.token == token then self:_finish("skipped", token) end
	end)
end

-- Stop without a callback and take the set and the replicas away (also after "finished").
function Cinematic:cancel()
	self.token += 1
	self:_unbind()
	local wasPlaying = self.playing
	self.playing = false
	self.finishing = false
	self.onDone = nil
	if wasPlaying then self:_ui("subtitle", nil) end
	self:_ui("introLoading", "hide")
	if self.audio then self:_audio("stop", "cancel", self) end
	self:_cleanup()
end

function Cinematic:isPlaying()
	return self.playing
end

-- Where the real car should appear and the camera the cinematic ends on.
function Cinematic:handoff()
	local spawnCF = self.exit
	if not spawnCF then
		local exitCF = self.opts.introExit or findIntroExit(self:_map())
		spawnCF = exitCF and yawFrame(exitCF.Position, exitCF.LookVector) or CF()
	end
	local camera = self.lastCamera
	if not GETAWAY or not camera or self.t < self.total - 1e-3 then
		-- the chase camera behind the spawn (the intro now ends on the stage, not on the car)
		camera = CFrame.lookAt(spawnCF*FINAL_EYE, spawnCF*FINAL_AIM, spawnCF.UpVector)
	end
	return {spawn = spawnCF, camera = camera, fov = FINAL_FOV}
end

-- Render the frame at time t without playing (no subtitles, no binding). For previews and
-- tests; prepare() must have run.
function Cinematic:pose(t)
	if not self.path then self:prepare() end
	t = clamp(t or 0, 0, self.total)
	self.cue = #CUES + 1
	if self.folder.Parent ~= workspace then self.folder.Parent = workspace end
	if t < RUN_AT then self.inRun = false end
	self.t = t
	self:_frame(t, 1/60, true)
end

function Cinematic:destroy()
	self:cancel()
	if self.audio then self:_audio("destroy", self); self.audio = false end
	if self.folder then self.folder:Destroy() end
	self.folder, self.stage, self.car, self.cops = nil, nil, nil, nil
end

----------------------------------------------------------------------------------------
-- MenuChase: the main menu's background (2026-10-21, user: "instead of being in a garage
-- have animation of player model in a car the tesla roadster running from the police").
-- A looping, client-only, kinematic chase on the real map: the player's own Roadster (their
-- paint and items) with their own avatar at the wheel, three AI-police Teslas with flashing
-- lightbars behind it, along the ring highway's south straight and south-west corner (close
-- to the Home lot, so it is streamed in). No physics: every car rides the road spline, the
-- wheels spin and steer, and the camera cuts between five shots (low tracking shot, chase
-- cam behind the cops, overhead swoop, close-up on the driver, waiting ahead as the pack
-- blasts past). The loop restarts on a cut, so it never shows a jump.
--   local chase = Cinematic.MenuChase.new({visuals =, config =, camera =, look = attrs})
--   chase:start()        -- yields while the route streams in (bounded), then plays
--   chase:setLook(attrs) -- Config.lookAttributes of the equipped items
--   chase:stop()         -- unbind and remove everything
--   chase:pose(t)        -- one frame at loop time t (tests, screenshots)
----------------------------------------------------------------------------------------
local MenuChase = {}
MenuChase.__index = MenuChase
Cinematic.MenuChase = MenuChase

MenuChase.Route = { chain = "Ring", from = "RS_P", back = 2, to = "RW_D", ahead = 1, lane = 16 } -- (back 6 started in the SE bend: the Dolly stood in the grass below the deck)
-- 2026-10-21 (user: "make tesla look way faster in the intro lobby cutscenes when being chased"):
-- 128 studs/s (160 mph, was 80); the cruisers drop back and surge (CopSurge), fast shots open
-- the FOV. No camera shake (user: "dont have camera shake on intro").
MenuChase.Speed = 128
MenuChase.CopSurge = 22 -- studs: how far the cruisers fall back / surge around their gaps
MenuChase.Blend = 0.9 -- seconds of eased blend between two shots (both computed from the same frame)
MenuChase.CopGaps = { 26, 44, 66 } -- studs behind the Roadster
MenuChase.CopLanes = { 5.5, 27.5, 16 }
-- Driver seat in the visual car's frame (ground-level origin, -Z forward): the A-Chassis
-- DriverSeat (-1.3, -1.05, 0.9) under a chassis riding 1.85 high; heads stay under MaxHead.
MenuChase.Seat = CF(-1.3, 0.8, 0.9)
MenuChase.MaxHead = 3.4
-- The shot rotation (2026-10-21 late; user, in order: "change up the camera scenes", "second
-- camera ends way too late", "theres a angle where it looks straight into the brick", "the
-- camera angles where its the same angle twice on same side we cant do that", "the closeup of
-- wheel make it appear after different scene", then "scene 1 and 3 can last longer and go past
-- camera", "last shot in intro scene can also last longer too", "make the camera more to side
-- for the one where it goes right at camera", "the camera that godes up too when it flys",
-- "scene 5 the car shakes and camera follows it"). Rules:
--   * hard cuts only, no camera shake: every camera is placed from the car's GROUND position and
--     an eased, yaw-only heading (`camRot`, never the leaning / flying car frame); the road frame
--     uses a +-12 stud tangent and a 60-stud curvature window, the lean is low-passed;
--   * never behind / following the car, and no shot STARTS after the car has passed; shots 1, 3
--     and the last (passBy) hold while the Roadster and the cruisers go past the lens: the aim
--     follows the pack but its turn is soft-limited (`aimPast`), so the cars sweep out of frame
--     instead of the camera whipping round after them;
--   * six DIFFERENT angles, sides alternating R / L (the list is circular, so the wrap alternates
--     too); right = the car's right (the ring's inner side, the wall ride);
--   * one pass of the list = one pass of the route (R077 .. R105; the loop time resets when shot
--     1 comes round again), so Corner always lands on the SW corner;
--   * every camera position is checked against the map before it is used (`_pickShot`).
MenuChase.Shots = {
	-- low at bumper height on the right, riding ahead of the car and falling back: the car sweeps
	-- toward the lens, past it, then the cruisers
	{ name = "Dolly", len = 3.8, side = "R", passBy = true },
	-- locked beside the left front wheel, wide FOV, the road rushing by (after the Dolly)
	{ name = "Wheel", len = 2.8, side = "L" },
	-- well off to the right of the lane, ahead: the pack charges at it and blasts past beside it
	{ name = "HeadOn", len = 3.05, side = "R", passBy = true },
	-- a tracking shot ahead of the nose, off to the left, looking back at the car and the
	-- cruisers, at a fixed height: the Roadster lifts off on its jets inside the frame
	{ name = "Front", len = 3.6, side = "L", flight = true },
	-- a high drone on the right, tracking with the pack, looking down on the chase
	{ name = "Drone", len = 3.4, side = "R" },
	-- the outside of the SW corner: the car drifts round it and past, the cops behind
	{ name = "Corner", len = 3.9, side = "L", passBy = true },
}
-- Audio (user: "lower volume", "the foward facing camera sfx is too loud", "for the front facing
-- scripted camera the volume is still too loud"). Levels for the whole chase, then a per-shot
-- gain on top: the Front shot's lens rides 15 studs from the engine and ~40 from the sirens
-- (inside their full-volume radius), so it gets the deepest cut; the Wheel shot stays quiet and
-- centred (2D twins). `MenuChase.heard()` measures what the lens hears (tests).
MenuChase.EngineLevel = 0.42 -- the Roadster engine's volume (was 0.75)
MenuChase.SirenLevel = 0.45 -- x the cruisers' own siren volume (1.1)
-- 10-21 late (user: "for the intro make the driving and all the sounds extremely quiet. for ones
-- where the camera is right next to the roadster following it and close to it make those almost
-- silent", then "the scenes the car passes by still lower it but the ones where its on the car
-- need to be silent"): every chase sound x Master (~15 % of before) in the pass-by shots (Dolly,
-- HeadOn, Drone, Corner); the shots ON the car (CloseShots: Wheel, Front, riding with it) are
-- SILENT (CloseLevel 0). The applied level fades linearly over ~0.25 s, so a cut never pops.
MenuChase.Master = 0.15
MenuChase.CloseLevel = 0 -- x Master in the on-car shots: silent
MenuChase.CloseShots = { Wheel = true, Front = true, Drone = true } -- silent shots (user: "top down view make that silent too")
MenuChase.AudioEase = 4 -- the full pass-by level fades in over 1/4 s (linear)
MenuChase.FadeOut = 0.3 -- s: a quiet shot fades to 0 over its last 0.3 s when a silent shot follows
MenuChase.ShotGain = {
	Dolly = { car = 0.8, cops = 0.8 },
	Wheel = { car = 0.3, cops = 0.4 },
	Drone = { car = 0.9, cops = 0.9 },
	Front = { car = 0.16, cops = 0.22 },
	HeadOn = { car = 0.85, cops = 0.7 },
	Corner = { car = 0.85, cops = 0.75 },
}

function MenuChase.new(opts)
	local self = setmetatable({}, MenuChase)
	self.opts = opts or {}
	self.camera = self.opts.camera or workspace.CurrentCamera
	self.visuals = self.opts.visuals
	self.config = self.opts.config or {}
	self.look = self.opts.look or {}
	self.helper = Cinematic.new({ visuals = self.visuals, config = self.config, camera = self.camera })
	self.bindName = "RoadsterMenuChase" .. tostring(math.random(1, 1e9))
	self.t, self.shotIndex, self.shotT = 0, 1, 0
	return self
end

-- The route's points from RoadNetwork's chain (node order = travel direction).
function MenuChase:_points()
	local rn = self.helper:_roadNetwork()
	if not rn or type(rn.Chains) ~= "table" then return nil end
	local R = MenuChase.Route
	for _, chain in ipairs(rn.Chains) do
		if chain.name == R.chain then
			local i0, i1
			for i, n in ipairs(chain.nodes) do
				if n == R.from then i0 = i - R.back end
				if n == R.to then i1 = i + R.ahead end
			end
			if not (i0 and i1) then return nil end
			local pts = {}
			for i = max(1, i0), min(#chain.nodes, i1) do
				local p = rn.Nodes[chain.nodes[i]]
				if typeof(p) == "Vector3" then table.insert(pts, p) end
			end
			return pts
		end
	end
	return nil
end

-- Your avatar, cloned and posed seated (procedural joint angles; no animation assets).
function MenuChase:_avatar()
	local player = Players.LocalPlayer
	local char = player and player.Character
	if not char then return nil end
	local was = char.Archivable
	char.Archivable = true
	local ok, clone = pcall(function() return char:Clone() end)
	char.Archivable = was
	if not ok or not clone then return nil end
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("Tool") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
			d.Anchored = d.Name == "HumanoidRootPart"
			d.LocalTransparencyModifier = 0
		end
	end
	local hum = clone:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then animator:Destroy() end
	end
	-- seated: the in-game driving pose (Shared/DriverPose, 2026-10-21 interior: reclined racing
	-- seat, thighs forward, hands on the yoke), measured upright first for the placement
	local DP = MenuChase._driverPose()
	if DP then
		self.driverMeasure = DP.measure(clone)
		DP.apply(clone, DP.RECLINE)
	else
		local pose = {
			LeftHip = ANG(math.rad(88), 0, math.rad(-4)), RightHip = ANG(math.rad(88), 0, math.rad(4)),
			LeftKnee = ANG(math.rad(-82), 0, 0), RightKnee = ANG(math.rad(-82), 0, 0),
			LeftShoulder = ANG(math.rad(62), 0, math.rad(10)), RightShoulder = ANG(math.rad(62), 0, math.rad(-10)),
			LeftElbow = ANG(math.rad(22), 0, 0), RightElbow = ANG(math.rad(22), 0, 0),
			-- R6 fallbacks
			["Left Hip"] = ANG(0, 0, math.rad(-88)), ["Right Hip"] = ANG(0, 0, math.rad(88)),
		}
		for _, m in ipairs(clone:GetDescendants()) do
			if m:IsA("Motor6D") and pose[m.Name] then m.Transform = pose[m.Name] end
		end
	end
	clone.Name = "MenuDriver"
	return clone
end

-- Shared/DriverPose (the seated pose DriverPoseController draws in game), when present.
function MenuChase._driverPose()
	if MenuChase._dp ~= nil then return MenuChase._dp or nil end
	local folder = script.Parent
	local m = folder and folder:FindFirstChild("DriverPose")
	local ok, mod = false, nil
	if m then ok, mod = pcall(require, m) end
	MenuChase._dp = if ok and type(mod) == "table" then mod else false
	return MenuChase._dp or nil
end

-- Builds the set (yields: streaming + path); returns false when the map is missing.
function MenuChase:_build()
	if self.built then return true end
	local helper = self.helper
	local pts = self:_points()
	if not pts or #pts < 2 then return false end
	local player = Players.LocalPlayer
	if player then
		-- stream the route in (bounded: ~6 s in total), so no shot ever shows the void
		local deadline = os.clock() + 6
		local last
		for _, p in ipairs(pts) do
			if os.clock() > deadline then break end
			if not last or (p - last).Magnitude > 350 then
				last = p
				pcall(player.RequestStreamAroundAsync, player, p, 1.5)
			end
		end
	end
	helper.groundY = pts[1].Y
	local path = MenuChase.smoothPath(helper:_buildPath(pts))
	self.path = path
	-- the loop runs from where the last cruiser is on the road to just before the end
	self.t0 = (MenuChase.CopGaps[#MenuChase.CopGaps] + MenuChase.CopSurge + 24)/MenuChase.Speed -- the last cruiser, surged back, is still on the route
	self.loopLen = (path.length - 30)/MenuChase.Speed
	self.t = self.t0
	self.folder = Instance.new("Folder")
	self.folder.Name = "RoadsterMenuChase"
	helper.folder = self.folder
	self.car = self.visuals.createRoadster(self.folder, self.look, self.config)
	-- licence plate: the local player's name (Visuals.setPlate)
	local lp = game:GetService("Players").LocalPlayer
	if lp and self.visuals.setPlate then pcall(self.visuals.setPlate, self.car, lp.Name) end
	-- the built-in dummy driver makes way for your avatar
	for _, d in ipairs(self.car:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then d:Destroy() end
	end
	self.cops = {}
	local low = player and (player:GetAttribute("SettingParticles") or 1) < 0.5
	-- the in-game police car (Shared/PoliceCar: the vetted model, real wheels and lightbar, no
	-- Neon); the old Visuals traffic cruiser only if that asset is missing
	local okPC, PoliceCar = pcall(function() return require(script.Parent:WaitForChild("PoliceCar", 5)) end)
	if not okPC or type(PoliceCar) ~= "table" then PoliceCar = nil end
	self.PoliceCar = PoliceCar
	local sfx = game:GetService("SoundService"):FindFirstChild("RoadsterSfx")
	for i = 1, (low and 2 or 3) do
		local cop = PoliceCar and PoliceCar.create(self.folder)
		local pc = cop ~= nil
		if not cop then
			cop = helper:_vis("createTraffic", self.folder, "Police", i)
		end
		if cop then
			cop.Parent = self.folder
			if pc then
				-- its own siren: through the SFX group (settings volume), two cruisers audible
				for _, d in ipairs(cop:GetDescendants()) do
					if d:IsA("Sound") then
						if sfx and sfx:IsA("SoundGroup") then d.SoundGroup = sfx end
						if i > 2 then d.Volume = 0 end
						d.PlaybackSpeed = 1 + (i - 1)*0.03
					end
				end
			end
			table.insert(self.cops, { model = cop, i = i, pc = pc })
		end
	end
	local plr = Players.LocalPlayer
	if plr and plr.Character and plr:HasAppearanceLoaded() then
		self.driver = self:_avatar()
		if self.driver then self.driver.Parent = self.folder end
	end
	-- 3D sound on the cars (user: "in menu make the engine proximity based on setting and cars
	-- and where camera is"): what you hear follows the camera, loud in the tracking shot,
	-- distant in the swoop, with a pitch nudge from the closing speed (doppler-ish); everything
	-- goes through the SFX group (SettingsController), sirens included.
	self.sounds = {}
	local okCFC, CFC = pcall(function() return require(script.Parent:WaitForChild("CarFeelConfig")) end)
	local engine = okCFC and CFC.Engines and CFC.Engines[self.look.Engine or "Stock"] or nil
	local layer = engine and engine.on and engine.on[#engine.on]
	local function sound3d(model: Model, name: string, id: string, volume: number, minD: number, maxD: number, basePitch: number)
		local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
		if not root then return end
		local at = Instance.new("Attachment")
		at.Name = name .. "At"
		at.Parent = root
		local snd = Instance.new("Sound")
		snd.Name = name
		snd.SoundId = id
		snd.Looped = true
		snd.Volume = volume
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = minD
		snd.RollOffMaxDistance = maxD
		snd.PlaybackSpeed = basePitch
		snd.Parent = at
		-- a centred (2D) twin for close shots (user: "wheel camera make it so its not in one ear"):
		-- the positional sound hands over to it when the camera is within ~15 studs of the car
		if not self.flatFolder then
			local f = Instance.new("Folder")
			f.Name = "MenuChaseFlat"
			f.Parent = game:GetService("SoundService")
			self.flatFolder = f
		end
		local flat = Instance.new("Sound")
		flat.Name = name .. "Flat"
		flat.SoundId = id
		flat.Looped = true
		flat.Volume = 0
		flat.PlaybackSpeed = basePitch
		flat.Parent = self.flatFolder
		table.insert(self.sounds, { sound = snd, flat = flat, volume = volume, model = model, base = basePitch })
	end
	if layer and layer[1] then
		-- ~5600 rpm at cruise against the layer's recorded rpm
		sound3d(self.car, "MenuEngine", layer[1], 0.75, 14, 420, clamp(5600/(layer[2] or 6000), 0.7, 1.3))
	end
	local okPC, PC = pcall(function() return require(script.Parent:WaitForChild("ProgressConfig")) end)
	local siren = okPC and PC.MenuAudio and PC.MenuAudio.siren
	for i, cop in ipairs(self.cops) do
		if siren and siren.id ~= "" and i <= 2 and not cop.pc then
			sound3d(cop.model, "MenuSiren", siren.id, siren.volume or 0.5, 20, 600, 1 + (i - 1)*0.03)
		end
	end
	self:setLook(self.look)
	for _, d in ipairs(self.folder:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
		end
	end
	-- the cruisers' sirens (PoliceCar's own Sound): levelled every frame by the shot gain
	for _, cop in ipairs(self.cops) do
		cop.sirens = {}
		for _, d in ipairs(cop.model:GetDescendants()) do
			if d:IsA("Sound") then
				table.insert(cop.sirens, { sound = d, volume = if cop.i > 2 then 0 else d.Volume })
			end
		end
	end
	-- any other Sound the chase's own models carry (doors, wing servo, jets...): levelled too
	local known = {}
	for _, e in ipairs(self.sounds or {}) do known[e.sound] = true end
	for _, cop in ipairs(self.cops) do for _, sr in ipairs(cop.sirens) do known[sr.sound] = true end end
	self.extraSounds = {}
	for _, d in ipairs(self.folder:GetDescendants()) do
		if d:IsA("Sound") and not known[d] then
			table.insert(self.extraSounds, { sound = d, volume = d.Volume })
		end
	end
	self:_indexBlockers()
	self.built = true
	return true
end

-- Every solid-looking map part near the route in a 32-stud XZ grid (CanQuery false parts too:
-- ~9k map parts are, so workspace:Raycast misses walls, foliage and sound walls). Thin posts and
-- see-through parts don't block (a post in the foreground is a moment, not a wall).
local BLOCK_CELL = 32
function MenuChase:_indexBlockers()
	local map = workspace:FindFirstChild("Map")
	local path = self.path
	if not map or not path then return end
	local near = {}
	for s = 0, path.length, 24 do
		local p = pathAt(path, s)
		local cx, cz = floor(p.X/BLOCK_CELL), floor(p.Z/BLOCK_CELL)
		for dx = -4, 4 do
			for dz = -4, 4 do
				near[(cx + dx)*65536 + (cz + dz)] = true
			end
		end
	end
	local grid, n = {}, 0
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.6 and not thin(d) then
			local cf, size = d.CFrame, d.Size
			local r = cf.RightVector*size.X/2
			local u = cf.UpVector*size.Y/2
			local b = cf.LookVector*size.Z/2
			local ex = abs(r.X) + abs(u.X) + abs(b.X)
			local ez = abs(r.Z) + abs(u.Z) + abs(b.Z)
			local p = cf.Position
			local x0, x1 = floor((p.X - ex)/BLOCK_CELL), floor((p.X + ex)/BLOCK_CELL)
			local z0, z1 = floor((p.Z - ez)/BLOCK_CELL), floor((p.Z + ez)/BLOCK_CELL)
			if (x1 - x0 + 1)*(z1 - z0 + 1) <= 400 then
				local hit = false
				for x = x0, x1 do
					for z = z0, z1 do
						if near[x*65536 + z] then hit = true break end
					end
					if hit then break end
				end
				if hit then
					n += 1
					for x = x0, x1 do
						for z = z0, z1 do
							local k = x*65536 + z
							local list = grid[k]
							if not list then list = {}; grid[k] = list end
							table.insert(list, d)
						end
					end
				end
			end
		end
	end
	self.blockers, self.blockerCount = grid, n
end

-- Does the segment a -> b pass through a blocker (or the terrain)?
local function segHitsBox(a, b, part)
	local cf, half = part.CFrame, part.Size/2 + V3(0.25, 0.25, 0.25)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = lb - la
	local t0, t1 = 0, 1
	for _, axis in ipairs({ "X", "Y", "Z" }) do
		local o, dd, h = la[axis], d[axis], half[axis]
		if abs(dd) < 1e-6 then
			if o < -h or o > h then return false end
		else
			local ta, tb = (-h - o)/dd, (h - o)/dd
			if ta > tb then ta, tb = tb, ta end
			t0, t1 = max(t0, ta), min(t1, tb)
			if t0 > t1 then return false end
		end
	end
	return true
end
function MenuChase:_blocked(a, b): boolean
	local grid = self.blockers
	if grid then
		local seen = {}
		local len = (b - a).Magnitude
		local steps = max(1, math.ceil(len/(BLOCK_CELL*0.5)))
		for i = 0, steps do
			local p = a:Lerp(b, i/steps)
			local list = grid[floor(p.X/BLOCK_CELL)*65536 + floor(p.Z/BLOCK_CELL)]
			if list then
				for _, part in ipairs(list) do
					if not seen[part] then
						seen[part] = true
						if part.Parent and segHitsBox(a, b, part) then return true end
					end
				end
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(a, b - a, params) ~= nil
end

function MenuChase:setLook(attrs)
	self.look = attrs or self.look
	if self.car then
		self.helper:_vis("applyCustomization", self.car, self.look, self.config)
	end
	self.lookChanged = true
	-- SEATS 2026-11-24: another body = another seat: the driver is seated again on it (_poseSet)
	if self.driverLift and (self.look and self.look.Body) ~= self.driverBody then
		self.driverLift, self.driverJoints = nil, nil
		for _, j in ipairs(self.driverHeldJoints or {}) do
			if string.find(j.Name, "Wrist") and j.Parent then j.Transform = CFrame.identity end -- (not in the seated pose)
		end
		self.driverHeld, self.driverHeldJoints = nil, nil
	end
end

-- SEATS 2026-11-24: the driver's hands on the car's yoke for a seat with `elbow` (BodyKits.seat), as DriverPoseController draws a driver
-- in game: DriverPose.armRig with the seat's elbow, re-read every 0.5 s, re-solved when the yoke turns, written over the seated pose.
-- The car frame is taken from where the clone's torso stands (DriverPose.partAt from the seat), so a frame of lag can't throw the hands.
function MenuChase:_heldArms(carCF)
	local DP, seat = MenuChase._driverPose(), self.driverSeatSpec
	local okY, frame, angle = pcall(function() return self.visuals.yoke(self.car) end)
	local vroot = self.car and self.car.PrimaryPart
	if not DP or not DP.armRig or not okY or not frame or not vroot then return end
	frame = carCF:ToObjectSpace(vroot.CFrame) * frame -- the yoke in the car's ground frame
	local now = os.clock()
	if not self.driverHeld or (self.driverHeldAt or 0) <= now then
		self.driverHeldAt = now + 0.5
		local torso = self.driver:FindFirstChild("UpperTorso") or self.driver:FindFirstChild("Torso")
		local tIn = torso and DP.partAt(self.driver, torso, self.driverSeat, DP.pose(torso.Name == "Torso", seat.recline))
		self.driverHeld = if tIn then DP.armRig(self.driver, seat.recline, torso.CFrame * tIn:Inverse(), frame, seat.elbow) else nil
		self.driverHeldAngle, self.driverHeldJoints = nil, nil
		if not self.driverHeld then return end
	end
	if angle ~= self.driverHeldAngle then
		self.driverHeldAngle = angle
		DP.armPose(self.driverHeld, angle or 0)
	end
	if not self.driverHeldJoints then
		self.driverHeldJoints = {}
		for _, d in ipairs(self.driver:GetDescendants()) do
			if DP.isJoint(d) and (string.find(d.Name, "Shoulder") or string.find(d.Name, "Elbow") or string.find(d.Name, "Wrist")) then
				table.insert(self.driverHeldJoints, d)
			end
		end
	end
	local out = self.driverHeld.out
	for _, j in ipairs(self.driverHeldJoints) do
		local cf = out[j.Name]
		if cf and j.Parent then j.Transform = cf end
	end
end

-- SEATS 2026-11-24: the seat of the look's body (Shared/BodyKits.seat; nil without BodyKits = the Roadster's, as before).
function MenuChase._seat(look)
	if MenuChase._bk == nil then
		local m = script.Parent and script.Parent:FindFirstChild("BodyKits")
		local ok, mod = false, nil
		if m then ok, mod = pcall(require, m) end
		MenuChase._bk = if ok and type(mod) == "table" and type(mod.seat) == "function" then mod else false
	end
	return if MenuChase._bk then MenuChase._bk.seat(look and look.Body) else nil
end

-- The ground heights under the route come from raycasts per path sample; on the Ring's wedge
-- triangles a ray can fall through a seam to the terrain below or hit a kerb, and the car (and
-- every camera placed from it) bobbed at each one: the lobby "shake". The chase rides a robust,
-- smoothed height instead (outliers > 1 stud off the +-80-stud median replaced, then a median
-- of +-6 samples and two box passes of +-10) with matching
-- smoothed normals; the arc lengths are recomputed.
function MenuChase.smoothPath(path)
	local n = #path.pos
	if n < 5 then return path end
	local ys = {}
	for i = 1, n do ys[i] = path.pos[i].Y end
	-- outliers first: a run of rays that fell through to the terrain (s ~90-150 dipped 4 studs
	-- into the road) is replaced by the median of +-40 samples (80 studs)
	local fixedY = {}
	for i = 1, n do
		local w = {}
		for j = max(1, i - 40), min(n, i + 40) do table.insert(w, ys[j]) end
		table.sort(w)
		local m = w[(#w + 1)//2]
		fixedY[i] = if abs(ys[i] - m) > 1 then m else ys[i]
	end
	ys = fixedY
	local med = {}
	for i = 1, n do
		local w = {}
		for j = max(1, i - 6), min(n, i + 6) do table.insert(w, ys[j]) end
		table.sort(w)
		med[i] = w[(#w + 1)//2]
	end
	local cur = med
	for _ = 1, 2 do
		local nxt = {}
		for i = 1, n do
			local sum, c = 0, 0
			for j = max(1, i - 10), min(n, i + 10) do sum += cur[j]; c += 1 end
			nxt[i] = sum/c
		end
		cur = nxt
	end
	local out = { pos = {}, s = {}, up = {} }
	local s = 0
	for i = 1, n do
		local p = path.pos[i]
		local q = V3(p.X, cur[i], p.Z)
		if i > 1 then s += (q - out.pos[i - 1]).Magnitude end
		out.pos[i] = q
		out.s[i] = s
		local nsum = V3()
		for j = max(1, i - 10), min(n, i + 10) do nsum += path.up[j] end
		out.up[i] = if nsum.Magnitude > 1e-3 then nsum.Unit else UP
	end
	out.length = s
	return out
end

-- A frame on the road spline at arc length s, lateral studs right of the centre line: the
-- position comes from the arc-length-resampled spline, the heading from a +-5 stud tangent
-- (continuous, so corners never step), the up from the smoothed road normal.
function MenuChase:_frameAt(s, lateral)
	local path = self.path
	local L = path.length
	local pos, _, up = pathAt(path, s % L)
	local a = pathAt(path, (s - 12) % L)
	local b = pathAt(path, (s + 12) % L)
	local fwd = (b - a).Magnitude > 1e-3 and (b - a).Unit or V3(0, 0, -1)
	local right = fwd:Cross(up)
	right = right.Magnitude > 1e-3 and right.Unit or V3(1, 0, 0)
	up = right:Cross(fwd).Unit
	-- curvature: heading change over 24 studs
	local f0 = flat(pathAt(path, (s - 26) % L) - pathAt(path, (s - 34) % L))
	local f1 = flat(pathAt(path, (s + 34) % L) - pathAt(path, (s + 26) % L))
	local curv = -math.atan2(f0:Cross(f1).Y, f0:Dot(f1))/60
	return CFrame.fromMatrix(pos + right*lateral, right, up), curv
end

-- The flight inside the flight shot (u = its progress): height, pitch, bank; 0 outside.
MenuChase.Flight = { from = 0.1, rise = 0.24, hold = 0.34, land = 0.24, height = 7 }
function MenuChase:_flight(): (number, number, number)
	local shot = MenuChase.Shots[self.shotIndex]
	if not shot or not shot.flight then return 0, 0, 0 end
	local F = MenuChase.Flight
	local u = self.shotT/shot.len
	local a = F.from
	local b, c, d = a + F.rise, a + F.rise + F.hold, a + F.rise + F.hold + F.land
	local k
	if u < a or u > d then
		k = 0
	elseif u < b then
		k = sine((u - a)/F.rise)
	elseif u < c then
		k = 1
	else
		k = 1 - sine((u - c)/F.land)
	end
	local climbing = if u < b then 1 elseif u > c and u < d then -1 else 0
	local pitch = 0.09*climbing*sin(clamp((u - a)/(d - a), 0, 1)*PI)
	local bank = 0.12*k*sin((u - a)*9)
	return F.height*k, pitch, bank
end

-- Car / cops / driver at loop time t (one update per rendered frame); returns the car frame.
function MenuChase:_poseSet(t, dt)
	local v = MenuChase.Speed
	local s = t*v
	local lane = MenuChase.Route.lane + 4*sin(t*0.45)
	local carCF, curv = self:_frameAt(s, lane)
	local leanTarget = clamp(curv*v*v*0.0004, -0.045, 0.045)
	self.lean = if self.lean and dt > 0 then lerp(self.lean, leanTarget, 1 - math.exp(-3*dt)) else leanTarget
	local lean = self.lean
	-- the cameras' reference: the car on the ground (never lifted by the flight) and its heading,
	-- yaw only, eased (rock steady: no lean, no bank, no corner kinks)
	local look = flat(carCF.LookVector)
	look = if look.Magnitude > 1e-3 then look.Unit else V3(0, 0, -1)
	if self.camLook and dt > 0 then
		local k = 1 - math.exp(-4*dt)
		local blended = self.camLook:Lerp(look, k)
		self.camLook = if blended.Magnitude > 1e-3 then blended.Unit else look
	else
		self.camLook = look
	end
	self.groundPos = carCF.Position
	self.camRot = CFrame.lookAt(V3(), self.camLook)
	carCF *= CF(0, 2, 0)*ANG(0, 0, lean)*CF(0, -2, 0)
	local h, pitch, bank = self:_flight()
	local flying = h > 0.3
	if h > 0 then
		carCF *= CF(0, h + 2, 0)*ANG(pitch, 0, bank)*CF(0, -2, 0)
	end
	if flying ~= self.flying then
		self.flying = flying
		self.helper:_vis("setFlight", self.car, flying, 0) -- the four downward jets
	end
	if flying then
		self.helper:_vis("animateJets", self.car, dt, { thrust = 1, speed = v, height = h, time = t })
	end
	self.helper:_place(self.car, carCF)
	self.helper:_vis("animate", self.car, dt, { speed = v, steer = clamp(curv*16 + cos(t*0.45)*0.08, -1, 1), thrust = 0, time = t, height = 0 })
	if not self.driver and os.clock() - (self.driverTry or 0) > 2 then
		-- the character spawns after the menu is up: seat your avatar once it has loaded
		self.driverTry = os.clock()
		local plr = Players.LocalPlayer
		if plr and plr.Character and plr:HasAppearanceLoaded() then
			self.driver = self:_avatar()
			self.driverLift, self.driverJoints = nil, nil
			self.driverScale0, self.driverHeld, self.driverHeldJoints = nil, nil, nil -- SEATS 2026-11-24: the new avatar's own size / arms
			if self.driver then
				self.driver.Parent = self.folder
				for _, d in ipairs(self.driver:GetDescendants()) do
					if d:IsA("BasePart") then d.CanCollide, d.CanTouch, d.CanQuery = false, false, false end
				end
			end
		end
	end
	if self.driver then
		local root = self.driver:FindFirstChild("HumanoidRootPart")
		if root then
			if not self.driverLift then
				local DP = MenuChase._driverPose()
				local m = self.driverMeasure
				if DP and m then
					-- like in game: the seat of the pants on the cushion, reclined with the seat,
					-- scaled down once if the head would reach the glass roof
					-- SEATS 2026-11-24: on the look's body's own seat (BodyKits.seat; the Roadster's for a body without one), fitted
					-- again from the avatar's own size when the body changes (setLook)
					local seat = MenuChase._seat(self.look)
					self.driverSeatSpec, self.driverBody = seat, self.look and self.look.Body
					self.driverScale0 = self.driverScale0 or self.driver:GetScale()
					local k = DP.fitScale(m, seat)
					if k < 1 or self.driver:GetScale() ~= self.driverScale0 then
						pcall(function() self.driver:ScaleTo(self.driverScale0*k) end)
					end
					self.driverSeat = DP.rootIn(m, k, seat)
					self.driverLift = self.driverSeat.Position.Y
				else
					-- fit the head under the roof once (avatars differ)
					root.CFrame = CF(0, 0, 0)
					local head = self.driver:FindFirstChild("Head")
					local top = head and (head.Position.Y + head.Size.Y/2) or 2.3
					self.driverLift = MenuChase.Seat.Position.Y + min(1.15, MenuChase.MaxHead - MenuChase.Seat.Position.Y - top)
					self.driverSeat = CF(MenuChase.Seat.Position.X, self.driverLift, MenuChase.Seat.Position.Z)*ANG(math.rad(-12), 0, 0)
				end
			end
			root.CFrame = carCF*self.driverSeat
			-- the seated pose every frame (user: "make player sit in the car why are they standing
			-- looks weird when they fly too"): ScaleTo and the engine can reset joint Transforms
			if self.driverJoints == nil then
				local DP = MenuChase._driverPose()
				-- SEATS 2026-11-24: the seat's own recline (18 for every body without a `seat`)
				self.driverJoints = if DP then DP.joints(self.driver, if self.driverSeatSpec then self.driverSeatSpec.recline else DP.RECLINE) else false
			end
			if self.driverJoints then
				MenuChase._driverPose().applyJoints(self.driverJoints)
				if self.driverSeatSpec and self.driverSeatSpec.elbow then
					self:_heldArms(carCF) -- SEATS 2026-11-24: on a seat with `elbow` the hands hold the yoke, as in game
				end
				-- accessories that would poke through the glass roof or the doors hide, like in game
				local now = os.clock()
				if (self.driverAccAt or 0) <= now then
					self.driverAccAt = now + 0.5
					local DP = MenuChase._driverPose()
					if DP.accessoriesOutside then
						for h, out in DP.accessoriesOutside(self.driver, carCF, self.driverSeatSpec) do -- SEATS 2026-11-24: + the seat
							h.LocalTransparencyModifier = if out then 1 else 0
						end
					end
				end
			end
		end
	end
	-- the police: steady gaps that breathe slowly (closing in, dropping back), changing lanes
	for _, cop in ipairs(self.cops) do
		-- falling behind, then surging back (the Roadster is faster, they push to keep up)
		local gap = MenuChase.CopGaps[cop.i] + MenuChase.CopSurge*(0.5 + 0.5*sin(t*0.42 + cop.i*1.3)) - 4*sin(t*1.1 + cop.i)
		local cl = MenuChase.CopLanes[cop.i] + 3*sin(t*0.3 + cop.i*1.7)
		local ccf, ccurv = self:_frameAt(s - gap, cl)
		if cop.pc and self.PoliceCar then
			self.PoliceCar.place(cop.model, ccf)
			self.PoliceCar.animate(cop.model, dt, {
				speed = v, steer = clamp((ccurv or 0)*16, -1, 1), chasing = true, near = true, time = t + cop.i*0.23, height = 0,
			})
		else
			self.helper:_place(cop.model, ccf)
			self.helper:_vis("setPoliceLights", cop.model, t + cop.i*0.23)
		end
		cop.cf = ccf
	end
	return carCF, s
end

-- Where the car / a cruiser will be at loop time t (the same formulas as _poseSet, without
-- lean or flight): used to check a camera position over the whole shot before using it.
function MenuChase:_carAt(t)
	return (self:_frameAt(t*MenuChase.Speed, MenuChase.Route.lane + 4*sin(t*0.45)))
end
function MenuChase:_copAt(i, t)
	local gap = MenuChase.CopGaps[i] + MenuChase.CopSurge*(0.5 + 0.5*sin(t*0.42 + i*1.3)) - 4*sin(t*1.1 + i)
	local cl = MenuChase.CopLanes[i] + 3*sin(t*0.3 + i*1.7)
	return (self:_frameAt(t*MenuChase.Speed - gap, cl))
end

-- Each shot: candidates (tried in order) and eye(self, c, t, carCF) -> eye, target, fov for
-- loop time t (carCF = the car's frame at t). Right = +X of the car / road frame.
local SHOTS = {}
-- steady reference: the car's ground position and eased heading (see _poseSet); for the
-- look-ahead checks in _pickShot (no pose yet) the car's own frame stands in
local function ref(self, carCF, t)
	if t == self.t and self.camRot then
		return self.groundPos, self.camRot
	end
	local look = flat(carCF.LookVector)
	return carCF.Position, CFrame.lookAt(V3(), if look.Magnitude > 1e-3 then look.Unit else V3(0, 0, -1))
end
-- Aim for the pass-by shots: at the pack (the car, then the cruisers), turned at most ~maxYaw
-- from looking back up the road (soft limit), eased; as the pack passes, it sweeps out of frame.
local function packPoint(self, carCF, t)
	local sum, w = carCF.Position*2, 2
	for _, cop in ipairs(self.cops or {}) do
		sum += self:_copAt(cop.i, t).Position
		w += 1
	end
	return sum/w + V3(0, 1.4, 0)
end
local function aimPast(self, eye, backDir, target, maxYaw, rate, bias)
	local d = target - eye
	local fd = V3(d.X, 0, d.Z)
	local b = V3(backDir.X, 0, backDir.Z)
	b = if b.Magnitude > 1e-3 then b.Unit else V3(0, 0, 1)
	local raw = 0
	if fd.Magnitude > 1e-3 then
		local f = fd.Unit
		raw = math.atan2(b:Cross(f).Y, b:Dot(f))
	end
	-- continuous through +-180 degrees (the pack ends up behind the lens: atan2 would flip from
	-- +179 to -179 and the camera whip to the other side)
	local a = self.aim
	if a and a.shot == self.shotIndex then
		raw = a.raw + ((raw - a.raw + PI) % TAU - PI)
	end
	-- + a bias turning the view ~14 degrees left, so the pack sits right of centre, clear of the
	-- menu column on the left of the screen (user: "the hud covers it on left")
	local yaw = maxYaw*math.tanh(raw/maxYaw) + (bias or 0.25)
	local elev = math.atan2(d.Y, max(fd.Magnitude, 14))
	-- eased (critically damped-ish) so nothing in the aim can twitch
	if a and a.shot == self.shotIndex and self.dt and self.dt > 0 then
		a.raw = raw
		local k = 1 - math.exp(-(rate or 9)*self.dt)
		a.yaw += (yaw - a.yaw)*k
		a.elev += (elev - a.elev)*k
	else
		a = { shot = self.shotIndex, yaw = yaw, elev = elev, raw = raw }
		self.aim = a
	end
	local dir = CFrame.fromAxisAngle(V3(0, 1, 0), a.yaw)*b
	return eye + (dir*math.cos(a.elev) + V3(0, math.sin(a.elev), 0))*20
end

SHOTS.Dolly = {
	-- the lens starts `ahead` of the car and falls back on it at 14 + 20 tau studs/s: the car
	-- reaches it after ~1.5 s, the last cruiser ~1.5 s later, cut ~0.7 s after that
	candidates = {
		{ ahead = 44, lat = 8, h = 0.9 }, { ahead = 44, lat = 6, h = 1.4 }, { ahead = 40, lat = 10, h = 1.2 },
		{ ahead = 48, lat = 5, h = 2 }, { ahead = 44, lat = 12, h = 2.6 },
	},
	checks = { 0, 0.2, 0.35 },
	eye = function(self, c, t, carCF)
		local v = MenuChase.Speed
		local tau = t - self.shotStart
		local lat = MenuChase.Route.lane + 4*sin(self.shotStart*0.45) + c.lat
		local base = self:_frameAt(self.shotStart*v + c.ahead + v*tau - (14*tau + 10*tau*tau), lat)
		local eye = base*V3(0, c.h, 0)
		local pos, rot = ref(self, carCF, t)
		if t ~= self.t then
			return eye, pos + V3(0, 1.2, 0), 70
		end
		-- "back up the road" from the lens itself (the road's heading where the lens is)
		return eye, aimPast(self, eye, -base.LookVector, packPoint(self, carCF, t), math.rad(70), 6), 70
	end,
}
SHOTS.Wheel = {
	eye = function(self, c, t, carCF)
		return carCF*V3(-5.4, 0.85, -1.4), carCF*V3(-3.0, 0.75, -7.5), 102
	end,
}
SHOTS.Drone = {
	candidates = {
		{ ahead = 26, lat = 24, h = 34 }, { ahead = 32, lat = 16, h = 42 }, { ahead = 18, lat = 30, h = 30 },
		{ ahead = 30, lat = 8, h = 50 },
	},
	eye = function(self, c, t, carCF)
		local tau = t - self.shotStart
		-- tracks with the pack, easing slowly back over it; placed from the steady reference
		-- (the road frame kinked at the corner's spline vertices)
		local pos, rot = ref(self, carCF, t)
		local lane = MenuChase.Route.lane + 4*sin(t*0.45)
		local eye = pos + rot*V3(c.lat - (lane - MenuChase.Route.lane), c.h, -(c.ahead - 7*tau))
		return eye, pos + rot*V3(0, 0, 16), 58
	end,
}
SHOTS.Front = {
	candidates = { { x = -3.4, y = 3.0, z = -18 }, { x = -2.4, y = 4.0, z = -20 } },
	eye = function(self, c, t, carCF)
		-- rides ahead of the car at a fixed height over the ROAD (the ground reference, never the
		-- flying car), aimed a little high so the car lifts off inside the frame with headroom;
		-- the heading eases after the car's on the turns, the distance never drifts
		-- aimed well toward the car's right (+X), so the car sits on the RIGHT of the frame (user:
		-- "more it more to right the car since the hud covers it on left"): the lens rides on the
		-- car's left, the car lands ~22 degrees right of centre (x ~0.65 of the screen on PC,
		-- ~0.63 on a phone), the cruisers further right; the left side is open road under the menu.
		-- 18 ahead, tilted ~12 degrees up for headroom: on the road the car sits ~0.28 up the frame,
		-- at the top of its flight ~0.6 up (the camera itself never rises; at 15 ahead / 10 degrees
		-- the flying car went out of the top of the frame)
		local pos, rot = ref(self, carCF, t)
		return pos + rot*V3(c.x, c.y, c.z), pos + rot*V3(21, 12, 22), 74
	end,
}
SHOTS.HeadOn = {
	-- fixed, well off to the right of the car's lane (user: "make the camera more to side for the
	-- one where it goes right at camera"): the car draws level with it after `at` s and blasts
	-- past beside the lens, the cruisers after it
	candidates = {
		{ at = 1.6, lat = 13, h = 2 }, { at = 1.6, lat = 11, h = 3 }, { at = 1.7, lat = 14, h = 4.5 },
		{ at = 1.5, lat = 10, h = 6 },
	},
	checks = { 0, 0.25, 0.45 },
	eye = function(self, c, t, carCF)
		local v = MenuChase.Speed
		local ta = self.shotStart + c.at
		local eye = self.fixed
		if not eye then
			local base = self:_frameAt(ta*v, MenuChase.Route.lane + 4*sin(ta*0.45) + c.lat)
			eye = base*V3(0, c.h, 0)
		end
		local pos, rot = ref(self, carCF, t)
		if t ~= self.t then
			return eye, pos + V3(0, 1.4, 0), 50
		end
		local road = self:_frameAt(ta*v, 0)
		return eye, aimPast(self, eye, -road.LookVector, packPoint(self, carCF, t), math.rad(65), 4.5), 50
	end,
	fixed = true,
}
SHOTS.Corner = {
	-- fixed on the outside of the corner (lat from the road's centre line; left = outside of this
	-- right-hand bend): the car drifts round toward the lens and past it, the cops behind
	candidates = {
		{ at = 2.2, lat = -28, h = 3 }, { at = 2.2, lat = -24, h = 5 }, { at = 2.0, lat = -30, h = 2.5 },
		{ at = 2.4, lat = -20, h = 9 }, { at = 2.2, lat = -12, h = 14 },
	},
	checks = { 0, 0.3, 0.5 },
	eye = function(self, c, t, carCF)
		local v = MenuChase.Speed
		local eye = self.fixed
		if not eye then
			local base = self:_frameAt((self.shotStart + c.at)*v, c.lat)
			eye = base*V3(0, c.h, 0)
		end
		local pos, rot = ref(self, carCF, t)
		if t ~= self.t then
			return eye, pos + V3(0, 1.3, 0), 62
		end
		local road = self:_frameAt((self.shotStart + c.at)*v, 0)
		return eye, aimPast(self, eye, -road.LookVector, packPoint(self, carCF, t), math.rad(75), 6, 0.45), 62
	end,
	fixed = true,
}
MenuChase.ShotDefs = SHOTS

-- Pick the shot's camera for this pass: the first candidate whose eye is clear of the map over
-- the whole shot (start / middle / end: the eye not inside a part, the car and the middle
-- cruiser in sight). Falls back to the candidate with the fewest blocked lines.
function MenuChase:_pickShot(index)
	local def = SHOTS[MenuChase.Shots[index].name]
	self.fixed, self.follow = nil, nil
	if not def.candidates then
		self.pick = {}
		return
	end
	local len = MenuChase.Shots[index].len
	local best, bestBad = nil, math.huge
	self.pickLog = {}
	for ci, c in ipairs(def.candidates) do
		local bad = 0
		local fixedEye
		for _, u in ipairs(def.checks or { 0, 0.5, 1 }) do
			local t = self.shotStart + u*len
			local carCF = self:_carAt(t)
			self.follow = nil
			local eye = def.eye(self, c, t, carCF)
			if def.fixed then
				fixedEye = fixedEye or eye
				self.fixed = fixedEye
				eye = fixedEye
			end
			-- the eye must not sit inside anything: a short cross of probes around it
			if self:_blocked(eye + V3(0, 0.6, 0), eye - V3(0, 0.6, 0)) or self:_blocked(eye + V3(0.6, 0, 0), eye - V3(0.6, 0, 0)) then
				bad += 2
			end
			if self:_blocked(eye, carCF*V3(0, 1.3, 0)) then bad += 2 end
			if self:_blocked(eye, carCF*V3(0, 1.3, 6)) then bad += 1 end
			local cop = self.cops[math.min(2, #self.cops)]
			if cop and self:_blocked(eye, self:_copAt(cop.i, t)*V3(0, 1.5, 0)) then bad += 1 end
		end
		self.fixed = nil
		table.insert(self.pickLog, bad)
		if bad < bestBad then
			best, bestBad = c, bad
			if def.fixed then self.pickEye = fixedEye end
		end
		if bad == 0 then break end
	end
	self.follow = nil
	self.pick = best
	self.fixed = if def.fixed then self.pickEye else nil
	self.pickBad = bestBad
end

-- The camera frame and field of view for this frame (computed from this frame's car frame, so
-- nothing lags or jitters).
function MenuChase:_shot(index, u, carCF, s)
	local def = SHOTS[MenuChase.Shots[index].name]
	if self.pickFor ~= index then
		self.pickFor = index
		self:_pickShot(index)
	end
	local eye, target, fov = def.eye(self, self.pick or {}, self.t, carCF)
	return CFrame.lookAt(eye, target), fov
end

-- What the lens hears right now: { name = estimated level } (volume x roll-off x the settings
-- group), for tests ("measure what the player actually hears in that shot").
function MenuChase:heard(): { [string]: number }
	local out, total = {}, 0
	local cam = self.camera.CFrame.Position
	local function roll(snd: Sound, d: number): number
		if not snd:FindFirstAncestorWhichIsA("BasePart") and not snd:FindFirstAncestorWhichIsA("Attachment") then return 1 end
		local mn, mx = snd.RollOffMinDistance, snd.RollOffMaxDistance
		if d <= mn then return 1 end
		if d >= mx then return 0 end
		return (mn/d)*(1 - (d - mn)/(mx - mn)) -- InverseTapered, roughly
	end
	local function add(name: string, snd: Sound, at: Vector3?)
		if not snd.IsPlaying then return end
		local d = if at then (at - cam).Magnitude else 0
		local level = snd.Volume*roll(snd, d)
		local g = snd.SoundGroup
		if g then level *= g.Volume end
		out[name] = (out[name] or 0) + level
		total += level
	end
	for _, e in ipairs(self.sounds or {}) do
		local root = e.model.PrimaryPart
		add(e.sound.Name, e.sound, root and root.Position)
		if e.flat then add(e.sound.Name .. "Flat", e.flat, nil) end
	end
	for _, cop in ipairs(self.cops or {}) do
		for _, sr in ipairs(cop.sirens or {}) do
			local p = sr.sound.Parent
			add("Siren" .. cop.i, sr.sound, p and p:IsA("BasePart") and p.Position or nil)
		end
	end
	out.total = total
	return out
end

function MenuChase:_frame(dt)
	-- advance first, then pose: everything on screen is this frame's time (posing with last
	-- frame's time judders whenever the frame rate wobbles)
	self.t += dt
	self.shotT += dt
	self.dt = dt
	if not self.shotStart then self.shotStart = self.t - self.shotT end
	local carCF, s = self:_poseSet(self.t, dt)
	local cf, fov = self:_shot(self.shotIndex, clamp(self.shotT/MenuChase.Shots[self.shotIndex].len, 0, 1), carCF, s)
	local cam = self.camera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.FieldOfView = fov
	-- sound: per-shot gain; doppler-ish from the real closing speed between lens and source (a
	-- camera riding with the car hears no pitch shift)
	local shotName = MenuChase.Shots[self.shotIndex].name
	local base = MenuChase.ShotGain[shotName] or { car = 1, cops = 1 }
	local eye = cf.Position
	-- quiet in the pass-by shots, silent in the shots on the car
	-- (user: "for cuts where the scene is supposed to be silent i hear the engine for a second and
	-- it cuts"): a silent shot is 0 from its very first frame (snapped, no ramp); the quiet shot
	-- BEFORE a silent one fades to 0 over its own last FadeOut s, so the fade ends before the cut;
	-- between two quiet shots (and from silent into quiet) a linear ~0.25 s fade
	local silent = MenuChase.CloseShots[shotName] == true
	local closeK = if silent then MenuChase.CloseLevel else 1
	local nextShot = MenuChase.Shots[self.shotIndex % #MenuChase.Shots + 1]
	local shotLen = MenuChase.Shots[self.shotIndex].len
	if not silent and nextShot and MenuChase.CloseShots[nextShot.name] then
		closeK *= clamp((shotLen - self.shotT)/MenuChase.FadeOut, 0, 1)
	end
	local wantCar = base.car*MenuChase.Master*closeK
	local wantCops = base.cops*MenuChase.Master*closeK
	local ag = self.audioGain
	if not ag then
		ag = { car = 0, cops = 0 } -- (re)started: from silence
		self.audioGain = ag
	end
	if silent then
		ag.car, ag.cops = 0, 0
	elseif dt and dt > 0 then
		-- a linear ~0.25 s fade (an exponential never quite reaches 0); the pre-cut fade-out
		-- above is already shaped, so going down follows it at once
		local step = MenuChase.Master*MenuChase.AudioEase*dt
		ag.car = if wantCar < ag.car then wantCar else ag.car + clamp(wantCar - ag.car, -step, step)
		ag.cops = if wantCops < ag.cops then wantCops else ag.cops + clamp(wantCops - ag.cops, -step, step)
	end
	local gain = { car = ag.car, cops = ag.cops }
	for _, e in ipairs(self.sounds or {}) do
		local root = e.model.PrimaryPart
		if root then
			local d = (eye - root.Position).Magnitude
			local closing = if e.lastD and dt > 0 then clamp((e.lastD - d)/dt, -160, 160) else 0
			e.lastD = d
			e.sound.PlaybackSpeed = e.base*clamp(1 + closing/900, 0.85, 1.15)
			local g = (if e.model == self.car then gain.car else gain.cops)*MenuChase.EngineLevel/0.75
			-- close to the lens: centred instead of positional (8 studs = all centred, 15 = all 3D)
			local k = if e.flat then clamp((15 - d)/7, 0, 1) else 0
			e.sound.Volume = e.volume*(1 - k)*g
			if e.flat then
				e.flat.Volume = e.volume*k*g
				e.flat.PlaybackSpeed = e.sound.PlaybackSpeed
			end
		end
	end
	for _, cop in ipairs(self.cops or {}) do
		for _, sr in ipairs(cop.sirens or {}) do
			sr.sound.Volume = sr.volume*MenuChase.SirenLevel*gain.cops
		end
	end
	for _, x in ipairs(self.extraSounds or {}) do
		if x.sound.Parent then
			x.sound.Volume = x.volume*gain.car
		end
	end
	local shot = MenuChase.Shots[self.shotIndex]
	if self.shotT >= shot.len then
		local nextIndex = self.shotIndex % #MenuChase.Shots + 1
		self.shotT = 0
		if nextIndex == 1 or self.t + MenuChase.Shots[nextIndex].len > self.loopLen then
			-- one pass of the shot list = one pass of the route: the loop wraps on this hard cut
			-- (the cars never visibly jump) and every shot lands on the same stretch each time
			self.t = self.t0 or 0
			nextIndex = 1
		end
		self.shotIndex = nextIndex
		self.shotStart = self.t
		self.pickFor = nil
		self.aim = nil
		for _, e in ipairs(self.sounds or {}) do e.lastD = nil end
	end
end

-- World traffic is hidden on THIS client while the lobby chase runs (user: "hide traffic cars near
-- the lobby camera while the menu is open"): every car TrafficController renders lives in
-- workspace.LocalTraffic (client-built CarPack models, pooled; nothing else uses
-- LocalTransparencyModifier there), so the whole folder is hidden locally (parts / decals
-- LocalTransparencyModifier 1, lights / particles / beams / trails off, sounds silent), cars that
-- come into range mid-shot included (DescendantAdded), and everything is put back exactly as it
-- was when the chase stops (PLAY, garage, intro). The server simulation and other players are
-- untouched; the chase's own Roadster and cruisers are in its own folder.
function MenuChase:_hideTraffic(on: boolean)
	local st = self.trafficHide
	if on then
		if st then return end
		st = { saved = {}, conns = {} }
		self.trafficHide = st
		local function hide(d: Instance)
			if st.saved[d] ~= nil then
				if d:IsA("BasePart") or d:IsA("Decal") then (d :: any).LocalTransparencyModifier = 1 end
				return
			end
			if d:IsA("BasePart") or d:IsA("Decal") then
				st.saved[d] = (d :: any).LocalTransparencyModifier
				;(d :: any).LocalTransparencyModifier = 1
			elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
				st.saved[d] = (d :: any).Enabled
				;(d :: any).Enabled = false
			elseif d:IsA("Sound") then
				st.saved[d] = (d :: any).Volume
				;(d :: any).Volume = 0
			end
		end
		local function watch(folder: Instance)
			for _, d in ipairs(folder:GetDescendants()) do hide(d) end
			table.insert(st.conns, folder.DescendantAdded:Connect(function(d)
				if self.trafficHide == st then hide(d) end
			end))
		end
		local f = workspace:FindFirstChild("LocalTraffic")
		if f then
			watch(f)
		else
			table.insert(st.conns, workspace.ChildAdded:Connect(function(c)
				if c.Name == "LocalTraffic" and self.trafficHide == st then watch(c) end
			end))
		end
	else
		if not st then return end
		self.trafficHide = nil
		for _, c in ipairs(st.conns) do c:Disconnect() end
		for d, v in st.saved do
			pcall(function()
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = v
				elseif d:IsA("Sound") then
					(d :: any).Volume = v
				else
					(d :: any).Enabled = v
				end
			end)
		end
	end
end
-- hidden traffic count (tests): parts of LocalTraffic currently drawn
function MenuChase:visibleTraffic(): number
	local f = workspace:FindFirstChild("LocalTraffic")
	local n = 0
	if f then
		for _, d in ipairs(f:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 and d.LocalTransparencyModifier < 1 then n += 1 end
		end
	end
	return n
end

function MenuChase:start()
	if self.running then return true end
	if not self:_build() then return false end
	self.folder.Parent = workspace
	self.running = true
	self:_hideTraffic(true)
	self.prevShot = nil
	-- every chase sound starts at volume 0 and the first frame sets its level (a restart into a
	-- silent shot must not blip at the sounds' build volume)
	self.audioGain = nil
	for _, e in ipairs(self.sounds or {}) do
		e.sound.Volume = 0
		if e.flat then e.flat.Volume = 0 end
	end
	for _, cop in ipairs(self.cops or {}) do
		for _, sr in ipairs(cop.sirens or {}) do sr.sound.Volume = 0 end
	end
	for _, x in ipairs(self.extraSounds or {}) do x.sound.Volume = 0 end
	for _, e in ipairs(self.sounds or {}) do
		pcall(function()
			e.sound:Play()
			if e.flat then
				e.flat.TimePosition = e.sound.TimePosition
				e.flat:Play()
			end
		end)
	end
	RunService:BindToRenderStep(self.bindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok, err = pcall(self._frame, self, clamp(dt, 0, 1/15))
		if not ok and not self.warned then
			self.warned = true
			warn("[MenuChase]", err)
		end
	end)
	return true
end

function MenuChase:stop()
	if self.running then
		self.running = false
		pcall(RunService.UnbindFromRenderStep, RunService, self.bindName)
	end
	self:_hideTraffic(false)
	for _, e in ipairs(self.sounds or {}) do
		pcall(function()
			e.sound:Stop()
			if e.flat then e.flat:Stop() end
		end)
	end
	for _, cop in ipairs(self.cops or {}) do
		if cop.pc then
			for _, d in ipairs(cop.model:GetDescendants()) do
				if d:IsA("Sound") then d:Stop() end -- PoliceCar.animate restarts it
			end
		end
	end
	if self.folder then self.folder.Parent = nil end
	for part, original in self.helper.hiddenPosts or {} do
		if part.Parent then part.LocalTransparencyModifier = original end
	end
	self.helper.hiddenPosts = nil
end

function MenuChase:destroy()
	self:stop()
	if self.flatFolder then self.flatFolder:Destroy(); self.flatFolder = nil end
	if self.folder then self.folder:Destroy() end
	self.folder, self.built = nil, false
end

-- One frame at loop time t on shot `shot` (index or name) at progress u (tests).
function MenuChase:pose(t, shot, u)
	if not self:_build() then return false end
	self.folder.Parent = workspace
	if type(shot) == "string" then
		for i, sdef in ipairs(MenuChase.Shots) do if sdef.name == shot then shot = i end end
	end
	self.shotIndex = shot or 1
	self.shotT = (u or 0)*MenuChase.Shots[self.shotIndex].len
	self.t = (self.t0 or 0) + (t or 0)
	self.shotStart = self.t - self.shotT
	self.pickFor = nil
	self:_frame(0)
	return true
end

return Cinematic
