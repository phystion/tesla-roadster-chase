--!strict
-- PaintStars: a paint's own stars (2026-11-07, user: "make the stars like a vfx on top not in the decal itself"). Career Gold's star
-- glints were drawn into its moving tile; the tile is flakes and sheen only now (NC_TRL_Galaxy_CareerGold_B) and the stars are an
-- effect on the car: small gold / white twinkles that come up on the painted body, glint and fade, a few at a time.
-- A Config Paint row's `stars` = a key of PaintStars.Looks (the numbers below).
-- Where: SPOTS on the paint itself, the same for every car of a body, picked once with a fixed seed from the body's Paint group in
-- the geometry the body is built from (Visuals.paintSurface / VisualsV2's; the doors, the V2's deck lid and rear panel are other
-- parts: left out), only where it faces up or out and lies on the outer skin (the geometry's own edgeY / sideX / endZ).
-- Cars in the world, the garage turntable, the lobby (CosmeticFxController): `slots` Attachments on the visual's root, each with a
-- twinkle and a glint ParticleEmitter (Roblox's sparkle texture, as the Admin Blue trail's: CosmeticTiers.SPARKLE; LockedToPart, so
-- they ride with the car; LightEmission 1 and LightInfluence 0: a glint by day and by night; ZOffset toward the camera, so the curved
-- paint never cuts one). step() moves a free slot to a fresh spot and emits one, `rate` a second x k (the caller's particle share:
-- 0 = none: out of view, far, Low graphics, the camera inside that car), a glint `glint` of the time; at most `slots` up at once.
-- The shop's 3D views (UI/ItemVisual; no particles draw in a ViewportFrame): the same stars as images over the view (a star in the
-- life's colour and a white core on it: an image can't be brightened), on spots that face the camera and that the body's top doesn't
-- hide (the geometry's top line, sampled once a body).
-- API: PaintStars.of(item) -> look?                                 the paint row's stars (nil = none)
--      PaintStars.attach(visual, look, key) -> st?   PaintStars.step(st, t, k)   PaintStars.clear(st)
--      PaintStars.overlay(box, vp, car, look, body) -> (() -> ())?  (ItemVisual: called every frame)
--      PaintStars.spots(body) -> { { p: Vector3, n: Vector3 } }     (the visual's root frame)
-- (2026-11-21) The modules a body's spots come from are its BodyKits row's `stars`; a body without them (the template cars) has no spots.
local CosmeticTiers = require(script.Parent:WaitForChild("CosmeticTiers"))
local BodyKits = require(script.Parent:WaitForChild("BodyKits"))

local PaintStars = {}

local TEXTURE = CosmeticTiers.SPARKLE -- Roblox's own sparkle (no upload)

PaintStars.Looks = {
	-- Career Gold: twinkles white-hot going pale gold, then gold; a glint now and then (bigger, quicker, spinning a little)
	gold = {
		slots = 3, -- stars up at once at most: a few, never a cloud
		rate = 2.6, -- new stars a second at full graphics (x the particle share: phones half, none on Low graphics)
		glint = 0.3, -- the share that are a glint
		twinkle = { life = { 0.7, 1.05 }, size = 0.5, brightness = 2.4 }, -- size: studs across (the texture's rays reach its edges)
		flash = { life = { 0.24, 0.36 }, size = 1.0, brightness = 4 },
		colors = { { 255, 251, 236 }, { 255, 226, 132 }, { 255, 196, 64 } }, -- birth, middle, end
		lift = 0.05, -- studs off the paint along its normal
		zOffset = 0.35, -- studs toward the camera
		overlayScale = 1.2, -- the shop's views: stars a little bigger than in the world (the car is small there)
	},
}
PaintStars.SPOTS = 60 -- points on the paint to pick from, a body
PaintStars.GAP = 0.85 -- studs between them at least
PaintStars.SEED = 20261107

export type Spot = { p: Vector3, n: Vector3 }

-- The paint row's stars (nil = none).
function PaintStars.of(item: any): any
	return if type(item) == "table" and type(item.stars) == "string" then PaintStars.Looks[item.stars] else nil
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

local function sizeSeq(look: any, glint: boolean): NumberSequence
	if glint then
		local S = look.flash.size
		return NumberSequence.new({ kp(0, 0), kp(0.3, S), kp(1, 0) })
	end
	local S = look.twinkle.size
	return NumberSequence.new({ kp(0, 0), kp(0.12, S * 0.85), kp(0.4, S), kp(0.75, S * 0.75), kp(1, 0) })
end

-- a twinkle blinks twice as it fades; a glint flashes once
local function alphaSeq(glint: boolean): NumberSequence
	if glint then
		return NumberSequence.new({ kp(0, 0.35), kp(0.22, 0), kp(0.6, 0.25), kp(1, 1) })
	end
	return NumberSequence.new({ kp(0, 1), kp(0.08, 0.05), kp(0.24, 0.55), kp(0.38, 0), kp(0.54, 0.5), kp(0.7, 0.12), kp(0.86, 0.6), kp(1, 1) })
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function colorSeq(look: any): ColorSequence
	local c = look.colors
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(c[1])), ColorSequenceKeypoint.new(0.4, rgb(c[2])), ColorSequenceKeypoint.new(1, rgb(c[3])) })
end

