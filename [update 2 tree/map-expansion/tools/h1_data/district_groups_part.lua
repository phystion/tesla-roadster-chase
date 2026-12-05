	-- THE CHAINS: each row as its lots left to right (mutual neighbour links)
	local chains = {}
	do
		local starts = {}
		for _, l in lots do
			if not (l.left and l.left.right == l) then table.insert(starts, l) end
		end
		table.sort(starts, function(p, q) return p.id < q.id end)
		local seen = {}
		for _, l0 in starts do
			local ch, l = {}, l0
			while l and not seen[l] do
				seen[l] = true
				table.insert(ch, l)
				l = if l.right and l.right.left == l then l.right else nil
			end
			table.insert(chains, ch)
		end
		for _, l in lots do
			if not seen[l] then
				seen[l] = true
				table.insert(chains, { l })
			end
		end
	end
	-- a group's frame and territory
	local function frameOf(g: any)
		local fx, fz = 0, 0
		for _, l in g.lots do fx, fz = fx + l.fx, fz + l.fz end
		fx, fz = nrm(fx, fz)
		local ux, uz = -fz, fx
		local L, R, F, Bk = math.huge, -math.huge, math.huge, -math.huge
		for _, l in g.lots do
			for _, p in l.poly do
				local pu = p[1] * ux + p[2] * uz
				L, R = math.min(L, pu), math.max(R, pu)
			end
			-- the lot's front and back edges' middles, in the group's frame
			local fm = (l.cx + l.fx * l.d / 2) * fx + (l.cz + l.fz * l.d / 2) * fz
			local bm = (l.cx - l.fx * l.d / 2) * fx + (l.cz - l.fz * l.d / 2) * fz
			F, Bk = math.min(F, fm), math.max(Bk, bm)
		end
		local first, last = g.lots[1], g.lots[#g.lots]
		local tL = if first.left then math.min(first.gapL / 2 - 0.25, KP.side) else KP.side
		local tR = if last.right then math.min(last.gapR / 2 - 0.25, KP.side) else KP.side
		g.fx, g.fz, g.ux, g.uz = fx, fz, ux, uz
		g.L, g.R, g.F, g.Bk = L, R, F, Bk
		g.tL, g.tR = math.max(0, tL), math.max(0, tR)
		g.y = first.y
		local st, kind = 0, "chalet"
		for _, l in g.lots do
			st = math.max(st, l.st)
			if l.kind ~= "chalet" then kind = l.kind end
		end
		g.st, g.kind = st, kind
		local ids = {}
		for _, l in g.lots do table.insert(ids, l.id) end
		g.ids = ids
		g.name = ids[1]
		for k = 2, #ids do g.name ..= "_" .. string.sub(ids[k], 2) end
	end
	-- may lots i .. j of a chain be one building: all chalets, each gap at most mergeGap, fronts within mergeFront,
	-- facing within mergeAngle, the whole span at most span2 (two lots) / span3 (three)
	local cosM = math.cos(math.rad(KP.mergeAngle))
	local function runOk(ch: { any }, i: number, j: number): boolean
		if j == i then return true end
		local span = ch[i].w
		for k = i, j - 1 do
			local a, b = ch[k], ch[k + 1]
			if a.kind ~= "chalet" or b.kind ~= "chalet" then return false end
			if a.gapR > KP.mergeGap or math.abs(a.fdR) > KP.mergeFront or a.fx * b.fx + a.fz * b.fz < cosM then return false end
			span += a.gapR + b.w
		end
		if ch[i].fx * ch[j].fx + ch[i].fz * ch[j].fz < cosM then return false end
		return span <= (if j - i == 1 then KP.span2 else KP.span3)
	end
	-- each chain cut into runs of 1 .. maxRun lots: the fewest buildings, then the fewest alone, then the fewest of three
	local function groupsFor(maxRun: number): { any }
		local out = {}
		for _, ch in chains do
			local n = #ch
			local best = {}
			best[n + 1] = { 0, 0, 0, 0 }
			for i = n, 1, -1 do
				local b = nil
				for r = 1, math.min(maxRun, n - i + 1) do
					if runOk(ch, i, i + r - 1) then
						local nx = best[i + r]
						local c = { nx[1] + 1, nx[2] + (if r == 1 then 1 else 0), nx[3] + (if r == 3 then 1 else 0), r }
						if not b or c[1] < b[1] or (c[1] == b[1] and (c[2] < b[2] or (c[2] == b[2] and c[3] < b[3]))) then b = c end
					end
				end
				best[i] = b
			end
			local i = 1
			while i <= n do
				local r = best[i][4]
				local g = { lots = {} }
				for k = i, i + r - 1 do table.insert(g.lots, ch[k]) end
				table.insert(out, g)
				i += r
			end
		end
		for _, g in out do frameOf(g) end
		table.sort(out, function(p, q) return p.ids[1] < q.ids[1] end)
		return out
	end
