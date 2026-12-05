--!nocheck
-- tools/f3_paint_test.luau (contract F3): 75_lane_paint.lua run offline in Lune on a fake world: highway decks of real
-- RoadNetwork chains (one box part per segment, flat), their lane dashes painted the way build/map/roads.lua paints them
-- (L.sections / L.secPoint, dashed(s, 12, 40) at +-11 and +-22, L.paintSeg's own Frame maths, a dash crossing a joint
-- split in two Frames), plus the edge lines and the double yellow (which must stay). Then the builder's dry, apply,
-- check, undo, check on it, with the place's RoadNetwork = the staged one (new numbers) or the today-numbers copy.
--   lune run tools/f3_paint_test.luau <stage|today> [today-folder] [chain,chain,...]
-- Measures: every new stroke's distance from its highway's centre line against laneLines; one new dash per old pair;
-- edge lines / yellow untouched; after undo every old Frame back on its own SurfaceGui with its own numbers.
local H = require("./z2_harness")
local fs, process, luau = H.fs, H.process, require("@lune/luau")
local roblox = require("@lune/roblox")
local Instance, Enum, UDim2, Color3 = roblox.Instance, roblox.Enum, roblox.UDim2, roblox.Color3
local Vector3, CFrame = H.GLOBALS.Vector3, H.GLOBALS.CFrame
local V3 = Vector3.new
local ROOT = H.ROOT
local MX = ROOT .. "[update 2 tree/map-expansion/"

local variant = process.args[1] or "stage"
local folder = process.args[2]
local chainArg = process.args[3] or "CRing,BeltN,Coast,WRing,NorthSpur,HaloBridge"
local rnPath = if variant == "stage" then MX .. "fixes/stage_lanes/src/Shared/RoadNetwork.lua" else folder .. "/Shared/RoadNetwork.lua"
local rnSrc = H.read(rnPath)
local RN = H.roadNetwork(rnSrc)

-- the paint maths of build/map/lib.lua (copied: L.sections, L.secPoint, PAINT_FACE, L.paintSeg without the wear)
local FACE = {
	Top = { n = V3(0, 1, 0), ex = V3(0, 0, -1), ey = V3(1, 0, 0) },
	Right = { n = V3(1, 0, 0), ex = V3(0, 0, -1), ey = V3(0, -1, 0) },
	Left = { n = V3(-1, 0, 0), ex = V3(0, 0, 1), ey = V3(0, -1, 0) },
	Front = { n = V3(0, 0, -1), ex = V3(1, 0, 0), ey = V3(0, -1, 0) },
	Back = { n = V3(0, 0, 1), ex = V3(-1, 0, 0), ey = V3(0, -1, 0) },
}
local PAINT_FACE = setmetatable({}, { __index = function(_, k)
	return FACE[string.match(tostring(k), "([%a]+)$")]
end })
local function absDot(a, b)
	return math.abs(a.X * b.X) + math.abs(a.Y * b.Y) + math.abs(a.Z * b.Z)
end
local function flat(v)
	return V3(v.X, 0, v.Z)
end
local L = { PAINT_PPS = 10, PAINT_TONE = 0.78, PAINT_FACE = PAINT_FACE, C = { LineWhite = Color3.fromRGB(214, 220, 228), LineYellow = Color3.fromRGB(222, 172, 58) } }
L.stats = { lines = 0, segs = 0, guis = 0 }
function L.paintGui(part, face)
	for _, g in part:GetChildren() do
		if g:IsA("SurfaceGui") and g.Name == "Paint" and g.Face == face then
			return g
		end
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "Paint"
	g.Face = face
	g.PixelsPerStud = 10
	g.Parent = part
	L.stats.guis += 1
	return g
