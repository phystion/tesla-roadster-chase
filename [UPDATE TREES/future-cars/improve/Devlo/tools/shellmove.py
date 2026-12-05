"""A trial set (numpy only): today's Devlo with its two seat shells moved (and the shells' front edge dropped), for sections and
checks before the real build.   python shellmove.py OUT_DIR dy dz [lip_drop] [x_in]
"""
import os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import meshedit as M
from shells import shell_faces, UP


def moved_shell(V, dy, dz, lip_drop=0.0, lip_z=(-2.2, -2.6), x_in=0.0, side=-1):
    """the shell's points moved down dy and along z by dz; points ahead of lip_z[0] dropped a further lip_drop (full at lip_z[1])"""
    P = V.copy()
    t = np.clip((P[:, 2] - lip_z[0]) / (lip_z[1] - lip_z[0]), 0, 1)
    P[:, 1] -= dy + lip_drop * t * t * (3 - 2 * t)
    P[:, 2] += dz
    P[:, 0] -= side * x_in
    return P


if __name__ == "__main__":
    out, dy, dz = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
    lip = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
    xin = float(sys.argv[5]) if len(sys.argv) > 5 else 0.0
    os.makedirs(out, exist_ok=True)
    trim = M.Mesh.read(os.path.join(UP, "Trim.obj"), "Trim")
    sh = shell_faces(trim)
    keep = np.ones(len(trim.F), bool)
    new = trim.copy()
    for side, idx in sh.items():
        keep[idx] = False
    base = M.Mesh(trim.V, trim.N, trim.C, trim.F[keep])
    for side, idx in sh.items():
        F = trim.F[idx]
        used = np.unique(F)
        remap = {v: i for i, v in enumerate(used)}
        V = moved_shell(trim.V[used], dy, dz, lip, side=(-1 if side == "left" else 1), x_in=xin)
        base.add(V, trim.N[used], np.vectorize(remap.get)(F), (0.106, 0.106, 0.106))
    base.compact().write(os.path.join(out, "Trim.obj"), "Devlo Trim trial (seat shells moved)")
    for r in ("Paint", "Accent", "HeadLamp", "TailLamp", "Glass", "Rim", "Tyre"):
        shutil.copyfile(os.path.join(UP, r + ".obj"), os.path.join(out, r + ".obj"))
    print("wrote", out)
