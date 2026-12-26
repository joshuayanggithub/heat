"""Athletes 06: skater-jump, one-leg-jump, burpee. Text: ExerciseGuideAthletes06.swift.
One-sided moves show the LEFT leg (+X) as the working leg. All three use cycle= (t from 0 to 1, the last pose is the first).
Mistake sizes are given as constant tuples (v, v): with cycle= a plain size grows with t and breaks the loop."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import upper as U
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file

AH = .073
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def unit(v): return V(v).normalized()

# ---------------------------------------------------------------- skater jump
# one half cycle: from the right foot (t = 0) to the left foot (t = .5); the second half is the mirror.
#   hx    hz    pitch  Lx    Ly    Lz    Lheel  Rx    Ry    Rz    Rheel  armL  armR
SK = [(0,    (-.30, .76, 24,  -.24, .22, AH+.15, 45,  -.36, 0,   AH,    0,     45,  -35)),
      (.12,  (-.24, .84, 16,  -.08, .10, AH+.13, 25,  -.36, 0,   AH,    30,    10,   0)),
      (.25,  (0.0,  .95, 12,   .18, .02, AH+.10, 10,  -.16, .06, AH+.15, 25,  -20,  30)),
      (.38,  (.25,  .84, 16,   .36, 0,   AH,     0,    .08, .14, AH+.13, 25,  -32,  42)),
      (.50,  (.30,  .76, 24,   .36, 0,   AH,     0,    .24, .22, AH+.15, 45,  -35,  45))]
@movement("skater-jump", cycle=1.6, view=0, skip=("float",))     # both feet leave the floor between the landings
def skater_jump(b, t):
    m = t >= .5; u = t - .5 if m else t
    hx, hz, P, lx, ly, lz, lh, rx, ry, rz, rh, al, ar = keys(u / .5, [(k / .5, v) for k, v in SK])
    if m: hx, lx, rx = -hx, -rx, -lx; ly, ry, lz, rz, lh, rh, al, ar = ry, ly, rz, lz, rh, lh, ar, al
    stiff = b.t("stiff"); P = mix(P, 6, stiff); hz = mix(hz, .84, stiff)       # mistake 1: no bend on the landing
    b.hips((hx, .03 + .002 * P, hz), pitch=P, roll=-hx * 10); b.spine(0, side=hx * 8); b.neck(-.6 * P)
    for i, x, y, z, h in (("L", lx, ly, lz, lh), ("R", rx, ry, rz, rh)):
        b.foot(i, (x, y, z), toe_out=6, heel=h)
    for i, a in (("L", al), ("R", ar)): b.arm(i, flex=a, abduct=max(8, -a * .2) if a < 0 else 8, rotate=0, elbow=70)

mistake("skater-jump", 0, "The knee falls in on the landing", knees_in=(22, 22), view=0)
mistake("skater-jump", 1, "The landing is stiff with a straight knee", stiff=(1, 1), view=0)
mistake("skater-jump", 2, "The back becomes round", round=(38, 38), view=90)

# ---------------------------------------------------------------- one-leg jump and stick (left leg)
#   hy    hz    pitch  footy  footz  heel  arm   elbow
OJ = [(0,    (0,    .85, 4,   0,    0,    0,   0,   20)),
      (.08,  (0,    .85, 4,   0,    0,    0,   0,   20)),
      (.20,  (.10,  .70, 30,  0,    0,    0,  -40,  15)),
      (.31,  (-.02, .87, 10,  0,    0,    30,  40,  20)),
      (.37,  (-.15, .98, 8,  -.16,  .12,  15,  60,  20)),
      (.44,  (-.26, .84, 12, -.30,  0,    0,   55,  25)),
      (.50,  (-.20, .71, 28, -.30,  0,    0,   40,  25)),
      (.66,  (-.20, .71, 28, -.30,  0,    0,   40,  25)),
      (.74,  (-.30, .85, 4,  -.30,  0,    0,   10,  20)),
      (.80,  (-.26, .79, 12, -.30,  0,    0,  -10,  20)),
      (.86,  (-.15, .90, 8,  -.15,  .07,  15,  10,  20)),
      (.92,  (-.02, .80, 10,  0,    0,    0,   10,  20)),
      (1.0,  (0,    .85, 4,   0,    0,    0,   0,   20))]
@movement("one-leg-jump", cycle=3.2, view=75, skip=("float",))   # the body leaves the floor in the jump and in the hop back
def one_leg_jump(b, t):
    hy, hz, P, fy, fz, heel, arm, el = keys(t, OJ)
    land = smooth(max(0, 1 - abs(t - .58) / .16)) if .42 < t < .74 else 0       # 1 in the landing and the hold
    st = b.t("stiff") * land; P = mix(P, 6, st); hz = mix(hz, .84, st); hy = mix(hy, -.30, st)
    b.hips((.05, hy, hz), pitch=P, roll=-2 + b.t("drop") * land); b.spine(0); b.neck(-.6 * P)
    b.foot("L", (.10, fy, AH + fz), toe_out=6, heel=heel)
    b.leg("R", flex=.8 * P + 5, abduct=2, knee=80, ankle=-20)
    for i in SIDES: b.arm(i, flex=arm, abduct=10, elbow=el + 15)

mistake("one-leg-jump", 0, "The knee falls in on the landing", knees_in=(22, 22), view=0)
mistake("one-leg-jump", 1, "The landing is stiff with a straight knee", stiff=(1, 1), view=80)
mistake("one-leg-jump", 2, "The hips drop on the side of the free leg", drop=(-12, -12), view=180)

# ---------------------------------------------------------------- burpee
HX, HY = .19, -.42                       # the hands on the floor
def squat_pose(b):
    sp = b.t("stoop")                    # mistake 1: straighter knees, round back
    b.hips((0, mix(.11, .06, sp), mix(.48, .60, sp)), pitch=mix(84, 82, sp)); b.spine(mix(10, 45, sp)); b.neck(-20)
    for i in SIDES: b.foot(i, (SX[i] * .12, 0), toe_out=8, heel=mix(15, 0, sp))
def plank_pose(b, w=1.0):
    tw = b.tw; b.tw = {k: ((v[0] * w, v[1] * w) if k == "pike" else v) for k, v in tw.items()}
    h = U.plank(b, 72, 0); s = (b.shoulder("L").y + b.shoulder("R").y) / 2      # move the plank so that the shoulders are over the hands
    b.start(); h = U.plank(b, 72, HY + .085 - s); b.tw = tw; return h
def ref(b):
    """Feet (ankle, orientation) in the squat and in the plank, for the jumps between them."""
    out = {}
    b.start(); squat_pose(b); out["s"] = {i: (b.ankle(i).copy(), b.rig.delta("foot." + i).copy(), ) for i in SIDES}; out["sh"] = None
    b.start(); h = plank_pose(b, 0); out["p"] = {i: (b.ankle(i).copy(), b.rig.delta("foot." + i).copy()) for i in SIDES}; out["ph"] = h
    b.start(); return out

def hand_target(b, i, k, fixed=False):
    """k: 0 hang, 1 floor, 2 front, 3 up, 4 side, 5 hang. Returns (at, palm, along)."""
    S = b.shoulder(i); x = SX[i]
    F = V(x * HX, HY, .018); d = F - S; F = S + d.normalized() * min(d.length, .55) if not fixed else F   # on the way down: never out of reach
    T = [(S + V(x * .05, 0, -.60), V(-x, 0, 0), DOWN),
         (F, DOWN, FWD),
         (S + V(x * .02, -.42, .12), V(-x * .3, 0, -1), unit((0, -1, .4))),
         (S + V(x * .08, -.04, .60), V(-x, 0, 0), UP),
         (S + V(x * .45, -.05, -.30), V(-x * .4, 0, -1), unit((x, 0, -.7))),
         (S + V(x * .05, 0, -.60), V(-x, 0, 0), DOWN)]
    n = min(4, int(k)); f = k - n; a, c = T[n], T[n + 1]
    return mix(a[0], c[0], f), unit(mix(a[1], c[1], f)), unit(mix(a[2], c[2], f))

def elbow_hint(i, hs):
    u = max(0, min(1, (hs - 1) / 2)) if hs < 3 else max(0, min(1, 1 - (hs - 3) / 2))
    return V(SX[i] * mix(.5, 1, u), mix(1, .1, u), mix(.3, -.3, u))

#   phase  hy    hz    pitch  feet-z heel  hand-stage
BU = [(0,    (-.004, .855, 3,   0,   0,  0)),
      (.06,  (-.004, .855, 3,   0,   0,  0)),
      (.79,  (.02,  .80, 10,    0,   30, 2.0)),
      (.85,  (-.01, 1.00, 3,   .14,  35, 3)),
      (.91,  (.02,  .80, 12,    0,   0,  3.7)),
      (.96,  (0,    .84, 4,     0,   0,  4.6)),
      (1.0,  (-.004, .855, 3,   0,   0,  5))]
@movement("burpee", cycle=4.0, view=70, skip=("float",), things=mat())   # the body leaves the floor in the jump at the end
def burpee(b, t):
    r = ref(b)
    sp = b.t("stoop"); SQ_ = (mix(.11, .06, sp), mix(.48, .60, sp), mix(84, 82, sp), mix(10, 45, sp), mix(15, 0, sp))
    if .06 < t < .66:                                   # down, plank, feet in: the hands are on the floor
        hk = 1
        if t < .22: k = smooth((t - .06) / .16); hk = smooth(max(0, (k - .15) / .85))
        elif .26 <= t <= .36 or .52 <= t <= .62: k = smooth((t - .26) / .10) if t <= .36 else 1 - smooth((t - .52) / .10)
        def body(off):
            b.start()
            if t < .22:                                 # into the squat
                b.hips(V(0, mix(-.004, SQ_[0], k), mix(.855, SQ_[1], k)) + off, pitch=mix(3, SQ_[2], k)); b.spine(mix(0, SQ_[3], k)); b.neck(-20 * k)
                for i in SIDES: b.foot(i, (SX[i] * .12, 0), toe_out=8, heel=mix(0, SQ_[4], k))
            elif .26 <= t <= .36 or .52 <= t <= .62:    # the feet jump back or forward
                hp = r["ph"]
                b.hips(V(0, mix(SQ_[0], hp.y, k), mix(SQ_[1], hp.z, k) + .02 * math.sin(math.pi * k)) + off, pitch=mix(SQ_[2], 72, k)); b.spine(mix(SQ_[3], 0, k)); b.neck(mix(-20, -6, k))
                for i in SIDES:
                    (A0, M0), (A1, M1) = r["s"][i], r["p"][i]
                    A = mix(A0, A1, k) + V(0, 0, .16 * math.sin(math.pi * k))
                    q0, q1 = M0.to_quaternion(), M1.to_quaternion()
                    if q0.dot(q1) < 0: q1.negate()
                    b.foot(i, A, tilt=q0.slerp(q1, k).to_matrix() @ rot_x(rad(55 * math.sin(math.pi * k))))   # toes point in the jump
            elif .36 < t < .52: plank_pose(b, smooth(min(1, (t - .36) / .05, (.52 - t) / .05))); b.neck(-6)
            else: squat_pose(b)
        def hands():
            for i in SIDES:
                at, palm, al = hand_target(b, i, hk, fixed=hk >= 1)
                b.hand(i, at, palm=palm, along=al, grip="flat", elbow=V(SX[i] * .5, 1, .3))
        off = V(0, 0, 0); body(off); hands()
        for _ in range(6):                              # an arm that is too short: move the body to the hands (a few cm)
            if hk < 1: break
            miss = [V(SX[i] * HX, HY + .085, .036) - b.rig.head("wrist." + i) for i in SIDES]
            m = (miss[0] + miss[1]) / 2
            if max(x.length for x in miss) < .004: break
            off = off + m * 1.1; body(off); hands()
        return
    if t <= .06: tab = [(0, BU[0][1]), (1, BU[1][1])]; u = t / .06
    else:
        # from the squat (t = .66) to the end
        sq = (SQ_[0], SQ_[1], SQ_[2], 0, SQ_[4], 1)
        tab = [(.66, sq)] + [x for x in BU if x[0] >= .79]; u = t
    hy, hz, P, fz, heel, hs = keys(u, tab) if t > .06 else keys(u, tab)
    b.hips((0, hy, hz), pitch=P); b.spine(mix(10, SQ_[3], min(1, max(0, (.72 - t) / .06))) * min(1, P / 66) if t > .66 else 10 * min(1, P / 66)); b.neck(-.3 * P)
    for i in SIDES: b.foot(i, (SX[i] * .12, 0, AH + fz), toe_out=8, heel=heel)
    for i in SIDES:
        at, palm, al = hand_target(b, i, hs)
        b.hand(i, at, palm=palm, along=al, grip="flat", elbow=elbow_hint(i, hs))

mistake("burpee", 0, "The hips drop in the plank", pike=(-16, -16), view=90)
mistake("burpee", 1, "The lower back becomes round when the hands go to the floor", stoop=(1, 1), view=90)

if __name__ == "__main__": main()
