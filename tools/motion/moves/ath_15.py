"""Athletes 15: hip-airplane, standing-figure-4-reach, tree-pose (MobilityAthletes15.swift).
The working side is the figure's LEFT side (+X); the app mirrors the figure for the right side."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- helpers (copied from mobility.py / ath_04.py; importing those files would also build their movements) ----------
HOLD = (1.5, 1.5, 1.5, .6)
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def foot_frame(f, u):
    """tilt matrix for b.foot: the foot points along f (heel to toes), u = out of the top of the foot."""
    f = V(f).normalized(); u = V(u); u = (u - u.dot(f) * f).normalized()
    return Matrix((-(f.cross(u)), -f, u)).transposed()
def fit(set_fn, measure, want, lo, hi, n=22):
    """Find x in lo..hi so that measure() == want after set_fn(x); measure must fall as x grows."""
    for _ in range(n):
        m = (lo + hi) / 2; set_fn(m)
        lo, hi = (m, hi) if measure() > want else (lo, m)
    set_fn((lo + hi) / 2); return (lo + hi) / 2
def place(b, side, hip_at, pitch=0, twist=0, roll=0):
    """Whole body: trunk forward by pitch, then a turn about the long axis of the trunk (twist + = to the left);
    the hip joint of `side` is put at hip_at (the standing hip stays over its foot)."""
    M = rot_x(rad(pitch)) @ rot_z(rad(twist)) @ rot_y(rad(roll)); off = b.R("upperleg01." + side) - b.hip0
    rigkit.place_root(b.rig, M, V(hip_at) - M @ off)

# ======================================================================================== hip airplane
@movement("hip-airplane", seconds=(1.8, .6, 1.8, .8), view=40, balance=True)
def hip_airplane(b, s):
    # stand on the left leg, trunk and right leg level like a T, arms out. s = 0 closed (hips square), s = 1 open to the right
    place(b, "L", (.15, .09, .80), pitch=78, twist=mix(0, -42, s))
    b.spine(4, turn=mix(0, -10, s)); b.neck(-18)
    b.foot("L", (.10, 0), toe_out=4)
    b.leg("R", flex=-10, knee=5, ankle=-20)
    for i in SIDES: b.arm(i, abduct=88, elbow=6, pronate=90)

# ======================================================================================== standing figure 4
def thigh_top(b, side):
    K, H = b.knee(side), b.hip(side); th = (K - H).normalized(); top = th.cross(V(1, 0, 0)).normalized()
    if top.dot(V(0, -1, .6)) < 0: top = -top
    return th, top
def fig4_foot(b):
    """Left ankle on the right thigh, a little above the knee; the left knee points out to the left. Gives the ankle place."""
    th, top = thigh_top(b, "R")
    A = b.knee("R") - th * .07 + top * .075 + V(-.01, 0, 0)
    pin_left(b, A, top + V(0, 0, .2), V(1, -.3, .3)); return A

def pin_left(b, A, f, kh):
    """Left foot at ankle A, the foot at a right angle to the shin (neutral ankle), toes toward f."""
    b.foot("L", A, tilt=rot_z(rad(-90)), knee=kh)
    sh = (A - b.knee("L")).normalized(); f = V(f) - V(f).dot(sh) * sh
    b.foot("L", A, tilt=foot_frame(f, -sh), knee=kh)

@movement("standing-figure-4-reach", cycle=8.0, view=30, balance=True)
def figure_4_reach(b, t):
    #        hx    hy    hz   pitch upper kneeR cross floor reach
    T = [(0,    (-.0, .00, .855, 0,  0,   3,    0,    0,    0)),
         (.05,  (-.07, .02, .845, 2, 0,   6,    0,    0,    0)),
         (.12,  (-.07, .05, .82, 6,  0,   14,   1,    0,    0)),
         (.20,  (-.07, .17, .76, 78, 34,  24,   1,    1,    0)),
         (.31,  (-.07, .17, .76, 78, 34,  24,   1,    1,    0)),
         (.35,  (-.07, .18, .765, 72, 30, 23,   1,    0,    0)),
         (.43,  (-.07, .05, .82, 6,  0,   14,   1,    0,    0)),
         (.62,  (-.16, .02, .85, 0,  0,   4,    0,    0,    1)),
         (.84,  (-.16, .02, .85, 0,  0,   4,    0,    0,    1)),
         (.95,  (-.02, .00, .855, 0, 0,   3,    0,    0,    0)),
         (1,    (-.0, .00, .855, 0,  0,   3,    0,    0,    0))]
    hx, hy, hz, pitch, upper, kr, cross, floor, reach = keys(t, T)
    up = t < .74                                      # on the way up the leg comes from the figure 4; on the way down it goes to the floor
    def trunk(side):
        b.hips((hx, hy, hz), pitch=pitch, roll=-2.5 * min(1, cross + reach) + side * .5); b.spine(0, upper=upper, side=side)
        b.neck(-pitch * .3 - side * .3); b.shoulders(); b.foot("R", (-.10, 0), toe_out=6)
    trunk(0)
    if reach > 0:
        # the leg goes out to the side and up with the knee almost straight: the highest place where the hand can still hold the foot
        # (about hip height or a little higher); the trunk leans a little to the right as a counterweight
        trunk(-8 * reach)
        # the full move (straight leg overhead, hand on the foot) is out of a normal range: the leg goes out to the side at about
        # hip height with the knee almost straight, and the hand holds the shin as near to the foot as it can
        b.leg("L", flex=50, abduct=92, rotate=30, knee=8, ankle=0)
        A1, f1, k1 = b.ankle("L"), b.rig.delta("foot.L").to_3x3() @ FWD, b.knee("L") - b.hip("L")
    if reach >= 1: pass                                                   # b.leg pose from the fit
    elif reach > 0:
        if up:
            A0 = fig4_foot(b); f0, k0 = FWD + V(0, 0, .2), V(1, -.3, .3)
        else: A0, f0, k0 = V(.10, 0, b.ANKLE_H), FWD, FWD
        pin_left(b, mix(A0, A1, reach), mix(f0, f1, reach), mix(k0, k1.normalized() + V(0, -.2, .2), reach))
    elif cross >= 1: fig4_foot(b)
    elif cross > 0:
        A0 = fig4_foot(b); M0 = b.rig.delta("foot.L").to_3x3(); G0, R0 = V(.10, 0, b.ANKLE_H), rot_z(rad(6))
        b.foot("L", mix(G0, A0, cross), tilt=R0.to_quaternion().slerp(M0.to_quaternion(), cross).to_matrix(), knee=mix(FWD, V(1, -.3, .3), cross))
    else: b.foot("L", (.10, 0), toe_out=6)
    # arms: hanging -> both hands flat on the floor -> left hand holds the left foot, right arm out to the side
    c = b.chest().to_3x3()
    for i in SIDES:
        if pitch > 8:
            # the arms hang down and go to the floor point; the hand stays inside the reach of the arm
            S = b.shoulder(i); F = V(SX[i] * .13 - .06, -.36, .018); H0 = S + V(SX[i] * .03, -.04, -.58)
            g = mix(H0, F, floor); d = g - S
            if d.length > .50: g = S + d.normalized() * .50
            b.hand(i, g, palm=mix(c @ V(-SX[i], 0, 0), DOWN, floor), along=mix(c @ DOWN, FWD, floor), grip="flat", elbow=c @ V(SX[i] * .4, .6, -.3))
        elif i == "L" and reach > 0:
            S, K, A = b.shoulder("L"), b.knee("L"), b.ankle("L"); u = .9
            while u > -.4 and (K + (A - K) * u - S).length > .57: u -= .05
            g = K + (A - K) * u + V(0, 0, -.045)                          # the hand holds the shin from below
            H0 = b.chest(V(.21, -.04, .80)); k = smooth(min(1, reach / .6)) if up else smooth(max(0, (reach - .8) / .2))
            g = mix(H0, g, k); d = g - S
            if d.length > .50: g = S + d.normalized() * .50              # in the change the hand stays inside its reach
            b.hand("L", g, palm=mix(c @ V(-1, 0, 0), UP, k), along=mix(c @ DOWN, FWD, k), grip="closed" if k > .5 else "open", elbow=c @ V(.3, .8, -.4))
        elif i == "R":
            b.arm("R", abduct=mix(6, 92, min(1, reach * 1.2)), elbow=mix(12, 6, reach), pronate=90)
        else: b.arm(i, abduct=6, elbow=12)

# ======================================================================================== tree pose
@movement("tree-pose", seconds=HOLD, view=20, balance=True)
def tree_pose(b, s):
    # stand on the right leg, left sole on the inner right thigh (well above the knee), palms together in front of the chest
    h = smooth(min(1, s / .3)); b.hips((mix(0, -.075, h), 0, mix(.855, .85, h)), roll=mix(0, -2.5, h)); b.spine(0); b.neck(0); b.shoulders()
    b.foot("R", (-.10, 0), toe_out=6)
    k = smooth(max(0, min(1, (s - .22) / .6)))
    th, top = thigh_top(b, "R")
    A1 = b.hip("R") + th * (b.THIGH * .40) + V(.075, -.02, 0)      # ankle; the sole lies on the inner side of the thigh
    M1 = foot_frame(V(-.05, -.3, -.95), V(1, 0, 0))
    A0, M0 = V(.10, 0, b.ANKLE_H), rot_z(rad(6))
    b.foot("L", mix(A0, A1, k), tilt=M0.to_quaternion().slerp(M1.to_quaternion(), k).to_matrix(), knee=mix(FWD, V(1, -.25, 0), k))
    c = b.chest().to_3x3(); kk = smooth(max(0, (s - .3) / .7))
    for i in SIDES:
        g = mix(b.chest(V(SX[i] * .21, -.04, .80)), b.chest(V(SX[i] * .016, -.22, 1.18)), kk)
        b.hand(i, g, palm=c @ V(-SX[i], 0, 0), along=c @ mix(DOWN, V(0, -.4, 1), kk), grip="flat", elbow=c @ V(SX[i] * .6, -.2, -1))

if __name__ == "__main__": main()