local function seqAt(seq: NumberSequence, u: number): number
	local k = seq.Keypoints
	for i = 1, #k - 1 do
		local a, b = k[i], k[i + 1]
		if u <= b.Time then
			return a.Value + (b.Value - a.Value) * math.clamp((u - a.Time) / math.max(1e-6, b.Time - a.Time), 0, 1)
		end
	end
	return k[#k].Value
end

local function colorAt(seq: ColorSequence, u: number): Color3
	local k = seq.Keypoints
	for i = 1, #k - 1 do
		local a, b = k[i], k[i + 1]
		if u <= b.Time then
			return a.Value:Lerp(b.Value, math.clamp((u - a.Time) / math.max(1e-6, b.Time - a.Time), 0, 1))
		end
	end
	return k[#k].Value
end

local function sibling(name: string): any
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" then mod else nil
end

local function bodyKey(body: any): string
	return if BodyKits.Rows[body] then body else "Roadster"
end

-- Spots -------------------------------------------------------------------------------------------------------------------------------
local spotCache: { [string]: { Spot } } = {}

function PaintStars.spots(body: string?): { Spot }
	local key = bodyKey(body)
	local got = spotCache[key]
	if got then
		return got
	end
	local out: { Spot } = {}
	spotCache[key] = out
	local stars = BodyKits.get(key).stars
	if not stars then
		return out
	end
	local V = sibling(stars.visuals)
	local G = sibling(stars.geometry)
	local tris: any = nil
	if V and V.paintSurface then
		local ok, t = pcall(V.paintSurface)
		tris = if ok and type(t) == "table" then t else nil
	end
	if not tris or not G then
		return out
	end
	-- the triangles that face up (over the body's middle height) or out of its sides and ends, by area
	local list, total = {}, 0
	for _, tri in tris do
		local a, b, c = tri[1], tri[2], tri[3]
		local cr = (b - a):Cross(c - a)
		local area = cr.Magnitude / 2
		if area > 1e-4 then
			local n = cr.Unit
			local m = (a + b + c) / 3
			local kind = if n.Y > 0.35 and m.Y > 1.2 then "up"
				elseif math.abs(n.X) > 0.5 and n.X * m.X > 0 and m.Y > 0.9 then "side"
				elseif math.abs(n.Z) > 0.6 and n.Z * m.Z > 0 and m.Y > 0.9 then "end"
				else nil
			if kind then
				total += area
				table.insert(list, { a = a, b = b, c = c, n = n, kind = kind, w = total })
			end
		end
	end
	-- on the outer skin: the top chain, the side, the nose / tail face (not a jamb, a sill or anything under the glass)
	local function onSkin(kind: string, p: Vector3): boolean
		local ok, yes = pcall(function(): boolean
			if kind == "up" then
				return p.Y >= G.edgeY(p.X, p.Z) - 0.08
			elseif kind == "side" then
				return math.abs(p.X) >= G.sideX(p.Y, p.Z) - 0.08
			end
			return math.abs(p.Z - G.endZ(p.X, p.Y, p.Z < 0)) < 0.12
		end)
		return ok and yes == true
	end
	local rng = Random.new(PaintStars.SEED)
	local tries = 0
	while #out < PaintStars.SPOTS and tries < PaintStars.SPOTS * 30 and total > 0 do
		tries += 1
		local r = rng:NextNumber() * total
		local lo, hi = 1, #list
		while lo < hi do
			local mid = (lo + hi) // 2
			if list[mid].w < r then
				lo = mid + 1
			else
				hi = mid
			end
		end
		local e = list[lo]
		local u, v = rng:NextNumber(), rng:NextNumber()
		if u + v > 1 then
			u, v = 1 - u, 1 - v
		end
		local p = e.a + (e.b - e.a) * u + (e.c - e.a) * v
		local far = true
		for _, s in out do
			if (s.p - p).Magnitude < PaintStars.GAP then
				far = false
				break
			end
		end
		if far and onSkin(e.kind, p) then
			table.insert(out, { p = p, n = e.n })
		end
	end
	return out
end

-- The body's top line (the geometry's top chain: hood, canopy, deck), a row every 0.5 studs of z, for the previews' hidden test.
local tops: { [string]: any } = {}
local function topOf(key: string): any
	local got = tops[key]
	if got ~= nil then
		return got or nil
	end
	tops[key] = false
	local stars = BodyKits.get(key).stars
	local G = stars and sibling(stars.geometry)
	if not G or not G.profile or not G.P then
		return nil
	end
	local z0, z1, step = G.P.ZNOSE, G.P.ZTAIL, 0.5
	local rows = {}
	local i = 0
	while z0 + i * step <= z1 + 1e-6 do
		local ok, pts, ix = pcall(G.profile, z0 + i * step)
		local line: any = false
		if ok and type(pts) == "table" and type(ix) == "table" and type(ix.iK) == "number" then
			line = {}
			for j = 1, ix.iK do
				line[j] = Vector2.new(pts[j][1], pts[j][2])
			end
		end
		i += 1
		rows[i] = line
	end
	got = { z0 = z0, step = step, rows = rows }
	tops[key] = got
	return got
end

-- Does the body's top come between p and the eye (both in the root frame)?
local function hidden(top: any, p: Vector3, eye: Vector3): boolean
	if not top then
		return false
	end
	local d = eye - p
	local len = d.Magnitude
	if len < 0.5 then
		return false
	end
	local dir = d / len
	local s = 0.3
	while s < math.min(len, 18) do
		local q = p + dir * s
		if q.Y > 4.5 then
			break -- above everything on the car
		end
		local line = top.rows[math.floor((q.Z - top.z0) / top.step + 0.5) + 1]
		if line then
			local n = #line
			local ax = math.abs(q.X)
			if n >= 2 and ax <= line[n].X then
				local y = line[n].Y
				for j = 1, n - 1 do
					local a, b = line[j], line[j + 1]
					if ax <= b.X and b.X > a.X then
						y = a.Y + (b.Y - a.Y) * math.clamp((ax - a.X) / (b.X - a.X), 0, 1)
						break
					end
				end
				if q.Y < y - 0.03 then
					return true
				end
			end
		end
		s += 0.35
	end
	return false
end
PaintStars.debugHidden = function(body: string?, p: Vector3, eye: Vector3): boolean -- (Studio checks)
	return hidden(topOf(bodyKey(body)), p, eye)
end

-- World cars ----------------------------------------------------------------------------------------------------------------------
local function emitter(look: any, glint: boolean, at: Attachment): ParticleEmitter
	local T = if glint then look.flash else look.twinkle
	local e = Instance.new("ParticleEmitter")
	e.Name = if glint then "PaintGlint" else "PaintTwinkle"
	e.Texture = TEXTURE
	e.Rate = 0 -- emitted one at a time by step()
	e.LockedToPart = true -- rides with the car
	e.Speed = NumberRange.new(0)
	e.Lifetime = NumberRange.new(T.life[1], T.life[2])
	e.Size = sizeSeq(look, glint)
	e.Transparency = alphaSeq(glint)
	e.Color = colorSeq(look)
	e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, T.brightness
	e.ZOffset = look.zOffset
	e.Rotation = NumberRange.new(0, 90)
	e.RotSpeed = if glint then NumberRange.new(-70, 70) else NumberRange.new(-18, 18)
	e.Parent = at
	return e
end

-- A visual's stars: `slots` attachments on its root, each a twinkle and a glint emitter (nothing shows until step()).
function PaintStars.attach(visual: Model, look: any, key: string?): any
	local root = visual and visual.PrimaryPart
	if not root or not look then
		return nil
	end
	local st = { key = key, look = look, body = bodyKey(visual:GetAttribute("Body")), slots = {}, acc = 0, last = nil :: number?, emitted = 0 }
	for i = 1, look.slots do
		local a = Instance.new("Attachment")
		a.Name = "PaintStar"
		a.Parent = root
		st.slots[i] = { a = a, twinkle = emitter(look, false, a), glint = emitter(look, true, a), free = 0 }
	end
	return st
end

-- t = os.clock(); k = the particle share for this car now (0 = none).
function PaintStars.step(st: any, t: number, k: number)
	if not st then
		return
	end
	local last = st.last or t
	st.last = t
	if k <= 0 then
		st.acc = 0
		return
	end
	local spots = PaintStars.spots(st.body)
	if #spots == 0 then
		return
	end
	local look = st.look
	st.acc = math.min(st.acc + math.min(t - last, 0.25) * look.rate * k, look.slots)
	while st.acc >= 1 do
		local slot = nil
		for _, s in st.slots do
			if t >= s.free then
				slot = s
				break
			end
		end
		if not slot then
			break
		end
		st.acc -= 1
		local sp = spots[math.random(1, #spots)]
		slot.a.Position = sp.p + sp.n * look.lift
		local glint = math.random() < look.glint
		local e = if glint then slot.glint else slot.twinkle
		e:Emit(1)
		slot.free = t + (if glint then look.flash.life[2] else look.twinkle.life[2]) + 0.05
		st.emitted += 1
	end
end

function PaintStars.clear(st: any)
	if st then
		for _, s in st.slots do
			s.a:Destroy()
		end
		table.clear(st.slots)
	end
end

-- The shop's 3D views -------------------------------------------------------------------------------------------------------------
-- box: the view's frame (the images go in it, over the ViewportFrame vp); car: the copy in vp's WorldModel (it stands still).
function PaintStars.overlay(box: GuiObject, vp: ViewportFrame, car: Model, look: any, body: string?): (() -> ())?
	local root = car and car.PrimaryPart
	if not root or not look then
		return nil
	end
	local key = bodyKey(body)
	local rootCf = root.CFrame
	local slots = {}
	for i = 1, look.slots do
		local imgs = {}
		for j = 1, 2 do
			local img = Instance.new("ImageLabel")
			img.Name = "PaintStar"
			img.BackgroundTransparency = 1
			img.Image = TEXTURE
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.ImageTransparency = 1
			img.ZIndex = 3 -- over the view (2), under the bucket badge and the plate
			img.Active = false
			img.Visible = false
			img.Parent = box
			imgs[j] = img
		end
		slots[i] = { imgs = imgs, born = 0, life = 0, spot = nil :: Spot?, glint = false, rot = 0, spin = 0 }
	end
	local sizes = { [false] = sizeSeq(look, false), [true] = sizeSeq(look, true) }
	local alphas = { [false] = alphaSeq(false), [true] = alphaSeq(true) }
	local colors = colorSeq(look)
	local WHITE = Color3.new(1, 1, 1)
	local acc, last = 0, nil :: number?
	return function()
		local cam = vp.CurrentCamera
		if not cam or not box.Parent then
			return
		end
		local now = os.clock()
		local dt = if last then math.min(now - last, 0.25) else 0
		last = now
		local sz = vp.AbsoluteSize
		if sz.X < 2 or sz.Y < 2 then
			return
		end
		local aspect = sz.X / sz.Y
		local tanH = math.tan(math.rad(cam.FieldOfView / 2))
		local spots = PaintStars.spots(key)
		acc = math.min(acc + dt * look.rate, look.slots)
		if acc >= 1 and #spots > 0 then
			local eye = rootCf:PointToObjectSpace(cam.CFrame.Position)
			for _, s in slots do
				if now - s.born >= s.life then
					-- a spot on the side facing the camera that the body's top doesn't hide (a few tries)
					for _ = 1, 8 do
						local sp = spots[math.random(1, #spots)]
						local at = sp.p + sp.n * look.lift
						local to = eye - at
						if to.Magnitude > 0.5 and sp.n:Dot(to.Unit) > 0.15 and not hidden(topOf(key), at, eye) then
							s.spot, s.born = sp, now
							s.glint = math.random() < look.glint
							local L = if s.glint then look.flash.life else look.twinkle.life
							s.life = L[1] + (L[2] - L[1]) * math.random()
							s.rot = math.random() * 90
							s.spin = (math.random() * 2 - 1) * (if s.glint then 70 else 18)
							acc -= 1
							break
						end
					end
					break
				end
			end
		end
		for _, s in slots do
			local u = if s.life > 0 then (now - s.born) / s.life else 1
			local sp = s.spot
			local on = sp ~= nil and u < 1
			local x, y, h = 0, 0, 0
			if sp and on then
				local lp = cam.CFrame:PointToObjectSpace(rootCf:PointToWorldSpace(sp.p + sp.n * look.lift))
				if lp.Z < -0.05 then
					local depth = -lp.Z
					x = 0.5 + (lp.X / depth) / (tanH * aspect) * 0.5
					y = 0.5 - (lp.Y / depth) / tanH * 0.5
					h = seqAt(sizes[s.glint], u) * (look.overlayScale or 1) / (2 * depth * tanH) -- the star's studs as a share of the view's height
				else
					on = false
				end
			end
			for j, img in s.imgs do
				if on then
					local k = if j == 1 then 1 else 0.5 -- the second: a white core
					img.Position = UDim2.fromScale(x, y)
					img.Size = UDim2.fromScale(h * k / aspect, h * k)
					img.Rotation = s.rot + s.spin * (now - s.born)
					img.ImageTransparency = seqAt(alphas[s.glint], u)
					img.ImageColor3 = if j == 1 then colorAt(colors, u) else WHITE
				end
				if img.Visible ~= on then
					img.Visible = on
				end
			end
		end
	end
end

return PaintStars
