#!/bin/sh
# P1 ROUND 5 (contract P1b CHANGES "ROUND 5", 2026-11-24, PEDS EVERYWHERE 2026-11-24): round 3's plan again, judged by
# the planning session's new tables (stage_readback/P1_trunks2.lua: trees from the ground beside them; P1_near.lua: every
# part beside a sidewalk) and both Studio surveys' rows (P1_survey_round3.lua / _round4.lua). Run from tools/.
#   1 round 3's bands kept, re-judged; a band moves only where that frees much more (p1_bands.py --keep --nopin)
#   2 round 3's coverage / carriageway / height legs kept (less the moved sides'); every other leg, corner and crossing
#     judged again by the proof (p1_round5.py prep)
#   3 the loop's passes until the proof finds nothing new (every city crossing, open in this traffic or not)
#   4 the head counts, the build numbers, the report
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
set -e
cp p1_data/round3/xshift.json p1_data/xshift.json
python -I p1_bands.py --keep p1_data/round3/bands.json --nopin
python -I p1_round5.py prep
for i in 1 2 3 4 5 6 7 8; do
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_xshift.py
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_proof.py --write > p1_data/r5_proof_pass_$i.txt
	head -6 p1_data/r5_proof_pass_$i.txt
	if grep -q "legs failing 0 " p1_data/r5_proof_pass_$i.txt && grep -q "corners failing 0, crossings failing 0" p1_data/r5_proof_pass_$i.txt; then
		echo "proof clean after pass $i"
		break
	fi
done
"$LUNE" run p1_peds.luau build > /dev/null
python -I p1_walks.py > /dev/null
"$LUNE" run p1_peds.luau build > /dev/null
# 3b the ported survey on the people's own routes as a last gate: any bad sample closes its piece, then the proof again
for j in 1 2 3 4; do
	python -I p1_survey_port.py | head -1
	if python -I p1_round5.py portclose; then
		python -I p1_walks.py > /dev/null
		"$LUNE" run p1_peds.luau segments | tail -1
		python -I p1_proof.py --write > p1_data/r5_proof_gate_$j.txt
		head -4 p1_data/r5_proof_gate_$j.txt
		"$LUNE" run p1_peds.luau build > /dev/null
		python -I p1_walks.py > /dev/null
		"$LUNE" run p1_peds.luau build > /dev/null
	else
		break
	fi
done
python -I p1_walks.py
"$LUNE" run p1_peds.luau build > p1_data/build_last.txt
cat p1_data/build_last.txt
python -I p1_round5.py report
