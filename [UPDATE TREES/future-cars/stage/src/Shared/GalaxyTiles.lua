--!strict
-- GalaxyTiles: the moving paints' tiles are in before a car or the shop's preview needs them, and come back after a failed
-- download (2026-11-07, user, trying Career Gold in the shop: "career gold didnt load initially").
-- Why it was plain at first: a galaxy paint's tile (Visuals / VisualsV2 GALAXY.textures: Violet, Rose, Aurora, AdminBlue, CareerGold;
-- 1024 px, about 1 MB) was asked for only when a car was built wearing it, so the first look at one (the shop's 3D preview, built at
-- the click) was the bare base colour until it came. For Career Gold that took seconds: Roblox has no in-game (KTX2) version of the
-- tiles uploaded on 11-06 yet, so every first request in a session is answered "Asset content representation is being generated"
-- (asset delivery 406; the user's test, Studio log 09:23:35Z) and the client gets the plain image by its fallback 2.5-3.5 s later
-- (measured in Studio 11-07: Career Gold's and Admin Blue's tiles 2.5-3.4 s, Violet / Rose / Aurora, weeks old, 0.25 s). A download
-- that really fails (no internet for a moment) is worse: Roblox remembers a failed id and never asks again in that session.
-- Now:
--   * preload(contents): fetched early as textures (Visuals.preloadGalaxy: the shop, as it opens, for the moving paints you own, and
--     the PAINT tab as it draws each one's card), by a Decal kept for the session, so the tile is in when the car is built.
--   * Every Texture a paint puts on a car (Visuals / VisualsV2 setGalaxy, and a preview's copies: driftGalaxy) is tracked while its
--     tile isn't in. A check every CHECK s: a tile that failed (Failure / TimedOut) is asked for again WAIT[n] s later under a fresh
--     id of the same image, "rbxassetid://0<id>", then "00<id>", ... (Roblox keys its cache by the text and the asset server reads the
--     number: checked in Studio 11-07, a new request and the same image), and every texture wearing it moves to the id that loaded;
--     a new texture gets that id at once (use). After the last WAIT the plain colour stays.
--   * Client only (nothing on the server or in edit mode); the check runs only while a tile it was told about isn't in.
--   (TrafficController does the same for its atlases with rbxthumb ids, which would lose a tile's transparency.)
-- API: GalaxyTiles.use(content) -> string        the id to put on a new texture now
--      GalaxyTiles.track(texture)                 a Texture wearing a tile
--      GalaxyTiles.preload({ content })
--      GalaxyTiles.debug                          (Studio checks: check(), tiles, setProvider(fake), setClock(fn), setLive(bool),
--                                                  setManual(bool): no loop of its own)
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local GalaxyTiles = {}
GalaxyTiles.CHECK = 2 -- s between checks while a tile isn't in
GalaxyTiles.WAIT = { 3, 10, 30, 90 } -- s after a failure before each fresh id (4 tries over about 2 minutes)

type Tile = {
	id: string, -- the asset id's digits
	use: string, -- the id textures should wear now ("rbxassetid://" .. zeros .. id)
	tries: number, -- fresh ids asked for so far
	failAt: number?, -- when `use` was seen failing
	asked: { [string]: boolean },
	textures: { Instance }, -- tracked while not done
	done: boolean, -- `use` is in (or every try failed)
}

local tiles: { [string]: Tile } = {}
local keep: { Instance } = {} -- the preload decals: they hold the fetched tiles for the session
local provider: any = ContentProvider
local clock: () -> number = os.clock
local forced: boolean? = nil
local manual = false -- (checks: no loop of its own, check() called by hand)
local looping = false

local function live(): boolean
	if forced ~= nil then
		return forced
	end
	return RunService:IsClient() and RunService:IsRunning()
end

local function tileOf(content: any): Tile?
	local id = if type(content) == "string" then string.match(content, "^rbxassetid://0*(%d+)$") else nil
	if not id then
		return nil
	end
	local t = tiles[id]
	if not t then
		t = { id = id, use = "rbxassetid://" .. id, tries = 0, asked = {}, textures = {}, done = false }
		tiles[id] = t
	end
	return t
end

local function status(content: string): Enum.AssetFetchStatus?
	local ok, st = pcall(function()
		return provider:GetAssetFetchStatus(content)
	end)
	return if ok then st else nil
end

-- fetched as a texture (a Decal: the same version a car's paint asks for), the decal kept
local function ask(t: Tile, content: string)
	if t.asked[content] then
		return
	end
	t.asked[content] = true
	local d = Instance.new("Decal")
	d.Name = "GalaxyTile"
	d.Texture = content
	table.insert(keep, d)
	task.spawn(function()
		pcall(function()
			provider:PreloadAsync({ d })
		end)
	end)
end

-- One pass; true while there is still something to wait for.
local function check(): boolean
	local now = clock()
	local busy = false
	for _, t in tiles do
		if t.done then
			continue
		end
		local st = status(t.use)
		if st == Enum.AssetFetchStatus.Success then
			-- in: every texture still on an older id moves to it
			for _, tex in t.textures do
				if tex.Parent ~= nil and (tex :: any).Texture ~= t.use then
					(tex :: any).Texture = t.use
				end
			end
			table.clear(t.textures)
			t.done = true
		elseif st == Enum.AssetFetchStatus.Failure or st == Enum.AssetFetchStatus.TimedOut then
			busy = true
			local failAt = t.failAt or now
			t.failAt = failAt
			local wait = GalaxyTiles.WAIT[t.tries + 1]
			if wait == nil then
				t.done = true -- every try failed: the paint's plain colour stays
				table.clear(t.textures)
			elseif now - failAt >= wait then
				t.tries += 1
				t.use = "rbxassetid://" .. string.rep("0", t.tries) .. t.id
				t.failAt = nil
				ask(t, t.use)
			end
		else
			busy = true
			if st == Enum.AssetFetchStatus.None then
				ask(t, t.use) -- nothing has asked for it yet (a copy outside the world): fetch it
			end
		end
		-- forget textures that are gone
		for i = #t.textures, 1, -1 do
			if t.textures[i].Parent == nil then
				table.remove(t.textures, i)
			end
		end
	end
	return busy
end

local function loop()
	if looping or manual or not live() then
		return
	end
	looping = true
	task.spawn(function()
		while true do
			task.wait(GalaxyTiles.CHECK)
			local ok, busy = pcall(check)
			if not ok or not busy then
				break
			end
		end
		looping = false
	end)
end

-- The id to put on a new texture now: the one that loaded after a failure, else the content itself.
function GalaxyTiles.use(content: string): string
	if not live() then
		return content
	end
	local t = tileOf(content)
	return if t then t.use else content
end

-- A Texture wearing a tile: moved to a fresh id if its tile fails (only kept while the tile isn't in).
function GalaxyTiles.track(tex: Instance)
	if not live() then
		return
	end
	local t = tileOf((tex :: any).Texture)
	if not t then
		return
	end
	if t.done then
		if (tex :: any).Texture ~= t.use and t.tries > 0 and status(t.use) == Enum.AssetFetchStatus.Success then
			(tex :: any).Texture = t.use -- a copy made while its tile was failing
		end
		return
	end
	table.insert(t.textures, tex)
	loop()
end

-- Start these tiles' downloads now (as textures).
function GalaxyTiles.preload(contents: { string })
	if not live() then
		return
	end
	for _, c in contents do
		local t = tileOf(c)
		if t and not t.done then
			ask(t, t.use)
		end
	end
	loop()
end

GalaxyTiles.debug = {
	check = check,
	tiles = tiles,
	keep = keep,
	setProvider = function(p: any)
		provider = p
	end,
	setClock = function(f: () -> number)
		clock = f
	end,
	setLive = function(b: boolean?)
		forced = b
	end,
	setManual = function(b: boolean)
		manual = b
	end,
}

return GalaxyTiles
