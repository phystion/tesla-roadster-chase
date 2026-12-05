# V5 SOUNDS: the rows of `SkydiveConfig.Sfx` (2026-11-28)

Spec: `reports\V5_design.md` (D13, B15, F18). Every row is `name = { id = 0, volume, pitch = 1, loop, start = 0 }`: S writes the
table with id 0; the coordinator finds each sound, measures it (length, onset, level: `AudioPlayer:GetWaveformAsync` as before)
and fills `id` (and `start` when the sound's onset is late). **A row with id 0 plays nothing and nothing breaks** (the dive's
player `Shared/SkySfx`; the film falls back to today's CineSounds row named in "fallback" while the id is 0). Every volume and
pitch below is a GUESS [MINE] to be set by ear. 29 rows: 12 for the dive, 5 for the bouncer (the film's bounce uses them too),
12 for the films.

---

## 1. THE ROWS

### The dive (D: `Controllers/SkydiveController`, `SkydiveSkyController`, `UI/SkydiveHud`; the diver's own client)

| name | what it must sound like | length | loop | where / when | volume |
|---|---|---|---|---|---|
| windFall | the roar of air rushing past a body in free fall: broadband, a low rumble under a hiss, no whistle tones, no gusts that repeat audibly | 4 .. 8 s | yes (seamless) | free fall; volume 0.25 + 0.75 x speed / 176, pitch 0.8 .. 1.2 with it; a flare x 0.6 | 0.6 |
| windCanopy | the softer, steady wind under a glider: smooth, lower, less hiss than windFall | 4 .. 8 s | yes | under the glider; 0.15 + 0.35 x the forward share | 0.45 |
| flutter | fabric flapping in the wind: a parachute / paraglider canopy's flutter, rhythmic but irregular | 2 .. 4 s | yes | under the glider; 0.3 + 0.5 x the speed share | 0.5 |
| gliderOpen | the canopy catching air: a deep fabric WHUMP with a short snap, then a rustle as it settles | 0.6 .. 1.2 s | no | the glider opens (a press or by itself), at the body | 0.9 |
| gliderClose | the canopy let go: a quick fabric whoosh-rustle, a light zip | 0.4 .. 0.8 s | no | the glider closes | 0.7 |
| ringSoft | through a big ring: a bright, airy chime-whoosh | 0.4 .. 0.8 s | no | rings of kind big / easy / breakout / canopy | 0.7 |
| ringSharp | through a tight ring: a quick swish with a high metallic ping | 0.3 .. 0.6 s | no | slalom / hard / gate / gap / mover | 0.7 |
| ringChain | a short rising blip | 0.15 .. 0.3 s | no | the chain's rings, pitch +0.06 a ring down the chain | 0.6 |
| cloudBand | flying through a cloud: a soft, muffled whoosh with a damp hiss | 1.5 .. 3 s | no | once each pass through the cloud deck's white-out (as the white goes over 0.5) | 0.6 |
| landSoft | landing under a glider: two light running steps on ground / deck and fabric settling | 0.6 .. 1.2 s | no | a glider's touch-down | 0.8 |
| landThud | a body landing from a fall: a dull thump and a scuff (no voice) | 0.3 .. 0.6 s | no | a touch-down in free fall | 0.8 |
| targetSting | a short bright musical sting: 2 or 3 rising notes (brass or synth), triumphant | 1.0 .. 1.8 s | no | LAND IN TARGET's prompt | 0.8 |

The ring rows play in place of today's ring sound (the race boost: `Race/FeatureConfig.Effects`); while a ring row's id is 0
that boost sound plays as today. Each kind's row and pitch: `SkydiveConfig.Rings.Kinds[k].sfx / .pitch` (S).

### The bouncer (D: `Controllers/BouncerController`, `Controllers/RaceFeatureController`; also the film's shot C)

| name | what it must sound like | length | loop | where / when | volume |
|---|---|---|---|---|---|
| castleBoing | a car slamming into a big inflatable bouncy castle: a deep, rubbery BOING with a springy wobble in its tail | 0.8 .. 1.5 s | no | at the castle's mat: the kick (gameplay, every client that sees it) / the film's contact | 1.0 |
| castleAir | the air pushed out of the inflatable: a short, soft hiss-puff | 0.5 .. 1.0 s | no | 0.35 s after the boing, at the castle | 0.6 |
| whooshUp | something shot straight up fast: a rising whoosh | 0.8 .. 1.5 s | no | at the car, the kick / the film's release | 0.9 |
| airBrake | a strong blast of air slowing a fall: a short rising jet-whoosh | 0.5 .. 1.0 s | no | the bounce's soft-landing brake starts (the car's own client) | 0.7 |
| bounceLand | a car set down softly on its springs: a cushioned thump and a suspension creak | 0.4 .. 0.8 s | no | the bounce's touch-down (the car's own client) | 0.8 |

Gameplay bounce, seconds from the kick: castleBoing 0, whooshUp 0, castleAir 0.35, airBrake about 5.4 (when the brake starts),
bounceLand about 5.8 .. 6.2 (the touch). The castle's squash and its two sounds play on every client that sees the bounce.

