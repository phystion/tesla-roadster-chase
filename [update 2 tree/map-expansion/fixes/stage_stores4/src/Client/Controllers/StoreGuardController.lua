--!strict
--[[
	StoreGuardController: a shop's guard, drawn on this client (STORES 2, 2026-11-23, contract S1). User (2026-11-23):
	"theres a security guard walking around with a light in hand, if he sees you with a stolen item he chases you, picks
	you up like a police man and then makes you return the items". The guard is DATA on the server
	(Services/StoreGuardService); every number and all the geometry are Shared/StoreGuard's; this file only draws.

	ONE GUARD AT A TIME: the nearest place of Shared/BankHeist.Places that names a `shop`, within DRAW studs of the camera
	(looked at every PICK s); built when the camera first comes that near, destroyed whole when another takes over.
	  * HIS BODY: a dressed R15 person built by code as the game's pedestrians are (Shared/AdminAbuse/CineRig.fromLook on
	    Shared/IntroCast's Robloxian 2.0 body, x StoreGuard.Rules.Scale; StoreGuard.Look: the "Man Face" head, "Pal Hair"
	    and the officers' cap, all items the game already loads; a light blue short-sleeved shirt and dark trousers by
	    body colours): rigid joints, an anchored root, nothing simulated, colliding with nothing. Roblox's stock walk /
	    run / idle clips on an Animator, as the pedestrians (Shared/PedConfig.Anims), at his real pace.
	  * WHERE HE IS: on his round, StoreGuard.pose(shop, server time - GuardT0): a pure function of the clock, nothing
	    received. Off it (GuardMode set on the shop's frame part), the part's GuardAt reports (u, d, server time), drawn
	    StoreGuard.Rules.Behind s behind them, straight between two reports. Both eased, so a change of mode never jumps.
	  * HIS TORCH: a clone of the vetted prop ReplicatedStorage.RoadsterAssets.StoreProps.Flashlight2 (the builder's mode
	    "assets" puts it there; none on this client: no torch model, the light is the same) welded in his right hand, the
	    arm held out (shoulder and elbow written after the Animator, as Controllers/ArrestPoseController does), swinging
	    with the torch's heading.
	  * HIS LIGHT IS WHAT HE SEES (STORES 3 2026-11-24; the user: "the light looks very strange should be one solid light
	    part"): ONE flat part on the floor, StoreGuard.newPatch: a MeshPart whose mesh is his sight's outline
	    (StoreGuard.patch: his feet + Rules.FanRays + 1 rim points, each cut by the same tall blocks and walls the server
	    tests with), one colour (LIGHT), one transparency, SmoothPlastic; if no mesh can be made on this client (STORES 3
	    2026-11-24 ROUND 2), the SAME polygon as a fan of WedgeParts (one pool, one Folder). Shown exactly when the 14 beams were
	    (patrol, alert, charge, stop, back (STORES 4 2026-11-24: charge and stop were chase); off with someone in his arms and beyond DRAW); destroyed with StoreGuardFx. Plus ONE
	    SpotLight in his hand, never longer than StoreGuard.lightRange (it reaches no wall: a light without shadows would
	    shine through it). No Neon, no other light.
	  * STORES 4 2026-11-24 (contract S3; the user: "make him run straight ..." and "make the flashlight like indication
	    come out of his flashlight not the ground"): THE CHARGE ("charge", then "stop" at its end) is drawn from the frame
	    part's GuardRun (the line's start and start time), GuardH (its heading) and GuardLen alone: his place is
	    StoreGuard.chargeAt(start, heading, min(GuardLen, Run x the time since the start, Behind s late)): straight and
	    smooth, not eased (an eased runner trails his line); the server tests the catch on that same line. THE LIT
	    SHAPE'S APEX IS THE TORCH'S LENS (the torch part's -Z end wherever his animation has it; no torch model: his right
	    hand; no body part at all: StoreGuard.torchRest): patch:set(..., lens), its rim still his sight on the floor.
	  * "!" over his head while GuardMode is "alert" or "charge" (STORES 4 2026-11-24; was "chase") (a studs-sized board); if
	    it is me he has seen, the game's own UI whistle ("error", higher), once.
	  * THE CATCH: the player whose UserId is GuardWho while GuardMode is "grab" / "carry" / "down" is laid over his left
	    shoulder: the server holds their root still (anchored); this client moves that root each frame (eased up in the
	    grab) and lets their arms and legs hang (joint Transforms after the Animator). When he sets them down the server
	    places the root on the sidewalk and lets go.
	Nothing here steers the camera (it follows the player's own body, as always).
	THE FIRST LOOK IN STUDIO SHOULD CHECK (they are guesses a play test settles; each is one constant): the lit patch's
	look (StoreGuard.Rules.PatchAlpha, LIGHT; tools/s2_light_preview.lua shows it in edit mode), TORCH_GRIP (the torch
	points forward out of his fist), ARM (the torch arm's angles), SHOULDER / HANG (how a carried body lies).
	API (tests): StoreGuardController.debug() -> { place, built, mode, u, d, heading, light, beams, carrying, patch }:
	STORES 3 2026-11-24: `beams` is now the lit patch's rim points drawn (FanRays + 1, the mesh or (ROUND 2) the
	fallback's fan, 0 when off); `patch` = "pending" | "mesh" | "wedge"; `patchAt` = { u, d, heading } the drawn shape is for.
	STORES 4 2026-11-24: `lens` = the torch's lens read this frame (world), `apex` = { x, y, z } the apex as drawn in the
	patch's frame, `apexLens` = the lens that apex was made from.
	WHOSE: the guard with a light and the pick-up are the user's; how he looks and every number here are the S1 agent's.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BankHeist = require(Shared:WaitForChild("BankHeist"))
local StoreShops = require(Shared:WaitForChild("StoreShops"))
local StoreGuard = require(Shared:WaitForChild("StoreGuard"))
local PedConfig = require(Shared:WaitForChild("PedConfig"))
local IntroCast = require(Shared:WaitForChild("IntroCast"))
local Rig = require(Shared:WaitForChild("AdminAbuse"):WaitForChild("CineRig"))

local player = Players.LocalPlayer
local StoreGuardController = {}

local R = StoreGuard.Rules
local LOOK = StoreGuard.Look
local A = PedConfig.Anims
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local DRAW = 140 -- studs from a shop's frame inside which this client draws its guard
local PICK = 0.5
local SWAP = 20
local BODY_GROUP = "HeistNpcBody" -- MissionService's collision group that collides with nothing (the pedestrians')
local CLIP_BLEND = 0.25
local EASE = 14 -- 1/s: how fast the drawn guard closes on where he should be
local LIGHT = Color3.fromRGB(255, 240, 200) -- (the torch's warm white: the SpotLight and the lit patch; STORES 3 2026-11-24: FLOOR is StoreGuard.Rules.PatchLift now)
-- GUESSES FOR THE FIRST LOOK (the header): the torch in his fist (its long side is its Z: laid along the forearm), the
-- torch arm (degrees: shoulder forward, elbow), the arm that holds a carried body, where that body lies in his frame
-- (studs at x1: left of him, up, back) and how it hangs (degrees: waist, hips, shoulders)
local TORCH_GRIP = CFrame.new(0, -0.2, -0.45) * CFrame.Angles(math.rad(-90), 0, 0)
local ARM = { shoulder = 72, elbow = 18 }
local HOLD_ARM = { shoulder = 165, out = 20, elbow = 35 }
local SHOULDER = Vector3.new(-0.85, 1.75, 0.15)
local HANG = { waist = 30, hip = 35, arm = 85 }

type Sample = { t: number, u: number, d: number }

local cur: any = nil
local shop: any = nil
local part: BasePart? = nil -- the shop's frame part (its attributes)
local origin: CFrame? = nil
local lastPick = -math.huge
local folder: Folder? = nil
local rig: any = nil
local animator: Animator? = nil
local tracks: { [string]: AnimationTrack } = {}
local clip: string? = nil
local stand = 4.2
local building = false
local torchPart: BasePart? = nil
local handPart: BasePart? = nil -- STORES 4 2026-11-24: his right hand (the lens when there is no torch model)
local lightAt: Attachment? = nil
local light: SpotLight? = nil
local patch: any = nil -- STORES 3 2026-11-24: the lit patch (StoreGuard.newPatch)
local bang: BillboardGui? = nil
local conn: RBXScriptConnection? = nil
local samples: { Sample } = {}
local drawnU: number?, drawnD: number?, drawnH: number? = nil, nil, nil
local torchH = 0
local lastMode: string? = nil
local grabAt: number? = nil
local grabFrom: CFrame? = nil
local shownAll = false
local state = { mode = "patrol", light = 0, beams = 0, carrying = false, lens = nil :: Vector3? } -- (lens: STORES 4 2026-11-24)
local warnedAt = 0
local anims: { [string]: Animation } = {}

local function lazy(parent: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(parent)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok then mod else nil
end

local function wrap(a: number): number
	return (a + 180) % 360 - 180
end

-- the root's centre over the soles, down the right leg's joints (PedController's standHeight: exact before anything is solved)
local function standHeight(model: Model): number
	local cf = CFrame.identity
	for _, name in { "Root", "RightHip", "RightKnee", "RightAnkle" } do
		local j = model:FindFirstChild(name, true)
		if not j or not j:IsA("Motor6D") then
			return 3.2 * R.Scale
		end
		cf = cf * j.C0 * j.C1:Inverse()
	end
	local foot = model:FindFirstChild("RightFoot") :: BasePart?
	return -(cf.Y - (if foot then foot.Size.Y / 2 else 0.25))
end

local function partOf(place: any): BasePart?
	local at: Instance? = place.root or workspace
	for _, name in place.path do
		at = if at then at:FindFirstChild(name) else nil
	end
	return if at and at:IsA("BasePart") then at else nil
end

local function clear()
	if conn then
		conn:Disconnect()
	end
	conn = nil
	if patch then
		patch:destroy() -- STORES 3 2026-11-24 (its parts, and its EditableMesh's memory)
	end
	patch = nil
	if folder then
		folder:Destroy()
	end
	folder = nil
	cur, shop, part, origin = nil, nil, nil, nil
	rig, animator, clip = nil, nil, nil
	table.clear(tracks)
	torchPart, lightAt, light, bang = nil, nil, nil, nil
	handPart = nil -- STORES 4 2026-11-24
	table.clear(samples)
	drawnU, drawnD, drawnH = nil, nil, nil
	lastMode, grabAt, grabFrom = nil, nil, nil
	shownAll = false
	state.mode, state.light, state.beams, state.carrying = "patrol", 0, 0, false
	state.lens = nil -- STORES 4 2026-11-24
end

-- a report: where he is at a server time (u, d, t % 4096)
local function onReport()
	local p = part
	local v = p and p:GetAttribute("GuardAt")
	if typeof(v) == "Vector3" then
		local s: Sample = { t = (v :: Vector3).Z, u = (v :: Vector3).X, d = (v :: Vector3).Y }
		samples[#samples + 1] = s
		if #samples > 6 then
			table.remove(samples, 1)
		end
	end
end

-- where the reports put him at server time `now` - Behind: straight between the two reports round that moment
local function reported(now: number): (number?, number?)
	local n = #samples
	if n == 0 then
		return nil, nil
	end
	local want = (now - R.Behind) % 4096
	local function ahead(t: number): number -- how far `t` is after `want`, the clock's wrap taken out
		return (t - want + 2048) % 4096 - 2048
	end
	for i = n, 2, -1 do
		local b, a = samples[i], samples[i - 1]
		local db, da = ahead(b.t), ahead(a.t)
		if da <= 0 and db >= 0 and db - da > 1e-4 then
			local k = -da / (db - da)
			return a.u + (b.u - a.u) * k, a.d + (b.d - a.d) * k
		end
	end
	local last = samples[n]
	return last.u, last.d
end

local function setClip(name: string, speed: number)
	local an = animator
	if not an then
		return
	end
	local tr = tracks[name]
	if clip ~= name then
		local old = clip and tracks[clip]
		if old then
			old:Stop(CLIP_BLEND)
		end
		if not tr then
			local anim = anims[name]
			if not anim then
				anim = Instance.new("Animation")
				anim.AnimationId = (A :: any)[name]
				anims[name] = anim
			end
			local ok, t = pcall(function()
				return an:LoadAnimation(anim)
			end)
			if not ok then
				return
			end
			tr = t
			tr.Priority = if name == "Idle" then Enum.AnimationPriority.Idle else Enum.AnimationPriority.Movement
			tr.Looped = true
			tracks[name] = tr
		end
		clip = name
		tr:Play(CLIP_BLEND, 1, speed)
	elseif tr then
		tr:AdjustSpeed(speed)
	end
end

-- everything drawn for `place`: the body is built in its own thread (the avatar service yields)
local function build(place: any, p: BasePart)
	local f = Instance.new("Folder")
	f.Name = "StoreGuardFx"
	f.Parent = workspace
	folder = f
	cur, part, origin = place, p, p.CFrame
	shop = StoreShops.Shops[place.shop]
	table.clear(samples)
	conn = p:GetAttributeChangedSignal("GuardAt"):Connect(onReport)
	-- STORES 3 2026-11-24: the lit patch, ONE part (its mesh is made in a thread: nothing shows until it is there)
	patch = StoreGuard.newPatch(f, LIGHT)
	-- the hand's light rides on one unseen holder part
	local holder = Instance.new("Part")
	holder.Name = "Hand"
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = p.CFrame
	holder.Parent = f
	local la = Instance.new("Attachment")
	la.Name = "Torch"
	la.Parent = holder
	local sl = Instance.new("SpotLight")
	sl.Face = Enum.NormalId.Front
	sl.Angle = 2 * R.HalfAngle
	sl.Range = R.LightRange
	sl.Brightness = 1.4
	sl.Color = LIGHT
	sl.Shadows = false
	sl.Enabled = false
	sl.Parent = la
	lightAt, light = la, sl
	building = true
	task.spawn(function()
		local look = { head = LOOK.head, hair = LOOK.hair, hat = LOOK.hat, skin = LOOK.skin, suit = LOOK.suit, legs = LOOK.legs }
		local ok, model = pcall(Rig.fromLook, look, IntroCast.Config.Body)
		building = false
		if not ok or not model or folder ~= f then
			if ok and model then
				(model :: Model):Destroy()
			end
			return -- (no body could be made, or another shop took over meanwhile)
		end
		local r = Rig.new(model :: Model, nil)
		pcall(function()
			(model :: Model):ScaleTo(R.Scale)
		end)
		local hum = r.hum :: Humanoid?
		if not hum then
			(model :: Model):Destroy()
			return
		end
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.NameDisplayDistance = 0
		for _, bp in r.parts do
			bp.CollisionGroup = BODY_GROUP
			bp.CastShadow = false
			-- short sleeves: the forearms and hands are skin
			if bp.Name == "LeftLowerArm" or bp.Name == "RightLowerArm" or bp.Name == "LeftHand" or bp.Name == "RightHand" then
				bp.Color = LOOK.skin
			end
		end
		local an = Instance.new("Animator")
		an.Parent = hum;
		(model :: Model).Name = "Guard"
		stand = standHeight(model :: Model)
		-- the torch in his right hand
		local hand = (model :: Model):FindFirstChild("RightHand")
		if hand and hand:IsA("BasePart") then
			handPart = hand -- STORES 4 2026-11-24
		end
		local assets = ReplicatedStorage:FindFirstChild("RoadsterAssets")
		local props = assets and assets:FindFirstChild("StoreProps")
		local src = props and props:FindFirstChild(LOOK.torch)
		if hand and hand:IsA("BasePart") and src then
			local t = src:Clone()
			local main: BasePart? = if t:IsA("BasePart") then t else t:FindFirstChildWhichIsA("BasePart", true)
			if main then
				for _, d in t:GetDescendants() do
					if d:IsA("Light") or d:IsA("LuaSourceContainer") or d:IsA("Sound") then
						d:Destroy()
					elseif d:IsA("BasePart") and d ~= main then
						d:Destroy() -- (the torch is one mesh)
					end
				end
				main.Anchored = false
				r:adopt(main)
				main.CollisionGroup = BODY_GROUP
				main.Name = "Torch"
				local w = Instance.new("Weld")
				w.Part0, w.Part1 = hand, main
				w.C0 = TORCH_GRIP
				w.Parent = main
				main.Parent = model
				torchPart = main
			end
			if t ~= main then
				t:Destroy()
			end
		end
		-- "!" over his head: studs-sized
		local head = (model :: Model):FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local bb = Instance.new("BillboardGui")
			bb.Name = "Seen"
			bb.Size = UDim2.fromScale(2.4, 3)
			bb.StudsOffset = Vector3.new(0, 3.2, 0)
			bb.LightInfluence = 0
			bb.AlwaysOnTop = true
			bb.MaxDistance = DRAW
			bb.Enabled = false
			bb.Adornee = head
			local tx = Instance.new("TextLabel")
			tx.Size = UDim2.fromScale(1, 1)
			tx.BackgroundTransparency = 1
			tx.Font = Enum.Font.Michroma
			tx.TextScaled = true
			tx.Text = "!"
			tx.TextColor3 = Color3.fromRGB(224, 49, 59)
			local line = Instance.new("UIStroke")
			line.Color = Color3.fromRGB(96, 20, 26)
			line.Thickness = 3
			line.Parent = tx
			tx.Parent = bb
			bb.Parent = head
			bang = bb
		end
		(model :: Model).Parent = f
		rig, animator = r, an
	end)
end

local function isShop(p: any): boolean
	return p.shop ~= nil
end
local function pick(pos: Vector3)
	local place, _, dist = BankHeist.nearest(pos, DRAW, isShop)
	local c = cur
	if c then
		local mine = partOf(c)
		if mine and mine == part and mine.CFrame == origin then
			if not place or place == c then
				return
			end
			local d = (pos - mine.Position).Magnitude
			if d < DRAW and dist and dist > d - SWAP then
				return
			end
		end
		clear()
	end
	if place and not building then
		local p = partOf(place)
		if p then
			build(place, p)
		end
	end
end

local function showAll(on: boolean)
	if shownAll == on then
		return
	end
	shownAll = on
	if rig then
		rig:show(on)
	end
	if not on then
		if patch then
			patch:show(false) -- STORES 3 2026-11-24
		end
		if light and light.Enabled then
			light.Enabled = false
		end
		if bang and bang.Enabled then
			bang.Enabled = false
		end
	end
end

-- a frame in the shop's own frame: at (u, y, d), facing `heading` (0 = +u, 90 = +d)
local function frameAt(o: CFrame, u: number, y: number, d: number, heading: number): CFrame
	local a = math.rad(heading)
	local at = Vector3.new(u, y, -d)
	return o * CFrame.lookAt(at, at + Vector3.new(math.cos(a), 0, -math.sin(a)))
end

local function joint(model: Instance, name: string): any
	local j = model:FindFirstChild(name, true)
	return if j and (j:IsA("Motor6D") or j:IsA("AnimationConstraint")) then j else nil
end

local function step(dt: number)
	local clock = os.clock()
	local cam = workspace.CurrentCamera
	if cam and clock - lastPick >= PICK then
		lastPick = clock
		pick(cam.CFrame.Position)
	end
	local P, S, p, o = cur, shop, part, origin
	if not P or not S or not p or not o then
		return
	end
	local near = cam ~= nil and (cam.CFrame.Position - o.Position).Magnitude < DRAW
	if not near or not rig then
		showAll(false)
		return
	end
	showAll(true)
	local now = workspace:GetServerTimeNow()
	local mode = p:GetAttribute("GuardMode")
	local who = p:GetAttribute("GuardWho")
	local m: string = if type(mode) == "string" then mode else "patrol"
	state.mode = m
	if m == "patrol" and #samples > 0 then
		table.clear(samples) -- (the last chase's reports are no use to the next)
	end
	-- where he should be, and which way the torch points
	local tu, td, th, bodyH, walking
	local onLine = false -- STORES 4 2026-11-24: drawn on the charge's line (not eased)
	local run, len, runH = p:GetAttribute("GuardRun"), p:GetAttribute("GuardLen"), p:GetAttribute("GuardH")
	if m == "patrol" then
		local t0 = p:GetAttribute("GuardT0")
		local t = now - (if type(t0) == "number" then t0 else 0)
		tu, td, th, walking = StoreGuard.pose(S, t)
		local _, _, h0 = StoreGuard.pose0(S, t)
		bodyH = h0
	elseif (m == "charge" or m == "stop") and typeof(run) == "Vector3" and type(len) == "number" and type(runH) == "number" then
		-- STORES 4 2026-11-24: THE CHARGE, from its line alone (the start time's clock wrap taken out)
		local r = run :: Vector3
		local since = ((now - R.Behind) % 4096 - r.Z + 2048) % 4096 - 2048
		tu, td = StoreGuard.chargeAt(r.X, r.Y, runH :: number, math.clamp(R.Run * since, 0, len :: number))
		th = runH :: number
		bodyH = th
		walking = m == "charge" and since * R.Run < (len :: number)
		onLine = true
	else
		local ru, rd = reported(now)
		tu, td = ru or drawnU or 0, rd or drawnD or S.d0 + 2
		local h = p:GetAttribute("GuardH")
		th = if type(h) == "number" then h else (drawnH or 90)
		bodyH = th
		walking = m == "charge" or m == "carry" or m == "back" -- (STORES 4 2026-11-24: "charge" was "chase")
	end
	local k = 1 - math.exp(-dt * EASE)
	local du, dd, dh = drawnU, drawnD, drawnH
	if not du or not dd or not dh or math.abs(tu - du) + math.abs(td - dd) > 14 then
		du, dd, dh = tu, td, bodyH
		torchH = th
	elseif onLine then
		-- STORES 4 2026-11-24: on the charge's line exactly (it starts where he stood for the "!"); he turns to it eased
		du, dd = tu, td
		dh += wrap(bodyH - dh) * k
		torchH += wrap(th - torchH) * k
	else
		du += (tu - du) * k
		dd += (td - dd) * k
		dh += wrap(bodyH - dh) * k
		torchH += wrap(th - torchH) * k
	end
	drawnU, drawnD, drawnH = du, dd, dh
	local bodyCF = frameAt(o, du, stand, dd, dh)
	rig:place(bodyCF)
	-- his clip, at his real pace
	if m == "charge" and walking then -- (STORES 4 2026-11-24: "charge" was "chase")
		setClip("Run", R.Run / (A.RunAt * R.Scale))
	elseif m == "carry" then
		setClip("Run", R.Carry / (A.RunAt * R.Scale))
	elseif walking then
		setClip("Walk", R.Walk / (A.WalkAt * R.Scale))
	else
		setClip("Idle", 1)
	end
	-- "!" (and its sound if it is me)
	local alarmed = m == "alert" or m == "charge" -- (STORES 4 2026-11-24: "charge" was "chase")
	if bang and bang.Enabled ~= alarmed then
		bang.Enabled = alarmed
	end
	if m ~= lastMode then
		if m == "alert" and who == player.UserId then
			local S2 = lazy("UI", "UISounds")
			if S2 and S2.play then
				pcall(S2.play, "error", 1.5)
			end
		end
		if m == "grab" then
			grabAt, grabFrom = clock, nil
		end
		lastMode = m
	end
	-- the lit patch and the hand's light (on his round and while he looks at someone; off with a body in his arms)
	local lit = m == "patrol" or m == "alert" or m == "charge" or m == "stop" or m == "back" -- (STORES 4 2026-11-24: charge, stop)
	local litBeams = 0
	if lit then
		-- STORES 3 2026-11-24: the ONE lit patch, shaped to his sight (change-only writes inside); STORES 4 2026-11-24: its
		-- apex at the torch's lens, read off the torch part where his body's pose has it this frame
		if patch then
			local lens: Vector3
			local tp, hp = torchPart, handPart
			if tp and tp.Parent then
				lens = tp.CFrame * Vector3.new(0, 0, -tp.Size.Z / 2) -- (the lens end is the torch's -Z)
			elseif hp and hp.Parent then
				lens = hp.Position
			else
				lens = StoreGuard.torchRest(o, du, dd, torchH)
			end
			state.lens = lens
			patch:show(true)
			patch:set(o, S, du, dd, torchH, lens)
			litBeams = patch.rim
		end
		local l, la = light, lightAt
		if l and la then
			local range = math.floor(StoreGuard.lightRange(S, du, dd, torchH) * 2) / 2
			local at = frameAt(o, du, stand * 0.8, dd, torchH) * CFrame.Angles(math.rad(-18), 0, 0)
			la.WorldCFrame = at
			if range < 2 then
				if l.Enabled then
					l.Enabled = false
				end
			else
				if l.Range ~= range then
					l.Range = range
				end
				if not l.Enabled then
					l.Enabled = true
				end
			end
			state.light = range
		end
	else
		if patch then
			patch:show(false) -- STORES 3 2026-11-24
		end
		if light and light.Enabled then
			light.Enabled = false
		end
		state.light = 0
	end
	state.beams = litBeams
	-- THE CATCH: the player in his arms, over his left shoulder
	local carrying = (m == "grab" or m == "carry" or m == "down") and type(who) == "number"
	state.carrying = carrying
	if carrying then
		local victim = Players:GetPlayerByUserId(who :: number)
		local char = victim and victim.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if victim and root and root:IsA("BasePart") and root.Anchored and victim:GetAttribute("StoreCarried") ~= nil then
			-- face down across the shoulder: head behind him, legs in front
			local at = SHOULDER * R.Scale
			local over = bodyCF * CFrame.lookAt(at, at + Vector3.new(0, -1, 0), Vector3.new(0, 0, 1))
			local e = 1
			if m == "grab" then
				grabFrom = grabFrom or root.CFrame
				local kk = math.clamp((clock - (grabAt or clock)) / R.Grab, 0, 1)
				e = kk * kk * (3 - 2 * kk)
			end
			root.CFrame = if e < 1 and grabFrom then (grabFrom :: CFrame):Lerp(over, e) else over
		end
	end
end

-- after the Animator: the torch arm, the arm that holds a carried body, and that body's hanging limbs
local function pose()
	local r = rig
	if not r or not shownAll then
		return
	end
	local J = r.joints -- (CineRig's: every joint a Motor6D, by name)
	local m = state.mode
	local sweep = if drawnH then wrap(torchH - (drawnH :: number)) else 0
	local rs, re = J.RightShoulder, J.RightElbow
	if rs and re then
		if m == "grab" or m == "carry" or m == "down" then
			rs.Transform = CFrame.Angles(math.rad(20), 0, 0)
			re.Transform = CFrame.Angles(math.rad(25), 0, 0)
		else
			rs.Transform = CFrame.Angles(0, math.rad(-sweep), 0) * CFrame.Angles(math.rad(ARM.shoulder), 0, 0)
			re.Transform = CFrame.Angles(math.rad(ARM.elbow), 0, 0)
		end
	end
	if state.carrying then
		local ls, le = J.LeftShoulder, J.LeftElbow
		if ls and le then
			ls.Transform = CFrame.Angles(math.rad(HOLD_ARM.shoulder), 0, math.rad(HOLD_ARM.out))
			le.Transform = CFrame.Angles(math.rad(HOLD_ARM.elbow), 0, 0)
		end
		local p = part
		local who = p and p:GetAttribute("GuardWho")
		local victim = if type(who) == "number" then Players:GetPlayerByUserId(who) else nil
		local char = victim and victim.Character
		if char and victim and victim:GetAttribute("StoreCarried") ~= nil then
			local function set(name: string, cf: CFrame)
				local j = joint(char, name)
				if j then
					j.Transform = cf
				end
			end
			set("Waist", CFrame.Angles(math.rad(HANG.waist), 0, 0))
			set("RightHip", CFrame.Angles(math.rad(HANG.hip), 0, 0))
			set("LeftHip", CFrame.Angles(math.rad(HANG.hip), 0, 0))
			set("RightShoulder", CFrame.Angles(math.rad(HANG.arm), 0, 0))
			set("LeftShoulder", CFrame.Angles(math.rad(HANG.arm), 0, 0))
		end
	end
end

function StoreGuardController.debug(): any
	return { place = if cur then cur.id else nil, built = rig ~= nil, mode = state.mode, u = drawnU, d = drawnD, heading = drawnH, light = state.light, beams = state.beams, carrying = state.carrying, phone = PHONE, patch = if patch then patch.kind else nil, patchAt = if patch then table.clone(patch.at) else nil, -- (beams = the patch's rim points drawn; patch, patchAt: STORES 3 2026-11-24)
		lens = state.lens, apex = if patch then table.clone(patch.apex) else nil, apexLens = if patch then patch.lensAt else nil, torch = torchH } -- (STORES 4 2026-11-24: the lens read this frame; the apex as drawn, in the patch's frame, and the lens it was made from; the torch's heading)
end

function StoreGuardController:Init() end

function StoreGuardController:Start()
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok and os.clock() - warnedAt > 5 then
			warnedAt = os.clock()
			warn("[StoreGuardController]", err)
		end
	end)
	RunService.PreSimulation:Connect(function()
		pcall(pose)
	end)
end

return StoreGuardController
