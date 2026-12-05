--!strict
-- FaceCanvas: paints a makeup look onto an EditableImage wrapped around the glam
-- head. Client only (EditableImage never replicates). The head's own texture is
-- the bare face; every stroke is drawn on top of a copy of it. The same code
-- paints live strokes in the car and replays whole looks for the show, so a look
-- renders identically for everyone.
--
--   local canvas = FaceCanvas.new(textureId, head)  -- nil if the device is out of image memory
--   canvas:setLook(look)  canvas:redraw()          -- bare face + every stroke
--   local pen = canvas:pen(stroke)                 -- live painting
--   canvas:penTo(pen, u, v)  canvas:penBreak(pen)  canvas:penEnd(pen)
--
-- Stroke points are 0..1 texture UVs along the brush's path: one every few
-- texels, quantised exactly like LookCodec. Dabs are laid between them by the
-- same code live and in a replay. The pair (1, 1) lifts the pen (the brush
-- crossed a texture seam or left the face).
--
-- A paint dab is one soft round stamp (an EditableImage built per brush style
-- and cached), so blush and shadow fade smoothly like real makeup instead of
-- stacking hard rings. A stroke's strength is how opaque its middle line comes
-- out in one pass, whatever the dab spacing; going over it again builds colour.

local AssetService = game:GetService("AssetService")

local MakeupData = require(script.Parent.MakeupData)

local FaceCanvas = {}
FaceCanvas.__index = FaceCanvas

FaceCanvas.BREAK = 1 -- a (1, 1) point lifts the pen

local BLEND = Enum.ImageCombineType.BlendSourceOver
local WHITE = Color3.new(1, 1, 1)
local MAX_POINTS = 1500 -- per stroke
local MAX_STAMPS = 24
local QMAX = 65534 / 65535 -- real points stay below the (1, 1) break marker
-- texels per mesh unit the brush sizes were authored for (the first glam head)
local DEFAULT_TEXELS_PER_UNIT = 396

local function lerpColor(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

local function scaleColor(c: Color3, s: number): Color3
	return Color3.new(math.clamp(c.R * s, 0, 1), math.clamp(c.G * s, 0, 1), math.clamp(c.B * s, 0, 1))
end

-- exact integer hash so glitter lands identically on every client
local function hash(a: number, b: number, c: number): number
	local h = bit32.bxor(bit32.band(a * 73856093, 0xFFFFFFFF), bit32.band(b * 19349663, 0xFFFFFFFF), bit32.band(c * 83492791, 0xFFFFFFFF))
	h = bit32.band(h * 2654435761, 0xFFFFFFFF)
	return (h % 100003) / 100003
end

local function q16(x: number): number
	return math.clamp(math.floor(x * 65535 + 0.5) / 65535, 0, QMAX)
end

-- the codec stores size/strength/softness as bytes; live strokes use the same values
local function q8(x: number?): number
	return math.clamp(math.floor((x or 0) * 255 + 0.5), 0, 255) / 255
end

-- 4x4 ordered dither, so very sheer stamps don't band into rings
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }

-- brush profile: a solid core (hard brushes) fading to 0 at the rim
local function falloff(d: number, softness: number): number
	if d >= 1 then
		return 0
	end
	local inner = 1 - math.clamp(softness, 0, 1)
	if d <= inner then
		return 1
	end
	local t = (d - inner) / (1 - inner)
	return 1 - t * t * (3 - 2 * t)
end

-- The alpha one dab needs so a straight stroke's middle line reaches `strength`
-- (dabs every `ratio` radii all overlap the middle line).
local alphaCache: { [string]: number } = {}
local function dabAlpha(strength: number, softness: number, ratio: number): number
	local key = ("%d|%d|%d"):format(math.floor(strength * 255 + 0.5), math.floor(softness * 255 + 0.5), math.floor(ratio * 1000 + 0.5))
	local cached = alphaCache[key]
	if cached then
		return cached
	end
	local target = math.clamp(strength, 0, 1)
	local function cover(a: number): number
		local keep = 1 - a * falloff(0, softness)
		local k = 1
		while k * ratio < 1 do
			local f = falloff(k * ratio, softness)
			keep *= (1 - a * f) * (1 - a * f)
			k += 1
		end
		return 1 - keep
	end
	local lo, hi = 0, 1
	if cover(1) <= target then
		lo = 1
	else
		for _ = 1, 22 do
			local mid = (lo + hi) / 2
			if cover(mid) < target then
				lo = mid
			else
				hi = mid
			end
		end
	end
	alphaCache[key] = lo
	return lo
