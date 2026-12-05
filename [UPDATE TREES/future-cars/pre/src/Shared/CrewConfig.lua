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
-- The leader's options (2026-11-12, user: "make it so there are crew options for kicking players. or changing leader that
-- can do that"): in MY CREW the leader (the crew's owner) has two buttons on every other member, make them the leader
-- (CrewLeader) and kick them (CrewKick), each pressed twice within Arm s. A kicked member can't come back with the invite
-- code (my addition: the code doesn't change, so without it a kick lasts as long as retyping it; the record keeps the last
-- OutMax of them as `out`). Only the leader may do either; CrewService checks it on the record itself.
CrewConfig.Manage = { Arm = 3, OutMax = 50 }
CrewConfig.Create = { Cost = 0 } -- cash to make a crew; 0 = free

CrewConfig.Name = { Min = 3, Max = 16 } -- letters, digits and single spaces
CrewConfig.Tag = { Min = 1, Max = 3 } -- letters only, stored and shown in capitals
-- invite codes: Length characters from Alphabet (no I, O, 0, 1: they read alike when typed from a screenshot; no
-- vowels or Y, so a random code never spells a word: 28 characters, about 480 million codes)
CrewConfig.Code = { Length = 6, Alphabet = "BCDFGHJKLMNPQRSTVWXZ23456789" }

-- the LEADERBOARD: how many crews, how often a server reads the board (s), how long a crew's name / tag stays cached (s)
CrewConfig.Top = { Count = 50, Refresh = 60, InfoLife = 600 }
-- a crew opened from the LEADERBOARD (CrewView, 11-07; user: "you cant even see the members of the crew in the
-- leaderboards"): how long a server keeps a crew's member list before reading it again (s; shared by every player on
-- that server, so at most one store read per crew per Life), and the least time between one player's store reads (s;
-- a cached crew answers at once)
CrewConfig.View = { Life = 120, ReadGap = 2 }
-- a member's Best Chase goes into the crew's total this long (s) after it changes (a new record as a chase ends)
CrewConfig.SyncDelay = 15

