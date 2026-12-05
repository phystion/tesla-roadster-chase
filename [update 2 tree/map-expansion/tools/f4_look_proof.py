# F4: a look into tools/f4_data/proof.json (the offline proof's plan): the lots taken out, the replacements' mix.
# python -I tools/f4_look_proof.py
import json, os, collections
HERE = os.path.dirname(os.path.abspath(__file__))
P = json.load(open(os.path.join(HERE, "f4_data", "proof.json"), encoding="utf-8"))
B = P["buildings"]
print("taken out:")
for b in B:
    if b["what"] == "out":
        print("  %-11s %-14s %-6s x%.2f  lot %.1f x %.1f  h %.0f  why %s" % (b["f"], b["n"], b["kind"], b["scale"], 2 * b["hw"], 2 * b["hd"], b["h"], b.get("why")))
mix = collections.defaultdict(collections.Counter)
for b in B:
    if b["what"] == "replaced":
        mix[b["f"]]["+".join(m["kind"] for m in b["modules"])] += 1
for f, c in mix.items():
    print(f, dict(c))
fl = collections.Counter()
for b in B:
    if b["what"] == "replaced":
        for m in b["modules"]:
            if m["kind"] == "block":
                fl[(b["f"], m["floors"])] += 1
print(sorted(fl.items()))
