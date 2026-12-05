--!strict
-- LookCodec: a makeup look <-> a compact buffer, so it can ride a RemoteEvent
-- from the artist to the server and from the server to every show viewer.
--
-- look = {
--   skin = Color3, eyes = Color3, hairStyle = number, hairColor = Color3,
--   accessories = { number },
--   strokes = { { item, param, color, size, strength, softness, mirror, points = {u, v, ...} } },
-- }
-- Points are 0..1 texture coordinates, stored as u16.

local LookCodec = {}

LookCodec.VERSION = 1
LookCodec.MAX_BYTES = 70000
LookCodec.MAX_STROKES = 600
LookCodec.MAX_POINTS = 16000 -- total across the look

local function c8(x: number): number
	return math.clamp(math.floor(x * 255 + 0.5), 0, 255)
end

local function writeColor(b: buffer, o: number, c: Color3): number
	buffer.writeu8(b, o, c8(c.R))
	buffer.writeu8(b, o + 1, c8(c.G))
	buffer.writeu8(b, o + 2, c8(c.B))
	return o + 3
end

local function readColor(b: buffer, o: number): (Color3, number)
	return Color3.fromRGB(buffer.readu8(b, o), buffer.readu8(b, o + 1), buffer.readu8(b, o + 2)), o + 3
end

function LookCodec.encode(look): buffer
	local strokes = look.strokes or {}
	local accessories = look.accessories or {}
	-- size first
	local size = 1 + 3 + 3 + 1 + 3 + 1 + #accessories + 2
	local totalPoints = 0
	local used = {}
	for _, s in strokes do
		if #used >= LookCodec.MAX_STROKES then
			break
		end
		local n = #(s.points or {}) // 2
		if totalPoints + n > LookCodec.MAX_POINTS then
			n = LookCodec.MAX_POINTS - totalPoints
		end
		totalPoints += n
		table.insert(used, { s = s, n = n })
		size += 11 + n * 4
	end
	local b = buffer.create(size)
	local o = 0
	buffer.writeu8(b, o, LookCodec.VERSION)
	o += 1
	o = writeColor(b, o, look.skin)
	o = writeColor(b, o, look.eyes)
	buffer.writeu8(b, o, math.clamp(look.hairStyle or 0, 0, 255))
	o += 1
	o = writeColor(b, o, look.hairColor)
	buffer.writeu8(b, o, #accessories)
	o += 1
	for _, a in accessories do
		buffer.writeu8(b, o, math.clamp(a, 0, 255))
		o += 1
	end
	buffer.writeu16(b, o, #used)
	o += 2
	for _, e in used do
		local s = e.s
		buffer.writeu8(b, o, math.clamp(s.item or 1, 0, 255))
		buffer.writeu8(b, o + 1, math.clamp(s.param or 0, 0, 255))
		o = writeColor(b, o + 2, s.color)
		buffer.writeu8(b, o, c8(s.size or 0))
		buffer.writeu8(b, o + 1, c8(s.strength or 0))
		buffer.writeu8(b, o + 2, c8(s.softness or 0))
		buffer.writeu8(b, o + 3, if s.mirror then 1 else 0)
		buffer.writeu16(b, o + 4, e.n)
		o += 6
		local pts = s.points or {}
		for i = 1, e.n do
			buffer.writeu16(b, o, math.clamp(math.floor((pts[i * 2 - 1] or 0) * 65535 + 0.5), 0, 65535))
			buffer.writeu16(b, o + 2, math.clamp(math.floor((pts[i * 2] or 0) * 65535 + 0.5), 0, 65535))
			o += 4
		end
	end
	return b
end

-- Returns nil for anything malformed (a client can send any bytes).
function LookCodec.decode(b: any)
	if typeof(b) ~= "buffer" then
		return nil
	end
	local len = buffer.len(b)
	if len < 17 or len > LookCodec.MAX_BYTES then
		return nil
	end
	local ok, look = pcall(function()
		local o = 0
		local version = buffer.readu8(b, o)
		assert(version == LookCodec.VERSION, "version")
		o += 1
		local look = {}
		look.skin, o = readColor(b, o)
		look.eyes, o = readColor(b, o)
		look.hairStyle = buffer.readu8(b, o)
		o += 1
		look.hairColor, o = readColor(b, o)
		local nAcc = buffer.readu8(b, o)
		o += 1
		assert(nAcc <= 8, "accessories")
		look.accessories = {}
		for _ = 1, nAcc do
			table.insert(look.accessories, buffer.readu8(b, o))
			o += 1
		end
		local nStrokes = buffer.readu16(b, o)
		o += 2
		assert(nStrokes <= LookCodec.MAX_STROKES, "strokes")
		look.strokes = table.create(nStrokes)
		local total = 0
		for _ = 1, nStrokes do
			local s = {}
			s.item = buffer.readu8(b, o)
			s.param = buffer.readu8(b, o + 1)
			s.color, o = readColor(b, o + 2)
			s.size = buffer.readu8(b, o) / 255
			s.strength = buffer.readu8(b, o + 1) / 255
			s.softness = buffer.readu8(b, o + 2) / 255
			s.mirror = buffer.readu8(b, o + 3) == 1
			local n = buffer.readu16(b, o + 4)
			o += 6
			total += n
			assert(total <= LookCodec.MAX_POINTS, "points")
			local pts = table.create(n * 2)
			for i = 1, n do
				pts[i * 2 - 1] = buffer.readu16(b, o) / 65535
				pts[i * 2] = buffer.readu16(b, o + 2) / 65535
				o += 4
			end
			s.points = pts
			table.insert(look.strokes, s)
		end
		return look
	end)
	if ok then
		return look
	end
	return nil
end

function LookCodec.copy(look)
	return LookCodec.decode(LookCodec.encode(look))
end

return LookCodec
