#!/bin/sh
# P1 (2026-11-24, PEDS EVERYWHERE 2026-11-24): the whole data tool, in order. Run from tools/.
#   sh p1_loop.sh fresh   = start over from the measured parts (drops the proof's exclusions)
#   sh p1_loop.sh         = go on from the exclusions found so far
# 1 the network dump, 2 the parts against the roads, 3 per chain side, 3b each side's walking band clear of the kerb
# furniture (ROUND 3: stage_readback/P1_obstacles*.lua), then 4..6 repeated until the proof finds nothing new:
# 4 PedWalks from the data, 5 every walk piece of every city corner graph (the staged Peds), 6 the proof (adds exclusions);
# then 7 the head counts from the walked lengths and the final PedWalks, 8 the build numbers.
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
set -e
if [ "$1" = "fresh" ]; then
	rm -f p1_data/proof_off.json p1_data/walked.json p1_data/xshift.json
fi
"$LUNE" run p1_net_dump.luau
python -I p1_sides.py
python -I p1_chains.py > p1_data/chains_table.txt
python -I p1_bands.py
for i in 1 2 3 4 5 6; do
	python -I p1_walks.py
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_xshift.py
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_proof.py --write > p1_data/proof_pass_$i.txt
	head -6 p1_data/proof_pass_$i.txt
	if grep -q "legs failing 0 " p1_data/proof_pass_$i.txt && grep -q "corners failing 0, crossings failing 0" p1_data/proof_pass_$i.txt; then
		echo "proof clean after pass $i"
		break
	fi
done
"$LUNE" run p1_peds.luau build > /dev/null
python -I p1_walks.py
"$LUNE" run p1_peds.luau build > p1_data/build_last.txt
cat p1_data/build_last.txt
