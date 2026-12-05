"""The game's seated avatar, files only (numpy): the default R15 (Players:CreateHumanoidModelFromDescription with a default
HumanoidDescription) seated on a body's own seat (BodyKits `seat`) the way the staged seat code draws it:
  - the rig: the classic R15 block parts and joints read from Roblox's own characterR15DynamicHeadV2.rbxm (tools\\rbxm_rig.py ->
    work\\rig\\characterR15DH.json), the default description's body shape applied as per-part factors: the head 0.969 x 0.983 x
    0.969 (= cyclone1's measured head box 1.159 x 1.183 x 1.161), every other part's length x S, S found so that the drawn head
    top stands 3.649 over the seat of the pants at x1 (seats1's three measured fits: the Cyclone x0.7591 under 3.60, the Devlo /
    Solo x0.745 under 3.55 / 4.05, all with the seat of the pants on MinButt = hip.y - 0.52); widths x1 (an upper bound);
  - CharacterService.fitSeat: the seat of the pants (the hip joints' height less half the thigh's depth) on MinButt, the body
    reclined `recline`, scaled so the head's box (carried through the joints, the neck turned level) tops out EXACTLY at headTop
    (never under x0.6);
  - DriverPose.pose (driver / the passenger's lap pose) and, with `elbow` and a yoke, DriverPose.armRig / armPose at the yoke
    straight (the hands on the grips, the elbows pointing that way, the shoulders sliding up to 0.4 when the grips are out of
    reach), transcribed line for line;
  - where the hips stand along z: seats1's measure put the head's centre 0.45 behind the row's hip at x0.745 (its eye = the head's
    centre + (0, 0.15, -0.35)); the hip joints are set 0.03 ahead of `hip` so this rig's head lands there too.
Every part is a box of its size (the real block meshes lie inside their boxes: an upper bound).
"""
import json
import math
import os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
RIG_JSON = os.path.join(HERE, "..", "work", "rig", "characterR15DH.json")
if not os.path.exists(RIG_JSON):
    RIG_JSON = os.path.join(HERE, "rig_characterR15DH.json")

HEAD_F = np.array((0.969, 0.983, 0.969))
WIDTH = 1.0
TOP_OVER_BUTT = 3.649          # seats1: the drawn head top over the seat of the pants, default R15 at x1
MIN_SCALE = 0.6
POSE = dict(thigh=102, knee=-24, ankle=-26, arm=82, armIn=34, elbow=12, lapArm=28, lapIn=22, lapElbow=46, handTurn=0.5,
            shoulderReach=0.4)
GRIP = np.array((0.43, -0.01, 0.0))    # DriverPose.YOKE.grip (right; left mirrored), yoke frame
HIP_Z_SHIFT = -0.03


# ------------------------------------------------------------------ CFrames as 4 x 4

def cf(p=(0, 0, 0), R=None):
    M = np.eye(4)
    M[:3, 3] = p
    if R is not None:
        M[:3, :3] = R
    return M


def rx(a):
    c, s = math.cos(a), math.sin(a)
    return np.array(((1, 0, 0), (0, c, -s), (0, s, c)), float)


def ry(a):
    c, s = math.cos(a), math.sin(a)
    return np.array(((c, 0, s), (0, 1, 0), (-s, 0, c)), float)


def rz(a):
    c, s = math.cos(a), math.sin(a)
    return np.array(((c, -s, 0), (s, c, 0), (0, 0, 1)), float)


def angles(x, y, z):
    """CFrame.Angles(x, y, z) (radians)"""
    return cf(R=rx(x) @ ry(y) @ rz(z))


def axis_angle(axis, a):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    K = np.array(((0, -axis[2], axis[1]), (axis[2], 0, -axis[0]), (-axis[1], axis[0], 0)))
    return cf(R=np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K)


def inv(M):
    R, p = M[:3, :3], M[:3, 3]
    return cf(-R.T @ p, R.T)


def pt(M, v):
    return M[:3, :3] @ np.asarray(v, float) + M[:3, 3]


def vec(M, v):
    return M[:3, :3] @ np.asarray(v, float)


def rot_only(M):
    return cf(R=M[:3, :3])


def pos(M):
    return M[:3, 3].copy()


# ------------------------------------------------------------------ the rig