### The films (F: `Shared/SkydiveIntro` `SoundRows`; "fallback" = today's `AdminAbuse/Config.CineSounds` row used while the id is 0)

| name | what it must sound like | length | loop | where / when | fallback | volume |
|---|---|---|---|---|---|---|
| vestRustle | a nylon life vest handled: a rustle with buckles clinking lightly | 0.5 .. 1.2 s | no | the gear-on: the grab, both hands, on, it settles, the last tug | cloth | 0.8 |
| strapClick | a plastic buckle snapping shut: a crisp click | 0.2 .. 0.4 s | no | the gear-on: the buckle | beep + phoneClick | 1.0 |
| strapTug | a webbing strap pulled tight: a short zip | 0.2 .. 0.5 s | no | the gear-on: the tugs | leather | 0.8 |
| footstep | one sneaker step on asphalt | 0.2 .. 0.4 s | no | A4's turn, GET IN's walk | step1 / heel | 0.7 |
| doorOpen | a sports car's door unlatching and opening (for an upward door a soft hydraulic hiss) | 0.6 .. 1.2 s | no | GET IN 0.95 | (none) | 0.9 |
| doorClose | a solid sports car door shutting: a heavy thunk | 0.4 .. 0.8 s | no | GET IN 2.30 | (none) | 1.0 |
| seatSettle | sitting down in a leather car seat: a creak and a soft thud | 0.4 .. 0.8 s | no | GET IN 1.85 | leather | 0.7 |
| engineStart | the car powering up: a short rising start-up that ends where the film's engine idle loop begins (the same character as the game's engine loop) | 1.0 .. 2.0 s | no | GET IN 2.50 | (none) | 0.9 |
| revRun | a hard launch rev from a standstill, the engine loop's character | 1.0 .. 2.0 s | no | B 0.05 (after GET IN) | (none) | 1.0 |
| brakeStop | tyres scrubbing to a controlled stop from speed: a short squeal that settles | 1.0 .. 1.5 s | no | E4 1.20 | (none) | 0.8 |
| windSky | wind high above the clouds: thin, airy, a soft whistle, calm | 6 .. 10 s | yes | D1 after the cloud deck, D2, the hold | wind | 0.5 |
| holdSting | a short suspense sting as the car hangs at the top: a held synth swell with a soft cymbal | 1.5 .. 2.5 s | no | the hold's first frame | (none) | 0.7 |

