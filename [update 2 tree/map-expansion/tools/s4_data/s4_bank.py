# s4_bank.py  (contract S4, phase 1, 2026-11-24): THE HALO CITY BANK'S COURSE, "THE DOUBLE HELIX", as a row of
# Shared/BankHeist.Places in the standing banks' own form (Lasers on the shared hall: no new rule anywhere), written into a
# SCRATCH copy of src/Shared/BankHeist.lua (tools/s4_data/BankHeist_s4.lua; src is never touched) and held to every rule a
# new bank was held to by s4_bank_check.luau (v10's bank checks + heist_check's own walker, loaded from its file).
#   python -I -B s4_bank.py          writes the scratch copy, runs the check, prints, writes s4_bank.json
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
SRC = os.path.join(ROOT, "src", "Shared", "BankHeist.lua")
WALKER = os.path.join(ROOT, "backups", "2026-11-20-garage-bank", "tools", "walker_offline.luau")
LUNE = r"C:\Users\physt\Desktop\Roblox Games\+1 Jump Verity\world2-work\tools\lune.exe"
OUT = os.path.join(HERE, "BankHeist_s4.lua")

# THE DOUBLE HELIX: the district's idea in the hall. Its two boulevards wind round each other and trade places at four
# bridges, one over, one under; here every crossing of the first two lanes is a PAIR that trades places the same way.
# Lane 3, the last stretch to the vault, is four single lasers (a pair there would leave no room to stand between).
LASERS = [
    # lane 1, walked north. 1 and 2: THE STRANDS: two bars at one place half a turn apart, one rising while the other
    # sinks (3 .. 11, 7 s a turn); they cross over your head at 7: walk under in the moment they pass each other.
    {"kind": "rise", "lane": 1, "d": 41.0, "y0": 3, "y1": 11, "period": 7.0, "phase": 0.0, "name": "THE STRANDS"},
    {"kind": "rise", "lane": 1, "d": 42.0, "y0": 3, "y1": 11, "period": 7.0, "phase": 0.5, "name": "THE STRANDS"},
    # 3 and 4: THE OVERPASS: two low bars sliding over one stretch toward each other and apart, one a little over the
    # other (1.0 and 1.9; 8 studs, 3.2 s a turn): hop both in the moment one passes over the other.
    {"kind": "sweep", "lane": 1, "d0": 46.0, "d1": 54.0, "y": 1.0, "period": 3.2, "phase": 0.0, "name": "THE OVERPASS"},
    {"kind": "sweep", "lane": 1, "d0": 46.0, "d1": 54.0, "y": 1.9, "period": 3.2, "phase": 0.5, "name": "THE OVERPASS"},
    # lane 2, walked south. 5 and 6: THE SPINDLE: an upright beam crossing the lane and a lifting bar at one place, a
    # quarter turn apart: go when the bar is up and the beam has left the middle.
    {"kind": "post", "lane": 2, "d": 52.0, "period": 5.0, "phase": 0.0, "name": "THE SPINDLE"},
    {"kind": "rise", "lane": 2, "d": 52.0, "y0": 3, "y1": 11, "period": 5.0, "phase": 0.25, "name": "THE SPINDLE"},
    # 7: THE RUNG: a gate (three bars) dark 1.4 s in every 3.0.
    {"kind": "blink", "lane": 2, "d": 45.0, "ys": [1.2, 3.4, 5.6], "on": 1.6, "off": 1.4, "phase": 0.0, "name": "THE RUNG"},
    # lane 3, walked north: THE LAST STRETCH. 8: THE ORBIT (a slow upright beam, 5.5 studs/s); 9: THE RING (a gate);
    # 10: THE LIFT (a bar from the floor's ankle to over a head); 11: THE SCANNER (a low bar sliding 3 studs, 5.0 from the
    # vault's wall at its nearest).
    {"kind": "post", "lane": 3, "d": 42.5, "period": 4.0, "phase": 0.0, "name": "THE ORBIT"},
    {"kind": "blink", "lane": 3, "d": 46.5, "ys": [1.2, 3.4, 5.6], "on": 1.4, "off": 1.6, "phase": 0.3, "name": "THE RING"},
    {"kind": "rise", "lane": 3, "d": 50.5, "y0": 1, "y1": 11, "period": 4.5, "phase": 0.0, "name": "THE LIFT"},
    {"kind": "sweep", "lane": 3, "d0": 54.0, "d1": 57.0, "y": 1.2, "period": 3.0, "phase": 0.5, "name": "THE SCANNER"},
]


def lua_num(x):
    s = ("%.4f" % x).rstrip("0").rstrip(".")
    return s if s not in ("", "-0") else "0"


def laser_text(l):
    k = l["kind"]
    parts = ['kind = "%s"' % k, "lane = %d" % l["lane"]]
    if k in ("bar", "rise", "blink", "post"):
        parts.append("d = %s" % lua_num(l["d"]))
    if k == "sweep":
        parts += ["d0 = %s" % lua_num(l["d0"]), "d1 = %s" % lua_num(l["d1"])]
    if k in ("bar", "sweep"):
        parts.append("y = %s" % lua_num(l["y"]))
    if k == "rise":
        parts += ["y0 = %s" % lua_num(l["y0"]), "y1 = %s" % lua_num(l["y1"])]
    if k == "blink":
        parts += ["ys = { %s }" % ", ".join(lua_num(y) for y in l["ys"]), "on = %s" % lua_num(l["on"]), "off = %s" % lua_num(l["off"])]
    if "period" in l:
        parts.append("period = %s" % lua_num(l["period"]))
    parts.append("phase = %s" % lua_num(l.get("phase", 0)))
    return "{ " + ", ".join(parts) + " }"


def row_text(lasers):
    lines = [
        "\t-- S4 (2026-11-24, contract S4 phase 1: THE DESIGN ONLY; this row stands in a scratch copy, never in src): HALO CITY",
        "\t-- BANK on the Double Helix's bank lot, front SOUTH onto Aero East (frame (12192, 2.3, -4584), +u = east).",
        "\t{",
        '\t\tid = "halo",',
        '\t\tkind = "bank",',
        '\t\tname = "HALO CITY BANK",',
        '\t\tpath = { "Map", "Banks", "halo", "Bank", "Heist", "Origin" },',
        "\t\tclerk = true,",
        '\t\tclerkLook = "helix",',
        '\t\titem = { kind = "core" },',
        "\t\tmark = Vector3.new(12192.0, 2.3, -4594.0),",
        "\t\tLasers = {",
    ]
    for l in lasers:
        lines.append("\t\t\t-- %s" % l["name"])
        lines.append("\t\t\t" + laser_text(l) + ",")
    lines += ["\t\t},", "\t},", ""]
    return "\n".join(lines)


def write(lasers=LASERS):
    src = open(SRC, encoding="utf-8").read().replace("\r", "")
    key = "\t-- v10: THE STORES OF EVERY CITY"
    at = src.find(key)
    assert at > 0, "the stores' comment in BankHeist.lua moved"
    text = src[:at] + row_text(lasers) + src[at:]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    return OUT


def check(lasers=LASERS, quiet=False):
    write(lasers)
    js = os.path.join(HERE, "s4_bank.json")
    p = subprocess.run([LUNE, "run", os.path.join(HERE, "s4_bank_check.luau"), OUT, WALKER, js], capture_output=True, text=True)
    if not quiet:
        print(p.stdout)
        if p.stderr.strip():
            print(p.stderr)
    with open(js) as f:
        res = json.load(f)
    res["lasers_in"] = lasers
    with open(js, "w") as f:
        json.dump(res, f)
    return res


if __name__ == "__main__":
    check()
