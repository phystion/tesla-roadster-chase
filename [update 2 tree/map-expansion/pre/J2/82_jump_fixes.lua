-- map-expansion/82_jump_fixes.lua (contract F5 phase 2, contracts/F5_jumps_and_spin.md; report reports/F5.md; 2026-11-24)
-- THE JUMPS MADE TO MAKE SENSE, AND THE SPIN. The user: "the jumps in the map make no sesne either", "the spin on halo
-- spur just doesnt work". By the numbers (reports/F5_diagnosis.md): the stunt bays' jumps throw a car OVER their landing
-- at the speed their own pad gives (or under it when slow), the glides wreck every time (their own three pads), the gap
-- jumps punish BOOST, and a wall-ride tunnel's guide turns a car back along the tube (no turn round it is possible).
-- Per piece, everything designed on the place's dump with the game's own rules (tools/f5_design.py, f5_geom.py):
--   BAY JUMP (StuntBaysmain/jump_*): the Kicker and the MegaLanding out (to the records); a LAUNCH plate (the things to
--     do's own look: RaceLaunch zone, plate, rim, arrows, an arc) 40 before the kicker's middle; a solid landing wedge
--     from the old landing's high edge (16.23 over the apron) down to the apron over 140 (6.6 deg; was 80 at 11.3 with
--     14 studs of open space under it); a 12-deg solid back wedge up to that edge (nothing overhangs; a car under the
--     plate's MinSpeed drives up and over); the approach boost pad moved to the run-out. Every entry 60 .. 310 lands
--     16 .. 34 into the landing (the wreck rule is 60).
--   GAP JUMP (RoadStunts*/gapjump_*): the curved kicker (3 parts) and its lit Lip out; a plate 16 before the kicker
--     wedge's middle, the arc through the three rings onto the table (30 .. 310 land 31 .. 38 into it); gate 1 lowered
--     to the plate's flight (GapJump_1's middle 8 over the apron: the arc passes it at 3 .. 9).
--   GLIDE (RoadStunts*/glide_*): the kicker, its Lip and the three Boost pads out; a plate 16 before the kicker; the
--     FloatZone 220 -> 460 long (same start), its far frame moved to the new end; the rings stay (30 .. 310 land 42 .. 46).
--   TUNNEL BAY (StuntBaysmain/tunnel_*): StickGuide = "tube" on its 20 TunnelPanels (read by AChassis/Arcade, staged in
--     fixes/stage_jumps: hands off from 80 studs/s one corkscrew turn, back on the floor by the far mouth); a lead wedge
--     at each mouth (the floor stands 0.23 over the apron); its six F1Gates turned upright about the tube's axis (74
--     copied them rolled 18 deg); the approach boost pad out (a maxed car + the pad = 240: too fast for a turn).
-- No new art, sound or reward rule. Nothing of the old map, the Stunt Park, the races or the 11 activity pads changes.
-- Every new part carries attribute JumpFix = its piece and MX = true; everything taken out is in
-- ServerStorage.MXRemoved.JumpFixes.<piece> (attribute MXParent); every moved part keeps JumpFixWasCF (a Model
-- JumpFixWasPivot, a zone JumpFixWasSize too); a panel keeps JumpFixStickGuideWas.
--   C.run("82_jump_fixes.lua", mode)   "dry" (reads, prints, writes nothing; STOPS if a piece is not where the dump had
--   it) | "apply" (undo, then build; waypoints) | "undo" | "check" | "lib" (returns JF: the plan and lay functions, used
--   by 61_stuntbays.lua / 62_roadstunts.lua to lay the fixed form, and offline by checks/F5_built.luau).
-- Region: _G.MX_REGION ("main" holds every piece today; another region finds none and says so).
-- ORDER: after 61, 62 and 74_stunt_register.lua (74 "apply" makes the tunnels' gates rolled again: run 82 "apply"
-- after it). Then 73_road_fixes.lua "check" "pads" / "ends".
local C, mode = ...
local JF = {}

