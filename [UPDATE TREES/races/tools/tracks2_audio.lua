-- races-tracks (tracks2): A-weighted loudness of sound ids, without ears (memory: roblox-judge-audio-without-ears).
-- Edit mode, nothing saved (the AudioPlayers live under CoreGui and are removed). For each id: length, and over windows of
-- 8192 samples (170 ms at 48 kHz, Hann, radix-2 FFT): the loudest window's A-weighted level (dBA, full scale = 0) and the
-- energy mean of the windows within 12 dB of it ("body"). Optional volume / speed per id to read a sound as it is played
-- (speed shifts the spectrum and shortens the file).
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/tracks2_audio.lua", true))()(
--       { { id = 123796710194563, vol = 1 }, ... }, { hop = 0.06 })
local RATE = 48000
local N = 8192

local function fft(re: { number }, im: { number })
	local n = #re
	local j = 1
	for i = 1, n - 1 do
		if i < j then
			re[i], re[j] = re[j], re[i]
			im[i], im[j] = im[j], im[i]
		end
		local m = n // 2
		while m >= 1 and j > m do
			j -= m
			m //= 2
		end
		j += m
	end
	local len = 2
	while len <= n do
		local ang = -2 * math.pi / len
		local wr, wi = math.cos(ang), math.sin(ang)
		for i = 1, n, len do
			local cr, ci = 1, 0
			for k = 0, len // 2 - 1 do
				local a = i + k
				local b = a + len // 2
				local tr = re[b] * cr - im[b] * ci
				local ti = re[b] * ci + im[b] * cr
				re[b], im[b] = re[a] - tr, im[a] - ti
				re[a], im[a] = re[a] + tr, im[a] + ti
				cr, ci = cr * wr - ci * wi, cr * wi + ci * wr
			end
		end
		len *= 2
	end
end

local function aWeight(f: number): number
	if f < 10 then
		return 0
	end
	local f2 = f * f
	local ra = (12194 ^ 2 * f2 * f2) / ((f2 + 20.6 ^ 2) * math.sqrt((f2 + 107.7 ^ 2) * (f2 + 737.9 ^ 2)) * (f2 + 12194 ^ 2))
	local db = 20 * math.log10(ra) + 2.0
	return 10 ^ (db / 10) -- power gain
end

local AW = {}
for k = 0, N // 2 do
	AW[k] = aWeight(k * RATE / N)
end
local HANN = {}
local hannPow = 0
for i = 1, N do
	HANN[i] = 0.5 - 0.5 * math.cos(2 * math.pi * (i - 1) / (N - 1))
	hannPow += HANN[i] * HANN[i]
end

local function db(x: number): number
	return if x > 1e-12 then 10 * math.log10(x) else -120
end

-- A-weighted mean square of one window (samples s, scaled by vol)
local function windowA(s: { number }, vol: number, speed: number): (number, number)
	local re, im = table.create(N, 0), table.create(N, 0)
	local raw = 0
	for i = 1, N do
		local x = (s[i] or 0) * vol
		raw += x * x
		re[i] = x * HANN[i]
	end
	fft(re, im)
	local sum = 0
	for k = 1, N // 2 do
		local p = re[k + 1] * re[k + 1] + im[k + 1] * im[k + 1]
		-- played at `speed`, a bin's frequency is speed x its own
		local f = k * RATE / N * speed
		sum += p * aWeight(f)
	end
	-- Parseval with the window: mean square = 2 * sum / (N * sum(w^2))
	return 2 * sum / (N * hannPow), raw / N
end

