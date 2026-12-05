--!strict
-- CarPhysics (RoadsterKit stub): the game's CarPhysics is the AI / police car model; VehicleService only uses two
-- helpers of it. `flat` is the game's own text; `inWater` (TELEPORT TO ROAD's sea rule) is always false: these maps
-- have no Terrain.
local CarPhysics = {}

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-4 then
		return Vector3.new(0, 0, -1)
	end
	return f.Unit
end
CarPhysics.flat = flat

function CarPhysics.inWater(_pos: Vector3): boolean
	return false
end

return CarPhysics
