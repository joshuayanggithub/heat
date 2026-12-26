"""Athletes 20: pogo hops, hurdle hops (forward and sideways), kneeling on an exercise ball and catching. Text: MobilityAthletes20.swift.
Built from eleven-jump, box-jump and medicine-ball-throw. Sideways moves show the LEFT side as the leading side."""
import os, sys; sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")]
import lower as L
from movekit import *
import movekit; movekit.REGISTRY.clear()                         # only the movements of this file
clamp01 = L.clamp01

def keys(t, table):
    """table: [(t0, (a, b, ...)), ...]; first t0 = 0, last = 1. Smooth steps between the keys."""
    for (t0, a), (t1, c) in zip(table, table[1:]):
        if t <= t1:
            k = smooth(clamp01((t - t0) / max(1e-6, t1 - t0))); return [mix(x, y, k) for x, y in zip(a, c)]
    return list(table[-1][1])
def swing(b, arm, abduct=8):
    for i in SIDES: b.arm(i, flex=arm, abduct=abduct, elbow=mix(30, 70, clamp01(abs(arm) / 70)), pronate=90)

HURDLE_C = (.85, .45, .12)
def hurdle(name, along_y=False):
    """A low hurdle (0.20 m) with its middle on the floor at the origin; the bar is along X (or Y)."""
    t = Thing(name, HURDLE_C); sw = (lambda x, y, z: (y, x, z)) if along_y else (lambda x, y, z: (x, y, z))
    t.box(sw(.60, .025, .025), sw(0, 0, .20))
    for k in (-1, 1): t.box(sw(.02, .02, .20), sw(k * .30, 0, .10)).box(sw(.025, .24, .015), sw(k * .30, 0, .008))
    return [t]

# ---------------------------------------------------------------- pogo hops: knees nearly straight, the ankles do the work
# the body leaves the floor in each hop ("float" does not fit)
@movement("pogo-hops", cycle=.8, view=70, skip=("float",))
def pogo_hops(b, t):
    u = t if t < .5 else t - 1                                    # 0 = middle of the ground contact
    if abs(u) <= .22: heel, up, kb = mix(12, 30, abs(u) / .22), 0, mix(12, 4, abs(u) / .22)
    else: up = .07 * math.sin(math.pi / 2 * min(1, (.5 - abs(u)) / .28)); heel, kb = 30 + 6 * up / .07, 4
    A = L.calf_foot(b, "L", .11, .03, heel, up); drop = (b.THIGH + b.SHANK) * (1 - math.cos(rad(kb / 2)))
    L.trunk(b, (0, A.y + .02, A.z + b.HIP_H - b.ANKLE_H - drop - .004), 3, neck=0); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .11, .03, b.ANKLE_H + up), toe_out=6, heel=heel)
    for i in SIDES: b.arm(i, flex=mix(-8, 12, up / .07), abduct=8, elbow=80, pronate=90)

# ---------------------------------------------------------------- hurdle hop: in place, the row of hurdles moves back under the body
# (like a treadmill that moves only in the air). Two hurdles 0.7 m apart; the back one comes to the front again at the end of the cycle.
#         hip y  hip z  pitch arm   up   heel
HH = [(0, (.00, .80, 14, -10, 0, 6)), (.16, (.06, .68, 30, -28, 0, 8)), (.30, (-.01, .90, 8, 30, 0, 32)), (.45, (0, 1.08, 12, 60, .30, 18)),
      (.60, (-.01, .90, 8, 40, 0, 26)), (.76, (.06, .70, 28, -5, 0, 8)), (1.0, (.00, .80, 14, -10, 0, 6))]
# the body leaves the floor in the jump ("float" does not fit)
@movement("hurdle-hop", cycle=1.7, view=80, skip=("float",), things=hurdle("hurdleA") + hurdle("hurdleB"))
def hurdle_hop(b, t):
    hy, hz, P, arm, up, heel = keys(t, HH); L.trunk(b, (0, hy, hz), P); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (SX[i] * .12, .03, b.ANKLE_H + up), toe_out=6, heel=heel)
    swing(b, arm, abduct=12)
    sh = .70 * smooth(clamp01((t - .29) / .33))
    return {"hurdleA": V(0, -.35 + sh, 0), "hurdleB": V(0, -1.05 + sh, 0)}