end
function L.paintSeg(part, face, a, b, width, color, transparency)
	local f = PAINT_FACE[face]
	local size = part.Size
	local W, Hh = absDot(size, f.ex), absDot(size, f.ey)
	local origin = f.n * (absDot(size, f.n) / 2) - f.ex * (W / 2) - f.ey * (Hh / 2)
	local la, lb = part.CFrame:PointToObjectSpace(a) - origin, part.CFrame:PointToObjectSpace(b) - origin
	local ua, va, ub, vb = la:Dot(f.ex), la:Dot(f.ey), lb:Dot(f.ex), lb:Dot(f.ey)
	local du, dv = ub - ua, vb - va
	local len = math.sqrt(du * du + dv * dv)
	if len < 0.05 then
		return nil
	end
	local fr = Instance.new("Frame")
	fr.Name = "Line"
	fr.BackgroundColor3 = Color3.new(color.R * 0.78, color.G * 0.78, color.B * 0.78)
	fr.BackgroundTransparency = transparency or 0.28
	fr.Position = UDim2.fromScale(((ua + ub) / 2) / W, ((va + vb) / 2) / Hh)
	fr.Size = UDim2.fromOffset(math.max(1, math.floor(len * 10 + 0.5)), math.max(1, math.floor(width * 10 + 0.5)))
	fr.Rotation = math.deg(math.atan2(dv, du))
	fr.Parent = L.paintGui(part, face)
	L.stats.segs += 1
	return fr
end
-- the deck parts as boxes; "raycast" = the box whose top face is under the point
local decks = {}
local deckGrid = {}
local function addDeck(d)
	table.insert(decks, d)
	local c, s = d.CFrame.Position, d.Size
	local r = math.sqrt(s.X * s.X + s.Z * s.Z) / 2 + 2
	for cx = math.floor((c.X - r) / 64), math.floor((c.X + r) / 64) do
		for cz = math.floor((c.Z - r) / 64), math.floor((c.Z + r) / 64) do
			local k = cx * 100000 + cz
			deckGrid[k] = deckGrid[k] or {}
			table.insert(deckGrid[k], d)
		end
	end
end
local function deckAt(p)
	for _, d in deckGrid[math.floor(p.X / 64) * 100000 + math.floor(p.Z / 64)] or {} do
		local q = d.CFrame:PointToObjectSpace(p)
		local s = d.Size
		if math.abs(q.X) <= s.X / 2 and math.abs(q.Z) <= s.Z / 2 and math.abs(q.Y - s.Y / 2) < 1.2 then
			return d
		end
	end
	return nil
end
function L.paintLine(a, b, width, color, opts)
	local len = (b - a).Magnitude
	if len < 0.05 then
		return 0
	end
	local n = math.max(1, math.ceil(len / 0.25))
	local runs, prev, start = {}, deckAt(a), 0
	for i = 1, n do
		local t = i / n
		local p = deckAt(a:Lerp(b, t))
		if p ~= prev then
			if prev then
				table.insert(runs, { prev, start, (i - 0.5) / n })
			end
			prev, start = p, (i - 0.5) / n
		end
	end
	if prev then
		table.insert(runs, { prev, start, 1 })
	end
	local drawn = 0
	for _, r in runs do
		if (r[3] - r[2]) * len > 0.05 then
			local e = 0.02 / len
			if L.paintSeg(r[1], Enum.NormalId.Top, a:Lerp(b, math.max(0, r[2] - e)), a:Lerp(b, math.min(1, r[3] + e)), width, color) then
				drawn += 1
			end
		end
	end
	L.stats.lines += 1
	return drawn
end
local function sections(points)
	local n = #points
	local secs = {}
	for i = 1, n do
		local prev, nxt = points[i - 1], points[i + 1]
		local tin = prev and flat(points[i] - prev).Unit or nil
		local tout = nxt and flat(nxt - points[i]).Unit or nil
		local t = if tin and tout then (tin + tout) else (tin or tout)
		t = t.Unit
		local r = t:Cross(Vector3.yAxis).Unit
		local m = 1
		if tin and tout then
			m = 1 / math.max(0.5, r:Dot(tin:Cross(Vector3.yAxis).Unit))
		end
		secs[i] = { c = points[i], r = r, m = m }
	end
	return secs
