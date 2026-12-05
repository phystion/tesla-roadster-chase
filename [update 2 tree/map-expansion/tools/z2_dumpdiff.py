"""Compare two layout dumps (tools/z2_layout_dump.luau): every line of the old dump must stand in the new one unchanged, in the same
order, except the lines named as allowed (the Jackpot grid's own line). Prints what the new one adds, grouped."""
import sys, re
old = open(sys.argv[1]).read().splitlines()
new = open(sys.argv[2]).read().splitlines()
allowed = re.compile(sys.argv[3]) if len(sys.argv) > 3 else None
newset = {}
for i, l in enumerate(new):
    newset.setdefault(l, []).append(i)
missing, changed_allowed = [], []
pos = -1
order_ok = True
for l in old:
    if l in newset:
        idx = [i for i in newset[l] if i > pos]
        if not idx:
            order_ok = False
            idx = newset[l]
        pos = idx[0]
    else:
        if allowed and allowed.search(l):
            changed_allowed.append(l)
        else:
            missing.append(l)
oldset = set(old)
added = [l for l in new if l not in oldset]
print("old lines %d, new lines %d; old lines missing from the new dump: %d (allowed changes %d); old order kept: %s; new lines %d" % (
    len(old), len(new), len(missing), len(changed_allowed), order_ok, len(added)))
for l in missing[:20]:
    print("  MISSING:", l[:240])
for l in changed_allowed:
    print("  CHANGED (allowed):", l[:240])
kinds = {}
for l in added:
    k = l.split(" ")[0] if not l.startswith("  ") else "node"
    kinds[k] = kinds.get(k, 0) + 1
print("new lines by kind:", kinds)
for l in added:
    if l.startswith("chain ") or l.startswith("slip ") or l.startswith("bed "):
        print("  +", l[:300])
