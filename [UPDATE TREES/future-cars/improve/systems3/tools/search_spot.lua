-- systems3 (SCREEN 2026-11-24): a brute search for ANY place a 1.1-wide centre screen could stand in a template car's cabin, read-only,
-- LOCAL COPY cars2 only (needs measure_lib.lua's _G.S3M). _G.S3_SEARCH = { car = "<row id>", eye = Vector3, x = { from, to, step },
-- y = { .. }, z = { .. }, width = 1.1 }. A candidate = a display centre on the grid, turned to face the eye (yaw to it, +-20 degrees),
-- leaned back 0 / 20 / 40 / 60 degrees. It counts only when, by rays on the template's real meshes:
--   a) the display's centre and four corners are seen from the eye;
--   b) all four corners lie inside the rest camera's picture as far as the Roadster's own do (reach <= 1.20 at 16:9, pitch -5);
--   c) nothing of the car stands within 0.10 in front of the bezel's face (9 points), and no surface passes through the bezel's back
--      rectangle (its four edges and two diagonals cast as segments);
--   d) the bezel's rim hides no road or sky: the sight line through each of 8 rim points ends on the car;
--   e) it has something to sit on: the car within 0.6 behind the bezel's middle;
--   f) it is read within 45 degrees of its normal.
-- Returns how many candidates passed each test in turn and the best few that passed all.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
local M = _G.S3M
local A = _G.S3_SEARCH
local BK = require(game:GetService("ReplicatedStorage").Shared.BodyKits)
local row = BK.Rows[A.car]
local T = M.load(row.template, row.folder)
local names = M.names(T, false)
local eye = A.eye
local w = A.width or 1.1
local h = w * 387 / 800
local V3 = Vector3.new
local function blocked(a, b)
	local pt = M.cast(T, names, a, b - a)
	return pt ~= nil
end
local function seen(p)
	local to = p - eye
	local pt, _, dist = M.cast(T, names, eye, to)
	return not (pt and dist < to.Magnitude - 0.01)
end
local stage = { grid = 0, centre = 0, corners = 0, picture = 0, clear = 0, road = 0, seat = 0, angle = 0 }
local good = {}
local t0 = os.clock()
for x = A.x[1], A.x[2] + 1e-6, A.x[3] do
	for y = A.y[1], A.y[2] + 1e-6, A.y[3] do
		for z = A.z[1], A.z[2] + 1e-6, A.z[3] do
			local at = V3(x, y, z)
			local face = math.deg(math.atan2(eye.X - x, eye.Z - z)) -- the yaw (about +Y) that turns +Z toward the eye
			if not seen(at) then
				stage.grid += 12
				continue
			end
			for _, dyaw in { 0, -20, 20 } do
				for _, tilt in { 0, 20, 40, 60 } do
					stage.grid += 1
					stage.centre += 1
					local cf = CFrame.new(at) * CFrame.Angles(0, math.rad(face + dyaw), 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
					local corners = { cf * V3(-w / 2, h / 2, 0.02), cf * V3(w / 2, h / 2, 0.02), cf * V3(-w / 2, -h / 2, 0.02), cf * V3(w / 2, -h / 2, 0.02) }
					local ok = true
					for _, c in corners do
						if not seen(c) then ok = false break end
					end
					if not ok then continue end
					stage.corners += 1
					local reach = 0
					for _, c in corners do
						local _, _, nx, ny, front = M.inView(eye, c, 16 / 9)
						reach = math.max(reach, math.abs(nx), math.abs(ny))
						if not front then reach = 99 end
					end
					if reach > 1.20 then continue end
					stage.picture += 1
					local bw, bh = w / 2 + 0.04, h / 2 + 0.04
					for i = -1, 1 do
						for j = -1, 1 do
							local p = cf * V3(i * bw, j * bh, 0.1)
							if blocked(p, cf * V3(i * bw, j * bh, -0.002)) then ok = false end
						end
					end
					local b = { cf * V3(-bw, bh, -0.054), cf * V3(bw, bh, -0.054), cf * V3(bw, -bh, -0.054), cf * V3(-bw, -bh, -0.054) }
					for k = 1, 4 do
						if blocked(b[k], b[k % 4 + 1]) then ok = false end
					end
					if blocked(b[1], b[3]) or blocked(b[2], b[4]) then ok = false end
					if not ok then continue end
					stage.clear += 1
					for i = -1, 1 do
						for j = -1, 1 do
							if not (i == 0 and j == 0) then
								local p = cf * V3(i * bw, j * bh, -0.002)
								if not M.cast(T, names, eye, (p - eye).Unit * 60) then ok = false end
							end
						end
					end
					if not ok then continue end
					stage.road += 1
					local _, _, gap = M.cast(T, names, cf * V3(0, 0, -0.054), cf.ZVector * -0.6)
					if gap == math.huge then continue end
					stage.seat += 1
					local off = math.deg(math.acos(math.clamp(cf.ZVector:Dot((eye - at).Unit), -1, 1)))
					if off > 45 then continue end
					stage.angle += 1
					good[#good + 1] = { at = at, yaw = -(face + dyaw), tilt = tilt, reach = reach, off = off, gap = gap, dist = (eye - at).Magnitude }
				end
			end
		end
	end
	if os.clock() - t0 > 100 then break end
end
table.sort(good, function(a, b) return a.gap < b.gap end)
local out = { string.format("%s, eye (%.2f, %.2f, %.2f), display %.2f wide: candidates %d; centre seen %d; + four corners seen %d; + inside the picture as the Roadster's %d; + nothing in front, no surface through the bezel %d; + hides no road %d; + something within 0.6 behind %d; + within 45 deg of its normal %d (%.0f s)",
	A.car, eye.X, eye.Y, eye.Z, w, stage.grid, stage.centre, stage.corners, stage.picture, stage.clear, stage.road, stage.seat, stage.angle, os.clock() - t0) }
for i = 1, math.min(#good, 25) do
	local g = good[i]
	out[#out + 1] = string.format("  at (%.2f, %.2f, %.2f) yaw %.0f tilt %d: gap behind %.3f, reach %.2f, %.1f deg off, %.2f away", g.at.X, g.at.Y, g.at.Z, g.yaw, g.tilt, g.gap, g.reach, g.off, g.dist)
end
return table.concat(out, "\n")
