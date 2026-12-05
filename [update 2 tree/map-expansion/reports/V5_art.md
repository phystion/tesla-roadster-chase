# V5 ART: the GLIDER tab's icon and one card per glider (2026-11-28)

Spec: `reports\V5_design.md` G3. The user's rule: a shop tab's icon and each item's card picture are Astra-generated art in the
format of the ones already there (the tab icons in `ProgressConfig.Icons`, the item cards in `UI/CardArt`), never drawn in code,
uploaded only on their go (one at a time after their roblox.com check of the first). Until an id exists nothing is a
placeholder: the tab shows the game's own FLY icon and each card its glider's colours as a swatch (as PAINT / TINT).

**Where each id goes:** the tab icon -> `ProgressConfig.Icons.glider = "rbxassetid://<id>"` (also the YOU NEED A GLIDER notice's
icon from then on); a card -> that glider's row `card = <id>` in `Shared/Config` `Config.Cosmetics.Glider` (CardArt draws it as
it draws the Body cards). Uploads to the game's owning group, North & Co. Games (427251353).

**How each is made** (the coordinator, with the codex-images skill):
1. A REFERENCE RENDER of our own model: `Gliders.model(id)` (D's module, once it is built) open over a neutral grey background
   in Studio, the camera below and a little in front of it at three-quarters, the whole canopy in frame (CLASSIC with no paint:
   red and white). The Body cards were made the same way from our own car renders.
2. Astra from that render in the set's style, keeping the exact shape and colours; 512 x 512; a transparent background; the
   item across the middle filling about 80 %; no text, no person, no ground, no shadow on the ground.
3. The outline: the tab icon gets the icon set's outline by `build\tools\finish_set_icon.py` (34 px #101318 at 512, as every
   tab icon); the cards as the Body cards (`assets\icons\cardart\body_*.png`).

**Style references:** the tab icons `assets\icons\paint.png`, `tint.png`, `flame.png`, `doors.png`, `cabin.png`; the cards
`assets\icons\cardart\body_roadster.png`, `body_orbit_grey_2026_11_24.png`.

---

## THE LIST (10 images)

| # | file | asset name | goes in | what it shows |
|---|---|---|---|---|
| 1 | `assets\icons\glider.png` | NC_TRC_Icon_Glider | `ProgressConfig.Icons.glider` | the tab icon: a ram-air glider canopy (an arched wing of red and white cells) from below and in front, its lines meeting at a small empty harness |
| 2 | `assets\icons\cardart\glider_classic.png` | NC_TRC_Card_Glider_Classic | row Classic `card` | CLASSIC: 9 cells on an arc, red and white in turn |
| 3 | `assets\icons\cardart\glider_dome.png` | NC_TRC_Card_Glider_Dome | row Dome `card` | SUNSET DOME: a round parachute of 8 gores, orange and white in turn, a small orange disc at its top |
| 4 | `assets\icons\cardart\glider_para.png` | NC_TRC_Card_Glider_Para | row Para `card` | PARAGLIDER: a wide, flat elliptical arc of 11 cells, lime and deep teal in turn |
| 5 | `assets\icons\cardart\glider_kite.png` | NC_TRC_Card_Glider_Kite | row Kite `card` | DIAMOND KITE: a flat diamond, its quarters red and yellow (top-left red, top-right yellow, bottom-left yellow, bottom-right red), a yellow tail ribbon |
| 6 | `assets\icons\cardart\glider_delta.png` | NC_TRC_Card_Glider_Delta | row Delta `card` | DELTA WING: a hang-glider's triangle sail in royal blue with white leading edges, a graphite keel and A-frame bar under it |
| 7 | `assets\icons\cardart\glider_twin.png` | NC_TRC_Card_Glider_Twin | row Twin `card` | TWIN ARC: two short arcs one over the other, crimson above, pearl white below |
| 8 | `assets\icons\cardart\glider_checker.png` | NC_TRC_Card_Glider_Checker | row Checker `card` | CHECKER: the 9-cell arc in a black and white chequer (each cell split front / back) |
| 9 | `assets\icons\cardart\glider_neon.png` | NC_TRC_Card_Glider_Neon | row Neon `card` | NEON PULSE: the 9-cell arc in a magenta -> violet -> cyan sweep across its span (the still of its moving colours) |
| 10 | `assets\icons\cardart\glider_admin.png` | NC_TRC_Card_Glider_Admin | row Admin `card` (and, if wanted, the RING RUN bar's prize circle and results card in place of the 3D model) | ADMIN GLIDER: the 9-cell arc in gold and carbon black in turn, a black shield with a gold lightning bolt on its middle cell |

---

## THE PROMPTS

Every prompt ends with the same tail: *"Chunky, soft 3D, glossy, lit from the top left, saturated colours, the same style as the
reference images; centred, filling about 80 % of a 512 x 512 square; transparent background; no text, no person, no ground, no
cast shadow, no outline (it is added afterwards). Keep the shape and colours of the reference render exactly."*

1. **Tab icon.** "A shop tab icon of a paraglider canopy: an arched ram-air wing made of nine cells alternating red (214, 52, 48)
   and white (240, 240, 236), seen from below and slightly in front, with thin dark suspension lines converging to a small empty
   harness under it." + the tail.
2. **CLASSIC.** "An item card of a ram-air glider canopy: nine box cells side by side on a gentle arch, alternating red (214, 52,
   48) and white (240, 240, 236), seen from below at three-quarters, thin dark lines from its outer and middle cells down to a
   point under it." + the tail.
