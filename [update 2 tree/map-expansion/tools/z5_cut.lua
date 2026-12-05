-- tools/z5_cut.lua (contract Z5, phase 2): THE TEXT STEPS of Halo City's re-lay, as pure functions on a script's text (no
-- Roblox API: 72_district_H.lua runs them in Studio on the live scripts, the z5 Lune tools on src's copies).
--   local Cut = C.load("tools/z5_cut.lua")      -- (C.load: fetched from the folder; offline: luau.load(text)())
--   Cut.net(src)       -> new text, report    Shared/RoadNetwork: in its -- CITY2 BEGIN .. END block every line of the
--                                            chains that go (AeroEast, Av9800N, Av9800S, St0E, St1152E) and of the Outer
--                                            Avenue's two chains is COMMENTED OUT IN PLACE (prefix "--Z5" before its tab),
--                                            the Outer Avenue's two chains put in again right under their old lines cut at
--                                            their standing junctions (OuterN ends at C2G9430_m550, OuterS starts at
--                                            C2G9430_1702; suffix " -- Z5 NEW"), and every node line of the block no chain
--                                            line or slip row of the whole module names any more commented out too (among
--                                            them C2G9800_576 and C2G10250_576: the Z5 block of MX MAIN defines them at the
--                                            new crossings; their names stay in RoadNetwork.Signals, in their places)
--   Cut.netUndo(src)   -> old text             the " -- Z5 NEW" lines out, every "--Z5" line back as it was: the text before
--                                            Cut.net, byte for byte
--   Cut.isNetCut(src)  -> boolean
--   Cut.map(src, items) -> new text, removed  UI/MapData (or its stored copy): from the buildings line's --[[C2B]] ..
--                                            --[[C2E]] piece every item of `items` (exact text, each "{...},") out; refused
--                                            unless each is there exactly once
--   Cut.mapPiece(src)  -> the buildings line's piece (what "mapuncut" puts back: 72 records it before "mapcut")
--   Cut.mapRestore(src, piece) -> text         the buildings line's piece replaced by `piece`
local M = {}
M.MARK = "--Z5"
M.NEW = " -- Z5 NEW"
M.BEGIN, M.END = "-- CITY2 BEGIN", "-- CITY2 END"
M.GONE = { AeroEast = true, Av9800N = true, Av9800S = true, St0E = true, St1152E = true }
M.SHORTEN = { OuterN = { last = "C2G9430_m550" }, OuterS = { first = "C2G9430_1702" } }
M.REDEFINED = { C2G9800_576 = true, C2G10250_576 = true } -- (nodes of the Z5 block now)

local function lines(src: string): { string }
	return string.split(src, "\n")
end

function M.isNetCut(src: string): boolean
	return string.find(src, "\n" .. M.MARK .. "\t", 1, true) ~= nil or string.find(src, M.NEW .. "\n", 1, true) ~= nil
end

-- the block's first and last line numbers
local function blockOf(ls: { string }): (number, number)
	local b0, b1
	for i, l in ls do
		if not b0 and string.sub(l, 1, #M.BEGIN) == M.BEGIN then b0 = i end
		if b0 and not b1 and string.sub(l, 1, #M.END) == M.END then b1 = i end
	end
	assert(b0 and b1, "RoadNetwork: no -- CITY2 BEGIN .. END block")
	return b0, b1
end

local function chainLine(l: string): (string?, { string }?, string?)
	local name, list, opts = string.match(l, '^\tchain%("([^"]+)", { (.-) }, (.-)%)$')
	if not name then return nil end
	local nodes = {}
	for n in string.gmatch(list, '"([^"]+)"') do table.insert(nodes, n) end
	return name, nodes, opts
end

local function nodeLine(l: string): string?
	return string.match(l, '^\tnode%("([^"]+)",')
end

function M.net(src: string): (string, any)
	assert(not string.find(src, "\r", 1, true), "RoadNetwork has CR line ends")
	assert(not M.isNetCut(src), "RoadNetwork is cut already (Cut.netUndo first)")
	local ls = lines(src)
	local b0, b1 = blockOf(ls)
	local rep = { chainsOut = {}, shortened = {}, nodesOut = {}, kept = 0 }
	local out = {}
	local replaced = {}
	local seenGone, seenShort = {}, {}
	for i = b0, b1 do
		local name, nodes, opts = chainLine(ls[i])
		if name and M.GONE[name] then
			replaced[i] = { M.MARK .. ls[i] }
			seenGone[name] = true
			table.insert(rep.chainsOut, name)
		elseif name and M.SHORTEN[name] then
			local s = M.SHORTEN[name]
			local keep = {}
			if s.last then
				local k = table.find(nodes :: { string }, s.last)
				assert(k, "RoadNetwork: " .. name .. " does not pass " .. s.last)
				keep = table.move(nodes :: { string }, 1, k, 1, {})
			else
				local k = table.find(nodes :: { string }, s.first)
				assert(k, "RoadNetwork: " .. name .. " does not pass " .. s.first)
				keep = table.move(nodes :: { string }, k, #(nodes :: { string }), 1, {})
			end
			local q = {}
			for _, n in keep do table.insert(q, '"' .. n .. '"') end
			replaced[i] = { M.MARK .. ls[i], ('\tchain("%s", { %s }, %s)'):format(name, table.concat(q, ", "), opts :: string) .. M.NEW }
			seenShort[name] = true
			table.insert(rep.shortened, ("%s %d -> %d nodes"):format(name, #(nodes :: { string }), #keep))
		end
	end
	for name in M.GONE do assert(seenGone[name], "RoadNetwork: City 2's chain " .. name .. " is not in its block") end
	for name in M.SHORTEN do assert(seenShort[name], "RoadNetwork: City 2's chain " .. name .. " is not in its block") end
	-- the nodes still named: every chain line of the module that stays (the shortened ones as they will be) and the slip rows
	local used = {}
	for i, l in ls do
		local rl = replaced[i]
		local cands = if rl then rl else { l }
		for _, c in cands do
			if string.sub(c, 1, #M.MARK) ~= M.MARK then
				if string.sub(c, -#M.NEW) == M.NEW then c = string.sub(c, 1, #c - #M.NEW) end
				local name, nodes = chainLine(c)
				if name then
					for _, n in nodes :: { string } do used[n] = true end
				end
				local sn = string.match(c, '^%s*{ node = "([^"]+)"')
				if sn then used[sn] = true end
				local st = string.match(c, '^%s*{ node = "[^"]+", street = "([^"]+)"')
				if st then used[st] = true end
				for a, b in string.gmatch(c, 'addEdge%("([^"]+)", "([^"]+)"') do
					used[a] = true
					used[b] = true
				end
			end
		end
	end
	for i = b0, b1 do
		local n = nodeLine(ls[i])
		if n and (M.REDEFINED[n] or not used[n]) then
			replaced[i] = { M.MARK .. ls[i] }
			table.insert(rep.nodesOut, n)
		elseif n then
			rep.kept += 1
		end
	end
	for _, n in { "C2G9800_576", "C2G10250_576" } do
		assert(table.find(rep.nodesOut, n), "RoadNetwork: " .. n .. "'s line is not cut")
	end
	for i, l in ls do
		local rl = replaced[i]
		if rl then
			for _, x in rl do table.insert(out, x) end
		else
			table.insert(out, l)
		end
	end
	local text = table.concat(out, "\n")
	assert(M.netUndo(text) == src, "the cut does not undo to the text it was made from")
	return text, rep
end

function M.netUndo(src: string): string
	local out = {}
	for _, l in lines(src) do
		if string.sub(l, -#M.NEW) == M.NEW then
			continue
		end
		if string.sub(l, 1, #M.MARK + 1) == M.MARK .. "\t" then
			table.insert(out, string.sub(l, #M.MARK + 1))
		else
			table.insert(out, l)
		end
	end
	return table.concat(out, "\n")
end

-- UI/MapData: the buildings line's City 2 piece
local function pieceOf(src: string): (number, number, string)
	local ls = lines(src)
	local start = 1
	for _, l in ls do
		if string.match(l, "^%s*buildings%s*=%s*{") then
			local a = string.find(l, "--[[C2B]]", 1, true)
			local b = string.find(l, "--[[C2E]]", 1, true)
			assert(a and b and b > a, "MapData: the buildings line has no --[[C2B]] .. --[[C2E]] piece")
			local p0 = start + a - 1 + #"--[[C2B]]"
			local p1 = start + b - 2
			return p0, p1, string.sub(src, p0, p1)
		end
		start += #l + 1
	end
	error("MapData: no buildings line")
end

function M.mapPiece(src: string): string
	local _, _, piece = pieceOf(src)
	return piece
end

function M.map(src: string, items: { string }): (string, number)
	local p0, p1, piece = pieceOf(src)
	local new = piece
	for _, it in items do
		local pat = it .. ","
		local a = string.find(new, pat, 1, true)
		assert(a, "MapData: the footprint " .. it .. " is not in City 2's piece")
		assert(not string.find(new, pat, a + 1, true), "MapData: the footprint " .. it .. " is there twice")
		new = string.sub(new, 1, a - 1) .. string.sub(new, a + #pat)
	end
	return string.sub(src, 1, p0 - 1) .. new .. string.sub(src, p1 + 1), #items
end

function M.mapRestore(src: string, piece: string): string
	local p0, p1 = pieceOf(src)
	return string.sub(src, 1, p0 - 1) .. piece .. string.sub(src, p1 + 1)
end

return M
