--!strict
-- QuestRevealController (2026-11-14, user: "make it so that the platforms only show up when given that specific quest. So when
-- the quest is assined have a camera script to that location with the reveal of the jumps and platforms").
--
-- The quests' platforms (Workspace.Map.Missions: the models listed in Missions/Reveal.Groups) are the same parts for every
-- player, so each client hides them for itself: a hidden part is unseen (Transparency 1; its decals too) and touches nothing
-- here (CanCollide / CanQuery / CanTouch off: this client's own car and character, and its rays, go through). Its real values
-- are kept per part and put back exactly when it shows. Nothing is changed on the server.
--
--   * WHEN a group shows: Reveal.shown(group, the player's quest, the people who offer them one). Looked at 4 times a second
--     and at every MissionController.changed.
--   * A group that should go stays while the player is on or just over one of its solid parts (Timing.Near / NearUp): a
--     platform never vanishes from under their car. It goes once they are off it.
--   * A QUEST GIVEN (MissionController.changed "start") whose own group was hidden: THE REVEAL. Once the talk has let go of
--     the screen (LocalPlayer TalkActive; at most Timing.TalkWait), this takes it the way a talk and the free cam do
--     (TalkActive = true: no drive input, the car eases to a stop, the HUD rests; UI.modal), flies the camera in its own
--     RenderStep (Camera + 25, after CameraController, OnFootController and a talk) out to a view of the whole group, the pads
--     come in one after another in the order they are driven (each fading in while it drops Timing.Drop studs into place, with
--     a tick that rises in pitch), holds, flies back and gives the screen back. The camera is blended from and to whatever the
--     game's own camera shows that frame, so there is no cut. A timed quest's clock starts Reveal.Seconds later (Rules.deadline).
--   * Any other way a group shows or goes (someone up there has a quest for you; the quest is over): a Timing.Fade fade.
--   * Whatever goes wrong the screen is given back (Timing.Limit) and, after three errors, every platform is simply shown.
--
-- Tests: QuestRevealController.deps = { reveal, places, mission, ui, drive, carVisual, sounds } (stand-ins; then nothing is bound
-- and the test calls step / render itself), .debugPlayer, .debugCamera, .debugFolder (the Missions folder), .now (a clock).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local QuestRevealController = {}
local Q: any = QuestRevealController

local STEP = "QuestReveal"
local LOOK = 0.25 -- s between two looks at who sees what
local FAIL = 15 -- s with no MissionController: show everything
local WHERE: { [string]: { string } } = {
	ui = { "UI", "UIController" }, sounds = { "UI", "UISounds" }, mission = { "Controllers", "MissionController" },
	drive = { "Controllers", "DriveController" }, carVisual = { "Controllers", "CarVisualController" },
}
local SHARED = { reveal = "Reveal", places = "Places" }

local groups: { [string]: any } = {}
Q.groups = groups
local built = false
local reveal: any = nil
local dirty = true
local nextLook = 0
local bootAt = os.clock()
local errors = 0
local broken = false

local function clock(): number
	return if Q.now then Q.now() else os.clock()
end

local function me(): any
	return Q.debugPlayer or Players.LocalPlayer
end

local function camera(): any
	return Q.debugCamera or workspace.CurrentCamera
end

local function attr(name: string): any
	local p = me()
	return if p then p:GetAttribute(name) else nil
end

-- The modules it works with, required lazily (they may load after us); a miss is looked for again 2 s later.
local cache: { [string]: any } = {}
local missAt: { [string]: number } = {}
local function dep(name: string): any
	local d = Q.deps
	if d then
		return d[name]
	end
	if cache[name] ~= nil then
		return cache[name]
	end
	if missAt[name] and os.clock() - missAt[name] < 2 then
		return nil
	end
	local ok, mod = pcall(function(): any
		local m: Instance? = nil
		if SHARED[name] then
			local f = ReplicatedStorage:FindFirstChild("Shared")
			local ms = f and f:FindFirstChild("Missions")
			m = ms and ms:FindFirstChild(SHARED[name])
		else
			local w = WHERE[name]
			local folder = script.Parent.Parent:FindFirstChild(w[1])
			m = folder and folder:FindFirstChild(w[2])
		end
		return if m then require(m :: ModuleScript) else nil
	end)
	if ok and type(mod) == "table" then
		cache[name] = mod
		return mod
	end
	missAt[name] = os.clock()
	return nil
end

local function timing(): any
	local R = dep("reveal")
	return R and R.Timing
end

local function character(): (Humanoid?, BasePart?)
	local p = me()
	local ok, char = pcall(function(): any
		return p.Character
	end)
	if not ok or typeof(char) ~= "Instance" then
		return nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	return hum, if root and root:IsA("BasePart") then root else nil
end

-- Where the player's body is: the car driven, else the character.
local function body(): Vector3?
	if attr("ClientMode") == "Driving" then
		local D = dep("drive")
		local car = D and D.getCar and D.getCar()
		local ch = car and car.PrimaryPart
		if ch then
			return ch.Position
		end
	end
	local _, root = character()
	return if root then root.Position else nil
end

---------------------------------------------------------------------------------------------------------------------
-- One part: its real values, and how much of it shows (a: 0 = hidden .. 1 = as built; lift = studs above its place)
---------------------------------------------------------------------------------------------------------------------
local function apply(rec: any, a: number, lift: number)
	if rec.keep or (rec.a == a and rec.lift == lift) then
		return
	end
	local part: BasePart = rec.part
	local solid = a >= 1
	if solid ~= rec.solid then
		rec.solid = solid
		part.CanCollide = solid and rec.collide
		part.CanQuery = solid and rec.query
		part.CanTouch = solid and rec.touch
	end
	if a ~= rec.a then
		part.Transparency = rec.t + (1 - rec.t) * (1 - a)
		for _, e in rec.extras do
			if e.prop == "Transparency" then
				e.inst.Transparency = e.value + (1 - e.value) * (1 - a)
			else
				e.inst.Enabled = a > 0.5 and e.value
			end
		end
	end
	if lift ~= rec.lift then
		part.CFrame = if lift == 0 then rec.cf else rec.cf + Vector3.new(0, lift, 0)
	end
	rec.a, rec.lift = a, lift
end

local ENABLED = { "SurfaceGui", "BillboardGui", "Light", "ParticleEmitter", "Beam", "Trail" }
local function addExtra(rec: any, d: Instance)
	for _, e in rec.extras do
		if e.inst == d then
			return
		end
	end
	local e: any = nil
	if d:IsA("Decal") then
		e = { inst = d, prop = "Transparency", value = (d :: Decal).Transparency }
	else
		for _, c in ENABLED do
			if d:IsA(c) then
				e = { inst = d, prop = "Enabled", value = (d :: any).Enabled }
				break
			end
		end
	end
	if not e then
		return
	end
	table.insert(rec.extras, e)
	local a = rec.a
	if a ~= 1 and not rec.keep then
		if e.prop == "Transparency" then
			e.inst.Transparency = e.value + (1 - e.value) * (1 - a)
		else
			e.inst.Enabled = a > 0.5 and e.value
		end
	end
end

-- The pad (its place in the group's Places list) a part belongs to: the nearest one. keep = that pad always shows.
local function padOf(g: any, pos: Vector3): (number, boolean)
	local best, bestD = 0, math.huge
	for i, p in g.pads do
		local d = (p.cf.Position - pos).Magnitude
		if d < bestD then
			best, bestD = i, d
		end
	end
	return best, best > 0 and g.keep[g.pads[best].id] == true
end

local function addPart(g: any, part: BasePart)
	if g.recs[part] then
		return
	end
	local pad, keep = padOf(g, part.Position)
	local rec = {
		part = part, cf = part.CFrame, size = part.Size, t = part.Transparency,
		collide = part.CanCollide, query = part.CanQuery, touch = part.CanTouch,
		pad = pad, keep = keep, a = 1, lift = 0, solid = true, extras = {},
	}
	g.recs[part] = rec
	for _, d in part:GetDescendants() do
		addExtra(rec, d)
	end
	apply(rec, if g.busy then 0 else g.a, 0)
end

local function recOf(g: any, d: Instance): any
	local p = d.Parent
	while p and p ~= g.model do
		if g.recs[p] then
			return g.recs[p]
		end
		p = p.Parent
	end
	return nil
end

-- The group's model in the world (it may come and go with streaming): its parts recorded, the later ones too.
local function attach(g: any)
	local folder: Instance? = Q.debugFolder
	if not folder then
		local map = workspace:FindFirstChild("Map")
		folder = map and map:FindFirstChild("Missions")
	end
	local model = folder and folder:FindFirstChild(g.name)
	if model == g.model then
		return
	end
	for _, c in g.conns do
		c:Disconnect()
	end
	g.conns = {}
	g.recs = {}
	g.model = model
	if not model then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			addPart(g, d)
		end
	end
	table.insert(g.conns, model.DescendantAdded:Connect(function(d: Instance)
		if broken then
			return
		end
		if d:IsA("BasePart") then
			addPart(g, d)
		else
			local rec = recOf(g, d)
			if rec then
				addExtra(rec, d)
			end
		end
	end))
	table.insert(g.conns, model.DescendantRemoving:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			g.recs[d] = nil
		else
			local rec = recOf(g, d)
			if rec then
				for i, e in rec.extras do
					if e.inst == d then
						table.remove(rec.extras, i)
						break
					end
				end
			end
		end
	end))
end

local function build(): boolean
	if built then
		return true
	end
	local R, P = dep("reveal"), dep("places")
	if not R or not P then
		return false
	end
	for name, def in R.Groups do
		local keep = {}
		for _, id in def.keep or {} do
			keep[id] = true
		end
		groups[name] = {
			name = name, pads = R.pads(name, P), keep = keep, model = nil, recs = {}, conns = {},
			want = false, hold = false, busy = false, a = 0,
		}
	end
	built = true
	return true
end

-- Is the player on, or just over, one of the group's solid parts?
local function onGroup(g: any, at: Vector3): boolean
	local T = timing()
	for _, rec in g.recs do
		if rec.collide and not rec.keep then
			local q = rec.cf:PointToObjectSpace(at)
			local h = rec.size / 2
			if math.abs(q.X) <= h.X + T.Near and math.abs(q.Z) <= h.Z + T.Near and q.Y >= -h.Y - 4 and q.Y <= h.Y + T.NearUp then
				return true
			end
		end
	end
	return false
end

local function activeId(): (boolean, string?)
	local M = dep("mission")
	if not (M and M.state) then
		return false, nil
	end
	local ok, s = pcall(M.state)
	if not ok or type(s) ~= "table" then
		return false, nil
	end
	return true, if type(s.active) == "table" then s.active.id else nil
end

-- Who sees what now.
local function look(now: number)
	if not build() then
		return
	end
	for _, g in groups do
		attach(g)
	end
	local R = dep("reveal")
	local M = dep("mission")
	local ok, id = activeId()
	local offers: any = nil
	if ok and M.offers then
		local ok2, o = pcall(M.offers)
		offers = if ok2 and type(o) == "table" then o else nil
	end
	local fail = not ok and now - bootAt > FAIL
	local at: Vector3? = nil
	for name, g in groups do
		if ok then
			g.want = R.shown(name, id, offers)
		elseif fail then
			g.want = true
		end
		g.hold = false
		if not g.want and g.a > 0 and not g.busy then
			at = at or body()
			g.hold = at ~= nil and onGroup(g, at)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The reveal
---------------------------------------------------------------------------------------------------------------------
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function seatOf(): any
	local hum = character()
	return if hum then hum.SeatPart else nil
end

local function cancel(rv: any)
	if reveal == rv then
		reveal = nil
	end
	for _, g in rv.groups do
		g.busy = false -- (the fade shows it)
	end
end

local function finish(rv: any)
	if rv.done then
		return
	end
	rv.done = true
	if reveal == rv then
		reveal = nil
	end
	if rv.bound then
		pcall(function()
			RunService:UnbindFromRenderStep(STEP)
		end)
	end
	for _, g in rv.groups do
		g.a, g.busy = 1, false
		for _, rec in g.recs do
			apply(rec, 1, 0)
		end
	end
	if rv.phase ~= "run" then
		return
	end
	local p = me()
	local saved = rv.saved
	local mode = attr("ClientMode")
	local V = dep("carVisual")
	if rv.firstPerson and V and V.setFirstPerson and mode == "Driving" then
		pcall(V.setFirstPerson, true)
	end
	-- the camera: in a car CameraController's next frame is its own view (it wrote every frame under ours: rv.live); where
	-- nobody else writes (on foot: Roblox's camera rests while the type is Scriptable) it gets back exactly what it had
	local cam = camera()
	local onFoot = mode == "OnFoot" and rv.mode == "OnFoot" and seatOf() == nil and rv.seat == nil
	if cam and saved and (onFoot or not rv.live) then
		local hum = character()
		local at = body()
		local shift = if at and saved.at then at - saved.at else Vector3.zero
		cam.CFrame = saved.cf + shift
		cam.Focus = saved.focus + shift
		cam.FieldOfView = saved.fov
		if onFoot then
			cam.CameraType = if saved.kind == Enum.CameraType.Scriptable then Enum.CameraType.Custom else saved.kind
			if hum then
				cam.CameraSubject = hum
			elseif saved.subject then
				cam.CameraSubject = saved.subject
			end
		else
			cam.CameraType = saved.kind
		end
	end
	local ui = dep("ui")
	if ui and saved and saved.modal ~= nil then
		ui.modal = saved.modal
	end
	if p then
		if rv.setTalk and p:GetAttribute("TalkActive") == true then
			p:SetAttribute("TalkActive", nil)
		end
		if rv.setFree then
			p:SetAttribute("FreeCam", nil)
		end
	end
end

local function vantage(rv: any, t: number): CFrame
	local T = timing()
	local yaw = rv.yaw + math.rad(T.Orbit) * (t / rv.total - 0.5)
	local el = math.rad(T.Elevation)
	local off = Vector3.new(math.sin(yaw) * math.cos(el), math.sin(el), math.cos(yaw) * math.cos(el)) * rv.dist
	return CFrame.lookAt(rv.center + off, rv.center)
end

-- The reveal's frame: the pads, then the camera (RenderStep Camera + 25; a test calls it).
function Q.render()
	local rv = reveal
	if not rv or rv.phase ~= "run" then
		return
	end
	local T = timing()
	local now = clock()
	local t = now - rv.t0
	local cam = camera()
	local hum = character()
	local ok, id = activeId()
	if not cam or t >= rv.total or t > T.Limit or attr("ClientMode") ~= rv.mode or (hum and hum.Health <= 0) or (ok and id ~= rv.id) then
		finish(rv)
		return
	end
	-- the pads, in driving order
	local tp = t - T.In
	for _, item in rv.items do
		local pa = (tp - item.start) / T.Pad
		if pa <= 0 then
			apply(item.rec, 0, 0)
		elseif pa >= 1 then
			apply(item.rec, 1, 0)
		else
			local e = 1 - (1 - pa) ^ 3
			apply(item.rec, math.min(e, 0.999), (1 - e) * T.Drop)
		end
	end
	for i, start in rv.starts do
		if tp >= start and not rv.sounded[i] then
			rv.sounded[i] = true
			local S = dep("sounds")
			if S and S.play then
				pcall(S.play, T.Sound, 0.85 + 0.6 * (i - 1) / math.max(1, #rv.starts - 1), 0.8)
			end
		end
	end
	-- the camera: from and to what the game's own camera shows this frame (someone wrote it since our last write), else what
	-- it showed when we took it, moved with the body
	local cur = cam.CFrame
	local saved = rv.saved
	if rv.mine == nil then
		rv.under = cur
	elseif cur ~= rv.mine then
		rv.under = cur
		rv.live = true
	else
		local at = body()
		rv.under = saved.cf + (if at and saved.at then at - saved.at else Vector3.zero)
	end
	if rv.mineFov ~= nil and cam.FieldOfView ~= rv.mineFov then
		rv.underFov = cam.FieldOfView
	end
	local k = math.min(smooth(t / T.In), 1 - smooth((t - (rv.total - T.Out)) / T.Out)) -- 0 = the game's view, 1 = ours
	local cf = rv.under:Lerp(vantage(rv, t), k)
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	cam.CFrame = cf
	cam.Focus = CFrame.new(cf.Position + cf.LookVector * math.max(20, rv.dist * k))
	cam.FieldOfView = rv.underFov + (T.Fov - rv.underFov) * k
	rv.mine, rv.mineFov = cam.CFrame, cam.FieldOfView
end

local function begin(rv: any, now: number)
	local T = timing()
	local cam = camera()
	-- every part that comes in, by pad in driving order (group after group)
	local items, keys, seen = {}, {}, {}
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for gi, g in rv.groups do
		for _, rec in g.recs do
			if not rec.keep then
				local key = gi * 1000 + rec.pad
				if not seen[key] then
					seen[key] = true
					table.insert(keys, key)
				end
				table.insert(items, { rec = rec, key = key, start = 0 })
				lo, hi = lo:Min(rec.cf.Position), hi:Max(rec.cf.Position)
			end
		end
	end
	table.sort(keys)
	local n = #keys
	local gap = if n > 1 then math.min(T.PadGap, T.Pads / (n - 1)) else 0
	local startOf, starts = {}, {}
	for i, key in keys do
		startOf[key] = (i - 1) * gap
		starts[i] = (i - 1) * gap
	end
	for _, item in items do
		item.start = startOf[item.key]
	end
	local center = (lo + hi) / 2
	local radius = 0
	for _, item in items do
		radius = math.max(radius, (item.rec.cf.Position - center).Magnitude + item.rec.size.Magnitude / 2)
	end
	radius += T.Margin
	local at = body() or cam.CFrame.Position
	local dir = Vector3.new(at.X - center.X, 0, at.Z - center.Z)
	if dir.Magnitude < 1 then
		dir = Vector3.new(0, 0, 1)
	end
	rv.items, rv.starts, rv.sounded = items, starts, {}
	rv.center = center
	rv.yaw = math.atan2(dir.X, dir.Z) -- (the camera stands on the player's side of the group)
	rv.total = T.In + (n - 1) * gap + T.Pad + T.Hold + T.Out
	-- how far off: the nearest the camera can stand with every part (and Margin round it) inside Fill of the picture's
	-- width and height, at the start, middle and end of its drift round the group
	local tanV = math.tan(math.rad(T.Fov / 2))
	local vp = cam.ViewportSize
	local tanH = tanV * (if vp.X > 0 and vp.Y > 0 then vp.X / vp.Y else 16 / 9)
	local function fill(d: number): number
		local worst = 0
		rv.dist = d
		for _, tt in { 0, rv.total / 2, rv.total } do
			local view = vantage(rv, tt)
			for _, item in items do
				local q = view:PointToObjectSpace(item.rec.cf.Position)
				local r = item.rec.size.Magnitude / 2 + T.Margin
				local z = -q.Z - r
				if z <= 1 then
					return math.huge
				end
				worst = math.max(worst, (math.abs(q.X) + r) / (z * tanH), (math.abs(q.Y) + r) / (z * tanV))
			end
		end
		return worst
	end
	local near, far = radius * 0.3, radius / math.sin(math.atan(math.min(tanV, tanH))) + 1
	while fill(far) > T.Fill and far < T.MaxDistance do
		near, far = far, far * 1.25
	end
	for _ = 1, 14 do
		local mid = (near + far) / 2
		if fill(mid) <= T.Fill then
			far = mid
		else
			near = mid
		end
	end
	rv.dist = math.min(T.MaxDistance, far)
	rv.mode, rv.seat = attr("ClientMode"), seatOf()
	local ui = dep("ui")
	rv.saved = {
		cf = cam.CFrame, focus = cam.Focus, fov = cam.FieldOfView, kind = cam.CameraType, subject = cam.CameraSubject,
		at = body(), modal = if ui then ui.modal == true else nil,
	}
	rv.under, rv.underFov, rv.mine, rv.mineFov, rv.live = cam.CFrame, cam.FieldOfView, nil, nil, false
	-- first person (read before the switch goes on): the driver hidden and the glass cleared would show an empty car from
	-- outside; the free cam's own switch makes DriveController say "Third" meanwhile
	local p = me()
	local D = dep("drive")
	rv.firstPerson = false
	if rv.mode == "Driving" and D and D.state then
		local ok, s = pcall(D.state)
		rv.firstPerson = ok and type(s) == "table" and s.camera == "First"
	end
	rv.setFree = rv.firstPerson and p:GetAttribute("FreeCam") ~= true
	if rv.setFree then
		p:SetAttribute("FreeCam", true)
	end
	rv.setTalk = p:GetAttribute("TalkActive") ~= true
	if rv.setTalk then
		p:SetAttribute("TalkActive", true)
	end
	if ui then
		ui.modal = true
	end
	local V = dep("carVisual")
	if rv.firstPerson and V and V.setFirstPerson then
		pcall(V.setFirstPerson, false)
	end
	rv.phase, rv.t0 = "run", now
	if not Q.deps then
		rv.bound = true
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 25, function()
			local ok, err = pcall(Q.render)
			if not ok then
				warn("[QuestReveal]", err)
				pcall(finish, rv)
			end
		end)
		task.delay(T.Limit + 0.5, function()
			pcall(finish, rv)
		end)
	end
end

-- Waiting for the talk to let go of the screen and for the parts to be here.
local function waitStep(rv: any, now: number)
	local T = timing()
	local ok, id = activeId()
	if ok and id ~= rv.id then
		cancel(rv)
		return
	end
	local mode = attr("ClientMode")
	local ready = attr("TalkActive") ~= true and attr("FreeCam") ~= true and (mode == "Driving" or mode == "OnFoot") and camera() ~= nil
	if ready then
		for _, g in rv.groups do
			local some = false
			for _, rec in g.recs do
				if not rec.keep then
					some = true
					break
				end
			end
			ready = ready and some
		end
	end
	if ready then
		begin(rv, now)
	elseif now - rv.since > T.TalkWait then
		cancel(rv)
	end
end

-- A quest was given: its own groups that are hidden come in with the reveal.
function Q.onStart(id: string)
	local R = dep("reveal")
	if not R or reveal or broken or not build() then
		return
	end
	local list = {}
	for _, name in R.groupsFor(id) do
		local g = groups[name]
		if g and g.a <= 0 and not g.busy then
			g.busy = true
			table.insert(list, g)
		end
	end
	if #list == 0 then
		return
	end
	reveal = { id = id, groups = list, phase = "wait", since = clock() }
	-- (the map is streamed round the player: ask for the group's place now)
	if not Q.deps then
		local sum, n = Vector3.zero, 0
		for _, g in list do
			for _, p in g.pads do
				sum += p.cf.Position
				n += 1
			end
		end
		if n > 0 then
			task.spawn(function()
				pcall(function()
					me():RequestStreamAroundAsync(sum / n, 3)
				end)
			end)
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------------------------------------------------
function Q.step(dt: number)
	if broken then
		return
	end
	local now = clock()
	if dirty or now >= nextLook then
		dirty = false
		nextLook = now + LOOK
		look(now)
	end
	local rv = reveal
	if rv and rv.phase == "wait" then
		waitStep(rv, now)
	end
	local T = timing()
	if not T then
		return
	end
	for _, g in groups do
		if not g.busy then
			local target = if g.want or g.hold then 1 else 0
			if g.a ~= target then
				local d = dt / T.Fade
				g.a = if target > g.a then math.min(1, g.a + d) else math.max(0, g.a - d)
				for _, rec in g.recs do
					apply(rec, g.a, 0)
				end
			end
		end
	end
end

-- Everything as built, for good (after errors): a quest must never be left without its platforms.
function Q.showAll()
	broken = true
	local rv = reveal
	if rv then
		pcall(finish, rv)
	end
	for _, g in groups do
		g.a, g.busy, g.want = 1, false, true
		for _, rec in g.recs do
			pcall(apply, rec, 1, 0)
		end
	end
end

function Q.state(): any
	return { reveal = reveal, broken = broken, built = built }
end

function Q.changed(kind: string, data: any)
	dirty = true
	if kind == "start" and type(data) == "table" and type(data.id) == "string" then
		local ok, err = pcall(Q.onStart, data.id)
		if not ok then
			warn("[QuestReveal]", err)
		end
	end
end

function QuestRevealController:Init() end

function QuestRevealController:Start()
	bootAt = os.clock()
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(Q.step, dt)
		if not ok then
			errors += 1
			warn("[QuestReveal]", err)
			if errors >= 3 then
				pcall(Q.showAll)
			end
		end
	end)
	task.spawn(function()
		while true do
			local M = dep("mission")
			if M and M.changed then
				M.changed:Connect(Q.changed)
				dirty = true
				return
			end
			task.wait(0.5)
		end
	end)
end

return QuestRevealController
