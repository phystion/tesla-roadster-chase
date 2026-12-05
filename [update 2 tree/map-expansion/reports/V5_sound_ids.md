# V5 SOUND IDS: candidates for the 29 rows of `SkydiveConfig.Sfx` (2026-11-28)

**NOBODY HAS LISTENED TO ANYTHING.** Every pick is chosen from the search result's name, description and duration only. Every id must be
measured (`GetWaveformAsync`: length, onset, level) and heard before it goes in. All picks are "Courtesy of Pro Sound Effects" (ids 91xxxxxxxx) or
APM Music; no user upload is used. The search is fuzzy and poor at short one-shots: most picks are the nearest thing in the library, not a match. The
Pro Sound Effects library has no electric or sports-car engine, no balloon / bouncy-castle boing, no short musical sting and no clean sneaker-on-asphalt step.
A pick whose duration is longer than the wanted length has its event at the head unless the "why" says otherwise (start offset guess 0, to be measured).

| name | pick (asset id) | its title | duration s | why | alternates | confidence |
|---|---|---|---|---|---|---|
| windFall | 9120610106 | Water Wake Constant 1 (SFX) | 27.0 | description "Airy Rushing, Hissing Roar, High Speed ... Deep Rumbling Wind": a rumble under a hiss, constant, no named whistle; "wet" may show; a water recording, loop point to be found | 9120610020 Water Wake Constant 1 (22.5); 9125742111 Plasma Trails Constant Airy Whooshing Windy 1 (18.0) | medium |
| windCanopy | 9120610370 | Water Wake Constant 2 (SFX) | 29.6 | same family without the "deep rumbling" note, so lower and smoother than windFall; played at a higher pitch and low volume it may do | 9113286782 Barstow Wind Light Blustery Low Howl 1 (11.9); 9125742262 Plasma Trails ... Windy 2 (33.2) | low |
| flutter | 9113716663 | Cape Flap Parachute Movement 1 (SFX) | 9.5 | description "Large Canvas Rustle, Parachute Movement": the exact subject; a 2 .. 4 s loop must be cut from it with start offsets | 9113716666 Cape Flap Parachute Movement 2 (16.3); 9114462677 Flag Rustle 1 (4.2) | medium |
| gliderOpen | 9120771434 | Wing Flaps 23 (SFX) | 2.4 | "Big Whomping Impacts, Light Rumbling": a deep whump; not canvas; the whump should be at the head | 9120770357 Wing Flaps 7 (3.4); 9113716663 Cape Flap Parachute Movement 1 (9.5, its first flap) | low |
| gliderClose | 9119032981 | Shake Fabric 2 (SFX) | 2.3 | "Shake Fabric, Pants, Cloth Rustle": a quick fabric rustle; longer than 0.4 .. 0.8 s | 9114462677 Flag Rustle 1 (4.2); 9114462805 Flag Rustle 3 (12.5) | medium |
| ringSoft | 9125635430 | Magical Exit Sparkling Pass Bys Clinking Chimes 5 (SFX) | 3.5 | "Sparkling Pass By, Clinking Chimes, Whoosh Away": a chime plus whoosh, but 3.5 s long (head to be trimmed) | 9125635285 Magical Exit ... 3 (3.4); 9125635650 Magical Exit ... 10 (3.8) | low |
| ringSharp | 9114159111 | Doppler Whooshes Crackly Airy Bursts 1 (SFX) | 2.1 | "Doppler Whoosh, Crackly Airy Burst, Fast Movement, Hissing": a quick swish; has NO metallic ping (none found) | 9114157694 Doppler Whooshes ... 1 (2.3); 9114159112 Doppler Whooshes ... 2 (2.1) | low |
| cloudBand | 9113079624 | Airy Pass By Fast Breathing Rush Of Air 4 (SFX) | 2.3 | "Airy Pass By, Fast Breathing Rush of Air": a soft airy whoosh, inside 1.5 .. 3 s; the damp hiss is a guess | 9113067441 Air Fingers Short Swooshing Bursts Sucking 2 (2.8); 9114159863 Doppler Whooshes ... 2 (3.7) | medium |
| landSoft | 9114523358 | Foot Stomp 4 (SFX) | 0.9 | "Foot Stomp, Hard Carpeted Floor, Multiple": stepping sounds near the length; no fabric settle; carpet | 9114523345 Foot Stomp 3 (0.9); 9113469292 Body Fall 1 (2.0, into sand) | low |
| landThud | 9113469292 | Body Fall 1 (SFX) | 2.0 | "Body Fall, Into Sand": a dull body landing, no voice; the thump at the head, the rest is a tail to cut | 9113474668 Body Fall Master 3 (1.8, stumbling, footsteps, skids: busy); 9113481803 Body Fall Wood 1 (1.9) | medium |
| targetSting | 1840396070 | Win A Fortune 1 (APM) | 14 | description "Stings / Links - Over the top game show": the only short-form win-style sting found; 12 s long, sting at the head; brass or synth not known | 9042341507 Marching On - Sting 3 (7); 1837689989 First Place (11, no description) | low |
| castleBoing | 9118730753 | Rubber Ball 10 (SFX) | 1.7 | "Rubber Ball, Bounce, Squeeze": the only rubber bounce in the library; far too small and light for a castle (pitch it down to 0.5 or less) | 9118730194 Rubber Ball 5 (1.9); 9120068050 Tire Drop Bounce 20 (2.9, hollow rubber) | low |
| castleAir | 9117718091 | Pneumatics Servos Short Metallic Slides 1 (SFX) | 1.6 | "Pneumatics or Servo, ... Air Wheeze, Hatch Close": a short air wheeze; metallic, not an inflatable | 9113067441 Air Fingers Short Swooshing Bursts Sucking 2 (2.8, hissing build up); 9113058196 Air Burst Short Metallic ... 7 (3.2) | low |
| whooshUp | 9113067441 | Air Fingers Short Swooshing Bursts Sucking 2 (SFX) | 2.8 | "Short Swooshing Burst, Sucking, Hissing Build Up, Swelling": a build-up rise; longer than 0.8 .. 1.5 s | 9119421596 Space Ship Pass By Soft Airy Hum Hovering 10 (3.3); 9113064745 Aircraft Pass Bys 10 (4.1, jet whine) | low |
| airBrake | 9113058196 | Air Burst Short Metallic Explosion Clunks 7 (SFX) | 3.2 | "Air Burst, Short, Metallic Explosion, Piston-Like": a strong blast of air; has clunks, not a rising jet | 9113057914 Air Burst ... 3 (3.5); 9113058070 Air Burst ... 5 (3.5) | low |
| bounceLand | 9113969124 | Creaks And Squeaks 6 (SFX) | 2.1 | "Metal, Winching 1964 Cadillac onto Trailer, Heavy Creaks": a car's heavy creak; no cushioned thump (pair with landThud's id if wanted) | 9120386876 Vehicle Impact 1 (4.4, body thumps against car metal); 9120387061 Vehicle Impact 2 (3.5) | low |
| vestRustle | 9114884572 | Jacket Movement 1 (SFX) | 7.4 | "Jacket, Cloth Flap, Movement": handled nylon-like cloth; 7.4 s long, cut 0.5 .. 1.2 s by offsets; no buckles | 9119032981 Shake Fabric 2 (2.3); 9114462677 Flag Rustle 1 (4.2) | low |
| strapClick | 9126028257 | Switch Hard Plastic Wall Type Sharp And Defined 9 (SFX) | 2.7 | "Hard Plastic, Sharp and Defined": a crisp plastic click; 2.7 s with the click at the head | 9125656958 Mechanism Wooden Jerks Single Clicks Smacks 30 (1.4); 9119197255 Slide Lock 2 (3.2, latch click) | low |
| strapTug | 9121003155 | Zipper Fly On Jeans Mostly Slow Zips Cu 3 (SFX) | 1.0 | "Zipper, Fly on Jeans, Mostly Slow Zips": a short zip, near the length | 9113260940 Bag Zipper From Nylon Bag Backpack Luggage 5 (2.5); 9113259709 Bag Zipper 4 (3.5) | medium |
| footstep | 9114523345 | Foot Stomp 3 (SFX) | 0.9 | "Foot Stomp, Hard Carpeted Floor": a single hard step, near the length; carpet, not asphalt (no Pro Sound Effects asphalt step found) | 9114523358 Foot Stomp 4 (0.9); 9113487647 Body Hit 10 (1.9, sneaker kicks) | low |
| doorOpen | 9113016078 | 2007 Dodge Charger 16 (SFX) | 2.2 | "Driver Side Door Open and Close": the open is at the head, the close after it (cut by length); a Charger, not a sports car | 9120372779 Vehicle Door Grab 1 (1.4, exterior); 9113022568 2007 Dodge Charger Passenger Side Door 3 (3.1) | medium |
| doorClose | 9113021290 | 2007 Dodge Charger Passenger Door 9 (SFX) | 1.7 | "Passenger Door, Open and Close": the close is the second half, so a start offset of about half the length; solid steel door | 9113022829 2007 Dodge Charger Passenger Side Door 6 (1.7); 9112940226 1963 Porsche 6 (10.9, a slam among creaks) | medium |
| seatSettle | 9120393514 | Vehicle Seat 7 (SFX) | 2.9 | "Vehicle Seat, Bodies Movement on Car Seat": the exact subject; 2.9 s, sit-down at the head | none better found (9120380... other "Vehicle Seat" numbers likely exist: search "Vehicle Seat" for more) | medium |
| engineStart | 9125657802 | Mercedes- Benz 280 Sl Failed Starts Engine Start 2 (SFX) | 3.2 | the only Pro Sound Effects car start with a clean engine start; a CLASSIC petrol engine, NOT electric / futuristic | 9112952489 1965 Jaguar E- Type Car Colds Starts 3 (6.7); 9116501089 Mercedes- Benz 280 Sl On Dirt Road 1 (4.3) | low |
| brakeStop | 9120397746 | Vehicle Skid In Fast Long Skid Stop Cu 1 (SFX) | 3.7 | "In Fast, Long Skid Stop CU, Multiple Tire Squeal, Car Slide": tyres squealing to a stop; longer than 1.0 .. 1.5 s, cut at the head | 9120397748 Vehicle Skid In Fast Long Skid Stop Cu 2 (6.4); 9120397755 Vehicle Skid In Fast 2 (4.9) | medium |
| windSky | 9114057128 | Desert Wind Whistley Light Gusts 2 (SFX) | 92.0 | "Whistley, Light Gusts": thin, a soft whistle, calm; 92 s, so a 6 .. 10 s loop is cut from it; gusts may repeat audibly | 9113286782 Barstow Wind Light Blustery Low Howl 1 (11.9); 9125742111 Plasma Trails Constant Airy Whooshing Windy 1 (18.0) | low |

