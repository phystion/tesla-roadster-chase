-- build/map/barriergaps.lua (main place, 2026-11-07, map-fix session): closes the open corners where the barriers of two
-- roads stop short of each other.
-- User, 2026-11-07, with a shot of the Ring / Coast junction RW_W (-1250, -110): "fix gap in railings", then "might
-- just be curved roads in general like this so if it is fix for all".
-- Why the gaps: roads.lua cuts a highway's barrier half the side road's width + 10 either side of a junction, so it
-- stops 10 studs short of the side road's edge. Where the side road is itself a highway (the Coast leaving the Ring at
-- RW_W and RE_E) its own barrier stops short too, and the Coast's start / end also opened a 28 / 36-stud gap on its
-- south side for the West / East street, which actually leaves on the far side of the Ring (roads.lua's side test
-- gives -1 for a street square to the Coast). A flyover (EastViaduct, Skyway) has FlyBarrier only once its deck is
-- 1.2 over the road plane, so 50-60 studs of ramp beside the highway have none.
-- What it builds: LINE pieces carry an existing straight Ring / Coast barrier on along its own axis to the other
-- barrier's face (a clone of it: same size across, material, variant, colour, collision); RAMP pieces stand on a
-- flyover's low sections where roads.lua would have put FlyBarrier (same sections, same lateral offset, top 3.2 over
-- the deck), cloned from the flyover's first FlyBarrier. Joints butt with overlaps.lua's Touch (0.002); a ramp piece
-- that overlaps a neighbour along one line is 0.08 wider or narrower than it (overlaps.lua's alternate levels), so
-- no two faces flicker.
-- Left open on purpose (never closed): junction mouths, every side street without a barrier (a lone barrier end),
-- the Coast's beach openings, the city stunt openings and flares (citystunts.lua), the Viaduct loop entries, the
-- tunnel mouths, the industrial gates, and the ramp corners a race turns through (SKIPPED below).
-- Every piece: tag BarrierGap2026_11_07, attribute BarrierGap = its corner, CanTouch / CanQuery / CastShadow as the
-- piece it was cloned from. Parent: the folder of the piece it was cloned from (so a roads.lua rebuild clears it:
-- run this again after it).
-- Pass order: after roads.lua, citystunts.lua (it reopens barriers) and overlaps.lua:
--   ... finish -> breakables -> stuntspots -> overlaps -> barriergaps -> roadterrain -> ridewalls -> bounds -> verify.
-- Ride faces: nothing to redo. WallFaces.climbable refuses anything under Map.Roads and ridewalls.lua only stores
-- faces of RideWall buildings.
-- Run in edit mode (the project served on 127.0.0.1:58761):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/map/barriergaps.lua", true))()("dry")
-- modes: "dry" (default: what would be built, every check), "apply", "undo" (deletes every tagged piece).
-- apply / undo each sit between two ChangeHistoryService waypoints. Main place only.

local HttpService = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local CollectionService = game:GetService("CollectionService")

local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = Vector3.new

local MAIN = 122379697375766
local TAG = "BarrierGap2026_11_07"
local TOUCH = 0.002 -- a butt joint overlaps this much (overlaps.lua's Touch)
local SEP = 0.08 -- a ramp piece overlapping a neighbour along one line is this much wider or narrower
local ROUTE_CLEAR = 15 -- a piece this close to a race route line is not built
local ANCHOR_TOL = 0.75
local TOP = RN.ROAD_TOP

-- In build order: a later piece may butt into an earlier one (its `meet` point lies inside it).
local SPECS = {
	-- RW_W (-1250, -110): the Ring's west straight, the Coast leaving west.
	{ name = "RW_W north-west", kind = "line", folder = "Ring.Ring", at = V3(-1284, 1.5, -152.6), to = V3(-1284, 1.5, -145), meet = V3(-1284, 1.5, -144) },
	{ name = "RW_W south-west ring", kind = "line", folder = "Ring.Ring", at = V3(-1284, 1.5, -67.4), to = V3(-1284, 1.5, -77) },
	{ name = "RW_W south-west coast", kind = "line", folder = "Coast.Coast", at = V3(-1309.6, 1.5, -76), to = V3(-1285, 1.5, -76), meet = V3(-1284, 1.5, -76) },
	-- RE_E (1550, -110): the Ring's east straight, the Coast arriving from the east.
	{ name = "RE_E north-east", kind = "line", folder = "Ring.Ring", at = V3(1584, 1.5, -152.6), to = V3(1584, 1.5, -145), meet = V3(1584, 1.5, -144) },
	{ name = "RE_E south-east ring", kind = "line", folder = "Ring.Ring", at = V3(1584, 1.5, -67.4), to = V3(1584, 1.5, -77) },
	{ name = "RE_E south-east coast", kind = "line", folder = "Coast.Coast", at = V3(1617.6, 1.5, -76), to = V3(1585, 1.5, -76), meet = V3(1584, 1.5, -76) },
	-- RE_HS (1550, 200): the East Viaduct leaving the Ring's east straight; its north corner.
	{ name = "RE_HS north ring", kind = "line", folder = "Ring.Ring", at = V3(1584, 1.5, 172.4), to = V3(1584, 1.5, 182.2) },
	{ name = "RE_HS north ramp", kind = "ramp", chain = "EastViaduct", side = -1, secs = { 1, 3 }, cut = { at = 1, axis = "X", value = 1585 }, meet = V3(1584, 1.5, 181.2) },
	-- CO_SK (2960, -110): the Skyway leaving the Coast's north side; its east corner.
	{ name = "CO_SK east coast", kind = "line", folder = "Coast.Coast", at = V3(2988.8, 1.5, -144), to = V3(2976.4, 1.5, -144) },
	{ name = "CO_SK east ramp", kind = "ramp", chain = "Skyway", side = 1, secs = { 1, 3 }, cut = { at = 1, axis = "Z", value = -145 }, meet = V3(2977.4, 1.5, -144) },
	-- CO_HS (3300, 300): the East Viaduct arriving at the Coast's west side; its north corner (the Coast's barrier
	-- already reaches past the corner there).
	{ name = "CO_HS north ramp", kind = "ramp", chain = "EastViaduct", side = -1, secs = { 56, 58 }, cut = { at = 2, axis = "X", value = 3265 }, meet = V3(3266, 1.5, 270) },
}
-- Found and left open (reported every run).
local SKIPPED = {
	"RE_HS south (Ring x 1584 z 218-228 + the East Viaduct's ramp to x 1640): the inside of CityCoast's right turn from the Ring onto the viaduct; its route line passes 8.7 studs from the corner",
	"CO_HS south (Coast x 3266 z 308-328 + the viaduct's last 55 studs): CityCoast's route line runs over this corner (viaduct -> Coast southbound)",
	"CO_SK west (Coast z -144 x 2932-2941 + the Skyway's ramp to z -193): the inside of CityUptown's right turn from the Skyway onto the Coast",
}

local out: { string } = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end

local function map(): Instance
	return workspace:FindFirstChild("Map") :: Instance
end

local function folderAt(path: string): Instance?
	local f: Instance? = map():FindFirstChild("Roads")
	for name in string.gmatch(path, "[^%.]+") do
		f = f and f:FindFirstChild(name)
	end
	return f
end

local function isBarrier(p: Instance): boolean
	return p:IsA("BasePart") and (p.MaterialVariant == "DP Barrier" or p.Name == "FlyBarrier" or p.Name == "Barrier")
end

-- the two centre-line end points of a beam-shaped barrier (its long axis = local Z)
local function ends(p: BasePart): (Vector3, Vector3, Vector3)
	local z = p.CFrame.LookVector
	return p.Position + z * (p.Size.Z / 2), p.Position - z * (p.Size.Z / 2), z
end

local function inside(p: BasePart, w: Vector3, tol: number?): boolean
	local q = p.CFrame:PointToObjectSpace(w)
	local t = tol or 0.01
	return math.abs(q.X) <= p.Size.X / 2 + t and math.abs(q.Y) <= p.Size.Y / 2 + t and math.abs(q.Z) <= p.Size.Z / 2 + t
end

-- a barrier in `folder` with an end within ANCHOR_TOL of `at` -> part, that end, unit axis pointing out of it
local function anchorAt(folder: Instance, at: Vector3, name: string?): (BasePart?, Vector3?, Vector3?)
	for _, p in folder:GetChildren() do
		if isBarrier(p) and (not name or p.Name == name) and not CollectionService:HasTag(p, TAG) then
			local bp = p :: BasePart
			local a, b, z = ends(bp)
			if (a - at).Magnitude < ANCHOR_TOL then
				return bp, a, z
			elseif (b - at).Magnitude < ANCHOR_TOL then
				return bp, b, -z
			end
		end
	end
	return nil, nil, nil
end

-- every barrier part of the map plus the pieces planned so far (dry run) for `meet` tests:
-- -> found, the barrier part containing w (nil when it is a planned piece)
local planned: { { cf: CFrame, size: Vector3 } } = {}
local function insideAnyBarrier(w: Vector3): (boolean, BasePart?)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map() }
	for _, p in workspace:GetPartBoundsInRadius(w, 3, params) do
		if isBarrier(p) and inside(p, w, 0.05) then
			return true, p
		end
	end
	for _, v in planned do
		local q = v.cf:PointToObjectSpace(w)
		if math.abs(q.X) <= v.size.X / 2 + 0.05 and math.abs(q.Y) <= v.size.Y / 2 + 0.05 and math.abs(q.Z) <= v.size.Z / 2 + 0.05 then
			return true, nil
		end
	end
	return false, nil