----------------------------------------------------------------------------------------------------------------------
-- THE DESIGN (tools/f5_design.py, checks/F5_tube_check.luau; every number here is F5's own)
----------------------------------------------------------------------------------------------------------------------
JF.DESIGN = {
	bay = {
		plateS = -40, -- along the travel from the old kicker's middle
		V = 150, U = 44, T = 0.4, MinSpeed = 60, MaxAngle = 50,
		highS = 110, -- the old landing's high edge (its middle 150 along from the kicker's, half its 80 back)
		highRise = 16.23, -- that edge's top over the apron (16.6 at apron 0.37)
		landLen = 140, landWidth = 44, backDeg = 12, backWidth = 42,
		padS = 270, -- the approach pad's new middle (the run-out: landing ends at 250, the apron at 290)
		arcS = 168, -- the arc's end (an entry of 160 lands here)
		material = "WoodPlanks", color = { 140, 110, 86 },
	},
	gap = { plateS = -16, V = 160, U = 40, T = 0.3, MinSpeed = 30, MaxAngle = 50, gate1Rise = 8, arcS = 171 },
	glide = { plateS = -16, V = 115, U = 40, T = 0.4, MinSpeed = 30, MaxAngle = 50, zoneLen = 460, arcS = 396 },
	tube = { leadLen = 10, leadWidth = 16, color = { 70, 72, 78 } },
	sink = 0.6, -- a new solid's foot under the apron's top (no slit between it and the paving; 62's SINK)
	plate = { dark = { 46, 48, 54 }, accent = { 255, 150, 40 }, trim = { 232, 232, 236 }, rimR = 13.2 },
}
-- where each piece stood in the place's dump (stage_readback/F5_stunts*.lua): "dry" stops if one is not there (0.5)
JF.EXPECT = {
	["StuntBaysmain/jump_07"] = { kind = "bay", at = { 8130.91, 4.636, -4483 } },
	["StuntBaysmain/jump_08"] = { kind = "bay", at = { -761, 4.636, -5080.886 } },
	["RoadStuntsmain/gapjump_1"] = { kind = "gap", at = { 6928.628, 4.45, -4700.15 } },
	["RoadStuntsmain/gapjump_2"] = { kind = "gap", at = { 2611.779, 4.45, -5535 } },
	["RoadStuntsmain/glide_1"] = { kind = "glide", at = { 9834.238, 3.35, 521 } },
	["RoadStuntsmain/glide_2"] = { kind = "glide", at = { 9971.611, 3.35, 631 } },
	["StuntBaysmain/tunnel_05"] = { kind = "tube", at = { 282, -0.4, -2660.809 } },
	["StuntBaysmain/tunnel_06"] = { kind = "tube", at = { 10870, -0.4, -272.718 } },
}

----------------------------------------------------------------------------------------------------------------------
-- PURE PLAN (Vector3 / CFrame only: runs offline in Lune too). A frame: o = the line's origin ON the apron's top,
-- d = the travel (flat unit), r = its right (d x up). A spec: { name, class, size, cf, material, color, cc, tags,
-- attrs, group }.
----------------------------------------------------------------------------------------------------------------------
local Y = Vector3.yAxis
local function frame(x: number, z: number, top: number, d: Vector3)
	d = Vector3.new(d.X, 0, d.Z).Unit
	return { o = Vector3.new(x, top, z), d = d, r = d:Cross(Y).Unit, top = top }
end
JF.frame = frame
local function at(f, s: number, t: number, h: number): Vector3
	return f.o + f.d * s + f.r * t + Y * h
end
JF.at = at
-- a solid wedge whose top slope runs from (s0, h0) to (s1, h1) over the apron's top (rising if h1 > h0), its foot SINK
-- under the lower end; full width `w`
local function wedge(f, name: string, s0: number, h0: number, s1: number, h1: number, w: number)
	local sink = JF.DESIGN.sink
	local lowS, lowH, highS, highH = s0, h0, s1, h1
	if h0 > h1 then
		lowS, lowH, highS, highH = s1, h1, s0, h0
	end
	local dir = if highS > lowS then 1 else -1 -- the way along the line the slope rises
	local k = (highH - lowH) / math.abs(highS - lowS)
	local yB = lowH - sink
	local toeS = lowS - dir * sink / k -- where the slope meets the foot's level
	local L = math.abs(highS - toeS)
	local H = highH - yB
	local sc = (highS + toeS) / 2
	local Z = f.d * dir -- a WedgePart's high edge is at its +Z
	local X = Y:Cross(Z)
	local c = at(f, sc, 0, yB + H / 2)
	return { name = name, class = "WedgePart", size = Vector3.new(w, H, L), cf = CFrame.fromMatrix(c, X, Y, Z) }
end
JF.wedge = wedge
-- the launch plate (77_activities.lua's look, tools/g2_kinds.py): a disc, a rim of 16 tiles, two arrows, the zone
local function plate(f, s: number, D, id: string)
	local P = JF.DESIGN.plate
	local specs = {}
	local c = at(f, s, 0, 0)
	table.insert(specs, { name = "LaunchPlate", class = "Cylinder", size = Vector3.new(0.5, 24, 24),
		cf = CFrame.fromMatrix(c + Y * (0.04 - 0.25), Y, f.d, Y:Cross(f.d)), material = "Metal", color = P.dark, cc = true, tags = { "Ramp" } })
	for k = 0, 15 do
		local ang = 2 * math.pi * (k + 0.5) / 16
		local radial = (f.r * math.cos(ang) + f.d * math.sin(ang)).Unit
		local p = c + radial * P.rimR + Y * (0.02 - 0.2)
		table.insert(specs, { name = "Rim", class = "Part", size = Vector3.new(2.4, 0.4, 5.4), cf = CFrame.fromMatrix(p, radial, Y, radial:Cross(Y)),
			material = "SmoothPlastic", color = if k % 2 == 0 then P.accent else P.trim, cc = true })
	end
	for _, side in { -1, 1 } do
		local a0 = c + f.r * (side * 4.5) - f.d * 2 + Y * 0.1
		local a1 = c + f.d * 6 + Y * 0.1
		local mid = (a0 + a1) / 2
		local len = (a1 - a0).Magnitude + 0.6
		table.insert(specs, { name = "Arrow", class = "Part", size = Vector3.new(1.6, 0.1, len), cf = CFrame.lookAt(mid, mid + (a1 - a0)),
			material = "Neon", color = P.accent, cc = false })
	end
	table.insert(specs, { name = "LaunchZone", class = "Part", size = Vector3.new(24, 8, 24), cf = CFrame.lookAt(c + Y * 3.5, c + Y * 3.5 + f.d),
		material = "SmoothPlastic", color = P.dark, cc = false, transparent = true, tags = { "RaceLaunch" },
		attrs = { LaunchV = D.V, LaunchU = D.U, LaunchTime = D.T, MaxAngle = D.MaxAngle, MinSpeed = D.MinSpeed, JumpFixPiece = id } })
	return specs
end
JF.plate = plate
-- the arc's two ends and their directions (a Beam, as the pads' arcs)
local function arc(f, s0: number, s1: number, h1: number, D)
	local p0 = at(f, s0, 0, 2)
	local p3 = at(f, s1, 0, h1 + 2)
	local d0 = (f.d * D.V + Y * D.U).Unit
	local d1 = (f.d * D.V - Y * D.U * 0.9).Unit
	return { p0 = p0, p3 = p3, d0 = d0, d1 = d1, c = (p3 - p0).Magnitude * 0.42 }
end

-- BAY: from its kicker part (CFrame, Size) and the apron's top
function JF.planBay(kicker, top: number, id: string)
	local D = JF.DESIGN.bay
	local f = frame(kicker.CFrame.Position.X, kicker.CFrame.Position.Z, top, kicker.CFrame.LookVector)
	local specs = plate(f, D.plateS, D, id)
	table.insert(specs, (function()
		local w = wedge(f, "JumpLanding", D.highS, D.highRise, D.highS + D.landLen, 0, D.landWidth)
		w.material, w.color, w.cc, w.tags = D.material, D.color, true, { "Ramp" }
		return w
	end)())
	table.insert(specs, (function()
		local run = D.highRise / math.tan(math.rad(D.backDeg))
		local w = wedge(f, "JumpLandingBack", D.highS - run, 0, D.highS, D.highRise, D.backWidth)
		w.material, w.color, w.cc, w.tags = D.material, D.color, true, { "Ramp" }
		return w
	end)())
	local landAt = D.highRise * (1 - (D.arcS - D.highS) / D.landLen)
	return { frame = f, specs = specs, arc = arc(f, D.plateS, D.arcS, landAt, D), padS = D.padS }
end
-- GAP / GLIDE: from the kicker wedge, the piece's Travel and the apron's top
function JF.planGap(wedgePart, travel: Vector3, top: number, id: string)
	local D = JF.DESIGN.gap
	local f = frame(wedgePart.CFrame.Position.X, wedgePart.CFrame.Position.Z, top, travel)
	return { frame = f, specs = plate(f, D.plateS, D, id), arc = arc(f, D.plateS, D.arcS, 7, D), gate1Y = top + D.gate1Rise }
end
function JF.planGlide(wedgePart, travel: Vector3, top: number, id: string)
	local D = JF.DESIGN.glide
	local f = frame(wedgePart.CFrame.Position.X, wedgePart.CFrame.Position.Z, top, travel)
	return { frame = f, specs = plate(f, D.plateS, D, id), arc = arc(f, D.plateS, D.arcS, 0, D), zoneLen = D.zoneLen }
end
-- TUBE: from its panels (each CFrame, Size): the axis, the two lead wedges, the turn that makes a rolled gate upright
function JF.planTube(panels, top: number)
	local D = JF.DESIGN.tube
	local sum = Vector3.zero
	local floor = nil
	for _, p in panels do
		sum += p.CFrame.Position
		if not floor or p.CFrame.UpVector.Y > floor.CFrame.UpVector.Y then
			floor = p
		end
	end
	local axisP = sum / #panels
	local T = floor.CFrame.LookVector
	local half = floor.Size.Z / 2
	local floorTop = floor.CFrame.Position.Y + floor.Size.Y / 2
	local f = frame(floor.CFrame.Position.X, floor.CFrame.Position.Z, top, T)
	local specs = {}
	for _, e in { -1, 1 } do
		-- outside each mouth: from the apron's top 10 out up to the floor's top at the mouth
		local w = wedge(f, "TubeLead", e * (half + D.leadLen), 0, e * half, floorTop - top, D.leadWidth)
		w.material, w.color, w.cc = "Concrete", D.color, true
		table.insert(specs, w)
	end
	return { frame = f, specs = specs, axisP = axisP, axis = T, floorTop = floorTop }
end
-- the CFrame that turns a gate upright about the tube's axis (its UpVector to the world's up, round the axis)
function JF.uprightGate(gcf: CFrame, axisP: Vector3, axis: Vector3): CFrame
	local up = gcf.UpVector - axis * gcf.UpVector:Dot(axis)
	local want = Y - axis * Y:Dot(axis)
	if up.Magnitude < 1e-3 or want.Magnitude < 1e-3 then
		return gcf
	end
	up, want = up.Unit, want.Unit
	local ang = math.atan2(up:Cross(want):Dot(axis), up:Dot(want))
	local rot = CFrame.new(axisP) * CFrame.fromAxisAngle(axis, ang) * CFrame.new(-axisP)
	return rot * gcf
