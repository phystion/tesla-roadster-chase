-- Compare-and-swap push of one round of Admin Abuse changes into this Studio (edit). Nothing is written unless every script is exactly what the round
-- started from. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/cas_push.lua", true))()({ mode = "dry" })   -- or "push"
-- opts.round (default "pre_results"): the backup folder under removed\ (its copies of the files below, and its hooks.lua = the hooks before the round).
-- Files: admin-abuse\src\<path>.luau; with a backup, Studio must hold exactly removed\<round>\<name>.luau; without one it's new (Studio has none yet).
-- Hooks (the game's own scripts): tools\hooks.lua against the round's copy; a hook whose put changed: Studio must hold the old put exactly once, it
-- becomes the new one; a new hook: its find exactly once and its mark not there yet.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local ROOT = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/"

local ROUNDS = {
	-- (pushed into the main place 11-07 03:2xZ; [TEST]'s Studio was closed then, so not there yet. The intro's own speed-up (Cinematic,
	-- IntroAudio, IntroAudioConfig) is tools\intro_rate.py's hunks, not in this round: [TEST] keeps its intro as it is until they're added)
	pre_round15 = {
		label = "Admin Abuse round 15 ([TEST]): the film x1.12, the verified badge, the all-servers fixes, the crowd's full wait (11-07)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineAudio", backup = true },
			{ path = "ReplicatedStorage/Shared/IntroCast", backup = true },
			{ path = "ServerScriptService/Services/AdminAbuseService", backup = true },
			{ path = "ServerScriptService/Lib/AdminAbuseSync", backup = true },
			{ path = "ServerScriptService/Lib/AdminRun", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminAbusePanel", backup = true },
		},
	},
	pre_round14 = {
		label = "Admin Abuse round 14 ([TEST]): the run's chase override chained, as main has it since the heist port (11-06)",
		files = {
			{ path = "ServerScriptService/Lib/AdminRun", backup = true },
		},
	},
	pre_round13 = {
		label = "Admin Abuse round 13 ([TEST]): Admin Blue's shield badges, Career Gold, ChaseService's require safe for checks (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
		},
	},
	pre_round12 = {
		label = "Admin Abuse round 12 ([TEST]): the twinkle's chime and 1 s, a beat after the officer's line, his gasp's close-up, MY CASH in [TEST] only (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineFx", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineClips", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineRig", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminAbusePanel", backup = true },
			{ path = "ServerScriptService/Services/AdminAbuseService", backup = true },
		},
	},
	pre_round11 = {
		label = "Admin Abuse round 11 ([TEST]): the run's crate marks give the crate only (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunBar", backup = true },
		},
	},
	pre_round10 = {
		label = "Admin Abuse round 10 ([TEST]): the bye holds 1.1 s more, a star twinkles on the car and it's gone (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineFx", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
		},
	},
	pre_round9 = {
		label = "Admin Abuse round 9 ([TEST]): the run bar's crate marks say 1 Crate, its last mark (the paint) in moving blues (11-06)",
		files = {
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunBar", backup = true },
		},
	},
	pre_round8b = {
		label = "Admin Abuse round 8b ([TEST]): voices played as one-shots (Woah!, the scream, Pull over!) keep their own level (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineAudio", backup = true },
		},
	},
	pre_round8 = {
		label = "Admin Abuse round 8 ([TEST]): the presenter holds his mic in his fist, the passenger quieter + his scream, the police crash shorter and quieter (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/IntroCast", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineAudio", backup = true },
		},
	},
	pre_round7c = {
		label = "Admin Abuse round 7c ([TEST]): the paint's mark pays no cash (11-06, user: \"Drop the $50K\")",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
		},
	},
	pre_round7b = {
		label = "Admin Abuse round 7b ([TEST]): a stray character out of a Config comment (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
		},
	},
	pre_round7 = {
		label = "Admin Abuse round 7 ([TEST]): panel open to all in [TEST] only, moving Admin Blue paint + EXCLUSIVE, film sound leveled, faster film start (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineAudio", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineCast", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ServerScriptService/Services/AdminAbuseService", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminBanner", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunBar", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunResults", backup = true },
		},
	},
	pre_results = {
		label = "Admin Abuse results screen + blue paint (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunResults" },
		},
	},
	pre_flicklog = {
		label = "Admin Abuse phone scene logger, Studio only (11-06)",
		files = {
			{ path = "StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController", backup = true },
		},
	},
	pre_nolog = {
		label = "Admin Abuse phone scene logger out (11-06)",
		files = {
			{ path = "StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController", backup = true },
		},
	},
	pre_round6 = {
		label = "Admin Abuse round 6: the officer's line louder, smaller bar car, the run's clock through slow moments (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunBar", backup = true },
			{ path = "ServerScriptService/Lib/AdminRun", backup = true },
		},
	},
	pre_round5 = {
		label = "Admin Abuse round 5: the chief's own hair back, x2 Cash as a message, run bar up top + bucket + car icon, caught bar under it, 10 min run (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/IntroCast", backup = true },
			{ path = "ServerScriptService/Services/AdminAbuseService", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminBanner", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunBar", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminRunResults", backup = true },
		},
	},
	pre_round4 = {
		label = "Admin Abuse round 4: yoke pull, bye cut, cop line, steady lights, settle, ordinary hair, run's first minute and bar, x2 Cash text (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineClips", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineCast", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/RunRules", backup = true },
			{ path = "ReplicatedStorage/Shared/IntroCast", backup = true },
			{ path = "ServerScriptService/Lib/AdminRun", backup = true },
			{ path = "StarterPlayer/StarterPlayerScripts/UI/AdminBanner", backup = true },
		},
		-- the game's own police from Roadster Escape\src as it is now; Studio must hold `was` (the main game's copy from before its later pushes, as this
		-- copy took it at ~07:4xZ) with the round's old hooks; it gets src's with the new hooks
		sync = {
			{ path = "ReplicatedStorage.Shared.ChaseConfig", was = "backups/2026-11-06-first-chase-gentle/pre/ChaseConfig.lua" },
			{ path = "ServerScriptService.Services.ChaseService", was = "backups/2026-11-06-first-chase-gentle/pre/ChaseService.lua" },
			{ path = "ServerScriptService.Services.PoliceService", was = "backups/2026-11-06-first-chase-gentle/pre/PoliceService.lua" },
			{ path = "ServerScriptService.Services.ArrestService", was = "backups/2026-11-06-officer-hat/pre/ArrestService.lua" },
		},
	},
	pre_steady_load = {
		label = "Admin Abuse film: steady light on the chief, black until loaded (11-06)",
		files = {
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineShots", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/CineDirector", backup = true },
			{ path = "ReplicatedStorage/Shared/AdminAbuse/Config", backup = true },
		},
	},
}

