--!strict
-- Traffic (RoadsterKit stub): DriveController requires Shared.Traffic for one unused helper (carToFlipOver, off since
-- 2026-10-30). There is no traffic in the kit; nothing here is ever called.
local Traffic = {}

function Traffic.state(_car: any, _t: number): (CFrame?, number)
	return nil, 0
end

return Traffic
