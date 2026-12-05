--!nonstrict
-- AChassis/WallFaces: which faces of a building the car can wall-ride, and where (2026-10-23).
-- AChassis/WallRide reads them on the client; build/map/ridewalls.lua runs the same analysis
-- in edit mode and stores the result on each "RideWall" building (attribute RideFaces, JSON in
-- the building's pivot space, so a building moved by hand keeps its faces; with streaming on,
-- the client may not have every part of a building, the edit-mode result does). A building
-- without the attribute is analysed on the client (WallFaces.analyse, yielding as it goes).
--
-- A side of the box round the building's collidable parts (in the yaw frame of its pivot; props
-- don't count) is scanned from outside by rays on a ScanStep grid. A face is the best stretch of it
-- on one ride plane (2026-11-02, user: "some buildings in cities cant be climbed too which they should
-- all be able to be. Esepecially now the flat sided buildings that cant be currently climbed"; until
-- then a side was one face on the side's OUTERMOST point, so a flat wall with corner trim, a sign or a
-- pole 3+ studs proud of it, 173 of 680 sides, had no face at all): nothing on the stretch stands proud
-- of the plane as far up as it is ridden (plinths are rolled over, and the quarter-pipe passes over
-- what stands low down: steps, planters), its bulk (median depth) sits at most MaxGap behind the plane (else the car would ride
-- visibly in the air in front of it), at least MinCover of it is within MaxGap of the plane (above the
-- quarter-pipe: recessed shopfronts and arcades under it don't matter). Its ride height ends at the
-- first row above the pipe where less than RowCover is near the plane: a tower stepping back, a lower
-- annex. A thin box swept up the plane finds what the rows missed (a thin eave, a belt course, the
-- deck over a viaduct's skirt: a car's nose stops dead on those). What is left of the side either
-- way gets its own face (up to MaxSideFaces): an L-shaped
-- building, the wall either side of a garage door. Not a face: a ride ending under something proud
-- (a balcony across it: the car would run into it), a stretch with something right in front of it
-- (the stunt pieces before a wall's backing). LowHeight..MinFaceHeight tall: a low face (a house's
-- lower storey), its pipe as tight as a terrain bank's. Building attributes: RideDoors = true: no face
-- over a gap in the wall's lowest DoorHeight (the tuning shop's door: a car must be able to drive in);
-- RideOnly = a world direction: only the side facing it (a tunnel's wall: never its inside).
-- API: WallFaces.analyse(inst, B, opts?) -> { faces = { face }, pivot } ?
--        B = DriveConfig.AChassis.BuildingRide; opts.yieldEvery = rays between task.wait()s;
--        opts.log = function(side, ...) called with what is tried (tests)
--        face (pivot space): c = centre of its base line on the ride plane, n = outward
--        normal, hw = half width, H = ride height above c, gap, cover, low, rideable, why
--        (a side with no face: one entry, rideable false, why)
--      WallFaces.encode(result) -> string (rideable faces only)
--      WallFaces.decode(inst, text?) -> { worldFace }?  (nil when the attribute is missing / bad)
--        worldFace: P (base centre, world), n, t (along the face), hw, yBot, yTop, inst
--      WallFaces.terrainFace(H, n0, yBase, T) -> worldFace?, why?, rays  (a steep Terrain bank
--        round hit point H; T = BuildingRide.Terrain; see the section at the end)
--      WallFaces.climbable(inst, normal) -> bool ; WallFaces.wallFace(H, n0, yBase, T) -> the same as
--        terrainFace, for any wall of parts (T = BuildingRide.Walls; the last section)
--      WallFaces.extendTop(face, T): a stored face's yTop up to where its wall really ends

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local WallFaces = {}
WallFaces.ATTR = "RideFaces"
WallFaces.VERSION = 1

local Y = Vector3.yAxis

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude < 1e-4 then Vector3.new(0, 0, -1) else f.Unit
end

local function breakable(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, "Breakable") then
			return true
		end
		cur = cur.Parent
	end
	return false
end

local function stuntPiece(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, "Stick") or CollectionService:HasTag(cur, "Ramp") then
			return true
		end
		cur = cur.Parent
	end
	return false
end

WallFaces.stuntPiece = stuntPiece

-- what a face is measured against: what is solid, not the props on it (they get run over)
local function collidables(inst: Instance): { BasePart }
	local list = {}
	if inst:IsA("BasePart") then
		if inst.CanCollide then
			table.insert(list, inst)
		end
		return list
	end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and not breakable(d) then
			table.insert(list, d)
		end
	end
	return list
end

function WallFaces.pivot(inst: Instance): CFrame
	return if inst:IsA("BasePart") then inst.CFrame else (inst :: Model):GetPivot()
end

-- the ground in front of a face (props and cars skipped)
local function groundAt(inst: Instance, from: Vector3, depth: number): number?
	local ignore = { inst }
	for _, n in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	for _ = 1, 5 do
		params.FilterDescendantsInstances = ignore
		local res = workspace:Raycast(from, Vector3.new(0, -depth, 0), params)
		if not res then
			return nil
		end
		if breakable(res.Instance) or res.Normal.Y < 0.6 then
			table.insert(ignore, res.Instance)
		else
			return res.Position.Y
		end
	end
	return nil
end

-- How far the quarter-pipe's surface stands in front of the wall, h studs above its foot.
local function pipeOut(h: number, R: number): number
	if h >= R then
		return 0
	end
	local a = R - math.max(h, 0)
	return R - math.sqrt(math.max(R * R - a * a, 0))
end

function WallFaces.analyse(inst: Instance, B, opts: any?)
	local list = collidables(inst)
	if #list == 0 then
		return nil
	end
	local yieldEvery = opts and opts.yieldEvery
	local step = (opts and opts.step) or B.ScanStep
	local pivot = WallFaces.pivot(inst)
	local look = flat(pivot.LookVector)
	local frame = CFrame.lookAt(pivot.Position, pivot.Position + look) -- yaw only
	local huge = math.huge
	local mn = Vector3.new(huge, huge, huge)
	local mx = -mn
	for _, p in list do
		local h = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local l = frame:PointToObjectSpace(p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
					mn = mn:Min(l)
					mx = mx:Max(l)
				end
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local sides = {
		{ n = Vector3.new(1, 0, 0), t = Vector3.new(0, 0, 1), out = mx.X, t0 = mn.Z, t1 = mx.Z, depth = mx.X - mn.X, name = "+X" },
		{ n = Vector3.new(-1, 0, 0), t = Vector3.new(0, 0, -1), out = -mn.X, t0 = -mx.Z, t1 = -mn.Z, depth = mx.X - mn.X, name = "-X" },
		{ n = Vector3.new(0, 0, 1), t = Vector3.new(-1, 0, 0), out = mx.Z, t0 = -mx.X, t1 = -mn.X, depth = mx.Z - mn.Z, name = "+Z" },
		{ n = Vector3.new(0, 0, -1), t = Vector3.new(1, 0, 0), out = -mn.Z, t0 = mn.X, t1 = mx.X, depth = mx.Z - mn.Z, name = "-Z" },
	}
	local height = mx.Y - mn.Y
	local rays = 0
	local faces = {}
	local sweepIgnore = { workspace.Terrain }
	for _, n in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
		local c = workspace:FindFirstChild(n)
		if c then
			table.insert(sweepIgnore, c)
		end
	end
	local sweepParams = RaycastParams.new()
	sweepParams.FilterType = Enum.RaycastFilterType.Exclude
	sweepParams.FilterDescendantsInstances = sweepIgnore
	sweepParams.RespectCanCollide = true
	sweepParams.IgnoreWater = true
	local doors = inst:GetAttribute("RideDoors") == true
	local only = inst:GetAttribute("RideOnly")
	for _, sd in sides do
		if typeof(only) == "Vector3" and frame:VectorToWorldSpace(sd.n):Dot(only) < 0.7 then
			continue
		end
		local width = sd.t1 - sd.t0
		local cols = math.clamp(math.floor(width / step), 4, 28)
		local rows = math.clamp(math.floor(height / step), 6, 48)
		local rowH = (height - 1) / rows
		local cellW = (width - 2) / cols
		local dirW = frame:VectorToWorldSpace(-sd.n) * (6 + sd.depth)
		local depthAt = table.create(rows)
		local function rowY(j: number): number
			return mn.Y + 0.5 + (j - 0.5) * rowH
		end
		for j = 1, rows do
			local y = rowY(j)
			local row = {}
			for i = 1, cols do
				local s = sd.t0 + 1 + (i - 0.5) * cellW
				local o = frame:PointToWorldSpace(sd.n * (sd.out + 6) + sd.t * s + Y * y)
				local res = workspace:Raycast(o, dirW, params)
				if res then
					row[i] = res.Distance - 6
				end
				rays += 1
				if yieldEvery and rays % yieldEvery == 0 then
					task.wait()
				end
			end
			depthAt[j] = row
		end
		-- the ground in front of a stretch: the middle of a few samples (one thing standing there, a
		-- container, a yard wall, doesn't decide it), in the frame's height
		local function groundFront(s0: number, s1: number, out: number): number
			local ys = {}
			for k = 1, B.GroundSamples do
				local s = s0 + (k - 0.5) / B.GroundSamples * (s1 - s0)
				-- (from just over its base first: a deck overhead or the roof next door is not the ground)
				local gO = frame:PointToWorldSpace(sd.n * out + sd.t * s + Y * (mn.Y + B.GroundFrom))
				local gY = groundAt(inst, gO, B.GroundFrom + 30)
				if not gY then
					gO = frame:PointToWorldSpace(sd.n * out + sd.t * s + Y * (mn.Y + 40))
					gY = groundAt(inst, gO, 90)
				end
				if gY then
					table.insert(ys, frame:PointToObjectSpace(Vector3.new(gO.X, gY, gO.Z)).Y)
				end
			end
			if #ys == 0 then
				return mn.Y
			end
			table.sort(ys)
			return math.max(ys[math.floor(#ys / 2) + 1], mn.Y)
		end
		local yBotSide = groundFront(sd.t0, sd.t1, sd.out + 3)
		-- the candidate planes: the depths this side has a fair share of
		local bins, binMin = {}, {}
		for j = 1, rows do
			if rowY(j) + rowH / 2 > yBotSide then
				for i = 1, cols do
					local d = depthAt[j][i]
					if d then
						local b = math.floor(d / B.PlaneBin)
						bins[b] = (bins[b] or 0) + 1
						binMin[b] = math.min(binMin[b] or huge, d)
					end
				end
			end
		end
		local planes = {}
		for b, n in bins do
			table.insert(planes, { p = binMin[b], n = n })
		end
		table.sort(planes, function(p1, p2)
			return p1.n > p2.n
		end)
		-- does it stand proud of plane P here? (a plinth is rolled over; a little higher the pipe still passes
		-- over it: steps, planters)
		local function proudAt(P: number, d: number?, y: number, yBot: number): boolean
			return d ~= nil and y - yBot >= B.PlinthHeight and P - d > math.max(B.ProudSlack, pipeOut(y - yBot, B.MinRadius) - 1)
		end
		-- the face on plane P over columns a..b, by the rows: how far up it can be ridden -> face, or nil + why
		local function measure(P: number, a: number, b: number, yBot: number)
			local span = b - a + 1
			local near = P + B.MaxGap + 0.25
			local firstRow, lastRow = nil, rows
			for j = 1, rows do
				local y = rowY(j)
				if y + rowH / 2 > yBot then
					firstRow = firstRow or j
					local blocked = false
					for i = a, b do
						if proudAt(P, depthAt[j][i], y, yBot) then
							blocked = true
							break
						end
					end
					if blocked then
						lastRow = j - 1
						break
					end
				end
			end
			if not firstRow then
				return nil, "short"
			end
			-- ride band: rows above the quarter-pipe, up to the first row with too little of the facade
			-- near the plane; under the first good row the facade may stand back (recessed shopfronts,
			-- arcades, a ground floor under balconies), up to RecessMax
			local topRow = 0
			local function band(from: number, nearTo: number)
				local top, nearN, bandN, started = yBot, 0, 0, false
				local depths = {}
				topRow = 0
				for j = firstRow, lastRow do
					local y = rowY(j)
					if y >= from then
						local row = depthAt[j]
						local cnt = 0
						for i = a, b do
							local d = row[i]
							if d and d <= nearTo then
								cnt += 1
							end
						end
						if cnt / span < B.RowCover then
							if started or y - yBot > B.RecessMax then
								break
							end
						else
							started = true
							for i = a, b do
								local d = row[i]
								if d then
									table.insert(depths, d)
								end
							end
							nearN += cnt
							bandN += span
							top = y + rowH / 2
							topRow = j
						end
					end
				end
				return top, nearN, bandN, depths
			end
			-- above a full Radius pipe, a MinRadius one (low buildings), and in the end only the wall flush
			-- with the plane under a LowRadius one: a house's lower storey when the upper one stands well back
			local H, gap, cover, why = 0, huge, 0, "short"
			local low = false
			for tier = 1, if height <= B.LowBuilding then 3 else 2 do
				local rideTop, nearN, bandN, depths
				if tier == 3 then
					rideTop, nearN, bandN, depths = band(yBot + B.LowRadius - 1, P + B.LowGap)
				else
					rideTop, nearN, bandN, depths = band(yBot + (if tier == 1 then B.Radius else B.MinRadius) - 1, near)
				end
				H = rideTop - yBot
				-- (too short for a MinRadius pipe + TopRoom of wall: AChassis/WallRide wouldn't lay one)
				low = tier == 3 or H < B.MinRadius + B.TopRoom + 1
				why = nil
				if H < (if tier == 3 then B.LowHeight else B.MinFaceHeight) then
					why = "short"
				else
					table.sort(depths)
					local median = if #depths > 0 then depths[math.floor(#depths / 2) + 1] else huge
					gap = median - P
					cover = if bandN > 0 then nearN / bandN else 0
					if gap > B.MaxGap then
						why = "deep"
					elseif cover < B.MinCover then
						why = "holes"
					end
				end
				if not why then
					break
				end
			end
			if why then
				return nil, why
			end
			-- a ride that ends under something standing proud (a balcony across it): the car runs into it
			local over, cells = 0, 0
			for j = topRow + 1, math.min(topRow + math.ceil(B.CeilingLook / rowH), rows) do
				for i = a, b do
					cells += 1
					local d = depthAt[j][i]
					if d and P - d > B.CeilingProud then
						over += 1
					end
				end
			end
			if cells > 0 and over / cells > B.CeilingShare then
				return nil, "ceiling"
			end
			local s0 = if a == 1 then sd.t0 else sd.t0 + 1 + (a - 1) * cellW
			local s1 = if b == cols then sd.t1 else sd.t0 + 1 + b * cellW
			return {
				name = sd.name,
				rideable = true,
				why = "",
				plane = P,
				s0 = s0,
				s1 = s1,
				hw = (s1 - s0) / 2,
				H = H,
				gap = gap,
				cover = cover,
				yBot = yBot,
				low = low,
				a = a,
				b = b,
			}
		end
		-- What the rows missed: a box as wide as the face and as deep as the car's body stands off it, swept up
		-- the plane, finds a thin eave or belt course, or something that isn't the building's (the deck over a
		-- viaduct's skirt). -> where it hit something (props are run over: looked past), or nil.
		local function sweepUp(f, topY: number)
			local mid = (f.s0 + f.s1) / 2
			local out = sd.out - f.plane + B.ProudSlack + B.SweepDepth / 2
			local size = Vector3.new(math.clamp(f.s1 - f.s0 - B.SweepInset * 2, 2, 500), 0.4, B.SweepDepth) -- (shapecasts: 512 at most)
			local tW = frame:VectorToWorldSpace(sd.t)
			local y = f.yBot + B.SweepFrom
			for _ = 1, 8 do
				if y >= topY then
					return nil
				end
				local c = frame:PointToWorldSpace(sd.n * out + sd.t * mid + Y * y)
				local hit = workspace:Blockcast(CFrame.fromMatrix(c, tW, Vector3.yAxis), size, Vector3.new(0, topY - y, 0), sweepParams)
				if not hit then
					return nil
				end
				if not breakable(hit.Instance) then
					return hit
				end
				y = frame:PointToObjectSpace(hit.Position).Y + 1
			end
			return nil
		end
		-- The face on plane P as far as the rows can tell; then the sweep. Trim of the building's a little in front
		-- of the plane: on that trim's plane instead (an eave, a belt course). Further out: the rows are told
		-- (it is proud there, a sign, a pipe) -> nil, why, true: the stretch is chosen again without that spot.
		local function evaluate(P: number, a: number, b: number, yBot: number)
			local f, why = measure(P, a, b, yBot)
			for _ = 1, 3 do
				if not f then
					return nil, why
				end
				local hit = sweepUp(f, yBot + f.H + B.CeilingLook)
				if not hit then
					return f
				end
				if opts and opts.log then
					opts.log(sd.name, "sweep hit", hit.Instance:GetFullName(), hit.Position, f.plane, f.H)
				end
				if not table.find(list, hit.Instance) then
					return nil, "ceiling" -- (not the building's: the deck over it, a neighbour's overhang)
				end
				local rel = frame:PointToObjectSpace(hit.Position)
				local along = rel:Dot(sd.t)
				local at = sd.n * (sd.out + 6) + sd.t * along + Y * (rel.Y + 0.3)
				local res = workspace:Raycast(frame:PointToWorldSpace(at), dirW, params)
				rays += 1
				local d = if res then res.Distance - 6 else nil
				if d == nil or d >= f.plane - B.ProudSlack then
					d = f.plane - B.ProudSlack - 0.1 -- (the ray missed what the box met)
				end
				-- how wide it is: a wide one (an eave) takes the plane with it as far as MaxGap allows
				local part = hit.Instance :: BasePart
				local half = part.Size / 2
				local s0, s1 = huge, -huge
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local q = frame:PointToObjectSpace(part.CFrame:PointToWorldSpace(Vector3.new(half.X * sx, 0, half.Z * sz)))
						local along2 = q:Dot(sd.t)
						s0, s1 = math.min(s0, along2), math.max(s1, along2)
					end
				end
				local f2 = nil
				if f.plane - d <= B.SweepMaxMove or math.min(s1, f.s1) - math.max(s0, f.s0) >= (f.s1 - f.s0) * B.SweepWide then
					f2, why = measure(d, a, b, yBot)
					if f2 and f2.H < f.H * 0.7 then
						f2 = nil
					end
				end
				if not f2 then
					-- the rows now know it, as wide as it is
					local j = math.clamp(math.floor((rel.Y - mn.Y - 0.5) / rowH) + 1, 1, rows)
					local i0 = math.clamp(math.floor((s0 - sd.t0 - 1) / cellW) + 1, 1, cols)
					local i1 = math.clamp(math.floor((s1 - sd.t0 - 1) / cellW) + 1, 1, cols)
					local news = false
					for i = i0, i1 do
						if not depthAt[j][i] or depthAt[j][i] > d then
							depthAt[j][i] = d
							news = true
						end
					end
					return nil, "ceiling", news
				end
				f = f2
			end
			return nil, "ceiling"
		end
		-- Something right in front of it along most of it (the stunt pieces before a wall's backing,
		-- the building next door): no car gets there.
		local function hidden(f): boolean
			local ignore = { inst }
			for _, n in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
				local c = workspace:FindFirstChild(n)
				if c then
					table.insert(ignore, c)
				end
			end
			local pr = RaycastParams.new()
			pr.FilterType = Enum.RaycastFilterType.Exclude
			pr.FilterDescendantsInstances = ignore
			pr.RespectCanCollide = true
			pr.IgnoreWater = true
			local out = frame:VectorToWorldSpace(sd.n)
			local blocked, total = 0, 0
			for k = 1, 5 do
				local s = f.s0 + (k - 0.5) / 5 * (f.s1 - f.s0)
				for _, h in B.FrontHeights do
					local o = frame:PointToWorldSpace(sd.n * (sd.out - f.plane + 0.2) + sd.t * s + Y * (f.yBot + h))
					local res = workspace:Raycast(o, out * B.FrontClear, pr)
					total += 1
					if res and not breakable(res.Instance) then
						blocked += 1
					end
				end
				-- (a ramp up against it: looking along the wall from inside the ramp sees nothing)
				local q = frame:PointToWorldSpace(sd.n * (sd.out - f.plane + 4) + sd.t * s + Y * (f.yBot + 30))
				local below = workspace:Raycast(q, Vector3.new(0, -32, 0), pr)
				if below and stuntPiece(below.Instance) then
					total += 1
					blocked += 2
				end
			end
			return blocked / total >= B.FrontBlocked
		end
		-- the best stretch of columns lo..hi, then what is left of it either side
		local found = 0
		local whyNot = "no hits"
		local function solve(lo: number, hi: number)
			if found >= B.MaxSideFaces or (hi - lo + 1) * cellW < B.MinFaceWidth - 2 then
				return
			end
			local best, bestScore = nil, -huge
			for np, pl in planes do
				if np > B.MaxPlanes then
					break
				end
				local P = pl.p
				for _ = 1, B.SweepTries do
					-- how far up each column is free of anything proud of this plane, and where it has wall on it
					local near = P + B.MaxGap + 0.25
					local free = table.create(cols, yBotSide)
					local wall = table.create(cols, false)
					for i = lo, hi do
						local top = yBotSide
						for j = 1, rows do
							local y = rowY(j)
							if y + rowH / 2 > yBotSide then
								local d = depthAt[j][i]
								if proudAt(P, d, y, yBotSide) then
									break
								end
								top = y + rowH / 2
								if d and d <= near then
									wall[i] = true
								end
							end
						end
						free[i] = top
						-- (a drive-in door: no wall low down here, whatever is over it)
						if doors and wall[i] then
							local lowWall = false
							for j = 1, rows do
								local y = rowY(j)
								if y > yBotSide + B.DoorHeight then
									break
								end
								local d = depthAt[j][i]
								if y > yBotSide and d and d <= near then
									lowWall = true
								end
							end
							wall[i] = lowWall
						end
					end
					-- the biggest wall under those heights: both ends of it on the wall, holes no wider than MaxHole
					local aB, bB, areaB = nil, nil, 0
					for a = lo, hi do
						if wall[a] then
							local m, n, hole = huge, 0, 0
							for b = a, hi do
								m = math.min(m, free[b])
								if wall[b] then
									n += 1
									hole = 0
									local w = (b - a + 1) * cellW
									if w >= B.MinFaceWidth - 2 then
										local area = n * cellW * math.min(m - yBotSide, B.ScoreHeight)
										if area > areaB then
											aB, bB, areaB = a, b, area
										end
									end
								else
									hole += cellW
									if hole > B.MaxHole then
										break
									end
								end
							end
						end
					end
					if opts and opts.log then
						opts.log(sd.name, P, aB, bB, areaB, yBotSide)
					end
					if not aB then
						break
					end
					local f, why, again = evaluate(P, aB, bB, yBotSide)
					if opts and opts.log then
						opts.log(sd.name, "  ->", f and f.H, f and f.gap, f and f.cover, why)
					end
					if f and hidden(f) then
						f, why = nil, "hidden"
					end
					if f then
						local score = (f.s1 - f.s0) * math.min(f.H, B.ScoreHeight) * (1 - B.GapPenalty * f.gap) * (if f.low then 0.5 else 1)
						if score > bestScore then
							best, bestScore = f, score
						end
					elseif why then
						whyNot = why
					end
					if not again then
						break
					end
				end
			end
			if not best then
				return
			end
			-- its own ground, in front of its plane (a side's ends can stand on something else)
			local gy = groundFront(best.s0, best.s1, sd.out - best.plane + 3)
			if opts and opts.log then
				opts.log(sd.name, "best", best.plane, best.a, best.b, gy)
			end
			if math.abs(gy - best.yBot) > 1.5 then
				local f2, why2 = evaluate(best.plane, best.a, best.b, gy)
				if opts and opts.log then
					opts.log(sd.name, "own ground", f2 and f2.H, why2)
				end
				if f2 and not hidden(f2) then
					best = f2
				else
					best = nil
				end
			end
			if best then
				found += 1
				local mid = (best.s0 + best.s1) / 2
				-- (StandOff: on a flush wall the car's nose touches it as the pipe turns into the wall and
				-- most of its speed is gone: 90 -> 18 studs/s)
				local c = sd.n * (sd.out - best.plane + B.StandOff) + sd.t * mid + Y * best.yBot
				best.c = pivot:PointToObjectSpace(frame:PointToWorldSpace(c))
				best.n = pivot:VectorToObjectSpace(frame:VectorToWorldSpace(sd.n))
				table.insert(faces, best)
				solve(lo, best.a - 1)
				solve(best.b + 1, hi)
			end
		end
		solve(1, cols)
		if found == 0 then
			table.insert(faces, { name = sd.name, n = sd.n, hw = width / 2, rideable = false, why = whyNot })
		end
	end
	return { faces = faces, pivot = pivot, rays = rays }
end

local function r2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

function WallFaces.encode(result): string
	local f = {}
	for _, face in result.faces do
		if face.rideable then
			table.insert(f, { r2(face.c.X), r2(face.c.Y), r2(face.c.Z), r2(face.n.X), r2(face.n.Y), r2(face.n.Z), r2(face.hw), r2(face.H), r2(face.gap), if face.low then 1 else 0 })
		end
	end
	return HttpService:JSONEncode({ v = WallFaces.VERSION, f = f })
end

-- World faces of a building from its attribute (or the text given).
function WallFaces.decode(inst: Instance, text: string?)
	local raw = text or inst:GetAttribute(WallFaces.ATTR)
	if type(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(data) ~= "table" or data.v ~= WallFaces.VERSION or type(data.f) ~= "table" then
		return nil
	end
	local pivot = WallFaces.pivot(inst)
	local out = {}
	for _, row in data.f do
		if type(row) == "table" and #row >= 8 then
			local P = pivot:PointToWorldSpace(Vector3.new(row[1], row[2], row[3]))
			local n = flat(pivot:VectorToWorldSpace(Vector3.new(row[4], row[5], row[6])))
			table.insert(out, {
				inst = inst,
				P = P,
				n = n,
				t = Y:Cross(n).Unit,
				hw = row[7],
				yBot = P.Y,
				yTop = P.Y + row[8],
				gap = row[9] or 0,
				low = row[10] == 1,
			})
		end
	end
	return out
end

-- TERRAIN BANKS (2026-10-24, user: "the object im against make sure i can climb up it with
-- car" / "make sure i dont start climbing like sidwalks just these weird structures"). Terrain
-- has no part faces, so a face is measured with rays against Terrain only, round the point H
-- where the car's path meets the bank (n0 = that hit's normal). Columns every ColumnStep along
-- the bank, rows at T.Rows above the car's ground yBase, each ray horizontal into the bank from
-- Front in front of H. The ride plane is the outermost hit (+ StandOff towards the car); a row
-- is covered while its hit lies within MaxGap behind the plane, so only a STEEP bank covers
-- MinHeight (a gentle hill's rows fall further and further back; a kerb never reaches it).
-- Columns are added outwards from the centre until one falls short or sticks out more than
-- MaxGap / 2 past the plane. -> a face like decode's (+ terrain, solid, topRoom, minRadius), or
-- nil, why; and the number of rays cast.
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include

function WallFaces.terrainFace(H: Vector3, n0: Vector3, yBase: number, T)
	local terrain = workspace.Terrain
	terrainParams.FilterDescendantsInstances = { terrain }
	local n = flat(n0)
	local t = Y:Cross(n).Unit
	local base = Vector3.new(H.X, yBase, H.Z)
	local len = T.Front + T.Depth
	local rows = T.Rows
	local rays = 0
	local function depthAt(s: number, h: number): number?
		rays += 1
		local res = workspace:Raycast(base + t * s + Y * h + n * T.Front, -n * len, terrainParams)
		return if res then res.Distance - T.Front else nil
	end
	-- one column's depths behind H, bottom row up, until a row misses
	local function column(s: number)
		local d = {}
		for i, h in rows do
			if h > T.MaxHeight then
				break
			end
			local v = depthAt(s, h)
			if not v then
				break
			end
			d[i] = v
		end
		return d
	end
	local function minDepth(d): number
		local m = math.huge
		for _, v in d do
			m = math.min(m, v)
		end
		return m
	end
	-- covered height of a column for a plane at depth p (0 = not even the bottom row), row index
	local function topOf(d, p: number): (number, number)
		local top, idx = 0, 0
		for i = 1, #d do
			if d[i] - p > T.MaxGap then
				break
			end
			top, idx = rows[i], i
		end
		return top, idx
	end
	local step = T.ColumnStep
	local cols = { [0] = column(0) }
	local plane = minDepth(cols[0])
	if plane == math.huge then
		return nil, "no bank", rays
	end
	if topOf(cols[0], plane) < T.MinHeight then
		return nil, "low or not steep", rays
	end
	local lo, hi = 0, 0
	for side = -1, 1, 2 do
		for k = 1, math.floor(T.MaxHalfWidth / step) do
			local d = column(side * k * step)
			local m = minDepth(d)
			if m < plane - T.MaxGap * 0.5 or topOf(d, math.min(plane, m)) < T.MinHeight then
				break
			end
			plane = math.min(plane, m)
			cols[side * k] = d
			if side < 0 then
				lo = -k
			else
				hi = k
			end
		end
	end
	-- with the final plane: trim end columns that no longer reach MinHeight
	while lo < 0 and topOf(cols[lo], plane) < T.MinHeight do
		lo += 1
	end
	while hi > 0 and topOf(cols[hi], plane) < T.MinHeight do
		hi -= 1
	end
	if topOf(cols[0], plane) < T.MinHeight then
		return nil, "bulge", rays
	end
	local hw = (hi - lo) * step / 2 + step * 0.25
	if hw * 2 < T.MinWidth then
		return nil, "narrow", rays
	end
	-- the ride top: the lowest column's, refined between its last covered row and the next
	local top, idx, kTop = math.huge, 0, 0
	for k = lo, hi do
		local h, i = topOf(cols[k], plane)
		if h < top then
			top, idx, kTop = h, i, k
		end
	end
	local nextH = rows[idx + 1]
	if nextH and nextH <= T.MaxHeight then
		local a, b = top, nextH
		for _ = 1, 3 do
			local mid = (a + b) / 2
			local v = depthAt(kTop * step, mid)
			if v and v - plane <= T.MaxGap then
				a = mid
			else
				b = mid
			end
		end
		top = a
	end
	local sMid = (lo + hi) / 2 * step
	local P = base + t * sMid - n * (plane - T.StandOff)
	return {
		terrain = true,
		inst = terrain,
		P = P,
		n = n,
		t = t,
		hw = hw,
		yBot = yBase,
		yTop = yBase + top,
		gap = 0,
		solid = 0, -- (WallRide's recessed-shopfront check: a bank is solid from its foot)
		topRoom = T.TopRoom,
		minRadius = T.MinRadius,
	},
		nil,
		rays
end

-- ANY WALL (2026-11-03, user: "this wall the player should be able to climb too", "make it so car can climb up
-- buildings even with things sticking out. So buildings that arent flat you need to make it so it can climb them
-- regardless"): the same on the spot for a wall of parts, whoever's it is. Rows of rays up from the car's ground,
-- round where its path meets the wall. The ride plane is the one that goes highest with the least standing in front
-- of it; what stands in front (up to Proud) is passed through (AChassis/WallRide, Phase). A row further back than
-- MaxGap ends the ride: a terrace, where the next wall is measured from there on.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
wallParams.IgnoreWater = true

-- Map folders whose walls are never climbed. Roads: a road's own walls (brushing a sound wall or a barrier at speed mustn't
-- carry the car off the highway). The map's edge (2026-11-12, user: "make it so that the wall barriers the tesla roadster
-- cant climb on"): EdgeWall / EdgeWallNorth = the barrier + panels + posts round the map (18+ tall, so ANY WALL took the car
-- up and over them), Bounds / EdgeBlock = the invisible walls behind them (1,020 tall).
local NEVER_CLIMB = { Roads = true, EdgeWall = true, EdgeWallNorth = true, Bounds = true, EdgeBlock = true }

-- May a wall of this part be climbed at all?
function WallFaces.climbable(inst: Instance, normal: Vector3): boolean
	local cur: Instance? = inst
	while cur and cur ~= workspace do
		if CollectionService:HasTag(cur, "Breakable") or CollectionService:HasTag(cur, "Stick") or CollectionService:HasTag(cur, "Ramp") then
			return false
		end
		if cur:GetAttribute("RideDoors") == true or NEVER_CLIMB[cur.Name] then
			return false
		end
		local only = cur:GetAttribute("RideOnly")
		if typeof(only) == "Vector3" and normal:Dot(only) < 0.7 then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function wallFilter()
	local ignore: { Instance } = { workspace.Terrain }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "RideAssist" } do
		local c = workspace:FindFirstChild(name)
		if c then
			table.insert(ignore, c)
		end
	end
	wallParams.FilterDescendantsInstances = ignore
end

-- A stored face can stop well below where its own wall goes on (G's 21 of 108: a thin eave or a row of openings ended
-- the analysis there): the lip then takes a slow car's speed and it falls back. Up to the wall's real top on this
-- plane, once per face (AChassis/WallRide, when a ride first opens on it). What stands in front is passed through.
function WallFaces.extendTop(face, T)
	if face.topChecked then
		return
	end
	face.topChecked = true
	wallFilter()
	local reach = T.Front + T.StandOff + T.MaxGap
	local function onPlane(s: number, h: number): boolean
		local o = face.P + face.t * s + Y * h + face.n * T.Front
		local left = reach
		for _ = 1, 3 do
			local res = workspace:Raycast(o, -face.n * left, wallParams)
			if not res then
				return false
			end
			if not breakable(res.Instance) then
				return reach - left + res.Distance >= T.Front - T.Proud
			end
			o = res.Position - face.n * 0.1
			left -= res.Distance + 0.1
		end
		return false
	end
	local function wallAt(h: number): boolean
		local good = 0
		for _, k in { -0.5, 0, 0.5 } do
			if onPlane(face.hw * k, h) then
				good += 1
			end
		end
		return good >= 2
	end
	local top = face.yTop - face.yBot
	local start = top
	local nextH = nil
	for _, h in T.Rows do
		if h > top then
			if not wallAt(h) then
				nextH = h
				break
			end
			top = h
		end
	end
	if top > start then
		if nextH then
			local a, b = top, nextH
			for _ = 1, T.TopSteps do
				local mid = (a + b) / 2
				if wallAt(mid) then
					a = mid
				else
					b = mid
				end
			end
			top = a
		end
		face.yTop = face.yBot + top
	end
end

function WallFaces.wallFace(H: Vector3, n0: Vector3, yBase: number, T)
	wallFilter()
	local n = flat(n0)
	local t = Y:Cross(n).Unit
	local base = Vector3.new(H.X, yBase, H.Z)
	local len = T.Front + T.Depth
	local rays = 0
	-- how far behind H the wall is here (props are looked past: they get run over)
	local function depthAt(s: number, h: number): number?
		local o = base + t * s + Y * h + n * T.Front
		local left = len
		for _ = 1, 3 do
			rays += 1
			local res = workspace:Raycast(o, -n * left, wallParams)
			if not res then
				return nil
			end
			if not breakable(res.Instance) then
				return len - left + res.Distance - T.Front
			end
			o = res.Position - n * 0.1
			left -= res.Distance + 0.1
		end
		return nil
	end
	-- bottom row up, until nothing is there
	local samples = {}
	local misses = 0
	for _, h in T.Rows do
		local ds = {}
		for _, s in T.Columns do
			local d = depthAt(s, h)
			if d then
				table.insert(ds, d)
			end
		end
		local d = nil
		if #ds * 2 > #T.Columns then
			table.sort(ds)
			d = ds[math.floor(#ds / 2) + 1]
		end
		table.insert(samples, { h = h, d = d })
		if d then
			misses = 0
		else
			misses += 1
			if misses > T.MissRows and h > T.RecessMax then
				break
			end
		end
	end
	-- how high a plane goes, and how much stands in front of it on the way
	local function reach(P: number): (number, number, number?)
		local top, proud, prevH, gone = 0, 0, 0, 0
		local nextH = nil
		for _, s in samples do
			local d = s.d
			if not d then
				gone += 1
				if gone > T.MissRows and top > 0 then
					nextH = s.h
					break
				end
			elseif d > P + T.MaxGap then
				-- (a recess under the wall is no end of it; once there is wall, this is a terrace)
				if top > 0 and s.h > T.RecessMax or top >= T.MinHeight then
					nextH = s.h
					break
				end
			elseif P - d > T.Proud then
				nextH = s.h
				break
			else
				gone = 0
				if P - d > 1.5 then
					proud += s.h - prevH
				end
				top = s.h
			end
			prevH = s.h
		end
		return top, proud, nextH
	end
	local plane, top, nextH, bestScore = nil, 0, nil, -math.huge
	for _, c in samples do
		if c.d then
			local tp, proud, nx = reach(c.d)
			if tp >= T.MinHeight and tp - proud > bestScore then
				plane, top, nextH, bestScore = c.d, tp, nx, tp - proud
			end
		end
	end
	if T.log then
		T.log(samples, plane, top)
	end
	if not plane then
		return nil, "low", rays
	end
	local function onPlane(d: number?): boolean
		return d ~= nil and d <= plane + T.MaxGap and plane - d <= T.Proud
	end
	if nextH then
		local a, b = top, nextH
		for _ = 1, T.TopSteps do
			local mid = (a + b) / 2
			if onPlane(depthAt(0, mid)) then
				a = mid
			else
				b = mid
			end
		end
		top = a
	end
	-- something big over it, further out than what the car passes through: one thing from the wall on out (a ledge of
	-- the building across an alley over the far look, a cornice over the near one, are not over the ride; a thin slab,
	-- the roof of a light well between a building's wings, is passed through like the rest: Phase, Deck)
	local rise = Y * (top - 3 + T.CeilingLook)
	local over = workspace:Raycast(base - n * (plane - T.Proud - 1) + Y * 3, rise, wallParams)
	local near = over and not breakable(over.Instance) and over.Instance.Size.Y > T.ThinDeck and workspace:Raycast(base - n * (plane - 3) + Y * 3, rise, wallParams)
	if near and near.Instance == over.Instance then
		if T.log then
			T.log(samples, plane, top, over)
		end
		return nil, "ceiling", rays
	end
	-- along the wall, each way from the crossing, until a column has no wall on this plane
	local heights = { math.min(6, top * 0.5), top * 0.4, top * 0.7 }
	local lo, hi = 0, 0
	local function widen()
		lo, hi = 0, 0
		for side = -1, 1, 2 do
			local holes = 0
			for k = 1, math.floor(T.MaxHalfWidth / T.ColumnStep) do
				local good = 0
				for _, h in heights do
					if onPlane(depthAt(side * k * T.ColumnStep, h)) then
						good += 1
					end
				end
				-- (one column with nothing on the plane is a window bay; two are the wall's end)
				if good < 2 then
					holes += 1
					if holes > 1 then
						break
					end
				else
					holes = 0
					if side < 0 then
						lo = -k
					else
						hi = k
					end
				end
			end
		end
		return (hi - lo) * T.ColumnStep / 2 + T.ColumnStep * 0.25
	end
	local hw = widen()
	if hw * 2 < T.MinWidth then
		-- a narrow bay standing out of the real wall: the wall beside it is the plane, the bay is passed through
		local best = math.huge
		for _, s in { -2, -3, 2, 3 } do
			local d = depthAt(s * T.ColumnStep, top * 0.4)
			if d and d > plane + 1 and d - plane <= T.Proud then
				best = math.min(best, d)
			end
		end
		if best == math.huge then
			return nil, "narrow", rays
		end
		plane = best
		hw = widen()
		if hw * 2 < T.MinWidth then
			return nil, "narrow", rays
		end
	end
	local sMid = (lo + hi) / 2 * T.ColumnStep
	-- (past the wall's ends: a car crossing within a few studs of its corner still gets a ride, EdgeMargin)
	hw += T.EndPad
	return {
		terrain = true, -- (a face measured on the spot: WallRide treats both alike)
		wall = true,
		inst = workspace.Terrain, -- (nothing to look at for the recessed-shopfront check: solid is given)
		P = base + t * sMid - n * (plane - T.StandOff),
		n = n,
		t = t,
		hw = hw,
		yBot = yBase,
		yTop = yBase + top,
		gap = 0,
		solid = 0,
		topRoom = T.TopRoom,
		minRadius = T.MinRadius,
	},
		nil,
		rays
end

return WallFaces
