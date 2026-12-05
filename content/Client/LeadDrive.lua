--!nonstrict
-- LeadDrive (content bot, CONTENT PLACE ONLY): the car in front while you record (Takes' LEAD). User:
-- "for the lead the car needs to pretty much always be directly in front of your car, and do the same
-- route. maybe not same exact 1;1 movement but same route and he does turns first too".
--   Live (REC): nobody knows yet where you'll drive, so it sits on the path you're on NOW: your car
--   carried on along an arc at your heading and turn rate (smoothed; straight in the air) for its gap,
--   so it is right in front of you and is already into a turn as you turn. PLAY (Takes) puts it on the
--   path you really drove instead (it reaches every turn first), with these same numbers.
--   The gap (ContentConfig.LeadGap bumper to bumper) swells and shrinks by LeadPath.GapVar and it drives
--   up to LeadPath.SideVar off your line (two slow waves each: its own pace and line, not yours 1:1);
--   where a traffic car would be in its way it closes up on you (down to LeadPath.MinGap).
--   A Roadster (LeadRig's build, this client only) put where it is every step, nothing simulated: it
--   touches nothing (ghost), its wheels roll at your speed, its jets and engine follow your BOOST and gas.
--   (It used to be a car of its own on the Ring in a clear lane, ~14 studs ahead, weaving its own way.)
-- API: LeadDrive.start(controllers, k, attrs) -> boolean (false: no car of yours)
--      LeadDrive.step(dt)   every PostSimulation while it runs (Takes: before the take is captured)
--      LeadDrive.stop()     LeadDrive.model() -> Model?   LeadDrive.input() -> { axis, boost }
--      LeadDrive.ghost(model)   no collisions or touches (PLAY's car in front too)
--      LeadDrive.gapAt(t) / sideAt(t) -> its gap (centre to centre) / offset (+ right) t s into a take
--      LeadDrive.clearOf(cars, pos, fwd) -> no traffic car (Traffic.query's list) in a car box there
--      LeadDrive.arcPoint(pos, heading, kappa, dist) -> (point, heading) along an arc (+ kappa = left)
--      LeadDrive.debug -> { gap, kappa, v }
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CC = require(ReplicatedStorage:WaitForChild("ContentBot"):WaitForChild("ContentConfig"))
local Traffic = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Traffic"))
local LeadRig = require(script.Parent:WaitForChild("LeadRig"))
local Planner = require(script.Parent:WaitForChild("Planner"))

local LP = CC.LeadPath
local HL, HW = Planner.EGO_HL, Planner.EGO_HW

local LeadDrive = {}
LeadDrive.debug = {}

local ctl: any = nil
local cur: any = nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function myCar(): Model?
	return ctl and ctl.Drive and ctl.Drive.getCar()
end

function LeadDrive.ghost(model: Model)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
		end
	end
end

local TAU = 2 * math.pi
-- (two waves each, unrelated periods: no visible repeat)
function LeadDrive.gapAt(t: number): number
	return CC.LeadGap + 2 * HL + LP.GapVar * (0.7 * math.sin(TAU * t / LP.GapPeriod) + 0.3 * math.sin(TAU * t / (LP.GapPeriod * 0.43) + 2.1))
end

function LeadDrive.sideAt(t: number): number
	return LP.SideVar * (0.7 * math.sin(TAU * t / LP.SidePeriod + 0.6) + 0.3 * math.sin(TAU * t / (LP.SidePeriod * 0.39) + 1.7))
end

-- two car boxes on the ground (centre, flat unit forward, half width, half length) overlap?
local function boxesMeet(c1: Vector3, f1: Vector3, hw1: number, hl1: number, c2: Vector3, f2: Vector3, hw2: number, hl2: number): boolean
	local r1 = Vector3.new(-f1.Z, 0, f1.X)
	local r2 = Vector3.new(-f2.Z, 0, f2.X)
	local d = Vector3.new(c2.X - c1.X, 0, c2.Z - c1.Z)
	for _, ax in { f1, r1, f2, r2 } do
		local a = math.abs(f1:Dot(ax)) * hl1 + math.abs(r1:Dot(ax)) * hw1
		local b = math.abs(f2:Dot(ax)) * hl2 + math.abs(r2:Dot(ax)) * hw2
		if math.abs(d:Dot(ax)) > a + b then
			return false
		end
	end
	return true
end

function LeadDrive.clearOf(cars: any, pos: Vector3, fwd: Vector3): boolean
	for _, q in cars or {} do
		local cf = q.cf
		if cf and math.abs(cf.Position.Y - pos.Y) < 8 then
			local look = cf.LookVector
			local f2 = Vector3.new(look.X, 0, look.Z)
			if f2.Magnitude > 1e-3 then
				local car = q.car or {}
				if boxesMeet(pos, fwd, HW + LP.Margin, HL + LP.Margin, cf.Position, f2.Unit, (car.width or 7) / 2, (car.length or 16) / 2) then
					return false
				end
			end
		end
	end
	return true
end

-- dist studs on along an arc from pos heading `head` (flat unit), turning kappa radians a stud (+ left)
function LeadDrive.arcPoint(pos: Vector3, head: Vector3, kappa: number, dist: number): (Vector3, Vector3)
	local left = Vector3.new(head.Z, 0, -head.X)
	local th = kappa * dist
	local along, across
	if math.abs(th) < 1e-3 then
		along, across = dist, kappa * dist * dist / 2
	else
		along, across = math.sin(th) / kappa, (1 - math.cos(th)) / kappa
	end
	return pos + head * along + left * across, head * math.cos(th) + left * math.sin(th)
end

-- every assembly of the rig but the chassis's and where it sits on the chassis as built; the wheels with
-- their spin axis (in their own frame) and radius
local function restPose(model: Model, ch: BasePart): ({ BasePart }, { CFrame }, { [number]: any })
	local parts, rest, wheels = {}, {}, {}
	local seen = { [ch.AssemblyRootPart or ch] = true }
	local wf = model:FindFirstChild("Wheels")
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Massless then
			local r = p.AssemblyRootPart
			if r and not seen[r] and r:IsDescendantOf(model) then
				seen[r] = true
				table.insert(parts, r)
				table.insert(rest, ch.CFrame:ToObjectSpace(r.CFrame))
				if wf and r.Parent == wf then
					wheels[#parts] = { axis = r.CFrame:VectorToObjectSpace(ch.CFrame.RightVector).Unit, r = r.Size.Y / 2, angle = 0 }
				end
			end
		end
	end
	return parts, rest, wheels
end

-- where it goes now: on your path, its gap ahead (closer where a traffic car would be in its way)
local function target(c: any, dt: number): (Vector3?, Vector3?, number)
	local car = myCar()
	local mch = car and car.PrimaryPart
	if not mch then
		return nil, nil, 0
	end
	local vel = mch.AssemblyLinearVelocity
	local flatV = Vector3.new(vel.X, 0, vel.Z)
	local look = mch.CFrame.LookVector
	local flatL = Vector3.new(look.X, 0, look.Z)
	flatL = if flatL.Magnitude > 1e-3 then flatL.Unit else Vector3.new(0, 0, -1)
	-- your heading: the way you move whenever you're moving (a slide, a flip, a spin: the nose points
	-- anywhere then; going by the nose put it behind you mid back flip), else the nose
	local speed = flatV.Magnitude
	local head = if speed > 12 then flatV.Unit else flatL
	local v = if speed > 12 then speed else math.max(flatV:Dot(flatL), 0)
	-- your turn rate, smoothed; none in the air (a flip's spin is not a turn)
	local sim = ctl.Drive.sim()
	local arc = sim and sim.arcade
	local grounded = arc == nil or (arc.grounded and not arc.flipping)
	local yaw = if grounded then mch.AssemblyAngularVelocity.Y else 0
	c.yaw += (yaw - c.yaw) * math.min(1, dt * LP.TurnEase)
	local kappa = if v > 5 then math.clamp(c.yaw / v, -LP.MaxCurve, LP.MaxCurve) else 0
	c.kappa = kappa
	-- the gap it wants now, closer while a traffic car would be in its way there
	c.t += dt
	local want = LeadDrive.gapAt(c.t)
	local tp = ctl.Traffic and ctl.Traffic.plan()
	if tp then
		-- (traffic where it is now: the take's scene clock while recording, Takes' patch of Traffic.query)
		local ok, cars = pcall(Traffic.query, tp, LeadDrive.arcPoint(mch.Position, head, kappa, want / 2), want / 2 + 30, workspace:GetServerTimeNow())
		if ok and type(cars) == "table" then
			local minG = LP.MinGap + 2 * HL
			local g = want
			while g > minG do
				local p, h = LeadDrive.arcPoint(mch.Position, head, kappa, g)
				if LeadDrive.clearOf(cars, p, h) then
					break
				end
				g -= 4
			end
			want = math.max(g, minG)
		end
	end
	c.gap += math.clamp(want - c.gap, -LP.GapRate * dt, LP.GapRate * dt)
	local pos, h = LeadDrive.arcPoint(mch.Position, head, kappa, c.gap)
	pos += Vector3.new(-h.Z, 0, h.X) * LeadDrive.sideAt(c.t)
	return pos, h, math.max(v, 0)
end

local function build(pos: Vector3, head: Vector3, v: number, k: number, attrs: any)
	local ride = attrs.RideHeight or 1.85
	local rig = LeadRig.new(CFrame.lookAt(pos, pos + head) + Vector3.new(0, ride + 0.4, 0), head * v, attrs)
	local model = rig.model
	LeadDrive.ghost(model)
	local ch = model.PrimaryPart
	local parts, rest, wheels = restPose(model, ch)
	-- the chassis's height over the road: its wheels' bottoms on it
	local lift, n = 0, 0
	for i, w in wheels do
		lift += w.r - rest[i].Position.Y
		n += 1
	end
	cur = {
		rig = rig, model = model, ch = ch, k = k, t = 0, yaw = 0, kappa = 0, gap = LeadDrive.gapAt(0), v = v,
		parts = parts, rest = rest, wheels = wheels, nWheels = n, lift = if n > 0 then lift / n else ride + 0.4,
		axis = 1, boost = false, up = Vector3.yAxis, look = nil,
	}
	local skip = { workspace.CurrentCamera }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	params.FilterDescendantsInstances = skip
end

function LeadDrive.start(controllers: any, k: number?, attrs: { [string]: any }): boolean
	ctl = controllers
	if cur then
		return true
	end
	local car = myCar()
	if not car or not car.PrimaryPart then
		return false
	end
	local probe = { t = 0, yaw = 0, gap = LeadDrive.gapAt(0) }
	local pos, head, v = target(probe, 0)
	if not pos then
		return false
	end
	build(pos, head, v, k or 1, attrs)
	return true
end

function LeadDrive.step(dt: number)
	local c = cur
	if not c then
		return
	end
	if not c.model.Parent or not c.ch.Parent then
		LeadDrive.stop()
		return
	end
	dt = math.clamp(dt, 0, 0.1)
	local pos, head, v = target(c, dt)
	if not pos then
		return -- (no car of yours this step: it stays where it is)
	end
	c.v = v
	-- on the ground there (its up along the ground, eased), nose along your heading there
	local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
	local up = c.up:Lerp(if hit then hit.Normal else Vector3.yAxis, math.min(1, dt * 12))
	up = if up.Magnitude > 1e-3 then up.Unit else Vector3.yAxis
	c.up = up
	local look = head - up * head:Dot(up)
	look = if look.Magnitude > 1e-3 then look.Unit else head
	local side = look:Cross(up)
	local y = if hit then hit.Position.Y else pos.Y
	local cf = CFrame.fromMatrix(Vector3.new(pos.X, y + c.lift, pos.Z), side, up)
	local yaw = if c.look and dt > 0 then math.atan2(c.look:Cross(look):Dot(up), c.look:Dot(look)) / dt else 0
	c.look = look
	local w = up * yaw
	local v3 = look * v
	c.ch.CFrame = cf
	c.ch.AssemblyLinearVelocity = v3
	c.ch.AssemblyAngularVelocity = w
	for i, part in c.parts do
		local rel = c.rest[i]
		local wh = c.wheels[i]
		if wh then
			wh.angle = (wh.angle - v / wh.r * dt) % (2 * math.pi)
			rel = rel * CFrame.fromAxisAngle(wh.axis, wh.angle)
		end
		part.CFrame = cf * rel
		part.AssemblyLinearVelocity = v3
		part.AssemblyAngularVelocity = if wh then w + side * (-v / wh.r) else w
	end
	-- seen and heard like another player's car, with your BOOST and gas
	local st = ctl.Drive.state()
	c.boost = st.boostActive == true
	c.axis = st.pedal or 1
	local load = if c.axis > 0.25 then 1 else 0
	if c.model:GetAttribute("EngineLoad") ~= load then
		c.model:SetAttribute("EngineLoad", load)
	end
	if c.model:GetAttribute("BoostActive") ~= c.boost then
		c.model:SetAttribute("BoostActive", c.boost)
	end
	LeadDrive.debug = { gap = c.gap, kappa = c.kappa, v = v, pos = cf.Position }
end

function LeadDrive.stop()
	local c = cur
	cur = nil
	if c then
		c.rig:destroy()
	end
end

function LeadDrive.model(): Model?
	return if cur and cur.model.Parent then cur.model else nil
end

function LeadDrive.input(): any
	return { axis = if cur then cur.axis else 0, boost = cur ~= nil and cur.boost == true }
end

return LeadDrive
