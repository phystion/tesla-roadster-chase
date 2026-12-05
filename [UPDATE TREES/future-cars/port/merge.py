# Three-way merge of the future-cars scripts onto the main game's src, into port\merged\ (nothing in src is written).
#   base = pre\src (main's src when the copy was made), ours = stage\src, theirs = the project's src AS IT IS NOW.
#   python -I port\merge.py            -> merge every file the cars work changed, list conflicts
# A file merged before is kept (so a hand-resolved one survives a re-run) while its three inputs are unchanged (port\merged\_inputs.json).
import hashlib, json, os, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
FC = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(FC))
PRE, STAGE, MAIN, OUT = os.path.join(FC, "pre", "src"), os.path.join(FC, "stage", "src"), os.path.join(ROOT, "src"), os.path.join(HERE, "merged")
STATE = os.path.join(OUT, "_inputs.json")


def sha(path):
    if not os.path.isfile(path):
        return None
    with open(path, "rb") as f:
        return hashlib.sha1(f.read()).hexdigest()


def main():
    state = json.load(open(STATE)) if os.path.isfile(STATE) else {}
    rows = []
    for d, _, files in os.walk(STAGE):
        for name in files:
            rel = os.path.relpath(os.path.join(d, name), STAGE).replace("\\", "/")
            pre, stage, mainf, out = (os.path.join(b, rel) for b in (PRE, STAGE, MAIN, OUT))
            hp, hs, hm = sha(pre), sha(stage), sha(mainf)
            if hs == hp:
                continue  # the cars work did not touch it
            key = [hp, hs, hm]
            if hs == hm:
                rows.append((rel, "same as main"))
                state.pop(rel, None)
                if os.path.isfile(out):
                    os.remove(out)
                continue
            if state.get(rel) == key and os.path.isfile(out) and b"<<<<<<<" not in open(out, "rb").read():
                rows.append((rel, "kept"))
                continue
            os.makedirs(os.path.dirname(out), exist_ok=True)
            if hm is None or hp is None or hm == hp:
                # new in the cars work (and absent in main), or main has not moved: ours
                if hm is not None and hp is None:
                    rows.append((rel, "CONFLICT: new on both sides"))
                    continue
                shutil.copyfile(stage, out)
                rows.append((rel, "new" if hp is None else "ours"))
            else:
                shutil.copyfile(mainf, out)
                r = subprocess.run(["git", "merge-file", "-L", "main", "-L", "base", "-L", "cars", out, pre, stage])
                rows.append((rel, "merged" if r.returncode == 0 else "CONFLICT x%d" % r.returncode))
            state[rel] = key
    os.makedirs(OUT, exist_ok=True)
    json.dump(state, open(STATE, "w"), indent=1)
    for rel, what in sorted(rows):
        print("%-14s %s" % (what, rel))
    bad = [r for r in rows if r[1].startswith("CONFLICT")]
    print("%d files, %d with conflicts" % (len(rows), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