end

if mode == "lib" and not C then
	return JF -- (offline)
end

----------------------------------------------------------------------------------------------------------------------
-- STUDIO: lay a plan's specs, the arc; find, take out, move, record
----------------------------------------------------------------------------------------------------------------------
local CS = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end
function JF.lay(parent: Instance, specs, id: string): number
	local n = 0
	for _, sp in specs do
		local p: BasePart
		if sp.class == "WedgePart" then
			p = Instance.new("WedgePart")
		else
			p = Instance.new("Part")
			if sp.class == "Cylinder" then
				(p :: Part).Shape = Enum.PartType.Cylinder
			end
		end
		p.Name = sp.name
		p.Size = sp.size
		p.CFrame = sp.cf
		p.Anchored = true
		p.CanCollide = sp.cc == true
		p.CanTouch = false
		p.CanQuery = sp.cc == true or (sp.tags ~= nil and table.find(sp.tags, "RaceLaunch") ~= nil)
		p.CastShadow = sp.class == "WedgePart"
		p.Material = (Enum.Material :: any)[sp.material or "SmoothPlastic"]
		p.Color = rgb(sp.color or { 163, 162, 165 })
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if sp.transparent then
			p.Transparency = 1
		end
		for k, v in sp.attrs or {} do
			p:SetAttribute(k, v)
		end
		for _, t in sp.tags or {} do
			CS:AddTag(p, t)
		end
		p:SetAttribute("JumpFix", id)
		p:SetAttribute("MX", true)
		p.Parent = parent
		n += 1
	end
	return n
