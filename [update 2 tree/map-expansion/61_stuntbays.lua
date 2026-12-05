-- map-expansion/61_stuntbays.lua: STUNTS BUILT INTO THE HIGHWAYS (the user, 2026-11-21, of stunt pieces set down on open
-- ground: "you have some random loop randomly placed not incorporated in the road"; asked what first: "Road stunts
-- first"). A STUNT BAY = a stretch of a ground-level highway whose barrier on one side is opened, a paved apron beside
-- the deck there (level with it, tapering in and out, its own barrier round the outside), and on the apron, in the line
-- of travel: a ground boost pad, then a stunt of the game's own (Map.StuntPark: a kicker ramp and a landing, the Loop,
-- the HalfPipe, the WallRideTunnel; their Ramp / Stick / RideWall / NightLight tags come with the copy). A car on the
-- highway steers right onto the apron, takes the stunt and steers back on: nothing stands on the deck itself.
-- Only on straight stretches, clear of every other road, on level ground, 1,600+ apart on one road, never behind a
-- road block. The barrier pieces and lamps taken out are kept in ServerStorage.MXRemoved.StuntBays<tag> for "undo".
-- Written directly by the planning session under the user's deadline.
--   C.run("61_stuntbays.lua", mode)   mode "dry" | "apply" | "undo"; owns Map.MXLand.StuntBays<tag>. Region: _G.MX_REGION.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local CS = game:GetService("CollectionService")
local NAME = "StuntBays" .. tostring(W.tag)
local land = L.folder(map, "MXLand")
local roadsRoot = map.Roads:FindFirstChild(W.root)
assert(roadsRoot, "the region's roads do not stand")
local removedRoot = C.removed(NAME)
local function undo(): string
	local f = land:FindFirstChild(NAME)
	local back = 0
	for _, o in removedRoot:GetChildren() do
		local parent = roadsRoot:FindFirstChild(o:GetAttribute("MXChain") or "")
		if parent then
			o.Parent = parent
			back += 1
		end
	end
	local cut = 0
	for _, d in roadsRoot:GetDescendants() do
		if d:GetAttribute("MXBay") then
			d:Destroy()
			cut += 1
		end
	end
	if f then f:Destroy() end
	return ("%d barrier pieces and lamps back, %d trimmed copies gone"):format(back, cut)
end
if mode ~= "dry" then
	C.waypoint("Before MX stunt bays (" .. mode .. ")")
	local r = undo()
	if mode == "undo" then
		C.waypoint("MX stunt bays (undo)")
		return "undo: " .. r
	end
end
local SP = map:FindFirstChild("StuntPark")
assert(SP, "Map.StuntPark is not there")
local HALF = 33
local KINDS = {
	loop = { want = 2, len = 430, width = 200, model = SP:FindFirstChild("Loop") },
	pipe = { want = 2, len = 720, width = 124, model = SP:FindFirstChild("HalfPipe") },
	tunnel = { want = 2, len = 480, width = 90, model = SP:FindFirstChild("WallRideTunnel") },
	jump = { want = 8, len = 440, width = 56 },
}
local ORDER = { "loop", "pipe", "tunnel", "jump" }
local TAPER, APART = 130, 1600
local ramps = SP:FindFirstChild("Ramps")
local kicker, landing
for _, d in (if ramps then ramps:GetChildren() else {}) do
	if d.Name == "Kicker" and (not kicker or d.Size.X > kicker.Size.X) then kicker = d end
	if d.Name == "MegaLanding" then landing = d end
end
local pad
local lb = map:FindFirstChild("LoopBoosts")
for _, d in (if lb then lb:GetDescendants() else {}) do
	if d:IsA("BasePart") and d.Name == "BoostPad" then pad = d break end
end
local terr = RaycastParams.new()
terr.FilterType = Enum.RaycastFilterType.Include
terr.FilterDescendantsInstances = { workspace.Terrain }
terr.IgnoreWater = true
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(V3(x, 700, z), V3(0, -1400, 0), terr)
	return if hit then hit.Position.Y else -99
end
-- the road blocks: nothing beyond them
local blocks = {}
local rb = land:FindFirstChild("RoadBlocks")
for _, b in (if rb then rb:GetChildren() else {}) do table.insert(blocks, b.Position) end
local function closed(x: number, z: number): boolean
	for _, b in blocks do
		if b.X < 0 and x < b.X + 200 then return true end
		if b.X > 0 and x > b.X - 200 and math.abs(z - b.Z) < 900 then return true end
	end
	return false
end
-- THE PLAN: straight stretches of the open ground-level highways, a bay on the right of one direction of travel
local plan, notes, perKind = {}, {}, {}
local takenAt = {}
local rng = Random.new(6101)
local stretches = {}
for _, ch in W.Chains do
	local folder = roadsRoot:FindFirstChild(ch.name)
	if ch.kind == "highway" and not ch.raised and not ch.district and folder and not string.find(ch.name, "Stub") then
		local i = 1
		while i < #ch.pts do
			local a = ch.pts[i]
			local d0 = (V3(ch.pts[i + 1].X, 0, ch.pts[i + 1].Z) - V3(a.X, 0, a.Z)).Unit
			local j = i + 1
			while j < #ch.pts do
				local d1 = (V3(ch.pts[j + 1].X, 0, ch.pts[j + 1].Z) - V3(ch.pts[j].X, 0, ch.pts[j].Z)).Unit
				if d1:Dot(d0) < 0.99999 or math.abs(ch.pts[j + 1].Y - ch.pts[j].Y) > 0.01 then break end
				j += 1
			end
			local b = ch.pts[j]
			local len = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
			if len >= 900 and math.abs(b.Y - a.Y) < 0.01 then table.insert(stretches, { ch = ch, folder = folder, a = a, dir = d0, len = len }) end
			i = j
		end
	end
end
local function tryBay(kind: string, st: any, s0: number, sgn: number): any?
	local K = KINDS[kind]
	local td = st.dir * sgn
	local right = V3(-st.dir.Z, 0, st.dir.X) * sgn
	-- (the bay runs from q0 along its direction of travel)
	local q0 = V3(st.a.X, st.a.Y, st.a.Z) + st.dir * (if sgn > 0 then s0 else s0 + K.len)
	local mid = q0 + td * (K.len / 2) + right * (HALF + K.width / 2)
	if closed(mid.X, mid.Z) or W.sdf(mid.X, mid.Z) > -(K.width + 160) then return nil end
	for _, t in takenAt do
		if (t - mid).Magnitude < APART then return nil end
	end
	local deckTop = st.a.Y + W.TOP
	local lo, hi = math.huge, -math.huge
	for i = -2, 2 do
		for j = 0, 2 do
			local p = q0 + td * (K.len / 2 + i * (K.len / 2 + TAPER) / 2) + right * (HALF + 4 + j * (K.width + 6) / 2)
			local g = ground(p.X, p.Z)
			lo, hi = math.min(lo, g), math.max(hi, g)
		end
	end
	if hi - lo > 2.2 or hi > deckTop + 0.4 or lo < deckTop - 3.2 then return nil end
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { workspace.Terrain, st.folder }
	for _, f in land:GetChildren() do
		if string.find(f.Name, "^Roadside") then table.insert(skip, f) end
	end
	op.FilterDescendantsInstances = skip
	local boxCF = CFrame.lookAt(V3(mid.X, deckTop + 60, mid.Z) + right * 8, V3(mid.X, deckTop + 60, mid.Z) + right * 8 + td)
	if #workspace:GetPartBoundsInBox(boxCF, V3(K.width + 24, 240, K.len + 2 * TAPER + 60), op) > 0 then return nil end
	return { kind = kind, K = K, st = st, q0 = q0, td = td, right = right, mid = mid, deckTop = deckTop, sgn = sgn }
end
for _, kind in ORDER do
	perKind[kind] = 0
	local K = KINDS[kind]
	if kind == "jump" or K.model then
		for try = 1, 500 do
			if perKind[kind] >= K.want or #stretches == 0 then break end
			local st = stretches[rng:NextInteger(1, #stretches)]
			local room = st.len - K.len - 2 * (TAPER + 60)
			if room > 0 then
				local bay = tryBay(kind, st, TAPER + 60 + rng:NextNumber(0, room), if rng:NextNumber() < 0.5 then 1 else -1)
				if bay then
					table.insert(plan, bay)
					table.insert(takenAt, bay.mid)
					perKind[kind] += 1
					table.insert(notes, ("%s bay on the %s at (%.0f, %.0f), heading (%.2f, %.2f)"):format(kind, st.ch.name, bay.mid.X, bay.mid.Z, bay.td.X, bay.td.Z))
				end
			end
		end
	end
end
local head = ("%s: %d bays (loop %d, half pipe %d, tunnel %d, jump %d) on %d straight stretches\n  %s"):format(NAME, #plan, perKind.loop or 0, perKind.pipe or 0, perKind.tunnel or 0,
	perKind.jump or 0, #stretches, table.concat(notes, "\n  "))
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end

-- BUILDING
local folder = L.folder(land, NAME)
local DECK = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(82, 82, 84), Anchored = true, CanTouch = false, CastShadow = false,
	TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
local WALL = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(181, 181, 185), Anchored = true, CanTouch = false, CastShadow = false,
	TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
local function part(props: any, name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	for k, v in props do (p :: any)[k] = v end
	p.Name, p.Size, p.CFrame = name, size, cf
	p:SetAttribute("MX", true)
	p.Parent = parent
	return p
end
-- a model's foot against the ground it stands on in the stunt park
local function footGap(m: Instance, cf: CFrame, size: Vector3): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { m }
	local hit = workspace:Raycast(cf.Position + V3(size.X / 2 + 6, 40, 0), V3(0, -300, 0), rp)
	local g = if hit then hit.Position.Y else cf.Position.Y - size.Y / 2
	return (cf.Position.Y - size.Y / 2) - g
end
local stats = { barriers = 0, lamps = 0, parts = 0, trees = 0 }
for n, bay in plan do
	local K, q0, td, right, top = bay.K, bay.q0, bay.td, bay.right, bay.deckTop
	local f = L.folder(folder, ("%s_%02d"):format(bay.kind, n))
	local function at(s: number, t: number, y: number): Vector3
		return V3(q0.X, y, q0.Z) + td * s + right * t
	end
	local function face(p: Vector3): CFrame
		return CFrame.lookAt(p, p + td)
	end
	-- 1. the highway's barrier opened from the taper's start to its end; lamps on the apron go
	local s0, s1 = -TAPER, K.len + TAPER
	for _, d in bay.st.folder:GetChildren() do
		local pos = if d:IsA("BasePart") then d.Position elseif d:IsA("Model") then d:GetPivot().Position else nil
		if pos then
			local rel = V3(pos.X - q0.X, 0, pos.Z - q0.Z)
			local s, t = rel:Dot(td), rel:Dot(right)
			if d:IsA("BasePart") and d.Name == "Barrier" and t > HALF - 2 and t < HALF + 4 then
				local half = d.Size.Z / 2
				local a, b = s - half, s + half
				if b > s0 and a < s1 then
					for _, keep in { { a, math.min(b, s0) }, { math.max(a, s1), b } } do
						if keep[2] - keep[1] > 1 then
							local c = d:Clone()
							c.Size = V3(d.Size.X, d.Size.Y, keep[2] - keep[1])
							c.CFrame = d.CFrame + td * ((keep[1] + keep[2]) / 2 - s)
							c:SetAttribute("MXBay", true)
							c.Parent = d.Parent
						end
					end
					d:SetAttribute("MXChain", bay.st.ch.name)
					d.Parent = removedRoot
					stats.barriers += 1
				end
			elseif d:IsA("Model") and t > HALF - 2 and t < HALF + K.width + 8 and s > s0 - 10 and s < s1 + 10 then
				d:SetAttribute("MXChain", bay.st.ch.name)
				d.Parent = removedRoot
				stats.lamps += 1
			end
		end
	end
	-- 2. the apron: a slab beside the deck, and its two tapers in steps; its outer barrier
	local y = top - 1 - 0.03
	part(DECK, "Apron", V3(K.width + 1, 2, K.len), face(at(K.len / 2, HALF + K.width / 2 - 0.5, y)), f)
	local STEPS = 5
	for k = 1, STEPS do
		local w = K.width * (STEPS - k + 0.5) / STEPS
		local l = TAPER / STEPS
		part(DECK, "Apron", V3(w + 1, 2, l + 0.02), face(at(-(k - 0.5) * l, HALF + w / 2 - 0.5, y - 0.01 * (k % 2))), f)
		part(DECK, "Apron", V3(w + 1, 2, l + 0.02), face(at(K.len + (k - 0.5) * l, HALF + w / 2 - 0.5, y - 0.01 * (k % 2))), f)
	end
	part(WALL, "Barrier", V3(2, 4, K.len), face(at(K.len / 2, HALF + K.width + 1, top + 1.1)), f)
	local diag = math.sqrt(TAPER ^ 2 + K.width ^ 2)
	for _, e in { { -TAPER / 2, 1 }, { K.len + TAPER / 2, -1 } } do
		local c = at(e[1], HALF + K.width / 2 + 1, top + 1.1)
		local along = (td * TAPER * e[2] + right * K.width).Unit
		part(WALL, "Barrier", V3(2, 4, diag), CFrame.lookAt(c, c + along), f)
	end
	-- 3. the ground boost, then the stunt, in the apron's middle line
	-- (F5 2026-11-24, 82_jump_fixes.lua: a jump bay's pad stands on the run-out past its landing; a tunnel bay has none)
	local lane = HALF + K.width / 2
	local JF = C.run("82_jump_fixes.lua", "lib")
	if pad and bay.kind ~= "tunnel" then
		local c = pad:Clone()
		local p = at(if bay.kind == "jump" then 150 + JF.DESIGN.bay.padS else 36, lane, top + c.Size.Y / 2 + 0.02)
		c.CFrame = face(p)
		c.Anchored = true
		c:SetAttribute("MX", true)
		c.Parent = f
	end
	if bay.kind == "jump" then
		-- (F5 2026-11-24) the fixed form: a LAUNCH plate, a long solid landing and its back wedge (82_jump_fixes.lua's
		-- plan, the kicker's place at 150 as before); the park's kicker + landing are no longer copied
		local id = f.Name
		local plan = JF.planBay({ CFrame = CFrame.lookAt(at(150, lane, top), at(150, lane, top) + td) }, top - 0.03, id)
		local jf = Instance.new("Folder")
		jf.Name = "JumpFix"
		jf:SetAttribute("JumpFix", id)
		jf:SetAttribute("JumpFixBy", "61")
		jf.Parent = f
		JF.lay(jf, plan.specs, id)
		JF.layArc(jf, plan.arc, id)
		if false and kicker and landing then -- (the old copy, kept for reference)
			for _, e in { { kicker, 150 }, { landing, 150 + 150 } } do
				local src = e[1]
				local flat = V3(src.CFrame.LookVector.X, 0, src.CFrame.LookVector.Z).Unit
				local tilt = CFrame.lookAt(Vector3.zero, flat):ToObjectSpace(src.CFrame.Rotation)
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = { ramps }
				local hit = workspace:Raycast(src.Position + V3(0, 30, 0), V3(0, -200, 0), rp)
				local up = src.Position.Y - (if hit then hit.Position.Y else src.Position.Y - 4)
				local c = src:Clone()
				c.Size = V3(math.min(src.Size.X, K.width - 12), src.Size.Y, src.Size.Z)
				c.CFrame = face(at(e[2], lane, top + up)) * tilt
				c.Anchored = true
				c:SetAttribute("MX", true)
				c.Parent = f
			end
		end
	else
		local src = K.model
		local cf, size = src:GetBoundingBox()
		local gap = footGap(src, cf, size)
		local m = src:Clone()
		-- its long axis (the box's Z) along the line of travel, its foot as it stands in the stunt park
		local want = CFrame.lookAt(at(K.len / 2 + 20, lane, top + gap + size.Y / 2), at(K.len / 2 + 20, lane, top + gap + size.Y / 2) + td)
		m:PivotTo(want * cf:ToObjectSpace(m:GetPivot()))
		m:SetAttribute("MX", true)
		m.Parent = f
		if bay.kind == "tunnel" then
			-- (F5 2026-11-24) the opt-in tube guide on its panels (AChassis/Arcade "TUBE") and a lead wedge at each mouth
			local panels = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "TunnelPanel" then
					d:SetAttribute("StickGuide", "tube")
					table.insert(panels, d)
				end
			end
			local plan = JF.planTube(panels, top - 0.03)
			local jf = Instance.new("Folder")
			jf.Name = "JumpFix"
			jf:SetAttribute("JumpFix", f.Name)
			jf:SetAttribute("JumpFixBy", "61")
			jf.Parent = f
			JF.lay(jf, plan.specs, f.Name)
		end
	end
	stats.parts += C.count(f)
	-- 4. roadside trees on the apron go
	for _, rf in land:GetChildren() do
		if string.find(rf.Name, "^Roadside") then
			for _, t in rf:GetChildren() do
				local q = t:GetPivot().Position
				local rel = V3(q.X - q0.X, 0, q.Z - q0.Z)
				local s, tt = rel:Dot(td), rel:Dot(right)
				if s > s0 - 12 and s < s1 + 12 and tt > 0 and tt < HALF + K.width + 16 then
					t:Destroy()
					stats.trees += 1
				end
			end
		end
	end
end
C.waypoint("MX stunt bays " .. NAME)
return ("%s\nbuilt: %d parts; %d barrier pieces opened, %d lamps and %d roadside trees made way"):format(head, stats.parts, stats.barriers, stats.lamps, stats.trees)
