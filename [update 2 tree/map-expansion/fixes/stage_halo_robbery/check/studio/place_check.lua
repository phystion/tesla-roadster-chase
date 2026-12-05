-- HALO ROBBERY 2026-11-25: A COPY of backups/2026-11-20-garage-bank/tools/place_check.lua for Halo City's bank (contract S4b), written by
-- fixes/stage_halo_robbery/check/make_studio_checks.py: 5 lines changed there (each marked HALO ROBBERY 2026-11-25); every other line is the standing tool's.
-- place_check.lua: the garage + bank buildings in the place, checked by code (edit mode, nothing is changed).
--   1. overlap: no part of Map.GarageBank touches a road, a sidewalk, another building, a quest spot, street furniture.
--   2. walk: along each way in (sidewalk -> door -> rooms), every half stud has a floor under it within a step's height of
--      the last one and no colliding part in a standing player's box (2 x 5 x 2, from a step's height up).
--   3. doors: each doorway's free width and height.
--   4. housekeeping: Anchored, CanTouch off, no scripts, the persistent Heist origin.
--   5. (v7, 2026-11-21, user: "inside the bank in the lobby make the door instead a vault door that opens") the hall's
--      VAULT DOOR, by arithmetic only (no rays: its parts are never queried): every part's flags; at every degree of its
--      swing no part of the leaf enters the doorway's opening, the wall it hangs on, the lobby's west wall, the ceiling or
--      the frame ring's body; open, it is 2+ clear of the doorway's west side and of the walk to it; the frame ring never
--      covers the opening; the swept volume is clear of the lobby's props; part counts.
--      The door is the place's Bank.Doors child with DoorKind "Vault"; while the place still has the glass HallDoor
--      (before the v7 rebuild) set _G.GB_VAULT_PREVIEW = the Model the builder's "vault_preview" mode returns and the
--      same checks run on that (it stays parented nowhere; whoever made it destroys it). With neither, section 5 says so
--      and checks nothing. Its swing numbers are Shared/DoorConfig's from disk (the relay), by DoorConfig.read.
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/backups/2026-11-20-garage-bank/tools/place_check.lua", true))()
--
-- v8b (2026-11-21: the builder's list of banks, B.banks): ONE BANK A RUN, IN THAT BANK'S OWN FRAME.
--   _G.GB_BANK = "<id>" (read once and cleared; none = "downtown"): which bank. Downtown is Map.GarageBank, any other
--     Map.Banks.<id>. Every point and direction of checks 1-5 is written in the bank's frame (u east of its middle, d into
--     the building, y = world height at Downtown's datum) and carried into the world by the bank's Heist.Origin, so the
--     same checks with the same numbers run on a bank turned any way. For Downtown the points are the ones this file
--     always had, and so are its checks and their count (59).
--   _G.GB_PREVIEW = the Folder the builder's "preview" mode returns for THAT bank (parented nowhere; read once and
--     cleared, never destroyed here: whoever made it destroys it): the checks run on a bank that is not built yet.
--     Nothing is parented anywhere. The world's own parts are met by the engine's rays and box queries as always; the
--     preview's parts (which no query of the world can find) are met by arithmetic on the same rules: a ray against
--     each queried part's box (a part the ray starts inside is passed through, as the engine does), a box query against
--     each queried part's box (as GetPartBoundsInBox does); the nearer hit of the two worlds wins. Every part a ray
--     meets in these checks is a block, for which its box IS its shape; the answer says how many rays met a preview
--     part that is not a block (0 = the preview's result is the engine's). If the place already has that bank built,
--     the built one is left out of the world's queries (the preview stands in for it).
--   _G.GB_IGNORE = { Instance, ... } (read once and cleared): things in the place the checks are to look through, as if
--     they were gone (a fill building that will be removed before the bank is built). Named in the answer's first lines.
--     Without it such a building FAILS the overlap, walk and roof checks, as it should.
--   6. (any bank but Downtown; Downtown's count stays what it was) THE SAME BUILDING AS DOWNTOWN'S, IN ITS OWN FRAME:
--      instance for instance against Map.GarageBank.Bank: every part's place and turn in its frame (0.001), size and
--      flags; every Model's pivot (the three doors' hinge lines printed), tags and DoorKind; the lamps; the sign's word;
--      Shared/BankHeist's row for it (disk): path, mark = the front door; THE SITE: the sidewalk's inner edge on the
--      frame's line, flat terrain at the datum under the whole bank, nothing of the bank on the sidewalk, its walls
--      0.2 into the ground.
--      v8c (2026-11-21, the builder's `openSide`): THE OPEN SIDE. A bank whose +u side stands in the open has the
--      cornice along that straight too (Downtown's faces a wall 1.7 away and has none there). The builder marks each
--      such kit piece (attribute OpenSide) and the bank's folder (OpenSide = true). Here: those pieces and everything
--      under them are taken OUT of the instance-for-instance comparison, which then runs on all the others exactly as
--      before; and they are checked on their own: exactly four pieces under Kit when the folder says OpenSide (none
--      when it does not), as many parts as the west straight's cornice has, and each of them that cornice's part
--      turned half round about the bank's middle line onto the +u straight (place 0.01, turn 0.001, the same size,
--      material and flags). So a bank may differ from Downtown's by exactly those parts and by nothing else.
local Map = workspace.Map
local BANK = _G.GB_BANK or "downtown"
_G.GB_BANK = nil
local PREVIEW_IN, IGNORE_IN = _G.GB_PREVIEW, _G.GB_IGNORE
_G.GB_PREVIEW, _G.GB_IGNORE = nil, nil
local fails, n, notes = {}, 0, {}
local function ok(c, what) n += 1 if not c then fails[#fails + 1] = what end end
local GB, whole -- (`whole` = the whole-bank preview being checked, or nil; `preview` further down is v7's vault-door preview)
if PREVIEW_IN ~= nil then
	if typeof(PREVIEW_IN) ~= "Instance" or PREVIEW_IN:IsDescendantOf(game) or not PREVIEW_IN:FindFirstChild("Bank") or PREVIEW_IN:GetAttribute("BankId") ~= BANK then
		return "place_check: _G.GB_PREVIEW is not the builder's preview of bank \"" .. tostring(BANK) .. "\" (a Folder parented nowhere, attribute BankId, child Bank): nothing checked"
	end
	GB, whole = PREVIEW_IN, PREVIEW_IN
elseif BANK == "downtown" then
	GB = Map:FindFirstChild("GarageBank")
	if not GB then return "Map.GarageBank is missing" end
else
	GB = Map:FindFirstChild("Banks") and Map.Banks:FindFirstChild(BANK)
	if not GB or not GB:FindFirstChild("Bank") then return "place_check: Map.Banks." .. tostring(BANK) .. ".Bank is missing (not built). To check it before it is built: _G.GB_PREVIEW = the builder's \"preview\" of it" end
end
-- the bank's frame: its Heist.Origin (+X = u, -Z = d, Y 0 = the floor). Downtown's numbers stand in if Downtown's is missing
-- (check 4 then fails); any other bank cannot be checked without it.
local cx, z0, F0 = -368.5, 112, 2.3
local originPart = GB:FindFirstChild("Bank") and GB.Bank:FindFirstChild("Heist") and GB.Bank.Heist:FindFirstChild("Origin")
if not originPart and BANK ~= "downtown" then return "place_check: " .. BANK .. " has no Bank.Heist.Origin: its frame is not known, nothing checked" end
local O = if originPart then originPart.CFrame else CFrame.new(cx, F0, z0)
local LIFT = math.round((O.Position.Y - F0) * 1000) / 1000 -- (0 at every bank so far: the same height datum)
-- a point / a direction of the bank's frame in the world. y = the WORLD height it would have at Downtown.
local function P(u: number, y: number, d: number): Vector3
	local w = O * Vector3.new(u, 0, -d)
	return Vector3.new(w.X, y + LIFT, w.Z)
end
local function D(du: number, dy: number, dd: number): Vector3
	return O:VectorToWorldSpace(Vector3.new(du, dy, -dd))
end
-- what the world's queries look through: _G.GB_IGNORE, and the built bank a preview stands in for
local exclude = {}
if typeof(IGNORE_IN) == "table" then
	for _, inst in IGNORE_IN do
		if typeof(inst) == "Instance" then
			exclude[#exclude + 1] = inst
			notes[#notes + 1] = "IGNORED, as if it were gone (_G.GB_IGNORE): " .. inst:GetFullName()
		end
	end
end
if whole then
	local built = if BANK == "downtown" then Map:FindFirstChild("GarageBank") else (Map:FindFirstChild("Banks") and Map.Banks:FindFirstChild(BANK))
	if built then
		exclude[#exclude + 1] = built
		notes[#notes + 1] = "the built " .. built:GetFullName() .. " is left out of the world's queries: the preview stands in for it"
	end
end
local rayParams, boxParams = nil, OverlapParams.new()
if #exclude > 0 then
	rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = exclude
	boxParams.FilterType = Enum.RaycastFilterType.Exclude
	boxParams.FilterDescendantsInstances = exclude
end
-- the preview's own parts, by arithmetic (see the header)
local pvList, pvOdd, pvRays = nil, 0, 0
if whole then
	pvList = {}
	for _, d in GB:GetDescendants() do
		if d:IsA("BasePart") and d.CanQuery then
			pvList[#pvList + 1] = { part = d, cf = d.CFrame, half = d.Size / 2, block = d:IsA("Part") and d.Shape == Enum.PartType.Block }
		end
	end
end
local function pvRay(from: Vector3, dir: Vector3)
	local best, bestT = nil, math.huge
	for _, e in pvList do
		local o, v, h = e.cf:PointToObjectSpace(from), e.cf:VectorToObjectSpace(dir), e.half
		if not (math.abs(o.X) <= h.X and math.abs(o.Y) <= h.Y and math.abs(o.Z) <= h.Z) then -- (not from inside it)
			local t0, t1, met = 0, 1, true
			for _, c in { { o.X, v.X, h.X }, { o.Y, v.Y, h.Y }, { o.Z, v.Z, h.Z } } do
				if math.abs(c[2]) < 1e-12 then
					if math.abs(c[1]) > c[3] then met = false break end
				else
					local a, b = (-c[3] - c[1]) / c[2], (c[3] - c[1]) / c[2]
					if a > b then a, b = b, a end
					t0, t1 = math.max(t0, a), math.min(t1, b)
					if t0 > t1 then met = false break end
				end
			end
			if met and t0 < bestT then best, bestT = e, t0 end
		end
	end
	if not best then return nil end
	return { Position = from + dir * bestT, Instance = best.part, block = best.block }
end
local function pvBox(cf: CFrame, size: Vector3)
	local out = {}
	local aAxes, aHalf = { cf.XVector, cf.YVector, cf.ZVector }, { size.X / 2, size.Y / 2, size.Z / 2 }
	for _, e in pvList do
		local bAxes, bHalf = { e.cf.XVector, e.cf.YVector, e.cf.ZVector }, { e.half.X, e.half.Y, e.half.Z }
		local between = e.cf.Position - cf.Position
		local apart = false
		local function split(L: Vector3): boolean
			if L.Magnitude < 1e-6 then return false end
			local ra, rb = 0, 0
			for i = 1, 3 do
				ra += aHalf[i] * math.abs(aAxes[i]:Dot(L))
				rb += bHalf[i] * math.abs(bAxes[i]:Dot(L))
			end
			return math.abs(between:Dot(L)) > ra + rb
		end
		for i = 1, 3 do
			if split(aAxes[i]) or split(bAxes[i]) then apart = true break end
		end
		if not apart then
			for i = 1, 3 do
				for j = 1, 3 do
					if split(aAxes[i]:Cross(bAxes[j])) then apart = true break end
				end
				if apart then break end
			end
		end
		if not apart then out[#out + 1] = e.part end
	end
	return out
end
-- a ray / a box query of the world (and of the preview, when there is one). With no preview and nothing ignored these
-- are the engine's calls this file always made.
local function cast(from: Vector3, dir: Vector3)
	local r = if rayParams then workspace:Raycast(from, dir, rayParams) else workspace:Raycast(from, dir)
	if pvList then
		local q = pvRay(from, dir)
		if q and (not r or (q.Position - from).Magnitude < (r.Position - from).Magnitude) then
			pvRays += 1
			if not q.block then pvOdd += 1 end
			return q
		end
	end
	return r
end
local function inBox(cf: CFrame, size: Vector3)
	local list = workspace:GetPartBoundsInBox(cf, size, boxParams)
	if pvList then
		for _, h in pvBox(cf, size) do list[#list + 1] = h end
	end
	return list
end

-- 1. overlap
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Exclude
do
	local leftOut = { GB }
	for _, inst in exclude do leftOut[#leftOut + 1] = inst end
	op.FilterDescendantsInstances = leftOut
end
local hits = {}
local parts = 0
for _, d in GB:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
		local size = d.Size - Vector3.new(0.1, 0.1, 0.1) -- (touching faces are not an overlap)
		for _, h in workspace:GetPartBoundsInBox(d.CFrame, size:Max(Vector3.new(0.05, 0.05, 0.05)), op) do
			if h ~= workspace.Terrain then
				local key = h:GetFullName()
				hits[key] = (hits[key] or 0) + 1
			end
		end
	end
end
local hl = {}
for k, v in hits do hl[#hl + 1] = k .. " x" .. v end
table.sort(hl)
ok(#hl == 0, "overlaps: " .. table.concat(hl, "; "):sub(1, 900))
-- quest people's spots (Missions.Places Spots) and their talk range
local okP, Places = pcall(function() return require(game.ReplicatedStorage.Shared.Missions.Places:Clone()) end)
local nearest = math.huge
if okP and type(Places) == "table" and Places.Spots then
	for id, spot in Places.Spots do
		local pos = spot.cf and spot.cf.Position
		if pos then
			for _, m in GB:GetChildren() do
				if m:IsA("Model") then
					local cf, size = m:GetBoundingBox()
					local p = cf:PointToObjectSpace(pos)
					local dx, dz = math.max(math.abs(p.X) - size.X / 2, 0), math.max(math.abs(p.Z) - size.Z / 2, 0)
					nearest = math.min(nearest, math.sqrt(dx * dx + dz * dz))
				end
			end
		end
	end
	ok(nearest > 20, "a quest person's spot is within 20 studs: " .. nearest)
	notes[#notes + 1] = string.format("nearest quest person's spot: %.0f studs", nearest)
else
	notes[#notes + 1] = "Missions.Places could not be read: quest spots not checked (" .. tostring(Places):sub(1, 80) .. ")"
end

-- 2. walk
local function walk(name, pts)
	local last: number? = nil
	local bad = 0
	local firstBad = ""
	local steps = 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		for s = 0, len, 0.5 do
			local p = a + (b - a) * (s / len)
			local r = cast(Vector3.new(p.X, 12 + LIFT, p.Z), Vector3.new(0, -20, 0))
			steps += 1
			if not r then
				bad += 1
				firstBad = firstBad ~= "" and firstBad or string.format("no floor at (%.1f, %.1f)", p.X, p.Z)
			else
				local y = r.Position.Y
				if last and math.abs(y - last) > 0.61 then
					bad += 1
					firstBad = firstBad ~= "" and firstBad or string.format("a %.2f step at (%.1f, %.1f) on %s", y - last, p.X, p.Z, r.Instance:GetFullName())
				end
				last = y
				for _, h in inBox(CFrame.new(p.X, y + 0.65 + 2.2, p.Z) * O.Rotation, Vector3.new(2, 4.4, 2)) do -- (from a step's height up: a 0.5 riser ahead is walked up)
					if h ~= workspace.Terrain and h.CanCollide then
						bad += 1
						firstBad = firstBad ~= "" and firstBad or string.format("%s in the way at (%.1f, %.1f, %.1f)", h:GetFullName(), p.X, y, p.Z)
						break
					end
				end
			end
		end
	end
	ok(bad == 0, name .. ": " .. bad .. " bad of " .. steps .. " (" .. firstBad .. ")")
	notes[#notes + 1] = string.format("%s: %d samples, %d bad", name, steps, bad)
end
local V = Vector3.new
-- (v3, 2026-11-21: the garage was removed; its checks run only when it stands, and without it its lot must be bare)
-- (v8b: the garage was Downtown's alone: neither it nor its lot is looked at for another bank)
local Garage = if BANK == "downtown" then GB:FindFirstChild("Garage") else nil
local gz = Garage and Garage:GetAttribute("DoorZ") or 293.65 -- (v2: the kit storefront's glass door)
if Garage then
	walk("garage: sidewalk -> door -> floor", { V(-137, 0, gz), V(-120, 0, gz), V(-110, 0, 305), V(-118, 0, 292), V(-120, 0, 270) })
elseif BANK == "downtown" then
	local left = {}
	-- (x -131.9 .. -89: from the sidewalk's edge at -132 to the building behind; the lot's terrain dips to -0.75 along its
	-- north edge, as it did before anything was built)
	for _, h in workspace:GetPartBoundsInBox(CFrame.new(-110.45, 12, 290.4), V(42.9, 26, 62)) do
		if h ~= workspace.Terrain then left[#left + 1] = h:GetFullName() end
	end
	ok(#left == 0, "the garage's lot is not bare: " .. table.concat(left, "; "):sub(1, 400))
	local ground = 0
	for x = -131, -90, 4 do
		for z = 261, 320, 4 do
			local r = workspace:Raycast(V(x, 60, z), V(0, -80, 0))
			if r and r.Instance == workspace.Terrain and r.Position.Y < 0.05 and r.Position.Y > -0.8 then ground += 1 end
		end
	end
	ok(ground == 11 * 15, "the garage's lot: bare ground at " .. ground .. " of 165 points")
	notes[#notes + 1] = string.format("no garage: its lot has %d parts on it, bare ground at %d of 165 points", #left, ground)
end
local function B(u, d) return P(u, 0, d) end -- (v8b: in the bank's frame; Downtown's is (cx + u, 0, z0 - d) as before)
walk("bank: sidewalk -> steps -> door -> lobby -> hall door", { B(0, -5), B(0, 12), B(0, 20), B(-13.5, 30), B(-13.5, 37) })
walk("bank: west lane -> middle lane -> east lane -> vault -> podium", { B(-13.5, 37), B(-13.2, 59), B(0, 59), B(0, 38), B(13, 38), B(13, 61), B(13, 66), B(-4.5, 68.5) })
walk("bank: way out", { B(-4.5, 68.5), B(13, 66), B(13, 38), B(0, 38), B(0, 59), B(-13.2, 59), B(-13.5, 30), B(0, 20), B(0, -5) })

-- 3. doors: free width at chest height and free height in the middle
local function gap(name, at: Vector3, across: Vector3, wantW, wantH)
	local l = cast(at, -across * 20)
	local r = cast(at, across * 20)
	local w = (l and (l.Position - at).Magnitude or 20) + (r and (r.Position - at).Magnitude or 20)
	local up = cast(at, Vector3.new(0, 30, 0))
	local dn = cast(at, Vector3.new(0, -30, 0))
	local h = (up and (up.Position - at).Magnitude or 30) + (dn and (dn.Position - at).Magnitude or 30)
	ok(w >= wantW and h >= wantH, string.format("%s: %.1f wide, %.1f tall", name, w, h))
	notes[#notes + 1] = string.format("%s: %.1f wide, %.1f tall", name, w, h)
end
if Garage then
	gap("garage door", V(-126.6, 4, gz), V(0, 0, 1), 3.9, 7.4) -- (the kit's door: 4 x 7.5)
end
gap("bank front door (stone face)", P(0, 6, 10.25), D(1, 0, 0), 4.9, 8.5)
gap("bank front door", P(0, 6, 11.75), D(1, 0, 0), 4.9, 8.5)
-- v2: the kit collides with nothing and is never queried; the glass doors are see-through; the bank is closed all the way up
local kitHit, kitN, glassDoors = 0, 0, 0
for _, d in GB:GetDescendants() do
	if d:IsA("MeshPart") and (d:IsDescendantOf(GB.Bank.Kit) or (Garage ~= nil and d:IsDescendantOf(Garage.Face)) or d:IsDescendantOf(GB.Bank.Doors)) then
		kitN += 1
		if d.CanCollide or d.CanQuery then kitHit += 1 end
		if d.Name:lower():find("glass", 1, true) and d.Parent.Name ~= "Kit" and d.Transparency >= 0.5 then glassDoors += 1 end
	end
end
ok(kitHit == 0, kitHit .. " kit parts collide or are queried")
-- (v7: the hall's door may be the vault door, DoorKind "Vault": then the bank has two glass doors, not three. Every door
-- that is not a vault door must be a glass one with a see-through pane of its own.)
local doorModels, vaultDoors, glassModels = 0, 0, 0
for _, m in GB.Bank.Doors:GetChildren() do
	if m:IsA("Model") then
		doorModels += 1
		if m:GetAttribute("DoorKind") == "Vault" then
			vaultDoors += 1
		else
			local pane = false
			for _, d in m:GetDescendants() do
				if d:IsA("MeshPart") and d.Name:lower():find("glass", 1, true) and d.Transparency >= 0.5 then pane = true end
			end
			if pane then glassModels += 1 end
		end
	end
end
local wantGlass = doorModels - vaultDoors
ok(doorModels == 3 and vaultDoors <= 1, "the bank's doors: " .. doorModels .. ", vault doors " .. vaultDoors .. " (want 3 doors, at most one a vault door)")
ok(glassModels == wantGlass, "glass doors with a see-through pane: " .. glassModels .. " of " .. wantGlass)
ok(glassDoors >= wantGlass + (if Garage then 1 else 0), "see-through door glass: " .. glassDoors .. " (want one for each of the bank's " .. wantGlass .. " glass doors, and the garage's when it stands)")
notes[#notes + 1] = string.format("kit parts %d, see-through door panes %d; the bank's doors: %d glass, %d vault", kitN, glassDoors, glassModels, vaultDoors)
local closed = 0
-- (v8b: (u, d) of the five points that were world (-368, 70), (-385, 40), (-352, 100), (-389.5, 60), (-347.5, 60))
for _, p in { { 0.5, 42 }, { -16.5, 72 }, { 16.5, 12 }, { -21, 52 }, { 21, 52 } } do
	local r = cast(P(p[1], 300, p[2]), V(0, -320, 0))
	if r and r.Instance.Name == "RoofTop" and r.Instance.CanCollide then closed += 1 end
end
ok(closed == 5, "the bank's top roof under the sky at " .. closed .. " of 5 points")
local sides = 0
for _, y in { 8, 22, 38 } do
	-- (from a stud outside each of the kit's wall planes, inward: the kit is not queried, so the first thing met is the wall)
	-- (v8b: were, in the world, x cx -+ 23.5 at z 60 going east / west, and x cx + 12 at z z0 - 77.7 / z0 - 8.5 going south / north)
	for _, ray in { { P(-23.5, y, 52), D(1, 0, 0) }, { P(23.5, y, 52), D(-1, 0, 0) }, { P(12, y, 77.7), D(0, 0, -1) }, { P(12, y, 8.5), D(0, 0, 1) } } do
		local r = cast(ray[1], ray[2] * 4)
		if r and r.Instance:IsDescendantOf(GB.Bank) and r.Instance.CanCollide then sides += 1 end
	end
end
ok(sides == 12, "a colliding bank wall met from all four sides at three heights: " .. sides .. " of 12")
gap("bank hall door", P(-13.5, 6, 34.5), D(1, 0, 0), 4.9, 8.5)
gap("bank vault door", P(13, 6, 62.5), D(1, 0, 0), 4.9, 8.5)

-- 4. housekeeping
local loose, touch, scripts, studs = 0, 0, 0, 0
for _, d in GB:GetDescendants() do
	if d:IsA("BasePart") then
		if not d.Anchored then loose += 1 end
		if d.CanTouch then touch += 1 end
		if d:IsA("Part") and (d.TopSurface ~= Enum.SurfaceType.Smooth or d.BottomSurface ~= Enum.SurfaceType.Smooth) then studs += 1 end
	elseif d:IsA("LuaSourceContainer") then
		scripts += 1
	end
end
ok(loose == 0, loose .. " parts not anchored")
ok(touch == 0, touch .. " parts with CanTouch on")
ok(scripts == 0, scripts .. " scripts")
ok(studs == 0, studs .. " Parts with stud surfaces")
local heist = GB:FindFirstChild("Bank") and GB.Bank:FindFirstChild("Heist")
ok(heist ~= nil and heist.ModelStreamingMode == Enum.ModelStreamingMode.Persistent and heist:FindFirstChild("Origin") ~= nil, "Heist.Origin persistent")
local lights = 0
for _, d in GB:GetDescendants() do if d:IsA("Light") then lights += 1 ok(d.Shadows == false, "a light casts shadows") end end
-- v4 (2026-11-21, "at night the bank is way too brihgt"): no lamp of the bank can light anything outside it. Each is a
-- SpotLight shining straight down whose cone, at ground level (y -0.2), is still inside the kit's wall planes
-- (u +-22.5, d 9.5 .. 77). Before, they were shadowless PointLights of range 26-30 that reached through the walls: the
-- table below gives, for four spots outside, a plain model of what reached them (brightness x (1 - distance / range)^2,
-- summed: a comparison of before and after, not the engine's own luminance).
local OLD = { { -9, 23, 30, 1.4 }, { 9, 23, 30, 1.4 }, { -13, 48.5, 26, 0.7 }, { 0, 48.5, 26, 0.7 }, { 13, 48.5, 26, 0.7 }, { 0, 68.5, 26, 1.0 } } -- u, d, range, brightness at y 14.6
local SPOTS = { { "the stone front under the porch", 0, 8, 9.5 }, { "the porch floor", 0, 2.3, 6 }, { "the west wall's outside", -22.5, 8, 23 }, { "the west sidewalk", -25, 0.8, 23 }, { "the west wall's second storey", -22.5, 22, 48 } }
local lampN, leak = 0, 0
local lampNotes = {}
for _, d in GB.Bank:GetDescendants() do
	if d:IsA("Light") then
		lampN += 1
		local at = (d.Parent :: Attachment).WorldPosition
		local inFrame = O:PointToObjectSpace(at) -- (v8b: the bank's frame; Downtown's u = x - cx, d = z0 - z as before)
		local u, dd = inFrame.X, -inFrame.Z
		local down = d:IsA("SpotLight") and d.Face == Enum.NormalId.Bottom and (d.Parent :: Attachment).WorldCFrame.UpVector.Y > 0.999
		local foot = if d:IsA("SpotLight") then (at.Y - LIFT + 0.2) * math.tan(math.rad(d.Angle / 2)) else math.huge
		local room = math.min(u + 22.5, 22.5 - u, dd - 9.5, 77 - dd)
		if not down or foot >= room then leak += 1 end
		lampNotes[#lampNotes + 1] = string.format("(%.1f, %.1f) cone foot %.2f of %.2f to the nearest wall plane", u, dd, foot, room)
	end
end
if GB:GetAttribute("ClientLamps") == true then -- (HALO ROBBERY 2026-11-25: its lamps are client-made: none may be laid)
	ok(lampN == 0, lampN .. " lamps laid in a bank whose lamps are client-made (want 0)")
else
ok(lampN >= 6 and leak == 0, leak .. " of " .. lampN .. " bank lamps can reach outside")
end
notes[#notes + 1] = "bank lamps (u, d): " .. table.concat(lampNotes, "; ")
for _, s in SPOTS do
	local before = 0
	for _, o in OLD do
		local dist = (V(o[1], 14.6 - F0, o[2]) - V(s[2], s[3] - F0, s[4])).Magnitude
		if dist < o[3] then before += o[4] * (1 - dist / o[3]) ^ 2 end
	end
	local after = 0
	for _, d in GB.Bank:GetDescendants() do
		if d:IsA("SpotLight") then
			local at = (d.Parent :: Attachment).WorldPosition
			local p = P(s[2], s[3], s[4])
			local drop = at.Y - p.Y
			local flat = (V(at.X, 0, at.Z) - V(p.X, 0, p.Z)).Magnitude
			local dist = (at - p).Magnitude
			if drop > 0 and flat < drop * math.tan(math.rad(d.Angle / 2)) and dist < d.Range then after += d.Brightness * (1 - dist / d.Range) ^ 2 end
		end
	end
	ok(after == 0, "the bank's lamps reach " .. s[1] .. ": " .. after)
	notes[#notes + 1] = string.format("lamp light reaching %s: before %.2f, now %.2f", s[1], before, after)
end
-- v4: the doors swing (Controllers/DoorController): three tagged models, each pivoted on its hinge with the leaf along +X.
-- v7: a vault door (DoorKind "Vault") is on its hinge when its pivot is upright at the floor, its LookVector goes into the
-- building (the hall is the vault side), its leaf lies on the pivot's +X side with nothing but a hinge knuckle behind the
-- hinge line (0.3), and the pivot stands on the main disc's front face (the largest cylinder's room-side end, 0.01).
local CS = game:GetService("CollectionService")
-- the bank's frame O (set at the top): +X east (u), Y 0 = the floor, -Z into the building (d). (Heist.Origin; were
-- Downtown's missing, check 4 has already failed and the builder's own numbers stand in.)
local swing = 0
local swingNotes = {}
local function solidParts(m: Model): number
	local solid = 0
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and (p.CanCollide or p.CanQuery or p.CanTouch or not p.Anchored) then solid += 1 end end
	return solid
end
-- a vault door on its hinge (true / false) and the numbers it was judged by
local function vaultOnHinge(m: Model): (boolean, string)
	local cf = m:GetBoundingBox()
	local pv = m:GetPivot()
	local c = pv:PointToObjectSpace(cf.Position)
	local behind, disc = 0, nil
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				behind = math.min(behind, pv:PointToObjectSpace(p.CFrame * Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, sz * p.Size.Z / 2)).X)
			end end end
			if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and (disc == nil or p.Size.Y > disc.Size.Y) then disc = p end
		end
	end
	local face = if disc then pv:PointToObjectSpace(disc.Position).Z + disc.Size.X / 2 else math.huge -- the disc's front, from the hinge plane
	local floorOff = O:PointToObjectSpace(pv.Position).Y
	local onHinge = c.X > 1 and behind >= -0.3 and math.abs(face) < 0.01 and math.abs(floorOff) < 0.01 and pv.LookVector:Dot(O.LookVector) > 0.9999
	return onHinge and solidParts(m) == 0 and pv.UpVector.Y > 0.999,
		string.format("%s (vault): leaf middle %.2f along +X, %.2f behind the hinge line, disc front %.3f from the hinge plane, pivot %.3f off the floor", m.Name, c.X, -behind, face, floorOff)
end
for _, m in GB.Bank.Doors:GetChildren() do
	if m:IsA("Model") and CS:HasTag(m, "SwingDoor") then
		if m:GetAttribute("DoorKind") == "Vault" then
			local good, note = vaultOnHinge(m)
			if good then swing += 1 end
			swingNotes[#swingNotes + 1] = note
		else
			local cf, size = m:GetBoundingBox()
			local pv = m:GetPivot()
			local c = pv:PointToObjectSpace(cf.Position)
			local wide = math.max(size.X, size.Z)
			if math.abs(c.X - wide / 2) < 0.05 and math.abs(c.Z) < 0.3 and math.abs(c.Y - size.Y / 2) < 0.05 and solidParts(m) == 0 and pv.UpVector.Y > 0.999 then swing += 1 end
		end
	end
end
ok(swing == 3, "swing doors pivoted on their hinge, leaf along +X, touching nothing: " .. swing .. " of 3")
for _, s in swingNotes do notes[#notes + 1] = s end

-- 5. v7: THE VAULT DOOR (see the header). All in the bank's frame: u east, y up from the floor, d into the building.
local vault, vframe, vfrom = nil, nil, ""
for _, m in GB.Bank.Doors:GetChildren() do
	if m:IsA("Model") and m:GetAttribute("DoorKind") == "Vault" then
		vault, vframe, vfrom = m, GB.Bank:FindFirstChild(m.Name .. "Frame", true), "the place"
	end
end
local preview = _G.GB_VAULT_PREVIEW
if not vault and typeof(preview) == "Instance" then
	vault, vframe, vfrom = preview:FindFirstChild("HallDoor"), preview:FindFirstChild("HallDoorFrame"), "the builder's vault_preview (parented nowhere)"
end
if not vault then
	notes[#notes + 1] = "VAULT DOOR: none in the place (HallDoor is still a glass door) and no _G.GB_VAULT_PREVIEW: section 5 checked nothing"
else
	local function bankOf(p: Vector3): (number, number, number)
		local l = O:PointToObjectSpace(p)
		return l.X, l.Y, -l.Z
	end
	local function ext(p: BasePart)
		local e = { u0 = math.huge, u1 = -math.huge, y0 = math.huge, y1 = -math.huge, d0 = math.huge, d1 = -math.huge }
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local u, y, d = bankOf(p.CFrame * Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, sz * p.Size.Z / 2))
			e.u0, e.u1, e.y0, e.y1, e.d0, e.d1 = math.min(e.u0, u), math.max(e.u1, u), math.min(e.y0, y), math.max(e.y1, y), math.min(e.d0, d), math.max(e.d1, d)
		end end end
		return e
	end
	-- points whose hull holds the part: a cylinder's two end circles as 64-gons drawn round them (so never inside the
	-- true circle); anything else (a block, a union) its box's corners
	local function hull(p: BasePart): { Vector3 }
		local s, out = p.Size, {}
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
			local r = math.max(s.Y, s.Z) / 2 / math.cos(math.pi / 64)
			for i = 0, 63 do
				local a = i / 64 * 2 * math.pi
				out[#out + 1] = p.CFrame * Vector3.new(-s.X / 2, r * math.cos(a), r * math.sin(a))
				out[#out + 1] = p.CFrame * Vector3.new(s.X / 2, r * math.cos(a), r * math.sin(a))
			end
		else
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				out[#out + 1] = p.CFrame * Vector3.new(sx * s.X / 2, sy * s.Y / 2, sz * s.Z / 2)
			end end end
		end
		return out
	end
	local Inside, Body = GB.Bank:FindFirstChild("Inside"), GB.Bank:FindFirstChild("Body")
	local wW, wE, wH = Inside and Inside:FindFirstChild("LobbyNorthW"), Inside and Inside:FindFirstChild("LobbyNorthE"), Inside and Inside:FindFirstChild("LobbyNorthHead")
	local wallW, ceiling, floor = Body and Body:FindFirstChild("WallW"), Body and Body:FindFirstChild("Ceiling"), Body and Body:FindFirstChild("FloorLobby")
	ok(vframe ~= nil and wW ~= nil and wE ~= nil and wH ~= nil and wallW ~= nil and ceiling ~= nil and floor ~= nil, "vault door: its frame model or the lobby's walls are missing")
	-- the swing's numbers: Shared/DoorConfig from disk
	local okC, DoorConfig = pcall(function()
		return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/src/Shared/DoorConfig.lua?t=" .. os.clock(), true), "=DoorConfig(disk)")()
	end)
	ok(okC and type(DoorConfig) == "table" and type(DoorConfig.read) == "function", "vault door: Shared/DoorConfig (disk) could not be read or has no read(): " .. tostring(DoorConfig):sub(1, 120))
	if vframe and wW and wE and wH and wallW and ceiling and floor and okC and type(DoorConfig) == "table" and type(DoorConfig.read) == "function" then
		local eW, eE, eH, eWest, eCeil, eFloor = ext(wW), ext(wE), ext(wH), ext(wallW), ext(ceiling), ext(floor)
		-- the doorway's opening, the wall face the door hangs on (the lobby's side), the lobby's west wall and ceiling
		local hole = { u0 = eW.u1, u1 = eE.u0, y0 = eFloor.y1, y1 = eH.y0, d0 = eW.d0, d1 = eW.d1 }
		local wallPlane, westFace, ceil = eW.d0, eWest.u1, eCeil.y0
		ok(math.abs(hole.u0 + 16) < 0.01 and math.abs(hole.u1 + 11) < 0.01 and math.abs(hole.y0) < 0.01 and math.abs(hole.y1 - 9) < 0.01 and math.abs(hole.d0 - 34) < 0.01 and math.abs(hole.d1 - 35) < 0.01,
			string.format("vault door: the hall doorway is u %.2f .. %.2f, y %.2f .. %.2f, d %.2f .. %.2f (planned -16 .. -11, 0 .. 9, 34 .. 35)", hole.u0, hole.u1, hole.y0, hole.y1, hole.d0, hole.d1))
		local mu, my = (hole.u0 + hole.u1) / 2, (hole.y0 + hole.y1) / 2
		local corner = math.sqrt(((hole.u1 - hole.u0) / 2) ^ 2 + ((hole.y1 - hole.y0) / 2) ^ 2)

		-- a. every part's flags (the leaf, the hinges, the frame)
		local ALLOWED = { [Enum.Material.Metal] = true, [Enum.Material.DiamondPlate] = true, [Enum.Material.SmoothPlastic] = true }
		local badFlags, extras, leafN, hingeN, frameN = {}, 0, 0, 0, 0
		for _, model in { vault, vframe } do
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					if model == vframe then frameN += 1 elseif d.Name:find("^Knuckle") or d.Name:find("^Arm") then hingeN += 1 else leafN += 1 end
					local bad = not d.Anchored or d.CanCollide or d.CanTouch or d.CanQuery or d.CastShadow or d.Transparency ~= 0 or d.Reflectance > 0.1 or not ALLOWED[d.Material]
						or d:IsA("MeshPart") or (d:IsA("Part") and (d.TopSurface ~= Enum.SurfaceType.Smooth or d.BottomSurface ~= Enum.SurfaceType.Smooth))
					if bad then badFlags[#badFlags + 1] = d.Name end
				elseif not d:IsA("Model") and not d:IsA("Folder") then
					extras += 1 -- (a decal, texture, light, gui, script, mesh: none belongs on it)
				end
			end
		end
		ok(#badFlags == 0, "vault door: parts with a wrong flag (anchored, no collide / touch / query / shadow, opaque, Metal / DiamondPlate / SmoothPlastic, smooth): " .. table.concat(badFlags, ", "))
		ok(extras == 0, "vault door: " .. extras .. " things on it that are not parts (decals, textures, lights, scripts)")
		ok(CS:HasTag(vault, "SwingDoor") and not CS:HasTag(vframe, "SwingDoor"), "vault door: the leaf must be tagged SwingDoor and its frame not")
		local hung, hungNote = vaultOnHinge(vault)
		ok(hung, "vault door: not on its hinge: " .. hungNote)
		if vfrom ~= "the place" then notes[#notes + 1] = "  " .. hungNote end
		ok(leafN + hingeN <= 30, "vault door: leaf + hinge " .. (leafN + hingeN) .. " parts (aim: 30 or fewer)")

		-- b. the swing, degree by degree
		local sw = DoorConfig.read(vault)
		ok(sw.kind == "Vault" and sw.way ~= 0, "vault door: kind " .. tostring(sw.kind) .. ", way " .. tostring(sw.way) .. " (a vault door swings one way only)")
		local pv = vault:GetPivot()
		local leafSign = if pv:PointToObjectSpace((vault:GetBoundingBox()).Position).X < 0 then -1 else 1
		local toBank = O:Inverse() * pv
		local pts = {} -- { name, points in the pivot's frame }
		for _, d in vault:GetDescendants() do
			if d:IsA("BasePart") then
				local list = hull(d)
				for i, p in list do list[i] = pv:PointToObjectSpace(p) end
				pts[#pts + 1] = { d.Name, list }
			end
		end
		-- the frame ring: its hole's narrowest radius and its face
		local ringParts, ringUnion = {}, nil
		for _, d in vframe:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Ring" then
				ringParts[#ringParts + 1] = d
				if d:IsA("PartOperation") then ringUnion = d end
			end
		end
		local inner, outer, proud = vframe:GetAttribute("Inner"), vframe:GetAttribute("Outer"), vframe:GetAttribute("Proud")
		ok(#ringParts >= 1 and type(inner) == "number" and type(outer) == "number" and type(proud) == "number", "vault door: the frame ring or its Inner / Outer / Proud attributes are missing")
		inner, outer, proud = inner or 0, outer or 0, proud or 0
		local sides = 0
		if ringUnion then
			-- (a union of two cylinders: 8 triangles a side; its corners are on the radii, so its flats are nearer the middle)
			local okT, tris = pcall(function() return ringUnion.TriangleCount end)
			sides = if okT and type(tris) == "number" and tris >= 64 then tris / 8 else 24
		end
		local innerMin = if ringUnion then inner * math.cos(math.pi / sides) else inner
		local ringFace = wallPlane - proud
		local worst = { d = -math.huge, dAt = "", u = math.huge, uAt = "", y = -math.huge, yLow = math.huge, hole = 0, holeAt = "", ring = 0, ringAt = "", reach = 0 }
		local steps = math.ceil(sw.angle)
		local openU1, openAt = -math.huge, ""
		for k = 0, steps do
			local a = math.min(k, sw.angle)
			local M = toBank * CFrame.Angles(0, math.rad(sw.way * leafSign * a), 0)
			for _, e in pts do
				for _, p in e[2] do
					local q = M * p
					local u, y, d = q.X, q.Y, -q.Z
					if d > worst.d then worst.d, worst.dAt = d, string.format("%s at %g deg", e[1], a) end
					if u < worst.u then worst.u, worst.uAt = u, string.format("%s at %g deg", e[1], a) end
					worst.y, worst.yLow = math.max(worst.y, y), math.min(worst.yLow, y)
					if u > hole.u0 and u < hole.u1 and y > hole.y0 and y < hole.y1 and d > hole.d0 and d < hole.d1 then
						worst.hole += 1
						worst.holeAt = worst.holeAt ~= "" and worst.holeAt or string.format("%s at %g deg", e[1], a)
					end
					-- (deeper than the frame ring's face it must be inside the ring's hole)
					if d > ringFace + 1e-4 and math.sqrt((u - mu) ^ 2 + (y - my) ^ 2) >= innerMin then
						worst.ring += 1
						worst.ringAt = worst.ringAt ~= "" and worst.ringAt or string.format("%s at %g deg", e[1], a)
					end
					if k == steps and u > openU1 then openU1, openAt = u, e[1] end
					if k == 0 then worst.reach = math.max(worst.reach, math.sqrt(p.X * p.X + p.Z * p.Z)) end
				end
			end
		end
		ok(worst.hole == 0, string.format("vault door: %d leaf points inside the doorway's opening (%s)", worst.hole, worst.holeAt))
		ok(worst.d <= wallPlane, string.format("vault door: the leaf crosses its wall's face (d %.2f): d %.4f, %s", wallPlane, worst.d, worst.dAt))
		ok(worst.u >= westFace + 0.02, string.format("vault door: the leaf reaches the west wall's face (u %.2f): u %.4f, %s", westFace, worst.u, worst.uAt))
		ok(worst.y <= ceil - 0.02, string.format("vault door: the leaf reaches the ceiling (y %.2f): y %.3f", ceil, worst.y))
		ok(worst.yLow >= eFloor.y0 + 0.05 and worst.yLow < 0, string.format("vault door: the leaf's foot (y %.2f) must be sunk in the lobby's floor (y %.2f .. 0)", worst.yLow, eFloor.y0))
		ok(worst.ring == 0, string.format("vault door: %d leaf points inside the frame ring's body (%s)", worst.ring, worst.ringAt))
		ok(hole.u0 - openU1 >= 2, string.format("vault door: open, the leaf is %.2f from the doorway's west side (%s; want 2+)", hole.u0 - openU1, openAt))
		-- the walk to the doorway (the walk checks' line: never west of the doorway's middle), a body 2 wide
		ok((mu - 1) - openU1 >= 2, string.format("vault door: open, the leaf is %.2f from a body walking to the doorway (want 2+)", (mu - 1) - openU1))
		notes[#notes + 1] = string.format("VAULT DOOR (%s): leaf %d + hinge %d parts, frame %d parts (ring: %s); kind %s, way %d (side of the pivot it swings to: %s), angle %g, time %g, near %g, far %g, ease %g",
			vfrom, leafN, hingeN, frameN, if ringUnion then string.format("1 union, %d sides", sides) else #ringParts .. " boxes", tostring(sw.kind), sw.way, if sw.way < 0 then "+Z, behind its LookVector" else "-Z, where its LookVector points", sw.angle, sw.time, sw.near, sw.far, sw.ease)
		notes[#notes + 1] = string.format("  swing 0 .. %g deg: deepest d %.4f (%s; wall face %.2f); west-most u %.4f (%s; west wall %.2f: %.3f clear); y %.2f .. %.2f (ceiling %.2f: %.2f clear); points in the opening %d, in the ring's body %d",
			sw.angle, worst.d, worst.dAt, wallPlane, worst.u, worst.uAt, westFace, worst.u - westFace, worst.yLow, worst.y, ceil, ceil - worst.y, worst.hole, worst.ring)
		notes[#notes + 1] = string.format("  open %g deg: east-most u %.3f (%s): %.2f clear of the doorway's west side (u %.2f), %.2f clear of a body on the walk line; sweep radius %.2f about the hinge",
			sw.angle, openU1, openAt, hole.u0 - openU1, hole.u0, (mu - 1) - openU1, worst.reach)

		-- c. the frame (never moves): the ring round the opening, never in it; nothing in the west wall or proud beyond `proud`
		local function overlapsHole(p: BasePart): boolean -- a box (any turn about the wall's normal) against the opening's rectangle, in (u, y)
			local cu, cy = bankOf(p.Position)
			local c = Vector2.new(cu, cy)
			local r3, u3 = O:VectorToObjectSpace(p.CFrame.RightVector), O:VectorToObjectSpace(p.CFrame.UpVector)
			local ax, ay = Vector2.new(r3.X, r3.Y), Vector2.new(u3.X, u3.Y)
			if ax.Magnitude < 0.99 or ay.Magnitude < 0.99 then return true end -- (not flat on the wall: cannot be judged here)
			local hc, hh = Vector2.new(mu, my), Vector2.new((hole.u1 - hole.u0) / 2, (hole.y1 - hole.y0) / 2)
			local bh = Vector2.new(p.Size.X / 2, p.Size.Y / 2)
			for _, axis in { Vector2.new(1, 0), Vector2.new(0, 1), ax.Unit, ay.Unit } do
				local rBox = math.abs(ax:Dot(axis)) * bh.X + math.abs(ay:Dot(axis)) * bh.Y
				local rHole = math.abs(axis.X) * hh.X + math.abs(axis.Y) * hh.Y
				if math.abs((c - hc):Dot(axis)) >= rBox + rHole then return false end
			end
			return true
		end
		local inHole, frameBad = 0, {}
		for _, d in vframe:GetDescendants() do
			if d:IsA("BasePart") then
				local e = ext(d)
				if d == ringUnion then
					local cu, cy = bankOf(d.Position)
					if math.abs(cu - mu) > 0.01 or math.abs(cy - my) > 0.01 or math.abs(math.max(d.Size.Y, d.Size.Z) - 2 * outer) > 0.02 then frameBad[#frameBad + 1] = "the ring is not round the doorway's middle at its Outer radius" end
					if innerMin < corner + 0.02 then inHole += 1 end
				elseif d.Name == "Ring" then
					if overlapsHole(d) then inHole += 1 end
				elseif e.u1 > hole.u0 and e.u0 < hole.u1 and e.y1 > hole.y0 and e.y0 < hole.y1 then
					inHole += 1
				end
				if e.u0 < westFace or e.y1 > ceil or e.d1 > wallPlane + 1e-3 or e.d0 < wallPlane - 1.2 then frameBad[#frameBad + 1] = d.Name .. " out of place" end
			end
		end
		ok(inHole == 0, "vault door: " .. inHole .. " frame parts stand in the doorway's opening")
		ok(#frameBad == 0, "vault door frame: " .. table.concat(frameBad, "; "))
		ok(inner >= 5.2 and outer <= mu - westFace and proud > 0 and proud <= 0.3, string.format("vault door frame: ring %.2f .. %.2f, %.2f proud (want inner 5.2+, outer inside the west wall's %.2f, proud to 0.3)", inner, outer, proud, mu - westFace))
		notes[#notes + 1] = string.format("  frame ring: radii %.2f .. %.2f, %.2f proud; its hole is never narrower than %.3f, the opening's corners are %.3f from the middle (%.3f clear); %.2f from the west wall",
			inner, outer, proud, innerMin, corner, innerMin - corner, (mu - outer) - westFace)

		-- d. the swept volume against the lobby's props (lamps are attachments in the ceiling: not parts, not counted):
		-- every prop part's nearest possible point (its middle less half its level diagonal) is beyond the sweep radius
		local hu, _, hd = bankOf(pv.Position)
		local nearestProp, nearestName = math.huge, "-"
		local Props = GB.Bank:FindFirstChild("Props")
		for _, d in (if Props then Props:GetDescendants() else {}) do
			if d:IsA("BasePart") then
				local cu, _, cd = bankOf(d.Position)
				local gapTo = math.sqrt((cu - hu) ^ 2 + (cd - hd) ^ 2) - d.Size.Magnitude / 2
				if gapTo < nearestProp then nearestProp, nearestName = gapTo, d:GetFullName() end
			end
		end
		ok(nearestProp > worst.reach + 1, string.format("vault door: a prop is within the swept volume: %s, %.2f from the hinge (sweep radius %.2f)", nearestName, nearestProp, worst.reach))
		notes[#notes + 1] = string.format("  nearest prop to the hinge line: %.1f studs (%s); sweep radius %.2f", nearestProp, nearestName:match("[^%.]+%.[^%.]+$") or nearestName, worst.reach)
	end
end
-- 6. v8b: THE SAME BUILDING AS DOWNTOWN'S, IN ITS OWN FRAME, AND ITS SITE (any bank but Downtown; see the header)
local n5 = n
if BANK ~= "downtown" then
	local DT = Map:FindFirstChild("GarageBank") and Map.GarageBank:FindFirstChild("Bank")
	local OD = DT and DT:FindFirstChild("Heist") and DT.Heist:FindFirstChild("Origin")
	ok(OD ~= nil, "6: Downtown's bank (Map.GarageBank.Bank.Heist.Origin) is not there: nothing to compare with")
	if OD then
		local FD = OD.CFrame
		-- how far CFrame b is from a: studs, and the largest difference of a rotation-matrix entry
		local function apart(a: CFrame, b: CFrame): (number, number)
			local r = table.pack(a:ToObjectSpace(b):GetComponents())
			local rot = 0
			for i, want in { 1, 0, 0, 0, 1, 0, 0, 0, 1 } do rot = math.max(rot, math.abs(r[3 + i] - want)) end
			return math.sqrt(r[1] * r[1] + r[2] * r[2] + r[3] * r[3]), rot
		end
		local function tagsOf(inst: Instance): string
			local t = CS:GetTags(inst)
			table.sort(t)
			return table.concat(t, ",")
		end
		-- (v8c) the open side's cornice pieces (the builder's attribute OpenSide) are not Downtown's: left out here,
		-- checked on their own below
		local A, X = DT:GetDescendants(), {}
		if GB:GetAttribute("Shell") == "halo" or GB:GetAttribute("ClientLamps") == true then -- (HALO ROBBERY 2026-11-25)
			local halo = GB:GetAttribute("Shell") == "halo"
			local PORTICO = { Beam = true, ReturnW = true, ReturnE = true, Cornice = true, PedimentW = true, PedimentE = true, Medallion = true }
			local DKit = DT:FindFirstChild("Kit")
			local keep, dropped = {}, 0
			for _, a in A do
				local drop = false
				if halo then
					local nm = a.Name
					if a.Parent and a.Parent.Name == "Front" and (PORTICO[nm] or nm:match("^ColBase") or nm:match("^ColShaft") or nm:match("^ColCap")) then drop = true end
					local piece: Instance? = a
					while piece and piece.Parent ~= DKit do piece = piece.Parent end
					if piece and piece:IsA("Model") and (piece :: Model):GetPivot().Position.Y >= 14.9 then drop = true end
				end
				if GB:GetAttribute("ClientLamps") == true and (a:IsA("Light") or (a:IsA("Attachment") and a.Name == "Lamp" and a.Parent ~= nil and a.Parent.Name == "Ceiling")) then drop = true end
				if drop then dropped += 1 else keep[#keep + 1] = a end
			end
			A = keep
			notes[#notes + 1] = string.format("  S4b: %d of Downtown's instances left out of the comparison (what the halo shell / client lamps do not lay)", dropped)
		end
		for _, d in GB.Bank:GetDescendants() do
			local at, extra = d, false
			while at and at ~= GB.Bank do
				if at:GetAttribute("OpenSide") == true or at:GetAttribute("V10Plinth") == true or at:GetAttribute("HaloShell") == true then extra = true break end -- (HALO ROBBERY 2026-11-25: + HaloShell) -- (v10: the plinth is checked in the site part)
				at = at.Parent
			end
			if not extra then X[#X + 1] = d end
		end
		local nameBad, firstName = 0, ""
		local nParts, worstP, worstPAt, worstR, sizeBad, flagBad, firstFlag, tinted = 0, 0, "-", 0, 0, 0, "", 0
		local nModels, pivotP, pivotR, modelBad, firstModel = 0, 0, 0, 0, ""
		local nAtt, attP, attR, nLights, lightBad, wordBad, words = 0, 0, 0, 0, 0, 0, {}
		local doorNotes = {}
		-- (the coordinator, 2026-11-22: a place that was saved and reopened hands Downtown's children back in another
		-- order than a fresh build, so both lists are sorted by what an instance IS (its path of names, class, and where
		-- its attachment, nearest part or own pivot stands IN ITS BANK'S FRAME, to 0.05) before the pair-by-pair compare)
		do
			-- pairs by name path + class; among instances that share one (a prop's many "Part"s, the ceiling's lamps) each of
			-- Downtown's takes the nearest unpaired one of the bank's, both measured in their own bank's frame
			local function rootOf(list: { Instance }): Instance
				local root = list[1] and list[1].Parent
				for _, inst in list do
					if root and not inst:IsDescendantOf(root) then root = inst.Parent end
				end
				return root :: Instance
			end
			local function nameOf(inst: Instance, root: Instance): string
				local names, n = {}, inst
				while n and n ~= root do
					table.insert(names, 1, n.Name)
					n = n.Parent
				end
				return table.concat(names, "/") .. "|" .. inst.ClassName
			end
			local function spotOf(inst: Instance, frame: CFrame): Vector3
				local att = if inst:IsA("Attachment") then inst else inst:FindFirstAncestorWhichIsA("Attachment")
				local part = if inst:IsA("BasePart") then inst else inst:FindFirstAncestorWhichIsA("BasePart")
				local p = if att then (att :: Attachment).WorldPosition elseif part then (part :: BasePart).Position
					elseif inst:IsA("Model") then (inst :: Model):GetPivot().Position else frame.Position
				return frame:PointToObjectSpace(p)
			end
			local function groups(list: { Instance }, frame: CFrame)
				local root, g, order = rootOf(list), {}, {}
				for _, inst in list do
					local k = nameOf(inst, root)
					if not g[k] then g[k] = {}; order[#order + 1] = k end
					table.insert(g[k], { inst, spotOf(inst, frame) })
				end
				return g, order
			end
			local gA, orderA = groups(A, FD)
			local gX = groups(X, O)
			local A2, X2, restA, restX = {}, {}, {}, {}
			table.sort(orderA)
			for _, k in orderA do
				local la, lx = gA[k], gX[k] or {}
				local used = {}
				for _, ea in la do
					local best, bestD = nil, math.huge
					for j, ex in lx do
						if not used[j] then
							local d = (ea[2] - ex[2]).Magnitude
							if d < bestD then best, bestD = j, d end
						end
					end
					if best then
						used[best] = true
						A2[#A2 + 1], X2[#X2 + 1] = ea[1], lx[best][1]
					else
						restA[#restA + 1] = ea[1]
					end
				end
				for j, ex in lx do
					if not used[j] then restX[#restX + 1] = ex[1] end
				end
				gX[k] = nil
			end
			for _, lx in gX do
				for _, ex in lx do restX[#restX + 1] = ex[1] end
			end
			for i = 1, math.max(#restA, #restX) do -- (what has no partner: paired off at the end, where it shows as a name difference)
				if restA[i] and restX[i] then A2[#A2 + 1], X2[#X2 + 1] = restA[i], restX[i] end
			end
			if #restA ~= #restX then nameBad += math.abs(#restA - #restX) end
			A, X = A2, X2
		end
		for i = 1, math.min(#A, #X) do
			local a, b = A[i], X[i]
			if a.ClassName ~= b.ClassName or a.Name ~= b.Name then
				nameBad += 1
				firstName = firstName ~= "" and firstName or string.format("#%d %s %s / %s %s", i, a.ClassName, a.Name, b.ClassName, b.Name)
			elseif a:IsA("BasePart") then
				nParts += 1
				local p, r = apart(FD:ToObjectSpace(a.CFrame), O:ToObjectSpace(b.CFrame))
				if p > worstP then worstP, worstPAt = p, b.Name end
				worstR = math.max(worstR, r)
				if (a.Size - b.Size).Magnitude > 1e-4 then sizeBad += 1 end
				if a.Anchored ~= b.Anchored or a.CanCollide ~= b.CanCollide or a.CanQuery ~= b.CanQuery or a.CanTouch ~= b.CanTouch or a.CastShadow ~= b.CastShadow
					or a.Transparency ~= b.Transparency or a.Material ~= b.Material or a.Reflectance ~= b.Reflectance then
					flagBad += 1
					firstFlag = firstFlag ~= "" and firstFlag or b:GetFullName()
				end
				if a.Color ~= b.Color then tinted += 1 end
			elseif a:IsA("Model") then
				nModels += 1
				local p, r = apart(FD:ToObjectSpace(a:GetPivot()), O:ToObjectSpace(b:GetPivot()))
				pivotP, pivotR = math.max(pivotP, p), math.max(pivotR, r)
				if tagsOf(a) ~= tagsOf(b) or a:GetAttribute("DoorKind") ~= b:GetAttribute("DoorKind") or a.ModelStreamingMode ~= b.ModelStreamingMode then
					modelBad += 1
					firstModel = firstModel ~= "" and firstModel or b:GetFullName()
				end
				if a.Parent and a.Parent.Name == "Doors" then
					local l = O:ToObjectSpace(b:GetPivot())
					doorNotes[#doorNotes + 1] = string.format("%s hinge at u %.3f y %.3f d %.3f, %.5f studs / %.7f from Downtown's", b.Name, l.Position.X, l.Position.Y, -l.Position.Z, p, r)
				end
			elseif a:IsA("Attachment") then
				nAtt += 1
				local p, r = apart(FD:ToObjectSpace(a.WorldCFrame), O:ToObjectSpace(b.WorldCFrame))
				attP, attR = math.max(attP, p), math.max(attR, r)
			elseif a:IsA("Light") then
				nLights += 1
				if a.Range ~= b.Range or a.Brightness ~= b.Brightness or a.Shadows ~= b.Shadows or a.Color ~= b.Color or a.Enabled ~= b.Enabled
					or (a:IsA("SpotLight") and (a.Angle ~= b.Angle or a.Face ~= b.Face)) then lightBad += 1 end
			elseif a:IsA("TextLabel") then
				words[#words + 1] = string.format("\"%s\" in %s (Downtown's \"%s\" in %s)", b.Text, b.Font.Name, a.Text, a.Font.Name)
				if a.Text ~= b.Text or b.Text ~= "BANK" then wordBad += 1 end
			end
		end
		ok(#A == #X and nameBad == 0, string.format("6: not Downtown's tree: %d instances against Downtown's %d; %d differ in name or class (the first: %s)", #X, #A, nameBad, firstName))
		ok(worstP <= 1e-3, string.format("6: a part is %.5f studs from where Downtown's is in its frame (%s)", worstP, worstPAt))
		ok(worstR <= 1e-3, string.format("6: a part is turned %.6f (a rotation entry) from Downtown's in its frame", worstR))
		ok(sizeBad == 0, "6: " .. sizeBad .. " parts are not the size of Downtown's")
		ok(flagBad == 0, "6: " .. flagBad .. " parts differ from Downtown's in Anchored / CanCollide / CanQuery / CanTouch / CastShadow / Transparency / Material / Reflectance (the first: " .. firstFlag .. ")")
		ok(pivotP <= 1e-3 and pivotR <= 1e-3 and modelBad == 0 and #doorNotes == 3, string.format("6: Model pivots %.5f studs / %.6f from Downtown's in its frame; %d Models differ in tags, DoorKind or streaming mode (the first: %s); %d doors", pivotP, pivotR, modelBad, firstModel, #doorNotes))
		ok(attP <= 1e-3 and attR <= 1e-3 and lightBad == 0 and nLights == lights, string.format("6: the lamps: %.5f studs / %.6f from Downtown's in its frame, %d lights differ in their numbers, %d compared of %d", attP, attR, lightBad, nLights, lights))
		ok(wordBad == 0 and #words == 1, "6: the sign: " .. table.concat(words, "; "))
		local oP, oR = apart(O, GB.Bank.Heist:GetPivot())
		ok(oP <= 1e-3 and oR <= 1e-3 and GB.Bank.Heist.PrimaryPart == originPart and O.YVector.Y > 0.9999, string.format("6: the Heist model: its pivot is %.5f studs / %.6f off its Origin part, or Origin is not its PrimaryPart, or the frame is not upright", oP, oR))
		notes[#notes + 1] = string.format("6. AGAINST DOWNTOWN'S, each in its own frame: %d instances against %d; %d parts: worst %.5f studs (%s), %.7f of a rotation entry; %d Model pivots: worst %.5f studs, %.7f; %d lamp attachments: worst %.5f studs; %d lights; %d parts in another colour than Downtown's; the sign: %s",
			#X, #A, nParts, worstP, worstPAt, worstR, nModels, pivotP, pivotR, nAtt, attP, nLights, tinted, table.concat(words, "; "))
		for _, s in doorNotes do notes[#notes + 1] = "  " .. s end
	end
	-- v8c: THE OPEN SIDE (see the header): the extra cornice pieces, exactly
	do
		local wantOpen = GB:GetAttribute("OpenSide") == true
		local Kit = GB.Bank:FindFirstChild("Kit")
		local extraModels, extraParts, stray = {}, {}, 0
		for _, d in GB.Bank:GetDescendants() do
			if d:GetAttribute("OpenSide") == true then
				if d:IsA("Model") and d.Parent == Kit then extraModels[#extraModels + 1] = d else stray += 1 end
			end
		end
		for _, m in extraModels do
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then extraParts[#extraParts + 1] = d end
			end
		end
		-- the west straight's cornice: the kit's parts over the body's top (y 45) on the -u side between the two corner
		-- pieces (d 17 .. 69.5), the extra ones left out
		local isExtra = {}
		for _, p in extraParts do isExtra[p] = true end
		local west = {}
		for _, d in (if Kit then Kit:GetDescendants() else {}) do
			if d:IsA("BasePart") and not isExtra[d] then
				local l = O:PointToObjectSpace(d.Position)
				if d.Position.Y - LIFT > 45 and l.X < -20 and -l.Z >= 17 and -l.Z <= 69.5 then west[#west + 1] = d end
			end
		end
		ok(stray == 0 and #extraModels == (if wantOpen then 4 else 0) and #extraParts == (if wantOpen then #west else 0) and (not wantOpen or #west >= 4),
			string.format("6: the open side: %d extra kit pieces with %d parts, %d other things marked OpenSide (the bank's folder says OpenSide %s: want %s pieces and %s parts, the west straight's cornice has %d)",
				#extraModels, #extraParts, stray, tostring(wantOpen), if wantOpen then "4" else "no", if wantOpen then tostring(#west) else "no", #west))
		-- each extra part = a part of the west straight's cornice turned half round about the upright line through
		-- (u 0, the middle of that piece's stretch of d): the same piece in the same stretch, on the other side
		local SPANS = { { 17, 24.5 }, { 24.5, 32 }, { 32, 62 }, { 62, 69.5 } }
		local unmatched, firstBad, worst = 0, "", 0
		local eu0, eu1, ed0, ed1, ey0, ey1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
		for _, e in extraParts do
			local le = O:ToObjectSpace(e.CFrame)
			eu0, eu1, ed0, ed1 = math.min(eu0, le.Position.X), math.max(eu1, le.Position.X), math.min(ed0, -le.Position.Z), math.max(ed1, -le.Position.Z)
			ey0, ey1 = math.min(ey0, e.Position.Y - LIFT), math.max(ey1, e.Position.Y - LIFT)
			local best = math.huge
			for _, w in west do
				local lw = O:ToObjectSpace(w.CFrame)
				local dw = -lw.Position.Z
				for _, span in SPANS do
					if dw >= span[1] and dw <= span[2] then
						local mid = (span[1] + span[2]) / 2
						local want = CFrame.new(0, 0, -mid) * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, mid) * lw
						local r = table.pack(want:ToObjectSpace(le):GetComponents())
						local off = math.sqrt(r[1] * r[1] + r[2] * r[2] + r[3] * r[3])
						local rot = 0
						for i, v in { 1, 0, 0, 0, 1, 0, 0, 0, 1 } do rot = math.max(rot, math.abs(r[3 + i] - v)) end
						local same = (e.Size - w.Size).Magnitude < 1e-3 and e.ClassName == w.ClassName and e.Material == w.Material and e.Transparency == w.Transparency
							and e.Anchored == w.Anchored and e.CanCollide == w.CanCollide and e.CanQuery == w.CanQuery and e.CanTouch == w.CanTouch and e.CastShadow == w.CastShadow
						if same and rot <= 1e-3 then best = math.min(best, off) end
					end
				end
			end
			if best > 0.01 then
				unmatched += 1
				firstBad = firstBad ~= "" and firstBad or string.format("%s at u %.2f d %.2f (%.3f from the nearest turned-round west part)", e.Name, le.Position.X, -le.Position.Z, best)
			else
				worst = math.max(worst, best)
			end
		end
		ok(unmatched == 0, string.format("6: the open side: %d of %d extra parts are not the west straight's cornice turned round onto the +u straight (the first: %s)", unmatched, #extraParts, firstBad))
		notes[#notes + 1] = if #extraParts > 0
			then string.format("  THE OPEN SIDE (the folder says OpenSide %s): %d extra kit pieces, %d parts, at u %.2f .. %.2f, d %.2f .. %.2f, y %.2f .. %.2f (centres); each a west-straight cornice part turned half round, worst %.5f studs; left out of the comparison with Downtown's, which ran on all the others",
				tostring(wantOpen), #extraModels, #extraParts, eu0, eu1, ed0, ed1, ey0, ey1, worst)
			else string.format("  THE OPEN SIDE (the folder says OpenSide %s): no extra kit pieces; the west straight's cornice has %d parts", tostring(wantOpen), #west)
	end
	if GB:GetAttribute("Shell") == "halo" then -- (HALO ROBBERY 2026-11-25) THE HALO SHELL on its own
		local hp, neon, lt = 0, 0, 0
		for _, d in GB.Bank:GetDescendants() do
			if d:IsA("BasePart") then
				if d:GetAttribute("HaloShell") == true then hp += 1 end
				if d.Material == Enum.Material.Neon then neon += 1 end
			elseif d:IsA("Light") then lt += 1 end
		end
		ok(hp >= 36 and neon == 0 and lt == 0, string.format("S4b: the halo shell: %d parts marked HaloShell (36; more only if the ring fell back to boxes), %d Neon parts in the bank, %d lights (want 0, 0)", hp, neon, lt))
		notes[#notes + 1] = string.format("  S4b THE HALO SHELL: %d parts marked HaloShell; Neon %d; lights %d", hp, neon, lt)
	end
	-- its row in Shared/BankHeist (disk): the path to its frame part, its mark = its front door
	local okB, BH = pcall(function()
		return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/src/Shared/BankHeist.lua?t=" .. os.clock(), true), "=BankHeist(disk)")()
	end)
	local row = if okB and type(BH) == "table" and type(BH.place) == "function" then BH.place(BANK) else nil
	local wantPath = table.concat({ "Map", "Banks", BANK, "Bank", "Heist", "Origin" }, ".")
	local door = O * Vector3.new(0, 0, -10)
	local found = if row and not whole then BH.origin(row) else nil
	ok(row ~= nil and row.kind == "bank" and row.clerk == true and table.concat(row.path, ".") == wantPath and typeof(row.mark) == "Vector3" and (row.mark - door).Magnitude < 0.01
		and (whole ~= nil or (found ~= nil and found == O)),
		string.format("6: Shared/BankHeist (disk) has no good row for %s: %s", BANK, if row then string.format("kind %s, clerk %s, path %s (want %s), mark %s (want %s, its front door), its frame part found %s",
			tostring(row.kind), tostring(row.clerk), table.concat(row.path, "."), wantPath, tostring(row.mark), tostring(door), tostring(found ~= nil)) else "no row (" .. tostring(BH):sub(1, 80) .. ")"))
	if row then
		notes[#notes + 1] = string.format("  BankHeist row %s: \"%s\", quest %s, attribute %s, path %s, mark (%.1f, %.1f, %.1f) = the front door (%.2f off)%s",
			row.id, tostring(row.name), tostring(row.mission), tostring(row.readyAttr), table.concat(row.path, "."), row.mark.X, row.mark.Y, row.mark.Z, (row.mark - door).Magnitude,
			if whole then "; a preview: its frame part is not in the place to be found" else "; its frame part is found by the row's path")
	end
	-- THE SITE. The world's own rays (the bank itself and what is ignored left out).
	local site = RaycastParams.new()
	site.FilterType = Enum.RaycastFilterType.Exclude
	do
		local leftOut = { GB }
		for _, inst in exclude do leftOut[#leftOut + 1] = inst end
		site.FilterDescendantsInstances = leftOut
	end
	local edge, edgeNotes = 0, {}
	for _, u in { -18, 0, 18 } do
		local out = workspace:Raycast(P(u, 3, -0.05), V(0, -6, 0), site)
		local inn = workspace:Raycast(P(u, 3, 0.05), V(0, -6, 0), site)
		if out and out.Instance.Name == "Sidewalk" and math.abs(out.Position.Y - LIFT - 0.8) <= 0.03 and not (inn and inn.Instance.Name == "Sidewalk") then edge += 1 end
		edgeNotes[#edgeNotes + 1] = string.format("u %d: %s | %s", u, if out then string.format("%s y %.2f", out.Instance.Name, out.Position.Y) else "nothing", if inn then string.format("%s y %.2f", inn.Instance.Name, inn.Position.Y) else "nothing")
	end
	ok(edge == 3, "6: the frame is not on the sidewalk's inner edge (0.05 outside | 0.05 inside): " .. table.concat(edgeNotes, "; "))
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }
	local gLo, gHi, gN, gBad = math.huge, -math.huge, 0, 0
	-- (v10) the bank's own ground band, if its folder carries one (the builder's B.banks `ground`: Summit City's snow)
	local gLow, gHigh = GB:GetAttribute("GroundLow") or -0.15, GB:GetAttribute("GroundHigh") or 0.05
	for u = -22, 22, 11 do
		for d = 1, 77, 9.5 do
			local r = workspace:Raycast(P(u, 60, d), V(0, -120, 0), ground)
			local y = if r then r.Position.Y - LIFT else -math.huge
			gN += 1
			gLo, gHi = math.min(gLo, y), math.max(gHi, y)
			if y < gLow or y > gHigh then gBad += 1 end
		end
	end
	ok(gBad == 0, string.format("6: the terrain under the bank is outside y %.2f .. %.2f at %d of %d points (%.2f .. %.2f)", gLow, gHigh, gBad, gN, gLo, gHi))
	-- nothing of the bank on the sidewalk (d < 0.19) but its frame part, which touches nothing; its lowest solid parts 0.2 down
	local front, frontAt, lowest, low = math.huge, "-", math.huge, 0
	local plinthTop, plinthFoot = nil, nil -- (v10)
	for _, d in GB.Bank:GetDescendants() do
		if d:IsA("BasePart") and d ~= originPart then
			local cf, s = d.CFrame, d.Size
			local c = O:PointToObjectSpace(cf.Position)
			local alongD = math.abs(cf.XVector:Dot(O.ZVector)) * s.X / 2 + math.abs(cf.YVector:Dot(O.ZVector)) * s.Y / 2 + math.abs(cf.ZVector:Dot(O.ZVector)) * s.Z / 2
			if -c.Z - alongD < front then front, frontAt = -c.Z - alongD, d.Name end
			if d.CanCollide and d:GetAttribute("V10Plinth") then
				-- (v10) the plinth: its top at the datum's 0, its foot 0.15+ under the terrain
				local half = math.abs(cf.XVector.Y) * s.X / 2 + math.abs(cf.YVector.Y) * s.Y / 2 + math.abs(cf.ZVector.Y) * s.Z / 2
				plinthTop, plinthFoot = cf.Position.Y - LIFT + half, cf.Position.Y - LIFT - half
			elseif d.CanCollide then
				local y = cf.Position.Y - LIFT - (math.abs(cf.XVector.Y) * s.X / 2 + math.abs(cf.YVector.Y) * s.Y / 2 + math.abs(cf.ZVector.Y) * s.Z / 2)
				lowest = math.min(lowest, y)
				if y < gLo - 0.15 then low += 1 end
			end
		end
	end
	ok(front >= 0.19 and originPart ~= nil and not originPart.CanCollide and not originPart.CanQuery and not originPart.CanTouch, string.format("6: a part of the bank reaches d %.2f, onto the sidewalk (%s)", front, frontAt))
	if GB:GetAttribute("Plinth") == true then
		-- (v10) on a plinth: every other solid part 0.2 into it (its top the datum's 0), the plinth's foot 0.15+ under the terrain
		ok(math.abs(lowest + 0.2) <= 0.01 and plinthTop ~= nil and math.abs(plinthTop) <= 0.01 and plinthFoot <= gLo - 0.15, string.format("6: on its plinth: the lowest solid parts at y %.2f (want -0.2), the plinth y %s .. %s (want its top 0 and its foot 0.15+ under the terrain's lowest %.2f)", lowest, tostring(plinthFoot), tostring(plinthTop), gLo))
	else
		ok(math.abs(lowest + 0.2) <= 0.01 and low >= 15, string.format("6: the bank's lowest solid parts are at y %.2f (want -0.2: 0.2 into the ground), %d of them 0.15+ under the terrain (want the steps, floors and walls: 15+)", lowest, low))
	end
	notes[#notes + 1] = string.format("  THE SITE: sidewalk edge (0.05 outside | 0.05 inside the frame's line) %s; terrain under the bank y %.3f .. %.3f at %d points; the bank's front-most part at d %.2f (%s); its lowest solid parts at y %.2f, %d of them 0.15+ under the terrain",
		table.concat(edgeNotes, "; "), gLo, gHi, gN, front, frontAt, lowest, low)
	notes[#notes + 1] = string.format("  section 6: %d checks", n - n5)
end
if whole then
	notes[#notes + 1] = string.format("PREVIEW: %d of the checks' rays met a preview part first, %d of them a part that is not a block (taken as its box)", pvRays, pvOdd)
end
local shadow = 0
for _, d in GB:GetDescendants() do if d:IsA("BasePart") and d.CastShadow then shadow += 1 end end
local head = if BANK == "downtown" and not whole then "" else string.format("BANK %s (%s), frame (%.3f, %.3f, %.3f), front faces (%g, %g, %g)\n", BANK, if whole then "the builder's preview, parented nowhere" else GB:GetFullName(),
	O.Position.X, O.Position.Y, O.Position.Z, O.ZVector.X, O.ZVector.Y, O.ZVector.Z)
return head .. string.format("parts %d (casting shadows %d), lights %d, instances %d\n%s\nchecks %d, fails %d\n%s", parts, shadow, lights, #GB:GetDescendants(), table.concat(notes, "\n"), n, #fails, table.concat(fails, "\n"))
