# s4_emit.py  (contract S4b, phase 2, 2026-11-25): THE S4 EMITTER. Writes the stage's two generated files from the floors:
#   fixes/stage_halo_robbery/src/Shared/StoreShops.lua   the game's data: the nine standing shops + ROBOT WORKS + BALLOON OUTFITTER
#   fixes/stage_halo_robbery/build/store_floors.lua      the builder's data: the same eleven floors + props, lamps, the rows
# HOW: it runs S1's OWN emitter (tools/s1_data/s1_emit.py: emit_shops, emit_floors, untouched, imported) on s1_floors.FLOORS
# with the two Halo floors of gen/s4_floors.py added, its output paths pointed at the stage; then adds what S1's emitter has
# no words for, each at an anchor it asserts is there exactly once (every added line carries the mark HALO ROBBERY
# 2026-11-25 or is one of the two new floors' own generated lines):
#   StoreShops.lua   the header's paragraph; the three new Kinds rows (robot, gadget, balloon) after `compass`; each Halo
#                    shop's client lamps (`lamps = { ... }`) after its `route`
#   store_floors.lua each Halo row's `haloLot = true, clientLamps = true`
# THEN IT PROVES THE NINE: S1's emitter run on the nine alone gives today's src/Shared/StoreShops.lua and stage_stores3's
# store_floors.lua byte for byte (as it did on 2026-11-25 before this job), and the eleven-floor files differ from those
# only by INSERTED lines (difflib opcodes: no line of today's file changed or gone, the rest in the same order).
# S1's s1_fingerprint.json and the stage_stores2 / stage_stores3 files are never written.
#   python -I -B gen/s4_emit.py
import difflib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
STAGE = os.path.normpath(os.path.join(HERE, ".."))
MX = os.path.normpath(os.path.join(STAGE, "..", ".."))
ROOT = os.path.normpath(os.path.join(MX, "..", ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(MX, "tools", "s1_data"))
import s1_emit as E  # noqa: E402  (S1's emitter; imports s1_floors as F)
import s1_floors as F  # noqa: E402

MARK = "HALO ROBBERY 2026-11-25"
OUT_SHOPS = os.path.join(STAGE, "src", "Shared", "StoreShops.lua")
OUT_FLOORS = os.path.join(STAGE, "build", "store_floors.lua")
TODAY_SHOPS = os.path.join(ROOT, "src", "Shared", "StoreShops.lua")
TODAY_FLOORS = os.path.join(MX, "fixes", "stage_stores3", "build", "store_floors.lua")
TMP = os.path.join(STAGE, "gen", "_tmp")


def read(p):
    with open(p, encoding="utf-8", newline="") as f:
        return f.read()


def run_s1(floors, tag):
    # S1's emit_shops / emit_floors on `floors` (an ordered dict of keys), into the scratch folder; returns the two texts
    keep = dict(F.FLOORS)
    F.FLOORS.clear()
    F.FLOORS.update(floors)
    os.makedirs(TMP, exist_ok=True)
    E.OUT_SHOPS = os.path.join(TMP, "StoreShops_%s.lua" % tag)
    E.OUT_FLOORS = os.path.join(TMP, "store_floors_%s.lua" % tag)
    try:
        E.emit_shops()
        E.emit_floors()
    finally:
        F.FLOORS.clear()
        F.FLOORS.update(keep)
    return read(E.OUT_SHOPS), read(E.OUT_FLOORS)


def once(lines, want, what):
    hits = [i for i, l in enumerate(lines) if l == want]
    assert len(hits) == 1, "%s: the anchor %r is there %d times" % (what, want, len(hits))
    return hits[0]


def num(x):
    return E.num(x)


def lamp_rows(fl):
    # the builder's lamps (store_floors.lua: E.lamp_angle, range E.LAMP_RANGE, brightness E.LAMP_BRIGHT, cool from the
    # second) turned up as tools/s1_brighten.lua turns every built shop's (x 2.6, at most 3.2); the height the builder hangs
    # them at: the ceiling less the shell's `lamp` 0.2 (store_floors.lua F.shell)
    import s4_floors as S4
    out = []
    y = F.RULES["ceiling"] - 0.2
    for i, (lu, ld) in enumerate(fl["lamps"]):
        bright = min(S4.BRIGHTEN_MAX, E.LAMP_BRIGHT[i] * S4.BRIGHTEN)
        out.append("{ u = %s, y = %s, d = %s, angle = %d, range = %d, bright = %s%s }" % (
            num(lu), num(y), num(ld), E.lamp_angle(fl, lu, ld), E.LAMP_RANGE, num(bright), "" if i == 0 else ", cool = true"))
    return out


def main():
    nine = {k: F.FLOORS[k] for k in list(F.FLOORS.keys())}
    import s4_floors as S4  # noqa: E402  (adds the two floors to F.FLOORS and the props to F.PROPS)
    assert list(nine.keys()) == S4.STANDING, "the nine floors are not S1's nine"
    eleven = {k: F.FLOORS[k] for k in list(F.FLOORS.keys())}
    assert list(eleven.keys()) == S4.STANDING + S4.OURS
    # S1's emitter must know the new labels and the new rows' sites
    for label, kind in S4.KIND.items():
        assert label not in E.KIND or E.KIND[label] == kind
        E.KIND[label] = kind
    for sid, site in S4.SITES.items():
        assert sid not in E.SITES
        E.SITES[sid] = {k: v for k, v in site.items() if k in ("city", "at", "front", "ground", "foot")}
    # the props' rows S1's emit_floors writes from F.PROPS: the nine's run must not see the new props (their file is today's)
    new_props = {k: F.PROPS.pop(k) for k in list(S4.NEW_PROPS.keys())}
    new_client = [k for k in S4.NEW_CLIENT]
    for k in new_client:
        F.CLIENT_PROPS.remove(k)
    shops9, floors9 = run_s1(nine, "nine")
    F.PROPS.update(new_props)
    F.CLIENT_PROPS.extend(new_client)
    shops11, floors11 = run_s1(eleven, "eleven")

    # 1. the nine alone = today's files, byte for byte (S1's emitter is the one that made them)
    today_shops, today_floors = read(TODAY_SHOPS), read(TODAY_FLOORS)
    assert shops9 == today_shops, "S1's emitter on the nine does not give today's src/Shared/StoreShops.lua"
    assert floors9 == today_floors, "S1's emitter on the nine does not give stage_stores3's store_floors.lua"

    # 2. StoreShops.lua: the S4 lines at their anchors
    L = shops11.split("\n")
    head = once(L, "]]", "StoreShops header")
    L[head:head] = [
        "",
        "\t%s (contract S4b; the user saw reports/S4_plan.png: \"Yes, build it\"): HALO CITY'S TWO SHOPS, ROBOT WORKS" % MARK,
        "\t(`robots`, THE CLEAN ROOM) and BALLOON OUTFITTER (`balloons`, THE BASKET FIELD), written by the stage's",
        "\tgen/s4_emit.py, which runs this file's generator (s1_emit.py, untouched) on the eleven floors and adds three things it",
        "\thas no words for: the Kinds `robot`, `gadget`, `balloon`; and each Halo shop's `lamps` = its room lamps, MADE BY EACH",
        "\tCLIENT near it (Controllers/StoreShelfController: the phone light cap round Halo City), their numbers the builder's",
        "\tlamps turned up as tools/s1_brighten.lua turns every built shop's. A shop without `lamps` (the nine) lays its own.",
    ]
    at = once(L, '\tcompass = { draw = "compass" },', "Kinds")
    rows = ["\t-- %s: Halo City's things (4 toy robots at most in ROBOT WORKS: 7,956 triangles a copy; the rest the phone drawing)" % MARK]
    for k, v in S4.KINDS:
        rows.append("\t%s = %s," % (k, v))
    L[at + 1:at + 1] = rows
    for key in S4.OURS:
        start = once(L, "\t%s = {" % key, "the shop " + key)
        r0 = next(i for i in range(start, len(L)) if L[i] == "\t\troute = {")
        r1 = next(i for i in range(r0, len(L)) if L[i] == "\t\t},")
        lam = ["\t\t-- %s: its room lamps, made by each client near it (it lays no Light): u, y over the floor, d, the cone's whole angle, range, brightness" % MARK,
               "\t\tlamps = {"]
        lam += ["\t\t\t%s," % r for r in lamp_rows(F.FLOORS[key])]
        lam.append("\t\t},")
        L[r1 + 1:r1 + 1] = lam
    shops_out = "\n".join(L)

    # 3. store_floors.lua: the Halo rows' two flags
    FLn = floors11.split("\n")
    for sid in S4.SITES:
        hits = [i for i, l in enumerate(FLn) if l.startswith('\t{ id = "%s",' % sid)]
        assert len(hits) == 1 and FLn[hits[0]].endswith(" },"), sid
        FLn[hits[0]] = FLn[hits[0]][:-3] + ", haloLot = true, clientLamps = true }, -- %s" % MARK
    floors_out = "\n".join(FLn)

    # 4. the nine's lines are all there, unchanged and in order: only inserts against today's files
    # (ONE line may change, in store_floors.lua only: `F.clientProps`, the builder's mode "assets" list, gains the two new
    # templates at its end; the nine's three keep their places)
    def allowed(op, old_l, new_l):
        if op[0] != "replace" or op[2] - op[1] != 1 or op[4] - op[3] != 1:
            return False
        a, b = old_l[op[1]], new_l[op[3]]
        return a.startswith("F.clientProps = { ") and b.startswith(a.split(" }")[0]) and b.endswith(a[a.index(" }"):])
    for name, old, new in (("StoreShops.lua", today_shops, shops_out), ("store_floors.lua", today_floors, floors_out)):
        ol, nl = old.split("\n"), new.split("\n")
        ops = difflib.SequenceMatcher(None, ol, nl, autojunk=False).get_opcodes()
        bad = [o for o in ops if o[0] not in ("equal", "insert") and not allowed(o, ol, nl)]
        for o in ops:
            if allowed(o, ol, nl):
                print("%s: the one line allowed to change: %s" % (name, nl[o[3]]))
        assert not bad, "%s: today's lines changed or gone: %s" % (name, bad[:3])
        ins = sum(o[4] - o[3] for o in ops if o[0] == "insert")
        print("%s: today's %d lines all kept in order; %d lines inserted" % (name, len(old.split("\n")), ins))

    os.makedirs(os.path.dirname(OUT_SHOPS), exist_ok=True)
    with open(OUT_SHOPS, "w", encoding="utf-8", newline="\n") as f:
        f.write(shops_out)
    with open(OUT_FLOORS, "w", encoding="utf-8", newline="\n") as f:
        f.write(floors_out)
    print("written %s (%d lines)" % (OUT_SHOPS, len(L)))
    print("written %s (%d lines)" % (OUT_FLOORS, len(FLn)))
    print("S1's emitter on the nine alone = today's src/Shared/StoreShops.lua and stage_stores3's store_floors.lua, byte for byte")


if __name__ == "__main__":
    main()