-- The crew's picture (11-07; user: "make it so for crews, players can upload their own image associated with the crew
-- thats a decal id or image id idk which ones better. So on leaderboard it shows #1 -> then the image and the name and
-- [] abbreviation under it"). The owner sets it in MY CREW by an id (a bare number, rbxassetid://N or a pasted Roblox
-- link); the server (CrewImage) takes only an Image (AssetTypeId 1) or a Decal (13) and keeps the id and its type on
-- the crew's record (pic, picType). Roblox's own moderated assets: nothing is uploaded.
--   Types: AssetTypeId -> its name; MaxId: the largest id taken (exact in a double and in the stores' JSON);
--   Thumb: the rbxthumb size (Roblox serves 150 / 420 squares); InfoLife: s the server keeps an id's looked-up type;
--   LoadWait: s an Image's own texture gets to load before the panel tries its Roblox thumbnail instead
CrewConfig.Picture = { Types = { [1] = "Image", [13] = "Decal" }, MaxId = 2 ^ 53 - 1, Thumb = 150, InfoLife = 600, LoadWait = 6 }
-- The pictures CREATE offers to pick (11-07, user: "for crews make it just say decal id, or give them an option to chose
-- around a few default ones"): the game's own emblems, already uploaded to North & Co. (Images; the server takes them
-- without a lookup): CREW 105899331059417, RACES helmet 84576933182569, CAR (Roadster V2) 117175192780416, thief mask
-- 105430296356738 (NC_TRC_Icon_Mask, the COPS RP copy's), BOOST flame 96538154987005, CLOSE CALL (two cars,
-- NC_TRC_Icon_CloseCall, retired from the near-miss row) 98143886290192.
CrewConfig.Picture.Defaults = { 105899331059417, 84576933182569, 117175192780416, 105430296356738, 96538154987005, 98143886290192 }

-- An id out of what was typed or pasted: "123", " rbxassetid://123 ", "https://create.roblox.com/store/asset/123/name",
-- "https://www.roblox.com/library/123/name", "http://www.roblox.com/asset/?id=123", "rbxthumb://type=Asset&id=123&w=150&h=150"
-- -> 123. An "id=" / "assetId=" value first, then a number after an asset path word, else the first run of digits. nil
-- when there is none or it is out of range.
function CrewConfig.pictureId(s: any): number?
	if type(s) == "number" then
		return if s == math.floor(s) and s >= 1 and s <= CrewConfig.Picture.MaxId then s else nil
	end
	if type(s) ~= "string" then
		return nil
	end
	local t = string.sub(s, 1, 400)
	local lower = string.lower(t)
	local digits = string.match(lower, "[?&]assetid=(%d+)") or string.match(lower, "[?&]id=(%d+)")
		or string.match(lower, "rbxassetid://(%d+)")
		or string.match(lower, "/asset/(%d+)") or string.match(lower, "/library/(%d+)") or string.match(lower, "/catalog/(%d+)")
		or string.match(lower, "/creations/store/(%d+)") or string.match(lower, "/models/(%d+)") or string.match(lower, "/decals/(%d+)")
		or string.match(lower, "%d+")
	if not digits or #digits > 16 then
		return nil
	end
	local n = tonumber(digits)
	if not n or n < 1 or n > CrewConfig.Picture.MaxId then
		return nil
	end
	return n
end

-- What the picture's box keeps while you type or paste: the id alone (a pasted link becomes its number).
function CrewConfig.pictureTyping(s: string): string
	local id = CrewConfig.pictureId(s)
	return if id then string.format("%d", id) else ""
end

-- The image a crew's picture shows: an Image by its own texture (full size; `thumb` = its Roblox thumbnail instead,
-- the panel's second try), a Decal by its Roblox thumbnail (a decal id as a texture shows nothing; its Asset thumbnail
-- is the decal's picture). nil without a picture.
function CrewConfig.pictureUri(id: any, kind: any, thumb: boolean?): string?
	local n = CrewConfig.pictureId(id)
	if not n or not CrewConfig.Picture.Types[kind] then
		return nil
	end
	if kind == 1 and not thumb then
		return string.format("rbxassetid://%d", n)
	end
	local px = CrewConfig.Picture.Thumb
	return string.format("rbxthumb://type=Asset&id=%d&w=%d&h=%d", n, px, px)
end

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

-- The crew's colour (11-07; user: "for crews can you make it so people can set a color -> for their crew it should show
-- [crew index] name"): the owner picks one of these in MY CREW; the whole tag, brackets and letters, shows in it over
-- characters and cars, on the LEADERBOARD and in the crew headers; the name itself stays white. A crew that never
-- picked one has Default (today's blue). Kept on the crew's record by id (`color`; nil = Default), so the colours can
-- be retuned without touching saved crews. Each reads on the sky, the roads and the dark panels with the names' dark
-- edge. Order = the panel's swatches.
CrewConfig.Colors = {
	{ id = "cyan", hex = "#5FE3FF" }, -- (UIKit.C.cyan: the tag's blue until 11-07)
	{ id = "blue", hex = "#4F8CFF" },
	{ id = "violet", hex = "#9B7BFF" },
	{ id = "purple", hex = "#E05CFF" },
	{ id = "pink", hex = "#FF6FC8" },
	{ id = "red", hex = "#FF4D5A" },
	{ id = "orange", hex = "#FF9534" },
	{ id = "gold", hex = "#FFD447" },
	{ id = "lime", hex = "#B4F04A" },
	{ id = "green", hex = "#3FE38A" },
	{ id = "teal", hex = "#22D3D0" },
	{ id = "white", hex = "#F2F4F7" },
}
-- Recheck: s between a server's reads of a crew its players are in (a colour picked on another server reaches them)
CrewConfig.Color = { Default = "cyan", Recheck = 120 }
local colorById: { [string]: string } = {}
for _, c in CrewConfig.Colors do
	colorById[c.id] = c.hex
end

-- A colour id if it is one of the palette's, else nil (the server's check).
function CrewConfig.validColor(id: any): string?
	return if type(id) == "string" and colorById[id] then id else nil
end

-- A member's UserId as the leader's buttons send it: a whole number above 0, else nil.
function CrewConfig.memberId(v: any): number?
	if type(v) ~= "number" or v ~= v or v < 1 or v > 2 ^ 53 or v % 1 ~= 0 then
		return nil
	end
	return v
end

-- The colour a crew shows: its own id when valid, else Default.
function CrewConfig.colorId(id: any): string
	return CrewConfig.validColor(id) or CrewConfig.Color.Default
end

-- "#rrggbb" / Color3 of a crew's colour (Default for nil or an unknown id).
function CrewConfig.colorHex(id: any): string
	return colorById[CrewConfig.colorId(id)]
end
function CrewConfig.color3(id: any): Color3
	return Color3.fromHex(CrewConfig.colorHex(id))
end

-- The tag as it shows on screen: "[ABC]", brackets and letters in the crew's colour (`color`, an id; Default = the blue
-- the brackets had since 11-06: "I dont like the nametag either should be [] brackets in blue"), for a TextLabel with
-- RichText on: the CREW panel and the names over characters (CrewNametagController). letters = an optional "#rrggbb"
-- for the letters alone (the panel's empty "[---]"). Anything but letters, digits and "-" is dropped from the tag.
CrewConfig.TagBlue = "#5FE3FF" -- (UIKit.C.cyan = Colors' "cyan", the Default)
function CrewConfig.tagRich(tag: any, letters: string?, color: any?): string
	local t = if type(tag) == "string" then (string.gsub(tag, "[^%w%-]", "")) else ""
	local hex = CrewConfig.colorHex(color)
	local open = '<font color="' .. hex .. '">'
	local mid = if letters then '<font color="' .. letters .. '">' .. t .. "</font>" else t
	return open .. "[" .. "</font>" .. (if letters then mid else open .. mid .. "</font>") .. open .. "]</font>"
end

-- The tag as plain words ("[ABC]"), for a label coloured with color3 (the car nameplate: a label of its own, so the
-- Aurora name's gradient never tints it). "" without a tag.
function CrewConfig.tagPlain(tag: any): string
	local t = if type(tag) == "string" then (string.gsub(tag, "[^%w%-]", "")) else ""
	return if t ~= "" then "[" .. t .. "]" else ""
end

-- A name made safe to put in a RichText label
function CrewConfig.richEscape(s: any): string
	return (string.gsub(string.gsub(string.gsub(tostring(s or ""), "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

return CrewConfig
