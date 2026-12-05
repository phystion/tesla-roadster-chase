### push dry
DRY RUN
ReplicatedStorage.Shared.Activities: would change (40447 bytes, sum 6460)
ReplicatedStorage.Shared.ActivityRules: would change (9680 bytes, sum 51764)
ServerScriptService.Lib.Activity.Updraft: would change (3836 bytes, sum 50558)
ServerScriptService.Services.ActivityService: would change (24362 bytes, sum 28559)
StarterPlayer.StarterPlayerScripts.Controllers.ActivityController: would change (29490 bytes, sum 51056)
StarterPlayer.StarterPlayerScripts.Controllers.RaceFeatureController: would change (35859 bytes, sum 3628)
StarterPlayer.StarterPlayerScripts.Controllers.SpinController: would change (4559 bytes, sum 48721)
StarterPlayer.StarterPlayerScripts.UI.ActivityHud: would change (19737 bytes, sum 36345)
### push real
PUSHED 8 scripts
ok ReplicatedStorage.Shared.Activities: changed, 40447 bytes, sum 6460
ok ReplicatedStorage.Shared.ActivityRules: changed, 9680 bytes, sum 51764
ok ServerScriptService.Lib.Activity.Updraft: changed, 3836 bytes, sum 50558
ok ServerScriptService.Services.ActivityService: changed, 24362 bytes, sum 28559
ok StarterPlayer.StarterPlayerScripts.Controllers.ActivityController: changed, 29490 bytes, sum 51056
ok StarterPlayer.StarterPlayerScripts.Controllers.RaceFeatureController: changed, 35859 bytes, sum 3628
ok StarterPlayer.StarterPlayerScripts.Controllers.SpinController: changed, 4559 bytes, sum 48721
ok StarterPlayer.StarterPlayerScripts.UI.ActivityHud: changed, 19737 bytes, sum 36345
### 77 patch: finished true err nil
patched: 26 places (0 of the chosen not built: left alone); 0 earlier patch parts removed; 131 new parts, 25 signs; 824 standing zones looked at, 65 attributes set; 26 rings (25 StuntRing tags taken off); 5 fans, 5 turbines, 5 air effects; 0 grove trees / rocks moved out; 2 cut pieces taken out; ground lowered over new slabs 0 times
  cut: TT_SKYCLIMB: is Workspace.Map.Roads.MXSky.SkyRoadStub0.Barrier (2.0 x 4.2 x 35.0 at 1991, 1, 2322) taken out: the road's west barrier beside the lay-by
  cut: TT_SKYCLIMB: is Workspace.Map.Roads.MXSky.SkyRoadStub0.Barrier (2.0 x 4.2 x 89.2 at 1990, 2, 2384) taken out: the road's west barrier beside the lay-by
  next: tools/g2_turbines.lua (it sets the turbines' spin-up too), build/map/breakables.lua is not needed (no prop added)
### turbines
UP_DUSTDEVIL: a turbine at (-4541, 0, 609), 80 from the pit
UP_WINDFALL: a turbine at (7098, 0, -3425), 80 from the pit
UP_GULLLIFT: a turbine at (-16302, 0, -4356), 80 from the pit
UP_SNOWSPOUT: a turbine at (19291, 0, -2720), 80 from the pit
UP_WATERSPOUT: a turbine at (12804, 0, 5404), 80 from the pit
### breakables
Breakable: 16845 units (Bench 187, Cone 203, Crate 735, Fence 1833, Lamp 3215, Pole 68, Tree 10501, Umbrella 103); cleared 14074 old model tags
### 77 check
  START pads: 25
  arcs clear: 11
  arcs looked at: 11
  boards: 22
  boost rings: 26
  columns: 5
  cuts: 1
  deck parts looked at: 1776
  launch zones: 11
  lights (every place of ours): 39
  parts (every place of ours): 4437
  props: 108
  pylons looked at: 28
  quest people looked at: 0
  the most of ours within 1,024 (at LABS: 6 lights): 1333
  LABS               92 parts  2 lights
  LABS_MAGROLL      279 parts  1 lights
  LABS_ZEROG        104 parts  1 lights
  LABS_CANNON        68 parts  1 lights
  LABS_HOLO         790 parts  1 lights
  TT_MUDLARK        550 parts  3 lights
  TT_DOCKSIDE       339 parts  3 lights
  TT_FROSTBITE      631 parts  3 lights
  TT_SKYCLIMB        15 parts  0 lights
  GOLF_UPLAND       197 parts  2 lights
  BOWL_ICE           89 parts  2 lights
  PAD_ROADJUMP       48 parts  1 lights
  PAD_MESA           47 parts  1 lights
  PAD_FARMDARTS      42 parts  1 lights
  PAD_SEADARTS       45 parts  1 lights
  PAD_RINGTOSS       64 parts  1 lights
  PAD_SALTHOP        47 parts  1 lights
  PAD_FROSTDARTS     39 parts  1 lights
  PAD_RIDGEHOP       44 parts  1 lights
  PAD_DUNEHOP        44 parts  1 lights
  PAD_LAGOON         45 parts  1 lights
  UP_DUSTDEVIL      166 parts  2 lights
  UP_WINDFALL       163 parts  2 lights
  UP_GULLLIFT       163 parts  2 lights
  UP_SNOWSPOUT      163 parts  2 lights
  UP_WATERSPOUT     163 parts  2 lights
RESULT: 36 things to look at
  TT_SKYCLIMB: Pylon at (2062, 2293) overlaps the road piece Workspace.Map.Roads.MXSky.SkyRoadStub0.Deck
  TT_SKYCLIMB: Pylon at (1986, 2297) overlaps the road piece Workspace.Map.Roads.MXSky.SkyRoadStub0.Deck
  TT_SKYCLIMB: StartRing at (1979, 2326) overlaps the road piece Workspace.Map.Roads.MXSky.SkyRoadStub0.Deck
  TT_SKYCLIMB: StartPad at (1979, 2326) overlaps the road piece Workspace.Map.Roads.MXSky.SkyRoadStub0.Deck
  PAD_ROADJUMP: FarPaving at (-2988, -3415) overlaps the road piece Workspace.Map.Roads.MXRural.HeathRoad.Deck
  PAD_ROADJUMP: FarPaving at (-2922, -3380) overlaps the road piece Workspace.Map.Roads.MXRural.HeathRoad.Deck
  PAD_ROADJUMP: FarPaving at (-2958, -3346) overlaps the road piece Workspace.Map.Roads.MXRural.HeathRoad.Deck
  UP_GULLLIFT: StartRing at (-16266, -4402) overlaps the road piece Workspace.Map.Roads.MXRural.HarbourLoop.Deck
  UP_GULLLIFT: StartPad at (-16266, -4402) overlaps the road piece Workspace.Map.Roads.MXRural.HarbourLoop.Deck
  UP_SNOWSPOUT: Base at (19300, -2722) overlaps the road piece Workspace.Map.Roads.MXRural.PassRoad.Deck
  TT_MUDLARK: pylon at (-4510, -1, -1697) stands on nothing
  TT_MUDLARK: pylon at (-4503, -1, -1664) stands on nothing
  TT_MUDLARK: pylon at (-4467, -1, -1800) stands on nothing
  TT_MUDLARK: pylon at (-4438, -1, -1818) stands on nothing
  TT_MUDLARK: pylon at (-4698, -1, -1541) stands on nothing
  TT_MUDLARK: pylon at (-4725, -1, -1562) stands on nothing
  TT_MUDLARK: pylon at (-4833, -1, -1690) stands on nothing
  TT_MUDLARK: pylon at (-4814, -1, -1661) stands on nothing
  TT_DOCKSIDE: pylon at (-12250, -1, -4339) stands on nothing
  TT_DOCKSIDE: pylon at (-12250, -1, -4375) stands on nothing
  TT_DOCKSIDE: pylon at (-12355, -1, -4153) stands on nothing
  TT_DOCKSIDE: pylon at (-12391, -1, -4154) stands on nothing
  TT_DOCKSIDE: pylon at (-12254, -1, -3965) stands on nothing
  TT_DOCKSIDE: pylon at (-12254, -1, -3929) stands on nothing
  TT_DOCKSIDE: pylon at (-12162, -1, -4001) stands on nothing
  TT_DOCKSIDE: pylon at (-12126, -1, -4001) stands on nothing
  TT_FROSTBITE: pylon at (16729, -1, 3284) stands on nothing
  TT_FROSTBITE: pylon at (16733, -1, 3250) stands on nothing
  TT_FROSTBITE: pylon at (16642, -1, 3379) stands on nothing
  TT_FROSTBITE: pylon at (16637, -1, 3413) stands on nothing
  TT_FROSTBITE: pylon at (16902, -1, 3391) stands on nothing
  TT_FROSTBITE: pylon at (16927, -1, 3415) stands on nothing
  TT_FROSTBITE: pylon at (16870, -1, 3302) stands on nothing
  TT_FROSTBITE: pylon at (16875, -1, 3269) stands on nothing
  TT_SKYCLIMB: pylon at (2062, -2, 2293) stands on nothing
  TT_SKYCLIMB: pylon at (1986, -3, 2297) stands on nothing