"""Athlete movements 04: lateral-lunge, side-lunge-jump, bodyweight-squat.
One-sided moves show the figure's LEFT side (+X) as the working side."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- helpers (copied from lower.py / mobility.py; importing those files would also build their movements) ----------
def clamp01(x): return max(0., min(1., x))
def seg(s, a, b): return smooth(clamp01((s - a) / (b - a)))
def keys(t, table):
    """table: [(t0, (a, b, ...)), ...] sorted, first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth((t - t0) / max(1e-6, t1 - t0)); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def foot_tw(b, tw, *a, **k):
    """b.foot with mistake sizes for this foot only."""
    keep = b.tw; b.tw = tw; b.foot(*a, **k); b.tw = keep
def prayer(b, k=1.0, z=1.18, y=-.24, rest_z=.80):
    """Both hands from the sides (k = 0) to palms together in front of the chest (k = 1)."""
    c = b.chest().to_3x3()
    for i in SIDES:
        g = mix(b.chest(V(SX[i] * .21, -.04, rest_z)), b.chest(V(SX[i] * .016, y, z)), k)
        b.hand(i, g, palm=c @ V(-SX[i], 0, 0), along=c @ mix(DOWN, V(0, -.4, 1), k), grip="flat", elbow=c @ V(SX[i] * .6, -.2, -1))
DBS = dumbbell("dbL") + dumbbell("dbR")

# ---------- lateral lunge with dumbbells ----------
LX0, LX1, RX = .10, .80, -.10          # left foot before and after the step; the right foot does not move
# balance=False: during the wide step the body moves to the left while only the right foot is on the floor
@movement("lateral-lunge", seconds=(2.2, .3, 1.8, .6), things=DBS, view=15)
def lateral_lunge(b, s, kin=0, lheel=0):
    # the left foot steps wide to the left, then the hips go back and down over it; the right leg stays straight
    p, d = seg(s, 0, .50), seg(s, 0, 1)
    pitch = mix(3, 32, d)
    b.hips((mix(0, .58, seg(s, 0, .8)), mix(0, .14, d), mix(.85, .52, d) - .03 * math.sin(math.pi * p)), pitch=pitch, roll=mix(0, -6, d))
    b.spine(0); b.neck(-.5 * pitch); b.shoulders(back=6)
    foot_tw(b, {"knees_in": kin}, "L", (mix(LX0, LX1, p), mix(0, .02, p), b.ANKLE_H + .06 * math.sin(math.pi * p)), toe_out=mix(6, 14, p), heel=lheel * d)
    foot_tw(b, {}, "R", (RX, 0), toe_out=6)
    r = {}
    for i in SIDES:      # the arms hang straight down; the dumbbells go to the two sides of the left knee
        b.arm(i, flex=pitch - 4, abduct=mix(4, 10 if i == "L" else 2, d), elbow=6, pronate=90, grip="closed"); r["db" + i] = b.hand_matrix(i)
    return r

mistake("lateral-lunge", 0, "The back becomes round", round=38, view=90)
mistake("lateral-lunge", 1, "The left knee falls in", fn=lambda b, s: lateral_lunge(b, s, kin=42), view=0)
mistake("lateral-lunge", 2, "The left heel comes up", fn=lambda b, s: lateral_lunge(b, s, lheel=24), view=60)

# ---------- side lunge jump ----------
#       t      hip x, y, z         pitch  left foot x, z   right foot z
SLJ = [(0,    (0,   0,   .855,  4,    .11, 0,   0)),
       (.12,  (.20, .02, .80,   8,    .45, .06, 0)),
       (.24,  (.40, .06, .70,   15,   .80, 0,   0)),
       (.42,  (.56, .14, .52,   32,   .80, 0,   0)),
       (.47,  (.50, .12, .56,   30,   .80, 0,   0)),
       (.56,  (.15, .03, .90,   8,    .45, .10, .08)),
       (.64,  (0,   .02, .83,   6,    .11, 0,   0)),
       (.74,  (0,   .10, .70,   22,   .11, 0,   0)),
       (.88,  (0,   0,   .855,  4,    .11, 0,   0)),
       (1,    (0,   0,   .855,  4,    .11, 0,   0))]
# the body leaves the floor in the jump ("float" does not fit)
@movement("side-lunge-jump", cycle=2.6, view=15, things=mat(), skip=("float",), path="hips")
def side_lunge_jump(b, t):
    hx, hy, hz, P, lx, lz, rz = keys(t, SLJ)
    air = .48 < t < .63
    b.hips((hx, hy, hz), pitch=P, roll=-6 * clamp01((hx - .2) / .36)); b.spine(0); b.neck(-.5 * P); b.shoulders(back=4)
    b.foot("L", (lx, 0, b.ANKLE_H + lz), toe_out=8, heel=(25 * lz / .10 if air else 0))
    b.foot("R", (-.11, 0, b.ANKLE_H + rz), toe_out=6, heel=(25 * rz / .08 if air else 0))
    prayer(b, 1.0, z=1.17, y=-.24)
    return {}

def _slj_knees(b, t):
    k = 30 * math.sin(math.pi * clamp01((t - .60) / .22)) if .60 < t < .82 else 0     # only on the landing
    b.tw = {"knees_in": (k, k)}; return side_lunge_jump(b, t)
def _slj_round(b, t):
    k = 38 * math.sin(math.pi * clamp01((t - .20) / .36)) if .20 < t < .56 else 0     # in the lunge
    b.tw = {"round": (k, k)}; return side_lunge_jump(b, t)
def _slj_lean(b, t):
    k = 26 * math.sin(math.pi * clamp01((t - .20) / .36)) if .20 < t < .56 else 0
    b.tw = {"lean": (k, k)}; return side_lunge_jump(b, t)
mistake("side-lunge-jump", 0, "The back becomes round", fn=_slj_round, view=90)
mistake("side-lunge-jump", 1, "The knees fall in on the landing", fn=_slj_knees, view=0)
mistake("side-lunge-jump", 2, "The trunk leans far forward", fn=_slj_lean, view=90)

# ---------- bodyweight squat ----------
@movement("bodyweight-squat", seconds=(2.0, .3, 1.5, .6), view=30, balance=True)
def bodyweight_squat(b, s):
    L = mix(3, 26, s); b.hips((0, mix(-.004, .14, s), mix(.855, .46, s)), pitch=L); b.spine(0); b.neck(-.5 * L); b.shoulders(back=4)
    for i in SIDES:
        b.foot(i, (SX[i] * .19, .03), toe_out=18)
    for i in SIDES:      # the arms stay level, forward at shoulder height, palms down
        b.hand(i, b.shoulder(i) + V(SX[i] * .01, -.60, -.03), palm=DOWN, along=FWD, grip="flat", elbow=V(SX[i] * .5, 0, -1))
    return {}

mistake("bodyweight-squat", 0, "The knees fall in", knees_in=35, view=0)
mistake("bodyweight-squat", 1, "The heels come up", heel=22, view=85)
mistake("bodyweight-squat", 2, "The lower back becomes round", round=40, view=85)

if __name__ == "__main__": main()
