-- map-expansion/tools/kickwall_plain.lua (2026-11-22, the coordinator): THE KICK WALLS BECOME THE PLAIN SIDE WALL, in place.
-- The user, of Map.MXLand.RoadStuntsmain.kickwall_2: "why is this ramp cut off fix that"; then, of the infill
-- tools/kickwall_fill.lua put under the leaning lip: "why did you fill it like that we already had a side wall bujilt just
-- use that". So the lip goes and the same side wall as the long wall's runs to the piece's end: every band of the quarter
-- pipe and the wall from s = (i - 1) F to E - (i - 1) F with the usual slanted end, the backing under all of it, the top
-- rail over the full-height stretch. Run tools/kickwall_fill.lua "undo" FIRST (this tool refuses a piece with infill).
-- What it does to each kick wall that stands (62_roadstunts.lua's numbers; the frame from the model's attributes):
--   * the lip's panels and rails (every Shell / Rail not parallel to the road) and the old slanted ends of bands 4 .. 6
--     go to ServerStorage.MXRemoved.KickwallPlain (attribute KWModel = where they stood);
--   * each straight band's box, each backing block and the top rail get the side wall's length (old Size / CFrame kept
--     in attributes KWSize / KWCFrame);
--   * bands 4 .. 9 get a slanted end: a copy of the band's own starting triangle (its tags and look), attribute KWPlain;
--   * no part keeps the kick wall's GuideAxis (kept in KWGuide).
-- 62_roadstunts.lua builds a kick wall as sideWall(B, B.fr, KICK_E) since the same day, so a rebuild gives this.
--   local run = loadstring(source)()   return run("dry" | "apply" | "undo")
local ServerStorage = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local CH = game:GetService("ChangeHistoryService")
local V3, Y = Vector3.new, Vector3.yAxis

local HALF, F = 33, 12
local WALL = { R = 20, nq = 8, H = 30 }
local KICK = { Ls = 250, seg = { 18, 18, 48 } }
local E = KICK.Ls + KICK.seg[1] + KICK.seg[2] + KICK.seg[3]
local T = 1.6
local KEEP = "KickwallPlain"

