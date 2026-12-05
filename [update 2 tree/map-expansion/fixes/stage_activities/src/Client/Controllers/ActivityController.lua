--!strict
-- Controllers/ActivityController (contract G2, 2026-11-23: [update 2 tree\map-expansion\reports\G2.md): the driver's side of
-- the THINGS TO DO WITH THE CAR (Shared/Activities). The server judges every run (Services/ActivityService); this client:
--   * follows the run from the server's "Activity" events (start, cp, ring, orb, hoop, touch, stroke, holed, hole, roll,
--     deck, pins, finish) and shows it (UI/ActivityHud: the panel, the next thing to reach, the end card);
--   * runs what only a client can: CAR GOLF's ball (Shared/ActivityKinds/Golf: maths against the world, reported as
--     "stroke" / "out" / "holed" with the server's clock), the ICE LANES' pins (Shared/ActivityKinds/Bowl: this client's own
--     loose pins, counted Settle s after the server's "deck", reported as "pins"), ZERO-G's orbs (drawn here: they are only
--     points in the row; taken ones hide during the run), the HOLO RUN's road (Shared/ActivityKinds/Holo: the pieces near
--     any car shown, the rest see-through);
--   * fills each place's board (parts tagged ActivityBoard: attribute ActivityBoard = the row's id) with its best times /
--     scores (the ActivityBoard function) while the camera is near, every BoardEvery s.
-- Nothing here starts, ends or pays a run; nothing moves the camera. Client-made parts live in workspace.ActivityLocal.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Activities = require(Shared:WaitForChild("Activities"))
local Rules = require(Shared:WaitForChild("ActivityRules"))
local KindsFolder = Shared:WaitForChild("ActivityKinds")
local Golf = require(KindsFolder:WaitForChild("Golf") :: any)
local Bowl = require(KindsFolder:WaitForChild("Bowl") :: any)
local Holo = require(KindsFolder:WaitForChild("Holo") :: any)
local RaceUIConfig = require(Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))
local UI = script.Parent.Parent:WaitForChild("UI")
local ActivityHud = require(UI:WaitForChild("ActivityHud") :: any)

local ActivityController = {}

local player = Players.LocalPlayer
local UP = Vector3.yAxis
local HALF = Vector3.new(3.7, 2.3, 7.7) -- the car's box (half sizes) the ball meets (tools/world_reach.lua's car)
local NEAR_SHOW = 600 -- client-drawn pieces (idle ball, pins, orbs) exist while the camera is this near
local FAR_DROP = 800 -- ... and go beyond this
local BOARD_NEAR = 260
local BOARD_EVERY = 30

ActivityController.debug = { events = 0, reports = {} :: { string }, last = nil :: any }

local run: any = nil
local localRoot: Folder? = nil

local function root(): Folder
	if localRoot and localRoot.Parent then
		return localRoot
	end
	local f = Instance.new("Folder")
	f.Name = "ActivityLocal"
	f.Parent = workspace
	localRoot = f
	return f
end

local function myCar(): Model?
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	return if car and car:IsA("Model") then car else nil
end

local function camPos(): Vector3?
	local cam = workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local function report(what: string, data: any)
	table.insert(ActivityController.debug.reports, what)
	if #ActivityController.debug.reports > 30 then
		table.remove(ActivityController.debug.reports, 1)
	end
	pcall(Net.send, "ActivityReport", what, data)
end

---------------------------------------------------------------------------------------------
-- The world as the golf ball sees it (sphere casts and rays; cars, characters and our own parts left out)
---------------------------------------------------------------------------------------------
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
pcall(function()
	(params :: any).RespectCanCollide = true
end)
local paramsAt = -math.huge
local function refreshParams()
	local now = os.clock()
	if now - paramsAt < 1 then
		return
	end
	paramsAt = now
	local ex: { Instance } = { root() }
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(ex, cars)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	params.FilterDescendantsInstances = ex
end
local WORLD = {
	sphere = function(o: Vector3, r: number, d: Vector3): (number?, Vector3?)
		local res = workspace:Spherecast(o, r, d, params)
		if res then
			return res.Distance, res.Normal
		end
		return nil, nil
	end,
	ray = function(o: Vector3, d: Vector3): (Vector3?, Vector3?)
		local res = workspace:Raycast(o, d, params)
		if res then
			return res.Position, res.Normal
		end
		return nil, nil
	end,
}