end

-- Base images are loaded once per texture and shared by every canvas.
local baseCache: { [string]: { buf: buffer, size: Vector2 } } = {}

local function loadBase(textureId: string): (buffer?, Vector2?)
	local cached = baseCache[textureId]
	if cached then
		return cached.buf, cached.size
	end
	local ok, img = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(textureId))
	end)
	if not ok or not img then
		warn("[FaceCanvas] could not read the head texture:", img)
		return nil, nil
	end
	local size = (img :: EditableImage).Size
	local buf = (img :: EditableImage):ReadPixelsBuffer(Vector2.zero, size)
	;(img :: EditableImage):Destroy()
	baseCache[textureId] = { buf = buf, size = size }
	return buf, size
end

function FaceCanvas.new(textureId: string, head: any?)
	local baseBuf, size = loadBase(textureId)
	if not baseBuf or not size then
		return nil
	end
	local ok, image = pcall(function()
		return AssetService:CreateEditableImage({ Size = size })
	end)
	if not ok or not image then
		warn("[FaceCanvas] could not create a face image:", image)
		return nil
	end
	local self = setmetatable({}, FaceCanvas)
	self.image = image :: EditableImage
	self.W = size.X
	self.H = size.Y
	-- texels per mesh unit on this head's face (brush sizes are in mesh units)
	self.tpu = (if head and head.texelsPerUnit then head.texelsPerUnit else DEFAULT_TEXELS_PER_UNIT) * size.X / (if head and head.texSize then head.texSize else 1024)
	self.k = self.tpu / DEFAULT_TEXELS_PER_UNIT -- detail sizes (sparkles, specks) follow the same scale
	self.baseBuf = baseBuf :: buffer
	self.look = nil :: any
	self.ops = 0
	self.stamps = {} :: { [string]: { img: EditableImage, size: number, used: number } }
	self.stampCount = 0
	self.stampClock = 0
	self.image:WritePixelsBuffer(Vector2.zero, size, baseBuf)
	return self
end

function FaceCanvas:Destroy()
	for _, s in self.stamps do
		s.img:Destroy()
	end
	table.clear(self.stamps)
	self.stampCount = 0
	if self.image then
		self.image:Destroy()
		self.image = nil
	end
end

function FaceCanvas:content(): Content
	return Content.fromObject(self.image)
end

---------------------------------------------------------------------------
-- primitive drawing
---------------------------------------------------------------------------

function FaceCanvas:_circle(x: number, y: number, r: number, color: Color3, alpha: number)
	if r < 0.5 or alpha <= 0.002 then
		return
	end
	self.ops += 1
	self.image:DrawCircle(Vector2.new(x, y), math.max(1, math.floor(r + 0.5)), color, 1 - math.clamp(alpha, 0, 1), BLEND)
end

