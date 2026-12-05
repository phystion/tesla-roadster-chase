--!nocheck
-- fixes/stage_a2/checks/a2_diff.luau (RING RUN 2026-11-27, contract A2b "C"; Lune 0.10.5): builder C's eight files, today's
-- (fixes/stage_a2/pre/src) against the stage's, line by line (a longest-common-subsequence diff). For each file: the lines
-- of today's that are gone or changed (printed in full: what the hunks replace), the count of lines added. Run:
--   lune run "<MX>/fixes/stage_a2/checks/a2_diff.luau"
local fs = require("@lune/fs")
local WORK = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/[update 2 tree/map-expansion/"
local ST = WORK .. "fixes/stage_a2/src/"
local PRE = WORK .. "fixes/stage_a2/pre/src/"
local FILES = {
	"Shared/SkydiveIntro.lua", "Shared/SkydiveIntroClips.lua", "Client/Controllers/SkydiveIntroController.lua",
	"Client/Controllers/AdminAbuseController.lua", "Client/UI/AdminEventBar.lua", "Client/UI/AdminRunResults.lua",
	"Client/UI/AdminAbusePanel.lua", "Client/UI/SkydiveHud.lua",
}
local function lines(p)
	return string.split((string.gsub(fs.readFile(p), "\r", "")), "\n")
end
for _, rel in FILES do
	local a, b = lines(PRE .. rel), lines(ST .. rel)
	local n, m = #a, #b
	-- LCS lengths from the end (rows of m + 1)
	local L = table.create(n + 2)
	for i = n + 1, 1, -1 do
		local row = table.create(m + 2, 0)
		local below = L[i + 1]
		for j = m, 1, -1 do
			if i <= n and a[i] == b[j] then
				row[j] = (below and below[j + 1] or 0) + 1
			else
				local down = below and below[j] or 0
				local right = row[j + 1] or 0
				row[j] = if down > right then down else right
			end
		end
		L[i] = row
	end
	local i, j = 1, 1
	local gone, added = {}, 0
	while i <= n and j <= m do
		if a[i] == b[j] then
			i += 1
			j += 1
		elseif (L[i + 1] and L[i + 1][j] or 0) >= (L[i][j + 1] or 0) then
			table.insert(gone, ("  - %d: %s"):format(i, a[i]))
			i += 1
		else
			added += 1
			j += 1
		end
	end
	while i <= n do
		table.insert(gone, ("  - %d: %s"):format(i, a[i]))
		i += 1
	end
	added += m - j + 1
	print(("%s: %d lines today, %d staged; %d of today's lines replaced, %d added"):format(rel, n, m, #gone, added))
	for _, g in gone do
		print(g)
	end
end
