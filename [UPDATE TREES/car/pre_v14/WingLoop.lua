--!strict
-- WingLoop: the deck wing opening and closing on a shop display car, looped (2026-11-06, user: "make it
-- so in shop we can see the animation"). The motion is Visuals' own (Visuals.wingPose, the curve the
-- car uses in the world and the garage turntable). A ViewportFrame car is not simulated, so its wing is
-- baked out: capture() reads where every moving wing part sits (out) against the car's root; playback
-- moves them along the curve, one BulkMoveTo per frame while the wing moves, none while it holds (keep
-- the car under a WorldModel: moving parts in a bare ViewportFrame is slow). The rods and accent lines
-- show only while the wing is off the deck, as on the car.
-- API:
--   WingLoop.capture(model) -> rig?   model = a display car with a wing item, its wing baked out. Parts
--       are kept by their index among the model's BaseParts, which a Clone keeps.
--   WingLoop.bind(rig, model) -> handle?   the captured model or a Clone of it
--   handle.pose(p, settling)             0 shut .. 1 out
--   WingLoop.curve(t) -> (p, settling)   out 1.0 s, folds in 0.9 s, shut 0.8 s, comes out 1.0 s, repeat
--                                        (the garage turntable's timing, Showroom's wing loop)
local WingLoop = {}

local HOLD, STOW, PAUSE, DEPLOY = 1.0, 0.9, 0.8, 1.0
WingLoop.Period = HOLD + STOW + PAUSE + DEPLOY

local MOVERS = { WingBlade = true, WingUnder = true, WingUpright = true, WingAccent = true, WingHinge = true }
local FITTINGS = { WingUpright = true, WingAccent = true }

function WingLoop.curve(t: number): (number, boolean)
	local u = t % WingLoop.Period
	if u < HOLD then
		return 1, false
	end
	u -= HOLD
	if u < STOW then
		return 1 - u / STOW, false
	end
	u -= STOW
	if u < PAUSE then
		return 0, false
	end
	return math.clamp((u - PAUSE) / DEPLOY, 0, 1), true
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

local function rootOf(model: Model): BasePart?
	-- Visuals' car: everything welds to "ChassisRoot", its PrimaryPart; the wing's curve is in that frame
	return model.PrimaryPart or (model:FindFirstChild("ChassisRoot") :: any) or (model:FindFirstChildWhichIsA("BasePart") :: any)
end

function WingLoop.capture(model: Model): any
	local ok, rig = pcall(function()
		local Visuals = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Visuals")) :: any
		if not Visuals.wingPose then
			return nil
		end
		local root = rootOf(model)
		if not root then
			return nil
		end
		local back = (Visuals.wingPose(1, false) :: CFrame):Inverse() -- out -> the lid's own place shut
		local movers = {}
		for i, p in baseParts(model) do
			if MOVERS[p.Name] then
				-- where it sits with the wing shut, in the root's frame: everything here rides the hinge rigidly
				table.insert(movers, { i = i, rel = back * root.CFrame:ToObjectSpace(p.CFrame), fitting = FITTINGS[p.Name] == true, t = p.Transparency })
			end
		end
		if #movers == 0 then
			return nil
		end
		return { movers = movers, pose = Visuals.wingPose }
	end)
	if not ok then
		warn("[WingLoop] capture failed:", rig)
		return nil
	end
	return rig
end

function WingLoop.bind(rig: any, model: Model): any
	if not rig or not model then
		return nil
	end
	local parts = baseParts(model)
	local root = rootOf(model)
	if not root then
		return nil
	end
	local list: { BasePart } = {}
	local entries = {}
	for _, m in rig.movers do
		local p = parts[m.i]
		if p then
			table.insert(list, p)
			table.insert(entries, { p = p, rel = m.rel, fitting = m.fitting, t = m.t })
		end
	end
	if #list == 0 then
		return nil
	end
	local handle: any = {}
	local last, lastShown = -1, nil
	function handle.pose(f: number, settling: boolean?)
		f = math.clamp(f, 0, 1)
		if math.abs(f - last) < 1e-4 then
			return -- holding still: nothing to move
		end
		last = f
		local T = rig.pose(f, settling == true) :: CFrame
		local rcf = (root :: BasePart).CFrame
		local cfs = table.create(#list)
		for k, e in entries do
			cfs[k] = rcf * T * e.rel
		end
		local wm = model:FindFirstAncestorWhichIsA("WorldRoot")
		if wm then
			wm:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		else
			for k, p in list do
				p.CFrame = cfs[k]
			end
		end
		local shown = f > 0
		if shown ~= lastShown then
			lastShown = shown
			for _, e in entries do
				if e.fitting then
					e.p.Transparency = if shown then e.t else 1
				end
			end
		end
	end
	return handle
end

return WingLoop