-- scanline polygon fill (pts = {x1, y1, x2, y2, ...})
function FaceCanvas:_polygon(pts: { number }, color: Color3, alpha: number)
	local n = #pts // 2
	if n < 3 then
		return
	end
	local minX, maxX = math.huge, -math.huge
	for i = 1, n do
		local x = pts[i * 2 - 1]
		minX = math.min(minX, x)
		maxX = math.max(maxX, x)
	end
	local a = 1 - math.clamp(alpha, 0, 1)
	for x = math.max(0, math.floor(minX)), math.min(self.W - 1, math.ceil(maxX)) do
		local cx = x + 0.5
		local ys = {}
		for i = 1, n do
			local j = i % n + 1
			local x1, y1 = pts[i * 2 - 1], pts[i * 2]
			local x2, y2 = pts[j * 2 - 1], pts[j * 2]
			if (x1 <= cx and x2 > cx) or (x2 <= cx and x1 > cx) then
				ys[#ys + 1] = y1 + (cx - x1) / (x2 - x1) * (y2 - y1)
			end
		end
		table.sort(ys)
		for k = 1, #ys - 1, 2 do
			local t = math.max(0, math.floor(ys[k] + 0.5))
			local b = math.min(self.H, math.floor(ys[k + 1] + 0.5))
			if b - t >= 1 then
				self.ops += 1
				self.image:DrawRectangle(Vector2.new(x, t), Vector2.new(1, b - t), color, a, BLEND)
			end
		end
	end
end

function FaceCanvas:_line(x1: number, y1: number, x2: number, y2: number, r1: number, r2: number, color: Color3, alpha: number)
	local d = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	local steps = math.max(1, math.floor(d / math.max(0.6, math.min(r1, r2) * 0.5)))
	for i = 0, steps do
		local t = i / steps
		self:_circle(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, r1 + (r2 - r1) * t, color, alpha)
	end
end

-- A soft round stamp of radius r (texels): colour + per-pixel alpha, cached.
function FaceCanvas:_stamp(r: number, color: Color3, alpha: number, softness: number): (EditableImage?, number)
	local rq = math.max(0.75, math.floor(r * 4 + 0.5) / 4)
	local R, G, B = math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5)
	local key = ("%d|%d|%d|%d|%d|%d"):format(math.floor(rq * 4), R, G, B, math.floor(alpha * 4095 + 0.5), math.floor(softness * 255 + 0.5))
	self.stampClock += 1
	local hit = self.stamps[key]
	if hit then
		hit.used = self.stampClock
		return hit.img, hit.size
	end
	local size = math.ceil(rq * 2) + 2
	local c = size / 2
	local ok, img = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(size, size) })
	end)
	if not ok or not img then
		return nil, 0
	end
	local buf = buffer.create(size * size * 4)
	for j = 0, size - 1 do
		local dy = j + 0.5 - c
		for i = 0, size - 1 do
			local dx = i + 0.5 - c
			local dist = math.sqrt(dx * dx + dy * dy)
			local f = falloff(dist / rq, softness)
			-- anti-aliased rim for hard brushes
			f = math.min(f, math.clamp(rq - dist + 0.5, 0, 1))
			local o = (j * size + i) * 4
			buffer.writeu8(buf, o, R)
			buffer.writeu8(buf, o + 1, G)
			buffer.writeu8(buf, o + 2, B)
			local a = alpha * f * 255
			if a > 0 then
				a = math.floor(a + BAYER[(j % 4) * 4 + (i % 4) + 1] / 16)
			end
			buffer.writeu8(buf, o + 3, math.clamp(a, 0, 255))
		end
	end
	;(img :: EditableImage):WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), buf)
	-- keep the cache small: drop the least recently used stamp
	if self.stampCount >= MAX_STAMPS then
		local oldKey, oldUsed = nil, math.huge
		for k, s in self.stamps do
			if s.used < oldUsed then
				oldKey, oldUsed = k, s.used
			end
		end
		if oldKey then
			self.stamps[oldKey].img:Destroy()
			self.stamps[oldKey] = nil
			self.stampCount -= 1
		end
	end
	self.stamps[key] = { img = img :: EditableImage, size = size, used = self.stampClock }
	self.stampCount += 1
	return img :: EditableImage, size
end

function FaceCanvas:_soft(x: number, y: number, r: number, color: Color3, alpha: number, softness: number)
	local img, size = self:_stamp(r, color, alpha, softness)
	if not img then
		return
	end
	self.ops += 1
	self.image:DrawImage(Vector2.new(math.floor(x - size / 2 + 0.5), math.floor(y - size / 2 + 0.5)), img, BLEND)
end

---------------------------------------------------------------------------
-- stickers
---------------------------------------------------------------------------

