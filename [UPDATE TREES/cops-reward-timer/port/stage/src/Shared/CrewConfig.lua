--!strict
-- CrewConfig: crews and the LEADERBOARD (named TOP GANGS until 11-06) (2026-11-06, the "cops reward timer + community + crew" local copy;
-- user: "add a secition where palyers can Join Crew, Create Crew , and Leaderboard for Top Gangs which takes a
-- collection of players Best Chase, There should be crew names, crew tag (max 3 letters), and a invite code people
-- type to join"; the tag shows "Over their car too" and "before players name too humanoid").
-- Every number and rule of crews lives here; the server (CrewService) and the panel (UI/CrewPanel) both read it, so
-- what the panel accepts is exactly what the server accepts.
--   * a crew = a name (unique, any case), a tag (1-3 letters, shown in capitals as [TAG]), an invite code, up to
--     MaxMembers players; the player who made it owns it (leaving passes it to the member with the best chase)
--   * its score on the LEADERBOARD = the sum of its members' Best Chase in $ (profile.bestChase, the player list's stat)
--   * join = type the invite code; anyone in the crew can see and share the code
local CrewConfig = {}

-- (my defaults: the user did not set them)
CrewConfig.MaxMembers = 20
CrewConfig.Create = { Cost = 0 } -- cash to make a crew; 0 = free

CrewConfig.Name = { Min = 3, Max = 16 } -- letters, digits and single spaces
CrewConfig.Tag = { Min = 1, Max = 3 } -- letters only, stored and shown in capitals
-- invite codes: Length characters from Alphabet (no I, O, 0, 1: they read alike when typed from a screenshot; no
-- vowels or Y, so a random code never spells a word: 28 characters, about 480 million codes)
CrewConfig.Code = { Length = 6, Alphabet = "BCDFGHJKLMNPQRSTVWXZ23456789" }

-- the LEADERBOARD: how many crews, how often a server reads the board (s), how long a crew's name / tag stays cached (s)
CrewConfig.Top = { Count = 50, Refresh = 60, InfoLife = 600 }
-- a member's Best Chase goes into the crew's total this long (s) after it changes (a new record as a chase ends)
CrewConfig.SyncDelay = 15

-- Storage (CrewService / Lib/CrewStore). NEVER rename these: that orphans every crew and score. Studio never touches
-- them: with DataService's TestStore set it uses "<TestStore>_Crews" / "<TestStore>_CrewChase", else memory.
CrewConfig.Stores = { Crews = "RoadsterCrews_v1", Board = "RoadsterCrewChase_v1" }

-- "  my  crew " -> "my crew"; nil when it breaks the rules (length, characters)
function CrewConfig.cleanName(s: any): string?
	if type(s) ~= "string" then
		return nil
	end
	local t = string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")
	t = string.gsub(t, "%s+", " ")
	local n = #t
	if n < CrewConfig.Name.Min or n > CrewConfig.Name.Max then
		return nil
	end
	if not string.match(t, "^[%a%d ]+$") or not string.match(t, "%a") then
		return nil -- letters, digits, spaces; at least one letter
	end
	return t
end

-- "abc" -> "ABC"; nil unless 1-3 letters
function CrewConfig.cleanTag(s: any): string?
	if type(s) ~= "string" then
		return nil
	end
	local t = string.upper((string.gsub(s, "%s+", "")))
	if #t < CrewConfig.Tag.Min or #t > CrewConfig.Tag.Max or not string.match(t, "^%u+$") then
		return nil
	end
	return t
end

-- " bc-d f2 3 " -> "BCDF23"; nil unless it is Length characters of the alphabet
function CrewConfig.cleanCode(s: any): string?
	if type(s) ~= "string" then
		return nil
	end
	local t = string.upper((string.gsub(s, "[%s%-]+", "")))
	if #t ~= CrewConfig.Code.Length then
		return nil
	end
	for i = 1, #t do
		if not string.find(CrewConfig.Code.Alphabet, string.sub(t, i, i), 1, true) then
			return nil
		end
	end
	return t
end

-- What a typing box keeps while you type (the panel filters as you go): tags letters only in capitals, codes the
-- alphabet in capitals, names letters / digits / spaces; each cut to its longest length.
function CrewConfig.typing(kind: string, s: string): string
	if kind == "tag" then
		return string.sub(string.upper((string.gsub(s, "[^%a]", ""))), 1, CrewConfig.Tag.Max)
	elseif kind == "code" then
		local out = {}
		for ch in string.gmatch(string.upper(s), ".") do
			if string.find(CrewConfig.Code.Alphabet, ch, 1, true) then
				table.insert(out, ch)
			end
		end
		return string.sub(table.concat(out), 1, CrewConfig.Code.Length)
	end
	return string.sub((string.gsub(s, "[^%a%d ]", "")), 1, CrewConfig.Name.Max)
end

-- "[ABC] " for a tag, "" without one (names over cars and characters)
function CrewConfig.tagText(tag: any): string
	return if type(tag) == "string" and tag ~= "" then "[" .. tag .. "] " else ""
end

-- The tag as it shows on screen: "[ABC]" with the brackets in blue (user, 11-06: "I dont like the nametag either should
-- be [] brackets in blue"), for a TextLabel with RichText on: the CREW panel, and the names over characters
-- (CrewNametagController) and cars (CarVisualController). letters = an optional "#rrggbb" for the letters (default:
-- the label's own colour). Anything but letters, digits and "-" is dropped from the tag.
CrewConfig.TagBlue = "#5FE3FF" -- (UIKit.C.cyan)
function CrewConfig.tagRich(tag: any, letters: string?): string
	local t = if type(tag) == "string" then (string.gsub(tag, "[^%w%-]", "")) else ""
	local blue = '<font color="' .. CrewConfig.TagBlue .. '">'
	local mid = if letters then '<font color="' .. letters .. '">' .. t .. "</font>" else t
	return blue .. "[</font>" .. mid .. blue .. "]</font>"
end

-- A name made safe to put in a RichText label
function CrewConfig.richEscape(s: any): string
	return (string.gsub(string.gsub(string.gsub(tostring(s or ""), "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

return CrewConfig
