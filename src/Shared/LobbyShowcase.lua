--!strict
--[[
	LobbyShowcase (client presentation): the main menu's backdrop since 2026-10-23 (user: "every 2
	seconds or so, for intro title animation, make it so the tesla roadster with the wing is in a
	parking lot with it being bright and add camera cuts like referenced video", then "try to match
	cuts in intro to the beat of song" and "cuts are a little behind").

	Your Roadster in your look, always with a wing (ShowcaseConfig.look), parked in a real lot of
	the map (ShowcaseConfig.Spot), no driver, its lamps lit, filmed in slow drifting shots joined by
	hard cuts on the lobby song's bars (ShowcaseConfig.Sequence / Shots): one steady opening angle on
	the car at the top of every song loop (user: "make the initial camera not sway like that, just
	have it an angle on the car"), then the detail shots. The clock is
	the song itself: every frame the menu music Sound's TimePosition (opts.music) drives a smoothed
	clock locked to it, the cut list is in beats of the song's grid (ShowcaseConfig.Beat) and every
	cut fires ShowcaseConfig.BeatLead s before its beat; the cut is decided and the camera placed in
	the same RenderStep (before the frame renders). Without a playing song a free clock runs.
	Everything is local to this client: the car is a client-built model, and every other car,
	character, the traffic and the police are hidden on this client while it runs (Shared/LocalHide)
	and put back exactly on stop. The bright look is DayNightController's override
	ShowcaseConfig.Look; MenuController switches it with start / stop (so the world's look is back on
	the frame the showcase stops). No sounds of its own, and the world's sounds fade out on this
	client while it runs (ShowcaseConfig.Quiet, Shared/WorldQuiet; user: "make sure in intro title
	you dont hear any sounds in background in the menu"): only the lobby song and the menu's UI
	clicks are heard; stop fades the world back in.
	Per frame: the clock, one camera frame, the galaxy paint drift, a bounded re-check of the hidden
	set.

	  local sc = LobbyShowcase.new({ visuals =, config =, camera =, look = attrs,
	                                 fx = fn(car, attrs), music = fn() -> Sound? })
	  sc:start() -> boolean   -- quiets the world, builds once (yields: streaming, the car), parks the
	                          -- car, hides the rest and draws the first frame before it returns
	  sc:setLook(attrs)       -- Config.lookAttributes of the equipped items (a wing is added)
	  sc:stop()               -- unbind, put everything back (the world's sounds fade back in), take
	                          -- the car out of the workspace
	  sc:hold(shot?, u?, reverse?) -- tests: freeze on a shot (name or index) at progress u; nil resumes
	  sc:state()              -- tests: shot, progress, song time, slots, skipped shots, cut log, quiet
	  sc:destroy()
	  sc.car, sc.lobbyLook (the DayNightConfig override name), sc.kind = "Showcase"
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LobbyShowcase = {}
LobbyShowcase.__index = LobbyShowcase

local V3, CF = Vector3.new, CFrame.new
local clamp, abs, max, min = math.clamp, math.abs, math.max, math.min

local function smooth(t: number): number
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local EASE: { [string]: (number) -> number } = {
	linear = function(u)
		return u
	end,
	out = function(u) -- a push that settles (never stops dead: still moving at the cut)
		return u * (1.6 - 0.6 * u)
	end,
	sine = function(u)
		return 0.5 - 0.5 * math.cos(u * math.pi)
	end,
}

-- The camera at `eye` whose ray through screen point (sx, sy) (fractions of the half width /
-- height from the centre, + = right / up) hits `aim`, with no roll: exact for any aspect / FOV.
local function framed(eye: Vector3, aim: Vector3, sx: number, sy: number, fov: number, aspect: number): CFrame
	local w = aim - eye
	if w.Magnitude < 1e-4 then
		return CF(eye)
	end
	w = w.Unit
	local tv = math.tan(math.rad(fov) / 2)
	local d = V3(sx * tv * aspect, sy * tv, -1).Unit -- that ray in camera space
	-- pitch p: (Rx(p) d).Y = d.Y cos p - d.Z sin p = w.Y
	local A = math.sqrt(d.Y * d.Y + d.Z * d.Z)
	local phi = math.atan2(d.Z, d.Y)
	local c = math.acos(clamp(w.Y / A, -1, 1))
	local plain = math.asin(clamp(w.Y, -1, 1))
	local p1, p2 = -c - phi, c - phi
	p1 = (p1 + math.pi) % (2 * math.pi) - math.pi
	p2 = (p2 + math.pi) % (2 * math.pi) - math.pi
	local p = if abs(p1 - plain) <= abs(p2 - plain) then p1 else p2
	local v = CFrame.Angles(p, 0, 0):VectorToWorldSpace(d)
	local yaw = math.atan2(w.X, w.Z) - math.atan2(v.X, v.Z)
	return CF(eye) * CFrame.fromEulerAnglesYXZ(p, yaw, 0)
end
LobbyShowcase.framed = framed

-- Does the segment a -> b pass through the part's box (a little padding)?
local function segHitsBox(a: Vector3, b: Vector3, part: BasePart): boolean
	local cf, half = part.CFrame, part.Size / 2 + V3(0.2, 0.2, 0.2)
	local la, lb = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = lb - la
	local t0, t1 = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local o, dd, h = (la :: any)[axis], (d :: any)[axis], (half :: any)[axis]
		if abs(dd) < 1e-6 then
			if o < -h or o > h then
				return false
			end
		else
			local ta, tb = (-h - o) / dd, (h - o) / dd
			if ta > tb then
				ta, tb = tb, ta
			end
			t0, t1 = max(t0, ta), min(t1, tb)
			if t0 > t1 then
				return false
			end
		end
	end
	return true
end

function LobbyShowcase.new(opts: any)
	local self = setmetatable({}, LobbyShowcase)
	opts = opts or {}
	self.opts = opts
	self.kind = "Showcase"
	self.visuals = opts.visuals
	self.config = opts.config or {}
	self.camera = opts.camera or workspace.CurrentCamera
	self.cfg = opts.showcaseConfig or require(script.Parent:FindFirstChild("ShowcaseConfig") :: any)
	self.lobbyLook = self.cfg.Look
	self.fx = opts.fx
	self.music = opts.music
	self.look = self.cfg.look(self.config, opts.look)
	self.bindName = "RoadsterShowcase" .. tostring(math.random(1, 1e9))
	self.running = false
	self.built = false
	self.cuts = {}
	return self
end

function LobbyShowcase:_vis(name: string, ...: any): any
	local f = self.visuals and self.visuals[name]
	if type(f) ~= "function" then
		return nil
	end
	local ok, r = pcall(f, ...)
	if not ok then
		warn("[LobbyShowcase] Visuals." .. name .. ": " .. tostring(r))
		return nil
	end
	return r
end

-- The spot part (ShowcaseConfig.Spot.part under workspace.Map), or nil when not streamed in.
function LobbyShowcase:_spotPart(): BasePart?
	local cur: Instance? = workspace:FindFirstChild("Map")
	for _, n in self.cfg.Spot.part do
		cur = cur and cur:FindFirstChild(n)
	end
	return if cur and cur:IsA("BasePart") then cur else nil
end

-- The car's frame: on the ground under the spot, facing the configured heading.
function LobbyShowcase:_spot(): CFrame
	local S = self.cfg.Spot
	local part = self:_spotPart()
	local base: CFrame
	if part then
		local top = part.CFrame:PointToWorldSpace(V3(S.x, part.Size.Y / 2, S.z))
		local _, yaw = part.CFrame:ToOrientation()
		base = CF(top) * CFrame.fromEulerAnglesYXZ(0, yaw + math.rad(S.heading), 0)
	else
		base = S.fallback
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local map = workspace:FindFirstChild("Map")
	params.FilterDescendantsInstances = if map then { map, workspace.Terrain } else { workspace.Terrain }
	local hit = workspace:Raycast(base.Position + V3(0, 12, 0), V3(0, -40, 0), params)
	if hit then
		base = base + V3(0, hit.Position.Y - base.Position.Y, 0)
	end
	return base
end

-- Every solid map part near the car (CanQuery false ones too: lamps and trees are), except the
-- surface the car stands on: the shot checks test camera positions and sight lines against them.
function LobbyShowcase:_blockers(radius: number): { BasePart }
	local out = {}
	local map = workspace:FindFirstChild("Map")
	if not map or not self.base then
		return out
	end
	local center = self.base.Position
	local floor = self:_spotPart()
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d ~= floor and d.Transparency < 0.6 then
			if (d.Position - center).Magnitude - d.Size.Magnitude / 2 < radius then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function shotIndex(cfg: any, name: string): number?
	for i, s in cfg.Shots do
		if s.name == name then
			return i
		end
	end
	return nil
end

-- A shot's lens and aim point in the car's frame at progress u (0..1): an orbit (shot.orbit =
-- { center, radius, elevation, from, to }: the lens on a level arc round the centre, angles in
-- degrees from straight ahead of it (0 = toward the nose, 90 = the car's right), the aim on the
-- centre), or eye / aim lerped from -> to with their eases.
local function shotPose(shot: any, u: number): (Vector3, Vector3)
	local o = shot.orbit
	if o then
		local ue = (EASE[shot.eyeEase or "linear"] or EASE.linear)(u)
		local a = math.rad(o.from + (o.to - o.from) * ue)
		local e = math.rad(o.elevation or 0)
		local dir = V3(math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e))
		return o.center + dir * o.radius, o.center
	end
	local ue = (EASE[shot.eyeEase or "linear"] or EASE.linear)(u)
	local ua
	if shot.aimEase == "window" and shot.aimWindow then
		ua = smooth((u - shot.aimWindow[1]) / (shot.aimWindow[2] - shot.aimWindow[1]))
	else
		ua = (EASE[shot.aimEase or "linear"] or EASE.linear)(u)
	end
	return shot.eye[1]:Lerp(shot.eye[2], ue), shot.aim[1]:Lerp(shot.aim[2], ua)
end
LobbyShowcase.shotPose = shotPose

-- Shots whose camera sits inside the map or looks at the car through it are left out (user,
-- 10-21: "theres a angle where it looks straight into the brick"): the slot before holds through
-- their beats (the first slots hand theirs to the next good one), so every cut stays on the beat.
-- Builds self.slots = { { index, start (beat), beats, reverse } } over one song loop.
function LobbyShowcase:_checkShots()
	local list = self:_blockers(90)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function blocked(a: Vector3, b: Vector3): boolean
		for _, p in list do
			if segHitsBox(a, b, p) then
				return true
			end
		end
		return workspace:Raycast(a, b - a, params) ~= nil
	end
	local base = self.base :: CFrame
	local carPoint = base * V3(0, 1.5, 0)
	self.skipped = {}
	local good = {}
	for i, shot in self.cfg.Shots do
		local why: string? = nil
		for _, u in { 0, 0.5, 1 } do
			local eyeL, aimL = shotPose(shot, u)
			local eye = base * eyeL
			if blocked(eye + V3(0, 0.35, 0), eye - V3(0, 0.35, 0)) or blocked(eye + V3(0.35, 0, 0), eye - V3(0.35, 0, 0)) then
				why = "eye inside the map"
			elseif blocked(eye, eye + (carPoint - eye) * 0.9) then
				why = "car hidden"
			elseif aimL.Y > 0.5 and blocked(eye, eye + (base * aimL - eye) * 0.9) then
				why = "subject hidden"
			end
			if why then
				break
			end
		end
		if why then
			self.skipped[shot.name] = why
			warn("[LobbyShowcase] shot " .. shot.name .. " skipped: " .. why)
		else
			good[i] = true
		end
	end
	local function build(useGood: boolean)
		local slots, beat, pending = {}, 0, 0
		for _, e in self.cfg.Sequence do
			local idx = shotIndex(self.cfg, e.shot)
			if idx and (not useGood or good[idx]) then
				table.insert(slots, { index = idx, start = beat - pending, beats = e.beats + pending, reverse = e.reverse == true })
				pending = 0
			elseif #slots > 0 then
				slots[#slots].beats += e.beats
			else
				pending += e.beats
			end
			beat += e.beats
		end
		return slots
	end
	local slots = build(true)
	if #slots < 4 then
		slots = build(false) -- the map hides most of them: keep the whole list
	end
	self.slots = slots
	self.loopBeats = 0
	for _, e in self.cfg.Sequence do
		self.loopBeats += e.beats
	end
end

function LobbyShowcase:_build(): boolean
	if self.built then
		return true
	end
	if self.building then
		-- a second start while the first one is still building (GARAGE then BACK during the
		-- join): wait for that build instead of making a second car (bounded)
		local t0 = os.clock()
		while self.building and os.clock() - t0 < 30 do
			task.wait()
		end
		return self.built
	end
	self.building = true
	local ok, result = pcall(self._make, self)
	self.building = false
	if not ok then
		error(result, 0)
	end
	return result == true
end

function LobbyShowcase:_make(): boolean
	local player = Players.LocalPlayer
	local S = self.cfg.Spot
	if player and (S.stream or 0) > 0 then
		local p = self:_spot().Position
		pcall(player.RequestStreamAroundAsync, player, p, S.stream)
	end
	self.base = self:_spot()
	local folder = Instance.new("Folder")
	folder.Name = "RoadsterShowcase"
	self.folder = folder
	local car = self.visuals and self.visuals.createRoadster(folder, self.look, self.config)
	if not car then
		return false
	end
	self.car = car
	self:_vis("setPlate", car, player and player.Name or "")
	-- no driver: the built-in dummy goes; nothing of the car collides, is touched or queried
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			else
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
	end
	self:_vis("setFlight", car, false, 0)
	self:_vis("setWing", car, true, true) -- deployed, no servo whine
	self:_checkShots()
	self.built = true
	return true
end

-- Another car (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it) where the old one was parked,
-- dressed as _make dresses it, the old one gone.
function LobbyShowcase:_remake()
	local player = Players.LocalPlayer
	local ok, car = pcall(self.visuals.createRoadster, self.folder, self.look, self.config)
	if not ok or not car then
		warn("[LobbyShowcase] car:", car)
		return
	end
	local old = self.car
	self.car = car
	self:_vis("setPlate", car, player and player.Name or "")
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			else
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
	end
	self:_vis("setFlight", car, false, 0)
	self:_vis("setWing", car, true, true)
	if old then
		old:Destroy()
	end
	if self.base then
		self:_park()
	end
end

-- The parked car's pose (and the lamps / wing for the current Lighting).
function LobbyShowcase:_park()
	if not self.car then
		return
	end
	self:_vis("place", self.car, self.base)
	self:_vis("setWing", self.car, true, true)
	self:_vis("animate", self.car, 0, { speed = 0, steer = 0, thrust = 0, time = 0, height = 0 })
end

function LobbyShowcase:setLook(attrs: any)
	local before = (self.look and self.look.Body) or "Roadster"
	self.look = self.cfg.look(self.config, attrs)
	if self.car and before ~= (self.look.Body or "Roadster") then
		self:_remake()
	end
	if self.car then
		self:_vis("applyCustomization", self.car, self.look, self.config)
		self:_vis("setWing", self.car, true, true)
		if self.fx then
			pcall(self.fx, self.car, self.look)
		end
	end
end

-- The camera for shot `shot` at progress u (0..1; reverse runs the move backwards).
function LobbyShowcase:_camera(shot: any, u: number, reverse: boolean?): (CFrame, number)
	if reverse then
		u = 1 - u
	end
	local eyeL, aimL = shotPose(shot, u)
	local base = self.base :: CFrame
	local eye = base * eyeL
	local aim = base * aimL
	local fov = shot.fov[1] + (shot.fov[2] - shot.fov[1]) * u
	local vp = self.camera.ViewportSize
	local aspect = if vp.Y > 1 then vp.X / vp.Y else 16 / 9
	if aspect < 16 / 9 then
		-- narrower than 16:9 (tablets): keep 16:9's horizontal view, so nothing gets cut off
		fov = math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * (16 / 9) / aspect))
	end
	local sx = (shot.sx or 0) + (if min(vp.X, vp.Y) < 520 then (self.cfg.PhoneShiftX or 0) else 0)
	return framed(eye, aim, sx, shot.sy or 0, fov, aspect), fov
end

-- The song clock (seconds into the lobby song): locked to the playing menu music's TimePosition
-- (predicted with the frame time, pulled gently toward it, snapped on a jump: a seek, a restart, a
-- long hitch; wrap-aware at the loop); held on its first frame while the song loads (up to
-- Beat.waitLoad s); a free clock looping Beat.freeLoop while no song plays.
function LobbyShowcase:_clock(dt: number)
	local B = self.cfg.Beat
	local snd = self.music and self.music()
	if snd and snd.Parent and snd.IsPlaying then
		local len = snd.TimeLength
		if len > 0 then
			local tp = snd.TimePosition
			if not self.locked then
				self.songT = tp
				self.locked = true
			else
				local t = (self.songT or tp) + dt * snd.PlaybackSpeed
				local e = tp - t
				if e > len / 2 then
					e -= len
				elseif e < -len / 2 then
					e += len
				end
				if abs(e) > 0.15 then
					t = tp
				else
					t += e * min(1, dt * 6)
				end
				self.songT = t % len
			end
			self.songLen = len
			return
		elseif os.clock() - (self.startAt or 0) < (B.waitLoad or 0) then
			return -- still loading: the first frame holds
		end
	end
	self.locked = false
	self.songLen = B.freeLoop
	self.songT = ((self.songT or 0) + dt) % B.freeLoop
end

-- The slot under the song clock (+ the lead) and the progress through it.
function LobbyShowcase:_slotAt(): (any, number, number)
	local B = self.cfg.Beat
	local period = 60 / B.bpm
	local beat = ((self.songT or 0) + (self.cfg.BeatLead or 0) - B.firstBeat) / period
	beat %= (self.loopBeats or B.loopBeats)
	local slots = self.slots
	local k = #slots
	for i, s in slots do
		if s.start > beat then
			k = i - 1
			break
		end
	end
	if k < 1 then
		k = #slots -- before the first slot's start (it moved): the last one wraps round
	end
	local s = slots[k]
	local into = beat - s.start
	if into < 0 then
		into += self.loopBeats
	end
	return s, k, clamp(into / s.beats, 0, 1), beat
end

function LobbyShowcase:_frame(dt: number)
	local shot, u, reverse
	if self.held then
		shot, u, reverse = self.cfg.Shots[self.held.index], self.held.u, self.held.reverse
	else
		self:_clock(dt)
		local s, k, uu, beat = self:_slotAt()
		shot, u, reverse = self.cfg.Shots[s.index], uu, s.reverse
		if k ~= self.slotK then
			-- a hard cut, decided and drawn in this RenderStep
			self.slotK = k
			table.insert(self.cuts, { shot.name .. (if reverse then " (rev)" else ""), os.clock(), self.songT, beat, self.locked })
			if #self.cuts > 80 then
				table.remove(self.cuts, 1)
			end
		end
		self.u, self.beat = u, beat
	end
	local cf, fov = self:_camera(shot, u, reverse)
	local cam = self.camera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.FieldOfView = fov
	if self.car then
		self:_vis("driftGalaxy", self.car)
	end
	if self.hider then
		self.hider:step(self.cfg.Hide.checksPerFrame or 200)
	end
	-- keep the lot streamed in while the menu is up (your character may be far away)
	local now = os.clock()
	local S = self.cfg.Spot
	if (S.restream or 0) > 0 and now >= (self.restreamAt or 0) then
		self.restreamAt = now + S.restream
		local player = Players.LocalPlayer
		local p = (self.base :: CFrame).Position
		if player then
			task.spawn(function()
				pcall(player.RequestStreamAroundAsync, player, p, 1)
			end)
		end
	end
end

function LobbyShowcase:_hide(on: boolean)
	if on then
		if self.hider then
			return
		end
		local okH, LocalHide = pcall(function()
			return require(script.Parent:FindFirstChild("LocalHide") :: any)
		end)
		if not okH then
			warn("[LobbyShowcase] LocalHide: " .. tostring(LocalHide))
			return
		end
		local h = LocalHide.new()
		self.hider = h
		local H = self.cfg.Hide
		for _, name in H.workspace or {} do
			h:watch(workspace, name)
		end
		for _, name in H.camera or {} do
			h:watch(self.camera, name)
		end
		if H.characters then
			h:characters()
		end
	elseif self.hider then
		local h = self.hider
		self.hider = nil
		h:restore()
	end
end

-- The world's sounds (ShowcaseConfig.Quiet, Shared/WorldQuiet): out while the showcase runs.
function LobbyShowcase:_quiet(on: boolean, instant: boolean?)
	local Q = self.cfg.Quiet
	if on then
		if not Q or Q.enabled == false then
			return
		end
		if not self.quiet then
			local okQ, WorldQuiet = pcall(function()
				return require(script.Parent:FindFirstChild("WorldQuiet") :: any)
			end)
			if not okQ or type(WorldQuiet) ~= "table" then
				warn("[LobbyShowcase] WorldQuiet: " .. tostring(WorldQuiet))
				return
			end
			self.quiet = WorldQuiet.new({ fadeOut = Q.fadeOut, fadeIn = Q.fadeIn })
		end
		self.quiet:start()
	elseif self.quiet then
		self.quiet:stop(instant)
	end
end

function LobbyShowcase:start(): boolean
	if self.running then
		return true
	end
	self:_quiet(true) -- the world's sounds fade out while the scene builds
	local ok, built = pcall(self._build, self)
	if not ok or not built then
		if not ok then
			warn("[LobbyShowcase] build: " .. tostring(built))
		end
		self:_quiet(false)
		return false
	end
	if self.running then
		return true -- another start finished first while this one waited for the build
	end
	self.base = self:_spot() -- the lot may have streamed in better since the build
	self.folder.Parent = workspace
	self:_park()
	if self.fx then
		pcall(self.fx, self.car, self.look)
	end
	self:_hide(true)
	self.running = true
	self.locked, self.songT, self.slotK = false, 0, nil
	self.startAt = os.clock()
	self.restreamAt = os.clock() + (self.cfg.Spot.restream or 0)
	self.cuts = {}
	-- the first frame now: the camera is in place before the menu (and the loading screen's
	-- hand-off on MenuReady) shows anything
	self:_frame(0)
	RunService:BindToRenderStep(self.bindName, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local okF, err = pcall(self._frame, self, clamp(dt, 0, 1 / 15))
		if not okF and not self.warned then
			self.warned = true
			warn("[LobbyShowcase] " .. tostring(err))
		end
	end)
	return true
end

function LobbyShowcase:stop()
	if self.running then
		self.running = false
		pcall(RunService.UnbindFromRenderStep, RunService, self.bindName)
	end
	self.held = nil
	self:_hide(false)
	self:_quiet(false) -- the world's sounds fade back in
	if self.folder then
		self.folder.Parent = nil
	end
end

function LobbyShowcase:destroy()
	self:stop()
	self:_quiet(false, true)
	if self.folder then
		self.folder:Destroy()
	end
	self.folder, self.car, self.built = nil, nil, false
end

-- Tests: freeze on a shot (name or index into ShowcaseConfig.Shots) at progress u; nil resumes.
function LobbyShowcase:hold(shot: any, u: number?, reverse: boolean?)
	if shot == nil then
		self.held = nil
		return
	end
	local index = if type(shot) == "string" then shotIndex(self.cfg, shot) else shot
	if type(index) ~= "number" or not self.cfg.Shots[index] then
		return
	end
	self.held = { index = index, u = clamp(u or 0, 0, 1), reverse = reverse == true }
	if self.running then
		self:_frame(0)
	end
end

function LobbyShowcase:state(): any
	local s = self.slots and self.slotK and self.slots[self.slotK]
	local slots = {}
	for _, x in self.slots or {} do
		table.insert(slots, string.format("%s%s@%g+%g", self.cfg.Shots[x.index].name, if x.reverse then "(rev)" else "", x.start, x.beats))
	end
	return {
		running = self.running,
		shot = s and (self.cfg.Shots[s.index].name .. (if s.reverse then " (rev)" else "")),
		u = self.u,
		beat = self.beat,
		songT = self.songT,
		locked = self.locked,
		slots = slots,
		skipped = self.skipped,
		cuts = self.cuts,
		hidden = self.hider and self.hider:count() or 0,
		quiet = self.quiet and self.quiet:state() or nil,
		base = self.base,
		look = self.look,
	}
end

return LobbyShowcase