local function rotPts(cx: number, cy: number, r: number, rot: number, unit: { number }): { number }
	local c, s = math.cos(rot), math.sin(rot)
	local out = table.create(#unit)
	for i = 1, #unit, 2 do
		local x, y = unit[i] * r, unit[i + 1] * r
		out[i] = cx + x * c - y * s
		out[i + 1] = cy + x * s + y * c
	end
	return out
end

local SHAPES: { [number]: { number } } = {}
do
	local star = {}
	for i = 0, 9 do
		local a = -math.pi / 2 + i * math.pi / 5
		local rr = if i % 2 == 0 then 1 else 0.46
		table.insert(star, math.cos(a) * rr)
		table.insert(star, math.sin(a) * rr)
	end
	SHAPES[1] = star
	local heart = {}
	for i = 0, 31 do
		local t = i / 32 * math.pi * 2
		local x = 16 * math.sin(t) ^ 3
		local y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
		table.insert(heart, x / 17)
		table.insert(heart, y / 17 + 0.1)
	end
	SHAPES[2] = heart
	SHAPES[3] = { -0.62, -0.30, -0.32, -0.66, 0.32, -0.66, 0.62, -0.30, 0, 0.82 }
	local sparkle = {}
	for i = 0, 7 do
		local a = -math.pi / 2 + i * math.pi / 4
		local rr = if i % 2 == 0 then 1 else 0.2
		table.insert(sparkle, math.cos(a) * rr)
		table.insert(sparkle, math.sin(a) * rr)
	end
	SHAPES[5] = sparkle
	local moon = {}
	for i = 0, 16 do
		local a = math.rad(40 + 280 * i / 16)
		table.insert(moon, math.cos(a))
		table.insert(moon, math.sin(a))
	end
	for i = 16, 0, -1 do
		local a = math.rad(55 + 250 * i / 16)
		table.insert(moon, 0.42 + math.cos(a) * 0.78)
		table.insert(moon, math.sin(a) * 0.78)
	end
	SHAPES[7] = moon
end

function FaceCanvas:_sticker(shape: number, x: number, y: number, r: number, rot: number, color: Color3, alpha: number)
	local k = self.k
	if shape == 4 then -- flower
		for i = 0, 4 do
			local a = rot + i * math.pi * 2 / 5
			self:_circle(x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, r * 0.5, WHITE, alpha)
		end
		for i = 0, 4 do
			local a = rot + i * math.pi * 2 / 5
			self:_circle(x + math.cos(a) * r * 0.55, y + math.sin(a) * r * 0.55, r * 0.42, color, alpha)
		end
		self:_circle(x, y, r * 0.32, Color3.fromRGB(255, 214, 90), alpha)
		return
	elseif shape == 6 then -- butterfly
		for _, s in { -1, 1 } do
			self:_circle(x + s * r * 0.48, y - r * 0.28, r * 0.5, WHITE, alpha)
			self:_circle(x + s * r * 0.40, y + r * 0.38, r * 0.36, WHITE, alpha)
		end
		for _, s in { -1, 1 } do
			self:_circle(x + s * r * 0.48, y - r * 0.28, r * 0.42, color, alpha)
			self:_circle(x + s * r * 0.40, y + r * 0.38, r * 0.28, lerpColor(color, WHITE, 0.3), alpha)
		end
		self:_line(x, y - r * 0.6, x, y + r * 0.6, 1.4 * k, 1.0 * k, Color3.fromRGB(40, 30, 40), alpha)
		return
	elseif shape == 8 then -- rhinestone
		self:_circle(x, y, r * 0.6, scaleColor(color, 0.7), alpha)
		self:_circle(x, y, r * 0.48, color, alpha)
		self:_circle(x - r * 0.18, y - r * 0.18, r * 0.16, WHITE, alpha * 0.95)
		return
	end
	local unit = SHAPES[shape] or SHAPES[1]
	self:_polygon(rotPts(x, y, r * 1.16, rot, unit), WHITE, alpha) -- sticker edge
	self:_polygon(rotPts(x, y, r, rot, unit), color, alpha)
	if shape == 3 then
		self:_polygon(rotPts(x, y, r, rot, { -0.62, -0.30, -0.32, -0.66, 0, -0.30 }), lerpColor(color, WHITE, 0.45), alpha)
	end
	self:_circle(x - r * 0.22, y - r * 0.25, math.max(1, r * 0.13), WHITE, alpha * 0.85)
end

---------------------------------------------------------------------------
-- buffer brushes (wipe / blend)
---------------------------------------------------------------------------

function FaceCanvas:_region(x: number, y: number, r: number)
	local x0, y0 = math.max(0, math.floor(x - r - 2)), math.max(0, math.floor(y - r - 2))
	local x1, y1 = math.min(self.W, math.ceil(x + r + 2)), math.min(self.H, math.ceil(y + r + 2))
	return x0, y0, x1 - x0, y1 - y0
end

function FaceCanvas:_wipe(x: number, y: number, r: number, strength: number, softness: number)
	local base = self.baseBuf
	local x0, y0, w, h = self:_region(x, y, r)
	if w <= 0 or h <= 0 then
		return
	end
	self.ops += 8
	local cur = self.image:ReadPixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h))
	local W = self.W
	for j = 0, h - 1 do
		local py = y0 + j + 0.5
		for i = 0, w - 1 do
			local px = x0 + i + 0.5
			local m = falloff(math.sqrt((px - x) ^ 2 + (py - y) ^ 2) / r, softness)
			if m > 0 then
				local a = m * strength
				local ci = (j * w + i) * 4
				local bi = ((y0 + j) * W + (x0 + i)) * 4
				for c = 0, 2 do
					local cv = buffer.readu8(cur, ci + c)
					local bv = buffer.readu8(base, bi + c)
					buffer.writeu8(cur, ci + c, math.floor(cv + (bv - cv) * a + 0.5))
				end
			end
		end
	end
	self.image:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h), cur)
