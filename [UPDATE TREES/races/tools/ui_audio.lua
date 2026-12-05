-- ui agent: reads race sounds without ears (memory: roblox-judge-audio-without-ears). Edit mode, nothing in the place (AudioPlayers
-- under CoreGui, never saved), no test. For each id: loads?, length, RMS / peak of its loudest 85 ms, an A-weighted-ish level
-- (an FFT of 4096 samples, Hann window, A-weighted power), the share under 400 Hz / 400-4000 / over 4000, the 3 strongest peaks
-- and spectral flatness 100 Hz - 12 kHz (0 = pure tone, 0.2+ = noise). Run with execute_luau on races.rbxl:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui_audio.lua", true))()({ 9117060347, ... })
-- opts.at = { [id] = seconds } reads that moment instead of the loudest.
local RATE = 48000
local N = 4096

local function db(x)
	return if x > 1e-6 then 20 * math.log10(x) else -120
end

-- in-place radix-2 FFT (re, im arrays, 1-based, length a power of two)
local function fft(re, im)
	local n = #re
	local j = 0 -- 0-based bit-reversed index of i - 1
	for i0 = 0, n - 1 do
		if i0 < j then
			re[i0 + 1], re[j + 1] = re[j + 1], re[i0 + 1]
			im[i0 + 1], im[j + 1] = im[j + 1], im[i0 + 1]
		end
		local m = n // 2
		while m >= 1 and j >= m do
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
				local a, b = i + k, i + k + len // 2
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

-- A-weighting gain (linear power) at f Hz
local function aw(f)
	local f2 = f * f
	local ra = (12194 ^ 2 * f2 * f2) / ((f2 + 20.6 ^ 2) * math.sqrt((f2 + 107.7 ^ 2) * (f2 + 737.9 ^ 2)) * (f2 + 12194 ^ 2))
	return (ra * 1.2589) ^ 2
end

return function(ids, opts)
	opts = opts or {}
	local out = {}
	local holder = Instance.new("Folder")
	holder.Name = "RaceUI_AudioProbe"
	holder.Parent = game:GetService("CoreGui")
	for _, id in ids do
		local p = Instance.new("AudioPlayer")
		p.Asset = "rbxassetid://" .. id
		p.Parent = holder
		local t0 = os.clock()
		while not p.IsReady and os.clock() - t0 < 4 do
			task.wait(0.05)
		end
		if not p.IsReady then
			table.insert(out, id .. ": DID NOT LOAD")
			continue
		end
		local len = p.TimeLength
		-- the loudest window (12 steps over the file), unless asked
		local at = opts.at and opts.at[id]
		local best, bestS, bestAt = -1, nil, 0
		local steps = if at then 1 else 12
		for k = 0, steps - 1 do
			local t = at or (math.max(0, len - N / RATE) * k / math.max(1, steps - 1))
			local ok, s = pcall(function()
				return p:GetWaveformAsync(NumberRange.new(t, t + N / RATE), N + 1)
			end)
			if ok and s and #s > 100 then
				local e = 0
				for i = 1, #s do
					e += s[i] * s[i]
				end
				local r = math.sqrt(e / #s)
				if r > best then
					best, bestS, bestAt = r, s, t
				end
			end
		end
		if not bestS then
			table.insert(out, id .. ": no samples")
			continue
		end
		local peak = 0
		for i = 1, #bestS do
			peak = math.max(peak, math.abs(bestS[i]))
		end
		local re, im = table.create(N, 0), table.create(N, 0)
		for i = 1, N do
			local x = bestS[i] or 0
			re[i] = x * (0.5 - 0.5 * math.cos(2 * math.pi * (i - 1) / (N - 1)))
		end
		fft(re, im)
		local pw = {}
		local total, aTotal, low, mid, high, logSum, cnt, sum = 0, 0, 0, 0, 0, 0, 0, 0
		for k = 2, N // 2 do
			local f = (k - 1) * RATE / N
			local p2 = (re[k] * re[k] + im[k] * im[k]) / (N * N) * 8 / 3 * 2
			pw[k] = p2
			total += p2
			aTotal += p2 * aw(f)
			if f < 400 then low += p2 elseif f < 4000 then mid += p2 else high += p2 end
			if f >= 100 and f <= 12000 then
				logSum += math.log(p2 + 1e-14)
				sum += p2 + 1e-14
				cnt += 1
			end
		end
		local flat = math.exp(logSum / cnt) / (sum / cnt)
		local peaks = {}
		for k = 3, N // 2 - 1 do
			if pw[k] > pw[k - 1] and pw[k] >= pw[k + 1] then
				table.insert(peaks, k)
			end
		end
		table.sort(peaks, function(x, y) return pw[x] > pw[y] end)
		local tops = {}
		for i = 1, math.min(3, #peaks) do
			table.insert(tops, string.format("%d Hz", (peaks[i] - 1) * RATE / N))
		end
		local tot = math.max(total, 1e-14)
		local weighted = 10 * math.log10(aTotal + 1e-14)
		local flatOut = flat
		local bandsOut = string.format("L%d M%d H%d", low / tot * 100 + 0.5, mid / tot * 100 + 0.5, high / tot * 100 + 0.5)
		table.insert(out, string.format("%d: %.2f s, loudest at %.2f s: rms %.1f dB, peak %.2f, A-weighted %.1f dB, %s, tops %s, flatness %.2f",
			id, len, bestAt, db(best), peak, weighted, bandsOut, table.concat(tops, " / "), flatOut))
	end
	holder:Destroy()
	return table.concat(out, "\n")
end
