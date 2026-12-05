-- One person, head and shoulders: a round head over a dome (a pill with its lower half cut away).
local function person(h: Instance, c: Color3, k: number, x: number, y: number)
	bar(h, c, k * 0.5, k * 0.5, x, y - k * 0.36, 0, "full")
	local body = bar(h, c, k, k, x, y + k * 0.5, 0, "full")
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, body)
end

-- Crew (HUD second column, races local copy 2026-11-06): three people, head and shoulders, the middle one in
-- front and bigger. Shows until ProgressConfig.Icons.crew exists.
DRAW.crew = function(h, s, c)
	person(h, c, s * 0.34, -s * 0.3, -s * 0.03)
	person(h, c, s * 0.34, s * 0.3, -s * 0.03)
	person(h, c, s * 0.5, 0, s * 0.03)
end

