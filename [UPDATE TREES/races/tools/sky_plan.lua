-- tools/sky_plan.lua (sky agent): resolve tracks from src through the harness, return JSON for sky_plot.py.
--   loadstring(HS:GetAsync(BASE .. "tools/sky_plan.lua", true))()({ "SkyLoop", ... })
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

local function r1(x: number): number
	return math.floor(x * 10 + 0.5) / 10
end
local function r3(x: number): number
	return math.floor(x * 1000 + 0.5) / 1000
end

return function(ids: { string }, opts: any?)
	local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	local TK = H.load("ReplicatedStorage/Shared/Race/TrackKit")
	local out = {}
	for _, id in ids do
		local ok, err = pcall(function()
			local track = H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
			TK.clearCache(id)
			local t0 = os.clock()
			local R = TK.resolve(track)
			local ms = (os.clock() - t0) * 1000
			local I = TK.internal(track)
			local sp = I.sp
			local pts = {}
			for _, a in sp.stations do
				table.insert(pts, { r1(a.p.X), r1(a.p.Z), r1(a.p.Y), a.w, a.q, r3(a.r.X), r3(a.r.Z), a.bl and 1 or 0, a.br and 1 or 0 })
			end
			local cps = {}
			for _, c in R.cps do
				table.insert(cps, { r1(c.cf.X), r1(c.cf.Z), r1(c.cf.Y), r1(c.cf.LookVector.X), r1(c.cf.LookVector.Z), c.size.X, r1(c.s or 0) })
			end
			local grid = {}
			for _, g in R.grid do
				table.insert(grid, { r1(g.X), r1(g.Z) })
			end
			local feats = {}
			for _, f in R.features do
				if f.kind ~= "Platform" then
					local p = if f.cf then f.cf.Position else f.a
					table.insert(feats, { f.kind, r1(p.X), r1(p.Z), r1(p.Y), f.cf and r1(f.cf.LookVector.X) or 0, f.cf and r1(f.cf.LookVector.Z) or 0, f.len or (f.size and f.size.Z) or f.r or 0, f.side or 0 })
				end
			end
			local pads = {}
			for _, pd in I.pads do
				table.insert(pads, { pd[1], pd[2], pd[3], pd[4], pd[5] })
			end
			out[id] = {
				ms = r1(ms), length = r1(R.length), laps = R.laps, killY = R.killY, pts = pts, cps = cps, grid = grid,
				feats = feats, pads = pads, closeError = sp.closeError, headingError = sp.headingError, close = sp.close,
				bmin = { r1(R.bounds.min.X), r1(R.bounds.min.Y), r1(R.bounds.min.Z) },
				bmax = { r1(R.bounds.max.X), r1(R.bounds.max.Y), r1(R.bounds.max.Z) },
			}
		end)
		if not ok then
			out[id] = { error = tostring(err) }
		end
	end
	local json = HS:JSONEncode(out)
	if opts and opts.post then
		pcall(function()
			HS:PostAsync("http://127.0.0.1:58763/" .. opts.post, json)
		end)
	end
	return json
end
