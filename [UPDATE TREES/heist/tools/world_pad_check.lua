-- world_pad_check.lua (heist copy, WORLD agent; edit mode, READ-ONLY): every checkpoint pad of Places (v5:
-- Courses[id].pads, Climbs[id].pads) checked the way MissionService puts a car on it after a fall: at each spot it
-- tries (Rules.padGround at the centre, then +-25 % along and across: MissionService PAD_TRY) the REAL spawn guard
-- runs (VehicleService's own blockedAt / covered, their source read from the script in this Studio and run here
-- with stand-ins for its upvalues: nothing is required, nothing in the place changes). Per pad:
--   floor   what a ray down from the spot finds (the deck / the roof / the ground), and how far off the pad's top
--   guard   blockedAt (the 8 x 5 x 17 footprint from 0.8 up, the low box, 8 studs of free path ahead) and covered
--           (anything solid within 70 overhead) at the centre; how many of the 5 spots are clear
--   people  the nearest person's spot (Places.Spots), 3D; flagged under 10
--   props   any of our dressing (Map.Missions props) over the pad's footprint
-- Run:  local HS = game:GetService("HttpService")
--       return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/world_pad_check.lua", true))()()
return function(opts: any?): string
	opts = opts or {}
	assert(game.Name == "heist.rbxl", "heist only")
	local SS = game:GetService("ServerStorage")
	local RS = game:GetService("ReplicatedStorage")
	local SSS = game:GetService("ServerScriptService")

	local function fresh(m: Instance): any
		local c = m:Clone()
		c.Parent = SS
		local ok, v = pcall(require, c)
		c:Destroy()
		assert(ok, "require failed: " .. tostring(v))
		return v
	end
	local P = fresh(RS.Shared.Missions.Places)
	local missions = RS.Shared.Missions:Clone()
	missions.Parent = SS
	local okR, Rules = pcall(require, missions:FindFirstChild("Rules"))
	missions:Destroy()
	assert(okR, "Rules failed: " .. tostring(Rules))

	-- the guard: VehicleService's own code, from groundParams to covered
	local vs = SSS.Services.VehicleService.Source
	local a = string.find(vs, "local function groundParams", 1, true)
	local b0 = string.find(vs, "local FOOT = ", 1, true)
	local b = string.find(vs, "VehicleService.covered = covered", 1, true)
	assert(a and b0 and b, "VehicleService's guard code not found")
	local chunk = string.sub(vs, math.min(a, b0), b + #"VehicleService.covered = covered")
	local prelude = [[
local Players, CollectionService, CarPhysics, folder, VehicleService = ...
]]
	local fn = assert(loadstring(prelude .. chunk .. "\nreturn blockedAt, covered", "=VehicleServiceGuard"))
	local function flat(v: Vector3): Vector3
		local f = Vector3.new(v.X, 0, v.Z)
		if f.Magnitude < 1e-4 then
			return Vector3.new(0, 0, -1)
		end
		return f.Unit
	end
	local blockedAt, covered = fn(game:GetService("Players"), game:GetService("CollectionService"), { flat = flat },
		workspace:FindFirstChild("Cars"), {})

	-- MissionService PAD_TRY (centre first, then a little in each way)
	local TRY = { Vector3.zero, Vector3.new(0, 0, -0.25), Vector3.new(0, 0, 0.25), Vector3.new(0.25, 0, 0), Vector3.new(-0.25, 0, 0) }

	local root = workspace.Map:FindFirstChild("Missions")
	local props = {}
	if root then
		for _, d in root:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("WorldProp") then
				table.insert(props, d)
			end
		end
	end
	local rayP = RaycastParams.new()
	rayP.FilterType = Enum.RaycastFilterType.Exclude
	rayP.FilterDescendantsInstances = { workspace:FindFirstChild("Cars") }
	rayP.RespectCanCollide = true

	local function short(inst: Instance?): string
		if not inst then
			return "-"
		end
		return (string.gsub(inst:GetFullName(), "^Workspace%.Map%.", ""))
	end

	local out = {}
	local problems = 0
	local function run(label: string, list: { any }, from: number)
		table.insert(out, label .. ":")
		for i, pad in list do
			local g0 = Rules.padGround(pad)
			local fl = workspace:Raycast(g0.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), rayP)
			local floorTxt = if fl then string.format("%s at %+.2f", short(fl.Instance), fl.Position.Y - g0.Position.Y) else "NO FLOOR"
			local hit = blockedAt(g0, nil)
			local cov = covered(g0.Position, nil)
			local clear = 0
			for _, k in TRY do
				local g = Rules.padGround(pad, Vector3.new(k.X * pad.size.X, 0, k.Z * pad.size.Z))
				if not blockedAt(g, nil) and not covered(g.Position, nil) then
					clear += 1
				end
			end
			local near, who = math.huge, "-"
			for id, s in P.Spots do
				local d = (s.cf.Position - g0.Position).Magnitude
				if d < near then
					near, who = d, id
				end
			end
			local dressed = {}
			for _, m in props do
				local lp = pad.cf:PointToObjectSpace(m:GetPivot().Position)
				if math.abs(lp.X) <= pad.size.X / 2 + 2 and math.abs(lp.Z) <= pad.size.Z / 2 + 2 and lp.Y > -2 and lp.Y < 12 then
					table.insert(dressed, m.Name)
				end
			end
			local target = i >= from
			local bad = target and (hit ~= nil or cov or not fl or math.abs(fl.Position.Y - g0.Position.Y) > 0.6 or near < 10)
			if bad then
				problems += 1
			end
			table.insert(out, string.format("  %2d %-6s %s top %.2f | floor %s | blockedAt %s | covered %s | clear %d/5 | nearest %s %.1f%s%s",
				i, tostring(pad.id or "?"), if target then "respawn" else "start  ", g0.Position.Y, floorTxt, short(hit), tostring(cov), clear,
				who, near, if #dressed > 0 then " | props " .. table.concat(dressed, ", ") else "", if bad then "  <<< PROBLEM" else ""))
		end
	end
	for id, c in P.Courses do
		if c.pads then
			run("Courses." .. id, c.pads, 1)
		end
	end
	for id, c in (P.Climbs or {}) :: any do
		run("Climbs." .. id .. " (missions " .. table.concat(c.missions, ", ") .. ")", c.pads, 2)
	end
	table.insert(out, string.format("%d problem(s)", problems))
	return table.concat(out, "\n")
end
