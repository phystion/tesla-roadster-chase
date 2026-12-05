-- Places made from the game's data (MAP BADGES 2026-11-23, contract M2; the user, of the plain points: "stores cant be a
-- green dot make it the format of the other places", "adjust purple dots i dont knwo what they are") -------------------
-- The shops you can rob and the things to do with the car, on UI/MinimapPOI's badges (MinimapPOI "FROM DATA": a store's
-- icon is "store", a thing to do's "act_<its kind in Shared/Activities>", ROADSTER LABS' "act_labs"). Drawn for the
-- sizes a badge gives its icon (10 .. 15 px; the line weight there is 2): bold filled shapes, one idea each, no detail
-- that needs more than 2 px. Each differs from the others and from the bank's temple front in its OUTLINE: a cart on
-- two wheels, a flag of squares, a pennant in an oval, a pin beside a ball, a wedge with an arrow, a three-blade
-- rotor on a mast, a cone with a neck.

-- Store (a shop you can rob): a shopping cart: the handle, the basket wider at its top, two wheels.
DRAW.store = function(h, s, c)
	local t = thickOf(s)
	local bx = s * 0.08
	trap(h, s, c, bx, s * 0.14, s * 0.5, -s * 0.24, s * 0.74)
	line(h, s, c, t, -s * 0.44, -s * 0.36, -s * 0.28, -s * 0.3)
	line(h, s, c, t, -s * 0.28, -s * 0.3, -s * 0.16, s * 0.1)
	local w = math.max(2, s * 0.2)
	bar(h, s, c, w, w, bx - s * 0.17, s * 0.36, 0, "full")
	bar(h, s, c, w, w, bx + s * 0.17, s * 0.36, 0, "full")
end

-- Racetrack / sprint (Activities kind "trial"): a chequered flag on its pole (3 x 2 squares; 4 x 3 from 20 px).
DRAW.act_trial = function(h, s, c)
	local t = thickOf(s)
	local px = -s * 0.38
	bar(h, s, c, t, s * 0.92, px, 0, 0, 1)
	local cols, rows = if s >= 20 then 4 else 3, if s >= 20 then 3 else 2
	local x0, y0 = px + t / 2, -s * 0.46
	local cw, ch = (s * 0.46 - x0) / cols, s * 0.5 / rows
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			if (i + j) % 2 == 0 then
				bar(h, s, c, cw + 0.3, ch + 0.3, x0 + cw * (i + 0.5), y0 + ch * (j + 0.5), 0, 0)
			end
		end
	end
end

-- Car golf (kind "golf"): the pin with its pennant standing in the hole (a flat oval), the ball beside it.
DRAW.act_golf = function(h, s, c)
	local t = thickOf(s)
	local px = -s * 0.24
	bar(h, s, c, s * 0.62, s * 0.18, -s * 0.15, s * 0.37, 0, "full")
	bar(h, s, c, t, s * 0.84, px, -s * 0.04, 0, 1)
	spike(h, s, c, px + t / 2 - 0.25, -s * 0.26, s * 0.5, s * 0.4, 90)
	local d = math.max(2, s * 0.22)
	bar(h, s, c, d, d, s * 0.33, s * 0.3, 0, "full")
end

-- Car bowling (kind "bowl"): a pin (a round head, a neck, a belly) and the ball beside it.
DRAW.act_bowl = function(h, s, c)
	local x = -s * 0.2
	bar(h, s, c, s * 0.26, s * 0.26, x, -s * 0.33, 0, "full")
	bar(h, s, c, s * 0.15, s * 0.3, x, -s * 0.14, 0, 0)
	bar(h, s, c, s * 0.38, s * 0.58, x, s * 0.17, 0, "full")
	bar(h, s, c, s * 0.4, s * 0.4, s * 0.25, s * 0.26, 0, "full")
end

-- Jump pad (kind "pad"): a launch ramp and a bold arrow up over its lip.
DRAW.act_pad = function(h, s, c)
	rtri(h, s, c, s * 0.62, s * 0.32, -s * 0.15, s * 0.3, "br")
	local ax = s * 0.2
	bar(h, s, c, math.max(2, s * 0.18), s * 0.24, ax, -s * 0.1, 0, 0)
	tri(h, s, c, s * 0.52, ax, -s * 0.2, 0)
end

-- Updraft (kind "updraft"): the wind turbine that stands at each one: three blades on a hub, a mast.
DRAW.act_updraft = function(h, s, c)
	local t = thickOf(s)
	local cy = -s * 0.1
	bar(h, s, c, t, s * 0.56, 0, cy + s * 0.28, 0, 1)
	rays(h, s, c, math.max(2, s * 0.17), 0, cy, { -90, 30, 150 }, s * 0.04, s * 0.34)
	local hub = math.max(3, s * 0.22)
	bar(h, s, c, hub, hub, 0, cy, 0, "full")
end

-- Zero-G (kind "orbs"; today only inside ROADSTER LABS, which has one badge): three orbs floating.
DRAW.act_orbs = function(h, s, c)
	bar(h, s, c, s * 0.5, s * 0.5, -s * 0.12, s * 0.14, 0, "full")
	bar(h, s, c, s * 0.32, s * 0.32, s * 0.26, -s * 0.2, 0, "full")
	bar(h, s, c, s * 0.2, s * 0.2, -s * 0.26, -s * 0.32, 0, "full")
end

-- ROADSTER LABS (the campus: one badge for its machines): a lab flask, a lip on its neck.
DRAW.act_labs = function(h, s, c)
	local t = thickOf(s)
	local nw = math.max(t, s * 0.2)
	bar(h, s, c, nw + s * 0.2, t, 0, -s * 0.46 + t / 2, 0, 1)
	bar(h, s, c, nw, s * 0.4, 0, -s * 0.26, 0, 0)
	trap(h, s, c, 0, s * 0.42, s * 0.86, -s * 0.08, nw)
	bar(h, s, c, s * 0.86, t, 0, s * 0.46 - t / 2, 0, 1)
end

