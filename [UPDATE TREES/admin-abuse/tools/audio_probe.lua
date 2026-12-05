-- Reads sounds without ears (memory: roblox-judge-audio-without-ears): whether an id loads here, its length, its loudness across the file, and
-- at its loudest moment how the energy splits under 300 Hz / 300-3000 / over 3000. Edit mode; nothing in the place, no test. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/audio_probe.lua", true))()({ 9119165140, ... }, { windows = 16 })
-- A few ids a call: each window is a waveform read, and a call over about 29 s fails.
local RATE = 48000
local N = 4096 -- samples a window, 85 ms

local function db(x)
	return if x > 1e-6 then 20 * math.log10(x) else -120
end

-- energy by band, from a window of samples: a simple one-pole split (good enough to tell a thump from a hiss)
local function bands(s)
	local lowA = 1 - math.exp(-2 * math.pi * 300 / RATE)
	local highA = 1 - math.exp(-2 * math.pi * 3000 / RATE)
	local lp1, lp2 = 0, 0
	local eLow, eMid, eHigh = 0, 0, 0
	for i = 1, #s do
		local x = s[i]
		lp1 += (x - lp1) * lowA
		lp2 += (x - lp2) * highA
		eLow += lp1 * lp1
		local m = lp2 - lp1
		eMid += m * m
		local h = x - lp2
		eHigh += h * h
	end
	local total = math.max(eLow + eMid + eHigh, 1e-12)
	return math.floor(eLow / total * 100 + 0.5), math.floor(eMid / total * 100 + 0.5), math.floor(eHigh / total * 100 + 0.5)
end

return function(ids, opts)
	opts = opts or {}
	local windows = opts.windows or 16
	local out = {}
	local holder = Instance.new("Folder")
	holder.Name = "AA_AudioProbe"
	holder.Parent = game:GetService("CoreGui") -- (it only loads in the DataModel; CoreGui is never saved)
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
		else
			local len = p.TimeLength
			local from = opts.from or 0
			local to = math.min(opts.to or len, len)
			local step = (to - from) / windows
			local levels = {}
			local best, bestAt, bestS = 0, 0, nil
			local peakAll = 0
			for w = 0, windows - 1 do
				local at = from + w * step
				local ok, s = pcall(function()
					return p:GetWaveformAsync(NumberRange.new(at, at + N / RATE), N + 1)
				end)
				if ok and s and #s > 0 then
					local e, pk = 0, 0
					for i = 1, #s do
						e += s[i] * s[i]
						pk = math.max(pk, math.abs(s[i]))
					end
					local r = math.sqrt(e / #s)
					peakAll = math.max(peakAll, pk)
					table.insert(levels, math.floor(db(r) + 0.5))
					if r > best then
						best, bestAt, bestS = r, at, s
					end
				else
					table.insert(levels, "x")
				end
			end
			local low, mid, high = 0, 0, 0
			if bestS then
				low, mid, high = bands(bestS)
			end
			table.insert(out, string.format("%d: %.2f s, loudest %.0f dB at %.2f s, peak %.2f, bands L%d M%d H%d | every %.2f s from %.2f: %s", id, len, db(best), bestAt, peakAll, low, mid, high, step, from, table.concat(levels, " ")))
		end
		p:Destroy()
	end
	holder:Destroy()
	return table.concat(out, "\n")
end
