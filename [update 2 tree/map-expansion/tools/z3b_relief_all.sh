#!/bin/sh
# tools/z3b_relief_all.sh (contract Zb / Z3b, the relief revision of 2026-11-23): the whole offline chain, in its order:
# the streets and their heights (z3b_gen.py), what stands (z3b_blocks.py), the ground (z3b_ground.py), the layout
# (z3b_layout.py: variant B to the given file), its dump and its ground's dump (Lune), the checks (z3b_check.py).
#   sh tools/z3b_relief_all.sh <out_dir> <layout_out.lua> <ground_old.txt>
# (run from map-expansion; Lune's path below)
set -e
OUT="$1"
LAY="$2"
GOLD="$3"
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
D=tools/z3b_data
mkdir -p "$OUT"
python -I tools/z3b_gen.py "$D/south_built_dump.json" "$OUT" > "$OUT/gen_out.txt"
tail -3 "$OUT/gen_out.txt"
python -I tools/z3b_blocks.py "$OUT" "$D/catalogue.json" "$D/south_built_dump.json" "$D/place_dump.json" > "$OUT/blocks_out.txt"
grep -v "^  B\|^  drop" "$OUT/blocks_out.txt" | tail -12
python -I tools/z3b_ground.py "$OUT" "$D/south_built_dump.json" "$GOLD" "$D/place_dump.json" > "$OUT/ground_out.txt"
grep -v "^   [0-9]* % at\|thick:" "$OUT/ground_out.txt"
python -I tools/z3b_layout.py "$OUT" "$D/south_built_dump.json" "$LAY" B
"$LUNE" run tools/z3b_layout_dump.luau "$LAY" "$OUT/z3b_dump.json" | tail -1
"$LUNE" run tools/z3b_ground_dump.luau "$LAY" "$OUT/ground_new.txt" | tail -1
python -I tools/z3b_check.py "$OUT" "$D/south_built_dump.json" "$OUT/z3b_dump.json" "$D/place_dump.json" "$GOLD" "$OUT/ground_new.txt" > "$OUT/check_out.txt" || true
grep "FAIL\|RESULT\|OUT OF\|GROUND AT\|VOID" "$OUT/check_out.txt" | head -40
