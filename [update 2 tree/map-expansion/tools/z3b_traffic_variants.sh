#!/bin/sh
# tools/z3b_traffic_variants.sh (contract Z3b): the planner's odds for Sea Fan's four traffic variants only, 30 seeds each
# (12 Lune processes in parallel), each writing tools/z3b_data/traffic_<variant>_<first seed>.txt; today's network:
# tools/z3b_traffic_all.sh's "src" lines. Run from the map-expansion folder.
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
D=tools/z3b_data
for s in 0 10 20; do
	for v in A B C D; do
		"$LUNE" run tools/z3b_traffic.luau file $s 10 $D/south_z3b_traffic_$v.lua $D/traffic_${v}_$s.txt > /dev/null 2>&1 &
	done
done
wait
echo "variant planner runs finished"
