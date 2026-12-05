#!/usr/bin/env bash
# Round 10's pictures, drawn from the exported files as Roblox draws them (tools/honest.py):
#   renders/round10/front3q.png front.png side.png top.png fp.png nose_closeup.png front3q_dusk.png
#   renders/round10/now_vs_round9_vs_round10.png   (the three fronts, front three-quarter and straight front)
#   renders/round10/extra/*.png                    (other suns and angles, the steered wheels, the parts of the sheet)
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
B="/d/Program Files/Steam/steamapps/common/Blender/blender.exe"
cd "$HERE" || exit 1
OUT="renders/round10"; X="$OUT/extra"
mkdir -p "$X"
run() { "$B" --background --python tools/honest.py -- "$@" 2>&1 | grep -E "Error|Traceback|  File |corner normals off" | grep -vE "at most 0\.0[0-9]+ degrees" ; }
run --set r10=export --out "$X" --views front3q,front,side,top,fp,nose,front3q_dusk,front3q_r,low3q,high3q,far3q,chase,arch,cowl,sideflat,frontflat
run --set r10steerL=export --out "$X" --views steer --steer 32
run --set r10steerR=export --out "$X" --views steer --steer -32
run --set r10sunR=export --out "$X" --views front3q,front --sun 0.45,0.80,-0.40
run --set now=export_round8_uploaded --set r9=export_round9_prow --out "$X" --views front3q,front,side,top,fp,nose
for v in front3q front side top fp front3q_dusk; do cp "$X/r10_$v.png" "$OUT/$v.png"; done
cp "$X/r10_nose.png" "$OUT/nose_closeup.png"
python -I tools/sheet.py "$X" "$OUT/now_vs_round9_vs_round10.png"
ls -la "$OUT"
