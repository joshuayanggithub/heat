"""Athletes 03: reverse lunge, forward lunge and the lunge in 3 directions. Based on walking-lunge in lower.py."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# copied from lower.py (an import would also register all movements of lower.py)
def trunk(b, at, pitch, flex=0, upper=None, neck=None, roll=0, yaw=0, turn=0, side=0):
    b.hips(at, pitch=pitch, roll=roll, yaw=yaw); b.spine(flex, turn=turn, side=side, upper=upper)
    b.neck(-.5 * pitch if neck is None else neck)
def legs_hip(ay, shin, knee, b):
    K = V(0, ay - b.SHANK * math.sin(rad(shin)), b.ANKLE_H + b.SHANK * math.cos(rad(shin))); a = rad(knee - shin)
    return K + V(0, b.THIGH * math.sin(a), b.THIGH * math.cos(a))
def foot_tw(b, tw, *a, **k):
    """b.foot with mistake sizes for this foot only."""
    keep = b.tw; b.tw = tw; b.foot(*a, **k); b.tw = keep
def clamp01(x): return max(0., min(1., x))
def seg(s, a, b): return smooth(clamp01((s - a) / (b - a)))
def hang_db(b, abduct=8):
    r = {}
    for i in SIDES: b.arm(i, flex=2, abduct=abduct, elbow=6, pronate=90, grip="closed"); r["db" + i] = b.hand_matrix(i)
    return r
DBS = dumbbell("dbL") + dumbbell("dbR")

def hands_on_hips(b):
    P = b.pelvis().to_3x3()
    for i in SIDES:
        b.hand(i, b.pelvis(V(SX[i] * .175, .0, .985)), palm=P @ V(-SX[i], 0, 0), along=P @ V(0, -.55, -.85),
               elbow=P @ V(SX[i], .7, 0), grip="flat")
    return {}

# ---------- reverse lunge: the left foot stays in front, the right foot steps back ----------
@movement("reverse-lunge", seconds=(1.8, .3, 1.5, .6), view=70, things=DBS)
def reverse_lunge(b, s, step=.72, shin=8, knee=96, kin=0):
    H = legs_hip(0, shin, knee, b); p = seg(s, 0, .55)
    trunk(b, (0, H.y * smooth(s), mix(.857, H.z, s ** 1.3)), mix(2, 8, s), neck=mix(-1, -4, s)); b.shoulders(back=6)
    foot_tw(b, {"knees_in": kin}, "L", (.10, 0), toe_out=6)
    b.foot("R", (-.10, mix(0, step, p), b.ANKLE_H + .06 * math.sin(math.pi * p)), toe_out=6, heel=60 * seg(s, .15, .7))
    return hang_db(b)

mistake("reverse-lunge", 0, "The step back is too short", fn=lambda b, s: reverse_lunge(b, s, step=.42, shin=32, knee=104), view=90)
mistake("reverse-lunge", 1, "The front knee falls in", fn=lambda b, s: reverse_lunge(b, s, kin=32), view=0)
mistake("reverse-lunge", 2, "The trunk leans far forward", lean=30, view=85)

# ---------- one lunge of the left leg in a direction (0 = forward, 45, 90 = to the left side) ----------
def lunge(b, s, k, d=.70, kin=0, lean=0, rflat=0):
    """k = 0 forward, .5 at 45 degrees, 1 to the side. The right foot stays in its place."""
    a = rad(90 * k); d -= .07 * k; A = V(.10 + d * math.sin(a), -d * math.cos(a), 0); R = V(-.10, 0, 0)
    Hf = legs_hip(-d, 8, 96, b); Hl = V(.43, .12, .61)                     # hip at the bottom: forward lunge, side lunge
    H = Hf + (Hl - Hf) * k; H.x = H.x if k else 0
    M = (A + R) / 2; M.x = M.x if k else 0
    p = seg(s, 0, .5); hx = M.x * seg(s, 0, .6) + (H.x - M.x) * seg(s, .55, 1); hy = M.y * seg(s, 0, .6) + (H.y - M.y) * seg(s, .55, 1)
    pitch = mix(3, 30, k) + lean
    trunk(b, (hx, hy, mix(.857, H.z, s ** 1.3)), mix(2, pitch, s), yaw=22 * math.sin(math.pi * k) * s, neck=-.5 * mix(2, pitch, s)); b.shoulders(back=6)
    foot_tw(b, {"knees_in": (kin * s, kin * s)}, "L", (A.x * p + .10 * (1 - p), A.y * p, b.ANKLE_H + .07 * math.sin(math.pi * p)), toe_out=6 + (mix(6, 30, min(1, 2 * k)) - 16 * max(0, 2 * k - 1) - 6) * p)
    b.foot("R", (-.10, 0), toe_out=6 + 8 * k * s, heel=(58 * (1 - k) ** 1.4 + rflat * k) * seg(s, .2, .9))
    return hands_on_hips(b)

@movement("forward-lunge", seconds=(1.6, .3, 1.4, .6), view=70)
def forward_lunge(b, s): return lunge(b, s, 0, d=.72)

mistake("forward-lunge", 0, "The step is too short", fn=lambda b, s: short_lunge(b, s), view=90)
mistake("forward-lunge", 1, "The front knee falls in", fn=lambda b, s: lunge(b, s, 0, d=.72, kin=32), view=0)
mistake("forward-lunge", 2, "The trunk leans far forward", lean=30, view=85)

def short_lunge(b, s):
    # the front foot lands only 0.42 m ahead: the front knee goes far over the toes and the front heel comes up
    H = legs_hip(-.42, 34, 104, b); p = seg(s, 0, .5)
    trunk(b, (0, -.21 * seg(s, 0, .6) + (H.y + .21) * seg(s, .55, 1), mix(.857, H.z, s ** 1.3)), mix(2, 4, s), neck=-1); b.shoulders(back=6)
    b.foot("L", (.10, -.42 * p, b.ANKLE_H + .07 * math.sin(math.pi * p)), toe_out=6, heel=20 * seg(s, .6, 1))
    b.foot("R", (-.10, 0), toe_out=6, heel=62 * seg(s, .2, .9))
    return hands_on_hips(b)

# ---------- lunge in 3 directions: forward, 45 degrees, to the side; back to standing after each ----------
def three(b, t, **kw):
    i = min(2, int(t * 3)); u = t * 3 - i
    s = smooth(u / .42) if u < .42 else 1 if u < .52 else 1 - smooth((u - .52) / .38) if u < .9 else 0
    return lunge(b, s, i / 2, **kw)

@movement("multi-planar-lunge", cycle=9.6, view=40, path="footL")
def multi_planar_lunge(b, t): return three(b, t)

mistake("multi-planar-lunge", 0, "The front knee falls in", fn=lambda b, t: three(b, t, kin=30), view=10)
mistake("multi-planar-lunge", 1, "The trunk leans far forward", fn=lambda b, t: three(b, t, lean=28), view=80)
mistake("multi-planar-lunge", 2, "The heel of the straight leg comes up", fn=lambda b, t: three(b, t, rflat=40), view=10)

if __name__ == "__main__": main()