3. **SUNSET DOME.** "An item card of a round parachute: a shallow dome of eight wedge-shaped panels alternating sunset orange
   (236, 108, 38) and white, a small orange disc at its top, seen from below at three-quarters, four thin dark lines down to a
   point." + the tail.
4. **PARAGLIDER.** "An item card of a paraglider: a very wide, flat elliptical wing of eleven narrow cells alternating lime green
   (120, 220, 80) and deep teal (20, 120, 110), seen from below at three-quarters, thin dark lines from its tips and middle to a
   point." + the tail.
5. **DIAMOND KITE.** "An item card of a diamond kite: a flat diamond tipped up at its nose, its four quarters red (214, 40, 46)
   and yellow (255, 214, 0) in a pinwheel pattern, a wavy yellow tail ribbon from its bottom point, one thin bridle line down."
   + the tail.
6. **DELTA WING.** "An item card of a hang-glider: a flat triangular sail in royal blue (35, 107, 237) with white leading-edge
   tubes, a graphite keel down its middle and a graphite triangle control bar hanging under it, seen from below and in front."
   + the tail.
7. **TWIN ARC.** "An item card of a double glider canopy: two short arched wings of six cells, one above and a little behind the
   other, the upper crimson (180, 30, 50), the lower pearl white (235, 239, 244), linked at their tips, thin dark lines down to a
   point." + the tail.
8. **CHECKER.** "An item card of a ram-air glider canopy of nine cells on a gentle arch in a black (27, 31, 40) and white
   chequer (each cell split front and back, alternating), seen from below at three-quarters, thin dark lines down to a point."
   + the tail.
9. **NEON PULSE.** "An item card of a ram-air glider canopy of nine cells on a gentle arch whose colours sweep from hot magenta
   (255, 60, 200) through violet (150, 80, 255) to bright cyan (60, 230, 255) across its span, glowing softly (not neon tubes),
   seen from below at three-quarters, thin dark lines down to a point." + the tail.
10. **ADMIN GLIDER.** "An item card of a premium ram-air glider canopy of nine cells on a gentle arch, alternating polished gold
    (232, 178, 52) and carbon black (40, 43, 50), on its middle cell a small black shield badge with a gold lightning bolt,
    seen from below at three-quarters, thin dark lines down to a point; an exclusive, rich look." + the tail.

---

## CHECKS BEFORE AN UPLOAD (the coordinator's)

- The image matches the reference render's shape and colours (a side-by-side look; the swatch colours of the row).
- 512 x 512, a real transparent background (no grey box), nothing touching the edges, no text.
- The first upload is checked by the user on roblox.com before the rest (the user's rule); each read back (GetProductInfo: an
  Image of group 427251353; the pixels equal the local file). Then the id goes into its row / key.

---

## STATE 2026-11-28 ~16:3xZ: ALL TEN ARE MADE AS FILES (not uploaded, not wired)

On the user's "Make the art". Finals: `assets\icons\glider.png` (1024) + `glider_512.png`, `assets\icons\cardart\glider_<id>.png` (512); sheet `assets\icons\cardart\sheet_gliders.jpg`.
Made by `build\tools\gen_glider_art.py` (the prompts as run; they differ from the ones above: front three-quarter view, four thick cords to a harness bar so each is one connected shape) from the reference renders `assets\icons\raw\cardart\refs\glider_ref_<id>.png` (`build\tools\render_gliders.py` over `glider_parts.json`, the parts of `Gliders.model(id)` dumped in Studio), then `build\tools\finish_glider_art.py` (34 px #101318 outline).
Departures: the TAB ICON is the icon set's chrome / gunmetal / cyan, not red and white (to match the other tab icons); CHECKER is its second take (`raw\cardart\glider_checker-v2.png`).
Not done: any upload; `ProgressConfig.Icons.glider`; the rows' `card` ids.

## THE FIRST UPLOAD (2026-11-28 ~16:5xZ, the user: "Upload the first")

The tab icon `NC_TRC_Icon_Glider` = 140027575541177 on North & Co. Games (one send, Success; read back: pixels equal the local 512 file, name whole, Image, the group). NOT wired. The nine cards are NOT uploaded: they wait for the user's roblox.com check of this one. Tools `build\tools\pack_glider_art.py`, `build\tools\glider_art_upload.lua`; record `build\upload\glider_records.json`.

## ALL TEN UPLOADED AND WIRED (2026-11-28 ~17:1xZ, the user: "Upload the rest"; pushed, not published)

North & Co. Games, one send each, every read-back clean (pixels equal the local file, name whole, Image, the group), 0 anomalies. Icon 140027575541177; cards Classic 119758938639213, Dome 130129666056976, Para 130731314071339, Kite 115245256709476, Delta 91239380631018, Twin 114117691143650, Checker 90101529140935, Neon 76848429047363, Admin 85040798835750 (`build\upload\glider_records.json`). `Shared/Config` 56,565 bytes and `Shared/ProgressConfig` 79,795 pushed under the lock (taken 17:13:34Z, released); Studio = disk 333 / 333; before: `backups\2026-11-28-glider-art\pre\`. Not seen in the shop by anyone.
