-- Reads short voice clips without ears (memory: roblox-judge-audio-without-ears): whether an id loads, its length, where the voice is
-- (25 ms loudness windows), how high it is (median pitch of the voiced frames, by autocorrelation on a 16 kHz copy), and the mouth curve the
-- film uses (RMS^0.7 every 1/15 s, the loudest = 1, as Config.Voices env). Edit mode; nothing in the place, no test. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/voice_probe.lua", true))()({ 109141386783978, ... })
-- opts: { from = s, to = s, speed = x } read a part of a file as it plays at that speed (the curve's times are the played ones).
local RATE = 48000
local CHUNK = 8000 -- samples a waveform read (it returns at most 8192)

local function db(x)
	return if x > 1e-6 then 20 * math.log10(x) else -120
end

local function readAll(p: AudioPlayer, from: number, to: number): { number }
	local out = {}
	local t = from
	while t < to - 1e-4 do
		local n = math.min(CHUNK, math.floor((to - t) * RATE + 0.5))
		if n < 16 then
			break
		end
		local ok, s = pcall(function()
			return p:GetWaveformAsync(NumberRange.new(t, t + n / RATE), n + 1)
		end)
		if not ok or type(s) ~= "table" then
			break
		end
		for i = 1, math.min(n, #s) do
			out[#out + 1] = s[i]
		end
		for _ = #s + 1, n do
			out[#out + 1] = 0
		end
		t += n / RATE
	end
	return out
end

-- pitch of one frame (16 kHz samples), 0 = unvoiced
local function pitchOf(x: { number }, i0: number, n: number): number
	local mean = 0
	for i = i0, i0 + n - 1 do
		mean += x[i]
	end
	mean /= n
	local e0 = 0
	for i = i0, i0 + n - 1 do
		local v = x[i] - mean
		e0 += v * v
	end
	if e0 < 1e-9 then
		return 0
	end
	local best, bestLag = 0, 0
	local minLag, maxLag = math.floor(16000 / 900), math.floor(16000 / 80)
	for lag = minLag, maxLag do
		local c, ea, eb = 0, 0, 0
		for i = i0, i0 + n - 1 - lag do
			local a, b = x[i] - mean, x[i + lag] - mean
			c += a * b
			ea += a * a
			eb += b * b
		end
		local r = c / math.sqrt(math.max(ea * eb, 1e-12))
		if r > best then
			best, bestLag = r, lag
		end
	end
	if best < 0.55 or bestLag == 0 then
		return 0
	end
	return 16000 / bestLag
end

return function(ids, opts)
	opts = opts or {}
	local out = {}
	local holder = Instance.new("Folder")
	holder.Name = "AA_VoiceProbe"
	holder.Parent = game:GetService("CoreGui") -- (it only loads in the DataModel; CoreGui is never saved)
	for _, id in ids do
		local p = Instance.new("AudioPlayer")
		p.Asset = "rbxassetid://" .. id
		p.Parent = holder
		local t0 = os.clock()
		while not p.IsReady and os.clock() - t0 < 5 do
			task.wait(0.05)
		end
		if not p.IsReady then
			out[tostring(id)] = { loaded = false }
		else
			local len = p.TimeLength
			local from, to = opts.from or 0, math.min(opts.to or len, len, 6)
			local s = readAll(p, from, to)
			local speed = opts.speed or 1
			-- loudness windows (25 ms)
			local W = math.floor(RATE * 0.025)
			local rms, peak = {}, 0
			for w = 0, math.floor(#s / W) - 1 do
				local e = 0
				for i = w * W + 1, w * W + W do
					e += s[i] * s[i]
				end
				local r = math.sqrt(e / W)
				rms[#rms + 1] = r
				peak = math.max(peak, r)
			end
			-- where the voice is: windows within 30 dB of the loudest, gaps under 60 ms closed
			local segs = {}
			local on = nil
			for i, r in rms do
				local loud = db(r) > db(peak) - 30
				if loud and not on then
					on = i
				elseif not loud and on then
					table.insert(segs, { on, i - 1 })
					on = nil
				end
			end
			if on then
				table.insert(segs, { on, #rms })
			end
			local merged = {}
			for _, sg in segs do
				local last = merged[#merged]
				if last and (sg[1] - last[2]) * 0.025 < 0.06 then
					last[2] = sg[2]
				else
					table.insert(merged, { sg[1], sg[2] })
				end
			end
			local segText = {}
			for _, sg in merged do
				table.insert(segText, string.format("%.2f-%.2f", (from + (sg[1] - 1) * 0.025) / speed, (from + sg[2] * 0.025) / speed))
			end
			-- pitch: a 16 kHz copy, 40 ms frames on the loud windows
			local d = {}
			for i = 1, #s - 2, 3 do
				d[#d + 1] = (s[i] + s[i + 1] + s[i + 2]) / 3
			end
			local pitches = {}
			local FN = 640 -- 40 ms at 16 kHz
			for f = 0, math.floor(#d / FN) - 1 do
				local w = math.floor(f * FN * 3 / W) + 1
				if rms[w] and db(rms[w]) > db(peak) - 18 then
					local hz = pitchOf(d, f * FN + 1, FN)
					if hz > 0 then
						table.insert(pitches, hz)
					end
				end
			end
			table.sort(pitches)
			local median = if #pitches > 0 then pitches[math.floor(#pitches / 2) + 1] else 0
			-- the mouth curve at 15 a second of played time
			local env = {}
			local step = speed / 15 -- file seconds per value
			local maxv = 0
			local vals = {}
			local tt = 0
			while from + tt < to do
				local i0 = math.floor(tt * RATE) + 1
				local i1 = math.min(#s, math.floor((tt + step) * RATE))
				local e, n = 0, 0
				for i = i0, i1 do
					e += s[i] * s[i]
					n += 1
				end
				local v = if n > 0 then math.sqrt(e / n) ^ 0.7 else 0
				table.insert(vals, v)
				maxv = math.max(maxv, v)
				tt += step
			end
			for _, v in vals do
				table.insert(env, math.floor(v / math.max(maxv, 1e-9) * 100 + 0.5) / 100)
			end
			out[tostring(id)] = {
				loaded = true,
				len = math.floor(len * 1000 + 0.5) / 1000,
				peakDb = math.floor(db(peak) * 10 + 0.5) / 10,
				voice = table.concat(segText, ", "),
				pitchHz = math.floor(median + 0.5),
				pitchN = #pitches,
				env = env,
			}
		end
		p:Destroy()
	end
	holder:Destroy()
	return out
end
