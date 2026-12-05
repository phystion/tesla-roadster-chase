--!strict
-- DoorLoop: the Gull-Wing doors opening and closing on a display car, looped (user 2026-10-24:
-- "gull wing show what hte gull wing animation looks like in the display looped").
-- The motion is Visuals' own: capture() opens the doors once through Visuals.setDoors /
-- Visuals.animate (the existing door code, gull-wing roof pieces included), reads where every part
-- sits shut and open, and recovers each side's hinge rotation (axis, angle, pivot) from its
-- DoorHinge. A ViewportFrame car is not simulated (welds don't move it), so playback turns the
-- parts that moved about that hinge directly: one BulkMoveTo per frame while the doors move, none
-- while they hold (put the car under a WorldModel: moving parts in a bare ViewportFrame is slow).
-- API:
--   DoorLoop.capture(model, style) -> rig?   model = just built by Visuals.createRoadster, doors
--       shut, welds not baked yet; leaves the doors shut again. Parts are kept by their index
--       among the model's BaseParts, which a Clone keeps (other descendants may be stripped).
--   DoorLoop.bind(rig, model) -> handle?     the captured model or a Clone of it
--   handle.pose(f)                           0 shut .. 1 open
--   DoorLoop.curve(t) -> f                   shut 0.8 s, open 0.6 s, hold 1 s, close 0.5 s, repeat
local DoorLoop = {}

local SHUT, OPEN, HOLD, CLOSE = 0.8, 0.6, 1.0, 0.5
DoorLoop.Period = SHUT + OPEN + HOLD + CLOSE
DoorLoop.Shut = SHUT -- the shut pause at the start of each cycle (a loop may stop there)

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

function DoorLoop.curve(t: number): number
	local u = t % DoorLoop.Period
	if u < SHUT then
		return 0
	end
	u -= SHUT
	if u < OPEN then
		return smooth(u / OPEN)
	end
	u -= OPEN
	if u < HOLD then
		return 1
	end
	return 1 - smooth((u - HOLD) / CLOSE)
end

local function baseParts(model: Model): { BasePart }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

-- Where every part sits by its weld chain (a model outside the Workspace is not simulated).
local function resolve(parts: { BasePart }): { [BasePart]: CFrame }
	local placed: { [BasePart]: CFrame } = {}
	local function place(p: BasePart, depth: number): CFrame
		local cf = placed[p]
		if cf then
			return cf
		end
		local w = p:FindFirstChildOfClass("Weld")
		if depth < 64 and w and w.Part1 == p and w.Part0 and w.Part0 ~= p then
			cf = place(w.Part0, depth + 1) * w.C0 * w.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	for _, p in parts do
		place(p, 0)
	end
	return placed
end

local function same(a: CFrame, b: CFrame): boolean
	if (a.Position - b.Position).Magnitude > 1e-3 then
		return false
	end
	return a.LookVector:Dot(b.LookVector) > 0.99999 and a.UpVector:Dot(b.UpVector) > 0.99999
end

function DoorLoop.capture(model: Model, style: string): any
	local ok, rig = pcall(function()
		local Visuals = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Visuals")) :: any
		local parts = baseParts(model)
		local root = model:GetPivot()
		local shut = resolve(parts)
		local info = { speed = 0, steer = 0, thrust = 0, time = 0, height = 0, doors = "Both", doorStyle = style }
		Visuals.setDoors(model, "Both", style)
		for _ = 1, 12 do
			Visuals.animate(model, 0.25, info)
		end
		local open = resolve(parts)
		info.doors = "Closed"
		Visuals.setDoors(model, "Closed", style)
		for _ = 1, 12 do
			Visuals.animate(model, 0.25, info)
		end
		Visuals.setDoors(model, nil, nil)
		-- each side's hinge turn, in the model's frame: T = open * shut^-1 is a rotation by `angle`
		-- about `axis` through a pivot P, with T.Position = P - R P
		local sides = {}
		for _, p in parts do
			if p.Name == "DoorHinge" and shut[p] and open[p] then
				local T = root:Inverse() * open[p] * shut[p]:Inverse() * root
				local axis, angle = T:ToAxisAngle()
				if math.abs(angle) > 1e-3 then
					local t = T.Position
					t = t - axis * axis:Dot(t)
					local pivot = (t + axis:Cross(t) / math.tan(angle / 2)) / 2
					table.insert(sides, { axis = axis, angle = angle, pivot = pivot, T = T, movers = {} })
				end
			end
		end
		if #sides == 0 then
			return nil
		end
		-- the parts that moved, each on the side whose turn puts it where it went
		for i, p in parts do
			local a, b = shut[p], open[p]
			if a and b and not same(a, b) then
				local rel = root:Inverse() * a
				for _, s in sides do
					if ((s.T * rel).Position - (root:Inverse() * b).Position).Magnitude < 0.02 then
						table.insert(s.movers, { i = i, rel = rel })
						break
					end
				end
			end
		end
		return { sides = sides }
	end)
	if not ok then
		warn("[DoorLoop] capture failed:", rig)
		return nil
	end
	return rig
end

function DoorLoop.bind(rig: any, model: Model): any
	if not rig or not model then
		return nil
	end
	local parts = baseParts(model)
	local list: { BasePart } = {}
	local entries: { { s: any, rel: CFrame } } = {}
	for _, s in rig.sides do
		for _, m in s.movers do
			local p = parts[m.i]
			if p then
				table.insert(list, p)
				table.insert(entries, { s = s, rel = m.rel })
			end
		end
	end
	if #list == 0 then
		return nil
	end
	-- 2026-11-06 (the Roadster V2, user in the car model local copy: "fix the windshield that has small gaps i can see through it like its separated not
	-- one piece"): shut, one whole glass (VisualsV2's BodyGlassShut) stands in for the cut pieces, which stay hidden; while the doors are open the pieces
	-- show in its look and it hides. The Roadster has no BodyGlassShut: nothing changes for it.
	local whole = model:FindFirstChild("BodyGlassShut", true) :: BasePart?
	local pieces: { BasePart } = {}
	if whole then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "BodyGlass" or string.match(d.Name, "^DoorGlass[LR]$") or string.match(d.Name, "^DoorRoofGlass[LR]$")) then
				table.insert(pieces, d)
			end
		end
	end
	local shownT = if whole then whole.Transparency else 0
	local wasOpen = false
	local function swap(open: boolean)
		if not whole or open == wasOpen then
			return
		end
		wasOpen = open
		whole.Transparency = if open then 1 else shownT
		for _, p in pieces do
			p.Transparency = if open then shownT else 1
		end
	end
	local handle: any = {}
	local last = -1
	function handle.pose(f: number)
		f = math.clamp(f, 0, 1)
		swap(f > 1e-4)
		if math.abs(f - last) < 1e-4 then
			return -- holding still: nothing to move
		end
		last = f
		local root = model:GetPivot()
		local cfs = table.create(#list)
		for k, e in entries do
			local s = e.s
			local turn = CFrame.new(s.pivot) * CFrame.fromAxisAngle(s.axis, s.angle * f) * CFrame.new(-s.pivot)
			cfs[k] = root * turn * e.rel
		end
		local wm = model:FindFirstAncestorWhichIsA("WorldRoot")
		if wm then
			wm:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		else
			for k, p in list do
				p.CFrame = cfs[k]
			end
		end
	end
	return handle
end

return DoorLoop
