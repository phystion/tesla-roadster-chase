--!strict
-- WheelRay: the ground ray under a wheel, shared by Tires (Heartbeat, after the physics step:
-- marks, smoke, surface sounds) and Drive (PreSimulation, before the next step: grip). Nothing
-- moves a wheel between those two moments, so Drive reuses Tires' ray whenever the wheel sits
-- exactly where that ray was cast from, along the same axis, at least as far (2026-10-25 perf
-- pass: the two cast the same 4 rays a frame for your own car, ~6.5 ms per second in Studio).
-- Both use RespectCanCollide with Drive's filter (all cars, the camera; Tires' skid marks are
-- CanQuery false), so a reused hit is the hit Drive's own ray would have found.
--   WheelRay.cast(wheel, up, len, params) -> RaycastResult?   casts and remembers
--   WheelRay.reuse(wheel, up, len) -> (found, RaycastResult?) the remembered ray, if it fits
local WheelRay = {}

-- the longest reach past the tyre any caller asks for (Drive 0.7, Tires 0.6): Tires casts this far
WheelRay.Reach = 0.7

type Entry = { origin: Vector3, up: Vector3, len: number, res: RaycastResult? }
local cache: { [BasePart]: Entry } = {}
local sweptAt = os.clock()

function WheelRay.cast(wheel: BasePart, up: Vector3, len: number, params: RaycastParams): RaycastResult?
	local origin = wheel.Position
	local res = workspace:Raycast(origin, -up * len, params)
	local e = cache[wheel]
	if e then
		e.origin, e.up, e.len, e.res = origin, up, len, res
	else
		cache[wheel] = { origin = origin, up = up, len = len, res = res }
	end
	-- forget wheels of cars that left (removed / rebuilt); a plain table, never weak Instance keys
	local now = os.clock()
	if now - sweptAt > 5 then
		sweptAt = now
		for w in cache do
			if not w.Parent then
				cache[w] = nil
			end
		end
	end
	return res
end

-- found = the remembered ray answers this one exactly: same spot (the wheel hasn't moved since),
-- same axis, at least as long (a hit beyond len is a miss here)
function WheelRay.reuse(wheel: BasePart, up: Vector3, len: number): (boolean, RaycastResult?)
	local e = cache[wheel]
	if not e or e.len < len or e.origin ~= wheel.Position or not e.up:FuzzyEq(up, 1e-6) then
		return false, nil
	end
	local res = e.res
	if res and res.Distance > len then
		return true, nil
	end
	return true, res
end

return WheelRay