end
function JF.layArc(parent: Instance, a, id: string)
	local anchor = Instance.new("Part")
	anchor.Name = "ArcAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(a.p0)
	anchor.Transparency = 1
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow = true, false, false, false, false
	anchor:SetAttribute("JumpFix", id)
	anchor:SetAttribute("MX", true)
	anchor.Parent = parent
	local function att(p: Vector3, dir: Vector3): Attachment
		local x = Instance.new("Attachment")
		x.WorldCFrame = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, math.pi / 2, 0) -- (a Beam curves along the attachment's X)
		x.Parent = anchor
		return x
	end
	local beam = Instance.new("Beam")
	beam.Name = "Arc"
	beam.Attachment0 = att(a.p0, a.d0)
	beam.Attachment1 = att(a.p3, a.d1)
	beam.CurveSize0 = a.c
	beam.CurveSize1 = a.c
	beam.Segments = 24
	beam.Width0, beam.Width1 = 1.6, 1.6
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(rgb(JF.DESIGN.plate.accent))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0.25) })
	beam.Parent = anchor
end

if mode == "lib" then
	return JF
end
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check | lib")
local map = C.map
local land = map:FindFirstChild("MXLand")
local REC = "JumpFixes"
local FOLDER = "JumpFix" -- the new parts of a piece, in a Folder of this name inside it
local out, problems = {}, 0
local function say(s: string)
	table.insert(out, s)