local function pipe(R, nq, tops)
	local P = { { 0, 0 } }
	for k = 1, nq do
		local th = (math.pi / 2) * k / nq
		table.insert(P, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	for _, h in tops do table.insert(P, { R, h }) end
	return P
end

local function frame(m)
	local q0, td, right = m:GetAttribute("Origin"), m:GetAttribute("Travel"), m:GetAttribute("Right")
	assert(typeof(q0) == "Vector3" and typeof(td) == "Vector3" and typeof(right) == "Vector3", m.Name .. ": no frame attributes")
	td, right = td.Unit, right.Unit
	local base = V3(q0.X, q0.Y, q0.Z) + right * HALF
	local fr = { td = td, right = right }
	-- a world point in the piece's sheet: s along, d out from the deck's edge, h over the deck
	function fr.sdh(p) local rel = p - base return rel:Dot(td), rel:Dot(right), rel.Y end
	function fr.pt(d, h, s) return base + right * d + Y * h + td * s end
	return fr
end

local P = pipe(WALL.R, WALL.nq, { WALL.H })
local N = WALL.nq + 1
local function band(fr, i)
	local a, b = P[i], P[i + 1]
	local dd, dh = b[1] - a[1], b[2] - a[2]
	local w = math.sqrt(dd * dd + dh * dh)
	return (fr.right * dd + Y * dh) / w, (fr.right * -dh + Y * dd) / w, w, a, b
end
-- the middle of band i's box in the section (d, h): the band's chord middle, half a body under its face
local function bandMid(fr, i)
	local _, n, _, a, b = band(fr, i)
	local c = fr.right * ((a[1] + b[1]) / 2) + Y * ((a[2] + b[2]) / 2) - n * (T / 2)
	return c:Dot(fr.right), c.Y
end
local function triPos(fr, i, sB, sA)
	local ux, n, w, a = band(fr, i)
	return fr.pt(a[1], a[2], sB) + fr.td * (sA - sB) / 2 + ux * w / 2 - n * (T / 2)
end
local function triCF(fr, i, sB, sA)
	local ux = band(fr, i)
	local zv = -(fr.td * (sA - sB)).Unit
	return CFrame.fromMatrix(triPos(fr, i, sB, sA), ux:Cross(zv), ux, zv)
end

local function along(fr, part) return math.abs(part.CFrame.ZVector:Dot(fr.td)) > 0.9995 end

local function plan(m)
	local fr = frame(m)
	local pl = { model = m, fr = fr, slabs = {}, starts = {}, oldEnds = {}, lip = {}, backs = {}, rail = nil, infill = 0, done = 0, problems = {} }
	for _, d in m:GetChildren() do
		if d:GetAttribute("KWFill") then pl.infill += 1 end
		if d:GetAttribute("KWPlain") then pl.done += 1 end
		if d:IsA("BasePart") and (d.Name == "Shell" or d.Name == "Rail") and not d:GetAttribute("KWPlain") then
			if not along(fr, d) then
				table.insert(pl.lip, d)
			elseif d.Name == "Rail" then
				pl.rail = d
			elseif d:IsA("WedgePart") then
				for i = 1, N do
					local a = (i - 1) * F
					if (d.Position - triPos(fr, i, a + F, a)).Magnitude < 0.15 then pl.starts[i] = d end
				end
				for i = 4, 6 do
					local b = KICK.Ls - (i - 4) * F
					if (d.Position - triPos(fr, i, b - F, b)).Magnitude < 0.15 then pl.oldEnds[i] = d end
				end
			else
				local _, dd, hh = fr.sdh(d.Position)
				for i = 1, N do
					local md, mh = bandMid(fr, i)
					if math.abs(dd - md) < 0.3 and math.abs(hh - mh) < 0.3 then pl.slabs[i] = d end
				end
			end
		elseif d:IsA("BasePart") and d.Name == "Backing" then
			table.insert(pl.backs, d)
		end
	end
	table.sort(pl.backs, function(x, y) return x.Position.Y < y.Position.Y end)
	for i = 1, N do
		if not pl.slabs[i] then table.insert(pl.problems, "no box for band " .. i) end
		if not pl.starts[i] then table.insert(pl.problems, "no starting triangle for band " .. i) end
	end
	if #pl.backs ~= 4 then table.insert(pl.problems, #pl.backs .. " backing blocks (4 expected)") end
	if not pl.rail then table.insert(pl.problems, "no straight rail") end
	if pl.infill > 0 then table.insert(pl.problems, "infill stands: run kickwall_fill.lua undo first") end
	return pl
end

-- a box whose Z runs along the road: from s0 to s1 (its other two sizes and its place across kept)
local function setRange(fr, part, s0, s1)
	if part:GetAttribute("KWCFrame") == nil then
		part:SetAttribute("KWSize", part.Size)
		part:SetAttribute("KWCFrame", part.CFrame)
	end
	local s = fr.sdh(part.Position)
	part.Size = V3(part.Size.X, part.Size.Y, s1 - s0)
	part.CFrame = part.CFrame + fr.td * ((s0 + s1) / 2 - s)
end

return function(mode)
	assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
	assert(game.PlaceId == 122379697375766, "the main place only")
	local pieces = {}
	for _, folder in workspace.Map.MXLand:GetChildren() do
		if string.sub(folder.Name, 1, 10) == "RoadStunts" then
			for _, m in folder:GetChildren() do
				if m:GetAttribute("Kind") == "kickwall" then table.insert(pieces, m) end
			end
		end
	end
	local lines = {}
	if mode == "undo" then
		CH:SetWaypoint("Before kick walls: plain side wall undone")
		local keep = ServerStorage:FindFirstChild("MXRemoved") and ServerStorage.MXRemoved:FindFirstChild(KEEP)
		for _, m in pieces do
			local gone, reset, back = 0, 0, 0
			for _, d in m:GetChildren() do
				if d:GetAttribute("KWPlain") then
					d:Destroy()
					gone += 1
				else
					if typeof(d:GetAttribute("KWCFrame")) == "CFrame" then
						d.Size, d.CFrame = d:GetAttribute("KWSize"), d:GetAttribute("KWCFrame")
						d:SetAttribute("KWSize", nil)
						d:SetAttribute("KWCFrame", nil)
						reset += 1
					end
					if typeof(d:GetAttribute("KWGuide")) == "Vector3" then
						d:SetAttribute("GuideAxis", d:GetAttribute("KWGuide"))
						d:SetAttribute("KWGuide", nil)
					end
				end
			end
			for _, d in (if keep then keep:GetChildren() else {}) do
				if d:GetAttribute("KWModel") == m:GetFullName() then
					d:SetAttribute("KWModel", nil)
					d.Parent = m
					back += 1
				end
			end
			table.insert(lines, ("%s: %d new ends out, %d parts their old length, %d lip parts back"):format(m:GetFullName(), gone, reset, back))
		end
		CH:SetWaypoint("Kick walls: plain side wall undone")
		return "UNDONE\n" .. table.concat(lines, "\n")
	end
	local plans = {}
	local ready = true
	for _, m in pieces do
		local pl = plan(m)
		if #pl.problems > 0 or pl.done > 0 then ready = false end
		local ends = 0
		for _ in pl.oldEnds do ends += 1 end
		table.insert(lines, ("%s: lip parts %d, old slanted ends of bands 4-6 %d, plain already %s, problems: %s"):format(m:GetFullName(), #pl.lip, ends, tostring(pl.done > 0), if #pl.problems > 0 then table.concat(pl.problems, "; ") else "none"))
		table.insert(plans, pl)
	end
	if mode == "dry" then
		return "DRY (" .. #pieces .. " kick walls, the side wall's length " .. E .. ")\n" .. table.concat(lines, "\n")
	end
	if not ready then
		return "REFUSED, nothing written\n" .. table.concat(lines, "\n")
	end
	CH:SetWaypoint("Before kick walls made the plain side wall")
	local keepRoot = ServerStorage:FindFirstChild("MXRemoved") or Instance.new("Folder")
	keepRoot.Name = "MXRemoved"
	keepRoot.Parent = ServerStorage
	local keep = keepRoot:FindFirstChild(KEEP) or Instance.new("Folder")
	keep.Name = KEEP
	keep.Parent = keepRoot
	for _, pl in plans do
		local m, fr = pl.model, pl.fr
		local out = 0
		local function away(d)
			d:SetAttribute("KWModel", m:GetFullName())
			d.Parent = keep
			out += 1
		end
		for _, d in pl.lip do away(d) end
		for _, d in pl.oldEnds do away(d) end
		local made = 0
		for i = 1, N do
			setRange(fr, pl.slabs[i], i * F, E - i * F)
			if i >= 4 then
				local t = pl.starts[i]:Clone()
				for _, tag in CS:GetTags(pl.starts[i]) do CS:AddTag(t, tag) end
				t.CFrame = triCF(fr, i, E - i * F, E - (i - 1) * F)
				t:SetAttribute("KWPlain", true)
				t.Parent = m
				made += 1
			end
		end
		-- the backing's four layers (lowest first: under bands 3, 5, 7, 9)
		for idx, k in { 3, 5, 7, 9 } do
			setRange(fr, pl.backs[idx], (k - 1) * F + 0.06, E - (k - 1) * F - 0.06)
		end
		-- the top rail: over the stretch where the wall stands at its full height
		do
			local s = fr.sdh(pl.rail.Position)
			local s0 = s - pl.rail.Size.Z / 2
			setRange(fr, pl.rail, s0, E - N * F - 0.2)
		end
		local guides = 0
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") and typeof(d:GetAttribute("GuideAxis")) == "Vector3" then
				d:SetAttribute("KWGuide", d:GetAttribute("GuideAxis"))
				d:SetAttribute("GuideAxis", nil)
				guides += 1
			end
		end
		table.insert(lines, ("%s: %d lip / old end parts out, 9 bands to the side wall's length, %d slanted ends made, %d guide axes off"):format(m:GetFullName(), out, made, guides))
	end
	CH:SetWaypoint("Kick walls made the plain side wall")
	return "APPLIED\n" .. table.concat(lines, "\n")
end