end

function FaceCanvas:_blend(x: number, y: number, r: number, strength: number)
	local x0, y0, w, h = self:_region(x, y, r)
	if w <= 2 or h <= 2 then
		return
	end
	self.ops += 12
	local cur = self.image:ReadPixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h))
	local tap = math.max(2, math.floor(r * 0.25 + 0.5))
	local tmp = table.create(w * h * 3, 0)
	for j = 0, h - 1 do
		for i = 0, w - 1 do
			for c = 0, 2 do
				local sum, cnt = 0, 0
				for di = -tap, tap do
					local ii = i + di
					if ii >= 0 and ii < w then
						sum += buffer.readu8(cur, (j * w + ii) * 4 + c)
						cnt += 1
					end
				end
				tmp[(j * w + i) * 3 + c + 1] = sum / cnt
			end
		end
	end
	for j = 0, h - 1 do
		local py = y0 + j + 0.5
		for i = 0, w - 1 do
			local px = x0 + i + 0.5
			local m = falloff(math.sqrt((px - x) ^ 2 + (py - y) ^ 2) / r, 1) * strength
			if m > 0 then
				for c = 0, 2 do
					local sum, cnt = 0, 0
					for dj = -tap, tap do
						local jj = j + dj
						if jj >= 0 and jj < h then
							sum += tmp[(jj * w + i) * 3 + c + 1]
							cnt += 1
						end
					end
					local idx = (j * w + i) * 4 + c
					local cv = buffer.readu8(cur, idx)
					buffer.writeu8(cur, idx, math.floor(cv + (sum / cnt - cv) * m + 0.5))
				end
			end
		end
	end
	self.image:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(w, h), cur)
end

---------------------------------------------------------------------------
-- strokes
---------------------------------------------------------------------------

local function itemOf(stroke)
	return MakeupData.Items[stroke.item] or MakeupData.Items[1]
end

