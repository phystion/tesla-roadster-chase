-- The film's people by forward kinematics (Part1 = Part0 * C0 * Transform * C1^-1, welds the same way): edit mode doesn't move joints, so every pose is
-- worked out here. The REAL CineRig, CineCast, DriverPose and Config from Studio; CineClips from disk (a change is checked before its push). Nothing goes
-- in the place: a folder under CoreGui while it runs. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/rig_check.lua", true))()({ users = { 79943553 } })
-- seated: the stand-in friend (passenger) and each driver (the stand-in's look, the users given), seated as CineCast.seated does: fitScale, the hats-over-
-- the-roof scale, the room over them (rig.room, the new rule), then each clip played every 0.05 s with the director's lift limit: the highest point of
-- every part (box corners at 0.42, accessory handles at 0.375) against DriverPose.roofAt (the glass less its 0.05 margin) and |x| against the cabin's 2.7.
-- chief: CineCast.chief playing chiefPhone every 0.02 s: how much of the phone (from the shot's phoneFrom) and of the right hand is inside his torso, and
-- whether the phone lies flat on the jacket.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"

local AA = RS.Shared.AdminAbuse
local DriverPose = require(RS.Shared.DriverPose)
local Rig = require(AA.CineRig)
local Cast = require(AA.CineCast)
local Config = require(AA.Config)
local Clips = nil -- (loaded per run: opts.pre = true reads removed/pre_film_fixes, the version before the 11-06 fixes)
local NO_LIMIT = false -- opts.noLimit: no lift limit (as the director was before 11-06)

local function solve(rig: any, rootCF: CFrame): { [BasePart]: CFrame }
	local cf = { [rig.root] = rootCF }
	local links = {}
	for _, j in rig.joints do
		table.insert(links, { j.Part0, j.Part1, j.C0 * j.Transform, j.C1 })
	end
	for _, d in rig.model:GetDescendants() do
		if d:IsA("Weld") or d:IsA("ManualWeld") then
			table.insert(links, { d.Part0, d.Part1, d.C0, d.C1 })
		elseif d:IsA("RigidConstraint") and d.Attachment0 and d.Attachment1 then
			table.insert(links, { d.Attachment0.Parent, d.Attachment1.Parent, d.Attachment0.CFrame, d.Attachment1.CFrame })
		end
	end
	local changed = true
	while changed do
		changed = false
		for i = #links, 1, -1 do
			local l = links[i]
			local p0, p1 = l[1], l[2]
			if not p0 or not p1 then
				table.remove(links, i)
			else
				local a, b = cf[p0], cf[p1]
				if a and not b then
					cf[p1] = a * l[3] * l[4]:Inverse()
					table.remove(links, i)
					changed = true
				elseif b and not a then
					cf[p0] = b * l[4] * l[3]:Inverse()
					table.remove(links, i)
					changed = true
				elseif a and b then
					table.remove(links, i)
				end
			end
		end
	end
	return cf
end

local function corners(cf: CFrame, size: Vector3, f: number): { Vector3 }
	local h = size * f
	local out = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(out, cf:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
			end
		end
	end
	return out
end

local function isHandle(p: BasePart): boolean
	return p.Name == "Handle" and p.Parent ~= nil and p.Parent:IsA("Accessory")
end

-- seated as CineCast.seated, with its hats rule and the room rule done by FK
local function seat(model: Model, holder: Instance, passenger: boolean): any
	local rig = Rig.new(model, holder)
	local m = DriverPose.measure(model)
	local k = DriverPose.fitScale(m)
	if k < 1 then
		pcall(function()
			model:ScaleTo(k)
		end)
	end
	local function seatAt(scale: number): CFrame
		local c = DriverPose.rootIn(m, scale)
		return if passenger then CFrame.new(-c.X, c.Y, c.Z) * c.Rotation else c
	end
	rig.seat = seatAt(k)
	rig:setBase(DriverPose.pose(false, DriverPose.RECLINE, passenger))
	rig:play(nil, 0)
	local cfs = solve(rig, rig.seat)
	local hats = -math.huge
	for p, c in cfs do
		if isHandle(p) and not p:FindFirstChildOfClass("WrapLayer") then
			for _, q in corners(c, p.Size, 0.375) do
				hats = math.max(hats, q.Y)
			end
		end
	end
	rig.scale = k
	if hats > DriverPose.ROOF_Y then
		local k2 = math.clamp(k * (DriverPose.ROOF_Y - DriverPose.CUSHION_Y) / (hats - DriverPose.CUSHION_Y), 0.7, 1)
		pcall(function()
			model:ScaleTo(k2)
		end)
		rig.seat = seatAt(k2)
		rig.scale = k2
		rig:play(nil, 0)
		cfs = solve(rig, rig.seat)
	end
	local head = model:FindFirstChild("Head") :: BasePart
	local hc = cfs[head]
	local top = hc.Position.Y + head.Size.Y / 2
	for p, c in cfs do
		if isHandle(p) then
			for _, q in corners(c, p.Size, 0.375) do
				top = math.max(top, q.Y)
			end
		end
	end
	rig.headAt = hc.Position
	rig.restTop = top
	rig.room = math.max(0, DriverPose.roofAt(hc.Position.Z) - 0.1 - top)
	return rig
end

local function checkSeated(rig: any, clipNames: { string }): any
	local res = { room = math.floor(rig.room * 1000 + 0.5) / 1000, restTop = math.floor(rig.restTop * 1000 + 0.5) / 1000, scale = math.floor(rig.scale * 100 + 0.5) / 100, clips = {} }
	for _, name in clipNames do
		local clip = Clips[name]
		local worstRoof, roofPart, roofU = -math.huge, "", 0
		local worstSide, sidePart, sideU = -math.huge, "", 0
		local u = 0
		while u <= clip.len + 1e-6 do
			rig:play(clip, u)
			local off = rig.offset
			if off.Y > rig.room and not NO_LIMIT then
				off = CFrame.new(off.X, rig.room, off.Z)
			end
			local cfs = solve(rig, rig.seat * off)
			for p, c in cfs do
				if p ~= rig.root and p:IsA("BasePart") then
					local f = if isHandle(p) then 0.375 else 0.42
					for _, q in corners(c, p.Size, f) do
						-- only what's under the canopy counts against the roof (ahead of the windscreen's foot it's the dash)
						if q.Z > -3.6 and q.Z < 4.1 then
							local over = q.Y - DriverPose.roofAt(q.Z)
							if over > worstRoof then
								worstRoof, roofPart, roofU = over, p.Name, u
							end
						end
						local side = math.abs(q.X) - DriverPose.CABIN.x
						if side > worstSide then
							worstSide, sidePart, sideU = side, p.Name, u
						end
					end
				end
			end
			u += 0.05
		end
		res.clips[name] = string.format("roof %+.3f (%s at %.2f), side %+.3f (%s at %.2f)", worstRoof, roofPart, roofU, worstSide, sidePart, sideU)
	end
	return res
end

local function inside(cf: CFrame, size: Vector3, p: Vector3, shrink: number): boolean
	local l = cf:PointToObjectSpace(p)
	local h = size * 0.5 * shrink
	return math.abs(l.X) <= h.X and math.abs(l.Y) <= h.Y and math.abs(l.Z) <= h.Z
end

local function checkPhone(holder: Instance, phoneFrom: number): any
	local chief = Cast.chief(holder)
	if not chief then
		return "no chief"
	end
	local model = chief.model
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	local lower = model:FindFirstChild("LowerTorso") :: BasePart
	local hand = model:FindFirstChild("RightHand") :: BasePart
	local phone = chief.phone and chief.phone[1]
	local rows = {}
	local clip = Clips.chiefPhone
	local u = 0
	while u <= clip.len + 1e-6 do
		chief:play(clip, u)
		local cfs = solve(chief, CFrame.new(0, chief.standY, 0))
		local tc, lc = cfs[torso], cfs[lower]
		local function frac(part: BasePart): number
			local c = cfs[part]
			if not c then
				return -1
			end
			local n, hit = 0, 0
			for ix = -2, 2 do
				for iy = -4, 4 do
					for iz = -1, 1 do
						local q = c:PointToWorldSpace(Vector3.new(ix / 4 * part.Size.X * 0.5, iy / 8 * part.Size.Y * 0.5, iz * part.Size.Z * 0.5))
						n += 1
						if inside(tc, torso.Size, q, 0.92) or inside(lc, lower.Size, q, 0.92) then
							hit += 1
						end
					end
				end
			end
			return hit / n
		end
		local pf = if phone then frac(phone) else -1
		-- the phone's flat face against the jacket's front: the angle between their normals, and how far the phone's centre is off that face
		local flat = ""
		if phone and cfs[phone] then
			local pc = cfs[phone]
			local nPhone = pc.LookVector -- (its thin side is Z)
			local nTorso = -tc.LookVector -- (R15 faces -Z: the front face's outward normal is LookVector)
			local ang = math.deg(math.acos(math.clamp(math.abs(nPhone:Dot(tc.LookVector)), -1, 1)))
			local front = tc:PointToObjectSpace(pc.Position)
			flat = string.format("ang %.0f off-front %.2f", ang, -front.Z - torso.Size.Z / 2)
			local _ = nTorso
		end
		table.insert(rows, string.format("%.2f phone%s in %.2f hand in %.2f %s", u, if u >= phoneFrom then "(shown)" else "", pf, frac(hand), flat))
		u += 0.04
	end
	chief:destroy()
	return rows
end

local function run(opts)
	opts = opts or {}
	local url = if opts.pre then "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/removed/pre_film_fixes/CineClips.luau" else BASE .. "CineClips.luau"
	Clips = loadstring((string.gsub(HS:GetAsync(url, true), "\r", "")), "=CineClips")()
	NO_LIMIT = opts.noLimit == true
	local holder = Instance.new("Folder")
	holder.Name = "AA_RigCheck"
	holder.Parent = game:GetService("CoreGui")
	local out = { seated = {}, chief = nil }
	local ok, err = pcall(function()
		if opts.seated ~= false then
			local clips = opts.clips or { "driverFloat", "driverLand", "friendFloat", "friendLand", "friendWhoa" }
			local friendClips, driverClips = {}, {}
			for _, n in clips do
				table.insert(if string.sub(n, 1, 6) == "friend" then friendClips else driverClips, n)
			end
			local f = Rig.fromLook(Config.CastLooks.friend, Config.CastBody)
			if f then
				out.seated["friend (stand-in)"] = checkSeated(seat(f, holder, true), friendClips)
			end
			local d = Rig.fromLook(Config.CastLooks.friend, Config.CastBody)
			if d then
				out.seated["driver (stand-in's look)"] = checkSeated(seat(d, holder, false), driverClips)
			end
			for _, uid in opts.users or {} do
				local m = Rig.fromUser(uid)
				if m then
					out.seated["driver " .. uid] = checkSeated(seat(m, holder, false), driverClips)
					local m2 = Rig.fromUser(uid)
					if m2 then
						out.seated["friend " .. uid] = checkSeated(seat(m2, holder, true), friendClips)
					end
				end
			end
		end
		if opts.chief ~= false then
			out.chief = checkPhone(holder, opts.phoneFrom or 0.72)
		end
	end)
	holder:Destroy()
	if not ok then
		out.error = tostring(err)
	end
	return out
end

-- check(opts) runs the checks; check.seat / check.solve / check.load(pre) for a pose worked out by hand
return setmetatable({
	seat = seat,
	solve = solve,
	corners = corners,
	load = function(pre)
		local url = if pre then "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/removed/pre_film_fixes/CineClips.luau" else BASE .. "CineClips.luau"
		Clips = loadstring((string.gsub(HS:GetAsync(url, true), "\r", "")), "=CineClips")()
		return Clips
	end,
}, {
	__call = function(_, opts)
		return run(opts)
	end,
})
