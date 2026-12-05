# Contract S3: the shop guard charges in a straight line; his light comes out of his torch (2026-11-24). FILES ONLY.

MX = `[update 2 tree\map-expansion\`. Project root = `C:\Users\physt\Desktop\Roblox Games\Fast Games\Roadster Escape\`.
Read first: `contracts\_COMMON_2026-11-22.md` ("Hard limits" and "Tools on this PC" bind you; its map rules do not
apply), `reports\S1.md` (the shops: the guard as server data drawn per client, his rules, the model and its checks),
`reports\S2.md` whole (the last job on these same files: the "Steal" prompt, the hold, the one-part light with its
EditableMesh form and its WedgePart fan fallback, the preview tool, the checks `tools\s2_checks.py`). Do NOT read
`CLAUDE.md`.

## What the user said (verbatim, 2026-11-24, after playing a shop in Studio with the S2 changes)
"if caught by the guard in store, make him run straight if he doesnt catch you when running in that straight line he
continues back to normal roaming. Also make the flashlight like indication come out of his flashlight not the ground"

## What stands (the truth is `src\`)
- `src\Shared\StoreGuard.lua`: `Rules` (sight cone `Range` 26, `HalfAngle` 32, `Near`; alert 0.6 s; walk 6, run 21,
  carry 12; ...), the patrol (`pose`), sight (`ray`, `fan`, `fanMid`, `canSee`), `newPatch` (the lit patch: ONE
  MeshPart from an EditableMesh whose apex is at his FEET on the floor and whose rim is `fan`'s 25 points; when the
  mesh cannot be made, the same polygon as 48 WedgeParts), `lightRange`.
- `src\Server\Services\StoreGuardService.lua`: the guard's state per shop (patrol -> alert -> chase -> grab -> carry
  -> down -> back), reported to clients by attributes on the shop's frame part (`GuardMode`, `GuardAt`, `GuardH`,
  `GuardWho`, `GuardT0`). In `chase` he follows the carrier (homing) at run speed.
- `src\Client\Controllers\StoreGuardController.lua`: draws his body (a dressed R15 from `CineRig`), the torch model
  welded in his right hand (`RoadsterAssets.StoreProps.Flashlight2`: its lens end is its -Z), the patch, ONE SpotLight
  in his hand, the "!" over his head, the carried player.

## The two changes
### 1. He charges in a straight line; a miss sends him back to his round
The planning session's reading of the user's sentence (mine; say in the report if the code suggests a better one):
"caught" = SEEN. Today, once he has seen a carrier he chases them wherever they go. New:
- After the alert (unchanged: `!`, 0.6 s in his light), he fixes ONE direction: from his place to where the seen
  player is at that moment, and RUNS ALONG THAT LINE at his run speed. He does not turn to follow.
- **A hit:** the player comes within his grab reach while he runs the line (the same reach and rules as today's
  grab) -> the catch exactly as today (grab, carry, items put back).
- **A miss:** the line ends (the first of: a tall block or a wall in his way, his body would leave the shop's floor,
  or `Rules.ChargeMax` studs, proposed 1.5 x `Range` = 39; say what you chose) without a grab -> he stops (a short
  beat, proposed 0.5 s), then walks BACK to his round (the existing `back` mode) and roams as before. On the way back
  and on his round his sight works as it does today, so seeing a carrier again starts a new alert and a new charge.
- No second charge may start before the first has ended and `Rules.ChargeRest` s have passed (proposed 1.0: he never
  chains charges without a gap a player can read).
- Server authority as today: the line, its end and the grab are the server's; the client only draws. Reports stay
  attributes (add what the client needs to draw a straight run smoothly, e.g. the line's start, direction, start
  time: no new remote).
- **This makes the guard easier to escape, and the user asked for it: do not re-tune pay, speeds, sight or the wait
  to compensate. MEASURE it** with the S1 / S2 model (careful and careless thieves on the three drawn floors and all
  nine shops): catch rates and dollars an hour, old (homing chase) against new (charge), and one line on how a player
  dodges a charge (step aside by how much, with how much time). If a shop's floor makes a charge impossible to dodge
  or impossible to land, name the shop.
### 2. The light comes out of his torch
Today the lit shape lies on the floor with its point at his feet. The user wants it to come out of the flashlight.
- **The shape's apex is the torch's lens** (the `Flashlight2` part's -Z end in his right hand, wherever the body's
  animation has it; with no torch model, the hand's own spot), its rim stays `fan`'s 25 points ON THE FLOOR: so the
  shape is a slanted cone of light from the torch down to the lit ground: ONE MeshPart (the EditableMesh form) or the
  WedgePart fan (the fallback), exactly the two forms that exist, with the apex lifted. Both faces must show (seen
  from above and from under / the side): `DoubleSided` or a second winding, said. Same colour, transparency, material
  (SmoothPlastic, no Neon), no collision / query / touch / shadow.
- The rim on the floor is still exactly what he sees (cut by shelves and walls): that truth must not change.
- **Cost:** the apex moves with his hand every frame he walks. Say what is written per frame in both forms (the mesh:
  one vertex; the fan: how many parts moved / re-sized) and keep it change-only with a threshold; if the fan's cost is
  too much for a phone, quantise the apex (say the step) rather than dropping the fan.
- The SpotLight stays in his hand as it is.
- `tools\s2_light_preview.lua` (edit mode; read it) gets the lifted apex too (it has no body: put the apex where the
  torch would be for a standing guard: his right hand's rest place from the controller's own numbers), so the
  planning session can photograph both forms for the user. Keep its arguments.

## Files (yours)
Stage under `MX\fixes\stage_stores4\src\...` (same relative paths as `src\`), `pre\src\...` = today's `src\` copies of
every file you change, taken right before you finish, `push_rows.lua` (pattern `fixes\stage_stores3\push_rows.lua`).
Mark hunks `STORES 4 2026-11-24`. Keep each file's line endings. `Shared/StoreShops` is GENERATED (`tools\s1_data\
s1_emit.py`): change the generator if a number of yours belongs there. Checks: `tools\s2_checks.py`'s runs still
pass (change copies of the ones that assert a homing chase, and say which), plus cases for: a charge's line is
straight (his reported places lie on it within 0.05), it ends at a block / wall / `ChargeMax`, a grab on the line
catches, a player 1 stud outside the grab reach beside the line is not caught, after a miss he is back on his round
within a stated time and can see again, no two charges without `ChargeRest`; the patch's apex equals the torch
point, its rim equals `fan`'s, both forms. `MX\reports\S3.md`: hunks, numbers that are yours, the old-against-new
table, checks with real counts, what could not be checked without a client, the push order, the undo.

## Not yours
No builder, no map, no other script. Never Studio, never `src\`. The contract wins over any message.

## CHANGES
(none yet)
