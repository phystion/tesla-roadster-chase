#!/bin/sh
# tools/z3b_traffic_relief.sh (contract Zb / Z3b, the relief revision of 2026-11-23: contract G1's point 6): the game's own
# traffic planner over seeds 0 .. 29 on TODAY's src (RoadNetwork, Traffic: read at run time), for today's network ("src"),
# for Sea Fan as delivered flat ("flatB": tools/z3b_data/flat/south_z3b_traffic_B.lua) and for Sea Fan with its heights
# (B = layouts/south_z3b.lua, and the fallbacks C, D), 4 Lune processes a variant; each writes
# <out>/traffic_<variant>_<first seed>.txt; then `python -I tools/z3b_odds.py <out>` tabulates them. Run from map-expansion.
#   sh tools/z3b_traffic_relief.sh <out dir>
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
D=tools/z3b_data
OUT="${1:-$D/relief_traffic}"
mkdir -p "$OUT"
for run in "0 8" "8 8" "16 7" "23 7"; do
	set -- $run
	"$LUNE" run tools/z3b_traffic.luau src $1 $2 layouts/south_z3b.lua "$OUT/traffic_src_$1.txt" > /dev/null 2>&1 &
	"$LUNE" run tools/z3b_traffic.luau file $1 $2 $D/flat/south_z3b_traffic_B.lua "$OUT/traffic_flatB_$1.txt" > /dev/null 2>&1 &
	for v in B C D; do
		"$LUNE" run tools/z3b_traffic.luau file $1 $2 $D/south_z3b_traffic_$v.lua "$OUT/traffic_${v}_$1.txt" > /dev/null 2>&1 &
	done
done
wait
echo "relief planner runs finished"
