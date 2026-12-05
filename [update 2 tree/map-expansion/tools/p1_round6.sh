#!/bin/sh
# P1 ROUND 6 (contract P1b CHANGES "ROUND 6", 2026-11-24, PEDS EVERYWHERE 2026-11-24): HALO CITY gets people (its Double
# Helix district, Map.MXLand.DistrictH, has sidewalks). The other eight cities stay BYTE FOR BYTE as round 5 pushed them:
# p1_walks.py with P1_FREEZE = round 5's PedWalks keeps their header and group blocks and adds only Halo City's group;
# P1_ONLY_GROUPS = 9 lets the proof, the crossing shifts and the port's gate change only Halo City (the eight are still
# tested against the re-measured tables and their failures reported). Same tables, rules and blockers as round 5:
# stage_readback/P1_sidewalks*.lua, P1_obstacles*.lua, P1_trunks2*.lua, P1_near*.lua (re-measured 09:3xZ; the
# *_before_halo copies are not read). Run from tools/.
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
set -e
export P1_FREEZE="../fixes/stage_peds/round5/src/Shared/PedWalks.lua"
export P1_ONLY_GROUPS="9"
"$LUNE" run p1_net_dump.luau | tail -1
python -I p1_sides.py | tail -1
python -I p1_chains.py > p1_data/chains_table.txt
cp p1_data/round5/xshift.json p1_data/xshift.json
cp p1_data/round5/proof_off.json p1_data/proof_off.json
python -I p1_bands.py --keep p1_data/round5/bands.json --nopin
for i in 1 2 3 4 5 6 7 8; do
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_xshift.py
	python -I p1_walks.py > /dev/null
	"$LUNE" run p1_peds.luau segments | tail -1
	python -I p1_proof.py --write > p1_data/r6_proof_pass_$i.txt
	head -9 p1_data/r6_proof_pass_$i.txt
	if grep -q "legs failing 0 " p1_data/r6_proof_pass_$i.txt && grep -q "corners failing 0, crossings failing 0" p1_data/r6_proof_pass_$i.txt; then
		echo "proof clean after pass $i"
		break
	fi
done
"$LUNE" run p1_peds.luau build > /dev/null
python -I p1_walks.py > /dev/null
"$LUNE" run p1_peds.luau build > /dev/null
for j in 1 2 3 4; do
	python -I p1_survey_port.py | head -12
	if python -I p1_round5.py portclose; then
		python -I p1_walks.py > /dev/null
		"$LUNE" run p1_peds.luau segments | tail -1
		python -I p1_proof.py --write > p1_data/r6_proof_gate_$j.txt
		head -9 p1_data/r6_proof_gate_$j.txt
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
