-- fixes/stage_halo_robbery/build/s4_grid.lua (contract S4b, 2026-11-25): THE GRID MEASURE FOR AFTER (Halo City's bank, two
-- shops and the part diet). READ ONLY, edit mode: nothing is made, changed or selected. Runs as a task.spawn (sliced: a wait
-- every SLICE steps, so a play test in the same Studio does not hitch); its result is in _G.S4_GRID (state .running, then
-- .text and the numbers) and is POSTed as text to the read-back receiver: http://127.0.0.1:58763/save/S4b_grid_after
-- (stage_readback\S4b_grid_after.lua).
-- What it counts, as the coordinator's measures did (reports\S4_measured_in_studio.txt; stage_readback\S4b_measure.lua):
-- every BasePart under the workspace and every Light (at its part, or its Attachment's world place) whose place lies within
-- 1,024 studs FLAT of a point. The points:
--   the 128 grid of phase 1: x 11540 .. 12436 step 128, z -5048 .. -4152 step 128 (64 points)
--   the 32 grid of today's measure: x 11668 .. 11924 step 32, z -4792 .. -4536 step 32 (81 points)
-- It writes: each grid (parts/lights, and parts against the measure: + or -), THE WORST POINT of each, EVERY POINT OVER
-- 12,500 parts, and EVERY POINT WHOSE LIGHTS ARE OVER 165 AND MORE THAN THE MEASURE HAD THERE (the light rule: no point
-- over 165 before may rise). A client-made lamp is not in the place: it is not counted here (it is made near its place
-- only; reports\S4.md has its count). Run (edit mode; no lock needed: it writes nothing):
--   loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_halo_robbery/build/s4_grid.lua", true), "=s4_grid")()
--   then poll _G.S4_GRID.running (false = done), read _G.S4_GRID.text
local HttpService = game:GetService("HttpService")
local REACH = 1024
local CAP_PARTS, CAP_LIGHTS = 12500, 165
local SLICE = 150000
-- THE MEASURES BEFORE (the coordinator's, 2026-11-24 ~22:1xZ and 2026-11-25): [x] = { { parts, lights } a column }
local G128 = { x0 = 11540, z0 = -5048, step = 128, nx = 8, nz = 8, before = {
	[11540] = { { 8512, 158 }, { 9151, 171 }, { 9762, 185 }, { 10260, 186 }, { 10494, 192 }, { 10902, 185 }, { 10647, 179 }, { 10260, 171 } },
	[11668] = { { 8529, 149 }, { 9184, 160 }, { 10450, 171 }, { 11614, 174 }, { 11879, 178 }, { 11851, 175 }, { 11173, 166 }, { 10540, 158 } },
	[11796] = { { 8450, 137 }, { 9370, 148 }, { 11490, 157 }, { 12561, 165 }, { 12096, 160 }, { 11603, 159 }, { 11151, 151 }, { 10389, 150 } },
	[11924] = { { 8433, 133 }, { 9977, 141 }, { 11808, 147 }, { 12201, 149 }, { 11821, 151 }, { 11342, 148 }, { 10828, 141 }, { 10248, 147 } },
	[12052] = { { 8575, 122 }, { 9800, 132 }, { 11418, 138 }, { 11708, 136 }, { 11493, 136 }, { 11011, 132 }, { 10561, 133 }, { 9901, 130 } },
	[12180] = { { 8432, 111 }, { 9633, 122 }, { 10851, 122 }, { 11177, 121 }, { 11130, 117 }, { 10661, 120 }, { 10281, 123 }, { 9637, 118 } },
	[12308] = { { 8261, 97 }, { 9438, 103 }, { 10295, 102 }, { 10678, 106 }, { 10717, 104 }, { 10260, 103 }, { 9830, 103 }, { 9264, 103 } },
	[12436] = { { 8054, 80 }, { 9062, 87 }, { 9663, 88 }, { 10157, 91 }, { 10337, 91 }, { 9865, 90 }, { 9451, 86 }, { 8919, 84 } },
} }
local G32 = { x0 = 11668, z0 = -4792, step = 32, nx = 9, nz = 9, before = {
	[11668] = { { 10450, 171 }, { 10778, 171 }, { 11079, 174 }, { 11309, 174 }, { 11614, 174 }, { 11643, 174 }, { 11656, 177 }, { 11752, 175 }, { 11879, 178 } },
	[11700] = { { 10653, 168 }, { 11107, 170 }, { 11523, 171 }, { 11776, 168 }, { 11805, 170 }, { 11864, 172 }, { 12007, 172 }, { 12071, 170 }, { 12037, 172 } },
	[11732] = { { 10902, 163 }, { 11420, 164 }, { 11781, 166 }, { 11954, 168 }, { 12070, 170 }, { 12273, 167 }, { 12306, 166 }, { 12233, 170 }, { 12133, 167 } },
	[11764] = { { 11218, 159 }, { 11610, 163 }, { 11920, 165 }, { 12137, 167 }, { 12467, 169 }, { 12495, 166 }, { 12365, 163 }, { 12292, 164 }, { 12145, 164 } },
	[11796] = { { 11490, 157 }, { 11737, 159 }, { 11975, 158 }, { 12344, 160 }, { 12561, 165 }, { 12549, 164 }, { 12338, 160 }, { 12244, 160 }, { 12096, 160 } },
	[11828] = { { 11583, 150 }, { 11776, 155 }, { 12163, 156 }, { 12326, 157 }, { 12503, 159 }, { 12472, 162 }, { 12362, 159 }, { 12214, 156 }, { 12072, 159 } },
	[11860] = { { 11602, 150 }, { 11915, 153 }, { 12233, 158 }, { 12290, 160 }, { 12383, 155 }, { 12401, 157 }, { 12330, 156 }, { 12160, 157 }, { 11987, 157 } },
	[11892] = { { 11732, 149 }, { 11970, 147 }, { 12115, 151 }, { 12268, 155 }, { 12309, 155 }, { 12224, 157 }, { 12186, 155 }, { 12075, 151 }, { 11857, 151 } },
	[11924] = { { 11808, 147 }, { 11951, 147 }, { 12095, 146 }, { 12175, 152 }, { 12201, 149 }, { 12105, 148 }, { 12075, 151 }, { 12009, 152 }, { 11821, 151 } },
} }

local state = { running = true, text = "", worst128 = nil, worst32 = nil, over = {}, lightsUp = {} }
_G.S4_GRID = state

local function post(name: string, text: string)
	pcall(function()
		HttpService:PostAsync("http://127.0.0.1:58763/save/" .. name, text, Enum.HttpContentType.TextPlain, false)
	end)
end

task.spawn(function()
	local ok, err = pcall(function()
		-- every part and light whose place can be within REACH of a point of either grid, once
		local X0, X1 = G128.x0 - REACH, G128.x0 + (G128.nx - 1) * G128.step + REACH
		local Z0, Z1 = G128.z0 - REACH, G128.z0 + (G128.nz - 1) * G128.step + REACH
		local px, pz, lx, lz = {}, {}, {}, {}
		local steps = 0
		for _, d in workspace:GetDescendants() do
			steps += 1
			if steps % SLICE == 0 then task.wait() end
			local pos: Vector3? = nil
			local light = false
			if d:IsA("BasePart") then
				pos = d.Position
			elseif d:IsA("Light") then
				light = true
				local p = d.Parent
				if p and p:IsA("BasePart") then
					pos = p.Position
				elseif p and p:IsA("Attachment") then
					pos = p.WorldPosition
				end
			end
			if pos and pos.X >= X0 and pos.X <= X1 and pos.Z >= Z0 and pos.Z <= Z1 then
				if light then
					table.insert(lx, pos.X)
					table.insert(lz, pos.Z)
				else
					table.insert(px, pos.X)
					table.insert(pz, pos.Z)
				end
			end
		end
		local R2 = REACH * REACH
		local function countAt(x: number, z: number): (number, number)
			local np, nl = 0, 0
			for i = 1, #px do
				local dx, dz = px[i] - x, pz[i] - z
				if dx * dx + dz * dz <= R2 then np += 1 end
				steps += 1
				if steps % SLICE == 0 then task.wait() end
			end
			for i = 1, #lx do
				local dx, dz = lx[i] - x, lz[i] - z
				if dx * dx + dz * dz <= R2 then nl += 1 end
			end
			return np, nl
		end
		local lines = { string.format("S4b GRID AFTER (s4_grid.lua): %d parts and %d lights in the box x %d .. %d, z %d .. %d; within %d flat of each point", #px, #lx, X0, X1, Z0, Z1, REACH) }
		for _, G in { { "128", G128 }, { "32", G32 } } do
			local name, g = G[1], G[2]
			local worst = { parts = -1 }
			table.insert(lines, string.format("GRID %s: rows x, columns z %d .. %d step %d: parts/lights now (parts against the measure)", name, g.z0, g.z0 + (g.nz - 1) * g.step, g.step))
			for ix = 0, g.nx - 1 do
				local x = g.x0 + ix * g.step
				local row = {}
				for iz = 0, g.nz - 1 do
					local z = g.z0 + iz * g.step
					local np, nl = countAt(x, z)
					local b = g.before[x] and g.before[x][iz + 1]
					local dp = if b then np - b[1] else 0
					table.insert(row, string.format("%d/%d(%+d)", np, nl, dp))
					if np > worst.parts then worst = { parts = np, lights = nl, x = x, z = z } end
					if np > CAP_PARTS then table.insert(state.over, { grid = name, x = x, z = z, parts = np }) end
					if b and nl > CAP_LIGHTS and nl > b[2] then table.insert(state.lightsUp, { grid = name, x = x, z = z, lights = nl, before = b[2] }) end
				end
				table.insert(lines, string.format("  %d: %s", x, table.concat(row, " ")))
			end
			table.insert(lines, string.format("WORST on the %s grid: %d parts / %d lights at (%d, %d)", name, worst.parts, worst.lights, worst.x, worst.z))
			if name == "128" then state.worst128 = worst else state.worst32 = worst end
		end
		table.insert(lines, string.format("POINTS OVER %d PARTS: %d%s", CAP_PARTS, #state.over, (function()
			local t = {}
			for _, o in state.over do table.insert(t, string.format(" (%d, %d) %d [%s]", o.x, o.z, o.parts, o.grid)) end
			return table.concat(t, ",")
		end)()))
		table.insert(lines, string.format("POINTS OVER %d LIGHTS AND MORE THAN THE MEASURE: %d%s", CAP_LIGHTS, #state.lightsUp, (function()
			local t = {}
			for _, o in state.lightsUp do table.insert(t, string.format(" (%d, %d) %d was %d [%s]", o.x, o.z, o.lights, o.before, o.grid)) end
			return table.concat(t, ",")
		end)()))
		state.text = table.concat(lines, "\n")
	end)
	if not ok then
		state.text = "ERROR " .. tostring(err)
	end
	state.running = false
	post("S4b_grid_after", state.text)
end)
return "s4_grid started: poll _G.S4_GRID.running, read _G.S4_GRID.text (also POSTed to stage_readback\\S4b_grid_after.lua)"
