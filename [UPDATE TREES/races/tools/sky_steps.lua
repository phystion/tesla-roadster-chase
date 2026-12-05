-- tools/sky_steps.lua (sky agent): build one sky track from the PUSHED modules (a throwaway clone of Shared, so an
-- edit-mode require never caches the live modules) into workspace.RacePreview_sky, time it, count its parts, and
-- ray-scan the built road for joint steps: every road quad along the road at 5 lanes every 0.5 studs and across it
-- at its middle every 0.5 studs, each loop along 5 lanes, into and out of each loop. A step = two neighbouring
-- samples whose surface heights (along the road's normal, against a smooth reference) differ by more than 0.02.
-- A ray finding no surface inside the road = a hole. opts.keep: leave the model for a screenshot (delete it after!).
--   loadstring(HS:GetAsync(BASE .. "tools/sky_steps.lua", true))()("SkyLoop", { keep = true })
local CHS = game:GetService("ChangeHistoryService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local TAU = 2 * math.pi

return function(id: string, opts: any?)
	opts = opts or {}
	local out = {}
	CHS:SetWaypoint("Before sky step scan")
	local old = workspace:FindFirstChild("RacePreview_sky")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "RacePreview_sky"
	folder.Parent = workspace
	-- opts.src: the src files through the harness (no push needed; slow build times), else the pushed modules
	local clone = if opts.src then nil else RS.Shared:Clone()
	if clone then
		clone.Name = "SkyCheckShared"
		clone.Parent = SS
	end
	local ok, err = pcall(function()
		local TK, RT
		if clone then
			TK = require(clone.Race.TrackKit)
			RT = require(clone.Race.RaceTracks)
		else
			local HS = game:GetService("HttpService")
			local H = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/sky_harness.lua", true))()
			TK = H.load("ReplicatedStorage/Shared/Race/TrackKit")
			RT = H.load("ReplicatedStorage/Shared/Race/RaceTracks")
		end
		local track = RT.get(id)
		assert(track, "no track " .. id)
		local t0 = os.clock()
		local R = TK.resolve(track)
		local tRes = os.clock() - t0
		local m = TK.build(track, folder)
		local I = TK.internal(track)
		local sp = I.sp
		-- parts by group, lights, guis
		local groups, lights, guis, total = {}, 0, 0, 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				total += 1
				local top = d
				while top.Parent and top.Parent ~= m do
					top = top.Parent
				end
				groups[top.Name] = (groups[top.Name] or 0) + 1
				if d.CastShadow or d.CanTouch then
					table.insert(out, "PART RULE: " .. d:GetFullName() .. " CastShadow/CanTouch on")
				end
				if d.Material == Enum.Material.Neon then
					table.insert(out, "PART RULE: Neon " .. d:GetFullName())
				end
			elseif d:IsA("Light") then
				lights += 1
			elseif d:IsA("SurfaceGui") then
				guis += 1
				if d.MaxDistance <= 0 then
					table.insert(out, "PART RULE: SurfaceGui without MaxDistance " .. d:GetFullName())
				end
			end
		end
		local gl = {}
		for k, v in groups do
			table.insert(gl, k .. " " .. v)
		end
		table.sort(gl)
		table.insert(out, string.format("%s: %d parts (%s), %d lights, %d SurfaceGuis; resolve %.1f ms, build %s ms (resolve + parts + parenting)",
			id, total, table.concat(gl, ", "), lights, guis, tRes * 1000, tostring(m:GetAttribute("BuildMs"))))
		-- the scan
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { m }
		params.RespectCanCollide = true
		local maxStep, steps, holes, samples, over = 0, {}, 0, 0, 0
		local maxAt = ""
		local function surf(p: Vector3, n: Vector3): number?
			samples += 1
			local hit = workspace:Raycast(p + n * 4, -n * 8, params)
			if not hit then
				return nil
			end
			return (hit.Position - p):Dot(n)
		end
		local function compare(prev: number?, cur: number?, where: string)
			if prev and cur then
				local d = math.abs(cur - prev)
				if d > maxStep then
					maxStep, maxAt = d, where
				end
				if d > 0.02 then
					over += 1
					if #steps < 12 then
						table.insert(steps, string.format("%.3f at %s", d, where))
					end
				end
			end
		end
		local st = sp.stations
		local lanes = { 0.06, 0.25, 0.5, 0.75, 0.94 }
		-- (1) holes: every 0.5-stud cell's MIDDLE along 5 lanes (never exactly on a seam, where an edge-on ray can slip
		-- between two parts that do touch)
		-- (2) steps: point pairs 0.05 either side of every seam (section joints between quads; the box / wedge seams of
		-- turn trapezoids and taper quads; the diagonal of twisted quads), measured along the surface normal: a real
		-- step shows whole there, while the smooth slope adds at most a few thousandths over 0.1 studs
		local function pair(p: Vector3, dir: Vector3, n: Vector3, where: string)
			local e1 = surf(p - dir * 0.05, n)
			local e2 = surf(p + dir * 0.05, n)
			if e1 == nil or e2 == nil then
				holes += 1
				if #steps < 12 then
					table.insert(steps, "HOLE at " .. where)
				end
				return
			end
			compare(e1, e2, where)
		end
		for i = 1, #st - 1 do
			local a, b = st[i], st[i + 1]
			if b.q ~= "road" then
				continue
			end
			local A, B = a.p - a.r * (a.w / 2), a.p + a.r * (a.w / 2)
			local C, D = b.p - b.r * (b.w / 2), b.p + b.r * (b.w / 2)
			local n = (a.u + b.u).Unit
			local len = (b.p - a.p).Magnitude
			local nu = math.max(1, math.ceil(len / 0.5))
			local fwd = (b.p - a.p).Unit
			for _, v in lanes do
				local P0, P1 = A:Lerp(B, v), C:Lerp(D, v)
				for k = 0, nu - 1 do
					if surf(P0:Lerp(P1, (k + 0.5) / nu), n) == nil then
						holes += 1
						if #steps < 12 then
							table.insert(steps, string.format("HOLE at s %.1f lane %.2f", a.s + len * (k + 0.5) / nu, v))
						end
					end
				end
				-- the section joint at the quad's start (a road quad before it shares it)
				local prevQ = st[i - 1] and st[i].q
				if i > 1 and prevQ == "road" then
					pair(P0, fwd, n, string.format("joint s %.1f lane %.2f", a.s, v))
				end
			end
			-- seams inside the quad, crossed at 9 points along it: the seams run along the road (trapezoids) or
			-- across it (tapers), so cross in both directions; the diagonal A-D of a twisted quad too
			local across = (B - A).Unit
			for k = 1, 9 do
				local u = k / 10
				local L0, L1 = A:Lerp(C, u), B:Lerp(D, u)
				for _, v in { 0.02, 0.08, 0.15, 0.3, 0.5, 0.7, 0.85, 0.92, 0.98 } do
					pair(L0:Lerp(L1, v), across, n, string.format("in-quad s %.1f lane %.2f (across)", a.s + len * u, v))
				end
				local Dg = A:Lerp(D, u)
				pair(Dg, across, n, string.format("diagonal s %.1f", a.s + len * u))
			end
		end
		-- loops: along 5 lanes, from 6 studs before the entry to 6 after the exit
		for _, f in R.features do
			if f.kind == "Loop" then
				local cf = f.cf
				local Rr, W, shift, side = f.r or 36, f.w or 28, f.shift or 34, f.side or 1
				local right, look, up0 = cf.RightVector * side, cf.LookVector, cf.UpVector
				local function P(phi: number): Vector3
					if phi < 0 then
						return cf.Position + look * (Rr * phi)
					elseif phi > TAU then
						return cf.Position + right * shift + look * (Rr * (phi - TAU))
					end
					return cf.Position + right * (shift * (phi - math.sin(phi)) / TAU) + up0 * (Rr * (1 - math.cos(phi))) + look * (Rr * math.sin(phi))
				end
				local function nrm(phi: number): Vector3
					if phi < 0 or phi > TAU then
						return up0
					end
					return (up0 * math.cos(phi) - look * math.sin(phi)).Unit
				end
				-- the loop's piece joints (pieces square to the loop: seg 60), entry and exit, at 5 lanes
				local seg = f.seg or 60
				for j = 0, seg do
					local phi = TAU * j / seg
					local p0 = P(phi)
					local t = (P(phi + 0.002) - P(phi - 0.002)).Unit
					local n = nrm(phi)
					local r = t:Cross(n).Unit
					for _, v in { -0.4, -0.2, 0, 0.2, 0.4 } do
						pair(p0 + r * (v * W), t, n, string.format("loop joint %d lane %.1f", j, v))
					end
				end
			end
		end
		table.insert(out, string.format("joint scan: %d rays, largest difference across a seam %.4f studs (%s), %d over 0.02, %d holes%s",
			samples, maxStep, maxAt, over, holes, if #steps > 0 then (" -> " .. table.concat(steps, "; ")) else ""))
		if opts.keep then
			_G.SkyKeep = { model = m, focus = R.focus, bmin = R.bounds.min, bmax = R.bounds.max }
		end
	end)
	if clone then
		clone:Destroy()
	end
	if not (ok and opts.keep) then
		folder:Destroy()
	end
	CHS:SetWaypoint("Sky step scan done")
	if not ok then
		table.insert(out, "ERROR " .. tostring(err))
	end
	return table.concat(out, "\n")
end
