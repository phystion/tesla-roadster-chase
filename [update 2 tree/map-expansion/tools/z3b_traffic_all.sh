#!/bin/sh
# tools/z3b_traffic_all.sh (contract Z3b): the planner's odds, today's network and Sea Fan's four traffic variants, 30 seeds
# each (15 Lune processes in parallel, 10 seeds each), each writing tools/z3b_data/traffic_<variant>_<first seed>.txt; then
# `python -I tools/z3b_odds.py` tabulates them. B is the delivered layout (layouts/south_z3b.lua = its file). Run from the
# map-expansion folder.
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
D=tools/z3b_data
for s in 0 10 20; do
	"$LUNE" run tools/z3b_traffic.luau src $s 10 layouts/south_z3b.lua $D/traffic_src_$s.txt > /dev/null 2>&1 &
	for v in A B C D; do
		"$LUNE" run tools/z3b_traffic.luau file $s 10 $D/south_z3b_traffic_$v.lua $D/traffic_${v}_$s.txt > /dev/null 2>&1 &
	done
done
wait
echo "all planner runs finished"
