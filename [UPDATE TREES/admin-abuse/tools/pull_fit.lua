-- The yoke pull (user 11-06: "closeup when driving we can see the player pull up the wheel and the car start to go up"): which shoulder and elbow
-- angles keep the driver's hands on the yoke as it slides PULL studs toward him along its own axis, by forward kinematics (tools/rig_check.lua's
-- seat and solve: the REAL CineRig, CineCast, DriverPose). Two bodies: the user's avatar and the stand-in. Edit mode, nothing in the place.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/pull_fit.lua", true))()({ waist = 2, pull = 0.3 })
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local check = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/rig_check.lua", true))()
local AA = RS.Shared.AdminAbuse
local Rig = require(AA.CineRig)
local Cast = require(AA.CineCast)

local YOKE_AXIS = (CFrame.Angles(math.rad(-20), 0, 0)).LookVector * -1 -- the yoke frame's +z (toward the driver) in the car's frame

-- fit(opts): opts.rows = { { waist, pull }, ... }: for each, the shoulder and elbow angles that put both hands (every body) at rest + pull along the
-- yoke's axis with the torso at that waist angle; returns the angles and the worst miss.
local function fit(opts)
	local holder = Instance.new("Folder")
	holder.Name = "PullFit"
	holder.Parent = CoreGui
	local fits = {}
	for _, b in { { "user", Rig.fromUser(opts.user or 79943553) }, { "stand-in", Cast.standIn() } } do
		if b[2] then
			table.insert(fits, { name = b[1], rig = check.seat(b[2], holder, false) })
		end
	end
	local function hands(rig, w, s, e)
		rig:play({ len = 1, tracks = {
			Waist = { { 0, w, 0, 0 } }, RightShoulder = { { 0, s, 0, 0 } }, LeftShoulder = { { 0, s, 0, 0 } },
			RightElbow = { { 0, e, 0, 0 } }, LeftElbow = { { 0, e, 0, 0 } },
		} }, 0)
		local cfs = check.solve(rig, rig.seat)
		return cfs[rig.model:FindFirstChild("RightHand")].Position, cfs[rig.model:FindFirstChild("LeftHand")].Position
	end
	for _, f in fits do
		f.r0, f.l0 = hands(f.rig, 0, 0, 0)
	end
	local rows = {}
	-- opts.paths = { { { waist, shoulder, elbow, pull }, { ... } }, ... }: the miss along each move, every 1/8 of the way (angles and pull together)
	for _, path in opts.paths or {} do
		local a, b = path[1], path[2]
		local misses = {}
		for i = 0, 8 do
			local u = i / 8
			local w, s, e, p = a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
			local worst = 0
			for _, f in fits do
				local r, l = hands(f.rig, w, s, e)
				worst = math.max(worst, (r - (f.r0 + YOKE_AXIS * p)).Magnitude, (l - (f.l0 + YOKE_AXIS * p)).Magnitude)
			end
			table.insert(misses, string.format("%.2f", worst))
		end
		table.insert(rows, string.format("path w%g s%g e%g p%g -> w%g s%g e%g p%g: %s", a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4], table.concat(misses, " ")))
	end
	for _, row in opts.rows do
		local w, p = row[1], row[2]
		local best = nil
		for s = -60, 40, 1 do
			for e = -20, 90, 1 do
				local worst = 0
				for _, f in fits do
					local r, l = hands(f.rig, w, s, e)
					worst = math.max(worst, (r - (f.r0 + YOKE_AXIS * p)).Magnitude, (l - (f.l0 + YOKE_AXIS * p)).Magnitude)
					if best and worst >= best.worst then
						break
					end
				end
				if not best or worst < best.worst then
					best = { s = s, e = e, worst = worst }
				end
			end
		end
		-- and how far the hands are from there with no arm angles at all
		local bare = 0
		for _, f in fits do
			local r, l = hands(f.rig, w, 0, 0)
			bare = math.max(bare, (r - (f.r0 + YOKE_AXIS * p)).Magnitude, (l - (f.l0 + YOKE_AXIS * p)).Magnitude)
		end
		table.insert(rows, string.format("waist %g pull %g: shoulder %d elbow %d, worst miss %.3f (no arm angles: %.3f)", w, p, best.s, best.e, best.worst, bare))
	end
	holder:Destroy()
	return rows
end

return function(opts)
	opts = opts or {}
	if opts.rows then
		return fit(opts)
	end
	local pull = opts.pull or 0.3
	local waistEnd = opts.waist or 2
	local waistSet = opts.waistSet or 11 -- driverSet's last Waist
	local holder = Instance.new("Folder")
	holder.Name = "PullFit"
	holder.Parent = CoreGui
	local out = { axis = { YOKE_AXIS.X, YOKE_AXIS.Y, YOKE_AXIS.Z }, bodies = {} }
	local bodies = {}
	local me = Rig.fromUser(opts.user or 79943553)
	if me then
		table.insert(bodies, { "user", me })
	end
	local si = Cast.standIn()
	if si then
		table.insert(bodies, { "stand-in", si })
	end
	local function hands(rig, w, s, e)
		local clip = {
			len = 1,
			tracks = {
				Waist = { { 0, w, 0, 0 } },
				RightShoulder = { { 0, s, 0, 0 } }, LeftShoulder = { { 0, s, 0, 0 } },
				RightElbow = { { 0, e, 0, 0 } }, LeftElbow = { { 0, e, 0, 0 } },
			},
		}
		rig:play(clip, 0)
		local cfs = check.solve(rig, rig.seat)
		local r, l = rig.model:FindFirstChild("RightHand"), rig.model:FindFirstChild("LeftHand")
		return cfs[r].Position, cfs[l].Position
	end
	local fits = {}
	for _, b in bodies do
		local rig = check.seat(b[2], holder, false)
		local r0, l0 = hands(rig, 0, 0, 0)
		local rSet, lSet = hands(rig, waistSet, 0, 0)
		local rT, lT = r0 + YOKE_AXIS * pull, l0 + YOKE_AXIS * pull
		table.insert(fits, { name = b[1], rig = rig, rT = rT, lT = lT })
		table.insert(out.bodies, {
			name = b[1], scale = rig.scale,
			rest = { r0.X, r0.Y, r0.Z }, setLean = (rSet - r0).Magnitude, setDelta = { rSet.X - r0.X, rSet.Y - r0.Y, rSet.Z - r0.Z },
		})
	end
	-- one pair of angles for every body: the least worst miss
	local best = nil
	for s = -50, 30, 2 do
		for e = -10, 80, 2 do
			local worst = 0
			for _, f in fits do
				local r, l = hands(f.rig, waistEnd, s, e)
				worst = math.max(worst, (r - f.rT).Magnitude, (l - f.lT).Magnitude)
			end
			if not best or worst < best.worst then
				best = { s = s, e = e, worst = worst }
			end
		end
	end
	out.best = best
	-- and the misses along the way (the pull eased in: angles and the yoke at the same fraction)
	if best then
		local path = {}
		for _, k in { 0.25, 0.5, 0.75, 1 } do
			local worst = 0
			for _, f in fits do
				local r, l = hands(f.rig, waistSet + (waistEnd - waistSet) * k, best.s * k, best.e * k)
				local r0, l0 = hands(f.rig, 0, 0, 0)
				worst = math.max(worst, (r - (r0 + YOKE_AXIS * pull * k)).Magnitude, (l - (l0 + YOKE_AXIS * pull * k)).Magnitude)
			end
			table.insert(path, string.format("%.2f: %.3f", k, worst))
		end
		out.path = path
	end
	holder:Destroy()
	return out
end
