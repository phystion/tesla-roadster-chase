-- TALK tool (edit mode, light; nothing goes in the place: the AudioPlayers sit in CoreGui): sends the voice's sound files
-- (TalkPanel.VOICE's four + the user's reference 110943912384377) as raw waveforms to a local POST receiver, for
-- tools/talk_voice_analyse.py (the pitch analysis runs there, in numpy: YIN in Luau would hold Studio for seconds).
-- Each file: AudioPlayer:GetWaveformAsync at opts.rate (32 kHz) in 0.25 s pieces (one call returns at most ~8192
-- samples), posted as text to <opts.url>voice_<id>.txt: line 1 the rate, line 2 the length (s), line 3 the sample count,
-- then the samples x 32767, comma-separated.
-- Run (a receiver first: python -I talk_recv.py, port 58797, writes talk_recv/<name>):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/talk_voice_export.lua", true))()(opts)
-- opts: ids = { id, ... }, rate = 32000, url = "http://127.0.0.1:58797/"
return function(opts)
	opts = opts or {}
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist only")
	local HS = game:GetService("HttpService")
	local CoreGui = game:GetService("CoreGui")
	local RATE = opts.rate or 32000
	local PIECE = 8000 / RATE
	local url = opts.url or "http://127.0.0.1:58797/"
	local ids = opts.ids or { 117138471132867, 78566355879660, 136969027013552, 5646714647, 110943912384377 }
	local out = {}
	for _, id in ids do
		local ap = Instance.new("AudioPlayer")
		ap.Asset = "rbxassetid://" .. id
		ap.Parent = CoreGui
		local t0 = os.clock()
		while not ap.IsReady and os.clock() - t0 < 12 do
			task.wait(0.05)
		end
		if not ap.IsReady then
			table.insert(out, string.format("%d: not ready", id))
			ap:Destroy()
			continue
		end
		local len = ap.TimeLength
		local parts = {}
		local n = 0
		local t = 0
		while t < len - 1e-6 do
			local t1 = math.min(len, t + PIECE)
			local count = math.max(8, math.floor((t1 - t) * RATE + 0.5))
			local w = ap:GetWaveformAsync(NumberRange.new(t, t1), count)
			local strs = table.create(#w)
			for i, v in w do
				strs[i] = tostring(math.floor(v * 32767 + 0.5))
			end
			table.insert(parts, table.concat(strs, ","))
			n += #w
			t = t1
			task.wait() -- (one piece a frame: Studio stays responsive)
		end
		ap:Destroy()
		local body = string.format("%d\n%.6f\n%d\n", RATE, len, n) .. table.concat(parts, ",")
		local ok, res = pcall(function()
			return HS:PostAsync(url .. "voice_" .. id .. ".txt", body, Enum.HttpContentType.TextPlain)
		end)
		table.insert(out, string.format("%d: %.3f s, %d samples, %s", id, len, n, if ok then tostring(res) else "POST FAILED " .. tostring(res)))
	end
	return table.concat(out, "\n")
end
