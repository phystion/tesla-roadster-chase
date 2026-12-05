# City 2 + the highway: the plan (2026-11-14; APPROVED by the user: "Go, highway first"; what is built: NOTES.md)

Works only in `[update 2 tree\city2.rbxl` (Studio place name "city2.rbxl"). Local copy only: never ported, never published by us.

**The copy is not a clean copy of the live game.** `maptest2.rbxl` was saved at 10:25 with the other session's mid-map work in
it (Map.MidPark 1,438 parts, Roads.SouthLink), so city2.rbxl starts at **35,916 parts / 72,941 instances** in Workspace
(live: 34,741 / 71,323). Its soccer field is the state of that save, not the later v2.

## Direction added by the user during stage 1 (2026-11-14)
"for city 2 like in gta add more depth interms of roads not all being flat going up and down/ up mountains/down etc. make
sure to keep lights and cars that follow traffic laws"
So the city is NOT flat as drawn below: its streets climb and dip (my reading: a hill up to the Spire, a mountain with a road
up it, crests and dips), with street lamps, signals and AI traffic that obeys them on its streets. The height plan has to
be designed before stage 2 (the terrain builder takes a height function: `layout.lua` W.height). Stage 1 as built differs
from this plan in places (centre z 576, the tunnel's size, six lanes + shoulders): NOTES.md has the real numbers.

## The user's request (word for word)
"add a new city as well -> reference night city map for road for the "highway" connecting the two cities, and then kind of
reference our current city /layout and Big USA city (1) for the city 2. make it unique , make it have unique quests, tasks, and
layout. hot air balloons, futuristic, etc"

## Measured (this copy, 2026-11-14)
- East edge today: coast highway east side x 3300 (z 190..1850), East Viaduct ends at CO_HS (3300, 300), visible wall x 3380,
  bounds x 3600, terrain ends x ~4100. Three mountains behind the wall: (3850, -800) r 280 h 220, (3850, 450) r 260 h 200,
  (3850, 1550) r 240 h 180; flat gaps between them at z -520..190 and z 710..1310. Sea only south of z ~2300.
- Building kit: the kit towers cost 108-456 parts each (A 225, B 216, M 108, K 280, I 456); the `building_` pack models cost
  26-29 parts for 116 x 61-82 x 82-88 (11 in Downtown, 6 in Uptown; protos in ServerStorage.MapProps.Buildings).
  Downtown.Buildings = 57 models = 8,898 parts. Lib `L.building` makes a one-body glass or concrete tower with fins.
- Materials to reuse (MaterialService): DP Road Wet, DP Asphalt, DP Barrier, DP Tunnel, DP Wall, DP Curb, DP Line, DP Brick,
  Degraded Concrete, Fine Particles Concrete, Roof, Worn Shiny Metal, RE_Chrome, RE_Carbon.
- Streaming: on, min 64, target 1024, StreamOutBehavior Default.
- Night City (refs/NOTES_raw.md): highways 80-112 wall to wall, split by medians, lamps every 56 both sides, tunnels 41-75 wide
  with a light every 48, slopes median 2 % / p90 8.4 %, decks 36-55 over what is below, streets 366 apart.
- Big USA: streets 50 and 72-80 wide, 450-500 x 600-700 between centres, building footprints ~138 (p90 277), heights to 237.

## Where
East of the map, behind the middle east mountain. City centre (5500, 300); 5,500 studs by road from Downtown's centre
(29 s at 190 studs/s, 46 s at 120); 3,250 from the Ring's east side to the city's West Gate, of which 1,750 is the East
Viaduct that already exists and 1,500 is new.
New land: terrain x 4100..6500 (a land bridge 720 x 900 and a round shore of radius ~780); the map's own sea carried round
the north, east and south sides as the edge. World bounds x 3600 -> 6700 (z unchanged). Clear of the other session
(x -1830..1620, z 1150..1950) and of the film stage (12000, -12000).

## The highway (1,500 new, 96 wide wall to wall, 8 lanes with a median line, lamps every 56 both sides, S-curves R 600+)
Something every 300-350 studs:
- A  x 3300: the East Viaduct's T becomes a crossing; the east wall opens there.
- x 3340..3620: the foothill: a kicker over the road onto the mountain's flank, a billboard arch.
- B  x 3620..4080: Summit Tunnel, 460 long, 72 wide, 28 high, curled walls the car can ride, a light every 48. Over the top:
  the mountain's summit with the first balloon and a launch ramp toward the city.
- C  x 4150..4650 north side: the balloon field (tethered balloons with landing decks, the pilot).
- D  x 4250..4600 south side: the charge plaza (a canopy with chargers; a person; a jump line beside the road).
- E  x 4800: West Gate: the highway climbs onto the Halo (28 up) and drops two ramps to the West boulevard.

## City 2 (working name AERO CITY), round, 1,400 across
- Layout: the Spire in the middle (r 180 plaza), six boulevards (52 wide) every 60 degrees, the Halo = a raised ring
  expressway at r 430 (66 wide, deck 28 up, streets and plazas drivable under it, four ramps), Shore Drive at r 700 (36 wide).
  Blocks ~320 x 220 inside the Halo, ~590 x 230 outside (Big USA's block size).
- Core: the Spire (420 tall, a helix ramp round it to a sky deck) + six glass towers 200-330 with drivable sky bridges.
- 1 Balloon Port (the dock tower, launch pads, the ferry). 2 Neon Market (low dense blocks, 24-wide alleys, a roof run).
  3 Helix Labs (a banked test oval, a boost tube). 4 Sky Docks (landing pads on stilts over the water, containers).
  5 Garden Terraces (stepped towers joined by ramps = a roof road). 6 Gateway (twin gate towers, screens).
- Cost: ~70 buildings of 1-30 parts with footprints 100-180 and heights 60-330 (pack models scaled x1.6-2.4 + one-body
  glass towers with neon trim), no kit towers. ~3,900 parts per 1,000 x 1,000 against Downtown's 7,400.

## Balloons (14)
Five in a trail from the summit to the Balloon Port (decks 40 across, 90 -> 220 up), five over the Port (one 320 up with a
big deck), four over the districts carrying hoops. Landing decks = checkpoint pads and token places; hoops = ring courses.
A moving ferry balloon (ride it Port -> Spire deck -> Docks) = new code, last stage, optional.

## Quests (data only unless marked)
1. FIRST CONTACT (talk): drive the highway, meet the pilot at the Balloon Port.
2. BALLOON HOP (tokens): the five trail decks, summit to Port.
3. THREAD THE NEEDLE (rings, 60 s): up the Spire's helix to the sky deck.
4. FULL CHARGE (deliver, 100 s): a battery from the charge plaza through the tunnel to Kenji in Downtown.
5. HALO LAP (rings, 45 s): one lap of the raised ring.
6. BORDER RUN (escape, 2:00): a chase that starts in City 2; lose them.
7. POP FESTIVAL (NEW CODE: a poppable balloon kind + a count): pop 40 over the Neon Market's roofs in 75 s.
8. SKY FERRY (NEW CODE: the moving balloon): ride it to the Spire deck without falling off.
Tasks: two new QUESTS counters, "Pop balloons" and "Land on balloons" (small code).

## Size
About +7,300 parts / +14,000 instances (+20 %): highway, tunnel and stops ~1,300 parts, the city ~6,000. Lights <= 150, no
shadows. New road ~12,000 studs (highway 1,770, Halo 2,700, spokes 3,100, Shore Drive 4,400) = about +93 traffic cars
(MaxCars 700, ~500 today). Phones: streamed as the rest; the Spire and the eight tallest towers Persistent (~200 parts) so
the skyline shows from the tunnel's mouth; StreamOutBehavior Opportunistic proposed in the copy.

## Also needed for the bigger world (copy only)
WorldBounds / Map.Bounds, the east wall's opening, terrain + sea in tiles, RoadNetwork block (traffic, police, GPS),
MapData's minimap ground and bounds, MinimapPOI districts, road names, signals.

## Stages (each ends with code checks, stills, counts, a save reminder)
1 highway + tunnel + stops -> 2 City 2 streets -> 3 buildings and landmarks -> 4 balloons -> 5 quests.