-- Everything a stroke needs while it is laid down (live or replayed).
function FaceCanvas:_state(stroke)
	local item = itemOf(stroke)
	local kind = item.kind
	local r = math.max(0.75, MakeupData.radiusUnits(stroke.size) * self.tpu)
	local spacing
	if kind == "stamp" then
		spacing = r * 2.4
	elseif kind == "glitter" or kind == "freckle" then
		spacing = math.max(2, r * 0.9)
	elseif kind == "wipe" or kind == "blend" then
		spacing = math.max(1.5, r * 0.4)
	else
		spacing = math.max(0.75, r * 0.22)
	end
	local alpha = 0
	if kind == "paint" or kind == "shimmer" then
		alpha = dabAlpha(stroke.strength, stroke.softness, spacing / r)
	end
	return {
		stroke = stroke,
		kind = kind,
		r = r,
		spacing = spacing,
		alpha = alpha,
		-- a recorded point every `step` texels (and never more than a dab apart)
		step = math.min(spacing, math.max(1.25, r * 0.35)),
		breakDist = math.max(r * 1.2, 40 * self.W / 1024),
		n = 0, -- dabs laid so far (seeds glitter, sparkles and sticker turns)
		lastX = nil :: number?,
		lastY = nil :: number?,
		carry = 0,
		seenX = nil :: number?,
		seenY = nil :: number?,
	}
end

-- one dab of a stroke at texture pixel (x, y)
function FaceCanvas:_dab(st, x: number, y: number)
	st.n += 1
	local stroke = st.stroke
	local seed = st.n * 7 + stroke.item * 131
	local kind = st.kind
	local r = st.r
	local color: Color3 = stroke.color
	local strength: number = stroke.strength
	local softness: number = stroke.softness
	if kind == "paint" then
		self:_soft(x, y, r, color, st.alpha, softness)
	elseif kind == "shimmer" then
		self:_soft(x, y, r, color, st.alpha, softness)
		if hash(math.floor(x), math.floor(y), seed) < 0.35 then
			local a = hash(seed, math.floor(x), 7) * math.pi * 2
			local d = hash(seed, math.floor(y), 11) * r * 0.7
			self:_circle(x + math.cos(a) * d, y + math.sin(a) * d, 0.9 * self.k, WHITE, 0.65)
		end
	elseif kind == "glitter" then
		local count = math.max(2, math.floor(r * 0.45))
		for i = 1, count do
			local a = hash(seed, i, 3) * math.pi * 2
			local d = math.sqrt(hash(seed, i, 5)) * r
			local pick = hash(seed, i, 9)
			local c = if pick < 0.5 then color elseif pick < 0.8 then lerpColor(color, WHITE, 0.55) else WHITE
			self:_circle(x + math.cos(a) * d, y + math.sin(a) * d, (0.7 + hash(seed, i, 13) * 1.1) * self.k, c, strength)
		end
	elseif kind == "freckle" then
		local count = 3 + math.floor(hash(seed, 1, 17) * 3)
		for i = 1, count do
			local a = hash(seed, i, 19) * math.pi * 2
			local d = math.sqrt(hash(seed, i, 23)) * r
			self:_circle(x + math.cos(a) * d, y + math.sin(a) * d, (0.8 + hash(seed, i, 29) * 0.9) * self.k, color, strength * 0.7)
		end
	elseif kind == "stamp" then
		local rot = (hash(seed, 31, 37) - 0.5) * 0.7
		self:_sticker(stroke.param, x, y, r, rot, color, 1)
	elseif kind == "wipe" then
		self:_wipe(x, y, r, strength, softness)
	elseif kind == "blend" then
		self:_blend(x, y, r, strength)
	end
end

-- Dabs from the last point to (x, y), `spacing` apart, carrying the leftover
-- distance into the next segment so spacing stays even along the whole stroke.
function FaceCanvas:_segment(st, x: number, y: number)
	local lx, ly = st.lastX, st.lastY
	if lx == nil or ly == nil then
		self:_dab(st, x, y)
		st.carry = 0
		st.lastX, st.lastY = x, y
		return
	end
	local dx, dy = x - lx, y - ly
	local dist = math.sqrt(dx * dx + dy * dy)
	if dist > st.breakDist then
		-- a jump (an old recording across a seam): start a fresh line
		self:_dab(st, x, y)
		st.carry = 0
		st.lastX, st.lastY = x, y
		return
	end
	local spacing = st.spacing
	local s = spacing - st.carry
	if s > dist then
		st.carry += dist
	else
		local last = 0
		while s <= dist do
			self:_dab(st, lx + dx * s / dist, ly + dy * s / dist)
			last = s
			s += spacing
		end
		st.carry = dist - last
	end
	st.lastX, st.lastY = x, y
end

