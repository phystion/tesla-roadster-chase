#!/bin/sh
# tools/z1c_traffic_all.sh (contract Z1c): the traffic planner's odds offline, today's network (src: the flat Bowline,
# variant B) and Bowline revised (z1c: layouts/west_z1c.lua written in by tools/z1c_network.luau), 30 seeds each (6 Lune
# processes in parallel, 10 seeds each), each writing tools/z1c_data/traffic_<variant>_<first seed>.txt; then
# `python -I tools/z1c_odds.py` tabulates them. Run from the map-expansion folder, after tools/z1c_network.luau.
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
D=tools/z1c_data
for s in 0 10 20; do
	for v in src z1c; do
		"$LUNE" run tools/z1c_traffic.luau $v $s 10 $D/traffic_${v}_$s.txt > /dev/null 2>&1 &
	done
done
wait
echo "all planner runs finished"