end

-- race route lines (RoutePaths: every ground track's line, XZ)
local routes: { [string]: { Vector3 } } = {}
do
	local ok, rp = pcall(function()
		return L.load("src/Shared/Race/RoutePaths.lua")
	end)
	if ok and type(rp) == "table" then
		for id, r in rp do
			local pts = table.clone(r.pts)
			if r.closed then
				table.insert(pts, pts[1])
			end
			routes[id] = pts
		end
	end
end
local function segDist2(a: Vector3, b: Vector3, p: Vector3): number
	local ax, az, bx, bz = a.X, a.Z, b.X, b.Z
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local t = if l2 > 0 then math.clamp(((p.X - ax) * dx + (p.Z - az) * dz) / l2, 0, 1) else 0
	local qx, qz = ax + dx * t, az + dz * t
	return math.sqrt((p.X - qx) ^ 2 + (p.Z - qz) ^ 2)
end
-- closest race route to the piece's centre segment (sampled every stud)
local function routeNear(a: Vector3, b: Vector3): (number, string)
	local best, bestId = math.huge, "-"
	local n = math.max(1, math.ceil((b - a).Magnitude))
	for id, pts in routes do
		for i = 1, #pts - 1 do
			for k = 0, n do
				local d = segDist2(pts[i], pts[i + 1], a:Lerp(b, k / n))
				if d < best then
					best, bestId = d, id
				end
			end
		end
	end
	return best, bestId
end

-- anything solid in the piece's box that isn't a road deck, the piece it continues or the barrier it butts into
local function conflicts(cf: CFrame, size: Vector3, allow: { Instance }): { string }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain }
	local list = {}
	for _, p in workspace:GetPartBoundsInBox(cf, size - V3(0.12, 0.12, 0.12), params) do
		local ok = table.find(allow, p) ~= nil or p.Transparency >= 1 or CollectionService:HasTag(p, TAG)
			or (p:IsDescendantOf(map().Roads) and (p.MaterialVariant == "DP Road Wet" or p.MaterialVariant == "DP Asphalt"))
		if not ok then
			table.insert(list, (p:GetFullName():gsub("^Workspace%.Map%.", "")))
		end
	end
	return list