class Rig:
    def __init__(self, S, k=1.0, width=WIDTH):
        d = json.load(open(RIG_JSON))
        names = {int(i): v["props"].get("Name") for i, v in d.items()}
        self.size, self.joint, self.grip = {}, {}, {}
        fac = {}
        for i, v in d.items():
            p = v["props"]
            if v["class"] in ("MeshPart", "Part") and p.get("Name") != "HumanoidRootPart":
                n = p["Name"]
                f = HEAD_F if n == "Head" else np.array((width, S, width))
                fac[n] = f
                self.size[n] = np.array(p.get("Size") or p.get("size")) * f * k
        for i, v in d.items():
            p = v["props"]
            if v["class"] == "Motor6D" and p.get("Name") != "Root":
                p0, p1 = names[p["Part0"]], names[p["Part1"]]
                C0 = cf(np.array(p["C0"]["p"]) * fac[p0] * k, np.array(p["C0"]["r"]))
                C1 = cf(np.array(p["C1"]["p"]) * fac[p1] * k, np.array(p["C1"]["r"]))
                self.joint[p["Name"]] = (p0, C0, p1, C1)
            if v["class"] == "Attachment" and p.get("Name", "").endswith("GripAttachment"):
                hand = names[v["parent"]]
                self.grip[hand] = np.array(p["CFrame"]["p"]) * fac[hand] * k
        self.k = k
        self.thigh_half = self.size["RightUpperLeg"][2] / 2
        # the hip joints' mid point in LowerTorso's frame
        self.hip_in_lt = (pos(self.joint["RightHip"][1]) + pos(self.joint["LeftHip"][1])) / 2

    def frames(self, lt, pose):
        """every part's CFrame, LowerTorso at `lt`, joints turned by `pose` (Part1 = Part0 * C0 * T * C1^-1)"""
        at = {"LowerTorso": lt}
        more = True
        while more:
            more = False
            for n, (p0, C0, p1, C1) in self.joint.items():
                if p0 in at and p1 not in at:
                    at[p1] = at[p0] @ C0 @ pose.get(n, np.eye(4)) @ inv(C1)
                    more = True
        return at


def pose_table(R, passenger=False):
    """DriverPose.pose(false, R, passenger) as 4 x 4 Transforms"""
    r = math.radians
    P = {
        "RightHip": angles(r(POSE["thigh"] - R), 0, r(-2)), "LeftHip": angles(r(POSE["thigh"] - R), 0, r(2)),
        "RightKnee": angles(r(POSE["knee"]), 0, 0), "LeftKnee": angles(r(POSE["knee"]), 0, 0),
        "RightAnkle": angles(r(POSE["ankle"]), 0, 0), "LeftAnkle": angles(r(POSE["ankle"]), 0, 0),
        "RightShoulder": angles(r(POSE["arm"] - R), 0, r(-POSE["armIn"])), "LeftShoulder": angles(r(POSE["arm"] - R), 0, r(POSE["armIn"])),
        "RightElbow": angles(r(POSE["elbow"]), 0, 0), "LeftElbow": angles(r(POSE["elbow"]), 0, 0),
        "Neck": angles(r(-R), 0, 0), "Waist": np.eye(4),
    }
    if passenger:
        P["RightShoulder"] = angles(r(POSE["lapArm"]), 0, r(-POSE["lapIn"]))
        P["LeftShoulder"] = angles(r(POSE["lapArm"]), 0, r(POSE["lapIn"]))
        P["RightElbow"] = angles(r(POSE["lapElbow"]), 0, 0)
        P["LeftElbow"] = angles(r(POSE["lapElbow"]), 0, 0)
    return P


def lt_frame(rig, hip_mid, R):
    """LowerTorso's CFrame for the hip joints' mid point at `hip_mid`, the body reclined R degrees"""
    rot = cf(R=rx(math.radians(R)))
    return cf(hip_mid) @ rot @ cf(-rig.hip_in_lt)


def head_top(rig, frames):
    H = frames["Head"]
    h = rig.size["Head"] / 2
    return max(pt(H, (sx * h[0], sy * h[1], sz * h[2]))[1] for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1))


def top_over_butt(S, R=18.0):
    rig = Rig(S)
    fr = rig.frames(lt_frame(rig, np.array((0.0, rig.thigh_half, 0.0)), R), pose_table(R))
    return head_top(rig, fr)


def calibrate_S():
    lo, hi = 0.9, 1.3
    for _ in range(60):
        mid = (lo + hi) / 2
        if top_over_butt(mid) < TOP_OVER_BUTT:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


S_CAL = calibrate_S()


# ------------------------------------------------------------------ the held yoke (DriverPose.armRig / armPose, yoke straight)

def yoke_frame(at, tilt):
    """BodyKits.yokeFrame: CFrame.new(at) * CFrame.Angles(-tilt, 0, 0)"""
    return cf(at) @ angles(-math.radians(tilt), 0, 0)


def _reach_shift(t, length, push_only):
    k = np.clip(np.linalg.norm(t) - length, 0 if push_only else -POSE["shoulderReach"], POSE["shoulderReach"])
    return t / np.linalg.norm(t) * k