# ---------------------------------------------------------------- lateral hurdle hop: to the left over the hurdle, then back to the right
#        hip x part  hip z  pitch arm   up   heel  (hip x part: 0 = over the start feet, 1 = over the end feet)
LH = [(0, (0, .80, 14, -10, 0, 6)), (.16, (0, .68, 28, -22, 0, 8)), (.30, (.08, .90, 8, 25, 0, 30)), (.45, (.5, 1.04, 12, 55, .26, 18)),
      (.60, (.92, .87, 8, 35, 0, 24)), (.76, (1, .70, 26, -5, 0, 8)), (1.0, (1, .80, 14, -10, 0, 6))]
def lateral_hop(b, u, x0, x1):
    q, hz, P, arm, up, heel = keys(u, LH); d = 1 if x1 > x0 else -1
    fx = mix(x0, x1, smooth(clamp01((u - .30) / .30))); air = .30 < u < .60
    L.trunk(b, (mix(x0, x1, q), .02, hz), P, roll=d * 4 * math.sin(math.pi * clamp01((u - .2) / .6))); b.shoulders(back=4)
    for i in SIDES: b.foot(i, (fx + SX[i] * .12, .03, b.ANKLE_H + up), toe_out=6, heel=heel)
    swing(b, arm, abduct=12)
# the body leaves the floor in the jump ("float" does not fit)
@movement("lateral-hurdle-hop", cycle=2.6, view=10, skip=("float",), things=hurdle("hurdle", along_y=True))
def lateral_hurdle_hop(b, t):
    if t < .5: lateral_hop(b, t / .5, -.30, .30)
    else: lateral_hop(b, (t - .5) / .5, .30, -.30)
    return {}

# ---------------------------------------------------------------- kneel tall on an exercise ball, catch a medicine ball from the front, throw it back
EX_R = .33
FAR = V(0, -2.6, 0)
# the body is on the exercise ball, nothing touches the floor ("float" does not fit)
@movement("kneeling-ball-catch", cycle=3.2, view=60, path="ball", skip=("float",),
          things=[Thing("exball", (.30, .50, .72)).ball((0, 0, EX_R), EX_R, n=20), Thing("ball", (.55, .25, .15)).ball((0, 0, 0), .11)])
def kneeling_ball_catch(b, t):
    catch = math.sin(math.pi * clamp01((t - .30) / .25))         # a small push back of the body when the ball arrives
    b.hips((0, -.06 + .01 * catch, 1.105), pitch=-2 * catch, roll=1.2 * math.sin(2 * math.pi * t)); b.spine(-2 * catch); b.neck(0); b.shoulders(back=4)
    for i in SIDES: b.leg(i, flex=0, abduct=4, knee=62, ankle=-40)
    sh = L.shoulder_mid(b); R = sh + V(0, -.50, -.10); C = sh + V(0, -.31, -.22); T = sh + V(0, -.52, -.05); far = sh + FAR
    if t < .30: h = R; u = t / .30; ball = mix(far, R, u) + V(0, 0, .25 * 4 * u * (1 - u))
    elif t < .45: h = ball = mix(R, C, smooth((t - .30) / .15))
    elif t < .58: h = ball = C
    elif t < .72: h = ball = mix(C, T, smooth((t - .58) / .14))
    else:
        u = (t - .72) / .28; h = mix(T, R, smooth(u)); ball = mix(T, far, u) + V(0, 0, .25 * 4 * u * (1 - u))
    for i in SIDES:
        b.hand(i, h + V(SX[i] * .115, 0, 0), palm=V(-SX[i], 0, 0), along=V(0, -.35, .94), elbow=V(SX[i] * .7, .2, -1), grip="open")
    return {"ball": ball}

if __name__ == "__main__": main()
