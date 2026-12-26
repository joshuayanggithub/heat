"""Athlete movements, set 12: prone back raise, low leg raise, side plank knee drive."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# ---------- helpers (copied from lower.py and knee_a.py, so that this file builds only its own movements)
def trunk(b, at, pitch, flex=0, upper=None, neck=None, roll=0, yaw=0, turn=0, side=0):
    b.hips(at, pitch=pitch, roll=roll, yaw=yaw); b.spine(flex, turn=turn, side=side, upper=upper)
    b.neck(-.5 * pitch if neck is None else neck)
def place(b, get, target, pitch, roll=0, flex=0, neck=0, side=0):
    trunk(b, V(0, 0, 1), pitch, flex, None, neck, roll, 0, 0, side); at = V(0, 0, 1) + V(target) - get(b)
    trunk(b, at, pitch, flex, None, neck, roll, 0, 0, side); return at
def solve(f, lo, hi, n=22):
    flo = f(lo)
    for _ in range(n):
        m = (lo + hi) / 2; fm = f(m)
        if (fm < 0) == (flo < 0): lo, flo = m, fm
        else: hi = m
    return (lo + hi) / 2
def side_mat(): return [Thing("mat", (.10, .16, .22)).box((1.9, .70, .012), (-.55, -.1, .002))]
LIE_Y, LIE_Z = .15, .118

# ======================================================================================== prone back raise
@movement("prone-back-raise", seconds=(1.5, .8, 1.7, .6), things=mat(), view=75)
def prone_back_raise(b, s, legs=0):
    # face down, head to -Y; the hips stay on the floor, the chest and the arms lift a little
    b.hips((0, .10, .115), pitch=90); b.spine(mix(0, -12, s), upper=mix(-4, -16, s)); b.neck(mix(-10, -6, s)); b.shoulders(up=6)
    for i in SIDES: b.leg(i, flex=-legs * s, abduct=4, knee=3, ankle=-50)
    for i in SIDES:
        S = b.shoulder(i); z = mix(.03, S.z + .02, s); r = math.sqrt(max(.01, mix(.66, .60, s) ** 2 - (S.z - z) ** 2))
        at = V(S.x + SX[i] * .10, S.y - r, z)                       # long arms; the hands lift with the chest
        b.hand(i, at, palm=DOWN, along=V(SX[i] * .1, -1, 0), elbow=V(SX[i], 0, .4), grip="flat")
    return {}

mistake("prone-back-raise", 0, "The head lifts and the neck bends back", neck=-38, view=90)
mistake("prone-back-raise", 1, "The chest goes up too high", round=(0, -30), view=90)
mistake("prone-back-raise", 2, "The legs come off the floor", fn=lambda b, s: prone_back_raise(b, s, legs=16), view=90)

# ======================================================================================== low leg raise
@movement("low-leg-raise", seconds=(1.4, .3, 1.8, .2), things=mat(), view=75)
def low_leg_raise(b, s, lo=7, kn=0, arch=0):
    # on the back; both straight legs go from about 15 cm heel height a little higher and down again, no floor touch
    b.hips((0, LIE_Y, LIE_Z + .01 * arch / 10), pitch=-90 + arch); b.spine(4 - arch); b.neck(10)   # arch: the pelvis tips, the lower back lifts
    for i in SIDES: b.leg(i, flex=mix(lo, 17, s) + kn * s * .5 + arch, abduct=1, knee=3 + kn * s, ankle=10)
    for i in SIDES: b.arm(i, abduct=14, elbow=6, pronate=180)
    return {}

mistake("low-leg-raise", 0, "The lower back arches off the floor", fn=lambda b, s: low_leg_raise(b, s, arch=16), view=90)
mistake("low-leg-raise", 1, "The heels touch the floor", fn=lambda b, s: low_leg_raise(b, s, lo=0), view=90)
mistake("low-leg-raise", 2, "The knees bend", fn=lambda b, s: low_leg_raise(b, s, kn=45), view=90)

# ======================================================================================== side plank knee drive
@movement("side-plank-knee-drive", seconds=(1.3, .3, 1.5, .5), view=10, things=side_mat())
def side_plank_knee_drive(b, s, sd=0, bk=0):
    # as side-plank in lower.py: on the left forearm, head to +X; the top (right) knee drives forward to the chest
    target = V(.10, 0, .335)
    def legs():
        b.leg("L", flex=bk * s, abduct=0, knee=3, ankle=0)
    def f(r):
        place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=4 + sd * s, flex=bk * .6 * s); legs(); return b.ankle("L").z - .055
    r = solve(f, 50, 130); place(b, lambda b: b.shoulder("L"), target, 0, roll=r, side=4 + sd * s, flex=bk * .6 * s); legs()
    sh = b.shoulder("L"); b.hand("L", V(sh.x + .02, sh.y - .30, .03), palm=V(0, 0, -1), along=FWD, elbow=DOWN, grip="closed")
    b.leg("R", flex=mix(0, 95, s), abduct=mix(0, 6, s), knee=mix(3, 110, s), ankle=mix(0, -15, s))
    b.arm("R", flex=0, abduct=-2, elbow=10, pronate=90)
    return {}

mistake("side-plank-knee-drive", 0, "The hips drop toward the floor", fn=lambda b, s: side_plank_knee_drive(b, s, sd=-28), view=10)
mistake("side-plank-knee-drive", 1, "The hips go back", fn=lambda b, s: side_plank_knee_drive(b, s, bk=40), view=60)
mistake("side-plank-knee-drive", 2, "The chest turns toward the floor", turn=-30, view=60)

if __name__ == "__main__": main()
