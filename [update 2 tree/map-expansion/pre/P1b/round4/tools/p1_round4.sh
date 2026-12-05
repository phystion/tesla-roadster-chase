#!/bin/sh
# P1 ROUND 4 (contract P1b, 2026-11-24, PEDS EVERYWHERE 2026-11-24): the walking lines by TRUE trunk shapes, from round 3's
# saved data (tools/p1_data/round3/). Run from tools/. The net dump, sides and chains are round 3's (nothing re-laid).
#   1 round 3's bands kept, re-judged with the true trunks (p1_obstacles.TRUE_TRUNKS); a band moves only where that frees
#     much more (p1_bands.py --keep)
#   2 round 3's proof legs kept (less the moved sides'), no corner / crossing closures; PedWalks; every walk piece (EVERY
#     city crossing, open in this traffic plan or not); the proof with true trunks and with round 3's boxes; round 3's
#     closed corners / crossings stay closed unless only a box failed them (p1_round4.py classify)
#   3 the loop's passes 4..6 until the proof finds nothing new (the second survey's 51 rows are its point blockers)
#   4 the head counts and the build numbers
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
set -e
cp p1_data/round3/xshift.json p1_data/xshift.json
python -I p1_bands.py --keep p1_data/round3/bands.json
python -I p1_round4.py prep
python -I p1_walks.py > /dev/null
"$LUNE" run p1_peds.luau segments | tail -1
python -I p1_proof.py --pieces p1_data/pieces_true.json > p1_data/r4_class_true.txt
python -I p1_proof.py --box --pieces p1_data/pieces_box.json > p1_data/r4_class_box.txt
python -I p1_round4.py classify
for i in 1 2 3 4 5 6 7 8; do
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_xshift.py
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_proof.py --write > p1_data/r4_proof_pass_$i.txt
	head -6 p1_data/r4_proof_pass_$i.txt
	if grep -q "legs failing 0 " p1_data/r4_proof_pass_$i.txt && grep -q "corners failing 0, crossings failing 0" p1_data/r4_proof_pass_$i.txt; then
		echo "proof clean after pass $i"
		break
	fi
done
"$LUNE" run p1_peds.luau build > /dev/null
python -I p1_walks.py
"$LUNE" run p1_peds.luau build > p1_data/build_last.txt
cat p1_data/build_last.txt
python -I p1_round4.py report