def _aim(ref, p, t):
    a = vec(ref, p)
    a = a / np.linalg.norm(a)
    b = t / np.linalg.norm(t)
    ax = np.cross(a, b)
    s = np.linalg.norm(ax)
    if s < 1e-6:
        return ref
    return axis_angle(ax / s, math.atan2(s, a @ b)) @ ref


def _hinge(M, f, d, near):
    u = pos(M)
    a = M[:3, :3].T @ u
    A = a[1] * f[1] + a[2] * f[2]
    B = a[2] * f[1] - a[1] * f[2]
    want = (d * d - u @ u - f @ f) / 2 - a[0] * f[0]
    phi = math.atan2(B, A)
    w = math.acos(np.clip(want / max(math.hypot(A, B), 1e-6), -1, 1))
    best, best_off = phi + w, 9e9
    for th in (phi + w, phi - w):
        off = abs((th - near + math.pi) % (2 * math.pi) - math.pi)
        if off < best_off:
            best, best_off = near + (th - near + math.pi) % (2 * math.pi) - math.pi, off
    return best


def _solve(s, seg, t, length, near, pole=None):
    shift = _reach_shift(t, length, True)
    d = t - shift
    th = _hinge(s["M"], seg, np.linalg.norm(d), near)
    rot = _aim(s["Ts"], pt(s["M"] @ angles(th, 0, 0), seg), d)
    if pole is not None:
        n = d / np.linalg.norm(d)
        e = vec(rot, pos(s["M"]))
        e1, p1 = e - n * (n @ e), pole - n * (n @ pole)
        if np.linalg.norm(e1) > 1e-4 and np.linalg.norm(p1) > 1e-4:
            rot = axis_angle(n, math.atan2(n @ np.cross(e1, p1), e1 @ p1)) @ rot
    return cf(shift) @ rot, th


def held_arms(rig, frames, R, yf, elbow):
    """DriverPose.armRig(rig, R, car = identity, yokeFrame, elbow) then armPose(rig, 0): the pose's arm joints"""
    base = pose_table(R)
    out = {}
    info = {}
    for side in ("Right", "Left"):
        mirror = np.array((1.0 if side == "Right" else -1.0, 1.0, 1.0))
        grip0 = GRIP * mirror
        torso, c0s, arm, c1s = rig.joint[side + "Shoulder"]
        A = inv(yf) @ frames["UpperTorso"] @ c0s
        s = {"Ts": base[side + "Shoulder"]}
        _, c0e, lower, c1e = rig.joint[side + "Elbow"]
        _, c0w, hand, c1w = rig.joint[side + "Wrist"]
        toWrist = inv(c1e) @ c0w
        s["M"] = inv(c1s) @ c0e
        v = pos(toWrist)
        gHand = rig.grip[hand]
        f = pt(toWrist @ inv(c1w), gHand)
        reach = (np.linalg.norm(pos(s["M"])) + np.linalg.norm(v)) * 0.995
        pole = A[:3, :3].T @ (yf[:3, :3].T @ (np.asarray(elbow, float) * mirror))
        Ts, th = _solve(s, f, pt(inv(A), grip0), (np.linalg.norm(pos(s["M"])) + np.linalg.norm(f)) * 0.995,
                        math.radians(POSE["elbow"]), pole)
        s["Ts"] = rot_only(Ts)
        H0 = A @ Ts @ s["M"] @ angles(th, 0, 0) @ toWrist @ inv(c1w)
        gp0 = pt(H0, gHand)
        # armPose at angle 0
        H = H0
        Ts2, th2 = _solve(s, v, pt(inv(A), pos(H @ c1w)), reach, th)
        Te = angles(th2, 0, 0)
        lowerF = A @ Ts2 @ s["M"] @ Te @ inv(c1e)
        out[side + "Shoulder"] = Ts2
        out[side + "Elbow"] = Te
        out[side + "Wrist"] = rot_only(inv(lowerF @ c0w) @ H @ c1w)
        info[side] = {"grip_target": pt(yf, grip0), "shoulder_shift": float(np.linalg.norm(pos(Ts2)))}
    return out, info


# ------------------------------------------------------------------ a seated body