local function get(rel: string): string
	return (string.gsub(HS:GetAsync(ROOT .. rel, true), "\r", ""))
end

local function hooksFrom(rel: string): { any }
	local src = get(rel)
	local a = string.find(src, "\n-- only: optional", 1, true)
	return loadstring(string.sub(src, 1, a) .. "\nreturn HOOKS\n", "=hooks")()
end

local function count(hay: string, needle: string): number
	local n, i = 0, 1
	while true do
		local a, b = string.find(hay, needle, i, true)
		if not a then
			return n
		end
		n += 1
		i = b + 1
	end
end

local function findPath(parts: { string }): (Instance?, Instance?)
	local cur = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur and cur:FindFirstChild(parts[#parts]), cur
end

local function source(inst: Instance): string
	return (string.gsub(SES:GetEditorSource(inst), "\r", ""))
end

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local roundName = opts.round or "pre_results"
	local round = ROUNDS[roundName]
	local out = { mode = mode, rows = {}, problems = {} }
	-- never the live game (Tesla Roadster Chase, universe 10772217708, place 122379697375766): this writes into whatever Studio runs it
	if game.GameId == 10772217708 or game.PlaceId == 122379697375766 then
		out.problems = { "this Studio is the live game's place: nothing done" }
		return out
	end
	if not round then
		out.problems = { "no round " .. tostring(roundName) }
		return out
	end
	local plan = {} -- { inst?, parent?, name, now?, text, class? }
	for _, f in round.files do
		local parts = string.split(f.path, "/")
		local name = parts[#parts]
		local inst, parent = findPath(parts)
		local text = get("src/" .. f.path .. ".luau")
		local now = if inst then source(inst) else nil
		if f.backup then
			local saved = get("removed/" .. roundName .. "/" .. name .. ".luau")
			if not inst then
				table.insert(out.problems, f.path .. ": not in this Studio")
			elseif now ~= saved and now ~= text then
				table.insert(out.problems, f.path .. ": Studio isn't the backup")
			end
		elseif inst and now ~= text then
			table.insert(out.problems, f.path .. ": already in this Studio and different")
		end
		if not parent then
			table.insert(out.problems, f.path .. ": its folder isn't in this Studio")
		end
		local fn, err = loadstring(text)
		if not fn then
			table.insert(out.problems, f.path .. ": doesn't compile: " .. tostring(err))
		end
		table.insert(plan, { inst = inst, parent = parent, name = name, now = now, text = text, path = f.path })
		table.insert(out.rows, string.format("%s: %s -> %d chars%s", f.path, if now then tostring(#now) else "new", #text, if now == text then " (already)" else ""))
	end
	-- the hooks
	local old = hooksFrom("removed/" .. roundName .. "/hooks.lua")
	local new = hooksFrom("tools/hooks.lua")
	-- the game's own scripts brought up to src (round.sync): was + the old hooks must be what Studio holds; src + the new hooks goes in
	local synced = {}
	if round.sync then
		local MAIN = "http://127.0.0.1:58761/"
		local manifest = HS:JSONDecode((string.gsub(HS:GetAsync(MAIN .. "build/manifest.json", true), "\r", "")))
		local fileOf = {}
		for _, e in manifest do
			fileOf[e.path] = e.file
		end
		local function hooked(text: string, hooks: { any }, key: string): (string, { string })
			local misses = {}
			for _, h in hooks do
				if table.concat(h.path, ".") == key and not string.find(text, h.mark, 1, true) then
					if count(text, h.find) == 1 then
						local a, b = string.find(text, h.find, 1, true)
						text = string.sub(text, 1, (a :: number) - 1) .. h.put .. string.sub(text, (b :: number) + 1)
					else
						table.insert(misses, h.mark)
					end
				end
			end
			return text, misses
		end
		for _, s in round.sync do
			local inst = findPath(string.split(s.path, "."))
			local file = fileOf[s.path]
			if not inst or not file then
				table.insert(out.problems, s.path .. ": " .. (if inst then "not in the manifest" else "not in this Studio"))
				continue
			end
			local now = source(inst)
			local was, missWas = hooked((string.gsub(HS:GetAsync(MAIN .. s.was, true), "\r", "")), old, s.path)
			local text, missNew = hooked((string.gsub(HS:GetAsync(MAIN .. file, true), "\r", "")), new, s.path)
			if was ~= now then
				table.insert(out.problems, s.path .. ": Studio isn't the main game's earlier copy with its hooks (" .. #now .. " vs " .. #was .. ")")
			end
			if #missWas > 0 or #missNew > 0 then
				table.insert(out.problems, s.path .. ": hooks don't fit: " .. table.concat(missWas, ", ") .. " / " .. table.concat(missNew, ", "))
			end
			local fn, err = loadstring(text)
			if not fn then
				table.insert(out.problems, s.path .. ": doesn't compile: " .. tostring(err))
			end
			synced[s.path] = true
			table.insert(plan, { inst = inst, name = inst.Name, now = now, text = text, path = s.path })
			table.insert(out.rows, string.format("%s: synced to src, %d -> %d chars%s", s.path, #now, #text, if now == text then " (already)" else ""))
		end
	end
	local oldBy = {}
	for _, h in old do
		oldBy[table.concat(h.path, ".") .. "|" .. h.mark] = h
	end
	local byScript = {} -- path -> plan row
	for _, h in new do
		local key = table.concat(h.path, ".")
		local o = oldBy[key .. "|" .. h.mark]
		if (o and o.put == h.put and o.find == h.find) or synced[key] then
			continue
		end
		local inst = findPath(h.path)
		if not inst then
			table.insert(out.problems, key .. ": not in this Studio")
			continue
		end
		local row = byScript[key]
		if not row then
			local now = source(inst)
			row = { inst = inst, name = inst.Name, now = now, text = now, path = key }
			byScript[key] = row
			table.insert(plan, row)
		end
		if o then
			if count(row.text, h.put) == 1 and count(row.text, o.put) == 0 then
				table.insert(out.rows, key .. ": already " .. h.mark)
			elseif count(row.text, o.put) ~= 1 then
				table.insert(out.problems, key .. ": the old hook text is there " .. count(row.text, o.put) .. " times: " .. h.mark)
			else
				local a, b = string.find(row.text, o.put, 1, true)
				row.text = string.sub(row.text, 1, (a :: number) - 1) .. h.put .. string.sub(row.text, (b :: number) + 1)
				table.insert(out.rows, key .. ": changed hook " .. h.mark)
			end
		else
			if string.find(row.text, h.mark, 1, true) then
				table.insert(out.rows, key .. ": already " .. h.mark)
			elseif count(row.text, h.find) ~= 1 then
				table.insert(out.problems, key .. ": the new hook's place is there " .. count(row.text, h.find) .. " times: " .. h.mark)
			else
				local a, b = string.find(row.text, h.find, 1, true)
				row.text = string.sub(row.text, 1, (a :: number) - 1) .. h.put .. string.sub(row.text, (b :: number) + 1)
				table.insert(out.rows, key .. ": new hook " .. h.mark)
			end
		end
	end
	for key, row in byScript do
		local fn, err = loadstring(row.text)
		if not fn then
			table.insert(out.problems, key .. ": doesn't compile after the hooks: " .. tostring(err))
		end
		table.insert(out.rows, string.format("%s: %d -> %d chars", key, #row.now, #row.text))
	end
	if mode ~= "push" then
		return out
	end
	if #out.problems > 0 then
		out.refused = "problems above: nothing written"
		return out
	end
	CHS:SetWaypoint("Before " .. round.label)
	local wrote = 0
	for _, p in plan do
		if p.now == p.text then
			continue
		end
		local inst = p.inst
		if not inst then
			local m = Instance.new("ModuleScript")
			m.Name = p.name
			m.Parent = p.parent
			inst = m
			p.inst = m
		end
		SES:UpdateSourceAsync(inst, function(was)
			was = string.gsub(was, "\r", "")
			if p.now ~= nil and was ~= p.now then
				table.insert(out.problems, p.path .. ": changed under me, left")
				return was
			end
			wrote += 1
			return p.text
		end)
	end
	CHS:SetWaypoint(round.label)
	local same = 0
	for _, p in plan do
		if p.inst and source(p.inst) == p.text then
			same += 1
		end
	end
	out.wrote, out.readBack = wrote, same .. " / " .. #plan
	return out
end