end

-- how far the piece's bottom edge floats over (+) or sinks into (-) the terrain, sampled along it
local function groundGap(cf: CFrame, size: Vector3): (number, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hi, lo = -math.huge, math.huge
	for k = 0, 4 do
		local w = cf:PointToWorldSpace(V3(0, -size.Y / 2, (k / 4 - 0.5) * size.Z))
		local r = workspace:Raycast(w + V3(0, 6, 0), V3(0, -40, 0), params)
		if r then
			local g = w.Y - r.Position.Y
			hi, lo = math.max(hi, g), math.min(lo, g)
		end
	end
	return hi, lo
end

local function chainByName(name: string): any
	for _, ch in RN.Chains do
		if ch.name == name then
			return ch
		end
	end
	return nil
end

-- roads.lua's end trims (trimFor), so the sections are the ones it built
local CITY = {}
for _, c in { "A", "B", "C", "D" } do
	for r = 1, 4 do
		CITY[c .. r] = true
	end
end
CITY.V1, CITY.VG = true, true
local ringSet = {}
local ringChain = chainByName("Ring")
for _, n in ringChain.nodes do
	ringSet[n] = true
end
local function trimFor(name: string, ch: any): number
	if CITY[name] then
		return 18
	elseif ringSet[name] and ch ~= ringChain then
		return 32
	end
	for _, other in RN.Chains do
		if other ~= ch then
			for i = 2, #other.nodes - 1 do
				if other.nodes[i] == name then
					return other.width / 2 - 1
				end
			end
		end
	end
	return 0
end
local function chainSections(ch: any): { any }
	local pts = {}
	for i, n in ch.nodes do
		pts[i] = RN.Nodes[n] + V3(0, TOP, 0)
	end
	local t0, t1 = trimFor(ch.nodes[1], ch), trimFor(ch.nodes[#pts], ch)
	if t0 > 0 then
		pts[1] = pts[1] + (pts[2] - pts[1]).Unit * t0
	end
	if t1 > 0 then
		pts[#pts] = pts[#pts] + (pts[#pts - 1] - pts[#pts]).Unit * t1
	end
	return L.sections(pts, nil, false)
end

-- a beam whose top face centre line runs a -> b (roads.lua's L.beam), extended e0 before a and e1 past b
local function beamCF(a: Vector3, b: Vector3, up: Vector3, h: number, e0: number, e1: number): (CFrame, number)
	local look = (b - a).Unit
	local rightV = look:Cross(up).Unit
	local upV = rightV:Cross(look).Unit
	local a2, b2 = a - look * e0, b + look * e1
	return CFrame.fromMatrix((a2 + b2) / 2 - upV * (h / 2), rightV, upV, -look), (b2 - a2).Magnitude
end

local function newPiece(proto: BasePart, cf: CFrame, size: Vector3, spec: string, parent: Instance): BasePart
	local p = proto:Clone()
	for k in p:GetAttributes() do
		p:SetAttribute(k, nil)
	end
	for _, t in CollectionService:GetTags(p) do
		CollectionService:RemoveTag(p, t)
	end
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	p.Size = size
	p.CFrame = cf
	p:SetAttribute("BarrierGap", spec)
	CollectionService:AddTag(p, TAG)
	p.Parent = parent
	return p
end

local built, problems = 0, 0
local function place(spec: any, proto: BasePart, parent: Instance, cf: CFrame, size: Vector3, allow: { Instance }, label: string, dry: boolean)
	local c = conflicts(cf, size, allow)
	local a = cf:PointToWorldSpace(V3(0, 0, size.Z / 2))
	local b = cf:PointToWorldSpace(V3(0, 0, -size.Z / 2))
	local rd, rid = routeNear(a, b)
	local hi, lo = groundGap(cf, size)
	local where = string.format("(%.1f, %.1f, %.1f) -> (%.1f, %.1f, %.1f), %.1f long, %.2f x %.2f", a.X, a.Y, a.Z, b.X, b.Y, b.Z, size.Z, size.X, size.Y)
	if #c > 0 then
		problems += 1
		say("  %s %s: NOT BUILT, in the way: %s", spec.name, label, table.concat(c, ", "))
		return false
	elseif rd < ROUTE_CLEAR then
		problems += 1
		say("  %s %s: NOT BUILT, race route %s %.1f studs away", spec.name, label, rid, rd)
		return false
	end
	say("  %s %s: %s%s; nearest race route %s %.0f; bottom vs terrain %+.2f .. %+.2f", spec.name, label, if dry then "would build " else "built ", where, rid, rd, lo, hi)
	table.insert(planned, { cf = cf, size = size })
	if not dry then
		newPiece(proto, cf, size, spec.name, parent)
	end
	built += 1
	return true
end

local function lineFill(spec: any, dry: boolean)
	local folder = folderAt(spec.folder)
	if not folder then
		problems += 1
		say("  %s: NOT BUILT, no Map.Roads.%s", spec.name, spec.folder)
		return
	end
	local proto, e, dir = anchorAt(folder, spec.at)
	if not proto or not e or not dir then
		problems += 1
		say("  %s: NOT BUILT, no barrier end at (%.1f, %.1f) in Map.Roads.%s (map changed?)", spec.name, spec.at.X, spec.at.Z, spec.folder)
		return
	end
	local want = spec.to - e
	local len = want:Dot(dir)
	local off = (want - dir * len).Magnitude
	if len < 0.5 or off > 0.25 then
		problems += 1
		say("  %s: NOT BUILT, the stop point isn't ahead of the barrier end on its line (along %.2f, off %.2f)", spec.name, len, off)
		return
	end
	local allow: { Instance } = { proto }
	if spec.meet then
		local found, part = insideAnyBarrier(spec.meet)
		if not found then
			problems += 1
			say("  %s: NOT BUILT, no barrier to meet at (%.1f, %.1f)", spec.name, spec.meet.X, spec.meet.Z)
			return
		end
		if part then
			table.insert(allow, part)
		end
	end
	local start = e - dir * TOUCH
	local stop = e + dir * len + dir * (if spec.meet then TOUCH else 0)
	local size = V3(proto.Size.X, proto.Size.Y, (stop - start).Magnitude)
	local rot = proto.CFrame - proto.CFrame.Position
	place(spec, proto, folder, rot + (start + stop) / 2, size, allow, "line", dry)
end

local function rampFill(spec: any, dry: boolean)
	local ch = chainByName(spec.chain)
	if not ch then
		problems += 1
		say("  %s: NOT BUILT, no chain %s", spec.name, spec.chain)
		return
	end
	local folder = map().Roads.Flyovers:FindFirstChild(spec.chain)
	if not folder then
		problems += 1
		say("  %s: NOT BUILT, no Map.Roads.Flyovers.%s", spec.name, spec.chain)
		return
	end
	local secs = chainSections(ch)
	local s = spec.side * (ch.width / 2 + 1)
	local i0, i1 = spec.secs[1], spec.secs[2]
	-- the FlyBarrier this stretch meets: its end 0.4 past the section at the far end (start) / near end (end)
	local flySec = if spec.cut.at == 1 then i1 else i0
	local flyEnd = L.secPoint(secs[flySec], s) + L.secUp(secs[flySec]) * 1.1
	local proto: BasePart? = nil
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") and p.Name == "FlyBarrier" and not CollectionService:HasTag(p, TAG) then
			local a, b = ends(p)
			if math.min((a - flyEnd).Magnitude, (b - flyEnd).Magnitude) < 0.8 then
				proto = p
			end
		end
	end
	if not proto then
		problems += 1
		say("  %s: NOT BUILT, no FlyBarrier end at section %d (%.1f, %.1f)", spec.name, flySec, flyEnd.X, flyEnd.Z)
		return
	end
	local allow: { Instance } = { proto }
	if spec.meet then
		local found, part = insideAnyBarrier(spec.meet)
		if not found then
			problems += 1
			say("  %s: NOT BUILT, no barrier to meet at (%.1f, %.1f)", spec.name, spec.meet.X, spec.meet.Z)
			return
		end
		if part then
			table.insert(allow, part)
		end
	end
	-- pieces from the FlyBarrier outwards, widths alternating round the proto's
	local w0 = proto.Size.X
	local wAlt = if w0 >= 2.04 then w0 - SEP else w0 + SEP
	local h = proto.Size.Y
	local order = {}
	if spec.cut.at == 1 then
		for i = i1 - 1, i0, -1 do
			table.insert(order, i)
		end
	else
		for i = i0, i1 - 1 do
			table.insert(order, i)
		end
	end
	for k, i in order do
		local s1, s2 = secs[i], secs[i + 1]
		local up = L.secUp(s1)
		local a, b = L.secPoint(s1, s) + up * 3.2, L.secPoint(s2, s) + up * 3.2
		local e0, e1 = 0.4, 0.4
		-- the cut: the segment that crosses the other barrier's face stops at it
		local cutHere = (spec.cut.at == 1 and i == i0) or (spec.cut.at == 2 and i == i1 - 1)
		if cutHere then
			local axis, value = spec.cut.axis, spec.cut.value
			local pa, pb = a[axis], b[axis]
			local t = (value - pa) / (pb - pa)
			if t <= 0 or t >= 1 then
				problems += 1
				say("  %s: NOT BUILT, the cut %s = %.1f isn't on section %d -> %d", spec.name, axis, value, i, i + 1)
				return
			end
			local c = a:Lerp(b, t)
			local look = (b - a).Unit
			-- the oblique end face's far corner reaches the cut plane
			local n = if axis == "X" then V3(1, 0, 0) else V3(0, 0, 1)
			local cosA = math.abs(look:Dot(n))
			local slack = (w0 / 2) * math.sqrt(math.max(0, 1 - cosA * cosA)) / math.max(cosA, 0.2) + TOUCH
			if spec.cut.at == 1 then
				a, e0 = c, slack
			else
				b, e1 = c, slack
			end
		end
		local cf, len = beamCF(a, b, up, h, e0, e1)
		local w = if k % 2 == 1 then wAlt else w0
		if not place(spec, proto, folder, cf, V3(w, h, len), allow, string.format("ramp %d->%d", i, i + 1), dry) then
			return -- the rest of this stretch would hang loose
		end
	end
end

local function apply(dry: boolean)
	built, problems = 0, 0
	table.clear(planned)
	local existing = CollectionService:GetTagged(TAG)
	if #existing > 0 then
		say("already built: %d tagged pieces (run \"undo\" first to build again)", #existing)
		return
	end
	say("%s: %d corners", if dry then "DRY RUN (nothing changed)" else "BUILT", #SPECS)
	for _, spec in SPECS do
		if spec.kind == "line" then
			lineFill(spec, dry)
		else
			rampFill(spec, dry)
		end
	end
	say("%d pieces %s, %d problems", built, if dry then "to build" else "built", problems)
	say("left open on purpose:")
	for _, s in SKIPPED do
		say("  %s", s)
	end
end

local function undo()
	local n = 0
	for _, p in CollectionService:GetTagged(TAG) do
		if p:IsDescendantOf(workspace) then
			p:Destroy()
			n += 1
		end
	end
	say("undo: %d pieces deleted", n)
end

return function(mode: string?): string
	mode = mode or "dry"
	table.clear(out)
	if game.PlaceId ~= MAIN then
		return "REFUSED: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not the main place"
	end
	if game:GetService("RunService"):IsRunning() then
		return "REFUSED: run it in edit mode, not in a play test"
	end
	if not map() or not map():FindFirstChild("Roads") then
		return "REFUSED: no workspace.Map.Roads"
	end
	if mode == "apply" then
		CHS:SetWaypoint("Before barrier gaps")
		apply(false)
		CHS:SetWaypoint("Barrier gaps closed")
	elseif mode == "undo" then
		CHS:SetWaypoint("Before barrier gaps undo")
		undo()
		CHS:SetWaypoint("Barrier gaps undone")
	else
		apply(true)
	end
	return table.concat(out, "\n")
end
