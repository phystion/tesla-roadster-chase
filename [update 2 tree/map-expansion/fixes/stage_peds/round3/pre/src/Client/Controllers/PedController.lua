--!strict
--[[
	PedController (2026-11-20, peds-draw; user: "add running npc's in the game, have them abide by rules like no going
	when cars are going in a green light. Npc cars on road should never hit walking npc's , but collisions should occur
	if a car like a police car or client vehicle , or a hit npc car runs into a npc"). Numbers: Shared/PedConfig.
	Contract: backups\2026-11-20-peds-wanted-daynight\SPEC.md, section B.

	Who walks where and when is Shared/Peds (the same timetable on every machine, like the traffic). This draws the
	nearest of them on this client and lets cars hit them:
	  * The plan: once TrafficController has the traffic plan, Peds.build in a spawned thread (again if a new traffic
	    plan comes).
	  * Who is drawn: the Draw.Shown nearest (phones PhoneShown) within Draw.In of the camera, kept until Draw.Out;
	    chosen every Draw.PickEvery s with Peds.near, never per frame (one already drawn ranks Out - In nearer, so two
	    at the same distance don't swap back and forth). Nobody in the menus (Draw.Away), in a ground race
	    (Traffic.raceOff: its traffic is gone too) or in a film (attribute AdminCine).
	  * Bodies: dressed R15s built here the Admin Abuse film's way (Shared/AdminAbuse/CineRig: fromLook a Robloxian 2.0
	    body in IntroCast's free Roblox heads / hair / clothes, Rig.new = rigid Motor6Ds, anchored root, nothing
	    collides, queried or touched), every part in MissionService's body group that collides with nothing (as
	    NpcController's people: a Humanoid keeps its torso CanCollide), x Draw.Scale, an Animator. A ped's look is
	    variant (ped.look % Draw.Looks) + 1, so it is the same every time; a body leaving the screen waits in a pool for
	    any ped of its variant (Draw.Keep spares at most), at most Draw.BuildsAtOnce builds in flight. Shadows only
	    from the big parts (Missions.Cast.Shadow, as NpcController), none on phones.
	  * Moving: each frame Peds.at -> where, which way, mode; the floor under it from a ray every Draw.GroundEvery
	    (the map only), eased (Draw.GroundEase) so a kerb doesn't pop; the roots moved in one BulkMoveTo, none while a
	    ped stands still or is off screen (ViewCull). Clips by mode (Walk / Run at the pace, Idle when standing),
	    switched only when the mode changes. A jump of more than JUMP studs (a lap that ran over, Peds) fades out,
	    moves, fades in (Draw.Fade), as does every body coming and going.
	  * Hits (PedConfig.Hit): each drawn ped against my car while I drive it, other players' cars, the police cars
	    this client shows (CopView) and traffic wrecks in flight (TrafficController.debugActive's proxies). Traffic on
	    its timetable never hits (Peds' crossing rule). Same exceptions for my car as TrafficController.checkContacts:
	    RaceGhost, an over-flip.
	  * A hit ped becomes a thrown ragdoll on this client only (Shared/Ragdoll): the car's velocity x Carry, the hop Up,
	    Side away from the car's centre line, tumbling at Spin. Its limbs weigh next to nothing (Hit.Density), so even
	    touching a car they can't shove, lift or slow it; Ragdoll's group already keeps them off cars. Once it has come
	    to rest (Hit.Down) it GETS UP (2026-11-20, user: "make them ragdoll but dont make them go limp, they should get
	    back up"), then it is a drawn ped again that runs back to where its route has it by now (Drawn.back, Hit.Back)
	    and can be hit again on the way. Hit.Ragdolls lying at most (the oldest gets up early). A body with no ground
	    under it, or thrown before the people were rebuilt or a menu opened, fades over Hit.FadeOut instead, lying as it
	    fell. The hit sounds and my car's reaction are PedHitController's (carReact for my car,
	    bodyHit for the rest), and only MY car's hit is reported: NpcHit ("ped", id, server time) -> WantedService.
	  * The get-up (2026-11-21, user: "add a getting up animation for the npc's with them pushing off ground with hands"):
	    Shared/PedGetUp, by code: it rolls onto its front, pushes up on its planted hands, gets its knees under it,
	    steps up and stands, turning to its route (Hit.GetUp). Each joint's pose is read from where the ragdoll's parts
	    lie and held before its joints come back, so nothing snaps; then every frame its root and every Transform are
	    written here (no clip plays meanwhile: all were stopped at the throw). It ends in the rest pose at r.to, every
	    Transform identity, as a body in the pool always is.
	Test hooks: PedController.state() -> counts and ms per frame; PedController.debugHit(id) throws a drawn ped as if a
	car hit it from behind; PedController.debug (the pure parts, for tools\ped_draw_check.lua).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PedConfig = require(Shared:WaitForChild("PedConfig"))
local Peds = require(Shared:WaitForChild("Peds"))
local RoadNetwork = require(Shared:WaitForChild("RoadNetwork"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local CarFeelConfig = require(Shared:WaitForChild("CarFeelConfig"))
local CopView = require(Shared:WaitForChild("CopView"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))
local Ragdoll = require(Shared:WaitForChild("Ragdoll"))
local PedGetUp = require(Shared:WaitForChild("PedGetUp"))
local Net = require(Shared:WaitForChild("Net"))
local IntroCast = require(Shared:WaitForChild("IntroCast"))
local Rig = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("CineRig"))
local MissionCast = require(Shared:WaitForChild("Missions"):WaitForChild("Cast"))

local D = PedConfig.Draw
local A = PedConfig.Anims
local H = PedConfig.Hit
local TC = ChaseConfig.Traffic
local PH = CarFeelConfig.PedHit

local player = Players.LocalPlayer
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- (NpcController's phone test)
local SHOWN = if PHONE then D.PhoneShown else D.Shown
local IN = if PHONE then D.PhoneIn else D.In
local OUT = if PHONE then D.PhoneOut else D.Out
local PICK_EVERY, GROUND_EASE, LOOKS, KEEP, DENSITY = D.PickEvery, D.GroundEase, D.Looks, D.Keep, H.Density

local JUMP = 6 -- studs between two frames that count as a jump (SPEC B: fade out, move, fade in)
local CLIP_BLEND = 0.25 -- s a clip change blends over
local BODY_GROUP = "HeistNpcBody" -- MissionService's collision group that collides with nothing (NpcController's people)
local CAR_HALF = Vector2.new(TC.PlayerHalfWidth, TC.PlayerHalfLength) -- a player's car; cops are the same 3.5 x 7.3 (checkContacts)
local CULL_RADIUS = 3 -- studs: a body's bounding radius for ViewCull (it adds its own margin)

local PedController = {}

type Body = {
	model: Model,
	root: BasePart,
	parts: { BasePart },
	animator: Animator,
	stand: number, -- the root's centre over the soles
	variant: number,
	tracks: { [string]: AnimationTrack },
	joints: { [string]: Motor6D }, -- (the get-up writes their Transforms; identity whenever it is a drawn ped or spare)
	rig: any?, -- PedGetUp's measures of it, made at its first get-up
}
type Drawn = {
	ped: any,
	body: Body?,
	vis: number, -- 0 = unseen .. 1 = shown
	removing: boolean, -- fading out for good
	jumping: boolean, -- fading out to be moved
	pos: Vector3?,
	dir: Vector3,
	mode: string?,
	clip: string?,
	y: number?, -- eased floor height
	yTarget: number,
	rayAt: number,
	wrote: CFrame?, -- the root's last write
	back: { pos: Vector3, speed: number, giveUp: number }?, -- running back to its route after a hit (Hit.Back)
}
-- phase "down" = the ragdoll; "rise" = getting up (PedGetUp's `getup`) to `to`; "fade" = it can't get up
type Thrown = { body: Body, ped: any, plan: any, phase: string, at: number, dir: Vector3, restAt: number?, t0: number, getup: any?, to: CFrame?, ground: number?, d: Drawn? }

local plan: any = nil -- Peds' plan
local trafficPlan: any = nil -- the traffic plan it was built from
local planning = false
local folder: Folder? = nil
local drawn: { [number]: Drawn } = {}
local thrown: { Thrown } = {}
local hidden: { [number]: number } = {} -- ped id -> os.clock() it may be drawn again (math.huge while its thrown body is out)
local pool: { [number]: { Body } } = {} -- variant -> spare bodies
local spares: { Body } = {} -- every spare, oldest first (the pool's limit)
local wanted: { [number]: number } = {} -- variant -> drawn peds waiting for a body of it
local inflight: { [number]: number } = {} -- variant -> builds of it under way
local building = 0
local pickAt = 0
local lastCam: Vector3? = nil -- PEDS EVERYWHERE 2026-11-24: the camera at the last pick (its speed, for a phone's look ahead)
local lastCamAt = 0
local away = false
local cars: { Model } = {} -- workspace.Cars' models (kept on add / remove, not listed every frame)
local stats = { hits = 0, reports = 0, builds = 0, ms = 0, frames = 0 }
local TCm: any = nil -- TrafficController
local DCm: any = nil -- DriveController
local PHC: any = nil -- PedHitController

local anims: { [string]: Animation } = {}
for _, name in { "Walk", "Run", "Idle" } do
	local a = Instance.new("Animation")
	a.AnimationId = A[name]
	anims[name] = a
end

---------------------------------------------------------------------------------------------------------------------
-- Pure parts (PedController.debug)
---------------------------------------------------------------------------------------------------------------------

-- the clip for a mode and its playback speed for this ped's pace (the clips look right at WalkAt / RunAt on a x1 rig).
-- Peds: a ped keeps its one pace; "crossrun" = a runner crossing, "cross" = a walker crossing
local function clipFor(ped: any, mode: string): (string, number)
	if mode == "wait" or mode == "rest" then
		return "Idle", 1
	end
	if mode == "run" or mode == "crossrun" then
		return "Run", ped.speed / (A.RunAt * D.Scale)
	end
	return "Walk", ped.speed / (A.WalkAt * D.Scale)
end

-- does a box (centre cf, flat half sizes, velocity) moving fast enough hit a ped standing with its centre at p?
-- Returns the hit and which side of the box's centre line the ped is on (+1 = its right).
local function hitTest(cf: CFrame, halfX: number, halfZ: number, vel: Vector3, p: Vector3): (boolean, number)
	if vel.X * vel.X + vel.Z * vel.Z < H.MinSpeed * H.MinSpeed or math.abs(p.Y - cf.Y) > H.Level then
		return false, 0
	end
	local dx, dz = p.X - cf.X, p.Z - cf.Z
	local lv = cf.LookVector
	local m = math.sqrt(lv.X * lv.X + lv.Z * lv.Z)
	if m < 0.2 then
		-- (a wreck standing on its nose: its footprint as a circle)
		local r = math.max(halfX, halfZ) + H.Radius
		return dx * dx + dz * dz <= r * r, 0
	end
	local fx, fz = lv.X / m, lv.Z / m
	local along = dx * fx + dz * fz
	local across = dx * -fz + dz * fx -- (the box's right: look x up)
	local hit = math.abs(along) <= halfZ + H.Radius and math.abs(across) <= halfX + H.Radius
	return hit, if across >= 0 then 1 else -1
end

-- the throw's launch: the car's velocity x Carry, the hop (Up: base + per studs/s, capped), Side away from its centre line
local function launchOf(cf: CFrame, vel: Vector3, side: number): Vector3
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	local up = math.min(H.Up[1] + speed * H.Up[2], H.Up[3])
	local rv = cf.RightVector
	local sideV = Vector3.new(rv.X, 0, rv.Z)
	sideV = if sideV.Magnitude > 0.1 and side ~= 0 then sideV.Unit * side else Vector3.zero
	return flat * H.Carry + Vector3.new(0, up, 0) + sideV * H.Side
end

-- who is drawn: the nearest SHOWN of `list` (each { ped, dist }), new ones within `inR`, drawn ones within `outR`
-- (and ranked outR - inR nearer); returns { [id] = ped }
local function choose(list: { any }, isDrawn: (number) -> boolean, shown: number, inR: number, outR: number): { [number]: any }
	local cands = {}
	for _, c in list do
		local cur = isDrawn(c.ped.id)
		if (cur and c.dist <= outR) or c.dist <= inR then
			table.insert(cands, { ped = c.ped, key = c.dist - (if cur then outR - inR else 0) })
		end
	end
	table.sort(cands, function(a, b)
		return a.key < b.key
	end)
	local out = {}
	for i = 1, math.min(shown, #cands) do
		out[cands[i].ped.id] = cands[i].ped
	end
	return out
end

-- a ped's look from its seed: one of LOOKS variants of IntroCast's free Roblox heads, hair and clothes. Every body part is
-- its skin colour (2026-11-21, user: "bacon hair arms are green why it should be same color as face for hands and kneck
-- of npcs and overall body"): classic shirts and pants are see-through where the garment has no cloth (short sleeves,
-- the hands, the neck), and an under colour showed there (IntroCast's Under: blue, red, green ...). The film's cast and
-- the intro crowd keep CineRig / IntroCast's own looks.
local function lookOf(variant: number): any
	local IC = IntroCast.Config
	local r = Random.new(PedConfig.Seed + variant)
	local function any(list: { any }): any
		return list[r:NextInteger(1, #list)]
	end
	local _ = any(IC.Under) -- (still drawn, so every look keeps its head, hair, clothes and skin)
	local look = { head = any(IC.Heads), hair = any(IC.Hair), shirt = any(IC.Shirts), pants = any(IC.Pants), skin = any(IC.Skin) }
	look.suit, look.legs = look.skin, look.skin
	return look
end

local function variantOf(ped: any): number
	return ped.look % LOOKS + 1
end

---------------------------------------------------------------------------------------------------------------------
-- Bodies
---------------------------------------------------------------------------------------------------------------------

local function bodiesFolder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "LocalPeds"
		f.Parent = PedController.debugParent or workspace
		folder = f
	end
	return folder :: Folder
end

local function setAlpha(body: Body, a: number)
	for _, p in body.parts do
		p.LocalTransparencyModifier = a
	end
end

-- the root's centre over the soles at rest, down the right leg's joints (IntroCast's standHeight: exact before anything
-- is solved, where the parts as built sit ~1 stud off the joints)
local function standHeight(model: Model): number
	local cf = CFrame.identity
	for _, name in { "Root", "RightHip", "RightKnee", "RightAnkle" } do
		local j = model:FindFirstChild(name, true)
		if not j or not j:IsA("Motor6D") then
			return 3.2 * D.Scale
		end
		cf = cf * j.C0 * j.C1:Inverse()
	end
	local foot = model:FindFirstChild("RightFoot") :: BasePart?
	return -(cf.Y - (if foot then foot.Size.Y / 2 else 0.25))
end

local function makeBody(variant: number): Body?
	local model = Rig.fromLook(lookOf(variant), IntroCast.Config.Body)
	if not model then
		return nil
	end
	local rig = Rig.new(model, nil)
	pcall(function()
		model:ScaleTo(D.Scale)
	end)
	local hum = rig.hum :: Humanoid?
	if not hum then
		model:Destroy()
		return nil
	end
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 0
	for _, p in rig.parts do
		p.CollisionGroup = BODY_GROUP
		p.CastShadow = (not PHONE) and MissionCast.Shadow[p.Name] == true
		p.LocalTransparencyModifier = 1
	end
	local animator = Instance.new("Animator")
	animator.Parent = hum
	model.Name = "Ped"
	return {
		model = model,
		root = rig.root,
		parts = rig.parts,
		animator = animator,
		stand = standHeight(model),
		variant = variant,
		tracks = {},
		joints = PedGetUp.joints(model),
	}
end

local function toPool(body: Body)
	for _, tr in body.tracks do
		tr:Stop(0)
		tr:Destroy()
	end
	body.tracks = {}
	PedGetUp.rest(body.joints) -- (a spare comes out of the pool in the rest pose, whatever it was doing)
	setAlpha(body, 1)
	body.model.Parent = nil
	local list = pool[body.variant] or {}
	pool[body.variant] = list
	table.insert(list, body)
	table.insert(spares, body)
	if #spares > KEEP then
		local old = table.remove(spares, 1) :: Body
		local l = pool[old.variant]
		table.remove(l, table.find(l, old) :: number)
		old.model:Destroy()
	end
end

local function fromPool(variant: number): Body?
	local list = pool[variant]
	local body = list and table.remove(list)
	if body then
		table.remove(spares, table.find(spares, body) :: number)
	end
	return body
end

-- a drawn ped gets a body of its look: a spare, else (once a build slot is free) a new one
local function giveBody(d: Drawn, body: Body)
	d.body = body
	d.vis = 0
	d.y = nil
	d.wrote = nil
	d.mode, d.clip = nil, nil
	body.model.Parent = bodiesFolder()
end

local function startBuild(variant: number)
	building += 1
	inflight[variant] = (inflight[variant] or 0) + 1
	task.spawn(function()
		local ok, body = pcall(makeBody, variant)
		building -= 1
		inflight[variant] -= 1
		if not ok or not body then
			if not ok then
				warn("[PedController] build:", body)
			end
			return
		end
		stats.builds += 1
		-- the ped that asked may be gone: the first drawn one of this look still without a body takes it
		for _, d in drawn do
			if not d.body and not d.removing and variantOf(d.ped) == variant then
				giveBody(d, body :: Body)
				return
			end
		end
		toPool(body :: Body)
	end)
end

local function requestBodies()
	for _, d in drawn do
		if not d.body and not d.removing then
			local v = variantOf(d.ped)
			local spare = fromPool(v)
			if spare then
				giveBody(d, spare)
			end
		end
	end
	table.clear(wanted)
	for _, d in drawn do
		if not d.body and not d.removing then
			local v = variantOf(d.ped)
			wanted[v] = (wanted[v] or 0) + 1
		end
	end
	for v, n in wanted do
		while n > (inflight[v] or 0) and building < D.BuildsAtOnce do
			startBuild(v)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Animation
---------------------------------------------------------------------------------------------------------------------

local function setClip(d: Drawn, body: Body, mode: string)
	d.mode = mode
	local clip, speed = clipFor(d.ped, mode)
	if mode == "back" and d.back then
		clip, speed = "Run", d.back.speed / (A.RunAt * D.Scale) -- (running back to its route: step)
	end
	local tr = body.tracks[clip]
	if d.clip ~= clip then
		if d.clip and body.tracks[d.clip] then
			body.tracks[d.clip]:Stop(CLIP_BLEND)
		end
		if not tr then
			local ok, t = pcall(function()
				return body.animator:LoadAnimation(anims[clip])
			end)
			if not ok then
				return
			end
			tr = t
			tr.Priority = if clip == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			tr.Looped = true
			body.tracks[clip] = tr
		end
		d.clip = clip
		tr:Play(CLIP_BLEND, 1, speed)
		if tr.Length > 0 then
			tr.TimePosition = (d.ped.look % 997) / 997 * tr.Length -- (not everyone in step)
		end
	elseif tr then
		tr:AdjustSpeed(speed)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Ground
---------------------------------------------------------------------------------------------------------------------

-- the map only (TrafficController's ground filter: traffic, cars, effects, characters and the camera left out)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local groundFilterAt = -math.huge
local function groundY(pos: Vector3): number?
	if PedController.debugGround then
		return PedController.debugGround(pos) -- (tests: the stand-in people have no map under them)
	end
	if os.clock() - groundFilterAt > 2 then
		groundFilterAt = os.clock()
		local list: { Instance } = {}
		for _, name in { "LocalTraffic", "Cars", "LocalEffects", "ChaseFx", "LocalPeds" } do
			local f = workspace:FindFirstChild(name)
			if f then
				table.insert(list, f)
			end
		end
		for _, pl in Players:GetPlayers() do
			if pl.Character then
				table.insert(list, pl.Character)
			end
		end
		if workspace.CurrentCamera then
			table.insert(list, workspace.CurrentCamera)
		end
		groundParams.FilterDescendantsInstances = list
	end
	local res = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), groundParams)
	return if res then res.Position.Y else nil
end

---------------------------------------------------------------------------------------------------------------------
-- Picking
---------------------------------------------------------------------------------------------------------------------

local function release(d: Drawn)
	if d.body then
		d.removing = true
	else
		drawn[d.ped.id] = nil
	end
end

local function isAway(): boolean
	local mode = player:GetAttribute("ClientMode")
	return (type(mode) == "string" and D.Away[mode] == true) or Traffic.raceOff(player) or player:GetAttribute("AdminCine") ~= nil
end

local function pick(now: number, t: number, camPos: Vector3)
	-- a new traffic plan (or the first): the people again, from it
	local tp = TCm and TCm.plan()
	if tp and tp ~= trafficPlan and not planning then
		planning = true
		task.spawn(function()
			local ok, p = pcall(Peds.build, RoadNetwork, tp)
			planning = false
			if not ok then
				warn("[PedController] Peds.build:", p)
				return
			end
			for _, d in drawn do
				release(d) -- (their ped tables are the old plan's)
			end
			trafficPlan, plan = tp, p
		end)
	end
	-- PEDS EVERYWHERE 2026-11-24: the other cities' people, one city at a time, nearest to the camera first, in
	-- Walks.ClientSlice per frame (never felt); a phone keeps the Walks.PhoneKeep nearest and lets the farthest go first
	-- (the same people whenever, and however often, they are built)
	-- (a phone ranks them from where the camera will be in Walks.LookAhead s; a jump of the camera is not a speed)
	local ahead = camPos
	if lastCam and now > lastCamAt then
		local vel = (camPos - lastCam) / (now - lastCamAt)
		if PHONE and vel.Magnitude < 1000 then
			ahead = camPos + Vector3.new(vel.X, 0, vel.Z) * PedConfig.Walks.LookAhead
		end
	end
	lastCam, lastCamAt = camPos, now
	if plan and not planning then
		local keep = if PHONE then PedConfig.Walks.PhoneKeep else nil
		local far = if keep and Peds.pending(plan, ahead, keep) then Peds.surplus(plan, ahead, keep, camPos) else nil
		local busy = false
		if far then
			-- (its people drawn or lying thrown are let go first; it is dropped once none is left, a pick or two later)
			for id, d in drawn do
				if id // 1000 == far.id then
					busy = true
					if not d.removing then
						release(d)
					end
				end
			end
			for _, r in thrown do
				if r.ped.id // 1000 == far.id then
					busy = true
				end
			end
			if not busy then
				Peds.drop(plan, far)
			end
		elseif keep then
			-- (full, and nothing it may let go: no other city is built until one may be)
			local cities = 0
			for _, g in plan.groups do
				if g.row then
					cities += 1
				end
			end
			busy = cities >= keep
		end
		if not busy and Peds.pending(plan, ahead, keep) then
			planning = true
			local p, tpOf, at = plan, trafficPlan, ahead
			task.spawn(function()
				local ok, err = pcall(Peds.grow, p, RoadNetwork, tpOf, at, keep, PedConfig.Walks.ClientSlice)
				planning = false
				if not ok then
					warn("[PedController] Peds.grow:", err)
				end
			end)
		end
	end
	away = isAway()
	local want: { [number]: any } = {}
	if plan and not away then
		local list = {}
		-- (PEDS EVERYWHERE 2026-11-24: a city's new lap schedules capped at Walks.PickLaps a pick; the rest next pick)
		for _, ped in Peds.near(plan, camPos, OUT, t, PedConfig.Walks.PickLaps) do
			if (hidden[ped.id] or 0) <= now then
				local pos = Peds.at(plan, ped, t)
				table.insert(list, { ped = ped, dist = (pos - camPos).Magnitude })
			end
		end
		want = choose(list, function(id)
			local d = drawn[id]
			return d ~= nil and not d.removing
		end, SHOWN, IN, OUT)
	end
	for id, d in drawn do
		if not want[id] and not d.removing then
			release(d)
		end
	end
	for id, ped in want do
		local d = drawn[id]
		if d then
			d.removing = false -- (fading out and wanted again: back in)
		else
			drawn[id] = { ped = ped, body = nil, vis = 0, removing = false, jumping = false, dir = Vector3.zAxis, yTarget = 0, rayAt = 0 }
		end
	end
	for id, at in hidden do
		if at <= now then
			hidden[id] = nil
		end
	end
	requestBodies()
end

---------------------------------------------------------------------------------------------------------------------
-- Hits
---------------------------------------------------------------------------------------------------------------------

type Mover = { cf: CFrame, hx: number, hz: number, vel: Vector3, mine: boolean, car: Model? }
local movers: { Mover } = {}
local nMovers = 0

local function addMover(cf: CFrame, hx: number, hz: number, vel: Vector3, mine: boolean, car: Model?)
	if vel.X * vel.X + vel.Z * vel.Z < H.MinSpeed * H.MinSpeed then
		return
	end
	nMovers += 1
	local m = movers[nMovers]
	if not m then
		m = {} :: any
		movers[nMovers] = m
	end
	m.cf, m.hx, m.hz, m.vel, m.mine, m.car = cf, hx, hz, vel, mine, car
end

-- my car hits only while I drive it, and not with RaceGhost or in an over-flip (TrafficController.checkContacts' exceptions)
local function myCarHits(car: Model): boolean
	if player:GetAttribute("ClientMode") ~= "Driving" or car:GetAttribute("RaceGhost") == true then
		return false
	end
	local sim = DCm and DCm.sim and DCm.sim()
	local fl = sim and sim.arcade and sim.arcade.flipping
	return not (fl and fl.over)
end

-- this frame's cars moving Hit.MinSpeed+: workspace.Cars (mine, other players', the cops this client shows) and wrecks
local function gatherMovers()
	nMovers = 0
	local myName = "Roadster_" .. player.UserId
	for _, m in cars do
		local pp = m.PrimaryPart
		if not pp then
			continue
		end
		if m.Name == myName then
			if myCarHits(m) then
				addMover(pp.CFrame, CAR_HALF.X, CAR_HALF.Y, pp.AssemblyLinearVelocity, true, m)
			end
		elseif m:GetAttribute("Police") ~= true or CopView.shows(m) then
			addMover(pp.CFrame, CAR_HALF.X, CAR_HALF.Y, pp.AssemblyLinearVelocity, false, m)
		end
	end
	if TCm then
		local _, knocked = TCm.debugActive()
		for _, k in knocked do
			local proxy = k.proxy
			if proxy and proxy.Parent and not k.rest then
				addMover(proxy.CFrame, proxy.Size.X / 2, proxy.Size.Z / 2, proxy.AssemblyLinearVelocity, false, nil)
			end
		end
	end
end

-- a thrown body is a jointed, anchored rig again, where it lies
local function settle(body: Body)
	Ragdoll.unrig(body.model)
	for _, p in body.parts do
		p.CustomPhysicalProperties = nil :: any
		p.AssemblyLinearVelocity = Vector3.zero
		p.AssemblyAngularVelocity = Vector3.zero
	end
	body.root.Anchored = true
end

-- "down" -> "rise": it gets up where it lies (PedGetUp), ending turned to where its route has it now. With no ground under
-- it, the people rebuilt since the throw, or nobody being drawn (a menu, a film), it fades instead, lying as it fell.
local function rise(r: Thrown, now: number, t: number)
	local body = r.body
	-- its pose as it lies, held before its joints come back (they would snap to the last clip's pose)
	local pose = PedGetUp.capture(body.joints)
	PedGetUp.hold(body.joints, pose)
	settle(body)
	local p = body.root.Position
	local gy = if plan ~= nil and r.plan == plan and not away then groundY(p) else nil
	r.t0 = now
	if not body.rig then
		body.rig = PedGetUp.rig(body.model, body.joints)
	end
	if not gy or not (body.rig :: any).ok then
		r.phase = "fade"
		return
	end
	local target = Peds.at(plan, r.ped, t)
	local to = Vector3.new(target.X - p.X, 0, target.Z - p.Z)
	if to.Magnitude > 0.5 then
		r.dir = to.Unit
	end
	r.phase = "rise"
	r.ground = gy
	r.to = CFrame.lookAlong(Vector3.new(p.X, gy + body.stand, p.Z), r.dir)
	r.getup = PedGetUp.start(body.rig, body.root.CFrame, pose, gy, r.to :: CFrame)
	r.d = { ped = r.ped, body = body, vis = 1, removing = false, jumping = false, dir = r.dir, yTarget = gy, rayAt = 0 }
end

-- "rise" done: in the rest pose at r.to, a drawn ped again, running back to its route from here
local function stand(r: Thrown, now: number)
	local d = r.d :: Drawn
	local id = r.ped.id
	PedGetUp.rest(r.body.joints)
	r.body.root.CFrame = r.to :: CFrame
	hidden[id] = nil
	if drawn[id] or plan ~= r.plan then
		toPool(r.body)
		return
	end
	local p = (r.to :: CFrame).Position
	d.pos = Vector3.new(p.X, r.ground :: number, p.Z)
	d.y = r.ground
	d.wrote = r.to
	d.back = { pos = d.pos :: Vector3, speed = math.max(H.Back.MinSpeed, r.ped.speed * H.Back.Pace), giveUp = now + H.Back.Max }
	drawn[id] = d
end

local function throw(d: Drawn, m: Mover, side: number, now: number, t: number)
	local body = d.body :: Body
	local ped = d.ped
	drawn[ped.id] = nil
	-- (from where it is now: a body off screen wasn't moved)
	local pos = d.pos :: Vector3
	body.root.CFrame = CFrame.lookAlong(Vector3.new(pos.X, (d.y :: number) + body.stand, pos.Z), d.dir)
	hidden[ped.id] = math.huge -- (until its body has got up or gone: thrownPass)
	stats.hits += 1
	for _, tr in body.tracks do
		tr:Stop(0)
	end
	d.clip, d.mode = nil, nil
	-- Hit.Ragdolls lying at most: the oldest gets up now
	local live, oldest = 0, nil
	for _, r in thrown do
		if r.phase == "down" then
			live += 1
			if not oldest or r.at < oldest.at then
				oldest = r
			end
		end
	end
	if oldest and live >= H.Ragdolls then
		oldest.at = -math.huge
	end
	setAlpha(body, 0)
	Ragdoll.rig(body.model)
	local light = PhysicalProperties.new(DENSITY, 0.6, 0.1)
	body.root.Anchored = false
	local launch = launchOf(m.cf, m.vel, side)
	local fwd = if launch.Magnitude > 1 then Vector3.new(launch.X, 0, launch.Z) else m.cf.LookVector
	local r = Random.new()
	local axis = fwd:Cross(Vector3.yAxis) + Vector3.new(r:NextNumber() - 0.5, r:NextNumber() - 0.5, r:NextNumber() - 0.5) * 0.6
	axis = if axis.Magnitude > 0.1 then axis.Unit else Vector3.xAxis
	for _, p in body.parts do
		p.CustomPhysicalProperties = light
		p.AssemblyLinearVelocity = launch
		p.AssemblyAngularVelocity = axis * H.Spin
	end
	table.insert(thrown, { body = body, ped = ped, plan = plan, phase = "down", at = now, dir = d.dir, t0 = now })
	local at = body.root.Position
	local speed = Vector3.new(m.vel.X, 0, m.vel.Z).Magnitude
	if m.mine then
		-- my car: the game's own run-someone-over reaction (speed loss, hop, crash set + thump, camera kick), and the
		-- police hear of it (WantedService), once per throw
		if PHC and PHC.carReact then
			pcall(PHC.carReact, m.car, speed, at)
		end
		Net.send("NpcHit", "ped", ped.id, t)
		stats.reports += 1
	elseif PHC and PHC.bodyHit then
		pcall(PHC.bodyHit, at, speed, PH.HitVolume)
	end
end

local function hitPass(now: number, t: number)
	gatherMovers()
	if nMovers == 0 then
		return
	end
	for _, d in drawn do
		local body = d.body
		if not body or d.removing or d.jumping or d.vis <= 0 or not d.pos or not d.y then
			continue
		end
		local p = Vector3.new((d.pos :: Vector3).X, (d.y :: number) + body.stand, (d.pos :: Vector3).Z)
		for i = 1, nMovers do
			local m = movers[i]
			local hit, side = hitTest(m.cf, m.hx, m.hz, m.vel, p)
			if hit then
				throw(d, m, side, now, t)
				break
			end
		end
	end
end

local function thrownPass(now: number, t: number)
	local U = H.Down
	for i = #thrown, 1, -1 do
		local r = thrown[i]
		local body = r.body
		local root = body.root
		if not body.model.Parent or root.Position.Y < workspace.FallenPartsDestroyHeight + 50 then
			table.remove(thrown, i) -- fell out of the world
			body.model:Destroy()
			hidden[r.ped.id] = nil
		elseif r.phase == "down" then
			-- up once it has come to rest, Down.Max s after the hit at the latest
			if root.AssemblyLinearVelocity.Magnitude > U.Still then
				r.restAt = nil
			elseif not r.restAt then
				r.restAt = now
			end
			local age = now - r.at
			if age >= U.Max or (age >= U.Min and r.restAt ~= nil and now - r.restAt >= U.Rest) then
				rise(r, now, t)
			end
		elseif r.phase == "rise" then
			local g = r.getup :: any
			local s = now - r.t0
			if s >= g.time then
				table.remove(thrown, i)
				stand(r, now)
			else
				PedGetUp.apply(g, s, root, body.joints)
			end
		else
			local a = (now - r.t0) / H.FadeOut
			if a >= 1 then
				table.remove(thrown, i)
				hidden[r.ped.id] = nil
				toPool(body)
			else
				setAlpha(body, a)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------------------------------------------------

local partsBuf: { BasePart } = {}
local cfBuf: { CFrame } = {}

local function step(dt: number, now: number, t: number, view: ViewCull.View?, camPos: Vector3)
	if now >= pickAt then
		pickAt = now + PICK_EVERY
		pick(now, t, camPos)
	end
	local n = 0
	for id, d in drawn do
		local body = d.body
		if not body then
			continue
		end
		local pos, dir, mode = Peds.at(plan, d.ped, t)
		local routeY = pos.Y
		local back = d.back
		if back then
			-- got up after a hit: it runs from where it stood up to where its route has it by now
			local to = Vector3.new(pos.X - back.pos.X, 0, pos.Z - back.pos.Z)
			local dist = to.Magnitude
			if dist <= math.max(back.speed * dt, H.Back.Near) then
				d.back = nil
				d.pos = pos -- caught up: on its route from here
			elseif now >= back.giveUp then
				d.back = nil -- too far behind: the jump rule below fades it out here and in on its route
			else
				back.pos += to / dist * (back.speed * dt)
				pos, dir, mode = Vector3.new(back.pos.X, d.y or pos.Y, back.pos.Z), to / dist, "back"
				d.pos = pos -- (never a jump)
			end
		end
		if d.pos and (pos - d.pos :: Vector3).Magnitude > JUMP and d.vis > 0 then
			d.jumping = true
		end
		d.pos, d.dir = pos, dir
		-- fades: coming, going, or out-and-back over a jump
		local goal = if d.removing or d.jumping then 0 else 1
		if d.vis ~= goal then
			d.vis = math.clamp(d.vis + (if goal > d.vis then dt else -dt) / D.Fade, 0, 1)
			setAlpha(body, 1 - d.vis)
			if d.vis <= 0 then
				if d.removing then
					drawn[id] = nil
					toPool(body)
					continue
				end
				d.jumping = false
				d.y = nil
			end
		end
		if d.jumping then
			continue -- (held where it was until it is unseen)
		end
		if now >= d.rayAt or not d.y then
			d.rayAt = now + D.GroundEvery
			local gy
			if d.back and math.abs(routeY - pos.Y) > 1 then
				-- (2026-11-21) running back from off its route at another height (it got up on a roof or a car, in a
				-- dip): the floor from the higher of its own height and its route's, else from the lower, so it steps off
				-- an edge and climbs out of a dip instead of running on in the air or inside a kerb (a ray from its own
				-- height alone finds nothing past a roof's edge, or starts inside a kerb over 4 higher)
				local hi, lo = math.max(routeY, pos.Y), math.min(routeY, pos.Y)
				gy = groundY(Vector3.new(pos.X, hi, pos.Z)) or groundY(Vector3.new(pos.X, lo, pos.Z))
			else
				gy = groundY(pos)
			end
			d.yTarget = gy or pos.Y
			if not d.y then
				d.y = d.yTarget
			end
		end
		local y = d.y :: number
		if y ~= d.yTarget then
			y += (d.yTarget - y) * (1 - math.exp(-dt / GROUND_EASE))
			if math.abs(d.yTarget - y) < 0.01 then
				y = d.yTarget
			end
			d.y = y
		end
		if mode ~= d.mode then
			setClip(d, body, mode)
		end
		-- (where it is, and where its parts were last put: a body held off screen never shows in the wrong place)
		if ViewCull.visible(view, pos, CULL_RADIUS) or (d.wrote and ViewCull.visible(view, (d.wrote :: CFrame).Position, CULL_RADIUS)) then
			local cf = CFrame.lookAlong(Vector3.new(pos.X, y + body.stand, pos.Z), dir)
			if cf ~= d.wrote then
				d.wrote = cf
				n += 1
				partsBuf[n] = body.root
				cfBuf[n] = cf
			end
		end
	end
	if n > 0 then
		for i = #partsBuf, n + 1, -1 do
			partsBuf[i] = nil
			cfBuf[i] = nil
		end
		workspace:BulkMoveTo(partsBuf, cfBuf, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if next(drawn) then
		hitPass(now, t)
	end
	thrownPass(now, t)
end

local function frame(dt: number)
	local t0 = os.clock()
	local cam = workspace.CurrentCamera
	step(dt, t0, workspace:GetServerTimeNow(), ViewCull.frame(), if cam then cam.CFrame.Position else Vector3.zero)
	stats.ms += (os.clock() - t0) * 1000
	stats.frames += 1
end

---------------------------------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------------------------------

-- counts (tests): drawn = with a body, waiting = picked, body not built yet; ms = average per frame since the last call
function PedController.state(): any
	local shown, waiting = 0, 0
	for _, d in drawn do
		if d.body then
			shown += 1
		else
			waiting += 1
		end
	end
	local ms = if stats.frames > 0 then stats.ms / stats.frames else 0
	stats.ms, stats.frames = 0, 0
	return {
		drawn = shown,
		waiting = waiting,
		ragdolls = #thrown,
		spares = #spares,
		building = building,
		hits = stats.hits,
		reports = stats.reports,
		builds = stats.builds,
		ms = ms,
		away = away,
		planned = plan ~= nil,
	}
end

-- Studio: throw drawn ped `id` as if a car at 60 studs/s hit it from behind (no report: not my car)
function PedController.debugHit(id: number): boolean
	local d = drawn[id]
	if not d or not d.body or not d.pos or not d.y or not RunService:IsStudio() then
		return false
	end
	local root = (d.body :: Body).root
	local cf = root.CFrame * CFrame.new(0, 0, 4)
	throw(d, { cf = cf, hx = CAR_HALF.X, hz = CAR_HALF.Y, vel = root.CFrame.LookVector * 60, mine = false, car = nil }, 1, os.clock(), workspace:GetServerTimeNow())
	return true
end

-- the pure parts and the state, for tools\ped_draw_check.lua (it stands the controller up on fakes)
PedController.debug = {
	clipFor = clipFor,
	hitTest = hitTest,
	launchOf = launchOf,
	choose = choose,
	lookOf = lookOf,
	variantOf = variantOf,
	makeBody = makeBody,
	giveBody = giveBody,
	toPool = toPool,
	step = step,
	gatherMovers = gatherMovers,
	movers = function(): ({ Mover }, number)
		return movers, nMovers
	end,
	drawn = drawn,
	thrown = thrown,
	hidden = hidden,
	pool = pool,
	spares = spares,
	cars = cars,
	setPlan = function(p: any)
		plan = p
	end,
	setModules = function(tc: any, dc: any, phc: any)
		TCm, DCm, PHC = tc, dc, phc
	end,
	numbers = { PICK_EVERY = PICK_EVERY, GROUND_EASE = GROUND_EASE, LOOKS = LOOKS, KEEP = KEEP, DENSITY = DENSITY, JUMP = JUMP, SHOWN = SHOWN, IN = IN, OUT = OUT },
}
PedController.debugParent = nil :: Instance? -- (tests: where the bodies' folder goes instead of the workspace)
PedController.debugGround = nil :: ((Vector3) -> number?)? -- (tests: the floor height at a spot instead of a ray)

function PedController:Init() end

function PedController:Start()
	if not PedConfig.Enabled then
		return
	end
	local function lazy(name: string): any
		local m = script.Parent:FindFirstChild(name)
		if not m then
			return nil
		end
		local ok, r = pcall(require, m)
		return if ok then r else nil
	end
	TCm = lazy("TrafficController")
	DCm = lazy("DriveController")
	PHC = lazy("PedHitController")
	task.spawn(function()
		local carsF = workspace:WaitForChild("Cars")
		local function add(m: Instance)
			if m:IsA("Model") and not table.find(cars, m) then
				table.insert(cars, m)
			end
		end
		for _, m in carsF:GetChildren() do
			add(m)
		end
		carsF.ChildAdded:Connect(add)
		carsF.ChildRemoved:Connect(function(m)
			local i = table.find(cars, m :: Model)
			if i then
				table.remove(cars, i)
			end
		end)
	end)
	-- after the cameras (as TrafficController: ViewCull needs this frame's camera)
	RunService:BindToRenderStep("RoadsterPeds", Enum.RenderPriority.Last.Value - 2, function(dt)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[PedController]", err)
		end
	end)
end

return PedController
