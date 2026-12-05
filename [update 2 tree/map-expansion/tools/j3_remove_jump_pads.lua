-- tools/j3_remove_jump_pads.lua (J3 2026-11-28, reports/J3.md): THE TEN JUMP PADS OUT OF THE WORLD, AND CAR GOLF'S START
-- PAD AND SCORE BOARD. The user: "also remove the jumps from map both in world and the actual map itself. The 3 lined icon
-- and the actual core loop itself is boring"; then "for golf instead of making it this official thing, and remove the
-- arrow platform too, just keep it balls and players can hit it into the hole".
--   _G.J3_MODE = "dry" | "apply" | "undo" | "check"        (execute_luau: loadstring(source)(); edit mode)
-- What it works on is what 77_activities.lua built (its "apply" and "patch"; tools/g2_data/parts.json as it was, kept in
-- pre/J3/tools/g2_data/parts.json):
--   * a pad = the folder Map.MXLand.Activities.<id> (attributes Activity = <id>, Kind = "pad") with everything in it: the
--     LAUNCH plate, rim, arrows, the invisible LaunchZone (tag RaceLaunch), the arc (a Beam on an ArcAnchor), the landing
--     (deck / target / raft, marks, kerbs, the far paving), RING TOSS's hoop (TossRing: its HoopZone tag RaceHoop), the
--     board (tag ActivityBoard) on two posts, one lamp (3 parts, a SpotLight, tag NightLight on both), the START pad (slab,
--     ring, disc, the START mark); and Map.MXBuildings.Activities.<id> if one stands (the design gives a pad none).
--   * CAR GOLF (Map.MXLand.Activities.GOLF_UPLAND): its START pad (the folder Start: StartRing, StartPad, StartMark; the
--     slab StartBase in Paving, attribute G2b) and its score board (the folder Signs: Board (tag ActivityBoard) + 2 Posts).
--     The course, the holes, the tees, the fences, the lamps and the clubhouse stay.
-- MODES
--   dry    per pad: where it is, its parts / lights / tags against what the builder made, its records in
--          ServerStorage.MXRemoved.Activities_<id> (kept ground, grove trees moved out: left as they are); the golf pieces
--   apply  REFUSES unless all ten pads are found (in the map, or already in the store) and every golf piece is; then MOVES
--          each pad's folder(s) into ServerStorage.MXRemoved.JumpPads.<id> and the golf pieces into
--          ServerStorage.MXRemoved.GolfStart (nothing destroyed; each keeps its old parent's full name and its name in the
--          attributes J3Parent / J3Name), and takes every CollectionService tag off everything moved (RaceLaunch,
--          RaceHoop, ActivityBoard, NightLight ...: kept in the attribute J3Tags, so nothing acts from ServerStorage);
--          records a fingerprint of LABS_CANNON and the five updrafts (parts / lights / tags) for "check". Waypoints.
--   undo   everything of the store back where it stood (same parent, same name), its tags back; refuses (moving nothing)
--          if any old parent is gone. Waypoints.
--   check  read only: nothing of the ten in Workspace (no folder, no part with their Activity attribute, no tagged zone,
--          no part of the builder's (attribute MX "activities") within 140 studs of a pad's START pad, plate or landing),
--          the store holds the ten and the golf pieces, golf has no START pad and no board, LABS_CANNON and the five
--          updrafts as the fingerprint says, the maps: the stored copies (ServerStorage.MT2Assets.MapOriginals) and the
--          map scripts hold none of the ten names or ids.
-- Nothing of a place is ever destroyed (only this tool's own empty holder folders, on "undo"). No emoji. Nothing about the
-- terrain: the ground 77 lowered over a landing deck and the grove trees it
-- moved out stay as they are (their records stay in MXRemoved.Activities_<id>; 77's undo of a pad is no longer possible:
-- the pad is out of its design).
local CS = game:GetService("CollectionService")
local CHS = game:GetService("ChangeHistoryService")
local SS = game:GetService("ServerStorage")
local MODE = _G.J3_MODE or "dry"
local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

-- what the builder made for each (tools/g2_data/parts.json before J3: parts = part records + ring parts + 3 a lamp + 1 an
-- arc anchor; lights = 1 a lamp) and where (the START pad, the plate, the landing's middle: Shared/Activities before J3)
local TEN = {
	{ id = "PAD_ROADJUMP", name = "ROAD JUMP", parts = 48, lights = 1, at = { Vector3.new(-3179.11, 0.64, -3583.99), Vector3.new(-3053.958, 4.104, -3485.954), Vector3.new(-2940.093, 5.604, -3363.332) } },
	{ id = "PAD_MESA", name = "MESA HOP", parts = 47, lights = 1, at = { Vector3.new(2840.12, 4.48, -4072.45), Vector3.new(2848.055, 7.941, -4113.569), Vector3.new(2785.749, 31.441, -4264.857) } },
	{ id = "PAD_FARMDARTS", name = "FARM DARTS", parts = 42, lights = 1, at = { Vector3.new(5560.62, 0.46, -1270.09), Vector3.new(5526.674, 3.916, -1268.674), Vector3.new(5438.449, 5.416, -1180.449) } },
	{ id = "PAD_SEADARTS", name = "SEA DARTS", parts = 45, lights = 1, at = { Vector3.new(13302.62, 0.42, -6744.37), Vector3.new(13354.778, 3.88, -6802.968), Vector3.new(13405.57, 3.58, -6913.785) } },
	{ id = "PAD_RINGTOSS", name = "RING TOSS", parts = 64, lights = 1, at = { Vector3.new(-16619.21, 0.49, 232.63), Vector3.new(-16587.927, 3.951, 204.788), Vector3.new(-16437.997, 17.451, 182.747) } },
	{ id = "PAD_SALTHOP", name = "SALT HOP", parts = 47, lights = 1, at = { Vector3.new(-11120.48, 0.47, 1487.03), Vector3.new(-11105.366, 3.926, 1447.969), Vector3.new(-10988.781, 19.426, 1364.684) } },
	{ id = "PAD_FROSTDARTS", name = "FROST DARTS", parts = 39, lights = 1, at = { Vector3.new(22426.57, 0.67, 826.36), Vector3.new(22450.792, 4.132, 802.542), Vector3.new(22575.491, 5.632, 798.388) } },
	{ id = "PAD_RIDGEHOP", name = "RIDGE HOP", parts = 44, lights = 1, at = { Vector3.new(21933.2, 1.5, -1986.11), Vector3.new(21937.939, 4.96, -2027.724), Vector3.new(22041.246, 26.46, -2151.686) } },
	{ id = "PAD_DUNEHOP", name = "DUNE HOP", parts = 44, lights = 1, at = { Vector3.new(11524.01, 0.42, 5249.76), Vector3.new(11532.928, 3.88, 5290.686), Vector3.new(11633.778, 17.38, 5389.445) } },
	{ id = "PAD_LAGOON", name = "LAGOON DARTS", parts = 45, lights = 1, at = { Vector3.new(1596.04, 0.42, 6028.8), Vector3.new(1478.896, 3.88, 6108.847), Vector3.new(1368.43, 3.58, 6160.397) } },
}
local KEEP = { "LABS_CANNON", "UP_DUSTDEVIL", "UP_WINDFALL", "UP_GULLLIFT", "UP_SNOWSPOUT", "UP_WATERSPOUT" }
local GOLF = "GOLF_UPLAND"
local PADS_STORE, GOLF_STORE = "JumpPads", "GolfStart"
local NEAR = 140 -- studs round a pad's START pad, plate and landing where no builder part of ours may stand after "apply"

local function child(inst: Instance?, name: string): Instance?
	return if inst then inst:FindFirstChild(name) else nil
end
local function actRoot(rootName: string): Instance?
	return child(child(map, rootName), "Activities")
end
local function removedRoot(make: boolean): Instance?
	local r = SS:FindFirstChild("MXRemoved")
	if not r and make then
		r = Instance.new("Folder")
		r.Name = "MXRemoved"
		r.Parent = SS
	end
	return r
end
local function store(name: string, make: boolean): Instance?
	local r = removedRoot(make)
	local s = child(r, name)
	if not s and make and r then
		s = Instance.new("Folder")
		s.Name = name
		s.Parent = r
	end
	return s
end

local function count(inst: Instance): (number, number, number)
	local parts, lights, tags = 0, 0, #CS:GetTags(inst)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
		tags += #CS:GetTags(d)
	end
	if inst:IsA("BasePart") then
		parts += 1
	end
	return parts, lights, tags
end
local function tagList(inst: Instance): { string }
	local seen = {}
	for _, d in { inst, table.unpack(inst:GetDescendants()) } do
		for _, t in CS:GetTags(d) do
			seen[t] = (seen[t] or 0) + 1
		end
	end
	local out = {}
	for t, n in seen do
		table.insert(out, ("%s x%d"):format(t, n))
	end
	table.sort(out)
	return out
end

-- the tags off (kept in J3Tags) / back on
local function untagAll(inst: Instance): number
	local n = 0
	for _, d in { inst, table.unpack(inst:GetDescendants()) } do
		local tags = CS:GetTags(d)
		if #tags > 0 then
			d:SetAttribute("J3Tags", table.concat(tags, ","))
			for _, t in tags do
				CS:RemoveTag(d, t)
				n += 1
			end
		end
	end
	return n
end
local function retagAll(inst: Instance): number
	local n = 0
	for _, d in { inst, table.unpack(inst:GetDescendants()) } do
		local s = d:GetAttribute("J3Tags")
		if type(s) == "string" then
			for _, t in string.split(s, ",") do
				if t ~= "" then
					CS:AddTag(d, t)
					n += 1
				end
			end
			d:SetAttribute("J3Tags", nil)
		end
	end
	return n
end

local function resolve(path: string): Instance?
	local node: Instance? = game
	for i, seg in string.split(path, ".") do
		if i == 1 and seg == game.Name then
			continue
		end
		node = node and node:FindFirstChild(seg)
	end
	return node
end

-- a pad's folders in the map, and what the store holds of it
local function padInMap(id: string): { Instance }
	local out = {}
	for _, rootName in { "MXLand", "MXBuildings" } do
		local f = child(actRoot(rootName), id)
		if f then
			table.insert(out, f)
		end
	end
	return out
end
local function padInStore(id: string): Instance?
	return child(store(PADS_STORE, false), id)
end

-- CAR GOLF's pieces: { inst, what } found in its folder
local function golfPieces(): ({ any }, string?)
	local g = child(actRoot("MXLand"), GOLF)
	if not g then
		return {}, "Map.MXLand.Activities." .. GOLF .. " not found"
	end
	local out = {}
	local start = g:FindFirstChild("Start")
	if start then
		local pad = start:FindFirstChild("StartPad")
		if pad and pad:GetAttribute("Activity") == GOLF then
			table.insert(out, { inst = start, what = "the START pad's ring, disc and mark (folder Start)" })
		end
	end
	local paving = g:FindFirstChild("Paving")
	for _, c in (if paving then paving:GetChildren() else {}) do
		if c:IsA("BasePart") and c.Name == "StartBase" and c:GetAttribute("G2b") == true then
			table.insert(out, { inst = c, what = "the START pad's slab (Paving.StartBase)" })
		end
	end
	local signs = g:FindFirstChild("Signs")
	if signs then
		local board = signs:FindFirstChild("Board")
		if board and board:GetAttribute("ActivityBoard") == GOLF then
			table.insert(out, { inst = signs, what = "the score board and its posts (folder Signs)" })
		end
	end
	return out, nil
end

local function fingerprint(id: string): string
	local f = child(actRoot("MXLand"), id)
	if not f then
		return "missing"
	end
	local p, l, t = count(f)
	local b = child(actRoot("MXBuildings"), id)
	local bp = if b then (count(b)) else 0
	return ("%d/%d/%d/%d"):format(p, l, t, bp)
end

-- the place (Map.MXLand.Activities.<id>) an instance stands in, by its folder's name
local function placeOf(inst: Instance): string?
	local a = actRoot("MXLand")
	local x: Instance? = inst
	while x and x.Parent ~= a do
		x = x.Parent
	end
	return if x then x.Name else nil
end

local function moveTo(inst: Instance, holder: Instance): number
	inst:SetAttribute("J3Parent", (inst.Parent :: Instance):GetFullName())
	inst:SetAttribute("J3Name", inst.Name)
	local n = untagAll(inst)
	inst.Parent = holder
	return n
end

---------------------------------------------------------------------------------------------------------------------
if MODE == "dry" or MODE == "apply" then
	local lines = {}
	local missing, inStoreAlready, toMove = {}, 0, {}
	for _, P in TEN do
		local found = padInMap(P.id)
		local held = padInStore(P.id)
		local rec = child(removedRoot(false), "Activities_" .. P.id)
		local recN, recT = 0, 0
		for _, c in (if rec then rec:GetChildren() else {}) do
			recN += 1
			if c:IsA("TerrainRegion") then
				recT += 1
			end
		end
		if #found == 0 then
			if held then
				inStoreAlready += 1
				table.insert(lines, ("  %-15s %-13s already in ServerStorage.MXRemoved.%s (moved before)"):format(P.id, P.name, PADS_STORE))
			else
				table.insert(missing, P.id)
				table.insert(lines, ("  %-15s %-13s NOT FOUND (not in the map, not in the store)"):format(P.id, P.name))
			end
			continue
		end
		local parts, lights, tags = 0, 0, 0
		local okKind = true
		for _, f in found do
			local p, l, t = count(f)
			parts += p
			lights += l
			tags += t
			if f.Parent and f.Parent.Parent and f.Parent.Parent.Name == "MXLand" and (f:GetAttribute("Activity") ~= P.id or f:GetAttribute("Kind") ~= "pad") then
				okKind = false
			end
		end
		if not okKind then
			table.insert(missing, P.id .. " (its folder is not the builder's: attributes Activity / Kind)")
		end
		table.insert(toMove, { P = P, found = found })
		table.insert(lines, ("  %-15s %-13s %d folder(s): %d parts (the builder made %d%s), %d lights (%d), tags %s; records Activities_%s: %d (%d ground boxes) left as they are; at %.0f, %.0f"):format(
			P.id, P.name, #found, parts, P.parts, if parts == P.parts then "" else ": DIFFERS", lights, P.lights, table.concat(tagList(found[1]), ", "),
			P.id, recN, recT, P.at[1].X, P.at[1].Z))
	end
	local golf, gwhy = golfPieces()
	local gheld = store(GOLF_STORE, false)
	local gHeldN = if gheld then #gheld:GetChildren() else 0
	if gwhy then
		table.insert(missing, gwhy)
	end
	if #golf < 3 and gHeldN == 0 then
		table.insert(missing, ("%s: %d of its 3 pieces found (Start, StartBase, Signs)"):format(GOLF, #golf))
	end
	for _, g in golf do
		local p, l, t = count(g.inst)
		table.insert(lines, ("  %-15s %s: %d parts, %d lights, %d tags"):format(GOLF, g.what, p, l, t))
	end
	if gHeldN > 0 then
		table.insert(lines, ("  %-15s %d piece(s) already in ServerStorage.MXRemoved.%s"):format(GOLF, gHeldN, GOLF_STORE))
	end
	local head = ("%s: %d of the ten pads in the map, %d already in the store; CAR GOLF %d piece(s) in its folder, %d in the store"):format(
		MODE, #toMove, inStoreAlready, #golf, gHeldN)
	if #missing > 0 then
		table.insert(lines, 1, head)
		table.insert(lines, "REFUSED" .. (if MODE == "dry" then " (an apply would refuse)" else "") .. ": " .. table.concat(missing, "; "))
		return table.concat(lines, "\n")
	end
	if MODE == "dry" then
		table.insert(lines, 1, head .. " | nothing written")
		for _, id in KEEP do
			table.insert(lines, ("  keep %-15s parts/lights/tags/building parts %s"):format(id, fingerprint(id)))
		end
		return table.concat(lines, "\n")
	end
	-- APPLY
	CHS:SetWaypoint("Before J3 jump pads + golf start out")
	local padsHolder = store(PADS_STORE, true) :: Instance
	for _, id in KEEP do
		if padsHolder:GetAttribute("Keep_" .. id) == nil then
			padsHolder:SetAttribute("Keep_" .. id, fingerprint(id))
		end
	end
	local moved, untagged = 0, 0
	for _, m in toMove do
		local holder = padsHolder:FindFirstChild(m.P.id)
		if not holder then
			holder = Instance.new("Folder")
			holder.Name = m.P.id
			holder:SetAttribute("Name", m.P.name)
			holder.Parent = padsHolder
		end
		for _, f in m.found do
			untagged += moveTo(f, holder)
			moved += 1
		end
	end
	local gHolder = store(GOLF_STORE, true) :: Instance
	for _, g in golf do
		untagged += moveTo(g.inst, gHolder)
		moved += 1
	end
	CHS:SetWaypoint("J3 jump pads + golf start out")
	table.insert(lines, 1, head)
	table.insert(lines, ("APPLIED: %d instances moved (%d pads' folders, %d golf pieces), %d tags taken off (kept in J3Tags). Next: _G.J3_MODE = \"check\""):format(
		moved, moved - #golf, #golf, untagged))
	return table.concat(lines, "\n")
end

---------------------------------------------------------------------------------------------------------------------
if MODE == "undo" then
	local list = {}
	for _, h in { store(PADS_STORE, false), store(GOLF_STORE, false) } do
		for _, d in (if h then h:GetDescendants() else {}) do
			if type(d:GetAttribute("J3Parent")) == "string" then
				table.insert(list, d)
			end
		end
	end
	if #list == 0 then
		return "undo: nothing in ServerStorage.MXRemoved." .. PADS_STORE .. " / " .. GOLF_STORE .. " to put back"
	end
	local plan, gone = {}, {}
	for _, inst in list do
		local parent = resolve(inst:GetAttribute("J3Parent"))
		if not parent then
			table.insert(gone, inst:GetAttribute("J3Parent"))
		else
			table.insert(plan, { inst = inst, parent = parent })
		end
	end
	if #gone > 0 then
		return "undo REFUSED (nothing moved): where these stood is gone: " .. table.concat(gone, "; ")
	end
	CHS:SetWaypoint("Before J3 undo")
	local back, tags = 0, 0
	for _, p in plan do
		local inst = p.inst
		tags += retagAll(inst)
		inst.Name = inst:GetAttribute("J3Name") or inst.Name
		inst:SetAttribute("J3Parent", nil)
		inst:SetAttribute("J3Name", nil)
		inst.Parent = p.parent
		back += 1
	end
	for _, name in { PADS_STORE, GOLF_STORE } do
		local h = store(name, false)
		if h then
			for _, c in h:GetChildren() do
				if c:IsA("Folder") and #c:GetChildren() == 0 then
					c:Destroy() -- (an empty holder folder of this tool's own)
				end
			end
			if #h:GetChildren() == 0 then
				h:Destroy()
			end
		end
	end
	CHS:SetWaypoint("J3 undo")
	return ("undo: %d instances back where they stood, %d tags back on"):format(back, tags)
end

---------------------------------------------------------------------------------------------------------------------
if MODE == "check" then
	local bad, lines = {}, {}
	local function want(ok: boolean, what: string)
		if not ok then
			table.insert(bad, what)
		end
	end
	local tenSet = {}
	for _, P in TEN do
		tenSet[P.id] = P
	end
	-- 1. no folder of the ten in the map; nothing in Workspace carries their Activity attribute
	for _, P in TEN do
		want(#padInMap(P.id) == 0, P.id .. ": a folder still stands in the map")
	end
	local attrHits, tagHits = 0, 0
	for _, d in workspace:GetDescendants() do
		local a = d:GetAttribute("Activity")
		if type(a) == "string" and tenSet[a] then
			attrHits += 1
			if attrHits <= 5 then
				table.insert(bad, "in Workspace with Activity = " .. a .. ": " .. d:GetFullName())
			end
		end
	end
	table.insert(lines, ("  Workspace instances with a removed pad's Activity attribute: %d"):format(attrHits))
	-- 2. no tagged zone of theirs: every RaceLaunch / RaceHoop / ActivityBoard in Workspace belongs to a place that stays
	for _, tag in { "RaceLaunch", "RaceHoop", "ActivityBoard", "RaceFloat" } do
		for _, t in CS:GetTagged(tag) do
			if t:IsDescendantOf(workspace) then
				local a = t:GetAttribute("Activity") or t:GetAttribute("ActivityBoard")
				local owner = if type(a) == "string" then a else placeOf(t)
				if type(owner) == "string" and (tenSet[owner] or (tag == "ActivityBoard" and owner == GOLF)) then
					tagHits += 1
					table.insert(bad, ("%s still tagged %s in Workspace (%s)"):format(t:GetFullName(), tag, owner))
				end
			end
		end
	end
	table.insert(lines, ("  tagged zones / boards of the ten or golf's board in Workspace: %d"):format(tagHits))
	-- 3. no builder part of ours near any of the ten
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	op.FilterDescendantsInstances = {}
	op.MaxParts = 400
	local nearHits = 0
	for _, P in TEN do
		local seen = {}
		for _, at in P.at do
			for _, h in workspace:GetPartBoundsInRadius(at, NEAR, op) do
				if not seen[h] and h:GetAttribute("MX") == "activities" then
					seen[h] = true
					nearHits += 1
					if nearHits <= 8 then
						table.insert(bad, ("%s: a builder part %s within %d of it"):format(P.id, h:GetFullName(), NEAR))
					end
				end
			end
		end
	end
	table.insert(lines, ("  builder parts (MX = activities) within %d of the ten's pads / plates / landings: %d"):format(NEAR, nearHits))
	-- 4. the store holds the ten (their parts) and the golf pieces
	local held, heldParts, heldTags = 0, 0, 0
	for _, P in TEN do
		local h = padInStore(P.id)
		if h then
			held += 1
			local p, _, t = count(h)
			heldParts += p
			heldTags += t
			want(p == P.parts, ("%s in the store: %d parts (the builder made %d)"):format(P.id, p, P.parts))
		else
			table.insert(bad, P.id .. ": not in ServerStorage.MXRemoved." .. PADS_STORE)
		end
	end
	want(heldTags == 0, ("the store's pads still carry %d tags"):format(heldTags))
	table.insert(lines, ("  in ServerStorage.MXRemoved.%s: %d of 10 pads, %d parts, %d tags on them"):format(PADS_STORE, held, heldParts, heldTags))
	local gh = store(GOLF_STORE, false)
	local gn = if gh then #gh:GetChildren() else 0
	want(gn == 3, ("ServerStorage.MXRemoved.%s holds %d pieces (3 wanted)"):format(GOLF_STORE, gn))
	-- 5. golf: no START pad, no board; the course still there
	local g = child(actRoot("MXLand"), GOLF)
	want(g ~= nil, GOLF .. ": its folder is gone from the map (the course should stay)")
	if g then
		local left = 0
		for _, d in g:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "StartPad" or d.Name == "StartRing" or d.Name == "StartMark" or d.Name == "StartBase" or d.Name == "Board") then
				left += 1
			end
		end
		want(left == 0, ("%s: %d START pad / board parts still in its folder"):format(GOLF, left))
		local p = count(g)
		table.insert(lines, ("  %s: %d parts stand (the course), START pad / board parts left: %d"):format(GOLF, p, left))
	end
	-- 6. LABS_CANNON and the five updrafts as they were
	local padsHolder = store(PADS_STORE, false)
	for _, id in KEEP do
		local now = fingerprint(id)
		local was = padsHolder and padsHolder:GetAttribute("Keep_" .. id)
		want(now ~= "missing", id .. ": its folder is missing")
		want(was == nil or was == now, ("%s: parts/lights/tags/building parts %s, %s before the apply"):format(id, now, tostring(was)))
		table.insert(lines, ("  keep %-15s %s (before: %s)"):format(id, now, tostring(was)))
	end
	do
		local cannon = child(actRoot("MXLand"), "LABS_CANNON")
		local zone = cannon and cannon:FindFirstChild("LaunchZone", true)
		want(zone ~= nil and CS:HasTag(zone, "RaceLaunch") and type(zone:GetAttribute("LaunchV")) == "number", "LABS_CANNON: its LaunchZone is not a tagged launch")
	end
	-- 7. the maps: no name or id of the ten in the stored copies or the map scripts
	local needles = {}
	for _, P in TEN do
		table.insert(needles, P.id)
		table.insert(needles, P.name)
	end
	local texts = {}
	local mt2 = SS:FindFirstChild("MT2Assets")
	local orig = mt2 and mt2:FindFirstChild("MapOriginals")
	for _, c in (if orig then orig:GetChildren() else {}) do
		if c:IsA("StringValue") then
			table.insert(texts, { "MT2Assets.MapOriginals." .. c.Name, c.Value })
		end
	end
	local function scriptText(path: { string })
		local node: Instance? = game:GetService(path[1])
		for i = 2, #path do
			node = node and node:FindFirstChild(path[i])
		end
		if node and node:IsA("LuaSourceContainer") then
			local ok, src = pcall(function()
				return (node :: any).Source
			end)
			if ok and type(src) == "string" then
				table.insert(texts, { node:GetFullName(), src })
			end
		end
	end
	for _, name in { "MinimapPOI", "WorldMap", "MapData", "MapRoadNames", "MapIcons" } do
		scriptText({ "StarterPlayer", "StarterPlayerScripts", "UI", name })
	end
	scriptText({ "ReplicatedStorage", "Shared", "Activities" })
	local textHits = 0
	for _, t in texts do
		for _, n in needles do
			if string.find(t[2], n, 1, true) then
				textHits += 1
				table.insert(bad, ("%s holds %q"):format(t[1], n))
			end
		end
		if string.find(t[2], "DRAW.act_pad", 1, true) then
			table.insert(bad, t[1] .. " still draws act_pad")
		end
	end
	table.insert(lines, ("  map texts read: %d (stored copies + map scripts + Shared.Activities); a removed pad's name or id in them: %d"):format(#texts, textHits))
	table.insert(lines, 1, ("check: RESULT %d things to look at"):format(#bad))
	for _, b in bad do
		table.insert(lines, "  BAD " .. b)
	end
	return table.concat(lines, "\n")
end

return "unknown mode " .. tostring(MODE) .. " (dry | apply | undo | check)"
