"""Pack every cleaned original atlas for upload: up_<letter>.b64 (sorted car names, A..Y)."""
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mapping import FILES  # noqa: E402

for i, name in enumerate(sorted(FILES)):
    letter = chr(65 + i)
    src = os.path.join(HERE, name.replace(" ", "_") + "_clean.png")
    dst = os.path.join(HERE, "up_" + letter + ".b64")
    subprocess.run([sys.executable, "-I", os.path.join(HERE, "..", "tools", "pack_atlas.py"), src, dst], check=True, capture_output=True)
    print(letter, name)
