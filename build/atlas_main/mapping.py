"""Main-colour (original) atlas per CarPack car: Studio cache files, identified 2026-10-20 by
fetch order (each car's Main texture shown full-size on a zoomed Decal, in sorted name order;
exactly one 1024 BC1 file was touched per car) and cross-checked by colour matching.
Writes <name>_raw.png next to this file. Run: python -I mapping.py
"""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "tools"))
from ktx2_decode import decode, parse  # noqa: E402

CACHE = os.path.join(os.environ["LOCALAPPDATA"], "Roblox", "rbx-storage")
FILES = {
    "917": "bda01dc2435d284b2dcf64b060671da7",
    "ARMG GT-L": "433a8cec20d21f37036c29258b4ed06e",
    "BKM M4": "c0cfe213900ceb10f8bde88e7326f795",
    "Bettle": "929ff2758d330c16e115ccae5348a4c9",
    "Boaty": "d4760f8e3c7e6b9036a4c64e26e2eed6",
    "Cully": "5ed71c72b2fcdd0e920a45109b8d4770",
    "GT-S": "210f2aa339ae15480f1ec001104a4bfa",
    "Gatti Chiroko": "af4dd8e7efbcb56f192a4aa0eab37323",
    "Gatti Vekron": "ab7b564d7e781383ab46f435fd06f0ee",
    "Horse GT": "c1155dde48474dde4cf7395dda2e1449",
    "Huraya": "268b8ad6a622687f832b0bda64d82e11",
    "KIVIK": "cb1486fd52677920a22040686fb3dc3b",
    "Kamar": "c4da5a6b59e393b3ebe742681f60f060",
    "Kooper": "ff6a60cc44b78aef72097c7deb5192a7",
    "Korolla": "ff777d6bf50d8702a5a27454b5479391",
    "Laventador": "5bd9850305952cce7a1401c964afe8ea",
    "Mc740S": "645123db5e0041f5363d4bd4f6be6fa6",
    "Off-Roader": "77b4faa8f54045d33f5ca41b722e6bf2",
    "R-3": "3d0fef22e609b6159668a702b63e34bb",
    "Rarri 444": "fa5710e41b6d7b10d608fe8e19a1a748",
    "Rarri S100": "cc519072cac7c7f2e2b3907e23ea1787",
    "SKT R10": "36386956afc56e800f5d6462186d11a2",
    "Sterlatto": "a498e8bc8077c8edae0fff015ac9cd88",
    "Supwa": "68f3cd4f7fc924ee1ab06935e7cbf077",
    "Tesla": "1447d7be01926ecd337605be8bdf0259",
}

if __name__ == "__main__":
    for name, h in FILES.items():
        vk, levels = parse(open(os.path.join(CACHE, h[:2], h), "rb").read())
        w, hh, data = levels[0]
        Image.fromarray(decode(vk, w, hh, data)).save(os.path.join(HERE, name.replace(" ", "_") + "_raw.png"))
    print("decoded", len(FILES))