end
local function secPoint(sec, s)
	return sec.c + sec.r * (s * sec.m)
end

-- the fake world
local Map = Instance.new("Folder")
Map.Name = "Map"
local Roads = Instance.new("Folder")
Roads.Name = "Roads"
Roads.Parent = Map
local SS = Instance.new("Folder")
SS.Name = "ServerStorage"
local TOP = RN.ROAD_TOP
local white, yellow = L.C.LineWhite, L.C.LineYellow
local built = { chains = 0, segments = 0, studs = 0 }
for name in string.gmatch(chainArg, "[^,]+") do
	local ch
	for _, c in RN.Chains do
		if c.name == name then
			ch = c
		end
	end
	assert(ch and ch.kind == "highway", "no highway chain " .. name)
	local folderI = Instance.new("Folder")
	folderI.Name = name
	folderI.Parent = Roads
	local pts = {}
	for i, nm in ch.nodes do
		pts[i] = RN.Nodes[nm] + V3(0, TOP, 0)
	end
	local secs = sections(pts)
	local arc = { 0 }
	for i = 1, #pts - 1 do
		arc[i + 1] = arc[i] + flat(pts[i + 1] - pts[i]).Magnitude
	end
	-- decks first (a box per segment, its top at the surface), then the paint
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local mid = (a + b) / 2 - V3(0, 1, 0)
		local p = Instance.new("Part")
		p.Name = "Deck"
		p.Size = V3(66, 2, (b - a).Magnitude + 0.02)
		p.CFrame = CFrame.lookAt(mid, mid + (b - a))
		p.Parent = folderI
		addDeck(p)
	end
	for i = 1, #pts - 1 do
		local s1, s2 = secs[i], secs[i + 1]
		local A0, A1 = arc[i], arc[i + 1]
		local len = A1 - A0
		local function strip(s, u0, u1, width, color)
			local a1, b1 = secPoint(s1, s), secPoint(s2, s)
			local a, b = a1:Lerp(b1, u0), a1:Lerp(b1, u1)
			if (b - a).Magnitude >= 0.5 then
				L.paintLine(a, b, width, color, {})
			end
		end
		strip(31.5, 0, 1, 0.6, white)
		strip(-31.5, 0, 1, 0.6, white)
		strip(0.7, 0, 1, 0.45, yellow)
		strip(-0.7, 0, 1, 0.45, yellow)
		for _, s in { -22, -11, 11, 22 } do
			local k = math.floor(A0 / 40)
			while k * 40 < A1 do
				local d0, d1 = math.max(A0, k * 40), math.min(A1, k * 40 + 12)
				if d1 > d0 + 0.5 then
					strip(s, (d0 - A0) / len, (d1 - A0) / len, 0.5, white)
				end
				k += 1
			end
		end
	end
	built.chains += 1
	built.segments += #pts - 1
	built.studs += arc[#arc]
end
local function census()
	local c = { frames = 0, white5 = 0, white6 = 0, yellow = 0 }
	for _, d in Map:GetDescendants() do
		if d:IsA("Frame") then
			c.frames += 1
			local col = d.BackgroundColor3
			if col.R > col.B + 0.1 then
				c.yellow += 1 -- (0.45 wide: also 5 px)
			elseif d.Size.Y.Offset == 5 then
				c.white5 += 1
			elseif d.Size.Y.Offset == 6 then
				c.white6 += 1
			end
		end
	end
	return c
end
local function snapshot()
	local t = {}
	for _, d in Map:GetDescendants() do
		if d:IsA("Frame") then
			t[d] = { d.Parent, d.Position, d.Size, d.Rotation, d.BackgroundColor3 }
		end
	end
	return t
end
local c0 = census()
local snap0 = snapshot()
print(("fake world: %d highway chains, %d segments, %.0f studs; %d deck parts; strokes %d (lane dashes %d, edge lines %d, yellow %d) on %d guis"):format(
	built.chains, built.segments, built.studs, #decks, c0.frames, c0.white5, c0.white6, c0.yellow, L.stats.guis))

-- the builder's world: stubs for the services it touches
local tags = {}
local CS = {
	AddTag = function(_, inst, tag)
		tags[tag] = tags[tag] or {}
		tags[tag][inst] = true
	end,
	HasTag = function(_, inst, tag)
		return tags[tag] ~= nil and tags[tag][inst] == true
	end,
	GetTagged = function(_, tag)
		local out = {}
		for inst in tags[tag] or {} do
			if inst.Parent ~= nil or true then
				table.insert(out, inst)
			end
		end
		return out
	end,
}
local mod = Instance.new("ModuleScript")
mod.Name = "RoadNetwork"
local Shared = { FindFirstChild = function(_, n) return if n == "RoadNetwork" then mod else nil end }
local RS = { Shared = Shared, FindFirstChild = function(_, n) return if n == "Shared" then Shared else nil end }
local SES = { GetEditorSource = function(_, m) return rnSrc end }
local game = { GetService = function(_, n)
	if n == "CollectionService" then return CS end
	if n == "ScriptEditorService" then return SES end
	if n == "ReplicatedStorage" then return RS end
	error("service " .. n)
end }
local G = {}
local env = {}
for k, v in H.GLOBALS do
	env[k] = v
end
env.Enum = Enum
env.UDim2 = UDim2
env.Color3 = Color3
env.Instance = Instance
env.game = game
env.workspace = { Map = Map }
env._G = G
env.task = { wait = function() end, spawn = function(f) f() end }
env.loadstring = function(src, name)
	return luau.load(src, { debugName = name or "chunk", environment = env })
end
setmetatable(env, { __index = _G })
-- Destroy in lune: an instance's Destroy works; tags of a destroyed Frame stay in our table (GetTagged skips parentless)
env.CS = CS
local removedRoot = Instance.new("Folder")
removedRoot.Name = "MXRemoved"
removedRoot.Parent = SS
local Cfake = {
	lib = function() return L end,
	map = Map,
	removed = function(name)
		local f = removedRoot:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = removedRoot
		end
		return f
	end,
	waypoint = function() end,
	fetch = function() error("fetch") end,
	BASE = "",
}
-- a destroyed Frame must leave GetTagged (Roblox drops tags with the instance)
local realGetTagged = CS.GetTagged
CS.GetTagged = function(self, tag)
	local out = {}
	for _, inst in realGetTagged(self, tag) do
		local ok, parent = pcall(function() return inst.Parent end)
		if ok and parent ~= nil then
			table.insert(out, inst)
		end
	end
	return out
end
local text = H.read(MX .. "75_lane_paint.lua")
local function runMode(m)
	local fn = luau.load(text, { debugName = "75_lane_paint", environment = env })
	fn(Cfake, m)
	local st = G.MX_LanePaint
	assert(st.finished, m .. ": not finished")
	if st.err then
		print(m .. " ERROR: " .. st.err)
		return nil
	end
	print(("---- %s\n%s"):format(m, st.result))
	return st.result
end

local function newStrokeDistances()
	-- every tagged Frame: its distance from the nearest highway centre line (fake world: the built chains)
	local laneLines = nil
	for _, e in RN.Edges do
		if e.kind == "highway" then
			laneLines = RN.laneLines(e)
			break
		end
	end
	local worst, n, hist = 0, 0, {}
	for inst in tags["MXLanePaint"] or {} do
		local ok, parent = pcall(function() return inst.Parent end)
		if ok and parent and inst:IsA("Frame") then
			local gui = inst.Parent
			local part = gui.Parent
			local f = PAINT_FACE[gui.Face]
			local size = part.Size
			local W, Hh = absDot(size, f.ex), absDot(size, f.ey)
			local origin = f.n * (absDot(size, f.n) / 2) - f.ex * (W / 2) - f.ey * (Hh / 2)
			local c = part.CFrame:PointToWorldSpace(origin + f.ex * (inst.Position.X.Scale * W) + f.ey * (inst.Position.Y.Scale * Hh))
			local r = math.rad(inst.Rotation)
			local sd = flat(part.CFrame:VectorToWorldSpace(f.ex * math.cos(r) + f.ey * math.sin(r))).Unit
			local best, bestAny, bestFit = math.huge, math.huge, math.huge
			for _, e in RN.Edges do
				if e.kind == "highway" then
					local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
					local ab = flat(b - a)
					local dd = ab:Dot(ab)
					if dd > 1e-6 then
						local t = math.clamp(flat(c - a):Dot(ab) / dd, 0, 1)
						local d = flat(c - (a + (b - a) * t)).Magnitude
						if math.abs(c.Y - (a.Y + (b.Y - a.Y) * t + TOP)) < 4.5 then
							-- (a centre line parallel to the stroke; where two decks overlap (a stub leaving a trunk) the one the
							-- stroke lies on a lane line of, as the builder measures)
							if math.abs(sd:Dot(ab.Unit)) > 0.985 then
								local fit = math.huge
								for _, e2 in RN.Edges do
									if e2.kind == "highway" then
										for _, s2 in RN.laneLines(e2) do
											fit = math.min(fit, math.abs(d - s2))
										end
										break
									end
								end
								if best == math.huge or fit < bestFit then
									best, bestFit = d, fit
								end
							end
							bestAny = math.min(bestAny, d)
						end
					end
				end
			end
			if best == math.huge then
				best = bestAny
			end
			n += 1
			local near = math.huge
			for _, s in laneLines do
				near = math.min(near, math.abs(best - s))
			end
			worst = math.max(worst, near)
			local k = ("%.1f"):format(best)
			hist[k] = (hist[k] or 0) + 1
		end
	end
	local keys = {}
	for k in hist do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b) return tonumber(a) < tonumber(b) end)
	local hs = {}
	for _, k in keys do
		table.insert(hs, k .. ": " .. hist[k])
	end
	return n, worst, table.concat(hs, ", "), laneLines
end

runMode("dry")
runMode("apply")
local c1 = census()
local n, worst, hist, ll = newStrokeDistances()
print(("after apply: strokes %d (white 5-px %d, edge lines %d, yellow %d); new strokes %d at %s studs (lane lines %s); worst distance from its line %.3f"):format(
	c1.frames, c1.white5, c1.white6, c1.yellow, n, hist, table.concat(ll, " / "), worst))
print(("edge lines and yellow untouched: %s"):format(tostring(c1.white6 == c0.white6 and c1.yellow == c0.yellow)))
runMode("check")
runMode("undo")
local c2 = census()
local snap2 = snapshot()
local same, missing, changed = 0, 0, 0
for fr, v in snap0 do
	local w = snap2[fr]
	if not w then
		missing += 1
	elseif w[1] == v[1] and w[2] == v[2] and w[3] == v[3] and w[4] == v[4] and w[5] == v[5] then
		same += 1
	else
		changed += 1
	end
end
local extra = 0
for fr in snap2 do
	if not snap0[fr] then
		extra += 1
	end
end
print(("after undo: strokes %d; of the %d before: %d back as they were (parent, place, size, angle, colour), %d missing, %d changed; %d strokes that were not there before"):format(c2.frames, c0.frames, same, missing, changed, extra))
runMode("check")
print(("PAINT TEST %s"):format(if missing == 0 and changed == 0 and extra == 0 and worst < 0.6 and c1.white6 == c0.white6 and c1.yellow == c0.yellow then "PASSED" else "FAILED"))
