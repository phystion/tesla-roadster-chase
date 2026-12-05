"""The west's traffic cap, set by the planning session after its gate (2026-11-21: Studio's planner on the place's own
modules with the west in: 2,353 cars uncapped, 77 routes, 0 dropped, 0 forced turns). Adds W.TrafficCap to
layouts/west.lua once (the file before: pre/before_west_cap/west.lua)."""
import os
import shutil

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(HERE, "layouts", "west.lua")
PRE = os.path.join(HERE, "pre", "before_west_cap")
TAB = chr(9)
ANCHOR = 'W.TerrainRecord = "WestTerrain"\n'
OLD = TAB + "MaxCars = 2000, -- MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;"
NEW = TAB + "MaxCars = 2600, -- MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;"
ADD = (
    "-- (60_world.lua \"traffic\") the planning session's, after its gate: 2,353 cars planned with the west in\n"
    'W.TrafficCap = { from = "%s", to = "%s", was = 2000, now = 2600 }\n' % (OLD, NEW)
)
d = open(PATH, "rb").read().decode("ascii")
assert d.count(ANCHOR) == 1
if "W.TrafficCap" not in d:
    os.makedirs(PRE, exist_ok=True)
    shutil.copy2(PATH, os.path.join(PRE, "west.lua"))
    d = d.replace(ANCHOR, ANCHOR + ADD)
    open(PATH, "wb").write(d.encode("ascii"))
print("ok", d.count("W.TrafficCap"))
