-- Measures the film's sound files for tools\film_loudness.py, in edit mode (memory roblox-judge-audio-without-ears: an AudioPlayer under CoreGui,
-- GetWaveformAsync = the raw 48 kHz samples, at most 8192 a call). Reads admin-abuse\measure\plan.json; posts JSON to a local save server.
--   local HS = game:GetService("HttpService")
--   local M = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/film_measure.lua", true))()
--   M({ mode = "lengths", post = "http://127.0.0.1:58799/" })                 -> lengths.json: { [id] = seconds }
--   M({ mode = "blocks", from = 1, upto = 10, post = "http://127.0.0.1:58799/" }) -> measure_<from>.json: per id { id, length, blocks = { [k] = { low, mid, high } } }
-- A block = 0.1 s of the file from k * 0.1: the K-weighted (ITU-R BS.1770, as loudness meters use) mean square of the samples, split into
-- under 400 Hz / 400 Hz - 4 kHz / over 4 kHz (one-pole splits, so an EqualizerSoundEffect's three gains can be applied to it), read with 20 ms
-- of the file before it so the filters have settled. Stops before about 24 s of work so a call stays under Studio's limit (more = another call).
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local RATE = 48000
local PLAN = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/measure/plan.json"

local function player(id: number): AudioPlayer?
	local p = Instance.new("AudioPlayer")
	p.Asset = "rbxassetid://" .. id
	p.Parent = CoreGui
	local t0 = os.clock()
	while not p.IsReady and os.clock() - t0 < 6 do
		task.wait(0.05)
	end
	if not p.IsReady then
		p:Destroy()
		return nil
	end
	return p
end

-- K-weighting at 48 kHz (BS.1770): a high shelf, then a high pass
local S1 = { 1.53512485958697, -2.69169618940638, 1.19839281085285, -1.69065929318241, 0.73248077421585 }
local S2 = { 1.0, -2.0, 1.0, -1.99004745483398, 0.99007225036621 }
local LP400 = 1 - math.exp(-2 * math.pi * 400 / RATE)
local LP4K = 1 - math.exp(-2 * math.pi * 4000 / RATE)

local function measureBlock(p: AudioPlayer, t0: number, len: number): { number }?
	local pre = 0.02
	local a = math.max(0, t0 - pre)
	local b = math.min(len, t0 + 0.1)
	if b - a < 0.01 then
		return nil
	end
	local n = math.floor((b - a) * RATE + 0.5)
	local ok, s = pcall(function()
		return p:GetWaveformAsync(NumberRange.new(a, b), n + 1)
	end)
	if not ok or not s or #s < 16 then
		return nil
	end
	local skip = math.floor((t0 - a) * RATE + 0.5)
	local x1, x2, y1, y2 = 0, 0, 0, 0
	local u1, u2, z1, z2 = 0, 0, 0, 0
	local l1, l2 = 0, 0
	local eL, eM, eH, cnt = 0, 0, 0, 0
	for i = 1, #s do
		local x = s[i]
		local y = S1[1] * x + S1[2] * x1 + S1[3] * x2 - S1[4] * y1 - S1[5] * y2
		x2, x1, y2, y1 = x1, x, y1, y
		local z = S2[1] * y + S2[2] * u1 + S2[3] * u2 - S2[4] * z1 - S2[5] * z2
		u2, u1, z2, z1 = u1, y, z1, z
		l1 += (z - l1) * LP400
		l2 += (z - l2) * LP4K
		if i > skip then
			local lo, mid, hi = l1, l2 - l1, z - l2
			eL += lo * lo
			eM += mid * mid
			eH += hi * hi
			cnt += 1
		end
	end
	if cnt == 0 then
		return nil
	end
	return { eL / cnt, eM / cnt, eH / cnt }
end

return function(opts)
	opts = opts or {}
	local plan = HS:JSONDecode(HS:GetAsync(PLAN, true))
	local started = os.clock()
	if opts.mode == "lengths" then
		local out, bad = {}, {}
		local left = #plan.items
		for _, it in plan.items do
			task.spawn(function()
				local p = player(it.id)
				if p then
					out[tostring(it.id)] = p.TimeLength
					p:Destroy()
				else
					table.insert(bad, it.id)
				end
				left -= 1
			end)
		end
		while left > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
		if opts.post then
			HS:PostAsync(opts.post .. "lengths.json", HS:JSONEncode(out), Enum.HttpContentType.ApplicationJson)
		end
		return { got = #plan.items - #bad - left, notReady = bad, left = left }
	end
	-- blocks: items from..upto (1-based), stopping early if time runs short
	local results = {}
	local done = 0
	local last = opts.from or 1
	for i = opts.from or 1, math.min(opts.upto or #plan.items, #plan.items) do
		if os.clock() - started > (opts.budget or 22) then
			break
		end
		local it = plan.items[i]
		local p = player(it.id)
		local row = { id = it.id, length = 0, blocks = {} }
		if p then
			row.length = p.TimeLength
			for _, k in it.blocks do
				local t = k * plan.block
				if t < p.TimeLength then
					local e = measureBlock(p, t, p.TimeLength)
					if e then
						row.blocks[tostring(k)] = e
						done += 1
					end
				end
			end
			p:Destroy()
		else
			row.notReady = true
		end
		table.insert(results, row)
		last = i
	end
	if opts.post then
		HS:PostAsync(opts.post .. "measure_" .. (opts.from or 1) .. ".json", HS:JSONEncode(results), Enum.HttpContentType.ApplicationJson)
	end
	return { items = #results, last = last, blocks = done, seconds = math.floor((os.clock() - started) * 10) / 10 }
end