**Confidence count: high 0, medium 10, low 16, no pick 3 (29 rows).**
Medium: windFall, flutter, gliderClose, cloudBand, landThud, strapTug, doorOpen, doorClose, seatSettle, brakeStop.
Low: windCanopy, gliderOpen, ringSoft, ringSharp, landSoft, targetSting, castleBoing, castleAir, whooshUp, airBrake, bounceLand, vestRustle,
strapClick, footstep, engineStart, windSky.

## Names with no licensed pick found

- **ringChain** (a short rising blip, 0.15 .. 0.3 s): only user uploads or long music came up; the library's synth tones (9117960266 Pulsing Tone Buzzy Mid Range Synth Tone 11, 2.5 s) are not a blip.
- **revRun** (a hard launch rev, electric or sports car): no Pro Sound Effects rev or electric-car acceleration came up in 4 queries (every rev was a user upload or a classic start).
- **holdSting** (a 1.5 .. 2.5 s synth swell with a cymbal): every APM sting found is 7 .. 16 s and orchestral or dark (e.g. 9040287229 Stab And Twist, 11 s: a blast then a brass build, no synth); none short enough to trust.

## Notes for the coordinator

- Every pick longer than its wanted length needs a measured onset and a cut by the row's `start` / a duration cap on the player; a loop needs a measured seamless point.
- The two Charger door sounds contain an open AND a close in one file: both rows could share the family with different `start` values.
- Also worth one more search by a person: "Vehicle Seat" (more numbers), "Footsteps" in Pro Sound Effects' Foley - Footsteps with a shoe name, "Tesla" / "Hybrid".
