-- map-expansion/81_skydive_launch.lua (contract V2, SKYDIVE 2 2026-11-23; REWORKED: SKYDIVE 3 2026-11-26, contract V3:
-- contracts/V3_skydive_intro.md section 6 S5; report reports/V3_S.md): THE SKYDIVE'S MAP PIECES. Everything it makes in the
-- map is in ONE folder, Map.MXLand.Skydive2 (attribute SkyBuild = 3), plus one asset folder for the clients:
--   Pads     one per row of SkydiveConfig.Launch.Pads (read from the PUSHED Shared modules, so the map and the server never
--            differ): a painted disc on the surface found there by a ray (the runway's deck; the islet's sand), its top 0.04 over
--            it, NOT solid, not queried, no shadow; an orange disc, a dark inner disc, a white arrow, the word SKYDIVE (a
--            SurfaceGui) and a studs-sized BillboardGui over it. SKYDIVE 3: pad 1 stands in front of THE BOUNCER (z 5346).
--   Bouncer  THE BOUNCER: a clone of ServerStorage.ToolboxProps.SkyIntake.Bouncer (Toolbox 10563852073, an inflatable bouncy
--            castle: ONE MeshPart "Meshes/HIELERA" + its unseen collision parts; zero scripts by the coordinator's scan, and this
--            builder refuses a clone that holds one) placed by SkydiveConfig.Intro.Bouncer: across the runway's end, the
--            blue mat (the mesh's own -X end) toward -Z (the oncoming car), sunk Sink into the deck. The mesh is not solid
--            (CanCollide false as it came, CanQuery off, CanTouch off); the unseen collision parts STAY SOLID (a car cannot
--            drive through the castle or off the runway's end through it) and queryable (the car's own ground rays see them),
--            CanTouch off, no shadow. No light. Model attributes Bouncer = true, AssetId; ModelStreamingMode Persistent;
--            PrimaryPart = the mesh; pivot = the footprint's centre on the runway's top, its +Z toward the runway's end.
--   Rings    one Model per ring of Skydive.rings() (18: SKYDIVE 3's winding line of fifteen lying flat down the fall, and the
--            canopy's three upright round the islet): 12 lens segments each, the line cyan and white, the canopy's gold and
--            white; not solid, not queried, no shadow; pivot = the ring's frame; attributes Radius, Index, Stack; tag SkyRing
--            (never StuntRing: RingService pays cash for those); ModelStreamingMode Persistent.
--   ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket   the lifejacket every client and the server clone (SkydiveService
--            puts it on the real body, the film on its copy): a clone of ServerStorage.ToolboxProps.SkyIntake.LifeJacket (Toolbox
--            78161964260268: three MeshParts), PrimaryPart = the red body, its PIVOT = THE FITTING FRAME, measured here from the
--            vest's own geometry (below): vest:PivotTo(upperTorso.CFrame) puts it on a torso 2 wide (scale by the torso's width
--            / 2 for others). Anchored, not solid, not queried, not touched, massless, no shadow. THE ONE PLACE the frame is
--            written. An override, if the measured frame is wrong in the coordinator's look: _G.SKY3_VEST = { front = "+Z",
--            up = "+Y" } (axes of the red body's own frame) before "apply".
-- Where it runs from: the place as it is today (2026-11-27) has SKYDIVE 2's folder in ServerStorage.MXRemoved.SkydiveOff and
-- nothing under Map.MXLand. THIS BUILDER ASSUMES NOTHING: "apply" builds Map.MXLand.Skydive2 fresh; a Skydive2 that stands
-- under Map.MXLand without SkyBuild = 3 (SKYDIVE 2's, if the coordinator moved it back) is taken out to
-- ServerStorage.MXRemoved.Skydive3 (kept; "undo" puts it back); ServerStorage.MXRemoved.SkydiveOff is never touched.
-- The old ten rings of 31_skyshop.lua (Map.MXLand.SkyShop.Rings), if they stand, go to ServerStorage.MXRemoved.Skydive2 as
-- before.
-- C.run("fixes/stage_skydive3/build/81_skydive_launch.lua", mode): "dry" (the plan, the measurements, the place's checks;
-- nothing written) | "apply" (undo of an earlier apply, build, the checks) | "undo" | "check". Region "sky": _G.MX_REGION = "sky".
-- Run it AFTER the push of the SKYDIVE 3 stage (it reads the pads, the rings and Intro from the pushed modules).
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
assert(C.region == "sky", ("81_skydive_launch.lua builds in the sky region only: _G.MX_REGION = \"sky\" (the region is %s)"):format(tostring(C.region)))
local map = C.map
local L = C.lib()
local V3 = Vector3.new
local CF = CFrame.new
local RGB = Color3.fromRGB
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local NAME, REC, REC3, BUILD = "Skydive2", "Skydive2", "Skydive3", 3
local land = map:FindFirstChild("MXLand")
local state = { mode = mode, phase = "start", finished = false, result = nil :: string?, measured = {} :: { string } }
_G.MX_Skydive3 = state
local function done(text: string): string
	state.result, state.finished, state.phase = text, true, "done"
	return text
end
local function measured(s: string)
	table.insert(state.measured, s)
end

local ORANGE, DARK, WHITE, CYAN, GOLD = RGB(255, 150, 60), RGB(44, 48, 56), RGB(240, 240, 236), RGB(95, 227, 255), RGB(240, 200, 80)
local RING_TUBE, RING_SEGMENTS = 2.6, 12
local made = 0
local function tick()
	made += 1
	if made % 60 == 0 then
		task.wait() -- (yields: Studio stays answering)
	end
end

----------------------------------------------------------------------------------------
-- THE DATA: the pushed Shared modules, required from a throw-away copy (in edit mode a plain require hands back a copy cached
-- before the last push: 66_quests_mx.lua's lesson)
----------------------------------------------------------------------------------------
local function data(): (any?, string?)
	local shared = RS:FindFirstChild("Shared")
	if not shared or not shared:FindFirstChild("SkydiveConfig") or not shared:FindFirstChild("Skydive") then
		return nil, "ReplicatedStorage.Shared.SkydiveConfig / Skydive are not in the place: push the SKYDIVE 3 stage first"
	end
	local tmp = Instance.new("Folder")
	tmp.Name = "__Skydive3Probe"
	shared.SkydiveConfig:Clone().Parent = tmp
	shared.Skydive:Clone().Parent = tmp
	tmp.Parent = RS
	local ok, res = pcall(function()
		local S = require(tmp.Skydive)
		local K = S.Config
		assert(K.Intro and K.Intro.Bouncer and K.Course and S.diveStart, "the pushed SkydiveConfig / Skydive have no SKYDIVE 3 blocks (Intro, Course, diveStart): push the stage")
		return { K = K, pads = K.Launch.Pads, apex = K.Launch.Apex, rings = S.rings(), islet = K.Land.Islet, bouncer = K.Intro.Bouncer, vest = K.Intro.Vest,
			runway = K.World.Runway, street = K.World.Street }
	end)
	tmp:Destroy()
	if not ok then
		return nil, "the pushed Skydive modules do not run: " .. tostring(res)
	end
	return res, nil
end

local function intake(name: string): Instance?
	local tp = SS:FindFirstChild("ToolboxProps")
	local f = tp and tp:FindFirstChild("SkyIntake")
	return f and f:FindFirstChild(name)
end

local function scriptsIn(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			n += 1
		end
	end
	return n
end

local function mine(): Instance?
	local f = land and land:FindFirstChild(NAME)
	if f and f:GetAttribute("SkyBuild") == BUILD then
		return f
	end
	return nil
end

local function solidParams(extra: { Instance }?): OverlapParams
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, n in { "Cars", "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(skip, f)
		end
	end
	local m = land and land:FindFirstChild(NAME)
	if m then
		table.insert(skip, m)
	end
	for _, e in extra or {} do
		table.insert(skip, e)
	end
	op.FilterDescendantsInstances = skip
	op.RespectCanCollide = true
	return op
end

-- the surface under a point: (y, what) by a ray from 6 over it (our folder left out)
local function surface(p: Vector3): (number?, string)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.RespectCanCollide = true
	rp.IgnoreWater = true
	local skip: { Instance } = {}
	local m = land and land:FindFirstChild(NAME)
	if m then
		table.insert(skip, m)
	end
	rp.FilterDescendantsInstances = skip
	local res = workspace:Raycast(p + V3(0, 6, 0), V3(0, -14, 0), rp)
	if not res then
		return nil, "nothing"
	end
	return res.Position.Y, res.Instance:GetFullName()
end

----------------------------------------------------------------------------------------
-- THE BOUNCER: where it goes (from Intro.Bouncer and the mesh's own size), and its pieces
----------------------------------------------------------------------------------------
local function bouncerParts(m: Instance): (MeshPart?, { BasePart })
	local mesh: MeshPart? = nil
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") and d.Name == "Meshes/HIELERA" then
			mesh = d
			break
		end
	end
	if not mesh then -- (else the biggest seen MeshPart)
		local best = -1
		for _, d in m:GetDescendants() do
			if d:IsA("MeshPart") and d.Transparency < 1 and d.Size.X * d.Size.Y * d.Size.Z > best then
				best, mesh = d.Size.X * d.Size.Y * d.Size.Z, d
			end
		end
	end
	local others: { BasePart } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= mesh then
			table.insert(others, d)
		end
	end
	return mesh, others
end

-- the mesh's frame in the world: its -X (the blue mat's end) toward -Z, up = up, its bottom Sink under the runway's top
local function bouncerFrame(d: any, mesh: MeshPart): CFrame
	local B = d.bouncer
	local c = B.Centre
	local y = d.street - B.Sink + mesh.Size.Y / 2
	-- (local +X -> world +Z, so local -X, the mat, -> world -Z)
	return CFrame.fromMatrix(V3(c.X, y, c.Z), V3(0, 0, 1), V3(0, 1, 0))
end

----------------------------------------------------------------------------------------
-- THE LIFEJACKET's fitting frame, measured from its own geometry (the red body's frame): the thin axis is front-back; the
-- black strap (its buckle) lies on the FRONT side of the body's middle and LOW on the up axis (a waist strap): front =
-- toward the strap along the thin axis, up = away from the strap along whichever of the other two axes it is furthest off
-- the middle. Every number is printed (state.measured). The origin: the whole model's box centre, moved up so that the
-- vest's top edge stands 0.05 over the top of an R15 UpperTorso of height 1.6 at scale 1 (a torso centre is 0.8 under its
-- top).
----------------------------------------------------------------------------------------
local AXES = { X = V3(1, 0, 0), Y = V3(0, 1, 0), Z = V3(0, 0, 1) }
local function axisName(v: Vector3): string
	for n, a in AXES do
		if v:Dot(a) > 0.99 then
			return "+" .. n
		elseif v:Dot(a) < -0.99 then
			return "-" .. n
		end
	end
	return tostring(v)
end
local function parseAxis(s: any): Vector3?
	if type(s) ~= "string" or #s ~= 2 then
		return nil
	end
	local a = AXES[string.sub(s, 2, 2)]
	if not a then
		return nil
	end
	return if string.sub(s, 1, 1) == "-" then -a else a
end

local function vestFrame(model: Model): (CFrame?, BasePart?, string)
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if #parts == 0 then
		return nil, nil, "no parts"
	end
	local function vol(p: BasePart): number
		return p.Size.X * p.Size.Y * p.Size.Z
	end
	local function lum(p: BasePart): number
		return 0.3 * p.Color.R + 0.59 * p.Color.G + 0.11 * p.Color.B
	end
	-- the red body: reddest of the big ones (R over G and B), else the biggest
	local body: BasePart = parts[1]
	local best = -math.huge
	for _, p in parts do
		local red = p.Color.R - math.max(p.Color.G, p.Color.B)
		local score = (if red > 0.25 then 10 else 0) + vol(p)
		if score > best then
			best, body = score, p
		end
	end
	local strap: BasePart? = nil
	for _, p in parts do
		if p ~= body and (strap == nil or lum(p) < lum(strap :: BasePart)) then
			strap = p
		end
	end
	local lines = {}
	for _, p in parts do
		local o = body.CFrame:PointToObjectSpace(p.Position)
		table.insert(lines, ("%s %s colour (%d, %d, %d) size (%.2f, %.2f, %.2f) at body-local (%.2f, %.2f, %.2f)%s"):format(p.Name, p.Material.Name,
			p.Color.R * 255, p.Color.G * 255, p.Color.B * 255, p.Size.X, p.Size.Y, p.Size.Z, o.X, o.Y, o.Z,
			(if p:IsA("MeshPart") then " fidelity " .. p.CollisionFidelity.Name else "") .. (if p == body then "  <- BODY" elseif p == strap then "  <- STRAP" else "")))
	end
	local s = body.Size
	local thin = if s.X <= s.Y and s.X <= s.Z then "X" elseif s.Y <= s.Z then "Y" else "Z"
	local o = if strap then body.CFrame:PointToObjectSpace((strap :: BasePart).Position) else V3(0, 0, 0)
	local comp = { X = o.X, Y = o.Y, Z = o.Z }
	local front = AXES[thin] * (if comp[thin] >= 0 then 1 else -1)
	local upName = "Y"
	local far = -1
	for _, n in { "X", "Y", "Z" } do
		if n ~= thin and math.abs(comp[n]) > far then
			far, upName = math.abs(comp[n]), n
		end
	end
	local up = AXES[upName] * (if comp[upName] <= 0 then 1 else -1)
	local why = ("thin axis %s (front toward the strap: strap at %.2f on it), up = %s (the strap %.2f along it: low)"):format(thin, comp[thin], axisName(up), comp[upName])
	if math.abs(comp[thin]) < 0.05 then
		why ..= "  AMBIGUOUS FRONT (the strap is within 0.05 of the middle on the thin axis)"
	end
	-- SEEN 2026-11-27 (the coordinator's still of the stored model with axis markers, asset 78161964260268): the shoulders are
	-- at the red body's +Y and the opening at its -Z: the strap test above reads this vest upside down (its straps' part sits
	-- 0.13 HIGH of the middle). For this asset the frame is the seen one; the fitting origin is the box's centre (the vest's
	-- shoulders 0.2 over an R15 UpperTorso's top, its hem 0.2 under it).
	local seen = model:GetAttribute("AssetId") == 78161964260268
	if seen then
		front, up = -AXES.Z, AXES.Y
		why ..= "  SEEN (asset 78161964260268): front -Z, up +Y, the origin at the box's centre"
	end
	local ov = _G.SKY3_VEST
	if type(ov) == "table" then
		local f, u = parseAxis(ov.front), parseAxis(ov.up)
		if f and u and math.abs(f:Dot(u)) < 0.01 then
			front, up = f, u
			why ..= ("  OVERRIDDEN by _G.SKY3_VEST: front %s, up %s"):format(ov.front, ov.up)
		end
	end
	-- the whole model's extent along up (in the body's frame) and its box centre
	local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, p in parts do
		local half = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = p.CFrame:PointToWorldSpace(V3(half.X * sx, half.Y * sy, half.Z * sz))
					local l = body.CFrame:PointToObjectSpace(w)
					lo = V3(math.min(lo.X, l.X), math.min(lo.Y, l.Y), math.min(lo.Z, l.Z))
					hi = V3(math.max(hi.X, l.X), math.max(hi.Y, l.Y), math.max(hi.Z, l.Z))
				end
			end
		end
	end
	local centre = (lo + hi) / 2
	local ext = hi - lo
	local height = math.abs(ext:Dot(up))
	local origin = if seen then centre else centre + up * (height / 2 - 0.85)
	-- local frame: up = +Y, front = -Z (LookVector): fromMatrix(pos, X, Y) with Z = X x Y = -front
	local right = up:Cross(-front)
	local localCF = CFrame.fromMatrix(origin, right, up)
	local world = body.CFrame * localCF
	table.insert(lines, why)
	table.insert(lines, ("the vest's box in the body's frame: (%.2f, %.2f, %.2f); height along up %.2f; the fitting origin (%.2f, %.2f, %.2f)"):format(ext.X, ext.Y, ext.Z,
		height, origin.X, origin.Y, origin.Z))
	return world, body, table.concat(lines, "\n")
end

----------------------------------------------------------------------------------------
-- THE CHECKS (the place as it stands; root = our folder or nil for a dry run)
----------------------------------------------------------------------------------------
local function runChecks(d: any, root: Instance?): (string, number)
	local out, fails = {}, 0
	local function need(ok: any, what: string, info: any?)
		if not ok then
			fails += 1
		end
		table.insert(out, (if ok then "ok   " else "FAIL ") .. what .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end
	local op = solidParams()
	for i, pad in d.pads do
		local y, what = surface(pad.pos)
		need(y ~= nil and math.abs((y :: number) - pad.pos.Y) <= 0.6, ("pad %d (%s): a surface under it at the data's height %.2f"):format(i, pad.id, pad.pos.Y),
			if y then ("%.2f on %s"):format(y, what) else what)
		local flat = true
		for _, o in { V3(pad.r - 1, 0, 0), V3(-pad.r + 1, 0, 0), V3(0, 0, pad.r - 1), V3(0, 0, -pad.r + 1) } do
			local ye = surface(pad.pos + o)
			if not ye or not y or math.abs(ye - (y :: number)) > 0.3 then
				flat = false
			end
		end
		need(flat, ("pad %d: its whole disc lies on one level surface"):format(i))
		local hits = {}
		for _, p in workspace:GetPartBoundsInBox(CF(pad.pos + V3(0, 8, 0)), V3(2 * pad.r, 14, 2 * pad.r), op) do
			if p ~= workspace.Terrain and #hits < 5 then
				table.insert(hits, p:GetFullName())
			end
		end
		need(#hits == 0, ("pad %d: nothing solid stands on it (the bouncer left out: it is ours)"):format(i), table.concat(hits, "; "))
	end
	local close = {}
	for i, r in d.rings do
		for _, p in workspace:GetPartBoundsInRadius(r.pos, 120, op) do
			if p ~= workspace.Terrain and #close < 6 then
				table.insert(close, ("ring %d: %s"):format(i, p:GetFullName()))
			end
		end
	end
	need(#close == 0, ("nothing solid within 120 studs of any of the %d rings"):format(#d.rings), table.concat(close, "; "))
	-- the bouncer's spot on the runway: the runway's deck under its footprint, nothing else solid in its box (dry: the place)
	local B = d.bouncer
	local rw = d.runway
	need(math.abs(B.Centre.X - rw.x) < 0.01 and B.Centre.Z <= rw.z1 and B.Centre.Z > rw.z1 - 40 and math.abs(B.Centre.Y - d.street) < 0.01,
		"Intro.Bouncer.Centre: on the runway's top, at its end", ("(%.1f, %.1f, %.1f)"):format(B.Centre.X, B.Centre.Y, B.Centre.Z))
	need(d.pads[1].pos.Z + d.pads[1].r < B.Centre.Z - 18.5, "pad 1 lies in front of the bouncer (not under it)", d.pads[1].pos.Z + d.pads[1].r)
	if root then
		local padsF, ringsF = root:FindFirstChild("Pads"), root:FindFirstChild("Rings")
		need(padsF ~= nil and #padsF:GetChildren() == #d.pads, "one pad model per pad in the data", padsF and #padsF:GetChildren())
		local okPos, n = true, 0
		for i, r in d.rings do
			local m = ringsF and ringsF:FindFirstChild(("Ring%02d"):format(i))
			if m and m:IsA("Model") then
				n += 1
				local pv = m:GetPivot()
				if (pv.Position - r.pos).Magnitude > 0.05 or pv.LookVector:Dot(r.cf.LookVector) < 0.999 or m:GetAttribute("Radius") ~= r.radius then
					okPos = false
				end
				if m.ModelStreamingMode ~= Enum.ModelStreamingMode.Persistent or not CS:HasTag(m, "SkyRing") or CS:HasTag(m, "StuntRing") then
					okPos = false
				end
			end
		end
		need(n == #d.rings, "one ring model per ring in the data", n)
		need(okPos, "every ring where the data says, facing its way, its radius, Persistent, tag SkyRing (never StuntRing)")
		local bm = root:FindFirstChild("Bouncer")
		need(bm ~= nil and bm:IsA("Model"), "the bouncer stands (Map.MXLand.Skydive2.Bouncer)")
		if bm and bm:IsA("Model") then
			local mesh = bm.PrimaryPart
			need(mesh ~= nil and mesh:IsA("MeshPart") and bm:GetAttribute("Bouncer") == true and bm.ModelStreamingMode == Enum.ModelStreamingMode.Persistent,
				"its PrimaryPart is the mesh, attribute Bouncer, Persistent")
			need((bm:GetPivot().Position - B.Centre).Magnitude < 0.01 and bm:GetPivot().LookVector:Dot(V3(0, 0, -1)) > 0.999,
				"its pivot: the footprint's centre on the runway's top, +Z toward the runway's end", bm:GetPivot().Position)
			need(scriptsIn(bm) == 0, "no script in it", scriptsIn(bm))
			local lights = 0
			for _, x in bm:GetDescendants() do
				if x:IsA("Light") then
					lights += 1
				end
			end
			need(lights == 0, "no light in it", lights)
			if mesh and mesh:IsA("MeshPart") then
				local want = bouncerFrame(d, mesh)
				need((mesh.Position - want.Position).Magnitude < 0.05 and mesh.CFrame.RightVector:Dot(V3(0, 0, 1)) > 0.999,
					"the mesh: its -X (the mat) toward -Z, sunk Sink", mesh.Position)
				need(mesh.CanCollide == false and mesh.CanQuery == false and mesh.CanTouch == false, "the mesh: not solid, not queried, not touched")
			end
			-- THE MAT, measured: a ray down at Intro.Bouncer.Mat onto the castle's solid parts only
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = { bm }
			rp.RespectCanCollide = true
			local hit = workspace:Raycast(V3(B.Mat.X, d.street + 40, B.Mat.Z), V3(0, -60, 0), rp)
			local matY = hit and hit.Position.Y
			measured(("the castle's solid top under Intro.Bouncer.Mat (%.1f, %.1f): %s (the data says %.2f = runway + MatUp %.2f)"):format(B.Mat.X, B.Mat.Z,
				if matY then ("%.2f on %s"):format(matY, hit.Instance.Name) else "NOTHING SOLID", B.Mat.Y, B.MatUp))
			need(matY ~= nil, "a solid top under the mat's point (a car really rolls onto the castle)", matY)
			-- a car cannot drive through: rays along +Z at car heights every 1 stud across the runway's width; no open lane as wide
			-- as LANE (a Roadster is about 8 wide) may be left between the castle's solid parts or beside them
			local LANE = 5
			local miss, tried, widest = {}, 0, 0
			for _, hy in { 1.2, 2.5, 4.0 } do
				local run = 0
				for x = rw.x - rw.half + 0.5, rw.x + rw.half - 0.5, 1 do
					tried += 1
					local h = workspace:Raycast(V3(x, d.street + hy, B.Centre.Z - 40), V3(0, 0, 60), rp)
					if not h then
						run += 1
						table.insert(miss, ("x %.1f y +%.1f"):format(x, hy))
					else
						run = 0
					end
					widest = math.max(widest, run)
				end
			end
			need(widest < LANE, ("a car cannot drive through the castle: %d rays along the runway at car heights; the widest open lane %d studs (under %d)"):format(tried,
				widest, LANE), if #miss > 0 then table.concat(miss, "; ") else nil)
			measured(("the castle's solid parts: %d rays across the runway (x %.1f .. %.1f, every stud) at +1.2 / +2.5 / +4.0: %d met nothing, the widest open lane %d"):format(
				tried, rw.x - rw.half + 0.5, rw.x + rw.half - 0.5, #miss, widest))
			-- its solid box against the kerbs: what a car could squeeze past at the sides
			local lo, hi = math.huge, -math.huge
			for _, p in bm:GetDescendants() do
				if p:IsA("BasePart") and p.CanCollide then
					local hx = math.abs(p.CFrame.RightVector.X) * p.Size.X / 2 + math.abs(p.CFrame.UpVector.X) * p.Size.Y / 2 + math.abs(p.CFrame.LookVector.X) * p.Size.Z / 2
					lo, hi = math.min(lo, p.Position.X - hx), math.max(hi, p.Position.X + hx)
				end
			end
			measured(("the castle's solid parts span x %.2f .. %.2f (the runway's kerbs at %.1f / %.1f): side gaps %.2f / %.2f"):format(lo, hi, rw.x - rw.half + 0.7,
				rw.x + rw.half - 0.7, lo - (rw.x - rw.half + 0.7), (rw.x + rw.half - 0.7) - hi))
			-- nothing else solid inside the castle's box (but the runway deck and its kerbs, which it stands on)
			local cf, size = bm:GetBoundingBox()
			local others = {}
			for _, p in workspace:GetPartBoundsInBox(cf, size - V3(0.4, 0.4, 0.4), solidParams({ bm })) do
				local n = p:GetFullName()
				if p ~= workspace.Terrain and not string.find(n, "Runway", 1, true) and #others < 6 then
					table.insert(others, n)
				end
			end
			need(#others == 0, "nothing else solid inside the castle's box (but the runway it stands on)", table.concat(others, "; "))
		end
		local parts, lights, solid, neon, scripts = 0, 0, 0, 0, 0
		for _, x in root:GetDescendants() do
			if x:IsA("BasePart") then
				parts += 1
				local inBouncer = bm ~= nil and x:IsDescendantOf(bm)
				if not inBouncer and (x.CanCollide or x.CanQuery or x.CanTouch or not x.Anchored) then
					solid += 1
				end
				if inBouncer and (x.CanTouch or not x.Anchored) then
					solid += 1
				end
				if x.Material == Enum.Material.Neon then
					neon += 1
				end
			elseif x:IsA("Light") then
				lights += 1
			elseif x:IsA("LuaSourceContainer") then
				scripts += 1
			end
		end
		need(solid == 0, "every part anchored; pads and rings not solid, not queried, not touched; the castle not touched", solid)
		need(neon == 0 and lights == 0 and scripts == 0, "no Neon, no Light, no script", ("%d / %d / %d"):format(neon, lights, scripts))
		table.insert(out, ("     %d parts in Map.MXLand.%s"):format(parts, NAME))
		local old = land and land:FindFirstChild("SkyShop") and land.SkyShop:FindFirstChild("Rings")
		need(old == nil, "the old rings (Map.MXLand.SkyShop.Rings) are out of the map", old and #old:GetChildren())
	end
	-- the lifejacket asset
	local assets = RS:FindFirstChild("RoadsterAssets")
	local props = assets and assets:FindFirstChild("SkyProps")
	local vest = props and props:FindFirstChild(d.vest.Template)
	if root then
		need(vest ~= nil and vest:IsA("Model") and vest.PrimaryPart ~= nil, "ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket: a Model with its PrimaryPart")
	end
	if vest and vest:IsA("Model") then
		local bad = 0
		for _, x in vest:GetDescendants() do
			if x:IsA("BasePart") and (x.CanCollide or x.CanQuery or x.CanTouch or not x.Anchored or x.CastShadow) then
				bad += 1
			elseif x:IsA("LuaSourceContainer") then
				bad += 1
			end
		end
		need(bad == 0, "the lifejacket: anchored, not solid / queried / touched, no shadow, no script", bad)
		-- on a real R15 body: the default look, made here and thrown away
		local okR, res = pcall(function()
			local Pl = game:GetService("Players")
			local rig = Pl:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
			rig:PivotTo(CF(0, 5000, 0))
			rig.Parent = workspace
			local ut = rig:FindFirstChild("UpperTorso") :: BasePart
			local v = (vest :: Model):Clone()
			local s = math.clamp(math.max(ut.Size.X / 2, ut.Size.Z / 1), 0.4, 3)
			if math.abs(s - 1) > 0.01 then
				v:ScaleTo(s)
			end
			v:PivotTo(ut.CFrame)
			v.Parent = workspace
			local vcf, vsize = v:GetBoundingBox()
			local l = ut.CFrame:PointToObjectSpace(vcf.Position)
			local bodyPart = v.PrimaryPart :: BasePart
			local fwd = ut.CFrame.LookVector:Dot(bodyPart.CFrame:VectorToWorldSpace(V3(0, 0, -1)))
			local text = ("on a default R15 body (UpperTorso %.2f x %.2f x %.2f): scale %.3f; the vest's box centre at torso-local (%.2f, %.2f, %.2f), size (%.2f, %.2f, %.2f); its front . the torso's %.3f"):format(
				ut.Size.X, ut.Size.Y, ut.Size.Z, s, l.X, l.Y, l.Z, vsize.X, vsize.Y, vsize.Z, fwd)
			v:Destroy()
			rig:Destroy()
			return text, fwd
		end)
		if okR then
			measured(res)
		else
			measured("the R15 test body could not be made in this Studio: " .. tostring(res))
		end
	end
	return table.concat(out, "\n"), fails
end

----------------------------------------------------------------------------------------
-- UNDO
----------------------------------------------------------------------------------------
local function undo(): string
	local gone, back = 0, 0
	local m = mine()
	if m then
		gone = #m:GetDescendants()
		m:Destroy()
	end
	local assets = RS:FindFirstChild("RoadsterAssets")
	local props = assets and assets:FindFirstChild("SkyProps")
	if props and props:GetAttribute("SkyBuild") == BUILD then
		props:Destroy()
	end
	-- what this builder took out (SKYDIVE 2's folder if it stood under Map.MXLand; 31's old rings if they stood): attribute
	-- SkyTook = 3 (what SKYDIVE 2's own apply took out stays where it is)
	for _, rec in { REC3, REC } do
		local f = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(rec)
		if f then
			for _, x in f:GetChildren() do
				if x:GetAttribute("MXParent") and x:GetAttribute("SkyTook") == BUILD then
					x:SetAttribute("SkyTook", nil)
					C.putBack(x)
					back += 1
				end
			end
		end
	end
	return ("%d instances of Map.MXLand.%s removed, the SkyProps asset folder removed if ours, %d things put back"):format(gone, NAME, back)
end

if mode == "undo" then
	C.waypoint("Before MX skydive 3 map (undo)")
	local text = undo()
	C.waypoint("MX skydive 3 map (undo)")
	return done("UNDONE: " .. text)
end

local d, why = data()
if not d then
	return done("REFUSED, NOTHING WRITTEN: " .. tostring(why))
end
local function report(head: string, text: string, fails: number): string
	return done(("%s: %d failed\n%s\nMEASURED IN STUDIO:\n  %s"):format(head, fails, text, table.concat(state.measured, "\n  ")))
end
if mode == "check" then
	local root = mine()
	local text, fails = runChecks(d, root)
	return report("CHECK (" .. (if root then "what stands" else "NOTHING OF OURS STANDS: the place only") .. ")", text, fails)
end

-- the intake models: there, no script in either
local bouncerSrc, vestSrc = intake("Bouncer"), intake("LifeJacket")
local refuse = {}
if not bouncerSrc or not bouncerSrc:IsA("Model") then
	table.insert(refuse, "ServerStorage.ToolboxProps.SkyIntake.Bouncer is missing")
elseif scriptsIn(bouncerSrc) > 0 then
	table.insert(refuse, ("the Bouncer intake holds %d scripts"):format(scriptsIn(bouncerSrc)))
end
if not vestSrc or not vestSrc:IsA("Model") then
	table.insert(refuse, "ServerStorage.ToolboxProps.SkyIntake.LifeJacket is missing")
elseif scriptsIn(vestSrc) > 0 then
	table.insert(refuse, ("the LifeJacket intake holds %d scripts"):format(scriptsIn(vestSrc)))
end
local plan = {}
for i, pad in d.pads do
	local y, what = surface(pad.pos)
	table.insert(plan, ("pad %d \"%s\" at (%.0f, %.2f, %.0f), radius %s: the place's surface there %s"):format(i, pad.id, pad.pos.X, pad.pos.Y, pad.pos.Z, tostring(pad.r),
		if y then ("%.2f (%s)"):format(y, what) else "NOT FOUND"))
end
table.insert(plan, ("the apex (%.0f, %.0f, %.0f); %d rings"):format(d.apex.X, d.apex.Y, d.apex.Z, #d.rings))
for i, r in d.rings do
	table.insert(plan, ("ring %2d (stack %d) at (%.0f, %.0f, %.0f) facing (%.2f, %.2f, %.2f), radius %s"):format(i, r.stack, r.pos.X, r.pos.Y, r.pos.Z,
		r.cf.LookVector.X, r.cf.LookVector.Y, r.cf.LookVector.Z, tostring(r.radius)))
end
if bouncerSrc and bouncerSrc:IsA("Model") then
	local mesh, others = bouncerParts(bouncerSrc)
	if mesh then
		measured(("the bouncer's mesh %s: size (%.2f, %.2f, %.2f), CanCollide %s, fidelity %s; %d other parts (%d solid)"):format(mesh.Name, mesh.Size.X, mesh.Size.Y,
			mesh.Size.Z, tostring(mesh.CanCollide), mesh.CollisionFidelity.Name, #others, (function()
				local n = 0
				for _, p in others do
					if p.CanCollide then
						n += 1
					end
				end
				return n
			end)()))
		local f = bouncerFrame(d, mesh)
		table.insert(plan, ("the bouncer's mesh to (%.2f, %.2f, %.2f), its -X toward -Z, bottom at %.2f (Sink %.2f)"):format(f.Position.X, f.Position.Y, f.Position.Z,
			f.Position.Y - mesh.Size.Y / 2, d.bouncer.Sink))
	else
		table.insert(refuse, "no mesh in the Bouncer intake")
	end
end
if vestSrc and vestSrc:IsA("Model") then
	local wcf, body, text = vestFrame(vestSrc)
	measured("THE LIFEJACKET (its parts in the red body's frame):\n    " .. string.gsub(text, "\n", "\n    "))
	if not wcf or not body then
		table.insert(refuse, "the lifejacket's frame could not be measured")
	end
end
if mode == "dry" or #refuse > 0 then
	local text, fails = runChecks(d, nil)
	local head = if #refuse > 0 then "REFUSED, NOTHING WRITTEN (" .. table.concat(refuse, "; ") .. ")" else "DRY RUN, NOTHING WRITTEN"
	return report(head .. "\n" .. table.concat(plan, "\n") .. "\nTHE PLACE'S CHECKS", text, fails)
end

----------------------------------------------------------------------------------------
-- BUILD
----------------------------------------------------------------------------------------
assert(land, "Map.MXLand does not stand")
for i, pad in d.pads do
	if not surface(pad.pos) then
		return done(("REFUSED, NOTHING WRITTEN: no surface under pad %d (%s) at (%.0f, %.0f): the data and the place differ\n%s"):format(i, pad.id, pad.pos.X, pad.pos.Z,
			table.concat(plan, "\n")))
	end
end
state.phase = "build"
C.waypoint("Before MX skydive 3 map (apply)")
local undone = undo()
-- a Skydive2 still under Map.MXLand that is not ours (SKYDIVE 2's): kept in ServerStorage.MXRemoved.Skydive3
local stale = land:FindFirstChild(NAME)
if stale then
	C.takeOut(stale, REC3)
	stale:SetAttribute("SkyTook", BUILD)
end
local root = Instance.new("Folder")
root.Name = NAME
root:SetAttribute("SkyBuild", BUILD)
local padsF = Instance.new("Folder")
padsF.Name = "Pads"
padsF.Parent = root

local function paint(props: any): BasePart
	props.Material = Enum.Material.SmoothPlastic
	props.TopSurface, props.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	props.CanTouch = false
	props.Anchored = true
	tick()
	return L.deco(props)
end
local function word(parent: Instance, size: number)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Text = "SKYDIVE"
	t.Font = Enum.Font.Michroma
	t.TextScaled = true
	t.TextColor3 = WHITE
	t.TextStrokeColor3 = DARK
	t.TextStrokeTransparency = 0.2
	t.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = t
end
for i, pad in d.pads do
	local y = surface(pad.pos) :: number
	local m = Instance.new("Model")
	m.Name = ("Pad_%s"):format(pad.id)
	local function disc(name: string, r: number, lift: number, color: Color3): BasePart
		return paint({ Name = name, Shape = Enum.PartType.Cylinder, Size = V3(0.2, 2 * r, 2 * r), Color = color,
			CFrame = CF(pad.pos.X, y + lift - 0.1, pad.pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Parent = m })
	end
	local base = disc("Pad", pad.r, 0.04, ORANGE)
	disc("Inner", pad.r - 1.6, 0.08, DARK)
	-- the arrow: two bars meeting at a point, along the runway toward the bouncer (pad 1) / toward the apex (pad 2)
	local to = if i == 1 then V3(0, 0, 1) else V3(d.apex.X - pad.pos.X, 0, d.apex.Z - pad.pos.Z).Unit
	local at = V3(pad.pos.X, y + 0.11, pad.pos.Z)
	local face = CFrame.lookAt(at, at + to)
	for _, s in { 1, -1 } do
		paint({ Name = "Arrow", Size = V3(1.3, 0.06, pad.r * 0.9), Color = WHITE,
			CFrame = face * CF(s * pad.r * 0.22, 0, -pad.r * 0.12) * CFrame.Angles(0, math.rad(s * 38), 0), Parent = m })
	end
	local plate = paint({ Name = "Word", Size = V3(pad.r * 1.3, 0.06, pad.r * 0.34), Color = DARK, Transparency = 1, CFrame = face * CF(0, 0, pad.r * 0.55), Parent = m })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 24
	sg.LightInfluence = 0.3
	sg.MaxDistance = 300
	sg.Parent = plate
	word(sg, 200)
	local bb = Instance.new("BillboardGui")
	bb.Name = "Label"
	bb.Size = UDim2.fromScale(18, 4.5) -- (studs)
	bb.StudsOffsetWorldSpace = V3(0, 15, 0)
	bb.MaxDistance = 700
	bb.LightInfluence = 0
	bb.Adornee = base
	bb.Parent = base
	word(bb, 96)
	m.WorldPivot = CF(pad.pos.X, y, pad.pos.Z)
	m:SetAttribute("Pad", i)
	m:SetAttribute("Radius", pad.r)
	m:SetAttribute("MX", true)
	m.Parent = padsF
end

-- THE RINGS
local ringsF = Instance.new("Folder")
ringsF.Name = "Rings"
ringsF.Parent = root
for i, r in d.rings do
	local m = Instance.new("Model")
	m.Name = ("Ring%02d"):format(i)
	local rc = r.radius + RING_TUBE / 2
	local segLen = 2 * rc * math.tan(math.pi / RING_SEGMENTS) + 0.04
	local main = if r.stack >= 2 then GOLD else CYAN
	for k = 0, RING_SEGMENTS - 1 do
		local a = (k + 0.5) / RING_SEGMENTS * 2 * math.pi
		tick()
		local seg = L.lens({
			Name = "Ring", Size = V3(segLen, RING_TUBE, RING_TUBE * 1.25 + (if k % 2 == 1 then 0.08 else 0)),
			CFrame = r.cf * CF(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2),
			Color = if k % 2 == 0 then main else WHITE, Parent = m,
		})
		seg.CanTouch = false
		seg.Anchored = true
	end
	m.WorldPivot = r.cf
	m:SetAttribute("Radius", r.radius)
	m:SetAttribute("Index", i)
	m:SetAttribute("Stack", r.stack)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	CS:AddTag(m, "SkyRing")
	m.Parent = ringsF
end

-- THE BOUNCER
do
	local bm = (bouncerSrc :: Model):Clone()
	bm.Name = "Bouncer"
	local mesh, others = bouncerParts(bm)
	assert(mesh, "no mesh in the bouncer's clone")
	local target = bouncerFrame(d, mesh :: MeshPart)
	local delta = target * (mesh :: MeshPart).CFrame:Inverse()
	local all: { BasePart } = { mesh :: MeshPart }
	for _, p in others do
		table.insert(all, p)
	end
	for _, p in all do
		p.CFrame = delta * p.CFrame
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = p == mesh
		if p == mesh then
			p.CanCollide = false
			p.CanQuery = false
		elseif p.CanCollide then
			p.CanQuery = true -- (solid: the car's own rays must see what it stands on)
		else
			p.CanQuery = false
		end
	end
	for _, x in bm:GetDescendants() do
		if x:IsA("Light") or x:IsA("LuaSourceContainer") or x:IsA("ClickDetector") or x:IsA("ProximityPrompt") then
			x:Destroy()
		end
	end
	bm.PrimaryPart = mesh
	-- (a Model with a PrimaryPart takes its pivot from that part's PivotOffset: WorldPivot is ignored then. The coordinator,
	-- 2026-11-27: the first apply's check found the pivot at the mesh's centre)
	;(mesh :: MeshPart).PivotOffset = (mesh :: MeshPart).CFrame:ToObjectSpace(CF(d.bouncer.Centre)) -- (identity rotation: its +Z toward the runway's end)
	bm:SetAttribute("Bouncer", true)
	bm:SetAttribute("AssetId", 10563852073)
	bm.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	bm.Parent = root
end

-- the old rings out of the map (kept)
local old = land:FindFirstChild("SkyShop") and land.SkyShop:FindFirstChild("Rings")
local took = 0
if old then
	took = #old:GetChildren()
	C.takeOut(old, REC)
	old:SetAttribute("SkyTook", BUILD)
end
root.Parent = land

-- THE LIFEJACKET asset
do
	local assets = L.folder(RS, "RoadsterAssets")
	local props = assets:FindFirstChild("SkyProps")
	if not props then
		props = Instance.new("Folder")
		props.Name = "SkyProps"
		props:SetAttribute("SkyBuild", BUILD)
		props.Parent = assets
	end
	local was = props:FindFirstChild(d.vest.Template)
	if was then
		was:Destroy()
	end
	local v = (vestSrc :: Model):Clone()
	v.Name = d.vest.Template
	local wcf, body = vestFrame(v)
	assert(wcf and body, "the lifejacket's frame could not be measured")
	for _, x in v:GetDescendants() do
		if x:IsA("BasePart") then
			x.Anchored = true
			x.CanCollide, x.CanQuery, x.CanTouch = false, false, false
			x.CastShadow = false
			x.Massless = true
		elseif x:IsA("LuaSourceContainer") or x:IsA("ClickDetector") or x:IsA("ProximityPrompt") or x:IsA("Light") then
			x:Destroy()
		end
	end
	v.PrimaryPart = body
	;(body :: BasePart).PivotOffset = (body :: BasePart).CFrame:ToObjectSpace(wcf :: CFrame) -- (the pivot of a Model with a PrimaryPart: not WorldPivot)
	v:SetAttribute("AssetId", 78161964260268)
	v:SetAttribute("SkyBuild", BUILD)
	v.Parent = props
end
C.waypoint("MX skydive 3 map (apply)")
state.phase = "checks"
task.wait(0.2) -- (queries see parts made a moment ago only after a step)
local text, fails = runChecks(d, root)
return report(("APPLIED into Map.MXLand.%s (before: %s; %s; the old SkyShop rings: %d taken out)\n%s\nCHECKS"):format(NAME, undone,
	if stale then "a Skydive2 that was not ours kept in ServerStorage.MXRemoved." .. REC3 else "no other Skydive2 stood", took, table.concat(plan, "\n")), text, fails)
