-- map-expansion/35_halo_move.lua: HALO CITY MOVES (contracts/D_halo_move.md). The user: "put downtown dead center, and
-- halo more top right in that gap"; shown the plan, they said yes to moving Halo City (internal name City2), as built,
-- by T (whole terrain tiles). This is that one rigid shift: of what City 2's builders made inside its beltway, and of
-- every number in the scripts that says where it stands. The terrain, the edge walls and the bounds are not touched.
--   R  the beltway's centre line in City 2's own layout (city2/layout.lua, chains BeltN + BeltS) as a polygon, grown by
--      GROW. The layout is not changed: it keeps describing the old place.
--   S  what moves: every model / part of Map.City2Buildings; the poles of Map.City2Land.Signals / StopSigns whose pivot
--      stands in R; the trees of Map.City2Land.Woods whose trunk stands in R grown by WOODS (the new ground is the old
--      one copied, out to 500 past the beltway); every chain folder of Map.Roads.City2 whose layout points all lie in R
--      (the Midway crosses R's edge and stays whole, as everything outside R does), with the barrier copies 10_clear.lua
--      laid in them (attribute MX); and the beltway pieces 10_clear.lua took out to ServerStorage.MXRemoved.Beds, moved
--      where they lie (so its undo puts them back in the right place).
--   A Model moves by PivotTo (its pivot follows), a part by CFrame. Each moved thing gets MXHaloMoved = true and
--   MXHaloFrom = the middle of its parts before the move ("check" measures the shift against it); "undo" moves exactly
--   those back. The world places kept as attributes on and under them move with them: Base (breakable props, signal
--   poles), DeckTop (the landmarks' decks), C2Rect (the buildings' footprints). RideFaces and Crown are kept relative
--   to the model: unchanged.
--   Scripts ("data"): RoadNetwork's CITY2 nodes on the chains that move (the Midway gets a new last node NEW_END where
--   its old end JOINT stood, so it stays where it is); Missions.Places' places in its CITY2 blocks that lie in R grown by
--   WOODS; UI.MapData's --[[C2B]] items wholly in it and its anchor HaloCity, and the same in the copy
--   ServerStorage.MT2Assets.MapOriginals.MapData. The text before is kept in ServerStorage.MXRemoved.HaloMove.Before,
--   the text written in .After: "data-undo" puts the first back byte for byte where a script still holds the second.
--   Config, Cast, BalloonFerryController (it reads Places.Ferry), MissionController and CineShots hold no place in Halo
--   City: looked at, never changed.
--   mode "dry" (what would move and what stays in R, every script edit; nothing written) | "apply" | "undo" (both in
--   the background: poll _G.MX_HaloMove) | "data" | "data-undo" | "check" (after apply and data)
local C, mode = ...
assert(table.find({ "dry", "apply", "undo", "data", "data-undo", "check" }, mode), "mode: dry | apply | undo | data | data-undo | check")
local SES = game:GetService("ScriptEditorService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local V3 = Vector3.new
local T = V3(2048, 0, -5120) -- THE MOVE, the one constant: 8 terrain tiles of 256 east, 20 north
local GROW, WOODS = 120, 400 -- R: the beltway's centre line grown by GROW; the trees' trunks and the scripts' places: WOODS more
local FLAG, FROM = "MXHaloMoved", "MXHaloFrom"
local MIDWAY, JOINT, NEW_END = "Midway", "C2JW", "C2MW_61" -- the Midway ends at JOINT, the beltway's west junction, which moves
local SLIP = "TrafficOverhaul2026_10_27_Slip" -- build/map/sliproads.lua tags everything it lays with it
local LABEL = "Halo City move"
local map = C.map
assert(T.Y == 0, "the move is level: every height stays as it is written")

----------------------------------------------------------------------------------------
-- R
----------------------------------------------------------------------------------------
local W2 = C.city2("layout.lua") -- City 2's own layout: where the city stood before the move
local belt: { Vector3 } = {}
for _, name in { "BeltN", "BeltS" } do
	local found = false
	for _, ch in W2.Chains do
		if ch.name == name then
			found = true
			for _, p in ch.pts do
				local q = V3(p.X, 0, p.Z)
				if #belt == 0 or (q - belt[#belt]).Magnitude > 0.01 then
					table.insert(belt, q)
				end
			end
		end
	end
	assert(found, "city2/layout.lua has no chain " .. name)
end
if (belt[#belt] - belt[1]).Magnitude < 0.01 then
	table.remove(belt) -- (BeltS ends where BeltN starts)
end
local X0, X1, Z0, Z1 = math.huge, -math.huge, math.huge, -math.huge
for _, p in belt do
	X0, X1, Z0, Z1 = math.min(X0, p.X), math.max(X1, p.X), math.min(Z0, p.Z), math.max(Z1, p.Z)
end
-- is (x, z) inside the beltway's centre line, or within d of it?
local function within(x: number, z: number, d: number): boolean
	if x < X0 - d or x > X1 + d or z < Z0 - d or z > Z1 + d then
		return false
	end
	local best, inside = math.huge, false
	for i, a in belt do
		local b = belt[i % #belt + 1]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local u = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, (a.X + dx * u - x) ^ 2 + (a.Z + dz * u - z) ^ 2)
		if (a.Z > z) ~= (b.Z > z) and x < a.X + dx * (z - a.Z) / dz then
			inside = not inside
		end
	end
	return inside or best <= d * d
end
local function inR(p: Vector3): boolean
	return within(p.X, p.Z, GROW)
end
local function inWide(x: number, z: number): boolean
	return within(x, z, GROW + WOODS)
end
local function inWideMoved(x: number, z: number): boolean
	return within(x - T.X, z - T.Z, GROW + WOODS)
end

-- Which chains lie in R: every point in -> it moves; none -> it stays; some -> only the Midway may (it comes in from
-- outside and stays whole). `list` = { { name, pts } } (false: a point the caller does not know, outside R).
local function classify(list: { any }): { [string]: boolean }
	local moves, across = {}, {}
	for _, ch in list do
		local n = 0
		for _, p in ch.pts do
			if p and inR(p) then
				n += 1
			end
		end
		if n == #ch.pts then
			moves[ch.name] = true
		elseif n > 0 then
			table.insert(across, ch.name)
		end
	end
	assert(#across == 1 and across[1] == MIDWAY, "chains across R's edge: " .. table.concat(across, ", ") .. " (only the Midway may cross it)")
	return moves
end
local MOVES = classify(W2.Chains) -- the chain folders of Map.Roads.City2 that move
local LAYOUT_CHAINS = {}
for _, ch in W2.Chains do
	LAYOUT_CHAINS[ch.name] = true
end

----------------------------------------------------------------------------------------
-- THE WORLD
----------------------------------------------------------------------------------------
local function pivotOf(u: Instance): Vector3
	return if u:IsA("Model") then u:GetPivot().Position else (u :: BasePart).Position
end
local function partsOf(u: Instance): { BasePart }
	local list = if u:IsA("BasePart") then { u :: BasePart } else {}
	for _, d in u:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end
-- the middle of a thing's parts (its pivot when it has none): what MXHaloFrom keeps
local function middle(u: Instance): Vector3
	local parts = partsOf(u)
	if #parts == 0 then
		return pivotOf(u)
	end
	local sum = Vector3.zero
	for _, p in parts do
		sum += p.Position
	end
	return sum / #parts
end
-- the names from Map's child down to `inst`
local function pathOf(inst: Instance): { string }
	local names = {}
	local cur: Instance? = inst
	while cur and cur ~= map do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return names
end
-- a thing's folder for the counts: its two outermost folders under Map (or ServerStorage)
local function labelOf(u: Instance): string
	local names = {}
	local cur = u.Parent
	while cur and cur ~= map and cur ~= ServerStorage do
		table.insert(names, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(names, ".", 1, math.min(2, #names))
end
-- the things a folder holds: each Model or part (folders opened)
local function unitsOf(root: Instance?, out: { Instance }?): { Instance }
	local list = out or {}
	for _, c in (if root then root:GetChildren() else {}) do
		if c:IsA("Model") or c:IsA("BasePart") then
			table.insert(list, c)
		elseif c:IsA("Folder") then
			unitsOf(c, list)
		end
	end
	return list
end
-- does a thing stand where its folder's rule picks it, `back` taken off its place? (a woods tree by its trunk in R
-- grown by WOODS, a signal or stop-sign pole by its pivot in R, anything else by every part in R)
local function inPlace(u: Instance, label: string, back: Vector3): boolean
	if label == "City2Land.Woods" then
		local trunk = u:FindFirstChild("Trunk", true)
		local p = (if trunk and trunk:IsA("BasePart") then trunk.Position else pivotOf(u)) - back
		return inWide(p.X, p.Z)
	elseif label == "City2Land.Signals" or label == "City2Land.StopSigns" then
		return inR(pivotOf(u) - back)
	end
	for _, p in partsOf(u) do
		if not inR(p.Position - back) then
			return false
		end
	end
	return true
end
-- the beltway pieces 10_clear.lua took out (attribute MXParent = their old parent's full name) from a chain that moves
local function bedsOf(): { Instance }
	local removed = ServerStorage:FindFirstChild("MXRemoved")
	local beds = removed and removed:FindFirstChild("Beds")
	local list = {}
	for _, u in (if beds then beds:GetChildren() else {}) do
		local seg = string.split(tostring(u:GetAttribute("MXParent")), ".")
		if seg[3] == "Roads" and seg[4] == "City2" and MOVES[seg[5] or ""] then
			table.insert(list, u)
		end
	end
	return list
end
-- S, what is not moved yet: { unit, label }
local function collect(): { any }
	local list = {}
	local function add(u: Instance, test: boolean)
		local label = labelOf(u)
		if not u:GetAttribute(FLAG) and (not test or inPlace(u, label, Vector3.zero)) then
			table.insert(list, { unit = u, label = label })
		end
	end
	for _, u in unitsOf(map:FindFirstChild("City2Buildings")) do
		add(u, false)
	end
	local land = map:FindFirstChild("City2Land")
	for _, name in { "Signals", "StopSigns", "Woods" } do
		for _, u in unitsOf(land and land:FindFirstChild(name)) do
			add(u, true)
		end
	end
	local roads = map.Roads:FindFirstChild("City2")
	for _, f in (if roads then roads:GetChildren() else {}) do
		if MOVES[f.Name] then
			for _, u in unitsOf(f) do
				add(u, false)
			end
		end
	end
	for _, u in bedsOf() do
		add(u, false)
	end
	return list
end
-- everything moved and not inside another moved thing (in the map, or still in ServerStorage.MXRemoved)
local function movedList(): { Instance }
	local set, list = {}, {}
	for _, root in { map, ServerStorage:FindFirstChild("MXRemoved") } do
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:GetAttribute(FLAG) then
				set[d] = true
			end
		end
	end
	for d in set do
		local cur = d.Parent
		while cur and not set[cur] do
			cur = cur.Parent
		end
		if not cur then
			table.insert(list, d)
		end
	end
	return list
end
-- a thing, and the world places kept on and under it, moved by d
local function move(u: Instance, d: Vector3)
	if u:IsA("Model") then
		u:PivotTo(u:GetPivot() + d)
	else
		for _, p in partsOf(u) do
			p.CFrame += d
		end
	end
	local all = u:GetDescendants()
	table.insert(all, u)
	for _, x in all do
		for _, key in { "Base", "DeckTop" } do
			local v = x:GetAttribute(key)
			if typeof(v) == "Vector3" then
				x:SetAttribute(key, v + d)
			end
		end
		local r = x:GetAttribute("C2Rect")
		if typeof(r) == "string" then
			local t = string.split(r, ",")
			t[1], t[2] = ("%.1f"):format(tonumber(t[1]) + d.X), ("%.1f"):format(tonumber(t[2]) + d.Z)
			x:SetAttribute("C2Rect", table.concat(t, ","))
		end
	end
end
-- things and parts per folder
local function tally(list: { any }): { [string]: { number } }
	local t = {}
	for _, it in list do
		local c = t[it.label] or { 0, 0 }
		c[1] += 1
		c[2] += #partsOf(it.unit)
		t[it.label] = c
	end
	return t
end
local function rows(t: { [string]: any }): string
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	table.sort(keys)
	local out = {}
	for _, k in keys do
		local v = t[k]
		table.insert(out, if type(v) == "table" then ("%s %d / %d"):format(k, v[1], v[2]) else ("%s %d"):format(k, v))
	end
	return if #out > 0 then table.concat(out, "; ") else "none"
end
local function inRCount(root: Instance?, back: Vector3): number
	local n = 0
	for _, p in (if root then partsOf(root) else {}) do
		if inR(p.Position - back) then
			n += 1
		end
	end
	return n
end
-- the slip roads must be out while the city moves (the planning session reverts them before and lays them again
-- after): pieces of Map.Roads.SlipRoads in R (`back` taken off), slip pieces in a chain that moves (what their revert
-- deletes: tagged parts, models and painted strokes), and the pieces they took out of one (in
-- ServerStorage.TrafficOverhaul2026_10_27_Removed, attribute RevertParent)
local function slipProblems(back: Vector3): number
	local n = inRCount(map.Roads:FindFirstChild("SlipRoads"), back)
	local roads = map.Roads:FindFirstChild("City2")
	for _, f in (if roads then roads:GetChildren() else {}) do
		if MOVES[f.Name] then
			for _, d in f:GetDescendants() do
				if CollectionService:HasTag(d, SLIP) and (d:IsA("BasePart") or d:IsA("Model") or d:IsA("Frame")) then
					n += 1
				end
			end
		end
	end
	local gone = ServerStorage:FindFirstChild("TrafficOverhaul2026_10_27_Removed")
	for _, inst in (if gone then gone:GetChildren() else {}) do
		local seg = string.split(tostring(inst:GetAttribute("RevertParent")), ".")
		if inst:GetAttribute("RemovedBy") == "sliproads" and seg[3] == "Roads" and seg[4] == "City2" and MOVES[seg[5] or ""] then
			n += 1
		end
	end
	return n
end
-- breakable models stand pivoted on their Base (breakables.lua, 45_signals.lua): how many of those in `units`, and on it
local function pivotsOnBase(units: { Instance }): (number, number)
	local n, on = 0, 0
	for _, u in units do
		local all = u:GetDescendants()
		table.insert(all, u)
		for _, m in all do
			local b = m:GetAttribute("Base")
			if m:IsA("Model") and typeof(b) == "Vector3" then
				n += 1
				if (m:GetPivot().Position - b).Magnitude < 0.05 then
					on += 1
				end
			end
		end
	end
	return n, on
end
-- why a part in R stays where it is (its path under Map)
local function why(path: { string }): string
	if path[1] == "Roads" and path[2] == "City2" then
		return if LAYOUT_CHAINS[path[3] or ""] then "its chain crosses R's edge and stays whole" else "not a chain of City 2's layout: look at it"
	elseif path[1] == "Roads" and path[2] == "MXSouth" then
		return "the Halo Bridge: the planning session re-lays its start"
	elseif path[1] == "Roads" and path[2] == "SlipRoads" then
		return "a slip road: apply refuses until they are reverted"
	elseif path[1] == "City2Land" then
		return "its trunk or pole stands outside the region"
	end
	return "not made by City 2's builders: look at it"
end
local function head(path: { string }, n: number): string
	local k = table.concat(path, ".", 1, math.min(n, #path - 1))
	return if k == "" then "Map" else k
end

----------------------------------------------------------------------------------------
-- THE SCRIPTS
----------------------------------------------------------------------------------------
local NUM = "%-?[%d%.]+"
local N = "(" .. NUM .. ")"
local function f2(n: number): string -- a number as City 2's quest builders write it (65_quests.lua `f`)
	return (string.gsub(string.format("%.2f", n), "%.?0+$", ""))
end
local function f1(n: number): string -- as City 2's map builder writes it (75_map.lua `num`)
	return (string.gsub(string.format("%.1f", n), "%.0$", ""))
end

-- RoadNetwork's CITY2 block (city2/60_world.lua's): where it starts and ends, its nodes and chains as written
local function roadBlock(src: string): (number, number, { [string]: Vector3 }, { any })
	local b0 = string.find(src, "-- CITY2 BEGIN", 1, true)
	assert(b0, "RoadNetwork: the CITY2 block was not found")
	local _, b1 = string.find(src, "-- CITY2 END", b0, true)
	assert(b1, "RoadNetwork: the CITY2 block has no end")
	local block = string.sub(src, b0, b1)
	local pos = {}
	for name, x, y, z in string.gmatch(block, 'node%("([%w_]+)", ' .. N .. ", " .. N .. ", " .. N .. "%)") do
		pos[name] = V3(tonumber(x), tonumber(y), tonumber(z))
	end
	local chains = {}
	for name, list in string.gmatch(block, 'chain%("([%w_]+)", {([^}]*)}') do
		local ch = { name = name, nodes = {}, pts = {} }
		for n in string.gmatch(list, '"([%w_]+)"') do
			table.insert(ch.nodes, n)
			table.insert(ch.pts, pos[n] or false)
		end
		table.insert(chains, ch)
	end
	return b0, b1, pos, chains
end
-- RoadNetwork: every node of a chain that lies in R moved by T. Nodes are a table by name (RoadNetwork.lua `node`: no
-- index); edges are numbered in the order chains add them, one per pair of a chain's list, so the Midway, whose list
-- keeps its length (its last name JOINT -> NEW_END, a new node line where JOINT stood), leaves every edge's index as it is.
local function shiftRoads(src: string): (string, { string })
	assert(not string.find(src, '"' .. NEW_END .. '"', 1, true), NEW_END .. " is in RoadNetwork already: its CITY2 nodes were moved")
	local b0, b1, pos, chains = roadBlock(src)
	local moves = classify(chains)
	for name in moves do
		assert(MOVES[name], "RoadNetwork moves the chain " .. name .. ", City 2's layout does not")
	end
	for name in MOVES do
		assert(moves[name], "City 2's layout moves the chain " .. name .. ", RoadNetwork does not")
	end
	local moving, staying, mid, count = {}, {}, nil, 0
	for _, ch in chains do
		for _, n in ch.nodes do
			if moves[ch.name] then
				moving[n] = true
			else
				staying[n] = true
			end
		end
		if ch.name == MIDWAY then
			mid = ch
		end
	end
	for n in moving do
		assert(not staying[n] or n == JOINT, "the node " .. n .. " is on a chain that moves and on one that stays")
		count += 1
	end
	assert(mid and mid.nodes[#mid.nodes] == JOINT and moving[JOINT], "the Midway no longer ends at " .. JOINT)
	local before = mid.nodes[#mid.nodes - 1]
	local edits = {}
	-- (a node line's captures: `node("NAME", `, NAME, x, `, y, ` (y with its commas: kept as written), z)
	local block = string.gsub(string.sub(src, b0, b1), '(node%("([%w_]+)", )' .. N .. "(, " .. NUM .. ", )" .. N .. "%)", function(lead: string, name: string, x: string, yText: string, z: string): string
		local line = lead .. x .. yText .. z .. ")"
		if moving[name] then
			local nx, nz = ("%.2f"):format(tonumber(x) + T.X), ("%.2f"):format(tonumber(z) + T.Z)
			table.insert(edits, ("%s %s, %s -> %s, %s"):format(name, x, z, nx, nz))
			line = lead .. nx .. yText .. nz .. ")"
		end
		if name == before then
			local p = pos[JOINT]
			line ..= ('\n\tnode("%s", %.2f, %.2f, %.2f)'):format(NEW_END, p.X, p.Y, p.Z)
			table.insert(edits, ("%s new, where %s stood: %.2f, %.2f"):format(NEW_END, JOINT, p.X, p.Z))
		end
		return line
	end)
	local c0 = string.find(block, 'chain("' .. MIDWAY .. '", {', 1, true)
	local c1 = c0 and string.find(block, "}", c0, true)
	local tail = '"' .. JOINT .. '" }'
	assert(c1 and string.sub(block, c1 - #tail + 1, c1) == tail, "the Midway's chain line does not end with " .. tail)
	block = string.sub(block, 1, c1 - #tail) .. '"' .. NEW_END .. '" }' .. string.sub(block, c1 + 1)
	table.insert(edits, ("chain %s: its last node %s -> %s"):format(MIDWAY, JOINT, NEW_END))
	assert(#edits == count + 2, "a node of a chain that moves has no line in the CITY2 block")
	return string.sub(src, 1, b0 - 1) .. block .. string.sub(src, b1 + 1), edits
end
-- the CITY2 nodes where City 2's layout puts them (city2/60_world.lua writes a node at its first chain's point); with
-- `moved`, those on a chain that moves by T, and NEW_END where JOINT stood
local function expectedNodes(moved: boolean): { [string]: Vector3 }
	local exp, onMoving = {}, {}
	for _, ch in W2.Chains do
		for i, name in ch.nodes do
			if not W2.Existing[name] and not exp[name] then
				exp[name] = ch.pts[i]
			end
			if MOVES[ch.name] then
				onMoving[name] = true
			end
		end
	end
	if moved then
		exp[NEW_END] = exp[JOINT]
		for name in onMoving do
			if exp[name] then
				exp[name] += T
			end
		end
	end
	return exp
end
-- the nodes of `exp` that RoadNetwork's CITY2 block lacks or writes more than 0.006 off (it writes %.2f)
local function nodeErrors(src: string, exp: { [string]: Vector3 }): { string }
	local _, _, pos = roadBlock(src)
	local bad = {}
	for name, p in exp do
		local d = if pos[name] then pos[name] - p else nil
		if not d or math.max(math.abs(d.X), math.abs(d.Y), math.abs(d.Z)) > 0.006 then
			table.insert(bad, name)
		end
	end
	table.sort(bad)
	return bad
end

-- Missions.Places: in each CITY2 block, every place written as at(x, y, z, tx, tz) (a spot or a course's start: its
-- look target goes with it), pad("id", x, y, z, ...), box(x, y, z) or V3(x, y, z) whose (x, z) is in `isIn`, moved by d.
-- (A V3 is also a size there, V3(112, 12, 112): a size's x, z never fall in the region.)
local function shiftPlaces(src: string, isIn: (number, number) -> boolean, d: Vector3): (string, { string })
	local edits = {}
	local function moved(kind: string, x: string, z: string): (string, string)
		local nx, nz = f2(tonumber(x) + d.X), f2(tonumber(z) + d.Z)
		table.insert(edits, ("%s %s, %s -> %s, %s"):format(kind, x, z, nx, nz))
		return nx, nz
	end
	local function block(text: string): string
		for x1, z1, x2, z2 in string.gmatch(text, "lookAt%(V3%(" .. N .. ", " .. NUM .. ", " .. N .. "%), V3%(" .. N .. ", " .. NUM .. ", " .. N .. "%)%)") do
			assert(isIn(tonumber(x1), tonumber(z1)) == isIn(tonumber(x2), tonumber(z2)), "Places: a CFrame.lookAt with one end in the region and one outside")
		end
		text = string.gsub(text, "%f[%w]at%(" .. N .. ", " .. N .. ", " .. N .. ", " .. N .. ", " .. N .. "%)", function(x: string, y: string, z: string, tx: string, tz: string): string?
			if not isIn(tonumber(x), tonumber(z)) then
				return nil
			end
			local nx, nz = moved("at", x, z)
			return ("at(%s, %s, %s, %s, %s)"):format(nx, y, nz, f2(tonumber(tx) + d.X), f2(tonumber(tz) + d.Z))
		end)
		text = string.gsub(text, '%f[%w]pad%(("[^"]*"), ' .. N .. ", " .. N .. ", " .. N, function(id: string, x: string, y: string, z: string): string?
			if not isIn(tonumber(x), tonumber(z)) then
				return nil
			end
			local nx, nz = moved("pad " .. id, x, z)
			return ("pad(%s, %s, %s, %s"):format(id, nx, y, nz)
		end)
		for _, form in { "box", "V3" } do
			text = string.gsub(text, "%f[%w]" .. form .. "%(" .. N .. ", " .. N .. ", " .. N .. "%)", function(x: string, y: string, z: string): string?
				if not isIn(tonumber(x), tonumber(z)) then
					return nil
				end
				local nx, nz = moved(form, x, z)
				return ("%s(%s, %s, %s)"):format(form, nx, y, nz)
			end)
		end
		return text
	end
	return (string.gsub(src, "%-%- CITY2 [%u ]-BEGIN.-%-%- CITY2 [%u ]-END", block)), edits
end

-- UI.MapData (one array a line): in each --[[C2B]] .. --[[C2E]] piece, every rect {cx,cz,w,h,rot} wholly in `isIn` (rot:
-- degrees, clockwise on the north-up map) and the anchor HaloCity={x,z} if in it, moved by d. The sea, the beach and the
-- shore line of that block lie outside: they stay.
local function shiftMap(src: string, isIn: (number, number) -> boolean, d: Vector3): (string, { string })
	local edits = {}
	local lines = string.split(src, "\n")
	for i, line in lines do
		local key = string.match(line, "^%s*(%w+)%s*=") or "?"
		lines[i] = (string.gsub(line, "(%-%-%[%[C2B%]%])(.-)(%-%-%[%[C2E%]%])", function(open: string, body: string, close: string): string
			return open .. (string.gsub(body, "{([^{}]*)}", function(item: string): string?
				local v = string.split(item, ",")
				local n = {}
				for j, s in v do
					n[j] = tonumber(s)
				end
				local inside = true
				if #v == 5 then
					local c, s = math.cos(math.rad(n[5])), math.sin(math.rad(n[5]))
					for _, k in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
						local u, w = k[1] * n[3] / 2, k[2] * n[4] / 2
						inside = inside and isIn(n[1] + u * c - w * s, n[2] + u * s + w * c)
					end
				else
					assert(#v == 2, "MapData: an item of an unknown form in " .. key .. ": {" .. item .. "}")
					inside = isIn(n[1], n[2])
				end
				if not inside then
					return nil
				end
				v[1], v[2] = f1(n[1] + d.X), f1(n[2] + d.Z)
				local new = table.concat(v, ",")
				table.insert(edits, ("%s {%s} -> {%s}"):format(key, item, new))
				return "{" .. new .. "}"
			end)) .. close
		end))
	end
	return table.concat(lines, "\n"), edits
end

-- the texts "data" edits; read / write them; what "data" does to one (isIn / d other than R + WOODS / T: for "check")
local function targets(): { any }
	local shared = ReplicatedStorage.Shared
	local list = {
		{ key = "RoadNetwork", script = shared.RoadNetwork, kind = "roads" },
		{ key = "Places", script = shared.Missions.Places, kind = "places" },
		{ key = "MapData", script = StarterPlayer.StarterPlayerScripts.UI.MapData, kind = "map" },
	}
	local mt2 = ServerStorage:FindFirstChild("MT2Assets")
	local originals = mt2 and mt2:FindFirstChild("MapOriginals")
	local copy = originals and originals:FindFirstChild("MapData")
	if copy and copy:IsA("StringValue") then
		table.insert(list, { key = "MapOriginalsMapData", value = copy, kind = "map" })
	end
	return list
end
local function read(t: any): string
	return if t.value then t.value.Value else SES:GetEditorSource(t.script)
end
local function write(t: any, s: string)
	if t.value then
		t.value.Value = s
	else
		SES:UpdateSourceAsync(t.script, function()
			return s
		end)
	end
end
local function shift(t: any, src: string, isIn: ((number, number) -> boolean)?, d: Vector3?): (string, { string })
	if t.kind == "roads" then
		return shiftRoads(src)
	end
	return (if t.kind == "places" then shiftPlaces else shiftMap)(src, isIn or inWide, d or T)
end
-- the text kept for a target ("Before" / "After"), if any
local function kept(side: string, key: string): StringValue?
	local removed = ServerStorage:FindFirstChild("MXRemoved")
	local store = removed and removed:FindFirstChild("HaloMove")
	local f = store and store:FindFirstChild(side)
	local v = f and f:FindFirstChild(key)
	return if v and v:IsA("StringValue") then v else nil
end
-- the scripts that hold no place in Halo City: each must compile and write no x, y, z with (x, z) in R grown by WOODS
local function lookedAt(): { string }
	local function under(root: Instance?, name: string): Instance?
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("LuaSourceContainer") and d.Name == name then
				return d
			end
		end
		return nil
	end
	local shared = ReplicatedStorage.Shared
	local abuse = shared:FindFirstChild("AdminAbuse")
	local out = {}
	for _, e in {
		{ "Missions.Config", shared.Missions:FindFirstChild("Config") },
		{ "Missions.Cast", shared.Missions:FindFirstChild("Cast") },
		{ "BalloonFerryController", under(StarterPlayer, "BalloonFerryController") },
		{ "MissionController", under(StarterPlayer, "MissionController") },
		{ "AdminAbuse.CineShots", abuse and abuse:FindFirstChild("CineShots") },
	} do
		if not e[2] then
			table.insert(out, e[1] .. ": not found")
			continue
		end
		local src = SES:GetEditorSource(e[2] :: any)
		local places = 0
		for x, z in string.gmatch(src, "[%(,{]%s*" .. N .. "%s*,%s*" .. NUM .. "%s*,%s*" .. N .. "%s*[,%)}]") do
			if inWide(tonumber(x) or 0, tonumber(z) or 0) then
				places += 1
			end
		end
		table.insert(out, ("%s: %s, places in Halo City %d"):format(e[1], if loadstring(src) then "compiles" else "DOES NOT COMPILE", places))
	end
	return out
end

----------------------------------------------------------------------------------------
-- THE MODES
----------------------------------------------------------------------------------------
-- a long pass in the background, as City 2's builders run theirs: progress in _G.MX_HaloMove, a waypoint each side
local function job(name: string, work: (any) -> string): string
	local state = { phase = name, done = 0, total = 0, finished = false, err = nil, report = "" }
	_G.MX_HaloMove = state
	C.waypoint("Before " .. LABEL .. " (" .. name .. ")")
	task.spawn(function()
		local ok, res = pcall(work, state)
		state.err = if ok then nil else tostring(res)
		state.report = if ok then res else ""
		state.finished = true
		C.waypoint(LABEL .. " (" .. name .. ")")
	end)
	return name .. " started; poll _G.MX_HaloMove"
end

if mode == "dry" then
	local list = collect()
	local out = { ("DRY RUN (nothing written): Halo City moves by T = (%s). R = the beltway's centre line (%d points) grown by %d; the trees' trunks and the scripts' places: %d more")
		:format(tostring(T), #belt, GROW, WOODS) }
	local names = {}
	for name in MOVES do
		table.insert(names, name)
	end
	table.sort(names)
	table.insert(out, ("chains of Map.Roads.City2 that move (%d): %s"):format(#names, table.concat(names, " ")))
	for _, ch in W2.Chains do
		if ch.name == MIDWAY then
			local inside = {}
			for i, p in ch.pts do
				if inR(p) then
					table.insert(inside, ch.nodes[i])
				end
			end
			table.insert(out, ("%s crosses R's edge and stays whole: its nodes in R %s (%s moves with the beltway; the Midway gets %s where it stood)")
				:format(MIDWAY, table.concat(inside, " "), JOINT, NEW_END))
		end
	end
	table.insert(out, "WHAT MOVES (things / parts per folder): " .. rows(tally(list)))
	local copies, beds, loose = 0, {}, {}
	for _, it in list do
		if it.unit:GetAttribute("MX") then
			copies += 1
		end
		if it.label == "MXRemoved.Beds" then
			local p = pivotOf(it.unit)
			table.insert(beds, ("%s from %s at (%.0f, %.0f)"):format(it.unit.Name, tostring(it.unit:GetAttribute("MXParent")), p.X, p.Z))
		elseif not inPlace(it.unit, it.label, Vector3.zero) then
			table.insert(loose, it.unit:GetFullName())
		end
	end
	table.insert(out, ("of them: %d barrier copies 10_clear.lua laid (attribute MX); %d pieces in MXRemoved.Beds: %s"):format(copies, #beds, if #beds > 0 then table.concat(beds, "; ") else "none"))
	local removed = ServerStorage:FindFirstChild("MXRemoved")
	local allBeds = removed and removed:FindFirstChild("Beds")
	table.insert(out, ("MXRemoved.Beds pieces left where they lie (not from a chain that moves): %d"):format((if allBeds then #allBeds:GetChildren() else 0) - #bedsOf()))
	table.insert(out, ("taken whole with a part outside R (%d): %s"):format(#loose, if #loose > 0 then table.concat(loose, "; ") else "none"))
	table.insert(out, ("moved already (MXHaloMoved): %d"):format(#movedList()))
	-- every part in R now (the contract's measure): moving per folder, staying per place and why
	local chosen = {}
	for _, it in list do
		chosen[it.unit] = true
	end
	local moving, staying, midway = {}, {}, {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and inR(d.Position) then
			local path = pathOf(d)
			local cur: Instance? = d
			while cur and cur ~= map and not chosen[cur] do
				cur = cur.Parent
			end
			if cur and cur ~= map then
				local k = head(path, 2)
				moving[k] = (moving[k] or 0) + 1
			else
				local k = head(path, 3) .. " (" .. why(path) .. ")"
				staying[k] = (staying[k] or 0) + 1
				if path[1] == "Roads" and path[2] == "City2" and path[3] == MIDWAY then
					table.insert(midway, ("%s (%.0f, %.0f, %.0f)"):format(d.Name, d.Position.X, d.Position.Y, d.Position.Z))
				end
			end
		end
	end
	table.insert(out, "parts in R that move: " .. rows(moving))
	table.insert(out, "parts in R that STAY: " .. rows(staying))
	table.insert(out, ("the Midway's pieces in R (they stay): %s"):format(if #midway > 0 then table.concat(midway, "; ") else "none"))
	table.insert(out, ("Map.City2Balloons parts in R: %d (they stand at the mountain; apply refuses unless 0)"):format(inRCount(map:FindFirstChild("City2Balloons"), Vector3.zero)))
	table.insert(out, ("slip-road pieces in R or on Halo City's chains: %d (apply refuses unless 0: revert them first)"):format(slipProblems(Vector3.zero)))
	-- the attributes and value objects on and under what moves
	local attrs, values, units = {}, {}, {}
	for _, it in list do
		table.insert(units, it.unit)
		local all = it.unit:GetDescendants()
		table.insert(all, it.unit)
		for _, x in all do
			for k, v in x:GetAttributes() do
				local key = ("%s (%s%s)"):format(k, typeof(v), if k == "Base" or k == "DeckTop" or k == "C2Rect" then ", moved with it" else "")
				attrs[key] = (attrs[key] or 0) + 1
			end
			if x:IsA("ValueBase") then
				local key = x.ClassName .. " " .. x.Name
				values[key] = (values[key] or 0) + 1
			end
		end
	end
	table.insert(out, "attributes on and under what moves (the rest stay as they are): " .. rows(attrs))
	table.insert(out, "value objects under what moves: " .. rows(values))
	table.insert(out, ("models with a Base (breakable): %d, pivoted on it: %d"):format(pivotsOnBase(units)))
	-- the scripts
	for _, t in targets() do
		if kept("Before", t.key) then
			table.insert(out, t.key .. ": moved already by 'data'")
		else
			local _, edits = shift(t, read(t))
			table.insert(out, ("%s: %d edits (x, z; every y stays)\n    %s"):format(t.key, #edits, table.concat(edits, "\n    ")))
		end
	end
	local bad = nodeErrors(read(targets()[1]), expectedNodes(kept("Before", "RoadNetwork") ~= nil))
	table.insert(out, ("RoadNetwork's CITY2 nodes against City 2's layout: %d off %s"):format(#bad, table.concat(bad, " ", 1, math.min(#bad, 20))))
	table.insert(out, "looked at, nothing to move: " .. table.concat(lookedAt(), "; "))
	return table.concat(out, "\n")

elseif mode == "apply" then
	local balloons = inRCount(map:FindFirstChild("City2Balloons"), Vector3.zero)
	assert(balloons == 0, ("Map.City2Balloons has %d parts in R: it was to stand at the mountain, outside it"):format(balloons))
	local slips = slipProblems(Vector3.zero)
	assert(slips == 0, ("the slip roads are laid (%d pieces in R or on Halo City's chains): revert them first (_G.SlipRevertOnly = true, then build/map/sliproads.lua) and lay them again after the move"):format(slips))
	local list = collect()
	return job("apply", function(state: any): string
		-- (the first apply's counts are what "check" compares with: the dry run's, if nothing changed in between)
		local store = C.removed("HaloMove")
		if store:GetAttribute("Counts") == nil then
			store:SetAttribute("Counts", HttpService:JSONEncode(tally(list)))
		end
		state.total = #list
		local t0 = os.clock()
		for _, it in list do
			local from = middle(it.unit)
			move(it.unit, T)
			it.unit:SetAttribute(FROM, from)
			it.unit:SetAttribute(FLAG, true)
			state.done += 1
			if os.clock() - t0 > 0.15 then
				task.wait()
				t0 = os.clock()
			end
		end
		return ("moved %d things (things / parts per folder): %s"):format(#list, rows(tally(list)))
	end)

elseif mode == "undo" then
	local slips = slipProblems(T)
	assert(slips == 0, ("the slip roads are laid on the moved city (%d pieces): revert them first (_G.SlipRevertOnly = true, then build/map/sliproads.lua)"):format(slips))
	local list = movedList()
	return job("undo", function(state: any): string
		state.total = #list
		local t0 = os.clock()
		for _, u in list do
			move(u, -T)
			u:SetAttribute(FROM, nil)
			u:SetAttribute(FLAG, nil)
			state.done += 1
			if os.clock() - t0 > 0.15 then
				task.wait()
				t0 = os.clock()
			end
		end
		local removed = ServerStorage:FindFirstChild("MXRemoved")
		local store = removed and removed:FindFirstChild("HaloMove")
		if store and #movedList() == 0 then
			store:SetAttribute("Counts", nil)
		end
		return ("moved back %d things"):format(#list)
	end)

elseif mode == "data" then
	local plan, out = {}, {}
	for _, t in targets() do
		if kept("Before", t.key) then
			table.insert(out, t.key .. ": moved already by an earlier 'data' (left as it is)")
			continue
		end
		local old = read(t)
		local new, edits = shift(t, old)
		assert(#edits > 0, t.key .. ": nothing of Halo City found to move")
		local fn, err = loadstring(new, "=" .. t.key)
		assert(fn, t.key .. ": the new text does not compile: " .. tostring(err))
		assert(#old < 200000 and #new < 200000, t.key .. ": too long to keep in a StringValue (200,000 characters)")
		table.insert(plan, { t = t, old = old, new = new, n = #edits })
		table.insert(out, ("%s: %d edits, %d -> %d bytes"):format(t.key, #edits, #old, #new))
	end
	if #plan > 0 then
		C.waypoint("Before " .. LABEL .. " (data)")
		local store = C.removed("HaloMove")
		local L = C.lib()
		for _, p in plan do
			-- (written first: if the write fails nothing is kept, so "data" can simply run again)
			write(p.t, p.new)
			for _, side in { "Before", "After" } do
				local v = Instance.new("StringValue")
				v.Name = p.t.key
				v.Value = if side == "Before" then p.old else p.new
				if side == "Before" then
					v:SetAttribute("Edits", p.n)
				end
				v.Parent = L.folder(store, side)
			end
		end
		C.waypoint(LABEL .. " (data)")
	end
	return "DATA\n" .. table.concat(out, "\n")

elseif mode == "data-undo" then
	local plan, out = {}, {}
	for _, t in targets() do
		local b, a = kept("Before", t.key), kept("After", t.key)
		if not b or not a then
			table.insert(out, t.key .. ": not moved by 'data'")
		elseif read(t) ~= a.Value then
			table.insert(out, t.key .. ": changed since 'data', left as it is (its text before: ServerStorage.MXRemoved.HaloMove.Before." .. t.key .. ")")
		else
			table.insert(plan, { t, b, a })
			table.insert(out, t.key .. ": put back as it was")
		end
	end
	if #plan > 0 then
		C.waypoint("Before " .. LABEL .. " (data-undo)")
		for _, p in plan do
			write(p[1], p[2].Value)
			p[2]:Destroy()
			p[3]:Destroy()
		end
		C.waypoint(LABEL .. " (data-undo)")
	end
	return "DATA-UNDO\n" .. table.concat(out, "\n")
end

-- "check"
local out, failed = {}, 0
local function need(ok: boolean, line: string)
	if not ok then
		failed += 1
	end
	table.insert(out, (if ok then "ok    " else "FAIL  ") .. line)
end
local left = collect()
need(#left == 0, ("S left in R, not moved: %d (%s)"):format(#left, rows(tally(left))))
local moved, units, off, outside = {}, {}, 0, 0
for _, u in movedList() do
	local label = labelOf(u)
	table.insert(moved, { unit = u, label = label })
	table.insert(units, u)
	local from = u:GetAttribute(FROM)
	if typeof(from) ~= "Vector3" or (middle(u) - from - T).Magnitude > 0.01 then
		off += 1
	end
	if not inPlace(u, label, T) then
		outside += 1
	end
end
need(#moved > 0 and off == 0, ("moved %d things, each by exactly T (the middle of its parts against MXHaloFrom): %d off"):format(#moved, off))
need(outside == 0, ("moved things not standing in R + T (a tree's trunk in R + %d + T): %d"):format(WOODS, outside))
local removed = ServerStorage:FindFirstChild("MXRemoved")
local store = removed and removed:FindFirstChild("HaloMove")
local was = store and store:GetAttribute("Counts")
local now = rows(tally(moved))
local atApply = if typeof(was) == "string" then rows(HttpService:JSONDecode(was)) else "not kept"
need(now == atApply, ("things / parts per folder now: %s; at apply (= the dry run's if nothing changed between): %s"):format(now, atApply))
local withBase, onBase = pivotsOnBase(units)
need(withBase == onBase, ("moved models with a Base: %d, pivoted on it: %d (the dry run's line says how many were before)"):format(withBase, onBase))
for _, t in targets() do
	local src = read(t)
	local fn, err = loadstring(src, "=" .. t.key)
	need(fn ~= nil, t.key .. (if fn then " compiles" else " does not compile: " .. tostring(err)))
	if t.kind == "roads" then
		local bad = nodeErrors(src, expectedNodes(true))
		local _, _, _, chains = roadBlock(src)
		local last = "?"
		for _, ch in chains do
			if ch.name == MIDWAY then
				last = ch.nodes[#ch.nodes]
			end
		end
		need(#bad == 0 and last == NEW_END, ("RoadNetwork: CITY2 nodes off where the layout + T puts them: %d %s; the Midway ends at %s")
			:format(#bad, table.concat(bad, " ", 1, math.min(#bad, 20)), last))
	else
		local _, stay = shift(t, src, inWide, Vector3.zero)
		local _, there = shift(t, src, inWideMoved, Vector3.zero)
		local b = kept("Before", t.key)
		local want = b and b:GetAttribute("Edits")
		need(#stay == 0 and #there == want, ("%s: places left in R + %d: %d; in R + %d + T: %d (data moved %s)"):format(t.key, WOODS, #stay, WOODS, #there, tostring(want)))
		if t.kind == "map" and fn then
			local ok, data = pcall(fn)
			local h = ok and type(data) == "table" and data.districts and data.districts.HaloCity
			need(type(h) == "table" and h[1] == W2.City.x + T.X and h[2] == W2.City.z + T.Z, ("%s: HaloCity's anchor at the moved centre (%d, %d)"):format(t.key, W2.City.x + T.X, W2.City.z + T.Z))
		end
	end
end
table.insert(out, "looked at, nothing to move: " .. table.concat(lookedAt(), "; "))
table.insert(out, 1, ("CHECK: %d failed"):format(failed))
return table.concat(out, "\n")
