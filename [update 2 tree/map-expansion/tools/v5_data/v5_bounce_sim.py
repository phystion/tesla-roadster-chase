# V5 design: the bouncy castle's gameplay bounce, frame by frame (the designer's model; NOT the game's code).
# Model: AChassis gravity 90 (Tune.GravComp); the KICK sets the car's velocity at once (Arcade's lastVel set with it: no
# impact) in the frame before its nose would reach the castle's front face; ballistic flight; the SOFT LANDING brake
# (an upward push of at most min(MaxAcc, FRAME_DV / dt), so no frame changes the velocity by more than FRAME_DV) starts
# when the height left is what the brake needs to bring the fall to LandV; touchdown on the runway's deck.
# Run: python -I v5_bounce_sim.py   (prints the table the spec quotes; bounce() is imported by the plan picture)
import math

G = 90.0                 # studs/s^2 (AChassis Tune.GravComp)
DECK = 420.4             # the runway's top (SkydiveConfig.World.Street)
CENTRE_UP = 1.4          # the car's centre over its ground frame (SkydiveIntro.N.CentreUp)
HALF_LEN = 8.1           # the car's half length (SkydiveIntro CAR_HALF.Z): nose = centre + 8.1
FACE_Z = 5361.2          # the castle's front (its footprint's near edge: SkydiveConfig.Intro.Bouncer, z 5361.2 .. 5400)
FACE_GAP = 0.3           # the nose stops this short of the face at the kick
CASTLE_TOP = 420.4 - 2.5 + 18.42  # 436.32: the mesh's top (sunk 2.5)
FRAME_DV = 21.0          # studs/s a frame at most (RaceFeatureController LAUNCH_FRAME_DV; Arcade's Crash.ImpactMin is 22)
RUNWAY_Z = (5100.0, 5400.0)

def bounce(U=250.0, V=30.0, land_v=18.0, max_acc=1260.0, v_in=120.0, fps=60.0, margin=1.0):
    dt = 1.0 / fps
    # the approach: the car's centre at constant v_in along +Z until the kick rule fires
    z = FACE_Z - HALF_LEN - 40.0
    y = DECK + CENTRE_UP
    while True:
        if z + HALF_LEN + v_in * dt >= FACE_Z - FACE_GAP:
            break
        z += v_in * dt
    kick_z, nose = z, z + HALF_LEN
    vz, vy = -V, U               # the kick: back north at V, up at U
    t, apex, path = 0.0, y, [(0.0, z, y)]
    braking, max_dv, touch_v = False, 0.0, None
    while t < 30:
        # the soft landing: start braking when the height left is what the brake needs (with this frame's dt)
        h = (y - CENTRE_UP) - DECK
        a_cap = min(max_acc, FRAME_DV / dt)
        acc = -G
        if vy < 0:
            need = (vy * vy - land_v * land_v) / (2 * max(1e-6, a_cap - G)) + abs(vy) * dt + margin
            if braking or h <= need:
                braking = True
                if vy < -land_v:
                    up = a_cap                      # full brake
                else:
                    up = G                          # hold the landing speed
                acc = up - G
                max_dv = max(max_dv, up * dt)
        vy += acc * dt
        if braking and vy > -land_v:
            vy = -land_v
        y += vy * dt
        z += vz * dt
        t += dt
        apex = max(apex, y)
        path.append((t, z, y))
        if (y - CENTRE_UP) <= DECK:
            touch_v = -vy
            break
    return {
        "fps": fps, "v_in": v_in, "kick_z": kick_z, "nose": nose, "apex_over_deck": apex - (DECK + CENTRE_UP),
        "apex_y": apex, "air": t, "land_z": z, "touch_v": touch_v, "max_brake_dv": max_dv, "path": path,
        "clears_castle_after": None,
    }

def main():
    print("U=250 V=30 LandV=18 MaxAcc=1260 (zone attributes)")
    print(" fps  v_in  kick_z   nose    apex  apex_y   air   land_z  touch  brake_dv/frame")
    worst = None
    for fps in (60.0, 30.0, 20.0):
        for v_in in (30.0, 60.0, 120.0, 191.0, 258.0):
            r = bounce(v_in=v_in, fps=fps)
            print(f"{fps:4.0f} {v_in:5.0f} {r['kick_z']:8.1f} {r['nose']:7.1f} {r['apex_over_deck']:6.1f} {r['apex_y']:6.1f} {r['air']:5.2f} {r['land_z']:8.1f} {r['touch_v']:5.1f} {r['max_brake_dv']:6.1f}")
            if not (RUNWAY_Z[0] <= r["land_z"] <= RUNWAY_Z[1]):
                worst = ("off the runway", r)
    # the free fall's speed at the brake's start (60 fps), and its height
    r = bounce()
    p = r["path"]
    vmax = 0
    for i in range(1, len(p)):
        v = (p[i - 1][2] - p[i][2]) / (p[i][0] - p[i - 1][0])
        vmax = max(vmax, v)
    print(f"fastest fall {vmax:.1f} studs/s; castle top {CASTLE_TOP:.2f}")
    # the other launches in the game, their apex over the plate (U^2 / 2g)
    for name, U in (("bay jumps (82: U 44)", 44), ("gap jumps (U 40)", 40), ("glides (U 40)", 40), ("LabsLaunch (U 28)", 28), ("the bouncer (U 250)", 250)):
        print(f"  {name}: apex {U * U / (2 * G):.1f} studs, {2 * U / G:.2f} s up and down")
    if worst:
        print("WARN", worst[0], worst[1]["fps"], worst[1]["v_in"])

if __name__ == "__main__":
    main()