Kept as they are (today's CineSounds rows, no new id): engine, engineIn, road, wind, air, jet, jets, weightless, chirp, flame,
elecPass, passHero, whooshBig, thud, springs, sub, jetRise, thruster, blowoff.

---

## 2. HOW IT FLOWS (the rules F's and D's checks prove)

1. A loop never starts or stops at a cut: its level at a shot's first moment is its level at the previous shot's last moment
   (`mixFor`'s keys); every change is a ramp of 0.25 s or more; no loop moves by more than 0.15 in 0.1 s.
2. At every moment at least one loop is at 0.15 or more: never silence.
3. A one-shot is never stopped by a cut: its tail plays out under the next shot.
4. A cue falls at least 0.05 s after a cut (never on the cut's frame).
5. The hold -> the dive: the film's sound fades out over 0.4 s from the dive's first frame while the dive's `windFall` fades in
   over the same 0.4 s from the hold's wind level (0.25) [MINE].
6. The dive -> the ground: the wind loops fade out over 0.3 s at the touch-down, under `landSoft` / `landThud`.

---

## 3. THE FILMS, SHOT BY SHOT (film seconds)

Loops are written `name start -> end` (the level at the shot's first and last moment); one-shots `name @ second (volume)`.

### LEAP OF FAITH, cut "full" (20.2 s to the hold; the contact at 14.244, the release at 14.744, the cloud deck at about 17.19)

| shot | s | loops | one-shots | hand-over to the next |
|---|---|---|---|---|
| A1 the vest on the bonnet | 0.0 .. 2.2 | air 0.5 | vestRustle @ 1.07 (0.9), @ 1.85 (0.7) | air continues at 0.5 |
| A2 arms through | 2.2 .. 4.2 | air 0.5 | vestRustle @ 2.25 (1.0), @ 2.63 (0.8); strapTug @ 3.55 (0.7) | air 0.5 |
| A3 the strap | 4.2 .. 6.0 | air 0.5 | strapClick @ 4.78; strapTug @ 5.10 (0.9); vestRustle @ 5.50 (0.6) | air 0.5 |
| A4 a nod, the turn | 6.0 .. 8.0 | air 0.5 | footstep @ 7.55 (0.8), @ 7.78 (0.7) | air 0.5; the steps' tails into G |
| **G get in** | 8.0 .. 11.2 | air 0.5 -> 0.35; engine 0 to 10.6, then -> 0.45 (idle) | footstep @ 8.10, 8.40, 8.70; doorOpen @ 8.95; seatSettle @ 9.85; doorClose @ 10.30; engineStart @ 10.50 | engine 0.45 and engineStart's tail carry into B |
| B the run | 11.2 .. 13.8 | engine 0.45 -> 0.85 (by 11.45) -> 1.0; road 0 -> 0.6 (by 11.6) -> 1.0; wind 0.25; air 0.35 -> 0.2 | chirp @ 11.23; revRun @ 11.25; flame @ 11.35; elecPass @ 12.75 (0.8) | engine, road 1.0 into C |
| C the bounce | 13.8 .. 15.8 | engine 1.0 -> 0.25 (14.39) -> 0 (15.44); road 1.0 -> 0 (14.34); wind 0.2 -> 0.7 (15.74) | castleBoing @ 14.244; thud @ 14.244 (0.9); springs @ 14.364; sub @ 14.564; castleAir @ 14.594; whooshUp @ 14.694; jetRise @ 14.944 | wind 0.7 into D1 (D1 ramps it to 1.0 over 0.4 s: today's jump 0.7 -> 1.0 at the cut goes) |
| D1 up through the clouds | 15.8 .. 18.2 | wind 0.7 -> 1.0 (16.2); jet 0.4 -> 0.9; windSky 0 to 17.3, then -> 0.6 | flame @ 15.85; thruster @ 15.85 (0.6); cloudBand @ 16.99 | wind 1.0 -> D2's 0.9 in its first 0.25 s; jet 0.9 -> 0.8; windSky 0.6 |
| D2 the top | 18.2 .. 20.2 | wind 0.9 -> 0.3; jet 0.8 -> 0.2; jets 0 -> 0.9 (18.6); weightless 0 -> 0.6; windSky 0.6 -> 0.4 | blowoff @ 18.25; thruster @ 18.45 | into the hold's levels |
| THE HOLD | 20.2 .. | jets 0.6, weightless 0.6, wind 0.25, windSky 0.35 | holdSting @ 20.20 | into the dive: rule 5 |

### RING RUN, cut "event" (25.8 s; everything from A1 on = "full" + 5.6 s: the contact at 19.844, the deck at about 22.79)

| shot | s | loops | one-shots | hand-over to the next |
|---|---|---|---|---|
| E2 the convoy up the rock | 0.0 .. 3.2 | engine 1.0; road 0.9; wind 0.45 | flame @ 0.10; passHero @ 1.90; whooshBig @ 2.00 (0.8) | engine 1.0, road 0.9, wind 0.45 into E4 |
| E4 down the avenue, the stop | 3.2 .. 5.6 | engine 1.0 -> 0.35 (from 4.2, braking); road 0.9 -> 0.2; wind 0.45 -> 0.1; air 0 -> 0.3 (from 5.0) | brakeStop @ 4.40 (today's elecPass here goes: the car brakes) | engine 0.35 fades to 0 over A1's first 0.6 s (the driver got out); air -> 0.5 over 0.4 s |
| A1 .. A4 | 5.6 .. 13.6 | air 0.5 (engine 0.35 -> 0 by 6.2) | vestRustle @ 6.67, 7.45, 7.85, 8.23, 11.10; strapTug @ 9.15, 10.70; strapClick @ 10.38; footstep @ 13.15, 13.38 | as "full" |
| G get in | 13.6 .. 16.8 | as "full" | footstep @ 13.70, 14.00, 14.30; doorOpen @ 14.55; seatSettle @ 15.45; doorClose @ 15.90; engineStart @ 16.10 | as "full" |
| B | 16.8 .. 19.4 | as "full" | chirp @ 16.83; revRun @ 16.85; flame @ 16.95; elecPass @ 18.35 | as "full" |
| C | 19.4 .. 21.4 | as "full" | castleBoing @ 19.844; thud @ 19.844; springs @ 19.964; sub @ 20.164; castleAir @ 20.194; whooshUp @ 20.294; jetRise @ 20.544 | as "full" |
| D1 | 21.4 .. 23.8 | as "full" | flame @ 21.45; thruster @ 21.45; cloudBand @ 22.59 | as "full" |
| D2 | 23.8 .. 25.8 | as "full" | blowoff @ 23.85; thruster @ 24.05 | as "full" |
| THE HOLD | 25.8 .. | as "full" | holdSting @ 25.80 | rule 5 |

The cuts "run", "bounce", "jets" keep today's sound, plus the new rows in their shots C / Cb / C2, D1, D2 and the hold
(castleBoing, castleAir, whooshUp at the contact / release; windSky; cloudBand; holdSting) and D1's 0.4 s wind ramp.

---

## 4. WHERE EACH ROW PLAYS (one line each)

windFall, windCanopy, flutter: the diver's client, parented to the body's root (heard by the diver; other clients hear nothing:
cheap). gliderOpen, gliderClose, ring rows, landSoft, landThud: the diver's client at the body. cloudBand: the camera (2D).
targetSting: 2D (the HUD). castleBoing, castleAir: at the castle's mesh (every client that sees a bounce). whooshUp, airBrake,
bounceLand: at the car's chassis (whooshUp on every client that sees it; airBrake, bounceLand on the driver's own). The film's
rows: CineAudio's own (2D, the film's mix).
