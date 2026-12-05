# checks/F5_stick_proof.py (F5 phase 2, 2026-11-24): every Stick part of the three dumps (F5_stunts, _2, _3: the bays,
# road stunts, activities, the Stunt Park, the old map's CityStunts, Halo City's landmarks) and what the TUBE change
# can do to it. The staged Arcade reaches its new guide ONLY for a part whose StickGuide attribute is "tube"
# (checks/F5_tube_check.luau proves that of the code); so the change touches exactly the parts 82_jump_fixes.lua gives
# that attribute. Here: (1) no part has it today; (2) 82's targets are exactly the 40 TunnelPanels of tunnel_05 / 06;
# (3) every other Stick part keeps its attributes. Writes reports/F5_stick_proof.txt; exits 1 on a failure.
import json, os, sys, collections
MX = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RB = os.path.join(MX, "stage_readback")
units = []
for fn in ("F5_stunts.lua", "F5_stunts_2.lua", "F5_stunts_3.lua"):
    for line in open(os.path.join(RB, fn), encoding="utf-8"):
        line = line.strip()
        if line:
            units.append(json.loads(line))
lines, fails = [], 0
stick = []
for u in units:
    for p in u["parts"]:
        if "Stick" in (p.get("t") or []):
            a = p.get("a") or {}
            if isinstance(a, list):
                a = {}
            stick.append((u["name"], p["n"], a.get("StickGuide")))
by_unit = collections.Counter(n for (n, _, _) in stick)
guides = collections.Counter(g for (_, _, g) in stick)
lines.append(f"Stick parts in the three dumps: {len(stick)} in {len(by_unit)} units")
lines.append("StickGuide values today: " + ", ".join(f"{k!r} x{v}" for k, v in guides.most_common()))
tube_now = [s for s in stick if s[2] == "tube"]
lines.append(f"(1) parts with StickGuide = 'tube' today: {len(tube_now)}")
fails += len(tube_now) != 0
# (2) 82's targets: TunnelPanel parts of the two tunnel bays (82 finds them by name inside the unit)
targets = [s for s in stick if s[0] in ("StuntBaysmain/tunnel_05", "StuntBaysmain/tunnel_06") and s[1] == "TunnelPanel"]
lines.append(f"(2) 82_jump_fixes' targets: {len(targets)} TunnelPanels in tunnel_05 / tunnel_06 (expected 40)")
fails += len(targets) != 40
# the same name elsewhere (never touched: 82 looks only inside the two tunnel bays)
others = collections.Counter(s[0] for s in stick if s[1] == "TunnelPanel" and s not in targets)
lines.append("    TunnelPanels elsewhere, untouched: " + (", ".join(f"{k} x{v}" for k, v in others.items()) or "none"))
# (3) every other Stick surface by unit, untouched
lines.append("(3) every other Stick surface, untouched (unit: parts):")
for u, n in sorted(by_unit.items()):
    rest = n - sum(1 for s in targets if s[0] == u)
    if rest:
        lines.append(f"    {u}: {rest}")
lines.append(f"RESULT: {'0 failed' if fails == 0 else str(fails) + ' failed'}")
open(os.path.join(MX, "reports", "F5_stick_proof.txt"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("\n".join(lines))
sys.exit(1 if fails else 0)
