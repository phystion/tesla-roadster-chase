# A1: security audit of "Tesla Roadster Chase" (universe 10772217708, place 122379697375766), 2026-11-24/25

Read only. Nothing in the place, `src\`, Studio or git was changed. Scratch tools and extracted data: `[update 2 tree\map-expansion\tools\a1_data\`.

## VERDICT (for the owner)

1. **Backdoor in the game: NO.** All 349 dumped scripts read by pattern and by path tree; the game's 323 scripts are byte-for-byte equal to `src\`. Not one script loads outside code, makes a web call, writes scripts, or sits in a hidden place. (Proven with data.)
2. **Every Robux path goes to North & Co. Games: YES.** All 17 developer products in the code are exactly the universe's own 17, and all 7 game passes are owned by group 427251353 (Roblox's public API). Third-party sales are off and there are no catalogue sales.
3. **BUT CHECK THIS FIRST: Roblox says group 427251353 is OWNED by the account `JeremyHi1010` (UserId 11571605139, made 2026-08-25), not by Cedar_RB.** Cedar_RB holds a role *named* "Owner" at rank 1. The group owner controls the group's Robux and payouts. If JeremyHi1010 is your own second account, everything is fine. If it is not, someone else owns your money.
4. **Power inside the game:** only Cedar_RB (79943553) is an admin. 8 tester accounts get a green [TESTER] label and nothing else. No group rank checks are on.
5. **Plugins: remove "Drone's Public Plugins" (asset 7571803839).** It is not proven malicious. But every time Studio starts, it downloads and runs code that its author can change at any time, and it needs script-injection permission. All your other plugins are fine.

Findings by severity: MALICIOUS 0 · MONEY GOES ELSEWHERE 0 (1 can't be decided until you confirm item 3) · STRANGER HAS POWER 0 in the game (item 3 at group level until you confirm) · EXPLOITABLE 1 minor · HYGIENE 7 · FINE: everything else.

---

## 0. What was audited, and how

| Source | What | Count |
|---|---|---|
| `stage_readback\AUDIT_src_1..19.lua` | every LuaSourceContainer in the open DataModel (754,006 instances walked) | 349 scripts |
| by container | ReplicatedStorage.Shared 136 · StarterPlayer 123 · ServerScriptService 63 · ReplicatedFirst 1 · ServerStorage 11 · PluginGuiService 15 · **Workspace 0, StarterGui 0, StarterPack 0, Lighting 0, SoundService 0, Teams 0, Chat 0, CoreGui 0** | |
| `src\` comparison (`a1_srcdiff.py`) | dumped game script vs its `src\` file | **323 same, 0 differ, 0 missing, 0 src files not in the place** |
| Path tree (`a1_data\tree.txt`) | all 349 paths read by eye | no odd path, no misleading name, no script in props, GUIs, effects, Toolbox models, car bodies or tools |
| Plugins on disk | 44 `Plugin.rbxm` versions of 22 store plugins + 3 local files, parsed by my own read-only parser (`rbxm_parse.py`; nothing executed) | 25 plugin files had scripts; 7,500+ script sources were scanned |
| Public Roblox APIs (ids only, no sign-in) | 1 group, 10 users, the universe's game passes, 29 asset details, Cedar_RB's group roles, the group's role list | 43 answers saved in `a1_data\web\` |

Tools: `a1_load.py` (combine + tree), `a1_scan.py` (patterns, `scan_hits.txt` / `scan_counts.txt`), `a1_req.py` (every `require` argument, `requires.txt`), `a1_show.py`, `a1_srcdiff.py`, `rbxm_parse.py`, `a1_plugscan.py` (`plugin_scan.txt`, `plugin_summary.txt`), `a1_fetch.py`.

## 1. Backdoors / remote code: none in the game (PROVEN by scan + tree + diff)

Pattern counts over all 349 scripts. "Game" = hits outside PluginGuiService.

| Pattern | Lines (all) | Lines in game code | Note |
|---|---|---|---|
| `require(<number>)` | 1 | **0** | the 1 is a plugin comment (`changeLog.load:29`) |
| `require` of anything not a place ModuleScript | — | **0** | `requires.txt`: all 489 distinct `require` arguments are instance paths or variables holding instances found by `FindFirstChild`/`WaitForChild` |
| `game:GetObjects` | 2 | **0** | both are in the Drone's plugin GUI (section 7) |
| `InsertService` / `LoadAsset` | 1 / 1 | **0** | plugin |
| `loadstring` | 1 | 0 real | `Shared.BankHeist:130` is a comment |
| `getfenv` / `setfenv` | 0 / 0 | 0 | |
| `.Source =` / `Instance.new("Script"...)` | 0 / 0 | 0 | |
| `\x` / `\u{}` escapes, long base64/hex blobs (>=80) | 0 / 0 / 0 | 0 | the 21 `\ddd` hits are Windows paths in comments (`backups\2026-...`) |
| `string.char` / `:reverse()` | 7 / 10 | — | all `utf8.char(0x2605)` star glyphs and the "1,000" comma formatter |
| `GetService(<variable>)`, `game[...]`, `FindService` | 0 | 0 | |
| `getgenv`, `__namecall`, `hookfunction` | 0 | 0 | |
| `ScriptContext` | 0 | 0 | |
| `:Clone()` of `script`; self-replication | 0 | 0 | one `m:Clone()` of the `Missions.Places` ModuleScript, required once, destroyed (`Services.MissionService:330`) |
| `Chatted` / chat commands | 0 | 0 | TextChatService is used only to draw the [TESTER] tag and find the chat bar |
| `JobId` | 10 | 10 | GUID seeds and event-shard picks; no `JobId == ""` gate |
| `IsStudio()` | 54 | 52 | every one read: test hooks (Workspace attributes `TestCarLevels`, `TestFirstChase`, `StudioTesters`; module attribute `TestInGroup`; `ServerStorage.RaceDebug` BindableFunction; `CodeService.debugCodes`; `CrewService.debug.filter`; trial "dev"). **All give power only when `IsStudio()` is true, so they are off on a live server.** No gate hides behaviour from Studio. |
| `MarketplaceService:GetProductInfo` used as data or code | 4 calls | — | `UI.RobuxPrices:69-72` reads `PriceInRobux` only; `Services.CrewService:366` reads the asset type of a crew picture. No Description or Name is ever run. |
| `MessagingService` | 7 | 7 | Admin Abuse only, topic `TRC_AdminAbuse_v1`, admin-checked before publish (universe-scoped by Roblox) |

**Settings** (`AUDIT_settings.lua`): `HttpService.HttpEnabled = false`, so game scripts cannot make web requests. `workspace.AllowThirdPartySales = false`. CreatorType Group, CreatorId 427251353. `LoadStringEnabled` could not be read by script. It does not matter here because no game script calls `loadstring`.

## 2. Money: every Robux path pays North & Co. Games (PROVEN)

### Developer products: code = universe, 17 for 17 (`ReplicatedStorage.Shared.ProgressConfig:504-560` vs `AUDIT_dev_products.lua`, UniverseId 10772217708 on every row)

| Key | ProductId | Name on Roblox | For sale / price now |
|---|---|---|---|
| Cash_S | 3720694896 | $12,999 Cash | yes, 10 |
| Cash_M | 3720694913 | $49,999 Cash | yes, 32 |
| Cash_L | 3720694920 | $179,999 Cash | yes, 104 |
| Cash_XL | 3722831132 | $799,999 Cash | yes, 400 |
| Engine_Sport | 3720694930 | Sport Engine | yes, 20 |
| Engine_Race | 3720694944 | Race Engine | yes, 60 |
| Engine_Hyper | 3720694961 | Hyper Engine | yes, 172 |
| Wing_Carbon | 3720694966 | Carbon Wing | no (retired) |
| Wing_Gold | 3720694974 | Gold Wing | no (retired) |
| Doors_GullWing | 3720694989 | Gull-Wing Doors | yes, 28 |
| Crate_Street | 3721816634 | x5 Street Crates | yes, 28 |
| Crate_Pro | 3721819000 | x5 Pro Crates | yes, 68 |
| StarterPack | 3721819230 | Starter Pack | no |
| Crate_Premium | 3728936538 | Premium Crate | yes, 104 |
| Crate_Premium5 | 3728936560 | x5 Premium Crates | yes, 400 |
| Boost_2x30 | 3734120722 | 2x Cash (30 Minutes) | yes, 24 |
| Body_Devlo | 3734205900 | Devlo X | yes, 1000 |

In code but not in the universe: 0. In the universe but not in code: 0. (These are price-now figures from the dump. They are below the code's `robux` field because managed / regional pricing changes them.)

### Game passes: all 7 created by Group 427251353 "North & Co. Games" (public API `game-passes/v1/universes/10772217708/game-passes`, one page, no next token)

| Code key | PassId | Name | For sale | Price | Creator |
|---|---|---|---|---|---|
| Premium | 2055503270 | Roadster Aurora | yes | 825 | Group 427251353 |
| Cash2x | 2052545372 | 2x Cash | yes | 199 | Group 427251353 |
| VIP | 2052221387 | VIP | yes | 200 | Group 427251353 |
| Galaxy_Violet | 2054249313 | Galaxy Violet | yes | 299 | Group 427251353 |
| Galaxy_Rose | 2053583375 | Galaxy Rose | yes | 149 | Group 427251353 |
| QuickOpen | 2053253554 | Quick Open | yes | 49 | Group 427251353 |
| (unused) | 2093789132 | Neon Rider | no | — | Group 427251353 |

### Every purchase call (8 lines in 4 scripts; none in plugins that touch the game)
- `UI.Garage:163` `PromptProductPurchase(LocalPlayer, p.id)`: `p` is a `ProgressConfig.Products` row.
- `UI.Garage:180` and `UI.AuroraTrial:124` `PromptGamePassPurchase(..., p.id)`: `p` is a `ProgressConfig.Passes` row.
- `Services.ShopService:703` `PromptProductPurchase(player, product.id)`: the Starter Pack, a server-side id. It does not fire now because `ProgressConfig.StarterPack = nil`.
- These are 0 everywhere: `PromptPurchase` (catalogue), `PromptBulkPurchase`, `PromptBundlePurchase`, `PromptSubscriptionPurchase`, `PromptPremiumPurchase`, `PlayerOwnsAsset`. No remote lets a client choose an id to prompt.

### ProcessReceipt (`Services.ShopService:464-496`, assigned once at `:706`, the only assignment in 349 scripts)
- **Unknown product id:** `warn` + `NotProcessedYet`. Nothing is granted.
- **Each PurchaseId is granted once:** the id is stored in `profile.receipts`, and `PurchaseGranted` is returned only after the save.
- **The client cannot make it grant:** ProcessReceipt is called only by Roblox. Passes are granted from `PromptGamePassPurchaseFinished` (a server event from Roblox, `:707`) and from `UserOwnsGamePassAsync` on join (`:572`).
- **Pass items have no cash `cost`** (all 10 `pass =` rows in `Shared.Config`), so `GarageService` (`:93`) will not sell them for cash.

## 3. Power: who gets what (PROVEN by code + public users API)

| Id | Name today (users API) | Where | What it can do |
|---|---|---|---|
| 79943553 | **Cedar_RB** (verified, made 2015) | `Shared.AdminAbuse.Config:12` `Config.Admins`; `Lib.OwnerGrants:8` | the Admin Abuse panel (announce, money drop/run, cash multiplier, film, event prompt). The panel checks `Config.Admins` on every command (`Services.AdminAbuseService:107-123, :676`). Also gets 2 cosmetic items on every join. |
| 3318048700 | OfficialZylex | `Shared.Roles:20` | [TESTER] label only |
| 7705430632 | 0xxHOME_LANDERXX0 | `:21` | label only |
| 1505219040 | vMixah | `:22` | label only |
| **4119550985** | **n0l1here** (the comment says "7kegg") | `:23` | label only. HYGIENE: the comment names a different account; this is the wrong id or a renamed account. |
| 473200172 | justnoint | `:24` | label only |
| 9507951447 | plsnobanmerbx | `:25` | label only |
| 2227696771 | FrandThePro3 | `:26` | label only |
| 2409048465 | DesireCreative | `:27` | label only |
| group 427251353 | North & Co. Games | `ProgressConfig:682` FreeReward, `CodeConfig:11` | the "join the group" prompt and membership check only. `AdminAbuse.Config.AdminGroup = nil`, so no rank check is on. |

- **What testers get (proven by grep):** the `Tester` attribute is set only by `Services.RoleService`. It is read only by client drawing code (`CarVisualController`, `CrewNametagController`, `ChatTagController`, `UI.CrewPanel`). No server code reads it, so it gives no power.
- **Test-only Admin Abuse features (`OpenToAll`, `TestTools` = MY CASH) are off live:** both are `nil` (`AdminAbuse.Config:22, :42`). The live universe and place are also blocked by name (`NeverOpenGames` / `NeverOpenPlaces`).
- These are all 0: `BanAsync`, `:Kick(`, `UserId ==` checks, `CreatorId` checks, `GetRankInGroup` outside the disabled `AdminGroup` path.
- **Reward codes (server-only, `Lib.RewardCodes`):** only `NEWMAP` ($10,000 + 30 min 2x) is live. Each player can redeem it once.
- **The group (public groups API):** owner **JeremyHi1010 (11571605139, account made 2026-08-25)**. Cedar_RB's role in it is named "Owner" at rank 1. JeremyHi1010 also owns RedGlove Gaming (633761437) and Ziptide Studio (550558324), where Cedar_RB also holds an "Owner"-named role. That pattern suggests JeremyHi1010 is the owner's own holding account, **but I cannot prove that from here.** Roles: Guest 0, Member 1 (250,793), Member2 1 (1), Community Manager 1 (1), Admin 254 (0), Owner 1 (1). See the group finding in section 8.

## 4. Leaks / diversion: none (PROVEN)
- **HTTP:** 0 `RequestAsync` / `PostAsync` / `UrlEncode` in game code. The 23 `HttpService` lines in 9 scripts are all `JSONEncode`/`JSONDecode`/`GenerateGUID`, except one plugin line. The 9 `:GetAsync` lines are DataStore / MemoryStore reads, except one plugin line (`thankYou...main:15`, pastebin). `HttpEnabled = false` blocks HTTP anyway.
- **Every URL in game code:** `Shared.CrewConfig:56-57` (comment examples of id formats) and `UI.SettingsPanel:70` `rbxasset://textures/ui/LuaApp/ExternalSite/discord@3x.png` (Roblox's built-in icon; no link, nothing to click). There are no webhooks, no invite links, and no Discord link.
- **Teleports:** `TeleportService` 0 hits. There are no teleport targets.
- **Social prompts:** `GroupService:PromptJoinAsync(427251353)` (`UI.FreeRewardPanel:219`); `SocialService:PromptGameInvite` (own game); `PromptRsvpToEventAsync(id)`, with the id from `ProgressConfig:452` = `"8590722656526008980"` or typed by an admin (digits only, `AdminAbuseService:495`). There are no favourite or follow prompts.
- **Badge:** `Missions.Config:120` `BossBadgeId = 3745194309340488`, awarded by `Services.MissionService:725`. Which universe owns it is not checked yet (see the Studio list at the end).
- **DataStores** (all written by the server from server state): `RoadsterEscapeOpen_v1`, `RoadsterBestChase_v1` (DataService), `RoadsterRaceBest_v1` (Lib.RaceBoard), `RoadsterCrews_v1` / `RoadsterCrewChase_v1` (CrewConfig). **MemoryStore:** `TRC_AdminAbuse_State_v1` and EventTally maps. No store is shared with another game, and no client can name a store or key.
- **Analytics:** `AnalyticsService` custom and funnel events (Roblox's own dashboard) only.

## 5. Stored scripts and long StringValues: inert (PROVEN)
- `ServerStorage._OldGame.RoadsterServer` (Script), `.RoadsterClient` (LocalScript) and 5 ModuleScripts: they do not run while stored in ServerStorage. 0 references to `_OldGame`, `RoadsterServer` or `RoadsterClient` in the live scripts. Pattern hits inside them: a JobId GUID seed and DataStore `RoadsterEscape_v1` only.
- `ServerStorage.MXRemoved.{Main,East,West,}Terrain.Tiles` (4 ModuleScripts): 0 requires or references (the 15 "Tiles" hits are `GalaxyTiles`).
- StringValues `MT2Assets.MapOriginals.*`, `MXRemoved.HaloMove.*`, `MXRemoved.DistrictH.*`: 0 references to `MapOriginals`, `HaloMove` or `MXRemoved` in live scripts, and no `loadstring`. They are text copies kept for tools. `InsertService.InsertionHash` is Roblox's own insert marker. `CoreGui.__MCPSessionIdentity` is the MCP plugin's id.

## 6. Toolbox content: no scripts (PROVEN by path)
There are 0 scripts under `ServerStorage.ToolboxProps`, `MapProps`, `MXKit*`, `ReplicatedStorage.RoadsterAssets` (car bodies, StoreProps) or `Workspace`. The two `Flashlight2.Flashlight` Tool instances hold no script, so they do nothing. `ReplicatedStorage.SoccerField.Kick` is the game's own remote: `Services.SoccerService:198-220` handles it with a reach check, a 0.2 s limit and a capped speed, and `Controllers.SoccerController:405-407` fires it. The game's other remotes are made at run time by `Shared.Net` from `Shared.NetDefs` into `ReplicatedStorage.Remotes`: 58 ToServer events, 16 ToClient-only events and 17 RemoteFunctions, each with a per-player rate limit and an argument type check (`Net:111-151`).

## 7. Plugins (the infection route): one to remove

**Which plugin the dump's 15 PluginGuiService scripts belong to:** thankYou / toolManager / changeLog are **Drone's Public Plugins** (they print "[Drone's Public Plugins]"; same sources in store plugin 7571803839).

| Asset (newest version on disk) | Name / creator (economy API) | Verdict | Why |
|---|---|---|---|
| **7571803839** (28297472007, 2026-05-14) | **Drone's Public Plugins / DroneMiner967_Gaming (user 122092074, not verified)** | **WORTH REMOVING** | See the details below this table. |
| 144950355 (29222694894) | Building Tools by F3X / GigsD4X | fine | `AutoUpdate.AutomaticUpdating:39` `require(580330877)` ("GetLatestBT", GigsD4X) runs only when F3X is used as an in-game Tool (`:34`), never in the plugin. Export posts to `f3xteam.com/bt/export` only on the user's Export press (`SyncAPI.SyncModule:1640`). |
| 13916111004 (28683732911151) | Rojo / Rojo Foundation group | fine | `RequestAsync` to the local Rojo server; writes scripts only on sync, by design |
| 4725618216 (18558444296899) + local `moony_v34000.rbxmx` | Moon Animator 2 / xsixx | fine (HYGIENE: two copies installed) | `InsertService:LoadAsset` of animation ids the user types; `loadstring` of the user's own marker code |
| 701506235 (8585197923944) | DataStore Editor / sleitnick (verified) | fine | writes a ModuleScript only on export |
| 333507912 (29568662954) | Lines of Code / sleitnick | fine | reads Source only |
| 165534573, 165687726, 166951203 | ResizeAlign, GapFill, MaterialFlip / stravant | fine | `loadstring("return "..input)` evaluates numbers typed into its own box |
| 144938633 | Archimedes / Scriptos | fine | |
| 5070921519 | Resurface / cxmeels | fine | |
| 1274343708 | RigEdit Lite / Arch_Mage (verified) | fine | |
| 716953901 | Blender rig exporter / Den_S (verified) | fine | Import adds a temporary non-archivable Script to Workspace so you can paste data, then destroys it (`RbxAnimations:457-465`) |
| 9698793088 (35591352390) | RigRush Studio / Markos_Lightspeed | fine (HYGIENE) | fetches avatars through the third-party proxy `avatar.roproxy.com` (older version: `fetch-outfit-by-tigerblox.koyeb.app`) with a typed username or id |
| 10041738663 | Load Character / Fliktem | fine | |
| 1836614749 | Documentation Reader / BayesBot | fine | writes a doc Script into its own folder |
| 5601031949, 5602424610, 3704545736, 1677658659, 18429174423, 143613186 | Studio Tweaks, Part Face Selector, Paint on click, Time Tracker, 6to15, Model Resize | fine | nothing risky |
| local `MCPPlugin.rbxmx` | robloxstudio-mcp (chrrxs) | fine (it is the coordinator's own tool) | talks to `http://localhost:58741`, checks `registry.npmjs.org/@chrrxs/robloxstudio-mcp/latest`; runs Luau and writes scripts by design |
| local `RCFAssetSetup.rbxm` | the user's own helper (another game's guard/carry animations) | fine (HYGIENE: not for this game) | rewrites `config` / `carryHandler` sources only on its button |

**Drone's Public Plugins: details**
- **Remote code on every load:** `Drone's Plugins.Main:15-20` runs `require(game:GetObjects("rbxassetid://9706099298")[1])` on every load. That asset is "pluginVersion", a Model owned by the same user and updated 2024-01-26. Opening the change log also runs `changeLog.load:31` `require(game:GetObjects("rbxassetid://10533431765")[1])` ("PluginLogData"). Whoever controls that account can change those two models, and the new code then runs with plugin rights in every Studio session.
- **Script injection required:** `Main:155-170` refuses to work without script-injection permission.
- **What it can insert into a place:** a `DPPRemover` Script into ServerScriptService when its setting is on (`Main:537`), `CrossServerCommunicator` (`crossServer.protocols.updateScript.click:12`), a 3DNotes remover Script (`3DNotes.team.toggle.click:46`), and a ModuleScript `return require(8087209360)` (`propertyLib.createModule.click:8`, asset "PropertyLibrary", same author).
- **Web call:** `thankYou...main:15` calls `GetAsync("https://pastebin.com/raw/Bubfxbmv")`.
- **The place today:** the dump proves none of those scripts is in this place.
- **Not checked:** the current contents of 9706099298 and 10533431765. Downloading them needs a signed-in asset request, so their code was not read.

Not one plugin file contains a long encoded blob (0 hits of 120+ base64/hex characters in all 47 files).

## 8. Findings list

| # | Severity | Where | What | What to do |
|---|---|---|---|---|
| F1 | **OWNER MUST CONFIRM (would be MONEY GOES ELSEWHERE + STRANGER HAS POWER if not yours)** | groups API `v1/groups/427251353` | `"owner": {"userId": 11571605139, "username": "JeremyHi1010"}`; Cedar_RB's role is named "Owner" at rank 1 | Confirm JeremyHi1010 is your account. If it is not: on Creator Dashboard > Communities > North & Co. Games, check Revenue > Payouts (one-time and recurring) and Roles > permissions (spend funds, configure experiences) |
| F2 | HYGIENE (risk) | plugin 7571803839 `Main:18`, `changeLog.load:28,31` | remote `require(game:GetObjects(...))` on every Studio start; needs script injection | Uninstall Drone's Public Plugins (Studio > Plugins > Manage Plugins) |
| F3 | EXPLOITABLE (minor, capped) | `ServerScriptService.Lib.Activity.Bowl:80-91` | the client reports the number of pins down (0..10). An exploiter can always report 10. Pay is capped by `Activities.Pay` (bowl 400 a run, decay 0.8, **HourCap 6,000** before multipliers). | Optional: count pins on the server |
| F4 | HYGIENE | `Shared.Roles:23` | `4119550985, -- 7kegg` resolves to **n0l1here** | Fix the id or the comment (label only) |
| F5 | HYGIENE (policy) | `ProgressConfig:677-682`, `Services.ShopService:80-150` | the FREE REWARD asks players to "Like the game" for $3,300. Roblox rules forbid rewarding votes. Likes are not verified, so this is a policy risk, not a security one. | Owner's call |
| F6 | HYGIENE | `Services.CrewService:366` | crew leaders can show any public image id as the crew picture. The type is checked; the image is moderated by Roblox. | none needed |
| F7 | HYGIENE | `%LOCALAPPDATA%\Roblox\79943553\InstalledPlugins\*` | old versions of most plugins are still on disk (e.g. 5 of Moon Animator), plus a local Moon Animator copy | optional cleanup |
| F8 | HYGIENE | plugin 9698793088 | third-party avatar proxy `avatar.roproxy.com` | fine to keep; it sends only the name you type |
| F9 | HYGIENE | `ServerStorage._OldGame`, `MXRemoved.*` | dead code and text copies kept in the place (inert, proven) | optional cleanup |

FINE (checked, nothing to do): ProcessReceipt, all products and passes, all admin/test gates, all DataStores, Soccer remote, Studio-only hooks, ServerStorage contents, Toolbox models, 21 other plugins.

## 9. What I read vs. what I proved
- **Proven by data:** everything in sections 1, 2, 5 and 6; the names in section 3; the plugin inventory and its pattern hits; the group owner; that `src\` equals the place.
- **Read only (not exhaustively):** the cheat-resistance of the ~90 client-to-server handlers. I read Net, ShopService, GarageService, CodeService, CoinService, ActivityService/Bowl, AdminAbuseService, RoleService, SoccerService and the money-drop claim (each has a server-side reach, ownership or cooldown check). Not every other handler (chase pay, missions, races, crews, stores) was traced line by line for cheats. The malware and money questions do not depend on them.
- **Not checkable from here:**
  - Group payouts, revenue splits, who holds spend permissions, and experience collaborators need the owner signed in at Creator Dashboard > Communities > North & Co. Games > Revenue > Payouts, Roles, and the experience's Collaboration page. A wrong entry would be any recurring or one-time payout, or any role with "Spend group funds" or "Edit experience", given to an account that is not yours.
  - Whether JeremyHi1010 is yours.
  - The current code inside Drone's remote modules 9706099298 and 10533431765.
  - The owners of the hundreds of image, sound and mesh asset ids. They carry no money and no code, so I did not check them.

## For the coordinator to run in Studio (or with the owner's OK, on the public web)
1. Read `ServerScriptService.LoadStringEnabled` in the Properties panel (expected false; no game code uses `loadstring` anyway).
2. Badge 3745194309340488: `BadgeService:GetBadgeInfoAsync(3745194309340488)`, or the public `https://badges.roblox.com/v1/badges/3745194309340488`. Check `awardingUniverse.id == 10772217708`. (I did not call it: not one of the contract's named APIs.)
3. Event 8590722656526008980 (`ProgressConfig:452`): confirm on the Creator Hub events page of universe 10772217708 that the event is this experience's own. (No named public API.)
4. Ask the owner: is JeremyHi1010 (11571605139) your account?
5. Ask the owner to uninstall Drone's Public Plugins (7571803839).