end
local function bad(s: string)
	problems += 1
	say("  PROBLEM: " .. s)
end
local function f1(x: number): string
	return string.format("%.1f", x)
end
local function recFolder(id: string): Folder
	local L = C.lib()
	return L.folder(L.folder(L.folder(ServerStorage, "MXRemoved"), REC), (string.gsub(id, "/", "_"))) :: Folder
end
-- (read only: never makes a folder)
local function recPeek(id: string): Instance?
	local rf = ServerStorage:FindFirstChild("MXRemoved")
	rf = rf and rf:FindFirstChild(REC)
	return rf and rf:FindFirstChild((string.gsub(id, "/", "_")))
end
local function takeOut(inst: Instance, id: string)
	inst:SetAttribute("MXParent", (inst.Parent :: Instance):GetFullName())
	inst.Parent = recFolder(id)
end
local function moveCF(p: BasePart, cf: CFrame)
	if p:GetAttribute("JumpFixWasCF") == nil then
		p:SetAttribute("JumpFixWasCF", p.CFrame)
	end
	p.CFrame = cf
end

-- the pieces of this region: { id, unit Instance, expect }
local region = tostring(C.tag or "")
local pieces = {}
for id, e in JF.EXPECT do
	local folderName, unitName = string.match(id, "^(.-)/(.+)$")
	if string.sub(folderName, -#region) == region then
		local f = land and land:FindFirstChild(folderName)
		local u = f and f:FindFirstChild(unitName)
		table.insert(pieces, { id = id, unit = u, e = e, folder = folderName, name = unitName })
	end
end
table.sort(pieces, function(a, b) return a.id < b.id end)

local function apronTop(u: Instance): number?
	-- the piece's main paving (the largest Apron block)
	local best: BasePart? = nil
	for _, d in u:GetDescendants() do
		if d:IsA("Part") and d.Name == "Apron" and d.Shape == Enum.PartType.Block and (not best or d.Size.X * d.Size.Z > best.Size.X * best.Size.Z) then
			best = d
		end
	end
	return if best then best.Position.Y + best.Size.Y / 2 else nil
end
local function find(u: Instance, name: string, class: string?): { BasePart }
	local list = {}
	for _, d in u:GetDescendants() do
		if d:IsA("BasePart") and d.Name == name and (not class or d.ClassName == class) and not d:FindFirstAncestor(FOLDER) then
			table.insert(list, d)
		end
	end
	return list
end
local function padModels(u: Instance): { Model }
	local list = {}
	for _, d in u:GetChildren() do
		if d:IsA("Model") and d:FindFirstChild("BoostPad") then
			table.insert(list, d)
		end
	end
	return list
end
local function vec(t): Vector3
	return Vector3.new(t[1], t[2], t[3])
end
-- the part a piece is recognised by (and checked against the dump)
local function anchorPart(pc): BasePart?
	local u = pc.unit
	if pc.e.kind == "bay" then
		local r = recPeek(pc.id)
		return find(u, "Kicker")[1] or (r and r:FindFirstChild("Kicker") :: BasePart?)
	elseif pc.e.kind == "tube" then
		local floor = nil
		for _, p in find(u, "TunnelPanel") do
			if not floor or p.CFrame.UpVector.Y > floor.CFrame.UpVector.Y then
				floor = p
			end
		end
		return floor
	else
		for _, p in find(u, "Kicker", "WedgePart") do
			return p
		end
		local r = recPeek(pc.id)
		for _, p in (if r then r:GetChildren() else {}) do
			if p:IsA("WedgePart") and p.Name == "Kicker" then
				return p
			end
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------------------------
-- UNDO
----------------------------------------------------------------------------------------------------------------------
local function undoPiece(pc): string
	local u = pc.unit
	local made, back, moved, attrs = 0, 0, 0, 0
	if u then
		local f = u:FindFirstChild(FOLDER)
		if f and not f:GetAttribute("JumpFixBy") then -- (a generator's own fixed form stays: there is no old form to restore)
			made += #f:GetDescendants()
			f:Destroy()
		end
		for _, d in u:GetDescendants() do
			if d:IsA("BasePart") then
				local was = d:GetAttribute("JumpFixWasCF")
				if was ~= nil then
					d.CFrame = was
					d:SetAttribute("JumpFixWasCF", nil)
					moved += 1
				end
				local ws = d:GetAttribute("JumpFixWasSize")
				if ws ~= nil then
					d.Size = ws
					d:SetAttribute("JumpFixWasSize", nil)
				end
				local sg = d:GetAttribute("JumpFixStickGuideWas")
				if sg ~= nil then
					d:SetAttribute("StickGuide", if sg == "none" then nil else sg)
					d:SetAttribute("JumpFixStickGuideWas", nil)
					attrs += 1
				end
			elseif d:IsA("Model") then
				local wp = d:GetAttribute("JumpFixWasPivot")
				if wp ~= nil then
					d:PivotTo(wp)
					d:SetAttribute("JumpFixWasPivot", nil)
					moved += 1
				end
			end
		end
	end
	local mine = recPeek(pc.id)
	if mine then
		for _, o in mine:GetChildren() do
			local path = o:GetAttribute("MXParent")
			local parent: Instance? = game
			for _, seg in string.split(path or "", ".") do
				parent = parent and parent:FindFirstChild(seg)
			end
			if parent then
				o:SetAttribute("MXParent", nil)
				o.Parent = parent
				back += 1
			else
				bad(pc.id .. ": where " .. o.Name .. " stood is gone (" .. tostring(path) .. "): kept in the records")
			end
		end
		if #mine:GetChildren() == 0 then
			mine:Destroy()
		end
	end
	return ("%s: %d new gone, %d back, %d moved back, %d attributes back"):format(pc.id, made, back, moved, attrs)
end

----------------------------------------------------------------------------------------------------------------------
-- DRY / APPLY per piece
----------------------------------------------------------------------------------------------------------------------
local function doPiece(pc, write: boolean)
	local u, id, kind = pc.unit, pc.id, pc.e.kind
	if not u then
		bad(id .. ": not in the place")
		return
	end
	local gen = u:FindFirstChild(FOLDER)
	local by = gen and gen:GetAttribute("JumpFixBy")
	if by and kind ~= "tube" then
		say(("%s: laid in the fixed form by %s: nothing to do"):format(id, tostring(by)))
		return
	end
	local a = anchorPart(pc)
	if not a then
		bad(id .. ": its kicker / floor panel is not there")
		return
	end
	local off = (a.Position - vec(pc.e.at)).Magnitude
	if off > 0.5 then
		bad(("%s: its %s stands %s from where the dump had it: stop (a rebuild? run dry again on a fresh dump)"):format(id, a.Name, f1(off)))
		return
	end
	local top = apronTop(u)
	if not top then
		bad(id .. ": no Apron")
		return
	end
	local newF: Folder? = nil
	if write and not by then
		newF = Instance.new("Folder")
		newF.Name = FOLDER
		newF:SetAttribute("JumpFix", id)
		newF.Parent = u
	end
	if kind == "bay" then
		local plan = JF.planBay(a, top, id)
		local kick, landing, pads = find(u, "Kicker"), find(u, "MegaLanding"), padModels(u)
		say(("%s (bay): apron top %s; out: %d Kicker, %d MegaLanding; plate at %s along; landing wedge %d, back wedge; pad %d moved to %s along"):format(
			id, f1(top), #kick, #landing, f1(JF.DESIGN.bay.plateS), JF.DESIGN.bay.landLen, #pads, f1(plan.padS)))
		if #kick ~= 1 or #landing ~= 1 or #pads ~= 1 then
			bad(id .. ": expected 1 Kicker, 1 MegaLanding, 1 pad")
		end
		if write then
			for _, p in kick do takeOut(p, id) end
			for _, p in landing do takeOut(p, id) end
			JF.lay(newF :: Folder, plan.specs, id)
			JF.layArc(newF :: Folder, plan.arc, id)
			for _, m in pads do
				local piv = m:GetPivot()
				local s = (piv.Position - plan.frame.o):Dot(plan.frame.d)
				m:SetAttribute("JumpFixWasPivot", piv)
				m:PivotTo(piv + plan.frame.d * (plan.padS - s))
			end
		end
	elseif kind == "gap" or kind == "glide" then
		local tr = u:GetAttribute("Travel")
		local travel = if typeof(tr) == "Vector3" then tr else nil
		if not travel then
			bad(id .. ": no Travel attribute")
			return
		end
		local plan = if kind == "gap" then JF.planGap(a, travel, top, id) else JF.planGlide(a, travel, top, id)
		local kick, lip = find(u, "Kicker"), find(u, "Lip")
		local outList = {}
		for _, p in kick do table.insert(outList, p) end
		for _, p in lip do table.insert(outList, p) end
		local boosts = {}
		if kind == "glide" then
			for _, d in u:GetChildren() do
				if d:IsA("Model") and d.Name == "Boost" then
					table.insert(boosts, d)
				end
			end
		end
		say(("%s (%s): apron top %s; out: %d kicker parts, %d lip, %d boost pads; plate at %s along"):format(id, kind, f1(top), #kick, #lip, #boosts, f1(JF.DESIGN[kind].plateS)))
		if #kick ~= 3 or #lip ~= 1 or (kind == "glide" and #boosts ~= 3) then
			bad(id .. ": expected 3 kicker parts, 1 lip" .. (if kind == "glide" then ", 3 boost pads" else ""))
		end
		if kind == "gap" then
			local g1 = nil
			for _, d in u:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("Stunt") == "GapJump" and d:GetAttribute("Order") == 1 then
					g1 = d
				end
			end
			if not g1 then
				bad(id .. ": no GapJump gate 1")
			else
				say(("  gate 1: middle %s -> %s over the apron"):format(f1(g1.Position.Y - top), f1(plan.gate1Y - top)))
				if write then
					moveCF(g1, g1.CFrame + Vector3.new(0, plan.gate1Y - g1.Position.Y, 0))
				end
			end
		else
			local zone = find(u, "FloatZone")[1]
			if not zone then
				bad(id .. ": no FloatZone")
			else
				local f = plan.frame
				local zs = (zone.Position - f.o):Dot(f.d)
				local start = zs - zone.Size.Z / 2
				local farOld = start + zone.Size.Z
				local frames = {}
				for _, p in find(u, "Frame") do
					if math.abs((p.Position - f.o):Dot(f.d) - farOld) < 2 then
						table.insert(frames, p)
					end
				end
				say(("  FloatZone %s -> %d long (start %s along); %d frame bars at its far end move %d"):format(f1(zone.Size.Z), plan.zoneLen, f1(start), #frames, plan.zoneLen - math.floor(zone.Size.Z + 0.5)))
				if #frames ~= 3 then
					bad(id .. ": expected 3 frame bars at the low-gravity box's far end, found " .. #frames)
				end
				if write then
					local grow = plan.zoneLen - zone.Size.Z
					zone:SetAttribute("JumpFixWasSize", zone.Size)
					moveCF(zone, zone.CFrame + f.d * (grow / 2))
					zone.Size = Vector3.new(zone.Size.X, zone.Size.Y, plan.zoneLen)
					for _, p in frames do
						moveCF(p, p.CFrame + f.d * grow)
					end
				end
			end
		end
		if write then
			for _, p in outList do takeOut(p, id) end
			for _, m in boosts do takeOut(m, id) end
			JF.lay(newF :: Folder, plan.specs, id)
			JF.layArc(newF :: Folder, plan.arc, id)
		end
	elseif kind == "tube" then
		local panels = find(u, "TunnelPanel")
		local plan = JF.planTube(panels, top)
		local gates = {}
		local gf = u:FindFirstChild("F1Gates")
		for _, g in (if gf then gf:GetChildren() else {}) do
			if g:IsA("BasePart") then
				table.insert(gates, g)
			end
		end
		local pads = padModels(u)
		local rolled = 0
		for _, g in gates do
			if g.CFrame.UpVector.Y < 0.999 then
				rolled += 1
			end
		end
		say(("%s (tube): %d panels (StickGuide now %s), floor top %s over the apron's %s; %d lead wedges; %d of %d gates rolled; %d approach pad out"):format(
			id, #panels, tostring(panels[1] and panels[1]:GetAttribute("StickGuide")), f1(plan.floorTop), f1(top), #plan.specs, rolled, #gates, #pads))
		if #panels ~= 20 or #gates ~= 6 or #pads ~= (if by then 0 else 1) then
			bad(id .. ": expected 20 panels, 6 gates, " .. (if by then "no pad" else "1 pad"))
		end
		if by then
			say(("  laid in the fixed form by %s: only the gates are turned upright"):format(tostring(by)))
		end
		if write then
			if not by then
				for _, p in panels do
					p:SetAttribute("JumpFixStickGuideWas", p:GetAttribute("StickGuide") or "none")
					p:SetAttribute("StickGuide", "tube")
				end
				for _, m in pads do takeOut(m, id) end
				JF.lay(newF :: Folder, plan.specs, id)
			end
			for _, g in gates do
				if g.CFrame.UpVector.Y < 0.999 then
					moveCF(g, JF.uprightGate(g.CFrame, plan.axisP, plan.axis))
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------------------------
-- CHECK
----------------------------------------------------------------------------------------------------------------------
local function checkPiece(pc)
	local u, id, kind = pc.unit, pc.id, pc.e.kind
	if not u then
		bad(id .. ": not in the place")
		return
	end
	local f = u:FindFirstChild(FOLDER)
	if not f then
		bad(id .. ": no " .. FOLDER .. " folder (not applied)")
		return
	end
	if kind == "tube" then
		local n, up = 0, 0
		for _, p in find(u, "TunnelPanel") do
			if p:GetAttribute("StickGuide") == "tube" then n += 1 end
		end
		local gf = u:FindFirstChild("F1Gates")
		for _, g in (if gf then gf:GetChildren() else {}) do
			if g:IsA("BasePart") and g.CFrame.UpVector.Y > 0.999 then up += 1 end
		end
		-- (the coordinator, 2026-11-24: `find` skips everything under the JumpFix folder, and the lead wedges ARE under it: the
		-- check said "0 / 2 lead wedges" with both standing; count the folder's own)
		local leads = 0
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "TubeLead" then leads += 1 end
		end
		say(("%s: %d / 20 panels tube, %d / 6 gates upright, %d / 2 lead wedges, pads %d"):format(id, n, up, leads, #padModels(u)))
		if n ~= 20 or up ~= 6 or leads ~= 2 or #padModels(u) ~= 0 then
			bad(id .. ": not as built")
		end
	else
		local zone = nil
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and CS:HasTag(d, "RaceLaunch") then zone = d end
		end
		local left = #find(u, "Kicker") + (if kind == "bay" then #find(u, "MegaLanding") else #find(u, "Lip"))
		say(("%s: launch zone %s (V %s, U %s), old kicker parts left %d"):format(id, if zone then "there" else "MISSING",
			tostring(zone and zone:GetAttribute("LaunchV")), tostring(zone and zone:GetAttribute("LaunchU")), left))
		if not zone or left ~= 0 then
			bad(id .. ": not as built")
		end
		if kind == "glide" then
			local z = find(u, "FloatZone")[1]
			if not z or math.abs(z.Size.Z - JF.DESIGN.glide.zoneLen) > 0.01 then
				bad(id .. ": FloatZone not " .. JF.DESIGN.glide.zoneLen)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------------------------
-- RUN
----------------------------------------------------------------------------------------------------------------------
if #pieces == 0 then
	return ("82_jump_fixes %s: region %s holds none of the 8 pieces (they are all in region main)"):format(mode, region)
end
if mode == "undo" or mode == "apply" then
	C.waypoint("Before F5 jump fixes (" .. mode .. ")")
	for _, pc in pieces do
		say(undoPiece(pc))
	end
	if mode == "undo" then
		C.waypoint("F5 jump fixes (undo)")
		table.insert(out, 1, ("UNDO: %d problems"):format(problems))
		return table.concat(out, "\n")
	end
end
if mode == "dry" or mode == "apply" then
	-- a dry run first: nothing is written unless every piece is where the dump had it
	for _, pc in pieces do
		doPiece(pc, false)
	end
	if mode == "apply" then
		if problems > 0 then
			table.insert(out, 1, ("APPLY REFUSED: %d problems in the dry pass (nothing built)"):format(problems))
			return table.concat(out, "\n")
		end
		say("-- building")
		for _, pc in pieces do
			doPiece(pc, true)
		end
		C.waypoint("F5 jump fixes (apply)")
	end
end
if mode == "check" or mode == "apply" then
	for _, pc in pieces do
		checkPiece(pc)
	end
	-- every StickGuide = "tube" part under Map: only the tunnel bays' 40 panels
	local tubes, foreign = 0, 0
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("StickGuide") == "tube" then
			tubes += 1
			if d.Name ~= "TunnelPanel" or not (d:FindFirstAncestor("tunnel_05") or d:FindFirstAncestor("tunnel_06")) then
				foreign += 1
				bad("StickGuide tube on " .. d:GetFullName())
			end
		end
	end
	say(("StickGuide = \"tube\" under Map: %d parts, %d outside the two tunnel bays"):format(tubes, foreign))
end
table.insert(out, 1, ("%s: %d pieces, %d problems"):format(string.upper(mode), #pieces, problems))
return table.concat(out, "\n")
