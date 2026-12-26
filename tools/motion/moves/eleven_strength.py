"""FIFA 11+ part 2 (strength, plyometrics, balance), level 1 of each exercise. Text: MobilityElevenStrength.swift.
Moves with a left and a right side show the figure's LEFT side (+X); the app mirrors the figure for the right side."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import lower as L
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file

HOLD = (1.5, 1.5, 1.5, .6)
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def hands_on_hips(b):
    c = b.chest().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .155, -.01, .98)), palm=c @ V(-SX[i], .2, 0), along=c @ V(-SX[i] * .3, -.6, -.7), grip="flat", elbow=c @ V(SX[i], .4, 0))

# ---------------------------------------------------------------- 1. the bench (level 1: static forearm plank)
@movement("eleven-bench", cycle=4.0, view=75, things=mat())
def eleven_bench(b, t): L.plank(b, t)

# ---------------------------------------------------------------- 2. sideways bench (level 1: bottom knee bent 90, on forearm and knee)
@movement("eleven-sideways-bench", seconds=HOLD, view=10, things=L.side_mat())
def eleven_sideways_bench(b, s):
    # on the left side (head to +X). s = 0: the hips are down; s = 1: shoulder, hip and top foot in one line.
    sd = mix(-24, 4, s); target = V(.10, 0, .335)
    def legs(b, rot=0):
        b.leg("L", flex=8, abduct=0, rotate=rot, knee=90, ankle=-25)       # the bottom shin lies on the floor behind
        b.leg("R", flex=0, abduct=mix(0, 4, s), knee=3, ankle=0)
    def f(r):
        L.place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=sd); legs(b); return b.knee("L").z - .055
    r = L.solve(f, 40, 130); L.place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=sd)
    rot = L.solve(lambda q: (legs(b, q), b.ankle("L").z - .065)[1], -45, 45)   # turn the thigh so that the shin lies flat
    legs(b, rot)
    sh = b.shoulder("L"); b.hand("L", V(sh.x + .02, sh.y - .30, .03), palm=V(0, 0, -1), along=FWD, elbow=DOWN, grip="closed")
    b.arm("R", flex=0, abduct=-2, elbow=10, pronate=90)
    return {}

# ---------------------------------------------------------------- 3. hamstrings (level 1: Nordic with a partner, catch on the hands)
# the partner's hands are shown as a simple padded bar over the heels
ANCHOR = [Thing("anchor", PAD).rod((-.25, .45, .145), (.25, .45, .145), .04),
          Thing("anchorframe", FRAME).box((.6, .14, .03), (0, .52, .015)).box((.04, .04, .14), (-.28, .45, .07)).box((.04, .04, .14), (.28, .45, .07))]
@movement("eleven-hamstrings", seconds=(3.6, .5, 2.2, .8), view=80, things=mat() + ANCHOR)
def eleven_hamstrings(b, s):
    lean = mix(4, 52, min(1, s / .72)) + 14 * L.seg(s, .72, 1)            # slow lean, then the fall onto the hands
    L.kneel(b, .05, lean, lean, neck=mix(0, -18, s))
    k = L.seg(s, .70, 1); c = b.chest().to_3x3()
    for i in SIDES:
        sh = b.shoulder(i); ready = b.chest(V(SX[i] * .13, -.30, 1.22)); floor = V(sh.x, sh.y - .10, .018)
        b.hand(i, mix(ready, floor, k), palm=mix(c @ FWD, DOWN, k), along=mix(c @ UP, FWD, k), grip="flat",
               elbow=mix(c @ V(SX[i] * .5, .3, -1), V(SX[i] * .4, .6, .3), k))
    return {}

# ---------------------------------------------------------------- 4. single-leg stance (level 1: hold the ball)
BALL = [Thing("ball", (.90, .90, .92)).ball((0, 0, 0), .11)]
@movement("eleven-single-leg-stance", seconds=HOLD, view=30, balance=True, things=BALL)
def eleven_single_leg_stance(b, s):
    # mirrored text: stand on the left leg with the knee and hip a little bent; the right foot comes up
    b.hips((mix(0, .08, s), mix(0, .045, s), mix(.855, .825, s)), pitch=mix(2, 10, s), roll=mix(0, 2.5, s)); b.spine(0, side=mix(0, -2, s)); b.neck(mix(-1, -6, s))
    b.foot("L", (.10, 0), toe_out=6)
    k = smooth(max(0, (s - .25) / .75))
    b.foot("R", (-.10, mix(0, .14, k), b.ANKLE_H + .22 * k), toe_out=6, heel=mix(0, 50, k), knee=V(0, -1, -.2) if k > 0 else None)
    c = b.chest().to_3x3(); ball = (b.shoulder("L") + b.shoulder("R")) / 2 + c @ V(0, -.32, -.30)
    for i in SIDES:
        b.hand(i, ball + c @ V(SX[i] * .115, 0, 0), palm=c @ V(-SX[i], 0, 0), along=c @ V(0, -.6, .8), grip="open", elbow=c @ V(SX[i] * .6, .3, -1))
    return {"ball": ball}

# ---------------------------------------------------------------- 5. squats (level 1: with toe raise)
#            hip y  hip z  pitch heel
SQ = [(0, (-.004, .855, 3, 0)), (.40, (.12, .58, 36, 0)), (.46, (.12, .58, 36, 0)), (.64, (-.004, .855, 3, 0)),
      (.76, (-.03, .89, 3, 25)), (.84, (-.03, .89, 3, 25)), (1.0, (-.004, .855, 3, 0))]
@movement("eleven-squat", cycle=4.5, view=70, balance=True, things=mat())
def eleven_squat(b, t):
    hy, hz, P, heel = keys(t, SQ); L.trunk(b, (0, hy, hz), P)
    for i in SIDES: b.foot(i, (SX[i] * .12, .03), toe_out=8, heel=heel)
    hands_on_hips(b)

# ---------------------------------------------------------------- 6. jumping (level 1: vertical jumps)
#            hip y  hip z  pitch heel foot-up
VJ = [(0, (-.004, .855, 3, 0, 0)), (.30, (.12, .58, 36, 0, 0)), (.42, (.12, .58, 36, 0, 0)), (.52, (-.02, .89, 4, 28, 0)),
      (.60, (-.02, 1.13, 3, 30, .24)), (.68, (-.02, .89, 4, 28, 0)), (.78, (.06, .72, 22, 6, 0)), (.92, (-.004, .855, 3, 0, 0)), (1.0, (-.004, .855, 3, 0, 0))]
# the body leaves the floor in the jump ("float" does not fit)
@movement("eleven-jump", cycle=3.0, view=70, skip=("float",), things=mat())
def eleven_jump(b, t):
    hy, hz, P, heel, up = keys(t, VJ); L.trunk(b, (0, hy, hz), P)
    for i in SIDES: b.foot(i, (SX[i] * .12, .03, b.ANKLE_H + up), toe_out=8, heel=heel)
    hands_on_hips(b)

if __name__ == "__main__": main()
