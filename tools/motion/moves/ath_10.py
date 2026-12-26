"""Athletes 10: hanging core movements (pelvic tilt, scissors, bicycle). Based on hanging-leg-raise in lower.py."""
import os, sys; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from movekit import *

# copied from lower.py (an import would also register all movements of lower.py)
PU_BAR = V(0, 0, 2.46)
def shoulder_mid(b): return (b.shoulder("L") + b.shoulder("R")) / 2
def trunk(b, at, pitch, flex=0, upper=None, neck=None, roll=0, yaw=0, turn=0, side=0):
    b.hips(at, pitch=pitch, roll=roll, yaw=yaw); b.spine(flex, turn=turn, side=side, upper=upper)
    b.neck(-.5 * pitch if neck is None else neck)
def place(b, get, target, pitch, roll=0, yaw=0, flex=0, upper=None, neck=0, turn=0, side=0):
    trunk(b, V(0, 0, 1), pitch, flex, upper, neck, roll, yaw, turn, side); at = V(0, 0, 1) + V(target) - get(b)
    trunk(b, at, pitch, flex, upper, neck, roll, yaw, turn, side); return at

def rack(): return [Thing("bar", STEEL).rod((-.6, 0, 2.46), (.6, 0, 2.46), .016), Thing("rack", FRAME, .4).box((.08, .08, 2.54), (-.62, 0, 1.27)).box((.08, .08, 2.54), (.62, 0, 1.27))]

def hang(b, P, flex, neck=0, up=-4):
    b.shoulders(up=up)
    place(b, shoulder_mid, PU_BAR - V(0, -.01, .655), P, flex=flex, neck=neck)
    for i in SIDES: b.hand(i, PU_BAR + V(SX[i] * .25, 0, 0), palm=FWD, along=UP, elbow=V(SX[i], .2, 0))

# hanging from a bar: nothing touches the floor ("float" does not fit)
@movement("hanging-pelvic-tilt", seconds=(1.2, .5, 1.6, .6), view=80, skip=("float",), things=rack(), path="footL")
def hanging_pelvic_tilt(b, s, knee=0, lift=0):
    hang(b, mix(0, -4, s), mix(0, 9, s), neck=mix(0, 3, s))
    for i in SIDES: b.leg(i, flex=mix(2, 13 + lift, s), abduct=2, knee=mix(4, 6 + knee, s), ankle=-15)
    return {}

mistake("hanging-pelvic-tilt", 0, "The body swings", lean=-22, view=90)
mistake("hanging-pelvic-tilt", 1, "The knees bend and the legs lift high", fn=lambda b, s: hanging_pelvic_tilt(b, s, knee=80, lift=60), view=90)
mistake("hanging-pelvic-tilt", 2, "The shoulders go up to the ears", shrug=12, view=0)

def swing(t, size): return size * math.sin(2 * math.pi * t)          # a body swing that ends where it starts (loop)

def scissors(b, t, flex=84, knee=4, sw=0):
    hang(b, -12 + swing(t, sw), 10, neck=6)
    c, d = math.cos(4 * math.pi * t), 7 * math.sin(2 * math.pi * t)       # open at t = 0, .5; crossed at .25 (left over) and .75 (right over)
    for i, sg in (("L", 1), ("R", -1)): b.leg(i, flex=flex + sg * d, abduct=9 * c - 3, knee=knee, ankle=-12)
    return {}

@movement("hanging-scissors", cycle=1.6, view=40, skip=("float",), things=rack(), path="footL")
def hanging_scissors(b, t): return scissors(b, t)

mistake("hanging-scissors", 0, "The legs drop below hip height", fn=lambda b, t: scissors(b, t, flex=45), view=90)
mistake("hanging-scissors", 1, "The knees bend", fn=lambda b, t: scissors(b, t, knee=55), view=90)
mistake("hanging-scissors", 2, "The body swings", fn=lambda b, t: scissors(b, t, sw=18), view=90)

def bicycle(b, t, top=100, sw=0, up=-4):
    hang(b, -6 + swing(t, sw), 5, neck=4, up=up)
    for i, ph in (("L", 0), ("R", .5)):
        u = .5 - .5 * math.cos(2 * math.pi * (t + ph)); k = .5 - .5 * math.cos(2 * math.pi * (t + ph + .08))   # the knee bends a little before the thigh rises
        b.leg(i, flex=mix(4, top, u), abduct=3, knee=mix(5, 110 * top / 100, k), ankle=-12)
    return {}

@movement("hanging-bicycle", cycle=1.8, view=80, skip=("float",), things=rack(), path="kneeL")
def hanging_bicycle(b, t): return bicycle(b, t)

mistake("hanging-bicycle", 0, "The body swings", fn=lambda b, t: bicycle(b, t, sw=18), view=90)
mistake("hanging-bicycle", 1, "The knee does not come up high", fn=lambda b, t: bicycle(b, t, top=45), view=90)
mistake("hanging-bicycle", 2, "The shoulders go up to the ears", fn=lambda b, t: bicycle(b, t, up=12), view=0)

if __name__ == "__main__": main()