def seated(seat, passenger=False, yoke=None, S=None, own_scale=1.0):
    """The default R15 seated on `seat` = {hip, headTop, recline?, elbow?} (the passenger's hip = the driver's mirrored unless
    seat['passenger'] is given). -> dict(frames, sizes, k, butt, head_top, grips...)"""
    S = S_CAL if S is None else S
    R = float(seat.get("recline", 18.0))
    hip = np.array(seat["passenger"] if passenger and seat.get("passenger") is not None else seat["hip"], float)
    if passenger and seat.get("passenger") is None:
        hip = hip * np.array((-1.0, 1.0, 1.0))
    min_butt = hip[1] - 0.52
    k = float(np.clip((seat["headTop"] - min_butt) / (TOP_OVER_BUTT * own_scale), MIN_SCALE, 1.0)) * own_scale
    rig = Rig(S, k)
    mid = np.array((hip[0], min_butt + rig.thigh_half, hip[2] + HIP_Z_SHIFT * k / 0.7454))
    pose = pose_table(R, passenger)
    fr = rig.frames(lt_frame(rig, mid, R), pose)
    info = {}
    if not passenger and seat.get("elbow") is not None and yoke is not None:
        yf = yoke_frame(yoke["at"], yoke["tilt"])
        arms, info = held_arms(rig, fr, R, yf, seat["elbow"])
        pose = dict(pose, **arms)
        fr = rig.frames(lt_frame(rig, mid, R), pose)
        for side in ("Right", "Left"):
            hand = fr[side + "Hand"]
            g = pt(hand, rig.grip[side + "Hand"])
            info[side]["grip_at"] = g
            info[side]["off_grip"] = float(np.linalg.norm(g - info[side]["grip_target"]))
    return {"rig": rig, "frames": fr, "k": k, "R": R, "hip_mid": mid, "butt": min_butt, "head_top": head_top(rig, fr),
            "head_centre": pos(fr["Head"]), "arms": info, "passenger": passenger}


def boxes(body):
    """{part: (centre, axes (3 x 3, rows = the box's x, y, z axes), half sizes)}"""
    out = {}
    for n, F in body["frames"].items():
        out[n] = (pos(F), F[:3, :3].T.copy(), body["rig"].size[n] / 2)
    return out


def box_points(c, Ax, h, step=0.06, inside=False):
    """surface points of a box (step apart), optionally a grid through its inside too"""
    pts = []
    n = [max(2, int(math.ceil(2 * v / step)) + 1) for v in h]
    g = [np.linspace(-v, v, m) for v, m in zip(h, n)]
    for ax in range(3):
        o = [a for a in range(3) if a != ax]
        U, V = np.meshgrid(g[o[0]], g[o[1]], indexing="ij")
        for sgn in (-1, 1):
            q = np.zeros((U.size, 3))
            q[:, ax] = sgn * h[ax]
            q[:, o[0]] = U.ravel()
            q[:, o[1]] = V.ravel()
            pts.append(q)
    if inside:
        G = np.stack(np.meshgrid(*[np.linspace(-v * 0.8, v * 0.8, 4) for v in h], indexing="ij"), -1).reshape(-1, 3)
        pts.append(G)
    Q = np.vstack(pts)
    return Q @ Ax + c


def obb_sdf(P, c, Ax, h):
    """signed distance of points to a box (negative inside)"""
    q = (np.asarray(P) - c) @ Ax.T
    d = np.abs(q) - h
    return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0)


def box_mesh(c, Ax, h):
    """8 corners and 12 triangles (outward) of a box"""
    corners = np.array([(sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)], float)
    P = (corners * h) @ Ax + c
    quads = ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))
    tris = []
    for a, b, cc, d in quads:
        tris += [(a, b, cc), (a, cc, d)]
    T = np.array(tris)
    # orient outward
    out = []
    for t in T:
        n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
        if n @ (P[t].mean(0) - c) < 0:
            t = t[[0, 2, 1]]
        out.append(t)
    return P, np.array(out)


if __name__ == "__main__":
    print("S (calibrated limb / torso length factor): %.4f" % S_CAL)
    for name, seat, yk in (("Devlo start", {"hip": (-1.0, 1.35, -1.6), "headTop": 3.55, "elbow": (0, -1, 0)}, {"at": (-1.0, 2.6, -2.7), "tilt": 20}),
                           ("Solo start", {"hip": (0.0, 1.85, -1.0), "headTop": 4.05}, None),
                           ("Cyclone", {"hip": (-1.3, 1.35, 0.75), "headTop": 3.6, "elbow": (0, -1, 0)}, {"at": (-1.3, 2.45, -0.56), "tilt": 20})):
        for psg in (False, True):
            b = seated(seat, psg, yk)
            hc = b["head_centre"]
            print("%-12s %-9s x%.4f  head top %.3f  head centre (%.3f, %.3f, %.3f)  eye at the face (%.2f, %.2f, %.2f)  arms %s" % (
                name, "passenger" if psg else "driver", b["k"], b["head_top"], *hc, hc[0], hc[1] + 0.15, hc[2] - 0.35,
                {s: round(v["off_grip"], 3) for s, v in b["arms"].items()}))
