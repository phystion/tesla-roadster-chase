--!strict
-- TalkController (heist copy, TALK agent): a conversation with one of the people (user: "For the talking system use a
-- ui similar style to the one used dont be afraid to use smooth camera movements like zooming into characters face and
-- out").
-- Flow: the talk prompt (NpcController.talkRequested) -> Net function MissionTalk(npc) (MISSION; until it exists, the
-- person's hello convo) -> the lines of Config.Convos[convo] -> the offer card when the reply has an offer (ACCEPT sends
-- MissionAccept(id), right after the convo: the server only takes the last talk's offer, within 120 s) -> end.
-- One talk for a quest's end and the next (user, 2026-11-06: "if lets say you talk to someone + get a quest form them,
-- dont make it so players have to talk twice, just do it all in 1 convo"): a reply that completes a quest (its arrive
-- lines, or the giver's thanks when you come back) may carry `next` = { convo, offer, reward, time?, first,
-- repeatShare? } (MISSION: that same person's quest that can start now; res.reward / res.done / res.convo keep their
-- meaning: the reward just paid and those lines). The talk carries straight on, never closing: the chip of the reward
-- just paid shrinks away (it never sits over the card), next.convo's lines, then the offer card for next.offer with its
-- reward / time, the same ACCEPT (MissionAccept(next.offer), a nod) / LATER ("back"). That card takes no ACCEPT for
-- T.NextArm s after it shows (a press meant for the line before, or a key still being hit from the drive: a DELIVER's
-- arrive talk starts by itself as its chase ends, MissionController). A reply with `offer` plays as before.
-- SKYDIVE 2026-11-22: a reply whose offer is a thing to buy (JETT's parachute) carries `price`, `title` and `icon`: the
-- same card, its price shown (TalkPanel `price`), the same ACCEPT (MissionAccept(offer): the server buys it).
-- LocalPlayer attribute TalkActive = true (this client only) from the press until the camera is fully back; set and
-- cleared on every path (done, LATER, leave, a refused talk, death, a chase, an error). While it is set (hooks, see
-- port/TALK.md): CameraController takes no free look / zoom input, DriveController holds the car (no throttle / steer /
-- abilities, handbrake on), OnFootController turns character controls off and leaves the camera to us, the HUD hides;
-- MissionHud and the minimap hide themselves (MISSION / MAP read it).
-- Camera: ours only while a talk is open, in our own RenderStep at Camera + 20 (after every other camera writer):
--   * a smooth zoom from wherever the gameplay camera is into the person's face (eased CFrame + FOV, BlendIn s), shots
--     per line (`close` face, `medium` chest up, `two` over the player's shoulder, `player` over theirs for your own
--     lines; picked when the line has none), all from one side of the line between you (screen direction holds), a
--     slow push-in and drift for life, cuts between opposite shots and short pans between similar ones, letterbox
--     bars (UIController's), a depth of field on the face (handed to BlurController, the effect's only writer, which
--     blends it over its own by the talk's weight; off on phones, low graphics or with the blur setting off), then a smooth zoom back out to the gameplay camera: in the car the chase /
--     first-person view CameraController keeps computing all along, on foot the exact view you had (moved with you),
--     handed back to Roblox's camera at the same CFrame: no pop.
--   * shots keep out of walls: every lens is ray-checked against the real map (workspace.Map + Terrain, see-through
--     parts ignored) and against the map's no-query parts near the person (gathered in the background when their prompt
--     shows); a lens a wall cuts is pulled in, or the shot isn't used; the side of the line with more room is picked.
--   * faces sit above the dialog panel and below the top bar (rule of thirds, looking room toward whoever they talk to).
-- Works on foot (your character turns to face the person) and from the car (pull up beside a person: the car is held).
-- The person looks at your head the whole talk (NpcController aims their head in its own frame, the eyes take the
-- rest), never at the lens; your own character looks back at them (a subtle head turn inside the neck's limits, eased
-- in and out, this client only: the neck joint's C0 / Attachment0 turned, so the Animator and DriverPoseController
-- keep writing their own Transforms and nothing is fought). From the car you show in its shots: DriverPoseController
-- shows your car's driver and passenger while TalkActive (a TALK hook), and the car's glass turns to its see-through
-- look for the talk (Visuals.setInteriorView, the look the garage's cabin view uses; off again after, unless you were
-- in first person, where it already was).
-- Only the people speak (user, 2026-11-06: "for your player dont have dialogue actually only npcs"): a line with
-- who = "player" is skipped, in a talk and in a call (no player name plate, no player shot).
-- Calls (TalkController.call(npc, convo)): a person speaking from afar, no NPC in the world, no camera, no TalkActive,
-- the car not held and the HUD kept: TalkPanel's call card (their name plate and icon, the typing, the same voice as a
-- talk); each line moves on by itself after a read time (CALL), or sooner on a click / tap on the card,
-- Enter, T or LB (T / LB pass through while a talk prompt is up). MISSION's "complete" event with
-- `ending` (the getaway: The Boss's "boss_done") queues one: it comes up once MissionHud's MISSION COMPLETE banner is
-- fading (MissionHud.debugHud(): queue + bannerUntil; a fixed wait without it), never during a talk. A talk starting
-- or another call ends it cleanly (and drops a call still waiting).
-- Keys while open: advance = click / tap / Space / Enter / A / T / LB (the talk keys; a press while a line reveals shows
-- the whole line at once and the voice stops, the next press moves on);
-- offer = 1 / 2, D-pad left / right + A, tap; leave = Esc / Backspace / B / the X. Everything else the game binds is
-- sunk while the panel is open (E, F, C, H, R, V, B, J, N, Shift, X, Y, RB, the D-pad...).
-- API: TalkController.start(npc) -> boolean, TalkController.active() -> npc?, TalkController.leave(),
--      TalkController.call(npc, convo) -> boolean, TalkController.endCall(instant?),
--      TalkController.planShots(...) (tests: the shots for a spot, edit mode), TalkController.state() (tests).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")
local GamepadService = game:GetService("GamepadService")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local TalkController = {}

local player = Players.LocalPlayer

-- Why a talk didn't happen (UI/Notice, 2026-11-07): the server's MissionTalk reason (far / chase / tutorial / busy), or a race
-- lobby / race here.
local function notice(key: string?)
	if not key then
		return
	end
	pcall(function()
		local ui = script.Parent.Parent:FindFirstChild("UI")
		local m = ui and ui:FindFirstChild("Notice")
		if m then
			(require(m) :: any).show(key)
		end
	end)
end
local function raceWhy(): string?
	local rs = player:GetAttribute("RaceState")
	return if rs == "Lobby" then "lobby" elseif rs ~= nil then "racing" else nil
end
local REFUSED = { far = "closer", chase = "chase", tutorial = "tutorial" }
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local Y = Vector3.yAxis

-- timing (s) and feel
local T = {
	BlendIn = 0.95, -- the zoom in
	BlendOut = 0.85, -- the zoom back out
	AbortOut = 0.4, -- out after a chase / an arrest / leaving range
	RefusedOut = 0.55, -- out after the server said no
	NextArm = 0.5, -- s: the next quest's card (one talk after a quest's end) takes no ACCEPT this long after it shows
	FirstLine = 0.5, -- the first line types this long into the zoom
	Pan = 0.55, -- between similar shots
	CutAngle = 48, -- degrees: shots further apart than this cut instead of panning
	CutDist = 7, -- studs: ... or lenses further apart than this
	Drift = 0.06, -- a shot pushes in by this share over DriftTime
	DriftTime = 6,
	Sway = 0.1, -- studs of slow sideways drift
	FaceFollow = 3, -- 1/s: the aim point follows the face this softly (the idle's head bob never shakes the frame)
	TurnTime = 0.45, -- on foot: your character turns to face the person
	MaxTalk = 300, -- s: a watchdog closes anything open longer
	LeaveRange = 18, -- studs past the talk range: walked / pushed away, the talk closes
	MinKeep = 0.45, -- a lens pulled in (a wall, your car, you) keeps at least this share of its distance, or it's not used
	MaxFov = 70, -- a pulled-in lens widens its FOV to keep the subject the same size, up to this
	BodyClear = 1.8, -- studs: a close / medium lens's view of the face stays this far from your body's middle (a shoulder)
	FrameTop = 0.11, -- the letterbox's bottom edge (UIController._letterbox): the picture starts here
	FrameAt = 0.42, -- the face sits this far down the picture between the bar and the panel's top
	Blockers = 26, -- studs round a person searched for the map's no-query parts
	DofFar = 0.42,
	Light = 1.15, -- the soft key light on the speaker's face (SpotLight brightness; indoor spots read dark without it)
	LightRange = 16,
	LightAngle = 38,
	Arc = 0.6, -- studs: the zoom from your on-foot view swoops this much at its middle
	ArcCar = 2.6, -- ... from the chase view behind the car: over the roof, never through the car
}
-- the shots: distances in studs from the face (close / medium) or from the head behind whom the lens stands (two /
-- player); side = studs off the line between you; sx = where the subject sits across the frame (-1..1, x side)
-- (sized for the cast at Cast.Npc.Scale: ~4.8 studs tall, the head's centre ~4.1 over the floor. The picture between
-- the top bar and the panel is ~61 % of the screen: a close-up shows ~4.4 studs of height at the face, so head and
-- shoulders fill that picture; medium ~7 studs, the person to the waist)
local SHOTS: { [string]: any } = {
	-- close / medium stand well off the line between you (22 / 26 degrees round), so a lens further from them than you
	-- are still sees past your shoulder, not over it
	close = { dist = 6.0, side = 2.4, up = 0.05, fov = 40, sx = 0.12, focusR = 2, near = 0 },
	medium = { dist = 7.0, side = 3.4, up = -0.3, fov = 48, sx = 0.16, aimDown = 0.7, focusR = 2.8, near = 0 },
	-- over a shoulder: 2.2 studs off the line and 0.6 up, so ~8-12 degrees of open picture stay between the near head
	-- and the far face (1.25 off put the near head right over the face)
	two = { back = 3.0, side = 2.2, up = 0.6, fov = 40, sx = 0.2, focusR = 2.6, near = 0.35 },
	twoCar = { back = 4.6, side = 2.6, up = 1.9, fov = 46, sx = 0.2, focusR = 3.2, near = 0.2 },
	player = { back = 3.0, side = 2.2, up = 0.6, fov = 40, sx = -0.18, focusR = 2, near = 0.35 },
	playerCar = { back = 3.0, side = 2.2, up = 0.7, fov = 44, sx = -0.16, focusR = 2.8, near = 0.3 },
}
TalkController.Shots = SHOTS
TalkController.Timing = T

-- your own character looking back at the person: the turn's limits (a subtle share of the way) and its easing (1/s)
local LB = { YawMax = math.rad(55), PitchUp = math.rad(18), PitchDown = math.rad(20), Share = 0.85, In = 3.2, Out = 4 }
TalkController.LookBack = LB

-- calls: how long a typed-out line stays (s: base + per letter, clamped), and when a queued ending call comes up
local CALL = {
	ReadBase = 0.9, ReadPerChar = 0.035, ReadMin = 1.6, ReadMax = 3.6,
	MinDelay = 0.8, -- s after the "complete" event, at least (the banner comes first)
	BannerLead = 0.3, -- s before MissionHud's banner is gone (it is fading by then)
	MaxWait = 10, -- s: past this it comes up whatever the banner does
	NoHud = 3.2, -- s after the event when MissionHud can't be read
}
TalkController.Call = CALL

-- keys while a talk is open
local K = Enum.KeyCode
-- (T and LB are the talk prompt's own keys: pressed again they move the talk on, like Space / A)
local ADVANCE = { [K.Space] = true, [K.Return] = true, [K.KeypadEnter] = true, [K.ButtonA] = true, [K.T] = true, [K.ButtonL1] = true }
local LEAVE = { [K.Escape] = true, [K.Backspace] = true, [K.ButtonB] = true }
local SINK = {
	K.E, K.F, K.C, K.R, K.H, K.V, K.B, K.J, K.N, K.M, K.Q, K.X, K.G, K.LeftShift, K.RightShift, K.Three, K.Four, K.Five,
	K.KeypadThree, K.KeypadFour, K.KeypadFive,
	K.ButtonX, K.ButtonY, K.ButtonR1, K.ButtonR3, K.ButtonL3, K.ButtonSelect, K.DPadUp, K.DPadDown,
}
local ACTION = "HeistTalkInput"
local CALL_ACTION = "HeistCallInput"
local CALL_KEYS = { K.Return, K.KeypadEnter, K.T, K.ButtonL1 }

type Pose = { cf: CFrame, fov: number }
type Session = {
	npc: string,
	alive: boolean, -- false once finished
	phase: string, -- "in" | "talk" | "out"
	t0: number,
	car: boolean,
	F: Vector3, -- flat unit vector from the person to you
	R: Vector3,
	side: number,
	H: Vector3, -- the face point shots aim at (smoothed)
	P: Vector3, -- your head
	spot: Vector3,
	shot: string?,
	shotT0: number,
	keep: number, -- the shot's wall pull-in
	from: Pose?, -- a pan in progress: from this pose...
	fromT0: number,
	outFrom: Pose?,
	outT0: number,
	outLen: number,
	saved: { cf: CFrame, focus: CFrame, fov: number, rootPos: Vector3?, kind: Enum.CameraType },
	speaker: string,
	advance: boolean,
	leaving: boolean,
	resp: any?,
	lastPose: Pose?,
	autoRotate: boolean?,
	turnFrom: number?,
	turnTo: number?,
	playerJaw: number,
	playerJawAt: number,
	playerJawT: number,
	dof: { e: DepthOfFieldEffect, focus: number, radius: number, t: any? }?,
	dofW: number,
	modalWas: boolean?,
	lettered: boolean,
	lastShots: { [string]: number },
	npcLines: number,
	solo: boolean, -- you aren't in view of them (a wall between: the prompt needs no line of sight): their shots only
	arc: number, -- studs the zoom in / out lifts at its middle (over the car's roof from the chase view)
	light: { part: BasePart, spot: SpotLight }?, -- the key light on the face (this client only)
	glass: Model?, -- your car's visual while its glass is in the see-through look for the talk
}

local session: Session? = nil
local shotAspect = 16 / 9 -- the screen's shape, for the "are you in the picture" test (set when a talk starts)
local Config: any, Cast: any = nil, nil
local NpcController: any, TalkPanel: any, UIC: any, UIKit: any = nil, nil, nil, nil
local panel: any = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true
local blockers: { [string]: { at: number, parts: { BasePart }, ready: boolean, busy: boolean } } = {}
local lastResult: any = nil -- tests
type LookBack = { npc: string, w: number, char: Model?, joint: Instance?, base: CFrame?, wrote: CFrame?, conn: RBXScriptConnection? }
local lookBack: LookBack? = nil
local callCard: any = nil
local callToken = 0
local pendingCall: { npc: string, convo: string, at: number }? = nil
local callState: any = { open = false, line = 0, lines = 0, next = false }

---------------------------------------------------------------------------------------------------------------------
-- Small maths
---------------------------------------------------------------------------------------------------------------------
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else Vector3.new(0, 0, -1)
end

-- the camera at `eye` turned so `aim` lands at (sx, sy) on the screen (-1..1, y up), FOV `fov` (vertical), `aspect` w/h
local function frameCF(eye: Vector3, aim: Vector3, fov: number, sx: number, sy: number, aspect: number): CFrame
	local base = CFrame.lookAt(eye, aim)
	local tanV = math.tan(math.rad(fov) / 2)
	local v = Vector3.new(sx * tanV * aspect, sy * tanV, -1).Unit
	local fwd = Vector3.new(0, 0, -1)
	local axis = v:Cross(fwd)
	if axis.Magnitude < 1e-6 then
		return base
	end
	return base * CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(v:Dot(fwd), -1, 1)))
end
TalkController.frameCF = frameCF

-- where a world point lands on the screen of camera `cf` (sx, sy in -1..1, y up; depth > 0 in front)
local function project(cf: CFrame, fov: number, aspect: number, p: Vector3): (number, number, number)
	local rel = cf:PointToObjectSpace(p)
	local depth = -rel.Z
	if depth <= 1e-3 then
		return 0, 0, depth
	end
	local tanV = math.tan(math.rad(fov) / 2)
	return rel.X / (depth * tanV * aspect), rel.Y / (depth * tanV), depth
end
TalkController.project = project

---------------------------------------------------------------------------------------------------------------------
-- Walls: rays against the map, and the map's no-query parts near the person (segment vs box)
---------------------------------------------------------------------------------------------------------------------
local rayCar: Instance? = nil -- your own car while you talk from it: a lens must not sit inside it either
local function mapRoots(): { Instance }
	local list: { Instance } = { workspace.Terrain }
	local map = workspace:FindFirstChild("Map")
	if map then
		table.insert(list, map)
	end
	if rayCar and rayCar.Parent then
		table.insert(list, rayCar)
	end
	return list
end

-- see-through for a lens: the map's invisible / glassy parts, and your car's glass (its canopy shows you inside)
local function seeThrough(part: BasePart): boolean
	if rayCar and part:IsDescendantOf(rayCar) then
		return part.Transparency > 0.1 or part.Material == Enum.Material.Glass
	end
	return part.Transparency >= 0.6
end

-- the first see-through-free hit on a -> b as a share of the way (1 = clear)
local function rayShare(a: Vector3, b: Vector3): number
	rayParams.FilterDescendantsInstances = mapRoots()
	local dir = b - a
	local len = dir.Magnitude
	if len < 1e-3 then
		return 1
	end
	local unit = dir / len
	local from = a
	local gone = 0
	for _ = 1, 6 do
		local res = workspace:Raycast(from, unit * (len - gone), rayParams)
		if not res then
			return 1
		end
		local inst = res.Instance
		local d = (res.Position - a).Magnitude
		if inst:IsA("BasePart") and seeThrough(inst) then
			gone = d + 0.05
			from = a + unit * gone
			if gone >= len then
				return 1
			end
		else
			return math.clamp(d / len, 0, 1)
		end
	end
	return 1
end

-- segment a -> b against a box (its CFrame, size): the entry share, or nil
local function segBox(a: Vector3, b: Vector3, cf: CFrame, size: Vector3): number?
	local p0 = cf:PointToObjectSpace(a)
	local p1 = cf:PointToObjectSpace(b)
	local d = p1 - p0
	local h = size / 2
	local tmin, tmax = 0, 1
	for _, ax in { "X", "Y", "Z" } do
		local o, dv, e = (p0 :: any)[ax], (d :: any)[ax], (h :: any)[ax]
		if math.abs(dv) < 1e-8 then
			if o < -e or o > e then
				return nil
			end
		else
			local t1, t2 = (-e - o) / dv, (e - o) / dv
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin = math.max(tmin, t1)
			tmax = math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	return tmin
end

local function blockShare(npc: string?, a: Vector3, b: Vector3): number
	local share = rayShare(a, b)
	local c = npc and blockers[npc]
	if c then
		for _, p in c.parts do
			if p.Parent then
				local t = segBox(a, b, p.CFrame, p.Size)
				if t and t < share then
					share = t
				end
			end
		end
	end
	return share
end
TalkController.blockShare = blockShare

-- can the person see you? (your own car never counts as a wall between you: you sit in it)
local function inView(npc: string?, face: Vector3, head: Vector3): boolean
	local car = rayCar
	rayCar = nil
	local share = blockShare(npc, face, head)
	rayCar = car
	return share >= 0.98
end

-- the map's no-query parts (perf: purely visual parts have CanQuery off, so rays miss them) near a person, gathered in
-- the background over many frames; models far away are skipped whole
local function collectBlockers(center: Vector3, radius: number, out: { BasePart }, yieldEvery: number?)
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	local stack: { Instance } = { map }
	local n = 0
	while #stack > 0 do
		local inst = table.remove(stack) :: Instance
		for _, ch in inst:GetChildren() do
			if ch:IsA("BasePart") then
				if not ch.CanQuery and ch.Transparency < 0.6 and (ch.Position - center).Magnitude - ch.Size.Magnitude / 2 < radius then
					table.insert(out, ch)
				end
				if #ch:GetChildren() > 0 then
					table.insert(stack, ch)
				end
			elseif ch:IsA("Model") then
				-- (a building is at most ~250 studs across: one further than that from here is skipped whole)
				if (ch:GetPivot().Position - center).Magnitude < radius + 250 then
					table.insert(stack, ch)
				end
			elseif ch:IsA("Folder") then
				table.insert(stack, ch)
			end
		end
		n += 1
		if yieldEvery and n % yieldEvery == 0 then
			task.wait()
		end
	end
end
TalkController.collectBlockers = collectBlockers

local function prepare(npc: string)
	local c = blockers[npc]
	if c and (c.busy or os.clock() - c.at < 120) then
		return
	end
	local center = NpcController and NpcController.facePos(npc)
	if not center then
		return
	end
	local entry = { at = os.clock(), parts = {}, ready = false, busy = true }
	blockers[npc] = entry
	task.spawn(function()
		local ok, err = pcall(collectBlockers, center, T.Blockers, entry.parts, 60)
		if not ok then
			warn("[TalkController] blockers:", err)
		end
		entry.ready = true
		entry.busy = false
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Shots
---------------------------------------------------------------------------------------------------------------------
-- a shot's raw lens and aim at time t into it (before the wall pull-in)
local function shotRaw(s: Session, kind: string, side: number, t: number): (Vector3, Vector3, any)
	local F, R = s.F, s.R
	local push = 1 - T.Drift * smooth(t / T.DriftTime)
	local sway = math.sin(t * 0.35) * T.Sway
	if kind == "close" or kind == "medium" then
		local d = SHOTS[kind]
		local eye = s.H + F * (d.dist * push) + R * (side * d.side + sway) + Y * d.up
		local aim = if d.aimDown then s.H - Y * d.aimDown else s.H
		return eye, aim, d
	elseif kind == "two" then
		local d = if s.car then SHOTS.twoCar else SHOTS.two
		local eye = s.P + F * (d.back * push) + R * (side * d.side + sway * 0.5) + Y * d.up
		return eye, s.H, d
	else -- "player"
		local d = if s.car then SHOTS.playerCar else SHOTS.player
		local eye = s.H - F * (d.back * push) + R * (side * d.side + sway * 0.5) + Y * d.up
		local aim = if s.car then s.P - Y * 0.25 else s.P
		return eye, aim, d
	end
end

-- the share of a -> b before it comes within `clear` studs of your body (a line from your feet to the top of your head)
local function bodyShare(a: Vector3, b: Vector3, head: Vector3, clear: number): number
	local top, feet = head + Y * 0.6, head - Y * 3.6
	for i = 1, 24 do
		local k = i / 24
		local p = a + (b - a) * k
		local y = math.clamp(p.Y, feet.Y, top.Y)
		local d = Vector3.new(p.X - head.X, p.Y - y, p.Z - head.Z).Magnitude
		if d < clear then
			return (i - 1) / 24
		end
	end
	return 1
end

local topShare: () -> number

-- on foot, a shot on the person (close / medium) must not have you in its picture (between the top bar and the panel):
-- your head, shoulders or chest showing there makes it an over-the-shoulder shot, which "two" already is
local function youInPicture(s: Session, kind: string, side: number, keep: number): boolean
	if s.car or s.solo then
		return false
	end
	local eye, aim, d = shotRaw(s, kind, side, 0)
	eye = aim + (eye - aim) * keep
	local fov = d.fov
	if keep < 0.999 then
		fov = math.min(T.MaxFov, math.deg(math.atan(math.tan(math.rad(d.fov) / 2) / math.max(keep, 0.05))) * 2)
	end
	local top = topShare()
	local y = T.FrameTop + (top - T.FrameTop) * T.FrameAt
	local cf = frameCF(eye, aim, fov, d.sx * side, 1 - 2 * y, shotAspect)
	local yTop, yBottom = 1 - 2 * T.FrameTop, 1 - 2 * top
	local P, R = s.P, s.R
	for _, pt in { P + Y * 0.5, P, P - Y * 1.0 + R * 1.3, P - Y * 1.0 - R * 1.3, P - Y * 1.6 } do
		local x, yy, depth = project(cf, fov, shotAspect, pt)
		if depth > 0.3 and math.abs(x) < 1 and yy < yTop and yy > yBottom then
			return true
		end
	end
	return false
end

-- how much of a shot's lens distance survives (1 = all), or 0 = not usable: walls and the map's parts, your car, and
-- (for the shots on the person) you: a close-up never looks past the back of your head
local function shotKeep(s: Session, kind: string, side: number): number
	local keep = 1
	for _, t in { 0, T.DriftTime } do
		local eye, aim = shotRaw(s, kind, side, t)
		local len = (eye - aim).Magnitude
		local share = blockShare(s.npc, aim, eye)
		if share < 1 then
			share = math.max(0, share - 0.35 / math.max(len, 0.1)) -- (0.35 studs off the wall)
		end
		if (kind == "close" or kind == "medium") and not s.solo then
			share = math.min(share, bodyShare(aim, eye, s.P, T.BodyClear))
		end
		keep = math.min(keep, share)
	end
	if keep < T.MinKeep then
		return 0
	end
	if (kind == "close" or kind == "medium") and youInPicture(s, kind, side, keep) then
		return 0
	end
	return keep
end

-- a pulled-in lens widens its FOV so the subject stays the same size
local function fovFor(fov: number, keep: number): number
	if keep >= 0.999 then
		return fov
	end
	local half = math.atan(math.tan(math.rad(fov) / 2) / math.max(keep, 0.05))
	return math.min(T.MaxFov, math.deg(half) * 2)
end

-- the side of the line (+1 / -1) with more room for the shots, and how much room (0 = no usable shot either side)
local function pickSide(s: Session): (number, number)
	local best, bestScore = 1, -math.huge
	local kinds = if s.solo then { "close", "medium" } else { "close", "medium", "two", "player" }
	for _, side in { 1, -1 } do
		local score = 0
		for _, kind in kinds do
			local k = shotKeep(s, kind, side)
			score += if k > 0 then 1 + k else 0
		end
		if side == 1 then
			score += 0.01 -- (a tie goes to the right)
		end
		if score > bestScore then
			best, bestScore = side, score
		end
	end
	return best, math.max(0, bestScore - 0.01)
end

local topCache, topAt = if PHONE then 0.64 else 0.72, -math.huge
function topShare(): number
	local now = os.clock()
	if now - topAt < 0.5 then
		return topCache -- (read twice a second: AbsolutePosition forces a layout of the typing panel)
	end
	topAt = now
	if panel and panel.topShare then
		local ok, v = pcall(panel.topShare, panel)
		if ok and type(v) == "number" then
			topCache = v
		end
	end
	return topCache
end

-- the pose of the current shot at `now`
local function shotPose(s: Session, kind: string, now: number, aspect: number): (Pose, any, Vector3)
	local t = now - s.shotT0
	local eye, aim, d = shotRaw(s, kind, s.side, t)
	eye = aim + (eye - aim) * s.keep
	local top = topShare()
	local y = T.FrameTop + (top - T.FrameTop) * T.FrameAt
	local sy = 1 - 2 * y
	local sx = d.sx * s.side
	local fov = fovFor(d.fov, s.keep)
	return { cf = frameCF(eye, aim, fov, sx, sy, aspect), fov = fov }, d, aim
end

-- choose the shot for a line: what it asks for if usable, else the next best
local function chooseShot(s: Session, line: any): string
	local wanted: { string }
	local who = line and line.who or "npc"
	if line and type(line.shot) == "string" and SHOTS[line.shot] then
		wanted = { line.shot, "close", "medium", "two" }
	elseif who == "player" then
		wanted = { "player", "two", "close" }
	elseif line == nil then
		wanted = { "medium", "close", "two" } -- (the offer card)
	else
		-- the person: a close-up first; after that close and medium take turns (back to close after your line)
		local prev = s.shot
		if s.npcLines == 0 or prev == "player" or prev == "two" then
			wanted = { "close", "medium", "two" }
		elseif prev == "close" then
			wanted = { "medium", "close", "two" }
		else
			wanted = { "close", "medium", "two" }
		end
	end
	for _, kind in wanted do
		if not (s.solo and (kind == "two" or kind == "player")) and shotKeep(s, kind, s.side) > 0 then
			return kind
		end
	end
	return if s.solo and who == "player" then "medium" else "close"
end

-- start a shot: a cut, or a short pan from where the camera is when the two are alike
local function setShot(s: Session, kind: string, now: number, aspect: number)
	if s.shot == kind then
		return
	end
	local old = s.lastPose
	s.shot = kind
	s.shotT0 = now
	local k = shotKeep(s, kind, s.side)
	s.keep = if k > 0 then k else math.max(0.3, T.MinKeep)
	s.from = nil
	if old and s.phase == "talk" then
		local new = shotPose(s, kind, now, aspect)
		local ang = math.deg(math.acos(math.clamp(old.cf.LookVector:Dot(new.cf.LookVector), -1, 1)))
		local dist = (old.cf.Position - new.cf.Position).Magnitude
		if ang < T.CutAngle and dist < T.CutDist then
			s.from = old
			s.fromT0 = now
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Modules, people, the player
---------------------------------------------------------------------------------------------------------------------
-- Missions.Rules.talkRange (on foot / in a car), read once; the old numbers if it can't be had
local rulesMod: any = nil
local function talkRange(car: boolean): number
	if rulesMod == nil then
		local ok, mod = pcall(function()
			local m = Shared:FindFirstChild("Missions")
			return require((m :: Instance):FindFirstChild("Rules") :: ModuleScript)
		end)
		rulesMod = if ok and type(mod) == "table" and mod.talkRange then mod else false
	end
	if rulesMod then
		return rulesMod.talkRange(car)
	end
	return if car then 24 else 10
end

local function uiChild(name: string): any
	local f = (script.Parent.Parent :: Instance):FindFirstChild("UI")
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: ModuleScript)
	return if ok then mod else nil
end

local function ui(): any
	UIC = UIC or uiChild("UIController")
	return UIC
end

local function getPanel(): any
	if panel and panel.alive then
		return panel
	end
	TalkPanel = TalkPanel or uiChild("TalkPanel")
	local u = ui()
	if not TalkPanel or not u then
		return nil
	end
	local ok, p = pcall(TalkPanel.new, u)
	if not ok then
		warn("[TalkController] panel:", p)
		return nil
	end
	panel = p
	return p
end

local function sound(kind: string)
	UIKit = UIKit or uiChild("UIKit")
	if UIKit and UIKit.sound then
		pcall(UIKit.sound, kind, if kind == "hover" then true else nil)
	end
end

local function charParts(): (Model?, Humanoid?, BasePart?, BasePart?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local head = char and char:FindFirstChild("Head")
	return char, hum, if root and root:IsA("BasePart") then root else nil, if head and head:IsA("BasePart") then head else nil
end

local function playerHead(): Vector3?
	local _, _, root, head = charParts()
	if head then
		return head.Position
	end
	return if root then root.Position + Y * 1.5 else nil
end

local function personInfo(id: string): (string, Color3?)
	local p = Config and Config.People[id]
	return if p then tostring(p.name) else string.upper(id), if p then p.color else nil
end

-- a speaker's voice: their Cast gender ("f" / "m"), which picks TalkPanel.VOICE.pitch's women's or men's pitch
local function genderOf(id: string): string?
	local look = Cast and Cast.People and Cast.People[id]
	local g = look and look.gender
	return if type(g) == "string" then g else nil
end

local Visuals: any = nil
local function visualsMod(): any
	if Visuals == nil then
		local m = Shared:FindFirstChild("Visuals")
		local ok, mod = pcall(function()
			return require(m :: ModuleScript)
		end)
		Visuals = if ok and type(mod) == "table" then mod else false
	end
	return Visuals or nil
end

local function remote(name: string): Instance?
	local f = ReplicatedStorage:FindFirstChild("Remotes")
	return f and f:FindFirstChild(name)
end

-- MissionTalk (MISSION); without it the person's hello (so this side works before the server does)
local function askServer(npc: string): any
	local rf = remote("MissionTalk")
	if not rf then
		return { ok = true, npc = npc, convo = Config and Config.Hello and Config.Hello[npc], fallback = true }
	end
	local ok, res = pcall(function()
		return (rf :: RemoteFunction):InvokeServer(npc)
	end)
	if not ok then
		warn("[TalkController] MissionTalk failed:", res)
		return nil
	end
	return res
end

---------------------------------------------------------------------------------------------------------------------
-- The gameplay camera (what the talk zooms from and back to)
---------------------------------------------------------------------------------------------------------------------
local function gameplayPose(s: Session, cam: Camera): Pose
	if s.car and player:GetAttribute("ClientMode") == "Driving" then
		-- CameraController wrote this frame's chase / first-person view before us (Camera + 1 .. + 11)
		return { cf = cam.CFrame, fov = cam.FieldOfView }
	end
	local sv = s.saved
	local _, _, root = charParts()
	local cf = sv.cf
	if root and sv.rootPos then
		cf = cf + (root.Position - sv.rootPos)
	end
	return { cf = cf, fov = sv.fov }
end

-- BlurController writes the camera's depth of field (2026-11-07): this hands it the talk lens's each frame and it
-- blends that over its own by w, in its render step after this camera's. (Both used to write the effect: this one's
-- Enabled = w > 0.01 turned the blur off for the first and last 6-10 frames of every talk, and its strength jumped
-- from the drive's 0.55 to the talk's 0: the background flashed sharp.)
local blurMod: any = nil
local function blur(): any
	if blurMod == nil then
		local m = script.Parent:FindFirstChild("BlurController")
		local ok, mod = pcall(function()
			return m and require(m :: ModuleScript)
		end)
		blurMod = if ok and type(mod) == "table" and type(mod.setTalk) == "function" then mod else false
	end
	return if blurMod then blurMod else nil
end

local function setDof(s: Session, w: number, focusDist: number, radius: number, near: number)
	local d = s.dof
	if not d then
		return
	end
	local b = blur()
	if not b then
		return
	end
	local t = d.t
	if not t then
		t = { w = 0, focus = 0, radius = 0, far = 0, near = 0 }
		d.t = t
	end
	t.w, t.focus, t.radius, t.far, t.near = w, focusDist, radius, T.DofFar, near
	b.setTalk(t)
end

local function restoreDof(s: Session)
	local d = s.dof
	s.dof = nil
	if d then
		local b = blur()
		if b then
			b.setTalk(nil) -- (BlurController's own focus and strength again from its next frame)
		end
	end
end

-- a soft key light on whoever the shot is on: a SpotLight on an invisible part just above the lens, eased with the zoom
local function keyLight(s: Session, eye: Vector3, aim: Vector3, w: number)
	local l = s.light
	if not l then
		local part = Instance.new("Part")
		part.Name = "HeistTalkLight"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(0.2, 0.2, 0.2)
		local sp = Instance.new("SpotLight")
		sp.Face = Enum.NormalId.Front
		sp.Angle = T.LightAngle
		sp.Range = T.LightRange
		sp.Color = Color3.fromRGB(255, 242, 228)
		sp.Shadows = false
		sp.Brightness = 0
		sp.Parent = part
		part.Parent = workspace
		l = { part = part, spot = sp }
		s.light = l
	end
	local from = eye + (aim - eye) * 0.15 + Y * 0.9
	local cf = CFrame.lookAt(from, aim)
	local light = l :: { part: BasePart, spot: SpotLight }
	if light.part.CFrame ~= cf then
		light.part.CFrame = cf
	end
	local b = math.floor(T.Light * w * 50 + 0.5) / 50
	if light.spot.Brightness ~= b then
		light.spot.Brightness = b
	end
end

-- your own body shows in the shots (first person hides it locally); Roblox's camera / OnFootController put it back
local function showOwnBody()
	local char = player.Character
	if not char then
		return
	end
	for _, d in char:GetDescendants() do
		if (d:IsA("BasePart") or d:IsA("Decal")) and (d :: any).LocalTransparencyModifier ~= 0 then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
end

local function setPlayerJaw(v: number)
	local _, _, _, head = charParts()
	local fc = head and head:FindFirstChildOfClass("FaceControls")
	if fc then
		local q = math.floor(math.clamp(v, 0, 1) * 25 + 0.5) / 25
		if math.abs(fc.JawDrop - q) > 1e-3 then
			fc.JawDrop = q
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Your character looks back at the person (this client only): the neck joint's frame offset (Motor6D C0, or an
-- AnimationConstraint's Attachment0) turned by a world rotation about the neck, so the head turns whatever writes the
-- joint's Transform (the Animator on foot, DriverPoseController seated); the rest is put back exactly when it's over
---------------------------------------------------------------------------------------------------------------------
local function neckJointOf(char: Model): Instance?
	for _, holderName in { "Head", "UpperTorso", "Torso" } do
		local h = char:FindFirstChild(holderName)
		local j = h and h:FindFirstChild("Neck")
		if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then
			return j
		end
	end
	return nil
end

local function jointBase(j: Instance): (CFrame?, BasePart?)
	if j:IsA("Motor6D") then
		return j.C0, j.Part0
	elseif j:IsA("AnimationConstraint") then
		local a0 = j.Attachment0
		local part = a0 and a0.Parent
		if a0 and part and part:IsA("BasePart") then
			return a0.CFrame, part
		end
	end
	return nil, nil
end

local function setJointBase(j: Instance, cf: CFrame)
	if j:IsA("Motor6D") then
		j.C0 = cf
	elseif j:IsA("AnimationConstraint") then
		local a0 = j.Attachment0
		if a0 then
			a0.CFrame = cf
		end
	end
end

-- the neck offset that turns the head toward `face` by share `w` (0..1) of the subtle turn
local function lookBackOffset(base: CFrame, part0: BasePart, root: BasePart, head: Vector3, face: Vector3, w: number): CFrame
	local level = CFrame.lookAt(Vector3.zero, flat(root.CFrame.LookVector))
	local d = level:VectorToObjectSpace(face - head)
	local yaw = math.clamp(math.atan2(-d.X, -d.Z), -LB.YawMax, LB.YawMax) * LB.Share * w
	local pitch = math.clamp(math.atan2(d.Y, math.max(1e-3, math.sqrt(d.X * d.X + d.Z * d.Z))), -LB.PitchDown, LB.PitchUp) * LB.Share * w
	local q = level * CFrame.fromOrientation(pitch, yaw, 0) * level:Inverse() -- (a world rotation: yaw about up, then pitch)
	local jw = (part0.CFrame * base).Rotation
	return base * (jw:Inverse() * q * jw)
end
TalkController.lookBackOffset = lookBackOffset

local function lookBackRelease(lb: LookBack)
	local j = lb.joint
	if j and j.Parent and lb.base and lb.wrote then
		local cur = jointBase(j)
		if cur == lb.wrote then
			setJointBase(j, lb.base)
		end
	end
	lb.joint, lb.base, lb.wrote = nil, nil, nil
end

local function lookBackStep(dt: number)
	local lb = lookBack
	if not lb then
		return
	end
	local s = session
	local active = s ~= nil and s.alive and s.phase ~= "out" and s.npc == lb.npc
	local char = player.Character
	if char ~= lb.char then
		lb.joint, lb.base, lb.wrote = nil, nil, nil -- (a new character: the old joint went with the old one)
		lb.char = char
	end
	local rate = if active then LB.In else LB.Out
	lb.w += ((if active then 1 else 0) - lb.w) * (1 - math.exp(-dt * rate))
	if not active and lb.w < 0.01 then
		lookBackRelease(lb)
		if lb.conn then
			lb.conn:Disconnect()
		end
		lookBack = nil
		return
	end
	local head = char and char:FindFirstChild("Head")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local face = NpcController and NpcController.facePos(lb.npc)
	if not char or not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") or not face then
		return
	end
	local j = lb.joint
	if not j or not j.Parent then
		j = neckJointOf(char)
		lb.joint, lb.base, lb.wrote = j, nil, nil
		if not j then
			return
		end
	end
	local cur, part0 = jointBase(j :: Instance)
	if not cur or not part0 then
		return
	end
	if lb.wrote == nil or cur ~= lb.wrote then
		lb.base = cur -- (the first frame, or something else set it: that's the rest now)
	end
	setJointBase(j :: Instance, lookBackOffset(lb.base :: CFrame, part0, root, head.Position, face, lb.w))
	lb.wrote = (jointBase(j :: Instance)) -- (read back: the property may round)
end

local function startLookBack(npc: string)
	local lb = lookBack
	if lb then
		lb.npc = npc
		return
	end
	local nlb: LookBack = { npc = npc, w = 0, char = player.Character, joint = nil, base = nil, wrote = nil, conn = nil }
	lookBack = nlb
	nlb.conn = RunService.PreSimulation:Connect(function(dt)
		local ok, err = pcall(lookBackStep, dt)
		if not ok then
			warn("[TalkController] look back:", err)
			local cur = lookBack
			if cur then
				pcall(lookBackRelease, cur)
				if cur.conn then
					cur.conn:Disconnect()
				end
				lookBack = nil
			end
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------------------------------------------------
local function bindInput(on: boolean)
	if not on then
		ContextActionService:UnbindAction(ACTION)
		return
	end
	local keys: { Enum.KeyCode } = {}
	for k in ADVANCE do
		table.insert(keys, k)
	end
	for k in LEAVE do
		table.insert(keys, k)
	end
	for _, k in { K.One, K.Two, K.KeypadOne, K.KeypadTwo, K.DPadLeft, K.DPadRight } do
		table.insert(keys, k)
	end
	for _, k in SINK do
		table.insert(keys, k)
	end
	ContextActionService:BindActionAtPriority(ACTION, function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		local s = session
		local kc = input.KeyCode
		if not s or not panel then
			return Enum.ContextActionResult.Sink
		end
		if panel.offerOn then
			if kc == K.One or kc == K.KeypadOne then
				panel:pick(1)
			elseif kc == K.Two or kc == K.KeypadTwo or LEAVE[kc] then
				panel:pick(2)
			elseif kc == K.DPadLeft then
				panel:move(-1)
			elseif kc == K.DPadRight then
				panel:move(1)
			elseif ADVANCE[kc] then
				panel:pick()
			end
		elseif LEAVE[kc] then
			TalkController.leave()
		elseif ADVANCE[kc] or kc == K.DPadRight then
			TalkController.advance()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 70, table.unpack(keys))
end

local finish: (Session, Pose?) -> ()

local function beginOut(s: Session, len: number)
	if s.phase == "out" or not s.alive then
		return
	end
	s.phase = "out"
	s.outFrom = s.lastPose or { cf = workspace.CurrentCamera.CFrame, fov = workspace.CurrentCamera.FieldOfView }
	s.outT0 = os.clock()
	s.outLen = len
	if panel then
		panel:close()
	end
	local u = ui()
	if s.lettered and u and u._letterbox then
		s.lettered = false
		pcall(u._letterbox, u, false)
	end
	bindInput(false)
end

finish = function(s: Session, pose: Pose?)
	if not s.alive then
		return
	end
	s.alive = false
	pcall(RunService.UnbindFromRenderStep, RunService, "HeistTalkCamera")
	bindInput(false)
	if panel and panel.isOpen then
		panel:close(true)
	end
	local cam = workspace.CurrentCamera
	local onFoot = player:GetAttribute("ClientMode") ~= "Driving" or not s.car
	if cam and onFoot then
		-- the view you had, where you are now, handed back to Roblox's camera at that exact CFrame
		local p = pose or gameplayPose(s, cam)
		cam.CFrame = p.cf
		cam.FieldOfView = s.saved.fov
		local focus = s.saved.focus
		local _, _, root = charParts()
		if root and s.saved.rootPos then
			focus = focus + (root.Position - s.saved.rootPos)
		end
		cam.Focus = focus
		cam.CameraType = if s.saved.kind == Enum.CameraType.Scriptable then Enum.CameraType.Custom else s.saved.kind
	end
	restoreDof(s)
	if s.light then
		s.light.part:Destroy()
		s.light = nil
	end
	if s.glass then
		local V = visualsMod()
		if V and V.setInteriorView then
			pcall(V.setInteriorView, s.glass, false)
		end
		s.glass = nil
	end
	local u = ui()
	if s.lettered and u and u._letterbox then
		pcall(u._letterbox, u, false)
	end
	if u and s.modalWas ~= nil then
		u.modal = s.modalWas
	end
	local _, hum = charParts()
	if hum and s.autoRotate ~= nil then
		hum.AutoRotate = s.autoRotate
	end
	setPlayerJaw(0)
	if NpcController then
		pcall(NpcController.setTalking, s.npc, false)
	end
	if session == s then
		session = nil
	end
	rayCar = nil
	player:SetAttribute("TalkActive", nil)
end

local function abort(s: Session, why: string)
	if not s.alive then
		return
	end
	s.leaving = true
	s.advance = true
	lastResult = { npc = s.npc, aborted = why }
	beginOut(s, T.AbortOut)
end

-- the camera, every frame while a talk is open (Camera + 20)
local function step(dt: number)
	local s = session
	if not s or not s.alive then
		return
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local _, hum, root = charParts()
	local cm = player:GetAttribute("ClientMode")
	-- things that end a talk
	if not hum or hum.Health <= 0 or not root then
		finish(s, nil)
		return
	end
	if s.phase ~= "out" then
		if (cm ~= "OnFoot" and cm ~= "Driving") or (cm == "Driving") ~= s.car then
			abort(s, "mode")
		elseif (tonumber(player:GetAttribute("Heat")) or 0) > 0 or player:GetAttribute("Cuffed") ~= nil or player:GetAttribute("Arrest") ~= nil then
			abort(s, "police")
		elseif now - s.t0 > T.MaxTalk then
			abort(s, "watchdog")
		else
			-- the talk range is Missions.Rules' (2026-11-07: 16 on foot / 36 in a car; it was written here as 10 / 24)
			local range = talkRange(s.car) + T.LeaveRange
			if (root.Position - s.spot).Magnitude > range then
				abort(s, "far")
			end
		end
	end
	-- the face point (soft) and your head
	local face = NpcController and NpcController.facePos(s.npc)
	if face then
		s.H = s.H:Lerp(face, 1 - math.exp(-dt * T.FaceFollow))
	end
	local ph = playerHead()
	if ph then
		s.P = ph
		if NpcController then
			NpcController.setLook(s.npc, ph) -- (your head, the whole talk: never the lens, solo too)
		end
	end
	local vp = cam.ViewportSize
	local aspect = vp.X / math.max(vp.Y, 1)
	local live = gameplayPose(s, cam)
	local shot = s.shot or "close"
	local pose, d, aim = shotPose(s, shot, now, aspect)
	-- a pan between two similar shots
	if s.from then
		local k = smooth((now - s.fromT0) / T.Pan)
		if k >= 1 then
			s.from = nil
		else
			pose = { cf = (s.from :: Pose).cf:Lerp(pose.cf, k), fov = (s.from :: Pose).fov + (pose.fov - (s.from :: Pose).fov) * k }
		end
	end
	local out: Pose
	local w = 1
	if s.phase == "in" then
		local k = smooth((now - s.t0) / T.BlendIn)
		w = k
		out = { cf = live.cf:Lerp(pose.cf, k) + Y * (math.sin(math.pi * k) * s.arc), fov = live.fov + (pose.fov - live.fov) * k }
		if k >= 1 then
			s.phase = "talk"
		end
	elseif s.phase == "talk" then
		out = pose
	else
		local from = s.outFrom :: Pose
		local k = smooth((now - s.outT0) / s.outLen)
		w = 1 - k
		out = { cf = from.cf:Lerp(live.cf, k) + Y * (math.sin(math.pi * k) * s.arc), fov = from.fov + (live.fov - from.fov) * k }
		if k >= 1 then
			finish(s, live)
			return
		end
	end
	if s.phase ~= "out" then
		s.lastPose = out
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	cam.CFrame = out.cf
	cam.FieldOfView = out.fov
	cam.Focus = CFrame.new(aim)
	setDof(s, w, (out.cf.Position - aim).Magnitude, d.focusR, d.near)
	keyLight(s, out.cf.Position, aim, w)
	-- the mouse is free while the panel is up (Roblox's camera may have locked it)
	if s.phase ~= "out" then
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		if not UserInputService.MouseIconEnabled then
			UserInputService.MouseIconEnabled = true
		end
		showOwnBody()
	end
	-- on foot: you turn to face them
	if not s.car and s.turnTo and s.turnFrom and root then
		local k = smooth((now - s.t0) / T.TurnTime)
		local yaw = s.turnFrom + ((s.turnTo - s.turnFrom + math.pi) % (2 * math.pi) - math.pi) * k
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
		root.AssemblyAngularVelocity = Vector3.zero
		if k >= 1 then
			s.turnTo = nil
		end
	end
	-- your mouth on your own lines
	if s.speaker == "player" or s.playerJaw > 0 then
		if now - s.playerJawAt > 0.09 then
			s.playerJawT = 0
		end
		local rate = if s.playerJawT > s.playerJaw then 30 else 14
		s.playerJaw += (s.playerJawT - s.playerJaw) * (1 - math.exp(-dt * rate))
		if s.playerJaw < 0.01 and s.playerJawT == 0 then
			s.playerJaw = 0
		end
		setPlayerJaw(s.playerJaw * 0.8)
	end
end

local VOWELS = { a = true, e = true, i = true, o = true, u = true, y = true, A = true, E = true, I = true, O = true, U = true, Y = true }
local function mouthFor(ch: string): number
	if VOWELS[ch] then
		return 0.55 + math.random() * 0.25
	elseif string.match(ch, "%a") then
		return 0.22 + math.random() * 0.18
	end
	return 0.04
end

-- one line: the plate, the shot, the emote, the typing (returns once it has been read: advance / leave)
local function playLine(s: Session, line: any, aspect: number)
	local who = line.who or "npc"
	local name, color
	if who == "player" then
		name, color = string.upper(player.DisplayName), Color3.fromRGB(230, 233, 237)
		s.speaker = "player"
	else
		local id = if who == "npc" then s.npc else who
		name, color = personInfo(id)
		s.speaker = id
		if line.emote and NpcController then
			NpcController.emote(id, line.emote)
		end
	end
	local kind = chooseShot(s, line)
	setShot(s, kind, os.clock(), aspect)
	if who ~= "player" then
		s.npcLines += 1
	end
	panel:setSpeaker(name, color)
	if panel.setVoice then
		panel:setVoice(genderOf(s.speaker))
	end
	panel.onChar = function(ch: string)
		local open = mouthFor(ch)
		if s.speaker == "player" then
			s.playerJawT = open
			s.playerJawAt = os.clock()
		elseif NpcController then
			NpcController.mouth(s.speaker, open)
		end
	end
	sound("hover")
	panel:say(tostring(line.text or ""))
	s.advance = false
	while s.alive and not s.leaving and not s.advance do
		task.wait()
	end
end

-- the lines of one convo, one after another (only the people speak); `aspect` reads the screen's shape
local function playLines(s: Session, lines: { any }, aspect: () -> number)
	for _, line in lines do
		if not s.alive or s.leaving then
			break
		end
		if (line.who or "npc") ~= "player" then -- (only the people speak)
			playLine(s, line, aspect())
		end
	end
end

-- the offer card for mission `offer` with the reward / time the server sent; returns once it is picked (ACCEPT sends
-- MissionAccept(offer) and the person nods, LATER plays "back") or the talk is gone. `arm`: s it takes no ACCEPT after
-- it shows (TalkPanel:offer)
-- (SKYDIVE 2026-11-22) `sale` = the server's reply when the card is something to buy (JETT's parachute: not a mission): its
-- title, icon and price ride on the reply (TalkPanel `price`); ACCEPT sends MissionAccept(offer) as for a quest
local function offerCard(s: Session, offer: string, reward: any, time: any, aspect: number, arm: number?, sale: any?)
	local m = Config.Missions and Config.Missions[offer] or {}
	local person = Config.People and Config.People[s.npc]
	local extra = if type(sale) == "table" and type(sale.price) == "number" then sale else nil
	setShot(s, chooseShot(s, nil), os.clock(), aspect)
	local picked: string? = nil
	panel:offer({
		icon = m.icon or (extra and extra.icon) or "talkOffer", title = m.title or (extra and extra.title) or offer, reward = reward, time = time,
		crates = m.crates, color = person and person.color, arm = arm, price = extra and extra.price,
	}, function(choice: string)
		picked = choice
	end)
	while s.alive and picked == nil do
		task.wait()
	end
	if not s.alive then
		return
	end
	if picked == "accept" then
		sound("confirm")
		local re = remote("MissionAccept")
		if re then
			pcall(function()
				(re :: RemoteEvent):FireServer(offer)
			end)
		end
		lastResult.accepted = offer
		if NpcController then
			NpcController.emote(s.npc, "nod")
		end
	else
		sound("back")
		lastResult.later = offer
	end
end

local function run(s: Session)
	local res = askServer(s.npc)
	if not s.alive then
		return
	end
	s.resp = res
	lastResult = { npc = s.npc, resp = res }
	if type(res) ~= "table" or res.ok ~= true then
		sound("error")
		lastResult.refused = if type(res) == "table" then res.reason else "noreply"
		local why = lastResult.refused
		notice(REFUSED[why] or (if why == "busy" then (raceWhy() or "busy") else nil))
		s.leaving = true
		beginOut(s, T.RefusedOut)
		return
	end
	-- a quest's end (arrive / thanks lines) may carry the person's next quest: the talk goes straight on to it (header)
	local nx = if type(res.offer) ~= "string" and type(res.next) == "table" and type(res.next.offer) == "string"
		then res.next
		else nil
	local lines = Config and Config.Convos and Config.Convos[res.convo]
	if (type(lines) ~= "table" or #lines == 0) and not nx then
		s.leaving = true
		beginOut(s, T.RefusedOut)
		return
	end
	-- the first line types as the camera settles
	local wait = s.t0 + T.FirstLine - os.clock()
	if wait > 0 then
		task.wait(wait)
	end
	if not s.alive then
		return
	end
	local cam = workspace.CurrentCamera
	local function aspect(): number
		local vp = cam.ViewportSize
		return vp.X / math.max(vp.Y, 1)
	end
	-- a chip: what this talk just paid, or the wait for a repeat
	if res.done == true and type(res.reward) == "number" then
		panel:chip("reward", res.reward)
	elseif type(res.wait) == "number" and res.wait > 0 then
		panel:chip("wait", res.wait)
	end
	if type(lines) == "table" then
		playLines(s, lines, aspect)
	end
	if not s.alive then
		return
	end
	-- the offer
	local offer = res.offer
	if type(offer) == "string" and not s.leaving then
		offerCard(s, offer, res.reward, res.time, aspect(), nil, res) -- (SKYDIVE 2026-11-22: res carries a sale's price)
	elseif nx and not s.leaving then
		-- straight on to the person's next quest: the reward chip shrinks away, their offer lines, its card
		lastResult.next = nx.offer
		local more = Config.Convos and Config.Convos[nx.convo]
		local hasLines = type(more) == "table" and #more > 0
		panel:chip(nil, nil, hasLines) -- (no lines of its own: gone at once, the card comes now)
		if hasLines then
			playLines(s, more, aspect)
		end
		if s.alive and not s.leaving then
			offerCard(s, nx.offer, nx.reward, nx.time, aspect(), T.NextArm)
		end
	end
	beginOut(s, T.BlendOut)
end

function TalkController.active(): string?
	return if session and session.alive then session.npc else nil
end

function TalkController.advance()
	local s = session
	if not s or not s.alive or s.phase == "out" or not panel then
		return
	end
	if panel.typing then
		panel:finish()
		return
	end
	if not s.resp then
		return -- (the server hasn't answered yet)
	end
	sound("click")
	s.advance = true
end

function TalkController.leave()
	local s = session
	if not s or not s.alive or s.phase == "out" then
		return
	end
	if panel and panel.offerOn then
		panel:pick(2)
		return
	end
	sound("back")
	s.leaving = true
	s.advance = true
	lastResult = lastResult or {}
	beginOut(s, T.BlendOut)
end

function TalkController.start(npc: string): boolean
	if session and session.alive then
		return false
	end
	if not Config or not NpcController then
		return false
	end
	local cm = player:GetAttribute("ClientMode")
	if cm ~= "OnFoot" and cm ~= "Driving" then
		return false
	end
	if player:GetAttribute("TalkActive") == true or (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
		return false
	end
	if player:GetAttribute("RaceState") ~= nil then
		notice(raceWhy())
		return false -- (races, 2026-11-06 port: no TALK in a race lobby or a race; MissionService refuses it there too)
	end
	local _, hum, root = charParts()
	local cam = workspace.CurrentCamera
	local p = getPanel()
	if not hum or hum.Health <= 0 or not root or not cam or not p then
		return false
	end
	local car = cm == "Driving"
	local spotPos = nil
	do
		local person = Config.People[npc]
		local okP, places = pcall(function()
			local m = Shared:FindFirstChild("Missions")
			local pm = m and m:FindFirstChild("Places")
			return pm and require(pm :: ModuleScript)
		end)
		local spot = okP and places and person and places.Spots and places.Spots[person.spot]
		if spot and typeof(spot.cf) == "CFrame" then
			spotPos = spot.cf.Position
		end
	end
	local face = NpcController.facePos(npc)
	if not spotPos or not face then
		return false
	end
	local head = playerHead() or root.Position
	local F = flat(head - spotPos)
	-- a call on the card (or one waiting) gives way to the talk
	pendingCall = nil
	TalkController.endCall(true)
	local s: Session = {
		npc = npc, alive = true, phase = "in", t0 = os.clock(), car = car,
		F = F, R = Y:Cross(F), side = 1, H = face, P = head, spot = spotPos,
		shot = nil, shotT0 = os.clock(), keep = 1, from = nil, fromT0 = 0, outFrom = nil, outT0 = 0, outLen = T.BlendOut,
		saved = { cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, rootPos = root.Position, kind = cam.CameraType },
		speaker = "npc", advance = false, leaving = false, resp = nil, lastPose = nil, autoRotate = nil,
		turnFrom = nil, turnTo = nil, playerJaw = 0, playerJawAt = 0, playerJawT = 0, dof = nil, dofW = 0, modalWas = nil,
		lettered = false, lastShots = {}, npcLines = 0, solo = false, arc = if car then T.ArcCar else T.Arc, glass = nil,
	}
	session = s
	shotAspect = cam.ViewportSize.X / math.max(cam.ViewportSize.Y, 1)
	if car then
		local cars = workspace:FindFirstChild("Cars")
		rayCar = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	else
		rayCar = nil
	end
	player:SetAttribute("TalkActive", true)
	local ok, err = pcall(function()
		-- the shots pick their side of the line between you; with a wall between you (or no room at all) the talk is
		-- shot from in front of them along their own look (their shots only), and they face that way
		prepare(npc)
		local room
		s.side, room = pickSide(s)
		if room <= 0 or not inView(npc, face, head) then
			local okSpot, look = pcall(function()
				local person = Config.People[npc]
				local m = Shared:FindFirstChild("Missions")
				local places = require((m :: Instance):FindFirstChild("Places") :: ModuleScript) :: any
				return places.Spots[person.spot].cf.LookVector
			end)
			s.solo = true
			s.F = flat(if okSpot and typeof(look) == "Vector3" then look else F)
			s.R = Y:Cross(s.F)
			s.side = pickSide(s)
		end
		-- the person turns to you (or, solo, to their front, where the shots are) and looks at your head
		NpcController.setTalking(npc, true, head, if s.solo then face + s.F * 6 else nil)
		-- you look back at them
		startLookBack(npc)
		-- from the car: its glass in the see-through look, so you show in the shots (not in first person: it already is)
		if car and rayCar then
			local vis = rayCar:FindFirstChild("Visual")
			local V = vis and visualsMod()
			if V and V.setInteriorView and V.cameraInside and not V.cameraInside(vis) then
				pcall(V.setInteriorView, vis, true)
				s.glass = vis :: Model
			end
		end
		local vp = cam.ViewportSize
		-- the zoom aims at the close-up (or the next best); the first line keeps it
		setShot(s, chooseShot(s, { who = "npc", shot = "close" }), os.clock(), vp.X / math.max(vp.Y, 1))
		-- on foot: you turn to them
		if not car then
			local d = flat(spotPos - root.Position)
			s.turnFrom = select(2, root.CFrame:ToOrientation())
			s.turnTo = math.atan2(-d.X, -d.Z)
			s.autoRotate = hum.AutoRotate
			hum.AutoRotate = false
			cam.CameraType = Enum.CameraType.Scriptable
		end
		if GamepadService.GamepadCursorEnabled then
			pcall(function()
				GamepadService:DisableGamepadCursor()
			end)
		end
		local u = ui()
		if u then
			s.modalWas = u.modal == true
			u.modal = true
			if u._letterbox then
				s.lettered = pcall(u._letterbox, u, true)
			end
		end
		-- the depth of field: BlurController's effect under the camera (it blends this talk's lens in; not on phones / low
		-- graphics / blur off)
		local lowGfx = (tonumber(player:GetAttribute("SettingParticles")) or 1) < 0.5
		local e = cam:FindFirstChild("RoadsterDistanceBlur")
		if e and e:IsA("DepthOfFieldEffect") and not PHONE and not lowGfx and player:GetAttribute("SettingBlur") ~= false then
			s.dof = { e = e, focus = e.FocusDistance, radius = e.InFocusRadius }
		end
		p.onAdvance = TalkController.advance
		p.onLeave = TalkController.leave
		p:setSpeaker(personInfo(npc))
		p:chip(nil)
		p:open()
		bindInput(true)
		pcall(RunService.UnbindFromRenderStep, RunService, "HeistTalkCamera") -- (never two)
		RunService:BindToRenderStep("HeistTalkCamera", Enum.RenderPriority.Camera.Value + 20, function(dt)
			local okStep, errStep = pcall(step, dt)
			if not okStep then
				warn("[TalkController]", errStep)
				local cur = session
				if cur then
					finish(cur, nil)
				end
			end
		end)
	end)
	if not ok then
		warn("[TalkController] start:", err)
		finish(s, nil)
		return false
	end
	task.spawn(function()
		local okRun, errRun = pcall(run, s)
		if not okRun then
			warn("[TalkController] talk:", errRun)
			if s.alive then
				beginOut(s, T.AbortOut)
			end
		end
	end)
	return true
end

---------------------------------------------------------------------------------------------------------------------
-- Calls: a person on the call card (see the header)
---------------------------------------------------------------------------------------------------------------------
local function getCallCard(): any
	if callCard and callCard.alive then
		return callCard
	end
	TalkPanel = TalkPanel or uiChild("TalkPanel")
	local u = ui()
	if not TalkPanel or not TalkPanel.newCall or not u then
		return nil
	end
	local ok, c = pcall(TalkPanel.newCall, u)
	if not ok then
		warn("[TalkController] call card:", c)
		return nil
	end
	callCard = c
	return c
end

-- a click / tap on the card or an advance key: the whole line at once while it types, else the next line
local function callAdvance()
	local c = callCard
	if not c or not c.isOpen then
		return
	end
	if c.typing then
		c:finish()
	else
		callState.next = true
	end
end

local function bindCallInput(on: boolean)
	if not on then
		ContextActionService:UnbindAction(CALL_ACTION)
		return
	end
	ContextActionService:BindActionAtPriority(CALL_ACTION, function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local kc = input.KeyCode
		if (kc == K.T or kc == K.ButtonL1) and NpcController and NpcController.shownNpc and NpcController.shownNpc() then
			return Enum.ContextActionResult.Pass -- (a talk prompt is up: the key opens that talk, which ends the call)
		end
		-- (TELEPORT TO ROAD owned T until 2026-11-07; it is on G / gamepad Y now, so T here is always the call's)
		if not callCard or not callCard.isOpen then
			return Enum.ContextActionResult.Pass
		end
		callAdvance()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 60, table.unpack(CALL_KEYS))
end

function TalkController.endCall(instant: boolean?)
	callToken += 1
	callState.open = false
	bindCallInput(false)
	if callCard and callCard.isOpen then
		callCard:close(instant)
	end
end

-- a person speaks on the call card: their `convo` lines (Config.Convos), one after another; false if a talk is open,
-- the convo doesn't exist or the card can't be made
function TalkController.call(npc: string, convo: string): boolean
	if session and session.alive then
		return false
	end
	local lines = Config and Config.Convos and Config.Convos[convo]
	if type(lines) ~= "table" or #lines == 0 then
		return false
	end
	local card = getCallCard()
	if not card then
		return false
	end
	TalkController.endCall(true) -- (a call already on the card: replaced)
	callToken += 1
	local token = callToken
	local _, color = personInfo(npc)
	card.onAdvance = callAdvance
	card:open({ icon = npc, color = color, face = npc }) -- (their face in the well once it's built: TalkPanel.portrait)
	bindCallInput(true)
	callState = { open = true, npc = npc, convo = convo, line = 0, lines = #lines, next = false, started = os.clock() }
	task.spawn(function()
		local ok, err = pcall(function()
			for i, line in lines do
				if callToken ~= token then
					return
				end
				local who = line.who or "npc"
				if who == "player" then
					continue -- (only the people speak)
				end
				callState.line = i
				local id = if who == "npc" then npc else who
				local nm, col = personInfo(id)
				card:setSpeaker(nm, col, genderOf(id))
				local text = tostring(line.text or "")
				callState.next = false
				card:say(text)
				while callToken == token and card.typing do
					task.wait()
				end
				if callToken ~= token then
					return
				end
				-- (a tap while it revealed only showed it whole; one after that, even in the same frame, moves on)
				local read = math.clamp(CALL.ReadBase + CALL.ReadPerChar * (utf8.len(text) or #text), CALL.ReadMin, CALL.ReadMax)
				card:readBar(read)
				local t0 = os.clock()
				while callToken == token and not callState.next and os.clock() - t0 < read do
					task.wait()
				end
			end
		end)
		if not ok then
			warn("[TalkController] call:", err)
		end
		if callToken == token then
			TalkController.endCall(false)
		end
	end)
	return true
end

-- MISSION's events: a cleared mission with an `ending` queues that convo as a call from its giver
local function onMissionEvent(kind: string, data: any)
	if kind ~= "complete" or type(data) ~= "table" or type(data.ending) ~= "string" or not Config then
		return
	end
	local m = Config.Missions and Config.Missions[data.id]
	local npc = (m and m.giver) or data.npc
	if type(npc) ~= "string" or not (Config.Convos and Config.Convos[data.ending]) then
		return
	end
	pendingCall = { npc = npc, convo = data.ending, at = os.clock() }
	-- their face for the call card, built while MISSION COMPLETE shows
	TalkPanel = TalkPanel or uiChild("TalkPanel")
	if TalkPanel and TalkPanel.portrait then
		pcall(TalkPanel.portrait, npc)
	end
end

local MissionHud: any = nil
local function callReady(p: { npc: string, convo: string, at: number }): boolean
	local cm = player:GetAttribute("ClientMode")
	if cm ~= "OnFoot" and cm ~= "Driving" then
		return false
	end
	if player:GetAttribute("TalkActive") == true or (session and session.alive) then
		return false
	end
	local age = os.clock() - p.at
	if age < CALL.MinDelay then
		return false
	end
	if age >= CALL.MaxWait then
		return true
	end
	MissionHud = MissionHud or uiChild("MissionHud")
	local okH, h = pcall(function()
		return MissionHud and MissionHud.debugHud and MissionHud.debugHud()
	end)
	if not okH or type(h) ~= "table" or type(h.queue) ~= "table" or type(h.bannerUntil) ~= "number" then
		return age >= CALL.NoHud
	end
	if #h.queue > 0 then
		return false -- (the MISSION COMPLETE banner hasn't come up yet)
	end
	return os.clock() >= h.bannerUntil - CALL.BannerLead
end
TalkController._onMissionEvent = onMissionEvent -- (tests)

local function callTick()
	local p = pendingCall
	if p and callReady(p) then
		pendingCall = nil
		TalkController.call(p.npc, p.convo)
	end
	if callState.open then
		local cm = player:GetAttribute("ClientMode")
		if cm ~= "OnFoot" and cm ~= "Driving" then
			TalkController.endCall(true) -- (the garage, the menu: the call is over)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Tests (edit mode, no play test): the shots a spot would get, against the real map
---------------------------------------------------------------------------------------------------------------------
-- spotCF: the person's spot; you stand `dist` studs in front of them (along its look, `off` studs to the side), on
-- foot or in the car; returns each shot's lens, aim, wall keep and where the face lands on screen
function TalkController.planShots(spotCF: CFrame, opts: any?): any
	local o = opts or {}
	local car = o.car == true
	local face = spotCF.Position + Y * (o.faceUp or 4.15)
	local look = flat(spotCF.LookVector)
	local spotLook = look
	if o.angle then
		look = CFrame.fromAxisAngle(Y, math.rad(o.angle)):VectorToWorldSpace(look)
	end
	local right = Y:Cross(look)
	local dist = o.dist or (if car then 9 else 5)
	local stand = spotCF.Position + look * dist + right * (o.off or 0)
	local head = stand + Y * (if car then 3.2 else 4.6)
	local F = flat(head - spotCF.Position)
	local s: any = {
		npc = o.npc, alive = true, phase = "talk", t0 = 0, car = car, F = F, R = Y:Cross(F), side = 1, H = face, P = head,
		spot = spotCF.Position, shot = nil, shotT0 = 0, keep = 1, npcLines = 0, solo = false, arc = 0,
	}
	rayCar = o.carModel
	shotAspect = o.aspect or (16 / 9)
	if o.top then
		topCache, topAt = o.top, math.huge
	end
	if o.blockers then
		blockers[o.npc or "?"] = { at = os.clock(), parts = o.blockers, ready = true, busy = false }
		s.npc = o.npc or "?"
	end
	local room
	s.side, room = pickSide(s)
	local seen = inView(s.npc, face, head)
	if room <= 0 or not seen then
		s.solo = true
		s.F = spotLook
		s.R = Y:Cross(spotLook)
		s.side, room = pickSide(s)
	end
	local aspect = o.aspect or (16 / 9)
	local top = o.top or 0.72
	local out = { side = s.side, solo = s.solo, seen = seen, room = room, shots = {} }
	for kind in { close = true, medium = true, two = true, player = true } do
		local k = shotKeep(s, kind, s.side)
		s.keep = if k > 0 then k else 1
		local eye, aim, d = shotRaw(s, kind, s.side, 0)
		eye = aim + (eye - aim) * s.keep
		local y = T.FrameTop + (top - T.FrameTop) * T.FrameAt
		local fov = fovFor(d.fov, s.keep)
		local cf = frameCF(eye, aim, fov, d.sx * s.side, 1 - 2 * y, aspect)
		local fx, fy, depth = project(cf, fov, aspect, aim)
		out.shots[kind] = { keep = k, eye = eye, aim = aim, cf = cf, fov = fov, faceX = fx, faceY = fy, depth = depth }
	end
	return out
end

function TalkController.state(): any
	local s = session
	return {
		open = s ~= nil and s.alive, npc = s and s.npc, phase = s and s.phase, shot = s and s.shot, side = s and s.side,
		last = lastResult, glass = s ~= nil and s.glass ~= nil, lookBack = lookBack and lookBack.w,
		call = { open = callState.open, npc = callState.npc, convo = callState.convo, line = callState.line, lines = callState.lines },
		pendingCall = pendingCall and pendingCall.convo,
	}
end

function TalkController:Init()
	-- a TalkActive left over (a reload) would lock the controls
	if player and player:GetAttribute("TalkActive") ~= nil then
		player:SetAttribute("TalkActive", nil)
	end
end

function TalkController:Start()
	local missions = Shared:WaitForChild("Missions", 60)
	if not missions then
		return
	end
	local okG, config = pcall(function()
		return require(missions:WaitForChild("Config", 30) :: ModuleScript)
	end)
	local okC, cast = pcall(function()
		return require(missions:WaitForChild("Cast", 30) :: ModuleScript)
	end)
	Config = if okG then config else nil
	Cast = if okC then cast else nil
	local okN, npcCtl = pcall(function()
		return require(script.Parent:WaitForChild("NpcController") :: ModuleScript)
	end)
	if not okN then
		warn("[TalkController] NpcController missing:", npcCtl)
		return
	end
	NpcController = npcCtl
	NpcController.talkRequested:Connect(function(npc: string)
		TalkController.start(npc)
	end)
	NpcController.promptShown:Connect(function(npc: string)
		prepare(npc)
	end)
	player.CharacterRemoving:Connect(function()
		local s = session
		if s then
			finish(s, nil)
		end
		TalkController.endCall(true)
	end)
	-- MISSION's events (a cleared mission's ending call), and the call queue
	task.spawn(function()
		local mc = script.Parent:WaitForChild("MissionController", 60)
		if not mc then
			return
		end
		local okM, MC = pcall(require, mc :: ModuleScript)
		if okM and type(MC) == "table" and MC.changed then
			MC.changed:Connect(function(kind: string, data: any)
				local ok, err = pcall(onMissionEvent, kind, data)
				if not ok then
					warn("[TalkController] mission event:", err)
				end
			end)
		end
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(callTick)
		if not ok then
			warn("[TalkController] call:", err)
		end
	end)
end

return TalkController