---------------------------------------------------------------------------------------------
-- Client-drawn pieces: golf balls (idle at hole 1's tee, live in a round), pins, orbs
---------------------------------------------------------------------------------------------
local function ballPart(name: string, d: number, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(d, d, d)
	p.Material = mat
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = mat ~= Enum.Material.Neon
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = root()
	return p
end

local shown: { [string]: any } = {} -- [row id] = what this client draws there now
local golf: any = { ball = nil, part = nil, pending = nil } -- my round's ball

local function showPlace(row: any)
	if shown[row.id] then
		return
	end
	local s: any = { kind = row.kind }
	if row.kind == "golf" then
		s.idle = ballPart("GolfBall", row.ball or 8, Color3.fromRGB(250, 250, 248), Enum.Material.SmoothPlastic)
		s.idle.CFrame = CFrame.new(Golf.teeOf(row.holes[1]))
	elseif row.kind == "bowl" then
		s.lanes = {}
		local f = Instance.new("Folder")
		f.Name = row.id .. "_Pins"
		f.Parent = root()
		s.folder = f
		for k, lane in row.lanes do
			s.lanes[k] = Bowl.build(f, row, lane)
		end
	elseif row.kind == "orbs" then
		s.orbs = {}
		for i, o in row.orbs do
			local p = ballPart("Orb" .. i, 7, Color3.fromRGB(90, 236, 255), Enum.Material.Neon)
			p.CFrame = CFrame.new(Rules.v3(o))
			p.Transparency = 0.15
			s.orbs[i] = p
		end
	else
		return
	end
	shown[row.id] = s
end

local function dropPlace(id: string)
	local s = shown[id]
	if not s then
		return
	end
	if run and run.id == id then
		return -- (never under a run)
	end
	if s.idle then
		s.idle:Destroy()
	end
	if s.lanes then
		for _, pins in s.lanes do
			Bowl.destroy(pins)
		end
	end
	if s.folder then
		s.folder:Destroy()
	end
	for _, p in s.orbs or {} do
		p:Destroy()
	end
	shown[id] = nil
end

local function nearPlaces()
	local cp = camPos()
	if not cp then
		return
	end
	for _, row in Activities.Places do
		if row.kind ~= "golf" and row.kind ~= "bowl" and row.kind ~= "orbs" then
			continue
		end
		local d = (Rules.v3(row.start.p) - cp).Magnitude
		if d <= NEAR_SHOW then
			showPlace(row)
		elseif d > FAR_DROP then
			dropPlace(row.id)
		end
	end
end

---------------------------------------------------------------------------------------------
-- The run
---------------------------------------------------------------------------------------------
local function bestText(row: any, res: any): string?
	if type(res) ~= "table" or not res.ok then
		return nil
	end
	local me = res.me or {}
	if res.kind == "time" then
		local ms = tonumber(me.ms)
		return if ms then RaceUIConfig.raceTime(ms / 1000) else nil
	end
	local sc = tonumber(me.score)
	if not sc then
		return nil
	end
	if row.kind == "pad" then
		if row.target then
			return ("%d PTS"):format(sc)
		end
		return if sc >= 2 then "+ RING" else "LANDED"
	elseif row.kind == "updraft" then
		return ("%d/%d"):format(sc, #row.rings + 1)
	end
	return tostring(sc)
end

local function fetchBest(r: any)
	task.spawn(function()
		local res = Net.invoke("ActivityBoard", r.id)
		if run == r then
			r.bestText = bestText(r.row, res)
		end
	end)
end

local function golfBallStart(r: any)
	local row = r.row
	local s = shown[row.id]
	if s and s.idle then
		s.idle.Transparency = 1
	end
	if golf.part then
		golf.part:Destroy()
	end
	golf.ball = Golf.new(Golf.teeOf(row.holes[r.hole]), (row.ball or 8) / 2)
	golf.part = ballPart("MyGolfBall", row.ball or 8, Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
	-- a band so the roll shows
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(0.6, (row.ball or 8) + 0.1, (row.ball or 8) + 0.1)
	band.Color = Color3.fromRGB(230, 60, 60)
	band.Material = Enum.Material.SmoothPlastic
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.CastShadow = false
	band.Parent = golf.part
	golf.pending = nil
end

local function golfEnd()
	if golf.part then
		golf.part:Destroy()
	end
	golf.ball, golf.part, golf.pending = nil, nil, nil
	for _, s in shown do
		if s.idle then
			s.idle.Transparency = 0
		end
	end
end

local function pinsOf(r: any, lane: number?): any
	local s = shown[r.id]
	return s and s.lanes and s.lanes[lane or r.lane or 1]
end

local function bowlRoll(r: any, lane: number)
	showPlace(r.row)
	local s = shown[r.id]
	for k, pins in (s and s.lanes) or {} do
		Bowl.stand(pins, k == lane)
	end
	r.lane = lane
	r.phase = "rolling"
	r.countAt = nil
end

local function bowlIdle(id: string, after: number)
	task.delay(after, function()
		if run and run.id == id then
			return
		end
		local s = shown[id]
		for _, pins in (s and s.lanes) or {} do
			Bowl.stand(pins, false)
		end
	end)
end

local function orbsReset(id: string)
	local s = shown[id]
	for _, p in (s and s.orbs) or {} do
		p.Transparency = 0.15
	end
end

local function onEvent(kind: string, data: any)
	ActivityController.debug.events += 1
	if type(kind) ~= "string" or type(data) ~= "table" then
		return
	end
	local row = Activities.byId[data.id]
	if not row then
		return
	end
	ActivityController.debug.last = { kind = kind, id = data.id }
	if kind == "start" then
		local r: any = {
			id = row.id, row = row, kind = row.kind, t0 = tonumber(data.t0) or workspace:GetServerTimeNow(),
			next = 1, got = 0, gotSet = {}, hole = 1, strokes = 0, total = 0, roll = 1, scores = {}, lane = tonumber(data.lane) or 1,
			phase = "rolling", bestText = if run and run.id == row.id then run.bestText else nil,
		}
		run = r
		if row.kind == "golf" then
			showPlace(row)
			golfBallStart(r)
		elseif row.kind == "bowl" then
			bowlRoll(r, r.lane)
		elseif row.kind == "orbs" then
			showPlace(row)
			orbsReset(row.id)
		end
		ActivityHud.show(r)
		if not r.bestText then
			fetchBest(r)
		end
		return
	end
	local r = run
	if not r or r.id ~= row.id then
		return
	end
	if kind == "cp" then
		r.next = (tonumber(data.index) or 0) + 1
		ActivityHud.pulse(1)
	elseif kind == "ring" or kind == "orb" then
		r.got = tonumber(data.got) or r.got
		r.gotSet[tonumber(data.index) or 0] = true
		if kind == "orb" then
			local s = shown[row.id]
			local p = s and s.orbs and s.orbs[tonumber(data.index) or 0]
			if p then
				p.Transparency = 1
			end
		end
		ActivityHud.pulse(1)
	elseif kind == "hoop" or kind == "touch" then
		ActivityHud.pulse(1, if kind == "touch" then "whoosh" else "cp")
	elseif kind == "stroke" then
		r.strokes = tonumber(data.n) or r.strokes
		ActivityHud.pulse(2, if data.out then "whoosh" else "cp")
	elseif kind == "holed" then
		r.strokes = tonumber(data.n) or r.strokes
		golf.pending = nil
		if golf.part then
			golf.part.Transparency = 1
		end
		ActivityHud.pulse(2, "finish")
	elseif kind == "hole" then
		r.hole = tonumber(data.hole) or (r.hole + 1)
		r.strokes = 0
		local total = 0
		for _, n in data.scores or {} do
			total += n
		end
		r.total = total
		if golf.ball then
			Golf.place(golf.ball, Golf.teeOf(row.holes[r.hole]))
			if golf.part then
				golf.part.Transparency = 0
			end
		end
		ActivityHud.pulse(1)
	elseif kind == "roll" then
		r.roll = tonumber(data.roll) or r.roll
		bowlRoll(r, tonumber(data.lane) or r.lane)
		ActivityHud.pulse(1)
	elseif kind == "deck" then
		r.phase = "deck"
		r.countAt = os.clock() + Activities.Kinds.bowl.Settle
	elseif kind == "pins" then
		r.scores = data.scores or r.scores
		r.phase = "ready"
		r.countAt = nil
		ActivityHud.pulse(2)
	elseif kind == "finish" then
		ActivityHud.result(data, row)
		if row.kind == "golf" then
			golfEnd()
		elseif row.kind == "bowl" then
			bowlIdle(row.id, 3)
		elseif row.kind == "orbs" then
			orbsReset(row.id)
		end
		run = nil
		-- (a circuit's next lap starts in the same breath: the panel stays if it does)
		task.delay(0.25, function()
			if not run then
				ActivityHud.hide()
			end
		end)
	end
end
ActivityController._onEvent = onEvent

---------------------------------------------------------------------------------------------
-- Every frame: the ball, the pin count, the next target
---------------------------------------------------------------------------------------------
local function targetOf(r: any, carPos: Vector3?): (Vector3?, boolean)
	local row = r.row
	if row.kind == "trial" then
		local n = #row.cps
		local idx = math.clamp(r.next or 1, 1, n)
		local g = row.cps[idx]
		local p = Rules.v3(g.box.p)
		return p + UP * 14, idx == n
	elseif row.kind == "orbs" then
		local best, bd = nil, math.huge
		for i, o in row.orbs do
			if not r.gotSet[i] then
				local q = Rules.v3(o)
				local d = if carPos then (q - carPos).Magnitude else 0
				if d < bd then
					best, bd = q, d
				end
			end
		end
		return if best then best + UP * 8 else nil, false
	elseif row.kind == "updraft" then
		for i, ring in row.rings do
			if not r.gotSet[i] then
				return Rules.v3(ring.c), false
			end
		end
		return Rules.v3(row.land.box.p) + UP * 8, true
	elseif row.kind == "pad" then
		local c = if row.target then Rules.v3(row.target.c) else Rules.v3(row.land.box.p)
		return c + UP * 8, false
	elseif row.kind == "golf" then
		local hole = row.holes[r.hole] or row.holes[1]
		local ball = golf.ball
		if ball and carPos and (ball.pos - carPos).Magnitude > 45 then
			return ball.pos + UP * 9, false
		end
		return Rules.v3(hole.cup.c) + UP * 14, true
	elseif row.kind == "bowl" then
		if r.phase == "ready" then
			local best, bd = nil, math.huge
			for _, lane in row.lanes do
				local q = Rules.v3(lane.start.box.p)
				local d = if carPos then (q - carPos).Magnitude else 0
				if d < bd then
					best, bd = q, d
				end
			end
			return best and best + UP * 6, false
		end
		return nil, false
	end
	return nil, false
end

local function stepRun(dt: number)
	local r = run
	if not r then
		return
	end
	local car = myCar()
	local ch = car and car.PrimaryPart
	local carPos = ch and ch.Position
	if r.kind == "golf" and golf.ball then
		refreshParams()
		local ball = golf.ball
		local now = workspace:GetServerTimeNow()
		if ch and not golf.pending then
			if Golf.touch(ball, ch.CFrame, ch.AssemblyLinearVelocity, HALF, os.clock()) then
				report("stroke", { hole = r.hole, at = ball.spot, t = now })
			end
		end
		Golf.step(ball, dt, WORLD)
		local hole = r.row.holes[r.hole]
		if hole and not golf.pending then
			local st = Golf.judge(ball, r.row, hole, dt)
			if st == "holed" then
				golf.pending = os.clock()
				report("holed", { hole = r.hole, at = ball.pos, t = now })
			elseif st == "out" then
				report("out", { hole = r.hole, t = now })
				Golf.place(ball, ball.spot)
			end
		end
		if golf.pending and os.clock() - golf.pending > 2.5 then
			-- (the server did not take it: the ball back where it was struck from)
			golf.pending = nil
			Golf.place(ball, ball.spot)
			if golf.part then
				golf.part.Transparency = 0
			end
		end
		if golf.part then
			local cf = CFrame.new(ball.pos) * ball.spin
			golf.part.CFrame = cf
			local band = golf.part:FindFirstChild("Band")
			if band and band:IsA("BasePart") then
				band.CFrame = cf
			end
		end
	elseif r.kind == "bowl" and r.phase == "deck" and r.countAt and os.clock() >= r.countAt then
		r.countAt = nil
		local pins = pinsOf(r, r.lane)
		local n = if pins then Bowl.count(pins) else 0
		report("pins", { roll = r.roll, down = n, t = workspace:GetServerTimeNow() })
	end
	r.target, r.targetFinish = targetOf(r, carPos)
end

---------------------------------------------------------------------------------------------
-- The holo road: shown round every car near the labs
---------------------------------------------------------------------------------------------
local holo: any = nil
local holoAcc = 0
local holoRows: { [string]: any } = {}
for _, row in Activities.Places do
	if row.holo then
		holoRows[row.id] = row
	end
end
local function stepHolo(dt: number)
	holoAcc += dt
	if holoAcc < 1 / 15 then
		return
	end
	local acc = holoAcc
	holoAcc = 0
	if not holo then
		holo = Holo.new(holoRows)
	end
	local cars = {}
	local folder = workspace:FindFirstChild("Cars")
	if folder then
		for _, m in folder:GetChildren() do
			local pp = m:IsA("Model") and m.PrimaryPart
			if pp then
				for _, row in holoRows do
					if (pp.Position - Rules.v3(row.start.p)).Magnitude < 1500 then
						table.insert(cars, pp.Position)
						break
					end
				end
			end
		end
	end
	Holo.update(holo, cars, acc)
end

---------------------------------------------------------------------------------------------
-- The boards
---------------------------------------------------------------------------------------------
local boards: { [BasePart]: { gui: SurfaceGui?, at: number, busy: boolean } } = {}

local function drawBoard(part: BasePart, row: any, res: any)
	local b = boards[part]
	if not b then
		return
	end
	if b.gui then
		b.gui:Destroy()
		b.gui = nil
	end
	if type(res) ~= "table" or not res.ok then
		return
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ActivityBoard_" .. row.id
	gui.Adornee = part
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.MaxDistance = BOARD_NEAR + 40
	gui.ResetOnSpawn = false
	local holder = Instance.new("Frame")
	holder.Name = "List"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromScale(0.06, 0.3)
	holder.Size = UDim2.fromScale(0.88, 0.66)
	holder.Parent = gui
	local lay = Instance.new("UIListLayout")
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0.02, 0)
	lay.Parent = holder
	local function line(i: number, left: string, right: string, color: Color3)
		local f = Instance.new("Frame")
		f.Name = "Line" .. i
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0.15)
		f.LayoutOrder = i
		f.Parent = holder
		for k, txt in { left, right } do
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(if k == 1 then 0.68 else 0.32, 1)
			t.Position = UDim2.fromScale(if k == 1 then 0 else 0.68, 0)
			t.Font = Enum.Font.GothamBold
			t.TextScaled = true
			t.TextColor3 = color
			t.TextXAlignment = if k == 1 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
			t.Text = txt
			t.Parent = f
		end
	end
	local function scoreText(v: any): string
		if res.kind == "time" then
			return RaceUIConfig.raceTime((tonumber(v) or 0) / 1000)
		end
		return bestText(row, { ok = true, kind = "score", me = { score = v } }) or tostring(v)
	end
	local n = 0
	for _, e in res.rows or {} do
		if n >= 5 then
			break
		end
		n += 1
		local v = if res.kind == "time" then e.ms else e.score
		line(n, ("%d  %s"):format(e.rank or n, string.upper(tostring(e.name or "PLAYER"))), scoreText(v), if n == 1 then RaceUIConfig.Color.record else Color3.fromRGB(236, 238, 242))
	end
	if n == 0 then
		line(1, "NO TIMES YET", "", Color3.fromRGB(176, 184, 196))
		n = 1
	end
	local me = res.me or {}
	local mine = if res.kind == "time" then me.ms else me.score
	if mine then
		line(6, "YOU", scoreText(mine), RaceUIConfig.Color.best)
	end
	gui.Parent = pg
	b.gui = gui
end

local function refreshBoards()
	local cp = camPos()
	if not cp then
		return
	end
	local now = os.clock()
	for part, b in boards do
		if not part.Parent then
			if b.gui then
				b.gui:Destroy()
			end
			boards[part] = nil
			continue
		end
		local near = (part.Position - cp).Magnitude <= BOARD_NEAR
		if near and not b.busy and now - b.at >= BOARD_EVERY then
			local id = part:GetAttribute("ActivityBoard")
			local row = type(id) == "string" and Activities.byId[id]
			if row then
				b.busy = true
				b.at = now
				task.spawn(function()
					local res = Net.invoke("ActivityBoard", row.id)
					b.busy = false
					if boards[part] == b then
						drawBoard(part, row, res)
					end
				end)
			end
		elseif not near and b.gui and (part.Position - cp).Magnitude > BOARD_NEAR + 200 then
			b.gui:Destroy()
			b.gui = nil
			b.at = -math.huge
		end
	end
end

local function watchBoards()
	local function add(inst: Instance)
		if inst:IsA("BasePart") and not boards[inst] then
			boards[inst] = { gui = nil, at = -math.huge, busy = false }
		end
	end
	for _, inst in CollectionService:GetTagged("ActivityBoard") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("ActivityBoard"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("ActivityBoard"):Connect(function(inst: Instance)
		local b = boards[inst :: any]
		if b and b.gui then
			b.gui:Destroy()
		end
		boards[inst :: any] = nil
	end)
end

---------------------------------------------------------------------------------------------
function ActivityController:Init() end

function ActivityController:Start()
	Net.listen("Activity", function(kind: any, data: any)
		local ok, err = pcall(onEvent, kind, data)
		if not ok then
			warn("[ActivityController] " .. tostring(err))
		end
	end)
	watchBoards()
	local slow = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local ok, err = pcall(stepRun, dt)
		if not ok then
			warn("[ActivityController] " .. tostring(err))
		end
		local ok2, err2 = pcall(stepHolo, dt)
		if not ok2 then
			warn("[ActivityController] holo: " .. tostring(err2))
		end
		slow += dt
		if slow >= 1 then
			slow = 0
			pcall(nearPlaces)
			pcall(refreshBoards)
		end
	end)
	-- the server's attribute Activity is nil between runs: a run lost on our side (a respawned client) hides the panel
	player:GetAttributeChangedSignal("Activity"):Connect(function()
		if player:GetAttribute("Activity") == nil and run then
			task.delay(1, function()
				if player:GetAttribute("Activity") == nil and run then
					run = nil
					golfEnd()
					ActivityHud.hide()
				end
			end)
		end
	end)
end

-- (checks) the run as this client follows it
function ActivityController.debugRun(): any
	return run
end

return ActivityController
