"""The east's traffic cap, set by the planning session after its gate (2026-11-21: Studio's planner on the place's own
modules with the east in: 2,775 cars uncapped, 88 routes, 0 dropped, 0 forced turns). Adds W.TrafficCap to
layouts/east.lua once (the file before: pre/before_east_cap/east.lua)."""
import os
import shutil

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(HERE, "layouts", "east.lua")
PRE = os.path.join(HERE, "pre", "before_east_cap")
TAB = chr(9)
ANCHOR = "-- (no W.TrafficCap: the planning session sets the cap after its traffic gate)\n"
OLD = TAB + "MaxCars = 2600, -- MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;"
NEW = TAB + "MaxCars = 3000, -- MX EAST: was 2600; MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;"
ADD = (
    "-- (60_world.lua \"traffic\") the planning session's, after its gate: 2,775 cars planned with the east in\n"
    'W.TrafficCap = { from = "%s", to = "%s", was = 2600, now = 3000 }\n' % (OLD, NEW)
)
d = open(PATH, "rb").read().decode("ascii")
assert d.count(ANCHOR) == 1
if "W.TrafficCap = " not in d:
    os.makedirs(PRE, exist_ok=True)
    shutil.copy2(PATH, os.path.join(PRE, "east.lua"))
    d = d.replace(ANCHOR, ADD)
    open(PATH, "wb").write(d.encode("ascii"))
print("ok", d.count("W.TrafficCap = "))
