-- p1_trunk_scan.lua (coordinator, 2026-11-24): THE TRUE TRUNK of every tree of the new land (edit mode, read only).
-- A kerb tree's "Trunk" MeshPart's box is up to 16 across (it holds the branches), its trunk at body height about 3:
-- a ped test by the box left Summit City no walking band (393 people -> 123). For each visible part named Trunk
-- outside the old map's box: at 2.5 and at 5 studs over its own base, parallel rays every 0.5 across its box along X
-- and along Z (against that part only): the solid's extent there -> a centre and a half-width each way.
-- Output: stage_readback\P1_trunks.lua (+ _2 ..), tab-separated: path, parent, x, y(base), z (the part's own), then for
-- each height: hits, cx, cz, hx (half extent along x), hz; "0" hits = nothing solid at that height (branches only
-- higher up, or no collision there). State: _G.P1T.
local HttpService = game:GetService("HttpService")
local state = { finished = false }
_G.P1T = state
task.spawn(function()
	local ok, err = pcall(function()
		local rows = { "path\tparent\tx\tbase\tz\tsx\tsy\tsz\th1\tn1\tcx1\tcz1\thx1\thz1\th2\tn2\tcx2\tcz2\thx2\thz2" }
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		local n = 0
		local function scan(part: BasePart, y: number): (number, number, number, number, number)
			rp.FilterDescendantsInstances = { part }
			local cf, size = part.CFrame, part.Size
			-- the part's world box (trees stand upright or lean a little: use a generous square)
			local half = math.max(size.X, size.Z) / 2 + 1
			local px, pz = cf.X, cf.Z
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			local hits = 0
			local o = -half
			while o <= half do
				-- along +X and -X at z = pz + o
				local a = workspace:Raycast(Vector3.new(px - half - 1, y, pz + o), Vector3.new(2 * half + 2, 0, 0), rp)
				if a then
					local b = workspace:Raycast(Vector3.new(px + half + 1, y, pz + o), Vector3.new(-2 * half - 2, 0, 0), rp)
					hits += 1
					x0 = math.min(x0, a.Position.X)
					x1 = math.max(x1, if b then b.Position.X else a.Position.X)
					z0, z1 = math.min(z0, pz + o), math.max(z1, pz + o)
				end
				-- along +Z and -Z at x = px + o
				local c = workspace:Raycast(Vector3.new(px + o, y, pz - half - 1), Vector3.new(0, 0, 2 * half + 2), rp)
				if c then
					local d = workspace:Raycast(Vector3.new(px + o, y, pz + half + 1), Vector3.new(0, 0, -2 * half - 2), rp)
					hits += 1
					z0 = math.min(z0, c.Position.Z)
					z1 = math.max(z1, if d then d.Position.Z else c.Position.Z)
					x0, x1 = math.min(x0, px + o), math.max(x1, px + o)
				end
				o += 0.5
			end
			if hits == 0 then
				return 0, 0, 0, 0, 0
			end
			return hits, (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
		end
		local kinds: { [string]: any } = {}
		for _, d in workspace.Map:GetDescendants() do
			n += 1
			if n % 3000 == 0 then
				task.wait()
			end
			if d:IsA("BasePart") and d.Name == "Trunk" and d.Transparency < 0.95 then
				local p = d.Position
				if not (p.X > -2600 and p.X < 3200 and p.Z > -1400 and p.Z < 3400) then
					local base = p.Y - d.Size.Y / 2
					local n1, cx1, cz1, hx1, hz1 = scan(d, base + 2.5)
					local n2, cx2, cz2, hx2, hz2 = scan(d, base + 5)
					local par = d.Parent and d.Parent.Name or "?"
					table.insert(rows, string.format("%s\t%s\t%.2f\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t2.5\t%d\t%.2f\t%.2f\t%.2f\t%.2f\t5\t%d\t%.2f\t%.2f\t%.2f\t%.2f",
						(string.gsub(d.Parent:GetFullName(), "^Workspace%.Map%.", "")), par, p.X, base, p.Z, d.Size.X, d.Size.Y, d.Size.Z, n1, cx1, cz1, hx1, hz1, n2, cx2, cz2, hx2, hz2))
					local k = kinds[par]
					if not k then
						k = { n = 0, none = 0, sum = 0, max = 0 }
						kinds[par] = k
					end
					k.n += 1
					local r = math.max(hx1, hz1, hx2, hz2)
					if n1 == 0 and n2 == 0 then
						k.none += 1
					end
					k.sum += r
					k.max = math.max(k.max, r)
					if #rows % 150 == 0 then
						task.wait()
					end
				end
			end
		end
		local text = table.concat(rows, "\n")
		local i, k = 1, 0
		while i <= #text do
			local j = math.min(#text, i + 800000)
			if j < #text then
				local cut = string.find(string.sub(text, i, j), "\n[^\n]*$")
				if cut then
					j = i + cut - 1
				end
			end
			k += 1
			HttpService:PostAsync("http://127.0.0.1:58763/save/P1_trunks" .. (k > 1 and ("_" .. k) or ""), string.sub(text, i, j), Enum.HttpContentType.TextPlain, false)
			i = j + 1
		end
		local t = { (#rows - 1) .. " trunks in " .. k .. " file(s). By tree kind: count, with nothing solid at 2.5 or 5, mean and largest half extent of the solid:" }
		for name, v in kinds do
			table.insert(t, string.format("  %s: %d, %d, %.2f, %.2f", name, v.n, v.none, v.sum / math.max(1, v.n), v.max))
		end
		state.text = table.concat(t, "\n")
	end)
	if not ok then
		state.text = "ERROR " .. tostring(err)
	end
	state.finished = true
	pcall(function()
		HttpService:PostAsync("http://127.0.0.1:58763/save/P1_trunks_done", state.text, Enum.HttpContentType.TextPlain, false)
	end)
end)
return "started"
