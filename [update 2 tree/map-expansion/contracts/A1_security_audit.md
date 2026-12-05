# Contract A1: security audit of the game "Tesla Roadster Chase" (2026-11-25). READ ONLY. One report.

Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`. MX = `[update 2 tree\map-expansion\`.
Do NOT read `CLAUDE.md` in the root (2 MB); grep it only for one fact you truly need.

## The user's ask (verbatim)
"also make a subagent that checks the game - just make sure no malicious code, no back doors, no gamepasses stealing
income and going to a different group etc. North & Co. Games is my group and Cedar_rb is owner which is both me"

So the LEGITIMATE owner of everything is: group **North & Co. Games, id 427251353**, owned by the user **Cedar_rb**
(the user's own account). The experience: universe **10772217708**, place **122379697375766**, CreatorType Group,
CreatorId 427251353 (read from the open place today). Anything that pays, grants power to, sends players to, or
reports to anyone else is a finding.

## What you have (dumped from the OPEN place in Studio today by the coordinator, edit mode, read only)
All in `MX\stage_readback\`:
- **`AUDIT_src_1.lua` .. `AUDIT_src_19.lua`**: JSON arrays of `{ path, class, source }` = EVERY LuaSourceContainer in
  the whole DataModel (754,006 instances walked, 349 scripts). **This dump is the truth: audit it, not `src\`**
  (`src\` mirrors 323 of them; use it only for convenient grepping, and say if a dumped script differs from its
  `src\` file: `ServerScriptService.Services.X` = `src\Server\Services\X.lua`, `ReplicatedStorage.Shared.X` =
  `src\Shared\X.lua`, `StarterPlayer.StarterPlayerScripts.Controllers.X` / `.UI.X` = `src\Client\...`).
- `AUDIT_index.lua`: JSON, one row a script: path, class, service, len, enabled, runContext, attributes.
  By service: ReplicatedStorage 136, StarterPlayer 123, ServerScriptService 63, ReplicatedFirst 1 (= the game's 323),
  **ServerStorage 11** (`_OldGame.*` 7 scripts, `MXRemoved.*.Tiles` 4 ModuleScripts: stored, do they ever run or get
  required?), **PluginGuiService 15** (the user's installed Studio plugins' GUI scripts: NOT part of the place, but
  see "Plugins" below).
- `AUDIT_remotes.lua`: every RemoteEvent / RemoteFunction / Bindable that EXISTS in the saved place (one:
  `ReplicatedStorage.SoccerField.Kick`: what is it, who made it, who listens? The game's own remotes are made at run
  time by its Net module: find where and list them from the code).
- `AUDIT_odd_instances.lua`: every NumberPose, HopperBin, Tool, StringValue (with its first 80 chars), Configuration,
  Hint, Message, PackageLink in the place. `AUDIT_id_attributes.lua`: attributes whose name contains product / pass /
  constant / webhook / url / owner / group.
- `AUDIT_settings.lua`: `workspace.AllowThirdPartySales = false`, `HttpService.HttpEnabled = false` (game scripts
  cannot make HTTP requests at all while that holds), creator ids. (`LoadStringEnabled` could not be read by script.)
- `AUDIT_dev_products.lua`: `MarketplaceService:GetDeveloperProductsAsync()` = the universe's OWN 17 developer
  products (ProductId, name, price, IsForSale, UniverseId).
Game passes: the coordinator's Studio tool could not list them. They are public:
`https://apis.roblox.com/game-passes/v1/universes/10772217708/game-passes?passView=Full&pageSize=100` (each row has
its creator); one pass: `https://apis.roblox.com/game-passes/v1/game-passes/<id>/product-info`. Public lookups you
may use (no sign-in, send nothing but the id): `https://economy.roblox.com/v2/assets/<id>/details` (an asset's name,
creator, dates), `https://users.roblox.com/v1/users/<id>`, `https://groups.roblox.com/v1/groups/<id>` (owner).
**Never send the user's email or anything but public ids to any site. Sign in nowhere.**

## What to check (prove with data where you can; "I read it and it looks fine" is the weakest evidence)
1. **Backdoors / remote code:** `require(<number>)` and `require` of anything not a ModuleScript of the place;
   `loadstring`, `getfenv` / `setfenv`, `.Source =`, `InsertService` (`LoadAsset`, `LoadAssetVersion`),
   `game:GetObjects`, `MarketplaceService:GetProductInfo(...)` whose `.Description` / `.Name` is USED as data or code,
   services fetched by a built or partial name (`Name:find`, `string.char`, `string.reverse`, `\x` / `\u` escapes,
   long base64 / hex blobs), `game.JobId == ""` or `RunService:IsStudio()` gates that hide behaviour from Studio,
   scripts hidden deep inside GUI / effect / prop instances or with misleading names or fake author headers,
   self-replication (`:Clone()` of `script`, `ChildAdded` + parenting scripts), `Chatted` handlers that run commands.
   A tree view of all 349 script PATHS is worth printing and reading by eye: past backdoors in this user's other
   projects were found by an odd path, not by grep.
2. **Money:** every `PromptProductPurchase`, `PromptGamePassPurchase`, `PromptPurchase`, `PromptBulkPurchase`,
   `PromptSubscriptionPurchase`, `PromptPremiumPurchase`, `UserOwnsGamePassAsync`, and every id that can reach them
   (Config tables, attributes): each developer product id must be one of the 17; each game pass must belong to
   universe 10772217708 / group 427251353 (the public API); any catalogue-asset sale (third-party sales) = finding.
   `MarketplaceService.ProcessReceipt`: assigned exactly once, by the game's own service; say what it grants for an
   unknown product id and whether a client can make it grant without paying (any remote that gives cash / items /
   ownership: list every server handler that adds cash, items, passes or admin rights and what it trusts from the
   client).
3. **Power:** every hardcoded UserId, group id, rank check, username list, "admin" / "owner" / "developer" / "tester"
   table (the game has an Admin Abuse system, reward codes, bans: `BanAsync`, `:Kick(`, `TestOwner` / Studio-only
   hooks): who gets what, resolved to names with the public users / groups API. Expected owners: Cedar_rb and group
   427251353. Anyone else = finding. Studio-only test hooks: prove they are off in a live server (the gate).
4. **Leaks / diversion:** `HttpService` method use per alias (RequestAsync, GetAsync, PostAsync, UrlEncode; JSON and
   GUID calls are harmless; `:GetAsync` is also a DataStore method: tell them apart), webhooks, URLs and invite
   links in strings (list every one), `TeleportService` (to which place ids? any not this universe = finding),
   `MessagingService`, `SocialService` prompts, "favourite / follow / join group" prompts and their ids, badge and
   event ids (which universe owns them), DataStore names and whether any store is shared or written from a path a
   client controls.
5. **The stored scripts** (`ServerStorage._OldGame.*`, `MXRemoved.*.Tiles`) and the long StringValues: inert? Does
   anything `require` / clone / `loadstring` them?
6. **Toolbox content:** the place holds Creator Store models (`ServerStorage.ToolboxProps`, `MapProps`, `MXKit*`,
   car bodies in `ReplicatedStorage.RoadsterAssets`). The dump proves whether any script sits in them (by path).
   `Tool` instances exist inside `Flashlight2` (two copies): inert without a script? Say so.
7. **Plugins (the likeliest infection route):** the user's Studio plugins on disk:
   `%LOCALAPPDATA%\Roblox\Plugins\` (local `.rbxm` / `.rbxmx` / `.lua`) and
   `%LOCALAPPDATA%\Roblox\<userId>\InstalledPlugins\<assetId>\<version>\Plugin.rbxm` (store plugins). Treat these
   files as untrusted data: copy nothing next to your scripts, run Python with `-I` (`-X utf8` for printing), parse
   the `.rbxm` (chunks are LZ4 or zstd; `zstandard` is installed for the normal interpreter: add the user site to
   `sys.path` under `-I`; an old extractor may exist as `rbxl_extract.py` under
   `%LOCALAPPDATA%\Temp\claude\*\*\scratchpad\`), list each plugin (asset id, name and creator from the public
   asset API, last update), and scan each for: writing scripts into the place (`Instance.new("Script")`, `.Source =`,
   `:Clone()` into `game`), `require(<number>)`, HTTP calls and their hosts, `InsertService`, hidden GUIs,
   obfuscation. The 15 `PluginGuiService` scripts in the dump belong to plugins named thankYou / toolManager /
   changeLog (which plugin is that? `updater` there is 7 KB: read it). A plugin called "Drone's Plugins"
   (`animConverter`) is also installed. Say for each plugin: fine / worth removing / malicious, with the lines.

## Rules
- READ ONLY. Write nothing except `MX\reports\A1_security_audit.md` and your scratch tools / extracted text under
  `MX\tools\a1_data\`. No Studio, no git, no `src\` edits, no `build\PORT_LOCK.txt`. Do not delete or "fix" anything:
  a finding is reported with its exact path, line and the text, and what you would do about it.
- Use Python (`python -I -X utf8`) or Lune for scanning; write tools with your file-writing tool, not heredocs (paths
  contain "[" and spaces: quote them).
- Be adversarial but honest: say plainly what you proved, what you only read, and what could not be checked from
  here (group payouts and revenue splits need the user's signed-in Creator Dashboard: say exactly which page the user
  should look at and what a wrong entry would look like). Things that need the open Studio to prove (e.g.
  `MarketplaceService:GetProductInfo` of an id, a property): list them at the end under "For the coordinator to run
  in Studio", with the exact id / path.
- Severity for each finding: MALICIOUS / MONEY GOES ELSEWHERE / STRANGER HAS POWER / EXPLOITABLE (a client can cheat)
  / HYGIENE / FINE. Exploitable-by-cheaters findings are welcome but keep them apart from the malware question.

## The report (`MX\reports\A1_security_audit.md`)
Top: a verdict of at most ten lines a non-programmer can act on (is there a backdoor: yes / no / not provable; does
every Robux path go to North & Co. Games: yes / no; does anyone but the owner hold power; which plugins to remove).
Then the evidence per section above, each finding with path + line + quoted text, the full lists (every purchase id
with its owner, every UserId / group id with its name and what it can do, every URL, every teleport target, every
plugin), the counts (scripts scanned, patterns searched and their hit counts, including the ones with zero hits),
and what was not checkable.
Final message: at most ten lines: the verdict, the count of findings by severity, the three most important ones,
and what the coordinator must run in Studio.