-- opts.mix = true: the ids are layers played together (each at its vol, speed 1, started `delay` s late); report the
-- mix's loudest A-weighted window and its body like a single sound.
local function mixed(list: { any }, hop: number, holder: Instance): any
	local players = {}
	local len = 0
	for _, e in list do
		local p = Instance.new("AudioPlayer")
		p.Asset = "rbxassetid://" .. e.id
		p.Parent = holder
		local t0 = os.clock()
		while not p.IsReady and os.clock() - t0 < 5 do
			task.wait(0.05)
		end
		if not p.IsReady then
			return { err = e.id .. " DID NOT LOAD" }
		end
		table.insert(players, { p = p, vol = e.vol or 1, delay = e.delay or 0, len = p.TimeLength })
		len = math.max(len, p.TimeLength + (e.delay or 0))
	end
	local wins = {}
	local at = 0
	while at + N / RATE <= len + 0.05 and #wins < 26 do
		local sum = table.create(N, 0)
		for _, L in players do
			local from = at - L.delay
			if from + N / RATE > 0 and from < L.len then
				-- the part of this window the layer covers (whole samples at 48 kHz)
				local a = math.max(from, 0)
				local b = math.min(from + N / RATE, L.len)
				local n = math.floor((b - a) * RATE)
				if n > 64 then
					local ok, s = pcall(function()
						return L.p:GetWaveformAsync(NumberRange.new(a, a + n / RATE), n + 1)
					end)
					if ok and s then
						local off = math.floor((a - from) * RATE)
						for i = 1, math.min(#s, N - off) do
							sum[off + i] += s[i] * L.vol
						end
					end
				end
			end
		end
		local A = windowA(sum, 1, 1)
		table.insert(wins, { t = at, a = A })
		at += hop
	end
	local best, bestT = 0, 0
	for _, w in wins do
		if w.a > best then
			best, bestT = w.a, w.t
		end
	end
	local body, nb = 0, 0
	for _, w in wins do
		if w.a >= best * 10 ^ (-12 / 10) then
			body += w.a
			nb += 1
		end
	end
	body = if nb > 0 then body / nb else 0
	return { mix = true, loudestA = math.floor(db(best) * 10) / 10, at = math.floor(bestT * 100) / 100, bodyA = math.floor(db(body) * 10) / 10, bodySec = math.floor(nb * hop * 100) / 100 }
end

return function(list: { any }, opts: any?)
	opts = opts or {}
	local hop = opts.hop or 0.06
	local holder = Instance.new("Folder")
	holder.Name = "Tracks2_AudioProbe"
	holder.Parent = game:GetService("CoreGui")
	if opts.mix then
		local r = mixed(list, hop, holder)
		holder:Destroy()
		return game:GetService("HttpService"):JSONEncode(r)
	end
	local out = {}
	for _, e in list do
		local id = e.id
		local vol = e.vol or 1
		local speed = e.speed or 1
		local p = Instance.new("AudioPlayer")
		p.Asset = "rbxassetid://" .. id
		p.Parent = holder
		local t0 = os.clock()
		while not p.IsReady and os.clock() - t0 < 5 do
			task.wait(0.05)
		end
		if not p.IsReady then
			table.insert(out, { id = id, err = "DID NOT LOAD" })
			continue
		end
		local len = p.TimeLength
		local wins = {}
		local at = 0
		while at + N / RATE <= len + 0.05 and #wins < 24 do
			local ok, s = pcall(function()
				return p:GetWaveformAsync(NumberRange.new(at, at + N / RATE), N + 1)
			end)
			if ok and s and #s > 100 then
				local a, r = windowA(s, vol, speed)
				table.insert(wins, { t = at, a = a, r = r })
			end
			at += hop
		end
		local best = 0
		local bestT = 0
		local rawBest = 0
		for _, w in wins do
			if w.a > best then
				best, bestT = w.a, w.t
			end
			rawBest = math.max(rawBest, w.r)
		end
		local body, nb = 0, 0
		for _, w in wins do
			if w.a >= best * 10 ^ (-12 / 10) then
				body += w.a
				nb += 1
			end
		end
		body = if nb > 0 then body / nb else 0
		table.insert(out, {
			id = id, vol = vol, speed = speed, len = math.floor(len * 1000) / 1000,
			loudestA = math.floor(db(best) * 10) / 10, at = math.floor(bestT / speed * 100) / 100,
			bodyA = math.floor(db(body) * 10) / 10, bodyWindows = nb,
			-- the body's length in played seconds (how long it reads as loud)
			bodySec = math.floor(nb * hop / speed * 100) / 100,
			loudestRms = math.floor(db(rawBest) * 10) / 10,
		})
	end
	holder:Destroy()
	return game:GetService("HttpService"):JSONEncode(out)
end
