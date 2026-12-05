-- Codes (SETTINGS > CODES; ported 2026-11-06 from the cops reward timer local copy): three dots in a row, like a hidden
-- code (user: "please us a different icon for codes or at least like make it 3 dots or something not like that").
DRAW.codes = function(h, s, c)
	local d = math.max(3, math.floor(s * 0.2 + 0.5))
	local step = math.floor(d * 1.8 + 0.5)
	for i = -1, 1 do
		bar(h, c, d, d, i * step, 0, 0, "full")
	end
end

