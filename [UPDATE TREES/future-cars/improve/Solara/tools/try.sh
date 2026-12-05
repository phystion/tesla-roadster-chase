#!/usr/bin/env bash
# A trial round: build the car as model.py stands, write its OBJs to a scratch folder, render them honestly.
#   tools/try.sh NAME [views] [extra honest.py arguments]
# Output: $SCRATCH/NAME (OBJs), $SCRATCH/h_NAME (renders NAME_<view>.png); SCRATCH defaults to renders/trials.
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
B="/d/Program Files/Steam/steamapps/common/Blender/blender.exe"
SCRATCH="${SCRATCH:-$HERE/renders/trials}"
NAME="$1"; VIEWS="${2:-front3q,front,side,top,fp,nose}"; shift; shift || true
cd "$HERE" || exit 1
"$B" --background --python model.py -- --export-to "$SCRATCH/$NAME" ${NUMBERS:+--numbers} 2>&1 | grep -E "^\[|Error|Traceback|CHECK|assert|  File " | grep -vE "shell [0-9]+$|B: joined" | tail -25
[ "$VIEWS" = "none" ] && exit 0
"$B" --background --python tools/honest.py -- --set "$NAME=$SCRATCH/$NAME" --out "$SCRATCH/h_$NAME" --views "$VIEWS" "$@" 2>&1 | grep -E "Error|Traceback|  File " | head
echo "renders: $SCRATCH/h_$NAME"
