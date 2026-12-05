#!/usr/bin/env bash
# tools/z5_traffic_all.sh (contract Z5, phase 2): the planner over 30 seeds (20261020 .. 20261049) on today's network and
# DOUBLE HELIX's three traffic sets (A both boulevards, B Cyan Way only, C none), four runs at a time; then the sums
# (tools/z5_odds.py). Run from the map-expansion folder's tools: bash z5_traffic_all.sh
LUNE="/c/Users/physt/Desktop/Roblox Games/+1 Jump Verity/world2-work/tools/lune.exe"
cd "$(dirname "$0")"
mkdir -p z5_data/traffic
SEEDS=$(seq 20261020 20261049)
for NET in src A B C; do
  for S in $SEEDS; do
    if [ ! -s "z5_data/traffic/$( [ "$NET" = src ] && echo today || echo set$NET )_$S.txt" ]; then
      echo "$NET $S"
    fi
  done
done | xargs -P 20 -n 2 sh -c '"'"$LUNE"'" run z5_traffic.luau "$0" "$1" > /dev/null 2>&1'
python -I z5_odds.py
