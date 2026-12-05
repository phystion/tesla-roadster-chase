-- p1_engine_check.lua (coordinator, 2026-11-24): the pushed Shared/Peds run in the real engine, EDIT mode, read only:
-- a real traffic plan, group 0, then every city grown with the client's slice; each build's wall time, the longest
-- slice, the Lua heap; every ped asked where it is at 12 moments; and the REAL MAP under every ped (a ray down): how
-- far its feet's level is from what stands there. Modules are required from a CLONE of ReplicatedStorage.Shared (a
-- require in edit mode caches). Result: stage_readback\P1_engine.lua. State: _G.P1E.
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local state = { finished = false }
_G.P1E = state
task.spawn(function()
	local out = {}
	local function say(s: string)
		table.insert(out, s)
	end
	local tmp = Instance.new("Folder")
	tmp.Name = "P1EngineCheckTmp"
	tmp.Parent = game:GetService("ServerStorage")
	local ok, err = pcall(function()
		local Shared = RS.Shared:Clone()
		Shared.Parent = tmp
		local RN = require(Shared.RoadNetwork)
		local Traffic = require(Shared.Traffic)
		local PedConfig = require(Shared.PedConfig)
		local PedWalks = require(Shared.PedWalks)
		local Peds = require(Shared.Peds)
		local c0 = os.clock()
		local wire = Traffic.build(RN)
		local tplan = Traffic.inflate(RN, wire)
		say(("traffic plan built + inflated in %.2f s wall"):format(os.clock() - c0))
		local heap0 = gcinfo()
		c0 = os.clock()
		local plan = Peds.build(RN, tplan)
		say(("group 0 (Downtown + Uptown): %d peds, %.2f s wall, heap +%d KB"):format(plan.n or #plan.peds, os.clock() - c0, gcinfo() - heap0))
		local n0 = #plan.peds
		-- every city, one at a time, with the client's slice
		local cam = Vector3.new(0, 0, 0)
		local guard = 0
		while guard < 40 do
			guard += 1
			local row = Peds.pending(plan, cam, nil)
			if not row then
				break
			end
			local before = #plan.peds
			local h = gcinfo()
			Peds.slices.longest, Peds.slices.over1ms, Peds.slices.where = 0, 0, ""
			local t = os.clock()
			local frames = 0
			local conn = game:GetService("RunService").Heartbeat:Connect(function()
				frames += 1
			end)
			local okG, eG = pcall(Peds.grow, plan, RN, tplan, cam, nil, PedConfig.Walks.ClientSlice)
			conn:Disconnect()
			say(("city %s (id %s): %s, +%d peds, %.2f s wall over %d frames, longest slice %.2f ms at '%s', slices over 1 ms: %d, heap +%d KB"):format(
				tostring(row.name or row.city or row.id), tostring(row.id), if okG then "built" else ("ERROR " .. tostring(eG)), #plan.peds - before, os.clock() - t, frames,
				Peds.slices.longest * 1000, tostring(Peds.slices.where), Peds.slices.over1ms, gcinfo() - h))
			if not okG then
				break
			end
		end
		say(("in all %d peds (%d of the cities), heap +%d KB since before group 0"):format(#plan.peds, #plan.peds - n0, gcinfo() - heap0))
		-- where every ped is at 12 moments, and the real map under it
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
		local T0 = 1795000000.37
		local errs, asked = 0, 0
		local firstErr = nil
		local byGroup: { [string]: any } = {}
		local count = 0
		for _, ped in plan.peds do
			local g = Peds.groupOf(ped.id)
			local key = if g == "core" then "core" elseif type(g) == "table" then tostring(g.name or g.city or g.id) else "?"
			local b = byGroup[key]
			if not b then
				b = { n = 0, rays = 0, miss = 0, within = 0, worstUp = 0, worstDown = 0, sum = 0, onWalk = 0, names = {} }
				byGroup[key] = b
			end
			b.n += 1
			for k = 0, 11 do
				asked += 1
				local okA, pos, dir, mode = pcall(Peds.at, plan, ped, T0 + k * 97.3 + (ped.id % 13))
				if not okA then
					errs += 1
					firstErr = firstErr or (key .. " ped " .. ped.id .. ": " .. tostring(pos))
				elseif k % 4 == 0 then
					-- the map under it: from 6 over its level, 40 down
					local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
					b.rays += 1
					if not hit then
						b.miss += 1
					else
						local d = hit.Position.Y - pos.Y -- what stands there against the ped's own level
						b.sum += d
						if math.abs(d) <= 1.6 then
							b.within += 1
						end
						b.worstUp = math.max(b.worstUp, d)
						b.worstDown = math.min(b.worstDown, d)
						local nm = string.lower(hit.Instance.Name)
						if string.find(nm, "walk") or string.find(nm, "pav") or string.find(nm, "kerb") or string.find(nm, "curb") then
							b.onWalk += 1
						else
							b.names[hit.Instance.Name] = (b.names[hit.Instance.Name] or 0) + 1
						end
					end
				end
			end
			count += 1
			if count % 40 == 0 then
				task.wait()
			end
		end
		say(("Peds.at asked %d times: %d errors%s"):format(asked, errs, if firstErr then " (first: " .. firstErr .. ")" else ""))
		say("the real map under each ped at 3 moments (what a ray meets against the ped's own level; a sidewalk's top is 0.4 .. 1 over the road level it walks at):")
		for key, b in byGroup do
			local t = {}
			for nm, c in b.names do
				table.insert(t, { nm, c })
			end
			table.sort(t, function(a, c)
				return a[2] > c[2]
			end)
			local s = {}
			for i = 1, math.min(#t, 6) do
				table.insert(s, t[i][1] .. " " .. t[i][2])
			end
			say(("  %s: %d peds, %d rays, %d met nothing, %d within 1.6 (%.1f %%), mean %.2f, highest thing %.2f over, lowest %.2f under; on a part named walk / paving / kerb: %d; else: %s"):format(
				key, b.n, b.rays, b.miss, b.within, 100 * b.within / math.max(1, b.rays - b.miss), b.sum / math.max(1, b.rays - b.miss), b.worstUp, b.worstDown, b.onWalk, table.concat(s, ", ")))
		end
		-- a pick in a city
		local okN, near = pcall(Peds.near, plan, Vector3.new(-13856, 2, -1608), 240, T0, PedConfig.Walks.PickLaps)
		say("Peds.near at Neon Harbor's bank, 240 studs: " .. (if okN then tostring(#near) .. " peds" else "ERROR " .. tostring(near)))
	end)
	if not ok then
		say("ERROR " .. tostring(err))
	end
	tmp:Destroy()
	state.text = table.concat(out, "\n")
	state.finished = true
	pcall(function()
		HttpService:PostAsync("http://127.0.0.1:58763/save/P1_engine", state.text, Enum.HttpContentType.TextPlain, false)
	end)
end)
return "started"