-- Draws a complete (already recorded) stroke.
function FaceCanvas:drawStroke(stroke, yieldEvery: number?)
	local st = self:_state(stroke)
	local pts = stroke.points
	for i = 1, #pts, 2 do
		local u, v = pts[i], pts[i + 1]
		if u >= FaceCanvas.BREAK and v >= FaceCanvas.BREAK then
			st.lastX, st.lastY = nil, nil
			continue
		end
		self:_segment(st, u * self.W, v * self.H)
		if yieldEvery and self.ops >= yieldEvery then
			self.ops = 0
			task.wait()
		end
	end
end

-- Live painting -----------------------------------------------------------
-- A pen draws one stroke as the brush moves. Two pens at once = mirrored painting.

export type Pen = any

function FaceCanvas:pen(stroke): Pen
	stroke.points = stroke.points or {}
	stroke.size = q8(stroke.size)
	stroke.strength = q8(stroke.strength)
	stroke.softness = q8(stroke.softness)
	return self:_state(stroke)
end

local function record(self, pen, x: number, y: number)
	local pts = pen.stroke.points
	if #pts >= MAX_POINTS * 2 then
		return
	end
	local u, v = q16(x / self.W), q16(y / self.H)
	table.insert(pts, u)
	table.insert(pts, v)
	self:_segment(pen, u * self.W, v * self.H)
end

function FaceCanvas:penTo(pen: Pen, u: number, v: number)
	local x, y = math.clamp(u, 0, 1) * self.W, math.clamp(v, 0, 1) * self.H
	pen.seenX, pen.seenY = x, y
	local lx, ly = pen.lastX, pen.lastY
	if lx == nil or ly == nil then
		record(self, pen, x, y)
		return
	end
	if (x - lx) ^ 2 + (y - ly) ^ 2 >= pen.step * pen.step then
		record(self, pen, x, y)
	end
end

-- catch up to exactly where the brush is now
local function flush(self, pen)
	local sx, sy, lx, ly = pen.seenX, pen.seenY, pen.lastX, pen.lastY
	if sx and sy and lx and ly and (sx - lx) ^ 2 + (sy - ly) ^ 2 > 0.25 then
		record(self, pen, sx, sy)
	end
end

-- The brush crossed a texture seam or left the face: the next point starts a fresh line.
function FaceCanvas:penBreak(pen: Pen)
	flush(self, pen)
	local pts = pen.stroke.points
	local n = #pts
	if n > 0 and not (pts[n - 1] >= FaceCanvas.BREAK and pts[n] >= FaceCanvas.BREAK) and n < MAX_POINTS * 2 then
		table.insert(pts, FaceCanvas.BREAK)
		table.insert(pts, FaceCanvas.BREAK)
	end
	pen.lastX, pen.lastY = nil, nil
	pen.seenX, pen.seenY = nil, nil
	pen.carry = 0
end

-- The finger lifted: finish the line where it was.
function FaceCanvas:penEnd(pen: Pen)
	flush(self, pen)
	local pts = pen.stroke.points
	local n = #pts
	-- a trailing pen-lift carries nothing
	while n >= 2 and pts[n - 1] >= FaceCanvas.BREAK and pts[n] >= FaceCanvas.BREAK do
		table.remove(pts)
		table.remove(pts)
		n -= 2
	end
end

-- The brush's radius in texels for a stroke (UI previews).
function FaceCanvas:radiusOf(stroke): number
	return math.max(0.75, MakeupData.radiusUnits(stroke.size) * self.tpu)
end

---------------------------------------------------------------------------
-- whole look
---------------------------------------------------------------------------

function FaceCanvas:setLook(look)
	self.look = look
end

-- Bare face + every stroke. Pass yieldEvery (draw ops) to spread a big replay over frames.
function FaceCanvas:redraw(yieldEvery: number?)
	self.ops = 0
	self.image:WritePixelsBuffer(Vector2.zero, Vector2.new(self.W, self.H), self.baseBuf)
	local look = self.look
	if not look then
		return
	end
	for _, stroke in look.strokes or {} do
		self:drawStroke(stroke, yieldEvery)
	end
end

return FaceCanvas
