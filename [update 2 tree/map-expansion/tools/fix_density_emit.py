r"""A small parametric fix (the planning session's, 2026-11-21): City 2's road-data writer emits a chain's `density`
(contract G's option: the share of today's AI traffic the road asks for) when the layout sets one. No chain of City 2
or of the south layout sets it, so their blocks come out byte for byte as before.
python -I fix_density_emit.py   (the file before: ..\pre\before_density_emit\60_world.lua)"""
import io
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "..", "..", "city2", "60_world.lua")
PRE = os.path.join(HERE, "..", "pre", "before_density_emit")
os.makedirs(PRE, exist_ok=True)
if not os.path.exists(os.path.join(PRE, "60_world.lua")):
    shutil.copy2(PATH, os.path.join(PRE, "60_world.lua"))
s = io.open(PATH, encoding="utf-8", newline="").read()
OLD_HW = """		return if ch.traffic == false or noTraffic then '{ kind = "highway", traffic = false }' else '{ kind = "highway" }'
"""
NEW_HW = """		-- (2026-11-21, the map expansion's trunks: a chain's `density` = its share of today's AI traffic, Shared/Traffic;
		-- written only when the layout sets one)
		if ch.traffic == false or noTraffic then return '{ kind = "highway", traffic = false }' end
		return if ch.density then ('{ kind = "highway", density = %s }'):format(tostring(ch.density)) else '{ kind = "highway" }'
"""
OLD_RD = """	return ('{ kind = "road", lanes = %d, width = %d, speed = %d%s%s%s }'):format(ch.lanes, ch.width, ch.speed, if ch.traffic == false or noTraffic then ", traffic = false" else "",
		if ch.sidewalk then (", sidewalk = %d"):format(ch.sidewalk) else "", if ch.district then (', district = "%s"'):format(ch.district) else "")
"""
NEW_RD = """	return ('{ kind = "road", lanes = %d, width = %d, speed = %d%s%s%s%s }'):format(ch.lanes, ch.width, ch.speed, if ch.traffic == false or noTraffic then ", traffic = false" else "",
		if ch.sidewalk then (", sidewalk = %d"):format(ch.sidewalk) else "", if ch.district then (', district = "%s"'):format(ch.district) else "",
		if ch.density then (", density = %s"):format(tostring(ch.density)) else "")
"""
if NEW_HW not in s:
    assert s.count(OLD_HW) == 1 and s.count(OLD_RD) == 1, (s.count(OLD_HW), s.count(OLD_RD))
    s = s.replace(OLD_HW, NEW_HW).replace(OLD_RD, NEW_RD)
    io.open(PATH, "w", encoding="utf-8", newline="").write(s)
print("ok")
