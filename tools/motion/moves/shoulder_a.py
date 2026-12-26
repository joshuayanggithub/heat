"""Shoulder internal rotation (MobilityShoulderA.swift, list shoulderInternal). See shoulder_kit.py for the directions."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shoulder_kit import *

@movement("banded-shoulder-internal-rotation", seconds=REP, view=-20, balance=True, things=[post(1.05, -.26)] + band("band") + towel())
def standing_ir(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=4)
    low_turn(b, "L", mix(38, -56, s)); hang(b, "R")
    return {"band": (b.grip("L"), V(1.02, -.26, 1.12)), "towel": under_arm(b)}

@movement("banded-shoulder-internal-rotation-90", seconds=REP, view=40, things=[post(.42, 1.05, 1.9)] + band("band"))
def ir_90(b, s):
    stand(b, fy=(-.16, .14), y=.0, z=.845); b.spine(0); b.neck(0); b.shoulders(back=2)
    high_turn(b, "L", mix(84, 4, s)); hang(b, "R")
    return {"band": (b.grip("L"), V(.42, 1.02, 1.62))}

@movement("side-lying-shoulder-internal-rotation", seconds=REP, view=10, things=mat_x() + small_db())
def side_ir(b, s):
    # on the left side; the left arm is below and in front, its elbow on the mat
    b.hips((0, 0, .175), roll=90); b.spine(0, side=-14); b.neck(0, side=-6); b.shoulders(back=-14)
    for i, f in (("L", 40), ("R", 48)): b.leg(i, flex=f, knee=80, ankle=-10)
    a, f0 = rad(mix(12, 104, s)), V(.60, -.80, 0)                      # the forearm goes up from the mat and over to the belly
    bent_arm(b, "L", (-.80, -.60, -.06), f0 * math.cos(a) + UP * math.sin(a), UP * math.cos(a) - f0 * math.sin(a), frame=Matrix.Identity(3))
    P = b.pelvis().to_3x3(); g = b.hip("R") + P @ V(-.05, -.02, 0); b.hand("R", g, palm=P @ V(1, 0, 0), along=P @ V(0, -.4, -1), grip="flat", elbow=P @ V(-.3, .6, .2))
    return {"db": b.hand_matrix("L")}

@movement("belly-press", seconds=HOLD, view=35, balance=True)
def belly_press(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=2)
    b.hand("L", (.035, -.150, 1.075), palm=BACK, along=V(-1, -.05, 0), grip="flat", elbow=V(1, mix(.75, -.75, s), -.5)); hang(b, "R")

@movement("hand-behind-back-lift-off", seconds=(1.2, .8, 1.4, .5), view=150, balance=True)
def lift_off(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=2)
    b.hand("L", (.02, mix(.165, .265, s), 1.03), palm=BACK, along=V(-1, .05, .1), grip="flat", elbow=V(1, mix(.5, .7, s), -.4)); hang(b, "R")

@movement("banded-diagonal-pull-down", seconds=REP, view=-15, things=[post(.95, .10, 2.2)] + band("band"))
def diagonal_down(b, s):
    stand(b, fy=(-.06, .06)); b.spine(0, turn=mix(3, -10, s)); b.neck(0); b.shoulders(back=2)
    at = mix(V(.56, -.10, 1.72), V(-.12, -.27, .93), s) + V(0, -.24 * math.sin(math.pi * s), 0)
    b.hand("L", at, palm=unit(mix(V(-.3, -1, 0), V(-.3, 1, .2), s)), along=unit(mix(V(.7, 0, .8), V(-.6, -.3, -.8), s)), elbow=V(.7, .3, -.6)); hang(b, "R")
    return {"band": (b.grip("L"), V(.92, .10, 2.05))}

def plank(b, pitch, toe_y=.90):
    h = V(0, 0, 1)
    for _ in range(2):
        b.hips(h, pitch=pitch)
        for i in SIDES: b.leg(i, abduct=2, knee=3, ankle=0)
        t = b.ankle("L") + b.rig.delta("foot.L") @ V(0, -.15, -.065); h = h + V(0, toe_y - t.y, .012 - t.z)
@movement("push-up-plus", seconds=(1.2, .8, 1.4, .5), things=mat(), view=75)
def push_up_plus(b, s):
    H = {}; plank(b, 71); b.shoulders(back=0)                                          # the places of the hands do not change
    for i in SIDES: b._clavicle(i, 0); S = b.shoulder(i); H[i] = V(SX[i] * .20, S.y - .02, .018)
    def pose(p): b.start(); plank(b, p); b.spine(0, upper=mix(-2, 12, s)); b.neck(-6); b.shoulders(back=mix(14, -22, s)); b._clavicle("L", 0); return b.shoulder("L").z
    lo, hi = 55, 85                                                                     # the arms stay straight: the trunk goes up when the shoulder blades go around the ribs
    for _ in range(18): m = (lo + hi) / 2; lo, hi = (m, hi) if pose(m) > .562 else (lo, m)
    for i in SIDES: b.hand(i, H[i], palm=DOWN, along=FWD, grip="flat", elbow=V(SX[i] * .6, 1, 0))

@movement("sleeper-stretch", seconds=HOLD, view=15, things=mat_x())
def sleeper(b, s):
    b.hips((0, 0, .175), roll=90); b.spine(0, side=-10); b.neck(0, side=-4); b.shoulders(back=-10)
    for i, f in (("L", 40), ("R", 48)): b.leg(i, flex=f, knee=80, ankle=-10)
    b.arm("L", flex=88, abduct=0, rotate=mix(-92, -138, s), elbow=90, pronate=90)
    E, W = b.elbow("L"), b.rig.head("wrist.L"); d = (W - E).normalized(); n = unit(b.chest().to_3x3() @ UP)
    n = unit(n - n.dot(d) * d); b.hand("R", W + n * .045, palm=-n, along=unit(V(0, -1, 0) - V(0, -1, 0).dot(n) * n), grip="open", elbow=V(-.6, .2, .8))

@movement("cross-body-shoulder-stretch", seconds=HOLD, view=10, balance=True)
def cross_body(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=0)
    b._clavicle("L", 0); S = b.shoulder("L"); k = mix(.62, .97, s)
    d = unit(V(-math.sin(rad(88 * k)), -math.cos(rad(88 * k)) - .12, -.06))
    b.hand("L", S + d * .60, palm=unit(V(d.y, -d.x, 0)) * -1, along=d, grip="open", elbow=DOWN)
    E = b.elbow("L"); b.hand("R", E + V(-.02, -.055, -.01), palm=unit(V(.1, 1, .05)), along=unit(V(.45, 0, .9)), grip="open", elbow=V(-.7, -.2, -.9))

@movement("towel-behind-back-stretch", seconds=HOLD, view=165, balance=True, things=line("strap", .012, (.80, .80, .76)))
def towel_back(b, s):
    stand(b); b.spine(0); b.neck(0); b.shoulders(back=2)
    b.hand("L", (.05, .185, mix(1.02, 1.17, s)), palm=BACK, along=unit(V(-1, .05, .25)), elbow=V(1, .5, -.4))
    b.hand("R", (-.07, .185, mix(1.50, 1.64, s)), palm=unit(V(.4, -1, 0)), along=unit(V(.35, .1, -1)), elbow=V(-.6, .1, 1))
    return {"strap": (b.grip("L"), b.grip("R"))}

if __name__ == "__main__": main()
